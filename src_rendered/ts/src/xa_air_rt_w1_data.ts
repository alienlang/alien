// [Alien pure view (ts) | 40 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Builds the raw byte table of 256 pre-allocated 1-byte Alien string heap objects (255..0)
 * so rt_d_byte_strs serves zero-allocation single-byte strings for byte and slice indexing.
 */
export function xaAirRtW1dByteStrsRev(b: unknown, acc: unknown): unknown {
  if ((b < 0n)) {
    return acc;
  } else {
    const __th_1 = acc;
    const __th_2 = cons(0n, __th_1);
    const __th_3 = cons(0n, __th_2);
    const __th_4 = cons(0n, __th_3);
    const __th_5 = cons(0n, __th_4);
    const __th_6 = cons(0n, __th_5);
    const __th_7 = cons(0n, __th_6);
    const __th_8 = cons(0n, __th_7);
    const __th_9 = cons(b, __th_8);
    const __th_10 = cons(0n, __th_9);
    const __th_11 = cons(0n, __th_10);
    const __th_12 = cons(0n, __th_11);
    const __th_13 = cons(0n, __th_12);
    const __th_14 = cons(0n, __th_13);
    const __th_15 = cons(0n, __th_14);
    const __th_16 = cons(0n, __th_15);
    const __th_17 = cons(1n, __th_16);
    const __th_18 = cons(0n, __th_17);
    const __th_19 = cons(0n, __th_18);
    const __th_20 = cons(0n, __th_19);
    const __th_21 = cons(0n, __th_20);
    const __th_22 = cons(0n, __th_21);
    const __th_23 = cons(0n, __th_22);
    const __th_24 = cons(24n, __th_23);
    const __th_25 = cons(16n, __th_24);
    return xaAirRtW1dByteStrsRev((b - 1n), __th_25);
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
        return [
          [sym("x15"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("wp"), m15]]],
          [sym("x2"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("wp"), m2]]],
          [
            sym("w0"),
            sym("i64"),
            [
              sym("+"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("wp"), m16]],
              [
                sym("xor"),
                [sym("rotr32"), sym("x15"), 7n],
                [sym("rotr32"), sym("x15"), 18n],
                [sym("shr"), sym("x15"), 3n]
              ],
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("wp"), m7]],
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
              vh,
              [sym("xor"), [sym("rotr32"), ve, 6n], [sym("rotr32"), ve, 11n], [sym("rotr32"), ve, 25n]]
            ]
          ]
        ];
      })()
      : (() => {
        const wexpr = (al_equal(idx, 0n) ? [sym("shr"), sym("q01"), 32n] : (al_equal(idx, 1n) ? sym("q01") : (al_equal(idx, 2n) ? [sym("shr"), sym("q23"), 32n] : sym("q23"))));
        return [
          [sym("w0"), sym("i64"), wexpr],
          [
            sym("t1"),
            sym("i64"),
            [
              sym("+"),
              vh,
              [sym("xor"), [sym("rotr32"), ve, 6n], [sym("rotr32"), ve, 11n], [sym("rotr32"), ve, 25n]]
            ]
          ]
        ];
      })()
  );
  return [
    sym("let*"),
    wbind,
    [sym("store"), sym("i32"), sym("wp"), (idx * 4n), [sym("trunc"), sym("i32"), sym("w0")]],
    [
      sym("set!"),
      sym("t1"),
      [sym("+"), sym("t1"), [sym("xor"), vg, [sym("and"), ve, [sym("xor"), vf, vg]]]]
    ],
    [
      sym("set!"),
      sym("t1"),
      [sym("+"), sym("t1"), [sym("load"), sym("i64"), sym("kptr"), koff], sym("w0")]
    ],
    [sym("set!"), vd, [sym("+"), vd, sym("t1")]],
    [
      sym("set!"),
      sym("t1"),
      [
        sym("+"),
        sym("t1"),
        [sym("xor"), [sym("rotr32"), va, 2n], [sym("rotr32"), va, 13n], [sym("rotr32"), va, 22n]]
      ]
    ],
    [
      sym("set!"),
      vh,
      [sym("+"), sym("t1"), [sym("or"), [sym("and"), va, vb], [sym("and"), vc, [sym("or"), va, vb]]]]
    ]
  ];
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
 * Constructs the noguard rt_w1d_sha256_block_scalar routine with 8x-unrolled 64-round compression
 * (eliminating state-rotation swaps) over a stack-allocated 264-byte message schedule scratch buffer.
 */
export function xaAirRtW1dSha256BlockRoutine(): unknown {
  const stvars = [sym("a"), sym("b"), sym("c"), sym("d"), sym("e"), sym("f"), sym("g"), sym("h")];
  const stvars4 = [sym("e"), sym("f"), sym("g"), sym("h"), sym("a"), sym("b"), sym("c"), sym("d")];
  const r0_3 = xaAirRtW1dShaRoundsLoop(0n, 4n, null, stvars, null);
  const r4_7 = xaAirRtW1dShaRoundsLoop(0n, 4n, null, stvars4, null);
  const r_sched8 = xaAirRtW1dShaRoundsLoop(0n, 8n, true, stvars, null);
  return [
    sym("routine"),
    "rt_w1d_sha256_block_scalar",
    [[sym("st"), sym("ptr")], [sym("blk"), sym("i64")]],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [[sym("wbuf"), sym("ptr"), [sym("alloca"), 264n]]],
      [sym("store"), sym("i64"), sym("wbuf"), 256n, [sym("ptr->i64"), sym("st")]],
      [
        sym("let"),
        [
          [sym("kptr"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_k64"]]]],
          [sym("wp"), sym("ptr"), sym("wbuf")],
          [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("blk")]],
          [sym("a"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 0n]]],
          [sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 4n]]],
          [sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 8n]]],
          [sym("d"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 12n]]],
          [sym("e"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 16n]]],
          [sym("f"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 20n]]],
          [sym("g"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 24n]]],
          [sym("h"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 28n]]],
          [sym("rem"), sym("i64"), 2n]
        ],
        [
          sym("progn"),
          [
            sym("while"),
            [sym(">"), sym("rem"), 0n],
            [
              sym("progn"),
              cons(
                sym("let"),
                cons(
                  [
                    [sym("q01"), sym("i64"), [sym("bswap64"), [sym("load"), sym("i64"), sym("bp"), 0n]]],
                    [sym("q23"), sym("i64"), [sym("bswap64"), [sym("load"), sym("i64"), sym("bp"), 8n]]]
                  ],
                  r0_3
                )
              ),
              [sym("set!"), sym("wp"), [sym("ptr+"), sym("wp"), 16n]],
              [sym("set!"), sym("kptr"), [sym("ptr+"), sym("kptr"), 32n]],
              cons(
                sym("let"),
                cons(
                  [
                    [sym("q01"), sym("i64"), [sym("bswap64"), [sym("load"), sym("i64"), sym("bp"), 16n]]],
                    [sym("q23"), sym("i64"), [sym("bswap64"), [sym("load"), sym("i64"), sym("bp"), 24n]]]
                  ],
                  r4_7
                )
              ),
              [sym("set!"), sym("bp"), [sym("ptr+"), sym("bp"), 32n]],
              [sym("set!"), sym("wp"), [sym("ptr+"), sym("wp"), 16n]],
              [sym("set!"), sym("kptr"), [sym("ptr+"), sym("kptr"), 32n]],
              [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 1n]]
            ]
          ],
          [sym("set!"), sym("rem"), 6n],
          [
            sym("while"),
            [sym(">"), sym("rem"), 0n],
            cons(
              sym("progn"),
              append(
                r_sched8,
                [
                  [sym("set!"), sym("wp"), [sym("ptr+"), sym("wp"), 32n]],
                  [sym("set!"), sym("kptr"), [sym("ptr+"), sym("kptr"), 64n]],
                  [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 1n]]
                ]
              )
            )
          ],
          [
            sym("let"),
            [[sym("stp"), sym("ptr"), [sym("i64->ptr"), [sym("load"), sym("i64"), sym("wbuf"), 256n]]]],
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
          ]
        ]
      ]
    ]
  ];
}

/** Stage-0 tail-recursive membership test used when constructing static 256-byte lookup tables. */
export function xaAirRtW1dInListP(x: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(x, head(xs))) {
    return true;
  } else {
    return xaAirRtW1dInListP(x, tail(xs));
  }
}

/** Builds a 256-byte 0/1 classification LUT (whitespace or S-exp delimiters) in reverse countdown order. */
export function xaAirRtW1dLut256Rev(i: unknown, vals: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return acc;
  } else {
    const v = (al_truthy(xaAirRtW1dInListP(i, vals)) ? 1n : 0n);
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
 * Exports Wave 1 Data static (data ...) forms: canonical empty HAMT map, 256 single-byte strings,
 * SHA-256 H0/K tables, scanner LUTs, and data-structure error/formatting strings.
 */
export function xaAirRtW1dData(): unknown {
  const emptyMapRaw = [
    sym("data"),
    "rt_d_empty_map_raw",
    "raw",
    [168n, 24n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 7n, 0n, 0n, 0n, 0n, 0n, 0n, 0n]
  ];
  const byteStrs = [sym("data"), "rt_d_byte_strs", "raw", xaAirRtW1dByteStrsRev(255n, null)];
  const shaH0 = [
    sym("data"),
    "rt_d_sha_h0",
    "raw",
    xaAirRtW1dU32sToLe([
      1779033703n,
      3144134277n,
      1013904242n,
      2773480762n,
      1359893119n,
      2600822924n,
      528734635n,
      1541459225n
    ])
  ];
  const shaK = [
    sym("data"),
    "rt_d_sha_k",
    "raw",
    xaAirRtW1dU32sToLe([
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
    ])
  ];
  const shaK64 = [
    sym("data"),
    "rt_d_sha_k64",
    "raw",
    xaAirRtW1dU32sToU64Le([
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
    ])
  ];
  const lutWs = [sym("data"), "rt_d_lut_ws", "raw", xaAirRtW1dLut256Rev(255n, [9n, 10n, 13n, 32n], null)];
  const lutDelim = [
    sym("data"),
    "rt_d_lut_delim",
    "raw",
    xaAirRtW1dLut256Rev(255n, [9n, 10n, 13n, 32n, 34n, 39n, 40n, 41n, 44n, 59n, 96n], null)
  ];
  const simdWs = [sym("data"), "rt_d_simd_ws", "raw", xaAirRtW1dSplats32Rev(reverse([9n, 10n, 13n, 32n]), null)];
  const simdHmask = [sym("data"), "rt_d_simd_hmask", "raw", xaAirRtW1dHmaskRev(32n, null)];
  const simdDelim = [
    sym("data"),
    "rt_d_simd_delim",
    "raw",
    xaAirRtW1dSplats32Rev(reverse([9n, 10n, 13n, 32n, 34n, 39n, 40n, 41n, 44n, 59n, 96n]), null)
  ];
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
    [sym("data"), "rt_d_fmt_map_pfx", "string", "#<map:"],
    [sym("data"), "rt_d_fmt_pid_pfx", "string", "#<pid:"],
    [sym("data"), "rt_d_fmt_fut", "string", "#<future>"],
    [sym("data"), "rt_d_fmt_f64v_pfx", "string", "#<f64-vec:"],
    [sym("data"), "rt_d_fmt_i64v_pfx", "string", "#<i64-vec:"],
    [sym("data"), "rt_d_fmt_f32v_pfx", "string", "#<f32-vec:"],
    [sym("data"), "rt_d_fmt_i32v_pfx", "string", "#<i32-vec:"],
    [sym("data"), "rt_d_fmt_u8v_pfx", "string", "#<u8-vec:"],
    [sym("data"), "rt_d_fmt_gt", "string", ">"],
    [sym("data"), "rt_d_fmt_squote", "string", "'"],
    [sym("data"), "rt_d_fmt_dotch", "string", "."],
    [sym("data"), "rt_d_fmt_bar", "string", "|"],
    [sym("data"), "rt_d_fmt_esc_nl", "string", "\\n"],
    [sym("data"), "rt_d_fmt_esc_tab", "string", "\\t"],
    [sym("data"), "rt_d_fmt_esc_cr", "string", "\\r"],
    [sym("data"), "rt_d_w1d_io", "string", "File I/O error\n"]
  ];
  return cons(
    emptyMapRaw,
    cons(
      byteStrs,
      cons(
        shaH0,
        cons(
          shaK,
          cons(shaK64, cons(lutWs, cons(lutDelim, cons(simdWs, cons(simdHmask, cons(simdDelim, strs))))))
        )
      )
    )
  );
}

/**
 * Returns Wave 1 Data error traps, sandbox-tick/nursery checks, bounds validation,
 * and numeric/BigInt/f64/f32 value conversion helper routines.
 */
export function xaAirRtW1dHelperRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_err_not_map",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_not_map"]]
    ],
    [
      sym("routine"),
      "rt_err_not_slice",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_not_slice"]]
    ],
    [
      sym("routine"),
      "rt_err_depth",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_depth"]]
    ],
    [
      sym("routine"),
      "rt_err_i32_rng",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_i32_rng"]]
    ],
    [
      sym("routine"),
      "rt_err_u8_rng",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_u8_rng"]]
    ],
    [
      sym("routine"),
      "rt_err_vsz",
      [[sym("mx"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noreturn")],
      [
        sym("let*"),
        [
          [
            sym("m1"),
            sym("val"),
            [
              sym("call"),
              "rt_str_append2",
              [sym("data"), "rt_d_ef_vsz1"],
              [sym("call"), "rt_b_number_to_string", [sym("fix-word"), [sym("shl"), sym("mx"), 3n]]]
            ]
          ],
          [sym("m2"), sym("val"), [sym("call"), "rt_str_append2", sym("m1"), [sym("data"), "rt_d_ef_vsz2"]]]
        ],
        [sym("tailcall"), "rt_fatal_str", sym("m2")]
      ]
    ],
    [
      sym("routine"),
      "rt_err_not_f64",
      [[sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noreturn")],
      [sym("tailcall"), "rt_err_expects", [sym("data"), "rt_d_ef_f64"], sym("w")]
    ],
    [
      sym("routine"),
      "rt_err_not_i64v",
      [[sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noreturn")],
      [sym("tailcall"), "rt_err_expects", [sym("data"), "rt_d_ef_i64v"], sym("w")]
    ],
    [
      sym("routine"),
      "rt_err_not_f64v",
      [[sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noreturn")],
      [sym("tailcall"), "rt_err_expects", [sym("data"), "rt_d_ef_f64v"], sym("w")]
    ],
    [
      sym("routine"),
      "rt_err_not_f32v",
      [[sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noreturn")],
      [sym("tailcall"), "rt_err_expects", [sym("data"), "rt_d_ef_f32v"], sym("w")]
    ],
    [
      sym("routine"),
      "rt_err_not_i32v",
      [[sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noreturn")],
      [sym("tailcall"), "rt_err_expects", [sym("data"), "rt_d_ef_i32v"], sym("w")]
    ],
    [
      sym("routine"),
      "rt_err_not_u8v",
      [[sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noreturn")],
      [sym("tailcall"), "rt_err_expects", [sym("data"), "rt_d_ef_u8v"], sym("w")]
    ],
    [
      sym("routine"),
      "rt_err_f32add_len",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_f32add_len"]]
    ],
    [
      sym("routine"),
      "rt_err_i32add_len",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_i32add_len"]]
    ],
    [
      sym("routine"),
      "rt_err_nul",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_nul"]]
    ],
    [
      sym("routine"),
      "rt_err_io",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w1d_io"]]
    ],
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
        [sym("u<="), sym("u"), 1152921504606846975n],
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
        sym("if"),
        [
          sym("and"),
          [sym(">="), sym("x"), -1152921504606846976n],
          [sym("<="), sym("x"), 1152921504606846975n]
        ],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("x"), 3n]]]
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
      "rt_w1d_val_to_u64",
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
        [
          sym("if"),
          [sym("=="), sym("tg"), 0n],
          [
            sym("let"),
            [[sym("v"), sym("i64"), [sym("sar"), sym("w"), 3n]]],
            [
              sym("if"),
              [sym("<"), sym("v"), 0n],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n]]
            ],
            [sym("ret"), sym("v")]
          ]
        ],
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
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("sign"), 0n], [sym("u>"), sym("nl"), 2n]],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n]]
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
            [sym("ret"), sym("mag")]
          ]
        ]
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
      "rt_w1d_val_to_i32",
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
          [sym("progn"), [sym("call-void"), "rt_err_i32_rng"], [sym("ret"), 0n]]
        ],
        [
          sym("let"),
          [[sym("v"), sym("i64"), [sym("sar"), sym("w"), 3n]]],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("v"), -2147483648n], [sym(">"), sym("v"), 2147483647n]],
            [sym("progn"), [sym("call-void"), "rt_err_i32_rng"], [sym("ret"), 0n]]
          ],
          [sym("ret"), sym("v")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_val_to_u8",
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
          [sym("progn"), [sym("call-void"), "rt_err_u8_rng"], [sym("ret"), 0n]]
        ],
        [
          sym("let"),
          [[sym("v"), sym("i64"), [sym("sar"), sym("w"), 3n]]],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("v"), 0n], [sym(">"), sym("v"), 255n]],
            [sym("progn"), [sym("call-void"), "rt_err_u8_rng"], [sym("ret"), 0n]]
          ],
          [sym("ret"), sym("v")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_big_to_f64",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("f64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("x")], 6n]],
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
        [
          sym("if"),
          [sym("<="), sym("nl"), 0n],
          [
            sym("let"),
            [[sym("zbits"), sym("i64"), [sym("if"), [sym("<"), sym("sign"), 0n], -9223372036854775808n, 0n]]],
            [sym("ret"), [sym("bits->f64"), sym("zbits")]]
          ]
        ],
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
              [sym("mant"), sym("i64"), [sym("shr"), sym("norm64"), 11n]],
              [sym("rem11"), sym("i64"), [sym("and"), sym("norm64"), 2047n]],
              [sym("rnd"), sym("i64"), [sym("shr"), sym("rem11"), 10n]],
              [
                sym("stk"),
                sym("i64"),
                [sym("or"), [sym("and"), sym("rem11"), 1023n], [sym("or"), sym("rem_lo32"), sym("sticky")]]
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
                    [sym("!="), [sym("shr"), sym("mant"), 53n], 0n],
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
                [sym("bexp"), sym("i64"), [sym("+"), sym("exp"), 1023n]],
                [
                  sym("fbits"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym(">="), sym("bexp"), 2047n],
                    9218868437227405312n,
                    [sym("or"), [sym("shl"), sym("bexp"), 52n], [sym("and"), sym("mant"), 4503599627370495n]]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("<"), sym("sign"), 0n],
                [sym("set!"), sym("fbits"), [sym("xor"), sym("fbits"), -9223372036854775808n]]
              ],
              [sym("ret"), [sym("bits->f64"), sym("fbits")]]
            ]
          ]
        ]
      ]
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
      "rt_w1d_scalar_f64",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("f64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
        [
          sym("if"),
          [sym("=="), [sym("and"), sym("w"), 7n], 5n],
          [
            sym("if"),
            [
              sym("=="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              216n
            ],
            [sym("ret"), [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]]
          ]
        ],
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
        [
          sym("if"),
          [sym("=="), sym("tg"), 6n],
          [
            sym("let*"),
            [
              [sym("obj"), sym("i64"), [sym("-"), sym("w"), 6n]],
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
            [
              sym("if"),
              [sym("<="), sym("nl"), 0n],
              [sym("ret"), [sym("trunc"), sym("i32"), [sym("if"), [sym("<"), sym("sign"), 0n], -2147483648n, 0n]]]
            ],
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
                  [sym("mant"), sym("i64"), [sym("shr"), sym("norm64"), 40n]],
                  [sym("rem40"), sym("i64"), [sym("and"), sym("norm64"), 1099511627775n]],
                  [sym("rnd"), sym("i64"), [sym("shr"), sym("rem40"), 39n]],
                  [
                    sym("stk"),
                    sym("i64"),
                    [sym("or"), [sym("and"), sym("rem40"), 549755813887n], [sym("or"), sym("rem_lo32"), sym("sticky")]]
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
                  sym("let*"),
                  [
                    [sym("bexp"), sym("i64"), [sym("+"), sym("exp"), 127n]],
                    [
                      sym("fbits"),
                      sym("i64"),
                      [
                        sym("if"),
                        [sym(">="), sym("bexp"), 255n],
                        2139095040n,
                        [sym("or"), [sym("shl"), sym("bexp"), 23n], [sym("and"), sym("mant"), 8388607n]]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("<"), sym("sign"), 0n],
                    [sym("set!"), sym("fbits"), [sym("or"), sym("fbits"), 2147483648n]]
                  ],
                  [sym("ret"), [sym("trunc"), sym("i32"), sym("fbits")]]
                ]
              ]
            ]
          ]
        ],
        [sym("call-void"), "rt_err_not_f64", sym("w")],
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
  ];
}

/**
 * Typed Alien-S unsigned lexicographic byte comparator (`rt_w1d_cmp_bytes`, 4-i64 flattened slice ABI, noguard).
 * Compares 8 bytes per step (little-endian words: the lowest differing byte is the first difference), then
 * one overlapping word ending at `lim` (ranked by its first differing byte); shorter slices use the byte loop; `tie`
 * (the length order) is computed first so the lengths are dead in the loops. Every `at`/`load-u64`
 * is checked, and the bounds facts (`lim <= len`, loop conditions, `i >= 0`) let the expander drop all checks.
 */
export function xaAirRtW1dCmpBytesRoutine(): unknown {
  return xaAirRtSExpand(
    [
      sym("def"),
      sym("rt_w1d_cmp_bytes"),
      [[sym("a"), [sym("slice"), sym("u8")]], [sym("b"), [sym("slice"), sym("u8")]]],
      sym("->"),
      sym("i64"),
      [
        sym("let*"),
        [
          [sym("la"), sym("i64"), [sym("len"), sym("a")]],
          [sym("lb"), sym("i64"), [sym("len"), sym("b")]],
          [sym("lim"), sym("i64"), [sym("if"), [sym("<"), sym("la"), sym("lb")], sym("la"), sym("lb")]],
          [
            sym("tie"),
            sym("i64"),
            [
              sym("if"),
              [sym("<"), sym("la"), sym("lb")],
              -1n,
              [sym("if"), [sym(">"), sym("la"), sym("lb")], 1n, 0n]
            ]
          ],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym(">="), sym("lim"), 8n],
          [
            sym("let*"),
            [[sym("last"), sym("i64"), [sym("-"), sym("lim"), 8n]]],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("last")],
              [
                sym("if"),
                [sym("!="), [sym("load-u64"), sym("a"), sym("i")], [sym("load-u64"), sym("b"), sym("i")]],
                [sym("break")]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
            ],
            [sym("if"), [sym(">"), sym("i"), sym("last")], [sym("set!"), sym("i"), sym("last")]],
            [
              sym("let*"),
              [
                [sym("wa"), sym("i64"), [sym("load-u64"), sym("a"), sym("i")]],
                [sym("wb"), sym("i64"), [sym("load-u64"), sym("b"), sym("i")]],
                [sym("x"), sym("i64"), [sym("bit-xor"), sym("wa"), sym("wb")]]
              ],
              [
                sym("if"),
                [sym("!="), sym("x"), 0n],
                [
                  sym("let*"),
                  [
                    [sym("low7"), sym("i64"), 9187201950435737471n],
                    [
                      sym("y"),
                      sym("i64"),
                      [
                        sym("bit-and"),
                        [sym("bit-or"), [sym("+"), [sym("bit-and"), sym("x"), sym("low7")], sym("low7")], sym("x")],
                        [sym("bit-xor"), sym("low7"), -1n]
                      ]
                    ],
                    [sym("f"), sym("i64"), [sym("bit-and"), sym("y"), [sym("-"), 0n, sym("y")]]],
                    [sym("m"), sym("i64"), [sym("-"), [sym("shl"), sym("f"), 1n], 1n]]
                  ],
                  [
                    sym("return"),
                    [
                      sym("if"),
                      [sym("u<"), [sym("bit-and"), sym("wa"), sym("m")], [sym("bit-and"), sym("wb"), sym("m")]],
                      -1n,
                      1n
                    ]
                  ]
                ]
              ]
            ],
            [sym("return"), sym("tie")]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("lim")],
          [
            sym("let*"),
            [
              [sym("ca"), sym("i64"), [sym("at"), sym("a"), sym("i")]],
              [sym("cb"), sym("i64"), [sym("at"), sym("b"), sym("i")]]
            ],
            [
              sym("if"),
              [sym("!="), sym("ca"), sym("cb")],
              [sym("return"), [sym("if"), [sym("<"), sym("ca"), sym("cb")], -1n, 1n]]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("return"), sym("tie")]
      ]
    ]
  );
}

/**
 * Typed Alien-S raw byte-slice equality leaf (`rt_w1d_eq_bytes_raw`, 4-i64 flattened slice ABI, noguard).
 * Equal lengths of 8+ bytes compare 8-byte words, finishing with one overlapping word ending at `n`;
 * shorter slices use the checked byte loop. `n = (len a) = (len b)` and the loop conditions prove every access.
 * On x86-64 it tail-calls the 16-byte SSE2 compare rt_w1x_eq_bytes (same result, same read range).
 */
export function xaAirRtW1dEqBytesRawRoutine(): unknown {
  return xaAirRtW1dWithX64Arm(xaAirRtW1dEqBytesRawPortable(), [
    [
      sym("tailcall"),
      "rt_w1x_eq_bytes",
      sym("xa-s-base-a"),
      sym("xa-s-len-a"),
      sym("xa-s-base-b"),
      sym("xa-s-len-b")
    ]
  ]);
}

/**
 * Wraps a `(routine name params -> rets (attrs ...) stmts...)` form's statements as the portable arm of an
 * `(impl ...)` whose x86-64 arm is `x86-stmts`.
 */
export function xaAirRtW1dWithX64Arm(rform: unknown, x86Stmts: unknown): unknown {
  return append(
    [nth(0n, rform), nth(1n, rform), nth(2n, rform), nth(3n, rform), nth(4n, rform), nth(5n, rform)],
    [
      [
        sym("impl"),
        cons(sym("x86-64"), x86Stmts),
        cons(sym("portable"), tail(tail(tail(tail(tail(tail(rform)))))))
      ]
    ]
  );
}

/** The typed Alien-S portable body of `rt_w1d_eq_bytes_raw` (see xa-air-rt-w1d-eq-bytes-raw-routine). */
export function xaAirRtW1dEqBytesRawPortable(): unknown {
  return xaAirRtSExpand(
    [
      sym("def"),
      sym("rt_w1d_eq_bytes_raw"),
      [[sym("a"), [sym("slice"), sym("u8")]], [sym("b"), [sym("slice"), sym("u8")]]],
      sym("->"),
      sym("i64"),
      [
        sym("let*"),
        [[sym("n"), sym("i64"), [sym("len"), sym("a")]], [sym("i"), sym("i64"), 0n]],
        [sym("if"), [sym("!="), sym("n"), [sym("len"), sym("b")]], [sym("return"), 0n]],
        [
          sym("if"),
          [sym(">="), sym("n"), 8n],
          [
            sym("let*"),
            [[sym("last"), sym("i64"), [sym("-"), sym("n"), 8n]]],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("last")],
              [
                sym("if"),
                [sym("!="), [sym("load-u64"), sym("a"), sym("i")], [sym("load-u64"), sym("b"), sym("i")]],
                [sym("return"), 0n]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
            ],
            [
              sym("return"),
              [
                sym("if"),
                [sym("="), [sym("load-u64"), sym("a"), sym("last")], [sym("load-u64"), sym("b"), sym("last")]],
                1n,
                0n
              ]
            ]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("if"),
            [sym("!="), [sym("at"), sym("a"), sym("i")], [sym("at"), sym("b"), sym("i")]],
            [sym("return"), 0n]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("return"), 1n]
      ]
    ]
  );
}

/**
 * Returns Wave 1 Data persistent 32-way HAMT map routines, structural hashing,
 * FBIP in-place map updates, and total-order key sorting/range-lookup primitives.
 */
export function xaAirRtW1dMapRoutines(): unknown {
  return xaAppendFast(
    [
      [
        sym("routine"),
        "rt_w1d_hash_hnode",
        [[sym("hn"), sym("val")], [sym("d"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let*"),
          [
            [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]]],
            [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0n]],
            [sym("nslots"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n]],
            [sym("acc"), sym("i64"), 0n],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("nslots")],
            [
              sym("let*"),
              [
                [sym("el"), sym("val"), [sym("loadx"), sym("val"), sym("op"), sym("i"), 8n, 16n]],
                [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]]
              ],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("ew"), 7n], 1n],
                [
                  sym("let*"),
                  [
                    [sym("ep"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("ew"), 1n]]],
                    [
                      sym("hk"),
                      sym("i64"),
                      [sym("call"), "rt_w1d_hash_d", [sym("load"), sym("val"), sym("ep"), 8n], sym("d")]
                    ],
                    [
                      sym("hv"),
                      sym("i64"),
                      [sym("call"), "rt_w1d_hash_d", [sym("load"), sym("val"), sym("ep"), 16n], sym("d")]
                    ],
                    [
                      sym("p"),
                      sym("i64"),
                      [sym("*"), [sym("xor"), [sym("*"), sym("hk"), 1099511628211n], sym("hv")], 1099511628211n]
                    ]
                  ],
                  [sym("set!"), sym("acc"), [sym("+"), sym("acc"), sym("p")]]
                ],
                [
                  sym("set!"),
                  sym("acc"),
                  [sym("+"), sym("acc"), [sym("call"), "rt_w1d_hash_hnode", sym("el"), sym("d")]]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("ret"), sym("acc")]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_hash_bytes",
        [[sym("base"), sym("i64")], [sym("slen"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let*"),
          [
            [
              sym("seed"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]], 0n]
            ],
            [sym("k1"), sym("i64"), -1800455987208640293n],
            [sym("a0"), sym("i64"), [sym("xor"), [sym("xor"), -3750763034362895579n, sym("seed")], sym("slen")]],
            [
              sym("h"),
              sym("i64"),
              [sym("xor"), [sym("*"), sym("a0"), sym("k1")], [sym("umulh"), sym("a0"), sym("k1")]]
            ],
            [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("base")]],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("i"), 8n], sym("slen")],
            [
              sym("let*"),
              [
                [sym("w"), sym("i64"), [sym("xor"), [sym("load"), sym("i64"), sym("bp"), sym("i")], sym("seed")]],
                [sym("x"), sym("i64"), [sym("xor"), sym("h"), sym("k1")]]
              ],
              [
                sym("set!"),
                sym("h"),
                [sym("xor"), [sym("*"), sym("x"), sym("w")], [sym("umulh"), sym("x"), sym("w")]]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
            ]
          ],
          [
            sym("if"),
            [sym("<="), [sym("+"), sym("i"), 4n], sym("slen")],
            [
              sym("let*"),
              [
                [
                  sym("w"),
                  sym("i64"),
                  [sym("xor"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("bp"), sym("i")]], sym("seed")]
                ],
                [sym("x"), sym("i64"), [sym("xor"), sym("h"), sym("k1")]]
              ],
              [
                sym("set!"),
                sym("h"),
                [sym("xor"), [sym("*"), sym("x"), sym("w")], [sym("umulh"), sym("x"), sym("w")]]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 4n]]
            ]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("slen")],
            [
              sym("let*"),
              [
                [
                  sym("b"),
                  sym("i64"),
                  [sym("xor"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), sym("i")]], sym("seed")]
                ],
                [sym("x"), sym("i64"), [sym("xor"), sym("h"), sym("k1")]]
              ],
              [
                sym("set!"),
                sym("h"),
                [sym("xor"), [sym("*"), sym("x"), sym("b")], [sym("umulh"), sym("x"), sym("b")]]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [
            sym("let"),
            [[sym("xf"), sym("i64"), [sym("xor"), sym("h"), sym("seed")]]],
            [sym("ret"), [sym("xor"), [sym("*"), sym("xf"), sym("k1")], [sym("umulh"), sym("xf"), sym("k1")]]]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_mix_i64",
        [[sym("v"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let*"),
          [
            [
              sym("seed"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]], 0n]
            ],
            [sym("h0"), sym("i64"), [sym("xor"), [sym("xor"), sym("v"), sym("seed")], 5871781006564002453n]],
            [
              sym("h1"),
              sym("i64"),
              [sym("*"), [sym("xor"), sym("h0"), [sym("shr"), sym("h0"), 3n]], 1099511628211n]
            ],
            [
              sym("h2"),
              sym("i64"),
              [sym("*"), [sym("xor"), sym("h1"), [sym("shr"), sym("h1"), 33n]], 1099511628211n]
            ],
            [sym("h3"), sym("i64"), [sym("xor"), sym("h2"), [sym("shr"), sym("h2"), 29n]]]
          ],
          [sym("ret"), sym("h3")]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_hash_d",
        [[sym("x"), sym("val")], [sym("d"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let*"),
          [
            [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
            [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("tg"), 3n],
            [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 3n]], 16n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("tg"), 2n],
            [
              sym("let*"),
              [
                [sym("os"), sym("i64"), [sym("-"), sym("w"), 2n]],
                [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8n]]
              ],
              [sym("tailcall"), "rt_w1d_hash_bytes", [sym("+"), sym("os"), 16n], sym("slen")]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("tg"), 4n],
            [
              sym("tailcall"),
              "rt_w1d_mix_i64",
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 4n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("tg"), 0n], [sym("=="), sym("tg"), 7n]],
            [sym("tailcall"), "rt_w1d_mix_i64", sym("w")]
          ],
          [
            sym("if"),
            [sym("=="), sym("tg"), 6n],
            [
              sym("let*"),
              [
                [sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 6n]]],
                [sym("sign"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 8n]],
                [sym("nl"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 16n]],
                [sym("h"), sym("i64"), [sym("*"), [sym("xor"), -3750763034362895579n, sym("sign")], 1099511628211n]],
                [sym("i"), sym("i64"), 0n]
              ],
              [sym("set!"), sym("h"), [sym("*"), [sym("xor"), sym("h"), sym("nl")], 1099511628211n]],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("nl")],
                [
                  sym("let"),
                  [
                    [
                      sym("limb"),
                      sym("i64"),
                      [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("bp"), sym("i"), 4n, 24n]]
                    ]
                  ],
                  [sym("set!"), sym("h"), [sym("*"), [sym("xor"), sym("h"), sym("limb")], 1099511628211n]],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ]
              ],
              [sym("ret"), sym("h")]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("tg"), 1n],
            [
              sym("progn"),
              [sym("if"), [sym("<="), sym("d"), 0n], [sym("ret"), -3750763034362895579n]],
              [
                sym("let*"),
                [
                  [sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 1n]]],
                  [
                    sym("h1"),
                    sym("i64"),
                    [sym("call"), "rt_w1d_hash_d", [sym("load"), sym("val"), sym("pp"), 8n], [sym("-"), sym("d"), 1n]]
                  ],
                  [
                    sym("h2"),
                    sym("i64"),
                    [sym("call"), "rt_w1d_hash_d", [sym("load"), sym("val"), sym("pp"), 16n], [sym("-"), sym("d"), 1n]]
                  ],
                  [sym("m"), sym("i64"), [sym("*"), [sym("xor"), sym("h1"), -7046029254386353131n], 1099511628211n]]
                ],
                [sym("ret"), [sym("*"), [sym("xor"), sym("h2"), sym("m")], 1099511628211n]]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("tg"), 5n],
            [
              sym("let*"),
              [
                [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]],
                [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0n]],
                [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
              ],
              [
                sym("if"),
                [sym("=="), sym("sub"), 216n],
                [
                  sym("let"),
                  [[sym("bits"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8n]]],
                  [sym("if"), [sym("=="), [sym("shl"), sym("bits"), 1n], 0n], [sym("set!"), sym("bits"), 0n]],
                  [sym("tailcall"), "rt_w1d_mix_i64", sym("bits")]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("sub"), 72n],
                [sym("tailcall"), "rt_w1d_mix_i64", [sym("load"), sym("i64"), sym("op"), 8n]]
              ],
              [sym("if"), [sym("=="), sym("sub"), 176n], [sym("tailcall"), "rt_w1d_mix_i64", 45061n]],
              [
                sym("if"),
                [sym("=="), sym("sub"), 200n],
                [
                  sym("let*"),
                  [
                    [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("op"), 8n]],
                    [sym("off"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 16n]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 24n]],
                    [sym("bos"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n]]
                  ],
                  [
                    sym("tailcall"),
                    "rt_w1d_hash_bytes",
                    [sym("+"), [sym("+"), sym("bos"), 16n], sym("off")],
                    sym("slen")
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("sub"), 168n],
                [
                  sym("progn"),
                  [sym("if"), [sym("<="), sym("d"), 0n], [sym("ret"), -3750763034362895579n]],
                  [
                    sym("let*"),
                    [
                      [sym("cnt"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8n]],
                      [sym("root"), sym("val"), [sym("load"), sym("val"), sym("op"), 16n]],
                      [
                        sym("base_h"),
                        sym("i64"),
                        [sym("xor"), [sym("*"), sym("cnt"), 1099511628211n], -7046029254386353131n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), [sym("val->i64"), sym("root")], 7n],
                      [sym("ret"), sym("base_h")],
                      [
                        sym("ret"),
                        [sym("+"), sym("base_h"), [sym("call"), "rt_w1d_hash_hnode", sym("root"), [sym("-"), sym("d"), 1n]]]
                      ]
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("sub"), 104n],
                [
                  sym("progn"),
                  [sym("if"), [sym("<="), sym("d"), 0n], [sym("ret"), -3750763034362895579n]],
                  [
                    sym("let*"),
                    [
                      [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8n]],
                      [sym("lim"), sym("i64"), [sym("if"), [sym("<"), sym("n"), 32n], sym("n"), 32n]],
                      [sym("h"), sym("i64"), [sym("*"), [sym("xor"), -3750763034362895579n, sym("n")], 1099511628211n]],
                      [sym("i"), sym("i64"), 0n]
                    ],
                    [
                      sym("while"),
                      [sym("<"), sym("i"), sym("lim")],
                      [
                        sym("let"),
                        [
                          [
                            sym("eh"),
                            sym("i64"),
                            [
                              sym("call"),
                              "rt_w1d_hash_d",
                              [sym("loadx"), sym("val"), sym("op"), sym("i"), 8n, 16n],
                              [sym("-"), sym("d"), 1n]
                            ]
                          ]
                        ],
                        [sym("set!"), sym("h"), [sym("*"), [sym("xor"), sym("h"), sym("eh")], 1099511628211n]],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                      ]
                    ],
                    [sym("ret"), sym("h")]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("sub"), 136n], [sym("=="), sym("sub"), 56n]],
                [
                  sym("let*"),
                  [
                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8n]],
                    [sym("lim"), sym("i64"), [sym("if"), [sym("<"), sym("n"), 32n], sym("n"), 32n]],
                    [sym("h"), sym("i64"), [sym("*"), [sym("xor"), -3750763034362895579n, sym("sub")], 1099511628211n]],
                    [sym("i"), sym("i64"), 0n]
                  ],
                  [sym("set!"), sym("h"), [sym("*"), [sym("xor"), sym("h"), sym("n")], 1099511628211n]],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), sym("lim")],
                    [
                      sym("let"),
                      [[sym("v"), sym("i64"), [sym("loadx"), sym("i64"), sym("op"), sym("i"), 8n, 16n]]],
                      [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("sub"), 56n], [sym("=="), [sym("shl"), sym("v"), 1n], 0n]],
                        [sym("set!"), sym("v"), 0n]
                      ],
                      [sym("set!"), sym("h"), [sym("*"), [sym("xor"), sym("h"), sym("v")], 1099511628211n]],
                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                    ]
                  ],
                  [sym("ret"), sym("h")]
                ]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("sub"), 88n],
                  [sym("=="), sym("sub"), 184n],
                  [sym("=="), sym("sub"), 248n]
                ],
                [
                  sym("let*"),
                  [
                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8n]],
                    [sym("lim"), sym("i64"), [sym("if"), [sym("<"), sym("n"), 32n], sym("n"), 32n]],
                    [sym("h"), sym("i64"), [sym("*"), [sym("xor"), -3750763034362895579n, sym("sub")], 1099511628211n]],
                    [sym("i"), sym("i64"), 0n]
                  ],
                  [sym("set!"), sym("h"), [sym("*"), [sym("xor"), sym("h"), sym("n")], 1099511628211n]],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), sym("lim")],
                    [
                      sym("let"),
                      [[sym("ev"), sym("i64"), 0n]],
                      [
                        sym("if"),
                        [sym("=="), sym("sub"), 248n],
                        [
                          sym("set!"),
                          sym("ev"),
                          [sym("zext"), sym("i64"), [sym("loadx"), sym("i8"), sym("op"), sym("i"), 1n, 16n]]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("sub"), 184n],
                          [
                            sym("set!"),
                            sym("ev"),
                            [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("op"), sym("i"), 4n, 16n]]
                          ],
                          [
                            sym("progn"),
                            [
                              sym("set!"),
                              sym("ev"),
                              [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("op"), sym("i"), 4n, 16n]]
                            ],
                            [sym("if"), [sym("=="), [sym("shl"), sym("ev"), 33n], 0n], [sym("set!"), sym("ev"), 0n]]
                          ]
                        ]
                      ],
                      [sym("set!"), sym("h"), [sym("*"), [sym("xor"), sym("h"), sym("ev")], 1099511628211n]],
                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                    ]
                  ],
                  [sym("ret"), sym("h")]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("sub"), 120n], [sym("=="), sym("sub"), 152n]],
                [
                  sym("progn"),
                  [sym("if"), [sym("<="), sym("d"), 0n], [sym("ret"), -3750763034362895579n]],
                  [
                    sym("let*"),
                    [
                      [sym("op_i"), sym("i64"), [sym("-"), sym("w"), 5n]],
                      [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 8n], 3n]],
                      [sym("lim"), sym("i64"), [sym("if"), [sym("<"), sym("n"), 32n], sym("n"), 32n]],
                      [sym("h"), sym("i64"), [sym("*"), [sym("xor"), -3750763034362895579n, sym("n")], 1099511628211n]],
                      [sym("i"), sym("i64"), 1n]
                    ],
                    [
                      sym("if"),
                      [sym(">"), sym("lim"), 0n],
                      [
                        sym("let"),
                        [
                          [
                            sym("s0h"),
                            sym("i64"),
                            [
                              sym("call"),
                              "rt_w1d_hash_d",
                              [sym("load"), sym("val"), [sym("i64->ptr"), sym("op_i")], 8n],
                              [sym("-"), sym("d"), 1n]
                            ]
                          ]
                        ],
                        [sym("set!"), sym("h"), [sym("*"), [sym("xor"), sym("h"), sym("s0h")], 1099511628211n]]
                      ]
                    ],
                    [
                      sym("while"),
                      [sym("<"), sym("i"), sym("lim")],
                      [
                        sym("let"),
                        [
                          [
                            sym("rv"),
                            sym("i64"),
                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("op_i")], sym("i"), 8n, 8n]
                          ],
                          [sym("eh"), sym("i64"), 0n]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("sub"), 120n],
                          [
                            sym("let"),
                            [[sym("bits"), sym("i64"), sym("rv")]],
                            [sym("if"), [sym("=="), [sym("shl"), sym("bits"), 1n], 0n], [sym("set!"), sym("bits"), 0n]],
                            [sym("set!"), sym("eh"), [sym("call"), "rt_w1d_mix_i64", sym("bits")]]
                          ],
                          [
                            sym("if"),
                            [sym("=="), [sym("sar"), [sym("shl"), sym("rv"), 3n], 3n], sym("rv")],
                            [sym("set!"), sym("eh"), [sym("call"), "rt_w1d_mix_i64", [sym("shl"), sym("rv"), 3n]]],
                            [
                              sym("let*"),
                              [
                                [sym("sign"), sym("i64"), [sym("if"), [sym(">"), sym("rv"), 0n], 1n, -1n]],
                                [
                                  sym("mag"),
                                  sym("i64"),
                                  [sym("if"), [sym(">"), sym("rv"), 0n], sym("rv"), [sym("-"), 0n, sym("rv")]]
                                ],
                                [sym("l0"), sym("i64"), [sym("and"), sym("mag"), 4294967295n]],
                                [sym("l1"), sym("i64"), [sym("shr"), sym("mag"), 32n]],
                                [
                                  sym("bh0"),
                                  sym("i64"),
                                  [sym("*"), [sym("xor"), -3750763034362895579n, sym("sign")], 1099511628211n]
                                ],
                                [sym("bh1"), sym("i64"), [sym("*"), [sym("xor"), sym("bh0"), 2n], 1099511628211n]],
                                [sym("bh2"), sym("i64"), [sym("*"), [sym("xor"), sym("bh1"), sym("l0")], 1099511628211n]]
                              ],
                              [sym("set!"), sym("eh"), [sym("*"), [sym("xor"), sym("bh2"), sym("l1")], 1099511628211n]]
                            ]
                          ]
                        ],
                        [sym("set!"), sym("h"), [sym("*"), [sym("xor"), sym("h"), sym("eh")], 1099511628211n]],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                      ]
                    ],
                    [sym("ret"), sym("h")]
                  ]
                ]
              ],
              [sym("tailcall"), "rt_w1d_mix_i64", sym("sub")]
            ]
          ],
          [sym("tailcall"), "rt_w1d_mix_i64", sym("w")]
        ]
      ],
      [
        sym("routine"),
        "rt_val_hash",
        [[sym("x"), sym("val")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [sym("tailcall"), "rt_w1d_hash_d", sym("x"), 16n]
      ],
      [
        sym("routine"),
        "rt_w1d_map_alloc",
        [[sym("cnt"), sym("i64")], [sym("root"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let*"),
          [
            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 24n]],
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
          ],
          [sym("store"), sym("i64"), sym("pp"), 0n, 6312n],
          [sym("store"), sym("i64"), sym("pp"), 8n, sym("cnt")],
          [sym("store"), sym("val"), sym("pp"), 16n, sym("root")],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_hnode_mk1",
        [[sym("bmap"), sym("i64")], [sym("s0"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let*"),
          [
            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 24n]],
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
          ],
          [sym("store"), sym("i64"), sym("pp"), 0n, 6376n],
          [sym("store"), sym("i64"), sym("pp"), 8n, sym("bmap")],
          [sym("store"), sym("val"), sym("pp"), 16n, sym("s0")],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_hnode_mk2",
        [[sym("bmap"), sym("i64")], [sym("s0"), sym("val")], [sym("s1"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let*"),
          [
            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32n]],
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
          ],
          [sym("store"), sym("i64"), sym("pp"), 0n, 8424n],
          [sym("store"), sym("i64"), sym("pp"), 8n, sym("bmap")],
          [sym("store"), sym("val"), sym("pp"), 16n, sym("s0")],
          [sym("store"), sym("val"), sym("pp"), 24n, sym("s1")],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_hnode_replace",
        [[sym("hn"), sym("val")], [sym("idx"), sym("i64")], [sym("newel"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let*"),
          [
            [
              sym("totb"),
              sym("i64"),
              [
                sym("shr"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]], 0n],
                8n
              ]
            ],
            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
            [sym("src"), sym("i64"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]]
          ],
          [
            sym("if"),
            [sym("<"), sym("totb"), 64n],
            [
              sym("let"),
              [
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
                [sym("k"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("k"), 8n], sym("totb")],
                [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("totb")],
                [sym("store"), sym("i8"), sym("dp"), sym("k"), [sym("load"), sym("i8"), sym("sp"), sym("k")]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
              ]
            ],
            [sym("memcpy"), [sym("i64->ptr"), sym("p")], [sym("i64->ptr"), sym("src")], sym("totb")]
          ],
          [sym("storex"), sym("val"), [sym("i64->ptr"), sym("p")], sym("idx"), 8n, 16n, sym("newel")],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_hnode_insert",
        [
          [sym("hn"), sym("val")],
          [sym("idx"), sym("i64")],
          [sym("newel"), sym("val")],
          [sym("nbmap"), sym("i64")]
        ],
        sym("->"),
        [sym("val")],
        [
          sym("let*"),
          [
            [
              sym("old_totb"),
              sym("i64"),
              [
                sym("shr"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]], 0n],
                8n
              ]
            ],
            [sym("nslots"), sym("i64"), [sym("shr"), [sym("-"), sym("old_totb"), 16n], 3n]],
            [sym("new_totb"), sym("i64"), [sym("+"), sym("old_totb"), 8n]],
            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("new_totb")]],
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
            [sym("src"), sym("i64"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]]
          ],
          [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("new_totb"), 8n], 232n]],
          [sym("store"), sym("i64"), sym("pp"), 8n, sym("nbmap")],
          [
            sym("if"),
            [sym(">"), sym("idx"), 0n],
            [
              sym("let"),
              [[sym("nb"), sym("i64"), [sym("*"), sym("idx"), 8n]]],
              [
                sym("if"),
                [sym("<"), sym("nb"), 64n],
                [
                  sym("let"),
                  [
                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("p"), 16n]]],
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("src"), 16n]]],
                    [sym("k"), sym("i64"), 0n]
                  ],
                  [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("k"), 8n], sym("nb")],
                    [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("k"), sym("nb")],
                    [sym("store"), sym("i8"), sym("dp"), sym("k"), [sym("load"), sym("i8"), sym("sp"), sym("k")]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                  ]
                ],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), [sym("+"), sym("p"), 16n]],
                  [sym("i64->ptr"), [sym("+"), sym("src"), 16n]],
                  sym("nb")
                ]
              ]
            ]
          ],
          [sym("storex"), sym("val"), sym("pp"), sym("idx"), 8n, 16n, sym("newel")],
          [
            sym("let"),
            [[sym("tail"), sym("i64"), [sym("-"), sym("nslots"), sym("idx")]]],
            [
              sym("if"),
              [sym(">"), sym("tail"), 0n],
              [
                sym("let"),
                [[sym("nb"), sym("i64"), [sym("*"), sym("tail"), 8n]]],
                [
                  sym("if"),
                  [sym("<"), sym("nb"), 64n],
                  [
                    sym("let"),
                    [
                      [
                        sym("dp"),
                        sym("ptr"),
                        [sym("i64->ptr"), [sym("+"), sym("p"), [sym("+"), 24n, [sym("*"), sym("idx"), 8n]]]]
                      ],
                      [
                        sym("sp"),
                        sym("ptr"),
                        [sym("i64->ptr"), [sym("+"), sym("src"), [sym("+"), 16n, [sym("*"), sym("idx"), 8n]]]]
                      ],
                      [sym("k"), sym("i64"), 0n]
                    ],
                    [
                      sym("while"),
                      [sym("<="), [sym("+"), sym("k"), 8n], sym("nb")],
                      [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                    ],
                    [
                      sym("while"),
                      [sym("<"), sym("k"), sym("nb")],
                      [sym("store"), sym("i8"), sym("dp"), sym("k"), [sym("load"), sym("i8"), sym("sp"), sym("k")]],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                    ]
                  ],
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), sym("p"), [sym("+"), 24n, [sym("*"), sym("idx"), 8n]]]],
                    [sym("i64->ptr"), [sym("+"), sym("src"), [sym("+"), 16n, [sym("*"), sym("idx"), 8n]]]],
                    sym("nb")
                  ]
                ]
              ]
            ]
          ],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_hnode_remove",
        [[sym("hn"), sym("val")], [sym("idx"), sym("i64")], [sym("nbmap"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [
          sym("let*"),
          [
            [
              sym("old_totb"),
              sym("i64"),
              [
                sym("shr"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]], 0n],
                8n
              ]
            ],
            [sym("nslots"), sym("i64"), [sym("shr"), [sym("-"), sym("old_totb"), 16n], 3n]],
            [sym("new_totb"), sym("i64"), [sym("-"), sym("old_totb"), 8n]],
            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("new_totb")]],
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
            [sym("src"), sym("i64"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]]
          ],
          [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("new_totb"), 8n], 232n]],
          [sym("store"), sym("i64"), sym("pp"), 8n, sym("nbmap")],
          [
            sym("if"),
            [sym(">"), sym("idx"), 0n],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), sym("p"), 16n]],
              [sym("i64->ptr"), [sym("+"), sym("src"), 16n]],
              [sym("*"), sym("idx"), 8n]
            ]
          ],
          [
            sym("let"),
            [[sym("tail"), sym("i64"), [sym("-"), [sym("-"), sym("nslots"), sym("idx")], 1n]]],
            [
              sym("if"),
              [sym(">"), sym("tail"), 0n],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("p"), [sym("+"), 16n, [sym("*"), sym("idx"), 8n]]]],
                [sym("i64->ptr"), [sym("+"), sym("src"), [sym("+"), 24n, [sym("*"), sym("idx"), 8n]]]],
                [sym("*"), sym("tail"), 8n]
              ]
            ]
          ],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_hnode_merge2",
        [
          [sym("p0"), sym("val")],
          [sym("p1"), sym("val")],
          [sym("h0"), sym("i64")],
          [sym("h1"), sym("i64")],
          [sym("sh"), sym("i64")]
        ],
        sym("->"),
        [sym("val")],
        [
          sym("if"),
          [sym(">="), sym("sh"), 65n],
          [sym("tailcall"), "rt_w1d_hnode_mk2", 4294967296n, sym("p0"), sym("p1")]
        ],
        [
          sym("let"),
          [
            [sym("i0"), sym("i64"), [sym("and"), [sym("shr"), sym("h0"), sym("sh")], 31n]],
            [sym("i1"), sym("i64"), [sym("and"), [sym("shr"), sym("h1"), sym("sh")], 31n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("i0"), sym("i1")],
            [
              sym("let"),
              [
                [
                  sym("sub"),
                  sym("val"),
                  [
                    sym("call"),
                    "rt_w1d_hnode_merge2",
                    sym("p0"),
                    sym("p1"),
                    sym("h0"),
                    sym("h1"),
                    [sym("+"), sym("sh"), 5n]
                  ]
                ]
              ],
              [sym("tailcall"), "rt_w1d_hnode_mk1", [sym("shl"), 1n, sym("i0")], sym("sub")]
            ]
          ],
          [
            sym("let"),
            [[sym("bm"), sym("i64"), [sym("or"), [sym("shl"), 1n, sym("i0")], [sym("shl"), 1n, sym("i1")]]]],
            [
              sym("if"),
              [sym("<"), sym("i0"), sym("i1")],
              [sym("tailcall"), "rt_w1d_hnode_mk2", sym("bm"), sym("p0"), sym("p1")],
              [sym("tailcall"), "rt_w1d_hnode_mk2", sym("bm"), sym("p1"), sym("p0")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_map_find_pair",
        [[sym("m"), sym("val")], [sym("k"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [
            [
              sym("cur"),
              sym("val"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("m")], 5n]], 16n]
            ]
          ],
          [sym("if"), [sym("=="), [sym("val->i64"), sym("cur")], 7n], [sym("ret"), [sym("i64->val"), 0n]]],
          [
            sym("let"),
            [[sym("h"), sym("i64"), [sym("call"), "rt_val_hash", sym("k")]], [sym("sh"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let*"),
                [
                  [sym("cp_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("cur")], 5n]],
                  [sym("bm"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cp_i")], 8n]]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("bm"), 4294967296n], 0n],
                  [
                    sym("let*"),
                    [
                      [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cp_i")], 0n]],
                      [sym("ns"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n]],
                      [sym("i"), sym("i64"), 0n]
                    ],
                    [
                      sym("while"),
                      [sym("<"), sym("i"), sym("ns")],
                      [
                        sym("let*"),
                        [
                          [
                            sym("pr"),
                            sym("val"),
                            [
                              sym("loadx"),
                              sym("val"),
                              [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 5n]],
                              sym("i"),
                              8n,
                              16n
                            ]
                          ],
                          [
                            sym("pk"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pr")], 1n]], 8n]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("!="), [sym("call"), "rt_w1d_key_eq", sym("pk"), sym("k")], 0n],
                          [sym("ret"), sym("pr")]
                        ]
                      ],
                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                    ],
                    [sym("ret"), [sym("i64->val"), 0n]]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [sym("bit_idx"), sym("i64"), [sym("and"), [sym("shr"), sym("h"), sym("sh")], 31n]],
                    [sym("bit"), sym("i64"), [sym("shl"), 1n, sym("bit_idx")]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("bm"), sym("bit")], 0n],
                    [sym("ret"), [sym("i64->val"), 0n]]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("slot_idx"), sym("i64"), [sym("popcnt"), [sym("and"), sym("bm"), [sym("-"), sym("bit"), 1n]]]],
                      [
                        sym("el"),
                        sym("val"),
                        [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("cp_i")], sym("slot_idx"), 8n, 16n]
                      ],
                      [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]]
                    ],
                    [
                      sym("if"),
                      [sym("=="), [sym("and"), sym("ew"), 7n], 1n],
                      [
                        sym("let"),
                        [[sym("pk"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ew"), 1n]], 8n]]],
                        [
                          sym("if"),
                          [sym("!="), [sym("call"), "rt_w1d_key_eq", sym("pk"), sym("k")], 0n],
                          [sym("ret"), sym("el")],
                          [sym("ret"), [sym("i64->val"), 0n]]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("cur"), sym("el")],
                    [sym("set!"), sym("sh"), [sym("+"), sym("sh"), 5n]]
                  ]
                ]
              ]
            ],
            [sym("ret"), [sym("i64->val"), 0n]]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_hnode_subset",
        [[sym("hn"), sym("val")], [sym("m2"), sym("val")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let*"),
          [
            [
              sym("hdr"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]], 0n]
            ],
            [sym("ns"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n]],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("ns")],
            [
              sym("let*"),
              [
                [
                  sym("el"),
                  sym("val"),
                  [
                    sym("loadx"),
                    sym("val"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]],
                    sym("i"),
                    8n,
                    16n
                  ]
                ],
                [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]]
              ],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("ew"), 7n], 1n],
                [
                  sym("let*"),
                  [
                    [sym("pr_i"), sym("i64"), [sym("-"), sym("ew"), 1n]],
                    [sym("k"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("pr_i")], 8n]],
                    [sym("v1"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("pr_i")], 16n]],
                    [sym("f"), sym("val"), [sym("call"), "rt_w1d_map_find_pair", sym("m2"), sym("k")]]
                  ],
                  [sym("if"), [sym("=="), [sym("val->i64"), sym("f")], 0n], [sym("ret"), 0n]],
                  [
                    sym("let"),
                    [
                      [
                        sym("v2"),
                        sym("val"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("f")], 1n]], 16n]
                      ]
                    ],
                    [sym("if"), [sym("=="), [sym("call"), "rt_equal_bool", sym("v1"), sym("v2")], 0n], [sym("ret"), 0n]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("call"), "rt_w1d_hnode_subset", sym("el"), sym("m2")], 0n],
                  [sym("ret"), 0n]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("ret"), 1n]
        ]
      ],
      [
        sym("routine"),
        "rt_b_make_map",
        null,
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("ret"),
          [sym("i64->val"), [sym("or"), [sym("val->i64"), [sym("data"), "rt_d_empty_map_raw"]], 5n]]
        ]
      ],
      [
        sym("routine"),
        "rt_b_mapp",
        [[sym("x"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
          [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 5n], [sym("ret"), [null]]],
          [
            sym("let"),
            [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n]]],
            [sym("ret"), [sym("if"), [sym("=="), [sym("and"), sym("hdr"), 248n], 168n], [sym("true")], [null]]]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_map_len",
        [[sym("m"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("op"), 0n], 248n], 168n],
              [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), sym("op"), 8n], 3n]]]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_map_get_raw",
        [[sym("m"), sym("val")], [sym("k"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("f"), sym("val"), [sym("call"), "rt_w1d_map_find_pair", sym("m"), sym("k")]]],
          [
            sym("if"),
            [sym("=="), [sym("val->i64"), sym("f")], 0n],
            [sym("ret"), [null]],
            [
              sym("ret"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("f")], 1n]], 16n]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_map_has_raw",
        [[sym("m"), sym("val")], [sym("k"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("f"), sym("val"), [sym("call"), "rt_w1d_map_find_pair", sym("m"), sym("k")]]],
          [sym("ret"), [sym("if"), [sym("=="), [sym("val->i64"), sym("f")], 0n], [null], [sym("true")]]]
        ]
      ],
      [
        sym("routine"),
        "rt_b_map_get",
        [[sym("m"), sym("val")], [sym("k"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              168n
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
          ],
          [sym("tailcall"), "rt_b_map_get_raw", sym("m"), sym("k")]
        ]
      ],
      [
        sym("routine"),
        "rt_b_map_has",
        [[sym("m"), sym("val")], [sym("k"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              168n
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
          ],
          [sym("tailcall"), "rt_b_map_has_raw", sym("m"), sym("k")]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_map_sym_find",
        [[sym("m"), sym("val")], [sym("symk"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let*"),
          [
            [sym("mp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("m")], 5n]]],
            [sym("cur"), sym("val"), [sym("load"), sym("val"), sym("mp"), 16n]],
            [sym("kw"), sym("i64"), [sym("val->i64"), sym("symk")]]
          ],
          [sym("if"), [sym("=="), [sym("val->i64"), sym("cur")], 7n], [sym("ret"), [sym("i64->val"), 0n]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("kw"), 7n], 3n],
            [sym("tailcall"), "rt_w1d_map_find_pair", sym("m"), sym("symk")]
          ],
          [
            sym("let"),
            [
              [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("kw"), 3n]], 16n]],
              [sym("sh"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let*"),
                [
                  [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 5n]]],
                  [sym("bm"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("bm"), 4294967296n], 0n],
                  [
                    sym("let*"),
                    [
                      [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]],
                      [sym("ns"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n]],
                      [sym("i"), sym("i64"), 0n]
                    ],
                    [
                      sym("while"),
                      [sym("<"), sym("i"), sym("ns")],
                      [
                        sym("let*"),
                        [
                          [sym("pr"), sym("val"), [sym("loadx"), sym("val"), sym("cp"), sym("i"), 8n, 16n]],
                          [
                            sym("pk"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pr")], 1n]], 8n]
                          ]
                        ],
                        [sym("if"), [sym("=="), [sym("val->i64"), sym("pk")], sym("kw")], [sym("ret"), sym("pr")]]
                      ],
                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                    ],
                    [sym("ret"), [sym("i64->val"), 0n]]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [sym("bit_idx"), sym("i64"), [sym("and"), [sym("shr"), sym("h"), sym("sh")], 31n]],
                    [sym("bit"), sym("i64"), [sym("shl"), 1n, sym("bit_idx")]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("bm"), sym("bit")], 0n],
                    [sym("ret"), [sym("i64->val"), 0n]]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("slot_idx"), sym("i64"), [sym("popcnt"), [sym("and"), sym("bm"), [sym("-"), sym("bit"), 1n]]]],
                      [sym("el"), sym("val"), [sym("loadx"), sym("val"), sym("cp"), sym("slot_idx"), 8n, 16n]],
                      [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]]
                    ],
                    [
                      sym("if"),
                      [sym("=="), [sym("and"), sym("ew"), 7n], 1n],
                      [
                        sym("let"),
                        [[sym("pk"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ew"), 1n]], 8n]]],
                        [
                          sym("if"),
                          [sym("=="), [sym("val->i64"), sym("pk")], sym("kw")],
                          [sym("ret"), sym("el")],
                          [sym("ret"), [sym("i64->val"), 0n]]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("cur"), sym("el")],
                    [sym("set!"), sym("sh"), [sym("+"), sym("sh"), 5n]]
                  ]
                ]
              ]
            ],
            [sym("ret"), [sym("i64->val"), 0n]]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_map_get_sym_raw",
        [[sym("m"), sym("val")], [sym("k"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("f"), sym("val"), [sym("call"), "rt_w1d_map_sym_find", sym("m"), sym("k")]]],
          [
            sym("if"),
            [sym("=="), [sym("val->i64"), sym("f")], 0n],
            [sym("ret"), [null]],
            [
              sym("ret"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("f")], 1n]], 16n]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_map_has_sym_raw",
        [[sym("m"), sym("val")], [sym("k"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("f"), sym("val"), [sym("call"), "rt_w1d_map_sym_find", sym("m"), sym("k")]]],
          [sym("ret"), [sym("if"), [sym("=="), [sym("val->i64"), sym("f")], 0n], [null], [sym("true")]]]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_hnode_put",
        [
          [sym("hn"), sym("val")],
          [sym("h"), sym("i64")],
          [sym("sh"), sym("i64")],
          [sym("k"), sym("val")],
          [sym("v"), sym("val")]
        ],
        sym("->"),
        [sym("val"), sym("i64")],
        [
          sym("let"),
          [
            [
              sym("bm"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("bm"), 4294967296n], 0n],
            [
              sym("let*"),
              [
                [
                  sym("hdr"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]], 0n]
                ],
                [sym("ns"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n]],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("ns")],
                [
                  sym("let*"),
                  [
                    [
                      sym("pr"),
                      sym("val"),
                      [
                        sym("loadx"),
                        sym("val"),
                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]],
                        sym("i"),
                        8n,
                        16n
                      ]
                    ],
                    [
                      sym("pk"),
                      sym("val"),
                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pr")], 1n]], 8n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("call"), "rt_w1d_key_eq", sym("pk"), sym("k")], 0n],
                    [
                      sym("let"),
                      [
                        [
                          sym("pv"),
                          sym("val"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pr")], 1n]], 16n]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), [sym("val->i64"), sym("pv")], [sym("val->i64"), sym("v")]],
                        [sym("ret"), sym("hn"), 0n]
                      ],
                      [
                        sym("let*"),
                        [
                          [sym("npr"), sym("val"), [sym("call"), "rt_b_cons", sym("k"), sym("v")]],
                          [sym("nhn"), sym("val"), [sym("call"), "rt_w1d_hnode_replace", sym("hn"), sym("i"), sym("npr")]]
                        ],
                        [sym("ret"), sym("nhn"), 0n]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [
                sym("let*"),
                [
                  [sym("npr"), sym("val"), [sym("call"), "rt_b_cons", sym("k"), sym("v")]],
                  [
                    sym("nhn"),
                    sym("val"),
                    [sym("call"), "rt_w1d_hnode_insert", sym("hn"), sym("ns"), sym("npr"), 4294967296n]
                  ]
                ],
                [sym("ret"), sym("nhn"), 1n]
              ]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("bit_idx"), sym("i64"), [sym("and"), [sym("shr"), sym("h"), sym("sh")], 31n]],
              [sym("bit"), sym("i64"), [sym("shl"), 1n, sym("bit_idx")]],
              [sym("slot_idx"), sym("i64"), [sym("popcnt"), [sym("and"), sym("bm"), [sym("-"), sym("bit"), 1n]]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("bm"), sym("bit")], 0n],
              [
                sym("let*"),
                [
                  [sym("npr"), sym("val"), [sym("call"), "rt_b_cons", sym("k"), sym("v")]],
                  [
                    sym("nhn"),
                    sym("val"),
                    [
                      sym("call"),
                      "rt_w1d_hnode_insert",
                      sym("hn"),
                      sym("slot_idx"),
                      sym("npr"),
                      [sym("or"), sym("bm"), sym("bit")]
                    ]
                  ]
                ],
                [sym("ret"), sym("nhn"), 1n]
              ]
            ],
            [
              sym("let*"),
              [
                [
                  sym("el"),
                  sym("val"),
                  [
                    sym("loadx"),
                    sym("val"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]],
                    sym("slot_idx"),
                    8n,
                    16n
                  ]
                ],
                [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ew"), 7n], 1n],
                [
                  sym("let-mv"),
                  [[sym("nc"), sym("val")], [sym("added"), sym("i64")]],
                  [
                    sym("call"),
                    "rt_w1d_hnode_put",
                    sym("el"),
                    sym("h"),
                    [sym("+"), sym("sh"), 5n],
                    sym("k"),
                    sym("v")
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("val->i64"), sym("nc")], [sym("val->i64"), sym("el")]],
                    [sym("ret"), sym("hn"), 0n]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("nhn"),
                        sym("val"),
                        [sym("call"), "rt_w1d_hnode_replace", sym("hn"), sym("slot_idx"), sym("nc")]
                      ]
                    ],
                    [sym("ret"), sym("nhn"), sym("added")]
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("pk"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ew"), 1n]], 8n]]],
                [
                  sym("if"),
                  [sym("!="), [sym("call"), "rt_w1d_key_eq", sym("pk"), sym("k")], 0n],
                  [
                    sym("let"),
                    [
                      [
                        sym("pv"),
                        sym("val"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("el")], 1n]], 16n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), [sym("val->i64"), sym("pv")], [sym("val->i64"), sym("v")]],
                      [sym("ret"), sym("hn"), 0n]
                    ],
                    [
                      sym("let*"),
                      [
                        [sym("npr"), sym("val"), [sym("call"), "rt_b_cons", sym("k"), sym("v")]],
                        [
                          sym("nhn"),
                          sym("val"),
                          [sym("call"), "rt_w1d_hnode_replace", sym("hn"), sym("slot_idx"), sym("npr")]
                        ]
                      ],
                      [sym("ret"), sym("nhn"), 0n]
                    ]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [sym("npr"), sym("val"), [sym("call"), "rt_b_cons", sym("k"), sym("v")]],
                    [
                      sym("h_old"),
                      sym("i64"),
                      [
                        sym("call"),
                        "rt_val_hash",
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("el")], 1n]], 8n]
                      ]
                    ],
                    [
                      sym("sub"),
                      sym("val"),
                      [
                        sym("call"),
                        "rt_w1d_hnode_merge2",
                        sym("el"),
                        sym("npr"),
                        sym("h_old"),
                        sym("h"),
                        [sym("+"), sym("sh"), 5n]
                      ]
                    ],
                    [
                      sym("nhn"),
                      sym("val"),
                      [sym("call"), "rt_w1d_hnode_replace", sym("hn"), sym("slot_idx"), sym("sub")]
                    ]
                  ],
                  [sym("ret"), sym("nhn"), 1n]
                ]
              ]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_map_put",
        [[sym("m"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              168n
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("h"), sym("i64"), [sym("call"), "rt_val_hash", sym("k")]],
              [
                sym("root"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("m")], 5n]], 16n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("val->i64"), sym("root")], 7n],
              [
                sym("let*"),
                [
                  [sym("pr"), sym("val"), [sym("call"), "rt_b_cons", sym("k"), sym("v")]],
                  [
                    sym("hn"),
                    sym("val"),
                    [sym("call"), "rt_w1d_hnode_mk1", [sym("shl"), 1n, [sym("and"), sym("h"), 31n]], sym("pr")]
                  ]
                ],
                [sym("tailcall"), "rt_w1d_map_alloc", 1n, sym("hn")]
              ]
            ],
            [
              sym("let-mv"),
              [[sym("nroot"), sym("val")], [sym("added"), sym("i64")]],
              [sym("call"), "rt_w1d_hnode_put", sym("root"), sym("h"), 0n, sym("k"), sym("v")],
              [
                sym("if"),
                [sym("=="), [sym("val->i64"), sym("nroot")], [sym("val->i64"), sym("root")]],
                [sym("ret"), sym("m")]
              ],
              [
                sym("let"),
                [
                  [
                    sym("cnt"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("m")], 5n]], 8n]
                  ]
                ],
                [sym("tailcall"), "rt_w1d_map_alloc", [sym("+"), sym("cnt"), sym("added")], sym("nroot")]
              ]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_fbip_hnode_put",
        [
          [sym("hn"), sym("val")],
          [sym("h"), sym("i64")],
          [sym("sh"), sym("i64")],
          [sym("k"), sym("val")],
          [sym("v"), sym("val")],
          [sym("own_lo"), sym("i64")]
        ],
        sym("->"),
        [sym("val"), sym("i64")],
        [
          sym("let"),
          [
            [
              sym("bm"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("bm"), 4294967296n], 0n],
            [
              sym("let*"),
              [
                [
                  sym("hdr"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]], 0n]
                ],
                [sym("ns"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n]],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("ns")],
                [
                  sym("let*"),
                  [
                    [
                      sym("pr"),
                      sym("val"),
                      [
                        sym("loadx"),
                        sym("val"),
                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]],
                        sym("i"),
                        8n,
                        16n
                      ]
                    ],
                    [
                      sym("pk"),
                      sym("val"),
                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pr")], 1n]], 8n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("call"), "rt_w1d_key_eq", sym("pk"), sym("k")], 0n],
                    [
                      sym("let"),
                      [
                        [
                          sym("pv"),
                          sym("val"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pr")], 1n]], 16n]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), [sym("val->i64"), sym("pv")], [sym("val->i64"), sym("v")]],
                        [sym("ret"), sym("hn"), 0n]
                      ],
                      [
                        sym("let*"),
                        [
                          [sym("ns0"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                          [sym("ab0"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
                          [sym("ne0"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                          [
                            sym("lo0a"),
                            sym("i64"),
                            [sym("select"), [sym("u<"), sym("ns0"), sym("ab0")], sym("ab0"), sym("ns0")]
                          ],
                          [
                            sym("lo0"),
                            sym("i64"),
                            [sym("select"), [sym("u<"), sym("lo0a"), sym("own_lo")], sym("own_lo"), sym("lo0a")]
                          ],
                          [
                            sym("nsz0"),
                            sym("i64"),
                            [sym("select"), [sym("u>"), sym("ne0"), sym("lo0")], [sym("-"), sym("ne0"), sym("lo0")], 0n]
                          ],
                          [sym("pr_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("pr")], 1n]]
                        ],
                        [
                          sym("if"),
                          [sym("u<"), [sym("-"), sym("pr_i"), sym("lo0")], sym("nsz0")],
                          [
                            sym("progn"),
                            [
                              sym("if"),
                              [sym("!="), [sym("val->i64"), sym("pk")], [sym("val->i64"), sym("k")]],
                              [sym("store"), sym("val"), [sym("i64->ptr"), sym("pr_i")], 8n, sym("k")]
                            ],
                            [sym("store"), sym("val"), [sym("i64->ptr"), sym("pr_i")], 16n, sym("v")],
                            [sym("ret"), sym("hn"), 0n]
                          ]
                        ]
                      ],
                      [
                        sym("let*"),
                        [
                          [sym("npr"), sym("val"), [sym("call"), "rt_b_cons", sym("k"), sym("v")]],
                          [sym("ns1"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                          [sym("ab1"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
                          [sym("ne1"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                          [
                            sym("lo1a"),
                            sym("i64"),
                            [sym("select"), [sym("u<"), sym("ns1"), sym("ab1")], sym("ab1"), sym("ns1")]
                          ],
                          [
                            sym("lo1"),
                            sym("i64"),
                            [sym("select"), [sym("u<"), sym("lo1a"), sym("own_lo")], sym("own_lo"), sym("lo1a")]
                          ],
                          [
                            sym("nsz1"),
                            sym("i64"),
                            [sym("select"), [sym("u>"), sym("ne1"), sym("lo1")], [sym("-"), sym("ne1"), sym("lo1")], 0n]
                          ],
                          [sym("hn_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]]
                        ],
                        [
                          sym("if"),
                          [sym("u<"), [sym("-"), sym("hn_i"), sym("lo1")], sym("nsz1")],
                          [
                            sym("progn"),
                            [sym("storex"), sym("val"), [sym("i64->ptr"), sym("hn_i")], sym("i"), 8n, 16n, sym("npr")],
                            [sym("ret"), sym("hn"), 0n]
                          ]
                        ],
                        [
                          sym("let"),
                          [[sym("nhn"), sym("val"), [sym("call"), "rt_w1d_hnode_replace", sym("hn"), sym("i"), sym("npr")]]],
                          [sym("ret"), sym("nhn"), 0n]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [
                sym("let*"),
                [
                  [sym("npr"), sym("val"), [sym("call"), "rt_b_cons", sym("k"), sym("v")]],
                  [
                    sym("nhn"),
                    sym("val"),
                    [sym("call"), "rt_w1d_hnode_insert", sym("hn"), sym("ns"), sym("npr"), 4294967296n]
                  ]
                ],
                [sym("ret"), sym("nhn"), 1n]
              ]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("bit_idx"), sym("i64"), [sym("and"), [sym("shr"), sym("h"), sym("sh")], 31n]],
              [sym("bit"), sym("i64"), [sym("shl"), 1n, sym("bit_idx")]],
              [sym("slot_idx"), sym("i64"), [sym("popcnt"), [sym("and"), sym("bm"), [sym("-"), sym("bit"), 1n]]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("bm"), sym("bit")], 0n],
              [
                sym("let*"),
                [
                  [sym("npr"), sym("val"), [sym("call"), "rt_b_cons", sym("k"), sym("v")]],
                  [
                    sym("nhn"),
                    sym("val"),
                    [
                      sym("call"),
                      "rt_w1d_hnode_insert",
                      sym("hn"),
                      sym("slot_idx"),
                      sym("npr"),
                      [sym("or"), sym("bm"), sym("bit")]
                    ]
                  ]
                ],
                [sym("ret"), sym("nhn"), 1n]
              ]
            ],
            [
              sym("let*"),
              [
                [
                  sym("el"),
                  sym("val"),
                  [
                    sym("loadx"),
                    sym("val"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]],
                    sym("slot_idx"),
                    8n,
                    16n
                  ]
                ],
                [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ew"), 7n], 1n],
                [
                  sym("let-mv"),
                  [[sym("nc"), sym("val")], [sym("added"), sym("i64")]],
                  [
                    sym("call"),
                    "rt_w1d_fbip_hnode_put",
                    sym("el"),
                    sym("h"),
                    [sym("+"), sym("sh"), 5n],
                    sym("k"),
                    sym("v"),
                    sym("own_lo")
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("val->i64"), sym("nc")], [sym("val->i64"), sym("el")]],
                    [sym("ret"), sym("hn"), sym("added")]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("ns1"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                      [sym("ab1"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
                      [sym("ne1"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                      [
                        sym("lo1a"),
                        sym("i64"),
                        [sym("select"), [sym("u<"), sym("ns1"), sym("ab1")], sym("ab1"), sym("ns1")]
                      ],
                      [
                        sym("lo1"),
                        sym("i64"),
                        [sym("select"), [sym("u<"), sym("lo1a"), sym("own_lo")], sym("own_lo"), sym("lo1a")]
                      ],
                      [
                        sym("nsz1"),
                        sym("i64"),
                        [sym("select"), [sym("u>"), sym("ne1"), sym("lo1")], [sym("-"), sym("ne1"), sym("lo1")], 0n]
                      ],
                      [sym("hn_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]]
                    ],
                    [
                      sym("if"),
                      [sym("u<"), [sym("-"), sym("hn_i"), sym("lo1")], sym("nsz1")],
                      [
                        sym("progn"),
                        [sym("storex"), sym("val"), [sym("i64->ptr"), sym("hn_i")], sym("slot_idx"), 8n, 16n, sym("nc")],
                        [sym("ret"), sym("hn"), sym("added")]
                      ]
                    ]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("nhn"),
                        sym("val"),
                        [sym("call"), "rt_w1d_hnode_replace", sym("hn"), sym("slot_idx"), sym("nc")]
                      ]
                    ],
                    [sym("ret"), sym("nhn"), sym("added")]
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("pk"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ew"), 1n]], 8n]]],
                [
                  sym("if"),
                  [sym("!="), [sym("call"), "rt_w1d_key_eq", sym("pk"), sym("k")], 0n],
                  [
                    sym("let"),
                    [
                      [
                        sym("pv"),
                        sym("val"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("el")], 1n]], 16n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), [sym("val->i64"), sym("pv")], [sym("val->i64"), sym("v")]],
                      [sym("ret"), sym("hn"), 0n]
                    ],
                    [
                      sym("let*"),
                      [
                        [sym("ns0"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                        [sym("ab0"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
                        [sym("ne0"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                        [
                          sym("lo0a"),
                          sym("i64"),
                          [sym("select"), [sym("u<"), sym("ns0"), sym("ab0")], sym("ab0"), sym("ns0")]
                        ],
                        [
                          sym("lo0"),
                          sym("i64"),
                          [sym("select"), [sym("u<"), sym("lo0a"), sym("own_lo")], sym("own_lo"), sym("lo0a")]
                        ],
                        [
                          sym("nsz0"),
                          sym("i64"),
                          [sym("select"), [sym("u>"), sym("ne0"), sym("lo0")], [sym("-"), sym("ne0"), sym("lo0")], 0n]
                        ],
                        [sym("el_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("el")], 1n]]
                      ],
                      [
                        sym("if"),
                        [sym("u<"), [sym("-"), sym("el_i"), sym("lo0")], sym("nsz0")],
                        [
                          sym("progn"),
                          [
                            sym("if"),
                            [sym("!="), [sym("val->i64"), sym("pk")], [sym("val->i64"), sym("k")]],
                            [sym("store"), sym("val"), [sym("i64->ptr"), sym("el_i")], 8n, sym("k")]
                          ],
                          [sym("store"), sym("val"), [sym("i64->ptr"), sym("el_i")], 16n, sym("v")],
                          [sym("ret"), sym("hn"), 0n]
                        ]
                      ]
                    ],
                    [
                      sym("let*"),
                      [
                        [sym("npr"), sym("val"), [sym("call"), "rt_b_cons", sym("k"), sym("v")]],
                        [sym("ns1"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                        [sym("ab1"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
                        [sym("ne1"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                        [
                          sym("lo1a"),
                          sym("i64"),
                          [sym("select"), [sym("u<"), sym("ns1"), sym("ab1")], sym("ab1"), sym("ns1")]
                        ],
                        [
                          sym("lo1"),
                          sym("i64"),
                          [sym("select"), [sym("u<"), sym("lo1a"), sym("own_lo")], sym("own_lo"), sym("lo1a")]
                        ],
                        [
                          sym("nsz1"),
                          sym("i64"),
                          [sym("select"), [sym("u>"), sym("ne1"), sym("lo1")], [sym("-"), sym("ne1"), sym("lo1")], 0n]
                        ],
                        [sym("hn_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]]
                      ],
                      [
                        sym("if"),
                        [sym("u<"), [sym("-"), sym("hn_i"), sym("lo1")], sym("nsz1")],
                        [
                          sym("progn"),
                          [sym("storex"), sym("val"), [sym("i64->ptr"), sym("hn_i")], sym("slot_idx"), 8n, 16n, sym("npr")],
                          [sym("ret"), sym("hn"), 0n]
                        ]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("nhn"),
                            sym("val"),
                            [sym("call"), "rt_w1d_hnode_replace", sym("hn"), sym("slot_idx"), sym("npr")]
                          ]
                        ],
                        [sym("ret"), sym("nhn"), 0n]
                      ]
                    ]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [sym("npr"), sym("val"), [sym("call"), "rt_b_cons", sym("k"), sym("v")]],
                    [
                      sym("h_old"),
                      sym("i64"),
                      [
                        sym("call"),
                        "rt_val_hash",
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("el")], 1n]], 8n]
                      ]
                    ],
                    [
                      sym("sub"),
                      sym("val"),
                      [
                        sym("call"),
                        "rt_w1d_hnode_merge2",
                        sym("el"),
                        sym("npr"),
                        sym("h_old"),
                        sym("h"),
                        [sym("+"), sym("sh"), 5n]
                      ]
                    ],
                    [sym("ns1"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("ab1"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
                    [sym("ne1"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [
                      sym("lo1a"),
                      sym("i64"),
                      [sym("select"), [sym("u<"), sym("ns1"), sym("ab1")], sym("ab1"), sym("ns1")]
                    ],
                    [
                      sym("lo1"),
                      sym("i64"),
                      [sym("select"), [sym("u<"), sym("lo1a"), sym("own_lo")], sym("own_lo"), sym("lo1a")]
                    ],
                    [
                      sym("nsz1"),
                      sym("i64"),
                      [sym("select"), [sym("u>"), sym("ne1"), sym("lo1")], [sym("-"), sym("ne1"), sym("lo1")], 0n]
                    ],
                    [sym("hn_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]]
                  ],
                  [
                    sym("if"),
                    [sym("u<"), [sym("-"), sym("hn_i"), sym("lo1")], sym("nsz1")],
                    [
                      sym("progn"),
                      [sym("storex"), sym("val"), [sym("i64->ptr"), sym("hn_i")], sym("slot_idx"), 8n, 16n, sym("sub")],
                      [sym("ret"), sym("hn"), 1n]
                    ]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("nhn"),
                        sym("val"),
                        [sym("call"), "rt_w1d_hnode_replace", sym("hn"), sym("slot_idx"), sym("sub")]
                      ]
                    ],
                    [sym("ret"), sym("nhn"), 1n]
                  ]
                ]
              ]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_fbip_map_put",
        [[sym("m"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("tailcall"), "rt_b_map_put", sym("m"), sym("k"), sym("v")]
        ],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              168n
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_w1d_in_nursery", [sym("-"), sym("w"), 5n]], 0n],
            [sym("tailcall"), "rt_b_map_put", sym("m"), sym("k"), sym("v")]
          ],
          [
            sym("let*"),
            [
              [sym("h"), sym("i64"), [sym("call"), "rt_val_hash", sym("k")]],
              [
                sym("root"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("m")], 5n]], 16n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("val->i64"), sym("root")], 7n],
              [
                sym("let*"),
                [
                  [sym("pr"), sym("val"), [sym("call"), "rt_b_cons", sym("k"), sym("v")]],
                  [
                    sym("hn"),
                    sym("val"),
                    [sym("call"), "rt_w1d_hnode_mk1", [sym("shl"), 1n, [sym("and"), sym("h"), 31n]], sym("pr")]
                  ]
                ],
                [sym("tailcall"), "rt_w1d_map_alloc", 1n, sym("hn")]
              ]
            ],
            [
              sym("let"),
              [[sym("own_lo"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("m")], 5n], 1n]]],
              [
                sym("let-mv"),
                [[sym("nroot"), sym("val")], [sym("added"), sym("i64")]],
                [sym("call"), "rt_w1d_fbip_hnode_put", sym("root"), sym("h"), 0n, sym("k"), sym("v"), sym("own_lo")],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("=="), [sym("val->i64"), sym("nroot")], [sym("val->i64"), sym("root")]],
                    [sym("=="), sym("added"), 0n]
                  ],
                  [sym("ret"), sym("m")]
                ],
                [
                  sym("let*"),
                  [
                    [
                      sym("cnt"),
                      sym("i64"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("m")], 5n]], 8n]
                    ],
                    [sym("ns1"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("ab1"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
                    [sym("ne1"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [
                      sym("lo1"),
                      sym("i64"),
                      [sym("select"), [sym("u<"), sym("ns1"), sym("ab1")], sym("ab1"), sym("ns1")]
                    ],
                    [
                      sym("nsz1"),
                      sym("i64"),
                      [sym("select"), [sym("u>"), sym("ne1"), sym("lo1")], [sym("-"), sym("ne1"), sym("lo1")], 0n]
                    ],
                    [sym("m_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("m")], 5n]]
                  ],
                  [
                    sym("if"),
                    [sym("u<"), [sym("-"), sym("m_i"), sym("lo1")], sym("nsz1")],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m_i")], 8n, [sym("+"), sym("cnt"), sym("added")]],
                      [sym("store"), sym("val"), [sym("i64->ptr"), sym("m_i")], 16n, sym("nroot")],
                      [sym("ret"), sym("m")]
                    ]
                  ],
                  [sym("tailcall"), "rt_w1d_map_alloc", [sym("+"), sym("cnt"), sym("added")], sym("nroot")]
                ]
              ]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_hnode_del",
        [[sym("hn"), sym("val")], [sym("h"), sym("i64")], [sym("sh"), sym("i64")], [sym("k"), sym("val")]],
        sym("->"),
        [sym("val"), sym("i64")],
        [
          sym("let"),
          [
            [
              sym("bm"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("bm"), 4294967296n], 0n],
            [
              sym("let*"),
              [
                [
                  sym("hdr"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]], 0n]
                ],
                [sym("ns"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n]],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("ns")],
                [
                  sym("let*"),
                  [
                    [
                      sym("pr"),
                      sym("val"),
                      [
                        sym("loadx"),
                        sym("val"),
                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]],
                        sym("i"),
                        8n,
                        16n
                      ]
                    ],
                    [
                      sym("pk"),
                      sym("val"),
                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pr")], 1n]], 8n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("call"), "rt_w1d_key_eq", sym("pk"), sym("k")], 0n],
                    [
                      sym("progn"),
                      [sym("if"), [sym("<="), sym("ns"), 1n], [sym("ret"), [null], 1n]],
                      [
                        sym("if"),
                        [sym("=="), sym("ns"), 2n],
                        [
                          sym("let"),
                          [[sym("other_idx"), sym("i64"), [sym("if"), [sym("=="), sym("i"), 0n], 1n, 0n]]],
                          [
                            sym("ret"),
                            [
                              sym("loadx"),
                              sym("val"),
                              [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]],
                              sym("other_idx"),
                              8n,
                              16n
                            ],
                            1n
                          ]
                        ]
                      ],
                      [
                        sym("let"),
                        [[sym("nhn"), sym("val"), [sym("call"), "rt_w1d_hnode_remove", sym("hn"), sym("i"), 4294967296n]]],
                        [sym("ret"), sym("nhn"), 1n]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("ret"), sym("hn"), 0n]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("bit_idx"), sym("i64"), [sym("and"), [sym("shr"), sym("h"), sym("sh")], 31n]],
              [sym("bit"), sym("i64"), [sym("shl"), 1n, sym("bit_idx")]],
              [sym("slot_idx"), sym("i64"), [sym("popcnt"), [sym("and"), sym("bm"), [sym("-"), sym("bit"), 1n]]]]
            ],
            [sym("if"), [sym("=="), [sym("and"), sym("bm"), sym("bit")], 0n], [sym("ret"), sym("hn"), 0n]],
            [
              sym("let*"),
              [
                [
                  sym("hdr"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]], 0n]
                ],
                [sym("ns"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n]],
                [
                  sym("el"),
                  sym("val"),
                  [
                    sym("loadx"),
                    sym("val"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]],
                    sym("slot_idx"),
                    8n,
                    16n
                  ]
                ],
                [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]]
              ],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("ew"), 7n], 1n],
                [
                  sym("let"),
                  [[sym("pk"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ew"), 1n]], 8n]]],
                  [
                    sym("if"),
                    [sym("!="), [sym("call"), "rt_w1d_key_eq", sym("pk"), sym("k")], 0n],
                    [
                      sym("progn"),
                      [sym("if"), [sym("<="), sym("ns"), 1n], [sym("ret"), [null], 1n]],
                      [
                        sym("if"),
                        [sym("=="), sym("ns"), 2n],
                        [
                          sym("let*"),
                          [
                            [sym("other_idx"), sym("i64"), [sym("if"), [sym("=="), sym("slot_idx"), 0n], 1n, 0n]],
                            [
                              sym("rem"),
                              sym("val"),
                              [
                                sym("loadx"),
                                sym("val"),
                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]],
                                sym("other_idx"),
                                8n,
                                16n
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), [sym("and"), [sym("val->i64"), sym("rem")], 7n], 1n],
                            [sym("ret"), sym("rem"), 1n]
                          ]
                        ]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("nhn"),
                            sym("val"),
                            [
                              sym("call"),
                              "rt_w1d_hnode_remove",
                              sym("hn"),
                              sym("slot_idx"),
                              [sym("xor"), sym("bm"), sym("bit")]
                            ]
                          ]
                        ],
                        [sym("ret"), sym("nhn"), 1n]
                      ]
                    ],
                    [sym("ret"), sym("hn"), 0n]
                  ]
                ]
              ],
              [
                sym("let-mv"),
                [[sym("nc"), sym("val")], [sym("deld"), sym("i64")]],
                [sym("call"), "rt_w1d_hnode_del", sym("el"), sym("h"), [sym("+"), sym("sh"), 5n], sym("k")],
                [sym("if"), [sym("=="), sym("deld"), 0n], [sym("ret"), sym("hn"), 0n]],
                [
                  sym("if"),
                  [sym("=="), [sym("val->i64"), sym("nc")], 7n],
                  [
                    sym("progn"),
                    [sym("if"), [sym("<="), sym("ns"), 1n], [sym("ret"), [null], 1n]],
                    [
                      sym("if"),
                      [sym("=="), sym("ns"), 2n],
                      [
                        sym("let*"),
                        [
                          [sym("other_idx"), sym("i64"), [sym("if"), [sym("=="), sym("slot_idx"), 0n], 1n, 0n]],
                          [
                            sym("rem"),
                            sym("val"),
                            [
                              sym("loadx"),
                              sym("val"),
                              [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]],
                              sym("other_idx"),
                              8n,
                              16n
                            ]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("=="), [sym("and"), [sym("val->i64"), sym("rem")], 7n], 1n],
                          [sym("ret"), sym("rem"), 1n]
                        ]
                      ]
                    ],
                    [
                      sym("let"),
                      [
                        [
                          sym("nhn"),
                          sym("val"),
                          [
                            sym("call"),
                            "rt_w1d_hnode_remove",
                            sym("hn"),
                            sym("slot_idx"),
                            [sym("xor"), sym("bm"), sym("bit")]
                          ]
                        ]
                      ],
                      [sym("ret"), sym("nhn"), 1n]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("=="), sym("ns"), 1n],
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("nc")], 7n], 1n]
                  ],
                  [sym("ret"), sym("nc"), 1n]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("nhn"),
                      sym("val"),
                      [sym("call"), "rt_w1d_hnode_replace", sym("hn"), sym("slot_idx"), sym("nc")]
                    ]
                  ],
                  [sym("ret"), sym("nhn"), 1n]
                ]
              ]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_map_del",
        [[sym("m"), sym("val")], [sym("k"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              168n
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [
              [
                sym("root"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("m")], 5n]], 16n]
              ]
            ],
            [sym("if"), [sym("=="), [sym("val->i64"), sym("root")], 7n], [sym("ret"), sym("m")]],
            [
              sym("let"),
              [[sym("h"), sym("i64"), [sym("call"), "rt_val_hash", sym("k")]]],
              [
                sym("let-mv"),
                [[sym("nroot"), sym("val")], [sym("deld"), sym("i64")]],
                [sym("call"), "rt_w1d_hnode_del", sym("root"), sym("h"), 0n, sym("k")],
                [sym("if"), [sym("=="), sym("deld"), 0n], [sym("ret"), sym("m")]],
                [sym("if"), [sym("=="), [sym("val->i64"), sym("nroot")], 7n], [sym("tailcall"), "rt_b_make_map"]],
                [
                  sym("if"),
                  [sym("=="), [sym("and"), [sym("val->i64"), sym("nroot")], 7n], 1n],
                  [
                    sym("let*"),
                    [
                      [
                        sym("hk"),
                        sym("i64"),
                        [
                          sym("call"),
                          "rt_val_hash",
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("nroot")], 1n]], 8n]
                        ]
                      ],
                      [
                        sym("wrapped"),
                        sym("val"),
                        [sym("call"), "rt_w1d_hnode_mk1", [sym("shl"), 1n, [sym("and"), sym("hk"), 31n]], sym("nroot")]
                      ],
                      [
                        sym("cnt"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("m")], 5n]], 8n]
                      ]
                    ],
                    [sym("tailcall"), "rt_w1d_map_alloc", [sym("-"), sym("cnt"), 1n], sym("wrapped")]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("cnt"),
                      sym("i64"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("m")], 5n]], 8n]
                    ]
                  ],
                  [sym("tailcall"), "rt_w1d_map_alloc", [sym("-"), sym("cnt"), 1n], sym("nroot")]
                ]
              ]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_key_rank",
        [[sym("v"), sym("val")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let*"),
          [
            [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
            [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
          ],
          [sym("if"), [sym("or"), [sym("=="), sym("tg"), 0n], [sym("=="), sym("tg"), 6n]], [sym("ret"), 0n]],
          [sym("if"), [sym("=="), sym("tg"), 2n], [sym("ret"), 2n]],
          [sym("if"), [sym("=="), sym("tg"), 3n], [sym("ret"), 3n]],
          [sym("if"), [sym("=="), sym("w"), 7n], [sym("ret"), 4n]],
          [sym("if"), [sym("=="), sym("tg"), 1n], [sym("ret"), 5n]],
          [
            sym("if"),
            [sym("=="), sym("tg"), 5n],
            [
              sym("let"),
              [
                [
                  sym("sub"),
                  sym("i64"),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
                ]
              ],
              [sym("if"), [sym("=="), sym("sub"), 216n], [sym("ret"), 1n]],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("sub"), 104n],
                  [sym("=="), sym("sub"), 120n],
                  [sym("=="), sym("sub"), 152n]
                ],
                [sym("ret"), 6n]
              ],
              [sym("if"), [sym("=="), sym("sub"), 168n], [sym("ret"), 7n]],
              [sym("if"), [sym("=="), sym("sub"), 200n], [sym("ret"), 8n]],
              [sym("if"), [sym("=="), sym("sub"), 136n], [sym("ret"), 9n]],
              [sym("if"), [sym("=="), sym("sub"), 56n], [sym("ret"), 11n]],
              [sym("if"), [sym("=="), sym("sub"), 88n], [sym("ret"), 12n]],
              [sym("if"), [sym("=="), sym("sub"), 184n], [sym("ret"), 13n]],
              [sym("if"), [sym("=="), sym("sub"), 248n], [sym("ret"), 14n]]
            ]
          ],
          [sym("ret"), 10n]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_cmp_i64",
        [[sym("a"), sym("i64")], [sym("b"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("ret"),
          [
            sym("if"),
            [sym("<"), sym("a"), sym("b")],
            -1n,
            [sym("if"), [sym(">"), sym("a"), sym("b")], 1n, 0n]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_cmp_num",
        [[sym("a"), sym("val")], [sym("b"), sym("val")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let*"),
          [
            [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
            [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]],
            [sym("ta"), sym("i64"), [sym("and"), sym("wa"), 7n]],
            [sym("tb"), sym("i64"), [sym("and"), sym("wb"), 7n]]
          ],
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("ta"), 0n], [sym("=="), sym("tb"), 0n]],
            [sym("tailcall"), "rt_w1d_cmp_i64", [sym("sar"), sym("wa"), 3n], [sym("sar"), sym("wb"), 3n]]
          ],
          [
            sym("let*"),
            [
              [
                sym("sa"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), sym("ta"), 0n],
                  [sym("if"), [sym("<"), sym("wa"), 0n], -1n, 1n],
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 6n]], 8n]
                ]
              ],
              [
                sym("sb"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), sym("tb"), 0n],
                  [sym("if"), [sym("<"), sym("wb"), 0n], -1n, 1n],
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 6n]], 8n]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("sa"), sym("sb")], [sym("ret"), -1n]],
            [sym("if"), [sym(">"), sym("sa"), sym("sb")], [sym("ret"), 1n]],
            [
              sym("if"),
              [sym("=="), sym("ta"), 0n],
              [sym("ret"), [sym("if"), [sym(">"), sym("sa"), 0n], -1n, 1n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("tb"), 0n],
              [sym("ret"), [sym("if"), [sym(">"), sym("sa"), 0n], 1n, -1n]]
            ],
            [
              sym("let*"),
              [
                [sym("pa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("wa"), 6n]]],
                [sym("pb"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("wb"), 6n]]],
                [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("pa"), 16n]],
                [sym("lb"), sym("i64"), [sym("load"), sym("i64"), sym("pb"), 16n]],
                [sym("mag_cmp"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [sym("<"), sym("la"), sym("lb")],
                [sym("set!"), sym("mag_cmp"), -1n],
                [
                  sym("if"),
                  [sym(">"), sym("la"), sym("lb")],
                  [sym("set!"), sym("mag_cmp"), 1n],
                  [
                    sym("let"),
                    [[sym("i"), sym("i64"), [sym("-"), sym("la"), 1n]]],
                    [
                      sym("while"),
                      [sym(">="), sym("i"), 0n],
                      [
                        sym("let"),
                        [
                          [
                            sym("da"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("pa"), sym("i"), 4n, 24n]]
                          ],
                          [
                            sym("db"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("pb"), sym("i"), 4n, 24n]]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("u<"), sym("da"), sym("db")],
                          [sym("progn"), [sym("set!"), sym("mag_cmp"), -1n], [sym("break")]]
                        ],
                        [
                          sym("if"),
                          [sym("u>"), sym("da"), sym("db")],
                          [sym("progn"), [sym("set!"), sym("mag_cmp"), 1n], [sym("break")]]
                        ]
                      ],
                      [sym("set!"), sym("i"), [sym("-"), sym("i"), 1n]]
                    ]
                  ]
                ]
              ],
              [sym("ret"), [sym("if"), [sym("<"), sym("sa"), 0n], [sym("-"), 0n, sym("mag_cmp")], sym("mag_cmp")]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_cmp_f64",
        [[sym("a"), sym("f64")], [sym("b"), sym("f64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [sym("if"), [sym("f<"), sym("a"), sym("b")], [sym("ret"), -1n]],
        [sym("if"), [sym("f>"), sym("a"), sym("b")], [sym("ret"), 1n]],
        [
          sym("if"),
          [sym("f=="), sym("a"), sym("b")],
          [
            sym("let"),
            [
              [sym("ba"), sym("i64"), [sym("f64->bits"), sym("a")]],
              [sym("bb"), sym("i64"), [sym("f64->bits"), sym("b")]]
            ],
            [sym("if"), [sym("<"), sym("ba"), sym("bb")], [sym("ret"), -1n]],
            [sym("if"), [sym(">"), sym("ba"), sym("bb")], [sym("ret"), 1n]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("if"), [sym("f-ord"), sym("a"), sym("a")], [sym("ret"), -1n]],
        [sym("if"), [sym("f-ord"), sym("b"), sym("b")], [sym("ret"), 1n]],
        [sym("ret"), 0n]
      ]
    ],
    cons(
      xaAirRtW1dCmpBytesRoutine(),
      cons(
        xaAirRtW1dEqBytesRawRoutine(),
        [
          [
            sym("routine"),
            "rt_w1d_cmp_str",
            [[sym("a"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
              sym("let"),
              [
                [sym("oa"), sym("i64"), [sym("-"), [sym("val->i64"), sym("a")], 2n]],
                [sym("ob"), sym("i64"), [sym("-"), [sym("val->i64"), sym("b")], 2n]]
              ],
              [
                sym("tailcall"),
                "rt_w1d_cmp_bytes",
                [sym("+"), sym("oa"), 16n],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa")], 8n],
                [sym("+"), sym("ob"), 16n],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob")], 8n]
              ]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_key_cmp_push",
            [
              [sym("a"), sym("val")],
              [sym("b"), sym("val")],
              [sym("index"), sym("i64")],
              [sym("pending"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
              sym("if"),
              [sym("=="), [sym("val->i64"), sym("a")], [sym("val->i64"), sym("b")]],
              [sym("ret"), sym("pending")]
            ],
            [
              sym("let*"),
              [
                [sym("pair"), sym("val"), [sym("call"), "rt_b_cons", sym("a"), sym("b")]],
                [
                  sym("entry"),
                  sym("val"),
                  [sym("call"), "rt_b_cons", sym("pair"), [sym("fix-word"), [sym("shl"), sym("index"), 3n]]]
                ]
              ],
              [sym("tailcall"), "rt_b_cons", sym("entry"), sym("pending")]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_key_cmp_map_push",
            [
              [sym("maps"), sym("val")],
              [sym("ka"), sym("val")],
              [sym("kb"), sym("val")],
              [sym("pending"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [sym("if"), [sym("=="), [sym("val->i64"), sym("ka")], 7n], [sym("ret"), sym("pending")]],
            [
              sym("let*"),
              [
                [sym("keys"), sym("val"), [sym("call"), "rt_b_cons", sym("ka"), sym("kb")]],
                [sym("payload"), sym("val"), [sym("call"), "rt_b_cons", sym("maps"), sym("keys")]],
                [sym("entry"), sym("val"), [sym("call"), "rt_b_cons", sym("payload"), [sym("fix-word"), -8n]]]
              ],
              [sym("tailcall"), "rt_b_cons", sym("entry"), sym("pending")]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_key_cache_new",
            null,
            sym("->"),
            [sym("val")],
            [
              sym("let*"),
              [
                [sym("cache"), sym("val"), [sym("call"), "rt_w1d_alloc_nil_vec", 4n]],
                [sym("table"), sym("val"), [sym("call"), "rt_w1d_alloc_nil_vec", 8n]],
                [sym("meta"), sym("i64"), [sym("-"), [sym("val->i64"), sym("cache")], 5n]]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("meta")], 24n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("meta")], 40n, 0n],
              [sym("call-void"), "rt_w1d_key_store", [sym("+"), sym("meta"), 16n], sym("table")],
              [sym("call-void"), "rt_w1d_key_cache_reindex", sym("cache"), sym("table")],
              [sym("ret"), sym("cache")]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_key_store",
            [[sym("addr"), sym("i64")], [sym("v"), sym("val")]],
            sym("->"),
            null,
            [sym("attrs"), sym("noguard")],
            [sym("store"), sym("val"), [sym("i64->ptr"), sym("addr")], 0n, sym("v")],
            [sym("call-void"), "rt_rem_slot", sym("addr"), [sym("val->i64"), sym("v")]]
          ],
          [
            sym("routine"),
            "rt_w1d_key_bucket",
            [[sym("table"), sym("val")], [sym("v"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
              sym("let*"),
              [
                [sym("word"), sym("i64"), [sym("shr"), [sym("val->i64"), sym("v")], 3n]],
                [sym("p"), sym("i64"), [sym("-"), [sym("val->i64"), sym("table")], 5n]],
                [
                  sym("mask"),
                  sym("i64"),
                  [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n], 1n]
                ],
                [
                  sym("slot"),
                  sym("i64"),
                  [
                    sym("and"),
                    [sym("*"), [sym("xor"), sym("word"), [sym("shr"), sym("word"), 17n]], -7046029254386353131n],
                    sym("mask")
                  ]
                ]
              ],
              [sym("ret"), [sym("+"), sym("p"), [sym("+"), 16n, [sym("shl"), sym("slot"), 3n]]]]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_key_bucket_insert",
            [[sym("table"), sym("val")], [sym("record"), sym("val")]],
            sym("->"),
            null,
            [sym("attrs"), sym("noguard")],
            [
              sym("let*"),
              [
                [sym("p"), sym("i64"), [sym("-"), [sym("val->i64"), sym("record")], 5n]],
                [sym("v"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("p")], 16n]],
                [sym("bucket"), sym("i64"), [sym("call"), "rt_w1d_key_bucket", sym("table"), sym("v")]],
                [sym("next"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("bucket")], 0n]]
              ],
              [sym("call-void"), "rt_w1d_key_store", [sym("+"), sym("p"), 32n], sym("next")],
              [sym("call-void"), "rt_w1d_key_store", sym("bucket"), sym("record")]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_key_cache_reindex",
            [[sym("cache"), sym("val")], [sym("table"), sym("val")]],
            sym("->"),
            null,
            [sym("attrs"), sym("noguard")],
            [
              sym("let*"),
              [
                [
                  sym("cap"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("table")], 5n]], 8n]
                ],
                [sym("p"), sym("i64"), [sym("-"), [sym("val->i64"), sym("cache")], 5n]],
                [
                  sym("count"),
                  sym("i64"),
                  [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 24n], 3n]
                ],
                [sym("cur"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("p")], 40n]]
              ],
              [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [
                  sym("call-void"),
                  "rt_w1d_sb_charge",
                  [sym("+"), 1n, [sym("shr"), [sym("+"), sym("cap"), sym("count")], 6n]]
                ]
              ],
              [
                sym("memset"),
                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("table")], 5n], 16n]],
                [sym("trunc"), sym("i8"), 0n],
                [sym("shl"), sym("cap"), 3n]
              ],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("p")],
                32n,
                [
                  sym("shl"),
                  [sym("+"), [sym("tc-load"), sym("gc-major-cnt")], [sym("tc-load"), sym("gc-minor-cnt")]],
                  3n
                ]
              ],
              [
                sym("while"),
                [sym("!="), [sym("val->i64"), sym("cur")], 0n],
                [sym("call-void"), "rt_w1d_key_bucket_insert", sym("table"), sym("cur")],
                [
                  sym("set!"),
                  sym("cur"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 5n]], 40n]
                ]
              ]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_key_cache_sync",
            [[sym("cache"), sym("val")], [sym("table"), sym("val")]],
            sym("->"),
            null,
            [sym("attrs"), sym("noguard")],
            [
              sym("if"),
              [
                sym("!="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cache")], 5n]], 32n],
                [
                  sym("shl"),
                  [sym("+"), [sym("tc-load"), sym("gc-major-cnt")], [sym("tc-load"), sym("gc-minor-cnt")]],
                  3n
                ]
              ],
              [sym("call-void"), "rt_w1d_key_cache_reindex", sym("cache"), sym("table")]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_key_cache_visit",
            [[sym("cache"), sym("val")], [sym("v"), sym("val")]],
            sym("->"),
            [sym("val"), sym("i64")],
            [
              sym("let*"),
              [
                [
                  sym("table"),
                  sym("val"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cache")], 5n]], 16n]
                ]
              ],
              [sym("call-void"), "rt_w1d_key_cache_sync", sym("cache"), sym("table")],
              [
                sym("let*"),
                [
                  [sym("bucket"), sym("i64"), [sym("call"), "rt_w1d_key_bucket", sym("table"), sym("v")]],
                  [sym("cur"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("bucket")], 0n]],
                  [sym("steps"), sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("!="), [sym("val->i64"), sym("cur")], 0n],
                  [
                    sym("let"),
                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 5n]]]],
                    [
                      sym("if"),
                      [sym("=="), [sym("load"), sym("i64"), sym("p"), 16n], [sym("val->i64"), sym("v")]],
                      [sym("ret"), sym("cur"), 0n]
                    ],
                    [sym("set!"), sym("cur"), [sym("load"), sym("val"), sym("p"), 32n]]
                  ],
                  [sym("set!"), sym("steps"), [sym("+"), sym("steps"), 1n]],
                  [
                    sym("if"),
                    [sym("=="), sym("steps"), 64n],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                        [sym("call-void"), "rt_w1d_sb_charge", 1n]
                      ],
                      [sym("set!"), sym("steps"), 0n]
                    ]
                  ]
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("record"), sym("val"), [sym("call"), "rt_w1d_alloc_nil_vec", 4n]],
                  [
                    sym("count"),
                    sym("i64"),
                    [
                      sym("shr"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cache")], 5n]], 24n],
                      3n
                    ]
                  ],
                  [
                    sym("cap"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("table")], 5n]], 8n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("=="), sym("count"), sym("cap")], [sym("<"), sym("cap"), 16777216n]],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                      [
                        sym("call-void"),
                        "rt_w1d_sb_charge",
                        [sym("+"), 1n, [sym("shr"), [sym("shl"), sym("cap"), 1n], 6n]]
                      ]
                    ],
                    [sym("set!"), sym("table"), [sym("call"), "rt_w1d_alloc_nil_vec", [sym("shl"), sym("cap"), 1n]]],
                    [
                      sym("call-void"),
                      "rt_w1d_key_store",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("cache")], 5n], 16n],
                      sym("table")
                    ],
                    [sym("call-void"), "rt_w1d_key_cache_reindex", sym("cache"), sym("table")]
                  ],
                  [sym("call-void"), "rt_w1d_key_cache_sync", sym("cache"), sym("table")]
                ],
                [
                  sym("let*"),
                  [
                    [sym("mp"), sym("i64"), [sym("-"), [sym("val->i64"), sym("cache")], 5n]],
                    [sym("p"), sym("i64"), [sym("-"), [sym("val->i64"), sym("record")], 5n]],
                    [sym("head"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("mp")], 40n]]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("mp")],
                    24n,
                    [sym("shl"), [sym("+"), sym("count"), 1n], 3n]
                  ],
                  [sym("call-void"), "rt_w1d_key_store", [sym("+"), sym("p"), 16n], sym("v")],
                  [sym("call-void"), "rt_w1d_key_store", [sym("+"), sym("p"), 40n], sym("head")],
                  [sym("call-void"), "rt_w1d_key_store", [sym("+"), sym("mp"), 40n], sym("record")],
                  [sym("call-void"), "rt_w1d_key_bucket_insert", sym("table"), sym("record")]
                ],
                [sym("ret"), sym("record"), 1n]
              ]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_key_prepare_push",
            [[sym("v"), sym("val")], [sym("pending"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
              sym("let"),
              [[sym("rank"), sym("i64"), [sym("call"), "rt_w1d_key_rank", sym("v")]]],
              [
                sym("if"),
                [sym("or"), [sym("<"), sym("rank"), 5n], [sym(">"), sym("rank"), 7n]],
                [sym("ret"), sym("pending")]
              ],
              [
                sym("let"),
                [[sym("entry"), sym("val"), [sym("call"), "rt_b_cons", [sym("fix-word"), 0n], sym("v")]]],
                [sym("tailcall"), "rt_b_cons", sym("entry"), sym("pending")]
              ]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_key_prepare",
            [[sym("m"), sym("val")], [sym("cache"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
              sym("let-mv"),
              [[sym("root"), sym("val")], [sym("fresh"), sym("i64")]],
              [sym("call"), "rt_w1d_key_cache_visit", sym("cache"), sym("m")],
              [sym("if"), [sym("=="), sym("fresh"), 0n], [sym("ret"), sym("root")]],
              [
                sym("let*"),
                [
                  [sym("first"), sym("val"), [sym("call"), "rt_b_cons", [sym("fix-word"), -8n], sym("m")]],
                  [sym("pending"), sym("val"), [sym("call"), "rt_b_cons", sym("first"), [null]]]
                ],
                [
                  sym("while"),
                  [sym("!="), [sym("val->i64"), sym("pending")], 7n],
                  [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                    [sym("call-void"), "rt_w1d_sb_charge", 1n]
                  ],
                  [
                    sym("let*"),
                    [
                      [
                        sym("entry"),
                        sym("val"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pending")], 1n]], 8n]
                      ],
                      [
                        sym("mode"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("entry")], 1n]], 8n]
                      ],
                      [
                        sym("v"),
                        sym("val"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("entry")], 1n]], 16n]
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("pending"),
                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pending")], 1n]], 16n]
                    ],
                    [
                      sym("if"),
                      [sym("<="), sym("mode"), 0n],
                      [
                        sym("let"),
                        [[sym("memo"), sym("val"), sym("root")]],
                        [
                          sym("if"),
                          [sym("=="), sym("mode"), 0n],
                          [
                            sym("let-mv"),
                            [[sym("record"), sym("val")], [sym("added"), sym("i64")]],
                            [sym("call"), "rt_w1d_key_cache_visit", sym("cache"), sym("v")],
                            [sym("if"), [sym("=="), sym("added"), 0n], [sym("continue")]],
                            [sym("set!"), sym("memo"), sym("record")]
                          ]
                        ],
                        [
                          sym("let"),
                          [[sym("rank"), sym("i64"), [sym("call"), "rt_w1d_key_rank", sym("v")]]],
                          [
                            sym("if"),
                            [sym("=="), sym("rank"), 5n],
                            [
                              sym("let"),
                              [
                                [
                                  sym("a"),
                                  sym("val"),
                                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 1n]], 8n]
                                ],
                                [
                                  sym("b"),
                                  sym("val"),
                                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 1n]], 16n]
                                ]
                              ],
                              [sym("set!"), sym("pending"), [sym("call"), "rt_w1d_key_prepare_push", sym("b"), sym("pending")]],
                              [sym("set!"), sym("pending"), [sym("call"), "rt_w1d_key_prepare_push", sym("a"), sym("pending")]]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("rank"), 6n],
                              [
                                sym("if"),
                                [
                                  sym("=="),
                                  [
                                    sym("and"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]], 0n],
                                    248n
                                  ],
                                  104n
                                ],
                                [
                                  sym("let"),
                                  [
                                    [
                                      sym("i"),
                                      sym("i64"),
                                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]], 8n]
                                    ]
                                  ],
                                  [
                                    sym("while"),
                                    [sym(">"), sym("i"), 0n],
                                    [sym("set!"), sym("i"), [sym("-"), sym("i"), 1n]],
                                    [
                                      sym("let"),
                                      [
                                        [
                                          sym("item"),
                                          sym("val"),
                                          [
                                            sym("loadx"),
                                            sym("val"),
                                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                                            sym("i"),
                                            8n,
                                            16n
                                          ]
                                        ]
                                      ],
                                      [sym("set!"), sym("pending"), [sym("call"), "rt_w1d_key_prepare_push", sym("item"), sym("pending")]]
                                    ]
                                  ]
                                ]
                              ],
                              [
                                sym("let*"),
                                [
                                  [sym("raw"), sym("val"), [sym("call"), "rt_w1d_map_keys_raw", sym("v")]],
                                  [sym("record"), sym("val"), [sym("call"), "rt_b_cons", sym("memo"), sym("raw")]],
                                  [sym("after"), sym("val"), [sym("call"), "rt_b_cons", [sym("fix-word"), 8n], sym("record")]],
                                  [sym("cur"), sym("val"), sym("raw")]
                                ],
                                [sym("set!"), sym("pending"), [sym("call"), "rt_b_cons", sym("after"), sym("pending")]],
                                [
                                  sym("while"),
                                  [sym("!="), [sym("val->i64"), sym("cur")], 7n],
                                  [
                                    sym("let*"),
                                    [
                                      [
                                        sym("k"),
                                        sym("val"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
                                      ],
                                      [sym("value"), sym("val"), [sym("call"), "rt_b_map_get_raw", sym("v"), sym("k")]]
                                    ],
                                    [
                                      sym("set!"),
                                      sym("pending"),
                                      [sym("call"), "rt_w1d_key_prepare_push", sym("value"), sym("pending")]
                                    ],
                                    [sym("set!"), sym("pending"), [sym("call"), "rt_w1d_key_prepare_push", sym("k"), sym("pending")]],
                                    [
                                      sym("set!"),
                                      sym("cur"),
                                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ]
                        ]
                      ],
                      [
                        sym("let*"),
                        [
                          [
                            sym("record"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 1n]], 8n]
                          ],
                          [
                            sym("map_val"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("record")], 5n]], 16n]
                          ],
                          [
                            sym("raw"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 1n]], 16n]
                          ],
                          [
                            sym("n"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("map_val")], 5n]], 8n]
                          ],
                          [sym("sorted"), sym("val"), [sym("call"), "rt_w1d_sort_keys", sym("raw"), sym("n"), sym("cache")]]
                        ],
                        [
                          sym("call-void"),
                          "rt_w1d_key_store",
                          [sym("+"), [sym("-"), [sym("val->i64"), sym("record")], 5n], 24n],
                          sym("sorted")
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("ret"), sym("root")]
              ]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_key_cmp",
            [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("initial"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [
              sym("let"),
              [
                [sym("left"), sym("val"), sym("a")],
                [sym("right"), sym("val"), sym("b")],
                [sym("pending"), sym("val"), [null]],
                [sym("cache"), sym("val"), sym("initial")]
              ],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [
                  sym("if"),
                  [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                  [sym("call-void"), "rt_w1d_sb_charge", 1n]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("val->i64"), sym("left")], [sym("val->i64"), sym("right")]],
                  [
                    sym("let"),
                    [
                      [sym("ra"), sym("i64"), [sym("call"), "rt_w1d_key_rank", sym("left")]],
                      [sym("rb"), sym("i64"), [sym("call"), "rt_w1d_key_rank", sym("right")]]
                    ],
                    [sym("if"), [sym("<"), sym("ra"), sym("rb")], [sym("ret"), -1n]],
                    [sym("if"), [sym(">"), sym("ra"), sym("rb")], [sym("ret"), 1n]],
                    [
                      sym("if"),
                      [sym("=="), sym("ra"), 5n],
                      [
                        sym("let"),
                        [
                          [
                            sym("lt"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("left")], 1n]], 16n]
                          ],
                          [
                            sym("rt"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("right")], 1n]], 16n]
                          ],
                          [
                            sym("lh"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("left")], 1n]], 8n]
                          ],
                          [
                            sym("rh"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("right")], 1n]], 8n]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("=="), [sym("val->i64"), sym("lh")], [sym("val->i64"), sym("rh")]],
                          [sym("progn"), [sym("set!"), sym("left"), sym("lt")], [sym("set!"), sym("right"), sym("rt")]],
                          [
                            sym("progn"),
                            [
                              sym("set!"),
                              sym("pending"),
                              [sym("call"), "rt_w1d_key_cmp_push", sym("lt"), sym("rt"), 0n, sym("pending")]
                            ],
                            [sym("set!"), sym("left"), sym("lh")],
                            [sym("set!"), sym("right"), sym("rh")]
                          ]
                        ],
                        [sym("continue")]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("or"), [sym("=="), sym("ra"), 6n], [sym("=="), sym("ra"), 7n]],
                      [
                        sym("let"),
                        [
                          [
                            sym("la"),
                            sym("i64"),
                            [
                              sym("if"),
                              [sym("=="), sym("ra"), 6n],
                              [sym("sar"), [sym("val->i64"), [sym("call"), "rt_b_vec_len", sym("left")]], 3n],
                              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("left")], 5n]], 8n]
                            ]
                          ],
                          [
                            sym("lb"),
                            sym("i64"),
                            [
                              sym("if"),
                              [sym("=="), sym("ra"), 6n],
                              [sym("sar"), [sym("val->i64"), [sym("call"), "rt_b_vec_len", sym("right")]], 3n],
                              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("right")], 5n]], 8n]
                            ]
                          ]
                        ],
                        [sym("if"), [sym("<"), sym("la"), sym("lb")], [sym("ret"), -1n]],
                        [sym("if"), [sym(">"), sym("la"), sym("lb")], [sym("ret"), 1n]],
                        [
                          sym("if"),
                          [sym(">"), sym("la"), 0n],
                          [
                            sym("if"),
                            [sym("=="), sym("ra"), 6n],
                            [
                              sym("progn"),
                              [
                                sym("if"),
                                [sym(">"), sym("la"), 1n],
                                [
                                  sym("set!"),
                                  sym("pending"),
                                  [sym("call"), "rt_w1d_key_cmp_push", sym("left"), sym("right"), 1n, sym("pending")]
                                ]
                              ],
                              [sym("set!"), sym("left"), [sym("call"), "rt_b_vec_ref", sym("left"), [sym("fix-word"), 0n]]],
                              [sym("set!"), sym("right"), [sym("call"), "rt_b_vec_ref", sym("right"), [sym("fix-word"), 0n]]],
                              [sym("continue")]
                            ],
                            [
                              sym("let"),
                              [[sym("ka"), sym("val"), [null]], [sym("kb"), sym("val"), [null]]],
                              [
                                sym("if"),
                                [sym("=="), sym("la"), 1n],
                                [
                                  sym("progn"),
                                  [sym("set!"), sym("ka"), [sym("call"), "rt_w1d_map_keys_raw", sym("left")]],
                                  [sym("set!"), sym("kb"), [sym("call"), "rt_w1d_map_keys_raw", sym("right")]]
                                ],
                                [
                                  sym("progn"),
                                  [
                                    sym("if"),
                                    [sym("=="), [sym("val->i64"), sym("cache")], 7n],
                                    [sym("set!"), sym("cache"), [sym("call"), "rt_w1d_key_cache_new"]]
                                  ],
                                  [
                                    sym("let"),
                                    [
                                      [sym("a_record"), sym("val"), [sym("call"), "rt_w1d_key_prepare", sym("left"), sym("cache")]],
                                      [sym("b_record"), sym("val"), [sym("call"), "rt_w1d_key_prepare", sym("right"), sym("cache")]]
                                    ],
                                    [
                                      sym("set!"),
                                      sym("ka"),
                                      [
                                        sym("load"),
                                        sym("val"),
                                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a_record")], 5n]],
                                        24n
                                      ]
                                    ],
                                    [
                                      sym("set!"),
                                      sym("kb"),
                                      [
                                        sym("load"),
                                        sym("val"),
                                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b_record")], 5n]],
                                        24n
                                      ]
                                    ]
                                  ]
                                ]
                              ],
                              [
                                sym("let"),
                                [[sym("maps"), sym("val"), [sym("call"), "rt_b_cons", sym("left"), sym("right")]]],
                                [
                                  sym("set!"),
                                  sym("pending"),
                                  [sym("call"), "rt_w1d_key_cmp_map_push", sym("maps"), sym("ka"), sym("kb"), sym("pending")]
                                ]
                              ],
                              [sym("set!"), sym("left"), sym("ka")],
                              [sym("set!"), sym("right"), sym("kb")],
                              [sym("continue")]
                            ]
                          ]
                        ]
                      ],
                      [
                        sym("let"),
                        [[sym("c"), sym("i64"), [sym("call"), "rt_w1d_key_cmp_atom", sym("left"), sym("right"), sym("ra")]]],
                        [sym("if"), [sym("!="), sym("c"), 0n], [sym("ret"), sym("c")]]
                      ]
                    ]
                  ]
                ],
                [sym("if"), [sym("=="), [sym("val->i64"), sym("pending")], 7n], [sym("ret"), 0n]],
                [
                  sym("let*"),
                  [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pending")], 1n]]],
                    [sym("item"), sym("val"), [sym("load"), sym("val"), sym("p"), 8n]],
                    [sym("ip"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("item")], 1n]]],
                    [sym("pair"), sym("val"), [sym("load"), sym("val"), sym("ip"), 8n]],
                    [sym("index"), sym("i64"), [sym("sar"), [sym("load"), sym("i64"), sym("ip"), 16n], 3n]],
                    [sym("values_ptr"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pair")], 1n]]]
                  ],
                  [sym("set!"), sym("pending"), [sym("load"), sym("val"), sym("p"), 16n]],
                  [
                    sym("if"),
                    [sym("<"), sym("index"), 0n],
                    [
                      sym("let*"),
                      [
                        [sym("maps"), sym("val"), [sym("load"), sym("val"), sym("values_ptr"), 8n]],
                        [sym("keys"), sym("val"), [sym("load"), sym("val"), sym("values_ptr"), 16n]],
                        [sym("kp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("keys")], 1n]]],
                        [sym("ka"), sym("val"), [sym("load"), sym("val"), sym("kp"), 8n]],
                        [sym("kb"), sym("val"), [sym("load"), sym("val"), sym("kp"), 16n]],
                        [sym("ap"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ka")], 1n]]],
                        [sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("kb")], 1n]]],
                        [sym("k_a"), sym("val"), [sym("load"), sym("val"), sym("ap"), 8n]],
                        [sym("k_b"), sym("val"), [sym("load"), sym("val"), sym("bp"), 8n]],
                        [sym("next_a"), sym("val"), [sym("load"), sym("val"), sym("ap"), 16n]],
                        [sym("next_b"), sym("val"), [sym("load"), sym("val"), sym("bp"), 16n]]
                      ],
                      [
                        sym("set!"),
                        sym("left"),
                        [
                          sym("call"),
                          "rt_b_map_get_raw",
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("maps")], 1n]], 8n],
                          sym("k_a")
                        ]
                      ],
                      [
                        sym("set!"),
                        sym("right"),
                        [
                          sym("call"),
                          "rt_b_map_get_raw",
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("maps")], 1n]], 16n],
                          sym("k_b")
                        ]
                      ],
                      [
                        sym("set!"),
                        sym("pending"),
                        [sym("call"), "rt_w1d_key_cmp_map_push", sym("maps"), sym("next_a"), sym("next_b"), sym("pending")]
                      ]
                    ],
                    [
                      sym("progn"),
                      [sym("set!"), sym("left"), [sym("load"), sym("val"), sym("values_ptr"), 8n]],
                      [sym("set!"), sym("right"), [sym("load"), sym("val"), sym("values_ptr"), 16n]],
                      [
                        sym("if"),
                        [sym(">"), sym("index"), 0n],
                        [
                          sym("let"),
                          [
                            [
                              sym("n"),
                              sym("i64"),
                              [sym("sar"), [sym("val->i64"), [sym("call"), "rt_b_vec_len", sym("left")]], 3n]
                            ],
                            [sym("idx"), sym("val"), [sym("fix-word"), [sym("shl"), sym("index"), 3n]]]
                          ],
                          [
                            sym("if"),
                            [sym("<"), [sym("+"), sym("index"), 1n], sym("n")],
                            [
                              sym("set!"),
                              sym("pending"),
                              [
                                sym("call"),
                                "rt_w1d_key_cmp_push",
                                sym("left"),
                                sym("right"),
                                [sym("+"), sym("index"), 1n],
                                sym("pending")
                              ]
                            ]
                          ],
                          [sym("set!"), sym("left"), [sym("call"), "rt_b_vec_ref", sym("left"), sym("idx")]],
                          [sym("set!"), sym("right"), [sym("call"), "rt_b_vec_ref", sym("right"), sym("idx")]]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_key_cmp_atom",
            [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("ra"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("if"), [sym("=="), sym("ra"), 0n], [sym("tailcall"), "rt_w1d_cmp_num", sym("a"), sym("b")]],
            [
              sym("if"),
              [sym("=="), sym("ra"), 1n],
              [
                sym("let"),
                [
                  [
                    sym("fa"),
                    sym("f64"),
                    [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5n]], 8n]
                  ],
                  [
                    sym("fb"),
                    sym("f64"),
                    [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5n]], 8n]
                  ]
                ],
                [sym("tailcall"), "rt_w1d_cmp_f64", sym("fa"), sym("fb")]
              ]
            ],
            [sym("if"), [sym("=="), sym("ra"), 2n], [sym("tailcall"), "rt_w1d_cmp_str", sym("a"), sym("b")]],
            [
              sym("if"),
              [sym("=="), sym("ra"), 3n],
              [
                sym("let"),
                [
                  [sym("sa"), sym("val"), [sym("call"), "rt_b_symbol_to_string", sym("a")]],
                  [sym("sb"), sym("val"), [sym("call"), "rt_b_symbol_to_string", sym("b")]]
                ],
                [sym("tailcall"), "rt_w1d_cmp_str", sym("sa"), sym("sb")]
              ]
            ],
            [sym("if"), [sym("=="), sym("ra"), 4n], [sym("ret"), 0n]],
            [
              sym("if"),
              [sym("=="), sym("ra"), 8n],
              [
                sym("let*"),
                [
                  [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5n]]],
                  [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5n]]],
                  [sym("sa"), sym("val"), [sym("load"), sym("val"), sym("oa"), 8n]],
                  [sym("sb"), sym("val"), [sym("load"), sym("val"), sym("ob"), 8n]]
                ],
                [
                  sym("tailcall"),
                  "rt_w1d_cmp_bytes",
                  [
                    sym("+"),
                    [sym("-"), [sym("val->i64"), sym("sa")], 2n],
                    [sym("+"), 16n, [sym("load"), sym("i64"), sym("oa"), 16n]]
                  ],
                  [sym("load"), sym("i64"), sym("oa"), 24n],
                  [
                    sym("+"),
                    [sym("-"), [sym("val->i64"), sym("sb")], 2n],
                    [sym("+"), 16n, [sym("load"), sym("i64"), sym("ob"), 16n]]
                  ],
                  [sym("load"), sym("i64"), sym("ob"), 24n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("ra"), 9n],
              [
                sym("let*"),
                [
                  [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5n]]],
                  [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5n]]],
                  [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8n]],
                  [sym("lb"), sym("i64"), [sym("load"), sym("i64"), sym("ob"), 8n]]
                ],
                [sym("if"), [sym("<"), sym("la"), sym("lb")], [sym("ret"), -1n]],
                [sym("if"), [sym(">"), sym("la"), sym("lb")], [sym("ret"), 1n]],
                [
                  sym("let"),
                  [[sym("i"), sym("i64"), 0n]],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), sym("la")],
                    [
                      sym("let"),
                      [
                        [sym("va"), sym("i64"), [sym("loadx"), sym("i64"), sym("oa"), sym("i"), 8n, 16n]],
                        [sym("vb"), sym("i64"), [sym("loadx"), sym("i64"), sym("ob"), sym("i"), 8n, 16n]]
                      ],
                      [sym("if"), [sym("<"), sym("va"), sym("vb")], [sym("ret"), -1n]],
                      [sym("if"), [sym(">"), sym("va"), sym("vb")], [sym("ret"), 1n]]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ]
                ],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("ra"), 11n],
              [
                sym("let*"),
                [
                  [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5n]]],
                  [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5n]]],
                  [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8n]],
                  [sym("lb"), sym("i64"), [sym("load"), sym("i64"), sym("ob"), 8n]]
                ],
                [sym("if"), [sym("<"), sym("la"), sym("lb")], [sym("ret"), -1n]],
                [sym("if"), [sym(">"), sym("la"), sym("lb")], [sym("ret"), 1n]],
                [
                  sym("let"),
                  [[sym("i"), sym("i64"), 0n]],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), sym("la")],
                    [
                      sym("let*"),
                      [
                        [sym("fa"), sym("f64"), [sym("loadx"), sym("f64"), sym("oa"), sym("i"), 8n, 16n]],
                        [sym("fb"), sym("f64"), [sym("loadx"), sym("f64"), sym("ob"), sym("i"), 8n, 16n]],
                        [sym("cf"), sym("i64"), [sym("call"), "rt_w1d_cmp_f64", sym("fa"), sym("fb")]]
                      ],
                      [sym("if"), [sym("!="), sym("cf"), 0n], [sym("ret"), sym("cf")]]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ]
                ],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("ra"), 12n],
              [
                sym("let*"),
                [
                  [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5n]]],
                  [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5n]]],
                  [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8n]],
                  [sym("lb"), sym("i64"), [sym("load"), sym("i64"), sym("ob"), 8n]]
                ],
                [sym("if"), [sym("<"), sym("la"), sym("lb")], [sym("ret"), -1n]],
                [sym("if"), [sym(">"), sym("la"), sym("lb")], [sym("ret"), 1n]],
                [
                  sym("let"),
                  [[sym("i"), sym("i64"), 0n]],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), sym("la")],
                    [
                      sym("let*"),
                      [
                        [sym("fa"), sym("f64"), [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("oa"), sym("i"), 4n, 16n]]],
                        [sym("fb"), sym("f64"), [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("ob"), sym("i"), 4n, 16n]]],
                        [sym("cf"), sym("i64"), [sym("call"), "rt_w1d_cmp_f64", sym("fa"), sym("fb")]]
                      ],
                      [sym("if"), [sym("!="), sym("cf"), 0n], [sym("ret"), sym("cf")]]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ]
                ],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("ra"), 13n],
              [
                sym("let*"),
                [
                  [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5n]]],
                  [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5n]]],
                  [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8n]],
                  [sym("lb"), sym("i64"), [sym("load"), sym("i64"), sym("ob"), 8n]]
                ],
                [sym("if"), [sym("<"), sym("la"), sym("lb")], [sym("ret"), -1n]],
                [sym("if"), [sym(">"), sym("la"), sym("lb")], [sym("ret"), 1n]],
                [
                  sym("let"),
                  [[sym("i"), sym("i64"), 0n]],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), sym("la")],
                    [
                      sym("let"),
                      [
                        [
                          sym("va"),
                          sym("i64"),
                          [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("oa"), sym("i"), 4n, 16n]]
                        ],
                        [
                          sym("vb"),
                          sym("i64"),
                          [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("ob"), sym("i"), 4n, 16n]]
                        ]
                      ],
                      [sym("if"), [sym("<"), sym("va"), sym("vb")], [sym("ret"), -1n]],
                      [sym("if"), [sym(">"), sym("va"), sym("vb")], [sym("ret"), 1n]]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ]
                ],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("ra"), 14n],
              [
                sym("let*"),
                [
                  [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5n]]],
                  [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5n]]],
                  [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8n]],
                  [sym("lb"), sym("i64"), [sym("load"), sym("i64"), sym("ob"), 8n]]
                ],
                [sym("if"), [sym("<"), sym("la"), sym("lb")], [sym("ret"), -1n]],
                [sym("if"), [sym(">"), sym("la"), sym("lb")], [sym("ret"), 1n]],
                [
                  sym("let"),
                  [[sym("i"), sym("i64"), 0n]],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), sym("la")],
                    [
                      sym("let"),
                      [
                        [
                          sym("va"),
                          sym("i64"),
                          [sym("zext"), sym("i64"), [sym("loadx"), sym("i8"), sym("oa"), sym("i"), 1n, 16n]]
                        ],
                        [
                          sym("vb"),
                          sym("i64"),
                          [sym("zext"), sym("i64"), [sym("loadx"), sym("i8"), sym("ob"), sym("i"), 1n, 16n]]
                        ]
                      ],
                      [sym("if"), [sym("<"), sym("va"), sym("vb")], [sym("ret"), -1n]],
                      [sym("if"), [sym(">"), sym("va"), sym("vb")], [sym("ret"), 1n]]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ]
                ],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("sa"), sym("val"), [sym("call"), "rt_b_str", sym("a")]],
                [sym("sb"), sym("val"), [sym("call"), "rt_b_str", sym("b")]]
              ],
              [sym("tailcall"), "rt_w1d_cmp_str", sym("sa"), sym("sb")]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_alloc_nil_vec",
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
              sym("let*"),
              [
                [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("*"), sym("n"), 8n]]],
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                [sym("i"), sym("i64"), 0n]
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 104n]],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [sym("storex"), sym("val"), sym("pp"), sym("i"), 8n, 16n, [null]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_sort_keys",
            [[sym("ks"), sym("val")], [sym("n"), sym("i64")], [sym("cache"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("if"), [sym("<="), sym("n"), 1n], [sym("ret"), sym("ks")]],
            [
              sym("let*"),
              [
                [sym("v0"), sym("val"), [sym("call"), "rt_w1d_alloc_nil_vec", sym("n")]],
                [sym("v1"), sym("val"), [sym("call"), "rt_w1d_alloc_nil_vec", sym("n")]],
                [sym("cur"), sym("val"), sym("ks")],
                [sym("idx"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("idx"), sym("n")],
                [
                  sym("let"),
                  [
                    [
                      sym("k"),
                      sym("val"),
                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
                    ]
                  ],
                  [
                    sym("storex"),
                    sym("val"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v0")], 5n]],
                    sym("idx"),
                    8n,
                    16n,
                    sym("k")
                  ],
                  [
                    sym("set!"),
                    sym("cur"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
                  ],
                  [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1n]]
                ]
              ],
              [
                sym("let"),
                [
                  [sym("src"), sym("val"), sym("v0")],
                  [sym("dst"), sym("val"), sym("v1")],
                  [sym("width"), sym("i64"), 1n]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("width"), sym("n")],
                  [
                    sym("let"),
                    [[sym("lo"), sym("i64"), 0n]],
                    [
                      sym("while"),
                      [sym("<"), sym("lo"), sym("n")],
                      [
                        sym("let*"),
                        [
                          [sym("mid"), sym("i64"), [sym("+"), sym("lo"), sym("width")]],
                          [sym("hi"), sym("i64"), [sym("+"), sym("mid"), sym("width")]]
                        ],
                        [sym("if"), [sym(">"), sym("mid"), sym("n")], [sym("set!"), sym("mid"), sym("n")]],
                        [sym("if"), [sym(">"), sym("hi"), sym("n")], [sym("set!"), sym("hi"), sym("n")]],
                        [
                          sym("let"),
                          [
                            [sym("il"), sym("i64"), sym("lo")],
                            [sym("ir"), sym("i64"), sym("mid")],
                            [sym("ok"), sym("i64"), sym("lo")]
                          ],
                          [
                            sym("while"),
                            [sym("<"), sym("ok"), sym("hi")],
                            [
                              sym("if"),
                              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                              [sym("call-void"), "rt_w1d_sb_charge", 1n]
                            ],
                            [
                              sym("let"),
                              [[sym("take_left"), sym("b1"), [sym("=="), 0n, 1n]]],
                              [
                                sym("if"),
                                [sym(">="), sym("ir"), sym("hi")],
                                [sym("set!"), sym("take_left"), [sym("=="), 0n, 0n]],
                                [
                                  sym("if"),
                                  [sym("<"), sym("il"), sym("mid")],
                                  [
                                    sym("let*"),
                                    [
                                      [
                                        sym("el"),
                                        sym("val"),
                                        [
                                          sym("loadx"),
                                          sym("val"),
                                          [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("src")], 5n]],
                                          sym("il"),
                                          8n,
                                          16n
                                        ]
                                      ],
                                      [
                                        sym("er"),
                                        sym("val"),
                                        [
                                          sym("loadx"),
                                          sym("val"),
                                          [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("src")], 5n]],
                                          sym("ir"),
                                          8n,
                                          16n
                                        ]
                                      ],
                                      [sym("c"), sym("i64"), [sym("call"), "rt_w1d_key_cmp", sym("el"), sym("er"), sym("cache")]]
                                    ],
                                    [sym("if"), [sym("<="), sym("c"), 0n], [sym("set!"), sym("take_left"), [sym("=="), 0n, 0n]]]
                                  ]
                                ]
                              ],
                              [
                                sym("if"),
                                sym("take_left"),
                                [
                                  sym("let"),
                                  [
                                    [
                                      sym("el"),
                                      sym("val"),
                                      [
                                        sym("loadx"),
                                        sym("val"),
                                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("src")], 5n]],
                                        sym("il"),
                                        8n,
                                        16n
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("storex"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("dst")], 5n]],
                                    sym("ok"),
                                    8n,
                                    16n,
                                    sym("el")
                                  ],
                                  [sym("set!"), sym("il"), [sym("+"), sym("il"), 1n]]
                                ],
                                [
                                  sym("let"),
                                  [
                                    [
                                      sym("er"),
                                      sym("val"),
                                      [
                                        sym("loadx"),
                                        sym("val"),
                                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("src")], 5n]],
                                        sym("ir"),
                                        8n,
                                        16n
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("storex"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("dst")], 5n]],
                                    sym("ok"),
                                    8n,
                                    16n,
                                    sym("er")
                                  ],
                                  [sym("set!"), sym("ir"), [sym("+"), sym("ir"), 1n]]
                                ]
                              ],
                              [sym("set!"), sym("ok"), [sym("+"), sym("ok"), 1n]]
                            ]
                          ]
                        ],
                        [sym("set!"), sym("lo"), [sym("+"), sym("lo"), [sym("*"), sym("width"), 2n]]]
                      ]
                    ]
                  ],
                  [
                    sym("let"),
                    [[sym("tmp"), sym("val"), sym("src")]],
                    [sym("set!"), sym("src"), sym("dst")],
                    [sym("set!"), sym("dst"), sym("tmp")]
                  ],
                  [sym("set!"), sym("width"), [sym("*"), sym("width"), 2n]]
                ],
                [
                  sym("let"),
                  [[sym("out"), sym("val"), [null]], [sym("j"), sym("i64"), [sym("-"), sym("n"), 1n]]],
                  [
                    sym("while"),
                    [sym(">="), sym("j"), 0n],
                    [
                      sym("let"),
                      [
                        [
                          sym("ek"),
                          sym("val"),
                          [
                            sym("loadx"),
                            sym("val"),
                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("src")], 5n]],
                            sym("j"),
                            8n,
                            16n
                          ]
                        ]
                      ],
                      [sym("set!"), sym("out"), [sym("call"), "rt_b_cons", sym("ek"), sym("out")]],
                      [sym("set!"), sym("j"), [sym("-"), sym("j"), 1n]]
                    ]
                  ],
                  [sym("ret"), sym("out")]
                ]
              ]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_hnode_keys",
            [[sym("hn"), sym("val")], [sym("acc"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
              sym("let*"),
              [
                [
                  sym("ns"),
                  sym("i64"),
                  [
                    sym("shr"),
                    [
                      sym("-"),
                      [
                        sym("shr"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]], 0n],
                        8n
                      ],
                      16n
                    ],
                    3n
                  ]
                ],
                [sym("cur"), sym("val"), sym("acc")],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("ns")],
                [
                  sym("let*"),
                  [
                    [
                      sym("el"),
                      sym("val"),
                      [
                        sym("loadx"),
                        sym("val"),
                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]],
                        sym("i"),
                        8n,
                        16n
                      ]
                    ],
                    [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("ew"), 7n], 1n],
                    [
                      sym("let"),
                      [[sym("k"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ew"), 1n]], 8n]]],
                      [sym("set!"), sym("cur"), [sym("call"), "rt_b_cons", sym("k"), sym("cur")]]
                    ],
                    [sym("set!"), sym("cur"), [sym("call"), "rt_w1d_hnode_keys", sym("el"), sym("cur")]]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("ret"), sym("cur")]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_map_keys_raw",
            [[sym("m"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
              sym("let"),
              [
                [
                  sym("root"),
                  sym("val"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("m")], 5n]], 16n]
                ]
              ],
              [sym("if"), [sym("=="), [sym("val->i64"), sym("root")], 7n], [sym("ret"), [null]]],
              [sym("tailcall"), "rt_w1d_hnode_keys", sym("root"), [null]]
            ]
          ],
          [
            sym("routine"),
            "rt_b_map_keys",
            [[sym("m"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
              sym("let"),
              [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("w"), 7n], 5n],
                [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
              ],
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
                  168n
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
              ],
              [
                sym("let*"),
                [
                  [sym("cnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
                  [sym("raw_keys"), sym("val"), [sym("call"), "rt_w1d_map_keys_raw", sym("m")]]
                ],
                [sym("tailcall"), "rt_w1d_sort_keys", sym("raw_keys"), sym("cnt"), [null]]
              ]
            ]
          ],
          [
            sym("routine"),
            "rt_b_map_from_pairs",
            [[sym("pairs"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
              sym("let"),
              [[sym("cur"), sym("val"), sym("pairs")], [sym("acc"), sym("val"), [sym("call"), "rt_b_make_map"]]],
              [
                sym("while"),
                [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
                [
                  sym("let*"),
                  [
                    [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]]],
                    [sym("pr"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8n]],
                    [sym("tl"), sym("val"), [sym("load"), sym("val"), sym("cp"), 16n]],
                    [sym("pw"), sym("i64"), [sym("val->i64"), sym("pr")]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("pw"), 7n], 1n],
                    [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
                  ],
                  [
                    sym("let"),
                    [
                      [sym("pk"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("pw"), 1n]], 8n]],
                      [
                        sym("pv"),
                        sym("val"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("pw"), 1n]], 16n]
                      ]
                    ],
                    [sym("set!"), sym("acc"), [sym("call"), "rt_b_map_put", sym("acc"), sym("pk"), sym("pv")]],
                    [sym("set!"), sym("cur"), sym("tl")]
                  ]
                ]
              ],
              [sym("ret"), sym("acc")]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_hnode_merge_into",
            [[sym("hn"), sym("val")], [sym("m"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
              sym("let*"),
              [
                [
                  sym("ns"),
                  sym("i64"),
                  [
                    sym("shr"),
                    [
                      sym("-"),
                      [
                        sym("shr"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]], 0n],
                        8n
                      ],
                      16n
                    ],
                    3n
                  ]
                ],
                [sym("acc"), sym("val"), sym("m")],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("ns")],
                [
                  sym("let*"),
                  [
                    [
                      sym("el"),
                      sym("val"),
                      [
                        sym("loadx"),
                        sym("val"),
                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]],
                        sym("i"),
                        8n,
                        16n
                      ]
                    ],
                    [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("ew"), 7n], 1n],
                    [
                      sym("let"),
                      [
                        [sym("pk"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ew"), 1n]], 8n]],
                        [
                          sym("pv"),
                          sym("val"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ew"), 1n]], 16n]
                        ]
                      ],
                      [sym("set!"), sym("acc"), [sym("call"), "rt_b_map_put", sym("acc"), sym("pk"), sym("pv")]]
                    ],
                    [sym("set!"), sym("acc"), [sym("call"), "rt_w1d_hnode_merge_into", sym("el"), sym("acc")]]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("ret"), sym("acc")]
            ]
          ],
          [
            sym("routine"),
            "rt_b_map_merge",
            [[sym("m1"), sym("val")], [sym("m2"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
              sym("let"),
              [
                [sym("w1"), sym("i64"), [sym("val->i64"), sym("m1")]],
                [sym("w2"), sym("i64"), [sym("val->i64"), sym("m2")]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("w1"), 7n], 5n],
                [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
              ],
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w1"), 5n]], 0n], 248n],
                  168n
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("w2"), 7n], 5n],
                [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
              ],
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w2"), 5n]], 0n], 248n],
                  168n
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
              ],
              [
                sym("let"),
                [
                  [
                    sym("r1"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w1"), 5n]], 16n]
                  ]
                ],
                [sym("if"), [sym("=="), [sym("val->i64"), sym("r1")], 7n], [sym("ret"), sym("m2")]],
                [
                  sym("let"),
                  [
                    [
                      sym("r2"),
                      sym("val"),
                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("m2")], 5n]], 16n]
                    ]
                  ],
                  [sym("if"), [sym("=="), [sym("val->i64"), sym("r2")], 7n], [sym("ret"), sym("m1")]],
                  [sym("tailcall"), "rt_w1d_hnode_merge_into", sym("r2"), sym("m1")]
                ]
              ]
            ]
          ],
          [
            sym("routine"),
            "rt_w1d_slice_eq_range",
            [[sym("sl"), sym("val")], [sym("b2"), sym("i64")], [sym("len2"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
              sym("let"),
              [[sym("sw"), sym("i64"), [sym("val->i64"), sym("sl")]]],
              [sym("if"), [sym("!="), [sym("and"), sym("sw"), 7n], 5n], [sym("ret"), 0n]],
              [
                sym("let"),
                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("sw"), 5n]]]],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("sp"), 0n], 248n], 200n],
                  [sym("ret"), 0n]
                ],
                [sym("if"), [sym("!="), [sym("load"), sym("i64"), sym("sp"), 24n], sym("len2")], [sym("ret"), 0n]],
                [
                  sym("let*"),
                  [
                    [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("sp"), 8n]],
                    [sym("off"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]],
                    [
                      sym("b1"),
                      sym("i64"),
                      [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n], 16n], sym("off")]
                    ]
                  ],
                  [sym("if"), [sym("=="), sym("b1"), sym("b2")], [sym("ret"), 1n]],
                  [sym("tailcall"), "rt_w1d_eq_bytes_raw", sym("b1"), sym("len2"), sym("b2"), sym("len2")]
                ]
              ]
            ]
          ],
          [
            sym("routine"),
            "rt_map_get_str_range",
            [[sym("m"), sym("val")], [sym("s"), sym("val")], [sym("i"), sym("val")], [sym("j"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
              sym("let"),
              [
                [sym("wi"), sym("i64"), [sym("val->i64"), sym("i")]],
                [sym("wj"), sym("i64"), [sym("val->i64"), sym("j")]]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
                  [sym("!="), [sym("and"), sym("wj"), 7n], 0n]
                ],
                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
              ],
              [
                sym("let*"),
                [
                  [sym("si"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
                  [sym("sj"), sym("i64"), [sym("sar"), sym("wj"), 3n]],
                  [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                  [sym("ts"), sym("i64"), [sym("and"), sym("ws"), 7n]],
                  [sym("base"), sym("i64"), 0n],
                  [sym("slen"), sym("i64"), 0n]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("ts"), 2n],
                  [
                    sym("let"),
                    [[sym("os"), sym("i64"), [sym("-"), sym("ws"), 2n]]],
                    [sym("set!"), sym("slen"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8n]],
                    [sym("set!"), sym("base"), [sym("+"), sym("os"), 16n]]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("=="), sym("ts"), 5n],
                      [
                        sym("=="),
                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 0n], 248n],
                        200n
                      ]
                    ],
                    [
                      sym("let*"),
                      [
                        [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]]],
                        [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("sp"), 8n]],
                        [sym("off"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]]
                      ],
                      [sym("set!"), sym("slen"), [sym("load"), sym("i64"), sym("sp"), 24n]],
                      [
                        sym("set!"),
                        sym("base"),
                        [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n], 16n], sym("off")]
                      ]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("<"), sym("si"), 0n],
                    [sym(">"), sym("si"), sym("sj")],
                    [sym(">"), sym("sj"), sym("slen")]
                  ],
                  [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
                ],
                [
                  sym("let"),
                  [[sym("wm"), sym("i64"), [sym("val->i64"), sym("m")]]],
                  [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wm"), 7n], 5n],
                    [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
                  ],
                  [
                    sym("if"),
                    [
                      sym("!="),
                      [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wm"), 5n]], 0n], 248n],
                      168n
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_map"], [sym("ret"), [null]]]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("cur"),
                        sym("val"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("wm"), 5n]], 16n]
                      ]
                    ],
                    [sym("if"), [sym("=="), [sym("val->i64"), sym("cur")], 7n], [sym("ret"), [null]]],
                    [
                      sym("let*"),
                      [
                        [sym("rptr"), sym("i64"), [sym("+"), sym("base"), sym("si")]],
                        [sym("rlen"), sym("i64"), [sym("-"), sym("sj"), sym("si")]],
                        [sym("h"), sym("i64"), [sym("call"), "rt_w1d_hash_bytes", sym("rptr"), sym("rlen")]],
                        [sym("sh"), sym("i64"), 0n]
                      ],
                      [
                        sym("while"),
                        [sym("=="), 1n, 1n],
                        [
                          sym("let*"),
                          [
                            [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 5n]]],
                            [sym("bm"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]]
                          ],
                          [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("bm"), 4294967296n], 0n],
                            [
                              sym("let*"),
                              [
                                [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]],
                                [sym("ns"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n]],
                                [sym("idx"), sym("i64"), 0n]
                              ],
                              [
                                sym("while"),
                                [sym("<"), sym("idx"), sym("ns")],
                                [
                                  sym("let*"),
                                  [
                                    [sym("pr"), sym("val"), [sym("loadx"), sym("val"), sym("cp"), sym("idx"), 8n, 16n]],
                                    [
                                      sym("pk"),
                                      sym("val"),
                                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pr")], 1n]], 8n]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("!="), [sym("call"), "rt_w1d_slice_eq_range", sym("pk"), sym("rptr"), sym("rlen")], 0n],
                                    [
                                      sym("ret"),
                                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pr")], 1n]], 16n]
                                    ]
                                  ]
                                ],
                                [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1n]]
                              ],
                              [sym("ret"), [null]]
                            ]
                          ],
                          [
                            sym("let*"),
                            [
                              [sym("bit_idx"), sym("i64"), [sym("and"), [sym("shr"), sym("h"), sym("sh")], 31n]],
                              [sym("bit"), sym("i64"), [sym("shl"), 1n, sym("bit_idx")]]
                            ],
                            [sym("if"), [sym("=="), [sym("and"), sym("bm"), sym("bit")], 0n], [sym("ret"), [null]]],
                            [
                              sym("let*"),
                              [
                                [sym("slot_idx"), sym("i64"), [sym("popcnt"), [sym("and"), sym("bm"), [sym("-"), sym("bit"), 1n]]]],
                                [sym("el"), sym("val"), [sym("loadx"), sym("val"), sym("cp"), sym("slot_idx"), 8n, 16n]],
                                [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]]
                              ],
                              [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("ew"), 7n], 1n],
                                [
                                  sym("let"),
                                  [[sym("pk"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ew"), 1n]], 8n]]],
                                  [
                                    sym("if"),
                                    [sym("!="), [sym("call"), "rt_w1d_slice_eq_range", sym("pk"), sym("rptr"), sym("rlen")], 0n],
                                    [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ew"), 1n]], 16n]],
                                    [sym("ret"), [null]]
                                  ]
                                ]
                              ],
                              [sym("set!"), sym("cur"), sym("el")],
                              [sym("set!"), sym("sh"), [sym("+"), sym("sh"), 5n]]
                            ]
                          ]
                        ]
                      ],
                      [sym("ret"), [null]]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ]
      )
    )
  );
}

/**
 * Returns Wave 1 Data zero-copy string slice routines (slice, ref, eq, conversions)
 * along with range-based string equality, search, and join utilities.
 */
export function xaAirRtW1dSliceRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_slice_chk",
      [[sym("s"), sym("val")], [sym("i"), sym("val")], [sym("j"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("i")]],
          [sym("wj"), sym("i64"), [sym("val->i64"), sym("j")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wj"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("si"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
            [sym("sj"), sym("i64"), [sym("sar"), sym("wj"), 3n]],
            [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
            [sym("ts"), sym("i64"), [sym("and"), sym("ws"), 7n]],
            [sym("slen"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), sym("ts"), 2n],
            [
              sym("set!"),
              sym("slen"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("ts"), 5n],
                [
                  sym("=="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 0n], 248n],
                  200n
                ]
              ],
              [
                sym("set!"),
                sym("slen"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 24n]
              ],
              [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("si"), 0n],
              [sym(">"), sym("si"), sym("sj")],
              [sym(">"), sym("sj"), sym("slen")]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [sym("ret"), [null]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_slice",
      [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("end"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("w1"), sym("i64"), [sym("val->i64"), sym("start")]],
          [sym("w2"), sym("i64"), [sym("val->i64"), sym("end")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("w1"), 7n], 0n],
            [sym("!="), [sym("and"), sym("w2"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
            [sym("ts"), sym("i64"), [sym("and"), sym("ws"), 7n]],
            [sym("bstr"), sym("val"), sym("s")],
            [sym("off0"), sym("i64"), 0n],
            [sym("len0"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), sym("ts"), 2n],
            [
              sym("set!"),
              sym("len0"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("ts"), 5n],
                [
                  sym("=="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 0n], 248n],
                  200n
                ]
              ],
              [
                sym("let"),
                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]]]],
                [sym("set!"), sym("bstr"), [sym("load"), sym("val"), sym("sp"), 8n]],
                [sym("set!"), sym("off0"), [sym("load"), sym("i64"), sym("sp"), 16n]],
                [sym("set!"), sym("len0"), [sym("load"), sym("i64"), sym("sp"), 24n]]
              ],
              [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
            ]
          ],
          [
            sym("let"),
            [
              [sym("si"), sym("i64"), [sym("sar"), sym("w1"), 3n]],
              [sym("ei"), sym("i64"), [sym("sar"), sym("w2"), 3n]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("<"), sym("si"), 0n],
                [sym(">"), sym("si"), sym("ei")],
                [sym(">"), sym("ei"), sym("len0")]
              ],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
            ],
            [
              sym("let*"),
              [
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32n]],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, 8392n],
              [sym("store"), sym("val"), sym("pp"), 8n, sym("bstr")],
              [sym("store"), sym("i64"), sym("pp"), 16n, [sym("+"), sym("off0"), sym("si")]],
              [sym("store"), sym("i64"), sym("pp"), 24n, [sym("-"), sym("ei"), sym("si")]],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_slicep",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 5n], [sym("ret"), [null]]],
        [
          sym("let"),
          [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n]]],
          [sym("ret"), [sym("if"), [sym("=="), [sym("and"), sym("hdr"), 248n], 200n], [sym("true")], [null]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_slice_len",
      [[sym("sl"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("sl")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 5n],
          [sym("progn"), [sym("call-void"), "rt_err_not_slice"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("sp"), 0n], 248n], 200n],
            [sym("progn"), [sym("call-void"), "rt_err_not_slice"], [sym("ret"), [null]]]
          ],
          [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), sym("sp"), 24n], 3n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_slice_ref",
      [[sym("sl"), sym("val")], [sym("idx"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("sl")]],
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 5n],
          [sym("progn"), [sym("call-void"), "rt_err_not_slice"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("sp"), 0n], 248n], 200n],
            [sym("progn"), [sym("call-void"), "rt_err_not_slice"], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 24n]],
              [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]]
            ],
            [sym("if"), [sym("<"), sym("i"), 0n], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("slen")]]],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("i"), 0n], [sym(">="), sym("i"), sym("slen")]],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
            ],
            [
              sym("let*"),
              [
                [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("sp"), 8n]],
                [sym("off"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]],
                [
                  sym("bp"),
                  sym("ptr"),
                  [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n], 16n]]
                ],
                [sym("b"), sym("i8"), [sym("load"), sym("i8"), sym("bp"), [sym("+"), sym("off"), sym("i")]]]
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("zext"), sym("i64"), sym("b")], 3n]]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_slice_eq",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("tailcall"), "rt_w1d_slice_eq_full", sym("a"), sym("b")]
        ],
        [
          sym("if"),
          [sym("=="), [sym("and"), sym("wa"), 7n], 2n],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("wb"), 7n], 2n],
              [
                sym("tailcall"),
                "rt_w1d_eq_bytes_val",
                [sym("+"), sym("wa"), 14n],
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 2n]], 8n],
                [sym("+"), sym("wb"), 14n],
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 2n]], 8n]
              ]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("and"), sym("wb"), 7n], 5n],
                [
                  sym("!="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 0n], 248n],
                  200n
                ]
              ],
              [sym("tailcall"), "rt_w1d_slice_eq_full", sym("a"), sym("b")]
            ],
            [
              sym("let"),
              [[sym("spb"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]]]],
              [
                sym("tailcall"),
                "rt_w1d_eq_bytes_val",
                [sym("+"), sym("wa"), 14n],
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 2n]], 8n],
                [
                  sym("+"),
                  [sym("+"), [sym("val->i64"), [sym("load"), sym("val"), sym("spb"), 8n]], 14n],
                  [sym("load"), sym("i64"), sym("spb"), 16n]
                ],
                [sym("load"), sym("i64"), sym("spb"), 24n]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wa"), 7n], 5n],
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 0n], 248n],
              200n
            ]
          ],
          [sym("tailcall"), "rt_w1d_slice_eq_full", sym("a"), sym("b")]
        ],
        [
          sym("let*"),
          [
            [sym("spa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]]],
            [
              sym("pa"),
              sym("i64"),
              [
                sym("+"),
                [sym("+"), [sym("val->i64"), [sym("load"), sym("val"), sym("spa"), 8n]], 14n],
                [sym("load"), sym("i64"), sym("spa"), 16n]
              ]
            ],
            [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("spa"), 24n]]
          ],
          [
            sym("if"),
            [sym("=="), [sym("and"), sym("wb"), 7n], 2n],
            [
              sym("tailcall"),
              "rt_w1d_eq_bytes_val",
              sym("pa"),
              sym("la"),
              [sym("+"), sym("wb"), 14n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wb"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 0n], 248n],
                200n
              ]
            ],
            [sym("tailcall"), "rt_w1d_slice_eq_full", sym("a"), sym("b")]
          ],
          [
            sym("let"),
            [[sym("spb"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]]]],
            [
              sym("tailcall"),
              "rt_w1d_eq_bytes_val",
              sym("pa"),
              sym("la"),
              [
                sym("+"),
                [sym("+"), [sym("val->i64"), [sym("load"), sym("val"), sym("spb"), 8n]], 14n],
                [sym("load"), sym("i64"), sym("spb"), 16n]
              ],
              [sym("load"), sym("i64"), sym("spb"), 24n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_slice_eq_full",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]],
          [sym("ta"), sym("i64"), [sym("and"), sym("wa"), 7n]],
          [sym("tb"), sym("i64"), [sym("and"), sym("wb"), 7n]],
          [sym("ba"), sym("i64"), 0n],
          [sym("la"), sym("i64"), 0n],
          [sym("bb"), sym("i64"), 0n],
          [sym("lb"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("=="), sym("ta"), 2n],
          [
            sym("progn"),
            [
              sym("set!"),
              sym("la"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 2n]], 8n]
            ],
            [sym("set!"), sym("ba"), [sym("+"), [sym("-"), sym("wa"), 2n], 16n]]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("ta"), 5n],
              [
                sym("=="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 0n], 248n],
                200n
              ]
            ],
            [
              sym("let*"),
              [
                [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]]],
                [sym("bs"), sym("val"), [sym("load"), sym("val"), sym("sp"), 8n]]
              ],
              [sym("set!"), sym("la"), [sym("load"), sym("i64"), sym("sp"), 24n]],
              [
                sym("set!"),
                sym("ba"),
                [
                  sym("+"),
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("bs")], 2n], 16n],
                  [sym("load"), sym("i64"), sym("sp"), 16n]
                ]
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tb"), 2n],
          [
            sym("progn"),
            [
              sym("set!"),
              sym("lb"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 2n]], 8n]
            ],
            [sym("set!"), sym("bb"), [sym("+"), [sym("-"), sym("wb"), 2n], 16n]]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("tb"), 5n],
              [
                sym("=="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 0n], 248n],
                200n
              ]
            ],
            [
              sym("let*"),
              [
                [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]]],
                [sym("bs"), sym("val"), [sym("load"), sym("val"), sym("sp"), 8n]]
              ],
              [sym("set!"), sym("lb"), [sym("load"), sym("i64"), sym("sp"), 24n]],
              [
                sym("set!"),
                sym("bb"),
                [
                  sym("+"),
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("bs")], 2n], 16n],
                  [sym("load"), sym("i64"), sym("sp"), 16n]
                ]
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
          ]
        ],
        [sym("if"), [sym("!="), sym("la"), sym("lb")], [sym("ret"), [null]]],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("la"), 6n]]]
        ],
        [sym("if"), [sym("=="), sym("ba"), sym("bb")], [sym("ret"), [sym("true")]]],
        [
          sym("ret"),
          [
            sym("if"),
            [sym("!="), [sym("call"), "rt_w1d_eq_bytes_raw", sym("ba"), sym("la"), sym("bb"), sym("lb")], 0n],
            [sym("true")],
            [null]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_slice_to_string",
      [[sym("sl"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("sl")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 5n],
          [sym("progn"), [sym("call-void"), "rt_err_not_slice"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [
            sym("!="),
            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
            200n
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_slice"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 24n]
            ]
          ],
          [sym("if"), [sym("<="), sym("slen"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
          [
            sym("if"),
            [sym("=="), sym("slen"), 1n],
            [
              sym("let*"),
              [
                [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]],
                [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("sp"), 8n]],
                [sym("off"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]],
                [
                  sym("b"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i8"),
                      [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n], 16n]],
                      sym("off")
                    ]
                  ]
                ],
                [sym("tbl"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_byte_strs"]]]
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), [sym("+"), sym("tbl"), [sym("*"), sym("b"), 24n]], 2n]]]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("slen")]],
              [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]],
              [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("sl")], 5n]]],
              [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("sp"), 8n]],
              [sym("off"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]],
              [
                sym("src"),
                sym("i64"),
                [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n], 16n], sym("off")]
              ]
            ],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
              [sym("i64->ptr"), sym("src")],
              sym("slen")
            ],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_slice_to_symbol",
      [[sym("sl"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("sl")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 5n],
          [sym("progn"), [sym("call-void"), "rt_err_not_slice"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("sp"), 0n], 248n], 200n],
            [sym("progn"), [sym("call-void"), "rt_err_not_slice"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 24n]]],
            [
              sym("if"),
              [sym("<="), sym("slen"), 512n],
              [
                sym("let*"),
                [
                  [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("sp"), 8n]],
                  [sym("off"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]],
                  [
                    sym("src"),
                    sym("i64"),
                    [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n], 16n], sym("off")]
                  ]
                ],
                [sym("tailcall"), "rt_intern_buf_ptr", sym("src"), sym("slen")]
              ],
              [
                sym("let"),
                [[sym("s"), sym("val"), [sym("call"), "rt_b_slice_to_string", sym("sl")]]],
                [sym("tailcall"), "rt_b_string_to_symbol", sym("s")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_str_range_eq",
      [[sym("s"), sym("val")], [sym("i"), sym("val")], [sym("j"), sym("val")], [sym("other"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("i")]],
          [sym("wj"), sym("i64"), [sym("val->i64"), sym("j")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wj"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("si"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
            [sym("sj"), sym("i64"), [sym("sar"), sym("wj"), 3n]],
            [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
            [sym("ts"), sym("i64"), [sym("and"), sym("ws"), 7n]],
            [sym("ba"), sym("i64"), 0n],
            [sym("slen"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), sym("ts"), 2n],
            [
              sym("progn"),
              [
                sym("set!"),
                sym("slen"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
              ],
              [sym("set!"), sym("ba"), [sym("+"), [sym("-"), sym("ws"), 2n], 16n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("ts"), 5n],
                [
                  sym("=="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 0n], 248n],
                  200n
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]]],
                  [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("sp"), 8n]]
                ],
                [sym("set!"), sym("slen"), [sym("load"), sym("i64"), sym("sp"), 24n]],
                [
                  sym("set!"),
                  sym("ba"),
                  [
                    sym("+"),
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n], 16n],
                    [sym("load"), sym("i64"), sym("sp"), 16n]
                  ]
                ]
              ],
              [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("si"), 0n],
              [sym(">"), sym("si"), sym("sj")],
              [sym(">"), sym("sj"), sym("slen")]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("wo"), sym("i64"), [sym("val->i64"), sym("other")]],
              [sym("to"), sym("i64"), [sym("and"), sym("wo"), 7n]],
              [sym("bb"), sym("i64"), 0n],
              [sym("lb"), sym("i64"), 0n]
            ],
            [
              sym("if"),
              [sym("=="), sym("to"), 2n],
              [
                sym("progn"),
                [
                  sym("set!"),
                  sym("lb"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wo"), 2n]], 8n]
                ],
                [sym("set!"), sym("bb"), [sym("+"), [sym("-"), sym("wo"), 2n], 16n]]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), sym("to"), 5n],
                  [
                    sym("=="),
                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wo"), 5n]], 0n], 248n],
                    200n
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [sym("sp2"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("wo"), 5n]]],
                    [sym("bstr2"), sym("val"), [sym("load"), sym("val"), sym("sp2"), 8n]]
                  ],
                  [sym("set!"), sym("lb"), [sym("load"), sym("i64"), sym("sp2"), 24n]],
                  [
                    sym("set!"),
                    sym("bb"),
                    [
                      sym("+"),
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr2")], 2n], 16n],
                      [sym("load"), sym("i64"), sym("sp2"), 16n]
                    ]
                  ]
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
              ]
            ],
            [
              sym("let"),
              [[sym("rlen"), sym("i64"), [sym("-"), sym("sj"), sym("si")]]],
              [sym("if"), [sym("!="), sym("rlen"), sym("lb")], [sym("ret"), [null]]],
              [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("rlen"), 6n]]]
              ],
              [sym("if"), [sym("=="), [sym("+"), sym("ba"), sym("si")], sym("bb")], [sym("ret"), [sym("true")]]],
              [
                sym("ret"),
                [
                  sym("if"),
                  [
                    sym("!="),
                    [
                      sym("call"),
                      "rt_w1d_eq_bytes_raw",
                      [sym("+"), sym("ba"), sym("si")],
                      sym("rlen"),
                      sym("bb"),
                      sym("lb")
                    ],
                    0n
                  ],
                  [sym("true")],
                  [null]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_str_range_to_str",
      [[sym("s"), sym("val")], [sym("i"), sym("val")], [sym("j"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("i")]],
          [sym("wj"), sym("i64"), [sym("val->i64"), sym("j")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wj"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("si"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
            [sym("sj"), sym("i64"), [sym("sar"), sym("wj"), 3n]],
            [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
            [sym("ts"), sym("i64"), [sym("and"), sym("ws"), 7n]],
            [sym("slen"), sym("i64"), 0n],
            [sym("is_slice"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), sym("ts"), 2n],
            [
              sym("set!"),
              sym("slen"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("ts"), 5n],
                [
                  sym("=="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 0n], 248n],
                  200n
                ]
              ],
              [
                sym("progn"),
                [
                  sym("set!"),
                  sym("slen"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 24n]
                ],
                [sym("set!"), sym("is_slice"), 1n]
              ],
              [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("si"), 0n],
              [sym(">"), sym("si"), sym("sj")],
              [sym(">"), sym("sj"), sym("slen")]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("rlen"), sym("i64"), [sym("-"), sym("sj"), sym("si")]]],
            [sym("if"), [sym("=="), sym("rlen"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
            [
              sym("let*"),
              [
                [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("rlen")]],
                [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]],
                [sym("src"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [sym("=="), sym("is_slice"), 0n],
                [
                  sym("set!"),
                  sym("src"),
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], [sym("+"), 16n, sym("si")]]
                ],
                [
                  sym("let*"),
                  [
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 5n]]],
                    [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("sp"), 8n]],
                    [sym("off"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]]
                  ],
                  [
                    sym("set!"),
                    sym("src"),
                    [
                      sym("+"),
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n], [sym("+"), 16n, sym("off")]],
                      sym("si")
                    ]
                  ]
                ]
              ],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
                [sym("i64->ptr"), sym("src")],
                sym("rlen")
              ],
              [sym("ret"), sym("out")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_str_range_to_sym",
      [[sym("s"), sym("val")], [sym("i"), sym("val")], [sym("j"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("i")]],
          [sym("wj"), sym("i64"), [sym("val->i64"), sym("j")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wj"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("si"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
            [sym("sj"), sym("i64"), [sym("sar"), sym("wj"), 3n]],
            [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
            [sym("ts"), sym("i64"), [sym("and"), sym("ws"), 7n]],
            [sym("slen"), sym("i64"), 0n],
            [sym("is_slice"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), sym("ts"), 2n],
            [
              sym("set!"),
              sym("slen"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("ts"), 5n],
                [
                  sym("=="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 0n], 248n],
                  200n
                ]
              ],
              [
                sym("progn"),
                [
                  sym("set!"),
                  sym("slen"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 24n]
                ],
                [sym("set!"), sym("is_slice"), 1n]
              ],
              [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("si"), 0n],
              [sym(">"), sym("si"), sym("sj")],
              [sym(">"), sym("sj"), sym("slen")]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("rlen"), sym("i64"), [sym("-"), sym("sj"), sym("si")]]],
            [
              sym("if"),
              [sym("<="), sym("rlen"), 512n],
              [
                sym("let"),
                [[sym("src"), sym("i64"), 0n]],
                [
                  sym("if"),
                  [sym("=="), sym("is_slice"), 0n],
                  [
                    sym("set!"),
                    sym("src"),
                    [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n], sym("si")]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 5n]]],
                      [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("sp"), 8n]],
                      [sym("off"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]]
                    ],
                    [
                      sym("set!"),
                      sym("src"),
                      [
                        sym("+"),
                        [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n], [sym("+"), 16n, sym("off")]],
                        sym("si")
                      ]
                    ]
                  ]
                ],
                [sym("tailcall"), "rt_intern_buf_ptr", sym("src"), sym("rlen")]
              ],
              [
                sym("let"),
                [[sym("tmp"), sym("val"), [sym("call"), "rt_str_range_to_str", sym("s"), sym("i"), sym("j")]]],
                [sym("tailcall"), "rt_b_string_to_symbol", sym("tmp")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_string_eq_at",
      [[sym("s"), sym("val")], [sym("idx"), sym("val")], [sym("sub"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wsub"), sym("i64"), [sym("val->i64"), sym("sub")]],
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wsub"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
          ],
          [sym("tailcall"), "rt_w1d_string_eq_at_full", sym("s"), sym("idx"), sym("sub")]
        ],
        [
          sym("let*"),
          [
            [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ],
            [
              sym("n"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wsub"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("i"), 0n], [sym(">"), sym("i"), [sym("-"), sym("slen"), sym("n")]]],
            [sym("ret"), [null]]
          ],
          [
            sym("impl"),
            [
              sym("x86-64"),
              [
                sym("let"),
                [
                  [sym("a"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), [sym("+"), sym("i"), 14n]]]],
                  [sym("b"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wsub"), 14n]]]
                ],
                [
                  sym("if"),
                  [sym("<"), sym("n"), 16n],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym(">="), sym("n"), 8n],
                      [
                        sym("progn"),
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("=="), [sym("load"), sym("i64"), sym("a"), 0n], [sym("load"), sym("i64"), sym("b"), 0n]],
                            [
                              sym("=="),
                              [sym("load"), sym("i64"), sym("a"), [sym("-"), sym("n"), 8n]],
                              [sym("load"), sym("i64"), sym("b"), [sym("-"), sym("n"), 8n]]
                            ]
                          ],
                          [sym("ret"), [sym("true")]]
                        ],
                        [sym("ret"), [null]]
                      ]
                    ],
                    [
                      sym("let"),
                      [[sym("j"), sym("i64"), 0n]],
                      [
                        sym("while"),
                        [sym("<"), sym("j"), sym("n")],
                        [
                          sym("if"),
                          [
                            sym("!="),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("a"), sym("j")]],
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("b"), sym("j")]]
                          ],
                          [sym("ret"), [null]]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                      ],
                      [sym("ret"), [sym("true")]]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("k"), sym("i64"), [sym("shr"), [sym("-"), sym("n"), 1n], 4n]]],
                  [
                    sym("if"),
                    [
                      sym("!="),
                      [
                        sym("vmask"),
                        [
                          sym("veq"),
                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("a"), [sym("-"), sym("n"), 16n]],
                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("b"), [sym("-"), sym("n"), 16n]]
                        ]
                      ],
                      65535n
                    ],
                    [sym("ret"), [null]]
                  ],
                  [
                    sym("while"),
                    [sym(">"), sym("k"), 0n],
                    [
                      sym("if"),
                      [
                        sym("!="),
                        [
                          sym("vmask"),
                          [
                            sym("veq"),
                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("a"), 0n],
                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("b"), 0n]
                          ]
                        ],
                        65535n
                      ],
                      [sym("ret"), [null]]
                    ],
                    [sym("set!"), sym("a"), [sym("ptr+"), sym("a"), 16n]],
                    [sym("set!"), sym("b"), [sym("ptr+"), sym("b"), 16n]],
                    [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
                  ],
                  [sym("ret"), [sym("true")]]
                ]
              ]
            ],
            [
              sym("aarch64"),
              [
                sym("let"),
                [
                  [sym("a"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), [sym("+"), sym("i"), 14n]]]],
                  [sym("b"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wsub"), 14n]]]
                ],
                [
                  sym("if"),
                  [sym("<"), sym("n"), 16n],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym(">="), sym("n"), 8n],
                      [
                        sym("progn"),
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("=="), [sym("load"), sym("i64"), sym("a"), 0n], [sym("load"), sym("i64"), sym("b"), 0n]],
                            [
                              sym("=="),
                              [sym("load"), sym("i64"), sym("a"), [sym("-"), sym("n"), 8n]],
                              [sym("load"), sym("i64"), sym("b"), [sym("-"), sym("n"), 8n]]
                            ]
                          ],
                          [sym("ret"), [sym("true")]]
                        ],
                        [sym("ret"), [null]]
                      ]
                    ],
                    [
                      sym("let"),
                      [[sym("j"), sym("i64"), 0n]],
                      [
                        sym("while"),
                        [sym("<"), sym("j"), sym("n")],
                        [
                          sym("if"),
                          [
                            sym("!="),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("a"), sym("j")]],
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("b"), sym("j")]]
                          ],
                          [sym("ret"), [null]]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                      ],
                      [sym("ret"), [sym("true")]]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("k"), sym("i64"), [sym("shr"), [sym("-"), sym("n"), 1n], 4n]]],
                  [
                    sym("if"),
                    [
                      sym("=="),
                      [
                        sym("vred"),
                        sym("max"),
                        [
                          sym("veq"),
                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("a"), [sym("-"), sym("n"), 16n]],
                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("b"), [sym("-"), sym("n"), 16n]]
                        ]
                      ],
                      0n
                    ],
                    [sym("ret"), [null]]
                  ],
                  [
                    sym("while"),
                    [sym(">"), sym("k"), 0n],
                    [
                      sym("if"),
                      [
                        sym("=="),
                        [
                          sym("vred"),
                          sym("max"),
                          [
                            sym("veq"),
                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("a"), 0n],
                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("b"), 0n]
                          ]
                        ],
                        0n
                      ],
                      [sym("ret"), [null]]
                    ],
                    [sym("set!"), sym("a"), [sym("ptr+"), sym("a"), 16n]],
                    [sym("set!"), sym("b"), [sym("ptr+"), sym("b"), 16n]],
                    [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
                  ],
                  [sym("ret"), [sym("true")]]
                ]
              ]
            ]
          ],
          [
            sym("tailcall"),
            "rt_w1d_eq_bytes_val",
            [sym("+"), [sym("+"), [sym("-"), sym("ws"), 2n], 16n], sym("i")],
            sym("n"),
            [sym("+"), [sym("-"), sym("wsub"), 2n], 16n],
            sym("n")
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_eq_bytes_val",
      [[sym("pa"), sym("i64")], [sym("n"), sym("i64")], [sym("pb"), sym("i64")], [sym("lb"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [sym("if"), [sym("!="), sym("n"), sym("lb")], [sym("ret"), [null]]],
          [sym("if"), [sym("=="), sym("pa"), sym("pb")], [sym("ret"), [sym("true")]]],
          [
            sym("if"),
            [sym(">="), sym("n"), 16n],
            [
              sym("let"),
              [
                [sym("a"), sym("ptr"), [sym("i64->ptr"), sym("pa")]],
                [sym("b"), sym("ptr"), [sym("i64->ptr"), sym("pb")]],
                [sym("k"), sym("i64"), [sym("shr"), [sym("-"), sym("n"), 1n], 4n]]
              ],
              [
                sym("if"),
                [
                  sym("!="),
                  [
                    sym("vmask"),
                    [
                      sym("veq"),
                      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("a"), [sym("-"), sym("n"), 16n]],
                      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("b"), [sym("-"), sym("n"), 16n]]
                    ]
                  ],
                  65535n
                ],
                [sym("ret"), [null]]
              ],
              [
                sym("while"),
                [sym(">"), sym("k"), 0n],
                [
                  sym("if"),
                  [
                    sym("!="),
                    [
                      sym("vmask"),
                      [
                        sym("veq"),
                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("a"), 0n],
                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("b"), 0n]
                      ]
                    ],
                    65535n
                  ],
                  [sym("ret"), [null]]
                ],
                [sym("set!"), sym("a"), [sym("ptr+"), sym("a"), 16n]],
                [sym("set!"), sym("b"), [sym("ptr+"), sym("b"), 16n]],
                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
              ],
              [sym("ret"), [sym("true")]]
            ]
          ],
          [
            sym("if"),
            [sym(">="), sym("n"), 8n],
            [
              sym("progn"),
              [
                sym("if"),
                [
                  sym("and"),
                  [
                    sym("=="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0n],
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb")], 0n]
                  ],
                  [
                    sym("=="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa")], [sym("-"), sym("n"), 8n]],
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb")], [sym("-"), sym("n"), 8n]]
                  ]
                ],
                [sym("ret"), [sym("true")]]
              ],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("let"),
            [[sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("n")],
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("pa")], sym("i")]],
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("pb")], sym("i")]]
                ],
                [sym("ret"), [null]]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [sym("ret"), [sym("true")]]
          ]
        ],
        [
          sym("aarch64"),
          [sym("if"), [sym("!="), sym("n"), sym("lb")], [sym("ret"), [null]]],
          [sym("if"), [sym("=="), sym("pa"), sym("pb")], [sym("ret"), [sym("true")]]],
          [
            sym("if"),
            [sym(">="), sym("n"), 16n],
            [
              sym("let"),
              [
                [sym("a"), sym("ptr"), [sym("i64->ptr"), sym("pa")]],
                [sym("b"), sym("ptr"), [sym("i64->ptr"), sym("pb")]],
                [sym("k"), sym("i64"), [sym("shr"), [sym("-"), sym("n"), 1n], 4n]]
              ],
              [
                sym("if"),
                [
                  sym("=="),
                  [
                    sym("vred"),
                    sym("max"),
                    [
                      sym("veq"),
                      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("a"), [sym("-"), sym("n"), 16n]],
                      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("b"), [sym("-"), sym("n"), 16n]]
                    ]
                  ],
                  0n
                ],
                [sym("ret"), [null]]
              ],
              [
                sym("while"),
                [sym(">"), sym("k"), 0n],
                [
                  sym("if"),
                  [
                    sym("=="),
                    [
                      sym("vred"),
                      sym("max"),
                      [
                        sym("veq"),
                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("a"), 0n],
                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("b"), 0n]
                      ]
                    ],
                    0n
                  ],
                  [sym("ret"), [null]]
                ],
                [sym("set!"), sym("a"), [sym("ptr+"), sym("a"), 16n]],
                [sym("set!"), sym("b"), [sym("ptr+"), sym("b"), 16n]],
                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
              ],
              [sym("ret"), [sym("true")]]
            ]
          ],
          [
            sym("if"),
            [sym(">="), sym("n"), 8n],
            [
              sym("progn"),
              [
                sym("if"),
                [
                  sym("and"),
                  [
                    sym("=="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0n],
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb")], 0n]
                  ],
                  [
                    sym("=="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa")], [sym("-"), sym("n"), 8n]],
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb")], [sym("-"), sym("n"), 8n]]
                  ]
                ],
                [sym("ret"), [sym("true")]]
              ],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("let"),
            [[sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("n")],
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("pa")], sym("i")]],
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("pb")], sym("i")]]
                ],
                [sym("ret"), [null]]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [sym("ret"), [sym("true")]]
          ]
        ],
        [
          sym("portable"),
          [
            sym("ret"),
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_w1d_eq_bytes_raw", sym("pa"), sym("n"), sym("pb"), sym("lb")], 0n],
              [sym("true")],
              [null]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_string_eq_at_full",
      [[sym("s"), sym("val")], [sym("idx"), sym("val")], [sym("sub"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wsub"), sym("i64"), [sym("val->i64"), sym("sub")]],
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wsub"), 7n], 2n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("ti"), sym("i64"), [sym("and"), sym("wi"), 7n]]],
          [sym("if"), [sym("=="), sym("ti"), 6n], [sym("ret"), [null]]],
          [
            sym("if"),
            [sym("!="), sym("ti"), 0n],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ],
            [
              sym("sublen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wsub"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("i"), 0n], [sym(">"), [sym("+"), sym("i"), sym("sublen")], sym("slen")]],
            [sym("ret"), [null]]
          ],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("sublen"), 6n]]]
          ],
          [
            sym("ret"),
            [
              sym("if"),
              [
                sym("!="),
                [
                  sym("call"),
                  "rt_w1d_eq_bytes_raw",
                  [sym("+"), [sym("+"), [sym("-"), sym("ws"), 2n], 16n], sym("i")],
                  sym("sublen"),
                  [sym("+"), [sym("-"), sym("wsub"), 2n], 16n],
                  sym("sublen")
                ],
                0n
              ],
              [sym("true")],
              [null]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_string_find",
      [[sym("hay"), sym("val")], [sym("needle"), sym("val")], [sym("start"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wh"), sym("i64"), [sym("val->i64"), sym("hay")]],
          [sym("wn"), sym("i64"), [sym("val->i64"), sym("needle")]],
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("start")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wh"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wn"), 7n], 2n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [
              sym("hlen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wh"), 2n]], 8n]
            ],
            [
              sym("nlen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wn"), 2n]], 8n]
            ],
            [sym("si"), sym("i64"), [sym("sar"), sym("ws"), 3n]]
          ],
          [sym("if"), [sym("<"), sym("si"), 0n], [sym("set!"), sym("si"), 0n]],
          [
            sym("if"),
            [sym("=="), sym("nlen"), 0n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("call-void"), "rt_w1d_sb_charge", 1n]
              ],
              [
                sym("ret"),
                [
                  sym("if"),
                  [sym(">"), sym("si"), sym("hlen")],
                  [sym("i64->val"), -8n],
                  [sym("fix-word"), [sym("shl"), sym("si"), 3n]]
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("lim"), sym("i64"), [sym("-"), sym("hlen"), sym("nlen")]]],
            [
              sym("if"),
              [sym(">"), sym("si"), sym("lim")],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                  [sym("call-void"), "rt_w1d_sb_charge", 1n]
                ],
                [sym("ret"), [sym("i64->val"), -8n]]
              ]
            ],
            [
              sym("let*"),
              [
                [
                  sym("c0"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("wn"), 2n], 16n]], 0n]
                  ]
                ],
                [sym("last_idx"), sym("i64"), [sym("-"), sym("nlen"), 1n]],
                [
                  sym("clast"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i8"),
                      [sym("i64->ptr"), [sym("+"), [sym("-"), sym("wn"), 2n], 16n]],
                      sym("last_idx")
                    ]
                  ]
                ],
                [sym("ones"), sym("i64"), 72340172838076673n],
                [sym("highs"), sym("i64"), -9187201950435737472n],
                [sym("pat"), sym("i64"), [sym("*"), sym("c0"), sym("ones")]],
                [sym("swar_lim"), sym("i64"), [sym("-"), sym("lim"), 7n]],
                [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                [sym("pos"), sym("i64"), sym("si")]
              ],
              [
                sym("if"),
                [sym("=="), sym("sb"), 2n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_w1d_sb_charge", 1n],
                  [
                    sym("while"),
                    [sym("<="), sym("pos"), sym("lim")],
                    [
                      sym("let"),
                      [
                        [
                          sym("hp1"),
                          sym("ptr"),
                          [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("hay")], 2n], 16n]]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("hp1"), sym("pos")]], sym("c0")],
                        [
                          sym("progn"),
                          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
                          [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("pos"), 63n], 0n],
                            [sym("call-void"), "rt_w1d_sb_charge", 1n]
                          ]
                        ],
                        [
                          sym("let"),
                          [[sym("k"), sym("i64"), 1n], [sym("ok"), sym("i64"), 1n]],
                          [
                            sym("while"),
                            [sym("<"), sym("k"), sym("nlen")],
                            [
                              sym("if"),
                              [sym("=="), [sym("and"), sym("k"), 63n], 0n],
                              [sym("call-void"), "rt_w1d_sb_charge", 1n]
                            ],
                            [
                              sym("let"),
                              [
                                [
                                  sym("hp2"),
                                  sym("ptr"),
                                  [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("hay")], 2n], 16n]]
                                ],
                                [
                                  sym("np2"),
                                  sym("ptr"),
                                  [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("needle")], 2n], 16n]]
                                ]
                              ],
                              [
                                sym("if"),
                                [
                                  sym("!="),
                                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("hp2"), [sym("+"), sym("pos"), sym("k")]]],
                                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("np2"), sym("k")]]
                                ],
                                [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                              ]
                            ],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                          ],
                          [
                            sym("if"),
                            [sym("!="), sym("ok"), 0n],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
                          ],
                          [sym("call-void"), "rt_w1d_sb_charge", 1n],
                          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
                        ]
                      ]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [sym("hp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("wh"), 2n], 16n]]],
                    [sym("np"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("wn"), 2n], 16n]]]
                  ],
                  [
                    sym("while"),
                    [sym("<="), sym("pos"), sym("lim")],
                    [
                      sym("while"),
                      [sym("<="), sym("pos"), sym("swar_lim")],
                      [
                        sym("let*"),
                        [
                          [sym("w"), sym("i64"), [sym("load"), sym("i64"), sym("hp"), sym("pos")]],
                          [sym("x"), sym("i64"), [sym("xor"), sym("w"), sym("pat")]],
                          [
                            sym("hz"),
                            sym("i64"),
                            [
                              sym("and"),
                              [sym("and"), [sym("-"), sym("x"), sym("ones")], [sym("xor"), sym("x"), -1n]],
                              sym("highs")
                            ]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("hz"), 0n],
                          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8n]],
                          [
                            sym("progn"),
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), [sym("shr"), [sym("ctz"), sym("hz")], 3n]]],
                            [sym("break")]
                          ]
                        ]
                      ]
                    ],
                    [sym("if"), [sym(">"), sym("pos"), sym("lim")], [sym("break")]],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("hp"), sym("pos")]], sym("c0")],
                        [
                          sym("=="),
                          [
                            sym("zext"),
                            sym("i64"),
                            [sym("load"), sym("i8"), sym("hp"), [sym("+"), sym("pos"), sym("last_idx")]]
                          ],
                          sym("clast")
                        ]
                      ],
                      [
                        sym("let"),
                        [[sym("k"), sym("i64"), 1n], [sym("ok"), sym("i64"), 1n]],
                        [
                          sym("while"),
                          [sym("<="), [sym("+"), sym("k"), 8n], sym("last_idx")],
                          [
                            sym("if"),
                            [
                              sym("!="),
                              [sym("load"), sym("i64"), sym("hp"), [sym("+"), sym("pos"), sym("k")]],
                              [sym("load"), sym("i64"), sym("np"), sym("k")]
                            ],
                            [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                          ],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("ok"), 0n],
                          [
                            sym("while"),
                            [sym("<"), sym("k"), sym("last_idx")],
                            [
                              sym("if"),
                              [
                                sym("!="),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("hp"), [sym("+"), sym("pos"), sym("k")]]],
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("np"), sym("k")]]
                              ],
                              [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                            ],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("ok"), 0n],
                          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
                  ]
                ]
              ],
              [sym("ret"), [sym("i64->val"), -8n]]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Typed Alien-S raw byte-scan leaf (`rt_w1d_find_byte_raw`, flattened slice + start + target -> i64, noguard).
 * Scans from `max(0, start)` 8 bytes at a time (SWAR zero-byte test of `word xor target*0x01..01`: borrows
 * only mark lanes above a match, so the lowest marked lane is the first match), then byte by byte; a target
 * outside 0..255 can never match a byte, so it returns -1 at once. All reads are checked and proven in bounds.
 */
export function xaAirRtW1dFindByteRawRoutine(): unknown {
  return xaAirRtSExpand(
    [
      sym("def"),
      sym("rt_w1d_find_byte_raw"),
      [[sym("bytes"), [sym("slice"), sym("u8")]], [sym("start"), sym("i64")], [sym("target"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [
        sym("let*"),
        [
          [sym("n"), sym("i64"), [sym("len"), sym("bytes")]],
          [sym("i"), sym("i64"), [sym("if"), [sym("<"), sym("start"), 0n], 0n, sym("start")]]
        ],
        [sym("if"), [sym("u>"), sym("target"), 255n], [sym("return"), -1n]],
        [
          sym("if"),
          [sym(">="), sym("n"), 8n],
          [
            sym("let*"),
            [
              [sym("last"), sym("i64"), [sym("-"), sym("n"), 8n]],
              [sym("ones"), sym("i64"), 72340172838076673n],
              [sym("highs"), sym("i64"), -9187201950435737472n],
              [sym("pat"), sym("i64"), [sym("*"), sym("target"), sym("ones")]]
            ],
            [
              sym("while"),
              [sym("<="), sym("i"), sym("last")],
              [
                sym("let*"),
                [
                  [sym("x"), sym("i64"), [sym("bit-xor"), [sym("load-u64"), sym("bytes"), sym("i")], sym("pat")]],
                  [
                    sym("hit"),
                    sym("i64"),
                    [
                      sym("bit-and"),
                      [sym("bit-and"), [sym("-"), sym("x"), sym("ones")], [sym("bit-xor"), sym("x"), -1n]],
                      sym("highs")
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("hit"), 0n],
                  [sym("return"), [sym("+"), sym("i"), [sym("shr"), [sym("ctz"), sym("hit")], 3n]]]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
            ]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("if"),
            [sym("="), [sym("at"), sym("bytes"), sym("i")], sym("target")],
            [sym("return"), sym("i")]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("return"), -1n]
      ]
    ]
  );
}

/**
 * Returns Wave 1 Data packed typed vector routines (i64, f64, f32, i32, u8),
 * FBIP in-place mutators, and chunked arithmetic/reduction/dot/axpy kernels.
 */
export function xaAirRtW1dPvecRoutines(): unknown {
  return cons(
    xaAirRtW1dFindByteRawRoutine(),
    [
      [
        sym("routine"),
        "rt_b_i64_vecp",
        [[sym("x"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
          [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 5n], [sym("ret"), [null]]],
          [
            sym("ret"),
            [
              sym("if"),
              [
                sym("=="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
                136n
              ],
              [sym("true")],
              [null]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_i64_vec_len",
        [[sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_i64v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("vp"), 0n], 248n], 136n],
              [sym("progn"), [sym("call-void"), "rt_err_not_i64v", sym("w")], [sym("ret"), [null]]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), sym("vp"), 8n], 3n]]]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_i64_vec_make",
        [[sym("n_v"), sym("val")], [sym("init"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("wn"), sym("i64"), [sym("val->i64"), sym("n_v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("wn"), 7n], 0n],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("n"), sym("i64"), [sym("sar"), sym("wn"), 3n]]],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("n"), 0n], [sym(">"), sym("n"), 33554432n]],
              [sym("progn"), [sym("call-void"), "rt_err_vsz", 33554432n], [sym("ret"), [null]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("n"), 1n]]
            ],
            [
              sym("let*"),
              [
                [sym("iv"), sym("i64"), [sym("call"), "rt_w1d_val_to_i64", sym("init")]],
                [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("*"), sym("n"), 8n]]],
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                [sym("i"), sym("i64"), 0n]
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 136n]],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [sym("storex"), sym("i64"), sym("pp"), sym("i"), 8n, 16n, sym("iv")],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_i64_vec_from_list",
        [[sym("lst"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("cur"), sym("val"), sym("lst")], [sym("n"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", 1n]
            ],
            [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]],
            [
              sym("if"),
              [sym(">"), sym("n"), 33554432n],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
            ],
            [
              sym("set!"),
              sym("cur"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("val->i64"), sym("cur")], 7n],
            [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("*"), sym("n"), 8n]]],
              [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
              [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
              [sym("c2"), sym("val"), sym("lst")],
              [sym("i"), sym("i64"), 0n]
            ],
            [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 136n]],
            [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("n")],
              [
                sym("let*"),
                [
                  [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]]],
                  [sym("el"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8n]],
                  [sym("tl"), sym("val"), [sym("load"), sym("val"), sym("cp"), 16n]],
                  [sym("ev"), sym("i64"), [sym("call"), "rt_w1d_val_to_i64", sym("el")]]
                ],
                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("p")], sym("i"), 8n, 16n, sym("ev")],
                [sym("set!"), sym("c2"), sym("tl")],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_i64_vec_ref",
        [[sym("v"), sym("val")], [sym("idx"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_i64v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("ov"), sym("i64"), [sym("-"), sym("w"), 5n]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0n], 248n], 136n],
              [sym("progn"), [sym("call-void"), "rt_err_not_i64v", sym("w")], [sym("ret"), [null]]]
            ],
            [
              sym("let*"),
              [
                [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8n]],
                [sym("i"), sym("i64"), [sym("call"), "rt_w1d_idx_bounds", sym("idx"), sym("n")]]
              ],
              [
                sym("tailcall"),
                "rt_w1d_i64_to_val",
                [
                  sym("loadx"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                  sym("i"),
                  8n,
                  16n
                ]
              ]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_i64_vec_set",
        [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_i64v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              136n
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_i64v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
              [sym("i"), sym("i64"), [sym("call"), "rt_w1d_idx_bounds", sym("idx"), sym("n")]],
              [sym("nv"), sym("i64"), [sym("call"), "rt_w1d_val_to_i64", sym("val_v")]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), [sym("shr"), sym("n"), 6n], 1n]]
            ],
            [
              sym("let*"),
              [
                [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("*"), sym("n"), 8n]]],
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("ov"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]]
              ],
              [sym("memcpy"), [sym("i64->ptr"), sym("p")], [sym("i64->ptr"), sym("ov")], sym("totb")],
              [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("p")], sym("i"), 8n, 16n, sym("nv")],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_fbip_i64_vec_set",
        [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("tailcall"), "rt_b_i64_vec_set", sym("v"), sym("idx"), sym("val_v")]
        ],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_i64v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              136n
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_i64v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_w1d_in_nursery", [sym("-"), sym("w"), 5n]], 0n],
            [sym("tailcall"), "rt_b_i64_vec_set", sym("v"), sym("idx"), sym("val_v")]
          ],
          [
            sym("let*"),
            [
              [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
              [sym("i"), sym("i64"), [sym("call"), "rt_w1d_idx_bounds", sym("idx"), sym("n")]],
              [sym("nv"), sym("i64"), [sym("call"), "rt_w1d_val_to_i64", sym("val_v")]]
            ],
            [
              sym("storex"),
              sym("i64"),
              [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
              sym("i"),
              8n,
              16n,
              sym("nv")
            ],
            [sym("ret"), sym("v")]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_i64_sum_lanes",
        [[sym("p"), sym("i64")], [sym("n"), sym("i64")], [sym("out"), sym("i64")]],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [
            [sym("c"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
            [sym("k"), sym("i64"), [sym("shr"), sym("n"), 2n]],
            [sym("sh"), sym("i64"), 0n],
            [sym("sl"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym(">"), sym("k"), 0n],
            [
              sym("let"),
              [
                [sym("x0"), sym("i64"), [sym("load"), sym("i64"), sym("c"), 0n]],
                [sym("x1"), sym("i64"), [sym("load"), sym("i64"), sym("c"), 8n]],
                [sym("x2"), sym("i64"), [sym("load"), sym("i64"), sym("c"), 16n]],
                [sym("x3"), sym("i64"), [sym("load"), sym("i64"), sym("c"), 24n]]
              ],
              [
                sym("set!"),
                sym("sh"),
                [
                  sym("+"),
                  sym("sh"),
                  [
                    sym("+"),
                    [sym("+"), [sym("sar"), sym("x0"), 32n], [sym("sar"), sym("x1"), 32n]],
                    [sym("+"), [sym("sar"), sym("x2"), 32n], [sym("sar"), sym("x3"), 32n]]
                  ]
                ]
              ],
              [
                sym("set!"),
                sym("sl"),
                [
                  sym("+"),
                  sym("sl"),
                  [
                    sym("+"),
                    [sym("+"), [sym("and"), sym("x0"), 4294967295n], [sym("and"), sym("x1"), 4294967295n]],
                    [sym("+"), [sym("and"), sym("x2"), 4294967295n], [sym("and"), sym("x3"), 4294967295n]]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("c"), [sym("ptr+"), sym("c"), 32n]],
            [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
          ],
          [sym("set!"), sym("k"), [sym("and"), sym("n"), 3n]],
          [
            sym("while"),
            [sym(">"), sym("k"), 0n],
            [
              sym("let"),
              [[sym("x"), sym("i64"), [sym("load"), sym("i64"), sym("c"), 0n]]],
              [sym("set!"), sym("sh"), [sym("+"), sym("sh"), [sym("sar"), sym("x"), 32n]]],
              [sym("set!"), sym("sl"), [sym("+"), sym("sl"), [sym("and"), sym("x"), 4294967295n]]]
            ],
            [sym("set!"), sym("c"), [sym("ptr+"), sym("c"), 8n]],
            [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out")], 0n, sym("sh")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out")], 8n, sym("sl")],
          [sym("ret")]
        ]
      ],
      [
        sym("routine"),
        "rt_b_i64_vec_sum",
        [[sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_i64v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("ov"), sym("i64"), [sym("-"), sym("w"), 5n]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0n], 248n], 136n],
              [sym("progn"), [sym("call-void"), "rt_err_not_i64v", sym("w")], [sym("ret"), [null]]]
            ],
            [
              sym("let"),
              [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8n]]],
              [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("n"), 1n]]
              ],
              [
                sym("let"),
                [[sym("hs"), sym("ptr"), [sym("alloca"), 16n]]],
                [
                  sym("call-void"),
                  "rt_w1d_i64_sum_lanes",
                  [sym("+"), [sym("val->i64"), sym("v")], 11n],
                  sym("n"),
                  [sym("ptr->i64"), sym("hs")]
                ],
                [
                  sym("let*"),
                  [
                    [sym("sh"), sym("i64"), [sym("load"), sym("i64"), sym("hs"), 0n]],
                    [sym("sl"), sym("i64"), [sym("load"), sym("i64"), sym("hs"), 8n]],
                    [sym("lo"), sym("i64"), [sym("+"), [sym("shl"), sym("sh"), 32n], sym("sl")]],
                    [
                      sym("hi"),
                      sym("i64"),
                      [sym("+"), [sym("sar"), sym("sh"), 32n], [sym("if"), [sym("u<"), sym("lo"), sym("sl")], 1n, 0n]]
                    ]
                  ],
                  [sym("tailcall"), "rt_w1d_i128_to_val", sym("lo"), sym("hi")]
                ]
              ]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f64_vecp",
        [[sym("x"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
          [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 5n], [sym("ret"), [null]]],
          [
            sym("ret"),
            [
              sym("if"),
              [
                sym("=="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
                56n
              ],
              [sym("true")],
              [null]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f64_vec_len",
        [[sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("vp"), 0n], 248n], 56n],
              [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("w")], [sym("ret"), [null]]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), sym("vp"), 8n], 3n]]]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f64_vec_from_list",
        [[sym("lst"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("cur"), sym("val"), sym("lst")], [sym("n"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", 1n]
            ],
            [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]],
            [
              sym("if"),
              [sym(">"), sym("n"), 33554432n],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
            ],
            [
              sym("set!"),
              sym("cur"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("val->i64"), sym("cur")], 7n],
            [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("*"), sym("n"), 8n]]],
              [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
              [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
              [sym("c2"), sym("val"), sym("lst")],
              [sym("i"), sym("i64"), 0n]
            ],
            [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 56n]],
            [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("n")],
              [
                sym("let*"),
                [
                  [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]]],
                  [sym("el"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8n]],
                  [sym("tl"), sym("val"), [sym("load"), sym("val"), sym("cp"), 16n]],
                  [sym("fv"), sym("f64"), [sym("call"), "rt_w1d_val_to_f64", sym("el")]]
                ],
                [sym("storex"), sym("f64"), [sym("i64->ptr"), sym("p")], sym("i"), 8n, 16n, sym("fv")],
                [sym("set!"), sym("c2"), sym("tl")],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f64_vec_ref",
        [[sym("v"), sym("val")], [sym("idx"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("ov"), sym("i64"), [sym("-"), sym("w"), 5n]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0n], 248n], 56n],
              [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("w")], [sym("ret"), [null]]]
            ],
            [
              sym("let*"),
              [
                [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8n]],
                [sym("i"), sym("i64"), [sym("call"), "rt_w1d_idx_bounds", sym("idx"), sym("n")]],
                [
                  sym("fv"),
                  sym("f64"),
                  [
                    sym("loadx"),
                    sym("f64"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                    sym("i"),
                    8n,
                    16n
                  ]
                ]
              ],
              [sym("tailcall"), "rt_f64_box", sym("fv")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f64_vec_set",
        [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              56n
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
              [sym("i"), sym("i64"), [sym("call"), "rt_w1d_idx_bounds", sym("idx"), sym("n")]],
              [sym("fv"), sym("f64"), [sym("call"), "rt_w1d_val_to_f64", sym("val_v")]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), [sym("shr"), sym("n"), 6n], 1n]]
            ],
            [
              sym("let*"),
              [
                [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("*"), sym("n"), 8n]]],
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("ov"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]]
              ],
              [sym("memcpy"), [sym("i64->ptr"), sym("p")], [sym("i64->ptr"), sym("ov")], sym("totb")],
              [sym("storex"), sym("f64"), [sym("i64->ptr"), sym("p")], sym("i"), 8n, 16n, sym("fv")],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_fbip_f64_vec_set",
        [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("tailcall"), "rt_b_f64_vec_set", sym("v"), sym("idx"), sym("val_v")]
        ],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              56n
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_w1d_in_nursery", [sym("-"), sym("w"), 5n]], 0n],
            [sym("tailcall"), "rt_b_f64_vec_set", sym("v"), sym("idx"), sym("val_v")]
          ],
          [
            sym("let*"),
            [
              [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
              [sym("i"), sym("i64"), [sym("call"), "rt_w1d_idx_bounds", sym("idx"), sym("n")]],
              [sym("fv"), sym("f64"), [sym("call"), "rt_w1d_val_to_f64", sym("val_v")]]
            ],
            [
              sym("storex"),
              sym("f64"),
              [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
              sym("i"),
              8n,
              16n,
              sym("fv")
            ],
            [sym("ret"), sym("v")]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_f64_sum_chunk",
        [
          [sym("v"), sym("val")],
          [sym("start"), sym("i64")],
          [sym("m"), sym("i64")],
          [sym("has_avx"), sym("i64")]
        ],
        sym("->"),
        [sym("f64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("let"),
              [
                [
                  sym("cur"),
                  sym("ptr"),
                  [
                    sym("i64->ptr"),
                    [
                      sym("+"),
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5n], 16n],
                      [sym("shl"), sym("start"), 3n]
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("has_avx"), 0n], [sym("<"), sym("m"), 4n]],
                [sym("tailcall"), "rt_w1x_f64_sum_sse", sym("cur"), sym("m")]
              ],
              [sym("tailcall"), "rt_w1x_f64_sum_avx", sym("cur"), sym("m")]
            ]
          ],
          [
            sym("aarch64"),
            [
              sym("let"),
              [
                [
                  sym("cur"),
                  sym("ptr"),
                  [
                    sym("i64->ptr"),
                    [
                      sym("+"),
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5n], 16n],
                      [sym("shl"), sym("start"), 3n]
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("has_avx"), 0n], [sym("<"), sym("m"), 4n]],
                [sym("tailcall"), "rt_w1x_f64_sum_sse", sym("cur"), sym("m")]
              ],
              [sym("tailcall"), "rt_w1x_f64_sum_avx", sym("cur"), sym("m")]
            ]
          ],
          [
            sym("portable"),
            [
              sym("let"),
              [
                [
                  sym("cur"),
                  sym("ptr"),
                  [
                    sym("i64->ptr"),
                    [
                      sym("+"),
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5n], 16n],
                      [sym("shl"), sym("start"), 3n]
                    ]
                  ]
                ],
                [sym("k"), sym("i64"), 0n],
                [sym("res"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("has_avx"), 0n], [sym(">="), sym("m"), 4n]],
                [
                  sym("let"),
                  [
                    [sym("y00"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y01"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y02"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y03"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y10"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y11"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y12"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y13"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y20"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y21"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y22"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y23"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y30"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y31"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y32"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y33"), sym("f64"), [sym("f"), 0.0]],
                    [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16n]]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("k"), sym("lim16")],
                    [sym("set!"), sym("y00"), [sym("fadd"), sym("y00"), [sym("load"), sym("f64"), sym("cur"), 0n]]],
                    [sym("set!"), sym("y01"), [sym("fadd"), sym("y01"), [sym("load"), sym("f64"), sym("cur"), 8n]]],
                    [sym("set!"), sym("y02"), [sym("fadd"), sym("y02"), [sym("load"), sym("f64"), sym("cur"), 16n]]],
                    [sym("set!"), sym("y03"), [sym("fadd"), sym("y03"), [sym("load"), sym("f64"), sym("cur"), 24n]]],
                    [sym("set!"), sym("y10"), [sym("fadd"), sym("y10"), [sym("load"), sym("f64"), sym("cur"), 32n]]],
                    [sym("set!"), sym("y11"), [sym("fadd"), sym("y11"), [sym("load"), sym("f64"), sym("cur"), 40n]]],
                    [sym("set!"), sym("y12"), [sym("fadd"), sym("y12"), [sym("load"), sym("f64"), sym("cur"), 48n]]],
                    [sym("set!"), sym("y13"), [sym("fadd"), sym("y13"), [sym("load"), sym("f64"), sym("cur"), 56n]]],
                    [sym("set!"), sym("y20"), [sym("fadd"), sym("y20"), [sym("load"), sym("f64"), sym("cur"), 64n]]],
                    [sym("set!"), sym("y21"), [sym("fadd"), sym("y21"), [sym("load"), sym("f64"), sym("cur"), 72n]]],
                    [sym("set!"), sym("y22"), [sym("fadd"), sym("y22"), [sym("load"), sym("f64"), sym("cur"), 80n]]],
                    [sym("set!"), sym("y23"), [sym("fadd"), sym("y23"), [sym("load"), sym("f64"), sym("cur"), 88n]]],
                    [sym("set!"), sym("y30"), [sym("fadd"), sym("y30"), [sym("load"), sym("f64"), sym("cur"), 96n]]],
                    [sym("set!"), sym("y31"), [sym("fadd"), sym("y31"), [sym("load"), sym("f64"), sym("cur"), 104n]]],
                    [sym("set!"), sym("y32"), [sym("fadd"), sym("y32"), [sym("load"), sym("f64"), sym("cur"), 112n]]],
                    [sym("set!"), sym("y33"), [sym("fadd"), sym("y33"), [sym("load"), sym("f64"), sym("cur"), 120n]]],
                    [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 128n]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 16n]]
                  ],
                  [sym("set!"), sym("y00"), [sym("fadd"), sym("y00"), sym("y10")]],
                  [sym("set!"), sym("y01"), [sym("fadd"), sym("y01"), sym("y11")]],
                  [sym("set!"), sym("y02"), [sym("fadd"), sym("y02"), sym("y12")]],
                  [sym("set!"), sym("y03"), [sym("fadd"), sym("y03"), sym("y13")]],
                  [sym("set!"), sym("y20"), [sym("fadd"), sym("y20"), sym("y30")]],
                  [sym("set!"), sym("y21"), [sym("fadd"), sym("y21"), sym("y31")]],
                  [sym("set!"), sym("y22"), [sym("fadd"), sym("y22"), sym("y32")]],
                  [sym("set!"), sym("y23"), [sym("fadd"), sym("y23"), sym("y33")]],
                  [sym("set!"), sym("y00"), [sym("fadd"), sym("y00"), sym("y20")]],
                  [sym("set!"), sym("y01"), [sym("fadd"), sym("y01"), sym("y21")]],
                  [sym("set!"), sym("y02"), [sym("fadd"), sym("y02"), sym("y22")]],
                  [sym("set!"), sym("y03"), [sym("fadd"), sym("y03"), sym("y23")]],
                  [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("k"), 4n], sym("m")],
                    [sym("set!"), sym("y00"), [sym("fadd"), sym("y00"), [sym("load"), sym("f64"), sym("cur"), 0n]]],
                    [sym("set!"), sym("y01"), [sym("fadd"), sym("y01"), [sym("load"), sym("f64"), sym("cur"), 8n]]],
                    [sym("set!"), sym("y02"), [sym("fadd"), sym("y02"), [sym("load"), sym("f64"), sym("cur"), 16n]]],
                    [sym("set!"), sym("y03"), [sym("fadd"), sym("y03"), [sym("load"), sym("f64"), sym("cur"), 24n]]],
                    [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 32n]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
                  ],
                  [
                    sym("let"),
                    [
                      [sym("x0"), sym("f64"), [sym("fadd"), sym("y00"), sym("y02")]],
                      [sym("x1"), sym("f64"), [sym("fadd"), sym("y01"), sym("y03")]]
                    ],
                    [
                      sym("while"),
                      [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
                      [sym("set!"), sym("x0"), [sym("fadd"), sym("x0"), [sym("load"), sym("f64"), sym("cur"), 0n]]],
                      [sym("set!"), sym("x1"), [sym("fadd"), sym("x1"), [sym("load"), sym("f64"), sym("cur"), 8n]]],
                      [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 16n]],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
                    ],
                    [sym("set!"), sym("res"), [sym("fadd"), sym("x0"), sym("x1")]],
                    [
                      sym("if"),
                      [sym("<"), sym("k"), sym("m")],
                      [sym("set!"), sym("res"), [sym("fadd"), sym("res"), [sym("load"), sym("f64"), sym("cur"), 0n]]]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [sym("x00"), sym("f64"), [sym("f"), 0.0]],
                    [sym("x01"), sym("f64"), [sym("f"), 0.0]],
                    [sym("x10"), sym("f64"), [sym("f"), 0.0]],
                    [sym("x11"), sym("f64"), [sym("f"), 0.0]],
                    [sym("x20"), sym("f64"), [sym("f"), 0.0]],
                    [sym("x21"), sym("f64"), [sym("f"), 0.0]],
                    [sym("x30"), sym("f64"), [sym("f"), 0.0]],
                    [sym("x31"), sym("f64"), [sym("f"), 0.0]],
                    [sym("lim8"), sym("i64"), [sym("and"), sym("m"), -8n]]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("k"), sym("lim8")],
                    [sym("set!"), sym("x00"), [sym("fadd"), sym("x00"), [sym("load"), sym("f64"), sym("cur"), 0n]]],
                    [sym("set!"), sym("x01"), [sym("fadd"), sym("x01"), [sym("load"), sym("f64"), sym("cur"), 8n]]],
                    [sym("set!"), sym("x10"), [sym("fadd"), sym("x10"), [sym("load"), sym("f64"), sym("cur"), 16n]]],
                    [sym("set!"), sym("x11"), [sym("fadd"), sym("x11"), [sym("load"), sym("f64"), sym("cur"), 24n]]],
                    [sym("set!"), sym("x20"), [sym("fadd"), sym("x20"), [sym("load"), sym("f64"), sym("cur"), 32n]]],
                    [sym("set!"), sym("x21"), [sym("fadd"), sym("x21"), [sym("load"), sym("f64"), sym("cur"), 40n]]],
                    [sym("set!"), sym("x30"), [sym("fadd"), sym("x30"), [sym("load"), sym("f64"), sym("cur"), 48n]]],
                    [sym("set!"), sym("x31"), [sym("fadd"), sym("x31"), [sym("load"), sym("f64"), sym("cur"), 56n]]],
                    [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 64n]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                  ],
                  [sym("set!"), sym("x00"), [sym("fadd"), sym("x00"), sym("x10")]],
                  [sym("set!"), sym("x01"), [sym("fadd"), sym("x01"), sym("x11")]],
                  [sym("set!"), sym("x20"), [sym("fadd"), sym("x20"), sym("x30")]],
                  [sym("set!"), sym("x21"), [sym("fadd"), sym("x21"), sym("x31")]],
                  [sym("set!"), sym("x00"), [sym("fadd"), sym("x00"), sym("x20")]],
                  [sym("set!"), sym("x01"), [sym("fadd"), sym("x01"), sym("x21")]],
                  [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
                    [sym("set!"), sym("x00"), [sym("fadd"), sym("x00"), [sym("load"), sym("f64"), sym("cur"), 0n]]],
                    [sym("set!"), sym("x01"), [sym("fadd"), sym("x01"), [sym("load"), sym("f64"), sym("cur"), 8n]]],
                    [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 16n]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
                  ],
                  [sym("set!"), sym("res"), [sym("fadd"), sym("x00"), sym("x01")]],
                  [
                    sym("if"),
                    [sym("<"), sym("k"), sym("m")],
                    [sym("set!"), sym("res"), [sym("fadd"), sym("res"), [sym("load"), sym("f64"), sym("cur"), 0n]]]
                  ]
                ]
              ],
              [sym("ret"), sym("res")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_f64_dot_chunk",
        [
          [sym("a"), sym("val")],
          [sym("b"), sym("val")],
          [sym("start"), sym("i64")],
          [sym("m"), sym("i64")],
          [sym("has_avx"), sym("i64")]
        ],
        sym("->"),
        [sym("f64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("let"),
              [
                [
                  sym("ca"),
                  sym("ptr"),
                  [
                    sym("i64->ptr"),
                    [
                      sym("+"),
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("a")], 5n], 16n],
                      [sym("shl"), sym("start"), 3n]
                    ]
                  ]
                ],
                [
                  sym("cb"),
                  sym("ptr"),
                  [
                    sym("i64->ptr"),
                    [
                      sym("+"),
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("b")], 5n], 16n],
                      [sym("shl"), sym("start"), 3n]
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("has_avx"), 0n], [sym("<"), sym("m"), 4n]],
                [sym("tailcall"), "rt_w1x_f64_dot_sse", sym("ca"), sym("cb"), sym("m")]
              ],
              [sym("tailcall"), "rt_w1x_f64_dot_avx", sym("ca"), sym("cb"), sym("m")]
            ]
          ],
          [
            sym("aarch64"),
            [
              sym("let"),
              [
                [
                  sym("ca"),
                  sym("ptr"),
                  [
                    sym("i64->ptr"),
                    [
                      sym("+"),
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("a")], 5n], 16n],
                      [sym("shl"), sym("start"), 3n]
                    ]
                  ]
                ],
                [
                  sym("cb"),
                  sym("ptr"),
                  [
                    sym("i64->ptr"),
                    [
                      sym("+"),
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("b")], 5n], 16n],
                      [sym("shl"), sym("start"), 3n]
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("has_avx"), 0n], [sym("<"), sym("m"), 4n]],
                [sym("tailcall"), "rt_w1x_f64_dot_sse", sym("ca"), sym("cb"), sym("m")]
              ],
              [sym("tailcall"), "rt_w1x_f64_dot_avx", sym("ca"), sym("cb"), sym("m")]
            ]
          ],
          [
            sym("portable"),
            [
              sym("let"),
              [
                [
                  sym("ca"),
                  sym("ptr"),
                  [
                    sym("i64->ptr"),
                    [
                      sym("+"),
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("a")], 5n], 16n],
                      [sym("shl"), sym("start"), 3n]
                    ]
                  ]
                ],
                [
                  sym("cb"),
                  sym("ptr"),
                  [
                    sym("i64->ptr"),
                    [
                      sym("+"),
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("b")], 5n], 16n],
                      [sym("shl"), sym("start"), 3n]
                    ]
                  ]
                ],
                [sym("k"), sym("i64"), 0n],
                [sym("res"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("has_avx"), 0n], [sym(">="), sym("m"), 4n]],
                [
                  sym("let"),
                  [
                    [sym("y00"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y01"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y02"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y03"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y10"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y11"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y12"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y13"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y20"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y21"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y22"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y23"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y30"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y31"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y32"), sym("f64"), [sym("f"), 0.0]],
                    [sym("y33"), sym("f64"), [sym("f"), 0.0]],
                    [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16n]]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("k"), sym("lim16")],
                    [
                      sym("set!"),
                      sym("y00"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 0n],
                        [sym("load"), sym("f64"), sym("cb"), 0n],
                        sym("y00")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y01"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 8n],
                        [sym("load"), sym("f64"), sym("cb"), 8n],
                        sym("y01")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y02"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 16n],
                        [sym("load"), sym("f64"), sym("cb"), 16n],
                        sym("y02")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y03"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 24n],
                        [sym("load"), sym("f64"), sym("cb"), 24n],
                        sym("y03")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y10"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 32n],
                        [sym("load"), sym("f64"), sym("cb"), 32n],
                        sym("y10")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y11"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 40n],
                        [sym("load"), sym("f64"), sym("cb"), 40n],
                        sym("y11")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y12"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 48n],
                        [sym("load"), sym("f64"), sym("cb"), 48n],
                        sym("y12")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y13"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 56n],
                        [sym("load"), sym("f64"), sym("cb"), 56n],
                        sym("y13")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y20"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 64n],
                        [sym("load"), sym("f64"), sym("cb"), 64n],
                        sym("y20")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y21"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 72n],
                        [sym("load"), sym("f64"), sym("cb"), 72n],
                        sym("y21")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y22"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 80n],
                        [sym("load"), sym("f64"), sym("cb"), 80n],
                        sym("y22")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y23"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 88n],
                        [sym("load"), sym("f64"), sym("cb"), 88n],
                        sym("y23")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y30"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 96n],
                        [sym("load"), sym("f64"), sym("cb"), 96n],
                        sym("y30")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y31"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 104n],
                        [sym("load"), sym("f64"), sym("cb"), 104n],
                        sym("y31")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y32"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 112n],
                        [sym("load"), sym("f64"), sym("cb"), 112n],
                        sym("y32")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y33"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 120n],
                        [sym("load"), sym("f64"), sym("cb"), 120n],
                        sym("y33")
                      ]
                    ],
                    [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 128n]],
                    [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 128n]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 16n]]
                  ],
                  [sym("set!"), sym("y00"), [sym("fadd"), sym("y00"), sym("y10")]],
                  [sym("set!"), sym("y01"), [sym("fadd"), sym("y01"), sym("y11")]],
                  [sym("set!"), sym("y02"), [sym("fadd"), sym("y02"), sym("y12")]],
                  [sym("set!"), sym("y03"), [sym("fadd"), sym("y03"), sym("y13")]],
                  [sym("set!"), sym("y20"), [sym("fadd"), sym("y20"), sym("y30")]],
                  [sym("set!"), sym("y21"), [sym("fadd"), sym("y21"), sym("y31")]],
                  [sym("set!"), sym("y22"), [sym("fadd"), sym("y22"), sym("y32")]],
                  [sym("set!"), sym("y23"), [sym("fadd"), sym("y23"), sym("y33")]],
                  [sym("set!"), sym("y00"), [sym("fadd"), sym("y00"), sym("y20")]],
                  [sym("set!"), sym("y01"), [sym("fadd"), sym("y01"), sym("y21")]],
                  [sym("set!"), sym("y02"), [sym("fadd"), sym("y02"), sym("y22")]],
                  [sym("set!"), sym("y03"), [sym("fadd"), sym("y03"), sym("y23")]],
                  [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("k"), 4n], sym("m")],
                    [
                      sym("set!"),
                      sym("y00"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 0n],
                        [sym("load"), sym("f64"), sym("cb"), 0n],
                        sym("y00")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y01"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 8n],
                        [sym("load"), sym("f64"), sym("cb"), 8n],
                        sym("y01")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y02"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 16n],
                        [sym("load"), sym("f64"), sym("cb"), 16n],
                        sym("y02")
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("y03"),
                      [
                        sym("fma"),
                        [sym("load"), sym("f64"), sym("ca"), 24n],
                        [sym("load"), sym("f64"), sym("cb"), 24n],
                        sym("y03")
                      ]
                    ],
                    [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 32n]],
                    [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 32n]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
                  ],
                  [
                    sym("let"),
                    [
                      [sym("x0"), sym("f64"), [sym("fadd"), sym("y00"), sym("y02")]],
                      [sym("x1"), sym("f64"), [sym("fadd"), sym("y01"), sym("y03")]]
                    ],
                    [
                      sym("while"),
                      [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
                      [
                        sym("set!"),
                        sym("x0"),
                        [
                          sym("fadd"),
                          sym("x0"),
                          [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0n], [sym("load"), sym("f64"), sym("cb"), 0n]]
                        ]
                      ],
                      [
                        sym("set!"),
                        sym("x1"),
                        [
                          sym("fadd"),
                          sym("x1"),
                          [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 8n], [sym("load"), sym("f64"), sym("cb"), 8n]]
                        ]
                      ],
                      [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16n]],
                      [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16n]],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
                    ],
                    [sym("set!"), sym("res"), [sym("fadd"), sym("x0"), sym("x1")]],
                    [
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
                  ]
                ],
                [
                  sym("let"),
                  [
                    [sym("x00"), sym("f64"), [sym("f"), 0.0]],
                    [sym("x01"), sym("f64"), [sym("f"), 0.0]],
                    [sym("x10"), sym("f64"), [sym("f"), 0.0]],
                    [sym("x11"), sym("f64"), [sym("f"), 0.0]],
                    [sym("x20"), sym("f64"), [sym("f"), 0.0]],
                    [sym("x21"), sym("f64"), [sym("f"), 0.0]],
                    [sym("x30"), sym("f64"), [sym("f"), 0.0]],
                    [sym("x31"), sym("f64"), [sym("f"), 0.0]],
                    [sym("lim8"), sym("i64"), [sym("and"), sym("m"), -8n]]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("k"), sym("lim8")],
                    [
                      sym("set!"),
                      sym("x00"),
                      [
                        sym("fadd"),
                        sym("x00"),
                        [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0n], [sym("load"), sym("f64"), sym("cb"), 0n]]
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("x01"),
                      [
                        sym("fadd"),
                        sym("x01"),
                        [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 8n], [sym("load"), sym("f64"), sym("cb"), 8n]]
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("x10"),
                      [
                        sym("fadd"),
                        sym("x10"),
                        [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 16n], [sym("load"), sym("f64"), sym("cb"), 16n]]
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("x11"),
                      [
                        sym("fadd"),
                        sym("x11"),
                        [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 24n], [sym("load"), sym("f64"), sym("cb"), 24n]]
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("x20"),
                      [
                        sym("fadd"),
                        sym("x20"),
                        [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 32n], [sym("load"), sym("f64"), sym("cb"), 32n]]
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("x21"),
                      [
                        sym("fadd"),
                        sym("x21"),
                        [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 40n], [sym("load"), sym("f64"), sym("cb"), 40n]]
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("x30"),
                      [
                        sym("fadd"),
                        sym("x30"),
                        [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 48n], [sym("load"), sym("f64"), sym("cb"), 48n]]
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("x31"),
                      [
                        sym("fadd"),
                        sym("x31"),
                        [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 56n], [sym("load"), sym("f64"), sym("cb"), 56n]]
                      ]
                    ],
                    [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 64n]],
                    [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 64n]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                  ],
                  [sym("set!"), sym("x00"), [sym("fadd"), sym("x00"), sym("x10")]],
                  [sym("set!"), sym("x01"), [sym("fadd"), sym("x01"), sym("x11")]],
                  [sym("set!"), sym("x20"), [sym("fadd"), sym("x20"), sym("x30")]],
                  [sym("set!"), sym("x21"), [sym("fadd"), sym("x21"), sym("x31")]],
                  [sym("set!"), sym("x00"), [sym("fadd"), sym("x00"), sym("x20")]],
                  [sym("set!"), sym("x01"), [sym("fadd"), sym("x01"), sym("x21")]],
                  [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
                    [
                      sym("set!"),
                      sym("x00"),
                      [
                        sym("fadd"),
                        sym("x00"),
                        [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0n], [sym("load"), sym("f64"), sym("cb"), 0n]]
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("x01"),
                      [
                        sym("fadd"),
                        sym("x01"),
                        [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 8n], [sym("load"), sym("f64"), sym("cb"), 8n]]
                      ]
                    ],
                    [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16n]],
                    [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16n]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
                  ],
                  [sym("set!"), sym("res"), [sym("fadd"), sym("x00"), sym("x01")]],
                  [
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
                ]
              ],
              [sym("ret"), sym("res")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f64_vec_sum",
        [[sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("ov"), sym("i64"), [sym("-"), sym("w"), 5n]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0n], 248n], 56n],
              [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("w")], [sym("ret"), [null]]]
            ],
            [
              sym("let"),
              [
                [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8n]],
                [sym("acc"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("n"), 1n]]
              ],
              [
                sym("let"),
                [
                  [
                    sym("has_avx"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym(">="), sym("n"), 16384n],
                  [
                    sym("let*"),
                    [
                      [sym("ch"), sym("i64"), [sym("and"), [sym("shr"), sym("n"), 2n], -8n]],
                      [
                        sym("c0"),
                        sym("f64"),
                        [sym("call"), "rt_w1d_f64_sum_chunk", sym("v"), 0n, sym("ch"), sym("has_avx")]
                      ],
                      [
                        sym("c1"),
                        sym("f64"),
                        [sym("call"), "rt_w1d_f64_sum_chunk", sym("v"), sym("ch"), sym("ch"), sym("has_avx")]
                      ],
                      [
                        sym("c2"),
                        sym("f64"),
                        [
                          sym("call"),
                          "rt_w1d_f64_sum_chunk",
                          sym("v"),
                          [sym("*"), sym("ch"), 2n],
                          sym("ch"),
                          sym("has_avx")
                        ]
                      ],
                      [sym("s3"), sym("i64"), [sym("*"), sym("ch"), 3n]],
                      [
                        sym("c3"),
                        sym("f64"),
                        [
                          sym("call"),
                          "rt_w1d_f64_sum_chunk",
                          sym("v"),
                          sym("s3"),
                          [sym("-"), sym("n"), sym("s3")],
                          sym("has_avx")
                        ]
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("acc"),
                      [sym("fadd"), [sym("fadd"), sym("c0"), sym("c1")], [sym("fadd"), sym("c2"), sym("c3")]]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("acc"),
                    [sym("call"), "rt_w1d_f64_sum_chunk", sym("v"), 0n, sym("n"), sym("has_avx")]
                  ]
                ]
              ],
              [sym("tailcall"), "rt_f64_box", sym("acc")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_f64_add_lanes",
        [[sym("dp"), sym("i64")], [sym("pa"), sym("i64")], [sym("pb"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("if"),
              [
                sym("=="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                0n
              ],
              [sym("tailcall"), "rt_w1x_f64_add_sse", sym("dp"), sym("pa"), sym("pb"), sym("n")]
            ],
            [sym("tailcall"), "rt_w1x_f64_add_avx", sym("dp"), sym("pa"), sym("pb"), sym("n")]
          ],
          [sym("aarch64"), [sym("tailcall"), "rt_w1x_f64_add_sse", sym("dp"), sym("pa"), sym("pb"), sym("n")]],
          [
            sym("portable"),
            [
              sym("let"),
              [
                [sym("d"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
                [sym("x"), sym("ptr"), [sym("i64->ptr"), sym("pa")]],
                [sym("y"), sym("ptr"), [sym("i64->ptr"), sym("pb")]],
                [sym("k"), sym("i64"), [sym("shr"), sym("n"), 2n]]
              ],
              [
                sym("while"),
                [sym(">"), sym("k"), 0n],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  0n,
                  [sym("fadd"), [sym("load"), sym("f64"), sym("x"), 0n], [sym("load"), sym("f64"), sym("y"), 0n]]
                ],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  8n,
                  [sym("fadd"), [sym("load"), sym("f64"), sym("x"), 8n], [sym("load"), sym("f64"), sym("y"), 8n]]
                ],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  16n,
                  [sym("fadd"), [sym("load"), sym("f64"), sym("x"), 16n], [sym("load"), sym("f64"), sym("y"), 16n]]
                ],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  24n,
                  [sym("fadd"), [sym("load"), sym("f64"), sym("x"), 24n], [sym("load"), sym("f64"), sym("y"), 24n]]
                ],
                [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), 32n]],
                [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), 32n]],
                [sym("set!"), sym("y"), [sym("ptr+"), sym("y"), 32n]],
                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
              ],
              [sym("set!"), sym("k"), [sym("and"), sym("n"), 3n]],
              [
                sym("while"),
                [sym(">"), sym("k"), 0n],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  0n,
                  [sym("fadd"), [sym("load"), sym("f64"), sym("x"), 0n], [sym("load"), sym("f64"), sym("y"), 0n]]
                ],
                [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), 8n]],
                [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), 8n]],
                [sym("set!"), sym("y"), [sym("ptr+"), sym("y"), 8n]],
                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
              ],
              [sym("ret")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f64_vec_add",
        [[sym("a"), sym("val")], [sym("b"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [
            [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
            [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wa"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 0n], 248n],
                56n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("wa")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wb"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 0n], 248n],
                56n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("wb")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [
              [sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 8n]],
              [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 8n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("na"), sym("nb")],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("na"), 1n]]
            ],
            [
              sym("let*"),
              [
                [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("*"), sym("na"), 8n]]],
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 56n]],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("na")],
              [
                sym("call-void"),
                "rt_w1d_f64_add_lanes",
                [sym("+"), sym("p"), 16n],
                [sym("+"), [sym("val->i64"), sym("a")], 11n],
                [sym("+"), [sym("val->i64"), sym("b")], 11n],
                sym("na")
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_f64_mul_lanes",
        [[sym("dp"), sym("i64")], [sym("pa"), sym("i64")], [sym("pb"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("if"),
              [
                sym("=="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                0n
              ],
              [sym("tailcall"), "rt_w1x_f64_mul_sse", sym("dp"), sym("pa"), sym("pb"), sym("n")]
            ],
            [sym("tailcall"), "rt_w1x_f64_mul_avx", sym("dp"), sym("pa"), sym("pb"), sym("n")]
          ],
          [sym("aarch64"), [sym("tailcall"), "rt_w1x_f64_mul_sse", sym("dp"), sym("pa"), sym("pb"), sym("n")]],
          [
            sym("portable"),
            [
              sym("let"),
              [
                [sym("d"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
                [sym("x"), sym("ptr"), [sym("i64->ptr"), sym("pa")]],
                [sym("y"), sym("ptr"), [sym("i64->ptr"), sym("pb")]],
                [sym("k"), sym("i64"), [sym("shr"), sym("n"), 2n]]
              ],
              [
                sym("while"),
                [sym(">"), sym("k"), 0n],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  0n,
                  [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 0n], [sym("load"), sym("f64"), sym("y"), 0n]]
                ],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  8n,
                  [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 8n], [sym("load"), sym("f64"), sym("y"), 8n]]
                ],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  16n,
                  [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 16n], [sym("load"), sym("f64"), sym("y"), 16n]]
                ],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  24n,
                  [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 24n], [sym("load"), sym("f64"), sym("y"), 24n]]
                ],
                [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), 32n]],
                [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), 32n]],
                [sym("set!"), sym("y"), [sym("ptr+"), sym("y"), 32n]],
                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
              ],
              [sym("set!"), sym("k"), [sym("and"), sym("n"), 3n]],
              [
                sym("while"),
                [sym(">"), sym("k"), 0n],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  0n,
                  [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 0n], [sym("load"), sym("f64"), sym("y"), 0n]]
                ],
                [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), 8n]],
                [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), 8n]],
                [sym("set!"), sym("y"), [sym("ptr+"), sym("y"), 8n]],
                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
              ],
              [sym("ret")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f64_vec_mul",
        [[sym("a"), sym("val")], [sym("b"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [
            [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
            [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wa"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 0n], 248n],
                56n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("wa")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wb"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 0n], 248n],
                56n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("wb")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [
              [sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 8n]],
              [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 8n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("na"), sym("nb")],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("na"), 1n]]
            ],
            [
              sym("let*"),
              [
                [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("*"), sym("na"), 8n]]],
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 56n]],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("na")],
              [
                sym("call-void"),
                "rt_w1d_f64_mul_lanes",
                [sym("+"), sym("p"), 16n],
                [sym("+"), [sym("val->i64"), sym("a")], 11n],
                [sym("+"), [sym("val->i64"), sym("b")], 11n],
                sym("na")
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_f64_scale_lanes",
        [[sym("dp"), sym("i64")], [sym("pv"), sym("i64")], [sym("n"), sym("i64")], [sym("sc"), sym("f64")]],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("if"),
              [
                sym("=="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                0n
              ],
              [sym("tailcall"), "rt_w1x_f64_scale_sse", sym("dp"), sym("pv"), sym("n"), sym("sc")]
            ],
            [sym("tailcall"), "rt_w1x_f64_scale_avx", sym("dp"), sym("pv"), sym("n"), sym("sc")]
          ],
          [
            sym("aarch64"),
            [sym("tailcall"), "rt_w1x_f64_scale_sse", sym("dp"), sym("pv"), sym("n"), sym("sc")]
          ],
          [
            sym("portable"),
            [
              sym("let"),
              [
                [sym("d"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
                [sym("x"), sym("ptr"), [sym("i64->ptr"), sym("pv")]],
                [sym("k"), sym("i64"), [sym("shr"), sym("n"), 2n]]
              ],
              [
                sym("while"),
                [sym(">"), sym("k"), 0n],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  0n,
                  [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 0n], sym("sc")]
                ],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  8n,
                  [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 8n], sym("sc")]
                ],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  16n,
                  [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 16n], sym("sc")]
                ],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  24n,
                  [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 24n], sym("sc")]
                ],
                [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), 32n]],
                [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), 32n]],
                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
              ],
              [sym("set!"), sym("k"), [sym("and"), sym("n"), 3n]],
              [
                sym("while"),
                [sym(">"), sym("k"), 0n],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  0n,
                  [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 0n], sym("sc")]
                ],
                [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), 8n]],
                [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), 8n]],
                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
              ],
              [sym("ret")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f64_vec_scale",
        [[sym("v"), sym("val")], [sym("s"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wv"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5n]], 0n], 248n],
                56n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("wv")], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("sc"), sym("f64"), [sym("call"), "rt_w1d_scalar_f64", sym("s")]],
              [
                sym("n"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]], 8n]
              ],
              [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("*"), sym("n"), 8n]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("n"), 1n]]
            ],
            [
              sym("let*"),
              [
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 56n]],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
              [
                sym("call-void"),
                "rt_w1d_f64_scale_lanes",
                [sym("+"), sym("p"), 16n],
                [sym("+"), [sym("val->i64"), sym("v")], 11n],
                sym("n"),
                sym("sc")
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f64_vec_dot",
        [[sym("a"), sym("val")], [sym("b"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [
            [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
            [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wa"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 0n], 248n],
                56n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("wa")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wb"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 0n], 248n],
                56n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("wb")], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 8n]],
              [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 8n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("na"), sym("nb")],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("na"), 1n]]
            ],
            [
              sym("let"),
              [
                [
                  sym("has_avx"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n]
                ],
                [sym("acc"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("if"),
                [sym(">="), sym("na"), 16384n],
                [
                  sym("let*"),
                  [
                    [sym("ch"), sym("i64"), [sym("and"), [sym("shr"), sym("na"), 2n], -8n]],
                    [
                      sym("c0"),
                      sym("f64"),
                      [sym("call"), "rt_w1d_f64_dot_chunk", sym("a"), sym("b"), 0n, sym("ch"), sym("has_avx")]
                    ],
                    [
                      sym("c1"),
                      sym("f64"),
                      [sym("call"), "rt_w1d_f64_dot_chunk", sym("a"), sym("b"), sym("ch"), sym("ch"), sym("has_avx")]
                    ],
                    [
                      sym("c2"),
                      sym("f64"),
                      [
                        sym("call"),
                        "rt_w1d_f64_dot_chunk",
                        sym("a"),
                        sym("b"),
                        [sym("*"), sym("ch"), 2n],
                        sym("ch"),
                        sym("has_avx")
                      ]
                    ],
                    [sym("s3"), sym("i64"), [sym("*"), sym("ch"), 3n]],
                    [
                      sym("c3"),
                      sym("f64"),
                      [
                        sym("call"),
                        "rt_w1d_f64_dot_chunk",
                        sym("a"),
                        sym("b"),
                        sym("s3"),
                        [sym("-"), sym("na"), sym("s3")],
                        sym("has_avx")
                      ]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("acc"),
                    [sym("fadd"), [sym("fadd"), sym("c0"), sym("c1")], [sym("fadd"), sym("c2"), sym("c3")]]
                  ]
                ],
                [
                  sym("set!"),
                  sym("acc"),
                  [sym("call"), "rt_w1d_f64_dot_chunk", sym("a"), sym("b"), 0n, sym("na"), sym("has_avx")]
                ]
              ],
              [sym("tailcall"), "rt_f64_box", sym("acc")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_f64_axpy_lanes",
        [
          [sym("dp"), sym("i64")],
          [sym("px"), sym("i64")],
          [sym("py"), sym("i64")],
          [sym("nf"), sym("i64")],
          [sym("nu"), sym("i64")],
          [sym("sc"), sym("f64")]
        ],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("if"),
              [sym(">"), sym("nf"), 0n],
              [
                sym("tailcall"),
                "rt_w1x_f64_axpy_avx",
                sym("dp"),
                sym("px"),
                sym("py"),
                sym("nf"),
                sym("nu"),
                sym("sc")
              ]
            ],
            [sym("tailcall"), "rt_w1x_f64_axpy_sse", sym("dp"), sym("px"), sym("py"), sym("nu"), sym("sc")]
          ],
          [
            sym("aarch64"),
            [
              sym("if"),
              [sym(">"), sym("nf"), 0n],
              [
                sym("tailcall"),
                "rt_w1x_f64_axpy_avx",
                sym("dp"),
                sym("px"),
                sym("py"),
                sym("nf"),
                sym("nu"),
                sym("sc")
              ]
            ],
            [sym("tailcall"), "rt_w1x_f64_axpy_sse", sym("dp"), sym("px"), sym("py"), sym("nu"), sym("sc")]
          ],
          [
            sym("portable"),
            [
              sym("let"),
              [
                [sym("d"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
                [sym("x"), sym("ptr"), [sym("i64->ptr"), sym("px")]],
                [sym("y"), sym("ptr"), [sym("i64->ptr"), sym("py")]],
                [sym("k"), sym("i64"), sym("nf")]
              ],
              [
                sym("while"),
                [sym(">"), sym("k"), 0n],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  0n,
                  [
                    sym("fma"),
                    sym("sc"),
                    [sym("load"), sym("f64"), sym("x"), 0n],
                    [sym("load"), sym("f64"), sym("y"), 0n]
                  ]
                ],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  8n,
                  [
                    sym("fma"),
                    sym("sc"),
                    [sym("load"), sym("f64"), sym("x"), 8n],
                    [sym("load"), sym("f64"), sym("y"), 8n]
                  ]
                ],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  16n,
                  [
                    sym("fma"),
                    sym("sc"),
                    [sym("load"), sym("f64"), sym("x"), 16n],
                    [sym("load"), sym("f64"), sym("y"), 16n]
                  ]
                ],
                [
                  sym("store"),
                  sym("f64"),
                  sym("d"),
                  24n,
                  [
                    sym("fma"),
                    sym("sc"),
                    [sym("load"), sym("f64"), sym("x"), 24n],
                    [sym("load"), sym("f64"), sym("y"), 24n]
                  ]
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
              [sym("ret")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f64_vec_axpy",
        [[sym("a"), sym("val")], [sym("x"), sym("val")], [sym("y"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let*"),
          [
            [sym("sc"), sym("f64"), [sym("call"), "rt_w1d_scalar_f64", sym("a")]],
            [sym("wx"), sym("i64"), [sym("val->i64"), sym("x")]],
            [sym("wy"), sym("i64"), [sym("val->i64"), sym("y")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wx"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wx"), 5n]], 0n], 248n],
                56n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("wx")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wy"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wy"), 5n]], 0n], 248n],
                56n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("wy")], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("nx"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wx"), 5n]], 8n]],
              [sym("ny"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wy"), 5n]], 8n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("nx"), sym("ny")],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("nx"), 1n]]
            ],
            [
              sym("let*"),
              [
                [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("*"), sym("nx"), 8n]]],
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                [
                  sym("has_avx"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n]
                ]
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 56n]],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("nx")],
              [
                sym("call-void"),
                "rt_w1d_f64_axpy_lanes",
                [sym("+"), sym("p"), 16n],
                [sym("+"), [sym("val->i64"), sym("x")], 11n],
                [sym("+"), [sym("val->i64"), sym("y")], 11n],
                [sym("if"), [sym("!="), sym("has_avx"), 0n], [sym("shr"), sym("nx"), 2n], 0n],
                [sym("if"), [sym("!="), sym("has_avx"), 0n], [sym("and"), sym("nx"), 3n], sym("nx")],
                sym("sc")
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_fbip_f64_vec_axpy",
        [[sym("a"), sym("val")], [sym("x"), sym("val")], [sym("y"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("tailcall"), "rt_b_f64_vec_axpy", sym("a"), sym("x"), sym("y")]
        ],
        [
          sym("let*"),
          [
            [sym("sc"), sym("f64"), [sym("call"), "rt_w1d_scalar_f64", sym("a")]],
            [sym("wx"), sym("i64"), [sym("val->i64"), sym("x")]],
            [sym("wy"), sym("i64"), [sym("val->i64"), sym("y")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wx"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wx"), 5n]], 0n], 248n],
                56n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("wx")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wy"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wy"), 5n]], 0n], 248n],
                56n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("wy")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_w1d_in_nursery", [sym("-"), sym("wy"), 5n]], 0n],
            [sym("tailcall"), "rt_b_f64_vec_axpy", sym("a"), sym("x"), sym("y")]
          ],
          [
            sym("let*"),
            [
              [
                sym("nx"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("x")], 5n]], 8n]
              ],
              [
                sym("ny"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("y")], 5n]], 8n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("nx"), sym("ny")],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("nx"), 1n]]
            ],
            [
              sym("let"),
              [
                [
                  sym("has_avx"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n]
                ]
              ],
              [
                sym("call-void"),
                "rt_w1d_f64_axpy_lanes",
                [sym("+"), [sym("val->i64"), sym("y")], 11n],
                [sym("+"), [sym("val->i64"), sym("x")], 11n],
                [sym("+"), [sym("val->i64"), sym("y")], 11n],
                [sym("if"), [sym("!="), sym("has_avx"), 0n], [sym("shr"), sym("nx"), 2n], 0n],
                [sym("if"), [sym("!="), sym("has_avx"), 0n], [sym("and"), sym("nx"), 3n], sym("nx")],
                sym("sc")
              ],
              [sym("ret"), sym("y")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f32_vecp",
        [[sym("x"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
          [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 5n], [sym("ret"), [null]]],
          [
            sym("ret"),
            [
              sym("if"),
              [
                sym("=="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
                88n
              ],
              [sym("true")],
              [null]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f32_vec_len",
        [[sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("vp"), 0n], 248n], 88n],
              [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("w")], [sym("ret"), [null]]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), sym("vp"), 8n], 3n]]]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f32_vec_make",
        [[sym("n_v"), sym("val")], [sym("init"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("wn"), sym("i64"), [sym("val->i64"), sym("n_v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("wn"), 7n], 0n],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("n"), sym("i64"), [sym("sar"), sym("wn"), 3n]]],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("n"), 0n], [sym(">"), sym("n"), 134217724n]],
              [sym("progn"), [sym("call-void"), "rt_err_vsz", 134217724n], [sym("ret"), [null]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("n"), 1n]]
            ],
            [
              sym("let*"),
              [
                [sym("fb"), sym("i32"), [sym("call"), "rt_w1d_val_to_f32_bits", sym("init")]],
                [
                  sym("totb"),
                  sym("i64"),
                  [sym("and"), [sym("+"), [sym("+"), 16n, [sym("*"), sym("n"), 4n]], 7n], -8n]
                ],
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                [sym("i"), sym("i64"), 0n]
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 88n]],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
              [
                sym("if"),
                [sym(">"), sym("n"), 0n],
                [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8n], 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [sym("storex"), sym("i32"), sym("pp"), sym("i"), 4n, 16n, sym("fb")],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f32_vec_from_list",
        [[sym("lst"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("cur"), sym("val"), sym("lst")], [sym("n"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", 1n]
            ],
            [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]],
            [
              sym("if"),
              [sym(">"), sym("n"), 134217724n],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
            ],
            [
              sym("set!"),
              sym("cur"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("val->i64"), sym("cur")], 7n],
            [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [
                sym("totb"),
                sym("i64"),
                [sym("and"), [sym("+"), [sym("+"), 16n, [sym("*"), sym("n"), 4n]], 7n], -8n]
              ],
              [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
              [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
              [sym("c2"), sym("val"), sym("lst")],
              [sym("i"), sym("i64"), 0n]
            ],
            [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 88n]],
            [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
            [
              sym("if"),
              [sym(">"), sym("n"), 0n],
              [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8n], 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("n")],
              [
                sym("let*"),
                [
                  [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]]],
                  [sym("el"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8n]],
                  [sym("tl"), sym("val"), [sym("load"), sym("val"), sym("cp"), 16n]],
                  [sym("fb"), sym("i32"), [sym("call"), "rt_w1d_val_to_f32_bits", sym("el")]]
                ],
                [sym("storex"), sym("i32"), [sym("i64->ptr"), sym("p")], sym("i"), 4n, 16n, sym("fb")],
                [sym("set!"), sym("c2"), sym("tl")],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f32_vec_ref",
        [[sym("v"), sym("val")], [sym("idx"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("ov"), sym("i64"), [sym("-"), sym("w"), 5n]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0n], 248n], 88n],
              [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("w")], [sym("ret"), [null]]]
            ],
            [
              sym("let*"),
              [
                [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8n]],
                [sym("i"), sym("i64"), [sym("call"), "rt_w1d_idx_bounds", sym("idx"), sym("n")]],
                [
                  sym("fv"),
                  sym("f32"),
                  [
                    sym("loadx"),
                    sym("f32"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                    sym("i"),
                    4n,
                    16n
                  ]
                ]
              ],
              [sym("tailcall"), "rt_f64_box", [sym("f32->f64"), sym("fv")]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f32_vec_set",
        [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              88n
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
              [sym("i"), sym("i64"), [sym("call"), "rt_w1d_idx_bounds", sym("idx"), sym("n")]],
              [sym("fb"), sym("i32"), [sym("call"), "rt_w1d_val_to_f32_bits", sym("val_v")]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), [sym("shr"), sym("n"), 6n], 1n]]
            ],
            [
              sym("let*"),
              [
                [
                  sym("totb"),
                  sym("i64"),
                  [sym("and"), [sym("+"), [sym("+"), 16n, [sym("*"), sym("n"), 4n]], 7n], -8n]
                ],
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("ov"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]]
              ],
              [sym("memcpy"), [sym("i64->ptr"), sym("p")], [sym("i64->ptr"), sym("ov")], sym("totb")],
              [sym("storex"), sym("i32"), [sym("i64->ptr"), sym("p")], sym("i"), 4n, 16n, sym("fb")],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_fbip_f32_vec_set",
        [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("tailcall"), "rt_b_f32_vec_set", sym("v"), sym("idx"), sym("val_v")]
        ],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              88n
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_w1d_in_nursery", [sym("-"), sym("w"), 5n]], 0n],
            [sym("tailcall"), "rt_b_f32_vec_set", sym("v"), sym("idx"), sym("val_v")]
          ],
          [
            sym("let*"),
            [
              [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
              [sym("i"), sym("i64"), [sym("call"), "rt_w1d_idx_bounds", sym("idx"), sym("n")]],
              [sym("fb"), sym("i32"), [sym("call"), "rt_w1d_val_to_f32_bits", sym("val_v")]]
            ],
            [
              sym("storex"),
              sym("i32"),
              [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
              sym("i"),
              4n,
              16n,
              sym("fb")
            ],
            [sym("ret"), sym("v")]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_f32_sum4_lanes",
        [[sym("p"), sym("i64")], [sym("nb"), sym("i64")], [sym("out"), sym("i64")]],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [
            [sym("c"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
            [sym("k"), sym("i64"), sym("nb")],
            [sym("s0"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("out")], 0n]],
            [sym("s1"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("out")], 8n]],
            [sym("s2"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("out")], 16n]],
            [sym("s3"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("out")], 24n]]
          ],
          [
            sym("while"),
            [sym(">"), sym("k"), 0n],
            [
              sym("set!"),
              sym("s0"),
              [sym("fadd"), sym("s0"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("c"), 0n]]]
            ],
            [
              sym("set!"),
              sym("s1"),
              [sym("fadd"), sym("s1"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("c"), 4n]]]
            ],
            [
              sym("set!"),
              sym("s2"),
              [sym("fadd"), sym("s2"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("c"), 8n]]]
            ],
            [
              sym("set!"),
              sym("s3"),
              [sym("fadd"), sym("s3"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("c"), 12n]]]
            ],
            [sym("set!"), sym("c"), [sym("ptr+"), sym("c"), 64n]],
            [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
          ],
          [
            sym("let"),
            [[sym("o"), sym("ptr"), [sym("i64->ptr"), sym("out")]]],
            [sym("store"), sym("f64"), sym("o"), 0n, sym("s0")],
            [sym("store"), sym("f64"), sym("o"), 8n, sym("s1")],
            [sym("store"), sym("f64"), sym("o"), 16n, sym("s2")],
            [sym("store"), sym("f64"), sym("o"), 24n, sym("s3")]
          ],
          [sym("ret")]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_f32_dot4_lanes",
        [
          [sym("pa"), sym("i64")],
          [sym("pb"), sym("i64")],
          [sym("nb"), sym("i64")],
          [sym("out"), sym("i64")]
        ],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [
            [sym("ca"), sym("ptr"), [sym("i64->ptr"), sym("pa")]],
            [sym("cb"), sym("ptr"), [sym("i64->ptr"), sym("pb")]],
            [sym("k"), sym("i64"), sym("nb")],
            [sym("s0"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("out")], 0n]],
            [sym("s1"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("out")], 8n]],
            [sym("s2"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("out")], 16n]],
            [sym("s3"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("out")], 24n]]
          ],
          [
            sym("while"),
            [sym(">"), sym("k"), 0n],
            [
              sym("set!"),
              sym("s0"),
              [
                sym("fma"),
                [sym("f32->f64"), [sym("load"), sym("f32"), sym("ca"), 0n]],
                [sym("f32->f64"), [sym("load"), sym("f32"), sym("cb"), 0n]],
                sym("s0")
              ]
            ],
            [
              sym("set!"),
              sym("s1"),
              [
                sym("fma"),
                [sym("f32->f64"), [sym("load"), sym("f32"), sym("ca"), 4n]],
                [sym("f32->f64"), [sym("load"), sym("f32"), sym("cb"), 4n]],
                sym("s1")
              ]
            ],
            [
              sym("set!"),
              sym("s2"),
              [
                sym("fma"),
                [sym("f32->f64"), [sym("load"), sym("f32"), sym("ca"), 8n]],
                [sym("f32->f64"), [sym("load"), sym("f32"), sym("cb"), 8n]],
                sym("s2")
              ]
            ],
            [
              sym("set!"),
              sym("s3"),
              [
                sym("fma"),
                [sym("f32->f64"), [sym("load"), sym("f32"), sym("ca"), 12n]],
                [sym("f32->f64"), [sym("load"), sym("f32"), sym("cb"), 12n]],
                sym("s3")
              ]
            ],
            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 64n]],
            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 64n]],
            [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
          ],
          [
            sym("let"),
            [[sym("o"), sym("ptr"), [sym("i64->ptr"), sym("out")]]],
            [sym("store"), sym("f64"), sym("o"), 0n, sym("s0")],
            [sym("store"), sym("f64"), sym("o"), 8n, sym("s1")],
            [sym("store"), sym("f64"), sym("o"), 16n, sym("s2")],
            [sym("store"), sym("f64"), sym("o"), 24n, sym("s3")]
          ],
          [sym("ret")]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_f32_red_tiled",
        [
          [sym("ca"), sym("i64")],
          [sym("cb"), sym("i64")],
          [sym("nb"), sym("i64")],
          [sym("dot"), sym("i64")],
          [sym("yi"), sym("i64")]
        ],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [
            [sym("y"), sym("ptr"), [sym("i64->ptr"), sym("yi")]],
            [sym("j"), sym("i64"), 0n],
            [true, sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("j"), 16n],
            [sym("storex"), sym("i64"), sym("y"), sym("j"), 8n, 0n, 0n],
            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
          ],
          [
            sym("while"),
            [sym("<"), true, sym("nb")],
            [
              sym("let*"),
              [
                [
                  sym("tb"),
                  sym("i64"),
                  [sym("if"), [sym("<"), [sym("-"), sym("nb"), true], 128n], [sym("-"), sym("nb"), true], 128n]
                ],
                [sym("off"), sym("i64"), [sym("shl"), true, 6n]]
              ],
              [
                sym("if"),
                [sym("!="), sym("dot"), 0n],
                [
                  sym("progn"),
                  [
                    sym("call-void"),
                    "rt_w1d_f32_dot4_lanes",
                    [sym("+"), sym("ca"), sym("off")],
                    [sym("+"), sym("cb"), sym("off")],
                    sym("tb"),
                    sym("yi")
                  ],
                  [
                    sym("call-void"),
                    "rt_w1d_f32_dot4_lanes",
                    [sym("+"), sym("ca"), [sym("+"), sym("off"), 16n]],
                    [sym("+"), sym("cb"), [sym("+"), sym("off"), 16n]],
                    sym("tb"),
                    [sym("+"), sym("yi"), 32n]
                  ],
                  [
                    sym("call-void"),
                    "rt_w1d_f32_dot4_lanes",
                    [sym("+"), sym("ca"), [sym("+"), sym("off"), 32n]],
                    [sym("+"), sym("cb"), [sym("+"), sym("off"), 32n]],
                    sym("tb"),
                    [sym("+"), sym("yi"), 64n]
                  ],
                  [
                    sym("call-void"),
                    "rt_w1d_f32_dot4_lanes",
                    [sym("+"), sym("ca"), [sym("+"), sym("off"), 48n]],
                    [sym("+"), sym("cb"), [sym("+"), sym("off"), 48n]],
                    sym("tb"),
                    [sym("+"), sym("yi"), 96n]
                  ]
                ],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_w1d_f32_sum4_lanes", [sym("+"), sym("ca"), sym("off")], sym("tb"), sym("yi")],
                  [
                    sym("call-void"),
                    "rt_w1d_f32_sum4_lanes",
                    [sym("+"), sym("ca"), [sym("+"), sym("off"), 16n]],
                    sym("tb"),
                    [sym("+"), sym("yi"), 32n]
                  ],
                  [
                    sym("call-void"),
                    "rt_w1d_f32_sum4_lanes",
                    [sym("+"), sym("ca"), [sym("+"), sym("off"), 32n]],
                    sym("tb"),
                    [sym("+"), sym("yi"), 64n]
                  ],
                  [
                    sym("call-void"),
                    "rt_w1d_f32_sum4_lanes",
                    [sym("+"), sym("ca"), [sym("+"), sym("off"), 48n]],
                    sym("tb"),
                    [sym("+"), sym("yi"), 96n]
                  ]
                ]
              ],
              [sym("set!"), true, [sym("+"), true, sym("tb")]]
            ]
          ],
          [sym("ret")]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_f32_red_chunk",
        [
          [sym("a"), sym("val")],
          [sym("b"), sym("val")],
          [sym("start"), sym("i64")],
          [sym("m"), sym("i64")],
          [sym("has_avx"), sym("i64")],
          [sym("dot"), sym("i64")]
        ],
        sym("->"),
        [sym("f64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("let"),
              [
                [
                  sym("ca"),
                  sym("i64"),
                  [
                    sym("+"),
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("a")], 5n], 16n],
                    [sym("shl"), sym("start"), 2n]
                  ]
                ],
                [
                  sym("cb"),
                  sym("i64"),
                  [
                    sym("+"),
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("b")], 5n], 16n],
                    [sym("shl"), sym("start"), 2n]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("has_avx"), 0n], [sym(">="), sym("m"), 8n]],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("!="), sym("dot"), 0n],
                    [sym("tailcall"), "rt_w1x_f32_dot_avx", sym("ca"), sym("cb"), sym("m")]
                  ],
                  [sym("tailcall"), "rt_w1x_f32_sum_avx", sym("ca"), sym("m")]
                ]
              ],
              [
                sym("let"),
                [
                  [sym("pa"), sym("ptr"), [sym("i64->ptr"), sym("ca")]],
                  [sym("pb"), sym("ptr"), [sym("i64->ptr"), sym("cb")]],
                  [sym("k"), sym("i64"), 0n],
                  [sym("acc"), sym("f64"), [sym("f"), 0.0]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("dot"), 0n],
                  [
                    sym("while"),
                    [sym("<"), sym("k"), sym("m")],
                    [
                      sym("set!"),
                      sym("acc"),
                      [
                        sym("fadd"),
                        sym("acc"),
                        [
                          sym("fmul"),
                          [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 0n]],
                          [sym("f32->f64"), [sym("load"), sym("f32"), sym("pb"), 0n]]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 4n]],
                    [sym("set!"), sym("pb"), [sym("ptr+"), sym("pb"), 4n]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("k"), sym("m")],
                    [
                      sym("set!"),
                      sym("acc"),
                      [sym("fadd"), sym("acc"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 0n]]]
                    ],
                    [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 4n]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                  ]
                ],
                [sym("ret"), sym("acc")]
              ]
            ]
          ],
          [
            sym("aarch64"),
            [
              sym("let"),
              [
                [
                  sym("ca"),
                  sym("i64"),
                  [
                    sym("+"),
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("a")], 5n], 16n],
                    [sym("shl"), sym("start"), 2n]
                  ]
                ],
                [
                  sym("cb"),
                  sym("i64"),
                  [
                    sym("+"),
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("b")], 5n], 16n],
                    [sym("shl"), sym("start"), 2n]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("has_avx"), 0n], [sym(">="), sym("m"), 8n]],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("!="), sym("dot"), 0n],
                    [sym("tailcall"), "rt_w1x_f32_dot_avx", sym("ca"), sym("cb"), sym("m")]
                  ],
                  [sym("tailcall"), "rt_w1x_f32_sum_avx", sym("ca"), sym("m")]
                ]
              ],
              [
                sym("let"),
                [
                  [sym("pa"), sym("ptr"), [sym("i64->ptr"), sym("ca")]],
                  [sym("pb"), sym("ptr"), [sym("i64->ptr"), sym("cb")]],
                  [sym("k"), sym("i64"), 0n],
                  [sym("acc"), sym("f64"), [sym("f"), 0.0]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("dot"), 0n],
                  [
                    sym("while"),
                    [sym("<"), sym("k"), sym("m")],
                    [
                      sym("set!"),
                      sym("acc"),
                      [
                        sym("fadd"),
                        sym("acc"),
                        [
                          sym("fmul"),
                          [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 0n]],
                          [sym("f32->f64"), [sym("load"), sym("f32"), sym("pb"), 0n]]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 4n]],
                    [sym("set!"), sym("pb"), [sym("ptr+"), sym("pb"), 4n]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("k"), sym("m")],
                    [
                      sym("set!"),
                      sym("acc"),
                      [sym("fadd"), sym("acc"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 0n]]]
                    ],
                    [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 4n]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                  ]
                ],
                [sym("ret"), sym("acc")]
              ]
            ]
          ],
          [
            sym("portable"),
            [
              sym("let"),
              [
                [
                  sym("ca"),
                  sym("i64"),
                  [
                    sym("+"),
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("a")], 5n], 16n],
                    [sym("shl"), sym("start"), 2n]
                  ]
                ],
                [
                  sym("cb"),
                  sym("i64"),
                  [
                    sym("+"),
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("b")], 5n], 16n],
                    [sym("shl"), sym("start"), 2n]
                  ]
                ],
                [sym("k"), sym("i64"), 0n],
                [sym("acc"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("has_avx"), 0n], [sym(">="), sym("m"), 8n]],
                [
                  sym("let"),
                  [
                    [sym("ys"), sym("ptr"), [sym("alloca"), 128n]],
                    [sym("nb"), sym("i64"), [sym("shr"), sym("m"), 4n]]
                  ],
                  [
                    sym("call-void"),
                    "rt_w1d_f32_red_tiled",
                    sym("ca"),
                    sym("cb"),
                    sym("nb"),
                    sym("dot"),
                    [sym("ptr->i64"), sym("ys")]
                  ],
                  [sym("set!"), sym("k"), [sym("and"), sym("m"), -16n]],
                  [
                    sym("let"),
                    [
                      [sym("pa"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ca"), [sym("shl"), sym("k"), 2n]]]],
                      [sym("pb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("cb"), [sym("shl"), sym("k"), 2n]]]],
                      [
                        sym("y0"),
                        sym("f64"),
                        [sym("fadd"), [sym("load"), sym("f64"), sym("ys"), 0n], [sym("load"), sym("f64"), sym("ys"), 32n]]
                      ],
                      [
                        sym("y1"),
                        sym("f64"),
                        [sym("fadd"), [sym("load"), sym("f64"), sym("ys"), 8n], [sym("load"), sym("f64"), sym("ys"), 40n]]
                      ],
                      [
                        sym("y2"),
                        sym("f64"),
                        [sym("fadd"), [sym("load"), sym("f64"), sym("ys"), 16n], [sym("load"), sym("f64"), sym("ys"), 48n]]
                      ],
                      [
                        sym("y3"),
                        sym("f64"),
                        [sym("fadd"), [sym("load"), sym("f64"), sym("ys"), 24n], [sym("load"), sym("f64"), sym("ys"), 56n]]
                      ],
                      [
                        sym("z0"),
                        sym("f64"),
                        [sym("fadd"), [sym("load"), sym("f64"), sym("ys"), 64n], [sym("load"), sym("f64"), sym("ys"), 96n]]
                      ],
                      [
                        sym("z1"),
                        sym("f64"),
                        [sym("fadd"), [sym("load"), sym("f64"), sym("ys"), 72n], [sym("load"), sym("f64"), sym("ys"), 104n]]
                      ],
                      [
                        sym("z2"),
                        sym("f64"),
                        [sym("fadd"), [sym("load"), sym("f64"), sym("ys"), 80n], [sym("load"), sym("f64"), sym("ys"), 112n]]
                      ],
                      [
                        sym("z3"),
                        sym("f64"),
                        [sym("fadd"), [sym("load"), sym("f64"), sym("ys"), 88n], [sym("load"), sym("f64"), sym("ys"), 120n]]
                      ]
                    ],
                    [sym("set!"), sym("y0"), [sym("fadd"), sym("y0"), sym("z0")]],
                    [sym("set!"), sym("y1"), [sym("fadd"), sym("y1"), sym("z1")]],
                    [sym("set!"), sym("y2"), [sym("fadd"), sym("y2"), sym("z2")]],
                    [sym("set!"), sym("y3"), [sym("fadd"), sym("y3"), sym("z3")]],
                    [
                      sym("if"),
                      [sym("!="), sym("dot"), 0n],
                      [
                        sym("while"),
                        [sym("<="), [sym("+"), sym("k"), 4n], sym("m")],
                        [
                          sym("set!"),
                          sym("y0"),
                          [
                            sym("fma"),
                            [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 0n]],
                            [sym("f32->f64"), [sym("load"), sym("f32"), sym("pb"), 0n]],
                            sym("y0")
                          ]
                        ],
                        [
                          sym("set!"),
                          sym("y1"),
                          [
                            sym("fma"),
                            [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 4n]],
                            [sym("f32->f64"), [sym("load"), sym("f32"), sym("pb"), 4n]],
                            sym("y1")
                          ]
                        ],
                        [
                          sym("set!"),
                          sym("y2"),
                          [
                            sym("fma"),
                            [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 8n]],
                            [sym("f32->f64"), [sym("load"), sym("f32"), sym("pb"), 8n]],
                            sym("y2")
                          ]
                        ],
                        [
                          sym("set!"),
                          sym("y3"),
                          [
                            sym("fma"),
                            [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 12n]],
                            [sym("f32->f64"), [sym("load"), sym("f32"), sym("pb"), 12n]],
                            sym("y3")
                          ]
                        ],
                        [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 16n]],
                        [sym("set!"), sym("pb"), [sym("ptr+"), sym("pb"), 16n]],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
                      ],
                      [
                        sym("while"),
                        [sym("<="), [sym("+"), sym("k"), 4n], sym("m")],
                        [
                          sym("set!"),
                          sym("y0"),
                          [sym("fadd"), sym("y0"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 0n]]]
                        ],
                        [
                          sym("set!"),
                          sym("y1"),
                          [sym("fadd"), sym("y1"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 4n]]]
                        ],
                        [
                          sym("set!"),
                          sym("y2"),
                          [sym("fadd"), sym("y2"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 8n]]]
                        ],
                        [
                          sym("set!"),
                          sym("y3"),
                          [sym("fadd"), sym("y3"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 12n]]]
                        ],
                        [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 16n]],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("acc"),
                      [
                        sym("fadd"),
                        [sym("fadd"), [sym("fadd"), [sym("fadd"), sym("acc"), sym("y0")], sym("y1")], sym("y2")],
                        sym("y3")
                      ]
                    ],
                    [sym("set!"), sym("ca"), [sym("ptr->i64"), sym("pa")]],
                    [sym("set!"), sym("cb"), [sym("ptr->i64"), sym("pb")]]
                  ]
                ]
              ],
              [
                sym("let"),
                [
                  [sym("pa"), sym("ptr"), [sym("i64->ptr"), sym("ca")]],
                  [sym("pb"), sym("ptr"), [sym("i64->ptr"), sym("cb")]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("dot"), 0n],
                  [
                    sym("while"),
                    [sym("<"), sym("k"), sym("m")],
                    [
                      sym("set!"),
                      sym("acc"),
                      [
                        sym("fadd"),
                        sym("acc"),
                        [
                          sym("fmul"),
                          [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 0n]],
                          [sym("f32->f64"), [sym("load"), sym("f32"), sym("pb"), 0n]]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 4n]],
                    [sym("set!"), sym("pb"), [sym("ptr+"), sym("pb"), 4n]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("k"), sym("m")],
                    [
                      sym("set!"),
                      sym("acc"),
                      [sym("fadd"), sym("acc"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 0n]]]
                    ],
                    [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 4n]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                  ]
                ]
              ],
              [sym("ret"), sym("acc")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f32_vec_sum",
        [[sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("ov"), sym("i64"), [sym("-"), sym("w"), 5n]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0n], 248n], 88n],
              [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("w")], [sym("ret"), [null]]]
            ],
            [
              sym("let"),
              [
                [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8n]],
                [sym("acc"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("n"), 1n]]
              ],
              [
                sym("let"),
                [
                  [
                    sym("has_avx"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym(">="), sym("n"), 32768n],
                  [
                    sym("let*"),
                    [
                      [sym("ch"), sym("i64"), [sym("and"), [sym("shr"), sym("n"), 2n], -16n]],
                      [
                        sym("c0"),
                        sym("f64"),
                        [sym("call"), "rt_w1d_f32_red_chunk", sym("v"), sym("v"), 0n, sym("ch"), sym("has_avx"), 0n]
                      ],
                      [
                        sym("c1"),
                        sym("f64"),
                        [sym("call"), "rt_w1d_f32_red_chunk", sym("v"), sym("v"), sym("ch"), sym("ch"), sym("has_avx"), 0n]
                      ],
                      [
                        sym("c2"),
                        sym("f64"),
                        [
                          sym("call"),
                          "rt_w1d_f32_red_chunk",
                          sym("v"),
                          sym("v"),
                          [sym("*"), sym("ch"), 2n],
                          sym("ch"),
                          sym("has_avx"),
                          0n
                        ]
                      ],
                      [sym("s3"), sym("i64"), [sym("*"), sym("ch"), 3n]],
                      [
                        sym("c3"),
                        sym("f64"),
                        [
                          sym("call"),
                          "rt_w1d_f32_red_chunk",
                          sym("v"),
                          sym("v"),
                          sym("s3"),
                          [sym("-"), sym("n"), sym("s3")],
                          sym("has_avx"),
                          0n
                        ]
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("acc"),
                      [sym("fadd"), [sym("fadd"), sym("c0"), sym("c1")], [sym("fadd"), sym("c2"), sym("c3")]]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("acc"),
                    [sym("call"), "rt_w1d_f32_red_chunk", sym("v"), sym("v"), 0n, sym("n"), sym("has_avx"), 0n]
                  ]
                ]
              ],
              [sym("tailcall"), "rt_f64_box", sym("acc")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_f32_add_lanes",
        [[sym("dp"), sym("i64")], [sym("pa"), sym("i64")], [sym("pb"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("if"),
              [
                sym("=="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                0n
              ],
              [sym("tailcall"), "rt_w1x_f32_add_sse", sym("dp"), sym("pa"), sym("pb"), sym("n")]
            ],
            [sym("tailcall"), "rt_w1x_f32_add_avx", sym("dp"), sym("pa"), sym("pb"), sym("n")]
          ],
          [sym("aarch64"), [sym("tailcall"), "rt_w1x_f32_add_sse", sym("dp"), sym("pa"), sym("pb"), sym("n")]],
          [
            sym("portable"),
            [
              sym("let"),
              [
                [sym("d"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
                [sym("x"), sym("ptr"), [sym("i64->ptr"), sym("pa")]],
                [sym("y"), sym("ptr"), [sym("i64->ptr"), sym("pb")]],
                [sym("k"), sym("i64"), [sym("shr"), sym("n"), 2n]]
              ],
              [
                sym("while"),
                [sym(">"), sym("k"), 0n],
                [
                  sym("store"),
                  sym("f32"),
                  sym("d"),
                  0n,
                  [sym("f32-add"), [sym("load"), sym("f32"), sym("x"), 0n], [sym("load"), sym("f32"), sym("y"), 0n]]
                ],
                [
                  sym("store"),
                  sym("f32"),
                  sym("d"),
                  4n,
                  [sym("f32-add"), [sym("load"), sym("f32"), sym("x"), 4n], [sym("load"), sym("f32"), sym("y"), 4n]]
                ],
                [
                  sym("store"),
                  sym("f32"),
                  sym("d"),
                  8n,
                  [sym("f32-add"), [sym("load"), sym("f32"), sym("x"), 8n], [sym("load"), sym("f32"), sym("y"), 8n]]
                ],
                [
                  sym("store"),
                  sym("f32"),
                  sym("d"),
                  12n,
                  [sym("f32-add"), [sym("load"), sym("f32"), sym("x"), 12n], [sym("load"), sym("f32"), sym("y"), 12n]]
                ],
                [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), 16n]],
                [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), 16n]],
                [sym("set!"), sym("y"), [sym("ptr+"), sym("y"), 16n]],
                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
              ],
              [sym("set!"), sym("k"), [sym("and"), sym("n"), 3n]],
              [
                sym("while"),
                [sym(">"), sym("k"), 0n],
                [
                  sym("store"),
                  sym("f32"),
                  sym("d"),
                  0n,
                  [sym("f32-add"), [sym("load"), sym("f32"), sym("x"), 0n], [sym("load"), sym("f32"), sym("y"), 0n]]
                ],
                [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), 4n]],
                [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), 4n]],
                [sym("set!"), sym("y"), [sym("ptr+"), sym("y"), 4n]],
                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
              ],
              [sym("ret")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f32_vec_add",
        [[sym("a"), sym("val")], [sym("b"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [
            [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
            [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wa"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 0n], 248n],
                88n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("wa")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wb"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 0n], 248n],
                88n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("wb")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [
              [sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 8n]],
              [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 8n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("na"), sym("nb")],
              [sym("progn"), [sym("call-void"), "rt_err_f32add_len"], [sym("ret"), [null]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("na"), 1n]]
            ],
            [
              sym("let*"),
              [
                [
                  sym("totb"),
                  sym("i64"),
                  [sym("and"), [sym("+"), [sym("+"), 16n, [sym("*"), sym("na"), 4n]], 7n], -8n]
                ],
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 88n]],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("na")],
              [
                sym("if"),
                [sym(">"), sym("na"), 0n],
                [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8n], 0n]
              ],
              [
                sym("call-void"),
                "rt_w1d_f32_add_lanes",
                [sym("+"), sym("p"), 16n],
                [sym("+"), [sym("val->i64"), sym("a")], 11n],
                [sym("+"), [sym("val->i64"), sym("b")], 11n],
                sym("na")
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_f32_scale_lanes",
        [
          [sym("dp"), sym("i64")],
          [sym("pv"), sym("i64")],
          [sym("n"), sym("i64")],
          [sym("sc64"), sym("f64")]
        ],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("if"),
              [
                sym("=="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                0n
              ],
              [sym("tailcall"), "rt_w1x_f32_scale_sse", sym("dp"), sym("pv"), sym("n"), sym("sc64")]
            ],
            [sym("tailcall"), "rt_w1x_f32_scale_avx", sym("dp"), sym("pv"), sym("n"), sym("sc64")]
          ],
          [
            sym("aarch64"),
            [sym("tailcall"), "rt_w1x_f32_scale_sse", sym("dp"), sym("pv"), sym("n"), sym("sc64")]
          ],
          [
            sym("portable"),
            [
              sym("let"),
              [
                [sym("d"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
                [sym("x"), sym("ptr"), [sym("i64->ptr"), sym("pv")]],
                [sym("sc"), sym("f32"), [sym("f64->f32"), sym("sc64")]],
                [sym("k"), sym("i64"), [sym("shr"), sym("n"), 2n]]
              ],
              [
                sym("while"),
                [sym(">"), sym("k"), 0n],
                [
                  sym("store"),
                  sym("f32"),
                  sym("d"),
                  0n,
                  [sym("f32-mul"), [sym("load"), sym("f32"), sym("x"), 0n], sym("sc")]
                ],
                [
                  sym("store"),
                  sym("f32"),
                  sym("d"),
                  4n,
                  [sym("f32-mul"), [sym("load"), sym("f32"), sym("x"), 4n], sym("sc")]
                ],
                [
                  sym("store"),
                  sym("f32"),
                  sym("d"),
                  8n,
                  [sym("f32-mul"), [sym("load"), sym("f32"), sym("x"), 8n], sym("sc")]
                ],
                [
                  sym("store"),
                  sym("f32"),
                  sym("d"),
                  12n,
                  [sym("f32-mul"), [sym("load"), sym("f32"), sym("x"), 12n], sym("sc")]
                ],
                [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), 16n]],
                [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), 16n]],
                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
              ],
              [sym("set!"), sym("k"), [sym("and"), sym("n"), 3n]],
              [
                sym("while"),
                [sym(">"), sym("k"), 0n],
                [
                  sym("store"),
                  sym("f32"),
                  sym("d"),
                  0n,
                  [sym("f32-mul"), [sym("load"), sym("f32"), sym("x"), 0n], sym("sc")]
                ],
                [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), 4n]],
                [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), 4n]],
                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
              ],
              [sym("ret")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f32_vec_scale",
        [[sym("v"), sym("val")], [sym("s"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wv"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5n]], 0n], 248n],
                88n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("wv")], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("sc"), sym("f32"), [sym("bits->f32"), [sym("call"), "rt_w1d_val_to_f32_bits", sym("s")]]],
              [
                sym("n"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]], 8n]
              ],
              [
                sym("totb"),
                sym("i64"),
                [sym("and"), [sym("+"), [sym("+"), 16n, [sym("*"), sym("n"), 4n]], 7n], -8n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("n"), 1n]]
            ],
            [
              sym("let*"),
              [
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 88n]],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
              [
                sym("if"),
                [sym(">"), sym("n"), 0n],
                [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8n], 0n]
              ],
              [
                sym("call-void"),
                "rt_w1d_f32_scale_lanes",
                [sym("+"), sym("p"), 16n],
                [sym("+"), [sym("val->i64"), sym("v")], 11n],
                sym("n"),
                [sym("f32->f64"), sym("sc")]
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_f32_vec_dot",
        [[sym("a"), sym("val")], [sym("b"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [
            [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
            [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wa"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 0n], 248n],
                88n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("wa")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wb"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 0n], 248n],
                88n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("wb")], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 8n]],
              [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 8n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("na"), sym("nb")],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("na"), 1n]]
            ],
            [
              sym("let"),
              [
                [
                  sym("has_avx"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n]
                ],
                [sym("acc"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("if"),
                [sym(">="), sym("na"), 32768n],
                [
                  sym("let*"),
                  [
                    [sym("ch"), sym("i64"), [sym("and"), [sym("shr"), sym("na"), 2n], -16n]],
                    [
                      sym("c0"),
                      sym("f64"),
                      [sym("call"), "rt_w1d_f32_red_chunk", sym("a"), sym("b"), 0n, sym("ch"), sym("has_avx"), 1n]
                    ],
                    [
                      sym("c1"),
                      sym("f64"),
                      [sym("call"), "rt_w1d_f32_red_chunk", sym("a"), sym("b"), sym("ch"), sym("ch"), sym("has_avx"), 1n]
                    ],
                    [
                      sym("c2"),
                      sym("f64"),
                      [
                        sym("call"),
                        "rt_w1d_f32_red_chunk",
                        sym("a"),
                        sym("b"),
                        [sym("*"), sym("ch"), 2n],
                        sym("ch"),
                        sym("has_avx"),
                        1n
                      ]
                    ],
                    [sym("s3"), sym("i64"), [sym("*"), sym("ch"), 3n]],
                    [
                      sym("c3"),
                      sym("f64"),
                      [
                        sym("call"),
                        "rt_w1d_f32_red_chunk",
                        sym("a"),
                        sym("b"),
                        sym("s3"),
                        [sym("-"), sym("na"), sym("s3")],
                        sym("has_avx"),
                        1n
                      ]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("acc"),
                    [sym("fadd"), [sym("fadd"), sym("c0"), sym("c1")], [sym("fadd"), sym("c2"), sym("c3")]]
                  ]
                ],
                [
                  sym("set!"),
                  sym("acc"),
                  [sym("call"), "rt_w1d_f32_red_chunk", sym("a"), sym("b"), 0n, sym("na"), sym("has_avx"), 1n]
                ]
              ],
              [sym("tailcall"), "rt_f64_box", sym("acc")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_i32_vecp",
        [[sym("x"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
          [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 5n], [sym("ret"), [null]]],
          [
            sym("ret"),
            [
              sym("if"),
              [
                sym("=="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
                184n
              ],
              [sym("true")],
              [null]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_i32_vec_len",
        [[sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_i32v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("vp"), 0n], 248n], 184n],
              [sym("progn"), [sym("call-void"), "rt_err_not_i32v", sym("w")], [sym("ret"), [null]]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), sym("vp"), 8n], 3n]]]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_i32_vec_make",
        [[sym("n_v"), sym("val")], [sym("init"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("wn"), sym("i64"), [sym("val->i64"), sym("n_v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("wn"), 7n], 0n],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("n"), sym("i64"), [sym("sar"), sym("wn"), 3n]]],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("n"), 0n], [sym(">"), sym("n"), 134217724n]],
              [sym("progn"), [sym("call-void"), "rt_err_vsz", 134217724n], [sym("ret"), [null]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("n"), 1n]]
            ],
            [
              sym("let*"),
              [
                [sym("iv"), sym("i32"), [sym("trunc"), sym("i32"), [sym("call"), "rt_w1d_val_to_i32", sym("init")]]],
                [
                  sym("totb"),
                  sym("i64"),
                  [sym("and"), [sym("+"), [sym("+"), 16n, [sym("*"), sym("n"), 4n]], 7n], -8n]
                ],
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                [sym("i"), sym("i64"), 0n]
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 184n]],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
              [
                sym("if"),
                [sym(">"), sym("n"), 0n],
                [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8n], 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [sym("storex"), sym("i32"), sym("pp"), sym("i"), 4n, 16n, sym("iv")],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_i32_vec_from_list",
        [[sym("lst"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("cur"), sym("val"), sym("lst")], [sym("n"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", 1n]
            ],
            [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]],
            [
              sym("if"),
              [sym(">"), sym("n"), 134217724n],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
            ],
            [
              sym("set!"),
              sym("cur"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("val->i64"), sym("cur")], 7n],
            [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [
                sym("totb"),
                sym("i64"),
                [sym("and"), [sym("+"), [sym("+"), 16n, [sym("*"), sym("n"), 4n]], 7n], -8n]
              ],
              [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
              [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
              [sym("c2"), sym("val"), sym("lst")],
              [sym("i"), sym("i64"), 0n]
            ],
            [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 184n]],
            [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
            [
              sym("if"),
              [sym(">"), sym("n"), 0n],
              [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8n], 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("n")],
              [
                sym("let*"),
                [
                  [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]]],
                  [sym("el"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8n]],
                  [sym("tl"), sym("val"), [sym("load"), sym("val"), sym("cp"), 16n]],
                  [sym("iv"), sym("i32"), [sym("trunc"), sym("i32"), [sym("call"), "rt_w1d_val_to_i32", sym("el")]]]
                ],
                [sym("storex"), sym("i32"), [sym("i64->ptr"), sym("p")], sym("i"), 4n, 16n, sym("iv")],
                [sym("set!"), sym("c2"), sym("tl")],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_i32_vec_ref",
        [[sym("v"), sym("val")], [sym("idx"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_i32v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("ov"), sym("i64"), [sym("-"), sym("w"), 5n]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0n], 248n], 184n],
              [sym("progn"), [sym("call-void"), "rt_err_not_i32v", sym("w")], [sym("ret"), [null]]]
            ],
            [
              sym("let*"),
              [
                [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8n]],
                [sym("i"), sym("i64"), [sym("call"), "rt_w1d_idx_bounds", sym("idx"), sym("n")]],
                [
                  sym("sv"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [
                      sym("loadx"),
                      sym("i32"),
                      [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                      sym("i"),
                      4n,
                      16n
                    ]
                  ]
                ]
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("sv"), 3n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_i32_vec_set",
        [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_i32v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              184n
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_i32v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
              [sym("i"), sym("i64"), [sym("call"), "rt_w1d_idx_bounds", sym("idx"), sym("n")]],
              [
                sym("iv"),
                sym("i32"),
                [sym("trunc"), sym("i32"), [sym("call"), "rt_w1d_val_to_i32", sym("val_v")]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), [sym("shr"), sym("n"), 6n], 1n]]
            ],
            [
              sym("let*"),
              [
                [
                  sym("totb"),
                  sym("i64"),
                  [sym("and"), [sym("+"), [sym("+"), 16n, [sym("*"), sym("n"), 4n]], 7n], -8n]
                ],
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("ov"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]]
              ],
              [sym("memcpy"), [sym("i64->ptr"), sym("p")], [sym("i64->ptr"), sym("ov")], sym("totb")],
              [sym("storex"), sym("i32"), [sym("i64->ptr"), sym("p")], sym("i"), 4n, 16n, sym("iv")],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_fbip_i32_vec_set",
        [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("tailcall"), "rt_b_i32_vec_set", sym("v"), sym("idx"), sym("val_v")]
        ],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_i32v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              184n
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_i32v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_w1d_in_nursery", [sym("-"), sym("w"), 5n]], 0n],
            [sym("tailcall"), "rt_b_i32_vec_set", sym("v"), sym("idx"), sym("val_v")]
          ],
          [
            sym("let*"),
            [
              [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
              [sym("i"), sym("i64"), [sym("call"), "rt_w1d_idx_bounds", sym("idx"), sym("n")]],
              [
                sym("iv"),
                sym("i32"),
                [sym("trunc"), sym("i32"), [sym("call"), "rt_w1d_val_to_i32", sym("val_v")]]
              ]
            ],
            [
              sym("storex"),
              sym("i32"),
              [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
              sym("i"),
              4n,
              16n,
              sym("iv")
            ],
            [sym("ret"), sym("v")]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_i32_sum_lanes",
        [[sym("p"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("if"),
              [
                sym("!="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                0n
              ],
              [sym("tailcall"), "rt_w1x_i32_sum_avx", sym("p"), sym("n")]
            ],
            [
              sym("let"),
              [
                [sym("c"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                [sym("i"), sym("i64"), 0n],
                [sym("n4"), sym("i64"), [sym("and"), sym("n"), -4n]],
                [sym("s"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n4")],
                [
                  sym("set!"),
                  sym("s"),
                  [
                    sym("+"),
                    sym("s"),
                    [
                      sym("+"),
                      [
                        sym("+"),
                        [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("c"), sym("i"), 4n, 0n]],
                        [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("c"), sym("i"), 4n, 4n]]
                      ],
                      [
                        sym("+"),
                        [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("c"), sym("i"), 4n, 8n]],
                        [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("c"), sym("i"), 4n, 12n]]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 4n]]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [
                  sym("set!"),
                  sym("s"),
                  [
                    sym("+"),
                    sym("s"),
                    [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("c"), sym("i"), 4n, 0n]]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("ret"), sym("s")]
            ]
          ],
          [sym("aarch64"), [sym("tailcall"), "rt_w1x_i32_sum_avx", sym("p"), sym("n")]],
          [
            sym("portable"),
            [
              sym("let"),
              [
                [sym("c"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                [sym("i"), sym("i64"), 0n],
                [sym("n4"), sym("i64"), [sym("and"), sym("n"), -4n]],
                [sym("s"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n4")],
                [
                  sym("set!"),
                  sym("s"),
                  [
                    sym("+"),
                    sym("s"),
                    [
                      sym("+"),
                      [
                        sym("+"),
                        [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("c"), sym("i"), 4n, 0n]],
                        [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("c"), sym("i"), 4n, 4n]]
                      ],
                      [
                        sym("+"),
                        [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("c"), sym("i"), 4n, 8n]],
                        [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("c"), sym("i"), 4n, 12n]]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 4n]]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [
                  sym("set!"),
                  sym("s"),
                  [
                    sym("+"),
                    sym("s"),
                    [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("c"), sym("i"), 4n, 0n]]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("ret"), sym("s")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_i32_vec_sum",
        [[sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_i32v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("ov"), sym("i64"), [sym("-"), sym("w"), 5n]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0n], 248n], 184n],
              [sym("progn"), [sym("call-void"), "rt_err_not_i32v", sym("w")], [sym("ret"), [null]]]
            ],
            [
              sym("let"),
              [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8n]]],
              [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("n"), 1n]]
              ],
              [
                sym("tailcall"),
                "rt_w1d_i64_to_val",
                [sym("call"), "rt_w1d_i32_sum_lanes", [sym("+"), [sym("val->i64"), sym("v")], 11n], sym("n")]
              ]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_i32_add_lanes",
        [[sym("dp"), sym("i64")], [sym("pa"), sym("i64")], [sym("pb"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("if"),
              [
                sym("=="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                0n
              ],
              [sym("tailcall"), "rt_w1x_i32_add_sse", sym("dp"), sym("pa"), sym("pb"), sym("n")]
            ],
            [sym("tailcall"), "rt_w1x_i32_add_avx", sym("dp"), sym("pa"), sym("pb"), sym("n")]
          ],
          [sym("aarch64"), [sym("tailcall"), "rt_w1x_i32_add_sse", sym("dp"), sym("pa"), sym("pb"), sym("n")]],
          [
            sym("portable"),
            [
              sym("let"),
              [
                [sym("d"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
                [sym("x"), sym("ptr"), [sym("i64->ptr"), sym("pa")]],
                [sym("y"), sym("ptr"), [sym("i64->ptr"), sym("pb")]],
                [sym("i"), sym("i64"), 0n],
                [sym("n2"), sym("i64"), [sym("and"), sym("n"), -2n]]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n2")],
                [
                  sym("storex"),
                  sym("i32"),
                  sym("d"),
                  sym("i"),
                  4n,
                  0n,
                  [
                    sym("trunc"),
                    sym("i32"),
                    [
                      sym("+"),
                      [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("x"), sym("i"), 4n, 0n]],
                      [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("y"), sym("i"), 4n, 0n]]
                    ]
                  ]
                ],
                [
                  sym("storex"),
                  sym("i32"),
                  sym("d"),
                  sym("i"),
                  4n,
                  4n,
                  [
                    sym("trunc"),
                    sym("i32"),
                    [
                      sym("+"),
                      [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("x"), sym("i"), 4n, 4n]],
                      [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("y"), sym("i"), 4n, 4n]]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 2n]]
              ],
              [
                sym("if"),
                [sym("<"), sym("i"), sym("n")],
                [
                  sym("storex"),
                  sym("i32"),
                  sym("d"),
                  sym("i"),
                  4n,
                  0n,
                  [
                    sym("trunc"),
                    sym("i32"),
                    [
                      sym("+"),
                      [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("x"), sym("i"), 4n, 0n]],
                      [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("y"), sym("i"), 4n, 0n]]
                    ]
                  ]
                ]
              ],
              [sym("ret")]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_i32_vec_add",
        [[sym("a"), sym("val")], [sym("b"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [
            [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
            [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wa"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 0n], 248n],
                184n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_i32v", sym("wa")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wb"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 0n], 248n],
                184n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_i32v", sym("wb")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [
              [sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 8n]],
              [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 8n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("na"), sym("nb")],
              [sym("progn"), [sym("call-void"), "rt_err_i32add_len"], [sym("ret"), [null]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("na"), 1n]]
            ],
            [
              sym("let*"),
              [
                [
                  sym("totb"),
                  sym("i64"),
                  [sym("and"), [sym("+"), [sym("+"), 16n, [sym("*"), sym("na"), 4n]], 7n], -8n]
                ],
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 184n]],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("na")],
              [
                sym("if"),
                [sym(">"), sym("na"), 0n],
                [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8n], 0n]
              ],
              [
                sym("call-void"),
                "rt_w1d_i32_add_lanes",
                [sym("+"), sym("p"), 16n],
                [sym("+"), [sym("val->i64"), sym("a")], 11n],
                [sym("+"), [sym("val->i64"), sym("b")], 11n],
                sym("na")
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_i32_dot_lanes",
        [[sym("pa"), sym("i64")], [sym("pb"), sym("i64")], [sym("n"), sym("i64")], [sym("out"), sym("i64")]],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [
            [sym("x"), sym("ptr"), [sym("i64->ptr"), sym("pa")]],
            [sym("y"), sym("ptr"), [sym("i64->ptr"), sym("pb")]],
            [sym("i"), sym("i64"), 0n],
            [sym("sh"), sym("i64"), 0n],
            [sym("sl"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("n")],
            [
              sym("let"),
              [
                [
                  sym("pr"),
                  sym("i64"),
                  [
                    sym("*"),
                    [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("x"), sym("i"), 4n, 0n]],
                    [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("y"), sym("i"), 4n, 0n]]
                  ]
                ]
              ],
              [sym("set!"), sym("sh"), [sym("+"), sym("sh"), [sym("sar"), sym("pr"), 32n]]],
              [sym("set!"), sym("sl"), [sym("+"), sym("sl"), [sym("and"), sym("pr"), 4294967295n]]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out")], 0n, sym("sh")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out")], 8n, sym("sl")],
          [sym("ret")]
        ]
      ],
      [
        sym("routine"),
        "rt_b_i32_vec_dot",
        [[sym("a"), sym("val")], [sym("b"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [
            [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
            [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wa"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 0n], 248n],
                184n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_i32v", sym("wa")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wb"), 7n], 5n],
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 0n], 248n],
                184n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_i32v", sym("wb")], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 8n]],
              [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 8n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("na"), sym("nb")],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("na"), 1n]]
            ],
            [
              sym("let"),
              [[sym("hs"), sym("ptr"), [sym("alloca"), 16n]]],
              [
                sym("call-void"),
                "rt_w1d_i32_dot_lanes",
                [sym("+"), [sym("val->i64"), sym("a")], 11n],
                [sym("+"), [sym("val->i64"), sym("b")], 11n],
                sym("na"),
                [sym("ptr->i64"), sym("hs")]
              ],
              [
                sym("let*"),
                [
                  [sym("sh"), sym("i64"), [sym("load"), sym("i64"), sym("hs"), 0n]],
                  [sym("sl"), sym("i64"), [sym("load"), sym("i64"), sym("hs"), 8n]],
                  [sym("lo"), sym("i64"), [sym("+"), [sym("shl"), sym("sh"), 32n], sym("sl")]],
                  [
                    sym("hi"),
                    sym("i64"),
                    [sym("+"), [sym("sar"), sym("sh"), 32n], [sym("if"), [sym("u<"), sym("lo"), sym("sl")], 1n, 0n]]
                  ]
                ],
                [sym("tailcall"), "rt_w1d_i128_to_val", sym("lo"), sym("hi")]
              ]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_u8_vecp",
        [[sym("x"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
          [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 5n], [sym("ret"), [null]]],
          [
            sym("ret"),
            [
              sym("if"),
              [
                sym("=="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
                248n
              ],
              [sym("true")],
              [null]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_u8_vec_len",
        [[sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_u8v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("vp"), 0n], 248n], 248n],
              [sym("progn"), [sym("call-void"), "rt_err_not_u8v", sym("w")], [sym("ret"), [null]]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), sym("vp"), 8n], 3n]]]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_u8_vec_make",
        [[sym("n_v"), sym("val")], [sym("init"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("wn"), sym("i64"), [sym("val->i64"), sym("n_v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("wn"), 7n], 0n],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("n"), sym("i64"), [sym("sar"), sym("wn"), 3n]]],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("n"), 0n], [sym(">"), sym("n"), 268435456n]],
              [sym("progn"), [sym("call-void"), "rt_err_vsz", 268435456n], [sym("ret"), [null]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), [sym("shr"), sym("n"), 3n], 1n]]
            ],
            [
              sym("let*"),
              [
                [sym("bv"), sym("i8"), [sym("trunc"), sym("i8"), [sym("call"), "rt_w1d_val_to_u8", sym("init")]]],
                [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16n, sym("n")], 7n], -8n]],
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 248n]],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
              [
                sym("if"),
                [sym(">"), sym("n"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8n], 0n],
                  [sym("memset"), [sym("i64->ptr"), [sym("+"), sym("p"), 16n]], sym("bv"), sym("n")]
                ]
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_u8_vec_from_list",
        [[sym("lst"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("cur"), sym("val"), sym("lst")], [sym("n"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", 1n]
            ],
            [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]],
            [
              sym("if"),
              [sym(">"), sym("n"), 268435456n],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
            ],
            [
              sym("set!"),
              sym("cur"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("val->i64"), sym("cur")], 7n],
            [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16n, sym("n")], 7n], -8n]],
              [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
              [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
              [sym("c2"), sym("val"), sym("lst")],
              [sym("i"), sym("i64"), 0n]
            ],
            [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 248n]],
            [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
            [
              sym("if"),
              [sym(">"), sym("n"), 0n],
              [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8n], 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("n")],
              [
                sym("let*"),
                [
                  [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]]],
                  [sym("el"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8n]],
                  [sym("tl"), sym("val"), [sym("load"), sym("val"), sym("cp"), 16n]],
                  [sym("bv"), sym("i8"), [sym("trunc"), sym("i8"), [sym("call"), "rt_w1d_val_to_u8", sym("el")]]]
                ],
                [sym("storex"), sym("i8"), [sym("i64->ptr"), sym("p")], sym("i"), 1n, 16n, sym("bv")],
                [sym("set!"), sym("c2"), sym("tl")],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_u8_vec_ref",
        [[sym("v"), sym("val")], [sym("idx"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_u8v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("ov"), sym("i64"), [sym("-"), sym("w"), 5n]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0n], 248n], 248n],
              [sym("progn"), [sym("call-void"), "rt_err_not_u8v", sym("w")], [sym("ret"), [null]]]
            ],
            [
              sym("let*"),
              [
                [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8n]],
                [sym("i"), sym("i64"), [sym("call"), "rt_w1d_idx_bounds", sym("idx"), sym("n")]],
                [
                  sym("uv"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("loadx"),
                      sym("i8"),
                      [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                      sym("i"),
                      1n,
                      16n
                    ]
                  ]
                ]
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("uv"), 3n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_u8_vec_set",
        [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_u8v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              248n
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_u8v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
              [sym("i"), sym("i64"), [sym("call"), "rt_w1d_idx_bounds", sym("idx"), sym("n")]],
              [sym("bv"), sym("i8"), [sym("trunc"), sym("i8"), [sym("call"), "rt_w1d_val_to_u8", sym("val_v")]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), [sym("shr"), sym("n"), 6n], 1n]]
            ],
            [
              sym("let*"),
              [
                [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16n, sym("n")], 7n], -8n]],
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("ov"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]]
              ],
              [sym("memcpy"), [sym("i64->ptr"), sym("p")], [sym("i64->ptr"), sym("ov")], sym("totb")],
              [sym("storex"), sym("i8"), [sym("i64->ptr"), sym("p")], sym("i"), 1n, 16n, sym("bv")],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_fbip_u8_vec_set",
        [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("tailcall"), "rt_b_u8_vec_set", sym("v"), sym("idx"), sym("val_v")]
        ],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_u8v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              248n
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_u8v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_w1d_in_nursery", [sym("-"), sym("w"), 5n]], 0n],
            [sym("tailcall"), "rt_b_u8_vec_set", sym("v"), sym("idx"), sym("val_v")]
          ],
          [
            sym("let*"),
            [
              [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
              [sym("i"), sym("i64"), [sym("call"), "rt_w1d_idx_bounds", sym("idx"), sym("n")]],
              [sym("bv"), sym("i8"), [sym("trunc"), sym("i8"), [sym("call"), "rt_w1d_val_to_u8", sym("val_v")]]]
            ],
            [
              sym("storex"),
              sym("i8"),
              [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
              sym("i"),
              1n,
              16n,
              sym("bv")
            ],
            [sym("ret"), sym("v")]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_u8_sum_lanes",
        [[sym("p"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [
            [sym("c"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
            [sym("nw"), sym("i64"), [sym("shr"), sym("n"), 3n]],
            [sym("tot"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym(">"), sym("nw"), 0n],
            [
              sym("let"),
              [
                [sym("blk"), sym("i64"), [sym("if"), [sym("u<"), sym("nw"), 128n], sym("nw"), 128n]],
                [sym("ln"), sym("i64"), 0n]
              ],
              [sym("set!"), sym("nw"), [sym("-"), sym("nw"), sym("blk")]],
              [
                sym("while"),
                [sym(">"), sym("blk"), 0n],
                [
                  sym("let"),
                  [[sym("w"), sym("i64"), [sym("load"), sym("i64"), sym("c"), 0n]]],
                  [
                    sym("set!"),
                    sym("ln"),
                    [
                      sym("+"),
                      sym("ln"),
                      [
                        sym("+"),
                        [sym("and"), sym("w"), 71777214294589695n],
                        [sym("and"), [sym("shr"), sym("w"), 8n], 71777214294589695n]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("c"), [sym("ptr+"), sym("c"), 8n]],
                [sym("set!"), sym("blk"), [sym("-"), sym("blk"), 1n]]
              ],
              [
                sym("let"),
                [
                  [
                    sym("l2"),
                    sym("i64"),
                    [
                      sym("+"),
                      [sym("and"), sym("ln"), 281470681808895n],
                      [sym("and"), [sym("shr"), sym("ln"), 16n], 281470681808895n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("tot"),
                  [
                    sym("+"),
                    sym("tot"),
                    [sym("+"), [sym("and"), sym("l2"), 4294967295n], [sym("shr"), sym("l2"), 32n]]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("r"), sym("i64"), [sym("and"), sym("n"), 7n]]],
            [
              sym("while"),
              [sym(">"), sym("r"), 0n],
              [
                sym("set!"),
                sym("tot"),
                [sym("+"), sym("tot"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("c"), 0n]]]
              ],
              [sym("set!"), sym("c"), [sym("ptr+"), sym("c"), 1n]],
              [sym("set!"), sym("r"), [sym("-"), sym("r"), 1n]]
            ]
          ],
          [sym("ret"), sym("tot")]
        ]
      ],
      [
        sym("routine"),
        "rt_b_u8_vec_sum",
        [[sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_u8v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("ov"), sym("i64"), [sym("-"), sym("w"), 5n]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0n], 248n], 248n],
              [sym("progn"), [sym("call-void"), "rt_err_not_u8v", sym("w")], [sym("ret"), [null]]]
            ],
            [
              sym("let"),
              [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8n]]],
              [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), [sym("shr"), sym("n"), 3n], 1n]]
              ],
              [
                sym("ret"),
                [
                  sym("fix-word"),
                  [
                    sym("shl"),
                    [sym("call"), "rt_w1d_u8_sum_lanes", [sym("+"), [sym("val->i64"), sym("v")], 11n], sym("n")],
                    3n
                  ]
                ]
              ]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_u8_vec_find",
        [[sym("v"), sym("val")], [sym("bv"), sym("val")], [sym("start"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [
            [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
            [sym("wb"), sym("i64"), [sym("val->i64"), sym("bv")]],
            [sym("ws"), sym("i64"), [sym("val->i64"), sym("start")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("w"), 7n], 5n],
              [sym("!="), [sym("and"), sym("wb"), 7n], 0n],
              [sym("!="), [sym("and"), sym("ws"), 7n], 0n],
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
            ],
            [sym("tailcall"), "rt_w1d_u8_vec_find_full", sym("v"), sym("bv"), sym("start")]
          ],
          [
            sym("let"),
            [
              [sym("ov"), sym("i64"), [sym("-"), sym("w"), 5n]],
              [sym("target"), sym("i64"), [sym("sar"), sym("wb"), 3n]],
              [sym("si"), sym("i64"), [sym("sar"), sym("ws"), 3n]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0n], 248n], 248n],
                [sym("u>"), sym("target"), 255n]
              ],
              [sym("tailcall"), "rt_w1d_u8_vec_find_full", sym("v"), sym("bv"), sym("start")]
            ],
            [
              sym("let"),
              [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8n]]],
              [
                sym("if"),
                [sym("or"), [sym("<"), sym("si"), 0n], [sym(">"), sym("si"), sym("n")]],
                [sym("tailcall"), "rt_w1d_u8_vec_find_full", sym("v"), sym("bv"), sym("start")]
              ],
              [
                sym("tailcall"),
                "rt_w1d_find_byte_words",
                [sym("i64->ptr"), [sym("+"), sym("ov"), 16n]],
                sym("si"),
                sym("n"),
                sym("target")
              ]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_u8_vec_find_full",
        [[sym("v"), sym("val")], [sym("bv"), sym("val")], [sym("start"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("progn"), [sym("call-void"), "rt_err_not_u8v", sym("w")], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("ov"), sym("i64"), [sym("-"), sym("w"), 5n]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0n], 248n], 248n],
              [sym("progn"), [sym("call-void"), "rt_err_not_u8v", sym("w")], [sym("ret"), [null]]]
            ],
            [
              sym("let*"),
              [
                [sym("target"), sym("i64"), [sym("call"), "rt_w1d_val_to_u8", sym("bv")]],
                [sym("ws"), sym("i64"), [sym("val->i64"), sym("start")]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ws"), 7n], 0n],
                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
              ],
              [
                sym("let"),
                [
                  [
                    sym("n"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]], 8n]
                  ],
                  [sym("si"), sym("i64"), [sym("sar"), sym("ws"), 3n]]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<"), sym("si"), 0n], [sym(">"), sym("si"), sym("n")]],
                  [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                  [
                    sym("call-void"),
                    "rt_w1d_sb_charge",
                    [sym("+"), [sym("shr"), [sym("-"), sym("n"), sym("si")], 3n], 1n]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("idx"),
                      sym("i64"),
                      [
                        sym("call"),
                        "rt_w1d_find_byte_raw",
                        [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5n], 16n],
                        sym("n"),
                        sym("si"),
                        sym("target")
                      ]
                    ]
                  ],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), sym("idx"), 3n]]]
                ]
              ]
            ]
          ]
        ]
      ]
    ]
  );
}

/**
 * Returns Wave 1 Data raw byte-buffer routines for little-endian integer packing/patching,
 * word-at-a-time byte scanning, whitespace/atom skipping, and binary file output.
 */
export function xaAirRtW1dBytesRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_b_bytes_byte",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
          [
            sym("n"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("w"), 7n], 0n],
              [sym("sar"), sym("w"), 3n],
              [sym("call"), "rt_w1d_val_to_u64", sym("x")]
            ]
          ],
          [sym("b"), sym("i64"), [sym("and"), sym("n"), 255n]],
          [sym("tbl"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_byte_strs"]]]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), [sym("+"), sym("tbl"), [sym("*"), sym("b"), 24n]], 2n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_u32",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
          [
            sym("v"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("w"), 7n], 0n],
              [sym("sar"), sym("w"), 3n],
              [sym("call"), "rt_w1d_val_to_u64", sym("x")]
            ]
          ],
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 24n]],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, 6160n],
        [sym("store"), sym("i64"), sym("pp"), 8n, 4n],
        [sym("store"), sym("i64"), sym("pp"), 16n, [sym("and"), sym("v"), 4294967295n]],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 2n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_u64",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
          [
            sym("v"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("w"), 7n], 0n],
              [sym("sar"), sym("w"), 3n],
              [sym("call"), "rt_w1d_val_to_u64", sym("x")]
            ]
          ],
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32n]],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, 8208n],
        [sym("store"), sym("i64"), sym("pp"), 8n, 8n],
        [sym("store"), sym("i64"), sym("pp"), 16n, sym("v")],
        [sym("store"), sym("i64"), sym("pp"), 24n, 0n],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 2n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_concat",
      [[sym("lst"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_b_string_join", sym("lst"), [sym("data"), "rt_d_empty"]]
    ],
    [
      sym("routine"),
      "rt_b_bytes_u32_at",
      [[sym("s"), sym("val")], [sym("off"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wo"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("o"), 0n],
              [sym(">="), sym("o"), sym("slen")],
              [sym("<"), [sym("-"), sym("slen"), sym("o")], 4n]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [
              [
                sym("u"),
                sym("i64"),
                [
                  sym("zext"),
                  sym("i64"),
                  [
                    sym("load"),
                    sym("i32"),
                    [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2n], [sym("+"), 16n, sym("o")]]],
                    0n
                  ]
                ]
              ]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("u"), 3n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_u64_at",
      [[sym("s"), sym("val")], [sym("off"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wo"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("o"), 0n],
              [sym(">="), sym("o"), sym("slen")],
              [sym("<"), [sym("-"), sym("slen"), sym("o")], 8n]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [
              [
                sym("u"),
                sym("i64"),
                [
                  sym("load"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2n], [sym("+"), 16n, sym("o")]]],
                  0n
                ]
              ]
            ],
            [sym("tailcall"), "rt_w1d_u64_to_val", sym("u")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_i64_at",
      [[sym("s"), sym("val")], [sym("off"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wo"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("o"), 0n],
              [sym(">="), sym("o"), sym("slen")],
              [sym("<"), [sym("-"), sym("slen"), sym("o")], 8n]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [
              [
                sym("v"),
                sym("i64"),
                [
                  sym("load"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2n], [sym("+"), 16n, sym("o")]]],
                  0n
                ]
              ]
            ],
            [sym("tailcall"), "rt_w1d_i64_to_val", sym("v")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_patch_u32",
      [[sym("s"), sym("val")], [sym("off"), sym("val")], [sym("val_v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wo"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("o"), 0n],
              [sym(">="), sym("o"), sym("slen")],
              [sym(">"), [sym("+"), sym("o"), 4n], sym("slen")]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("slen"), 6n]]],
          [
            sym("let*"),
            [
              [sym("wv"), sym("i64"), [sym("val->i64"), sym("val_v")]],
              [
                sym("uv"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), [sym("and"), sym("wv"), 7n], 0n],
                  [sym("sar"), sym("wv"), 3n],
                  [sym("call"), "rt_w1d_val_to_u64", sym("val_v")]
                ]
              ],
              [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("slen")]],
              [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]],
              [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]]
            ],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
              [sym("i64->ptr"), [sym("+"), sym("os"), 16n]],
              sym("slen")
            ],
            [
              sym("store"),
              sym("i32"),
              [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16n], sym("o")]],
              0n,
              [sym("trunc"), sym("i32"), sym("uv")]
            ],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_find_byte_words",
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
            sym("if"),
            [
              sym("and"),
              [sym(">="), [sym("-"), sym("slen"), sym("start")], 64n],
              [
                sym("!="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                0n
              ]
            ],
            [sym("tailcall"), "rt_w1x_find_byte_avx", sym("sp"), sym("start"), sym("slen"), sym("target")]
          ],
          [sym("tailcall"), "rt_w1x_find_byte_sse", sym("sp"), sym("start"), sym("slen"), sym("target")]
        ],
        [
          sym("aarch64"),
          [
            sym("if"),
            [sym(">="), [sym("-"), sym("slen"), sym("start")], 16n],
            [sym("tailcall"), "rt_w1x_find_byte_sse", sym("sp"), sym("start"), sym("slen"), sym("target")]
          ],
          [
            sym("let*"),
            [
              [sym("pos"), sym("i64"), sym("start")],
              [sym("lim"), sym("i64"), [sym("-"), sym("slen"), 8n]],
              [sym("ones"), sym("i64"), 72340172838076673n],
              [sym("highs"), sym("i64"), -9187201950435737472n],
              [sym("pat"), sym("i64"), [sym("*"), sym("target"), sym("ones")]]
            ],
            [
              sym("while"),
              [sym("<="), sym("pos"), sym("lim")],
              [
                sym("let*"),
                [
                  [sym("x"), sym("i64"), [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("pos")], sym("pat")]],
                  [
                    sym("hz"),
                    sym("i64"),
                    [
                      sym("and"),
                      [sym("and"), [sym("-"), sym("x"), sym("ones")], [sym("xor"), sym("x"), -1n]],
                      sym("highs")
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("hz"), 0n],
                  [
                    sym("ret"),
                    [
                      sym("fix-word"),
                      [sym("shl"), [sym("+"), sym("pos"), [sym("shr"), [sym("ctz"), sym("hz")], 3n]], 3n]
                    ]
                  ]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8n]]
              ]
            ],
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
          sym("portable"),
          [
            sym("let*"),
            [
              [sym("pos"), sym("i64"), sym("start")],
              [sym("lim"), sym("i64"), [sym("-"), sym("slen"), 8n]],
              [sym("ones"), sym("i64"), 72340172838076673n],
              [sym("highs"), sym("i64"), -9187201950435737472n],
              [sym("pat"), sym("i64"), [sym("*"), sym("target"), sym("ones")]]
            ],
            [
              sym("while"),
              [sym("<="), sym("pos"), sym("lim")],
              [
                sym("let*"),
                [
                  [sym("x"), sym("i64"), [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("pos")], sym("pat")]],
                  [
                    sym("hz"),
                    sym("i64"),
                    [
                      sym("and"),
                      [sym("and"), [sym("-"), sym("x"), sym("ones")], [sym("xor"), sym("x"), -1n]],
                      sym("highs")
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("hz"), 0n],
                  [
                    sym("ret"),
                    [
                      sym("fix-word"),
                      [sym("shl"), [sym("+"), sym("pos"), [sym("shr"), [sym("ctz"), sym("hz")], 3n]], 3n]
                    ]
                  ]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8n]]
              ]
            ],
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
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_find_byte",
      [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("byte_v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wstart"), sym("i64"), [sym("val->i64"), sym("start")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("byte_v")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wstart"), 7n], 0n],
            [sym("<"), sym("wstart"), 0n],
            [sym("!="), [sym("and"), sym("wb"), 7n], 0n],
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
          ],
          [sym("tailcall"), "rt_w1d_bytes_find_byte_full", sym("s"), sym("start"), sym("byte_v")]
        ],
        [
          sym("let"),
          [
            [sym("pos"), sym("i64"), [sym("sar"), sym("wstart"), 3n]],
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ],
            [sym("target"), sym("i64"), [sym("and"), [sym("sar"), sym("wb"), 3n], 255n]]
          ],
          [sym("if"), [sym(">="), sym("pos"), sym("slen")], [sym("ret"), [sym("i64->val"), -8n]]],
          [
            sym("if"),
            [
              sym("=="),
              [
                sym("zext"),
                sym("i64"),
                [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ws")], [sym("+"), sym("pos"), 14n]]
              ],
              sym("target")
            ],
            [sym("ret"), sym("start")]
          ],
          [
            sym("tailcall"),
            "rt_w1d_find_byte_words",
            [sym("i64->ptr"), [sym("+"), sym("ws"), 14n]],
            [sym("+"), sym("pos"), 1n],
            sym("slen"),
            sym("target")
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_skip_ws",
      [[sym("s"), sym("val")], [sym("start"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wstart"), sym("i64"), [sym("val->i64"), sym("start")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wstart"), 7n], 0n],
            [sym("<"), sym("wstart"), 0n],
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
          ],
          [sym("tailcall"), "rt_w1d_bytes_skip_ws_full", sym("s"), sym("start")]
        ],
        [
          sym("let"),
          [
            [sym("pos"), sym("i64"), [sym("sar"), sym("wstart"), 3n]],
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym(">="), sym("pos"), sym("slen")],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
          ],
          [
            sym("if"),
            [
              sym("=="),
              [
                sym("zext"),
                sym("i64"),
                [
                  sym("load"),
                  sym("i8"),
                  [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_ws"]]],
                  [
                    sym("zext"),
                    sym("i64"),
                    [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ws")], [sym("+"), sym("pos"), 14n]]
                  ]
                ]
              ],
              0n
            ],
            [sym("ret"), sym("start")]
          ],
          [
            sym("tailcall"),
            "rt_w1d_skip_ws_rest",
            [sym("i64->ptr"), [sym("+"), sym("ws"), 14n]],
            [sym("+"), sym("pos"), 1n],
            sym("slen")
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_skip_ws_rest",
      [[sym("sp"), sym("ptr")], [sym("pos"), sym("i64")], [sym("slen"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("if"),
            [
              sym("and"),
              [sym(">="), [sym("-"), sym("slen"), sym("pos")], 32n],
              [
                sym("!="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                0n
              ]
            ],
            [sym("tailcall"), "rt_w1x_skip_ws_avx", sym("sp"), sym("pos"), sym("slen")]
          ]
        ],
        [
          sym("aarch64"),
          [
            sym("if"),
            [sym(">="), [sym("-"), sym("slen"), sym("pos")], 16n],
            [sym("tailcall"), "rt_w1x_skip_ws_avx", sym("sp"), sym("pos"), sym("slen")]
          ]
        ]
      ],
      [
        sym("let"),
        [
          [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_ws"]]]],
          [sym("lim8"), sym("i64"), [sym("-"), sym("slen"), 7n]],
          [sym("lim4"), sym("i64"), [sym("-"), sym("slen"), 3n]]
        ],
        [
          sym("while"),
          [
            sym("and"),
            [sym("<"), sym("pos"), sym("lim8")],
            [sym("=="), [sym("load"), sym("i64"), sym("sp"), sym("pos")], 2314885530818453536n]
          ],
          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8n]]
        ],
        [
          sym("while"),
          [sym("<"), sym("pos"), sym("lim4")],
          [
            sym("let"),
            [[sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
            [
              sym("if"),
              [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c0")]], 0n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("c1"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 1n]]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c1")]], 0n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 1n], 3n]]]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("c2"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 2n]]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c2")]], 0n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 2n], 3n]]]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("c3"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 3n]]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c3")]], 0n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 3n], 3n]]]
            ]
          ],
          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 4n]]
        ],
        [
          sym("while"),
          [sym("<"), sym("pos"), sym("slen")],
          [
            sym("let"),
            [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
            [
              sym("if"),
              [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c")]], 0n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
            ]
          ],
          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
        ],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_scan_atom",
      [[sym("s"), sym("val")], [sym("start"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wstart"), sym("i64"), [sym("val->i64"), sym("start")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wstart"), 7n], 0n],
            [sym("<"), sym("wstart"), 0n],
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
          ],
          [sym("tailcall"), "rt_w1d_bytes_scan_atom_full", sym("s"), sym("start")]
        ],
        [
          sym("let"),
          [
            [sym("pos"), sym("i64"), [sym("sar"), sym("wstart"), 3n]],
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym(">="), sym("pos"), sym("slen")],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
          ],
          [
            sym("tailcall"),
            "rt_w1d_scan_atom_rest",
            [sym("i64->ptr"), [sym("+"), sym("ws"), 14n]],
            sym("pos"),
            sym("slen")
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_scan_atom_rest",
      [[sym("sp"), sym("ptr")], [sym("pos"), sym("i64")], [sym("slen"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("if"),
            [
              sym("and"),
              [sym(">="), [sym("-"), sym("slen"), sym("pos")], 32n],
              [
                sym("!="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                0n
              ]
            ],
            [sym("tailcall"), "rt_w1x_scan_atom_avx", sym("sp"), sym("pos"), sym("slen")]
          ]
        ],
        [
          sym("aarch64"),
          [
            sym("if"),
            [sym(">="), [sym("-"), sym("slen"), sym("pos")], 16n],
            [sym("tailcall"), "rt_w1x_scan_atom_avx", sym("sp"), sym("pos"), sym("slen")]
          ]
        ]
      ],
      [
        sym("let"),
        [
          [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]],
          [sym("lim4"), sym("i64"), [sym("-"), sym("slen"), 3n]]
        ],
        [
          sym("while"),
          [sym("<"), sym("pos"), sym("lim4")],
          [
            sym("let"),
            [[sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
            [
              sym("if"),
              [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c0")]], 0n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("c1"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 1n]]]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c1")]], 0n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 1n], 3n]]]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("c2"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 2n]]]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c2")]], 0n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 2n], 3n]]]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("c3"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 3n]]]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c3")]], 0n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 3n], 3n]]]
            ]
          ],
          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 4n]]
        ],
        [
          sym("while"),
          [sym("<"), sym("pos"), sym("slen")],
          [
            sym("let"),
            [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
            [
              sym("if"),
              [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c")]], 0n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
            ]
          ],
          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
        ],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_bytes_find_byte_full",
      [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("byte_v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wstart"), sym("i64"), [sym("val->i64"), sym("start")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("byte_v")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wstart"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wb"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("pos"), sym("i64"), [sym("sar"), sym("wstart"), 3n]],
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ],
            [sym("target"), sym("i64"), [sym("and"), [sym("sar"), sym("wb"), 3n], 255n]]
          ],
          [sym("if"), [sym("<"), sym("pos"), 0n], [sym("set!"), sym("pos"), 0n]],
          [
            sym("if"),
            [sym(">="), sym("pos"), sym("slen")],
            [sym("progn"), [sym("call-void"), "rt_w1d_sb_charge", 1n], [sym("ret"), [sym("i64->val"), -8n]]]
          ],
          [
            sym("let"),
            [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2n], 16n]]]],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [
                sym("let*"),
                [
                  [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                  [
                    sym("f"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]], 0n]
                  ],
                  [sym("start_pos"), sym("i64"), sym("pos")],
                  [sym("lim"), sym("i64"), sym("slen")]
                ],
                [
                  sym("if"),
                  [sym("<="), sym("f"), 0n],
                  [sym("progn"), [sym("call-void"), "rt_w1d_sb_charge", 1n], [sym("ret"), [sym("i64->val"), -8n]]]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("<="), sym("f"), 1048576n],
                    [sym("<"), [sym("+"), sym("start_pos"), [sym("shl"), sym("f"), 6n]], sym("slen")]
                  ],
                  [sym("set!"), sym("lim"), [sym("+"), sym("start_pos"), [sym("shl"), sym("f"), 6n]]]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("pos"), sym("lim")],
                  [
                    sym("if"),
                    [
                      sym("=="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                      sym("target")
                    ],
                    [
                      sym("progn"),
                      [
                        sym("call-void"),
                        "rt_w1d_sb_charge",
                        [sym("+"), 1n, [sym("shr"), [sym("-"), sym("pos"), sym("start_pos")], 6n]]
                      ],
                      [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
                    ]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
                ],
                [
                  sym("if"),
                  [sym("<"), sym("lim"), sym("slen")],
                  [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("f"), 1n]],
                  [
                    sym("call-void"),
                    "rt_w1d_sb_charge",
                    [sym("+"), 1n, [sym("shr"), [sym("-"), sym("slen"), sym("start_pos")], 6n]]
                  ]
                ],
                [sym("ret"), [sym("i64->val"), -8n]]
              ]
            ],
            [
              sym("if"),
              [
                sym("=="),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                sym("target")
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
            ],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
            [sym("if"), [sym("=="), sym("pos"), sym("slen")], [sym("ret"), [sym("i64->val"), -8n]]],
            [
              sym("if"),
              [
                sym("=="),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                sym("target")
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
            ],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
            [
              sym("if"),
              [sym("<="), sym("pos"), [sym("-"), sym("slen"), 16n]],
              [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("pos"), sym("slen"), sym("target")]
            ],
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
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_bytes_skip_ws_full",
      [[sym("s"), sym("val")], [sym("start"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wstart"), sym("i64"), [sym("val->i64"), sym("start")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wstart"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("pos"), sym("i64"), [sym("sar"), sym("wstart"), 3n]],
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ]
          ],
          [sym("if"), [sym("<"), sym("pos"), 0n], [sym("set!"), sym("pos"), 0n]],
          [
            sym("if"),
            [sym(">="), sym("pos"), sym("slen")],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("call-void"), "rt_w1d_sb_charge", 1n]
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
            ]
          ],
          [
            sym("let"),
            [
              [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2n], 16n]]],
              [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_ws"]]]],
              [sym("lim8"), sym("i64"), [sym("-"), sym("slen"), 7n]],
              [sym("lim4"), sym("i64"), [sym("-"), sym("slen"), 3n]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [
                sym("let*"),
                [
                  [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                  [
                    sym("f"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]], 0n]
                  ],
                  [sym("start_pos"), sym("i64"), sym("pos")],
                  [sym("lim"), sym("i64"), sym("slen")]
                ],
                [
                  sym("if"),
                  [sym("<="), sym("f"), 0n],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_w1d_sb_charge", 1n],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("<="), sym("f"), 1048576n],
                    [sym("<"), [sym("+"), sym("start_pos"), [sym("shl"), sym("f"), 6n]], sym("slen")]
                  ],
                  [sym("set!"), sym("lim"), [sym("+"), sym("start_pos"), [sym("shl"), sym("f"), 6n]]]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("pos"), sym("lim")],
                  [
                    sym("let"),
                    [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                    [
                      sym("if"),
                      [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c")]], 0n],
                      [
                        sym("progn"),
                        [
                          sym("call-void"),
                          "rt_w1d_sb_charge",
                          [sym("+"), 1n, [sym("shr"), [sym("-"), sym("pos"), sym("start_pos")], 6n]]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
                ],
                [
                  sym("if"),
                  [sym("<"), sym("lim"), sym("slen")],
                  [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("f"), 1n]],
                  [
                    sym("call-void"),
                    "rt_w1d_sb_charge",
                    [sym("+"), 1n, [sym("shr"), [sym("-"), sym("slen"), sym("start_pos")], 6n]]
                  ]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
              ]
            ],
            [
              sym("if"),
              [
                sym("=="),
                [
                  sym("zext"),
                  sym("i64"),
                  [
                    sym("load"),
                    sym("i8"),
                    sym("lut"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                  ]
                ],
                0n
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
            ],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
            [
              sym("while"),
              [
                sym("and"),
                [sym("<"), sym("pos"), sym("lim8")],
                [
                  sym("=="),
                  [
                    sym("load"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2n], [sym("+"), 16n, sym("pos")]]],
                    0n
                  ],
                  2314885530818453536n
                ]
              ],
              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8n]]
            ],
            [
              sym("while"),
              [sym("<"), sym("pos"), sym("lim4")],
              [
                sym("let"),
                [[sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                [
                  sym("if"),
                  [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c0")]], 0n],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
                ]
              ],
              [
                sym("let"),
                [
                  [
                    sym("c1"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 1n]]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c1")]], 0n],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 1n], 3n]]]
                ]
              ],
              [
                sym("let"),
                [
                  [
                    sym("c2"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 2n]]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c2")]], 0n],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 2n], 3n]]]
                ]
              ],
              [
                sym("let"),
                [
                  [
                    sym("c3"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 3n]]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c3")]], 0n],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 3n], 3n]]]
                ]
              ],
              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 4n]]
            ],
            [
              sym("while"),
              [sym("<"), sym("pos"), sym("slen")],
              [
                sym("let"),
                [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                [
                  sym("if"),
                  [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c")]], 0n],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
                ]
              ],
              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_bytes_scan_atom_full",
      [[sym("s"), sym("val")], [sym("start"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wstart"), sym("i64"), [sym("val->i64"), sym("start")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wstart"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("pos"), sym("i64"), [sym("sar"), sym("wstart"), 3n]],
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ]
          ],
          [sym("if"), [sym("<"), sym("pos"), 0n], [sym("set!"), sym("pos"), 0n]],
          [
            sym("if"),
            [sym(">="), sym("pos"), sym("slen")],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1d_sb_charge", 1n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
            ]
          ],
          [
            sym("let"),
            [
              [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2n], 16n]]],
              [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [
                sym("let*"),
                [
                  [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                  [
                    sym("f"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]], 0n]
                  ],
                  [sym("start_pos"), sym("i64"), sym("pos")],
                  [sym("lim"), sym("i64"), sym("slen")]
                ],
                [
                  sym("if"),
                  [sym("<="), sym("f"), 0n],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_w1d_sb_charge", 1n],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("<="), sym("f"), 1048576n],
                    [sym("<"), [sym("+"), sym("start_pos"), [sym("shl"), sym("f"), 6n]], sym("slen")]
                  ],
                  [sym("set!"), sym("lim"), [sym("+"), sym("start_pos"), [sym("shl"), sym("f"), 6n]]]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("pos"), sym("lim")],
                  [
                    sym("let"),
                    [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                    [
                      sym("if"),
                      [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c")]], 0n],
                      [
                        sym("progn"),
                        [
                          sym("call-void"),
                          "rt_w1d_sb_charge",
                          [sym("+"), 1n, [sym("shr"), [sym("-"), sym("pos"), sym("start_pos")], 6n]]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
                ],
                [
                  sym("if"),
                  [sym("<"), sym("lim"), sym("slen")],
                  [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("f"), 1n]],
                  [
                    sym("call-void"),
                    "rt_w1d_sb_charge",
                    [sym("+"), 1n, [sym("shr"), [sym("-"), sym("slen"), sym("start_pos")], 6n]]
                  ]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
              ]
            ],
            [
              sym("let"),
              [[sym("lim4"), sym("i64"), [sym("-"), sym("slen"), 3n]]],
              [
                sym("while"),
                [sym("<"), sym("pos"), sym("lim4")],
                [
                  sym("let"),
                  [[sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                  [
                    sym("if"),
                    [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c0")]], 0n],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("c1"),
                      sym("i64"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 1n]]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c1")]], 0n],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 1n], 3n]]]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("c2"),
                      sym("i64"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 2n]]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c2")]], 0n],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 2n], 3n]]]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("c3"),
                      sym("i64"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 3n]]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c3")]], 0n],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 3n], 3n]]]
                  ]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 4n]]
              ],
              [
                sym("while"),
                [sym("<"), sym("pos"), sym("slen")],
                [
                  sym("let"),
                  [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                  [
                    sym("if"),
                    [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lut"), sym("c")]], 0n],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
                  ]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_write_file",
      [[sym("data_v"), sym("val")], [sym("path"), sym("val")], [sym("mode"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_sb_chk_cap", 4n],
      [
        sym("let"),
        [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
        [
          sym("let"),
          [
            [sym("wp"), sym("i64"), [sym("val->i64"), sym("path")]],
            [sym("wd"), sym("i64"), [sym("val->i64"), sym("data_v")]],
            [sym("wm"), sym("i64"), [sym("val->i64"), sym("mode")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wp"), 7n], 2n],
              [sym("!="), [sym("and"), sym("wd"), 7n], 2n]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("wm"), 7n], 0n],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [
                sym("plen"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 2n]], 8n]
              ],
              [sym("pbuf"), sym("i64"), [sym("+"), [sym("-"), sym("wp"), 2n], 16n]],
              [sym("i"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("plen")],
              [
                sym("if"),
                [
                  sym("=="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("pbuf")], sym("i")]],
                  0n
                ],
                [sym("progn"), [sym("call-void"), "rt_err_nul"], [sym("ret"), [null]]]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [
              sym("let*"),
              [
                [sym("m"), sym("i64"), [sym("and"), [sym("sar"), sym("wm"), 3n], 4095n]],
                [sym("oflags"), sym("i64"), [sym("if"), [sym("=="), sym("sb"), 2n], 526913n, 524865n]],
                [sym("fd"), sym("i64"), [sym("sys"), sym("openat"), -100n, sym("pbuf"), sym("oflags"), sym("m")]]
              ],
              [
                sym("if"),
                [sym("<"), sym("fd"), 0n],
                [sym("progn"), [sym("call-void"), "rt_err_io"], [sym("ret"), [null]]]
              ],
              [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]],
                  0n,
                  [sym("+"), sym("fd"), 1n]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("sb"), 2n],
                  [
                    sym("let*"),
                    [
                      [sym("st"), sym("ptr"), [sym("alloca"), 48n]],
                      [sym("src"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
                      [
                        sym("st_mode"),
                        sym("i64"),
                        [sym("if"), [sym("<"), sym("src"), 0n], 0n, [sym("load"), sym("i64"), sym("st"), 0n]]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("or"), [sym("<"), sym("src"), 0n], [sym("!="), [sym("and"), sym("st_mode"), 61440n], 32768n]],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                        [sym("sys-void"), sym("close"), sym("fd")],
                        [sym("call-void"), "rt_err_io"],
                        [sym("ret"), [null]]
                      ]
                    ]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [
                      sym("dlen"),
                      sym("i64"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wd"), 2n]], 8n]
                    ],
                    [sym("dbuf"), sym("i64"), [sym("+"), [sym("-"), sym("wd"), 2n], 16n]],
                    [sym("off"), sym("i64"), 0n]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("off"), sym("dlen")],
                    [
                      sym("let"),
                      [
                        [
                          sym("rc"),
                          sym("i64"),
                          [
                            sym("sys"),
                            sym("write"),
                            sym("fd"),
                            [sym("+"), sym("dbuf"), sym("off")],
                            [sym("-"), sym("dlen"), sym("off")]
                          ]
                        ]
                      ],
                      [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                      [
                        sym("if"),
                        [sym("<="), sym("rc"), 0n],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                          [sym("sys-void"), sym("close"), sym("fd")],
                          [sym("call-void"), "rt_err_io"],
                          [sym("ret"), [null]]
                        ]
                      ],
                      [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                    ]
                  ],
                  [sym("sys-void"), sym("fchmod"), sym("fd"), sym("m")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                  [sym("sys-void"), sym("close"), sym("fd")],
                  [sym("ret"), [sym("true")]]
                ]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Returns Wave 1 Data streaming SHA-256 (init, block compression, update, final) and HMAC-SHA256 routines. */
export function xaAirRtW1dCryptoRoutines(): unknown {
  return cons(
    xaAirRtW1dSha256BlockRoutine(),
    [
      [
        sym("routine"),
        "rt_w1d_sha256_block",
        [[sym("st"), sym("ptr")], [sym("blk"), sym("i64")]],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("if"),
          [
            sym("!="),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0n],
            0n
          ],
          [sym("tailcall"), "rt_sha256_blocks_shani", sym("st"), sym("blk"), 1n],
          [sym("tailcall"), "rt_w1d_sha256_block_scalar", sym("st"), sym("blk")]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_sha_init",
        [[sym("st"), sym("ptr")]],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [sym("memcpy"), sym("st"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]]], 32n],
        [sym("store"), sym("i64"), sym("st"), 32n, 0n]
      ],
      [
        sym("routine"),
        "rt_w1d_sha_update",
        [[sym("st"), sym("ptr")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("let*"),
          [
            [sym("tot0"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 32n]],
            [sym("fill"), sym("i64"), [sym("and"), sym("tot0"), 63n]],
            [sym("pos"), sym("i64"), 0n],
            [sym("sbuf"), sym("i64"), [sym("+"), [sym("ptr->i64"), sym("st")], 40n]]
          ],
          [sym("store"), sym("i64"), sym("st"), 32n, [sym("+"), sym("tot0"), sym("n")]],
          [
            sym("if"),
            [sym("and"), [sym(">"), sym("fill"), 0n], [sym(">="), [sym("+"), sym("fill"), sym("n")], 64n]],
            [
              sym("let"),
              [[sym("need"), sym("i64"), [sym("-"), 64n, sym("fill")]]],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("sbuf"), sym("fill")]],
                [sym("i64->ptr"), sym("buf")],
                sym("need")
              ],
              [sym("call-void"), "rt_w1d_sha256_block", sym("st"), sym("sbuf")],
              [sym("set!"), sym("pos"), sym("need")],
              [sym("set!"), sym("fill"), 0n]
            ]
          ],
          [
            sym("if"),
            [sym(">"), sym("n"), sym("pos")],
            [
              sym("let"),
              [[sym("rem_b"), sym("i64"), [sym("shr"), [sym("-"), sym("n"), sym("pos")], 6n]]],
              [
                sym("if"),
                [sym(">"), sym("rem_b"), 0n],
                [
                  sym("let"),
                  [[sym("end_p"), sym("i64"), [sym("+"), sym("pos"), [sym("shl"), sym("rem_b"), 6n]]]],
                  [
                    sym("if"),
                    [
                      sym("!="),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0n],
                      0n
                    ],
                    [
                      sym("progn"),
                      [
                        sym("call-void"),
                        "rt_sha256_blocks_shani",
                        sym("st"),
                        [sym("+"), sym("buf"), sym("pos")],
                        sym("rem_b")
                      ],
                      [sym("set!"), sym("pos"), sym("end_p")]
                    ],
                    [
                      sym("while"),
                      [sym("<"), sym("pos"), sym("end_p")],
                      [sym("call-void"), "rt_w1d_sha256_block_scalar", sym("st"), [sym("+"), sym("buf"), sym("pos")]],
                      [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 64n]]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("rem"), sym("i64"), [sym("-"), sym("n"), sym("pos")]]],
            [
              sym("if"),
              [sym(">"), sym("rem"), 0n],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("sbuf"), sym("fill")]],
                [sym("i64->ptr"), [sym("+"), sym("buf"), sym("pos")]],
                sym("rem")
              ]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_sha_final",
        [[sym("st"), sym("ptr")], [sym("out32"), sym("i64")]],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("let*"),
          [
            [sym("tot"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 32n]],
            [sym("fill"), sym("i64"), [sym("and"), sym("tot"), 63n]],
            [sym("sbuf"), sym("i64"), [sym("+"), [sym("ptr->i64"), sym("st")], 40n]],
            [sym("sptr"), sym("ptr"), [sym("i64->ptr"), sym("sbuf")]]
          ],
          [sym("store"), sym("i8"), sym("sptr"), sym("fill"), [sym("trunc"), sym("i8"), 128n]],
          [sym("set!"), sym("fill"), [sym("+"), sym("fill"), 1n]],
          [
            sym("if"),
            [sym(">"), sym("fill"), 56n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("<"), sym("fill"), 64n],
                [
                  sym("memset"),
                  [sym("i64->ptr"), [sym("+"), sym("sbuf"), sym("fill")]],
                  [sym("trunc"), sym("i8"), 0n],
                  [sym("-"), 64n, sym("fill")]
                ]
              ],
              [sym("call-void"), "rt_w1d_sha256_block", sym("st"), sym("sbuf")],
              [sym("set!"), sym("fill"), 0n]
            ]
          ],
          [
            sym("if"),
            [sym("<"), sym("fill"), 56n],
            [
              sym("memset"),
              [sym("i64->ptr"), [sym("+"), sym("sbuf"), sym("fill")]],
              [sym("trunc"), sym("i8"), 0n],
              [sym("-"), 56n, sym("fill")]
            ]
          ],
          [
            sym("let"),
            [[sym("bits"), sym("i64"), [sym("shl"), sym("tot"), 3n]]],
            [
              sym("store"),
              sym("i32"),
              sym("sptr"),
              56n,
              [sym("bswap32"), [sym("trunc"), sym("i32"), [sym("shr"), sym("bits"), 32n]]]
            ],
            [
              sym("store"),
              sym("i32"),
              sym("sptr"),
              60n,
              [sym("bswap32"), [sym("trunc"), sym("i32"), sym("bits")]]
            ]
          ],
          [sym("call-void"), "rt_w1d_sha256_block", sym("st"), sym("sbuf")],
          [
            sym("let"),
            [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("out32")]], [sym("j"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("j"), 8n],
              [
                sym("storex"),
                sym("i32"),
                sym("op"),
                sym("j"),
                4n,
                0n,
                [sym("bswap32"), [sym("loadx"), sym("i32"), sym("st"), sym("j"), 4n, 0n]]
              ],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_sha256_raw",
        [[sym("msg_ptr"), sym("i64")], [sym("mlen"), sym("i64")], [sym("out32_ptr"), sym("i64")]],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("st"), sym("ptr"), [sym("alloca"), 112n]]],
          [sym("call-void"), "rt_w1d_sha_init", sym("st")],
          [
            sym("if"),
            [sym(">"), sym("mlen"), 0n],
            [sym("call-void"), "rt_w1d_sha_update", sym("st"), sym("msg_ptr"), sym("mlen")]
          ],
          [sym("call-void"), "rt_w1d_sha_final", sym("st"), sym("out32_ptr")]
        ]
      ],
      [
        sym("routine"),
        "rt_b_sha256",
        [[sym("s"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
            [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [
              [
                sym("slen0"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("slen0"), 6n]]]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 32n]],
              [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]],
              [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8n]],
              [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]
            ],
            [
              sym("call-void"),
              "rt_sha256_raw",
              [sym("+"), sym("os"), 16n],
              sym("slen"),
              [sym("+"), sym("oo"), 16n]
            ],
            [sym("ret"), sym("out")]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_hmac_sha256_raw",
        [
          [sym("kp"), sym("i64")],
          [sym("klen"), sym("i64")],
          [sym("mp"), sym("i64")],
          [sym("mlen"), sym("i64")],
          [sym("outp"), sym("i64")]
        ],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("let*"),
          [
            [sym("scratch"), sym("ptr"), [sym("alloca"), 160n]],
            [sym("st"), sym("ptr"), sym("scratch")],
            [sym("blk"), sym("ptr"), [sym("ptr+"), sym("scratch"), 32n]],
            [sym("opad"), sym("ptr"), [sym("ptr+"), sym("scratch"), 96n]],
            [sym("h0p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]]]]
          ],
          [
            sym("if"),
            [sym(">"), sym("klen"), 64n],
            [
              sym("progn"),
              [sym("call-void"), "rt_sha256_raw", sym("kp"), sym("klen"), [sym("ptr->i64"), sym("blk")]],
              [sym("store"), sym("i64"), sym("blk"), 32n, 0n],
              [sym("store"), sym("i64"), sym("blk"), 40n, 0n],
              [sym("store"), sym("i64"), sym("blk"), 48n, 0n],
              [sym("store"), sym("i64"), sym("blk"), 56n, 0n]
            ],
            [
              sym("let"),
              [[sym("kptr"), sym("ptr"), [sym("i64->ptr"), sym("kp")]], [sym("i"), sym("i64"), 0n]],
              [
                sym("if"),
                [sym(">"), sym("klen"), 0n],
                [
                  sym("progn"),
                  [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("i"), 8n], sym("klen")],
                    [sym("store"), sym("i64"), sym("blk"), sym("i"), [sym("load"), sym("i64"), sym("kptr"), sym("i")]],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), sym("klen")],
                    [sym("store"), sym("i8"), sym("blk"), sym("i"), [sym("load"), sym("i8"), sym("kptr"), sym("i")]],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ]
                ]
              ],
              [
                sym("while"),
                [sym("and"), [sym("<"), sym("i"), 64n], [sym("!="), [sym("and"), sym("i"), 7n], 0n]],
                [sym("store"), sym("i8"), sym("blk"), sym("i"), [sym("trunc"), sym("i8"), 0n]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), 64n],
                [sym("store"), sym("i64"), sym("blk"), sym("i"), 0n],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), 8n],
              [
                sym("let"),
                [[sym("kw"), sym("i64"), [sym("loadx"), sym("i64"), sym("blk"), sym("i"), 8n, 0n]]],
                [
                  sym("storex"),
                  sym("i64"),
                  sym("blk"),
                  sym("i"),
                  8n,
                  0n,
                  [sym("xor"), sym("kw"), 3906369333256140342n]
                ],
                [
                  sym("storex"),
                  sym("i64"),
                  sym("opad"),
                  sym("i"),
                  8n,
                  0n,
                  [sym("xor"), sym("kw"), 6655295901103053916n]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("store"), sym("i64"), sym("st"), 0n, [sym("load"), sym("i64"), sym("h0p"), 0n]],
          [sym("store"), sym("i64"), sym("st"), 8n, [sym("load"), sym("i64"), sym("h0p"), 8n]],
          [sym("store"), sym("i64"), sym("st"), 16n, [sym("load"), sym("i64"), sym("h0p"), 16n]],
          [sym("store"), sym("i64"), sym("st"), 24n, [sym("load"), sym("i64"), sym("h0p"), 24n]],
          [sym("call-void"), "rt_w1d_sha256_block", sym("st"), [sym("ptr->i64"), sym("blk")]],
          [
            sym("let"),
            [[sym("pos"), sym("i64"), 0n]],
            [
              sym("if"),
              [sym(">="), sym("mlen"), 64n],
              [
                sym("let"),
                [[sym("nblks"), sym("i64"), [sym("shr"), sym("mlen"), 6n]]],
                [
                  sym("if"),
                  [
                    sym("!="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0n],
                    0n
                  ],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_sha256_blocks_shani", sym("st"), sym("mp"), sym("nblks")],
                    [sym("set!"), sym("pos"), [sym("shl"), sym("nblks"), 6n]]
                  ],
                  [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("pos"), 64n], sym("mlen")],
                    [sym("call-void"), "rt_w1d_sha256_block_scalar", sym("st"), [sym("+"), sym("mp"), sym("pos")]],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 64n]]
                  ]
                ]
              ]
            ],
            [
              sym("let"),
              [
                [sym("rem"), sym("i64"), [sym("-"), sym("mlen"), sym("pos")]],
                [sym("mptr"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("mp"), sym("pos")]]],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [sym(">"), sym("rem"), 0n],
                [
                  sym("progn"),
                  [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("i"), 8n], sym("rem")],
                    [sym("store"), sym("i64"), sym("blk"), sym("i"), [sym("load"), sym("i64"), sym("mptr"), sym("i")]],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), sym("rem")],
                    [sym("store"), sym("i8"), sym("blk"), sym("i"), [sym("load"), sym("i8"), sym("mptr"), sym("i")]],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ]
                ]
              ],
              [sym("store"), sym("i8"), sym("blk"), sym("rem"), [sym("trunc"), sym("i8"), 128n]],
              [sym("set!"), sym("i"), [sym("+"), sym("rem"), 1n]],
              [
                sym("if"),
                [sym(">="), sym("rem"), 56n],
                [
                  sym("progn"),
                  [
                    sym("while"),
                    [sym("and"), [sym("<"), sym("i"), 64n], [sym("!="), [sym("and"), sym("i"), 7n], 0n]],
                    [sym("store"), sym("i8"), sym("blk"), sym("i"), [sym("trunc"), sym("i8"), 0n]],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), 64n],
                    [sym("store"), sym("i64"), sym("blk"), sym("i"), 0n],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
                  ],
                  [sym("call-void"), "rt_w1d_sha256_block", sym("st"), [sym("ptr->i64"), sym("blk")]],
                  [sym("store"), sym("i64"), sym("blk"), 0n, 0n],
                  [sym("store"), sym("i64"), sym("blk"), 8n, 0n],
                  [sym("store"), sym("i64"), sym("blk"), 16n, 0n],
                  [sym("store"), sym("i64"), sym("blk"), 24n, 0n],
                  [sym("store"), sym("i64"), sym("blk"), 32n, 0n],
                  [sym("store"), sym("i64"), sym("blk"), 40n, 0n],
                  [sym("store"), sym("i64"), sym("blk"), 48n, 0n]
                ],
                [
                  sym("progn"),
                  [
                    sym("while"),
                    [sym("and"), [sym("<"), sym("i"), 56n], [sym("!="), [sym("and"), sym("i"), 7n], 0n]],
                    [sym("store"), sym("i8"), sym("blk"), sym("i"), [sym("trunc"), sym("i8"), 0n]],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), 56n],
                    [sym("store"), sym("i64"), sym("blk"), sym("i"), 0n],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("bits"), sym("i64"), [sym("shl"), [sym("+"), 64n, sym("mlen")], 3n]]],
                [
                  sym("store"),
                  sym("i32"),
                  sym("blk"),
                  56n,
                  [sym("bswap32"), [sym("trunc"), sym("i32"), [sym("shr"), sym("bits"), 32n]]]
                ],
                [
                  sym("store"),
                  sym("i32"),
                  sym("blk"),
                  60n,
                  [sym("bswap32"), [sym("trunc"), sym("i32"), sym("bits")]]
                ]
              ],
              [sym("call-void"), "rt_w1d_sha256_block", sym("st"), [sym("ptr->i64"), sym("blk")]]
            ]
          ],
          [
            sym("let"),
            [[sym("j"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("j"), 8n],
              [
                sym("storex"),
                sym("i32"),
                sym("blk"),
                sym("j"),
                4n,
                0n,
                [sym("bswap32"), [sym("loadx"), sym("i32"), sym("st"), sym("j"), 4n, 0n]]
              ],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
            ]
          ],
          [sym("store"), sym("i64"), sym("blk"), 32n, 128n],
          [sym("store"), sym("i64"), sym("blk"), 40n, 0n],
          [sym("store"), sym("i64"), sym("blk"), 48n, 0n],
          [sym("store"), sym("i64"), sym("blk"), 56n, 844424930131968n],
          [sym("store"), sym("i64"), sym("st"), 0n, [sym("load"), sym("i64"), sym("h0p"), 0n]],
          [sym("store"), sym("i64"), sym("st"), 8n, [sym("load"), sym("i64"), sym("h0p"), 8n]],
          [sym("store"), sym("i64"), sym("st"), 16n, [sym("load"), sym("i64"), sym("h0p"), 16n]],
          [sym("store"), sym("i64"), sym("st"), 24n, [sym("load"), sym("i64"), sym("h0p"), 24n]],
          [sym("call-void"), "rt_w1d_sha256_block", sym("st"), [sym("ptr->i64"), sym("opad")]],
          [sym("call-void"), "rt_w1d_sha256_block", sym("st"), [sym("ptr->i64"), sym("blk")]],
          [
            sym("let"),
            [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("outp")]], [sym("j"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("j"), 8n],
              [
                sym("storex"),
                sym("i32"),
                sym("op"),
                sym("j"),
                4n,
                0n,
                [sym("bswap32"), [sym("loadx"), sym("i32"), sym("st"), sym("j"), 4n, 0n]]
              ],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_b_hmac_sha256",
        [[sym("key"), sym("val")], [sym("msg"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [
            [sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]],
            [sym("wm"), sym("i64"), [sym("val->i64"), sym("msg")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wk"), 7n], 2n],
              [sym("!="), [sym("and"), sym("wm"), 7n], 2n]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [
                sym("klen0"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wk"), 2n]], 8n]
              ],
              [
                sym("mlen0"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wm"), 2n]], 8n]
              ],
              [sym("kcost"), sym("i64"), [sym("if"), [sym(">"), sym("klen0"), 64n], sym("klen0"), 0n]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [
                sym("call-void"),
                "rt_w1d_sb_charge",
                [sym("+"), 2n, [sym("shr"), [sym("+"), sym("kcost"), sym("mlen0")], 6n]]
              ]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 32n]],
              [sym("ok"), sym("i64"), [sym("-"), [sym("val->i64"), sym("key")], 2n]],
              [sym("klen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ok")], 8n]],
              [sym("om"), sym("i64"), [sym("-"), [sym("val->i64"), sym("msg")], 2n]],
              [sym("mlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("om")], 8n]],
              [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]
            ],
            [
              sym("call-void"),
              "rt_hmac_sha256_raw",
              [sym("+"), sym("ok"), 16n],
              sym("klen"),
              [sym("+"), sym("om"), 16n],
              sym("mlen"),
              [sym("+"), sym("oo"), 16n]
            ],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ]
  );
}

/**
 * Returns Wave 1 Data upgraded polymorphic routines (equal, len, at, put, format-sexp, str, sym)
 * that override M4a core stubs to handle maps, slices, packed vectors, and BigInts.
 */
export function xaAirRtW1dPolyRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_eq_bytes",
      [[sym("b1"), sym("i64")], [sym("b2"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("b1"), sym("b2")], [sym("ret"), 1n]],
      [
        sym("if"),
        [sym(">"), sym("n"), 64n],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("call-void"), "rt_w1d_sb_charge", [sym("shr"), sym("n"), 6n]]
        ]
      ],
      [
        sym("let"),
        [
          [sym("p1"), sym("ptr"), [sym("i64->ptr"), sym("b1")]],
          [sym("p2"), sym("ptr"), [sym("i64->ptr"), sym("b2")]],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<="), [sym("+"), sym("i"), 8n], sym("n")],
          [
            sym("if"),
            [
              sym("!="),
              [sym("load"), sym("i64"), sym("p1"), sym("i")],
              [sym("load"), sym("i64"), sym("p2"), sym("i")]
            ],
            [sym("ret"), 0n]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("if"),
            [
              sym("!="),
              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p1"), sym("i")]],
              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p2"), sym("i")]]
            ],
            [sym("ret"), 0n]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_eq_cross_struct",
      [[sym("rs"), sym("val")], [sym("bv"), sym("val")], [sym("is_i64"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("rp_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("rs")], 5n]],
          [sym("bp_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bv")], 5n]],
          [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rp_i")], 0n]],
          [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 8n], 3n]],
          [sym("bn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp_i")], 8n]]
        ],
        [sym("if"), [sym("!="), sym("n"), sym("bn")], [sym("ret"), 0n]],
        [sym("if"), [sym("<="), sym("n"), 0n], [sym("ret"), 1n]],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("n"), 1n]]
        ],
        [
          sym("let"),
          [
            [sym("s0"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("rp_i")], 8n]],
            [sym("v0"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("bp_i")], 0n, 8n, 16n]]
          ],
          [sym("if"), [sym("=="), [sym("call"), "rt_equal_bool", sym("s0"), sym("v0")], 0n], [sym("ret"), 0n]]
        ],
        [
          sym("let"),
          [[sym("i"), sym("i64"), 1n]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("n")],
            [
              sym("let*"),
              [
                [sym("rp_c"), sym("i64"), [sym("-"), [sym("val->i64"), sym("rs")], 5n]],
                [sym("bp_c"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bv")], 5n]],
                [
                  sym("vel"),
                  sym("val"),
                  [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("bp_c")], sym("i"), 8n, 16n]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("is_i64"), 0n],
                [
                  sym("let"),
                  [
                    [
                      sym("rw"),
                      sym("i64"),
                      [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("rp_c")], sym("i"), 8n, 8n]
                    ],
                    [sym("vw"), sym("i64"), [sym("val->i64"), sym("vel")]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("vw"), 7n], 0n],
                    [sym("if"), [sym("!="), sym("rw"), [sym("sar"), sym("vw"), 3n]], [sym("ret"), 0n]],
                    [
                      sym("if"),
                      [sym("=="), [sym("and"), sym("vw"), 7n], 6n],
                      [
                        sym("let*"),
                        [
                          [sym("qp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("vw"), 6n]]],
                          [sym("sn"), sym("i64"), [sym("load"), sym("i64"), sym("qp"), 8n]],
                          [sym("nl"), sym("i64"), [sym("load"), sym("i64"), sym("qp"), 16n]]
                        ],
                        [sym("if"), [sym("u>"), sym("nl"), 2n], [sym("ret"), 0n]],
                        [
                          sym("let"),
                          [
                            [
                              sym("mg"),
                              sym("i64"),
                              [
                                sym("if"),
                                [sym(">"), sym("nl"), 0n],
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("qp"), 24n]],
                                0n
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym(">"), sym("nl"), 1n],
                            [
                              sym("set!"),
                              sym("mg"),
                              [
                                sym("or"),
                                sym("mg"),
                                [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("qp"), 28n]], 32n]
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym(">="), sym("sn"), 0n],
                            [
                              sym("if"),
                              [sym("or"), [sym("<"), sym("mg"), 0n], [sym("!="), sym("rw"), sym("mg")]],
                              [sym("ret"), 0n]
                            ],
                            [
                              sym("if"),
                              [
                                sym("or"),
                                [sym("u>"), sym("mg"), -9223372036854775808n],
                                [sym("!="), sym("rw"), [sym("-"), 0n, sym("mg")]]
                              ],
                              [sym("ret"), 0n]
                            ]
                          ]
                        ]
                      ],
                      [sym("ret"), 0n]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("rf"),
                      sym("f64"),
                      [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("rp_c")], sym("i"), 8n, 8n]
                    ],
                    [sym("vw"), sym("i64"), [sym("val->i64"), sym("vel")]]
                  ],
                  [sym("if"), [sym("!="), [sym("and"), sym("vw"), 7n], 5n], [sym("ret"), 0n]],
                  [
                    sym("let"),
                    [[sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("vw"), 5n]]]],
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("vp"), 0n], 248n], 216n],
                      [sym("ret"), 0n]
                    ],
                    [
                      sym("if"),
                      [sym("not"), [sym("f=="), sym("rf"), [sym("load"), sym("f64"), sym("vp"), 8n]]],
                      [sym("ret"), 0n]
                    ]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_eq_ieee_obj",
      [[sym("w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("sub"),
            sym("i64"),
            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
          ]
        ],
        [
          sym("ret"),
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), sym("sub"), 216n],
              [sym("=="), sym("sub"), 56n],
              [sym("=="), sym("sub"), 88n],
              [sym("=="), sym("sub"), 120n]
            ],
            1n,
            0n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_eq_self_kind",
      [[sym("w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]],
        [sym("if"), [sym("=="), sym("tg"), 1n], [sym("ret"), 2n]],
        [sym("if"), [sym("!="), sym("tg"), 5n], [sym("ret"), 0n]],
        [
          sym("let"),
          [
            [
              sym("sub"),
              sym("i64"),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("sub"), 104n], [sym("=="), sym("sub"), 168n]],
            [sym("ret"), 2n]
          ],
          [sym("tailcall"), "rt_w1d_eq_ieee_obj", sym("w")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_key_eq",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("wa"), sym("wb")],
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_w1d_eq_self_kind", sym("wa")], 0n],
            [sym("ret"), 1n],
            [sym("tailcall"), "rt_equal_bool", sym("a"), sym("b")]
          ]
        ],
        [
          sym("let"),
          [[sym("ta"), sym("i64"), [sym("and"), sym("wa"), 7n]]],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), sym("ta"), [sym("and"), sym("wb"), 7n]],
              [sym("=="), sym("ta"), 0n],
              [sym("=="), sym("ta"), 3n],
              [sym("=="), sym("ta"), 7n]
            ],
            [sym("ret"), 0n]
          ],
          [sym("tailcall"), "rt_equal_bool", sym("a"), sym("b")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_nan_cand",
      [[sym("w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]],
        [sym("if"), [sym("=="), sym("tg"), 1n], [sym("ret"), 1n]],
        [sym("if"), [sym("!="), sym("tg"), 5n], [sym("ret"), 0n]],
        [
          sym("let*"),
          [
            [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]],
            [sym("sub"), sym("i64"), [sym("and"), [sym("load"), sym("i64"), sym("op"), 0n], 248n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("sub"), 216n],
            [
              sym("let"),
              [[sym("fv"), sym("f64"), [sym("load"), sym("f64"), sym("op"), 8n]]],
              [sym("ret"), [sym("if"), [sym("f-ord"), sym("fv"), sym("fv")], 0n, 2n]]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), sym("sub"), 56n],
              [sym("=="), sym("sub"), 88n],
              [sym("=="), sym("sub"), 104n],
              [sym("=="), sym("sub"), 120n],
              [sym("=="), sym("sub"), 168n],
              [sym("=="), sym("sub"), 232n]
            ],
            [sym("ret"), 1n]
          ],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sb_try_charge",
      [[sym("tc"), sym("i64")], [sym("cost"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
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
              [sym("ret"), 0n]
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
      ],
      [sym("ret"), 1n]
    ],
    [
      sym("routine"),
      "rt_w1d_has_nan_mmap",
      [[sym("tc"), sym("i64")], [sym("nbytes"), sym("i64")], [sym("other_bytes"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("sb"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("sb"), 2n],
          [
            sym("let*"),
            [
              [sym("total"), sym("i64"), [sym("+"), sym("nbytes"), sym("other_bytes")]],
              [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
              [
                sym("sbhp"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n]
              ],
              [
                sym("used"),
                sym("i64"),
                [sym("if"), [sym("u>"), sym("cur_hp"), sym("sbhp")], [sym("-"), sym("cur_hp"), sym("sbhp")], 0n]
              ],
              [
                sym("mlft"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
              ]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("u>"), sym("total"), 67108864n],
                [sym("u>"), sym("used"), sym("mlft")],
                [sym("u>"), sym("total"), [sym("-"), sym("mlft"), sym("used")]]
              ],
              [sym("ret"), 0n, 3n]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("nbytes"), 3n, 34n, -1n, 0n]]],
          [
            sym("if"),
            [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
            [sym("ret"), 0n, [sym("if"), [sym("=="), sym("sb"), 2n], 3n, 4n]]
          ],
          [sym("ret"), sym("m"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_has_nan_v_grow",
      [
        [sym("tc"), sym("i64")],
        [sym("v_ptr"), sym("i64")],
        [sym("v_cap"), sym("i64")],
        [sym("other_bytes"), sym("i64")]
      ],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("u>="), sym("v_cap"), 67108864n],
        [
          sym("ret"),
          0n,
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n], 2n],
            3n,
            4n
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [
            sym("ncap"),
            sym("i64"),
            [sym("if"), [sym("=="), sym("v_cap"), 64n], 512n, [sym("shl"), sym("v_cap"), 1n]]
          ],
          [sym("nbytes"), sym("i64"), [sym("shl"), sym("ncap"), 3n]],
          [
            sym("old_b"),
            sym("i64"),
            [sym("if"), [sym("=="), sym("v_cap"), 64n], 0n, [sym("shl"), sym("v_cap"), 3n]]
          ]
        ],
        [
          sym("let-mv"),
          [[sym("nv"), sym("i64")], [sym("err"), sym("i64")]],
          [
            sym("call"),
            "rt_w1d_has_nan_mmap",
            sym("tc"),
            sym("nbytes"),
            [sym("+"), sym("other_bytes"), sym("old_b")]
          ],
          [sym("if"), [sym("!="), sym("err"), 0n], [sym("ret"), 0n, sym("err")]],
          [
            sym("let"),
            [[sym("nmask"), sym("i64"), [sym("-"), sym("ncap"), 1n]], [sym("ri"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("ri"), sym("v_cap")],
              [
                sym("let"),
                [
                  [
                    sym("ek"),
                    sym("i64"),
                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("v_ptr")], sym("ri"), 8n, 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("ek"), 0n],
                  [
                    sym("let*"),
                    [
                      [sym("rk"), sym("i64"), [sym("shr"), sym("ek"), 3n]],
                      [
                        sym("rj"),
                        sym("i64"),
                        [
                          sym("and"),
                          [sym("*"), [sym("xor"), sym("rk"), [sym("shr"), sym("rk"), 30n]], -7046029254386353131n],
                          sym("nmask")
                        ]
                      ]
                    ],
                    [
                      sym("while"),
                      [sym("!="), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("nv")], sym("rj"), 8n, 0n], 0n],
                      [sym("set!"), sym("rj"), [sym("and"), [sym("+"), sym("rj"), 1n], sym("nmask")]]
                    ],
                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("nv")], sym("rj"), 8n, 0n, sym("ek")]
                  ]
                ]
              ],
              [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1n]]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("v_cap"), 64n],
            [sym("sys-void"), sym("munmap"), sym("v_ptr"), [sym("shl"), sym("v_cap"), 3n]]
          ],
          [sym("ret"), sym("nv"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_has_nan_s_grow",
      [
        [sym("tc"), sym("i64")],
        [sym("s_ptr"), sym("i64")],
        [sym("s_cap"), sym("i64")],
        [sym("s_len"), sym("i64")],
        [sym("other_bytes"), sym("i64")]
      ],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("u>="), sym("s_cap"), 67108864n],
        [
          sym("ret"),
          0n,
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n], 2n],
            3n,
            4n
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [
            sym("ncap"),
            sym("i64"),
            [sym("if"), [sym("=="), sym("s_cap"), 64n], 512n, [sym("shl"), sym("s_cap"), 1n]]
          ],
          [sym("nbytes"), sym("i64"), [sym("shl"), sym("ncap"), 3n]],
          [
            sym("old_b"),
            sym("i64"),
            [sym("if"), [sym("=="), sym("s_cap"), 64n], 0n, [sym("shl"), sym("s_cap"), 3n]]
          ]
        ],
        [
          sym("let-mv"),
          [[sym("ns"), sym("i64")], [sym("err"), sym("i64")]],
          [
            sym("call"),
            "rt_w1d_has_nan_mmap",
            sym("tc"),
            sym("nbytes"),
            [sym("+"), sym("other_bytes"), sym("old_b")]
          ],
          [sym("if"), [sym("!="), sym("err"), 0n], [sym("ret"), 0n, sym("err")]],
          [
            sym("memcpy"),
            [sym("i64->ptr"), sym("ns")],
            [sym("i64->ptr"), sym("s_ptr")],
            [sym("shl"), sym("s_len"), 3n]
          ],
          [
            sym("if"),
            [sym("!="), sym("s_cap"), 64n],
            [sym("sys-void"), sym("munmap"), sym("s_ptr"), [sym("shl"), sym("s_cap"), 3n]]
          ],
          [sym("ret"), sym("ns"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_has_nan",
      [[sym("root_w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("slim"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 504n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("slim"), 0n], [sym("u<="), [sym("fp-get")], sym("slim")]],
          [sym("progn"), [sym("call-void"), "rt_sb_stack_err"], [sym("ret"), 0n]]
        ],
        [
          sym("let*"),
          [
            [sym("v_ptr"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512n]]],
            [sym("s_ptr"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512n]]],
            [sym("v_cap"), sym("i64"), 64n],
            [sym("v_len"), sym("i64"), 0n],
            [sym("s_cap"), sym("i64"), 64n],
            [sym("s_len"), sym("i64"), 0n],
            [sym("cur"), sym("i64"), sym("root_w")],
            [sym("res"), sym("i64"), 0n],
            [sym("zi"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("zi"), 64n],
            [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("v_ptr")], sym("zi"), 8n, 0n, 0n],
            [sym("set!"), sym("zi"), [sym("+"), sym("zi"), 1n]]
          ],
          [
            sym("while"),
            [sym("=="), 1n, 1n],
            [
              sym("if"),
              [sym("=="), sym("cur"), 0n],
              [
                sym("progn"),
                [sym("if"), [sym("=="), sym("s_len"), 0n], [sym("break")]],
                [sym("set!"), sym("s_len"), [sym("-"), sym("s_len"), 1n]],
                [
                  sym("set!"),
                  sym("cur"),
                  [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("s_ptr")], sym("s_len"), 8n, 0n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("call"), "rt_w1d_sb_try_charge", sym("tc"), 1n], 0n],
              [sym("progn"), [sym("set!"), sym("res"), 2n], [sym("break")]]
            ],
            [
              sym("let*"),
              [
                [sym("mask"), sym("i64"), [sym("-"), sym("v_cap"), 1n]],
                [sym("hk"), sym("i64"), [sym("shr"), sym("cur"), 3n]],
                [
                  sym("idx"),
                  sym("i64"),
                  [
                    sym("and"),
                    [sym("*"), [sym("xor"), sym("hk"), [sym("shr"), sym("hk"), 30n]], -7046029254386353131n],
                    sym("mask")
                  ]
                ],
                [sym("seen"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [
                  sym("let"),
                  [
                    [
                      sym("ek"),
                      sym("i64"),
                      [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("v_ptr")], sym("idx"), 8n, 0n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("ek"), sym("cur")],
                    [sym("progn"), [sym("set!"), sym("seen"), 1n], [sym("break")]]
                  ],
                  [sym("if"), [sym("=="), sym("ek"), 0n], [sym("break")]],
                  [sym("set!"), sym("idx"), [sym("and"), [sym("+"), sym("idx"), 1n], sym("mask")]]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("seen"), 0n],
                [sym("progn"), [sym("set!"), sym("cur"), 0n], [sym("continue")]]
              ],
              [
                sym("if"),
                [sym(">="), [sym("shl"), sym("v_len"), 1n], sym("v_cap")],
                [
                  sym("let"),
                  [
                    [
                      sym("other_b"),
                      sym("i64"),
                      [sym("if"), [sym("=="), sym("s_cap"), 64n], 0n, [sym("shl"), sym("s_cap"), 3n]]
                    ]
                  ],
                  [
                    sym("let-mv"),
                    [[sym("nv"), sym("i64")], [sym("err"), sym("i64")]],
                    [sym("call"), "rt_w1d_has_nan_v_grow", sym("tc"), sym("v_ptr"), sym("v_cap"), sym("other_b")],
                    [
                      sym("if"),
                      [sym("!="), sym("err"), 0n],
                      [sym("progn"), [sym("set!"), sym("res"), sym("err")], [sym("break")]]
                    ],
                    [sym("set!"), sym("v_ptr"), sym("nv")],
                    [
                      sym("set!"),
                      sym("v_cap"),
                      [sym("if"), [sym("=="), sym("v_cap"), 64n], 512n, [sym("shl"), sym("v_cap"), 1n]]
                    ],
                    [
                      sym("let"),
                      [[sym("nmask"), sym("i64"), [sym("-"), sym("v_cap"), 1n]]],
                      [
                        sym("set!"),
                        sym("idx"),
                        [
                          sym("and"),
                          [sym("*"), [sym("xor"), sym("hk"), [sym("shr"), sym("hk"), 30n]], -7046029254386353131n],
                          sym("nmask")
                        ]
                      ],
                      [
                        sym("while"),
                        [sym("!="), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("v_ptr")], sym("idx"), 8n, 0n], 0n],
                        [sym("set!"), sym("idx"), [sym("and"), [sym("+"), sym("idx"), 1n], sym("nmask")]]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("v_ptr")], sym("idx"), 8n, 0n, sym("cur")],
              [sym("set!"), sym("v_len"), [sym("+"), sym("v_len"), 1n]]
            ],
            [
              sym("let"),
              [[sym("tg"), sym("i64"), [sym("and"), sym("cur"), 7n]]],
              [
                sym("if"),
                [sym("=="), sym("tg"), 1n],
                [
                  sym("let*"),
                  [
                    [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]]],
                    [sym("hd"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8n]],
                    [sym("tl"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 16n]],
                    [sym("hc"), sym("i64"), [sym("call"), "rt_w1d_nan_cand", sym("hd")]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("hc"), 2n],
                    [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("hc"), 1n],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [sym(">="), sym("s_len"), sym("s_cap")],
                        [
                          sym("let"),
                          [
                            [
                              sym("other_b"),
                              sym("i64"),
                              [sym("if"), [sym("=="), sym("v_cap"), 64n], 0n, [sym("shl"), sym("v_cap"), 3n]]
                            ]
                          ],
                          [
                            sym("let-mv"),
                            [[sym("ns"), sym("i64")], [sym("err"), sym("i64")]],
                            [
                              sym("call"),
                              "rt_w1d_has_nan_s_grow",
                              sym("tc"),
                              sym("s_ptr"),
                              sym("s_cap"),
                              sym("s_len"),
                              sym("other_b")
                            ],
                            [
                              sym("if"),
                              [sym("!="), sym("err"), 0n],
                              [sym("progn"), [sym("set!"), sym("res"), sym("err")], [sym("break")]]
                            ],
                            [sym("set!"), sym("s_ptr"), sym("ns")],
                            [
                              sym("set!"),
                              sym("s_cap"),
                              [sym("if"), [sym("=="), sym("s_cap"), 64n], 512n, [sym("shl"), sym("s_cap"), 1n]]
                            ]
                          ]
                        ]
                      ],
                      [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("s_ptr")], sym("s_len"), 8n, 0n, sym("hd")],
                      [sym("set!"), sym("s_len"), [sym("+"), sym("s_len"), 1n]]
                    ]
                  ],
                  [
                    sym("let"),
                    [[sym("tc_c"), sym("i64"), [sym("call"), "rt_w1d_nan_cand", sym("tl")]]],
                    [
                      sym("if"),
                      [sym("=="), sym("tc_c"), 2n],
                      [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("tc_c"), 1n],
                      [sym("progn"), [sym("set!"), sym("cur"), sym("tl")], [sym("continue")]]
                    ]
                  ],
                  [sym("set!"), sym("cur"), 0n],
                  [sym("continue")]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("tg"), 5n],
                [
                  sym("let*"),
                  [
                    [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cur"), 5n]]],
                    [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0n]],
                    [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 216n],
                    [
                      sym("let"),
                      [[sym("fv"), sym("f64"), [sym("load"), sym("f64"), sym("op"), 8n]]],
                      [
                        sym("if"),
                        [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                        [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                      ],
                      [sym("set!"), sym("cur"), 0n],
                      [sym("continue")]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 56n],
                    [
                      sym("let"),
                      [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8n]]],
                      [
                        sym("if"),
                        [
                          sym("=="),
                          [sym("call"), "rt_w1d_sb_try_charge", sym("tc"), [sym("+"), [sym("shr"), sym("n"), 3n], 1n]],
                          0n
                        ],
                        [sym("progn"), [sym("set!"), sym("res"), 2n], [sym("break")]]
                      ],
                      [
                        sym("let"),
                        [[sym("k"), sym("i64"), 0n]],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("n")],
                          [
                            sym("let"),
                            [[sym("fv"), sym("f64"), [sym("loadx"), sym("f64"), sym("op"), sym("k"), 8n, 16n]]],
                            [
                              sym("if"),
                              [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                              [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                            ]
                          ],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                        ]
                      ],
                      [sym("if"), [sym("!="), sym("res"), 0n], [sym("break")]],
                      [sym("set!"), sym("cur"), 0n],
                      [sym("continue")]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 88n],
                    [
                      sym("let"),
                      [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8n]]],
                      [
                        sym("if"),
                        [
                          sym("=="),
                          [sym("call"), "rt_w1d_sb_try_charge", sym("tc"), [sym("+"), [sym("shr"), sym("n"), 3n], 1n]],
                          0n
                        ],
                        [sym("progn"), [sym("set!"), sym("res"), 2n], [sym("break")]]
                      ],
                      [
                        sym("let"),
                        [[sym("k"), sym("i64"), 0n]],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("n")],
                          [
                            sym("let"),
                            [[sym("fv"), sym("f64"), [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("op"), sym("k"), 4n, 16n]]]],
                            [
                              sym("if"),
                              [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                              [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                            ]
                          ],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                        ]
                      ],
                      [sym("if"), [sym("!="), sym("res"), 0n], [sym("break")]],
                      [sym("set!"), sym("cur"), 0n],
                      [sym("continue")]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 120n],
                    [
                      sym("let"),
                      [[sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n]]],
                      [
                        sym("if"),
                        [
                          sym("=="),
                          [sym("call"), "rt_w1d_sb_try_charge", sym("tc"), [sym("+"), [sym("shr"), sym("n"), 3n], 1n]],
                          0n
                        ],
                        [sym("progn"), [sym("set!"), sym("res"), 2n], [sym("break")]]
                      ],
                      [
                        sym("let*"),
                        [
                          [sym("s0"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8n]],
                          [sym("sc"), sym("i64"), [sym("call"), "rt_w1d_nan_cand", sym("s0")]]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("sc"), 2n],
                          [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("sc"), 1n],
                          [
                            sym("progn"),
                            [
                              sym("if"),
                              [sym(">="), sym("s_len"), sym("s_cap")],
                              [
                                sym("let"),
                                [
                                  [
                                    sym("other_b"),
                                    sym("i64"),
                                    [sym("if"), [sym("=="), sym("v_cap"), 64n], 0n, [sym("shl"), sym("v_cap"), 3n]]
                                  ]
                                ],
                                [
                                  sym("let-mv"),
                                  [[sym("ns"), sym("i64")], [sym("err"), sym("i64")]],
                                  [
                                    sym("call"),
                                    "rt_w1d_has_nan_s_grow",
                                    sym("tc"),
                                    sym("s_ptr"),
                                    sym("s_cap"),
                                    sym("s_len"),
                                    sym("other_b")
                                  ],
                                  [
                                    sym("if"),
                                    [sym("!="), sym("err"), 0n],
                                    [sym("progn"), [sym("set!"), sym("res"), sym("err")], [sym("break")]]
                                  ],
                                  [sym("set!"), sym("s_ptr"), sym("ns")],
                                  [
                                    sym("set!"),
                                    sym("s_cap"),
                                    [sym("if"), [sym("=="), sym("s_cap"), 64n], 512n, [sym("shl"), sym("s_cap"), 1n]]
                                  ]
                                ]
                              ]
                            ],
                            [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("s_ptr")], sym("s_len"), 8n, 0n, sym("s0")],
                            [sym("set!"), sym("s_len"), [sym("+"), sym("s_len"), 1n]]
                          ]
                        ]
                      ],
                      [
                        sym("let"),
                        [[sym("k"), sym("i64"), 0n]],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("n")],
                          [
                            sym("let"),
                            [[sym("fv"), sym("f64"), [sym("loadx"), sym("f64"), sym("op"), sym("k"), 8n, 16n]]],
                            [
                              sym("if"),
                              [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                              [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                            ]
                          ],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                        ]
                      ],
                      [sym("if"), [sym("!="), sym("res"), 0n], [sym("break")]],
                      [sym("set!"), sym("cur"), 0n],
                      [sym("continue")]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 168n],
                    [
                      sym("let"),
                      [[sym("cnt"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8n]]],
                      [
                        sym("if"),
                        [sym("<="), sym("cnt"), 0n],
                        [sym("progn"), [sym("set!"), sym("cur"), 0n], [sym("continue")]]
                      ],
                      [
                        sym("let"),
                        [[sym("rh"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 16n]]],
                        [
                          sym("if"),
                          [sym("=="), sym("rh"), 7n],
                          [sym("progn"), [sym("set!"), sym("cur"), 0n], [sym("continue")]]
                        ],
                        [sym("set!"), sym("cur"), sym("rh")],
                        [sym("continue")]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("sub"), 104n], [sym("=="), sym("sub"), 232n]],
                    [
                      sym("let"),
                      [
                        [
                          sym("n"),
                          sym("i64"),
                          [
                            sym("if"),
                            [sym("=="), sym("sub"), 104n],
                            [sym("load"), sym("i64"), sym("op"), 8n],
                            [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n]
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_w1d_sb_try_charge", sym("tc"), [sym("+"), sym("n"), 1n]], 0n],
                        [sym("progn"), [sym("set!"), sym("res"), 2n], [sym("break")]]
                      ],
                      [
                        sym("let"),
                        [[sym("k"), sym("i64"), 0n]],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("n")],
                          [
                            sym("let*"),
                            [
                              [sym("el"), sym("i64"), [sym("loadx"), sym("i64"), sym("op"), sym("k"), 8n, 16n]],
                              [sym("ec"), sym("i64"), [sym("call"), "rt_w1d_nan_cand", sym("el")]]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("ec"), 2n],
                              [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("ec"), 1n],
                              [
                                sym("progn"),
                                [
                                  sym("if"),
                                  [sym(">="), sym("s_len"), sym("s_cap")],
                                  [
                                    sym("let"),
                                    [
                                      [
                                        sym("other_b"),
                                        sym("i64"),
                                        [sym("if"), [sym("=="), sym("v_cap"), 64n], 0n, [sym("shl"), sym("v_cap"), 3n]]
                                      ]
                                    ],
                                    [
                                      sym("let-mv"),
                                      [[sym("ns"), sym("i64")], [sym("err"), sym("i64")]],
                                      [
                                        sym("call"),
                                        "rt_w1d_has_nan_s_grow",
                                        sym("tc"),
                                        sym("s_ptr"),
                                        sym("s_cap"),
                                        sym("s_len"),
                                        sym("other_b")
                                      ],
                                      [
                                        sym("if"),
                                        [sym("!="), sym("err"), 0n],
                                        [sym("progn"), [sym("set!"), sym("res"), sym("err")], [sym("break")]]
                                      ],
                                      [sym("set!"), sym("s_ptr"), sym("ns")],
                                      [
                                        sym("set!"),
                                        sym("s_cap"),
                                        [sym("if"), [sym("=="), sym("s_cap"), 64n], 512n, [sym("shl"), sym("s_cap"), 1n]]
                                      ]
                                    ]
                                  ]
                                ],
                                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("s_ptr")], sym("s_len"), 8n, 0n, sym("el")],
                                [sym("set!"), sym("s_len"), [sym("+"), sym("s_len"), 1n]]
                              ]
                            ]
                          ],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                        ]
                      ],
                      [sym("if"), [sym("!="), sym("res"), 0n], [sym("break")]],
                      [sym("set!"), sym("cur"), 0n],
                      [sym("continue")]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("cur"), 0n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("v_cap"), 64n],
            [sym("sys-void"), sym("munmap"), sym("v_ptr"), [sym("shl"), sym("v_cap"), 3n]]
          ],
          [
            sym("if"),
            [sym("!="), sym("s_cap"), 64n],
            [sym("sys-void"), sym("munmap"), sym("s_ptr"), [sym("shl"), sym("s_cap"), 3n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("res"), 2n],
            [sym("progn"), [sym("call-void"), "rt_sandbox_fuel_err"], [sym("ret"), 0n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("res"), 3n],
            [sym("progn"), [sym("call-void"), "rt_sandbox_mem_err"], [sym("ret"), 0n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("res"), 4n],
            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0n]]
          ],
          [sym("ret"), sym("res")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_eq_inner",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ca"), sym("val"), sym("a")], [sym("cb"), sym("val"), sym("b")]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("call-void"), "rt_w1d_sb_charge", 1n]
          ],
          [
            sym("let"),
            [
              [sym("wa"), sym("i64"), [sym("val->i64"), sym("ca")]],
              [sym("wb"), sym("i64"), [sym("val->i64"), sym("cb")]]
            ],
            [
              sym("if"),
              [sym("=="), sym("wa"), sym("wb")],
              [
                sym("let"),
                [[sym("sk"), sym("i64"), [sym("call"), "rt_w1d_eq_self_kind", sym("wa")]]],
                [sym("if"), [sym("=="), sym("sk"), 0n], [sym("ret"), 1n]],
                [
                  sym("if"),
                  [sym("=="), sym("sk"), 2n],
                  [sym("ret"), [sym("if"), [sym("=="), [sym("call"), "rt_w1d_has_nan", sym("wa")], 0n], 1n, 0n]]
                ]
              ]
            ],
            [
              sym("let"),
              [
                [sym("ta"), sym("i64"), [sym("and"), sym("wa"), 7n]],
                [sym("tb"), sym("i64"), [sym("and"), sym("wb"), 7n]]
              ],
              [sym("if"), [sym("!="), sym("ta"), sym("tb")], [sym("ret"), 0n]],
              [
                sym("if"),
                [sym("=="), sym("ta"), 2n],
                [
                  sym("let*"),
                  [
                    [sym("oa"), sym("i64"), [sym("-"), sym("wa"), 2n]],
                    [sym("ob"), sym("i64"), [sym("-"), sym("wb"), 2n]],
                    [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa")], 8n]],
                    [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob")], 8n]]
                  ],
                  [sym("if"), [sym("!="), sym("la"), sym("lb")], [sym("ret"), 0n]],
                  [
                    sym("tailcall"),
                    "rt_w1d_eq_bytes",
                    [sym("+"), sym("oa"), 16n],
                    [sym("+"), sym("ob"), 16n],
                    sym("la")
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("ta"), 6n],
                [
                  sym("let*"),
                  [
                    [sym("pa_i"), sym("i64"), [sym("-"), sym("wa"), 6n]],
                    [sym("pb_i"), sym("i64"), [sym("-"), sym("wb"), 6n]],
                    [sym("sa"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 8n]],
                    [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 8n]],
                    [sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 16n]],
                    [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 16n]]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("!="), sym("sa"), sym("sb")], [sym("!="), sym("na"), sym("nb")]],
                    [sym("ret"), 0n]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("na"), 8n],
                    [
                      sym("if"),
                      [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                      [sym("call-void"), "rt_w1d_sb_charge", [sym("shr"), sym("na"), 3n]]
                    ]
                  ],
                  [
                    sym("let"),
                    [[sym("k"), sym("i64"), 0n]],
                    [
                      sym("while"),
                      [sym("<"), sym("k"), sym("na")],
                      [
                        sym("if"),
                        [
                          sym("!="),
                          [
                            sym("zext"),
                            sym("i64"),
                            [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("pa_i")], sym("k"), 4n, 24n]
                          ],
                          [
                            sym("zext"),
                            sym("i64"),
                            [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("pb_i")], sym("k"), 4n, 24n]
                          ]
                        ],
                        [sym("ret"), 0n]
                      ],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                    ],
                    [sym("ret"), 1n]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("ta"), 1n],
                [
                  sym("let*"),
                  [
                    [sym("pa_i"), sym("i64"), [sym("-"), sym("wa"), 1n]],
                    [sym("pb_i"), sym("i64"), [sym("-"), sym("wb"), 1n]],
                    [sym("ha"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("pa_i")], 8n]],
                    [sym("hb"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("pb_i")], 8n]]
                  ],
                  [sym("if"), [sym("=="), [sym("call"), "rt_equal_bool", sym("ha"), sym("hb")], 0n], [sym("ret"), 0n]],
                  [
                    sym("set!"),
                    sym("ca"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ca")], 1n]], 16n]
                  ],
                  [
                    sym("set!"),
                    sym("cb"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cb")], 1n]], 16n]
                  ],
                  [sym("continue")]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("ta"), 5n],
                [
                  sym("let*"),
                  [
                    [sym("pa_i"), sym("i64"), [sym("-"), sym("wa"), 5n]],
                    [sym("pb_i"), sym("i64"), [sym("-"), sym("wb"), 5n]],
                    [sym("hdra"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 0n]],
                    [sym("hdrb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 0n]],
                    [sym("suba"), sym("i64"), [sym("and"), sym("hdra"), 248n]],
                    [sym("subb"), sym("i64"), [sym("and"), sym("hdrb"), 248n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("suba"), sym("subb")],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("suba"), 152n], [sym("=="), sym("subb"), 104n]],
                        [sym("tailcall"), "rt_w1d_eq_cross_struct", sym("ca"), sym("cb"), 1n]
                      ],
                      [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("suba"), 104n], [sym("=="), sym("subb"), 152n]],
                        [sym("tailcall"), "rt_w1d_eq_cross_struct", sym("cb"), sym("ca"), 1n]
                      ],
                      [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("suba"), 120n], [sym("=="), sym("subb"), 104n]],
                        [sym("tailcall"), "rt_w1d_eq_cross_struct", sym("ca"), sym("cb"), 0n]
                      ],
                      [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("suba"), 104n], [sym("=="), sym("subb"), 120n]],
                        [sym("tailcall"), "rt_w1d_eq_cross_struct", sym("cb"), sym("ca"), 0n]
                      ],
                      [sym("ret"), 0n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("suba"), 72n],
                    [
                      sym("ret"),
                      [
                        sym("if"),
                        [
                          sym("=="),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 8n],
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 8n]
                        ],
                        1n,
                        0n
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("suba"), 216n],
                    [
                      sym("ret"),
                      [
                        sym("if"),
                        [
                          sym("f=="),
                          [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pa_i")], 8n],
                          [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pb_i")], 8n]
                        ],
                        1n,
                        0n
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("suba"), 200n],
                    [
                      sym("let"),
                      [
                        [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 24n]],
                        [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 24n]]
                      ],
                      [sym("if"), [sym("!="), sym("la"), sym("lb")], [sym("ret"), 0n]],
                      [
                        sym("let*"),
                        [
                          [sym("bsa"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("pa_i")], 8n]],
                          [sym("bsb"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("pb_i")], 8n]],
                          [
                            sym("oa"),
                            sym("i64"),
                            [
                              sym("+"),
                              [sym("+"), [sym("-"), [sym("val->i64"), sym("bsa")], 2n], 16n],
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 16n]
                            ]
                          ],
                          [
                            sym("ob"),
                            sym("i64"),
                            [
                              sym("+"),
                              [sym("+"), [sym("-"), [sym("val->i64"), sym("bsb")], 2n], 16n],
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 16n]
                            ]
                          ]
                        ],
                        [sym("tailcall"), "rt_w1d_eq_bytes", sym("oa"), sym("ob"), sym("la")]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("suba"), 168n],
                    [
                      sym("let"),
                      [
                        [sym("ca_cnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 8n]],
                        [sym("cb_cnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 8n]]
                      ],
                      [sym("if"), [sym("!="), sym("ca_cnt"), sym("cb_cnt")], [sym("ret"), 0n]],
                      [sym("if"), [sym("=="), sym("ca_cnt"), 0n], [sym("ret"), 1n]],
                      [
                        sym("tailcall"),
                        "rt_w1d_hnode_subset",
                        [sym("load"), sym("val"), [sym("i64->ptr"), sym("pa_i")], 16n],
                        sym("cb")
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("suba"), 104n],
                    [
                      sym("let"),
                      [
                        [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 8n]],
                        [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 8n]]
                      ],
                      [sym("if"), [sym("!="), sym("la"), sym("lb")], [sym("ret"), 0n]],
                      [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("la"), 1n]]
                      ],
                      [
                        sym("let"),
                        [[sym("k"), sym("i64"), 0n]],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("la")],
                          [
                            sym("let"),
                            [
                              [
                                sym("ea"),
                                sym("val"),
                                [
                                  sym("loadx"),
                                  sym("val"),
                                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ca")], 5n]],
                                  sym("k"),
                                  8n,
                                  16n
                                ]
                              ],
                              [
                                sym("eb"),
                                sym("val"),
                                [
                                  sym("loadx"),
                                  sym("val"),
                                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cb")], 5n]],
                                  sym("k"),
                                  8n,
                                  16n
                                ]
                              ]
                            ],
                            [sym("if"), [sym("=="), [sym("call"), "rt_equal_bool", sym("ea"), sym("eb")], 0n], [sym("ret"), 0n]]
                          ],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                        ],
                        [sym("ret"), 1n]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("suba"), 136n],
                    [
                      sym("let"),
                      [
                        [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 8n]],
                        [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 8n]]
                      ],
                      [sym("if"), [sym("!="), sym("la"), sym("lb")], [sym("ret"), 0n]],
                      [
                        sym("tailcall"),
                        "rt_w1d_eq_bytes",
                        [sym("+"), sym("pa_i"), 16n],
                        [sym("+"), sym("pb_i"), 16n],
                        [sym("shl"), sym("la"), 3n]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("suba"), 56n],
                    [
                      sym("let"),
                      [
                        [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 8n]],
                        [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 8n]]
                      ],
                      [sym("if"), [sym("!="), sym("la"), sym("lb")], [sym("ret"), 0n]],
                      [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("la"), 1n]]
                      ],
                      [
                        sym("let"),
                        [[sym("k"), sym("i64"), 0n]],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("la")],
                          [
                            sym("if"),
                            [
                              sym("not"),
                              [
                                sym("f=="),
                                [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("pa_i")], sym("k"), 8n, 16n],
                                [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("pb_i")], sym("k"), 8n, 16n]
                              ]
                            ],
                            [sym("ret"), 0n]
                          ],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                        ],
                        [sym("ret"), 1n]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("suba"), 88n],
                    [
                      sym("let"),
                      [
                        [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 8n]],
                        [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 8n]]
                      ],
                      [sym("if"), [sym("!="), sym("la"), sym("lb")], [sym("ret"), 0n]],
                      [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("la"), 1n]]
                      ],
                      [
                        sym("let"),
                        [[sym("k"), sym("i64"), 0n]],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("la")],
                          [
                            sym("if"),
                            [
                              sym("not"),
                              [
                                sym("f=="),
                                [sym("f32->f64"), [sym("loadx"), sym("f32"), [sym("i64->ptr"), sym("pa_i")], sym("k"), 4n, 16n]],
                                [sym("f32->f64"), [sym("loadx"), sym("f32"), [sym("i64->ptr"), sym("pb_i")], sym("k"), 4n, 16n]]
                              ]
                            ],
                            [sym("ret"), 0n]
                          ],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                        ],
                        [sym("ret"), 1n]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("suba"), 184n],
                    [
                      sym("let"),
                      [
                        [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 8n]],
                        [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 8n]]
                      ],
                      [sym("if"), [sym("!="), sym("la"), sym("lb")], [sym("ret"), 0n]],
                      [
                        sym("tailcall"),
                        "rt_w1d_eq_bytes",
                        [sym("+"), [sym("-"), sym("wa"), 5n], 16n],
                        [sym("+"), [sym("-"), sym("wb"), 5n], 16n],
                        [sym("*"), sym("la"), 4n]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("suba"), 248n],
                    [
                      sym("let"),
                      [
                        [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 8n]],
                        [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 8n]]
                      ],
                      [sym("if"), [sym("!="), sym("la"), sym("lb")], [sym("ret"), 0n]],
                      [
                        sym("tailcall"),
                        "rt_w1d_eq_bytes",
                        [sym("+"), [sym("-"), sym("wa"), 5n], 16n],
                        [sym("+"), [sym("-"), sym("wb"), 5n], 16n],
                        sym("la")
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("suba"), 120n], [sym("=="), sym("suba"), 152n]],
                    [
                      sym("progn"),
                      [sym("if"), [sym("!="), sym("hdra"), sym("hdrb")], [sym("ret"), 0n]],
                      [
                        sym("let"),
                        [[sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdra"), 8n], 16n], 3n]]],
                        [
                          sym("if"),
                          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                          [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("n"), 1n]]
                        ],
                        [
                          sym("let"),
                          [
                            [
                              sym("s0a"),
                              sym("val"),
                              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ca")], 5n]], 8n]
                            ],
                            [
                              sym("s0b"),
                              sym("val"),
                              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cb")], 5n]], 8n]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("!="), [sym("val->i64"), sym("s0a")], [sym("val->i64"), sym("s0b")]],
                            [
                              sym("if"),
                              [sym("=="), [sym("call"), "rt_equal_bool", sym("s0a"), sym("s0b")], 0n],
                              [sym("ret"), 0n]
                            ]
                          ]
                        ],
                        [
                          sym("let"),
                          [[sym("k"), sym("i64"), 0n]],
                          [
                            sym("while"),
                            [sym("<"), sym("k"), sym("n")],
                            [
                              sym("let"),
                              [
                                [sym("pa_c"), sym("i64"), [sym("-"), [sym("val->i64"), sym("ca")], 5n]],
                                [sym("pb_c"), sym("i64"), [sym("-"), [sym("val->i64"), sym("cb")], 5n]]
                              ],
                              [
                                sym("if"),
                                [sym("=="), sym("suba"), 120n],
                                [
                                  sym("if"),
                                  [
                                    sym("not"),
                                    [
                                      sym("f=="),
                                      [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("pa_c")], sym("k"), 8n, 16n],
                                      [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("pb_c")], sym("k"), 8n, 16n]
                                    ]
                                  ],
                                  [sym("ret"), 0n]
                                ],
                                [
                                  sym("if"),
                                  [
                                    sym("!="),
                                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("pa_c")], sym("k"), 8n, 16n],
                                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("pb_c")], sym("k"), 8n, 16n]
                                  ],
                                  [sym("ret"), 0n]
                                ]
                              ]
                            ],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                          ],
                          [sym("ret"), 1n]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("ret"), 0n]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_equal_bool",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("wa"), sym("wb")],
          [
            sym("let"),
            [[sym("sk"), sym("i64"), [sym("call"), "rt_w1d_eq_self_kind", sym("wa")]]],
            [sym("if"), [sym("=="), sym("sk"), 0n], [sym("ret"), 1n]],
            [
              sym("if"),
              [sym("=="), sym("sk"), 2n],
              [sym("ret"), [sym("if"), [sym("=="), [sym("call"), "rt_w1d_has_nan", sym("wa")], 0n], 1n, 0n]]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("ta"), sym("i64"), [sym("and"), sym("wa"), 7n]]],
          [
            sym("if"),
            [sym("or"), [sym("!="), sym("ta"), [sym("and"), sym("wb"), 7n]], [sym("=="), sym("ta"), 0n]],
            [sym("ret"), 0n]
          ]
        ]
      ],
      [
        sym("let"),
        [[sym("d"), sym("i64"), [sym("+"), [sym("tc-load"), sym("equal-depth")], 1n]]],
        [
          sym("if"),
          [sym(">"), sym("d"), 512n],
          [
            sym("progn"),
            [sym("tc-store"), sym("equal-depth"), 0n],
            [sym("call-void"), "rt_err_depth"],
            [sym("ret"), 0n]
          ]
        ],
        [sym("tc-store"), sym("equal-depth"), sym("d")],
        [
          sym("let"),
          [[sym("res"), sym("i64"), [sym("call"), "rt_w1d_eq_inner", sym("a"), sym("b")]]],
          [sym("tc-store"), sym("equal-depth"), [sym("-"), sym("d"), 1n]],
          [sym("ret"), sym("res")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_len",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [sym("if"), [sym("=="), sym("w"), 7n], [sym("ret"), [sym("i64->val"), 0n]]],
        [sym("if"), [sym("=="), sym("tg"), 2n], [sym("tailcall"), "rt_b_string_length", sym("v")]],
        [sym("if"), [sym("=="), sym("tg"), 1n], [sym("tailcall"), "rt_b_length", sym("v")]],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let*"),
            [
              [sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]],
              [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("vp"), 0n]],
              [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), sym("sub"), 104n],
                [sym("=="), sym("sub"), 168n],
                [sym("=="), sym("sub"), 136n],
                [sym("=="), sym("sub"), 56n],
                [sym("=="), sym("sub"), 88n],
                [sym("=="), sym("sub"), 184n],
                [sym("=="), sym("sub"), 248n]
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), sym("vp"), 8n], 3n]]]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 200n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), sym("vp"), 24n], 3n]]]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("sub"), 120n], [sym("=="), sym("sub"), 152n]],
              [sym("ret"), [sym("fix-word"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 8n]]]
            ]
          ]
        ],
        [sym("call-void"), "rt_err_len_type", sym("v")],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_raws_at",
      [[sym("col"), sym("val")], [sym("idx"), sym("val")], [sym("is_i64"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [
            sym("hdr"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("col")], 5n]], 0n]
          ],
          [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 8n], 3n]],
          [sym("i"), sym("i64"), [sym("call"), "rt_w1d_idx_bounds", sym("idx"), sym("n")]],
          [sym("oc"), sym("i64"), [sym("-"), [sym("val->i64"), sym("col")], 5n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("i"), 0n],
          [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("oc")], 8n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("is_i64"), 0n],
          [
            sym("tailcall"),
            "rt_w1d_i64_to_val",
            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8n, 8n]
          ],
          [
            sym("tailcall"),
            "rt_f64_box",
            [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8n, 8n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_at",
      [[sym("col"), sym("val")], [sym("idx"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("col")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 2n],
          [sym("tailcall"), "rt_b_char_code_at", sym("col"), sym("idx")]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("tg"), 1n], [sym("=="), sym("w"), 7n]],
          [sym("tailcall"), "rt_b_nth", sym("idx"), sym("col")]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let"),
            [
              [
                sym("sub"),
                sym("i64"),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 104n],
              [sym("tailcall"), "rt_b_vec_ref", sym("col"), sym("idx")]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 120n],
              [sym("tailcall"), "rt_w1d_raws_at", sym("col"), sym("idx"), 0n]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 152n],
              [sym("tailcall"), "rt_w1d_raws_at", sym("col"), sym("idx"), 1n]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 200n],
              [sym("tailcall"), "rt_b_slice_ref", sym("col"), sym("idx")]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 136n],
              [sym("tailcall"), "rt_b_i64_vec_ref", sym("col"), sym("idx")]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 56n],
              [sym("tailcall"), "rt_b_f64_vec_ref", sym("col"), sym("idx")]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 88n],
              [sym("tailcall"), "rt_b_f32_vec_ref", sym("col"), sym("idx")]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 184n],
              [sym("tailcall"), "rt_b_i32_vec_ref", sym("col"), sym("idx")]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 248n],
              [sym("tailcall"), "rt_b_u8_vec_ref", sym("col"), sym("idx")]
            ]
          ]
        ],
        [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_at"], sym("w")],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_put",
      [[sym("col"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("col")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let"),
            [
              [
                sym("sub"),
                sym("i64"),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
              ]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), sym("sub"), 104n],
                [sym("=="), sym("sub"), 120n],
                [sym("=="), sym("sub"), 152n]
              ],
              [sym("tailcall"), "rt_b_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 168n],
              [sym("tailcall"), "rt_b_map_put", sym("col"), sym("k"), sym("v")]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 136n],
              [sym("tailcall"), "rt_b_i64_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 56n],
              [sym("tailcall"), "rt_b_f64_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 88n],
              [sym("tailcall"), "rt_b_f32_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 184n],
              [sym("tailcall"), "rt_b_i32_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 248n],
              [sym("tailcall"), "rt_b_u8_vec_set", sym("col"), sym("k"), sym("v")]
            ]
          ]
        ],
        [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_put"], sym("w")],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_big_to_str",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [
            sym("nl"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("x")], 6n]], 16n]
          ]
        ],
        [sym("if"), [sym("<="), sym("nl"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
        [
          sym("let*"),
          [
            [sym("max_dig"), sym("i64"), [sym("+"), [sym("*"), sym("nl"), 10n], 2n]],
            [
              sym("wstr"),
              sym("val"),
              [
                sym("if"),
                [sym(">"), sym("nl"), 256n],
                [sym("call"), "rt_str_alloc", [sym("shl"), sym("nl"), 2n]],
                [null]
              ]
            ],
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("max_dig")]],
            [
              sym("sbuf"),
              sym("i64"),
              [sym("if"), [sym("<="), sym("nl"), 256n], [sym("ptr->i64"), [sym("alloca"), 1024n]], 0n]
            ],
            [
              sym("wbuf_i"),
              sym("i64"),
              [
                sym("if"),
                [sym("<="), sym("nl"), 256n],
                sym("sbuf"),
                [sym("+"), [sym("-"), [sym("val->i64"), sym("wstr")], 2n], 16n]
              ]
            ],
            [sym("src_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("x")], 6n]],
            [sym("sign2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("src_i")], 8n]],
            [sym("wp"), sym("i64"), sym("max_dig")],
            [sym("rem_nl"), sym("i64"), sym("nl")],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("rem_nl")],
            [
              sym("storex"),
              sym("i32"),
              [sym("i64->ptr"), sym("wbuf_i")],
              sym("i"),
              4n,
              0n,
              [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("src_i")], sym("i"), 4n, 24n]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [
            sym("while"),
            [sym(">"), sym("rem_nl"), 0n],
            [
              sym("if"),
              [sym(">"), sym("rem_nl"), 64n],
              [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("call-void"), "rt_w1d_sb_charge", [sym("shr"), sym("rem_nl"), 5n]]
              ]
            ],
            [
              sym("let"),
              [[sym("rem"), sym("i64"), 0n], [sym("k"), sym("i64"), [sym("-"), sym("rem_nl"), 1n]]],
              [
                sym("while"),
                [sym(">="), sym("k"), 0n],
                [
                  sym("let*"),
                  [
                    [
                      sym("cur"),
                      sym("i64"),
                      [
                        sym("or"),
                        [sym("shl"), sym("rem"), 32n],
                        [
                          sym("zext"),
                          sym("i64"),
                          [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("wbuf_i")], sym("k"), 4n, 0n]
                        ]
                      ]
                    ],
                    [sym("q"), sym("i64"), [sym("udiv"), sym("cur"), 10n]]
                  ],
                  [sym("set!"), sym("rem"), [sym("urem"), sym("cur"), 10n]],
                  [
                    sym("storex"),
                    sym("i32"),
                    [sym("i64->ptr"), sym("wbuf_i")],
                    sym("k"),
                    4n,
                    0n,
                    [sym("trunc"), sym("i32"), sym("q")]
                  ]
                ],
                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
              ],
              [
                sym("while"),
                [
                  sym("and"),
                  [sym(">"), sym("rem_nl"), 0n],
                  [
                    sym("=="),
                    [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("wbuf_i")], [sym("-"), sym("rem_nl"), 1n], 4n, 0n],
                    0n
                  ]
                ],
                [sym("set!"), sym("rem_nl"), [sym("-"), sym("rem_nl"), 1n]]
              ],
              [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 1n]],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
                sym("wp"),
                [sym("trunc"), sym("i8"), [sym("+"), sym("rem"), 48n]]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("<"), sym("sign2"), 0n],
            [
              sym("progn"),
              [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 1n]],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
                sym("wp"),
                [sym("trunc"), sym("i8"), 45n]
              ]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("dlen"), sym("i64"), [sym("-"), sym("max_dig"), sym("wp")]],
              [sym("res"), sym("val"), [sym("call"), "rt_str_alloc", sym("dlen")]],
              [sym("ro"), sym("i64"), [sym("-"), [sym("val->i64"), sym("res")], 2n]],
              [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]
            ],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), sym("ro"), 16n]],
              [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16n], sym("wp")]],
              sym("dlen")
            ],
            [sym("ret"), sym("res")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_quote_bytes",
      [[sym("s_or_sl"), sym("val")], [sym("is_slice"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [
            sym("slen"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), sym("is_slice"), 0n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s_or_sl")], 2n]], 8n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s_or_sl")], 5n]], 24n]
            ]
          ],
          [sym("extra"), sym("i64"), 2n],
          [sym("src0"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("=="), sym("is_slice"), 0n],
          [sym("set!"), sym("src0"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s_or_sl")], 2n], 16n]],
          [
            sym("let*"),
            [
              [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s_or_sl")], 5n]]],
              [sym("bs"), sym("val"), [sym("load"), sym("val"), sym("sp"), 8n]]
            ],
            [
              sym("set!"),
              sym("src0"),
              [
                sym("+"),
                [sym("-"), [sym("val->i64"), sym("bs")], 2n],
                [sym("+"), 16n, [sym("load"), sym("i64"), sym("sp"), 16n]]
              ]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("p0"), sym("ptr"), [sym("i64->ptr"), sym("src0")]], [sym("i"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("slen")],
            [
              sym("let"),
              [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p0"), sym("i")]]]],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("c"), 34n],
                  [sym("=="), sym("c"), 92n],
                  [sym("=="), sym("c"), 10n],
                  [sym("=="), sym("c"), 9n],
                  [sym("=="), sym("c"), 13n]
                ],
                [sym("set!"), sym("extra"), [sym("+"), sym("extra"), 1n]]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", [sym("+"), sym("slen"), sym("extra")]]],
            [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]],
            [sym("src1"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), sym("is_slice"), 0n],
            [sym("set!"), sym("src1"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s_or_sl")], 2n], 16n]],
            [
              sym("let*"),
              [
                [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s_or_sl")], 5n]]],
                [sym("bs"), sym("val"), [sym("load"), sym("val"), sym("sp"), 8n]]
              ],
              [
                sym("set!"),
                sym("src1"),
                [
                  sym("+"),
                  [sym("-"), [sym("val->i64"), sym("bs")], 2n],
                  [sym("+"), 16n, [sym("load"), sym("i64"), sym("sp"), 16n]]
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [
              [sym("p1"), sym("ptr"), [sym("i64->ptr"), sym("src1")]],
              [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]]],
              [sym("wp"), sym("i64"), 1n],
              [sym("j"), sym("i64"), 0n]
            ],
            [sym("store"), sym("i8"), sym("op"), 0n, [sym("trunc"), sym("i8"), 34n]],
            [
              sym("while"),
              [sym("<"), sym("j"), sym("slen")],
              [
                sym("let"),
                [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p1"), sym("j")]]]],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("c"), 34n], [sym("=="), sym("c"), 92n]],
                  [
                    sym("progn"),
                    [sym("store"), sym("i8"), sym("op"), sym("wp"), [sym("trunc"), sym("i8"), 92n]],
                    [sym("store"), sym("i8"), sym("op"), [sym("+"), sym("wp"), 1n], [sym("trunc"), sym("i8"), sym("c")]],
                    [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 2n]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("c"), 10n],
                    [
                      sym("progn"),
                      [sym("store"), sym("i8"), sym("op"), sym("wp"), [sym("trunc"), sym("i8"), 92n]],
                      [sym("store"), sym("i8"), sym("op"), [sym("+"), sym("wp"), 1n], [sym("trunc"), sym("i8"), 110n]],
                      [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 2n]]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("c"), 9n],
                      [
                        sym("progn"),
                        [sym("store"), sym("i8"), sym("op"), sym("wp"), [sym("trunc"), sym("i8"), 92n]],
                        [sym("store"), sym("i8"), sym("op"), [sym("+"), sym("wp"), 1n], [sym("trunc"), sym("i8"), 116n]],
                        [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 2n]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("c"), 13n],
                        [
                          sym("progn"),
                          [sym("store"), sym("i8"), sym("op"), sym("wp"), [sym("trunc"), sym("i8"), 92n]],
                          [sym("store"), sym("i8"), sym("op"), [sym("+"), sym("wp"), 1n], [sym("trunc"), sym("i8"), 114n]],
                          [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 2n]]
                        ],
                        [
                          sym("progn"),
                          [sym("store"), sym("i8"), sym("op"), sym("wp"), [sym("trunc"), sym("i8"), sym("c")]],
                          [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1n]]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
            ],
            [sym("store"), sym("i8"), sym("op"), sym("wp"), [sym("trunc"), sym("i8"), 34n]],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_fmt_sym",
      [[sym("sym"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("sn"), sym("val"), [sym("call"), "rt_b_symbol_to_string", sym("sym")]],
          [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("sn")], 2n]],
          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("slen"), 0n],
          [
            sym("ret"),
            [sym("call"), "rt_str_append2", [sym("data"), "rt_d_fmt_bar"], [sym("data"), "rt_d_fmt_bar"]]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("sp_i"), sym("i64"), [sym("+"), sym("os"), 16n]],
            [sym("lut_i"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]],
            [sym("needs_bar"), sym("i64"), 0n],
            [sym("esc_extra"), sym("i64"), 0n],
            [
              sym("c0"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sp_i")], 0n]]
            ],
            [sym("i"), sym("i64"), 0n]
          ],
          [sym("if"), [sym("=="), sym("c0"), 35n], [sym("set!"), sym("needs_bar"), 1n]],
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("slen"), 1n], [sym("=="), sym("c0"), 46n]],
            [sym("set!"), sym("needs_bar"), 1n]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("slen"), 3n],
              [sym("=="), sym("c0"), 110n],
              [
                sym("=="),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sp_i")], 1n]],
                105n
              ],
              [
                sym("=="),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sp_i")], 2n]],
                108n
              ]
            ],
            [sym("set!"), sym("needs_bar"), 1n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("slen")],
            [
              sym("let"),
              [
                [
                  sym("c"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sp_i")], sym("i")]]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("c"), 124n], [sym("=="), sym("c"), 92n]],
                [
                  sym("progn"),
                  [sym("set!"), sym("needs_bar"), 1n],
                  [sym("set!"), sym("esc_extra"), [sym("+"), sym("esc_extra"), 1n]]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [
                      sym("!="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("lut_i")], sym("c")]],
                      0n
                    ],
                    [sym("and"), [sym(">="), sym("c"), 65n], [sym("<="), sym("c"), 90n]]
                  ],
                  [sym("set!"), sym("needs_bar"), 1n]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("needs_bar"), 0n],
            [
              sym("let"),
              [
                [
                  sym("k0"),
                  sym("i64"),
                  [sym("if"), [sym("and"), [sym("=="), sym("c0"), 45n], [sym(">"), sym("slen"), 1n]], 1n, 0n]
                ]
              ],
              [
                sym("while"),
                [sym("<"), sym("k0"), sym("slen")],
                [
                  sym("let"),
                  [
                    [
                      sym("dk"),
                      sym("i64"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sp_i")], sym("k0")]]
                    ]
                  ],
                  [sym("if"), [sym("or"), [sym("<"), sym("dk"), 48n], [sym(">"), sym("dk"), 57n]], [sym("break")]]
                ],
                [sym("set!"), sym("k0"), [sym("+"), sym("k0"), 1n]]
              ],
              [
                sym("if"),
                [sym("=="), sym("k0"), sym("slen")],
                [sym("set!"), sym("needs_bar"), 1n],
                [
                  sym("let"),
                  [
                    [
                      sym("p1"),
                      sym("i64"),
                      [sym("if"), [sym("or"), [sym("=="), sym("c0"), 45n], [sym("=="), sym("c0"), 43n]], 1n, 0n]
                    ],
                    [sym("e1"), sym("i64"), 0n]
                  ],
                  [sym("set!"), sym("e1"), sym("p1")],
                  [
                    sym("while"),
                    [sym("<"), sym("e1"), sym("slen")],
                    [
                      sym("let"),
                      [
                        [
                          sym("d1"),
                          sym("i64"),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sp_i")], sym("e1")]]
                        ]
                      ],
                      [sym("if"), [sym("or"), [sym("<"), sym("d1"), 48n], [sym(">"), sym("d1"), 57n]], [sym("break")]]
                    ],
                    [sym("set!"), sym("e1"), [sym("+"), sym("e1"), 1n]]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("e1"), sym("p1")],
                    [
                      sym("let"),
                      [
                        [sym("e2"), sym("i64"), sym("e1")],
                        [sym("has_dot"), sym("i64"), 0n],
                        [sym("bad_dot"), sym("i64"), 0n]
                      ],
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [sym("<"), sym("e1"), sym("slen")],
                          [
                            sym("=="),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sp_i")], sym("e1")]],
                            46n
                          ]
                        ],
                        [
                          sym("progn"),
                          [sym("set!"), sym("e2"), [sym("+"), sym("e1"), 1n]],
                          [
                            sym("while"),
                            [sym("<"), sym("e2"), sym("slen")],
                            [
                              sym("let"),
                              [
                                [
                                  sym("d2"),
                                  sym("i64"),
                                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sp_i")], sym("e2")]]
                                ]
                              ],
                              [sym("if"), [sym("or"), [sym("<"), sym("d2"), 48n], [sym(">"), sym("d2"), 57n]], [sym("break")]]
                            ],
                            [sym("set!"), sym("e2"), [sym("+"), sym("e2"), 1n]]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("e2"), [sym("+"), sym("e1"), 1n]],
                            [sym("set!"), sym("bad_dot"), 1n],
                            [sym("set!"), sym("has_dot"), 1n]
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("bad_dot"), 0n],
                        [
                          sym("let"),
                          [[sym("e3"), sym("i64"), sym("e2")], [sym("has_exp"), sym("i64"), 0n]],
                          [
                            sym("if"),
                            [sym("<"), sym("e2"), sym("slen")],
                            [
                              sym("let"),
                              [
                                [
                                  sym("ce"),
                                  sym("i64"),
                                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sp_i")], sym("e2")]]
                                ]
                              ],
                              [
                                sym("if"),
                                [sym("or"), [sym("=="), sym("ce"), 101n], [sym("=="), sym("ce"), 69n]],
                                [
                                  sym("let"),
                                  [[sym("j"), sym("i64"), [sym("+"), sym("e2"), 1n]]],
                                  [
                                    sym("if"),
                                    [sym("<"), sym("j"), sym("slen")],
                                    [
                                      sym("let"),
                                      [
                                        [
                                          sym("cs"),
                                          sym("i64"),
                                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sp_i")], sym("j")]]
                                        ]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("cs"), 45n], [sym("=="), sym("cs"), 43n]],
                                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                                      ]
                                    ]
                                  ],
                                  [sym("set!"), sym("e3"), sym("j")],
                                  [
                                    sym("while"),
                                    [sym("<"), sym("e3"), sym("slen")],
                                    [
                                      sym("let"),
                                      [
                                        [
                                          sym("d3"),
                                          sym("i64"),
                                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sp_i")], sym("e3")]]
                                        ]
                                      ],
                                      [sym("if"), [sym("or"), [sym("<"), sym("d3"), 48n], [sym(">"), sym("d3"), 57n]], [sym("break")]]
                                    ],
                                    [sym("set!"), sym("e3"), [sym("+"), sym("e3"), 1n]]
                                  ],
                                  [
                                    sym("if"),
                                    [sym(">"), sym("e3"), sym("j")],
                                    [sym("set!"), sym("has_exp"), 1n],
                                    [sym("set!"), sym("e3"), -1n]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("=="), sym("e3"), sym("slen")],
                              [sym("or"), [sym("!="), sym("has_dot"), 0n], [sym("!="), sym("has_exp"), 0n]]
                            ],
                            [sym("set!"), sym("needs_bar"), 1n]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("if"), [sym("=="), sym("needs_bar"), 0n], [sym("ret"), sym("sn")]],
          [
            sym("let*"),
            [
              [
                sym("out"),
                sym("val"),
                [sym("call"), "rt_str_alloc", [sym("+"), [sym("+"), sym("slen"), sym("esc_extra")], 2n]]
              ],
              [sym("sp2"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("sn")], 2n], 16n]],
              [sym("op2"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
              [sym("wp"), sym("i64"), 1n],
              [sym("j"), sym("i64"), 0n]
            ],
            [sym("store"), sym("i8"), [sym("i64->ptr"), sym("op2")], 0n, [sym("trunc"), sym("i8"), 124n]],
            [
              sym("while"),
              [sym("<"), sym("j"), sym("slen")],
              [
                sym("let"),
                [
                  [
                    sym("c"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sp2")], sym("j")]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("c"), 124n], [sym("=="), sym("c"), 92n]],
                  [
                    sym("progn"),
                    [sym("store"), sym("i8"), [sym("i64->ptr"), sym("op2")], sym("wp"), [sym("trunc"), sym("i8"), 92n]],
                    [
                      sym("store"),
                      sym("i8"),
                      [sym("i64->ptr"), sym("op2")],
                      [sym("+"), sym("wp"), 1n],
                      [sym("trunc"), sym("i8"), sym("c")]
                    ],
                    [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 2n]]
                  ],
                  [
                    sym("progn"),
                    [
                      sym("store"),
                      sym("i8"),
                      [sym("i64->ptr"), sym("op2")],
                      sym("wp"),
                      [sym("trunc"), sym("i8"), sym("c")]
                    ],
                    [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1n]]
                  ]
                ]
              ],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
            ],
            [sym("store"), sym("i8"), [sym("i64->ptr"), sym("op2")], sym("wp"), [sym("trunc"), sym("i8"), 124n]],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_fmt_tag_len",
      [[sym("pfx"), sym("val")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("ns"), sym("val"), [sym("call"), "rt_w1d_u64_to_str", sym("n")]],
          [sym("s1"), sym("val"), [sym("call"), "rt_str_append2", sym("pfx"), sym("ns")]]
        ],
        [sym("tailcall"), "rt_str_append2", sym("s1"), [sym("data"), "rt_d_fmt_gt"]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_join_rev_chunks",
      [[sym("rchunks"), sym("val")], [sym("tot_len"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("if"), [sym("<="), sym("tot_len"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
      [
        sym("let*"),
        [
          [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot_len")]],
          [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]],
          [sym("pos"), sym("i64"), sym("tot_len")],
          [sym("cur"), sym("val"), sym("rchunks")]
        ],
        [
          sym("while"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
          [
            sym("let*"),
            [
              [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]]],
              [sym("s"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8n]],
              [sym("tl"), sym("val"), [sym("load"), sym("val"), sym("cp"), 16n]],
              [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]],
              [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8n]]
            ],
            [
              sym("if"),
              [sym(">"), sym("slen"), 0n],
              [
                sym("progn"),
                [sym("set!"), sym("pos"), [sym("-"), sym("pos"), sym("slen")]],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16n], sym("pos")]],
                  [sym("i64->ptr"), [sym("+"), sym("os"), 16n]],
                  sym("slen")
                ]
              ]
            ],
            [sym("set!"), sym("cur"), sym("tl")]
          ]
        ],
        [sym("ret"), sym("out")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_fmt_list",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [
            sym("stk"),
            sym("val"),
            [sym("call"), "rt_b_cons", [sym("call"), "rt_b_cons", [sym("fix-word"), 8n], sym("x")], [null]]
          ],
          [sym("out"), sym("val"), [null]],
          [sym("tot"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("stk")], 7n], 1n],
          [
            sym("let*"),
            [
              [
                sym("ent"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("stk")], 1n]], 8n]
              ],
              [
                sym("rest"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("stk")], 1n]], 16n]
              ],
              [
                sym("tag"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ent")], 1n]], 8n]
              ],
              [
                sym("item"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ent")], 1n]], 16n]
              ]
            ],
            [sym("set!"), sym("stk"), sym("rest")],
            [
              sym("if"),
              [sym("=="), sym("tag"), 0n],
              [
                sym("progn"),
                [sym("set!"), sym("out"), [sym("call"), "rt_b_cons", sym("item"), sym("out")]],
                [
                  sym("set!"),
                  sym("tot"),
                  [
                    sym("+"),
                    sym("tot"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("item")], 2n]], 8n]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("item")], 7n], 1n],
                [
                  sym("let"),
                  [[sym("s"), sym("val"), [sym("call"), "rt_w1d_fmt_inner", sym("item")]]],
                  [sym("set!"), sym("out"), [sym("call"), "rt_b_cons", sym("s"), sym("out")]],
                  [
                    sym("set!"),
                    sym("tot"),
                    [
                      sym("+"),
                      sym("tot"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 2n]], 8n]
                    ]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [
                      sym("hd"),
                      sym("val"),
                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("item")], 1n]], 8n]
                    ],
                    [
                      sym("tl"),
                      sym("val"),
                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("item")], 1n]], 16n]
                    ],
                    [sym("isq"), sym("i64"), 0n]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("=="), [sym("and"), [sym("val->i64"), sym("hd")], 7n], 3n],
                      [sym("=="), [sym("and"), [sym("val->i64"), sym("tl")], 7n], 1n],
                      [
                        sym("=="),
                        [
                          sym("val->i64"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("tl")], 1n]], 16n]
                        ],
                        7n
                      ]
                    ],
                    [
                      sym("let*"),
                      [
                        [
                          sym("sn"),
                          sym("val"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hd")], 3n]], 8n]
                        ],
                        [sym("sn_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("sn")], 2n]]
                      ],
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sn_i")], 8n], 5n],
                          [
                            sym("=="),
                            [
                              sym("zext"),
                              sym("i64"),
                              [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("sn_i"), 16n]], 0n]
                            ],
                            113n
                          ],
                          [
                            sym("=="),
                            [
                              sym("zext"),
                              sym("i64"),
                              [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("sn_i"), 16n]], 1n]
                            ],
                            117n
                          ],
                          [
                            sym("=="),
                            [
                              sym("zext"),
                              sym("i64"),
                              [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("sn_i"), 16n]], 2n]
                            ],
                            111n
                          ],
                          [
                            sym("=="),
                            [
                              sym("zext"),
                              sym("i64"),
                              [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("sn_i"), 16n]], 3n]
                            ],
                            116n
                          ],
                          [
                            sym("=="),
                            [
                              sym("zext"),
                              sym("i64"),
                              [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("sn_i"), 16n]], 4n]
                            ],
                            101n
                          ]
                        ],
                        [sym("set!"), sym("isq"), 1n]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("isq"), 1n],
                    [
                      sym("progn"),
                      [sym("set!"), sym("out"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_fmt_squote"], sym("out")]],
                      [sym("set!"), sym("tot"), [sym("+"), sym("tot"), 1n]],
                      [
                        sym("set!"),
                        sym("stk"),
                        [
                          sym("call"),
                          "rt_b_cons",
                          [
                            sym("call"),
                            "rt_b_cons",
                            [sym("fix-word"), 8n],
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("tl")], 1n]], 8n]
                          ],
                          sym("stk")
                        ]
                      ]
                    ],
                    [
                      sym("let"),
                      [
                        [sym("rl"), sym("val"), [null]],
                        [sym("cur"), sym("val"), sym("item")],
                        [sym("fst"), sym("i64"), 1n]
                      ],
                      [sym("set!"), sym("out"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_lparen"], sym("out")]],
                      [sym("set!"), sym("tot"), [sym("+"), sym("tot"), 1n]],
                      [
                        sym("while"),
                        [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
                        [
                          sym("let"),
                          [
                            [
                              sym("el"),
                              sym("val"),
                              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
                            ]
                          ],
                          [sym("set!"), sym("rl"), [sym("call"), "rt_b_cons", sym("el"), sym("rl")]],
                          [
                            sym("set!"),
                            sym("cur"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
                          ]
                        ]
                      ],
                      [
                        sym("set!"),
                        sym("stk"),
                        [
                          sym("call"),
                          "rt_b_cons",
                          [sym("call"), "rt_b_cons", [sym("fix-word"), 0n], [sym("data"), "rt_d_rparen"]],
                          sym("stk")
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("!="), [sym("val->i64"), sym("cur")], 7n],
                        [
                          sym("progn"),
                          [
                            sym("set!"),
                            sym("stk"),
                            [
                              sym("call"),
                              "rt_b_cons",
                              [sym("call"), "rt_b_cons", [sym("fix-word"), 8n], sym("cur")],
                              sym("stk")
                            ]
                          ],
                          [
                            sym("set!"),
                            sym("stk"),
                            [
                              sym("call"),
                              "rt_b_cons",
                              [sym("call"), "rt_b_cons", [sym("fix-word"), 0n], [sym("data"), "rt_d_dot"]],
                              sym("stk")
                            ]
                          ]
                        ]
                      ],
                      [
                        sym("while"),
                        [sym("=="), [sym("and"), [sym("val->i64"), sym("rl")], 7n], 1n],
                        [
                          sym("if"),
                          [sym("=="), sym("fst"), 0n],
                          [
                            sym("set!"),
                            sym("stk"),
                            [
                              sym("call"),
                              "rt_b_cons",
                              [sym("call"), "rt_b_cons", [sym("fix-word"), 0n], [sym("data"), "rt_d_sp"]],
                              sym("stk")
                            ]
                          ]
                        ],
                        [
                          sym("set!"),
                          sym("stk"),
                          [
                            sym("call"),
                            "rt_b_cons",
                            [
                              sym("call"),
                              "rt_b_cons",
                              [sym("fix-word"), 8n],
                              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rl")], 1n]], 8n]
                            ],
                            sym("stk")
                          ]
                        ],
                        [sym("set!"), sym("fst"), 0n],
                        [
                          sym("set!"),
                          sym("rl"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rl")], 1n]], 16n]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("tailcall"), "rt_w1d_join_rev_chunks", sym("out"), sym("tot")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_fmt_inner",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [sym("if"), [sym("=="), sym("w"), 7n], [sym("ret"), [sym("data"), "rt_d_nil"]]],
        [
          sym("if"),
          [sym("=="), sym("w"), [sym("val->i64"), [sym("true")]]],
          [sym("ret"), [sym("data"), "rt_d_t"]]
        ],
        [sym("if"), [sym("=="), sym("tg"), 0n], [sym("tailcall"), "rt_b_number_to_string", sym("x")]],
        [sym("if"), [sym("=="), sym("tg"), 6n], [sym("tailcall"), "rt_b_number_to_string", sym("x")]],
        [sym("if"), [sym("=="), sym("tg"), 2n], [sym("tailcall"), "rt_w1d_quote_bytes", sym("x"), 0n]],
        [sym("if"), [sym("=="), sym("tg"), 3n], [sym("tailcall"), "rt_w1d_fmt_sym", sym("x")]],
        [sym("if"), [sym("=="), sym("tg"), 4n], [sym("ret"), [sym("data"), "rt_d_clo_str"]]],
        [sym("if"), [sym("=="), sym("tg"), 1n], [sym("tailcall"), "rt_w1d_fmt_list", sym("x")]],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let*"),
            [
              [sym("op_i"), sym("i64"), [sym("-"), sym("w"), 5n]],
              [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 0n]],
              [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 216n],
              [sym("ret"), [sym("call-rt"), "rt_b_f64_to_str", sym("x")]]
            ],
            [sym("if"), [sym("=="), sym("sub"), 200n], [sym("tailcall"), "rt_w1d_quote_bytes", sym("x"), 1n]],
            [
              sym("if"),
              [sym("=="), sym("sub"), 168n],
              [
                sym("tailcall"),
                "rt_w1d_fmt_tag_len",
                [sym("data"), "rt_d_fmt_map_pfx"],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 136n],
              [
                sym("tailcall"),
                "rt_w1d_fmt_tag_len",
                [sym("data"), "rt_d_fmt_i64v_pfx"],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 56n],
              [
                sym("tailcall"),
                "rt_w1d_fmt_tag_len",
                [sym("data"), "rt_d_fmt_f64v_pfx"],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 88n],
              [
                sym("tailcall"),
                "rt_w1d_fmt_tag_len",
                [sym("data"), "rt_d_fmt_f32v_pfx"],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 184n],
              [
                sym("tailcall"),
                "rt_w1d_fmt_tag_len",
                [sym("data"), "rt_d_fmt_i32v_pfx"],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 248n],
              [
                sym("tailcall"),
                "rt_w1d_fmt_tag_len",
                [sym("data"), "rt_d_fmt_u8v_pfx"],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
              ]
            ],
            [sym("if"), [sym("=="), sym("sub"), 176n], [sym("ret"), [sym("data"), "rt_d_fmt_fut"]]],
            [
              sym("if"),
              [sym("=="), sym("sub"), 72n],
              [
                sym("let*"),
                [
                  [sym("pv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]],
                  [sym("ns"), sym("val"), [sym("call"), "rt_w1d_u64_to_str", [sym("shr"), sym("pv"), 32n]]],
                  [sym("ls"), sym("val"), [sym("call"), "rt_w1d_u64_to_str", [sym("and"), sym("pv"), 4294967295n]]],
                  [
                    sym("s1"),
                    sym("val"),
                    [sym("call"), "rt_str_append2", [sym("data"), "rt_d_fmt_pid_pfx"], sym("ns")]
                  ],
                  [sym("s2"), sym("val"), [sym("call"), "rt_str_append2", sym("s1"), [sym("data"), "rt_d_fmt_dotch"]]],
                  [sym("s3"), sym("val"), [sym("call"), "rt_str_append2", sym("s2"), sym("ls")]]
                ],
                [sym("tailcall"), "rt_str_append2", sym("s3"), [sym("data"), "rt_d_fmt_gt"]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 104n],
              [
                sym("let"),
                [
                  [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]],
                  [sym("rchunks"), sym("val"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_vec_open"], [null]]],
                  [sym("tot"), sym("i64"), 2n],
                  [sym("i"), sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("n")],
                  [
                    sym("if"),
                    [sym(">"), sym("i"), 0n],
                    [
                      sym("progn"),
                      [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_sp"], sym("rchunks")]],
                      [sym("set!"), sym("tot"), [sym("+"), sym("tot"), 1n]]
                    ]
                  ],
                  [
                    sym("let*"),
                    [
                      [
                        sym("el"),
                        sym("val"),
                        [
                          sym("loadx"),
                          sym("val"),
                          [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("x")], 5n]],
                          sym("i"),
                          8n,
                          16n
                        ]
                      ],
                      [sym("es"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("el")]]
                    ],
                    [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", sym("es"), sym("rchunks")]],
                    [
                      sym("set!"),
                      sym("tot"),
                      [
                        sym("+"),
                        sym("tot"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("es")], 2n]], 8n]
                      ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ]
                ],
                [
                  sym("set!"),
                  sym("rchunks"),
                  [sym("call"), "rt_b_cons", [sym("data"), "rt_d_rparen"], sym("rchunks")]
                ],
                [sym("tailcall"), "rt_w1d_join_rev_chunks", sym("rchunks"), [sym("+"), sym("tot"), 1n]]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("sub"), 120n], [sym("=="), sym("sub"), 152n]],
              [
                sym("let"),
                [
                  [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 8n], 3n]],
                  [sym("rchunks"), sym("val"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_vec_open"], [null]]],
                  [sym("tot"), sym("i64"), 2n],
                  [sym("i"), sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("n")],
                  [
                    sym("if"),
                    [sym(">"), sym("i"), 0n],
                    [
                      sym("progn"),
                      [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_sp"], sym("rchunks")]],
                      [sym("set!"), sym("tot"), [sym("+"), sym("tot"), 1n]]
                    ]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("oc"), sym("i64"), [sym("-"), [sym("val->i64"), sym("x")], 5n]],
                      [
                        sym("el"),
                        sym("val"),
                        [
                          sym("if"),
                          [sym("=="), sym("i"), 0n],
                          [sym("load"), sym("val"), [sym("i64->ptr"), sym("oc")], 8n],
                          [
                            sym("if"),
                            [sym("=="), sym("sub"), 120n],
                            [
                              sym("call"),
                              "rt_f64_box",
                              [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8n, 8n]
                            ],
                            [
                              sym("call"),
                              "rt_w1d_i64_to_val",
                              [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8n, 8n]
                            ]
                          ]
                        ]
                      ],
                      [sym("es"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("el")]]
                    ],
                    [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", sym("es"), sym("rchunks")]],
                    [
                      sym("set!"),
                      sym("tot"),
                      [
                        sym("+"),
                        sym("tot"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("es")], 2n]], 8n]
                      ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ]
                ],
                [
                  sym("set!"),
                  sym("rchunks"),
                  [sym("call"), "rt_b_cons", [sym("data"), "rt_d_rparen"], sym("rchunks")]
                ],
                [sym("tailcall"), "rt_w1d_join_rev_chunks", sym("rchunks"), [sym("+"), sym("tot"), 1n]]
              ]
            ]
          ]
        ],
        [sym("ret"), [sym("data"), "rt_d_obj_str"]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_format_sexp",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("=="), [sym("and"), [sym("val->i64"), sym("x")], 7n], 1n],
        [sym("tailcall"), "rt_w1d_fmt_list", sym("x")]
      ],
      [sym("tailcall"), "rt_w1d_fmt_inner", sym("x")]
    ],
    [
      sym("routine"),
      "rt_b_str",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [sym("if"), [sym("=="), sym("tg"), 2n], [sym("ret"), sym("x")]],
        [sym("if"), [sym("=="), sym("tg"), 0n], [sym("tailcall"), "rt_b_number_to_string", sym("x")]],
        [sym("if"), [sym("=="), sym("tg"), 6n], [sym("tailcall"), "rt_b_number_to_string", sym("x")]],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("tg"), 3n], [sym("=="), sym("w"), 7n]],
          [sym("tailcall"), "rt_b_symbol_to_string", sym("x")]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let"),
            [
              [
                sym("sub"),
                sym("i64"),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
              ]
            ],
            [sym("if"), [sym("=="), sym("sub"), 200n], [sym("tailcall"), "rt_b_slice_to_string", sym("x")]],
            [
              sym("if"),
              [sym("=="), sym("sub"), 216n],
              [sym("ret"), [sym("call-rt"), "rt_b_f64_to_str", sym("x")]]
            ]
          ]
        ],
        [sym("tailcall"), "rt_b_format_sexp", sym("x")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_sym",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), [sym("val->i64"), sym("x")], 7n]]],
        [sym("if"), [sym("=="), sym("tg"), 3n], [sym("ret"), sym("x")]],
        [sym("if"), [sym("=="), sym("tg"), 2n], [sym("tailcall"), "rt_b_string_to_symbol", sym("x")]],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let"),
            [
              [
                sym("sub"),
                sym("i64"),
                [
                  sym("and"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("x")], 5n]], 0n],
                  248n
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("sub"), 200n], [sym("tailcall"), "rt_b_slice_to_symbol", sym("x")]]
          ]
        ],
        [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_sym"], [sym("val->i64"), sym("x")]],
        [sym("ret"), [null]]
      ]
    ]
  ];
}

/**
 * Builds an x86-64 elementwise kernel d[i] = x[i] OP y[i] (or x[i] OP s, s broadcast from the expression `bcast` over
 * the f64 param sc) over n lanes: four W-byte vector steps per iteration, single vector steps, then scalar lanes via
 * `tail`. W = 32 (AVX/AVX2, ending in vzeroupper) or 16 (SSE2); per-lane ops make every width match the portable code.
 * The 16-byte body is also the AArch64 arm (NEON).
 */
export function xaAirRtW1dX64EwRoutine(rname: unknown, vop: unknown, vt: unknown, w: unknown, shGrp: unknown, shVec: unknown, msk: unknown, esz: unknown, bcast: unknown, tail_2: unknown): unknown {
  const step = (
    al_truthy(bcast)
      ? [
        sym("vstore"),
        vt,
        sym("d"),
        sym("off"),
        [vop, [sym("vload"), vt, sym("x"), sym("off")], sym("vs")]
      ]
      : [
        sym("vstore"),
        vt,
        sym("d"),
        sym("off"),
        [vop, [sym("vload"), vt, sym("x"), sym("off")], [sym("vload"), vt, sym("y"), sym("off")]]
      ]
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
      ? [
        [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), esz]],
        [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), esz]]
      ]
      : [
        [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), esz]],
        [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), esz]],
        [sym("set!"), sym("y"), [sym("ptr+"), sym("y"), esz]]
      ]
  );
  const grpLoop = append(
    [sym("while"), [sym(">"), sym("k"), 0n], s0, s1, s2, s3],
    append(
      xaAirRtW1dX64SubstSymList(adv4, sym("grp"), (4n * w)),
      [[sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]]
    )
  );
  const vecLoop = append(
    [sym("while"), [sym(">"), sym("k"), 0n], s0],
    append(
      xaAirRtW1dX64SubstSymList(adv1, sym("vw"), w),
      [[sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]]
    )
  );
  const tailLoop = append(
    [sym("while"), [sym(">"), sym("k"), 0n], tail_2],
    append(adve, [[sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]])
  );
  const vsBind = (al_truthy(bcast) ? [[sym("vs"), vt, [sym("vbcast"), vt, bcast]]] : null);
  const body = append(
    [
      [sym("set!"), sym("k"), [sym("shr"), sym("n"), shGrp]],
      grpLoop,
      [sym("set!"), sym("k"), [sym("and"), [sym("shr"), sym("n"), shVec], 3n]],
      vecLoop
    ],
    append(
      ((w === 32n) ? [[sym("vzeroupper")]] : null),
      [[sym("set!"), sym("k"), [sym("and"), sym("n"), msk]], tailLoop, [sym("ret")]]
    )
  );
  const params = (
    al_truthy(bcast)
      ? [[sym("dp"), sym("i64")], [sym("xp"), sym("i64")], [sym("n"), sym("i64")], [sym("sc"), sym("f64")]]
      : [[sym("dp"), sym("i64")], [sym("xp"), sym("i64")], [sym("yp"), sym("i64")], [sym("n"), sym("i64")]]
  );
  const binds = append(
    [
      [sym("d"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
      [sym("x"), sym("ptr"), [sym("i64->ptr"), sym("xp")]]
    ],
    append(
      (al_truthy(bcast) ? null : [[sym("y"), sym("ptr"), [sym("i64->ptr"), sym("yp")]]]),
      append([[sym("k"), sym("i64"), 0n]], vsBind)
    )
  );
  return [
    sym("routine"),
    rname,
    params,
    sym("->"),
    null,
    [sym("attrs"), sym("noguard")],
    cons(
      sym("impl"),
      cons(
        [sym("x86-64"), cons(sym("let"), cons(binds, body))],
        (
          (w === 16n)
            ? [[sym("aarch64"), cons(sym("let"), cons(binds, body))], [sym("portable"), [sym("ret")]]]
            : [[sym("portable"), [sym("ret")]]]
        )
      )
    )
  ];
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
    ]),
    xaAirRtW1dX64EwRoutine("rt_w1x_f64_add_sse", sym("vadd"), [sym("vec"), sym("f64"), 2n], 16n, 3n, 1n, 1n, 8n, null, [
      sym("store"),
      sym("f64"),
      sym("d"),
      0n,
      [sym("fadd"), [sym("load"), sym("f64"), sym("x"), 0n], [sym("load"), sym("f64"), sym("y"), 0n]]
    ]),
    xaAirRtW1dX64EwRoutine("rt_w1x_f64_mul_avx", sym("vmul"), [sym("vec"), sym("f64"), 4n], 32n, 4n, 2n, 3n, 8n, null, [
      sym("store"),
      sym("f64"),
      sym("d"),
      0n,
      [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 0n], [sym("load"), sym("f64"), sym("y"), 0n]]
    ]),
    xaAirRtW1dX64EwRoutine("rt_w1x_f64_mul_sse", sym("vmul"), [sym("vec"), sym("f64"), 2n], 16n, 3n, 1n, 1n, 8n, null, [
      sym("store"),
      sym("f64"),
      sym("d"),
      0n,
      [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 0n], [sym("load"), sym("f64"), sym("y"), 0n]]
    ]),
    xaAirRtW1dX64EwRoutine("rt_w1x_f64_scale_avx", sym("vmul"), [sym("vec"), sym("f64"), 4n], 32n, 4n, 2n, 3n, 8n, sym("sc"), [
      sym("store"),
      sym("f64"),
      sym("d"),
      0n,
      [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 0n], sym("sc")]
    ]),
    xaAirRtW1dX64EwRoutine("rt_w1x_f64_scale_sse", sym("vmul"), [sym("vec"), sym("f64"), 2n], 16n, 3n, 1n, 1n, 8n, sym("sc"), [
      sym("store"),
      sym("f64"),
      sym("d"),
      0n,
      [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 0n], sym("sc")]
    ]),
    xaAirRtW1dX64EwRoutine("rt_w1x_f32_add_avx", sym("vadd"), [sym("vec"), sym("f32"), 8n], 32n, 5n, 3n, 7n, 4n, null, [
      sym("store"),
      sym("f32"),
      sym("d"),
      0n,
      [sym("f32-add"), [sym("load"), sym("f32"), sym("x"), 0n], [sym("load"), sym("f32"), sym("y"), 0n]]
    ]),
    xaAirRtW1dX64EwRoutine("rt_w1x_f32_add_sse", sym("vadd"), [sym("vec"), sym("f32"), 4n], 16n, 4n, 2n, 3n, 4n, null, [
      sym("store"),
      sym("f32"),
      sym("d"),
      0n,
      [sym("f32-add"), [sym("load"), sym("f32"), sym("x"), 0n], [sym("load"), sym("f32"), sym("y"), 0n]]
    ]),
    xaAirRtW1dX64EwRoutine("rt_w1x_f32_scale_avx", sym("vmul"), [sym("vec"), sym("f32"), 8n], 32n, 5n, 3n, 7n, 4n, [sym("f64->f32"), sym("sc")], [
      sym("store"),
      sym("f32"),
      sym("d"),
      0n,
      [sym("f32-mul"), [sym("load"), sym("f32"), sym("x"), 0n], [sym("f64->f32"), sym("sc")]]
    ]),
    xaAirRtW1dX64EwRoutine("rt_w1x_f32_scale_sse", sym("vmul"), [sym("vec"), sym("f32"), 4n], 16n, 4n, 2n, 3n, 4n, [sym("f64->f32"), sym("sc")], [
      sym("store"),
      sym("f32"),
      sym("d"),
      0n,
      [sym("f32-mul"), [sym("load"), sym("f32"), sym("x"), 0n], [sym("f64->f32"), sym("sc")]]
    ]),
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
    ]),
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
    ])
  ];
}

/** Names of the 16-byte SSE2 kernels whose x86-64 body is also their AArch64 (NEON) arm, unchanged. */
export function xaAirRtW1dA64Shared(): unknown {
  return ["rt_w1x_f64_sum_sse", "rt_w1x_f64_dot_sse", "rt_w1x_f64_axpy_sse"];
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
    return xaAirRtW1dShareX64Arms(names, tail(forms), cons((al_truthy(xaAirRtW1dInListP(nth(1n, f), names)) ? xaAirRtW1dAddA64Arm(f) : f), acc));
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
    throw new Error(("xa-air-rt-w1d: cannot share the x86-64 arm of " + String(nth(1n, f))));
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

/**
 * Returns the register-resident SIMD kernels behind the f64/f32/i32/u8 vector primitives and byte scans. Each keeps the
 * exact lane grouping and reduction order of its portable caller (and of the legacy x86-64 runtime), so results are
 * bit-identical; 256-bit (AVX2) regions end in a single vzeroupper. AArch64 mirrors the AVX2+FMA order
 * (rt_has_avx2_fma = 1): the `_avx` routines carry 128-bit NEON arms of the same order and the 16-byte SSE2 bodies
 * double as NEON arms (xa-air-rt-w1d-a64-shared). Only the x86-64 and aarch64 arms of the callers' `impl` forms reach
 * them, so their portable arms are unreachable stubs.
 */
export function xaAirRtW1dX64SimdRoutines(): unknown {
  return xaAppendFast(
    xaAirRtW1dX64EwRoutines(),
    xaAirRtW1dShareX64Arms(xaAirRtW1dA64Shared(), [
      [
        sym("routine"),
        "rt_w1x_f64_sum_avx",
        [[sym("p"), sym("ptr")], [sym("m"), sym("i64")]],
        sym("->"),
        [sym("f64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("let"),
              [
                [sym("y0"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
                [sym("y1"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
                [sym("y2"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
                [sym("y3"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
                [sym("cur"), sym("ptr"), sym("p")],
                [sym("k"), sym("i64"), 0n],
                [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16n]],
                [sym("lim32"), sym("i64"), [sym("and"), sym("m"), -32n]],
                [sym("res"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("lim32")],
                [
                  sym("set!"),
                  sym("y0"),
                  [sym("vadd"), sym("y0"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cur"), 0n]]
                ],
                [
                  sym("set!"),
                  sym("y1"),
                  [sym("vadd"), sym("y1"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cur"), 32n]]
                ],
                [
                  sym("set!"),
                  sym("y2"),
                  [sym("vadd"), sym("y2"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cur"), 64n]]
                ],
                [
                  sym("set!"),
                  sym("y3"),
                  [sym("vadd"), sym("y3"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cur"), 96n]]
                ],
                [
                  sym("set!"),
                  sym("y0"),
                  [sym("vadd"), sym("y0"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cur"), 128n]]
                ],
                [
                  sym("set!"),
                  sym("y1"),
                  [sym("vadd"), sym("y1"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cur"), 160n]]
                ],
                [
                  sym("set!"),
                  sym("y2"),
                  [sym("vadd"), sym("y2"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cur"), 192n]]
                ],
                [
                  sym("set!"),
                  sym("y3"),
                  [sym("vadd"), sym("y3"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cur"), 224n]]
                ],
                [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 256n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 32n]]
              ],
              [
                sym("if"),
                [sym("<"), sym("k"), sym("lim16")],
                [
                  sym("progn"),
                  [
                    sym("set!"),
                    sym("y0"),
                    [sym("vadd"), sym("y0"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cur"), 0n]]
                  ],
                  [
                    sym("set!"),
                    sym("y1"),
                    [sym("vadd"), sym("y1"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cur"), 32n]]
                  ],
                  [
                    sym("set!"),
                    sym("y2"),
                    [sym("vadd"), sym("y2"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cur"), 64n]]
                  ],
                  [
                    sym("set!"),
                    sym("y3"),
                    [sym("vadd"), sym("y3"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cur"), 96n]]
                  ],
                  [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 128n]],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 16n]]
                ]
              ],
              [sym("set!"), sym("y0"), [sym("vadd"), sym("y0"), sym("y1")]],
              [sym("set!"), sym("y2"), [sym("vadd"), sym("y2"), sym("y3")]],
              [sym("set!"), sym("y0"), [sym("vadd"), sym("y0"), sym("y2")]],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("k"), 4n], sym("m")],
                [
                  sym("set!"),
                  sym("y0"),
                  [sym("vadd"), sym("y0"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cur"), 0n]]
                ],
                [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 32n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
              ],
              [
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
                  sym("let"),
                  [[sym("x"), [sym("vec"), sym("f64"), 2n], [sym("vadd"), sym("lo"), sym("hi")]]],
                  [
                    sym("if"),
                    [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
                    [
                      sym("progn"),
                      [
                        sym("set!"),
                        sym("x"),
                        [sym("vadd"), sym("x"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 0n]]
                      ],
                      [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 16n]],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("res"),
                    [sym("fadd"), [sym("vget"), sym("f64"), sym("x"), 0n], [sym("vget"), sym("f64"), sym("x"), 1n]]
                  ],
                  [
                    sym("if"),
                    [sym("<"), sym("k"), sym("m")],
                    [sym("set!"), sym("res"), [sym("fadd"), sym("res"), [sym("load"), sym("f64"), sym("cur"), 0n]]]
                  ]
                ]
              ],
              [sym("ret"), sym("res")]
            ]
          ],
          [
            sym("aarch64"),
            [
              sym("let"),
              [
                [sym("a0"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("b0"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("a1"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("b1"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("a2"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("b2"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("a3"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("b3"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("cur"), sym("ptr"), sym("p")],
                [sym("k"), sym("i64"), 0n],
                [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16n]],
                [sym("res"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("lim16")],
                [
                  sym("set!"),
                  sym("a0"),
                  [sym("vadd"), sym("a0"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 0n]]
                ],
                [
                  sym("set!"),
                  sym("b0"),
                  [sym("vadd"), sym("b0"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 16n]]
                ],
                [
                  sym("set!"),
                  sym("a1"),
                  [sym("vadd"), sym("a1"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 32n]]
                ],
                [
                  sym("set!"),
                  sym("b1"),
                  [sym("vadd"), sym("b1"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 48n]]
                ],
                [
                  sym("set!"),
                  sym("a2"),
                  [sym("vadd"), sym("a2"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 64n]]
                ],
                [
                  sym("set!"),
                  sym("b2"),
                  [sym("vadd"), sym("b2"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 80n]]
                ],
                [
                  sym("set!"),
                  sym("a3"),
                  [sym("vadd"), sym("a3"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 96n]]
                ],
                [
                  sym("set!"),
                  sym("b3"),
                  [sym("vadd"), sym("b3"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 112n]]
                ],
                [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 128n]],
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
                [
                  sym("set!"),
                  sym("a0"),
                  [sym("vadd"), sym("a0"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 0n]]
                ],
                [
                  sym("set!"),
                  sym("b0"),
                  [sym("vadd"), sym("b0"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 16n]]
                ],
                [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 32n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
              ],
              [
                sym("let"),
                [[sym("x"), [sym("vec"), sym("f64"), 2n], [sym("vadd"), sym("a0"), sym("b0")]]],
                [
                  sym("if"),
                  [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
                  [
                    sym("progn"),
                    [
                      sym("set!"),
                      sym("x"),
                      [sym("vadd"), sym("x"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 0n]]
                    ],
                    [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 16n]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
                  ]
                ],
                [
                  sym("set!"),
                  sym("res"),
                  [sym("fadd"), [sym("vget"), sym("f64"), sym("x"), 0n], [sym("vget"), sym("f64"), sym("x"), 1n]]
                ],
                [
                  sym("if"),
                  [sym("<"), sym("k"), sym("m")],
                  [sym("set!"), sym("res"), [sym("fadd"), sym("res"), [sym("load"), sym("f64"), sym("cur"), 0n]]]
                ]
              ],
              [sym("ret"), sym("res")]
            ]
          ],
          [sym("portable"), [sym("ret"), [sym("f"), 0.0]]]
        ]
      ],
      [
        sym("routine"),
        "rt_w1x_f64_sum_sse",
        [[sym("p"), sym("ptr")], [sym("m"), sym("i64")]],
        sym("->"),
        [sym("f64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("let"),
              [
                [sym("x0"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("x1"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("x2"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("x3"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("cur"), sym("ptr"), sym("p")],
                [sym("k"), sym("i64"), 0n],
                [sym("lim8"), sym("i64"), [sym("and"), sym("m"), -8n]],
                [sym("res"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("lim8")],
                [
                  sym("set!"),
                  sym("x0"),
                  [sym("vadd"), sym("x0"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 0n]]
                ],
                [
                  sym("set!"),
                  sym("x1"),
                  [sym("vadd"), sym("x1"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 16n]]
                ],
                [
                  sym("set!"),
                  sym("x2"),
                  [sym("vadd"), sym("x2"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 32n]]
                ],
                [
                  sym("set!"),
                  sym("x3"),
                  [sym("vadd"), sym("x3"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 48n]]
                ],
                [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 64n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
              ],
              [sym("set!"), sym("x0"), [sym("vadd"), sym("x0"), sym("x1")]],
              [sym("set!"), sym("x2"), [sym("vadd"), sym("x2"), sym("x3")]],
              [sym("set!"), sym("x0"), [sym("vadd"), sym("x0"), sym("x2")]],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
                [
                  sym("set!"),
                  sym("x0"),
                  [sym("vadd"), sym("x0"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 0n]]
                ],
                [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 16n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
              ],
              [
                sym("set!"),
                sym("res"),
                [sym("fadd"), [sym("vget"), sym("f64"), sym("x0"), 0n], [sym("vget"), sym("f64"), sym("x0"), 1n]]
              ],
              [
                sym("if"),
                [sym("<"), sym("k"), sym("m")],
                [sym("set!"), sym("res"), [sym("fadd"), sym("res"), [sym("load"), sym("f64"), sym("cur"), 0n]]]
              ],
              [sym("ret"), sym("res")]
            ]
          ],
          [sym("portable"), [sym("ret"), [sym("f"), 0.0]]]
        ]
      ],
      [
        sym("routine"),
        "rt_w1x_f64_dot_avx",
        [[sym("pa"), sym("ptr")], [sym("pb"), sym("ptr")], [sym("m"), sym("i64")]],
        sym("->"),
        [sym("f64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("let"),
              [
                [sym("y0"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
                [sym("y1"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
                [sym("y2"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
                [sym("y3"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
                [sym("ca"), sym("ptr"), sym("pa")],
                [sym("cb"), sym("ptr"), sym("pb")],
                [sym("k"), sym("i64"), 0n],
                [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16n]],
                [sym("lim32"), sym("i64"), [sym("and"), sym("m"), -32n]],
                [sym("res"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("lim32")],
                [
                  sym("set!"),
                  sym("y0"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 0n],
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 0n],
                    sym("y0")
                  ]
                ],
                [
                  sym("set!"),
                  sym("y1"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 32n],
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 32n],
                    sym("y1")
                  ]
                ],
                [
                  sym("set!"),
                  sym("y2"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 64n],
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 64n],
                    sym("y2")
                  ]
                ],
                [
                  sym("set!"),
                  sym("y3"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 96n],
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 96n],
                    sym("y3")
                  ]
                ],
                [
                  sym("set!"),
                  sym("y0"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 128n],
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 128n],
                    sym("y0")
                  ]
                ],
                [
                  sym("set!"),
                  sym("y1"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 160n],
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 160n],
                    sym("y1")
                  ]
                ],
                [
                  sym("set!"),
                  sym("y2"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 192n],
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 192n],
                    sym("y2")
                  ]
                ],
                [
                  sym("set!"),
                  sym("y3"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 224n],
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 224n],
                    sym("y3")
                  ]
                ],
                [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 256n]],
                [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 256n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 32n]]
              ],
              [
                sym("if"),
                [sym("<"), sym("k"), sym("lim16")],
                [
                  sym("progn"),
                  [
                    sym("set!"),
                    sym("y0"),
                    [
                      sym("vfma"),
                      [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 0n],
                      [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 0n],
                      sym("y0")
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("y1"),
                    [
                      sym("vfma"),
                      [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 32n],
                      [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 32n],
                      sym("y1")
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("y2"),
                    [
                      sym("vfma"),
                      [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 64n],
                      [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 64n],
                      sym("y2")
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("y3"),
                    [
                      sym("vfma"),
                      [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 96n],
                      [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 96n],
                      sym("y3")
                    ]
                  ],
                  [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 128n]],
                  [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 128n]],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 16n]]
                ]
              ],
              [sym("set!"), sym("y0"), [sym("vadd"), sym("y0"), sym("y1")]],
              [sym("set!"), sym("y2"), [sym("vadd"), sym("y2"), sym("y3")]],
              [sym("set!"), sym("y0"), [sym("vadd"), sym("y0"), sym("y2")]],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("k"), 4n], sym("m")],
                [
                  sym("set!"),
                  sym("y0"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 0n],
                    [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 0n],
                    sym("y0")
                  ]
                ],
                [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 32n]],
                [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 32n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
              ],
              [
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
                  sym("let"),
                  [[sym("x"), [sym("vec"), sym("f64"), 2n], [sym("vadd"), sym("lo"), sym("hi")]]],
                  [
                    sym("if"),
                    [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
                    [
                      sym("progn"),
                      [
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
                      ],
                      [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16n]],
                      [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16n]],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("res"),
                    [sym("fadd"), [sym("vget"), sym("f64"), sym("x"), 0n], [sym("vget"), sym("f64"), sym("x"), 1n]]
                  ],
                  [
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
                ]
              ],
              [sym("ret"), sym("res")]
            ]
          ],
          [
            sym("aarch64"),
            [
              sym("let"),
              [
                [sym("a0"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("b0"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("a1"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("b1"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("a2"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("b2"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("a3"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("b3"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("ca"), sym("ptr"), sym("pa")],
                [sym("cb"), sym("ptr"), sym("pb")],
                [sym("k"), sym("i64"), 0n],
                [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16n]],
                [sym("res"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("lim16")],
                [
                  sym("set!"),
                  sym("a0"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 0n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 0n],
                    sym("a0")
                  ]
                ],
                [
                  sym("set!"),
                  sym("b0"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 16n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 16n],
                    sym("b0")
                  ]
                ],
                [
                  sym("set!"),
                  sym("a1"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 32n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 32n],
                    sym("a1")
                  ]
                ],
                [
                  sym("set!"),
                  sym("b1"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 48n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 48n],
                    sym("b1")
                  ]
                ],
                [
                  sym("set!"),
                  sym("a2"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 64n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 64n],
                    sym("a2")
                  ]
                ],
                [
                  sym("set!"),
                  sym("b2"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 80n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 80n],
                    sym("b2")
                  ]
                ],
                [
                  sym("set!"),
                  sym("a3"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 96n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 96n],
                    sym("a3")
                  ]
                ],
                [
                  sym("set!"),
                  sym("b3"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 112n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 112n],
                    sym("b3")
                  ]
                ],
                [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 128n]],
                [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 128n]],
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
                [
                  sym("set!"),
                  sym("a0"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 0n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 0n],
                    sym("a0")
                  ]
                ],
                [
                  sym("set!"),
                  sym("b0"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 16n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 16n],
                    sym("b0")
                  ]
                ],
                [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 32n]],
                [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 32n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
              ],
              [
                sym("let"),
                [[sym("x"), [sym("vec"), sym("f64"), 2n], [sym("vadd"), sym("a0"), sym("b0")]]],
                [
                  sym("if"),
                  [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
                  [
                    sym("progn"),
                    [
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
                    ],
                    [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16n]],
                    [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16n]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
                  ]
                ],
                [
                  sym("set!"),
                  sym("res"),
                  [sym("fadd"), [sym("vget"), sym("f64"), sym("x"), 0n], [sym("vget"), sym("f64"), sym("x"), 1n]]
                ],
                [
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
              ],
              [sym("ret"), sym("res")]
            ]
          ],
          [sym("portable"), [sym("ret"), [sym("f"), 0.0]]]
        ]
      ],
      [
        sym("routine"),
        "rt_w1x_f64_dot_sse",
        [[sym("pa"), sym("ptr")], [sym("pb"), sym("ptr")], [sym("m"), sym("i64")]],
        sym("->"),
        [sym("f64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("let"),
              [
                [sym("x0"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("x1"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("x2"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("x3"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("ca"), sym("ptr"), sym("pa")],
                [sym("cb"), sym("ptr"), sym("pb")],
                [sym("k"), sym("i64"), 0n],
                [sym("lim8"), sym("i64"), [sym("and"), sym("m"), -8n]],
                [sym("res"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("lim8")],
                [
                  sym("set!"),
                  sym("x0"),
                  [
                    sym("vadd"),
                    sym("x0"),
                    [
                      sym("vmul"),
                      [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 0n],
                      [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 0n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("x1"),
                  [
                    sym("vadd"),
                    sym("x1"),
                    [
                      sym("vmul"),
                      [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 16n],
                      [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 16n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("x2"),
                  [
                    sym("vadd"),
                    sym("x2"),
                    [
                      sym("vmul"),
                      [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 32n],
                      [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 32n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("x3"),
                  [
                    sym("vadd"),
                    sym("x3"),
                    [
                      sym("vmul"),
                      [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 48n],
                      [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 48n]
                    ]
                  ]
                ],
                [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 64n]],
                [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 64n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
              ],
              [sym("set!"), sym("x0"), [sym("vadd"), sym("x0"), sym("x1")]],
              [sym("set!"), sym("x2"), [sym("vadd"), sym("x2"), sym("x3")]],
              [sym("set!"), sym("x0"), [sym("vadd"), sym("x0"), sym("x2")]],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
                [
                  sym("set!"),
                  sym("x0"),
                  [
                    sym("vadd"),
                    sym("x0"),
                    [
                      sym("vmul"),
                      [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 0n],
                      [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 0n]
                    ]
                  ]
                ],
                [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16n]],
                [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
              ],
              [
                sym("set!"),
                sym("res"),
                [sym("fadd"), [sym("vget"), sym("f64"), sym("x0"), 0n], [sym("vget"), sym("f64"), sym("x0"), 1n]]
              ],
              [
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
              ],
              [sym("ret"), sym("res")]
            ]
          ],
          [sym("portable"), [sym("ret"), [sym("f"), 0.0]]]
        ]
      ],
      [
        sym("routine"),
        "rt_w1x_f64_axpy_avx",
        [
          [sym("dp"), sym("i64")],
          [sym("px"), sym("i64")],
          [sym("py"), sym("i64")],
          [sym("nf"), sym("i64")],
          [sym("nu"), sym("i64")],
          [sym("sc"), sym("f64")]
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
              [sym("ret")]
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
              [sym("ret")]
            ]
          ],
          [sym("portable"), [sym("ret")]]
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
          [sym("sc"), sym("f64")]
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
              [sym("ret")]
            ]
          ],
          [sym("portable"), [sym("ret")]]
        ]
      ],
      [
        sym("routine"),
        "rt_w1x_f32_sum_avx",
        [[sym("p"), sym("i64")], [sym("m"), sym("i64")]],
        sym("->"),
        [sym("f64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("let"),
              [
                [sym("y0"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
                [sym("y1"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
                [sym("y2"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
                [sym("y3"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
                [sym("cur"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                [sym("k"), sym("i64"), 0n],
                [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16n]],
                [sym("lim32"), sym("i64"), [sym("and"), sym("m"), -32n]],
                [sym("acc"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("lim32")],
                [
                  sym("set!"),
                  sym("y0"),
                  [
                    sym("vadd"),
                    sym("y0"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cur"), 0n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("y1"),
                  [
                    sym("vadd"),
                    sym("y1"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cur"), 16n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("y2"),
                  [
                    sym("vadd"),
                    sym("y2"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cur"), 32n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("y3"),
                  [
                    sym("vadd"),
                    sym("y3"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cur"), 48n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("y0"),
                  [
                    sym("vadd"),
                    sym("y0"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cur"), 64n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("y1"),
                  [
                    sym("vadd"),
                    sym("y1"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cur"), 80n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("y2"),
                  [
                    sym("vadd"),
                    sym("y2"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cur"), 96n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("y3"),
                  [
                    sym("vadd"),
                    sym("y3"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cur"), 112n]
                    ]
                  ]
                ],
                [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 128n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 32n]]
              ],
              [
                sym("if"),
                [sym("<"), sym("k"), sym("lim16")],
                [
                  sym("progn"),
                  [
                    sym("set!"),
                    sym("y0"),
                    [
                      sym("vadd"),
                      sym("y0"),
                      [
                        sym("vwiden"),
                        [sym("vec"), sym("f64"), 4n],
                        [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cur"), 0n]
                      ]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("y1"),
                    [
                      sym("vadd"),
                      sym("y1"),
                      [
                        sym("vwiden"),
                        [sym("vec"), sym("f64"), 4n],
                        [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cur"), 16n]
                      ]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("y2"),
                    [
                      sym("vadd"),
                      sym("y2"),
                      [
                        sym("vwiden"),
                        [sym("vec"), sym("f64"), 4n],
                        [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cur"), 32n]
                      ]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("y3"),
                    [
                      sym("vadd"),
                      sym("y3"),
                      [
                        sym("vwiden"),
                        [sym("vec"), sym("f64"), 4n],
                        [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cur"), 48n]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 64n]],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 16n]]
                ]
              ],
              [sym("set!"), sym("y0"), [sym("vadd"), sym("y0"), sym("y1")]],
              [sym("set!"), sym("y2"), [sym("vadd"), sym("y2"), sym("y3")]],
              [sym("set!"), sym("y0"), [sym("vadd"), sym("y0"), sym("y2")]],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("k"), 4n], sym("m")],
                [
                  sym("set!"),
                  sym("y0"),
                  [
                    sym("vadd"),
                    sym("y0"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cur"), 0n]
                    ]
                  ]
                ],
                [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 16n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
              ],
              [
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
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("m")],
                [
                  sym("set!"),
                  sym("acc"),
                  [sym("fadd"), sym("acc"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("cur"), 0n]]]
                ],
                [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 4n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
              ],
              [sym("ret"), sym("acc")]
            ]
          ],
          [
            sym("aarch64"),
            [
              sym("let"),
              [
                [sym("a0"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("b0"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("a1"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("b1"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("a2"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("b2"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("a3"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("b3"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("cur"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                [sym("k"), sym("i64"), 0n],
                [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16n]],
                [sym("acc"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("lim16")],
                [
                  sym("set!"),
                  sym("a0"),
                  [
                    sym("vadd"),
                    sym("a0"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cur"), 0n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("b0"),
                  [
                    sym("vadd"),
                    sym("b0"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cur"), 8n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("a1"),
                  [
                    sym("vadd"),
                    sym("a1"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cur"), 16n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("b1"),
                  [
                    sym("vadd"),
                    sym("b1"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cur"), 24n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("a2"),
                  [
                    sym("vadd"),
                    sym("a2"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cur"), 32n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("b2"),
                  [
                    sym("vadd"),
                    sym("b2"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cur"), 40n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("a3"),
                  [
                    sym("vadd"),
                    sym("a3"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cur"), 48n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("b3"),
                  [
                    sym("vadd"),
                    sym("b3"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cur"), 56n]
                    ]
                  ]
                ],
                [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 64n]],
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
                [
                  sym("set!"),
                  sym("a0"),
                  [
                    sym("vadd"),
                    sym("a0"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cur"), 0n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("b0"),
                  [
                    sym("vadd"),
                    sym("b0"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cur"), 8n]
                    ]
                  ]
                ],
                [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 16n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
              ],
              [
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
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("m")],
                [
                  sym("set!"),
                  sym("acc"),
                  [sym("fadd"), sym("acc"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("cur"), 0n]]]
                ],
                [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 4n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
              ],
              [sym("ret"), sym("acc")]
            ]
          ],
          [sym("portable"), [sym("ret"), [sym("f"), 0.0]]]
        ]
      ],
      [
        sym("routine"),
        "rt_w1x_f32_dot_avx",
        [[sym("pa"), sym("i64")], [sym("pb"), sym("i64")], [sym("m"), sym("i64")]],
        sym("->"),
        [sym("f64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("let"),
              [
                [sym("y0"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
                [sym("y1"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
                [sym("y2"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
                [sym("y3"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
                [sym("ca"), sym("ptr"), [sym("i64->ptr"), sym("pa")]],
                [sym("cb"), sym("ptr"), [sym("i64->ptr"), sym("pb")]],
                [sym("k"), sym("i64"), 0n],
                [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16n]],
                [sym("lim32"), sym("i64"), [sym("and"), sym("m"), -32n]],
                [sym("acc"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("lim32")],
                [
                  sym("set!"),
                  sym("y0"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("ca"), 0n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cb"), 0n]
                    ],
                    sym("y0")
                  ]
                ],
                [
                  sym("set!"),
                  sym("y1"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("ca"), 16n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cb"), 16n]
                    ],
                    sym("y1")
                  ]
                ],
                [
                  sym("set!"),
                  sym("y2"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("ca"), 32n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cb"), 32n]
                    ],
                    sym("y2")
                  ]
                ],
                [
                  sym("set!"),
                  sym("y3"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("ca"), 48n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cb"), 48n]
                    ],
                    sym("y3")
                  ]
                ],
                [
                  sym("set!"),
                  sym("y0"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("ca"), 64n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cb"), 64n]
                    ],
                    sym("y0")
                  ]
                ],
                [
                  sym("set!"),
                  sym("y1"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("ca"), 80n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cb"), 80n]
                    ],
                    sym("y1")
                  ]
                ],
                [
                  sym("set!"),
                  sym("y2"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("ca"), 96n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cb"), 96n]
                    ],
                    sym("y2")
                  ]
                ],
                [
                  sym("set!"),
                  sym("y3"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("ca"), 112n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cb"), 112n]
                    ],
                    sym("y3")
                  ]
                ],
                [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 128n]],
                [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 128n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 32n]]
              ],
              [
                sym("if"),
                [sym("<"), sym("k"), sym("lim16")],
                [
                  sym("progn"),
                  [
                    sym("set!"),
                    sym("y0"),
                    [
                      sym("vfma"),
                      [
                        sym("vwiden"),
                        [sym("vec"), sym("f64"), 4n],
                        [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("ca"), 0n]
                      ],
                      [
                        sym("vwiden"),
                        [sym("vec"), sym("f64"), 4n],
                        [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cb"), 0n]
                      ],
                      sym("y0")
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("y1"),
                    [
                      sym("vfma"),
                      [
                        sym("vwiden"),
                        [sym("vec"), sym("f64"), 4n],
                        [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("ca"), 16n]
                      ],
                      [
                        sym("vwiden"),
                        [sym("vec"), sym("f64"), 4n],
                        [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cb"), 16n]
                      ],
                      sym("y1")
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("y2"),
                    [
                      sym("vfma"),
                      [
                        sym("vwiden"),
                        [sym("vec"), sym("f64"), 4n],
                        [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("ca"), 32n]
                      ],
                      [
                        sym("vwiden"),
                        [sym("vec"), sym("f64"), 4n],
                        [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cb"), 32n]
                      ],
                      sym("y2")
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("y3"),
                    [
                      sym("vfma"),
                      [
                        sym("vwiden"),
                        [sym("vec"), sym("f64"), 4n],
                        [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("ca"), 48n]
                      ],
                      [
                        sym("vwiden"),
                        [sym("vec"), sym("f64"), 4n],
                        [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cb"), 48n]
                      ],
                      sym("y3")
                    ]
                  ],
                  [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 64n]],
                  [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 64n]],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 16n]]
                ]
              ],
              [sym("set!"), sym("y0"), [sym("vadd"), sym("y0"), sym("y1")]],
              [sym("set!"), sym("y2"), [sym("vadd"), sym("y2"), sym("y3")]],
              [sym("set!"), sym("y0"), [sym("vadd"), sym("y0"), sym("y2")]],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("k"), 4n], sym("m")],
                [
                  sym("set!"),
                  sym("y0"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("ca"), 0n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 4n],
                      [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("cb"), 0n]
                    ],
                    sym("y0")
                  ]
                ],
                [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16n]],
                [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
              ],
              [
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
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("m")],
                [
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
                ],
                [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 4n]],
                [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 4n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
              ],
              [sym("ret"), sym("acc")]
            ]
          ],
          [
            sym("aarch64"),
            [
              sym("let"),
              [
                [sym("a0"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("b0"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("a1"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("b1"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("a2"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("b2"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("a3"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("b3"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
                [sym("ca"), sym("ptr"), [sym("i64->ptr"), sym("pa")]],
                [sym("cb"), sym("ptr"), [sym("i64->ptr"), sym("pb")]],
                [sym("k"), sym("i64"), 0n],
                [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16n]],
                [sym("acc"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("lim16")],
                [
                  sym("set!"),
                  sym("a0"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("ca"), 0n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cb"), 0n]
                    ],
                    sym("a0")
                  ]
                ],
                [
                  sym("set!"),
                  sym("b0"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("ca"), 8n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cb"), 8n]
                    ],
                    sym("b0")
                  ]
                ],
                [
                  sym("set!"),
                  sym("a1"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("ca"), 16n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cb"), 16n]
                    ],
                    sym("a1")
                  ]
                ],
                [
                  sym("set!"),
                  sym("b1"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("ca"), 24n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cb"), 24n]
                    ],
                    sym("b1")
                  ]
                ],
                [
                  sym("set!"),
                  sym("a2"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("ca"), 32n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cb"), 32n]
                    ],
                    sym("a2")
                  ]
                ],
                [
                  sym("set!"),
                  sym("b2"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("ca"), 40n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cb"), 40n]
                    ],
                    sym("b2")
                  ]
                ],
                [
                  sym("set!"),
                  sym("a3"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("ca"), 48n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cb"), 48n]
                    ],
                    sym("a3")
                  ]
                ],
                [
                  sym("set!"),
                  sym("b3"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("ca"), 56n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cb"), 56n]
                    ],
                    sym("b3")
                  ]
                ],
                [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 64n]],
                [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 64n]],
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
                [
                  sym("set!"),
                  sym("a0"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("ca"), 0n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cb"), 0n]
                    ],
                    sym("a0")
                  ]
                ],
                [
                  sym("set!"),
                  sym("b0"),
                  [
                    sym("vfma"),
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("ca"), 8n]
                    ],
                    [
                      sym("vwiden"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f32"), 2n], sym("cb"), 8n]
                    ],
                    sym("b0")
                  ]
                ],
                [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16n]],
                [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
              ],
              [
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
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("m")],
                [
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
                ],
                [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 4n]],
                [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 4n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
              ],
              [sym("ret"), sym("acc")]
            ]
          ],
          [sym("portable"), [sym("ret"), [sym("f"), 0.0]]]
        ]
      ],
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
            [
              sym("if"),
              [sym(">="), sym("n"), 16n],
              [
                sym("let"),
                [
                  [sym("a"), sym("ptr"), [sym("i64->ptr"), sym("pa")]],
                  [sym("b"), sym("ptr"), [sym("i64->ptr"), sym("pb")]],
                  [sym("k"), sym("i64"), [sym("shr"), [sym("-"), sym("n"), 1n], 4n]]
                ],
                [
                  sym("if"),
                  [
                    sym("!="),
                    [
                      sym("vmask"),
                      [
                        sym("veq"),
                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("a"), [sym("-"), sym("n"), 16n]],
                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("b"), [sym("-"), sym("n"), 16n]]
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
                        sym("vmask"),
                        [
                          sym("veq"),
                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("a"), 0n],
                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("b"), 0n]
                        ]
                      ],
                      65535n
                    ],
                    [sym("ret"), 0n]
                  ],
                  [sym("set!"), sym("a"), [sym("ptr+"), sym("a"), 16n]],
                  [sym("set!"), sym("b"), [sym("ptr+"), sym("b"), 16n]],
                  [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
                ],
                [sym("ret"), 1n]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("n"), 8n],
              [
                sym("ret"),
                [
                  sym("if"),
                  [
                    sym("and"),
                    [
                      sym("=="),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0n],
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb")], 0n]
                    ],
                    [
                      sym("=="),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa")], [sym("-"), sym("n"), 8n]],
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb")], [sym("-"), sym("n"), 8n]]
                    ]
                  ],
                  1n,
                  0n
                ]
              ]
            ],
            [
              sym("let"),
              [[sym("i"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [
                  sym("if"),
                  [
                    sym("!="),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("pa")], sym("i")]],
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("pb")], sym("i")]]
                  ],
                  [sym("ret"), 0n]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("ret"), 1n]
            ]
          ],
          [sym("portable"), [sym("ret"), 0n]]
        ]
      ],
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
                [sym("k"), sym("i64"), [sym("shr"), [sym("-"), sym("slen"), sym("start")], 6n]]
              ],
              [
                sym("while"),
                [sym(">"), sym("k"), 0n],
                [
                  sym("if"),
                  [
                    sym("!="),
                    [
                      sym("vmask"),
                      [
                        sym("vor"),
                        [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("cur"), 0n], sym("tv")],
                        [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("cur"), 32n], sym("tv")]
                      ]
                    ],
                    0n
                  ],
                  [sym("break")]
                ],
                [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 64n]],
                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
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
        "rt_w1x_find_byte_sse",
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
        ]
      ],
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
                [sym("cur"), sym("ptr"), [sym("ptr+"), sym("sp"), sym("pos")]]
              ],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("pos"), 32n], sym("slen")],
                [
                  sym("let*"),
                  [
                    [
                      sym("v"),
                      [sym("vec"), sym("i8"), 32n],
                      [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("cur"), 0n]
                    ],
                    [
                      sym("m"),
                      sym("i64"),
                      [
                        sym("vmask"),
                        [
                          sym("vor"),
                          [sym("vor"), [sym("veq"), sym("v"), sym("k0")], [sym("veq"), sym("v"), sym("k1")]],
                          [sym("vor"), [sym("veq"), sym("v"), sym("k2")], [sym("veq"), sym("v"), sym("k3")]]
                        ]
                      ]
                    ]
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
                  ]
                ],
                [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 32n]],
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
                      sym("v"),
                      [sym("vec"), sym("i8"), 32n],
                      [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), sym("last")]
                    ],
                    [
                      sym("m"),
                      sym("i64"),
                      [
                        sym("and"),
                        [
                          sym("xor"),
                          [
                            sym("vmask"),
                            [
                              sym("vor"),
                              [sym("vor"), [sym("veq"), sym("v"), sym("k0")], [sym("veq"), sym("v"), sym("k1")]],
                              [sym("vor"), [sym("veq"), sym("v"), sym("k2")], [sym("veq"), sym("v"), sym("k3")]]
                            ]
                          ],
                          sym("all")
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
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
            ]
          ],
          [
            sym("aarch64"),
            [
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
                [
                  sym("let*"),
                  [
                    [
                      sym("v"),
                      [sym("vec"), sym("i8"), 16n],
                      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("cur"), 0n]
                    ],
                    [
                      sym("w"),
                      [sym("vec"), sym("i8"), 16n],
                      [
                        sym("vor"),
                        [sym("vor"), [sym("veq"), sym("v"), sym("k0")], [sym("veq"), sym("v"), sym("k1")]],
                        [sym("vor"), [sym("veq"), sym("v"), sym("k2")], [sym("veq"), sym("v"), sym("k3")]]
                      ]
                    ]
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
                ],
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
                        [
                          sym("xor"),
                          [
                            sym("vmask"),
                            [
                              sym("vor"),
                              [sym("vor"), [sym("veq"), sym("v"), sym("k0")], [sym("veq"), sym("v"), sym("k1")]],
                              [sym("vor"), [sym("veq"), sym("v"), sym("k2")], [sym("veq"), sym("v"), sym("k3")]]
                            ]
                          ],
                          65535n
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
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
            ]
          ],
          [sym("portable"), [sym("ret"), [null]]]
        ]
      ],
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
                [sym("tb"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_delim"]]]],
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
                [
                  sym("k4"),
                  [sym("vec"), sym("i8"), 32n],
                  [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("tb"), 128n]
                ],
                [
                  sym("k5"),
                  [sym("vec"), sym("i8"), 32n],
                  [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("tb"), 160n]
                ],
                [
                  sym("k6"),
                  [sym("vec"), sym("i8"), 32n],
                  [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("tb"), 192n]
                ],
                [
                  sym("k7"),
                  [sym("vec"), sym("i8"), 32n],
                  [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("tb"), 224n]
                ],
                [
                  sym("k8"),
                  [sym("vec"), sym("i8"), 32n],
                  [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("tb"), 256n]
                ],
                [
                  sym("k9"),
                  [sym("vec"), sym("i8"), 32n],
                  [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("tb"), 288n]
                ],
                [
                  sym("k10"),
                  [sym("vec"), sym("i8"), 32n],
                  [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("tb"), 320n]
                ],
                [sym("cur"), sym("ptr"), [sym("ptr+"), sym("sp"), sym("pos")]]
              ],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("pos"), 32n], sym("slen")],
                [
                  sym("let*"),
                  [
                    [
                      sym("v"),
                      [sym("vec"), sym("i8"), 32n],
                      [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("cur"), 0n]
                    ],
                    [sym("acc"), [sym("vec"), sym("i8"), 32n], [sym("veq"), sym("v"), sym("k0")]]
                  ],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k1")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k2")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k3")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k4")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k5")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k6")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k7")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k8")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k9")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k10")]]],
                  [
                    sym("let"),
                    [[sym("m"), sym("i64"), [sym("vmask"), sym("acc")]]],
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
                [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 32n]],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 32n]]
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
                    [sym("acc"), [sym("vec"), sym("i8"), 32n], [sym("veq"), sym("v"), sym("k0")]]
                  ],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k1")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k2")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k3")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k4")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k5")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k6")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k7")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k8")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k9")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k10")]]],
                  [
                    sym("let*"),
                    [
                      [sym("hm"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_hmask"]]]],
                      [
                        sym("m"),
                        sym("i64"),
                        [
                          sym("and"),
                          [sym("vmask"), sym("acc")],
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
                ]
              ],
              [sym("vzeroupper")],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
            ]
          ],
          [
            sym("aarch64"),
            [
              sym("let*"),
              [
                [sym("tb"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_delim"]]]],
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
                [
                  sym("k4"),
                  [sym("vec"), sym("i8"), 16n],
                  [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("tb"), 128n]
                ],
                [
                  sym("k5"),
                  [sym("vec"), sym("i8"), 16n],
                  [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("tb"), 160n]
                ],
                [
                  sym("k6"),
                  [sym("vec"), sym("i8"), 16n],
                  [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("tb"), 192n]
                ],
                [
                  sym("k7"),
                  [sym("vec"), sym("i8"), 16n],
                  [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("tb"), 224n]
                ],
                [
                  sym("k8"),
                  [sym("vec"), sym("i8"), 16n],
                  [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("tb"), 256n]
                ],
                [
                  sym("k9"),
                  [sym("vec"), sym("i8"), 16n],
                  [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("tb"), 288n]
                ],
                [
                  sym("k10"),
                  [sym("vec"), sym("i8"), 16n],
                  [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("tb"), 320n]
                ],
                [sym("cur"), sym("ptr"), [sym("ptr+"), sym("sp"), sym("pos")]]
              ],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("pos"), 16n], sym("slen")],
                [
                  sym("let*"),
                  [
                    [
                      sym("v"),
                      [sym("vec"), sym("i8"), 16n],
                      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("cur"), 0n]
                    ],
                    [sym("acc"), [sym("vec"), sym("i8"), 16n], [sym("veq"), sym("v"), sym("k0")]]
                  ],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k1")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k2")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k3")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k4")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k5")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k6")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k7")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k8")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k9")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k10")]]],
                  [
                    sym("if"),
                    [sym("!="), [sym("vred"), sym("min"), sym("acc")], 0n],
                    [
                      sym("ret"),
                      [
                        sym("fix-word"),
                        [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), [sym("vmask"), sym("acc")]]], 3n]
                      ]
                    ]
                  ]
                ],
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
                    [
                      sym("v"),
                      [sym("vec"), sym("i8"), 16n],
                      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("last")]
                    ],
                    [sym("acc"), [sym("vec"), sym("i8"), 16n], [sym("veq"), sym("v"), sym("k0")]]
                  ],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k1")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k2")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k3")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k4")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k5")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k6")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k7")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k8")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k9")]]],
                  [sym("set!"), sym("acc"), [sym("vor"), sym("acc"), [sym("veq"), sym("v"), sym("k10")]]],
                  [
                    sym("let*"),
                    [
                      [sym("hm"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_hmask"]]]],
                      [
                        sym("m"),
                        sym("i64"),
                        [
                          sym("and"),
                          [sym("vmask"), sym("acc")],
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
                ]
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
            ]
          ],
          [sym("portable"), [sym("ret"), [null]]]
        ]
      ]
    ], null)
  );
}

/** Public export assembling all Wave 1 Data Alien-S v2 routine groups for AIR runtime lowering. */
export function xaAirRtW1dRoutines(): unknown {
  const __th_1 = xaAirRtW1dHelperRoutines();
  const __th_2 = xaAppendFast(xaAirRtW1dMapRoutines(), __th_1);
  const __th_3 = xaAppendFast(xaAirRtW1dSliceRoutines(), __th_2);
  const __th_4 = xaAppendFast(xaAirRtW1dPvecRoutines(), __th_3);
  const __th_5 = xaAppendFast(xaAirRtW1dX64SimdRoutines(), __th_4);
  const __th_6 = xaAppendFast(xaAirRtW1dBytesRoutines(), __th_5);
  const __th_7 = xaAppendFast(xaAirRtW1dCryptoRoutines(), __th_6);
  return xaAppendFast(xaAirRtW1dPolyRoutines(), __th_7);
}


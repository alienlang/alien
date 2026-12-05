// [Alien pure view (ts) | 31 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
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

/** Stage-0 tail-recursive helper extracting fixed-width little-endian bytes from an integer. */
export function xaAirRtW1nU64Bytes(v: unknown, k: unknown, acc: unknown): unknown {
  if ((k <= 0n)) {
    return reverse(acc);
  } else {
    const q = al_div(v, 256n);
    return xaAirRtW1nU64Bytes(q, (k - 1n), cons((v - (q * 256n)), acc));
  }
}

/** Flattens a list of 64-bit unsigned table entries into contiguous little-endian raw bytes. */
export function xaAirRtW1nU64sBytes(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const bs = xaAirRtW1nU64Bytes(head(xs), 8n, null);
    return xaAirRtW1nU64sBytes(tail(xs), xaRevPrepend(bs, acc));
  }
}

/** Returns the Ryu compressed 128-bit positive power-of-5 base table (26 u64 words) for f64 formatting. */
export function xaAirRtW1nRyuBspList(): unknown {
  return [
    0n,
    1152921504606846976n,
    0n,
    1490116119384765625n,
    1032610780636961552n,
    1925929944387235853n,
    7910200175544436838n,
    1244603055572228341n,
    16941905809032713930n,
    1608611746708759036n,
    13024893955298202172n,
    2079081953128979843n,
    6607496772837067824n,
    1343575221513417750n,
    17332926989895652603n,
    1736530273035216783n,
    13037379183483547984n,
    2244412773384604712n,
    1605989338741628675n,
    1450417759929778918n,
    9630225068416591280n,
    1874621017369538693n,
    665883850346957067n,
    1211445438634777304n,
    14931890668723713708n,
    1565756531257009982n
  ];
}

/** Returns the Ryu compressed 128-bit inverse power-of-5 base table (30 u64 words) for f64 formatting. */
export function xaAirRtW1nRyuBinvList(): unknown {
  return [
    1n,
    2305843009213693952n,
    5955668970331000884n,
    1784059615882449851n,
    8982663654677661702n,
    1380349269358112757n,
    7286864317269821294n,
    2135987035920910082n,
    7005857020398200553n,
    1652639921975621497n,
    17965325103354776697n,
    1278668206209430417n,
    8928596168509315048n,
    1978643211784836272n,
    10075671573058298858n,
    1530901034580419511n,
    597001226353042382n,
    1184477304306571148n,
    1527430471115325346n,
    1832889850782397517n,
    12533209867169019542n,
    1418129833677084982n,
    5577825024675947042n,
    2194449627517475473n,
    11006974540203867551n,
    1697873161311732311n,
    10313493231639821582n,
    1313665730009899186n,
    12701016819766672773n,
    2032799256770390445n
  ];
}

/** Returns the Ryu carry/correction words used to reconstruct full-precision positive power-of-5 factors. */
export function xaAirRtW1nRyuCspList(): unknown {
  return [
    0n,
    0n,
    6442779239488946176n,
    6220972010396472661n,
    4635703820235900164n,
    4922510535042617669n,
    4611756388334785872n,
    6149196236022088768n,
    4617668810500292677n,
    5854773340573897045n,
    261n
  ];
}

/** Returns the Ryu carry/correction words used to reconstruct full-precision inverse power-of-5 factors. */
export function xaAirRtW1nRyuCinvList(): unknown {
  return [
    289731507291178324n,
    18018882724040704n,
    4689748411610628096n,
    281767034487892n,
    4899916674825715712n,
    6148821228368249936n,
    4611756388537161044n,
    286972551626753n,
    384307163839943697n,
    4612811919680673024n,
    84148496n
  ];
}

/** Generates exact 64-bit powers of 5 (5^0..5^(n-1)) for Ryu scaling and Eisel-Lemire decimal parsing. */
export function xaAirRtW1nP5ListLoop(n: unknown, cur: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return reverse(acc);
  } else {
    return xaAirRtW1nP5ListLoop((n - 1n), (cur * 5n), cons(cur, acc));
  }
}

/**
 * Cache the first 64 exact Ryu factors per direction. e is the leading power of two in 5^q.
 * Larger exponents still use the compact tables; both paths return the same 125-bit factor.
 */
export function xaAirRtW1nRyuHot(q: unknown, p: unknown, e: unknown, inv: unknown, acc: unknown): unknown {
  if ((q >= 64n)) {
    return reverse(acc);
  } else {
    const v = (
      al_truthy(inv)
        ? (al_div((e * 42535295865117307932921825928971026432n), p) + 1n)
        : al_div((p * 21267647932558653966460912964485513216n), e)
    );
    const u = 18446744073709551616n;
    const next = (p * 5n);
    const e4 = (e * 4n);
    return xaAirRtW1nRyuHot((q + 1n), next, ((next >= (e4 * 2n)) ? (e4 * 2n) : e4), inv, cons(al_div(v, u), cons(al_mod(v, u), acc)));
  }
}

/**
 * Multiplicative-inverse divisibility pairs for 5^p, p = 0..23: (inv(5)^p mod 2^64, floor((2^64 - 1) / 5^p)). A u64 v is
 * a multiple of 5^p exactly when (v * inv) mod 2^64 <= the bound, the O(1) form of Ryu's 5^q trailing-zero loops.
 */
export function xaAirRtW1nP5divList(p: unknown, inv: unknown, p5: unknown, acc: unknown): unknown {
  if ((p > 23n)) {
    return reverse(acc);
  } else {
    return xaAirRtW1nP5divList((p + 1n), al_mod((inv * 14757395258967641293n), 18446744073709551616n), (p5 * 5n), cons(al_div(18446744073709551615n, p5), cons(inv, acc)));
  }
}

/** Returns IEEE-754 bit patterns for exact f64 powers of 10 (10^0..10^22) for fast float conversion. */
export function xaAirRtW1nF64Pow10List(): unknown {
  return [
    4607182418800017408n,
    4621819117588971520n,
    4636737291354636288n,
    4652007308841189376n,
    4666723172467343360n,
    4681608360884174848n,
    4696837146684686336n,
    4711630319722168320n,
    4726483295884279808n,
    4741671816366391296n,
    4756540486875873280n,
    4771362005757984768n,
    4786511204640096256n,
    4801453603149578240n,
    4816244402031689728n,
    4831355200913801216n,
    4846369599423283200n,
    4861130398305394688n,
    4876203697187506176n,
    4891288408196988160n,
    4906019910204099648n,
    4921056587992461136n,
    4936209963552724370n
  ];
}

/**
 * Returns the 20 unsigned 64-bit powers of ten (10^0..10^19) emitted into `rt_d_ryu_pow10_u64`: Ryu digit counts,
 * fraction splits and the floor(log10) of any u64 interval width index it directly.
 */
export function xaAirRtW1nPow10U64List(): unknown {
  return [
    1n,
    10n,
    100n,
    1000n,
    10000n,
    100000n,
    1000000n,
    10000000n,
    100000000n,
    1000000000n,
    10000000000n,
    100000000000n,
    1000000000000n,
    10000000000000n,
    100000000000000n,
    1000000000000000n,
    10000000000000000n,
    100000000000000000n,
    1000000000000000000n,
    10000000000000000000n
  ];
}

/**
 * Builds the raw byte table of 100 pre-allocated 24-byte Alien string heap objects ("0".."99")
 * so rt_b_number_to_string returns static immutable strings with zero nursery allocation for 0..99.
 */
export function xaAirRtW1nI100StrsRev(n: unknown, acc: unknown): unknown {
  if ((n < 0n)) {
    return acc;
  } else {
    const two = al_bool((n >= 10n));
    const q = (al_truthy(two) ? al_div(n, 10n) : 0n);
    const b0 = ((al_truthy(two) ? q : n) + 48n);
    const b1 = (al_truthy(two) ? ((n - (q * 10n)) + 48n) : 0n);
    const slen = (al_truthy(two) ? 2n : 1n);
    const __th_1 = acc;
    const __th_2 = cons(0n, __th_1);
    const __th_3 = cons(0n, __th_2);
    const __th_4 = cons(0n, __th_3);
    const __th_5 = cons(0n, __th_4);
    const __th_6 = cons(0n, __th_5);
    const __th_7 = cons(0n, __th_6);
    const __th_8 = cons(b1, __th_7);
    const __th_9 = cons(b0, __th_8);
    const __th_10 = cons(0n, __th_9);
    const __th_11 = cons(0n, __th_10);
    const __th_12 = cons(0n, __th_11);
    const __th_13 = cons(0n, __th_12);
    const __th_14 = cons(0n, __th_13);
    const __th_15 = cons(0n, __th_14);
    const __th_16 = cons(0n, __th_15);
    const __th_17 = cons(slen, __th_16);
    const __th_18 = cons(0n, __th_17);
    const __th_19 = cons(0n, __th_18);
    const __th_20 = cons(0n, __th_19);
    const __th_21 = cons(0n, __th_20);
    const __th_22 = cons(0n, __th_21);
    const __th_23 = cons(0n, __th_22);
    const __th_24 = cons(24n, __th_23);
    const __th_25 = cons(16n, __th_24);
    return xaAirRtW1nI100StrsRev((n - 1n), __th_25);
  }
}

/**
 * Public export returning Wave 1 Numerics static (data ...) forms: special-float/error strings,
 * cached 0..99 string table, 2-digit decimal pair table, exact f64 powers of 10, and compressed Ryu tables.
 */
export function xaAirRtW1nData(): unknown {
  return [
    [
      sym("data"),
      "rt_d_msg_f64_int",
      "string",
      "f64->int: value is NaN, infinite, or outside the 64-bit integer range\n"
    ],
    [sym("data"), "rt_d_nan", "string", "nan"],
    [sym("data"), "rt_d_inf", "string", "inf"],
    [sym("data"), "rt_d_neg_inf", "string", "-inf"],
    [sym("data"), "rt_d_pos_zero", "string", "0.0"],
    [sym("data"), "rt_d_neg_zero", "string", "-0.0"],
    [sym("data"), "rt_d_zero_str", "string", "0"],
    [sym("data"), "rt_d_w1n_sb_mem", "string", "Sandbox memory limit exceeded"],
    [
      sym("data"),
      "rt_d_digits100",
      "string",
      "00010203040506070809101112131415161718192021222324252627282930313233343536373839404142434445464748495051525354555657585960616263646566676869707172737475767778798081828384858687888990919293949596979899"
    ],
    [sym("data"), "rt_d_w1n_i100_strs", "raw", xaAirRtW1nI100StrsRev(99n, null)],
    [sym("data"), "rt_d_f64_pow10", "raw", xaAirRtW1nU64sBytes(xaAirRtW1nF64Pow10List(), null)],
    [
      sym("data"),
      "rt_d_w1n_ryu_hot_pos",
      "raw",
      xaAirRtW1nU64sBytes(xaAirRtW1nRyuHot(0n, 1n, 1n, null, null), null)
    ],
    [
      sym("data"),
      "rt_d_w1n_ryu_hot_inv",
      "raw",
      xaAirRtW1nU64sBytes(xaAirRtW1nRyuHot(0n, 1n, 1n, true, null), null)
    ],
    [sym("data"), "rt_d_ryu_pow10_u64", "raw", xaAirRtW1nU64sBytes(xaAirRtW1nPow10U64List(), null)],
    [
      sym("data"),
      "rt_d_w1n_p5div",
      "raw",
      xaAirRtW1nU64sBytes(xaAirRtW1nP5divList(0n, 1n, 1n, null), null)
    ],
    [sym("data"), "rt_d_ryu_p5", "raw", xaAirRtW1nU64sBytes(xaAirRtW1nP5ListLoop(26n, 1n, null), null)],
    [sym("data"), "rt_d_ryu_bsp", "raw", xaAirRtW1nU64sBytes(xaAirRtW1nRyuBspList(), null)],
    [sym("data"), "rt_d_ryu_binv", "raw", xaAirRtW1nU64sBytes(xaAirRtW1nRyuBinvList(), null)],
    [sym("data"), "rt_d_ryu_csp", "raw", xaAirRtW1nU64sBytes(xaAirRtW1nRyuCspList(), null)],
    [sym("data"), "rt_d_ryu_cinv", "raw", xaAirRtW1nU64sBytes(xaAirRtW1nRyuCinvList(), null)]
  ];
}

/** Scan a bounded byte span once. A non-fixnum result encodes the first digit's offset and the minus flag. */
export function xaAirRtW1nParseFixnumFastRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1n_parse_fixnum_fast",
    [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [sym("if"), [sym("<="), sym("n"), 0n], [sym("ret"), 0n]],
    [
      sym("let*"),
      [
        [sym("end"), sym("i64"), [sym("+"), sym("buf"), sym("n")]],
        [sym("p"), sym("i64"), sym("buf")],
        [sym("c"), sym("i64"), 0n],
        [sym("mask"), sym("i64"), 0n]
      ],
      [
        sym("while"),
        [sym("u<"), sym("p"), sym("end")],
        [
          sym("set!"),
          sym("c"),
          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0n]]
        ],
        [sym("if"), [sym("u>"), sym("c"), 32n], [sym("break")]],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("c"), 32n],
            [sym("!="), sym("c"), 10n],
            [sym("!="), sym("c"), 9n],
            [sym("!="), sym("c"), 13n]
          ],
          [sym("break")]
        ],
        [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]]
      ],
      [sym("if"), [sym("u>="), sym("p"), sym("end")], [sym("ret"), 0n]],
      [
        sym("if"),
        [sym("=="), sym("c"), 45n],
        [sym("progn"), [sym("set!"), sym("mask"), -1n], [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]]],
        [sym("if"), [sym("=="), sym("c"), 43n], [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]]]
      ],
      [
        sym("if"),
        [sym("u>"), [sym("-"), sym("end"), sym("p")], 18n],
        [
          sym("ret"),
          [
            sym("or"),
            [sym("shl"), [sym("-"), sym("p"), sym("buf")], 2n],
            [sym("select"), [sym("=="), sym("mask"), 0n], 1n, 3n]
          ]
        ]
      ],
      [
        sym("let"),
        [[sym("acc"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("u<"), sym("p"), sym("end")],
          [
            sym("let"),
            [
              [
                sym("d"),
                sym("i64"),
                [
                  sym("-"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0n]],
                  48n
                ]
              ]
            ],
            [sym("if"), [sym("u>"), sym("d"), 9n], [sym("break")]],
            [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 10n], sym("d")]],
            [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]]
          ]
        ],
        [sym("ret"), [sym("shl"), [sym("-"), [sym("xor"), sym("acc"), sym("mask")], sym("mask")], 3n]]
      ]
    ]
  ];
}

/**
 * Typed Alien-S decimal exponent scanner leaf (`(slice u8) pos -> i64`, `noguard`, checked `at` proven in bounds).
 * Shared by `rt_el_scan` and `rt_f64_parse_exact`; parses `e`/`E`, optional sign, and digits clamped once `e_val > 10^14`.
 */
export function xaAirRtW1nScanDecExpRoutine(): unknown {
  return xaAirRtSExpand(
    [
      sym("def"),
      sym("rt_w1n_scan_dec_exp"),
      [[sym("s"), [sym("slice"), sym("u8")]], [sym("pos"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [
        sym("let*"),
        [
          [sym("n"), sym("i64"), [sym("len"), sym("s")]],
          [sym("i"), sym("i64"), sym("pos")],
          [sym("e_val"), sym("i64"), 0n],
          [sym("e_neg"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("i"), 0n], [sym(">="), sym("i"), sym("n")]],
          [sym("return"), 0n]
        ],
        [
          sym("let*"),
          [[sym("ce"), sym("i64"), [sym("at"), sym("s"), sym("i")]]],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("ce"), 101n], [sym("!="), sym("ce"), 69n]],
            [sym("return"), 0n]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
          [
            sym("if"),
            [sym("<"), sym("i"), sym("n")],
            [
              sym("let*"),
              [[sym("ce1"), sym("i64"), [sym("at"), sym("s"), sym("i")]]],
              [
                sym("if"),
                [sym("="), sym("ce1"), 45n],
                [sym("progn"), [sym("set!"), sym("e_neg"), 1n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]],
                [sym("if"), [sym("="), sym("ce1"), 43n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]]
              ]
            ]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("n")],
            [
              sym("let*"),
              [[sym("d"), sym("i64"), [sym("-"), [sym("at"), sym("s"), sym("i")], 48n]]],
              [
                sym("if"),
                [sym("u>"), sym("d"), 9n],
                [
                  sym("return"),
                  [sym("if"), [sym("!="), sym("e_neg"), 0n], [sym("-"), 0n, sym("e_val")], sym("e_val")]
                ]
              ],
              [
                sym("if"),
                [sym("<="), sym("e_val"), 100000000000000n],
                [sym("set!"), sym("e_val"), [sym("+"), [sym("*"), sym("e_val"), 10n], sym("d")]]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [
            sym("return"),
            [sym("if"), [sym("!="), sym("e_neg"), 0n], [sym("-"), 0n, sym("e_val")], sym("e_val")]
          ]
        ]
      ]
    ]
  );
}

/**
 * Alien-S let* bindings converting r (< 10^8) into its eight ASCII digits as the i64 `out`, first digit in the low byte,
 * with no table loads: 4+4 digits into 32-bit lanes, 2+2 into 16-bit lanes, then tens/ones bytes plus '0'. Lane
 * products stay below their lane width, so no carry crosses lanes.
 */
export function xaAirRtW1nSwar8Binds(r: unknown, out: unknown): unknown {
  return [
    [sym("sw_h"), sym("i64"), [sym("shr"), [sym("*"), r, 109951163n], 40n]],
    [
      sym("sw_v"),
      sym("i64"),
      [sym("or"), sym("sw_h"), [sym("shl"), [sym("-"), r, [sym("*"), sym("sw_h"), 10000n]], 32n]]
    ],
    [
      sym("sw_t"),
      sym("i64"),
      [sym("and"), [sym("shr"), [sym("*"), sym("sw_v"), 10486n], 20n], 545460846719n]
    ],
    [
      sym("sw_w"),
      sym("i64"),
      [sym("+"), [sym("shl"), sym("sw_v"), 16n], [sym("*"), sym("sw_t"), -6553599n]]
    ],
    [
      sym("sw_d"),
      sym("i64"),
      [sym("and"), [sym("shr"), [sym("*"), sym("sw_w"), 103n], 10n], 4222189076152335n]
    ],
    [
      out,
      sym("i64"),
      [
        sym("+"),
        [sym("+"), [sym("shl"), sym("sw_w"), 8n], [sym("*"), sym("sw_d"), -2559n]],
        3472328296227680304n
      ]
    ]
  ];
}

/**
 * Alien-S statement writing the k (>= 1) decimal digits of x (x < 10^k, leading zeros kept) so they end just before
 * `end`, right to left, eight SWAR digits per 8-byte store; the leftmost store may put up to seven '0' bytes before
 * the run, so callers write runs right to left and their fixed characters last.
 */
export function xaAirRtW1nRunStmt(x: unknown, k: unknown, end: unknown): unknown {
  return [
    sym("let"),
    [[sym("rx"), sym("i64"), x], [sym("rk"), sym("i64"), k], [sym("re"), sym("ptr"), end]],
    [
      sym("if"),
      [sym("=="), sym("rk"), 1n],
      [sym("store"), sym("i8"), sym("re"), -1n, [sym("trunc"), sym("i8"), [sym("+"), sym("rx"), 48n]]],
      [
        sym("while"),
        [sym(">"), sym("rk"), 0n],
        cons(
          sym("let*"),
          cons(
            cons(
              [sym("q"), sym("i64"), [sym("shr"), [sym("umulh"), sym("rx"), -6067343680855748867n], 26n]],
              cons(
                [sym("rr"), sym("i64"), [sym("-"), sym("rx"), [sym("*"), sym("q"), 100000000n]]],
                xaAirRtW1nSwar8Binds(sym("rr"), sym("dw"))
              )
            ),
            [
              [sym("store"), sym("i64"), sym("re"), -8n, sym("dw")],
              [sym("set!"), sym("rx"), sym("q")],
              [sym("set!"), sym("re"), [sym("ptr+"), sym("re"), -8n]],
              [sym("set!"), sym("rk"), [sym("-"), sym("rk"), 8n]]
            ]
          )
        )
      ]
    ]
  ];
}

/**
 * Ryu core routine `hdr` for positive finite non-zero f64 bits: picks the 125-bit factor and the trailing-zero facts,
 * forms the three bounds and tail calls rt_w1n_ryu_shorten. hot = t builds rt_ryu_format, a call-free leaf for exponents >= 2 whose factor is
 * in the 64-entry hot tables (anything else tail calls rt_ryu); hot = nil builds the general rt_ryu (subnormals,
 * cold exponents via rt_ryu_ent_mv). O(1) inverse-multiply tests (rt_d_w1n_p5div) replace the 5^q loops.
 */
export function xaAirRtW1nRyuFormatRoutine(hdr: unknown, hot: unknown): unknown {
  return append(
    hdr,
    [
      cons(
        sym("let*"),
        cons(
          append(
            (
              al_truthy(hot)
                ? [
                  [sym("ieee_exp"), sym("i64"), [sym("shr"), sym("abs_bits"), 52n]],
                  [sym("ieee_mant"), sym("i64"), [sym("and"), sym("abs_bits"), 4503599627370495n]],
                  [sym("m2"), sym("i64"), [sym("or"), sym("ieee_mant"), 4503599627370496n]],
                  [sym("e2"), sym("i64"), [sym("-"), sym("ieee_exp"), 1077n]],
                  [sym("mm_shift"), sym("i64"), [sym("select"), [sym("!="), sym("ieee_mant"), 0n], 1n, 0n]]
                ]
                : [
                  [sym("ieee_exp"), sym("i64"), [sym("shr"), sym("abs_bits"), 52n]],
                  [sym("ieee_mant"), sym("i64"), [sym("and"), sym("abs_bits"), 4503599627370495n]],
                  [
                    sym("m2"),
                    sym("i64"),
                    [
                      sym("select"),
                      [sym("=="), sym("ieee_exp"), 0n],
                      sym("ieee_mant"),
                      [sym("or"), sym("ieee_mant"), 4503599627370496n]
                    ]
                  ],
                  [
                    sym("e2"),
                    sym("i64"),
                    [sym("-"), [sym("select"), [sym("=="), sym("ieee_exp"), 0n], 1n, sym("ieee_exp")], 1077n]
                  ],
                  [
                    sym("mm_shift"),
                    sym("i64"),
                    [
                      sym("select"),
                      [sym("or"), [sym("!="), sym("ieee_mant"), 0n], [sym("u<="), sym("ieee_exp"), 1n]],
                      1n,
                      0n
                    ]
                  ]
                ]
            ),
            [
              [sym("even"), sym("i64"), [sym("xor"), [sym("and"), sym("ieee_mant"), 1n], 1n]],
              [sym("mv"), sym("i64"), [sym("shl"), sym("m2"), 2n]],
              [sym("ix"), sym("i64"), 0n],
              [sym("tbl"), sym("i64"), 0n],
              [
                sym("jf"),
                sym("i64"),
                [
                  sym("or"),
                  [sym("shl"), sym("sign"), 8n],
                  [sym("or"), [sym("shl"), sym("even"), 9n], [sym("shl"), sym("mm_shift"), 13n]]
                ]
              ]
            ]
          ),
          append(
            (
              al_truthy(hot)
                ? [
                  [
                    sym("if"),
                    [sym("u<="), sym("ieee_exp"), 1n],
                    [sym("tailcall"), "rt_ryu", sym("abs_bits"), sym("sign"), sym("buf")]
                  ]
                ]
                : null
            ),
            cons(
              [
                sym("if"),
                [sym(">="), sym("e2"), 0n],
                [
                  sym("let"),
                  [
                    [
                      sym("q"),
                      sym("i64"),
                      [
                        sym("-"),
                        [sym("shr"), [sym("*"), sym("e2"), 78913n], 18n],
                        [sym("select"), [sym(">"), sym("e2"), 3n], 1n, 0n]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("ix"), sym("q")],
                  [sym("set!"), sym("tbl"), [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_inv"]]],
                  [
                    sym("set!"),
                    sym("jf"),
                    [
                      sym("or"),
                      sym("jf"),
                      [
                        sym("or"),
                        [
                          sym("+"),
                          [sym("-"), [sym("+"), [sym("shr"), [sym("*"), sym("q"), 1217359n], 19n], sym("q")], sym("e2")],
                          61n
                        ],
                        [sym("shl"), sym("q"), 16n]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("<="), sym("q"), 21n],
                    [
                      sym("let*"),
                      [
                        [
                          sym("dp"),
                          sym("ptr"),
                          [
                            sym("ptr+"),
                            [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_w1n_p5div"]]],
                            [sym("shl"), sym("q"), 4n]
                          ]
                        ],
                        [sym("inv"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 0n]],
                        [sym("lim"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 8n]]
                      ],
                      [
                        sym("if"),
                        [sym("u<="), [sym("*"), sym("mv"), -3689348814741910323n], 3689348814741910323n],
                        [
                          sym("if"),
                          [sym("u<="), [sym("*"), sym("mv"), sym("inv")], sym("lim")],
                          [sym("set!"), sym("jf"), [sym("or"), sym("jf"), 1024n]]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("even"), 0n],
                          [
                            sym("if"),
                            [
                              sym("u<="),
                              [sym("*"), [sym("-"), sym("mv"), [sym("+"), 1n, sym("mm_shift")]], sym("inv")],
                              sym("lim")
                            ],
                            [sym("set!"), sym("jf"), [sym("or"), sym("jf"), 2048n]]
                          ],
                          [
                            sym("if"),
                            [sym("u<="), [sym("*"), [sym("+"), sym("mv"), 2n], sym("inv")], sym("lim")],
                            [sym("set!"), sym("jf"), [sym("or"), sym("jf"), 4096n]]
                          ]
                        ]
                      ]
                    ]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [sym("ae2"), sym("i64"), [sym("-"), 0n, sym("e2")]],
                    [
                      sym("q"),
                      sym("i64"),
                      [
                        sym("-"),
                        [sym("shr"), [sym("*"), sym("ae2"), 732923n], 20n],
                        [sym("select"), [sym(">"), sym("ae2"), 1n], 1n, 0n]
                      ]
                    ],
                    [sym("ii"), sym("i64"), [sym("-"), sym("ae2"), sym("q")]]
                  ],
                  [sym("set!"), sym("ix"), sym("ii")],
                  [sym("set!"), sym("tbl"), [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_pos"]]],
                  [
                    sym("set!"),
                    sym("jf"),
                    [
                      sym("or"),
                      sym("jf"),
                      [
                        sym("or"),
                        [sym("+"), [sym("-"), sym("q"), [sym("shr"), [sym("*"), sym("ii"), 1217359n], 19n]], 60n],
                        [sym("shl"), [sym("+"), sym("q"), sym("e2")], 16n]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("<="), sym("q"), 1n],
                    [
                      sym("set!"),
                      sym("jf"),
                      [sym("or"), sym("jf"), [sym("select"), [sym("!="), sym("even"), 0n], 3072n, 5120n]]
                    ],
                    [
                      sym("if"),
                      [sym("<"), sym("q"), 63n],
                      [
                        sym("if"),
                        [sym("=="), [sym("and"), sym("mv"), [sym("-"), [sym("shl"), 1n, sym("q")], 1n]], 0n],
                        [sym("set!"), sym("jf"), [sym("or"), sym("jf"), 1024n]]
                      ]
                    ]
                  ]
                ]
              ],
              (
                al_truthy(hot)
                  ? [
                    [
                      sym("if"),
                      [sym("u>="), sym("ix"), 64n],
                      [sym("tailcall"), "rt_ryu", sym("abs_bits"), sym("sign"), sym("buf")]
                    ],
                    [
                      sym("let*"),
                      [
                        [sym("ep"), sym("ptr"), [sym("ptr+"), [sym("i64->ptr"), sym("tbl")], [sym("shl"), sym("ix"), 4n]]],
                        [sym("elo"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0n]],
                        [sym("ehi"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8n]]
                      ],
                      xaAirRtW1nRyuMulLet()
                    ]
                  ]
                  : [
                    [
                      sym("let-mv"),
                      [[sym("elo"), sym("i64")], [sym("ehi"), sym("i64")]],
                      [sym("call"), "rt_ryu_ent_mv", sym("ix"), [sym("select"), [sym(">="), sym("e2"), 0n], 1n, 0n]],
                      xaAirRtW1nRyuMulLet()
                    ]
                  ]
              )
            )
          )
        )
      )
    ]
  );
}

/**
 * Ryu bounds once the 125-bit factor E = (elo, ehi) is known: one 64x128-bit multiply each gives vr = floor(mv*E /
 * 2^(64+jj)), vp (from mv + 2, minus vp_adj) and vm (from mv - 1 - mm_shift). jf packs jj (bits 0..5), sign (8),
 * even (9), vr_tz (10), vm_tz (11), vp_adj (12), mm_shift (13) and the decimal exponent (bits 16.., signed).
 */
export function xaAirRtW1nRyuMulLet(): unknown {
  return [
    sym("let*"),
    [
      [sym("jj"), sym("i64"), [sym("and"), sym("jf"), 63n]],
      [sym("sh"), sym("i64"), [sym("-"), 64n, sym("jj")]],
      [sym("rl"), sym("i64"), [sym("*"), sym("mv"), sym("ehi")]],
      [sym("rh"), sym("i64"), [sym("umulh"), sym("mv"), sym("ehi")]],
      [sym("rm"), sym("i64"), [sym("+"), sym("rl"), [sym("umulh"), sym("mv"), sym("elo")]]],
      [
        sym("vr"),
        sym("i64"),
        [
          sym("or"),
          [sym("shr"), sym("rm"), sym("jj")],
          [
            sym("shl"),
            [sym("+"), sym("rh"), [sym("select"), [sym("u<"), sym("rm"), sym("rl")], 1n, 0n]],
            sym("sh")
          ]
        ]
      ],
      [sym("mp"), sym("i64"), [sym("+"), sym("mv"), 2n]],
      [sym("pl"), sym("i64"), [sym("*"), sym("mp"), sym("ehi")]],
      [sym("ph"), sym("i64"), [sym("umulh"), sym("mp"), sym("ehi")]],
      [sym("pm"), sym("i64"), [sym("+"), sym("pl"), [sym("umulh"), sym("mp"), sym("elo")]]],
      [
        sym("vp"),
        sym("i64"),
        [
          sym("-"),
          [
            sym("or"),
            [sym("shr"), sym("pm"), sym("jj")],
            [
              sym("shl"),
              [sym("+"), sym("ph"), [sym("select"), [sym("u<"), sym("pm"), sym("pl")], 1n, 0n]],
              sym("sh")
            ]
          ],
          [sym("and"), [sym("shr"), sym("jf"), 12n], 1n]
        ]
      ],
      [
        sym("mn"),
        sym("i64"),
        [sym("-"), sym("mv"), [sym("+"), 1n, [sym("and"), [sym("shr"), sym("jf"), 13n], 1n]]]
      ],
      [sym("nl"), sym("i64"), [sym("*"), sym("mn"), sym("ehi")]],
      [sym("nh"), sym("i64"), [sym("umulh"), sym("mn"), sym("ehi")]],
      [sym("nm"), sym("i64"), [sym("+"), sym("nl"), [sym("umulh"), sym("mn"), sym("elo")]]]
    ],
    [
      sym("tailcall"),
      "rt_w1n_ryu_shorten",
      sym("vr"),
      sym("vp"),
      [
        sym("or"),
        [sym("shr"), sym("nm"), sym("jj")],
        [
          sym("shl"),
          [sym("+"), sym("nh"), [sym("select"), [sym("u<"), sym("nm"), sym("nl")], 1n, 0n]],
          sym("sh")
        ]
      ],
      sym("jf"),
      sym("buf")
    ]
  ];
}

/**
 * rt_ryu_emit_digits (`hdr`): lay out Ryu digits vr (< 10^17) with decimal exponent e10_tot as positional text for
 * exponents -4..14 and d.ddde+-X otherwise (a leading '-' when sign = 1), returning the length. Each layout writes
 * its digit runs right to left (one division splits off a fraction) and its fixed characters last; it needs 32
 * bytes at buf and 7 scratch bytes before it.
 */
export function xaAirRtW1nRyuEmitRoutine(hdr: unknown): unknown {
  return append(
    hdr,
    [
      [
        sym("let*"),
        [
          [sym("p10"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_ryu_pow10_u64"]]]],
          [
            sym("t0"),
            sym("i64"),
            [sym("shr"), [sym("*"), [sym("-"), 64n, [sym("clz"), sym("vr")]], 1233n], 12n]
          ],
          [
            sym("olen"),
            sym("i64"),
            [
              sym("+"),
              sym("t0"),
              [
                sym("select"),
                [sym("u>="), sym("vr"), [sym("loadx"), sym("i64"), sym("p10"), sym("t0"), 8n, 0n]],
                1n,
                0n
              ]
            ]
          ],
          [sym("exp"), sym("i64"), [sym("-"), [sym("+"), sym("e10_tot"), sym("olen")], 1n]],
          [sym("p"), sym("ptr"), [sym("ptr+"), sym("buf"), sym("sign")]]
        ],
        [
          sym("if"),
          [sym("u<"), sym("exp"), 15n],
          [
            sym("let"),
            [[sym("int_d"), sym("i64"), [sym("+"), sym("exp"), 1n]]],
            [
              sym("if"),
              [sym("u<="), sym("olen"), sym("int_d")],
              [
                sym("progn"),
                [sym("store"), sym("i64"), sym("p"), sym("olen"), 3472328296227680304n],
                [sym("store"), sym("i64"), sym("p"), [sym("+"), sym("olen"), 8n], 3472328296227680304n],
                [sym("store"), sym("i16"), sym("p"), sym("int_d"), [sym("trunc"), sym("i16"), 12334n]],
                xaAirRtW1nRunStmt(sym("vr"), sym("olen"), [sym("ptr+"), sym("p"), sym("olen")]),
                [
                  sym("if"),
                  [sym("!="), sym("sign"), 0n],
                  [sym("store"), sym("i8"), sym("buf"), 0n, [sym("trunc"), sym("i8"), 45n]]
                ],
                [sym("ret"), [sym("+"), [sym("+"), sym("sign"), sym("int_d")], 2n]]
              ]
            ],
            [
              sym("let*"),
              [
                [
                  sym("pf"),
                  sym("i64"),
                  [sym("loadx"), sym("i64"), sym("p10"), [sym("-"), sym("olen"), sym("int_d")], 8n, 0n]
                ],
                [sym("ip"), sym("i64"), [sym("udiv"), sym("vr"), sym("pf")]]
              ],
              xaAirRtW1nRunStmt([sym("-"), sym("vr"), [sym("*"), sym("ip"), sym("pf")]], [sym("-"), sym("olen"), sym("int_d")], [sym("ptr+"), sym("p"), [sym("+"), sym("olen"), 1n]]),
              xaAirRtW1nRunStmt(sym("ip"), sym("int_d"), [sym("ptr+"), sym("p"), sym("int_d")]),
              [sym("store"), sym("i8"), sym("p"), sym("int_d"), [sym("trunc"), sym("i8"), 46n]],
              [
                sym("if"),
                [sym("!="), sym("sign"), 0n],
                [sym("store"), sym("i8"), sym("buf"), 0n, [sym("trunc"), sym("i8"), 45n]]
              ],
              [sym("ret"), [sym("+"), [sym("+"), sym("sign"), sym("olen")], 1n]]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("u<"), [sym("+"), sym("exp"), 4n], 4n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), sym("p"), 0n, 3472328296227680304n],
            xaAirRtW1nRunStmt(sym("vr"), sym("olen"), [sym("ptr+"), sym("p"), [sym("-"), [sym("+"), sym("olen"), 1n], sym("exp")]]),
            [sym("store"), sym("i16"), sym("p"), 0n, [sym("trunc"), sym("i16"), 11824n]],
            [
              sym("if"),
              [sym("!="), sym("sign"), 0n],
              [sym("store"), sym("i8"), sym("buf"), 0n, [sym("trunc"), sym("i8"), 45n]]
            ],
            [sym("ret"), [sym("-"), [sym("+"), [sym("+"), sym("sign"), sym("olen")], 1n], sym("exp")]]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("kk"), sym("i64"), [sym("select"), [sym("=="), sym("olen"), 1n], 2n, sym("olen")]],
            [
              sym("xx"),
              sym("i64"),
              [sym("select"), [sym("=="), sym("olen"), 1n], [sym("*"), sym("vr"), 10n], sym("vr")]
            ],
            [sym("pf"), sym("i64"), [sym("loadx"), sym("i64"), sym("p10"), [sym("-"), sym("kk"), 1n], 8n, 0n]],
            [sym("ip"), sym("i64"), [sym("udiv"), sym("xx"), sym("pf")]],
            [
              sym("aexp"),
              sym("i64"),
              [sym("select"), [sym("<"), sym("exp"), 0n], [sym("-"), 0n, sym("exp")], sym("exp")]
            ],
            [
              sym("ew"),
              sym("i64"),
              [sym("or"), 101n, [sym("shl"), [sym("select"), [sym("<"), sym("exp"), 0n], 45n, 43n], 8n]]
            ],
            [sym("el"), sym("i64"), 3n]
          ],
          [
            sym("if"),
            [sym("u<"), sym("aexp"), 10n],
            [sym("set!"), sym("ew"), [sym("or"), sym("ew"), [sym("shl"), [sym("+"), sym("aexp"), 48n], 16n]]],
            [
              sym("if"),
              [sym("u<"), sym("aexp"), 100n],
              [
                sym("let"),
                [[true, sym("i64"), [sym("shr"), [sym("*"), sym("aexp"), 103n], 10n]]],
                [
                  sym("set!"),
                  sym("ew"),
                  [
                    sym("or"),
                    sym("ew"),
                    [
                      sym("or"),
                      [sym("shl"), [sym("+"), true, 48n], 16n],
                      [sym("shl"), [sym("+"), [sym("-"), sym("aexp"), [sym("*"), true, 10n]], 48n], 24n]
                    ]
                  ]
                ],
                [sym("set!"), sym("el"), 4n]
              ],
              [
                sym("let*"),
                [
                  [sym("h"), sym("i64"), [sym("shr"), [sym("*"), sym("aexp"), 5243n], 19n]],
                  [sym("r"), sym("i64"), [sym("-"), sym("aexp"), [sym("*"), sym("h"), 100n]]],
                  [true, sym("i64"), [sym("shr"), [sym("*"), sym("r"), 103n], 10n]]
                ],
                [
                  sym("set!"),
                  sym("ew"),
                  [
                    sym("or"),
                    sym("ew"),
                    [
                      sym("or"),
                      [sym("shl"), [sym("+"), sym("h"), 48n], 16n],
                      [
                        sym("or"),
                        [sym("shl"), [sym("+"), true, 48n], 24n],
                        [sym("shl"), [sym("+"), [sym("-"), sym("r"), [sym("*"), true, 10n]], 48n], 32n]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("el"), 5n]
              ]
            ]
          ],
          [sym("store"), sym("i64"), sym("p"), [sym("+"), sym("kk"), 1n], sym("ew")],
          xaAirRtW1nRunStmt([sym("-"), sym("xx"), [sym("*"), sym("ip"), sym("pf")]], [sym("-"), sym("kk"), 1n], [sym("ptr+"), sym("p"), [sym("+"), sym("kk"), 1n]]),
          [
            sym("store"),
            sym("i16"),
            sym("p"),
            0n,
            [sym("trunc"), sym("i16"), [sym("or"), [sym("+"), sym("ip"), 48n], 11776n]]
          ],
          [
            sym("if"),
            [sym("!="), sym("sign"), 0n],
            [sym("store"), sym("i8"), sym("buf"), 0n, [sym("trunc"), sym("i8"), 45n]]
          ],
          [sym("ret"), [sym("+"), [sym("+"), [sym("+"), sym("sign"), sym("kk")], 1n], sym("el")]]
        ]
      ]
    ]
  );
}

/**
 * Emit one binary f64 operation. The common fixnum/boxed-f64 pair needs no calls
 * to the coercer; cold cases still perform the original left-to-right coercions.
 */
export function xaAirRtW1nF64Binop(name: unknown, slowName: unknown, op: unknown, pred: unknown): unknown {
  const applyOp = (
    al_truthy(pred)
      ? [sym("ret"), [sym("if"), [op, sym("fa"), sym("fb")], [sym("true")], [null]]]
      : [sym("tailcall"), "rt_f64_box", [op, sym("fa"), sym("fb")]]
  );
  return [
    [
      sym("routine"),
      name,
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
          sym("let"),
          [[sym("fa"), sym("f64"), [sym("f"), 0.0]], [sym("fb"), sym("f64"), [sym("f"), 0.0]]],
          [
            sym("if"),
            [sym("=="), [sym("and"), sym("wa"), 7n], 0n],
            [sym("set!"), sym("fa"), [sym("i64->f64"), [sym("sar"), sym("wa"), 3n]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("and"), sym("wa"), 7n], 5n],
                [
                  sym("=="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 0n], 248n],
                  216n
                ]
              ],
              [
                sym("set!"),
                sym("fa"),
                [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 8n]
              ],
              [sym("tailcall"), slowName, sym("a"), sym("b")]
            ]
          ],
          [
            sym("if"),
            [sym("=="), [sym("and"), sym("wb"), 7n], 0n],
            [sym("set!"), sym("fb"), [sym("i64->f64"), [sym("sar"), sym("wb"), 3n]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("and"), sym("wb"), 7n], 5n],
                [
                  sym("=="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 0n], 248n],
                  216n
                ]
              ],
              [
                sym("set!"),
                sym("fb"),
                [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 8n]
              ],
              [sym("tailcall"), slowName, sym("a"), sym("b")]
            ]
          ],
          applyOp
        ]
      ]
    ],
    [
      sym("routine"),
      slowName,
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("fa"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("a")]],
          [sym("fb"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("b")]]
        ],
        applyOp
      ]
    ]
  ];
}

/** Keep the arithmetic and ordered predicates on the same dispatch path. */
export function xaAirRtW1nF64Binops(): unknown {
  return append(
    xaAirRtW1nF64Binop("rt_b_f64_add", "rt_w1n_f64_add_slow", sym("fadd"), null),
    append(
      xaAirRtW1nF64Binop("rt_b_f64_sub", "rt_w1n_f64_sub_slow", sym("fsub"), null),
      append(
        xaAirRtW1nF64Binop("rt_b_f64_mul", "rt_w1n_f64_mul_slow", sym("fmul"), null),
        append(
          xaAirRtW1nF64Binop("rt_b_f64_div", "rt_w1n_f64_div_slow", sym("fdiv"), null),
          append(
            xaAirRtW1nF64Binop("rt_b_f64_lt", "rt_w1n_f64_lt_slow", sym("f<"), true),
            append(
              xaAirRtW1nF64Binop("rt_b_f64_gt", "rt_w1n_f64_gt_slow", sym("f>"), true),
              xaAirRtW1nF64Binop("rt_b_f64_eq", "rt_w1n_f64_eq_slow", sym("f=="), true)
            )
          )
        )
      )
    )
  );
}

/**
 * Alien-S statement writing the 8 decimal digits of r (< 10^8) directly to `dst` via four 2-byte table copies
 * (using 32-bit imul 109951163 >> 40 and 5243 >> 19; zero zext/and/shift packing, zero umulh, zero spills).
 */
export function xaAirRtW1nStoreD8Stmt(r: unknown, tbl_i: unknown, dst: unknown, off: unknown): unknown {
  return [
    sym("let*"),
    [
      [sym("d8_a"), sym("i64"), [sym("shr"), [sym("*"), r, 109951163n], 40n]],
      [sym("d8_b"), sym("i64"), [sym("-"), r, [sym("*"), sym("d8_a"), 10000n]]],
      [sym("d8_ah"), sym("i64"), [sym("shr"), [sym("*"), sym("d8_a"), 5243n], 19n]],
      [sym("d8_al"), sym("i64"), [sym("-"), sym("d8_a"), [sym("*"), sym("d8_ah"), 100n]]]
    ],
    [
      sym("store"),
      sym("i16"),
      dst,
      off,
      [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), tbl_i, [sym("shl"), sym("d8_ah"), 1n]]], 0n]
    ],
    [
      sym("store"),
      sym("i16"),
      dst,
      (off + 2n),
      [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), tbl_i, [sym("shl"), sym("d8_al"), 1n]]], 0n]
    ],
    [
      sym("let*"),
      [
        [sym("d8_bh"), sym("i64"), [sym("shr"), [sym("*"), sym("d8_b"), 5243n], 19n]],
        [sym("d8_bl"), sym("i64"), [sym("-"), sym("d8_b"), [sym("*"), sym("d8_bh"), 100n]]]
      ],
      [
        sym("store"),
        sym("i16"),
        dst,
        (off + 4n),
        [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), tbl_i, [sym("shl"), sym("d8_bh"), 1n]]], 0n]
      ],
      [
        sym("store"),
        sym("i16"),
        dst,
        (off + 6n),
        [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), tbl_i, [sym("shl"), sym("d8_bl"), 1n]]], 0n]
      ]
    ]
  ];
}

/** Alien-S statement writing the 1..4 decimal digits of x (1 <= x < 10000) directly to `dst` via i8/i16 table stores. */
export function xaAirRtW1nStoreD4Stmt(x: unknown, tbl_i: unknown, dst: unknown): unknown {
  return [
    sym("if"),
    [sym("u<"), x, 100n],
    [
      sym("if"),
      [sym("u<"), x, 10n],
      [sym("store"), sym("i8"), dst, 0n, [sym("trunc"), sym("i8"), [sym("+"), x, 48n]]],
      [
        sym("store"),
        sym("i16"),
        dst,
        0n,
        [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), tbl_i, [sym("shl"), x, 1n]]], 0n]
      ]
    ],
    [
      sym("let*"),
      [
        [sym("d4_h"), sym("i64"), [sym("shr"), [sym("*"), x, 5243n], 19n]],
        [sym("d4_l"), sym("i64"), [sym("-"), x, [sym("*"), sym("d4_h"), 100n]]]
      ],
      [
        sym("if"),
        [sym("u<"), sym("d4_h"), 10n],
        [
          sym("progn"),
          [sym("store"), sym("i8"), dst, 0n, [sym("trunc"), sym("i8"), [sym("+"), sym("d4_h"), 48n]]],
          [
            sym("store"),
            sym("i16"),
            dst,
            1n,
            [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), tbl_i, [sym("shl"), sym("d4_l"), 1n]]], 0n]
          ]
        ],
        [
          sym("progn"),
          [
            sym("store"),
            sym("i16"),
            dst,
            0n,
            [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), tbl_i, [sym("shl"), sym("d4_h"), 1n]]], 0n]
          ],
          [
            sym("store"),
            sym("i16"),
            dst,
            2n,
            [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), tbl_i, [sym("shl"), sym("d4_l"), 1n]]], 0n]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Frameless 5..8 digit integer formatter (positive and negative) using 32-bit imul (109951163 >> 40) + direct
 * rt_d_digits100 loads straight into the nursery with zero stack scratch, zero umulh, and zero spills.
 */
export function xaAirRtW1nFmtU64D8Routine(): unknown {
  return [
    sym("routine"),
    "rt_w1n_fmt_u64_d8",
    [[sym("u"), sym("i64")], [sym("neg"), sym("i64")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [sym("tbl_i"), sym("i64"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14n]],
        [sym("q"), sym("i64"), [sym("shr"), [sym("*"), sym("u"), 109951163n], 40n]],
        [sym("r"), sym("i64"), [sym("-"), sym("u"), [sym("*"), sym("q"), 10000n]]],
        [sym("rhi"), sym("i64"), [sym("shr"), [sym("*"), sym("r"), 5243n], 19n]],
        [sym("rlo"), sym("i64"), [sym("-"), sym("r"), [sym("*"), sym("rhi"), 100n]]],
        [
          sym("lo4"),
          sym("i64"),
          [
            sym("or"),
            [
              sym("zext"),
              sym("i64"),
              [
                sym("load"),
                sym("i16"),
                [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("rhi"), 1n]]],
                0n
              ]
            ],
            [
              sym("shl"),
              [
                sym("zext"),
                sym("i64"),
                [
                  sym("load"),
                  sym("i16"),
                  [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("rlo"), 1n]]],
                  0n
                ]
              ],
              16n
            ]
          ]
        ],
        [sym("digits"), sym("i64"), 0n],
        [sym("dlen"), sym("i64"), 0n]
      ],
      [
        sym("if"),
        [sym("u<"), sym("q"), 100n],
        [
          sym("if"),
          [sym("u<"), sym("q"), 10n],
          [
            sym("progn"),
            [sym("set!"), sym("digits"), [sym("or"), [sym("+"), sym("q"), 48n], [sym("shl"), sym("lo4"), 8n]]],
            [sym("set!"), sym("dlen"), 5n]
          ],
          [
            sym("progn"),
            [
              sym("set!"),
              sym("digits"),
              [
                sym("or"),
                [
                  sym("zext"),
                  sym("i64"),
                  [
                    sym("load"),
                    sym("i16"),
                    [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("q"), 1n]]],
                    0n
                  ]
                ],
                [sym("shl"), sym("lo4"), 16n]
              ]
            ],
            [sym("set!"), sym("dlen"), 6n]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("qhi"), sym("i64"), [sym("shr"), [sym("*"), sym("q"), 5243n], 19n]],
            [sym("qlo"), sym("i64"), [sym("-"), sym("q"), [sym("*"), sym("qhi"), 100n]]],
            [
              sym("ql2"),
              sym("i64"),
              [
                sym("zext"),
                sym("i64"),
                [
                  sym("load"),
                  sym("i16"),
                  [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("qlo"), 1n]]],
                  0n
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("u<"), sym("qhi"), 10n],
            [
              sym("progn"),
              [
                sym("set!"),
                sym("digits"),
                [
                  sym("or"),
                  [sym("or"), [sym("+"), sym("qhi"), 48n], [sym("shl"), sym("ql2"), 8n]],
                  [sym("shl"), sym("lo4"), 24n]
                ]
              ],
              [sym("set!"), sym("dlen"), 7n]
            ],
            [
              sym("progn"),
              [
                sym("set!"),
                sym("digits"),
                [
                  sym("or"),
                  [
                    sym("or"),
                    [
                      sym("zext"),
                      sym("i64"),
                      [
                        sym("load"),
                        sym("i16"),
                        [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("qhi"), 1n]]],
                        0n
                      ]
                    ],
                    [sym("shl"), sym("ql2"), 16n]
                  ],
                  [sym("shl"), sym("lo4"), 32n]
                ]
              ],
              [sym("set!"), sym("dlen"), 8n]
            ]
          ]
        ]
      ],
      [
        sym("if"),
        [sym("and"), [sym("=="), sym("dlen"), 8n], [sym("!="), sym("neg"), 0n]],
        [
          sym("let*"),
          [[sym("hp"), sym("i64"), [sym("hp-get")]], [sym("end"), sym("i64"), [sym("+"), sym("hp"), 32n]]],
          [
            sym("if"),
            [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
            [sym("tailcall"), "rt_w1n_fmt_neg8_slow", sym("digits")]
          ],
          [sym("hp-set"), sym("end")],
          [
            sym("let"),
            [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]]],
            [sym("store"), sym("i64"), sym("p"), 0n, 8208n],
            [sym("store"), sym("i64"), sym("p"), 8n, 9n],
            [sym("store"), sym("i64"), sym("p"), 24n, 0n],
            [sym("store"), sym("i8"), sym("p"), 16n, [sym("trunc"), sym("i8"), 45n]],
            [sym("store"), sym("i64"), sym("p"), 17n, sym("digits")],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2n]]]
          ]
        ]
      ],
      [
        sym("let"),
        [[sym("out_d"), sym("i64"), sym("digits")], [sym("slen"), sym("i64"), sym("dlen")]],
        [
          sym("if"),
          [sym("!="), sym("neg"), 0n],
          [
            sym("progn"),
            [sym("set!"), sym("out_d"), [sym("or"), [sym("shl"), sym("out_d"), 8n], 45n]],
            [sym("set!"), sym("slen"), [sym("+"), sym("slen"), 1n]]
          ]
        ],
        [
          sym("let"),
          [[sym("hp"), sym("i64"), [sym("hp-get")]]],
          [
            sym("if"),
            [sym("=="), sym("slen"), 8n],
            [
              sym("let"),
              [[sym("end"), sym("i64"), [sym("+"), sym("hp"), 32n]]],
              [
                sym("if"),
                [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("out_d"), 8n]
              ],
              [sym("hp-set"), sym("end")],
              [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]]],
                [sym("store"), sym("i64"), sym("p"), 0n, 8208n],
                [sym("store"), sym("i64"), sym("p"), 8n, 8n],
                [sym("store"), sym("i64"), sym("p"), 16n, sym("out_d")],
                [sym("store"), sym("i64"), sym("p"), 24n, 0n],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2n]]]
              ]
            ],
            [
              sym("let"),
              [[sym("end"), sym("i64"), [sym("+"), sym("hp"), 24n]]],
              [
                sym("if"),
                [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("out_d"), sym("slen")]
              ],
              [sym("hp-set"), sym("end")],
              [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]]],
                [sym("store"), sym("i64"), sym("p"), 0n, 6160n],
                [sym("store"), sym("i64"), sym("p"), 8n, sym("slen")],
                [sym("store"), sym("i64"), sym("p"), 16n, sym("out_d")],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2n]]]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Frameless 9..12 digit integer formatter (u in 10^8..10^12-1): tot_len is always 9..13 so totb is always 32 B
 * (header 8208). Writes q1 (1..4 digits) and r0 (8 digits) directly into the nursery with zero frame and zero spills;
 * values >= 10^12 tail-call rt_w1n_fmt_u64_d16 (13..16 digits) or rt_w1n_fmt_u64_d20 (17..20 digits).
 */
export function xaAirRtW1nFmtU64LongRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1n_fmt_u64_long",
    [[sym("u"), sym("i64")], [sym("neg"), sym("i64")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [sym("q1"), sym("i64"), [sym("shr"), [sym("umulh"), sym("u"), -6067343680855748867n], 26n]],
        [sym("r0"), sym("i64"), [sym("-"), sym("u"), [sym("*"), sym("q1"), 100000000n]]]
      ],
      [
        sym("if"),
        [sym("u>="), sym("q1"), 10000n],
        [
          sym("if"),
          [sym("u<"), sym("q1"), 100000000n],
          [sym("tailcall"), "rt_w1n_fmt_u64_d16", sym("q1"), sym("r0"), sym("neg")],
          [sym("tailcall"), "rt_w1n_fmt_u64_d20", sym("q1"), sym("r0"), sym("neg")]
        ]
      ],
      [
        sym("let*"),
        [
          [
            sym("hi_len"),
            sym("i64"),
            [
              sym("if"),
              [sym("u<"), sym("q1"), 100n],
              [sym("select"), [sym("u<"), sym("q1"), 10n], 1n, 2n],
              [sym("select"), [sym("u<"), sym("q1"), 1000n], 3n, 4n]
            ]
          ],
          [sym("tot_len"), sym("i64"), [sym("+"), [sym("+"), sym("hi_len"), 8n], sym("neg")]],
          [sym("hp"), sym("i64"), [sym("hp-get")]],
          [sym("end"), sym("i64"), [sym("+"), sym("hp"), 32n]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
          [sym("tailcall"), "rt_w1n_fmt_d16_slow", sym("q1"), sym("r0"), sym("hi_len"), sym("neg")]
        ],
        [sym("hp-set"), sym("end")],
        [
          sym("let*"),
          [
            [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]],
            [sym("p0"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), 16n, sym("neg")]]],
            [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p0"), sym("hi_len")]],
            [sym("tbl_i"), sym("i64"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14n]]
          ],
          [sym("store"), sym("i64"), sym("p"), 0n, 8208n],
          [sym("store"), sym("i64"), sym("p"), 8n, sym("tot_len")],
          [sym("store"), sym("i64"), sym("p"), 24n, 0n],
          [
            sym("if"),
            [sym("!="), sym("neg"), 0n],
            [sym("store"), sym("i8"), sym("p"), 16n, [sym("trunc"), sym("i8"), 45n]]
          ],
          xaAirRtW1nStoreD4Stmt(sym("q1"), sym("tbl_i"), sym("p0")),
          xaAirRtW1nStoreD8Stmt(sym("r0"), sym("tbl_i"), sym("dst"), 0n),
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2n]]]
        ]
      ]
    ]
  ];
}

/**
 * Frameless 13..16 digit integer formatter (q1 in 10^4..10^8-1, r0 = u mod 10^8): splits q1 via 32-bit imul
 * (109951163 >> 40) and writes qa (1..4 digits), qb (4 digits), and r0 (8 digits) straight into the nursery (0 spills).
 */
export function xaAirRtW1nFmtU64D16Routine(): unknown {
  return [
    sym("routine"),
    "rt_w1n_fmt_u64_d16",
    [[sym("q1"), sym("i64")], [sym("r0"), sym("i64")], [sym("neg"), sym("i64")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [sym("qa"), sym("i64"), [sym("shr"), [sym("*"), sym("q1"), 109951163n], 40n]],
        [sym("qb"), sym("i64"), [sym("-"), sym("q1"), [sym("*"), sym("qa"), 10000n]]],
        [
          sym("qal"),
          sym("i64"),
          [
            sym("if"),
            [sym("u<"), sym("qa"), 100n],
            [sym("select"), [sym("u<"), sym("qa"), 10n], 1n, 2n],
            [sym("select"), [sym("u<"), sym("qa"), 1000n], 3n, 4n]
          ]
        ],
        [sym("tot_len"), sym("i64"), [sym("+"), [sym("+"), sym("qal"), 12n], sym("neg")]],
        [sym("totb"), sym("i64"), [sym("select"), [sym("u<="), sym("tot_len"), 15n], 32n, 40n]],
        [sym("hp"), sym("i64"), [sym("hp-get")]],
        [sym("end"), sym("i64"), [sym("+"), sym("hp"), sym("totb")]]
      ],
      [
        sym("if"),
        [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
        [
          sym("tailcall"),
          "rt_w1n_fmt_d16_slow",
          sym("q1"),
          sym("r0"),
          [sym("+"), sym("qal"), 4n],
          sym("neg")
        ]
      ],
      [sym("hp-set"), sym("end")],
      [
        sym("let*"),
        [
          [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]],
          [sym("p0"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), 16n, sym("neg")]]],
          [sym("pb"), sym("ptr"), [sym("ptr+"), sym("p0"), sym("qal")]],
          [sym("tbl_i"), sym("i64"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14n]]
        ],
        [sym("store"), sym("i64"), sym("p"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 16n]],
        [sym("store"), sym("i64"), sym("p"), 8n, sym("tot_len")],
        [sym("store"), sym("i64"), sym("p"), [sym("-"), sym("totb"), 8n], 0n],
        [
          sym("if"),
          [sym("!="), sym("neg"), 0n],
          [sym("store"), sym("i8"), sym("p"), 16n, [sym("trunc"), sym("i8"), 45n]]
        ],
        xaAirRtW1nStoreD4Stmt(sym("qa"), sym("tbl_i"), sym("p0")),
        [
          sym("let*"),
          [
            [sym("qbh"), sym("i64"), [sym("shr"), [sym("*"), sym("qb"), 5243n], 19n]],
            [sym("qbl"), sym("i64"), [sym("-"), sym("qb"), [sym("*"), sym("qbh"), 100n]]]
          ],
          [
            sym("store"),
            sym("i16"),
            sym("pb"),
            0n,
            [
              sym("load"),
              sym("i16"),
              [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("qbh"), 1n]]],
              0n
            ]
          ],
          [
            sym("store"),
            sym("i16"),
            sym("pb"),
            2n,
            [
              sym("load"),
              sym("i16"),
              [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("qbl"), 1n]]],
              0n
            ]
          ]
        ],
        xaAirRtW1nStoreD8Stmt(sym("r0"), sym("tbl_i"), sym("pb"), 4n),
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2n]]]
      ]
    ]
  ];
}

/**
 * Frameless 17..20 digit integer formatter (q1 = u / 10^8 >= 10^8, r0 = u mod 10^8): computes tlen from q2 early,
 * bumps 40-byte nursery string (header 10256), and writes top, r1, r0 directly via i8/i16 table copies (0 spills).
 */
export function xaAirRtW1nFmtU64D20Routine(): unknown {
  return [
    sym("routine"),
    "rt_w1n_fmt_u64_d20",
    [[sym("q1"), sym("i64")], [sym("r0"), sym("i64")], [sym("neg"), sym("i64")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [sym("q2"), sym("i64"), [sym("shr"), [sym("umulh"), sym("q1"), -6067343680855748867n], 26n]],
        [sym("r1"), sym("i64"), [sym("-"), sym("q1"), [sym("*"), sym("q2"), 100000000n]]],
        [
          sym("tlen"),
          sym("i64"),
          [
            sym("if"),
            [sym("u<"), sym("q2"), 100n],
            [sym("select"), [sym("u<"), sym("q2"), 10n], 1n, 2n],
            [sym("select"), [sym("u<"), sym("q2"), 1000n], 3n, 4n]
          ]
        ],
        [sym("tot_len"), sym("i64"), [sym("+"), [sym("+"), sym("tlen"), 16n], sym("neg")]],
        [sym("hp"), sym("i64"), [sym("hp-get")]],
        [sym("end"), sym("i64"), [sym("+"), sym("hp"), 40n]]
      ],
      [
        sym("if"),
        [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
        [sym("tailcall"), "rt_w1n_fmt_d20_slow", sym("q2"), sym("r1"), sym("r0"), sym("tlen"), sym("neg")]
      ],
      [sym("hp-set"), sym("end")],
      [
        sym("let*"),
        [
          [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]],
          [sym("p0"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), 16n, sym("neg")]]],
          [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p0"), sym("tlen")]]
        ],
        [sym("store"), sym("i64"), sym("p"), 0n, 10256n],
        [sym("store"), sym("i64"), sym("p"), 8n, sym("tot_len")],
        [sym("store"), sym("i64"), sym("p"), 32n, 0n],
        [
          sym("if"),
          [sym("!="), sym("neg"), 0n],
          [sym("store"), sym("i8"), sym("p"), 16n, [sym("trunc"), sym("i8"), 45n]]
        ],
        [
          sym("let"),
          [[sym("tbl_i"), sym("i64"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14n]]],
          xaAirRtW1nStoreD4Stmt(sym("q2"), sym("tbl_i"), sym("p0")),
          xaAirRtW1nStoreD8Stmt(sym("r1"), sym("tbl_i"), sym("dst"), 0n),
          xaAirRtW1nStoreD8Stmt(sym("r0"), sym("tbl_i"), sym("dst"), 8n)
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2n]]]
      ]
    ]
  ];
}

/** Nursery-full fallback for 9..16 digit integers: allocates via rt_str_alloc then writes q1 and r0 via table copies. */
export function xaAirRtW1nFmtD16SlowRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1n_fmt_d16_slow",
    [
      [sym("q1"), sym("i64")],
      [sym("r0"), sym("i64")],
      [sym("hi_len"), sym("i64")],
      [sym("neg"), sym("i64")]
    ],
    sym("->"),
    [sym("val")],
    [
      sym("let*"),
      [
        [sym("tot_len"), sym("i64"), [sym("+"), [sym("+"), sym("hi_len"), 8n], sym("neg")]],
        [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot_len")]],
        [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 2n]]],
        [sym("p0"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), 16n, sym("neg")]]],
        [sym("tbl_i"), sym("i64"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14n]]
      ],
      [
        sym("if"),
        [sym("!="), sym("neg"), 0n],
        [sym("store"), sym("i8"), sym("p"), 16n, [sym("trunc"), sym("i8"), 45n]]
      ],
      [
        sym("if"),
        [sym("u<"), sym("q1"), 10000n],
        xaAirRtW1nStoreD4Stmt(sym("q1"), sym("tbl_i"), sym("p0")),
        [
          sym("let*"),
          [
            [sym("qa"), sym("i64"), [sym("shr"), [sym("*"), sym("q1"), 109951163n], 40n]],
            [sym("qb"), sym("i64"), [sym("-"), sym("q1"), [sym("*"), sym("qa"), 10000n]]],
            [sym("qbh"), sym("i64"), [sym("shr"), [sym("*"), sym("qb"), 5243n], 19n]],
            [sym("qbl"), sym("i64"), [sym("-"), sym("qb"), [sym("*"), sym("qbh"), 100n]]],
            [sym("pb"), sym("ptr"), [sym("ptr+"), sym("p0"), [sym("-"), sym("hi_len"), 4n]]]
          ],
          xaAirRtW1nStoreD4Stmt(sym("qa"), sym("tbl_i"), sym("p0")),
          [
            sym("store"),
            sym("i16"),
            sym("pb"),
            0n,
            [
              sym("load"),
              sym("i16"),
              [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("qbh"), 1n]]],
              0n
            ]
          ],
          [
            sym("store"),
            sym("i16"),
            sym("pb"),
            2n,
            [
              sym("load"),
              sym("i16"),
              [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("qbl"), 1n]]],
              0n
            ]
          ]
        ]
      ],
      xaAirRtW1nStoreD8Stmt(sym("r0"), sym("tbl_i"), [sym("ptr+"), sym("p0"), sym("hi_len")], 0n),
      [sym("ret"), sym("s")]
    ]
  ];
}

/** Nursery-full fallback for 17..20 digit integers: allocates via rt_str_alloc then writes q2, r1, r0 via table copies. */
export function xaAirRtW1nFmtD20SlowRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1n_fmt_d20_slow",
    [
      [sym("q2"), sym("i64")],
      [sym("r1"), sym("i64")],
      [sym("r0"), sym("i64")],
      [sym("tlen"), sym("i64")],
      [sym("neg"), sym("i64")]
    ],
    sym("->"),
    [sym("val")],
    [
      sym("let*"),
      [
        [sym("tot_len"), sym("i64"), [sym("+"), [sym("+"), sym("tlen"), 16n], sym("neg")]],
        [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot_len")]],
        [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 2n]]],
        [sym("p0"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), 16n, sym("neg")]]],
        [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p0"), sym("tlen")]],
        [sym("tbl_i"), sym("i64"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14n]]
      ],
      [
        sym("if"),
        [sym("!="), sym("neg"), 0n],
        [sym("store"), sym("i8"), sym("p"), 16n, [sym("trunc"), sym("i8"), 45n]]
      ],
      xaAirRtW1nStoreD4Stmt(sym("q2"), sym("tbl_i"), sym("p0")),
      xaAirRtW1nStoreD8Stmt(sym("r1"), sym("tbl_i"), sym("dst"), 0n),
      xaAirRtW1nStoreD8Stmt(sym("r0"), sym("tbl_i"), sym("dst"), 8n),
      [sym("ret"), sym("s")]
    ]
  ];
}

/**
 * Public export returning Wave 1 Numerics Alien-S v2 routines: arbitrary-precision BigInt ops,
 * fixnum/f64 arithmetic, Ryu shortest-decimal f64->str, and Eisel-Lemire/exact str->f64 parsing.
 */
export function xaAirRtW1nRoutines(): unknown {
  return append(
    xaAirRtW1nF64Binops(),
    cons(
      xaAirRtW1nFmtU64D8Routine(),
      cons(
        xaAirRtW1nFmtU64LongRoutine(),
        cons(
          xaAirRtW1nFmtU64D16Routine(),
          cons(
            xaAirRtW1nFmtU64D20Routine(),
            cons(
              xaAirRtW1nFmtD16SlowRoutine(),
              cons(
                xaAirRtW1nFmtD20SlowRoutine(),
                cons(
                  xaAirRtW1nParseFixnumFastRoutine(),
                  cons(
                    xaAirRtW1nScanDecExpRoutine(),
                    cons(
                      xaAirRtW1nRyuFormatRoutine([
                        sym("routine"),
                        "rt_ryu_format",
                        [[sym("abs_bits"), sym("i64")], [sym("sign"), sym("i64")], [sym("buf"), sym("ptr")]],
                        sym("->"),
                        [sym("i64")],
                        [sym("attrs"), sym("noguard")]
                      ], true),
                      cons(
                        xaAirRtW1nRyuFormatRoutine([
                          sym("routine"),
                          "rt_ryu",
                          [[sym("abs_bits"), sym("i64")], [sym("sign"), sym("i64")], [sym("buf"), sym("ptr")]],
                          sym("->"),
                          [sym("i64")],
                          [sym("attrs"), sym("noguard")]
                        ], null),
                        cons(
                          xaAirRtW1nRyuEmitRoutine([
                            sym("routine"),
                            "rt_ryu_emit_digits",
                            [
                              [sym("vr"), sym("i64")],
                              [sym("e10_tot"), sym("i64")],
                              [sym("sign"), sym("i64")],
                              [sym("buf"), sym("ptr")]
                            ],
                            sym("->"),
                            [sym("i64")],
                            [sym("attrs"), sym("noguard")]
                          ]),
                          [
                            [
                              sym("routine"),
                              "rt_err_f64_int",
                              null,
                              sym("->"),
                              null,
                              [sym("attrs"), sym("noguard"), sym("noreturn")],
                              [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_f64_int"]]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_fatal_sb_mem",
                              null,
                              sym("->"),
                              null,
                              [sym("attrs"), sym("noguard"), sym("noreturn")],
                              [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 424n]],
                                0n,
                                1n
                              ],
                              [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w1n_sb_mem"]]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_ws_prefix",
                              [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
                              sym("->"),
                              [sym("i64")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [[sym("i"), sym("i64"), 0n]],
                                [
                                  sym("while"),
                                  [sym("<"), sym("i"), sym("n")],
                                  [
                                    sym("let"),
                                    [
                                      [
                                        sym("c"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [
                                        sym("and"),
                                        [sym("!="), sym("c"), 32n],
                                        [sym("!="), sym("c"), 10n],
                                        [sym("!="), sym("c"), 9n],
                                        [sym("!="), sym("c"), 13n]
                                      ],
                                      [sym("break")]
                                    ],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                  ]
                                ],
                                [sym("ret"), sym("i")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_s2n_ws_fuel",
                              [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
                              sym("->"),
                              null,
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("call-void"),
                                "rt_w1n_sb_charge",
                                [sym("+"), [sym("call"), "rt_w1n_ws_prefix", sym("buf"), sym("n")], 1n]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_sb_charge",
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
                              "rt_alloc_big",
                              [[sym("nlimbs"), sym("i64")], [sym("sign"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("if"),
                                [
                                  sym("and"),
                                  [sym("u<="), sym("nlimbs"), 4n],
                                  [sym("u>="), sym("nlimbs"), 1n],
                                  [sym("!="), [sym("tc-load"), sym("sandbox")], 2n]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("shl"), sym("nlimbs"), 2n], 31n], -8n]],
                                    [sym("p"), sym("i64"), [sym("hp-get")]],
                                    [sym("end"), sym("i64"), [sym("+"), sym("p"), sym("totb")]]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("and"), [sym("u>="), sym("end"), sym("p")], [sym("u<="), sym("end"), [sym("hl-get")]]],
                                    [
                                      sym("let"),
                                      [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]],
                                      [sym("hp-set"), sym("end")],
                                      [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 48n]],
                                      [sym("store"), sym("i64"), sym("pp"), 8n, sym("sign")],
                                      [sym("store"), sym("i64"), sym("pp"), 16n, sym("nlimbs")],
                                      [sym("store"), sym("i64"), sym("pp"), 24n, 0n],
                                      [sym("if"), [sym("u>"), sym("nlimbs"), 2n], [sym("store"), sym("i64"), sym("pp"), 32n, 0n]],
                                      [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 6n]]]
                                    ]
                                  ]
                                ]
                              ],
                              [sym("tailcall"), "rt_w1n_alloc_big_slow", sym("nlimbs"), sym("sign")]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_alloc_big_slow",
                              [[sym("nlimbs"), sym("i64")], [sym("sign"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("if"),
                                [sym("or"), [sym("<"), sym("nlimbs"), 0n], [sym(">"), sym("nlimbs"), 134217720n]],
                                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
                              ],
                              [
                                sym("if"),
                                [sym("and"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n], [sym(">"), sym("nlimbs"), 4096n]],
                                [sym("progn"), [sym("call-void"), "rt_w1n_fatal_sb_mem"], [sym("ret"), [null]]]
                              ],
                              [
                                sym("let*"),
                                [
                                  [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("shl"), sym("nlimbs"), 2n], 31n], -8n]],
                                  [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                                  [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                                ],
                                [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 48n]],
                                [sym("store"), sym("i64"), sym("pp"), 8n, sym("sign")],
                                [sym("store"), sym("i64"), sym("pp"), 16n, sym("nlimbs")],
                                [
                                  sym("let"),
                                  [[sym("off"), sym("i64"), 24n]],
                                  [
                                    sym("while"),
                                    [sym("u<"), sym("off"), sym("totb")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("off")]], 0n, 0n],
                                    [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]
                                  ]
                                ],
                                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 6n]]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_alloc_big_raw",
                              [[sym("nlimbs"), sym("i64")], [sym("sign"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("if"),
                                [
                                  sym("or"),
                                  [sym("u<="), sym("nlimbs"), 4n],
                                  [sym("u>"), sym("nlimbs"), 134217720n],
                                  [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
                                ],
                                [sym("tailcall"), "rt_alloc_big", sym("nlimbs"), sym("sign")]
                              ],
                              [
                                sym("let*"),
                                [
                                  [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("shl"), sym("nlimbs"), 2n], 31n], -8n]],
                                  [sym("p"), sym("i64"), [sym("hp-get")]],
                                  [sym("end"), sym("i64"), [sym("+"), sym("p"), sym("totb")]]
                                ],
                                [
                                  sym("if"),
                                  [sym("and"), [sym("u>="), sym("end"), sym("p")], [sym("u<="), sym("end"), [sym("hl-get")]]],
                                  [
                                    sym("let"),
                                    [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]],
                                    [sym("hp-set"), sym("end")],
                                    [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 48n]],
                                    [sym("store"), sym("i64"), sym("pp"), 8n, sym("sign")],
                                    [sym("store"), sym("i64"), sym("pp"), 16n, sym("nlimbs")],
                                    [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8n], 0n],
                                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 6n]]]
                                  ]
                                ],
                                [sym("tailcall"), "rt_w1n_alloc_big_raw_slow", sym("totb"), sym("nlimbs"), sym("sign")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_alloc_big_raw_slow",
                              [[sym("totb"), sym("i64")], [sym("nlimbs"), sym("i64")], [sym("sign"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("let*"),
                                [
                                  [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                                  [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                                ],
                                [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 48n]],
                                [sym("store"), sym("i64"), sym("pp"), 8n, sym("sign")],
                                [sym("store"), sym("i64"), sym("pp"), 16n, sym("nlimbs")],
                                [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8n], 0n],
                                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 6n]]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_big_norm",
                              [[sym("x"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                                [sym("if"), [sym("=="), [sym("and"), sym("w"), 7n], 0n], [sym("ret"), sym("x")]],
                                [
                                  sym("let*"),
                                  [
                                    [sym("obj"), sym("i64"), [sym("-"), sym("w"), 6n]],
                                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]],
                                    [sym("limbs_p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("obj"), 24n]]]
                                  ],
                                  [
                                    sym("while"),
                                    [sym(">"), sym("n"), 0n],
                                    [
                                      sym("let"),
                                      [
                                        [
                                          sym("top"),
                                          sym("i64"),
                                          [
                                            sym("zext"),
                                            sym("i64"),
                                            [sym("load"), sym("i32"), sym("limbs_p"), [sym("*"), [sym("-"), sym("n"), 1n], 4n]]
                                          ]
                                        ]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("!="), sym("top"), 0n],
                                        [sym("break")],
                                        [sym("set!"), sym("n"), [sym("-"), sym("n"), 1n]]
                                      ]
                                    ]
                                  ],
                                  [sym("if"), [sym("<="), sym("n"), 0n], [sym("ret"), [sym("i64->val"), 0n]]],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n, sym("n")],
                                  [sym("if"), [sym(">"), sym("n"), 2n], [sym("ret"), sym("x")]],
                                  [
                                    sym("let"),
                                    [[sym("u"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("limbs_p"), 0n]]]],
                                    [
                                      sym("if"),
                                      [sym("=="), sym("n"), 2n],
                                      [
                                        sym("set!"),
                                        sym("u"),
                                        [
                                          sym("or"),
                                          sym("u"),
                                          [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("limbs_p"), 4n]], 32n]
                                        ]
                                      ]
                                    ],
                                    [
                                      sym("let"),
                                      [[sym("sign"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]]],
                                      [
                                        sym("if"),
                                        [sym(">="), sym("sign"), 0n],
                                        [
                                          sym("if"),
                                          [sym("u<="), sym("u"), 1152921504606846975n],
                                          [sym("ret"), [sym("i64->val"), [sym("shl"), sym("u"), 3n]]],
                                          [sym("ret"), sym("x")]
                                        ],
                                        [
                                          sym("if"),
                                          [sym("u<="), sym("u"), 1152921504606846976n],
                                          [sym("ret"), [sym("i64->val"), [sym("shl"), [sym("-"), 0n, sym("u")], 3n]]],
                                          [sym("ret"), sym("x")]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_to_big",
                              [[sym("x"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("let*"),
                                [
                                  [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                                  [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
                                ],
                                [sym("if"), [sym("=="), sym("tg"), 6n], [sym("ret"), sym("x")]],
                                [
                                  sym("if"),
                                  [sym("!="), sym("tg"), 0n],
                                  [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [sym("v"), sym("i64"), [sym("sar"), sym("w"), 3n]],
                                    [sym("sign"), sym("i64"), [sym("if"), [sym("<"), sym("v"), 0n], -1n, 1n]],
                                    [sym("u"), sym("i64"), [sym("if"), [sym("<"), sym("v"), 0n], [sym("-"), 0n, sym("v")], sym("v")]],
                                    [sym("hi"), sym("i64"), [sym("shr"), sym("u"), 32n]],
                                    [sym("nl"), sym("i64"), [sym("if"), [sym("=="), sym("hi"), 0n], 1n, 2n]],
                                    [sym("b"), sym("val"), [sym("call"), "rt_alloc_big", sym("nl"), sym("sign")]],
                                    [sym("bo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("b")], 6n]],
                                    [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bo"), 24n]]]
                                  ],
                                  [sym("store"), sym("i32"), sym("lp"), 0n, [sym("trunc"), sym("i32"), sym("u")]],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("nl"), 2n],
                                    [sym("store"), sym("i32"), sym("lp"), 4n, [sym("trunc"), sym("i32"), sym("hi")]]
                                  ],
                                  [sym("ret"), sym("b")]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_u64_to_val",
                              [[sym("x"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("if"),
                                [sym("u<="), sym("x"), 1152921504606846975n],
                                [sym("ret"), [sym("i64->val"), [sym("shl"), sym("x"), 3n]]]
                              ],
                              [
                                sym("let*"),
                                [
                                  [sym("b"), sym("val"), [sym("call"), "rt_alloc_big", 2n, 1n]],
                                  [sym("bo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("b")], 6n]],
                                  [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bo"), 24n]]]
                                ],
                                [sym("store"), sym("i32"), sym("lp"), 0n, [sym("trunc"), sym("i32"), sym("x")]],
                                [sym("store"), sym("i32"), sym("lp"), 4n, [sym("trunc"), sym("i32"), [sym("shr"), sym("x"), 32n]]],
                                [sym("ret"), sym("b")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_i64_to_val",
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
                                [sym("ret"), [sym("i64->val"), [sym("shl"), sym("x"), 3n]]]
                              ],
                              [
                                sym("if"),
                                [sym(">"), sym("x"), 1152921504606846975n],
                                [sym("tailcall"), "rt_u64_to_val", sym("x")]
                              ],
                              [
                                sym("let*"),
                                [
                                  [sym("u"), sym("i64"), [sym("-"), 0n, sym("x")]],
                                  [sym("b"), sym("val"), [sym("call"), "rt_alloc_big", 2n, -1n]],
                                  [sym("bo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("b")], 6n]],
                                  [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bo"), 24n]]]
                                ],
                                [sym("store"), sym("i32"), sym("lp"), 0n, [sym("trunc"), sym("i32"), sym("u")]],
                                [sym("store"), sym("i32"), sym("lp"), 4n, [sym("trunc"), sym("i32"), [sym("shr"), sym("u"), 32n]]],
                                [sym("ret"), sym("b")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_val_to_i64",
                              [[sym("x"), sym("val")]],
                              sym("->"),
                              [sym("i64")],
                              [sym("attrs"), sym("noguard")],
                              [sym("tailcall"), "rt_val_to_i64_checked", sym("x"), 0n]
                            ],
                            [
                              sym("routine"),
                              "rt_val_to_raw_i64",
                              [[sym("x"), sym("val")]],
                              sym("->"),
                              [sym("i64")],
                              [sym("attrs"), sym("noguard")],
                              [sym("tailcall"), "rt_val_to_i64_checked", sym("x"), 1n]
                            ],
                            [
                              sym("routine"),
                              "rt_val_to_i64_overflow",
                              [[sym("raw"), sym("i64")]],
                              sym("->"),
                              null,
                              [sym("attrs"), sym("noguard")],
                              [sym("if"), [sym("=="), sym("raw"), 0n], [sym("tailcall"), "rt_prim_oob"]],
                              [sym("tailcall"), "rt_err_i64raw_ovf"]
                            ],
                            [
                              sym("routine"),
                              "rt_val_to_i64_checked",
                              [[sym("x"), sym("val")], [sym("raw"), sym("i64")]],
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
                                    [sym("obj"), sym("i64"), [sym("-"), sym("w"), 6n]],
                                    [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("u>"), sym("nl"), 2n],
                                    [sym("progn"), [sym("call-void"), "rt_val_to_i64_overflow", sym("raw")], [sym("ret"), 0n]]
                                  ],
                                  [
                                    sym("let"),
                                    [[sym("u"), sym("i64"), 0n]],
                                    [
                                      sym("if"),
                                      [sym(">"), sym("nl"), 0n],
                                      [
                                        sym("let"),
                                        [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("obj"), 24n]]]],
                                        [sym("set!"), sym("u"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), 0n]]],
                                        [
                                          sym("if"),
                                          [sym("=="), sym("nl"), 2n],
                                          [
                                            sym("set!"),
                                            sym("u"),
                                            [
                                              sym("or"),
                                              sym("u"),
                                              [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), 4n]], 32n]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ],
                                    [
                                      sym("let"),
                                      [[sym("sign"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]]],
                                      [
                                        sym("if"),
                                        [sym(">="), sym("sign"), 0n],
                                        [
                                          sym("progn"),
                                          [
                                            sym("if"),
                                            [sym("u>="), sym("u"), -9223372036854775808n],
                                            [sym("progn"), [sym("call-void"), "rt_val_to_i64_overflow", sym("raw")], [sym("ret"), 0n]]
                                          ],
                                          [sym("ret"), sym("u")]
                                        ],
                                        [
                                          sym("progn"),
                                          [
                                            sym("if"),
                                            [sym("u>"), sym("u"), -9223372036854775808n],
                                            [sym("progn"), [sym("call-void"), "rt_val_to_i64_overflow", sym("raw")], [sym("ret"), 0n]]
                                          ],
                                          [sym("ret"), [sym("-"), 0n, sym("u")]]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_big_cmp_abs",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                              sym("->"),
                              [sym("i64")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let*"),
                                [
                                  [sym("pa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6n]]],
                                  [sym("pb"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 6n]]],
                                  [sym("na"), sym("i64"), [sym("load"), sym("i64"), sym("pa"), 16n]],
                                  [sym("nb"), sym("i64"), [sym("load"), sym("i64"), sym("pb"), 16n]]
                                ],
                                [sym("if"), [sym("u<"), sym("na"), sym("nb")], [sym("ret"), -1n]],
                                [sym("if"), [sym("u>"), sym("na"), sym("nb")], [sym("ret"), 1n]],
                                [
                                  sym("let"),
                                  [[sym("i"), sym("i64"), sym("na")]],
                                  [
                                    sym("while"),
                                    [sym(">="), sym("i"), 2n],
                                    [sym("set!"), sym("i"), [sym("-"), sym("i"), 2n]],
                                    [
                                      sym("let"),
                                      [
                                        [sym("va"), sym("i64"), [sym("loadx"), sym("i64"), sym("pa"), sym("i"), 4n, 24n]],
                                        [sym("vb"), sym("i64"), [sym("loadx"), sym("i64"), sym("pb"), sym("i"), 4n, 24n]]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("!="), sym("va"), sym("vb")],
                                        [sym("ret"), [sym("select"), [sym("u<"), sym("va"), sym("vb")], -1n, 1n]]
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("i"), 1n],
                                    [
                                      sym("let"),
                                      [
                                        [sym("va"), sym("i32"), [sym("load"), sym("i32"), sym("pa"), 24n]],
                                        [sym("vb"), sym("i32"), [sym("load"), sym("i32"), sym("pb"), 24n]]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("!="), sym("va"), sym("vb")],
                                        [sym("ret"), [sym("select"), [sym("u<"), sym("va"), sym("vb")], -1n, 1n]]
                                      ]
                                    ]
                                  ],
                                  [sym("ret"), 0n]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_big_add_abs",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("sign"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("let*"),
                                [
                                  [
                                    sym("na"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6n]], 16n]
                                  ],
                                  [
                                    sym("nb"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 6n]], 16n]
                                  ],
                                  [sym("a_long"), sym("b1"), [sym("u>="), sym("na"), sym("nb")]],
                                  [sym("n"), sym("i64"), [sym("select"), sym("a_long"), sym("na"), sym("nb")]],
                                  [sym("k"), sym("i64"), [sym("select"), sym("a_long"), sym("nb"), sym("na")]]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                                  [sym("call-void"), "rt_w1n_sb_charge", [sym("+"), sym("n"), 2n]]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [
                                      sym("out"),
                                      sym("val"),
                                      [sym("call"), "rt_w1n_alloc_big_raw", [sym("+"), sym("n"), 1n], sym("sign")]
                                    ],
                                    [sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 18n]]],
                                    [sym("lb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], 18n]]],
                                    [sym("lo"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18n]]],
                                    [sym("i"), sym("i64"), 0n],
                                    [sym("carry"), sym("i64"), 0n]
                                  ],
                                  [
                                    sym("let"),
                                    [[sym("kp"), sym("i64"), [sym("shr"), sym("k"), 1n]], [sym("j"), sym("i64"), 0n]],
                                    [
                                      sym("while"),
                                      [sym("u<"), sym("j"), sym("kp")],
                                      [
                                        sym("let*"),
                                        [
                                          [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("la"), sym("j"), 8n, 0n]],
                                          [sym("y"), sym("i64"), [sym("loadx"), sym("i64"), sym("lb"), sym("j"), 8n, 0n]],
                                          [true, sym("i64"), [sym("+"), [sym("+"), sym("x"), sym("y")], sym("carry")]]
                                        ],
                                        [sym("storex"), sym("i64"), sym("lo"), sym("j"), 8n, 0n, true],
                                        [
                                          sym("set!"),
                                          sym("carry"),
                                          [
                                            sym("shr"),
                                            [
                                              sym("or"),
                                              [sym("and"), sym("x"), sym("y")],
                                              [sym("and"), [sym("or"), sym("x"), sym("y")], [sym("xor"), true, -1n]]
                                            ],
                                            63n
                                          ]
                                        ],
                                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                                      ]
                                    ],
                                    [sym("set!"), sym("i"), [sym("shl"), sym("kp"), 1n]]
                                  ],
                                  [
                                    sym("while"),
                                    [sym("u<"), sym("i"), sym("k")],
                                    [
                                      sym("let"),
                                      [
                                        [
                                          sym("s"),
                                          sym("i64"),
                                          [
                                            sym("+"),
                                            [
                                              sym("+"),
                                              [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("la"), sym("i"), 4n, 0n]],
                                              [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("lb"), sym("i"), 4n, 0n]]
                                            ],
                                            sym("carry")
                                          ]
                                        ]
                                      ],
                                      [sym("storex"), sym("i32"), sym("lo"), sym("i"), 4n, 0n, [sym("trunc"), sym("i32"), sym("s")]],
                                      [sym("set!"), sym("carry"), [sym("shr"), sym("s"), 32n]],
                                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                    ]
                                  ],
                                  [
                                    sym("let"),
                                    [[sym("rest"), sym("ptr"), [sym("if"), sym("a_long"), sym("la"), sym("lb")]]],
                                    [
                                      sym("let"),
                                      [
                                        [sym("rp"), sym("ptr"), [sym("ptr+"), sym("rest"), [sym("shl"), sym("i"), 2n]]],
                                        [sym("op"), sym("ptr"), [sym("ptr+"), sym("lo"), [sym("shl"), sym("i"), 2n]]],
                                        [sym("rn"), sym("i64"), [sym("shr"), [sym("-"), sym("n"), sym("i")], 1n]],
                                        [sym("j"), sym("i64"), 0n]
                                      ],
                                      [
                                        sym("while"),
                                        [sym("u<"), sym("j"), sym("rn")],
                                        [
                                          sym("let*"),
                                          [
                                            [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("rp"), sym("j"), 8n, 0n]],
                                            [true, sym("i64"), [sym("+"), sym("x"), sym("carry")]]
                                          ],
                                          [sym("storex"), sym("i64"), sym("op"), sym("j"), 8n, 0n, true],
                                          [sym("set!"), sym("carry"), [sym("shr"), [sym("and"), sym("x"), [sym("xor"), true, -1n]], 63n]],
                                          [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                                        ]
                                      ],
                                      [sym("set!"), sym("i"), [sym("+"), sym("i"), [sym("shl"), sym("rn"), 1n]]]
                                    ],
                                    [
                                      sym("while"),
                                      [sym("u<"), sym("i"), sym("n")],
                                      [
                                        sym("let"),
                                        [
                                          [
                                            sym("s"),
                                            sym("i64"),
                                            [
                                              sym("+"),
                                              [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("rest"), sym("i"), 4n, 0n]],
                                              sym("carry")
                                            ]
                                          ]
                                        ],
                                        [sym("storex"), sym("i32"), sym("lo"), sym("i"), 4n, 0n, [sym("trunc"), sym("i32"), sym("s")]],
                                        [sym("set!"), sym("carry"), [sym("shr"), sym("s"), 32n]],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                      ]
                                    ]
                                  ],
                                  [sym("storex"), sym("i32"), sym("lo"), sym("n"), 4n, 0n, [sym("trunc"), sym("i32"), sym("carry")]],
                                  [sym("tailcall"), "rt_big_norm", sym("out")]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_big_sub_abs",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("sign"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("let*"),
                                [
                                  [
                                    sym("na"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6n]], 16n]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                                  [sym("call-void"), "rt_w1n_sb_charge", [sym("+"), sym("na"), 1n]]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [sym("out"), sym("val"), [sym("call"), "rt_w1n_alloc_big_raw", sym("na"), sym("sign")]],
                                    [
                                      sym("nb"),
                                      sym("i64"),
                                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 6n]], 16n]
                                    ],
                                    [sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 18n]]],
                                    [sym("lb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], 18n]]],
                                    [sym("lo"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18n]]],
                                    [sym("i"), sym("i64"), 0n],
                                    [sym("borrow"), sym("i64"), 0n]
                                  ],
                                  [
                                    sym("let"),
                                    [[sym("kp"), sym("i64"), [sym("shr"), sym("nb"), 1n]], [sym("j"), sym("i64"), 0n]],
                                    [
                                      sym("while"),
                                      [sym("u<"), sym("j"), sym("kp")],
                                      [
                                        sym("let*"),
                                        [
                                          [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("la"), sym("j"), 8n, 0n]],
                                          [sym("y"), sym("i64"), [sym("loadx"), sym("i64"), sym("lb"), sym("j"), 8n, 0n]],
                                          [true, sym("i64"), [sym("-"), [sym("-"), sym("x"), sym("y")], sym("borrow")]]
                                        ],
                                        [sym("storex"), sym("i64"), sym("lo"), sym("j"), 8n, 0n, true],
                                        [
                                          sym("set!"),
                                          sym("borrow"),
                                          [
                                            sym("shr"),
                                            [
                                              sym("or"),
                                              [sym("and"), [sym("xor"), sym("x"), -1n], sym("y")],
                                              [sym("and"), [sym("xor"), [sym("xor"), sym("x"), sym("y")], -1n], true]
                                            ],
                                            63n
                                          ]
                                        ],
                                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                                      ]
                                    ],
                                    [sym("set!"), sym("i"), [sym("shl"), sym("kp"), 1n]]
                                  ],
                                  [
                                    sym("while"),
                                    [sym("u<"), sym("i"), sym("nb")],
                                    [
                                      sym("let"),
                                      [
                                        [
                                          sym("d"),
                                          sym("i64"),
                                          [
                                            sym("-"),
                                            [
                                              sym("-"),
                                              [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("la"), sym("i"), 4n, 0n]],
                                              [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("lb"), sym("i"), 4n, 0n]]
                                            ],
                                            sym("borrow")
                                          ]
                                        ]
                                      ],
                                      [sym("storex"), sym("i32"), sym("lo"), sym("i"), 4n, 0n, [sym("trunc"), sym("i32"), sym("d")]],
                                      [sym("set!"), sym("borrow"), [sym("shr"), sym("d"), 63n]],
                                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                    ]
                                  ],
                                  [
                                    sym("let"),
                                    [
                                      [sym("rp"), sym("ptr"), [sym("ptr+"), sym("la"), [sym("shl"), sym("i"), 2n]]],
                                      [sym("op"), sym("ptr"), [sym("ptr+"), sym("lo"), [sym("shl"), sym("i"), 2n]]],
                                      [sym("rn"), sym("i64"), [sym("shr"), [sym("-"), sym("na"), sym("i")], 1n]],
                                      [sym("j"), sym("i64"), 0n]
                                    ],
                                    [
                                      sym("while"),
                                      [sym("u<"), sym("j"), sym("rn")],
                                      [
                                        sym("let*"),
                                        [
                                          [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("rp"), sym("j"), 8n, 0n]],
                                          [true, sym("i64"), [sym("-"), sym("x"), sym("borrow")]]
                                        ],
                                        [sym("storex"), sym("i64"), sym("op"), sym("j"), 8n, 0n, true],
                                        [sym("set!"), sym("borrow"), [sym("shr"), [sym("and"), [sym("xor"), sym("x"), -1n], true], 63n]],
                                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                                      ]
                                    ],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), [sym("shl"), sym("rn"), 1n]]]
                                  ],
                                  [
                                    sym("while"),
                                    [sym("u<"), sym("i"), sym("na")],
                                    [
                                      sym("let"),
                                      [
                                        [
                                          sym("d"),
                                          sym("i64"),
                                          [
                                            sym("-"),
                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("la"), sym("i"), 4n, 0n]],
                                            sym("borrow")
                                          ]
                                        ]
                                      ],
                                      [sym("storex"), sym("i32"), sym("lo"), sym("i"), 4n, 0n, [sym("trunc"), sym("i32"), sym("d")]],
                                      [sym("set!"), sym("borrow"), [sym("shr"), sym("d"), 63n]],
                                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                    ]
                                  ],
                                  [sym("tailcall"), "rt_big_norm", sym("out")]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_neg",
                              [[sym("x"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                                [
                                  sym("if"),
                                  [sym("=="), [sym("and"), sym("w"), 7n], 0n],
                                  [
                                    sym("let-mv"),
                                    [[sym("d"), sym("i64")], [sym("ov"), sym("b1")]],
                                    [sym("sub-ovf"), 0n, sym("w")],
                                    [sym("if"), [sym("not"), sym("ov")], [sym("ret"), [sym("i64->val"), sym("d")]]]
                                  ]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [sym("bx"), sym("val"), [sym("call"), "rt_to_big", sym("x")]],
                                    [sym("ob0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bx")], 6n]],
                                    [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 16n]],
                                    [
                                      sym("sg"),
                                      sym("i64"),
                                      [sym("-"), 0n, [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 8n]]
                                    ],
                                    [sym("out"), sym("val"), [sym("call"), "rt_alloc_big", sym("nl"), sym("sg")]],
                                    [
                                      sym("lb"),
                                      sym("ptr"),
                                      [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bx")], 6n], 24n]]
                                    ],
                                    [
                                      sym("lo"),
                                      sym("ptr"),
                                      [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 6n], 24n]]
                                    ],
                                    [sym("i"), sym("i64"), 0n]
                                  ],
                                  [
                                    sym("while"),
                                    [sym("u<"), sym("i"), sym("nl")],
                                    [
                                      sym("store"),
                                      sym("i32"),
                                      sym("lo"),
                                      [sym("*"), sym("i"), 4n],
                                      [sym("load"), sym("i32"), sym("lb"), [sym("*"), sym("i"), 4n]]
                                    ],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                  ],
                                  [sym("tailcall"), "rt_big_norm", sym("out")]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_f64_both",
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
                                [sym("if"), [sym("!="), [sym("and"), sym("wa"), 7n], 5n], [sym("ret"), 0n]],
                                [
                                  sym("if"),
                                  [
                                    sym("!="),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 0n], 248n],
                                    216n
                                  ],
                                  [sym("ret"), 0n]
                                ],
                                [sym("if"), [sym("!="), [sym("and"), sym("wb"), 7n], 5n], [sym("ret"), 0n]],
                                [
                                  sym("if"),
                                  [
                                    sym("!="),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 0n], 248n],
                                    216n
                                  ],
                                  [sym("ret"), 0n]
                                ],
                                [sym("ret"), 1n]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_add2",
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
                                  [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [
                                    sym("let-mv"),
                                    [[sym("s"), sym("i64")], [sym("ov"), sym("b1")]],
                                    [sym("add-ovf"), sym("wa"), sym("wb")],
                                    [sym("if"), [sym("not"), sym("ov")], [sym("ret"), [sym("i64->val"), sym("s")]]]
                                  ]
                                ],
                                [sym("tailcall"), "rt_w1n_add_slow", sym("a"), sym("b")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_add_slow",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("if"),
                                [
                                  sym("and"),
                                  [
                                    sym("=="),
                                    [sym("and"), [sym("or"), [sym("val->i64"), sym("a")], [sym("val->i64"), sym("b")]], 7n],
                                    0n
                                  ],
                                  [sym("!="), [sym("tc-load"), sym("sandbox")], 2n]
                                ],
                                [
                                  sym("tailcall"),
                                  "rt_i64_to_val",
                                  [
                                    sym("+"),
                                    [sym("sar"), [sym("val->i64"), sym("a")], 3n],
                                    [sym("sar"), [sym("val->i64"), sym("b")], 3n]
                                  ]
                                ]
                              ],
                              [sym("tailcall"), "rt_w1n_add_gen", sym("a"), sym("b")]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_add_gen",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("if"),
                                [sym("=="), [sym("call"), "rt_f64_both", sym("a"), sym("b")], 1n],
                                [sym("tailcall"), "rt_b_f64_add", sym("a"), sym("b")]
                              ],
                              [
                                sym("let*"),
                                [
                                  [sym("ba"), sym("val"), [sym("call"), "rt_to_big", sym("a")]],
                                  [sym("bb"), sym("val"), [sym("call"), "rt_to_big", sym("b")]],
                                  [
                                    sym("sa"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ba")], 6n]], 8n]
                                  ],
                                  [
                                    sym("sb"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("bb")], 6n]], 8n]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("sa"), sym("sb")],
                                  [sym("tailcall"), "rt_big_add_abs", sym("ba"), sym("bb"), sym("sa")]
                                ],
                                [
                                  sym("if"),
                                  [sym("<"), [sym("call"), "rt_big_cmp_abs", sym("ba"), sym("bb")], 0n],
                                  [sym("tailcall"), "rt_big_sub_abs", sym("bb"), sym("ba"), sym("sb")],
                                  [sym("tailcall"), "rt_big_sub_abs", sym("ba"), sym("bb"), sym("sa")]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_sub2",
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
                                  [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [
                                    sym("let-mv"),
                                    [[sym("d"), sym("i64")], [sym("ov"), sym("b1")]],
                                    [sym("sub-ovf"), sym("wa"), sym("wb")],
                                    [sym("if"), [sym("not"), sym("ov")], [sym("ret"), [sym("i64->val"), sym("d")]]]
                                  ]
                                ],
                                [sym("tailcall"), "rt_w1n_sub_slow", sym("a"), sym("b")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_sub_slow",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("if"),
                                [
                                  sym("and"),
                                  [
                                    sym("=="),
                                    [sym("and"), [sym("or"), [sym("val->i64"), sym("a")], [sym("val->i64"), sym("b")]], 7n],
                                    0n
                                  ],
                                  [sym("!="), [sym("tc-load"), sym("sandbox")], 2n]
                                ],
                                [
                                  sym("tailcall"),
                                  "rt_i64_to_val",
                                  [
                                    sym("-"),
                                    [sym("sar"), [sym("val->i64"), sym("a")], 3n],
                                    [sym("sar"), [sym("val->i64"), sym("b")], 3n]
                                  ]
                                ]
                              ],
                              [sym("tailcall"), "rt_w1n_sub_gen", sym("a"), sym("b")]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_sub_gen",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("if"),
                                [sym("=="), [sym("call"), "rt_f64_both", sym("a"), sym("b")], 1n],
                                [sym("tailcall"), "rt_b_f64_sub", sym("a"), sym("b")]
                              ],
                              [
                                sym("if"),
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                                [
                                  sym("let*"),
                                  [
                                    [sym("rhs"), sym("val"), [sym("call"), "rt_neg", sym("b")]],
                                    [sym("ba"), sym("val"), [sym("call"), "rt_to_big", sym("a")]],
                                    [sym("bb"), sym("val"), [sym("call"), "rt_to_big", sym("rhs")]],
                                    [
                                      sym("sb"),
                                      sym("i64"),
                                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("bb")], 6n]], 8n]
                                    ]
                                  ],
                                  [sym("tailcall"), "rt_w1n_add_big_signed", sym("ba"), sym("bb"), sym("sb")]
                                ]
                              ],
                              [
                                sym("let*"),
                                [
                                  [sym("bb"), sym("val"), [sym("call"), "rt_to_big", sym("b")]],
                                  [sym("ba"), sym("val"), [sym("call"), "rt_to_big", sym("a")]],
                                  [
                                    sym("bsign"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("bb")], 6n]], 8n]
                                  ]
                                ],
                                [
                                  sym("tailcall"),
                                  "rt_w1n_add_big_signed",
                                  sym("ba"),
                                  sym("bb"),
                                  [
                                    sym("select"),
                                    [sym("=="), [sym("val->i64"), sym("b")], 0n],
                                    sym("bsign"),
                                    [sym("-"), 0n, sym("bsign")]
                                  ]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_add_big_signed",
                              [[sym("ba"), sym("val")], [sym("bb"), sym("val")], [sym("sb"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [
                                  [
                                    sym("sa"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ba")], 6n]], 8n]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("sa"), sym("sb")],
                                  [sym("tailcall"), "rt_big_add_abs", sym("ba"), sym("bb"), sym("sa")]
                                ],
                                [
                                  sym("if"),
                                  [sym("<"), [sym("call"), "rt_big_cmp_abs", sym("ba"), sym("bb")], 0n],
                                  [sym("tailcall"), "rt_big_sub_abs", sym("bb"), sym("ba"), sym("sb")]
                                ],
                                [sym("tailcall"), "rt_big_sub_abs", sym("ba"), sym("bb"), sym("sa")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_mul2",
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
                                  [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [
                                    sym("let-mv"),
                                    [[sym("p"), sym("i64")], [sym("ov"), sym("b1")]],
                                    [sym("mul-ovf"), [sym("sar"), sym("wa"), 3n], sym("wb")],
                                    [sym("if"), [sym("not"), sym("ov")], [sym("ret"), [sym("i64->val"), sym("p")]]]
                                  ]
                                ],
                                [sym("tailcall"), "rt_w1n_mul_slow", sym("a"), sym("b")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_mul_slow",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("if"),
                                [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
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
                                    [sym("=="), [sym("or"), sym("ta"), sym("tb")], 0n],
                                    [sym("tailcall"), "rt_w1n_mul_fix", [sym("sar"), sym("wa"), 3n], [sym("sar"), sym("wb"), 3n]]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("and"), [sym("=="), sym("ta"), 6n], [sym("=="), sym("tb"), 0n]],
                                    [sym("tailcall"), "rt_w1n_mul_big_fix", sym("a"), [sym("sar"), sym("wb"), 3n]]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("and"), [sym("=="), sym("ta"), 0n], [sym("=="), sym("tb"), 6n]],
                                    [sym("tailcall"), "rt_w1n_mul_big_fix", sym("b"), [sym("sar"), sym("wa"), 3n]]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("and"), [sym("=="), sym("ta"), 6n], [sym("=="), sym("tb"), 6n]],
                                    [
                                      sym("let"),
                                      [
                                        [
                                          sym("na"),
                                          sym("i64"),
                                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 6n]], 16n]
                                        ],
                                        [
                                          sym("nb"),
                                          sym("i64"),
                                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 6n]], 16n]
                                        ]
                                      ],
                                      [
                                        sym("if"),
                                        [
                                          sym("and"),
                                          [sym("u<="), sym("na"), 4n],
                                          [sym("u<="), sym("nb"), 4n],
                                          [sym("or"), [sym("u>"), sym("na"), 2n], [sym("u>"), sym("nb"), 2n]]
                                        ],
                                        [sym("tailcall"), "rt_w1n_mul_big_small", sym("a"), sym("b"), sym("na"), sym("nb")]
                                      ],
                                      [
                                        sym("if"),
                                        [
                                          sym("and"),
                                          [sym("or"), [sym("u>"), sym("na"), 2n], [sym("u>"), sym("nb"), 2n]],
                                          [sym("u<="), [sym("+"), sym("na"), sym("nb")], 134217700n]
                                        ],
                                        [sym("tailcall"), "rt_w1n_mul_big64", sym("a"), sym("b")]
                                      ]
                                    ]
                                  ]
                                ]
                              ],
                              [sym("tailcall"), "rt_w1n_mul_gen", sym("a"), sym("b")]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_mul_gen",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("if"),
                                [sym("=="), [sym("call"), "rt_f64_both", sym("a"), sym("b")], 1n],
                                [sym("tailcall"), "rt_b_f64_mul", sym("a"), sym("b")]
                              ],
                              [
                                sym("let*"),
                                [
                                  [sym("ba"), sym("val"), [sym("call"), "rt_to_big", sym("a")]],
                                  [sym("bb"), sym("val"), [sym("call"), "rt_to_big", sym("b")]],
                                  [sym("oa0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("ba")], 6n]],
                                  [sym("ob0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bb")], 6n]],
                                  [sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa0")], 16n]],
                                  [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 16n]],
                                  [sym("sa"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa0")], 8n]],
                                  [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 8n]]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                                  [sym("call-void"), "rt_w1n_sb_charge", [sym("+"), [sym("*"), sym("na"), sym("nb")], 1n]]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [
                                      sym("out"),
                                      sym("val"),
                                      [sym("call"), "rt_alloc_big", [sym("+"), sym("na"), sym("nb")], [sym("*"), sym("sa"), sym("sb")]]
                                    ],
                                    [sym("pa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ba")], 6n]]],
                                    [sym("pb"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("bb")], 6n]]],
                                    [sym("po"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("out")], 6n]]]
                                  ],
                                  [
                                    sym("if"),
                                    [
                                      sym("and"),
                                      [sym("<="), sym("na"), 2n],
                                      [sym("<="), sym("nb"), 2n],
                                      [sym(">="), [sym("+"), sym("na"), sym("nb")], 2n]
                                    ],
                                    [
                                      sym("let*"),
                                      [
                                        [sym("x"), sym("i64"), [sym("call"), "rt_w1n_big_u64", sym("pa"), sym("na")]],
                                        [sym("y"), sym("i64"), [sym("call"), "rt_w1n_big_u64", sym("pb"), sym("nb")]],
                                        [sym("lo"), sym("i64"), [sym("*"), sym("x"), sym("y")]]
                                      ],
                                      [sym("store"), sym("i64"), sym("po"), 24n, sym("lo")],
                                      [
                                        sym("if"),
                                        [sym("=="), [sym("+"), sym("na"), sym("nb")], 4n],
                                        [sym("store"), sym("i64"), sym("po"), 32n, [sym("umulh"), sym("x"), sym("y")]],
                                        [
                                          sym("if"),
                                          [sym("=="), [sym("+"), sym("na"), sym("nb")], 3n],
                                          [
                                            sym("store"),
                                            sym("i32"),
                                            sym("po"),
                                            32n,
                                            [sym("trunc"), sym("i32"), [sym("umulh"), sym("x"), sym("y")]]
                                          ]
                                        ]
                                      ],
                                      [sym("tailcall"), "rt_big_norm", sym("out")]
                                    ]
                                  ],
                                  [
                                    sym("let"),
                                    [[sym("i"), sym("i64"), 0n]],
                                    [
                                      sym("while"),
                                      [sym("u<"), sym("i"), sym("na")],
                                      [
                                        sym("let"),
                                        [
                                          [
                                            sym("ai"),
                                            sym("i64"),
                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("pa"), sym("i"), 4n, 24n]]
                                          ],
                                          [sym("loi"), sym("ptr"), [sym("ptr+"), sym("po"), [sym("+"), [sym("shl"), sym("i"), 2n], 24n]]],
                                          [sym("j"), sym("i64"), 0n],
                                          [sym("carry"), sym("i64"), 0n]
                                        ],
                                        [
                                          sym("while"),
                                          [sym("u<"), sym("j"), sym("nb")],
                                          [
                                            sym("let*"),
                                            [
                                              [
                                                sym("bj"),
                                                sym("i64"),
                                                [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("pb"), sym("j"), 4n, 24n]]
                                              ],
                                              [
                                                sym("cur"),
                                                sym("i64"),
                                                [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("loi"), sym("j"), 4n, 0n]]
                                              ],
                                              [
                                                sym("prod"),
                                                sym("i64"),
                                                [sym("+"), [sym("+"), [sym("*"), sym("ai"), sym("bj")], sym("cur")], sym("carry")]
                                              ]
                                            ],
                                            [sym("storex"), sym("i32"), sym("loi"), sym("j"), 4n, 0n, [sym("trunc"), sym("i32"), sym("prod")]],
                                            [sym("set!"), sym("carry"), [sym("shr"), sym("prod"), 32n]],
                                            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                                          ]
                                        ],
                                        [sym("storex"), sym("i32"), sym("loi"), sym("j"), 4n, 0n, [sym("trunc"), sym("i32"), sym("carry")]]
                                      ],
                                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                    ]
                                  ],
                                  [sym("tailcall"), "rt_big_norm", sym("out")]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_mul_fix",
                              [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let*"),
                                [
                                  [
                                    sym("sign"),
                                    sym("i64"),
                                    [sym("select"), [sym("<"), [sym("xor"), sym("x"), sym("y")], 0n], -1n, 1n]
                                  ],
                                  [
                                    sym("ux"),
                                    sym("i64"),
                                    [sym("select"), [sym("<"), sym("x"), 0n], [sym("-"), 0n, sym("x")], sym("x")]
                                  ],
                                  [
                                    sym("uy"),
                                    sym("i64"),
                                    [sym("select"), [sym("<"), sym("y"), 0n], [sym("-"), 0n, sym("y")], sym("y")]
                                  ],
                                  [sym("lo"), sym("i64"), [sym("*"), sym("ux"), sym("uy")]],
                                  [sym("hi"), sym("i64"), [sym("umulh"), sym("ux"), sym("uy")]]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("hi"), 0n],
                                  [sym("tailcall"), "rt_w1n_signed_u64", sym("lo"), sym("sign")]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [sym("nl"), sym("i64"), [sym("select"), [sym("u<"), sym("hi"), 4294967296n], 3n, 4n]],
                                    [sym("out"), sym("val"), [sym("call"), "rt_alloc_big", sym("nl"), sym("sign")]],
                                    [sym("po"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("out")], 6n]]]
                                  ],
                                  [sym("store"), sym("i64"), sym("po"), 24n, sym("lo")],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("nl"), 3n],
                                    [sym("store"), sym("i32"), sym("po"), 32n, [sym("trunc"), sym("i32"), sym("hi")]],
                                    [sym("store"), sym("i64"), sym("po"), 32n, sym("hi")]
                                  ],
                                  [sym("ret"), sym("out")]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_mul_big_fix",
                              [[sym("a"), sym("val")], [sym("y"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [sym("if"), [sym("=="), sym("y"), 0n], [sym("ret"), [sym("i64->val"), 0n]]],
                              [
                                sym("let*"),
                                [
                                  [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6n]]],
                                  [sym("na"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 16n]],
                                  [sym("sa"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8n]],
                                  [
                                    sym("u"),
                                    sym("i64"),
                                    [sym("select"), [sym("<"), sym("y"), 0n], [sym("-"), 0n, sym("y")], sym("y")]
                                  ],
                                  [sym("np"), sym("i64"), [sym("shr"), sym("na"), 1n]],
                                  [
                                    sym("out"),
                                    sym("val"),
                                    [
                                      sym("call"),
                                      "rt_w1n_alloc_big_raw",
                                      [sym("+"), sym("na"), 3n],
                                      [sym("select"), [sym("<"), sym("y"), 0n], [sym("-"), 0n, sym("sa")], sym("sa")]
                                    ]
                                  ],
                                  [sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 18n]]],
                                  [sym("lo"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18n]]],
                                  [sym("j"), sym("i64"), 0n],
                                  [sym("carry"), sym("i64"), 0n]
                                ],
                                [
                                  sym("while"),
                                  [sym("u<"), sym("j"), sym("np")],
                                  [
                                    sym("let*"),
                                    [
                                      [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("la"), sym("j"), 8n, 0n]],
                                      [sym("pl"), sym("i64"), [sym("*"), sym("x"), sym("u")]],
                                      [sym("ph"), sym("i64"), [sym("umulh"), sym("x"), sym("u")]],
                                      [true, sym("i64"), [sym("+"), sym("pl"), sym("carry")]]
                                    ],
                                    [sym("storex"), sym("i64"), sym("lo"), sym("j"), 8n, 0n, true],
                                    [
                                      sym("set!"),
                                      sym("carry"),
                                      [sym("+"), sym("ph"), [sym("select"), [sym("u<"), true, sym("pl")], 1n, 0n]]
                                    ],
                                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), [sym("and"), sym("na"), 1n], 0n],
                                  [
                                    sym("progn"),
                                    [sym("storex"), sym("i64"), sym("lo"), sym("np"), 8n, 0n, sym("carry")],
                                    [
                                      sym("storex"),
                                      sym("i32"),
                                      sym("lo"),
                                      [sym("+"), sym("na"), 2n],
                                      4n,
                                      0n,
                                      [sym("trunc"), sym("i32"), 0n]
                                    ]
                                  ],
                                  [
                                    sym("let*"),
                                    [
                                      [
                                        sym("x"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("la"), [sym("-"), sym("na"), 1n], 4n, 0n]]
                                      ],
                                      [sym("pl"), sym("i64"), [sym("*"), sym("x"), sym("u")]],
                                      [sym("ph"), sym("i64"), [sym("umulh"), sym("x"), sym("u")]],
                                      [true, sym("i64"), [sym("+"), sym("pl"), sym("carry")]]
                                    ],
                                    [sym("storex"), sym("i64"), sym("lo"), sym("np"), 8n, 0n, true],
                                    [
                                      sym("storex"),
                                      sym("i64"),
                                      sym("lo"),
                                      [sym("+"), sym("na"), 1n],
                                      4n,
                                      0n,
                                      [sym("+"), sym("ph"), [sym("select"), [sym("u<"), true, sym("pl")], 1n, 0n]]
                                    ]
                                  ]
                                ],
                                [sym("tailcall"), "rt_big_norm", sym("out")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_mul_big_small",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("na"), sym("i64")], [sym("nb"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("let*"),
                                [
                                  [sym("nw"), sym("i64"), [sym("shr"), [sym("+"), [sym("+"), sym("na"), sym("nb")], 1n], 1n]],
                                  [
                                    sym("out"),
                                    sym("val"),
                                    [
                                      sym("call"),
                                      "rt_w1n_alloc_big_raw",
                                      [sym("shl"), sym("nw"), 1n],
                                      [
                                        sym("*"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6n]], 8n],
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 6n]], 8n]
                                      ]
                                    ]
                                  ],
                                  [sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 18n]]],
                                  [sym("lb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], 18n]]],
                                  [sym("lo"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18n]]],
                                  [sym("x0"), sym("i64"), 0n],
                                  [sym("x1"), sym("i64"), 0n],
                                  [sym("y0"), sym("i64"), 0n],
                                  [sym("y1"), sym("i64"), 0n]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("na"), 1n],
                                  [sym("set!"), sym("x0"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("la"), 0n]]],
                                  [sym("set!"), sym("x0"), [sym("load"), sym("i64"), sym("la"), 0n]]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("na"), 3n],
                                  [sym("set!"), sym("x1"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("la"), 8n]]]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("na"), 4n],
                                  [sym("set!"), sym("x1"), [sym("load"), sym("i64"), sym("la"), 8n]]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("nb"), 1n],
                                  [sym("set!"), sym("y0"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lb"), 0n]]],
                                  [sym("set!"), sym("y0"), [sym("load"), sym("i64"), sym("lb"), 0n]]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("nb"), 3n],
                                  [sym("set!"), sym("y1"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lb"), 8n]]]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("nb"), 4n],
                                  [sym("set!"), sym("y1"), [sym("load"), sym("i64"), sym("lb"), 8n]]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [sym("p00l"), sym("i64"), [sym("*"), sym("x0"), sym("y0")]],
                                    [sym("p00h"), sym("i64"), [sym("umulh"), sym("x0"), sym("y0")]],
                                    [sym("p01l"), sym("i64"), [sym("*"), sym("x0"), sym("y1")]],
                                    [sym("p01h"), sym("i64"), [sym("umulh"), sym("x0"), sym("y1")]],
                                    [sym("p10l"), sym("i64"), [sym("*"), sym("x1"), sym("y0")]],
                                    [sym("p10h"), sym("i64"), [sym("umulh"), sym("x1"), sym("y0")]],
                                    [sym("p11l"), sym("i64"), [sym("*"), sym("x1"), sym("y1")]],
                                    [sym("p11h"), sym("i64"), [sym("umulh"), sym("x1"), sym("y1")]],
                                    [sym("t1"), sym("i64"), [sym("+"), sym("p00h"), sym("p01l")]],
                                    [sym("r1"), sym("i64"), [sym("+"), sym("t1"), sym("p10l")]],
                                    [
                                      sym("c1"),
                                      sym("i64"),
                                      [
                                        sym("+"),
                                        [sym("select"), [sym("u<"), sym("t1"), sym("p00h")], 1n, 0n],
                                        [sym("select"), [sym("u<"), sym("r1"), sym("t1")], 1n, 0n]
                                      ]
                                    ],
                                    [sym("t2"), sym("i64"), [sym("+"), sym("p01h"), sym("p10h")]],
                                    [sym("t3"), sym("i64"), [sym("+"), sym("t2"), sym("c1")]],
                                    [sym("r2"), sym("i64"), [sym("+"), sym("t3"), sym("p11l")]],
                                    [
                                      sym("r3"),
                                      sym("i64"),
                                      [
                                        sym("+"),
                                        sym("p11h"),
                                        [
                                          sym("+"),
                                          [sym("select"), [sym("u<"), sym("t2"), sym("p01h")], 1n, 0n],
                                          [
                                            sym("+"),
                                            [sym("select"), [sym("u<"), sym("t3"), sym("t2")], 1n, 0n],
                                            [sym("select"), [sym("u<"), sym("r2"), sym("t3")], 1n, 0n]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [sym("store"), sym("i64"), sym("lo"), 0n, sym("p00l")],
                                  [sym("store"), sym("i64"), sym("lo"), 8n, sym("r1")],
                                  [sym("if"), [sym("u>"), sym("nw"), 2n], [sym("store"), sym("i64"), sym("lo"), 16n, sym("r2")]],
                                  [sym("if"), [sym("u>"), sym("nw"), 3n], [sym("store"), sym("i64"), sym("lo"), 24n, sym("r3")]],
                                  [sym("tailcall"), "rt_big_norm", sym("out")]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_mul_big64",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("let*"),
                                [
                                  [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6n]]],
                                  [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 6n]]],
                                  [sym("na"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 16n]],
                                  [sym("nb"), sym("i64"), [sym("load"), sym("i64"), sym("ob"), 16n]],
                                  [sym("pa_n"), sym("i64"), [sym("shr"), [sym("+"), sym("na"), 1n], 1n]],
                                  [sym("pb_n"), sym("i64"), [sym("shr"), [sym("+"), sym("nb"), 1n], 1n]],
                                  [sym("bf"), sym("i64"), [sym("shr"), sym("nb"), 1n]],
                                  [
                                    sym("out"),
                                    sym("val"),
                                    [
                                      sym("call"),
                                      "rt_alloc_big",
                                      [sym("shl"), [sym("+"), sym("pa_n"), sym("pb_n")], 1n],
                                      [sym("*"), [sym("load"), sym("i64"), sym("oa"), 8n], [sym("load"), sym("i64"), sym("ob"), 8n]]
                                    ]
                                  ],
                                  [sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 18n]]],
                                  [sym("lb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], 18n]]],
                                  [sym("lo"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18n]]],
                                  [sym("i"), sym("i64"), 0n]
                                ],
                                [
                                  sym("while"),
                                  [sym("u<"), sym("i"), sym("pa_n")],
                                  [
                                    sym("let*"),
                                    [
                                      [
                                        sym("x"),
                                        sym("i64"),
                                        [
                                          sym("select"),
                                          [
                                            sym("and"),
                                            [sym("=="), [sym("+"), sym("i"), 1n], sym("pa_n")],
                                            [sym("!="), [sym("and"), sym("na"), 1n], 0n]
                                          ],
                                          [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("la"), [sym("-"), sym("na"), 1n], 4n, 0n]],
                                          [sym("loadx"), sym("i64"), sym("la"), sym("i"), 8n, 0n]
                                        ]
                                      ],
                                      [sym("row"), sym("ptr"), [sym("ptr+"), sym("lo"), [sym("shl"), sym("i"), 3n]]],
                                      [sym("j"), sym("i64"), 0n],
                                      [sym("carry"), sym("i64"), 0n]
                                    ],
                                    [
                                      sym("while"),
                                      [sym("u<"), sym("j"), sym("bf")],
                                      [
                                        sym("let*"),
                                        [
                                          [sym("y"), sym("i64"), [sym("loadx"), sym("i64"), sym("lb"), sym("j"), 8n, 0n]],
                                          [sym("pl"), sym("i64"), [sym("*"), sym("x"), sym("y")]],
                                          [sym("ph"), sym("i64"), [sym("umulh"), sym("x"), sym("y")]],
                                          [
                                            sym("s1"),
                                            sym("i64"),
                                            [sym("+"), sym("pl"), [sym("loadx"), sym("i64"), sym("row"), sym("j"), 8n, 0n]]
                                          ],
                                          [sym("s2"), sym("i64"), [sym("+"), sym("s1"), sym("carry")]]
                                        ],
                                        [sym("storex"), sym("i64"), sym("row"), sym("j"), 8n, 0n, sym("s2")],
                                        [
                                          sym("set!"),
                                          sym("carry"),
                                          [
                                            sym("+"),
                                            sym("ph"),
                                            [
                                              sym("+"),
                                              [sym("select"), [sym("u<"), sym("s1"), sym("pl")], 1n, 0n],
                                              [sym("select"), [sym("u<"), sym("s2"), sym("s1")], 1n, 0n]
                                            ]
                                          ]
                                        ],
                                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("!="), [sym("and"), sym("nb"), 1n], 0n],
                                      [
                                        sym("let*"),
                                        [
                                          [
                                            sym("y"),
                                            sym("i64"),
                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("lb"), [sym("-"), sym("nb"), 1n], 4n, 0n]]
                                          ],
                                          [sym("pl"), sym("i64"), [sym("*"), sym("x"), sym("y")]],
                                          [sym("ph"), sym("i64"), [sym("umulh"), sym("x"), sym("y")]],
                                          [
                                            sym("s1"),
                                            sym("i64"),
                                            [sym("+"), sym("pl"), [sym("loadx"), sym("i64"), sym("row"), sym("j"), 8n, 0n]]
                                          ],
                                          [sym("s2"), sym("i64"), [sym("+"), sym("s1"), sym("carry")]]
                                        ],
                                        [sym("storex"), sym("i64"), sym("row"), sym("j"), 8n, 0n, sym("s2")],
                                        [
                                          sym("set!"),
                                          sym("carry"),
                                          [
                                            sym("+"),
                                            sym("ph"),
                                            [
                                              sym("+"),
                                              [sym("select"), [sym("u<"), sym("s1"), sym("pl")], 1n, 0n],
                                              [sym("select"), [sym("u<"), sym("s2"), sym("s1")], 1n, 0n]
                                            ]
                                          ]
                                        ],
                                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                                      ]
                                    ],
                                    [sym("storex"), sym("i64"), sym("row"), sym("j"), 8n, 0n, sym("carry")],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                  ]
                                ],
                                [sym("tailcall"), "rt_big_norm", sym("out")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_big_u64",
                              [[sym("p"), sym("ptr")], [sym("n"), sym("i64")]],
                              sym("->"),
                              [sym("i64")],
                              [sym("attrs"), sym("noguard")],
                              [sym("if"), [sym("=="), sym("n"), 2n], [sym("ret"), [sym("load"), sym("i64"), sym("p"), 24n]]],
                              [
                                sym("if"),
                                [sym("=="), sym("n"), 1n],
                                [sym("ret"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 24n]]]
                              ],
                              [sym("ret"), 0n]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_signed_u64",
                              [[sym("u"), sym("i64")], [sym("sign"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [sym("if"), [sym(">="), sym("sign"), 0n], [sym("tailcall"), "rt_u64_to_val", sym("u")]],
                              [
                                sym("if"),
                                [sym("u<="), sym("u"), 1152921504606846976n],
                                [sym("ret"), [sym("i64->val"), [sym("shl"), [sym("-"), 0n, sym("u")], 3n]]]
                              ],
                              [
                                sym("let"),
                                [[sym("out"), sym("val"), [sym("call"), "rt_alloc_big", 2n, -1n]]],
                                [
                                  sym("store"),
                                  sym("i64"),
                                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("out")], 6n]],
                                  24n,
                                  sym("u")
                                ],
                                [sym("ret"), sym("out")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_divmod_big",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("is_mod"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("if"),
                                [
                                  sym("and"),
                                  [sym("=="), sym("is_mod"), 0n],
                                  [sym("=="), [sym("call"), "rt_f64_both", sym("a"), sym("b")], 1n]
                                ],
                                [sym("tailcall"), "rt_b_f64_div", sym("a"), sym("b")]
                              ],
                              [
                                sym("if"),
                                [sym("=="), [sym("val->i64"), sym("b")], 0n],
                                [
                                  sym("let"),
                                  [[sym("ta"), sym("i64"), [sym("and"), [sym("val->i64"), sym("a")], 7n]]],
                                  [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("ta"), 0n], [sym("!="), sym("ta"), 6n]],
                                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
                                  ],
                                  [sym("call-void"), "rt_div_zero"],
                                  [sym("ret"), [null]]
                                ]
                              ],
                              [
                                sym("let*"),
                                [
                                  [sym("ba"), sym("val"), [sym("call"), "rt_to_big", sym("a")]],
                                  [sym("bb"), sym("val"), [sym("call"), "rt_to_big", sym("b")]],
                                  [sym("oa0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("ba")], 6n]],
                                  [sym("ob0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bb")], 6n]],
                                  [sym("sa"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa0")], 8n]],
                                  [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 8n]],
                                  [sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa0")], 16n]],
                                  [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 16n]]
                                ],
                                [
                                  sym("while"),
                                  [
                                    sym("and"),
                                    [sym(">"), sym("na"), 1n],
                                    [
                                      sym("=="),
                                      [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                          sym("load"),
                                          sym("i32"),
                                          [sym("i64->ptr"), [sym("+"), sym("oa0"), 24n]],
                                          [sym("*"), [sym("-"), sym("na"), 1n], 4n]
                                        ]
                                      ],
                                      0n
                                    ]
                                  ],
                                  [sym("set!"), sym("na"), [sym("-"), sym("na"), 1n]]
                                ],
                                [
                                  sym("while"),
                                  [
                                    sym("and"),
                                    [sym(">"), sym("nb"), 1n],
                                    [
                                      sym("=="),
                                      [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                          sym("load"),
                                          sym("i32"),
                                          [sym("i64->ptr"), [sym("+"), sym("ob0"), 24n]],
                                          [sym("*"), [sym("-"), sym("nb"), 1n], 4n]
                                        ]
                                      ],
                                      0n
                                    ]
                                  ],
                                  [sym("set!"), sym("nb"), [sym("-"), sym("nb"), 1n]]
                                ],
                                [
                                  sym("if"),
                                  [
                                    sym("or"),
                                    [sym("<="), sym("nb"), 0n],
                                    [
                                      sym("and"),
                                      [sym("=="), sym("nb"), 1n],
                                      [
                                        sym("=="),
                                        [
                                          sym("zext"),
                                          sym("i64"),
                                          [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ob0"), 24n]], 0n]
                                        ],
                                        0n
                                      ]
                                    ]
                                  ],
                                  [sym("progn"), [sym("call-void"), "rt_div_zero"], [sym("ret"), [null]]]
                                ],
                                [
                                  sym("if"),
                                  [
                                    sym("and"),
                                    [sym("<="), sym("na"), 2n],
                                    [sym("<="), sym("nb"), 2n],
                                    [sym("!="), [sym("tc-load"), sym("sandbox")], 2n]
                                  ],
                                  [
                                    sym("let*"),
                                    [
                                      [sym("ua"), sym("i64"), [sym("call"), "rt_w1n_big_u64", [sym("i64->ptr"), sym("oa0")], sym("na")]],
                                      [sym("ub"), sym("i64"), [sym("call"), "rt_w1n_big_u64", [sym("i64->ptr"), sym("ob0")], sym("nb")]],
                                      [sym("q"), sym("i64"), [sym("udiv"), sym("ua"), sym("ub")]],
                                      [sym("r"), sym("i64"), [sym("-"), sym("ua"), [sym("*"), sym("q"), sym("ub")]]]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("=="), sym("is_mod"), 0n],
                                      [
                                        sym("if"),
                                        [sym("=="), sym("sa"), sym("sb")],
                                        [sym("tailcall"), "rt_u64_to_val", sym("q")],
                                        [
                                          sym("tailcall"),
                                          "rt_w1n_signed_u64",
                                          [sym("+"), sym("q"), [sym("select"), [sym("!="), sym("r"), 0n], 1n, 0n]],
                                          -1n
                                        ]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("and"), [sym("!="), sym("r"), 0n], [sym("!="), sym("sa"), sym("sb")]],
                                      [sym("set!"), sym("r"), [sym("-"), sym("ub"), sym("r")]]
                                    ],
                                    [sym("tailcall"), "rt_w1n_signed_u64", sym("r"), sym("sb")]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                                  [
                                    sym("call-void"),
                                    "rt_w1n_sb_charge",
                                    [
                                      sym("if"),
                                      [sym("or"), [sym("=="), sym("nb"), 1n], [sym("u<"), sym("na"), sym("nb")]],
                                      [sym("+"), sym("na"), 1n],
                                      [
                                        sym("+"),
                                        [sym("*"), [sym("-"), [sym("+"), sym("na"), 1n], sym("nb")], sym("nb")],
                                        [sym("+"), sym("na"), 1n]
                                      ]
                                    ]
                                  ]
                                ],
                                [
                                  sym("let"),
                                  [
                                    [
                                      sym("q_big"),
                                      sym("val"),
                                      [
                                        sym("if"),
                                        [sym("=="), sym("is_mod"), 0n],
                                        [sym("call"), "rt_alloc_big", sym("na"), 1n],
                                        [sym("i64->val"), 0n]
                                      ]
                                    ],
                                    [
                                      sym("r_big"),
                                      sym("val"),
                                      [
                                        sym("if"),
                                        [sym("!="), sym("is_mod"), 0n],
                                        [sym("call"), "rt_alloc_big", [sym("+"), sym("nb"), 1n], 1n],
                                        [sym("i64->val"), 0n]
                                      ]
                                    ],
                                    [sym("rem_nz"), sym("i64"), 0n]
                                  ],
                                  [
                                    sym("let*"),
                                    [
                                      [
                                        sym("la"),
                                        sym("ptr"),
                                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("ba")], 6n], 24n]]
                                      ],
                                      [
                                        sym("lb"),
                                        sym("ptr"),
                                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bb")], 6n], 24n]]
                                      ],
                                      [
                                        sym("lq"),
                                        sym("ptr"),
                                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("q_big")], 6n], 24n]]
                                      ],
                                      [
                                        sym("lr"),
                                        sym("ptr"),
                                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("r_big")], 6n], 24n]]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("=="), sym("nb"), 1n],
                                      [
                                        sym("let"),
                                        [
                                          [sym("d0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lb"), 0n]]],
                                          [sym("rem"), sym("i64"), 0n],
                                          [sym("k"), sym("i64"), sym("na")]
                                        ],
                                        [
                                          sym("while"),
                                          [sym(">"), sym("k"), 0n],
                                          [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]],
                                          [
                                            sym("let*"),
                                            [
                                              [
                                                sym("cur"),
                                                sym("i64"),
                                                [
                                                  sym("or"),
                                                  [sym("shl"), sym("rem"), 32n],
                                                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("la"), [sym("*"), sym("k"), 4n]]]
                                                ]
                                              ],
                                              [sym("qdigit"), sym("i64"), [sym("udiv"), sym("cur"), sym("d0")]]
                                            ],
                                            [sym("set!"), sym("rem"), [sym("-"), sym("cur"), [sym("*"), sym("qdigit"), sym("d0")]]],
                                            [
                                              sym("if"),
                                              [sym("=="), sym("is_mod"), 0n],
                                              [
                                                sym("store"),
                                                sym("i32"),
                                                sym("lq"),
                                                [sym("*"), sym("k"), 4n],
                                                [sym("trunc"), sym("i32"), sym("qdigit")]
                                              ]
                                            ]
                                          ]
                                        ],
                                        [sym("if"), [sym("!="), sym("rem"), 0n], [sym("set!"), sym("rem_nz"), 1n]],
                                        [
                                          sym("if"),
                                          [sym("!="), sym("is_mod"), 0n],
                                          [sym("store"), sym("i32"), sym("lr"), 0n, [sym("trunc"), sym("i32"), sym("rem")]]
                                        ]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("u<"), sym("na"), sym("nb")],
                                        [
                                          sym("let"),
                                          [[sym("ci"), sym("i64"), 0n]],
                                          [
                                            sym("while"),
                                            [sym("u<"), sym("ci"), sym("na")],
                                            [
                                              sym("let"),
                                              [[sym("w"), sym("i32"), [sym("load"), sym("i32"), sym("la"), [sym("*"), sym("ci"), 4n]]]],
                                              [sym("if"), [sym("!="), [sym("zext"), sym("i64"), sym("w")], 0n], [sym("set!"), sym("rem_nz"), 1n]],
                                              [
                                                sym("if"),
                                                [sym("!="), sym("is_mod"), 0n],
                                                [sym("store"), sym("i32"), sym("lr"), [sym("*"), sym("ci"), 4n], sym("w")]
                                              ]
                                            ],
                                            [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1n]]
                                          ]
                                        ],
                                        [
                                          sym("let"),
                                          [
                                            [sym("u_buf"), sym("val"), [null]],
                                            [sym("v_buf"), sym("val"), [null]],
                                            [sym("lu_i"), sym("i64"), 0n],
                                            [sym("lv_i"), sym("i64"), 0n]
                                          ],
                                          [
                                            sym("if"),
                                            [sym("<="), sym("na"), 31n],
                                            [
                                              sym("progn"),
                                              [sym("set!"), sym("lu_i"), [sym("ptr->i64"), [sym("alloca"), 128n]]],
                                              [sym("set!"), sym("lv_i"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
                                            ],
                                            [
                                              sym("progn"),
                                              [
                                                sym("set!"),
                                                sym("u_buf"),
                                                [sym("call"), "rt_str_alloc", [sym("shl"), [sym("+"), sym("na"), 1n], 2n]]
                                              ],
                                              [sym("set!"), sym("v_buf"), [sym("call"), "rt_str_alloc", [sym("shl"), sym("nb"), 2n]]],
                                              [sym("set!"), sym("lu_i"), [sym("+"), [sym("-"), [sym("val->i64"), sym("u_buf")], 2n], 16n]],
                                              [sym("set!"), sym("lv_i"), [sym("+"), [sym("-"), [sym("val->i64"), sym("v_buf")], 2n], 16n]]
                                            ]
                                          ],
                                          [
                                            sym("let*"),
                                            [
                                              [
                                                sym("la2"),
                                                sym("ptr"),
                                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("ba")], 6n], 24n]]
                                              ],
                                              [
                                                sym("lb2"),
                                                sym("ptr"),
                                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bb")], 6n], 24n]]
                                              ],
                                              [
                                                sym("lq2"),
                                                sym("ptr"),
                                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("q_big")], 6n], 24n]]
                                              ],
                                              [
                                                sym("lr2"),
                                                sym("ptr"),
                                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("r_big")], 6n], 24n]]
                                              ],
                                              [sym("lu"), sym("ptr"), [sym("i64->ptr"), sym("lu_i")]],
                                              [sym("lv"), sym("ptr"), [sym("i64->ptr"), sym("lv_i")]],
                                              [
                                                sym("top_b"),
                                                sym("i64"),
                                                [
                                                  sym("zext"),
                                                  sym("i64"),
                                                  [sym("load"), sym("i32"), sym("lb2"), [sym("*"), [sym("-"), sym("nb"), 1n], 4n]]
                                                ]
                                              ],
                                              [sym("s"), sym("i64"), [sym("-"), [sym("clz"), sym("top_b")], 32n]]
                                            ],
                                            [
                                              sym("if"),
                                              [sym("=="), sym("s"), 0n],
                                              [
                                                sym("let"),
                                                [[sym("ki"), sym("i64"), 0n]],
                                                [
                                                  sym("while"),
                                                  [sym("u<"), sym("ki"), sym("nb")],
                                                  [
                                                    sym("store"),
                                                    sym("i32"),
                                                    sym("lv"),
                                                    [sym("*"), sym("ki"), 4n],
                                                    [sym("load"), sym("i32"), sym("lb2"), [sym("*"), sym("ki"), 4n]]
                                                  ],
                                                  [sym("set!"), sym("ki"), [sym("+"), sym("ki"), 1n]]
                                                ],
                                                [sym("set!"), sym("ki"), 0n],
                                                [
                                                  sym("while"),
                                                  [sym("u<"), sym("ki"), sym("na")],
                                                  [
                                                    sym("store"),
                                                    sym("i32"),
                                                    sym("lu"),
                                                    [sym("*"), sym("ki"), 4n],
                                                    [sym("load"), sym("i32"), sym("la2"), [sym("*"), sym("ki"), 4n]]
                                                  ],
                                                  [sym("set!"), sym("ki"), [sym("+"), sym("ki"), 1n]]
                                                ],
                                                [sym("store"), sym("i32"), sym("lu"), [sym("*"), sym("na"), 4n], [sym("trunc"), sym("i32"), 0n]]
                                              ],
                                              [
                                                sym("let"),
                                                [
                                                  [sym("rs"), sym("i64"), [sym("-"), 32n, sym("s")]],
                                                  [sym("carry"), sym("i64"), 0n],
                                                  [sym("ki"), sym("i64"), 0n]
                                                ],
                                                [
                                                  sym("while"),
                                                  [sym("u<"), sym("ki"), sym("nb")],
                                                  [
                                                    sym("let"),
                                                    [
                                                      [
                                                        sym("w"),
                                                        sym("i64"),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lb2"), [sym("*"), sym("ki"), 4n]]]
                                                      ]
                                                    ],
                                                    [
                                                      sym("store"),
                                                      sym("i32"),
                                                      sym("lv"),
                                                      [sym("*"), sym("ki"), 4n],
                                                      [sym("trunc"), sym("i32"), [sym("or"), [sym("shl"), sym("w"), sym("s")], sym("carry")]]
                                                    ],
                                                    [sym("set!"), sym("carry"), [sym("shr"), sym("w"), sym("rs")]],
                                                    [sym("set!"), sym("ki"), [sym("+"), sym("ki"), 1n]]
                                                  ]
                                                ],
                                                [sym("set!"), sym("carry"), 0n],
                                                [sym("set!"), sym("ki"), 0n],
                                                [
                                                  sym("while"),
                                                  [sym("u<"), sym("ki"), sym("na")],
                                                  [
                                                    sym("let"),
                                                    [
                                                      [
                                                        sym("w"),
                                                        sym("i64"),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("la2"), [sym("*"), sym("ki"), 4n]]]
                                                      ]
                                                    ],
                                                    [
                                                      sym("store"),
                                                      sym("i32"),
                                                      sym("lu"),
                                                      [sym("*"), sym("ki"), 4n],
                                                      [sym("trunc"), sym("i32"), [sym("or"), [sym("shl"), sym("w"), sym("s")], sym("carry")]]
                                                    ],
                                                    [sym("set!"), sym("carry"), [sym("shr"), sym("w"), sym("rs")]],
                                                    [sym("set!"), sym("ki"), [sym("+"), sym("ki"), 1n]]
                                                  ]
                                                ],
                                                [
                                                  sym("store"),
                                                  sym("i32"),
                                                  sym("lu"),
                                                  [sym("*"), sym("na"), 4n],
                                                  [sym("trunc"), sym("i32"), sym("carry")]
                                                ]
                                              ]
                                            ],
                                            [
                                              sym("let"),
                                              [
                                                [
                                                  sym("vn1"),
                                                  sym("i64"),
                                                  [
                                                    sym("zext"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i32"), sym("lv"), [sym("*"), [sym("-"), sym("nb"), 1n], 4n]]
                                                  ]
                                                ],
                                                [
                                                  sym("vn2"),
                                                  sym("i64"),
                                                  [
                                                    sym("zext"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i32"), sym("lv"), [sym("*"), [sym("-"), sym("nb"), 2n], 4n]]
                                                  ]
                                                ],
                                                [sym("j"), sym("i64"), [sym("-"), sym("na"), sym("nb")]]
                                              ],
                                              [
                                                sym("while"),
                                                [sym(">="), sym("j"), 0n],
                                                [
                                                  sym("let*"),
                                                  [
                                                    [sym("luj"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("lu_i"), [sym("shl"), sym("j"), 2n]]]],
                                                    [
                                                      sym("u2"),
                                                      sym("i64"),
                                                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("luj"), [sym("*"), sym("nb"), 4n]]]
                                                    ],
                                                    [
                                                      sym("u1"),
                                                      sym("i64"),
                                                      [
                                                        sym("zext"),
                                                        sym("i64"),
                                                        [sym("load"), sym("i32"), sym("luj"), [sym("*"), [sym("-"), sym("nb"), 1n], 4n]]
                                                      ]
                                                    ],
                                                    [
                                                      sym("u0"),
                                                      sym("i64"),
                                                      [
                                                        sym("zext"),
                                                        sym("i64"),
                                                        [sym("load"), sym("i32"), sym("luj"), [sym("*"), [sym("-"), sym("nb"), 2n], 4n]]
                                                      ]
                                                    ],
                                                    [sym("num"), sym("i64"), [sym("or"), [sym("shl"), sym("u2"), 32n], sym("u1")]],
                                                    [sym("qhat"), sym("i64"), [sym("udiv"), sym("num"), sym("vn1")]],
                                                    [sym("rhat"), sym("i64"), [sym("-"), sym("num"), [sym("*"), sym("qhat"), sym("vn1")]]]
                                                  ],
                                                  [
                                                    sym("if"),
                                                    [sym("u>="), sym("qhat"), 4294967296n],
                                                    [
                                                      sym("progn"),
                                                      [sym("set!"), sym("qhat"), 4294967295n],
                                                      [sym("set!"), sym("rhat"), [sym("-"), sym("num"), [sym("*"), sym("qhat"), sym("vn1")]]]
                                                    ]
                                                  ],
                                                  [
                                                    sym("while"),
                                                    [
                                                      sym("and"),
                                                      [sym("u<"), sym("rhat"), 4294967296n],
                                                      [
                                                        sym("u>"),
                                                        [sym("*"), sym("qhat"), sym("vn2")],
                                                        [sym("or"), [sym("shl"), sym("rhat"), 32n], sym("u0")]
                                                      ]
                                                    ],
                                                    [sym("set!"), sym("qhat"), [sym("-"), sym("qhat"), 1n]],
                                                    [sym("set!"), sym("rhat"), [sym("+"), sym("rhat"), sym("vn1")]]
                                                  ],
                                                  [
                                                    sym("let"),
                                                    [[sym("mcarry"), sym("i64"), 0n], [sym("sborrow"), sym("i64"), 0n], [sym("mi"), sym("i64"), 0n]],
                                                    [
                                                      sym("let"),
                                                      [[sym("pn"), sym("i64"), [sym("shr"), sym("nb"), 1n]], [sym("pj"), sym("i64"), 0n]],
                                                      [
                                                        sym("while"),
                                                        [sym("u<"), sym("pj"), sym("pn")],
                                                        [
                                                          sym("let*"),
                                                          [
                                                            [sym("vw"), sym("i64"), [sym("loadx"), sym("i64"), sym("lv"), sym("pj"), 8n, 0n]],
                                                            [sym("pl"), sym("i64"), [sym("*"), sym("qhat"), sym("vw")]],
                                                            [sym("ph"), sym("i64"), [sym("umulh"), sym("qhat"), sym("vw")]],
                                                            [sym("plo"), sym("i64"), [sym("+"), sym("pl"), sym("mcarry")]],
                                                            [sym("uw"), sym("i64"), [sym("loadx"), sym("i64"), sym("luj"), sym("pj"), 8n, 0n]],
                                                            [sym("dw"), sym("i64"), [sym("-"), [sym("-"), sym("uw"), sym("plo")], sym("sborrow")]]
                                                          ],
                                                          [
                                                            sym("set!"),
                                                            sym("mcarry"),
                                                            [sym("+"), sym("ph"), [sym("select"), [sym("u<"), sym("plo"), sym("pl")], 1n, 0n]]
                                                          ],
                                                          [
                                                            sym("set!"),
                                                            sym("sborrow"),
                                                            [
                                                              sym("shr"),
                                                              [
                                                                sym("or"),
                                                                [sym("and"), [sym("xor"), sym("uw"), -1n], sym("plo")],
                                                                [sym("and"), [sym("xor"), [sym("xor"), sym("uw"), sym("plo")], -1n], sym("dw")]
                                                              ],
                                                              63n
                                                            ]
                                                          ],
                                                          [sym("storex"), sym("i64"), sym("luj"), sym("pj"), 8n, 0n, sym("dw")],
                                                          [sym("set!"), sym("pj"), [sym("+"), sym("pj"), 1n]]
                                                        ]
                                                      ],
                                                      [sym("set!"), sym("mi"), [sym("shl"), sym("pn"), 1n]]
                                                    ],
                                                    [
                                                      sym("while"),
                                                      [sym("u<"), sym("mi"), sym("nb")],
                                                      [
                                                        sym("let*"),
                                                        [
                                                          [
                                                            sym("vi"),
                                                            sym("i64"),
                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lv"), [sym("*"), sym("mi"), 4n]]]
                                                          ],
                                                          [sym("p"), sym("i64"), [sym("+"), [sym("*"), sym("qhat"), sym("vi")], sym("mcarry")]],
                                                          [sym("plo"), sym("i64"), [sym("and"), sym("p"), 4294967295n]],
                                                          [
                                                            sym("uji"),
                                                            sym("i64"),
                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("luj"), [sym("*"), sym("mi"), 4n]]]
                                                          ],
                                                          [sym("sub"), sym("i64"), [sym("-"), [sym("-"), sym("uji"), sym("plo")], sym("sborrow")]]
                                                        ],
                                                        [sym("set!"), sym("mcarry"), [sym("shr"), sym("p"), 32n]],
                                                        [sym("set!"), sym("sborrow"), [sym("select"), [sym("<"), sym("sub"), 0n], 1n, 0n]],
                                                        [
                                                          sym("store"),
                                                          sym("i32"),
                                                          sym("luj"),
                                                          [sym("*"), sym("mi"), 4n],
                                                          [sym("trunc"), sym("i32"), sym("sub")]
                                                        ],
                                                        [sym("set!"), sym("mi"), [sym("+"), sym("mi"), 1n]]
                                                      ]
                                                    ],
                                                    [
                                                      sym("let"),
                                                      [
                                                        [
                                                          sym("tsub"),
                                                          sym("i64"),
                                                          [
                                                            sym("-"),
                                                            [
                                                              sym("-"),
                                                              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("luj"), [sym("*"), sym("nb"), 4n]]],
                                                              sym("mcarry")
                                                            ],
                                                            sym("sborrow")
                                                          ]
                                                        ]
                                                      ],
                                                      [
                                                        sym("store"),
                                                        sym("i32"),
                                                        sym("luj"),
                                                        [sym("*"), sym("nb"), 4n],
                                                        [sym("trunc"), sym("i32"), sym("tsub")]
                                                      ],
                                                      [
                                                        sym("if"),
                                                        [sym("<"), sym("tsub"), 0n],
                                                        [
                                                          sym("let"),
                                                          [[sym("ac"), sym("i64"), 0n], [sym("ai"), sym("i64"), 0n]],
                                                          [sym("set!"), sym("qhat"), [sym("-"), sym("qhat"), 1n]],
                                                          [
                                                            sym("while"),
                                                            [sym("u<"), sym("ai"), sym("nb")],
                                                            [
                                                              sym("let"),
                                                              [
                                                                [
                                                                  sym("sm"),
                                                                  sym("i64"),
                                                                  [
                                                                    sym("+"),
                                                                    [
                                                                      sym("+"),
                                                                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("luj"), [sym("*"), sym("ai"), 4n]]],
                                                                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lv"), [sym("*"), sym("ai"), 4n]]]
                                                                    ],
                                                                    sym("ac")
                                                                  ]
                                                                ]
                                                              ],
                                                              [
                                                                sym("store"),
                                                                sym("i32"),
                                                                sym("luj"),
                                                                [sym("*"), sym("ai"), 4n],
                                                                [sym("trunc"), sym("i32"), sym("sm")]
                                                              ],
                                                              [sym("set!"), sym("ac"), [sym("shr"), sym("sm"), 32n]],
                                                              [sym("set!"), sym("ai"), [sym("+"), sym("ai"), 1n]]
                                                            ]
                                                          ],
                                                          [
                                                            sym("store"),
                                                            sym("i32"),
                                                            sym("luj"),
                                                            [sym("*"), sym("nb"), 4n],
                                                            [
                                                              sym("trunc"),
                                                              sym("i32"),
                                                              [
                                                                sym("+"),
                                                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("luj"), [sym("*"), sym("nb"), 4n]]],
                                                                sym("ac")
                                                              ]
                                                            ]
                                                          ]
                                                        ]
                                                      ]
                                                    ]
                                                  ],
                                                  [
                                                    sym("if"),
                                                    [sym("=="), sym("is_mod"), 0n],
                                                    [
                                                      sym("store"),
                                                      sym("i32"),
                                                      sym("lq2"),
                                                      [sym("*"), sym("j"), 4n],
                                                      [sym("trunc"), sym("i32"), sym("qhat")]
                                                    ]
                                                  ]
                                                ],
                                                [sym("set!"), sym("j"), [sym("-"), sym("j"), 1n]]
                                              ],
                                              [
                                                sym("if"),
                                                [sym("!="), sym("is_mod"), 0n],
                                                [
                                                  sym("if"),
                                                  [sym("=="), sym("s"), 0n],
                                                  [
                                                    sym("let"),
                                                    [[sym("ri"), sym("i64"), 0n]],
                                                    [
                                                      sym("while"),
                                                      [sym("u<"), sym("ri"), sym("nb")],
                                                      [
                                                        sym("store"),
                                                        sym("i32"),
                                                        sym("lr2"),
                                                        [sym("*"), sym("ri"), 4n],
                                                        [sym("load"), sym("i32"), sym("lu"), [sym("*"), sym("ri"), 4n]]
                                                      ],
                                                      [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1n]]
                                                    ]
                                                  ],
                                                  [
                                                    sym("let"),
                                                    [
                                                      [sym("ls"), sym("i64"), [sym("-"), 32n, sym("s")]],
                                                      [sym("ri"), sym("i64"), 0n],
                                                      [sym("nbm1"), sym("i64"), [sym("-"), sym("nb"), 1n]]
                                                    ],
                                                    [
                                                      sym("while"),
                                                      [sym("u<"), sym("ri"), sym("nbm1")],
                                                      [
                                                        sym("let"),
                                                        [
                                                          [
                                                            sym("w0"),
                                                            sym("i64"),
                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lu"), [sym("*"), sym("ri"), 4n]]]
                                                          ],
                                                          [
                                                            sym("w1"),
                                                            sym("i64"),
                                                            [
                                                              sym("zext"),
                                                              sym("i64"),
                                                              [sym("load"), sym("i32"), sym("lu"), [sym("*"), [sym("+"), sym("ri"), 1n], 4n]]
                                                            ]
                                                          ]
                                                        ],
                                                        [
                                                          sym("store"),
                                                          sym("i32"),
                                                          sym("lr2"),
                                                          [sym("*"), sym("ri"), 4n],
                                                          [
                                                            sym("trunc"),
                                                            sym("i32"),
                                                            [sym("or"), [sym("shr"), sym("w0"), sym("s")], [sym("shl"), sym("w1"), sym("ls")]]
                                                          ]
                                                        ],
                                                        [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1n]]
                                                      ]
                                                    ],
                                                    [
                                                      sym("let"),
                                                      [
                                                        [
                                                          sym("wlast"),
                                                          sym("i64"),
                                                          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lu"), [sym("*"), sym("nbm1"), 4n]]]
                                                        ]
                                                      ],
                                                      [
                                                        sym("store"),
                                                        sym("i32"),
                                                        sym("lr2"),
                                                        [sym("*"), sym("nbm1"), 4n],
                                                        [sym("trunc"), sym("i32"), [sym("shr"), sym("wlast"), sym("s")]]
                                                      ]
                                                    ]
                                                  ]
                                                ],
                                                [
                                                  sym("if"),
                                                  [sym("!="), sym("sa"), sym("sb")],
                                                  [
                                                    sym("let"),
                                                    [[sym("ri"), sym("i64"), 0n]],
                                                    [
                                                      sym("while"),
                                                      [sym("u<"), sym("ri"), sym("nb")],
                                                      [
                                                        sym("if"),
                                                        [
                                                          sym("!="),
                                                          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lu"), [sym("*"), sym("ri"), 4n]]],
                                                          0n
                                                        ],
                                                        [sym("progn"), [sym("set!"), sym("rem_nz"), 1n], [sym("break")]]
                                                      ],
                                                      [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1n]]
                                                    ]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("=="), sym("is_mod"), 0n],
                                      [
                                        sym("let"),
                                        [[sym("qv"), sym("val"), [sym("call"), "rt_big_norm", sym("q_big")]]],
                                        [sym("if"), [sym("=="), sym("sa"), sym("sb")], [sym("ret"), sym("qv")]],
                                        [
                                          sym("if"),
                                          [sym("!="), sym("rem_nz"), 0n],
                                          [sym("set!"), sym("qv"), [sym("call"), "rt_add2", sym("qv"), [sym("i64->val"), 8n]]]
                                        ],
                                        [sym("tailcall"), "rt_neg", sym("qv")]
                                      ],
                                      [
                                        sym("let"),
                                        [[sym("rv"), sym("val"), [sym("call"), "rt_big_norm", sym("r_big")]]],
                                        [sym("if"), [sym("=="), [sym("val->i64"), sym("rv")], 0n], [sym("ret"), [sym("i64->val"), 0n]]],
                                        [
                                          sym("if"),
                                          [sym("=="), sym("sa"), sym("sb")],
                                          [
                                            sym("if"),
                                            [sym(">="), sym("sb"), 0n],
                                            [sym("ret"), sym("rv")],
                                            [sym("tailcall"), "rt_neg", sym("rv")]
                                          ],
                                          [
                                            sym("let"),
                                            [[sym("br"), sym("val"), [sym("call"), "rt_to_big", sym("rv")]]],
                                            [sym("tailcall"), "rt_big_sub_abs", sym("bb"), sym("br"), sym("sb")]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_div2",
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
                                  [
                                    sym("and"),
                                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                    [sym("!="), sym("wb"), 0n]
                                  ],
                                  [
                                    sym("if"),
                                    [
                                      sym("not"),
                                      [sym("and"), [sym("=="), sym("wa"), -9223372036854775808n], [sym("=="), sym("wb"), -8n]]
                                    ],
                                    [
                                      sym("let"),
                                      [[sym("q"), sym("i64"), [sym("sdiv"), sym("wa"), sym("wb")]]],
                                      [
                                        sym("if"),
                                        [
                                          sym("and"),
                                          [sym("<"), [sym("xor"), sym("wa"), sym("wb")], 0n],
                                          [sym("!="), sym("wa"), [sym("*"), sym("q"), sym("wb")]]
                                        ],
                                        [sym("set!"), sym("q"), [sym("-"), sym("q"), 1n]]
                                      ],
                                      [sym("ret"), [sym("i64->val"), [sym("shl"), sym("q"), 3n]]]
                                    ]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [
                                    sym("and"),
                                    [sym("=="), [sym("and"), sym("wa"), 7n], 6n],
                                    [sym("=="), [sym("and"), sym("wb"), 7n], 0n],
                                    [sym("!="), sym("wb"), 0n],
                                    [sym("!="), [sym("tc-load"), sym("sandbox")], 2n]
                                  ],
                                  [sym("tailcall"), "rt_w1n_div_big_fixnum", sym("a"), sym("b")]
                                ]
                              ],
                              [sym("tailcall"), "rt_divmod_big", sym("a"), sym("b"), 0n]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_div_big_fixnum",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("let*"),
                                [
                                  [sym("divisor"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("b")], 3n]],
                                  [
                                    sym("d"),
                                    sym("i64"),
                                    [sym("select"), [sym("<"), sym("divisor"), 0n], [sym("-"), 0n, sym("divisor")], sym("divisor")]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("u>"), sym("d"), 4294967295n],
                                  [sym("tailcall"), "rt_divmod_big", sym("a"), sym("b"), 0n]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [
                                      sym("na"),
                                      sym("i64"),
                                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6n]], 16n]
                                    ],
                                    [
                                      sym("neg"),
                                      sym("i64"),
                                      [
                                        sym("select"),
                                        [
                                          sym("<"),
                                          [
                                            sym("xor"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6n]], 8n],
                                            sym("divisor")
                                          ],
                                          0n
                                        ],
                                        1n,
                                        0n
                                      ]
                                    ],
                                    [
                                      sym("out"),
                                      sym("val"),
                                      [
                                        sym("call"),
                                        "rt_w1n_alloc_big_raw",
                                        sym("na"),
                                        [sym("select"), [sym("!="), sym("neg"), 0n], -1n, 1n]
                                      ]
                                    ],
                                    [sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 18n]]],
                                    [sym("lq"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18n]]],
                                    [sym("rem"), sym("i64"), 0n],
                                    [sym("k"), sym("i64"), sym("na")]
                                  ],
                                  [
                                    sym("while"),
                                    [sym(">"), sym("k"), 0n],
                                    [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]],
                                    [
                                      sym("let*"),
                                      [
                                        [
                                          sym("cur"),
                                          sym("i64"),
                                          [
                                            sym("or"),
                                            [sym("shl"), sym("rem"), 32n],
                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("la"), sym("k"), 4n, 0n]]
                                          ]
                                        ],
                                        [sym("q"), sym("i64"), [sym("udiv"), sym("cur"), sym("d")]]
                                      ],
                                      [sym("set!"), sym("rem"), [sym("-"), sym("cur"), [sym("*"), sym("q"), sym("d")]]],
                                      [sym("storex"), sym("i32"), sym("lq"), sym("k"), 4n, 0n, [sym("trunc"), sym("i32"), sym("q")]]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("neg"), 0n], [sym("!="), sym("rem"), 0n]],
                                    [
                                      sym("let"),
                                      [[sym("i"), sym("i64"), 0n]],
                                      [
                                        sym("while"),
                                        [sym("u<"), sym("i"), sym("na")],
                                        [
                                          sym("let"),
                                          [
                                            [
                                              sym("v"),
                                              sym("i64"),
                                              [sym("+"), [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("lq"), sym("i"), 4n, 0n]], 1n]
                                            ]
                                          ],
                                          [sym("storex"), sym("i32"), sym("lq"), sym("i"), 4n, 0n, [sym("trunc"), sym("i32"), sym("v")]],
                                          [sym("if"), [sym("u<"), sym("v"), 4294967296n], [sym("break")]],
                                          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [sym("tailcall"), "rt_big_norm", sym("out")]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_mod2",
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
                                  [
                                    sym("and"),
                                    [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                    [sym("!="), sym("wb"), 0n]
                                  ],
                                  [
                                    sym("if"),
                                    [
                                      sym("not"),
                                      [sym("and"), [sym("=="), sym("wa"), -9223372036854775808n], [sym("=="), sym("wb"), -8n]]
                                    ],
                                    [
                                      sym("let"),
                                      [[sym("r"), sym("i64"), [sym("srem"), sym("wa"), sym("wb")]]],
                                      [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("r"), 0n], [sym("<"), [sym("xor"), sym("r"), sym("wb")], 0n]],
                                        [sym("set!"), sym("r"), [sym("+"), sym("r"), sym("wb")]]
                                      ],
                                      [sym("ret"), [sym("i64->val"), sym("r")]]
                                    ]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [
                                    sym("and"),
                                    [sym("=="), [sym("and"), sym("wa"), 7n], 6n],
                                    [sym("=="), [sym("and"), sym("wb"), 7n], 0n],
                                    [sym("!="), sym("wb"), 0n],
                                    [sym("!="), [sym("tc-load"), sym("sandbox")], 2n]
                                  ],
                                  [sym("tailcall"), "rt_w1n_mod_big_fixnum", sym("a"), sym("b")]
                                ]
                              ],
                              [sym("tailcall"), "rt_divmod_big", sym("a"), sym("b"), 1n]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_mod_big_fixnum",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let*"),
                                [
                                  [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6n]]],
                                  [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 16n]],
                                  [sym("divisor"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("b")], 3n]],
                                  [
                                    sym("d"),
                                    sym("i64"),
                                    [sym("select"), [sym("<"), sym("divisor"), 0n], [sym("-"), 0n, sym("divisor")], sym("divisor")]
                                  ],
                                  [sym("r"), sym("i64"), 0n]
                                ],
                                [
                                  sym("if"),
                                  [sym("u<="), sym("d"), 4294967295n],
                                  [
                                    sym("let"),
                                    [[sym("k"), sym("i64"), sym("n")]],
                                    [
                                      sym("while"),
                                      [sym(">"), sym("k"), 0n],
                                      [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]],
                                      [
                                        sym("set!"),
                                        sym("r"),
                                        [
                                          sym("urem"),
                                          [
                                            sym("or"),
                                            [sym("shl"), sym("r"), 32n],
                                            [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("p"), sym("k"), 4n, 24n]]
                                          ],
                                          sym("d")
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("n"), 2n],
                                    [sym("set!"), sym("r"), [sym("urem"), [sym("load"), sym("i64"), sym("p"), 24n], sym("d")]],
                                    [sym("tailcall"), "rt_divmod_big", sym("a"), sym("b"), 1n]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("!="), sym("r"), 0n],
                                  [
                                    sym("let"),
                                    [[sym("sa"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 8n]]],
                                    [
                                      sym("if"),
                                      [sym("<"), [sym("xor"), sym("sa"), sym("divisor")], 0n],
                                      [sym("set!"), sym("r"), [sym("-"), sym("d"), sym("r")]]
                                    ],
                                    [sym("if"), [sym("<"), sym("divisor"), 0n], [sym("set!"), sym("r"), [sym("-"), 0n, sym("r")]]]
                                  ]
                                ],
                                [sym("ret"), [sym("i64->val"), [sym("shl"), sym("r"), 3n]]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_cmp",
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
                                  [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [
                                    sym("progn"),
                                    [sym("if"), [sym("<"), sym("wa"), sym("wb")], [sym("ret"), -1n]],
                                    [sym("if"), [sym(">"), sym("wa"), sym("wb")], [sym("ret"), 1n]],
                                    [sym("ret"), 0n]
                                  ]
                                ],
                                [sym("tailcall"), "rt_w1n_cmp_slow", sym("a"), sym("b")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_cmp_slow",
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
                                  [
                                    sym("and"),
                                    [sym("=="), sym("ta"), 5n],
                                    [sym("=="), sym("tb"), 5n],
                                    [
                                      sym("=="),
                                      [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 0n], 248n],
                                      216n
                                    ],
                                    [
                                      sym("=="),
                                      [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 0n], 248n],
                                      216n
                                    ]
                                  ],
                                  [
                                    sym("let"),
                                    [
                                      [sym("fa"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 8n]],
                                      [sym("fb"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 8n]]
                                    ],
                                    [sym("if"), [sym("not"), [sym("f-ord"), sym("fa"), sym("fb")]], [sym("ret"), 2n]],
                                    [sym("if"), [sym("f<"), sym("fa"), sym("fb")], [sym("ret"), -1n]],
                                    [sym("if"), [sym("f>"), sym("fa"), sym("fb")], [sym("ret"), 1n]],
                                    [sym("ret"), 0n]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("and"), [sym("=="), sym("ta"), 6n], [sym("=="), sym("tb"), 6n]],
                                  [
                                    sym("let"),
                                    [
                                      [sym("sa"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 6n]], 8n]],
                                      [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 6n]], 8n]]
                                    ],
                                    [sym("if"), [sym("!="), sym("sa"), sym("sb")], [sym("ret"), sym("sa")]],
                                    [
                                      sym("if"),
                                      [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                                      [
                                        sym("call-void"),
                                        "rt_w1n_sb_charge",
                                        [
                                          sym("+"),
                                          [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 6n]], 16n], 6n],
                                          1n
                                        ]
                                      ]
                                    ],
                                    [sym("if"), [sym(">="), sym("sa"), 0n], [sym("tailcall"), "rt_big_cmp_abs", sym("a"), sym("b")]],
                                    [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_big_cmp_abs", sym("a"), sym("b")]]]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("and"), [sym("=="), sym("ta"), 0n], [sym("=="), sym("tb"), 6n]],
                                  [
                                    sym("ret"),
                                    [sym("-"), 0n, [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 6n]], 8n]]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("and"), [sym("=="), sym("ta"), 6n], [sym("=="), sym("tb"), 0n]],
                                  [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 6n]], 8n]]
                                ],
                                [sym("call-void"), "rt_err_not_num"],
                                [sym("ret"), 0n]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_cmp_i",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                              sym("->"),
                              [sym("i64")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("if"),
                                [sym("=="), [sym("call"), "rt_f64_both", sym("a"), sym("b")], 1n],
                                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0n]]
                              ],
                              [sym("tailcall"), "rt_cmp", sym("a"), sym("b")]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_lt_slow",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [[sym("c"), sym("i64"), [sym("call"), "rt_cmp", sym("a"), sym("b")]]],
                                [sym("ret"), [sym("if"), [sym("=="), sym("c"), -1n], [sym("true")], [null]]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_lt",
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
                                  [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [sym("ret"), [sym("if"), [sym("<"), sym("wa"), sym("wb")], [sym("true")], [null]]]
                                ],
                                [sym("tailcall"), "rt_w1n_lt_slow", sym("a"), sym("b")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_gt_slow",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [[sym("c"), sym("i64"), [sym("call"), "rt_cmp", sym("a"), sym("b")]]],
                                [sym("ret"), [sym("if"), [sym("=="), sym("c"), 1n], [sym("true")], [null]]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_gt",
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
                                  [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [sym("ret"), [sym("if"), [sym(">"), sym("wa"), sym("wb")], [sym("true")], [null]]]
                                ],
                                [sym("tailcall"), "rt_w1n_gt_slow", sym("a"), sym("b")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_le_slow",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [[sym("c"), sym("i64"), [sym("call"), "rt_cmp_i", sym("a"), sym("b")]]],
                                [
                                  sym("ret"),
                                  [
                                    sym("if"),
                                    [sym("or"), [sym("=="), sym("c"), -1n], [sym("=="), sym("c"), 0n]],
                                    [sym("true")],
                                    [null]
                                  ]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_le",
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
                                  [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [sym("ret"), [sym("if"), [sym("<="), sym("wa"), sym("wb")], [sym("true")], [null]]]
                                ],
                                [sym("tailcall"), "rt_w1n_le_slow", sym("a"), sym("b")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_ge_slow",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [[sym("c"), sym("i64"), [sym("call"), "rt_cmp_i", sym("a"), sym("b")]]],
                                [
                                  sym("ret"),
                                  [
                                    sym("if"),
                                    [sym("or"), [sym("=="), sym("c"), 1n], [sym("=="), sym("c"), 0n]],
                                    [sym("true")],
                                    [null]
                                  ]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_ge",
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
                                  [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [sym("ret"), [sym("if"), [sym(">="), sym("wa"), sym("wb")], [sym("true")], [null]]]
                                ],
                                [sym("tailcall"), "rt_w1n_ge_slow", sym("a"), sym("b")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_num_eq_slow",
                              [[sym("a"), sym("val")], [sym("b"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [[sym("c"), sym("i64"), [sym("call"), "rt_cmp", sym("a"), sym("b")]]],
                                [sym("ret"), [sym("if"), [sym("=="), sym("c"), 0n], [sym("true")], [null]]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_num_eq",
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
                                  [sym("=="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [sym("ret"), [sym("if"), [sym("=="), sym("wa"), sym("wb")], [sym("true")], [null]]]
                                ],
                                [sym("tailcall"), "rt_w1n_num_eq_slow", sym("a"), sym("b")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_div_zero_val",
                              null,
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard"), sym("noreturn")],
                              [sym("call-void"), "rt_div_zero"],
                              [sym("ret"), [null]]
                            ],
                            [
                              sym("routine"),
                              "rt_b_fx_add",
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
                                  [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [sym("tailcall"), "rt_w1n_fmt_bad"]
                                ],
                                [sym("ret"), [sym("i64->val"), [sym("+"), sym("wa"), sym("wb")]]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_fx_sub",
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
                                  [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [sym("tailcall"), "rt_w1n_fmt_bad"]
                                ],
                                [sym("ret"), [sym("i64->val"), [sym("-"), sym("wa"), sym("wb")]]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_fx_mul",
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
                                  [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [sym("tailcall"), "rt_w1n_fmt_bad"]
                                ],
                                [sym("ret"), [sym("i64->val"), [sym("*"), [sym("sar"), sym("wa"), 3n], sym("wb")]]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_fx_div",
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
                                  [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [sym("tailcall"), "rt_w1n_fmt_bad"]
                                ],
                                [sym("if"), [sym("=="), sym("wb"), 0n], [sym("tailcall"), "rt_w1n_div_zero_val"]],
                                [
                                  sym("let*"),
                                  [
                                    [sym("ax"), sym("i64"), [sym("sar"), sym("wa"), 3n]],
                                    [sym("bx"), sym("i64"), [sym("sar"), sym("wb"), 3n]],
                                    [sym("q"), sym("i64"), [sym("sdiv"), sym("ax"), sym("bx")]],
                                    [sym("r"), sym("i64"), [sym("srem"), sym("ax"), sym("bx")]]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("r"), 0n], [sym("<"), [sym("xor"), sym("r"), sym("bx")], 0n]],
                                    [sym("set!"), sym("q"), [sym("-"), sym("q"), 1n]]
                                  ],
                                  [sym("ret"), [sym("i64->val"), [sym("shl"), sym("q"), 3n]]]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_fx_mod",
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
                                  [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [sym("tailcall"), "rt_w1n_fmt_bad"]
                                ],
                                [sym("if"), [sym("=="), sym("wb"), 0n], [sym("tailcall"), "rt_w1n_div_zero_val"]],
                                [
                                  sym("let*"),
                                  [
                                    [sym("ax"), sym("i64"), [sym("sar"), sym("wa"), 3n]],
                                    [sym("bx"), sym("i64"), [sym("sar"), sym("wb"), 3n]],
                                    [sym("r"), sym("i64"), [sym("srem"), sym("ax"), sym("bx")]]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("r"), 0n], [sym("<"), [sym("xor"), sym("r"), sym("bx")], 0n]],
                                    [sym("set!"), sym("r"), [sym("+"), sym("r"), sym("bx")]]
                                  ],
                                  [sym("ret"), [sym("i64->val"), [sym("shl"), sym("r"), 3n]]]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_fx_lt",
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
                                  [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [sym("tailcall"), "rt_w1n_fmt_bad"]
                                ],
                                [sym("ret"), [sym("if"), [sym("<"), sym("wa"), sym("wb")], [sym("true")], [null]]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_fx_gt",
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
                                  [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [sym("tailcall"), "rt_w1n_fmt_bad"]
                                ],
                                [sym("ret"), [sym("if"), [sym(">"), sym("wa"), sym("wb")], [sym("true")], [null]]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_fx_le",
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
                                  [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [sym("tailcall"), "rt_w1n_fmt_bad"]
                                ],
                                [sym("ret"), [sym("if"), [sym("<="), sym("wa"), sym("wb")], [sym("true")], [null]]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_fx_ge",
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
                                  [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [sym("tailcall"), "rt_w1n_fmt_bad"]
                                ],
                                [sym("ret"), [sym("if"), [sym(">="), sym("wa"), sym("wb")], [sym("true")], [null]]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_fx_eq",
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
                                  [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
                                  [sym("tailcall"), "rt_w1n_fmt_bad"]
                                ],
                                [sym("ret"), [sym("if"), [sym("=="), sym("wa"), sym("wb")], [sym("true")], [null]]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_fx_sub_v",
                              [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [[sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]]],
                                [
                                  sym("if"),
                                  [sym("=="), sym("argc"), 1n],
                                  [
                                    sym("let"),
                                    [
                                      [
                                        sym("w0"),
                                        sym("i64"),
                                        [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 0n, 8n, 0n]]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("!="), [sym("and"), sym("w0"), 7n], 0n],
                                      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
                                    ],
                                    [sym("ret"), [sym("i64->val"), [sym("-"), 0n, sym("w0")]]]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("argc"), 2n],
                                  [
                                    sym("let"),
                                    [
                                      [
                                        sym("w0"),
                                        sym("i64"),
                                        [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 0n, 8n, 0n]]
                                      ],
                                      [
                                        sym("w1"),
                                        sym("i64"),
                                        [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 1n, 8n, 0n]]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("!="), [sym("and"), [sym("or"), sym("w0"), sym("w1")], 7n], 0n],
                                      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
                                    ],
                                    [sym("ret"), [sym("i64->val"), [sym("-"), sym("w0"), sym("w1")]]]
                                  ]
                                ],
                                [sym("call-void"), "rt_err_arity"],
                                [sym("ret"), [null]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_number_to_string",
                              [[sym("n"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [[sym("w"), sym("i64"), [sym("val->i64"), sym("n")]]],
                                [
                                  sym("if"),
                                  [sym("=="), [sym("and"), sym("w"), 7n], 0n],
                                  [
                                    sym("progn"),
                                    [
                                      sym("if"),
                                      [sym("u<="), sym("w"), 792n],
                                      [
                                        sym("let"),
                                        [[sym("tbl"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w1n_i100_strs"]]]],
                                        [sym("ret"), [sym("i64->val"), [sym("or"), [sym("+"), sym("tbl"), [sym("*"), sym("w"), 3n]], 2n]]]
                                      ]
                                    ],
                                    [
                                      sym("let"),
                                      [
                                        [sym("mask"), sym("i64"), [sym("sar"), sym("w"), 63n]],
                                        [sym("x"), sym("i64"), [sym("sar"), sym("w"), 3n]]
                                      ],
                                      [
                                        sym("tailcall"),
                                        "rt_w1n_fmt_u64",
                                        [sym("-"), [sym("xor"), sym("x"), sym("mask")], sym("mask")],
                                        [sym("and"), sym("mask"), 1n]
                                      ]
                                    ]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), [sym("and"), sym("w"), 7n], 6n],
                                  [sym("tailcall"), "rt_w1n_fmt_big", sym("n")]
                                ],
                                [sym("tailcall"), "rt_w1n_fmt_bad"]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_fmt_bad",
                              null,
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard"), sym("noreturn")],
                              [sym("call-void"), "rt_err_not_num"],
                              [sym("ret"), [null]]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_fmt_u64",
                              [[sym("u"), sym("i64")], [sym("neg"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("if"),
                                [sym("u>="), sym("u"), 10000n],
                                [
                                  sym("if"),
                                  [sym("u<"), sym("u"), 100000000n],
                                  [sym("tailcall"), "rt_w1n_fmt_u64_d8", sym("u"), sym("neg")],
                                  [sym("tailcall"), "rt_w1n_fmt_u64_long", sym("u"), sym("neg")]
                                ]
                              ],
                              [
                                sym("if"),
                                [sym("u<"), sym("u"), 10n],
                                [
                                  sym("let*"),
                                  [
                                    [sym("d1"), sym("i64"), [sym("+"), sym("u"), 48n]],
                                    [
                                      sym("d_out"),
                                      sym("i64"),
                                      [
                                        sym("select"),
                                        [sym("!="), sym("neg"), 0n],
                                        [sym("or"), [sym("shl"), sym("d1"), 8n], 45n],
                                        sym("d1")
                                      ]
                                    ],
                                    [sym("l_out"), sym("i64"), [sym("+"), 1n, sym("neg")]],
                                    [sym("hp"), sym("i64"), [sym("hp-get")]],
                                    [sym("end"), sym("i64"), [sym("+"), sym("hp"), 24n]]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                                    [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("d_out"), sym("l_out")]
                                  ],
                                  [sym("hp-set"), sym("end")],
                                  [
                                    sym("let"),
                                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]]],
                                    [sym("store"), sym("i64"), sym("p"), 0n, 6160n],
                                    [sym("store"), sym("i64"), sym("p"), 8n, sym("l_out")],
                                    [sym("store"), sym("i64"), sym("p"), 16n, sym("d_out")],
                                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2n]]]
                                  ]
                                ]
                              ],
                              [
                                sym("let"),
                                [
                                  [sym("tbl_i"), sym("i64"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14n]],
                                  [sym("digits"), sym("i64"), 0n],
                                  [sym("len"), sym("i64"), 0n]
                                ],
                                [
                                  sym("if"),
                                  [sym("u<"), sym("u"), 100n],
                                  [
                                    sym("progn"),
                                    [
                                      sym("set!"),
                                      sym("digits"),
                                      [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                          sym("load"),
                                          sym("i16"),
                                          [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("u"), 1n]]],
                                          0n
                                        ]
                                      ]
                                    ],
                                    [sym("set!"), sym("len"), 2n]
                                  ],
                                  [
                                    sym("let*"),
                                    [
                                      [sym("q"), sym("i64"), [sym("shr"), [sym("*"), sym("u"), 5243n], 19n]],
                                      [sym("r"), sym("i64"), [sym("-"), sym("u"), [sym("*"), sym("q"), 100n]]],
                                      [
                                        sym("lo"),
                                        sym("i64"),
                                        [
                                          sym("zext"),
                                          sym("i64"),
                                          [
                                            sym("load"),
                                            sym("i16"),
                                            [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("r"), 1n]]],
                                            0n
                                          ]
                                        ]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("u<"), sym("q"), 10n],
                                      [
                                        sym("progn"),
                                        [sym("set!"), sym("digits"), [sym("or"), [sym("+"), sym("q"), 48n], [sym("shl"), sym("lo"), 8n]]],
                                        [sym("set!"), sym("len"), 3n]
                                      ],
                                      [
                                        sym("progn"),
                                        [
                                          sym("set!"),
                                          sym("digits"),
                                          [
                                            sym("or"),
                                            [
                                              sym("zext"),
                                              sym("i64"),
                                              [
                                                sym("load"),
                                                sym("i16"),
                                                [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("q"), 1n]]],
                                                0n
                                              ]
                                            ],
                                            [sym("shl"), sym("lo"), 16n]
                                          ]
                                        ],
                                        [sym("set!"), sym("len"), 4n]
                                      ]
                                    ]
                                  ]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [
                                      sym("d_out"),
                                      sym("i64"),
                                      [
                                        sym("select"),
                                        [sym("!="), sym("neg"), 0n],
                                        [sym("or"), [sym("shl"), sym("digits"), 8n], 45n],
                                        sym("digits")
                                      ]
                                    ],
                                    [sym("l_out"), sym("i64"), [sym("+"), sym("len"), sym("neg")]],
                                    [sym("hp"), sym("i64"), [sym("hp-get")]],
                                    [sym("end"), sym("i64"), [sym("+"), sym("hp"), 24n]]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
                                    [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("d_out"), sym("l_out")]
                                  ],
                                  [sym("hp-set"), sym("end")],
                                  [
                                    sym("let"),
                                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]]],
                                    [sym("store"), sym("i64"), sym("p"), 0n, 6160n],
                                    [sym("store"), sym("i64"), sym("p"), 8n, sym("l_out")],
                                    [sym("store"), sym("i64"), sym("p"), 16n, sym("d_out")],
                                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2n]]]
                                  ]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_fmt_short_slow",
                              [[sym("digits"), sym("i64")], [sym("len"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("let"),
                                [[sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("len")]]],
                                [
                                  sym("store"),
                                  sym("i64"),
                                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 2n]],
                                  16n,
                                  sym("digits")
                                ],
                                [sym("ret"), sym("s")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_fmt_neg8_slow",
                              [[sym("digits"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("let*"),
                                [
                                  [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", 9n]],
                                  [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 2n]]]
                                ],
                                [sym("store"), sym("i8"), sym("p"), 16n, [sym("trunc"), sym("i8"), 45n]],
                                [sym("store"), sym("i64"), sym("p"), 17n, sym("digits")],
                                [sym("ret"), sym("s")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_fmt_big",
                              [[sym("n"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("let*"),
                                [
                                  [sym("obj"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("n")], 6n]]],
                                  [sym("sign"), sym("i64"), [sym("load"), sym("i64"), sym("obj"), 8n]],
                                  [sym("nl"), sym("i64"), [sym("load"), sym("i64"), sym("obj"), 16n]]
                                ],
                                [sym("if"), [sym("<="), sym("nl"), 0n], [sym("ret"), [sym("data"), "rt_d_zero_str"]]],
                                [
                                  sym("if"),
                                  [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                                  [
                                    sym("call-void"),
                                    "rt_w1n_sb_charge",
                                    [sym("+"), [sym("*"), sym("nl"), sym("nl")], [sym("+"), sym("nl"), 1n]]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("<="), sym("nl"), 2n],
                                  [
                                    sym("let*"),
                                    [
                                      [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("n")], 6n]]],
                                      [sym("lo"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 24n]]],
                                      [
                                        sym("hi"),
                                        sym("i64"),
                                        [
                                          sym("if"),
                                          [sym("=="), sym("nl"), 2n],
                                          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 28n]],
                                          0n
                                        ]
                                      ],
                                      [sym("u"), sym("i64"), [sym("or"), sym("lo"), [sym("shl"), sym("hi"), 32n]]]
                                    ],
                                    [sym("if"), [sym("=="), sym("u"), 0n], [sym("ret"), [sym("data"), "rt_d_zero_str"]]],
                                    [sym("tailcall"), "rt_w1n_fmt_u64", sym("u"), [sym("select"), [sym("<"), sym("sign"), 0n], 1n, 0n]]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [
                                    sym("and"),
                                    [sym(">"), sym("nl"), 32n],
                                    [sym("<="), sym("nl"), 256n],
                                    [sym("!="), [sym("tc-load"), sym("sandbox")], 2n]
                                  ],
                                  [
                                    sym("let"),
                                    [
                                      [sym("floor"), sym("i64"), [sym("tc-load"), sym("stack-limit")]],
                                      [sym("fp"), sym("i64"), [sym("fp-get")]]
                                    ],
                                    [
                                      sym("if"),
                                      [
                                        sym("and"),
                                        [sym("!="), sym("floor"), 0n],
                                        [sym("u>"), sym("fp"), sym("floor")],
                                        [sym("u>"), [sym("-"), sym("fp"), sym("floor")], 8192n]
                                      ],
                                      [sym("tailcall"), "rt_w1n_fmt_big_stack", sym("n"), sym("nl"), sym("sign")]
                                    ]
                                  ]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [sym("maxd"), sym("i64"), [sym("+"), [sym("*"), sym("nl"), 10n], 16n]],
                                    [sym("digits"), sym("val"), [null]],
                                    [sym("use_stk"), sym("i64"), [sym("select"), [sym("<="), sym("nl"), 32n], 1n, 0n]],
                                    [sym("work"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]],
                                    [sym("buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 352n]]]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("use_stk"), 0n],
                                    [
                                      sym("let"),
                                      [[sym("limbs"), sym("val"), [sym("call"), "rt_alloc_big", sym("nl"), 1n]]],
                                      [sym("set!"), sym("digits"), [sym("call"), "rt_str_alloc", sym("maxd")]],
                                      [sym("set!"), sym("work"), [sym("+"), [sym("val->i64"), sym("limbs")], 18n]],
                                      [sym("set!"), sym("buf"), [sym("+"), [sym("val->i64"), sym("digits")], 14n]]
                                    ]
                                  ],
                                  [
                                    sym("let"),
                                    [
                                      [
                                        sym("wp"),
                                        sym("i64"),
                                        [
                                          sym("call"),
                                          "rt_w1n_fmt_big_digits",
                                          sym("n"),
                                          sym("nl"),
                                          sym("sign"),
                                          [sym("i64->ptr"), sym("work")],
                                          [sym("i64->ptr"), sym("buf")],
                                          sym("maxd")
                                        ]
                                      ]
                                    ],
                                    [sym("if"), [sym("<"), sym("wp"), 0n], [sym("ret"), [sym("data"), "rt_d_zero_str"]]],
                                    [
                                      sym("let*"),
                                      [
                                        [sym("out_len"), sym("i64"), [sym("-"), sym("maxd"), sym("wp")]],
                                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("out_len")]],
                                        [
                                          sym("src"),
                                          sym("i64"),
                                          [
                                            sym("if"),
                                            [sym("!="), sym("use_stk"), 0n],
                                            sym("buf"),
                                            [sym("+"), [sym("val->i64"), sym("digits")], 14n]
                                          ]
                                        ],
                                        [sym("dst"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 14n]]]
                                      ],
                                      [sym("memcpy"), sym("dst"), [sym("i64->ptr"), [sym("+"), sym("src"), sym("wp")]], sym("out_len")],
                                      [sym("ret"), sym("out")]
                                    ]
                                  ]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_fmt_big_stack",
                              [[sym("n"), sym("val")], [sym("nl"), sym("i64")], [sym("sign"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("let*"),
                                [
                                  [sym("work"), sym("ptr"), [sym("alloca"), 1024n]],
                                  [sym("buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 2576n]]],
                                  [sym("cap"), sym("i64"), [sym("+"), [sym("*"), sym("nl"), 10n], 16n]],
                                  [
                                    sym("wp"),
                                    sym("i64"),
                                    [
                                      sym("call"),
                                      "rt_w1n_fmt_big_digits",
                                      sym("n"),
                                      sym("nl"),
                                      sym("sign"),
                                      sym("work"),
                                      [sym("i64->ptr"), sym("buf")],
                                      sym("cap")
                                    ]
                                  ]
                                ],
                                [sym("if"), [sym("<"), sym("wp"), 0n], [sym("ret"), [sym("data"), "rt_d_zero_str"]]],
                                [
                                  sym("let*"),
                                  [
                                    [sym("len"), sym("i64"), [sym("-"), sym("cap"), sym("wp")]],
                                    [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("len")]]
                                  ],
                                  [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 14n]],
                                    [sym("i64->ptr"), [sym("+"), sym("buf"), sym("wp")]],
                                    sym("len")
                                  ],
                                  [sym("ret"), sym("out")]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_fmt_big_digits",
                              [
                                [sym("n"), sym("val")],
                                [sym("nl"), sym("i64")],
                                [sym("sign"), sym("i64")],
                                [sym("work"), sym("ptr")],
                                [sym("digits"), sym("ptr")],
                                [sym("maxd"), sym("i64")]
                              ],
                              sym("->"),
                              [sym("i64")],
                              [
                                sym("memcpy"),
                                sym("work"),
                                [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("n")], 18n]],
                                [sym("shl"), sym("nl"), 2n]
                              ],
                              [
                                sym("let"),
                                [
                                  [sym("cur_n"), sym("i64"), sym("nl")],
                                  [sym("wp"), sym("i64"), sym("maxd")],
                                  [
                                    sym("tbl"),
                                    sym("ptr"),
                                    [sym("i64->ptr"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14n]]
                                  ],
                                  [sym("m1e9"), sym("i64"), 4835703278458517n],
                                  [sym("m25"), sym("i64"), 2951479051793528259n]
                                ],
                                [
                                  sym("while"),
                                  [sym(">"), sym("cur_n"), 0n],
                                  [
                                    sym("if"),
                                    [sym("!="), [sym("loadx"), sym("i32"), sym("work"), [sym("-"), sym("cur_n"), 1n], 4n, 0n], 0n],
                                    [sym("break")],
                                    [sym("set!"), sym("cur_n"), [sym("-"), sym("cur_n"), 1n]]
                                  ]
                                ],
                                [sym("if"), [sym("<="), sym("cur_n"), 0n], [sym("ret"), -1n]],
                                [
                                  sym("while"),
                                  [sym(">"), sym("cur_n"), 0n],
                                  [
                                    sym("let"),
                                    [[sym("rem"), sym("i64"), 0n], [sym("di"), sym("i64"), sym("cur_n")]],
                                    [
                                      sym("while"),
                                      [sym(">"), sym("di"), 0n],
                                      [sym("set!"), sym("di"), [sym("-"), sym("di"), 1n]],
                                      [
                                        sym("let*"),
                                        [
                                          [
                                            sym("cur"),
                                            sym("i64"),
                                            [
                                              sym("or"),
                                              [sym("shl"), sym("rem"), 32n],
                                              [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("work"), sym("di"), 4n, 0n]]
                                            ]
                                          ],
                                          [sym("q"), sym("i64"), [sym("shr"), [sym("umulh"), [sym("shr"), sym("cur"), 9n], sym("m1e9")], 9n]]
                                        ],
                                        [sym("set!"), sym("rem"), [sym("-"), sym("cur"), [sym("*"), sym("q"), 1000000000n]]],
                                        [sym("storex"), sym("i32"), sym("work"), sym("di"), 4n, 0n, [sym("trunc"), sym("i32"), sym("q")]]
                                      ]
                                    ],
                                    [
                                      sym("while"),
                                      [sym(">"), sym("cur_n"), 0n],
                                      [
                                        sym("if"),
                                        [sym("!="), [sym("loadx"), sym("i32"), sym("work"), [sym("-"), sym("cur_n"), 1n], 4n, 0n], 0n],
                                        [sym("break")],
                                        [sym("set!"), sym("cur_n"), [sym("-"), sym("cur_n"), 1n]]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym(">"), sym("cur_n"), 0n],
                                      [
                                        sym("let"),
                                        [[sym("k"), sym("i64"), 0n]],
                                        [
                                          sym("if"),
                                          [sym("<"), sym("wp"), 9n],
                                          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), -1n]]
                                        ],
                                        [
                                          sym("while"),
                                          [sym("<"), sym("k"), 4n],
                                          [
                                            sym("let*"),
                                            [
                                              [sym("q"), sym("i64"), [sym("shr"), [sym("umulh"), [sym("shr"), sym("rem"), 2n], sym("m25")], 2n]],
                                              [sym("r"), sym("i64"), [sym("-"), sym("rem"), [sym("*"), sym("q"), 100n]]]
                                            ],
                                            [sym("set!"), sym("rem"), sym("q")],
                                            [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 2n]],
                                            [
                                              sym("store"),
                                              sym("i16"),
                                              sym("digits"),
                                              sym("wp"),
                                              [sym("loadx"), sym("i16"), sym("tbl"), sym("r"), 2n, 0n]
                                            ],
                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                                          ]
                                        ],
                                        [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 1n]],
                                        [
                                          sym("store"),
                                          sym("i8"),
                                          sym("digits"),
                                          sym("wp"),
                                          [sym("trunc"), sym("i8"), [sym("+"), sym("rem"), 48n]]
                                        ]
                                      ],
                                      [
                                        sym("progn"),
                                        [
                                          sym("while"),
                                          [sym("u>="), sym("rem"), 100n],
                                          [
                                            sym("if"),
                                            [sym("<"), sym("wp"), 2n],
                                            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), -1n]]
                                          ],
                                          [
                                            sym("let*"),
                                            [
                                              [sym("q"), sym("i64"), [sym("shr"), [sym("umulh"), [sym("shr"), sym("rem"), 2n], sym("m25")], 2n]],
                                              [sym("r"), sym("i64"), [sym("-"), sym("rem"), [sym("*"), sym("q"), 100n]]]
                                            ],
                                            [sym("set!"), sym("rem"), sym("q")],
                                            [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 2n]],
                                            [
                                              sym("store"),
                                              sym("i16"),
                                              sym("digits"),
                                              sym("wp"),
                                              [sym("loadx"), sym("i16"), sym("tbl"), sym("r"), 2n, 0n]
                                            ]
                                          ]
                                        ],
                                        [
                                          sym("if"),
                                          [sym("u>="), sym("rem"), 10n],
                                          [
                                            sym("progn"),
                                            [
                                              sym("if"),
                                              [sym("<"), sym("wp"), 2n],
                                              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), -1n]]
                                            ],
                                            [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 2n]],
                                            [
                                              sym("store"),
                                              sym("i16"),
                                              sym("digits"),
                                              sym("wp"),
                                              [sym("loadx"), sym("i16"), sym("tbl"), sym("rem"), 2n, 0n]
                                            ]
                                          ],
                                          [
                                            sym("if"),
                                            [sym(">"), sym("rem"), 0n],
                                            [
                                              sym("progn"),
                                              [
                                                sym("if"),
                                                [sym("<="), sym("wp"), 0n],
                                                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), -1n]]
                                              ],
                                              [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 1n]],
                                              [
                                                sym("store"),
                                                sym("i8"),
                                                sym("digits"),
                                                sym("wp"),
                                                [sym("trunc"), sym("i8"), [sym("+"), sym("rem"), 48n]]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("<"), sym("sign"), 0n],
                                  [
                                    sym("progn"),
                                    [
                                      sym("if"),
                                      [sym("<="), sym("wp"), 0n],
                                      [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), -1n]]
                                    ],
                                    [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 1n]],
                                    [sym("store"), sym("i8"), sym("digits"), sym("wp"), [sym("trunc"), sym("i8"), 45n]]
                                  ]
                                ],
                                [sym("ret"), sym("wp")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_cstr_to_num",
                              [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("if"),
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                                [sym("call-void"), "rt_w1n_s2n_ws_fuel", sym("buf"), sym("n")]
                              ],
                              [
                                sym("let"),
                                [[sym("fast"), sym("i64"), [sym("call"), "rt_w1n_parse_fixnum_fast", sym("buf"), sym("n")]]],
                                [
                                  sym("if"),
                                  [sym("=="), [sym("and"), sym("fast"), 7n], 0n],
                                  [sym("ret"), [sym("i64->val"), sym("fast")]]
                                ],
                                [
                                  sym("if"),
                                  [sym(">"), sym("n"), 67108864n],
                                  [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [sym("i"), sym("i64"), [sym("shr"), sym("fast"), 2n]],
                                    [sym("neg"), sym("i64"), [sym("and"), [sym("shr"), sym("fast"), 1n], 1n]],
                                    [
                                      sym("saw_sign"),
                                      sym("i64"),
                                      [
                                        sym("if"),
                                        [sym("!="), sym("neg"), 0n],
                                        1n,
                                        [
                                          sym("if"),
                                          [
                                            sym("and"),
                                            [sym(">"), sym("i"), 0n],
                                            [
                                              sym("=="),
                                              [
                                                sym("zext"),
                                                sym("i64"),
                                                [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], [sym("-"), sym("i"), 1n]]
                                              ],
                                              43n
                                            ]
                                          ],
                                          1n,
                                          0n
                                        ]
                                      ]
                                    ],
                                    [sym("start"), sym("i64"), [sym("-"), sym("i"), sym("saw_sign")]],
                                    [sym("sublen"), sym("i64"), [sym("-"), sym("n"), sym("start")]],
                                    [sym("tmp"), sym("val"), [sym("call"), "rt_str_alloc", sym("sublen")]]
                                  ],
                                  [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("tmp")], 2n], 16n]],
                                    [sym("i64->ptr"), [sym("+"), sym("buf"), sym("start")]],
                                    sym("sublen")
                                  ],
                                  [sym("tailcall"), "rt_b_string_to_number", sym("tmp")]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_string_to_number",
                              [[sym("s"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
                                [
                                  sym("if"),
                                  [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
                                  [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [sym("os0"), sym("i64"), [sym("-"), sym("ws"), 2n]],
                                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os0")], 8n]]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
                                    [
                                      sym("progn"),
                                      [sym("if"), [sym("<="), sym("slen"), 0n], [sym("ret"), [sym("i64->val"), 0n]]],
                                      [
                                        sym("let*"),
                                        [
                                          [sym("sp0"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("os0"), 16n]]],
                                          [sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), 0n]]],
                                          [sym("neg"), sym("i64"), 0n],
                                          [sym("i0"), sym("i64"), 0n]
                                        ],
                                        [
                                          sym("if"),
                                          [sym("=="), sym("c0"), 45n],
                                          [
                                            sym("progn"),
                                            [sym("if"), [sym("=="), sym("slen"), 1n], [sym("ret"), [sym("i64->val"), 0n]]],
                                            [sym("set!"), sym("neg"), 1n],
                                            [sym("set!"), sym("i0"), 1n]
                                          ]
                                        ],
                                        [
                                          sym("if"),
                                          [sym("or"), [sym("!="), sym("neg"), 0n], [sym("u<="), [sym("-"), sym("c0"), 48n], 9n]],
                                          [
                                            sym("let"),
                                            [[sym("rem0"), sym("i64"), [sym("-"), sym("slen"), sym("i0")]]],
                                            [
                                              sym("if"),
                                              [sym(">"), sym("rem0"), 67108864n],
                                              [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
                                            ],
                                            [
                                              sym("let*"),
                                              [
                                                [sym("n18"), sym("i64"), [sym("select"), [sym("u<"), sym("rem0"), 18n], sym("rem0"), 18n]],
                                                [sym("lim"), sym("i64"), [sym("+"), sym("i0"), sym("n18")]],
                                                [sym("p"), sym("i64"), sym("i0")],
                                                [sym("acc"), sym("i64"), 0n]
                                              ],
                                              [
                                                sym("while"),
                                                [sym("u<="), [sym("+"), sym("p"), 8n], sym("lim")],
                                                [
                                                  sym("let"),
                                                  [
                                                    [
                                                      sym("v0"),
                                                      sym("i64"),
                                                      [sym("xor"), [sym("load"), sym("i64"), sym("sp0"), sym("p")], 3472328296227680304n]
                                                    ]
                                                  ],
                                                  [
                                                    sym("if"),
                                                    [
                                                      sym("!="),
                                                      [
                                                        sym("and"),
                                                        [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038n]],
                                                        -1085102592571150096n
                                                      ],
                                                      0n
                                                    ],
                                                    [sym("break")]
                                                  ],
                                                  [
                                                    sym("set!"),
                                                    sym("v0"),
                                                    [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561n], 8n], 71777214294589695n]
                                                  ],
                                                  [
                                                    sym("set!"),
                                                    sym("v0"),
                                                    [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 6553601n], 16n], 281470681808895n]
                                                  ],
                                                  [
                                                    sym("set!"),
                                                    sym("acc"),
                                                    [
                                                      sym("+"),
                                                      [sym("*"), sym("acc"), 100000000n],
                                                      [sym("shr"), [sym("*"), sym("v0"), 42949672960001n], 32n]
                                                    ]
                                                  ],
                                                  [sym("set!"), sym("p"), [sym("+"), sym("p"), 8n]]
                                                ]
                                              ],
                                              [
                                                sym("while"),
                                                [sym("u<"), sym("p"), sym("lim")],
                                                [
                                                  sym("let"),
                                                  [
                                                    [
                                                      sym("d"),
                                                      sym("i64"),
                                                      [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("p")]], 48n]
                                                    ]
                                                  ],
                                                  [sym("if"), [sym("u>"), sym("d"), 9n], [sym("break")]],
                                                  [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 10n], sym("d")]],
                                                  [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]]
                                                ]
                                              ],
                                              [
                                                sym("if"),
                                                [
                                                  sym("or"),
                                                  [sym("u<="), sym("rem0"), 18n],
                                                  [sym("u<"), sym("p"), sym("lim")],
                                                  [
                                                    sym("u>"),
                                                    [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("p")]], 48n],
                                                    9n
                                                  ]
                                                ],
                                                [
                                                  sym("ret"),
                                                  [
                                                    sym("i64->val"),
                                                    [
                                                      sym("shl"),
                                                      [sym("select"), [sym("!="), sym("neg"), 0n], [sym("-"), 0n, sym("acc")], sym("acc")],
                                                      3n
                                                    ]
                                                  ]
                                                ]
                                              ],
                                              [
                                                sym("let"),
                                                [[sym("e"), sym("i64"), sym("p")]],
                                                [
                                                  sym("while"),
                                                  [sym("<="), [sym("+"), sym("e"), 8n], sym("slen")],
                                                  [
                                                    sym("let"),
                                                    [
                                                      [
                                                        sym("v0"),
                                                        sym("i64"),
                                                        [sym("xor"), [sym("load"), sym("i64"), sym("sp0"), sym("e")], 3472328296227680304n]
                                                      ]
                                                    ],
                                                    [
                                                      sym("if"),
                                                      [
                                                        sym("!="),
                                                        [
                                                          sym("and"),
                                                          [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038n]],
                                                          -1085102592571150096n
                                                        ],
                                                        0n
                                                      ],
                                                      [sym("break")]
                                                    ],
                                                    [sym("set!"), sym("e"), [sym("+"), sym("e"), 8n]]
                                                  ]
                                                ],
                                                [
                                                  sym("while"),
                                                  [
                                                    sym("and"),
                                                    [sym("<"), sym("e"), sym("slen")],
                                                    [
                                                      sym("u<="),
                                                      [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("e")]], 48n],
                                                      9n
                                                    ]
                                                  ],
                                                  [sym("set!"), sym("e"), [sym("+"), sym("e"), 1n]]
                                                ],
                                                [sym("tailcall"), "rt_w1n_s2n_big", sym("s"), sym("i0"), sym("e"), sym("neg")]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ],
                                    [sym("call-void"), "rt_w1n_s2n_ws_fuel", [sym("+"), sym("os0"), 16n], sym("slen")]
                                  ],
                                  [
                                    sym("let"),
                                    [
                                      [
                                        sym("fast"),
                                        sym("i64"),
                                        [sym("call"), "rt_w1n_parse_fixnum_fast", [sym("+"), sym("os0"), 16n], sym("slen")]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("=="), [sym("and"), sym("fast"), 7n], 0n],
                                      [sym("ret"), [sym("i64->val"), sym("fast")]]
                                    ],
                                    [
                                      sym("let*"),
                                      [
                                        [sym("i"), sym("i64"), [sym("shr"), sym("fast"), 2n]],
                                        [sym("neg"), sym("i64"), [sym("and"), [sym("shr"), sym("fast"), 1n], 1n]],
                                        [sym("rem"), sym("i64"), [sym("-"), sym("slen"), sym("i")]]
                                      ],
                                      [
                                        sym("if"),
                                        [sym(">"), sym("rem"), 67108864n],
                                        [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("and"), [sym(">"), sym("rem"), 18n], [sym("!="), [sym("tc-load"), sym("sandbox")], 2n]],
                                        [
                                          sym("let"),
                                          [
                                            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("os0"), 16n]]],
                                            [sym("e"), sym("i64"), sym("i")]
                                          ],
                                          [
                                            sym("while"),
                                            [sym("<="), [sym("+"), sym("e"), 8n], sym("slen")],
                                            [
                                              sym("let"),
                                              [
                                                [
                                                  sym("v0"),
                                                  sym("i64"),
                                                  [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("e")], 3472328296227680304n]
                                                ]
                                              ],
                                              [
                                                sym("if"),
                                                [
                                                  sym("!="),
                                                  [
                                                    sym("and"),
                                                    [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038n]],
                                                    -1085102592571150096n
                                                  ],
                                                  0n
                                                ],
                                                [sym("break")]
                                              ],
                                              [sym("set!"), sym("e"), [sym("+"), sym("e"), 8n]]
                                            ]
                                          ],
                                          [
                                            sym("while"),
                                            [
                                              sym("and"),
                                              [sym("<"), sym("e"), sym("slen")],
                                              [
                                                sym("u<="),
                                                [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("e")]], 48n],
                                                9n
                                              ]
                                            ],
                                            [sym("set!"), sym("e"), [sym("+"), sym("e"), 1n]]
                                          ],
                                          [
                                            sym("if"),
                                            [sym(">"), [sym("-"), sym("e"), sym("i")], 18n],
                                            [sym("tailcall"), "rt_w1n_s2n_big", sym("s"), sym("i"), sym("e"), sym("neg")]
                                          ]
                                        ]
                                      ],
                                      [
                                        sym("let"),
                                        [[sym("acc"), sym("val"), [sym("i64->val"), 0n]]],
                                        [
                                          sym("while"),
                                          [sym("<"), sym("i"), sym("slen")],
                                          [
                                            sym("if"),
                                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                                            [sym("call-void"), "rt_w1n_sb_charge", 2n]
                                          ],
                                          [
                                            sym("let*"),
                                            [
                                              [
                                                sym("sp"),
                                                sym("ptr"),
                                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n]]
                                              ],
                                              [sym("start"), sym("i64"), sym("i")],
                                              [
                                                sym("end"),
                                                sym("i64"),
                                                [
                                                  sym("select"),
                                                  [sym("<"), [sym("-"), sym("slen"), sym("i")], 18n],
                                                  sym("slen"),
                                                  [sym("+"), sym("i"), 18n]
                                                ]
                                              ],
                                              [sym("chunk"), sym("i64"), 0n]
                                            ],
                                            [
                                              sym("while"),
                                              [sym("<="), [sym("+"), sym("i"), 8n], sym("end")],
                                              [
                                                sym("let"),
                                                [
                                                  [
                                                    sym("v0"),
                                                    sym("i64"),
                                                    [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("i")], 3472328296227680304n]
                                                  ]
                                                ],
                                                [
                                                  sym("if"),
                                                  [
                                                    sym("!="),
                                                    [
                                                      sym("and"),
                                                      [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038n]],
                                                      -1085102592571150096n
                                                    ],
                                                    0n
                                                  ],
                                                  [sym("break")]
                                                ],
                                                [
                                                  sym("let*"),
                                                  [
                                                    [
                                                      sym("v1"),
                                                      sym("i64"),
                                                      [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561n], 8n], 71777214294589695n]
                                                    ],
                                                    [
                                                      sym("v2"),
                                                      sym("i64"),
                                                      [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601n], 16n], 281470681808895n]
                                                    ],
                                                    [sym("d8"), sym("i64"), [sym("shr"), [sym("*"), sym("v2"), 42949672960001n], 32n]]
                                                  ],
                                                  [sym("set!"), sym("chunk"), [sym("+"), [sym("*"), sym("chunk"), 100000000n], sym("d8")]],
                                                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
                                                ]
                                              ]
                                            ],
                                            [
                                              sym("while"),
                                              [sym("<"), sym("i"), sym("end")],
                                              [
                                                sym("let"),
                                                [
                                                  [
                                                    sym("d"),
                                                    sym("i64"),
                                                    [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 48n]
                                                  ]
                                                ],
                                                [sym("if"), [sym("u>"), sym("d"), 9n], [sym("break")]],
                                                [sym("set!"), sym("chunk"), [sym("+"), [sym("*"), sym("chunk"), 10n], sym("d")]],
                                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                              ]
                                            ],
                                            [sym("if"), [sym("=="), sym("i"), sym("start")], [sym("break")]],
                                            [
                                              sym("if"),
                                              [sym("=="), [sym("val->i64"), sym("acc")], 0n],
                                              [sym("set!"), sym("acc"), [sym("i64->val"), [sym("shl"), sym("chunk"), 3n]]],
                                              [
                                                sym("let*"),
                                                [
                                                  [sym("k"), sym("i64"), [sym("-"), sym("i"), sym("start")]],
                                                  [
                                                    sym("pow10"),
                                                    sym("ptr"),
                                                    [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_ryu_pow10_u64"]]]
                                                  ],
                                                  [sym("power"), sym("i64"), [sym("loadx"), sym("i64"), sym("pow10"), sym("k"), 8n, 0n]],
                                                  [
                                                    sym("scaled"),
                                                    sym("val"),
                                                    [sym("call"), "rt_mul2", sym("acc"), [sym("i64->val"), [sym("shl"), sym("power"), 3n]]]
                                                  ]
                                                ],
                                                [
                                                  sym("if"),
                                                  [sym("!="), sym("chunk"), 0n],
                                                  [
                                                    sym("set!"),
                                                    sym("acc"),
                                                    [sym("call"), "rt_add2", sym("scaled"), [sym("i64->val"), [sym("shl"), sym("chunk"), 3n]]]
                                                  ],
                                                  [sym("set!"), sym("acc"), sym("scaled")]
                                                ]
                                              ]
                                            ],
                                            [sym("if"), [sym("<"), sym("i"), sym("end")], [sym("break")]]
                                          ]
                                        ],
                                        [
                                          sym("if"),
                                          [sym("and"), [sym("!="), sym("neg"), 0n], [sym("!="), [sym("val->i64"), sym("acc")], 0n]],
                                          [sym("tailcall"), "rt_neg", sym("acc")],
                                          [sym("ret"), sym("acc")]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_s2n_big",
                              [
                                [sym("s"), sym("val")],
                                [sym("i0_in"), sym("i64")],
                                [sym("e"), sym("i64")],
                                [sym("neg"), sym("i64")]
                              ],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("let"),
                                [
                                  [
                                    sym("sp0"),
                                    sym("ptr"),
                                    [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n]]
                                  ],
                                  [sym("i0"), sym("i64"), sym("i0_in")]
                                ],
                                [
                                  sym("while"),
                                  [
                                    sym("and"),
                                    [sym("<"), sym("i0"), sym("e")],
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("i0")]], 48n]
                                  ],
                                  [sym("set!"), sym("i0"), [sym("+"), sym("i0"), 1n]]
                                ],
                                [sym("if"), [sym(">="), sym("i0"), sym("e")], [sym("ret"), [sym("i64->val"), 0n]]],
                                [
                                  sym("let"),
                                  [[sym("d"), sym("i64"), [sym("-"), sym("e"), sym("i0")]]],
                                  [
                                    sym("if"),
                                    [sym("u<="), sym("d"), 20n],
                                    [
                                      sym("let*"),
                                      [
                                        [sym("n18"), sym("i64"), [sym("select"), [sym("u<"), sym("d"), 18n], sym("d"), 18n]],
                                        [sym("lim"), sym("i64"), [sym("+"), sym("i0"), sym("n18")]],
                                        [sym("p"), sym("i64"), sym("i0")],
                                        [sym("u"), sym("i64"), 0n]
                                      ],
                                      [
                                        sym("while"),
                                        [sym("<="), [sym("+"), sym("p"), 8n], sym("lim")],
                                        [
                                          sym("let*"),
                                          [
                                            [
                                              sym("v0"),
                                              sym("i64"),
                                              [sym("xor"), [sym("load"), sym("i64"), sym("sp0"), sym("p")], 3472328296227680304n]
                                            ],
                                            [
                                              sym("v1"),
                                              sym("i64"),
                                              [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561n], 8n], 71777214294589695n]
                                            ],
                                            [
                                              sym("v2"),
                                              sym("i64"),
                                              [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601n], 16n], 281470681808895n]
                                            ]
                                          ],
                                          [
                                            sym("set!"),
                                            sym("u"),
                                            [
                                              sym("+"),
                                              [sym("*"), sym("u"), 100000000n],
                                              [sym("shr"), [sym("*"), sym("v2"), 42949672960001n], 32n]
                                            ]
                                          ],
                                          [sym("set!"), sym("p"), [sym("+"), sym("p"), 8n]]
                                        ]
                                      ],
                                      [
                                        sym("while"),
                                        [sym("<"), sym("p"), sym("lim")],
                                        [
                                          sym("set!"),
                                          sym("u"),
                                          [
                                            sym("+"),
                                            [sym("*"), sym("u"), 10n],
                                            [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("p")]], 48n]
                                          ]
                                        ],
                                        [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("u<="), sym("d"), 18n],
                                        [
                                          sym("ret"),
                                          [
                                            sym("i64->val"),
                                            [sym("shl"), [sym("select"), [sym("!="), sym("neg"), 0n], [sym("-"), 0n, sym("u")], sym("u")], 3n]
                                          ]
                                        ]
                                      ],
                                      [
                                        sym("set!"),
                                        sym("u"),
                                        [
                                          sym("+"),
                                          [sym("*"), sym("u"), 10n],
                                          [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("p")]], 48n]
                                        ]
                                      ],
                                      [
                                        sym("let"),
                                        [[sym("sign"), sym("i64"), [sym("select"), [sym("!="), sym("neg"), 0n], -1n, 1n]]],
                                        [
                                          sym("if"),
                                          [sym("=="), sym("d"), 19n],
                                          [sym("tailcall"), "rt_w1n_signed_u64", sym("u"), sym("sign")]
                                        ],
                                        [
                                          sym("let"),
                                          [
                                            [
                                              sym("d19"),
                                              sym("i64"),
                                              [
                                                sym("-"),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), [sym("+"), sym("p"), 1n]]],
                                                48n
                                              ]
                                            ]
                                          ],
                                          [
                                            sym("if"),
                                            [
                                              sym("or"),
                                              [sym("u<"), sym("u"), 1844674407370955161n],
                                              [sym("and"), [sym("=="), sym("u"), 1844674407370955161n], [sym("u<="), sym("d19"), 5n]]
                                            ],
                                            [
                                              sym("tailcall"),
                                              "rt_w1n_signed_u64",
                                              [sym("+"), [sym("*"), sym("u"), 10n], sym("d19")],
                                              sym("sign")
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("let*"),
                                    [
                                      [sym("np"), sym("i64"), [sym("+"), [sym("shr"), [sym("*"), sym("d"), 1701n], 15n], 3n]],
                                      [
                                        sym("out"),
                                        sym("val"),
                                        [
                                          sym("call"),
                                          "rt_alloc_big",
                                          [sym("shl"), sym("np"), 1n],
                                          [sym("select"), [sym("!="), sym("neg"), 0n], -1n, 1n]
                                        ]
                                      ],
                                      [
                                        sym("pow10"),
                                        sym("ptr"),
                                        [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_ryu_pow10_u64"]]]
                                      ],
                                      [sym("cur_p"), sym("i64"), 0n],
                                      [sym("i"), sym("i64"), sym("i0")],
                                      [
                                        sym("k"),
                                        sym("i64"),
                                        [sym("-"), sym("d"), [sym("*"), 18n, [sym("udiv"), [sym("-"), sym("d"), 1n], 18n]]]
                                      ]
                                    ],
                                    [
                                      sym("while"),
                                      [sym("<"), sym("i"), sym("e")],
                                      [
                                        sym("let*"),
                                        [
                                          [
                                            sym("sp"),
                                            sym("ptr"),
                                            [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n]]
                                          ],
                                          [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18n]]],
                                          [sym("cend"), sym("i64"), [sym("+"), sym("i"), sym("k")]],
                                          [sym("chunk"), sym("i64"), 0n]
                                        ],
                                        [
                                          sym("while"),
                                          [sym("<="), [sym("+"), sym("i"), 8n], sym("cend")],
                                          [
                                            sym("let*"),
                                            [
                                              [
                                                sym("v0"),
                                                sym("i64"),
                                                [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("i")], 3472328296227680304n]
                                              ],
                                              [
                                                sym("v1"),
                                                sym("i64"),
                                                [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561n], 8n], 71777214294589695n]
                                              ],
                                              [
                                                sym("v2"),
                                                sym("i64"),
                                                [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601n], 16n], 281470681808895n]
                                              ]
                                            ],
                                            [
                                              sym("set!"),
                                              sym("chunk"),
                                              [
                                                sym("+"),
                                                [sym("*"), sym("chunk"), 100000000n],
                                                [sym("shr"), [sym("*"), sym("v2"), 42949672960001n], 32n]
                                              ]
                                            ],
                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
                                          ]
                                        ],
                                        [
                                          sym("while"),
                                          [sym("<"), sym("i"), sym("cend")],
                                          [
                                            sym("set!"),
                                            sym("chunk"),
                                            [
                                              sym("+"),
                                              [sym("*"), sym("chunk"), 10n],
                                              [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 48n]
                                            ]
                                          ],
                                          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                        ],
                                        [
                                          sym("let"),
                                          [
                                            [sym("m"), sym("i64"), [sym("loadx"), sym("i64"), sym("pow10"), sym("k"), 8n, 0n]],
                                            [sym("j"), sym("i64"), 0n],
                                            [sym("carry"), sym("i64"), sym("chunk")]
                                          ],
                                          [
                                            sym("while"),
                                            [sym("u<"), sym("j"), sym("cur_p")],
                                            [
                                              sym("let*"),
                                              [
                                                [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("lp"), sym("j"), 8n, 0n]],
                                                [sym("pl"), sym("i64"), [sym("*"), sym("x"), sym("m")]],
                                                [sym("ph"), sym("i64"), [sym("umulh"), sym("x"), sym("m")]],
                                                [true, sym("i64"), [sym("+"), sym("pl"), sym("carry")]]
                                              ],
                                              [sym("storex"), sym("i64"), sym("lp"), sym("j"), 8n, 0n, true],
                                              [
                                                sym("set!"),
                                                sym("carry"),
                                                [sym("+"), sym("ph"), [sym("select"), [sym("u<"), true, sym("pl")], 1n, 0n]]
                                              ],
                                              [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                                            ]
                                          ],
                                          [
                                            sym("if"),
                                            [sym("!="), sym("carry"), 0n],
                                            [
                                              sym("progn"),
                                              [sym("storex"), sym("i64"), sym("lp"), sym("cur_p"), 8n, 0n, sym("carry")],
                                              [sym("set!"), sym("cur_p"), [sym("+"), sym("cur_p"), 1n]]
                                            ]
                                          ]
                                        ],
                                        [sym("set!"), sym("k"), 18n]
                                      ]
                                    ],
                                    [sym("tailcall"), "rt_big_norm", sym("out")]
                                  ]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_int",
                              [[sym("x"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let*"),
                                [
                                  [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                                  [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
                                ],
                                [
                                  sym("if"),
                                  [sym("or"), [sym("=="), sym("tg"), 0n], [sym("=="), sym("tg"), 6n]],
                                  [sym("ret"), sym("x")]
                                ],
                                [sym("if"), [sym("=="), sym("tg"), 2n], [sym("tailcall"), "rt_b_string_to_number", sym("x")]],
                                [
                                  sym("if"),
                                  [sym("=="), sym("tg"), 5n],
                                  [
                                    sym("let"),
                                    [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n]]],
                                    [
                                      sym("if"),
                                      [sym("=="), [sym("and"), sym("hdr"), 248n], 216n],
                                      [sym("tailcall"), "rt_b_f64_to_int", sym("x")]
                                    ]
                                  ]
                                ],
                                [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_int"], sym("w")],
                                [sym("ret"), [null]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_f64_unbox",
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
                                    sym("if"),
                                    [
                                      sym("=="),
                                      [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
                                      216n
                                    ],
                                    [sym("ret"), [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]]
                                  ]
                                ],
                                [sym("tailcall"), "rt_w1n_f64_unbox_slow", sym("x")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_f64_unbox_slow",
                              [[sym("x"), sym("val")]],
                              sym("->"),
                              [sym("f64")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                                [
                                  sym("if"),
                                  [sym("!="), [sym("and"), sym("w"), 7n], 6n],
                                  [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [sym("bits->f64"), 0n]]]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [sym("obj"), sym("i64"), [sym("-"), sym("w"), 6n]],
                                    [sym("sign"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]],
                                    [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]],
                                    [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("obj"), 24n]]]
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
                                          [sym("load"), sym("i32"), sym("lp"), [sym("*"), [sym("-"), sym("nl"), 1n], 4n]]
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
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), [sym("*"), sym("top_idx"), 4n]]]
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
                                            [sym("load"), sym("i32"), sym("lp"), [sym("*"), [sym("-"), sym("top_idx"), 1n], 4n]]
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
                                          [sym("load"), sym("i32"), sym("lp"), [sym("*"), [sym("-"), sym("top_idx"), 2n], 4n]]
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
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), [sym("*"), sym("si"), 4n]]]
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
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_f64p",
                              [[sym("x"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 5n], [sym("ret"), [null]]],
                                [
                                  sym("if"),
                                  [
                                    sym("=="),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
                                    216n
                                  ],
                                  [sym("ret"), [sym("true")]],
                                  [sym("ret"), [null]]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_f64_sqrt",
                              [[sym("a"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [[sym("fa"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("a")]]],
                                [sym("tailcall"), "rt_f64_box", [sym("fsqrt"), sym("fa")]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_f64_to_int",
                              [[sym("x"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("let*"),
                                [
                                  [sym("f"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("x")]],
                                  [sym("bits"), sym("i64"), [sym("f64->bits"), sym("f")]],
                                  [sym("abs_bits"), sym("i64"), [sym("and"), sym("bits"), 9223372036854775807n]]
                                ],
                                [
                                  sym("if"),
                                  [sym("u>="), sym("abs_bits"), 4890909195324358656n],
                                  [
                                    sym("progn"),
                                    [
                                      sym("if"),
                                      [sym("=="), sym("bits"), -4332462841530417152n],
                                      [sym("tailcall"), "rt_i64_to_val", -9223372036854775808n]
                                    ],
                                    [sym("call-void"), "rt_err_f64_int"],
                                    [sym("ret"), [null]]
                                  ]
                                ],
                                [sym("tailcall"), "rt_i64_to_val", [sym("f64->i64"), sym("f")]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_f64_pow10",
                              [[sym("e"), sym("i64")]],
                              sym("->"),
                              [sym("f64")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("if"),
                                [sym("u<="), sym("e"), 22n],
                                [
                                  sym("ret"),
                                  [
                                    sym("loadx"),
                                    sym("f64"),
                                    [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_f64_pow10"]]],
                                    sym("e"),
                                    8n,
                                    0n
                                  ]
                                ]
                              ],
                              [
                                sym("let"),
                                [
                                  [sym("res"), sym("f64"), [sym("bits->f64"), 4607182418800017408n]],
                                  [sym("cur"), sym("f64"), [sym("bits->f64"), 4621819117588971520n]],
                                  [sym("n"), sym("i64"), sym("e")]
                                ],
                                [
                                  sym("while"),
                                  [sym(">"), sym("n"), 0n],
                                  [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("n"), 1n], 0n],
                                    [sym("set!"), sym("res"), [sym("fmul"), sym("res"), sym("cur")]]
                                  ],
                                  [sym("set!"), sym("n"), [sym("shr"), sym("n"), 1n]],
                                  [
                                    sym("if"),
                                    [sym(">"), sym("n"), 0n],
                                    [sym("set!"), sym("cur"), [sym("fmul"), sym("cur"), sym("cur")]]
                                  ]
                                ],
                                [sym("ret"), sym("res")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_f64",
                              [[sym("x"), sym("val")]],
                              sym("->"),
                              [sym("val")],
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
                                  [sym("tailcall"), "rt_f64_box", [sym("i64->f64"), [sym("sar"), sym("w"), 3n]]]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("tg"), 5n],
                                  [
                                    sym("progn"),
                                    [
                                      sym("if"),
                                      [
                                        sym("!="),
                                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
                                        216n
                                      ],
                                      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
                                    ],
                                    [sym("ret"), sym("x")]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("tg"), 6n],
                                  [
                                    sym("let"),
                                    [[sym("f"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("x")]]],
                                    [sym("tailcall"), "rt_f64_box", sym("f")]
                                  ]
                                ],
                                [sym("if"), [sym("=="), sym("tg"), 2n], [sym("tailcall"), "rt_f64_parse_str", sym("x")]],
                                [sym("call-void"), "rt_err_not_num"],
                                [sym("ret"), [null]]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_ryu_ent_mv",
                              [[sym("q"), sym("i64")], [sym("is_inv"), sym("i64")]],
                              sym("->"),
                              [sym("i64"), sym("i64")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("if"),
                                [sym("u<"), sym("q"), 64n],
                                [
                                  sym("let*"),
                                  [
                                    [
                                      sym("base"),
                                      sym("i64"),
                                      [
                                        sym("if"),
                                        [sym("=="), sym("is_inv"), 0n],
                                        [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_pos"]],
                                        [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_inv"]]
                                      ]
                                    ],
                                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("base"), [sym("shl"), sym("q"), 4n]]]]
                                  ],
                                  [sym("ret"), [sym("load"), sym("i64"), sym("p"), 0n], [sym("load"), sym("i64"), sym("p"), 8n]]
                                ]
                              ],
                              [sym("tailcall"), "rt_w1n_ryu_ent_cold", sym("q"), sym("is_inv")]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_ryu_ent_cold",
                              [[sym("q"), sym("i64")], [sym("is_inv"), sym("i64")]],
                              sym("->"),
                              [sym("i64"), sym("i64")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [
                                  [sym("rem"), sym("i64"), 0n],
                                  [sym("blo"), sym("i64"), 0n],
                                  [sym("bhi"), sym("i64"), 0n],
                                  [sym("delta"), sym("i64"), 0n],
                                  [sym("corr"), sym("i64"), 0n]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("is_inv"), 0n],
                                  [
                                    sym("let*"),
                                    [
                                      [sym("bsp_a"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_ryu_bsp"]]],
                                      [sym("bsp_p"), sym("ptr"), [sym("i64->ptr"), sym("bsp_a")]],
                                      [sym("bi"), sym("i64"), [sym("shr"), [sym("*"), sym("q"), 2521n], 16n]],
                                      [sym("bq"), sym("i64"), [sym("*"), sym("bi"), 26n]]
                                    ],
                                    [sym("set!"), sym("rem"), [sym("-"), sym("q"), sym("bq")]],
                                    [sym("set!"), sym("blo"), [sym("load"), sym("i64"), sym("bsp_p"), [sym("*"), sym("bi"), 16n]]],
                                    [
                                      sym("set!"),
                                      sym("bhi"),
                                      [sym("load"), sym("i64"), sym("bsp_p"), [sym("+"), [sym("*"), sym("bi"), 16n], 8n]]
                                    ],
                                    [sym("if"), [sym("=="), sym("rem"), 0n], [sym("ret"), sym("blo"), sym("bhi")]],
                                    [
                                      sym("set!"),
                                      sym("delta"),
                                      [
                                        sym("-"),
                                        [sym("shr"), [sym("*"), sym("q"), 1217359n], 19n],
                                        [sym("shr"), [sym("*"), sym("bq"), 1217359n], 19n]
                                      ]
                                    ],
                                    [
                                      sym("let*"),
                                      [
                                        [sym("csp_a"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_ryu_csp"]]],
                                        [
                                          sym("cw"),
                                          sym("i64"),
                                          [
                                            sym("load"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("csp_a")],
                                            [sym("*"), [sym("shr"), sym("q"), 5n], 8n]
                                          ]
                                        ],
                                        [sym("sh"), sym("i64"), [sym("shl"), [sym("and"), sym("q"), 31n], 1n]]
                                      ],
                                      [sym("set!"), sym("corr"), [sym("and"), [sym("shr"), sym("cw"), sym("sh")], 3n]]
                                    ]
                                  ],
                                  [
                                    sym("let*"),
                                    [
                                      [sym("binv_a"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_ryu_binv"]]],
                                      [sym("binv_p"), sym("ptr"), [sym("i64->ptr"), sym("binv_a")]],
                                      [sym("bi"), sym("i64"), [sym("shr"), [sym("*"), [sym("+"), sym("q"), 25n], 2521n], 16n]],
                                      [sym("bq"), sym("i64"), [sym("*"), sym("bi"), 26n]]
                                    ],
                                    [sym("set!"), sym("rem"), [sym("-"), sym("bq"), sym("q")]],
                                    [sym("set!"), sym("blo"), [sym("load"), sym("i64"), sym("binv_p"), [sym("*"), sym("bi"), 16n]]],
                                    [
                                      sym("set!"),
                                      sym("bhi"),
                                      [sym("load"), sym("i64"), sym("binv_p"), [sym("+"), [sym("*"), sym("bi"), 16n], 8n]]
                                    ],
                                    [sym("if"), [sym("=="), sym("rem"), 0n], [sym("ret"), sym("blo"), sym("bhi")]],
                                    [
                                      sym("set!"),
                                      sym("delta"),
                                      [
                                        sym("-"),
                                        [sym("shr"), [sym("*"), sym("bq"), 1217359n], 19n],
                                        [sym("shr"), [sym("*"), sym("q"), 1217359n], 19n]
                                      ]
                                    ],
                                    [sym("if"), [sym("=="), sym("blo"), 0n], [sym("set!"), sym("bhi"), [sym("-"), sym("bhi"), 1n]]],
                                    [sym("set!"), sym("blo"), [sym("-"), sym("blo"), 1n]],
                                    [
                                      sym("let*"),
                                      [
                                        [sym("cinv_a"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_ryu_cinv"]]],
                                        [
                                          sym("cw"),
                                          sym("i64"),
                                          [
                                            sym("load"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("cinv_a")],
                                            [sym("*"), [sym("shr"), sym("q"), 5n], 8n]
                                          ]
                                        ],
                                        [sym("sh"), sym("i64"), [sym("shl"), [sym("and"), sym("q"), 31n], 1n]]
                                      ],
                                      [sym("set!"), sym("corr"), [sym("+"), [sym("and"), [sym("shr"), sym("cw"), sym("sh")], 3n], 1n]]
                                    ]
                                  ]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [sym("p5_p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_ryu_p5"]]]],
                                    [sym("p5"), sym("i64"), [sym("loadx"), sym("i64"), sym("p5_p"), sym("rem"), 8n, 0n]],
                                    [sym("p0_lo"), sym("i64"), [sym("*"), sym("blo"), sym("p5")]],
                                    [sym("p0_hi"), sym("i64"), [sym("umulh"), sym("blo"), sym("p5")]],
                                    [sym("p1_lo"), sym("i64"), [sym("*"), sym("bhi"), sym("p5")]],
                                    [sym("p1_hi"), sym("i64"), [sym("umulh"), sym("bhi"), sym("p5")]],
                                    [sym("mid"), sym("i64"), [sym("+"), sym("p0_hi"), sym("p1_lo")]],
                                    [sym("carry"), sym("i64"), [sym("if"), [sym("u<"), sym("mid"), sym("p0_hi")], 1n, 0n]],
                                    [sym("top"), sym("i64"), [sym("+"), sym("p1_hi"), sym("carry")]],
                                    [sym("sh_inv"), sym("i64"), [sym("-"), 64n, sym("delta")]],
                                    [
                                      sym("r_lo"),
                                      sym("i64"),
                                      [sym("or"), [sym("shr"), sym("p0_lo"), sym("delta")], [sym("shl"), sym("mid"), sym("sh_inv")]]
                                    ],
                                    [
                                      sym("r_hi"),
                                      sym("i64"),
                                      [sym("or"), [sym("shr"), sym("mid"), sym("delta")], [sym("shl"), sym("top"), sym("sh_inv")]]
                                    ],
                                    [sym("f_lo"), sym("i64"), [sym("+"), sym("r_lo"), sym("corr")]],
                                    [
                                      sym("f_hi"),
                                      sym("i64"),
                                      [sym("+"), sym("r_hi"), [sym("if"), [sym("u<"), sym("f_lo"), sym("r_lo")], 1n, 0n]]
                                    ]
                                  ],
                                  [sym("ret"), sym("f_lo"), sym("f_hi")]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_ryu_shorten",
                              [
                                [sym("vr"), sym("i64")],
                                [sym("vp"), sym("i64")],
                                [sym("vm"), sym("i64")],
                                [sym("jf"), sym("i64")],
                                [sym("buf"), sym("ptr")]
                              ],
                              sym("->"),
                              [sym("i64")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("if"),
                                [sym("!="), [sym("and"), sym("jf"), 3072n], 0n],
                                [sym("tailcall"), "rt_ryu_shorten_slow", sym("vr"), sym("vp"), sym("vm"), sym("jf"), sym("buf")]
                              ],
                              [
                                sym("let"),
                                [
                                  [sym("qvp0"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vp"), -3689348814741910323n], 3n]],
                                  [sym("qvm0"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vm"), -3689348814741910323n], 3n]]
                                ],
                                [
                                  sym("if"),
                                  [sym("u<="), sym("qvp0"), sym("qvm0")],
                                  [
                                    sym("tailcall"),
                                    "rt_ryu_emit_digits",
                                    [sym("+"), sym("vr"), [sym("select"), [sym("=="), sym("vr"), sym("vm")], 1n, 0n]],
                                    [sym("sar"), sym("jf"), 16n],
                                    [sym("and"), [sym("shr"), sym("jf"), 8n], 1n],
                                    sym("buf")
                                  ]
                                ],
                                [
                                  sym("let"),
                                  [
                                    [sym("qvp1"), sym("i64"), [sym("shr"), [sym("umulh"), sym("qvp0"), -3689348814741910323n], 3n]],
                                    [sym("qvm1"), sym("i64"), [sym("shr"), [sym("umulh"), sym("qvm0"), -3689348814741910323n], 3n]]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("u<="), sym("qvp1"), sym("qvm1")],
                                    [
                                      sym("let*"),
                                      [
                                        [sym("qvr0"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vr"), -3689348814741910323n], 3n]],
                                        [
                                          sym("ru0"),
                                          sym("i64"),
                                          [sym("select"), [sym("u>="), [sym("-"), sym("vr"), [sym("*"), sym("qvr0"), 10n]], 5n], 1n, 0n]
                                        ]
                                      ],
                                      [
                                        sym("tailcall"),
                                        "rt_ryu_emit_digits",
                                        [sym("+"), sym("qvr0"), [sym("select"), [sym("=="), sym("qvr0"), sym("qvm0")], 1n, sym("ru0")]],
                                        [sym("+"), [sym("sar"), sym("jf"), 16n], 1n],
                                        [sym("and"), [sym("shr"), sym("jf"), 8n], 1n],
                                        sym("buf")
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("let*"),
                                    [
                                      [sym("qvr0"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vr"), -3689348814741910323n], 3n]],
                                      [sym("qvp2"), sym("i64"), [sym("shr"), [sym("umulh"), sym("qvp1"), -3689348814741910323n], 3n]],
                                      [sym("qvm2"), sym("i64"), [sym("shr"), [sym("umulh"), sym("qvm1"), -3689348814741910323n], 3n]]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("u<="), sym("qvp2"), sym("qvm2")],
                                      [
                                        sym("let*"),
                                        [
                                          [sym("qvr1"), sym("i64"), [sym("shr"), [sym("umulh"), sym("qvr0"), -3689348814741910323n], 3n]],
                                          [
                                            sym("ru1"),
                                            sym("i64"),
                                            [sym("select"), [sym("u>="), [sym("-"), sym("qvr0"), [sym("*"), sym("qvr1"), 10n]], 5n], 1n, 0n]
                                          ]
                                        ],
                                        [
                                          sym("tailcall"),
                                          "rt_ryu_emit_digits",
                                          [sym("+"), sym("qvr1"), [sym("select"), [sym("=="), sym("qvr1"), sym("qvm1")], 1n, sym("ru1")]],
                                          [sym("+"), [sym("sar"), sym("jf"), 16n], 2n],
                                          [sym("and"), [sym("shr"), sym("jf"), 8n], 1n],
                                          sym("buf")
                                        ]
                                      ]
                                    ],
                                    [
                                      sym("tailcall"),
                                      "rt_w1n_ryu_shorten_long",
                                      [sym("shr"), [sym("umulh"), sym("qvr0"), -3689348814741910323n], 3n],
                                      sym("qvp1"),
                                      sym("qvm1"),
                                      [sym("+"), sym("jf"), 131072n],
                                      sym("buf")
                                    ]
                                  ]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_ryu_shorten_long",
                              [
                                [sym("vr_in"), sym("i64")],
                                [sym("vp_in"), sym("i64")],
                                [sym("vm_in"), sym("i64")],
                                [sym("jf_in"), sym("i64")],
                                [sym("buf"), sym("ptr")]
                              ],
                              sym("->"),
                              [sym("i64")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [
                                  [sym("vr"), sym("i64"), sym("vr_in")],
                                  [sym("vp"), sym("i64"), sym("vp_in")],
                                  [sym("vm"), sym("i64"), sym("vm_in")],
                                  [sym("jf"), sym("i64"), sym("jf_in")],
                                  [sym("round_up"), sym("i64"), 0n]
                                ],
                                [
                                  sym("while"),
                                  [sym("=="), 1n, 1n],
                                  [
                                    sym("let"),
                                    [
                                      [sym("qvp"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vp"), -6067343680855748867n], 26n]],
                                      [sym("qvm"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vm"), -6067343680855748867n], 26n]]
                                    ],
                                    [sym("if"), [sym("u<="), sym("qvp"), sym("qvm")], [sym("break")]],
                                    [
                                      sym("let"),
                                      [[sym("qvr"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vr"), -6067343680855748867n], 26n]]],
                                      [
                                        sym("set!"),
                                        sym("round_up"),
                                        [
                                          sym("select"),
                                          [sym("u>="), [sym("-"), sym("vr"), [sym("*"), sym("qvr"), 100000000n]], 50000000n],
                                          1n,
                                          0n
                                        ]
                                      ],
                                      [sym("set!"), sym("vr"), sym("qvr")],
                                      [sym("set!"), sym("vp"), sym("qvp")],
                                      [sym("set!"), sym("vm"), sym("qvm")],
                                      [sym("set!"), sym("jf"), [sym("+"), sym("jf"), 524288n]]
                                    ]
                                  ]
                                ],
                                [
                                  sym("let"),
                                  [
                                    [sym("qvp"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vp"), 3777893186295716171n], 11n]],
                                    [sym("qvm"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vm"), 3777893186295716171n], 11n]]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("u>"), sym("qvp"), sym("qvm")],
                                    [
                                      sym("let"),
                                      [[sym("qvr"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vr"), 3777893186295716171n], 11n]]],
                                      [
                                        sym("set!"),
                                        sym("round_up"),
                                        [sym("select"), [sym("u>="), [sym("-"), sym("vr"), [sym("*"), sym("qvr"), 10000n]], 5000n], 1n, 0n]
                                      ],
                                      [sym("set!"), sym("vr"), sym("qvr")],
                                      [sym("set!"), sym("vp"), sym("qvp")],
                                      [sym("set!"), sym("vm"), sym("qvm")],
                                      [sym("set!"), sym("jf"), [sym("+"), sym("jf"), 262144n]]
                                    ]
                                  ]
                                ],
                                [
                                  sym("let"),
                                  [
                                    [
                                      sym("qvp"),
                                      sym("i64"),
                                      [sym("shr"), [sym("umulh"), [sym("shr"), sym("vp"), 2n], 2951479051793528259n], 2n]
                                    ],
                                    [
                                      sym("qvm"),
                                      sym("i64"),
                                      [sym("shr"), [sym("umulh"), [sym("shr"), sym("vm"), 2n], 2951479051793528259n], 2n]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("u>"), sym("qvp"), sym("qvm")],
                                    [
                                      sym("let"),
                                      [
                                        [
                                          sym("qvr"),
                                          sym("i64"),
                                          [sym("shr"), [sym("umulh"), [sym("shr"), sym("vr"), 2n], 2951479051793528259n], 2n]
                                        ]
                                      ],
                                      [
                                        sym("set!"),
                                        sym("round_up"),
                                        [sym("select"), [sym("u>="), [sym("-"), sym("vr"), [sym("*"), sym("qvr"), 100n]], 50n], 1n, 0n]
                                      ],
                                      [sym("set!"), sym("vr"), sym("qvr")],
                                      [sym("set!"), sym("vp"), sym("qvp")],
                                      [sym("set!"), sym("vm"), sym("qvm")],
                                      [sym("set!"), sym("jf"), [sym("+"), sym("jf"), 131072n]]
                                    ]
                                  ]
                                ],
                                [
                                  sym("let"),
                                  [
                                    [sym("qvp"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vp"), -3689348814741910323n], 3n]],
                                    [sym("qvm"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vm"), -3689348814741910323n], 3n]]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("u>"), sym("qvp"), sym("qvm")],
                                    [
                                      sym("let"),
                                      [[sym("qvr"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vr"), -3689348814741910323n], 3n]]],
                                      [
                                        sym("set!"),
                                        sym("round_up"),
                                        [sym("select"), [sym("u>="), [sym("-"), sym("vr"), [sym("*"), sym("qvr"), 10n]], 5n], 1n, 0n]
                                      ],
                                      [sym("set!"), sym("vr"), sym("qvr")],
                                      [sym("set!"), sym("vp"), sym("qvp")],
                                      [sym("set!"), sym("vm"), sym("qvm")],
                                      [sym("set!"), sym("jf"), [sym("+"), sym("jf"), 65536n]]
                                    ]
                                  ]
                                ],
                                [
                                  sym("tailcall"),
                                  "rt_ryu_emit_digits",
                                  [sym("+"), sym("vr"), [sym("select"), [sym("=="), sym("vr"), sym("vm")], 1n, sym("round_up")]],
                                  [sym("sar"), sym("jf"), 16n],
                                  [sym("and"), [sym("shr"), sym("jf"), 8n], 1n],
                                  sym("buf")
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_ryu_shorten_slow",
                              [
                                [sym("vr_in"), sym("i64")],
                                [sym("vp_in"), sym("i64")],
                                [sym("vm_in"), sym("i64")],
                                [sym("jf"), sym("i64")],
                                [sym("buf"), sym("ptr")]
                              ],
                              sym("->"),
                              [sym("i64")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [
                                  [sym("vr"), sym("i64"), sym("vr_in")],
                                  [sym("vp"), sym("i64"), sym("vp_in")],
                                  [sym("vm"), sym("i64"), sym("vm_in")],
                                  [sym("even"), sym("i64"), [sym("and"), [sym("shr"), sym("jf"), 9n], 1n]],
                                  [sym("vr_tz"), sym("i64"), [sym("and"), [sym("shr"), sym("jf"), 10n], 1n]],
                                  [sym("vm_tz"), sym("i64"), [sym("and"), [sym("shr"), sym("jf"), 11n], 1n]],
                                  [sym("removed"), sym("i64"), 0n],
                                  [sym("last_rem"), sym("i64"), 0n],
                                  [sym("m10"), sym("i64"), -3689348814741910323n]
                                ],
                                [
                                  sym("while"),
                                  [sym("=="), 1n, 1n],
                                  [
                                    sym("let"),
                                    [
                                      [sym("qvp"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vp"), -6067343680855748867n], 26n]],
                                      [sym("qvm"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vm"), -6067343680855748867n], 26n]]
                                    ],
                                    [sym("if"), [sym("u<="), sym("qvp"), sym("qvm")], [sym("break")]],
                                    [
                                      sym("let*"),
                                      [
                                        [sym("qvr"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vr"), -6067343680855748867n], 26n]],
                                        [sym("rvr"), sym("i64"), [sym("-"), sym("vr"), [sym("*"), sym("qvr"), 100000000n]]],
                                        [sym("top"), sym("i64"), [sym("udiv"), sym("rvr"), 10000000n]]
                                      ],
                                      [
                                        sym("set!"),
                                        sym("vm_tz"),
                                        [sym("select"), [sym("=="), sym("vm"), [sym("*"), sym("qvm"), 100000000n]], sym("vm_tz"), 0n]
                                      ],
                                      [
                                        sym("set!"),
                                        sym("vr_tz"),
                                        [
                                          sym("select"),
                                          [
                                            sym("and"),
                                            [sym("=="), sym("last_rem"), 0n],
                                            [sym("=="), sym("rvr"), [sym("*"), sym("top"), 10000000n]]
                                          ],
                                          sym("vr_tz"),
                                          0n
                                        ]
                                      ],
                                      [sym("set!"), sym("last_rem"), sym("top")],
                                      [sym("set!"), sym("vr"), sym("qvr")],
                                      [sym("set!"), sym("vp"), sym("qvp")],
                                      [sym("set!"), sym("vm"), sym("qvm")],
                                      [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 8n]]
                                    ]
                                  ]
                                ],
                                [
                                  sym("while"),
                                  [sym("=="), 1n, 1n],
                                  [
                                    sym("let"),
                                    [
                                      [sym("qvp"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vp"), sym("m10")], 3n]],
                                      [sym("qvm"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vm"), sym("m10")], 3n]]
                                    ],
                                    [sym("if"), [sym("u<="), sym("qvp"), sym("qvm")], [sym("break")]],
                                    [
                                      sym("let*"),
                                      [
                                        [sym("vm_rem"), sym("i64"), [sym("-"), sym("vm"), [sym("*"), sym("qvm"), 10n]]],
                                        [sym("qvr"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vr"), sym("m10")], 3n]],
                                        [sym("vr_rem"), sym("i64"), [sym("-"), sym("vr"), [sym("*"), sym("qvr"), 10n]]]
                                      ],
                                      [sym("set!"), sym("vm_tz"), [sym("select"), [sym("=="), sym("vm_rem"), 0n], sym("vm_tz"), 0n]],
                                      [sym("set!"), sym("vr_tz"), [sym("select"), [sym("=="), sym("last_rem"), 0n], sym("vr_tz"), 0n]],
                                      [sym("set!"), sym("last_rem"), sym("vr_rem")],
                                      [sym("set!"), sym("vr"), sym("qvr")],
                                      [sym("set!"), sym("vp"), sym("qvp")],
                                      [sym("set!"), sym("vm"), sym("qvm")],
                                      [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 1n]]
                                    ]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("!="), sym("vm_tz"), 0n],
                                  [
                                    sym("while"),
                                    [sym("=="), 1n, 1n],
                                    [
                                      sym("let*"),
                                      [
                                        [sym("qvm"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vm"), sym("m10")], 3n]],
                                        [sym("vm_rem"), sym("i64"), [sym("-"), sym("vm"), [sym("*"), sym("qvm"), 10n]]]
                                      ],
                                      [sym("if"), [sym("!="), sym("vm_rem"), 0n], [sym("break")]],
                                      [sym("set!"), sym("vr_tz"), [sym("select"), [sym("=="), sym("last_rem"), 0n], sym("vr_tz"), 0n]],
                                      [
                                        sym("let*"),
                                        [
                                          [sym("qvr"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vr"), sym("m10")], 3n]],
                                          [sym("vr_rem"), sym("i64"), [sym("-"), sym("vr"), [sym("*"), sym("qvr"), 10n]]],
                                          [sym("qvp"), sym("i64"), [sym("shr"), [sym("umulh"), sym("vp"), sym("m10")], 3n]]
                                        ],
                                        [sym("set!"), sym("last_rem"), sym("vr_rem")],
                                        [sym("set!"), sym("vr"), sym("qvr")],
                                        [sym("set!"), sym("vp"), sym("qvp")],
                                        [sym("set!"), sym("vm"), sym("qvm")],
                                        [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 1n]]
                                      ]
                                    ]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [
                                    sym("and"),
                                    [sym("!="), sym("vr_tz"), 0n],
                                    [sym("=="), sym("last_rem"), 5n],
                                    [sym("=="), [sym("and"), sym("vr"), 1n], 0n]
                                  ],
                                  [sym("set!"), sym("last_rem"), 4n]
                                ],
                                [
                                  sym("if"),
                                  [
                                    sym("or"),
                                    [
                                      sym("and"),
                                      [sym("=="), sym("vr"), sym("vm")],
                                      [sym("or"), [sym("=="), sym("even"), 0n], [sym("=="), sym("vm_tz"), 0n]]
                                    ],
                                    [sym("u>="), sym("last_rem"), 5n]
                                  ],
                                  [sym("set!"), sym("vr"), [sym("+"), sym("vr"), 1n]]
                                ],
                                [
                                  sym("tailcall"),
                                  "rt_ryu_emit_digits",
                                  sym("vr"),
                                  [sym("+"), [sym("sar"), sym("jf"), 16n], sym("removed")],
                                  [sym("and"), [sym("shr"), sym("jf"), 8n], 1n],
                                  sym("buf")
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_f64_to_str_raw",
                              [[sym("f"), sym("f64")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let*"),
                                [
                                  [sym("bits"), sym("i64"), [sym("f64->bits"), sym("f")]],
                                  [sym("sign"), sym("i64"), [sym("shr"), sym("bits"), 63n]],
                                  [sym("abs_bits"), sym("i64"), [sym("and"), sym("bits"), 9223372036854775807n]]
                                ],
                                [
                                  sym("if"),
                                  [sym("u>="), [sym("-"), sym("abs_bits"), 1n], 9218868437227405311n],
                                  [sym("tailcall"), "rt_w1n_f64_str_special", sym("abs_bits"), sym("sign")]
                                ],
                                [
                                  sym("let*"),
                                  [[sym("cur"), sym("i64"), [sym("hp-get")]], [sym("chk"), sym("i64"), [sym("+"), sym("cur"), 48n]]],
                                  [
                                    sym("if"),
                                    [sym("and"), [sym("u>="), sym("chk"), sym("cur")], [sym("u<="), sym("chk"), [sym("hl-get")]]],
                                    [
                                      sym("let*"),
                                      [
                                        [
                                          sym("len"),
                                          sym("i64"),
                                          [
                                            sym("call"),
                                            "rt_ryu_format",
                                            sym("abs_bits"),
                                            sym("sign"),
                                            [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]]
                                          ]
                                        ],
                                        [sym("totb"), sym("i64"), [sym("and"), [sym("+"), sym("len"), 24n], -8n]],
                                        [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]
                                      ],
                                      [sym("hp-set"), [sym("+"), sym("cur"), sym("totb")]],
                                      [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 16n]],
                                      [sym("store"), sym("i64"), sym("pp"), 8n, sym("len")],
                                      [sym("store"), sym("i64"), sym("pp"), [sym("+"), 16n, sym("len")], 0n],
                                      [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
                                    ]
                                  ]
                                ],
                                [sym("tailcall"), "rt_w1n_f64_str_slow", sym("abs_bits"), sym("sign")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_f64_str_special",
                              [[sym("abs_bits"), sym("i64")], [sym("sign"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("if"),
                                [sym("u>"), sym("abs_bits"), 9218868437227405312n],
                                [sym("ret"), [sym("data"), "rt_d_nan"]]
                              ],
                              [
                                sym("if"),
                                [sym("=="), sym("abs_bits"), 9218868437227405312n],
                                [
                                  sym("ret"),
                                  [sym("if"), [sym("!="), sym("sign"), 0n], [sym("data"), "rt_d_neg_inf"], [sym("data"), "rt_d_inf"]]
                                ]
                              ],
                              [
                                sym("ret"),
                                [
                                  sym("if"),
                                  [sym("!="), sym("sign"), 0n],
                                  [sym("data"), "rt_d_neg_zero"],
                                  [sym("data"), "rt_d_pos_zero"]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_f64_str_slow",
                              [[sym("abs_bits"), sym("i64")], [sym("sign"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("let*"),
                                [
                                  [sym("buf"), sym("ptr"), [sym("ptr+"), [sym("alloca"), 48n], 8n]],
                                  [sym("buf_i"), sym("i64"), [sym("ptr->i64"), sym("buf")]],
                                  [sym("len"), sym("i64"), [sym("call"), "rt_ryu_format", sym("abs_bits"), sym("sign"), sym("buf")]],
                                  [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("len")]],
                                  [sym("src"), sym("ptr"), [sym("i64->ptr"), sym("buf_i")]]
                                ],
                                [
                                  sym("memcpy"),
                                  [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 14n]],
                                  sym("src"),
                                  sym("len")
                                ],
                                [sym("ret"), sym("out")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_b_f64_to_str",
                              [[sym("x"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let*"),
                                [
                                  [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                                  [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("tg"), 5n],
                                  [
                                    sym("let"),
                                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]]],
                                    [
                                      sym("if"),
                                      [sym("=="), [sym("and"), [sym("load"), sym("i64"), sym("p"), 0n], 248n], 216n],
                                      [sym("tailcall"), "rt_f64_to_str_raw", [sym("load"), sym("f64"), sym("p"), 8n]]
                                    ],
                                    [sym("tailcall"), "rt_w1n_fmt_bad"]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("tg"), 0n],
                                  [sym("tailcall"), "rt_f64_to_str_raw", [sym("i64->f64"), [sym("sar"), sym("w"), 3n]]]
                                ],
                                [sym("if"), [sym("=="), sym("tg"), 6n], [sym("tailcall"), "rt_w1n_f64_str_big", sym("x")]],
                                [sym("tailcall"), "rt_w1n_fmt_bad"]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_f64_str_big",
                              [[sym("x"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("tailcall"), "rt_f64_to_str_raw", [sym("call"), "rt_f64_unbox", sym("x")]]
                            ],
                            [
                              sym("routine"),
                              "rt_el_core",
                              [[sym("w0"), sym("i64")], [sym("q"), sym("i64")]],
                              sym("->"),
                              [sym("i64")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let*"),
                                [
                                  [sym("lz"), sym("i64"), [sym("clz"), sym("w0")]],
                                  [sym("w"), sym("i64"), [sym("shl"), sym("w0"), sym("lz")]],
                                  [sym("exp2_base"), sym("i64"), 0n],
                                  [sym("elo"), sym("i64"), 0n],
                                  [sym("ehi"), sym("i64"), 0n]
                                ],
                                [
                                  sym("if"),
                                  [sym(">="), sym("q"), 0n],
                                  [
                                    sym("let"),
                                    [[sym("k"), sym("i64"), [sym("+"), [sym("shr"), [sym("*"), sym("q"), 1217359n], 19n], 1n]]],
                                    [
                                      sym("set!"),
                                      sym("exp2_base"),
                                      [sym("+"), [sym("-"), [sym("+"), sym("k"), sym("q")], sym("lz")], 10n]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("u<"), sym("q"), 64n],
                                      [
                                        sym("let"),
                                        [
                                          [
                                            sym("ep"),
                                            sym("ptr"),
                                            [
                                              sym("i64->ptr"),
                                              [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_pos"]], [sym("shl"), sym("q"), 4n]]
                                            ]
                                          ]
                                        ],
                                        [sym("set!"), sym("elo"), [sym("load"), sym("i64"), sym("ep"), 0n]],
                                        [sym("set!"), sym("ehi"), [sym("load"), sym("i64"), sym("ep"), 8n]]
                                      ],
                                      [
                                        sym("let-mv"),
                                        [[sym("rlo"), sym("i64")], [sym("rhi"), sym("i64")]],
                                        [sym("call"), "rt_w1n_ryu_ent_cold", sym("q"), 0n],
                                        [sym("set!"), sym("elo"), sym("rlo")],
                                        [sym("set!"), sym("ehi"), sym("rhi")]
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("let*"),
                                    [
                                      [sym("ae"), sym("i64"), [sym("-"), 0n, sym("q")]],
                                      [sym("k"), sym("i64"), [sym("+"), [sym("shr"), [sym("*"), sym("ae"), 1217359n], 19n], 1n]]
                                    ],
                                    [
                                      sym("set!"),
                                      sym("exp2_base"),
                                      [sym("-"), [sym("-"), [sym("-"), 11n, sym("lz")], sym("ae")], sym("k")]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("u<"), sym("ae"), 64n],
                                      [
                                        sym("let"),
                                        [
                                          [
                                            sym("ep"),
                                            sym("ptr"),
                                            [
                                              sym("i64->ptr"),
                                              [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_inv"]], [sym("shl"), sym("ae"), 4n]]
                                            ]
                                          ]
                                        ],
                                        [sym("set!"), sym("elo"), [sym("load"), sym("i64"), sym("ep"), 0n]],
                                        [sym("set!"), sym("ehi"), [sym("load"), sym("i64"), sym("ep"), 8n]]
                                      ],
                                      [
                                        sym("let-mv"),
                                        [[sym("rlo"), sym("i64")], [sym("rhi"), sym("i64")]],
                                        [sym("call"), "rt_w1n_ryu_ent_cold", sym("ae"), 1n],
                                        [sym("set!"), sym("elo"), sym("rlo")],
                                        [sym("set!"), sym("ehi"), sym("rhi")]
                                      ]
                                    ]
                                  ]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [sym("hi_w"), sym("i64"), [sym("or"), [sym("shl"), sym("ehi"), 3n], [sym("shr"), sym("elo"), 61n]]],
                                    [sym("lo_w"), sym("i64"), [sym("shl"), sym("elo"), 3n]],
                                    [sym("p0_hi"), sym("i64"), [sym("umulh"), sym("w"), sym("lo_w")]],
                                    [sym("p1_lo"), sym("i64"), [sym("*"), sym("w"), sym("hi_w")]],
                                    [sym("p1_hi"), sym("i64"), [sym("umulh"), sym("w"), sym("hi_w")]],
                                    [sym("mid_sum"), sym("i64"), [sym("+"), sym("p1_lo"), sym("p0_hi")]],
                                    [sym("carry"), sym("i64"), [sym("select"), [sym("u<"), sym("mid_sum"), sym("p1_lo")], 1n, 0n]],
                                    [sym("upper"), sym("i64"), [sym("+"), sym("p1_hi"), sym("carry")]],
                                    [sym("u_low9"), sym("i64"), [sym("and"), sym("upper"), 511n]]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("and"), [sym("=="), sym("u_low9"), 511n], [sym("u>="), sym("mid_sum"), -16n]],
                                    [sym("ret"), -1n]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("and"), [sym("=="), sym("u_low9"), 0n], [sym("u<"), sym("mid_sum"), 16n]],
                                    [sym("ret"), -1n]
                                  ],
                                  [
                                    sym("let*"),
                                    [
                                      [sym("msb"), sym("i64"), [sym("shr"), sym("upper"), 63n]],
                                      [sym("bexp"), sym("i64"), [sym("+"), [sym("+"), sym("exp2_base"), sym("msb")], 1075n]]
                                    ],
                                    [sym("if"), [sym("<="), sym("bexp"), 0n], [sym("ret"), -1n]],
                                    [
                                      sym("let*"),
                                      [
                                        [sym("mant"), sym("i64"), [sym("shr"), sym("upper"), [sym("+"), 9n, sym("msb")]]],
                                        [sym("half_bit"), sym("i64"), [sym("and"), sym("mant"), 1n]]
                                      ],
                                      [sym("set!"), sym("mant"), [sym("shr"), [sym("+"), sym("mant"), sym("half_bit")], 1n]],
                                      [
                                        sym("if"),
                                        [sym("!="), [sym("shr"), sym("mant"), 53n], 0n],
                                        [
                                          sym("progn"),
                                          [sym("set!"), sym("mant"), [sym("shr"), sym("mant"), 1n]],
                                          [sym("set!"), sym("bexp"), [sym("+"), sym("bexp"), 1n]]
                                        ]
                                      ],
                                      [sym("if"), [sym(">="), sym("bexp"), 2047n], [sym("ret"), 9218868437227405312n]],
                                      [
                                        sym("ret"),
                                        [sym("or"), [sym("shl"), sym("bexp"), 52n], [sym("and"), sym("mant"), 4503599627370495n]]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_el_scan",
                              [[sym("s"), sym("val")]],
                              sym("->"),
                              [sym("i64")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let*"),
                                [
                                  [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]],
                                  [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8n]],
                                  [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("os"), 16n]]],
                                  [sym("i"), sym("i64"), 0n],
                                  [sym("neg"), sym("i64"), 0n]
                                ],
                                [
                                  sym("while"),
                                  [sym("<"), sym("i"), sym("slen")],
                                  [
                                    sym("let"),
                                    [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]]],
                                    [
                                      sym("if"),
                                      [
                                        sym("or"),
                                        [sym("=="), sym("c"), 32n],
                                        [sym("=="), sym("c"), 10n],
                                        [sym("=="), sym("c"), 9n],
                                        [sym("=="), sym("c"), 13n]
                                      ],
                                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                                      [sym("break")]
                                    ]
                                  ]
                                ],
                                [sym("if"), [sym(">="), sym("i"), sym("slen")], [sym("ret"), -1n]],
                                [
                                  sym("let"),
                                  [[sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]]],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("c0"), 45n],
                                    [sym("progn"), [sym("set!"), sym("neg"), 1n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]],
                                    [sym("if"), [sym("=="), sym("c0"), 43n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]]
                                  ]
                                ],
                                [
                                  sym("let"),
                                  [
                                    [sym("w"), sym("i64"), 0n],
                                    [sym("nd"), sym("i64"), 0n],
                                    [sym("exp_adj"), sym("i64"), 0n],
                                    [sym("trunc_f"), sym("i64"), 0n]
                                  ],
                                  [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("slen")],
                                    [
                                      sym("let"),
                                      [
                                        [
                                          sym("d"),
                                          sym("i64"),
                                          [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 48n]
                                        ]
                                      ],
                                      [sym("if"), [sym("or"), [sym("<"), sym("d"), 0n], [sym(">"), sym("d"), 9n]], [sym("break")]],
                                      [
                                        sym("if"),
                                        [sym("or"), [sym("!="), sym("nd"), 0n], [sym("!="), sym("d"), 0n]],
                                        [
                                          sym("if"),
                                          [sym("<"), sym("nd"), 19n],
                                          [
                                            sym("progn"),
                                            [sym("set!"), sym("w"), [sym("+"), [sym("*"), sym("w"), 10n], sym("d")]],
                                            [sym("set!"), sym("nd"), [sym("+"), sym("nd"), 1n]]
                                          ],
                                          [
                                            sym("progn"),
                                            [sym("set!"), sym("exp_adj"), [sym("+"), sym("exp_adj"), 1n]],
                                            [sym("if"), [sym("!="), sym("d"), 0n], [sym("set!"), sym("trunc_f"), 1n]]
                                          ]
                                        ]
                                      ],
                                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [
                                      sym("and"),
                                      [sym("<"), sym("i"), sym("slen")],
                                      [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 46n]
                                    ],
                                    [
                                      sym("progn"),
                                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                                      [
                                        sym("while"),
                                        [sym("<"), sym("i"), sym("slen")],
                                        [
                                          sym("let"),
                                          [
                                            [
                                              sym("d"),
                                              sym("i64"),
                                              [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 48n]
                                            ]
                                          ],
                                          [sym("if"), [sym("or"), [sym("<"), sym("d"), 0n], [sym(">"), sym("d"), 9n]], [sym("break")]],
                                          [
                                            sym("if"),
                                            [sym("or"), [sym("!="), sym("nd"), 0n], [sym("!="), sym("d"), 0n]],
                                            [
                                              sym("if"),
                                              [sym("<"), sym("nd"), 19n],
                                              [
                                                sym("progn"),
                                                [sym("set!"), sym("w"), [sym("+"), [sym("*"), sym("w"), 10n], sym("d")]],
                                                [sym("set!"), sym("nd"), [sym("+"), sym("nd"), 1n]],
                                                [sym("set!"), sym("exp_adj"), [sym("-"), sym("exp_adj"), 1n]]
                                              ],
                                              [sym("if"), [sym("!="), sym("d"), 0n], [sym("set!"), sym("trunc_f"), 1n]]
                                            ],
                                            [sym("set!"), sym("exp_adj"), [sym("-"), sym("exp_adj"), 1n]]
                                          ],
                                          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("let"),
                                    [
                                      [
                                        sym("e_val"),
                                        sym("i64"),
                                        [sym("call"), "rt_w1n_scan_dec_exp", [sym("+"), sym("os"), 16n], sym("slen"), sym("i")]
                                      ]
                                    ],
                                    [
                                      sym("let"),
                                      [[sym("q"), sym("i64"), [sym("+"), sym("exp_adj"), sym("e_val")]]],
                                      [sym("if"), [sym("=="), sym("w"), 0n], [sym("ret"), -1n]],
                                      [
                                        sym("if"),
                                        [sym(">"), sym("q"), 308n],
                                        [
                                          sym("ret"),
                                          [
                                            sym("if"),
                                            [sym("!="), sym("neg"), 0n],
                                            [sym("xor"), 9218868437227405312n, -9223372036854775808n],
                                            9218868437227405312n
                                          ]
                                        ]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("<"), sym("q"), -342n],
                                        [sym("ret"), [sym("if"), [sym("!="), sym("neg"), 0n], -9223372036854775808n, 0n]]
                                      ],
                                      [
                                        sym("let"),
                                        [[sym("res"), sym("i64"), [sym("call"), "rt_el_core", sym("w"), sym("q")]]],
                                        [sym("if"), [sym("=="), sym("res"), -1n], [sym("ret"), -1n]],
                                        [
                                          sym("if"),
                                          [sym("!="), sym("trunc_f"), 0n],
                                          [
                                            sym("let"),
                                            [[sym("res2"), sym("i64"), [sym("call"), "rt_el_core", [sym("+"), sym("w"), 1n], sym("q")]]],
                                            [sym("if"), [sym("!="), sym("res"), sym("res2")], [sym("ret"), -1n]]
                                          ]
                                        ],
                                        [
                                          sym("if"),
                                          [sym("!="), sym("neg"), 0n],
                                          [sym("set!"), sym("res"), [sym("xor"), sym("res"), -9223372036854775808n]]
                                        ],
                                        [sym("ret"), sym("res")]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_big_bitlen",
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
                                    [sym("if"), [sym("<="), sym("v"), 0n], [sym("ret"), 0n]],
                                    [sym("ret"), [sym("-"), 64n, [sym("clz"), sym("v")]]]
                                  ]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [sym("obj"), sym("i64"), [sym("-"), sym("w"), 6n]],
                                    [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]],
                                    [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("obj"), 24n]]]
                                  ],
                                  [
                                    sym("while"),
                                    [sym(">"), sym("nl"), 0n],
                                    [
                                      sym("let"),
                                      [
                                        [
                                          sym("top"),
                                          sym("i64"),
                                          [
                                            sym("zext"),
                                            sym("i64"),
                                            [sym("load"), sym("i32"), sym("lp"), [sym("*"), [sym("-"), sym("nl"), 1n], 4n]]
                                          ]
                                        ]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("!="), sym("top"), 0n],
                                        [
                                          sym("ret"),
                                          [sym("+"), [sym("shl"), [sym("-"), sym("nl"), 1n], 5n], [sym("-"), 64n, [sym("clz"), sym("top")]]]
                                        ],
                                        [sym("set!"), sym("nl"), [sym("-"), sym("nl"), 1n]]
                                      ]
                                    ]
                                  ],
                                  [sym("ret"), 0n]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_big_shl",
                              [[sym("x"), sym("val")], [sym("shift"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("shift"), 0n], [sym("=="), [sym("val->i64"), sym("x")], 0n]],
                                [sym("ret"), sym("x")]
                              ],
                              [
                                sym("let*"),
                                [
                                  [sym("bx"), sym("val"), [sym("call"), "rt_to_big", sym("x")]],
                                  [sym("ob0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bx")], 6n]],
                                  [sym("nx"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 16n]],
                                  [sym("sx"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 8n]],
                                  [sym("ws"), sym("i64"), [sym("shr"), sym("shift"), 5n]],
                                  [sym("bs"), sym("i64"), [sym("and"), sym("shift"), 31n]],
                                  [sym("out_n"), sym("i64"), [sym("+"), sym("nx"), [sym("+"), sym("ws"), 1n]]],
                                  [sym("out"), sym("val"), [sym("call"), "rt_alloc_big", sym("out_n"), sym("sx")]],
                                  [
                                    sym("lx"),
                                    sym("ptr"),
                                    [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bx")], 6n], 24n]]
                                  ],
                                  [
                                    sym("lo"),
                                    sym("ptr"),
                                    [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 6n], 24n]]
                                  ],
                                  [sym("i"), sym("i64"), 0n],
                                  [sym("carry"), sym("i64"), 0n]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("bs"), 0n],
                                  [
                                    sym("while"),
                                    [sym("u<"), sym("i"), sym("nx")],
                                    [
                                      sym("store"),
                                      sym("i32"),
                                      sym("lo"),
                                      [sym("*"), [sym("+"), sym("i"), sym("ws")], 4n],
                                      [sym("load"), sym("i32"), sym("lx"), [sym("*"), sym("i"), 4n]]
                                    ],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                  ],
                                  [
                                    sym("progn"),
                                    [
                                      sym("while"),
                                      [sym("u<"), sym("i"), sym("nx")],
                                      [
                                        sym("let*"),
                                        [
                                          [
                                            sym("v"),
                                            sym("i64"),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lx"), [sym("*"), sym("i"), 4n]]]
                                          ],
                                          [sym("nv"), sym("i64"), [sym("or"), [sym("shl"), sym("v"), sym("bs")], sym("carry")]]
                                        ],
                                        [
                                          sym("store"),
                                          sym("i32"),
                                          sym("lo"),
                                          [sym("*"), [sym("+"), sym("i"), sym("ws")], 4n],
                                          [sym("trunc"), sym("i32"), sym("nv")]
                                        ],
                                        [sym("set!"), sym("carry"), [sym("shr"), sym("v"), [sym("-"), 32n, sym("bs")]]],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                      ]
                                    ],
                                    [
                                      sym("store"),
                                      sym("i32"),
                                      sym("lo"),
                                      [sym("*"), [sym("+"), sym("nx"), sym("ws")], 4n],
                                      [sym("trunc"), sym("i32"), sym("carry")]
                                    ]
                                  ]
                                ],
                                [sym("tailcall"), "rt_big_norm", sym("out")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_big_pow",
                              [[sym("base"), sym("i64")], [sym("exp"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("let"),
                                [
                                  [sym("acc"), sym("val"), [sym("i64->val"), 8n]],
                                  [sym("b"), sym("val"), [sym("i64->val"), [sym("shl"), sym("base"), 3n]]],
                                  [sym("n"), sym("i64"), sym("exp")]
                                ],
                                [
                                  sym("while"),
                                  [sym(">"), sym("n"), 0n],
                                  [sym("call-void"), "rt_w1n_sb_charge", 1n],
                                  [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("n"), 1n], 0n],
                                    [sym("set!"), sym("acc"), [sym("call"), "rt_mul2", sym("acc"), sym("b")]]
                                  ],
                                  [sym("set!"), sym("n"), [sym("shr"), sym("n"), 1n]],
                                  [
                                    sym("if"),
                                    [sym(">"), sym("n"), 0n],
                                    [sym("set!"), sym("b"), [sym("call"), "rt_mul2", sym("b"), sym("b")]]
                                  ]
                                ],
                                [sym("ret"), sym("acc")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_f64_ldexp",
                              [[sym("x_in"), sym("f64")], [sym("k_in"), sym("i64")]],
                              sym("->"),
                              [sym("f64")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [
                                  [sym("x"), sym("f64"), sym("x_in")],
                                  [sym("k"), sym("i64"), sym("k_in")],
                                  [sym("two64"), sym("f64"), [sym("bits->f64"), 4895412794951729152n]],
                                  [sym("two"), sym("f64"), [sym("bits->f64"), 4611686018427387904n]]
                                ],
                                [
                                  sym("while"),
                                  [sym(">="), sym("k"), 64n],
                                  [sym("set!"), sym("x"), [sym("fdiv"), sym("x"), sym("two64")]],
                                  [sym("set!"), sym("k"), [sym("-"), sym("k"), 64n]]
                                ],
                                [
                                  sym("while"),
                                  [sym(">="), sym("k"), 1n],
                                  [sym("set!"), sym("x"), [sym("fdiv"), sym("x"), sym("two")]],
                                  [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
                                ],
                                [
                                  sym("while"),
                                  [sym("<="), sym("k"), -64n],
                                  [sym("set!"), sym("x"), [sym("fmul"), sym("x"), sym("two64")]],
                                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 64n]]
                                ],
                                [
                                  sym("while"),
                                  [sym("<="), sym("k"), -1n],
                                  [sym("set!"), sym("x"), [sym("fmul"), sym("x"), sym("two")]],
                                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                                ],
                                [sym("ret"), sym("x")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_f64_parse_exact",
                              [[sym("s"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [
                                sym("let*"),
                                [
                                  [sym("os0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]],
                                  [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os0")], 8n]],
                                  [sym("sp0"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("os0"), 16n]]],
                                  [sym("i"), sym("i64"), 0n],
                                  [sym("neg"), sym("i64"), 0n]
                                ],
                                [
                                  sym("while"),
                                  [sym("<"), sym("i"), sym("slen")],
                                  [
                                    sym("let"),
                                    [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("i")]]]],
                                    [
                                      sym("if"),
                                      [
                                        sym("or"),
                                        [sym("=="), sym("c"), 32n],
                                        [sym("=="), sym("c"), 10n],
                                        [sym("=="), sym("c"), 9n],
                                        [sym("=="), sym("c"), 13n]
                                      ],
                                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                                      [sym("break")]
                                    ]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("<"), sym("i"), sym("slen")],
                                  [
                                    sym("let"),
                                    [[sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("i")]]]],
                                    [
                                      sym("if"),
                                      [sym("=="), sym("c0"), 45n],
                                      [sym("progn"), [sym("set!"), sym("neg"), 1n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]],
                                      [sym("if"), [sym("=="), sym("c0"), 43n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]]
                                    ]
                                  ]
                                ],
                                [
                                  sym("let"),
                                  [
                                    [sym("sig"), sym("i64"), 0n],
                                    [sym("frac_len"), sym("i64"), 0n],
                                    [sym("saw_nz"), sym("i64"), 0n],
                                    [sym("saw_digit"), sym("i64"), 0n],
                                    [sym("sticky_800"), sym("i64"), 0n],
                                    [sym("j"), sym("i64"), sym("i")]
                                  ],
                                  [
                                    sym("while"),
                                    [sym("<"), sym("j"), sym("slen")],
                                    [
                                      sym("let"),
                                      [
                                        [
                                          sym("d"),
                                          sym("i64"),
                                          [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("j")]], 48n]
                                        ]
                                      ],
                                      [sym("if"), [sym("or"), [sym("<"), sym("d"), 0n], [sym(">"), sym("d"), 9n]], [sym("break")]],
                                      [sym("set!"), sym("saw_digit"), 1n],
                                      [
                                        sym("if"),
                                        [sym("or"), [sym("!="), sym("saw_nz"), 0n], [sym("!="), sym("d"), 0n]],
                                        [
                                          sym("progn"),
                                          [sym("set!"), sym("saw_nz"), 1n],
                                          [
                                            sym("if"),
                                            [sym(">="), sym("sig"), 800n],
                                            [sym("if"), [sym("!="), sym("d"), 0n], [sym("set!"), sym("sticky_800"), 1n]]
                                          ],
                                          [sym("set!"), sym("sig"), [sym("+"), sym("sig"), 1n]]
                                        ]
                                      ],
                                      [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [
                                      sym("and"),
                                      [sym("<"), sym("j"), sym("slen")],
                                      [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("j")]], 46n]
                                    ],
                                    [
                                      sym("progn"),
                                      [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]],
                                      [
                                        sym("while"),
                                        [sym("<"), sym("j"), sym("slen")],
                                        [
                                          sym("let"),
                                          [
                                            [
                                              sym("d"),
                                              sym("i64"),
                                              [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("j")]], 48n]
                                            ]
                                          ],
                                          [sym("if"), [sym("or"), [sym("<"), sym("d"), 0n], [sym(">"), sym("d"), 9n]], [sym("break")]],
                                          [sym("set!"), sym("saw_digit"), 1n],
                                          [sym("set!"), sym("frac_len"), [sym("+"), sym("frac_len"), 1n]],
                                          [
                                            sym("if"),
                                            [sym("or"), [sym("!="), sym("saw_nz"), 0n], [sym("!="), sym("d"), 0n]],
                                            [
                                              sym("progn"),
                                              [sym("set!"), sym("saw_nz"), 1n],
                                              [
                                                sym("if"),
                                                [sym(">="), sym("sig"), 800n],
                                                [sym("if"), [sym("!="), sym("d"), 0n], [sym("set!"), sym("sticky_800"), 1n]]
                                              ],
                                              [sym("set!"), sym("sig"), [sym("+"), sym("sig"), 1n]]
                                            ]
                                          ],
                                          [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("let"),
                                    [
                                      [
                                        sym("e_val"),
                                        sym("i64"),
                                        [sym("call"), "rt_w1n_scan_dec_exp", [sym("+"), sym("os0"), 16n], sym("slen"), sym("j")]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("=="), sym("saw_nz"), 0n],
                                      [
                                        sym("let"),
                                        [
                                          [
                                            sym("z_neg"),
                                            sym("i64"),
                                            [sym("if"), [sym("and"), [sym("!="), sym("neg"), 0n], [sym("!="), sym("saw_digit"), 0n]], 1n, 0n]
                                          ]
                                        ],
                                        [
                                          sym("tailcall"),
                                          "rt_f64_box",
                                          [sym("bits->f64"), [sym("if"), [sym("!="), sym("z_neg"), 0n], -9223372036854775808n, 0n]]
                                        ]
                                      ]
                                    ],
                                    [
                                      sym("let*"),
                                      [
                                        [sym("keep_sig"), sym("i64"), [sym("if"), [sym(">"), sym("sig"), 800n], 801n, sym("sig")]],
                                        [sym("e"), sym("i64"), [sym("-"), sym("e_val"), sym("frac_len")]],
                                        [
                                          sym("e_adj"),
                                          sym("i64"),
                                          [
                                            sym("if"),
                                            [sym(">"), sym("sig"), 800n],
                                            [sym("+"), sym("e"), [sym("-"), sym("sig"), 801n]],
                                            sym("e")
                                          ]
                                        ]
                                      ],
                                      [
                                        sym("if"),
                                        [sym(">="), [sym("+"), [sym("-"), sym("keep_sig"), 1n], sym("e_adj")], 309n],
                                        [
                                          sym("tailcall"),
                                          "rt_f64_box",
                                          [
                                            sym("bits->f64"),
                                            [
                                              sym("if"),
                                              [sym("!="), sym("neg"), 0n],
                                              [sym("xor"), 9218868437227405312n, -9223372036854775808n],
                                              9218868437227405312n
                                            ]
                                          ]
                                        ]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("<="), [sym("+"), sym("keep_sig"), sym("e_adj")], -326n],
                                        [
                                          sym("tailcall"),
                                          "rt_f64_box",
                                          [sym("bits->f64"), [sym("if"), [sym("!="), sym("neg"), 0n], -9223372036854775808n, 0n]]
                                        ]
                                      ],
                                      [
                                        sym("let*"),
                                        [
                                          [sym("digbuf"), sym("val"), [sym("call"), "rt_str_alloc", sym("keep_sig")]],
                                          [
                                            sym("sp"),
                                            sym("ptr"),
                                            [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n]]
                                          ],
                                          [
                                            sym("dp"),
                                            sym("ptr"),
                                            [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("digbuf")], 2n], 16n]]
                                          ],
                                          [sym("k"), sym("i64"), sym("i")],
                                          [sym("wp"), sym("i64"), 0n],
                                          [sym("nz2"), sym("i64"), 0n],
                                          [sym("max_fill"), sym("i64"), [sym("if"), [sym(">"), sym("sig"), 800n], 800n, sym("sig")]]
                                        ],
                                        [
                                          sym("while"),
                                          [sym("and"), [sym("<"), sym("k"), sym("slen")], [sym("<"), sym("wp"), sym("max_fill")]],
                                          [
                                            sym("let"),
                                            [
                                              [
                                                sym("d"),
                                                sym("i64"),
                                                [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("k")]], 48n]
                                              ]
                                            ],
                                            [sym("if"), [sym("or"), [sym("<"), sym("d"), 0n], [sym(">"), sym("d"), 9n]], [sym("break")]],
                                            [
                                              sym("if"),
                                              [sym("or"), [sym("!="), sym("nz2"), 0n], [sym("!="), sym("d"), 0n]],
                                              [
                                                sym("progn"),
                                                [sym("set!"), sym("nz2"), 1n],
                                                [
                                                  sym("store"),
                                                  sym("i8"),
                                                  sym("dp"),
                                                  sym("wp"),
                                                  [sym("trunc"), sym("i8"), [sym("+"), sym("d"), 48n]]
                                                ],
                                                [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1n]]
                                              ]
                                            ],
                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                                          ]
                                        ],
                                        [
                                          sym("if"),
                                          [
                                            sym("and"),
                                            [sym("<"), sym("k"), sym("slen")],
                                            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("k")]], 46n],
                                            [sym("<"), sym("wp"), sym("max_fill")]
                                          ],
                                          [
                                            sym("progn"),
                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]],
                                            [
                                              sym("while"),
                                              [sym("and"), [sym("<"), sym("k"), sym("slen")], [sym("<"), sym("wp"), sym("max_fill")]],
                                              [
                                                sym("let"),
                                                [
                                                  [
                                                    sym("d"),
                                                    sym("i64"),
                                                    [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("k")]], 48n]
                                                  ]
                                                ],
                                                [sym("if"), [sym("or"), [sym("<"), sym("d"), 0n], [sym(">"), sym("d"), 9n]], [sym("break")]],
                                                [
                                                  sym("if"),
                                                  [sym("or"), [sym("!="), sym("nz2"), 0n], [sym("!="), sym("d"), 0n]],
                                                  [
                                                    sym("progn"),
                                                    [sym("set!"), sym("nz2"), 1n],
                                                    [
                                                      sym("store"),
                                                      sym("i8"),
                                                      sym("dp"),
                                                      sym("wp"),
                                                      [sym("trunc"), sym("i8"), [sym("+"), sym("d"), 48n]]
                                                    ],
                                                    [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1n]]
                                                  ]
                                                ],
                                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                                              ]
                                            ]
                                          ]
                                        ],
                                        [
                                          sym("if"),
                                          [sym(">"), sym("sig"), 800n],
                                          [
                                            sym("store"),
                                            sym("i8"),
                                            sym("dp"),
                                            800n,
                                            [sym("trunc"), sym("i8"), [sym("if"), [sym("!="), sym("sticky_800"), 0n], 49n, 48n]]
                                          ]
                                        ],
                                        [
                                          sym("let*"),
                                          [
                                            [sym("dval"), sym("val"), [sym("call"), "rt_b_string_to_number", sym("digbuf")]],
                                            [sym("num"), sym("val"), sym("dval")],
                                            [sym("den"), sym("val"), [sym("i64->val"), 8n]]
                                          ],
                                          [
                                            sym("if"),
                                            [sym(">="), sym("e_adj"), 0n],
                                            [
                                              sym("let"),
                                              [[sym("p10"), sym("val"), [sym("call"), "rt_big_pow", 10n, sym("e_adj")]]],
                                              [sym("set!"), sym("num"), [sym("call"), "rt_mul2", sym("dval"), sym("p10")]]
                                            ],
                                            [sym("set!"), sym("den"), [sym("call"), "rt_big_pow", 10n, [sym("-"), 0n, sym("e_adj")]]]
                                          ],
                                          [
                                            sym("let*"),
                                            [
                                              [sym("bl_n"), sym("i64"), [sym("call"), "rt_big_bitlen", sym("num")]],
                                              [sym("bl_d"), sym("i64"), [sym("call"), "rt_big_bitlen", sym("den")]],
                                              [sym("k0"), sym("i64"), [sym("-"), 52n, [sym("-"), sym("bl_n"), sym("bl_d")]]],
                                              [sym("nn"), sym("val"), sym("num")],
                                              [sym("dd"), sym("val"), sym("den")]
                                            ],
                                            [
                                              sym("if"),
                                              [sym(">="), sym("k0"), 0n],
                                              [sym("set!"), sym("nn"), [sym("call"), "rt_big_shl", sym("num"), sym("k0")]],
                                              [sym("set!"), sym("dd"), [sym("call"), "rt_big_shl", sym("den"), [sym("-"), 0n, sym("k0")]]]
                                            ],
                                            [
                                              sym("let*"),
                                              [
                                                [sym("q0"), sym("val"), [sym("call"), "rt_div2", sym("nn"), sym("dd")]],
                                                [
                                                  sym("k1"),
                                                  sym("i64"),
                                                  [
                                                    sym("if"),
                                                    [
                                                      sym("<"),
                                                      [sym("call"), "rt_cmp", sym("q0"), [sym("i64->val"), [sym("shl"), 4503599627370496n, 3n]]],
                                                      0n
                                                    ],
                                                    [sym("+"), sym("k0"), 1n],
                                                    sym("k0")
                                                  ]
                                                ],
                                                [sym("kf"), sym("i64"), [sym("if"), [sym(">"), sym("k1"), 1074n], 1074n, sym("k1")]],
                                                [sym("nn2"), sym("val"), sym("num")],
                                                [sym("dd2"), sym("val"), sym("den")]
                                              ],
                                              [
                                                sym("if"),
                                                [sym(">="), sym("kf"), 0n],
                                                [sym("set!"), sym("nn2"), [sym("call"), "rt_big_shl", sym("num"), sym("kf")]],
                                                [sym("set!"), sym("dd2"), [sym("call"), "rt_big_shl", sym("den"), [sym("-"), 0n, sym("kf")]]]
                                              ],
                                              [
                                                sym("let*"),
                                                [
                                                  [sym("q"), sym("val"), [sym("call"), "rt_div2", sym("nn2"), sym("dd2")]],
                                                  [sym("rem"), sym("val"), [sym("call"), "rt_mod2", sym("nn2"), sym("dd2")]],
                                                  [sym("r2"), sym("val"), [sym("call"), "rt_mul2", sym("rem"), [sym("i64->val"), 16n]]],
                                                  [sym("c"), sym("i64"), [sym("call"), "rt_cmp", sym("r2"), sym("dd2")]]
                                                ],
                                                [
                                                  sym("if"),
                                                  [
                                                    sym("or"),
                                                    [sym(">"), sym("c"), 0n],
                                                    [
                                                      sym("and"),
                                                      [sym("=="), sym("c"), 0n],
                                                      [sym("!="), [sym("and"), [sym("call"), "rt_val_to_i64", sym("q")], 1n], 0n]
                                                    ]
                                                  ],
                                                  [sym("set!"), sym("q"), [sym("call"), "rt_add2", sym("q"), [sym("i64->val"), 8n]]]
                                                ],
                                                [
                                                  sym("let*"),
                                                  [
                                                    [sym("qi"), sym("i64"), [sym("call"), "rt_val_to_i64", sym("q")]],
                                                    [sym("bl_q"), sym("i64"), [sym("-"), 64n, [sym("clz"), sym("qi")]]],
                                                    [
                                                      sym("res"),
                                                      sym("f64"),
                                                      [
                                                        sym("if"),
                                                        [sym(">"), [sym("-"), sym("bl_q"), sym("kf")], 1024n],
                                                        [sym("bits->f64"), 9218868437227405312n],
                                                        [sym("call"), "rt_f64_ldexp", [sym("i64->f64"), sym("qi")], sym("kf")]
                                                      ]
                                                    ],
                                                    [sym("rbits"), sym("i64"), [sym("f64->bits"), sym("res")]]
                                                  ],
                                                  [
                                                    sym("if"),
                                                    [sym("!="), sym("neg"), 0n],
                                                    [sym("set!"), sym("rbits"), [sym("xor"), sym("rbits"), -9223372036854775808n]]
                                                  ],
                                                  [sym("tailcall"), "rt_f64_box", [sym("bits->f64"), sym("rbits")]]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_f64_parse_fast_raw",
                              [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("if"),
                                [sym("and"), [sym(">"), sym("slen"), 0n], [sym("<="), sym("slen"), 32n]],
                                [
                                  sym("let*"),
                                  [
                                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14n]]],
                                    [sym("first"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0n]]],
                                    [sym("neg"), sym("i64"), [sym("select"), [sym("=="), sym("first"), 45n], -9223372036854775808n, 0n]],
                                    [sym("is_d0"), sym("i64"), [sym("select"), [sym("u<"), [sym("-"), sym("first"), 48n], 10n], 1n, 0n]]
                                  ],
                                  [
                                    sym("if"),
                                    [
                                      sym("or"),
                                      [sym("!="), sym("is_d0"), 0n],
                                      [sym("=="), sym("first"), 45n],
                                      [sym("=="), sym("first"), 43n]
                                    ],
                                    [
                                      sym("let"),
                                      [
                                        [sym("i"), sym("i64"), [sym("select"), [sym("!="), sym("is_d0"), 0n], 0n, 1n]],
                                        [sym("w"), sym("i64"), 0n],
                                        [sym("sig"), sym("i64"), 0n],
                                        [sym("saw_digit"), sym("i64"), 0n],
                                        [sym("exp"), sym("i64"), 0n],
                                        [sym("in_frac"), sym("i64"), 0n],
                                        [sym("bad"), sym("i64"), 0n]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("<"), sym("i"), sym("slen")],
                                        [
                                          sym("progn"),
                                          [
                                            sym("let"),
                                            [
                                              [
                                                sym("d0"),
                                                sym("i64"),
                                                [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48n]
                                              ]
                                            ],
                                            [
                                              sym("if"),
                                              [
                                                sym("and"),
                                                [sym("u<"), sym("d0"), 10n],
                                                [sym("<"), [sym("+"), sym("i"), 1n], sym("slen")],
                                                [
                                                  sym("=="),
                                                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), [sym("+"), sym("i"), 1n]]],
                                                  46n
                                                ]
                                              ],
                                              [
                                                sym("progn"),
                                                [sym("set!"), sym("saw_digit"), 1n],
                                                [sym("set!"), sym("w"), sym("d0")],
                                                [sym("set!"), sym("sig"), [sym("select"), [sym("!="), sym("d0"), 0n], 1n, 0n]],
                                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 2n]],
                                                [sym("set!"), sym("in_frac"), 1n]
                                              ],
                                              [
                                                sym("progn"),
                                                [
                                                  sym("while"),
                                                  [
                                                    sym("and"),
                                                    [sym("<"), sym("i"), sym("slen")],
                                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48n]
                                                  ],
                                                  [sym("set!"), sym("saw_digit"), 1n],
                                                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                                ],
                                                [
                                                  sym("while"),
                                                  [sym("and"), [sym("<="), [sym("+"), sym("i"), 8n], sym("slen")], [sym("<="), sym("sig"), 11n]],
                                                  [
                                                    sym("let"),
                                                    [
                                                      [
                                                        sym("v0"),
                                                        sym("i64"),
                                                        [sym("xor"), [sym("load"), sym("i64"), sym("p"), sym("i")], 3472328296227680304n]
                                                      ]
                                                    ],
                                                    [
                                                      sym("if"),
                                                      [
                                                        sym("!="),
                                                        [
                                                          sym("and"),
                                                          [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038n]],
                                                          -1085102592571150096n
                                                        ],
                                                        0n
                                                      ],
                                                      [sym("break")]
                                                    ],
                                                    [
                                                      sym("let*"),
                                                      [
                                                        [
                                                          sym("v1"),
                                                          sym("i64"),
                                                          [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561n], 8n], 71777214294589695n]
                                                        ],
                                                        [
                                                          sym("v2"),
                                                          sym("i64"),
                                                          [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601n], 16n], 281470681808895n]
                                                        ],
                                                        [sym("d8"), sym("i64"), [sym("shr"), [sym("*"), sym("v2"), 42949672960001n], 32n]]
                                                      ],
                                                      [sym("set!"), sym("saw_digit"), 1n],
                                                      [sym("set!"), sym("w"), [sym("+"), [sym("*"), sym("w"), 100000000n], sym("d8")]],
                                                      [sym("set!"), sym("sig"), [sym("+"), sym("sig"), 8n]],
                                                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
                                                    ]
                                                  ]
                                                ],
                                                [
                                                  sym("while"),
                                                  [sym("<"), sym("i"), sym("slen")],
                                                  [
                                                    sym("let"),
                                                    [
                                                      [
                                                        sym("d"),
                                                        sym("i64"),
                                                        [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48n]
                                                      ]
                                                    ],
                                                    [sym("if"), [sym("u>="), sym("d"), 10n], [sym("break")]],
                                                    [sym("set!"), sym("saw_digit"), 1n],
                                                    [
                                                      sym("if"),
                                                      [sym(">="), sym("sig"), 19n],
                                                      [sym("progn"), [sym("set!"), sym("bad"), 1n], [sym("break")]]
                                                    ],
                                                    [sym("set!"), sym("w"), [sym("+"), [sym("*"), sym("w"), 10n], sym("d")]],
                                                    [sym("set!"), sym("sig"), [sym("+"), sym("sig"), 1n]],
                                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                                  ]
                                                ],
                                                [
                                                  sym("if"),
                                                  [
                                                    sym("and"),
                                                    [sym("=="), sym("bad"), 0n],
                                                    [sym("<"), sym("i"), sym("slen")],
                                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 46n]
                                                  ],
                                                  [sym("progn"), [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]], [sym("set!"), sym("in_frac"), 1n]]
                                                ]
                                              ]
                                            ]
                                          ],
                                          [
                                            sym("if"),
                                            [sym("!="), sym("in_frac"), 0n],
                                            [
                                              sym("let"),
                                              [[sym("frac_start"), sym("i64"), sym("i")]],
                                              [
                                                sym("if"),
                                                [sym("=="), sym("sig"), 0n],
                                                [
                                                  sym("while"),
                                                  [
                                                    sym("and"),
                                                    [sym("<"), sym("i"), sym("slen")],
                                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48n]
                                                  ],
                                                  [sym("set!"), sym("saw_digit"), 1n],
                                                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                                ]
                                              ],
                                              [
                                                sym("let"),
                                                [[sym("sig_rem"), sym("i64"), [sym("-"), 19n, sym("sig")]]],
                                                [
                                                  sym("while"),
                                                  [sym("and"), [sym("<="), [sym("+"), sym("i"), 8n], sym("slen")], [sym(">="), sym("sig_rem"), 8n]],
                                                  [
                                                    sym("let"),
                                                    [
                                                      [
                                                        sym("v0"),
                                                        sym("i64"),
                                                        [sym("xor"), [sym("load"), sym("i64"), sym("p"), sym("i")], 3472328296227680304n]
                                                      ]
                                                    ],
                                                    [
                                                      sym("if"),
                                                      [
                                                        sym("!="),
                                                        [
                                                          sym("and"),
                                                          [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038n]],
                                                          -1085102592571150096n
                                                        ],
                                                        0n
                                                      ],
                                                      [sym("break")]
                                                    ],
                                                    [
                                                      sym("let*"),
                                                      [
                                                        [
                                                          sym("v1"),
                                                          sym("i64"),
                                                          [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561n], 8n], 71777214294589695n]
                                                        ],
                                                        [
                                                          sym("v2"),
                                                          sym("i64"),
                                                          [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601n], 16n], 281470681808895n]
                                                        ],
                                                        [sym("d8"), sym("i64"), [sym("shr"), [sym("*"), sym("v2"), 42949672960001n], 32n]]
                                                      ],
                                                      [sym("set!"), sym("saw_digit"), 1n],
                                                      [sym("set!"), sym("w"), [sym("+"), [sym("*"), sym("w"), 100000000n], sym("d8")]],
                                                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]],
                                                      [sym("set!"), sym("sig_rem"), [sym("-"), sym("sig_rem"), 8n]]
                                                    ]
                                                  ]
                                                ],
                                                [
                                                  sym("if"),
                                                  [sym("and"), [sym("<="), [sym("+"), sym("i"), 4n], sym("slen")], [sym(">="), sym("sig_rem"), 4n]],
                                                  [
                                                    sym("let*"),
                                                    [
                                                      [sym("ch4"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), sym("i")]]],
                                                      [sym("mask4"), sym("i64"), 4042322160n],
                                                      [sym("ascii4"), sym("i64"), 808464432n]
                                                    ],
                                                    [
                                                      sym("if"),
                                                      [
                                                        sym("=="),
                                                        [
                                                          sym("or"),
                                                          [sym("xor"), [sym("and"), sym("ch4"), sym("mask4")], sym("ascii4")],
                                                          [sym("xor"), [sym("and"), [sym("+"), sym("ch4"), 101058054n], sym("mask4")], sym("ascii4")]
                                                        ],
                                                        0n
                                                      ],
                                                      [
                                                        sym("let*"),
                                                        [
                                                          [sym("v0"), sym("i64"), [sym("and"), sym("ch4"), 252645135n]],
                                                          [
                                                            sym("v1"),
                                                            sym("i64"),
                                                            [
                                                              sym("+"),
                                                              [sym("*"), [sym("and"), sym("v0"), 16711935n], 10n],
                                                              [sym("and"), [sym("shr"), sym("v0"), 8n], 16711935n]
                                                            ]
                                                          ],
                                                          [
                                                            sym("d4"),
                                                            sym("i64"),
                                                            [sym("+"), [sym("*"), [sym("and"), sym("v1"), 65535n], 100n], [sym("shr"), sym("v1"), 16n]]
                                                          ]
                                                        ],
                                                        [sym("set!"), sym("saw_digit"), 1n],
                                                        [sym("set!"), sym("w"), [sym("+"), [sym("*"), sym("w"), 10000n], sym("d4")]],
                                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 4n]],
                                                        [sym("set!"), sym("sig_rem"), [sym("-"), sym("sig_rem"), 4n]]
                                                      ]
                                                    ]
                                                  ]
                                                ],
                                                [
                                                  sym("while"),
                                                  [sym("<"), sym("i"), sym("slen")],
                                                  [
                                                    sym("let"),
                                                    [
                                                      [
                                                        sym("d"),
                                                        sym("i64"),
                                                        [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48n]
                                                      ]
                                                    ],
                                                    [sym("if"), [sym("u>="), sym("d"), 10n], [sym("break")]],
                                                    [sym("set!"), sym("saw_digit"), 1n],
                                                    [
                                                      sym("if"),
                                                      [sym("<="), sym("sig_rem"), 0n],
                                                      [sym("progn"), [sym("set!"), sym("bad"), 1n], [sym("break")]]
                                                    ],
                                                    [sym("set!"), sym("w"), [sym("+"), [sym("*"), sym("w"), 10n], sym("d")]],
                                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                                                    [sym("set!"), sym("sig_rem"), [sym("-"), sym("sig_rem"), 1n]]
                                                  ]
                                                ],
                                                [sym("set!"), sym("exp"), [sym("-"), sym("frac_start"), sym("i")]]
                                              ]
                                            ]
                                          ],
                                          [
                                            sym("if"),
                                            [sym("and"), [sym("=="), sym("bad"), 0n], [sym("<"), sym("i"), sym("slen")]],
                                            [
                                              sym("if"),
                                              [
                                                sym("=="),
                                                [sym("or"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 32n],
                                                101n
                                              ],
                                              [
                                                sym("let"),
                                                [[sym("e_neg"), sym("i64"), 0n], [sym("e_val"), sym("i64"), 0n], [sym("e_dig"), sym("i64"), 0n]],
                                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                                                [
                                                  sym("if"),
                                                  [sym("<"), sym("i"), sym("slen")],
                                                  [
                                                    sym("let"),
                                                    [[sym("ce1"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]]]],
                                                    [
                                                      sym("if"),
                                                      [sym("=="), sym("ce1"), 45n],
                                                      [sym("progn"), [sym("set!"), sym("e_neg"), 1n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]],
                                                      [sym("if"), [sym("=="), sym("ce1"), 43n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]]
                                                    ]
                                                  ]
                                                ],
                                                [
                                                  sym("while"),
                                                  [sym("<"), sym("i"), sym("slen")],
                                                  [
                                                    sym("let"),
                                                    [
                                                      [
                                                        sym("d"),
                                                        sym("i64"),
                                                        [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48n]
                                                      ]
                                                    ],
                                                    [sym("if"), [sym("u>="), sym("d"), 10n], [sym("break")]],
                                                    [
                                                      sym("if"),
                                                      [sym(">="), sym("e_dig"), 4n],
                                                      [sym("progn"), [sym("set!"), sym("bad"), 1n], [sym("break")]]
                                                    ],
                                                    [sym("set!"), sym("e_val"), [sym("+"), [sym("*"), sym("e_val"), 10n], sym("d")]],
                                                    [sym("set!"), sym("e_dig"), [sym("+"), sym("e_dig"), 1n]],
                                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                                  ]
                                                ],
                                                [
                                                  sym("if"),
                                                  [sym("=="), sym("e_dig"), 0n],
                                                  [sym("set!"), sym("bad"), 1n],
                                                  [
                                                    sym("set!"),
                                                    sym("exp"),
                                                    [
                                                      sym("+"),
                                                      sym("exp"),
                                                      [sym("select"), [sym("!="), sym("e_neg"), 0n], [sym("-"), 0n, sym("e_val")], sym("e_val")]
                                                    ]
                                                  ]
                                                ]
                                              ]
                                            ]
                                          ],
                                          [
                                            sym("if"),
                                            [
                                              sym("and"),
                                              [sym("=="), sym("bad"), 0n],
                                              [sym("=="), sym("i"), sym("slen")],
                                              [sym("!="), sym("saw_digit"), 0n]
                                            ],
                                            [
                                              sym("progn"),
                                              [
                                                sym("if"),
                                                [sym("=="), sym("w"), 0n],
                                                [sym("tailcall"), "rt_f64_box", [sym("bits->f64"), sym("neg")]]
                                              ],
                                              [
                                                sym("if"),
                                                [
                                                  sym("and"),
                                                  [sym("u<="), sym("w"), 9007199254740992n],
                                                  [sym("u<="), [sym("+"), sym("exp"), 22n], 44n]
                                                ],
                                                [
                                                  sym("let"),
                                                  [[sym("f"), sym("f64"), [sym("i64->f64"), sym("w")]]],
                                                  [
                                                    sym("if"),
                                                    [sym(">"), sym("exp"), 0n],
                                                    [
                                                      sym("set!"),
                                                      sym("f"),
                                                      [
                                                        sym("fmul"),
                                                        sym("f"),
                                                        [
                                                          sym("loadx"),
                                                          sym("f64"),
                                                          [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_f64_pow10"]]],
                                                          sym("exp"),
                                                          8n,
                                                          0n
                                                        ]
                                                      ]
                                                    ],
                                                    [
                                                      sym("if"),
                                                      [sym("<"), sym("exp"), 0n],
                                                      [
                                                        sym("set!"),
                                                        sym("f"),
                                                        [
                                                          sym("fdiv"),
                                                          sym("f"),
                                                          [
                                                            sym("loadx"),
                                                            sym("f64"),
                                                            [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_f64_pow10"]]],
                                                            [sym("-"), 0n, sym("exp")],
                                                            8n,
                                                            0n
                                                          ]
                                                        ]
                                                      ]
                                                    ]
                                                  ],
                                                  [
                                                    sym("tailcall"),
                                                    "rt_f64_box",
                                                    [sym("bits->f64"), [sym("or"), [sym("f64->bits"), sym("f")], sym("neg")]]
                                                  ]
                                                ]
                                              ],
                                              [
                                                sym("if"),
                                                [sym("and"), [sym(">="), sym("exp"), -342n], [sym("<="), sym("exp"), 308n]],
                                                [
                                                  sym("let"),
                                                  [[sym("res"), sym("i64"), [sym("call"), "rt_el_core", sym("w"), sym("exp")]]],
                                                  [sym("if"), [sym("=="), sym("res"), -1n], [sym("tailcall"), "rt_f64_parse_exact", sym("s")]],
                                                  [sym("tailcall"), "rt_f64_box", [sym("bits->f64"), [sym("or"), sym("res"), sym("neg")]]]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ],
                              [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_f64_parse_general",
                              [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [
                                  [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14n]]],
                                  [sym("i"), sym("i64"), 0n],
                                  [sym("neg"), sym("i64"), 0n],
                                  [sym("saw_digit"), sym("i64"), 0n]
                                ],
                                [
                                  sym("while"),
                                  [sym("<"), sym("i"), sym("slen")],
                                  [
                                    sym("let"),
                                    [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]]],
                                    [sym("if"), [sym(">"), sym("c"), 32n], [sym("break")]],
                                    [
                                      sym("if"),
                                      [
                                        sym("or"),
                                        [sym("=="), sym("c"), 32n],
                                        [sym("=="), sym("c"), 10n],
                                        [sym("=="), sym("c"), 9n],
                                        [sym("=="), sym("c"), 13n]
                                      ],
                                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                                      [sym("break")]
                                    ]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym(">="), sym("i"), sym("slen")],
                                  [sym("tailcall"), "rt_f64_box", [sym("bits->f64"), 0n]]
                                ],
                                [
                                  sym("let"),
                                  [[sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]]],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("c0"), 45n],
                                    [sym("progn"), [sym("set!"), sym("neg"), 1n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]],
                                    [sym("if"), [sym("=="), sym("c0"), 43n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym(">="), [sym("-"), sym("slen"), sym("i")], 3n],
                                  [
                                    sym("let"),
                                    [[sym("c0n"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]]],
                                    [
                                      sym("if"),
                                      [sym("and"), [sym("u>="), [sym("-"), sym("c0n"), 48n], 10n], [sym("!="), sym("c0n"), 46n]],
                                      [
                                        sym("let"),
                                        [
                                          [sym("c1"), sym("i64"), [sym("or"), sym("c0n"), 32n]],
                                          [
                                            sym("c2"),
                                            sym("i64"),
                                            [
                                              sym("or"),
                                              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("i"), 1n]]],
                                              32n
                                            ]
                                          ],
                                          [
                                            sym("c3"),
                                            sym("i64"),
                                            [
                                              sym("or"),
                                              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("i"), 2n]]],
                                              32n
                                            ]
                                          ]
                                        ],
                                        [
                                          sym("if"),
                                          [
                                            sym("and"),
                                            [sym("=="), sym("c1"), 110n],
                                            [sym("=="), sym("c2"), 97n],
                                            [sym("=="), sym("c3"), 110n]
                                          ],
                                          [sym("tailcall"), "rt_f64_box", [sym("bits->f64"), 9221120237041090560n]]
                                        ],
                                        [
                                          sym("if"),
                                          [
                                            sym("and"),
                                            [sym("=="), sym("c1"), 105n],
                                            [sym("=="), sym("c2"), 110n],
                                            [sym("=="), sym("c3"), 102n]
                                          ],
                                          [
                                            sym("tailcall"),
                                            "rt_f64_box",
                                            [
                                              sym("bits->f64"),
                                              [
                                                sym("if"),
                                                [sym("!="), sym("neg"), 0n],
                                                [sym("xor"), 9218868437227405312n, -9223372036854775808n],
                                                9218868437227405312n
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ],
                                [
                                  sym("let"),
                                  [
                                    [sym("mant"), sym("i64"), 0n],
                                    [sym("sig_cnt"), sym("i64"), 0n],
                                    [sym("dec_exp"), sym("i64"), 0n],
                                    [sym("trunc_f"), sym("i64"), 0n]
                                  ],
                                  [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("slen")],
                                    [
                                      sym("if"),
                                      [
                                        sym("and"),
                                        [sym(">"), sym("sig_cnt"), 0n],
                                        [sym("<="), sym("sig_cnt"), 11n],
                                        [sym("<="), [sym("+"), sym("i"), 8n], sym("slen")]
                                      ],
                                      [
                                        sym("let"),
                                        [
                                          [
                                            sym("v0"),
                                            sym("i64"),
                                            [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("i")], 3472328296227680304n]
                                          ]
                                        ],
                                        [
                                          sym("if"),
                                          [
                                            sym("=="),
                                            [
                                              sym("and"),
                                              [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038n]],
                                              -1085102592571150096n
                                            ],
                                            0n
                                          ],
                                          [
                                            sym("let*"),
                                            [
                                              [
                                                sym("v1"),
                                                sym("i64"),
                                                [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561n], 8n], 71777214294589695n]
                                              ],
                                              [
                                                sym("v2"),
                                                sym("i64"),
                                                [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601n], 16n], 281470681808895n]
                                              ],
                                              [sym("d8"), sym("i64"), [sym("shr"), [sym("*"), sym("v2"), 42949672960001n], 32n]]
                                            ],
                                            [sym("set!"), sym("mant"), [sym("+"), [sym("*"), sym("mant"), 100000000n], sym("d8")]],
                                            [sym("set!"), sym("sig_cnt"), [sym("+"), sym("sig_cnt"), 8n]],
                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]],
                                            [sym("continue")]
                                          ]
                                        ]
                                      ]
                                    ],
                                    [
                                      sym("let"),
                                      [
                                        [
                                          sym("d"),
                                          sym("i64"),
                                          [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 48n]
                                        ]
                                      ],
                                      [sym("if"), [sym("u>="), sym("d"), 10n], [sym("break")]],
                                      [sym("set!"), sym("saw_digit"), 1n],
                                      [
                                        sym("if"),
                                        [sym("or"), [sym("!="), sym("sig_cnt"), 0n], [sym("!="), sym("d"), 0n]],
                                        [
                                          sym("if"),
                                          [sym("<"), sym("sig_cnt"), 19n],
                                          [
                                            sym("progn"),
                                            [sym("set!"), sym("mant"), [sym("+"), [sym("*"), sym("mant"), 10n], sym("d")]],
                                            [sym("set!"), sym("sig_cnt"), [sym("+"), sym("sig_cnt"), 1n]]
                                          ],
                                          [
                                            sym("progn"),
                                            [sym("set!"), sym("dec_exp"), [sym("+"), sym("dec_exp"), 1n]],
                                            [sym("if"), [sym("!="), sym("d"), 0n], [sym("set!"), sym("trunc_f"), 1n]]
                                          ]
                                        ]
                                      ],
                                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [
                                      sym("and"),
                                      [sym("<"), sym("i"), sym("slen")],
                                      [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 46n]
                                    ],
                                    [
                                      sym("progn"),
                                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                                      [
                                        sym("while"),
                                        [sym("<"), sym("i"), sym("slen")],
                                        [
                                          sym("if"),
                                          [
                                            sym("and"),
                                            [sym(">"), sym("sig_cnt"), 0n],
                                            [sym("<="), sym("sig_cnt"), 11n],
                                            [sym("<="), [sym("+"), sym("i"), 8n], sym("slen")]
                                          ],
                                          [
                                            sym("let"),
                                            [
                                              [
                                                sym("v0"),
                                                sym("i64"),
                                                [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("i")], 3472328296227680304n]
                                              ]
                                            ],
                                            [
                                              sym("if"),
                                              [
                                                sym("=="),
                                                [
                                                  sym("and"),
                                                  [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038n]],
                                                  -1085102592571150096n
                                                ],
                                                0n
                                              ],
                                              [
                                                sym("let*"),
                                                [
                                                  [
                                                    sym("v1"),
                                                    sym("i64"),
                                                    [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561n], 8n], 71777214294589695n]
                                                  ],
                                                  [
                                                    sym("v2"),
                                                    sym("i64"),
                                                    [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601n], 16n], 281470681808895n]
                                                  ],
                                                  [sym("d8"), sym("i64"), [sym("shr"), [sym("*"), sym("v2"), 42949672960001n], 32n]]
                                                ],
                                                [sym("set!"), sym("saw_digit"), 1n],
                                                [sym("set!"), sym("mant"), [sym("+"), [sym("*"), sym("mant"), 100000000n], sym("d8")]],
                                                [sym("set!"), sym("sig_cnt"), [sym("+"), sym("sig_cnt"), 8n]],
                                                [sym("set!"), sym("dec_exp"), [sym("-"), sym("dec_exp"), 8n]],
                                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]],
                                                [sym("continue")]
                                              ]
                                            ]
                                          ]
                                        ],
                                        [
                                          sym("let"),
                                          [
                                            [
                                              sym("d"),
                                              sym("i64"),
                                              [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 48n]
                                            ]
                                          ],
                                          [sym("if"), [sym("u>="), sym("d"), 10n], [sym("break")]],
                                          [sym("set!"), sym("saw_digit"), 1n],
                                          [
                                            sym("if"),
                                            [sym("or"), [sym("!="), sym("sig_cnt"), 0n], [sym("!="), sym("d"), 0n]],
                                            [
                                              sym("if"),
                                              [sym("<"), sym("sig_cnt"), 19n],
                                              [
                                                sym("progn"),
                                                [sym("set!"), sym("mant"), [sym("+"), [sym("*"), sym("mant"), 10n], sym("d")]],
                                                [sym("set!"), sym("sig_cnt"), [sym("+"), sym("sig_cnt"), 1n]],
                                                [sym("set!"), sym("dec_exp"), [sym("-"), sym("dec_exp"), 1n]]
                                              ],
                                              [sym("if"), [sym("!="), sym("d"), 0n], [sym("set!"), sym("trunc_f"), 1n]]
                                            ],
                                            [sym("set!"), sym("dec_exp"), [sym("-"), sym("dec_exp"), 1n]]
                                          ],
                                          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("<"), sym("i"), sym("slen")],
                                    [
                                      sym("let"),
                                      [[sym("ce"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]]],
                                      [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("ce"), 101n], [sym("=="), sym("ce"), 69n]],
                                        [
                                          sym("let"),
                                          [[sym("e_neg"), sym("i64"), 0n], [sym("e_val"), sym("i64"), 0n]],
                                          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                                          [
                                            sym("if"),
                                            [sym("<"), sym("i"), sym("slen")],
                                            [
                                              sym("let"),
                                              [[sym("ce1"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]]],
                                              [
                                                sym("if"),
                                                [sym("=="), sym("ce1"), 45n],
                                                [sym("progn"), [sym("set!"), sym("e_neg"), 1n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]],
                                                [sym("if"), [sym("=="), sym("ce1"), 43n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]]
                                              ]
                                            ]
                                          ],
                                          [
                                            sym("while"),
                                            [sym("<"), sym("i"), sym("slen")],
                                            [
                                              sym("let"),
                                              [
                                                [
                                                  sym("d"),
                                                  sym("i64"),
                                                  [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 48n]
                                                ]
                                              ],
                                              [sym("if"), [sym("u>="), sym("d"), 10n], [sym("break")]],
                                              [
                                                sym("if"),
                                                [sym("<="), sym("e_val"), 100000000000000n],
                                                [sym("set!"), sym("e_val"), [sym("+"), [sym("*"), sym("e_val"), 10n], sym("d")]]
                                              ],
                                              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                                            ]
                                          ],
                                          [
                                            sym("if"),
                                            [sym("!="), sym("e_neg"), 0n],
                                            [sym("set!"), sym("e_val"), [sym("-"), 0n, sym("e_val")]]
                                          ],
                                          [sym("set!"), sym("dec_exp"), [sym("+"), sym("dec_exp"), sym("e_val")]]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("mant"), 0n],
                                    [
                                      sym("let"),
                                      [
                                        [
                                          sym("z_neg"),
                                          sym("i64"),
                                          [sym("if"), [sym("and"), [sym("!="), sym("neg"), 0n], [sym("!="), sym("saw_digit"), 0n]], 1n, 0n]
                                        ]
                                      ],
                                      [
                                        sym("tailcall"),
                                        "rt_f64_box",
                                        [sym("bits->f64"), [sym("if"), [sym("!="), sym("z_neg"), 0n], -9223372036854775808n, 0n]]
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [
                                      sym("and"),
                                      [sym("<="), sym("sig_cnt"), 15n],
                                      [sym("<="), sym("dec_exp"), 22n],
                                      [sym(">="), sym("dec_exp"), -22n]
                                    ],
                                    [
                                      sym("let"),
                                      [[sym("f"), sym("f64"), [sym("i64->f64"), sym("mant")]]],
                                      [
                                        sym("if"),
                                        [sym(">"), sym("dec_exp"), 0n],
                                        [
                                          sym("let"),
                                          [
                                            [
                                              sym("p"),
                                              sym("f64"),
                                              [
                                                sym("loadx"),
                                                sym("f64"),
                                                [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_f64_pow10"]]],
                                                sym("dec_exp"),
                                                8n,
                                                0n
                                              ]
                                            ]
                                          ],
                                          [sym("set!"), sym("f"), [sym("fmul"), sym("f"), sym("p")]]
                                        ],
                                        [
                                          sym("if"),
                                          [sym("<"), sym("dec_exp"), 0n],
                                          [
                                            sym("let"),
                                            [
                                              [
                                                sym("p"),
                                                sym("f64"),
                                                [
                                                  sym("loadx"),
                                                  sym("f64"),
                                                  [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_f64_pow10"]]],
                                                  [sym("-"), 0n, sym("dec_exp")],
                                                  8n,
                                                  0n
                                                ]
                                              ]
                                            ],
                                            [sym("set!"), sym("f"), [sym("fdiv"), sym("f"), sym("p")]]
                                          ]
                                        ]
                                      ],
                                      [
                                        sym("let"),
                                        [[sym("fb"), sym("i64"), [sym("f64->bits"), sym("f")]]],
                                        [
                                          sym("if"),
                                          [sym("!="), sym("neg"), 0n],
                                          [sym("set!"), sym("fb"), [sym("xor"), sym("fb"), -9223372036854775808n]]
                                        ],
                                        [sym("tailcall"), "rt_f64_box", [sym("bits->f64"), sym("fb")]]
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym(">"), sym("dec_exp"), 308n],
                                    [
                                      sym("tailcall"),
                                      "rt_f64_box",
                                      [
                                        sym("bits->f64"),
                                        [
                                          sym("if"),
                                          [sym("!="), sym("neg"), 0n],
                                          [sym("xor"), 9218868437227405312n, -9223372036854775808n],
                                          9218868437227405312n
                                        ]
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("<"), sym("dec_exp"), -342n],
                                    [
                                      sym("tailcall"),
                                      "rt_f64_box",
                                      [sym("bits->f64"), [sym("if"), [sym("!="), sym("neg"), 0n], -9223372036854775808n, 0n]]
                                    ]
                                  ],
                                  [
                                    sym("let"),
                                    [[sym("res"), sym("i64"), [sym("call"), "rt_el_core", sym("mant"), sym("dec_exp")]]],
                                    [sym("if"), [sym("=="), sym("res"), -1n], [sym("tailcall"), "rt_f64_parse_exact", sym("s")]],
                                    [
                                      sym("if"),
                                      [sym("!="), sym("trunc_f"), 0n],
                                      [
                                        sym("let"),
                                        [[sym("res2"), sym("i64"), [sym("call"), "rt_el_core", [sym("+"), sym("mant"), 1n], sym("dec_exp")]]],
                                        [sym("if"), [sym("!="), sym("res"), sym("res2")], [sym("tailcall"), "rt_f64_parse_exact", sym("s")]]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("!="), sym("neg"), 0n],
                                      [sym("set!"), sym("res"), [sym("xor"), sym("res"), -9223372036854775808n]]
                                    ],
                                    [sym("tailcall"), "rt_f64_box", [sym("bits->f64"), sym("res")]]
                                  ]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_w1n_f64_parse_sb",
                              [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [sym("call-void"), "rt_w1n_sb_charge", [sym("+"), [sym("shr"), sym("slen"), 4n], 1n]],
                              [sym("tailcall"), "rt_f64_parse_fast_raw", sym("s"), sym("slen")]
                            ],
                            [
                              sym("routine"),
                              "rt_f64_parse_str",
                              [[sym("s"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [
                                  [
                                    sym("slen"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("s")]], 6n]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                                  [sym("tailcall"), "rt_w1n_f64_parse_sb", sym("s"), sym("slen")]
                                ],
                                [sym("tailcall"), "rt_f64_parse_fast_raw", sym("s"), sym("slen")]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_vref_f64s",
                              [[sym("s"), sym("val")], [sym("idx"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [
                                  [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                                  [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
                                ],
                                [
                                  sym("if"),
                                  [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
                                  [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
                                ],
                                [
                                  sym("if"),
                                  [sym("!="), [sym("and"), sym("ws"), 7n], 5n],
                                  [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [null]]]
                                ],
                                [
                                  sym("let"),
                                  [
                                    [
                                      sym("hdr"),
                                      sym("i64"),
                                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 0n]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("hdr"), 248n], 120n],
                                    [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [null]]]
                                  ],
                                  [
                                    sym("let*"),
                                    [
                                      [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
                                      [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 8n], 3n]]
                                    ],
                                    [sym("if"), [sym("<"), sym("i"), 0n], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
                                    [
                                      sym("if"),
                                      [sym("or"), [sym("<"), sym("i"), 0n], [sym(">="), sym("i"), sym("n")]],
                                      [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("=="), sym("i"), 0n],
                                      [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 8n]]
                                    ],
                                    [
                                      sym("let"),
                                      [
                                        [
                                          sym("f"),
                                          sym("f64"),
                                          [
                                            sym("load"),
                                            sym("f64"),
                                            [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]],
                                            [sym("+"), 8n, [sym("*"), sym("i"), 8n]]
                                          ]
                                        ]
                                      ],
                                      [sym("tailcall"), "rt_f64_box", sym("f")]
                                    ]
                                  ]
                                ]
                              ]
                            ],
                            [
                              sym("routine"),
                              "rt_vref_i64s",
                              [[sym("s"), sym("val")], [sym("idx"), sym("val")]],
                              sym("->"),
                              [sym("val")],
                              [sym("attrs"), sym("noguard")],
                              [
                                sym("let"),
                                [
                                  [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                                  [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
                                ],
                                [
                                  sym("if"),
                                  [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
                                  [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
                                ],
                                [
                                  sym("if"),
                                  [sym("!="), [sym("and"), sym("ws"), 7n], 5n],
                                  [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [null]]]
                                ],
                                [
                                  sym("let"),
                                  [
                                    [
                                      sym("hdr"),
                                      sym("i64"),
                                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 0n]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("hdr"), 248n], 152n],
                                    [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [null]]]
                                  ],
                                  [
                                    sym("let*"),
                                    [
                                      [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
                                      [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 8n], 3n]]
                                    ],
                                    [sym("if"), [sym("<"), sym("i"), 0n], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
                                    [
                                      sym("if"),
                                      [sym("or"), [sym("<"), sym("i"), 0n], [sym(">="), sym("i"), sym("n")]],
                                      [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("=="), sym("i"), 0n],
                                      [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 8n]]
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
                                            [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]],
                                            [sym("+"), 8n, [sym("*"), sym("i"), 8n]]
                                          ]
                                        ]
                                      ],
                                      [sym("tailcall"), "rt_i64_to_val", sym("v")]
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ]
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
  );
}


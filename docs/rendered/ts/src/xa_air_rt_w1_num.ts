// [Alien pure view (ts) | 83 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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
    [
      sym("data"),
      "rt_d_msg_bits_f64",
      "string",
      "bits->f64 expects an integer from 0 to 18446744073709551615\n"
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
    [sym("data"), "rt_d_f64_pow10", "raw", xaAirRtPalU64sBytes(xaAirRtW1nF64Pow10List(), null)],
    [
      sym("data"),
      "rt_d_w1n_ryu_hot_pos",
      "raw",
      xaAirRtPalU64sBytes(xaAirRtW1nRyuHot(0n, 1n, 1n, null, null), null)
    ],
    [
      sym("data"),
      "rt_d_w1n_ryu_hot_inv",
      "raw",
      xaAirRtPalU64sBytes(xaAirRtW1nRyuHot(0n, 1n, 1n, true, null), null)
    ],
    [sym("data"), "rt_d_ryu_pow10_u64", "raw", xaAirRtPalU64sBytes(xaAirRtW1nPow10U64List(), null)],
    [
      sym("data"),
      "rt_d_w1n_p5div",
      "raw",
      xaAirRtPalU64sBytes(xaAirRtW1nP5divList(0n, 1n, 1n, null), null)
    ],
    [sym("data"), "rt_d_ryu_p5", "raw", xaAirRtPalU64sBytes(xaAirRtW1nP5ListLoop(26n, 1n, null), null)],
    [sym("data"), "rt_d_ryu_bsp", "raw", xaAirRtPalU64sBytes(xaAirRtW1nRyuBspList(), null)],
    [sym("data"), "rt_d_ryu_binv", "raw", xaAirRtPalU64sBytes(xaAirRtW1nRyuBinvList(), null)],
    [sym("data"), "rt_d_ryu_csp", "raw", xaAirRtPalU64sBytes(xaAirRtW1nRyuCspList(), null)],
    [sym("data"), "rt_d_ryu_cinv", "raw", xaAirRtPalU64sBytes(xaAirRtW1nRyuCinvList(), null)]
  ];
}

/** Scan a bounded byte span once (with 8-byte SWAR chunks for long fixnums). A non-fixnum result encodes the first digit's offset and the minus flag. */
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
        [
          sym("c"),
          sym("i64"),
          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0n]]
        ],
        [sym("mask"), sym("i64"), 0n]
      ],
      [
        sym("if"),
        [sym("u<="), sym("c"), 32n],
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
        ]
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
          [sym("u<="), [sym("+"), sym("p"), 8n], sym("end")],
          [
            sym("let"),
            [
              [
                sym("v0"),
                sym("i64"),
                [sym("xor"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n], 3472328296227680304n]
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
              [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 100000000n], sym("d8")]],
              [sym("set!"), sym("p"), [sym("+"), sym("p"), 8n]]
            ]
          ]
        ],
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

/** Alien-S expression for exact decimal digit count (`1..8`) of `x` (`0 <= x < 10^8`) in 3 comparisons. */
export function xaAirRtW1nDlen8(x: unknown): unknown {
  return [
    sym("if"),
    [sym("u<"), x, 10000n],
    [
      sym("if"),
      [sym("u<"), x, 100n],
      [sym("if"), [sym("u<"), x, 10n], 1n, 2n],
      [sym("if"), [sym("u<"), x, 1000n], 3n, 4n]
    ],
    [
      sym("if"),
      [sym("u<"), x, 1000000n],
      [sym("if"), [sym("u<"), x, 100000n], 5n, 6n],
      [sym("if"), [sym("u<"), x, 10000000n], 7n, 8n]
    ]
  ];
}

/** Alien-S statement storing exact `d` (`1..8`) decimal digits of `x` (`0 <= x < 10^8`) at `dst[0..d)` via SWAR8. */
export function xaAirRtW1nPutD8(dst: unknown, x: unknown, d: unknown): unknown {
  return [
    sym("if"),
    [sym("=="), d, 1n],
    [sym("store"), sym("i8"), dst, 0n, [sym("trunc"), sym("i8"), [sym("+"), x, 48n]]],
    [
      sym("let*"),
      append(
        xaAirRtW1nSwar8Binds(x, sym("sw_o")),
        [[sym("sw_r"), sym("i64"), [sym("shr"), sym("sw_o"), [sym("shl"), [sym("-"), 8n, d], 3n]]]]
      ),
      [
        sym("if"),
        [sym("=="), d, 8n],
        [sym("store"), sym("i64"), dst, 0n, sym("sw_r")],
        [
          sym("if"),
          [sym("u>="), d, 4n],
          [
            sym("let"),
            [[sym("sh4"), sym("i64"), [sym("shl"), [sym("-"), d, 4n], 3n]]],
            [sym("store"), sym("i32"), dst, 0n, [sym("trunc"), sym("i32"), sym("sw_r")]],
            [
              sym("store"),
              sym("i32"),
              dst,
              [sym("-"), d, 4n],
              [sym("trunc"), sym("i32"), [sym("shr"), sym("sw_r"), sym("sh4")]]
            ]
          ],
          [
            sym("let"),
            [[sym("sh2"), sym("i64"), [sym("shl"), [sym("-"), d, 2n], 3n]]],
            [sym("store"), sym("i16"), dst, 0n, [sym("trunc"), sym("i16"), sym("sw_r")]],
            [
              sym("store"),
              sym("i16"),
              dst,
              [sym("-"), d, 2n],
              [sym("trunc"), sym("i16"), [sym("shr"), sym("sw_r"), sym("sh2")]]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Zip template keys and values into a (key . val) alist for xa-air-rt-pal-ffi-sub (fail-closed on arity mismatch). */
// local
function xaAirRtW1nZip(keys: unknown, vals: unknown, acc: unknown): unknown {
  if (((keys === null) && (vals === null))) {
    return reverse(acc);
  } else if (((keys === null) || (vals === null))) {
    throw new Error("xa-air-rt-w1n-zip: arity mismatch");
  } else {
    return xaAirRtW1nZip(tail(keys), tail(vals), cons(cons(head(keys), head(vals)), acc));
  }
}

/** Populate an O(1) hash map from a numeric template alist. */
// local
function xaAirRtW1nFillNmap(tbl: unknown, m: unknown): unknown {
  if ((tbl === null)) {
    return m;
  } else {
    const e = head(tbl);
    return xaAirRtW1nFillNmap(tail(tbl), mapPut(m, head(e), tail(e)));
  }
}

/** Look up an integer template id in the O(1) numeric template map (fail-closed on unknown id). */
// local
function xaAirRtW1nNumLookup(tid: unknown, nmap: unknown): unknown {
  const e = (nmap.get(tid) ?? null);
  if ((e === null)) {
    throw new Error("xa-air-rt-w1n: unknown numeric template");
  } else {
    return e;
  }
}

/** Populate a hash map from the symbol shorthand table plus built-in $x0..$x16 tags (O(1) lookup). */
// local
function xaAirRtW1nFillSmap(tbl: unknown, m: unknown): unknown {
  if ((tbl === null)) {
    return m;
  } else {
    const e = head(tbl);
    return xaAirRtW1nFillSmap(tail(tbl), mapPut(m, head(e), tail(e)));
  }
}

/** Build the combined O(1) symbol dispatch map (built-in $x* -> fixnum tag, stbl -> (keys body)). */
// local
function xaAirRtW1nMakeSmap(stbl: unknown): unknown {
  return xaAirRtW1nFillSmap(stbl, mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), sym("$x0"), 0n), sym("$x1"), 1n), sym("$x2"), 2n), sym("$x3"), 3n), sym("$x7"), 7n), sym("$x8"), 8n), sym("$x9"), 9n), sym("$x10"), 10n), sym("$x11"), 11n), sym("$x12"), 12n), sym("$x13"), 13n), sym("$x16"), 16n));
}

/** Prepend reversed acc onto tail in tail position. */
// local
function xaAirRtW1nRevPrepend(acc: unknown, tail_2: unknown): unknown {
  if ((acc === null)) {
    return tail_2;
  } else {
    return xaAirRtW1nRevPrepend(tail(acc), cons(head(acc), tail_2));
  }
}

/** Expand ($x2 k1 v1 ...) -> ((k1 i64 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args). */
// local
function xaAirRtW1nExpI64Binds(xs: unknown, acc: unknown, rest: unknown): unknown {
  if ((xs === null)) {
    return xaAirRtW1nRevPrepend(acc, rest);
  } else if ((tail(xs) === null)) {
    throw new Error("xa-air-rt-w1n-exp-i64-binds: odd arg count");
  } else {
    return xaAirRtW1nExpI64Binds(tail(tail(xs)), cons([head(xs), sym("i64"), head(tail(xs))], acc), rest);
  }
}

/** Expand ($x3 pa o1 v1 ...) -> ((store i64 pa o1 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args). */
// local
function xaAirRtW1nExpStores(pa: unknown, xs: unknown, acc: unknown, rest: unknown): unknown {
  if ((xs === null)) {
    return xaAirRtW1nRevPrepend(acc, rest);
  } else if ((tail(xs) === null)) {
    throw new Error("xa-air-rt-w1n-exp-stores: odd arg count");
  } else {
    return xaAirRtW1nExpStores(pa, tail(tail(xs)), cons([sym("store"), sym("i64"), pa, head(xs), head(tail(xs))], acc), rest);
  }
}

/** Expand ($x7 x1 x2 ...) -> ((x1 i64) (x2 i64) ...) prepended onto rest (tail-recursive). */
// local
function xaAirRtW1nExpParams(xs: unknown, acc: unknown, rest: unknown): unknown {
  if ((xs === null)) {
    return xaAirRtW1nRevPrepend(acc, rest);
  } else {
    return xaAirRtW1nExpParams(tail(xs), cons([head(xs), sym("i64")], acc), rest);
  }
}

/** Expand ($x10 k1 v1 ...) -> ((set! k1 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args). */
// local
function xaAirRtW1nExpSets(xs: unknown, acc: unknown, rest: unknown): unknown {
  if ((xs === null)) {
    return xaAirRtW1nRevPrepend(acc, rest);
  } else if ((tail(xs) === null)) {
    throw new Error("xa-air-rt-w1n-exp-sets: odd arg count");
  } else {
    return xaAirRtW1nExpSets(tail(tail(xs)), cons([sym("set!"), head(xs), head(tail(xs))], acc), rest);
  }
}

/** Splice rows through numeric template (keys body) onto rest (tail-recursive). */
// local
function xaAirRtW1nExpRows(keys: unknown, body: unknown, rows: unknown, acc: unknown, rest: unknown): unknown {
  if ((rows === null)) {
    return xaAirRtW1nRevPrepend(acc, rest);
  } else {
    const sub = xaAirRtPalFfiSub(body, xaAirRtW1nZip(keys, head(rows), null));
    return xaAirRtW1nExpRows(keys, body, tail(rows), xaAirRtW1nRevPrepend(sub, acc), rest);
  }
}

/** Zip keys with the first (len keys) elements of args, returning (alist . remaining-args); fail-closed on short chunk. */
// local
function xaAirRtW1nTakeZip(keys: unknown, args: unknown, acc: unknown): unknown {
  if ((keys === null)) {
    return cons(reverse(acc), args);
  } else if ((args === null)) {
    throw new Error("xa-air-rt-w1n-take-zip: short chunk");
  } else {
    return xaAirRtW1nTakeZip(tail(keys), tail(args), cons(cons(head(keys), head(args)), acc));
  }
}

/**
 * Splice flat chunked args (arity = len keys) through numeric template (keys body) onto rest (tail-recursive).
 * Rejects non-empty args against a 0-key template to prevent non-termination.
 */
// local
function xaAirRtW1nExpChunks(keys: unknown, body: unknown, args: unknown, acc: unknown, rest: unknown): unknown {
  if ((args === null)) {
    return xaAirRtW1nRevPrepend(acc, rest);
  } else if ((keys === null)) {
    throw new Error("xa-air-rt-w1n-exp-chunks: zero-arity splice with args");
  } else {
    const p = xaAirRtW1nTakeZip(keys, args, null);
    const sub = xaAirRtPalFfiSub(body, head(p));
    return xaAirRtW1nExpChunks(keys, body, tail(p), xaAirRtW1nRevPrepend(sub, acc), rest);
  }
}

/**
 * Built-in compact AIR shorthands (reusing already-interned $x* symbols):
 *   ($x0 tid a...) -> numeric template tid | ($x1 tid rows) -> splice rows through tid
 *   ($x2 k v...) -> ((k i64 v)...) | ($x3 pa o v...) -> ((store i64 pa o v)...) | ($x7 x...) -> ((x i64)...)
 *   ($x8 (k v...) body...) -> (let* (($x2 k v...)) body...) | ($x9 (k v...) body...) -> (let (($x2 k v...)) body...)
 *   ($x10 k v...) -> ((set! k v)...) | ($x11 c b...) -> (if c (progn b...))
 *   ($x12 x b...) -> (if (!= x 0) b...) | ($x13 x b...) -> (if (== x 0) b...) | ($x16 c a...) -> (if c (tailcall a...))
 *   (tid a...) [tid > 0] -> numeric template tid | (-tid a...) [tid > 0] -> chunk-splice tid
 *   (-101 x) -> w1n-dlen8 | (-102 dst x d) -> w1n-put-d8 | (-103 r out) -> w1n-swar8-binds
 * Expand one numeric-headed form (hd . args) onto pend.
 */
// local
function xaAirRtW1nExpandNum(hd: unknown, args: unknown, pend: unknown, nvec: unknown): unknown {
  if ((hd === -101n)) {
    return cons(xaAirRtW1nDlen8(head(args)), pend);
  } else if ((hd === -102n)) {
    return cons(xaAirRtW1nPutD8(head(args), head(tail(args)), head(tail(tail(args)))), pend);
  } else if ((hd === -103n)) {
    return cons(xaAirRtW1nSwar8Binds(head(args), head(tail(args))), pend);
  } else if ((hd > 0n)) {
    const e = xaAirRtW1nNumLookup(hd, nvec);
    return cons(xaAirRtPalFfiSub(head(tail(e)), xaAirRtW1nZip(head(e), args, null)), pend);
  } else if ((hd < 0n)) {
    const e = xaAirRtW1nNumLookup(al_wrap((0n - hd)), nvec);
    return xaAirRtW1nExpChunks(head(e), head(tail(e)), args, null, pend);
  } else {
    throw new Error("xa-air-rt-w1n-expand-hd: template id 0 not allowed in body");
  }
}

/** Expand one symbol-shorthand hit (fixnum tag for built-in $x* or (keys body) pair from stbl) onto pend. */
// local
function xaAirRtW1nExpandSym(hit: unknown, args: unknown, pend: unknown, nvec: unknown): unknown {
  if (pairp(hit)) {
    return cons(xaAirRtPalFfiSub(head(tail(hit)), xaAirRtW1nZip(head(hit), args, null)), pend);
  } else {
    if ((hit === 0n)) {
      const e = xaAirRtW1nNumLookup(head(args), nvec);
      return cons(xaAirRtPalFfiSub(head(tail(e)), xaAirRtW1nZip(head(e), tail(args), null)), pend);
    } else if ((hit === 1n)) {
      const e = xaAirRtW1nNumLookup(head(args), nvec);
      return xaAirRtW1nExpRows(head(e), head(tail(e)), head(tail(args)), null, pend);
    } else if ((hit === 2n)) {
      return xaAirRtW1nExpI64Binds(args, null, pend);
    } else if ((hit === 3n)) {
      return xaAirRtW1nExpStores(head(args), tail(args), null, pend);
    } else if ((hit === 7n)) {
      return xaAirRtW1nExpParams(args, null, pend);
    } else if ((hit === 8n)) {
      return cons(cons(sym("let*"), cons([cons(sym("$x2"), head(args))], tail(args))), pend);
    } else if ((hit === 9n)) {
      return cons(cons(sym("let"), cons([cons(sym("$x2"), head(args))], tail(args))), pend);
    } else if ((hit === 10n)) {
      return xaAirRtW1nExpSets(args, null, pend);
    } else if ((hit === 11n)) {
      return cons([sym("if"), head(args), cons(sym("progn"), tail(args))], pend);
    } else if ((hit === 12n)) {
      return cons(cons(sym("if"), cons([sym("!="), head(args), 0n], tail(args))), pend);
    } else if ((hit === 13n)) {
      return cons(cons(sym("if"), cons([sym("=="), head(args), 0n], tail(args))), pend);
    } else {
      return cons([sym("if"), head(args), cons(sym("tailcall"), tail(args))], pend);
    }
  }
}

/** Iterative tail-recursive S-expression walker expanding w1n template shorthands (O(1) dispatch). */
// local
function xaAirRtW1nWalk(pend: unknown, done: unknown, stk: unknown, nvec: unknown, smap: unknown): unknown {
  if ((pend === null)) {
    const res = reverse(done);
    if ((stk === null)) {
      return res;
    } else {
      const fr = head(stk);
      return xaAirRtW1nWalk(head(fr), cons(res, tail(fr)), tail(stk), nvec, smap);
    }
  } else {
    const el = head(pend);
    const rest = tail(pend);
    if (pairp(el)) {
      const hd = head(el);
      if (numberp(hd)) {
        return xaAirRtW1nWalk(xaAirRtW1nExpandNum(hd, tail(el), rest, nvec), done, stk, nvec, smap);
      } else if (symbolp(hd)) {
        const hit = (smap.get(hd) ?? null);
        if ((hit === null)) {
          return xaAirRtW1nWalk(el, null, cons(cons(rest, done), stk), nvec, smap);
        } else {
          return xaAirRtW1nWalk(xaAirRtW1nExpandSym(hit, tail(el), rest, nvec), done, stk, nvec, smap);
        }
      } else {
        return xaAirRtW1nWalk(el, null, cons(cons(rest, done), stk), nvec, smap);
      }
    } else {
      return xaAirRtW1nWalk(rest, cons(el, done), stk, nvec, smap);
    }
  }
}

/** Normalize a compact noguard routine header (routine name params ret body...) -> full AIR header. */
// local
function xaAirRtW1nNormHdr(r: unknown): unknown {
  const r3 = tail(tail(tail(r)));
  if ((pairp(r3) && al_eq(head(r3), sym("->")))) {
    return r;
  } else {
    return cons(
      sym("routine"),
      cons(
        head(tail(r)),
        cons(
          head(tail(tail(r))),
          cons(sym("->"), cons([head(r3)], cons([sym("attrs"), sym("noguard")], tail(r3))))
        )
      )
    );
  }
}

/** Expand one compact routine entry (full, numeric-template, or compact noguard) into full AIR. */
// local
function xaAirRtW1nExpandOne(it: unknown, nvec: unknown, smap: unknown): unknown {
  const a2 = head(tail(tail(it)));
  const a3 = tail(tail(tail(it)));
  const r = ((pairp(a3) && al_eq(head(a3), sym("->"))) ? it : (numberp(a2) ? (() => {
    const e = xaAirRtW1nNumLookup(a2, nvec);
    return xaAirRtW1nNormHdr(xaAirRtPalFfiSub(head(tail(e)), xaAirRtW1nZip(head(e), cons(head(tail(it)), a3), null)));
  })() : xaAirRtW1nNormHdr(it)));
  return xaAirRtW1nWalk(r, null, null, nvec, smap);
}

/** Tail-recursive inner loop over compact routine entries using prebuilt O(1) nvec and smap. */
// local
function xaAirRtW1nExpandLoop(rs: unknown, nvec: unknown, smap: unknown, acc: unknown): unknown {
  if ((rs === null)) {
    return reverse(acc);
  } else {
    return xaAirRtW1nExpandLoop(tail(rs), nvec, smap, cons(xaAirRtW1nExpandOne(head(rs), nvec, smap), acc));
  }
}

/** Public helper expanding a list of compact routine entries onto acc (reversed) in tail position. */
export function xaAirRtW1nExpandList(rs: unknown, ntbl: unknown, stbl: unknown, acc: unknown): unknown {
  const nvec = xaAirRtW1nFillNmap(ntbl, new Map());
  const smap = xaAirRtW1nMakeSmap(stbl);
  return xaAirRtW1nExpandLoop(rs, nvec, smap, acc);
}

/** Return t if any element of parameter list `ps` is a `($x7 ...)` shorthand (zero allocation). */
// local
function xaAirRtW1nParamsHasX7P(ps: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else {
    const p = head(ps);
    if ((pairp(p) && al_eq(head(p), sym("$x7")))) {
      return true;
    } else {
      return xaAirRtW1nParamsHasX7P(tail(ps));
    }
  }
}

/** Expand any ($x7 x...) shorthand inside a routine parameter list without walking the body. */
// local
function xaAirRtW1nExpParamList(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    if ((pairp(p) && al_eq(head(p), sym("$x7")))) {
      return xaAirRtW1nExpParamList(tail(ps), xaAirRtW1nRevPrepend(xaAirRtW1nExpParams(tail(p), null, null), acc));
    } else {
      return xaAirRtW1nExpParamList(tail(ps), cons(p, acc));
    }
  }
}

/** Build a valid lazy AIR routine header form (routine name params -> rets [attrs] (xa-lazy-rt kind it)) with zero body walk. */
// local
function xaAirRtW1nLazyOne(it: unknown, kind: unknown, nvec: unknown): unknown {
  const nm = head(tail(it));
  const a2 = head(tail(tail(it)));
  const a3 = tail(tail(tail(it)));
  if ((pairp(a3) && al_eq(head(a3), sym("->")))) {
    const rets = head(tail(a3));
    const r5 = tail(tail(a3));
    const at = ((pairp(r5) && pairp(head(r5)) && al_eq(head(head(r5)), sym("attrs"))) ? head(r5) : null);
    const ps = (al_truthy(xaAirRtW1nParamsHasX7P(a2)) ? xaAirRtW1nExpParamList(a2, null) : a2);
    const ltag = [sym("xa-lazy-rt"), kind, it];
    if ((at === null)) {
      return [sym("routine"), nm, ps, sym("->"), rets, ltag];
    } else {
      return [sym("routine"), nm, ps, sym("->"), rets, at, ltag];
    }
  } else {
    const hdr3 = (
      numberp(a2)
        ? (() => {
          const e = xaAirRtW1nNumLookup(a2, ((nvec === null) ? new Map() : nvec));
          const b = head(tail(e));
          const b2 = head(tail(tail(b)));
          const b3 = tail(tail(tail(b)));
          const raw3 = (
            (pairp(b3) && al_eq(head(b3), sym("->")))
              ? (() => {
                const r5 = tail(tail(b3));
                const at = ((pairp(r5) && pairp(head(r5)) && al_eq(head(head(r5)), sym("attrs"))) ? head(r5) : null);
                return [b2, head(tail(b3)), at];
              })()
              : [b2, [head(b3)], [sym("attrs"), sym("noguard")]]
          );
          return xaAirRtPalFfiSub(raw3, xaAirRtW1nZip(head(e), cons(nm, a3), null));
        })()
        : [a2, [head(a3)], [sym("attrs"), sym("noguard")]]
    );
    const p0 = head(hdr3);
    const ps = (al_truthy(xaAirRtW1nParamsHasX7P(p0)) ? xaAirRtW1nExpParamList(p0, null) : p0);
    const rets = head(tail(hdr3));
    const at = head(tail(tail(hdr3)));
    const ltag = [sym("xa-lazy-rt"), kind, it];
    if ((at === null)) {
      return [sym("routine"), nm, ps, sym("->"), rets, ltag];
    } else {
      return [sym("routine"), nm, ps, sym("->"), rets, at, ltag];
    }
  }
}

/** Wrap a list of compact routine entries as zero-body-walk lazy AIR routine forms (tail-recursive). */
// local
function xaAirRtW1nLazyLoop(rs: unknown, kind: unknown, nvec: unknown, acc: unknown): unknown {
  if ((rs === null)) {
    return reverse(acc);
  } else {
    return xaAirRtW1nLazyLoop(tail(rs), kind, nvec, cons(xaAirRtW1nLazyOne(head(rs), kind, nvec), acc));
  }
}

/** Public helper wrapping compact routine entries as lazy AIR forms using O(1) nmap header lookup. */
export function xaAirRtW1nLazyList(rs: unknown, kind: unknown, ntbl: unknown, acc: unknown): unknown {
  const nvec = ((ntbl === null) ? null : xaAirRtW1nFillNmap(ntbl, new Map()));
  return xaAirRtW1nLazyLoop(rs, kind, nvec, acc);
}

/** Index an alist of `(key ...)` template entries into an expected O(1) symbol-keyed map. */
export function xaAirRtW1nIndexTmpls(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    return xaAirRtW1nIndexTmpls(tail(xs), mapPut(m, head(head(xs)), head(xs)));
  }
}

/** Build a lazy routine shell preserving exact `params`, `rets`, and optional `(attrs ...)`. */
// local
function xaAirRtW1nMakeShell(nm: unknown, params: unknown, rets: unknown, attrs: unknown, kind: unknown, it: unknown): unknown {
  const tag = [sym("xa-lazy-rt"), kind, it];
  if ((attrs === null)) {
    return [sym("routine"), nm, params, sym("->"), rets, tag];
  } else {
    return [sym("routine"), nm, params, sym("->"), rets, attrs, tag];
  }
}

/**
 * Public helper wrapping template-based routine parts (hamt-a, hamt-b, pvec) as lazy AIR shells
 * with exact `(params -> rets)` and `(attrs ...)` preserved from `hdr-m` (or from `it` when `hdr-m` is nil).
 */
export function xaAirRtW1nLazyTmplParts(parts: unknown, items: unknown, kind: unknown, hdrM: unknown, acc: unknown): unknown {
  if ((!(items === null))) {
    const it = head(items);
    const r = (
      al_eq(nth(3n, it), sym("->"))
        ? (
          (hdrM === null)
            ? (() => {
              const r5 = tail(tail(tail(tail(tail(it)))));
              const at = ((pairp(r5) && pairp(head(r5)) && al_eq(head(head(r5)), sym("attrs"))) ? head(r5) : null);
              return xaAirRtW1nMakeShell(nth(1n, it), nth(2n, it), nth(4n, it), at, kind, it);
            })()
            : it
        )
        : (() => {
          const h = (hdrM.get(nth(2n, it)) ?? null);
          const _ = (
            (h === null)
              ? (() => { throw new Error("xa-air-rt-w1n-lazy-tmpl-parts: unknown template"); })()
              : null
          );
          const p0 = nth(1n, h);
          const ps = (al_eq(p0, sym("arg0")) ? nth(3n, it) : ((pairp(p0) && al_eq(head(p0), sym("app-p3"))) ? append(tail(p0), [nth(3n, it)]) : ((pairp(p0) && al_eq(head(p0), sym("app-ev"))) ? append(tail(p0), [[nth(3n, it), sym("val")]]) : p0)));
          return xaAirRtW1nMakeShell(nth(1n, it), ps, nth(2n, h), nth(3n, h), kind, it);
        })()
    );
    return xaAirRtW1nLazyTmplParts(parts, tail(items), kind, hdrM, cons(r, acc));
  } else if ((parts === null)) {
    return reverse(acc);
  } else {
    return xaAirRtW1nLazyTmplParts(tail(parts), head(parts), kind, hdrM, acc);
  }
}

/** Expand a single `(xa-lazy-rt kind it)` for `$x*` / `ffi` kinds with expected O(1) map cache (zero hit pair allocs). */
// local
function xaAirRtW1nExpandXCached(kind: unknown, it: unknown, cm: unknown): unknown {
  const s0 = (cm.get("smap") ?? null);
  const smap1 = ((s0 === null) ? xaAirRtW1nMakeSmap(xaAirRtW1nStmpl()) : s0);
  const cm1 = ((s0 === null) ? mapPut(cm, "smap", smap1) : cm);
  const src = (al_eq(kind, sym("ffi")) ? xaAirRtPalFfiExpand(it) : it);
  if (al_eq(kind, sym("w1n"))) {
    const v0 = (cm1.get("w1n") ?? null);
    if ((v0 === null)) {
      const v1 = xaAirRtW1nFillNmap(xaAirRtW1nNtbl(), new Map());
      return cons(xaAirRtW1nExpandOne(src, v1, smap1), mapPut(cm1, "w1n", v1));
    } else {
      return cons(xaAirRtW1nExpandOne(src, v0, smap1), cm1);
    }
  } else if (al_eq(kind, sym("w1d"))) {
    const v0 = (cm1.get("w1d") ?? null);
    if ((v0 === null)) {
      const v1 = xaAirRtW1nFillNmap(xaAirRtW1dBytesNtbl(), new Map());
      return cons(xaAirRtW1nExpandOne(src, v1, smap1), mapPut(cm1, "w1d", v1));
    } else {
      return cons(xaAirRtW1nExpandOne(src, v0, smap1), cm1);
    }
  } else if ((al_eq(kind, sym("w2p")) || al_eq(kind, sym("ffi")))) {
    const v0 = (cm1.get("emp") ?? null);
    if ((v0 === null)) {
      const v1 = new Map();
      return cons(xaAirRtW1nExpandOne(src, v1, smap1), mapPut(cm1, "emp", v1));
    } else {
      return cons(xaAirRtW1nExpandOne(src, v0, smap1), cm1);
    }
  } else {
    throw new Error("xa-air-rt-w1n: unknown lazy routine kind");
  }
}

/**
 * Expand a single (xa-lazy-rt kind it) marker with an immutable map cache.
 * Returns `(expanded-form . updated-cache)`, indexing each lookup table at most once (zero throwaway pairs on hits).
 */
export function xaAirRtW1nExpandLazyTagCached(ltag: unknown, cache: unknown): unknown {
  const kind = head(tail(ltag));
  const it = head(tail(tail(ltag)));
  const cm = ((cache === null) ? new Map() : cache);
  if (al_eq(kind, sym("w1f"))) {
    const v0 = (cm.get("w1f") ?? null);
    if ((v0 === null)) {
      const v1 = xaAirRtW1fTmpls();
      return cons(xaAirRtW1fExpandOne(it, v1), mapPut(cm, "w1f", v1));
    } else {
      return cons(xaAirRtW1fExpandOne(it, v0), cm);
    }
  } else if ((al_eq(kind, sym("hamt-a")) || al_eq(kind, sym("hamt-a3")))) {
    const v0 = (cm.get("hamt-a") ?? null);
    const p3 = al_eq(kind, sym("hamt-a3"));
    if ((v0 === null)) {
      const v1 = xaAirRtW1dHamtATmplsCtx();
      return cons(xaAirRtW1dHamtAExpandOne(it, v1, p3), mapPut(cm, "hamt-a", v1));
    } else {
      return cons(xaAirRtW1dHamtAExpandOne(it, v0, p3), cm);
    }
  } else if (al_eq(kind, sym("hamt-b"))) {
    const v0 = (cm.get("hamt-b") ?? null);
    if ((v0 === null)) {
      const v1 = xaAirRtW1dHamtBTmpls();
      return cons(xaAirRtW1dHamtBExpandOne(it, v1), mapPut(cm, "hamt-b", v1));
    } else {
      return cons(xaAirRtW1dHamtBExpandOne(it, v0), cm);
    }
  } else if (al_eq(kind, sym("pvec"))) {
    const v0 = (cm.get("pvec") ?? null);
    if ((v0 === null)) {
      const v1 = xaAirRtW1dPvecTmpls();
      return cons(xaAirRtW1dPvecExpandOne(it, v1), mapPut(cm, "pvec", v1));
    } else {
      return cons(xaAirRtW1dPvecExpandOne(it, v0), cm);
    }
  } else if (al_eq(kind, sym("parse-one"))) {
    return cons(head(xaStdParseLisp(it)), cm);
  } else if (al_eq(kind, sym("x64-ew"))) {
    return cons(xaAirRtW1dX64EwExpandOne(it), cm);
  } else {
    return xaAirRtW1nExpandXCached(kind, it, cm);
  }
}

/** Expand a single (xa-lazy-rt kind it) marker into its full AIR routine form. */
export function xaAirRtW1nExpandLazyTag(ltag: unknown): unknown {
  return head(xaAirRtW1nExpandLazyTagCached(ltag, null));
}

/** Public helper extracting the lazy tag (xa-lazy-rt kind it) from a routine form, or nil if already expanded. */
export function xaAirRtW1nFormLazyTag(f: unknown): unknown {
  if ((pairp(f) && al_eq(head(f), sym("routine")))) {
    const r5 = tail(tail(tail(tail(tail(f)))));
    if ((r5 === null)) {
      return null;
    } else {
      const b0 = (
        (pairp(head(r5)) && al_eq(head(head(r5)), sym("attrs")))
          ? (pairp(tail(r5)) ? head(tail(r5)) : null)
          : head(r5)
      );
      if ((pairp(b0) && al_eq(head(b0), sym("xa-lazy-rt")))) {
        return b0;
      } else {
        return null;
      }
    }
  } else {
    return null;
  }
}

/** Cached variant of `xa-air-rt-w1n-expand-if-lazy`: returns `(expanded-form . updated-cache)`. */
export function xaAirRtW1nExpandIfLazyCached(f: unknown, cache: unknown): unknown {
  const lt = xaAirRtW1nFormLazyTag(f);
  if ((lt === null)) {
    return cons(f, cache);
  } else {
    return xaAirRtW1nExpandLazyTagCached(lt, cache);
  }
}

/** If `f` is a lazy compact routine form, expand it into full AIR; otherwise return `f` unchanged. */
export function xaAirRtW1nExpandIfLazy(f: unknown): unknown {
  return head(xaAirRtW1nExpandIfLazyCached(f, null));
}

/** Cached variant of `xa-air-rt-w1n-expand-lazy-body`: returns `(expanded-body . updated-cache)`. */
export function xaAirRtW1nExpandLazyBodyCached(b: unknown, cache: unknown): unknown {
  if ((pairp(b) && pairp(head(b)) && al_eq(head(head(b)), sym("xa-lazy-rt")))) {
    const res = xaAirRtW1nExpandLazyTagCached(head(b), cache);
    const full = head(res);
    const r5 = tail(tail(tail(tail(tail(full)))));
    return cons(
      ((pairp(r5) && pairp(head(r5)) && al_eq(head(head(r5)), sym("attrs"))) ? tail(r5) : r5),
      tail(res)
    );
  } else {
    return cons(b, cache);
  }
}

/** If raw routine body `b` is a lazy marker `((xa-lazy-rt kind it))`, expand and return its full AIR body list. */
export function xaAirRtW1nExpandLazyBody(b: unknown): unknown {
  return head(xaAirRtW1nExpandLazyBodyCached(b, null));
}

/** Tail loop expanding lazy routine forms in `fs` while building smap and nvecs at most once on demand. */
// local
function xaAirRtW1nExpandLazyFormsLoop(fs: unknown, acc: unknown, cache: unknown): unknown {
  if ((fs === null)) {
    return reverse(acc);
  } else {
    const f = head(fs);
    const lt = xaAirRtW1nFormLazyTag(f);
    if ((lt === null)) {
      return xaAirRtW1nExpandLazyFormsLoop(tail(fs), cons(f, acc), cache);
    } else {
      const res = xaAirRtW1nExpandLazyTagCached(lt, cache);
      return xaAirRtW1nExpandLazyFormsLoop(tail(fs), cons(head(res), acc), tail(res));
    }
  }
}

/** Expand any lazy routine forms in `fs` onto `acc` (reversed) in tail position. */
export function xaAirRtW1nExpandLazyForms(fs: unknown, acc: unknown): unknown {
  return xaAirRtW1nExpandLazyFormsLoop(fs, acc, null);
}

/** Numeric AIR routine/sub-form templates (part 1). */
// local
function xaAirRtW1nNtmpl1(): unknown {
  return [
    [
      0n,
      [sym("__name__"), sym("__slow__"), sym("__body__")],
      [
        sym("routine"),
        sym("__name__"),
        [[sym("a"), sym("val")], [sym("b"), sym("val")]],
        sym("val"),
        [
          sym("$x9"),
          [sym("wa"), [sym("val->i64"), sym("a")], sym("wb"), [sym("val->i64"), sym("b")]],
          [
            sym("let"),
            [[sym("fa"), sym("f64"), [sym("f"), 0.0]], [sym("fb"), sym("f64"), [sym("f"), 0.0]]],
            [
              sym("$x1"),
              20n,
              [[sym("wa"), sym("fa"), sym("__slow__")], [sym("wb"), sym("fb"), sym("__slow__")]]
            ],
            sym("__body__")
          ]
        ]
      ]
    ],
    [
      1n,
      [sym("__name__"), sym("__body__")],
      [
        sym("routine"),
        sym("__name__"),
        [[sym("a"), sym("val")], [sym("b"), sym("val")]],
        sym("val"),
        [
          sym("let"),
          [
            [sym("fa"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("a")]],
            [sym("fb"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("b")]]
          ],
          sym("__body__")
        ]
      ]
    ],
    [
      2n,
      [sym("__name__"), sym("__op__")],
      [
        sym("routine"),
        sym("__name__"),
        [[sym("a"), sym("val")]],
        sym("val"),
        [
          sym("let"),
          [[sym("fa"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("a")]]],
          [sym("$x27"), [sym("__op__"), sym("fa")]]
        ]
      ]
    ],
    [
      3n,
      [sym("__name__"), sym("__mode__")],
      [
        sym("routine"),
        sym("__name__"),
        [[sym("x"), sym("f64")]],
        sym("f64"),
        [sym("tailcall"), "rt_soft_f64_round", sym("x"), sym("__mode__")]
      ]
    ],
    [
      4n,
      [sym("__name__"), sym("__ty__"), sym("__n__"), sym("__c0__")],
      [
        sym("routine"),
        sym("__name__"),
        [[sym("a"), sym("__ty__")], [sym("b"), sym("__ty__")], [sym("c"), sym("__ty__")]],
        sym("__ty__"),
        [
          sym("impl"),
          [
            sym("$x1"),
            sym("__c0__"),
            [
              [sym("x86-64"), sym("__n__"), 0n],
              [sym("wasm32"), sym("__n__"), 2n],
              [sym("portable"), sym("__n__"), 1n]
            ]
          ]
        ]
      ]
    ],
    [
      5n,
      [sym("__name__"), sym("__fn__"), sym("__ty__"), sym("__n__"), sym("__w__")],
      [
        sym("routine"),
        sym("__name__"),
        [[sym("$x7"), sym("buf")]],
        sym("i64"),
        [
          sym("$x9"),
          [sym("i"), 0n],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("__n__")],
            [
              sym("$x9"),
              [sym("off"), [sym("*"), sym("i"), sym("__w__")]],
              [
                sym("store"),
                sym("__ty__"),
                [sym("i64->ptr"), sym("buf")],
                sym("off"),
                [
                  sym("call"),
                  sym("__fn__"),
                  [sym("load"), sym("__ty__"), [sym("i64->ptr"), sym("buf")], sym("off")],
                  [sym("load"), sym("__ty__"), [sym("i64->ptr"), sym("buf")], [sym("+"), sym("off"), 16n]],
                  [sym("load"), sym("__ty__"), [sym("i64->ptr"), sym("buf")], [sym("+"), sym("off"), 32n]]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ]
        ],
        [sym("ret"), sym("buf")]
      ]
    ],
    [
      6n,
      [sym("__name__"), sym("__tg__"), sym("__v__"), sym("__ty__"), sym("__fn__")],
      [
        sym("routine"),
        sym("__name__"),
        [[sym("s"), sym("val")], [sym("idx"), sym("val")]],
        sym("val"),
        [
          sym("$x9"),
          [sym("ws"), [sym("val->i64"), sym("s")], sym("wi"), [sym("val->i64"), sym("idx")]],
          [
            sym("$x11"),
            [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
            [sym("call-void"), "rt_err_not_num"],
            [sym("ret"), [null]]
          ],
          [
            sym("$x11"),
            [sym("!="), [sym("and"), sym("ws"), 7n], 5n],
            [sym("call-void"), "rt_err_type"],
            [sym("ret"), [null]]
          ],
          [
            sym("$x9"),
            [sym("hdr"), [sym("$x6"), [sym("-"), sym("ws"), 5n], 0n]],
            [
              sym("$x11"),
              [sym("!="), [sym("and"), sym("hdr"), 248n], sym("__tg__")],
              [sym("call-void"), "rt_err_type"],
              [sym("ret"), [null]]
            ],
            [
              sym("$x8"),
              [
                sym("i"),
                [sym("sar"), sym("wi"), 3n],
                sym("n"),
                [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 8n], 3n]
              ],
              [sym("$x15"), [sym("<"), sym("i"), 0n], sym("i"), [sym("+"), sym("i"), sym("n")]],
              [
                sym("$x11"),
                [sym("or"), [sym("<"), sym("i"), 0n], [sym(">="), sym("i"), sym("n")]],
                [sym("call-void"), "rt_prim_oob"],
                [sym("ret"), [null]]
              ],
              [
                sym("$x13"),
                sym("i"),
                [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 8n]]
              ],
              [
                sym("let"),
                [
                  [
                    sym("__v__"),
                    sym("__ty__"),
                    [
                      sym("load"),
                      sym("__ty__"),
                      [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]],
                      [sym("+"), 8n, [sym("*"), sym("i"), 8n]]
                    ]
                  ]
                ],
                [sym("tailcall"), sym("__fn__"), sym("__v__")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      7n,
      [sym("__name__"), sym("__params__"), sym("__n__"), sym("__fn__"), sym("__a__")],
      [
        sym("routine"),
        sym("__name__"),
        sym("__params__"),
        sym("->"),
        [sym("f64")],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("__n__"), 1n]]
        ],
        [
          sym("$x9"),
          [sym("has_avx"), [sym("$x6"), [sym("sym-addr"), "rt_has_avx2_fma"], 0n]],
          [
            sym("$x16"),
            [sym("<"), sym("__n__"), 16384n],
            sym("__fn__"),
            [sym("$x1"), 25n, sym("__a__")],
            0n,
            sym("__n__"),
            sym("has_avx")
          ],
          [
            sym("let*"),
            [
              [sym("ch"), sym("i64"), [sym("and"), [sym("shr"), sym("__n__"), 2n], -8n]],
              [
                sym("c0"),
                sym("f64"),
                [sym("call"), sym("__fn__"), [sym("$x1"), 25n, sym("__a__")], 0n, sym("ch"), sym("has_avx")]
              ],
              [
                sym("c1"),
                sym("f64"),
                [sym("call"), sym("__fn__"), [sym("$x1"), 25n, sym("__a__")], sym("ch"), sym("ch"), sym("has_avx")]
              ],
              [
                sym("c2"),
                sym("f64"),
                [
                  sym("call"),
                  sym("__fn__"),
                  [sym("$x1"), 25n, sym("__a__")],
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
                  sym("__fn__"),
                  [sym("$x1"), 25n, sym("__a__")],
                  sym("s3"),
                  [sym("-"), sym("__n__"), sym("s3")],
                  sym("has_avx")
                ]
              ]
            ],
            [
              sym("ret"),
              [sym("fadd"), [sym("fadd"), sym("c0"), sym("c1")], [sym("fadd"), sym("c2"), sym("c3")]]
            ]
          ]
        ]
      ]
    ],
    [
      8n,
      [sym("__name__"), sym("__a__"), sym("__b__"), sym("__c0__")],
      [
        sym("routine"),
        sym("__name__"),
        [[sym("$x7"), sym("w0"), sym("q")]],
        sym("i64"),
        [sym("$x1"), 25n, sym("__a__")],
        [
          sym("$x8"),
          [
            sym("lz"),
            [sym("clz"), sym("w0")],
            sym("w"),
            [sym("shl"), sym("w0"), sym("lz")],
            sym("exp2_base"),
            0n,
            sym("elo"),
            0n,
            sym("ehi"),
            0n
          ],
          [sym("if"), [sym(">="), sym("q"), 0n], sym("__b__"), sym("__c0__")],
          [
            sym("$x8"),
            [
              sym("hi_w"),
              [sym("$x28"), sym("ehi"), 3n, [sym("shr"), sym("elo"), 61n]],
              sym("lo_w"),
              [sym("shl"), sym("elo"), 3n],
              sym("p0_hi"),
              [sym("umulh"), sym("w"), sym("lo_w")],
              sym("p1_lo"),
              [sym("*"), sym("w"), sym("hi_w")],
              sym("p1_hi"),
              [sym("umulh"), sym("w"), sym("hi_w")],
              sym("mid_sum"),
              [sym("+"), sym("p1_lo"), sym("p0_hi")],
              sym("carry"),
              [sym("$x25"), [sym("u<"), sym("mid_sum"), sym("p1_lo")]],
              sym("upper"),
              [sym("+"), sym("p1_hi"), sym("carry")],
              sym("u_low9"),
              [sym("and"), sym("upper"), 511n]
            ],
            [
              sym("$x14"),
              [sym("and"), [sym("=="), sym("u_low9"), 511n], [sym("u>="), sym("mid_sum"), -16n]],
              -1n
            ],
            [sym("$x14"), [sym("and"), [sym("=="), sym("u_low9"), 0n], [sym("u<"), sym("mid_sum"), 16n]], -1n],
            [
              sym("$x8"),
              [
                sym("msb"),
                [sym("shr"), sym("upper"), 63n],
                sym("bexp"),
                [sym("$x40"), sym("exp2_base"), sym("msb"), 1075n]
              ],
              [sym("$x14"), [sym("<="), sym("bexp"), 0n], -1n],
              [
                sym("$x8"),
                [
                  sym("mant"),
                  [sym("shr"), sym("upper"), [sym("+"), 9n, sym("msb")]],
                  sym("half_bit"),
                  [sym("and"), sym("mant"), 1n]
                ],
                [sym("set!"), sym("mant"), [sym("shr"), [sym("+"), sym("mant"), sym("half_bit")], 1n]],
                [
                  sym("$x11"),
                  [sym("!="), [sym("shr"), sym("mant"), 53n], 0n],
                  [sym("set!"), sym("mant"), [sym("shr"), sym("mant"), 1n]],
                  [sym("$x23"), sym("bexp"), 1n]
                ],
                [sym("$x14"), [sym(">="), sym("bexp"), 2047n], 9218868437227405312n],
                [sym("ret"), [sym("$x28"), sym("bexp"), 52n, [sym("and"), sym("mant"), 4503599627370495n]]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      9n,
      [sym("__name__"), sym("__params__"), sym("__ty__"), sym("__a__"), sym("__ret__")],
      [
        sym("routine"),
        sym("__name__"),
        sym("__params__"),
        sym("->"),
        [sym("__ty__")],
        [sym("attrs"), sym("noguard"), sym("noreturn")],
        sym("__a__"),
        [sym("ret"), sym("__ret__")]
      ]
    ],
    [
      10n,
      [sym("__name__"), sym("__params__"), sym("__n__"), sym("__a__"), sym("__body__")],
      [
        sym("routine"),
        sym("__name__"),
        sym("__params__"),
        sym("->"),
        [sym("val")],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("__n__"), 1n]]
        ],
        [
          sym("let*"),
          [
            [
              sym("$x2"),
              sym("totb"),
              [sym("+"), 16n, [sym("*"), sym("__n__"), 8n]],
              sym("p"),
              [sym("call"), "rt_alloc", sym("totb")]
            ],
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
            [sym("$x1"), 25n, sym("__a__")]
          ],
          [sym("$x3"), sym("pp"), 0n, [sym("$x28"), sym("totb"), 8n, 56n], 8n, sym("__n__")],
          [sym("$x1"), 25n, sym("__body__")]
        ]
      ]
    ]
  ];
}

/** Numeric AIR routine/sub-form templates (part 2). */
// local
function xaAirRtW1nNtmpl2(): unknown {
  return [
    [
      20n,
      [sym("__w__"), sym("__f__"), sym("__slow__")],
      [
        [
          sym("$x13"),
          [sym("and"), sym("__w__"), 7n],
          [sym("set!"), sym("__f__"), [sym("i64->f64"), [sym("sar"), sym("__w__"), 3n]]],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), [sym("and"), sym("__w__"), 7n], 5n],
              [sym("=="), [sym("$x42"), sym("__w__")], 216n]
            ],
            [
              sym("set!"),
              sym("__f__"),
              [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), sym("__w__"), 5n]], 8n]
            ],
            [sym("tailcall"), sym("__slow__"), sym("a"), sym("b")]
          ]
        ]
      ]
    ],
    [21n, [sym("__op__")], [sym("$x27"), [sym("__op__"), sym("fa"), sym("fb")]]],
    [
      22n,
      [sym("__op__")],
      [sym("ret"), [sym("if"), [sym("__op__"), sym("fa"), sym("fb")], [sym("true")], [null]]]
    ],
    [
      23n,
      [sym("__a__"), sym("__n__"), sym("__mode__")],
      [
        [
          sym("__a__"),
          [
            sym("ret"),
            [
              sym("bits->f64"),
              [
                sym("call"),
                "rt_fmx_soft_core",
                [sym("f64->bits"), sym("a")],
                [sym("f64->bits"), sym("b")],
                [sym("f64->bits"), sym("c")],
                52n,
                sym("__n__"),
                sym("__mode__")
              ]
            ]
          ]
        ]
      ]
    ],
    [
      24n,
      [sym("__a__"), sym("__n__"), sym("__mode__")],
      [
        [
          sym("__a__"),
          [
            sym("ret"),
            [
              sym("bits->f32"),
              [
                sym("trunc"),
                sym("i32"),
                [
                  sym("call"),
                  "rt_fmx_soft_core",
                  [sym("zext"), sym("i64"), [sym("f32->bits"), sym("a")]],
                  [sym("zext"), sym("i64"), [sym("f32->bits"), sym("b")]],
                  [sym("zext"), sym("i64"), [sym("f32->bits"), sym("c")]],
                  23n,
                  sym("__n__"),
                  sym("__mode__")
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [25n, [sym("__v__")], [sym("__v__")]],
    [
      26n,
      [
        sym("__a__"),
        sym("__r1__"),
        sym("__r2__"),
        sym("__r3__"),
        sym("__p1__"),
        sym("__p2__"),
        sym("__v__")
      ],
      [
        [
          sym("$x2"),
          sym("__r1__"),
          [sym("$x19"), sym("__a__"), 109951163n, 40n],
          sym("__r2__"),
          [sym("$x20"), sym("__r1__"), [sym("$x18"), sym("__a__"), sym("__r1__"), 10000n], 32n],
          sym("__r3__"),
          [sym("and"), [sym("$x19"), sym("__r2__"), 10486n, 20n], 545460846719n],
          sym("__p1__"),
          [sym("+"), [sym("shl"), sym("__r2__"), 16n], [sym("*"), sym("__r3__"), -6553599n]],
          sym("__p2__"),
          [sym("and"), [sym("$x19"), sym("__p1__"), 103n, 10n], 4222189076152335n],
          sym("__v__"),
          [
            sym("$x40"),
            [sym("shl"), sym("__p1__"), 8n],
            [sym("*"), sym("__p2__"), -2559n],
            3472328296227680304n
          ]
        ]
      ]
    ],
    [
      27n,
      [sym("__a__"), sym("__v__")],
      [
        [
          sym("$x1"),
          26n,
          [[sym("__a__"), sym("sw_h"), sym("sw_v"), sym("sw_t"), sym("sw_w"), sym("sw_d"), sym("__v__")]]
        ]
      ]
    ],
    [
      33n,
      [sym("__w__"), sym("__fn__")],
      [
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("__w__"), 7n], 5n],
            [sym("!="), [sym("$x42"), sym("__w__")], 56n]
          ],
          sym("__fn__"),
          sym("__w__")
        ]
      ]
    ],
    [
      36n,
      [sym("__a__"), sym("__r2__"), sym("__r1__"), sym("__r__")],
      [
        [
          sym("$x2"),
          sym("__r2__"),
          [sym("*"), sym("__a__"), sym("ehi")],
          sym("__r1__"),
          [sym("umulh"), sym("__a__"), sym("ehi")],
          sym("__r__"),
          [sym("+"), sym("__r2__"), [sym("umulh"), sym("__a__"), sym("elo")]]
        ]
      ]
    ],
    [
      52n,
      [sym("__a__"), sym("__b__"), sym("__n__")],
      [
        [
          sym("$x9"),
          [sym("qvp"), sym("__a__"), sym("qvm"), sym("__b__")],
          [
            sym("$x11"),
            [sym("u>"), sym("qvp"), sym("qvm")],
            [sym("$x10"), sym("vp"), sym("qvp"), sym("vm"), sym("qvm")],
            [sym("$x23"), sym("jf"), sym("__n__")]
          ]
        ]
      ]
    ],
    [
      55n,
      [sym("__fn__"), sym("__tg__"), sym("__len__"), sym("__body__")],
      [
        [
          sym("if"),
          [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
          sym("__fn__")
        ],
        [sym("hp-set"), sym("end")],
        [
          sym("let"),
          [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]]],
          [sym("$x3"), sym("p"), 0n, sym("__tg__"), 8n, sym("__len__")],
          [sym("$x1"), 25n, sym("__body__")],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2n]]]
        ]
      ]
    ],
    [
      63n,
      [sym("__a__")],
      [[sym("store"), sym("i8"), sym("buf"), sym("out"), sym("__a__")], [sym("$x23"), sym("out"), 1n]]
    ],
    [
      65n,
      [sym("__a__"), sym("__b__")],
      [[sym("$x14"), [sym("u>"), sym("__a__"), sym("inf")], [sym("or"), sym("__b__"), sym("quiet")]]]
    ],
    [
      66n,
      [sym("__a__"), sym("__b__")],
      [
        [
          sym("$x14"),
          [
            sym("and"),
            [sym("u>"), sym("__a__"), sym("inf")],
            [sym("=="), [sym("and"), sym("__b__"), sym("quiet")], 0n]
          ],
          [sym("or"), sym("__b__"), sym("quiet")]
        ]
      ]
    ],
    [
      67n,
      [sym("__a__"), sym("__b__")],
      [[sym("$x14"), [sym("u>"), sym("__a__"), sym("inf")], sym("__b__")]]
    ],
    [
      80n,
      [sym("__a__"), sym("__b__"), sym("__c0__"), sym("__c1__"), sym("__op__")],
      [
        [
          sym("while"),
          [sym("__a__"), sym("k"), sym("__b__")],
          [sym("set!"), sym("x"), [sym("__c0__"), sym("x"), sym("__c1__")]],
          [sym("set!"), sym("k"), [sym("__op__"), sym("k"), sym("__b__")]]
        ]
      ]
    ]
  ];
}

/** Symbol shorthand AIR templates (part 1). */
// local
function xaAirRtW1nStmpl1(): unknown {
  return [
    [
      sym("$x4"),
      [sym("__dp__"), sym("__n__"), sym("__v__")],
      [sym("store"), sym("i8"), sym("__dp__"), sym("__n__"), [sym("trunc"), sym("i8"), sym("__v__")]]
    ],
    [
      sym("$x5"),
      [sym("__p__"), sym("__a__")],
      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("__p__"), sym("__a__")]]
    ],
    [
      sym("$x6"),
      [sym("__p__"), sym("__a__")],
      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("__p__")], sym("__a__")]
    ],
    [sym("$x14"), [sym("__a__"), sym("__b__")], [sym("if"), sym("__a__"), [sym("ret"), sym("__b__")]]],
    [
      sym("$x15"),
      [sym("__a__"), sym("__b__"), sym("__c0__")],
      [sym("if"), sym("__a__"), [sym("set!"), sym("__b__"), sym("__c0__")]]
    ],
    [
      sym("$x17"),
      [sym("__a__"), sym("__b__"), sym("__c0__")],
      [sym("shr"), [sym("umulh"), sym("__a__"), sym("__b__")], sym("__c0__")]
    ],
    [
      sym("$x18"),
      [sym("__a__"), sym("__b__"), sym("__c0__")],
      [sym("-"), sym("__a__"), [sym("*"), sym("__b__"), sym("__c0__")]]
    ],
    [
      sym("$x19"),
      [sym("__a__"), sym("__b__"), sym("__c0__")],
      [sym("shr"), [sym("*"), sym("__a__"), sym("__b__")], sym("__c0__")]
    ],
    [
      sym("$x20"),
      [sym("__a__"), sym("__b__"), sym("__c0__")],
      [sym("or"), sym("__a__"), [sym("shl"), sym("__b__"), sym("__c0__")]]
    ],
    [
      sym("$x21"),
      [sym("__a__"), sym("__b__"), sym("__c0__")],
      [sym("and"), [sym("shr"), sym("__a__"), sym("__b__")], sym("__c0__")]
    ],
    [
      sym("$x22"),
      [sym("__a__"), sym("__b__"), sym("__c0__")],
      [sym("+"), [sym("*"), sym("__a__"), sym("__b__")], sym("__c0__")]
    ],
    [
      sym("$x23"),
      [sym("__v__"), sym("__a__")],
      [sym("set!"), sym("__v__"), [sym("+"), sym("__v__"), sym("__a__")]]
    ],
    [
      sym("$x24"),
      [sym("__v__"), sym("__a__")],
      [sym("set!"), sym("__v__"), [sym("-"), sym("__v__"), sym("__a__")]]
    ],
    [sym("$x25"), [sym("__a__")], [sym("select"), sym("__a__"), 1n, 0n]],
    [sym("$x27"), [sym("__a__")], [sym("tailcall"), "rt_f64_box", sym("__a__")]],
    [
      sym("$x28"),
      [sym("__a__"), sym("__b__"), sym("__c0__")],
      [sym("or"), [sym("shl"), sym("__a__"), sym("__b__")], sym("__c0__")]
    ],
    [
      sym("$x29"),
      [sym("__p__"), sym("__a__")],
      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("__p__"), sym("__a__")]]
    ],
    [
      sym("$x30"),
      [sym("__a__")],
      [
        sym("load"),
        sym("i16"),
        [sym("i64->ptr"), [sym("+"), sym("tbl_i"), [sym("shl"), sym("__a__"), 1n]]],
        0n
      ]
    ],
    [
      sym("$x31"),
      [sym("__a__"), sym("__dp__"), sym("__n__")],
      [
        sym("let*"),
        [[sym("$x1"), 27n, [[sym("__a__"), sym("d8_w")]]]],
        [sym("store"), sym("i64"), sym("__dp__"), sym("__n__"), sym("d8_w")]
      ]
    ],
    [
      sym("$x32"),
      [sym("__a__"), sym("__dp__")],
      [
        sym("if"),
        [sym("u<"), sym("__a__"), 100n],
        [
          sym("if"),
          [sym("u<"), sym("__a__"), 10n],
          [sym("$x4"), sym("__dp__"), 0n, [sym("+"), sym("__a__"), 48n]],
          [sym("store"), sym("i16"), sym("__dp__"), 0n, [sym("$x30"), sym("__a__")]]
        ],
        [
          sym("$x8"),
          [
            sym("d4_h"),
            [sym("$x19"), sym("__a__"), 5243n, 19n],
            sym("d4_l"),
            [sym("$x18"), sym("__a__"), sym("d4_h"), 100n]
          ],
          [
            sym("if"),
            [sym("u<"), sym("d4_h"), 10n],
            [
              sym("progn"),
              [sym("$x4"), sym("__dp__"), 0n, [sym("+"), sym("d4_h"), 48n]],
              [sym("store"), sym("i16"), sym("__dp__"), 1n, [sym("$x30"), sym("d4_l")]]
            ],
            [
              sym("progn"),
              [sym("store"), sym("i16"), sym("__dp__"), 0n, [sym("$x30"), sym("d4_h")]],
              [sym("store"), sym("i16"), sym("__dp__"), 2n, [sym("$x30"), sym("d4_l")]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("$x33"),
      [sym("__a__"), sym("__op__")],
      [
        sym("if"),
        [sym("u<"), sym("__a__"), 10000n],
        [
          sym("if"),
          [sym("u<"), sym("__a__"), 100n],
          [sym("__op__"), [sym("u<"), sym("__a__"), 10n], 1n, 2n],
          [sym("__op__"), [sym("u<"), sym("__a__"), 1000n], 3n, 4n]
        ],
        [
          sym("if"),
          [sym("u<"), sym("__a__"), 1000000n],
          [sym("__op__"), [sym("u<"), sym("__a__"), 100000n], 5n, 6n],
          [sym("__op__"), [sym("u<"), sym("__a__"), 10000000n], 7n, 8n]
        ]
      ]
    ],
    [
      sym("$x34"),
      [sym("__a__")],
      [
        sym("if"),
        [sym("u<"), sym("__a__"), 100n],
        [sym("select"), [sym("u<"), sym("__a__"), 10n], 1n, 2n],
        [sym("select"), [sym("u<"), sym("__a__"), 1000n], 3n, 4n]
      ]
    ],
    [
      sym("$x35"),
      [sym("__r__"), sym("__r1__"), sym("__r2__")],
      [
        sym("or"),
        [sym("shr"), sym("__r__"), sym("jj")],
        [
          sym("shl"),
          [sym("+"), sym("__r1__"), [sym("$x25"), [sym("u<"), sym("__r__"), sym("__r2__")]]],
          sym("sh")
        ]
      ]
    ],
    [
      sym("$x37"),
      [sym("__v__"), sym("__w__")],
      [
        sym("while"),
        [sym("or"), [sym(">"), sym("__v__"), 0n], [sym("=="), sym("__w__"), 24n]],
        [
          sym("$x9"),
          [sym("q"), [sym("$x17"), sym("__v__"), sym("m10"), 3n]],
          [sym("$x24"), sym("__w__"), 1n],
          [sym("$x4"), sym("digs"), sym("__w__"), [sym("+"), [sym("$x18"), sym("__v__"), sym("q"), 10n], 48n]],
          [sym("set!"), sym("__v__"), sym("q")]
        ]
      ]
    ],
    [
      sym("$x39"),
      [sym("__fn__"), sym("__n__"), sym("__body__")],
      [
        sym("$x8"),
        [sym("cur"), [sym("hp-get")], sym("nxt"), [sym("+"), sym("cur"), sym("totb")]],
        [
          sym("if"),
          [sym("or"), [sym("u<"), sym("nxt"), sym("cur")], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
          sym("__fn__")
        ],
        [sym("hp-set"), sym("nxt")],
        [
          sym("$x3"),
          [sym("i64->ptr"), sym("cur")],
          0n,
          [sym("$x28"), sym("totb"), 8n, 56n],
          8n,
          sym("__n__")
        ],
        [sym("$x1"), 25n, sym("__body__")]
      ]
    ],
    [
      sym("$x40"),
      [sym("__a__"), sym("__b__"), sym("__c0__")],
      [sym("+"), [sym("+"), sym("__a__"), sym("__b__")], sym("__c0__")]
    ],
    [sym("$x42"), [sym("__w__")], [sym("and"), [sym("$x6"), [sym("-"), sym("__w__"), 5n], 0n], 248n]],
    [
      sym("$x45"),
      [sym("__p__"), sym("__a__"), sym("__v__")],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("__p__")], sym("__a__"), sym("__v__")]
    ],
    [
      sym("$x48"),
      [sym("__p__"), sym("__a__"), sym("__v__")],
      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("__p__")], sym("__a__"), sym("__v__")]
    ],
    [
      sym("$x50"),
      [sym("__p__"), sym("__a__"), sym("__v__")],
      [sym("store"), sym("val"), [sym("i64->ptr"), sym("__p__")], sym("__a__"), sym("__v__")]
    ],
    [
      sym("$x51"),
      [sym("__p__"), sym("__a__"), sym("__v__")],
      [sym("store"), sym("i32"), [sym("i64->ptr"), sym("__p__")], sym("__a__"), sym("__v__")]
    ]
  ];
}

/** Compact f64 ops and u64 format routines (part 1). */
// local
function xaAirRtW1nGrpa1(): unknown {
  return [
    [sym("routine"), "rt_b_f64_add", 0n, "rt_w1n_f64_add_slow", [sym("$x0"), 21n, sym("fadd")]],
    [sym("routine"), "rt_w1n_f64_add_slow", 1n, [sym("$x0"), 21n, sym("fadd")]],
    [sym("routine"), "rt_b_f64_sub", 0n, "rt_w1n_f64_sub_slow", [sym("$x0"), 21n, sym("fsub")]],
    [sym("routine"), "rt_w1n_f64_sub_slow", 1n, [sym("$x0"), 21n, sym("fsub")]],
    [sym("routine"), "rt_b_f64_mul", 0n, "rt_w1n_f64_mul_slow", [sym("$x0"), 21n, sym("fmul")]],
    [sym("routine"), "rt_w1n_f64_mul_slow", 1n, [sym("$x0"), 21n, sym("fmul")]],
    [sym("routine"), "rt_b_f64_div", 0n, "rt_w1n_f64_div_slow", [sym("$x0"), 21n, sym("fdiv")]],
    [sym("routine"), "rt_w1n_f64_div_slow", 1n, [sym("$x0"), 21n, sym("fdiv")]],
    [sym("routine"), "rt_b_f64_lt", 0n, "rt_w1n_f64_lt_slow", [sym("$x0"), 22n, sym("f<")]],
    [sym("routine"), "rt_w1n_f64_lt_slow", 1n, [sym("$x0"), 22n, sym("f<")]],
    [sym("routine"), "rt_b_f64_gt", 0n, "rt_w1n_f64_gt_slow", [sym("$x0"), 22n, sym("f>")]],
    [sym("routine"), "rt_w1n_f64_gt_slow", 1n, [sym("$x0"), 22n, sym("f>")]],
    [sym("routine"), "rt_b_f64_eq", 0n, "rt_w1n_f64_eq_slow", [sym("$x0"), 22n, sym("f==")]],
    [sym("routine"), "rt_w1n_f64_eq_slow", 1n, [sym("$x0"), 22n, sym("f==")]],
    [
      sym("routine"),
      "rt_b_f64_vec_sum_u",
      [[sym("v"), sym("val")]],
      sym("f64"),
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
        [sym("$x1"), 33n, [[sym("w"), "rt_w1n_err_not_f64v_f64"]]],
        [
          sym("let"),
          [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]]],
          [
            sym("$x16"),
            [sym("or"), [sym(">="), sym("n"), 16384n], [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]],
            "rt_w1n_f64_sum_u_big",
            sym("v"),
            sym("n")
          ],
          [
            sym("tailcall"),
            "rt_w1d_f64_sum_chunk",
            sym("v"),
            0n,
            sym("n"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_f64_sum_u_big",
      7n,
      [[sym("v"), sym("val")], [sym("n"), sym("i64")]],
      sym("n"),
      "rt_w1d_f64_sum_chunk",
      [[sym("v")]]
    ],
    [
      sym("routine"),
      "rt_b_f64_vec_dot_u",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("f64"),
      [
        sym("$x9"),
        [sym("wa"), [sym("val->i64"), sym("a")], sym("wb"), [sym("val->i64"), sym("b")]],
        [sym("$x1"), 33n, [[sym("wa"), "rt_w1n_err_not_f64v_f64"], [sym("wb"), "rt_w1n_err_not_f64v_f64"]]],
        [
          sym("let"),
          [[sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 8n]]],
          [
            sym("$x16"),
            [sym("!="), sym("na"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 8n]],
            "rt_w1n_prim_oob_f64"
          ],
          [
            sym("$x16"),
            [sym("or"), [sym(">="), sym("na"), 16384n], [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]],
            "rt_w1n_f64_dot_u_big",
            sym("a"),
            sym("b"),
            sym("na")
          ],
          [
            sym("tailcall"),
            "rt_w1d_f64_dot_chunk",
            sym("a"),
            sym("b"),
            0n,
            sym("na"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_f64_dot_u_big",
      7n,
      [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("na"), sym("i64")]],
      sym("na"),
      "rt_w1d_f64_dot_chunk",
      [[sym("a")], [sym("b")]]
    ],
    [
      sym("routine"),
      "rt_w1n_err_not_f64v_f64",
      9n,
      [[sym("w"), sym("i64")]],
      sym("f64"),
      [sym("call-void"), "rt_err_not_f64v", sym("w")],
      [sym("f"), 0.0]
    ],
    [
      sym("routine"),
      "rt_w1n_prim_oob_f64",
      9n,
      null,
      sym("f64"),
      [sym("call-void"), "rt_prim_oob"],
      [sym("f"), 0.0]
    ],
    [
      sym("routine"),
      "rt_w1n_err_not_f64_val",
      9n,
      [[sym("w"), sym("i64")]],
      sym("val"),
      [sym("call-void"), "rt_err_not_f64", sym("w")],
      [null]
    ],
    [
      sym("routine"),
      "rt_b_f64_vec_axpy_u",
      [[sym("sc"), sym("f64")], [sym("x"), sym("val")], [sym("y"), sym("val")]],
      sym("val"),
      [
        sym("$x9"),
        [sym("wx"), [sym("val->i64"), sym("x")], sym("wy"), [sym("val->i64"), sym("y")]],
        [sym("$x1"), 33n, [[sym("wx"), "rt_w1d_err_not_f64v_val"], [sym("wy"), "rt_w1d_err_not_f64v_val"]]],
        [
          sym("$x9"),
          [sym("nx"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wx"), 5n]], 8n]],
          [
            sym("$x16"),
            [sym("!="), sym("nx"), [sym("$x6"), [sym("-"), sym("wy"), 5n], 8n]],
            "rt_prim_oob_val"
          ],
          [
            sym("$x16"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            "rt_w1n_f64_vec_axpy_u_slow",
            sym("sc"),
            sym("x"),
            sym("y"),
            sym("nx")
          ],
          [
            sym("$x8"),
            [
              sym("totb"),
              [sym("+"), 16n, [sym("shl"), sym("nx"), 3n]],
              sym("cur"),
              [sym("hp-get")],
              sym("nxt"),
              [sym("+"), sym("cur"), sym("totb")]
            ],
            [
              sym("$x16"),
              [sym("or"), [sym("u<"), sym("nxt"), sym("cur")], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
              "rt_w1n_f64_vec_axpy_u_slow",
              sym("sc"),
              sym("x"),
              sym("y"),
              sym("nx")
            ],
            [sym("hp-set"), sym("nxt")],
            [
              sym("$x3"),
              [sym("i64->ptr"), sym("cur")],
              0n,
              [sym("or"), [sym("shl"), sym("totb"), 8n], 56n],
              8n,
              sym("nx")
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
                sym("tailcall"),
                "rt_w1d_f64_axpy_lanes",
                [sym("+"), sym("cur"), 16n],
                [sym("+"), sym("wx"), 11n],
                [sym("+"), sym("wy"), 11n],
                [sym("if"), [sym("!="), sym("has_avx"), 0n], [sym("shr"), sym("nx"), 2n], 0n],
                [sym("if"), [sym("!="), sym("has_avx"), 0n], [sym("and"), sym("nx"), 3n], sym("nx")],
                sym("sc"),
                [sym("i64->val"), [sym("or"), sym("cur"), 5n]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_f64_vec_axpy_u_slow",
      10n,
      [[sym("sc"), sym("f64")], [sym("x"), sym("val")], [sym("y"), sym("val")], [sym("nx"), sym("i64")]],
      sym("nx"),
      [
        [
          [
            sym("has_avx"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n]
          ]
        ]
      ],
      [
        [
          [
            sym("tailcall"),
            "rt_w1d_f64_axpy_lanes",
            [sym("+"), sym("p"), 16n],
            [sym("+"), [sym("val->i64"), sym("x")], 11n],
            [sym("+"), [sym("val->i64"), sym("y")], 11n],
            [sym("if"), [sym("!="), sym("has_avx"), 0n], [sym("shr"), sym("nx"), 2n], 0n],
            [sym("if"), [sym("!="), sym("has_avx"), 0n], [sym("and"), sym("nx"), 3n], sym("nx")],
            sym("sc"),
            [sym("i64->val"), [sym("or"), sym("p"), 5n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_f64_vec_axpy_u",
      [[sym("sc"), sym("f64")], [sym("x"), sym("val")], [sym("y"), sym("val")]],
      sym("val"),
      [
        sym("$x16"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        "rt_b_f64_vec_axpy_u",
        sym("sc"),
        sym("x"),
        sym("y")
      ],
      [
        sym("$x9"),
        [sym("wx"), [sym("val->i64"), sym("x")], sym("wy"), [sym("val->i64"), sym("y")]],
        [sym("$x1"), 33n, [[sym("wx"), "rt_w1d_err_not_f64v_val"], [sym("wy"), "rt_w1d_err_not_f64v_val"]]],
        [
          sym("$x8"),
          [
            sym("oy"),
            [sym("-"), sym("wy"), 5n],
            sym("ns"),
            [sym("tc-load"), sym("nursery-start")],
            sym("ab"),
            [sym("tc-load"), sym("arena-base")],
            sym("ne"),
            [sym("tc-load"), sym("nursery-end")],
            sym("lo"),
            [sym("select"), [sym("u<"), sym("ns"), sym("ab")], sym("ab"), sym("ns")]
          ],
          [
            sym("$x16"),
            [
              sym("and"),
              [sym("or"), [sym("u<"), sym("oy"), sym("lo")], [sym("u>="), sym("oy"), sym("ne")]],
              [
                sym("or"),
                [sym("!="), sym("ab"), 0n],
                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
                [
                  sym("and"),
                  [sym("!="), [sym("tc-load"), sym("sandbox")], 0n],
                  [sym("!="), [sym("tc-load"), sym("sandbox")], 3n]
                ],
                [sym("u<"), sym("oy"), [sym("tc-load"), sym("old-start")]],
                [sym("u>="), sym("oy"), [sym("tc-load"), sym("old-bump")]]
              ]
            ],
            "rt_b_f64_vec_axpy_u",
            sym("sc"),
            sym("x"),
            sym("y")
          ],
          [
            sym("$x9"),
            [
              sym("nx"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wx"), 5n]], 8n],
              sym("has_avx"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n]
            ],
            [sym("$x16"), [sym("!="), sym("nx"), [sym("$x6"), sym("oy"), 8n]], "rt_prim_oob_val"],
            [
              sym("tailcall"),
              "rt_w1d_f64_axpy_lanes",
              [sym("+"), sym("wy"), 11n],
              [sym("+"), sym("wx"), 11n],
              [sym("+"), sym("wy"), 11n],
              [sym("if"), [sym("!="), sym("has_avx"), 0n], [sym("shr"), sym("nx"), 2n], 0n],
              [sym("if"), [sym("!="), sym("has_avx"), 0n], [sym("and"), sym("nx"), 3n], sym("nx")],
              sym("sc"),
              sym("y")
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_f64_vec_scale_u",
      [[sym("v"), sym("val")], [sym("sc"), sym("f64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]]],
        [sym("$x1"), 33n, [[sym("wv"), "rt_w1d_err_not_f64v_val"]]],
        [
          sym("$x8"),
          [
            sym("n"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5n]], 8n],
            sym("totb"),
            [sym("+"), 16n, [sym("shl"), sym("n"), 3n]]
          ],
          [
            sym("$x16"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            "rt_w1n_f64_vec_scale_u_slow",
            sym("v"),
            sym("sc"),
            sym("n")
          ],
          [
            sym("$x39"),
            [sym("tailcall"), "rt_w1n_f64_vec_scale_u_slow", sym("v"), sym("sc"), sym("n")],
            sym("n"),
            [
              [
                [
                  sym("call-void"),
                  "rt_w1d_f64_scale_lanes",
                  [sym("+"), sym("cur"), 16n],
                  [sym("+"), sym("wv"), 11n],
                  sym("n"),
                  sym("sc")
                ]
              ],
              [[sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5n]]]]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Compact f64 ops and u64 format routines (part 2). */
// local
function xaAirRtW1nGrpa2(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1n_f64_vec_scale_u_slow",
      10n,
      [[sym("v"), sym("val")], [sym("sc"), sym("f64")], [sym("n"), sym("i64")]],
      sym("n"),
      null,
      [
        [
          [
            sym("call-void"),
            "rt_w1d_f64_scale_lanes",
            [sym("+"), sym("p"), 16n],
            [sym("+"), [sym("val->i64"), sym("v")], 11n],
            sym("n"),
            sym("sc")
          ]
        ],
        [[sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_fmt_u64_d8",
      [[sym("$x7"), sym("u"), sym("neg")]],
      sym("val"),
      [
        sym("if"),
        [sym("u<"), sym("u"), 1000000n],
        [
          sym("$x8"),
          [
            sym("tbl_i"),
            [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14n],
            sym("q"),
            [sym("$x19"), sym("u"), 109951163n, 40n],
            sym("r"),
            [sym("$x18"), sym("u"), sym("q"), 10000n],
            sym("rhi"),
            [sym("$x19"), sym("r"), 5243n, 19n],
            sym("rlo"),
            [sym("$x18"), sym("r"), sym("rhi"), 100n],
            sym("lo4"),
            [
              sym("$x20"),
              [sym("zext"), sym("i64"), [sym("$x30"), sym("rhi")]],
              [sym("zext"), sym("i64"), [sym("$x30"), sym("rlo")]],
              16n
            ],
            sym("out_d"),
            0n,
            sym("slen"),
            0n
          ],
          [
            sym("if"),
            [sym("u<"), sym("q"), 10n],
            [
              sym("progn"),
              [
                sym("$x10"),
                sym("out_d"),
                [sym("$x20"), [sym("+"), sym("q"), 48n], sym("lo4"), 8n],
                sym("slen"),
                5n
              ]
            ],
            [
              sym("progn"),
              [
                sym("$x10"),
                sym("out_d"),
                [
                  sym("$x20"),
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
                  sym("lo4"),
                  16n
                ],
                sym("slen"),
                6n
              ]
            ]
          ],
          [
            sym("$x12"),
            sym("neg"),
            [
              sym("progn"),
              [sym("set!"), sym("out_d"), [sym("$x28"), sym("out_d"), 8n, 45n]],
              [sym("$x23"), sym("slen"), 1n]
            ]
          ],
          [
            sym("$x8"),
            [sym("hp"), [sym("hp-get")], sym("end"), [sym("+"), sym("hp"), 24n]],
            [
              sym("$x1"),
              55n,
              [
                [
                  [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("out_d"), sym("slen")],
                  6160n,
                  sym("slen"),
                  [[[sym("store"), sym("i64"), sym("p"), 16n, sym("out_d")]]]
                ]
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [[sym("$x1"), 27n, [[sym("u"), sym("sw_o")]]]],
          [
            sym("if"),
            [sym("u<"), sym("u"), 10000000n],
            [
              sym("$x9"),
              [sym("digits"), [sym("shr"), sym("sw_o"), 8n], sym("hp"), [sym("hp-get")]],
              [
                sym("$x13"),
                sym("neg"),
                [
                  sym("let"),
                  [[sym("end"), sym("i64"), [sym("+"), sym("hp"), 24n]]],
                  [
                    sym("$x1"),
                    55n,
                    [
                      [
                        [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("digits"), 7n],
                        6160n,
                        7n,
                        [[[sym("store"), sym("i64"), sym("p"), 16n, sym("digits")]]]
                      ]
                    ]
                  ]
                ],
                [
                  sym("$x9"),
                  [
                    sym("out_d"),
                    [sym("or"), [sym("shl"), sym("digits"), 8n], 45n],
                    sym("end"),
                    [sym("+"), sym("hp"), 32n]
                  ],
                  [
                    sym("$x1"),
                    55n,
                    [
                      [
                        [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("out_d"), 8n],
                        8208n,
                        8n,
                        [
                          [[sym("store"), sym("i64"), sym("p"), 16n, sym("out_d")]],
                          [[sym("store"), sym("i64"), sym("p"), 24n, 0n]]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("$x8"),
              [sym("hp"), [sym("hp-get")], sym("end"), [sym("+"), sym("hp"), 32n]],
              [
                sym("$x13"),
                sym("neg"),
                [
                  sym("progn"),
                  [
                    sym("$x1"),
                    55n,
                    [
                      [
                        [sym("tailcall"), "rt_w1n_fmt_short_slow", sym("sw_o"), 8n],
                        8208n,
                        8n,
                        [
                          [[sym("store"), sym("i64"), sym("p"), 16n, sym("sw_o")]],
                          [[sym("store"), sym("i64"), sym("p"), 24n, 0n]]
                        ]
                      ]
                    ]
                  ]
                ],
                [
                  sym("progn"),
                  [
                    sym("$x1"),
                    55n,
                    [
                      [
                        [sym("tailcall"), "rt_w1n_fmt_neg8_slow", sym("sw_o")],
                        8208n,
                        9n,
                        [
                          [[sym("store"), sym("i64"), sym("p"), 24n, 0n]],
                          [[sym("store"), sym("i8"), sym("p"), 16n, [sym("trunc"), sym("i8"), 45n]]],
                          [[sym("store"), sym("i64"), sym("p"), 17n, sym("sw_o")]]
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
      "rt_w1n_fmt_u64_long",
      [[sym("$x7"), sym("u"), sym("neg")]],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("q1"),
          [sym("$x17"), sym("u"), -6067343680855748867n, 26n],
          sym("r0"),
          [sym("-"), sym("u"), [sym("*"), sym("q1"), 100000000n]]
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
          sym("$x8"),
          [
            sym("hi_len"),
            [sym("$x34"), sym("q1")],
            sym("tot_len"),
            [sym("$x40"), sym("hi_len"), 8n, sym("neg")],
            sym("hp"),
            [sym("hp-get")],
            sym("end"),
            [sym("+"), sym("hp"), 32n]
          ],
          [
            sym("$x16"),
            [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
            "rt_w1n_fmt_d16_slow",
            sym("q1"),
            sym("r0"),
            sym("hi_len"),
            sym("neg")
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
            [sym("$x3"), sym("p"), 0n, 8208n, 8n, sym("tot_len"), 24n, 0n],
            [
              sym("if"),
              [sym("!="), sym("neg"), 0n],
              [sym("store"), sym("i8"), sym("p"), 16n, [sym("trunc"), sym("i8"), 45n]]
            ],
            [sym("$x32"), sym("q1"), sym("p0")],
            [sym("$x31"), sym("r0"), sym("dst"), 0n],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_fmt_u64_d16",
      [[sym("$x7"), sym("q1"), sym("r0"), sym("neg")]],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("qa"),
          [sym("$x19"), sym("q1"), 109951163n, 40n],
          sym("qb"),
          [sym("$x18"), sym("q1"), sym("qa"), 10000n],
          sym("qal"),
          [sym("$x34"), sym("qa")],
          sym("tot_len"),
          [sym("$x40"), sym("qal"), 12n, sym("neg")],
          sym("totb"),
          [sym("select"), [sym("u<="), sym("tot_len"), 15n], 32n, 40n],
          sym("hp"),
          [sym("hp-get")],
          sym("end"),
          [sym("+"), sym("hp"), sym("totb")]
        ],
        [
          sym("$x16"),
          [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
          "rt_w1n_fmt_d16_slow",
          sym("q1"),
          sym("r0"),
          [sym("+"), sym("qal"), 4n],
          sym("neg")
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
          [
            sym("$x3"),
            sym("p"),
            0n,
            [sym("or"), [sym("shl"), sym("totb"), 8n], 16n],
            8n,
            sym("tot_len"),
            [sym("-"), sym("totb"), 8n],
            0n
          ],
          [
            sym("if"),
            [sym("!="), sym("neg"), 0n],
            [sym("store"), sym("i8"), sym("p"), 16n, [sym("trunc"), sym("i8"), 45n]]
          ],
          [sym("$x32"), sym("qa"), sym("p0")],
          [
            sym("$x8"),
            [
              sym("qbh"),
              [sym("$x19"), sym("qb"), 5243n, 19n],
              sym("qbl"),
              [sym("$x18"), sym("qb"), sym("qbh"), 100n]
            ],
            [sym("store"), sym("i16"), sym("pb"), 0n, [sym("$x30"), sym("qbh")]],
            [sym("store"), sym("i16"), sym("pb"), 2n, [sym("$x30"), sym("qbl")]]
          ],
          [sym("$x31"), sym("r0"), sym("pb"), 4n],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2n]]]
        ]
      ]
    ]
  ];
}

/** Compact f64 ops and u64 format routines (part 3). */
// local
function xaAirRtW1nGrpa3(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1n_fmt_u64_d20",
      [[sym("$x7"), sym("q1"), sym("r0"), sym("neg")]],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("q2"),
          [sym("shr"), [sym("umulh"), sym("q1"), -6067343680855748867n], 26n],
          sym("r1"),
          [sym("$x18"), sym("q1"), sym("q2"), 100000000n],
          sym("tlen"),
          [sym("$x34"), sym("q2")],
          sym("tot_len"),
          [sym("$x40"), sym("tlen"), 16n, sym("neg")],
          sym("hp"),
          [sym("hp-get")],
          sym("end"),
          [sym("+"), sym("hp"), 40n]
        ],
        [
          sym("$x16"),
          [sym("or"), [sym("u<"), sym("end"), sym("hp")], [sym("u>"), sym("end"), [sym("hl-get")]]],
          "rt_w1n_fmt_d20_slow",
          sym("q2"),
          sym("r1"),
          sym("r0"),
          sym("tlen"),
          sym("neg")
        ],
        [sym("hp-set"), sym("end")],
        [
          sym("let*"),
          [
            [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]],
            [sym("p0"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), 16n, sym("neg")]]],
            [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p0"), sym("tlen")]]
          ],
          [sym("$x3"), sym("p"), 0n, 10256n, 8n, sym("tot_len"), 32n, 0n],
          [
            sym("if"),
            [sym("!="), sym("neg"), 0n],
            [sym("store"), sym("i8"), sym("p"), 16n, [sym("trunc"), sym("i8"), 45n]]
          ],
          [
            sym("let"),
            [[sym("tbl_i"), sym("i64"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14n]]],
            [sym("$x32"), sym("q2"), sym("p0")],
            [sym("$x31"), sym("r1"), sym("dst"), 0n],
            [sym("$x31"), sym("r0"), sym("dst"), 8n]
          ],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_fmt_d16_slow",
      [[sym("$x7"), sym("q1"), sym("r0"), sym("hi_len"), sym("neg")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("tot_len"), sym("i64"), [sym("$x40"), sym("hi_len"), 8n, sym("neg")]],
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
          [sym("$x32"), sym("q1"), sym("p0")],
          [
            sym("let*"),
            [
              [
                sym("$x2"),
                sym("qa"),
                [sym("$x19"), sym("q1"), 109951163n, 40n],
                sym("qb"),
                [sym("$x18"), sym("q1"), sym("qa"), 10000n],
                sym("qbh"),
                [sym("$x19"), sym("qb"), 5243n, 19n],
                sym("qbl"),
                [sym("$x18"), sym("qb"), sym("qbh"), 100n]
              ],
              [sym("pb"), sym("ptr"), [sym("ptr+"), sym("p0"), [sym("-"), sym("hi_len"), 4n]]]
            ],
            [sym("$x32"), sym("qa"), sym("p0")],
            [sym("store"), sym("i16"), sym("pb"), 0n, [sym("$x30"), sym("qbh")]],
            [sym("store"), sym("i16"), sym("pb"), 2n, [sym("$x30"), sym("qbl")]]
          ]
        ],
        [sym("$x31"), sym("r0"), [sym("ptr+"), sym("p0"), sym("hi_len")], 0n],
        [sym("ret"), sym("s")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_fmt_d20_slow",
      [[sym("$x7"), sym("q2"), sym("r1"), sym("r0"), sym("tlen"), sym("neg")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("tot_len"), sym("i64"), [sym("$x40"), sym("tlen"), 16n, sym("neg")]],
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
        [sym("$x32"), sym("q2"), sym("p0")],
        [sym("$x31"), sym("r1"), sym("dst"), 0n],
        [sym("$x31"), sym("r0"), sym("dst"), 8n],
        [sym("ret"), sym("s")]
      ]
    ]
  ];
}

/** Compact Ryu formatting routines (part 1). */
// local
function xaAirRtW1nGrpb1(): unknown {
  return [
    [
      sym("routine"),
      "rt_ryu_format",
      [[sym("$x7"), sym("abs_bits"), sym("sign")], [sym("buf"), sym("ptr")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("ieee_exp"), [sym("shr"), sym("abs_bits"), 52n]],
        [
          sym("$x16"),
          [sym("u>="), [sym("-"), sym("ieee_exp"), 872n], 421n],
          "rt_ryu",
          sym("abs_bits"),
          sym("sign"),
          sym("buf")
        ],
        [
          sym("$x8"),
          [
            sym("ieee_mant"),
            [sym("and"), sym("abs_bits"), 4503599627370495n],
            sym("m2"),
            [sym("or"), sym("ieee_mant"), 4503599627370496n],
            sym("e2"),
            [sym("-"), sym("ieee_exp"), 1077n],
            sym("mm_shift"),
            [sym("select"), [sym("!="), sym("ieee_mant"), 0n], 1n, 0n],
            sym("even"),
            [sym("xor"), [sym("and"), sym("ieee_mant"), 1n], 1n],
            sym("mv"),
            [sym("shl"), sym("m2"), 2n],
            sym("ix"),
            0n,
            sym("tbl"),
            0n,
            sym("jf"),
            [sym("$x28"), sym("sign"), 8n, [sym("$x20"), [sym("shl"), sym("even"), 9n], sym("mm_shift"), 13n]]
          ],
          [
            sym("if"),
            [sym(">="), sym("e2"), 0n],
            [
              sym("$x9"),
              [
                sym("q"),
                [
                  sym("-"),
                  [sym("$x19"), sym("e2"), 78913n, 18n],
                  [sym("select"), [sym(">"), sym("e2"), 3n], 1n, 0n]
                ]
              ],
              [
                sym("$x10"),
                sym("ix"),
                sym("q"),
                sym("tbl"),
                [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_inv"]],
                sym("jf"),
                [
                  sym("or"),
                  sym("jf"),
                  [
                    sym("$x20"),
                    [sym("+"), [sym("-"), [sym("+"), [sym("$x19"), sym("q"), 1217359n, 19n], sym("q")], sym("e2")], 61n],
                    sym("q"),
                    16n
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
                    [
                      sym("$x2"),
                      sym("inv"),
                      [sym("load"), sym("i64"), sym("dp"), 0n],
                      sym("lim"),
                      [sym("load"), sym("i64"), sym("dp"), 8n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("u<="), [sym("*"), sym("mv"), -3689348814741910323n], 3689348814741910323n],
                    [
                      sym("$x15"),
                      [sym("u<="), [sym("*"), sym("mv"), sym("inv")], sym("lim")],
                      sym("jf"),
                      [sym("or"), sym("jf"), 1024n]
                    ],
                    [
                      sym("$x12"),
                      sym("even"),
                      [
                        sym("$x15"),
                        [
                          sym("u<="),
                          [sym("*"), [sym("-"), sym("mv"), [sym("+"), 1n, sym("mm_shift")]], sym("inv")],
                          sym("lim")
                        ],
                        sym("jf"),
                        [sym("or"), sym("jf"), 2048n]
                      ],
                      [
                        sym("$x15"),
                        [sym("u<="), [sym("*"), [sym("+"), sym("mv"), 2n], sym("inv")], sym("lim")],
                        sym("jf"),
                        [sym("or"), sym("jf"), 4096n]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("$x8"),
              [
                sym("ae2"),
                [sym("-"), 0n, sym("e2")],
                sym("q"),
                [
                  sym("-"),
                  [sym("$x19"), sym("ae2"), 732923n, 20n],
                  [sym("select"), [sym(">"), sym("ae2"), 1n], 1n, 0n]
                ],
                sym("ii"),
                [sym("-"), sym("ae2"), sym("q")]
              ],
              [
                sym("$x10"),
                sym("ix"),
                sym("ii"),
                sym("tbl"),
                [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_pos"]],
                sym("jf"),
                [
                  sym("or"),
                  sym("jf"),
                  [
                    sym("$x20"),
                    [sym("+"), [sym("-"), sym("q"), [sym("$x19"), sym("ii"), 1217359n, 19n]], 60n],
                    [sym("+"), sym("q"), sym("e2")],
                    16n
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
                    sym("$x13"),
                    [sym("and"), sym("mv"), [sym("-"), [sym("shl"), 1n, sym("q")], 1n]],
                    [sym("set!"), sym("jf"), [sym("or"), sym("jf"), 1024n]]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("ep"), sym("ptr"), [sym("ptr+"), [sym("i64->ptr"), sym("tbl")], [sym("shl"), sym("ix"), 4n]]],
              [
                sym("$x2"),
                sym("elo"),
                [sym("load"), sym("i64"), sym("ep"), 0n],
                sym("ehi"),
                [sym("load"), sym("i64"), sym("ep"), 8n],
                sym("jj"),
                [sym("and"), sym("jf"), 63n],
                sym("sh"),
                [sym("-"), 64n, sym("jj")]
              ],
              [sym("$x1"), 36n, [[sym("mv"), sym("rl"), sym("rh"), sym("rm")]]],
              [
                sym("$x2"),
                sym("vr"),
                [sym("$x35"), sym("rm"), sym("rh"), sym("rl")],
                sym("mp"),
                [sym("+"), sym("mv"), 2n]
              ],
              [sym("$x1"), 36n, [[sym("mp"), sym("pl"), sym("ph"), sym("pm")]]],
              [
                sym("$x2"),
                sym("vp"),
                [sym("-"), [sym("$x35"), sym("pm"), sym("ph"), sym("pl")], [sym("$x21"), sym("jf"), 12n, 1n]],
                sym("mn"),
                [sym("-"), sym("mv"), [sym("+"), 1n, [sym("$x21"), sym("jf"), 13n, 1n]]]
              ],
              [sym("$x1"), 36n, [[sym("mn"), sym("nl"), sym("nh"), sym("nm")]]]
            ],
            [
              sym("tailcall"),
              "rt_w1n_ryu_shorten",
              sym("vr"),
              sym("vp"),
              [sym("$x35"), sym("nm"), sym("nh"), sym("nl")],
              sym("jf"),
              sym("buf")
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ryu",
      [[sym("$x7"), sym("abs_bits"), sym("sign")], [sym("buf"), sym("ptr")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("ieee_exp"),
          [sym("shr"), sym("abs_bits"), 52n],
          sym("ieee_mant"),
          [sym("and"), sym("abs_bits"), 4503599627370495n],
          sym("m2"),
          [
            sym("select"),
            [sym("=="), sym("ieee_exp"), 0n],
            sym("ieee_mant"),
            [sym("or"), sym("ieee_mant"), 4503599627370496n]
          ],
          sym("e2"),
          [sym("-"), [sym("select"), [sym("=="), sym("ieee_exp"), 0n], 1n, sym("ieee_exp")], 1077n],
          sym("mm_shift"),
          [
            sym("select"),
            [sym("or"), [sym("!="), sym("ieee_mant"), 0n], [sym("u<="), sym("ieee_exp"), 1n]],
            1n,
            0n
          ],
          sym("even"),
          [sym("xor"), [sym("and"), sym("ieee_mant"), 1n], 1n],
          sym("mv"),
          [sym("shl"), sym("m2"), 2n],
          sym("ix"),
          0n,
          sym("jf"),
          [sym("$x28"), sym("sign"), 8n, [sym("$x20"), [sym("shl"), sym("even"), 9n], sym("mm_shift"), 13n]]
        ],
        [
          sym("if"),
          [sym(">="), sym("e2"), 0n],
          [
            sym("$x9"),
            [
              sym("q"),
              [
                sym("-"),
                [sym("$x19"), sym("e2"), 78913n, 18n],
                [sym("select"), [sym(">"), sym("e2"), 3n], 1n, 0n]
              ]
            ],
            [
              sym("$x10"),
              sym("ix"),
              sym("q"),
              sym("jf"),
              [
                sym("or"),
                sym("jf"),
                [
                  sym("$x20"),
                  [sym("+"), [sym("-"), [sym("+"), [sym("$x19"), sym("q"), 1217359n, 19n], sym("q")], sym("e2")], 61n],
                  sym("q"),
                  16n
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
                  [
                    sym("$x2"),
                    sym("inv"),
                    [sym("load"), sym("i64"), sym("dp"), 0n],
                    sym("lim"),
                    [sym("load"), sym("i64"), sym("dp"), 8n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("u<="), [sym("*"), sym("mv"), -3689348814741910323n], 3689348814741910323n],
                  [
                    sym("$x15"),
                    [sym("u<="), [sym("*"), sym("mv"), sym("inv")], sym("lim")],
                    sym("jf"),
                    [sym("or"), sym("jf"), 1024n]
                  ],
                  [
                    sym("$x12"),
                    sym("even"),
                    [
                      sym("$x15"),
                      [
                        sym("u<="),
                        [sym("*"), [sym("-"), sym("mv"), [sym("+"), 1n, sym("mm_shift")]], sym("inv")],
                        sym("lim")
                      ],
                      sym("jf"),
                      [sym("or"), sym("jf"), 2048n]
                    ],
                    [
                      sym("$x15"),
                      [sym("u<="), [sym("*"), [sym("+"), sym("mv"), 2n], sym("inv")], sym("lim")],
                      sym("jf"),
                      [sym("or"), sym("jf"), 4096n]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("$x8"),
            [
              sym("ae2"),
              [sym("-"), 0n, sym("e2")],
              sym("q"),
              [
                sym("-"),
                [sym("$x19"), sym("ae2"), 732923n, 20n],
                [sym("select"), [sym(">"), sym("ae2"), 1n], 1n, 0n]
              ],
              sym("ii"),
              [sym("-"), sym("ae2"), sym("q")]
            ],
            [
              sym("$x10"),
              sym("ix"),
              sym("ii"),
              sym("jf"),
              [
                sym("or"),
                sym("jf"),
                [
                  sym("$x20"),
                  [sym("+"), [sym("-"), sym("q"), [sym("$x19"), sym("ii"), 1217359n, 19n]], 60n],
                  [sym("+"), sym("q"), sym("e2")],
                  16n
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
                  sym("$x13"),
                  [sym("and"), sym("mv"), [sym("-"), [sym("shl"), 1n, sym("q")], 1n]],
                  [sym("set!"), sym("jf"), [sym("or"), sym("jf"), 1024n]]
                ]
              ]
            ]
          ]
        ],
        [
          sym("let-mv"),
          [[sym("elo"), sym("i64")], [sym("ehi"), sym("i64")]],
          [sym("call"), "rt_ryu_ent_mv", sym("ix"), [sym("select"), [sym(">="), sym("e2"), 0n], 1n, 0n]],
          [
            sym("let*"),
            [
              [sym("$x2"), sym("jj"), [sym("and"), sym("jf"), 63n], sym("sh"), [sym("-"), 64n, sym("jj")]],
              [sym("$x1"), 36n, [[sym("mv"), sym("rl"), sym("rh"), sym("rm")]]],
              [
                sym("$x2"),
                sym("vr"),
                [sym("$x35"), sym("rm"), sym("rh"), sym("rl")],
                sym("mp"),
                [sym("+"), sym("mv"), 2n]
              ],
              [sym("$x1"), 36n, [[sym("mp"), sym("pl"), sym("ph"), sym("pm")]]],
              [
                sym("$x2"),
                sym("vp"),
                [sym("-"), [sym("$x35"), sym("pm"), sym("ph"), sym("pl")], [sym("$x21"), sym("jf"), 12n, 1n]],
                sym("mn"),
                [sym("-"), sym("mv"), [sym("+"), 1n, [sym("$x21"), sym("jf"), 13n, 1n]]]
              ],
              [sym("$x1"), 36n, [[sym("mn"), sym("nl"), sym("nh"), sym("nm")]]]
            ],
            [
              sym("tailcall"),
              "rt_w1n_ryu_shorten",
              sym("vr"),
              sym("vp"),
              [sym("$x35"), sym("nm"), sym("nh"), sym("nl")],
              sym("jf"),
              sym("buf")
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Compact Ryu formatting routines (part 2). */
// local
function xaAirRtW1nGrpb2(): unknown {
  return [
    [
      sym("routine"),
      "rt_ryu_emit_digits",
      [[sym("$x7"), sym("vr"), sym("e10_tot"), sym("sign")], [sym("buf"), sym("ptr")]],
      sym("i64"),
      [
        sym("$x16"),
        [sym("u>="), sym("vr"), 100000000n],
        "rt_w1n_ryu_emit_long",
        sym("vr"),
        sym("e10_tot"),
        sym("sign"),
        sym("buf")
      ],
      [
        sym("$x8"),
        [
          sym("olen"),
          [sym("$x33"), sym("vr"), sym("select")],
          sym("exp"),
          [sym("-"), [sym("+"), sym("e10_tot"), sym("olen")], 1n]
        ],
        [
          sym("$x16"),
          [sym("u>="), [sym("+"), sym("exp"), 4n], 19n],
          "rt_w1n_ryu_emit_sci",
          sym("vr"),
          sym("olen"),
          sym("exp"),
          sym("sign"),
          sym("buf")
        ],
        [
          sym("let*"),
          [
            [sym("p"), sym("ptr"), [sym("ptr+"), sym("buf"), sym("sign")]],
            [sym("$x1"), 27n, [[sym("vr"), sym("sw_o")]]]
          ],
          [
            sym("if"),
            [sym("u<"), sym("exp"), 15n],
            [
              sym("$x9"),
              [sym("int_d"), [sym("+"), sym("exp"), 1n]],
              [
                sym("if"),
                [sym("u<="), sym("olen"), sym("int_d")],
                [
                  sym("progn"),
                  [
                    sym("$x3"),
                    sym("p"),
                    [sym("-"), sym("olen"), 8n],
                    sym("sw_o"),
                    sym("olen"),
                    3472328296227680304n,
                    [sym("+"), sym("olen"), 8n],
                    3472328296227680304n
                  ],
                  [sym("store"), sym("i16"), sym("p"), sym("int_d"), [sym("trunc"), sym("i16"), 12334n]],
                  [
                    sym("$x12"),
                    sym("sign"),
                    [sym("store"), sym("i8"), sym("buf"), 0n, [sym("trunc"), sym("i8"), 45n]]
                  ],
                  [sym("ret"), [sym("$x40"), sym("sign"), sym("int_d"), 2n]]
                ],
                [
                  sym("$x9"),
                  [sym("d0"), [sym("shr"), sym("sw_o"), [sym("shl"), [sym("-"), 8n, sym("olen")], 3n]]],
                  [
                    sym("$x3"),
                    sym("p"),
                    0n,
                    sym("d0"),
                    [sym("+"), sym("int_d"), 1n],
                    [sym("shr"), sym("d0"), [sym("shl"), sym("int_d"), 3n]]
                  ],
                  [sym("$x4"), sym("p"), sym("int_d"), 46n],
                  [
                    sym("$x12"),
                    sym("sign"),
                    [sym("store"), sym("i8"), sym("buf"), 0n, [sym("trunc"), sym("i8"), 45n]]
                  ],
                  [sym("ret"), [sym("$x40"), sym("sign"), sym("olen"), 1n]]
                ]
              ]
            ],
            [
              sym("progn"),
              [
                sym("$x3"),
                sym("p"),
                0n,
                3472328296227680304n,
                [sym("-"), [sym("-"), [sym("+"), sym("olen"), 1n], sym("exp")], 8n],
                sym("sw_o")
              ],
              [sym("store"), sym("i16"), sym("p"), 0n, [sym("trunc"), sym("i16"), 11824n]],
              [
                sym("$x12"),
                sym("sign"),
                [sym("store"), sym("i8"), sym("buf"), 0n, [sym("trunc"), sym("i8"), 45n]]
              ],
              [sym("ret"), [sym("-"), [sym("$x40"), sym("sign"), sym("olen"), 1n], sym("exp")]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_ryu_emit_sci",
      [[sym("$x7"), sym("vr"), sym("olen"), sym("exp"), sym("sign")], [sym("buf"), sym("ptr")]],
      sym("i64"),
      [
        sym("let*"),
        [
          [sym("p"), sym("ptr"), [sym("ptr+"), sym("buf"), sym("sign")]],
          [
            sym("$x2"),
            sym("kk"),
            [sym("select"), [sym("=="), sym("olen"), 1n], 2n, sym("olen")],
            sym("xx"),
            [sym("select"), [sym("=="), sym("olen"), 1n], [sym("*"), sym("vr"), 10n], sym("vr")],
            sym("aexp"),
            [sym("select"), [sym("<"), sym("exp"), 0n], [sym("-"), 0n, sym("exp")], sym("exp")],
            sym("ew"),
            [sym("$x20"), 101n, [sym("select"), [sym("<"), sym("exp"), 0n], 45n, 43n], 8n],
            sym("el"),
            3n
          ]
        ],
        [
          sym("if"),
          [sym("u<"), sym("aexp"), 10n],
          [sym("set!"), sym("ew"), [sym("$x20"), sym("ew"), [sym("+"), sym("aexp"), 48n], 16n]],
          [
            sym("if"),
            [sym("u<"), sym("aexp"), 100n],
            [
              sym("$x9"),
              [true, [sym("$x19"), sym("aexp"), 103n, 10n]],
              [
                sym("$x10"),
                sym("ew"),
                [
                  sym("or"),
                  sym("ew"),
                  [
                    sym("$x20"),
                    [sym("shl"), [sym("+"), true, 48n], 16n],
                    [sym("+"), [sym("$x18"), sym("aexp"), true, 10n], 48n],
                    24n
                  ]
                ],
                sym("el"),
                4n
              ]
            ],
            [
              sym("$x8"),
              [
                sym("h"),
                [sym("$x19"), sym("aexp"), 5243n, 19n],
                sym("r"),
                [sym("$x18"), sym("aexp"), sym("h"), 100n],
                true,
                [sym("$x19"), sym("r"), 103n, 10n]
              ],
              [
                sym("$x10"),
                sym("ew"),
                [
                  sym("or"),
                  sym("ew"),
                  [
                    sym("$x28"),
                    [sym("+"), sym("h"), 48n],
                    16n,
                    [
                      sym("$x20"),
                      [sym("shl"), [sym("+"), true, 48n], 24n],
                      [sym("+"), [sym("$x18"), sym("r"), true, 10n], 48n],
                      32n
                    ]
                  ]
                ],
                sym("el"),
                5n
              ]
            ]
          ]
        ],
        [
          sym("let"),
          [
            [sym("$x2"), sym("rx"), sym("xx"), sym("rk"), sym("kk")],
            [sym("re"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("kk"), 1n]]]
          ],
          [
            sym("while"),
            [sym(">"), sym("rk"), 0n],
            [
              sym("let*"),
              [
                [
                  sym("$x2"),
                  sym("q"),
                  [sym("$x17"), sym("rx"), -6067343680855748867n, 26n],
                  sym("rr"),
                  [sym("$x18"), sym("rx"), sym("q"), 100000000n]
                ],
                [sym("$x1"), 27n, [[sym("rr"), sym("dw")]]]
              ],
              [sym("store"), sym("i64"), sym("re"), -8n, sym("dw")],
              [sym("$x10"), sym("rx"), sym("q"), sym("re"), [sym("ptr+"), sym("re"), -8n]],
              [sym("$x24"), sym("rk"), 8n]
            ]
          ]
        ],
        [
          sym("store"),
          sym("i16"),
          sym("p"),
          0n,
          [
            sym("trunc"),
            sym("i16"),
            [sym("or"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 1n]], 11776n]
          ]
        ],
        [sym("store"), sym("i64"), sym("p"), [sym("+"), sym("kk"), 1n], sym("ew")],
        [
          sym("$x12"),
          sym("sign"),
          [sym("store"), sym("i8"), sym("buf"), 0n, [sym("trunc"), sym("i8"), 45n]]
        ],
        [sym("ret"), [sym("$x40"), [sym("+"), sym("sign"), sym("kk")], 1n, sym("el")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_ryu_emit_long",
      [[sym("$x7"), sym("vr"), sym("e10_tot"), sym("sign")], [sym("buf"), sym("ptr")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("hi"),
          [sym("$x17"), sym("vr"), -6067343680855748867n, 26n],
          sym("lo"),
          [sym("-"), sym("vr"), [sym("*"), sym("hi"), 100000000n]]
        ],
        [
          sym("$x16"),
          [sym("u>="), sym("hi"), 100000000n],
          "rt_w1n_ryu_emit_d17",
          sym("vr"),
          sym("hi"),
          sym("lo"),
          sym("e10_tot"),
          sym("sign"),
          sym("buf")
        ],
        [
          sym("$x8"),
          [
            sym("hi_len"),
            [sym("$x33"), sym("hi"), sym("select")],
            sym("olen"),
            [sym("+"), sym("hi_len"), 8n],
            sym("exp"),
            [sym("-"), [sym("+"), sym("e10_tot"), sym("olen")], 1n]
          ],
          [
            sym("$x16"),
            [sym("u>="), [sym("+"), sym("exp"), 4n], 19n],
            "rt_w1n_ryu_emit_sci",
            sym("vr"),
            sym("olen"),
            sym("exp"),
            sym("sign"),
            sym("buf")
          ],
          [
            sym("let*"),
            [
              [sym("p"), sym("ptr"), [sym("ptr+"), sym("buf"), sym("sign")]],
              [
                sym("$x1"),
                26n,
                [[sym("hi"), sym("h1"), sym("hv"), sym("ht"), sym("hw"), sym("hd"), sym("sw_hi")]]
              ],
              [
                sym("d_hi"),
                sym("i64"),
                [sym("shr"), sym("sw_hi"), [sym("shl"), [sym("-"), 8n, sym("hi_len")], 3n]]
              ],
              [
                sym("$x1"),
                26n,
                [[sym("lo"), sym("l1"), sym("lv"), sym("lt"), sym("lw"), sym("ld"), sym("sw_lo")]]
              ]
            ],
            [
              sym("if"),
              [sym("u<"), sym("exp"), 15n],
              [
                sym("$x9"),
                [sym("int_d"), [sym("+"), sym("exp"), 1n]],
                [
                  sym("if"),
                  [sym("u<="), sym("olen"), sym("int_d")],
                  [
                    sym("progn"),
                    [
                      sym("$x3"),
                      sym("p"),
                      0n,
                      sym("d_hi"),
                      sym("hi_len"),
                      sym("sw_lo"),
                      sym("olen"),
                      3472328296227680304n
                    ],
                    [sym("store"), sym("i16"), sym("p"), sym("int_d"), [sym("trunc"), sym("i16"), 12334n]],
                    [
                      sym("$x12"),
                      sym("sign"),
                      [sym("store"), sym("i8"), sym("buf"), 0n, [sym("trunc"), sym("i8"), 45n]]
                    ],
                    [sym("ret"), [sym("$x40"), sym("sign"), sym("int_d"), 2n]]
                  ],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), sym("p"), 0n, sym("d_hi")],
                    [
                      sym("if"),
                      [sym("u<="), sym("int_d"), sym("hi_len")],
                      [
                        sym("progn"),
                        [
                          sym("if"),
                          [sym("u<"), sym("int_d"), sym("hi_len")],
                          [
                            sym("store"),
                            sym("i64"),
                            sym("p"),
                            [sym("+"), sym("int_d"), 1n],
                            [sym("shr"), sym("d_hi"), [sym("shl"), sym("int_d"), 3n]]
                          ]
                        ],
                        [sym("store"), sym("i64"), sym("p"), [sym("+"), sym("hi_len"), 1n], sym("sw_lo")]
                      ],
                      [
                        sym("progn"),
                        [
                          sym("$x3"),
                          sym("p"),
                          sym("hi_len"),
                          sym("sw_lo"),
                          [sym("+"), sym("int_d"), 1n],
                          [sym("shr"), sym("sw_lo"), [sym("shl"), [sym("-"), sym("int_d"), sym("hi_len")], 3n]]
                        ]
                      ]
                    ],
                    [sym("$x4"), sym("p"), sym("int_d"), 46n],
                    [
                      sym("$x12"),
                      sym("sign"),
                      [sym("store"), sym("i8"), sym("buf"), 0n, [sym("trunc"), sym("i8"), 45n]]
                    ],
                    [sym("ret"), [sym("$x40"), sym("sign"), sym("olen"), 1n]]
                  ]
                ]
              ],
              [
                sym("progn"),
                [
                  sym("$x3"),
                  sym("p"),
                  0n,
                  3472328296227680304n,
                  [sym("-"), 1n, sym("exp")],
                  sym("d_hi"),
                  [sym("+"), [sym("-"), 1n, sym("exp")], sym("hi_len")],
                  sym("sw_lo")
                ],
                [sym("store"), sym("i16"), sym("p"), 0n, [sym("trunc"), sym("i16"), 11824n]],
                [
                  sym("$x12"),
                  sym("sign"),
                  [sym("store"), sym("i8"), sym("buf"), 0n, [sym("trunc"), sym("i8"), 45n]]
                ],
                [sym("ret"), [sym("-"), [sym("$x40"), sym("sign"), sym("olen"), 1n], sym("exp")]]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Compact Ryu formatting routines (part 3). */
// local
function xaAirRtW1nGrpb3(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1n_ryu_emit_d17",
      [
        [sym("$x7"), sym("vr"), sym("q1"), sym("r0"), sym("e10_tot"), sym("sign")],
        [sym("buf"), sym("ptr")]
      ],
      sym("i64"),
      [
        sym("$x9"),
        [sym("exp"), [sym("+"), sym("e10_tot"), 16n]],
        [
          sym("$x16"),
          [sym("u>="), [sym("+"), sym("exp"), 4n], 19n],
          "rt_w1n_ryu_emit_sci",
          sym("vr"),
          17n,
          sym("exp"),
          sym("sign"),
          sym("buf")
        ],
        [
          sym("let*"),
          [
            [sym("p"), sym("ptr"), [sym("ptr+"), sym("buf"), sym("sign")]],
            [
              sym("$x2"),
              sym("d0"),
              [sym("shr"), [sym("umulh"), sym("q1"), -6067343680855748867n], 26n],
              sym("r1"),
              [sym("$x18"), sym("q1"), sym("d0"), 100000000n]
            ],
            [
              sym("$x1"),
              26n,
              [[sym("r1"), sym("m1"), sym("mv"), sym("mt"), sym("mw"), sym("md"), sym("sw_mid")]]
            ],
            [
              sym("$x1"),
              26n,
              [[sym("r0"), sym("l1"), sym("lv"), sym("lt"), sym("lw"), sym("ld"), sym("sw_lo")]]
            ]
          ],
          [
            sym("if"),
            [sym("u<"), sym("exp"), 15n],
            [
              sym("$x9"),
              [sym("int_d"), [sym("+"), sym("exp"), 1n]],
              [sym("$x4"), sym("p"), 0n, [sym("+"), sym("d0"), 48n]],
              [sym("store"), sym("i64"), sym("p"), 1n, sym("sw_mid")],
              [
                sym("if"),
                [sym("u<="), sym("int_d"), 9n],
                [
                  sym("$x9"),
                  [sym("mid_k"), [sym("-"), sym("int_d"), 1n]],
                  [
                    sym("if"),
                    [sym("u<"), sym("mid_k"), 8n],
                    [
                      sym("store"),
                      sym("i64"),
                      sym("p"),
                      [sym("+"), sym("int_d"), 1n],
                      [sym("shr"), sym("sw_mid"), [sym("shl"), sym("mid_k"), 3n]]
                    ]
                  ],
                  [sym("store"), sym("i64"), sym("p"), 10n, sym("sw_lo")]
                ],
                [
                  sym("progn"),
                  [
                    sym("$x3"),
                    sym("p"),
                    9n,
                    sym("sw_lo"),
                    [sym("+"), sym("int_d"), 1n],
                    [sym("shr"), sym("sw_lo"), [sym("shl"), [sym("-"), sym("int_d"), 9n], 3n]]
                  ]
                ]
              ],
              [sym("$x4"), sym("p"), sym("int_d"), 46n],
              [
                sym("$x12"),
                sym("sign"),
                [sym("store"), sym("i8"), sym("buf"), 0n, [sym("trunc"), sym("i8"), 45n]]
              ],
              [sym("ret"), [sym("+"), sym("sign"), 18n]]
            ],
            [
              sym("progn"),
              [sym("store"), sym("i64"), sym("p"), 0n, 3472328296227680304n],
              [sym("$x4"), sym("p"), [sym("-"), 1n, sym("exp")], [sym("+"), sym("d0"), 48n]],
              [
                sym("$x3"),
                sym("p"),
                [sym("-"), 2n, sym("exp")],
                sym("sw_mid"),
                [sym("-"), 10n, sym("exp")],
                sym("sw_lo")
              ],
              [sym("store"), sym("i16"), sym("p"), 0n, [sym("trunc"), sym("i16"), 11824n]],
              [
                sym("$x12"),
                sym("sign"),
                [sym("store"), sym("i8"), sym("buf"), 0n, [sym("trunc"), sym("i8"), 45n]]
              ],
              [sym("ret"), [sym("-"), [sym("+"), sym("sign"), 18n], sym("exp")]]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Compact float, vector reduction, BLAS, and diet routines (part 1). */
// local
function xaAirRtW1nGrpc1(): unknown {
  return [
    [
      sym("routine"),
      "rt_f64_unbox",
      [[sym("x"), sym("val")]],
      sym("f64"),
      [
        sym("$x8"),
        [sym("w"), [sym("val->i64"), sym("x")], sym("tg"), [sym("and"), sym("w"), 7n]],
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
      sym("f64"),
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
        [
          sym("$x11"),
          [sym("!="), [sym("and"), sym("w"), 7n], 6n],
          [sym("call-void"), "rt_err_not_num"],
          [sym("ret"), [sym("bits->f64"), 0n]]
        ],
        [
          sym("let*"),
          [
            [
              sym("$x2"),
              sym("obj"),
              [sym("-"), sym("w"), 6n],
              sym("sign"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n],
              sym("nl"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]
            ],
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
            sym("$x8"),
            [
              sym("top_idx"),
              [sym("-"), sym("nl"), 1n],
              sym("l0"),
              [sym("$x29"), sym("lp"), [sym("*"), sym("top_idx"), 4n]],
              sym("hi64"),
              [sym("shl"), sym("l0"), 32n],
              sym("lo32"),
              0n,
              sym("sticky"),
              0n
            ],
            [
              sym("$x15"),
              [sym(">="), sym("top_idx"), 1n],
              sym("hi64"),
              [sym("or"), sym("hi64"), [sym("$x29"), sym("lp"), [sym("*"), [sym("-"), sym("top_idx"), 1n], 4n]]]
            ],
            [
              sym("$x15"),
              [sym(">="), sym("top_idx"), 2n],
              sym("lo32"),
              [sym("$x29"), sym("lp"), [sym("*"), [sym("-"), sym("top_idx"), 2n], 4n]]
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
                  [sym("or"), sym("sticky"), [sym("$x29"), sym("lp"), [sym("*"), sym("si"), 4n]]]
                ]
              ]
            ],
            [
              sym("$x8"),
              [
                sym("lz"),
                [sym("clz"), sym("hi64")],
                sym("norm64"),
                [
                  sym("if"),
                  [sym(">"), sym("lz"), 0n],
                  [
                    sym("or"),
                    [sym("shl"), sym("hi64"), sym("lz")],
                    [sym("shr"), sym("lo32"), [sym("-"), 32n, sym("lz")]]
                  ],
                  sym("hi64")
                ],
                sym("rem_lo32"),
                [
                  sym("if"),
                  [sym(">"), sym("lz"), 0n],
                  [sym("and"), [sym("shl"), sym("lo32"), sym("lz")], 4294967295n],
                  sym("lo32")
                ],
                sym("exp"),
                [sym("-"), [sym("+"), [sym("shl"), sym("top_idx"), 5n], 31n], sym("lz")],
                sym("mant"),
                [sym("shr"), sym("norm64"), 11n],
                sym("rem11"),
                [sym("and"), sym("norm64"), 2047n],
                sym("rnd"),
                [sym("shr"), sym("rem11"), 10n],
                sym("stk"),
                [sym("or"), [sym("and"), sym("rem11"), 1023n], [sym("or"), sym("rem_lo32"), sym("sticky")]]
              ],
              [
                sym("$x12"),
                sym("rnd"),
                [
                  sym("$x11"),
                  [sym("or"), [sym("!="), sym("stk"), 0n], [sym("!="), [sym("and"), sym("mant"), 1n], 0n]],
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
              ],
              [
                sym("$x8"),
                [
                  sym("bexp"),
                  [sym("+"), sym("exp"), 1023n],
                  sym("fbits"),
                  [
                    sym("if"),
                    [sym(">="), sym("bexp"), 2047n],
                    9218868437227405312n,
                    [sym("$x28"), sym("bexp"), 52n, [sym("and"), sym("mant"), 4503599627370495n]]
                  ]
                ],
                [
                  sym("$x15"),
                  [sym("<"), sym("sign"), 0n],
                  sym("fbits"),
                  [sym("xor"), sym("fbits"), -9223372036854775808n]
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
      sym("val"),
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
    [sym("routine"), "rt_b_f64_sqrt", 2n, sym("fsqrt")],
    [sym("routine"), "rt_b_f64_floor", 2n, sym("ffloor")],
    [sym("routine"), "rt_b_f64_ceil", 2n, sym("fceil")],
    [sym("routine"), "rt_b_f64_trunc", 2n, sym("ftrunc")],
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
          [
            sym("$x2"),
            sym("bits"),
            [sym("f64->bits"), sym("f")],
            sym("abs_bits"),
            [sym("and"), sym("bits"), 9223372036854775807n]
          ]
        ],
        [
          sym("$x11"),
          [sym("u>="), sym("abs_bits"), 4890909195324358656n],
          [
            sym("$x16"),
            [sym("=="), sym("bits"), -4332462841530417152n],
            "rt_i64_to_val",
            -9223372036854775808n
          ],
          [sym("call-void"), "rt_err_f64_int"],
          [sym("ret"), [null]]
        ],
        [sym("tailcall"), "rt_i64_to_val", [sym("f64->i64"), sym("f")]]
      ]
    ],
    [
      sym("routine"),
      "rt_f64_pow10",
      [[sym("e"), sym("i64")]],
      sym("f64"),
      [
        sym("$x14"),
        [sym("u<="), sym("e"), 22n],
        [
          sym("loadx"),
          sym("f64"),
          [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_f64_pow10"]]],
          sym("e"),
          8n,
          0n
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
            sym("$x15"),
            [sym("!="), [sym("and"), sym("n"), 1n], 0n],
            sym("res"),
            [sym("fmul"), sym("res"), sym("cur")]
          ],
          [sym("set!"), sym("n"), [sym("shr"), sym("n"), 1n]],
          [sym("$x15"), [sym(">"), sym("n"), 0n], sym("cur"), [sym("fmul"), sym("cur"), sym("cur")]]
        ],
        [sym("ret"), sym("res")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_f64",
      [[sym("x"), sym("val")]],
      sym("val"),
      [
        sym("$x8"),
        [sym("w"), [sym("val->i64"), sym("x")], sym("tg"), [sym("and"), sym("w"), 7n]],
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
            [[sym("f"), sym("f64"), [sym("call"), "rt_w1d_big_to_f64", sym("x")]]],
            [sym("tailcall"), "rt_f64_box", sym("f")]
          ]
        ],
        [sym("$x16"), [sym("=="), sym("tg"), 2n], "rt_f64_parse_str", sym("x")],
        [sym("call-void"), "rt_err_not_num"],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_f64_from_i64_u",
      [[sym("x"), sym("val")]],
      sym("f64"),
      [
        sym("$x8"),
        [sym("w"), [sym("val->i64"), sym("x")], sym("tg"), [sym("and"), sym("w"), 7n]],
        [sym("if"), [sym("=="), sym("tg"), 0n], [sym("ret"), [sym("i64->f64"), [sym("sar"), sym("w"), 3n]]]],
        [sym("if"), [sym("=="), sym("tg"), 6n], [sym("tailcall"), "rt_w1d_big_to_f64", sym("x")]],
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
        [sym("call-void"), "rt_err_not_num"],
        [sym("ret"), [sym("bits->f64"), 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_f64_i64",
      [[sym("x"), sym("val")]],
      sym("val"),
      [
        sym("$x8"),
        [sym("w"), [sym("val->i64"), sym("x")], sym("tg"), [sym("and"), sym("w"), 7n]],
        [
          sym("if"),
          [sym("=="), sym("tg"), 0n],
          [sym("tailcall"), "rt_f64_box", [sym("i64->f64"), [sym("sar"), sym("w"), 3n]]]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 6n],
          [
            sym("let"),
            [[sym("f"), sym("f64"), [sym("call"), "rt_w1d_big_to_f64", sym("x")]]],
            [sym("tailcall"), "rt_f64_box", sym("f")]
          ]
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
        [sym("call-void"), "rt_err_not_num"],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_ryu_ent_mv",
      [[sym("$x7"), sym("q"), sym("is_inv")]],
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
                sym("$x13"),
                sym("is_inv"),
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
    ]
  ];
}

/** Compact float, vector reduction, BLAS, and diet routines (part 2). */
// local
function xaAirRtW1nGrpc2(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1n_ryu_ent_cold",
      [[sym("$x7"), sym("q"), sym("is_inv")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("rem"), 0n, sym("blo"), 0n, sym("bhi"), 0n, sym("delta"), 0n, sym("corr"), 0n],
        [
          sym("$x13"),
          sym("is_inv"),
          [
            sym("let*"),
            [
              [sym("bsp_a"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_ryu_bsp"]]],
              [sym("bsp_p"), sym("ptr"), [sym("i64->ptr"), sym("bsp_a")]],
              [sym("$x2"), sym("bi"), [sym("$x19"), sym("q"), 2521n, 16n], sym("bq"), [sym("*"), sym("bi"), 26n]]
            ],
            [
              sym("$x10"),
              sym("rem"),
              [sym("-"), sym("q"), sym("bq")],
              sym("blo"),
              [sym("load"), sym("i64"), sym("bsp_p"), [sym("*"), sym("bi"), 16n]],
              sym("bhi"),
              [sym("load"), sym("i64"), sym("bsp_p"), [sym("$x22"), sym("bi"), 16n, 8n]]
            ],
            [sym("if"), [sym("=="), sym("rem"), 0n], [sym("ret"), sym("blo"), sym("bhi")]],
            [
              sym("set!"),
              sym("delta"),
              [sym("-"), [sym("$x19"), sym("q"), 1217359n, 19n], [sym("$x19"), sym("bq"), 1217359n, 19n]]
            ],
            [
              sym("$x8"),
              [
                sym("csp_a"),
                [sym("val->i64"), [sym("data"), "rt_d_ryu_csp"]],
                sym("cw"),
                [sym("$x6"), sym("csp_a"), [sym("*"), [sym("shr"), sym("q"), 5n], 8n]],
                sym("sh"),
                [sym("shl"), [sym("and"), sym("q"), 31n], 1n]
              ],
              [sym("set!"), sym("corr"), [sym("$x21"), sym("cw"), sym("sh"), 3n]]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("binv_a"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_ryu_binv"]]],
              [sym("binv_p"), sym("ptr"), [sym("i64->ptr"), sym("binv_a")]],
              [
                sym("$x2"),
                sym("bi"),
                [sym("$x19"), [sym("+"), sym("q"), 25n], 2521n, 16n],
                sym("bq"),
                [sym("*"), sym("bi"), 26n]
              ]
            ],
            [
              sym("$x10"),
              sym("rem"),
              [sym("-"), sym("bq"), sym("q")],
              sym("blo"),
              [sym("load"), sym("i64"), sym("binv_p"), [sym("*"), sym("bi"), 16n]],
              sym("bhi"),
              [sym("load"), sym("i64"), sym("binv_p"), [sym("$x22"), sym("bi"), 16n, 8n]]
            ],
            [sym("if"), [sym("=="), sym("rem"), 0n], [sym("ret"), sym("blo"), sym("bhi")]],
            [
              sym("set!"),
              sym("delta"),
              [sym("-"), [sym("$x19"), sym("bq"), 1217359n, 19n], [sym("$x19"), sym("q"), 1217359n, 19n]]
            ],
            [sym("$x13"), sym("blo"), [sym("$x24"), sym("bhi"), 1n]],
            [sym("$x24"), sym("blo"), 1n],
            [
              sym("$x8"),
              [
                sym("cinv_a"),
                [sym("val->i64"), [sym("data"), "rt_d_ryu_cinv"]],
                sym("cw"),
                [sym("$x6"), sym("cinv_a"), [sym("*"), [sym("shr"), sym("q"), 5n], 8n]],
                sym("sh"),
                [sym("shl"), [sym("and"), sym("q"), 31n], 1n]
              ],
              [sym("set!"), sym("corr"), [sym("+"), [sym("$x21"), sym("cw"), sym("sh"), 3n], 1n]]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("p5_p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_ryu_p5"]]]],
            [
              sym("$x2"),
              sym("p5"),
              [sym("loadx"), sym("i64"), sym("p5_p"), sym("rem"), 8n, 0n],
              sym("p0_lo"),
              [sym("*"), sym("blo"), sym("p5")],
              sym("p0_hi"),
              [sym("umulh"), sym("blo"), sym("p5")],
              sym("p1_lo"),
              [sym("*"), sym("bhi"), sym("p5")],
              sym("p1_hi"),
              [sym("umulh"), sym("bhi"), sym("p5")],
              sym("mid"),
              [sym("+"), sym("p0_hi"), sym("p1_lo")],
              sym("carry"),
              [sym("if"), [sym("u<"), sym("mid"), sym("p0_hi")], 1n, 0n],
              sym("top"),
              [sym("+"), sym("p1_hi"), sym("carry")],
              sym("sh_inv"),
              [sym("-"), 64n, sym("delta")],
              sym("r_lo"),
              [sym("$x20"), [sym("shr"), sym("p0_lo"), sym("delta")], sym("mid"), sym("sh_inv")],
              sym("r_hi"),
              [sym("$x20"), [sym("shr"), sym("mid"), sym("delta")], sym("top"), sym("sh_inv")],
              sym("f_lo"),
              [sym("+"), sym("r_lo"), sym("corr")],
              sym("f_hi"),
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
      [[sym("$x7"), sym("vr"), sym("vp"), sym("vm"), sym("jf")], [sym("buf"), sym("ptr")]],
      sym("i64"),
      [
        sym("$x12"),
        [sym("and"), sym("jf"), 3072n],
        [sym("tailcall"), "rt_ryu_shorten_slow", sym("vr"), sym("vp"), sym("vm"), sym("jf"), sym("buf")]
      ],
      [
        sym("$x9"),
        [
          sym("qvp0"),
          [sym("$x17"), sym("vp"), -3689348814741910323n, 3n],
          sym("qvm0"),
          [sym("$x17"), sym("vm"), -3689348814741910323n, 3n]
        ],
        [
          sym("$x16"),
          [sym("u<="), sym("qvp0"), sym("qvm0")],
          "rt_ryu_emit_digits",
          [sym("+"), sym("vr"), [sym("select"), [sym("=="), sym("vr"), sym("vm")], 1n, 0n]],
          [sym("sar"), sym("jf"), 16n],
          [sym("$x21"), sym("jf"), 8n, 1n],
          sym("buf")
        ],
        [
          sym("$x9"),
          [
            sym("qvp1"),
            [sym("$x17"), sym("qvp0"), -3689348814741910323n, 3n],
            sym("qvm1"),
            [sym("$x17"), sym("qvm0"), -3689348814741910323n, 3n]
          ],
          [
            sym("if"),
            [sym("u<="), sym("qvp1"), sym("qvm1")],
            [
              sym("$x8"),
              [
                sym("qvr0"),
                [sym("$x17"), sym("vr"), -3689348814741910323n, 3n],
                sym("ru0"),
                [sym("$x25"), [sym("u>="), [sym("$x18"), sym("vr"), sym("qvr0"), 10n], 5n]]
              ],
              [
                sym("tailcall"),
                "rt_ryu_emit_digits",
                [sym("+"), sym("qvr0"), [sym("select"), [sym("=="), sym("qvr0"), sym("qvm0")], 1n, sym("ru0")]],
                [sym("+"), [sym("sar"), sym("jf"), 16n], 1n],
                [sym("$x21"), sym("jf"), 8n, 1n],
                sym("buf")
              ]
            ]
          ],
          [
            sym("$x9"),
            [
              sym("qvp2"),
              [sym("$x17"), sym("qvp1"), -3689348814741910323n, 3n],
              sym("qvm2"),
              [sym("$x17"), sym("qvm1"), -3689348814741910323n, 3n]
            ],
            [
              sym("if"),
              [sym("u<="), sym("qvp2"), sym("qvm2")],
              [
                sym("$x8"),
                [
                  sym("qvr1"),
                  [sym("$x17"), [sym("shr"), sym("vr"), 2n], 2951479051793528259n, 2n],
                  sym("ru1"),
                  [sym("$x25"), [sym("u>="), [sym("$x18"), sym("vr"), sym("qvr1"), 100n], 50n]]
                ],
                [
                  sym("tailcall"),
                  "rt_ryu_emit_digits",
                  [sym("+"), sym("qvr1"), [sym("select"), [sym("=="), sym("qvr1"), sym("qvm1")], 1n, sym("ru1")]],
                  [sym("+"), [sym("sar"), sym("jf"), 16n], 2n],
                  [sym("$x21"), sym("jf"), 8n, 1n],
                  sym("buf")
                ]
              ]
            ],
            [
              sym("tailcall"),
              "rt_w1n_ryu_shorten_long",
              sym("vr"),
              sym("qvp2"),
              sym("qvm2"),
              [sym("+"), [sym("and"), sym("jf"), -16n], 196608n],
              sym("buf")
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_ryu_shorten_long",
      [[sym("$x7"), sym("vr_in"), sym("vp_in"), sym("vm_in"), sym("jf_in")], [sym("buf"), sym("ptr")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("vp"), sym("vp_in"), sym("vm"), sym("vm_in"), sym("jf"), sym("jf_in")],
        [
          sym("$x1"),
          52n,
          [
            [
              [sym("$x17"), sym("vp"), -6067343680855748867n, 26n],
              [sym("$x17"), sym("vm"), -6067343680855748867n, 26n],
              524296n
            ],
            [
              [sym("$x17"), sym("vp"), 3777893186295716171n, 11n],
              [sym("$x17"), sym("vm"), 3777893186295716171n, 11n],
              262148n
            ],
            [
              [sym("$x17"), [sym("shr"), sym("vp"), 2n], 2951479051793528259n, 2n],
              [sym("$x17"), [sym("shr"), sym("vm"), 2n], 2951479051793528259n, 2n],
              131074n
            ],
            [
              [sym("$x17"), sym("vp"), -3689348814741910323n, 3n],
              [sym("$x17"), sym("vm"), -3689348814741910323n, 3n],
              65537n
            ]
          ]
        ],
        [
          sym("$x9"),
          [
            sym("vr"),
            [sym("$x17"), [sym("shr"), sym("vr_in"), 3n], 2361183241434822607n, 4n],
            sym("rem"),
            [sym("and"), sym("jf"), 15n]
          ],
          [
            sym("$x12"),
            [sym("and"), sym("rem"), 8n],
            [sym("set!"), sym("vr"), [sym("$x17"), sym("vr"), -6067343680855748867n, 26n]]
          ],
          [
            sym("$x12"),
            [sym("and"), sym("rem"), 4n],
            [sym("set!"), sym("vr"), [sym("$x17"), sym("vr"), 3777893186295716171n, 11n]]
          ],
          [
            sym("$x12"),
            [sym("and"), sym("rem"), 2n],
            [sym("set!"), sym("vr"), [sym("$x17"), [sym("shr"), sym("vr"), 2n], 2951479051793528259n, 2n]]
          ],
          [
            sym("$x12"),
            [sym("and"), sym("rem"), 1n],
            [sym("set!"), sym("vr"), [sym("$x17"), sym("vr"), -3689348814741910323n, 3n]]
          ],
          [
            sym("$x8"),
            [
              sym("p10"),
              [
                sym("loadx"),
                sym("i64"),
                [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_ryu_pow10_u64"]]],
                [sym("+"), sym("rem"), 3n],
                8n,
                0n
              ],
              sym("ru"),
              [
                sym("$x25"),
                [sym("u>="), [sym("$x18"), sym("vr_in"), sym("vr"), sym("p10")], [sym("shr"), sym("p10"), 1n]]
              ]
            ],
            [
              sym("tailcall"),
              "rt_ryu_emit_digits",
              [sym("+"), sym("vr"), [sym("select"), [sym("=="), sym("vr"), sym("vm")], 1n, sym("ru")]],
              [sym("sar"), sym("jf"), 16n],
              [sym("$x21"), sym("jf"), 8n, 1n],
              sym("buf")
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Compact float, vector reduction, BLAS, and diet routines (part 3). */
// local
function xaAirRtW1nGrpc3(): unknown {
  return [
    [
      sym("routine"),
      "rt_ryu_shorten_slow",
      [[sym("$x7"), sym("vr_in"), sym("vp_in"), sym("vm_in"), sym("jf")], [sym("buf"), sym("ptr")]],
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("vr"),
          sym("vr_in"),
          sym("vp"),
          sym("vp_in"),
          sym("vm"),
          sym("vm_in"),
          sym("even"),
          [sym("$x21"), sym("jf"), 9n, 1n],
          sym("vr_tz"),
          [sym("$x21"), sym("jf"), 10n, 1n],
          sym("vm_tz"),
          [sym("$x21"), sym("jf"), 11n, 1n],
          sym("removed"),
          0n,
          sym("last_rem"),
          0n,
          sym("m10"),
          -3689348814741910323n
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("$x9"),
            [
              sym("qvp"),
              [sym("$x17"), sym("vp"), -6067343680855748867n, 26n],
              sym("qvm"),
              [sym("$x17"), sym("vm"), -6067343680855748867n, 26n]
            ],
            [sym("if"), [sym("u<="), sym("qvp"), sym("qvm")], [sym("break")]],
            [
              sym("$x8"),
              [
                sym("qvr"),
                [sym("$x17"), sym("vr"), -6067343680855748867n, 26n],
                sym("rvr"),
                [sym("$x18"), sym("vr"), sym("qvr"), 100000000n],
                sym("top"),
                [sym("$x19"), sym("rvr"), 112589991n, 50n]
              ],
              [
                sym("$x10"),
                sym("vm_tz"),
                [sym("select"), [sym("=="), sym("vm"), [sym("*"), sym("qvm"), 100000000n]], sym("vm_tz"), 0n],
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
                ],
                sym("last_rem"),
                sym("top"),
                sym("vr"),
                sym("qvr"),
                sym("vp"),
                sym("qvp"),
                sym("vm"),
                sym("qvm")
              ],
              [sym("$x23"), sym("removed"), 8n]
            ]
          ]
        ],
        [
          sym("$x9"),
          [
            sym("qvp4"),
            [sym("$x17"), sym("vp"), 3777893186295716171n, 11n],
            sym("qvm4"),
            [sym("$x17"), sym("vm"), 3777893186295716171n, 11n]
          ],
          [
            sym("if"),
            [sym("u>"), sym("qvp4"), sym("qvm4")],
            [
              sym("$x8"),
              [
                sym("qvr4"),
                [sym("$x17"), sym("vr"), 3777893186295716171n, 11n],
                sym("rvr4"),
                [sym("$x18"), sym("vr"), sym("qvr4"), 10000n],
                sym("top4"),
                [sym("$x19"), sym("rvr4"), 67109n, 26n]
              ],
              [
                sym("$x10"),
                sym("vm_tz"),
                [sym("select"), [sym("=="), sym("vm"), [sym("*"), sym("qvm4"), 10000n]], sym("vm_tz"), 0n],
                sym("vr_tz"),
                [
                  sym("select"),
                  [
                    sym("and"),
                    [sym("=="), sym("last_rem"), 0n],
                    [sym("=="), sym("rvr4"), [sym("*"), sym("top4"), 1000n]]
                  ],
                  sym("vr_tz"),
                  0n
                ],
                sym("last_rem"),
                sym("top4"),
                sym("vr"),
                sym("qvr4"),
                sym("vp"),
                sym("qvp4"),
                sym("vm"),
                sym("qvm4")
              ],
              [sym("$x23"), sym("removed"), 4n]
            ]
          ]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("$x9"),
            [
              sym("qvp"),
              [sym("$x17"), sym("vp"), sym("m10"), 3n],
              sym("qvm"),
              [sym("$x17"), sym("vm"), sym("m10"), 3n]
            ],
            [sym("if"), [sym("u<="), sym("qvp"), sym("qvm")], [sym("break")]],
            [
              sym("$x8"),
              [
                sym("vm_rem"),
                [sym("$x18"), sym("vm"), sym("qvm"), 10n],
                sym("qvr"),
                [sym("$x17"), sym("vr"), sym("m10"), 3n],
                sym("vr_rem"),
                [sym("$x18"), sym("vr"), sym("qvr"), 10n]
              ],
              [
                sym("$x10"),
                sym("vm_tz"),
                [sym("select"), [sym("=="), sym("vm_rem"), 0n], sym("vm_tz"), 0n],
                sym("vr_tz"),
                [sym("select"), [sym("=="), sym("last_rem"), 0n], sym("vr_tz"), 0n],
                sym("last_rem"),
                sym("vr_rem"),
                sym("vr"),
                sym("qvr"),
                sym("vp"),
                sym("qvp"),
                sym("vm"),
                sym("qvm")
              ],
              [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 1n]]
            ]
          ]
        ],
        [
          sym("$x12"),
          sym("vm_tz"),
          [
            sym("while"),
            [sym("=="), 1n, 1n],
            [
              sym("$x8"),
              [
                sym("qvm"),
                [sym("$x17"), sym("vm"), sym("m10"), 3n],
                sym("vm_rem"),
                [sym("$x18"), sym("vm"), sym("qvm"), 10n]
              ],
              [sym("$x12"), sym("vm_rem"), [sym("break")]],
              [sym("set!"), sym("vr_tz"), [sym("select"), [sym("=="), sym("last_rem"), 0n], sym("vr_tz"), 0n]],
              [
                sym("$x8"),
                [
                  sym("qvr"),
                  [sym("$x17"), sym("vr"), sym("m10"), 3n],
                  sym("vr_rem"),
                  [sym("$x18"), sym("vr"), sym("qvr"), 10n],
                  sym("qvp"),
                  [sym("$x17"), sym("vp"), sym("m10"), 3n]
                ],
                [
                  sym("$x10"),
                  sym("last_rem"),
                  sym("vr_rem"),
                  sym("vr"),
                  sym("qvr"),
                  sym("vp"),
                  sym("qvp"),
                  sym("vm"),
                  sym("qvm")
                ],
                [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 1n]]
              ]
            ]
          ]
        ],
        [
          sym("$x15"),
          [
            sym("and"),
            [sym("!="), sym("vr_tz"), 0n],
            [sym("=="), sym("last_rem"), 5n],
            [sym("=="), [sym("and"), sym("vr"), 1n], 0n]
          ],
          sym("last_rem"),
          4n
        ],
        [
          sym("$x15"),
          [
            sym("or"),
            [
              sym("and"),
              [sym("=="), sym("vr"), sym("vm")],
              [sym("or"), [sym("=="), sym("even"), 0n], [sym("=="), sym("vm_tz"), 0n]]
            ],
            [sym("u>="), sym("last_rem"), 5n]
          ],
          sym("vr"),
          [sym("+"), sym("vr"), 1n]
        ],
        [
          sym("tailcall"),
          "rt_ryu_emit_digits",
          sym("vr"),
          [sym("+"), [sym("sar"), sym("jf"), 16n], sym("removed")],
          [sym("$x21"), sym("jf"), 8n, 1n],
          sym("buf")
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_f64_to_str_raw",
      [[sym("f"), sym("f64")]],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("bits"),
          [sym("f64->bits"), sym("f")],
          sym("sign"),
          [sym("shr"), sym("bits"), 63n],
          sym("abs_bits"),
          [sym("and"), sym("bits"), 9223372036854775807n]
        ],
        [
          sym("$x16"),
          [sym("u>="), [sym("-"), sym("abs_bits"), 1n], 9218868437227405311n],
          "rt_w1n_f64_str_special",
          sym("abs_bits"),
          sym("sign")
        ],
        [
          sym("$x8"),
          [sym("cur"), [sym("hp-get")], sym("chk"), [sym("+"), sym("cur"), 48n]],
          [
            sym("if"),
            [sym("and"), [sym("u>="), sym("chk"), sym("cur")], [sym("u<="), sym("chk"), [sym("hl-get")]]],
            [
              sym("let*"),
              [
                [
                  sym("$x2"),
                  sym("len"),
                  [
                    sym("call"),
                    "rt_ryu_format",
                    sym("abs_bits"),
                    sym("sign"),
                    [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]]
                  ],
                  sym("totb"),
                  [sym("and"), [sym("+"), sym("len"), 24n], -8n]
                ],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]
              ],
              [sym("hp-set"), [sym("+"), sym("cur"), sym("totb")]],
              [
                sym("$x3"),
                sym("pp"),
                0n,
                [sym("or"), [sym("shl"), sym("totb"), 8n], 16n],
                8n,
                sym("len"),
                [sym("+"), 16n, sym("len")],
                0n
              ],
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
      [[sym("$x7"), sym("abs_bits"), sym("sign")]],
      sym("val"),
      [sym("$x14"), [sym("u>"), sym("abs_bits"), 9218868437227405312n], [sym("data"), "rt_d_nan"]],
      [
        sym("$x14"),
        [sym("=="), sym("abs_bits"), 9218868437227405312n],
        [sym("$x12"), sym("sign"), [sym("data"), "rt_d_neg_inf"], [sym("data"), "rt_d_inf"]]
      ],
      [
        sym("ret"),
        [sym("$x12"), sym("sign"), [sym("data"), "rt_d_neg_zero"], [sym("data"), "rt_d_pos_zero"]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_f64_str_slow",
      [[sym("$x7"), sym("abs_bits"), sym("sign")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("buf"), sym("ptr"), [sym("ptr+"), [sym("alloca"), 48n], 8n]],
          [
            sym("$x2"),
            sym("buf_i"),
            [sym("ptr->i64"), sym("buf")],
            sym("len"),
            [sym("call"), "rt_ryu_format", sym("abs_bits"), sym("sign"), sym("buf")]
          ],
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
    ]
  ];
}

/** Compact float, vector reduction, BLAS, and diet routines (part 4). */
// local
function xaAirRtW1nGrpc4(): unknown {
  return [
    [
      sym("routine"),
      "rt_b_f64_to_str",
      [[sym("x"), sym("val")]],
      sym("val"),
      [
        sym("$x8"),
        [sym("w"), [sym("val->i64"), sym("x")], sym("tg"), [sym("and"), sym("w"), 7n]],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let"),
            [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]]],
            [
              sym("$x16"),
              [sym("=="), [sym("and"), [sym("load"), sym("i64"), sym("p"), 0n], 248n], 216n],
              "rt_f64_to_str_raw",
              [sym("load"), sym("f64"), sym("p"), 8n]
            ],
            [sym("tailcall"), "rt_w1n_fmt_bad"]
          ]
        ],
        [
          sym("$x16"),
          [sym("=="), sym("tg"), 0n],
          "rt_f64_to_str_raw",
          [sym("i64->f64"), [sym("sar"), sym("w"), 3n]]
        ],
        [sym("$x16"), [sym("=="), sym("tg"), 6n], "rt_w1n_f64_str_big", sym("x")],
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
      8n,
      [
        [
          [
            sym("$x16"),
            [sym("u>="), [sym("+"), sym("q"), 63n], 127n],
            "rt_w1n_el_core_cold",
            sym("w0"),
            sym("q")
          ]
        ]
      ],
      [
        sym("let"),
        [
          [sym("k"), sym("i64"), [sym("+"), [sym("$x19"), sym("q"), 1217359n, 19n], 1n]],
          [
            sym("ep"),
            sym("ptr"),
            [
              sym("i64->ptr"),
              [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_pos"]], [sym("shl"), sym("q"), 4n]]
            ]
          ]
        ],
        [
          sym("$x10"),
          sym("exp2_base"),
          [sym("+"), [sym("-"), [sym("+"), sym("k"), sym("q")], sym("lz")], 10n],
          sym("elo"),
          [sym("load"), sym("i64"), sym("ep"), 0n],
          sym("ehi"),
          [sym("load"), sym("i64"), sym("ep"), 8n]
        ]
      ],
      [
        sym("let*"),
        [
          [
            sym("$x2"),
            sym("ae"),
            [sym("-"), 0n, sym("q")],
            sym("k"),
            [sym("+"), [sym("$x19"), sym("ae"), 1217359n, 19n], 1n]
          ],
          [
            sym("ep"),
            sym("ptr"),
            [
              sym("i64->ptr"),
              [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_w1n_ryu_hot_inv"]], [sym("shl"), sym("ae"), 4n]]
            ]
          ]
        ],
        [
          sym("$x10"),
          sym("exp2_base"),
          [sym("-"), [sym("-"), [sym("-"), 11n, sym("lz")], sym("ae")], sym("k")],
          sym("elo"),
          [sym("load"), sym("i64"), sym("ep"), 0n],
          sym("ehi"),
          [sym("load"), sym("i64"), sym("ep"), 8n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_el_scan",
      [[sym("s"), sym("val")]],
      sym("i64"),
      [
        sym("let*"),
        [
          [
            sym("$x2"),
            sym("os"),
            [sym("-"), [sym("val->i64"), sym("s")], 2n],
            sym("slen"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8n]
          ],
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("os"), 16n]]],
          [sym("$x2"), sym("i"), 0n, sym("neg"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("slen")],
          [
            sym("$x9"),
            [sym("c"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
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
          sym("$x9"),
          [sym("c0"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
          [
            sym("if"),
            [sym("=="), sym("c0"), 45n],
            [sym("progn"), [sym("set!"), sym("neg"), 1n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]],
            [sym("if"), [sym("=="), sym("c0"), 43n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]]
          ]
        ],
        [
          sym("$x9"),
          [sym("w"), 0n, sym("nd"), 0n, sym("exp_adj"), 0n, sym("trunc_f"), 0n],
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
                    [sym("set!"), sym("w"), [sym("$x22"), sym("w"), 10n, sym("d")]],
                    [sym("set!"), sym("nd"), [sym("+"), sym("nd"), 1n]]
                  ],
                  [
                    sym("progn"),
                    [sym("$x23"), sym("exp_adj"), 1n],
                    [sym("$x15"), [sym("!="), sym("d"), 0n], sym("trunc_f"), 1n]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [
            sym("$x11"),
            [
              sym("and"),
              [sym("<"), sym("i"), sym("slen")],
              [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 46n]
            ],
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
                      [sym("set!"), sym("w"), [sym("$x22"), sym("w"), 10n, sym("d")]],
                      [sym("set!"), sym("nd"), [sym("+"), sym("nd"), 1n]],
                      [sym("$x24"), sym("exp_adj"), 1n]
                    ],
                    [sym("$x15"), [sym("!="), sym("d"), 0n], sym("trunc_f"), 1n]
                  ],
                  [sym("$x24"), sym("exp_adj"), 1n]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ]
          ],
          [
            sym("$x9"),
            [
              sym("e_val"),
              [sym("call"), "rt_w1n_scan_dec_exp", [sym("+"), sym("os"), 16n], sym("slen"), sym("i")]
            ],
            [
              sym("$x9"),
              [sym("q"), [sym("+"), sym("exp_adj"), sym("e_val")]],
              [sym("if"), [sym("=="), sym("w"), 0n], [sym("ret"), -1n]],
              [
                sym("$x14"),
                [sym(">"), sym("q"), 308n],
                [
                  sym("if"),
                  [sym("!="), sym("neg"), 0n],
                  [sym("xor"), 9218868437227405312n, -9223372036854775808n],
                  9218868437227405312n
                ]
              ],
              [
                sym("$x14"),
                [sym("<"), sym("q"), -342n],
                [sym("if"), [sym("!="), sym("neg"), 0n], -9223372036854775808n, 0n]
              ],
              [
                sym("$x9"),
                [sym("res"), [sym("call"), "rt_el_core", sym("w"), sym("q")]],
                [sym("if"), [sym("=="), sym("res"), -1n], [sym("ret"), -1n]],
                [
                  sym("$x12"),
                  sym("trunc_f"),
                  [
                    sym("$x9"),
                    [sym("res2"), [sym("call"), "rt_el_core", [sym("+"), sym("w"), 1n], sym("q")]],
                    [sym("if"), [sym("!="), sym("res"), sym("res2")], [sym("ret"), -1n]]
                  ]
                ],
                [
                  sym("$x15"),
                  [sym("!="), sym("neg"), 0n],
                  sym("res"),
                  [sym("xor"), sym("res"), -9223372036854775808n]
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
      sym("i64"),
      [
        sym("$x8"),
        [sym("w"), [sym("val->i64"), sym("x")], sym("tg"), [sym("and"), sym("w"), 7n]],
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
            [
              sym("$x2"),
              sym("obj"),
              [sym("-"), sym("w"), 6n],
              sym("nl"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]
            ],
            [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("obj"), 24n]]]
          ],
          [
            sym("while"),
            [sym(">"), sym("nl"), 0n],
            [
              sym("$x9"),
              [
                sym("top"),
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("load"), sym("i32"), sym("lp"), [sym("*"), [sym("-"), sym("nl"), 1n], 4n]]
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
          [
            sym("$x2"),
            sym("ob0"),
            [sym("-"), [sym("val->i64"), sym("bx")], 6n],
            sym("nx"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 16n],
            sym("sx"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 8n],
            sym("ws"),
            [sym("shr"), sym("shift"), 5n],
            sym("bs"),
            [sym("and"), sym("shift"), 31n],
            sym("out_n"),
            [sym("+"), sym("nx"), [sym("+"), sym("ws"), 1n]]
          ],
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
          [sym("$x2"), sym("i"), 0n, sym("carry"), 0n]
        ],
        [
          sym("$x13"),
          sym("bs"),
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
                sym("$x8"),
                [
                  sym("v"),
                  [sym("$x29"), sym("lx"), [sym("*"), sym("i"), 4n]],
                  sym("nv"),
                  [sym("$x28"), sym("v"), sym("bs"), sym("carry")]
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
    ]
  ];
}

/** Compact float, vector reduction, BLAS, and diet routines (part 5). */
// local
function xaAirRtW1nGrpc5(): unknown {
  return [
    [
      sym("routine"),
      "rt_big_pow",
      [[sym("$x7"), sym("base"), sym("exp")]],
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
            sym("$x15"),
            [sym("!="), [sym("and"), sym("n"), 1n], 0n],
            sym("acc"),
            [sym("call"), "rt_mul2", sym("acc"), sym("b")]
          ],
          [sym("set!"), sym("n"), [sym("shr"), sym("n"), 1n]],
          [sym("$x15"), [sym(">"), sym("n"), 0n], sym("b"), [sym("call"), "rt_mul2", sym("b"), sym("b")]]
        ],
        [sym("ret"), sym("acc")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_el_core_cold",
      8n,
      null,
      [
        sym("let"),
        [[sym("k"), sym("i64"), [sym("+"), [sym("$x19"), sym("q"), 1217359n, 19n], 1n]]],
        [
          sym("set!"),
          sym("exp2_base"),
          [sym("+"), [sym("-"), [sym("+"), sym("k"), sym("q")], sym("lz")], 10n]
        ],
        [
          sym("let-mv"),
          [[sym("rlo"), sym("i64")], [sym("rhi"), sym("i64")]],
          [sym("call"), "rt_w1n_ryu_ent_cold", sym("q"), 0n],
          [sym("$x10"), sym("elo"), sym("rlo"), sym("ehi"), sym("rhi")]
        ]
      ],
      [
        sym("$x8"),
        [
          sym("ae"),
          [sym("-"), 0n, sym("q")],
          sym("k"),
          [sym("+"), [sym("$x19"), sym("ae"), 1217359n, 19n], 1n]
        ],
        [
          sym("set!"),
          sym("exp2_base"),
          [sym("-"), [sym("-"), [sym("-"), 11n, sym("lz")], sym("ae")], sym("k")]
        ],
        [
          sym("let-mv"),
          [[sym("rlo"), sym("i64")], [sym("rhi"), sym("i64")]],
          [sym("call"), "rt_w1n_ryu_ent_cold", sym("ae"), 1n],
          [sym("$x10"), sym("elo"), sym("rlo"), sym("ehi"), sym("rhi")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_f64_ldexp",
      [[sym("x_in"), sym("f64")], [sym("k_in"), sym("i64")]],
      sym("f64"),
      [
        sym("let"),
        [
          [sym("x"), sym("f64"), sym("x_in")],
          [sym("k"), sym("i64"), sym("k_in")],
          [sym("two64"), sym("f64"), [sym("bits->f64"), 4895412794951729152n]],
          [sym("two"), sym("f64"), [sym("bits->f64"), 4611686018427387904n]]
        ],
        [
          sym("$x1"),
          80n,
          [
            [sym(">="), 64n, sym("fdiv"), sym("two64"), sym("-")],
            [sym(">="), 1n, sym("fdiv"), sym("two"), sym("-")]
          ]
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
    ]
  ];
}

/** Compact float, vector reduction, BLAS, and diet routines (part 6). */
// local
function xaAirRtW1nGrpc6(): unknown {
  return [[sym("routine"), "rt_f64_parse_exact", [[sym("s"), sym("val")]], sym("->"), [sym("val")], [sym("let*"), [
    [
      sym("$x2"),
      sym("os0"),
      [sym("-"), [sym("val->i64"), sym("s")], 2n],
      sym("slen"),
      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os0")], 8n]
    ],
    [sym("sp0"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("os0"), 16n]]],
    [sym("$x2"), sym("i"), 0n, sym("neg"), 0n]
  ], [
    sym("while"),
    [sym("<"), sym("i"), sym("slen")],
    [
      sym("$x9"),
      [sym("c"), [sym("$x5"), sym("sp0"), sym("i")]],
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
  ], [
    sym("if"),
    [sym("<"), sym("i"), sym("slen")],
    [
      sym("$x9"),
      [sym("c0"), [sym("$x5"), sym("sp0"), sym("i")]],
      [
        sym("if"),
        [sym("=="), sym("c0"), 45n],
        [sym("progn"), [sym("set!"), sym("neg"), 1n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]],
        [sym("if"), [sym("=="), sym("c0"), 43n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]]
      ]
    ]
  ], [sym("$x9"), [
    sym("sig"),
    0n,
    sym("frac_len"),
    0n,
    sym("saw_nz"),
    0n,
    sym("saw_digit"),
    0n,
    sym("sticky_800"),
    0n,
    sym("j"),
    sym("i")
  ], [
    sym("while"),
    [sym("<"), sym("j"), sym("slen")],
    [
      sym("$x9"),
      [sym("d"), [sym("-"), [sym("$x5"), sym("sp0"), sym("j")], 48n]],
      [sym("if"), [sym("or"), [sym("<"), sym("d"), 0n], [sym(">"), sym("d"), 9n]], [sym("break")]],
      [sym("set!"), sym("saw_digit"), 1n],
      [
        sym("$x11"),
        [sym("or"), [sym("!="), sym("saw_nz"), 0n], [sym("!="), sym("d"), 0n]],
        [sym("set!"), sym("saw_nz"), 1n],
        [
          sym("if"),
          [sym(">="), sym("sig"), 800n],
          [sym("$x15"), [sym("!="), sym("d"), 0n], sym("sticky_800"), 1n]
        ],
        [sym("set!"), sym("sig"), [sym("+"), sym("sig"), 1n]]
      ],
      [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
    ]
  ], [
    sym("$x11"),
    [
      sym("and"),
      [sym("<"), sym("j"), sym("slen")],
      [sym("=="), [sym("$x5"), sym("sp0"), sym("j")], 46n]
    ],
    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]],
    [
      sym("while"),
      [sym("<"), sym("j"), sym("slen")],
      [
        sym("$x9"),
        [sym("d"), [sym("-"), [sym("$x5"), sym("sp0"), sym("j")], 48n]],
        [sym("if"), [sym("or"), [sym("<"), sym("d"), 0n], [sym(">"), sym("d"), 9n]], [sym("break")]],
        [sym("set!"), sym("saw_digit"), 1n],
        [sym("$x23"), sym("frac_len"), 1n],
        [
          sym("$x11"),
          [sym("or"), [sym("!="), sym("saw_nz"), 0n], [sym("!="), sym("d"), 0n]],
          [sym("set!"), sym("saw_nz"), 1n],
          [
            sym("if"),
            [sym(">="), sym("sig"), 800n],
            [sym("$x15"), [sym("!="), sym("d"), 0n], sym("sticky_800"), 1n]
          ],
          [sym("set!"), sym("sig"), [sym("+"), sym("sig"), 1n]]
        ],
        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
      ]
    ]
  ], [sym("$x9"), [
    sym("e_val"),
    [sym("call"), "rt_w1n_scan_dec_exp", [sym("+"), sym("os0"), 16n], sym("slen"), sym("j")]
  ], [
    sym("$x13"),
    sym("saw_nz"),
    [
      sym("$x9"),
      [
        sym("z_neg"),
        [sym("if"), [sym("and"), [sym("!="), sym("neg"), 0n], [sym("!="), sym("saw_digit"), 0n]], 1n, 0n]
      ],
      [sym("$x27"), [sym("bits->f64"), [sym("$x12"), sym("z_neg"), -9223372036854775808n, 0n]]]
    ]
  ], [
    sym("$x8"),
    [
      sym("keep_sig"),
      [sym("if"), [sym(">"), sym("sig"), 800n], 801n, sym("sig")],
      sym("e"),
      [sym("-"), sym("e_val"), sym("frac_len")],
      sym("e_adj"),
      [
        sym("if"),
        [sym(">"), sym("sig"), 800n],
        [sym("+"), sym("e"), [sym("-"), sym("sig"), 801n]],
        sym("e")
      ]
    ],
    [
      sym("$x16"),
      [sym(">="), [sym("+"), [sym("-"), sym("keep_sig"), 1n], sym("e_adj")], 309n],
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
    ],
    [
      sym("$x16"),
      [sym("<="), [sym("+"), sym("keep_sig"), sym("e_adj")], -326n],
      "rt_f64_box",
      [sym("bits->f64"), [sym("if"), [sym("!="), sym("neg"), 0n], -9223372036854775808n, 0n]]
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
        [
          sym("$x2"),
          sym("k"),
          sym("i"),
          sym("wp"),
          0n,
          sym("nz2"),
          0n,
          sym("max_fill"),
          [sym("if"), [sym(">"), sym("sig"), 800n], 800n, sym("sig")]
        ]
      ],
      [
        sym("while"),
        [sym("and"), [sym("<"), sym("k"), sym("slen")], [sym("<"), sym("wp"), sym("max_fill")]],
        [
          sym("$x9"),
          [sym("d"), [sym("-"), [sym("$x5"), sym("sp"), sym("k")], 48n]],
          [sym("if"), [sym("or"), [sym("<"), sym("d"), 0n], [sym(">"), sym("d"), 9n]], [sym("break")]],
          [
            sym("$x11"),
            [sym("or"), [sym("!="), sym("nz2"), 0n], [sym("!="), sym("d"), 0n]],
            [sym("set!"), sym("nz2"), 1n],
            [sym("$x4"), sym("dp"), sym("wp"), [sym("+"), sym("d"), 48n]],
            [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1n]]
          ],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
        ]
      ],
      [
        sym("$x11"),
        [
          sym("and"),
          [sym("<"), sym("k"), sym("slen")],
          [sym("=="), [sym("$x5"), sym("sp"), sym("k")], 46n],
          [sym("<"), sym("wp"), sym("max_fill")]
        ],
        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]],
        [
          sym("while"),
          [sym("and"), [sym("<"), sym("k"), sym("slen")], [sym("<"), sym("wp"), sym("max_fill")]],
          [
            sym("$x9"),
            [sym("d"), [sym("-"), [sym("$x5"), sym("sp"), sym("k")], 48n]],
            [sym("if"), [sym("or"), [sym("<"), sym("d"), 0n], [sym(">"), sym("d"), 9n]], [sym("break")]],
            [
              sym("$x11"),
              [sym("or"), [sym("!="), sym("nz2"), 0n], [sym("!="), sym("d"), 0n]],
              [sym("set!"), sym("nz2"), 1n],
              [sym("$x4"), sym("dp"), sym("wp"), [sym("+"), sym("d"), 48n]],
              [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1n]]
            ],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
          ]
        ]
      ],
      [
        sym("if"),
        [sym(">"), sym("sig"), 800n],
        [sym("$x4"), sym("dp"), 800n, [sym("$x12"), sym("sticky_800"), 49n, 48n]]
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
            [
              sym("$x2"),
              sym("bl_n"),
              [sym("call"), "rt_big_bitlen", sym("num")],
              sym("bl_d"),
              [sym("call"), "rt_big_bitlen", sym("den")],
              sym("k0"),
              [sym("-"), 52n, [sym("-"), sym("bl_n"), sym("bl_d")]]
            ],
            [sym("nn"), sym("val"), sym("num")],
            [sym("dd"), sym("val"), sym("den")]
          ],
          [
            sym("if"),
            [sym(">="), sym("k0"), 0n],
            [
              sym("$x10"),
              sym("nn"),
              [sym("call"), "rt_big_shl", sym("num"), sym("k0")],
              sym("dd"),
              [sym("call"), "rt_big_shl", sym("den"), [sym("-"), 0n, sym("k0")]]
            ]
          ],
          [
            sym("let*"),
            [
              [
                sym("$x2"),
                sym("k1"),
                [
                  sym("if"),
                  [sym("<"), [sym("call"), "rt_cmp", sym("nn"), [sym("call"), "rt_big_shl", sym("dd"), 52n]], 0n],
                  [sym("+"), sym("k0"), 1n],
                  sym("k0")
                ],
                sym("kf"),
                [sym("if"), [sym(">"), sym("k1"), 1074n], 1074n, sym("k1")]
              ],
              [sym("nn2"), sym("val"), sym("num")],
              [sym("dd2"), sym("val"), sym("den")]
            ],
            [
              sym("if"),
              [sym(">="), sym("kf"), 0n],
              [
                sym("$x10"),
                sym("nn2"),
                [sym("call"), "rt_big_shl", sym("num"), sym("kf")],
                sym("dd2"),
                [sym("call"), "rt_big_shl", sym("den"), [sym("-"), 0n, sym("kf")]]
              ]
            ],
            [
              sym("let*"),
              [
                [
                  sym("$x2"),
                  sym("bl2_n"),
                  [sym("call"), "rt_big_bitlen", sym("nn2")],
                  sym("bl2_d"),
                  [sym("call"), "rt_big_bitlen", sym("dd2")],
                  sym("nb"),
                  [sym("if"), [sym(">"), sym("bl2_n"), sym("bl2_d")], [sym("-"), sym("bl2_n"), sym("bl2_d")], 0n]
                ],
                [sym("d_sh"), sym("val"), [sym("call"), "rt_big_shl", sym("dd2"), sym("nb")]],
                [sym("r"), sym("val"), sym("nn2")],
                [sym("$x2"), sym("qi"), 0n, sym("bi"), sym("nb")]
              ],
              [
                sym("while"),
                [sym(">="), sym("bi"), 0n],
                [sym("set!"), sym("qi"), [sym("shl"), sym("qi"), 1n]],
                [
                  sym("$x11"),
                  [sym(">="), [sym("call"), "rt_cmp", sym("r"), sym("d_sh")], 0n],
                  [
                    sym("$x10"),
                    sym("r"),
                    [sym("call"), "rt_sub2", sym("r"), sym("d_sh")],
                    sym("qi"),
                    [sym("or"), sym("qi"), 1n]
                  ]
                ],
                [sym("$x15"), [sym(">"), sym("bi"), 0n], sym("r"), [sym("call"), "rt_add2", sym("r"), sym("r")]],
                [sym("$x24"), sym("bi"), 1n]
              ],
              [
                sym("$x9"),
                [sym("c"), [sym("call"), "rt_cmp", [sym("call"), "rt_add2", sym("r"), sym("r")], sym("d_sh")]],
                [
                  sym("$x15"),
                  [
                    sym("or"),
                    [sym(">"), sym("c"), 0n],
                    [sym("and"), [sym("=="), sym("c"), 0n], [sym("!="), [sym("and"), sym("qi"), 1n], 0n]]
                  ],
                  sym("qi"),
                  [sym("+"), sym("qi"), 1n]
                ]
              ],
              [
                sym("let*"),
                [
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
                  sym("$x15"),
                  [sym("!="), sym("neg"), 0n],
                  sym("rbits"),
                  [sym("xor"), sym("rbits"), -9223372036854775808n]
                ],
                [sym("$x27"), [sym("bits->f64"), sym("rbits")]]
              ]
            ]
          ]
        ]
      ]
    ]
  ]]]]]];
}

/** Compact float, vector reduction, BLAS, and diet routines (part 7). */
// local
function xaAirRtW1nGrpc7(): unknown {
  return [[sym("routine"), "rt_f64_parse_fast_raw", [[sym("s"), sym("val")], [sym("slen"), sym("i64")]], sym("val"), [
    sym("if"),
    [sym("or"), [sym("<="), sym("slen"), 0n], [sym(">"), sym("slen"), 32n]],
    [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
  ], [sym("let*"), [
    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14n]]],
    [
      sym("$x2"),
      sym("first"),
      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0n]],
      sym("is_d0"),
      [sym("select"), [sym("u<"), [sym("-"), sym("first"), 48n], 10n], 1n, 0n]
    ]
  ], [sym("if"), [
    sym("or"),
    [sym("!="), sym("is_d0"), 0n],
    [sym("=="), sym("first"), 45n],
    [sym("=="), sym("first"), 43n]
  ], [sym("$x9"), [
    sym("i"),
    [sym("select"), [sym("!="), sym("is_d0"), 0n], 0n, 1n],
    sym("w"),
    0n,
    sym("sig"),
    0n,
    sym("saw_digit"),
    0n,
    sym("exp"),
    0n,
    sym("in_frac"),
    0n
  ], [
    sym("$x11"),
    [sym("<"), sym("i"), sym("slen")],
    [
      sym("$x9"),
      [
        sym("d0"),
        [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48n]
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
          [
            sym("$x10"),
            sym("saw_digit"),
            1n,
            sym("w"),
            sym("d0"),
            sym("sig"),
            [sym("select"), [sym("!="), sym("d0"), 0n], 1n, 0n]
          ],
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
              sym("$x9"),
              [sym("v0"), [sym("xor"), [sym("load"), sym("i64"), sym("p"), sym("i")], 3472328296227680304n]],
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
                sym("$x8"),
                [
                  sym("v1"),
                  [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561n], 8n], 71777214294589695n],
                  sym("v2"),
                  [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601n], 16n], 281470681808895n],
                  sym("d8"),
                  [sym("shr"), [sym("*"), sym("v2"), 42949672960001n], 32n]
                ],
                [sym("$x10"), sym("saw_digit"), 1n, sym("w"), [sym("$x22"), sym("w"), 100000000n, sym("d8")]],
                [sym("$x23"), sym("sig"), 8n],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
              ]
            ]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("slen")],
            [
              sym("$x9"),
              [sym("d"), [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48n]],
              [sym("if"), [sym("u>="), sym("d"), 10n], [sym("break")]],
              [sym("set!"), sym("saw_digit"), 1n],
              [
                sym("if"),
                [sym(">="), sym("sig"), 19n],
                [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
              ],
              [sym("set!"), sym("w"), [sym("$x22"), sym("w"), 10n, sym("d")]],
              [sym("set!"), sym("sig"), [sym("+"), sym("sig"), 1n]],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [
            sym("$x11"),
            [
              sym("and"),
              [sym("<"), sym("i"), sym("slen")],
              [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 46n]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
            [sym("set!"), sym("in_frac"), 1n]
          ]
        ]
      ]
    ],
    [
      sym("$x12"),
      sym("in_frac"),
      [
        sym("$x9"),
        [sym("frac_start"), sym("i")],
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
          sym("$x9"),
          [sym("sig_rem"), [sym("-"), 19n, sym("sig")]],
          [
            sym("while"),
            [sym("and"), [sym("<="), [sym("+"), sym("i"), 8n], sym("slen")], [sym(">="), sym("sig_rem"), 8n]],
            [
              sym("$x9"),
              [sym("v0"), [sym("xor"), [sym("load"), sym("i64"), sym("p"), sym("i")], 3472328296227680304n]],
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
                sym("$x8"),
                [
                  sym("v1"),
                  [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561n], 8n], 71777214294589695n],
                  sym("v2"),
                  [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601n], 16n], 281470681808895n],
                  sym("d8"),
                  [sym("shr"), [sym("*"), sym("v2"), 42949672960001n], 32n]
                ],
                [sym("$x10"), sym("saw_digit"), 1n, sym("w"), [sym("$x22"), sym("w"), 100000000n, sym("d8")]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]],
                [sym("$x24"), sym("sig_rem"), 8n]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("and"), [sym("<="), [sym("+"), sym("i"), 4n], sym("slen")], [sym(">="), sym("sig_rem"), 4n]],
            [
              sym("$x8"),
              [
                sym("ch4"),
                [sym("$x29"), sym("p"), sym("i")],
                sym("mask4"),
                4042322160n,
                sym("ascii4"),
                808464432n
              ],
              [
                sym("$x13"),
                [
                  sym("or"),
                  [sym("xor"), [sym("and"), sym("ch4"), sym("mask4")], sym("ascii4")],
                  [sym("xor"), [sym("and"), [sym("+"), sym("ch4"), 101058054n], sym("mask4")], sym("ascii4")]
                ],
                [
                  sym("$x8"),
                  [
                    sym("v0"),
                    [sym("and"), sym("ch4"), 252645135n],
                    sym("v1"),
                    [sym("$x22"), [sym("and"), sym("v0"), 16711935n], 10n, [sym("$x21"), sym("v0"), 8n, 16711935n]],
                    sym("d4"),
                    [sym("$x22"), [sym("and"), sym("v1"), 65535n], 100n, [sym("shr"), sym("v1"), 16n]]
                  ],
                  [sym("$x10"), sym("saw_digit"), 1n, sym("w"), [sym("$x22"), sym("w"), 10000n, sym("d4")]],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 4n]],
                  [sym("$x24"), sym("sig_rem"), 4n]
                ]
              ]
            ]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("slen")],
            [
              sym("$x9"),
              [sym("d"), [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48n]],
              [sym("if"), [sym("u>="), sym("d"), 10n], [sym("break")]],
              [sym("set!"), sym("saw_digit"), 1n],
              [
                sym("if"),
                [sym("<="), sym("sig_rem"), 0n],
                [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
              ],
              [sym("set!"), sym("w"), [sym("$x22"), sym("w"), 10n, sym("d")]],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
              [sym("$x24"), sym("sig_rem"), 1n]
            ]
          ],
          [sym("set!"), sym("exp"), [sym("-"), sym("frac_start"), sym("i")]]
        ]
      ]
    ],
    [
      sym("if"),
      [sym("<"), sym("i"), sym("slen")],
      [
        sym("if"),
        [
          sym("=="),
          [sym("or"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 32n],
          101n
        ],
        [
          sym("$x9"),
          [sym("e_neg"), 0n, sym("e_val"), 0n, sym("e_dig"), 0n],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
          [
            sym("if"),
            [sym("<"), sym("i"), sym("slen")],
            [
              sym("$x9"),
              [sym("ce1"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]]],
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
              sym("$x9"),
              [sym("d"), [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]], 48n]],
              [sym("if"), [sym("u>="), sym("d"), 10n], [sym("break")]],
              [
                sym("if"),
                [sym(">="), sym("e_dig"), 4n],
                [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
              ],
              [sym("set!"), sym("e_val"), [sym("+"), [sym("*"), sym("e_val"), 10n], sym("d")]],
              [sym("$x23"), sym("e_dig"), 1n],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [
            sym("$x13"),
            sym("e_dig"),
            [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")],
            [
              sym("$x23"),
              sym("exp"),
              [sym("select"), [sym("!="), sym("e_neg"), 0n], [sym("-"), 0n, sym("e_val")], sym("e_val")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("if"),
      [sym("and"), [sym("=="), sym("i"), sym("slen")], [sym("!="), sym("saw_digit"), 0n]],
      [
        sym("$x9"),
        [
          sym("neg"),
          [
            sym("select"),
            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0n]], 45n],
            -9223372036854775808n,
            0n
          ]
        ],
        [sym("$x13"), sym("w"), [sym("$x27"), [sym("bits->f64"), sym("neg")]]],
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
                sym("$x15"),
                [sym("<"), sym("exp"), 0n],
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
            ],
            [sym("$x27"), [sym("bits->f64"), [sym("or"), [sym("f64->bits"), sym("f")], sym("neg")]]]
          ]
        ],
        [
          sym("$x16"),
          [sym("and"), [sym(">="), sym("exp"), -342n], [sym("<="), sym("exp"), 308n]],
          "rt_w1n_f64_parse_el",
          sym("s"),
          sym("w"),
          sym("exp"),
          sym("neg")
        ]
      ]
    ]
  ]]]], [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]]];
}

/** Compact float, vector reduction, BLAS, and diet routines (part 8). */
// local
function xaAirRtW1nGrpc8(): unknown {
  return [[sym("routine"), "rt_w1n_f64_parse_general", [[sym("s"), sym("val")], [sym("slen"), sym("i64")]], sym("val"), [sym("let"), [
    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14n]]],
    [sym("$x2"), sym("i"), 0n, sym("neg"), 0n, sym("saw_digit"), 0n]
  ], [
    sym("while"),
    [sym("<"), sym("i"), sym("slen")],
    [
      sym("$x9"),
      [sym("c"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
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
  ], [sym("$x16"), [sym(">="), sym("i"), sym("slen")], "rt_f64_box", [sym("bits->f64"), 0n]], [
    sym("$x9"),
    [sym("c0"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
    [
      sym("if"),
      [sym("=="), sym("c0"), 45n],
      [sym("progn"), [sym("set!"), sym("neg"), 1n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]],
      [sym("if"), [sym("=="), sym("c0"), 43n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]]
    ]
  ], [
    sym("if"),
    [sym(">="), [sym("-"), sym("slen"), sym("i")], 3n],
    [
      sym("$x9"),
      [sym("c0n"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
      [
        sym("if"),
        [sym("and"), [sym("u>="), [sym("-"), sym("c0n"), 48n], 10n], [sym("!="), sym("c0n"), 46n]],
        [
          sym("$x9"),
          [
            sym("c1"),
            [sym("or"), sym("c0n"), 32n],
            sym("c2"),
            [sym("or"), [sym("$x5"), sym("sp"), [sym("+"), sym("i"), 1n]], 32n],
            sym("c3"),
            [sym("or"), [sym("$x5"), sym("sp"), [sym("+"), sym("i"), 2n]], 32n]
          ],
          [
            sym("$x16"),
            [
              sym("and"),
              [sym("=="), sym("c1"), 110n],
              [sym("=="), sym("c2"), 97n],
              [sym("=="), sym("c3"), 110n]
            ],
            "rt_f64_box",
            [sym("bits->f64"), 9221120237041090560n]
          ],
          [
            sym("$x16"),
            [
              sym("and"),
              [sym("=="), sym("c1"), 105n],
              [sym("=="), sym("c2"), 110n],
              [sym("=="), sym("c3"), 102n]
            ],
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
  ], [
    sym("$x9"),
    [sym("mant"), 0n, sym("sig_cnt"), 0n, sym("dec_exp"), 0n, sym("trunc_f"), 0n],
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
            sym("$x13"),
            [
              sym("and"),
              [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038n]],
              -1085102592571150096n
            ],
            [
              sym("$x8"),
              [
                sym("v1"),
                [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561n], 8n], 71777214294589695n],
                sym("v2"),
                [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601n], 16n], 281470681808895n],
                sym("d8"),
                [sym("shr"), [sym("*"), sym("v2"), 42949672960001n], 32n]
              ],
              [sym("set!"), sym("mant"), [sym("$x22"), sym("mant"), 100000000n, sym("d8")]],
              [sym("$x23"), sym("sig_cnt"), 8n],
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
              [sym("set!"), sym("mant"), [sym("$x22"), sym("mant"), 10n, sym("d")]],
              [sym("$x23"), sym("sig_cnt"), 1n]
            ],
            [
              sym("progn"),
              [sym("$x23"), sym("dec_exp"), 1n],
              [sym("$x15"), [sym("!="), sym("d"), 0n], sym("trunc_f"), 1n]
            ]
          ]
        ],
        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
      ]
    ],
    [
      sym("$x11"),
      [
        sym("and"),
        [sym("<"), sym("i"), sym("slen")],
        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 46n]
      ],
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
              sym("$x13"),
              [
                sym("and"),
                [sym("or"), sym("v0"), [sym("+"), sym("v0"), 434041037028460038n]],
                -1085102592571150096n
              ],
              [
                sym("$x8"),
                [
                  sym("v1"),
                  [sym("and"), [sym("shr"), [sym("*"), sym("v0"), 2561n], 8n], 71777214294589695n],
                  sym("v2"),
                  [sym("and"), [sym("shr"), [sym("*"), sym("v1"), 6553601n], 16n], 281470681808895n],
                  sym("d8"),
                  [sym("shr"), [sym("*"), sym("v2"), 42949672960001n], 32n]
                ],
                [sym("$x10"), sym("saw_digit"), 1n, sym("mant"), [sym("$x22"), sym("mant"), 100000000n, sym("d8")]],
                [sym("$x23"), sym("sig_cnt"), 8n],
                [sym("$x24"), sym("dec_exp"), 8n],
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
                [sym("set!"), sym("mant"), [sym("$x22"), sym("mant"), 10n, sym("d")]],
                [sym("$x23"), sym("sig_cnt"), 1n],
                [sym("$x24"), sym("dec_exp"), 1n]
              ],
              [sym("$x15"), [sym("!="), sym("d"), 0n], sym("trunc_f"), 1n]
            ],
            [sym("$x24"), sym("dec_exp"), 1n]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ]
    ],
    [
      sym("if"),
      [sym("<"), sym("i"), sym("slen")],
      [
        sym("$x9"),
        [sym("ce"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("ce"), 101n], [sym("=="), sym("ce"), 69n]],
          [
            sym("$x9"),
            [sym("e_neg"), 0n, sym("e_val"), 0n],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
            [
              sym("if"),
              [sym("<"), sym("i"), sym("slen")],
              [
                sym("$x9"),
                [sym("ce1"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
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
            [sym("$x15"), [sym("!="), sym("e_neg"), 0n], sym("e_val"), [sym("-"), 0n, sym("e_val")]],
            [sym("$x23"), sym("dec_exp"), sym("e_val")]
          ]
        ]
      ]
    ],
    [
      sym("$x13"),
      sym("mant"),
      [
        sym("$x9"),
        [
          sym("z_neg"),
          [sym("if"), [sym("and"), [sym("!="), sym("neg"), 0n], [sym("!="), sym("saw_digit"), 0n]], 1n, 0n]
        ],
        [sym("$x27"), [sym("bits->f64"), [sym("$x12"), sym("z_neg"), -9223372036854775808n, 0n]]]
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
          sym("$x9"),
          [sym("fb"), [sym("f64->bits"), sym("f")]],
          [
            sym("$x15"),
            [sym("!="), sym("neg"), 0n],
            sym("fb"),
            [sym("xor"), sym("fb"), -9223372036854775808n]
          ],
          [sym("$x27"), [sym("bits->f64"), sym("fb")]]
        ]
      ]
    ],
    [
      sym("$x16"),
      [sym(">"), sym("dec_exp"), 308n],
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
    ],
    [
      sym("$x16"),
      [sym("<"), sym("dec_exp"), -342n],
      "rt_f64_box",
      [sym("bits->f64"), [sym("if"), [sym("!="), sym("neg"), 0n], -9223372036854775808n, 0n]]
    ],
    [
      sym("$x9"),
      [sym("res"), [sym("call"), "rt_el_core", sym("mant"), sym("dec_exp")]],
      [sym("$x16"), [sym("=="), sym("res"), -1n], "rt_f64_parse_exact", sym("s")],
      [
        sym("$x12"),
        sym("trunc_f"),
        [
          sym("$x9"),
          [sym("res2"), [sym("call"), "rt_el_core", [sym("+"), sym("mant"), 1n], sym("dec_exp")]],
          [sym("$x16"), [sym("!="), sym("res"), sym("res2")], "rt_f64_parse_exact", sym("s")]
        ]
      ],
      [
        sym("$x15"),
        [sym("!="), sym("neg"), 0n],
        sym("res"),
        [sym("xor"), sym("res"), -9223372036854775808n]
      ],
      [sym("$x27"), [sym("bits->f64"), sym("res")]]
    ]
  ]]]];
}

/** Compact float, vector reduction, BLAS, and diet routines (part 9). */
// local
function xaAirRtW1nGrpc9(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1n_f64_parse_el",
      [[sym("s"), sym("val")], [sym("$x7"), sym("w"), sym("exp"), sym("neg")]],
      sym("val"),
      [
        sym("$x9"),
        [sym("res"), [sym("call"), "rt_el_core", sym("w"), sym("exp")]],
        [sym("$x16"), [sym("=="), sym("res"), -1n], "rt_f64_parse_exact", sym("s")],
        [sym("$x27"), [sym("bits->f64"), [sym("or"), sym("res"), sym("neg")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_f64_parse_sb",
      [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
      sym("val"),
      [sym("call-void"), "rt_w1n_sb_charge", [sym("+"), [sym("shr"), sym("slen"), 4n], 1n]],
      [sym("tailcall"), "rt_f64_parse_fast_raw", sym("s"), sym("slen")]
    ],
    [
      sym("routine"),
      "rt_f64_parse_str",
      [[sym("s"), sym("val")]],
      sym("val"),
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
          sym("$x16"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          "rt_w1n_f64_parse_sb",
          sym("s"),
          sym("slen")
        ],
        [sym("tailcall"), "rt_f64_parse_fast_raw", sym("s"), sym("slen")]
      ]
    ],
    [sym("routine"), "rt_vref_f64s", 6n, 120n, sym("f"), sym("f64"), "rt_f64_box"],
    [sym("routine"), "rt_vref_i64s", 6n, 152n, sym("v"), sym("i64"), "rt_i64_to_val"],
    [
      sym("routine"),
      "rt_b_f64_to_bits",
      [[sym("x"), sym("val")]],
      sym("val"),
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
        [
          sym("$x11"),
          [sym("!="), [sym("and"), sym("w"), 7n], 5n],
          [sym("call-void"), "rt_err_not_f64", sym("w")],
          [sym("ret"), [null]]
        ],
        [
          sym("$x11"),
          [
            sym("!="),
            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
            216n
          ],
          [sym("call-void"), "rt_err_not_f64", sym("w")],
          [sym("ret"), [null]]
        ],
        [
          sym("$x9"),
          [sym("u"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
          [
            sym("if"),
            [sym("=="), [sym("shr"), sym("u"), 60n], 0n],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("u"), 3n]]]
          ],
          [sym("tailcall"), "rt_w1d_alloc_big2", 1n, sym("u")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bits_to_f64",
      [[sym("x"), sym("val")]],
      sym("val"),
      [
        sym("$x8"),
        [sym("w"), [sym("val->i64"), sym("x")], sym("tg"), [sym("and"), sym("w"), 7n]],
        [
          sym("$x13"),
          sym("tg"),
          [
            sym("progn"),
            [sym("$x16"), [sym("<"), sym("w"), 0n], "rt_w1n_err_bits_f64"],
            [sym("$x27"), [sym("bits->f64"), [sym("sar"), sym("w"), 3n]]]
          ]
        ],
        [sym("$x16"), [sym("=="), sym("tg"), 6n], "rt_w1n_bits_f64_big", sym("x")],
        [sym("call-void"), "rt_err_not_num"],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_bits_f64_big",
      [[sym("x"), sym("val")]],
      sym("val"),
      [
        sym("let*"),
        [
          [
            sym("$x2"),
            sym("obj"),
            [sym("-"), [sym("val->i64"), sym("x")], 6n],
            sym("sign"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n],
            sym("nl"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]
          ],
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
        [sym("$x16"), [sym(">"), sym("nl"), 2n], "rt_w1n_err_bits_f64"],
        [
          sym("if"),
          [sym("<"), sym("sign"), 0n],
          [sym("$x16"), [sym(">"), sym("nl"), 0n], "rt_w1n_err_bits_f64"]
        ],
        [
          sym("$x8"),
          [
            sym("lo"),
            [
              sym("if"),
              [sym(">="), sym("nl"), 1n],
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), 0n]],
              0n
            ],
            sym("hi"),
            [
              sym("if"),
              [sym(">="), sym("nl"), 2n],
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), 4n]],
              0n
            ]
          ],
          [sym("$x27"), [sym("bits->f64"), [sym("or"), sym("lo"), [sym("shl"), sym("hi"), 32n]]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_err_bits_f64",
      9n,
      null,
      sym("val"),
      [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_msg_bits_f64"]],
      [null]
    ],
    [
      sym("routine"),
      "rt_f16_widen_bits",
      [[sym("bits"), sym("i64")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("sign"),
          [sym("shl"), [sym("and"), sym("bits"), 32768n], 16n],
          sym("exp"),
          [sym("$x21"), sym("bits"), 10n, 31n],
          sym("frac"),
          [sym("and"), sym("bits"), 1023n]
        ],
        [
          sym("$x13"),
          sym("exp"),
          [
            sym("progn"),
            [sym("$x13"), sym("frac"), [sym("ret"), sym("sign")]],
            [
              sym("$x9"),
              [sym("shift"), [sym("-"), [sym("clz"), sym("frac")], 53n]],
              [
                sym("ret"),
                [
                  sym("or"),
                  sym("sign"),
                  [
                    sym("$x20"),
                    [sym("shl"), [sym("-"), 113n, sym("shift")], 23n],
                    [sym("and"), [sym("shl"), sym("frac"), sym("shift")], 1023n],
                    13n
                  ]
                ]
              ]
            ]
          ]
        ],
        [
          sym("$x14"),
          [sym("=="), sym("exp"), 31n],
          [
            sym("or"),
            sym("sign"),
            [sym("or"), 2139095040n, [sym("$x13"), sym("frac"), 0n, [sym("$x28"), sym("frac"), 13n, 4194304n]]]
          ]
        ],
        [
          sym("ret"),
          [
            sym("or"),
            sym("sign"),
            [sym("$x20"), [sym("shl"), [sym("+"), sym("exp"), 112n], 23n], sym("frac"), 13n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_f16_narrow_bits",
      [[sym("bits"), sym("i64")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("sign"),
          [sym("and"), [sym("shr"), sym("bits"), 16n], 32768n],
          sym("exp"),
          [sym("$x21"), sym("bits"), 23n, 255n],
          sym("frac"),
          [sym("and"), sym("bits"), 8388607n]
        ],
        [sym("$x14"), [sym("and"), [sym("=="), sym("exp"), 255n], [sym("!="), sym("frac"), 0n]], 32256n],
        [sym("$x14"), [sym(">="), sym("exp"), 143n], [sym("or"), sym("sign"), 31744n]],
        [sym("if"), [sym("<"), sym("exp"), 102n], [sym("ret"), sym("sign")]],
        [
          sym("$x8"),
          [
            sym("he"),
            [sym("-"), sym("exp"), 112n],
            sym("shift"),
            [sym("if"), [sym(">"), sym("he"), 0n], 13n, [sym("-"), 14n, sym("he")]],
            sym("sig"),
            [sym("or"), sym("frac"), 8388608n],
            sym("q"),
            [sym("shr"), sym("sig"), sym("shift")],
            sym("half"),
            [sym("shl"), 1n, [sym("-"), sym("shift"), 1n]],
            sym("rem"),
            [sym("and"), sym("sig"), [sym("-"), [sym("shl"), sym("half"), 1n], 1n]],
            sym("inc"),
            [
              sym("select"),
              [
                sym("or"),
                [sym(">"), sym("rem"), sym("half")],
                [sym("and"), [sym("=="), sym("rem"), sym("half")], [sym("!="), [sym("and"), sym("q"), 1n], 0n]]
              ],
              1n,
              0n
            ],
            sym("base"),
            [sym("if"), [sym(">"), sym("he"), 0n], [sym("shl"), [sym("-"), sym("he"), 1n], 10n], 0n]
          ],
          [sym("ret"), [sym("or"), sym("sign"), [sym("+"), sym("base"), [sym("+"), sym("q"), sym("inc")]]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_f16_to_f32",
      [[sym("bits"), sym("i64")]],
      sym("f32"),
      [
        sym("ret"),
        [sym("bits->f32"), [sym("trunc"), sym("i32"), [sym("call"), "rt_f16_widen_bits", sym("bits")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_f32_to_f16",
      [[sym("x"), sym("f32")]],
      sym("i64"),
      [sym("tailcall"), "rt_f16_narrow_bits", [sym("zext"), sym("i64"), [sym("f32->bits"), sym("x")]]]
    ],
    [
      sym("routine"),
      "rt_f16_widen_v",
      [[sym("$x7"), sym("buf"), sym("half")]],
      sym("i64"),
      [
        sym("let"),
        [[sym("n"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("n"), 4n],
          [
            sym("$x8"),
            [
              sym("i"),
              [sym("$x13"), sym("half"), [sym("-"), 3n, sym("n")], sym("n")],
              sym("src"),
              [sym("+"), [sym("shl"), sym("half"), 3n], [sym("shl"), sym("i"), 1n]],
              sym("h"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("buf")], sym("src")]],
              sym("f"),
              [sym("call"), "rt_f16_widen_bits", sym("h")]
            ],
            [
              sym("store"),
              sym("i32"),
              [sym("i64->ptr"), sym("buf")],
              [sym("shl"), sym("i"), 2n],
              [sym("trunc"), sym("i32"), sym("f")]
            ],
            [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
          ]
        ]
      ],
      [sym("ret"), sym("buf")]
    ],
    [
      sym("routine"),
      "rt_f16_narrow_v",
      [[sym("buf"), sym("i64")]],
      sym("i64"),
      [
        sym("let"),
        [[sym("i"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("i"), 8n],
          [
            sym("$x8"),
            [
              sym("f"),
              [sym("$x29"), [sym("i64->ptr"), sym("buf")], [sym("shl"), sym("i"), 2n]],
              sym("h"),
              [sym("call"), "rt_f16_narrow_bits", sym("f")]
            ],
            [
              sym("store"),
              sym("i16"),
              [sym("i64->ptr"), sym("buf")],
              [sym("shl"), sym("i"), 1n],
              [sym("trunc"), sym("i16"), sym("h")]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ]
      ],
      [sym("ret"), sym("buf")]
    ],
    [
      sym("routine"),
      "rt_fmx_src_word",
      [[sym("$x7"), sym("lo"), sym("hi"), sym("i")]],
      sym("i64"),
      [
        sym("ret"),
        [
          sym("if"),
          [sym("=="), sym("i"), 0n],
          sym("lo"),
          [sym("if"), [sym("=="), sym("i"), 1n], sym("hi"), 0n]
        ]
      ]
    ]
  ];
}

/** Compact float, vector reduction, BLAS, and diet routines (part 10). */
// local
function xaAirRtW1nGrpc10(): unknown {
  return [
    [
      sym("routine"),
      "rt_fmx_align",
      [[sym("dst"), sym("ptr")], [sym("$x7"), sym("lo"), sym("hi"), sym("shift")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x8"),
        [
          sym("words"),
          [sym("sar"), sym("shift"), 6n],
          sym("bits"),
          [sym("and"), sym("shift"), 63n],
          sym("i"),
          0n
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), 3n],
          [
            sym("$x8"),
            [
              sym("k"),
              [sym("-"), sym("i"), sym("words")],
              sym("here"),
              [sym("shl"), [sym("call"), "rt_fmx_src_word", sym("lo"), sym("hi"), sym("k")], sym("bits")],
              sym("prev"),
              [
                sym("if"),
                [sym("=="), sym("bits"), 0n],
                0n,
                [
                  sym("shr"),
                  [sym("call"), "rt_fmx_src_word", sym("lo"), sym("hi"), [sym("-"), sym("k"), 1n]],
                  [sym("-"), 64n, sym("bits")]
                ]
              ]
            ],
            [
              sym("store"),
              sym("i64"),
              sym("dst"),
              [sym("shl"), sym("i"), 3n],
              [sym("or"), sym("here"), sym("prev")]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ]
      ],
      [
        sym("if"),
        [sym("<"), sym("shift"), 0n],
        [
          sym("$x8"),
          [
            sym("d"),
            [sym("-"), 0n, sym("shift")],
            sym("lost"),
            [
              sym("if"),
              [sym(">="), sym("d"), 128n],
              [sym("or"), sym("lo"), sym("hi")],
              [
                sym("if"),
                [sym(">"), sym("d"), 64n],
                [sym("$x20"), sym("lo"), sym("hi"), [sym("-"), 128n, sym("d")]],
                [
                  sym("if"),
                  [sym("=="), sym("d"), 64n],
                  sym("lo"),
                  [sym("shl"), sym("lo"), [sym("-"), 64n, sym("d")]]
                ]
              ]
            ]
          ],
          [
            sym("$x12"),
            sym("lost"),
            [
              sym("store"),
              sym("i64"),
              sym("dst"),
              0n,
              [sym("or"), [sym("load"), sym("i64"), sym("dst"), 0n], 1n]
            ]
          ]
        ]
      ],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_fmx_combine",
      [[sym("x"), sym("ptr")], [sym("y"), sym("ptr")], [sym("sub"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("$x2"), sym("i"), 0n, sym("carry"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("i"), 24n],
          [
            sym("$x8"),
            [
              sym("a"),
              [sym("load"), sym("i64"), sym("x"), sym("i")],
              sym("b"),
              [sym("load"), sym("i64"), sym("y"), sym("i")],
              sym("mid"),
              [sym("$x13"), sym("sub"), [sym("+"), sym("a"), sym("b")], [sym("-"), sym("a"), sym("b")]],
              sym("out"),
              [
                sym("$x13"),
                sym("sub"),
                [sym("+"), sym("mid"), sym("carry")],
                [sym("-"), sym("mid"), sym("carry")]
              ],
              sym("wrap"),
              [
                sym("$x13"),
                sym("sub"),
                [
                  sym("select"),
                  [sym("or"), [sym("u<"), sym("mid"), sym("a")], [sym("u<"), sym("out"), sym("mid")]],
                  1n,
                  0n
                ],
                [
                  sym("select"),
                  [sym("or"), [sym("u<"), sym("a"), sym("b")], [sym("u<"), sym("mid"), sym("carry")]],
                  1n,
                  0n
                ]
              ]
            ],
            [sym("store"), sym("i64"), sym("x"), sym("i"), sym("out")],
            [sym("set!"), sym("carry"), sym("wrap")],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
          ]
        ]
      ],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_fmx_round",
      [[sym("x"), sym("ptr")], [sym("$x7"), sym("top_exp"), sym("frac"), sym("bias"), sym("sign")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("lo"),
          [sym("load"), sym("i64"), sym("x"), 0n],
          sym("mid"),
          [sym("load"), sym("i64"), sym("x"), 8n],
          sym("hi"),
          [sym("load"), sym("i64"), sym("x"), 16n],
          sym("lead"),
          [
            sym("$x12"),
            sym("hi"),
            [sym("-"), 191n, [sym("clz"), sym("hi")]],
            [
              sym("if"),
              [sym("!="), sym("mid"), 0n],
              [sym("-"), 127n, [sym("clz"), sym("mid")]],
              [sym("-"), 63n, [sym("clz"), sym("lo")]]
            ]
          ],
          sym("exp"),
          [sym("+"), sym("top_exp"), [sym("-"), sym("lead"), 190n]],
          sym("emin"),
          [sym("-"), 1n, sym("bias")],
          sym("e"),
          [sym("if"), [sym("<"), sym("exp"), sym("emin")], sym("emin"), sym("exp")],
          sym("shift"),
          [sym("-"), [sym("+"), 190n, [sym("-"), sym("e"), sym("top_exp")]], sym("frac")],
          sym("hidden"),
          [sym("shl"), 1n, sym("frac")]
        ],
        [
          sym("$x14"),
          [sym(">"), sym("exp"), sym("bias")],
          [sym("$x20"), sym("sign"), [sym("$x22"), sym("bias"), 2n, 1n], sym("frac")]
        ],
        [sym("if"), [sym(">"), sym("shift"), 192n], [sym("ret"), sym("sign")]],
        [
          sym("$x8"),
          [
            sym("gidx"),
            [sym("-"), sym("shift"), 1n],
            sym("word"),
            [sym("sar"), sym("gidx"), 6n],
            sym("k"),
            [sym("and"), sym("gidx"), 63n],
            sym("cur"),
            [sym("load"), sym("i64"), sym("x"), [sym("shl"), sym("word"), 3n]],
            sym("above"),
            [
              sym("if"),
              [sym("<"), sym("word"), 2n],
              [sym("load"), sym("i64"), sym("x"), [sym("shl"), [sym("+"), sym("word"), 1n], 3n]],
              0n
            ],
            sym("q"),
            [
              sym("if"),
              [sym("=="), sym("k"), 63n],
              sym("above"),
              [
                sym("$x20"),
                [sym("shr"), sym("cur"), [sym("+"), sym("k"), 1n]],
                sym("above"),
                [sym("-"), 63n, sym("k")]
              ]
            ],
            sym("guard"),
            [sym("$x21"), sym("cur"), sym("k"), 1n],
            sym("sticky"),
            [
              sym("or"),
              [sym("and"), sym("cur"), [sym("-"), [sym("shl"), 1n, sym("k")], 1n]],
              [
                sym("if"),
                [sym("=="), sym("word"), 2n],
                [sym("or"), sym("lo"), sym("mid")],
                [sym("if"), [sym("=="), sym("word"), 1n], sym("lo"), 0n]
              ]
            ],
            sym("r"),
            [
              sym("+"),
              sym("q"),
              [
                sym("and"),
                sym("guard"),
                [
                  sym("select"),
                  [sym("or"), [sym("!="), sym("sticky"), 0n], [sym("!="), [sym("and"), sym("q"), 1n], 0n]],
                  1n,
                  0n
                ]
              ]
            ]
          ],
          [
            sym("$x11"),
            [sym("u>="), sym("r"), [sym("shl"), sym("hidden"), 1n]],
            [sym("set!"), sym("r"), [sym("shr"), sym("r"), 1n]],
            [sym("set!"), sym("e"), [sym("+"), sym("e"), 1n]]
          ],
          [
            sym("$x14"),
            [sym(">"), sym("e"), sym("bias")],
            [sym("$x20"), sym("sign"), [sym("$x22"), sym("bias"), 2n, 1n], sym("frac")]
          ],
          [
            sym("ret"),
            [
              sym("or"),
              sym("sign"),
              [
                sym("if"),
                [sym("u<"), sym("r"), sym("hidden")],
                sym("r"),
                [
                  sym("$x28"),
                  [sym("+"), sym("e"), sym("bias")],
                  sym("frac"),
                  [sym("and"), sym("r"), [sym("-"), sym("hidden"), 1n]]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_fmx_nan",
      [[sym("$x7"), sym("a"), sym("b"), sym("c"), sym("inf"), sym("quiet"), sym("mode")]],
      sym("i64"),
      [sym("$x14"), [sym("=="), sym("mode"), 2n], [sym("or"), sym("inf"), sym("quiet")]],
      [
        sym("$x8"),
        [
          sym("sign"),
          [sym("+"), sym("inf"), [sym("shl"), sym("quiet"), 1n]],
          sym("abs"),
          [sym("-"), sym("sign"), 1n],
          sym("aa"),
          [sym("and"), sym("a"), sym("abs")],
          sym("bb"),
          [sym("and"), sym("b"), sym("abs")],
          sym("cc"),
          [sym("and"), sym("c"), sym("abs")]
        ],
        [
          sym("$x13"),
          sym("mode"),
          [
            sym("progn"),
            [sym("$x1"), 65n, [[sym("aa"), sym("a")], [sym("bb"), sym("b")], [sym("cc"), sym("c")]]],
            [sym("ret"), [sym("or"), sym("sign"), [sym("or"), sym("inf"), sym("quiet")]]]
          ]
        ],
        [sym("$x1"), 66n, [[sym("cc"), sym("c")], [sym("aa"), sym("a")], [sym("bb"), sym("b")]]],
        [
          sym("$x14"),
          [
            sym("or"),
            [sym("and"), [sym("=="), sym("aa"), sym("inf")], [sym("=="), sym("bb"), 0n]],
            [sym("and"), [sym("=="), sym("aa"), 0n], [sym("=="), sym("bb"), sym("inf")]]
          ],
          [sym("or"), sym("inf"), sym("quiet")]
        ],
        [sym("$x1"), 67n, [[sym("cc"), sym("c")], [sym("aa"), sym("a")], [sym("bb"), sym("b")]]],
        [sym("ret"), [sym("or"), sym("inf"), sym("quiet")]]
      ]
    ]
  ];
}

/** Compact float, vector reduction, BLAS, and diet routines (part 11). */
// local
function xaAirRtW1nGrpc11(): unknown {
  return [
    [
      sym("routine"),
      "rt_fmx_soft_core",
      [[sym("$x7"), sym("a"), sym("b"), sym("c"), sym("frac"), sym("neg"), sym("mode")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("bias"),
          [sym("if"), [sym("=="), sym("frac"), 52n], 1023n, 127n],
          sym("expmask"),
          [sym("$x22"), sym("bias"), 2n, 1n],
          sym("one"),
          [sym("shl"), 1n, sym("frac")],
          sym("fm"),
          [sym("-"), sym("one"), 1n],
          sym("inf"),
          [sym("shl"), sym("expmask"), sym("frac")],
          sym("signbit"),
          [sym("+"), sym("inf"), sym("one")],
          sym("aa"),
          [sym("and"), sym("a"), [sym("-"), sym("signbit"), 1n]],
          sym("bb"),
          [sym("and"), sym("b"), [sym("-"), sym("signbit"), 1n]],
          sym("cc"),
          [sym("and"), sym("c"), [sym("-"), sym("signbit"), 1n]],
          sym("ps"),
          [
            sym("xor"),
            [sym("and"), [sym("xor"), sym("a"), sym("b")], sym("signbit")],
            [sym("$x13"), sym("neg"), 0n, sym("signbit")]
          ],
          sym("cs"),
          [sym("and"), sym("c"), sym("signbit")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("u>"), sym("aa"), sym("inf")],
            [sym("u>"), sym("bb"), sym("inf")],
            [sym("u>"), sym("cc"), sym("inf")]
          ],
          "rt_fmx_nan",
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("mode"), 1n], [sym("!="), sym("neg"), 0n]],
            [sym("xor"), sym("a"), sym("signbit")],
            sym("a")
          ],
          sym("b"),
          sym("c"),
          sym("inf"),
          [sym("shr"), sym("one"), 1n],
          sym("mode")
        ],
        [
          sym("$x11"),
          [sym("or"), [sym("=="), sym("aa"), sym("inf")], [sym("=="), sym("bb"), sym("inf")]],
          [
            sym("$x16"),
            [
              sym("or"),
              [sym("=="), sym("aa"), 0n],
              [sym("=="), sym("bb"), 0n],
              [sym("and"), [sym("=="), sym("cc"), sym("inf")], [sym("!="), sym("ps"), sym("cs")]]
            ],
            "rt_fmx_nan",
            sym("a"),
            sym("b"),
            sym("c"),
            sym("inf"),
            [sym("shr"), sym("one"), 1n],
            sym("mode")
          ],
          [sym("ret"), [sym("or"), sym("ps"), sym("inf")]]
        ],
        [sym("if"), [sym("=="), sym("cc"), sym("inf")], [sym("ret"), sym("c")]],
        [
          sym("$x14"),
          [sym("or"), [sym("=="), sym("aa"), 0n], [sym("=="), sym("bb"), 0n]],
          [sym("$x13"), sym("cc"), [sym("and"), sym("ps"), sym("cs")], sym("c")]
        ],
        [
          sym("let*"),
          [
            [
              sym("$x2"),
              sym("ae"),
              [sym("shr"), sym("aa"), sym("frac")],
              sym("be"),
              [sym("shr"), sym("bb"), sym("frac")],
              sym("ce"),
              [sym("shr"), sym("cc"), sym("frac")],
              sym("as"),
              [sym("$x13"), sym("ae"), sym("aa"), [sym("or"), sym("one"), [sym("and"), sym("aa"), sym("fm")]]],
              sym("bs"),
              [sym("$x13"), sym("be"), sym("bb"), [sym("or"), sym("one"), [sym("and"), sym("bb"), sym("fm")]]],
              sym("cm"),
              [
                sym("if"),
                [sym("=="), sym("ce"), 0n],
                sym("cc"),
                [sym("or"), sym("one"), [sym("and"), sym("cc"), sym("fm")]]
              ],
              sym("plo"),
              [sym("*"), sym("as"), sym("bs")],
              sym("phi"),
              [sym("if"), [sym("=="), sym("frac"), 52n], [sym("umulh"), sym("as"), sym("bs")], 0n],
              sym("pbit"),
              [
                sym("$x13"),
                sym("phi"),
                [sym("-"), 63n, [sym("clz"), sym("plo")]],
                [sym("-"), 127n, [sym("clz"), sym("phi")]]
              ],
              sym("cbit"),
              [sym("$x13"), sym("cm"), 0n, [sym("-"), 63n, [sym("clz"), sym("cm")]]],
              sym("pe"),
              [
                sym("$x18"),
                [sym("+"), [sym("$x13"), sym("ae"), 1n, sym("ae")], [sym("$x13"), sym("be"), 1n, sym("be")]],
                2n,
                [sym("+"), sym("bias"), sym("frac")]
              ],
              sym("qe"),
              [
                sym("-"),
                [sym("if"), [sym("=="), sym("ce"), 0n], 1n, sym("ce")],
                [sym("+"), sym("bias"), sym("frac")]
              ],
              sym("pt"),
              [sym("+"), sym("pe"), sym("pbit")],
              sym("ct"),
              [sym("+"), sym("qe"), sym("cbit")],
              sym("top_exp"),
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("cm"), 0n], [sym(">="), sym("pt"), sym("ct")]],
                sym("pt"),
                sym("ct")
              ]
            ],
            [sym("x"), sym("ptr"), [sym("alloca"), 24n]],
            [sym("y"), sym("ptr"), [sym("alloca"), 24n]]
          ],
          [
            sym("call-void"),
            "rt_fmx_align",
            sym("x"),
            sym("plo"),
            sym("phi"),
            [sym("+"), 190n, [sym("-"), sym("pe"), sym("top_exp")]]
          ],
          [
            sym("call-void"),
            "rt_fmx_align",
            sym("y"),
            sym("cm"),
            0n,
            [sym("+"), 190n, [sym("-"), sym("qe"), sym("top_exp")]]
          ],
          [
            sym("$x8"),
            [
              sym("xh"),
              [sym("load"), sym("i64"), sym("x"), 16n],
              sym("yh"),
              [sym("load"), sym("i64"), sym("y"), 16n],
              sym("xm"),
              [sym("load"), sym("i64"), sym("x"), 8n],
              sym("ym"),
              [sym("load"), sym("i64"), sym("y"), 8n],
              sym("xl"),
              [sym("load"), sym("i64"), sym("x"), 0n],
              sym("yl"),
              [sym("load"), sym("i64"), sym("y"), 0n],
              sym("other"),
              [sym("select"), [sym("!="), sym("ps"), sym("cs")], 1n, 0n]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("other"), 0n],
                [sym("=="), sym("xh"), sym("yh")],
                [sym("=="), sym("xm"), sym("ym")],
                [sym("=="), sym("xl"), sym("yl")]
              ],
              [sym("ret"), 0n]
            ],
            [
              sym("$x11"),
              [
                sym("and"),
                [sym("!="), sym("other"), 0n],
                [
                  sym("or"),
                  [sym("u<"), sym("xh"), sym("yh")],
                  [
                    sym("and"),
                    [sym("=="), sym("xh"), sym("yh")],
                    [
                      sym("or"),
                      [sym("u<"), sym("xm"), sym("ym")],
                      [sym("and"), [sym("=="), sym("xm"), sym("ym")], [sym("u<"), sym("xl"), sym("yl")]]
                    ]
                  ]
                ]
              ],
              [sym("call-void"), "rt_fmx_combine", sym("y"), sym("x"), 1n],
              [
                sym("ret"),
                [sym("call"), "rt_fmx_round", sym("y"), sym("top_exp"), sym("frac"), sym("bias"), sym("cs")]
              ]
            ],
            [sym("call-void"), "rt_fmx_combine", sym("x"), sym("y"), sym("other")],
            [
              sym("ret"),
              [sym("call"), "rt_fmx_round", sym("x"), sym("top_exp"), sym("frac"), sym("bias"), sym("ps")]
            ]
          ]
        ]
      ]
    ],
    [sym("routine"), "rt_fma_soft_f64", 4n, sym("f64"), 0n, 23n],
    [sym("routine"), "rt_fma_soft_f32", 4n, sym("f32"), 0n, 24n],
    [sym("routine"), "rt_fmsub_soft_f64", 4n, sym("f64"), 1n, 23n],
    [sym("routine"), "rt_fmsub_soft_f32", 4n, sym("f32"), 1n, 24n],
    [sym("routine"), "rt_fma_soft_v2f64", 5n, "rt_fma_soft_f64", sym("f64"), 2n, 8n],
    [sym("routine"), "rt_fma_soft_v4f32", 5n, "rt_fma_soft_f32", sym("f32"), 4n, 4n],
    [
      sym("routine"),
      "rt_b_f64_fma",
      [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("c"), sym("val")]],
      sym("val"),
      [
        sym("let*"),
        [
          [sym("x"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("a")]],
          [sym("y"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("b")]],
          [sym("z"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("c")]]
        ],
        [sym("$x27"), [sym("fma"), sym("x"), sym("y"), sym("z")]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_f32_fma",
      [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("c"), sym("val")]],
      sym("val"),
      [
        sym("let*"),
        [
          [sym("x"), sym("f32"), [sym("f64->f32"), [sym("call"), "rt_f64_unbox", sym("a")]]],
          [sym("y"), sym("f32"), [sym("f64->f32"), [sym("call"), "rt_f64_unbox", sym("b")]]],
          [sym("z"), sym("f32"), [sym("f64->f32"), [sym("call"), "rt_f64_unbox", sym("c")]]]
        ],
        [sym("$x27"), [sym("f32->f64"), [sym("f32-fma"), sym("x"), sym("y"), sym("z")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_f16_bits_to_f32",
      [[sym("h"), sym("val")]],
      sym("val"),
      [
        sym("$x9"),
        [sym("bits"), [sym("call"), "rt_val_to_i64", sym("h")]],
        [sym("$x27"), [sym("f32->f64"), [sym("call"), "rt_f16_to_f32", sym("bits")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_soft_f64_round",
      [[sym("x"), sym("f64")], [sym("mode"), sym("i64")]],
      sym("f64"),
      [
        sym("$x8"),
        [
          sym("bx"),
          [sym("f64->bits"), sym("x")],
          sym("exp"),
          [sym("$x21"), sym("bx"), 52n, 2047n],
          sym("frac"),
          [sym("and"), sym("bx"), 4503599627370495n]
        ],
        [
          sym("$x14"),
          [sym("=="), sym("exp"), 2047n],
          [
            sym("if"),
            [sym("!="), sym("frac"), 0n],
            [sym("bits->f64"), [sym("or"), sym("bx"), 2251799813685248n]],
            sym("x")
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym(">="), sym("exp"), 1075n],
            [sym("and"), [sym("=="), sym("exp"), 0n], [sym("=="), sym("frac"), 0n]]
          ],
          [sym("ret"), sym("x")]
        ],
        [
          sym("let*"),
          [
            [sym("sgn"), sym("i64"), [sym("and"), sym("bx"), [sym("shl"), 1n, 63n]]],
            [sym("m"), sym("f64"), [sym("bits->f64"), [sym("$x20"), sym("sgn"), 1075n, 52n]]],
            [sym("r"), sym("f64"), [sym("fsub"), [sym("fadd"), sym("x"), sym("m")], sym("m")]],
            [
              sym("down"),
              sym("b1"),
              [
                sym("or"),
                [sym("=="), sym("mode"), 0n],
                [sym("and"), [sym("=="), sym("mode"), 2n], [sym("=="), sym("sgn"), 0n]]
              ]
            ],
            [
              sym("res"),
              sym("f64"),
              [
                sym("if"),
                sym("down"),
                [sym("if"), [sym("f>"), sym("r"), sym("x")], [sym("fsub"), sym("r"), [sym("f"), 1.0]], sym("r")],
                [sym("if"), [sym("f<"), sym("r"), sym("x")], [sym("fadd"), sym("r"), [sym("f"), 1.0]], sym("r")]
              ]
            ]
          ],
          [sym("ret"), [sym("bits->f64"), [sym("or"), [sym("f64->bits"), sym("res")], sym("sgn")]]]
        ]
      ]
    ],
    [sym("routine"), "rt_soft_f64_floor", 3n, 0n],
    [sym("routine"), "rt_soft_f64_ceil", 3n, 1n],
    [sym("routine"), "rt_soft_f64_trunc", 3n, 2n],
    [
      sym("routine"),
      "rt_b_f32_to_f16_bits",
      [[sym("x"), sym("val")]],
      sym("val"),
      [
        sym("let*"),
        [
          [sym("f"), sym("f32"), [sym("f64->f32"), [sym("call"), "rt_f64_unbox", sym("x")]]],
          [sym("h"), sym("i64"), [sym("call"), "rt_f32_to_f16", sym("f")]]
        ],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("h"), 3n]]]
      ]
    ]
  ];
}

/** Compact float, vector reduction, BLAS, and diet routines (part 12). */
// local
function xaAirRtW1nGrpc12(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1n_fmt_u64_long_diet",
      [[sym("$x7"), sym("u"), sym("neg")]],
      sym("val"),
      [
        sym("let"),
        [
          [sym("tmp"), sym("ptr"), [sym("alloca"), 24n]],
          [sym("$x2"), sym("wp"), 24n, sym("v"), sym("u")],
          [
            sym("tbl"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_digits100"]], 14n]]
          ],
          [sym("m25"), sym("i64"), 2951479051793528259n]
        ],
        [
          sym("while"),
          [sym("u>="), sym("v"), 100n],
          [
            sym("$x8"),
            [
              sym("q"),
              [sym("$x17"), [sym("shr"), sym("v"), 2n], sym("m25"), 2n],
              sym("r"),
              [sym("-"), sym("v"), [sym("*"), sym("q"), 100n]]
            ],
            [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 2n]],
            [
              sym("store"),
              sym("i16"),
              sym("tmp"),
              sym("wp"),
              [sym("loadx"), sym("i16"), sym("tbl"), sym("r"), 2n, 0n]
            ],
            [sym("set!"), sym("v"), sym("q")]
          ]
        ],
        [
          sym("if"),
          [sym("u>="), sym("v"), 10n],
          [
            sym("progn"),
            [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 2n]],
            [
              sym("store"),
              sym("i16"),
              sym("tmp"),
              sym("wp"),
              [sym("loadx"), sym("i16"), sym("tbl"), sym("v"), 2n, 0n]
            ]
          ],
          [
            sym("progn"),
            [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 1n]],
            [sym("$x4"), sym("tmp"), sym("wp"), [sym("+"), sym("v"), 48n]]
          ]
        ],
        [
          sym("$x11"),
          [sym("!="), sym("neg"), 0n],
          [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 1n]],
          [sym("store"), sym("i8"), sym("tmp"), sym("wp"), [sym("trunc"), sym("i8"), 45n]]
        ],
        [
          sym("$x8"),
          [
            sym("len"),
            [sym("-"), 24n, sym("wp")],
            sym("totb"),
            [sym("and"), [sym("+"), sym("len"), 24n], -8n],
            sym("hp"),
            [sym("hp-get")],
            sym("end"),
            [sym("+"), sym("hp"), sym("totb")]
          ],
          [
            sym("if"),
            [sym("and"), [sym("u>="), sym("end"), sym("hp")], [sym("u<="), sym("end"), [sym("hl-get")]]],
            [
              sym("let"),
              [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("hp")]]],
              [sym("hp-set"), sym("end")],
              [
                sym("$x3"),
                sym("p"),
                0n,
                [sym("or"), [sym("shl"), sym("totb"), 8n], 16n],
                8n,
                sym("len"),
                [sym("-"), sym("totb"), 8n],
                0n
              ],
              [sym("memcpy"), [sym("ptr+"), sym("p"), 16n], [sym("ptr+"), sym("tmp"), sym("wp")], sym("len")],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp"), 2n]]]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("tmp_i"), sym("i64"), [sym("ptr->i64"), sym("tmp")]],
              [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("len")]]
            ],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14n]],
              [sym("i64->ptr"), [sym("+"), sym("tmp_i"), sym("wp")]],
              sym("len")
            ],
            [sym("ret"), sym("s")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_f64_parse_str_diet",
      [[sym("s"), sym("val")]],
      sym("val"),
      [
        sym("let*"),
        [
          [
            sym("$x2"),
            sym("os"),
            [sym("-"), [sym("val->i64"), sym("s")], 2n],
            sym("slen"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8n]
          ],
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("os"), 16n]]],
          [sym("$x2"), sym("i"), 0n, sym("neg"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("slen")],
          [
            sym("$x9"),
            [sym("c"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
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
            sym("$x9"),
            [sym("c0"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
            [
              sym("if"),
              [sym("=="), sym("c0"), 45n],
              [sym("progn"), [sym("set!"), sym("neg"), 1n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]],
              [sym("if"), [sym("=="), sym("c0"), 43n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]]
            ]
          ]
        ],
        [
          sym("if"),
          [sym(">="), [sym("-"), sym("slen"), sym("i")], 3n],
          [
            sym("$x9"),
            [
              sym("c1"),
              [sym("or"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], 32n],
              sym("c2"),
              [sym("or"), [sym("$x5"), sym("sp"), [sym("+"), sym("i"), 1n]], 32n],
              sym("c3"),
              [sym("or"), [sym("$x5"), sym("sp"), [sym("+"), sym("i"), 2n]], 32n]
            ],
            [
              sym("$x16"),
              [
                sym("and"),
                [sym("=="), sym("c1"), 110n],
                [sym("=="), sym("c2"), 97n],
                [sym("=="), sym("c3"), 110n]
              ],
              "rt_f64_box",
              [sym("bits->f64"), 9221120237041090560n]
            ],
            [
              sym("$x16"),
              [
                sym("and"),
                [sym("=="), sym("c1"), 105n],
                [sym("=="), sym("c2"), 110n],
                [sym("=="), sym("c3"), 102n]
              ],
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
        ],
        [sym("tailcall"), "rt_f64_parse_exact", sym("s")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_div5_pow_p",
      [[sym("$x7"), sym("x"), sym("q")]],
      sym("i64"),
      [
        sym("$x9"),
        [true, sym("x"), sym("k"), 0n, sym("m5"), -3689348814741910323n],
        [
          sym("while"),
          [sym("<"), sym("k"), sym("q")],
          [
            sym("$x9"),
            [sym("qt"), [sym("$x17"), true, sym("m5"), 2n]],
            [sym("if"), [sym("!="), true, [sym("*"), sym("qt"), 5n]], [sym("ret"), 0n]],
            [sym("set!"), true, sym("qt")],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
          ]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_ryu_diet_emit",
      [[sym("$x7"), sym("vr"), sym("e10_tot"), sym("sign")], [sym("buf"), sym("ptr")]],
      sym("i64"),
      [
        sym("let"),
        [
          [sym("digs"), sym("ptr"), [sym("alloca"), 24n]],
          [sym("$x2"), sym("wp"), 24n, sym("v"), sym("vr"), sym("m10"), -3689348814741910323n, sym("out"), 0n]
        ],
        [sym("$x37"), sym("v"), sym("wp")],
        [
          sym("$x8"),
          [
            sym("olen"),
            [sym("-"), 24n, sym("wp")],
            sym("exp"),
            [sym("-"), [sym("+"), sym("e10_tot"), sym("olen")], 1n],
            sym("di"),
            0n
          ],
          [
            sym("$x12"),
            sym("sign"),
            [
              sym("progn"),
              [sym("store"), sym("i8"), sym("buf"), 0n, [sym("trunc"), sym("i8"), 45n]],
              [sym("set!"), sym("out"), 1n]
            ]
          ],
          [
            sym("$x11"),
            [sym("u>="), [sym("+"), sym("exp"), 4n], 19n],
            [sym("store"), sym("i8"), sym("buf"), sym("out"), [sym("load"), sym("i8"), sym("digs"), sym("wp")]],
            [sym("$x4"), sym("buf"), [sym("+"), sym("out"), 1n], 46n],
            [sym("$x23"), sym("out"), 2n],
            [
              sym("if"),
              [sym("=="), sym("olen"), 1n],
              [sym("progn"), [sym("$x1"), 63n, [[[sym("trunc"), sym("i8"), 48n]]]]],
              [
                sym("let"),
                [[sym("k"), sym("i64"), 1n]],
                [
                  sym("while"),
                  [sym("<"), sym("k"), sym("olen")],
                  [sym("$x1"), 63n, [[[sym("load"), sym("i8"), sym("digs"), [sym("+"), sym("wp"), sym("k")]]]]],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                ]
              ]
            ],
            [sym("$x4"), sym("buf"), sym("out"), 101n],
            [
              sym("$x4"),
              sym("buf"),
              [sym("+"), sym("out"), 1n],
              [sym("if"), [sym("<"), sym("exp"), 0n], 45n, 43n]
            ],
            [sym("$x23"), sym("out"), 2n],
            [
              sym("$x9"),
              [
                sym("ae"),
                [sym("if"), [sym("<"), sym("exp"), 0n], [sym("-"), 0n, sym("exp")], sym("exp")],
                sym("ew"),
                24n
              ],
              [sym("$x37"), sym("ae"), sym("ew")],
              [
                sym("while"),
                [sym("<"), sym("ew"), 24n],
                [sym("$x1"), 63n, [[[sym("load"), sym("i8"), sym("digs"), sym("ew")]]]],
                [sym("$x23"), sym("ew"), 1n]
              ],
              [sym("ret"), sym("out")]
            ]
          ],
          [
            sym("$x11"),
            [sym("<"), sym("exp"), 0n],
            [sym("$x4"), sym("buf"), sym("out"), 48n],
            [sym("$x4"), sym("buf"), [sym("+"), sym("out"), 1n], 46n],
            [sym("$x23"), sym("out"), 2n],
            [
              sym("$x9"),
              [sym("z"), [sym("-"), -1n, sym("exp")]],
              [
                sym("while"),
                [sym(">"), sym("z"), 0n],
                [sym("$x1"), 63n, [[[sym("trunc"), sym("i8"), 48n]]]],
                [sym("$x24"), sym("z"), 1n]
              ]
            ]
          ],
          [
            sym("$x9"),
            [sym("int_d"), [sym("+"), sym("exp"), 1n]],
            [
              sym("while"),
              [sym("<"), sym("di"), sym("olen")],
              [
                sym("$x11"),
                [sym("and"), [sym(">="), sym("exp"), 0n], [sym("=="), sym("di"), sym("int_d")]],
                [sym("$x1"), 63n, [[[sym("trunc"), sym("i8"), 46n]]]]
              ],
              [sym("$x1"), 63n, [[[sym("load"), sym("i8"), sym("digs"), [sym("+"), sym("wp"), sym("di")]]]]],
              [sym("set!"), sym("di"), [sym("+"), sym("di"), 1n]]
            ],
            [
              sym("$x11"),
              [sym("and"), [sym(">="), sym("exp"), 0n], [sym("<="), sym("olen"), sym("int_d")]],
              [
                sym("while"),
                [sym("<"), sym("di"), sym("int_d")],
                [sym("$x1"), 63n, [[[sym("trunc"), sym("i8"), 48n]]]],
                [sym("set!"), sym("di"), [sym("+"), sym("di"), 1n]]
              ],
              [sym("$x4"), sym("buf"), sym("out"), 46n],
              [sym("$x4"), sym("buf"), [sym("+"), sym("out"), 1n], 48n],
              [sym("$x23"), sym("out"), 2n]
            ]
          ],
          [sym("ret"), sym("out")]
        ]
      ]
    ]
  ];
}

/** Compact float, vector reduction, BLAS, and diet routines (part 13). */
// local
function xaAirRtW1nGrpc13(): unknown {
  return [[
    sym("routine"),
    "rt_w1n_ryu_diet",
    [[sym("$x7"), sym("abs_bits"), sym("sign")], [sym("buf"), sym("ptr")]],
    sym("i64"),
    [
      sym("$x8"),
      [
        sym("ieee_exp"),
        [sym("shr"), sym("abs_bits"), 52n],
        sym("ieee_mant"),
        [sym("and"), sym("abs_bits"), 4503599627370495n],
        sym("m2"),
        [
          sym("select"),
          [sym("=="), sym("ieee_exp"), 0n],
          sym("ieee_mant"),
          [sym("or"), sym("ieee_mant"), 4503599627370496n]
        ],
        sym("e2"),
        [sym("-"), [sym("select"), [sym("=="), sym("ieee_exp"), 0n], 1n, sym("ieee_exp")], 1077n],
        sym("mm_shift"),
        [
          sym("select"),
          [sym("or"), [sym("!="), sym("ieee_mant"), 0n], [sym("u<="), sym("ieee_exp"), 1n]],
          1n,
          0n
        ],
        sym("even"),
        [sym("xor"), [sym("and"), sym("ieee_mant"), 1n], 1n],
        sym("mv"),
        [sym("shl"), sym("m2"), 2n],
        sym("ix"),
        0n,
        sym("jj"),
        0n,
        sym("e10"),
        0n,
        sym("vr_tz"),
        0n,
        sym("vm_tz"),
        0n,
        sym("vp_adj"),
        0n
      ],
      [
        sym("if"),
        [sym(">="), sym("e2"), 0n],
        [
          sym("$x9"),
          [
            sym("q"),
            [
              sym("-"),
              [sym("$x19"), sym("e2"), 78913n, 18n],
              [sym("select"), [sym(">"), sym("e2"), 3n], 1n, 0n]
            ]
          ],
          [
            sym("$x10"),
            sym("ix"),
            sym("q"),
            sym("jj"),
            [sym("+"), [sym("-"), [sym("+"), [sym("$x19"), sym("q"), 1217359n, 19n], sym("q")], sym("e2")], 61n],
            sym("e10"),
            sym("q")
          ],
          [
            sym("if"),
            [sym("<="), sym("q"), 21n],
            [
              sym("$x12"),
              [sym("call"), "rt_w1n_div5_pow_p", sym("mv"), 1n],
              [sym("set!"), sym("vr_tz"), [sym("call"), "rt_w1n_div5_pow_p", sym("mv"), sym("q")]],
              [
                sym("if"),
                [sym("!="), sym("even"), 0n],
                [
                  sym("$x10"),
                  sym("vm_tz"),
                  [sym("call"), "rt_w1n_div5_pow_p", [sym("-"), sym("mv"), [sym("+"), 1n, sym("mm_shift")]], sym("q")],
                  sym("vp_adj"),
                  [sym("call"), "rt_w1n_div5_pow_p", [sym("+"), sym("mv"), 2n], sym("q")]
                ]
              ]
            ]
          ]
        ],
        [
          sym("$x8"),
          [
            sym("ae2"),
            [sym("-"), 0n, sym("e2")],
            sym("q"),
            [
              sym("-"),
              [sym("$x19"), sym("ae2"), 732923n, 20n],
              [sym("select"), [sym(">"), sym("ae2"), 1n], 1n, 0n]
            ],
            sym("ii"),
            [sym("-"), sym("ae2"), sym("q")]
          ],
          [
            sym("$x10"),
            sym("ix"),
            sym("ii"),
            sym("jj"),
            [sym("+"), [sym("-"), sym("q"), [sym("$x19"), sym("ii"), 1217359n, 19n]], 60n],
            sym("e10"),
            [sym("+"), sym("q"), sym("e2")]
          ],
          [
            sym("if"),
            [sym("<="), sym("q"), 1n],
            [
              sym("progn"),
              [sym("set!"), sym("vr_tz"), 1n],
              [sym("if"), [sym("!="), sym("even"), 0n], [sym("$x10"), sym("vm_tz"), 1n, sym("vp_adj"), 1n]]
            ],
            [
              sym("if"),
              [sym("<"), sym("q"), 63n],
              [
                sym("$x13"),
                [sym("and"), sym("mv"), [sym("-"), [sym("shl"), 1n, sym("q")], 1n]],
                [sym("set!"), sym("vr_tz"), 1n]
              ]
            ]
          ]
        ]
      ],
      [
        sym("let-mv"),
        [[sym("elo"), sym("i64")], [sym("ehi"), sym("i64")]],
        [sym("call"), "rt_w1n_ryu_ent_cold", sym("ix"), [sym("select"), [sym(">="), sym("e2"), 0n], 1n, 0n]],
        [
          sym("let*"),
          [
            [sym("sh"), sym("i64"), [sym("-"), 64n, sym("jj")]],
            [sym("$x1"), 36n, [[sym("mv"), sym("rl"), sym("rh"), sym("rm")]]],
            [
              sym("$x2"),
              sym("vr"),
              [sym("$x35"), sym("rm"), sym("rh"), sym("rl")],
              sym("mp"),
              [sym("+"), sym("mv"), 2n]
            ],
            [sym("$x1"), 36n, [[sym("mp"), sym("pl"), sym("ph"), sym("pm")]]],
            [
              sym("$x2"),
              sym("vp"),
              [sym("-"), [sym("$x35"), sym("pm"), sym("ph"), sym("pl")], sym("vp_adj")],
              sym("mn"),
              [sym("-"), sym("mv"), [sym("+"), 1n, sym("mm_shift")]]
            ],
            [sym("$x1"), 36n, [[sym("mn"), sym("nl"), sym("nh"), sym("nm")]]],
            [
              sym("$x2"),
              sym("vm"),
              [sym("$x35"), sym("nm"), sym("nh"), sym("nl")],
              sym("removed"),
              0n,
              sym("last_rem"),
              0n,
              sym("m10"),
              -3689348814741910323n
            ]
          ],
          [
            sym("while"),
            [sym("=="), 1n, 1n],
            [
              sym("$x9"),
              [
                sym("qvp"),
                [sym("$x17"), sym("vp"), sym("m10"), 3n],
                sym("qvm"),
                [sym("$x17"), sym("vm"), sym("m10"), 3n]
              ],
              [sym("if"), [sym("u<="), sym("qvp"), sym("qvm")], [sym("break")]],
              [
                sym("$x8"),
                [
                  sym("vm_rem"),
                  [sym("$x18"), sym("vm"), sym("qvm"), 10n],
                  sym("qvr"),
                  [sym("$x17"), sym("vr"), sym("m10"), 3n],
                  sym("vr_rem"),
                  [sym("$x18"), sym("vr"), sym("qvr"), 10n]
                ],
                [
                  sym("$x10"),
                  sym("vm_tz"),
                  [sym("select"), [sym("=="), sym("vm_rem"), 0n], sym("vm_tz"), 0n],
                  sym("vr_tz"),
                  [sym("select"), [sym("=="), sym("last_rem"), 0n], sym("vr_tz"), 0n],
                  sym("last_rem"),
                  sym("vr_rem"),
                  sym("vr"),
                  sym("qvr"),
                  sym("vp"),
                  sym("qvp"),
                  sym("vm"),
                  sym("qvm")
                ],
                [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 1n]]
              ]
            ]
          ],
          [
            sym("$x12"),
            sym("vm_tz"),
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("$x8"),
                [
                  sym("qvm"),
                  [sym("$x17"), sym("vm"), sym("m10"), 3n],
                  sym("vm_rem"),
                  [sym("$x18"), sym("vm"), sym("qvm"), 10n]
                ],
                [sym("$x12"), sym("vm_rem"), [sym("break")]],
                [sym("set!"), sym("vr_tz"), [sym("select"), [sym("=="), sym("last_rem"), 0n], sym("vr_tz"), 0n]],
                [
                  sym("$x8"),
                  [
                    sym("qvr"),
                    [sym("$x17"), sym("vr"), sym("m10"), 3n],
                    sym("vr_rem"),
                    [sym("$x18"), sym("vr"), sym("qvr"), 10n],
                    sym("qvp"),
                    [sym("$x17"), sym("vp"), sym("m10"), 3n]
                  ],
                  [
                    sym("$x10"),
                    sym("last_rem"),
                    sym("vr_rem"),
                    sym("vr"),
                    sym("qvr"),
                    sym("vp"),
                    sym("qvp"),
                    sym("vm"),
                    sym("qvm")
                  ],
                  [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 1n]]
                ]
              ]
            ]
          ],
          [
            sym("$x15"),
            [
              sym("and"),
              [sym("!="), sym("vr_tz"), 0n],
              [sym("=="), sym("last_rem"), 5n],
              [sym("=="), [sym("and"), sym("vr"), 1n], 0n]
            ],
            sym("last_rem"),
            4n
          ],
          [
            sym("$x15"),
            [
              sym("or"),
              [
                sym("and"),
                [sym("=="), sym("vr"), sym("vm")],
                [sym("or"), [sym("=="), sym("even"), 0n], [sym("=="), sym("vm_tz"), 0n]]
              ],
              [sym("u>="), sym("last_rem"), 5n]
            ],
            sym("vr"),
            [sym("+"), sym("vr"), 1n]
          ],
          [
            sym("tailcall"),
            "rt_w1n_ryu_diet_emit",
            sym("vr"),
            [sym("+"), sym("e10"), sym("removed")],
            sym("sign"),
            sym("buf")
          ]
        ]
      ]
    ]
  ]];
}

/** Combined numeric template table for w1_num routines (shared with lazy on-demand expansion). */
export function xaAirRtW1nNtbl(): unknown {
  return append(xaAirRtW1nNtmpl1(), xaAirRtW1nNtmpl2());
}

/** Public shared symbol shorthand AIR template table reused across w1_num and w1_data_bytes. */
export function xaAirRtW1nStmpl(): unknown {
  return xaAirRtW1nStmpl1();
}

/** Raw compact f64 ops and u64 format routine group for w1_num. */
// local
function xaAirRtW1nGrpaAll(): unknown {
  return append(xaAirRtW1nGrpa1(), append(xaAirRtW1nGrpa2(), xaAirRtW1nGrpa3()));
}

/** Raw compact Ryu formatting routine group for w1_num. */
// local
function xaAirRtW1nGrpbAll(): unknown {
  return append(xaAirRtW1nGrpb1(), append(xaAirRtW1nGrpb2(), xaAirRtW1nGrpb3()));
}

/** Raw compact float, vector reduction, BLAS, and diet routine group for w1_num. */
// local
function xaAirRtW1nGrpcAll(): unknown {
  return append(
    xaAirRtW1nGrpc1(),
    append(
      xaAirRtW1nGrpc2(),
      append(
        xaAirRtW1nGrpc3(),
        append(
          xaAirRtW1nGrpc4(),
          append(
            xaAirRtW1nGrpc5(),
            append(
              xaAirRtW1nGrpc6(),
              append(
                xaAirRtW1nGrpc7(),
                append(
                  xaAirRtW1nGrpc8(),
                  append(
                    xaAirRtW1nGrpc9(),
                    append(
                      xaAirRtW1nGrpc10(),
                      append(xaAirRtW1nGrpc11(), append(xaAirRtW1nGrpc12(), xaAirRtW1nGrpc13()))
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

/** Public export returning Wave 1 Numerics Alien-S v2 routines (eagerly expanded). */
export function xaAirRtW1nRoutines(): unknown {
  const nvec = xaAirRtW1nFillNmap(xaAirRtW1nNtbl(), new Map());
  const smap = xaAirRtW1nMakeSmap(xaAirRtW1nStmpl());
  return append(
    xaAirRtW1nExpandLoop(xaAirRtW1nGrpaAll(), nvec, smap, null),
    cons(
      xaAirRtW1nParseFixnumFastRoutine(),
      cons(
        xaAirRtW1nScanDecExpRoutine(),
        append(
          xaAirRtW1nExpandLoop(xaAirRtW1nGrpbAll(), nvec, smap, null),
          append(xaAirRtW1nBigRoutines(), xaAirRtW1nExpandLoop(xaAirRtW1nGrpcAll(), nvec, smap, null))
        )
      )
    )
  );
}

/** Lazy Wave 1 Numerics routines: valid AIR headers with (xa-lazy-rt w1n it) bodies expanded only when reachable. */
export function xaAirRtW1nRoutinesLazy(): unknown {
  const nvec = xaAirRtW1nFillNmap(xaAirRtW1nNtbl(), new Map());
  return append(
    xaAirRtW1nLazyLoop(xaAirRtW1nGrpaAll(), sym("w1n"), nvec, null),
    cons(
      xaAirRtW1nParseFixnumFastRoutine(),
      cons(
        xaAirRtW1nScanDecExpRoutine(),
        append(
          xaAirRtW1nLazyLoop(xaAirRtW1nGrpbAll(), sym("w1n"), nvec, null),
          append(xaAirRtW1nBigRoutines(), xaAirRtW1nLazyLoop(xaAirRtW1nGrpcAll(), sym("w1n"), nvec, null))
        )
      )
    )
  );
}


// [Alien pure view (ts) | 39 fns, 0 structs | 3 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}

/** Build an Alien-S condition expression testing whether C env var `dlbl` equals single ASCII char `ch`. */
// local
function xaAirRtW1dZcEnvCh(pv: unknown, ch: unknown): unknown {
  return [
    sym("and"),
    [sym("!="), pv, 0n],
    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), pv], 0n]], ch],
    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), pv], 1n]], 0n]
  ];
}

/** Build an Alien-S `getenv` pointer expression for data label `dlbl` (string payload at +14). */
// local
function xaAirRtW1dZcGetenv(dlbl: unknown): unknown {
  return [sym("call-ext-raw"), "getenv", 0n, [sym("+"), [sym("val->i64"), [sym("data"), dlbl]], 14n]];
}

/** Lazy thread-safe no-TC hardware capability probes for AEAD (`rt_w1d_aead_hw_flags`) and SHA (`rt_w1d_sha256_hw_flag`). */
// local
function xaAirRtW1dZcHwProbes(): unknown {
  const envNoAead = xaAirRtW1dZcGetenv("rt_d_aead_no_hw");
  const envNoSha = xaAirRtW1dZcGetenv("rt_d_pal_no_sha_ni");
  const envA64S2 = xaAirRtW1dZcGetenv("rt_d_a64_sha2");
  const shaOffBinds = [
    [sym("p_ns"), sym("i64"), envNoSha],
    [sym("p_s2"), sym("i64"), envA64S2],
    [sym("off1"), sym("i64"), [sym("if"), xaAirRtW1dZcEnvCh(sym("p_ns"), 49n), 1n, 0n]],
    [sym("off2"), sym("i64"), [sym("if"), xaAirRtW1dZcEnvCh(sym("p_s2"), 48n), 1n, 0n]]
  ];
  return [
    [
      sym("routine"),
      "rt_w1d_aead_hw_flags",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let*"),
        [
          [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_aead_hw_flags"]]]],
          [sym("f"), sym("i64"), [sym("load-acq"), sym("i64"), sym("p"), 0n]]
        ],
        [sym("if"), [sym("!="), sym("f"), 0n], [sym("ret"), sym("f")]],
        [
          sym("let"),
          [[sym("v"), sym("i64"), 1n]],
          [
            sym("impl"),
            [sym("wasm32"), [sym("set!"), sym("v"), 1n]],
            [sym("windows"), [sym("set!"), sym("v"), 1n]],
            [sym("x86-64-none"), [sym("set!"), sym("v"), [sym("call"), "rt_aead_hw_probe", 0n]]],
            [sym("freestanding"), [sym("set!"), sym("v"), 1n]],
            [sym("static"), [sym("set!"), sym("v"), [sym("call"), "rt_aead_hw_probe", 0n]]],
            [
              sym("apple"),
              [
                sym("let"),
                [[sym("p_no"), sym("i64"), envNoAead]],
                [
                  sym("if"),
                  xaAirRtW1dZcEnvCh(sym("p_no"), 49n),
                  [sym("set!"), sym("v"), 1n],
                  [sym("set!"), sym("v"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 67n, 1n]]
                ]
              ]
            ],
            [
              sym("aarch64"),
              [
                sym("let"),
                [
                  [
                    sym("envp"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("envp"), 0n],
                  [sym("set!"), sym("v"), [sym("call"), "rt_aead_hw_probe", 0n]],
                  [
                    sym("let"),
                    [[sym("p_no"), sym("i64"), envNoAead]],
                    [
                      sym("if"),
                      xaAirRtW1dZcEnvCh(sym("p_no"), 49n),
                      [sym("set!"), sym("v"), 1n],
                      [
                        sym("let"),
                        [[sym("hw"), sym("i64"), [sym("call-ext-raw"), "getauxval", 0n, 16n]]],
                        [
                          sym("set!"),
                          sym("v"),
                          [sym("call"), "rt_aead_hw_probe", [sym("or"), [sym("shl"), sym("hw"), 1n], 1n]]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("x86-64"),
              [
                sym("let"),
                [
                  [
                    sym("envp"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("envp"), 0n],
                  [sym("set!"), sym("v"), [sym("call"), "rt_aead_hw_probe", 0n]],
                  [
                    sym("let*"),
                    [
                      [sym("p_no"), sym("i64"), envNoAead],
                      [
                        sym("c0"),
                        sym("i64"),
                        [
                          sym("if"),
                          [sym("!="), sym("p_no"), 0n],
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p_no")], 0n]],
                          0n
                        ]
                      ],
                      [
                        sym("c1"),
                        sym("i64"),
                        [
                          sym("if"),
                          [sym("and"), [sym(">="), sym("c0"), 49n], [sym("<="), sym("c0"), 52n]],
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p_no")], 1n]],
                          1n
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("and"), [sym("=="), sym("c0"), 49n], [sym("=="), sym("c1"), 0n]],
                      [sym("set!"), sym("v"), 1n],
                      [
                        sym("let"),
                        [[sym("hw"), sym("i64"), [sym("call"), "rt_aead_hw_probe", 0n]]],
                        [
                          sym("if"),
                          [sym("and"), [sym("=="), sym("c0"), 50n], [sym("=="), sym("c1"), 0n]],
                          [sym("set!"), sym("v"), [sym("and"), sym("hw"), -217n]],
                          [
                            sym("if"),
                            [sym("and"), [sym("=="), sym("c0"), 51n], [sym("=="), sym("c1"), 0n]],
                            [sym("set!"), sym("v"), [sym("and"), sym("hw"), -193n]],
                            [
                              sym("if"),
                              [sym("and"), [sym("=="), sym("c0"), 52n], [sym("=="), sym("c1"), 0n]],
                              [sym("set!"), sym("v"), [sym("and"), sym("hw"), -129n]],
                              [sym("set!"), sym("v"), sym("hw")]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [sym("portable"), [sym("set!"), sym("v"), [sym("call"), "rt_aead_hw_probe", 0n]]]
          ],
          [sym("store-rel"), sym("i64"), sym("p"), 0n, sym("v")],
          [sym("ret"), sym("v")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sha256_hw_flag",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [
          sym("static"),
          [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0n]]
        ],
        [sym("wasm32"), [sym("ret"), 0n]],
        [sym("windows"), [sym("ret"), 0n]],
        [sym("freestanding"), [sym("ret"), 0n]],
        [
          sym("apple"),
          [
            sym("let"),
            [
              [sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_hw_probed"]]]],
              [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("load-acq"), sym("i64"), sym("pp"), 0n], 0n],
              [sym("ret"), [sym("load-acq"), sym("i64"), sym("sp"), 0n]]
            ],
            [
              sym("let*"),
              xaAppendFast(
                shaOffBinds,
                [
                  [
                    sym("v"),
                    sym("i64"),
                    [sym("if"), [sym("or"), [sym("!="), sym("off1"), 0n], [sym("!="), sym("off2"), 0n]], 0n, 1n]
                  ]
                ]
              ),
              [sym("store-rel"), sym("i64"), sym("sp"), 0n, sym("v")],
              [sym("store-rel"), sym("i64"), sym("pp"), 0n, 1n],
              [sym("ret"), sym("v")]
            ]
          ]
        ],
        [
          sym("aarch64"),
          [
            sym("let"),
            [
              [sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_hw_probed"]]]],
              [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("load-acq"), sym("i64"), sym("pp"), 0n], 0n],
              [sym("ret"), [sym("load-acq"), sym("i64"), sym("sp"), 0n]]
            ],
            [
              sym("let"),
              [
                [
                  sym("envp"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0n]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("envp"), 0n],
                [
                  sym("let"),
                  [[sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("sp"), 0n]]],
                  [sym("store-rel"), sym("i64"), sym("pp"), 0n, 1n],
                  [sym("ret"), sym("cur")]
                ]
              ],
              [
                sym("let*"),
                xaAppendFast(shaOffBinds, [[sym("v"), sym("i64"), 0n]]),
                [
                  sym("if"),
                  [sym("and"), [sym("=="), sym("off1"), 0n], [sym("=="), sym("off2"), 0n]],
                  [
                    sym("let"),
                    [[sym("hw"), sym("i64"), [sym("call-ext-raw"), "getauxval", 0n, 16n]]],
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), sym("hw"), 64n], 0n],
                      [sym("set!"), sym("v"), [sym("if"), [sym("!="), [sym("and"), sym("hw"), 32n], 0n], 1n, 2n]]
                    ]
                  ]
                ],
                [sym("store-rel"), sym("i64"), sym("sp"), 0n, sym("v")],
                [sym("store-rel"), sym("i64"), sym("pp"), 0n, 1n],
                [sym("ret"), sym("v")]
              ]
            ]
          ]
        ],
        [
          sym("portable"),
          [
            sym("ret"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0n]
          ]
        ]
      ]
    ]
  ];
}

/** Apple arm64 AEAD HW leaf stubs: mandatory ARMv8.0-Crypto AES/PMULL/NEON leaves use `a64-aead-hw` replacement. */
export function xaAirRtW1dAeadAppleStubs(): unknown {
  return xaAirRtW1dAeadStubsFor(sym("apple"));
}

/** Build `rt_zc_aead_check_seal` (`open-p = nil`) or `rt_zc_aead_check_open` (`open-p = t`), reading `args[0..95]` once. */
// local
function xaAirRtW1dZcAeadCheckOne(openP: unknown): unknown {
  const binds = xaAppendFast(
    [
      [sym("kp"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 0n]],
      [sym("klen"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 8n]],
      [sym("np"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 16n]],
      [sym("nlen"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 24n]],
      [sym("ap"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 32n]],
      [sym("alen"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 40n]],
      [sym("sp"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 48n]],
      [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 56n]]
    ],
    (
      al_truthy(openP)
        ? [
          [sym("tp"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 64n]],
          [sym("tlen"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 72n]],
          [sym("dp"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 80n]],
          [sym("dcap"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 88n]]
        ]
        : [
          [sym("dp"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 64n]],
          [sym("dcap"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 72n]],
          [sym("tp"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 80n]],
          [sym("tlen"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 88n]]
        ]
    )
  );
  const ovls = xaAppendFast(
    [
      [sym("!="), [sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("kp"), sym("klen")], 0n],
      [sym("!="), [sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("np"), 12n], 0n],
      [sym("!="), [sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("ap"), sym("alen")], 0n],
      [sym("!="), [sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("tp"), 16n], 0n]
    ],
    (
      al_truthy(openP)
        ? null
        : [
          [sym("!="), [sym("call"), "rt_zc_overlaps", sym("tp"), 16n, sym("sp"), sym("slen")], 0n],
          [sym("!="), [sym("call"), "rt_zc_overlaps", sym("tp"), 16n, sym("kp"), sym("klen")], 0n],
          [sym("!="), [sym("call"), "rt_zc_overlaps", sym("tp"), 16n, sym("np"), 12n], 0n],
          [sym("!="), [sym("call"), "rt_zc_overlaps", sym("tp"), 16n, sym("ap"), sym("alen")], 0n]
        ]
    )
  );
  return [
    sym("routine"),
    (al_truthy(openP) ? "rt_zc_aead_check_open" : "rt_zc_aead_check_seal"),
    [[sym("args"), sym("ptr")], [sym("req_klen"), sym("i64")], [sym("ctx"), sym("ptr")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard"), sym("no-tc")],
    [sym("if"), [sym("=="), [sym("ptr->i64"), sym("args")], 0n], [sym("ret"), -1n]],
    [
      sym("let*"),
      binds,
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), sym("klen"), sym("req_klen")],
          [sym("!="), sym("nlen"), 12n],
          [sym("!="), sym("tlen"), 16n]
        ],
        [sym("ret"), -1n]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("kp"), sym("klen"), 32n, 1n], 0n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("np"), sym("nlen"), 12n, 1n], 0n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("ap"), sym("alen"), 1073741824n, 0n], 0n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("sp"), sym("slen"), 1073741824n, 0n], 0n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("dp"), sym("dcap"), 1073741824n, 0n], 0n],
          [sym("<"), sym("dcap"), sym("slen")],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("tp"), sym("tlen"), 16n, 1n], 0n]
        ],
        [sym("ret"), -1n]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("call"), "rt_zc_partial_overlaps", sym("dp"), sym("slen"), sym("sp"), sym("slen")],
          0n
        ],
        [sym("ret"), -1n]
      ],
      [sym("if"), cons(sym("or"), ovls), [sym("ret"), -1n]],
      [sym("store"), sym("i64"), sym("ctx"), 0n, sym("kp")],
      [sym("store"), sym("i64"), sym("ctx"), 8n, sym("np")],
      [sym("store"), sym("i64"), sym("ctx"), 16n, sym("ap")],
      [sym("store"), sym("i64"), sym("ctx"), 24n, sym("alen")],
      [sym("store"), sym("i64"), sym("ctx"), 32n, sym("sp")],
      [sym("store"), sym("i64"), sym("ctx"), 40n, sym("slen")],
      [sym("store"), sym("i64"), sym("ctx"), 48n, sym("dp")],
      [sym("store"), sym("i64"), sym("ctx"), 56n, sym("tp")],
      [sym("ret"), 0n]
    ]
  ];
}

/** Validation, TBI-normalized overlap, and DSE-immune zeroing helpers for borrowed-buffer zero-copy crypto kernels. */
// local
function xaAirRtW1dZcHelpers(): unknown {
  return xaAppendFast(
    [
      [
        sym("routine"),
        "rt_zc_span_bad",
        [[sym("$x7"), sym("p"), sym("n"), sym("max_n"), sym("req_nonnull")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [sym("$x14"), [sym("or"), [sym("<"), sym("n"), 0n], [sym(">"), sym("n"), sym("max_n")]], 1n],
        [
          sym("impl"),
          [
            sym("aarch64"),
            [
              sym("$x9"),
              [sym("pn"), [sym("and"), sym("p"), 72057594037927935n]],
              [
                sym("$x14"),
                [
                  sym("and"),
                  [sym("=="), sym("pn"), 0n],
                  [sym("or"), [sym("!="), sym("req_nonnull"), 0n], [sym(">"), sym("n"), 0n]]
                ],
                1n
              ],
              [
                sym("$x14"),
                [
                  sym("and"),
                  [sym(">"), sym("n"), 0n],
                  [
                    sym("or"),
                    [sym("u<"), [sym("+"), sym("pn"), sym("n")], sym("pn")],
                    [sym("u>"), [sym("+"), sym("pn"), sym("n")], 72057594037927935n]
                  ]
                ],
                1n
              ]
            ]
          ],
          [
            sym("portable"),
            [
              sym("$x14"),
              [
                sym("and"),
                [sym("=="), sym("p"), 0n],
                [sym("or"), [sym("!="), sym("req_nonnull"), 0n], [sym(">"), sym("n"), 0n]]
              ],
              1n
            ],
            [
              sym("$x14"),
              [sym("and"), [sym(">"), sym("n"), 0n], [sym("u<"), [sym("+"), sym("p"), sym("n")], sym("p")]],
              1n
            ]
          ]
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("routine"),
        "rt_zc_overlaps",
        [[sym("$x7"), sym("a"), sym("alen"), sym("b"), sym("blen")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [
          sym("impl"),
          [
            sym("aarch64"),
            [
              sym("$x9"),
              [
                sym("an"),
                [sym("and"), sym("a"), 72057594037927935n],
                sym("bn"),
                [sym("and"), sym("b"), 72057594037927935n]
              ],
              [
                sym("$x14"),
                [
                  sym("and"),
                  [sym(">"), sym("alen"), 0n],
                  [sym(">"), sym("blen"), 0n],
                  [sym("u<"), sym("an"), [sym("+"), sym("bn"), sym("blen")]],
                  [sym("u<"), sym("bn"), [sym("+"), sym("an"), sym("alen")]]
                ],
                1n
              ]
            ]
          ],
          [
            sym("portable"),
            [
              sym("$x14"),
              [
                sym("and"),
                [sym(">"), sym("alen"), 0n],
                [sym(">"), sym("blen"), 0n],
                [sym("u<"), sym("a"), [sym("+"), sym("b"), sym("blen")]],
                [sym("u<"), sym("b"), [sym("+"), sym("a"), sym("alen")]]
              ],
              1n
            ]
          ]
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("routine"),
        "rt_zc_partial_overlaps",
        [[sym("$x7"), sym("a"), sym("alen"), sym("b"), sym("blen")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [
          sym("impl"),
          [
            sym("aarch64"),
            [
              sym("$x9"),
              [
                sym("an"),
                [sym("and"), sym("a"), 72057594037927935n],
                sym("bn"),
                [sym("and"), sym("b"), 72057594037927935n]
              ],
              [
                sym("$x14"),
                [
                  sym("and"),
                  [sym("!="), sym("an"), sym("bn")],
                  [sym(">"), sym("alen"), 0n],
                  [sym(">"), sym("blen"), 0n],
                  [sym("u<"), sym("an"), [sym("+"), sym("bn"), sym("blen")]],
                  [sym("u<"), sym("bn"), [sym("+"), sym("an"), sym("alen")]]
                ],
                1n
              ]
            ]
          ],
          [
            sym("portable"),
            [
              sym("$x14"),
              [
                sym("and"),
                [sym("!="), sym("a"), sym("b")],
                [sym(">"), sym("alen"), 0n],
                [sym(">"), sym("blen"), 0n],
                [sym("u<"), sym("a"), [sym("+"), sym("b"), sym("blen")]],
                [sym("u<"), sym("b"), [sym("+"), sym("a"), sym("alen")]]
              ],
              1n
            ]
          ]
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("routine"),
        "rt_zc_zero_bytes",
        [[sym("$x7"), sym("p"), sym("n")]],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline")],
        [sym("if"), [sym("<="), sym("n"), 0n], [sym("ret")]],
        [
          sym("impl"),
          [sym("aarch64"), [sym("$x13"), [sym("and"), sym("p"), 72057594037927935n], [sym("ret")]]],
          [sym("portable"), [sym("$x13"), sym("p"), [sym("ret")]]]
        ],
        [
          sym("$x9"),
          [sym("i"), 0n],
          [
            sym("while"),
            [
              sym("and"),
              [sym("<"), sym("i"), sym("n")],
              [sym("!="), [sym("and"), [sym("+"), sym("p"), sym("i")], 7n], 0n]
            ],
            [
              sym("store-rel"),
              sym("i8"),
              [sym("i64->ptr"), [sym("+"), sym("p"), sym("i")]],
              0n,
              [sym("trunc"), sym("i8"), 0n]
            ],
            [sym("$x23"), sym("i"), 1n]
          ],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("i"), 8n], sym("n")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("i")]], 0n, 0n],
            [sym("$x23"), sym("i"), 8n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("n")],
            [
              sym("store-rel"),
              sym("i8"),
              [sym("i64->ptr"), [sym("+"), sym("p"), sym("i")]],
              0n,
              [sym("trunc"), sym("i8"), 0n]
            ],
            [sym("$x23"), sym("i"), 1n]
          ]
        ],
        [sym("fence")]
      ]
    ],
    [xaAirRtW1dZcAeadCheckOne(null), xaAirRtW1dZcAeadCheckOne(true)]
  );
}

/** Build `rt_zc_aes_gcm_open_k` (`nc = nil`) or `rt_zc_aes_gcm_open_noclobb_k` (`nc = t`) from one AST template. */
// local
function xaAirRtW1dZcGcmOpenKOne(nm: unknown, nc: unknown): unknown {
  return [
    sym("routine"),
    nm,
    [[sym("args"), sym("ptr")], [sym("klen"), sym("i64")], [sym("nr"), sym("i64")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard"), sym("no-tc")],
    [
      sym("let"),
      [[sym("ctx"), sym("ptr"), [sym("alloca"), 112n]]],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_zc_aead_check_open", sym("args"), sym("klen"), sym("ctx")], 0n],
        [sym("ret"), -1n]
      ],
      [
        sym("let"),
        [
          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 40n]],
          [sym("dp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 48n]],
          [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]]
        ],
        [sym("store"), sym("i64"), sym("ctx"), 64n, (al_truthy(nc) ? 2n : 1n)],
        [sym("store"), sym("i64"), sym("ctx"), 72n, sym("fl")],
        [sym("store"), sym("i64"), sym("ctx"), 80n, 12n],
        [sym("store"), sym("i64"), sym("ctx"), 88n, 0n],
        [sym("store"), sym("i64"), sym("ctx"), 96n, 0n],
        [sym("store"), sym("i64"), sym("ctx"), 104n, 0n],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("fl"), 2n], 0n],
          (
            al_truthy(nc)
              ? [
                sym("let"),
                [
                  [
                    sym("ok"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("=="), sym("nr"), 14n],
                      [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("ctx")]],
                      [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("ctx")]]
                    ]
                  ]
                ],
                [sym("ret"), [sym("select"), [sym("=="), sym("ok"), 1n], sym("slen"), -2n]]
              ]
              : [
                sym("let"),
                [
                  [
                    sym("ok"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("=="), sym("nr"), 14n],
                      [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("ctx")]],
                      [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("ctx")]]
                    ]
                  ]
                ],
                [sym("if"), [sym("=="), sym("ok"), 1n], [sym("ret"), sym("slen")]],
                [
                  sym("if"),
                  [sym(">"), sym("slen"), 0n],
                  [sym("call-void"), "rt_zc_zero_bytes", sym("dp"), sym("slen")]
                ],
                [sym("ret"), -2n]
              ]
          ),
          [
            sym("ret"),
            [
              sym("select"),
              [sym("=="), [sym("call"), "rt_w1d_aes_gcm_sw", sym("ctx"), sym("nr")], 1n],
              sym("slen"),
              -2n
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Build `rt_zc_chacha20_poly1305_open_ctx` (`nc = nil`) or `rt_zc_chacha20_poly1305_open_noclobb_ctx` (`nc = t`). */
// local
function xaAirRtW1dZcCcOpenOne(nm: unknown, nc: unknown): unknown {
  return [
    sym("routine"),
    nm,
    [[sym("args"), sym("ptr")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard"), sym("no-tc")],
    [
      sym("let"),
      [[sym("ctx"), sym("ptr"), [sym("alloca"), 88n]]],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_zc_aead_check_open", sym("args"), 32n, sym("ctx")], 0n],
        [sym("ret"), -1n]
      ],
      [
        sym("let"),
        [
          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 40n]],
          [sym("dp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 48n]],
          [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("fl"), 68n], 0n],
          (
            al_truthy(nc)
              ? [
                sym("progn"),
                [sym("store"), sym("i64"), sym("ctx"), 80n, sym("fl")],
                [
                  sym("ret"),
                  [
                    sym("select"),
                    [sym("=="), [sym("call"), "rt_zc_cc_aead_hw", sym("ctx"), 1n], 1n],
                    sym("slen"),
                    -2n
                  ]
                ]
              ]
              : [
                sym("progn"),
                [sym("store"), sym("i64"), sym("ctx"), 80n, sym("fl")],
                [
                  sym("if"),
                  [sym("=="), [sym("call"), "rt_zc_cc_aead_hw", sym("ctx"), 1n], 1n],
                  [sym("ret"), sym("slen")]
                ],
                [
                  sym("if"),
                  [sym(">"), sym("slen"), 0n],
                  [sym("call-void"), "rt_zc_zero_bytes", sym("dp"), sym("slen")]
                ],
                [sym("ret"), -2n]
              ]
          )
        ],
        [
          sym("let"),
          [
            [
              sym("rc"),
              sym("i64"),
              [
                sym("call"),
                "rt_zc_cc_open_sw_inner",
                sym("ctx"),
                sym("slen"),
                sym("dp"),
                (al_truthy(nc) ? 1n : 0n)
              ]
            ]
          ],
          [sym("call-void"), "rt_w1d_aes_scrub_stack"],
          [sym("ret"), sym("rc")]
        ]
      ]
    ]
  ];
}

/** Build a 1-arg `((args ptr)) -> (i64)` tailcall wrapper `(tailcall tgt args a b)`. */
// local
function xaAirRtW1dZcTcArgs(nm: unknown, tgt: unknown, a: unknown, b: unknown): unknown {
  return [
    sym("routine"),
    nm,
    [[sym("args"), sym("ptr")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard"), sym("no-tc")],
    [sym("tailcall"), tgt, sym("args"), a, b]
  ];
}

/** Build a 1-arg `((ctxp i64)) -> (i64)` wipe wrapper `(tailcall "rt_zc_ctx_wipe_k" ctxp csz)`. */
// local
function xaAirRtW1dZcTcWipe(nm: unknown, csz: unknown): unknown {
  return [
    sym("routine"),
    nm,
    [[sym("ctxp"), sym("i64")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard"), sym("no-tc")],
    [sym("tailcall"), "rt_zc_ctx_wipe_k", sym("ctxp"), csz]
  ];
}

/** Build a 6-arg one-shot AES-128/256-ECB block wrapper enforcing `klen == want_klen` with zero TC arg spills. */
// local
function xaAirRtW1dZcEcbBlkOne(nm: unknown, wantKlen: unknown): unknown {
  return [
    sym("routine"),
    nm,
    [
      [sym("kp"), sym("i64")],
      [sym("klen"), sym("i64")],
      [sym("ip"), sym("i64")],
      [sym("ilen"), sym("i64")],
      [sym("op"), sym("i64")],
      [sym("ocap"), sym("i64")]
    ],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard"), sym("no-tc")],
    [sym("if"), [sym("!="), sym("klen"), wantKlen], [sym("ret"), -1n]],
    [
      sym("tailcall"),
      "rt_zc_aes_ecb_block_k",
      sym("kp"),
      wantKlen,
      sym("ip"),
      sym("ilen"),
      sym("op"),
      sym("ocap")
    ]
  ];
}

/** Borrowed-buffer zero-copy AES-128/256-GCM, ChaCha20-Poly1305, SHA-256, HMAC-SHA256, and one-shot AES-ECB kernels. */
// local
function xaAirRtW1dZcKernels(): unknown {
  return xaAppendFast([
    [
      sym("routine"),
      "rt_zc_aes_gcm_seal_k",
      [[sym("args"), sym("ptr")], [sym("$x7"), sym("klen"), sym("nr")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [[sym("ctx"), sym("ptr"), [sym("alloca"), 112n]]],
        [
          sym("$x14"),
          [sym("!="), [sym("call"), "rt_zc_aead_check_seal", sym("args"), sym("klen"), sym("ctx")], 0n],
          -1n
        ],
        [
          sym("$x9"),
          [sym("slen"), [sym("load"), sym("i64"), sym("ctx"), 40n]],
          [sym("$x3"), sym("ctx"), 64n, 0n, 80n, 12n, 88n, 0n, 96n, 0n, 104n, 0n],
          [
            sym("ret"),
            [
              sym("select"),
              [sym("=="), [sym("call"), "rt_w1d_aes_gcm_dispatch", sym("ctx"), sym("nr")], 1n],
              sym("slen"),
              -1n
            ]
          ]
        ]
      ]
    ],
    xaAirRtW1dZcGcmOpenKOne("rt_zc_aes_gcm_open_k", null),
    xaAirRtW1dZcGcmOpenKOne("rt_zc_aes_gcm_open_noclobb_k", true),
    xaAirRtW1dZcTcArgs("rt_zc_aes128_gcm_seal_ctx", "rt_zc_aes_gcm_seal_k", 16n, 10n),
    xaAirRtW1dZcTcArgs("rt_zc_aes128_gcm_open_ctx", "rt_zc_aes_gcm_open_k", 16n, 10n),
    xaAirRtW1dZcTcArgs("rt_zc_aes128_gcm_open_noclobb_ctx", "rt_zc_aes_gcm_open_noclobb_k", 16n, 10n),
    xaAirRtW1dZcTcArgs("rt_zc_aes256_gcm_seal_ctx", "rt_zc_aes_gcm_seal_k", 32n, 14n),
    xaAirRtW1dZcTcArgs("rt_zc_aes256_gcm_open_ctx", "rt_zc_aes_gcm_open_k", 32n, 14n),
    xaAirRtW1dZcTcArgs("rt_zc_aes256_gcm_open_noclobb_ctx", "rt_zc_aes_gcm_open_noclobb_k", 32n, 14n),
    [
      sym("routine"),
      "rt_zc_cc_aead_hw",
      [[sym("ctx"), sym("ptr")], [sym("isdec"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("$x3"), sym("ctx"), 64n, sym("isdec"), 72n, 0n],
      [
        sym("$x9"),
        [
          sym("fl"),
          [sym("load"), sym("i64"), sym("ctx"), 80n],
          sym("ilen"),
          [sym("load"), sym("i64"), sym("ctx"), 40n],
          sym("rc"),
          -1n
        ],
        [
          sym("$x15"),
          [sym("and"), [sym("!="), [sym("and"), sym("fl"), 16n], 0n], [sym(">"), sym("ilen"), 512n]],
          sym("rc"),
          [sym("call"), "rt_aead_chacha20_avx512", [sym("ptr->i64"), sym("ctx")]]
        ],
        [
          sym("$x15"),
          [sym("<"), sym("rc"), 0n],
          sym("rc"),
          [sym("call"), "rt_aead_chacha20_avx2", [sym("ptr->i64"), sym("ctx")]]
        ],
        [sym("ret"), sym("rc")]
      ]
    ],
    [
      sym("routine"),
      "rt_zc_cc_seal_sw_inner",
      [[sym("ctx"), sym("ptr")], [sym("slen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline")],
      [
        sym("let"),
        [
          [sym("otk"), sym("ptr"), [sym("alloca"), 64n]],
          [
            sym("$x2"),
            sym("kp"),
            [sym("load"), sym("i64"), sym("ctx"), 0n],
            sym("np"),
            [sym("load"), sym("i64"), sym("ctx"), 8n],
            sym("dp"),
            [sym("load"), sym("i64"), sym("ctx"), 48n]
          ]
        ],
        [sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0n, sym("otk")],
        [
          sym("if"),
          [sym(">"), sym("slen"), 0n],
          [
            sym("call-void"),
            "rt_w1d_chacha20_xor_sw",
            sym("kp"),
            sym("np"),
            1n,
            [sym("load"), sym("i64"), sym("ctx"), 32n],
            sym("slen"),
            sym("dp")
          ]
        ],
        [
          sym("call-void"),
          "rt_w1d_poly1305_aead",
          sym("otk"),
          [sym("load"), sym("i64"), sym("ctx"), 16n],
          [sym("load"), sym("i64"), sym("ctx"), 24n],
          sym("dp"),
          sym("slen"),
          [sym("load"), sym("i64"), sym("ctx"), 56n]
        ],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("otk"), 64n],
        [sym("ret"), sym("slen")]
      ]
    ],
    [
      sym("routine"),
      "rt_zc_cc_open_sw_inner",
      [[sym("ctx"), sym("ptr")], [sym("$x7"), sym("slen"), sym("dp"), sym("nc")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline")],
      [
        sym("let"),
        [
          [sym("otk"), sym("ptr"), [sym("alloca"), 64n]],
          [sym("ctag"), sym("ptr"), [sym("alloca"), 16n]],
          [
            sym("$x2"),
            sym("kp"),
            [sym("load"), sym("i64"), sym("ctx"), 0n],
            sym("np"),
            [sym("load"), sym("i64"), sym("ctx"), 8n],
            sym("sp"),
            [sym("load"), sym("i64"), sym("ctx"), 32n]
          ]
        ],
        [sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0n, sym("otk")],
        [
          sym("call-void"),
          "rt_w1d_poly1305_aead",
          sym("otk"),
          [sym("load"), sym("i64"), sym("ctx"), 16n],
          [sym("load"), sym("i64"), sym("ctx"), 24n],
          sym("sp"),
          sym("slen"),
          [sym("ptr->i64"), sym("ctag")]
        ],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("otk"), 64n],
        [
          sym("$x8"),
          [
            sym("ok"),
            [
              sym("call"),
              "rt_w1d_aead_tag_eq",
              [sym("ptr->i64"), sym("ctag")],
              [sym("load"), sym("i64"), sym("ctx"), 56n]
            ],
            sym("mode"),
            [sym("$x12"), sym("nc"), [sym("-"), 1n, [sym("shl"), sym("ok"), 1n]], [sym("-"), 0n, sym("ok")]]
          ],
          [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ctag"), 16n],
          [
            sym("if"),
            [sym(">"), sym("slen"), 0n],
            [
              sym("call-void"),
              "rt_w1d_chacha20_xor_open_sw",
              sym("kp"),
              sym("np"),
              sym("sp"),
              sym("slen"),
              sym("dp"),
              sym("mode")
            ]
          ],
          [sym("ret"), [sym("select"), [sym("=="), sym("ok"), 1n], sym("slen"), -2n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_zc_chacha20_poly1305_seal_ctx",
      [[sym("args"), sym("ptr")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [[sym("ctx"), sym("ptr"), [sym("alloca"), 88n]]],
        [
          sym("$x14"),
          [sym("!="), [sym("call"), "rt_zc_aead_check_seal", sym("args"), 32n, sym("ctx")], 0n],
          -1n
        ],
        [
          sym("$x9"),
          [
            sym("slen"),
            [sym("load"), sym("i64"), sym("ctx"), 40n],
            sym("fl"),
            [sym("call"), "rt_w1d_aead_hw_flags"]
          ],
          [
            sym("$x11"),
            [sym("!="), [sym("and"), sym("fl"), 68n], 0n],
            [sym("store"), sym("i64"), sym("ctx"), 80n, sym("fl")],
            [
              sym("ret"),
              [
                sym("select"),
                [sym("=="), [sym("call"), "rt_zc_cc_aead_hw", sym("ctx"), 0n], 1n],
                sym("slen"),
                -1n
              ]
            ]
          ],
          [
            sym("$x9"),
            [sym("rc"), [sym("call"), "rt_zc_cc_seal_sw_inner", sym("ctx"), sym("slen")]],
            [sym("call-void"), "rt_w1d_aes_scrub_stack"],
            [sym("ret"), sym("rc")]
          ]
        ]
      ]
    ],
    xaAirRtW1dZcCcOpenOne("rt_zc_chacha20_poly1305_open_ctx", null),
    xaAirRtW1dZcCcOpenOne("rt_zc_chacha20_poly1305_open_noclobb_ctx", true),
    [
      sym("routine"),
      "rt_zc_sha256_raw",
      [[sym("$x7"), sym("mp"), sym("mlen"), sym("op"), sym("ocap")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("$x14"),
        [
          sym("or"),
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("mp"), sym("mlen"), 1073741824n, 0n], 0n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("op"), sym("ocap"), 1073741824n, 1n], 0n],
          [sym("<"), sym("ocap"), 32n],
          [sym("!="), [sym("call"), "rt_zc_partial_overlaps", sym("op"), 32n, sym("mp"), sym("mlen")], 0n]
        ],
        -1n
      ],
      [sym("call-void"), "rt_sha256_raw", sym("mp"), sym("mlen"), sym("op")],
      [sym("ret"), 32n]
    ],
    [
      sym("routine"),
      "rt_zc_hmac_sha256_raw",
      [[sym("$x7"), sym("kp"), sym("klen"), sym("mp"), sym("mlen"), sym("op"), sym("ocap")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("$x14"),
        [
          sym("or"),
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("kp"), sym("klen"), 1073741824n, 0n], 0n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("mp"), sym("mlen"), 1073741824n, 0n], 0n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("op"), sym("ocap"), 1073741824n, 1n], 0n],
          [sym("<"), sym("ocap"), 32n],
          [sym("!="), [sym("call"), "rt_zc_partial_overlaps", sym("op"), 32n, sym("mp"), sym("mlen")], 0n],
          [sym("!="), [sym("call"), "rt_zc_overlaps", sym("op"), 32n, sym("kp"), sym("klen")], 0n]
        ],
        -1n
      ],
      [sym("call-void"), "rt_hmac_sha256_raw", sym("kp"), sym("klen"), sym("mp"), sym("mlen"), sym("op")],
      [sym("ret"), 32n]
    ],
    [
      sym("routine"),
      "rt_zc_hmac_sha256_trunc_raw",
      [[sym("$x7"), sym("kp"), sym("klen"), sym("mp"), sym("mlen"), sym("op"), sym("olen")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("$x14"),
        [
          sym("or"),
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("kp"), sym("klen"), 1073741824n, 0n], 0n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("mp"), sym("mlen"), 1073741824n, 0n], 0n],
          [sym("<"), sym("olen"), 1n],
          [sym(">"), sym("olen"), 32n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("op"), sym("olen"), 32n, 1n], 0n],
          [
            sym("!="),
            [sym("call"), "rt_zc_partial_overlaps", sym("op"), sym("olen"), sym("mp"), sym("mlen")],
            0n
          ],
          [sym("!="), [sym("call"), "rt_zc_overlaps", sym("op"), sym("olen"), sym("kp"), sym("klen")], 0n]
        ],
        -1n
      ],
      [
        sym("if"),
        [sym("=="), sym("olen"), 32n],
        [sym("call-void"), "rt_hmac_sha256_raw", sym("kp"), sym("klen"), sym("mp"), sym("mlen"), sym("op")],
        [
          sym("let"),
          [[sym("tmp"), sym("ptr"), [sym("alloca"), 32n]], [sym("i"), sym("i64"), 0n]],
          [
            sym("call-void"),
            "rt_hmac_sha256_raw",
            sym("kp"),
            sym("klen"),
            sym("mp"),
            sym("mlen"),
            [sym("ptr->i64"), sym("tmp")]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("olen")],
            [
              sym("store"),
              sym("i8"),
              [sym("i64->ptr"), [sym("+"), sym("op"), sym("i")]],
              0n,
              [sym("load"), sym("i8"), sym("tmp"), [sym("and"), sym("i"), 31n]]
            ],
            [sym("$x23"), sym("i"), 1n]
          ],
          [sym("store-rel"), sym("i64"), sym("tmp"), 0n, 0n],
          [sym("store-rel"), sym("i64"), sym("tmp"), 8n, 0n],
          [sym("store-rel"), sym("i64"), sym("tmp"), 16n, 0n],
          [sym("store-rel"), sym("i64"), sym("tmp"), 24n, 0n],
          [sym("fence")]
        ]
      ],
      [
        sym("if"),
        [sym("=="), [sym("call"), "rt_w1d_sha256_hw_flag"], 0n],
        [sym("call-void"), "rt_w1d_aes_scrub_stack"]
      ],
      [sym("ret"), sym("olen")]
    ],
    [
      sym("routine"),
      "rt_zc_aes_ecb_block_k",
      [[sym("$x7"), sym("kp"), sym("klen"), sym("ip"), sym("ilen"), sym("op"), sym("ocap")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("$x14"),
        [
          sym("or"),
          [sym("!="), sym("ilen"), 16n],
          [sym("<"), sym("ocap"), 16n],
          [sym(">"), sym("ocap"), 1073741824n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("kp"), sym("klen"), 32n, 1n], 0n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("ip"), 16n, 16n, 1n], 0n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("op"), sym("ocap"), 1073741824n, 1n], 0n],
          [sym("!="), [sym("call"), "rt_zc_partial_overlaps", sym("op"), 16n, sym("ip"), 16n], 0n],
          [sym("!="), [sym("call"), "rt_zc_overlaps", sym("op"), 16n, sym("kp"), sym("klen")], 0n]
        ],
        -1n
      ],
      [
        sym("$x9"),
        [sym("fl"), [sym("call"), "rt_w1d_aead_hw_flags"]],
        [
          sym("$x12"),
          [sym("and"), sym("fl"), 2n],
          [
            sym("let"),
            [[sym("ectx"), sym("ptr"), [sym("alloca"), 40n]]],
            [sym("$x3"), sym("ectx"), 0n, sym("kp"), 8n, sym("ip"), 16n, sym("op"), 24n, 0n, 32n, 0n],
            [
              sym("if"),
              [sym("=="), sym("klen"), 16n],
              [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ectx")]],
              [sym("call"), "rt_aead_aes256_ecb_hw", [sym("ptr->i64"), sym("ectx")]]
            ],
            [sym("ret"), 16n]
          ]
        ],
        [
          sym("let"),
          [[sym("rk"), sym("ptr"), [sym("alloca"), 240n]]],
          [
            sym("if"),
            [sym("=="), sym("klen"), 16n],
            [sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), sym("rk")],
            [sym("call-void"), "rt_w1d_aes256_expand_sw", sym("kp"), sym("rk")]
          ],
          [
            sym("call-void"),
            "rt_w1d_aes_enc_sw",
            sym("rk"),
            [sym("if"), [sym("=="), sym("klen"), 16n], 10n, 14n],
            sym("ip"),
            sym("op")
          ],
          [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rk"), 240n],
          [sym("call-void"), "rt_w1d_aes_scrub_stack"],
          [sym("ret"), 16n]
        ]
      ]
    ]
  ], [
    xaAirRtW1dZcEcbBlkOne("rt_zc_aes128_ecb_block_raw", 16n),
    xaAirRtW1dZcEcbBlkOne("rt_zc_aes256_ecb_block_raw", 32n)
  ]);
}

/** Build `rt_b_bytes_chacha20_block` (`xor-p = nil`) or `rt_b_bytes_chacha20_xor` (`xor-p = t`) onto header `hdr`. */
// local
function xaAirRtW1dZcCcBOne(hdr: unknown, xorP: unknown): unknown {
  const body = (
    al_truthy(xorP)
      ? [
        sym("let"),
        [
          [sym("ctr"), sym("i64"), [sym("sar"), sym("wc"), 3n]],
          [
            sym("dlen"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wd"), 2n]], 8n]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("ctr"), 0n], [sym(">"), sym("ctr"), 4294967295n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_cc_bad_ctr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym(">"), sym("dlen"), 0n],
            [
              sym(">"),
              [sym("+"), sym("ctr"), [sym("+"), [sym("shr"), [sym("-"), sym("dlen"), 1n], 6n], 1n]],
              4294967296n
            ]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_cc_ctr_ovf"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("dlen"), 4n]]]
        ],
        [sym("if"), [sym("=="), sym("dlen"), 0n], [sym("ret"), [sym("call"), "rt_str_alloc", 0n]]],
        [
          sym("let*"),
          [
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("dlen")]],
            [sym("kp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2n], 16n]],
            [sym("np"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2n], 16n]],
            [sym("dp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("data")], 2n], 16n]],
            [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
            [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]]
          ],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("fl"), 102n], 0n],
            [
              sym("let"),
              [[sym("ctx"), sym("ptr"), [sym("alloca"), 56n]]],
              [sym("store"), sym("i64"), sym("ctx"), 0n, sym("kp")],
              [sym("store"), sym("i64"), sym("ctx"), 8n, sym("np")],
              [sym("store"), sym("i64"), sym("ctx"), 16n, sym("ctr")],
              [sym("store"), sym("i64"), sym("ctx"), 24n, sym("dp")],
              [sym("store"), sym("i64"), sym("ctx"), 32n, sym("dlen")],
              [sym("store"), sym("i64"), sym("ctx"), 40n, sym("op")],
              [sym("store"), sym("i64"), sym("ctx"), 48n, sym("fl")],
              [sym("call"), "rt_aead_chacha20_xor_hw", [sym("ptr->i64"), sym("ctx")]]
            ],
            [
              sym("progn"),
              [
                sym("call-void"),
                "rt_w1d_chacha20_xor_sw",
                sym("kp"),
                sym("np"),
                sym("ctr"),
                sym("dp"),
                sym("dlen"),
                sym("op")
              ],
              [sym("call-void"), "rt_w1d_aes_scrub_stack"]
            ]
          ],
          [sym("ret"), sym("out")]
        ]
      ]
      : [
        sym("let"),
        [[sym("ctr"), sym("i64"), [sym("sar"), sym("wc"), 3n]]],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("ctr"), 0n], [sym(">"), sym("ctr"), 4294967295n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_cc_bad_ctr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("call-void"), "rt_w1d_sb_charge", 4n]
        ],
        [
          sym("let*"),
          [
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 64n]],
            [sym("kp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2n], 16n]],
            [sym("np"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2n], 16n]],
            [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
            [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]]
          ],
          [
            sym("call-void"),
            "rt_w1d_chacha20_block_hw",
            sym("kp"),
            sym("np"),
            sym("ctr"),
            sym("op"),
            sym("fl")
          ],
          [sym("ret"), sym("out")]
        ]
      ]
  );
  return xaAppendFast(
    hdr,
    [
      (
        al_truthy(xorP)
          ? [
            [sym("key"), sym("val")],
            [sym("ctrv"), sym("val")],
            [sym("nonce"), sym("val")],
            [sym("data"), sym("val")]
          ]
          : [[sym("key"), sym("val")], [sym("ctrv"), sym("val")], [sym("nonce"), sym("val")]]
      ),
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        (
          al_truthy(xorP)
            ? [
              [sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]],
              [sym("wc"), sym("i64"), [sym("val->i64"), sym("ctrv")]],
              [sym("wn"), sym("i64"), [sym("val->i64"), sym("nonce")]],
              [sym("wd"), sym("i64"), [sym("val->i64"), sym("data")]]
            ]
            : [
              [sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]],
              [sym("wc"), sym("i64"), [sym("val->i64"), sym("ctrv")]],
              [sym("wn"), sym("i64"), [sym("val->i64"), sym("nonce")]]
            ]
        ),
        (
          al_truthy(xorP)
            ? [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("and"), sym("wk"), 7n], 2n],
                [
                  sym("or"),
                  [sym("!="), [sym("and"), sym("wn"), 7n], 2n],
                  [sym("!="), [sym("and"), sym("wd"), 7n], 2n]
                ]
              ],
              [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
            ]
            : [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("and"), sym("wk"), 7n], 2n],
                [sym("!="), [sym("and"), sym("wn"), 7n], 2n]
              ],
              [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
            ]
        ),
        [
          sym("if"),
          [sym("=="), [sym("and"), sym("wc"), 7n], 6n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_cc_bad_ctr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wc"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wk"), 2n]], 8n], 32n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_cc_bad_key"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wn"), 2n]], 8n], 12n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_cc_bad_nonce"]],
            [sym("ret"), [null]]
          ]
        ],
        body
      ]
    ]
  );
}

/** Standalone SIMD ChaCha20 1-block dispatcher and pure `bytes-chacha20-{block,xor}` builtins. */
// local
function xaAirRtW1dZcCcBuiltins(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_chacha20_block_hw",
      [[sym("$x7"), sym("kp"), sym("np"), sym("ctr"), sym("outp"), sym("fl")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("$x12"),
        [sym("and"), sym("fl"), 102n],
        [
          sym("let"),
          [[sym("ctx"), sym("ptr"), [sym("alloca"), 40n]]],
          [
            sym("$x3"),
            sym("ctx"),
            0n,
            sym("kp"),
            8n,
            sym("np"),
            16n,
            sym("ctr"),
            24n,
            sym("outp"),
            32n,
            sym("fl")
          ],
          [sym("call"), "rt_aead_chacha20_block_hw", [sym("ptr->i64"), sym("ctx")]],
          [sym("ret")]
        ]
      ],
      [
        sym("call-void"),
        "rt_w1d_chacha20_block_sw",
        sym("kp"),
        sym("np"),
        sym("ctr"),
        [sym("i64->ptr"), sym("outp")]
      ],
      [sym("call-void"), "rt_w1d_aes_scrub_stack"]
    ],
    xaAirRtW1dZcCcBOne([sym("routine"), "rt_b_bytes_chacha20_block"], null),
    xaAirRtW1dZcCcBOne([sym("routine"), "rt_b_bytes_chacha20_xor"], true)
  ];
}

/** Zero-copy TC-free ChaCha20 block, QUIC HP mask, and multi-block XOR kernels (TBI/56-bit wrap & overlap safe). */
// local
function xaAirRtW1dZcCcStreamKernels(): unknown {
  return [
    [
      sym("routine"),
      "rt_zc_chacha20_block_raw",
      [[sym("args"), sym("ptr")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("$x14"), [sym("=="), [sym("ptr->i64"), sym("args")], 0n], -1n],
      [
        sym("$x8"),
        [
          sym("kp"),
          [sym("load"), sym("i64"), sym("args"), 0n],
          sym("klen"),
          [sym("load"), sym("i64"), sym("args"), 8n],
          sym("ctr"),
          [sym("load"), sym("i64"), sym("args"), 16n],
          sym("np"),
          [sym("load"), sym("i64"), sym("args"), 24n],
          sym("nlen"),
          [sym("load"), sym("i64"), sym("args"), 32n],
          sym("op"),
          [sym("load"), sym("i64"), sym("args"), 40n],
          sym("ocap"),
          [sym("load"), sym("i64"), sym("args"), 48n]
        ],
        [
          sym("$x14"),
          [
            sym("or"),
            [sym("!="), sym("klen"), 32n],
            [sym("!="), sym("nlen"), 12n],
            [sym("<"), sym("ctr"), 0n],
            [sym(">"), sym("ctr"), 4294967295n],
            [sym("<"), sym("ocap"), 64n],
            [sym("!="), [sym("call"), "rt_zc_span_bad", sym("kp"), 32n, 32n, 1n], 0n],
            [sym("!="), [sym("call"), "rt_zc_span_bad", sym("np"), 12n, 12n, 1n], 0n],
            [sym("!="), [sym("call"), "rt_zc_span_bad", sym("op"), sym("ocap"), 1073741824n, 1n], 0n],
            [sym("!="), [sym("call"), "rt_zc_overlaps", sym("op"), 64n, sym("kp"), 32n], 0n],
            [sym("!="), [sym("call"), "rt_zc_overlaps", sym("op"), 64n, sym("np"), 12n], 0n]
          ],
          -1n
        ],
        [
          sym("$x9"),
          [sym("fl"), [sym("call"), "rt_w1d_aead_hw_flags"]],
          [
            sym("$x12"),
            [sym("and"), sym("fl"), 102n],
            [
              sym("let"),
              [[sym("ctx"), sym("ptr"), [sym("alloca"), 40n]]],
              [
                sym("$x3"),
                sym("ctx"),
                0n,
                sym("kp"),
                8n,
                sym("np"),
                16n,
                sym("ctr"),
                24n,
                sym("op"),
                32n,
                sym("fl")
              ],
              [sym("call"), "rt_aead_chacha20_block_hw", [sym("ptr->i64"), sym("ctx")]]
            ],
            [
              sym("progn"),
              [
                sym("call-void"),
                "rt_w1d_chacha20_block_sw",
                sym("kp"),
                sym("np"),
                sym("ctr"),
                [sym("i64->ptr"), sym("op")]
              ],
              [sym("call-void"), "rt_w1d_aes_scrub_stack"]
            ]
          ],
          [sym("ret"), 64n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_zc_chacha20_hp_mask_raw",
      [[sym("$x7"), sym("kp"), sym("klen"), sym("sp"), sym("slen"), sym("mp"), sym("mcap")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("$x14"),
        [
          sym("or"),
          [sym("!="), sym("klen"), 32n],
          [sym("!="), sym("slen"), 16n],
          [sym("<"), sym("mcap"), 5n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("kp"), 32n, 32n, 1n], 0n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("sp"), 16n, 16n, 1n], 0n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("mp"), sym("mcap"), 1073741824n, 1n], 0n],
          [sym("!="), [sym("call"), "rt_zc_overlaps", sym("mp"), 5n, sym("kp"), 32n], 0n],
          [sym("!="), [sym("call"), "rt_zc_overlaps", sym("mp"), 5n, sym("sp"), 16n], 0n]
        ],
        -1n
      ],
      [
        sym("let*"),
        [
          [
            sym("ctr"),
            sym("i64"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0n]]
          ],
          [sym("blk"), sym("ptr"), [sym("alloca"), 64n]],
          [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]]
        ],
        [
          sym("$x12"),
          [sym("and"), sym("fl"), 102n],
          [
            sym("let"),
            [[sym("ctx"), sym("ptr"), [sym("alloca"), 40n]]],
            [
              sym("$x3"),
              sym("ctx"),
              0n,
              sym("kp"),
              8n,
              [sym("+"), sym("sp"), 4n],
              16n,
              sym("ctr"),
              24n,
              [sym("ptr->i64"), sym("blk")],
              32n,
              sym("fl")
            ],
            [sym("call"), "rt_aead_chacha20_block_hw", [sym("ptr->i64"), sym("ctx")]]
          ],
          [
            sym("progn"),
            [
              sym("call-void"),
              "rt_w1d_chacha20_block_sw",
              sym("kp"),
              [sym("+"), sym("sp"), 4n],
              sym("ctr"),
              sym("blk")
            ],
            [sym("call-void"), "rt_w1d_aes_scrub_stack"]
          ]
        ],
        [
          sym("store"),
          sym("i32"),
          [sym("i64->ptr"), sym("mp")],
          0n,
          [sym("load"), sym("i32"), sym("blk"), 0n]
        ],
        [
          sym("store"),
          sym("i8"),
          [sym("i64->ptr"), sym("mp")],
          4n,
          [sym("load"), sym("i8"), sym("blk"), 4n]
        ],
        [sym("store-rel"), sym("i64"), sym("blk"), 0n, 0n],
        [sym("store-rel"), sym("i64"), sym("blk"), 8n, 0n],
        [sym("store-rel"), sym("i64"), sym("blk"), 16n, 0n],
        [sym("store-rel"), sym("i64"), sym("blk"), 24n, 0n],
        [sym("store-rel"), sym("i64"), sym("blk"), 32n, 0n],
        [sym("store-rel"), sym("i64"), sym("blk"), 40n, 0n],
        [sym("store-rel"), sym("i64"), sym("blk"), 48n, 0n],
        [sym("store-rel"), sym("i64"), sym("blk"), 56n, 0n],
        [sym("fence")],
        [sym("ret"), 5n]
      ]
    ],
    [
      sym("routine"),
      "rt_zc_chacha20_xor_raw",
      [[sym("args"), sym("ptr")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("$x14"), [sym("=="), [sym("ptr->i64"), sym("args")], 0n], -1n],
      [
        sym("$x8"),
        [
          sym("kp"),
          [sym("load"), sym("i64"), sym("args"), 0n],
          sym("klen"),
          [sym("load"), sym("i64"), sym("args"), 8n],
          sym("ctr"),
          [sym("load"), sym("i64"), sym("args"), 16n],
          sym("np"),
          [sym("load"), sym("i64"), sym("args"), 24n],
          sym("nlen"),
          [sym("load"), sym("i64"), sym("args"), 32n],
          sym("sp"),
          [sym("load"), sym("i64"), sym("args"), 40n],
          sym("slen"),
          [sym("load"), sym("i64"), sym("args"), 48n],
          sym("dp"),
          [sym("load"), sym("i64"), sym("args"), 56n],
          sym("dcap"),
          [sym("load"), sym("i64"), sym("args"), 64n]
        ],
        [
          sym("$x14"),
          [
            sym("or"),
            [sym("!="), sym("klen"), 32n],
            [sym("!="), sym("nlen"), 12n],
            [sym("<"), sym("ctr"), 0n],
            [sym(">"), sym("ctr"), 4294967295n],
            [sym("<"), sym("dcap"), sym("slen")],
            [sym("!="), [sym("call"), "rt_zc_span_bad", sym("kp"), 32n, 32n, 1n], 0n],
            [sym("!="), [sym("call"), "rt_zc_span_bad", sym("np"), 12n, 12n, 1n], 0n],
            [sym("!="), [sym("call"), "rt_zc_span_bad", sym("sp"), sym("slen"), 1073741824n, 0n], 0n],
            [sym("!="), [sym("call"), "rt_zc_span_bad", sym("dp"), sym("dcap"), 1073741824n, 0n], 0n]
          ],
          -1n
        ],
        [sym("$x14"), [sym("=="), sym("slen"), 0n], 0n],
        [
          sym("$x14"),
          [
            sym(">"),
            [sym("+"), sym("ctr"), [sym("+"), [sym("shr"), [sym("-"), sym("slen"), 1n], 6n], 1n]],
            4294967296n
          ],
          -1n
        ],
        [
          sym("$x14"),
          [
            sym("or"),
            [
              sym("!="),
              [sym("call"), "rt_zc_partial_overlaps", sym("dp"), sym("slen"), sym("sp"), sym("slen")],
              0n
            ],
            [sym("!="), [sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("kp"), 32n], 0n],
            [sym("!="), [sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("np"), 12n], 0n]
          ],
          -1n
        ],
        [
          sym("$x9"),
          [sym("fl"), [sym("call"), "rt_w1d_aead_hw_flags"]],
          [
            sym("$x12"),
            [sym("and"), sym("fl"), 102n],
            [
              sym("let"),
              [[sym("ctx"), sym("ptr"), [sym("alloca"), 56n]]],
              [
                sym("$x3"),
                sym("ctx"),
                0n,
                sym("kp"),
                8n,
                sym("np"),
                16n,
                sym("ctr"),
                24n,
                sym("sp"),
                32n,
                sym("slen"),
                40n,
                sym("dp"),
                48n,
                sym("fl")
              ],
              [sym("call"), "rt_aead_chacha20_xor_hw", [sym("ptr->i64"), sym("ctx")]]
            ],
            [
              sym("progn"),
              [
                sym("call-void"),
                "rt_w1d_chacha20_xor_sw",
                sym("kp"),
                sym("np"),
                sym("ctr"),
                sym("sp"),
                sym("slen"),
                sym("dp")
              ],
              [sym("call-void"), "rt_w1d_aes_scrub_stack"]
            ]
          ],
          [sym("ret"), sym("slen")]
        ]
      ]
    ]
  ];
}

/** Build one boxed `!ffi` 12-arg AEAD fallback wrapper by attaching body for `(ctx-nm, open-p)` onto header `hdr`. */
// local
function xaAirRtW1dZcFfiAeadOne(hdr: unknown, ctxNm: unknown, openP: unknown): unknown {
  const ps = (
    al_truthy(openP)
      ? [
        [sym("kp"), sym("val")],
        [sym("kl"), sym("val")],
        [sym("np"), sym("val")],
        [sym("nl"), sym("val")],
        [sym("ap"), sym("val")],
        [sym("al"), sym("val")],
        [sym("sp"), sym("val")],
        [sym("sl"), sym("val")],
        [sym("tp"), sym("val")],
        [sym("tl"), sym("val")],
        [sym("dp"), sym("val")],
        [sym("dc"), sym("val")]
      ]
      : [
        [sym("kp"), sym("val")],
        [sym("kl"), sym("val")],
        [sym("np"), sym("val")],
        [sym("nl"), sym("val")],
        [sym("ap"), sym("val")],
        [sym("al"), sym("val")],
        [sym("sp"), sym("val")],
        [sym("sl"), sym("val")],
        [sym("dp"), sym("val")],
        [sym("dc"), sym("val")],
        [sym("tp"), sym("val")],
        [sym("tl"), sym("val")]
      ]
  );
  const p64 = (
    al_truthy(openP)
      ? [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 64n, sym("tp"), sym("tl")], 0n]
      : [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 64n, sym("dp"), sym("dc")], 0n]
  );
  const p80 = (
    al_truthy(openP)
      ? [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 80n, sym("dp"), sym("dc")], 0n]
      : [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 80n, sym("tp"), sym("tl")], 0n]
  );
  return xaAppendFast(
    hdr,
    [
      ps,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let"),
        [[sym("args"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 96n]]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 0n, sym("kp"), sym("kl")], 0n],
            [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 16n, sym("np"), sym("nl")], 0n],
            [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 32n, sym("ap"), sym("al")], 0n],
            [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 48n, sym("sp"), sym("sl")], 0n],
            p64,
            p80
          ],
          [sym("ret"), [sym("fix-word"), [sym("shl"), -1n, 3n]]]
        ],
        [
          sym("let"),
          [[sym("rc"), sym("i64"), [sym("call"), ctxNm, [sym("i64->ptr"), sym("args")]]]],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3n]]]
        ]
      ]
    ]
  );
}

/** Boxed `!ffi` fallback helpers and all 11 one-shot zero-copy wrappers (Tier-1 sandbox enforcement + Wasm32 [4096, top] bounds). */
// local
function xaAirRtW1dZcFfiWrappers(): unknown {
  return xaAppendFast(
    [
      [
        sym("routine"),
        "rt_ffi_zc_wasm_span_ok",
        [[sym("$x7"), sym("p"), sym("n")]],
        sym("i64"),
        [
          sym("impl"),
          [
            sym("wasm32"),
            [sym("$x14"), [sym("or"), [sym("<"), sym("n"), 0n], [sym(">"), sym("n"), 1073741824n]], 0n],
            [
              sym("$x9"),
              [sym("top"), [sym("shl"), [sym("call"), "rt_wasm_memory_size"], 16n]],
              [
                sym("$x14"),
                [sym("=="), sym("n"), 0n],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("=="), sym("p"), 0n],
                    [sym("and"), [sym("u>="), sym("p"), 4096n], [sym("u<="), sym("p"), sym("top")]]
                  ],
                  1n,
                  0n
                ]
              ],
              [
                sym("$x14"),
                [
                  sym("or"),
                  [sym("u<"), sym("p"), 4096n],
                  [sym("u>"), sym("p"), sym("top")],
                  [sym("u>"), sym("n"), [sym("-"), sym("top"), sym("p")]]
                ],
                0n
              ],
              [sym("ret"), 1n]
            ]
          ],
          [sym("portable"), [sym("ret"), 1n]]
        ]
      ],
      [
        sym("routine"),
        "rt_ffi_zc_pack2",
        [[sym("$x7"), sym("args"), sym("off")], [sym("pv"), sym("val")], [sym("nv"), sym("val")]],
        sym("i64"),
        [
          sym("let*"),
          [
            [
              sym("$x2"),
              sym("p"),
              [sym("call"), "rt_ffi_val_to_u64", sym("pv")],
              sym("n"),
              [sym("call"), "rt_ffi_val_to_i64", sym("nv")]
            ],
            [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("args")]]
          ],
          [sym("$x3"), sym("ap"), sym("off"), sym("p"), [sym("+"), sym("off"), 8n], sym("n")],
          [sym("tailcall"), "rt_ffi_zc_wasm_span_ok", sym("p"), sym("n")]
        ]
      ],
      [
        sym("routine"),
        "rt_ffi_zc_sha256",
        [[sym("mp"), sym("val")], [sym("ml"), sym("val")], [sym("op"), sym("val")], [sym("oc"), sym("val")]],
        sym("val"),
        [sym("$x16"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n], "rt_ffi_sb_cap_val"],
        [
          sym("$x8"),
          [
            sym("m"),
            [sym("call"), "rt_ffi_val_to_u64", sym("mp")],
            sym("mn"),
            [sym("call"), "rt_ffi_val_to_i64", sym("ml")],
            sym("o"),
            [sym("call"), "rt_ffi_val_to_u64", sym("op")],
            sym("on"),
            [sym("call"), "rt_ffi_val_to_i64", sym("oc")]
          ],
          [
            sym("impl"),
            [
              sym("wasm32"),
              [
                sym("$x14"),
                [
                  sym("or"),
                  [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("m"), sym("mn")], 0n],
                  [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("o"), sym("on")], 0n]
                ],
                [sym("fix-word"), [sym("shl"), -1n, 3n]]
              ]
            ],
            [sym("portable"), [sym("progn")]]
          ],
          [
            sym("ret"),
            [
              sym("fix-word"),
              [sym("shl"), [sym("call"), "rt_zc_sha256_raw", sym("m"), sym("mn"), sym("o"), sym("on")], 3n]
            ]
          ]
        ]
      ]
    ],
    [
      xaAirRtW1dZcFfi6argOne("rt_ffi_zc_hmac_sha256", "rt_zc_hmac_sha256_raw"),
      xaAirRtW1dZcFfi6argOne("rt_ffi_zc_chacha20_hp_mask", "rt_zc_chacha20_hp_mask_raw"),
      [
        sym("routine"),
        "rt_ffi_zc_chacha20_block",
        [
          [sym("kp"), sym("val")],
          [sym("kl"), sym("val")],
          [sym("ctrv"), sym("val")],
          [sym("np"), sym("val")],
          [sym("nl"), sym("val")],
          [sym("op"), sym("val")],
          [sym("oc"), sym("val")]
        ],
        sym("val"),
        [sym("$x16"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n], "rt_ffi_sb_cap_val"],
        [
          sym("$x8"),
          [
            sym("args"),
            [sym("ptr->i64"), [sym("alloca"), 56n]],
            sym("ctr"),
            [sym("call"), "rt_ffi_val_to_i64", sym("ctrv")]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("args")], 16n, sym("ctr")],
          [
            sym("$x14"),
            [
              sym("or"),
              [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 0n, sym("kp"), sym("kl")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 24n, sym("np"), sym("nl")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 40n, sym("op"), sym("oc")], 0n]
            ],
            [sym("fix-word"), [sym("shl"), -1n, 3n]]
          ],
          [
            sym("ret"),
            [
              sym("fix-word"),
              [sym("shl"), [sym("call"), "rt_zc_chacha20_block_raw", [sym("i64->ptr"), sym("args")]], 3n]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_ffi_zc_chacha20_xor",
        [
          [sym("kp"), sym("val")],
          [sym("kl"), sym("val")],
          [sym("ctrv"), sym("val")],
          [sym("np"), sym("val")],
          [sym("nl"), sym("val")],
          [sym("sp"), sym("val")],
          [sym("sl"), sym("val")],
          [sym("dp"), sym("val")],
          [sym("dc"), sym("val")]
        ],
        sym("val"),
        [sym("$x16"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n], "rt_ffi_sb_cap_val"],
        [
          sym("$x8"),
          [
            sym("args"),
            [sym("ptr->i64"), [sym("alloca"), 72n]],
            sym("ctr"),
            [sym("call"), "rt_ffi_val_to_i64", sym("ctrv")]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("args")], 16n, sym("ctr")],
          [
            sym("$x14"),
            [
              sym("or"),
              [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 0n, sym("kp"), sym("kl")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 24n, sym("np"), sym("nl")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 40n, sym("sp"), sym("sl")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 56n, sym("dp"), sym("dc")], 0n]
            ],
            [sym("fix-word"), [sym("shl"), -1n, 3n]]
          ],
          [
            sym("ret"),
            [
              sym("fix-word"),
              [sym("shl"), [sym("call"), "rt_zc_chacha20_xor_raw", [sym("i64->ptr"), sym("args")]], 3n]
            ]
          ]
        ]
      ],
      xaAirRtW1dZcFfiAeadOne([sym("routine"), "rt_ffi_zc_aes128_gcm_seal"], "rt_zc_aes128_gcm_seal_ctx", null),
      xaAirRtW1dZcFfiAeadOne([sym("routine"), "rt_ffi_zc_aes128_gcm_open"], "rt_zc_aes128_gcm_open_ctx", true),
      xaAirRtW1dZcFfiAeadOne([sym("routine"), "rt_ffi_zc_aes128_gcm_open_noclobb"], "rt_zc_aes128_gcm_open_noclobb_ctx", true),
      xaAirRtW1dZcFfiAeadOne([sym("routine"), "rt_ffi_zc_aes256_gcm_seal"], "rt_zc_aes256_gcm_seal_ctx", null),
      xaAirRtW1dZcFfiAeadOne([sym("routine"), "rt_ffi_zc_aes256_gcm_open"], "rt_zc_aes256_gcm_open_ctx", true),
      xaAirRtW1dZcFfiAeadOne([sym("routine"), "rt_ffi_zc_aes256_gcm_open_noclobb"], "rt_zc_aes256_gcm_open_noclobb_ctx", true),
      xaAirRtW1dZcFfiAeadOne([sym("routine"), "rt_ffi_zc_chacha20_poly1305_seal"], "rt_zc_chacha20_poly1305_seal_ctx", null),
      xaAirRtW1dZcFfiAeadOne([sym("routine"), "rt_ffi_zc_chacha20_poly1305_open"], "rt_zc_chacha20_poly1305_open_ctx", true),
      xaAirRtW1dZcFfiAeadOne([sym("routine"), "rt_ffi_zc_chacha20_poly1305_open_noclobb"], "rt_zc_chacha20_poly1305_open_noclobb_ctx", true)
    ]
  );
}

/**
 * Pre-expanded caller-owned AES-128 & AES-256 ECB context kernels (zero heap alloc, zero locks, zero TC).
 * Header layout [0..63]: magic=0x414C4E4354583130 (+0), alg_id (+8: 1=ECB128,2=ECB256,3=GCM128,4=GCM256),
 * hw_flags (+16), mode_tag (+24: 1=HW, 2=SW), reserved (+32..63); expanded schedule starts at +64.
 */
// local
function xaAirRtW1dZcEcbCtxKernels(): unknown {
  return xaStdParseLisp("(routine \"rt_zc_aes_ecb_ctx_init_k\" (($x7 ctxp kp klen want_klen alg ctx_sz)) -> (i64) (attrs noguard no-tc) ($x14 (or (!= klen want_klen) (!= (and ctxp 7) 0) (!= (call \"rt_zc_span_bad\" ctxp ctx_sz ctx_sz 1) 0) (!= (call \"rt_zc_span_bad\" kp klen 32 1) 0) (!= (call \"rt_zc_overlaps\" ctxp ctx_sz kp klen) 0)) -1) (call-void \"rt_zc_zero_bytes\" ctxp ctx_sz) (let ((fl i64 (call \"rt_w1d_aead_hw_flags\")) (cp ptr (i64->ptr ctxp)) (mode_tag i64 2)) ($x12 (and fl 2) (let ((ectx ptr (alloca 40))) ($x3 ectx 0 kp 8 0 16 0 24 ctxp 32 3) (if (== alg 1) (call \"rt_aead_aes128_ecb_hw\" (ptr->i64 ectx)) (call \"rt_aead_aes256_ecb_hw\" (ptr->i64 ectx))) (set! mode_tag 1)) (progn (if (== alg 1) (call-void \"rt_w1d_aes128_expand_sw\" kp (ptr+ cp 64)) (call-void \"rt_w1d_aes256_expand_sw\" kp (ptr+ cp 64))) (call-void \"rt_w1d_aes_scrub_stack\"))) ($x3 cp 8 alg 16 fl 24 mode_tag) (store-rel i64 cp 0 4705288259029381424) (fence) (ret 0))) (routine \"rt_zc_aes_ecb_ctx_enc_k\" (($x7 ctxp ip ilen op ocap mode)) -> (i64) (attrs noguard no-tc) ($x8 (alg (shr mode 8) want_out (and mode 255) ctx_sz (if (== alg 1) 256 320) tbi -1) (impl (aarch64 (set! tbi 72057594037927935)) (portable (progn))) ($x9 (cn (and ctxp tbi) in (and ip tbi) on (and op tbi)) ($x14 (or (!= ilen 16) (< ocap want_out) (> ocap 1073741824) (== cn 0) (!= (and cn 7) 0) (== in 0) (== on 0) (u< (+ in 16) in) (u> (+ in 16) tbi) (u< (+ on ocap) on) (u> (+ on ocap) tbi) (u< (+ cn ctx_sz) cn) (u> (+ cn ctx_sz) tbi) (and (!= on in) (u< on (+ in 16)) (u< in (+ on want_out))) (and (u< on (+ cn ctx_sz)) (u< cn (+ on want_out)))) -1)) (let* (($x2 f0 (load-acq i64 (i64->ptr (val->i64 (data \"rt_d_aead_hw_flags\"))) 0) fl ($x12 f0 f0 (call \"rt_w1d_aead_hw_flags\"))) (cp ptr (i64->ptr ctxp)) (want_mode i64 ($x12 (and fl 2) 1 2))) ($x14 (or (!= (load i64 cp 0) 4705288259029381424) (!= (load i64 cp 8) alg) (!= (load i64 cp 16) fl) (!= (load i64 cp 24) want_mode)) -1) ($x12 (and fl 2) (let ((ectx ptr (alloca 40))) ($x3 ectx 0 0 8 ip 16 op 24 ctxp 32 (if (== want_out 5) 6 2)) (if (== alg 1) (call \"rt_aead_aes128_ecb_hw\" (ptr->i64 ectx)) (call \"rt_aead_aes256_ecb_hw\" (ptr->i64 ectx))) (ret want_out))) (if (== want_out 16) (progn (call-void \"rt_w1d_aes_enc_sw\" (ptr+ cp 64) (if (== alg 1) 10 14) ip op) (call-void \"rt_w1d_aes_scrub_stack\") (ret 16)) (let ((tmp ptr (alloca 16))) (call-void \"rt_w1d_aes_enc_sw\" (ptr+ cp 64) (if (== alg 1) 10 14) ip (ptr->i64 tmp)) (call-void \"rt_w1d_aes_scrub_stack\") (store i32 (i64->ptr op) 0 (load i32 tmp 0)) (store i8 (i64->ptr op) 4 (load i8 tmp 4)) (call-void \"rt_w1d_aead_zero_buf\" tmp 16) (ret 5)))))) (routine \"rt_zc_ctx_wipe_k\" (($x7 ctxp ctx_sz)) -> (i64) (attrs noguard no-tc) ($x14 (or (!= (and ctxp 7) 0) (!= (call \"rt_zc_span_bad\" ctxp ctx_sz ctx_sz 1) 0)) -1) (call-void \"rt_zc_zero_bytes\" ctxp ctx_sz) (ret 0)) (routine \"rt_zc_aes128_ecb_ctx_init\" (($x7 ctxp kp klen)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_init_k\" ctxp kp klen 16 1 256)) (routine \"rt_zc_aes128_ecb_ctx_encrypt_block\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 272)) (routine \"rt_zc_aes128_ecb_ctx_hp_mask\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 261)) (routine \"rt_zc_aes128_ecb_ctx_wipe\" ((ctxp i64)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_ctx_wipe_k\" ctxp 256)) (routine \"rt_zc_aes256_ecb_ctx_init\" (($x7 ctxp kp klen)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_init_k\" ctxp kp klen 32 2 320)) (routine \"rt_zc_aes256_ecb_ctx_encrypt_block\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 528)) (routine \"rt_zc_aes256_ecb_ctx_hp_mask\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 517)) (routine \"rt_zc_aes256_ecb_ctx_wipe\" ((ctxp i64)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_ctx_wipe_k\" ctxp 320))");
}

/** Pre-expanded caller-owned AES-128 & AES-256 GCM context SW executor and unified argument validator (zero TC). */
// local
function xaAirRtW1dZcGcmCtxHelpers(): unknown {
  return xaStdParseLisp("(routine \"rt_zc_aes_gcm_sw_pre\" ((ctxp i64) (gctx ptr) (nr i64)) -> (i64) (attrs noguard no-tc) (let* ((cp ptr (i64->ptr ctxp)) (ok i64 (call \"rt_w1d_aes_gcm_sw_core\" (ptr+ cp 384) (ptr+ cp 320) gctx nr))) (call-void \"rt_w1d_aes_scrub_stack\") (ret ok))) (routine \"rt_zc_gcm_ctx_check\" ((args ptr) ($x7 alg fl) (gctx ptr) (is_open i64)) -> (i64) (attrs noguard no-tc) ($x14 (== (ptr->i64 args) 0) -1) ($x8 (ctxp (load i64 args 0) np (load i64 args 8) nlen (load i64 args 16) ap (load i64 args 24) alen (load i64 args 32) sp (load i64 args 40) slen (load i64 args 48) w7 (load i64 args 56) w8 (load i64 args 64) w9 (load i64 args 72) w10 (load i64 args 80) dp ($x12 is_open w9 w7) dcap ($x12 is_open w10 w8) tp ($x12 is_open w7 w9) tcap ($x12 is_open w8 w10) tbi -1) ($x12 is_open ($x14 (!= tcap 16) -1) ($x14 (or (< tcap 16) (> tcap 1073741824)) -1)) (impl (aarch64 (set! tbi 72057594037927935)) (portable (progn))) ($x9 (cn (and ctxp tbi) nn (and np tbi) an (and ap tbi) sn (and sp tbi) dn (and dp tbi) tn (and tp tbi)) ($x14 (or (== cn 0) (!= (and cn 7) 0) (u< (+ cn 2048) cn) (u> (+ cn 2048) tbi) (!= nlen 12) (< alen 0) (> alen 1073741824) (< slen 0) (> slen 1073741824) (< dcap slen) (> dcap 1073741824) (== nn 0) (== tn 0) (and (== an 0) (> alen 0)) (and (== sn 0) (> slen 0)) (and (== dn 0) (> dcap 0)) (u< (+ nn 12) nn) (u> (+ nn 12) tbi) (u< (+ tn tcap) tn) (u> (+ tn tcap) tbi) (and (> alen 0) (or (u< (+ an alen) an) (u> (+ an alen) tbi))) (and (> slen 0) (or (u< (+ sn slen) sn) (u> (+ sn slen) tbi))) (and (> dcap 0) (or (u< (+ dn dcap) dn) (u> (+ dn dcap) tbi)))) -1) (let ((cp ptr (i64->ptr ctxp)) (want_mode i64 ($x12 (and fl 2) 1 2))) ($x14 (or (!= (load i64 cp 0) 4705288259029381424) (!= (load i64 cp 8) alg) (!= (load i64 cp 16) fl) (!= (load i64 cp 24) want_mode)) -1)) ($x14 (and (> slen 0) (or (and (!= dn sn) (u< dn (+ sn slen)) (u< sn (+ dn slen))) (and (u< dn (+ cn 2048)) (u< cn (+ dn slen))) (and (u< dn (+ nn 12)) (u< nn (+ dn slen))) (and (> alen 0) (u< dn (+ an alen)) (u< an (+ dn slen))) (and (u< dn (+ tn 16)) (u< tn (+ dn slen))))) -1) ($x14 (and (== is_open 0) (or (and (u< tn (+ cn 2048)) (u< cn (+ tn 16))) (and (> slen 0) (u< tn (+ sn slen)) (u< sn (+ tn 16))) (and (u< tn (+ nn 12)) (u< nn (+ tn 16))) (and (> alen 0) (u< tn (+ an alen)) (u< an (+ tn 16))))) -1)) ($x3 gctx 0 0 8 np 16 ap 24 alen 32 sp 40 slen 48 dp 56 tp 64 is_open 72 fl 80 12 88 ctxp 96 2 104 0) (ret 0)))");
}

/** Build `rt_zc_aes_gcm_ctx_open_k` (`nc = nil`) or `rt_zc_aes_gcm_ctx_open_noclobb_k` (`nc = t`) from one AST template. */
// local
function xaAirRtW1dZcGcmCtxOpenKOne(nm: unknown, nc: unknown): unknown {
  return [
    sym("routine"),
    nm,
    [[sym("args"), sym("ptr")], [sym("alg"), sym("i64")], [sym("nr"), sym("i64")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard"), sym("no-tc")],
    [
      sym("let*"),
      [
        [
          sym("f0"),
          sym("i64"),
          [
            sym("load-acq"),
            sym("i64"),
            [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_aead_hw_flags"]]],
            0n
          ]
        ],
        [
          sym("fl"),
          sym("i64"),
          [sym("if"), [sym("!="), sym("f0"), 0n], sym("f0"), [sym("call"), "rt_w1d_aead_hw_flags"]]
        ],
        [sym("gctx"), sym("ptr"), [sym("alloca"), 112n]]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [
            sym("call"),
            "rt_zc_gcm_ctx_check",
            sym("args"),
            sym("alg"),
            sym("fl"),
            sym("gctx"),
            (al_truthy(nc) ? 2n : 1n)
          ],
          0n
        ],
        [sym("ret"), -1n]
      ],
      [
        sym("let"),
        [
          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("gctx"), 40n]],
          [sym("dp"), sym("i64"), [sym("load"), sym("i64"), sym("gctx"), 48n]],
          [sym("ok"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("fl"), 2n], 0n],
          [
            sym("progn"),
            [
              sym("impl"),
              [
                sym("x86-64"),
                [
                  sym("if"),
                  [sym("<"), sym("slen"), 256n],
                  [
                    sym("set!"),
                    sym("ok"),
                    [
                      sym("if"),
                      [sym("=="), sym("nr"), 10n],
                      [sym("call"), "rt_aead_aes128_gcm_fast_hw", [sym("ptr->i64"), sym("gctx")]],
                      [sym("call"), "rt_aead_aes256_gcm_fast_hw", [sym("ptr->i64"), sym("gctx")]]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("ok"),
                    [
                      sym("if"),
                      [sym("=="), sym("nr"), 10n],
                      [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("gctx")]],
                      [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("gctx")]]
                    ]
                  ]
                ]
              ],
              [
                sym("portable"),
                [
                  sym("set!"),
                  sym("ok"),
                  [
                    sym("if"),
                    [sym("=="), sym("nr"), 10n],
                    [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("gctx")]],
                    [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("gctx")]]
                  ]
                ]
              ]
            ],
            (
              al_truthy(nc)
                ? [sym("ret"), [sym("select"), [sym("=="), sym("ok"), 1n], sym("slen"), -2n]]
                : [
                  sym("progn"),
                  [sym("if"), [sym("=="), sym("ok"), 1n], [sym("ret"), sym("slen")]],
                  [
                    sym("if"),
                    [sym(">"), sym("slen"), 0n],
                    [sym("call-void"), "rt_zc_zero_bytes", sym("dp"), sym("slen")]
                  ],
                  [sym("ret"), -2n]
                ]
            )
          ],
          [
            sym("progn"),
            [
              sym("set!"),
              sym("ok"),
              [
                sym("call"),
                "rt_zc_aes_gcm_sw_pre",
                [sym("load"), sym("i64"), sym("gctx"), 88n],
                sym("gctx"),
                sym("nr")
              ]
            ],
            [sym("ret"), [sym("select"), [sym("=="), sym("ok"), 1n], sym("slen"), -2n]]
          ]
        ]
      ]
    ]
  ];
}

/** Pre-expanded caller-owned AES-128 & AES-256 GCM context init/seal/open/wipe entry kernels. */
// local
function xaAirRtW1dZcGcmCtxKernels(): unknown {
  return [
    [
      sym("routine"),
      "rt_zc_aes_gcm_ctx_init_k",
      [[sym("$x7"), sym("ctxp"), sym("kp"), sym("klen"), sym("want_klen"), sym("alg"), sym("nr")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("$x14"),
        [
          sym("or"),
          [sym("!="), sym("klen"), sym("want_klen")],
          [sym("!="), [sym("and"), sym("ctxp"), 7n], 0n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("ctxp"), 2048n, 2048n, 1n], 0n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("kp"), sym("klen"), 32n, 1n], 0n],
          [sym("!="), [sym("call"), "rt_zc_overlaps", sym("ctxp"), 2048n, sym("kp"), sym("klen")], 0n]
        ],
        -1n
      ],
      [sym("call-void"), "rt_zc_zero_bytes", sym("ctxp"), 2048n],
      [
        sym("let"),
        [
          [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]],
          [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("ctxp")]],
          [sym("mode_tag"), sym("i64"), 2n]
        ],
        [
          sym("$x12"),
          [sym("and"), sym("fl"), 2n],
          [
            sym("let"),
            [[sym("gctx"), sym("ptr"), [sym("alloca"), 112n]]],
            [
              sym("$x3"),
              sym("gctx"),
              0n,
              sym("kp"),
              8n,
              0n,
              16n,
              0n,
              24n,
              0n,
              32n,
              0n,
              40n,
              0n,
              48n,
              0n,
              56n,
              0n,
              64n,
              0n,
              72n,
              sym("fl"),
              80n,
              12n,
              88n,
              sym("ctxp"),
              96n,
              3n,
              104n,
              0n
            ],
            [
              sym("if"),
              [sym("=="), sym("nr"), 14n],
              [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("gctx")]],
              [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("gctx")]]
            ],
            [sym("set!"), sym("mode_tag"), 1n]
          ],
          [
            sym("let"),
            [[sym("pl"), sym("ptr"), [sym("alloca"), 64n]], [sym("hraw"), sym("ptr"), [sym("alloca"), 16n]]],
            [
              sym("if"),
              [sym("=="), sym("nr"), 14n],
              [sym("call-void"), "rt_w1d_aes256_expand_sw", sym("kp"), [sym("ptr+"), sym("cp"), 64n]],
              [sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), [sym("ptr+"), sym("cp"), 64n]]
            ],
            [
              sym("call-void"),
              "rt_w1d_aes_pack_rk",
              [sym("ptr+"), sym("cp"), 64n],
              sym("nr"),
              [sym("ptr+"), sym("cp"), 384n]
            ],
            [sym("$x3"), sym("hraw"), 0n, 0n, 8n, 0n],
            [sym("call-void"), "rt_w1d_aes_pack1", [sym("ptr->i64"), sym("hraw")], sym("pl"), 0n],
            [sym("call-void"), "rt_w1d_aes_enc_planes", [sym("ptr+"), sym("cp"), 384n], sym("nr"), sym("pl")],
            [sym("call-void"), "rt_w1d_aes_unpack1", sym("pl"), 0n, [sym("ptr->i64"), sym("hraw")]],
            [
              sym("$x3"),
              sym("cp"),
              320n,
              [sym("bswap64"), [sym("load"), sym("i64"), sym("hraw"), 0n]],
              328n,
              [sym("bswap64"), [sym("load"), sym("i64"), sym("hraw"), 8n]]
            ],
            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("pl"), 64n],
            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("hraw"), 16n],
            [sym("call-void"), "rt_w1d_aes_scrub_stack"]
          ]
        ],
        [sym("$x3"), sym("cp"), 8n, sym("alg"), 16n, sym("fl"), 24n, sym("mode_tag")],
        [sym("store-rel"), sym("i64"), sym("cp"), 0n, 4705288259029381424n],
        [sym("fence")],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_zc_aes_gcm_ctx_seal_k",
      [[sym("args"), sym("ptr")], [sym("$x7"), sym("alg"), sym("nr")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let*"),
        [
          [
            sym("$x2"),
            sym("f0"),
            [
              sym("load-acq"),
              sym("i64"),
              [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_aead_hw_flags"]]],
              0n
            ],
            sym("fl"),
            [sym("$x12"), sym("f0"), sym("f0"), [sym("call"), "rt_w1d_aead_hw_flags"]]
          ],
          [sym("gctx"), sym("ptr"), [sym("alloca"), 112n]]
        ],
        [
          sym("$x14"),
          [
            sym("!="),
            [sym("call"), "rt_zc_gcm_ctx_check", sym("args"), sym("alg"), sym("fl"), sym("gctx"), 0n],
            0n
          ],
          -1n
        ],
        [
          sym("$x9"),
          [sym("slen"), [sym("load"), sym("i64"), sym("gctx"), 40n], sym("ok"), 0n],
          [
            sym("$x12"),
            [sym("and"), sym("fl"), 2n],
            [
              sym("impl"),
              [
                sym("x86-64"),
                [
                  sym("if"),
                  [sym("<"), sym("slen"), 256n],
                  [
                    sym("set!"),
                    sym("ok"),
                    [
                      sym("if"),
                      [sym("=="), sym("nr"), 10n],
                      [sym("call"), "rt_aead_aes128_gcm_fast_hw", [sym("ptr->i64"), sym("gctx")]],
                      [sym("call"), "rt_aead_aes256_gcm_fast_hw", [sym("ptr->i64"), sym("gctx")]]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("ok"),
                    [
                      sym("if"),
                      [sym("=="), sym("nr"), 10n],
                      [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("gctx")]],
                      [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("gctx")]]
                    ]
                  ]
                ]
              ],
              [
                sym("portable"),
                [
                  sym("set!"),
                  sym("ok"),
                  [
                    sym("if"),
                    [sym("=="), sym("nr"), 10n],
                    [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("gctx")]],
                    [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("gctx")]]
                  ]
                ]
              ]
            ],
            [
              sym("set!"),
              sym("ok"),
              [
                sym("call"),
                "rt_zc_aes_gcm_sw_pre",
                [sym("load"), sym("i64"), sym("gctx"), 88n],
                sym("gctx"),
                sym("nr")
              ]
            ]
          ],
          [sym("ret"), [sym("select"), [sym("=="), sym("ok"), 1n], sym("slen"), -1n]]
        ]
      ]
    ],
    xaAirRtW1dZcGcmCtxOpenKOne("rt_zc_aes_gcm_ctx_open_k", null),
    xaAirRtW1dZcGcmCtxOpenKOne("rt_zc_aes_gcm_ctx_open_noclobb_k", true),
    [
      sym("routine"),
      "rt_zc_aes128_gcm_ctx_init",
      [[sym("$x7"), sym("ctxp"), sym("kp"), sym("klen")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("tailcall"), "rt_zc_aes_gcm_ctx_init_k", sym("ctxp"), sym("kp"), sym("klen"), 16n, 3n, 10n]
    ],
    xaAirRtW1dZcTcArgs("rt_zc_aes128_gcm_ctx_seal_ctx", "rt_zc_aes_gcm_ctx_seal_k", 3n, 10n),
    xaAirRtW1dZcTcArgs("rt_zc_aes128_gcm_ctx_open_ctx", "rt_zc_aes_gcm_ctx_open_k", 3n, 10n),
    xaAirRtW1dZcTcArgs("rt_zc_aes128_gcm_ctx_open_noclobb_ctx", "rt_zc_aes_gcm_ctx_open_noclobb_k", 3n, 10n),
    xaAirRtW1dZcTcWipe("rt_zc_aes128_gcm_ctx_wipe", 2048n),
    [
      sym("routine"),
      "rt_zc_aes256_gcm_ctx_init",
      [[sym("$x7"), sym("ctxp"), sym("kp"), sym("klen")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("tailcall"), "rt_zc_aes_gcm_ctx_init_k", sym("ctxp"), sym("kp"), sym("klen"), 32n, 4n, 14n]
    ],
    xaAirRtW1dZcTcArgs("rt_zc_aes256_gcm_ctx_seal_ctx", "rt_zc_aes_gcm_ctx_seal_k", 4n, 14n),
    xaAirRtW1dZcTcArgs("rt_zc_aes256_gcm_ctx_open_ctx", "rt_zc_aes_gcm_ctx_open_k", 4n, 14n),
    xaAirRtW1dZcTcArgs("rt_zc_aes256_gcm_ctx_open_noclobb_ctx", "rt_zc_aes_gcm_ctx_open_noclobb_k", 4n, 14n),
    xaAirRtW1dZcTcWipe("rt_zc_aes256_gcm_ctx_wipe", 2048n)
  ];
}

/** Build `rt_zc_hmac_sha256_hkdf_step` (`buf-p = nil`, raw `infop i64`) or `rt_zc_hmac_sha256_hkdf_step_buf` (`buf-p = t`, stack `hbuf ptr`). */
// local
function xaAirRtW1dZcHkdfStepOne(nm: unknown, bufP: unknown): unknown {
  return [
    sym("routine"),
    nm,
    (
      al_truthy(bufP)
        ? [
          [sym("mid64"), sym("ptr")],
          [sym("prevp"), sym("i64")],
          [sym("hbuf"), sym("ptr")],
          [sym("ilen"), sym("i64")],
          [sym("ctr"), sym("i64")],
          [sym("out32"), sym("ptr")]
        ]
        : [
          [sym("mid64"), sym("ptr")],
          [sym("prevp"), sym("i64")],
          [sym("infop"), sym("i64")],
          [sym("ilen"), sym("i64")],
          [sym("ctr"), sym("i64")],
          [sym("out32"), sym("ptr")]
        ]
    ),
    sym("->"),
    null,
    [sym("attrs"), sym("noguard"), sym("no-tc")],
    [
      sym("let*"),
      [
        [sym("st"), sym("ptr"), [sym("alloca"), 32n]],
        [sym("blk"), sym("ptr"), [sym("alloca"), 64n]],
        [sym("shani"), sym("i64"), [sym("call"), "rt_w1d_sha256_hw_flag"]],
        [
          sym("tot"),
          sym("i64"),
          [sym("+"), [sym("+"), [sym("if"), [sym(">"), sym("ctr"), 1n], 32n, 0n], sym("ilen")], 1n]
        ],
        [sym("bfill"), sym("i64"), 0n],
        [sym("pos"), sym("i64"), 0n]
      ],
      [
        sym("vstore"),
        [sym("vec"), sym("i8"), 16n],
        sym("st"),
        0n,
        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("mid64"), 0n]
      ],
      [
        sym("vstore"),
        [sym("vec"), sym("i8"), 16n],
        sym("st"),
        16n,
        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("mid64"), 16n]
      ],
      [
        sym("if"),
        [sym(">"), sym("ctr"), 1n],
        [
          sym("let"),
          [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("prevp")]]],
          [
            sym("vstore"),
            [sym("vec"), sym("i8"), 16n],
            sym("blk"),
            0n,
            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("pp"), 0n]
          ],
          [
            sym("vstore"),
            [sym("vec"), sym("i8"), 16n],
            sym("blk"),
            16n,
            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("pp"), 16n]
          ],
          [sym("set!"), sym("bfill"), 32n]
        ]
      ],
      (
        al_truthy(bufP)
          ? [
            sym("while"),
            [sym("<"), sym("pos"), sym("ilen")],
            [
              sym("store"),
              sym("i8"),
              sym("blk"),
              [sym("and"), sym("bfill"), 63n],
              [sym("load"), sym("i8"), sym("hbuf"), [sym("and"), sym("pos"), 1023n]]
            ],
            [sym("set!"), sym("bfill"), [sym("+"), sym("bfill"), 1n]],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
            [
              sym("if"),
              [sym("=="), sym("bfill"), 64n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("!="), sym("shani"), 0n],
                  [sym("call-void"), "rt_sha256_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], 1n],
                  [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("st"), [sym("ptr->i64"), sym("blk")], 1n]
                ],
                [sym("set!"), sym("bfill"), 0n]
              ]
            ]
          ]
          : [
            sym("progn"),
            [
              sym("if"),
              [sym("and"), [sym(">"), sym("bfill"), 0n], [sym(">="), sym("ilen"), 32n]],
              [
                sym("let"),
                [[sym("ip"), sym("ptr"), [sym("i64->ptr"), sym("infop")]], [sym("i"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<"), sym("i"), 32n],
                  [
                    sym("store"),
                    sym("i8"),
                    sym("blk"),
                    [sym("and"), [sym("+"), 32n, sym("i")], 63n],
                    [sym("load"), sym("i8"), sym("ip"), sym("i")]
                  ],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("shani"), 0n],
                  [sym("call-void"), "rt_sha256_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], 1n],
                  [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("st"), [sym("ptr->i64"), sym("blk")], 1n]
                ],
                [sym("set!"), sym("pos"), 32n],
                [sym("set!"), sym("bfill"), 0n]
              ]
            ],
            [
              sym("let"),
              [[sym("rem0"), sym("i64"), [sym("-"), sym("ilen"), sym("pos")]]],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), sym("bfill"), 0n],
                  [sym(">="), sym("rem0"), 64n],
                  [sym("u<="), sym("rem0"), 1073741824n]
                ],
                [
                  sym("let"),
                  [[sym("nblks"), sym("i64"), [sym("shr"), sym("rem0"), 6n]]],
                  [
                    sym("if"),
                    [sym("!="), sym("shani"), 0n],
                    [
                      sym("call-void"),
                      "rt_sha256_blocks_shani",
                      sym("st"),
                      [sym("+"), sym("infop"), sym("pos")],
                      sym("nblks")
                    ],
                    [
                      sym("call-void"),
                      "rt_w1d_sha256_blocks_scalar",
                      sym("st"),
                      [sym("+"), sym("infop"), sym("pos")],
                      sym("nblks")
                    ]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), [sym("shl"), sym("nblks"), 6n]]]
                ]
              ]
            ],
            [
              sym("let"),
              [
                [sym("rem"), sym("i64"), [sym("-"), sym("ilen"), sym("pos")]],
                [sym("ip"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("infop"), sym("pos")]]],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("rem")],
                [
                  sym("store"),
                  sym("i8"),
                  sym("blk"),
                  [sym("and"), [sym("+"), sym("bfill"), sym("i")], 63n],
                  [sym("load"), sym("i8"), sym("ip"), sym("i")]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("set!"), sym("bfill"), [sym("+"), sym("bfill"), sym("rem")]]
            ]
          ]
      ),
      [
        sym("store"),
        sym("i8"),
        sym("blk"),
        [sym("and"), sym("bfill"), 63n],
        [sym("trunc"), sym("i8"), sym("ctr")]
      ],
      [sym("set!"), sym("bfill"), [sym("+"), sym("bfill"), 1n]],
      [
        sym("call-void"),
        "rt_zc_hmac_hkdf_fin",
        sym("st"),
        sym("blk"),
        sym("mid64"),
        sym("bfill"),
        sym("tot"),
        sym("out32")
      ],
      [sym("call-void"), "rt_w1d_aead_zero_buf", sym("st"), 32n],
      [sym("call-void"), "rt_w1d_aead_zero_buf", sym("blk"), 64n]
    ]
  ];
}

/** Shared HMAC-SHA256 ipad/opad, HKDF step finalizer, midstate, and step helpers. */
// local
function xaAirRtW1dZcHkdfMidstate(): unknown {
  return [
    [
      sym("routine"),
      "rt_zc_hmac_hkdf_fin",
      [
        [sym("st"), sym("ptr")],
        [sym("blk"), sym("ptr")],
        [sym("mid64"), sym("ptr")],
        [sym("$x7"), sym("bfill"), sym("tot")],
        [sym("out32"), sym("ptr")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("$x9"),
        [sym("shani"), [sym("call"), "rt_w1d_sha256_hw_flag"]],
        [
          sym("$x11"),
          [sym("=="), sym("bfill"), 64n],
          [
            sym("$x12"),
            sym("shani"),
            [sym("call-void"), "rt_sha256_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], 1n],
            [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("st"), [sym("ptr->i64"), sym("blk")], 1n]
          ],
          [sym("set!"), sym("bfill"), 0n]
        ],
        [sym("$x4"), sym("blk"), [sym("and"), sym("bfill"), 63n], 128n],
        [
          sym("$x9"),
          [sym("z"), [sym("+"), sym("bfill"), 1n]],
          [
            sym("while"),
            [sym("<"), sym("z"), 64n],
            [sym("$x4"), sym("blk"), [sym("and"), sym("z"), 63n], 0n],
            [sym("$x23"), sym("z"), 1n]
          ]
        ],
        [
          sym("$x11"),
          [sym(">="), sym("bfill"), 56n],
          [
            sym("$x12"),
            sym("shani"),
            [sym("call-void"), "rt_sha256_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], 1n],
            [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("st"), [sym("ptr->i64"), sym("blk")], 1n]
          ],
          [sym("$x3"), sym("blk"), 0n, 0n, 8n, 0n, 16n, 0n, 24n, 0n, 32n, 0n, 40n, 0n, 48n, 0n]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("blk"),
          56n,
          [sym("bswap64"), [sym("shl"), [sym("+"), 64n, sym("tot")], 3n]]
        ],
        [
          sym("$x12"),
          sym("shani"),
          [sym("call-void"), "rt_sha256_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], 1n],
          [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("st"), [sym("ptr->i64"), sym("blk")], 1n]
        ],
        [
          sym("$x9"),
          [sym("i"), 0n],
          [
            sym("while"),
            [sym("<"), sym("i"), 32n],
            [
              sym("store"),
              sym("i32"),
              sym("blk"),
              [sym("and"), sym("i"), 28n],
              [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), [sym("and"), sym("i"), 28n]]]
            ],
            [sym("$x23"), sym("i"), 4n]
          ]
        ],
        [
          sym("let"),
          [[sym("hcp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_hmac_consts"]]]]],
          [
            sym("vstore"),
            [sym("vec"), sym("i8"), 16n],
            sym("blk"),
            32n,
            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("hcp"), 32n]
          ],
          [
            sym("vstore"),
            [sym("vec"), sym("i8"), 16n],
            sym("blk"),
            48n,
            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("hcp"), 48n]
          ]
        ],
        [
          sym("vstore"),
          [sym("vec"), sym("i8"), 16n],
          sym("st"),
          0n,
          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("mid64"), 32n]
        ],
        [
          sym("vstore"),
          [sym("vec"), sym("i8"), 16n],
          sym("st"),
          16n,
          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("mid64"), 48n]
        ],
        [
          sym("$x12"),
          sym("shani"),
          [sym("call-void"), "rt_sha256_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], 1n],
          [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("st"), [sym("ptr->i64"), sym("blk")], 1n]
        ],
        [
          sym("$x9"),
          [sym("i"), 0n],
          [
            sym("while"),
            [sym("<"), sym("i"), 32n],
            [
              sym("store"),
              sym("i32"),
              sym("out32"),
              [sym("and"), sym("i"), 28n],
              [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), [sym("and"), sym("i"), 28n]]]
            ],
            [sym("$x23"), sym("i"), 4n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_hmac_init_pads",
      [[sym("$x7"), sym("kp"), sym("klen")], [sym("ipad"), sym("ptr")], [sym("opad"), sym("ptr")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("klen"), 32n], [sym(">"), sym("klen"), 64n]],
        [
          sym("let"),
          [
            [
              sym("src"),
              sym("ptr"),
              [sym("if"), [sym("=="), sym("klen"), 32n], [sym("i64->ptr"), sym("kp")], sym("ipad")]
            ]
          ],
          [
            sym("if"),
            [sym(">"), sym("klen"), 64n],
            [sym("call-void"), "rt_sha256_raw", sym("kp"), sym("klen"), [sym("ptr->i64"), sym("ipad")]]
          ],
          [
            sym("let*"),
            [
              [
                sym("$x2"),
                sym("k0"),
                [sym("load"), sym("i64"), sym("src"), 0n],
                sym("k1"),
                [sym("load"), sym("i64"), sym("src"), 8n],
                sym("k2"),
                [sym("load"), sym("i64"), sym("src"), 16n],
                sym("k3"),
                [sym("load"), sym("i64"), sym("src"), 24n]
              ],
              [sym("hcp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_hmac_consts"]]]],
              [
                sym("ip16"),
                [sym("vec"), sym("i8"), 16n],
                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("hcp"), 0n]
              ],
              [
                sym("op16"),
                [sym("vec"), sym("i8"), 16n],
                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("hcp"), 16n]
              ]
            ],
            [
              sym("$x3"),
              sym("ipad"),
              0n,
              [sym("xor"), sym("k0"), 3906369333256140342n],
              8n,
              [sym("xor"), sym("k1"), 3906369333256140342n],
              16n,
              [sym("xor"), sym("k2"), 3906369333256140342n],
              24n,
              [sym("xor"), sym("k3"), 3906369333256140342n]
            ],
            [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("ipad"), 32n, sym("ip16")],
            [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("ipad"), 48n, sym("ip16")],
            [
              sym("$x3"),
              sym("opad"),
              0n,
              [sym("xor"), sym("k0"), 6655295901103053916n],
              8n,
              [sym("xor"), sym("k1"), 6655295901103053916n],
              16n,
              [sym("xor"), sym("k2"), 6655295901103053916n],
              24n,
              [sym("xor"), sym("k3"), 6655295901103053916n]
            ],
            [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("opad"), 32n, sym("op16")],
            [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("opad"), 48n, sym("op16")]
          ]
        ],
        [
          sym("let"),
          [
            [sym("kptr"), sym("ptr"), [sym("i64->ptr"), sym("kp")]],
            [sym("$x2"), sym("k8"), [sym("and"), sym("klen"), -8n], sym("i"), 0n, sym("j"), 0n]
          ],
          [sym("$x3"), sym("ipad"), 0n, 0n, 8n, 0n, 16n, 0n, 24n, 0n, 32n, 0n, 40n, 0n, 48n, 0n, 56n, 0n],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("k8")],
            [
              sym("store"),
              sym("i64"),
              sym("ipad"),
              [sym("and"), sym("i"), 56n],
              [sym("load"), sym("i64"), sym("kptr"), sym("i")]
            ],
            [sym("$x23"), sym("i"), 8n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("klen")],
            [
              sym("store"),
              sym("i8"),
              sym("ipad"),
              [sym("and"), sym("i"), 63n],
              [sym("load"), sym("i8"), sym("kptr"), sym("i")]
            ],
            [sym("$x23"), sym("i"), 1n]
          ],
          [
            sym("while"),
            [sym("<"), sym("j"), 8n],
            [
              sym("$x9"),
              [sym("kw"), [sym("loadx"), sym("i64"), sym("ipad"), sym("j"), 8n, 0n]],
              [
                sym("storex"),
                sym("i64"),
                sym("ipad"),
                sym("j"),
                8n,
                0n,
                [sym("xor"), sym("kw"), 3906369333256140342n]
              ],
              [
                sym("storex"),
                sym("i64"),
                sym("opad"),
                sym("j"),
                8n,
                0n,
                [sym("xor"), sym("kw"), 6655295901103053916n]
              ]
            ],
            [sym("$x23"), sym("j"), 1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_hmac_sha256_midstate_raw",
      [[sym("$x7"), sym("kp"), sym("klen")], [sym("mid64"), sym("ptr")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let*"),
        [
          [sym("scratch"), sym("ptr"), [sym("alloca"), 128n]],
          [sym("opad"), sym("ptr"), [sym("ptr+"), sym("scratch"), 64n]],
          [sym("shani"), sym("i64"), [sym("call"), "rt_w1d_sha256_hw_flag"]]
        ],
        [sym("call-void"), "rt_w1d_hmac_init_pads", sym("kp"), sym("klen"), sym("scratch"), sym("opad")],
        [
          sym("let*"),
          [
            [sym("h0p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]]]],
            [
              sym("h0a"),
              [sym("vec"), sym("i8"), 16n],
              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("h0p"), 0n]
            ],
            [
              sym("h0b"),
              [sym("vec"), sym("i8"), 16n],
              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("h0p"), 16n]
            ],
            [sym("ost"), sym("ptr"), [sym("alloca"), 32n]]
          ],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("mid64"), 0n, sym("h0a")],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("mid64"), 16n, sym("h0b")],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("ost"), 0n, sym("h0a")],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("ost"), 16n, sym("h0b")],
          [
            sym("$x12"),
            sym("shani"),
            [
              sym("progn"),
              [sym("call-void"), "rt_sha256_blocks_shani", sym("mid64"), [sym("ptr->i64"), sym("scratch")], 1n],
              [
                sym("call-void"),
                "rt_sha256_blocks_shani",
                sym("ost"),
                [sym("+"), [sym("ptr->i64"), sym("scratch")], 64n],
                1n
              ]
            ],
            [
              sym("progn"),
              [
                sym("call-void"),
                "rt_w1d_sha256_blocks_scalar",
                sym("mid64"),
                [sym("ptr->i64"), sym("scratch")],
                1n
              ],
              [
                sym("call-void"),
                "rt_w1d_sha256_blocks_scalar",
                sym("ost"),
                [sym("+"), [sym("ptr->i64"), sym("scratch")], 64n],
                1n
              ]
            ]
          ],
          [
            sym("vstore"),
            [sym("vec"), sym("i8"), 16n],
            sym("mid64"),
            32n,
            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("ost"), 0n]
          ],
          [
            sym("vstore"),
            [sym("vec"), sym("i8"), 16n],
            sym("mid64"),
            48n,
            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("ost"), 16n]
          ],
          [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ost"), 32n]
        ],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("scratch"), 128n]
      ]
    ],
    xaAirRtW1dZcHkdfStepOne("rt_zc_hmac_sha256_hkdf_step", null),
    xaAirRtW1dZcHkdfStepOne("rt_zc_hmac_sha256_hkdf_step_buf", true)
  ];
}

/** Fused short-message 1-block HMAC helper for zero-copy HKDF-SHA256 (`ilen <= 54`). */
// local
function xaAirRtW1dZcHkdf1blk(): unknown {
  return [
    [
      sym("routine"),
      "rt_zc_hmac_sha256_1blk_raw",
      [[sym("$x7"), sym("kp"), sym("klen"), sym("infop"), sym("ilen"), sym("out32")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let*"),
        [
          [sym("scratch"), sym("ptr"), [sym("alloca"), 288n]],
          [sym("ipad"), sym("ptr"), [sym("ptr+"), sym("scratch"), 32n]],
          [sym("mblk"), sym("ptr"), [sym("ptr+"), sym("scratch"), 96n]],
          [sym("opad"), sym("ptr"), [sym("ptr+"), sym("scratch"), 160n]],
          [sym("shani"), sym("i64"), [sym("call"), "rt_w1d_sha256_hw_flag"]]
        ],
        [sym("call-void"), "rt_w1d_hmac_init_pads", sym("kp"), sym("klen"), sym("ipad"), sym("opad")],
        [sym("$x3"), sym("mblk"), 0n, 0n, 8n, 0n, 16n, 0n, 24n, 0n, 32n, 0n, 40n, 0n, 48n, 0n],
        [
          sym("let"),
          [[sym("ip"), sym("ptr"), [sym("i64->ptr"), sym("infop")]], [sym("i"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("ilen")],
            [
              sym("store"),
              sym("i8"),
              sym("mblk"),
              [sym("and"), sym("i"), 63n],
              [sym("load"), sym("i8"), sym("ip"), [sym("and"), sym("i"), 63n]]
            ],
            [sym("$x23"), sym("i"), 1n]
          ]
        ],
        [sym("$x4"), sym("mblk"), [sym("and"), sym("ilen"), 63n], 1n],
        [sym("$x4"), sym("mblk"), [sym("and"), [sym("+"), sym("ilen"), 1n], 63n], 128n],
        [
          sym("store"),
          sym("i64"),
          sym("mblk"),
          56n,
          [sym("bswap64"), [sym("shl"), [sym("+"), 65n, sym("ilen")], 3n]]
        ],
        [
          sym("let*"),
          [
            [sym("h0p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]]]],
            [
              sym("h0a"),
              [sym("vec"), sym("i8"), 16n],
              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("h0p"), 0n]
            ],
            [
              sym("h0b"),
              [sym("vec"), sym("i8"), 16n],
              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("h0p"), 16n]
            ],
            [sym("hcp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_hmac_consts"]]]]
          ],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 0n, sym("h0a")],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 16n, sym("h0b")],
          [
            sym("$x12"),
            sym("shani"),
            [sym("call-void"), "rt_sha256_blocks_shani", sym("scratch"), [sym("ptr->i64"), sym("ipad")], 2n],
            [
              sym("call-void"),
              "rt_w1d_sha256_blocks_scalar",
              sym("scratch"),
              [sym("ptr->i64"), sym("ipad")],
              2n
            ]
          ],
          [
            sym("$x9"),
            [sym("i"), 0n],
            [
              sym("while"),
              [sym("<"), sym("i"), 32n],
              [
                sym("store"),
                sym("i32"),
                sym("scratch"),
                [sym("+"), 224n, [sym("and"), sym("i"), 28n]],
                [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), [sym("and"), sym("i"), 28n]]]
              ],
              [sym("$x23"), sym("i"), 4n]
            ]
          ],
          [
            sym("vstore"),
            [sym("vec"), sym("i8"), 16n],
            sym("scratch"),
            256n,
            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("hcp"), 32n]
          ],
          [
            sym("vstore"),
            [sym("vec"), sym("i8"), 16n],
            sym("scratch"),
            272n,
            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("hcp"), 48n]
          ],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 0n, sym("h0a")],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 16n, sym("h0b")],
          [
            sym("$x12"),
            sym("shani"),
            [sym("call-void"), "rt_sha256_blocks_shani", sym("scratch"), [sym("ptr->i64"), sym("opad")], 2n],
            [
              sym("call-void"),
              "rt_w1d_sha256_blocks_scalar",
              sym("scratch"),
              [sym("ptr->i64"), sym("opad")],
              2n
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("out32")]], [sym("i"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("i"), 32n],
            [
              sym("store"),
              sym("i32"),
              sym("dp"),
              [sym("and"), sym("i"), 28n],
              [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), [sym("and"), sym("i"), 28n]]]
            ],
            [sym("$x23"), sym("i"), 4n]
          ]
        ],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("scratch"), 288n]
      ]
    ]
  ];
}

/** Public no-TC HKDF-SHA256 Extract, Expand, and RFC 8446 §7.1 TLS 1.3 HKDF-Expand-Label kernels. */
// local
function xaAirRtW1dZcHkdfKernels(): unknown {
  return xaStdParseLisp("(routine \"rt_zc_hkdf_copy_blk\" ((tprev ptr) ($x7 op pos olen)) -> (i64) (attrs noguard no-tc) ($x9 (rem (- olen pos)) (if (>= rem 32) (let ((dp ptr (i64->ptr (+ op pos)))) ($x3 dp 0 (load i64 tprev 0) 8 (load i64 tprev 8) 16 (load i64 tprev 16) 24 (load i64 tprev 24)) (ret (+ pos 32))) ($x9 (k 0) (while (< k rem) (store i8 (i64->ptr (+ op (+ pos k))) 0 (load i8 tprev (and k 31))) ($x23 k 1)) (ret olen))))) (routine \"rt_zc_hkdf_sha256_extract_raw\" (($x7 sp slen ip ilen op ocap)) -> (i64) (attrs noguard no-tc) ($x14 (or (!= (call \"rt_zc_span_bad\" sp slen 1073741824 0) 0) (!= (call \"rt_zc_span_bad\" ip ilen 1073741824 0) 0) (!= (call \"rt_zc_span_bad\" op ocap 1073741824 1) 0) (< ocap 32) (!= (call \"rt_zc_overlaps\" op 32 sp slen) 0) (!= (call \"rt_zc_overlaps\" op 32 ip ilen) 0)) -1) (if (== slen 0) (let ((z32 ptr (alloca 32))) ($x3 z32 0 0 8 0 16 0 24 0) (call-void \"rt_hmac_sha256_raw\" (ptr->i64 z32) 32 ip ilen op)) (call-void \"rt_hmac_sha256_raw\" sp slen ip ilen op)) (if (== (call \"rt_w1d_sha256_hw_flag\") 0) (call-void \"rt_w1d_aes_scrub_stack\")) (ret 32)) (routine \"rt_zc_hkdf_sha256_expand_raw\" (($x7 prkp plen infop ilen op olen)) -> (i64) (attrs noguard no-tc) ($x14 (or (< plen 32) (!= (call \"rt_zc_span_bad\" prkp plen 1073741824 1) 0) (!= (call \"rt_zc_span_bad\" infop ilen 1073741824 0) 0) (!= (call \"rt_zc_span_bad\" op olen 8160 0) 0) (!= (call \"rt_zc_overlaps\" op olen prkp plen) 0) (!= (call \"rt_zc_overlaps\" op olen infop ilen) 0)) -1) ($x14 (== olen 0) 0) (if (and (<= olen 32) (<= ilen 54)) (if (== olen 32) (call-void \"rt_zc_hmac_sha256_1blk_raw\" prkp plen infop ilen op) (let ((t1 ptr (alloca 32))) (call-void \"rt_zc_hmac_sha256_1blk_raw\" prkp plen infop ilen (ptr->i64 t1)) (call \"rt_zc_hkdf_copy_blk\" t1 op 0 olen) (call-void \"rt_w1d_aead_zero_buf\" t1 32))) (let ((mid64 ptr (alloca 64)) (tprev ptr (alloca 32)) ($x2 pos 0 ctr 1)) (call-void \"rt_w1d_hmac_sha256_midstate_raw\" prkp plen mid64) (while (< pos olen) (call-void \"rt_zc_hmac_sha256_hkdf_step\" mid64 (ptr->i64 tprev) infop ilen ctr tprev) (set! pos (call \"rt_zc_hkdf_copy_blk\" tprev op pos olen)) ($x23 ctr 1)) (call-void \"rt_w1d_aead_zero_buf\" tprev 32) (call-void \"rt_w1d_aead_zero_buf\" mid64 64))) (if (== (call \"rt_w1d_sha256_hw_flag\") 0) (call-void \"rt_w1d_aes_scrub_stack\")) (ret olen)) (routine \"rt_zc_hkdf_sha256_expand_label_raw\" ((args ptr)) -> (i64) (attrs noguard no-tc) ($x14 (== (ptr->i64 args) 0) -1) ($x8 (sp (load i64 args 0) slen (load i64 args 8) lp (load i64 args 16) llen (load i64 args 24) cp (load i64 args 32) clen (load i64 args 40) op (load i64 args 48) olen (load i64 args 56)) ($x14 (or (< slen 32) (< llen 1) (!= (call \"rt_zc_span_bad\" sp slen 1073741824 1) 0) (!= (call \"rt_zc_span_bad\" lp llen 249 1) 0) (!= (call \"rt_zc_span_bad\" cp clen 255 0) 0) (!= (call \"rt_zc_span_bad\" op olen 8160 0) 0) (!= (call \"rt_zc_overlaps\" op olen sp slen) 0) (!= (call \"rt_zc_overlaps\" op olen lp llen) 0) (!= (call \"rt_zc_overlaps\" op olen cp clen) 0)) -1) ($x14 (== olen 0) 0) (let ((info_len i64 (+ (+ 10 llen) clen)) (hbuf ptr (alloca 1024)) ($x2 i 0 j 0)) ($x4 hbuf 0 (and (shr olen 8) 255)) ($x4 hbuf 1 (and olen 255)) ($x4 hbuf 2 (+ 6 llen)) ($x4 hbuf 3 116) ($x4 hbuf 4 108) ($x4 hbuf 5 115) ($x4 hbuf 6 49) ($x4 hbuf 7 51) ($x4 hbuf 8 32) (while (< i llen) (store i8 hbuf (and (+ 9 i) 1023) (load i8 (i64->ptr lp) i)) ($x23 i 1)) ($x4 hbuf (and (+ 9 llen) 1023) clen) (while (< j clen) (store i8 hbuf (and (+ (+ 10 llen) j) 1023) (load i8 (i64->ptr cp) j)) ($x23 j 1)) (if (and (<= olen 32) (<= info_len 54)) (progn (if (== olen 32) (call-void \"rt_zc_hmac_sha256_1blk_raw\" sp slen (ptr->i64 hbuf) info_len op) (let ((t1 ptr (alloca 32))) (call-void \"rt_zc_hmac_sha256_1blk_raw\" sp slen (ptr->i64 hbuf) info_len (ptr->i64 t1)) (call \"rt_zc_hkdf_copy_blk\" t1 op 0 olen) (call-void \"rt_w1d_aead_zero_buf\" t1 32))) (call-void \"rt_w1d_aead_zero_buf\" hbuf 64)) (let ((mid64 ptr (alloca 64)) (tprev ptr (alloca 32)) ($x2 pos 0 ctr 1)) (call-void \"rt_w1d_hmac_sha256_midstate_raw\" sp slen mid64) (while (< pos olen) (call-void \"rt_zc_hmac_sha256_hkdf_step_buf\" mid64 (ptr->i64 tprev) hbuf info_len ctr tprev) (set! pos (call \"rt_zc_hkdf_copy_blk\" tprev op pos olen)) ($x23 ctr 1)) (call-void \"rt_w1d_aead_zero_buf\" tprev 32) (call-void \"rt_w1d_aead_zero_buf\" mid64 64) (call-void \"rt_w1d_aead_zero_buf\" hbuf (if (<= info_len 64) 64 528)))) (if (== (call \"rt_w1d_sha256_hw_flag\") 0) (call-void \"rt_w1d_aes_scrub_stack\")) (ret olen))))");
}

/** Compact AST builders for boxed `!ffi` zero-copy context and 6-arg wrappers (Wasm32-only span check saves x64 tmpl). */
// local
function xaAirRtW1dZcFfiCtxInitOne(nm: unknown, rnm: unknown, csz: unknown): unknown {
  return [
    sym("routine"),
    nm,
    [[sym("cv"), sym("val")], [sym("kv"), sym("val")], [sym("kl"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("if"),
      [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
      [sym("tailcall"), "rt_ffi_sb_cap_val"]
    ],
    [
      sym("let*"),
      [
        [sym("c"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("cv")]],
        [sym("k"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("kv")]],
        [sym("kn"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("kl")]]
      ],
      [
        sym("impl"),
        [
          sym("wasm32"),
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("c"), csz], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("k"), sym("kn")], 0n]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), -1n, 3n]]]
          ]
        ],
        [sym("portable"), [sym("progn")]]
      ],
      [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("call"), rnm, sym("c"), sym("k"), sym("kn")], 3n]]]
    ]
  ];
}

/** Build a 1-arg boxed `!ffi` context wipe wrapper (`csz` = 256/320/2048). */
// local
function xaAirRtW1dZcFfiCtxWipeOne(nm: unknown, rnm: unknown, csz: unknown): unknown {
  return [
    sym("routine"),
    nm,
    [[sym("cv"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("if"),
      [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
      [sym("tailcall"), "rt_ffi_sb_cap_val"]
    ],
    [
      sym("let"),
      [[sym("c"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("cv")]]],
      [
        sym("impl"),
        [
          sym("wasm32"),
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("c"), csz], 0n],
            [sym("ret"), [sym("fix-word"), [sym("shl"), -1n, 3n]]]
          ]
        ],
        [sym("portable"), [sym("progn")]]
      ],
      [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("call"), rnm, sym("c")], 3n]]]
    ]
  ];
}

/** Build a 5-arg boxed `!ffi` ECB context encrypt/hp-mask wrapper (`csz` = 256/320). */
// local
function xaAirRtW1dZcFfiCtxEcbOne(nm: unknown, rnm: unknown, csz: unknown): unknown {
  return [
    sym("routine"),
    nm,
    [
      [sym("cv"), sym("val")],
      [sym("iv"), sym("val")],
      [sym("il"), sym("val")],
      [sym("ov"), sym("val")],
      [sym("oc"), sym("val")]
    ],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("if"),
      [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
      [sym("tailcall"), "rt_ffi_sb_cap_val"]
    ],
    [
      sym("let*"),
      [
        [sym("c"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("cv")]],
        [sym("ip"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("iv")]],
        [sym("in"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("il")]],
        [sym("op"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("ov")]],
        [sym("on"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("oc")]]
      ],
      [
        sym("impl"),
        [
          sym("wasm32"),
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("c"), csz], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("ip"), sym("in")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("op"), sym("on")], 0n]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), -1n, 3n]]]
          ]
        ],
        [sym("portable"), [sym("progn")]]
      ],
      [
        sym("ret"),
        [
          sym("fix-word"),
          [sym("shl"), [sym("call"), rnm, sym("c"), sym("ip"), sym("in"), sym("op"), sym("on")], 3n]
        ]
      ]
    ]
  ];
}

/** Build an 11-arg boxed `!ffi` GCM context seal/open/open-noclobb wrapper. */
// local
function xaAirRtW1dZcFfiCtxGcmOne(nm: unknown, rnm: unknown, openP: unknown): unknown {
  const ps = (
    al_truthy(openP)
      ? [
        [sym("cv"), sym("val")],
        [sym("np"), sym("val")],
        [sym("nl"), sym("val")],
        [sym("ap"), sym("val")],
        [sym("al"), sym("val")],
        [sym("sp"), sym("val")],
        [sym("sl"), sym("val")],
        [sym("tp"), sym("val")],
        [sym("tl"), sym("val")],
        [sym("dp"), sym("val")],
        [sym("dc"), sym("val")]
      ]
      : [
        [sym("cv"), sym("val")],
        [sym("np"), sym("val")],
        [sym("nl"), sym("val")],
        [sym("ap"), sym("val")],
        [sym("al"), sym("val")],
        [sym("sp"), sym("val")],
        [sym("sl"), sym("val")],
        [sym("dp"), sym("val")],
        [sym("dc"), sym("val")],
        [sym("tp"), sym("val")],
        [sym("tc"), sym("val")]
      ]
  );
  const p56 = (
    al_truthy(openP)
      ? [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 56n, sym("tp"), sym("tl")], 0n]
      : [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 56n, sym("dp"), sym("dc")], 0n]
  );
  const p72 = (
    al_truthy(openP)
      ? [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 72n, sym("dp"), sym("dc")], 0n]
      : [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 72n, sym("tp"), sym("tc")], 0n]
  );
  return [
    sym("routine"),
    nm,
    ps,
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("if"),
      [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
      [sym("tailcall"), "rt_ffi_sb_cap_val"]
    ],
    [
      sym("let*"),
      [
        [sym("args"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 96n]]],
        [sym("c"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("cv")]],
        [sym("p0"), sym("ptr"), [sym("i64->ptr"), sym("args")]]
      ],
      [sym("store"), sym("i64"), sym("p0"), 0n, sym("c")],
      [sym("store"), sym("i64"), sym("p0"), 88n, 0n],
      [
        sym("impl"),
        [
          sym("wasm32"),
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("c"), 2048n], 0n],
            [sym("ret"), [sym("fix-word"), [sym("shl"), -1n, 3n]]]
          ]
        ],
        [sym("portable"), [sym("progn")]]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 8n, sym("np"), sym("nl")], 0n],
          [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 24n, sym("ap"), sym("al")], 0n],
          [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 40n, sym("sp"), sym("sl")], 0n],
          p56,
          p72
        ],
        [sym("ret"), [sym("fix-word"), [sym("shl"), -1n, 3n]]]
      ],
      [
        sym("ret"),
        [sym("fix-word"), [sym("shl"), [sym("call"), rnm, [sym("i64->ptr"), sym("args")]], 3n]]
      ]
    ]
  ];
}

/** Build a 6-arg `(ptr, len) x 3` boxed `!ffi` wrapper (HMAC, HMAC-trunc, ChaCha HP, AES-ECB block, HKDF extract/expand). */
// local
function xaAirRtW1dZcFfi6argOne(nm: unknown, rnm: unknown): unknown {
  return [
    sym("routine"),
    nm,
    [
      [sym("a0"), sym("val")],
      [sym("l0"), sym("val")],
      [sym("a1"), sym("val")],
      [sym("l1"), sym("val")],
      [sym("a2"), sym("val")],
      [sym("l2"), sym("val")]
    ],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("if"),
      [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
      [sym("tailcall"), "rt_ffi_sb_cap_val"]
    ],
    [
      sym("let*"),
      [
        [sym("p0"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("a0")]],
        [sym("n0"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("l0")]],
        [sym("p1"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("a1")]],
        [sym("n1"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("l1")]],
        [sym("p2"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("a2")]],
        [sym("n2"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("l2")]]
      ],
      [
        sym("impl"),
        [
          sym("wasm32"),
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("p0"), sym("n0")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("p1"), sym("n1")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("p2"), sym("n2")], 0n]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), -1n, 3n]]]
          ]
        ],
        [sym("portable"), [sym("progn")]]
      ],
      [
        sym("ret"),
        [
          sym("fix-word"),
          [
            sym("shl"),
            [sym("call"), rnm, sym("p0"), sym("n0"), sym("p1"), sym("n1"), sym("p2"), sym("n2")],
            3n
          ]
        ]
      ]
    ]
  ];
}

/** Boxed !ffi fallback wrappers for pre-expanded AES-128/256 ECB & GCM ctx, HKDF-SHA256, HMAC-trunc, and one-shot ECB. */
// local
function xaAirRtW1dZcFfiCtxHkdfWrappers(): unknown {
  return [
    xaAirRtW1dZcFfi6argOne("rt_ffi_zc_hmac_sha256_trunc", "rt_zc_hmac_sha256_trunc_raw"),
    xaAirRtW1dZcFfi6argOne("rt_ffi_zc_aes128_ecb_block", "rt_zc_aes128_ecb_block_raw"),
    xaAirRtW1dZcFfi6argOne("rt_ffi_zc_aes256_ecb_block", "rt_zc_aes256_ecb_block_raw"),
    xaAirRtW1dZcFfiCtxInitOne("rt_ffi_zc_aes128_ecb_ctx_init", "rt_zc_aes128_ecb_ctx_init", 256n),
    xaAirRtW1dZcFfiCtxEcbOne("rt_ffi_zc_aes128_ecb_ctx_encrypt_block", "rt_zc_aes128_ecb_ctx_encrypt_block", 256n),
    xaAirRtW1dZcFfiCtxEcbOne("rt_ffi_zc_aes128_ecb_ctx_hp_mask", "rt_zc_aes128_ecb_ctx_hp_mask", 256n),
    xaAirRtW1dZcFfiCtxWipeOne("rt_ffi_zc_aes128_ecb_ctx_wipe", "rt_zc_aes128_ecb_ctx_wipe", 256n),
    xaAirRtW1dZcFfiCtxInitOne("rt_ffi_zc_aes256_ecb_ctx_init", "rt_zc_aes256_ecb_ctx_init", 320n),
    xaAirRtW1dZcFfiCtxEcbOne("rt_ffi_zc_aes256_ecb_ctx_encrypt_block", "rt_zc_aes256_ecb_ctx_encrypt_block", 320n),
    xaAirRtW1dZcFfiCtxEcbOne("rt_ffi_zc_aes256_ecb_ctx_hp_mask", "rt_zc_aes256_ecb_ctx_hp_mask", 320n),
    xaAirRtW1dZcFfiCtxWipeOne("rt_ffi_zc_aes256_ecb_ctx_wipe", "rt_zc_aes256_ecb_ctx_wipe", 320n),
    xaAirRtW1dZcFfiCtxInitOne("rt_ffi_zc_aes128_gcm_ctx_init", "rt_zc_aes128_gcm_ctx_init", 2048n),
    xaAirRtW1dZcFfiCtxGcmOne("rt_ffi_zc_aes128_gcm_ctx_seal", "rt_zc_aes128_gcm_ctx_seal_ctx", null),
    xaAirRtW1dZcFfiCtxGcmOne("rt_ffi_zc_aes128_gcm_ctx_open", "rt_zc_aes128_gcm_ctx_open_ctx", true),
    xaAirRtW1dZcFfiCtxGcmOne("rt_ffi_zc_aes128_gcm_ctx_open_noclobb", "rt_zc_aes128_gcm_ctx_open_noclobb_ctx", true),
    xaAirRtW1dZcFfiCtxWipeOne("rt_ffi_zc_aes128_gcm_ctx_wipe", "rt_zc_aes128_gcm_ctx_wipe", 2048n),
    xaAirRtW1dZcFfiCtxInitOne("rt_ffi_zc_aes256_gcm_ctx_init", "rt_zc_aes256_gcm_ctx_init", 2048n),
    xaAirRtW1dZcFfiCtxGcmOne("rt_ffi_zc_aes256_gcm_ctx_seal", "rt_zc_aes256_gcm_ctx_seal_ctx", null),
    xaAirRtW1dZcFfiCtxGcmOne("rt_ffi_zc_aes256_gcm_ctx_open", "rt_zc_aes256_gcm_ctx_open_ctx", true),
    xaAirRtW1dZcFfiCtxGcmOne("rt_ffi_zc_aes256_gcm_ctx_open_noclobb", "rt_zc_aes256_gcm_ctx_open_noclobb_ctx", true),
    xaAirRtW1dZcFfiCtxWipeOne("rt_ffi_zc_aes256_gcm_ctx_wipe", "rt_zc_aes256_gcm_ctx_wipe", 2048n),
    xaAirRtW1dZcFfi6argOne("rt_ffi_zc_hkdf_sha256_extract", "rt_zc_hkdf_sha256_extract_raw"),
    xaAirRtW1dZcFfi6argOne("rt_ffi_zc_hkdf_sha256_expand", "rt_zc_hkdf_sha256_expand_raw"),
    [
      sym("routine"),
      "rt_ffi_zc_hkdf_sha256_expand_label",
      [
        [sym("sp"), sym("val")],
        [sym("sl"), sym("val")],
        [sym("lp"), sym("val")],
        [sym("ll"), sym("val")],
        [sym("cp"), sym("val")],
        [sym("cl"), sym("val")],
        [sym("op"), sym("val")],
        [sym("ol"), sym("val")]
      ],
      sym("val"),
      [sym("$x16"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n], "rt_ffi_sb_cap_val"],
      [
        sym("$x9"),
        [sym("args"), [sym("ptr->i64"), [sym("alloca"), 64n]]],
        [
          sym("$x14"),
          [
            sym("or"),
            [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 0n, sym("sp"), sym("sl")], 0n],
            [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 16n, sym("lp"), sym("ll")], 0n],
            [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 32n, sym("cp"), sym("cl")], 0n],
            [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 48n, sym("op"), sym("ol")], 0n]
          ],
          [sym("fix-word"), [sym("shl"), -1n, 3n]]
        ],
        [
          sym("ret"),
          [
            sym("fix-word"),
            [
              sym("shl"),
              [sym("call"), "rt_zc_hkdf_sha256_expand_label_raw", [sym("i64->ptr"), sym("args")]],
              3n
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Unexpanded compact Wave 1 Data zero-copy borrowed-buffer crypto and lazy HW probe routines. */
// local
function xaAirRtW1dZcCryptoRaw(): unknown {
  return xaAirRtW1dConcat(
    [
      xaAirRtW1dZcHwProbes(),
      xaAirRtW1dZcHelpers(),
      xaAirRtW1dZcKernels(),
      xaAirRtW1dZcCcBuiltins(),
      xaAirRtW1dZcCcStreamKernels(),
      xaAirRtW1dZcEcbCtxKernels(),
      xaAirRtW1dZcGcmCtxHelpers(),
      xaAirRtW1dZcGcmCtxKernels(),
      xaAirRtW1dZcHkdfMidstate(),
      xaAirRtW1dZcHkdf1blk(),
      xaAirRtW1dZcHkdfKernels(),
      xaAirRtW1dZcFfiWrappers(),
      xaAirRtW1dZcFfiCtxHkdfWrappers()
    ]
  );
}

/** Exported Wave 1 Data zero-copy borrowed-buffer crypto and lazy HW probe routines (eagerly expanded). */
export function xaAirRtW1dZcCryptoRoutines(): unknown {
  return xaAirRtW1nExpandList(xaAirRtW1dZcCryptoRaw(), null, xaAirRtW1nStmpl(), null);
}

/** Lazy Wave 1 Data zero-copy borrowed-buffer crypto routines (expanded on demand when reachable). */
export function xaAirRtW1dZcCryptoRoutinesLazy(): unknown {
  return xaAirRtW1nLazyList(xaAirRtW1dZcCryptoRaw(), sym("w2p"), null, null);
}

/** Runtime symbols rooted and exported by the zero-copy crypto verification `.o` / MIR dump CLIs. */
// local
function xaAirRtW1dZcTestRoots(): unknown {
  return [
    "rt_zc_aes128_gcm_seal_ctx",
    "rt_zc_aes128_gcm_open_ctx",
    "rt_zc_aes128_gcm_open_noclobb_ctx",
    "rt_zc_aes256_gcm_seal_ctx",
    "rt_zc_aes256_gcm_open_ctx",
    "rt_zc_aes256_gcm_open_noclobb_ctx",
    "rt_zc_chacha20_poly1305_seal_ctx",
    "rt_zc_chacha20_poly1305_open_ctx",
    "rt_zc_chacha20_poly1305_open_noclobb_ctx",
    "rt_zc_sha256_raw",
    "rt_zc_hmac_sha256_raw",
    "rt_zc_hmac_sha256_trunc_raw",
    "rt_zc_aes128_ecb_block_raw",
    "rt_zc_aes256_ecb_block_raw",
    "rt_zc_chacha20_block_raw",
    "rt_zc_chacha20_hp_mask_raw",
    "rt_zc_chacha20_xor_raw",
    "rt_zc_aes128_ecb_ctx_init",
    "rt_zc_aes128_ecb_ctx_encrypt_block",
    "rt_zc_aes128_ecb_ctx_hp_mask",
    "rt_zc_aes128_ecb_ctx_wipe",
    "rt_zc_aes256_ecb_ctx_init",
    "rt_zc_aes256_ecb_ctx_encrypt_block",
    "rt_zc_aes256_ecb_ctx_hp_mask",
    "rt_zc_aes256_ecb_ctx_wipe",
    "rt_zc_aes128_gcm_ctx_init",
    "rt_zc_aes128_gcm_ctx_seal_ctx",
    "rt_zc_aes128_gcm_ctx_open_ctx",
    "rt_zc_aes128_gcm_ctx_open_noclobb_ctx",
    "rt_zc_aes128_gcm_ctx_wipe",
    "rt_zc_aes256_gcm_ctx_init",
    "rt_zc_aes256_gcm_ctx_seal_ctx",
    "rt_zc_aes256_gcm_ctx_open_ctx",
    "rt_zc_aes256_gcm_ctx_open_noclobb_ctx",
    "rt_zc_aes256_gcm_ctx_wipe",
    "rt_zc_hkdf_sha256_extract_raw",
    "rt_zc_hkdf_sha256_expand_raw",
    "rt_zc_hkdf_sha256_expand_label_raw",
    "rt_zc_zero_bytes",
    "rt_w1d_aead_hw_flags",
    "rt_w1d_sha256_hw_flag",
    "rt_w1d_aead_tag_eq"
  ];
}

/** Filter out HW leaf stub functions from `fns` so CT dumps keep HW leaves external for audited leaf summaries. */
// local
function xaAirRtW1dZcFilterStubs(fns: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    const afn = head(fns);
    const nm = al_str(xaAirFnName(afn));
    const stub = al_or(
      xaAirVHasAttrP(xaAirFnAttrs(afn), "a64-aead-hw"),
      () => al_bool((!(member(
        nm,
        [
          "rt_aead_hw_probe",
          "rt_aead_aes128_ecb_hw",
          "rt_aead_aes256_ecb_hw",
          "rt_aead_aes128_gcm_hw",
          "rt_aead_aes256_gcm_hw",
          "rt_aead_aes128_gcm_fast_hw",
          "rt_aead_aes256_gcm_fast_hw",
          "rt_aead_chacha20_avx2",
          "rt_aead_chacha20_avx512",
          "rt_aead_chacha20_block_hw",
          "rt_aead_chacha20_xor_hw",
          "rt_sha256_blocks_shani"
        ]
      ) === null)))
    );
    return xaAirRtW1dZcFilterStubs(tail(fns), (al_truthy(stub) ? acc : cons(afn, acc)));
  }
}

/** Parse CLI args, shake `rt_zc_*` call tree (optionally filtering HW stubs), optimize, and preintern data. */
// local
/** @caps (!io !fs-rw) */
function xaAirRtW1dZcPrep(dropStubsP: unknown): unknown {
  const args = xaObjCliAfterDd(sysArgv());
  const tname = head(args);
  const o2P = al_equal(head(tail(args)), "-O2");
  const outPath = nth(2n, args);
  const td = xaTgtLookup(tname);
  const _tchk = ((td === null) ? (() => { throw new Error(("zc-cli: unknown target " + tname)); })() : true);
  const forms = xaAirRtFullMergedFormsFor(td);
  const maps = xaAirRtRawBuildMapsAndLbls(forms, new Map(), new Map(), xaAirRtDefaultSigs(), null, new Map());
  const lmap = xaAirRtAddTrampLbls(nth(4n, maps));
  const vis = xaAirRtRawWorklistIndexed(
    xaAirRtW1dZcTestRoots(),
    new Map(),
    nth(1n, maps),
    nth(0n, maps),
    td,
    xaAirRtBcloTable(),
    null
  );
  const dr = xaAirRtSplitModItems(xaAirRtRawFilterForms(forms, vis, null), null, null);
  const fns0 = xaAirLFixEffectsOpts(xaAirRtLowerRoutines(tail(dr), td, nth(2n, maps)), true);
  const fns1 = (al_truthy(dropStubsP) ? xaAirRtW1dZcFilterStubs(fns0, null) : fns0);
  const lmod0 = xaAirMkMod("xa_rt_zc_test", xaAirRtRawLiveData(head(dr), vis, null), fns1, ["privileged"]);
  const lmodr = (al_truthy(o2P) ? xaAirOptLMod(lmod0) : xaAirOk(lmod0));
  const lmod = (
    al_truthy(xaAirErrP(lmodr))
      ? (() => { throw new Error(("zc-cli opt: " + al_str(tail(lmodr)))); })()
      : tail(lmodr)
  );
  const cmod0 = (al_truthy(o2P) ? xaCmodSetO2(xaCmodNew(), [true, null, null, null]) : xaCmodNew());
  return [td, o2P, outPath, lmod, lmap, xaAirPreinternDataLoop(xaAirModData(lmod), cmod0)];
}

/** Compiler CLI entry (`--call xa-air-rt-w1d-zc-emit-test-obj-cli -- <target> <-O1|-O2> <out.o>`) for runtime tests. */
/** @caps (!io !fs-rw) */
export function xaAirRtW1dZcEmitTestObjCli(): unknown {
  const pr = xaAirRtW1dZcPrep(null);
  const td = nth(0n, pr);
  const o2P = nth(1n, pr);
  const outPath = nth(2n, pr);
  const lmod = nth(3n, pr);
  const lmap = nth(4n, pr);
  const cmod1 = nth(5n, pr);
  if (al_truthy(xaTgtX64P(td))) {
    const cr = xaBeX64CompileModFullOpts(lmod, lmap, cmod1, al_bool((!al_truthy(o2P))), true, true, true);
    const _chk = (
      al_truthy(xaAirErrP(cr))
        ? (() => { throw new Error(("zc-emit-x64: " + al_str(tail(cr)))); })()
        : true
    );
    const hw = xaAppendFast(
      xaRtAeadX64Ir(),
      xaAppendFast(reverse(xaAirM4bTrampShaniOnlyIr(null)), reverse(xaRtX64DetectSse41Onto(null)))
    );
    const code = xaNormInsts(xaAppendFast(hw, xaObjFlattenIrsRev(head(tail(cr)), null)));
    const rtd = reverse(
      xaAsm(
        xaRtDataQ("rt_has_sse41", 0n, xaRtDataQ("rt_has_sha_ni", 0n, xaRtDataQ("rt_cli_envp", 0n, null))),
        align16(),
        label("m4b_shani_shuf"),
        xaRtActEmitU32sOnto([66051n, 67438087n, 134810123n, 202182159n]),
        align16(),
        label("m4b_shani_k32"),
        xaRtActEmitU32sOnto(xaRtActShaKList()),
        align8()
      )
    );
    const dat = xaNormInsts(xaAppendFast(rtd, xaBuildUserData(head(tail(tail(cr))))));
    const gdefs = cons("rt_x64_detect_sha_ni", cons("rt_has_sha_ni", xaAirRtW1dZcTestRoots()));
    const defs = xaObjX64CollectDefs(dat, xaObjX64CollectDefs(code, new Map()));
    xaObjWriteFile(
      outPath,
      xaObjElfEmit(
        xaEmitX64ObjBundle(
          code,
          dat,
          0n,
          gdefs,
          xaObjX64CollectExts(code, defs, new Map(), null),
          [cons(sym("target"), td)]
        )
      )
    );
  } else {
    const cr = xaBeA64CompileModFullOpts(lmod, lmap, cmod1, al_bool((!al_truthy(o2P))), true, true, true);
    const _chk = (
      al_truthy(xaAirErrP(cr))
        ? (() => { throw new Error(("zc-emit-a64: " + al_str(tail(cr)))); })()
        : true
    );
    const code = xaAppendFast(xaBeA64TrampSbRawIr(null, true, null, null), xaObjFlattenIrsRev(head(tail(cr)), null));
    const udata = xaBeA64X86dataToA64Loop(xaBuildUserData(head(tail(tail(cr)))), null);
    const refs = xaObjA64CollectRefLbls(udata, xaObjA64CollectRefLbls(code, new Map()));
    const dat = xaAppendFast(
      xaObjA64ShakeRtDataLoop(xaBeA64RtDataGlobalsBaseTgt(td, null), refs, null, null, null, null),
      udata
    );
    const bundle = xaBeA64EmitObjBundle(
      code,
      dat,
      0n,
      cons("rt_has_sha_ni", xaAirRtW1dZcTestRoots()),
      null,
      td,
      [cons(sym("lib-p"), true)]
    );
    xaObjWriteFile(
      outPath,
      (al_truthy(xaTgtAppleP(td)) ? xaObjMachoEmit(bundle) : xaObjElfEmit(bundle))
    );
  }
  return 0n;
}

/** Compiler CLI entry (`--call xa-air-rt-w1d-zc-dump-mir-cli -- <target> <-O1|-O2> <out.airdump>`) for `--ct-rt`. */
/** @caps (!io !fs-rw !try) */
export function xaAirRtW1dZcDumpMirCli(): unknown {
  const pr = xaAirRtW1dZcPrep(true);
  const td = nth(0n, pr);
  const o2P = nth(1n, pr);
  const outPath = nth(2n, pr);
  const lmod = nth(3n, pr);
  const lmap = nth(4n, pr);
  const cmod1 = nth(5n, pr);
  const vres = xaAirVerifyModOpts(lmod, true);
  const _vchk = (
    (nth(0n, vres) === null)
      ? (() => { throw new Error(("zc-dump verify: " + al_str(nth(1n, vres)))); })()
      : true
  );
  const dm = xaBeX64BuildDataMapLoop(xaAirModData(lmod), new Map());
  const lfuncs = xaAirModFuncs(lmod);
  const x64P = xaTgtX64P(td);
  const root = (al_truthy(x64P) ? xaBeX64MirDumpRoot() : xaBeA64MirDumpRoot());
  const mstr = (al_truthy(x64P) ? (al_truthy(o2P) ? "\"rt-zc-o2\"" : "\"rt-zc-o1\"") : (al_truthy(o2P) ? "\"rt-zc-a64-o2\"" : "\"rt-zc-a64-o1\""));
  const smir = (
    al_truthy(x64P)
      ? xaDumpAirMirFnsLoop(lfuncs, lmap, dm, cmod1, null, null, cons("(\n", null))
      : xaDumpAirA64FnsLoop(lfuncs, lmap, dm, cmod1, xaAirRaTargetA64(), new Map(), null, cons("(\n", null))
  );
  xaDumpAirA64Write(
    outPath,
    [xaCat5("(", root, " ", mstr, "\nnil\n"), xaAirPrintMod(lmod), "\n", smir, ")\n"]
  );
  return 0n;
}


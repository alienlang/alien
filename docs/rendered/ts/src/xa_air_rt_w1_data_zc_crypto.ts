// [Alien pure view (ts) | 18 fns, 0 structs | 3 effectful]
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
        [
          [sym("p"), sym("i64")],
          [sym("n"), sym("i64")],
          [sym("max_n"), sym("i64")],
          [sym("req_nonnull"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym(">"), sym("n"), sym("max_n")]],
          [sym("ret"), 1n]
        ],
        [
          sym("impl"),
          [
            sym("aarch64"),
            [
              sym("let"),
              [[sym("pn"), sym("i64"), [sym("and"), sym("p"), 72057594037927935n]]],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), sym("pn"), 0n],
                  [sym("or"), [sym("!="), sym("req_nonnull"), 0n], [sym(">"), sym("n"), 0n]]
                ],
                [sym("ret"), 1n]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym(">"), sym("n"), 0n],
                  [
                    sym("or"),
                    [sym("u<"), [sym("+"), sym("pn"), sym("n")], sym("pn")],
                    [sym("u>"), [sym("+"), sym("pn"), sym("n")], 72057594037927935n]
                  ]
                ],
                [sym("ret"), 1n]
              ]
            ]
          ],
          [
            sym("portable"),
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("p"), 0n],
                [sym("or"), [sym("!="), sym("req_nonnull"), 0n], [sym(">"), sym("n"), 0n]]
              ],
              [sym("ret"), 1n]
            ],
            [
              sym("if"),
              [sym("and"), [sym(">"), sym("n"), 0n], [sym("u<"), [sym("+"), sym("p"), sym("n")], sym("p")]],
              [sym("ret"), 1n]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("routine"),
        "rt_zc_overlaps",
        [
          [sym("a"), sym("i64")],
          [sym("alen"), sym("i64")],
          [sym("b"), sym("i64")],
          [sym("blen"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [
          sym("impl"),
          [
            sym("aarch64"),
            [
              sym("let"),
              [
                [sym("an"), sym("i64"), [sym("and"), sym("a"), 72057594037927935n]],
                [sym("bn"), sym("i64"), [sym("and"), sym("b"), 72057594037927935n]]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym(">"), sym("alen"), 0n],
                  [sym(">"), sym("blen"), 0n],
                  [sym("u<"), sym("an"), [sym("+"), sym("bn"), sym("blen")]],
                  [sym("u<"), sym("bn"), [sym("+"), sym("an"), sym("alen")]]
                ],
                [sym("ret"), 1n]
              ]
            ]
          ],
          [
            sym("portable"),
            [
              sym("if"),
              [
                sym("and"),
                [sym(">"), sym("alen"), 0n],
                [sym(">"), sym("blen"), 0n],
                [sym("u<"), sym("a"), [sym("+"), sym("b"), sym("blen")]],
                [sym("u<"), sym("b"), [sym("+"), sym("a"), sym("alen")]]
              ],
              [sym("ret"), 1n]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("routine"),
        "rt_zc_partial_overlaps",
        [
          [sym("a"), sym("i64")],
          [sym("alen"), sym("i64")],
          [sym("b"), sym("i64")],
          [sym("blen"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [
          sym("impl"),
          [
            sym("aarch64"),
            [
              sym("let"),
              [
                [sym("an"), sym("i64"), [sym("and"), sym("a"), 72057594037927935n]],
                [sym("bn"), sym("i64"), [sym("and"), sym("b"), 72057594037927935n]]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("an"), sym("bn")],
                  [sym(">"), sym("alen"), 0n],
                  [sym(">"), sym("blen"), 0n],
                  [sym("u<"), sym("an"), [sym("+"), sym("bn"), sym("blen")]],
                  [sym("u<"), sym("bn"), [sym("+"), sym("an"), sym("alen")]]
                ],
                [sym("ret"), 1n]
              ]
            ]
          ],
          [
            sym("portable"),
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("a"), sym("b")],
                [sym(">"), sym("alen"), 0n],
                [sym(">"), sym("blen"), 0n],
                [sym("u<"), sym("a"), [sym("+"), sym("b"), sym("blen")]],
                [sym("u<"), sym("b"), [sym("+"), sym("a"), sym("alen")]]
              ],
              [sym("ret"), 1n]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("routine"),
        "rt_zc_zero_bytes",
        [[sym("p"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline")],
        [sym("if"), [sym("<="), sym("n"), 0n], [sym("ret")]],
        [
          sym("impl"),
          [
            sym("aarch64"),
            [sym("if"), [sym("=="), [sym("and"), sym("p"), 72057594037927935n], 0n], [sym("ret")]]
          ],
          [sym("portable"), [sym("if"), [sym("=="), sym("p"), 0n], [sym("ret")]]]
        ],
        [
          sym("let"),
          [[sym("i"), sym("i64"), 0n]],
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
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("i"), 8n], sym("n")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("i")]], 0n, 0n],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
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
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("fence")]
      ]
    ],
    [xaAirRtW1dZcAeadCheckOne(null), xaAirRtW1dZcAeadCheckOne(true)]
  );
}

/** Borrowed-buffer zero-copy AES-128/256-GCM, ChaCha20-Poly1305, SHA-256, and HMAC-SHA256 kernels (zero GC/TC/alloc). */
// local
function xaAirRtW1dZcKernels(): unknown {
  return [
    [
      sym("routine"),
      "rt_zc_aes_gcm_seal_k",
      [[sym("args"), sym("ptr")], [sym("klen"), sym("i64")], [sym("nr"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [[sym("ctx"), sym("ptr"), [sym("alloca"), 112n]]],
        [
          sym("if"),
          [sym("!="), [sym("call"), "rt_zc_aead_check_seal", sym("args"), sym("klen"), sym("ctx")], 0n],
          [sym("ret"), -1n]
        ],
        [
          sym("let"),
          [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 40n]]],
          [sym("store"), sym("i64"), sym("ctx"), 64n, 0n],
          [sym("store"), sym("i64"), sym("ctx"), 80n, 12n],
          [sym("store"), sym("i64"), sym("ctx"), 88n, 0n],
          [sym("store"), sym("i64"), sym("ctx"), 96n, 0n],
          [sym("store"), sym("i64"), sym("ctx"), 104n, 0n],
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
    [
      sym("routine"),
      "rt_zc_aes_gcm_open_k",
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
          [sym("store"), sym("i64"), sym("ctx"), 64n, 1n],
          [sym("store"), sym("i64"), sym("ctx"), 72n, sym("fl")],
          [sym("store"), sym("i64"), sym("ctx"), 80n, 12n],
          [sym("store"), sym("i64"), sym("ctx"), 88n, 0n],
          [sym("store"), sym("i64"), sym("ctx"), 96n, 0n],
          [sym("store"), sym("i64"), sym("ctx"), 104n, 0n],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("fl"), 2n], 0n],
            [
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
            ],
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
    ],
    [
      sym("routine"),
      "rt_zc_aes128_gcm_seal_ctx",
      [[sym("args"), sym("ptr")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("tailcall"), "rt_zc_aes_gcm_seal_k", sym("args"), 16n, 10n]
    ],
    [
      sym("routine"),
      "rt_zc_aes128_gcm_open_ctx",
      [[sym("args"), sym("ptr")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("tailcall"), "rt_zc_aes_gcm_open_k", sym("args"), 16n, 10n]
    ],
    [
      sym("routine"),
      "rt_zc_aes256_gcm_seal_ctx",
      [[sym("args"), sym("ptr")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("tailcall"), "rt_zc_aes_gcm_seal_k", sym("args"), 32n, 14n]
    ],
    [
      sym("routine"),
      "rt_zc_aes256_gcm_open_ctx",
      [[sym("args"), sym("ptr")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("tailcall"), "rt_zc_aes_gcm_open_k", sym("args"), 32n, 14n]
    ],
    [
      sym("routine"),
      "rt_zc_cc_aead_hw",
      [[sym("ctx"), sym("ptr")], [sym("isdec"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("store"), sym("i64"), sym("ctx"), 64n, sym("isdec")],
      [sym("store"), sym("i64"), sym("ctx"), 72n, 0n],
      [
        sym("let"),
        [
          [sym("fl"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 80n]],
          [sym("ilen"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 40n]],
          [sym("rc"), sym("i64"), -1n]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), [sym("and"), sym("fl"), 16n], 0n], [sym(">"), sym("ilen"), 512n]],
          [sym("set!"), sym("rc"), [sym("call"), "rt_aead_chacha20_avx512", [sym("ptr->i64"), sym("ctx")]]]
        ],
        [
          sym("if"),
          [sym("<"), sym("rc"), 0n],
          [sym("set!"), sym("rc"), [sym("call"), "rt_aead_chacha20_avx2", [sym("ptr->i64"), sym("ctx")]]]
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
          [sym("kp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 0n]],
          [sym("np"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 8n]],
          [sym("dp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 48n]]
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
      [[sym("ctx"), sym("ptr")], [sym("slen"), sym("i64")], [sym("dp"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline")],
      [
        sym("let"),
        [
          [sym("otk"), sym("ptr"), [sym("alloca"), 64n]],
          [sym("ctag"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("kp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 0n]],
          [sym("np"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 8n]],
          [sym("sp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 32n]]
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
          sym("let*"),
          [
            [
              sym("ok"),
              sym("i64"),
              [
                sym("call"),
                "rt_w1d_aead_tag_eq",
                [sym("ptr->i64"), sym("ctag")],
                [sym("load"), sym("i64"), sym("ctx"), 56n]
              ]
            ],
            [sym("mask"), sym("i64"), [sym("-"), 0n, sym("ok")]]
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
              sym("mask")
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
          sym("if"),
          [sym("!="), [sym("call"), "rt_zc_aead_check_seal", sym("args"), 32n, sym("ctx")], 0n],
          [sym("ret"), -1n]
        ],
        [
          sym("let"),
          [
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 40n]],
            [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]]
          ],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("fl"), 68n], 0n],
            [
              sym("progn"),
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
            ]
          ],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("call"), "rt_zc_cc_seal_sw_inner", sym("ctx"), sym("slen")]]],
            [sym("call-void"), "rt_w1d_aes_scrub_stack"],
            [sym("ret"), sym("rc")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_zc_chacha20_poly1305_open_ctx",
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
            [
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
          ],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("call"), "rt_zc_cc_open_sw_inner", sym("ctx"), sym("slen"), sym("dp")]]],
            [sym("call-void"), "rt_w1d_aes_scrub_stack"],
            [sym("ret"), sym("rc")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_zc_sha256_raw",
      [
        [sym("mp"), sym("i64")],
        [sym("mlen"), sym("i64")],
        [sym("op"), sym("i64")],
        [sym("ocap"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("mp"), sym("mlen"), 1073741824n, 0n], 0n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("op"), sym("ocap"), 1073741824n, 1n], 0n],
          [sym("<"), sym("ocap"), 32n],
          [sym("!="), [sym("call"), "rt_zc_partial_overlaps", sym("op"), 32n, sym("mp"), sym("mlen")], 0n]
        ],
        [sym("ret"), -1n]
      ],
      [sym("call-void"), "rt_sha256_raw", sym("mp"), sym("mlen"), sym("op")],
      [sym("ret"), 32n]
    ],
    [
      sym("routine"),
      "rt_zc_hmac_sha256_raw",
      [
        [sym("kp"), sym("i64")],
        [sym("klen"), sym("i64")],
        [sym("mp"), sym("i64")],
        [sym("mlen"), sym("i64")],
        [sym("op"), sym("i64")],
        [sym("ocap"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("kp"), sym("klen"), 1073741824n, 0n], 0n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("mp"), sym("mlen"), 1073741824n, 0n], 0n],
          [sym("!="), [sym("call"), "rt_zc_span_bad", sym("op"), sym("ocap"), 1073741824n, 1n], 0n],
          [sym("<"), sym("ocap"), 32n],
          [sym("!="), [sym("call"), "rt_zc_partial_overlaps", sym("op"), 32n, sym("mp"), sym("mlen")], 0n],
          [sym("!="), [sym("call"), "rt_zc_overlaps", sym("op"), 32n, sym("kp"), sym("klen")], 0n]
        ],
        [sym("ret"), -1n]
      ],
      [sym("call-void"), "rt_hmac_sha256_raw", sym("kp"), sym("klen"), sym("mp"), sym("mlen"), sym("op")],
      [sym("ret"), 32n]
    ]
  ];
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
      [
        [sym("kp"), sym("i64")],
        [sym("np"), sym("i64")],
        [sym("ctr"), sym("i64")],
        [sym("outp"), sym("i64")],
        [sym("fl"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("fl"), 102n], 0n],
        [
          sym("let"),
          [[sym("ctx"), sym("ptr"), [sym("alloca"), 40n]]],
          [sym("store"), sym("i64"), sym("ctx"), 0n, sym("kp")],
          [sym("store"), sym("i64"), sym("ctx"), 8n, sym("np")],
          [sym("store"), sym("i64"), sym("ctx"), 16n, sym("ctr")],
          [sym("store"), sym("i64"), sym("ctx"), 24n, sym("outp")],
          [sym("store"), sym("i64"), sym("ctx"), 32n, sym("fl")],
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
      [sym("if"), [sym("=="), [sym("ptr->i64"), sym("args")], 0n], [sym("ret"), -1n]],
      [
        sym("let*"),
        [
          [sym("kp"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 0n]],
          [sym("klen"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 8n]],
          [sym("ctr"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 16n]],
          [sym("np"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 24n]],
          [sym("nlen"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 32n]],
          [sym("op"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 40n]],
          [sym("ocap"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 48n]]
        ],
        [
          sym("if"),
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
          [sym("ret"), -1n]
        ],
        [
          sym("let"),
          [[sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("fl"), 102n], 0n],
            [
              sym("let"),
              [[sym("ctx"), sym("ptr"), [sym("alloca"), 40n]]],
              [sym("store"), sym("i64"), sym("ctx"), 0n, sym("kp")],
              [sym("store"), sym("i64"), sym("ctx"), 8n, sym("np")],
              [sym("store"), sym("i64"), sym("ctx"), 16n, sym("ctr")],
              [sym("store"), sym("i64"), sym("ctx"), 24n, sym("op")],
              [sym("store"), sym("i64"), sym("ctx"), 32n, sym("fl")],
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
      [
        [sym("kp"), sym("i64")],
        [sym("klen"), sym("i64")],
        [sym("sp"), sym("i64")],
        [sym("slen"), sym("i64")],
        [sym("mp"), sym("i64")],
        [sym("mcap"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("if"),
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
        [sym("ret"), -1n]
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
          sym("if"),
          [sym("!="), [sym("and"), sym("fl"), 102n], 0n],
          [
            sym("let"),
            [[sym("ctx"), sym("ptr"), [sym("alloca"), 40n]]],
            [sym("store"), sym("i64"), sym("ctx"), 0n, sym("kp")],
            [sym("store"), sym("i64"), sym("ctx"), 8n, [sym("+"), sym("sp"), 4n]],
            [sym("store"), sym("i64"), sym("ctx"), 16n, sym("ctr")],
            [sym("store"), sym("i64"), sym("ctx"), 24n, [sym("ptr->i64"), sym("blk")]],
            [sym("store"), sym("i64"), sym("ctx"), 32n, sym("fl")],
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
      [sym("if"), [sym("=="), [sym("ptr->i64"), sym("args")], 0n], [sym("ret"), -1n]],
      [
        sym("let*"),
        [
          [sym("kp"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 0n]],
          [sym("klen"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 8n]],
          [sym("ctr"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 16n]],
          [sym("np"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 24n]],
          [sym("nlen"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 32n]],
          [sym("sp"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 40n]],
          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 48n]],
          [sym("dp"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 56n]],
          [sym("dcap"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 64n]]
        ],
        [
          sym("if"),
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
          [sym("ret"), -1n]
        ],
        [sym("if"), [sym("=="), sym("slen"), 0n], [sym("ret"), 0n]],
        [
          sym("if"),
          [
            sym(">"),
            [sym("+"), sym("ctr"), [sym("+"), [sym("shr"), [sym("-"), sym("slen"), 1n], 6n], 1n]],
            4294967296n
          ],
          [sym("ret"), -1n]
        ],
        [
          sym("if"),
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
          [sym("ret"), -1n]
        ],
        [
          sym("let"),
          [[sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("fl"), 102n], 0n],
            [
              sym("let"),
              [[sym("ctx"), sym("ptr"), [sym("alloca"), 56n]]],
              [sym("store"), sym("i64"), sym("ctx"), 0n, sym("kp")],
              [sym("store"), sym("i64"), sym("ctx"), 8n, sym("np")],
              [sym("store"), sym("i64"), sym("ctx"), 16n, sym("ctr")],
              [sym("store"), sym("i64"), sym("ctx"), 24n, sym("sp")],
              [sym("store"), sym("i64"), sym("ctx"), 32n, sym("slen")],
              [sym("store"), sym("i64"), sym("ctx"), 40n, sym("dp")],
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

/** Boxed `!ffi` fallback helpers and all 11 zero-copy wrappers (Tier-1 sandbox enforcement + Wasm32 [4096, top] bounds). */
// local
function xaAirRtW1dZcFfiWrappers(): unknown {
  return xaAppendFast(
    [
      [
        sym("routine"),
        "rt_ffi_zc_wasm_span_ok",
        [[sym("p"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("wasm32"),
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("n"), 0n], [sym(">"), sym("n"), 1073741824n]],
              [sym("ret"), 0n]
            ],
            [
              sym("let"),
              [[sym("top"), sym("i64"), [sym("shl"), [sym("call"), "rt_wasm_memory_size"], 16n]]],
              [
                sym("if"),
                [sym("=="), sym("n"), 0n],
                [
                  sym("ret"),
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
                ]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("u<"), sym("p"), 4096n],
                  [sym("u>"), sym("p"), sym("top")],
                  [sym("u>"), sym("n"), [sym("-"), sym("top"), sym("p")]]
                ],
                [sym("ret"), 0n]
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
        [
          [sym("args"), sym("i64")],
          [sym("off"), sym("i64")],
          [sym("pv"), sym("val")],
          [sym("nv"), sym("val")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let*"),
          [
            [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
            [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("args")], sym("off"), sym("p")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("args")], [sym("+"), sym("off"), 8n], sym("n")],
          [sym("tailcall"), "rt_ffi_zc_wasm_span_ok", sym("p"), sym("n")]
        ]
      ],
      [
        sym("routine"),
        "rt_ffi_zc_sha256",
        [[sym("mp"), sym("val")], [sym("ml"), sym("val")], [sym("op"), sym("val")], [sym("oc"), sym("val")]],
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
            [sym("m"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("mp")]],
            [sym("mn"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("ml")]],
            [sym("o"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("op")]],
            [sym("on"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("oc")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("m"), sym("mn")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("o"), sym("on")], 0n]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), -1n, 3n]]]
          ],
          [
            sym("ret"),
            [
              sym("fix-word"),
              [sym("shl"), [sym("call"), "rt_zc_sha256_raw", sym("m"), sym("mn"), sym("o"), sym("on")], 3n]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_ffi_zc_hmac_sha256",
        [
          [sym("kp"), sym("val")],
          [sym("kl"), sym("val")],
          [sym("mp"), sym("val")],
          [sym("ml"), sym("val")],
          [sym("op"), sym("val")],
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
            [sym("k"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("kp")]],
            [sym("kn"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("kl")]],
            [sym("m"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("mp")]],
            [sym("mn"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("ml")]],
            [sym("o"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("op")]],
            [sym("on"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("oc")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("k"), sym("kn")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("m"), sym("mn")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("o"), sym("on")], 0n]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), -1n, 3n]]]
          ],
          [
            sym("ret"),
            [
              sym("fix-word"),
              [
                sym("shl"),
                [
                  sym("call"),
                  "rt_zc_hmac_sha256_raw",
                  sym("k"),
                  sym("kn"),
                  sym("m"),
                  sym("mn"),
                  sym("o"),
                  sym("on")
                ],
                3n
              ]
            ]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_ffi_zc_chacha20_hp_mask",
        [
          [sym("kp"), sym("val")],
          [sym("kl"), sym("val")],
          [sym("sp"), sym("val")],
          [sym("sl"), sym("val")],
          [sym("mp"), sym("val")],
          [sym("mc"), sym("val")]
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
            [sym("k"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("kp")]],
            [sym("kn"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("kl")]],
            [sym("s"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("sp")]],
            [sym("sn"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("sl")]],
            [sym("m"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("mp")]],
            [sym("mn"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("mc")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("k"), sym("kn")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("s"), sym("sn")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("m"), sym("mn")], 0n]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), -1n, 3n]]]
          ],
          [
            sym("ret"),
            [
              sym("fix-word"),
              [
                sym("shl"),
                [
                  sym("call"),
                  "rt_zc_chacha20_hp_mask_raw",
                  sym("k"),
                  sym("kn"),
                  sym("s"),
                  sym("sn"),
                  sym("m"),
                  sym("mn")
                ],
                3n
              ]
            ]
          ]
        ]
      ]
    ],
    [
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
            [sym("args"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 56n]]],
            [sym("ctr"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("ctrv")]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("args")], 16n, sym("ctr")],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 0n, sym("kp"), sym("kl")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 24n, sym("np"), sym("nl")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 40n, sym("op"), sym("oc")], 0n]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), -1n, 3n]]]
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
            [sym("args"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 72n]]],
            [sym("ctr"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("ctrv")]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("args")], 16n, sym("ctr")],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 0n, sym("kp"), sym("kl")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 24n, sym("np"), sym("nl")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 40n, sym("sp"), sym("sl")], 0n],
              [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 56n, sym("dp"), sym("dc")], 0n]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), -1n, 3n]]]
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
      xaAirRtW1dZcFfiAeadOne([sym("routine"), "rt_ffi_zc_aes256_gcm_seal"], "rt_zc_aes256_gcm_seal_ctx", null),
      xaAirRtW1dZcFfiAeadOne([sym("routine"), "rt_ffi_zc_aes256_gcm_open"], "rt_zc_aes256_gcm_open_ctx", true),
      xaAirRtW1dZcFfiAeadOne([sym("routine"), "rt_ffi_zc_chacha20_poly1305_seal"], "rt_zc_chacha20_poly1305_seal_ctx", null),
      xaAirRtW1dZcFfiAeadOne([sym("routine"), "rt_ffi_zc_chacha20_poly1305_open"], "rt_zc_chacha20_poly1305_open_ctx", true)
    ]
  );
}

/** Exported Wave 1 Data zero-copy borrowed-buffer crypto and lazy HW probe routines. */
export function xaAirRtW1dZcCryptoRoutines(): unknown {
  return xaAirRtW1dConcat(
    [
      xaAirRtW1dZcHwProbes(),
      xaAirRtW1dZcHelpers(),
      xaAirRtW1dZcKernels(),
      xaAirRtW1dZcCcBuiltins(),
      xaAirRtW1dZcCcStreamKernels(),
      xaAirRtW1dZcFfiWrappers()
    ]
  );
}

/** Runtime symbols rooted and exported by the zero-copy crypto verification `.o` / MIR dump CLIs. */
// local
function xaAirRtW1dZcTestRoots(): unknown {
  return [
    "rt_zc_aes128_gcm_seal_ctx",
    "rt_zc_aes128_gcm_open_ctx",
    "rt_zc_aes256_gcm_seal_ctx",
    "rt_zc_aes256_gcm_open_ctx",
    "rt_zc_chacha20_poly1305_seal_ctx",
    "rt_zc_chacha20_poly1305_open_ctx",
    "rt_zc_sha256_raw",
    "rt_zc_hmac_sha256_raw",
    "rt_zc_chacha20_block_raw",
    "rt_zc_chacha20_hp_mask_raw",
    "rt_zc_chacha20_xor_raw",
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
          "rt_aead_aes128_gcm_hw",
          "rt_aead_aes256_gcm_hw",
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


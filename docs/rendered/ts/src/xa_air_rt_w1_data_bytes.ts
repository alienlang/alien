// [Alien pure view (ts) | 36 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/**
 * Statement setting dst to the f64 total of one row's two 8-lane f32 accumulators (lanes 0..7 and 8..15) in the
 * canonical order (x86-64 form), emitting `vzeroupper` before 128-bit SSE `vadd`/`fadd` to avoid AVX-SSE stalls.
 */
export function xaAirRtW1dF32RedX64(lo: unknown, hi: unknown, dst: unknown): unknown {
  return [
    sym("let*"),
    [
      [sym("sv"), [sym("vec"), sym("f32"), 8n], [sym("vadd"), lo, hi]],
      [
        sym("wv"),
        [sym("vec"), sym("f64"), 4n],
        [
          sym("vadd"),
          [
            sym("vwiden"),
            [sym("vec"), sym("f64"), 4n],
            [sym("vget"), [sym("vec"), sym("f32"), 4n], sym("sv"), 0n]
          ],
          [
            sym("vwiden"),
            [sym("vec"), sym("f64"), 4n],
            [sym("vget"), [sym("vec"), sym("f32"), 4n], sym("sv"), 1n]
          ]
        ]
      ],
      [
        sym("lo2"),
        [sym("vec"), sym("f64"), 2n],
        [sym("vget"), [sym("vec"), sym("f64"), 2n], sym("wv"), 0n]
      ],
      [
        sym("hi2"),
        [sym("vec"), sym("f64"), 2n],
        [sym("vget"), [sym("vec"), sym("f64"), 2n], sym("wv"), 1n]
      ]
    ],
    [sym("vzeroupper")],
    [
      sym("let"),
      [[sym("hv"), [sym("vec"), sym("f64"), 2n], [sym("vadd"), sym("lo2"), sym("hi2")]]],
      [
        sym("set!"),
        dst,
        [sym("fadd"), [sym("vget"), sym("f64"), sym("hv"), 0n], [sym("vget"), sym("f64"), sym("hv"), 1n]]
      ]
    ]
  ];
}

/** Numeric AIR routine/sub-form templates for w1_data_bytes (part 1). */
// local
function xaAirRtW1dBntmpl1(): unknown {
  return [
    [
      0n,
      [sym("__nm__"), sym("__sz__"), sym("__body__")],
      [
        sym("routine"),
        sym("__nm__"),
        [[sym("s"), sym("val")], [sym("off"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("$x9"),
          [sym("ws"), [sym("val->i64"), sym("s")], sym("wo"), [sym("val->i64"), sym("off")]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
            [sym("tailcall"), "rt_w1d_err_not_str_val"]
          ],
          [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
          [
            sym("$x9"),
            [
              sym("o"),
              [sym("sar"), sym("wo"), 3n],
              sym("slen"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("o"), 0n], [sym(">"), sym("o"), [sym("-"), sym("slen"), sym("__sz__")]]],
              [sym("tailcall"), "rt_prim_oob_val"]
            ],
            sym("__body__")
          ]
        ]
      ]
    ],
    [
      1n,
      [sym("__nm__"), sym("__sz__"), sym("__a__"), sym("__b__"), sym("__body__")],
      [
        sym("routine"),
        sym("__nm__"),
        [[sym("x"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let*"),
          [
            [
              sym("$x2"),
              sym("w"),
              [sym("val->i64"), sym("x")],
              sym("v"),
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("w"), 7n], 0n],
                [sym("sar"), sym("w"), 3n],
                [sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
              ],
              sym("p"),
              [sym("call"), "rt_alloc", sym("__sz__")]
            ],
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
          ],
          [sym("$x3"), sym("pp"), 0n, sym("__a__"), 8n, sym("__b__")],
          [-70n, sym("__body__")],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 2n]]]
        ]
      ]
    ],
    [
      2n,
      [sym("__nm__"), sym("__sz__"), sym("__fn__"), sym("__a__"), sym("__b__"), sym("__body__")],
      [
        sym("routine"),
        sym("__nm__"),
        [[sym("x"), sym("val")]],
        sym("val"),
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
          [sym("$x16"), [sym("!="), [sym("and"), sym("w"), 7n], 0n], sym("__fn__"), sym("x")],
          [
            sym("$x8"),
            [
              sym("cur"),
              [sym("hp-get")],
              sym("lim"),
              [sym("hl-get")],
              sym("nxt"),
              [sym("+"), sym("cur"), sym("__sz__")]
            ],
            [
              sym("$x16"),
              [sym("or"), [sym("u<"), sym("nxt"), sym("cur")], [sym("u>"), sym("nxt"), sym("lim")]],
              sym("__fn__"),
              sym("x")
            ],
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
              [sym("$x3"), sym("pp"), 0n, sym("__a__"), 8n, sym("__b__")],
              [-70n, sym("__body__")],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
            ]
          ]
        ]
      ]
    ],
    [
      3n,
      [sym("__nm__"), sym("__w__")],
      [
        sym("routine"),
        sym("__nm__"),
        [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
        sym("val"),
        [sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), sym("__w__"), 0n]
      ]
    ],
    [
      4n,
      [sym("__nm__"), sym("__w__")],
      [
        sym("routine"),
        sym("__nm__"),
        [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
        sym("val"),
        [sym("tailcall"), "rt_w1d_strbuf_push_word_fbip", sym("sb"), sym("x"), sym("__w__")]
      ]
    ],
    [
      5n,
      [sym("__nm__"), sym("__p1__"), sym("__body__")],
      [
        sym("routine"),
        sym("__nm__"),
        [[sym("sb"), sym("val")], [sym("__p1__"), sym("val")]],
        sym("val"),
        sym("__body__")
      ]
    ],
    [
      6n,
      [sym("__nm__"), sym("__a__")],
      [
        sym("routine"),
        sym("__nm__"),
        [[sym("s"), sym("val")]],
        sym("val"),
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("val->i64"), sym("s")], 7n], 2n],
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [sym("tailcall"), "rt_w1d_ascii_case", sym("s"), sym("__a__")]
      ]
    ],
    [
      7n,
      [sym("__nm__"), sym("__mode__")],
      [
        sym("routine"),
        sym("__nm__"),
        [
          [sym("s"), sym("val")],
          [sym("start"), sym("val")],
          [sym("end"), sym("val")],
          [sym("seed"), sym("val")]
        ],
        sym("val"),
        [
          sym("tailcall"),
          "rt_w1d_xxh_entry",
          sym("s"),
          sym("start"),
          sym("end"),
          sym("seed"),
          sym("__mode__")
        ]
      ]
    ],
    [
      8n,
      [sym("__nm__"), sym("__sub__"), sym("__sh__"), sym("__max__")],
      [
        sym("routine"),
        sym("__nm__"),
        [[sym("src"), sym("val")], [sym("boff_v"), sym("val")], [sym("cnt_v"), sym("val")]],
        sym("val"),
        [
          sym("tailcall"),
          "rt_w1d_bytes_to_pvec",
          sym("src"),
          sym("boff_v"),
          sym("cnt_v"),
          sym("__sub__"),
          sym("__sh__"),
          sym("__max__")
        ]
      ]
    ],
    [
      9n,
      [sym("__nm__"), sym("__mode__"), sym("__body__")],
      [
        sym("routine"),
        sym("__nm__"),
        [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("end"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("$x9"),
          [
            sym("ws"),
            [sym("val->i64"), sym("s")],
            sym("a"),
            [sym("val->i64"), sym("start")],
            sym("b"),
            [sym("val->i64"), sym("end")]
          ],
          [
            sym("$x16"),
            [
              sym("or"),
              [
                sym("!="),
                [sym("and"), [sym("or"), [sym("xor"), sym("ws"), 2n], [sym("or"), sym("a"), sym("b")]], 7n],
                0n
              ],
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
            ],
            "rt_w1d_bounded_scan",
            sym("s"),
            sym("start"),
            sym("end"),
            sym("__mode__"),
            0n
          ],
          [
            sym("$x8"),
            [
              sym("n"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n],
              sym("lo"),
              [sym("sar"), sym("a"), 3n],
              sym("hi"),
              [sym("sar"), sym("b"), 3n]
            ],
            [
              sym("if"),
              [sym("or"), [sym("u>"), sym("hi"), sym("n")], [sym("u>"), sym("lo"), sym("hi")]],
              [
                sym("progn"),
                [sym("if"), [sym("<"), sym("hi"), 0n], [sym("set!"), sym("hi"), 0n]],
                [sym("if"), [sym(">"), sym("hi"), sym("n")], [sym("set!"), sym("hi"), sym("n")]],
                [sym("if"), [sym("<"), sym("lo"), 0n], [sym("set!"), sym("lo"), 0n]],
                [sym("if"), [sym(">"), sym("lo"), sym("hi")], [sym("set!"), sym("lo"), sym("hi")]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("lo"), sym("hi")],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3n]]]
            ],
            [-70n, sym("__body__")]
          ]
        ]
      ]
    ],
    [
      10n,
      [sym("__nm__"), sym("__params__"), sym("__avx__"), sym("__a__"), sym("__b__")],
      [
        sym("routine"),
        sym("__nm__"),
        sym("__params__"),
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
                sym("!="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                0n
              ],
              sym("__avx__")
            ]
          ],
          [sym("aarch64"), sym("__avx__")]
        ],
        [
          sym("$x9"),
          [sym("bi"), 0n, sym("nb8"), [sym("and"), sym("nb"), -8n]],
          [
            sym("while"),
            [sym("<"), sym("bi"), sym("nb8")],
            [
              sym("$x9"),
              [sym("mw"), [sym("$x6"), [sym("+"), [sym("ptr->i64"), sym("mp")], sym("bi")], 0n]],
              [
                sym("$x13"),
                sym("mw"),
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), [sym("ptr->i64"), sym("dp")], sym("bi")]],
                  0n,
                  0n
                ],
                [
                  sym("$x9"),
                  [sym("base"), [sym("+"), sym("lo"), [sym("shl"), sym("bi"), 3n]], sym("ow"), 0n],
                  [
                    sym("while"),
                    [sym("!="), sym("mw"), 0n],
                    [
                      sym("$x8"),
                      [sym("tz"), [sym("ctz"), sym("mw")], sym("idx"), [sym("+"), sym("base"), sym("tz")]],
                      [sym("if"), [sym("u>="), sym("idx"), sym("vn")], [sym("tailcall"), "rt_prim_oob"]],
                      sym("__a__"),
                      [sym("set!"), sym("mw"), [sym("and"), sym("mw"), [sym("-"), sym("mw"), 1n]]]
                    ]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), [sym("ptr->i64"), sym("dp")], sym("bi")]],
                    0n,
                    sym("ow")
                  ]
                ]
              ]
            ],
            [sym("$x23"), sym("bi"), 8n]
          ],
          [38n, sym("__b__")]
        ]
      ]
    ]
  ];
}

/** Numeric AIR routine/sub-form templates for w1_data_bytes (part 2). */
// local
function xaAirRtW1dBntmpl2(): unknown {
  return [
    [
      11n,
      [sym("__nm__"), sym("__c0__"), sym("__c1__"), sym("__c2__"), sym("__a__"), sym("__sc__")],
      [
        sym("routine"),
        sym("__nm__"),
        [
          [sym("vp"), sym("ptr")],
          [sym("mp"), sym("ptr")],
          [sym("dp"), sym("ptr")],
          [sym("lo"), sym("i64")],
          [sym("vn"), sym("i64")],
          [sym("nb"), sym("i64")],
          [sym("th"), sym("f64")]
        ],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard")],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              37n,
              [[sym("vth"), [sym("vec"), sym("f64"), 4n], [sym("vbcast"), [sym("vec"), sym("f64"), 4n], sym("th")]]],
              [
                [sym("m0"), sym("i64"), [sym("vmask"), sym("__c0__")]],
                [sym("m1"), sym("i64"), [sym("vmask"), sym("__c1__")]]
              ],
              [
                sym("set!"),
                sym("ob"),
                [
                  sym("$x20"),
                  sym("ob"),
                  [
                    sym("select"),
                    [sym("__sc__"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8n, 0n], sym("th")],
                    1n,
                    0n
                  ],
                  sym("tz")
                ]
              ]
            ]
          ],
          [
            sym("aarch64"),
            [
              36n,
              [[sym("vth"), [sym("vec"), sym("f64"), 2n], [sym("vbcast"), [sym("vec"), sym("f64"), 2n], sym("th")]]],
              [
                [sym("m0"), sym("i64"), [sym("vmask"), sym("__c0__")]],
                [sym("m1"), sym("i64"), [sym("vmask"), sym("__c1__")]],
                [sym("m2"), sym("i64"), [sym("vmask"), sym("__c2__")]],
                [sym("m3"), sym("i64"), [sym("vmask"), sym("__a__")]]
              ],
              [
                sym("set!"),
                sym("ob"),
                [
                  sym("$x20"),
                  sym("ob"),
                  [
                    sym("select"),
                    [sym("__sc__"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8n, 0n], sym("th")],
                    1n,
                    0n
                  ],
                  sym("tz")
                ]
              ]
            ]
          ],
          [sym("portable"), [sym("ret")]]
        ]
      ]
    ],
    [
      12n,
      [sym("__nm__"), sym("__params__"), sym("__a__"), sym("__b__"), sym("__st__")],
      [
        sym("routine"),
        sym("__nm__"),
        sym("__params__"),
        sym("->"),
        [sym("val")],
        [
          sym("if"),
          [
            sym("=="),
            [
              sym("call"),
              "rt_w1d_f32_dots_chk",
              sym("q"),
              sym("fl"),
              sym("dim_v"),
              sym("rs_v"),
              sym("cnt_v"),
              sym("out")
            ],
            0n
          ],
          [sym("ret"), [null]]
        ],
        [sym("$x13"), sym("__a__"), [sym("ret"), [null]]],
        [
          sym("$x8"),
          [
            sym("n"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]], 3n],
            sym("cnt"),
            [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3n],
            sym("totb"),
            [sym("+"), 16n, [sym("shl"), sym("n"), 3n]],
            sym("p"),
            [sym("call"), "rt_alloc", sym("totb")]
          ],
          [
            sym("$x3"),
            [sym("i64->ptr"), sym("p")],
            0n,
            [sym("or"), [sym("shl"), sym("totb"), 8n], 56n],
            8n,
            sym("n")
          ],
          [
            sym("if"),
            [sym("<"), sym("cnt"), sym("n")],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), [sym("+"), sym("p"), 16n], [sym("shl"), sym("cnt"), 3n]]],
              [
                sym("i64->ptr"),
                [sym("+"), [sym("+"), [sym("val->i64"), sym("out")], 11n], [sym("shl"), sym("cnt"), 3n]]
              ],
              [sym("shl"), [sym("-"), sym("n"), sym("cnt")], 3n]
            ]
          ],
          [
            sym("call-void"),
            "rt_w1d_f32_dots",
            [sym("+"), [sym("val->i64"), sym("q")], 11n],
            [sym("+"), [sym("val->i64"), sym("fl")], 11n],
            [sym("sar"), [sym("val->i64"), sym("dim_v")], 3n],
            [sym("sar"), [sym("val->i64"), sym("rs_v")], 3n],
            sym("__b__"),
            sym("__st__"),
            sym("cnt"),
            [sym("+"), sym("p"), 16n]
          ],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
        ]
      ]
    ],
    [
      13n,
      [sym("__nm__"), sym("__params__"), sym("__a__"), sym("__b__"), sym("__st__"), sym("__fn__")],
      [
        sym("routine"),
        sym("__nm__"),
        sym("__params__"),
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [[sym("wo"), sym("i64"), [sym("val->i64"), sym("out")]]],
          [sym("if"), [sym("=="), [sym("call"), "rt_w1d_f64v_inplace", sym("out")], 0n], sym("__fn__")],
          [
            sym("if"),
            [
              sym("=="),
              [
                sym("call"),
                "rt_w1d_f32_dots_chk",
                sym("q"),
                sym("fl"),
                sym("dim_v"),
                sym("rs_v"),
                sym("cnt_v"),
                sym("out")
              ],
              0n
            ],
            [sym("ret"), [null]]
          ],
          [sym("$x13"), sym("__a__"), [sym("ret"), [null]]],
          [
            sym("call-void"),
            "rt_w1d_f32_dots",
            [sym("+"), [sym("val->i64"), sym("q")], 11n],
            [sym("+"), [sym("val->i64"), sym("fl")], 11n],
            [sym("sar"), [sym("val->i64"), sym("dim_v")], 3n],
            [sym("sar"), [sym("val->i64"), sym("rs_v")], 3n],
            sym("__b__"),
            sym("__st__"),
            [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3n],
            [sym("+"), sym("wo"), 11n]
          ],
          [sym("ret"), sym("out")]
        ]
      ]
    ],
    [
      14n,
      [sym("__nm__"), sym("__a__"), sym("__b__"), sym("__c0__"), sym("__body__")],
      [
        sym("routine"),
        sym("__nm__"),
        [[sym("s"), sym("val")], [sym("start"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("$x9"),
          [sym("ws"), [sym("val->i64"), sym("s")], sym("wstart"), [sym("val->i64"), sym("start")]],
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
            sym("$x9"),
            [
              sym("pos"),
              [sym("sar"), sym("wstart"), 3n],
              sym("slen"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ],
            [sym("if"), [sym("<"), sym("pos"), 0n], [sym("set!"), sym("pos"), 0n]],
            [
              sym("$x11"),
              [sym(">="), sym("pos"), sym("slen")],
              sym("__a__"),
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
            ],
            [
              sym("let"),
              sym("__b__"),
              [25n, sym("__c0__"), [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]],
              [-70n, sym("__body__")]
            ]
          ]
        ]
      ]
    ],
    [
      17n,
      [sym("__nm__"), sym("__body__")],
      [
        sym("routine"),
        sym("__nm__"),
        [[sym("sb"), sym("val")]],
        sym("val"),
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]]],
          [sym("$x16"), [sym("!="), [sym("and"), sym("w"), 7n], 5n], "rt_w1d_strbuf_err", sym("sb")],
          [-70n, sym("__body__")]
        ]
      ]
    ],
    [
      20n,
      [sym("__n__")],
      [
        sym("if"),
        [sym(">="), sym("__n__"), 16n],
        [
          sym("progn"),
          [
            sym("vstore"),
            [sym("vec"), sym("i8"), 16n],
            sym("dst"),
            0n,
            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("src"), 0n]
          ],
          [
            sym("vstore"),
            [sym("vec"), sym("i8"), 16n],
            sym("dst"),
            [sym("-"), sym("__n__"), 16n],
            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("src"), [sym("-"), sym("__n__"), 16n]]
          ]
        ],
        [21n, sym("__n__")]
      ]
    ],
    [
      21n,
      [sym("__n__")],
      [
        sym("if"),
        [sym(">="), sym("__n__"), 8n],
        [
          sym("progn"),
          [
            sym("$x3"),
            sym("dst"),
            0n,
            [sym("load"), sym("i64"), sym("src"), 0n],
            [sym("-"), sym("__n__"), 8n],
            [sym("load"), sym("i64"), sym("src"), [sym("-"), sym("__n__"), 8n]]
          ]
        ],
        [
          sym("if"),
          [sym(">="), sym("__n__"), 4n],
          [
            sym("progn"),
            [sym("store"), sym("i32"), sym("dst"), 0n, [sym("load"), sym("i32"), sym("src"), 0n]],
            [
              sym("store"),
              sym("i32"),
              sym("dst"),
              [sym("-"), sym("__n__"), 4n],
              [sym("load"), sym("i32"), sym("src"), [sym("-"), sym("__n__"), 4n]]
            ]
          ],
          [
            sym("if"),
            [sym(">="), sym("__n__"), 2n],
            [
              sym("progn"),
              [sym("store"), sym("i16"), sym("dst"), 0n, [sym("load"), sym("i16"), sym("src"), 0n]],
              [
                sym("store"),
                sym("i8"),
                sym("dst"),
                [sym("-"), sym("__n__"), 1n],
                [sym("load"), sym("i8"), sym("src"), [sym("-"), sym("__n__"), 1n]]
              ]
            ],
            [sym("store"), sym("i8"), sym("dst"), 0n, [sym("load"), sym("i8"), sym("src"), 0n]]
          ]
        ]
      ]
    ],
    [
      22n,
      [sym("__lo__"), sym("__src__")],
      [
        sym("let"),
        [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("wb")]]],
        [
          sym("$x16"),
          [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5n], 248n], 208n],
          "rt_w1d_strbuf_copy_span",
          sym("sb"),
          sym("s"),
          sym("__lo__"),
          sym("count"),
          1n
        ],
        [sym("$x13"), sym("count"), [sym("ret"), sym("sb")]],
        [
          sym("$x9"),
          [sym("obj"), [sym("-"), sym("wb"), 5n], sym("ns"), [sym("tc-load"), sym("nursery-start")]],
          [
            sym("if"),
            [
              sym("or"),
              [sym("u<"), sym("obj"), [sym("tc-load"), sym("arena-base")]],
              [
                sym("u>="),
                [sym("-"), sym("obj"), sym("ns")],
                [sym("-"), [sym("tc-load"), sym("nursery-end")], sym("ns")]
              ]
            ],
            [
              sym("$x16"),
              [sym("not"), [27n, [sym("tc-load"), sym("arena-base")], [sym("tc-load"), sym("sandbox")]]],
              "rt_w1d_strbuf_copy_span",
              sym("sb"),
              sym("s"),
              sym("__lo__"),
              sym("count"),
              1n
            ]
          ]
        ],
        [
          sym("$x9"),
          [
            sym("n"),
            [sym("load"), sym("i64"), sym("p"), 3n],
            sym("cap"),
            [sym("load"), sym("i64"), sym("p"), 11n]
          ],
          [
            sym("$x16"),
            [sym("u>"), [sym("+"), sym("n"), sym("count")], sym("cap")],
            "rt_w1d_strbuf_copy_span",
            sym("sb"),
            sym("s"),
            sym("__lo__"),
            sym("count"),
            1n
          ],
          [
            sym("$x16"),
            [sym(">"), sym("count"), 32n],
            "rt_w1d_strbuf_copy_long",
            sym("sb"),
            sym("__src__"),
            [sym("+"), sym("wb"), [sym("+"), sym("n"), 19n]],
            sym("count"),
            [sym("+"), sym("n"), sym("count")]
          ],
          [
            sym("let"),
            [
              [sym("src"), sym("ptr"), [sym("i64->ptr"), sym("__src__")]],
              [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19n]]]
            ],
            [20n, sym("count")],
            [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("count")]],
            [sym("ret"), sym("sb")]
          ]
        ]
      ]
    ]
  ];
}

/** Numeric AIR routine/sub-form templates for w1_data_bytes (part 3). */
// local
function xaAirRtW1dBntmpl3(): unknown {
  return [
    [
      24n,
      [sym("__op__")],
      [
        sym("while"),
        [sym("<"), sym("pos"), sym("lim4")],
        [
          -65n,
          sym("c0"),
          sym("pos"),
          sym("__op__"),
          sym("c1"),
          [sym("+"), sym("pos"), 1n],
          sym("__op__"),
          sym("c2"),
          [sym("+"), sym("pos"), 2n],
          sym("__op__"),
          sym("c3"),
          [sym("+"), sym("pos"), 3n],
          sym("__op__")
        ],
        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 4n]]
      ]
    ],
    [
      25n,
      [sym("__cond__"), sym("__ret__")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("$x8"),
          [
            sym("tc"),
            [sym("tc-load"), sym("base")],
            sym("f"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]], 0n],
            sym("start_pos"),
            sym("pos"),
            sym("lim"),
            sym("slen")
          ],
          [sym("$x11"), [sym("<="), sym("f"), 0n], [sym("call-void"), "rt_w1d_sb_charge", 1n], sym("__ret__")],
          [
            sym("$x15"),
            [
              sym("and"),
              [sym("<="), sym("f"), 1048576n],
              [sym("<"), [sym("+"), sym("start_pos"), [sym("shl"), sym("f"), 6n]], sym("slen")]
            ],
            sym("lim"),
            [sym("+"), sym("start_pos"), [sym("shl"), sym("f"), 6n]]
          ],
          [
            sym("while"),
            [sym("<"), sym("pos"), sym("lim")],
            sym("__cond__"),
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
          sym("__ret__")
        ]
      ]
    ],
    [
      27n,
      [sym("__a__"), sym("__b__")],
      [
        sym("and"),
        [sym("=="), sym("__a__"), 0n],
        [sym("=="), [sym("tc-load"), sym("arena-depth")], 0n],
        [sym("or"), [sym("=="), sym("__b__"), 0n], [sym("=="), sym("__b__"), 3n]],
        [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-start")]],
        [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-bump")]]
      ]
    ],
    [
      31n,
      [sym("__v__")],
      [
        sym("vor"),
        [sym("vgt"), sym("v32"), sym("__v__")],
        [sym("vor"), [sym("veq"), sym("__v__"), sym("qv")], [sym("veq"), sym("__v__"), sym("sv")]]
      ]
    ],
    [
      32n,
      [sym("__a__"), sym("__b__")],
      [
        sym("$x12"),
        sym("__a__"),
        [
          sym("let*"),
          [
            [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]],
            [sym("__b__"), sym("i64"), [sym("+"), sym("pos"), [sym("ctz"), sym("__a__")]]]
          ],
          [
            sym("$x12"),
            [sym("$x5"), sym("lut"), [sym("$x5"), sym("sp"), sym("__b__")]],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("__b__"), 3n]]]
          ],
          [sym("set!"), sym("__a__"), [sym("and"), sym("__a__"), [sym("-"), sym("__a__"), 1n]]],
          [
            sym("while"),
            [sym("!="), sym("__a__"), 0n],
            [
              sym("$x9"),
              [sym("idx"), [sym("+"), sym("pos"), [sym("ctz"), sym("__a__")]]],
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
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("idx"), 3n]]]
              ],
              [sym("set!"), sym("__a__"), [sym("and"), sym("__a__"), [sym("-"), sym("__a__"), 1n]]]
            ]
          ]
        ]
      ]
    ],
    [
      36n,
      [sym("__a__"), sym("__b__"), sym("__body__")],
      [
        sym("let*"),
        [
          [-70n, sym("__a__")],
          [
            sym("$x2"),
            sym("safe_b"),
            [sym("shr"), [sym("-"), sym("vn"), sym("lo")], 3n],
            sym("lim_b"),
            [sym("select"), [sym("<"), sym("nb"), sym("safe_b")], sym("nb"), sym("safe_b")],
            sym("bi"),
            0n
          ],
          [sym("cur"), sym("ptr"), [sym("ptr+"), sym("vp"), [sym("shl"), sym("lo"), 3n]]]
        ],
        [
          sym("while"),
          [sym("<"), sym("bi"), sym("lim_b")],
          [
            sym("let*"),
            [
              [
                sym("mb"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("loadx"), sym("i8"), sym("mp"), sym("bi"), 1n, 0n]]
              ],
              [
                sym("x0"),
                [sym("vec"), sym("f64"), 2n],
                [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 0n]
              ],
              [
                sym("x1"),
                [sym("vec"), sym("f64"), 2n],
                [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 16n]
              ],
              [
                sym("x2"),
                [sym("vec"), sym("f64"), 2n],
                [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 32n]
              ],
              [
                sym("x3"),
                [sym("vec"), sym("f64"), 2n],
                [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 48n]
              ],
              [-70n, sym("__b__")]
            ],
            [
              sym("storex"),
              sym("i8"),
              sym("dp"),
              sym("bi"),
              1n,
              0n,
              [
                sym("trunc"),
                sym("i8"),
                [
                  sym("and"),
                  sym("mb"),
                  [
                    sym("or"),
                    [sym("$x20"), sym("m0"), sym("m1"), 2n],
                    [sym("$x20"), [sym("shl"), sym("m2"), 4n], sym("m3"), 6n]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 64n]],
            [sym("set!"), sym("bi"), [sym("+"), sym("bi"), 1n]]
          ]
        ],
        [38n, sym("__body__")]
      ]
    ],
    [
      37n,
      [sym("__a__"), sym("__b__"), sym("__body__")],
      [
        sym("let*"),
        [
          [-70n, sym("__a__")],
          [
            sym("$x2"),
            sym("safe_b"),
            [sym("shr"), [sym("-"), sym("vn"), sym("lo")], 3n],
            sym("lim_b"),
            [sym("select"), [sym("<"), sym("nb"), sym("safe_b")], sym("nb"), sym("safe_b")],
            sym("bi"),
            0n
          ],
          [sym("cur"), sym("ptr"), [sym("ptr+"), sym("vp"), [sym("shl"), sym("lo"), 3n]]]
        ],
        [
          sym("while"),
          [sym("<"), sym("bi"), sym("lim_b")],
          [
            sym("let*"),
            [
              [
                sym("mb"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("loadx"), sym("i8"), sym("mp"), sym("bi"), 1n, 0n]]
              ],
              [
                sym("x0"),
                [sym("vec"), sym("f64"), 4n],
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cur"), 0n]
              ],
              [
                sym("x1"),
                [sym("vec"), sym("f64"), 4n],
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cur"), 32n]
              ],
              [-70n, sym("__b__")]
            ],
            [
              sym("storex"),
              sym("i8"),
              sym("dp"),
              sym("bi"),
              1n,
              0n,
              [
                sym("trunc"),
                sym("i8"),
                [sym("and"), sym("mb"), [sym("or"), sym("m0"), [sym("shl"), sym("m1"), 4n]]]
              ]
            ],
            [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 64n]],
            [sym("set!"), sym("bi"), [sym("+"), sym("bi"), 1n]]
          ]
        ],
        [sym("vzeroupper")],
        [38n, sym("__body__")]
      ]
    ],
    [
      38n,
      [sym("__body__")],
      [
        sym("while"),
        [sym("<"), sym("bi"), sym("nb")],
        [
          sym("$x9"),
          [
            sym("mb"),
            [sym("zext"), sym("i64"), [sym("loadx"), sym("i8"), sym("mp"), sym("bi"), 1n, 0n]],
            sym("base"),
            [sym("+"), sym("lo"), [sym("shl"), sym("bi"), 3n]],
            sym("ob"),
            0n
          ],
          [
            sym("while"),
            [sym("!="), sym("mb"), 0n],
            [
              sym("$x8"),
              [sym("tz"), [sym("ctz"), sym("mb")], sym("idx"), [sym("+"), sym("base"), sym("tz")]],
              [sym("if"), [sym("u>="), sym("idx"), sym("vn")], [sym("tailcall"), "rt_prim_oob"]],
              sym("__body__"),
              [sym("set!"), sym("mb"), [sym("and"), sym("mb"), [sym("-"), sym("mb"), 1n]]]
            ]
          ],
          [sym("storex"), sym("i8"), sym("dp"), sym("bi"), 1n, 0n, [sym("trunc"), sym("i8"), sym("ob")]]
        ],
        [sym("set!"), sym("bi"), [sym("+"), sym("bi"), 1n]]
      ]
    ],
    [
      39n,
      [sym("__v__")],
      [
        sym("and"),
        [
          sym("vmask"),
          [sym("vor"), [sym("vgt"), sym("__v__"), sym("vmn")], [sym("veq"), sym("__v__"), sym("vmn")]]
        ],
        [
          sym("vmask"),
          [sym("vor"), [sym("vgt"), sym("vmx"), sym("__v__")], [sym("veq"), sym("__v__"), sym("vmx")]]
        ]
      ]
    ],
    [
      49n,
      [sym("__v__"), sym("__n__")],
      [
        [
          sym("$x23"),
          sym("__v__"),
          [sym("*"), [sym("load"), sym("i64"), sym("q"), sym("__n__")], sym("p2")]
        ],
        [
          sym("$x9"),
          [true, [sym("shr"), sym("__v__"), 33n]],
          [sym("set!"), sym("__v__"), [sym("*"), [sym("$x28"), sym("__v__"), 31n, true], sym("p1")]]
        ]
      ]
    ],
    [
      50n,
      [sym("__v__")],
      [
        [
          sym("$x10"),
          sym("__v__"),
          [sym("*"), sym("__v__"), sym("p2")],
          sym("h"),
          [
            sym("$x22"),
            [
              sym("xor"),
              sym("h"),
              [sym("*"), [sym("$x28"), sym("__v__"), 31n, [sym("shr"), sym("__v__"), 33n]], sym("p1")]
            ],
            sym("p1"),
            -8796714831421723037n
          ]
        ]
      ]
    ],
    [
      51n,
      [sym("__v__"), sym("__n__")],
      [
        [
          sym("set!"),
          sym("__v__"),
          [
            sym("*"),
            [
              sym("rotr32"),
              [sym("+"), sym("__v__"), [sym("*"), [sym("$x29"), sym("q"), sym("__n__")], -2048144777n]],
              19n
            ],
            -1640531535n
          ]
        ]
      ]
    ],
    [
      52n,
      [sym("__s__"), sym("__a__"), sym("__b__"), sym("__w__"), sym("__l__"), sym("__r__")],
      [
        [sym("__s__"), [sym("vec"), sym("f32"), 8n], [sym("vadd"), sym("__a__"), sym("__b__")]],
        [
          sym("__w__"),
          [sym("vec"), sym("f64"), 4n],
          [
            sym("vadd"),
            [
              sym("vwiden"),
              [sym("vec"), sym("f64"), 4n],
              [sym("vget"), [sym("vec"), sym("f32"), 4n], sym("__s__"), 0n]
            ],
            [
              sym("vwiden"),
              [sym("vec"), sym("f64"), 4n],
              [sym("vget"), [sym("vec"), sym("f32"), 4n], sym("__s__"), 1n]
            ]
          ]
        ],
        [
          sym("__l__"),
          [sym("vec"), sym("f64"), 2n],
          [sym("vget"), [sym("vec"), sym("f64"), 2n], sym("__w__"), 0n]
        ],
        [
          sym("__r__"),
          [sym("vec"), sym("f64"), 2n],
          [sym("vget"), [sym("vec"), sym("f64"), 2n], sym("__w__"), 1n]
        ]
      ]
    ],
    [
      53n,
      [sym("__a__"), sym("__b__"), sym("__p__")],
      [
        [
          sym("$x10"),
          sym("__a__"),
          [
            sym("vfma"),
            [sym("vload"), [sym("vec"), sym("f32"), 8n], sym("__p__"), 0n],
            sym("q0"),
            sym("__a__")
          ],
          sym("__b__"),
          [
            sym("vfma"),
            [sym("vload"), [sym("vec"), sym("f32"), 8n], sym("__p__"), 32n],
            sym("q1"),
            sym("__b__")
          ]
        ]
      ]
    ],
    [
      55n,
      [sym("__a__"), sym("__b__"), sym("__d__")],
      [
        sym("let*"),
        [-52n, sym("sv"), sym("__a__"), sym("__b__"), sym("wv"), sym("lo2"), sym("hi2")],
        [sym("vzeroupper")],
        [
          sym("let"),
          [[sym("hv"), [sym("vec"), sym("f64"), 2n], [sym("vadd"), sym("lo2"), sym("hi2")]]],
          [
            sym("set!"),
            sym("__d__"),
            [sym("fadd"), [sym("vget"), sym("f64"), sym("hv"), 0n], [sym("vget"), sym("f64"), sym("hv"), 1n]]
          ]
        ]
      ]
    ]
  ];
}

/** Numeric AIR routine/sub-form templates for w1_data_bytes (part 4). */
// local
function xaAirRtW1dBntmpl4(): unknown {
  return [
    [
      56n,
      [
        sym("__w__"),
        sym("__a1__"),
        sym("__a2__"),
        sym("__b1__"),
        sym("__b2__"),
        sym("__hit__"),
        sym("__tail__"),
        sym("__ret__"),
        sym("__slow__"),
        sym("__r1__")
      ],
      [
        sym("let*"),
        [
          [
            sym("$x2"),
            sym("z"),
            [sym("and"), sym("first"), 0n],
            sym("ca"),
            sym("__a1__"),
            sym("cb"),
            sym("__a2__")
          ],
          [
            sym("va"),
            [sym("vec"), sym("i8"), sym("__w__")],
            [sym("vbcast"), [sym("vec"), sym("i8"), sym("__w__")], sym("ca")]
          ],
          [
            sym("vb"),
            [sym("vec"), sym("i8"), sym("__w__")],
            [sym("vbcast"), [sym("vec"), sym("i8"), sym("__w__")], sym("cb")]
          ],
          [sym("$x2"), sym("i"), 0n, sym("hit"), 0n]
        ],
        [
          sym("while"),
          [sym("<="), [sym("+"), sym("i"), sym("__w__")], sym("slen")],
          [
            sym("let*"),
            [
              [
                sym("v"),
                [sym("vec"), sym("i8"), sym("__w__")],
                [sym("vload"), [sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("i")]
              ],
              [sym("m"), [sym("vec"), sym("i8"), sym("__w__")], sym("__b1__")]
            ],
            sym("__hit__")
          ],
          [sym("$x23"), sym("i"), sym("__w__")]
        ],
        [
          sym("if"),
          [sym("and"), [sym("=="), sym("hit"), 0n], [sym("<"), sym("i"), sym("slen")]],
          [
            sym("let*"),
            [
              [sym("last"), sym("i64"), [sym("-"), sym("slen"), sym("__w__")]],
              [
                sym("v"),
                [sym("vec"), sym("i8"), sym("__w__")],
                [sym("vload"), [sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("last")]
              ],
              [sym("m"), [sym("vec"), sym("i8"), sym("__w__")], sym("__b1__")]
            ],
            sym("__tail__")
          ]
        ],
        [sym("if"), [sym("=="), sym("hit"), 0n], sym("__ret__")],
        [
          sym("$x8"),
          [
            sym("totb"),
            [sym("and"), [sym("+"), sym("slen"), 24n], -8n],
            sym("cur"),
            [sym("hp-get")],
            sym("nxt"),
            [sym("+"), sym("cur"), sym("totb")]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("u>="), sym("slen"), 262144n],
              [sym("u<"), sym("nxt"), sym("cur")],
              [sym("u>"), sym("nxt"), [sym("hl-get")]]
            ],
            sym("__slow__")
          ],
          [sym("hp-set"), sym("nxt")],
          [
            sym("let"),
            [
              [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]],
              [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]]],
              [sym("c"), sym("i64"), 0n]
            ],
            [sym("$x3"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 16n], 8n, sym("slen")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), sym("totb")]], -8n, 0n],
            [
              sym("while"),
              [sym("<="), [sym("+"), sym("c"), sym("__w__")], sym("i")],
              [
                sym("vstore"),
                [sym("vec"), sym("i8"), sym("__w__")],
                sym("op"),
                sym("c"),
                [sym("vload"), [sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("c")]
              ],
              [sym("$x23"), sym("c"), sym("__w__")]
            ],
            [
              sym("if"),
              [sym("<"), sym("c"), sym("i")],
              [
                sym("$x9"),
                [sym("k"), [sym("if"), [sym(">="), sym("i"), sym("__w__")], [sym("-"), sym("i"), sym("__w__")], 0n]],
                [
                  sym("vstore"),
                  [sym("vec"), sym("i8"), sym("__w__")],
                  sym("op"),
                  sym("k"),
                  [sym("vload"), [sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("k")]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("cnot32"), sym("i64"), [sym("or"), 223n, sym("z")]],
                [
                  sym("vnot32"),
                  [sym("vec"), sym("i8"), sym("__w__")],
                  [sym("vbcast"), [sym("vec"), sym("i8"), sym("__w__")], sym("cnot32")]
                ],
                [sym("j"), sym("i64"), sym("i")]
              ],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("j"), sym("__w__")], sym("slen")],
                [
                  sym("let*"),
                  [
                    [
                      sym("v"),
                      [sym("vec"), sym("i8"), sym("__w__")],
                      [sym("vload"), [sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("j")]
                    ],
                    [sym("m"), [sym("vec"), sym("i8"), sym("__w__")], sym("__b1__")]
                  ],
                  [sym("vstore"), [sym("vec"), sym("i8"), sym("__w__")], sym("op"), sym("j"), sym("__b2__")]
                ],
                [sym("$x23"), sym("j"), sym("__w__")]
              ],
              [
                sym("if"),
                [sym("<"), sym("j"), sym("slen")],
                [
                  sym("let*"),
                  [
                    [sym("k"), sym("i64"), [sym("-"), sym("slen"), sym("__w__")]],
                    [
                      sym("v"),
                      [sym("vec"), sym("i8"), sym("__w__")],
                      [sym("vload"), [sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("k")]
                    ],
                    [sym("m"), [sym("vec"), sym("i8"), sym("__w__")], sym("__b1__")]
                  ],
                  [sym("vstore"), [sym("vec"), sym("i8"), sym("__w__")], sym("op"), sym("k"), sym("__b2__")]
                ]
              ]
            ],
            sym("__r1__")
          ]
        ]
      ]
    ],
    [
      58n,
      [sym("__v__"), sym("__a__"), sym("__b__")],
      [
        sym("if"),
        [sym("=="), sym("tg"), 2n],
        sym("__a__"),
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), sym("tg"), 5n],
            [
              sym("=="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("__v__")], -5n], 248n],
              248n
            ]
          ],
          sym("__b__"),
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ]
      ]
    ],
    [
      62n,
      [sym("__v__"), sym("__n__")],
      [
        [
          sym("set!"),
          sym("__v__"),
          [
            sym("vfma"),
            [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("pa"), sym("__n__")],
            [sym("vload"), [sym("vec"), sym("f32"), 4n], sym("pq"), sym("__n__")],
            sym("__v__")
          ]
        ]
      ]
    ],
    [
      65n,
      [sym("__v__"), sym("__a__"), sym("__op__")],
      [
        [
          sym("$x9"),
          [sym("__v__"), [sym("$x5"), sym("sp"), sym("__a__")]],
          [
            sym("$x14"),
            [sym("__op__"), [sym("$x5"), sym("lut"), sym("__v__")], 0n],
            [sym("fix-word"), [sym("shl"), sym("__a__"), 3n]]
          ]
        ]
      ]
    ],
    [
      67n,
      [sym("__v__"), sym("__a__")],
      [
        [
          sym("set!"),
          sym("__v__"),
          [
            sym("fadd"),
            sym("__v__"),
            [sym("fmul"), sym("qv"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("__a__"), 0n]]]
          ]
        ]
      ]
    ],
    [
      68n,
      [sym("__v__"), sym("__ret__")],
      [
        [sym("if"), [sym("u>"), sym("__v__"), 32n], sym("__ret__")],
        [
          sym("if"),
          [sym("!="), sym("__v__"), 32n],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("__v__"), 10n],
              [sym("and"), [sym("!="), sym("__v__"), 9n], [sym("!="), sym("__v__"), 13n]]
            ],
            sym("__ret__")
          ]
        ]
      ]
    ],
    [
      69n,
      [sym("__v__"), sym("__a__")],
      [
        [sym("$x14"), [sym("u>"), sym("__v__"), 32n], [sym("fix-word"), [sym("shl"), sym("__a__"), 3n]]],
        [
          sym("$x14"),
          [
            sym("and"),
            [sym("!="), sym("__v__"), 10n],
            [sym("and"), [sym("!="), sym("__v__"), 9n], [sym("!="), sym("__v__"), 13n]]
          ],
          [sym("fix-word"), [sym("shl"), sym("__a__"), 3n]]
        ]
      ]
    ],
    [70n, [sym("__a__")], sym("__a__")],
    [
      72n,
      [sym("__v__"), sym("__a__")],
      [
        [
          sym("__v__"),
          sym("i64"),
          [
            sym("sext"),
            sym("i64"),
            [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("idp")], sym("__a__"), 4n, 0n]
          ]
        ]
      ]
    ],
    [
      73n,
      [sym("__v__"), sym("__a__")],
      [
        [
          sym("__v__"),
          sym("ptr"),
          [sym("i64->ptr"), [sym("+"), sym("fp"), [sym("*"), sym("__a__"), sym("rb4")]]]
        ]
      ]
    ],
    [
      74n,
      [sym("__v__"), sym("__a__")],
      [
        [
          sym("set!"),
          sym("__v__"),
          [
            sym("fadd"),
            [sym("vget"), sym("f64"), sym("__a__"), 0n],
            [sym("vget"), sym("f64"), sym("__a__"), 1n]
          ]
        ]
      ]
    ],
    [
      76n,
      [sym("__a__"), sym("__p__")],
      [
        [
          sym("set!"),
          sym("__a__"),
          [
            sym("vfma"),
            [sym("vload"), [sym("vec"), sym("f32"), 8n], sym("__p__"), 0n],
            sym("q0"),
            sym("__a__")
          ]
        ]
      ]
    ],
    [
      79n,
      [sym("__v__"), sym("__a__"), sym("__b__")],
      [sym("or"), [sym("shl"), sym("__v__"), sym("__a__")], [sym("shr"), sym("__v__"), sym("__b__")]]
    ],
    [
      83n,
      [sym("__a__"), sym("__b__")],
      [
        sym("fadd"),
        sym("__a__"),
        [
          sym("fmul"),
          [sym("loadx"), sym("f64"), sym("ap"), sym("__b__"), 8n, 0n],
          [sym("loadx"), sym("f64"), sym("bp"), sym("__b__"), 8n, 0n]
        ]
      ]
    ],
    [
      84n,
      [sym("__p__")],
      [
        [
          sym("$x3"),
          [sym("i64->ptr"), sym("__p__")],
          0n,
          [sym("or"), [sym("shl"), sym("totb"), 8n], 56n],
          8n,
          sym("nb")
        ],
        [
          sym("if"),
          [sym(">"), sym("nb"), 0n],
          [
            sym("memset"),
            [sym("i64->ptr"), [sym("+"), sym("__p__"), 16n]],
            [sym("trunc"), sym("i8"), 0n],
            [sym("shl"), sym("nb"), 3n]
          ]
        ]
      ]
    ],
    [
      85n,
      [sym("__a__"), sym("__b__")],
      [
        [
          sym("storex"),
          sym("f64"),
          sym("__a__"),
          sym("g"),
          8n,
          0n,
          [
            sym("fadd"),
            [sym("loadx"), sym("f64"), sym("__a__"), sym("g"), 8n, 0n],
            [sym("loadx"), sym("f64"), sym("__b__"), sym("i"), 8n, 0n]
          ]
        ]
      ]
    ],
    [
      91n,
      [sym("__v__"), sym("__a__"), sym("__b__")],
      [
        sym("$x9"),
        [sym("__v__"), [sym("$x5"), [sym("i64->ptr"), sym("ws")], [sym("+"), sym("lo"), sym("__a__")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("u>"), sym("__v__"), 32n],
            [
              sym("and"),
              [sym("!="), sym("__v__"), 32n],
              [sym("!="), sym("__v__"), 10n],
              [sym("!="), sym("__v__"), 9n],
              [sym("!="), sym("__v__"), 13n]
            ]
          ],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("__b__"), 3n]]]
        ]
      ]
    ]
  ];
}

/** Numeric AIR routine/sub-form templates for w1_data_bytes (part 5). */
// local
function xaAirRtW1dBntmpl5(): unknown {
  return [
    [
      104n,
      null,
      [
        sym("windows"),
        [
          sym("$x9"),
          [
            sym("has"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
            sym("rb4"),
            [sym("shl"), sym("rs"), 2n],
            sym("lim16"),
            [sym("and"), sym("dim"), -16n],
            sym("i"),
            0n
          ],
          [
            sym("if"),
            [sym("=="), sym("has"), 0n],
            [
              sym("progn"),
              [
                sym("while"),
                [sym("<"), sym("i"), sym("cnt")],
                [
                  sym("let"),
                  [
                    [
                      sym("r"),
                      sym("i64"),
                      [
                        sym("if"),
                        [sym("=="), sym("idp"), 0n],
                        [sym("+"), sym("start"), sym("i")],
                        [
                          sym("sext"),
                          sym("i64"),
                          [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("idp")], sym("i"), 4n, 0n]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("storex"),
                    sym("f64"),
                    [sym("i64->ptr"), sym("op")],
                    sym("i"),
                    8n,
                    0n,
                    [
                      sym("call"),
                      "rt_w1d_f32_dot32_sc",
                      sym("qp"),
                      [sym("+"), sym("fp"), [sym("*"), sym("r"), sym("rb4")]],
                      sym("dim")
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("ret")]
            ]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("cnt")],
            [
              sym("let*"),
              [
                [
                  sym("r0"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("=="), sym("idp"), 0n],
                    [sym("+"), sym("start"), sym("i")],
                    [
                      sym("sext"),
                      sym("i64"),
                      [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("idp")], sym("i"), 4n, 0n]
                    ]
                  ]
                ],
                [sym("pa"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("fp"), [sym("*"), sym("r0"), sym("rb4")]]]],
                [sym("pq"), sym("ptr"), [sym("i64->ptr"), sym("qp")]],
                [sym("a0"), [sym("vec"), sym("f32"), 8n], [sym("vzero"), [sym("vec"), sym("f32"), 8n]]],
                [sym("a1"), [sym("vec"), sym("f32"), 8n], [sym("vzero"), [sym("vec"), sym("f32"), 8n]]],
                [sym("k"), sym("i64"), 0n],
                [sym("da"), sym("f64"), [sym("f"), 0.0]]
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("lim16")],
                [
                  sym("set!"),
                  sym("a0"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f32"), 8n], sym("pa"), 0n],
                    [sym("vload"), [sym("vec"), sym("f32"), 8n], sym("pq"), 0n],
                    sym("a0")
                  ]
                ],
                [
                  sym("set!"),
                  sym("a1"),
                  [
                    sym("vfma"),
                    [sym("vload"), [sym("vec"), sym("f32"), 8n], sym("pa"), 32n],
                    [sym("vload"), [sym("vec"), sym("f32"), 8n], sym("pq"), 32n],
                    sym("a1")
                  ]
                ],
                [sym("set!"), sym("pq"), [sym("ptr+"), sym("pq"), 64n]],
                [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 64n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 16n]]
              ],
              [
                sym("if"),
                [sym("<="), [sym("+"), sym("k"), 8n], sym("dim")],
                [
                  sym("progn"),
                  [
                    sym("set!"),
                    sym("a0"),
                    [
                      sym("vfma"),
                      [sym("vload"), [sym("vec"), sym("f32"), 8n], sym("pa"), 0n],
                      [sym("vload"), [sym("vec"), sym("f32"), 8n], sym("pq"), 0n],
                      sym("a0")
                    ]
                  ],
                  [sym("set!"), sym("pq"), [sym("ptr+"), sym("pq"), 32n]],
                  [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 32n]],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("sv"), [sym("vec"), sym("f32"), 8n], [sym("vadd"), sym("a0"), sym("a1")]],
                  [
                    sym("wv"),
                    [sym("vec"), sym("f64"), 4n],
                    [
                      sym("vadd"),
                      [
                        sym("vwiden"),
                        [sym("vec"), sym("f64"), 4n],
                        [sym("vget"), [sym("vec"), sym("f32"), 4n], sym("sv"), 0n]
                      ],
                      [
                        sym("vwiden"),
                        [sym("vec"), sym("f64"), 4n],
                        [sym("vget"), [sym("vec"), sym("f32"), 4n], sym("sv"), 1n]
                      ]
                    ]
                  ],
                  [
                    sym("lo2"),
                    [sym("vec"), sym("f64"), 2n],
                    [sym("vget"), [sym("vec"), sym("f64"), 2n], sym("wv"), 0n]
                  ],
                  [
                    sym("hi2"),
                    [sym("vec"), sym("f64"), 2n],
                    [sym("vget"), [sym("vec"), sym("f64"), 2n], sym("wv"), 1n]
                  ]
                ],
                [sym("vzeroupper")],
                [
                  sym("let"),
                  [[sym("hv"), [sym("vec"), sym("f64"), 2n], [sym("vadd"), sym("lo2"), sym("hi2")]]],
                  [
                    sym("set!"),
                    sym("da"),
                    [sym("fadd"), [sym("vget"), sym("f64"), sym("hv"), 0n], [sym("vget"), sym("f64"), sym("hv"), 1n]]
                  ]
                ]
              ],
              [sym("vzeroupper")],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("dim")],
                [
                  sym("set!"),
                  sym("da"),
                  [
                    sym("fadd"),
                    sym("da"),
                    [
                      sym("fmul"),
                      [sym("f32->f64"), [sym("load"), sym("f32"), sym("pq"), 0n]],
                      [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 0n]]
                    ]
                  ]
                ],
                [sym("set!"), sym("pq"), [sym("ptr+"), sym("pq"), 4n]],
                [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 4n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
              ],
              [sym("storex"), sym("f64"), [sym("i64->ptr"), sym("op")], sym("i"), 8n, 0n, sym("da")],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("ret")]
        ]
      ]
    ]
  ];
}

/** Compact Group E bytes, vector, and SIMD routines (part 1). */
// local
function xaAirRtW1dBgrp1(): unknown {
  return [[
    sym("routine"),
    "rt_w1d_bytes_byte_slow",
    [[sym("x"), sym("val")]],
    sym("val"),
    [
      sym("$x8"),
      [
        sym("w"),
        [sym("val->i64"), sym("x")],
        sym("n"),
        [
          sym("if"),
          [sym("=="), [sym("and"), sym("w"), 7n], 0n],
          [sym("sar"), sym("w"), 3n],
          [sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
        ],
        sym("b"),
        [sym("and"), sym("n"), 255n]
      ],
      [
        sym("impl"),
        [
          sym("wasm32"),
          [
            sym("ret"),
            [
              sym("i64->val"),
              [
                sym("or"),
                [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_byte_strs"]], [sym("*"), sym("b"), 24n]],
                2n
              ]
            ]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let"),
            [
              [
                sym("tbl"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_bss_str_cache"]], 0n]
              ]
            ],
            [sym("if"), [sym("=="), sym("tbl"), 0n], [sym("tailcall"), "rt_w1d_byte_str_init_ng", sym("b")]],
            [
              sym("ret"),
              [
                sym("i64->val"),
                [sym("or"), [sym("+"), [sym("+"), sym("tbl"), 2400n], [sym("*"), sym("b"), 24n]], 2n]
              ]
            ]
          ]
        ]
      ]
    ]
  ], [
    sym("routine"),
    "rt_b_bytes_byte",
    [[sym("x"), sym("val")]],
    sym("val"),
    [
      sym("let"),
      [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
      [sym("$x16"), [sym("!="), [sym("and"), sym("w"), 7n], 0n], "rt_w1d_bytes_byte_slow", sym("x")],
      [
        sym("$x9"),
        [sym("b"), [sym("and"), [sym("sar"), sym("w"), 3n], 255n]],
        [
          sym("impl"),
          [
            sym("wasm32"),
            [
              sym("ret"),
              [
                sym("i64->val"),
                [
                  sym("or"),
                  [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_byte_strs"]], [sym("*"), sym("b"), 24n]],
                  2n
                ]
              ]
            ]
          ],
          [
            sym("portable"),
            [
              sym("let"),
              [
                [
                  sym("tbl"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_bss_str_cache"]], 0n]
                ]
              ],
              [sym("if"), [sym("=="), sym("tbl"), 0n], [sym("tailcall"), "rt_w1d_byte_str_init_ng", sym("b")]],
              [
                sym("ret"),
                [
                  sym("i64->val"),
                  [sym("or"), [sym("+"), [sym("+"), sym("tbl"), 2400n], [sym("*"), sym("b"), 24n]], 2n]
                ]
              ]
            ]
          ]
        ]
      ]
    ]
  ], [
    sym("routine"),
    "rt_w1d_bytes_u32_slow",
    1n,
    24n,
    6160n,
    4n,
    [[sym("store"), sym("i64"), sym("pp"), 16n, [sym("and"), sym("v"), 4294967295n]]]
  ], [
    sym("routine"),
    "rt_b_bytes_u32",
    2n,
    24n,
    "rt_w1d_bytes_u32_slow",
    6160n,
    4n,
    [[sym("store"), sym("i64"), sym("pp"), 16n, [sym("and"), [sym("sar"), sym("w"), 3n], 4294967295n]]]
  ], [
    sym("routine"),
    "rt_w1d_bytes_u64_slow",
    1n,
    32n,
    8208n,
    8n,
    [[sym("$x3"), sym("pp"), 16n, sym("v"), 24n, 0n]]
  ], [
    sym("routine"),
    "rt_b_bytes_u64",
    2n,
    32n,
    "rt_w1d_bytes_u64_slow",
    8208n,
    8n,
    [[sym("$x3"), sym("pp"), 16n, [sym("sar"), sym("w"), 3n], 24n, 0n]]
  ], [
    sym("routine"),
    "rt_b_bytes_concat",
    [[sym("lst"), sym("val")]],
    sym("val"),
    [
      sym("$x16"),
      [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
      "rt_w1d_string_join_sb",
      sym("lst"),
      [sym("data"), "rt_d_empty"]
    ],
    [sym("tailcall"), "rt_w1d_join_nosep", sym("lst")]
  ], [
    sym("routine"),
    "rt_b_bytes_u32_at",
    0n,
    4n,
    [
      sym("ret"),
      [
        sym("fix-word"),
        [sym("shl"), [sym("$x29"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14n], 3n]
      ]
    ]
  ], [
    sym("routine"),
    "rt_b_bytes_u64_at",
    0n,
    8n,
    [
      sym("$x9"),
      [sym("u"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14n]],
      [
        sym("if"),
        [sym("=="), [sym("shr"), sym("u"), 60n], 0n],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("u"), 3n]]]
      ],
      [sym("tailcall"), "rt_w1d_alloc_big2", 1n, sym("u")]
    ]
  ], [
    sym("routine"),
    "rt_b_bytes_i64_at",
    0n,
    8n,
    [
      sym("$x8"),
      [
        sym("v"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14n],
        sym("sv"),
        [sym("shl"), sym("v"), 3n]
      ],
      [sym("$x14"), [sym("=="), [sym("sar"), sym("sv"), 3n], sym("v")], [sym("fix-word"), sym("sv")]],
      [sym("tailcall"), "rt_w1d_i64_to_val", sym("v")]
    ]
  ], [
    sym("routine"),
    "rt_w1d_find_non_ascii_sb",
    [[sym("s"), sym("val")], [sym("pos"), sym("i64")], [sym("n"), sym("i64")]],
    sym("->"),
    [sym("val")],
    [
      sym("$x9"),
      [sym("mask"), -9187201950435737472n],
      [
        sym("while"),
        [sym("<"), sym("pos"), sym("n")],
        [sym("call-void"), "rt_w1d_sb_charge", 1n],
        [
          sym("let"),
          [
            [
              sym("end"),
              sym("i64"),
              [
                sym("if"),
                [sym("u>"), [sym("-"), sym("n"), sym("pos")], 64n],
                [sym("+"), sym("pos"), 64n],
                sym("n")
              ]
            ],
            [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14n]]]
          ],
          [
            sym("while"),
            [sym("u>="), [sym("-"), sym("end"), sym("pos")], 8n],
            [
              sym("$x12"),
              [sym("and"), [sym("load"), sym("i64"), sym("p"), sym("pos")], sym("mask")],
              [sym("break")]
            ],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8n]]
          ],
          [
            sym("while"),
            [sym("<"), sym("pos"), sym("end")],
            [
              sym("$x14"),
              [sym("u>="), [sym("$x5"), sym("p"), sym("pos")], 128n],
              [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]
            ],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
          ]
        ]
      ],
      [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
    ]
  ], [sym("routine"), "rt_b_bytes_find_non_ascii", [[sym("s"), sym("val")], [sym("start"), sym("val")]], sym("val"), [
    sym("$x9"),
    [sym("ws"), [sym("val->i64"), sym("s")], sym("wi"), [sym("val->i64"), sym("start")]],
    [
      sym("if"),
      [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
      [sym("tailcall"), "rt_w1d_err_not_str_val"]
    ],
    [sym("if"), [sym("!="), [sym("and"), sym("wi"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
    [
      sym("$x8"),
      [
        sym("n"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n],
        sym("pos"),
        [sym("sar"), sym("wi"), 3n]
      ],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("pos"), 0n], [sym(">"), sym("pos"), sym("n")]],
        [sym("tailcall"), "rt_prim_oob_val"]
      ],
      [
        sym("$x16"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        "rt_w1d_find_non_ascii_sb",
        sym("s"),
        sym("pos"),
        sym("n")
      ],
      [
        sym("if"),
        [sym("=="), sym("pos"), sym("n")],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
      ],
      [
        sym("let"),
        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14n]]]],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("$x16"),
              [
                sym("and"),
                [sym(">="), [sym("-"), sym("n"), sym("pos")], 64n],
                [
                  sym("!="),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                  0n
                ]
              ],
              "rt_w1x_find_non_ascii_avx",
              sym("sp"),
              sym("pos"),
              sym("n")
            ],
            [
              sym("progn"),
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("pos"), 32n], sym("n")],
                [
                  sym("let"),
                  [
                    [
                      sym("v0"),
                      [sym("vec"), sym("i8"), 16n],
                      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos")]
                    ],
                    [
                      sym("v1"),
                      [sym("vec"), sym("i8"), 16n],
                      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), [sym("+"), sym("pos"), 16n]]
                    ]
                  ],
                  [
                    sym("$x12"),
                    [sym("vmask"), [sym("vor"), sym("v0"), sym("v1")]],
                    [
                      sym("$x9"),
                      [sym("m0"), [sym("vmask"), sym("v0")]],
                      [
                        sym("if"),
                        [sym("!="), sym("m0"), 0n],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m0")]], 3n]]]
                      ],
                      [
                        sym("ret"),
                        [
                          sym("fix-word"),
                          [sym("shl"), [sym("+"), [sym("+"), sym("pos"), 16n], [sym("ctz"), [sym("vmask"), sym("v1")]]], 3n]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 32n]]
              ],
              [
                sym("if"),
                [sym("<="), [sym("+"), sym("pos"), 16n], sym("n")],
                [
                  sym("$x9"),
                  [sym("m"), [sym("vmask"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos")]]],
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
                [sym("and"), [sym("<"), sym("pos"), sym("n")], [sym(">="), sym("n"), 16n]],
                [
                  sym("$x8"),
                  [
                    sym("last"),
                    [sym("-"), sym("n"), 16n],
                    sym("m"),
                    [
                      sym("shr"),
                      [sym("vmask"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("last")]],
                      [sym("-"), sym("pos"), sym("last")]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("m"), 0n],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]], 3n]]]
                  ],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
                ]
              ]
            ]
          ],
          [
            sym("aarch64"),
            [
              sym("while"),
              [sym("<="), [sym("+"), sym("pos"), 32n], sym("n")],
              [
                sym("let"),
                [
                  [
                    sym("v0"),
                    [sym("vec"), sym("i8"), 16n],
                    [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos")]
                  ],
                  [
                    sym("v1"),
                    [sym("vec"), sym("i8"), 16n],
                    [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), [sym("+"), sym("pos"), 16n]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("vred"), sym("min"), [sym("vor"), sym("v0"), sym("v1")]], 0n],
                  [
                    sym("$x9"),
                    [sym("m0"), [sym("vmask"), sym("v0")]],
                    [
                      sym("if"),
                      [sym("!="), sym("m0"), 0n],
                      [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m0")]], 3n]]]
                    ],
                    [
                      sym("ret"),
                      [
                        sym("fix-word"),
                        [sym("shl"), [sym("+"), [sym("+"), sym("pos"), 16n], [sym("ctz"), [sym("vmask"), sym("v1")]]], 3n]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 32n]]
            ],
            [
              sym("if"),
              [sym("<="), [sym("+"), sym("pos"), 16n], sym("n")],
              [
                sym("let"),
                [
                  [
                    sym("v"),
                    [sym("vec"), sym("i8"), 16n],
                    [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos")]
                  ]
                ],
                [
                  sym("$x14"),
                  [sym("<"), [sym("vred"), sym("min"), sym("v")], 0n],
                  [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), [sym("vmask"), sym("v")]]], 3n]]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]]
              ]
            ],
            [
              sym("if"),
              [sym("and"), [sym("<"), sym("pos"), sym("n")], [sym(">="), sym("n"), 16n]],
              [
                sym("let*"),
                [
                  [sym("last"), sym("i64"), [sym("-"), sym("n"), 16n]],
                  [
                    sym("v"),
                    [sym("vec"), sym("i8"), 16n],
                    [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("last")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("vred"), sym("min"), sym("v")], 0n],
                  [
                    sym("$x9"),
                    [sym("m"), [sym("shr"), [sym("vmask"), sym("v")], [sym("-"), sym("pos"), sym("last")]]],
                    [
                      sym("if"),
                      [sym("!="), sym("m"), 0n],
                      [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]], 3n]]]
                    ]
                  ]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
              ]
            ]
          ]
        ],
        [
          sym("$x9"),
          [sym("mask"), -9187201950435737472n],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("pos"), 8n], sym("n")],
            [
              sym("$x12"),
              [sym("and"), [sym("load"), sym("i64"), sym("sp"), sym("pos")], sym("mask")],
              [sym("break")]
            ],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8n]]
          ]
        ],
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
  ]]];
}

/** Compact Group E bytes, vector, and SIMD routines (part 2). */
// local
function xaAirRtW1dBgrp2(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_bytes_patch_u32_slow",
      [[sym("s"), sym("val")], [sym("o"), sym("i64")], [sym("val_v"), sym("val")]],
      sym("->"),
      [sym("val")],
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
          [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("slen"), 6n]]]
        ],
        [
          sym("let*"),
          [
            [
              sym("$x2"),
              sym("wv"),
              [sym("val->i64"), sym("val_v")],
              sym("uv"),
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("wv"), 7n], 0n],
                [sym("sar"), sym("wv"), 3n],
                [sym("call"), "rt_w1d_val_to_low_u64", sym("val_v")]
              ]
            ],
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("slen")]],
            [
              sym("$x2"),
              sym("oo"),
              [sym("-"), [sym("val->i64"), sym("out")], 2n],
              sym("os"),
              [sym("-"), [sym("val->i64"), sym("s")], 2n]
            ]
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
    ],
    [
      sym("routine"),
      "rt_w1d_bytes_patch_copy_long",
      [[sym("$x7"), sym("cur"), sym("ws"), sym("slen"), sym("o"), sym("uv")]],
      sym("val"),
      [
        sym("memcpy"),
        [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]],
        [sym("i64->ptr"), [sym("+"), sym("ws"), 14n]],
        sym("slen")
      ],
      [
        sym("store"),
        sym("i32"),
        [sym("i64->ptr"), [sym("+"), [sym("+"), sym("cur"), 16n], sym("o")]],
        0n,
        [sym("trunc"), sym("i32"), sym("uv")]
      ],
      [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
    ],
    [
      sym("routine"),
      "rt_w1d_bytes_patch_fill",
      [[sym("$x7"), sym("cur"), sym("ws"), sym("slen"), sym("o"), sym("uv")]],
      sym("val"),
      [
        sym("let"),
        [
          [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]]],
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14n]]],
          [sym("rem"), sym("i64"), sym("slen")]
        ],
        [
          sym("if"),
          [sym(">="), sym("rem"), 8n],
          [
            sym("progn"),
            [
              sym("store"),
              sym("i64"),
              sym("dp"),
              [sym("-"), sym("rem"), 8n],
              [sym("load"), sym("i64"), sym("sp"), [sym("-"), sym("rem"), 8n]]
            ],
            [
              sym("while"),
              [sym(">"), sym("rem"), 8n],
              [sym("store"), sym("i64"), sym("dp"), 0n, [sym("load"), sym("i64"), sym("sp"), 0n]],
              [sym("$x10"), sym("dp"), [sym("ptr+"), sym("dp"), 8n], sym("sp"), [sym("ptr+"), sym("sp"), 8n]],
              [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 8n]]
            ]
          ],
          [
            sym("progn"),
            [sym("store"), sym("i32"), sym("dp"), 0n, [sym("load"), sym("i32"), sym("sp"), 0n]],
            [
              sym("store"),
              sym("i32"),
              sym("dp"),
              [sym("-"), sym("rem"), 4n],
              [sym("load"), sym("i32"), sym("sp"), [sym("-"), sym("rem"), 4n]]
            ]
          ]
        ],
        [
          sym("store"),
          sym("i32"),
          [sym("i64->ptr"), [sym("+"), [sym("+"), sym("cur"), 16n], sym("o")]],
          0n,
          [sym("trunc"), sym("i32"), sym("uv")]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_patch_u32",
      [[sym("s"), sym("val")], [sym("off"), sym("val")], [sym("val_v"), sym("val")]],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("ws"),
          [sym("val->i64"), sym("s")],
          sym("wo"),
          [sym("val->i64"), sym("off")],
          sym("wv"),
          [sym("val->i64"), sym("val_v")]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
        [
          sym("$x9"),
          [
            sym("o"),
            [sym("sar"), sym("wo"), 3n],
            sym("slen"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("o"), 0n], [sym(">"), sym("o"), [sym("-"), sym("slen"), 4n]]],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("$x16"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wv"), 7n], 0n],
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
            ],
            "rt_w1d_bytes_patch_u32_slow",
            [sym("i64->val"), sym("ws")],
            sym("o"),
            [sym("i64->val"), sym("wv")]
          ],
          [
            sym("$x8"),
            [
              sym("totb"),
              [sym("and"), [sym("+"), sym("slen"), 24n], -8n],
              sym("cur"),
              [sym("hp-get")],
              sym("nxt"),
              [sym("+"), sym("cur"), sym("totb")]
            ],
            [
              sym("$x16"),
              [sym("or"), [sym("u<"), sym("nxt"), sym("cur")], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
              "rt_w1d_bytes_patch_u32_slow",
              [sym("i64->val"), sym("ws")],
              sym("o"),
              [sym("i64->val"), sym("wv")]
            ],
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
              [sym("$x3"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 16n], 8n, sym("slen")],
              [sym("$x4"), sym("pp"), [sym("+"), 16n, sym("slen")], 0n]
            ],
            [
              sym("$x16"),
              [sym("u>"), sym("slen"), 64n],
              "rt_w1d_bytes_patch_copy_long",
              sym("cur"),
              sym("ws"),
              sym("slen"),
              sym("o"),
              [sym("sar"), sym("wv"), 3n]
            ],
            [
              sym("tailcall"),
              "rt_w1d_bytes_patch_fill",
              sym("cur"),
              sym("ws"),
              sym("slen"),
              sym("o"),
              [sym("sar"), sym("wv"), 3n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_u16_at",
      0n,
      2n,
      [
        sym("ret"),
        [
          sym("fix-word"),
          [
            sym("shl"),
            [
              sym("zext"),
              sym("i64"),
              [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14n]
            ],
            3n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_u56_at",
      0n,
      7n,
      [
        sym("ret"),
        [
          sym("fix-word"),
          [sym("shl"), [sym("shr"), [sym("$x6"), [sym("+"), sym("ws"), sym("o")], 13n], 8n], 3n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_u16be_at",
      0n,
      2n,
      [
        sym("ret"),
        [
          sym("fix-word"),
          [
            sym("shl"),
            [
              sym("and"),
              [
                sym("zext"),
                sym("i64"),
                [sym("bswap32"), [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 12n]]
              ],
              65535n
            ],
            3n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_u32be_at",
      0n,
      4n,
      [
        sym("ret"),
        [
          sym("fix-word"),
          [
            sym("shl"),
            [
              sym("zext"),
              sym("i64"),
              [sym("bswap32"), [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14n]]
            ],
            3n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_word_commit",
      [[sym("out"), sym("val")], [sym("$x7"), sym("v"), sym("k"), sym("n")]],
      sym("val"),
      [
        sym("let"),
        [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]]],
        [
          sym("if"),
          [sym("=="), sym("k"), 8n],
          [sym("store"), sym("i64"), sym("p"), [sym("+"), sym("n"), 19n], sym("v")],
          [
            sym("if"),
            [sym("=="), sym("k"), 7n],
            [
              sym("progn"),
              [
                sym("store"),
                sym("i32"),
                sym("p"),
                [sym("+"), sym("n"), 19n],
                [sym("trunc"), sym("i32"), sym("v")]
              ],
              [
                sym("store"),
                sym("i32"),
                sym("p"),
                [sym("+"), sym("n"), 22n],
                [sym("trunc"), sym("i32"), [sym("shr"), sym("v"), 24n]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("k"), 4n],
              [
                sym("store"),
                sym("i32"),
                sym("p"),
                [sym("+"), sym("n"), 19n],
                [sym("trunc"), sym("i32"), sym("v")]
              ],
              [
                sym("store"),
                sym("i16"),
                sym("p"),
                [sym("+"), sym("n"), 19n],
                [sym("trunc"), sym("i16"), sym("v")]
              ]
            ]
          ]
        ],
        [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("k")]],
        [sym("ret"), sym("out")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_push_word",
      [[sym("sb"), sym("val")], [sym("x"), sym("val")], [sym("$x7"), sym("k"), sym("unique")]],
      sym("val"),
      [
        sym("$x9"),
        [sym("v"), [sym("call"), "rt_w1d_val_to_low_u64", sym("x")]],
        [
          sym("let-mv"),
          [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
          [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("k"), sym("unique")],
          [sym("tailcall"), "rt_w1d_strbuf_word_commit", sym("out"), sym("v"), sym("k"), sym("n")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_push_word_fbip",
      [[sym("sb"), sym("val")], [sym("x"), sym("val")], [sym("k"), sym("i64")]],
      sym("val"),
      [
        sym("$x9"),
        [sym("wx"), [sym("val->i64"), sym("x")], sym("ws"), [sym("val->i64"), sym("sb")]],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wx"), 7n], 0n],
            [sym("!="), [sym("and"), sym("ws"), 7n], 5n],
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
          ],
          "rt_w1d_strbuf_push_word",
          sym("sb"),
          sym("x"),
          sym("k"),
          1n
        ],
        [
          sym("let"),
          [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("ws")]]],
          [
            sym("$x16"),
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5n], 248n], 208n],
            "rt_w1d_strbuf_push_word",
            sym("sb"),
            sym("x"),
            sym("k"),
            1n
          ],
          [
            sym("let"),
            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3n]]],
            [
              sym("$x16"),
              [
                sym("or"),
                [sym("u>"), [sym("+"), sym("n"), sym("k")], [sym("load"), sym("i64"), sym("p"), 11n]],
                [sym("=="), [sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0n]
              ],
              "rt_w1d_strbuf_push_word",
              sym("sb"),
              sym("x"),
              sym("k"),
              1n
            ],
            [
              sym("tailcall"),
              "rt_w1d_strbuf_word_commit",
              sym("sb"),
              [sym("sar"), sym("wx"), 3n],
              sym("k"),
              sym("n")
            ]
          ]
        ]
      ]
    ],
    [sym("routine"), "rt_b_strbuf_push_u16", 3n, 2n],
    [sym("routine"), "rt_fbip_strbuf_push_u16", 4n, 2n],
    [sym("routine"), "rt_b_strbuf_push_u32", 3n, 4n],
    [sym("routine"), "rt_fbip_strbuf_push_u32", 4n, 4n],
    [sym("routine"), "rt_b_strbuf_push_u56", 3n, 7n],
    [sym("routine"), "rt_fbip_strbuf_push_u56", 4n, 7n],
    [sym("routine"), "rt_b_strbuf_push_u64", 3n, 8n],
    [sym("routine"), "rt_fbip_strbuf_push_u64", 4n, 8n],
    [
      sym("routine"),
      "rt_b_bytes_f64_at",
      0n,
      8n,
      [sym("$x27"), [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14n]]
    ],
    [
      sym("routine"),
      "rt_b_bytes_f32_at",
      0n,
      4n,
      [
        sym("$x27"),
        [
          sym("f32->f64"),
          [sym("load"), sym("f32"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_f64be_at",
      0n,
      8n,
      [
        sym("$x27"),
        [
          sym("bits->f64"),
          [sym("bswap64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14n]]
        ]
      ]
    ]
  ];
}

/** Compact Group E bytes, vector, and SIMD routines (part 3). */
// local
function xaAirRtW1dBgrp3(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_ascii_case_slow",
      [[sym("s"), sym("val")], [sym("first"), sym("i64")], [sym("hit_i"), sym("i64")]],
      sym("->"),
      [sym("val")],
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
          [sym("call-void"), "rt_sb_charge", [sym("+"), 1n, [sym("shr"), sym("slen"), 6n]]]
        ],
        [
          sym("if"),
          [sym("<"), sym("hit_i"), 0n],
          [
            sym("let"),
            [
              [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14n]]],
              [sym("i"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("slen")],
              [
                sym("$x11"),
                [
                  sym("u<"),
                  [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], sym("first")],
                  26n
                ],
                [sym("set!"), sym("hit_i"), sym("i")],
                [sym("break")]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [sym("if"), [sym("<"), sym("hit_i"), 0n], [sym("ret"), sym("s")]]
          ]
        ],
        [
          sym("let"),
          [[sym("out"), sym("val"), [null]]],
          [
            sym("if"),
            [sym("u>="), sym("slen"), 262144n],
            [
              sym("let*"),
              [
                [
                  sym("$x2"),
                  sym("tb"),
                  [sym("and"), [sym("+"), sym("slen"), 24n], -8n],
                  sym("p"),
                  [sym("call"), "rt_w1s_pfree_large_alloc", sym("tb")]
                ],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
              ],
              [sym("$x3"), sym("pp"), 0n, [sym("$x28"), sym("tb"), 8n, 16n], 8n, sym("slen")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("tb")]], -8n, 0n],
              [sym("set!"), sym("out"), [sym("i64->val"), [sym("or"), sym("p"), 2n]]]
            ],
            [sym("set!"), sym("out"), [sym("call"), "rt_str_alloc_any", sym("slen")]]
          ],
          [
            sym("let"),
            [
              [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 14n]]],
              [sym("sp2"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14n]]],
              [sym("j"), sym("i64"), sym("hit_i")]
            ],
            [sym("if"), [sym(">"), sym("hit_i"), 0n], [sym("memcpy"), sym("op"), sym("sp2"), sym("hit_i")]],
            [
              sym("impl"),
              [
                sym("x86-64"),
                [
                  sym("let"),
                  [
                    [
                      sym("voff"),
                      [sym("vec"), sym("i8"), 16n],
                      [sym("vbcast"), [sym("vec"), sym("i8"), 16n], [sym("-"), 128n, sym("first")]]
                    ],
                    [sym("vlim"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], -102n]],
                    [sym("vnot32"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], -33n]]
                  ],
                  [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("j"), 16n], sym("slen")],
                    [
                      sym("let*"),
                      [
                        [
                          sym("v"),
                          [sym("vec"), sym("i8"), 16n],
                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp2"), sym("j")]
                        ],
                        [
                          sym("m"),
                          [sym("vec"), sym("i8"), 16n],
                          [sym("vgt"), sym("vlim"), [sym("vadd"), sym("v"), sym("voff")]]
                        ]
                      ],
                      [
                        sym("vstore"),
                        [sym("vec"), sym("i8"), 16n],
                        sym("op"),
                        sym("j"),
                        [sym("vxor"), sym("v"), [sym("vxor"), [sym("vor"), sym("m"), sym("vnot32")], sym("vnot32")]]
                      ]
                    ],
                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 16n]]
                  ]
                ]
              ],
              [
                sym("aarch64"),
                [
                  sym("let"),
                  [
                    [
                      sym("voff"),
                      [sym("vec"), sym("i8"), 16n],
                      [sym("vbcast"), [sym("vec"), sym("i8"), 16n], [sym("-"), 128n, sym("first")]]
                    ],
                    [sym("vlim"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], -102n]],
                    [sym("vnot32"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], -33n]]
                  ],
                  [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("j"), 16n], sym("slen")],
                    [
                      sym("let*"),
                      [
                        [
                          sym("v"),
                          [sym("vec"), sym("i8"), 16n],
                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp2"), sym("j")]
                        ],
                        [
                          sym("m"),
                          [sym("vec"), sym("i8"), 16n],
                          [sym("vgt"), sym("vlim"), [sym("vadd"), sym("v"), sym("voff")]]
                        ]
                      ],
                      [
                        sym("vstore"),
                        [sym("vec"), sym("i8"), 16n],
                        sym("op"),
                        sym("j"),
                        [sym("vxor"), sym("v"), [sym("vxor"), [sym("vor"), sym("m"), sym("vnot32")], sym("vnot32")]]
                      ]
                    ],
                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 16n]]
                  ]
                ]
              ]
            ],
            [
              sym("while"),
              [sym("<"), sym("j"), sym("slen")],
              [
                sym("$x9"),
                [sym("c"), [sym("$x5"), sym("sp2"), sym("j")]],
                [
                  sym("$x4"),
                  sym("op"),
                  sym("j"),
                  [
                    sym("if"),
                    [sym("u<"), [sym("-"), sym("c"), sym("first")], 26n],
                    [sym("xor"), sym("c"), 32n],
                    sym("c")
                  ]
                ]
              ],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
            ],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1x_ascii_case_avx",
      [[sym("s"), sym("val")], [sym("first"), sym("i64")], [sym("slen"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("let"),
            [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14n]]]],
            [
              56n,
              32n,
              sym("first"),
              [sym("+"), sym("first"), 25n],
              [sym("vor"), [sym("vgt"), sym("va"), sym("v")], [sym("vgt"), sym("v"), sym("vb")]],
              [
                sym("vxor"),
                sym("v"),
                [sym("vxor"), [sym("vor"), sym("m"), sym("vnot32")], [sym("veq"), sym("va"), sym("va")]]
              ],
              [
                sym("$x11"),
                [sym("!="), [sym("vmask"), sym("m")], 4294967295n],
                [sym("set!"), sym("hit"), 1n],
                [sym("break")]
              ],
              [
                sym("if"),
                [sym("!="), [sym("vmask"), sym("m")], 4294967295n],
                [sym("progn"), [sym("$x10"), sym("i"), sym("last"), sym("hit"), 1n]]
              ],
              [sym("progn"), [sym("vzeroupper")], [sym("ret"), sym("s")]],
              [
                sym("progn"),
                [sym("vzeroupper")],
                [sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), sym("i")]
              ],
              [sym("progn"), [sym("vzeroupper")], [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]]
            ]
          ]
        ],
        [sym("portable"), [sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), -1n]]
      ]
    ]
  ];
}

/** Compact Group E bytes, vector, and SIMD routines (part 4). */
// local
function xaAirRtW1dBgrp4(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_ascii_case",
      [[sym("s"), sym("val")], [sym("first"), sym("i64")]],
      sym("val"),
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), -1n]
      ],
      [
        sym("let*"),
        [
          [
            sym("$x2"),
            sym("ws"),
            [sym("val->i64"), sym("s")],
            sym("slen"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]
          ],
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14n]]]
        ],
        [sym("if"), [sym("=="), sym("slen"), 0n], [sym("ret"), sym("s")]],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("$x16"),
              [
                sym("and"),
                [sym(">="), sym("slen"), 64n],
                [
                  sym("!="),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                  0n
                ]
              ],
              "rt_w1x_ascii_case_avx",
              sym("s"),
              sym("first"),
              sym("slen")
            ],
            [
              sym("if"),
              [sym(">="), sym("slen"), 16n],
              [
                56n,
                16n,
                [sym("-"), 128n, sym("first")],
                [sym("or"), 154n, sym("z")],
                [sym("vgt"), sym("vb"), [sym("vadd"), sym("v"), sym("va")]],
                [sym("vxor"), sym("v"), [sym("vxor"), [sym("vor"), sym("m"), sym("vnot32")], sym("vnot32")]],
                [
                  sym("impl"),
                  [
                    sym("aarch64"),
                    [
                      sym("$x11"),
                      [sym("<"), [sym("vred"), sym("min"), sym("m")], 0n],
                      [sym("set!"), sym("hit"), 1n],
                      [sym("break")]
                    ]
                  ],
                  [
                    sym("portable"),
                    [
                      sym("$x12"),
                      [sym("vmask"), sym("m")],
                      [sym("progn"), [sym("set!"), sym("hit"), 1n], [sym("break")]]
                    ]
                  ]
                ],
                [
                  sym("impl"),
                  [
                    sym("aarch64"),
                    [
                      sym("$x11"),
                      [sym("<"), [sym("vred"), sym("min"), sym("m")], 0n],
                      [sym("$x10"), sym("i"), sym("last"), sym("hit"), 1n]
                    ]
                  ],
                  [
                    sym("portable"),
                    [
                      sym("$x12"),
                      [sym("vmask"), sym("m")],
                      [sym("progn"), [sym("$x10"), sym("i"), sym("last"), sym("hit"), 1n]]
                    ]
                  ]
                ],
                [sym("ret"), sym("s")],
                [sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), sym("i")],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
              ]
            ]
          ],
          [
            sym("aarch64"),
            [
              sym("if"),
              [sym(">="), sym("slen"), 16n],
              [
                56n,
                16n,
                [sym("-"), 128n, sym("first")],
                [sym("or"), 154n, sym("z")],
                [sym("vgt"), sym("vb"), [sym("vadd"), sym("v"), sym("va")]],
                [sym("vxor"), sym("v"), [sym("vxor"), [sym("vor"), sym("m"), sym("vnot32")], sym("vnot32")]],
                [
                  sym("impl"),
                  [
                    sym("aarch64"),
                    [
                      sym("$x11"),
                      [sym("<"), [sym("vred"), sym("min"), sym("m")], 0n],
                      [sym("set!"), sym("hit"), 1n],
                      [sym("break")]
                    ]
                  ],
                  [
                    sym("portable"),
                    [
                      sym("$x12"),
                      [sym("vmask"), sym("m")],
                      [sym("progn"), [sym("set!"), sym("hit"), 1n], [sym("break")]]
                    ]
                  ]
                ],
                [
                  sym("impl"),
                  [
                    sym("aarch64"),
                    [
                      sym("$x11"),
                      [sym("<"), [sym("vred"), sym("min"), sym("m")], 0n],
                      [sym("$x10"), sym("i"), sym("last"), sym("hit"), 1n]
                    ]
                  ],
                  [
                    sym("portable"),
                    [
                      sym("$x12"),
                      [sym("vmask"), sym("m")],
                      [sym("progn"), [sym("$x10"), sym("i"), sym("last"), sym("hit"), 1n]]
                    ]
                  ]
                ],
                [sym("ret"), sym("s")],
                [sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), sym("i")],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
              ]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("$x2"), sym("i"), 0n, sym("hit"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("slen")],
            [
              sym("$x11"),
              [
                sym("u<"),
                [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], sym("first")],
                26n
              ],
              [sym("set!"), sym("hit"), 1n],
              [sym("break")]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("if"), [sym("=="), sym("hit"), 0n], [sym("ret"), sym("s")]],
          [
            sym("$x8"),
            [
              sym("totb"),
              [sym("and"), [sym("+"), sym("slen"), 24n], -8n],
              sym("cur"),
              [sym("hp-get")],
              sym("nxt"),
              [sym("+"), sym("cur"), sym("totb")]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("u>="), sym("slen"), 262144n],
                [sym("u<"), sym("nxt"), sym("cur")],
                [sym("u>"), sym("nxt"), [sym("hl-get")]]
              ],
              [sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), sym("i")]
            ],
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]],
                [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]]],
                [sym("j"), sym("i64"), 0n]
              ],
              [sym("$x3"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 16n], 8n, sym("slen")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), sym("totb")]], -8n, 0n],
              [
                sym("while"),
                [sym("<"), sym("j"), sym("i")],
                [sym("store"), sym("i8"), sym("op"), sym("j"), [sym("load"), sym("i8"), sym("sp"), sym("j")]],
                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
              ],
              [
                sym("while"),
                [sym("<"), sym("j"), sym("slen")],
                [
                  sym("let"),
                  [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("j")]]]],
                  [
                    sym("$x4"),
                    sym("op"),
                    sym("j"),
                    [
                      sym("if"),
                      [sym("u<"), [sym("-"), sym("c"), sym("first")], 26n],
                      [sym("xor"), sym("c"), 32n],
                      sym("c")
                    ]
                  ]
                ],
                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
            ]
          ]
        ]
      ]
    ],
    [sym("routine"), "rt_b_bytes_ascii_upcase", 6n, 97n],
    [sym("routine"), "rt_b_bytes_ascii_downcase", 6n, 65n],
    [
      sym("routine"),
      "rt_w1d_xxh_entry",
      [
        [sym("s"), sym("val")],
        [sym("start"), sym("val")],
        [sym("end"), sym("val")],
        [sym("seed"), sym("val")],
        [sym("mode"), sym("i64")]
      ],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("ws"),
          [sym("val->i64"), sym("s")],
          sym("ta"),
          [sym("and"), [sym("val->i64"), sym("start")], 7n],
          sym("tb"),
          [sym("and"), [sym("val->i64"), sym("end")], 7n],
          sym("tk"),
          [sym("and"), [sym("val->i64"), sym("seed")], 7n]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [
              sym("or"),
              [sym("and"), [sym("!="), sym("ta"), 0n], [sym("!="), sym("ta"), 6n]],
              [sym("and"), [sym("!="), sym("tb"), 0n], [sym("!="), sym("tb"), 6n]]
            ],
            [sym("and"), [sym("!="), sym("tk"), 0n], [sym("!="), sym("tk"), 6n]]
          ],
          [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [sym("$x12"), [sym("or"), sym("ta"), sym("tb")], [sym("tailcall"), "rt_prim_oob_val"]],
        [
          sym("$x9"),
          [
            sym("lo"),
            [sym("sar"), [sym("val->i64"), sym("start")], 3n],
            sym("hi"),
            [sym("sar"), [sym("val->i64"), sym("end")], 3n]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("or"), [sym("<"), sym("lo"), 0n], [sym("<"), sym("hi"), sym("lo")]],
              [sym(">"), sym("hi"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("$x9"),
            [
              sym("k"),
              [
                sym("if"),
                [sym("=="), sym("tk"), 0n],
                [sym("sar"), [sym("val->i64"), sym("seed")], 3n],
                [sym("call"), "rt_w1d_val_to_low_u64", sym("seed")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [
                sym("call-void"),
                "rt_w1d_sb_charge",
                [sym("+"), 1n, [sym("shr"), [sym("-"), sym("hi"), sym("lo")], 6n]]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("p"),
                  sym("ptr"),
                  [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], [sym("+"), sym("lo"), 14n]]]
                ]
              ],
              [
                sym("$x14"),
                [sym("=="), sym("mode"), 0n],
                [
                  sym("fix-word"),
                  [
                    sym("shl"),
                    [
                      sym("call"),
                      "rt_w1d_xxh32_core",
                      sym("p"),
                      [sym("-"), sym("hi"), sym("lo")],
                      [sym("and"), sym("k"), 4294967295n]
                    ],
                    3n
                  ]
                ]
              ],
              [
                sym("$x9"),
                [
                  sym("h"),
                  [
                    sym("call"),
                    "rt_w1d_xxh64_core",
                    sym("p"),
                    [sym("-"), sym("hi"), sym("lo")],
                    sym("k"),
                    -7046029288634856825n,
                    -4417276706812531889n
                  ]
                ],
                [
                  sym("$x14"),
                  [sym("=="), sym("mode"), 2n],
                  [sym("fix-word"), [sym("shl"), [sym("and"), sym("h"), 4294967295n], 3n]]
                ],
                [sym("tailcall"), "rt_w1d_u64_to_val", sym("h")]
              ]
            ]
          ]
        ]
      ]
    ],
    [sym("routine"), "rt_b_bytes_xxh32", 7n, 0n],
    [sym("routine"), "rt_b_bytes_xxh64", 7n, 1n],
    [sym("routine"), "rt_b_bytes_xxh64_low", 7n, 2n],
    [
      sym("routine"),
      "rt_w1d_xxh32_core",
      [[sym("p"), sym("ptr")], [sym("$x7"), sym("n"), sym("k")]],
      sym("i64"),
      [
        sym("let"),
        [
          [sym("h"), sym("i64"), [sym("+"), sym("k"), 374761393n]],
          [sym("q"), sym("ptr"), sym("p")],
          [sym("m"), sym("i64"), sym("n")]
        ],
        [
          sym("if"),
          [sym(">="), sym("n"), 16n],
          [
            sym("$x9"),
            [
              sym("v1"),
              [sym("+"), sym("k"), 606290984n],
              sym("v2"),
              [sym("+"), sym("k"), 2246822519n],
              sym("v3"),
              sym("k"),
              sym("v4"),
              [sym("+"), sym("k"), 1640531535n],
              sym("c"),
              [sym("shr"), sym("n"), 4n]
            ],
            [
              sym("while"),
              [sym(">"), sym("c"), 0n],
              [-51n, sym("v1"), 0n, sym("v2"), 4n, sym("v3"), 8n, sym("v4"), 12n],
              [sym("set!"), sym("q"), [sym("ptr+"), sym("q"), 16n]],
              [sym("$x24"), sym("c"), 1n]
            ],
            [
              sym("$x10"),
              sym("h"),
              [
                sym("$x40"),
                [sym("rotr32"), sym("v1"), 31n],
                [sym("rotr32"), sym("v2"), 25n],
                [sym("+"), [sym("rotr32"), sym("v3"), 20n], [sym("rotr32"), sym("v4"), 14n]]
              ],
              sym("m"),
              [sym("and"), sym("n"), 15n]
            ]
          ]
        ],
        [sym("$x23"), sym("h"), sym("n")],
        [
          sym("while"),
          [sym(">="), sym("m"), 4n],
          [
            sym("$x10"),
            sym("h"),
            [
              sym("*"),
              [sym("rotr32"), [sym("+"), sym("h"), [sym("*"), [sym("$x29"), sym("q"), 0n], -1028477379n]], 15n],
              668265263n
            ],
            sym("q"),
            [sym("ptr+"), sym("q"), 4n]
          ],
          [sym("$x24"), sym("m"), 4n]
        ],
        [
          sym("while"),
          [sym(">"), sym("m"), 0n],
          [
            sym("$x10"),
            sym("h"),
            [
              sym("*"),
              [sym("rotr32"), [sym("+"), sym("h"), [sym("*"), [sym("$x5"), sym("q"), 0n], 374761393n]], 21n],
              -1640531535n
            ],
            sym("q"),
            [sym("ptr+"), sym("q"), 1n]
          ],
          [sym("set!"), sym("m"), [sym("-"), sym("m"), 1n]]
        ],
        [
          sym("$x10"),
          sym("h"),
          [sym("and"), sym("h"), 4294967295n],
          sym("h"),
          [
            sym("and"),
            [sym("*"), [sym("xor"), sym("h"), [sym("shr"), sym("h"), 15n]], -2048144777n],
            4294967295n
          ],
          sym("h"),
          [
            sym("and"),
            [sym("*"), [sym("xor"), sym("h"), [sym("shr"), sym("h"), 13n]], -1028477379n],
            4294967295n
          ]
        ],
        [sym("ret"), [sym("xor"), sym("h"), [sym("shr"), sym("h"), 16n]]]
      ]
    ]
  ];
}

/** Compact Group E bytes, vector, and SIMD routines (part 5). */
// local
function xaAirRtW1dBgrp5(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_xxh64_core",
      [[sym("p"), sym("ptr")], [sym("$x7"), sym("n"), sym("k"), sym("p1"), sym("p2")]],
      sym("i64"),
      [
        sym("let"),
        [
          [sym("h"), sym("i64"), [sym("+"), sym("k"), 2870177450012600261n]],
          [sym("q"), sym("ptr"), sym("p")],
          [sym("m"), sym("i64"), sym("n")]
        ],
        [
          sym("if"),
          [sym(">="), sym("n"), 32n],
          [
            sym("$x9"),
            [
              sym("v1"),
              [sym("$x40"), sym("k"), sym("p1"), sym("p2")],
              sym("v2"),
              [sym("+"), sym("k"), sym("p2")],
              sym("v3"),
              sym("k"),
              sym("v4"),
              [sym("-"), sym("k"), sym("p1")],
              sym("c"),
              [sym("shr"), sym("n"), 6n]
            ],
            [
              sym("while"),
              [sym(">"), sym("c"), 0n],
              [
                -49n,
                sym("v1"),
                0n,
                sym("v2"),
                8n,
                sym("v3"),
                16n,
                sym("v4"),
                24n,
                sym("v1"),
                32n,
                sym("v2"),
                40n,
                sym("v3"),
                48n,
                sym("v4"),
                56n
              ],
              [sym("set!"), sym("q"), [sym("ptr+"), sym("q"), 64n]],
              [sym("$x24"), sym("c"), 1n]
            ],
            [
              sym("$x12"),
              [sym("and"), sym("n"), 32n],
              [
                sym("progn"),
                [-49n, sym("v1"), 0n, sym("v2"), 8n, sym("v3"), 16n, sym("v4"), 24n],
                [sym("set!"), sym("q"), [sym("ptr+"), sym("q"), 32n]]
              ]
            ],
            [
              sym("set!"),
              sym("h"),
              [
                sym("$x40"),
                [79n, sym("v1"), 1n, 63n],
                [79n, sym("v2"), 7n, 57n],
                [sym("+"), [79n, sym("v3"), 12n, 52n], [79n, sym("v4"), 18n, 46n]]
              ]
            ],
            [-50n, sym("v1"), sym("v2"), sym("v3"), sym("v4")],
            [sym("set!"), sym("m"), [sym("and"), sym("n"), 31n]]
          ]
        ],
        [sym("$x23"), sym("h"), sym("n")],
        [
          sym("while"),
          [sym(">="), sym("m"), 8n],
          [
            sym("$x9"),
            [sym("w"), [sym("*"), [sym("load"), sym("i64"), sym("q"), 0n], sym("p2")]],
            [
              sym("$x10"),
              sym("h"),
              [sym("xor"), sym("h"), [sym("*"), [79n, sym("w"), 31n, 33n], sym("p1")]],
              sym("h"),
              [sym("$x22"), [79n, sym("h"), 27n, 37n], sym("p1"), -8796714831421723037n]
            ]
          ],
          [sym("set!"), sym("q"), [sym("ptr+"), sym("q"), 8n]],
          [sym("$x24"), sym("m"), 8n]
        ],
        [
          sym("$x11"),
          [sym(">="), sym("m"), 4n],
          [
            sym("$x10"),
            sym("h"),
            [sym("xor"), sym("h"), [sym("*"), [sym("$x29"), sym("q"), 0n], sym("p1")]],
            sym("h"),
            [sym("$x22"), [79n, sym("h"), 23n, 41n], sym("p2"), 1609587929392839161n],
            sym("q"),
            [sym("ptr+"), sym("q"), 4n]
          ],
          [sym("$x24"), sym("m"), 4n]
        ],
        [
          sym("while"),
          [sym(">"), sym("m"), 0n],
          [
            sym("$x10"),
            sym("h"),
            [sym("xor"), sym("h"), [sym("*"), [sym("$x5"), sym("q"), 0n], 2870177450012600261n]],
            sym("h"),
            [sym("*"), [79n, sym("h"), 11n, 53n], sym("p1")],
            sym("q"),
            [sym("ptr+"), sym("q"), 1n]
          ],
          [sym("set!"), sym("m"), [sym("-"), sym("m"), 1n]]
        ],
        [
          sym("$x10"),
          sym("h"),
          [sym("*"), [sym("xor"), sym("h"), [sym("shr"), sym("h"), 33n]], sym("p2")],
          sym("h"),
          [sym("*"), [sym("xor"), sym("h"), [sym("shr"), sym("h"), 29n]], 1609587929392839161n]
        ],
        [sym("ret"), [sym("xor"), sym("h"), [sym("shr"), sym("h"), 32n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_push_raw",
      [[sym("sb"), sym("val")], [sym("$x7"), sym("v"), sym("k"), sym("unique")]],
      sym("val"),
      [
        sym("let-mv"),
        [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
        [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("k"), sym("unique")],
        [sym("tailcall"), "rt_w1d_strbuf_word_commit", sym("out"), sym("v"), sym("k"), sym("n")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_push_raw_fbip",
      [[sym("sb"), sym("val")], [sym("$x7"), sym("v"), sym("k")]],
      sym("val"),
      [
        sym("$x9"),
        [sym("ws"), [sym("val->i64"), sym("sb")]],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("ws"), 7n], 5n],
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
          ],
          "rt_w1d_strbuf_push_raw",
          sym("sb"),
          sym("v"),
          sym("k"),
          1n
        ],
        [
          sym("let"),
          [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("ws")]]],
          [
            sym("$x16"),
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5n], 248n], 208n],
            "rt_w1d_strbuf_push_raw",
            sym("sb"),
            sym("v"),
            sym("k"),
            1n
          ],
          [
            sym("let"),
            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3n]]],
            [
              sym("$x16"),
              [
                sym("or"),
                [sym("u>"), [sym("+"), sym("n"), sym("k")], [sym("load"), sym("i64"), sym("p"), 11n]],
                [sym("=="), [sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0n]
              ],
              "rt_w1d_strbuf_push_raw",
              sym("sb"),
              sym("v"),
              sym("k"),
              1n
            ],
            [sym("tailcall"), "rt_w1d_strbuf_word_commit", sym("sb"), sym("v"), sym("k"), sym("n")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_strbuf_push_f64",
      5n,
      sym("x"),
      [
        sym("tailcall"),
        "rt_w1d_strbuf_push_raw",
        sym("sb"),
        [sym("f64->bits"), [sym("call"), "rt_w1d_val_to_f64", sym("x")]],
        8n,
        0n
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_push_f64",
      5n,
      sym("x"),
      [
        sym("tailcall"),
        "rt_w1d_strbuf_push_raw_fbip",
        sym("sb"),
        [sym("f64->bits"), [sym("call"), "rt_w1d_val_to_f64", sym("x")]],
        8n
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_f32_push_bits",
      [[sym("x"), sym("val")]],
      sym("i64"),
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), [sym("val->i64"), sym("x")], 7n]]],
        [
          sym("$x14"),
          [sym("or"), [sym("=="), sym("tg"), 0n], [sym("=="), sym("tg"), 6n]],
          [sym("zext"), sym("i64"), [sym("call"), "rt_w1d_val_to_f32_bits", sym("x")]]
        ],
        [
          sym("ret"),
          [
            sym("zext"),
            sym("i64"),
            [sym("f32->bits"), [sym("f64->f32"), [sym("call"), "rt_w1d_val_to_f64", sym("x")]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_strbuf_push_f32",
      5n,
      sym("x"),
      [
        sym("tailcall"),
        "rt_w1d_strbuf_push_raw",
        sym("sb"),
        [sym("call"), "rt_w1d_f32_push_bits", sym("x")],
        4n,
        0n
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_push_f32",
      5n,
      sym("x"),
      [
        sym("tailcall"),
        "rt_w1d_strbuf_push_raw_fbip",
        sym("sb"),
        [sym("call"), "rt_w1d_f32_push_bits", sym("x")],
        4n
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
            sym("$x16"),
            [
              sym("and"),
              [sym(">="), [sym("-"), sym("slen"), sym("start")], 64n],
              [
                sym("!="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                0n
              ]
            ],
            "rt_w1x_find_byte_avx",
            sym("sp"),
            sym("start"),
            sym("slen"),
            sym("target")
          ],
          [sym("tailcall"), "rt_w1x_find_byte_sse", sym("sp"), sym("start"), sym("slen"), sym("target")]
        ],
        [
          sym("aarch64"),
          [
            sym("$x16"),
            [sym(">="), [sym("-"), sym("slen"), sym("start")], 16n],
            "rt_w1x_find_byte_sse",
            sym("sp"),
            sym("start"),
            sym("slen"),
            sym("target")
          ],
          [
            sym("$x8"),
            [
              sym("pos"),
              sym("start"),
              sym("lim"),
              [sym("-"), sym("slen"), 8n],
              sym("ones"),
              72340172838076673n,
              sym("highs"),
              -9187201950435737472n,
              sym("pat"),
              [sym("*"), sym("target"), sym("ones")]
            ],
            [
              sym("while"),
              [sym("<="), sym("pos"), sym("lim")],
              [
                sym("$x8"),
                [
                  sym("x"),
                  [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("pos")], sym("pat")],
                  sym("hz"),
                  [
                    sym("and"),
                    [sym("and"), [sym("-"), sym("x"), sym("ones")], [sym("xor"), sym("x"), -1n]],
                    sym("highs")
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
            sym("$x8"),
            [
              sym("pos"),
              sym("start"),
              sym("lim"),
              [sym("-"), sym("slen"), 8n],
              sym("ones"),
              72340172838076673n,
              sym("highs"),
              -9187201950435737472n,
              sym("pat"),
              [sym("*"), sym("target"), sym("ones")]
            ],
            [
              sym("while"),
              [sym("<="), sym("pos"), sym("lim")],
              [
                sym("$x8"),
                [
                  sym("x"),
                  [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("pos")], sym("pat")],
                  sym("hz"),
                  [
                    sym("and"),
                    [sym("and"), [sym("-"), sym("x"), sym("ones")], [sym("xor"), sym("x"), -1n]],
                    sym("highs")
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
    ]
  ];
}

/** Compact Group E bytes, vector, and SIMD routines (part 6). */
// local
function xaAirRtW1dBgrp6(): unknown {
  return [[sym("routine"), "rt_w1d_find_byte_short", [[sym("sp"), sym("ptr")], [sym("$x7"), sym("p1"), sym("slen"), sym("target")]], sym("val"), [
    sym("impl"),
    [
      sym("x86-64"),
      [
        sym("if"),
        [sym("<="), [sym("+"), sym("p1"), 16n], sym("slen")],
        [
          sym("let*"),
          [
            [
              sym("vt"),
              [sym("vec"), sym("i8"), 16n],
              [sym("vbcast"), [sym("vec"), sym("i8"), 16n], sym("target")]
            ],
            [
              sym("m0"),
              sym("i64"),
              [
                sym("vmask"),
                [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("p1")], sym("vt")]
              ]
            ]
          ],
          [
            sym("$x14"),
            [sym("!="), sym("m0"), 0n],
            [sym("fix-word"), [sym("shl"), [sym("+"), sym("p1"), [sym("ctz"), sym("m0")]], 3n]]
          ],
          [
            sym("$x9"),
            [sym("pos"), [sym("+"), sym("p1"), 16n], sym("cap"), [sym("+"), sym("p1"), 144n]],
            [sym("$x15"), [sym(">"), sym("cap"), sym("slen")], sym("cap"), sym("slen")],
            [
              sym("while"),
              [sym("<="), [sym("+"), sym("pos"), 32n], sym("cap")],
              [
                sym("let"),
                [
                  [
                    sym("v0"),
                    [sym("vec"), sym("i8"), 16n],
                    [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos")], sym("vt")]
                  ],
                  [
                    sym("v1"),
                    [sym("vec"), sym("i8"), 16n],
                    [
                      sym("veq"),
                      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), [sym("+"), sym("pos"), 16n]],
                      sym("vt")
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("vmask"), [sym("vor"), sym("v0"), sym("v1")]], 0n],
                  [
                    sym("let"),
                    [[sym("ma"), sym("i64"), [sym("vmask"), sym("v0")]]],
                    [
                      sym("if"),
                      [sym("!="), sym("ma"), 0n],
                      [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("ma")]], 3n]]],
                      [
                        sym("ret"),
                        [
                          sym("fix-word"),
                          [sym("shl"), [sym("+"), [sym("+"), sym("pos"), 16n], [sym("ctz"), [sym("vmask"), sym("v1")]]], 3n]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 32n]]
            ],
            [
              sym("if"),
              [sym("<="), [sym("+"), sym("pos"), 16n], sym("cap")],
              [
                sym("let"),
                [
                  [
                    sym("m1"),
                    sym("i64"),
                    [
                      sym("vmask"),
                      [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos")], sym("vt")]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("m1"), 0n],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m1")]], 3n]]]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]]
              ]
            ],
            [sym("if"), [sym("=="), sym("pos"), sym("slen")], [sym("ret"), [sym("i64->val"), -8n]]],
            [
              sym("if"),
              [sym("<"), [sym("-"), sym("slen"), sym("pos")], 16n],
              [
                sym("$x8"),
                [
                  sym("last"),
                  [sym("-"), sym("slen"), 16n],
                  sym("mt"),
                  [
                    sym("shr"),
                    [
                      sym("vmask"),
                      [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("last")], sym("vt")]
                    ],
                    [sym("-"), sym("pos"), sym("last")]
                  ]
                ],
                [
                  sym("ret"),
                  [
                    sym("if"),
                    [sym("!="), sym("mt"), 0n],
                    [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("mt")]], 3n]],
                    [sym("i64->val"), -8n]
                  ]
                ]
              ]
            ],
            [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("pos"), sym("slen"), sym("target")]
          ]
        ]
      ],
      [
        sym("if"),
        [sym("<"), [sym("-"), sym("slen"), sym("p1")], 8n],
        [
          sym("$x9"),
          [sym("pos"), sym("p1")],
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
      [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p1"), sym("slen"), sym("target")]
    ],
    [
      sym("aarch64"),
      [
        sym("if"),
        [sym("<="), [sym("+"), sym("p1"), 16n], sym("slen")],
        [
          sym("let*"),
          [
            [
              sym("vt"),
              [sym("vec"), sym("i8"), 16n],
              [sym("vbcast"), [sym("vec"), sym("i8"), 16n], sym("target")]
            ],
            [
              sym("e0"),
              [sym("vec"), sym("i8"), 16n],
              [
                sym("veq"),
                [sym("vload"), [sym("vec"), sym("i8"), 16n], [sym("ptr+"), sym("sp"), sym("p1")], 0n],
                sym("vt")
              ]
            ]
          ],
          [
            sym("$x14"),
            [sym("!="), [sym("vred"), sym("min"), sym("e0")], 0n],
            [sym("fix-word"), [sym("shl"), [sym("+"), sym("p1"), [sym("ctz"), [sym("vmask"), sym("e0")]]], 3n]]
          ],
          [
            sym("$x9"),
            [sym("p2"), [sym("+"), sym("p1"), 16n]],
            [sym("if"), [sym("=="), sym("p2"), sym("slen")], [sym("ret"), [sym("i64->val"), -8n]]],
            [
              sym("if"),
              [sym("<="), [sym("+"), sym("p2"), 16n], sym("slen")],
              [
                sym("let"),
                [
                  [
                    sym("e1"),
                    [sym("vec"), sym("i8"), 16n],
                    [
                      sym("veq"),
                      [sym("vload"), [sym("vec"), sym("i8"), 16n], [sym("ptr+"), sym("sp"), sym("p2")], 0n],
                      sym("vt")
                    ]
                  ]
                ],
                [
                  sym("$x12"),
                  [sym("vred"), sym("min"), sym("e1")],
                  [
                    sym("ret"),
                    [sym("fix-word"), [sym("shl"), [sym("+"), sym("p2"), [sym("ctz"), [sym("vmask"), sym("e1")]]], 3n]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("+"), sym("p2"), 16n], sym("slen")],
                  [sym("ret"), [sym("i64->val"), -8n]]
                ],
                [
                  sym("tailcall"),
                  "rt_w1d_find_byte_words",
                  sym("sp"),
                  [sym("+"), sym("p2"), 16n],
                  sym("slen"),
                  sym("target")
                ]
              ]
            ],
            [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p2"), sym("slen"), sym("target")]
          ]
        ]
      ],
      [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p1"), sym("slen"), sym("target")]
    ],
    [
      sym("portable"),
      [
        sym("$x16"),
        [sym(">"), [sym("+"), sym("p1"), 8n], sym("slen")],
        "rt_w1d_find_byte_words",
        sym("sp"),
        sym("p1"),
        sym("slen"),
        sym("target")
      ],
      [
        sym("$x8"),
        [
          sym("ones"),
          72340172838076673n,
          sym("pat"),
          [sym("*"), sym("target"), sym("ones")],
          sym("x0"),
          [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("p1")], sym("pat")],
          sym("hz0"),
          [
            sym("and"),
            [sym("and"), [sym("-"), sym("x0"), sym("ones")], [sym("xor"), sym("x0"), -1n]],
            -9187201950435737472n
          ]
        ],
        [
          sym("$x14"),
          [sym("!="), sym("hz0"), 0n],
          [
            sym("fix-word"),
            [sym("shl"), [sym("+"), sym("p1"), [sym("shr"), [sym("ctz"), sym("hz0")], 3n]], 3n]
          ]
        ],
        [
          sym("tailcall"),
          "rt_w1d_find_byte_words",
          sym("sp"),
          [sym("+"), sym("p1"), 8n],
          sym("slen"),
          sym("target")
        ]
      ]
    ]
  ]], [
    sym("routine"),
    "rt_b_bytes_find_byte",
    [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("byte_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("$x9"),
      [
        sym("ws"),
        [sym("val->i64"), sym("s")],
        sym("wstart"),
        [sym("val->i64"), sym("start")],
        sym("wb"),
        [sym("val->i64"), sym("byte_v")]
      ],
      [
        sym("$x16"),
        [
          sym("or"),
          [
            sym("!="),
            [sym("and"), [sym("or"), [sym("+"), sym("ws"), 6n], [sym("or"), sym("wstart"), sym("wb")]], 7n],
            0n
          ],
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
        ],
        "rt_w1d_bytes_find_byte_full",
        [sym("i64->val"), sym("ws")],
        [sym("i64->val"), sym("wstart")],
        [sym("i64->val"), sym("wb")]
      ],
      [
        sym("$x9"),
        [
          sym("pos"),
          [sym("sar"), sym("wstart"), 3n],
          sym("slen"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]
        ],
        [
          sym("if"),
          [sym("u>="), sym("pos"), sym("slen")],
          [
            sym("if"),
            [sym("<"), sym("pos"), 0n],
            [
              sym("tailcall"),
              "rt_w1d_bytes_find_byte_full",
              [sym("i64->val"), sym("ws")],
              [sym("i64->val"), sym("wstart")],
              [sym("i64->val"), sym("wb")]
            ],
            [sym("ret"), [sym("i64->val"), -8n]]
          ]
        ],
        [
          sym("tailcall"),
          "rt_w1d_find_byte_short",
          [sym("i64->ptr"), [sym("+"), sym("ws"), 14n]],
          sym("pos"),
          sym("slen"),
          [sym("and"), [sym("sar"), sym("wb"), 3n], 255n]
        ]
      ]
    ]
  ], [
    sym("routine"),
    "rt_b_bytes_skip_ws",
    [[sym("s"), sym("val")], [sym("start"), sym("val")]],
    sym("val"),
    [
      sym("$x9"),
      [sym("ws"), [sym("val->i64"), sym("s")], sym("wstart"), [sym("val->i64"), sym("start")]],
      [
        sym("$x16"),
        [
          sym("or"),
          [sym("!="), [sym("and"), [sym("or"), [sym("+"), sym("ws"), 6n], sym("wstart")], 7n], 0n],
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
        ],
        "rt_w1d_bytes_skip_ws_full",
        [sym("i64->val"), sym("ws")],
        [sym("i64->val"), sym("wstart")]
      ],
      [
        sym("$x9"),
        [
          sym("pos"),
          [sym("sar"), sym("wstart"), 3n],
          sym("slen"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]
        ],
        [
          sym("if"),
          [sym("u>="), sym("pos"), sym("slen")],
          [
            sym("if"),
            [sym("<"), sym("pos"), 0n],
            [
              sym("tailcall"),
              "rt_w1d_bytes_skip_ws_full",
              [sym("i64->val"), sym("ws")],
              [sym("i64->val"), sym("wstart")]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
          ]
        ],
        [
          sym("$x9"),
          [sym("b0"), [sym("$x5"), [sym("i64->ptr"), sym("ws")], [sym("+"), sym("pos"), 14n]]],
          [-68n, sym("b0"), [sym("ret"), [sym("i64->val"), sym("wstart")]]]
        ],
        [
          sym("$x9"),
          [sym("pos1"), [sym("+"), sym("pos"), 1n]],
          [
            sym("if"),
            [sym(">="), sym("pos1"), sym("slen")],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
          ],
          [
            sym("$x9"),
            [sym("b1"), [sym("$x5"), [sym("i64->ptr"), sym("ws")], [sym("+"), sym("pos"), 15n]]],
            [-68n, sym("b1"), [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 8n]]]]
          ],
          [
            sym("$x9"),
            [sym("pos2"), [sym("+"), sym("pos"), 2n]],
            [
              sym("if"),
              [sym(">="), sym("pos2"), sym("slen")],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
            ],
            [
              sym("impl"),
              [
                sym("x86-64"),
                [
                  sym("let"),
                  [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14n]]]],
                  [
                    sym("if"),
                    [sym("<="), [sym("+"), sym("pos2"), 16n], sym("slen")],
                    [
                      sym("let*"),
                      [
                        [
                          sym("vsp"),
                          [sym("vec"), sym("i8"), 16n],
                          [
                            sym("vload"),
                            [sym("vec"), sym("i8"), 16n],
                            [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_ws"]]],
                            96n
                          ]
                        ],
                        [
                          sym("m"),
                          sym("i64"),
                          [
                            sym("xor"),
                            [
                              sym("vmask"),
                              [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos2")], sym("vsp")]
                            ],
                            65535n
                          ]
                        ]
                      ],
                      [
                        sym("$x12"),
                        sym("m"),
                        [
                          sym("$x8"),
                          [
                            sym("p0"),
                            [sym("+"), sym("pos2"), [sym("ctz"), sym("m")]],
                            sym("b"),
                            [sym("$x5"), sym("sp"), sym("p0")]
                          ],
                          [-69n, sym("b"), sym("p0")],
                          [
                            sym("tailcall"),
                            "rt_w1d_skip_ws_rest",
                            [sym("+"), sym("ws"), 14n],
                            [sym("+"), sym("p0"), 1n],
                            sym("slen")
                          ]
                        ]
                      ],
                      [
                        sym("tailcall"),
                        "rt_w1d_skip_ws_rest",
                        [sym("+"), sym("ws"), 14n],
                        [sym("+"), sym("pos2"), 16n],
                        sym("slen")
                      ]
                    ]
                  ],
                  [sym("tailcall"), "rt_w1d_skip_ws_rest", [sym("+"), sym("ws"), 14n], sym("pos2"), sym("slen")]
                ]
              ],
              [
                sym("portable"),
                [sym("tailcall"), "rt_w1d_skip_ws_rest", [sym("+"), sym("ws"), 14n], sym("pos2"), sym("slen")]
              ]
            ]
          ]
        ]
      ]
    ]
  ]];
}

/** Compact Group E bytes, vector, and SIMD routines (part 7). */
// local
function xaAirRtW1dBgrp7(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_skip_ws_rest",
      [[sym("$x7"), sym("sp_i"), sym("pos"), sym("slen")]],
      sym("val"),
      [
        sym("let"),
        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("sp_i")]]],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("if"),
              [sym("<="), [sym("+"), sym("pos"), 16n], sym("slen")],
              [
                sym("let*"),
                [
                  [
                    sym("vsp"),
                    [sym("vec"), sym("i8"), 16n],
                    [
                      sym("vload"),
                      [sym("vec"), sym("i8"), 16n],
                      [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_ws"]]],
                      96n
                    ]
                  ],
                  [
                    sym("m0"),
                    sym("i64"),
                    [
                      sym("xor"),
                      [
                        sym("vmask"),
                        [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos")], sym("vsp")]
                      ],
                      65535n
                    ]
                  ]
                ],
                [
                  sym("$x12"),
                  sym("m0"),
                  [
                    sym("$x8"),
                    [
                      sym("p0"),
                      [sym("+"), sym("pos"), [sym("ctz"), sym("m0")]],
                      sym("b0"),
                      [sym("$x5"), sym("sp"), sym("p0")]
                    ],
                    [-69n, sym("b0"), sym("p0")],
                    [sym("set!"), sym("pos"), [sym("+"), sym("p0"), 1n]]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]]
                ],
                [
                  sym("if"),
                  [sym("<="), [sym("+"), sym("pos"), 16n], sym("slen")],
                  [
                    sym("$x9"),
                    [sym("nonsp"), 0n],
                    [
                      sym("while"),
                      [sym("=="), 1n, 1n],
                      [
                        sym("$x9"),
                        [
                          sym("m"),
                          [
                            sym("xor"),
                            [
                              sym("vmask"),
                              [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos")], sym("vsp")]
                            ],
                            65535n
                          ]
                        ],
                        [
                          sym("$x13"),
                          sym("m"),
                          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]],
                          [
                            sym("progn"),
                            [sym("$x23"), sym("pos"), [sym("ctz"), sym("m")]],
                            [
                              sym("let"),
                              [[sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                              [-69n, sym("b"), sym("pos")],
                              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
                              [sym("$x23"), sym("nonsp"), 1n],
                              [
                                sym("$x16"),
                                [
                                  sym("and"),
                                  [sym(">="), sym("nonsp"), 2n],
                                  [sym(">="), [sym("-"), sym("slen"), sym("pos")], 32n],
                                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n], 0n]
                                ],
                                "rt_w1x_skip_ws_avx",
                                sym("sp"),
                                sym("pos"),
                                sym("slen")
                              ]
                            ]
                          ]
                        ]
                      ],
                      [sym("if"), [sym(">"), [sym("+"), sym("pos"), 16n], sym("slen")], [sym("break")]]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("while"),
              [sym("<"), sym("pos"), sym("slen")],
              [
                sym("let"),
                [[sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                [-68n, sym("b"), [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]]
              ],
              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
          ],
          [
            sym("aarch64"),
            [
              sym("$x16"),
              [sym(">="), [sym("-"), sym("slen"), sym("pos")], 16n],
              "rt_w1x_skip_ws_avx",
              sym("sp"),
              sym("pos"),
              sym("slen")
            ]
          ]
        ],
        [
          sym("let"),
          [
            [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_ws"]]]],
            [sym("$x2"), sym("lim8"), [sym("-"), sym("slen"), 7n], sym("lim4"), [sym("-"), sym("slen"), 3n]]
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
          [24n, sym("==")],
          [
            sym("while"),
            [sym("<"), sym("pos"), sym("slen")],
            [-65n, sym("c"), sym("pos"), sym("==")],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
          ],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_scan_atom",
      [[sym("s"), sym("val")], [sym("start"), sym("val")]],
      sym("val"),
      [
        sym("$x9"),
        [sym("ws"), [sym("val->i64"), sym("s")], sym("wstart"), [sym("val->i64"), sym("start")]],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), [sym("or"), [sym("+"), sym("ws"), 6n], sym("wstart")], 7n], 0n],
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
          ],
          "rt_w1d_bytes_scan_atom_full",
          [sym("i64->val"), sym("ws")],
          [sym("i64->val"), sym("wstart")]
        ],
        [
          sym("let"),
          [
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]],
            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14n]]],
            [sym("w"), sym("i64"), 0n]
          ],
          [
            sym("let"),
            [[sym("pos"), sym("i64"), [sym("sar"), sym("wstart"), 3n]]],
            [
              sym("if"),
              [sym("u>="), sym("pos"), sym("slen")],
              [
                sym("if"),
                [sym("<"), sym("wstart"), 0n],
                [
                  sym("tailcall"),
                  "rt_w1d_bytes_scan_atom_full",
                  [sym("i64->val"), sym("ws")],
                  [sym("i64->val"), sym("wstart")]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
              ]
            ],
            [
              sym("if"),
              [sym(">"), [sym("+"), sym("pos"), 8n], sym("slen")],
              [
                sym("let"),
                [[sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]],
                [
                  sym("while"),
                  [sym("<"), sym("pos"), sym("slen")],
                  [
                    sym("$x12"),
                    [sym("$x5"), sym("lut"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
              ]
            ],
            [sym("set!"), sym("w"), [sym("load"), sym("i64"), sym("sp"), sym("pos")]]
          ],
          [
            sym("$x9"),
            [sym("m"), [sym("or"), sym("w"), [sym("-"), sym("w"), 3255307777713450285n]]],
            [
              sym("$x9"),
              [sym("x1"), [sym("xor"), sym("w"), 4268070197446523707n]],
              [
                sym("set!"),
                sym("m"),
                [
                  sym("or"),
                  sym("m"),
                  [sym("and"), [sym("-"), sym("x1"), 72340172838076673n], [sym("xor"), sym("x1"), -1n]]
                ]
              ]
            ],
            [
              sym("$x9"),
              [sym("x2"), [sym("xor"), sym("w"), 6944656592455360608n]],
              [
                sym("set!"),
                sym("m"),
                [
                  sym("and"),
                  [
                    sym("or"),
                    sym("m"),
                    [sym("and"), [sym("-"), sym("x2"), 72340172838076673n], [sym("xor"), sym("x2"), -1n]]
                  ],
                  -9187201950435737472n
                ]
              ]
            ],
            [
              sym("$x16"),
              [sym("=="), sym("m"), 0n],
              "rt_w1d_scan_atom_rest",
              sym("sp"),
              [sym("+"), [sym("sar"), sym("wstart"), 3n], 8n],
              sym("slen")
            ],
            [
              sym("$x8"),
              [
                sym("k8"),
                [sym("and"), [sym("ctz"), sym("m")], 56n],
                sym("b"),
                [sym("$x21"), sym("w"), sym("k8"), 255n]
              ],
              [
                sym("$x11"),
                [
                  sym("or"),
                  [sym("u>="), sym("b"), 64n],
                  [sym("=="), [sym("$x21"), 576482214255011328n, sym("b"), 1n], 0n]
                ],
                [sym("$x14"), [sym("=="), sym("b"), 96n], [sym("i64->val"), [sym("+"), sym("wstart"), sym("k8")]]],
                [sym("set!"), sym("m"), [sym("and"), sym("m"), [sym("-"), sym("m"), 1n]]],
                [
                  sym("let"),
                  [[sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]],
                  [
                    sym("while"),
                    [sym("!="), sym("m"), 0n],
                    [
                      sym("$x9"),
                      [sym("k2"), [sym("and"), [sym("ctz"), sym("m")], 56n]],
                      [
                        sym("$x12"),
                        [sym("$x5"), sym("lut"), [sym("$x21"), sym("w"), sym("k2"), 255n]],
                        [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), sym("k2")]]]
                      ],
                      [sym("set!"), sym("m"), [sym("and"), sym("m"), [sym("-"), sym("m"), 1n]]]
                    ]
                  ]
                ],
                [
                  sym("tailcall"),
                  "rt_w1d_scan_atom_rest",
                  sym("sp"),
                  [sym("+"), [sym("sar"), sym("wstart"), 3n], 8n],
                  sym("slen")
                ]
              ],
              [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), sym("k8")]]]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Compact Group E bytes, vector, and SIMD routines (part 8). */
// local
function xaAirRtW1dBgrp8(): unknown {
  return [[
    sym("routine"),
    "rt_w1d_scan_atom_rest",
    [[sym("sp"), sym("ptr")], [sym("$x7"), sym("pos"), sym("slen")]],
    sym("val"),
    [
      sym("impl"),
      [
        sym("x86-64"),
        [
          sym("if"),
          [sym("<="), [sym("+"), sym("pos"), 16n], sym("slen")],
          [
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
              [
                sym("v0"),
                [sym("vec"), sym("i8"), 16n],
                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos")]
              ],
              [
                sym("m0"),
                sym("i64"),
                [
                  sym("vmask"),
                  [
                    sym("vor"),
                    [sym("vor"), [sym("vadd"), sym("v0"), sym("k211")], sym("v0")],
                    [sym("vor"), [sym("veq"), sym("v0"), sym("k59")], [sym("veq"), sym("v0"), sym("k96")]]
                  ]
                ]
              ]
            ],
            [32n, sym("m0"), sym("idx0")],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]],
            [
              sym("if"),
              [sym("<="), [sym("+"), sym("pos"), 16n], sym("slen")],
              [
                sym("let*"),
                [
                  [
                    sym("v1"),
                    [sym("vec"), sym("i8"), 16n],
                    [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos")]
                  ],
                  [
                    sym("m1"),
                    sym("i64"),
                    [
                      sym("vmask"),
                      [
                        sym("vor"),
                        [sym("vor"), [sym("vadd"), sym("v1"), sym("k211")], sym("v1")],
                        [sym("vor"), [sym("veq"), sym("v1"), sym("k59")], [sym("veq"), sym("v1"), sym("k96")]]
                      ]
                    ]
                  ]
                ],
                [32n, sym("m1"), sym("idx1")],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]]
              ]
            ],
            [
              sym("$x16"),
              [
                sym("and"),
                [sym(">="), [sym("-"), sym("slen"), sym("pos")], 32n],
                [
                  sym("!="),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                  0n
                ]
              ],
              "rt_w1x_scan_atom_avx",
              sym("sp"),
              sym("pos"),
              sym("slen")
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
                    [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos")]
                  ],
                  [
                    sym("m"),
                    sym("i64"),
                    [
                      sym("vmask"),
                      [
                        sym("vor"),
                        [sym("vor"), [sym("vadd"), sym("v"), sym("k211")], sym("v")],
                        [sym("vor"), [sym("veq"), sym("v"), sym("k59")], [sym("veq"), sym("v"), sym("k96")]]
                      ]
                    ]
                  ]
                ],
                [
                  sym("$x12"),
                  sym("m"),
                  [
                    sym("let"),
                    [[sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]],
                    [
                      sym("while"),
                      [sym("!="), sym("m"), 0n],
                      [
                        sym("$x9"),
                        [sym("idx"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]]],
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
                          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("idx"), 3n]]]
                        ],
                        [sym("set!"), sym("m"), [sym("and"), sym("m"), [sym("-"), sym("m"), 1n]]]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]]
              ]
            ]
          ]
        ]
      ],
      [
        sym("aarch64"),
        [
          sym("$x16"),
          [sym("<="), [sym("+"), sym("pos"), 16n], sym("slen")],
          "rt_w1x_scan_atom_avx",
          sym("sp"),
          sym("pos"),
          sym("slen")
        ]
      ],
      [
        sym("portable"),
        [
          sym("let"),
          [
            [sym("c01"), sym("i64"), 72340172838076673n],
            [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]
          ],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("pos"), 8n], sym("slen")],
            [
              sym("$x8"),
              [
                sym("w"),
                [sym("load"), sym("i64"), sym("sp"), sym("pos")],
                sym("m"),
                [sym("or"), sym("w"), [sym("-"), sym("w"), 3255307777713450285n]],
                sym("x"),
                [sym("xor"), sym("w"), 4268070197446523707n]
              ],
              [
                sym("$x10"),
                sym("m"),
                [sym("or"), sym("m"), [sym("and"), [sym("-"), sym("x"), sym("c01")], [sym("xor"), sym("x"), -1n]]],
                sym("x"),
                [sym("xor"), sym("w"), 6944656592455360608n],
                sym("m"),
                [
                  sym("and"),
                  [sym("or"), sym("m"), [sym("and"), [sym("-"), sym("x"), sym("c01")], [sym("xor"), sym("x"), -1n]]],
                  -9187201950435737472n
                ]
              ],
              [
                sym("$x13"),
                sym("m"),
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8n]],
                [
                  sym("$x9"),
                  [sym("idx"), [sym("+"), sym("pos"), [sym("shr"), [sym("ctz"), sym("m")], 3n]]],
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
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("idx"), 3n]]]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("idx"), 1n]]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("let"),
      [[sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]],
      [
        sym("while"),
        [sym("<"), sym("pos"), sym("slen")],
        [
          sym("$x12"),
          [sym("$x5"), sym("lut"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
        ],
        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
      ],
      [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
    ]
  ]];
}

/** Compact Group E bytes, vector, and SIMD routines (part 9). */
// local
function xaAirRtW1dBgrp9(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_json_special",
      [[sym("$x7"), sym("sp_i"), sym("pos"), sym("lim")]],
      sym("val"),
      [
        sym("let"),
        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("sp_i")]]],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("$x16"),
              [
                sym("and"),
                [sym(">="), [sym("-"), sym("lim"), sym("pos")], 64n],
                [
                  sym("!="),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                  0n
                ]
              ],
              "rt_w1x_json_special_avx",
              sym("sp"),
              sym("pos"),
              sym("lim")
            ],
            [
              sym("if"),
              [sym("<="), [sym("+"), sym("pos"), 16n], sym("lim")],
              [
                sym("let"),
                [
                  [sym("v32"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 32n]],
                  [sym("qv"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 34n]],
                  [sym("sv"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 92n]]
                ],
                [
                  sym("while"),
                  [sym("<="), [sym("+"), sym("pos"), 16n], sym("lim")],
                  [
                    sym("let*"),
                    [
                      [
                        sym("w"),
                        [sym("vec"), sym("i8"), 16n],
                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos")]
                      ],
                      [sym("hit"), sym("i64"), [sym("vmask"), [31n, sym("w")]]]
                    ],
                    [
                      sym("$x14"),
                      [sym("!="), sym("hit"), 0n],
                      [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("hit")]], 3n]]
                    ]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]]
                ]
              ]
            ]
          ],
          [
            sym("aarch64"),
            [
              sym("if"),
              [sym("<="), [sym("+"), sym("pos"), 16n], sym("lim")],
              [
                sym("let"),
                [
                  [sym("v32"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 32n]],
                  [sym("qv"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 34n]],
                  [sym("sv"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 92n]]
                ],
                [
                  sym("while"),
                  [sym("<="), [sym("+"), sym("pos"), 32n], sym("lim")],
                  [
                    sym("let*"),
                    [
                      [
                        sym("w0"),
                        [sym("vec"), sym("i8"), 16n],
                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos")]
                      ],
                      [
                        sym("w1"),
                        [sym("vec"), sym("i8"), 16n],
                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), [sym("+"), sym("pos"), 16n]]
                      ],
                      [sym("e0"), [sym("vec"), sym("i8"), 16n], [31n, sym("w0")]],
                      [sym("e1"), [sym("vec"), sym("i8"), 16n], [31n, sym("w1")]]
                    ],
                    [
                      sym("if"),
                      [sym("<"), [sym("vred"), sym("min"), [sym("vor"), sym("e0"), sym("e1")]], 0n],
                      [
                        sym("let"),
                        [[sym("m0"), sym("i64"), [sym("vmask"), sym("e0")]]],
                        [
                          sym("if"),
                          [sym("!="), sym("m0"), 0n],
                          [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m0")]], 3n]]]
                        ],
                        [
                          sym("ret"),
                          [
                            sym("fix-word"),
                            [sym("shl"), [sym("+"), [sym("+"), sym("pos"), 16n], [sym("ctz"), [sym("vmask"), sym("e1")]]], 3n]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 32n]]
                ],
                [
                  sym("if"),
                  [sym("<="), [sym("+"), sym("pos"), 16n], sym("lim")],
                  [
                    sym("let*"),
                    [
                      [
                        sym("w"),
                        [sym("vec"), sym("i8"), 16n],
                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos")]
                      ],
                      [sym("acc"), [sym("vec"), sym("i8"), 16n], [31n, sym("w")]]
                    ],
                    [
                      sym("$x14"),
                      [sym("<"), [sym("vred"), sym("min"), sym("acc")], 0n],
                      [
                        sym("fix-word"),
                        [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), [sym("vmask"), sym("acc")]]], 3n]
                      ]
                    ],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("portable"),
            [
              sym("while"),
              [sym("<="), [sym("+"), sym("pos"), 8n], sym("lim")],
              [
                sym("$x8"),
                [
                  sym("w"),
                  [sym("load"), sym("i64"), sym("sp"), sym("pos")],
                  sym("q"),
                  [sym("xor"), sym("w"), 2459565876494606882n],
                  sym("b"),
                  [sym("xor"), sym("w"), 6655295901103053916n],
                  sym("low"),
                  [sym("or"), sym("w"), [sym("-"), sym("w"), 2314885530818453536n]],
                  sym("m"),
                  [
                    sym("or"),
                    sym("low"),
                    [
                      sym("or"),
                      [sym("and"), [sym("-"), sym("q"), 72340172838076673n], [sym("xor"), sym("q"), -1n]],
                      [sym("and"), [sym("-"), sym("b"), 72340172838076673n], [sym("xor"), sym("b"), -1n]]
                    ]
                  ],
                  sym("hit"),
                  [sym("and"), sym("m"), -9187201950435737472n]
                ],
                [
                  sym("$x14"),
                  [sym("!="), sym("hit"), 0n],
                  [
                    sym("fix-word"),
                    [sym("shl"), [sym("+"), sym("pos"), [sym("shr"), [sym("ctz"), sym("hit")], 3n]], 3n]
                  ]
                ]
              ],
              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8n]]
            ]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("pos"), sym("lim")],
          [
            sym("let"),
            [[sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("<"), sym("b"), 32n],
                [sym(">="), sym("b"), 128n],
                [sym("=="), sym("b"), 34n],
                [sym("=="), sym("b"), 92n]
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
            ]
          ],
          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
        ],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("lim"), 3n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1x_json_special_avx",
      [[sym("sp"), sym("ptr")], [sym("$x7"), sym("lo"), sym("hi")]],
      sym("val"),
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("let*"),
            [
              [
                sym("$x2"),
                sym("z"),
                [sym("and"), sym("lo"), 0n],
                sym("c32"),
                [sym("or"), 32n, sym("z")],
                sym("c34"),
                [sym("or"), 34n, sym("z")],
                sym("c92"),
                [sym("or"), 92n, sym("z")]
              ],
              [
                sym("v32"),
                [sym("vec"), sym("i8"), 32n],
                [sym("vbcast"), [sym("vec"), sym("i8"), 32n], sym("c32")]
              ],
              [sym("qv"), [sym("vec"), sym("i8"), 32n], [sym("vbcast"), [sym("vec"), sym("i8"), 32n], sym("c34")]],
              [sym("sv"), [sym("vec"), sym("i8"), 32n], [sym("vbcast"), [sym("vec"), sym("i8"), 32n], sym("c92")]]
            ],
            [
              sym("while"),
              [sym("<="), [sym("+"), sym("lo"), 64n], sym("hi")],
              [
                sym("let*"),
                [
                  [
                    sym("w0"),
                    [sym("vec"), sym("i8"), 32n],
                    [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), sym("lo")]
                  ],
                  [sym("m0"), sym("i64"), [sym("vmask"), [31n, sym("w0")]]],
                  [
                    sym("w1"),
                    [sym("vec"), sym("i8"), 32n],
                    [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), [sym("+"), sym("lo"), 32n]]
                  ],
                  [
                    sym("$x2"),
                    sym("m1"),
                    [sym("vmask"), [31n, sym("w1")]],
                    sym("m"),
                    [sym("$x20"), sym("m0"), sym("m1"), 32n]
                  ]
                ],
                [
                  sym("$x11"),
                  [sym("!="), sym("m"), 0n],
                  [sym("vzeroupper")],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("lo"), [sym("ctz"), sym("m")]], 3n]]]
                ]
              ],
              [sym("$x23"), sym("lo"), 64n]
            ],
            [
              sym("if"),
              [sym("<="), [sym("+"), sym("lo"), 32n], sym("hi")],
              [
                sym("let*"),
                [
                  [
                    sym("w"),
                    [sym("vec"), sym("i8"), 32n],
                    [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), sym("lo")]
                  ],
                  [sym("m"), sym("i64"), [sym("vmask"), [31n, sym("w")]]]
                ],
                [
                  sym("$x11"),
                  [sym("!="), sym("m"), 0n],
                  [sym("vzeroupper")],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("lo"), [sym("ctz"), sym("m")]], 3n]]]
                ],
                [sym("$x23"), sym("lo"), 32n]
              ]
            ],
            [
              sym("if"),
              [sym("<"), sym("lo"), sym("hi")],
              [
                sym("let*"),
                [
                  [sym("last"), sym("i64"), [sym("-"), sym("hi"), 32n]],
                  [
                    sym("w"),
                    [sym("vec"), sym("i8"), 32n],
                    [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), sym("last")]
                  ],
                  [
                    sym("m"),
                    sym("i64"),
                    [sym("shr"), [sym("vmask"), [31n, sym("w")]], [sym("-"), sym("lo"), sym("last")]]
                  ]
                ],
                [
                  sym("$x11"),
                  [sym("!="), sym("m"), 0n],
                  [sym("vzeroupper")],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("lo"), [sym("ctz"), sym("m")]], 3n]]]
                ]
              ]
            ],
            [sym("vzeroupper")],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3n]]]
          ]
        ],
        [
          sym("portable"),
          [sym("tailcall"), "rt_w1d_json_special", [sym("ptr->i64"), sym("sp")], sym("lo"), sym("hi")]
        ]
      ]
    ]
  ];
}

/** Compact Group E bytes, vector, and SIMD routines (part 10). */
// local
function xaAirRtW1dBgrp10(): unknown {
  return [
    [
      sym("routine"),
      "rt_b_bytes_find_json_special",
      9n,
      1n,
      [
        [
          sym("let"),
          [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14n]]]],
          [
            sym("impl"),
            [
              sym("x86-64"),
              [
                sym("$x16"),
                [
                  sym("and"),
                  [sym(">="), [sym("-"), sym("hi"), sym("lo")], 64n],
                  [
                    sym("!="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                    0n
                  ]
                ],
                "rt_w1x_json_special_avx",
                sym("sp"),
                sym("lo"),
                sym("hi")
              ],
              [
                sym("if"),
                [sym(">="), sym("n"), 16n],
                [
                  sym("let"),
                  [
                    [sym("v32"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 32n]],
                    [sym("qv"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 34n]],
                    [sym("sv"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 92n]]
                  ],
                  [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("lo"), 32n], sym("hi")],
                    [
                      sym("let*"),
                      [
                        [
                          sym("w0"),
                          [sym("vec"), sym("i8"), 16n],
                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("lo")]
                        ],
                        [sym("m0"), sym("i64"), [sym("vmask"), [31n, sym("w0")]]],
                        [
                          sym("w1"),
                          [sym("vec"), sym("i8"), 16n],
                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), [sym("+"), sym("lo"), 16n]]
                        ],
                        [
                          sym("$x2"),
                          sym("m1"),
                          [sym("vmask"), [31n, sym("w1")]],
                          sym("hit"),
                          [sym("or"), sym("m0"), [sym("shl"), sym("m1"), 16n]]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("hit"), 0n],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("lo"), [sym("ctz"), sym("hit")]], 3n]]]
                      ]
                    ],
                    [sym("$x23"), sym("lo"), 32n]
                  ],
                  [
                    sym("if"),
                    [sym("<="), [sym("+"), sym("lo"), 16n], sym("hi")],
                    [
                      sym("let*"),
                      [
                        [
                          sym("w"),
                          [sym("vec"), sym("i8"), 16n],
                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("lo")]
                        ],
                        [sym("hit"), sym("i64"), [sym("vmask"), [31n, sym("w")]]]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("hit"), 0n],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("lo"), [sym("ctz"), sym("hit")]], 3n]]]
                      ],
                      [sym("set!"), sym("lo"), [sym("+"), sym("lo"), 16n]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("lo"), sym("hi")],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3n]]]
                  ],
                  [
                    sym("let*"),
                    [
                      [
                        sym("base"),
                        sym("i64"),
                        [
                          sym("select"),
                          [sym("<="), [sym("+"), sym("lo"), 16n], sym("n")],
                          sym("lo"),
                          [sym("-"), sym("n"), 16n]
                        ]
                      ],
                      [
                        sym("w"),
                        [sym("vec"), sym("i8"), 16n],
                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("base")]
                      ],
                      [
                        sym("hit"),
                        sym("i64"),
                        [sym("shr"), [sym("vmask"), [31n, sym("w")]], [sym("-"), sym("lo"), sym("base")]]
                      ]
                    ],
                    [
                      sym("$x12"),
                      sym("hit"),
                      [
                        sym("$x9"),
                        [sym("idx"), [sym("+"), sym("lo"), [sym("ctz"), sym("hit")]]],
                        [
                          sym("ret"),
                          [
                            sym("fix-word"),
                            [sym("shl"), [sym("select"), [sym("<"), sym("idx"), sym("hi")], sym("idx"), sym("hi")], 3n]
                          ]
                        ]
                      ]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3n]]]
                  ]
                ]
              ]
            ],
            [
              sym("portable"),
              [
                sym("if"),
                [sym(">="), [sym("-"), sym("hi"), sym("lo")], 16n],
                [sym("tailcall"), "rt_w1d_json_special", [sym("+"), sym("ws"), 14n], sym("lo"), sym("hi")]
              ]
            ]
          ],
          [
            sym("while"),
            [sym("<"), sym("lo"), sym("hi")],
            [
              sym("let"),
              [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("lo")]]]],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("<"), sym("c"), 32n],
                  [sym(">="), sym("c"), 128n],
                  [sym("=="), sym("c"), 34n],
                  [sym("=="), sym("c"), 92n]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("lo"), 3n]]]
              ]
            ],
            [sym("set!"), sym("lo"), [sym("+"), sym("lo"), 1n]]
          ],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_skip_json_ws",
      9n,
      2n,
      [
        [91n, sym("b0"), 14n, sym("lo")],
        [
          sym("$x9"),
          [sym("p1"), [sym("+"), sym("lo"), 1n]],
          [
            sym("if"),
            [sym("=="), sym("p1"), sym("hi")],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3n]]]
          ],
          [91n, sym("b1"), 15n, sym("p1")],
          [
            sym("$x9"),
            [sym("p2"), [sym("+"), sym("lo"), 2n]],
            [
              sym("if"),
              [sym("=="), sym("p2"), sym("hi")],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3n]]]
            ],
            [sym("tailcall"), "rt_w1d_skip_ws_rest", [sym("+"), sym("ws"), 14n], sym("p2"), sym("hi")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_alloc",
      [[sym("cap"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("$x16"),
        [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
        "rt_w1d_strbuf_alloc_arena",
        sym("cap"),
        sym("n")
      ],
      [
        sym("$x8"),
        [
          sym("size"),
          [sym("and"), [sym("+"), sym("cap"), 32n], -8n],
          sym("cur"),
          [sym("hp-get")],
          sym("nxt"),
          [sym("+"), sym("cur"), sym("size")]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("u<"), sym("size"), 262144n],
            [sym("u>="), sym("nxt"), sym("cur")],
            [sym("u<="), sym("nxt"), [sym("hl-get")]]
          ],
          [
            sym("let"),
            [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
            [sym("hp-set"), sym("nxt")],
            [
              sym("$x3"),
              sym("pp"),
              0n,
              [sym("or"), [sym("shl"), sym("size"), 8n], 208n],
              8n,
              sym("n"),
              16n,
              sym("cap")
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5n]]]
          ]
        ],
        [sym("tailcall"), "rt_w1d_strbuf_alloc_slow", sym("cap"), sym("n"), sym("size")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_strbufp",
      [[sym("sb"), sym("val")]],
      sym("val"),
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]]],
        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 5n], [sym("ret"), [null]]],
        [
          sym("ret"),
          [
            sym("if"),
            [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5n], 248n], 208n],
            [sym("true")],
            [null]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_err",
      [[sym("sb"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("tailcall"),
        "rt_w1d_err_expects_val",
        [sym("data"), "rt_d_ef_strbuf"],
        [sym("val->i64"), sym("sb")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_strbuf_new",
      [[sym("cap"), sym("val")]],
      sym("val"),
      [
        sym("$x8"),
        [sym("w"), [sym("val->i64"), sym("cap")], sym("n"), [sym("sar"), sym("w"), 3n]],
        [
          sym("if"),
          [sym("or"), [sym("!="), [sym("and"), sym("w"), 7n], 0n], [sym("u>"), sym("n"), 268435456n]],
          [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [
          sym("$x9"),
          [sym("size"), [sym("if"), [sym("<"), sym("n"), 32n], 32n, sym("n")]],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("size"), 6n]]]
          ],
          [sym("tailcall"), "rt_w1d_strbuf_alloc", sym("size"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_strbuf_len",
      17n,
      [
        [
          sym("$x16"),
          [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5n], 248n], 208n],
          "rt_w1d_strbuf_err",
          sym("sb")
        ],
        [
          sym("ret"),
          [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 3n], 3n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_writable",
      [[sym("sb"), sym("val")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("obj"),
          [sym("-"), [sym("val->i64"), sym("sb")], 5n],
          sym("ns"),
          [sym("tc-load"), sym("nursery-start")],
          sym("ne"),
          [sym("tc-load"), sym("nursery-end")],
          sym("ab"),
          [sym("tc-load"), sym("arena-base")]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("u>="), sym("obj"), sym("ns")],
            [sym("u>="), sym("obj"), sym("ab")],
            [sym("u<"), sym("obj"), sym("ne")]
          ],
          [sym("ret"), 1n]
        ],
        [
          sym("let"),
          [[sym("mode"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
          [
            sym("if"),
            [
              sym("or"),
              [sym("and"), [sym("!="), sym("mode"), 0n], [sym("!="), sym("mode"), 3n]],
              [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-start")]],
              [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-bump")]]
            ],
            [sym("ret"), 0n]
          ],
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("ab"), 0n], [sym("=="), [sym("tc-load"), sym("arena-depth")], 0n]],
            [sym("ret"), 1n]
          ],
          [
            sym("let*"),
            [
              [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("obj")]],
              [
                sym("$x2"),
                sym("totb"),
                [sym("shr"), [sym("load"), sym("i64"), sym("p"), 0n], 8n],
                sym("cap"),
                [sym("load"), sym("i64"), sym("p"), 16n],
                sym("ep"),
                [sym("tc-load"), sym("arena-epoch")]
              ]
            ],
            [
              sym("ret"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("ep"), 0n],
                  [sym("u>="), sym("totb"), [sym("+"), sym("cap"), 33n]],
                  [sym("=="), [sym("$x6"), [sym("+"), sym("obj"), [sym("-"), sym("totb"), 8n]], 0n], sym("ep")]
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
      "rt_w1d_strbuf_room",
      [[sym("sb"), sym("val")], [sym("extra"), sym("i64")]],
      sym("i64"),
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]],
          [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("w")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
          ],
          [sym("ret"), -1n]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5n], 248n], 208n],
          [sym("ret"), -1n]
        ],
        [
          sym("let"),
          [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3n]]],
          [
            sym("if"),
            [
              sym("or"),
              [sym("u>"), [sym("+"), sym("n"), sym("extra")], [sym("load"), sym("i64"), sym("p"), 11n]],
              [sym("=="), [sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0n]
            ],
            [sym("ret"), -1n]
          ],
          [sym("ret"), sym("n")]
        ]
      ]
    ]
  ];
}

/** Compact Group E bytes, vector, and SIMD routines (part 11). */
// local
function xaAirRtW1dBgrp11(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_strbuf_reserve",
      [[sym("sb"), sym("val")], [sym("extra"), sym("i64")], [sym("unique"), sym("i64")]],
      sym("->"),
      [sym("val"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5n], 248n], 208n]
          ],
          [sym("progn"), [sym("call"), "rt_w1d_strbuf_err", sym("sb")], [sym("ret"), [null], 0n]]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("sb")]]],
          [
            sym("$x2"),
            sym("n"),
            [sym("load"), sym("i64"), sym("p"), 3n],
            sym("cap"),
            [sym("load"), sym("i64"), sym("p"), 11n],
            sym("need"),
            [sym("+"), sym("n"), sym("extra")]
          ]
        ],
        [
          sym("if"),
          [sym("u>"), sym("need"), 268435456n],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null], 0n]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("extra"), 6n]]]
        ],
        [sym("if"), [sym("=="), sym("extra"), 0n], [sym("ret"), sym("sb"), sym("n")]],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("unique"), 0n],
            [sym("<="), sym("need"), sym("cap")],
            [sym("!="), [sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0n]
          ],
          [sym("ret"), sym("sb"), sym("n")]
        ],
        [
          sym("let"),
          [[sym("next"), sym("i64"), sym("cap")]],
          [
            sym("while"),
            [sym("<"), sym("next"), sym("need")],
            [
              sym("set!"),
              sym("next"),
              [sym("if"), [sym(">"), sym("next"), 134217728n], 268435456n, [sym("shl"), sym("next"), 1n]]
            ]
          ],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [
              sym("call-void"),
              "rt_w1d_sb_charge",
              [sym("+"), 1n, [sym("shr"), [sym("+"), sym("next"), sym("n")], 6n]]
            ]
          ],
          [
            sym("let"),
            [[sym("out"), sym("val"), [sym("call"), "rt_w1d_strbuf_alloc", sym("next"), sym("n")]]],
            [
              sym("if"),
              [sym(">"), sym("n"), 0n],
              [
                sym("$x9"),
                [
                  sym("d"),
                  [sym("+"), [sym("val->i64"), sym("out")], 19n],
                  sym("s"),
                  [sym("+"), [sym("val->i64"), sym("sb")], 19n]
                ],
                [
                  sym("if"),
                  [sym("u<="), sym("n"), 64n],
                  [
                    sym("set!"),
                    sym("out"),
                    [sym("call"), "rt_w1f_u8_copy_short", sym("out"), sym("d"), sym("s"), sym("n")]
                  ],
                  [
                    sym("if"),
                    [sym("u<="), sym("n"), 2048n],
                    [
                      sym("set!"),
                      sym("out"),
                      [sym("call"), "rt_w1f_u8_copy_avx_ret", sym("out"), sym("d"), sym("s"), sym("n")]
                    ],
                    [sym("memcpy"), [sym("i64->ptr"), sym("d")], [sym("i64->ptr"), sym("s")], sym("n")]
                  ]
                ]
              ]
            ],
            [sym("ret"), sym("out"), sym("n")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_push_byte",
      [[sym("sb"), sym("val")], [sym("b"), sym("val")], [sym("unique"), sym("i64")]],
      sym("val"),
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("b")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 0n],
          [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [
          sym("let-mv"),
          [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
          [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), 1n, sym("unique")],
          [
            sym("let"),
            [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]]],
            [sym("$x4"), sym("p"), [sym("+"), sym("n"), 19n], [sym("sar"), sym("w"), 3n]],
            [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), 1n]],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_strbuf_push_byte",
      5n,
      sym("b"),
      [sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 0n]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_push_byte",
      5n,
      sym("b"),
      [
        sym("let"),
        [[sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wb"), 7n], 0n],
          [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [
          sym("$x8"),
          [sym("ws"), [sym("val->i64"), sym("sb")], sym("mode"), [sym("tc-load"), sym("sandbox")]],
          [
            sym("$x16"),
            [sym("or"), [sym("!="), [sym("and"), sym("ws"), 7n], 5n], [sym("=="), sym("mode"), 2n]],
            "rt_w1d_strbuf_push_byte",
            sym("sb"),
            sym("b"),
            1n
          ],
          [
            sym("let"),
            [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("ws")]]],
            [
              sym("$x16"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5n], 248n], 208n],
              "rt_w1d_strbuf_push_byte",
              sym("sb"),
              sym("b"),
              1n
            ],
            [
              sym("$x9"),
              [
                sym("n"),
                [sym("load"), sym("i64"), sym("p"), 3n],
                sym("cap"),
                [sym("load"), sym("i64"), sym("p"), 11n]
              ],
              [
                sym("$x16"),
                [sym("u>="), sym("n"), sym("cap")],
                "rt_w1d_strbuf_push_byte",
                sym("sb"),
                sym("b"),
                1n
              ],
              [
                sym("$x8"),
                [
                  sym("obj"),
                  [sym("-"), sym("ws"), 5n],
                  sym("ns"),
                  [sym("tc-load"), sym("nursery-start")],
                  sym("ne"),
                  [sym("tc-load"), sym("nursery-end")],
                  sym("ab"),
                  [sym("tc-load"), sym("arena-base")]
                ],
                [
                  sym("$x11"),
                  [
                    sym("or"),
                    [
                      sym("and"),
                      [sym("u>="), sym("obj"), sym("ns")],
                      [sym("u>="), sym("obj"), sym("ab")],
                      [sym("u<"), sym("obj"), sym("ne")]
                    ],
                    [27n, sym("ab"), sym("mode")]
                  ],
                  [sym("$x4"), sym("p"), [sym("+"), sym("n"), 19n], [sym("sar"), sym("wb"), 3n]],
                  [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), 1n]],
                  [sym("ret"), sym("sb")]
                ]
              ],
              [sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 1n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_copy_commit",
      [[sym("out"), sym("val")], [sym("s"), sym("val")], [sym("$x7"), sym("lo"), sym("count"), sym("n")]],
      sym("val"),
      [sym("$x13"), sym("count"), [sym("ret"), sym("out")]],
      [
        sym("$x16"),
        [sym(">"), sym("count"), 32n],
        "rt_w1d_strbuf_copy_long",
        sym("out"),
        [sym("+"), [sym("+"), [sym("val->i64"), sym("s")], 14n], sym("lo")],
        [sym("+"), [sym("val->i64"), sym("out")], [sym("+"), sym("n"), 19n]],
        sym("count"),
        [sym("+"), sym("n"), sym("count")]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]],
          [
            sym("src"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("+"), [sym("val->i64"), sym("s")], 14n], sym("lo")]]
          ],
          [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19n]]]
        ],
        [20n, sym("count")],
        [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("count")]],
        [sym("ret"), sym("out")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_copy_span",
      [
        [sym("sb"), sym("val")],
        [sym("s"), sym("val")],
        [sym("$x7"), sym("lo"), sym("count"), sym("unique")]
      ],
      sym("val"),
      [
        sym("$x12"),
        sym("unique"),
        [
          sym("$x9"),
          [sym("n"), [sym("call"), "rt_w1d_strbuf_room", sym("sb"), sym("count")]],
          [
            sym("$x16"),
            [sym(">="), sym("n"), 0n],
            "rt_w1d_strbuf_copy_commit",
            sym("sb"),
            sym("s"),
            sym("lo"),
            sym("count"),
            sym("n")
          ]
        ]
      ],
      [
        sym("let-mv"),
        [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
        [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
        [
          sym("tailcall"),
          "rt_w1d_strbuf_copy_commit",
          sym("out"),
          sym("s"),
          sym("lo"),
          sym("count"),
          sym("n")
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_push_str",
      [[sym("sb"), sym("val")], [sym("s"), sym("val")], [sym("unique"), sym("i64")]],
      sym("val"),
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("s")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 2n],
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [
          sym("tailcall"),
          "rt_w1d_strbuf_copy_span",
          sym("sb"),
          sym("s"),
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 6n],
          sym("unique")
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_strbuf_push_str",
      5n,
      sym("s"),
      [sym("tailcall"), "rt_w1d_strbuf_push_str", sym("sb"), sym("s"), 0n]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_push_str",
      5n,
      sym("s"),
      [
        sym("let"),
        [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [
          sym("$x8"),
          [
            sym("count"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n],
            sym("wb"),
            [sym("val->i64"), sym("sb")]
          ],
          [
            sym("$x16"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wb"), 7n], 5n],
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
            ],
            "rt_w1d_strbuf_copy_span",
            sym("sb"),
            sym("s"),
            0n,
            sym("count"),
            1n
          ],
          [22n, 0n, [sym("+"), sym("ws"), 14n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_push_slice",
      [
        [sym("sb"), sym("val")],
        [sym("s"), sym("val")],
        [sym("start"), sym("val")],
        [sym("end"), sym("val")],
        [sym("unique"), sym("i64")]
      ],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("w"),
          [sym("val->i64"), sym("s")],
          sym("a"),
          [sym("val->i64"), sym("start")],
          sym("b"),
          [sym("val->i64"), sym("end")]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 2n],
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("a"), sym("b")], 7n], 0n],
          [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [
          sym("$x9"),
          [sym("lo"), [sym("sar"), sym("a"), 3n], sym("hi"), [sym("sar"), sym("b"), 3n]],
          [
            sym("if"),
            [
              sym("or"),
              [sym("u>"), sym("lo"), sym("hi")],
              [sym("u>"), sym("hi"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 6n]]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("tailcall"),
            "rt_w1d_strbuf_copy_span",
            sym("sb"),
            sym("s"),
            sym("lo"),
            [sym("-"), sym("hi"), sym("lo")],
            sym("unique")
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_strbuf_push_slice",
      [
        [sym("sb"), sym("val")],
        [sym("s"), sym("val")],
        [sym("start"), sym("val")],
        [sym("end"), sym("val")]
      ],
      sym("val"),
      [sym("tailcall"), "rt_w1d_strbuf_push_slice", sym("sb"), sym("s"), sym("start"), sym("end"), 0n]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_push_slice",
      [
        [sym("sb"), sym("val")],
        [sym("s"), sym("val")],
        [sym("start"), sym("val")],
        [sym("end"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("ws"),
          [sym("val->i64"), sym("s")],
          sym("a"),
          [sym("val->i64"), sym("start")],
          sym("b"),
          [sym("val->i64"), sym("end")]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("a"), sym("b")], 7n], 0n],
          [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [
          sym("$x9"),
          [sym("lo"), [sym("sar"), sym("a"), 3n], sym("hi"), [sym("sar"), sym("b"), 3n]],
          [
            sym("if"),
            [
              sym("or"),
              [sym("u>"), sym("lo"), sym("hi")],
              [sym("u>"), sym("hi"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("$x8"),
            [sym("count"), [sym("-"), sym("hi"), sym("lo")], sym("wb"), [sym("val->i64"), sym("sb")]],
            [
              sym("$x16"),
              [
                sym("or"),
                [sym("!="), [sym("and"), sym("wb"), 7n], 5n],
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
              ],
              "rt_w1d_strbuf_copy_span",
              sym("sb"),
              sym("s"),
              sym("lo"),
              sym("count"),
              1n
            ],
            [22n, sym("lo"), [sym("+"), [sym("+"), sym("ws"), 14n], sym("lo")]]
          ]
        ]
      ]
    ]
  ];
}

/** Compact Group E bytes, vector, and SIMD routines (part 12). */
// local
function xaAirRtW1dBgrp12(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_strbuf_push_i64",
      [[sym("sb"), sym("val")], [sym("value"), sym("val")], [sym("unique"), sym("i64")]],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("x"),
          [sym("call"), "rt_w1d_val_to_i64", sym("value")],
          sym("neg"),
          [sym("if"), [sym("<"), sym("x"), 0n], 1n, 0n],
          sym("m"),
          [sym("if"), [sym("<"), sym("x"), 0n], [sym("-"), 0n, sym("x")], sym("x")]
        ],
        [
          sym("if"),
          [sym("u<"), sym("m"), 100000000n],
          [
            sym("$x8"),
            [sym("d"), [-101n, sym("m")], sym("count"), [sym("+"), sym("d"), sym("neg")]],
            [
              sym("let-mv"),
              [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
              [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
              [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]]],
                [sym("$x12"), sym("neg"), [sym("$x4"), sym("p"), [sym("+"), sym("n"), 19n], 45n]],
                [
                  -102n,
                  [sym("ptr+"), sym("p"), [sym("+"), [sym("+"), sym("n"), 19n], sym("neg")]],
                  sym("m"),
                  sym("d")
                ],
                [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("count")]],
                [sym("ret"), sym("out")]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("u<"), sym("m"), 10000000000000000n],
            [
              sym("$x8"),
              [
                sym("hi"),
                [sym("shr"), [sym("umulh"), sym("m"), -6067343680855748867n], 26n],
                sym("lo"),
                [sym("-"), sym("m"), [sym("*"), sym("hi"), 100000000n]],
                sym("hd"),
                [-101n, sym("hi")],
                sym("count"),
                [sym("+"), [sym("+"), sym("hd"), 8n], sym("neg")]
              ],
              [
                sym("let-mv"),
                [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
                [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
                [
                  sym("let"),
                  [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]],
                    [
                      sym("dp"),
                      sym("ptr"),
                      [
                        sym("ptr+"),
                        [sym("i64->ptr"), [sym("val->i64"), sym("out")]],
                        [sym("+"), [sym("+"), sym("n"), 19n], sym("neg")]
                      ]
                    ]
                  ],
                  [sym("$x12"), sym("neg"), [sym("$x4"), sym("p"), [sym("+"), sym("n"), 19n], 45n]],
                  [-102n, sym("dp"), sym("hi"), sym("hd")],
                  [
                    sym("let*"),
                    [-103n, sym("lo"), sym("dw_lo")],
                    [sym("store"), sym("i64"), sym("dp"), sym("hd"), sym("dw_lo")]
                  ],
                  [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("count")]],
                  [sym("ret"), sym("out")]
                ]
              ]
            ],
            [
              sym("$x8"),
              [
                sym("q1"),
                [sym("shr"), [sym("umulh"), sym("m"), -6067343680855748867n], 26n],
                sym("lo"),
                [sym("-"), sym("m"), [sym("*"), sym("q1"), 100000000n]],
                sym("top"),
                [sym("shr"), [sym("umulh"), sym("q1"), -6067343680855748867n], 26n],
                sym("mid"),
                [sym("-"), sym("q1"), [sym("*"), sym("top"), 100000000n]],
                sym("td"),
                [
                  sym("if"),
                  [sym("u<"), sym("top"), 100n],
                  [sym("if"), [sym("u<"), sym("top"), 10n], 1n, 2n],
                  [sym("if"), [sym("u<"), sym("top"), 1000n], 3n, 4n]
                ],
                sym("count"),
                [sym("+"), [sym("+"), sym("td"), 16n], sym("neg")]
              ],
              [
                sym("let-mv"),
                [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
                [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
                [
                  sym("let"),
                  [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]],
                    [
                      sym("dp"),
                      sym("ptr"),
                      [
                        sym("ptr+"),
                        [sym("i64->ptr"), [sym("val->i64"), sym("out")]],
                        [sym("+"), [sym("+"), sym("n"), 19n], sym("neg")]
                      ]
                    ]
                  ],
                  [sym("$x12"), sym("neg"), [sym("$x4"), sym("p"), [sym("+"), sym("n"), 19n], 45n]],
                  [-102n, sym("dp"), sym("top"), sym("td")],
                  [
                    sym("let*"),
                    [-103n, sym("mid"), sym("dw_mid")],
                    [sym("store"), sym("i64"), sym("dp"), sym("td"), sym("dw_mid")]
                  ],
                  [
                    sym("let*"),
                    [-103n, sym("lo"), sym("dw_lo")],
                    [sym("store"), sym("i64"), sym("dp"), [sym("+"), sym("td"), 8n], sym("dw_lo")]
                  ],
                  [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("count")]],
                  [sym("ret"), sym("out")]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_strbuf_push_i64",
      5n,
      sym("x"),
      [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 0n]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_push_i64",
      5n,
      sym("x"),
      [
        sym("$x8"),
        [
          sym("wx"),
          [sym("val->i64"), sym("x")],
          sym("wb"),
          [sym("val->i64"), sym("sb")],
          sym("mode"),
          [sym("tc-load"), sym("sandbox")]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wx"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wb"), 7n], 5n],
            [sym("=="), sym("mode"), 2n]
          ],
          [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1n]
        ],
        [
          sym("let"),
          [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("wb")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5n], 248n], 208n],
            [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1n]
          ],
          [
            sym("$x8"),
            [
              sym("obj"),
              [sym("-"), sym("wb"), 5n],
              sym("ns"),
              [sym("tc-load"), sym("nursery-start")],
              sym("ne"),
              [sym("tc-load"), sym("nursery-end")],
              sym("ab"),
              [sym("tc-load"), sym("arena-base")]
            ],
            [
              sym("if"),
              [
                sym("not"),
                [
                  sym("or"),
                  [
                    sym("and"),
                    [sym("u>="), sym("obj"), sym("ns")],
                    [sym("u>="), sym("obj"), sym("ab")],
                    [sym("u<"), sym("obj"), sym("ne")]
                  ],
                  [27n, sym("ab"), sym("mode")]
                ]
              ],
              [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1n]
            ]
          ],
          [
            sym("$x8"),
            [
              sym("v"),
              [sym("sar"), sym("wx"), 3n],
              sym("neg"),
              [sym("if"), [sym("<"), sym("v"), 0n], 1n, 0n],
              sym("m"),
              [sym("if"), [sym("<"), sym("v"), 0n], [sym("-"), 0n, sym("v")], sym("v")],
              sym("n"),
              [sym("load"), sym("i64"), sym("p"), 3n],
              sym("cap"),
              [sym("load"), sym("i64"), sym("p"), 11n]
            ],
            [
              sym("if"),
              [sym("u<"), sym("m"), 100000000n],
              [
                sym("$x8"),
                [sym("d"), [-101n, sym("m")], sym("count"), [sym("+"), sym("d"), sym("neg")]],
                [
                  sym("if"),
                  [sym("u>"), [sym("+"), sym("n"), sym("count")], sym("cap")],
                  [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1n]
                ],
                [sym("$x12"), sym("neg"), [sym("$x4"), sym("p"), [sym("+"), sym("n"), 19n], 45n]],
                [
                  -102n,
                  [sym("ptr+"), sym("p"), [sym("+"), [sym("+"), sym("n"), 19n], sym("neg")]],
                  sym("m"),
                  sym("d")
                ],
                [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("count")]],
                [sym("ret"), sym("sb")]
              ],
              [
                sym("if"),
                [sym("u<"), sym("m"), 10000000000000000n],
                [
                  sym("$x8"),
                  [
                    sym("hi"),
                    [sym("shr"), [sym("umulh"), sym("m"), -6067343680855748867n], 26n],
                    sym("lo"),
                    [sym("-"), sym("m"), [sym("*"), sym("hi"), 100000000n]],
                    sym("hd"),
                    [-101n, sym("hi")],
                    sym("count"),
                    [sym("+"), [sym("+"), sym("hd"), 8n], sym("neg")]
                  ],
                  [
                    sym("if"),
                    [sym("u>"), [sym("+"), sym("n"), sym("count")], sym("cap")],
                    [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1n]
                  ],
                  [
                    sym("let"),
                    [[sym("dp"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), [sym("+"), sym("n"), 19n], sym("neg")]]]],
                    [sym("$x12"), sym("neg"), [sym("$x4"), sym("p"), [sym("+"), sym("n"), 19n], 45n]],
                    [-102n, sym("dp"), sym("hi"), sym("hd")],
                    [
                      sym("let*"),
                      [-103n, sym("lo"), sym("dw_lo")],
                      [sym("store"), sym("i64"), sym("dp"), sym("hd"), sym("dw_lo")]
                    ],
                    [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("count")]],
                    [sym("ret"), sym("sb")]
                  ]
                ],
                [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1n]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_strbuf_to_str",
      17n,
      [
        [
          sym("$x16"),
          [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5n], 248n], 208n],
          "rt_w1d_strbuf_err",
          sym("sb")
        ],
        [
          sym("let"),
          [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 3n]]],
          [
            sym("$x16"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            "rt_w1d_strbuf_to_str_slow",
            sym("sb"),
            sym("n")
          ],
          [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
          [
            sym("$x8"),
            [
              sym("cur"),
              [sym("hp-get")],
              sym("totb"),
              [sym("and"), [sym("+"), sym("n"), 24n], -8n],
              sym("nxt"),
              [sym("+"), sym("cur"), sym("totb")]
            ],
            [
              sym("$x16"),
              [sym("or"), [sym("u>"), sym("n"), 65536n], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
              "rt_w1d_strbuf_to_str_slow",
              sym("sb"),
              sym("n")
            ],
            [sym("hp-set"), sym("nxt")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8n, 0n],
            [
              sym("$x3"),
              [sym("i64->ptr"), sym("cur")],
              0n,
              [sym("or"), [sym("shl"), sym("totb"), 8n], 16n],
              8n,
              sym("n")
            ],
            [
              sym("$x16"),
              [sym("u>"), sym("n"), 32n],
              "rt_w1d_str_fill_long",
              sym("cur"),
              [sym("+"), sym("w"), 19n],
              sym("n")
            ],
            [
              sym("let"),
              [
                [sym("dst"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]]],
                [sym("src"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("w"), 19n]]]
              ],
              [20n, sym("n")]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_strbuf_clear",
      17n,
      [
        [
          sym("$x16"),
          [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5n], 248n], 208n],
          "rt_w1d_strbuf_err",
          sym("sb")
        ],
        [
          sym("$x9"),
          [sym("cap"), [sym("$x6"), sym("w"), 11n]],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("cap"), 6n]]]
          ],
          [sym("tailcall"), "rt_w1d_strbuf_alloc", sym("cap"), 0n]
        ]
      ]
    ]
  ];
}

/** Compact Group E bytes, vector, and SIMD routines (part 13). */
// local
function xaAirRtW1dBgrp13(): unknown {
  return [
    [
      sym("routine"),
      "rt_fbip_strbuf_clear",
      17n,
      [
        [
          sym("let"),
          [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("w")]]],
          [
            sym("$x16"),
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5n], 248n], 208n],
            "rt_w1d_strbuf_err",
            sym("sb")
          ],
          [
            sym("$x8"),
            [
              sym("obj"),
              [sym("-"), sym("w"), 5n],
              sym("ns"),
              [sym("tc-load"), sym("nursery-start")],
              sym("ne"),
              [sym("tc-load"), sym("nursery-end")],
              sym("ab"),
              [sym("tc-load"), sym("arena-base")],
              sym("mode"),
              [sym("tc-load"), sym("sandbox")]
            ],
            [
              sym("$x11"),
              [
                sym("or"),
                [
                  sym("and"),
                  [sym("u>="), sym("obj"), sym("ab")],
                  [sym("u<"), [sym("-"), sym("obj"), sym("ns")], [sym("-"), sym("ne"), sym("ns")]]
                ],
                [27n, sym("ab"), sym("mode")]
              ],
              [sym("store"), sym("i64"), sym("p"), 3n, 0n],
              [sym("ret"), sym("sb")]
            ],
            [sym("tailcall"), "rt_w1d_strbuf_clear_slow", sym("sb")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_bytes_find_byte_full",
      [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("byte_v"), sym("val")]],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("ws"),
          [sym("val->i64"), sym("s")],
          sym("wstart"),
          [sym("val->i64"), sym("start")],
          sym("wb"),
          [sym("val->i64"), sym("byte_v")]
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
          sym("$x9"),
          [
            sym("pos"),
            [sym("sar"), sym("wstart"), 3n],
            sym("slen"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n],
            sym("target"),
            [sym("and"), [sym("sar"), sym("wb"), 3n], 255n]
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
              25n,
              [
                sym("$x11"),
                [
                  sym("=="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                  sym("target")
                ],
                [
                  sym("call-void"),
                  "rt_w1d_sb_charge",
                  [sym("+"), 1n, [sym("shr"), [sym("-"), sym("pos"), sym("start_pos")], 6n]]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
              ],
              [sym("ret"), [sym("i64->val"), -8n]]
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
      14n,
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("call-void"), "rt_w1d_sb_charge", 1n]
      ],
      [
        [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2n], 16n]]],
        [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_ws"]]]],
        [sym("lim8"), sym("i64"), [sym("-"), sym("slen"), 7n]],
        [sym("lim4"), sym("i64"), [sym("-"), sym("slen"), 3n]]
      ],
      [
        sym("let"),
        [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
        [
          sym("$x13"),
          [sym("$x5"), sym("lut"), sym("c")],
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
      [
        [
          sym("$x13"),
          [sym("$x5"), sym("lut"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]],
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
              [sym("$x6"), [sym("+"), [sym("-"), sym("ws"), 2n], [sym("+"), 16n, sym("pos")]], 0n],
              2314885530818453536n
            ]
          ],
          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8n]]
        ],
        [24n, sym("==")],
        [
          sym("while"),
          [sym("<"), sym("pos"), sym("slen")],
          [-65n, sym("c"), sym("pos"), sym("==")],
          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
        ],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_bytes_scan_atom_full",
      14n,
      [sym("call-void"), "rt_w1d_sb_charge", 1n],
      [
        [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2n], 16n]]],
        [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]
      ],
      [
        sym("let"),
        [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
        [
          sym("$x12"),
          [sym("$x5"), sym("lut"), sym("c")],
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
      [
        [
          sym("let"),
          [[sym("lim4"), sym("i64"), [sym("-"), sym("slen"), 3n]]],
          [24n, sym("!=")],
          [
            sym("while"),
            [sym("<"), sym("pos"), sym("slen")],
            [-65n, sym("c"), sym("pos"), sym("!=")],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
          ],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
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
          sym("$x9"),
          [
            sym("wp"),
            [sym("val->i64"), sym("path")],
            sym("wd"),
            [sym("val->i64"), sym("data_v")],
            sym("wm"),
            [sym("val->i64"), sym("mode")]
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
            sym("$x8"),
            [
              sym("plen"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 2n]], 8n],
              sym("pbuf"),
              [sym("+"), [sym("-"), sym("wp"), 2n], 16n],
              sym("i"),
              0n
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("plen")],
              [
                sym("$x13"),
                [sym("$x5"), [sym("i64->ptr"), sym("pbuf")], sym("i")],
                [sym("progn"), [sym("call-void"), "rt_err_nul"], [sym("ret"), [null]]]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [
              sym("$x8"),
              [
                sym("m"),
                [sym("and"), [sym("sar"), sym("wm"), 3n], 4095n],
                sym("oflags"),
                [sym("if"), [sym("=="), sym("sb"), 2n], 526913n, 524865n],
                sym("fd"),
                [sym("sys"), sym("openat"), -100n, sym("pbuf"), sym("oflags"), sym("m")]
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
                      [
                        sym("$x2"),
                        sym("src"),
                        [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")],
                        sym("st_mode"),
                        [sym("if"), [sym("<"), sym("src"), 0n], 0n, [sym("load"), sym("i64"), sym("st"), 0n]]
                      ]
                    ],
                    [
                      sym("$x11"),
                      [sym("or"), [sym("<"), sym("src"), 0n], [sym("!="), [sym("and"), sym("st_mode"), 61440n], 32768n]],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                      [sym("sys-void"), sym("close"), sym("fd")],
                      [sym("call-void"), "rt_err_io"],
                      [sym("ret"), [null]]
                    ]
                  ]
                ],
                [
                  sym("$x8"),
                  [
                    sym("dlen"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wd"), 2n]], 8n],
                    sym("dbuf"),
                    [sym("+"), [sym("-"), sym("wd"), 2n], 16n],
                    sym("off"),
                    0n
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("off"), sym("dlen")],
                    [
                      sym("$x9"),
                      [
                        sym("rc"),
                        [
                          sym("sys"),
                          sym("write"),
                          sym("fd"),
                          [sym("+"), sym("dbuf"), sym("off")],
                          [sym("-"), sym("dlen"), sym("off")]
                        ]
                      ],
                      [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                      [
                        sym("$x11"),
                        [sym("<="), sym("rc"), 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                        [sym("sys-void"), sym("close"), sym("fd")],
                        [sym("call-void"), "rt_err_io"],
                        [sym("ret"), [null]]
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

/** Compact Group E bytes, vector, and SIMD routines (part 14). */
// local
function xaAirRtW1dBgrp14(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_strbuf_backref_commit",
      [[sym("out"), sym("val")], [sym("$x7"), sym("dist"), sym("count"), sym("n")]],
      sym("val"),
      [
        sym("let*"),
        [
          [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]],
          [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19n]]],
          [sym("src"), sym("ptr"), [sym("ptr+"), sym("dst"), [sym("-"), 0n, sym("dist")]]]
        ],
        [
          sym("if"),
          [sym("=="), sym("dist"), 1n],
          [sym("memset"), sym("dst"), [sym("load"), sym("i8"), sym("src"), 0n], sym("count")],
          [
            sym("$x9"),
            [sym("made"), [sym("if"), [sym("<"), sym("count"), sym("dist")], sym("count"), sym("dist")]],
            [
              sym("if"),
              [sym(">="), sym("made"), 16n],
              [sym("memcpy"), sym("dst"), sym("src"), sym("made")],
              [21n, sym("made")]
            ],
            [
              sym("while"),
              [sym("<"), sym("made"), sym("count")],
              [
                sym("$x8"),
                [
                  sym("left"),
                  [sym("-"), sym("count"), sym("made")],
                  sym("take"),
                  [sym("if"), [sym("<"), sym("left"), sym("made")], sym("left"), sym("made")]
                ],
                [sym("memcpy"), [sym("ptr+"), sym("dst"), sym("made")], sym("dst"), sym("take")],
                [sym("$x23"), sym("made"), sym("take")]
              ]
            ]
          ]
        ],
        [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("count")]],
        [sym("ret"), sym("out")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_push_backref",
      [
        [sym("sb"), sym("val")],
        [sym("distance"), sym("val")],
        [sym("length"), sym("val")],
        [sym("unique"), sym("i64")]
      ],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("w"),
          [sym("val->i64"), sym("sb")],
          sym("d"),
          [sym("val->i64"), sym("distance")],
          sym("k"),
          [sym("val->i64"), sym("length")]
        ],
        [sym("$x16"), [sym("!="), [sym("and"), sym("w"), 7n], 5n], "rt_w1d_strbuf_err", sym("sb")],
        [
          sym("let"),
          [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("w")]]],
          [
            sym("$x16"),
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5n], 248n], 208n],
            "rt_w1d_strbuf_err",
            sym("sb")
          ],
          [
            sym("$x9"),
            [
              sym("dist"),
              [sym("sar"), sym("d"), 3n],
              sym("count"),
              [sym("sar"), sym("k"), 3n],
              sym("n"),
              [sym("load"), sym("i64"), sym("p"), 3n]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("and"), [sym("or"), sym("d"), sym("k")], 7n], 0n],
                [sym("<="), sym("dist"), 0n],
                [sym("u>"), sym("dist"), sym("n")],
                [sym("<"), sym("count"), 0n]
              ],
              [sym("tailcall"), "rt_prim_oob_val"]
            ],
            [sym("$x13"), sym("count"), [sym("ret"), sym("sb")]],
            [
              sym("$x16"),
              [
                sym("and"),
                [sym("!="), sym("unique"), 0n],
                [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("u<="), [sym("+"), sym("n"), sym("count")], [sym("load"), sym("i64"), sym("p"), 11n]],
                [sym("!="), [sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0n]
              ],
              "rt_w1d_strbuf_backref_commit",
              sym("sb"),
              sym("dist"),
              sym("count"),
              sym("n")
            ],
            [
              sym("let-mv"),
              [[sym("out"), sym("val")], [sym("used"), sym("i64")]],
              [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
              [
                sym("tailcall"),
                "rt_w1d_strbuf_backref_commit",
                sym("out"),
                sym("dist"),
                sym("count"),
                sym("used")
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_strbuf_push_backref",
      [[sym("sb"), sym("val")], [sym("distance"), sym("val")], [sym("length"), sym("val")]],
      sym("val"),
      [sym("tailcall"), "rt_w1d_strbuf_push_backref", sym("sb"), sym("distance"), sym("length"), 0n]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_backref_short",
      [
        [sym("p"), sym("ptr")],
        [sym("dist"), sym("i64")],
        [sym("count"), sym("i64")],
        [sym("n"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19n]]],
          [sym("src"), sym("ptr"), [sym("ptr+"), sym("dst"), [sym("-"), 0n, sym("dist")]]]
        ],
        [
          sym("if"),
          [sym("and"), [sym(">="), sym("dist"), 8n], [sym(">="), sym("count"), 8n]],
          [
            sym("progn"),
            [
              sym("$x3"),
              sym("dst"),
              0n,
              [sym("load"), sym("i64"), sym("src"), 0n],
              [sym("-"), sym("count"), 8n],
              [sym("load"), sym("i64"), sym("src"), [sym("-"), sym("count"), 8n]]
            ]
          ],
          [
            sym("progn"),
            [sym("store"), sym("i32"), sym("dst"), 0n, [sym("load"), sym("i32"), sym("src"), 0n]],
            [
              sym("store"),
              sym("i32"),
              sym("dst"),
              [sym("-"), sym("count"), 4n],
              [sym("load"), sym("i32"), sym("src"), [sym("-"), sym("count"), 4n]]
            ]
          ]
        ],
        [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("count")]],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_backref_wide",
      [
        [sym("p"), sym("ptr")],
        [sym("dist"), sym("i64")],
        [sym("count"), sym("i64")],
        [sym("n"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19n]]],
          [sym("src"), sym("ptr"), [sym("ptr+"), sym("dst"), [sym("-"), 0n, sym("dist")]]]
        ],
        [
          sym("$x3"),
          sym("dst"),
          0n,
          [sym("load"), sym("i64"), sym("src"), 0n],
          8n,
          [sym("load"), sym("i64"), sym("src"), 8n]
        ],
        [
          sym("$x11"),
          [sym(">"), sym("count"), 16n],
          [
            sym("$x3"),
            sym("dst"),
            16n,
            [sym("load"), sym("i64"), sym("src"), 16n],
            24n,
            [sym("load"), sym("i64"), sym("src"), 24n]
          ]
        ],
        [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("count")]],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_push_backref",
      [[sym("sb"), sym("val")], [sym("distance"), sym("val")], [sym("length"), sym("val")]],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("w"),
          [sym("val->i64"), sym("sb")],
          sym("d"),
          [sym("val->i64"), sym("distance")],
          sym("k"),
          [sym("val->i64"), sym("length")],
          sym("dist"),
          [sym("sar"), sym("d"), 3n],
          sym("count"),
          [sym("sar"), sym("k"), 3n],
          sym("obj"),
          [sym("-"), sym("w"), 5n]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("u<="), [sym("-"), sym("count"), 4n], 28n],
            [sym(">="), sym("dist"), 4n],
            [sym("=="), [sym("and"), sym("w"), 7n], 5n],
            [sym("=="), [sym("and"), [sym("or"), sym("d"), sym("k")], 7n], 0n],
            [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
            [
              sym("or"),
              [
                sym("and"),
                [sym("u>="), sym("obj"), [sym("tc-load"), sym("nursery-start")]],
                [sym("u>="), sym("obj"), [sym("tc-load"), sym("arena-base")]],
                [sym("u<"), sym("obj"), [sym("tc-load"), sym("nursery-end")]]
              ],
              [27n, [sym("tc-load"), sym("arena-base")], [sym("tc-load"), sym("sandbox")]]
            ]
          ],
          [
            sym("let"),
            [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("w")]]],
            [
              sym("if"),
              [sym("=="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5n], 248n], 208n],
              [
                sym("$x8"),
                [
                  sym("n"),
                  [sym("load"), sym("i64"), sym("p"), 3n],
                  sym("cap"),
                  [sym("load"), sym("i64"), sym("p"), 11n],
                  sym("wide"),
                  [sym("if"), [sym("<="), sym("count"), 16n], 16n, 32n]
                ],
                [
                  sym("$x11"),
                  [sym("u<="), sym("dist"), sym("n")],
                  [
                    sym("$x11"),
                    [
                      sym("and"),
                      [sym(">="), sym("dist"), 16n],
                      [sym("u<="), [sym("+"), sym("n"), sym("wide")], sym("cap")]
                    ],
                    [sym("call-void"), "rt_w1d_strbuf_backref_wide", sym("p"), sym("dist"), sym("count"), sym("n")],
                    [sym("ret"), sym("sb")]
                  ],
                  [
                    sym("$x11"),
                    [
                      sym("and"),
                      [sym("<="), sym("count"), 16n],
                      [sym("or"), [sym(">="), sym("dist"), 8n], [sym("<="), sym("count"), 8n]],
                      [sym("u<="), [sym("+"), sym("n"), sym("count")], sym("cap")]
                    ],
                    [sym("call-void"), "rt_w1d_strbuf_backref_short", sym("p"), sym("dist"), sym("count"), sym("n")],
                    [sym("ret"), sym("sb")]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("tailcall"), "rt_w1d_strbuf_push_backref", sym("sb"), sym("distance"), sym("length"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_crc32c",
      [[sym("src"), sym("val")], [sym("start_v"), sym("val")], [sym("len_v"), sym("val")]],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("ws"),
          [sym("val->i64"), sym("src")],
          sym("w0"),
          [sym("val->i64"), sym("start_v")],
          sym("w1"),
          [sym("val->i64"), sym("len_v")],
          sym("tg"),
          [sym("and"), sym("ws"), 7n],
          sym("slen"),
          0n,
          sym("base"),
          0n
        ],
        [
          58n,
          sym("ws"),
          [
            sym("progn"),
            [
              sym("$x10"),
              sym("slen"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n],
              sym("base"),
              [sym("+"), sym("ws"), 14n]
            ]
          ],
          [
            sym("progn"),
            [
              sym("$x10"),
              sym("slen"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 3n],
              sym("base"),
              [sym("+"), sym("ws"), 11n]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("w0"), 7n], 0n],
            [sym("!="), [sym("and"), sym("w1"), 7n], 0n]
          ],
          [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [
          sym("$x9"),
          [sym("st"), [sym("sar"), sym("w0"), 3n], sym("n"), [sym("sar"), sym("w1"), 3n]],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("st"), 0n],
              [sym("<"), sym("n"), 0n],
              [sym(">"), sym("st"), sym("slen")],
              [sym(">"), sym("n"), [sym("-"), sym("slen"), sym("st")]]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("n"), 6n]]]
          ],
          [
            sym("$x9"),
            [sym("c"), [sym("call"), "rt_crc32c_raw", 0n, [sym("+"), sym("base"), sym("st")], sym("n")]],
            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("c"), 4294967295n], 3n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_bytes_to_pvec_slow",
      [
        [sym("src"), sym("val")],
        [sym("boff"), sym("i64")],
        [sym("cnt"), sym("i64")],
        [sym("poff"), sym("i64")],
        [sym("subtag"), sym("i64")],
        [sym("nbytes"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("nbytes"), 6n]]]
      ],
      [
        sym("let*"),
        [
          [
            sym("$x2"),
            sym("totb"),
            [sym("and"), [sym("+"), sym("nbytes"), 23n], -8n],
            sym("p"),
            [sym("call"), "rt_alloc", sym("totb")]
          ],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
        ],
        [
          sym("$x3"),
          sym("pp"),
          0n,
          [sym("or"), [sym("shl"), sym("totb"), 8n], sym("subtag")],
          8n,
          sym("cnt")
        ],
        [
          sym("$x11"),
          [sym(">"), sym("nbytes"), 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("p"), [sym("-"), sym("totb"), 8n]]],
            0n,
            0n
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("p"), 16n]],
            [sym("i64->ptr"), [sym("$x40"), [sym("val->i64"), sym("src")], sym("poff"), sym("boff")]],
            sym("nbytes")
          ]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
      ]
    ]
  ];
}

/** Compact Group E bytes, vector, and SIMD routines (part 15). */
// local
function xaAirRtW1dBgrp15(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_bytes_to_pvec",
      [
        [sym("src"), sym("val")],
        [sym("boff_v"), sym("val")],
        [sym("cnt_v"), sym("val")],
        [sym("$x7"), sym("subtag"), sym("shift"), sym("maxc")]
      ],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("ws0"),
          [sym("val->i64"), sym("src")],
          sym("w0"),
          [sym("val->i64"), sym("boff_v")],
          sym("w1"),
          [sym("val->i64"), sym("cnt_v")],
          sym("tg"),
          [sym("and"), sym("ws0"), 7n],
          sym("slen"),
          0n,
          sym("poff"),
          14n
        ],
        [
          58n,
          sym("ws0"),
          [sym("set!"), sym("slen"), [sym("$x6"), sym("ws0"), 6n]],
          [sym("progn"), [sym("$x10"), sym("slen"), [sym("$x6"), sym("ws0"), 3n], sym("poff"), 11n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("w0"), 7n], 0n],
            [sym("!="), [sym("and"), sym("w1"), 7n], 0n]
          ],
          [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [
          sym("$x9"),
          [sym("boff"), [sym("sar"), sym("w0"), 3n], sym("cnt"), [sym("sar"), sym("w1"), 3n]],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("boff"), 0n],
              [sym("<"), sym("cnt"), 0n],
              [sym("u>"), sym("cnt"), sym("maxc")]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("$x9"),
            [sym("nbytes"), [sym("shl"), sym("cnt"), sym("shift")]],
            [
              sym("if"),
              [
                sym("or"),
                [sym(">"), sym("boff"), sym("slen")],
                [sym(">"), sym("nbytes"), [sym("-"), sym("slen"), sym("boff")]]
              ],
              [sym("tailcall"), "rt_prim_oob_val"]
            ],
            [
              sym("if"),
              [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2n], [sym("u<"), sym("nbytes"), 262144n]],
              [
                sym("$x8"),
                [
                  sym("totb"),
                  [sym("and"), [sym("+"), sym("nbytes"), 23n], -8n],
                  sym("cur"),
                  [sym("hp-get")],
                  sym("nxt"),
                  [sym("+"), sym("cur"), sym("totb")]
                ],
                [
                  sym("$x11"),
                  [sym("and"), [sym("u>="), sym("nxt"), sym("cur")], [sym("u<="), sym("nxt"), [sym("hl-get")]]],
                  [sym("hp-set"), sym("nxt")],
                  [
                    sym("let"),
                    [
                      [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]],
                      [sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("cur"), 5n]]]
                    ],
                    [
                      sym("$x3"),
                      sym("pp"),
                      0n,
                      [sym("or"), [sym("shl"), sym("totb"), 8n], sym("subtag")],
                      8n,
                      sym("cnt")
                    ],
                    [sym("if"), [sym("=="), sym("nbytes"), 0n], [sym("ret"), sym("res")]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8n, 0n],
                    [
                      sym("$x9"),
                      [sym("sp"), [sym("$x40"), sym("ws0"), sym("poff"), sym("boff")]],
                      [
                        sym("impl"),
                        [
                          sym("x86-64"),
                          [
                            sym("if"),
                            [sym("u<="), sym("nbytes"), 64n],
                            [
                              sym("tailcall"),
                              "rt_w1f_u8_copy_short",
                              sym("res"),
                              [sym("+"), sym("cur"), 16n],
                              sym("sp"),
                              sym("nbytes")
                            ],
                            [
                              sym("if"),
                              [sym("u<="), sym("nbytes"), 2048n],
                              [
                                sym("tailcall"),
                                "rt_w1f_u8_copy_avx_ret",
                                sym("res"),
                                [sym("+"), sym("cur"), 16n],
                                sym("sp"),
                                sym("nbytes")
                              ],
                              [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]],
                                [sym("i64->ptr"), sym("sp")],
                                sym("nbytes")
                              ]
                            ]
                          ]
                        ],
                        [
                          sym("aarch64"),
                          [
                            sym("if"),
                            [sym("u<="), sym("nbytes"), 64n],
                            [
                              sym("tailcall"),
                              "rt_w1f_u8_copy_short",
                              sym("res"),
                              [sym("+"), sym("cur"), 16n],
                              sym("sp"),
                              sym("nbytes")
                            ],
                            [
                              sym("tailcall"),
                              "rt_w1f_u8_copy_avx_ret",
                              sym("res"),
                              [sym("+"), sym("cur"), 16n],
                              sym("sp"),
                              sym("nbytes")
                            ]
                          ]
                        ],
                        [
                          sym("portable"),
                          [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]],
                            [sym("i64->ptr"), sym("sp")],
                            sym("nbytes")
                          ]
                        ]
                      ],
                      [sym("ret"), sym("res")]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("tailcall"),
              "rt_w1d_bytes_to_pvec_slow",
              sym("src"),
              sym("boff"),
              sym("cnt"),
              sym("poff"),
              sym("subtag"),
              sym("nbytes")
            ]
          ]
        ]
      ]
    ],
    [sym("routine"), "rt_b_bytes_to_i64_vec", 8n, 136n, 3n, 8388608n],
    [sym("routine"), "rt_b_bytes_to_f64_vec", 8n, 56n, 3n, 8388608n],
    [sym("routine"), "rt_b_bytes_to_i32_vec", 8n, 184n, 2n, 16777216n],
    [sym("routine"), "rt_b_bytes_to_f32_vec", 8n, 88n, 2n, 16777216n],
    [
      sym("routine"),
      "rt_w1d_bytes_from_tvec_slow",
      [[sym("v"), sym("val")], [sym("st"), sym("i64")], [sym("cnt"), sym("i64")], [sym("sh"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("$x9"),
        [sym("nbytes"), [sym("shl"), sym("cnt"), sym("sh")]],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("nbytes"), 6n]]]
        ],
        [
          sym("let"),
          [[sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("nbytes")]]],
          [
            sym("if"),
            [sym(">"), sym("nbytes"), 0n],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 14n]],
              [
                sym("i64->ptr"),
                [sym("+"), [sym("+"), [sym("val->i64"), sym("v")], 11n], [sym("shl"), sym("st"), sym("sh")]]
              ],
              sym("nbytes")
            ]
          ],
          [sym("ret"), sym("out")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_from_tvec",
      [[sym("v"), sym("val")], [sym("start_v"), sym("val")], [sym("cnt_v"), sym("val")]],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("wv0"),
          [sym("val->i64"), sym("v")],
          sym("w0"),
          [sym("val->i64"), sym("start_v")],
          sym("w1"),
          [sym("val->i64"), sym("cnt_v")]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wv0"), 7n], 5n],
          [sym("tailcall"), "rt_w1d_err_len_type_val", sym("v")]
        ],
        [
          sym("$x8"),
          [sym("sub"), [sym("and"), [sym("$x6"), sym("wv0"), -5n], 248n], sym("sh"), -1n],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("sub"), 56n], [sym("=="), sym("sub"), 136n]],
            [sym("set!"), sym("sh"), 3n]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("sub"), 88n], [sym("=="), sym("sub"), 184n]],
            [sym("set!"), sym("sh"), 2n]
          ],
          [sym("if"), [sym("=="), sym("sub"), 248n], [sym("set!"), sym("sh"), 0n]],
          [sym("if"), [sym("<"), sym("sh"), 0n], [sym("tailcall"), "rt_w1d_err_len_type_val", sym("v")]],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("w0"), 7n], 0n],
              [sym("!="), [sym("and"), sym("w1"), 7n], 0n]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("$x9"),
            [
              sym("st"),
              [sym("sar"), sym("w0"), 3n],
              sym("cnt"),
              [sym("sar"), sym("w1"), 3n],
              sym("vlen"),
              [sym("$x6"), sym("wv0"), 3n]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("<"), sym("st"), 0n],
                [sym("<"), sym("cnt"), 0n],
                [sym(">"), sym("st"), sym("vlen")],
                [sym(">"), sym("cnt"), [sym("-"), sym("vlen"), sym("st")]]
              ],
              [sym("tailcall"), "rt_prim_oob_val"]
            ],
            [
              sym("$x9"),
              [sym("nbytes"), [sym("shl"), sym("cnt"), sym("sh")]],
              [sym("if"), [sym("u>"), sym("nbytes"), 67108864n], [sym("tailcall"), "rt_prim_oob_val"]],
              [
                sym("$x16"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                "rt_w1d_bytes_from_tvec_slow",
                sym("v"),
                sym("st"),
                sym("cnt"),
                sym("sh")
              ],
              [sym("if"), [sym("=="), sym("nbytes"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
              [
                sym("$x9"),
                [sym("sp"), [sym("$x40"), sym("wv0"), 11n, [sym("shl"), sym("st"), sym("sh")]]],
                [
                  sym("if"),
                  [sym("=="), sym("nbytes"), 1n],
                  [
                    sym("$x9"),
                    [sym("b"), [sym("$x5"), [sym("i64->ptr"), sym("sp")], 0n]],
                    [
                      sym("impl"),
                      [
                        sym("wasm32"),
                        [
                          sym("ret"),
                          [
                            sym("i64->val"),
                            [
                              sym("or"),
                              [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_byte_strs"]], [sym("*"), sym("b"), 24n]],
                              2n
                            ]
                          ]
                        ]
                      ],
                      [
                        sym("portable"),
                        [
                          sym("let"),
                          [
                            [
                              sym("tbl"),
                              sym("i64"),
                              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_bss_str_cache"]], 0n]
                            ]
                          ],
                          [sym("if"), [sym("=="), sym("tbl"), 0n], [sym("tailcall"), "rt_w1d_byte_str_init_get", sym("b")]],
                          [
                            sym("ret"),
                            [
                              sym("i64->val"),
                              [sym("or"), [sym("+"), [sym("+"), sym("tbl"), 2400n], [sym("*"), sym("b"), 24n]], 2n]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("u<"), sym("nbytes"), 262144n],
                  [
                    sym("$x8"),
                    [
                      sym("totb"),
                      [sym("and"), [sym("+"), sym("nbytes"), 24n], -8n],
                      sym("cur"),
                      [sym("hp-get")],
                      sym("nxt"),
                      [sym("+"), sym("cur"), sym("totb")]
                    ],
                    [
                      sym("if"),
                      [sym("and"), [sym("u>="), sym("nxt"), sym("cur")], [sym("u<="), sym("nxt"), [sym("hl-get")]]],
                      [
                        sym("progn"),
                        [sym("hp-set"), sym("nxt")],
                        [
                          sym("let"),
                          [
                            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]],
                            [sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
                          ],
                          [sym("$x3"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 16n], 8n, sym("nbytes")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8n, 0n],
                          [
                            sym("impl"),
                            [
                              sym("x86-64"),
                              [
                                sym("if"),
                                [sym("u<="), sym("nbytes"), 64n],
                                [
                                  sym("tailcall"),
                                  "rt_w1f_u8_copy_short",
                                  sym("res"),
                                  [sym("+"), sym("cur"), 16n],
                                  sym("sp"),
                                  sym("nbytes")
                                ],
                                [
                                  sym("if"),
                                  [sym("u<="), sym("nbytes"), 2048n],
                                  [sym("tailcall"), "rt_w1f_u8_copy_avx_ret", sym("res"), [sym("+"), sym("cur"), 16n], sym("sp"), sym("nbytes")],
                                  [sym("memcpy"), [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]], [sym("i64->ptr"), sym("sp")], sym("nbytes")]
                                ]
                              ]
                            ],
                            [
                              sym("aarch64"),
                              [
                                sym("if"),
                                [sym("u<="), sym("nbytes"), 64n],
                                [
                                  sym("tailcall"),
                                  "rt_w1f_u8_copy_short",
                                  sym("res"),
                                  [sym("+"), sym("cur"), 16n],
                                  sym("sp"),
                                  sym("nbytes")
                                ],
                                [
                                  sym("tailcall"),
                                  "rt_w1f_u8_copy_avx_ret",
                                  sym("res"),
                                  [sym("+"), sym("cur"), 16n],
                                  sym("sp"),
                                  sym("nbytes")
                                ]
                              ]
                            ],
                            [
                              sym("portable"),
                              [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]],
                                [sym("i64->ptr"), sym("sp")],
                                sym("nbytes")
                              ]
                            ]
                          ],
                          [sym("ret"), sym("res")]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("tailcall"), "rt_w1d_bytes_from_tvec_slow", sym("v"), sym("st"), sym("cnt"), sym("sh")]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Compact Group E bytes, vector, and SIMD routines (part 16). */
// local
function xaAirRtW1dBgrp16(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_f64_mul_add1_slow",
      [
        [sym("a"), sym("val")],
        [sym("b"), sym("val")],
        [sym("na"), sym("i64")],
        [sym("alpha"), sym("f64")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("na"), 5n]]]
      ],
      [
        sym("let*"),
        [
          [
            sym("$x2"),
            sym("totb"),
            [sym("+"), 16n, [sym("shl"), sym("na"), 3n]],
            sym("p"),
            [sym("call"), "rt_alloc", sym("totb")]
          ],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
          [sym("pa"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 11n]]],
          [sym("pb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], 11n]]],
          [sym("pd"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("p"), 16n]]]
        ],
        [sym("$x3"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 56n], 8n, sym("na")],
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
              [
                sym("call-void"),
                "rt_w1x_f64_mul_add1_avx",
                sym("pa"),
                sym("pb"),
                sym("pd"),
                sym("na"),
                sym("alpha"),
                1.0
              ],
              [
                sym("call-void"),
                "rt_w1x_f64_mul_add1_sse",
                sym("pa"),
                sym("pb"),
                sym("pd"),
                sym("na"),
                sym("alpha"),
                1.0
              ]
            ]
          ],
          [
            sym("aarch64"),
            [
              sym("call-void"),
              "rt_w1x_f64_mul_add1_sse",
              sym("pa"),
              sym("pb"),
              sym("pd"),
              sym("na"),
              sym("alpha"),
              1.0
            ]
          ],
          [
            sym("portable"),
            [
              sym("let"),
              [[sym("i"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("na")],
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
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_f64_vec_mul_add1",
      [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("alpha_v"), sym("val")]],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("wa"),
          [sym("val->i64"), sym("a")],
          sym("wb"),
          [sym("val->i64"), sym("b")],
          sym("wal"),
          [sym("val->i64"), sym("alpha_v")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wa"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], -5n], 248n], 56n]
          ],
          "rt_w1d_err_not_f64v_val",
          sym("wa")
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wb"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], -5n], 248n], 56n]
          ],
          "rt_w1d_err_not_f64v_val",
          sym("wb")
        ],
        [
          sym("let*"),
          [
            [
              sym("alpha"),
              sym("f64"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), [sym("and"), sym("wal"), 7n], 5n],
                  [sym("=="), [sym("and"), [sym("$x6"), sym("wal"), -5n], 248n], 216n]
                ],
                [sym("load"), sym("f64"), [sym("i64->ptr"), sym("wal")], 3n],
                [sym("call"), "rt_w1d_val_to_f64", sym("alpha_v")]
              ]
            ],
            [
              sym("$x2"),
              sym("na"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 3n],
              sym("nb"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 3n]
            ]
          ],
          [sym("if"), [sym("!="), sym("na"), sym("nb")], [sym("tailcall"), "rt_prim_oob_val"]],
          [
            sym("$x8"),
            [
              sym("totb"),
              [sym("+"), 16n, [sym("shl"), sym("na"), 3n]],
              sym("cur"),
              [sym("hp-get")],
              sym("nxt"),
              [sym("+"), sym("cur"), sym("totb")]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("u<"), sym("totb"), 262144n],
                [sym("u>="), sym("nxt"), sym("cur")],
                [sym("u<="), sym("nxt"), [sym("hl-get")]]
              ],
              [
                sym("let"),
                [
                  [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]],
                  [sym("pa"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wa"), 11n]]],
                  [sym("pb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wb"), 11n]]],
                  [sym("pd"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]]]
                ],
                [sym("hp-set"), sym("nxt")],
                [sym("$x3"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 56n], 8n, sym("na")],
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
                      [
                        sym("call-void"),
                        "rt_w1x_f64_mul_add1_avx",
                        sym("pa"),
                        sym("pb"),
                        sym("pd"),
                        sym("na"),
                        sym("alpha"),
                        1.0
                      ],
                      [
                        sym("call-void"),
                        "rt_w1x_f64_mul_add1_sse",
                        sym("pa"),
                        sym("pb"),
                        sym("pd"),
                        sym("na"),
                        sym("alpha"),
                        1.0
                      ]
                    ]
                  ],
                  [
                    sym("aarch64"),
                    [
                      sym("call-void"),
                      "rt_w1x_f64_mul_add1_sse",
                      sym("pa"),
                      sym("pb"),
                      sym("pd"),
                      sym("na"),
                      sym("alpha"),
                      1.0
                    ]
                  ],
                  [
                    sym("portable"),
                    [
                      sym("let"),
                      [[sym("i"), sym("i64"), 0n]],
                      [
                        sym("while"),
                        [sym("<"), sym("i"), sym("na")],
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
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5n]]]
              ]
            ],
            [sym("tailcall"), "rt_w1d_f64_mul_add1_slow", sym("a"), sym("b"), sym("na"), sym("alpha")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_f64_vec_scatter_add2",
      [
        [sym("idx"), sym("val")],
        [sym("va"), sym("val")],
        [sym("vb"), sym("val")],
        [sym("lo_v"), sym("val")],
        [sym("hi_v"), sym("val")],
        [sym("nb_v"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("$x9"),
        [
          sym("wi"),
          [sym("val->i64"), sym("idx")],
          sym("wa"),
          [sym("val->i64"), sym("va")],
          sym("wb"),
          [sym("val->i64"), sym("vb")],
          sym("wlo"),
          [sym("val->i64"), sym("lo_v")],
          sym("whi"),
          [sym("val->i64"), sym("hi_v")],
          sym("wnb"),
          [sym("val->i64"), sym("nb_v")]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wi"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wi")], -5n], 248n], 184n]
          ],
          [sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("wi")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wa"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], -5n], 248n], 56n]
          ],
          "rt_w1d_err_not_f64v_val",
          sym("wa")
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wb"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], -5n], 248n], 56n]
          ],
          "rt_w1d_err_not_f64v_val",
          sym("wb")
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wlo"), 7n], 0n],
            [sym("!="), [sym("and"), sym("whi"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wnb"), 7n], 0n]
          ],
          [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [
          sym("$x9"),
          [
            sym("ni"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wi")], 3n],
            sym("na"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 3n],
            sym("nbv"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 3n],
            sym("lo"),
            [sym("sar"), sym("wlo"), 3n],
            sym("hi"),
            [sym("sar"), sym("whi"), 3n],
            sym("nb"),
            [sym("sar"), sym("wnb"), 3n]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("lo"), 0n],
              [sym("<"), sym("hi"), sym("lo")],
              [sym(">"), sym("hi"), sym("ni")],
              [sym(">"), sym("hi"), sym("na")],
              [sym(">"), sym("hi"), sym("nbv")],
              [sym("<"), sym("nb"), 0n],
              [sym(">"), sym("nb"), 1048576n]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [
              sym("call-void"),
              "rt_w1d_sb_charge",
              [
                sym("+"),
                [sym("+"), 1n, [sym("shr"), [sym("-"), sym("hi"), sym("lo")], 5n]],
                [sym("shr"), sym("nb"), 2n]
              ]
            ]
          ],
          [
            sym("$x8"),
            [
              sym("totb"),
              [sym("+"), 16n, [sym("shl"), sym("nb"), 3n]],
              sym("pa"),
              [sym("call"), "rt_alloc", sym("totb")]
            ],
            [-84n, sym("pa")],
            [
              sym("let*"),
              [
                [sym("da_v"), sym("val"), [sym("i64->val"), [sym("or"), sym("pa"), 5n]]],
                [sym("pb"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]]
              ],
              [-84n, sym("pb")],
              [
                sym("let*"),
                [
                  [sym("db_v"), sym("val"), [sym("i64->val"), [sym("or"), sym("pb"), 5n]]],
                  [sym("ip"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("idx")], 11n]]],
                  [sym("vap"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("va")], 11n]]],
                  [sym("vbp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("vb")], 11n]]],
                  [sym("dap"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("da_v")], 11n]]],
                  [sym("dbp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("db_v")], 11n]]],
                  [sym("i"), sym("i64"), sym("lo")]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("hi")],
                  [
                    sym("let"),
                    [
                      [
                        sym("g"),
                        sym("i64"),
                        [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("ip"), sym("i"), 4n, 0n]]
                      ]
                    ],
                    [
                      sym("$x11"),
                      [sym("u<"), sym("g"), sym("nb")],
                      [-85n, sym("dap"), sym("vap"), sym("dbp"), sym("vbp")]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ]
                ],
                [sym("ret"), [sym("call"), "rt_b_cons", sym("da_v"), sym("db_v")]]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Compact Group E bytes, vector, and SIMD routines (part 17). */
// local
function xaAirRtW1dBgrp17(): unknown {
  return [[sym("routine"), "rt_b_i32_vec_filter_sel", [
    [sym("v"), sym("val")],
    [sym("sel"), sym("val")],
    [sym("mn_v"), sym("val")],
    [sym("mx_v"), sym("val")]
  ], sym("->"), [sym("val")], [
    sym("$x9"),
    [
      sym("wv"),
      [sym("val->i64"), sym("v")],
      sym("ws"),
      [sym("val->i64"), sym("sel")],
      sym("wmn"),
      [sym("val->i64"), sym("mn_v")],
      sym("wmx"),
      [sym("val->i64"), sym("mx_v")]
    ],
    [
      sym("if"),
      [
        sym("or"),
        [sym("!="), [sym("and"), sym("wv"), 7n], 5n],
        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wv")], -5n], 248n], 184n]
      ],
      [sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("wv")]
    ],
    [
      sym("if"),
      [
        sym("or"),
        [sym("!="), [sym("and"), sym("ws"), 7n], 5n],
        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], -5n], 248n], 184n]
      ],
      [sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("ws")]
    ],
    [
      sym("if"),
      [
        sym("or"),
        [sym("!="), [sym("and"), sym("wmn"), 7n], 0n],
        [sym("!="), [sym("and"), sym("wmx"), 7n], 0n]
      ],
      [sym("tailcall"), "rt_w1d_err_not_num_val"]
    ],
    [
      sym("$x9"),
      [
        sym("vn"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wv")], 3n],
        sym("sn"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 3n],
        sym("mn"),
        [sym("sar"), sym("wmn"), 3n],
        sym("mx"),
        [sym("sar"), sym("wmx"), 3n]
      ],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("sn"), 5n]]]
      ],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("sn"), 0n], [sym(">"), sym("mn"), sym("mx")]],
        [
          sym("let*"),
          [
            [sym("p0"), sym("i64"), [sym("call"), "rt_alloc", 16n]],
            [sym("pp0"), sym("ptr"), [sym("i64->ptr"), sym("p0")]]
          ],
          [sym("store"), sym("i64"), sym("pp0"), 0n, [sym("or"), [sym("shl"), 16n, 8n], 184n]],
          [sym("store"), sym("i64"), sym("pp0"), 8n, 0n],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("p0"), 5n]]]
        ]
      ],
      [
        sym("let"),
        [[sym("span"), sym("i64"), [sym("-"), sym("mx"), sym("mn")]]],
        [
          sym("if"),
          [sym("<="), sym("sn"), 4096n],
          [
            sym("let*"),
            [
              [sym("sbuf"), sym("ptr"), [sym("alloca"), 16388n]],
              [sym("sbuf_i"), sym("i64"), [sym("ptr->i64"), sym("sbuf")]],
              [sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("v")], 11n]]],
              [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("sel")], 11n]]],
              [sym("$x2"), sym("j"), 0n, sym("k"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("j"), sym("sn")],
              [
                sym("let"),
                [
                  [
                    sym("r"),
                    sym("i64"),
                    [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4n, 0n]]
                  ]
                ],
                [sym("if"), [sym("u>="), sym("r"), sym("vn")], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                  sym("$x9"),
                  [sym("x"), [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("vp"), sym("r"), 4n, 0n]]],
                  [sym("storex"), sym("i32"), sym("sbuf"), sym("k"), 4n, 0n, [sym("trunc"), sym("i32"), sym("r")]],
                  [
                    sym("$x23"),
                    sym("k"),
                    [sym("select"), [sym("u<="), [sym("-"), sym("x"), sym("mn")], sym("span")], 1n, 0n]
                  ],
                  [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("nb"), sym("i64"), [sym("shl"), sym("k"), 2n]],
                [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16n, sym("nb")], 7n], -8n]],
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 184n]],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("k")],
              [
                sym("if"),
                [sym(">"), sym("nb"), 0n],
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("p"), [sym("-"), sym("totb"), 8n]]],
                    0n,
                    0n
                  ],
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), sym("p"), 16n]],
                    [sym("i64->ptr"), sym("sbuf_i")],
                    sym("nb")
                  ]
                ]
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ],
          [
            sym("let"),
            [
              [sym("vp0"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("v")], 11n]]],
              [sym("sp0"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("sel")], 11n]]],
              [sym("$x2"), sym("j"), 0n, sym("k_tot"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("j"), sym("sn")],
              [
                sym("let"),
                [
                  [
                    sym("r"),
                    sym("i64"),
                    [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("sp0"), sym("j"), 4n, 0n]]
                  ]
                ],
                [sym("if"), [sym("u>="), sym("r"), sym("vn")], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                  sym("$x23"),
                  sym("k_tot"),
                  [
                    sym("select"),
                    [
                      sym("u<="),
                      [
                        sym("-"),
                        [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("vp0"), sym("r"), 4n, 0n]],
                        sym("mn")
                      ],
                      sym("span")
                    ],
                    1n,
                    0n
                  ]
                ]
              ],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("k_tot"), 0n],
              [
                sym("let*"),
                [
                  [sym("p0"), sym("i64"), [sym("call"), "rt_alloc", 16n]],
                  [sym("pp0"), sym("ptr"), [sym("i64->ptr"), sym("p0")]]
                ],
                [sym("store"), sym("i64"), sym("pp0"), 0n, [sym("or"), [sym("shl"), 16n, 8n], 184n]],
                [sym("store"), sym("i64"), sym("pp0"), 8n, 0n],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p0"), 5n]]]
              ]
            ],
            [
              sym("let*"),
              [
                [
                  sym("$x2"),
                  sym("totb"),
                  [sym("and"), [sym("+"), [sym("+"), 16n, [sym("shl"), sym("k_tot"), 2n]], 7n], -8n],
                  sym("p"),
                  [sym("call"), "rt_alloc", sym("totb")]
                ],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                [sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("v")], 11n]]],
                [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("sel")], 11n]]],
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("p"), 16n]]],
                [sym("k"), sym("i64"), 0n]
              ],
              [sym("$x3"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 184n], 8n, sym("k_tot")],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("p"), [sym("-"), sym("totb"), 8n]]],
                0n,
                0n
              ],
              [sym("set!"), sym("j"), 0n],
              [
                sym("while"),
                [sym("<"), sym("j"), sym("sn")],
                [
                  sym("$x8"),
                  [
                    sym("r"),
                    [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4n, 0n]],
                    sym("x"),
                    [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("vp"), sym("r"), 4n, 0n]]
                  ],
                  [sym("storex"), sym("i32"), sym("dp"), sym("k"), 4n, 0n, [sym("trunc"), sym("i32"), sym("r")]],
                  [
                    sym("$x23"),
                    sym("k"),
                    [sym("select"), [sym("u<="), [sym("-"), sym("x"), sym("mn")], sym("span")], 1n, 0n]
                  ],
                  [sym("if"), [sym("=="), sym("k"), sym("k_tot")], [sym("break")]]
                ],
                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
            ]
          ]
        ]
      ]
    ]
  ]], [
    sym("routine"),
    "rt_b_f64_vec_dot_sel",
    [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("sel"), sym("val")]],
    sym("val"),
    [
      sym("$x9"),
      [
        sym("wa"),
        [sym("val->i64"), sym("a")],
        sym("wb"),
        [sym("val->i64"), sym("b")],
        sym("ws"),
        [sym("val->i64"), sym("sel")]
      ],
      [
        sym("$x16"),
        [
          sym("or"),
          [sym("!="), [sym("and"), sym("wa"), 7n], 5n],
          [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], -5n], 248n], 56n]
        ],
        "rt_w1d_err_not_f64v_val",
        sym("wa")
      ],
      [
        sym("$x16"),
        [
          sym("or"),
          [sym("!="), [sym("and"), sym("wb"), 7n], 5n],
          [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], -5n], 248n], 56n]
        ],
        "rt_w1d_err_not_f64v_val",
        sym("wb")
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 5n],
          [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], -5n], 248n], 184n]
        ],
        [sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("ws")]
      ],
      [
        sym("$x9"),
        [
          sym("na"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 3n],
          sym("nb"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 3n],
          sym("sn"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 3n]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("sn"), 5n]]]
        ],
        [
          sym("let"),
          [
            [sym("ap"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wa"), 11n]]],
            [sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wb"), 11n]]],
            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 11n]]],
            [
              sym("$x2"),
              sym("lim"),
              [sym("select"), [sym("<"), sym("na"), sym("nb")], sym("na"), sym("nb")],
              sym("j"),
              0n
            ],
            [sym("acc"), sym("f64"), 0.0]
          ],
          [
            sym("while"),
            [sym("<"), sym("j"), sym("sn")],
            [
              sym("let"),
              [
                [
                  sym("r"),
                  sym("i64"),
                  [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4n, 0n]]
                ]
              ],
              [sym("if"), [sym("u>="), sym("r"), sym("lim")], [sym("tailcall"), "rt_prim_oob_val"]],
              [sym("set!"), sym("acc"), [83n, sym("acc"), sym("r")]],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
            ]
          ],
          [sym("tailcall"), "rt_f64_box", sym("acc")]
        ]
      ]
    ]
  ]];
}

/** Compact Group E bytes, vector, and SIMD routines (part 18). */
// local
function xaAirRtW1dBgrp18(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_i32_mask_range_run",
      [
        [sym("vp"), sym("ptr")],
        [sym("dp"), sym("ptr")],
        [sym("$x7"), sym("lo"), sym("hi"), sym("mn"), sym("mx")],
        [sym("res"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("cnt"),
          [sym("-"), sym("hi"), sym("lo")],
          sym("nb"),
          [sym("shr"), [sym("+"), sym("cnt"), 7n], 3n]
        ],
        [
          sym("$x11"),
          [sym("or"), [sym("=="), sym("cnt"), 0n], [sym(">"), sym("mn"), sym("mx")]],
          [
            sym("if"),
            [sym(">"), sym("nb"), 0n],
            [sym("memset"), sym("dp"), [sym("trunc"), sym("i8"), 0n], sym("nb")]
          ],
          [sym("ret"), sym("res")]
        ],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("$x11"),
              [
                sym("!="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                0n
              ],
              [
                sym("call-void"),
                "rt_w1x_i32_mask_range_avx",
                sym("vp"),
                sym("dp"),
                sym("lo"),
                sym("hi"),
                sym("mn"),
                sym("mx")
              ],
              [sym("ret"), sym("res")]
            ]
          ],
          [
            sym("aarch64"),
            [
              sym("call-void"),
              "rt_w1x_i32_mask_range_avx",
              sym("vp"),
              sym("dp"),
              sym("lo"),
              sym("hi"),
              sym("mn"),
              sym("mx")
            ],
            [sym("ret"), sym("res")]
          ]
        ],
        [
          sym("$x9"),
          [sym("span"), [sym("-"), sym("mx"), sym("mn")], sym("bi"), 0n, sym("off"), 0n],
          [
            sym("while"),
            [sym("<"), sym("off"), sym("cnt")],
            [
              sym("$x9"),
              [
                sym("b"),
                0n,
                sym("bit"),
                0n,
                sym("lim"),
                [
                  sym("select"),
                  [sym("<"), [sym("+"), sym("off"), 8n], sym("cnt")],
                  [sym("+"), sym("off"), 8n],
                  sym("cnt")
                ]
              ],
              [
                sym("while"),
                [sym("<"), [sym("+"), sym("off"), sym("bit")], sym("lim")],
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
                          [sym("+"), sym("lo"), [sym("+"), sym("off"), sym("bit")]],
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
              [sym("storex"), sym("i8"), sym("dp"), sym("bi"), 1n, 0n, [sym("trunc"), sym("i8"), sym("b")]],
              [sym("set!"), sym("bi"), [sym("+"), sym("bi"), 1n]],
              [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]
            ]
          ],
          [sym("ret"), sym("res")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_i32_mask_range_slow",
      [
        [sym("v"), sym("val")],
        [sym("lo"), sym("i64")],
        [sym("hi"), sym("i64")],
        [sym("mn"), sym("i64")],
        [sym("mx"), sym("i64")],
        [sym("nb"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("call-void"),
          "rt_w1d_sb_charge",
          [sym("+"), 1n, [sym("shr"), [sym("-"), sym("hi"), sym("lo")], 5n]]
        ]
      ],
      [
        sym("let*"),
        [
          [
            sym("$x2"),
            sym("totb"),
            [sym("and"), [sym("+"), sym("nb"), 23n], -8n],
            sym("p"),
            [sym("call"), "rt_alloc", sym("totb")]
          ],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
        ],
        [sym("$x3"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 248n], 8n, sym("nb")],
        [
          sym("if"),
          [sym(">"), sym("nb"), 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("p"), [sym("-"), sym("totb"), 8n]]],
            0n,
            0n
          ]
        ],
        [
          sym("tailcall"),
          "rt_w1d_i32_mask_range_run",
          [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("v")], 11n]],
          [sym("i64->ptr"), [sym("+"), sym("p"), 16n]],
          sym("lo"),
          sym("hi"),
          sym("mn"),
          sym("mx"),
          [sym("i64->val"), [sym("or"), sym("p"), 5n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_i32_vec_mask_range",
      [
        [sym("v"), sym("val")],
        [sym("lo_v"), sym("val")],
        [sym("hi_v"), sym("val")],
        [sym("mn_v"), sym("val")],
        [sym("mx_v"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("wv"),
          [sym("val->i64"), sym("v")],
          sym("wlo"),
          [sym("val->i64"), sym("lo_v")],
          sym("whi"),
          [sym("val->i64"), sym("hi_v")],
          sym("wmn"),
          [sym("val->i64"), sym("mn_v")],
          sym("wmx"),
          [sym("val->i64"), sym("mx_v")]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wv"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wv")], -5n], 248n], 184n]
          ],
          [sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("wv")]
        ],
        [
          sym("$x12"),
          [
            sym("and"),
            [sym("or"), [sym("or"), sym("wlo"), sym("whi")], [sym("or"), sym("wmn"), sym("wmx")]],
            7n
          ],
          [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [
          sym("$x9"),
          [
            sym("n"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wv")], 3n],
            sym("lo"),
            [sym("sar"), sym("wlo"), 3n],
            sym("hi"),
            [sym("sar"), sym("whi"), 3n],
            sym("mn"),
            [sym("sar"), sym("wmn"), 3n],
            sym("mx"),
            [sym("sar"), sym("wmx"), 3n]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("lo"), 0n],
              [sym("<"), sym("hi"), sym("lo")],
              [sym(">"), sym("hi"), sym("n")]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("mn"), -2147483648n],
              [sym(">"), sym("mn"), 2147483647n],
              [sym("<"), sym("mx"), -2147483648n],
              [sym(">"), sym("mx"), 2147483647n]
            ],
            [sym("tailcall"), "rt_w1d_err_i32_rng_val"]
          ],
          [
            sym("$x8"),
            [
              sym("nb"),
              [sym("shr"), [sym("+"), [sym("-"), sym("hi"), sym("lo")], 7n], 3n],
              sym("totb"),
              [sym("and"), [sym("+"), sym("nb"), 23n], -8n],
              sym("cur"),
              [sym("hp-get")],
              sym("nxt"),
              [sym("+"), sym("cur"), sym("totb")]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("u<"), sym("totb"), 262144n],
                [sym("u>="), sym("nxt"), sym("cur")],
                [sym("u<="), sym("nxt"), [sym("hl-get")]]
              ],
              [
                sym("let"),
                [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                [sym("hp-set"), sym("nxt")],
                [sym("$x3"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 248n], 8n, sym("nb")],
                [
                  sym("if"),
                  [sym(">"), sym("nb"), 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8n, 0n]
                ],
                [
                  sym("tailcall"),
                  "rt_w1d_i32_mask_range_run",
                  [sym("i64->ptr"), [sym("+"), sym("wv"), 11n]],
                  [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]],
                  sym("lo"),
                  sym("hi"),
                  sym("mn"),
                  sym("mx"),
                  [sym("i64->val"), [sym("or"), sym("cur"), 5n]]
                ]
              ]
            ],
            [
              sym("tailcall"),
              "rt_w1d_i32_mask_range_slow",
              sym("v"),
              sym("lo"),
              sym("hi"),
              sym("mn"),
              sym("mx"),
              sym("nb")
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_f64_mask_range",
      10n,
      [
        [sym("vp"), sym("ptr")],
        [sym("mp"), sym("ptr")],
        [sym("dp"), sym("ptr")],
        [sym("lo"), sym("i64")],
        [sym("vn"), sym("i64")],
        [sym("nb"), sym("i64")],
        [sym("mn"), sym("f64")],
        [sym("mx"), sym("f64")]
      ],
      [
        sym("tailcall"),
        "rt_w1x_f64_mask_range_avx",
        sym("vp"),
        sym("mp"),
        sym("dp"),
        sym("lo"),
        sym("vn"),
        sym("nb"),
        sym("mn"),
        sym("mx")
      ],
      [
        sym("let*"),
        [
          [sym("x"), sym("f64"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8n, 0n]],
          [
            sym("ok"),
            sym("i64"),
            [
              sym("and"),
              [sym("select"), [sym("f>="), sym("x"), sym("mn")], 1n, 0n],
              [sym("select"), [sym("f<="), sym("x"), sym("mx")], 1n, 0n]
            ]
          ]
        ],
        [sym("set!"), sym("ow"), [sym("$x20"), sym("ow"), sym("ok"), sym("tz")]]
      ],
      [
        sym("let"),
        [[sym("x"), sym("f64"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8n, 0n]]],
        [
          sym("set!"),
          sym("ob"),
          [
            sym("$x20"),
            sym("ob"),
            [
              sym("and"),
              [sym("select"), [sym("f>="), sym("x"), sym("mn")], 1n, 0n],
              [sym("select"), [sym("f<="), sym("x"), sym("mx")], 1n, 0n]
            ],
            sym("tz")
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_f64_mask_lt",
      10n,
      [
        [sym("vp"), sym("ptr")],
        [sym("mp"), sym("ptr")],
        [sym("dp"), sym("ptr")],
        [sym("lo"), sym("i64")],
        [sym("vn"), sym("i64")],
        [sym("nb"), sym("i64")],
        [sym("mx"), sym("f64")]
      ],
      [
        sym("tailcall"),
        "rt_w1x_f64_mask_lt_avx",
        sym("vp"),
        sym("mp"),
        sym("dp"),
        sym("lo"),
        sym("vn"),
        sym("nb"),
        sym("mx")
      ],
      [
        sym("$x9"),
        [
          sym("ok"),
          [
            sym("select"),
            [sym("f<"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8n, 0n], sym("mx")],
            1n,
            0n
          ]
        ],
        [sym("set!"), sym("ow"), [sym("$x20"), sym("ow"), sym("ok"), sym("tz")]]
      ],
      [
        sym("set!"),
        sym("ob"),
        [
          sym("$x20"),
          sym("ob"),
          [
            sym("select"),
            [sym("f<"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8n, 0n], sym("mx")],
            1n,
            0n
          ],
          sym("tz")
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_f64_mask_gt",
      10n,
      [
        [sym("vp"), sym("ptr")],
        [sym("mp"), sym("ptr")],
        [sym("dp"), sym("ptr")],
        [sym("lo"), sym("i64")],
        [sym("vn"), sym("i64")],
        [sym("nb"), sym("i64")],
        [sym("mn"), sym("f64")]
      ],
      [
        sym("tailcall"),
        "rt_w1x_f64_mask_gt_avx",
        sym("vp"),
        sym("mp"),
        sym("dp"),
        sym("lo"),
        sym("vn"),
        sym("nb"),
        sym("mn")
      ],
      [
        sym("$x9"),
        [
          sym("ok"),
          [
            sym("select"),
            [sym("f>"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8n, 0n], sym("mn")],
            1n,
            0n
          ]
        ],
        [sym("set!"), sym("ow"), [sym("$x20"), sym("ow"), sym("ok"), sym("tz")]]
      ],
      [
        sym("set!"),
        sym("ob"),
        [
          sym("$x20"),
          sym("ob"),
          [
            sym("select"),
            [sym("f>"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8n, 0n], sym("mn")],
            1n,
            0n
          ],
          sym("tz")
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_f64_mask_filter_slow",
      [
        [sym("v"), sym("val")],
        [sym("mask"), sym("val")],
        [sym("lo"), sym("i64")],
        [sym("vn"), sym("i64")],
        [sym("nb"), sym("i64")],
        [sym("op"), sym("i64")],
        [sym("mn"), sym("f64")],
        [sym("mx"), sym("f64")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, sym("nb")]]
      ],
      [
        sym("let*"),
        [
          [
            sym("$x2"),
            sym("totb"),
            [sym("and"), [sym("+"), sym("nb"), 23n], -8n],
            sym("p"),
            [sym("call"), "rt_alloc", sym("totb")]
          ],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
          [sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("v")], 11n]]],
          [sym("mp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("mask")], 11n]]],
          [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("p"), 16n]]]
        ],
        [sym("$x3"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 248n], 8n, sym("nb")],
        [
          sym("if"),
          [sym(">"), sym("nb"), 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("p"), [sym("-"), sym("totb"), 8n]]],
            0n,
            0n
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 0n],
          [
            sym("call-void"),
            "rt_w1d_f64_mask_range",
            sym("vp"),
            sym("mp"),
            sym("dp"),
            sym("lo"),
            sym("vn"),
            sym("nb"),
            sym("mn"),
            sym("mx")
          ],
          [
            sym("if"),
            [sym("=="), sym("op"), 1n],
            [
              sym("call-void"),
              "rt_w1d_f64_mask_lt",
              sym("vp"),
              sym("mp"),
              sym("dp"),
              sym("lo"),
              sym("vn"),
              sym("nb"),
              sym("mx")
            ],
            [
              sym("call-void"),
              "rt_w1d_f64_mask_gt",
              sym("vp"),
              sym("mp"),
              sym("dp"),
              sym("lo"),
              sym("vn"),
              sym("nb"),
              sym("mn")
            ]
          ]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
      ]
    ]
  ];
}

/** Compact Group E bytes, vector, and SIMD routines (part 19). */
// local
function xaAirRtW1dBgrp19(): unknown {
  return [
    [
      sym("routine"),
      "rt_b_f64_vec_mask_filter",
      [
        [sym("v"), sym("val")],
        [sym("mask"), sym("val")],
        [sym("lo_v"), sym("val")],
        [sym("op_v"), sym("val")],
        [sym("mn_v"), sym("val")],
        [sym("mx_v"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("wv"),
          [sym("val->i64"), sym("v")],
          sym("wm"),
          [sym("val->i64"), sym("mask")],
          sym("wlo"),
          [sym("val->i64"), sym("lo_v")],
          sym("wop"),
          [sym("val->i64"), sym("op_v")]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wv"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wv")], -5n], 248n], 56n]
          ],
          [sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wv")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wm"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wm")], -5n], 248n], 248n]
          ],
          "rt_w1d_err_not_u8v_val",
          sym("wm")
        ],
        [
          sym("$x12"),
          [sym("and"), [sym("or"), sym("wlo"), sym("wop")], 7n],
          [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [
          sym("let*"),
          [
            [sym("mn"), sym("f64"), [sym("call"), "rt_w1d_val_to_f64", sym("mn_v")]],
            [sym("mx"), sym("f64"), [sym("call"), "rt_w1d_val_to_f64", sym("mx_v")]],
            [
              sym("$x2"),
              sym("vn"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wv")], 3n],
              sym("nb"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wm")], 3n],
              sym("lo"),
              [sym("sar"), sym("wlo"), 3n],
              sym("op"),
              [sym("sar"), sym("wop"), 3n]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("lo"), 0n],
              [sym(">"), sym("lo"), sym("vn")],
              [sym("<"), sym("op"), 0n],
              [sym(">"), sym("op"), 2n]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("$x8"),
            [
              sym("totb"),
              [sym("and"), [sym("+"), sym("nb"), 23n], -8n],
              sym("cur"),
              [sym("hp-get")],
              sym("nxt"),
              [sym("+"), sym("cur"), sym("totb")]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("u<"), sym("totb"), 262144n],
                [sym("u>="), sym("nxt"), sym("cur")],
                [sym("u<="), sym("nxt"), [sym("hl-get")]]
              ],
              [
                sym("let"),
                [
                  [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]],
                  [sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wv"), 11n]]],
                  [sym("mp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wm"), 11n]]],
                  [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]]]
                ],
                [sym("hp-set"), sym("nxt")],
                [sym("$x3"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 248n], 8n, sym("nb")],
                [
                  sym("if"),
                  [sym(">"), sym("nb"), 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8n, 0n]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("op"), 0n],
                  [
                    sym("call-void"),
                    "rt_w1d_f64_mask_range",
                    sym("vp"),
                    sym("mp"),
                    sym("dp"),
                    sym("lo"),
                    sym("vn"),
                    sym("nb"),
                    sym("mn"),
                    sym("mx")
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("op"), 1n],
                    [
                      sym("call-void"),
                      "rt_w1d_f64_mask_lt",
                      sym("vp"),
                      sym("mp"),
                      sym("dp"),
                      sym("lo"),
                      sym("vn"),
                      sym("nb"),
                      sym("mx")
                    ],
                    [
                      sym("call-void"),
                      "rt_w1d_f64_mask_gt",
                      sym("vp"),
                      sym("mp"),
                      sym("dp"),
                      sym("lo"),
                      sym("vn"),
                      sym("nb"),
                      sym("mn")
                    ]
                  ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5n]]]
              ]
            ],
            [
              sym("tailcall"),
              "rt_w1d_f64_mask_filter_slow",
              sym("v"),
              sym("mask"),
              sym("lo"),
              sym("vn"),
              sym("nb"),
              sym("op"),
              sym("mn"),
              sym("mx")
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_f64_vec_mask_dot",
      [
        [sym("a"), sym("val")],
        [sym("b"), sym("val")],
        [sym("mask"), sym("val")],
        [sym("lo_v"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("wa"),
          [sym("val->i64"), sym("a")],
          sym("wb"),
          [sym("val->i64"), sym("b")],
          sym("wm"),
          [sym("val->i64"), sym("mask")],
          sym("wlo"),
          [sym("val->i64"), sym("lo_v")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wa"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], -5n], 248n], 56n],
            [sym("!="), [sym("and"), sym("wb"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], -5n], 248n], 56n]
          ],
          "rt_w1d_err_not_f64v_val",
          sym("wa")
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wm"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wm")], -5n], 248n], 248n]
          ],
          "rt_w1d_err_not_u8v_val",
          sym("wm")
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wlo"), 7n], 0n],
          [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [
          sym("$x9"),
          [
            sym("na"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 3n],
            sym("nb_v"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 3n],
            sym("nb"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wm")], 3n],
            sym("lo"),
            [sym("sar"), sym("wlo"), 3n]
          ],
          [sym("if"), [sym("<"), sym("lo"), 0n], [sym("tailcall"), "rt_prim_oob_val"]],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, sym("nb")]]
          ],
          [
            sym("let"),
            [
              [sym("ap"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wa"), 11n]]],
              [sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wb"), 11n]]],
              [sym("mp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wm"), 11n]]],
              [
                sym("$x2"),
                sym("lim"),
                [sym("select"), [sym("<"), sym("na"), sym("nb_v")], sym("na"), sym("nb_v")],
                sym("nb8"),
                [sym("and"), sym("nb"), -8n],
                sym("bi"),
                0n
              ],
              [sym("acc"), sym("f64"), 0.0]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("<="), sym("lo"), sym("lim")],
                [sym("<="), [sym("shl"), sym("nb8"), 3n], [sym("-"), sym("lim"), sym("lo")]]
              ],
              [
                sym("let"),
                [[sym("acc0"), sym("f64"), 0.0], [sym("acc1"), sym("f64"), 0.0]],
                [
                  sym("while"),
                  [sym("<"), sym("bi"), sym("nb8")],
                  [
                    sym("$x9"),
                    [sym("mw"), [sym("$x6"), [sym("+"), [sym("ptr->i64"), sym("mp")], sym("bi")], 0n]],
                    [
                      sym("$x12"),
                      sym("mw"),
                      [
                        sym("$x9"),
                        [sym("base"), [sym("+"), sym("lo"), [sym("shl"), sym("bi"), 3n]]],
                        [
                          sym("while"),
                          [sym("!="), sym("mw"), 0n],
                          [
                            sym("$x8"),
                            [
                              sym("tz0"),
                              [sym("ctz"), sym("mw")],
                              sym("m1"),
                              [sym("and"), sym("mw"), [sym("-"), sym("mw"), 1n]],
                              sym("i0"),
                              [sym("+"), sym("base"), sym("tz0")]
                            ],
                            [sym("set!"), sym("acc0"), [83n, sym("acc0"), sym("i0")]],
                            [sym("$x13"), sym("m1"), [sym("break")]],
                            [
                              sym("$x8"),
                              [sym("tz1"), [sym("ctz"), sym("m1")], sym("i1"), [sym("+"), sym("base"), sym("tz1")]],
                              [
                                sym("$x10"),
                                sym("acc1"),
                                [83n, sym("acc1"), sym("i1")],
                                sym("mw"),
                                [sym("and"), sym("m1"), [sym("-"), sym("m1"), 1n]]
                              ]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [sym("$x23"), sym("bi"), 8n]
                ],
                [sym("set!"), sym("acc"), [sym("fadd"), sym("acc0"), sym("acc1")]]
              ],
              [
                sym("while"),
                [sym("<"), sym("bi"), sym("nb8")],
                [
                  sym("$x9"),
                  [sym("mw"), [sym("$x6"), [sym("+"), [sym("ptr->i64"), sym("mp")], sym("bi")], 0n]],
                  [
                    sym("$x12"),
                    sym("mw"),
                    [
                      sym("$x9"),
                      [sym("base"), [sym("+"), sym("lo"), [sym("shl"), sym("bi"), 3n]]],
                      [
                        sym("while"),
                        [sym("!="), sym("mw"), 0n],
                        [
                          sym("$x8"),
                          [sym("tz"), [sym("ctz"), sym("mw")], sym("idx"), [sym("+"), sym("base"), sym("tz")]],
                          [sym("if"), [sym("u>="), sym("idx"), sym("lim")], [sym("tailcall"), "rt_prim_oob_val"]],
                          [
                            sym("$x10"),
                            sym("acc"),
                            [83n, sym("acc"), sym("idx")],
                            sym("mw"),
                            [sym("and"), sym("mw"), [sym("-"), sym("mw"), 1n]]
                          ]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("$x23"), sym("bi"), 8n]
              ]
            ],
            [
              sym("while"),
              [sym("<"), sym("bi"), sym("nb")],
              [
                sym("let"),
                [
                  [
                    sym("mb"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("loadx"), sym("i8"), sym("mp"), sym("bi"), 1n, 0n]]
                  ]
                ],
                [
                  sym("$x12"),
                  sym("mb"),
                  [
                    sym("$x9"),
                    [sym("base"), [sym("+"), sym("lo"), [sym("shl"), sym("bi"), 3n]]],
                    [
                      sym("while"),
                      [sym("!="), sym("mb"), 0n],
                      [
                        sym("$x8"),
                        [sym("tz"), [sym("ctz"), sym("mb")], sym("idx"), [sym("+"), sym("base"), sym("tz")]],
                        [sym("if"), [sym("u>="), sym("idx"), sym("lim")], [sym("tailcall"), "rt_prim_oob_val"]],
                        [
                          sym("$x10"),
                          sym("acc"),
                          [83n, sym("acc"), sym("idx")],
                          sym("mb"),
                          [sym("and"), sym("mb"), [sym("-"), sym("mb"), 1n]]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("bi"), [sym("+"), sym("bi"), 1n]]
            ],
            [sym("tailcall"), "rt_f64_box", sym("acc")]
          ]
        ]
      ]
    ]
  ];
}

/** Compact Group E bytes, vector, and SIMD routines (part 20). */
// local
function xaAirRtW1dBgrp20(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_f32_dot32_sc",
      [[sym("qp"), sym("i64")], [sym("rp"), sym("i64")], [sym("dim"), sym("i64")]],
      sym("->"),
      [sym("f64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("acc"), sym("ptr"), [sym("alloca"), 128n]],
          [sym("pq"), sym("ptr"), [sym("i64->ptr"), sym("qp")]],
          [sym("pr"), sym("ptr"), [sym("i64->ptr"), sym("rp")]],
          [sym("$x2"), sym("lim16"), [sym("and"), sym("dim"), -16n], sym("j"), 0n, sym("k"), 0n],
          [sym("d"), sym("f64"), [sym("f"), 0.0]]
        ],
        [
          sym("while"),
          [sym("<"), sym("j"), 16n],
          [sym("storex"), sym("f64"), sym("acc"), sym("j"), 8n, 0n, [sym("f"), 0.0]],
          [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
        ],
        [
          sym("while"),
          [sym("<"), sym("k"), sym("lim16")],
          [sym("set!"), sym("j"), 0n],
          [
            sym("while"),
            [sym("<"), sym("j"), 16n],
            [
              sym("storex"),
              sym("f64"),
              sym("acc"),
              sym("j"),
              8n,
              0n,
              [
                sym("f32->f64"),
                [
                  sym("f64->f32"),
                  [
                    sym("fma"),
                    [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("pq"), sym("j"), 4n, 0n]],
                    [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("pr"), sym("j"), 4n, 0n]],
                    [sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8n, 0n]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
          ],
          [sym("$x10"), sym("pq"), [sym("ptr+"), sym("pq"), 64n], sym("pr"), [sym("ptr+"), sym("pr"), 64n]],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 16n]]
        ],
        [
          sym("if"),
          [sym("<="), [sym("+"), sym("k"), 8n], sym("dim")],
          [
            sym("progn"),
            [sym("set!"), sym("j"), 0n],
            [
              sym("while"),
              [sym("<"), sym("j"), 8n],
              [
                sym("storex"),
                sym("f64"),
                sym("acc"),
                sym("j"),
                8n,
                0n,
                [
                  sym("f32->f64"),
                  [
                    sym("f64->f32"),
                    [
                      sym("fma"),
                      [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("pq"), sym("j"), 4n, 0n]],
                      [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("pr"), sym("j"), 4n, 0n]],
                      [sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8n, 0n]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
            ],
            [sym("$x10"), sym("pq"), [sym("ptr+"), sym("pq"), 32n], sym("pr"), [sym("ptr+"), sym("pr"), 32n]],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
          ]
        ],
        [sym("set!"), sym("j"), 0n],
        [
          sym("while"),
          [sym("<"), sym("j"), 8n],
          [
            sym("storex"),
            sym("f64"),
            sym("acc"),
            sym("j"),
            8n,
            0n,
            [
              sym("f32->f64"),
              [
                sym("f64->f32"),
                [
                  sym("fadd"),
                  [sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8n, 0n],
                  [sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8n, 64n]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
        ],
        [
          sym("set!"),
          sym("d"),
          [
            sym("fadd"),
            [
              sym("fadd"),
              [sym("fadd"), [sym("load"), sym("f64"), sym("acc"), 0n], [sym("load"), sym("f64"), sym("acc"), 32n]],
              [
                sym("fadd"),
                [sym("load"), sym("f64"), sym("acc"), 16n],
                [sym("load"), sym("f64"), sym("acc"), 48n]
              ]
            ],
            [
              sym("fadd"),
              [sym("fadd"), [sym("load"), sym("f64"), sym("acc"), 8n], [sym("load"), sym("f64"), sym("acc"), 40n]],
              [
                sym("fadd"),
                [sym("load"), sym("f64"), sym("acc"), 24n],
                [sym("load"), sym("f64"), sym("acc"), 56n]
              ]
            ]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("k"), sym("dim")],
          [
            sym("set!"),
            sym("d"),
            [
              sym("fadd"),
              sym("d"),
              [
                sym("fmul"),
                [sym("f32->f64"), [sym("load"), sym("f32"), sym("pq"), 0n]],
                [sym("f32->f64"), [sym("load"), sym("f32"), sym("pr"), 0n]]
              ]
            ]
          ],
          [sym("set!"), sym("pq"), [sym("ptr+"), sym("pq"), 4n]],
          [sym("set!"), sym("pr"), [sym("ptr+"), sym("pr"), 4n]],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
        ],
        [sym("ret"), sym("d")]
      ]
    ]
  ];
}

/** Compact Group E bytes, vector, and SIMD routines (part 21). */
// local
function xaAirRtW1dBgrp21(): unknown {
  return [[sym("routine"), "rt_w1d_f32_dots", [
    [sym("qp"), sym("i64")],
    [sym("fp"), sym("i64")],
    [sym("dim"), sym("i64")],
    [sym("rs"), sym("i64")],
    [sym("idp"), sym("i64")],
    [sym("start"), sym("i64")],
    [sym("cnt"), sym("i64")],
    [sym("op"), sym("i64")]
  ], sym("->"), null, [sym("attrs"), sym("noguard")], [sym("impl"), [
    sym("x86-64"),
    [
      sym("$x9"),
      [
        sym("has"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
        sym("rb4"),
        [sym("shl"), sym("rs"), 2n],
        sym("lim16"),
        [sym("and"), sym("dim"), -16n],
        sym("i"),
        0n
      ],
      [
        sym("if"),
        [sym("=="), sym("has"), 0n],
        [
          sym("progn"),
          [
            sym("while"),
            [sym("<"), sym("i"), sym("cnt")],
            [
              sym("let"),
              [
                [
                  sym("r"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("=="), sym("idp"), 0n],
                    [sym("+"), sym("start"), sym("i")],
                    [
                      sym("sext"),
                      sym("i64"),
                      [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("idp")], sym("i"), 4n, 0n]
                    ]
                  ]
                ]
              ],
              [
                sym("storex"),
                sym("f64"),
                [sym("i64->ptr"), sym("op")],
                sym("i"),
                8n,
                0n,
                [
                  sym("call"),
                  "rt_w1d_f32_dot32_sc",
                  sym("qp"),
                  [sym("+"), sym("fp"), [sym("*"), sym("r"), sym("rb4")]],
                  sym("dim")
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("ret")]
        ]
      ],
      [
        sym("$x16"),
        [sym("=="), sym("idp"), 0n],
        "rt_w1d_f32_dots_seq_x64",
        sym("qp"),
        [sym("+"), sym("fp"), [sym("*"), sym("start"), sym("rb4")]],
        sym("dim"),
        sym("rb4"),
        sym("cnt"),
        sym("op")
      ],
      [
        sym("while"),
        [sym("<"), sym("i"), sym("cnt")],
        [
          sym("let*"),
          [
            [
              sym("$x2"),
              sym("i1"),
              [
                sym("select"),
                [sym("<"), [sym("+"), sym("i"), 1n], sym("cnt")],
                [sym("+"), sym("i"), 1n],
                sym("i")
              ],
              sym("i2"),
              [
                sym("select"),
                [sym("<"), [sym("+"), sym("i"), 2n], sym("cnt")],
                [sym("+"), sym("i"), 2n],
                sym("i1")
              ],
              sym("i3"),
              [
                sym("select"),
                [sym("<"), [sym("+"), sym("i"), 3n], sym("cnt")],
                [sym("+"), sym("i"), 3n],
                sym("i2")
              ]
            ],
            [-72n, sym("r0"), sym("i"), sym("r1"), sym("i1"), sym("r2"), sym("i2"), sym("r3"), sym("i3")],
            [-73n, sym("pa"), sym("r0"), sym("pb"), sym("r1"), sym("pc"), sym("r2"), sym("pd"), sym("r3")],
            [sym("pq"), sym("ptr"), [sym("i64->ptr"), sym("qp")]],
            [sym("a0"), [sym("vec"), sym("f32"), 8n], [sym("vzero"), [sym("vec"), sym("f32"), 8n]]],
            [sym("a1"), [sym("vec"), sym("f32"), 8n], [sym("vzero"), [sym("vec"), sym("f32"), 8n]]],
            [sym("b0"), [sym("vec"), sym("f32"), 8n], [sym("vzero"), [sym("vec"), sym("f32"), 8n]]],
            [sym("b1"), [sym("vec"), sym("f32"), 8n], [sym("vzero"), [sym("vec"), sym("f32"), 8n]]],
            [sym("c0"), [sym("vec"), sym("f32"), 8n], [sym("vzero"), [sym("vec"), sym("f32"), 8n]]],
            [sym("c1"), [sym("vec"), sym("f32"), 8n], [sym("vzero"), [sym("vec"), sym("f32"), 8n]]],
            [sym("d0"), [sym("vec"), sym("f32"), 8n], [sym("vzero"), [sym("vec"), sym("f32"), 8n]]],
            [sym("d1"), [sym("vec"), sym("f32"), 8n], [sym("vzero"), [sym("vec"), sym("f32"), 8n]]],
            [sym("k"), sym("i64"), 0n],
            [sym("da"), sym("f64"), [sym("f"), 0.0]],
            [sym("db"), sym("f64"), [sym("f"), 0.0]],
            [sym("dc"), sym("f64"), [sym("f"), 0.0]],
            [sym("dd"), sym("f64"), [sym("f"), 0.0]]
          ],
          [
            sym("while"),
            [sym("<"), sym("k"), sym("lim16")],
            [
              sym("let"),
              [
                [
                  sym("q0"),
                  [sym("vec"), sym("f32"), 8n],
                  [sym("vload"), [sym("vec"), sym("f32"), 8n], sym("pq"), 0n]
                ],
                [
                  sym("q1"),
                  [sym("vec"), sym("f32"), 8n],
                  [sym("vload"), [sym("vec"), sym("f32"), 8n], sym("pq"), 32n]
                ]
              ],
              [
                -53n,
                sym("a0"),
                sym("a1"),
                sym("pa"),
                sym("b0"),
                sym("b1"),
                sym("pb"),
                sym("c0"),
                sym("c1"),
                sym("pc"),
                sym("d0"),
                sym("d1"),
                sym("pd")
              ]
            ],
            [
              sym("$x10"),
              sym("pq"),
              [sym("ptr+"), sym("pq"), 64n],
              sym("pa"),
              [sym("ptr+"), sym("pa"), 64n],
              sym("pb"),
              [sym("ptr+"), sym("pb"), 64n],
              sym("pc"),
              [sym("ptr+"), sym("pc"), 64n],
              sym("pd"),
              [sym("ptr+"), sym("pd"), 64n]
            ],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 16n]]
          ],
          [
            sym("if"),
            [sym("<="), [sym("+"), sym("k"), 8n], sym("dim")],
            [
              sym("let"),
              [
                [
                  sym("q0"),
                  [sym("vec"), sym("f32"), 8n],
                  [sym("vload"), [sym("vec"), sym("f32"), 8n], sym("pq"), 0n]
                ]
              ],
              [-76n, sym("a0"), sym("pa"), sym("b0"), sym("pb"), sym("c0"), sym("pc"), sym("d0"), sym("pd")],
              [
                sym("$x10"),
                sym("pq"),
                [sym("ptr+"), sym("pq"), 32n],
                sym("pa"),
                [sym("ptr+"), sym("pa"), 32n],
                sym("pb"),
                [sym("ptr+"), sym("pb"), 32n],
                sym("pc"),
                [sym("ptr+"), sym("pc"), 32n],
                sym("pd"),
                [sym("ptr+"), sym("pd"), 32n]
              ],
              [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
            ]
          ],
          [
            sym("let*"),
            [
              [
                -52n,
                sym("sa"),
                sym("a0"),
                sym("a1"),
                sym("wa"),
                sym("la"),
                sym("ha"),
                sym("sb"),
                sym("b0"),
                sym("b1"),
                sym("wb"),
                sym("lb"),
                sym("hb"),
                sym("sc"),
                sym("c0"),
                sym("c1"),
                sym("wc"),
                sym("lc"),
                sym("hc"),
                sym("sd"),
                sym("d0"),
                sym("d1"),
                sym("wd"),
                sym("ld"),
                sym("hd")
              ]
            ],
            [sym("vzeroupper")],
            [
              sym("let"),
              [
                [sym("hva"), [sym("vec"), sym("f64"), 2n], [sym("vadd"), sym("la"), sym("ha")]],
                [sym("hvb"), [sym("vec"), sym("f64"), 2n], [sym("vadd"), sym("lb"), sym("hb")]],
                [sym("hvc"), [sym("vec"), sym("f64"), 2n], [sym("vadd"), sym("lc"), sym("hc")]],
                [sym("hvd"), [sym("vec"), sym("f64"), 2n], [sym("vadd"), sym("ld"), sym("hd")]]
              ],
              [-74n, sym("da"), sym("hva"), sym("db"), sym("hvb"), sym("dc"), sym("hvc"), sym("dd"), sym("hvd")]
            ]
          ],
          [
            sym("while"),
            [sym("<"), sym("k"), sym("dim")],
            [
              sym("let"),
              [[sym("qv"), sym("f64"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("pq"), 0n]]]],
              [-67n, sym("da"), sym("pa"), sym("db"), sym("pb"), sym("dc"), sym("pc"), sym("dd"), sym("pd")]
            ],
            [
              sym("$x10"),
              sym("pq"),
              [sym("ptr+"), sym("pq"), 4n],
              sym("pa"),
              [sym("ptr+"), sym("pa"), 4n],
              sym("pb"),
              [sym("ptr+"), sym("pb"), 4n],
              sym("pc"),
              [sym("ptr+"), sym("pc"), 4n],
              sym("pd"),
              [sym("ptr+"), sym("pd"), 4n]
            ],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
          ],
          [sym("storex"), sym("f64"), [sym("i64->ptr"), sym("op")], sym("i3"), 8n, 0n, sym("dd")],
          [sym("storex"), sym("f64"), [sym("i64->ptr"), sym("op")], sym("i2"), 8n, 0n, sym("dc")],
          [sym("storex"), sym("f64"), [sym("i64->ptr"), sym("op")], sym("i1"), 8n, 0n, sym("db")],
          [sym("storex"), sym("f64"), [sym("i64->ptr"), sym("op")], sym("i"), 8n, 0n, sym("da")],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 4n]]
        ]
      ],
      [sym("ret")]
    ]
  ], [104n], [
    sym("aarch64"),
    [
      sym("$x9"),
      [
        sym("rb4"),
        [sym("shl"), sym("rs"), 2n],
        sym("lim16"),
        [sym("and"), sym("dim"), -16n],
        sym("i"),
        0n
      ],
      [
        sym("while"),
        [sym("<"), sym("i"), sym("cnt")],
        [
          sym("let*"),
          [
            [
              sym("r"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), sym("idp"), 0n],
                [sym("+"), sym("start"), sym("i")],
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("idp")], sym("i"), 4n, 0n]
                ]
              ]
            ],
            [sym("pa"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("fp"), [sym("*"), sym("r"), sym("rb4")]]]],
            [sym("pq"), sym("ptr"), [sym("i64->ptr"), sym("qp")]],
            [sym("n0"), [sym("vec"), sym("f32"), 4n], [sym("vzero"), [sym("vec"), sym("f32"), 4n]]],
            [sym("n1"), [sym("vec"), sym("f32"), 4n], [sym("vzero"), [sym("vec"), sym("f32"), 4n]]],
            [sym("n2"), [sym("vec"), sym("f32"), 4n], [sym("vzero"), [sym("vec"), sym("f32"), 4n]]],
            [sym("n3"), [sym("vec"), sym("f32"), 4n], [sym("vzero"), [sym("vec"), sym("f32"), 4n]]],
            [sym("k"), sym("i64"), 0n],
            [sym("d"), sym("f64"), [sym("f"), 0.0]]
          ],
          [
            sym("while"),
            [sym("<"), sym("k"), sym("lim16")],
            [-62n, sym("n0"), 0n, sym("n1"), 16n, sym("n2"), 32n, sym("n3"), 48n],
            [sym("$x10"), sym("pq"), [sym("ptr+"), sym("pq"), 64n], sym("pa"), [sym("ptr+"), sym("pa"), 64n]],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 16n]]
          ],
          [
            sym("if"),
            [sym("<="), [sym("+"), sym("k"), 8n], sym("dim")],
            [
              sym("progn"),
              [-62n, sym("n0"), 0n, sym("n1"), 16n],
              [sym("$x10"), sym("pq"), [sym("ptr+"), sym("pq"), 32n], sym("pa"), [sym("ptr+"), sym("pa"), 32n]],
              [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("lo"), [sym("vec"), sym("f32"), 4n], [sym("vadd"), sym("n0"), sym("n2")]],
              [sym("hi"), [sym("vec"), sym("f32"), 4n], [sym("vadd"), sym("n1"), sym("n3")]],
              [
                sym("w01"),
                [sym("vec"), sym("f64"), 2n],
                [
                  sym("vadd"),
                  [
                    sym("vwiden"),
                    [sym("vec"), sym("f64"), 2n],
                    [sym("vget"), [sym("vec"), sym("f32"), 2n], sym("lo"), 0n]
                  ],
                  [
                    sym("vwiden"),
                    [sym("vec"), sym("f64"), 2n],
                    [sym("vget"), [sym("vec"), sym("f32"), 2n], sym("hi"), 0n]
                  ]
                ]
              ],
              [
                sym("w23"),
                [sym("vec"), sym("f64"), 2n],
                [
                  sym("vadd"),
                  [
                    sym("vwiden"),
                    [sym("vec"), sym("f64"), 2n],
                    [sym("vget"), [sym("vec"), sym("f32"), 2n], sym("lo"), 1n]
                  ],
                  [
                    sym("vwiden"),
                    [sym("vec"), sym("f64"), 2n],
                    [sym("vget"), [sym("vec"), sym("f32"), 2n], sym("hi"), 1n]
                  ]
                ]
              ],
              [sym("h"), [sym("vec"), sym("f64"), 2n], [sym("vadd"), sym("w01"), sym("w23")]]
            ],
            [-74n, sym("d"), sym("h")]
          ],
          [
            sym("while"),
            [sym("<"), sym("k"), sym("dim")],
            [
              sym("$x10"),
              sym("d"),
              [
                sym("fadd"),
                sym("d"),
                [
                  sym("fmul"),
                  [sym("f32->f64"), [sym("load"), sym("f32"), sym("pq"), 0n]],
                  [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 0n]]
                ]
              ],
              sym("pq"),
              [sym("ptr+"), sym("pq"), 4n],
              sym("pa"),
              [sym("ptr+"), sym("pa"), 4n]
            ],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
          ],
          [sym("storex"), sym("f64"), [sym("i64->ptr"), sym("op")], sym("i"), 8n, 0n, sym("d")],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ],
      [sym("ret")]
    ]
  ], [
    sym("portable"),
    [
      sym("$x9"),
      [sym("rb4"), [sym("shl"), sym("rs"), 2n], sym("i"), 0n],
      [
        sym("while"),
        [sym("<"), sym("i"), sym("cnt")],
        [
          sym("let"),
          [
            [
              sym("r"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), sym("idp"), 0n],
                [sym("+"), sym("start"), sym("i")],
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("idp")], sym("i"), 4n, 0n]
                ]
              ]
            ]
          ],
          [
            sym("storex"),
            sym("f64"),
            [sym("i64->ptr"), sym("op")],
            sym("i"),
            8n,
            0n,
            [
              sym("call"),
              "rt_w1d_f32_dot32_sc",
              sym("qp"),
              [sym("+"), sym("fp"), [sym("*"), sym("r"), sym("rb4")]],
              sym("dim")
            ]
          ]
        ],
        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
      ],
      [sym("ret")]
    ]
  ]]]];
}

/** Compact Group E bytes, vector, and SIMD routines (part 22). */
// local
function xaAirRtW1dBgrp22(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_f32_dots_chk",
      [
        [sym("q"), sym("val")],
        [sym("fl"), sym("val")],
        [sym("dim_v"), sym("val")],
        [sym("rs_v"), sym("val")],
        [sym("cnt_v"), sym("val")],
        [sym("out"), sym("val")]
      ],
      sym("->"),
      [sym("i64")],
      [
        sym("$x9"),
        [
          sym("wq"),
          [sym("val->i64"), sym("q")],
          sym("wf"),
          [sym("val->i64"), sym("fl")],
          sym("wd"),
          [sym("val->i64"), sym("dim_v")],
          sym("wr"),
          [sym("val->i64"), sym("rs_v")],
          sym("wc"),
          [sym("val->i64"), sym("cnt_v")],
          sym("wo"),
          [sym("val->i64"), sym("out")]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wq"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wq")], -5n], 248n], 88n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("wq")], [sym("ret"), 0n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wf"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wf")], -5n], 248n], 88n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("wf")], [sym("ret"), 0n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wo"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wo")], -5n], 248n], 56n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("wo")], [sym("ret"), 0n]]
        ],
        [
          sym("$x12"),
          [sym("and"), [sym("or"), sym("wd"), [sym("or"), sym("wr"), sym("wc")]], 7n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0n]]
        ],
        [
          sym("$x9"),
          [
            sym("dim"),
            [sym("sar"), sym("wd"), 3n],
            sym("rs"),
            [sym("sar"), sym("wr"), 3n],
            sym("cnt"),
            [sym("sar"), sym("wc"), 3n]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("dim"), 0n],
              [sym(">"), sym("dim"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wq")], 3n]],
              [sym("<"), sym("rs"), 0n],
              [sym(">"), sym("rs"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wf")], 3n]],
              [sym("<"), sym("cnt"), 0n],
              [sym(">"), sym("cnt"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wo")], 3n]]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n]]
          ],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [
              sym("call-void"),
              "rt_w1d_sb_charge",
              [sym("+"), 1n, [sym("*"), sym("cnt"), [sym("+"), sym("dim"), 1n]]]
            ]
          ],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_f32_dot_ids_chk",
      [
        [sym("fl"), sym("val")],
        [sym("dim_v"), sym("val")],
        [sym("rs_v"), sym("val")],
        [sym("ids"), sym("val")],
        [sym("off_v"), sym("val")],
        [sym("cnt_v"), sym("val")]
      ],
      sym("->"),
      [sym("i64")],
      [
        sym("$x9"),
        [sym("wi"), [sym("val->i64"), sym("ids")], sym("wo"), [sym("val->i64"), sym("off_v")]],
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
          [sym("!="), [sym("and"), sym("wo"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0n]]
        ],
        [
          sym("let*"),
          [
            [
              sym("$x2"),
              sym("dim"),
              [sym("sar"), [sym("val->i64"), sym("dim_v")], 3n],
              sym("rs"),
              [sym("sar"), [sym("val->i64"), sym("rs_v")], 3n],
              sym("cnt"),
              [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3n],
              sym("off"),
              [sym("sar"), sym("wo"), 3n],
              sym("flen"),
              [sym("$x6"), [sym("val->i64"), sym("fl")], 3n]
            ],
            [sym("ip"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wi"), 11n]]],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("off"), 0n],
              [sym(">"), sym("off"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wi")], 3n]],
              [
                sym(">"),
                [sym("+"), sym("off"), sym("cnt")],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wi")], 3n]
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n]]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("cnt")],
            [
              sym("let"),
              [
                [
                  sym("id"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [sym("loadx"), sym("i32"), sym("ip"), [sym("+"), sym("off"), sym("i")], 4n, 0n]
                  ]
                ]
              ],
              [
                sym("$x11"),
                [
                  sym("or"),
                  [sym("<"), sym("id"), 0n],
                  [sym(">"), [sym("$x22"), sym("id"), sym("rs"), sym("dim")], sym("flen")]
                ],
                [sym("call-void"), "rt_prim_oob"],
                [sym("ret"), 0n]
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
      "rt_w1d_f32_dot_rows_chk",
      [
        [sym("fl"), sym("val")],
        [sym("dim_v"), sym("val")],
        [sym("rs_v"), sym("val")],
        [sym("start_v"), sym("val")],
        [sym("cnt_v"), sym("val")]
      ],
      sym("->"),
      [sym("i64")],
      [
        sym("$x9"),
        [sym("ws"), [sym("val->i64"), sym("start_v")]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0n]]
        ],
        [
          sym("$x9"),
          [
            sym("dim"),
            [sym("sar"), [sym("val->i64"), sym("dim_v")], 3n],
            sym("rs"),
            [sym("sar"), [sym("val->i64"), sym("rs_v")], 3n],
            sym("cnt"),
            [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3n],
            sym("start"),
            [sym("sar"), sym("ws"), 3n],
            sym("flen"),
            [sym("$x6"), [sym("val->i64"), sym("fl")], 3n]
          ],
          [
            sym("$x11"),
            [
              sym("or"),
              [sym("<"), sym("start"), 0n],
              [sym(">"), sym("start"), sym("flen")],
              [
                sym("and"),
                [sym(">"), sym("cnt"), 0n],
                [
                  sym(">"),
                  [sym("$x22"), [sym("-"), [sym("+"), sym("start"), sym("cnt")], 1n], sym("rs"), sym("dim")],
                  sym("flen")
                ]
              ]
            ],
            [sym("call-void"), "rt_prim_oob"],
            [sym("ret"), 0n]
          ],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_f32_vec_dot_batch",
      12n,
      [
        [sym("q"), sym("val")],
        [sym("fl"), sym("val")],
        [sym("dim_v"), sym("val")],
        [sym("rs_v"), sym("val")],
        [sym("ids"), sym("val")],
        [sym("off_v"), sym("val")],
        [sym("cnt_v"), sym("val")],
        [sym("out"), sym("val")]
      ],
      [
        sym("call"),
        "rt_w1d_f32_dot_ids_chk",
        sym("fl"),
        sym("dim_v"),
        sym("rs_v"),
        sym("ids"),
        sym("off_v"),
        sym("cnt_v")
      ],
      [
        sym("+"),
        [sym("+"), [sym("val->i64"), sym("ids")], 11n],
        [sym("shl"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3n], 2n]
      ],
      0n
    ],
    [
      sym("routine"),
      "rt_fbip_f32_vec_dot_batch",
      13n,
      [
        [sym("q"), sym("val")],
        [sym("fl"), sym("val")],
        [sym("dim_v"), sym("val")],
        [sym("rs_v"), sym("val")],
        [sym("ids"), sym("val")],
        [sym("off_v"), sym("val")],
        [sym("cnt_v"), sym("val")],
        [sym("out"), sym("val")]
      ],
      [
        sym("call"),
        "rt_w1d_f32_dot_ids_chk",
        sym("fl"),
        sym("dim_v"),
        sym("rs_v"),
        sym("ids"),
        sym("off_v"),
        sym("cnt_v")
      ],
      [
        sym("+"),
        [sym("+"), [sym("val->i64"), sym("ids")], 11n],
        [sym("shl"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3n], 2n]
      ],
      0n,
      [
        sym("tailcall"),
        "rt_b_f32_vec_dot_batch",
        sym("q"),
        sym("fl"),
        sym("dim_v"),
        sym("rs_v"),
        sym("ids"),
        sym("off_v"),
        sym("cnt_v"),
        sym("out")
      ]
    ],
    [
      sym("routine"),
      "rt_b_f32_vec_dot_rows",
      12n,
      [
        [sym("q"), sym("val")],
        [sym("fl"), sym("val")],
        [sym("dim_v"), sym("val")],
        [sym("rs_v"), sym("val")],
        [sym("start_v"), sym("val")],
        [sym("cnt_v"), sym("val")],
        [sym("out"), sym("val")]
      ],
      [
        sym("call"),
        "rt_w1d_f32_dot_rows_chk",
        sym("fl"),
        sym("dim_v"),
        sym("rs_v"),
        sym("start_v"),
        sym("cnt_v")
      ],
      0n,
      [sym("sar"), [sym("val->i64"), sym("start_v")], 3n]
    ],
    [
      sym("routine"),
      "rt_fbip_f32_vec_dot_rows",
      13n,
      [
        [sym("q"), sym("val")],
        [sym("fl"), sym("val")],
        [sym("dim_v"), sym("val")],
        [sym("rs_v"), sym("val")],
        [sym("start_v"), sym("val")],
        [sym("cnt_v"), sym("val")],
        [sym("out"), sym("val")]
      ],
      [
        sym("call"),
        "rt_w1d_f32_dot_rows_chk",
        sym("fl"),
        sym("dim_v"),
        sym("rs_v"),
        sym("start_v"),
        sym("cnt_v")
      ],
      0n,
      [sym("sar"), [sym("val->i64"), sym("start_v")], 3n],
      [
        sym("tailcall"),
        "rt_b_f32_vec_dot_rows",
        sym("q"),
        sym("fl"),
        sym("dim_v"),
        sym("rs_v"),
        sym("start_v"),
        sym("cnt_v"),
        sym("out")
      ]
    ]
  ];
}

/** Compact Group E bytes, vector, and SIMD routines (part 23). */
// local
function xaAirRtW1dBgrp23(): unknown {
  return [
    [
      sym("routine"),
      "rt_b_f32_vec_dot_at",
      [
        [sym("a"), sym("val")],
        [sym("ao_v"), sym("val")],
        [sym("b"), sym("val")],
        [sym("bo_v"), sym("val")],
        [sym("dim_v"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("wa"),
          [sym("val->i64"), sym("a")],
          sym("wb"),
          [sym("val->i64"), sym("b")],
          sym("wao"),
          [sym("val->i64"), sym("ao_v")],
          sym("wbo"),
          [sym("val->i64"), sym("bo_v")],
          sym("wd"),
          [sym("val->i64"), sym("dim_v")]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wa"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], -5n], 248n], 88n]
          ],
          [sym("tailcall"), "rt_w1d_err_not_f32v_val", sym("wa")]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wb"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], -5n], 248n], 88n]
          ],
          [sym("tailcall"), "rt_w1d_err_not_f32v_val", sym("wb")]
        ],
        [
          sym("$x12"),
          [sym("and"), [sym("or"), sym("wao"), [sym("or"), sym("wbo"), sym("wd")]], 7n],
          [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [
          sym("$x9"),
          [
            sym("ao"),
            [sym("sar"), sym("wao"), 3n],
            sym("bo"),
            [sym("sar"), sym("wbo"), 3n],
            sym("dim"),
            [sym("sar"), sym("wd"), 3n],
            sym("na"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 3n],
            sym("nb"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 3n]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("u>"), sym("ao"), sym("na")],
              [sym("u>"), sym("bo"), sym("nb")],
              [sym("u>"), sym("dim"), [sym("-"), sym("na"), sym("ao")]],
              [sym("u>"), sym("dim"), [sym("-"), sym("nb"), sym("bo")]]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("dim"), 1n]]
          ],
          [
            sym("let"),
            [[sym("ys"), sym("ptr"), [sym("alloca"), 8n]]],
            [
              sym("call-void"),
              "rt_w1d_f32_dots",
              [sym("+"), [sym("+"), sym("wa"), 11n], [sym("shl"), sym("ao"), 2n]],
              [sym("+"), [sym("+"), sym("wb"), 11n], [sym("shl"), sym("bo"), 2n]],
              sym("dim"),
              sym("dim"),
              0n,
              0n,
              1n,
              [sym("ptr->i64"), sym("ys")]
            ],
            [sym("$x27"), [sym("load"), sym("f64"), sym("ys"), 0n]]
          ]
        ]
      ]
    ]
  ];
}

/** Compact SIMD mask-f64 routines (part 1). */
// local
function xaAirRtW1dMgrp1(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1x_f64_mask_range_avx",
      [
        [sym("vp"), sym("ptr")],
        [sym("mp"), sym("ptr")],
        [sym("dp"), sym("ptr")],
        [sym("lo"), sym("i64")],
        [sym("vn"), sym("i64")],
        [sym("nb"), sym("i64")],
        [sym("mn"), sym("f64")],
        [sym("mx"), sym("f64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            37n,
            [
              [sym("vmn"), [sym("vec"), sym("f64"), 4n], [sym("vbcast"), [sym("vec"), sym("f64"), 4n], sym("mn")]],
              [sym("vmx"), [sym("vec"), sym("f64"), 4n], [sym("vbcast"), [sym("vec"), sym("f64"), 4n], sym("mx")]]
            ],
            [[sym("m0"), sym("i64"), [39n, sym("x0")]], [sym("m1"), sym("i64"), [39n, sym("x1")]]],
            [
              sym("let"),
              [[sym("x"), sym("f64"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8n, 0n]]],
              [
                sym("set!"),
                sym("ob"),
                [
                  sym("$x20"),
                  sym("ob"),
                  [
                    sym("and"),
                    [sym("select"), [sym("f>="), sym("x"), sym("mn")], 1n, 0n],
                    [sym("select"), [sym("f<="), sym("x"), sym("mx")], 1n, 0n]
                  ],
                  sym("tz")
                ]
              ]
            ]
          ]
        ],
        [
          sym("aarch64"),
          [
            36n,
            [
              [sym("vmn"), [sym("vec"), sym("f64"), 2n], [sym("vbcast"), [sym("vec"), sym("f64"), 2n], sym("mn")]],
              [sym("vmx"), [sym("vec"), sym("f64"), 2n], [sym("vbcast"), [sym("vec"), sym("f64"), 2n], sym("mx")]]
            ],
            [
              [sym("m0"), sym("i64"), [39n, sym("x0")]],
              [sym("m1"), sym("i64"), [39n, sym("x1")]],
              [sym("m2"), sym("i64"), [39n, sym("x2")]],
              [sym("m3"), sym("i64"), [39n, sym("x3")]]
            ],
            [
              sym("let"),
              [[sym("x"), sym("f64"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8n, 0n]]],
              [
                sym("set!"),
                sym("ob"),
                [
                  sym("$x20"),
                  sym("ob"),
                  [
                    sym("and"),
                    [sym("select"), [sym("f>="), sym("x"), sym("mn")], 1n, 0n],
                    [sym("select"), [sym("f<="), sym("x"), sym("mx")], 1n, 0n]
                  ],
                  sym("tz")
                ]
              ]
            ]
          ]
        ],
        [
          sym("windows"),
          [
            sym("let"),
            [[sym("bi"), sym("i64"), 0n]],
            [
              38n,
              [
                sym("let"),
                [[sym("x"), sym("f64"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8n, 0n]]],
                [
                  sym("set!"),
                  sym("ob"),
                  [
                    sym("$x20"),
                    sym("ob"),
                    [
                      sym("and"),
                      [sym("select"), [sym("f>="), sym("x"), sym("mn")], 1n, 0n],
                      [sym("select"), [sym("f<="), sym("x"), sym("mx")], 1n, 0n]
                    ],
                    sym("tz")
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1x_f64_mask_lt_avx",
      11n,
      [sym("vgt"), sym("vth"), sym("x0")],
      [sym("vgt"), sym("vth"), sym("x1")],
      [sym("vgt"), sym("vth"), sym("x2")],
      [sym("vgt"), sym("vth"), sym("x3")],
      sym("f<")
    ],
    [
      sym("routine"),
      "rt_w1x_f64_mask_gt_avx",
      11n,
      [sym("vgt"), sym("x0"), sym("vth")],
      [sym("vgt"), sym("x1"), sym("vth")],
      [sym("vgt"), sym("x2"), sym("vth")],
      [sym("vgt"), sym("x3"), sym("vth")],
      sym("f>")
    ]
  ];
}

/** Combined numeric template table for w1_data_bytes routines (exported for lazy on-demand expansion). */
export function xaAirRtW1dBytesNtbl(): unknown {
  return append(
    xaAirRtW1dBntmpl1(),
    append(
      xaAirRtW1dBntmpl2(),
      append(xaAirRtW1dBntmpl3(), append(xaAirRtW1dBntmpl4(), xaAirRtW1dBntmpl5()))
    )
  );
}

/** Raw compact Group E bytes, typed-vector, and SIMD routine list. */
// local
function xaAirRtW1dBgrpAll(): unknown {
  return append(
    xaAirRtW1dBgrp1(),
    append(
      xaAirRtW1dBgrp2(),
      append(
        xaAirRtW1dBgrp3(),
        append(
          xaAirRtW1dBgrp4(),
          append(
            xaAirRtW1dBgrp5(),
            append(
              xaAirRtW1dBgrp6(),
              append(
                xaAirRtW1dBgrp7(),
                append(
                  xaAirRtW1dBgrp8(),
                  append(
                    xaAirRtW1dBgrp9(),
                    append(
                      xaAirRtW1dBgrp10(),
                      append(
                        xaAirRtW1dBgrp11(),
                        append(
                          xaAirRtW1dBgrp12(),
                          append(
                            xaAirRtW1dBgrp13(),
                            append(
                              xaAirRtW1dBgrp14(),
                              append(
                                xaAirRtW1dBgrp15(),
                                append(
                                  xaAirRtW1dBgrp16(),
                                  append(
                                    xaAirRtW1dBgrp17(),
                                    append(
                                      xaAirRtW1dBgrp18(),
                                      append(
                                        xaAirRtW1dBgrp19(),
                                        append(
                                          xaAirRtW1dBgrp20(),
                                          append(xaAirRtW1dBgrp21(), append(xaAirRtW1dBgrp22(), xaAirRtW1dBgrp23()))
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
  );
}

/** Raw compacted SIMD f64 mask routines exported to xa-air-rt-w1d-x64-simd-routines-lazy. */
export function xaAirRtW1dSimdMaskF64Raw(): unknown {
  return xaAirRtW1dMgrp1();
}

/** SIMD f64 mask routines exported to xa-air-rt-w1d-routines. */
export function xaAirRtW1dSimdMaskF64(): unknown {
  return xaAirRtW1nExpandList(xaAirRtW1dMgrp1(), xaAirRtW1dBytesNtbl(), xaAirRtW1nStmpl(), null);
}

/** Public export returning the Group E bytes, typed-vector, and SIMD routine bundle (eagerly expanded). */
export function xaAirRtW1dBytesRoutines(): unknown {
  return xaAirRtW1nExpandList(xaAirRtW1dBgrpAll(), xaAirRtW1dBytesNtbl(), xaAirRtW1nStmpl(), null);
}

/** Lazy Group E bytes, typed-vector, and SIMD routines expanded on demand only when reachable. */
export function xaAirRtW1dBytesRoutinesLazy(): unknown {
  return xaAirRtW1nLazyList(xaAirRtW1dBgrpAll(), sym("w1d"), xaAirRtW1dBytesNtbl(), null);
}


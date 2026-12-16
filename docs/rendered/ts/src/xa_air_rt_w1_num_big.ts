// [Alien pure view (ts) | 17 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/** Wave 1 numeric routines rt_err_f64_int through rt_w1n_alloc_big_raw_slow (part 1 of 14 of xa-air-rt-w1n-big-routines). */
// local
function xaAirRtW1nBigPart1(): unknown {
  return [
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
    ]
  ];
}

/** Wave 1 numeric routines rt_big_norm through rt_val_to_i64_checked (part 2 of 14 of xa-air-rt-w1n-big-routines). */
// local
function xaAirRtW1nBigPart2(): unknown {
  return [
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
    ]
  ];
}

/** Wave 1 numeric routines rt_big_cmp_abs through rt_big_sub_abs (part 3 of 14 of xa-air-rt-w1n-big-routines). */
// local
function xaAirRtW1nBigPart3(): unknown {
  return [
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
    ]
  ];
}

/** Wave 1 numeric routines rt_neg through rt_mul2 (part 4 of 14 of xa-air-rt-w1n-big-routines). */
// local
function xaAirRtW1nBigPart4(): unknown {
  return [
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
      "rt_w1n_sub_sb",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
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
        [sym("tailcall"), "rt_w1n_sub_sb", sym("a"), sym("b")]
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
    ]
  ];
}

/** Wave 1 numeric routines rt_w1n_mul_slow through rt_w1n_mul_big_fix (part 5 of 14 of xa-air-rt-w1n-big-routines). */
// local
function xaAirRtW1nBigPart5(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1n_mul_cold",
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
        sym("if"),
        [
          sym("and"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("a")], 7n], 6n],
          [sym("=="), [sym("and"), [sym("val->i64"), sym("b")], 7n], 6n]
        ],
        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
      ],
      [sym("tailcall"), "rt_w1n_fmt_bad"]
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
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_w1n_mul_gen", sym("a"), sym("b")]
      ],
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
              [sym("and"), [sym("u<="), sym("na"), 4n], [sym("u<="), sym("nb"), 4n]],
              [sym("tailcall"), "rt_w1n_mul_big_small", sym("a"), sym("b"), sym("na"), sym("nb")]
            ],
            [
              sym("if"),
              [sym("u<="), [sym("+"), sym("na"), sym("nb")], 134217700n],
              [
                sym("if"),
                [sym("and"), [sym("u>="), sym("na"), 96n], [sym("u>="), sym("nb"), 96n]],
                [sym("tailcall"), "rt_w1n_mul_kara_top", sym("a"), sym("b")],
                [sym("tailcall"), "rt_w1n_mul_big64", sym("a"), sym("b")]
              ]
            ]
          ]
        ],
        [sym("tailcall"), "rt_w1n_mul_cold", sym("a"), sym("b")]
      ]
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
            [sym("po"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("out")], 6n]]],
            [sym("i"), sym("i64"), 0n]
          ],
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
    ]
  ];
}

/** Wave 1 numeric routines rt_w1n_mul_big_small through rt_w1n_signed_u64 (part 6 of 14 of xa-air-rt-w1n-big-routines). */
// local
function xaAirRtW1nBigPart6(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1n_mul_big_small",
      [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("na"), sym("i64")], [sym("nb"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("na"), 0n], [sym("=="), sym("nb"), 0n]],
        [sym("ret"), [sym("i64->val"), 0n]]
      ],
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
          [sym("if"), [sym("u>"), sym("nw"), 1n], [sym("store"), sym("i64"), sym("lo"), 8n, sym("r1")]],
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
          [sym("wa"), sym("i64"), [sym("shr"), [sym("+"), [sym("load"), sym("i64"), sym("oa"), 16n], 1n], 1n]],
          [sym("wb"), sym("i64"), [sym("shr"), [sym("+"), [sym("load"), sym("i64"), sym("ob"), 16n], 1n], 1n]],
          [
            sym("out"),
            sym("val"),
            [
              sym("call"),
              "rt_w1n_alloc_big_raw",
              [sym("shl"), [sym("+"), sym("wa"), sym("wb")], 1n],
              [sym("*"), [sym("load"), sym("i64"), sym("oa"), 8n], [sym("load"), sym("i64"), sym("ob"), 8n]]
            ]
          ]
        ],
        [
          sym("call-void"),
          "rt_w1n_u64_sb_mul",
          [sym("+"), [sym("val->i64"), sym("out")], 18n],
          [sym("+"), [sym("val->i64"), sym("a")], 18n],
          sym("wa"),
          [sym("+"), [sym("val->i64"), sym("b")], 18n],
          sym("wb")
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
    ]
  ];
}

/**
 * Returns the multi-limb branch of rt_divmod_big, spliced into it: Knuth Algorithm D in base 2^32 on normalized
 * scratch copies, writing the quotient and, for mod, the unnormalized remainder.
 */
// local
function xaAirRtW1nDivmodKnuthD(): unknown {
  return [sym("let"), [
    [sym("u_buf"), sym("val"), [null]],
    [sym("v_buf"), sym("val"), [null]],
    [sym("lu_i"), sym("i64"), 0n],
    [sym("lv_i"), sym("i64"), 0n]
  ], [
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
  ], [sym("let*"), [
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
  ], [
    sym("let"),
    [
      [
        sym("_c"),
        sym("i64"),
        [sym("call"), "rt_w1n_u32_shl", sym("lv_i"), [sym("ptr->i64"), sym("lb2")], sym("nb"), sym("s")]
      ],
      [
        sym("c2"),
        sym("i64"),
        [sym("call"), "rt_w1n_u32_shl", sym("lu_i"), [sym("ptr->i64"), sym("la2")], sym("na"), sym("s")]
      ]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("lu"),
      [sym("*"), sym("na"), 4n],
      [sym("trunc"), sym("i32"), sym("c2")]
    ]
  ], [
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
            sym("if"),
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
              ]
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
          sym("call-void"),
          "rt_w1n_copy8",
          [sym("ptr->i64"), sym("lr2")],
          sym("lu_i"),
          [sym("shl"), sym("nb"), 2n]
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
            sym("store"),
            sym("i32"),
            sym("lr2"),
            [sym("*"), sym("nbm1"), 4n],
            [
              sym("trunc"),
              sym("i32"),
              [
                sym("shr"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lu"), [sym("*"), sym("nbm1"), 4n]]],
                sym("s")
              ]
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
  ]]];
}

/** Wave 1 numeric routines rt_divmod_big (part 7 of 14 of xa-air-rt-w1n-big-routines). */
// local
function xaAirRtW1nBigPart7(): unknown {
  return [[sym("routine"), "rt_divmod_big", [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("is_mod"), sym("i64")]], sym("->"), [sym("val")], [sym("if"), [sym("and"), [sym("=="), sym("is_mod"), 0n], [sym("=="), [sym("call"), "rt_f64_both", sym("a"), sym("b")], 1n]], [sym("tailcall"), "rt_b_f64_div", sym("a"), sym("b")]], [sym("if"), [sym("=="), [sym("val->i64"), sym("b")], 0n], [sym("let"), [[sym("ta"), sym("i64"), [sym("and"), [sym("val->i64"), sym("a")], 7n]]], [sym("if"), [sym("and"), [sym("!="), sym("ta"), 0n], [sym("!="), sym("ta"), 6n]], [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]], [sym("call-void"), "rt_div_zero"], [sym("ret"), [null]]]], [sym("let*"), [[sym("ba"), sym("val"), [sym("call"), "rt_to_big", sym("a")]], [sym("bb"), sym("val"), [sym("call"), "rt_to_big", sym("b")]], [sym("oa0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("ba")], 6n]], [sym("ob0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bb")], 6n]], [sym("sa"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa0")], 8n]], [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 8n]], [sym("na"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa0")], 16n]], [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob0")], 16n]]], [sym("while"), [sym("and"), [sym(">"), sym("na"), 1n], [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("oa0"), 24n]], [sym("*"), [sym("-"), sym("na"), 1n], 4n]]], 0n]], [sym("set!"), sym("na"), [sym("-"), sym("na"), 1n]]], [sym("while"), [sym("and"), [sym(">"), sym("nb"), 1n], [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ob0"), 24n]], [sym("*"), [sym("-"), sym("nb"), 1n], 4n]]], 0n]], [sym("set!"), sym("nb"), [sym("-"), sym("nb"), 1n]]], [sym("if"), [sym("or"), [sym("<="), sym("nb"), 0n], [sym("and"), [sym("=="), sym("nb"), 1n], [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ob0"), 24n]], 0n]], 0n]]], [sym("progn"), [sym("call-void"), "rt_div_zero"], [sym("ret"), [null]]]], [sym("if"), [sym("and"), [sym("<="), sym("na"), 2n], [sym("<="), sym("nb"), 2n], [sym("!="), [sym("tc-load"), sym("sandbox")], 2n]], [sym("let*"), [[sym("ua"), sym("i64"), [sym("call"), "rt_w1n_big_u64", [sym("i64->ptr"), sym("oa0")], sym("na")]], [sym("ub"), sym("i64"), [sym("call"), "rt_w1n_big_u64", [sym("i64->ptr"), sym("ob0")], sym("nb")]], [sym("q"), sym("i64"), [sym("udiv"), sym("ua"), sym("ub")]], [sym("r"), sym("i64"), [sym("-"), sym("ua"), [sym("*"), sym("q"), sym("ub")]]]], [sym("if"), [sym("=="), sym("is_mod"), 0n], [sym("if"), [sym("=="), sym("sa"), sym("sb")], [sym("tailcall"), "rt_u64_to_val", sym("q")], [sym("tailcall"), "rt_w1n_signed_u64", [sym("+"), sym("q"), [sym("select"), [sym("!="), sym("r"), 0n], 1n, 0n]], -1n]]], [sym("if"), [sym("and"), [sym("!="), sym("r"), 0n], [sym("!="), sym("sa"), sym("sb")]], [sym("set!"), sym("r"), [sym("-"), sym("ub"), sym("r")]]], [sym("tailcall"), "rt_w1n_signed_u64", sym("r"), sym("sb")]]], [sym("if"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n], [sym("call-void"), "rt_w1n_sb_charge", [sym("if"), [sym("or"), [sym("=="), sym("nb"), 1n], [sym("u<"), sym("na"), sym("nb")]], [sym("+"), sym("na"), 1n], [sym("+"), [sym("*"), [sym("-"), [sym("+"), sym("na"), 1n], sym("nb")], sym("nb")], [sym("+"), sym("na"), 1n]]]]], [sym("let"), [[sym("q_big"), sym("val"), [sym("if"), [sym("=="), sym("is_mod"), 0n], [sym("call"), "rt_alloc_big", sym("na"), 1n], [sym("i64->val"), 0n]]], [sym("r_big"), sym("val"), [sym("if"), [sym("!="), sym("is_mod"), 0n], [sym("call"), "rt_alloc_big", [sym("+"), sym("nb"), 1n], 1n], [sym("i64->val"), 0n]]], [sym("rem_nz"), sym("i64"), 0n]], [sym("let*"), [[sym("la"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("ba")], 6n], 24n]]], [sym("lb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bb")], 6n], 24n]]], [sym("lq"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("q_big")], 6n], 24n]]], [sym("lr"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("r_big")], 6n], 24n]]]], [sym("if"), [sym("=="), sym("nb"), 1n], [sym("let"), [[sym("d0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lb"), 0n]]], [sym("rem"), sym("i64"), 0n], [sym("k"), sym("i64"), sym("na")]], [sym("while"), [sym(">"), sym("k"), 0n], [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]], [sym("let*"), [[sym("cur"), sym("i64"), [sym("or"), [sym("shl"), sym("rem"), 32n], [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("la"), [sym("*"), sym("k"), 4n]]]]], [sym("qdigit"), sym("i64"), [sym("udiv"), sym("cur"), sym("d0")]]], [sym("set!"), sym("rem"), [sym("-"), sym("cur"), [sym("*"), sym("qdigit"), sym("d0")]]], [sym("if"), [sym("=="), sym("is_mod"), 0n], [sym("store"), sym("i32"), sym("lq"), [sym("*"), sym("k"), 4n], [sym("trunc"), sym("i32"), sym("qdigit")]]]]], [sym("if"), [sym("!="), sym("rem"), 0n], [sym("set!"), sym("rem_nz"), 1n]], [sym("if"), [sym("!="), sym("is_mod"), 0n], [sym("store"), sym("i32"), sym("lr"), 0n, [sym("trunc"), sym("i32"), sym("rem")]]]], [sym("if"), [sym("u<"), sym("na"), sym("nb")], [sym("progn"), [sym("if"), [sym("or"), [sym(">"), sym("na"), 1n], [sym("!="), [sym("load"), sym("i32"), sym("la"), 0n], 0n]], [sym("set!"), sym("rem_nz"), 1n]], [sym("if"), [sym("!="), sym("is_mod"), 0n], [sym("call-void"), "rt_w1n_copy8", [sym("ptr->i64"), sym("lr")], [sym("ptr->i64"), sym("la")], [sym("shl"), sym("na"), 2n]]]], xaAirRtW1nDivmodKnuthD()]], [sym("if"), [sym("=="), sym("is_mod"), 0n], [sym("let"), [[sym("qv"), sym("val"), [sym("call"), "rt_big_norm", sym("q_big")]]], [sym("if"), [sym("=="), sym("sa"), sym("sb")], [sym("ret"), sym("qv")]], [sym("if"), [sym("!="), sym("rem_nz"), 0n], [sym("set!"), sym("qv"), [sym("call"), "rt_add2", sym("qv"), [sym("i64->val"), 8n]]]], [sym("tailcall"), "rt_neg", sym("qv")]], [sym("let"), [[sym("rv"), sym("val"), [sym("call"), "rt_big_norm", sym("r_big")]]], [sym("if"), [sym("=="), [sym("val->i64"), sym("rv")], 0n], [sym("ret"), [sym("i64->val"), 0n]]], [sym("if"), [sym("=="), sym("sa"), sym("sb")], [sym("if"), [sym(">="), sym("sb"), 0n], [sym("ret"), sym("rv")], [sym("tailcall"), "rt_neg", sym("rv")]], [sym("let"), [[sym("br"), sym("val"), [sym("call"), "rt_to_big", sym("rv")]]], [sym("tailcall"), "rt_big_sub_abs", sym("bb"), sym("br"), sym("sb")]]]]]]]]]];
}

/** Wave 1 numeric routines rt_div2 through rt_cmp (part 8 of 14 of xa-air-rt-w1n-big-routines). */
// local
function xaAirRtW1nBigPart8(): unknown {
  return [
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
    ]
  ];
}

/** Wave 1 numeric routines rt_w1n_cmp_slow through rt_b_fx_sub (part 9 of 14 of xa-air-rt-w1n-big-routines). */
// local
function xaAirRtW1nBigPart9(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1n_cmp_sb",
      [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("sa"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("call-void"),
        "rt_w1n_sb_charge",
        [
          sym("+"),
          [
            sym("shr"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6n]], 16n],
            6n
          ],
          1n
        ]
      ],
      [
        sym("if"),
        [sym(">="), sym("sa"), 0n],
        [sym("tailcall"), "rt_big_cmp_abs", sym("a"), sym("b")],
        [sym("tailcall"), "rt_big_cmp_abs", sym("b"), sym("a")]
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
              [sym("tailcall"), "rt_w1n_cmp_sb", sym("a"), sym("b"), sym("sa")]
            ],
            [
              sym("if"),
              [sym(">="), sym("sa"), 0n],
              [sym("tailcall"), "rt_big_cmp_abs", sym("a"), sym("b")],
              [sym("tailcall"), "rt_big_cmp_abs", sym("b"), sym("a")]
            ]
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
    ]
  ];
}

/** Wave 1 numeric routines rt_b_fx_mul through rt_w1n_fmt_bad (part 10 of 14 of xa-air-rt-w1n-big-routines). */
// local
function xaAirRtW1nBigPart10(): unknown {
  return [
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
      "rt_w1n_i100_str_init_get",
      [[sym("w"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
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
                [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_w1n_i100_strs"]], [sym("*"), sym("w"), 3n]],
                2n
              ]
            ]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("tbl"), sym("i64"), [sym("call"), "rt_str_cache_ensure"]]],
            [
              sym("if"),
              [sym("=="), sym("tbl"), 0n],
              [sym("tailcall"), "rt_w1n_fmt_u64", [sym("shr"), sym("w"), 3n], 0n]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), [sym("+"), sym("tbl"), [sym("*"), sym("w"), 3n]], 2n]]]
          ]
        ]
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
                sym("impl"),
                [
                  sym("wasm32"),
                  [
                    sym("let"),
                    [[sym("tbl"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w1n_i100_strs"]]]],
                    [sym("ret"), [sym("i64->val"), [sym("or"), [sym("+"), sym("tbl"), [sym("*"), sym("w"), 3n]], 2n]]]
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
                    [sym("if"), [sym("=="), sym("tbl"), 0n], [sym("tailcall"), "rt_w1n_i100_str_init_get", sym("w")]],
                    [sym("ret"), [sym("i64->val"), [sym("or"), [sym("+"), sym("tbl"), [sym("*"), sym("w"), 3n]], 2n]]]
                  ]
                ]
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
    ]
  ];
}

/** Wave 1 numeric routines rt_w1n_fmt_u64 through rt_w1n_fmt_big_stack (part 11 of 14 of xa-air-rt-w1n-big-routines). */
// local
function xaAirRtW1nBigPart11(): unknown {
  return [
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
      "rt_w1n_fmt_big_sb",
      [[sym("n"), sym("val")], [sym("nl"), sym("i64")], [sym("sign"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("call-void"),
        "rt_w1n_sb_charge",
        [sym("+"), [sym("*"), sym("nl"), sym("nl")], [sym("+"), sym("nl"), 1n]]
      ],
      [
        sym("if"),
        [sym("<="), sym("nl"), 32n],
        [sym("tailcall"), "rt_w1n_fmt_big_stack", sym("n"), sym("nl"), sym("sign")],
        [sym("tailcall"), "rt_w1n_fmt_big_quad", sym("n"), sym("nl"), sym("sign")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_fmt_big",
      [[sym("n"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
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
          [sym("tailcall"), "rt_w1n_fmt_big_sb", sym("n"), sym("nl"), sym("sign")]
        ],
        [
          sym("if"),
          [sym("<="), sym("nl"), 2n],
          [
            sym("let"),
            [
              [
                sym("u"),
                sym("i64"),
                [
                  sym("or"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("obj"), 24n]],
                  [
                    sym("if"),
                    [sym("=="), sym("nl"), 2n],
                    [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("obj"), 28n]], 32n],
                    0n
                  ]
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("u"), 0n], [sym("ret"), [sym("data"), "rt_d_zero_str"]]],
            [sym("tailcall"), "rt_w1n_fmt_u64", sym("u"), [sym("select"), [sym("<"), sym("sign"), 0n], 1n, 0n]]
          ]
        ],
        [
          sym("if"),
          [sym("u>="), sym("nl"), 256n],
          [sym("tailcall"), "rt_w1n_fmt_big_dc", sym("n"), sym("nl"), sym("sign")]
        ],
        [
          sym("if"),
          [sym("<="), sym("nl"), 32n],
          [sym("tailcall"), "rt_w1n_fmt_big_stack", sym("n"), sym("nl"), sym("sign")]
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
        ],
        [sym("tailcall"), "rt_w1n_fmt_big_quad", sym("n"), sym("nl"), sym("sign")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_fmt_big_quad",
      [[sym("n"), sym("val")], [sym("nl"), sym("i64")], [sym("sign"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("wb"), sym("i64"), [sym("shl"), sym("nl"), 2n]],
          [sym("maxd"), sym("i64"), [sym("+"), [sym("*"), sym("nl"), 10n], 16n]],
          [sym("ws"), sym("val"), [sym("call"), "rt_str_alloc", [sym("+"), sym("wb"), sym("maxd")]]],
          [sym("wsp"), sym("i64"), [sym("+"), [sym("val->i64"), sym("ws")], 14n]]
        ],
        [
          sym("call-void"),
          "rt_w1n_copy8",
          sym("wsp"),
          [sym("+"), [sym("val->i64"), sym("n")], 18n],
          sym("wb")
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
                sym("nl"),
                sym("sign"),
                [sym("i64->ptr"), sym("wsp")],
                [sym("i64->ptr"), [sym("+"), sym("wsp"), sym("wb")]],
                sym("maxd")
              ]
            ]
          ],
          [sym("if"), [sym("<"), sym("wp"), 0n], [sym("ret"), [sym("data"), "rt_d_zero_str"]]],
          [
            sym("let*"),
            [
              [sym("out_len"), sym("i64"), [sym("-"), sym("maxd"), sym("wp")]],
              [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("out_len")]]
            ],
            [
              sym("call-void"),
              "rt_w1n_copy8",
              [sym("+"), [sym("val->i64"), sym("out")], 14n],
              [sym("+"), [sym("+"), [sym("val->i64"), sym("ws")], 14n], [sym("+"), sym("wb"), sym("wp")]],
              sym("out_len")
            ],
            [sym("ret"), sym("out")]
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
          [sym("work"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1024n]]],
          [sym("buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 2576n]]],
          [sym("cap"), sym("i64"), [sym("+"), [sym("*"), sym("nl"), 10n], 16n]]
        ],
        [
          sym("call-void"),
          "rt_w1n_copy8",
          sym("work"),
          [sym("+"), [sym("val->i64"), sym("n")], 18n],
          [sym("shl"), sym("nl"), 2n]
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
                sym("nl"),
                sym("sign"),
                [sym("i64->ptr"), sym("work")],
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
              sym("call-void"),
              "rt_w1n_copy8",
              [sym("+"), [sym("val->i64"), sym("out")], 14n],
              [sym("+"), sym("buf"), sym("wp")],
              sym("len")
            ],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ]
  ];
}

/** Wave 1 numeric routines rt_w1n_fmt_big_digits through rt_b_int (part 12 of 15 of xa-air-rt-w1n-big-routines). */
// local
function xaAirRtW1nBigPart12(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1n_fmt_big_digits",
      [
        [sym("nl"), sym("i64")],
        [sym("sign"), sym("i64")],
        [sym("work"), sym("ptr")],
        [sym("digits"), sym("ptr")],
        [sym("maxd"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("cur_n"), sym("i64"), sym("nl")],
          [sym("wp"), sym("i64"), sym("maxd")],
          [sym("m1e9"), sym("i64"), 4835703278458517n],
          [sym("m25"), sym("i64"), 2951479051793528259n]
        ],
        [
          sym("while"),
          [
            sym("and"),
            [sym(">"), sym("cur_n"), 0n],
            [sym("=="), [sym("loadx"), sym("i32"), sym("work"), [sym("-"), sym("cur_n"), 1n], 4n, 0n], 0n]
          ],
          [sym("set!"), sym("cur_n"), [sym("-"), sym("cur_n"), 1n]]
        ],
        [sym("if"), [sym("<="), sym("cur_n"), 0n], [sym("ret"), -1n]],
        [
          sym("while"),
          [sym(">"), sym("cur_n"), 0n],
          [
            sym("if"),
            [sym("<"), sym("wp"), 10n],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), -1n]]
          ],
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
              [
                sym("and"),
                [sym(">"), sym("cur_n"), 0n],
                [sym("=="), [sym("loadx"), sym("i32"), sym("work"), [sym("-"), sym("cur_n"), 1n], 4n, 0n], 0n]
              ],
              [sym("set!"), sym("cur_n"), [sym("-"), sym("cur_n"), 1n]]
            ],
            [
              sym("let"),
              [[sym("k"), sym("i64"), 0n]],
              [
                sym("while"),
                [
                  sym("or"),
                  [sym("and"), [sym(">"), sym("cur_n"), 0n], [sym("<"), sym("k"), 4n]],
                  [sym("u>="), sym("rem"), 10n]
                ],
                [
                  sym("let*"),
                  [
                    [sym("q"), sym("i64"), [sym("shr"), [sym("umulh"), [sym("shr"), sym("rem"), 2n], sym("m25")], 2n]],
                    [sym("r"), sym("i64"), [sym("-"), sym("rem"), [sym("*"), sym("q"), 100n]]],
                    [sym("d0"), sym("i64"), [sym("shr"), [sym("*"), sym("r"), 205n], 11n]]
                  ],
                  [sym("set!"), sym("rem"), sym("q")],
                  [sym("set!"), sym("wp"), [sym("-"), sym("wp"), 2n]],
                  [
                    sym("store"),
                    sym("i16"),
                    sym("digits"),
                    sym("wp"),
                    [
                      sym("trunc"),
                      sym("i16"),
                      [
                        sym("or"),
                        [sym("+"), sym("d0"), 48n],
                        [sym("shl"), [sym("+"), [sym("-"), sym("r"), [sym("*"), sym("d0"), 10n]], 48n], 8n]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym(">"), sym("cur_n"), 0n], [sym(">"), sym("rem"), 0n]],
                [
                  sym("progn"),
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
        ],
        [
          sym("if"),
          [sym("<"), sym("sign"), 0n],
          [
            sym("progn"),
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
            [sym("sublen"), sym("i64"), [sym("-"), sym("n"), sym("i")]]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
              [
                sym("u>"),
                [
                  sym("-"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]],
                  48n
                ],
                9n
              ]
            ],
            [sym("ret"), [sym("i64->val"), 0n]]
          ],
          [
            sym("let"),
            [[sym("tmp"), sym("val"), [sym("call"), "rt_str_alloc", sym("sublen")]]],
            [
              sym("call-void"),
              "rt_w1n_copy8",
              [sym("+"), [sym("-"), [sym("val->i64"), sym("tmp")], 2n], 16n],
              [sym("+"), sym("buf"), sym("i")],
              sym("sublen")
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("tailcall"), "rt_w1n_s2n_sb", sym("tmp"), 0n, sym("sublen"), sym("neg")]
            ],
            [sym("tailcall"), "rt_w1n_s2n_big", sym("tmp"), 0n, sym("sublen"), sym("neg")]
          ]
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
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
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
                [sym("neg"), sym("i64"), [sym("and"), [sym("shr"), sym("fast"), 1n], 1n]]
              ],
              [
                sym("if"),
                [sym(">"), [sym("-"), sym("slen"), sym("i")], 67108864n],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
              ],
              [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("tailcall"), "rt_w1n_s2n_sb", sym("s"), sym("i"), sym("slen"), sym("neg")]
              ],
              [sym("tailcall"), "rt_w1n_s2n_big", sym("s"), sym("i"), sym("slen"), sym("neg")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_s2n_sb",
      [
        [sym("s"), sym("val")],
        [sym("i_in"), sym("i64")],
        [sym("slen"), sym("i64")],
        [sym("neg"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("i"), sym("i64"), sym("i_in")], [sym("acc"), sym("val"), [sym("i64->val"), 0n]]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("slen")],
          [sym("call-void"), "rt_w1n_sb_charge", 2n],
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
                sym("let"),
                [
                  [sym("k"), sym("i64"), [sym("-"), sym("i"), sym("start")]],
                  [sym("power"), sym("i64"), 1n],
                  [true, sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("<"), true, sym("k")],
                  [sym("set!"), sym("power"), [sym("*"), sym("power"), 10n]],
                  [sym("set!"), true, [sym("+"), true, 1n]]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("scaled"),
                      sym("val"),
                      [sym("call"), "rt_mul2", sym("acc"), [sym("i64->val"), [sym("shl"), sym("power"), 3n]]]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("acc"),
                    [
                      sym("if"),
                      [sym("!="), sym("chunk"), 0n],
                      [sym("call"), "rt_add2", sym("scaled"), [sym("i64->val"), [sym("shl"), sym("chunk"), 3n]]],
                      sym("scaled")
                    ]
                  ]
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
    ],
    [
      sym("routine"),
      "rt_w1n_s2n_big",
      [
        [sym("s"), sym("val")],
        [sym("i0_in"), sym("i64")],
        [sym("slen"), sym("i64")],
        [sym("neg"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("sp0"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n]]
          ],
          [sym("i0"), sym("i64"), sym("i0_in")],
          [sym("e"), sym("i64"), sym("i0_in")]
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
              sym("let"),
              [
                [
                  sym("lim"),
                  sym("i64"),
                  [sym("select"), [sym("=="), sym("d"), 20n], [sym("-"), sym("e"), 1n], sym("e")]
                ],
                [sym("p"), sym("i64"), sym("i0")],
                [sym("u"), sym("i64"), 0n]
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
                      [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp0"), sym("p")]], 48n]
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
            sym("if"),
            [sym("and"), [sym("u>="), sym("d"), 4000n], [sym("!="), [sym("tc-load"), sym("sandbox")], 2n]],
            [sym("tailcall"), "rt_w1n_s2n_dc", sym("s"), sym("i0"), sym("e"), sym("neg")]
          ],
          [sym("tailcall"), "rt_w1n_s2n_big_loop", sym("s"), sym("i0"), sym("e"), sym("neg")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_s2n_big_loop",
      [[sym("s"), sym("val")], [sym("i0"), sym("i64")], [sym("e"), sym("i64")], [sym("neg"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [
            sym("np"),
            sym("i64"),
            [sym("+"), [sym("shr"), [sym("*"), [sym("-"), sym("e"), sym("i0")], 1701n], 15n], 3n]
          ],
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
            sym("_w"),
            sym("i64"),
            [
              sym("call"),
              "rt_w1n_s2n_chunk",
              [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n],
              sym("i0"),
              sym("e"),
              [sym("+"), [sym("val->i64"), sym("out")], 18n]
            ]
          ]
        ],
        [sym("tailcall"), "rt_big_norm", sym("out")]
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
          [
            sym("and"),
            [sym("=="), sym("tg"), 5n],
            [
              sym("=="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              216n
            ]
          ],
          [sym("tailcall"), "rt_b_f64_to_int", sym("x")]
        ],
        [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_int"], sym("w")],
        [sym("ret"), [null]]
      ]
    ]
  ];
}

/** Wave 1 numeric routines rt_w1n_copy8 through rt_w1n_mul_kara_top (part 13 of 15 of xa-air-rt-w1n-big-routines). */
// local
function xaAirRtW1nBigPart13(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1n_copy8",
      [[sym("dst"), sym("i64")], [sym("src"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
          [sym("i"), sym("i64"), 0n],
          [sym("n8"), sym("i64"), [sym("and"), sym("n"), -8n]]
        ],
        [
          sym("while"),
          [sym("u<"), sym("i"), sym("n8")],
          [sym("store"), sym("i64"), sym("dp"), sym("i"), [sym("load"), sym("i64"), sym("sp"), sym("i")]],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
        ],
        [
          sym("while"),
          [sym("u<"), sym("i"), sym("n")],
          [sym("store"), sym("i8"), sym("dp"), sym("i"), [sym("load"), sym("i8"), sym("sp"), sym("i")]],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_u32_shl",
      [[sym("dst"), sym("i64")], [sym("src"), sym("i64")], [sym("n"), sym("i64")], [sym("s"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), sym("s"), 0n],
        [
          sym("progn"),
          [sym("call-void"), "rt_w1n_copy8", sym("dst"), sym("src"), [sym("shl"), sym("n"), 2n]],
          [sym("ret"), 0n]
        ]
      ],
      [
        sym("let"),
        [
          [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
          [sym("rs"), sym("i64"), [sym("-"), 32n, sym("s")]],
          [sym("i"), sym("i64"), 0n],
          [sym("carry"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("u<"), sym("i"), sym("n")],
          [
            sym("let"),
            [
              [
                sym("w"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("sp"), sym("i"), 4n, 0n]]
              ]
            ],
            [
              sym("storex"),
              sym("i32"),
              sym("dp"),
              sym("i"),
              4n,
              0n,
              [sym("trunc"), sym("i32"), [sym("or"), [sym("shl"), sym("w"), sym("s")], sym("carry")]]
            ],
            [sym("set!"), sym("carry"), [sym("shr"), sym("w"), sym("rs")]],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), sym("carry")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_u64_addsub",
      [
        [sym("dst"), sym("i64")],
        [sym("a"), sym("i64")],
        [sym("na_in"), sym("i64")],
        [sym("b"), sym("i64")],
        [sym("nb"), sym("i64")],
        [sym("op"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("a")]],
          [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("b")]],
          [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
          [sym("na"), sym("i64"), sym("na_in")],
          [sym("sm"), sym("i64"), [sym("sar"), sym("op"), 63n]],
          [sym("carry"), sym("i64"), [sym("and"), sym("op"), 1n]],
          [
            sym("k"),
            sym("i64"),
            [sym("select"), [sym("u<"), sym("nb"), sym("na_in")], sym("nb"), sym("na_in")]
          ],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("u<"), sym("i"), sym("k")],
          [
            sym("let*"),
            [
              [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("ap"), sym("i"), 8n, 0n]],
              [
                sym("y"),
                sym("i64"),
                [sym("xor"), [sym("loadx"), sym("i64"), sym("bp"), sym("i"), 8n, 0n], sym("sm")]
              ],
              [sym("s1"), sym("i64"), [sym("+"), sym("x"), sym("y")]]
            ],
            [sym("storex"), sym("i64"), sym("dp"), sym("i"), 8n, 0n, [sym("+"), sym("s1"), sym("carry")]],
            [
              sym("set!"),
              sym("carry"),
              [
                sym("or"),
                [sym("select"), [sym("u<"), sym("s1"), sym("x")], 1n, 0n],
                [sym("and"), [sym("select"), [sym("=="), sym("s1"), -1n], 1n, 0n], sym("carry")]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [
          sym("while"),
          [sym("u<"), sym("i"), sym("na")],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("dst"), sym("a")],
              [sym("=="), sym("carry"), [sym("and"), sym("sm"), 1n]]
            ],
            [sym("break")]
          ],
          [
            sym("let*"),
            [
              [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("ap"), sym("i"), 8n, 0n]],
              [sym("s1"), sym("i64"), [sym("+"), sym("x"), sym("sm")]]
            ],
            [sym("storex"), sym("i64"), sym("dp"), sym("i"), 8n, 0n, [sym("+"), sym("s1"), sym("carry")]],
            [
              sym("set!"),
              sym("carry"),
              [
                sym("or"),
                [sym("select"), [sym("u<"), sym("s1"), sym("x")], 1n, 0n],
                [sym("and"), [sym("select"), [sym("=="), sym("s1"), -1n], 1n, 0n], sym("carry")]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("=="), sym("sm"), 0n], [sym("!="), sym("carry"), 0n]],
          [
            sym("progn"),
            [sym("storex"), sym("i64"), sym("dp"), sym("na"), 8n, 0n, sym("carry")],
            [sym("ret"), [sym("+"), sym("na"), 1n]]
          ]
        ],
        [
          sym("while"),
          [
            sym("and"),
            [sym(">"), sym("na"), 0n],
            [sym("=="), [sym("loadx"), sym("i64"), sym("dp"), [sym("-"), sym("na"), 1n], 8n, 0n], 0n]
          ],
          [sym("set!"), sym("na"), [sym("-"), sym("na"), 1n]]
        ],
        [sym("ret"), sym("na")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_u64_cmp",
      [
        [sym("a"), sym("i64")],
        [sym("na_in"), sym("i64")],
        [sym("b"), sym("i64")],
        [sym("nb_in"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("a")]],
          [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("b")]],
          [sym("na"), sym("i64"), sym("na_in")]
        ],
        [sym("if"), [sym("u<"), sym("na"), sym("nb_in")], [sym("ret"), -1n]],
        [sym("if"), [sym("u>"), sym("na"), sym("nb_in")], [sym("ret"), 1n]],
        [
          sym("while"),
          [sym(">"), sym("na"), 0n],
          [sym("set!"), sym("na"), [sym("-"), sym("na"), 1n]],
          [
            sym("let"),
            [
              [sym("va"), sym("i64"), [sym("loadx"), sym("i64"), sym("ap"), sym("na"), 8n, 0n]],
              [sym("vb"), sym("i64"), [sym("loadx"), sym("i64"), sym("bp"), sym("na"), 8n, 0n]]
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
    ],
    [
      sym("routine"),
      "rt_w1n_u64_shl",
      [[sym("dst"), sym("i64")], [sym("src"), sym("i64")], [sym("n"), sym("i64")], [sym("s"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), sym("s"), 0n],
        [
          sym("progn"),
          [sym("call-void"), "rt_w1n_copy8", sym("dst"), sym("src"), [sym("shl"), sym("n"), 3n]],
          [sym("ret"), sym("n")]
        ]
      ],
      [
        sym("let"),
        [
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
          [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
          [sym("rs"), sym("i64"), [sym("-"), 64n, sym("s")]],
          [sym("i"), sym("i64"), 0n],
          [sym("carry"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("u<"), sym("i"), sym("n")],
          [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("loadx"), sym("i64"), sym("sp"), sym("i"), 8n, 0n]]],
            [
              sym("storex"),
              sym("i64"),
              sym("dp"),
              sym("i"),
              8n,
              0n,
              [sym("or"), [sym("shl"), sym("w"), sym("s")], sym("carry")]
            ],
            [sym("set!"), sym("carry"), [sym("shr"), sym("w"), sym("rs")]],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("carry"), 0n],
          [
            sym("progn"),
            [sym("storex"), sym("i64"), sym("dp"), sym("n"), 8n, 0n, sym("carry")],
            [sym("ret"), [sym("+"), sym("n"), 1n]]
          ]
        ],
        [sym("ret"), sym("n")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_u64_sb_mul",
      [
        [sym("out"), sym("i64")],
        [sym("a"), sym("i64")],
        [sym("na"), sym("i64")],
        [sym("b"), sym("i64")],
        [sym("nb"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("out")]],
          [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("a")]],
          [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("b")]],
          [sym("tot"), sym("i64"), [sym("+"), sym("na"), sym("nb")]],
          [sym("z"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("u<"), sym("z"), sym("tot")],
          [sym("storex"), sym("i64"), sym("op"), sym("z"), 8n, 0n, 0n],
          [sym("set!"), sym("z"), [sym("+"), sym("z"), 1n]]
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
                [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("ap"), sym("i"), 8n, 0n]],
                [sym("row"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("out"), [sym("shl"), sym("i"), 3n]]]],
                [sym("j"), sym("i64"), 0n],
                [sym("carry"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("u<"), sym("j"), sym("nb")],
                [
                  sym("let*"),
                  [
                    [sym("y"), sym("i64"), [sym("loadx"), sym("i64"), sym("bp"), sym("j"), 8n, 0n]],
                    [sym("pl"), sym("i64"), [sym("*"), sym("x"), sym("y")]],
                    [sym("ph"), sym("i64"), [sym("umulh"), sym("x"), sym("y")]],
                    [sym("cur"), sym("i64"), [sym("loadx"), sym("i64"), sym("row"), sym("j"), 8n, 0n]],
                    [sym("s1"), sym("i64"), [sym("+"), sym("cur"), sym("carry")]],
                    [sym("s2"), sym("i64"), [sym("+"), sym("s1"), sym("pl")]]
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
                        [sym("select"), [sym("u<"), sym("s1"), sym("cur")], 1n, 0n],
                        [sym("select"), [sym("u<"), sym("s2"), sym("s1")], 1n, 0n]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                ]
              ],
              [sym("storex"), sym("i64"), sym("row"), sym("nb"), 8n, 0n, sym("carry")],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_kara_raw",
      [
        [sym("out"), sym("i64")],
        [sym("a_in"), sym("i64")],
        [sym("na_in"), sym("i64")],
        [sym("b_in"), sym("i64")],
        [sym("nb_in"), sym("i64")],
        [sym("scr"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("a"), sym("i64"), sym("a_in")],
          [sym("na"), sym("i64"), sym("na_in")],
          [sym("b"), sym("i64"), sym("b_in")],
          [sym("nb"), sym("i64"), sym("nb_in")],
          [sym("tot"), sym("i64"), [sym("+"), sym("na_in"), sym("nb_in")]]
        ],
        [
          sym("while"),
          [
            sym("and"),
            [sym(">"), sym("na"), 0n],
            [
              sym("=="),
              [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("a")], [sym("-"), sym("na"), 1n], 8n, 0n],
              0n
            ]
          ],
          [sym("set!"), sym("na"), [sym("-"), sym("na"), 1n]]
        ],
        [
          sym("while"),
          [
            sym("and"),
            [sym(">"), sym("nb"), 0n],
            [
              sym("=="),
              [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("b")], [sym("-"), sym("nb"), 1n], 8n, 0n],
              0n
            ]
          ],
          [sym("set!"), sym("nb"), [sym("-"), sym("nb"), 1n]]
        ],
        [
          sym("if"),
          [sym("u>"), sym("na"), sym("nb")],
          [
            sym("let"),
            [[sym("tp"), sym("i64"), sym("a")], [sym("tn"), sym("i64"), sym("na")]],
            [sym("set!"), sym("a"), sym("b")],
            [sym("set!"), sym("na"), sym("nb")],
            [sym("set!"), sym("b"), sym("tp")],
            [sym("set!"), sym("nb"), sym("tn")]
          ]
        ],
        [
          sym("let*"),
          [
            [
              sym("used"),
              sym("i64"),
              [sym("if"), [sym("<="), sym("na"), 0n], 0n, [sym("+"), sym("na"), sym("nb")]]
            ],
            [
              sym("unbal"),
              sym("i64"),
              [
                sym("select"),
                [
                  sym("and"),
                  [sym("u>="), sym("na"), 16n],
                  [sym("u>="), sym("nb"), [sym("-"), [sym("shl"), sym("na"), 1n], 1n]]
                ],
                1n,
                0n
              ]
            ],
            [sym("z"), sym("i64"), [sym("select"), [sym("!="), sym("unbal"), 0n], 0n, sym("used")]]
          ],
          [
            sym("while"),
            [sym("u<"), sym("z"), sym("tot")],
            [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("out")], sym("z"), 8n, 0n, 0n],
            [sym("set!"), sym("z"), [sym("+"), sym("z"), 1n]]
          ],
          [sym("if"), [sym("<="), sym("used"), 0n], [sym("ret")]],
          [
            sym("if"),
            [sym("u<"), sym("na"), 16n],
            [sym("tailcall"), "rt_w1n_u64_sb_mul", sym("out"), sym("a"), sym("na"), sym("b"), sym("nb")]
          ],
          [
            sym("if"),
            [sym("!="), sym("unbal"), 0n],
            [
              sym("let"),
              [[sym("pos"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("u<"), sym("pos"), sym("nb")],
                [
                  sym("let*"),
                  [
                    [sym("rem"), sym("i64"), [sym("-"), sym("nb"), sym("pos")]],
                    [sym("cl"), sym("i64"), [sym("select"), [sym("u<"), sym("na"), sym("rem")], sym("na"), sym("rem")]],
                    [sym("pn"), sym("i64"), [sym("+"), sym("na"), sym("cl")]]
                  ],
                  [
                    sym("call-void"),
                    "rt_w1n_kara_raw",
                    sym("scr"),
                    sym("a"),
                    sym("na"),
                    [sym("+"), sym("b"), [sym("shl"), sym("pos"), 3n]],
                    sym("cl"),
                    [sym("+"), sym("scr"), [sym("shl"), sym("pn"), 3n]]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("_u"),
                        sym("i64"),
                        [
                          sym("call"),
                          "rt_w1n_u64_addsub",
                          [sym("+"), sym("out"), [sym("shl"), sym("pos"), 3n]],
                          [sym("+"), sym("out"), [sym("shl"), sym("pos"), 3n]],
                          sym("pn"),
                          sym("scr"),
                          sym("pn"),
                          0n
                        ]
                      ]
                    ],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), sym("na")]]
                  ]
                ]
              ],
              [sym("ret")]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("m"), sym("i64"), [sym("shr"), [sym("+"), sym("nb"), 1n], 1n]],
              [sym("mb"), sym("i64"), [sym("shl"), sym("m"), 3n]],
              [sym("sb"), sym("i64"), [sym("+"), sym("scr"), [sym("+"), sym("mb"), 8n]]],
              [sym("p1"), sym("i64"), [sym("+"), sym("sb"), [sym("+"), sym("mb"), 8n]]]
            ],
            [
              sym("call-void"),
              "rt_w1n_kara_raw",
              sym("out"),
              sym("a"),
              sym("m"),
              sym("b"),
              sym("m"),
              sym("scr")
            ],
            [
              sym("call-void"),
              "rt_w1n_kara_raw",
              [sym("+"), sym("out"), [sym("shl"), sym("mb"), 1n]],
              [sym("+"), sym("a"), sym("mb")],
              [sym("-"), sym("na"), sym("m")],
              [sym("+"), sym("b"), sym("mb")],
              [sym("-"), sym("nb"), sym("m")],
              sym("scr")
            ],
            [
              sym("let*"),
              [
                [
                  sym("san"),
                  sym("i64"),
                  [
                    sym("call"),
                    "rt_w1n_u64_addsub",
                    sym("scr"),
                    sym("a"),
                    sym("m"),
                    [sym("+"), sym("a"), sym("mb")],
                    [sym("-"), sym("na"), sym("m")],
                    0n
                  ]
                ],
                [
                  sym("sbn"),
                  sym("i64"),
                  [
                    sym("call"),
                    "rt_w1n_u64_addsub",
                    sym("sb"),
                    sym("b"),
                    sym("m"),
                    [sym("+"), sym("b"), sym("mb")],
                    [sym("-"), sym("nb"), sym("m")],
                    0n
                  ]
                ]
              ],
              [
                sym("call-void"),
                "rt_w1n_kara_raw",
                sym("p1"),
                sym("scr"),
                sym("san"),
                sym("sb"),
                sym("sbn"),
                [sym("+"), sym("p1"), [sym("shl"), [sym("+"), sym("m"), 1n], 4n]]
              ],
              [
                sym("let*"),
                [
                  [
                    sym("p1a"),
                    sym("i64"),
                    [
                      sym("call"),
                      "rt_w1n_u64_addsub",
                      sym("p1"),
                      sym("p1"),
                      [sym("+"), sym("san"), sym("sbn")],
                      sym("out"),
                      [sym("shl"), sym("m"), 1n],
                      -1n
                    ]
                  ],
                  [
                    sym("p1b"),
                    sym("i64"),
                    [
                      sym("call"),
                      "rt_w1n_u64_addsub",
                      sym("p1"),
                      sym("p1"),
                      sym("p1a"),
                      [sym("+"), sym("out"), [sym("shl"), sym("mb"), 1n]],
                      [sym("-"), sym("used"), [sym("shl"), sym("m"), 1n]],
                      -1n
                    ]
                  ],
                  [
                    sym("_u"),
                    sym("i64"),
                    [
                      sym("call"),
                      "rt_w1n_u64_addsub",
                      [sym("+"), sym("out"), sym("mb")],
                      [sym("+"), sym("out"), sym("mb")],
                      [sym("-"), sym("used"), sym("m")],
                      sym("p1"),
                      sym("p1b"),
                      0n
                    ]
                  ]
                ],
                [sym("ret")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_mul_kara_top",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 6n]]],
          [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 6n]]],
          [sym("wa"), sym("i64"), [sym("shr"), [sym("+"), [sym("load"), sym("i64"), sym("oa"), 16n], 1n], 1n]],
          [sym("wb"), sym("i64"), [sym("shr"), [sym("+"), [sym("load"), sym("i64"), sym("ob"), 16n], 1n], 1n]],
          [sym("mn"), sym("i64"), [sym("select"), [sym("u<"), sym("wa"), sym("wb")], sym("wa"), sym("wb")]],
          [sym("mx"), sym("i64"), [sym("-"), [sym("+"), sym("wa"), sym("wb")], sym("mn")]],
          [
            sym("scr_w"),
            sym("i64"),
            [
              sym("if"),
              [sym("u>="), sym("mx"), [sym("-"), [sym("shl"), sym("mn"), 1n], 1n]],
              [sym("+"), [sym("*"), sym("mn"), 7n], 256n],
              [sym("+"), [sym("*"), sym("mx"), 5n], 256n]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("u>"), sym("scr_w"), 67108860n],
          [sym("tailcall"), "rt_w1n_mul_big64", sym("a"), sym("b")]
        ],
        [
          sym("let*"),
          [
            [
              sym("out"),
              sym("val"),
              [
                sym("call"),
                "rt_w1n_alloc_big_raw",
                [sym("shl"), [sym("+"), sym("wa"), sym("wb")], 1n],
                [sym("*"), [sym("load"), sym("i64"), sym("oa"), 8n], [sym("load"), sym("i64"), sym("ob"), 8n]]
              ]
            ],
            [
              sym("scr_v"),
              sym("val"),
              [sym("call"), "rt_w1n_alloc_big_raw", [sym("shl"), sym("scr_w"), 1n], 1n]
            ]
          ],
          [
            sym("call-void"),
            "rt_w1n_kara_raw",
            [sym("+"), [sym("val->i64"), sym("out")], 18n],
            [sym("+"), [sym("val->i64"), sym("a")], 18n],
            sym("wa"),
            [sym("+"), [sym("val->i64"), sym("b")], 18n],
            sym("wb"),
            [sym("+"), [sym("val->i64"), sym("scr_v")], 18n]
          ],
          [sym("tailcall"), "rt_big_norm", sym("out")]
        ]
      ]
    ]
  ];
}

/** Wave 1 numeric routines rt_w1n_s2n_chunk through rt_w1n_fmt_big_dc (part 14 of 15 of xa-air-rt-w1n-big-routines). */
// local
function xaAirRtW1nBigPart14(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1n_s2n_chunk",
      [
        [sym("sp_i"), sym("i64")],
        [sym("i0"), sym("i64")],
        [sym("e"), sym("i64")],
        [sym("dst_i"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("sp_i")]],
          [sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("dst_i")]],
          [sym("d"), sym("i64"), [sym("-"), sym("e"), sym("i0")]],
          [sym("cur_p"), sym("i64"), 0n],
          [sym("i"), sym("i64"), sym("i0")],
          [sym("r"), sym("i64"), [sym("urem"), sym("d"), 18n]],
          [sym("k"), sym("i64"), [sym("select"), [sym("=="), sym("r"), 0n], 18n, sym("r")]]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("e")],
          [
            sym("let"),
            [[sym("cend"), sym("i64"), [sym("+"), sym("i"), sym("k")]], [sym("chunk"), sym("i64"), 0n]],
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
              [[sym("j"), sym("i64"), 0n], [sym("carry"), sym("i64"), sym("chunk")]],
              [
                sym("while"),
                [sym("u<"), sym("j"), sym("cur_p")],
                [
                  sym("let*"),
                  [
                    [sym("x"), sym("i64"), [sym("loadx"), sym("i64"), sym("lp"), sym("j"), 8n, 0n]],
                    [sym("pl"), sym("i64"), [sym("*"), sym("x"), 1000000000000000000n]],
                    [sym("ph"), sym("i64"), [sym("umulh"), sym("x"), 1000000000000000000n]],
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
        [sym("ret"), sym("cur_p")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_pow10_tbl",
      [
        [sym("meta"), sym("i64")],
        [sym("p_in"), sym("i64")],
        [sym("scr_hi"), sym("i64")],
        [sym("lim"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("pcur"), sym("i64"), sym("p_in")],
          [sym("plen"), sym("i64"), 1n],
          [sym("span"), sym("i64"), 18n],
          [sym("top"), sym("i64"), -1n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pcur")], 0n, 1000000000000000000n],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("if"),
            [sym(">="), sym("span"), 1152n],
            [
              sym("let"),
              [
                [
                  sym("mp"),
                  sym("ptr"),
                  [sym("i64->ptr"), [sym("+"), sym("meta"), [sym("shl"), [sym("+"), sym("top"), 1n], 5n]]]
                ]
              ],
              [sym("set!"), sym("top"), [sym("+"), sym("top"), 1n]],
              [sym("store"), sym("i64"), sym("mp"), 0n, sym("pcur")],
              [sym("store"), sym("i64"), sym("mp"), 8n, sym("plen")],
              [sym("store"), sym("i64"), sym("mp"), 24n, sym("span")],
              [
                sym("if"),
                [sym(">"), sym("lim"), 0n],
                [sym("if"), [sym("u>="), [sym("shl"), sym("span"), 1n], sym("lim")], [sym("break")]],
                [
                  sym("if"),
                  [sym(">"), [sym("-"), [sym("shl"), sym("plen"), 1n], 1n], [sym("-"), 0n, sym("lim")]],
                  [sym("break")]
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [
              [sym("cp"), sym("i64"), [sym("+"), sym("pcur"), [sym("shl"), sym("plen"), 3n]]],
              [sym("sqn"), sym("i64"), [sym("shl"), sym("plen"), 1n]]
            ],
            [
              sym("call-void"),
              "rt_w1n_kara_raw",
              sym("cp"),
              sym("pcur"),
              sym("plen"),
              sym("pcur"),
              sym("plen"),
              sym("scr_hi")
            ],
            [
              sym("if"),
              [
                sym("=="),
                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("cp")], [sym("-"), sym("sqn"), 1n], 8n, 0n],
                0n
              ],
              [sym("set!"), sym("sqn"), [sym("-"), sym("sqn"), 1n]]
            ],
            [
              sym("if"),
              [sym("and"), [sym("<"), sym("lim"), 0n], [sym(">"), sym("sqn"), [sym("-"), 0n, sym("lim")]]],
              [sym("break")]
            ],
            [sym("set!"), sym("pcur"), sym("cp")],
            [sym("set!"), sym("plen"), sym("sqn")],
            [sym("set!"), sym("span"), [sym("shl"), sym("span"), 1n]]
          ]
        ],
        [sym("ret"), sym("top")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_s2n_rec",
      [
        [sym("lo"), sym("i64")],
        [sym("hi"), sym("i64")],
        [sym("lvl"), sym("i64")],
        [sym("ctx"), sym("i64")],
        [sym("out"), sym("i64")],
        [sym("scr"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("<="), [sym("-"), sym("hi"), sym("lo")], 1152n],
        [
          sym("tailcall"),
          "rt_w1n_s2n_chunk",
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0n],
          sym("lo"),
          sym("hi"),
          sym("out")
        ]
      ],
      [
        sym("let*"),
        [
          [
            sym("mp"),
            sym("ptr"),
            [
              sym("i64->ptr"),
              [
                sym("+"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 8n],
                [sym("shl"), sym("lvl"), 5n]
              ]
            ]
          ],
          [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 0n]],
          [sym("pl"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 8n]],
          [sym("span"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 24n]]
        ],
        [
          sym("if"),
          [sym("<="), [sym("-"), sym("hi"), sym("lo")], sym("span")],
          [
            sym("tailcall"),
            "rt_w1n_s2n_rec",
            sym("lo"),
            sym("hi"),
            [sym("-"), sym("lvl"), 1n],
            sym("ctx"),
            sym("out"),
            sym("scr")
          ]
        ],
        [
          sym("let*"),
          [
            [sym("mid"), sym("i64"), [sym("-"), sym("hi"), sym("span")]],
            [sym("sb"), sym("i64"), [sym("shl"), [sym("+"), sym("pl"), 4n], 3n]],
            [sym("lb"), sym("i64"), [sym("+"), sym("scr"), sym("sb")]],
            [sym("ns"), sym("i64"), [sym("+"), sym("lb"), sym("sb")]],
            [
              sym("hn"),
              sym("i64"),
              [
                sym("call"),
                "rt_w1n_s2n_rec",
                sym("lo"),
                sym("mid"),
                [sym("-"), sym("lvl"), 1n],
                sym("ctx"),
                sym("scr"),
                sym("ns")
              ]
            ],
            [
              sym("ln"),
              sym("i64"),
              [
                sym("call"),
                "rt_w1n_s2n_rec",
                sym("mid"),
                sym("hi"),
                [sym("-"), sym("lvl"), 1n],
                sym("ctx"),
                sym("lb"),
                sym("ns")
              ]
            ]
          ],
          [
            sym("call-void"),
            "rt_w1n_kara_raw",
            sym("out"),
            sym("scr"),
            sym("hn"),
            sym("p"),
            sym("pl"),
            sym("ns")
          ],
          [
            sym("tailcall"),
            "rt_w1n_u64_addsub",
            sym("out"),
            sym("out"),
            [sym("+"), sym("hn"), sym("pl")],
            sym("lb"),
            sym("ln"),
            0n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_s2n_dc",
      [[sym("s"), sym("val")], [sym("i0"), sym("i64")], [sym("e"), sym("i64")], [sym("neg"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("d"), sym("i64"), [sym("-"), sym("e"), sym("i0")]],
          [sym("nw"), sym("i64"), [sym("+"), [sym("shr"), [sym("*"), sym("d"), 1701n], 15n], 4n]]
        ],
        [
          sym("if"),
          [sym("u>"), sym("nw"), 4473700n],
          [sym("tailcall"), "rt_w1n_s2n_big_loop", sym("s"), sym("i0"), sym("e"), sym("neg")]
        ],
        [
          sym("let*"),
          [
            [
              sym("out"),
              sym("val"),
              [
                sym("call"),
                "rt_w1n_alloc_big_raw",
                [sym("shl"), sym("nw"), 1n],
                [sym("select"), [sym("!="), sym("neg"), 0n], -1n, 1n]
              ]
            ],
            [
              sym("ws"),
              sym("val"),
              [
                sym("call"),
                "rt_w1n_alloc_big_raw",
                [sym("shl"), [sym("+"), [sym("*"), sym("nw"), 15n], 2048n], 1n],
                1n
              ]
            ],
            [sym("meta"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 768n]]],
            [sym("ctx"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
            [sym("ws_p"), sym("i64"), [sym("+"), [sym("val->i64"), sym("ws")], 18n]],
            [
              sym("scr_hi"),
              sym("i64"),
              [sym("+"), sym("ws_p"), [sym("shl"), [sym("+"), [sym("shl"), sym("nw"), 1n], 128n], 3n]]
            ]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("ctx")],
            0n,
            [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 8n, sym("meta")],
          [
            sym("let*"),
            [
              [
                sym("top"),
                sym("i64"),
                [sym("call"), "rt_w1n_pow10_tbl", sym("meta"), sym("ws_p"), sym("scr_hi"), sym("d")]
              ],
              [
                sym("w"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_w1n_s2n_rec",
                  sym("i0"),
                  sym("e"),
                  sym("top"),
                  sym("ctx"),
                  [sym("+"), [sym("val->i64"), sym("out")], 18n],
                  sym("scr_hi")
                ]
              ]
            ],
            [sym("if"), [sym("<="), sym("w"), 0n], [sym("ret"), [sym("i64->val"), 0n]]],
            [
              sym("let"),
              [
                [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 18n]]],
                [sym("z"), sym("i64"), sym("w")]
              ],
              [
                sym("while"),
                [sym("u<"), sym("z"), sym("nw")],
                [sym("storex"), sym("i64"), sym("op"), sym("z"), 8n, 0n, 0n],
                [sym("set!"), sym("z"), [sym("+"), sym("z"), 1n]]
              ]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("out")], 6n]],
              16n,
              [sym("shl"), sym("w"), 1n]
            ],
            [sym("tailcall"), "rt_big_norm", sym("out")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_u64_inv_norm",
      [
        [sym("out"), sym("i64")],
        [sym("dn_end"), sym("i64")],
        [sym("k"), sym("i64")],
        [sym("scr"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), sym("k"), 1n],
        [
          sym("let*"),
          [
            [
              sym("d0"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("dn_end"), 8n]], 0n]
            ],
            [sym("rem"), sym("i64"), [sym("xor"), sym("d0"), -1n]],
            [sym("q"), sym("i64"), 0n],
            [sym("st"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("st"), 64n],
            [
              sym("let"),
              [[sym("hi"), sym("i64"), [sym("shr"), sym("rem"), 63n]]],
              [sym("set!"), sym("rem"), [sym("or"), [sym("shl"), sym("rem"), 1n], 1n]],
              [sym("set!"), sym("q"), [sym("shl"), sym("q"), 1n]],
              [
                sym("if"),
                [sym("or"), [sym("!="), sym("hi"), 0n], [sym("u>="), sym("rem"), sym("d0")]],
                [
                  sym("progn"),
                  [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("d0")]],
                  [sym("set!"), sym("q"), [sym("or"), sym("q"), 1n]]
                ]
              ],
              [sym("set!"), sym("st"), [sym("+"), sym("st"), 1n]]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out")], 0n, sym("q")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out")], 8n, 1n],
          [sym("ret")]
        ]
      ],
      [
        sym("let*"),
        [
          [
            sym("h"),
            sym("i64"),
            [sym("select"), [sym("=="), sym("k"), 2n], 1n, [sym("+"), [sym("shr"), sym("k"), 1n], 1n]]
          ],
          [sym("p"), sym("i64"), [sym("+"), sym("scr"), [sym("shl"), [sym("+"), sym("h"), 1n], 3n]]],
          [
            sym("pr"),
            sym("i64"),
            [sym("+"), sym("p"), [sym("shl"), [sym("+"), [sym("+"), sym("k"), sym("h")], 1n], 3n]]
          ],
          [
            sym("nscr"),
            sym("i64"),
            [sym("+"), sym("pr"), [sym("shl"), [sym("+"), [sym("+"), sym("k"), sym("h")], 2n], 3n]]
          ]
        ],
        [sym("call-void"), "rt_w1n_u64_inv_norm", sym("scr"), sym("dn_end"), sym("h"), sym("nscr")],
        [
          sym("call-void"),
          "rt_w1n_kara_raw",
          sym("p"),
          [sym("-"), sym("dn_end"), [sym("shl"), sym("k"), 3n]],
          sym("k"),
          sym("scr"),
          [sym("+"), sym("h"), 1n],
          sym("nscr")
        ],
        [
          sym("let"),
          [
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
            [sym("kh"), sym("i64"), [sym("+"), sym("k"), sym("h")]],
            [sym("i"), sym("i64"), 0n],
            [sym("borrow"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("u<"), sym("i"), sym("kh")],
            [
              sym("let"),
              [[sym("y"), sym("i64"), [sym("loadx"), sym("i64"), sym("pp"), sym("i"), 8n, 0n]]],
              [
                sym("storex"),
                sym("i64"),
                sym("pp"),
                sym("i"),
                8n,
                0n,
                [sym("-"), [sym("-"), 0n, sym("y")], sym("borrow")]
              ],
              [
                sym("set!"),
                sym("borrow"),
                [sym("select"), [sym("!="), [sym("or"), sym("y"), sym("borrow")], 0n], 1n, 0n]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [
            sym("storex"),
            sym("i64"),
            sym("pp"),
            sym("kh"),
            8n,
            0n,
            [sym("-"), [sym("-"), 2n, [sym("loadx"), sym("i64"), sym("pp"), sym("kh"), 8n, 0n]], sym("borrow")]
          ]
        ],
        [
          sym("call-void"),
          "rt_w1n_kara_raw",
          sym("pr"),
          sym("scr"),
          [sym("+"), sym("h"), 1n],
          [sym("+"), sym("p"), [sym("shl"), sym("h"), 3n]],
          [sym("+"), sym("k"), 1n],
          sym("nscr")
        ],
        [
          sym("call-void"),
          "rt_w1n_copy8",
          sym("out"),
          [sym("+"), sym("pr"), [sym("shl"), sym("h"), 3n]],
          [sym("shl"), [sym("+"), sym("k"), 1n], 3n]
        ]
      ]
    ]
  ];
}

/** Wave 1 numeric routines rt_w1n_emit_z through rt_w1n_fmt_big_dc (part 15 of 15 of xa-air-rt-w1n-big-routines). */
// local
function xaAirRtW1nBigPart15(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1n_emit_z",
      [[sym("ctx"), sym("i64")], [sym("cnt"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("ctx")]],
          [sym("wp"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 16n]],
          [
            sym("dp"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("load"), sym("i64"), sym("cp"), 8n], sym("wp")]]
          ],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("u<"), sym("i"), sym("cnt")],
          [sym("store"), sym("i8"), sym("dp"), sym("i"), [sym("trunc"), sym("i8"), 48n]],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("store"), sym("i64"), sym("cp"), 16n, [sym("+"), sym("wp"), sym("cnt")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_fmt_dc_rec",
      [
        [sym("x"), sym("i64")],
        [sym("nx"), sym("i64")],
        [sym("lvl"), sym("i64")],
        [sym("pad"), sym("i64")],
        [sym("ctx"), sym("i64")],
        [sym("scr"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("<="), sym("nx"), 0n],
        [
          sym("tailcall"),
          "rt_w1n_emit_z",
          sym("ctx"),
          [
            sym("if"),
            [sym("=="), sym("pad"), 0n],
            0n,
            [
              sym("if"),
              [sym("<"), sym("lvl"), 0n],
              1152n,
              [
                sym("shl"),
                [
                  sym("load"),
                  sym("i64"),
                  [
                    sym("i64->ptr"),
                    [
                      sym("+"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0n],
                      [sym("shl"), sym("lvl"), 5n]
                    ]
                  ],
                  24n
                ],
                1n
              ]
            ]
          ]
        ]
      ],
      [
        sym("if"),
        [sym("<"), sym("lvl"), 0n],
        [
          sym("progn"),
          [sym("call-void"), "rt_w1n_copy8", sym("scr"), sym("x"), [sym("shl"), sym("nx"), 3n]],
          [
            sym("let*"),
            [
              [
                sym("start"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_w1n_fmt_big_digits",
                  [sym("shl"), sym("nx"), 1n],
                  1n,
                  [sym("i64->ptr"), sym("scr")],
                  [sym("i64->ptr"), [sym("+"), sym("scr"), 512n]],
                  1184n
                ]
              ],
              [
                sym("dlen"),
                sym("i64"),
                [sym("select"), [sym("<"), sym("start"), 0n], 0n, [sym("-"), 1184n, sym("start")]]
              ]
            ],
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("pad"), 0n], [sym("<"), sym("dlen"), 1152n]],
              [sym("call-void"), "rt_w1n_emit_z", sym("ctx"), [sym("-"), 1152n, sym("dlen")]]
            ],
            [
              sym("let"),
              [[sym("wp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 16n]]],
              [
                sym("call-void"),
                "rt_w1n_copy8",
                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 8n], sym("wp")],
                [sym("+"), [sym("+"), sym("scr"), 512n], sym("start")],
                sym("dlen")
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 16n, [sym("+"), sym("wp"), sym("dlen")]],
              [sym("ret")]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [
            sym("mp_i"),
            sym("i64"),
            [
              sym("+"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0n],
              [sym("shl"), sym("lvl"), 5n]
            ]
          ],
          [sym("d"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mp_i")], 0n]],
          [sym("k"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mp_i")], 8n]]
        ],
        [
          sym("if"),
          [sym("<"), [sym("call"), "rt_w1n_u64_cmp", sym("x"), sym("nx"), sym("d"), sym("k")], 0n],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("!="), sym("pad"), 0n],
              [
                sym("call-void"),
                "rt_w1n_emit_z",
                sym("ctx"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mp_i")], 24n]
              ]
            ],
            [
              sym("tailcall"),
              "rt_w1n_fmt_dc_rec",
              sym("x"),
              sym("nx"),
              [sym("-"), sym("lvl"), 1n],
              sym("pad"),
              sym("ctx"),
              sym("scr")
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("r_buf"), sym("i64"), [sym("+"), sym("scr"), [sym("shl"), [sym("+"), sym("k"), 2n], 3n]]],
            [sym("tmp"), sym("i64"), [sym("+"), sym("r_buf"), [sym("shl"), [sym("+"), sym("k"), 2n], 3n]]],
            [
              sym("kscr"),
              sym("i64"),
              [sym("+"), sym("tmp"), [sym("shl"), [sym("+"), [sym("shl"), sym("k"), 1n], 4n], 3n]]
            ],
            [
              sym("xnn"),
              sym("i64"),
              [
                sym("call"),
                "rt_w1n_u64_shl",
                sym("tmp"),
                sym("x"),
                sym("nx"),
                [
                  sym("clz"),
                  [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("d")], [sym("-"), sym("k"), 1n], 8n, 0n]
                ]
              ]
            ],
            [sym("qn"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym(">"), sym("xnn"), sym("k")],
            [
              sym("let"),
              [[sym("xhin"), sym("i64"), [sym("-"), sym("xnn"), sym("k")]]],
              [
                sym("call-void"),
                "rt_w1n_kara_raw",
                sym("kscr"),
                [sym("+"), sym("tmp"), [sym("shl"), sym("k"), 3n]],
                sym("xhin"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mp_i")], 16n],
                [sym("+"), sym("k"), 1n],
                [sym("+"), sym("kscr"), [sym("shl"), [sym("+"), sym("xhin"), [sym("+"), sym("k"), 1n]], 3n]]
              ],
              [sym("set!"), sym("qn"), [sym("+"), sym("xhin"), 1n]],
              [
                sym("call-void"),
                "rt_w1n_copy8",
                sym("scr"),
                [sym("+"), sym("kscr"), [sym("shl"), sym("k"), 3n]],
                [sym("shl"), sym("qn"), 3n]
              ],
              [
                sym("while"),
                [
                  sym("and"),
                  [sym(">"), sym("qn"), 0n],
                  [
                    sym("=="),
                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("scr")], [sym("-"), sym("qn"), 1n], 8n, 0n],
                    0n
                  ]
                ],
                [sym("set!"), sym("qn"), [sym("-"), sym("qn"), 1n]]
              ]
            ]
          ],
          [
            sym("call-void"),
            "rt_w1n_kara_raw",
            sym("tmp"),
            sym("scr"),
            sym("qn"),
            sym("d"),
            sym("k"),
            sym("kscr")
          ],
          [
            sym("let"),
            [
              [
                sym("rn"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_w1n_u64_addsub",
                  sym("r_buf"),
                  sym("x"),
                  sym("nx"),
                  sym("tmp"),
                  [sym("+"), sym("qn"), sym("k")],
                  -1n
                ]
              ]
            ],
            [
              sym("while"),
              [sym(">="), [sym("call"), "rt_w1n_u64_cmp", sym("r_buf"), sym("rn"), sym("d"), sym("k")], 0n],
              [
                sym("set!"),
                sym("rn"),
                [sym("call"), "rt_w1n_u64_addsub", sym("r_buf"), sym("r_buf"), sym("rn"), sym("d"), sym("k"), -1n]
              ],
              [
                sym("set!"),
                sym("qn"),
                [sym("call"), "rt_w1n_u64_addsub", sym("scr"), sym("scr"), sym("qn"), sym("scr"), 0n, 1n]
              ]
            ],
            [
              sym("call-void"),
              "rt_w1n_fmt_dc_rec",
              sym("scr"),
              sym("qn"),
              [sym("-"), sym("lvl"), 1n],
              sym("pad"),
              sym("ctx"),
              sym("tmp")
            ],
            [
              sym("tailcall"),
              "rt_w1n_fmt_dc_rec",
              sym("r_buf"),
              sym("rn"),
              [sym("-"), sym("lvl"), 1n],
              1n,
              sym("ctx"),
              sym("tmp")
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1n_fmt_big_dc",
      [[sym("n"), sym("val")], [sym("nl"), sym("i64")], [sym("sign"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("nw"), sym("i64"), [sym("shr"), [sym("+"), sym("nl"), 1n], 1n]]],
        [
          sym("if"),
          [sym("u>"), sym("nw"), 3195500n],
          [sym("tailcall"), "rt_w1n_fmt_big_quad", sym("n"), sym("nl"), sym("sign")]
        ],
        [
          sym("let*"),
          [
            [
              sym("ws"),
              sym("val"),
              [
                sym("call"),
                "rt_w1n_alloc_big_raw",
                [sym("shl"), [sym("+"), [sym("*"), sym("nw"), 21n], 2048n], 1n],
                1n
              ]
            ],
            [sym("meta"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 768n]]],
            [sym("ctx"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 24n]]],
            [sym("xp"), sym("i64"), [sym("+"), [sym("val->i64"), sym("n")], 18n]],
            [sym("ws_p"), sym("i64"), [sym("+"), [sym("val->i64"), sym("ws")], 18n]],
            [sym("out_off"), sym("i64"), [sym("shl"), [sym("+"), [sym("*"), sym("nw"), 18n], 1024n], 3n]],
            [
              sym("scr_hi"),
              sym("i64"),
              [sym("+"), sym("ws_p"), [sym("shl"), [sym("+"), [sym("*"), sym("nw"), 5n], 512n], 3n]]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0n, sym("meta")],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("ctx")],
            8n,
            [sym("+"), sym("ws_p"), sym("out_off")]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("ctx")],
            16n,
            [sym("select"), [sym("<"), sym("sign"), 0n], 1n, 0n]
          ],
          [
            sym("if"),
            [sym("<"), sym("sign"), 0n],
            [
              sym("store"),
              sym("i8"),
              [sym("i64->ptr"), [sym("+"), sym("ws_p"), sym("out_off")]],
              0n,
              [sym("trunc"), sym("i8"), 45n]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("top"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_w1n_pow10_tbl",
                  sym("meta"),
                  sym("ws_p"),
                  sym("scr_hi"),
                  [sym("-"), 0n, sym("nw")]
                ]
              ],
              [
                sym("inv_p"),
                sym("i64"),
                [sym("+"), sym("ws_p"), [sym("shl"), [sym("+"), [sym("*"), sym("nw"), 3n], 128n], 3n]]
              ],
              [sym("j"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<="), sym("j"), sym("top")],
              [
                sym("let*"),
                [
                  [sym("mp_i"), sym("i64"), [sym("+"), sym("meta"), [sym("shl"), sym("j"), 5n]]],
                  [sym("pcur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mp_i")], 0n]],
                  [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mp_i")], 8n]],
                  [
                    sym("_dn"),
                    sym("i64"),
                    [
                      sym("call"),
                      "rt_w1n_u64_shl",
                      sym("scr_hi"),
                      sym("pcur"),
                      sym("plen"),
                      [
                        sym("clz"),
                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("pcur")], [sym("-"), sym("plen"), 1n], 8n, 0n]
                      ]
                    ]
                  ]
                ],
                [
                  sym("call-void"),
                  "rt_w1n_u64_inv_norm",
                  sym("inv_p"),
                  [sym("+"), sym("scr_hi"), [sym("shl"), sym("plen"), 3n]],
                  sym("plen"),
                  [sym("+"), sym("scr_hi"), [sym("shl"), [sym("+"), sym("plen"), 2n], 3n]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mp_i")], 16n, sym("inv_p")],
                [sym("set!"), sym("inv_p"), [sym("+"), sym("inv_p"), [sym("shl"), [sym("+"), sym("plen"), 1n], 3n]]],
                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
              ]
            ],
            [
              sym("call-void"),
              "rt_w1n_fmt_dc_rec",
              sym("xp"),
              sym("nw"),
              sym("top"),
              0n,
              sym("ctx"),
              sym("scr_hi")
            ]
          ],
          [
            sym("let*"),
            [
              [sym("flen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 16n]],
              [sym("res"), sym("val"), [sym("call"), "rt_str_alloc", sym("flen")]]
            ],
            [
              sym("call-void"),
              "rt_w1n_copy8",
              [sym("+"), [sym("val->i64"), sym("res")], 14n],
              [sym("+"), [sym("+"), [sym("val->i64"), sym("ws")], 18n], sym("out_off")],
              sym("flen")
            ],
            [sym("ret"), sym("res")]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Exported shard aggregator for the BigInt half of xa-air-rt-w1n-routines: error/allocation helpers, generic arithmetic,
 * comparisons, unchecked fixnum primitives and number/string conversions, in their canonical runtime order.
 */
export function xaAirRtW1nBigRoutines(): unknown {
  const __th_1 = xaAirRtW1nBigPart15();
  const __th_2 = xaAppendFast(xaAirRtW1nBigPart14(), __th_1);
  const __th_3 = xaAppendFast(xaAirRtW1nBigPart13(), __th_2);
  const __th_4 = xaAppendFast(xaAirRtW1nBigPart12(), __th_3);
  const __th_5 = xaAppendFast(xaAirRtW1nBigPart11(), __th_4);
  const __th_6 = xaAppendFast(xaAirRtW1nBigPart10(), __th_5);
  const __th_7 = xaAppendFast(xaAirRtW1nBigPart9(), __th_6);
  const __th_8 = xaAppendFast(xaAirRtW1nBigPart8(), __th_7);
  const __th_9 = xaAppendFast(xaAirRtW1nBigPart7(), __th_8);
  const __th_10 = xaAppendFast(xaAirRtW1nBigPart6(), __th_9);
  const __th_11 = xaAppendFast(xaAirRtW1nBigPart5(), __th_10);
  const __th_12 = xaAppendFast(xaAirRtW1nBigPart4(), __th_11);
  const __th_13 = xaAppendFast(xaAirRtW1nBigPart3(), __th_12);
  const __th_14 = xaAppendFast(xaAirRtW1nBigPart2(), __th_13);
  return xaAppendFast(xaAirRtW1nBigPart1(), __th_14);
}


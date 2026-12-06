// [Alien pure view (ts) | 16 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/**
 * Part 1 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
 * `rt_w1d_bytes_byte_slow` .. `rt_b_bytes_u32_at` (9 routines), verbatim in template order.
 */
// local
function xaAirRtW1dBytesPart01(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_bytes_byte_slow",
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
              [sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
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
      "rt_b_bytes_byte",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 0n],
          [sym("tailcall"), "rt_w1d_bytes_byte_slow", sym("x")]
        ],
        [
          sym("let*"),
          [
            [sym("b"), sym("i64"), [sym("and"), [sym("sar"), sym("w"), 3n], 255n]],
            [sym("tbl"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_byte_strs"]]]
          ],
          [sym("ret"), [sym("i64->val"), [sym("or"), [sym("+"), sym("tbl"), [sym("*"), sym("b"), 24n]], 2n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_bytes_u32_slow",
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
              [sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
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
      "rt_b_bytes_u32",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 0n],
          [sym("tailcall"), "rt_w1d_bytes_u32_slow", sym("x")]
        ],
        [
          sym("let*"),
          [
            [sym("cur"), sym("i64"), [sym("hp-get")]],
            [sym("lim"), sym("i64"), [sym("hl-get")]],
            [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), 24n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("u<"), sym("nxt"), sym("cur")], [sym("u>"), sym("nxt"), sym("lim")]],
            [sym("tailcall"), "rt_w1d_bytes_u32_slow", sym("x")]
          ],
          [sym("hp-set"), sym("nxt")],
          [
            sym("let"),
            [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
            [sym("store"), sym("i64"), sym("pp"), 0n, 6160n],
            [sym("store"), sym("i64"), sym("pp"), 8n, 4n],
            [sym("store"), sym("i64"), sym("pp"), 16n, [sym("and"), [sym("sar"), sym("w"), 3n], 4294967295n]],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_bytes_u64_slow",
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
              [sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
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
      "rt_b_bytes_u64",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 0n],
          [sym("tailcall"), "rt_w1d_bytes_u64_slow", sym("x")]
        ],
        [
          sym("let*"),
          [
            [sym("cur"), sym("i64"), [sym("hp-get")]],
            [sym("lim"), sym("i64"), [sym("hl-get")]],
            [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), 32n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("u<"), sym("nxt"), sym("cur")], [sym("u>"), sym("nxt"), sym("lim")]],
            [sym("tailcall"), "rt_w1d_bytes_u64_slow", sym("x")]
          ],
          [sym("hp-set"), sym("nxt")],
          [
            sym("let"),
            [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
            [sym("store"), sym("i64"), sym("pp"), 0n, 8208n],
            [sym("store"), sym("i64"), sym("pp"), 8n, 8n],
            [sym("store"), sym("i64"), sym("pp"), 16n, [sym("sar"), sym("w"), 3n]],
            [sym("store"), sym("i64"), sym("pp"), 24n, 0n],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_concat",
      [[sym("lst"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_w1d_string_join_sb", sym("lst"), [sym("data"), "rt_d_empty"]]
      ],
      [sym("tailcall"), "rt_w1d_join_nosep", sym("lst")]
    ],
    [
      sym("routine"),
      "rt_b_bytes_find_non_ascii",
      [[sym("s"), sym("val")], [sym("start"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("start")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [sym("if"), [sym("!="), [sym("and"), sym("wi"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
        [
          sym("let*"),
          [
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]],
            [sym("pos"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
            [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
            [sym("mask"), sym("i64"), -9187201950435737472n]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("pos"), 0n], [sym(">"), sym("pos"), sym("n")]],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("while"),
            [sym("<"), sym("pos"), sym("n")],
            [
              sym("let"),
              [[sym("end"), sym("i64"), sym("n")]],
              [
                sym("if"),
                [sym("=="), sym("sb"), 2n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_w1d_sb_charge", 1n],
                  [
                    sym("if"),
                    [sym("u>"), [sym("-"), sym("n"), sym("pos")], 64n],
                    [sym("set!"), sym("end"), [sym("+"), sym("pos"), 64n]]
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14n]]]],
                [
                  sym("while"),
                  [sym("u>="), [sym("-"), sym("end"), sym("pos")], 32n],
                  [
                    sym("let*"),
                    [
                      [sym("q"), sym("ptr"), [sym("ptr+"), sym("p"), sym("pos")]],
                      [
                        sym("a"),
                        sym("i64"),
                        [sym("or"), [sym("load"), sym("i64"), sym("q"), 0n], [sym("load"), sym("i64"), sym("q"), 8n]]
                      ],
                      [
                        sym("b"),
                        sym("i64"),
                        [sym("or"), [sym("load"), sym("i64"), sym("q"), 16n], [sym("load"), sym("i64"), sym("q"), 24n]]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), [sym("or"), sym("a"), sym("b")], sym("mask")], 0n],
                      [sym("break")]
                    ]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 32n]]
                ],
                [
                  sym("while"),
                  [sym("u>="), [sym("-"), sym("end"), sym("pos")], 8n],
                  [
                    sym("if"),
                    [
                      sym("!="),
                      [sym("and"), [sym("load"), sym("i64"), [sym("ptr+"), sym("p"), sym("pos")], 0n], sym("mask")],
                      0n
                    ],
                    [sym("break")]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8n]]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("pos"), sym("end")],
                  [
                    sym("if"),
                    [sym("u>="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("pos")]], 128n],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
                ]
              ]
            ]
          ],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
        ]
      ]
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
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
        [
          sym("let"),
          [
            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("o"), 0n], [sym(">"), sym("o"), [sym("-"), sym("slen"), 4n]]],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("ret"),
            [
              sym("fix-word"),
              [
                sym("shl"),
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14n]
                ],
                3n
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Part 2 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
 * `rt_b_bytes_u64_at` .. `rt_b_bytes_patch_u32` (6 routines), verbatim in template order.
 */
// local
function xaAirRtW1dBytesPart02(): unknown {
  return [
    [
      sym("routine"),
      "rt_b_bytes_u64_at",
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
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
        [
          sym("let"),
          [
            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("o"), 0n], [sym(">"), sym("o"), [sym("-"), sym("slen"), 8n]]],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("let"),
            [
              [
                sym("u"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("shr"), sym("u"), 60n], 0n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("u"), 3n]]]
            ],
            [sym("tailcall"), "rt_w1d_alloc_big2", 1n, sym("u")]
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
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
        [
          sym("let"),
          [
            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("o"), 0n], [sym(">"), sym("o"), [sym("-"), sym("slen"), 8n]]],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("let*"),
            [
              [
                sym("v"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14n]
              ],
              [sym("sv"), sym("i64"), [sym("shl"), sym("v"), 3n]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("sar"), sym("sv"), 3n], sym("v")],
              [sym("ret"), [sym("fix-word"), sym("sv")]]
            ],
            [sym("tailcall"), "rt_w1d_i64_to_val", sym("v")]
          ]
        ]
      ]
    ],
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
            [sym("wv"), sym("i64"), [sym("val->i64"), sym("val_v")]],
            [
              sym("uv"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("wv"), 7n], 0n],
                [sym("sar"), sym("wv"), 3n],
                [sym("call"), "rt_w1d_val_to_low_u64", sym("val_v")]
              ]
            ],
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("slen")]],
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
    ],
    [
      sym("routine"),
      "rt_w1d_bytes_patch_copy_long",
      [
        [sym("cur"), sym("i64")],
        [sym("ws"), sym("i64")],
        [sym("slen"), sym("i64")],
        [sym("o"), sym("i64")],
        [sym("uv"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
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
      [
        [sym("cur"), sym("i64")],
        [sym("ws"), sym("i64")],
        [sym("slen"), sym("i64")],
        [sym("o"), sym("i64")],
        [sym("uv"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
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
              [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 8n]],
              [sym("set!"), sym("sp"), [sym("ptr+"), sym("sp"), 8n]],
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]],
          [sym("wv"), sym("i64"), [sym("val->i64"), sym("val_v")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
        [
          sym("let"),
          [
            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("o"), 0n], [sym(">"), sym("o"), [sym("-"), sym("slen"), 4n]]],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wv"), 7n], 0n],
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
            ],
            [
              sym("tailcall"),
              "rt_w1d_bytes_patch_u32_slow",
              [sym("i64->val"), sym("ws")],
              sym("o"),
              [sym("i64->val"), sym("wv")]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("totb"), sym("i64"), [sym("and"), [sym("+"), sym("slen"), 24n], -8n]],
              [sym("cur"), sym("i64"), [sym("hp-get")]],
              [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), sym("totb")]]
            ],
            [
              sym("if"),
              [sym("or"), [sym("u<"), sym("nxt"), sym("cur")], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
              [
                sym("tailcall"),
                "rt_w1d_bytes_patch_u32_slow",
                [sym("i64->val"), sym("ws")],
                sym("o"),
                [sym("i64->val"), sym("wv")]
              ]
            ],
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
              [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 16n]],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("slen")],
              [sym("store"), sym("i8"), sym("pp"), [sym("+"), 16n, sym("slen")], [sym("trunc"), sym("i8"), 0n]]
            ],
            [
              sym("if"),
              [sym("u>"), sym("slen"), 64n],
              [
                sym("tailcall"),
                "rt_w1d_bytes_patch_copy_long",
                sym("cur"),
                sym("ws"),
                sym("slen"),
                sym("o"),
                [sym("sar"), sym("wv"), 3n]
              ]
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
    ]
  ];
}

/**
 * Fixnum word loads and integer appends: little-endian u16/u56 and big-endian u16/u32 string loads, and the
 * low 2, 4, 7 or 8 bytes of an exact integer appended to a strbuf with strbuf-push-byte! ownership semantics.
 */
// local
function xaAirRtW1dBytesWord(): unknown {
  return [
    [
      sym("routine"),
      "rt_b_bytes_u16_at",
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
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
        [
          sym("let"),
          [
            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("o"), 0n], [sym(">"), sym("o"), [sym("-"), sym("slen"), 2n]]],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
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
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_u56_at",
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
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
        [
          sym("let"),
          [
            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("o"), 0n], [sym(">"), sym("o"), [sym("-"), sym("slen"), 7n]]],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("ret"),
            [
              sym("fix-word"),
              [
                sym("shl"),
                [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 13n], 8n],
                3n
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_u16be_at",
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
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
        [
          sym("let"),
          [
            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("o"), 0n], [sym(">"), sym("o"), [sym("-"), sym("slen"), 2n]]],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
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
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_u32be_at",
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
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
        [
          sym("let"),
          [
            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("o"), 0n], [sym(">"), sym("o"), [sym("-"), sym("slen"), 4n]]],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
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
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_word_commit",
      [[sym("out"), sym("val")], [sym("v"), sym("i64")], [sym("k"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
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
      [
        [sym("sb"), sym("val")],
        [sym("x"), sym("val")],
        [sym("k"), sym("i64")],
        [sym("unique"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("v"), sym("i64"), [sym("call"), "rt_w1d_val_to_low_u64", sym("x")]]],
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wx"), sym("i64"), [sym("val->i64"), sym("x")]],
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("sb")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wx"), 7n], 0n],
            [sym("!="), [sym("and"), sym("ws"), 7n], 5n],
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
          ],
          [sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), sym("k"), 1n]
        ],
        [
          sym("let"),
          [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("ws")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5n], 248n], 208n],
            [sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), sym("k"), 1n]
          ],
          [
            sym("let"),
            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3n]]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("u>"), [sym("+"), sym("n"), sym("k")], [sym("load"), sym("i64"), sym("p"), 11n]],
                [sym("=="), [sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0n]
              ],
              [sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), sym("k"), 1n]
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
    [
      sym("routine"),
      "rt_b_strbuf_push_u16",
      [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), 2n, 0n]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_push_u16",
      [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1d_strbuf_push_word_fbip", sym("sb"), sym("x"), 2n]
    ],
    [
      sym("routine"),
      "rt_b_strbuf_push_u32",
      [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), 4n, 0n]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_push_u32",
      [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1d_strbuf_push_word_fbip", sym("sb"), sym("x"), 4n]
    ],
    [
      sym("routine"),
      "rt_b_strbuf_push_u56",
      [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), 7n, 0n]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_push_u56",
      [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1d_strbuf_push_word_fbip", sym("sb"), sym("x"), 7n]
    ],
    [
      sym("routine"),
      "rt_b_strbuf_push_u64",
      [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), 8n, 0n]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_push_u64",
      [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1d_strbuf_push_word_fbip", sym("sb"), sym("x"), 8n]
    ]
  ];
}

/**
 * Part 3 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
 * `rt_w1d_find_byte_words` .. `rt_w1d_find_byte_short` (2 routines), verbatim in template order.
 */
// local
function xaAirRtW1dBytesPart03(): unknown {
  return [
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
      "rt_w1d_find_byte_short",
      [
        [sym("sp"), sym("ptr")],
        [sym("p1"), sym("i64")],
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
                sym("if"),
                [sym("!="), sym("m0"), 0n],
                [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("p1"), [sym("ctz"), sym("m0")]], 3n]]]
              ],
              [
                sym("let"),
                [
                  [sym("pos"), sym("i64"), [sym("+"), sym("p1"), 16n]],
                  [sym("cap"), sym("i64"), [sym("+"), sym("p1"), 144n]]
                ],
                [sym("if"), [sym(">"), sym("cap"), sym("slen")], [sym("set!"), sym("cap"), sym("slen")]],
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
                [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("pos"), sym("slen"), sym("target")]
              ]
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
                sym("if"),
                [sym("!="), [sym("vred"), sym("min"), sym("e0")], 0n],
                [
                  sym("ret"),
                  [sym("fix-word"), [sym("shl"), [sym("+"), sym("p1"), [sym("ctz"), [sym("vmask"), sym("e0")]]], 3n]]
                ]
              ],
              [
                sym("let"),
                [[sym("p2"), sym("i64"), [sym("+"), sym("p1"), 16n]]],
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
                      sym("if"),
                      [sym("!="), [sym("vred"), sym("min"), sym("e1")], 0n],
                      [
                        sym("ret"),
                        [sym("fix-word"), [sym("shl"), [sym("+"), sym("p2"), [sym("ctz"), [sym("vmask"), sym("e1")]]], 3n]]
                      ]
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
            sym("if"),
            [sym(">"), [sym("+"), sym("p1"), 8n], sym("slen")],
            [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p1"), sym("slen"), sym("target")]
          ],
          [
            sym("let*"),
            [
              [sym("ones"), sym("i64"), 72340172838076673n],
              [sym("pat"), sym("i64"), [sym("*"), sym("target"), sym("ones")]],
              [sym("x0"), sym("i64"), [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("p1")], sym("pat")]],
              [
                sym("hz0"),
                sym("i64"),
                [
                  sym("and"),
                  [sym("and"), [sym("-"), sym("x0"), sym("ones")], [sym("xor"), sym("x0"), -1n]],
                  -9187201950435737472n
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
                  [sym("shl"), [sym("+"), sym("p1"), [sym("shr"), [sym("ctz"), sym("hz0")], 3n]], 3n]
                ]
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
      ]
    ]
  ];
}

/**
 * Part 4 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
 * `rt_b_bytes_find_byte` .. `rt_b_bytes_skip_ws` (2 routines), verbatim in template order.
 */
// local
function xaAirRtW1dBytesPart04(): unknown {
  return [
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
            [
              sym("!="),
              [sym("and"), [sym("or"), [sym("+"), sym("ws"), 6n], [sym("or"), sym("wstart"), sym("wb")]], 7n],
              0n
            ],
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
          ],
          [
            sym("tailcall"),
            "rt_w1d_bytes_find_byte_full",
            [sym("i64->val"), sym("ws")],
            [sym("i64->val"), sym("wstart")],
            [sym("i64->val"), sym("wb")]
          ]
        ],
        [
          sym("let"),
          [
            [sym("pos"), sym("i64"), [sym("sar"), sym("wstart"), 3n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]]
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
            sym("let"),
            [
              [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14n]]],
              [sym("target"), sym("i64"), [sym("and"), [sym("sar"), sym("wb"), 3n], 255n]]
            ],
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
                        sym("vt"),
                        [sym("vec"), sym("i8"), 16n],
                        [sym("vbcast"), [sym("vec"), sym("i8"), 16n], sym("target")]
                      ],
                      [
                        sym("m0"),
                        sym("i64"),
                        [
                          sym("vmask"),
                          [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos")], sym("vt")]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("m0"), 0n],
                      [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m0")]], 3n]]]
                    ],
                    [
                      sym("let"),
                      [
                        [sym("p"), sym("i64"), [sym("+"), sym("pos"), 16n]],
                        [sym("cap"), sym("i64"), [sym("+"), sym("pos"), 144n]]
                      ],
                      [sym("if"), [sym(">"), sym("cap"), sym("slen")], [sym("set!"), sym("cap"), sym("slen")]],
                      [
                        sym("while"),
                        [sym("<="), [sym("+"), sym("p"), 32n], sym("cap")],
                        [
                          sym("let"),
                          [
                            [
                              sym("v0"),
                              [sym("vec"), sym("i8"), 16n],
                              [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("p")], sym("vt")]
                            ],
                            [
                              sym("v1"),
                              [sym("vec"), sym("i8"), 16n],
                              [
                                sym("veq"),
                                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), [sym("+"), sym("p"), 16n]],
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
                                [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("p"), [sym("ctz"), sym("ma")]], 3n]]],
                                [
                                  sym("ret"),
                                  [
                                    sym("fix-word"),
                                    [sym("shl"), [sym("+"), [sym("+"), sym("p"), 16n], [sym("ctz"), [sym("vmask"), sym("v1")]]], 3n]
                                  ]
                                ]
                              ]
                            ]
                          ]
                        ],
                        [sym("set!"), sym("p"), [sym("+"), sym("p"), 32n]]
                      ],
                      [
                        sym("if"),
                        [sym("<="), [sym("+"), sym("p"), 16n], sym("cap")],
                        [
                          sym("let"),
                          [
                            [
                              sym("m1"),
                              sym("i64"),
                              [
                                sym("vmask"),
                                [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("p")], sym("vt")]
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("!="), sym("m1"), 0n],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("p"), [sym("ctz"), sym("m1")]], 3n]]]
                          ],
                          [sym("set!"), sym("p"), [sym("+"), sym("p"), 16n]]
                        ]
                      ],
                      [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p"), sym("slen"), sym("target")]
                    ]
                  ]
                ],
                [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("pos"), sym("slen"), sym("target")]
              ],
              [
                sym("portable"),
                [sym("tailcall"), "rt_w1d_find_byte_short", sym("sp"), sym("pos"), sym("slen"), sym("target")]
              ]
            ]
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
            [sym("!="), [sym("and"), [sym("or"), [sym("+"), sym("ws"), 6n], sym("wstart")], 7n], 0n],
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
          ],
          [
            sym("tailcall"),
            "rt_w1d_bytes_skip_ws_full",
            [sym("i64->val"), sym("ws")],
            [sym("i64->val"), sym("wstart")]
          ]
        ],
        [
          sym("let"),
          [
            [sym("pos"), sym("i64"), [sym("sar"), sym("wstart"), 3n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]]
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
            sym("let"),
            [
              [
                sym("b0"),
                sym("i64"),
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ws")], [sym("+"), sym("pos"), 14n]]
                ]
              ]
            ],
            [sym("if"), [sym("u>"), sym("b0"), 32n], [sym("ret"), [sym("i64->val"), sym("wstart")]]],
            [
              sym("if"),
              [sym("!="), sym("b0"), 32n],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("b0"), 10n],
                  [sym("and"), [sym("!="), sym("b0"), 9n], [sym("!="), sym("b0"), 13n]]
                ],
                [sym("ret"), [sym("i64->val"), sym("wstart")]]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("pos1"), sym("i64"), [sym("+"), sym("pos"), 1n]]],
            [
              sym("if"),
              [sym(">="), sym("pos1"), sym("slen")],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
            ],
            [
              sym("let"),
              [
                [
                  sym("b1"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ws")], [sym("+"), sym("pos"), 15n]]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("u>"), sym("b1"), 32n],
                [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 8n]]]
              ],
              [
                sym("if"),
                [sym("!="), sym("b1"), 32n],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("!="), sym("b1"), 10n],
                    [sym("and"), [sym("!="), sym("b1"), 9n], [sym("!="), sym("b1"), 13n]]
                  ],
                  [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 8n]]]
                ]
              ]
            ],
            [
              sym("let"),
              [[sym("pos2"), sym("i64"), [sym("+"), sym("pos"), 2n]]],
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
                          sym("if"),
                          [sym("!="), sym("m"), 0n],
                          [
                            sym("let*"),
                            [
                              [sym("p0"), sym("i64"), [sym("+"), sym("pos2"), [sym("ctz"), sym("m")]]],
                              [sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("p0")]]]
                            ],
                            [
                              sym("if"),
                              [sym("u>"), sym("b"), 32n],
                              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("p0"), 3n]]]
                            ],
                            [
                              sym("if"),
                              [
                                sym("and"),
                                [sym("!="), sym("b"), 10n],
                                [sym("and"), [sym("!="), sym("b"), 9n], [sym("!="), sym("b"), 13n]]
                              ],
                              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("p0"), 3n]]]
                            ],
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
    ]
  ];
}

/**
 * Part 5 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
 * `rt_w1d_skip_ws_rest` .. `rt_b_bytes_scan_atom` (2 routines), verbatim in template order.
 */
// local
function xaAirRtW1dBytesPart05(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_skip_ws_rest",
      [[sym("sp_i"), sym("i64")], [sym("pos"), sym("i64")], [sym("slen"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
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
                  sym("if"),
                  [sym("!="), sym("m0"), 0n],
                  [
                    sym("let*"),
                    [
                      [sym("p0"), sym("i64"), [sym("+"), sym("pos"), [sym("ctz"), sym("m0")]]],
                      [sym("b0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("p0")]]]
                    ],
                    [
                      sym("if"),
                      [sym("u>"), sym("b0"), 32n],
                      [sym("ret"), [sym("fix-word"), [sym("shl"), sym("p0"), 3n]]]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("!="), sym("b0"), 10n],
                        [sym("and"), [sym("!="), sym("b0"), 9n], [sym("!="), sym("b0"), 13n]]
                      ],
                      [sym("ret"), [sym("fix-word"), [sym("shl"), sym("p0"), 3n]]]
                    ],
                    [sym("set!"), sym("pos"), [sym("+"), sym("p0"), 1n]]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]]
                ],
                [
                  sym("if"),
                  [sym("<="), [sym("+"), sym("pos"), 16n], sym("slen")],
                  [
                    sym("let"),
                    [[sym("nonsp"), sym("i64"), 0n]],
                    [
                      sym("while"),
                      [sym("=="), 1n, 1n],
                      [
                        sym("let"),
                        [
                          [
                            sym("m"),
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
                          sym("if"),
                          [sym("=="), sym("m"), 0n],
                          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]],
                          [
                            sym("progn"),
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]]],
                            [
                              sym("let"),
                              [[sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                              [
                                sym("if"),
                                [sym("u>"), sym("b"), 32n],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
                              ],
                              [
                                sym("if"),
                                [
                                  sym("and"),
                                  [sym("!="), sym("b"), 10n],
                                  [sym("and"), [sym("!="), sym("b"), 9n], [sym("!="), sym("b"), 13n]]
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
                              ],
                              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
                              [sym("set!"), sym("nonsp"), [sym("+"), sym("nonsp"), 1n]],
                              [
                                sym("if"),
                                [
                                  sym("and"),
                                  [sym(">="), sym("nonsp"), 2n],
                                  [sym(">="), [sym("-"), sym("slen"), sym("pos")], 32n],
                                  [
                                    sym("!="),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                                    0n
                                  ]
                                ],
                                [sym("tailcall"), "rt_w1x_skip_ws_avx", sym("sp"), sym("pos"), sym("slen")]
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
                [
                  sym("if"),
                  [sym("u>"), sym("b"), 32n],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("b"), 32n],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("b"), 10n],
                      [sym("and"), [sym("!="), sym("b"), 9n], [sym("!="), sym("b"), 13n]]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
                  ]
                ]
              ],
              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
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
            [sym("!="), [sym("and"), [sym("or"), [sym("+"), sym("ws"), 6n], sym("wstart")], 7n], 0n],
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
          ],
          [
            sym("tailcall"),
            "rt_w1d_bytes_scan_atom_full",
            [sym("i64->val"), sym("ws")],
            [sym("i64->val"), sym("wstart")]
          ]
        ],
        [
          sym("let"),
          [
            [sym("pos"), sym("i64"), [sym("sar"), sym("wstart"), 3n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]]
          ],
          [
            sym("if"),
            [sym("u>="), sym("pos"), sym("slen")],
            [
              sym("if"),
              [sym("<"), sym("pos"), 0n],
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
            sym("let"),
            [
              [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("ws")]],
              [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]
            ],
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
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 14n]]]
                  ]
                ],
                0n
              ],
              [sym("ret"), [sym("i64->val"), sym("wstart")]]
            ],
            [
              sym("if"),
              [sym(">"), [sym("+"), sym("pos"), 8n], sym("slen")],
              [
                sym("progn"),
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
                [
                  sym("while"),
                  [sym("<"), sym("pos"), sym("slen")],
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
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 14n]]]
                        ]
                      ],
                      0n
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
              ]
            ],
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
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 15n]]]
                  ]
                ],
                0n
              ],
              [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 8n]]]
            ],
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
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 16n]]]
                  ]
                ],
                0n
              ],
              [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 16n]]]
            ],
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
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 17n]]]
                  ]
                ],
                0n
              ],
              [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 24n]]]
            ],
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
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 18n]]]
                  ]
                ],
                0n
              ],
              [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 32n]]]
            ],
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
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 19n]]]
                  ]
                ],
                0n
              ],
              [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 40n]]]
            ],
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
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 20n]]]
                  ]
                ],
                0n
              ],
              [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 48n]]]
            ],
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
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), [sym("+"), sym("pos"), 21n]]]
                  ]
                ],
                0n
              ],
              [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 56n]]]
            ],
            [
              sym("tailcall"),
              "rt_w1d_scan_atom_rest",
              [sym("ptr+"), sym("sp"), 14n],
              [sym("+"), sym("pos"), 8n],
              sym("slen")
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Part 6 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
 * `rt_w1d_scan_atom_rest` .. `rt_w1d_json_special` (2 routines), verbatim in template order.
 */
// local
function xaAirRtW1dBytesPart06(): unknown {
  return [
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
              [
                sym("if"),
                [sym("!="), sym("m0"), 0n],
                [
                  sym("let*"),
                  [
                    [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]],
                    [sym("idx0"), sym("i64"), [sym("+"), sym("pos"), [sym("ctz"), sym("m0")]]]
                  ],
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
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("idx0")]]
                        ]
                      ],
                      0n
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("idx0"), 3n]]]
                  ],
                  [sym("set!"), sym("m0"), [sym("and"), sym("m0"), [sym("-"), sym("m0"), 1n]]],
                  [
                    sym("while"),
                    [sym("!="), sym("m0"), 0n],
                    [
                      sym("let"),
                      [[sym("idx"), sym("i64"), [sym("+"), sym("pos"), [sym("ctz"), sym("m0")]]]],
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
                      [sym("set!"), sym("m0"), [sym("and"), sym("m0"), [sym("-"), sym("m0"), 1n]]]
                    ]
                  ]
                ]
              ],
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
                  [
                    sym("if"),
                    [sym("!="), sym("m1"), 0n],
                    [
                      sym("let*"),
                      [
                        [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]],
                        [sym("idx1"), sym("i64"), [sym("+"), sym("pos"), [sym("ctz"), sym("m1")]]]
                      ],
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
                              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("idx1")]]
                            ]
                          ],
                          0n
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("idx1"), 3n]]]
                      ],
                      [sym("set!"), sym("m1"), [sym("and"), sym("m1"), [sym("-"), sym("m1"), 1n]]],
                      [
                        sym("while"),
                        [sym("!="), sym("m1"), 0n],
                        [
                          sym("let"),
                          [[sym("idx"), sym("i64"), [sym("+"), sym("pos"), [sym("ctz"), sym("m1")]]]],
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
                          [sym("set!"), sym("m1"), [sym("and"), sym("m1"), [sym("-"), sym("m1"), 1n]]]
                        ]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]]
                ]
              ],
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
                    sym("if"),
                    [sym("!="), sym("m"), 0n],
                    [
                      sym("let"),
                      [[sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]],
                      [
                        sym("while"),
                        [sym("!="), sym("m"), 0n],
                        [
                          sym("let"),
                          [[sym("idx"), sym("i64"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]]]],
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
            sym("if"),
            [sym("<="), [sym("+"), sym("pos"), 16n], sym("slen")],
            [sym("tailcall"), "rt_w1x_scan_atom_avx", sym("sp"), sym("pos"), sym("slen")]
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
                sym("let*"),
                [
                  [sym("w"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), sym("pos")]],
                  [sym("m"), sym("i64"), [sym("or"), sym("w"), [sym("-"), sym("w"), 3255307777713450285n]]],
                  [sym("x"), sym("i64"), [sym("xor"), sym("w"), 4268070197446523707n]]
                ],
                [
                  sym("set!"),
                  sym("m"),
                  [sym("or"), sym("m"), [sym("and"), [sym("-"), sym("x"), sym("c01")], [sym("xor"), sym("x"), -1n]]]
                ],
                [sym("set!"), sym("x"), [sym("xor"), sym("w"), 6944656592455360608n]],
                [
                  sym("set!"),
                  sym("m"),
                  [
                    sym("and"),
                    [sym("or"), sym("m"), [sym("and"), [sym("-"), sym("x"), sym("c01")], [sym("xor"), sym("x"), -1n]]],
                    -9187201950435737472n
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("m"), 0n],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8n]],
                  [
                    sym("let"),
                    [[sym("idx"), sym("i64"), [sym("+"), sym("pos"), [sym("shr"), [sym("ctz"), sym("m")], 3n]]]],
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
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                ]
              ],
              0n
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
          ],
          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
        ],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_json_special",
      [[sym("sp_i"), sym("i64")], [sym("pos"), sym("i64")], [sym("lim"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("sp_i")]]],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("if"),
              [sym("<="), [sym("+"), sym("pos"), 16n], sym("lim")],
              [
                sym("let"),
                [
                  [sym("v32"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 32n]],
                  [sym("quote_v"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 34n]],
                  [sym("slash_v"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 92n]]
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
                      [
                        sym("hit"),
                        sym("i64"),
                        [
                          sym("vmask"),
                          [
                            sym("vor"),
                            [sym("vgt"), sym("v32"), sym("w")],
                            [sym("vor"), [sym("veq"), sym("w"), sym("quote_v")], [sym("veq"), sym("w"), sym("slash_v")]]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("hit"), 0n],
                      [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("hit")]], 3n]]]
                    ]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]]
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
                sym("let*"),
                [
                  [sym("w"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), sym("pos")]],
                  [sym("q"), sym("i64"), [sym("xor"), sym("w"), 2459565876494606882n]],
                  [sym("b"), sym("i64"), [sym("xor"), sym("w"), 6655295901103053916n]],
                  [sym("low"), sym("i64"), [sym("or"), sym("w"), [sym("-"), sym("w"), 2314885530818453536n]]],
                  [
                    sym("m"),
                    sym("i64"),
                    [
                      sym("or"),
                      sym("low"),
                      [
                        sym("or"),
                        [sym("and"), [sym("-"), sym("q"), 72340172838076673n], [sym("xor"), sym("q"), -1n]],
                        [sym("and"), [sym("-"), sym("b"), 72340172838076673n], [sym("xor"), sym("b"), -1n]]
                      ]
                    ]
                  ],
                  [sym("hit"), sym("i64"), [sym("and"), sym("m"), -9187201950435737472n]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("hit"), 0n],
                  [
                    sym("ret"),
                    [
                      sym("fix-word"),
                      [sym("shl"), [sym("+"), sym("pos"), [sym("shr"), [sym("ctz"), sym("hit")], 3n]], 3n]
                    ]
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
    ]
  ];
}

/**
 * Part 7 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
 * `rt_w1d_bounded_scan` .. `rt_w1d_strbuf_err` (7 routines), verbatim in template order.
 */
// local
function xaAirRtW1dBytesPart07(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_bounded_scan",
      [
        [sym("s"), sym("val")],
        [sym("start"), sym("val")],
        [sym("end"), sym("val")],
        [sym("mode"), sym("i64")],
        [sym("target"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("a"), sym("i64"), [sym("val->i64"), sym("start")]],
          [sym("b"), sym("i64"), [sym("val->i64"), sym("end")]]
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
          sym("let*"),
          [
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]],
            [sym("lo"), sym("i64"), [sym("sar"), sym("a"), 3n]],
            [sym("hi"), sym("i64"), [sym("sar"), sym("b"), 3n]]
          ],
          [sym("if"), [sym("<"), sym("hi"), 0n], [sym("set!"), sym("hi"), 0n]],
          [sym("if"), [sym(">"), sym("hi"), sym("n")], [sym("set!"), sym("hi"), sym("n")]],
          [sym("if"), [sym("<"), sym("lo"), 0n], [sym("set!"), sym("lo"), 0n]],
          [sym("if"), [sym(">"), sym("lo"), sym("hi")], [sym("set!"), sym("lo"), sym("hi")]],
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
            [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14n]]]],
            [
              sym("if"),
              [sym("=="), sym("mode"), 0n],
              [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("lo"), sym("hi"), sym("target")]
            ],
            [
              sym("if"),
              [sym("=="), sym("mode"), 1n],
              [sym("tailcall"), "rt_w1d_json_special", [sym("+"), sym("ws"), 14n], sym("lo"), sym("hi")]
            ],
            [sym("tailcall"), "rt_w1d_skip_ws_rest", [sym("+"), sym("ws"), 14n], sym("lo"), sym("hi")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_find_byte_in",
      [
        [sym("s"), sym("val")],
        [sym("start"), sym("val")],
        [sym("end"), sym("val")],
        [sym("ch"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("a"), sym("i64"), [sym("val->i64"), sym("start")]],
          [sym("b"), sym("i64"), [sym("val->i64"), sym("end")]],
          [sym("wch"), sym("i64"), [sym("val->i64"), sym("ch")]]
        ],
        [
          sym("if"),
          [
            sym("!="),
            [
              sym("and"),
              [sym("or"), [sym("or"), [sym("xor"), sym("ws"), 2n], sym("a")], [sym("or"), sym("b"), sym("wch")]],
              7n
            ],
            0n
          ],
          [
            sym("progn"),
            [sym("if"), [sym("!="), [sym("and"), sym("wch"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
              [sym("tailcall"), "rt_w1d_err_not_str_val"]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]],
            [sym("lo"), sym("i64"), [sym("sar"), sym("a"), 3n]],
            [sym("hi"), sym("i64"), [sym("sar"), sym("b"), 3n]],
            [sym("target"), sym("i64"), [sym("and"), [sym("sar"), sym("wch"), 3n], 255n]]
          ],
          [sym("if"), [sym("<"), sym("hi"), 0n], [sym("set!"), sym("hi"), 0n]],
          [sym("if"), [sym(">"), sym("hi"), sym("n")], [sym("set!"), sym("hi"), sym("n")]],
          [sym("if"), [sym("<"), sym("lo"), 0n], [sym("set!"), sym("lo"), 0n]],
          [sym("if"), [sym(">"), sym("lo"), sym("hi")], [sym("set!"), sym("lo"), sym("hi")]],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [
              sym("call-void"),
              "rt_w1d_sb_charge",
              [sym("+"), 1n, [sym("shr"), [sym("-"), sym("hi"), sym("lo")], 6n]]
            ]
          ],
          [sym("if"), [sym("=="), sym("lo"), sym("hi")], [sym("ret"), [sym("i64->val"), -8n]]],
          [
            sym("let"),
            [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14n]]]],
            [
              sym("if"),
              [sym("<"), [sym("-"), sym("hi"), sym("lo")], 16n],
              [
                sym("progn"),
                [
                  sym("while"),
                  [sym("<"), sym("lo"), sym("hi")],
                  [
                    sym("if"),
                    [
                      sym("=="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("lo")]],
                      sym("target")
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("lo"), 3n]]]
                  ],
                  [sym("set!"), sym("lo"), [sym("+"), sym("lo"), 1n]]
                ],
                [sym("ret"), [sym("i64->val"), -8n]]
              ]
            ],
            [
              sym("impl"),
              [
                sym("x86-64"),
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
                        [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("lo")], sym("vt")]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("m0"), 0n],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("lo"), [sym("ctz"), sym("m0")]], 3n]]]
                  ],
                  [sym("set!"), sym("lo"), [sym("+"), sym("lo"), 16n]],
                  [sym("if"), [sym("=="), sym("lo"), sym("hi")], [sym("ret"), [sym("i64->val"), -8n]]],
                  [
                    sym("if"),
                    [sym("<"), [sym("-"), sym("hi"), sym("lo")], 16n],
                    [
                      sym("progn"),
                      [
                        sym("while"),
                        [sym("<"), sym("lo"), sym("hi")],
                        [
                          sym("if"),
                          [
                            sym("=="),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("lo")]],
                            sym("target")
                          ],
                          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("lo"), 3n]]]
                        ],
                        [sym("set!"), sym("lo"), [sym("+"), sym("lo"), 1n]]
                      ],
                      [sym("ret"), [sym("i64->val"), -8n]]
                    ]
                  ],
                  [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("lo"), sym("hi"), sym("target")]
                ]
              ],
              [
                sym("portable"),
                [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("lo"), sym("hi"), sym("target")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_find_json_special",
      [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("end"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("a"), sym("i64"), [sym("val->i64"), sym("start")]],
          [sym("b"), sym("i64"), [sym("val->i64"), sym("end")]]
        ],
        [
          sym("if"),
          [
            sym("!="),
            [sym("and"), [sym("or"), [sym("xor"), sym("ws"), 2n], [sym("or"), sym("a"), sym("b")]], 7n],
            0n
          ],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
              [sym("tailcall"), "rt_w1d_err_not_str_val"]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]],
            [sym("lo"), sym("i64"), [sym("sar"), sym("a"), 3n]],
            [sym("hi"), sym("i64"), [sym("sar"), sym("b"), 3n]]
          ],
          [sym("if"), [sym("<"), sym("hi"), 0n], [sym("set!"), sym("hi"), 0n]],
          [sym("if"), [sym(">"), sym("hi"), sym("n")], [sym("set!"), sym("hi"), sym("n")]],
          [sym("if"), [sym("<"), sym("lo"), 0n], [sym("set!"), sym("lo"), 0n]],
          [sym("if"), [sym(">"), sym("lo"), sym("hi")], [sym("set!"), sym("lo"), sym("hi")]],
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
            sym("if"),
            [sym("=="), sym("lo"), sym("hi")],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3n]]]
          ],
          [
            sym("let"),
            [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14n]]]],
            [
              sym("if"),
              [sym("<"), [sym("-"), sym("hi"), sym("lo")], 16n],
              [
                sym("progn"),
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
            ],
            [
              sym("impl"),
              [
                sym("x86-64"),
                [
                  sym("let*"),
                  [
                    [
                      sym("w"),
                      [sym("vec"), sym("i8"), 16n],
                      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("lo")]
                    ],
                    [sym("v32"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 32n]],
                    [sym("qv"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 34n]],
                    [sym("sv"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 92n]],
                    [
                      sym("hit"),
                      sym("i64"),
                      [
                        sym("vmask"),
                        [
                          sym("vor"),
                          [sym("vgt"), sym("v32"), sym("w")],
                          [sym("vor"), [sym("veq"), sym("w"), sym("qv")], [sym("veq"), sym("w"), sym("sv")]]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("hit"), 0n],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("lo"), [sym("ctz"), sym("hit")]], 3n]]]
                  ],
                  [sym("set!"), sym("lo"), [sym("+"), sym("lo"), 16n]],
                  [
                    sym("if"),
                    [sym("=="), sym("lo"), sym("hi")],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3n]]]
                  ],
                  [
                    sym("if"),
                    [sym("<"), [sym("-"), sym("hi"), sym("lo")], 16n],
                    [
                      sym("progn"),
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
                  ],
                  [sym("tailcall"), "rt_w1d_json_special", [sym("+"), sym("ws"), 14n], sym("lo"), sym("hi")]
                ]
              ],
              [
                sym("portable"),
                [sym("tailcall"), "rt_w1d_json_special", [sym("+"), sym("ws"), 14n], sym("lo"), sym("hi")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_skip_json_ws",
      [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("end"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1d_bounded_scan", sym("s"), sym("start"), sym("end"), 2n, 0n]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_alloc",
      [[sym("cap"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("size"), sym("i64"), [sym("and"), [sym("+"), sym("cap"), 31n], -8n]],
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("size")]],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("size"), 8n], 208n]],
        [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
        [sym("store"), sym("i64"), sym("pp"), 16n, sym("cap")],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [
            sym("memset"),
            [sym("ptr+"), sym("pp"), 24n],
            [sym("trunc"), sym("i8"), 0n],
            [sym("-"), sym("size"), 24n]
          ]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_strbufp",
      [[sym("sb"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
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
    ]
  ];
}

/**
 * Part 8 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
 * `rt_b_strbuf_new` .. `rt_w1d_strbuf_copy_commit` (9 routines), verbatim in template order.
 */
// local
function xaAirRtW1dBytesPart08(): unknown {
  return [
    [
      sym("routine"),
      "rt_b_strbuf_new",
      [[sym("cap"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("cap")]],
          [sym("n"), sym("i64"), [sym("sar"), sym("w"), 3n]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("!="), [sym("and"), sym("w"), 7n], 0n], [sym("u>"), sym("n"), 268435456n]],
          [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [
          sym("let"),
          [[sym("size"), sym("i64"), [sym("if"), [sym("<"), sym("n"), 32n], 32n, sym("n")]]],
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
      [[sym("sb"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 5n],
          [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5n], 248n], 208n],
          [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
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
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("sb")], 5n]],
          [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
          [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
          [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]]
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
            sym("ret"),
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("ab"), 0n],
                [sym("=="), [sym("tc-load"), sym("arena-depth")], 0n],
                [sym("or"), [sym("=="), sym("mode"), 0n], [sym("=="), sym("mode"), 3n]],
                [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-start")]],
                [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-bump")]]
              ],
              1n,
              0n
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_room",
      [[sym("sb"), sym("val")], [sym("extra"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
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
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_reserve",
      [[sym("sb"), sym("val")], [sym("extra"), sym("i64")], [sym("unique"), sym("i64")]],
      sym("->"),
      [sym("val"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("val->i64"), [sym("call"), "rt_b_strbufp", sym("sb")]], [sym("val->i64"), [null]]],
        [sym("progn"), [sym("call"), "rt_w1d_strbuf_err", sym("sb")], [sym("ret"), [null], 0n]]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("sb")]]],
          [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3n]],
          [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 11n]],
          [sym("need"), sym("i64"), [sym("+"), sym("n"), sym("extra")]]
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
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 19n]],
              [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("sb")], 19n]],
              sym("n")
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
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
            [
              sym("store"),
              sym("i8"),
              sym("p"),
              [sym("+"), sym("n"), 19n],
              [sym("trunc"), sym("i8"), [sym("sar"), sym("w"), 3n]]
            ],
            [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), 1n]],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_strbuf_push_byte",
      [[sym("sb"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 0n]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_push_byte",
      [[sym("sb"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wb"), 7n], 0n],
          [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [
          sym("let*"),
          [
            [sym("ws"), sym("i64"), [sym("val->i64"), sym("sb")]],
            [sym("mode"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("!="), [sym("and"), sym("ws"), 7n], 5n], [sym("=="), sym("mode"), 2n]],
            [sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 1n]
          ],
          [
            sym("let"),
            [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("ws")]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5n], 248n], 208n],
              [sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 1n]
            ],
            [
              sym("let"),
              [
                [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3n]],
                [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 11n]]
              ],
              [
                sym("if"),
                [sym("u>="), sym("n"), sym("cap")],
                [sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 1n]
              ],
              [
                sym("let*"),
                [
                  [sym("obj"), sym("i64"), [sym("-"), sym("ws"), 5n]],
                  [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                  [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                  [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [
                      sym("and"),
                      [sym("u>="), sym("obj"), sym("ns")],
                      [sym("u>="), sym("obj"), sym("ab")],
                      [sym("u<"), sym("obj"), sym("ne")]
                    ],
                    [
                      sym("and"),
                      [sym("=="), sym("ab"), 0n],
                      [sym("=="), [sym("tc-load"), sym("arena-depth")], 0n],
                      [sym("or"), [sym("=="), sym("mode"), 0n], [sym("=="), sym("mode"), 3n]],
                      [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-start")]],
                      [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-bump")]]
                    ]
                  ],
                  [
                    sym("progn"),
                    [
                      sym("store"),
                      sym("i8"),
                      sym("p"),
                      [sym("+"), sym("n"), 19n],
                      [sym("trunc"), sym("i8"), [sym("sar"), sym("wb"), 3n]]
                    ],
                    [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), 1n]],
                    [sym("ret"), sym("sb")]
                  ]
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
      [
        [sym("out"), sym("val")],
        [sym("s"), sym("val")],
        [sym("lo"), sym("i64")],
        [sym("count"), sym("i64")],
        [sym("n"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("count"), 0n], [sym("ret"), sym("out")]],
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
        [
          sym("if"),
          [sym(">="), sym("count"), 16n],
          [sym("memcpy"), sym("dst"), sym("src"), sym("count")],
          [
            sym("if"),
            [sym(">="), sym("count"), 8n],
            [
              sym("progn"),
              [sym("store"), sym("i64"), sym("dst"), 0n, [sym("load"), sym("i64"), sym("src"), 0n]],
              [
                sym("store"),
                sym("i64"),
                sym("dst"),
                [sym("-"), sym("count"), 8n],
                [sym("load"), sym("i64"), sym("src"), [sym("-"), sym("count"), 8n]]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("count"), 4n],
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
              ],
              [
                sym("if"),
                [sym(">="), sym("count"), 2n],
                [
                  sym("progn"),
                  [sym("store"), sym("i16"), sym("dst"), 0n, [sym("load"), sym("i16"), sym("src"), 0n]],
                  [
                    sym("store"),
                    sym("i8"),
                    sym("dst"),
                    [sym("-"), sym("count"), 1n],
                    [sym("load"), sym("i8"), sym("src"), [sym("-"), sym("count"), 1n]]
                  ]
                ],
                [sym("store"), sym("i8"), sym("dst"), 0n, [sym("load"), sym("i8"), sym("src"), 0n]]
              ]
            ]
          ]
        ],
        [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("count")]],
        [sym("ret"), sym("out")]
      ]
    ]
  ];
}

/**
 * Part 9 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
 * `rt_w1d_strbuf_copy_span` .. `rt_fbip_strbuf_push_slice` (7 routines), verbatim in template order.
 */
// local
function xaAirRtW1dBytesPart09(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_strbuf_copy_span",
      [
        [sym("sb"), sym("val")],
        [sym("s"), sym("val")],
        [sym("lo"), sym("i64")],
        [sym("count"), sym("i64")],
        [sym("unique"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), sym("unique"), 0n],
        [
          sym("let"),
          [[sym("n"), sym("i64"), [sym("call"), "rt_w1d_strbuf_room", sym("sb"), sym("count")]]],
          [
            sym("if"),
            [sym(">="), sym("n"), 0n],
            [
              sym("tailcall"),
              "rt_w1d_strbuf_copy_commit",
              sym("sb"),
              sym("s"),
              sym("lo"),
              sym("count"),
              sym("n")
            ]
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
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
      [[sym("sb"), sym("val")], [sym("s"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1d_strbuf_push_str", sym("sb"), sym("s"), 0n]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_push_str",
      [[sym("sb"), sym("val")], [sym("s"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [
          sym("let*"),
          [
            [sym("count"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]],
            [sym("wb"), sym("i64"), [sym("val->i64"), sym("sb")]],
            [sym("mode"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("!="), [sym("and"), sym("wb"), 7n], 5n], [sym("=="), sym("mode"), 2n]],
            [sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), 0n, sym("count"), 1n]
          ],
          [
            sym("let"),
            [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("wb")]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5n], 248n], 208n],
              [sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), 0n, sym("count"), 1n]
            ],
            [sym("if"), [sym("=="), sym("count"), 0n], [sym("ret"), sym("sb")]],
            [
              sym("let"),
              [
                [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3n]],
                [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 11n]]
              ],
              [
                sym("if"),
                [sym("u>"), [sym("+"), sym("n"), sym("count")], sym("cap")],
                [sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), 0n, sym("count"), 1n]
              ],
              [
                sym("let*"),
                [
                  [sym("obj"), sym("i64"), [sym("-"), sym("wb"), 5n]],
                  [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                  [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                  [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [
                      sym("and"),
                      [sym("u>="), sym("obj"), sym("ns")],
                      [sym("u>="), sym("obj"), sym("ab")],
                      [sym("u<"), sym("obj"), sym("ne")]
                    ],
                    [
                      sym("and"),
                      [sym("=="), sym("ab"), 0n],
                      [sym("=="), [sym("tc-load"), sym("arena-depth")], 0n],
                      [sym("or"), [sym("=="), sym("mode"), 0n], [sym("=="), sym("mode"), 3n]],
                      [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-start")]],
                      [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-bump")]]
                    ]
                  ],
                  [
                    sym("let"),
                    [
                      [sym("src"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14n]]],
                      [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19n]]]
                    ],
                    [
                      sym("if"),
                      [sym(">="), sym("count"), 16n],
                      [sym("memcpy"), sym("dst"), sym("src"), sym("count")],
                      [
                        sym("if"),
                        [sym(">="), sym("count"), 8n],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), sym("dst"), 0n, [sym("load"), sym("i64"), sym("src"), 0n]],
                          [
                            sym("store"),
                            sym("i64"),
                            sym("dst"),
                            [sym("-"), sym("count"), 8n],
                            [sym("load"), sym("i64"), sym("src"), [sym("-"), sym("count"), 8n]]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym(">="), sym("count"), 4n],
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
                          ],
                          [
                            sym("if"),
                            [sym(">="), sym("count"), 2n],
                            [
                              sym("progn"),
                              [sym("store"), sym("i16"), sym("dst"), 0n, [sym("load"), sym("i16"), sym("src"), 0n]],
                              [
                                sym("store"),
                                sym("i8"),
                                sym("dst"),
                                [sym("-"), sym("count"), 1n],
                                [sym("load"), sym("i8"), sym("src"), [sym("-"), sym("count"), 1n]]
                              ]
                            ],
                            [sym("store"), sym("i8"), sym("dst"), 0n, [sym("load"), sym("i8"), sym("src"), 0n]]
                          ]
                        ]
                      ]
                    ],
                    [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("count")]],
                    [sym("ret"), sym("sb")]
                  ]
                ]
              ],
              [sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), 0n, sym("count"), 1n]
            ]
          ]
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("a"), sym("i64"), [sym("val->i64"), sym("start")]],
          [sym("b"), sym("i64"), [sym("val->i64"), sym("end")]]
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
          sym("let"),
          [
            [sym("lo"), sym("i64"), [sym("sar"), sym("a"), 3n]],
            [sym("hi"), sym("i64"), [sym("sar"), sym("b"), 3n]]
          ],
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("a"), sym("i64"), [sym("val->i64"), sym("start")]],
          [sym("b"), sym("i64"), [sym("val->i64"), sym("end")]]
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
          sym("let"),
          [
            [sym("lo"), sym("i64"), [sym("sar"), sym("a"), 3n]],
            [sym("hi"), sym("i64"), [sym("sar"), sym("b"), 3n]]
          ],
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
            sym("let*"),
            [
              [sym("count"), sym("i64"), [sym("-"), sym("hi"), sym("lo")]],
              [sym("wb"), sym("i64"), [sym("val->i64"), sym("sb")]],
              [sym("mode"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
            ],
            [
              sym("if"),
              [sym("or"), [sym("!="), [sym("and"), sym("wb"), 7n], 5n], [sym("=="), sym("mode"), 2n]],
              [sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), sym("lo"), sym("count"), 1n]
            ],
            [
              sym("let"),
              [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("wb")]]],
              [
                sym("if"),
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5n], 248n], 208n],
                [sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), sym("lo"), sym("count"), 1n]
              ],
              [sym("if"), [sym("=="), sym("count"), 0n], [sym("ret"), sym("sb")]],
              [
                sym("let"),
                [
                  [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3n]],
                  [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 11n]]
                ],
                [
                  sym("if"),
                  [sym("u>"), [sym("+"), sym("n"), sym("count")], sym("cap")],
                  [sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), sym("lo"), sym("count"), 1n]
                ],
                [
                  sym("let*"),
                  [
                    [sym("obj"), sym("i64"), [sym("-"), sym("wb"), 5n]],
                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]]
                  ],
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [
                        sym("and"),
                        [sym("u>="), sym("obj"), sym("ns")],
                        [sym("u>="), sym("obj"), sym("ab")],
                        [sym("u<"), sym("obj"), sym("ne")]
                      ],
                      [
                        sym("and"),
                        [sym("=="), sym("ab"), 0n],
                        [sym("=="), [sym("tc-load"), sym("arena-depth")], 0n],
                        [sym("or"), [sym("=="), sym("mode"), 0n], [sym("=="), sym("mode"), 3n]],
                        [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-start")]],
                        [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-bump")]]
                      ]
                    ],
                    [
                      sym("let"),
                      [
                        [sym("src"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("ws"), 14n], sym("lo")]]],
                        [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19n]]]
                      ],
                      [
                        sym("if"),
                        [sym(">="), sym("count"), 16n],
                        [sym("memcpy"), sym("dst"), sym("src"), sym("count")],
                        [
                          sym("if"),
                          [sym(">="), sym("count"), 8n],
                          [
                            sym("progn"),
                            [sym("store"), sym("i64"), sym("dst"), 0n, [sym("load"), sym("i64"), sym("src"), 0n]],
                            [
                              sym("store"),
                              sym("i64"),
                              sym("dst"),
                              [sym("-"), sym("count"), 8n],
                              [sym("load"), sym("i64"), sym("src"), [sym("-"), sym("count"), 8n]]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym(">="), sym("count"), 4n],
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
                            ],
                            [
                              sym("if"),
                              [sym(">="), sym("count"), 2n],
                              [
                                sym("progn"),
                                [sym("store"), sym("i16"), sym("dst"), 0n, [sym("load"), sym("i16"), sym("src"), 0n]],
                                [
                                  sym("store"),
                                  sym("i8"),
                                  sym("dst"),
                                  [sym("-"), sym("count"), 1n],
                                  [sym("load"), sym("i8"), sym("src"), [sym("-"), sym("count"), 1n]]
                                ]
                              ],
                              [sym("store"), sym("i8"), sym("dst"), 0n, [sym("load"), sym("i8"), sym("src"), 0n]]
                            ]
                          ]
                        ]
                      ],
                      [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("count")]],
                      [sym("ret"), sym("sb")]
                    ]
                  ]
                ],
                [sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), sym("lo"), sym("count"), 1n]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Part 10 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
 * `rt_w1d_strbuf_push_i64` .. `rt_b_strbuf_to_str` (4 routines), verbatim in template order.
 */
// local
function xaAirRtW1dBytesPart10(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_strbuf_push_i64",
      [[sym("sb"), sym("val")], [sym("value"), sym("val")], [sym("unique"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("x"), sym("i64"), [sym("call"), "rt_w1d_val_to_i64", sym("value")]],
          [sym("neg"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0n], 1n, 0n]],
          [sym("m"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0n], [sym("-"), 0n, sym("x")], sym("x")]],
          [
            sym("digits"),
            sym("i64"),
            [
              sym("if"),
              [sym("u<"), sym("m"), 10n],
              1n,
              [
                sym("if"),
                [sym("u<"), sym("m"), 100n],
                2n,
                [
                  sym("if"),
                  [sym("u<"), sym("m"), 1000n],
                  3n,
                  [
                    sym("if"),
                    [sym("u<"), sym("m"), 10000n],
                    4n,
                    [
                      sym("if"),
                      [sym("u<"), sym("m"), 100000n],
                      5n,
                      [
                        sym("if"),
                        [sym("u<"), sym("m"), 1000000n],
                        6n,
                        [
                          sym("if"),
                          [sym("u<"), sym("m"), 10000000n],
                          7n,
                          [
                            sym("if"),
                            [sym("u<"), sym("m"), 100000000n],
                            8n,
                            [sym("if"), [sym("u<"), sym("m"), 1000000000n], 9n, 10n]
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
          sym("if"),
          [sym("=="), sym("digits"), 10n],
          [
            sym("let"),
            [[sym("u"), sym("i64"), [sym("udiv"), sym("m"), 1000000000n]]],
            [
              sym("while"),
              [sym("u>="), sym("u"), 10n],
              [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10n]],
              [sym("set!"), sym("digits"), [sym("+"), sym("digits"), 1n]]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("count"), sym("i64"), [sym("+"), sym("digits"), sym("neg")]]],
          [
            sym("let-mv"),
            [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
            [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
            [
              sym("let"),
              [
                [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]],
                [sym("i"), sym("i64"), [sym("+"), sym("n"), sym("count"), 18n]]
              ],
              [
                sym("while"),
                [sym("u>="), sym("m"), 10n],
                [
                  sym("let"),
                  [[sym("q"), sym("i64"), [sym("udiv"), sym("m"), 10n]]],
                  [
                    sym("store"),
                    sym("i8"),
                    sym("p"),
                    sym("i"),
                    [sym("trunc"), sym("i8"), [sym("+"), [sym("-"), sym("m"), [sym("*"), sym("q"), 10n]], 48n]]
                  ],
                  [sym("set!"), sym("m"), sym("q")],
                  [sym("set!"), sym("i"), [sym("-"), sym("i"), 1n]]
                ]
              ],
              [sym("store"), sym("i8"), sym("p"), sym("i"), [sym("trunc"), sym("i8"), [sym("+"), sym("m"), 48n]]],
              [
                sym("if"),
                [sym("!="), sym("neg"), 0n],
                [sym("store"), sym("i8"), sym("p"), [sym("+"), sym("n"), 19n], [sym("trunc"), sym("i8"), 45n]]
              ],
              [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("count")]],
              [sym("ret"), sym("out")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_strbuf_push_i64",
      [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 0n]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_push_i64",
      [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("wx"), sym("i64"), [sym("val->i64"), sym("x")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("sb")]],
          [sym("mode"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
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
            sym("let*"),
            [
              [sym("v"), sym("i64"), [sym("sar"), sym("wx"), 3n]],
              [sym("neg"), sym("i64"), [sym("if"), [sym("<"), sym("v"), 0n], 1n, 0n]],
              [sym("m"), sym("i64"), [sym("if"), [sym("<"), sym("v"), 0n], [sym("-"), 0n, sym("v")], sym("v")]],
              [
                sym("digits"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("u<"), sym("m"), 10n],
                  1n,
                  [
                    sym("if"),
                    [sym("u<"), sym("m"), 100n],
                    2n,
                    [
                      sym("if"),
                      [sym("u<"), sym("m"), 1000n],
                      3n,
                      [
                        sym("if"),
                        [sym("u<"), sym("m"), 10000n],
                        4n,
                        [
                          sym("if"),
                          [sym("u<"), sym("m"), 100000n],
                          5n,
                          [
                            sym("if"),
                            [sym("u<"), sym("m"), 1000000n],
                            6n,
                            [
                              sym("if"),
                              [sym("u<"), sym("m"), 10000000n],
                              7n,
                              [
                                sym("if"),
                                [sym("u<"), sym("m"), 100000000n],
                                8n,
                                [sym("if"), [sym("u<"), sym("m"), 1000000000n], 9n, 10n]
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
              sym("if"),
              [sym("=="), sym("digits"), 10n],
              [
                sym("let"),
                [[sym("u"), sym("i64"), [sym("udiv"), sym("m"), 1000000000n]]],
                [
                  sym("while"),
                  [sym("u>="), sym("u"), 10n],
                  [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10n]],
                  [sym("set!"), sym("digits"), [sym("+"), sym("digits"), 1n]]
                ]
              ]
            ],
            [
              sym("let"),
              [
                [sym("count"), sym("i64"), [sym("+"), sym("digits"), sym("neg")]],
                [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3n]],
                [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 11n]]
              ],
              [
                sym("if"),
                [sym("u>"), [sym("+"), sym("n"), sym("count")], sym("cap")],
                [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1n]
              ],
              [
                sym("let*"),
                [
                  [sym("obj"), sym("i64"), [sym("-"), sym("wb"), 5n]],
                  [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                  [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                  [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [
                      sym("and"),
                      [sym("u>="), sym("obj"), sym("ns")],
                      [sym("u>="), sym("obj"), sym("ab")],
                      [sym("u<"), sym("obj"), sym("ne")]
                    ],
                    [
                      sym("and"),
                      [sym("=="), sym("ab"), 0n],
                      [sym("=="), [sym("tc-load"), sym("arena-depth")], 0n],
                      [sym("or"), [sym("=="), sym("mode"), 0n], [sym("=="), sym("mode"), 3n]],
                      [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-start")]],
                      [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-bump")]]
                    ]
                  ],
                  [
                    sym("let"),
                    [[sym("i"), sym("i64"), [sym("+"), sym("n"), sym("count"), 18n]]],
                    [
                      sym("while"),
                      [sym("u>="), sym("m"), 10n],
                      [
                        sym("let"),
                        [[sym("q"), sym("i64"), [sym("udiv"), sym("m"), 10n]]],
                        [
                          sym("store"),
                          sym("i8"),
                          sym("p"),
                          sym("i"),
                          [sym("trunc"), sym("i8"), [sym("+"), [sym("-"), sym("m"), [sym("*"), sym("q"), 10n]], 48n]]
                        ],
                        [sym("set!"), sym("m"), sym("q")],
                        [sym("set!"), sym("i"), [sym("-"), sym("i"), 1n]]
                      ]
                    ],
                    [sym("store"), sym("i8"), sym("p"), sym("i"), [sym("trunc"), sym("i8"), [sym("+"), sym("m"), 48n]]],
                    [
                      sym("if"),
                      [sym("!="), sym("neg"), 0n],
                      [sym("store"), sym("i8"), sym("p"), [sym("+"), sym("n"), 19n], [sym("trunc"), sym("i8"), 45n]]
                    ],
                    [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("count")]],
                    [sym("ret"), sym("sb")]
                  ]
                ]
              ],
              [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_strbuf_to_str",
      [[sym("sb"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 5n],
          [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5n], 248n], 208n],
          [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
        ],
        [
          sym("let"),
          [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 3n]]],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("n"), 6n]]]
          ],
          [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
          [
            sym("let*"),
            [
              [sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("n")]],
              [sym("dst"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 14n]]],
              [sym("src"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("sb")], 19n]]]
            ],
            [
              sym("if"),
              [sym(">"), sym("n"), 64n],
              [sym("memcpy"), sym("dst"), sym("src"), sym("n")],
              [
                sym("if"),
                [sym(">="), sym("n"), 16n],
                [
                  sym("let"),
                  [[sym("i"), sym("i64"), 0n], [sym("lim"), sym("i64"), [sym("-"), sym("n"), 8n]]],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), sym("lim")],
                    [sym("store"), sym("i64"), sym("dst"), sym("i"), [sym("load"), sym("i64"), sym("src"), sym("i")]],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    sym("dst"),
                    sym("lim"),
                    [sym("load"), sym("i64"), sym("src"), sym("lim")]
                  ]
                ],
                [
                  sym("if"),
                  [sym(">="), sym("n"), 8n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), sym("dst"), 0n, [sym("load"), sym("i64"), sym("src"), 0n]],
                    [
                      sym("store"),
                      sym("i64"),
                      sym("dst"),
                      [sym("-"), sym("n"), 8n],
                      [sym("load"), sym("i64"), sym("src"), [sym("-"), sym("n"), 8n]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym(">="), sym("n"), 4n],
                    [
                      sym("progn"),
                      [sym("store"), sym("i32"), sym("dst"), 0n, [sym("load"), sym("i32"), sym("src"), 0n]],
                      [
                        sym("store"),
                        sym("i32"),
                        sym("dst"),
                        [sym("-"), sym("n"), 4n],
                        [sym("load"), sym("i32"), sym("src"), [sym("-"), sym("n"), 4n]]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym(">="), sym("n"), 2n],
                      [
                        sym("progn"),
                        [sym("store"), sym("i16"), sym("dst"), 0n, [sym("load"), sym("i16"), sym("src"), 0n]],
                        [
                          sym("store"),
                          sym("i8"),
                          sym("dst"),
                          [sym("-"), sym("n"), 1n],
                          [sym("load"), sym("i8"), sym("src"), [sym("-"), sym("n"), 1n]]
                        ]
                      ],
                      [sym("store"), sym("i8"), sym("dst"), 0n, [sym("load"), sym("i8"), sym("src"), 0n]]
                    ]
                  ]
                ]
              ]
            ],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Part 11 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
 * `rt_b_strbuf_clear` .. `rt_w1d_bytes_find_byte_full` (3 routines), verbatim in template order.
 */
// local
function xaAirRtW1dBytesPart11(): unknown {
  return [
    [
      sym("routine"),
      "rt_b_strbuf_clear",
      [[sym("sb"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 5n],
          [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5n], 248n], 208n],
          [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
        ],
        [
          sym("let"),
          [[sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 11n]]],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("cap"), 6n]]]
          ],
          [sym("tailcall"), "rt_w1d_strbuf_alloc", sym("cap"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_clear",
      [[sym("sb"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 5n],
          [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
        ],
        [
          sym("let"),
          [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("w")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5n], 248n], 208n],
            [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
          ],
          [
            sym("let*"),
            [
              [sym("obj"), sym("i64"), [sym("-"), sym("w"), 5n]],
              [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
              [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
              [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
              [sym("mode"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [
                  sym("and"),
                  [sym("u>="), sym("obj"), sym("ns")],
                  [sym("u>="), sym("obj"), sym("ab")],
                  [sym("u<"), sym("obj"), sym("ne")]
                ],
                [
                  sym("and"),
                  [sym("=="), sym("ab"), 0n],
                  [sym("=="), [sym("tc-load"), sym("arena-depth")], 0n],
                  [sym("or"), [sym("=="), sym("mode"), 0n], [sym("=="), sym("mode"), 3n]],
                  [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-start")]],
                  [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-bump")]]
                ]
              ],
              [sym("progn"), [sym("store"), sym("i64"), sym("p"), 3n, 0n], [sym("ret"), sym("sb")]]
            ],
            [sym("tailcall"), "rt_b_strbuf_clear", sym("sb")]
          ]
        ]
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
    ]
  ];
}

/**
 * Part 12 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
 * `rt_w1d_bytes_skip_ws_full` .. `rt_w1d_bytes_scan_atom_full` (2 routines), verbatim in template order.
 */
// local
function xaAirRtW1dBytesPart12(): unknown {
  return [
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
    ]
  ];
}

/**
 * Part 13 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
 * `rt_b_bytes_write_file`, verbatim in template order.
 */
// local
function xaAirRtW1dBytesPart13(): unknown {
  return [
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

/** Checked overlapping byte-buffer append. Geometric copies always use disjoint initialized ranges. */
// local
function xaAirRtW1dBytesBackref(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_strbuf_backref_commit",
      [
        [sym("out"), sym("val")],
        [sym("dist"), sym("i64")],
        [sym("count"), sym("i64")],
        [sym("n"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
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
            sym("let"),
            [
              [
                sym("made"),
                sym("i64"),
                [sym("if"), [sym("<"), sym("count"), sym("dist")], sym("count"), sym("dist")]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("made"), 16n],
              [sym("memcpy"), sym("dst"), sym("src"), sym("made")],
              [
                sym("if"),
                [sym(">="), sym("made"), 8n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), sym("dst"), 0n, [sym("load"), sym("i64"), sym("src"), 0n]],
                  [
                    sym("store"),
                    sym("i64"),
                    sym("dst"),
                    [sym("-"), sym("made"), 8n],
                    [sym("load"), sym("i64"), sym("src"), [sym("-"), sym("made"), 8n]]
                  ]
                ],
                [
                  sym("if"),
                  [sym(">="), sym("made"), 4n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i32"), sym("dst"), 0n, [sym("load"), sym("i32"), sym("src"), 0n]],
                    [
                      sym("store"),
                      sym("i32"),
                      sym("dst"),
                      [sym("-"), sym("made"), 4n],
                      [sym("load"), sym("i32"), sym("src"), [sym("-"), sym("made"), 4n]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym(">="), sym("made"), 2n],
                    [
                      sym("progn"),
                      [sym("store"), sym("i16"), sym("dst"), 0n, [sym("load"), sym("i16"), sym("src"), 0n]],
                      [
                        sym("store"),
                        sym("i8"),
                        sym("dst"),
                        [sym("-"), sym("made"), 1n],
                        [sym("load"), sym("i8"), sym("src"), [sym("-"), sym("made"), 1n]]
                      ]
                    ],
                    [sym("store"), sym("i8"), sym("dst"), 0n, [sym("load"), sym("i8"), sym("src"), 0n]]
                  ]
                ]
              ]
            ],
            [
              sym("while"),
              [sym("<"), sym("made"), sym("count")],
              [
                sym("let*"),
                [
                  [sym("left"), sym("i64"), [sym("-"), sym("count"), sym("made")]],
                  [
                    sym("take"),
                    sym("i64"),
                    [sym("if"), [sym("<"), sym("left"), sym("made")], sym("left"), sym("made")]
                  ]
                ],
                [sym("memcpy"), [sym("ptr+"), sym("dst"), sym("made")], sym("dst"), sym("take")],
                [sym("set!"), sym("made"), [sym("+"), sym("made"), sym("take")]]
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]],
          [sym("d"), sym("i64"), [sym("val->i64"), sym("distance")]],
          [sym("k"), sym("i64"), [sym("val->i64"), sym("length")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 5n],
          [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
        ],
        [
          sym("let"),
          [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("w")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5n], 248n], 208n],
            [sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
          ],
          [
            sym("let"),
            [
              [sym("dist"), sym("i64"), [sym("sar"), sym("d"), 3n]],
              [sym("count"), sym("i64"), [sym("sar"), sym("k"), 3n]],
              [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3n]]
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
            [sym("if"), [sym("=="), sym("count"), 0n], [sym("ret"), sym("sb")]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("unique"), 0n],
                [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("u<="), [sym("+"), sym("n"), sym("count")], [sym("load"), sym("i64"), sym("p"), 11n]],
                [sym("!="), [sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0n]
              ],
              [sym("tailcall"), "rt_w1d_strbuf_backref_commit", sym("sb"), sym("dist"), sym("count"), sym("n")]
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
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
            [sym("store"), sym("i64"), sym("dst"), 0n, [sym("load"), sym("i64"), sym("src"), 0n]],
            [
              sym("store"),
              sym("i64"),
              sym("dst"),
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
        [sym("store"), sym("i64"), sym("dst"), 0n, [sym("load"), sym("i64"), sym("src"), 0n]],
        [sym("store"), sym("i64"), sym("dst"), 8n, [sym("load"), sym("i64"), sym("src"), 8n]],
        [
          sym("if"),
          [sym(">"), sym("count"), 16n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), sym("dst"), 16n, [sym("load"), sym("i64"), sym("src"), 16n]],
            [sym("store"), sym("i64"), sym("dst"), 24n, [sym("load"), sym("i64"), sym("src"), 24n]]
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]],
          [sym("d"), sym("i64"), [sym("val->i64"), sym("distance")]],
          [sym("k"), sym("i64"), [sym("val->i64"), sym("length")]],
          [sym("dist"), sym("i64"), [sym("sar"), sym("d"), 3n]],
          [sym("count"), sym("i64"), [sym("sar"), sym("k"), 3n]],
          [sym("obj"), sym("i64"), [sym("-"), sym("w"), 5n]]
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
              [
                sym("and"),
                [sym("=="), [sym("tc-load"), sym("arena-base")], 0n],
                [sym("=="), [sym("tc-load"), sym("arena-depth")], 0n],
                [
                  sym("or"),
                  [sym("=="), [sym("tc-load"), sym("sandbox")], 0n],
                  [sym("=="), [sym("tc-load"), sym("sandbox")], 3n]
                ],
                [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-start")]],
                [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-bump")]]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("w")]]],
            [
              sym("if"),
              [sym("=="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5n], 248n], 208n],
              [
                sym("let*"),
                [
                  [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3n]],
                  [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 11n]],
                  [sym("wide"), sym("i64"), [sym("if"), [sym("<="), sym("count"), 16n], 16n, 32n]]
                ],
                [
                  sym("if"),
                  [sym("u<="), sym("dist"), sym("n")],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym(">="), sym("dist"), 16n],
                        [sym("u<="), [sym("+"), sym("n"), sym("wide")], sym("cap")]
                      ],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_w1d_strbuf_backref_wide", sym("p"), sym("dist"), sym("count"), sym("n")],
                        [sym("ret"), sym("sb")]
                      ]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("<="), sym("count"), 16n],
                        [sym("or"), [sym(">="), sym("dist"), 8n], [sym("<="), sym("count"), 8n]],
                        [sym("u<="), [sym("+"), sym("n"), sym("count")], sym("cap")]
                      ],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_w1d_strbuf_backref_short", sym("p"), sym("dist"), sym("count"), sym("n")],
                        [sym("ret"), sym("sb")]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("tailcall"), "rt_w1d_strbuf_push_backref", sym("sb"), sym("distance"), sym("length"), 1n]
      ]
    ]
  ];
}

/**
 * Returns Wave 1 Data raw byte-buffer routines for little-endian integer packing/patching,
 * word-at-a-time byte scanning, whitespace/atom skipping, and binary file output.
 */
export function xaAirRtW1dBytesRoutines(): unknown {
  return xaAirRtW1dConcat(
    [
      xaAirRtW1dBytesPart01(),
      xaAirRtW1dBytesPart02(),
      xaAirRtW1dBytesWord(),
      xaAirRtW1dBytesPart03(),
      xaAirRtW1dBytesPart04(),
      xaAirRtW1dBytesPart05(),
      xaAirRtW1dBytesPart06(),
      xaAirRtW1dBytesPart07(),
      xaAirRtW1dBytesPart08(),
      xaAirRtW1dBytesPart09(),
      xaAirRtW1dBytesPart10(),
      xaAirRtW1dBytesPart11(),
      xaAirRtW1dBytesPart12(),
      xaAirRtW1dBytesPart13(),
      xaAirRtW1dBytesBackref()
    ]
  );
}


// [Alien pure view (ts) | 17 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/**
 * Part 1 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
 * `rt_slice_chk` .. `rt_b_slice_ref` (6 routines), verbatim in template order.
 */
// local
function xaAirRtW1dSlicePart01(): unknown {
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
          [sym("tailcall"), "rt_prim_oob_val"]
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
              [sym("tailcall"), "rt_w1d_err_not_str_val"]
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
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [sym("ret"), [null]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_slice_alloc_slow",
      [[sym("bstr"), sym("val")], [sym("off"), sym("i64")], [sym("slen"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32n]],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, 8392n],
        [sym("store"), sym("val"), sym("pp"), 8n, sym("bstr")],
        [sym("store"), sym("i64"), sym("pp"), 16n, sym("off")],
        [sym("store"), sym("i64"), sym("pp"), 24n, sym("slen")],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_slice",
      [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("end"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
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
          [sym("tailcall"), "rt_prim_oob_val"]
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
              [sym("tailcall"), "rt_w1d_err_not_str_val"]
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
              [sym("tailcall"), "rt_prim_oob_val"]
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
                [sym("and"), [sym("u>="), sym("nxt"), sym("cur")], [sym("u<="), sym("nxt"), sym("lim")]],
                [
                  sym("progn"),
                  [sym("hp-set"), sym("nxt")],
                  [
                    sym("let"),
                    [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                    [sym("store"), sym("i64"), sym("pp"), 0n, 8392n],
                    [sym("store"), sym("val"), sym("pp"), 8n, sym("bstr")],
                    [sym("store"), sym("i64"), sym("pp"), 16n, [sym("+"), sym("off0"), sym("si")]],
                    [sym("store"), sym("i64"), sym("pp"), 24n, [sym("-"), sym("ei"), sym("si")]],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5n]]]
                  ]
                ]
              ],
              [
                sym("tailcall"),
                "rt_w1d_slice_alloc_slow",
                sym("bstr"),
                [sym("+"), sym("off0"), sym("si")],
                [sym("-"), sym("ei"), sym("si")]
              ]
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
          [sym("tailcall"), "rt_w1d_err_not_slice_val"]
        ],
        [
          sym("let"),
          [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("sp"), 0n], 248n], 200n],
            [sym("tailcall"), "rt_w1d_err_not_slice_val"]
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
          [sym("tailcall"), "rt_w1d_err_not_slice_val"]
        ],
        [
          sym("let"),
          [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("sp"), 0n], 248n], 200n],
            [sym("tailcall"), "rt_w1d_err_not_slice_val"]
          ],
          [sym("if"), [sym("!="), [sym("and"), sym("wi"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
          [
            sym("let*"),
            [
              [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 24n]],
              [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]]
            ],
            [
              sym("if"),
              [sym("u>="), sym("i"), sym("slen")],
              [
                sym("progn"),
                [sym("if"), [sym("<"), sym("i"), 0n], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("slen")]]],
                [sym("if"), [sym("u>="), sym("i"), sym("slen")], [sym("tailcall"), "rt_prim_oob_val"]]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("sp"), 8n]],
                [sym("off"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]],
                [
                  sym("b"),
                  sym("i8"),
                  [
                    sym("load"),
                    sym("i8"),
                    [sym("i64->ptr"), [sym("val->i64"), sym("bstr")]],
                    [sym("+"), [sym("+"), 14n, sym("off")], sym("i")]
                  ]
                ]
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("zext"), sym("i64"), sym("b")], 3n]]]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Part 2 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
 * `rt_b_slice_eq` .. `rt_b_slice_to_symbol` (5 routines), verbatim in template order.
 */
// local
function xaAirRtW1dSlicePart02(): unknown {
  return [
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
              [sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("slen")]],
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
      "rt_w1d_slice_to_symbol_long",
      [[sym("sl"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("s"), sym("val"), [sym("call"), "rt_b_slice_to_string", sym("sl")]]],
        [sym("tailcall"), "rt_b_string_to_symbol", sym("s")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_slice_to_symbol",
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
          [sym("tailcall"), "rt_w1d_err_not_slice_val"]
        ],
        [
          sym("let"),
          [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("sp"), 0n], 248n], 200n],
            [sym("tailcall"), "rt_w1d_err_not_slice_val"]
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
              [sym("tailcall"), "rt_w1d_slice_to_symbol_long", sym("sl")]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Part 3 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
 * `rt_str_range_eq` .. `rt_str_range_to_sym` (4 routines), verbatim in template order.
 */
// local
function xaAirRtW1dSlicePart03(): unknown {
  return [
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
          [sym("tailcall"), "rt_prim_oob_val"]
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
              [sym("tailcall"), "rt_w1d_err_not_str_val"]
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
            [sym("tailcall"), "rt_prim_oob_val"]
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
                [sym("tailcall"), "rt_w1d_err_not_str_val"]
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
              [
                sym("let"),
                [[sym("pa"), sym("i64"), [sym("+"), sym("ba"), sym("si")]]],
                [sym("if"), [sym("=="), sym("pa"), sym("bb")], [sym("ret"), [sym("true")]]],
                [
                  sym("if"),
                  [sym("<"), sym("rlen"), 16n],
                  [
                    sym("let"),
                    [
                      [sym("a"), sym("ptr"), [sym("i64->ptr"), sym("pa")]],
                      [sym("b"), sym("ptr"), [sym("i64->ptr"), sym("bb")]]
                    ],
                    [
                      sym("if"),
                      [sym(">="), sym("rlen"), 8n],
                      [
                        sym("ret"),
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("=="), [sym("load"), sym("i64"), sym("a"), 0n], [sym("load"), sym("i64"), sym("b"), 0n]],
                            [
                              sym("=="),
                              [sym("load"), sym("i64"), sym("a"), [sym("-"), sym("rlen"), 8n]],
                              [sym("load"), sym("i64"), sym("b"), [sym("-"), sym("rlen"), 8n]]
                            ]
                          ],
                          [sym("true")],
                          [null]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym(">="), sym("rlen"), 4n],
                      [
                        sym("ret"),
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [
                              sym("=="),
                              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("a"), 0n]],
                              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("b"), 0n]]
                            ],
                            [
                              sym("=="),
                              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("a"), [sym("-"), sym("rlen"), 4n]]],
                              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("b"), [sym("-"), sym("rlen"), 4n]]]
                            ]
                          ],
                          [sym("true")],
                          [null]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym(">="), sym("rlen"), 2n],
                      [
                        sym("ret"),
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [
                              sym("=="),
                              [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("a"), 0n]],
                              [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("b"), 0n]]
                            ],
                            [
                              sym("=="),
                              [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("a"), [sym("-"), sym("rlen"), 2n]]],
                              [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("b"), [sym("-"), sym("rlen"), 2n]]]
                            ]
                          ],
                          [sym("true")],
                          [null]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("rlen"), 1n],
                      [
                        sym("ret"),
                        [
                          sym("if"),
                          [
                            sym("=="),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("a"), 0n]],
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("b"), 0n]]
                          ],
                          [sym("true")],
                          [null]
                        ]
                      ]
                    ],
                    [sym("ret"), [sym("true")]]
                  ]
                ],
                [
                  sym("ret"),
                  [
                    sym("if"),
                    [sym("!="), [sym("call"), "rt_w1d_eq_bytes_raw", sym("pa"), sym("rlen"), sym("bb"), sym("lb")], 0n],
                    [sym("true")],
                    [null]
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
                [sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("rlen")]],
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
      "rt_w1d_str_range_to_sym_long",
      [[sym("s"), sym("val")], [sym("i"), sym("val")], [sym("j"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("tmp"), sym("val"), [sym("call"), "rt_str_range_to_str", sym("s"), sym("i"), sym("j")]]],
        [sym("tailcall"), "rt_b_string_to_symbol", sym("tmp")]
      ]
    ],
    [
      sym("routine"),
      "rt_str_range_to_sym",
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
          [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [
          sym("let*"),
          [
            [sym("si"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
            [sym("sj"), sym("i64"), [sym("sar"), sym("wj"), 3n]],
            [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
            [sym("ts"), sym("i64"), [sym("and"), sym("ws"), 7n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("ts"), 2n],
            [
              sym("let"),
              [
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
                  [sym("<"), sym("si"), 0n],
                  [sym(">"), sym("si"), sym("sj")],
                  [sym(">"), sym("sj"), sym("slen")]
                ],
                [sym("tailcall"), "rt_prim_oob_val"]
              ],
              [
                sym("let"),
                [[sym("rlen"), sym("i64"), [sym("-"), sym("sj"), sym("si")]]],
                [
                  sym("if"),
                  [sym("<="), sym("rlen"), 512n],
                  [
                    sym("tailcall"),
                    "rt_intern_buf_ptr",
                    [sym("+"), [sym("+"), sym("ws"), 14n], sym("si")],
                    sym("rlen")
                  ],
                  [sym("tailcall"), "rt_w1d_str_range_to_sym_long", sym("s"), sym("i"), sym("j")]
                ]
              ]
            ]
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
                [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 24n]]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("<"), sym("si"), 0n],
                  [sym(">"), sym("si"), sym("sj")],
                  [sym(">"), sym("sj"), sym("slen")]
                ],
                [sym("tailcall"), "rt_prim_oob_val"]
              ],
              [
                sym("let"),
                [[sym("rlen"), sym("i64"), [sym("-"), sym("sj"), sym("si")]]],
                [
                  sym("if"),
                  [sym("<="), sym("rlen"), 512n],
                  [
                    sym("let*"),
                    [
                      [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("sp"), 8n]],
                      [sym("off"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]]
                    ],
                    [
                      sym("tailcall"),
                      "rt_intern_buf_ptr",
                      [
                        sym("+"),
                        [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n], [sym("+"), 16n, sym("off")]],
                        sym("si")
                      ],
                      sym("rlen")
                    ]
                  ],
                  [sym("tailcall"), "rt_w1d_str_range_to_sym_long", sym("s"), sym("i"), sym("j")]
                ]
              ]
            ]
          ],
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ]
      ]
    ]
  ];
}

/**
 * Part 4 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
 * `rt_b_string_eq_at` .. `rt_w1d_eq_bytes_val` (2 routines), verbatim in template order.
 */
// local
function xaAirRtW1dSlicePart04(): unknown {
  return [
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
            [
              sym("!="),
              [
                sym("and"),
                [sym("or"), [sym("or"), [sym("xor"), sym("ws"), 2n], [sym("xor"), sym("wsub"), 2n]], sym("wi")],
                7n
              ],
              0n
            ],
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
          ],
          [sym("tailcall"), "rt_w1d_string_eq_at_full", sym("s"), sym("idx"), sym("sub")]
        ],
        [
          sym("let*"),
          [
            [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]],
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wsub")], 6n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("slen"), sym("n")],
              [sym("u>"), sym("i"), [sym("-"), sym("slen"), sym("n")]]
            ],
            [sym("ret"), [null]]
          ],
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
                    sym("ret"),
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
                      [sym("true")],
                      [null]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym(">="), sym("n"), 4n],
                  [
                    sym("ret"),
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [
                          sym("=="),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("a"), 0n]],
                          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("b"), 0n]]
                        ],
                        [
                          sym("=="),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("a"), [sym("-"), sym("n"), 4n]]],
                          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("b"), [sym("-"), sym("n"), 4n]]]
                        ]
                      ],
                      [sym("true")],
                      [null]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym(">="), sym("n"), 2n],
                  [
                    sym("ret"),
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [
                          sym("=="),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("a"), 0n]],
                          [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("b"), 0n]]
                        ],
                        [
                          sym("=="),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("a"), [sym("-"), sym("n"), 2n]]],
                          [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("b"), [sym("-"), sym("n"), 2n]]]
                        ]
                      ],
                      [sym("true")],
                      [null]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("n"), 1n],
                  [
                    sym("ret"),
                    [
                      sym("if"),
                      [
                        sym("=="),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("a"), 0n]],
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("b"), 0n]]
                      ],
                      [sym("true")],
                      [null]
                    ]
                  ]
                ],
                [sym("ret"), [sym("true")]]
              ]
            ],
            [
              sym("impl"),
              [
                sym("x86-64"),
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
              ],
              [
                sym("aarch64"),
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
            ],
            [
              sym("tailcall"),
              "rt_w1d_eq_bytes_val",
              [sym("+"), sym("ws"), [sym("+"), sym("i"), 14n]],
              sym("n"),
              [sym("+"), sym("wsub"), 14n],
              sym("n")
            ]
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
                  [sym("true")],
                  [null]
                ]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("n"), 4n],
              [
                sym("ret"),
                [
                  sym("if"),
                  [
                    sym("and"),
                    [
                      sym("=="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("a"), 0n]],
                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("b"), 0n]]
                    ],
                    [
                      sym("=="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("a"), [sym("-"), sym("n"), 4n]]],
                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("b"), [sym("-"), sym("n"), 4n]]]
                    ]
                  ],
                  [sym("true")],
                  [null]
                ]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("n"), 2n],
              [
                sym("ret"),
                [
                  sym("if"),
                  [
                    sym("and"),
                    [
                      sym("=="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("a"), 0n]],
                      [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("b"), 0n]]
                    ],
                    [
                      sym("=="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("a"), [sym("-"), sym("n"), 2n]]],
                      [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("b"), [sym("-"), sym("n"), 2n]]]
                    ]
                  ],
                  [sym("true")],
                  [null]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("n"), 1n],
              [
                sym("ret"),
                [
                  sym("if"),
                  [
                    sym("=="),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("a"), 0n]],
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("b"), 0n]]
                  ],
                  [sym("true")],
                  [null]
                ]
              ]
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
                  [sym("true")],
                  [null]
                ]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("n"), 4n],
              [
                sym("ret"),
                [
                  sym("if"),
                  [
                    sym("and"),
                    [
                      sym("=="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("a"), 0n]],
                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("b"), 0n]]
                    ],
                    [
                      sym("=="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("a"), [sym("-"), sym("n"), 4n]]],
                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("b"), [sym("-"), sym("n"), 4n]]]
                    ]
                  ],
                  [sym("true")],
                  [null]
                ]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("n"), 2n],
              [
                sym("ret"),
                [
                  sym("if"),
                  [
                    sym("and"),
                    [
                      sym("=="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("a"), 0n]],
                      [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("b"), 0n]]
                    ],
                    [
                      sym("=="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("a"), [sym("-"), sym("n"), 2n]]],
                      [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("b"), [sym("-"), sym("n"), 2n]]]
                    ]
                  ],
                  [sym("true")],
                  [null]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("n"), 1n],
              [
                sym("ret"),
                [
                  sym("if"),
                  [
                    sym("=="),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("a"), 0n]],
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("b"), 0n]]
                  ],
                  [sym("true")],
                  [null]
                ]
              ]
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
    ]
  ];
}

/**
 * Part 5 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
 * `rt_w1d_string_eq_at_full` .. `rt_w1d_sfind_verify_resume` (4 routines), verbatim in template order.
 */
// local
function xaAirRtW1dSlicePart05(): unknown {
  return [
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
      "rt_w1d_string_find_sb",
      [[sym("hay"), sym("val")], [sym("needle"), sym("val")], [sym("start"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("wh"), sym("i64"), [sym("val->i64"), sym("hay")]],
          [sym("wn"), sym("i64"), [sym("val->i64"), sym("needle")]],
          [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wh")], 6n]],
          [sym("nlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wn")], 6n]],
          [sym("si"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("start")], 3n]]
        ],
        [sym("if"), [sym("<"), sym("si"), 0n], [sym("set!"), sym("si"), 0n]],
        [
          sym("if"),
          [sym("=="), sym("nlen"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_w1d_sb_charge", 1n],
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
            [sym("progn"), [sym("call-void"), "rt_w1d_sb_charge", 1n], [sym("ret"), [sym("i64->val"), -8n]]]
          ],
          [
            sym("let"),
            [
              [
                sym("c0"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("wn")], 14n]]
              ],
              [sym("pos"), sym("i64"), sym("si")]
            ],
            [sym("call-void"), "rt_w1d_sb_charge", 1n],
            [
              sym("while"),
              [sym("<="), sym("pos"), sym("lim")],
              [
                sym("let"),
                [[sym("hp1"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("hay")], 14n]]]],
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
                          [sym("hp2"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("hay")], 14n]]],
                          [sym("np2"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("needle")], 14n]]]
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
            ],
            [sym("ret"), [sym("i64->val"), -8n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sfind_tail",
      [
        [sym("hp"), sym("ptr")],
        [sym("np"), sym("ptr")],
        [sym("si"), sym("i64")],
        [sym("lim"), sym("i64")],
        [sym("nlen"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("last_idx"), sym("i64"), [sym("-"), sym("nlen"), 1n]],
          [sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("np"), 0n]]],
          [
            sym("clast"),
            sym("i64"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("np"), sym("last_idx")]]
          ],
          [sym("pos"), sym("i64"), sym("si")]
        ],
        [
          sym("while"),
          [sym("<="), sym("pos"), sym("lim")],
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
                [sym("and"), [sym("!="), sym("ok"), 0n], [sym("<="), [sym("+"), sym("k"), 4n], sym("last_idx")]],
                [
                  sym("if"),
                  [
                    sym("!="),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("hp"), [sym("+"), sym("pos"), sym("k")]]],
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("np"), sym("k")]]
                  ],
                  [sym("set!"), sym("ok"), 0n],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
                ]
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
        ],
        [sym("ret"), [sym("i64->val"), -8n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sfind_verify_resume",
      [
        [sym("hp"), sym("ptr")],
        [sym("np"), sym("ptr")],
        [sym("pos"), sym("i64")],
        [sym("lim"), sym("i64")],
        [sym("nlen"), sym("i64")],
        [sym("m_in"), sym("i64")],
        [sym("step"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("last_idx"), sym("i64"), [sym("-"), sym("nlen"), 1n]], [sym("mm"), sym("i64"), sym("m_in")]],
        [
          sym("while"),
          [sym("!="), sym("mm"), 0n],
          [
            sym("let"),
            [
              [sym("cand"), sym("ptr"), [sym("ptr+"), sym("hp"), [sym("+"), sym("pos"), [sym("ctz"), sym("mm")]]]],
              [sym("j"), sym("i64"), 1n]
            ],
            [
              sym("while"),
              [
                sym("and"),
                [sym("<="), [sym("+"), sym("j"), 8n], sym("last_idx")],
                [
                  sym("=="),
                  [sym("load"), sym("i64"), sym("cand"), sym("j")],
                  [sym("load"), sym("i64"), sym("np"), sym("j")]
                ]
              ],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 8n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("<="), [sym("+"), sym("j"), 4n], sym("last_idx")],
                [
                  sym("=="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("cand"), sym("j")]],
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("np"), sym("j")]]
                ]
              ],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 4n]]
            ],
            [
              sym("while"),
              [
                sym("and"),
                [sym("<"), sym("j"), sym("last_idx")],
                [
                  sym("=="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("cand"), sym("j")]],
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("np"), sym("j")]]
                ]
              ],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("j"), sym("last_idx")],
              [
                sym("ret"),
                [
                  sym("fix-word"),
                  [sym("shl"), [sym("-"), [sym("ptr->i64"), sym("cand")], [sym("ptr->i64"), sym("hp")]], 3n]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("mm"), [sym("and"), sym("mm"), [sym("-"), sym("mm"), 1n]]]
        ],
        [
          sym("let"),
          [[sym("nxt"), sym("i64"), [sym("+"), sym("pos"), sym("step")]]],
          [sym("if"), [sym(">"), sym("nxt"), sym("lim")], [sym("ret"), [sym("i64->val"), -8n]]],
          [
            sym("impl"),
            [
              sym("x86-64"),
              [
                sym("if"),
                [sym("and"), [sym("=="), sym("step"), 32n], [sym(">="), [sym("-"), sym("lim"), sym("nxt")], 31n]],
                [sym("tailcall"), "rt_w1d_sfind_avx2", sym("hp"), sym("np"), sym("nxt"), sym("lim"), sym("nlen")]
              ],
              [sym("tailcall"), "rt_w1d_sfind_sse2", sym("hp"), sym("np"), sym("nxt"), sym("lim"), sym("nlen")]
            ],
            [
              sym("aarch64"),
              [sym("tailcall"), "rt_w1d_sfind_neon", sym("hp"), sym("np"), sym("nxt"), sym("lim"), sym("nlen")]
            ],
            [
              sym("portable"),
              [sym("tailcall"), "rt_w1d_sfind_tail", sym("hp"), sym("np"), sym("nxt"), sym("lim"), sym("nlen")]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Part 6 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
 * `rt_w1d_sfind_sse2` .. `rt_w1d_sfind_swar` (4 routines), verbatim in template order.
 */
// local
function xaAirRtW1dSlicePart06(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_sfind_sse2",
      [
        [sym("hp"), sym("ptr")],
        [sym("np"), sym("ptr")],
        [sym("si"), sym("i64")],
        [sym("lim"), sym("i64")],
        [sym("nlen"), sym("i64")]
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
            [sym("<"), [sym("-"), sym("lim"), sym("si")], 15n],
            [sym("tailcall"), "rt_w1d_sfind_tail", sym("hp"), sym("np"), sym("si"), sym("lim"), sym("nlen")]
          ],
          [
            sym("let*"),
            [
              [sym("cur0"), sym("ptr"), [sym("ptr+"), sym("hp"), sym("si")]],
              [sym("cur1"), sym("ptr"), [sym("ptr+"), sym("cur0"), [sym("-"), sym("nlen"), 1n]]],
              [sym("end0"), sym("i64"), [sym("+"), [sym("ptr->i64"), sym("hp")], [sym("-"), sym("lim"), 15n]]],
              [
                sym("vc0"),
                [sym("vec"), sym("i8"), 16n],
                [
                  sym("vbcast"),
                  [sym("vec"), sym("i8"), 16n],
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("np"), 0n]]
                ]
              ],
              [
                sym("vcl"),
                [sym("vec"), sym("i8"), 16n],
                [
                  sym("vbcast"),
                  [sym("vec"), sym("i8"), 16n],
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("np"), [sym("-"), sym("nlen"), 1n]]]
                ]
              ]
            ],
            [
              sym("while"),
              [sym("u<="), [sym("ptr->i64"), sym("cur0")], sym("end0")],
              [
                sym("let"),
                [
                  [
                    sym("m"),
                    sym("i64"),
                    [
                      sym("and"),
                      [
                        sym("vmask"),
                        [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("cur0"), 0n], sym("vc0")]
                      ],
                      [
                        sym("vmask"),
                        [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("cur1"), 0n], sym("vcl")]
                      ]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("m"), 0n],
                  [
                    sym("let"),
                    [[sym("pos"), sym("i64"), [sym("-"), [sym("ptr->i64"), sym("cur0")], [sym("ptr->i64"), sym("hp")]]]],
                    [
                      sym("if"),
                      [sym("=="), sym("nlen"), 2n],
                      [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]], 3n]]]
                    ],
                    [
                      sym("tailcall"),
                      "rt_w1d_sfind_verify_resume",
                      sym("hp"),
                      sym("np"),
                      sym("pos"),
                      sym("lim"),
                      sym("nlen"),
                      sym("m"),
                      16n
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("cur0"), [sym("ptr+"), sym("cur0"), 16n]],
              [sym("set!"), sym("cur1"), [sym("ptr+"), sym("cur1"), 16n]]
            ],
            [
              sym("let"),
              [[sym("pos"), sym("i64"), [sym("-"), [sym("ptr->i64"), sym("cur0")], [sym("ptr->i64"), sym("hp")]]]],
              [sym("if"), [sym(">"), sym("pos"), sym("lim")], [sym("ret"), [sym("i64->val"), -8n]]],
              [sym("tailcall"), "rt_w1d_sfind_tail", sym("hp"), sym("np"), sym("pos"), sym("lim"), sym("nlen")]
            ]
          ]
        ],
        [
          sym("portable"),
          [sym("tailcall"), "rt_w1d_sfind_tail", sym("hp"), sym("np"), sym("si"), sym("lim"), sym("nlen")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sfind_avx2",
      [
        [sym("hp"), sym("ptr")],
        [sym("np"), sym("ptr")],
        [sym("si"), sym("i64")],
        [sym("lim"), sym("i64")],
        [sym("nlen"), sym("i64")]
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
              [sym("cur0"), sym("ptr"), [sym("ptr+"), sym("hp"), sym("si")]],
              [sym("cur1"), sym("ptr"), [sym("ptr+"), sym("cur0"), [sym("-"), sym("nlen"), 1n]]],
              [sym("end0"), sym("i64"), [sym("+"), [sym("ptr->i64"), sym("hp")], [sym("-"), sym("lim"), 31n]]],
              [
                sym("vc0"),
                [sym("vec"), sym("i8"), 32n],
                [
                  sym("vbcast"),
                  [sym("vec"), sym("i8"), 32n],
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("np"), 0n]]
                ]
              ],
              [
                sym("vcl"),
                [sym("vec"), sym("i8"), 32n],
                [
                  sym("vbcast"),
                  [sym("vec"), sym("i8"), 32n],
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("np"), [sym("-"), sym("nlen"), 1n]]]
                ]
              ]
            ],
            [
              sym("while"),
              [sym("u<="), [sym("ptr->i64"), sym("cur0")], sym("end0")],
              [
                sym("let"),
                [
                  [
                    sym("m"),
                    sym("i64"),
                    [
                      sym("and"),
                      [
                        sym("vmask"),
                        [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("cur0"), 0n], sym("vc0")]
                      ],
                      [
                        sym("vmask"),
                        [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("cur1"), 0n], sym("vcl")]
                      ]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("m"), 0n],
                  [
                    sym("progn"),
                    [sym("vzeroupper")],
                    [
                      sym("let"),
                      [[sym("pos"), sym("i64"), [sym("-"), [sym("ptr->i64"), sym("cur0")], [sym("ptr->i64"), sym("hp")]]]],
                      [
                        sym("if"),
                        [sym("=="), sym("nlen"), 2n],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]], 3n]]]
                      ],
                      [
                        sym("tailcall"),
                        "rt_w1d_sfind_verify_resume",
                        sym("hp"),
                        sym("np"),
                        sym("pos"),
                        sym("lim"),
                        sym("nlen"),
                        sym("m"),
                        32n
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("cur0"), [sym("ptr+"), sym("cur0"), 32n]],
              [sym("set!"), sym("cur1"), [sym("ptr+"), sym("cur1"), 32n]]
            ],
            [sym("vzeroupper")],
            [
              sym("let"),
              [[sym("pos"), sym("i64"), [sym("-"), [sym("ptr->i64"), sym("cur0")], [sym("ptr->i64"), sym("hp")]]]],
              [sym("if"), [sym(">"), sym("pos"), sym("lim")], [sym("ret"), [sym("i64->val"), -8n]]],
              [sym("tailcall"), "rt_w1d_sfind_sse2", sym("hp"), sym("np"), sym("pos"), sym("lim"), sym("nlen")]
            ]
          ]
        ],
        [
          sym("portable"),
          [sym("tailcall"), "rt_w1d_sfind_tail", sym("hp"), sym("np"), sym("si"), sym("lim"), sym("nlen")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sfind_neon",
      [
        [sym("hp"), sym("ptr")],
        [sym("np"), sym("ptr")],
        [sym("si"), sym("i64")],
        [sym("lim"), sym("i64")],
        [sym("nlen"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("aarch64"),
          [
            sym("if"),
            [sym("<"), [sym("-"), sym("lim"), sym("si")], 15n],
            [sym("tailcall"), "rt_w1d_sfind_tail", sym("hp"), sym("np"), sym("si"), sym("lim"), sym("nlen")]
          ],
          [
            sym("let*"),
            [
              [sym("cur0"), sym("ptr"), [sym("ptr+"), sym("hp"), sym("si")]],
              [sym("cur1"), sym("ptr"), [sym("ptr+"), sym("cur0"), [sym("-"), sym("nlen"), 1n]]],
              [sym("end0"), sym("i64"), [sym("+"), [sym("ptr->i64"), sym("hp")], [sym("-"), sym("lim"), 15n]]],
              [
                sym("vc0"),
                [sym("vec"), sym("i8"), 16n],
                [
                  sym("vbcast"),
                  [sym("vec"), sym("i8"), 16n],
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("np"), 0n]]
                ]
              ],
              [
                sym("vcl"),
                [sym("vec"), sym("i8"), 16n],
                [
                  sym("vbcast"),
                  [sym("vec"), sym("i8"), 16n],
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("np"), [sym("-"), sym("nlen"), 1n]]]
                ]
              ]
            ],
            [
              sym("while"),
              [sym("u<="), [sym("ptr->i64"), sym("cur0")], sym("end0")],
              [
                sym("let"),
                [
                  [
                    sym("e0"),
                    [sym("vec"), sym("i8"), 16n],
                    [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("cur0"), 0n], sym("vc0")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("vred"), sym("min"), sym("e0")], 0n],
                  [
                    sym("let"),
                    [
                      [
                        sym("m"),
                        sym("i64"),
                        [
                          sym("and"),
                          [sym("vmask"), sym("e0")],
                          [
                            sym("vmask"),
                            [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("cur1"), 0n], sym("vcl")]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("m"), 0n],
                      [
                        sym("let"),
                        [[sym("pos"), sym("i64"), [sym("-"), [sym("ptr->i64"), sym("cur0")], [sym("ptr->i64"), sym("hp")]]]],
                        [
                          sym("if"),
                          [sym("=="), sym("nlen"), 2n],
                          [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]], 3n]]]
                        ],
                        [
                          sym("tailcall"),
                          "rt_w1d_sfind_verify_resume",
                          sym("hp"),
                          sym("np"),
                          sym("pos"),
                          sym("lim"),
                          sym("nlen"),
                          sym("m"),
                          16n
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("cur0"), [sym("ptr+"), sym("cur0"), 16n]],
              [sym("set!"), sym("cur1"), [sym("ptr+"), sym("cur1"), 16n]]
            ],
            [
              sym("let"),
              [[sym("pos"), sym("i64"), [sym("-"), [sym("ptr->i64"), sym("cur0")], [sym("ptr->i64"), sym("hp")]]]],
              [sym("if"), [sym(">"), sym("pos"), sym("lim")], [sym("ret"), [sym("i64->val"), -8n]]],
              [sym("tailcall"), "rt_w1d_sfind_tail", sym("hp"), sym("np"), sym("pos"), sym("lim"), sym("nlen")]
            ]
          ]
        ],
        [
          sym("portable"),
          [sym("tailcall"), "rt_w1d_sfind_tail", sym("hp"), sym("np"), sym("si"), sym("lim"), sym("nlen")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sfind_swar",
      [
        [sym("hp"), sym("ptr")],
        [sym("np"), sym("ptr")],
        [sym("si"), sym("i64")],
        [sym("lim"), sym("i64")],
        [sym("nlen"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("last_idx"), sym("i64"), [sym("-"), sym("nlen"), 1n]],
          [sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("np"), 0n]]],
          [
            sym("clast"),
            sym("i64"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("np"), sym("last_idx")]]
          ],
          [sym("ones"), sym("i64"), 72340172838076673n],
          [sym("highs"), sym("i64"), -9187201950435737472n],
          [sym("pat0"), sym("i64"), [sym("*"), sym("c0"), sym("ones")]],
          [sym("patl"), sym("i64"), [sym("*"), sym("clast"), sym("ones")]],
          [sym("swar_lim"), sym("i64"), [sym("-"), sym("lim"), 7n]],
          [sym("pos"), sym("i64"), sym("si")]
        ],
        [
          sym("while"),
          [sym("<="), sym("pos"), sym("swar_lim")],
          [
            sym("let*"),
            [
              [sym("x0"), sym("i64"), [sym("xor"), [sym("load"), sym("i64"), sym("hp"), sym("pos")], sym("pat0")]],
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
                sym("let*"),
                [
                  [
                    sym("x1"),
                    sym("i64"),
                    [
                      sym("xor"),
                      [sym("load"), sym("i64"), sym("hp"), [sym("+"), sym("pos"), sym("last_idx")]],
                      sym("patl")
                    ]
                  ],
                  [
                    sym("hz"),
                    sym("i64"),
                    [
                      sym("and"),
                      sym("hz0"),
                      [
                        sym("and"),
                        [sym("and"), [sym("-"), sym("x1"), sym("ones")], [sym("xor"), sym("x1"), -1n]],
                        sym("highs")
                      ]
                    ]
                  ]
                ],
                [
                  sym("while"),
                  [sym("!="), sym("hz"), 0n],
                  [
                    sym("let*"),
                    [
                      [sym("off"), sym("i64"), [sym("shr"), [sym("ctz"), sym("hz")], 3n]],
                      [sym("cand"), sym("i64"), [sym("+"), sym("pos"), sym("off")]]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("hp"), sym("cand")]], sym("c0")],
                        [
                          sym("=="),
                          [
                            sym("zext"),
                            sym("i64"),
                            [sym("load"), sym("i8"), sym("hp"), [sym("+"), sym("cand"), sym("last_idx")]]
                          ],
                          sym("clast")
                        ]
                      ],
                      [
                        sym("let"),
                        [[sym("ok"), sym("i64"), 1n], [sym("k"), sym("i64"), 1n]],
                        [
                          sym("if"),
                          [sym("=="), sym("nlen"), 2n],
                          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("cand"), 3n]]]
                        ],
                        [
                          sym("while"),
                          [sym("<="), [sym("+"), sym("k"), 8n], sym("last_idx")],
                          [
                            sym("if"),
                            [
                              sym("!="),
                              [sym("load"), sym("i64"), sym("hp"), [sym("+"), sym("cand"), sym("k")]],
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
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("hp"), [sym("+"), sym("cand"), sym("k")]]],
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
                          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("cand"), 3n]]]
                        ]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("hz"), [sym("and"), sym("hz"), [sym("-"), sym("hz"), 1n]]]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8n]]
        ],
        [sym("if"), [sym(">"), sym("pos"), sym("lim")], [sym("ret"), [sym("i64->val"), -8n]]],
        [sym("tailcall"), "rt_w1d_sfind_tail", sym("hp"), sym("np"), sym("pos"), sym("lim"), sym("nlen")]
      ]
    ]
  ];
}

/**
 * Part 7 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
 * `rt_w1d_string_find_dispatch` .. `rt_b_string_find` (2 routines), verbatim in template order.
 */
// local
function xaAirRtW1dSlicePart07(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_string_find_dispatch",
      [[sym("wh"), sym("i64")], [sym("wn"), sym("i64")], [sym("si"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wh")], 6n]],
          [sym("nlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wn")], 6n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("nlen"), 0n],
          [
            sym("ret"),
            [
              sym("if"),
              [sym(">"), sym("si"), sym("hlen")],
              [sym("i64->val"), -8n],
              [sym("fix-word"), [sym("shl"), sym("si"), 3n]]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("nlen"), 1n],
          [
            sym("progn"),
            [sym("if"), [sym(">="), sym("si"), sym("hlen")], [sym("ret"), [sym("i64->val"), -8n]]],
            [
              sym("tailcall"),
              "rt_w1d_find_byte_words",
              [sym("i64->ptr"), [sym("+"), sym("wh"), 14n]],
              sym("si"),
              sym("hlen"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("wn")], 14n]]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("lim"), sym("i64"), [sym("-"), sym("hlen"), sym("nlen")]]],
          [sym("if"), [sym(">"), sym("si"), sym("lim")], [sym("ret"), [sym("i64->val"), -8n]]],
          [
            sym("impl"),
            [
              sym("x86-64"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym(">="), [sym("-"), sym("lim"), sym("si")], 31n],
                  [
                    sym("!="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                    0n
                  ]
                ],
                [
                  sym("tailcall"),
                  "rt_w1d_sfind_avx2",
                  [sym("i64->ptr"), [sym("+"), sym("wh"), 14n]],
                  [sym("i64->ptr"), [sym("+"), sym("wn"), 14n]],
                  sym("si"),
                  sym("lim"),
                  sym("nlen")
                ]
              ],
              [
                sym("tailcall"),
                "rt_w1d_sfind_sse2",
                [sym("i64->ptr"), [sym("+"), sym("wh"), 14n]],
                [sym("i64->ptr"), [sym("+"), sym("wn"), 14n]],
                sym("si"),
                sym("lim"),
                sym("nlen")
              ]
            ],
            [
              sym("aarch64"),
              [
                sym("tailcall"),
                "rt_w1d_sfind_neon",
                [sym("i64->ptr"), [sym("+"), sym("wh"), 14n]],
                [sym("i64->ptr"), [sym("+"), sym("wn"), 14n]],
                sym("si"),
                sym("lim"),
                sym("nlen")
              ]
            ],
            [
              sym("portable"),
              [
                sym("tailcall"),
                "rt_w1d_sfind_swar",
                [sym("i64->ptr"), [sym("+"), sym("wh"), 14n]],
                [sym("i64->ptr"), [sym("+"), sym("wn"), 14n]],
                sym("si"),
                sym("lim"),
                sym("nlen")
              ]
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
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 0n],
          [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [
            sym("tailcall"),
            "rt_w1d_string_find_sb",
            [sym("i64->val"), sym("wh")],
            [sym("i64->val"), sym("wn")],
            [sym("i64->val"), sym("ws")]
          ]
        ],
        [
          sym("let"),
          [[sym("si"), sym("i64"), [sym("sar"), sym("ws"), 3n]]],
          [sym("if"), [sym("<"), sym("si"), 0n], [sym("set!"), sym("si"), 0n]],
          [sym("tailcall"), "rt_w1d_string_find_dispatch", sym("wh"), sym("wn"), sym("si")]
        ]
      ]
    ]
  ];
}

/**
 * Returns Wave 1 Data zero-copy string slice routines (slice, ref, eq, conversions)
 * along with range-based string equality, search, and join utilities.
 */
export function xaAirRtW1dSliceRoutines(): unknown {
  return xaAirRtW1dConcat(
    [
      xaAirRtW1dSlicePart01(),
      xaAirRtW1dSlicePart02(),
      xaAirRtW1dSlicePart03(),
      xaAirRtW1dSlicePart04(),
      xaAirRtW1dSlicePart05(),
      xaAirRtW1dSlicePart06(),
      xaAirRtW1dSlicePart07()
    ]
  );
}

/**
 * Part 1 of the Group F SHA-256/HMAC routine bundle assembled by xa-air-rt-w1d-crypto-routines:
 * `rt_w1d_sha256_block` .. `rt_w1d_sha_final` (4 routines), verbatim in template order.
 */
// local
function xaAirRtW1dCryptoPart01(): unknown {
  return [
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
        [sym("store"), sym("i64"), sym("sptr"), 56n, [sym("bswap64"), [sym("shl"), sym("tot"), 3n]]],
        [sym("call-void"), "rt_w1d_sha256_block", sym("st"), sym("sbuf")],
        [
          sym("let"),
          [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("out32")]]],
          [
            sym("store"),
            sym("i32"),
            sym("op"),
            0n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 0n]]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("op"),
            4n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 4n]]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("op"),
            8n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 8n]]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("op"),
            12n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 12n]]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("op"),
            16n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 16n]]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("op"),
            20n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 20n]]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("op"),
            24n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 24n]]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("op"),
            28n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 28n]]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Part 2 of the Group F SHA-256/HMAC routine bundle assembled by xa-air-rt-w1d-crypto-routines:
 * `rt_sha256_raw` .. `rt_b_sha256` (2 routines), verbatim in template order.
 */
// local
function xaAirRtW1dCryptoPart02(): unknown {
  return [
    [
      sym("routine"),
      "rt_sha256_raw",
      [[sym("msg_ptr"), sym("i64")], [sym("mlen"), sym("i64")], [sym("out32_ptr"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("scratch"), sym("ptr"), [sym("alloca"), 96n]],
          [sym("st"), sym("ptr"), sym("scratch")],
          [sym("blk"), sym("ptr"), [sym("ptr+"), sym("scratch"), 32n]],
          [sym("h0p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]]]],
          [
            sym("shani"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0n]
          ],
          [sym("pos"), sym("i64"), 0n]
        ],
        [
          sym("vstore"),
          [sym("vec"), sym("i8"), 16n],
          sym("st"),
          0n,
          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("h0p"), 0n]
        ],
        [
          sym("vstore"),
          [sym("vec"), sym("i8"), 16n],
          sym("st"),
          16n,
          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("h0p"), 16n]
        ],
        [
          sym("if"),
          [sym(">="), sym("mlen"), 64n],
          [
            sym("let"),
            [[sym("nblks"), sym("i64"), [sym("shr"), sym("mlen"), 6n]]],
            [
              sym("if"),
              [sym("!="), sym("shani"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_sha256_blocks_shani", sym("st"), sym("msg_ptr"), sym("nblks")],
                [sym("set!"), sym("pos"), [sym("shl"), sym("nblks"), 6n]]
              ],
              [
                sym("let"),
                [[sym("end_p"), sym("i64"), [sym("shl"), sym("nblks"), 6n]]],
                [
                  sym("while"),
                  [sym("<"), sym("pos"), sym("end_p")],
                  [sym("call-void"), "rt_w1d_sha256_block_scalar", sym("st"), [sym("+"), sym("msg_ptr"), sym("pos")]],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 64n]]
                ]
              ]
            ]
          ]
        ],
        [
          sym("let"),
          [
            [sym("rem"), sym("i64"), [sym("-"), sym("mlen"), sym("pos")]],
            [sym("mptr"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("msg_ptr"), sym("pos")]]],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("i"), 8n], sym("rem")],
            [sym("store"), sym("i64"), sym("blk"), sym("i"), [sym("load"), sym("i64"), sym("mptr"), sym("i")]],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
          ],
          [
            sym("if"),
            [sym(">="), sym("rem"), 56n],
            [
              sym("progn"),
              [sym("store"), sym("i64"), sym("blk"), 56n, 0n],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("rem")],
                [sym("store"), sym("i8"), sym("blk"), sym("i"), [sym("load"), sym("i8"), sym("mptr"), sym("i")]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("store"), sym("i8"), sym("blk"), sym("rem"), [sym("trunc"), sym("i8"), 128n]],
              [
                sym("if"),
                [sym("!="), sym("shani"), 0n],
                [sym("call-void"), "rt_sha256_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], 1n],
                [sym("call-void"), "rt_w1d_sha256_block_scalar", sym("st"), [sym("ptr->i64"), sym("blk")]]
              ],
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
                sym("let"),
                [[sym("z"), sym("i64"), sym("i")]],
                [
                  sym("while"),
                  [sym("<"), sym("z"), 56n],
                  [sym("store"), sym("i64"), sym("blk"), sym("z"), 0n],
                  [sym("set!"), sym("z"), [sym("+"), sym("z"), 8n]]
                ]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("rem")],
                [sym("store"), sym("i8"), sym("blk"), sym("i"), [sym("load"), sym("i8"), sym("mptr"), sym("i")]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("store"), sym("i8"), sym("blk"), sym("rem"), [sym("trunc"), sym("i8"), 128n]]
            ]
          ],
          [sym("store"), sym("i64"), sym("blk"), 56n, [sym("bswap64"), [sym("shl"), sym("mlen"), 3n]]],
          [
            sym("if"),
            [sym("!="), sym("shani"), 0n],
            [sym("call-void"), "rt_sha256_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], 1n],
            [sym("call-void"), "rt_w1d_sha256_block_scalar", sym("st"), [sym("ptr->i64"), sym("blk")]]
          ]
        ],
        [
          sym("let"),
          [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("out32_ptr")]]],
          [
            sym("store"),
            sym("i32"),
            sym("op"),
            0n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 0n]]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("op"),
            4n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 4n]]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("op"),
            8n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 8n]]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("op"),
            12n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 12n]]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("op"),
            16n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 16n]]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("op"),
            20n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 20n]]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("op"),
            24n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 24n]]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("op"),
            28n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 28n]]
          ]
        ]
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
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [
            sym("let"),
            [
              [
                sym("slen0"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
              ]
            ],
            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("slen0"), 6n]]]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("hp0"), sym("i64"), [sym("hp-get")]],
            [sym("lim"), sym("i64"), [sym("hl-get")]],
            [sym("nxt"), sym("i64"), [sym("+"), sym("hp0"), 56n]]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), [sym("tc-load"), sym("arena-depth")], 0n],
              [sym("u>="), sym("nxt"), sym("hp0")],
              [sym("u<="), sym("nxt"), sym("lim")]
            ],
            [
              sym("progn"),
              [sym("hp-set"), sym("nxt")],
              [
                sym("let*"),
                [
                  [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]],
                  [sym("os"), sym("i64"), [sym("-"), sym("ws"), 2n]],
                  [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8n]]
                ],
                [sym("store"), sym("i64"), sym("op"), 0n, 14352n],
                [sym("store"), sym("i64"), sym("op"), 8n, 32n],
                [sym("store"), sym("i64"), sym("op"), 48n, 0n],
                [
                  sym("call-void"),
                  "rt_sha256_raw",
                  [sym("+"), sym("os"), 16n],
                  sym("slen"),
                  [sym("+"), sym("hp0"), 16n]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp0"), 2n]]]
              ]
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
      ]
    ]
  ];
}

/**
 * Piece 1 of the oversized `rt_hmac_sha256_raw` routine form: consecutive child forms of one
 * nested list, verbatim, spliced back in order by xa-air-rt-w1d-hmac-sha256-raw-form.
 */
// local
function xaAirRtW1dHmacSha256RawPiece1(): unknown {
  return [
    sym("let*"),
    [
      [sym("scratch"), sym("ptr"), [sym("alloca"), 288n]],
      [
        sym("shani"),
        sym("i64"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0n]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("klen"), 32n],
      [
        sym("let*"),
        [
          [sym("kptr"), sym("ptr"), [sym("i64->ptr"), sym("kp")]],
          [sym("k0"), sym("i64"), [sym("load"), sym("i64"), sym("kptr"), 0n]],
          [sym("k1"), sym("i64"), [sym("load"), sym("i64"), sym("kptr"), 8n]],
          [sym("k2"), sym("i64"), [sym("load"), sym("i64"), sym("kptr"), 16n]],
          [sym("k3"), sym("i64"), [sym("load"), sym("i64"), sym("kptr"), 24n]],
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
        [sym("store"), sym("i64"), sym("scratch"), 32n, [sym("xor"), sym("k0"), 3906369333256140342n]],
        [sym("store"), sym("i64"), sym("scratch"), 40n, [sym("xor"), sym("k1"), 3906369333256140342n]],
        [sym("store"), sym("i64"), sym("scratch"), 48n, [sym("xor"), sym("k2"), 3906369333256140342n]],
        [sym("store"), sym("i64"), sym("scratch"), 56n, [sym("xor"), sym("k3"), 3906369333256140342n]],
        [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 64n, sym("ip16")],
        [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 80n, sym("ip16")],
        [sym("store"), sym("i64"), sym("scratch"), 160n, [sym("xor"), sym("k0"), 6655295901103053916n]],
        [sym("store"), sym("i64"), sym("scratch"), 168n, [sym("xor"), sym("k1"), 6655295901103053916n]],
        [sym("store"), sym("i64"), sym("scratch"), 176n, [sym("xor"), sym("k2"), 6655295901103053916n]],
        [sym("store"), sym("i64"), sym("scratch"), 184n, [sym("xor"), sym("k3"), 6655295901103053916n]],
        [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 192n, sym("op16")],
        [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 208n, sym("op16")]
      ],
      [
        sym("if"),
        [sym(">"), sym("klen"), 64n],
        [
          sym("progn"),
          [
            sym("call-void"),
            "rt_sha256_raw",
            sym("kp"),
            sym("klen"),
            [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n]
          ],
          [
            sym("let"),
            [
              [sym("k0"), sym("i64"), [sym("load"), sym("i64"), sym("scratch"), 32n]],
              [sym("k1"), sym("i64"), [sym("load"), sym("i64"), sym("scratch"), 40n]],
              [sym("k2"), sym("i64"), [sym("load"), sym("i64"), sym("scratch"), 48n]],
              [sym("k3"), sym("i64"), [sym("load"), sym("i64"), sym("scratch"), 56n]],
              [sym("hcp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_hmac_consts"]]]]
            ],
            [sym("store"), sym("i64"), sym("scratch"), 32n, [sym("xor"), sym("k0"), 3906369333256140342n]],
            [sym("store"), sym("i64"), sym("scratch"), 40n, [sym("xor"), sym("k1"), 3906369333256140342n]],
            [sym("store"), sym("i64"), sym("scratch"), 48n, [sym("xor"), sym("k2"), 3906369333256140342n]],
            [sym("store"), sym("i64"), sym("scratch"), 56n, [sym("xor"), sym("k3"), 3906369333256140342n]],
            [
              sym("let"),
              [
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
              [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 64n, sym("ip16")],
              [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 80n, sym("ip16")],
              [sym("store"), sym("i64"), sym("scratch"), 160n, [sym("xor"), sym("k0"), 6655295901103053916n]],
              [sym("store"), sym("i64"), sym("scratch"), 168n, [sym("xor"), sym("k1"), 6655295901103053916n]],
              [sym("store"), sym("i64"), sym("scratch"), 176n, [sym("xor"), sym("k2"), 6655295901103053916n]],
              [sym("store"), sym("i64"), sym("scratch"), 184n, [sym("xor"), sym("k3"), 6655295901103053916n]],
              [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 192n, sym("op16")],
              [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 208n, sym("op16")]
            ]
          ]
        ],
        [
          sym("let"),
          [
            [sym("kptr"), sym("ptr"), [sym("i64->ptr"), sym("kp")]],
            [sym("ipad"), sym("ptr"), [sym("ptr+"), sym("scratch"), 32n]],
            [sym("opad"), sym("ptr"), [sym("ptr+"), sym("scratch"), 160n]],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("i"), 8n], sym("klen")],
            [sym("store"), sym("i64"), sym("ipad"), sym("i"), [sym("load"), sym("i64"), sym("kptr"), sym("i")]],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
          ],
          [
            sym("let"),
            [[sym("z"), sym("i64"), sym("i")]],
            [
              sym("while"),
              [sym("<"), sym("z"), 64n],
              [sym("store"), sym("i64"), sym("ipad"), sym("z"), 0n],
              [sym("set!"), sym("z"), [sym("+"), sym("z"), 8n]]
            ]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("klen")],
            [sym("store"), sym("i8"), sym("ipad"), sym("i"), [sym("load"), sym("i8"), sym("kptr"), sym("i")]],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [
            sym("let"),
            [[sym("j"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("j"), 8n],
              [
                sym("let"),
                [[sym("kw"), sym("i64"), [sym("loadx"), sym("i64"), sym("ipad"), sym("j"), 8n, 0n]]],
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
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("let"),
      [[sym("h0p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]]]]],
      [
        sym("vstore"),
        [sym("vec"), sym("i8"), 16n],
        sym("scratch"),
        0n,
        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("h0p"), 0n]
      ],
      [
        sym("vstore"),
        [sym("vec"), sym("i8"), 16n],
        sym("scratch"),
        16n,
        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("h0p"), 16n]
      ]
    ]
  ];
}

/**
 * Piece 2 of the oversized `rt_hmac_sha256_raw` routine form: consecutive child forms of one
 * nested list, verbatim, spliced back in order by xa-air-rt-w1d-hmac-sha256-raw-form.
 */
// local
function xaAirRtW1dHmacSha256RawPiece2(): unknown {
  return [
    [
      sym("if"),
      [sym("<"), sym("mlen"), 56n],
      [
        sym("let"),
        [
          [sym("mptr"), sym("ptr"), [sym("i64->ptr"), sym("mp")]],
          [sym("mblk"), sym("ptr"), [sym("ptr+"), sym("scratch"), 96n]],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<="), [sym("+"), sym("i"), 8n], sym("mlen")],
          [sym("store"), sym("i64"), sym("mblk"), sym("i"), [sym("load"), sym("i64"), sym("mptr"), sym("i")]],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
        ],
        [
          sym("let"),
          [[sym("z"), sym("i64"), sym("i")]],
          [
            sym("while"),
            [sym("<"), sym("z"), 56n],
            [sym("store"), sym("i64"), sym("mblk"), sym("z"), 0n],
            [sym("set!"), sym("z"), [sym("+"), sym("z"), 8n]]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("mlen")],
          [sym("store"), sym("i8"), sym("mblk"), sym("i"), [sym("load"), sym("i8"), sym("mptr"), sym("i")]],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("store"), sym("i8"), sym("mblk"), sym("mlen"), [sym("trunc"), sym("i8"), 128n]],
        [
          sym("store"),
          sym("i64"),
          sym("scratch"),
          152n,
          [sym("bswap64"), [sym("shl"), [sym("+"), 64n, sym("mlen")], 3n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("shani"), 0n],
          [
            sym("call-void"),
            "rt_sha256_blocks_shani",
            sym("scratch"),
            [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n],
            2n
          ],
          [
            sym("progn"),
            [
              sym("call-void"),
              "rt_w1d_sha256_block_scalar",
              sym("scratch"),
              [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n]
            ],
            [
              sym("call-void"),
              "rt_w1d_sha256_block_scalar",
              sym("scratch"),
              [sym("+"), [sym("ptr->i64"), sym("scratch")], 96n]
            ]
          ]
        ]
      ],
      [
        sym("progn"),
        [
          sym("if"),
          [sym("!="), sym("shani"), 0n],
          [
            sym("call-void"),
            "rt_sha256_blocks_shani",
            sym("scratch"),
            [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n],
            1n
          ],
          [
            sym("call-void"),
            "rt_w1d_sha256_block_scalar",
            sym("scratch"),
            [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n]
          ]
        ],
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
                [sym("!="), sym("shani"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_sha256_blocks_shani", sym("scratch"), sym("mp"), sym("nblks")],
                  [sym("set!"), sym("pos"), [sym("shl"), sym("nblks"), 6n]]
                ],
                [
                  sym("let"),
                  [[sym("end_p"), sym("i64"), [sym("shl"), sym("nblks"), 6n]]],
                  [
                    sym("while"),
                    [sym("<"), sym("pos"), sym("end_p")],
                    [sym("call-void"), "rt_w1d_sha256_block_scalar", sym("scratch"), [sym("+"), sym("mp"), sym("pos")]],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 64n]]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [
              [sym("rem"), sym("i64"), [sym("-"), sym("mlen"), sym("pos")]],
              [sym("mptr"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("mp"), sym("pos")]]],
              [sym("mblk"), sym("ptr"), [sym("ptr+"), sym("scratch"), 96n]],
              [sym("i"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<="), [sym("+"), sym("i"), 8n], sym("rem")],
              [sym("store"), sym("i64"), sym("mblk"), sym("i"), [sym("load"), sym("i64"), sym("mptr"), sym("i")]],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
            ],
            [
              sym("if"),
              [sym(">="), sym("rem"), 56n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), sym("mblk"), 56n, 0n],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("rem")],
                  [sym("store"), sym("i8"), sym("mblk"), sym("i"), [sym("load"), sym("i8"), sym("mptr"), sym("i")]],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ],
                [sym("store"), sym("i8"), sym("mblk"), sym("rem"), [sym("trunc"), sym("i8"), 128n]],
                [
                  sym("if"),
                  [sym("!="), sym("shani"), 0n],
                  [
                    sym("call-void"),
                    "rt_sha256_blocks_shani",
                    sym("scratch"),
                    [sym("+"), [sym("ptr->i64"), sym("scratch")], 96n],
                    1n
                  ],
                  [
                    sym("call-void"),
                    "rt_w1d_sha256_block_scalar",
                    sym("scratch"),
                    [sym("+"), [sym("ptr->i64"), sym("scratch")], 96n]
                  ]
                ],
                [sym("store"), sym("i64"), sym("mblk"), 0n, 0n],
                [sym("store"), sym("i64"), sym("mblk"), 8n, 0n],
                [sym("store"), sym("i64"), sym("mblk"), 16n, 0n],
                [sym("store"), sym("i64"), sym("mblk"), 24n, 0n],
                [sym("store"), sym("i64"), sym("mblk"), 32n, 0n],
                [sym("store"), sym("i64"), sym("mblk"), 40n, 0n],
                [sym("store"), sym("i64"), sym("mblk"), 48n, 0n]
              ],
              [
                sym("progn"),
                [
                  sym("let"),
                  [[sym("z"), sym("i64"), sym("i")]],
                  [
                    sym("while"),
                    [sym("<"), sym("z"), 56n],
                    [sym("store"), sym("i64"), sym("mblk"), sym("z"), 0n],
                    [sym("set!"), sym("z"), [sym("+"), sym("z"), 8n]]
                  ]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("rem")],
                  [sym("store"), sym("i8"), sym("mblk"), sym("i"), [sym("load"), sym("i8"), sym("mptr"), sym("i")]],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ],
                [sym("store"), sym("i8"), sym("mblk"), sym("rem"), [sym("trunc"), sym("i8"), 128n]]
              ]
            ],
            [
              sym("store"),
              sym("i64"),
              sym("mblk"),
              56n,
              [sym("bswap64"), [sym("shl"), [sym("+"), 64n, sym("mlen")], 3n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("shani"), 0n],
              [
                sym("call-void"),
                "rt_sha256_blocks_shani",
                sym("scratch"),
                [sym("+"), [sym("ptr->i64"), sym("scratch")], 96n],
                1n
              ],
              [
                sym("call-void"),
                "rt_w1d_sha256_block_scalar",
                sym("scratch"),
                [sym("+"), [sym("ptr->i64"), sym("scratch")], 96n]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("scratch"),
      224n,
      [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 0n]]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("scratch"),
      228n,
      [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 4n]]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("scratch"),
      232n,
      [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 8n]]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("scratch"),
      236n,
      [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 12n]]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("scratch"),
      240n,
      [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 16n]]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("scratch"),
      244n,
      [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 20n]]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("scratch"),
      248n,
      [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 24n]]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("scratch"),
      252n,
      [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 28n]]
    ],
    [
      sym("let"),
      [
        [sym("hcp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_hmac_consts"]]]],
        [sym("h0p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]]]]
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
      [
        sym("vstore"),
        [sym("vec"), sym("i8"), 16n],
        sym("scratch"),
        0n,
        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("h0p"), 0n]
      ],
      [
        sym("vstore"),
        [sym("vec"), sym("i8"), 16n],
        sym("scratch"),
        16n,
        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("h0p"), 16n]
      ]
    ],
    [
      sym("if"),
      [sym("!="), sym("shani"), 0n],
      [
        sym("call-void"),
        "rt_sha256_blocks_shani",
        sym("scratch"),
        [sym("+"), [sym("ptr->i64"), sym("scratch")], 160n],
        2n
      ],
      [
        sym("progn"),
        [
          sym("call-void"),
          "rt_w1d_sha256_block_scalar",
          sym("scratch"),
          [sym("+"), [sym("ptr->i64"), sym("scratch")], 160n]
        ],
        [
          sym("call-void"),
          "rt_w1d_sha256_block_scalar",
          sym("scratch"),
          [sym("+"), [sym("ptr->i64"), sym("scratch")], 224n]
        ]
      ]
    ],
    [
      sym("let"),
      [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("outp")]]],
      [
        sym("store"),
        sym("i32"),
        sym("op"),
        0n,
        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 0n]]
      ],
      [
        sym("store"),
        sym("i32"),
        sym("op"),
        4n,
        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 4n]]
      ],
      [
        sym("store"),
        sym("i32"),
        sym("op"),
        8n,
        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 8n]]
      ],
      [
        sym("store"),
        sym("i32"),
        sym("op"),
        12n,
        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 12n]]
      ],
      [
        sym("store"),
        sym("i32"),
        sym("op"),
        16n,
        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 16n]]
      ],
      [
        sym("store"),
        sym("i32"),
        sym("op"),
        20n,
        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 20n]]
      ],
      [
        sym("store"),
        sym("i32"),
        sym("op"),
        24n,
        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 24n]]
      ],
      [
        sym("store"),
        sym("i32"),
        sym("op"),
        28n,
        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 28n]]
      ]
    ]
  ];
}

/**
 * Rebuilds the oversized `rt_hmac_sha256_raw` routine form from inline quoted heads and same-shard
 * pieces so no helper exceeds the function size cap; the result is `equal` to the original.
 */
// local
function xaAirRtW1dHmacSha256RawForm(): unknown {
  return xaAirRtW1dConcat(
    [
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
        [sym("attrs"), sym("noguard")]
      ],
      [xaAirRtW1dConcat([xaAirRtW1dHmacSha256RawPiece1(), xaAirRtW1dHmacSha256RawPiece2()])]
    ]
  );
}

/**
 * Part 3 of the Group F SHA-256/HMAC routine bundle assembled by xa-air-rt-w1d-crypto-routines:
 * `rt_b_hmac_sha256`, verbatim in template order.
 */
// local
function xaAirRtW1dCryptoPart03(): unknown {
  return [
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
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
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
              sym("call-void"),
              "rt_w1d_sb_charge",
              [sym("+"), 2n, [sym("shr"), [sym("+"), sym("kcost"), sym("mlen0")], 6n]]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("hp0"), sym("i64"), [sym("hp-get")]],
            [sym("lim"), sym("i64"), [sym("hl-get")]],
            [sym("nxt"), sym("i64"), [sym("+"), sym("hp0"), 56n]]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), [sym("tc-load"), sym("arena-depth")], 0n],
              [sym("u>="), sym("nxt"), sym("hp0")],
              [sym("u<="), sym("nxt"), sym("lim")]
            ],
            [
              sym("progn"),
              [sym("hp-set"), sym("nxt")],
              [
                sym("let*"),
                [
                  [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]],
                  [sym("ok"), sym("i64"), [sym("-"), sym("wk"), 2n]],
                  [sym("klen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ok")], 8n]],
                  [sym("om"), sym("i64"), [sym("-"), sym("wm"), 2n]],
                  [sym("mlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("om")], 8n]]
                ],
                [sym("store"), sym("i64"), sym("op"), 0n, 14352n],
                [sym("store"), sym("i64"), sym("op"), 8n, 32n],
                [sym("store"), sym("i64"), sym("op"), 48n, 0n],
                [
                  sym("call-void"),
                  "rt_hmac_sha256_raw",
                  [sym("+"), sym("ok"), 16n],
                  sym("klen"),
                  [sym("+"), sym("om"), 16n],
                  sym("mlen"),
                  [sym("+"), sym("hp0"), 16n]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp0"), 2n]]]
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
  ];
}

/** Returns Wave 1 Data streaming SHA-256 (init, block compression, update, final) and HMAC-SHA256 routines. */
export function xaAirRtW1dCryptoRoutines(): unknown {
  return cons(
    xaAirRtW1dSha256BlockRoutine(),
    xaAirRtW1dConcat(
      [
        xaAirRtW1dCryptoPart01(),
        xaAirRtW1dCryptoPart02(),
        [xaAirRtW1dHmacSha256RawForm()],
        xaAirRtW1dCryptoPart03()
      ]
    )
  );
}

/**
 * Boxed `vec-make` routines: an inline nursery bump fill and a checked slow path that keeps the old-to-young write
 * barrier for a heap fill stored into a vector the allocator placed outside the nursery (or inside an arena).
 */
export function xaAirRtW1dVecMakeRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_vec_make_slow",
      [[sym("n"), sym("i64")], [sym("init"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), [sym("shr"), sym("n"), 6n], 1n]]
      ],
      [
        sym("let*"),
        [
          [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("shl"), sym("n"), 3n]]],
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("init")]],
          [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
          [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
          [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("p"), 16n]]],
          [sym("k"), sym("i64"), sym("n")]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 104n]],
        [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
        [
          sym("while"),
          [sym(">"), sym("k"), 0n],
          [sym("store"), sym("i64"), sym("dp"), 0n, sym("wi")],
          [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 8n]],
          [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym(">"), sym("n"), 0n],
            [sym("u<"), [sym("-"), [sym("and"), sym("wi"), 7n], 1n], 6n],
            [
              sym("or"),
              [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
              [sym("u>="), [sym("-"), sym("p"), sym("ns")], [sym("-"), sym("ne"), sym("ns")]]
            ]
          ],
          [sym("call-void"), "rt_rem_slot", [sym("+"), sym("p"), 16n], sym("wi")]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_vec_make",
      [[sym("n_v"), sym("val")], [sym("init"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("wn"), sym("i64"), [sym("val->i64"), sym("n_v")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wn"), 7n], 0n],
          [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [
          sym("let"),
          [[sym("n"), sym("i64"), [sym("sar"), sym("wn"), 3n]]],
          [sym("if"), [sym("u>"), sym("n"), 33554432n], [sym("tailcall"), "rt_w1d_err_vsz_val", 33554432n]],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n]
            ],
            [sym("tailcall"), "rt_w1d_vec_make_slow", sym("n"), sym("init")]
          ],
          [
            sym("let*"),
            [
              [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("shl"), sym("n"), 3n]]],
              [sym("cur"), sym("i64"), [sym("hp-get")]],
              [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), sym("totb")]],
              [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("u<"), sym("nxt"), sym("cur")],
                [sym("u>"), sym("nxt"), [sym("hl-get")]],
                [
                  sym("u>="),
                  [sym("-"), sym("cur"), sym("ns")],
                  [sym("-"), [sym("tc-load"), sym("nursery-end")], sym("ns")]
                ]
              ],
              [sym("tailcall"), "rt_w1d_vec_make_slow", sym("n"), sym("init")]
            ],
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]],
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]]],
                [sym("wi"), sym("i64"), [sym("val->i64"), sym("init")]],
                [sym("k"), sym("i64"), [sym("shr"), sym("n"), 3n]]
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 104n]],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
              [
                sym("while"),
                [sym(">"), sym("k"), 0n],
                [sym("store"), sym("i64"), sym("dp"), 0n, sym("wi")],
                [sym("store"), sym("i64"), sym("dp"), 8n, sym("wi")],
                [sym("store"), sym("i64"), sym("dp"), 16n, sym("wi")],
                [sym("store"), sym("i64"), sym("dp"), 24n, sym("wi")],
                [sym("store"), sym("i64"), sym("dp"), 32n, sym("wi")],
                [sym("store"), sym("i64"), sym("dp"), 40n, sym("wi")],
                [sym("store"), sym("i64"), sym("dp"), 48n, sym("wi")],
                [sym("store"), sym("i64"), sym("dp"), 56n, sym("wi")],
                [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 64n]],
                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
              ],
              [sym("set!"), sym("k"), [sym("and"), sym("n"), 7n]],
              [
                sym("while"),
                [sym(">"), sym("k"), 0n],
                [sym("store"), sym("i64"), sym("dp"), 0n, sym("wi")],
                [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 8n]],
                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5n]]]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Windows x64 one-row gather-dot loop of rt_w1d_f32_dots (src/xa_air_rt_w1_data_bytes.aln, kept here for that file's
 * size cap): Win64 allocates only xmm0..xmm5, so the x86-64 arm's eight 8-lane accumulators spill and a spilled
 * 256-bit value has no lowering. Each row keeps its own two accumulators (the same 16 canonical lanes, f64 reduction
 * xa-air-rt-w1d-f32-red-x64 and unfused tail), so every result is bit-identical to the x86-64 arm.
 */
export function xaAirRtW1dF32DotsWin(): unknown {
  return [
    sym("windows"),
    [
      sym("let"),
      [
        [
          sym("has"),
          sym("i64"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n]
        ],
        [sym("rb4"), sym("i64"), [sym("shl"), sym("rs"), 2n]],
        [sym("lim16"), sym("i64"), [sym("and"), sym("dim"), -16n]],
        [sym("i"), sym("i64"), 0n]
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
          xaAirRtW1dF32RedX64(sym("a0"), sym("a1"), sym("da")),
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
  ];
}


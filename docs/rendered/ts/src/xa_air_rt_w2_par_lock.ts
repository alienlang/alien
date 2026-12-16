// [Alien pure view (ts) | 26 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/** Compact Wave 2 parallel lock, channel, and codec routines (part 1). */
// local
function xaAirRtW2pLockG1(): unknown {
  return [[
    sym("routine"),
    "rt_spin_lock",
    [[sym("lock_ptr"), sym("i64")]],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard"), sym("no-tc")],
    [
      sym("let"),
      [[sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("lock_ptr")]]],
      [sym("if"), [sym("=="), [sym("xchg"), sym("i64"), sym("lp"), 0n, 1n], 0n], [sym("ret")]],
      [
        sym("while"),
        [sym("=="), 1n, 1n],
        [sym("while"), [sym("!="), [sym("load-acq"), sym("i64"), sym("lp"), 0n], 0n], [sym("spin-hint")]],
        [sym("if"), [sym("=="), [sym("xchg"), sym("i64"), sym("lp"), 0n, 1n], 0n], [sym("ret")]]
      ]
    ]
  ], [
    sym("routine"),
    "rt_spin_unlock",
    [[sym("lock_ptr"), sym("i64")]],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard")],
    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("lock_ptr")], 0n, 0n]
  ], [
    sym("routine"),
    "rt_w2p_tc_lock_set",
    [[sym("bit"), sym("i64")]],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 432n]]]],
      [
        sym("store"),
        sym("i64"),
        sym("lp"),
        0n,
        [sym("or"), [sym("load"), sym("i64"), sym("lp"), 0n], sym("bit")]
      ]
    ]
  ], [
    sym("routine"),
    "rt_w2p_tc_lock_clr",
    [[sym("bit"), sym("i64")]],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 432n]]]],
      [
        sym("store"),
        sym("i64"),
        sym("lp"),
        0n,
        [sym("and"), [sym("load"), sym("i64"), sym("lp"), 0n], [sym("xor"), -1n, sym("bit")]]
      ]
    ]
  ], [sym("routine"), "rt_perm_alloc_try", [[sym("nbytes"), sym("i64")]], sym("i64"), [sym("if"), [sym("u>"), sym("nbytes"), 536870912n], [sym("ret"), 0n]], [
    sym("$x8"),
    [
      sym("sz"),
      [sym("if"), [sym("<="), sym("nbytes"), 0n], 8n, [sym("and"), [sym("+"), sym("nbytes"), 7n], -8n]],
      sym("tc"),
      [sym("tc-load"), sym("base")],
      sym("sb"),
      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n]
    ],
    [
      sym("if"),
      [sym("and"), [sym("!="), sym("sb"), 2n], [sym("u<="), sym("sz"), 4096n]],
      [
        sym("$x9"),
        [
          sym("tp"),
          [sym("$x6"), [sym("+"), sym("tc"), 69936n], 0n],
          sym("te"),
          [sym("$x6"), [sym("+"), sym("tc"), 69944n], 0n]
        ],
        [
          sym("$x11"),
          [
            sym("and"),
            [sym("u<="), sym("tp"), sym("te")],
            [sym("u<="), sym("sz"), [sym("-"), sym("te"), sym("tp")]]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 69936n]],
            0n,
            [sym("+"), sym("tp"), sym("sz")]
          ],
          [sym("ret"), sym("tp")]
        ],
        [
          sym("let*"),
          [
            [sym("laddr"), sym("i64"), [sym("sym-addr"), "rt_perm_lock"]],
            [sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("laddr")]],
            [sym("tlp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 432n]]]
          ],
          [
            sym("if"),
            [sym("!="), [sym("xchg"), sym("i64"), sym("lp"), 0n, 1n], 0n],
            [sym("call-void"), "rt_spin_lock", sym("laddr")]
          ],
          [
            sym("store"),
            sym("i64"),
            sym("tlp"),
            0n,
            [sym("or"), [sym("load"), sym("i64"), sym("tlp"), 0n], 1n]
          ],
          [
            sym("let*"),
            [
              [sym("pp_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_ptr"]]],
              [sym("pe_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_end"]]],
              [
                sym("$x2"),
                sym("p"),
                [sym("load"), sym("i64"), sym("pp_addr"), 0n],
                sym("pend"),
                [sym("load"), sym("i64"), sym("pe_addr"), 0n]
              ]
            ],
            [
              sym("if"),
              [sym("u>"), [sym("+"), sym("p"), 32768n], sym("pend")],
              [
                sym("let"),
                [[sym("hp_i"), sym("i64"), 0n], [sym("slab_sz"), sym("i64"), 8388608n]],
                [
                  sym("impl"),
                  [sym("static"), [sym("progn")]],
                  [
                    sym("portable"),
                    [
                      sym("progn"),
                      [sym("set!"), sym("hp_i"), [sym("sym-addr"), "rt_perm_chunk_head"]],
                      [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hp_i")], 0n], 0n],
                        [sym("set!"), sym("slab_sz"), 65536n]
                      ]
                    ]
                  ]
                ],
                [
                  sym("$x9"),
                  [sym("m"), [sym("sys"), sym("mmap"), 0n, sym("slab_sz"), 3n, 34n, -1n, 0n]],
                  [
                    sym("$x11"),
                    [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
                    [
                      sym("store"),
                      sym("i64"),
                      sym("tlp"),
                      0n,
                      [sym("and"), [sym("load"), sym("i64"), sym("tlp"), 0n], -2n]
                    ],
                    [sym("store-rel"), sym("i64"), sym("lp"), 0n, 0n],
                    [sym("ret"), 0n]
                  ],
                  [
                    sym("impl"),
                    [
                      sym("static"),
                      [sym("$x10"), sym("p"), sym("m"), sym("pend"), [sym("+"), sym("m"), sym("slab_sz")]],
                      [sym("store"), sym("i64"), sym("pe_addr"), 0n, sym("pend")]
                    ],
                    [
                      sym("portable"),
                      [
                        sym("let"),
                        [[sym("hp_addr"), sym("ptr"), [sym("i64->ptr"), sym("hp_i")]]],
                        [
                          sym("$x3"),
                          [sym("i64->ptr"), sym("m")],
                          0n,
                          [sym("load"), sym("i64"), sym("hp_addr"), 0n],
                          8n,
                          sym("slab_sz")
                        ],
                        [sym("store"), sym("i64"), sym("hp_addr"), 0n, sym("m")]
                      ],
                      [
                        sym("$x10"),
                        sym("p"),
                        [sym("+"), sym("m"), 16n],
                        sym("pend"),
                        [sym("+"), sym("m"), sym("slab_sz")]
                      ],
                      [sym("store"), sym("i64"), sym("pe_addr"), 0n, sym("pend")]
                    ]
                  ]
                ]
              ]
            ],
            [sym("store"), sym("i64"), sym("pp_addr"), 0n, [sym("+"), sym("p"), 32768n]],
            [
              sym("store"),
              sym("i64"),
              sym("tlp"),
              0n,
              [sym("and"), [sym("load"), sym("i64"), sym("tlp"), 0n], -2n]
            ],
            [sym("store-rel"), sym("i64"), sym("lp"), 0n, 0n],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 69936n]],
              0n,
              [sym("+"), sym("p"), sym("sz")]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 69944n]],
              0n,
              [sym("+"), sym("p"), 32768n]
            ],
            [sym("ret"), sym("p")]
          ]
        ]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("sb"), 2n],
      [
        sym("$x8"),
        [
          sym("cur_hp"),
          [sym("hp-get")],
          sym("sbhp"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n],
          sym("used"),
          [sym("if"), [sym("u>"), sym("cur_hp"), sym("sbhp")], [sym("-"), sym("cur_hp"), sym("sbhp")], 0n],
          sym("mlft"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("u>"), sym("used"), sym("mlft")],
            [sym("u>"), sym("sz"), [sym("-"), sym("mlft"), sym("used")]]
          ],
          [sym("progn"), [sym("call-void"), "rt_sandbox_mem_err"], [sym("ret"), 0n]]
        ],
        [
          sym("$x8"),
          [
            sym("nrem"),
            [sym("-"), [sym("-"), sym("mlft"), sym("used")], sym("sz")],
            sym("orig_hl"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368n]], 0n],
            sym("avail"),
            [
              sym("if"),
              [sym("u>="), sym("orig_hl"), sym("cur_hp")],
              [sym("-"), sym("orig_hl"), sym("cur_hp")],
              0n
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n, sym("nrem")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n, sym("cur_hp")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416n]], 0n, sym("cur_hp")],
          [
            sym("hl-set"),
            [
              sym("if"),
              [sym("u<"), sym("nrem"), sym("avail")],
              [sym("+"), sym("cur_hp"), sym("nrem")],
              sym("orig_hl")
            ]
          ]
        ]
      ]
    ],
    [
      sym("let*"),
      [
        [sym("laddr"), sym("i64"), [sym("sym-addr"), "rt_perm_lock"]],
        [sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("laddr")]],
        [sym("tlp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 432n]]]
      ],
      [
        sym("if"),
        [sym("!="), [sym("xchg"), sym("i64"), sym("lp"), 0n, 1n], 0n],
        [sym("call-void"), "rt_spin_lock", sym("laddr")]
      ],
      [
        sym("store"),
        sym("i64"),
        sym("tlp"),
        0n,
        [sym("or"), [sym("load"), sym("i64"), sym("tlp"), 0n], 1n]
      ],
      [
        sym("let*"),
        [
          [sym("pp_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_ptr"]]],
          [sym("pe_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_end"]]],
          [
            sym("$x2"),
            sym("p"),
            [sym("load"), sym("i64"), sym("pp_addr"), 0n],
            sym("pend"),
            [sym("load"), sym("i64"), sym("pe_addr"), 0n]
          ]
        ],
        [
          sym("if"),
          [sym("u>"), [sym("+"), sym("p"), sym("sz")], sym("pend")],
          [
            sym("$x8"),
            [
              sym("need"),
              [sym("+"), sym("sz"), 16n],
              sym("chunk"),
              [
                sym("if"),
                [sym("u<"), sym("need"), 8388608n],
                8388608n,
                [sym("and"), [sym("+"), sym("need"), 4095n], -4096n]
              ],
              sym("m"),
              [sym("sys"), sym("mmap"), 0n, sym("chunk"), 3n, 34n, -1n, 0n]
            ],
            [
              sym("$x11"),
              [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
              [
                sym("store"),
                sym("i64"),
                sym("tlp"),
                0n,
                [sym("and"), [sym("load"), sym("i64"), sym("tlp"), 0n], -2n]
              ],
              [sym("store-rel"), sym("i64"), sym("lp"), 0n, 0n],
              [sym("ret"), 0n]
            ],
            [
              sym("impl"),
              [
                sym("static"),
                [sym("set!"), sym("p"), sym("m")],
                [sym("set!"), sym("pend"), [sym("+"), sym("m"), sym("chunk")]],
                [sym("store"), sym("i64"), sym("pe_addr"), 0n, sym("pend")]
              ],
              [
                sym("portable"),
                [
                  sym("let"),
                  [[sym("hp_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_chunk_head"]]]],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("m")],
                    0n,
                    [sym("load"), sym("i64"), sym("hp_addr"), 0n]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 8n, sym("chunk")],
                  [sym("store"), sym("i64"), sym("hp_addr"), 0n, sym("m")]
                ],
                [sym("set!"), sym("p"), [sym("+"), sym("m"), 16n]],
                [sym("set!"), sym("pend"), [sym("+"), sym("m"), sym("chunk")]],
                [sym("store"), sym("i64"), sym("pe_addr"), 0n, sym("pend")]
              ]
            ]
          ]
        ],
        [sym("store"), sym("i64"), sym("pp_addr"), 0n, [sym("+"), sym("p"), sym("sz")]],
        [
          sym("store"),
          sym("i64"),
          sym("tlp"),
          0n,
          [sym("and"), [sym("load"), sym("i64"), sym("tlp"), 0n], -2n]
        ],
        [sym("store-rel"), sym("i64"), sym("lp"), 0n, 0n],
        [sym("ret"), sym("p")]
      ]
    ]
  ]], [
    sym("routine"),
    "rt_perm_alloc",
    [[sym("nbytes"), sym("i64")]],
    sym("i64"),
    [
      sym("if"),
      [sym("u>"), sym("nbytes"), 536870912n],
      [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n]]
    ],
    [
      sym("$x9"),
      [sym("p"), [sym("call"), "rt_perm_alloc_try", sym("nbytes")]],
      [
        sym("if"),
        [sym("=="), sym("p"), 0n],
        [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0n]]
      ],
      [sym("ret"), sym("p")]
    ]
  ], [
    sym("routine"),
    "rt_w2p_alloc_local_id",
    null,
    sym("i64"),
    [
      sym("let"),
      [[sym("ap"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_next_local_id"]]]],
      [
        sym("while"),
        [sym("=="), 1n, 1n],
        [
          sym("$x8"),
          [
            sym("cur"),
            [sym("load-acq"), sym("i64"), sym("ap"), 0n],
            sym("base"),
            [sym("if"), [sym("<"), sym("cur"), 2n], 2n, sym("cur")],
            sym("nxt"),
            [sym("+"), sym("base"), 1n]
          ],
          [
            sym("let-mv"),
            [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
            [sym("cas"), sym("i64"), sym("ap"), 0n, sym("cur"), sym("nxt")],
            [sym("if"), sym("ok"), [sym("ret"), sym("base")]]
          ]
        ]
      ],
      [sym("ret"), 0n]
    ]
  ], [
    sym("routine"),
    "rt_w2p_semi_sz",
    null,
    sym("i64"),
    [
      sym("$x9"),
      [sym("s"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_semi_size"]], 0n]],
      [sym("ret"), [sym("if"), [sym("<="), sym("s"), 0n], 33554432n, sym("s")]]
    ]
  ]];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (part 2). */
// local
function xaAirRtW2pLockG2(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_sym_find_range",
      [
        [
          sym("$x7"),
          sym("cur_in"),
          sym("stop"),
          sym("src_bytes"),
          sym("slen"),
          sym("h"),
          sym("downcase_src")
        ]
      ],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("m80"),
          -9187201950435737472n,
          sym("c3f"),
          4557430888798830399n,
          sym("c25"),
          2676586395008836901n,
          sym("cur"),
          sym("cur_in")
        ],
        [
          sym("while"),
          [sym("and"), [sym("!="), sym("cur"), 0n], [sym("!="), sym("cur"), sym("stop")]],
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], sym("h")],
            [
              sym("let*"),
              [
                [sym("nv"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("cur")], 8n]],
                [
                  sym("$x2"),
                  sym("no"),
                  [sym("-"), [sym("val->i64"), sym("nv")], 2n],
                  sym("nl"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8n]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("nl"), sym("slen")],
                [
                  sym("$x9"),
                  [sym("sb"), [sym("+"), sym("no"), 16n], sym("k"), 0n, sym("ok"), 1n],
                  [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("k"), 8n], sym("slen")],
                    [
                      sym("$x9"),
                      [
                        sym("q1"),
                        [sym("$x6"), [sym("+"), sym("src_bytes"), sym("k")], 0n],
                        sym("q2"),
                        [sym("$x6"), [sym("+"), sym("sb"), sym("k")], 0n]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("q1"), sym("q2")],
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("!="), sym("downcase_src"), 0n],
                            [sym("=="), [sym("and"), sym("q1"), sym("m80")], 0n]
                          ],
                          [
                            sym("$x9"),
                            [
                              sym("up"),
                              [
                                sym("and"),
                                [sym("xor"), [sym("+"), sym("q1"), sym("c3f")], [sym("+"), sym("q1"), sym("c25")]],
                                sym("m80")
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("!="), [sym("or"), sym("q1"), [sym("shr"), sym("up"), 2n]], sym("q2")],
                              [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                            ]
                          ],
                          [
                            sym("$x13"),
                            sym("downcase_src"),
                            [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]],
                            [sym("break")]
                          ]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                  ],
                  [
                    sym("$x12"),
                    sym("ok"),
                    [
                      sym("while"),
                      [sym("<"), sym("k"), sym("slen")],
                      [
                        sym("$x9"),
                        [
                          sym("c1"),
                          [sym("$x5"), [sym("i64->ptr"), sym("src_bytes")], sym("k")],
                          sym("c2"),
                          [sym("$x5"), [sym("i64->ptr"), sym("sb")], sym("k")]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("c1"), sym("c2")],
                          [
                            sym("if"),
                            [
                              sym("or"),
                              [sym("=="), sym("downcase_src"), 0n],
                              [sym("u>="), [sym("-"), sym("c1"), 65n], 26n],
                              [sym("!="), [sym("+"), sym("c1"), 32n], sym("c2")]
                            ],
                            [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                          ]
                        ],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("ok"), 0n],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 3n]]]
                  ]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
        ],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_sym_find_bucket",
      [[sym("$x7"), sym("bkt"), sym("src_bytes"), sym("slen"), sym("h"), sym("downcase_src")]],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("bkts"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n],
          sym("cur"),
          [
            sym("load-acq"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3n]]],
            0n
          ]
        ],
        [
          sym("tailcall"),
          "rt_w2p_sym_find_range",
          sym("cur"),
          0n,
          sym("src_bytes"),
          sym("slen"),
          sym("h"),
          sym("downcase_src")
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_copy_lower",
      [[sym("$x7"), sym("dst"), sym("buf"), sym("slen")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [
          sym("m80"),
          -9187201950435737472n,
          sym("c3f"),
          4557430888798830399n,
          sym("c25"),
          2676586395008836901n,
          sym("j"),
          0n
        ],
        [
          sym("while"),
          [sym("<="), [sym("+"), sym("j"), 8n], sym("slen")],
          [
            sym("$x9"),
            [sym("w"), [sym("$x6"), [sym("+"), sym("buf"), sym("j")], 0n]],
            [
              sym("$x13"),
              [sym("and"), sym("w"), sym("m80")],
              [
                sym("let"),
                [
                  [
                    sym("up"),
                    sym("i64"),
                    [
                      sym("and"),
                      [sym("xor"), [sym("+"), sym("w"), sym("c3f")], [sym("+"), sym("w"), sym("c25")]],
                      sym("m80")
                    ]
                  ]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("dst"), sym("j")]],
                  0n,
                  [sym("or"), sym("w"), [sym("shr"), sym("up"), 2n]]
                ]
              ],
              [
                sym("$x9"),
                [sym("e8"), [sym("+"), sym("j"), 8n], sym("k"), sym("j")],
                [
                  sym("while"),
                  [sym("<"), sym("k"), sym("e8")],
                  [
                    sym("$x9"),
                    [
                      sym("c"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("k")]]
                    ],
                    [
                      sym("if"),
                      [sym("u<"), [sym("-"), sym("c"), 65n], 26n],
                      [sym("set!"), sym("c"), [sym("+"), sym("c"), 32n]]
                    ],
                    [sym("$x4"), [sym("i64->ptr"), sym("dst")], sym("k"), sym("c")],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                  ]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("j"), [sym("+"), sym("j"), 8n]]
        ],
        [
          sym("while"),
          [sym("<"), sym("j"), sym("slen")],
          [
            sym("$x9"),
            [sym("c"), [sym("$x5"), [sym("i64->ptr"), sym("buf")], sym("j")]],
            [
              sym("if"),
              [sym("u<"), [sym("-"), sym("c"), 65n], 26n],
              [sym("set!"), sym("c"), [sym("+"), sym("c"), 32n]]
            ],
            [sym("$x4"), [sym("i64->ptr"), sym("dst")], sym("j"), sym("c")],
            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_perm_sym_str_ptr",
      [[sym("$x7"), sym("buf"), sym("slen")]],
      sym("i64"),
      [
        sym("let*"),
        [
          [
            sym("$x2"),
            sym("stot"),
            [sym("and"), [sym("+"), [sym("+"), 16n, sym("slen")], 8n], -8n],
            sym("sp"),
            [sym("call"), "rt_perm_alloc", sym("stot")]
          ],
          [sym("spp"), sym("ptr"), [sym("i64->ptr"), sym("sp")]]
        ],
        [sym("if"), [sym("=="), sym("sp"), 0n], [sym("ret"), 0n]],
        [sym("$x3"), sym("spp"), 0n, [sym("$x28"), sym("stot"), 8n, 16n], 8n, sym("slen")],
        [sym("call-void"), "rt_w2p_copy_lower", [sym("+"), sym("sp"), 16n], sym("buf"), sym("slen")],
        [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("sp"), 16n]], sym("slen"), 0n],
        [sym("ret"), sym("sp")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_perm_sym_str",
      [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("os3"), [sym("-"), [sym("val->i64"), sym("s")], 2n]],
        [sym("tailcall"), "rt_w2p_perm_sym_str_ptr", [sym("+"), sym("os3"), 16n], sym("slen")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_perm_alloc_sym",
      [[sym("tot"), sym("i64")]],
      sym("i64"),
      [
        sym("if"),
        [sym("u<="), sym("tot"), 64n],
        [
          sym("$x8"),
          [
            sym("tc"),
            [sym("tc-load"), sym("base")],
            sym("sb"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n]
          ],
          [
            sym("if"),
            [sym("!="), sym("sb"), 2n],
            [
              sym("$x8"),
              [
                sym("tp"),
                [sym("$x6"), [sym("+"), sym("tc"), 69936n], 0n],
                sym("te"),
                [sym("$x6"), [sym("+"), sym("tc"), 69944n], 0n],
                sym("ap"),
                [sym("and"), [sym("+"), sym("tp"), 63n], -64n]
              ],
              [
                sym("$x11"),
                [
                  sym("and"),
                  [sym("u>="), sym("ap"), sym("tp")],
                  [sym("u<="), [sym("+"), sym("ap"), 64n], sym("te")]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("tc"), 69936n]],
                  0n,
                  [sym("+"), sym("ap"), 64n]
                ],
                [sym("ret"), sym("ap")]
              ]
            ]
          ]
        ]
      ],
      [sym("tailcall"), "rt_perm_alloc", sym("tot")]
    ]
  ];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (part 3). */
// local
function xaAirRtW2pLockG3(): unknown {
  return [[
    sym("routine"),
    "rt_intern_buf_miss",
    [[sym("$x7"), sym("buf"), sym("n"), sym("bkt"), sym("h")]],
    sym("->"),
    [sym("val")],
    [
      sym("$x12"),
      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n],
      [
        sym("$x8"),
        [
          sym("bkts"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n],
          sym("slot_a"),
          [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3n]],
          sym("head0"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n]
        ],
        [
          sym("$x12"),
          sym("head0"),
          [
            sym("let"),
            [
              [
                sym("found"),
                sym("val"),
                [sym("call"), "rt_w2p_sym_find_range", sym("head0"), 0n, sym("buf"), sym("n"), sym("h"), 1n]
              ]
            ],
            [sym("if"), [sym("!="), [sym("val->i64"), sym("found")], 7n], [sym("ret"), sym("found")]]
          ]
        ],
        [
          sym("$x8"),
          [
            sym("stot"),
            [sym("and"), [sym("+"), [sym("+"), 16n, sym("n")], 8n], -8n],
            sym("np"),
            [sym("call"), "rt_w2p_perm_alloc_sym", [sym("+"), 32n, sym("stot")]]
          ],
          [sym("if"), [sym("=="), sym("np"), 0n], [sym("ret"), [null]]],
          [
            sym("$x9"),
            [sym("sp"), [sym("+"), sym("np"), 32n]],
            [sym("$x3"), [sym("i64->ptr"), sym("sp")], 0n, [sym("$x28"), sym("stot"), 8n, 16n], 8n, sym("n")],
            [sym("call-void"), "rt_w2p_copy_lower", [sym("+"), sym("sp"), 16n], sym("buf"), sym("n")],
            [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("sp"), 16n]], sym("n"), 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("np")], 0n, 8216n],
            [
              sym("store"),
              sym("val"),
              [sym("i64->ptr"), sym("np")],
              8n,
              [sym("i64->val"), [sym("or"), sym("sp"), 2n]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("np")], 16n, sym("h")],
            [
              sym("$x9"),
              [sym("head"), sym("head0"), sym("checked"), sym("head0")],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [
                  sym("if"),
                  [sym("!="), sym("head"), sym("checked")],
                  [
                    sym("let"),
                    [
                      [
                        sym("f2"),
                        sym("val"),
                        [
                          sym("call"),
                          "rt_w2p_sym_find_range",
                          sym("head"),
                          sym("checked"),
                          sym("buf"),
                          sym("n"),
                          sym("h"),
                          1n
                        ]
                      ]
                    ],
                    [sym("$x14"), [sym("!="), [sym("val->i64"), sym("f2")], 7n], sym("f2")],
                    [sym("set!"), sym("checked"), sym("head")]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("np")], 24n, sym("head")],
                [
                  sym("let-mv"),
                  [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                  [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n, sym("head"), sym("np")],
                  [sym("$x14"), sym("ok"), [sym("i64->val"), [sym("or"), sym("np"), 3n]]],
                  [sym("set!"), sym("head"), sym("old")]
                ]
              ]
            ],
            [sym("ret"), [null]]
          ]
        ]
      ]
    ],
    [
      sym("if"),
      [sym(">"), [sym("tc-load"), sym("arena-depth")], 0n],
      [
        sym("$x8"),
        [
          sym("stot"),
          [sym("and"), [sym("+"), [sym("+"), 16n, sym("n")], 8n], -8n],
          sym("np"),
          [sym("call"), "rt_w2p_perm_alloc_sym", [sym("+"), 32n, sym("stot")]]
        ],
        [sym("if"), [sym("=="), sym("np"), 0n], [sym("ret"), [null]]],
        [
          sym("let*"),
          [
            [sym("sp"), sym("i64"), [sym("+"), sym("np"), 32n]],
            [sym("spp"), sym("ptr"), [sym("i64->ptr"), sym("sp")]],
            [sym("npp"), sym("ptr"), [sym("i64->ptr"), sym("np")]],
            [
              sym("$x2"),
              sym("bkts"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n],
              sym("slot_a"),
              [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3n]],
              sym("head"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n]
            ]
          ],
          [sym("$x3"), sym("spp"), 0n, [sym("$x28"), sym("stot"), 8n, 16n], 8n, sym("n")],
          [sym("call-void"), "rt_w2p_copy_lower", [sym("+"), sym("sp"), 16n], sym("buf"), sym("n")],
          [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("sp"), 16n]], sym("n"), 0n],
          [sym("store"), sym("i64"), sym("npp"), 0n, 8216n],
          [sym("store"), sym("val"), sym("npp"), 8n, [sym("i64->val"), [sym("or"), sym("sp"), 2n]]],
          [sym("$x3"), sym("npp"), 16n, sym("h"), 24n, sym("head")],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n, sym("np")],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("np"), 3n]]]
        ]
      ]
    ],
    [
      sym("let"),
      [[sym("nm"), sym("val"), [sym("data"), "rt_d_empty"]]],
      [
        sym("if"),
        [sym(">"), sym("n"), 0n],
        [
          sym("if"),
          [sym("<="), sym("n"), 512n],
          [
            sym("let"),
            [[sym("tmp_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512n]]]],
            [sym("call-void"), "rt_w2p_copy_lower", sym("tmp_i"), sym("buf"), sym("n")],
            [sym("set!"), sym("nm"), [sym("call"), "rt_str_alloc", sym("n")]],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2n], 16n]],
              [sym("i64->ptr"), sym("tmp_i")],
              sym("n")
            ]
          ],
          [
            sym("progn"),
            [
              sym("$x9"),
              [
                sym("ns"),
                [sym("tc-load"), sym("nursery-start")],
                sym("ne"),
                [sym("tc-load"), sym("nursery-end")],
                sym("os"),
                [sym("tc-load"), sym("old-start")],
                sym("oe"),
                [sym("tc-load"), sym("old-end")]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [
                    sym("and"),
                    [sym("!="), sym("ns"), 0n],
                    [sym("u>="), sym("buf"), sym("ns")],
                    [sym("u<"), sym("buf"), sym("ne")]
                  ],
                  [
                    sym("and"),
                    [sym("!="), sym("os"), 0n],
                    [sym("u>="), sym("buf"), sym("os")],
                    [sym("u<"), sym("buf"), sym("oe")]
                  ]
                ],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_intern_heap"]]
              ]
            ],
            [sym("set!"), sym("nm"), [sym("call"), "rt_str_alloc", sym("n")]],
            [
              sym("call-void"),
              "rt_w2p_copy_lower",
              [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2n], 16n],
              sym("buf"),
              sym("n")
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32n]],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
          [
            sym("$x2"),
            sym("slot_a"),
            [
              sym("+"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n],
              [sym("shl"), sym("bkt"), 3n]
            ],
            sym("head"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n]
          ]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, 8216n],
        [sym("store"), sym("val"), sym("pp"), 8n, sym("nm")],
        [sym("$x3"), sym("pp"), 16n, sym("h"), 24n, sym("head")],
        [sym("call-void"), "rt_rem_slot", [sym("+"), sym("p"), 8n], [sym("val->i64"), sym("nm")]],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n, sym("p")],
        [sym("call-void"), "rt_w2p_sym_young", sym("bkt")],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 3n]]]
      ]
    ]
  ]];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (part 4). */
// local
function xaAirRtW2pLockG4(): unknown {
  return [[sym("routine"), "rt_w2p_enter_multicore", null, sym("->"), null, [
    sym("if"),
    [
      sym("!="),
      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n],
      0n
    ],
    [sym("ret")]
  ], [
    sym("$x9"),
    [sym("slk"), [sym("sym-addr"), "rt_sym_lock"], sym("sb_mc"), [sym("call"), "rt_w2s_freeze_enter"]],
    [sym("call-void"), "rt_spin_lock", sym("slk")],
    [sym("call-void"), "rt_w2p_tc_lock_set", 2n],
    [
      sym("$x11"),
      [
        sym("!="),
        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n],
        0n
      ],
      [sym("call-void"), "rt_w2p_tc_lock_clr", 2n],
      [sym("call-void"), "rt_spin_unlock", sym("slk")],
      [sym("tailcall"), "rt_w2s_freeze_leave", sym("sb_mc"), 0n]
    ],
    [
      sym("$x11"),
      [
        sym("and"),
        [sym("=="), [sym("tc-load"), sym("weak-sym-dirty")], 0n],
        [sym("=="), [sym("tc-load"), sym("weak-sym-head")], 0n]
      ],
      [
        sym("$x9"),
        [
          sym("bkts0"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n],
          sym("poff"),
          0n
        ],
        [
          sym("while"),
          [sym("<"), sym("poff"), 131072n],
          [
            sym("let"),
            [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bkts0"), sym("poff")]]]],
            [sym("store"), sym("i64"), sym("p"), 0n, [sym("load"), sym("i64"), sym("p"), 0n]]
          ],
          [sym("$x23"), sym("poff"), 4096n]
        ]
      ],
      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n, 1n],
      [sym("call-void"), "rt_w2p_tc_lock_clr", 2n],
      [sym("call-void"), "rt_spin_unlock", sym("slk")],
      [sym("tailcall"), "rt_w2s_freeze_leave", sym("sb_mc"), [sym("call"), "rt_w2s_freeze_chain_gc"]]
    ],
    [
      sym("$x9"),
      [
        sym("bkts"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n],
        sym("ns"),
        [sym("tc-load"), sym("nursery-start")],
        sym("ne"),
        [sym("tc-load"), sym("nursery-end")],
        sym("os"),
        [sym("tc-load"), sym("old-start")],
        sym("oe"),
        [sym("tc-load"), sym("old-end")],
        sym("need_gc"),
        0n,
        sym("bkt"),
        0n
      ],
      [
        sym("while"),
        [sym("<"), sym("bkt"), 16384n],
        [
          sym("$x8"),
          [
            sym("pa"),
            [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3n]],
            sym("cur"),
            [sym("$x6"), sym("pa"), 0n]
          ],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("let*"),
              [
                [
                  sym("$x2"),
                  sym("nxt"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n],
                  sym("h"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]
                ],
                [
                  sym("in_n"),
                  sym("b1"),
                  [
                    sym("and"),
                    [sym("!="), sym("ns"), 0n],
                    [sym("u>="), sym("cur"), sym("ns")],
                    [sym("u<"), sym("cur"), sym("ne")]
                  ]
                ],
                [
                  sym("in_o"),
                  sym("b1"),
                  [
                    sym("and"),
                    [sym("!="), sym("os"), 0n],
                    [sym("u>="), sym("cur"), sym("os")],
                    [sym("u<"), sym("cur"), sym("oe")]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("or"), sym("in_n"), sym("in_o")],
                [
                  sym("let*"),
                  [
                    [
                      sym("$x2"),
                      sym("nv"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n],
                      sym("fnv"),
                      [sym("call"), "rt_w1s_freeze_val", sym("nv")],
                      sym("np"),
                      [sym("call"), "rt_perm_alloc", 32n]
                    ],
                    [sym("npp"), sym("ptr"), [sym("i64->ptr"), sym("np")]]
                  ],
                  [
                    sym("$x12"),
                    sym("np"),
                    [
                      sym("progn"),
                      [sym("$x3"), sym("npp"), 0n, 8216n, 8n, sym("fnv"), 16n, sym("h"), 24n, sym("nxt")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0n, sym("np")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, [sym("or"), sym("np"), 1n]],
                      [sym("$x10"), sym("pa"), [sym("+"), sym("np"), 24n], sym("need_gc"), 1n]
                    ],
                    [sym("set!"), sym("pa"), [sym("+"), sym("cur"), 24n]]
                  ]
                ],
                [
                  sym("$x8"),
                  [
                    sym("nv"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n],
                    sym("fnv"),
                    [sym("call"), "rt_w1s_freeze_val", sym("nv")]
                  ],
                  [
                    sym("$x11"),
                    [sym("!="), sym("fnv"), sym("nv")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n, sym("fnv")],
                    [sym("set!"), sym("need_gc"), 1n]
                  ],
                  [sym("set!"), sym("pa"), [sym("+"), sym("cur"), 24n]]
                ]
              ],
              [sym("set!"), sym("cur"), sym("nxt")]
            ]
          ]
        ],
        [sym("$x23"), sym("bkt"), 1n]
      ],
      [
        sym("$x9"),
        [sym("wcur"), [sym("tc-load"), sym("weak-sym-head")]],
        [
          sym("while"),
          [sym("!="), sym("wcur"), 0n],
          [
            sym("let*"),
            [
              [
                sym("$x2"),
                sym("nxt"),
                [sym("$x6"), sym("wcur"), 24n],
                sym("h"),
                [sym("$x6"), sym("wcur"), 16n],
                sym("wbkt"),
                [sym("and"), sym("h"), 16383n]
              ],
              [
                sym("in_n"),
                sym("b1"),
                [
                  sym("and"),
                  [sym("!="), sym("ns"), 0n],
                  [sym("u>="), sym("wcur"), sym("ns")],
                  [sym("u<"), sym("wcur"), sym("ne")]
                ]
              ],
              [
                sym("in_o"),
                sym("b1"),
                [
                  sym("and"),
                  [sym("!="), sym("os"), 0n],
                  [sym("u>="), sym("wcur"), sym("os")],
                  [sym("u<"), sym("wcur"), sym("oe")]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("or"), sym("in_n"), sym("in_o")],
              [
                sym("let*"),
                [
                  [
                    sym("$x2"),
                    sym("nv"),
                    [sym("$x6"), sym("wcur"), 8n],
                    sym("fnv"),
                    [sym("call"), "rt_w1s_freeze_val", sym("nv")],
                    sym("np"),
                    [sym("call"), "rt_perm_alloc", 32n]
                  ],
                  [sym("npp"), sym("ptr"), [sym("i64->ptr"), sym("np")]],
                  [
                    sym("head"),
                    sym("i64"),
                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8n, 0n]
                  ]
                ],
                [
                  sym("$x12"),
                  sym("np"),
                  [
                    sym("progn"),
                    [sym("$x3"), sym("npp"), 0n, 8216n, 8n, sym("fnv"), 16n, sym("h"), 24n, sym("head")],
                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8n, 0n, sym("np")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wcur")], 0n, [sym("or"), sym("np"), 1n]],
                    [sym("set!"), sym("need_gc"), 1n]
                  ]
                ]
              ],
              [
                sym("$x8"),
                [
                  sym("nv"),
                  [sym("$x6"), sym("wcur"), 8n],
                  sym("fnv"),
                  [sym("call"), "rt_w1s_freeze_val", sym("nv")],
                  sym("head"),
                  [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8n, 0n]
                ],
                [sym("$x15"), [sym("!="), sym("fnv"), sym("nv")], sym("need_gc"), 1n],
                [sym("$x3"), [sym("i64->ptr"), sym("wcur")], 8n, sym("fnv"), 24n, sym("head")],
                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8n, 0n, sym("wcur")]
              ]
            ],
            [sym("set!"), sym("wcur"), sym("nxt")]
          ]
        ],
        [sym("tc-store"), sym("weak-sym-head"), 0n],
        [sym("call-void"), "rt_w2p_sym_young_clear"]
      ],
      [
        sym("$x9"),
        [sym("poff"), 0n],
        [
          sym("while"),
          [sym("<"), sym("poff"), 131072n],
          [
            sym("let"),
            [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bkts"), sym("poff")]]]],
            [sym("store"), sym("i64"), sym("p"), 0n, [sym("load"), sym("i64"), sym("p"), 0n]]
          ],
          [sym("$x23"), sym("poff"), 4096n]
        ]
      ],
      [
        sym("$x9"),
        [sym("tc_mc"), [sym("tc-load"), sym("base")]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc_mc"), 73712n]], 0n, -1n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc_mc"), 73720n]], 0n, -1n]
      ],
      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n, 1n],
      [sym("call-void"), "rt_w2p_tc_lock_clr", 2n],
      [sym("call-void"), "rt_spin_unlock", sym("slk")],
      [
        sym("$x9"),
        [sym("gc_mc"), [sym("or"), [sym("call"), "rt_w2s_freeze_chain_roots"], sym("need_gc")]],
        [
          sym("$x12"),
          sym("gc_mc"),
          [sym("progn"), [sym("tc-store"), sym("is-major"), 1n], [sym("call-void"), "rt_gc_entry"]]
        ],
        [sym("tailcall"), "rt_w2s_freeze_leave", sym("sb_mc"), sym("gc_mc")]
      ]
    ]
  ]]];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (part 5). */
// local
function xaAirRtW2pLockG5(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_alloc_thread_tc",
      [
        [
          sym("$x7"),
          sym("local_id"),
          sym("kind"),
          sym("nursery_sz"),
          sym("stack_guard"),
          sym("cap_base"),
          sym("cap_bump"),
          sym("cap_end")
        ]
      ],
      sym("i64"),
      [
        sym("$x9"),
        [sym("tc"), [sym("sys"), sym("mmap"), 0n, 131072n, 3n, 34n, -1n, 0n]],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("tc"), 0n], [sym("u>"), sym("tc"), -4096n]],
          [sym("ret"), 0n]
        ],
        [
          sym("$x9"),
          [
            sym("ns"),
            0n,
            sym("ne"),
            0n,
            sym("os"),
            sym("cap_base"),
            sym("oe"),
            sym("cap_end"),
            sym("ob"),
            sym("cap_bump"),
            sym("rb"),
            0n,
            sym("rcap"),
            0n
          ],
          [
            sym("$x11"),
            [sym(">"), sym("nursery_sz"), 0n],
            [sym("set!"), sym("ns"), [sym("sys"), sym("mmap"), 0n, sym("nursery_sz"), 3n, 34n, -1n, 0n]],
            [
              sym("$x11"),
              [sym("or"), [sym("<="), sym("ns"), 0n], [sym("u>"), sym("ns"), -4096n]],
              [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
              [sym("ret"), 0n]
            ],
            [sym("set!"), sym("ne"), [sym("+"), sym("ns"), sym("nursery_sz")]],
            [
              sym("$x9"),
              [sym("rbytes"), [sym("if"), [sym("=="), sym("kind"), 2n], 16384n, 4096n]],
              [
                sym("$x10"),
                sym("rcap"),
                [sym("shr"), sym("rbytes"), 3n],
                sym("rb"),
                [sym("sys"), sym("mmap"), 0n, sym("rbytes"), 3n, 34n, -1n, 0n]
              ],
              [
                sym("$x11"),
                [sym("or"), [sym("<="), sym("rb"), 0n], [sym("u>"), sym("rb"), -4096n]],
                [sym("sys-void"), sym("munmap"), sym("ns"), sym("nursery_sz")],
                [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                [sym("ret"), 0n]
              ]
            ]
          ],
          [
            sym("let"),
            [
              [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]],
              [
                sym("nid"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
              ]
            ],
            [
              sym("$x3"),
              sym("tp"),
              0n,
              sym("tc"),
              8n,
              [sym("or"), [sym("shl"), sym("nid"), 32n], [sym("and"), sym("local_id"), 4294967295n]],
              16n,
              sym("ns"),
              24n,
              sym("ne"),
              32n,
              sym("nursery_sz"),
              40n,
              sym("os"),
              48n,
              sym("oe"),
              56n,
              sym("ob"),
              64n,
              0n,
              72n,
              0n
            ],
            [
              sym("$x9"),
              [sym("fb_nsz"), sym("nursery_sz")],
              [
                sym("if"),
                [sym("<="), sym("fb_nsz"), 0n],
                [
                  sym("$x9"),
                  [sym("s"), [sym("call"), "rt_w2p_semi_sz"]],
                  [sym("set!"), sym("fb_nsz"), [sym("if"), [sym("u>"), sym("s"), 2097152n], 2097152n, sym("s")]]
                ]
              ],
              [sym("store"), sym("i64"), sym("tp"), 80n, sym("fb_nsz")]
            ],
            [sym("$x3"), sym("tp"), 120n, sym("rb"), 136n, sym("rcap")],
            [sym("store"), sym("val"), sym("tp"), 232n, [null]],
            [sym("store"), sym("val"), sym("tp"), 240n, [null]],
            [sym("store"), sym("val"), sym("tp"), 248n, [null]],
            [sym("store"), sym("val"), sym("tp"), 256n, [null]],
            [sym("$x3"), sym("tp"), 272n, sym("kind"), 504n, sym("stack_guard")],
            [sym("store"), sym("val"), sym("tp"), 65480n, [null]],
            [sym("store"), sym("i64"), sym("tp"), 69648n, 0n],
            [sym("ret"), sym("tc")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_dead_push",
      [[sym("$x7"), sym("sbase"), sym("ssz"), sym("tc"), sym("tid")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("node"), [sym("call"), "rt_perm_alloc_try", 40n]],
        [
          sym("$x12"),
          sym("node"),
          [
            sym("let"),
            [
              [sym("np"), sym("ptr"), [sym("i64->ptr"), sym("node")]],
              [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_dead_thr_lock"]],
              [sym("hd_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
            ],
            [sym("$x3"), sym("np"), 0n, sym("sbase"), 8n, sym("ssz"), 16n, sym("tc"), 24n, sym("tid")],
            [sym("call-void"), "rt_spin_lock", sym("lk")],
            [sym("store"), sym("i64"), sym("np"), 32n, [sym("load"), sym("i64"), sym("hd_addr"), 0n]],
            [sym("store"), sym("i64"), sym("hd_addr"), 0n, sym("node")],
            [sym("call-void"), "rt_spin_unlock", sym("lk")]
          ]
        ]
      ],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("linux"),
          [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n, -1n],
          [sym("ret")]
        ],
        [
          sym("apple"),
          [
            sym("if"),
            [sym("<"), sym("tid"), 0n],
            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n, -1n]
          ],
          [sym("ret")]
        ],
        [
          sym("android"),
          [
            sym("if"),
            [sym("<"), sym("tid"), 0n],
            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n, -1n]
          ],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_tid_dead_p",
      [[sym("tid"), sym("i64")]],
      sym("i64"),
      [sym("$x13"), sym("tid"), [sym("ret"), 0n]],
      [
        sym("impl"),
        [sym("static"), [sym("progn")]],
        [sym("linux"), [sym("ret"), [sym("call"), "rt_pal_thread_tryjoin", sym("tid")]]]
      ],
      [
        sym("let"),
        [
          [sym("pbuf"), sym("ptr"), [sym("alloca"), 64n]],
          [sym("pfx"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_w2p_proc_task"]]]]
        ],
        [sym("memcpy"), sym("pbuf"), sym("pfx"), 16n],
        [
          sym("let"),
          [
            [sym("tmp"), sym("ptr"), [sym("alloca"), 32n]],
            [sym("$x2"), sym("u"), sym("tid"), sym("len_d"), 0n]
          ],
          [
            sym("while"),
            [sym(">"), sym("u"), 0n],
            [sym("$x4"), sym("tmp"), sym("len_d"), [sym("+"), [sym("urem"), sym("u"), 10n], 48n]],
            [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10n]],
            [sym("$x23"), sym("len_d"), 1n]
          ],
          [
            sym("let"),
            [[sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("len_d")],
              [
                sym("store"),
                sym("i8"),
                sym("pbuf"),
                [sym("+"), 16n, sym("i")],
                [sym("load"), sym("i8"), sym("tmp"), [sym("-"), [sym("-"), sym("len_d"), 1n], sym("i")]]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("$x4"), sym("pbuf"), [sym("+"), 16n, sym("len_d")], 0n],
          [
            sym("$x9"),
            [sym("fd"), [sym("sys"), sym("openat"), -100n, [sym("ptr->i64"), sym("pbuf")], 0n, 0n]],
            [
              sym("if"),
              [sym(">="), sym("fd"), 0n],
              [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), 0n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("fd"), -2n],
              [
                sym("$x9"),
                [
                  sym("dfd"),
                  [sym("sys"), sym("openat"), -100n, [sym("val->i64"), [sym("data"), "rt_d_w2p_proc_task"]], 0n, 0n]
                ],
                [
                  sym("$x11"),
                  [sym(">="), sym("dfd"), 0n],
                  [sym("sys-void"), sym("close"), sym("dfd")],
                  [sym("ret"), 1n]
                ]
              ]
            ],
            [sym("ret"), 0n]
          ]
        ]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (part 6). */
// local
function xaAirRtW2pLockG6(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_reap_dead_threads",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("static"), [sym("progn")]],
        [sym("portable"), [sym("call-void"), "rt_lib_drain_orphans"]]
      ],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_dead_thr_lock"]],
          [sym("hd_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
        ],
        [sym("$x13"), [sym("load-acq"), sym("i64"), sym("hd_addr"), 0n], [sym("ret")]],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("$x9"),
          [sym("list"), [sym("load"), sym("i64"), sym("hd_addr"), 0n]],
          [sym("store"), sym("i64"), sym("hd_addr"), 0n, 0n],
          [sym("call-void"), "rt_spin_unlock", sym("lk")],
          [
            sym("$x9"),
            [sym("keep"), 0n, sym("cur"), sym("list")],
            [
              sym("while"),
              [sym("!="), sym("cur"), 0n],
              [
                sym("$x9"),
                [
                  sym("nxt"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n],
                  sym("tid"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]
                ],
                [
                  sym("impl"),
                  [
                    sym("apple"),
                    [
                      sym("if"),
                      [
                        sym("!="),
                        [
                          sym("load-acq"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], 192n]],
                          0n
                        ],
                        0n
                      ],
                      [
                        sym("$x9"),
                        [
                          sym("sb"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n],
                          sym("ssz"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n],
                          sym("tc"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]
                        ],
                        [sym("call-void"), "rt_pal_thread_join", sym("tid")],
                        [
                          sym("if"),
                          [sym("and"), [sym("!="), sym("sb"), 0n], [sym(">"), sym("ssz"), 0n]],
                          [sym("sys-void"), sym("munmap"), sym("sb"), sym("ssz")]
                        ],
                        [sym("if"), [sym("!="), sym("tc"), 0n], [sym("sys-void"), sym("munmap"), sym("tc"), 131072n]]
                      ],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n, sym("keep")],
                        [sym("set!"), sym("keep"), sym("cur")]
                      ]
                    ]
                  ],
                  [
                    sym("android"),
                    [
                      sym("if"),
                      [
                        sym("!="),
                        [
                          sym("load-acq"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], 192n]],
                          0n
                        ],
                        0n
                      ],
                      [
                        sym("$x9"),
                        [
                          sym("sb"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n],
                          sym("ssz"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n],
                          sym("tc"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]
                        ],
                        [sym("if"), [sym("<"), sym("tid"), 0n], [sym("call-void"), "rt_pal_thread_join", sym("tid")]],
                        [
                          sym("if"),
                          [sym("and"), [sym("!="), sym("sb"), 0n], [sym(">"), sym("ssz"), 0n]],
                          [sym("sys-void"), sym("munmap"), sym("sb"), sym("ssz")]
                        ],
                        [sym("if"), [sym("!="), sym("tc"), 0n], [sym("sys-void"), sym("munmap"), sym("tc"), 131072n]]
                      ],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n, sym("keep")],
                        [sym("set!"), sym("keep"), sym("cur")]
                      ]
                    ]
                  ],
                  [
                    sym("portable"),
                    [
                      sym("if"),
                      [sym("!="), [sym("call"), "rt_w2p_tid_dead_p", sym("tid")], 0n],
                      [
                        sym("$x9"),
                        [
                          sym("sb"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n],
                          sym("ssz"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n],
                          sym("tc"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]
                        ],
                        [
                          sym("if"),
                          [sym("and"), [sym("!="), sym("sb"), 0n], [sym(">"), sym("ssz"), 0n]],
                          [sym("sys-void"), sym("munmap"), sym("sb"), sym("ssz")]
                        ],
                        [sym("if"), [sym("!="), sym("tc"), 0n], [sym("sys-void"), sym("munmap"), sym("tc"), 131072n]]
                      ],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n, sym("keep")],
                        [sym("set!"), sym("keep"), sym("cur")]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("cur"), sym("nxt")]
              ]
            ],
            [
              sym("$x12"),
              sym("keep"),
              [
                sym("progn"),
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                  sym("$x9"),
                  [sym("tail"), sym("keep")],
                  [
                    sym("while"),
                    [sym("!="), [sym("$x6"), sym("tail"), 32n], 0n],
                    [sym("set!"), sym("tail"), [sym("$x6"), sym("tail"), 32n]]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("tail")],
                    32n,
                    [sym("load"), sym("i64"), sym("hd_addr"), 0n]
                  ],
                  [sym("store"), sym("i64"), sym("hd_addr"), 0n, sym("keep")]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("lk")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_msg_alloc",
      [[sym("cap_hint"), sym("i64")]],
      sym("i64"),
      [
        sym("if"),
        [sym("u>"), sym("cap_hint"), 67108864n],
        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n]]
      ],
      [
        sym("$x9"),
        [
          sym("need"),
          [sym("and"), [sym("$x40"), sym("cap_hint"), 24n, 4095n], -4096n],
          sym("nsz"),
          [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n],
          sym("nsh"),
          [sym("if"), [sym("=="), [sym("arch-id")], 1n], 14n, 12n],
          sym("ncap"),
          [sym("if"), [sym("=="), [sym("arch-id")], 1n], 64n, 256n]
        ],
        [
          sym("if"),
          [sym("<="), sym("need"), sym("nsz")],
          [
            sym("let*"),
            [
              [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_msg_slab_lock"]],
              [sym("lkp"), sym("ptr"), [sym("i64->ptr"), sym("lk")]],
              [sym("hd_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_head"]]],
              [sym("cnt_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_cnt"]]]
            ],
            [
              sym("$x12"),
              [sym("xchg"), sym("i64"), sym("lkp"), 0n, 1n],
              [sym("call-void"), "rt_spin_lock", sym("lk")]
            ],
            [
              sym("$x9"),
              [sym("n"), [sym("load"), sym("i64"), sym("hd_a"), 0n]],
              [
                sym("$x12"),
                sym("n"),
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i64"),
                    sym("hd_a"),
                    0n,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("n")], 0n]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    sym("cnt_a"),
                    0n,
                    [sym("-"), [sym("load"), sym("i64"), sym("cnt_a"), 0n], 1n]
                  ],
                  [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n],
                  [sym("$x3"), [sym("i64->ptr"), sym("n")], 0n, 0n, 8n, sym("nsz"), 16n, 0n],
                  [sym("ret"), sym("n")]
                ]
              ]
            ],
            [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n],
            [
              sym("$x9"),
              [
                sym("bm"),
                [sym("sys"), sym("mmap"), 0n, 65536n, 3n, 34n, -1n, 0n],
                sym("nper"),
                [sym("shr"), 65536n, sym("nsh")]
              ],
              [
                sym("$x11"),
                [sym("and"), [sym(">"), sym("bm"), 0n], [sym("u<="), sym("bm"), -4096n]],
                [
                  sym("let"),
                  [[sym("k"), sym("i64"), 1n]],
                  [
                    sym("while"),
                    [sym("<"), sym("k"), [sym("-"), sym("nper"), 1n]],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("bm"), [sym("shl"), sym("k"), sym("nsh")]]],
                      0n,
                      [sym("+"), sym("bm"), [sym("shl"), [sym("+"), sym("k"), 1n], sym("nsh")]]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                  ]
                ],
                [
                  sym("$x12"),
                  [sym("xchg"), sym("i64"), sym("lkp"), 0n, 1n],
                  [sym("call-void"), "rt_spin_lock", sym("lk")]
                ],
                [
                  sym("$x9"),
                  [sym("cnt"), [sym("load"), sym("i64"), sym("cnt_a"), 0n]],
                  [
                    sym("if"),
                    [sym("<"), [sym("+"), sym("cnt"), [sym("-"), sym("nper"), 1n]], sym("ncap")],
                    [
                      sym("progn"),
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("bm"), [sym("-"), 65536n, sym("nsz")]]],
                        0n,
                        [sym("load"), sym("i64"), sym("hd_a"), 0n]
                      ],
                      [sym("store"), sym("i64"), sym("hd_a"), 0n, [sym("+"), sym("bm"), sym("nsz")]],
                      [sym("store"), sym("i64"), sym("cnt_a"), 0n, [sym("+"), sym("cnt"), [sym("-"), sym("nper"), 1n]]],
                      [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n]
                    ],
                    [
                      sym("progn"),
                      [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n],
                      [sym("sys-void"), sym("munmap"), [sym("+"), sym("bm"), sym("nsz")], [sym("-"), 65536n, sym("nsz")]]
                    ]
                  ]
                ],
                [sym("$x3"), [sym("i64->ptr"), sym("bm")], 0n, 0n, 8n, sym("nsz"), 16n, 0n],
                [sym("ret"), sym("bm")]
              ]
            ],
            [sym("set!"), sym("need"), sym("nsz")]
          ]
        ],
        [
          sym("$x9"),
          [sym("m"), [sym("sys"), sym("mmap"), 0n, sym("need"), 3n, 34n, -1n, 0n]],
          [sym("if"), [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]], [sym("ret"), 0n]],
          [sym("$x3"), [sym("i64->ptr"), sym("m")], 0n, 0n, 8n, sym("need"), 16n, 0n],
          [sym("ret"), sym("m")]
        ]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (part 7). */
// local
function xaAirRtW2pLockG7(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_msg_free_sbins",
      [[sym("$x7"), sym("cur_in"), sym("end"), sym("depth")]],
      sym("i64"),
      [
        sym("if"),
        [sym("or"), [sym(">="), sym("depth"), 260n], [sym("u>="), sym("cur_in"), sym("end")]],
        [sym("ret"), 0n]
      ],
      [
        sym("$x9"),
        [
          sym("op"),
          [sym("$x5"), [sym("i64->ptr"), sym("cur_in")], 0n],
          sym("cur"),
          [sym("+"), sym("cur_in"), 1n]
        ],
        [sym("if"), [sym("=="), sym("op"), 0n], [sym("ret"), sym("cur")]],
        [
          sym("$x14"),
          [sym("or"), [sym("=="), sym("op"), 1n], [sym("=="), sym("op"), 8n], [sym("=="), sym("op"), 11n]],
          [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")], 0n, [sym("+"), sym("cur"), 8n]]
        ],
        [
          sym("$x11"),
          [sym("=="), sym("op"), 10n],
          [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")], [sym("ret"), 0n]],
          [
            sym("$x8"),
            [
              sym("sv"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n],
              sym("m"),
              [sym("-"), [sym("-"), sym("sv"), 2n], 16n]
            ],
            [
              sym("if"),
              [sym("=="), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("m")], 8n, -1n], 1n],
              [
                sym("sys-void"),
                sym("munmap"),
                sym("m"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0n]
              ]
            ]
          ],
          [sym("ret"), [sym("+"), sym("cur"), 8n]]
        ],
        [
          sym("$x11"),
          [sym("or"), [sym("=="), sym("op"), 3n], [sym("=="), sym("op"), 4n], [sym("=="), sym("op"), 15n]],
          [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")], [sym("ret"), 0n]],
          [
            sym("$x9"),
            [sym("n"), [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0n], sym("p0"), [sym("+"), sym("cur"), 4n]],
            [
              sym("ret"),
              [
                sym("if"),
                [sym("u>"), sym("n"), [sym("-"), sym("end"), sym("p0")]],
                0n,
                [sym("+"), sym("p0"), sym("n")]
              ]
            ]
          ]
        ],
        [
          sym("$x11"),
          [sym("=="), sym("op"), 2n],
          [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 12n], sym("end")], [sym("ret"), 0n]],
          [
            sym("$x8"),
            [
              sym("nl"),
              [sym("$x29"), [sym("i64->ptr"), sym("cur")], 8n],
              sym("p0"),
              [sym("+"), sym("cur"), 12n],
              sym("lb"),
              [sym("shl"), sym("nl"), 2n]
            ],
            [
              sym("ret"),
              [
                sym("if"),
                [sym("u>"), sym("lb"), [sym("-"), sym("end"), sym("p0")]],
                0n,
                [sym("+"), sym("p0"), sym("lb")]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 5n],
          [
            sym("let"),
            [[sym("c"), sym("i64"), sym("cur")]],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("set!"),
                sym("c"),
                [sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), [sym("+"), sym("depth"), 1n]]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("c"), 0n], [sym("u>="), sym("c"), sym("end")]],
                [sym("ret"), 0n]
              ],
              [
                sym("if"),
                [sym("=="), [sym("$x5"), [sym("i64->ptr"), sym("c")], 0n], 5n],
                [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]],
                [
                  sym("ret"),
                  [sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), [sym("+"), sym("depth"), 1n]]
                ]
              ]
            ],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("$x11"),
          [sym("or"), [sym("=="), sym("op"), 6n], [sym("=="), sym("op"), 7n]],
          [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")], [sym("ret"), 0n]],
          [
            sym("$x9"),
            [
              sym("cnt"),
              [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0n],
              sym("c"),
              [sym("+"), sym("cur"), 4n],
              sym("i"),
              0n
            ],
            [sym("$x15"), [sym("=="), sym("op"), 7n], sym("cnt"), [sym("shl"), sym("cnt"), 1n]],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("cnt")],
              [
                sym("set!"),
                sym("c"),
                [sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), [sym("+"), sym("depth"), 1n]]
              ],
              [sym("if"), [sym("=="), sym("c"), 0n], [sym("ret"), 0n]],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [sym("ret"), sym("c")]
          ]
        ],
        [
          sym("$x11"),
          [
            sym("or"),
            [sym("=="), sym("op"), 12n],
            [sym("=="), sym("op"), 21n],
            [sym("=="), sym("op"), 16n],
            [sym("=="), sym("op"), 17n],
            [sym("=="), sym("op"), 18n]
          ],
          [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")], [sym("ret"), 0n]],
          [
            sym("$x8"),
            [
              sym("cnt"),
              [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0n],
              sym("p0"),
              [sym("+"), sym("cur"), 4n],
              sym("eb"),
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("op"), 12n], [sym("=="), sym("op"), 21n]],
                8n,
                [sym("if"), [sym("or"), [sym("=="), sym("op"), 16n], [sym("=="), sym("op"), 17n]], 4n, 1n]
              ],
              sym("db"),
              [sym("*"), sym("cnt"), sym("eb")]
            ],
            [
              sym("ret"),
              [
                sym("if"),
                [sym("u>"), sym("db"), [sym("-"), sym("end"), sym("p0")]],
                0n,
                [sym("+"), sym("p0"), sym("db")]
              ]
            ]
          ]
        ],
        [
          sym("$x11"),
          [sym("or"), [sym("=="), sym("op"), 13n], [sym("=="), sym("op"), 14n]],
          [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")], [sym("ret"), 0n]],
          [
            sym("$x8"),
            [
              sym("nf"),
              [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0n],
              sym("c"),
              [
                sym("call"),
                "rt_w2p_msg_free_sbins",
                [sym("+"), sym("cur"), 4n],
                sym("end"),
                [sym("+"), sym("depth"), 1n]
              ],
              sym("db"),
              [sym("shl"), sym("nf"), 3n]
            ],
            [
              sym("ret"),
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("c"), 0n], [sym("u>"), sym("db"), [sym("-"), sym("end"), sym("c")]]],
                0n,
                [sym("+"), sym("c"), sym("db")]
              ]
            ]
          ]
        ],
        [
          sym("$x11"),
          [sym("=="), sym("op"), 19n],
          [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")], [sym("ret"), 0n]],
          [
            sym("$x9"),
            [sym("pend"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("pend"), 0n],
                [sym("!="), sym("pend"), 1n],
                [sym("!="), sym("pend"), 2n]
              ],
              [sym("call-void"), "rt_w2p_fut_release_blk", sym("pend")]
            ]
          ],
          [
            sym("ret"),
            [
              sym("call"),
              "rt_w2p_msg_free_sbins",
              [sym("+"), sym("cur"), 8n],
              sym("end"),
              [sym("+"), sym("depth"), 1n]
            ]
          ]
        ],
        [
          sym("$x11"),
          [sym("=="), sym("op"), 20n],
          [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 20n], sym("end")], [sym("ret"), 0n]],
          [
            sym("$x9"),
            [
              sym("cnt"),
              [sym("+"), [sym("$x29"), [sym("i64->ptr"), sym("cur")], 16n], 1n],
              sym("c"),
              [sym("+"), sym("cur"), 20n],
              sym("i"),
              0n
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("cnt")],
              [
                sym("set!"),
                sym("c"),
                [sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), [sym("+"), sym("depth"), 1n]]
              ],
              [sym("if"), [sym("=="), sym("c"), 0n], [sym("ret"), 0n]],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [sym("ret"), sym("c")]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_msg_free",
      [[sym("msg"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("msg"), 0n], [sym("ret")]],
      [
        sym("let*"),
        [
          [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg")]],
          [
            sym("$x2"),
            sym("fl"),
            [sym("load"), sym("i64"), sym("mp"), 16n],
            sym("ab"),
            [sym("load"), sym("i64"), sym("mp"), 8n]
          ]
        ],
        [
          sym("$x12"),
          [sym("and"), sym("fl"), 3746994889972252672n],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 58n], 1n], 0n],
              [
                sym("call-void"),
                "rt_w2p_xf_release_refs",
                [sym("+"), [sym("+"), sym("msg"), 48n], [sym("load"), sym("i64"), sym("mp"), 32n]],
                [sym("load"), sym("i64"), sym("mp"), 40n]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("and"), [sym("shr"), sym("fl"), 62n], 1n], 0n],
                [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 60n], 1n], 0n]
              ],
              [
                sym("let"),
                [[sym("plen"), sym("i64"), [sym("and"), sym("fl"), 4294967295n]]],
                [
                  sym("if"),
                  [sym(">"), sym("plen"), 0n],
                  [
                    sym("call"),
                    "rt_w2p_msg_free_sbins",
                    [sym("+"), sym("msg"), 24n],
                    [sym("+"), [sym("+"), sym("msg"), 24n], sym("plen")],
                    0n
                  ]
                ]
              ]
            ],
            [
              sym("$x12"),
              [sym("and"), [sym("shr"), sym("fl"), 61n], 1n],
              [
                sym("$x9"),
                [sym("tok"), [sym("and"), [sym("shr"), sym("fl"), 32n], 2097151n], sym("gen"), 0n, sym("idx"), 0n],
                [
                  sym("xadd"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("sym-addr"), "rt_remote_pend"]],
                  0n,
                  [sym("-"), 0n, sym("ab")]
                ],
                [sym("$x10"), sym("gen"), [sym("shr"), sym("tok"), 8n], sym("idx"), [sym("and"), sym("tok"), 255n]],
                [
                  sym("let"),
                  [
                    [
                      sym("slot_p"),
                      sym("ptr"),
                      [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_conn_pend"], [sym("shl"), sym("idx"), 3n]]]
                    ]
                  ],
                  [
                    sym("while"),
                    [sym("=="), 1n, 1n],
                    [
                      sym("$x8"),
                      [
                        sym("cur"),
                        [sym("load-acq"), sym("i64"), sym("slot_p"), 0n],
                        sym("cgen"),
                        [sym("and"), [sym("shr"), sym("cur"), 48n], 8191n],
                        sym("cnt"),
                        [sym("and"), sym("cur"), 1099511627775n]
                      ],
                      [
                        sym("if"),
                        [sym("or"), [sym("!="), sym("cgen"), sym("gen")], [sym("u<"), sym("cnt"), sym("ab")]],
                        [sym("break")]
                      ],
                      [
                        sym("let-mv"),
                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                        [sym("cas"), sym("i64"), sym("slot_p"), 0n, sym("cur"), [sym("-"), sym("cur"), sym("ab")]],
                        [sym("if"), sym("ok"), [sym("break")]]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ],
        [
          sym("$x16"),
          [sym("=="), sym("ab"), 1n],
          "rt_w2p_poa_unref",
          [sym("load"), sym("i64"), sym("mp"), 0n]
        ],
        [
          sym("if"),
          [sym("=="), sym("ab"), 256n],
          [
            sym("$x9"),
            [
              sym("sc"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0n]
            ],
            [
              sym("$x12"),
              sym("sc"),
              [
                sym("let*"),
                [
                  [sym("slk"), sym("i64"), [sym("+"), sym("sc"), 2128n]],
                  [sym("slkp"), sym("ptr"), [sym("i64->ptr"), sym("slk")]],
                  [sym("shd_a"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2136n]]]
                ],
                [
                  sym("$x12"),
                  [sym("xchg"), sym("i64"), sym("slkp"), 0n, 1n],
                  [sym("call-void"), "rt_spin_lock", sym("slk")]
                ],
                [sym("store"), sym("i64"), sym("mp"), 0n, [sym("load"), sym("i64"), sym("shd_a"), 0n]],
                [sym("store"), sym("i64"), sym("shd_a"), 0n, sym("msg")],
                [sym("store-rel"), sym("i64"), sym("slkp"), 0n, 0n],
                [sym("ret")]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("ab"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]],
          [
            sym("let*"),
            [
              [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_msg_slab_lock"]],
              [sym("lkp"), sym("ptr"), [sym("i64->ptr"), sym("lk")]],
              [sym("hd_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_head"]]],
              [sym("cnt_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_cnt"]]]
            ],
            [
              sym("$x12"),
              [sym("xchg"), sym("i64"), sym("lkp"), 0n, 1n],
              [sym("call-void"), "rt_spin_lock", sym("lk")]
            ],
            [
              sym("$x9"),
              [sym("cnt"), [sym("load"), sym("i64"), sym("cnt_a"), 0n]],
              [
                sym("$x11"),
                [sym("<"), sym("cnt"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 64n, 256n]],
                [sym("store"), sym("i64"), sym("mp"), 0n, [sym("load"), sym("i64"), sym("hd_a"), 0n]],
                [sym("store"), sym("i64"), sym("hd_a"), 0n, sym("msg")],
                [sym("store"), sym("i64"), sym("cnt_a"), 0n, [sym("+"), sym("cnt"), 1n]],
                [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n],
                [sym("ret")]
              ]
            ],
            [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n]
          ]
        ],
        [sym("tailcall"), "rt_w2p_xf_blk_release", sym("msg"), sym("ab")]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (part 8). */
// local
function xaAirRtW2pLockG8(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_fut_drain_dead",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("tab"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tab"), 0n], [sym("ret")]],
        [
          sym("$x9"),
          [sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16n]],
          [sym("if"), [sym("=="), sym("cur"), 0n], [sym("ret")]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16n, 0n],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("$x8"),
              [
                sym("nxt"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n],
                sym("enc"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), 40n]], 0n]
              ],
              [
                sym("if"),
                [sym("and"), [sym("!="), [sym("and"), sym("enc"), 7n], 0n], [sym("!="), sym("enc"), 7n]],
                [sym("call-void"), "rt_w2p_msg_free", [sym("and"), sym("enc"), -8n]]
              ],
              [
                sym("$x3"),
                [sym("i64->ptr"), sym("cur")],
                8n,
                [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n],
                16n,
                0n
              ],
              [sym("call-void"), "rt_w2p_msg_free", sym("cur")],
              [sym("set!"), sym("cur"), sym("nxt")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_sbin_drop",
      [[sym("m"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1s_slab_drop_tc", [sym("tc-load"), sym("base")], sym("m")]
    ],
    [
      sym("routine"),
      "rt_w2p_sbin_grow",
      [[sym("$x7"), sym("tc"), sym("tab")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("cap"),
          [
            sym("if"),
            [sym("=="), sym("tab"), 0n],
            0n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0n]
          ],
          sym("len"),
          [
            sym("if"),
            [sym("=="), sym("tab"), 0n],
            0n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n]
          ],
          sym("ncap"),
          [sym("if"), [sym("=="), sym("cap"), 0n], 128n, [sym("shl"), sym("cap"), 1n]],
          sym("sz"),
          [sym("call"), "rt_w1s_sbin_bytes", sym("ncap")],
          sym("ntab"),
          [sym("sys"), sym("mmap"), 0n, sym("sz"), 3n, 34n, -1n, 0n]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("ntab"), 0n], [sym("u>"), sym("ntab"), -4096n]],
          [sym("ret"), 0n]
        ],
        [sym("$x3"), [sym("i64->ptr"), sym("ntab")], 0n, sym("ncap"), 8n, sym("len")],
        [
          sym("$x11"),
          [sym("!="), sym("tab"), 0n],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("ntab"), 16n]],
            [sym("i64->ptr"), [sym("+"), sym("tab"), 16n]],
            [sym("shl"), sym("len"), 3n]
          ],
          [sym("call-void"), "rt_w1s_sbin_reindex", sym("ntab"), sym("len")],
          [sym("sys-void"), sym("munmap"), sym("tab"), [sym("call"), "rt_w1s_sbin_bytes", sym("cap")]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648n]], 0n, sym("ntab")],
        [sym("ret"), sym("ntab")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_sbin_register_tc",
      [[sym("$x7"), sym("tc"), sym("m")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("tab"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648n]], 0n],
          sym("slot"),
          0n,
          sym("len"),
          0n
        ],
        [
          sym("$x11"),
          [sym("!="), sym("tab"), 0n],
          [sym("set!"), sym("slot"), [sym("call"), "rt_w1s_sbin_slot", sym("tab"), sym("m")]],
          [
            sym("if"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n], 0n],
            [sym("ret"), 1n]
          ],
          [sym("set!"), sym("len"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n]]
        ],
        [
          sym("$x11"),
          [
            sym("or"),
            [sym("=="), sym("tab"), 0n],
            [sym(">="), sym("len"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0n]]
          ],
          [sym("set!"), sym("tab"), [sym("call"), "rt_w2p_sbin_grow", sym("tc"), sym("tab")]],
          [sym("if"), [sym("=="), sym("tab"), 0n], [sym("ret"), 0n]],
          [sym("set!"), sym("slot"), [sym("call"), "rt_w1s_sbin_slot", sym("tab"), sym("m")]]
        ],
        [
          sym("storex"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tab"), 16n]],
          sym("len"),
          8n,
          0n,
          sym("m")
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n, [sym("+"), sym("len"), 1n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n, [sym("+"), sym("len"), 1n]],
        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("m")], 8n, 1n],
        [
          sym("let*"),
          [
            [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69968n]]],
            [
              sym("$x2"),
              sym("mbytes"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0n],
              sym("x"),
              [sym("+"), [sym("load"), sym("i64"), sym("p"), 24n], sym("mbytes")],
              sym("y"),
              [sym("+"), [sym("$x6"), [sym("+"), sym("tc"), 168n], 0n], sym("x")]
            ]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 69704n]],
            0n,
            [
              sym("+"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704n]], 0n],
              sym("mbytes")
            ]
          ],
          [sym("store"), sym("i64"), sym("p"), 24n, sym("x")],
          [
            sym("if"),
            [sym("u>"), sym("x"), [sym("load"), sym("i64"), sym("p"), 8n]],
            [sym("store"), sym("i64"), sym("p"), 8n, sym("x")]
          ],
          [
            sym("if"),
            [sym("u>"), sym("y"), [sym("load"), sym("i64"), sym("p"), 0n]],
            [sym("store"), sym("i64"), sym("p"), 0n, sym("y")]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 69712n]],
            0n,
            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712n]], 0n], 1n]
          ]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_sbin_register",
      [[sym("m"), sym("i64")]],
      sym("i64"),
      [sym("tailcall"), "rt_w2p_sbin_register_tc", [sym("tc-load"), sym("base")], sym("m")]
    ],
    [
      sym("routine"),
      "rt_w2p_sbin_release_all_tc",
      [[sym("$x7"), sym("tc"), sym("unmap_tab")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704n]], 0n, 0n],
      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712n]], 0n, 0n],
      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69992n]], 0n, 0n],
      [
        sym("let"),
        [
          [
            sym("tab"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648n]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tab"), 0n], [sym("ret")]],
        [
          sym("let"),
          [
            [
              sym("$x2"),
              sym("len"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n],
              sym("cap"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0n],
              sym("ep"),
              [sym("+"), sym("tab"), 16n]
            ],
            [
              sym("direct"),
              sym("b1"),
              [
                sym("or"),
                [sym("!="), sym("unmap_tab"), 0n],
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888n]], 0n], 0n]
              ]
            ],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("len")],
            [
              sym("let"),
              [
                [
                  sym("m"),
                  sym("i64"),
                  [sym("and"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("i"), 8n, 0n], -2n]
                ]
              ],
              [
                sym("if"),
                sym("direct"),
                [sym("call-void"), "rt_w1s_los_drop", sym("m")],
                [sym("call-void"), "rt_w1s_slab_drop_tc", sym("tc"), sym("m")]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n, 0n],
          [
            sym("if"),
            [sym("!="), sym("unmap_tab"), 0n],
            [
              sym("let"),
              [[sym("bytes"), sym("i64"), [sym("call"), "rt_w1s_sbin_bytes", sym("cap")]]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648n]], 0n, 0n],
              [
                sym("impl"),
                [sym("apple"), [sym("call-void"), "rt_pal_munmap_raw", sym("tab"), sym("bytes")]],
                [sym("portable"), [sym("sys-void"), sym("munmap"), sym("tab"), sym("bytes")]]
              ]
            ],
            [sym("if"), [sym("!="), sym("len"), 0n], [sym("call-void"), "rt_w1s_sbin_reindex", sym("tab"), 0n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_sbin_release_all",
      [[sym("unmap_tab"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w2p_sbin_release_all_tc", [sym("tc-load"), sym("base")], sym("unmap_tab")]
    ],
    [
      sym("routine"),
      "rt_w2p_enc_abort",
      [[sym("$x7"), sym("est"), sym("err_kind")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
          [
            sym("$x2"),
            sym("m"),
            [sym("load"), sym("i64"), sym("ep"), 0n],
            sym("used"),
            [sym("load"), sym("i64"), sym("ep"), 8n],
            sym("no_throw"),
            [sym("load"), sym("i64"), sym("ep"), 32n]
          ]
        ],
        [sym("store"), sym("i64"), sym("ep"), 40n, sym("err_kind")],
        [
          sym("$x12"),
          sym("m"),
          [
            sym("$x9"),
            [sym("old_fl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 16n]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("m")],
              16n,
              [sym("or"), [sym("and"), sym("old_fl"), [sym("shl"), 1n, 60n]], sym("used")]
            ],
            [sym("store"), sym("i64"), sym("ep"), 0n, 0n],
            [sym("call-void"), "rt_w2p_msg_free", sym("m")]
          ]
        ],
        [sym("$x12"), sym("no_throw"), [sym("ret")]],
        [
          sym("if"),
          [sym("=="), sym("err_kind"), 1n],
          [sym("call-void"), "rt_prim_oob"],
          [
            sym("if"),
            [sym("=="), sym("err_kind"), 2n],
            [sym("call-void"), "rt_gc_oom"],
            [
              sym("if"),
              [sym("=="), sym("err_kind"), 3n],
              [sym("call-void"), "rt_sb_stack_err"],
              [
                sym("if"),
                [sym("=="), sym("err_kind"), 4n],
                [sym("call-void"), "rt_sandbox_fuel_err"],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_unser"]]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (part 9). */
// local
function xaAirRtW2pLockG9(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_enc_reserve",
      [[sym("$x7"), sym("est"), sym("need")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
          [sym("old_msg"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0n]]
        ],
        [sym("$x13"), sym("old_msg"), [sym("ret")]],
        [
          sym("$x8"),
          [
            sym("used"),
            [sym("load"), sym("i64"), sym("ep"), 8n],
            sym("cap"),
            [sym("load"), sym("i64"), sym("ep"), 16n],
            sym("rem"),
            [sym("-"), sym("cap"), sym("used")]
          ],
          [sym("if"), [sym("u>="), sym("rem"), sym("need")], [sym("ret")]],
          [
            sym("$x8"),
            [
              sym("is_rem"),
              [sym("load"), sym("i64"), sym("ep"), 24n],
              sym("lim"),
              [sym("if"), [sym("=="), sym("is_rem"), 1n], 16781312n, 67108864n],
              sym("old_ab"),
              [sym("$x6"), sym("old_msg"), 8n],
              sym("req"),
              [sym("+"), [sym("+"), 24n, sym("used")], sym("need")],
              sym("new_ab"),
              [sym("shl"), sym("old_ab"), 1n]
            ],
            [
              sym("while"),
              [sym("u<"), sym("new_ab"), sym("req")],
              [sym("set!"), sym("new_ab"), [sym("shl"), sym("new_ab"), 1n]]
            ],
            [sym("set!"), sym("new_ab"), [sym("and"), [sym("+"), sym("new_ab"), 4095n], -4096n]],
            [
              sym("$x11"),
              [sym("u>"), sym("new_ab"), sym("lim")],
              [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0n],
              [sym("ret")]
            ],
            [
              sym("$x9"),
              [sym("nm"), [sym("call"), "rt_w2p_msg_alloc", [sym("-"), sym("new_ab"), 24n]]],
              [
                sym("$x11"),
                [sym("=="), sym("nm"), 0n],
                [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 2n],
                [sym("ret")]
              ],
              [
                sym("memcpy"),
                [sym("i64->ptr"), sym("nm")],
                [sym("i64->ptr"), sym("old_msg")],
                [sym("+"), 24n, sym("used")]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nm")], 8n, sym("new_ab")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("old_msg")], 16n, 0n],
              [sym("call-void"), "rt_w2p_msg_free", sym("old_msg")],
              [
                sym("let"),
                [[sym("ep2"), sym("ptr"), [sym("i64->ptr"), sym("est")]]],
                [sym("$x3"), sym("ep2"), 0n, sym("nm"), 16n, [sym("-"), sym("new_ab"), 24n]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_enc_u8",
      [[sym("$x7"), sym("est"), sym("b")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("m"), [sym("$x6"), sym("est"), 0n], sym("u"), [sym("$x6"), sym("est"), 8n]],
        [
          sym("$x11"),
          [sym("or"), [sym("=="), sym("m"), 0n], [sym("u>="), sym("u"), [sym("$x6"), sym("est"), 16n]]],
          [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 1n],
          [sym("set!"), sym("m"), [sym("$x6"), sym("est"), 0n]],
          [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]]
        ],
        [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("m"), 24n]], sym("u"), sym("b")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8n, [sym("+"), sym("u"), 1n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_enc_u32",
      [[sym("$x7"), sym("est"), sym("v")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("m"), [sym("$x6"), sym("est"), 0n], sym("u"), [sym("$x6"), sym("est"), 8n]],
        [
          sym("$x11"),
          [
            sym("or"),
            [sym("=="), sym("m"), 0n],
            [sym("u>"), [sym("+"), sym("u"), 4n], [sym("$x6"), sym("est"), 16n]]
          ],
          [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 4n],
          [sym("set!"), sym("m"), [sym("$x6"), sym("est"), 0n]],
          [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]]
        ],
        [
          sym("store"),
          sym("i32"),
          [sym("i64->ptr"), [sym("+"), sym("m"), 24n]],
          sym("u"),
          [sym("trunc"), sym("i32"), sym("v")]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8n, [sym("+"), sym("u"), 4n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_enc_u64",
      [[sym("$x7"), sym("est"), sym("v")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("m"), [sym("$x6"), sym("est"), 0n], sym("u"), [sym("$x6"), sym("est"), 8n]],
        [
          sym("$x11"),
          [
            sym("or"),
            [sym("=="), sym("m"), 0n],
            [sym("u>"), [sym("+"), sym("u"), 8n], [sym("$x6"), sym("est"), 16n]]
          ],
          [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 8n],
          [sym("set!"), sym("m"), [sym("$x6"), sym("est"), 0n]],
          [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("m"), 24n]], sym("u"), sym("v")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8n, [sym("+"), sym("u"), 8n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_enc_bytes",
      [[sym("$x7"), sym("est"), sym("src"), sym("n")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<="), sym("n"), 0n], [sym("ret")]],
      [
        sym("let*"),
        [
          [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
          [
            sym("$x2"),
            sym("m"),
            [sym("load"), sym("i64"), sym("ep"), 0n],
            sym("u"),
            [sym("load"), sym("i64"), sym("ep"), 8n]
          ]
        ],
        [
          sym("$x11"),
          [
            sym("or"),
            [sym("=="), sym("m"), 0n],
            [sym("u>"), [sym("+"), sym("u"), sym("n")], [sym("load"), sym("i64"), sym("ep"), 16n]]
          ],
          [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("n")],
          [sym("set!"), sym("m"), [sym("$x6"), sym("est"), 0n]],
          [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]]
        ],
        [
          sym("$x9"),
          [sym("dst"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]],
          [
            sym("if"),
            [sym("<"), sym("n"), 64n],
            [
              sym("let"),
              [
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
                [sym("k"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("k"), 8n], sym("n")],
                [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("n")],
                [sym("store"), sym("i8"), sym("dp"), sym("k"), [sym("load"), sym("i8"), sym("sp"), sym("k")]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
              ]
            ],
            [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("src")], sym("n")]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8n, [sym("+"), sym("u"), sym("n")]]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (part 10). */
// local
function xaAirRtW2pLockG10(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_enc_str",
      [[sym("est"), sym("i64")], [sym("s"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x8"),
        [
          sym("w"),
          [sym("val->i64"), sym("s")],
          sym("obj"),
          [sym("-"), sym("w"), 2n],
          sym("hdr"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n],
          sym("slen"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n],
          sym("is_rem"),
          [sym("$x6"), sym("est"), 24n]
        ],
        [
          sym("$x11"),
          [sym("and"), [sym("=="), sym("is_rem"), 0n], [sym("u>="), sym("slen"), 4096n]],
          [
            sym("$x11"),
            [sym("=="), [sym("and"), sym("hdr"), 248n], 144n],
            [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 9n],
            [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]],
            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("obj"), 16n]], 8n, 1n],
            [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 10n],
            [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("w")],
            [
              sym("$x9"),
              [sym("m_cur"), [sym("$x6"), sym("est"), 0n]],
              [
                sym("$x12"),
                sym("m_cur"),
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("m_cur")],
                  16n,
                  [sym("$x20"), [sym("$x6"), sym("m_cur"), 16n], 1n, 60n]
                ]
              ]
            ],
            [sym("ret")]
          ],
          [
            sym("let"),
            [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
            [
              sym("$x11"),
              [
                sym("and"),
                [sym("u>="), [sym("-"), sym("sb"), 1n], 2n],
                [sym("=="), [sym("call"), "rt_w1s_max_heap_cap"], 0n]
              ],
              [
                sym("$x11"),
                [sym("u>"), sym("slen"), 67108864n],
                [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 1n],
                [sym("ret")]
              ],
              [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 9n],
              [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]],
              [
                sym("$x8"),
                [
                  sym("mbytes"),
                  [sym("and"), [sym("+"), sym("slen"), 4128n], -4096n],
                  sym("m"),
                  [sym("sys"), sym("mmap"), 0n, sym("mbytes"), 3n, 34n, -1n, 0n]
                ],
                [
                  sym("$x11"),
                  [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
                  [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 2n],
                  [sym("ret")]
                ],
                [
                  sym("let*"),
                  [
                    [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("m")]],
                    [
                      sym("$x2"),
                      sym("atotb"),
                      [sym("and"), [sym("+"), sym("slen"), 24n], -8n],
                      sym("shdr"),
                      [sym("$x28"), sym("atotb"), 8n, 144n],
                      sym("obj2"),
                      [sym("-"), [sym("val->i64"), sym("s")], 2n]
                    ]
                  ],
                  [sym("$x3"), sym("mp"), 0n, sym("mbytes"), 8n, 1n, 16n, sym("shdr"), 24n, sym("slen")],
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), sym("m"), 32n]],
                    [sym("i64->ptr"), [sym("+"), sym("obj2"), 16n]],
                    sym("slen")
                  ],
                  [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("m"), 32n]], sym("slen"), 0n],
                  [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 10n],
                  [sym("call-void"), "rt_w2p_enc_u64", sym("est"), [sym("or"), [sym("+"), sym("m"), 16n], 2n]],
                  [
                    sym("$x9"),
                    [sym("m_cur"), [sym("$x6"), sym("est"), 0n]],
                    [
                      sym("$x12"),
                      sym("m_cur"),
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("m_cur")],
                        16n,
                        [sym("$x20"), [sym("$x6"), sym("m_cur"), 16n], 1n, 60n]
                      ]
                    ]
                  ],
                  [sym("ret")]
                ]
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
            [
              sym("$x2"),
              sym("m"),
              [sym("load"), sym("i64"), sym("ep"), 0n],
              sym("u"),
              [sym("load"), sym("i64"), sym("ep"), 8n],
              sym("need"),
              [sym("+"), 5n, sym("slen")]
            ]
          ],
          [
            sym("$x11"),
            [
              sym("or"),
              [sym("=="), sym("m"), 0n],
              [sym("u>"), [sym("+"), sym("u"), sym("need")], [sym("load"), sym("i64"), sym("ep"), 16n]]
            ],
            [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("need")],
            [sym("set!"), sym("m"), [sym("$x6"), sym("est"), 0n]],
            [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]]
          ],
          [
            sym("$x8"),
            [
              sym("bp"),
              [sym("+"), [sym("+"), sym("m"), 24n], sym("u")],
              sym("src"),
              [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n]
            ],
            [sym("$x4"), [sym("i64->ptr"), sym("bp")], 0n, 3n],
            [
              sym("store"),
              sym("i32"),
              [sym("i64->ptr"), sym("bp")],
              1n,
              [sym("trunc"), sym("i32"), sym("slen")]
            ],
            [
              sym("if"),
              [sym("<"), sym("slen"), 64n],
              [
                sym("let"),
                [
                  [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]]],
                  [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
                  [sym("k"), sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("<="), [sym("+"), sym("k"), 8n], sym("slen")],
                  [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("k"), sym("slen")],
                  [sym("store"), sym("i8"), sym("dp"), sym("k"), [sym("load"), sym("i8"), sym("sp"), sym("k")]],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                ]
              ],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]],
                [sym("i64->ptr"), sym("src")],
                sym("slen")
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8n, [sym("+"), sym("u"), sym("need")]]
          ]
        ]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (part 11). */
// local
function xaAirRtW2pLockG11(): unknown {
  return [[sym("routine"), "rt_w2p_enc_hnode", [[sym("est"), sym("i64")], [sym("hn"), sym("val")], [sym("depth"), sym("i64")]], sym("->"), null, [sym("attrs"), sym("noguard")], [sym("$x9"), [sym("w"), [sym("val->i64"), sym("hn")]], [sym("if"), [sym("=="), sym("w"), 7n], [sym("ret")]], [sym("let"), [
    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]],
    [
      sym("sb_fast"),
      sym("b1"),
      [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2n], [sym("<="), sym("depth"), 256n]]
    ]
  ], [
    sym("if"),
    [sym("=="), sym("tg"), 1n],
    [
      sym("let*"),
      [
        [sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 1n]]],
        [sym("pk"), sym("val"), [sym("load"), sym("val"), sym("pp"), 8n]],
        [sym("pv"), sym("val"), [sym("load"), sym("val"), sym("pp"), 16n]]
      ],
      [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pk"), sym("depth")],
      [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]],
      [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pv"), sym("depth")],
      [sym("ret")]
    ]
  ], [sym("if"), [sym("!="), sym("tg"), 5n], [sym("ret")]], [sym("$x8"), [
    sym("totb"),
    [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 8n],
    sym("off"),
    16n
  ], [sym("while"), [sym("u<"), sym("off"), sym("totb")], [
    sym("let*"),
    [
      [
        sym("el"),
        sym("val"),
        [
          sym("load"),
          sym("val"),
          [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]],
          sym("off")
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
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("ew"), 1n]]],
          [sym("pk"), sym("val"), [sym("load"), sym("val"), sym("pp"), 8n]],
          [sym("pv"), sym("val"), [sym("load"), sym("val"), sym("pp"), 16n]],
          [sym("$x2"), sym("pkw"), [sym("val->i64"), sym("pk")], sym("kdone"), 0n]
        ],
        [
          sym("if"),
          sym("sb_fast"),
          [
            sym("let*"),
            [
              [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
              [
                sym("$x2"),
                sym("m"),
                [sym("load"), sym("i64"), sym("ep"), 0n],
                sym("u"),
                [sym("load"), sym("i64"), sym("ep"), 8n],
                sym("cap"),
                [sym("load"), sym("i64"), sym("ep"), 16n]
              ]
            ],
            [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]],
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("pkw"), 7n], 3n],
              [
                sym("let*"),
                [
                  [
                    sym("ns"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("pkw"), 3n]], 8n]
                  ],
                  [
                    sym("$x2"),
                    sym("no"),
                    [sym("-"), [sym("val->i64"), sym("ns")], 2n],
                    sym("nl"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8n]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("u<="), sym("nl"), 56n],
                    [sym("u<="), [sym("$x40"), sym("u"), 13n, sym("nl")], sym("cap")]
                  ],
                  [
                    sym("$x9"),
                    [sym("bp"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]],
                    [sym("$x4"), [sym("i64->ptr"), sym("bp")], 0n, 4n],
                    [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 1n, [sym("trunc"), sym("i32"), sym("nl")]],
                    [
                      sym("let"),
                      [[sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]]], [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("no"), 16n]]], [sym("k"), sym("i64"), 0n]],
                      [sym("while"), [sym("<"), sym("k"), sym("nl")], [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]], [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]]
                    ],
                    [sym("store"), sym("i64"), sym("ep"), 8n, [sym("$x40"), sym("u"), 5n, sym("nl")]],
                    [sym("set!"), sym("kdone"), 1n]
                  ]
                ]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), [sym("and"), sym("pkw"), 7n], 0n],
                  [sym("u<="), [sym("+"), sym("u"), 9n], sym("cap")]
                ],
                [
                  sym("let"),
                  [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]]],
                  [sym("$x4"), sym("bp"), 0n, 1n],
                  [sym("store"), sym("i64"), sym("bp"), 1n, [sym("sar"), sym("pkw"), 3n]],
                  [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 9n]],
                  [sym("set!"), sym("kdone"), 1n]
                ]
              ]
            ]
          ]
        ],
        [
          sym("$x13"),
          sym("kdone"),
          [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pk"), sym("depth")]
        ],
        [
          sym("let*"),
          [
            [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
            [sym("$x2"), sym("m"), [sym("load"), sym("i64"), sym("ep"), 0n], sym("vdone"), 0n]
          ],
          [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]],
          [
            sym("if"),
            sym("sb_fast"),
            [
              sym("$x9"),
              [
                sym("pvw"),
                [sym("val->i64"), sym("pv")],
                sym("u"),
                [sym("load"), sym("i64"), sym("ep"), 8n],
                sym("cap"),
                [sym("load"), sym("i64"), sym("ep"), 16n]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), [sym("and"), sym("pvw"), 7n], 0n],
                  [sym("u<="), [sym("+"), sym("u"), 9n], sym("cap")]
                ],
                [
                  sym("let"),
                  [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]]],
                  [sym("$x4"), sym("bp"), 0n, 1n],
                  [sym("store"), sym("i64"), sym("bp"), 1n, [sym("sar"), sym("pvw"), 3n]],
                  [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 9n]],
                  [sym("set!"), sym("vdone"), 1n]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("=="), sym("pvw"), 7n], [sym("u<"), sym("u"), sym("cap")]],
                  [
                    sym("progn"),
                    [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("m"), 24n]], sym("u"), 0n],
                    [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 1n]],
                    [sym("set!"), sym("vdone"), 1n]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("pvw"), 7n], 2n],
                    [
                      sym("$x8"),
                      [sym("so"), [sym("-"), sym("pvw"), 2n], sym("sl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n]],
                      [sym("if"), [sym("and"), [sym("u<="), sym("sl"), 56n], [sym("u<="), [sym("$x40"), sym("u"), 13n, sym("sl")], sym("cap")]], [sym("$x9"), [sym("bp"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]], [sym("$x4"), [sym("i64->ptr"), sym("bp")], 0n, 3n], [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 1n, [sym("trunc"), sym("i32"), sym("sl")]], [sym("let"), [[sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]]], [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("so"), 16n]]], [sym("k"), sym("i64"), 0n]], [sym("while"), [sym("<"), sym("k"), sym("sl")], [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]], [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]]], [sym("store"), sym("i64"), sym("ep"), 8n, [sym("$x40"), sym("u"), 5n, sym("sl")]], [sym("set!"), sym("vdone"), 1n]]]
                    ],
                    [
                      sym("if"),
                      [sym("=="), [sym("and"), sym("pvw"), 7n], 3n],
                      [sym("let*"), [[sym("ns"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("pvw"), 3n]], 8n]], [sym("$x2"), sym("no"), [sym("-"), [sym("val->i64"), sym("ns")], 2n], sym("nl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8n]]], [sym("if"), [sym("and"), [sym("u<="), sym("nl"), 56n], [sym("u<="), [sym("$x40"), sym("u"), 13n, sym("nl")], sym("cap")]], [sym("$x9"), [sym("bp"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]], [sym("$x4"), [sym("i64->ptr"), sym("bp")], 0n, 4n], [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 1n, [sym("trunc"), sym("i32"), sym("nl")]], [sym("let"), [[sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]]], [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("no"), 16n]]], [sym("k"), sym("i64"), 0n]], [sym("while"), [sym("<"), sym("k"), sym("nl")], [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]], [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]]], [sym("store"), sym("i64"), sym("ep"), 8n, [sym("$x40"), sym("u"), 5n, sym("nl")]], [sym("set!"), sym("vdone"), 1n]]]]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("$x13"),
            sym("vdone"),
            [
              sym("progn"),
              [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pv"), sym("depth")],
              [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]]
            ]
          ]
        ]
      ],
      [
        sym("$x11"),
        [sym("=="), [sym("and"), sym("ew"), 7n], 5n],
        [sym("call-void"), "rt_w2p_enc_hnode", sym("est"), sym("el"), sym("depth")],
        [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]]
      ]
    ]
  ], [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]]]]]]];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (sub-part 12.1). */
// local
function xaAirRtW2pLockG12S1(): unknown {
  return [sym("if"), [sym("=="), sym("tg"), 5n], [
    sym("$x8"),
    [
      sym("hdr"),
      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n],
      sym("sub"),
      [sym("and"), sym("hdr"), 248n]
    ],
    [
      sym("if"),
      [sym("=="), sym("sub"), 104n],
      [
        sym("let*"),
        [
          [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
          [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
          [
            sym("$x2"),
            sym("m"),
            [sym("load"), sym("i64"), sym("ep"), 0n],
            sym("u"),
            [sym("load"), sym("i64"), sym("ep"), 8n]
          ],
          [
            sym("sb_fast"),
            sym("b1"),
            [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2n], [sym("<"), sym("depth"), 256n]]
          ],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("u<="), [sym("+"), sym("u"), 5n], [sym("load"), sym("i64"), sym("ep"), 16n]],
          [
            sym("let"),
            [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]]],
            [sym("$x4"), sym("bp"), 0n, 6n],
            [sym("store"), sym("i32"), sym("bp"), 1n, [sym("trunc"), sym("i32"), sym("n")]],
            [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 5n]]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 6n],
            [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
            [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("let*"),
            [
              [
                sym("el"),
                sym("val"),
                [
                  sym("loadx"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                  sym("i"),
                  8n,
                  16n
                ]
              ],
              [sym("$x2"), sym("ew"), [sym("val->i64"), sym("el")], sym("etg"), [sym("and"), sym("ew"), 7n]],
              [sym("ep2"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
              [
                sym("$x2"),
                sym("m2"),
                [sym("load"), sym("i64"), sym("ep2"), 0n],
                sym("u2"),
                [sym("load"), sym("i64"), sym("ep2"), 8n],
                sym("cap2"),
                [sym("load"), sym("i64"), sym("ep2"), 16n],
                sym("done"),
                0n
              ]
            ],
            [sym("$x13"), sym("m2"), [sym("ret")]],
            [
              sym("if"),
              sym("sb_fast"),
              [
                sym("if"),
                [sym("and"), [sym("=="), sym("etg"), 0n], [sym("u<="), [sym("+"), sym("u2"), 9n], sym("cap2")]],
                [
                  sym("let"),
                  [[sym("bp2"), sym("ptr"), [sym("i64->ptr"), [sym("$x40"), sym("m2"), 24n, sym("u2")]]]],
                  [sym("$x4"), sym("bp2"), 0n, 1n],
                  [sym("store"), sym("i64"), sym("bp2"), 1n, [sym("sar"), sym("ew"), 3n]],
                  [sym("store"), sym("i64"), sym("ep2"), 8n, [sym("+"), sym("u2"), 9n]],
                  [sym("set!"), sym("done"), 1n]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("=="), sym("ew"), 7n], [sym("u<"), sym("u2"), sym("cap2")]],
                  [
                    sym("progn"),
                    [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("m2"), 24n]], sym("u2"), 0n],
                    [sym("store"), sym("i64"), sym("ep2"), 8n, [sym("+"), sym("u2"), 1n]],
                    [sym("set!"), sym("done"), 1n]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("etg"), 3n],
                    [
                      sym("let*"),
                      [
                        [sym("ns"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ew"), 3n]], 8n]],
                        [
                          sym("$x2"),
                          sym("no"),
                          [sym("-"), [sym("val->i64"), sym("ns")], 2n],
                          sym("nl"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8n]
                        ]
                      ],
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [sym("u<="), sym("nl"), 56n],
                          [sym("u<="), [sym("$x40"), sym("u2"), 13n, sym("nl")], sym("cap2")]
                        ],
                        [
                          sym("$x9"),
                          [sym("bp2"), [sym("$x40"), sym("m2"), 24n, sym("u2")]],
                          [sym("$x4"), [sym("i64->ptr"), sym("bp2")], 0n, 4n],
                          [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp2")], 1n, [sym("trunc"), sym("i32"), sym("nl")]],
                          [
                            sym("let"),
                            [
                              [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp2"), 5n]]],
                              [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("no"), 16n]]],
                              [sym("k"), sym("i64"), 0n]
                            ],
                            [
                              sym("while"),
                              [sym("<"), sym("k"), sym("nl")],
                              [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                              [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                            ]
                          ],
                          [sym("store"), sym("i64"), sym("ep2"), 8n, [sym("$x40"), sym("u2"), 5n, sym("nl")]],
                          [sym("set!"), sym("done"), 1n]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("etg"), 2n],
                      [
                        sym("$x8"),
                        [
                          sym("so"),
                          [sym("-"), sym("ew"), 2n],
                          sym("sl"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n]
                        ],
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("u<="), sym("sl"), 56n],
                            [sym("u<="), [sym("$x40"), sym("u2"), 13n, sym("sl")], sym("cap2")]
                          ],
                          [
                            sym("$x9"),
                            [sym("bp2"), [sym("$x40"), sym("m2"), 24n, sym("u2")]],
                            [sym("$x4"), [sym("i64->ptr"), sym("bp2")], 0n, 3n],
                            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp2")], 1n, [sym("trunc"), sym("i32"), sym("sl")]],
                            [
                              sym("let"),
                              [
                                [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp2"), 5n]]],
                                [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("so"), 16n]]],
                                [sym("k"), sym("i64"), 0n]
                              ],
                              [
                                sym("while"),
                                [sym("<"), sym("k"), sym("sl")],
                                [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                              ]
                            ],
                            [sym("store"), sym("i64"), sym("ep2"), 8n, [sym("$x40"), sym("u2"), 5n, sym("sl")]],
                            [sym("set!"), sym("done"), 1n]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("$x13"),
              sym("done"),
              [
                sym("progn"),
                [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("el"), [sym("+"), sym("depth"), 1n]],
                [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("sub"), 168n],
      [
        sym("let*"),
        [
          [sym("cnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
          [
            sym("root"),
            sym("val"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 16n]
          ],
          [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
          [
            sym("$x2"),
            sym("m"),
            [sym("load"), sym("i64"), sym("ep"), 0n],
            sym("u"),
            [sym("load"), sym("i64"), sym("ep"), 8n]
          ]
        ],
        [
          sym("if"),
          [sym("u<="), [sym("+"), sym("u"), 5n], [sym("load"), sym("i64"), sym("ep"), 16n]],
          [
            sym("let"),
            [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]]],
            [sym("$x4"), sym("bp"), 0n, 7n],
            [sym("store"), sym("i32"), sym("bp"), 1n, [sym("trunc"), sym("i32"), sym("cnt")]],
            [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 5n]]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 7n],
            [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("cnt")],
            [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]]
          ]
        ],
        [sym("call-void"), "rt_w2p_enc_hnode", sym("est"), sym("root"), [sym("+"), sym("depth"), 1n]],
        [sym("ret")]
      ]
    ],
    [
      sym("if"),
      [sym("or"), [sym("=="), sym("sub"), 72n], [sym("=="), sym("sub"), 216n]],
      [
        sym("let*"),
        [
          [
            sym("$x2"),
            sym("raw0"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n],
            sym("op"),
            [sym("if"), [sym("=="), sym("sub"), 72n], 8n, 11n]
          ],
          [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
          [
            sym("$x2"),
            sym("raw_v"),
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("sub"), 72n],
                [sym("=="), [sym("load"), sym("i64"), sym("ep"), 24n], 1n],
                [sym("=="), [sym("shr"), sym("raw0"), 32n], 0n]
              ],
              [
                sym("$x20"),
                sym("raw0"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n],
                32n
              ],
              sym("raw0")
            ],
            sym("m"),
            [sym("load"), sym("i64"), sym("ep"), 0n],
            sym("u"),
            [sym("load"), sym("i64"), sym("ep"), 8n]
          ]
        ],
        [
          sym("if"),
          [sym("u<="), [sym("+"), sym("u"), 9n], [sym("load"), sym("i64"), sym("ep"), 16n]],
          [
            sym("let"),
            [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]]],
            [sym("$x4"), sym("bp"), 0n, sym("op")],
            [sym("store"), sym("i64"), sym("bp"), 1n, sym("raw_v")],
            [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 9n]],
            [sym("ret")]
          ]
        ],
        [sym("call-void"), "rt_w2p_enc_u8", sym("est"), sym("op")],
        [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("raw_v")],
        [sym("ret")]
      ]
    ],
    [
      sym("if"),
      [sym("or"), [sym("=="), sym("sub"), 136n], [sym("=="), sym("sub"), 56n]],
      [
        sym("let"),
        [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]]],
        [
          sym("call-void"),
          "rt_w2p_enc_u8",
          sym("est"),
          [sym("if"), [sym("=="), sym("sub"), 136n], 12n, 21n]
        ],
        [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
        [
          sym("call-void"),
          "rt_w2p_enc_bytes",
          sym("est"),
          [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5n], 16n],
          [sym("shl"), sym("n"), 3n]
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("if"),
      [sym("or"), [sym("=="), sym("sub"), 88n], [sym("=="), sym("sub"), 184n]],
      [
        sym("let"),
        [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]]],
        [sym("call-void"), "rt_w2p_enc_u8", sym("est"), [sym("if"), [sym("=="), sym("sub"), 88n], 16n, 17n]],
        [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
        [
          sym("call-void"),
          "rt_w2p_enc_bytes",
          sym("est"),
          [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5n], 16n],
          [sym("shl"), sym("n"), 2n]
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("sub"), 248n],
      [
        sym("let"),
        [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]]],
        [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 18n],
        [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
        [
          sym("call-void"),
          "rt_w2p_enc_bytes",
          sym("est"),
          [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5n], 16n],
          sym("n")
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("if"),
      [sym("or"), [sym("=="), sym("sub"), 120n], [sym("=="), sym("sub"), 152n]],
      [
        sym("let"),
        [
          [sym("nf"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n]],
          [
            sym("tval"),
            sym("val"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]
          ]
        ],
        [
          sym("call-void"),
          "rt_w2p_enc_u8",
          sym("est"),
          [sym("if"), [sym("=="), sym("sub"), 120n], 13n, 14n]
        ],
        [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("nf")],
        [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]],
        [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("tval"), [sym("+"), sym("depth"), 1n]],
        [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]],
        [
          sym("call-void"),
          "rt_w2p_enc_bytes",
          sym("est"),
          [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5n], 16n],
          [sym("shl"), sym("nf"), 3n]
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("$x11"),
      [sym("=="), sym("sub"), 64n],
      [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0n],
      [sym("ret")]
    ],
    [
      sym("if"),
      [sym("=="), sym("sub"), 200n],
      [
        sym("let*"),
        [
          [sym("op2"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]],
          [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("op2"), 8n]],
          [
            sym("$x2"),
            sym("off"),
            [sym("load"), sym("i64"), sym("op2"), 16n],
            sym("slen"),
            [sym("load"), sym("i64"), sym("op2"), 24n]
          ]
        ],
        [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 15n],
        [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("slen")],
        [
          sym("call-void"),
          "rt_w2p_enc_bytes",
          sym("est"),
          [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n], 16n], sym("off")],
          sym("slen")
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("sub"), 176n],
      [
        sym("$x9"),
        [sym("is_rem"), [sym("$x6"), sym("est"), 24n]],
        [
          sym("$x11"),
          [sym("=="), sym("is_rem"), 1n],
          [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0n],
          [sym("ret")]
        ],
        [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 9n],
        [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]],
        [
          sym("$x9"),
          [sym("pend"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 16n]],
          [
            sym("$x11"),
            [
              sym("and"),
              [sym("!="), sym("pend"), 0n],
              [sym("!="), sym("pend"), 1n],
              [sym("!="), sym("pend"), 2n]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 64n]], 0n, 1n],
            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 56n]], 0n, 1n],
            [
              sym("$x9"),
              [sym("m_cur"), [sym("$x6"), sym("est"), 0n]],
              [
                sym("$x12"),
                sym("m_cur"),
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("m_cur")],
                  16n,
                  [sym("$x20"), [sym("$x6"), sym("m_cur"), 16n], 1n, 60n]
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("fslot"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]
              ]
            ],
            [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 19n],
            [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("pend")],
            [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]],
            [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("fslot"), [sym("+"), sym("depth"), 1n]],
            [sym("ret")]
          ]
        ]
      ]
    ]
  ]];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (sub-part 12.2). */
// local
function xaAirRtW2pLockG12S2(): unknown {
  return [sym("if"), [sym("=="), sym("tg"), 1n], [
    sym("let"),
    [
      [sym("cur"), sym("val"), sym("v")],
      [
        sym("sb_fast"),
        sym("b1"),
        [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2n], [sym("<"), sym("depth"), 256n]]
      ]
    ],
    [
      sym("while"),
      [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
      [
        sym("let*"),
        [
          [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]]],
          [sym("hd"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8n]],
          [sym("tl"), sym("val"), [sym("load"), sym("val"), sym("cp"), 16n]],
          [sym("$x2"), sym("hw"), [sym("val->i64"), sym("hd")], sym("htg"), [sym("and"), sym("hw"), 7n]],
          [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
          [
            sym("$x2"),
            sym("m"),
            [sym("load"), sym("i64"), sym("ep"), 0n],
            sym("u"),
            [sym("load"), sym("i64"), sym("ep"), 8n],
            sym("cap"),
            [sym("load"), sym("i64"), sym("ep"), 16n],
            sym("done"),
            0n
          ]
        ],
        [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]],
        [
          sym("if"),
          sym("sb_fast"),
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("htg"), 0n], [sym("u<="), [sym("+"), sym("u"), 10n], sym("cap")]],
            [
              sym("let"),
              [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]]],
              [sym("$x4"), sym("bp"), 0n, 5n],
              [sym("$x4"), sym("bp"), 1n, 1n],
              [sym("store"), sym("i64"), sym("bp"), 2n, [sym("sar"), sym("hw"), 3n]],
              [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 10n]],
              [sym("set!"), sym("done"), 1n]
            ],
            [
              sym("if"),
              [sym("and"), [sym("=="), sym("hw"), 7n], [sym("u<="), [sym("+"), sym("u"), 2n], sym("cap")]],
              [
                sym("let"),
                [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]]],
                [sym("$x4"), sym("bp"), 0n, 5n],
                [sym("$x4"), sym("bp"), 1n, 0n],
                [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 2n]],
                [sym("set!"), sym("done"), 1n]
              ],
              [
                sym("if"),
                [sym("=="), sym("htg"), 3n],
                [
                  sym("let*"),
                  [
                    [sym("ns"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("hw"), 3n]], 8n]],
                    [
                      sym("$x2"),
                      sym("no"),
                      [sym("-"), [sym("val->i64"), sym("ns")], 2n],
                      sym("nl"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8n]
                    ]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("u<="), sym("nl"), 56n],
                      [sym("u<="), [sym("$x40"), sym("u"), 14n, sym("nl")], sym("cap")]
                    ],
                    [
                      sym("$x9"),
                      [sym("bp"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]],
                      [sym("$x4"), [sym("i64->ptr"), sym("bp")], 0n, 5n],
                      [sym("$x4"), [sym("i64->ptr"), sym("bp")], 1n, 4n],
                      [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 2n, [sym("trunc"), sym("i32"), sym("nl")]],
                      [
                        sym("let"),
                        [
                          [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 6n]]],
                          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("no"), 16n]]],
                          [sym("k"), sym("i64"), 0n]
                        ],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("nl")],
                          [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                        ]
                      ],
                      [sym("store"), sym("i64"), sym("ep"), 8n, [sym("$x40"), sym("u"), 6n, sym("nl")]],
                      [sym("set!"), sym("done"), 1n]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("htg"), 2n],
                  [
                    sym("$x8"),
                    [
                      sym("so"),
                      [sym("-"), sym("hw"), 2n],
                      sym("sl"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("u<="), sym("sl"), 56n],
                        [sym("u<="), [sym("$x40"), sym("u"), 14n, sym("sl")], sym("cap")]
                      ],
                      [
                        sym("$x9"),
                        [sym("bp"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]],
                        [sym("$x4"), [sym("i64->ptr"), sym("bp")], 0n, 5n],
                        [sym("$x4"), [sym("i64->ptr"), sym("bp")], 1n, 3n],
                        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 2n, [sym("trunc"), sym("i32"), sym("sl")]],
                        [
                          sym("let"),
                          [
                            [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 6n]]],
                            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("so"), 16n]]],
                            [sym("k"), sym("i64"), 0n]
                          ],
                          [
                            sym("while"),
                            [sym("<"), sym("k"), sym("sl")],
                            [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                          ]
                        ],
                        [sym("store"), sym("i64"), sym("ep"), 8n, [sym("$x40"), sym("u"), 6n, sym("sl")]],
                        [sym("set!"), sym("done"), 1n]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ],
        [
          sym("$x13"),
          sym("done"),
          [
            sym("progn"),
            [
              sym("if"),
              [sym("u<"), sym("u"), sym("cap")],
              [
                sym("progn"),
                [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("m"), 24n]], sym("u"), 5n],
                [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 1n]]
              ],
              [
                sym("progn"),
                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 5n],
                [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]]
              ]
            ],
            [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("hd"), [sym("+"), sym("depth"), 1n]],
            [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]]
          ]
        ],
        [sym("set!"), sym("cur"), sym("tl")]
      ]
    ],
    [
      sym("let*"),
      [
        [sym("cw"), sym("i64"), [sym("val->i64"), sym("cur")]],
        [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
        [
          sym("$x2"),
          sym("m"),
          [sym("load"), sym("i64"), sym("ep"), 0n],
          sym("u"),
          [sym("load"), sym("i64"), sym("ep"), 8n]
        ]
      ],
      [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]],
      [
        sym("$x11"),
        [
          sym("and"),
          sym("sb_fast"),
          [sym("=="), sym("cw"), 7n],
          [sym("u<"), sym("u"), [sym("load"), sym("i64"), sym("ep"), 16n]]
        ],
        [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("m"), 24n]], sym("u"), 0n],
        [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 1n]],
        [sym("ret")]
      ]
    ],
    [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("cur"), [sym("+"), sym("depth"), 1n]],
    [sym("ret")]
  ]];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (part 12). */
// local
function xaAirRtW2pLockG12(): unknown {
  return [append([
    sym("routine"),
    "rt_w2p_enc_val",
    [[sym("est"), sym("i64")], [sym("v"), sym("val")], [sym("depth"), sym("i64")]],
    sym("->"),
    null
  ], [[sym("attrs"), sym("noguard")], [
    sym("$x9"),
    [sym("tc"), [sym("tc-load"), sym("base")], sym("slim"), [sym("tc-load"), sym("stack-limit")]],
    [
      sym("if"),
      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n], 2n],
      [
        sym("$x9"),
        [
          sym("f"),
          [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]], 0n], 1n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]], 0n, sym("f")],
        [
          sym("$x11"),
          [sym("<"), sym("f"), 0n],
          [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 4n],
          [sym("ret")]
        ]
      ]
    ],
    [
      sym("$x11"),
      [sym("and"), [sym("!="), sym("slim"), 0n], [sym("u<="), [sym("fp-get")], sym("slim")]],
      [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 3n],
      [sym("ret")]
    ]
  ], [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]], [
    sym("$x11"),
    [sym(">"), sym("depth"), 256n],
    [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0n],
    [sym("ret")]
  ], [
    sym("$x8"),
    [sym("w"), [sym("val->i64"), sym("v")], sym("tg"), [sym("and"), sym("w"), 7n]],
    [
      sym("$x13"),
      sym("tg"),
      [
        sym("let*"),
        [
          [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
          [
            sym("$x2"),
            sym("m"),
            [sym("load"), sym("i64"), sym("ep"), 0n],
            sym("u"),
            [sym("load"), sym("i64"), sym("ep"), 8n]
          ]
        ],
        [
          sym("if"),
          [sym("u<="), [sym("+"), sym("u"), 9n], [sym("load"), sym("i64"), sym("ep"), 16n]],
          [
            sym("let"),
            [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]]],
            [sym("$x4"), sym("bp"), 0n, 1n],
            [sym("store"), sym("i64"), sym("bp"), 1n, [sym("sar"), sym("w"), 3n]],
            [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 9n]],
            [sym("ret")]
          ]
        ],
        [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 1n],
        [sym("call-void"), "rt_w2p_enc_u64", sym("est"), [sym("sar"), sym("w"), 3n]],
        [sym("ret")]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("w"), 7n],
      [
        sym("let*"),
        [
          [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
          [
            sym("$x2"),
            sym("m"),
            [sym("load"), sym("i64"), sym("ep"), 0n],
            sym("u"),
            [sym("load"), sym("i64"), sym("ep"), 8n]
          ]
        ],
        [
          sym("$x11"),
          [sym("u<"), sym("u"), [sym("load"), sym("i64"), sym("ep"), 16n]],
          [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("m"), 24n]], sym("u"), 0n],
          [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 1n]],
          [sym("ret")]
        ],
        [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 0n],
        [sym("ret")]
      ]
    ],
    xaAirRtW2pLockG12S2(),
    [
      sym("if"),
      [sym("=="), sym("tg"), 3n],
      [
        sym("let*"),
        [
          [sym("ns"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 3n]], 8n]],
          [
            sym("$x2"),
            sym("no"),
            [sym("-"), [sym("val->i64"), sym("ns")], 2n],
            sym("nl"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8n]
          ],
          [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
          [
            sym("$x2"),
            sym("m"),
            [sym("load"), sym("i64"), sym("ep"), 0n],
            sym("u"),
            [sym("load"), sym("i64"), sym("ep"), 8n],
            sym("need"),
            [sym("+"), 5n, sym("nl")]
          ]
        ],
        [
          sym("$x11"),
          [
            sym("or"),
            [sym("=="), sym("m"), 0n],
            [sym("u>"), [sym("+"), sym("u"), sym("need")], [sym("load"), sym("i64"), sym("ep"), 16n]]
          ],
          [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("need")],
          [sym("set!"), sym("m"), [sym("$x6"), sym("est"), 0n]],
          [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]]
        ],
        [
          sym("$x9"),
          [
            sym("bp"),
            [sym("+"), [sym("+"), sym("m"), 24n], sym("u")],
            sym("cap2"),
            [sym("$x6"), sym("est"), 16n]
          ],
          [sym("$x4"), [sym("i64->ptr"), sym("bp")], 0n, 4n],
          [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 1n, [sym("trunc"), sym("i32"), sym("nl")]],
          [
            sym("if"),
            [
              sym("and"),
              [sym("<"), sym("nl"), 64n],
              [sym("u<="), [sym("+"), [sym("+"), sym("u"), sym("need")], 8n], sym("cap2")]
            ],
            [
              sym("let"),
              [
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]]],
                [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("no"), 16n]]],
                [sym("k"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("nl")],
                [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
              ]
            ],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]],
              [sym("i64->ptr"), [sym("+"), sym("no"), 16n]],
              sym("nl")
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8n, [sym("+"), sym("u"), sym("need")]],
          [sym("ret")]
        ]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("tg"), 2n],
      [
        sym("let*"),
        [
          [
            sym("$x2"),
            sym("obj"),
            [sym("-"), sym("w"), 2n],
            sym("slen"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]
          ],
          [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]]
        ],
        [
          sym("$x11"),
          [
            sym("and"),
            [sym("=="), [sym("load"), sym("i64"), sym("ep"), 24n], 0n],
            [sym("u>="), sym("slen"), 4096n]
          ],
          [sym("call-void"), "rt_w2p_enc_str", sym("est"), sym("v")],
          [sym("ret")]
        ],
        [
          sym("let"),
          [
            [
              sym("$x2"),
              sym("m"),
              [sym("load"), sym("i64"), sym("ep"), 0n],
              sym("u"),
              [sym("load"), sym("i64"), sym("ep"), 8n],
              sym("need"),
              [sym("+"), 5n, sym("slen")]
            ]
          ],
          [
            sym("$x11"),
            [
              sym("or"),
              [sym("=="), sym("m"), 0n],
              [sym("u>"), [sym("+"), sym("u"), sym("need")], [sym("load"), sym("i64"), sym("ep"), 16n]]
            ],
            [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("need")],
            [sym("set!"), sym("m"), [sym("$x6"), sym("est"), 0n]],
            [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]]
          ],
          [
            sym("$x8"),
            [
              sym("bp"),
              [sym("+"), [sym("+"), sym("m"), 24n], sym("u")],
              sym("src"),
              [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 2n], 16n],
              sym("cap2"),
              [sym("$x6"), sym("est"), 16n]
            ],
            [sym("$x4"), [sym("i64->ptr"), sym("bp")], 0n, 3n],
            [
              sym("store"),
              sym("i32"),
              [sym("i64->ptr"), sym("bp")],
              1n,
              [sym("trunc"), sym("i32"), sym("slen")]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("<"), sym("slen"), 64n],
                [sym("u<="), [sym("+"), [sym("+"), sym("u"), sym("need")], 8n], sym("cap2")]
              ],
              [
                sym("let"),
                [
                  [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]]],
                  [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
                  [sym("k"), sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("k"), sym("slen")],
                  [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                ]
              ],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]],
                [sym("i64->ptr"), sym("src")],
                sym("slen")
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8n, [sym("+"), sym("u"), sym("need")]],
            [sym("ret")]
          ]
        ]
      ]
    ],
    xaAirRtW2pLockG12S1(),
    [
      sym("if"),
      [sym("=="), sym("tg"), 6n],
      [
        sym("let*"),
        [
          [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 6n]]],
          [
            sym("$x2"),
            sym("sign"),
            [sym("load"), sym("i64"), sym("op"), 8n],
            sym("nl"),
            [sym("load"), sym("i64"), sym("op"), 16n]
          ]
        ],
        [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 2n],
        [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("sign")],
        [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("nl")],
        [
          sym("call-void"),
          "rt_w2p_enc_bytes",
          sym("est"),
          [sym("+"), [sym("-"), sym("w"), 6n], 24n],
          [sym("shl"), sym("nl"), 2n]
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("tg"), 4n],
      [
        sym("$x9"),
        [sym("is_rem"), [sym("$x6"), sym("est"), 24n]],
        [
          sym("$x11"),
          [sym("or"), [sym("=="), sym("is_rem"), 1n], [sym("!="), [sym("$x6"), sym("est"), 48n], 0n]],
          [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0n],
          [sym("ret")]
        ],
        [
          sym("let*"),
          [
            [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 4n]]],
            [
              sym("$x2"),
              sym("fn_p"),
              [sym("load"), sym("i64"), sym("cp"), 8n],
              sym("ar"),
              [sym("load"), sym("i64"), sym("cp"), 16n],
              sym("nenv"),
              [sym("load"), sym("i64"), sym("cp"), 24n]
            ],
            [sym("sv"), sym("val"), [sym("load"), sym("val"), sym("cp"), 32n]],
            [sym("i"), sym("i64"), 0n]
          ],
          [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 20n],
          [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("fn_p")],
          [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("ar")],
          [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("nenv")],
          [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]],
          [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("sv"), [sym("+"), sym("depth"), 1n]],
          [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("nenv")],
            [
              sym("let"),
              [
                [
                  sym("ev"),
                  sym("val"),
                  [
                    sym("loadx"),
                    sym("val"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 4n]],
                    sym("i"),
                    8n,
                    40n
                  ]
                ]
              ],
              [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("ev"), [sym("+"), sym("depth"), 1n]],
              [sym("$x13"), [sym("$x6"), sym("est"), 0n], [sym("ret")]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("ret")]
        ]
      ]
    ],
    [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0n]
  ]])];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (part 13). */
// local
function xaAirRtW2pLockG13(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_encode_impl",
      [[sym("v"), sym("val")], [sym("is_remote"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_ext_bytes_prescan_no_host_chk", [sym("val->i64"), sym("v")]], 0n],
        [sym("ret"), 0n, 1n]
      ],
      [
        sym("$x9"),
        [sym("msg"), [sym("call"), "rt_w2p_msg_alloc", 0n]],
        [sym("if"), [sym("=="), sym("msg"), 0n], [sym("ret"), 0n, 2n]],
        [
          sym("let*"),
          [
            [sym("est"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 56n]]],
            [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]]
          ],
          [
            sym("$x3"),
            sym("ep"),
            0n,
            sym("msg"),
            8n,
            0n,
            16n,
            [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("msg")], 8n], 24n],
            24n,
            [sym("and"), sym("is_remote"), 255n],
            32n,
            1n,
            40n,
            0n,
            48n,
            [sym("shr"), sym("is_remote"), 8n]
          ],
          [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("v"), 0n],
          [
            sym("let*"),
            [
              [sym("ep2"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
              [
                sym("$x2"),
                sym("fmsg"),
                [sym("load"), sym("i64"), sym("ep2"), 0n],
                sym("used"),
                [sym("load"), sym("i64"), sym("ep2"), 8n],
                sym("ek"),
                [sym("load"), sym("i64"), sym("ep2"), 40n]
              ]
            ],
            [sym("$x13"), sym("fmsg"), [sym("ret"), 0n, sym("ek")]],
            [
              sym("let"),
              [[sym("old_fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fmsg")], 16n]]],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("fmsg")],
                16n,
                [sym("or"), [sym("and"), sym("old_fl"), [sym("shl"), 1n, 60n]], sym("used")]
              ],
              [sym("ret"), sym("fmsg"), 0n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_wire_encode_status",
      [[sym("v"), sym("val")], [sym("is_remote"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let-mv"),
        [[sym("fmsg"), sym("i64")], [sym("ek"), sym("i64")]],
        [sym("call"), "rt_w2p_encode_impl", sym("v"), sym("is_remote")],
        [sym("ret"), sym("fmsg"), [sym("if"), [sym("!="), sym("fmsg"), 0n], 1n, 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_wire_encode",
      [[sym("v"), sym("val")], [sym("is_remote"), sym("i64")]],
      sym("i64"),
      [
        sym("let-mv"),
        [[sym("fmsg"), sym("i64")], [sym("ek"), sym("i64")]],
        [sym("call"), "rt_w2p_encode_impl", sym("v"), sym("is_remote")],
        [sym("if"), [sym("!="), sym("fmsg"), 0n], [sym("ret"), sym("fmsg")]],
        [
          sym("if"),
          [sym("=="), sym("ek"), 1n],
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_eb_escape"]],
          [
            sym("if"),
            [sym("=="), sym("ek"), 2n],
            [sym("call-void"), "rt_gc_oom"],
            [
              sym("if"),
              [sym("=="), sym("ek"), 3n],
              [sym("call-void"), "rt_sb_stack_err"],
              [
                sym("if"),
                [sym("=="), sym("ek"), 4n],
                [sym("call-void"), "rt_sandbox_fuel_err"],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_unser"]]
              ]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_dec_fail",
      [[sym("cst"), sym("i64")]],
      sym("val"),
      [
        sym("let"),
        [[sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cst")]]],
        [sym("store"), sym("i64"), sym("cp"), 16n, 0n],
        [
          sym("$x13"),
          [sym("load"), sym("i64"), sym("cp"), 24n],
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_msg_err"]]
        ],
        [sym("ret"), [null]]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.1). */
// local
function xaAirRtW2pLockG14S1(): unknown {
  return [
    sym("if"),
    [sym("=="), sym("op"), 5n],
    [
      sym("let"),
      [
        [sym("rlst"), sym("val"), [null]],
        [sym("cont"), sym("i64"), 1n],
        [
          sym("sb_fast"),
          sym("b1"),
          [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2n], [sym("<"), sym("depth"), 256n]]
        ]
      ],
      [
        sym("while"),
        [sym("!="), sym("cont"), 0n],
        [
          sym("let"),
          [
            [sym("el"), sym("val"), [null]],
            [
              sym("$x2"),
              sym("c0"),
              [sym("$x6"), sym("cst"), 0n],
              sym("e0"),
              [sym("$x6"), sym("cst"), 8n],
              sym("fast"),
              0n
            ]
          ],
          [
            sym("if"),
            [sym("and"), sym("sb_fast"), [sym("u<"), sym("c0"), sym("e0")]],
            [
              sym("$x9"),
              [sym("eop"), [sym("$x5"), [sym("i64->ptr"), sym("c0")], 0n]],
              [
                sym("$x13"),
                sym("eop"),
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c0"), 1n]],
                  [sym("set!"), sym("fast"), 1n]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("=="), sym("eop"), 1n], [sym("u<="), [sym("+"), sym("c0"), 9n], sym("e0")]],
                  [
                    sym("$x9"),
                    [sym("xv"), [sym("$x6"), sym("c0"), 1n]],
                    [
                      sym("$x11"),
                      [sym("=="), [sym("sar"), [sym("shl"), sym("xv"), 3n], 3n], sym("xv")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c0"), 9n]],
                      [sym("$x10"), sym("el"), [sym("fix-word"), [sym("shl"), sym("xv"), 3n]], sym("fast"), 1n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("eop"), 4n], [sym("u<="), [sym("+"), sym("c0"), 5n], sym("e0")]],
                    [
                      sym("$x9"),
                      [sym("slen"), [sym("$x29"), [sym("i64->ptr"), sym("c0")], 1n], sym("p0"), [sym("+"), sym("c0"), 5n]],
                      [
                        sym("$x11"),
                        [
                          sym("and"),
                          [sym("u<="), sym("slen"), 4096n],
                          [sym("u<="), [sym("+"), sym("p0"), sym("slen")], sym("e0")]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("p0"), sym("slen")]],
                        [
                          sym("$x10"),
                          sym("el"),
                          [sym("call"), "rt_intern_buf_ptr", sym("p0"), sym("slen")],
                          sym("fast"),
                          1n
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("and"), [sym("=="), sym("eop"), 3n], [sym("u<="), [sym("+"), sym("c0"), 5n], sym("e0")]],
                      [
                        sym("$x9"),
                        [sym("slen"), [sym("$x29"), [sym("i64->ptr"), sym("c0")], 1n], sym("p0"), [sym("+"), sym("c0"), 5n]],
                        [
                          sym("$x11"),
                          [
                            sym("and"),
                            [sym("u<="), sym("slen"), 67108864n],
                            [sym("u<="), [sym("+"), sym("p0"), sym("slen")], sym("e0")]
                          ],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("p0"), sym("slen")]],
                          [
                            sym("$x10"),
                            sym("el"),
                            [sym("call"), "rt_w1s_str_from_buf", sym("p0"), sym("slen")],
                            sym("fast"),
                            1n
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
            sym("$x13"),
            sym("fast"),
            [
              sym("progn"),
              [sym("set!"), sym("el"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]],
              [sym("$x13"), [sym("$x6"), sym("cst"), 16n], [sym("ret"), [null]]]
            ]
          ],
          [
            sym("$x8"),
            [sym("hp0"), [sym("hp-get")], sym("nxt"), [sym("+"), sym("hp0"), 24n]],
            [
              sym("if"),
              [sym("and"), [sym("u>="), sym("nxt"), sym("hp0")], [sym("u<="), sym("nxt"), [sym("hl-get")]]],
              [
                sym("let"),
                [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]]],
                [sym("hp-set"), sym("nxt")],
                [sym("store"), sym("i64"), sym("pp"), 0n, 6152n],
                [sym("store"), sym("val"), sym("pp"), 8n, sym("el")],
                [sym("store"), sym("val"), sym("pp"), 16n, sym("rlst")],
                [sym("set!"), sym("rlst"), [sym("i64->val"), [sym("or"), sym("hp0"), 1n]]]
              ],
              [sym("set!"), sym("rlst"), [sym("call"), "rt_b_cons", sym("el"), sym("rlst")]]
            ]
          ]
        ],
        [
          sym("$x9"),
          [sym("nc"), [sym("$x6"), sym("cst"), 0n], sym("ne"), [sym("$x6"), sym("cst"), 8n]],
          [sym("$x14"), [sym("u>="), sym("nc"), sym("ne")], [sym("call"), "rt_w2p_dec_fail", sym("cst")]],
          [
            sym("if"),
            [sym("=="), [sym("$x5"), [sym("i64->ptr"), sym("nc")], 0n], 5n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("nc"), 1n]],
            [sym("set!"), sym("cont"), 0n]
          ]
        ]
      ],
      [
        sym("let"),
        [
          [sym("tl"), sym("val"), [null]],
          [sym("$x2"), sym("c1"), [sym("$x6"), sym("cst"), 0n], sym("e1"), [sym("$x6"), sym("cst"), 8n]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            sym("sb_fast"),
            [sym("u<"), sym("c1"), sym("e1")],
            [sym("=="), [sym("$x5"), [sym("i64->ptr"), sym("c1")], 0n], 0n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c1"), 1n]],
          [
            sym("progn"),
            [sym("set!"), sym("tl"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]],
            [sym("$x13"), [sym("$x6"), sym("cst"), 16n], [sym("ret"), [null]]]
          ]
        ],
        [
          sym("let"),
          [
            [sym("acc"), sym("val"), sym("tl")],
            [sym("rc"), sym("val"), sym("rlst")],
            [
              sym("$x2"),
              sym("ns"),
              [sym("tc-load"), sym("nursery-start")],
              sym("ne"),
              [sym("tc-load"), sym("nursery-end")]
            ]
          ],
          [
            sym("while"),
            [sym("=="), [sym("and"), [sym("val->i64"), sym("rc")], 7n], 1n],
            [
              sym("let*"),
              [
                [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("rc")], 1n]],
                [sym("nx"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 16n]]
              ],
              [
                sym("if"),
                [sym("and"), [sym("u>="), sym("obj"), sym("ns")], [sym("u<"), sym("obj"), sym("ne")]],
                [sym("store"), sym("val"), [sym("i64->ptr"), sym("obj")], 16n, sym("acc")],
                [sym("call-void"), "rt_rem_slot", [sym("+"), sym("obj"), 16n], [sym("val->i64"), sym("acc")]]
              ],
              [sym("$x10"), sym("acc"), sym("rc"), sym("rc"), sym("nx")]
            ]
          ],
          [sym("ret"), sym("acc")]
        ]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.2). */
// local
function xaAirRtW2pLockG14S2(): unknown {
  return [
    sym("$x11"),
    [sym("=="), sym("op"), 7n],
    [
      sym("$x14"),
      [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")],
      [sym("call"), "rt_w2p_dec_fail", sym("cst")]
    ],
    [
      sym("$x9"),
      [
        sym("cnt"),
        [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0n],
        sym("p0"),
        [sym("+"), sym("cur"), 4n]
      ],
      [
        sym("$x14"),
        [
          sym("or"),
          [sym("u>"), sym("cnt"), 16777216n],
          [sym("u>"), [sym("shl"), sym("cnt"), 1n], [sym("-"), sym("end"), sym("p0")]]
        ],
        [sym("call"), "rt_w2p_dec_fail", sym("cst")]
      ],
      [sym("store"), sym("i64"), sym("cp"), 0n, sym("p0")],
      [
        sym("let"),
        [
          [sym("m"), sym("val"), [sym("call"), "rt_b_make_map"]],
          [
            sym("sb_fast"),
            sym("b1"),
            [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2n], [sym("<"), sym("depth"), 256n]]
          ],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("cnt")],
          [
            sym("let"),
            [
              [sym("mk"), sym("val"), [null]],
              [
                sym("$x2"),
                sym("c0"),
                [sym("$x6"), sym("cst"), 0n],
                sym("e0"),
                [sym("$x6"), sym("cst"), 8n],
                sym("kfast"),
                0n
              ]
            ],
            [
              sym("if"),
              [sym("and"), sym("sb_fast"), [sym("u<"), sym("c0"), sym("e0")]],
              [
                sym("$x9"),
                [sym("kop"), [sym("$x5"), [sym("i64->ptr"), sym("c0")], 0n]],
                [
                  sym("if"),
                  [sym("and"), [sym("=="), sym("kop"), 4n], [sym("u<="), [sym("+"), sym("c0"), 5n], sym("e0")]],
                  [
                    sym("$x9"),
                    [
                      sym("slen"),
                      [sym("$x29"), [sym("i64->ptr"), sym("c0")], 1n],
                      sym("kp0"),
                      [sym("+"), sym("c0"), 5n]
                    ],
                    [
                      sym("$x11"),
                      [
                        sym("and"),
                        [sym("u<="), sym("slen"), 4096n],
                        [sym("u<="), [sym("+"), sym("kp0"), sym("slen")], sym("e0")]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("kp0"), sym("slen")]],
                      [
                        sym("$x10"),
                        sym("mk"),
                        [sym("call"), "rt_intern_buf_ptr", sym("kp0"), sym("slen")],
                        sym("kfast"),
                        1n
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("kop"), 1n], [sym("u<="), [sym("+"), sym("c0"), 9n], sym("e0")]],
                    [
                      sym("$x9"),
                      [sym("xv"), [sym("$x6"), sym("c0"), 1n]],
                      [
                        sym("$x11"),
                        [sym("=="), [sym("sar"), [sym("shl"), sym("xv"), 3n], 3n], sym("xv")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c0"), 9n]],
                        [sym("$x10"), sym("mk"), [sym("fix-word"), [sym("shl"), sym("xv"), 3n]], sym("kfast"), 1n]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("$x13"),
              sym("kfast"),
              [
                sym("progn"),
                [sym("set!"), sym("mk"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]],
                [sym("$x13"), [sym("$x6"), sym("cst"), 16n], [sym("ret"), [null]]]
              ]
            ],
            [
              sym("let"),
              [
                [sym("mv"), sym("val"), [null]],
                [
                  sym("$x2"),
                  sym("c1"),
                  [sym("$x6"), sym("cst"), 0n],
                  sym("e1"),
                  [sym("$x6"), sym("cst"), 8n],
                  sym("vfast"),
                  0n
                ]
              ],
              [
                sym("if"),
                [sym("and"), sym("sb_fast"), [sym("u<"), sym("c1"), sym("e1")]],
                [
                  sym("$x9"),
                  [sym("vop"), [sym("$x5"), [sym("i64->ptr"), sym("c1")], 0n]],
                  [
                    sym("$x13"),
                    sym("vop"),
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c1"), 1n]],
                      [sym("set!"), sym("vfast"), 1n]
                    ],
                    [
                      sym("if"),
                      [sym("and"), [sym("=="), sym("vop"), 1n], [sym("u<="), [sym("+"), sym("c1"), 9n], sym("e1")]],
                      [
                        sym("$x9"),
                        [sym("xv"), [sym("$x6"), sym("c1"), 1n]],
                        [
                          sym("$x11"),
                          [sym("=="), [sym("sar"), [sym("shl"), sym("xv"), 3n], 3n], sym("xv")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c1"), 9n]],
                          [sym("$x10"), sym("mv"), [sym("fix-word"), [sym("shl"), sym("xv"), 3n]], sym("vfast"), 1n]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("vop"), 3n], [sym("u<="), [sym("+"), sym("c1"), 5n], sym("e1")]],
                        [
                          sym("$x9"),
                          [
                            sym("slen"),
                            [sym("$x29"), [sym("i64->ptr"), sym("c1")], 1n],
                            sym("vp0"),
                            [sym("+"), sym("c1"), 5n]
                          ],
                          [
                            sym("$x11"),
                            [
                              sym("and"),
                              [sym("u<="), sym("slen"), 67108864n],
                              [sym("u<="), [sym("+"), sym("vp0"), sym("slen")], sym("e1")]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("vp0"), sym("slen")]],
                            [
                              sym("$x10"),
                              sym("mv"),
                              [sym("call"), "rt_w1s_str_from_buf", sym("vp0"), sym("slen")],
                              sym("vfast"),
                              1n
                            ]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("and"), [sym("=="), sym("vop"), 4n], [sym("u<="), [sym("+"), sym("c1"), 5n], sym("e1")]],
                          [
                            sym("$x9"),
                            [
                              sym("slen"),
                              [sym("$x29"), [sym("i64->ptr"), sym("c1")], 1n],
                              sym("vp0"),
                              [sym("+"), sym("c1"), 5n]
                            ],
                            [
                              sym("$x11"),
                              [
                                sym("and"),
                                [sym("u<="), sym("slen"), 4096n],
                                [sym("u<="), [sym("+"), sym("vp0"), sym("slen")], sym("e1")]
                              ],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("vp0"), sym("slen")]],
                              [
                                sym("$x10"),
                                sym("mv"),
                                [sym("call"), "rt_intern_buf_ptr", sym("vp0"), sym("slen")],
                                sym("vfast"),
                                1n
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
                sym("$x13"),
                sym("vfast"),
                [
                  sym("progn"),
                  [sym("set!"), sym("mv"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]],
                  [sym("$x13"), [sym("$x6"), sym("cst"), 16n], [sym("ret"), [null]]]
                ]
              ],
              [sym("set!"), sym("m"), [sym("call"), "rt_fbip_map_put", sym("m"), sym("mk"), sym("mv")]]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), sym("m")]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.3). */
// local
function xaAirRtW2pLockG14S3(): unknown {
  return [
    sym("$x11"),
    [sym("=="), sym("op"), 6n],
    [
      sym("$x14"),
      [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")],
      [sym("call"), "rt_w2p_dec_fail", sym("cst")]
    ],
    [
      sym("$x9"),
      [
        sym("cnt"),
        [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0n],
        sym("p0"),
        [sym("+"), sym("cur"), 4n]
      ],
      [
        sym("$x14"),
        [
          sym("or"),
          [sym("u>"), sym("cnt"), 33554432n],
          [sym("u>"), sym("cnt"), [sym("-"), sym("end"), sym("p0")]]
        ],
        [sym("call"), "rt_w2p_dec_fail", sym("cst")]
      ],
      [sym("store"), sym("i64"), sym("cp"), 0n, sym("p0")],
      [
        sym("let"),
        [
          [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("cnt")]],
          [
            sym("sb_fast"),
            sym("b1"),
            [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2n], [sym("<"), sym("depth"), 256n]]
          ],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("cnt")],
          [
            sym("let"),
            [
              [sym("el"), sym("val"), [null]],
              [
                sym("$x2"),
                sym("c0"),
                [sym("$x6"), sym("cst"), 0n],
                sym("e0"),
                [sym("$x6"), sym("cst"), 8n],
                sym("fast"),
                0n
              ]
            ],
            [
              sym("if"),
              [sym("and"), sym("sb_fast"), [sym("u<"), sym("c0"), sym("e0")]],
              [
                sym("$x9"),
                [sym("eop"), [sym("$x5"), [sym("i64->ptr"), sym("c0")], 0n]],
                [
                  sym("$x13"),
                  sym("eop"),
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c0"), 1n]],
                    [sym("set!"), sym("fast"), 1n]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("eop"), 1n], [sym("u<="), [sym("+"), sym("c0"), 9n], sym("e0")]],
                    [
                      sym("$x9"),
                      [sym("xv"), [sym("$x6"), sym("c0"), 1n]],
                      [
                        sym("$x11"),
                        [sym("=="), [sym("sar"), [sym("shl"), sym("xv"), 3n], 3n], sym("xv")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c0"), 9n]],
                        [sym("$x10"), sym("el"), [sym("fix-word"), [sym("shl"), sym("xv"), 3n]], sym("fast"), 1n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("and"), [sym("=="), sym("eop"), 4n], [sym("u<="), [sym("+"), sym("c0"), 5n], sym("e0")]],
                      [
                        sym("$x9"),
                        [
                          sym("slen"),
                          [sym("$x29"), [sym("i64->ptr"), sym("c0")], 1n],
                          sym("sp0"),
                          [sym("+"), sym("c0"), 5n]
                        ],
                        [
                          sym("$x11"),
                          [
                            sym("and"),
                            [sym("u<="), sym("slen"), 4096n],
                            [sym("u<="), [sym("+"), sym("sp0"), sym("slen")], sym("e0")]
                          ],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("sp0"), sym("slen")]],
                          [
                            sym("$x10"),
                            sym("el"),
                            [sym("call"), "rt_intern_buf_ptr", sym("sp0"), sym("slen")],
                            sym("fast"),
                            2n
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("eop"), 3n], [sym("u<="), [sym("+"), sym("c0"), 5n], sym("e0")]],
                        [
                          sym("$x9"),
                          [
                            sym("slen"),
                            [sym("$x29"), [sym("i64->ptr"), sym("c0")], 1n],
                            sym("sp0"),
                            [sym("+"), sym("c0"), 5n]
                          ],
                          [
                            sym("$x11"),
                            [
                              sym("and"),
                              [sym("u<="), sym("slen"), 67108864n],
                              [sym("u<="), [sym("+"), sym("sp0"), sym("slen")], sym("e0")]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("sp0"), sym("slen")]],
                            [
                              sym("$x10"),
                              sym("el"),
                              [sym("call"), "rt_w1s_str_from_buf", sym("sp0"), sym("slen")],
                              sym("fast"),
                              2n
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
              [sym("=="), sym("fast"), 1n],
              [
                sym("storex"),
                sym("val"),
                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("out")], 5n]],
                sym("i"),
                8n,
                16n,
                sym("el")
              ],
              [
                sym("progn"),
                [
                  sym("$x13"),
                  sym("fast"),
                  [
                    sym("progn"),
                    [sym("set!"), sym("el"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]],
                    [sym("$x13"), [sym("$x6"), sym("cst"), 16n], [sym("ret"), [null]]]
                  ]
                ],
                [
                  sym("$x9"),
                  [
                    sym("vobj"),
                    [sym("-"), [sym("val->i64"), sym("out")], 5n],
                    sym("ns"),
                    [sym("tc-load"), sym("nursery-start")],
                    sym("ne"),
                    [sym("tc-load"), sym("nursery-end")]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym("u>="), sym("vobj"), sym("ns")], [sym("u<"), sym("vobj"), sym("ne")]],
                    [sym("storex"), sym("val"), [sym("i64->ptr"), sym("vobj")], sym("i"), 8n, 16n, sym("el")],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), sym("vobj"), [sym("+"), 16n, [sym("shl"), sym("i"), 3n]]],
                      [sym("val->i64"), sym("el")]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), sym("out")]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.4). */
// local
function xaAirRtW2pLockG14S4(): unknown {
  return [
    sym("$x11"),
    [
      sym("or"),
      [sym("=="), sym("op"), 12n],
      [sym("=="), sym("op"), 21n],
      [sym("=="), sym("op"), 16n],
      [sym("=="), sym("op"), 17n],
      [sym("=="), sym("op"), 18n]
    ],
    [
      sym("$x14"),
      [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")],
      [sym("call"), "rt_w2p_dec_fail", sym("cst")]
    ],
    [
      sym("$x8"),
      [
        sym("cnt"),
        [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0n],
        sym("p0"),
        [sym("+"), sym("cur"), 4n],
        sym("eb"),
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("op"), 12n], [sym("=="), sym("op"), 21n]],
          8n,
          [sym("if"), [sym("=="), sym("op"), 18n], 1n, 4n]
        ],
        sym("maxc"),
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("op"), 12n], [sym("=="), sym("op"), 21n]],
          33554430n,
          [sym("if"), [sym("=="), sym("op"), 18n], 268435456n, 134217724n]
        ],
        sym("sub"),
        [
          sym("if"),
          [sym("=="), sym("op"), 12n],
          136n,
          [
            sym("if"),
            [sym("=="), sym("op"), 21n],
            56n,
            [sym("if"), [sym("=="), sym("op"), 16n], 88n, [sym("if"), [sym("=="), sym("op"), 17n], 184n, 248n]]
          ]
        ],
        sym("dbytes"),
        [sym("*"), sym("cnt"), sym("eb")]
      ],
      [
        sym("$x14"),
        [
          sym("or"),
          [sym("u>"), sym("cnt"), sym("maxc")],
          [sym("u>"), [sym("+"), sym("p0"), sym("dbytes")], sym("end")]
        ],
        [sym("call"), "rt_w2p_dec_fail", sym("cst")]
      ],
      [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p0"), sym("dbytes")]],
      [
        sym("$x8"),
        [
          sym("totb"),
          [sym("and"), [sym("+"), [sym("+"), 16n, sym("dbytes")], 7n], -8n],
          sym("p"),
          [sym("call"), "rt_alloc", sym("totb")]
        ],
        [
          sym("$x3"),
          [sym("i64->ptr"), sym("p")],
          0n,
          [sym("or"), [sym("shl"), sym("totb"), 8n], sym("sub")],
          8n,
          sym("cnt")
        ],
        [
          sym("if"),
          [sym(">"), sym("totb"), 16n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("totb")]], -8n, 0n]
        ],
        [
          sym("if"),
          [sym(">"), sym("dbytes"), 0n],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("p"), 16n]],
            [sym("i64->ptr"), sym("p0")],
            sym("dbytes")
          ]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.5). */
// local
function xaAirRtW2pLockG14S5(): unknown {
  return [
    sym("$x11"),
    [sym("or"), [sym("=="), sym("op"), 13n], [sym("=="), sym("op"), 14n]],
    [
      sym("$x14"),
      [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")],
      [sym("call"), "rt_w2p_dec_fail", sym("cst")]
    ],
    [
      sym("$x9"),
      [
        sym("nf"),
        [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0n],
        sym("sub"),
        [sym("if"), [sym("=="), sym("op"), 13n], 120n, 152n]
      ],
      [sym("$x14"), [sym("u>"), sym("nf"), 33554432n], [sym("call"), "rt_w2p_dec_fail", sym("cst")]],
      [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("cur"), 4n]],
      [
        sym("let"),
        [[sym("tval"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]]],
        [sym("$x13"), [sym("$x6"), sym("cst"), 16n], [sym("ret"), [null]]],
        [
          sym("$x14"),
          [sym("!="), [sym("and"), [sym("val->i64"), sym("tval")], 7n], 3n],
          [sym("call"), "rt_w2p_dec_fail", sym("cst")]
        ],
        [
          sym("$x8"),
          [
            sym("c2"),
            [sym("$x6"), sym("cst"), 0n],
            sym("e2"),
            [sym("$x6"), sym("cst"), 8n],
            sym("dbytes"),
            [sym("shl"), sym("nf"), 3n]
          ],
          [
            sym("$x14"),
            [sym("u>"), [sym("+"), sym("c2"), sym("dbytes")], sym("e2")],
            [sym("call"), "rt_w2p_dec_fail", sym("cst")]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c2"), sym("dbytes")]],
          [
            sym("$x8"),
            [sym("totb"), [sym("+"), 16n, sym("dbytes")], sym("p"), [sym("call"), "rt_alloc", sym("totb")]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("p")],
              0n,
              [sym("or"), [sym("shl"), sym("totb"), 8n], sym("sub")]
            ],
            [sym("store"), sym("val"), [sym("i64->ptr"), sym("p")], 8n, sym("tval")],
            [
              sym("if"),
              [sym(">"), sym("dbytes"), 0n],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("p"), 16n]],
                [sym("i64->ptr"), sym("c2")],
                sym("dbytes")
              ]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
          ]
        ]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.6). */
// local
function xaAirRtW2pLockG14S6(): unknown {
  return [
    sym("$x11"),
    [sym("=="), sym("op"), 20n],
    [
      sym("$x14"),
      [sym("or"), [sym("!="), sym("is_rem"), 0n], [sym("u>"), [sym("+"), sym("cur"), 20n], sym("end")]],
      [sym("call"), "rt_w2p_dec_fail", sym("cst")]
    ],
    [
      sym("$x9"),
      [
        sym("fn_p"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n],
        sym("ar"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n],
        sym("nenv"),
        [sym("$x29"), [sym("i64->ptr"), sym("cur")], 16n],
        sym("p0"),
        [sym("+"), sym("cur"), 20n]
      ],
      [
        sym("$x14"),
        [
          sym("or"),
          [sym("u>"), sym("nenv"), 65536n],
          [sym("u>"), sym("nenv"), [sym("-"), sym("end"), sym("p0")]]
        ],
        [sym("call"), "rt_w2p_dec_fail", sym("cst")]
      ],
      [sym("store"), sym("i64"), sym("cp"), 0n, sym("p0")],
      [
        sym("let"),
        [[sym("sv"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]]],
        [sym("$x13"), [sym("$x6"), sym("cst"), 16n], [sym("ret"), [null]]],
        [
          sym("let"),
          [
            [
              sym("clo"),
              sym("val"),
              [sym("call"), "rt_alloc_clo", sym("fn_p"), sym("ar"), sym("nenv"), sym("sv")]
            ],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("nenv")],
            [
              sym("let"),
              [[sym("ev"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]]],
              [sym("$x13"), [sym("$x6"), sym("cst"), 16n], [sym("ret"), [null]]],
              [
                sym("$x9"),
                [
                  sym("cobj"),
                  [sym("-"), [sym("val->i64"), sym("clo")], 4n],
                  sym("ns"),
                  [sym("tc-load"), sym("nursery-start")],
                  sym("ne"),
                  [sym("tc-load"), sym("nursery-end")]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("u>="), sym("cobj"), sym("ns")], [sym("u<"), sym("cobj"), sym("ne")]],
                  [sym("storex"), sym("val"), [sym("i64->ptr"), sym("cobj")], sym("i"), 8n, 40n, sym("ev")],
                  [
                    sym("call-void"),
                    "rt_rem_slot",
                    [sym("+"), sym("cobj"), [sym("+"), 40n, [sym("shl"), sym("i"), 3n]]],
                    [sym("val->i64"), sym("ev")]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("ret"), sym("clo")]
        ]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (part 14). */
// local
function xaAirRtW2pLockG14(): unknown {
  return [append([
    sym("routine"),
    "rt_w2p_dec_val",
    [[sym("$x7"), sym("cst"), sym("depth")]],
    sym("->"),
    [sym("val")]
  ], [[sym("$x14"), [sym(">"), sym("depth"), 256n], [sym("call"), "rt_w2p_dec_fail", sym("cst")]], [sym("if"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n], [sym("call-void"), "rt_w1s_sb_tick"]], [sym("let*"), [
    [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cst")]],
    [
      sym("$x2"),
      sym("cur"),
      [sym("load"), sym("i64"), sym("cp"), 0n],
      sym("end"),
      [sym("load"), sym("i64"), sym("cp"), 8n],
      sym("is_rem"),
      [sym("load"), sym("i64"), sym("cp"), 24n]
    ]
  ], [sym("$x14"), [sym("u>="), sym("cur"), sym("end")], [sym("call"), "rt_w2p_dec_fail", sym("cst")]], [
    sym("$x9"),
    [sym("op"), [sym("$x5"), [sym("i64->ptr"), sym("cur")], 0n]],
    [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 1n]],
    [sym("store"), sym("i64"), sym("cp"), 0n, sym("cur")],
    [
      sym("$x11"),
      [sym("=="), sym("op"), 1n],
      [
        sym("$x14"),
        [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")],
        [sym("call"), "rt_w2p_dec_fail", sym("cst")]
      ],
      [
        sym("$x9"),
        [sym("xv"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
        [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("cur"), 8n]],
        [
          sym("$x14"),
          [sym("!="), [sym("sar"), [sym("shl"), sym("xv"), 3n], 3n], sym("xv")],
          [sym("call"), "rt_w2p_dec_fail", sym("cst")]
        ],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("xv"), 3n]]]
      ]
    ],
    [sym("if"), [sym("=="), sym("op"), 0n], [sym("ret"), [null]]],
    xaAirRtW2pLockG14S1(),
    [
      sym("$x11"),
      [sym("=="), sym("op"), 3n],
      [
        sym("$x14"),
        [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")],
        [sym("call"), "rt_w2p_dec_fail", sym("cst")]
      ],
      [
        sym("$x9"),
        [
          sym("slen"),
          [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0n],
          sym("p0"),
          [sym("+"), sym("cur"), 4n]
        ],
        [
          sym("$x14"),
          [
            sym("or"),
            [sym("u>"), sym("slen"), 67108864n],
            [sym("u>"), [sym("+"), sym("p0"), sym("slen")], sym("end")]
          ],
          [sym("call"), "rt_w2p_dec_fail", sym("cst")]
        ],
        [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p0"), sym("slen")]],
        [sym("ret"), [sym("call"), "rt_w1s_str_from_buf", sym("p0"), sym("slen")]]
      ]
    ],
    [
      sym("$x11"),
      [sym("=="), sym("op"), 4n],
      [
        sym("$x14"),
        [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")],
        [sym("call"), "rt_w2p_dec_fail", sym("cst")]
      ],
      [
        sym("$x9"),
        [
          sym("slen"),
          [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0n],
          sym("p0"),
          [sym("+"), sym("cur"), 4n]
        ],
        [
          sym("$x14"),
          [
            sym("or"),
            [sym("u>"), sym("slen"), 4096n],
            [sym("u>"), [sym("+"), sym("p0"), sym("slen")], sym("end")]
          ],
          [sym("call"), "rt_w2p_dec_fail", sym("cst")]
        ],
        [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p0"), sym("slen")]],
        [sym("ret"), [sym("call"), "rt_intern_buf_ptr", sym("p0"), sym("slen")]]
      ]
    ],
    xaAirRtW2pLockG14S3(),
    xaAirRtW2pLockG14S2(),
    [
      sym("$x11"),
      [sym("=="), sym("op"), 10n],
      [
        sym("$x14"),
        [sym("or"), [sym("!="), sym("is_rem"), 0n], [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")]],
        [sym("call"), "rt_w2p_dec_fail", sym("cst")]
      ],
      [
        sym("$x8"),
        [
          sym("sv"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n],
          sym("m"),
          [sym("-"), [sym("-"), sym("sv"), 2n], 16n],
          sym("sb"),
          [sym("tc-load"), sym("sandbox")]
        ],
        [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("cur"), 8n]],
        [
          sym("$x14"),
          [
            sym("or"),
            [sym("=="), sym("sb"), 1n],
            [sym("=="), sym("sb"), 2n],
            [sym(">"), [sym("call"), "rt_w1s_max_heap_cap"], 0n]
          ],
          [
            sym("call"),
            "rt_w1s_str_from_buf",
            [sym("+"), sym("m"), 32n],
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 24n]
          ]
        ],
        [
          sym("$x13"),
          [sym("call"), "rt_w2p_sbin_register", sym("m")],
          [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), [sym("+"), sym("m"), 16n], 2n]]]
      ]
    ],
    [
      sym("$x11"),
      [sym("or"), [sym("=="), sym("op"), 8n], [sym("=="), sym("op"), 11n]],
      [
        sym("$x14"),
        [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")],
        [sym("call"), "rt_w2p_dec_fail", sym("cst")]
      ],
      [
        sym("$x8"),
        [
          sym("raw0"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n],
          sym("hdr"),
          [sym("if"), [sym("=="), sym("op"), 8n], 4168n, 4312n],
          sym("raw_v"),
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("op"), 8n],
              [sym("!="), sym("is_rem"), 0n],
              [sym("=="), [sym("shr"), sym("raw0"), 32n], 0n]
            ],
            [sym("or"), sym("raw0"), -4294967296n],
            sym("raw0")
          ]
        ],
        [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("cur"), 8n]],
        [
          sym("let"),
          [[sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16n]]],
          [sym("$x3"), [sym("i64->ptr"), sym("p")], 0n, sym("hdr"), 8n, sym("raw_v")],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
        ]
      ]
    ],
    [
      sym("$x11"),
      [sym("=="), sym("op"), 2n],
      [
        sym("$x14"),
        [sym("u>"), [sym("+"), sym("cur"), 12n], sym("end")],
        [sym("call"), "rt_w2p_dec_fail", sym("cst")]
      ],
      [
        sym("$x8"),
        [
          sym("sign"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n],
          sym("nl"),
          [sym("$x29"), [sym("i64->ptr"), sym("cur")], 8n],
          sym("p0"),
          [sym("+"), sym("cur"), 12n],
          sym("lbytes"),
          [sym("shl"), sym("nl"), 2n]
        ],
        [
          sym("$x14"),
          [
            sym("or"),
            [sym("and"), [sym("!="), sym("sign"), 1n], [sym("!="), sym("sign"), -1n]],
            [sym("=="), sym("nl"), 0n],
            [sym("u>"), sym("nl"), 65536n],
            [sym("u>"), [sym("+"), sym("p0"), sym("lbytes")], sym("end")]
          ],
          [sym("call"), "rt_w2p_dec_fail", sym("cst")]
        ],
        [
          sym("$x13"),
          [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("p0")], [sym("-"), sym("nl"), 1n], 4n, 0n],
          [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
        ],
        [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p0"), sym("lbytes")]],
        [
          sym("let*"),
          [
            [
              sym("$x2"),
              sym("totb"),
              [sym("and"), [sym("$x40"), 24n, sym("lbytes"), 7n], -8n],
              sym("p"),
              [sym("call"), "rt_alloc", sym("totb")]
            ],
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
          ],
          [
            sym("$x3"),
            sym("pp"),
            0n,
            [sym("or"), [sym("shl"), sym("totb"), 8n], 48n],
            8n,
            sym("sign"),
            16n,
            sym("nl")
          ],
          [
            sym("if"),
            [sym(">"), sym("totb"), 24n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("totb")]], -8n, 0n]
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("p"), 24n]],
            [sym("i64->ptr"), sym("p0")],
            sym("lbytes")
          ],
          [sym("ret"), [sym("call"), "rt_big_norm", [sym("i64->val"), [sym("or"), sym("p"), 6n]]]]
        ]
      ]
    ],
    xaAirRtW2pLockG14S4(),
    xaAirRtW2pLockG14S5(),
    [
      sym("$x11"),
      [sym("=="), sym("op"), 15n],
      [
        sym("$x14"),
        [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")],
        [sym("call"), "rt_w2p_dec_fail", sym("cst")]
      ],
      [
        sym("$x9"),
        [
          sym("slen"),
          [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0n],
          sym("p0"),
          [sym("+"), sym("cur"), 4n]
        ],
        [
          sym("$x14"),
          [
            sym("or"),
            [sym("u>"), sym("slen"), 67108864n],
            [sym("u>"), [sym("+"), sym("p0"), sym("slen")], sym("end")]
          ],
          [sym("call"), "rt_w2p_dec_fail", sym("cst")]
        ],
        [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p0"), sym("slen")]],
        [
          sym("let*"),
          [
            [sym("bstr"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("p0"), sym("slen")]],
            [sym("sp"), sym("i64"), [sym("call"), "rt_alloc", 32n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n, 8392n],
          [sym("store"), sym("val"), [sym("i64->ptr"), sym("sp")], 8n, sym("bstr")],
          [sym("$x3"), [sym("i64->ptr"), sym("sp")], 16n, 0n, 24n, sym("slen")],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("sp"), 5n]]]
        ]
      ]
    ],
    [
      sym("$x11"),
      [sym("=="), sym("op"), 19n],
      [
        sym("$x14"),
        [sym("or"), [sym("!="), sym("is_rem"), 0n], [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")]],
        [sym("call"), "rt_w2p_dec_fail", sym("cst")]
      ],
      [
        sym("$x9"),
        [sym("pend"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
        [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("cur"), 8n]],
        [
          sym("let"),
          [
            [
              sym("fslot"),
              sym("val"),
              [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]
            ]
          ],
          [sym("$x13"), [sym("$x6"), sym("cst"), 16n], [sym("ret"), [null]]],
          [
            sym("let"),
            [[sym("fp"), sym("i64"), [sym("call"), "rt_alloc", 24n]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n, 6320n],
            [sym("store"), sym("val"), [sym("i64->ptr"), sym("fp")], 8n, sym("fslot")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 16n, sym("pend")],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("pend"), 0n],
                [sym("!="), sym("pend"), 1n],
                [sym("!="), sym("pend"), 2n]
              ],
              [
                sym("$x13"),
                [sym("call"), "rt_w1s_fut_weak_reg", sym("fp"), sym("pend"), 0n],
                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 56n]], 0n, 1n]
              ]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("fp"), 5n]]]
          ]
        ]
      ]
    ],
    xaAirRtW2pLockG14S6(),
    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
  ]]])];
}

/** Compact Wave 2 parallel lock, channel, and codec routines (part 15). */
// local
function xaAirRtW2pLockG15(): unknown {
  return [
    [
      sym("routine"),
      "rt_wire_decode",
      [[sym("msg"), sym("i64")]],
      sym("->"),
      [sym("val"), sym("i64")],
      [
        sym("let*"),
        [
          [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg")]],
          [
            sym("$x2"),
            sym("fl"),
            [sym("load"), sym("i64"), sym("mp"), 16n],
            sym("is_rem"),
            [sym("and"), [sym("shr"), sym("fl"), 62n], 1n],
            sym("plen"),
            [sym("and"), sym("fl"), 4294967295n],
            sym("beg"),
            [sym("+"), sym("msg"), 24n],
            sym("end"),
            [sym("+"), sym("beg"), sym("plen")],
            sym("cst"),
            [sym("ptr->i64"), [sym("alloca"), 32n]]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), sym("is_rem"), 0n],
            [sym("!="), [sym("and"), sym("fl"), [sym("shl"), 1n, 60n]], 0n]
          ],
          [sym("call-void"), "rt_w2p_hold_gc_pressure"]
        ],
        [
          sym("let"),
          [[sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cst")]]],
          [sym("$x3"), sym("cp"), 0n, sym("beg"), 8n, sym("end"), 16n, 1n, 24n, sym("is_rem")]
        ],
        [
          sym("let*"),
          [
            [sym("v"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), 0n]],
            [sym("cp2"), sym("ptr"), [sym("i64->ptr"), sym("cst")]],
            [sym("ok"), sym("i64"), [sym("load"), sym("i64"), sym("cp2"), 16n]]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("ok"), 0n],
              [sym("!="), sym("is_rem"), 0n],
              [sym("!="), [sym("load"), sym("i64"), sym("cp2"), 0n], [sym("load"), sym("i64"), sym("cp2"), 8n]]
            ],
            [sym("set!"), sym("ok"), 0n]
          ],
          [sym("ret"), [sym("if"), [sym("!="), sym("ok"), 0n], sym("v"), [null]], sym("ok")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_xheap_copy",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("$x9"),
        [
          sym("msg"),
          [sym("call"), "rt_wire_encode", sym("v"), 0n],
          sym("one"),
          [sym("ptr->i64"), [sym("alloca"), 8n]],
          sym("tcr"),
          [sym("tc-load"), sym("base")]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("one")], 0n, [sym("or"), sym("msg"), 1n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69656n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69664n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69672n]], 0n, sym("one")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69680n]], 0n, 1n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69688n]], 0n, 0n],
        [
          sym("let-mv"),
          [[sym("out"), sym("val")], [sym("ok"), sym("i64")]],
          [sym("call"), "rt_wire_decode", sym("msg")],
          [sym("call"), "rt_w2p_pool_rec_clear"],
          [sym("call-void"), "rt_w2p_msg_free", sym("msg")],
          [
            sym("if"),
            [sym("=="), sym("ok"), 0n],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_msg_err"]]
          ],
          [sym("ret"), sym("out")]
        ]
      ]
    ]
  ];
}

/** Raw compact lock, channel, and codec routine group for w2_par_lock. */
// local
function xaAirRtW2pLockRaw(): unknown {
  return append(
    xaAirRtW2pLockG1(),
    append(
      xaAirRtW2pLockG2(),
      append(
        xaAirRtW2pLockG3(),
        append(
          xaAirRtW2pLockG4(),
          append(
            xaAirRtW2pLockG5(),
            append(
              xaAirRtW2pLockG6(),
              append(
                xaAirRtW2pLockG7(),
                append(
                  xaAirRtW2pLockG8(),
                  append(
                    xaAirRtW2pLockG9(),
                    append(
                      xaAirRtW2pLockG10(),
                      append(
                        xaAirRtW2pLockG11(),
                        append(
                          xaAirRtW2pLockG12(),
                          append(xaAirRtW2pLockG13(), append(xaAirRtW2pLockG14(), xaAirRtW2pLockG15()))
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

/** Public export returning Wave 2 parallel lock, channel, and codec Alien-S v2 routines (eagerly expanded). */
export function xaAirRtW2pLockCodecRoutines(): unknown {
  return xaAirRtW1nExpandList(xaAirRtW2pLockRaw(), null, xaAirRtW1nStmpl(), null);
}

/** Lazy lock, channel, and codec routines expanded on demand only when reachable. */
export function xaAirRtW2pLockCodecRoutinesLazy(): unknown {
  return xaAirRtW1nLazyList(xaAirRtW2pLockRaw(), sym("w2p"), null, null);
}


// [Alien pure view (ts) | 28 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/** Compact Wave 2 parallel transfer routines (part 1). */
// local
function xaAirRtW2pXferG1(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_zero_qwords",
      [[sym("$x7"), sym("base"), sym("nbytes")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("p"), sym("base"), sym("e"), [sym("+"), sym("base"), sym("nbytes")]],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("let"),
              [[sym("z"), [sym("vec"), sym("i64"), 2n], [sym("vzero"), [sym("vec"), sym("i64"), 2n]]]],
              [
                sym("while"),
                [sym("u<"), sym("p"), sym("e")],
                [
                  sym("let"),
                  [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]],
                  [sym("vstore"), [sym("vec"), sym("i64"), 2n], sym("pp"), 0n, sym("z")],
                  [sym("vstore"), [sym("vec"), sym("i64"), 2n], sym("pp"), 16n, sym("z")],
                  [sym("vstore"), [sym("vec"), sym("i64"), 2n], sym("pp"), 32n, sym("z")],
                  [sym("vstore"), [sym("vec"), sym("i64"), 2n], sym("pp"), 48n, sym("z")]
                ],
                [sym("$x23"), sym("p"), 64n]
              ]
            ]
          ],
          [
            sym("aarch64"),
            [
              sym("let"),
              [[sym("z"), [sym("vec"), sym("i64"), 2n], [sym("vzero"), [sym("vec"), sym("i64"), 2n]]]],
              [
                sym("while"),
                [sym("u<"), sym("p"), sym("e")],
                [
                  sym("let"),
                  [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]],
                  [sym("vstore"), [sym("vec"), sym("i64"), 2n], sym("pp"), 0n, sym("z")],
                  [sym("vstore"), [sym("vec"), sym("i64"), 2n], sym("pp"), 16n, sym("z")],
                  [sym("vstore"), [sym("vec"), sym("i64"), 2n], sym("pp"), 32n, sym("z")],
                  [sym("vstore"), [sym("vec"), sym("i64"), 2n], sym("pp"), 48n, sym("z")]
                ],
                [sym("$x23"), sym("p"), 64n]
              ]
            ]
          ],
          [
            sym("portable"),
            [
              sym("while"),
              [sym("u<"), sym("p"), sym("e")],
              [
                sym("let"),
                [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]],
                [sym("$x3"), sym("pp"), 0n, 0n, 8n, 0n, 16n, 0n, 24n, 0n, 32n, 0n, 40n, 0n, 48n, 0n, 56n, 0n]
              ],
              [sym("$x23"), sym("p"), 64n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_fields",
      [[sym("obj"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("$x8"),
        [
          sym("hdr"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n],
          sym("sub"),
          [sym("and"), sym("hdr"), 248n],
          sym("totb"),
          [sym("shr"), sym("hdr"), 8n],
          sym("fs"),
          0n,
          sym("fe"),
          0n
        ],
        [
          sym("if"),
          [sym("=="), sym("sub"), 8n],
          [sym("progn"), [sym("$x10"), sym("fs"), 8n, sym("fe"), 24n]],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), sym("sub"), 24n],
              [sym("=="), sym("sub"), 40n],
              [sym("=="), sym("sub"), 64n],
              [sym("=="), sym("sub"), 120n],
              [sym("=="), sym("sub"), 152n],
              [sym("=="), sym("sub"), 176n],
              [sym("=="), sym("sub"), 200n]
            ],
            [sym("progn"), [sym("$x10"), sym("fs"), 8n, sym("fe"), 16n]],
            [
              sym("if"),
              [sym("=="), sym("sub"), 32n],
              [sym("progn"), [sym("$x10"), sym("fs"), 32n, sym("fe"), sym("totb")]],
              [
                sym("if"),
                [sym("=="), sym("sub"), 104n],
                [
                  sym("progn"),
                  [
                    sym("$x10"),
                    sym("fs"),
                    16n,
                    sym("fe"),
                    [sym("+"), 16n, [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n], 3n]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 168n],
                  [sym("progn"), [sym("$x10"), sym("fs"), 16n, sym("fe"), 24n]],
                  [sym("$x11"), [sym("=="), sym("sub"), 232n], [sym("$x10"), sym("fs"), 16n, sym("fe"), sym("totb")]]
                ]
              ]
            ]
          ]
        ],
        [sym("$x15"), [sym("u>"), sym("fe"), sym("totb")], sym("fe"), sym("totb")],
        [sym("ret"), sym("fs"), sym("fe")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_blk_cls",
      [[sym("bytes"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("if"), [sym("=="), sym("bytes"), 65536n], [sym("ret"), 0n]],
      [sym("if"), [sym("=="), sym("bytes"), 262144n], [sym("ret"), 1n]],
      [sym("if"), [sym("=="), sym("bytes"), 1048576n], [sym("ret"), 2n]],
      [sym("if"), [sym("=="), sym("bytes"), 4194304n], [sym("ret"), 3n]],
      [sym("if"), [sym("=="), sym("bytes"), 16777216n], [sym("ret"), 4n]],
      [sym("ret"), -1n]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_blk_get",
      [[sym("bytes"), sym("i64")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("cls"), [sym("call"), "rt_w2p_xf_blk_cls", sym("bytes")]],
        [sym("if"), [sym("<"), sym("cls"), 0n], [sym("ret"), 0n]],
        [
          sym("let*"),
          [
            [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_xf_blk_lock"]],
            [sym("lkp"), sym("ptr"), [sym("i64->ptr"), sym("lk")]],
            [sym("off"), sym("i64"), [sym("shl"), sym("cls"), 3n]],
            [
              sym("hd_a"),
              sym("ptr"),
              [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_xf_blk_head"], sym("off")]]
            ],
            [
              sym("cnt_a"),
              sym("ptr"),
              [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_xf_blk_cnt"], sym("off")]]
            ]
          ],
          [
            sym("$x12"),
            [sym("xchg"), sym("i64"), sym("lkp"), 0n, 1n],
            [sym("call-void"), "rt_spin_lock", sym("lk")]
          ],
          [
            sym("$x9"),
            [sym("b"), [sym("load"), sym("i64"), sym("hd_a"), 0n]],
            [
              sym("$x11"),
              [sym("!="), sym("b"), 0n],
              [
                sym("store"),
                sym("i64"),
                sym("hd_a"),
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 0n]
              ],
              [
                sym("store"),
                sym("i64"),
                sym("cnt_a"),
                0n,
                [sym("-"), [sym("load"), sym("i64"), sym("cnt_a"), 0n], 1n]
              ]
            ],
            [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n],
            [sym("ret"), sym("b")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_blk_cap4m",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("impl"), [sym("static"), [sym("ret"), 24n]], [sym("portable"), [sym("ret"), 8n]]]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_blk_release",
      [[sym("$x7"), sym("m"), sym("bytes")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("$x9"),
        [sym("cls"), [sym("call"), "rt_w2p_xf_blk_cls", sym("bytes")]],
        [
          sym("if"),
          [sym(">="), sym("cls"), 0n],
          [
            sym("let*"),
            [
              [
                sym("$x2"),
                sym("cap"),
                [
                  sym("$x13"),
                  sym("cls"),
                  32n,
                  [
                    sym("if"),
                    [sym("=="), sym("cls"), 3n],
                    [sym("call"), "rt_w2p_xf_blk_cap4m"],
                    [sym("if"), [sym("=="), sym("cls"), 4n], 4n, 16n]
                  ]
                ],
                sym("lk"),
                [sym("sym-addr"), "rt_xf_blk_lock"]
              ],
              [sym("lkp"), sym("ptr"), [sym("i64->ptr"), sym("lk")]],
              [sym("off"), sym("i64"), [sym("shl"), sym("cls"), 3n]],
              [
                sym("hd_a"),
                sym("ptr"),
                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_xf_blk_head"], sym("off")]]
              ],
              [
                sym("cnt_a"),
                sym("ptr"),
                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_xf_blk_cnt"], sym("off")]]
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
                sym("$x11"),
                [sym("<"), sym("cnt"), sym("cap")],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("m")],
                  0n,
                  [sym("load"), sym("i64"), sym("hd_a"), 0n]
                ],
                [sym("store"), sym("i64"), sym("hd_a"), 0n, sym("m")],
                [sym("store"), sym("i64"), sym("cnt_a"), 0n, [sym("+"), sym("cnt"), 1n]],
                [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n],
                [sym("ret")]
              ]
            ],
            [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n]
          ]
        ]
      ],
      [
        sym("impl"),
        [sym("apple"), [sym("call-void"), "rt_pal_munmap_raw", sym("m"), sym("bytes")]],
        [sym("portable"), [sym("sys-void"), sym("munmap"), sym("m"), sym("bytes")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_reserve",
      [[sym("$x7"), sym("st"), sym("need")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("used"),
          [sym("$x6"), sym("st"), 16n],
          sym("total"),
          [sym("+"), sym("used"), sym("need")],
          sym("cap"),
          [sym("$x6"), sym("st"), 8n]
        ],
        [
          sym("$x11"),
          [
            sym("or"),
            [sym("u<"), sym("total"), sym("used")],
            [sym("u>"), [sym("+"), sym("total"), [sym("$x6"), sym("st"), 112n]], 536870912n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n, 3n],
          [sym("ret"), 0n]
        ],
        [sym("if"), [sym("u<="), [sym("+"), sym("total"), 48n], sym("cap")], [sym("ret"), 1n]],
        [
          sym("$x8"),
          [
            sym("ncap0"),
            [sym("and"), [sym("+"), sym("total"), 4143n], -4096n],
            sym("grown"),
            [
              sym("if"),
              [sym("u<"), sym("cap"), 16777216n],
              [sym("shl"), sym("cap"), 2n],
              [sym("shl"), sym("cap"), 1n]
            ],
            sym("ncap1"),
            [sym("if"), [sym("u>"), sym("grown"), 65536n], sym("grown"), 65536n],
            sym("ncap2"),
            [sym("if"), [sym("u>"), sym("ncap1"), 536875008n], 536875008n, sym("ncap1")],
            sym("ncap"),
            [sym("if"), [sym("u>"), sym("ncap2"), sym("ncap0")], sym("ncap2"), sym("ncap0")]
          ],
          [
            sym("if"),
            [sym("u<="), sym("ncap"), 16777216n],
            [
              sym("if"),
              [sym("u<="), sym("ncap"), 65536n],
              [sym("set!"), sym("ncap"), 65536n],
              [
                sym("if"),
                [sym("u<="), sym("ncap"), 262144n],
                [sym("set!"), sym("ncap"), 262144n],
                [
                  sym("if"),
                  [sym("u<="), sym("ncap"), 1048576n],
                  [sym("set!"), sym("ncap"), 1048576n],
                  [
                    sym("if"),
                    [sym("u<="), sym("ncap"), 4194304n],
                    [sym("$x10"), sym("ncap"), 4194304n, sym("ncap"), 16777216n]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("$x8"),
            [
              sym("nb0"),
              [sym("call"), "rt_w2p_xf_blk_get", sym("ncap")],
              sym("nb"),
              [sym("$x12"), sym("nb0"), sym("nb0"), [sym("sys"), sym("mmap"), 0n, sym("ncap"), 3n, 34n, -1n, 0n]]
            ],
            [
              sym("$x11"),
              [sym("or"), [sym("<="), sym("nb"), 0n], [sym("u>"), sym("nb"), -4096n]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n, 2n],
              [sym("ret"), 0n]
            ],
            [
              sym("memcpy"),
              [sym("i64->ptr"), sym("nb")],
              [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n]],
              [sym("+"), sym("used"), 48n]
            ],
            [
              sym("$x12"),
              [sym("$x6"), sym("st"), 56n],
              [
                sym("call-void"),
                "rt_w2p_xf_blk_release",
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n],
                sym("cap")
              ]
            ],
            [sym("$x3"), [sym("i64->ptr"), sym("st")], 0n, sym("nb"), 8n, sym("ncap"), 56n, 1n],
            [sym("ret"), 1n]
          ]
        ]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel transfer routines (part 2). */
// local
function xaAirRtW2pXferG2(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_xf_htgrow",
      [[sym("st"), sym("i64")]],
      sym("i64"),
      [
        sym("let*"),
        [
          [sym("stp"), sym("ptr"), [sym("i64->ptr"), sym("st")]],
          [
            sym("$x2"),
            sym("ht"),
            [sym("load"), sym("i64"), sym("stp"), 24n],
            sym("cap"),
            [sym("load"), sym("i64"), sym("stp"), 32n]
          ],
          [
            sym("old_vals"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), sym("ht"), [sym("shl"), sym("cap"), 3n]]]
          ],
          [sym("old_keys"), sym("ptr"), [sym("i64->ptr"), sym("ht")]],
          [sym("$x2"), sym("ncap"), 0n, sym("nt"), 0n, sym("nt_mmap"), 0n]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), sym("cap"), 32n],
            [sym("!="), [sym("load"), sym("i64"), sym("stp"), 104n], 0n]
          ],
          [
            sym("progn"),
            [sym("$x10"), sym("ncap"), 512n, sym("nt"), [sym("load"), sym("i64"), sym("stp"), 104n]],
            [sym("call-void"), "rt_w2p_zero_qwords", sym("nt"), 4096n]
          ],
          [
            sym("$x8"),
            [
              sym("ncap0"),
              [sym("if"), [sym("u>"), [sym("shl"), sym("cap"), 2n], 4096n], [sym("shl"), sym("cap"), 2n], 4096n],
              sym("nbytes"),
              [sym("shl"), sym("ncap0"), 4n],
              sym("kbytes"),
              [sym("shl"), sym("ncap0"), 3n],
              sym("nt0"),
              [sym("call"), "rt_w2p_xf_blk_get", sym("nbytes")],
              sym("nt1"),
              [
                sym("$x12"),
                sym("nt0"),
                sym("nt0"),
                [sym("sys"), sym("mmap"), 0n, sym("nbytes"), 3n, 34n, -1n, 0n]
              ]
            ],
            [
              sym("$x11"),
              [sym("or"), [sym("<="), sym("nt1"), 0n], [sym("u>"), sym("nt1"), -4096n]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n, 2n],
              [sym("ret"), 0n]
            ],
            [
              sym("$x12"),
              sym("nt0"),
              [sym("call-void"), "rt_w2p_zero_qwords", sym("nt1"), sym("kbytes")],
              [
                sym("$x9"),
                [sym("poff"), 0n],
                [
                  sym("while"),
                  [sym("u<"), sym("poff"), sym("kbytes")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("nt1"), sym("poff")]], 0n, 0n],
                  [sym("$x23"), sym("poff"), 4096n]
                ]
              ]
            ],
            [sym("$x10"), sym("ncap"), sym("ncap0"), sym("nt"), sym("nt1"), sym("nt_mmap"), 1n]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("mask"), sym("i64"), [sym("-"), sym("ncap"), 1n]],
            [sym("new_keys"), sym("ptr"), [sym("i64->ptr"), sym("nt")]],
            [
              sym("new_vals"),
              sym("ptr"),
              [sym("i64->ptr"), [sym("+"), sym("nt"), [sym("shl"), sym("ncap"), 3n]]]
            ],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("cap")],
            [
              sym("$x9"),
              [sym("k"), [sym("loadx"), sym("i64"), sym("old_keys"), sym("i"), 8n, 0n]],
              [
                sym("$x12"),
                sym("k"),
                [
                  sym("$x9"),
                  [
                    sym("j"),
                    [sym("$x21"), [sym("*"), [sym("shr"), sym("k"), 3n], -7046029254386353131n], 32n, sym("mask")]
                  ],
                  [
                    sym("while"),
                    [sym("!="), [sym("loadx"), sym("i64"), sym("new_keys"), sym("j"), 8n, 0n], 0n],
                    [sym("set!"), sym("j"), [sym("and"), [sym("+"), sym("j"), 1n], sym("mask")]]
                  ],
                  [sym("storex"), sym("i64"), sym("new_keys"), sym("j"), 8n, 0n, sym("k")],
                  [
                    sym("storex"),
                    sym("i64"),
                    sym("new_vals"),
                    sym("j"),
                    8n,
                    0n,
                    [sym("loadx"), sym("i64"), sym("old_vals"), sym("i"), 8n, 0n]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [
          sym("$x12"),
          [sym("$x6"), sym("st"), 64n],
          [sym("call-void"), "rt_w2p_xf_blk_release", sym("ht"), [sym("shl"), sym("cap"), 4n]]
        ],
        [
          sym("let"),
          [[sym("stp2"), sym("ptr"), [sym("i64->ptr"), sym("st")]]],
          [sym("$x3"), sym("stp2"), 24n, sym("nt"), 32n, sym("ncap"), 64n, sym("nt_mmap")],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_addref",
      [[sym("$x7"), sym("st"), sym("r")]],
      sym("i64"),
      [
        sym("$x8"),
        [sym("n"), [sym("$x6"), sym("st"), 88n], sym("cap"), [sym("$x6"), sym("st"), 80n]],
        [
          sym("if"),
          [sym(">="), sym("n"), sym("cap")],
          [
            sym("$x8"),
            [
              sym("ncap"),
              [sym("if"), [sym("u>"), [sym("shl"), sym("cap"), 1n], 512n], [sym("shl"), sym("cap"), 1n], 512n],
              sym("nr"),
              [sym("sys"), sym("mmap"), 0n, [sym("shl"), sym("ncap"), 3n], 3n, 34n, -1n, 0n]
            ],
            [
              sym("$x11"),
              [sym("or"), [sym("<="), sym("nr"), 0n], [sym("u>"), sym("nr"), -4096n]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n, 2n],
              [sym("ret"), 0n]
            ],
            [
              sym("memcpy"),
              [sym("i64->ptr"), sym("nr")],
              [sym("i64->ptr"), [sym("$x6"), sym("st"), 72n]],
              [sym("shl"), sym("n"), 3n]
            ],
            [
              sym("$x12"),
              [sym("$x6"), sym("st"), 96n],
              [sym("sys-void"), sym("munmap"), [sym("$x6"), sym("st"), 72n], [sym("shl"), sym("cap"), 3n]]
            ],
            [sym("$x3"), [sym("i64->ptr"), sym("st")], 72n, sym("nr"), 80n, sym("ncap"), 96n, 1n]
          ]
        ],
        [
          sym("storex"),
          sym("i64"),
          [sym("i64->ptr"), [sym("$x6"), sym("st"), 72n]],
          sym("n"),
          8n,
          0n,
          sym("r")
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 88n, [sym("+"), sym("n"), 1n]],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_release_refs",
      [[sym("$x7"), sym("refs"), sym("n")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("i"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("$x8"),
            [
              sym("e"),
              [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("refs")], sym("i"), 8n, 0n],
              sym("k"),
              [sym("and"), sym("e"), 7n],
              sym("p"),
              [sym("-"), sym("e"), sym("k")]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("k"), 1n], [sym("=="), sym("k"), 3n]],
              [sym("call-void"), "rt_w2p_sbin_drop", sym("p")],
              [sym("if"), [sym("=="), sym("k"), 2n], [sym("call-void"), "rt_w2p_fut_release_blk", sym("p")]]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_map_bytes",
      [[sym("need"), sym("i64")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("bytes"), 65536n],
        [
          sym("while"),
          [sym("and"), [sym("u<"), sym("bytes"), sym("need")], [sym("u<"), sym("bytes"), 16777216n]],
          [sym("set!"), sym("bytes"), [sym("shl"), sym("bytes"), 2n]]
        ],
        [sym("$x14"), [sym("u>="), sym("bytes"), sym("need")], sym("bytes")],
        [
          sym("let"),
          [[sym("mask"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16383n, 4095n]]],
          [sym("ret"), [sym("and"), [sym("+"), sym("need"), sym("mask")], [sym("xor"), sym("mask"), -1n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_leaf_snapshot",
      [[sym("$x7"), sym("st"), sym("obj"), sym("hdr")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("totb"),
          [sym("shr"), sym("hdr"), 8n],
          sym("sub"),
          [sym("and"), sym("hdr"), 248n],
          sym("sb"),
          [sym("tc-load"), sym("sandbox")],
          sym("out"),
          0n
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("u>="), sym("totb"), 1048576n],
            [sym("u<="), sym("totb"), 536870912n],
            [sym("u>="), [sym("-"), sym("sb"), 1n], 2n],
            [sym("=="), [sym("call"), "rt_w1s_max_heap_cap"], 0n],
            [
              sym("or"),
              [sym("=="), sym("sub"), 16n],
              [sym("=="), sym("sub"), 56n],
              [sym("=="), sym("sub"), 88n],
              [sym("=="), sym("sub"), 136n],
              [sym("=="), sym("sub"), 184n],
              [sym("=="), sym("sub"), 248n]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("st")]],
              [sym("total"), sym("i64"), [sym("+"), [sym("load"), sym("i64"), sym("sp"), 112n], sym("totb")]]
            ],
            [
              sym("if"),
              [sym("u<="), [sym("+"), sym("total"), [sym("load"), sym("i64"), sym("sp"), 16n]], 536870912n],
              [
                sym("$x8"),
                [
                  sym("bytes"),
                  [sym("call"), "rt_w1s_slab_leaf_bytes", [sym("+"), sym("totb"), 24n]],
                  sym("m"),
                  [sym("call"), "rt_w1s_slab_pool_op", 0n, sym("bytes"), 1n]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("m"), 0n],
                  [
                    sym("let"),
                    [[sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("m")]]],
                    [sym("$x3"), sym("mp"), 0n, sym("bytes"), 8n, 1n, 16n, [sym("or"), sym("hdr"), 4n]],
                    [
                      sym("memcpy"),
                      [sym("i64->ptr"), [sym("+"), sym("m"), 24n]],
                      [sym("i64->ptr"), [sym("+"), sym("obj"), 8n]],
                      [sym("-"), sym("totb"), 8n]
                    ],
                    [sym("store"), sym("i64"), sym("mp"), [sym("+"), sym("totb"), 16n], 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 112n, sym("total")],
                    [sym("set!"), sym("out"), sym("m")]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("ret"), sym("out")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_leaf_valid",
      [[sym("$x7"), sym("obj"), sym("hdr")]],
      sym("b1"),
      [
        sym("$x14"),
        [
          sym("or"),
          [sym("!="), [sym("and"), sym("obj"), 4095n], 16n],
          [
            sym("u<"),
            [sym("-"), sym("obj"), [sym("tc-load"), sym("nursery-start")]],
            [sym("-"), [sym("hp-get")], [sym("tc-load"), sym("nursery-start")]]
          ],
          [
            sym("u<"),
            [sym("-"), sym("obj"), [sym("tc-load"), sym("old-start")]],
            [sym("-"), [sym("tc-load"), sym("old-bump")], [sym("tc-load"), sym("old-start")]]
          ]
        ],
        [sym("=="), 0n, 1n]
      ],
      [
        sym("$x8"),
        [
          sym("got"),
          [sym("$x6"), sym("obj"), -16n],
          sym("need"),
          [sym("+"), [sym("shr"), sym("hdr"), 8n], 24n],
          sym("mask"),
          [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16383n, 4095n],
          sym("pg_bytes"),
          [sym("and"), [sym("+"), sym("need"), sym("mask")], [sym("xor"), sym("mask"), -1n]]
        ],
        [
          sym("ret"),
          [
            sym("or"),
            [sym("=="), sym("got"), sym("pg_bytes")],
            [sym("=="), sym("got"), [sym("call"), "rt_w1s_slab_leaf_bytes", sym("need")]]
          ]
        ]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel transfer routines (part 3). */
// local
function xaAirRtW2pXferG3(): unknown {
  return [[sym("routine"), "rt_w2p_xf_val_slow", [[sym("$x7"), sym("st"), sym("w")]], sym("i64"), [
    sym("let"),
    [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]],
    [
      sym("if"),
      [sym("or"), [sym("=="), sym("tg"), 0n], [sym("=="), sym("tg"), 7n], [sym("=="), sym("tg"), 3n]],
      [sym("ret"), sym("w")]
    ],
    [
      sym("let*"),
      [
        [
          sym("$x2"),
          sym("obj"),
          [sym("-"), sym("w"), sym("tg")],
          sym("hdr"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n],
          sym("sub"),
          [sym("and"), sym("hdr"), 248n]
        ],
        [sym("is_leaf"), sym("b1"), [sym("!="), [sym("and"), sym("hdr"), 4n], 0n]],
        [
          sym("is_sbin"),
          sym("b1"),
          [sym("or"), sym("is_leaf"), [sym("and"), [sym("=="), sym("tg"), 2n], [sym("=="), sym("sub"), 144n]]]
        ]
      ],
      [
        sym("$x11"),
        [
          sym("and"),
          sym("is_leaf"),
          [sym("not"), [sym("call"), "rt_w2p_xf_leaf_valid", sym("obj"), sym("hdr")]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n, 4n],
        [sym("ret"), 0n]
      ],
      [
        sym("$x11"),
        [sym("=="), sym("sub"), 40n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n, 1n],
        [sym("ret"), 0n]
      ],
      [
        sym("$x11"),
        [
          sym("and"),
          [sym("=="), sym("sub"), 64n],
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n], 7n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n, 1n],
        [sym("ret"), 0n]
      ],
      [
        sym("$x11"),
        [sym("and"), [sym("not"), sym("is_sbin")], [sym("!="), [sym("and"), sym("hdr"), 1799n], 0n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n, 4n],
        [sym("ret"), 0n]
      ],
      [
        sym("while"),
        [sym("=="), 1n, 1n],
        [
          sym("let*"),
          [
            [sym("stp"), sym("ptr"), [sym("i64->ptr"), sym("st")]],
            [
              sym("$x2"),
              sym("ht"),
              [sym("load"), sym("i64"), sym("stp"), 24n],
              sym("cap"),
              [sym("load"), sym("i64"), sym("stp"), 32n]
            ],
            [sym("keys"), sym("ptr"), [sym("i64->ptr"), sym("ht")]],
            [sym("vals"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ht"), [sym("shl"), sym("cap"), 3n]]]],
            [
              sym("$x2"),
              sym("mask"),
              [sym("-"), sym("cap"), 1n],
              sym("j"),
              [
                sym("and"),
                [sym("shr"), [sym("*"), [sym("shr"), sym("obj"), 3n], -7046029254386353131n], 32n],
                sym("mask")
              ],
              sym("k"),
              [sym("loadx"), sym("i64"), sym("keys"), sym("j"), 8n, 0n]
            ]
          ],
          [
            sym("while"),
            [sym("and"), [sym("!="), sym("k"), 0n], [sym("!="), sym("k"), sym("obj")]],
            [
              sym("$x10"),
              sym("j"),
              [sym("and"), [sym("+"), sym("j"), 1n], sym("mask")],
              sym("k"),
              [sym("loadx"), sym("i64"), sym("keys"), sym("j"), 8n, 0n]
            ]
          ],
          [
            sym("$x14"),
            [sym("=="), sym("k"), sym("obj")],
            [sym("loadx"), sym("i64"), sym("vals"), sym("j"), 8n, 0n]
          ],
          [
            sym("if"),
            [
              sym("u<="),
              [sym("shl"), [sym("+"), [sym("load"), sym("i64"), sym("stp"), 40n], 1n], 1n],
              sym("cap")
            ],
            [
              sym("$x8"),
              [
                sym("totb"),
                [sym("shr"), sym("hdr"), 8n],
                sym("snap"),
                [
                  sym("if"),
                  [sym("and"), [sym("not"), sym("is_sbin")], [sym("u>="), sym("totb"), 1048576n]],
                  [sym("call"), "rt_w2p_xf_leaf_snapshot", sym("st"), sym("obj"), sym("hdr")],
                  0n
                ]
              ],
              [
                sym("if"),
                [sym("or"), sym("is_sbin"), [sym("!="), sym("snap"), 0n]],
                [
                  sym("$x8"),
                  [
                    sym("m"),
                    [sym("if"), sym("is_sbin"), [sym("-"), sym("obj"), 16n], sym("snap")],
                    sym("xw"),
                    [sym("or"), [sym("+"), sym("m"), 16n], sym("tg")],
                    sym("rk"),
                    [sym("if"), [sym("and"), sym("is_sbin"), [sym("not"), sym("is_leaf")]], 1n, 3n]
                  ],
                  [
                    sym("if"),
                    sym("is_leaf"),
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("st")],
                      112n,
                      [sym("+"), [sym("$x6"), sym("st"), 112n], sym("totb")]
                    ]
                  ],
                  [
                    sym("$x13"),
                    [sym("call"), "rt_w2p_xf_addref", sym("st"), [sym("or"), sym("m"), sym("rk")]],
                    [
                      sym("progn"),
                      [sym("$x12"), sym("snap"), [sym("call-void"), "rt_w2p_sbin_drop", sym("snap")]],
                      [sym("ret"), 0n]
                    ]
                  ],
                  [sym("if"), sym("is_sbin"), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("m")], 8n, 1n]],
                  [sym("storex"), sym("i64"), sym("keys"), sym("j"), 8n, 0n, sym("obj")],
                  [sym("storex"), sym("i64"), sym("vals"), sym("j"), 8n, 0n, sym("xw")],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("st")],
                    40n,
                    [sym("+"), [sym("$x6"), sym("st"), 40n], 1n]
                  ],
                  [sym("ret"), sym("xw")]
                ]
              ],
              [
                sym("$x11"),
                [sym("u<"), sym("totb"), 16n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n, 4n],
                [sym("ret"), 0n]
              ],
              [sym("$x13"), [sym("call"), "rt_w2p_xf_reserve", sym("st"), sym("totb")], [sym("ret"), 0n]],
              [
                sym("let*"),
                [
                  [sym("stp2"), sym("ptr"), [sym("i64->ptr"), sym("st")]],
                  [
                    sym("$x2"),
                    sym("off"),
                    [sym("load"), sym("i64"), sym("stp2"), 16n],
                    sym("ref"),
                    [sym("or"), [sym("or"), sym("off"), sym("tg")], -9223372036854775808n]
                  ]
                ],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), [sym("$x40"), [sym("load"), sym("i64"), sym("stp2"), 0n], 48n, sym("off")]],
                  [sym("i64->ptr"), sym("obj")],
                  sym("totb")
                ],
                [sym("store"), sym("i64"), sym("stp2"), 16n, [sym("+"), sym("off"), sym("totb")]],
                [sym("storex"), sym("i64"), sym("keys"), sym("j"), 8n, 0n, sym("obj")],
                [sym("storex"), sym("i64"), sym("vals"), sym("j"), 8n, 0n, sym("ref")],
                [
                  sym("store"),
                  sym("i64"),
                  sym("stp2"),
                  40n,
                  [sym("+"), [sym("load"), sym("i64"), sym("stp2"), 40n], 1n]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 176n],
                  [
                    sym("let"),
                    [[sym("pend"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]]],
                    [
                      sym("$x11"),
                      [
                        sym("and"),
                        [sym("!="), sym("pend"), 0n],
                        [sym("!="), sym("pend"), 1n],
                        [sym("!="), sym("pend"), 2n]
                      ],
                      [
                        sym("$x13"),
                        [sym("call"), "rt_w2p_xf_addref", sym("st"), [sym("or"), sym("pend"), 2n]],
                        [sym("ret"), 0n]
                      ],
                      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 64n]], 0n, 1n],
                      [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 56n]], 0n, 1n]
                    ]
                  ]
                ],
                [sym("ret"), sym("ref")]
              ]
            ]
          ],
          [sym("$x13"), [sym("call"), "rt_w2p_xf_htgrow", sym("st")], [sym("ret"), 0n]]
        ]
      ],
      [sym("ret"), 0n]
    ]
  ]], [
    sym("routine"),
    "rt_w2p_xf_val",
    [[sym("$x7"), sym("st"), sym("w")]],
    sym("i64"),
    [
      sym("if"),
      [
        sym("or"),
        [sym("=="), [sym("and"), sym("w"), 7n], 0n],
        [sym("=="), [sym("and"), sym("w"), 3n], 3n]
      ],
      [sym("ret"), sym("w")]
    ],
    [
      sym("$x8"),
      [
        sym("obj"),
        [sym("and"), sym("w"), -8n],
        sym("hdr"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n],
        sym("sub"),
        [sym("and"), sym("hdr"), 248n]
      ],
      [
        sym("$x16"),
        [
          sym("or"),
          [sym("=="), sym("sub"), 40n],
          [sym("=="), sym("sub"), 64n],
          [sym("=="), sym("sub"), 144n],
          [sym("=="), sym("sub"), 176n],
          [sym("!="), [sym("and"), sym("hdr"), 1799n], 0n]
        ],
        "rt_w2p_xf_val_slow",
        sym("st"),
        sym("w")
      ],
      [
        sym("let*"),
        [
          [sym("stp"), sym("ptr"), [sym("i64->ptr"), sym("st")]],
          [sym("keys"), sym("ptr"), [sym("i64->ptr"), [sym("load"), sym("i64"), sym("stp"), 24n]]],
          [
            sym("$x2"),
            sym("cap"),
            [sym("load"), sym("i64"), sym("stp"), 32n],
            sym("mask"),
            [sym("-"), sym("cap"), 1n],
            sym("j"),
            [
              sym("and"),
              [sym("shr"), [sym("*"), [sym("shr"), sym("obj"), 3n], -7046029254386353131n], 32n],
              sym("mask")
            ],
            sym("k"),
            [sym("loadx"), sym("i64"), sym("keys"), sym("j"), 8n, 0n]
          ]
        ],
        [
          sym("while"),
          [sym("and"), [sym("!="), sym("k"), 0n], [sym("!="), sym("k"), sym("obj")]],
          [
            sym("$x10"),
            sym("j"),
            [sym("and"), [sym("+"), sym("j"), 1n], sym("mask")],
            sym("k"),
            [sym("loadx"), sym("i64"), sym("keys"), sym("j"), 8n, 0n]
          ]
        ],
        [
          sym("$x14"),
          [sym("=="), sym("k"), sym("obj")],
          [sym("loadx"), sym("i64"), sym("keys"), [sym("+"), sym("j"), sym("cap")], 8n, 0n]
        ],
        [
          sym("$x8"),
          [
            sym("cnt"),
            [sym("load"), sym("i64"), sym("stp"), 40n],
            sym("totb"),
            [sym("shr"), sym("hdr"), 8n],
            sym("used"),
            [sym("load"), sym("i64"), sym("stp"), 16n],
            sym("bcap"),
            [sym("load"), sym("i64"), sym("stp"), 8n]
          ],
          [
            sym("$x16"),
            [
              sym("or"),
              [sym("u>="), sym("cnt"), [sym("shr"), sym("cap"), 1n]],
              [sym("u<"), sym("totb"), 16n],
              [sym("u>"), sym("totb"), 64n],
              [sym("u>"), [sym("$x40"), sym("used"), sym("totb"), 48n], sym("bcap")]
            ],
            "rt_w2p_xf_val_slow",
            sym("st"),
            sym("w")
          ],
          [
            sym("let*"),
            [
              [
                sym("dst"),
                sym("ptr"),
                [sym("i64->ptr"), [sym("$x40"), [sym("load"), sym("i64"), sym("stp"), 0n], 48n, sym("used")]]
              ],
              [sym("src"), sym("ptr"), [sym("i64->ptr"), sym("obj")]],
              [
                sym("ref"),
                sym("i64"),
                [sym("or"), [sym("or"), sym("used"), [sym("and"), sym("w"), 7n]], -9223372036854775808n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("totb"), 24n],
              [
                sym("progn"),
                [
                  sym("$x3"),
                  sym("dst"),
                  0n,
                  [sym("load"), sym("i64"), sym("src"), 0n],
                  8n,
                  [sym("load"), sym("i64"), sym("src"), 8n],
                  16n,
                  [sym("load"), sym("i64"), sym("src"), 16n]
                ]
              ],
              [
                sym("let"),
                [[sym("off"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("u<"), sym("off"), sym("totb")],
                  [
                    sym("store"),
                    sym("i64"),
                    sym("dst"),
                    sym("off"),
                    [sym("load"), sym("i64"), sym("src"), sym("off")]
                  ],
                  [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]
                ]
              ]
            ],
            [sym("store"), sym("i64"), sym("stp"), 16n, [sym("+"), sym("used"), sym("totb")]],
            [sym("storex"), sym("i64"), sym("keys"), sym("j"), 8n, 0n, sym("obj")],
            [sym("storex"), sym("i64"), sym("keys"), [sym("+"), sym("j"), sym("cap")], 8n, 0n, sym("ref")],
            [sym("store"), sym("i64"), sym("stp"), 40n, [sym("+"), sym("cnt"), 1n]],
            [sym("ret"), sym("ref")]
          ]
        ]
      ]
    ]
  ]];
}

/** Compact Wave 2 parallel transfer routines (part 4). */
// local
function xaAirRtW2pXferG4(): unknown {
  return [[sym("routine"), "rt_w2p_xf_pack_loop", [[sym("$x7"), sym("st"), sym("scan_in")]], sym("->"), [sym("i64"), sym("i64")], [sym("attrs"), sym("noguard")], [
    sym("let*"),
    [
      [sym("stp"), sym("ptr"), [sym("i64->ptr"), sym("st")]],
      [
        sym("$x2"),
        sym("buf_base"),
        [sym("+"), [sym("load"), sym("i64"), sym("stp"), 0n], 48n],
        sym("used"),
        [sym("load"), sym("i64"), sym("stp"), 16n]
      ],
      [sym("keys"), sym("ptr"), [sym("i64->ptr"), [sym("load"), sym("i64"), sym("stp"), 24n]]],
      [
        sym("$x2"),
        sym("cap"),
        [sym("load"), sym("i64"), sym("stp"), 32n],
        sym("cnt"),
        [sym("load"), sym("i64"), sym("stp"), 40n],
        sym("mask"),
        [sym("-"), sym("cap"), 1n],
        sym("scan"),
        sym("scan_in")
      ]
    ],
    [
      sym("while"),
      [sym("u<"), sym("scan"), sym("used")],
      [
        sym("let*"),
        [
          [sym("obj_p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("buf_base"), sym("scan")]]],
          [
            sym("$x2"),
            sym("hdr"),
            [sym("load"), sym("i64"), sym("obj_p"), 0n],
            sym("sub"),
            [sym("and"), sym("hdr"), 248n],
            sym("totb"),
            [sym("shr"), sym("hdr"), 8n],
            sym("fs"),
            0n,
            sym("fe"),
            0n
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("sub"), 8n],
          [sym("progn"), [sym("$x10"), sym("fs"), 8n, sym("fe"), 24n]],
          [
            sym("if"),
            [sym("=="), sym("sub"), 16n],
            [sym("progn"), [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]], [sym("continue")]],
            [
              sym("if"),
              [sym("=="), sym("sub"), 104n],
              [
                sym("progn"),
                [
                  sym("$x10"),
                  sym("fs"),
                  16n,
                  sym("fe"),
                  [sym("+"), 16n, [sym("shl"), [sym("load"), sym("i64"), sym("obj_p"), 8n], 3n]]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("sub"), 232n],
                [sym("progn"), [sym("$x10"), sym("fs"), 16n, sym("fe"), sym("totb")]],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 168n],
                  [sym("progn"), [sym("$x10"), sym("fs"), 16n, sym("fe"), 24n]],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 32n],
                    [sym("progn"), [sym("$x10"), sym("fs"), 32n, sym("fe"), sym("totb")]],
                    [
                      sym("if"),
                      [
                        sym("or"),
                        [sym("=="), sym("sub"), 24n],
                        [sym("=="), sym("sub"), 40n],
                        [sym("=="), sym("sub"), 64n],
                        [sym("=="), sym("sub"), 120n],
                        [sym("=="), sym("sub"), 152n],
                        [sym("=="), sym("sub"), 176n],
                        [sym("=="), sym("sub"), 200n]
                      ],
                      [sym("progn"), [sym("$x10"), sym("fs"), 8n, sym("fe"), 16n]],
                      [sym("progn"), [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]], [sym("continue")]]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("$x15"), [sym("u>"), sym("fe"), sym("totb")], sym("fe"), sym("totb")],
        [
          sym("$x9"),
          [sym("f"), sym("fs")],
          [
            sym("while"),
            [sym("u<"), sym("f"), sym("fe")],
            [
              sym("$x9"),
              [sym("fw"), [sym("load"), sym("i64"), sym("obj_p"), sym("f")]],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym(">"), sym("fw"), 0n],
                  [sym("!="), [sym("and"), sym("fw"), 7n], 0n],
                  [sym("!="), [sym("and"), sym("fw"), 3n], 3n]
                ],
                [
                  sym("$x8"),
                  [
                    sym("cobj"),
                    [sym("and"), sym("fw"), -8n],
                    sym("chdr"),
                    [sym("$x6"), sym("cobj"), 0n],
                    sym("csub"),
                    [sym("and"), sym("chdr"), 248n]
                  ],
                  [
                    sym("$x11"),
                    [
                      sym("or"),
                      [sym("=="), sym("csub"), 40n],
                      [sym("=="), sym("csub"), 64n],
                      [sym("=="), sym("csub"), 144n],
                      [sym("=="), sym("csub"), 176n],
                      [sym("!="), [sym("and"), sym("chdr"), 1799n], 0n]
                    ],
                    [sym("$x3"), sym("stp"), 16n, sym("used"), 40n, sym("cnt")],
                    [sym("ret"), sym("scan"), sym("f")]
                  ],
                  [
                    sym("$x9"),
                    [
                      sym("j"),
                      [sym("$x21"), [sym("*"), [sym("shr"), sym("cobj"), 3n], -7046029254386353131n], 32n, sym("mask")],
                      sym("k"),
                      0n
                    ],
                    [sym("set!"), sym("k"), [sym("loadx"), sym("i64"), sym("keys"), sym("j"), 8n, 0n]],
                    [
                      sym("while"),
                      [sym("and"), [sym("!="), sym("k"), 0n], [sym("!="), sym("k"), sym("cobj")]],
                      [
                        sym("$x10"),
                        sym("j"),
                        [sym("and"), [sym("+"), sym("j"), 1n], sym("mask")],
                        sym("k"),
                        [sym("loadx"), sym("i64"), sym("keys"), sym("j"), 8n, 0n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("k"), sym("cobj")],
                      [
                        sym("store"),
                        sym("i64"),
                        sym("obj_p"),
                        sym("f"),
                        [sym("loadx"), sym("i64"), sym("keys"), [sym("+"), sym("j"), sym("cap")], 8n, 0n]
                      ],
                      [
                        sym("$x9"),
                        [sym("ctotb"), [sym("shr"), sym("chdr"), 8n]],
                        [
                          sym("$x11"),
                          [
                            sym("or"),
                            [sym("u>="), sym("cnt"), [sym("shr"), sym("cap"), 1n]],
                            [sym("u<"), sym("ctotb"), 16n],
                            [sym("u>"), sym("ctotb"), 64n],
                            [
                              sym("u>"),
                              [sym("$x40"), sym("used"), sym("ctotb"), 48n],
                              [sym("load"), sym("i64"), sym("stp"), 8n]
                            ]
                          ],
                          [sym("$x3"), sym("stp"), 16n, sym("used"), 40n, sym("cnt")],
                          [sym("ret"), sym("scan"), sym("f")]
                        ],
                        [
                          sym("let*"),
                          [
                            [sym("dst"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("buf_base"), sym("used")]]],
                            [sym("src"), sym("ptr"), [sym("i64->ptr"), sym("cobj")]],
                            [
                              sym("ref"),
                              sym("i64"),
                              [sym("or"), [sym("or"), sym("used"), [sym("and"), sym("fw"), 7n]], -9223372036854775808n]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("ctotb"), 24n],
                            [
                              sym("progn"),
                              [sym("$x3"), sym("dst"), 0n, [sym("load"), sym("i64"), sym("src"), 0n], 8n, [sym("load"), sym("i64"), sym("src"), 8n], 16n, [sym("load"), sym("i64"), sym("src"), 16n]]
                            ],
                            [
                              sym("let"),
                              [[sym("off"), sym("i64"), 0n]],
                              [sym("while"), [sym("u<"), sym("off"), sym("ctotb")], [sym("store"), sym("i64"), sym("dst"), sym("off"), [sym("load"), sym("i64"), sym("src"), sym("off")]], [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]]
                            ]
                          ],
                          [sym("storex"), sym("i64"), sym("keys"), sym("j"), 8n, 0n, sym("cobj")],
                          [sym("storex"), sym("i64"), sym("keys"), [sym("+"), sym("j"), sym("cap")], 8n, 0n, sym("ref")],
                          [sym("store"), sym("i64"), sym("obj_p"), sym("f"), sym("ref")],
                          [sym("$x23"), sym("used"), sym("ctotb")],
                          [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [sym("$x23"), sym("f"), 8n]
          ]
        ],
        [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]]
      ]
    ],
    [sym("$x3"), sym("stp"), 16n, sym("used"), 40n, sym("cnt")],
    [sym("ret"), sym("scan"), 0n]
  ]], [
    sym("routine"),
    "rt_w2p_poa_state",
    null,
    sym("i64"),
    [sym("if"), [sym("!="), [sym("tc-load"), sym("non-main")], 2n], [sym("ret"), 0n]],
    [
      sym("$x8"),
      [
        sym("tc"),
        [sym("tc-load"), sym("base")],
        sym("sb"),
        [sym("$x6"), [sym("+"), sym("tc"), 69632n], 0n]
      ],
      [sym("$x14"), [sym("=="), sym("sb"), 0n], [sym("+"), sym("tc"), 69952n]],
      [sym("$x12"), [sym("$x6"), sym("sb"), 2376n], [sym("ret"), 0n]],
      [sym("ret"), [sym("+"), [sym("$x6"), sym("sb"), 200n], 2672n]]
    ]
  ], [
    sym("routine"),
    "rt_w2p_poa_unref",
    [[sym("ch"), sym("i64")]],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard"), sym("no-tc")],
    [
      sym("$x16"),
      [sym("=="), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("ch")], 0n, -1n], 1n],
      "rt_w2p_xf_blk_release",
      sym("ch"),
      [sym("$x6"), sym("ch"), 8n]
    ]
  ], [
    sym("routine"),
    "rt_w2p_poa_drop",
    [[sym("st"), sym("i64")]],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard"), sym("no-tc")],
    [
      sym("$x9"),
      [sym("ch"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n]],
      [sym("$x3"), [sym("i64->ptr"), sym("st")], 0n, 0n, 8n, 0n],
      [sym("$x16"), [sym("!="), sym("ch"), 0n], "rt_w2p_poa_unref", sym("ch")]
    ]
  ], [
    sym("routine"),
    "rt_w2p_poa_alloc",
    [[sym("$x7"), sym("st"), sym("need")]],
    sym("i64"),
    [
      sym("$x9"),
      [sym("sz"), [sym("and"), [sym("+"), sym("need"), 63n], -64n]],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("st"), 0n], [sym("u>"), sym("sz"), 1398080n]],
        [sym("ret"), 0n]
      ],
      [
        sym("$x9"),
        [
          sym("ch"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n],
          sym("top"),
          [sym("$x6"), sym("st"), 8n]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("ch"), 0n],
            [sym("u>"), [sym("+"), sym("top"), sym("sz")], [sym("$x6"), sym("ch"), 8n]]
          ],
          [
            sym("$x8"),
            [
              sym("cb"),
              [sym("if"), [sym("u<="), sym("sz"), 349504n], 1048576n, 4194304n],
              sym("c0"),
              [sym("call"), "rt_w2p_xf_blk_get", sym("cb")],
              sym("c"),
              [
                sym("if"),
                [sym("!="), sym("c0"), 0n],
                sym("c0"),
                [sym("sys"), sym("mmap"), 0n, sym("cb"), 3n, 34n, -1n, 0n]
              ]
            ],
            [sym("if"), [sym("or"), [sym("<="), sym("c"), 0n], [sym("u>"), sym("c"), -4096n]], [sym("ret"), 0n]],
            [sym("call-void"), "rt_w2p_poa_drop", sym("st")],
            [sym("$x3"), [sym("i64->ptr"), sym("c")], 0n, 1n, 8n, sym("cb")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n, sym("c")],
            [sym("$x10"), sym("ch"), sym("c"), sym("top"), 64n]
          ]
        ],
        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("ch")], 0n, 1n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 8n, [sym("+"), sym("top"), sym("sz")]],
        [
          sym("$x9"),
          [sym("m"), [sym("+"), sym("ch"), sym("top")]],
          [sym("$x3"), [sym("i64->ptr"), sym("m")], 0n, sym("ch"), 8n, 1n, 16n, 0n],
          [sym("ret"), sym("m")]
        ]
      ]
    ]
  ], [
    sym("routine"),
    "rt_w2p_xf_small_msg",
    [[sym("$x7"), sym("poa"), sym("allow_small"), sym("plen")]],
    sym("i64"),
    [
      sym("$x9"),
      [sym("am"), [sym("call"), "rt_w2p_poa_alloc", sym("poa"), [sym("+"), 24n, sym("plen")]]],
      [sym("$x12"), sym("am"), [sym("ret"), sym("am")]]
    ],
    [
      sym("$x16"),
      [sym("and"), [sym("!="), sym("allow_small"), 0n], [sym("u<="), sym("plen"), 232n]],
      "rt_w2p_smsg_alloc"
    ],
    [sym("tailcall"), "rt_w2p_msg_alloc", sym("plen")]
  ]];
}

/** Compact Wave 2 parallel transfer routines (part 5). */
// local
function xaAirRtW2pXferG5(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_smsg_alloc",
      null,
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("sc"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0n]
        ],
        [sym("$x16"), [sym("=="), sym("sc"), 0n], "rt_w2p_msg_alloc", 232n],
        [
          sym("let*"),
          [
            [sym("slk"), sym("i64"), [sym("+"), sym("sc"), 2128n]],
            [sym("slkp"), sym("ptr"), [sym("i64->ptr"), sym("slk")]],
            [sym("shd_a"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2136n]]],
            [sym("stot_a"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2144n]]]
          ],
          [
            sym("$x12"),
            [sym("xchg"), sym("i64"), sym("slkp"), 0n, 1n],
            [sym("call-void"), "rt_spin_lock", sym("slk")]
          ],
          [
            sym("$x9"),
            [sym("n"), [sym("load"), sym("i64"), sym("shd_a"), 0n]],
            [
              sym("$x12"),
              sym("n"),
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i64"),
                  sym("shd_a"),
                  0n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("n")], 0n]
                ],
                [sym("store-rel"), sym("i64"), sym("slkp"), 0n, 0n],
                [sym("$x3"), [sym("i64->ptr"), sym("n")], 0n, 0n, 8n, 256n, 16n, 0n],
                [sym("ret"), sym("n")]
              ]
            ]
          ],
          [
            sym("$x9"),
            [sym("tot"), [sym("load"), sym("i64"), sym("stot_a"), 0n]],
            [
              sym("$x11"),
              [sym(">="), sym("tot"), 4096n],
              [sym("store-rel"), sym("i64"), sym("slkp"), 0n, 0n],
              [sym("tailcall"), "rt_w2p_msg_alloc", 232n]
            ],
            [sym("store"), sym("i64"), sym("stot_a"), 0n, [sym("+"), sym("tot"), 64n]],
            [sym("store-rel"), sym("i64"), sym("slkp"), 0n, 0n]
          ],
          [
            sym("$x9"),
            [sym("bm"), [sym("sys"), sym("mmap"), 0n, 16384n, 3n, 34n, -1n, 0n]],
            [
              sym("$x11"),
              [sym("or"), [sym("<="), sym("bm"), 0n], [sym("u>"), sym("bm"), -4096n]],
              [
                sym("$x12"),
                [sym("xchg"), sym("i64"), sym("slkp"), 0n, 1n],
                [sym("call-void"), "rt_spin_lock", sym("slk")]
              ],
              [
                sym("store"),
                sym("i64"),
                sym("stot_a"),
                0n,
                [sym("-"), [sym("load"), sym("i64"), sym("stot_a"), 0n], 64n]
              ],
              [sym("store-rel"), sym("i64"), sym("slkp"), 0n, 0n],
              [sym("ret"), 0n]
            ],
            [
              sym("let"),
              [[sym("k"), sym("i64"), 1n]],
              [
                sym("while"),
                [sym("<"), sym("k"), 63n],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("bm"), [sym("shl"), sym("k"), 8n]]],
                  0n,
                  [sym("+"), sym("bm"), [sym("shl"), [sym("+"), sym("k"), 1n], 8n]]
                ],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
              ]
            ],
            [
              sym("$x12"),
              [sym("xchg"), sym("i64"), sym("slkp"), 0n, 1n],
              [sym("call-void"), "rt_spin_lock", sym("slk")]
            ],
            [
              sym("$x9"),
              [sym("ci"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2152n]], 0n]],
              [
                sym("$x11"),
                [sym("<"), sym("ci"), 64n],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), [sym("+"), sym("sc"), 2160n], [sym("shl"), sym("ci"), 3n]]],
                  0n,
                  sym("bm")
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("sc"), 2152n]],
                  0n,
                  [sym("+"), sym("ci"), 1n]
                ]
              ]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("bm"), 16128n]],
              0n,
              [sym("load"), sym("i64"), sym("shd_a"), 0n]
            ],
            [sym("store"), sym("i64"), sym("shd_a"), 0n, [sym("+"), sym("bm"), 256n]],
            [sym("store-rel"), sym("i64"), sym("slkp"), 0n, 0n],
            [sym("$x3"), [sym("i64->ptr"), sym("bm")], 0n, 0n, 8n, 256n, 16n, 0n],
            [sym("ret"), sym("bm")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_pack_medium",
      [[sym("$x7"), sym("obj"), sym("tg"), sym("totb"), sym("poa")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("am"), [sym("call"), "rt_w2p_poa_alloc", sym("poa"), [sym("+"), 48n, sym("totb")]]],
        [
          sym("$x12"),
          sym("am"),
          [
            sym("let"),
            [[sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("am")]]],
            [
              sym("$x3"),
              sym("ap"),
              16n,
              [sym("+"), 24n, sym("totb")],
              24n,
              [sym("or"), sym("tg"), -9223372036854775808n],
              32n,
              sym("totb"),
              40n,
              0n
            ],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), sym("am"), 48n]],
              [sym("i64->ptr"), sym("obj")],
              sym("totb")
            ],
            [sym("ret"), sym("am"), 0n]
          ]
        ]
      ],
      [
        sym("$x8"),
        [
          sym("bytes"),
          [sym("call"), "rt_w2p_xf_map_bytes", [sym("+"), 48n, sym("totb")]],
          sym("cached"),
          [sym("call"), "rt_w2p_xf_blk_get", sym("bytes")],
          sym("msg"),
          [
            sym("if"),
            [sym("!="), sym("cached"), 0n],
            sym("cached"),
            [sym("sys"), sym("mmap"), 0n, sym("bytes"), 3n, 34n, -1n, 0n]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("msg"), 0n], [sym("u>"), sym("msg"), -4096n]],
          [sym("ret"), 0n, 2n]
        ],
        [
          sym("let"),
          [[sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg")]]],
          [
            sym("$x3"),
            sym("mp"),
            0n,
            0n,
            8n,
            sym("bytes"),
            16n,
            [sym("+"), 24n, sym("totb")],
            24n,
            [sym("or"), sym("tg"), -9223372036854775808n],
            32n,
            sym("totb"),
            40n,
            0n
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("msg"), 48n]],
            [sym("i64->ptr"), sym("obj")],
            sym("totb")
          ],
          [sym("ret"), sym("msg"), 0n]
        ]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel transfer routines (part 6). */
// local
function xaAirRtW2pXferG6(): unknown {
  return [[
    sym("routine"),
    "rt_w2p_xfer_pack_opt",
    [[sym("v"), sym("val")], [sym("allow_small"), sym("i64")]],
    sym("->"),
    [sym("i64"), sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("if"),
      [sym("!="), [sym("call"), "rt_ext_bytes_prescan_no_host_chk", [sym("val->i64"), sym("v")]], 0n],
      [sym("ret"), 0n, 4n]
    ],
    [
      sym("$x8"),
      [
        sym("vw"),
        [sym("val->i64"), sym("v")],
        sym("vtg"),
        [sym("and"), sym("vw"), 7n],
        sym("poa"),
        [sym("if"), [sym("!="), sym("allow_small"), 0n], [sym("call"), "rt_w2p_poa_state"], 0n]
      ],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("vtg"), 0n], [sym("=="), [sym("and"), sym("vtg"), 3n], 3n]],
        [
          sym("$x9"),
          [sym("msg0"), [sym("call"), "rt_w2p_xf_small_msg", sym("poa"), sym("allow_small"), 24n]],
          [sym("$x13"), sym("msg0"), [sym("ret"), 0n, 2n]],
          [
            sym("let"),
            [[sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg0")]]],
            [sym("$x3"), sym("mp"), 16n, 24n, 24n, sym("vw"), 32n, 0n, 40n, 0n],
            [sym("ret"), sym("msg0"), 0n]
          ]
        ]
      ],
      [
        sym("$x8"),
        [
          sym("vobj"),
          [sym("-"), sym("vw"), sym("vtg")],
          sym("vhdr"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("vobj")], 0n],
          sym("vsub"),
          [sym("and"), sym("vhdr"), 248n],
          sym("vtotb"),
          [sym("shr"), sym("vhdr"), 8n]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("and"), sym("vhdr"), 1799n], 0n],
            [sym("u>="), sym("vtotb"), 16n],
            [sym("u<="), sym("vtotb"), 4048n],
            [
              sym("or"),
              [sym("=="), sym("vsub"), 16n],
              [sym("=="), sym("vsub"), 72n],
              [sym("=="), sym("vsub"), 216n],
              [sym("=="), sym("vsub"), 48n],
              [sym("=="), sym("vsub"), 56n],
              [sym("=="), sym("vsub"), 88n],
              [sym("=="), sym("vsub"), 136n],
              [sym("=="), sym("vsub"), 184n],
              [sym("=="), sym("vsub"), 248n]
            ]
          ],
          [
            sym("$x9"),
            [
              sym("msg1"),
              [sym("call"), "rt_w2p_xf_small_msg", sym("poa"), sym("allow_small"), [sym("+"), 24n, sym("vtotb")]]
            ],
            [sym("$x13"), sym("msg1"), [sym("ret"), 0n, 2n]],
            [
              sym("let"),
              [[sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg1")]]],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("msg1"), 48n]],
                [sym("i64->ptr"), sym("vobj")],
                sym("vtotb")
              ],
              [
                sym("$x3"),
                sym("mp"),
                16n,
                [sym("+"), 24n, sym("vtotb")],
                24n,
                [sym("or"), sym("vtg"), -9223372036854775808n],
                32n,
                sym("vtotb"),
                40n,
                0n
              ],
              [sym("ret"), sym("msg1"), 0n]
            ]
          ]
        ],
        [
          sym("$x16"),
          [
            sym("and"),
            [sym("=="), [sym("and"), sym("vhdr"), 1799n], 0n],
            [sym("u>"), sym("vtotb"), 4048n],
            [sym("u<"), sym("vtotb"), 1048576n],
            [
              sym("or"),
              [sym("=="), sym("vsub"), 16n],
              [sym("=="), sym("vsub"), 56n],
              [sym("=="), sym("vsub"), 88n],
              [sym("=="), sym("vsub"), 136n],
              [sym("=="), sym("vsub"), 184n],
              [sym("=="), sym("vsub"), 248n]
            ]
          ],
          "rt_w2p_xf_pack_medium",
          sym("vobj"),
          sym("vtg"),
          sym("vtotb"),
          sym("poa")
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), sym("vtg"), 5n],
            [sym("=="), sym("vsub"), 104n],
            [sym("=="), [sym("and"), sym("vhdr"), 1799n], 0n],
            [sym("u>="), sym("vtotb"), 16n],
            [sym("u<="), sym("vtotb"), 4048n]
          ],
          [
            sym("$x8"),
            [
              sym("vlen"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("vobj")], 8n],
              sym("fe"),
              [sym("+"), 16n, [sym("shl"), sym("vlen"), 3n]]
            ],
            [
              sym("if"),
              [sym("u<="), sym("fe"), sym("vtotb")],
              [
                sym("$x9"),
                [sym("f"), 16n, sym("all_imm"), 1n],
                [
                  sym("while"),
                  [sym("u<"), sym("f"), sym("fe")],
                  [
                    sym("$x9"),
                    [sym("el"), [sym("$x6"), sym("vobj"), sym("f")]],
                    [
                      sym("$x11"),
                      [
                        sym("not"),
                        [
                          sym("or"),
                          [sym("=="), [sym("and"), sym("el"), 7n], 0n],
                          [sym("and"), [sym(">="), sym("el"), 0n], [sym("=="), [sym("and"), sym("el"), 3n], 3n]]
                        ]
                      ],
                      [sym("set!"), sym("all_imm"), 0n],
                      [sym("break")]
                    ]
                  ],
                  [sym("$x23"), sym("f"), 8n]
                ],
                [
                  sym("$x12"),
                  sym("all_imm"),
                  [
                    sym("$x9"),
                    [
                      sym("msg2"),
                      [sym("call"), "rt_w2p_xf_small_msg", sym("poa"), sym("allow_small"), [sym("+"), 24n, sym("vtotb")]]
                    ],
                    [sym("$x13"), sym("msg2"), [sym("ret"), 0n, 2n]],
                    [
                      sym("let"),
                      [[sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg2")]]],
                      [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("msg2"), 48n]],
                        [sym("i64->ptr"), sym("vobj")],
                        sym("vtotb")
                      ],
                      [
                        sym("$x3"),
                        sym("mp"),
                        16n,
                        [sym("+"), 24n, sym("vtotb")],
                        24n,
                        [sym("or"), sym("vtg"), -9223372036854775808n],
                        32n,
                        sym("vtotb"),
                        40n,
                        0n
                      ],
                      [sym("ret"), sym("msg2"), 0n]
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
      sym("let"),
      [[sym("slim"), sym("i64"), [sym("tc-load"), sym("stack-limit")]]],
      [
        sym("if"),
        [
          sym("or"),
          [sym("=="), sym("slim"), 0n],
          [
            sym("and"),
            [sym("u<="), sym("slim"), -20481n],
            [sym("u>"), [sym("fp-get")], [sym("+"), sym("slim"), 20480n]]
          ]
        ],
        [sym("tailcall"), "rt_w2p_xf_pack_graph_big", sym("v"), sym("allow_small")],
        [sym("tailcall"), "rt_w2p_xf_pack_graph_small", sym("v"), sym("allow_small")]
      ]
    ]
  ], [
    sym("routine"),
    "rt_w2p_xf_pack_graph_big",
    [[sym("v"), sym("val")], [sym("allow_small"), sym("i64")]],
    sym("->"),
    [sym("i64"), sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [
          sym("$x2"),
          sym("st"),
          [sym("ptr->i64"), [sym("alloca"), 120n]],
          sym("sbuf"),
          [sym("ptr->i64"), [sym("alloca"), 4096n]],
          sym("sht0"),
          [sym("ptr->i64"), [sym("alloca"), 512n]],
          sym("sht1"),
          [sym("ptr->i64"), [sym("alloca"), 8192n]],
          sym("sref"),
          [sym("ptr->i64"), [sym("alloca"), 256n]]
        ],
        [sym("stp"), sym("ptr"), [sym("i64->ptr"), sym("st")]]
      ],
      [
        sym("$x3"),
        sym("stp"),
        0n,
        sym("sbuf"),
        8n,
        4096n,
        16n,
        0n,
        24n,
        sym("sht0"),
        32n,
        32n,
        40n,
        0n,
        48n,
        0n,
        56n,
        0n,
        64n,
        0n,
        72n,
        sym("sref"),
        80n,
        32n,
        88n,
        0n,
        96n,
        0n,
        104n,
        sym("sht1"),
        112n,
        0n
      ],
      [
        sym("let-mv"),
        [[sym("msg"), sym("i64")], [sym("status"), sym("i64")]],
        [sym("call"), "rt_w2p_xf_pack_graph_run", sym("v"), sym("allow_small"), sym("st")],
        [sym("ret"), sym("msg"), sym("status")]
      ]
    ]
  ], [
    sym("routine"),
    "rt_w2p_xf_pack_graph_small",
    [[sym("v"), sym("val")], [sym("allow_small"), sym("i64")]],
    sym("->"),
    [sym("i64"), sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [
          sym("$x2"),
          sym("st"),
          [sym("ptr->i64"), [sym("alloca"), 120n]],
          sym("sbuf"),
          [sym("ptr->i64"), [sym("alloca"), 1024n]],
          sym("sht0"),
          [sym("ptr->i64"), [sym("alloca"), 512n]],
          sym("sref"),
          [sym("ptr->i64"), [sym("alloca"), 256n]]
        ],
        [sym("stp"), sym("ptr"), [sym("i64->ptr"), sym("st")]]
      ],
      [
        sym("$x3"),
        sym("stp"),
        0n,
        sym("sbuf"),
        8n,
        1024n,
        16n,
        0n,
        24n,
        sym("sht0"),
        32n,
        32n,
        40n,
        0n,
        48n,
        0n,
        56n,
        0n,
        64n,
        0n,
        72n,
        sym("sref"),
        80n,
        32n,
        88n,
        0n,
        96n,
        0n,
        104n,
        0n,
        112n,
        0n
      ],
      [
        sym("let-mv"),
        [[sym("msg"), sym("i64")], [sym("status"), sym("i64")]],
        [sym("call"), "rt_w2p_xf_pack_graph_run", sym("v"), sym("allow_small"), sym("st")],
        [sym("ret"), sym("msg"), sym("status")]
      ]
    ]
  ], [sym("routine"), "rt_w2p_xf_pack_graph_run", [[sym("v"), sym("val")], [sym("$x7"), sym("allow_small"), sym("st")]], sym("->"), [sym("i64"), sym("i64")], [sym("attrs"), sym("noguard")], [
    sym("let*"),
    [[sym("$x2"), sym("root"), 0n, sym("scan"), 0n]],
    [sym("call-void"), "rt_w2p_zero_qwords", [sym("$x6"), sym("st"), 24n], 256n],
    [sym("set!"), sym("root"), [sym("call"), "rt_w2p_xf_val", sym("st"), [sym("val->i64"), sym("v")]]],
    [
      sym("while"),
      [
        sym("and"),
        [sym("=="), [sym("$x6"), sym("st"), 48n], 0n],
        [sym("u<"), sym("scan"), [sym("$x6"), sym("st"), 16n]]
      ],
      [
        sym("let-mv"),
        [[sym("next_scan"), sym("i64")], [sym("field"), sym("i64")]],
        [sym("call"), "rt_w2p_xf_pack_loop", sym("st"), sym("scan")],
        [sym("set!"), sym("scan"), sym("next_scan")],
        [
          sym("$x12"),
          sym("field"),
          [
            sym("$x8"),
            [
              sym("obj_p"),
              [sym("$x40"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n], 48n, sym("scan")],
              sym("totb"),
              [sym("shr"), [sym("$x6"), sym("obj_p"), 0n], 8n]
            ],
            [
              sym("let-mv"),
              [[sym("fs"), sym("i64")], [sym("fe"), sym("i64")]],
              [sym("call"), "rt_w2p_xf_fields", sym("obj_p")],
              [
                sym("$x9"),
                [sym("f"), sym("field")],
                [
                  sym("while"),
                  [sym("and"), [sym("=="), [sym("$x6"), sym("st"), 48n], 0n], [sym("u<"), sym("f"), sym("fe")]],
                  [
                    sym("$x8"),
                    [
                      sym("fa"),
                      [
                        sym("$x40"),
                        [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n], 48n],
                        sym("scan"),
                        sym("f")
                      ],
                      sym("fw"),
                      [sym("$x6"), sym("fa"), 0n]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym(">"), sym("fw"), 0n],
                        [sym("!="), [sym("and"), sym("fw"), 7n], 0n],
                        [sym("!="), [sym("and"), sym("fw"), 3n], 3n]
                      ],
                      [
                        sym("$x9"),
                        [sym("nw"), [sym("call"), "rt_w2p_xf_val", sym("st"), sym("fw")]],
                        [
                          sym("store"),
                          sym("i64"),
                          [
                            sym("i64->ptr"),
                            [
                              sym("$x40"),
                              [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n], 48n],
                              sym("scan"),
                              sym("f")
                            ]
                          ],
                          0n,
                          sym("nw")
                        ]
                      ]
                    ]
                  ],
                  [sym("$x23"), sym("f"), 8n]
                ]
              ]
            ],
            [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]]
          ]
        ]
      ]
    ],
    [
      sym("if"),
      [
        sym("and"),
        [sym("=="), [sym("$x6"), sym("st"), 48n], 0n],
        [
          sym("or"),
          [sym("!="), [sym("$x6"), sym("st"), 56n], 0n],
          [sym("!="), [sym("$x6"), sym("st"), 112n], 0n]
        ]
      ],
      [sym("call"), "rt_w2p_xf_reserve", sym("st"), [sym("shl"), [sym("$x6"), sym("st"), 88n], 3n]]
    ],
    [
      sym("$x8"),
      [
        sym("status"),
        [sym("$x6"), sym("st"), 48n],
        sym("used"),
        [sym("$x6"), sym("st"), 16n],
        sym("nref"),
        [sym("$x6"), sym("st"), 88n],
        sym("plen"),
        [sym("+"), [sym("+"), 24n, sym("used")], [sym("shl"), sym("nref"), 3n]],
        sym("need"),
        [sym("and"), [sym("+"), sym("plen"), 4119n], -4096n],
        sym("msg"),
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), sym("status"), 0n],
            [sym("=="), sym("nref"), 0n],
            [sym("!="), sym("allow_small"), 0n],
            [sym("or"), [sym("=="), [sym("$x6"), sym("st"), 56n], 0n], [sym("u<="), sym("plen"), 262144n]]
          ],
          [sym("call"), "rt_w2p_poa_alloc", [sym("call"), "rt_w2p_poa_state"], [sym("+"), 24n, sym("plen")]],
          0n
        ]
      ],
      [
        sym("$x12"),
        sym("msg"),
        [
          sym("memcpy"),
          [sym("i64->ptr"), [sym("+"), sym("msg"), 48n]],
          [sym("i64->ptr"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n], 48n]],
          sym("used")
        ],
        [
          sym("if"),
          [sym("and"), [sym("=="), sym("status"), 0n], [sym("!="), [sym("$x6"), sym("st"), 56n], 0n]],
          [
            sym("$x9"),
            [sym("cap"), [sym("$x6"), sym("st"), 8n]],
            [sym("set!"), sym("msg"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 56n, 0n],
            [
              sym("$x9"),
              [
                sym("keep"),
                [
                  sym("if"),
                  [sym("=="), [sym("arch-id")], 1n],
                  [sym("and"), [sym("+"), sym("need"), 16383n], -16384n],
                  sym("need")
                ]
              ],
              [
                sym("$x11"),
                [
                  sym("and"),
                  [sym("<"), [sym("call"), "rt_w2p_xf_blk_cls", sym("cap")], 0n],
                  [sym(">="), [sym("-"), sym("cap"), sym("keep")], 65536n]
                ],
                [
                  sym("sys-void"),
                  sym("munmap"),
                  [sym("+"), sym("msg"), sym("keep")],
                  [sym("-"), sym("cap"), sym("keep")]
                ],
                [sym("set!"), sym("cap"), sym("keep")]
              ]
            ],
            [sym("$x3"), [sym("i64->ptr"), sym("msg")], 0n, 0n, 8n, sym("cap")]
          ],
          [
            sym("$x13"),
            sym("status"),
            [
              sym("progn"),
              [
                sym("set!"),
                sym("msg"),
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("allow_small"), 0n], [sym("u<="), sym("plen"), 232n]],
                  [sym("call"), "rt_w2p_smsg_alloc"],
                  [sym("call"), "rt_w2p_msg_alloc", sym("plen")]
                ]
              ],
              [
                sym("$x13"),
                sym("msg"),
                [sym("set!"), sym("status"), 2n],
                [
                  sym("progn"),
                  [
                    sym("$x11"),
                    [sym(">"), sym("need"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]],
                    [sym("$x3"), [sym("i64->ptr"), sym("msg")], 0n, 0n, 8n, sym("need")]
                  ],
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), sym("msg"), 48n]],
                    [sym("i64->ptr"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n], 48n]],
                    sym("used")
                  ]
                ]
              ]
            ]
          ]
        ]
      ],
      [
        sym("$x13"),
        sym("status"),
        [
          sym("progn"),
          [
            sym("$x3"),
            [sym("i64->ptr"), sym("msg")],
            16n,
            [sym("if"), [sym(">"), sym("nref"), 0n], [sym("or"), sym("plen"), 288230376151711744n], sym("plen")],
            24n,
            sym("root"),
            32n,
            sym("used"),
            40n,
            sym("nref")
          ],
          [
            sym("if"),
            [sym(">"), sym("nref"), 0n],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), [sym("+"), sym("msg"), 48n], sym("used")]],
              [sym("i64->ptr"), [sym("$x6"), sym("st"), 72n]],
              [sym("shl"), sym("nref"), 3n]
            ]
          ]
        ],
        [sym("call-void"), "rt_w2p_xf_release_refs", [sym("$x6"), sym("st"), 72n], sym("nref")]
      ],
      [
        sym("$x12"),
        [sym("$x6"), sym("st"), 56n],
        [
          sym("call-void"),
          "rt_w2p_xf_blk_release",
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n],
          [sym("$x6"), sym("st"), 8n]
        ]
      ],
      [
        sym("$x12"),
        [sym("$x6"), sym("st"), 64n],
        [
          sym("call-void"),
          "rt_w2p_xf_blk_release",
          [sym("$x6"), sym("st"), 24n],
          [sym("shl"), [sym("$x6"), sym("st"), 32n], 4n]
        ]
      ],
      [
        sym("$x12"),
        [sym("$x6"), sym("st"), 96n],
        [
          sym("sys-void"),
          sym("munmap"),
          [sym("$x6"), sym("st"), 72n],
          [sym("shl"), [sym("$x6"), sym("st"), 80n], 3n]
        ]
      ],
      [sym("ret"), sym("msg"), sym("status")]
    ]
  ]]];
}

/** Compact Wave 2 parallel transfer routines (part 7). */
// local
function xaAirRtW2pXferG7(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_xfer_pack",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w2p_xfer_pack_opt", sym("v"), 0n]
    ],
    [
      sym("routine"),
      "rt_w2p_xfer_fail_msg",
      [[sym("status"), sym("i64")]],
      sym("val"),
      [sym("$x14"), [sym("=="), sym("status"), 4n], [sym("data"), "rt_d_w2p_eb_escape"]],
      [sym("$x14"), [sym("=="), sym("status"), 3n], [sym("data"), "rt_d_w2p_msg_xfer_big"]],
      [sym("$x14"), [sym("=="), sym("status"), 1n], [sym("data"), "rt_d_w2p_msg_xfer_cell"]],
      [sym("ret"), [sym("data"), "rt_d_w2p_msg_xfer_bad"]]
    ],
    [
      sym("routine"),
      "rt_w2p_xfer_raise",
      [[sym("status"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("if"), [sym("=="), sym("status"), 2n], [sym("call-void"), "rt_gc_oom"]],
      [
        sym("let"),
        [[sym("m"), sym("val"), [sym("call"), "rt_w2p_xfer_fail_msg", sym("status")]]],
        [sym("tailcall"), "rt_fatal_str", sym("m")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_reloc_range",
      [[sym("$x7"), sym("dst"), sym("n")]],
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("p"),
          sym("dst"),
          sym("end"),
          [sym("+"), sym("dst"), sym("n")],
          sym("bias"),
          [sym("xor"), sym("dst"), -9223372036854775808n],
          sym("has_fut"),
          0n
        ],
        [
          sym("while"),
          [sym("u<"), sym("p"), sym("end")],
          [
            sym("let*"),
            [
              [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
              [
                sym("$x2"),
                sym("hdr"),
                [sym("load"), sym("i64"), sym("pp"), 0n],
                sym("sub"),
                [sym("and"), sym("hdr"), 248n],
                sym("totb"),
                [sym("shr"), sym("hdr"), 8n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 8n],
              [
                sym("$x9"),
                [
                  sym("w0"),
                  [sym("load"), sym("i64"), sym("pp"), 8n],
                  sym("w1"),
                  [sym("load"), sym("i64"), sym("pp"), 16n]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("<"), sym("w0"), 0n], [sym("!="), [sym("and"), sym("w0"), 7n], 0n]],
                  [sym("store"), sym("i64"), sym("pp"), 8n, [sym("+"), sym("w0"), sym("bias")]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("<"), sym("w1"), 0n], [sym("!="), [sym("and"), sym("w1"), 7n], 0n]],
                  [sym("store"), sym("i64"), sym("pp"), 16n, [sym("+"), sym("w1"), sym("bias")]]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("sub"), 16n],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 104n],
                  [
                    sym("$x8"),
                    [
                      sym("fe0"),
                      [sym("+"), 16n, [sym("shl"), [sym("load"), sym("i64"), sym("pp"), 8n], 3n]],
                      sym("fe"),
                      [sym("if"), [sym("u>"), sym("fe0"), sym("totb")], sym("totb"), sym("fe0")],
                      sym("f"),
                      16n
                    ],
                    [
                      sym("while"),
                      [sym("u<"), sym("f"), sym("fe")],
                      [
                        sym("$x9"),
                        [sym("w"), [sym("load"), sym("i64"), sym("pp"), sym("f")]],
                        [
                          sym("if"),
                          [sym("and"), [sym("<"), sym("w"), 0n], [sym("!="), [sym("and"), sym("w"), 7n], 0n]],
                          [sym("store"), sym("i64"), sym("pp"), sym("f"), [sym("+"), sym("w"), sym("bias")]]
                        ]
                      ],
                      [sym("$x23"), sym("f"), 8n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 232n],
                    [
                      sym("$x9"),
                      [sym("f"), 16n],
                      [
                        sym("while"),
                        [sym("u<"), sym("f"), sym("totb")],
                        [
                          sym("$x9"),
                          [sym("w"), [sym("load"), sym("i64"), sym("pp"), sym("f")]],
                          [
                            sym("if"),
                            [sym("and"), [sym("<"), sym("w"), 0n], [sym("!="), [sym("and"), sym("w"), 7n], 0n]],
                            [sym("store"), sym("i64"), sym("pp"), sym("f"), [sym("+"), sym("w"), sym("bias")]]
                          ]
                        ],
                        [sym("$x23"), sym("f"), 8n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("sub"), 168n],
                      [
                        sym("$x9"),
                        [sym("w"), [sym("load"), sym("i64"), sym("pp"), 16n]],
                        [
                          sym("if"),
                          [sym("and"), [sym("<"), sym("w"), 0n], [sym("!="), [sym("and"), sym("w"), 7n], 0n]],
                          [sym("store"), sym("i64"), sym("pp"), 16n, [sym("+"), sym("w"), sym("bias")]]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("sub"), 32n],
                        [
                          sym("$x9"),
                          [sym("f"), 32n],
                          [
                            sym("while"),
                            [sym("u<"), sym("f"), sym("totb")],
                            [
                              sym("$x9"),
                              [sym("w"), [sym("load"), sym("i64"), sym("pp"), sym("f")]],
                              [
                                sym("if"),
                                [sym("and"), [sym("<"), sym("w"), 0n], [sym("!="), [sym("and"), sym("w"), 7n], 0n]],
                                [sym("store"), sym("i64"), sym("pp"), sym("f"), [sym("+"), sym("w"), sym("bias")]]
                              ]
                            ],
                            [sym("$x23"), sym("f"), 8n]
                          ]
                        ],
                        [
                          sym("$x11"),
                          [
                            sym("or"),
                            [sym("=="), sym("sub"), 24n],
                            [sym("=="), sym("sub"), 40n],
                            [sym("=="), sym("sub"), 64n],
                            [sym("=="), sym("sub"), 120n],
                            [sym("=="), sym("sub"), 152n],
                            [sym("=="), sym("sub"), 176n],
                            [sym("=="), sym("sub"), 200n]
                          ],
                          [
                            sym("$x9"),
                            [sym("w"), [sym("load"), sym("i64"), sym("pp"), 8n]],
                            [
                              sym("if"),
                              [sym("and"), [sym("<"), sym("w"), 0n], [sym("!="), [sym("and"), sym("w"), 7n], 0n]],
                              [sym("store"), sym("i64"), sym("pp"), 8n, [sym("+"), sym("w"), sym("bias")]]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("sub"), 176n],
                            [
                              sym("$x9"),
                              [sym("pend"), [sym("load"), sym("i64"), sym("pp"), 16n]],
                              [
                                sym("$x15"),
                                [
                                  sym("and"),
                                  [sym("!="), sym("pend"), 0n],
                                  [sym("!="), sym("pend"), 1n],
                                  [sym("!="), sym("pend"), 2n]
                                ],
                                sym("has_fut"),
                                1n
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
            [sym("$x23"), sym("p"), sym("totb")]
          ]
        ],
        [sym("ret"), sym("has_fut")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_leaf_sum",
      [[sym("$x7"), sym("refs"), sym("nref")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("sum"), 0n, sym("i"), 0n],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("nref")],
          [
            sym("$x8"),
            [
              sym("r"),
              [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("refs")], sym("i"), 8n, 0n],
              sym("rk"),
              [sym("and"), sym("r"), 7n]
            ],
            [
              sym("$x15"),
              [sym("or"), [sym("=="), sym("rk"), 1n], [sym("=="), sym("rk"), 3n]],
              sym("sum"),
              [sym("+"), sym("sum"), [sym("shr"), [sym("$x6"), [sym("-"), sym("r"), sym("rk")], 16n], 8n]]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), sym("sum")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_leaf_rebase",
      [[sym("$x7"), sym("w"), sym("refs"), sym("nref"), sym("start")]],
      sym("i64"),
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<="), sym("w"), 0n],
            [sym("not"), [sym("or"), [sym("=="), sym("tg"), 2n], [sym("=="), sym("tg"), 5n]]]
          ],
          [sym("ret"), sym("w")]
        ],
        [
          sym("$x8"),
          [
            sym("obj"),
            [sym("-"), sym("w"), sym("tg")],
            sym("hdr"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), [sym("and"), sym("hdr"), 4n], 0n],
              [
                sym("not"),
                [sym("and"), [sym("=="), sym("tg"), 2n], [sym("=="), [sym("and"), sym("hdr"), 248n], 144n]]
              ]
            ],
            [sym("ret"), sym("w")]
          ],
          [
            sym("$x9"),
            [sym("i"), 0n, sym("p"), sym("start")],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("nref")],
              [
                sym("$x8"),
                [
                  sym("r"),
                  [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("refs")], sym("i"), 8n, 0n],
                  sym("rk"),
                  [sym("and"), sym("r"), 7n]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("rk"), 1n], [sym("=="), sym("rk"), 3n]],
                  [
                    sym("$x9"),
                    [sym("m"), [sym("-"), sym("r"), sym("rk")]],
                    [sym("$x14"), [sym("=="), [sym("+"), sym("m"), 16n], sym("obj")], [sym("or"), sym("p"), sym("tg")]],
                    [
                      sym("$x23"),
                      sym("p"),
                      [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 16n], 8n]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ]
        ],
        [sym("ret"), sym("w")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_leaf_copy",
      [[sym("$x7"), sym("dst"), sym("n"), sym("refs"), sym("nref")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x8"),
        [sym("end"), [sym("+"), sym("dst"), sym("n")], sym("p"), sym("end"), sym("i"), 0n],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("nref")],
          [
            sym("$x8"),
            [
              sym("r"),
              [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("refs")], sym("i"), 8n, 0n],
              sym("rk"),
              [sym("and"), sym("r"), 7n]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("rk"), 1n], [sym("=="), sym("rk"), 3n]],
              [
                sym("$x8"),
                [
                  sym("obj"),
                  [sym("+"), [sym("-"), sym("r"), sym("rk")], 16n],
                  sym("hdr"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n],
                  sym("sz"),
                  [sym("shr"), sym("hdr"), 8n]
                ],
                [sym("memcpy"), [sym("i64->ptr"), sym("p")], [sym("i64->ptr"), sym("obj")], sym("sz")],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("p")],
                  0n,
                  [
                    sym("if"),
                    [sym("=="), sym("rk"), 1n],
                    [sym("or"), [sym("and"), sym("hdr"), -249n], 16n],
                    [sym("and"), sym("hdr"), -5n]
                  ]
                ],
                [sym("$x23"), sym("p"), sym("sz")]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("set!"), sym("p"), sym("dst")],
        [
          sym("while"),
          [sym("u<"), sym("p"), sym("end")],
          [
            sym("let-mv"),
            [[sym("fs"), sym("i64")], [sym("fe"), sym("i64")]],
            [sym("call"), "rt_w2p_xf_fields", sym("p")],
            [
              sym("while"),
              [sym("u<"), sym("fs"), sym("fe")],
              [
                sym("$x8"),
                [
                  sym("slot"),
                  [sym("+"), sym("p"), sym("fs")],
                  sym("w"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("slot")],
                  0n,
                  [sym("call"), "rt_w2p_xf_leaf_rebase", sym("w"), sym("refs"), sym("nref"), sym("end")]
                ]
              ],
              [sym("$x23"), sym("fs"), 8n]
            ]
          ],
          [
            sym("$x23"),
            sym("p"),
            [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n], 8n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xfer_unpack",
      [[sym("msg"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("=="), sym("msg"), 0n],
        [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [null]]]
      ],
      [
        sym("let*"),
        [
          [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg")]],
          [sym("nref"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 40n]]
        ],
        [sym("$x12"), sym("nref"), [sym("tailcall"), "rt_w2p_xfer_unpack_refs", sym("msg")]],
        [
          sym("$x9"),
          [
            sym("root"),
            [sym("load"), sym("i64"), sym("mp"), 24n],
            sym("n"),
            [sym("load"), sym("i64"), sym("mp"), 32n]
          ],
          [sym("$x14"), [sym("=="), sym("n"), 0n], [sym("i64->val"), sym("root")]],
          [
            sym("$x9"),
            [sym("dst"), [sym("call"), "rt_alloc", sym("n")]],
            [
              sym("memcpy"),
              [sym("i64->ptr"), sym("dst")],
              [sym("i64->ptr"), [sym("+"), sym("msg"), 48n]],
              sym("n")
            ],
            [sym("call"), "rt_w2p_xf_reloc_range", sym("dst"), sym("n")],
            [
              sym("$x14"),
              [sym("and"), [sym("<"), sym("root"), 0n], [sym("!="), [sym("and"), sym("root"), 7n], 0n]],
              [sym("i64->val"), [sym("+"), sym("root"), [sym("xor"), sym("dst"), -9223372036854775808n]]]
            ],
            [sym("ret"), [sym("i64->val"), sym("root")]]
          ]
        ]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel transfer routines (part 8). */
// local
function xaAirRtW2pXferG8(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_xfer_unpack_refs",
      [[sym("msg"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg")]],
          [
            sym("$x2"),
            sym("root"),
            [sym("load"), sym("i64"), sym("mp"), 24n],
            sym("n"),
            [sym("load"), sym("i64"), sym("mp"), 32n],
            sym("nref"),
            [sym("load"), sym("i64"), sym("mp"), 40n],
            sym("refs"),
            [sym("+"), [sym("+"), sym("msg"), 48n], sym("n")],
            sym("sb"),
            [sym("tc-load"), sym("sandbox")]
          ],
          [
            sym("capped"),
            sym("b1"),
            [
              sym("or"),
              [sym("=="), sym("sb"), 1n],
              [sym("=="), sym("sb"), 2n],
              [sym(">"), [sym("call"), "rt_w1s_max_heap_cap"], 0n]
            ]
          ],
          [
            sym("$x2"),
            sym("extra"),
            [
              sym("if"),
              [sym("and"), sym("capped"), [sym(">"), sym("nref"), 0n]],
              [sym("call"), "rt_w2p_xf_leaf_sum", sym("refs"), sym("nref")],
              0n
            ],
            sym("i"),
            0n
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym(">"), sym("nref"), 0n], [sym("not"), sym("capped")]],
          [sym("call-void"), "rt_w2p_hold_gc_pressure"]
        ],
        [
          sym("$x8"),
          [
            sym("total"),
            [sym("+"), sym("n"), sym("extra")],
            sym("dst"),
            [sym("if"), [sym("=="), sym("total"), 0n], 0n, [sym("call"), "rt_alloc", sym("total")]]
          ],
          [
            sym("if"),
            [sym(">"), sym("n"), 0n],
            [
              sym("memcpy"),
              [sym("i64->ptr"), sym("dst")],
              [sym("i64->ptr"), [sym("+"), sym("msg"), 48n]],
              sym("n")
            ]
          ],
          [
            sym("$x11"),
            [sym(">"), sym("extra"), 0n],
            [sym("call-void"), "rt_w2p_xf_leaf_copy", sym("dst"), sym("n"), sym("refs"), sym("nref")],
            [
              sym("set!"),
              sym("root"),
              [
                sym("call"),
                "rt_w2p_xf_leaf_rebase",
                sym("root"),
                sym("refs"),
                sym("nref"),
                [sym("+"), sym("dst"), sym("n")]
              ]
            ]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("nref")],
            [
              sym("$x8"),
              [
                sym("e"),
                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("refs")], sym("i"), 8n, 0n],
                sym("k"),
                [sym("and"), sym("e"), 7n]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("not"), sym("capped")],
                  [sym("or"), [sym("=="), sym("k"), 1n], [sym("=="), sym("k"), 3n]]
                ],
                [
                  sym("$x13"),
                  [sym("call"), "rt_w2p_sbin_register", [sym("-"), sym("e"), sym("k")]],
                  [sym("call-void"), "rt_gc_oom"]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("$x14"), [sym("=="), sym("n"), 0n], [sym("i64->val"), sym("root")]],
          [
            sym("$x12"),
            [sym("call"), "rt_w2p_xf_reloc_range", sym("dst"), sym("n")],
            [
              sym("$x9"),
              [sym("p"), sym("dst"), sym("end"), [sym("+"), sym("dst"), sym("n")]],
              [
                sym("while"),
                [sym("u<"), sym("p"), sym("end")],
                [
                  sym("let"),
                  [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]]],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("hdr"), 248n], 176n],
                    [
                      sym("$x9"),
                      [sym("pend"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 16n]],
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
                          [sym("call"), "rt_w1s_fut_weak_reg", sym("p"), sym("pend"), 0n],
                          [sym("call-void"), "rt_gc_oom"],
                          [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 56n]], 0n, 1n]
                        ]
                      ]
                    ]
                  ],
                  [sym("$x23"), sym("p"), [sym("shr"), sym("hdr"), 8n]]
                ]
              ]
            ]
          ],
          [
            sym("$x14"),
            [sym("and"), [sym("<"), sym("root"), 0n], [sym("!="), [sym("and"), sym("root"), 7n], 0n]],
            [sym("i64->val"), [sym("+"), sym("root"), [sym("xor"), sym("dst"), -9223372036854775808n]]]
          ],
          [sym("ret"), [sym("i64->val"), sym("root")]]
        ]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel TCP/socket routines (part 1). */
// local
function xaAirRtW2pTcpG1(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_env_get",
      [[sym("$x7"), sym("key_ptr"), sym("key_len")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("ep"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0n]],
        [sym("if"), [sym("=="), sym("ep"), 0n], [sym("ret"), 0n, 0n]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("$x9"),
            [sym("ent"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n]],
            [sym("if"), [sym("=="), sym("ent"), 0n], [sym("ret"), 0n, 0n]],
            [
              sym("$x9"),
              [sym("match"), 1n, sym("i"), 0n],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("key_len")],
                [
                  sym("$x9"),
                  [
                    sym("ce"),
                    [sym("$x5"), [sym("i64->ptr"), sym("ent")], sym("i")],
                    sym("ck"),
                    [sym("$x5"), [sym("i64->ptr"), sym("key_ptr")], sym("i")]
                  ],
                  [
                    sym("$x11"),
                    [sym("or"), [sym("=="), sym("ce"), 0n], [sym("!="), sym("ce"), sym("ck")]],
                    [sym("set!"), sym("match"), 0n],
                    [sym("break")]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [
                sym("$x12"),
                sym("match"),
                [
                  sym("$x9"),
                  [sym("vptr"), [sym("+"), sym("ent"), sym("key_len")], sym("vlen"), 0n],
                  [
                    sym("while"),
                    [sym("!="), [sym("$x5"), [sym("i64->ptr"), sym("vptr")], sym("vlen")], 0n],
                    [sym("$x23"), sym("vlen"), 1n]
                  ],
                  [sym("ret"), sym("vptr"), sym("vlen")]
                ]
              ]
            ]
          ],
          [sym("$x23"), sym("ep"), 8n]
        ],
        [sym("ret"), 0n, 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_cookie_get",
      null,
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let-mv"),
        [[sym("vp"), sym("i64")], [sym("vl"), sym("i64")]],
        [sym("call"), "rt_w2p_env_get", [sym("val->i64"), [sym("data"), "rt_d_w2p_env_cookie"]], 18n],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("vp"), 0n], [sym("<"), sym("vl"), 16n], [sym(">"), sym("vl"), 256n]],
          [sym("ret"), 0n, 0n]
        ],
        [sym("ret"), sym("vp"), sym("vl")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_parse_ipv4",
      [[sym("$x7"), sym("s_ptr"), sym("slen")]],
      sym("i64"),
      [
        sym("if"),
        [sym("=="), sym("slen"), 9n],
        [
          sym("$x9"),
          [sym("lc"), [sym("val->i64"), [sym("data"), "rt_d_w2p_localhost"]], sym("eq_p"), 1n, sym("k"), 0n],
          [
            sym("while"),
            [sym("<"), sym("k"), 9n],
            [
              sym("if"),
              [
                sym("!="),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("k")]],
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("lc")], sym("k")]]
              ],
              [sym("progn"), [sym("set!"), sym("eq_p"), 0n], [sym("break")]]
            ],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
          ],
          [sym("$x14"), [sym("!="), sym("eq_p"), 0n], 16777343n]
        ]
      ],
      [
        sym("$x9"),
        [sym("out"), 0n, sym("shift"), 0n, sym("pos"), 0n, sym("oct"), 0n],
        [
          sym("while"),
          [sym("<"), sym("oct"), 4n],
          [sym("if"), [sym(">="), sym("pos"), sym("slen")], [sym("ret"), -1n]],
          [
            sym("$x9"),
            [
              sym("d0"),
              [
                sym("-"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("pos")]],
                48n
              ]
            ],
            [sym("if"), [sym("or"), [sym("<"), sym("d0"), 0n], [sym(">"), sym("d0"), 9n]], [sym("ret"), -1n]],
            [
              sym("$x9"),
              [sym("val_o"), sym("d0")],
              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
              [
                sym("while"),
                [sym("<"), sym("pos"), sym("slen")],
                [
                  sym("$x9"),
                  [
                    sym("d"),
                    [
                      sym("-"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("pos")]],
                      48n
                    ]
                  ],
                  [sym("if"), [sym("or"), [sym("<"), sym("d"), 0n], [sym(">"), sym("d"), 9n]], [sym("break")]],
                  [sym("set!"), sym("val_o"), [sym("$x22"), sym("val_o"), 10n, sym("d")]],
                  [sym("if"), [sym(">"), sym("val_o"), 255n], [sym("ret"), -1n]],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
                ]
              ],
              [sym("set!"), sym("out"), [sym("$x20"), sym("out"), sym("val_o"), sym("shift")]],
              [sym("$x23"), sym("shift"), 8n],
              [sym("set!"), sym("oct"), [sym("+"), sym("oct"), 1n]],
              [
                sym("$x11"),
                [sym("<"), sym("oct"), 4n],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym(">="), sym("pos"), sym("slen")],
                    [
                      sym("!="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("pos")]],
                      46n
                    ]
                  ],
                  [sym("ret"), -1n]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
              ]
            ]
          ]
        ],
        [sym("if"), [sym("!="), sym("pos"), sym("slen")], [sym("ret"), -1n]],
        [sym("ret"), sym("out")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_bind_addr",
      null,
      sym("i64"),
      [
        sym("let-mv"),
        [[sym("vp"), sym("i64")], [sym("vl"), sym("i64")]],
        [sym("call"), "rt_w2p_env_get", [sym("val->i64"), [sym("data"), "rt_d_w2p_env_bind"]], 16n],
        [sym("$x14"), [sym("or"), [sym("=="), sym("vp"), 0n], [sym("=="), sym("vl"), 0n]], 16777343n],
        [
          sym("$x9"),
          [sym("ip"), [sym("call"), "rt_w2p_parse_ipv4", sym("vp"), sym("vl")]],
          [
            sym("if"),
            [sym("<"), sym("ip"), 0n],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_bind"]]
          ],
          [sym("ret"), sym("ip")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_hmac_sha256_raw",
      [[sym("$x7"), sym("k_ptr"), sym("k_len"), sym("m_ptr"), sym("m_len"), sym("out32")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("tailcall"),
        "rt_hmac_sha256_raw",
        sym("k_ptr"),
        sym("k_len"),
        sym("m_ptr"),
        sym("m_len"),
        sym("out32")
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_mac",
      [[sym("$x7"), sym("lbl8_ptr"), sym("n1_ptr"), sym("n2_ptr"), sym("out32")]],
      sym("i64"),
      [
        sym("let-mv"),
        [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
        [sym("call"), "rt_w2p_cookie_get"],
        [sym("if"), [sym("=="), sym("ck_p"), 0n], [sym("ret"), 0n]],
        [
          sym("let"),
          [[sym("buf"), sym("ptr"), [sym("alloca"), 72n]]],
          [sym("memcpy"), sym("buf"), [sym("i64->ptr"), sym("lbl8_ptr")], 8n],
          [sym("memcpy"), [sym("ptr+"), sym("buf"), 8n], [sym("i64->ptr"), sym("n1_ptr")], 32n],
          [sym("memcpy"), [sym("ptr+"), sym("buf"), 40n], [sym("i64->ptr"), sym("n2_ptr")], 32n],
          [
            sym("call-void"),
            "rt_w2p_hmac_sha256_raw",
            sym("ck_p"),
            sym("ck_l"),
            [sym("ptr->i64"), sym("buf")],
            72n,
            sym("out32")
          ],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_ct_eq",
      [[sym("$x7"), sym("a"), sym("b"), sym("n")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("acc"), 0n, sym("i"), 0n],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("set!"),
            sym("acc"),
            [
              sym("or"),
              sym("acc"),
              [
                sym("xor"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("a")], sym("i")]],
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("b")], sym("i")]]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), [sym("if"), [sym("=="), sym("acc"), 0n], 1n, 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_hs_reg",
      [[sym("fd"), sym("i64")]],
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("slots"),
          [sym("sym-addr"), "rt_hs_slots"],
          sym("v"),
          [sym("+"), sym("fd"), 1n],
          sym("e_bit"),
          [sym("shl"), 1n, 40n]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), 32n],
              [
                sym("let"),
                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3n]]]]],
                [
                  sym("if"),
                  [sym("=="), [sym("load-acq"), sym("i64"), sym("sp"), 0n], 0n],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [sym("cas"), sym("i64"), sym("sp"), 0n, 0n, sym("v")],
                    [sym("if"), sym("ok"), [sym("ret"), 1n]]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [
            sym("$x9"),
            [
              sym("start"),
              [
                sym("and"),
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_hs_next"]], 0n, 1n],
                31n
              ],
              sym("d"),
              0n,
              sym("ev_done"),
              0n
            ],
            [
              sym("while"),
              [sym("<"), sym("d"), 32n],
              [
                sym("let*"),
                [
                  [sym("idx"), sym("i64"), [sym("and"), [sym("+"), sym("start"), sym("d")], 31n]],
                  [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("slots"), [sym("shl"), sym("idx"), 3n]]]],
                  [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("sp"), 0n]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("cur"), 0n], [sym("u<"), sym("cur"), sym("e_bit")]],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [sym("cas"), sym("i64"), sym("sp"), 0n, sym("cur"), [sym("or"), sym("cur"), sym("e_bit")]],
                    [
                      sym("$x11"),
                      sym("ok"),
                      [sym("sys-void"), sym("shutdown"), [sym("-"), sym("cur"), 1n], 2n],
                      [sym("store-rel"), sym("i64"), sym("sp"), 0n, [sym("or"), sym("cur"), [sym("shl"), 1n, 41n]]],
                      [
                        sym("$x9"),
                        [sym("wt"), 0n],
                        [
                          sym("while"),
                          [
                            sym("and"),
                            [sym("<"), sym("wt"), 100000n],
                            [sym("!="), [sym("load-acq"), sym("i64"), sym("sp"), 0n], 0n]
                          ],
                          [sym("sys-void"), sym("sched_yield")],
                          [sym("$x23"), sym("wt"), 1n]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), [sym("load-acq"), sym("i64"), sym("sp"), 0n], 0n],
                        [
                          sym("let-mv"),
                          [[sym("o2"), sym("i64")], [sym("ok2"), sym("b1")]],
                          [sym("cas"), sym("i64"), sym("sp"), 0n, 0n, sym("v")],
                          [sym("if"), sym("ok2"), [sym("ret"), 1n]]
                        ]
                      ],
                      [sym("set!"), sym("ev_done"), 1n],
                      [sym("break")]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("d"), [sym("+"), sym("d"), 1n]]
            ],
            [sym("$x13"), sym("ev_done"), [sym("ret"), 0n]]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel TCP/socket routines (part 2). */
// local
function xaAirRtW2pTcpG2(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_hs_rel",
      [[sym("fd"), sym("i64")]],
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("slots"),
          [sym("sym-addr"), "rt_hs_slots"],
          sym("v"),
          [sym("+"), sym("fd"), 1n],
          sym("e_bit"),
          [sym("shl"), 1n, 40n],
          sym("d_bit"),
          [sym("shl"), 1n, 41n],
          sym("i"),
          0n
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), 32n],
          [
            sym("let*"),
            [
              [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3n]]]],
              [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("sp"), 0n]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), sym("cur"), sym("v")],
                [sym("=="), sym("cur"), [sym("or"), sym("v"), sym("e_bit")]],
                [sym("=="), sym("cur"), [sym("or"), sym("v"), sym("d_bit")]]
              ],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), sym("sp"), 0n]],
                [
                  sym("if"),
                  [sym("=="), sym("cur"), sym("v")],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [sym("cas"), sym("i64"), sym("sp"), 0n, sym("v"), 0n],
                    [sym("if"), sym("ok"), [sym("ret"), 1n]]
                  ]
                ],
                [
                  sym("$x12"),
                  [sym("and"), sym("cur"), sym("e_bit")],
                  [sym("progn"), [sym("sys-void"), sym("sched_yield")], [sym("continue")]]
                ],
                [
                  sym("$x12"),
                  [sym("and"), sym("cur"), sym("d_bit")],
                  [sym("progn"), [sym("store-rel"), sym("i64"), sym("sp"), 0n, 0n], [sym("ret"), 0n]]
                ],
                [sym("ret"), 0n]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_cpend_claim",
      null,
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("tbl"),
          [sym("sym-addr"), "rt_conn_pend"],
          sym("s0"),
          [
            sym("and"),
            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cpend_next"]], 0n, 1n],
            255n
          ],
          sym("idx"),
          [sym("$x13"), sym("s0"), 1n, sym("s0")],
          sym("d"),
          0n
        ],
        [
          sym("while"),
          [sym("<"), sym("d"), 255n],
          [
            sym("let*"),
            [
              [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tbl"), [sym("shl"), sym("idx"), 3n]]]],
              [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("sp"), 0n]]
            ],
            [
              sym("$x13"),
              [sym("$x21"), sym("cur"), 62n, 1n],
              [
                sym("$x8"),
                [
                  sym("ng"),
                  [sym("and"), [sym("+"), [sym("shr"), sym("cur"), 48n], 1n], 8191n],
                  sym("nv"),
                  [sym("$x28"), sym("ng"), 48n, [sym("shl"), 1n, 62n]]
                ],
                [
                  sym("let-mv"),
                  [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                  [sym("cas"), sym("i64"), sym("sp"), 0n, sym("cur"), sym("nv")],
                  [sym("$x14"), sym("ok"), [sym("or"), [sym("shl"), sym("ng"), 8n], sym("idx")]]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1n]],
          [sym("$x15"), [sym(">="), sym("idx"), 256n], sym("idx"), 1n],
          [sym("set!"), sym("d"), [sym("+"), sym("d"), 1n]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_read_exact",
      [[sym("$x7"), sym("fd"), sym("buf"), sym("n")]],
      sym("i64"),
      [
        sym("let"),
        [
          [sym("off"), sym("i64"), 0n],
          [sym("pfd"), sym("ptr"), [sym("alloca"), 8n]],
          [sym("ts"), sym("ptr"), [sym("alloca"), 16n]],
          [
            sym("$x2"),
            sym("apfd"),
            [sym("ptr->i64"), [sym("alloca"), 8n]],
            sym("ats"),
            [sym("ptr->i64"), [sym("alloca"), 16n]]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("off"), sym("n")],
          [
            sym("impl"),
            [sym("static"), [sym("progn")]],
            [
              sym("linux"),
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n],
                  0n
                ],
                [sym("ret"), 0n]
              ],
              [sym("store"), sym("i32"), sym("pfd"), 0n, [sym("trunc"), sym("i32"), sym("fd")]],
              [sym("store"), sym("i16"), sym("pfd"), 4n, [sym("trunc"), sym("i16"), 1n]],
              [sym("store"), sym("i16"), sym("pfd"), 6n, [sym("trunc"), sym("i16"), 0n]],
              [sym("$x3"), sym("ts"), 0n, 0n, 8n, 100000000n],
              [
                sym("let"),
                [
                  [
                    sym("prc"),
                    sym("i64"),
                    [sym("sys"), sym("ppoll"), [sym("ptr->i64"), sym("pfd")], 1n, [sym("ptr->i64"), sym("ts")], 0n, 8n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("prc"), 0n], [sym("=="), sym("prc"), -4n]],
                  [sym("continue")]
                ]
              ]
            ],
            [
              sym("android"),
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n],
                  0n
                ],
                [sym("ret"), 0n]
              ],
              [sym("store"), sym("i32"), sym("pfd"), 0n, [sym("trunc"), sym("i32"), sym("fd")]],
              [sym("store"), sym("i16"), sym("pfd"), 4n, [sym("trunc"), sym("i16"), 1n]],
              [sym("store"), sym("i16"), sym("pfd"), 6n, [sym("trunc"), sym("i16"), 0n]],
              [sym("$x3"), sym("ts"), 0n, 0n, 8n, 100000000n],
              [
                sym("let"),
                [
                  [
                    sym("prc"),
                    sym("i64"),
                    [sym("sys"), sym("ppoll"), [sym("ptr->i64"), sym("pfd")], 1n, [sym("ptr->i64"), sym("ts")], 0n, 8n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("prc"), 0n], [sym("=="), sym("prc"), -4n]],
                  [sym("continue")]
                ]
              ]
            ],
            [
              sym("apple"),
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n],
                  0n
                ],
                [sym("ret"), 0n]
              ],
              [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), sym("apfd")],
                0n,
                [sym("trunc"), sym("i32"), sym("fd")]
              ],
              [sym("store"), sym("i16"), [sym("i64->ptr"), sym("apfd")], 4n, [sym("trunc"), sym("i16"), 1n]],
              [sym("store"), sym("i16"), [sym("i64->ptr"), sym("apfd")], 6n, [sym("trunc"), sym("i16"), 0n]],
              [sym("$x3"), [sym("i64->ptr"), sym("ats")], 0n, 0n, 8n, 100000000n],
              [
                sym("$x9"),
                [sym("prc"), [sym("sys"), sym("ppoll"), sym("apfd"), 1n, sym("ats"), 0n, 8n]],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("prc"), 0n], [sym("=="), sym("prc"), -4n]],
                  [sym("continue")]
                ]
              ]
            ]
          ],
          [
            sym("$x9"),
            [
              sym("rc"),
              [
                sym("sys"),
                sym("read"),
                sym("fd"),
                [sym("+"), sym("buf"), sym("off")],
                [sym("-"), sym("n"), sym("off")]
              ]
            ],
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [sym("if"), [sym("<="), sym("rc"), 0n], [sym("ret"), 0n]],
            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
          ]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_tcp_write_until",
      [[sym("$x7"), sym("fd"), sym("buf"), sym("cnt"), sym("dl_ns")]],
      sym("i64"),
      [
        sym("let"),
        [
          [sym("off"), sym("i64"), 0n],
          [sym("pfd"), sym("ptr"), [sym("alloca"), 8n]],
          [sym("ts"), sym("ptr"), [sym("alloca"), 16n]]
        ],
        [
          sym("while"),
          [sym("<"), sym("off"), sym("cnt")],
          [
            sym("$x9"),
            [
              sym("rc"),
              [
                sym("sys"),
                sym("sendto"),
                sym("fd"),
                [sym("+"), sym("buf"), sym("off")],
                [sym("-"), sym("cnt"), sym("off")],
                16448n,
                0n,
                0n
              ]
            ],
            [
              sym("$x11"),
              [sym(">"), sym("rc"), 0n],
              [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]],
              [sym("continue")]
            ],
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [sym("if"), [sym("!="), sym("rc"), -11n], [sym("ret"), -1n]],
            [
              sym("let"),
              [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
              [
                sym("if"),
                [sym("or"), [sym("<"), sym("now"), 0n], [sym(">="), sym("now"), sym("dl_ns")]],
                [sym("ret"), -1n]
              ],
              [
                sym("let"),
                [[sym("rem"), sym("i64"), [sym("-"), sym("dl_ns"), sym("now")]]],
                [
                  sym("$x3"),
                  sym("ts"),
                  0n,
                  [sym("udiv"), sym("rem"), 1000000000n],
                  8n,
                  [sym("urem"), sym("rem"), 1000000000n]
                ],
                [sym("store"), sym("i32"), sym("pfd"), 0n, [sym("trunc"), sym("i32"), sym("fd")]],
                [sym("store"), sym("i16"), sym("pfd"), 4n, [sym("trunc"), sym("i16"), 4n]],
                [sym("store"), sym("i16"), sym("pfd"), 6n, [sym("trunc"), sym("i16"), 0n]],
                [
                  sym("let"),
                  [
                    [
                      sym("prc"),
                      sym("i64"),
                      [sym("sys"), sym("ppoll"), [sym("ptr->i64"), sym("pfd")], 1n, [sym("ptr->i64"), sym("ts")], 0n, 8n]
                    ]
                  ],
                  [sym("if"), [sym("=="), sym("prc"), -4n], [sym("continue")]],
                  [sym("if"), [sym("<="), sym("prc"), 0n], [sym("ret"), -1n]],
                  [
                    sym("$x9"),
                    [
                      sym("rev"),
                      [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("pfd"), 6n]], 65535n]
                    ],
                    [sym("if"), [sym("!="), [sym("and"), sym("rev"), 56n], 0n], [sym("ret"), -1n]]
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
      "rt_w2p_tcp_lock_until",
      [[sym("$x7"), sym("lock_ptr"), sym("dl_ns")]],
      sym("i64"),
      [
        sym("let"),
        [
          [sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("lock_ptr")]],
          [sym("ts"), sym("ptr"), [sym("alloca"), 16n]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("$x13"),
            [sym("load-acq"), sym("i64"), sym("lp"), 0n],
            [
              sym("let-mv"),
              [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
              [sym("cas"), sym("i64"), sym("lp"), 0n, 0n, 1n],
              [sym("if"), sym("ok"), [sym("ret"), 0n]]
            ]
          ],
          [
            sym("let"),
            [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("now"), 0n], [sym(">="), sym("now"), sym("dl_ns")]],
              [sym("ret"), -1n]
            ],
            [sym("$x3"), sym("ts"), 0n, 0n, 8n, 100000n],
            [sym("sys-void"), sym("nanosleep"), [sym("ptr->i64"), sym("ts")], 0n]
          ]
        ],
        [sym("ret"), -1n]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel TCP/socket routines (part 3). */
// local
function xaAirRtW2pTcpG3(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_nsec_server_hs",
      [[sym("fd"), sym("i64")]],
      sym("i64"),
      [
        sym("let"),
        [[sym("tv"), sym("ptr"), [sym("alloca"), 16n]]],
        [sym("$x3"), sym("tv"), 0n, 5n, 8n, 0n],
        [
          sym("if"),
          [
            sym("<"),
            [sym("sys"), sym("setsockopt"), sym("fd"), 1n, 20n, [sym("ptr->i64"), sym("tv")], 16n],
            0n
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("let-mv"),
          [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
          [sym("call"), "rt_w2p_cookie_get"],
          [sym("if"), [sym("=="), sym("ck_p"), 0n], [sym("ret"), 0n]]
        ],
        [
          sym("let*"),
          [
            [sym("sbuf"), sym("ptr"), [sym("alloca"), 40n]],
            [sym("ns_p"), sym("i64"), [sym("+"), [sym("ptr->i64"), sym("sbuf")], 8n]],
            [sym("cbuf"), sym("ptr"), [sym("alloca"), 64n]],
            [
              sym("$x2"),
              sym("nc_p"),
              [sym("ptr->i64"), sym("cbuf")],
              sym("cmac_p"),
              [sym("+"), sym("nc_p"), 32n],
              sym("exp_p"),
              [sym("ptr->i64"), [sym("alloca"), 32n]],
              sym("smac_p"),
              [sym("ptr->i64"), [sym("alloca"), 32n]]
            ]
          ],
          [
            sym("memcpy"),
            sym("sbuf"),
            [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_magic"]]],
            8n
          ],
          [
            sym("if"),
            [sym("!="), [sym("sys"), sym("getrandom"), sym("ns_p"), 32n, 0n], 32n],
            [sym("ret"), 0n]
          ],
          [
            sym("$x9"),
            [sym("wn1"), [sym("call"), "rt_w1s_now_ns"]],
            [sym("if"), [sym("<"), sym("wn1"), 0n], [sym("ret"), 0n]],
            [
              sym("if"),
              [
                sym("<"),
                [
                  sym("call"),
                  "rt_w2p_tcp_write_until",
                  sym("fd"),
                  [sym("ptr->i64"), sym("sbuf")],
                  40n,
                  [sym("+"), sym("wn1"), 5000000000n]
                ],
                0n
              ],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("$x9"),
            [sym("rrc"), -4n],
            [
              sym("while"),
              [sym("=="), sym("rrc"), -4n],
              [sym("set!"), sym("rrc"), [sym("sys"), sym("recvfrom"), sym("fd"), sym("nc_p"), 64n, 256n, 0n, 0n]]
            ],
            [sym("if"), [sym("!="), sym("rrc"), 64n], [sym("ret"), 0n]]
          ],
          [
            sym("$x13"),
            [
              sym("call"),
              "rt_w2p_mac",
              [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_lbl_c"]],
              sym("ns_p"),
              sym("nc_p"),
              sym("exp_p")
            ],
            [sym("ret"), 0n]
          ],
          [sym("$x13"), [sym("call"), "rt_w2p_ct_eq", sym("exp_p"), sym("cmac_p"), 32n], [sym("ret"), 0n]],
          [
            sym("$x13"),
            [
              sym("call"),
              "rt_w2p_mac",
              [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_lbl_s"]],
              sym("nc_p"),
              sym("ns_p"),
              sym("smac_p")
            ],
            [sym("ret"), 0n]
          ],
          [sym("$x13"), [sym("call"), "rt_w2p_hs_rel", sym("fd")], [sym("ret"), 0n]],
          [
            sym("let*"),
            [
              [sym("cnt_p"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_tcp_conn_cnt"]]],
              [sym("prev"), sym("i64"), [sym("xadd"), sym("i64"), sym("cnt_p"), 0n, 1n]]
            ],
            [
              sym("$x11"),
              [sym("u>="), sym("prev"), 128n],
              [sym("xadd"), sym("i64"), sym("cnt_p"), 0n, -1n],
              [
                sym("$x9"),
                [sym("wn_c"), [sym("call"), "rt_w1s_now_ns"]],
                [
                  sym("if"),
                  [sym(">="), sym("wn_c"), 0n],
                  [
                    sym("call"),
                    "rt_w2p_tcp_write_until",
                    sym("fd"),
                    [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_magic"]],
                    8n,
                    [sym("+"), sym("wn_c"), 5000000000n]
                  ]
                ]
              ],
              [sym("ret"), 0n]
            ],
            [
              sym("$x9"),
              [sym("wn2"), [sym("call"), "rt_w1s_now_ns"]],
              [
                sym("$x11"),
                [
                  sym("or"),
                  [sym("<"), sym("wn2"), 0n],
                  [
                    sym("<"),
                    [
                      sym("call"),
                      "rt_w2p_tcp_write_until",
                      sym("fd"),
                      sym("smac_p"),
                      32n,
                      [sym("+"), sym("wn2"), 5000000000n]
                    ],
                    0n
                  ]
                ],
                [sym("xadd"), sym("i64"), sym("cnt_p"), 0n, -1n],
                [sym("ret"), 0n]
              ]
            ],
            [sym("$x3"), sym("tv"), 0n, 30n, 8n, 0n],
            [
              sym("$x11"),
              [
                sym("<"),
                [sym("sys"), sym("setsockopt"), sym("fd"), 1n, 20n, [sym("ptr->i64"), sym("tv")], 16n],
                0n
              ],
              [sym("xadd"), sym("i64"), sym("cnt_p"), 0n, -1n],
              [sym("ret"), 0n]
            ],
            [sym("ret"), 1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_nsec_client_hs",
      [[sym("fd"), sym("i64")]],
      sym("i64"),
      [
        sym("let"),
        [[sym("tv"), sym("ptr"), [sym("alloca"), 16n]]],
        [sym("$x3"), sym("tv"), 0n, 5n, 8n, 0n],
        [
          sym("if"),
          [
            sym("<"),
            [sym("sys"), sym("setsockopt"), sym("fd"), 1n, 20n, [sym("ptr->i64"), sym("tv")], 16n],
            0n
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("let-mv"),
          [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
          [sym("call"), "rt_w2p_cookie_get"],
          [sym("if"), [sym("=="), sym("ck_p"), 0n], [sym("ret"), 0n]]
        ],
        [
          sym("let*"),
          [
            [sym("sbuf"), sym("ptr"), [sym("alloca"), 40n]],
            [sym("ns_p"), sym("i64"), [sym("+"), [sym("ptr->i64"), sym("sbuf")], 8n]],
            [sym("cbuf"), sym("ptr"), [sym("alloca"), 64n]],
            [
              sym("$x2"),
              sym("nc_p"),
              [sym("ptr->i64"), sym("cbuf")],
              sym("cmac_p"),
              [sym("+"), sym("nc_p"), 32n],
              sym("smac_rx"),
              [sym("ptr->i64"), [sym("alloca"), 32n]],
              sym("smac_exp"),
              [sym("ptr->i64"), [sym("alloca"), 32n]]
            ]
          ],
          [
            sym("$x9"),
            [sym("r1"), -4n],
            [
              sym("while"),
              [sym("=="), sym("r1"), -4n],
              [
                sym("set!"),
                sym("r1"),
                [sym("sys"), sym("recvfrom"), sym("fd"), [sym("ptr->i64"), sym("sbuf")], 40n, 256n, 0n, 0n]
              ]
            ],
            [
              sym("$x11"),
              [sym("!="), sym("r1"), 40n],
              [sym("$x13"), sym("r1"), [sym("ret"), 2n]],
              [sym("if"), [sym(">"), sym("r1"), 0n], [sym("ret"), 4n]],
              [sym("if"), [sym("=="), sym("r1"), -11n], [sym("ret"), 3n]],
              [sym("ret"), 5n]
            ]
          ],
          [
            sym("$x14"),
            [
              sym("!="),
              [sym("load"), sym("i64"), sym("sbuf"), 0n],
              [sym("$x6"), [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_magic"]], 0n]
            ],
            0n
          ],
          [
            sym("if"),
            [sym("!="), [sym("sys"), sym("getrandom"), sym("nc_p"), 32n, 0n], 32n],
            [sym("ret"), 0n]
          ],
          [
            sym("$x13"),
            [
              sym("call"),
              "rt_w2p_mac",
              [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_lbl_c"]],
              sym("ns_p"),
              sym("nc_p"),
              sym("cmac_p")
            ],
            [sym("ret"), 0n]
          ],
          [
            sym("$x9"),
            [sym("wn3"), [sym("call"), "rt_w1s_now_ns"]],
            [sym("if"), [sym("<"), sym("wn3"), 0n], [sym("ret"), 0n]],
            [
              sym("if"),
              [
                sym("<"),
                [
                  sym("call"),
                  "rt_w2p_tcp_write_until",
                  sym("fd"),
                  sym("nc_p"),
                  64n,
                  [sym("+"), sym("wn3"), 5000000000n]
                ],
                0n
              ],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("$x9"),
            [sym("r2"), -4n],
            [
              sym("while"),
              [sym("=="), sym("r2"), -4n],
              [
                sym("set!"),
                sym("r2"),
                [sym("sys"), sym("recvfrom"), sym("fd"), sym("smac_rx"), 32n, 256n, 0n, 0n]
              ]
            ],
            [sym("$x14"), [sym("!="), sym("r2"), 32n], [sym("if"), [sym(">"), sym("r2"), 0n], 2n, 0n]]
          ],
          [
            sym("$x13"),
            [
              sym("call"),
              "rt_w2p_mac",
              [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_lbl_s"]],
              sym("nc_p"),
              sym("ns_p"),
              sym("smac_exp")
            ],
            [sym("ret"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_w2p_ct_eq", sym("smac_exp"), sym("smac_rx"), 32n], 0n],
            [sym("ret"), 0n]
          ],
          [sym("$x3"), sym("tv"), 0n, 0n, 8n, 0n],
          [
            sym("if"),
            [
              sym("<"),
              [sym("sys"), sym("setsockopt"), sym("fd"), 1n, 20n, [sym("ptr->i64"), sym("tv")], 16n],
              0n
            ],
            [sym("ret"), 0n]
          ],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_peer_lookup",
      [[sym("nid"), sym("i64")]],
      sym("i64"),
      [
        sym("let*"),
        [
          [
            sym("$x2"),
            sym("plk"),
            [sym("sym-addr"), "rt_peer_lock"],
            sym("bkt"),
            [sym("and"), sym("nid"), 255n]
          ],
          [sym("bkts"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_peer_buckets"]]]
        ],
        [sym("call-void"), "rt_spin_lock", sym("plk")],
        [
          sym("$x9"),
          [sym("cur"), [sym("loadx"), sym("i64"), sym("bkts"), sym("bkt"), 8n, 0n]],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("$x11"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], sym("nid")],
              [sym("call-void"), "rt_spin_unlock", sym("plk")],
              [sym("ret"), sym("cur")]
            ],
            [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("plk")],
          [sym("ret"), 0n]
        ]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel TCP/socket routines (part 4). */
// local
function xaAirRtW2pTcpG4(): unknown {
  return [[sym("routine"), "rt_w2p_validate_wire", [[sym("$x7"), sym("cur"), sym("end"), sym("depth"), sym("sym_bgt_ptr")]], sym("i64"), [
    sym("if"),
    [sym("or"), [sym(">="), sym("depth"), 256n], [sym("u>="), sym("cur"), sym("end")]],
    [sym("ret"), 0n]
  ], [
    sym("let*"),
    [
      [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("sym_bgt_ptr")]],
      [sym("nb"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), sym("bp"), 8n], 1n]]
    ],
    [sym("if"), [sym("<"), sym("nb"), 0n], [sym("ret"), 0n]],
    [sym("store"), sym("i64"), sym("bp"), 8n, sym("nb")]
  ], [
    sym("$x9"),
    [sym("op"), [sym("$x5"), [sym("i64->ptr"), sym("cur")], 0n]],
    [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 1n]],
    [
      sym("$x11"),
      [sym("=="), sym("op"), 1n],
      [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")], [sym("ret"), 0n]],
      [
        sym("$x9"),
        [sym("xv"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
        [sym("if"), [sym("!="), [sym("sar"), [sym("shl"), sym("xv"), 3n], 3n], sym("xv")], [sym("ret"), 0n]],
        [sym("ret"), [sym("+"), sym("cur"), 8n]]
      ]
    ],
    [sym("if"), [sym("=="), sym("op"), 0n], [sym("ret"), sym("cur")]],
    [
      sym("if"),
      [sym("=="), sym("op"), 5n],
      [
        sym("let"),
        [
          [sym("c"), sym("i64"), sym("cur")],
          [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("sym_bgt_ptr")]],
          [sym("d1"), sym("i64"), [sym("+"), sym("depth"), 1n]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("handled"), sym("i64"), 0n]],
            [
              sym("if"),
              [sym("and"), [sym("<"), sym("d1"), 256n], [sym("u<"), sym("c"), sym("end")]],
              [
                sym("$x9"),
                [sym("eop"), [sym("$x5"), [sym("i64->ptr"), sym("c")], 0n]],
                [
                  sym("$x13"),
                  sym("eop"),
                  [
                    sym("$x9"),
                    [sym("nb1"), [sym("-"), [sym("load"), sym("i64"), sym("bp"), 8n], 1n]],
                    [sym("if"), [sym("<"), sym("nb1"), 0n], [sym("ret"), 0n]],
                    [sym("store"), sym("i64"), sym("bp"), 8n, sym("nb1")],
                    [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]],
                    [sym("set!"), sym("handled"), 1n]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("eop"), 1n], [sym("u<="), [sym("+"), sym("c"), 9n], sym("end")]],
                    [
                      sym("$x9"),
                      [
                        sym("nb1"),
                        [sym("-"), [sym("load"), sym("i64"), sym("bp"), 8n], 1n],
                        sym("xv"),
                        [sym("$x6"), sym("c"), 1n]
                      ],
                      [
                        sym("if"),
                        [
                          sym("or"),
                          [sym("<"), sym("nb1"), 0n],
                          [sym("!="), [sym("sar"), [sym("shl"), sym("xv"), 3n], 3n], sym("xv")]
                        ],
                        [sym("ret"), 0n]
                      ],
                      [sym("store"), sym("i64"), sym("bp"), 8n, sym("nb1")],
                      [sym("$x23"), sym("c"), 9n],
                      [sym("set!"), sym("handled"), 1n]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("$x15"),
              [sym("=="), sym("handled"), 0n],
              sym("c"),
              [sym("call"), "rt_w2p_validate_wire", sym("c"), sym("end"), sym("d1"), sym("sym_bgt_ptr")]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("c"), 0n], [sym("u>="), sym("c"), sym("end")]],
            [sym("ret"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), [sym("$x5"), [sym("i64->ptr"), sym("c")], 0n], 5n],
            [
              sym("$x9"),
              [sym("nb2"), [sym("-"), [sym("load"), sym("i64"), sym("bp"), 8n], 1n]],
              [sym("if"), [sym("<"), sym("nb2"), 0n], [sym("ret"), 0n]],
              [sym("store"), sym("i64"), sym("bp"), 8n, sym("nb2")],
              [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("<"), sym("d1"), 256n],
                [sym("=="), [sym("$x5"), [sym("i64->ptr"), sym("c")], 0n], 0n]
              ],
              [
                sym("$x9"),
                [sym("nb3"), [sym("-"), [sym("load"), sym("i64"), sym("bp"), 8n], 1n]],
                [sym("if"), [sym("<"), sym("nb3"), 0n], [sym("ret"), 0n]],
                [sym("store"), sym("i64"), sym("bp"), 8n, sym("nb3")],
                [sym("ret"), [sym("+"), sym("c"), 1n]]
              ],
              [
                sym("ret"),
                [sym("call"), "rt_w2p_validate_wire", sym("c"), sym("end"), sym("d1"), sym("sym_bgt_ptr")]
              ]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("$x11"),
      [sym("or"), [sym("=="), sym("op"), 3n], [sym("=="), sym("op"), 22n]],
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
      [sym("=="), sym("op"), 4n],
      [
        sym("$x9"),
        [sym("bgt"), [sym("$x6"), sym("sym_bgt_ptr"), 0n]],
        [sym("if"), [sym("<="), sym("bgt"), 0n], [sym("ret"), 0n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sym_bgt_ptr")], 0n, [sym("-"), sym("bgt"), 1n]]
      ],
      [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")], [sym("ret"), 0n]],
      [
        sym("$x9"),
        [sym("n"), [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0n], sym("p0"), [sym("+"), sym("cur"), 4n]],
        [
          sym("if"),
          [sym("or"), [sym("u>"), sym("n"), 4096n], [sym("u>"), sym("n"), [sym("-"), sym("end"), sym("p0")]]],
          [sym("ret"), 0n]
        ],
        [sym("ret"), [sym("+"), sym("p0"), sym("n")]]
      ]
    ],
    [
      sym("$x11"),
      [sym("or"), [sym("=="), sym("op"), 6n], [sym("=="), sym("op"), 7n]],
      [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")], [sym("ret"), 0n]],
      [
        sym("$x8"),
        [
          sym("cnt0"),
          [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0n],
          sym("p0"),
          [sym("+"), sym("cur"), 4n],
          sym("rem"),
          [sym("-"), sym("end"), sym("p0")]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 7n],
          [
            sym("$x9"),
            [sym("mb"), [sym("-"), [sym("$x6"), sym("sym_bgt_ptr"), 16n], sym("cnt0")]],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("mb"), 0n], [sym("u>"), sym("cnt0"), [sym("shr"), sym("rem"), 1n]]],
              [sym("ret"), 0n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sym_bgt_ptr")], 16n, sym("mb")],
            [sym("set!"), sym("cnt0"), [sym("shl"), sym("cnt0"), 1n]]
          ],
          [
            sym("$x14"),
            [
              sym("or"),
              [sym("u>"), sym("cnt0"), sym("rem")],
              [sym("u>"), sym("cnt0"), [sym("$x6"), sym("sym_bgt_ptr"), 8n]]
            ],
            0n
          ]
        ],
        [
          sym("$x9"),
          [sym("c"), sym("p0"), sym("i"), 0n],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("cnt0")],
            [
              sym("set!"),
              sym("c"),
              [
                sym("call"),
                "rt_w2p_validate_wire",
                sym("c"),
                sym("end"),
                [sym("+"), sym("depth"), 1n],
                sym("sym_bgt_ptr")
              ]
            ],
            [sym("if"), [sym("=="), sym("c"), 0n], [sym("ret"), 0n]],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("ret"), sym("c")]
        ]
      ]
    ],
    [
      sym("$x14"),
      [sym("or"), [sym("=="), sym("op"), 8n], [sym("=="), sym("op"), 11n]],
      [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")], 0n, [sym("+"), sym("cur"), 8n]]
    ],
    [
      sym("$x11"),
      [sym("=="), sym("op"), 2n],
      [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 12n], sym("end")], [sym("ret"), 0n]],
      [
        sym("$x8"),
        [
          sym("sg"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n],
          sym("nl"),
          [sym("$x29"), [sym("i64->ptr"), sym("cur")], 8n],
          sym("p0"),
          [sym("+"), sym("cur"), 12n],
          sym("lb"),
          [sym("shl"), sym("nl"), 2n]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("and"), [sym("!="), sym("sg"), 1n], [sym("!="), sym("sg"), -1n]],
            [sym("=="), sym("nl"), 0n],
            [sym("u>"), sym("nl"), 65536n],
            [sym("u>"), sym("lb"), [sym("-"), sym("end"), sym("p0")]]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("$x13"),
          [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("p0")], [sym("-"), sym("nl"), 1n], 4n, 0n],
          [sym("ret"), 0n]
        ],
        [sym("ret"), [sym("+"), sym("p0"), sym("lb")]]
      ]
    ],
    [
      sym("$x11"),
      [
        sym("or"),
        [sym("=="), sym("op"), 12n],
        [sym("=="), sym("op"), 21n],
        [sym("=="), sym("op"), 15n],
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
          sym("maxc"),
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("op"), 12n], [sym("=="), sym("op"), 21n]],
            33554430n,
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("op"), 16n], [sym("=="), sym("op"), 17n]],
              134217724n,
              [sym("if"), [sym("=="), sym("op"), 15n], 67108864n, 268435456n]
            ]
          ],
          sym("db"),
          [sym("*"), sym("cnt"), sym("eb")]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("u>"), sym("cnt"), sym("maxc")],
            [sym("u>"), sym("db"), [sym("-"), sym("end"), sym("p0")]]
          ],
          [sym("ret"), 0n]
        ],
        [sym("ret"), [sym("+"), sym("p0"), sym("db")]]
      ]
    ],
    [
      sym("$x11"),
      [sym("or"), [sym("=="), sym("op"), 13n], [sym("=="), sym("op"), 14n]],
      [sym("if"), [sym("u>="), [sym("+"), sym("cur"), 4n], sym("end")], [sym("ret"), 0n]],
      [
        sym("$x9"),
        [
          sym("nf"),
          [sym("$x29"), [sym("i64->ptr"), sym("cur")], 0n],
          sym("top"),
          [sym("$x5"), [sym("i64->ptr"), [sym("+"), sym("cur"), 4n]], 0n]
        ],
        [
          sym("if"),
          [sym("or"), [sym("u>"), sym("nf"), 33554432n], [sym("!="), sym("top"), 4n]],
          [sym("ret"), 0n]
        ],
        [
          sym("$x9"),
          [
            sym("c"),
            [
              sym("call"),
              "rt_w2p_validate_wire",
              [sym("+"), sym("cur"), 4n],
              sym("end"),
              [sym("+"), sym("depth"), 1n],
              sym("sym_bgt_ptr")
            ],
            sym("db"),
            [sym("shl"), sym("nf"), 3n]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("c"), 0n], [sym("u>"), sym("db"), [sym("-"), sym("end"), sym("c")]]],
            [sym("ret"), 0n]
          ],
          [sym("ret"), [sym("+"), sym("c"), sym("db")]]
        ]
      ]
    ],
    [sym("ret"), 0n]
  ]]];
}

/** Compact Wave 2 parallel TCP/socket routines (part 5). */
// local
function xaAirRtW2pTcpG5(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_tcl_reserve",
      [[sym("$x7"), sym("fd"), sym("tok"), sym("plen")]],
      sym("i64"),
      [
        sym("let*"),
        [
          [
            sym("$x2"),
            sym("raw_ab"),
            [sym("and"), [sym("+"), sym("plen"), 4119n], -4096n],
            sym("nsz"),
            [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n],
            sym("ab"),
            [sym("if"), [sym("<="), sym("raw_ab"), sym("nsz")], sym("nsz"), sym("raw_ab")],
            sym("idx"),
            [sym("and"), sym("tok"), 255n],
            sym("gen"),
            [sym("shr"), sym("tok"), 8n]
          ],
          [
            sym("cslot"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_conn_pend"], [sym("shl"), sym("idx"), 3n]]]
          ],
          [sym("gptr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_remote_pend"]]],
          [sym("$x2"), sym("bms"), 1n, sym("waited"), 0n, sym("t0"), [sym("call"), "rt_w1s_now_ns"]],
          [sym("pfd"), sym("ptr"), [sym("alloca"), 8n]],
          [sym("ts"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("avail"), sym("ptr"), [sym("alloca"), 8n]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("$x9"),
            [sym("c_ok"), 0n, sym("after_c"), 0n],
            [
              sym("$x13"),
              sym("idx"),
              [sym("set!"), sym("c_ok"), 1n],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [
                  sym("$x8"),
                  [
                    sym("cur"),
                    [sym("load-acq"), sym("i64"), sym("cslot"), 0n],
                    sym("cgen"),
                    [sym("and"), [sym("shr"), sym("cur"), 48n], 8191n],
                    sym("cnt"),
                    [sym("and"), sym("cur"), 1099511627775n]
                  ],
                  [sym("$x11"), [sym("!="), sym("cgen"), sym("gen")], [sym("set!"), sym("c_ok"), 1n], [sym("break")]],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("cnt"), 0n], [sym("u>"), [sym("+"), sym("cnt"), sym("ab")], 16777216n]],
                    [sym("break")]
                  ],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [sym("cas"), sym("i64"), sym("cslot"), 0n, sym("cur"), [sym("+"), sym("cur"), sym("ab")]],
                    [
                      sym("$x11"),
                      sym("ok"),
                      [sym("$x10"), sym("c_ok"), 1n, sym("after_c"), [sym("+"), sym("cnt"), sym("ab")]],
                      [sym("break")]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("$x12"),
              sym("c_ok"),
              [
                sym("$x8"),
                [
                  sym("gp"),
                  [sym("xadd"), sym("i64"), sym("gptr"), 0n, sym("ab")],
                  sym("gtot"),
                  [sym("+"), sym("gp"), sym("ab")],
                  sym("cap"),
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("idx"), 0n], [sym("u<="), sym("after_c"), 262144n]],
                    301989888n,
                    268435456n
                  ]
                ],
                [sym("if"), [sym("u<="), sym("gtot"), sym("cap")], [sym("ret"), 1n]],
                [sym("xadd"), sym("i64"), sym("gptr"), 0n, [sym("-"), 0n, sym("ab")]],
                [
                  sym("$x12"),
                  sym("idx"),
                  [
                    sym("while"),
                    [sym("=="), 1n, 1n],
                    [
                      sym("$x8"),
                      [
                        sym("cur"),
                        [sym("load-acq"), sym("i64"), sym("cslot"), 0n],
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
                        [sym("cas"), sym("i64"), sym("cslot"), 0n, sym("cur"), [sym("-"), sym("cur"), sym("ab")]],
                        [sym("if"), sym("ok"), [sym("break")]]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("let"),
              [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
              [
                sym("if"),
                [sym("and"), [sym(">="), sym("t0"), 0n], [sym(">="), sym("now"), 0n]],
                [sym("if"), [sym(">="), [sym("-"), sym("now"), sym("t0")], 30000000000n], [sym("ret"), 0n]],
                [sym("if"), [sym(">="), sym("waited"), 30000n], [sym("ret"), 0n]]
              ]
            ],
            [sym("store"), sym("i32"), sym("pfd"), 0n, [sym("trunc"), sym("i32"), sym("fd")]],
            [
              sym("impl"),
              [sym("apple"), [sym("store"), sym("i16"), sym("pfd"), 4n, [sym("trunc"), sym("i16"), 0n]]],
              [sym("portable"), [sym("store"), sym("i16"), sym("pfd"), 4n, [sym("trunc"), sym("i16"), 8192n]]]
            ],
            [sym("store"), sym("i16"), sym("pfd"), 6n, [sym("trunc"), sym("i16"), 0n]],
            [sym("$x3"), sym("ts"), 0n, 0n, 8n, [sym("*"), sym("bms"), 1000000n]],
            [
              sym("let"),
              [
                [
                  sym("prc"),
                  sym("i64"),
                  [sym("sys"), sym("ppoll"), [sym("ptr->i64"), sym("pfd")], 1n, [sym("ptr->i64"), sym("ts")], 0n, 8n]
                ]
              ],
              [sym("if"), [sym("=="), sym("prc"), -4n], [sym("continue")]],
              [sym("if"), [sym("<"), sym("prc"), 0n], [sym("ret"), 0n]],
              [
                sym("if"),
                [sym(">"), sym("prc"), 0n],
                [
                  sym("$x9"),
                  [
                    sym("rev"),
                    [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("pfd"), 6n]], 65535n]
                  ],
                  [sym("if"), [sym("!="), [sym("and"), sym("rev"), 56n], 0n], [sym("ret"), 0n]],
                  [
                    sym("$x12"),
                    [sym("and"), sym("rev"), 8192n],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), sym("avail"), 0n, 0n],
                      [
                        sym("$x9"),
                        [sym("irc"), [sym("sys"), sym("ioctl"), sym("fd"), 21531n, [sym("ptr->i64"), sym("avail")]]],
                        [
                          sym("$x14"),
                          [sym("and"), [sym(">="), sym("irc"), 0n], [sym("u<"), [sym("$x29"), sym("avail"), 0n], sym("plen")]],
                          0n
                        ]
                      ],
                      [sym("$x3"), sym("ts"), 0n, 0n, 8n, [sym("*"), sym("bms"), 1000000n]],
                      [sym("sys-void"), sym("nanosleep"), [sym("ptr->i64"), sym("ts")], 0n]
                    ]
                  ]
                ]
              ]
            ],
            [sym("$x23"), sym("waited"), sym("bms")],
            [sym("set!"), sym("bms"), [sym("shl"), sym("bms"), 1n]],
            [sym("$x15"), [sym(">"), sym("bms"), 50n], sym("bms"), 50n]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel TCP/socket routines (part 6). */
// local
function xaAirRtW2pTcpG6(): unknown {
  return [[sym("routine"), "rt_w2p_tcp_conn_loop", [[sym("fd"), sym("i64")]], sym("->"), null, [sym("attrs"), sym("noguard")], [
    sym("$x9"),
    [
      sym("cnt_a_i"),
      [sym("sym-addr"), "rt_tcp_conn_cnt"],
      sym("hs_ok"),
      0n,
      sym("tok"),
      0n,
      sym("claimed"),
      0n
    ],
    [
      sym("if"),
      [sym("u<"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cnt_a_i")], 0n], 128n],
      [sym("set!"), sym("hs_ok"), [sym("call"), "rt_w2p_nsec_server_hs", sym("fd")]]
    ],
    [
      sym("if"),
      [sym("!="), sym("hs_ok"), 1n],
      [sym("call"), "rt_w2p_hs_rel", sym("fd")],
      [
        sym("progn"),
        [sym("$x10"), sym("tok"), [sym("call"), "rt_w2p_cpend_claim"], sym("claimed"), 1n],
        [
          sym("$x9"),
          [
            sym("hdr_i"),
            [sym("ptr->i64"), [sym("alloca"), 16n]],
            sym("bgt_i"),
            [sym("ptr->i64"), [sym("alloca"), 24n]]
          ],
          [
            sym("while"),
            [sym("=="), 1n, 1n],
            [sym("$x13"), [sym("call"), "rt_w2p_read_exact", sym("fd"), sym("hdr_i"), 12n], [sym("break")]],
            [
              sym("let*"),
              [
                [sym("hp"), sym("ptr"), [sym("i64->ptr"), sym("hdr_i")]],
                [
                  sym("$x2"),
                  sym("plen"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("hp"), 0n]],
                  sym("dst_pid"),
                  [sym("load"), sym("i64"), sym("hp"), 4n]
                ]
              ],
              [sym("if"), [sym("u>"), sym("plen"), 16777216n], [sym("break")]],
              [
                sym("if"),
                [sym("=="), [sym("call"), "rt_w2p_tcl_reserve", sym("fd"), sym("tok"), sym("plen")], 0n],
                [sym("break")]
              ],
              [
                sym("let"),
                [[sym("msg"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", sym("plen")]]],
                [
                  sym("if"),
                  [sym("=="), sym("msg"), 0n],
                  [
                    sym("let*"),
                    [
                      [sym("raw_ab"), sym("i64"), [sym("and"), [sym("+"), sym("plen"), 4119n], -4096n]],
                      [sym("nsz"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]],
                      [
                        sym("ab"),
                        sym("i64"),
                        [sym("if"), [sym("<="), sym("raw_ab"), sym("nsz")], sym("nsz"), sym("raw_ab")]
                      ],
                      [sym("cidx"), sym("i64"), [sym("and"), sym("tok"), 255n]],
                      [sym("cgen0"), sym("i64"), [sym("shr"), sym("tok"), 8n]]
                    ],
                    [
                      sym("xadd"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("sym-addr"), "rt_remote_pend"]],
                      0n,
                      [sym("-"), 0n, sym("ab")]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("cidx"), 0n],
                      [
                        sym("let"),
                        [
                          [
                            sym("csp"),
                            sym("ptr"),
                            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_conn_pend"], [sym("shl"), sym("cidx"), 3n]]]
                          ]
                        ],
                        [
                          sym("while"),
                          [sym("=="), 1n, 1n],
                          [
                            sym("let*"),
                            [
                              [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("csp"), 0n]],
                              [sym("cg"), sym("i64"), [sym("and"), [sym("shr"), sym("cur"), 48n], 8191n]],
                              [sym("cnt"), sym("i64"), [sym("and"), sym("cur"), 1099511627775n]]
                            ],
                            [
                              sym("if"),
                              [sym("or"), [sym("!="), sym("cg"), sym("cgen0")], [sym("u<"), sym("cnt"), sym("ab")]],
                              [sym("break")]
                            ],
                            [
                              sym("let-mv"),
                              [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                              [sym("cas"), sym("i64"), sym("csp"), 0n, sym("cur"), [sym("-"), sym("cur"), sym("ab")]],
                              [sym("if"), sym("ok"), [sym("break")]]
                            ]
                          ]
                        ]
                      ]
                    ],
                    [sym("break")]
                  ]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("msg")],
                  16n,
                  [
                    sym("or"),
                    [sym("shl"), 1n, 62n],
                    [sym("shl"), 1n, 61n],
                    [sym("shl"), sym("tok"), 32n],
                    sym("plen")
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym(">"), sym("plen"), 0n],
                    [
                      sym("=="),
                      [sym("call"), "rt_w2p_read_exact", sym("fd"), [sym("+"), sym("msg"), 24n], sym("plen")],
                      0n
                    ]
                  ],
                  [sym("progn"), [sym("call-void"), "rt_w2p_msg_free", sym("msg")], [sym("break")]]
                ],
                [sym("$x3"), [sym("i64->ptr"), sym("bgt_i")], 0n, 1024n, 8n, 262144n, 16n, 65536n],
                [
                  sym("let"),
                  [
                    [
                      sym("vend"),
                      sym("i64"),
                      [
                        sym("call"),
                        "rt_w2p_validate_wire",
                        [sym("+"), sym("msg"), 24n],
                        [sym("+"), [sym("+"), sym("msg"), 24n], sym("plen")],
                        0n,
                        sym("bgt_i")
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("vend"), [sym("+"), [sym("+"), sym("msg"), 24n], sym("plen")]],
                    [sym("progn"), [sym("call-void"), "rt_w2p_msg_free", sym("msg")], [sym("break")]]
                  ]
                ],
                [
                  sym("$x9"),
                  [
                    sym("dst_node"),
                    [sym("shr"), sym("dst_pid"), 32n],
                    sym("dst_local"),
                    [sym("and"), sym("dst_pid"), 4294967295n],
                    sym("my_node"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("dst_node"), sym("my_node")],
                    [
                      sym("let"),
                      [[sym("act"), sym("i64"), [sym("call"), "rt_w2p_actor_lookup", sym("dst_local")]]],
                      [
                        sym("if"),
                        [
                          sym("or"),
                          [sym("=="), sym("act"), 0n],
                          [sym("=="), [sym("call"), "rt_w2p_actor_send_if_alive", sym("act"), sym("msg")], 0n]
                        ],
                        [sym("call-void"), "rt_w2p_msg_free", sym("msg")]
                      ]
                    ],
                    [sym("call-void"), "rt_w2p_msg_free", sym("msg")]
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
      [sym("and"), [sym("!="), sym("claimed"), 0n], [sym("!="), [sym("and"), sym("tok"), 255n], 0n]],
      [
        sym("let*"),
        [
          [sym("idx"), sym("i64"), [sym("and"), sym("tok"), 255n]],
          [
            sym("sp"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_conn_pend"], [sym("shl"), sym("idx"), 3n]]]
          ]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("sp"), 0n]]],
            [
              sym("let-mv"),
              [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
              [
                sym("cas"),
                sym("i64"),
                sym("sp"),
                0n,
                sym("cur"),
                [sym("and"), sym("cur"), [sym("xor"), -1n, [sym("shl"), 1n, 62n]]]
              ],
              [sym("if"), sym("ok"), [sym("break")]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("hs_ok"), 1n],
      [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cnt_a_i")], 0n, -1n]
    ],
    [sym("sys-void"), sym("close"), sym("fd")],
    [
      sym("$x8"),
      [
        sym("tc"),
        [sym("tc-load"), sym("base")],
        sym("sb"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584n],
        sym("ssz"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592n],
        sym("tid"),
        [sym("call"), "rt_pal_thread_handle"]
      ],
      [sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
    ]
  ]]];
}

/** Compact Wave 2 parallel TCP/socket routines (part 7). */
// local
function xaAirRtW2pTcpG7(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_tcp_accept_loop",
      [[sym("lfd"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [
          sym("one_i"),
          [sym("ptr->i64"), [sym("alloca"), 4n]],
          sym("ts_i"),
          [sym("ptr->i64"), [sym("alloca"), 16n]],
          sym("pfd"),
          [sym("ptr->i64"), [sym("alloca"), 8n]],
          sym("pts"),
          [sym("ptr->i64"), [sym("alloca"), 16n]]
        ],
        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0n, [sym("trunc"), sym("i32"), 1n]],
        [sym("$x3"), [sym("i64->ptr"), sym("ts_i")], 0n, 0n, 8n, 50000000n],
        [
          sym("impl"),
          [sym("apple"), [sym("call-void"), "rt_pal_fcntl_nonblock", sym("lfd"), 1n]],
          [sym("portable"), [sym("progn")]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [sym("call-void"), "rt_w2p_reap_dead_threads"],
          [
            sym("impl"),
            [
              sym("apple"),
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n],
                  0n
                ],
                [sym("break")]
              ],
              [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), sym("pfd")],
                0n,
                [sym("trunc"), sym("i32"), sym("lfd")]
              ],
              [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 4n, [sym("trunc"), sym("i16"), 1n]],
              [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6n, [sym("trunc"), sym("i16"), 0n]],
              [sym("$x3"), [sym("i64->ptr"), sym("pts")], 0n, 0n, 8n, 100000000n],
              [
                sym("$x9"),
                [sym("prc"), [sym("sys"), sym("ppoll"), sym("pfd"), 1n, sym("pts"), 0n, 8n]],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("prc"), 0n], [sym("=="), sym("prc"), -4n]],
                  [sym("continue")]
                ]
              ],
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n],
                  0n
                ],
                [sym("break")]
              ]
            ],
            [sym("portable"), [sym("progn")]]
          ],
          [
            sym("let"),
            [[sym("cfd"), sym("i64"), [sym("sys"), sym("accept4"), sym("lfd"), 0n, 0n, 524288n]]],
            [sym("if"), [sym("=="), sym("cfd"), -4n], [sym("continue")]],
            [
              sym("impl"),
              [sym("apple"), [sym("if"), [sym("=="), sym("cfd"), -11n], [sym("continue")]]],
              [sym("portable"), [sym("progn")]]
            ],
            [
              sym("if"),
              [sym("<"), sym("cfd"), 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("=="), sym("cfd"), -9n],
                    [sym("=="), sym("cfd"), -22n],
                    [sym("=="), sym("cfd"), -88n]
                  ],
                  [sym("break")]
                ],
                [sym("sys-void"), sym("nanosleep"), sym("ts_i"), 0n],
                [sym("continue")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("call"), "rt_w2p_hs_reg", sym("cfd")], 0n],
              [sym("progn"), [sym("sys-void"), sym("close"), sym("cfd")], [sym("continue")]]
            ],
            [sym("sys-void"), sym("setsockopt"), sym("cfd"), 6n, 1n, sym("one_i"), 4n],
            [
              sym("impl"),
              [
                sym("apple"),
                [
                  sym("let"),
                  [[sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]]],
                  [
                    sym("if"),
                    [sym("=="), sym("tc"), 0n],
                    [
                      sym("progn"),
                      [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                      [sym("sys-void"), sym("close"), sym("cfd")],
                      [sym("continue")]
                    ]
                  ],
                  [sym("$x3"), [sym("i64->ptr"), sym("tc")], 584n, 0n, 592n, 0n],
                  [
                    sym("$x9"),
                    [
                      sym("tid"),
                      [
                        sym("call"),
                        "rt_pal_thread_spawn_tc_lib",
                        [sym("sym-addr"), "rt_w2p_tcp_conn_loop"],
                        sym("cfd"),
                        sym("tc"),
                        [sym("ptr->i64"), [sym("alloca"), 8n]],
                        1n
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("<"), sym("tid"), 0n],
                      [
                        sym("progn"),
                        [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                        [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                        [sym("sys-void"), sym("close"), sym("cfd")]
                      ]
                    ]
                  ]
                ]
              ],
              [
                sym("portable"),
                [
                  sym("let"),
                  [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 2097152n, 3n, 34n, -1n, 0n]]],
                  [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("stk"), 0n], [sym("u>"), sym("stk"), -4096n]],
                    [
                      sym("progn"),
                      [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                      [sym("sys-void"), sym("close"), sym("cfd")],
                      [sym("continue")]
                    ]
                  ],
                  [sym("sys-void"), sym("mprotect"), sym("stk"), 4096n, 0n],
                  [
                    sym("let"),
                    [
                      [
                        sym("tc"),
                        sym("i64"),
                        [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, [sym("+"), sym("stk"), 131072n], 0n, 0n, 0n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("tc"), 0n],
                      [
                        sym("progn"),
                        [sym("sys-void"), sym("munmap"), sym("stk"), 2097152n],
                        [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                        [sym("sys-void"), sym("close"), sym("cfd")],
                        [sym("continue")]
                      ]
                    ],
                    [sym("$x3"), [sym("i64->ptr"), sym("tc")], 584n, sym("stk"), 592n, 2097152n],
                    [
                      sym("$x9"),
                      [
                        sym("tid"),
                        [
                          sym("call"),
                          "rt_pal_spawn_thread",
                          [sym("sym-addr"), "rt_w2p_tcp_conn_loop"],
                          sym("cfd"),
                          sym("stk"),
                          2097152n,
                          sym("tc"),
                          1n
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("u>"), sym("tid"), -4096n],
                        [
                          sym("progn"),
                          [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                          [sym("sys-void"), sym("munmap"), sym("stk"), 2097152n],
                          [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                          [sym("sys-void"), sym("close"), sym("cfd")]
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
          sym("let"),
          [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
          [
            sym("call-void"),
            "rt_w2p_dead_push",
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584n],
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592n],
            sym("tc"),
            [sym("call"), "rt_pal_thread_handle"]
          ]
        ]
      ]
    ]
  ];
}

/** Compact Wave 2 parallel TCP/socket routines (part 8). */
// local
function xaAirRtW2pTcpG8(): unknown {
  return [[
    sym("routine"),
    "rt_b_node_listen",
    [[sym("node_id"), sym("val")], [sym("port"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 8n],
    [
      sym("if"),
      [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
      [
        sym("progn"),
        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("$x9"),
      [sym("wn"), [sym("val->i64"), sym("node_id")], sym("wp"), [sym("val->i64"), sym("port")]],
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), [sym("and"), sym("wn"), 7n], 0n],
          [sym("!="), [sym("and"), sym("wp"), 7n], 0n]
        ],
        [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
      ],
      [
        sym("$x9"),
        [sym("ni"), [sym("sar"), sym("wn"), 3n], sym("pi"), [sym("sar"), sym("wp"), 3n]],
        [
          sym("$x11"),
          [sym("or"), [sym("=="), sym("ni"), 0n], [sym("=="), sym("ni"), 4294967295n]],
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_id0"]],
          [sym("ret"), [null]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<"), sym("ni"), 0n],
            [sym("u>"), sym("ni"), 4294967295n],
            [sym("<"), sym("pi"), 0n],
            [sym(">"), sym("pi"), 65535n]
          ],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let-mv"),
          [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
          [sym("call"), "rt_w2p_cookie_get"],
          [
            sym("$x11"),
            [sym("=="), sym("ck_p"), 0n],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_cookie"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [[sym("baddr"), sym("i64"), [sym("call"), "rt_w2p_bind_addr"]]],
          [sym("call-void"), "rt_w2p_enter_multicore"],
          [sym("call"), "rt_w2p_actor_ensure_self"],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n, sym("ni")],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_port"]],
            0n,
            sym("pi")
          ],
          [
            sym("let"),
            [[sym("lid"), sym("i64"), [sym("and"), [sym("tc-load"), sym("thread-kind")], 4294967295n]]],
            [sym("tc-store"), sym("thread-kind"), [sym("or"), [sym("shl"), sym("ni"), 32n], sym("lid")]]
          ],
          [
            sym("let"),
            [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), 2n, 524289n, 0n]]],
            [
              sym("if"),
              [sym("<"), sym("fd"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("let"),
              [[sym("one"), sym("ptr"), [sym("alloca"), 4n]], [sym("sa"), sym("ptr"), [sym("alloca"), 16n]]],
              [sym("store"), sym("i32"), sym("one"), 0n, [sym("trunc"), sym("i32"), 1n]],
              [sym("sys-void"), sym("setsockopt"), sym("fd"), 1n, 2n, [sym("ptr->i64"), sym("one")], 4n],
              [sym("memset"), sym("sa"), [sym("trunc"), sym("i8"), 0n], 16n],
              [sym("store"), sym("i16"), sym("sa"), 0n, [sym("trunc"), sym("i16"), 2n]],
              [sym("store"), sym("i8"), sym("sa"), 2n, [sym("trunc"), sym("i8"), [sym("shr"), sym("pi"), 8n]]],
              [sym("store"), sym("i8"), sym("sa"), 3n, [sym("trunc"), sym("i8"), sym("pi")]],
              [sym("store"), sym("i32"), sym("sa"), 4n, [sym("trunc"), sym("i32"), sym("baddr")]],
              [
                sym("$x11"),
                [sym("<"), [sym("sys"), sym("bind"), sym("fd"), [sym("ptr->i64"), sym("sa")], 16n], 0n],
                [sym("sys-void"), sym("close"), sym("fd")],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                [sym("ret"), [null]]
              ],
              [
                sym("$x11"),
                [sym("<"), [sym("sys"), sym("listen"), sym("fd"), 64n], 0n],
                [sym("sys-void"), sym("close"), sym("fd")],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                [sym("ret"), [null]]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n, sym("fd")],
              [
                sym("impl"),
                [
                  sym("apple"),
                  [
                    sym("let"),
                    [[sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]]],
                    [
                      sym("$x11"),
                      [sym("=="), sym("tc"), 0n],
                      [sym("sys-void"), sym("close"), sym("fd")],
                      [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                      [sym("ret"), [null]]
                    ],
                    [
                      sym("$x9"),
                      [
                        sym("tid"),
                        [
                          sym("call"),
                          "rt_pal_thread_spawn_tc_lib",
                          [sym("sym-addr"), "rt_w2p_tcp_accept_loop"],
                          sym("fd"),
                          sym("tc"),
                          [sym("ptr->i64"), [sym("alloca"), 8n]],
                          1n
                        ]
                      ],
                      [
                        sym("$x11"),
                        [sym("<"), sym("tid"), 0n],
                        [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                        [sym("sys-void"), sym("close"), sym("fd")],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                        [sym("ret"), [null]]
                      ]
                    ]
                  ],
                  [sym("ret"), [sym("true")]]
                ],
                [
                  sym("portable"),
                  [
                    sym("let"),
                    [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 2097152n, 3n, 34n, -1n, 0n]]],
                    [
                      sym("$x11"),
                      [sym("or"), [sym("<="), sym("stk"), 0n], [sym("u>"), sym("stk"), -4096n]],
                      [sym("sys-void"), sym("close"), sym("fd")],
                      [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                      [sym("ret"), [null]]
                    ],
                    [sym("sys-void"), sym("mprotect"), sym("stk"), 4096n, 0n],
                    [
                      sym("let"),
                      [
                        [
                          sym("tc"),
                          sym("i64"),
                          [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, [sym("+"), sym("stk"), 131072n], 0n, 0n, 0n]
                        ]
                      ],
                      [
                        sym("$x11"),
                        [sym("=="), sym("tc"), 0n],
                        [sym("sys-void"), sym("munmap"), sym("stk"), 2097152n],
                        [sym("sys-void"), sym("close"), sym("fd")],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                        [sym("ret"), [null]]
                      ],
                      [sym("$x3"), [sym("i64->ptr"), sym("tc")], 584n, sym("stk"), 592n, 2097152n],
                      [
                        sym("$x9"),
                        [
                          sym("tid"),
                          [
                            sym("call"),
                            "rt_pal_spawn_thread",
                            [sym("sym-addr"), "rt_w2p_tcp_accept_loop"],
                            sym("fd"),
                            sym("stk"),
                            2097152n,
                            sym("tc"),
                            1n
                          ]
                        ],
                        [
                          sym("$x11"),
                          [sym("u>"), sym("tid"), -4096n],
                          [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                          [sym("sys-void"), sym("munmap"), sym("stk"), 2097152n],
                          [sym("sys-void"), sym("close"), sym("fd")],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                          [sym("ret"), [null]]
                        ]
                      ]
                    ],
                    [sym("ret"), [sym("true")]]
                  ]
                ]
              ]
            ]
          ]
        ]
      ]
    ]
  ]];
}

/** Compact Wave 2 parallel TCP/socket routines (part 9). */
// local
function xaAirRtW2pTcpG9(): unknown {
  return [[sym("routine"), "rt_b_node_connect", [[sym("node_id"), sym("val")], [sym("host"), sym("val")], [sym("port"), sym("val")]], sym("->"), [sym("val")], [sym("call-void"), "rt_w1s_chk_cap", 8n], [
    sym("if"),
    [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
    [
      sym("progn"),
      [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
      [sym("ret"), [null]]
    ]
  ], [
    sym("$x9"),
    [
      sym("wn"),
      [sym("val->i64"), sym("node_id")],
      sym("wh"),
      [sym("val->i64"), sym("host")],
      sym("wp"),
      [sym("val->i64"), sym("port")]
    ],
    [
      sym("if"),
      [
        sym("or"),
        [sym("!="), [sym("and"), sym("wn"), 7n], 0n],
        [sym("!="), [sym("and"), sym("wp"), 7n], 0n]
      ],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("if"),
      [sym("!="), [sym("and"), sym("wh"), 7n], 2n],
      [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
    ],
    [
      sym("$x9"),
      [sym("ni"), [sym("sar"), sym("wn"), 3n], sym("pi"), [sym("sar"), sym("wp"), 3n]],
      [
        sym("$x11"),
        [sym("or"), [sym("=="), sym("ni"), 0n], [sym("=="), sym("ni"), 4294967295n]],
        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_id0"]],
        [sym("ret"), [null]]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("<"), sym("ni"), 0n],
          [sym("u>"), sym("ni"), 4294967295n],
          [sym("<"), sym("pi"), 1n],
          [sym(">"), sym("pi"), 65535n]
        ],
        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
      ],
      [
        sym("let-mv"),
        [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
        [sym("call"), "rt_w2p_cookie_get"],
        [
          sym("$x11"),
          [sym("=="), sym("ck_p"), 0n],
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_cookie"]],
          [sym("ret"), [null]]
        ]
      ],
      [sym("call-void"), "rt_w2p_enter_multicore"],
      [sym("call"), "rt_w2p_actor_ensure_self"],
      [
        sym("$x8"),
        [
          sym("ho"),
          [sym("-"), [sym("val->i64"), sym("host")], 2n],
          sym("hlen"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ho")], 8n],
          sym("ip"),
          [sym("call"), "rt_w2p_parse_ipv4", [sym("+"), sym("ho"), 16n], sym("hlen")]
        ],
        [
          sym("if"),
          [sym("<"), sym("ip"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), 2n, 524289n, 0n]]],
          [
            sym("if"),
            [sym("<"), sym("fd"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("let"),
            [[sym("one"), sym("ptr"), [sym("alloca"), 4n]], [sym("sa"), sym("ptr"), [sym("alloca"), 16n]]],
            [sym("store"), sym("i32"), sym("one"), 0n, [sym("trunc"), sym("i32"), 1n]],
            [sym("sys-void"), sym("setsockopt"), sym("fd"), 6n, 1n, [sym("ptr->i64"), sym("one")], 4n],
            [sym("memset"), sym("sa"), [sym("trunc"), sym("i8"), 0n], 16n],
            [sym("store"), sym("i16"), sym("sa"), 0n, [sym("trunc"), sym("i16"), 2n]],
            [sym("store"), sym("i8"), sym("sa"), 2n, [sym("trunc"), sym("i8"), [sym("shr"), sym("pi"), 8n]]],
            [sym("store"), sym("i8"), sym("sa"), 3n, [sym("trunc"), sym("i8"), sym("pi")]],
            [sym("store"), sym("i32"), sym("sa"), 4n, [sym("trunc"), sym("i32"), sym("ip")]],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("$x9"),
                [sym("crc"), [sym("sys"), sym("connect"), sym("fd"), [sym("ptr->i64"), sym("sa")], 16n]],
                [sym("if"), [sym("=="), sym("crc"), -4n], [sym("continue")]],
                [
                  sym("$x11"),
                  [sym("<"), sym("crc"), 0n],
                  [sym("sys-void"), sym("close"), sym("fd")],
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                  [sym("ret"), [null]]
                ],
                [sym("break")]
              ]
            ],
            [
              sym("$x9"),
              [sym("hrc"), [sym("call"), "rt_w2p_nsec_client_hs", sym("fd")]],
              [
                sym("$x11"),
                [sym("!="), sym("hrc"), 1n],
                [sym("sys-void"), sym("close"), sym("fd")],
                [
                  sym("let"),
                  [[sym("emsg"), sym("val"), [sym("data"), "rt_d_w2p_msg_auth"]]],
                  [sym("$x15"), [sym("=="), sym("hrc"), 2n], sym("emsg"), [sym("data"), "rt_d_w2p_msg_nc_cap"]],
                  [sym("$x15"), [sym("=="), sym("hrc"), 3n], sym("emsg"), [sym("data"), "rt_d_w2p_msg_nc_to"]],
                  [sym("$x15"), [sym("=="), sym("hrc"), 4n], sym("emsg"), [sym("data"), "rt_d_w2p_msg_nc_sh"]],
                  [sym("$x15"), [sym("=="), sym("hrc"), 5n], sym("emsg"), [sym("data"), "rt_d_w2p_msg_nc_rst"]],
                  [sym("call-void"), "rt_fatal_str", sym("emsg")]
                ],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("$x8"),
              [
                sym("plk"),
                [sym("sym-addr"), "rt_peer_lock"],
                sym("bkt"),
                [sym("and"), sym("ni"), 255n],
                sym("bkts_i"),
                [sym("sym-addr"), "rt_peer_buckets"],
                sym("new_p"),
                0n
              ],
              [sym("call-void"), "rt_spin_lock", sym("plk")],
              [sym("call-void"), "rt_w2p_tc_lock_set", 64n],
              [
                sym("let"),
                [
                  [
                    sym("cur"),
                    sym("i64"),
                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts_i")], sym("bkt"), 8n, 0n]
                  ]
                ],
                [
                  sym("while"),
                  [sym("!="), sym("cur"), 0n],
                  [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], sym("ni")],
                    [sym("break")]
                  ],
                  [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
                ],
                [
                  sym("$x12"),
                  sym("cur"),
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_w2p_tc_lock_clr", 64n],
                    [sym("call-void"), "rt_spin_unlock", sym("plk")],
                    [sym("call-void"), "rt_spin_lock", [sym("+"), sym("cur"), 16n]],
                    [
                      sym("$x9"),
                      [sym("old_fd"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]],
                      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n, sym("fd")],
                      [sym("if"), [sym(">="), sym("old_fd"), 0n], [sym("sys-void"), sym("close"), sym("old_fd")]]
                    ],
                    [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("cur"), 16n]],
                    [sym("ret"), [sym("true")]]
                  ]
                ],
                [sym("set!"), sym("new_p"), [sym("call"), "rt_perm_alloc_try", 32n]],
                [
                  sym("$x13"),
                  sym("new_p"),
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_w2p_tc_lock_clr", 64n],
                    [sym("call-void"), "rt_spin_unlock", sym("plk")],
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("call-void"), "rt_gc_oom"],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("np"), sym("ptr"), [sym("i64->ptr"), sym("new_p")]]],
                  [sym("store"), sym("i64"), sym("np"), 0n, sym("ni")],
                  [sym("store-rel"), sym("i64"), sym("np"), 8n, sym("fd")],
                  [
                    sym("$x3"),
                    sym("np"),
                    16n,
                    0n,
                    24n,
                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts_i")], sym("bkt"), 8n, 0n]
                  ],
                  [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("bkts_i")], sym("bkt"), 8n, 0n, sym("new_p")]
                ],
                [sym("call-void"), "rt_w2p_tc_lock_clr", 64n],
                [sym("call-void"), "rt_spin_unlock", sym("plk")],
                [sym("ret"), [sym("true")]]
              ]
            ]
          ]
        ]
      ]
    ]
  ]]];
}

/** Compact Wave 2 parallel pool-grow routines (part 1). */
// local
function xaAirRtW2pGrowG1(): unknown {
  return [[
    sym("routine"),
    "rt_w2p_pool_cap_of",
    [[sym("ncpu"), sym("i64")]],
    sym("i64"),
    [
      sym("$x9"),
      [sym("lim"), 7n],
      [sym("impl"), [sym("static"), [sym("set!"), sym("lim"), 15n]], [sym("portable"), [sym("progn")]]],
      [
        sym("ret"),
        [
          sym("if"),
          [sym("<="), sym("ncpu"), 1n],
          1n,
          [sym("if"), [sym(">"), sym("ncpu"), sym("lim")], sym("lim"), [sym("-"), sym("ncpu"), 1n]]
        ]
      ]
    ]
  ], [
    sym("routine"),
    "rt_w2p_pool_chunk_workers",
    null,
    sym("i64"),
    [
      sym("$x9"),
      [
        sym("cap"),
        [
          sym("shr"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n],
          8n
        ]
      ],
      [
        sym("ret"),
        [
          sym("if"),
          [sym(">"), sym("cap"), 15n],
          15n,
          [sym("if"), [sym("<"), sym("cap"), 1n], 1n, sym("cap")]
        ]
      ]
    ]
  ], [sym("routine"), "rt_w2p_pool_grow", [[sym("want"), sym("i64")]], sym("->"), null, [sym("attrs"), sym("noguard")], [sym("$x8"), [
    sym("iv"),
    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n],
    sym("cap"),
    [sym("shr"), sym("iv"), 8n],
    sym("tgt"),
    [sym("if"), [sym("<"), sym("want"), sym("cap")], sym("want"), sym("cap")]
  ], [
    sym("if"),
    [
      sym("<="),
      sym("tgt"),
      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n]
    ],
    [sym("ret")]
  ], [sym("$x9"), [sym("plk"), [sym("sym-addr"), "rt_pool_lock"]], [sym("call-void"), "rt_spin_lock", sym("plk")], [sym("let-mv"), [[sym("wsz0"), sym("i64")], [sym("mfl0"), sym("i64")]], [sym("call"), "rt_w2p_pool_nursery_sz"], [sym("$x9"), [
    sym("nw"),
    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n],
    sym("nid"),
    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n],
    sym("failed"),
    0n
  ], [
    sym("while"),
    [sym("<"), sym("nw"), sym("tgt")],
    [
      sym("$x9"),
      [
        sym("blk"),
        [sym("sys"), sym("mmap"), 0n, 2228224n, 3n, 34n, -1n, 0n],
        sym("ns"),
        0n,
        sym("wsz"),
        sym("wsz0"),
        sym("mfl"),
        sym("mfl0")
      ],
      [
        sym("if"),
        [sym("or"), [sym("<="), sym("blk"), 0n], [sym("u>"), sym("blk"), -4096n]],
        [sym("progn"), [sym("set!"), sym("failed"), 1n], [sym("break")]]
      ],
      [
        sym("$x11"),
        [sym("<"), [sym("sys"), sym("mprotect"), sym("blk"), 4096n, 0n], 0n],
        [sym("sys-void"), sym("munmap"), sym("blk"), 2228224n],
        [sym("set!"), sym("failed"), 1n],
        [sym("break")]
      ],
      [sym("set!"), sym("ns"), [sym("sys"), sym("mmap"), 0n, sym("wsz"), 3n, sym("mfl"), -1n, 0n]],
      [
        sym("$x11"),
        [
          sym("and"),
          [sym("or"), [sym("<="), sym("ns"), 0n], [sym("u>"), sym("ns"), -4096n]],
          [sym("!="), sym("mfl"), 34n]
        ],
        [
          sym("$x10"),
          sym("wsz"),
          16777216n,
          sym("mfl"),
          34n,
          sym("ns"),
          [sym("sys"), sym("mmap"), 0n, sym("wsz"), 3n, 34n, -1n, 0n]
        ]
      ],
      [
        sym("$x11"),
        [sym("or"), [sym("<="), sym("ns"), 0n], [sym("u>"), sym("ns"), -4096n]],
        [sym("sys-void"), sym("munmap"), sym("blk"), 2228224n],
        [sym("set!"), sym("failed"), 1n],
        [sym("break")]
      ],
      [
        sym("if"),
        [sym("=="), sym("mfl"), 16418n],
        [sym("call-void"), "rt_w1s_thp_hint", sym("ns"), sym("wsz"), 0n]
      ],
      [
        sym("$x9"),
        [sym("os"), 0n, sym("oe"), 0n],
        [
          sym("if"),
          [sym("=="), sym("mfl"), 16418n],
          [
            sym("$x8"),
            [
              sym("osz"),
              [sym("shl"), sym("wsz"), 1n],
              sym("om"),
              [sym("sys"), sym("mmap"), 0n, sym("osz"), 3n, 16418n, -1n, 0n]
            ],
            [
              sym("$x11"),
              [sym("and"), [sym(">"), sym("om"), 0n], [sym("u<="), sym("om"), -4096n]],
              [sym("$x10"), sym("os"), sym("om"), sym("oe"), [sym("+"), sym("om"), sym("osz")]]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [
              sym("$x2"),
              sym("lid"),
              [sym("call"), "rt_w2p_alloc_local_id"],
              sym("tc"),
              [sym("+"), sym("blk"), 2097152n]
            ],
            [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]]
          ],
          [
            sym("$x3"),
            sym("tp"),
            0n,
            sym("tc"),
            8n,
            [sym("or"), [sym("shl"), sym("nid"), 32n], [sym("and"), sym("lid"), 4294967295n]],
            16n,
            sym("ns"),
            24n,
            [sym("+"), sym("ns"), sym("wsz")],
            32n,
            sym("wsz"),
            40n,
            sym("os"),
            48n,
            sym("oe"),
            56n,
            sym("os"),
            64n,
            0n,
            72n,
            0n,
            80n,
            sym("wsz"),
            120n,
            0n,
            136n,
            0n
          ],
          [sym("store"), sym("val"), sym("tp"), 232n, [null]],
          [sym("store"), sym("val"), sym("tp"), 240n, [null]],
          [sym("store"), sym("val"), sym("tp"), 248n, [null]],
          [sym("store"), sym("val"), sym("tp"), 256n, [null]],
          [sym("$x3"), sym("tp"), 272n, 2n, 504n, [sym("+"), sym("blk"), 131072n]],
          [sym("store"), sym("val"), sym("tp"), 65480n, [null]],
          [sym("store"), sym("i64"), sym("tp"), 69648n, 0n],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]],
            0n,
            [sym("+"), sym("nw"), 1n]
          ],
          [
            sym("$x9"),
            [sym("tid"), 0n],
            [
              sym("impl"),
              [
                sym("apple"),
                [
                  sym("$x8"),
                  [
                    sym("hout"),
                    [sym("ptr->i64"), [sym("alloca"), 8n]],
                    sym("rc"),
                    [
                      sym("call"),
                      "rt_pal_thread_spawn_tc_lib",
                      [sym("sym-addr"), "rt_pool_worker_entry"],
                      0n,
                      sym("tc"),
                      sym("hout"),
                      0n
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("tid"),
                    [
                      sym("if"),
                      [sym("<"), sym("rc"), 0n],
                      sym("rc"),
                      [sym("$x13"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n], 0n, [sym("$x20"), [sym("$x6"), sym("hout"), 0n], 1n, 63n]]
                    ]
                  ]
                ]
              ],
              [
                sym("android"),
                [
                  sym("$x8"),
                  [
                    sym("hout"),
                    [sym("ptr->i64"), [sym("alloca"), 8n]],
                    sym("rc"),
                    [
                      sym("call"),
                      "rt_pal_thread_spawn_tc",
                      [sym("sym-addr"), "rt_pool_worker_entry"],
                      0n,
                      sym("tc"),
                      sym("hout")
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("tid"),
                    [sym("if"), [sym("<"), sym("rc"), 0n], sym("rc"), [sym("$x6"), sym("hout"), 0n]]
                  ]
                ]
              ],
              [
                sym("portable"),
                [
                  sym("set!"),
                  sym("tid"),
                  [
                    sym("call"),
                    "rt_pal_spawn_thread",
                    [sym("sym-addr"), "rt_pool_worker_entry"],
                    0n,
                    sym("blk"),
                    2097152n,
                    sym("tc"),
                    0n
                  ]
                ]
              ]
            ],
            [
              sym("$x11"),
              [sym("u>"), sym("tid"), -4096n],
              [
                sym("store-rel"),
                sym("i64"),
                [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]],
                0n,
                sym("nw")
              ],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
                [sym("sys-void"), sym("munmap"), sym("os"), [sym("-"), sym("oe"), sym("os")]]
              ],
              [sym("sys-void"), sym("munmap"), sym("ns"), sym("wsz")],
              [sym("sys-void"), sym("munmap"), sym("blk"), 2228224n],
              [sym("set!"), sym("failed"), 1n],
              [sym("break")]
            ],
            [
              sym("impl"),
              [sym("static"), [sym("progn")]],
              [
                sym("linux"),
                [
                  sym("let"),
                  [
                    [
                      sym("ep"),
                      sym("ptr"),
                      [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_lib_pool_thr"], [sym("shl"), sym("nw"), 4n]]]
                    ]
                  ],
                  [sym("$x3"), sym("ep"), 0n, sym("tid"), 8n, sym("tc")]
                ]
              ],
              [
                sym("android"),
                [
                  sym("let"),
                  [
                    [
                      sym("ep"),
                      sym("ptr"),
                      [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_lib_pool_thr"], [sym("shl"), sym("nw"), 4n]]]
                    ]
                  ],
                  [sym("$x3"), sym("ep"), 0n, sym("tid"), 8n, sym("tc")]
                ]
              ],
              [
                sym("apple"),
                [
                  sym("$x12"),
                  sym("tid"),
                  [
                    sym("let"),
                    [[sym("ep"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_lib_pool_thr"], [sym("shl"), sym("nw"), 4n]]]]],
                    [sym("$x3"), sym("ep"), 0n, sym("tid"), 8n, sym("tc")]
                  ]
                ]
              ]
            ]
          ]
        ]
      ],
      [sym("$x23"), sym("nw"), 1n]
    ]
  ], [
    sym("$x12"),
    sym("failed"),
    [
      sym("store-rel"),
      sym("i64"),
      [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]],
      0n,
      [sym("$x20"), 1n, sym("nw"), 8n]
    ]
  ], [sym("call-void"), "rt_spin_unlock", sym("plk")]]]]]]];
}

/** Compact Wave 2 parallel pool-grow routines (part 2). */
// local
function xaAirRtW2pGrowG2(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_pool_park_trim",
      [[sym("$x7"), sym("trim_gen"), sym("gen")]],
      sym("i64"),
      [sym("impl"), [sym("static"), [sym("progn")]], [sym("portable"), [sym("ret"), -1n]]],
      [
        sym("$x14"),
        [sym("or"), [sym("<"), sym("trim_gen"), 0n], [sym("=="), sym("trim_gen"), sym("gen")]],
        sym("trim_gen")
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0n],
          0n
        ],
        [sym("ret"), -1n]
      ],
      [
        sym("$x8"),
        [
          sym("ns"),
          [sym("tc-load"), sym("nursery-start")],
          sym("ne"),
          [sym("tc-load"), sym("nursery-end")],
          sym("os"),
          [sym("tc-load"), sym("old-start")],
          sym("oe"),
          [sym("tc-load"), sym("old-end")],
          sym("ks"),
          [sym("and"), [sym("+"), sym("ns"), 3145727n], -2097152n],
          sym("nlen"),
          [sym("and"), [sym("-"), sym("ne"), sym("ks")], -4096n],
          sym("olen"),
          [sym("and"), [sym("-"), sym("oe"), sym("os")], -4096n]
        ],
        [sym("if"), [sym("=="), sym("ns"), 0n], [sym("ret"), -1n]],
        [
          sym("if"),
          [sym("and"), [sym("u>"), sym("ne"), sym("ks")], [sym(">"), sym("nlen"), 0n]],
          [sym("$x12"), [sym("sys"), sym("madvise"), sym("ks"), sym("nlen"), 4n], [sym("ret"), -1n]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("os"), 0n],
            [sym("u>"), sym("oe"), sym("os")],
            [sym(">"), sym("olen"), 0n]
          ],
          [sym("$x12"), [sym("sys"), sym("madvise"), sym("os"), sym("olen"), 4n], [sym("ret"), -1n]]
        ],
        [sym("call-void"), "rt_w2p_poa_drop", [sym("+"), [sym("tc-load"), sym("base")], 69952n]],
        [sym("ret"), sym("gen")]
      ]
    ]
  ];
}

/** Raw compact cross-thread transfer routine group for w2_par_tcp. */
// local
function xaAirRtW2pXferRaw(): unknown {
  return append(
    xaAirRtW2pXferG1(),
    append(
      xaAirRtW2pXferG2(),
      append(
        xaAirRtW2pXferG3(),
        append(
          xaAirRtW2pXferG4(),
          append(
            xaAirRtW2pXferG5(),
            append(xaAirRtW2pXferG6(), append(xaAirRtW2pXferG7(), xaAirRtW2pXferG8()))
          )
        )
      )
    )
  );
}

/** Raw compact TCP/socket routine group for w2_par_tcp. */
// local
function xaAirRtW2pTcpRaw(): unknown {
  return append(
    xaAirRtW2pTcpG1(),
    append(
      xaAirRtW2pTcpG2(),
      append(
        xaAirRtW2pTcpG3(),
        append(
          xaAirRtW2pTcpG4(),
          append(
            xaAirRtW2pTcpG5(),
            append(xaAirRtW2pTcpG6(), append(xaAirRtW2pTcpG7(), append(xaAirRtW2pTcpG8(), xaAirRtW2pTcpG9())))
          )
        )
      )
    )
  );
}

/** Raw compact pool-grow routine group for w2_par_tcp. */
// local
function xaAirRtW2pGrowRaw(): unknown {
  return append(xaAirRtW2pGrowG1(), xaAirRtW2pGrowG2());
}

/** Public export returning Wave 2 parallel cross-thread transfer Alien-S v2 routines (eagerly expanded). */
export function xaAirRtW2pXferRoutines(): unknown {
  return xaAirRtW1nExpandList(xaAirRtW2pXferRaw(), null, xaAirRtW1nStmpl(), null);
}

/** Lazy cross-thread transfer routines expanded on demand only when reachable. */
export function xaAirRtW2pXferRoutinesLazy(): unknown {
  return xaAirRtW1nLazyList(xaAirRtW2pXferRaw(), sym("w2p"), null, null);
}

/** Public export returning Wave 2 parallel TCP/socket Alien-S v2 routines (eagerly expanded). */
export function xaAirRtW2pTcpRoutines(): unknown {
  return xaAirRtW1nExpandList(xaAirRtW2pTcpRaw(), null, xaAirRtW1nStmpl(), null);
}

/** Lazy TCP/socket routines expanded on demand only when reachable. */
export function xaAirRtW2pTcpRoutinesLazy(): unknown {
  return xaAirRtW1nLazyList(xaAirRtW2pTcpRaw(), sym("w2p"), null, null);
}

/** Public export returning Wave 2 parallel pool-grow Alien-S v2 routines (eagerly expanded). */
export function xaAirRtW2pPoolGrowRoutines(): unknown {
  return xaAirRtW1nExpandList(xaAirRtW2pGrowRaw(), null, xaAirRtW1nStmpl(), null);
}

/** Lazy pool-grow routines expanded on demand only when reachable. */
export function xaAirRtW2pPoolGrowRoutinesLazy(): unknown {
  return xaAirRtW1nLazyList(xaAirRtW2pGrowRaw(), sym("w2p"), null, null);
}


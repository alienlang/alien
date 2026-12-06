// [Alien pure view (ts) | 12 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/** Provide the C ABI version, lifecycle lock, error buffer, and slab cleanup. */
// local
function xaAirRtPalLibLifecycleState(): unknown {
  return [
    [
      sym("routine"),
      "rt_lib_abi_version",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("ret"), 1n]
    ],
    [
      sym("routine"),
      "rt_lib_lock_acquire",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_lifecycle_lock"]]]],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let-mv"),
                [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                [sym("cas"), sym("i64"), sym("lp"), 0n, 0n, 1n],
                [sym("if"), sym("ok"), [sym("break")]]
              ],
              [sym("spin-hint")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_lock_release",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_lifecycle_lock"]],
            0n,
            0n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_set_init_err",
      [[sym("src_i"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("dst"), sym("i64"), [sym("sym-addr"), "rt_lib_init_errbuf"]], [sym("i"), sym("i64"), 0n]],
            [
              sym("if"),
              [sym("!="), sym("src_i"), 0n],
              [
                sym("while"),
                [sym("<"), sym("i"), 255n],
                [
                  sym("let"),
                  [
                    [
                      sym("b"),
                      sym("i8"),
                      [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("src_i"), sym("i")]], 0n]
                    ]
                  ],
                  [sym("if"), [sym("=="), [sym("zext"), sym("i64"), sym("b")], 0n], [sym("break")]],
                  [sym("store"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("dst"), sym("i")]], 0n, sym("b")],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ]
              ]
            ],
            [
              sym("store"),
              sym("i8"),
              [sym("i64->ptr"), [sym("+"), sym("dst"), sym("i")]],
              0n,
              [sym("trunc"), sym("i8"), 0n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_free_perm_slabs",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("let"),
            [
              [
                sym("cur"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_chunk_head"]], 0n]
              ]
            ],
            [
              sym("while"),
              [sym("!="), sym("cur"), 0n],
              [
                sym("let"),
                [
                  [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                  [sym("sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
                ],
                [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("sz")],
                [sym("set!"), sym("cur"), sym("nxt")]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_chunk_head"]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_ptr"]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_end"]], 0n, 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_free_scratch",
      [[sym("sc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("if"), [sym("=="), sym("sc"), 0n], [sym("ret")]],
      [
        sym("let"),
        [
          [sym("ns"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 0n]],
          [sym("nsz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 16n]],
          [sym("os"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 24n]],
          [sym("oe"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 32n]],
          [sym("rb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 48n]],
          [sym("rcap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 56n]],
          [
            sym("nc"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2152n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("ns"), 0n], [sym(">"), sym("nsz"), 0n]],
          [sym("call-void"), "rt_pal_munmap_raw", sym("ns"), sym("nsz")]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
          [sym("call-void"), "rt_pal_munmap_raw", sym("os"), [sym("-"), sym("oe"), sym("os")]]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("rb"), 0n], [sym(">"), sym("rcap"), 0n]],
          [sym("call-void"), "rt_pal_munmap_raw", sym("rb"), [sym("shl"), sym("rcap"), 3n]]
        ],
        [sym("call-void"), "rt_w2p_poa_drop", [sym("+"), sym("sc"), 2672n]],
        [sym("if"), [sym("u>"), sym("nc"), 64n], [sym("set!"), sym("nc"), 64n]],
        [
          sym("let"),
          [[sym("ci"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("ci"), sym("nc")],
            [
              sym("let*"),
              [
                [sym("slot"), sym("i64"), [sym("+"), [sym("+"), sym("sc"), 2160n], [sym("shl"), sym("ci"), 3n]]],
                [sym("ch"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]]
              ],
              [
                sym("if"),
                [sym("!="), sym("ch"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n, 0n],
                  [sym("call-void"), "rt_pal_munmap_raw", sym("ch"), 16384n]
                ]
              ]
            ],
            [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1n]]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 8n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 24n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 32n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 48n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 56n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2136n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2144n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2152n]], 0n, 0n]
      ]
    ]
  ];
}

/** Release orphan messages and detach actors during lifecycle transitions. */
// local
function xaAirRtPalLibMessagesAndActors(): unknown {
  return [
    [
      sym("routine"),
      "rt_lib_release_msgs",
      [[sym("head"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("let"),
            [
              [sym("cur"), sym("i64"), sym("head")],
              [sym("oh"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_orphan_msgs"]]]
            ],
            [
              sym("while"),
              [sym("and"), [sym("!="), sym("cur"), 0n], [sym("!="), sym("cur"), 1n]],
              [
                sym("let"),
                [
                  [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                  [sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]],
                  [sym("ab"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("fl"), 3746994889972252672n], 0n],
                  [
                    sym("let"),
                    [[sym("done"), sym("i64"), 0n]],
                    [
                      sym("while"),
                      [sym("=="), sym("done"), 0n],
                      [
                        sym("let"),
                        [[sym("old"), sym("i64"), [sym("load-acq"), sym("i64"), sym("oh"), 0n]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, sym("old")],
                        [
                          sym("let-mv"),
                          [[sym("o2"), sym("i64")], [sym("ok"), sym("b1")]],
                          [sym("cas"), sym("i64"), sym("oh"), 0n, sym("old"), sym("cur")],
                          [sym("if"), sym("ok"), [sym("set!"), sym("done"), 1n]]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("ab"), 0n],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("ab")]
                  ]
                ],
                [sym("set!"), sym("cur"), sym("nxt")]
              ]
            ]
          ],
          [sym("ret")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_drain_orphans",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("oh"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_orphan_msgs"]]]],
            [sym("if"), [sym("=="), [sym("load-acq"), sym("i64"), sym("oh"), 0n], 0n], [sym("ret")]],
            [
              sym("let"),
              [[sym("cur"), sym("i64"), [sym("xchg"), sym("i64"), sym("oh"), 0n, 0n]]],
              [
                sym("while"),
                [sym("!="), sym("cur"), 0n],
                [
                  sym("let"),
                  [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
                  [sym("call-void"), "rt_w2p_msg_free", sym("cur")],
                  [sym("set!"), sym("cur"), sym("nxt")]
                ]
              ]
            ]
          ],
          [sym("ret")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_free_orphans_raw",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("let"),
            [
              [
                sym("cur"),
                sym("i64"),
                [sym("xchg"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_orphan_msgs"]], 0n, 0n]
              ],
              [sym("nsz"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]]
            ],
            [
              sym("while"),
              [sym("!="), sym("cur"), 0n],
              [
                sym("let"),
                [
                  [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                  [sym("ab"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
                ],
                [
                  sym("if"),
                  [sym(">="), sym("ab"), sym("nsz")],
                  [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("ab")]
                ],
                [sym("set!"), sym("cur"), sym("nxt")]
              ]
            ]
          ],
          [sym("ret")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_actor_detach",
      [[sym("act"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [sym("if"), [sym("=="), sym("act"), 0n], [sym("ret")]],
          [
            sym("let*"),
            [
              [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]],
              [sym("lid"), sym("i64"), [sym("and"), [sym("load"), sym("i64"), sym("ap"), 0n], 4294967295n]],
              [sym("alp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_actor_lock"]]],
              [
                sym("slot"),
                sym("ptr"),
                [
                  sym("i64->ptr"),
                  [sym("+"), [sym("sym-addr"), "rt_actor_buckets"], [sym("shl"), [sym("and"), sym("lid"), 1023n], 3n]]
                ]
              ],
              [sym("mlp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("act"), 48n]]]
            ],
            [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("alp"), 0n, 1n], 0n], [sym("spin-hint")]],
            [
              sym("let"),
              [
                [sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("slot"), 0n]],
                [sym("prev"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("!="), sym("cur"), 0n],
                [
                  sym("let"),
                  [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]],
                  [
                    sym("if"),
                    [sym("=="), sym("cur"), sym("act")],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [sym("=="), sym("prev"), 0n],
                        [sym("store-rel"), sym("i64"), sym("slot"), 0n, sym("nxt")],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("prev")], 8n, sym("nxt")]
                      ],
                      [sym("break")]
                    ]
                  ],
                  [sym("set!"), sym("prev"), sym("cur")],
                  [sym("set!"), sym("cur"), sym("nxt")]
                ]
              ]
            ],
            [sym("store-rel"), sym("i64"), sym("alp"), 0n, 0n],
            [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("mlp"), 0n, 1n], 0n], [sym("spin-hint")]],
            [sym("store-rel"), sym("i64"), sym("ap"), 40n, 0n],
            [sym("store-rel"), sym("i64"), sym("mlp"), 0n, 0n],
            [
              sym("let"),
              [[sym("stash"), sym("i64"), [sym("load"), sym("i64"), sym("ap"), 24n]]],
              [sym("store"), sym("i64"), sym("ap"), 24n, 0n],
              [sym("call-void"), "rt_lib_release_msgs", sym("stash")]
            ],
            [sym("call-void"), "rt_lib_release_msgs", [sym("xchg"), sym("i64"), sym("ap"), 16n, 1n]]
          ],
          [sym("ret")]
        ]
      ]
    ]
  ];
}

/** Allocate, initialize, and destroy library thread contexts. */
// local
function xaAirRtPalLibThreadContexts(): unknown {
  return [
    [
      sym("routine"),
      "rt_lib_tc_free",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("if"), [sym("=="), sym("tc"), 0n], [sym("ret")]],
      [
        sym("if"),
        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70048n]], 0n], 0n],
        [
          sym("progn"),
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70048n]], 0n, 0n],
          [sym("call-void"), "rt_lib_err_active_add", -1n]
        ]
      ],
      [
        sym("let"),
        [
          [
            sym("act"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 264n]], 0n]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("act"), 0n],
            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n], 0n]
          ],
          [sym("call-void"), "rt_lib_actor_detach", sym("act")]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 264n]], 0n, 0n]
      ],
      [
        sym("let"),
        [
          [
            sym("cur"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70064n]], 0n]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70064n]], 0n, 0n],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("let"),
            [
              [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
              [sym("sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("sz"), 0n],
              [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("sz")]
            ],
            [sym("set!"), sym("cur"), sym("nxt")]
          ]
        ]
      ],
      [sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1n],
      [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 1n],
      [
        sym("call-void"),
        "rt_lib_free_scratch",
        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69640n]], 0n]
      ],
      [
        sym("let"),
        [
          [
            sym("rb"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 120n]], 0n]
          ],
          [
            sym("rcap"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 136n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("rb"), 0n], [sym(">"), sym("rcap"), 0n]],
          [sym("call-void"), "rt_pal_munmap_raw", sym("rb"), [sym("shl"), sym("rcap"), 3n]]
        ]
      ],
      [
        sym("let"),
        [
          [
            sym("os"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 40n]], 0n]
          ],
          [
            sym("oe"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 48n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
          [sym("call-void"), "rt_pal_munmap_raw", sym("os"), [sym("-"), sym("oe"), sym("os")]]
        ]
      ],
      [
        sym("let"),
        [
          [
            sym("as"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 64n]], 0n]
          ],
          [
            sym("ae"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 72n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("as"), 0n], [sym("u>"), sym("ae"), sym("as")]],
          [sym("call-void"), "rt_pal_munmap_raw", sym("as"), [sym("-"), sym("ae"), sym("as")]]
        ]
      ],
      [
        sym("let"),
        [
          [
            sym("ns"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 16n]], 0n]
          ],
          [
            sym("ne"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 24n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("ns"), 0n], [sym("u>"), sym("ne"), sym("ns")]],
          [sym("call-void"), "rt_pal_munmap_raw", sym("ns"), [sym("-"), sym("ne"), sym("ns")]]
        ]
      ],
      [sym("call-void"), "rt_pal_munmap_raw", sym("tc"), 131072n]
    ],
    [
      sym("routine"),
      "rt_lib_tc_destroy",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [sym("if"), [sym("=="), sym("tc"), 0n], [sym("ret")]],
          [sym("call-void"), "rt_lib_tc_free", sym("tc")],
          [sym("call-void"), "rt_lib_lock_acquire"],
          [
            sym("let*"),
            [
              [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]]],
              [sym("c"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]]
            ],
            [
              sym("if"),
              [sym(">"), sym("c"), 0n],
              [sym("store"), sym("i64"), sym("cp"), 0n, [sym("-"), sym("c"), 1n]]
            ]
          ],
          [sym("call-void"), "rt_lib_lock_release"]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_alloc_tc_raw",
      [[sym("non_main"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [[sym("tc"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 131072n]]],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("tc"), 0n], [sym("u>"), sym("tc"), -4096n]],
          [sym("ret"), 0n]
        ],
        [
          sym("let"),
          [[sym("nur"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 4194304n]]],
          [
            sym("if"),
            [sym("or"), [sym("<="), sym("nur"), 0n], [sym("u>"), sym("nur"), -4096n]],
            [sym("progn"), [sym("call-void"), "rt_pal_munmap_raw", sym("tc"), 131072n], [sym("ret"), 0n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 0n, sym("tc")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 16n]], 0n, sym("nur")],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 24n]],
            0n,
            [sym("+"), sym("nur"), 4194304n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 32n]], 0n, 4194304n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 80n]], 0n, 4194304n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 272n]], 0n, sym("non_main")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n, 3n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70016n]], 0n, sym("nur")],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 70024n]],
            0n,
            [sym("+"), sym("nur"), 4194304n]
          ],
          [
            sym("let"),
            [[sym("slim"), sym("i64"), [sym("call"), "rt_pal_stack_limit_raw"]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 504n]], 0n, sym("slim")]
          ],
          [sym("ret"), sym("tc")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_init_main_tc",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("i64")], [sym("nursery_bytes"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("nur"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", sym("nursery_bytes")]]],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("nur"), 0n], [sym("u>"), sym("nur"), -4096n]],
          [sym("call-void"), "rt_pal_exit", 1n]
        ],
        [
          sym("store-rel"),
          sym("i64"),
          [sym("i64->ptr"), [sym("sym-addr"), "rt_semi_size"]],
          0n,
          sym("nursery_bytes")
        ],
        [
          sym("let"),
          [[sym("end"), sym("i64"), [sym("+"), sym("nur"), sym("nursery_bytes")]]],
          [sym("tc-store"), sym("nursery-start"), sym("nur")],
          [sym("tc-store"), sym("nursery-end"), sym("end")],
          [sym("tc-store"), sym("nursery-size"), sym("nursery_bytes")],
          [sym("tc-store"), sym("semi-size"), sym("nursery_bytes")],
          [sym("tc-store"), sym("ffi-saved-hp"), sym("nur")],
          [sym("tc-store"), sym("ffi-saved-hl"), sym("end")],
          [sym("hp-set"), sym("nur")],
          [sym("hl-set"), sym("end")]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argc"]], 0n, sym("argc")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argv"]], 0n, sym("argv")],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]],
          0n,
          -7046029254386353131n
        ],
        [
          sym("let"),
          [[sym("tab"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 135168n]]],
          [
            sym("if"),
            [sym("or"), [sym("<="), sym("tab"), 0n], [sym("u>"), sym("tab"), -4096n]],
            [sym("call-void"), "rt_pal_exit", 1n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n, sym("tab")]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]],
          0n,
          [sym("+"), [sym("sym-addr"), "rt_str_empty"], 2n]
        ],
        [
          sym("let"),
          [
            [
              sym("tv"),
              sym("val"),
              [
                sym("call"),
                "rt_intern_buf",
                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_sym_t"]], 2n], 16n],
                1n
              ]
            ]
          ],
          [sym("store"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]], 0n, sym("tv")]
        ],
        [sym("tc-store"), sym("ffi-saved-hp"), [sym("hp-get")]],
        [sym("tc-store"), sym("ffi-saved-hl"), [sym("hl-get")]],
        [sym("tc-store"), sym("ffi-tramp-prev"), 1n]
      ]
    ]
  ];
}

/** Initialize shared globals and roll back partial library initialization. */
// local
function xaAirRtPalLibInitAndRollback(): unknown {
  return [
    [
      sym("routine"),
      "rt_lib_init_globals_on_tc",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("store"),
        sym("i64"),
        [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]],
        0n,
        -7046029254386353131n
      ],
      [
        sym("let"),
        [[sym("tab"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 135168n]]],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("tab"), 0n], [sym("u>"), sym("tab"), -4096n]],
          [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n, sym("tab")]
      ],
      [
        sym("store"),
        sym("i64"),
        [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]],
        0n,
        [sym("+"), [sym("sym-addr"), "rt_str_empty"], 2n]
      ],
      [
        sym("let"),
        [
          [
            sym("tv"),
            sym("val"),
            [
              sym("call"),
              "rt_intern_buf",
              [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_sym_t"]], 2n], 16n],
              1n
            ]
          ]
        ],
        [sym("store"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]], 0n, sym("tv")]
      ],
      [sym("call-void"), "xa_init_program"],
      [sym("call-void"), "rt_freeze_const_globals"]
    ],
    [
      sym("routine"),
      "rt_lib_release_globals",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("let"),
            [
              [
                sym("sb"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("sb"), 0n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n, 0n],
                [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), 135168n]
              ]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_ffi_state_root"]], 0n, 7n],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0n, 0n],
          [sym("call-void"), "rt_lib_free_orphans_raw"],
          [sym("call-void"), "rt_lib_free_perm_slabs"],
          [sym("call-void"), "rt_pal_futex_table_destroy"],
          [sym("ret")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_init_rollback",
      [[sym("itc"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), -1n]],
        [sym("acr-lib"), [sym("tailcall"), "rt_acr_lib_init_rollback", sym("itc")]],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("src"), sym("i64"), [sym("call"), "rt_lib_stop_threads"]]],
            [sym("if"), [sym("!="), sym("itc"), 0n], [sym("call-void"), "rt_lib_tc_free", sym("itc")]],
            [sym("if"), [sym("!="), sym("src"), 0n], [sym("ret"), -3n]],
            [sym("call-void"), "rt_lib_release_globals"],
            [sym("ret"), -1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_do_init",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), -1n]],
        [
          sym("portable"),
          [sym("call-void"), "rt_pal_init_fsgsbase"],
          [
            sym("let"),
            [[sym("frc"), sym("i64"), [sym("call"), "rt_pal_futex_table_init"]]],
            [
              sym("if"),
              [sym("!="), sym("frc"), 0n],
              [
                sym("progn"),
                [
                  sym("call-void"),
                  "rt_lib_set_init_err",
                  [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2n], 16n]
                ],
                [sym("ret"), -1n]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("itc"), sym("i64"), [sym("call"), "rt_lib_alloc_tc_raw", 1n]]],
            [
              sym("if"),
              [sym("=="), sym("itc"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_pal_futex_table_destroy"],
                [
                  sym("call-void"),
                  "rt_lib_set_init_err",
                  [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2n], 16n]
                ],
                [sym("ret"), -1n]
              ]
            ],
            [
              sym("let"),
              [[sym("irc"), sym("i64"), [sym("call"), "rt_lib_run_init_on_tc", sym("itc")]]],
              [
                sym("if"),
                [sym("!="), sym("irc"), 0n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [
                      sym("!="),
                      [
                        sym("zext"),
                        sym("i64"),
                        [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("itc"), 65536n]], 0n]
                      ],
                      0n
                    ],
                    [sym("call-void"), "rt_lib_set_init_err", [sym("+"), sym("itc"), 65536n]],
                    [
                      sym("call-void"),
                      "rt_lib_set_init_err",
                      [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2n], 16n]
                    ]
                  ],
                  [sym("ret"), [sym("call"), "rt_lib_init_rollback", sym("itc")]]
                ]
              ]
            ],
            [sym("call-void"), "rt_lib_tc_free", sym("itc")]
          ],
          [
            sym("let"),
            [
              [
                sym("krc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [
                    sym("trunc"),
                    sym("i32"),
                    [
                      sym("call-ext-raw"),
                      "pthread_key_create",
                      0n,
                      [sym("sym-addr"), "rt_lib_tc_key"],
                      [sym("sym-addr"), "rt_lib_tc_destroy"]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("krc"), 0n],
              [
                sym("progn"),
                [
                  sym("call-void"),
                  "rt_lib_set_init_err",
                  [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2n], 16n]
                ],
                [sym("ret"), [sym("call"), "rt_lib_init_rollback", 0n]]
              ]
            ]
          ],
          [sym("ret"), 0n]
        ]
      ]
    ]
  ];
}

/** Serialize initialization and attach caller threads to the library runtime. */
// local
function xaAirRtPalLibInitAndAttach(): unknown {
  return [
    [
      sym("routine"),
      "rt_lib_ensure_init",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), -1n]],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("spins"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [sym("call-void"), "rt_lib_lock_acquire"],
              [
                sym("let"),
                [
                  [
                    sym("st"),
                    sym("i64"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("st"), 1n],
                  [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0n]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("st"), 0n],
                  [
                    sym("progn"),
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_owner"]],
                      0n,
                      [sym("call-ext-raw"), "pthread_self", 0n]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, 2n],
                    [sym("call-void"), "rt_lib_lock_release"],
                    [
                      sym("let"),
                      [[sym("rc"), sym("i64"), [sym("call"), "rt_lib_do_init"]]],
                      [sym("call-void"), "rt_lib_lock_acquire"],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_owner"]], 0n, 0n],
                      [
                        sym("if"),
                        [sym("=="), sym("rc"), 0n],
                        [
                          sym("progn"),
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0n, 1n],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n, 1n],
                          [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_errbuf"]],
                            0n,
                            [sym("trunc"), sym("i8"), 0n]
                          ],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, 1n]
                        ],
                        [
                          sym("store-rel"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]],
                          0n,
                          sym("rc")
                        ]
                      ],
                      [sym("call-void"), "rt_lib_lock_release"],
                      [sym("ret"), [sym("if"), [sym("=="), sym("rc"), 0n], 0n, -1n]]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("st"), 2n],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [
                        sym("=="),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_owner"]], 0n],
                        [sym("call-ext-raw"), "pthread_self", 0n]
                      ],
                      [
                        sym("progn"),
                        [
                          sym("call-void"),
                          "rt_lib_set_init_err",
                          [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_reent"]], 2n], 16n]
                        ],
                        [sym("call-void"), "rt_lib_lock_release"],
                        [sym("ret"), -1n]
                      ]
                    ],
                    [sym("call-void"), "rt_lib_lock_release"],
                    [
                      sym("if"),
                      [sym("<"), sym("spins"), 64n],
                      [sym("spin-hint")],
                      [sym("call-void"), "rt_pal_sched_yield_raw"]
                    ],
                    [sym("set!"), sym("spins"), [sym("+"), sym("spins"), 1n]],
                    [sym("continue")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("st"), -2n], [sym("=="), sym("st"), 3n]],
                  [
                    sym("call-void"),
                    "rt_lib_set_init_err",
                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_shutdown_msg"]], 2n], 16n]
                  ]
                ],
                [sym("call-void"), "rt_lib_lock_release"],
                [sym("ret"), -1n]
              ]
            ],
            [sym("ret"), -1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_init",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("tailcall"), "rt_lib_ensure_init"]
    ],
    [
      sym("routine"),
      "rt_lib_attach_tc",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), 0n]],
        [
          sym("portable"),
          [
            sym("if"),
            [
              sym("=="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
              1n
            ],
            [
              sym("let*"),
              [
                [
                  sym("key"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
                ],
                [sym("tc"), sym("i64"), [sym("call-ext-raw"), "pthread_getspecific", 0n, sym("key")]]
              ],
              [sym("if"), [sym("!="), sym("tc"), 0n], [sym("ret"), sym("tc")]]
            ]
          ],
          [sym("if"), [sym("!="), [sym("call"), "rt_lib_ensure_init"], 0n], [sym("ret"), 0n]],
          [sym("call-void"), "rt_lib_lock_acquire"],
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
              1n
            ],
            [
              sym("progn"),
              [
                sym("call-void"),
                "rt_lib_set_init_err",
                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_stopping_msg"]], 2n], 16n]
              ],
              [sym("call-void"), "rt_lib_lock_release"],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("let*"),
            [
              [
                sym("key"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
              ],
              [sym("tc0"), sym("i64"), [sym("call-ext-raw"), "pthread_getspecific", 0n, sym("key")]]
            ],
            [
              sym("if"),
              [sym("!="), sym("tc0"), 0n],
              [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), sym("tc0")]]
            ],
            [
              sym("let"),
              [[sym("tc"), sym("i64"), [sym("call"), "rt_lib_alloc_tc_raw", 1n]]],
              [
                sym("if"),
                [sym("=="), sym("tc"), 0n],
                [
                  sym("progn"),
                  [
                    sym("call-void"),
                    "rt_lib_set_init_err",
                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_attach_fail"]], 2n], 16n]
                  ],
                  [sym("call-void"), "rt_lib_lock_release"],
                  [sym("ret"), 0n]
                ]
              ],
              [
                sym("let"),
                [
                  [
                    sym("src"),
                    sym("i64"),
                    [
                      sym("sext"),
                      sym("i64"),
                      [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_setspecific", 0n, sym("key"), sym("tc")]]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("src"), 0n],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                    [
                      sym("call-void"),
                      "rt_lib_set_init_err",
                      [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_attach_fail"]], 2n], 16n]
                    ],
                    [sym("call-void"), "rt_lib_lock_release"],
                    [sym("ret"), 0n]
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]]]],
                [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), [sym("load"), sym("i64"), sym("cp"), 0n], 1n]]
              ],
              [sym("call-void"), "rt_lib_lock_release"],
              [sym("ret"), sym("tc")]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Detach thread contexts and maintain thread stop bookkeeping. */
// local
function xaAirRtPalLibDetachAndStopCheck(): unknown {
  return [
    [
      sym("routine"),
      "rt_lib_thread_detach",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), 0n]],
        [
          sym("portable"),
          [sym("call-void"), "rt_lib_lock_acquire"],
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
              1n
            ],
            [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0n]]
          ],
          [
            sym("let*"),
            [
              [
                sym("key"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
              ],
              [sym("tc"), sym("i64"), [sym("call-ext-raw"), "pthread_getspecific", 0n, sym("key")]]
            ],
            [
              sym("if"),
              [sym("=="), sym("tc"), 0n],
              [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0n]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70040n]], 0n], 0n],
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70072n]], 0n], 0n]
              ],
              [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1n]]
            ],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_setspecific", 0n, sym("key"), 0n]]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("rc"), 0n],
                [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1n]]
              ]
            ],
            [sym("call-void"), "rt_lib_lock_release"],
            [sym("call-void"), "rt_lib_tc_free", sym("tc")],
            [sym("call-void"), "rt_lib_lock_acquire"],
            [
              sym("let*"),
              [
                [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]]],
                [sym("c"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]]
              ],
              [
                sym("if"),
                [sym(">"), sym("c"), 0n],
                [sym("store"), sym("i64"), sym("cp"), 0n, [sym("-"), sym("c"), 1n]]
              ]
            ],
            [sym("call-void"), "rt_lib_lock_release"],
            [sym("ret"), 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sched_yield_raw",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("apple"), [sym("call-ext-raw-void"), "sched_yield", 0n]],
        [sym("portable"), [sym("sys-void"), sym("sched_yield")]]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_thr_key_set",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("linux"),
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70072n]], 0n, 1n],
          [
            sym("if"),
            [
              sym("=="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
              1n
            ],
            [
              sym("call-ext-raw-void"),
              "pthread_setspecific",
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n],
              sym("tc")
            ]
          ],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_thr_key_clear",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("linux"),
          [
            sym("let"),
            [
              [
                sym("st"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("st"), 1n], [sym("=="), sym("st"), 3n]],
              [
                sym("let"),
                [
                  [
                    sym("key"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("call-ext-raw"), "pthread_getspecific", 0n, sym("key")], sym("tc")],
                  [sym("call-ext-raw-void"), "pthread_setspecific", 0n, sym("key"), 0n]
                ]
              ]
            ]
          ],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_stop_check",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("linux"),
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n],
              0n
            ],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_lib_stopping_msg"]]
          ],
          [sym("ret")]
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
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_lib_stopping_msg"]]
          ],
          [sym("ret")]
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
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_lib_stopping_msg"]]
          ],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ]
  ];
}

/** Wake actors and evict pending handshakes during shutdown. */
// local
function xaAirRtPalLibWakeAndEvict(): unknown {
  return [
    [
      sym("routine"),
      "rt_lib_wake_actors",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("linux"),
          [
            sym("let"),
            [
              [sym("alp"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
              [sym("bkts"), sym("i64"), [sym("sym-addr"), "rt_actor_buckets"]],
              [sym("b"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0n, 1n], 0n],
              [sym("spin-hint")]
            ],
            [
              sym("while"),
              [sym("<"), sym("b"), 1024n],
              [
                sym("let"),
                [
                  [
                    sym("cur"),
                    sym("i64"),
                    [
                      sym("load-acq"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), sym("b"), 3n]]],
                      0n
                    ]
                  ]
                ],
                [
                  sym("while"),
                  [sym("!="), sym("cur"), 0n],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n, 2n],
                  [sym("sys-void"), sym("futex"), [sym("+"), sym("cur"), 32n], 129n, 2147483647n, 0n, 0n, 0n],
                  [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
                ]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), 1n]]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0n, 0n]
          ],
          [sym("ret")]
        ],
        [
          sym("android"),
          [
            sym("let"),
            [
              [sym("alp"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
              [sym("bkts"), sym("i64"), [sym("sym-addr"), "rt_actor_buckets"]],
              [sym("b"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0n, 1n], 0n],
              [sym("spin-hint")]
            ],
            [
              sym("while"),
              [sym("<"), sym("b"), 1024n],
              [
                sym("let"),
                [
                  [
                    sym("cur"),
                    sym("i64"),
                    [
                      sym("load-acq"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), sym("b"), 3n]]],
                      0n
                    ]
                  ]
                ],
                [
                  sym("while"),
                  [sym("!="), sym("cur"), 0n],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n, 2n],
                  [sym("sys-void"), sym("futex"), [sym("+"), sym("cur"), 32n], 129n, 2147483647n, 0n, 0n, 0n],
                  [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
                ]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), 1n]]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0n, 0n]
          ],
          [sym("ret")]
        ],
        [
          sym("apple"),
          [
            sym("let"),
            [
              [sym("alp"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
              [sym("bkts"), sym("i64"), [sym("sym-addr"), "rt_actor_buckets"]],
              [sym("b"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0n, 1n], 0n],
              [sym("spin-hint")]
            ],
            [
              sym("while"),
              [sym("<"), sym("b"), 1024n],
              [
                sym("let"),
                [
                  [
                    sym("cur"),
                    sym("i64"),
                    [
                      sym("load-acq"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), sym("b"), 3n]]],
                      0n
                    ]
                  ]
                ],
                [
                  sym("while"),
                  [sym("!="), sym("cur"), 0n],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n, 2n],
                  [sym("call-void"), "rt_pal_futex_wake", [sym("+"), sym("cur"), 32n], 2147483647n],
                  [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
                ]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), 1n]]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0n, 0n]
          ],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_evict_handshakes",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("linux"),
          [
            sym("let"),
            [
              [sym("slots"), sym("i64"), [sym("sym-addr"), "rt_hs_slots"]],
              [sym("e_bit"), sym("i64"), [sym("shl"), 1n, 40n]],
              [sym("i"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), 32n],
              [
                sym("let*"),
                [
                  [sym("sp"), sym("i64"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3n]]],
                  [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("cur"), 0n], [sym("u<"), sym("cur"), sym("e_bit")]],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [
                      sym("cas"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("sp")],
                      0n,
                      sym("cur"),
                      [sym("or"), sym("cur"), sym("e_bit")]
                    ],
                    [
                      sym("if"),
                      sym("ok"),
                      [
                        sym("progn"),
                        [sym("sys-void"), sym("shutdown"), [sym("-"), sym("cur"), 1n], 2n],
                        [
                          sym("store-rel"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("sp")],
                          0n,
                          [sym("or"), sym("cur"), [sym("shl"), 1n, 41n]]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("ret")]
        ],
        [
          sym("android"),
          [
            sym("let"),
            [
              [sym("slots"), sym("i64"), [sym("sym-addr"), "rt_hs_slots"]],
              [sym("e_bit"), sym("i64"), [sym("shl"), 1n, 40n]],
              [sym("i"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), 32n],
              [
                sym("let*"),
                [
                  [sym("sp"), sym("i64"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3n]]],
                  [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("cur"), 0n], [sym("u<"), sym("cur"), sym("e_bit")]],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [
                      sym("cas"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("sp")],
                      0n,
                      sym("cur"),
                      [sym("or"), sym("cur"), sym("e_bit")]
                    ],
                    [
                      sym("if"),
                      sym("ok"),
                      [
                        sym("progn"),
                        [sym("sys-void"), sym("shutdown"), [sym("-"), sym("cur"), 1n], 2n],
                        [
                          sym("store-rel"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("sp")],
                          0n,
                          [sym("or"), sym("cur"), [sym("shl"), 1n, 41n]]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("ret")]
        ],
        [
          sym("apple"),
          [
            sym("let"),
            [
              [sym("slots"), sym("i64"), [sym("sym-addr"), "rt_hs_slots"]],
              [sym("e_bit"), sym("i64"), [sym("shl"), 1n, 40n]],
              [sym("i"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), 32n],
              [
                sym("let*"),
                [
                  [sym("sp"), sym("i64"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3n]]],
                  [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("cur"), 0n], [sym("u<"), sym("cur"), sym("e_bit")]],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [
                      sym("cas"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("sp")],
                      0n,
                      sym("cur"),
                      [sym("or"), sym("cur"), sym("e_bit")]
                    ],
                    [
                      sym("if"),
                      sym("ok"),
                      [
                        sym("progn"),
                        [sym("sys-void"), sym("shutdown"), [sym("-"), sym("cur"), 1n], 2n],
                        [
                          sym("store-rel"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("sp")],
                          0n,
                          [sym("or"), sym("cur"), [sym("shl"), 1n, 41n]]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ]
  ];
}

/** Reap actors and release message slab and transfer block storage. */
// local
function xaAirRtPalLibReapAndFree(): unknown {
  return [
    [
      sym("routine"),
      "rt_lib_reap_all",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("linux"),
          [
            sym("let"),
            [
              [sym("lk"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_lock"]]],
              [sym("hd"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
            ],
            [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("lk"), 0n, 1n], 0n], [sym("spin-hint")]],
            [
              sym("let"),
              [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("hd"), 0n]]],
              [sym("store"), sym("i64"), sym("hd"), 0n, 0n],
              [sym("store-rel"), sym("i64"), sym("lk"), 0n, 0n],
              [
                sym("while"),
                [sym("!="), sym("cur"), 0n],
                [
                  sym("let"),
                  [
                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n]],
                    [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                    [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]],
                    [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]],
                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
                  ],
                  [sym("call-void"), "rt_pal_thread_join", sym("h")],
                  [sym("if"), [sym("!="), sym("tc"), 0n], [sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("sb"), 0n], [sym(">"), sym("ssz"), 0n]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                  ],
                  [sym("set!"), sym("cur"), sym("nxt")]
                ]
              ]
            ]
          ],
          [sym("ret")]
        ],
        [
          sym("apple"),
          [
            sym("let"),
            [
              [sym("lk"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_lock"]]],
              [sym("hd"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
            ],
            [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("lk"), 0n, 1n], 0n], [sym("spin-hint")]],
            [
              sym("let"),
              [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("hd"), 0n]]],
              [sym("store"), sym("i64"), sym("hd"), 0n, 0n],
              [sym("store-rel"), sym("i64"), sym("lk"), 0n, 0n],
              [
                sym("while"),
                [sym("!="), sym("cur"), 0n],
                [
                  sym("let"),
                  [
                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n]],
                    [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                    [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]],
                    [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]],
                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
                  ],
                  [sym("call-void"), "rt_pal_thread_join", sym("h")],
                  [
                    sym("if"),
                    [sym("and"), [sym(">="), sym("h"), 0n], [sym("!="), sym("tc"), 0n]],
                    [
                      sym("while"),
                      [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 192n]], 0n], 0n],
                      [sym("call-void"), "rt_pal_sched_yield_raw"]
                    ]
                  ],
                  [sym("if"), [sym("!="), sym("tc"), 0n], [sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("sb"), 0n], [sym(">"), sym("ssz"), 0n]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                  ],
                  [sym("set!"), sym("cur"), sym("nxt")]
                ]
              ]
            ]
          ],
          [sym("ret")]
        ],
        [
          sym("android"),
          [
            sym("let"),
            [
              [sym("lk"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_lock"]]],
              [sym("hd"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
            ],
            [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("lk"), 0n, 1n], 0n], [sym("spin-hint")]],
            [
              sym("let"),
              [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("hd"), 0n]]],
              [sym("store"), sym("i64"), sym("hd"), 0n, 0n],
              [sym("store-rel"), sym("i64"), sym("lk"), 0n, 0n],
              [
                sym("while"),
                [sym("!="), sym("cur"), 0n],
                [
                  sym("let"),
                  [
                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n]],
                    [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                    [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]],
                    [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]],
                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
                  ],
                  [sym("call-void"), "rt_pal_thread_join", sym("h")],
                  [
                    sym("if"),
                    [sym("and"), [sym(">="), sym("h"), 0n], [sym("!="), sym("tc"), 0n]],
                    [
                      sym("while"),
                      [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 192n]], 0n], 0n],
                      [sym("call-void"), "rt_pal_sched_yield_raw"]
                    ]
                  ],
                  [sym("if"), [sym("!="), sym("tc"), 0n], [sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("sb"), 0n], [sym(">"), sym("ssz"), 0n]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                  ],
                  [sym("set!"), sym("cur"), sym("nxt")]
                ]
              ]
            ]
          ],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_free_msg_slabs",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [
          [sym("hd"), sym("i64"), [sym("sym-addr"), "rt_msg_slab_head"]],
          [sym("nsz"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]],
          [sym("cur"), sym("i64"), 0n]
        ],
        [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_cnt"]], 0n, 0n],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("let"),
            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
            [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("nsz")],
            [sym("set!"), sym("cur"), sym("nxt")]
          ]
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_free_xf_blks",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [[sym("cls"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("cls"), 5n],
          [
            sym("let*"),
            [
              [
                sym("hd"),
                sym("i64"),
                [sym("+"), [sym("sym-addr"), "rt_xf_blk_head"], [sym("shl"), sym("cls"), 3n]]
              ],
              [sym("bytes"), sym("i64"), [sym("shl"), 65536n, [sym("shl"), sym("cls"), 1n]]],
              [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n, 0n],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_xf_blk_cnt"], [sym("shl"), sym("cls"), 3n]]],
              0n,
              0n
            ],
            [
              sym("while"),
              [sym("!="), sym("cur"), 0n],
              [
                sym("let"),
                [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
                [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("bytes")],
                [sym("set!"), sym("cur"), sym("nxt")]
              ]
            ]
          ],
          [sym("set!"), sym("cls"), [sym("+"), sym("cls"), 1n]]
        ],
        [sym("ret")]
      ]
    ]
  ];
}

/** Stop and drain library pool workers before teardown. */
// local
function xaAirRtPalLibStopPool(): unknown {
  return [
    [
      sym("routine"),
      "rt_lib_stop_pool",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("linux"),
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n],
              0n
            ],
            [
              sym("let"),
              [
                [
                  sym("nw"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n]
                ],
                [sym("tab"), sym("i64"), [sym("sym-addr"), "rt_lib_pool_thr"]],
                [sym("i"), sym("i64"), 0n]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n, 1n],
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0n, 1n],
              [
                sym("sys-void"),
                sym("futex"),
                [sym("sym-addr"), "rt_pool_wake_seq"],
                129n,
                2147483647n,
                0n,
                0n,
                0n
              ],
              [sym("if"), [sym(">"), sym("nw"), 8n], [sym("set!"), sym("nw"), 8n]],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("nw")],
                [
                  sym("let*"),
                  [
                    [sym("ep"), sym("i64"), [sym("+"), sym("tab"), [sym("shl"), sym("i"), 4n]]],
                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n]],
                    [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("h"), 0n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_pal_thread_join", sym("h")],
                      [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                      [sym("call-void"), "rt_pal_munmap_raw", [sym("-"), sym("tc"), 2097152n], 2097152n]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n, 0n]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n, 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n, 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n, 0n]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("sc"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0n]
              ]
            ],
            [sym("call-void"), "rt_lib_free_scratch", sym("sc")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0n, 0n]
          ],
          [sym("call-void"), "rt_lib_free_msg_slabs"],
          [sym("call-void"), "rt_lib_free_xf_blks"],
          [sym("ret")]
        ],
        [
          sym("apple"),
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n],
              0n
            ],
            [
              sym("let"),
              [
                [
                  sym("nw"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n]
                ],
                [sym("tab"), sym("i64"), [sym("sym-addr"), "rt_lib_pool_thr"]],
                [sym("i"), sym("i64"), 0n]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n, 1n],
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0n, 1n],
              [sym("call-void"), "rt_pal_futex_wake", [sym("sym-addr"), "rt_pool_wake_seq"], 2147483647n],
              [sym("if"), [sym(">"), sym("nw"), 8n], [sym("set!"), sym("nw"), 8n]],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("nw")],
                [
                  sym("let*"),
                  [
                    [sym("ep"), sym("i64"), [sym("+"), sym("tab"), [sym("shl"), sym("i"), 4n]]],
                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n]],
                    [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("h"), 0n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_pal_thread_join", sym("h")],
                      [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                      [sym("call-void"), "rt_pal_munmap_raw", [sym("-"), sym("tc"), 2097152n], 2097152n]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n, 0n]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n, 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n, 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n, 0n]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("sc"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0n]
              ]
            ],
            [sym("call-void"), "rt_lib_free_scratch", sym("sc")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0n, 0n]
          ],
          [sym("call-void"), "rt_lib_free_msg_slabs"],
          [sym("call-void"), "rt_lib_free_xf_blks"],
          [sym("ret")]
        ],
        [
          sym("android"),
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n],
              0n
            ],
            [
              sym("let"),
              [
                [
                  sym("nw"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n]
                ],
                [sym("tab"), sym("i64"), [sym("sym-addr"), "rt_lib_pool_thr"]],
                [sym("i"), sym("i64"), 0n]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n, 1n],
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0n, 1n],
              [
                sym("sys-void"),
                sym("futex"),
                [sym("sym-addr"), "rt_pool_wake_seq"],
                129n,
                2147483647n,
                0n,
                0n,
                0n
              ],
              [sym("if"), [sym(">"), sym("nw"), 8n], [sym("set!"), sym("nw"), 8n]],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("nw")],
                [
                  sym("let*"),
                  [
                    [sym("ep"), sym("i64"), [sym("+"), sym("tab"), [sym("shl"), sym("i"), 4n]]],
                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n]],
                    [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("h"), 0n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_pal_thread_join", sym("h")],
                      [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                      [sym("call-void"), "rt_pal_munmap_raw", [sym("-"), sym("tc"), 2097152n], 2097152n]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n, 0n]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n, 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n, 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n, 0n]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("sc"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0n]
              ]
            ],
            [sym("call-void"), "rt_lib_free_scratch", sym("sc")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0n, 0n]
          ],
          [sym("call-void"), "rt_lib_free_msg_slabs"],
          [sym("call-void"), "rt_lib_free_xf_blks"],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ]
  ];
}

/** Stop and join library actor threads before teardown. */
// local
function xaAirRtPalLibStopThreads(): unknown {
  return [
    [
      sym("routine"),
      "rt_lib_stop_threads",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), 0n]],
        [
          sym("linux"),
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 1n],
          [sym("call-void"), "rt_lib_wake_actors"],
          [
            sym("let"),
            [
              [
                sym("lfd"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n]
              ]
            ],
            [sym("if"), [sym(">="), sym("lfd"), 0n], [sym("sys-void"), sym("shutdown"), sym("lfd"), 2n]]
          ],
          [sym("call-void"), "rt_lib_evict_handshakes"],
          [
            sym("let"),
            [[sym("waited"), sym("i64"), 0n], [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 1000000n],
            [
              sym("while"),
              [
                sym("!="),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n],
                0n
              ],
              [
                sym("if"),
                [sym(">="), sym("waited"), 5000n],
                [
                  sym("progn"),
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 0n],
                  [sym("ret"), -1n]
                ]
              ],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("waited"), 63n], 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_lib_wake_actors"],
                  [sym("call-void"), "rt_lib_evict_handshakes"]
                ]
              ],
              [sym("sys-void"), sym("nanosleep"), sym("ts"), 0n],
              [sym("set!"), sym("waited"), [sym("+"), sym("waited"), 1n]]
            ]
          ],
          [sym("call-void"), "rt_lib_reap_all"],
          [
            sym("let"),
            [
              [
                sym("lfd2"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("lfd2"), 0n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n, -1n],
                [sym("sys-void"), sym("close"), sym("lfd2")]
              ]
            ]
          ],
          [sym("call-void"), "rt_lib_stop_pool"],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 0n],
          [sym("ret"), 0n]
        ],
        [
          sym("apple"),
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 1n],
          [sym("call-void"), "rt_lib_wake_actors"],
          [
            sym("let"),
            [
              [
                sym("lfd"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n]
              ]
            ],
            [sym("if"), [sym(">="), sym("lfd"), 0n], [sym("sys-void"), sym("shutdown"), sym("lfd"), 2n]]
          ],
          [sym("call-void"), "rt_lib_evict_handshakes"],
          [
            sym("let"),
            [[sym("waited"), sym("i64"), 0n], [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 1000000n],
            [
              sym("while"),
              [
                sym("!="),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n],
                0n
              ],
              [
                sym("if"),
                [sym(">="), sym("waited"), 5000n],
                [
                  sym("progn"),
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 0n],
                  [sym("ret"), -1n]
                ]
              ],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("waited"), 63n], 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_lib_wake_actors"],
                  [sym("call-void"), "rt_lib_evict_handshakes"]
                ]
              ],
              [sym("sys-void"), sym("nanosleep"), sym("ts"), 0n],
              [sym("set!"), sym("waited"), [sym("+"), sym("waited"), 1n]]
            ]
          ],
          [sym("call-void"), "rt_lib_reap_all"],
          [
            sym("let"),
            [
              [
                sym("lfd2"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("lfd2"), 0n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n, -1n],
                [sym("sys-void"), sym("close"), sym("lfd2")]
              ]
            ]
          ],
          [sym("call-void"), "rt_lib_stop_pool"],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 0n],
          [sym("ret"), 0n]
        ],
        [
          sym("android"),
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 1n],
          [sym("call-void"), "rt_lib_wake_actors"],
          [
            sym("let"),
            [
              [
                sym("lfd"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n]
              ]
            ],
            [sym("if"), [sym(">="), sym("lfd"), 0n], [sym("sys-void"), sym("shutdown"), sym("lfd"), 2n]]
          ],
          [sym("call-void"), "rt_lib_evict_handshakes"],
          [
            sym("let"),
            [[sym("waited"), sym("i64"), 0n], [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 1000000n],
            [
              sym("while"),
              [
                sym("!="),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n],
                0n
              ],
              [
                sym("if"),
                [sym(">="), sym("waited"), 5000n],
                [
                  sym("progn"),
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 0n],
                  [sym("ret"), -1n]
                ]
              ],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("waited"), 63n], 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_lib_wake_actors"],
                  [sym("call-void"), "rt_lib_evict_handshakes"]
                ]
              ],
              [sym("sys-void"), sym("nanosleep"), sym("ts"), 0n],
              [sym("set!"), sym("waited"), [sym("+"), sym("waited"), 1n]]
            ]
          ],
          [sym("call-void"), "rt_lib_reap_all"],
          [
            sym("let"),
            [
              [
                sym("lfd2"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("lfd2"), 0n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n, -1n],
                [sym("sys-void"), sym("close"), sym("lfd2")]
              ]
            ]
          ],
          [sym("call-void"), "rt_lib_stop_pool"],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 0n],
          [sym("ret"), 0n]
        ],
        [sym("portable"), [sym("ret"), 0n]]
      ]
    ]
  ];
}

/** Finish library shutdown and retrieve the current error string. */
// local
function xaAirRtPalLibShutdownAndError(): unknown {
  return [
    [
      sym("routine"),
      "rt_lib_shutdown",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), 0n]],
        [
          sym("portable"),
          [sym("call-void"), "rt_lib_lock_acquire"],
          [
            sym("let"),
            [
              [
                sym("st"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("st"), -2n],
              [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("st"), 0n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, -2n],
                [sym("call-void"), "rt_lib_lock_release"],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("st"), -1n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [
                    sym("or"),
                    [
                      sym("!="),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n],
                      0n
                    ],
                    [
                      sym("!="),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n],
                      0n
                    ]
                  ],
                  [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1n]]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, -2n],
                [sym("call-void"), "rt_lib_lock_release"],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("st"), -3n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, 4n],
                [sym("call-void"), "rt_lib_lock_release"],
                [
                  sym("let"),
                  [[sym("frc"), sym("i64"), [sym("call"), "rt_lib_stop_threads"]]],
                  [sym("call-void"), "rt_lib_lock_acquire"],
                  [
                    sym("if"),
                    [sym("!="), sym("frc"), 0n],
                    [
                      sym("progn"),
                      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, -3n],
                      [sym("call-void"), "rt_lib_lock_release"],
                      [sym("ret"), -1n]
                    ]
                  ],
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, -2n],
                  [sym("call-void"), "rt_lib_release_globals"],
                  [sym("call-void"), "rt_lib_lock_release"],
                  [sym("ret"), 0n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("st"), 1n],
              [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1n]]
            ],
            [
              sym("if"),
              [
                sym("!="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]], 0n],
                0n
              ],
              [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1n]]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, 3n],
            [sym("call-void"), "rt_lib_lock_release"]
          ],
          [
            sym("let"),
            [[sym("src"), sym("i64"), [sym("call"), "rt_lib_stop_threads"]]],
            [sym("call-void"), "rt_lib_lock_acquire"],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), sym("src"), 0n],
                [
                  sym("!="),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]], 0n],
                  0n
                ]
              ],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, 1n],
                [sym("call-void"), "rt_lib_lock_release"],
                [sym("ret"), -1n]
              ]
            ]
          ],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, -2n],
          [
            sym("let"),
            [
              [
                sym("key"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
              ]
            ],
            [sym("call-ext-raw-void"), "pthread_key_delete", 0n, sym("key")]
          ],
          [sym("call-void"), "rt_lib_release_globals"],
          [sym("call-void"), "rt_lib_lock_release"],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_last_error",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), 0n]],
        [
          sym("portable"),
          [sym("call-void"), "rt_lib_lock_acquire"],
          [
            sym("let"),
            [
              [
                sym("st"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n]
              ],
              [sym("res"), sym("i64"), 0n]
            ],
            [
              sym("if"),
              [sym("=="), sym("st"), 0n],
              [sym("set!"), sym("res"), 0n],
              [
                sym("if"),
                [sym("!="), sym("st"), 1n],
                [
                  sym("let"),
                  [[sym("eb"), sym("i64"), [sym("sym-addr"), "rt_lib_init_errbuf"]]],
                  [
                    sym("if"),
                    [
                      sym("!="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("eb")], 0n]],
                      0n
                    ],
                    [sym("set!"), sym("res"), sym("eb")]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [
                      sym("key"),
                      sym("i64"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
                    ],
                    [sym("tc"), sym("i64"), [sym("call-ext-raw"), "pthread_getspecific", 0n, sym("key")]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("tc"), 0n],
                    [
                      sym("let"),
                      [[sym("eb"), sym("i64"), [sym("sym-addr"), "rt_lib_init_errbuf"]]],
                      [
                        sym("if"),
                        [
                          sym("!="),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("eb")], 0n]],
                          0n
                        ],
                        [sym("set!"), sym("res"), sym("eb")]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70048n]], 0n], 0n],
                      [sym("set!"), sym("res"), [sym("+"), sym("tc"), 65536n]]
                    ]
                  ]
                ]
              ]
            ],
            [sym("call-void"), "rt_lib_lock_release"],
            [sym("ret"), sym("res")]
          ]
        ]
      ]
    ]
  ];
}

/** Return linearizable --lib lifecycle routines (rt_lib_lifecycle_lock, init, attach, detach, shutdown, last_error). */
export function xaAirRtPalLibRoutines(): unknown {
  const __th_1 = xaAirRtPalLibShutdownAndError();
  const __th_2 = xaAppendFast(xaAirRtPalLibStopThreads(), __th_1);
  const __th_3 = xaAppendFast(xaAirRtPalLibStopPool(), __th_2);
  const __th_4 = xaAppendFast(xaAirRtPalLibReapAndFree(), __th_3);
  const __th_5 = xaAppendFast(xaAirRtPalLibWakeAndEvict(), __th_4);
  const __th_6 = xaAppendFast(xaAirRtPalLibDetachAndStopCheck(), __th_5);
  const __th_7 = xaAppendFast(xaAirRtPalLibInitAndAttach(), __th_6);
  const __th_8 = xaAppendFast(xaAirRtPalLibInitAndRollback(), __th_7);
  const __th_9 = xaAppendFast(xaAirRtPalLibThreadContexts(), __th_8);
  const __th_10 = xaAppendFast(xaAirRtPalLibMessagesAndActors(), __th_9);
  return xaAppendFast(xaAirRtPalLibLifecycleState(), __th_10);
}


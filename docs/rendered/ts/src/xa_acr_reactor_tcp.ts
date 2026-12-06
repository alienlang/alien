// [Alien pure view (ts) | 1 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/**
 * Return Alien-S v2 routines for owned-handle TCP reads: the worker scratch-region lookup, the stack-buffer entry for
 * threads with no ACR worker, and the shared receive loop.
 */
export function xaAcrReactorTcpReadRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_tcp_rbuf",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("slot"), sym("i64"), [sym("sym-addr"), "acr_tcp_rbufs"]],
          [sym("pages"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]],
          [
            sym("cw"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n]
          ],
          [
            sym("warr"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("cw"), 0n],
            [sym("u<"), sym("cw"), sym("warr")],
            [sym("u>="), [sym("-"), sym("cw"), sym("warr")], 12288n]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("if"),
          [sym("=="), sym("pages"), 0n],
          [
            sym("let"),
            [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 12451840n, 3n, 16418n, -1n, 0n]]],
            [sym("if"), [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]], [sym("ret"), 0n]],
            [sym("call"), "rt_acr_madvise", sym("m"), 12451840n, 15n],
            [
              sym("let-mv"),
              [[sym("seen"), sym("i64")], [sym("ok"), sym("b1")]],
              [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n, 0n, sym("m")],
              [
                sym("if"),
                sym("ok"),
                [sym("set!"), sym("pages"), sym("m")],
                [
                  sym("progn"),
                  [sym("sys-void"), sym("munmap"), sym("m"), 12451840n],
                  [sym("set!"), sym("pages"), sym("seen")]
                ]
              ]
            ]
          ]
        ],
        [
          sym("ret"),
          [sym("+"), sym("pages"), [sym("shl"), [sym("shr"), [sym("-"), sym("cw"), sym("warr")], 6n], 16n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_read_stk",
      [
        [sym("fd_val"), sym("val")],
        [sym("max_bytes_val"), sym("val")],
        [sym("timeout_ms_val"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("sbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]]],
        [
          sym("ret"),
          [
            sym("call"),
            "rt_acr_tcp_read_core",
            sym("fd_val"),
            sym("max_bytes_val"),
            sym("timeout_ms_val"),
            sym("sbuf")
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_read_core",
      [
        [sym("fd_val"), sym("val")],
        [sym("max_bytes_val"), sym("val")],
        [sym("timeout_ms_val"), sym("val")],
        [sym("sbuf"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("let"),
        [
          [sym("fw"), sym("i64"), [sym("val->i64"), sym("fd_val")]],
          [sym("mw"), sym("i64"), [sym("val->i64"), sym("max_bytes_val")]],
          [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms_val")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("fw"), 7n], 0n],
            [sym("!="), [sym("and"), sym("mw"), 7n], 0n],
            [sym("!="), [sym("and"), sym("tw"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("max_b"), sym("i64"), [sym("sar"), sym("mw"), 3n]],
            [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3n]],
            [sym("th"), sym("i64"), [sym("sar"), sym("fw"), 3n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("max_b"), 0n], [sym(">"), sym("max_b"), 16777216n]],
            [sym("ret"), [null]]
          ],
          [
            sym("let"),
            [[sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("th")]]],
            [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
            [
              sym("if"),
              [sym("=="), sym("max_b"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                [sym("ret"), [sym("data"), "acr_d_reactor_empty"]]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("u"),
                  sym("val"),
                  [sym("call"), "rt_acr_upb_read", sym("th"), sym("fd"), sym("max_b"), sym("tmo_ms")]
                ]
              ],
              [sym("if"), [sym("!="), [sym("val->i64"), sym("u")], 0n], [sym("ret"), sym("u")]]
            ],
            [
              sym("let*"),
              [
                [sym("buf"), sym("i64"), 0n],
                [sym("mcap"), sym("i64"), 0n],
                [sym("deadline"), sym("i64"), -1n],
                [sym("rc"), sym("i64"), -1n],
                [
                  sym("tslot"),
                  sym("i64"),
                  [
                    sym("+"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n],
                    [sym("shl"), [sym("and"), sym("th"), 4095n], 6n]
                  ]
                ],
                [sym("epp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdep_ptr", sym("fd")]],
                [
                  sym("dtok"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 24n], 1n],
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 16n],
                    0n
                  ]
                ],
                [
                  sym("wtok"),
                  sym("i64"),
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("dtok"), 0n],
                      [sym("!="), sym("epp"), 0n],
                      [sym("!="), sym("tmo_ms"), 0n]
                    ],
                    sym("dtok"),
                    0n
                  ]
                ],
                [sym("dlp"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
                [sym("rel_used"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [sym("!="), sym("dtok"), 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 16n, 0n]
              ],
              [
                sym("if"),
                [sym("<="), sym("max_b"), [sym("if"), [sym("=="), sym("sbuf"), 0n], 65536n, 4096n]],
                [sym("set!"), sym("buf"), sym("sbuf")],
                [
                  sym("let*"),
                  [
                    [sym("cap"), sym("i64"), [sym("and"), [sym("+"), sym("max_b"), 4095n], -4096n]],
                    [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("cap"), 3n, 34n, -1n, 0n]]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
                    [sym("progn"), [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")], [sym("ret"), [null]]]
                  ],
                  [sym("set!"), sym("buf"), sym("m")],
                  [sym("set!"), sym("mcap"), sym("cap")]
                ]
              ],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("=="), sym("sbuf"), 0n],
                    [sym("=="), sym("mcap"), 0n],
                    [sym("=="), sym("wtok"), 0n]
                  ],
                  [
                    sym("progn"),
                    [sym("set!"), sym("buf"), [sym("call"), "rt_acr_tcp_rbuf"]],
                    [
                      sym("if"),
                      [sym("=="), sym("buf"), 0n],
                      [sym("progn"), [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")], [sym("ret"), [null]]]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("e0"),
                      sym("i64"),
                      [
                        sym("if"),
                        [sym("=="), sym("epp"), 0n],
                        0n,
                        [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("epp")], 0n]]
                      ]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("rc"),
                    [
                      sym("if"),
                      [sym("!="), sym("wtok"), 0n],
                      -11n,
                      [sym("sys"), sym("recvfrom"), sym("fd"), sym("buf"), sym("max_b"), 64n, 0n, 0n]
                    ]
                  ],
                  [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                  [
                    sym("if"),
                    [sym("!="), sym("rc"), -11n],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [sym(">"), sym("rc"), 0n],
                          [sym("<"), sym("rc"), sym("max_b")],
                          [sym("!="), sym("epp"), 0n],
                          [sym("<"), sym("e0"), 2147483648n],
                          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 24n], 1n]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 16n, [sym("+"), sym("e0"), 1n]]
                      ],
                      [sym("break")]
                    ]
                  ]
                ],
                [sym("if"), [sym("=="), sym("tmo_ms"), 0n], [sym("break")]],
                [
                  sym("let"),
                  [[sym("wdl"), sym("i64"), -1n], [sym("tk"), sym("i64"), sym("wtok")], [sym("relp"), sym("i64"), 0n]],
                  [sym("set!"), sym("wtok"), 0n],
                  [
                    sym("if"),
                    [sym(">"), sym("tmo_ms"), 0n],
                    [
                      sym("if"),
                      [sym("=="), sym("rel_used"), 0n],
                      [
                        sym("progn"),
                        [sym("set!"), sym("rel_used"), 1n],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("dlp")],
                          0n,
                          [sym("*"), [sym("if"), [sym(">"), sym("tmo_ms"), 86400000n], 86400000n, sym("tmo_ms")], 1000000n]
                        ],
                        [sym("set!"), sym("relp"), sym("dlp")]
                      ],
                      [
                        sym("let-mv"),
                        [[sym("d2"), sym("i64")], [sym("w2"), sym("i64")]],
                        [sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo_ms")],
                        [sym("set!"), sym("deadline"), sym("d2")],
                        [sym("set!"), sym("wdl"), sym("w2")]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym(">"), sym("tmo_ms"), 0n],
                      [sym("=="), sym("relp"), 0n],
                      [sym("<"), sym("wdl"), 0n]
                    ],
                    [sym("break")]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("wr"),
                        sym("i64"),
                        [
                          sym("if"),
                          [sym("!="), sym("relp"), 0n],
                          [
                            sym("call"),
                            "rt_acr_reactor_wait_fd_rel",
                            sym("fd"),
                            1n,
                            sym("relp"),
                            [sym("+"), sym("th"), 1n],
                            sym("tk")
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("tk"), 0n],
                            [sym("call"), "rt_acr_reactor_wait_fd_dl", sym("fd"), 1n, sym("wdl"), [sym("+"), sym("th"), 1n]],
                            [
                              sym("call"),
                              "rt_acr_reactor_wait_fd_tok",
                              sym("fd"),
                              1n,
                              sym("wdl"),
                              [sym("+"), sym("th"), 1n],
                              sym("tk")
                            ]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("relp"), 0n],
                      [
                        sym("let"),
                        [[sym("d"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dlp")], 0n]]],
                        [sym("if"), [sym(">"), sym("d"), 0n], [sym("set!"), sym("deadline"), sym("d")]]
                      ]
                    ],
                    [sym("if"), [sym("<="), sym("wr"), 0n], [sym("break")]]
                  ]
                ]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), sym("rc"), 0n],
                  [
                    sym("!="),
                    [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 8n], 131072n],
                    0n
                  ]
                ],
                [sym("set!"), sym("rc"), -1n]
              ],
              [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
              [
                sym("if"),
                [sym("<="), sym("rc"), 0n],
                [
                  sym("progn"),
                  [sym("if"), [sym(">"), sym("mcap"), 0n], [sym("sys-void"), sym("munmap"), sym("buf"), sym("mcap")]],
                  [sym("ret"), [sym("if"), [sym("=="), sym("rc"), 0n], [sym("data"), "acr_d_reactor_empty"], [null]]]
                ]
              ],
              [
                sym("let"),
                [[sym("out"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("rc")]]],
                [sym("if"), [sym(">"), sym("mcap"), 0n], [sym("sys-void"), sym("munmap"), sym("buf"), sym("mcap")]],
                [sym("ret"), sym("out")]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}


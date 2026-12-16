// [Alien pure view (ts) | 18 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/** Emit the Phase 3 feature probe and counters. Masks 2 and 4 are active capabilities. */
export function xaAcrP3ProbeRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_p3_stat",
      [[sym("r"), sym("i64")], [sym("which"), sym("i64")], [sym("delta"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("p"),
            sym("ptr"),
            [
              sym("i64->ptr"),
              [sym("+"), [sym("+"), sym("r"), 4352n], [sym("shl"), [sym("-"), sym("which"), 43n], 3n]]
            ]
          ]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("p"),
          0n,
          [sym("+"), [sym("load"), sym("i64"), sym("p"), 0n], sym("delta")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_p3_stat_retire",
      [[sym("r"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("i"), sym("i64"), 0n], [sym("base"), sym("i64"), [sym("sym-addr"), "acr_uring_p3_stats"]]],
        [
          sym("while"),
          [sym("<"), sym("i"), 14n],
          [
            sym("let"),
            [
              [
                sym("n"),
                sym("i64"),
                [
                  sym("load"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("r"), 4352n]],
                  [sym("shl"), sym("i"), 3n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("n"), 0n],
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("base")], [sym("shl"), sym("i"), 3n], sym("n")]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_p3_stat_read",
      [[sym("which"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("=="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_p3_ok"]], 0n],
          0n
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("let*"),
        [
          [sym("off"), sym("i64"), [sym("shl"), [sym("-"), sym("which"), 43n], 3n]],
          [sym("p"), sym("i64"), [sym("+"), [sym("sym-addr"), "acr_uring_p3_stats"], sym("off")]],
          [
            sym("ws"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0n]
          ],
          [
            sym("nw"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0n]
          ]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let*"),
            [
              [sym("retired"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]],
              [sym("n"), sym("i64"), sym("retired")],
              [sym("i"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("and"), [sym("!="), sym("ws"), 0n], [sym("<"), sym("i"), sym("nw")]],
              [
                sym("let"),
                [[sym("sb"), sym("i64"), [sym("+"), sym("ws"), [sym("shl"), sym("i"), 7n]]]],
                [sym("call-void"), "rt_spin_lock", sym("sb")],
                [
                  sym("let"),
                  [[sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]]],
                  [
                    sym("if"),
                    [sym("!="), sym("r"), 0n],
                    [
                      sym("set!"),
                      sym("n"),
                      [
                        sym("+"),
                        sym("n"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("r"), 4352n]], sym("off")]
                      ]
                    ]
                  ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("sb")]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("retired"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]],
              [sym("ret"), sym("n")]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_p3_probe",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("apple"), [sym("ret"), 0n]],
        [sym("android"), [sym("ret"), 0n]],
        [sym("acr-lib"), [sym("ret"), 0n]],
        [
          sym("portable"),
          [
            sym("let*"),
            [
              [
                sym("zc"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_acr_parse_env_u64",
                  [sym("val->i64"), [sym("data"), "acr_d_env_uring_send_zc"]],
                  24n,
                  0n,
                  0n,
                  1n
                ]
              ],
              [
                sym("udp"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_acr_parse_env_u64",
                  [sym("val->i64"), [sym("data"), "acr_d_env_uring_udp_mshot"]],
                  26n,
                  0n,
                  0n,
                  1n
                ]
              ]
            ],
            [sym("if"), [sym("=="), [sym("or"), sym("zc"), sym("udp")], 0n], [sym("ret"), 0n]],
            [sym("tailcall"), "rt_acr_p3_probe_requested", sym("zc"), sym("udp")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_p3_probe_requested",
      [[sym("zc"), sym("i64")], [sym("udp"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("r"), sym("i64"), [sym("call"), "rt_acr_uring_open", 1n, 12800n]],
          [sym("probe"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 400n]]],
          [sym("bits"), sym("i64"), 0n]
        ],
        [sym("if"), [sym("=="), sym("r"), 0n], [sym("ret"), 0n]],
        [sym("memset"), [sym("i64->ptr"), sym("probe")], 0n, 400n],
        [
          sym("if"),
          [
            sym(">="),
            [
              sym("call"),
              "rt_acr_sys_io_uring_register",
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 0n],
              8n,
              sym("probe"),
              48n
            ],
            0n
          ],
          [
            sym("progn"),
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("zc"), 0n],
                [
                  sym("!="),
                  [
                    sym("and"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("probe")], 394n]],
                    1n
                  ],
                  0n
                ]
              ],
              [sym("set!"), sym("bits"), 4n]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("udp"), 0n],
                [
                  sym("!="),
                  [
                    sym("and"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("probe")], 98n]],
                    1n
                  ],
                  0n
                ],
                [sym("!="), [sym("call"), "rt_acr_uring_enable_locked", sym("r")], 0n],
                [sym("!="), [sym("call"), "rt_acr_udp_probe", sym("r")], 0n]
              ],
              [sym("set!"), sym("bits"), [sym("or"), sym("bits"), 2n]]
            ]
          ]
        ],
        [sym("call-void"), "rt_acr_uring_dispose", sym("r")],
        [sym("ret"), sym("bits")]
      ]
    ]
  ];
}

/** Emit the UDP provided-buffer group, separate from the TCP group's 4 KiB buffers. */
export function xaAcrUdpRingRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_udp_ring_setup",
      [[sym("r"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("old"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4280n]]],
        [
          sym("if"),
          [sym("!="), sym("old"), 0n],
          [sym("ret"), [sym("if"), [sym("<"), sym("old"), 0n], 0n, 1n]]
        ]
      ],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4280n, -1n],
      [
        sym("let"),
        [[sym("br"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 4096n, 3n, 34n, -1n, 0n]]],
        [sym("if"), [sym("<="), sym("br"), 0n], [sym("ret"), 0n]],
        [
          sym("let"),
          [
            [sym("base"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 17825792n, 3n, 34n, -1n, 0n]],
            [sym("reg"), sym("ptr"), [sym("alloca"), 40n]],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("<="), sym("base"), 0n],
            [sym("progn"), [sym("sys-void"), sym("munmap"), sym("br"), 4096n], [sym("ret"), 0n]]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), 256n],
            [
              sym("let"),
              [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("br"), [sym("shl"), sym("i"), 4n]]]]],
              [sym("store"), sym("i64"), sym("p"), 0n, [sym("+"), sym("base"), [sym("*"), sym("i"), 69632n]]],
              [sym("store"), sym("i32"), sym("p"), 8n, [sym("trunc"), sym("i32"), 69632n]],
              [sym("store"), sym("i16"), sym("p"), 12n, [sym("trunc"), sym("i16"), sym("i")]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("store-rel"), sym("i16"), [sym("i64->ptr"), sym("br")], 14n, [sym("trunc"), sym("i16"), 256n]],
          [sym("memset"), sym("reg"), 0n, 40n],
          [sym("store"), sym("i64"), sym("reg"), 0n, sym("br")],
          [sym("store"), sym("i32"), sym("reg"), 8n, [sym("trunc"), sym("i32"), 256n]],
          [sym("store"), sym("i16"), sym("reg"), 12n, [sym("trunc"), sym("i16"), 2n]],
          [
            sym("if"),
            [
              sym("<"),
              [
                sym("call"),
                "rt_acr_sys_io_uring_register",
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 0n],
                22n,
                [sym("ptr->i64"), sym("reg")],
                1n
              ],
              0n
            ],
            [
              sym("progn"),
              [sym("sys-void"), sym("munmap"), sym("base"), 17825792n],
              [sym("sys-void"), sym("munmap"), sym("br"), 4096n],
              [sym("ret"), 0n]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4288n, sym("base")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4296n, 256n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4280n, sym("br")],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_recycle",
      [[sym("r"), sym("i64")], [sym("bid"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("br"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4280n]]
          ],
          [sym("tail"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4296n]],
          [
            sym("p"),
            sym("ptr"),
            [
              sym("i64->ptr"),
              [sym("+"), [sym("ptr->i64"), sym("br")], [sym("shl"), [sym("and"), sym("tail"), 255n], 4n]]
            ]
          ]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("p"),
          0n,
          [
            sym("+"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4288n],
            [sym("*"), sym("bid"), 69632n]
          ]
        ],
        [sym("store"), sym("i32"), sym("p"), 8n, [sym("trunc"), sym("i32"), 69632n]],
        [sym("store"), sym("i16"), sym("p"), 12n, [sym("trunc"), sym("i16"), sym("bid")]],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("r")],
          4296n,
          [sym("and"), [sym("+"), sym("tail"), 1n], 65535n]
        ],
        [
          sym("store-rel"),
          sym("i16"),
          sym("br"),
          14n,
          [sym("trunc"), sym("i16"), [sym("+"), sym("tail"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_sqe",
      [[sym("r"), sym("i64")], [sym("fd"), sym("i64")], [sym("msg"), sym("i64")], [sym("id"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("and"),
          [
            sym(">="),
            [sym("call"), "rt_acr_uring_pending", sym("r")],
            [sym("call"), "rt_acr_uring_batch_limit", sym("r")]
          ],
          [sym("=="), [sym("call"), "rt_acr_uring_flush_locked", sym("r")], 0n]
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("let*"),
        [
          [
            sym("st"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 64n]]
          ],
          [sym("seq"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 0n]]],
          [
            sym("slot"),
            sym("i64"),
            [sym("and"), sym("seq"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 80n]]
          ],
          [
            sym("p"),
            sym("ptr"),
            [
              sym("i64->ptr"),
              [
                sym("+"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 24n],
                [sym("shl"), sym("slot"), 6n]
              ]
            ]
          ]
        ],
        [sym("memset"), sym("p"), 0n, 64n],
        [sym("store"), sym("i64"), sym("p"), 0n, [sym("or"), 139274n, [sym("shl"), sym("fd"), 32n]]],
        [sym("store"), sym("i64"), sym("p"), 16n, sym("msg")],
        [sym("store"), sym("i32"), sym("p"), 24n, [sym("trunc"), sym("i32"), 1n]],
        [sym("store"), sym("i64"), sym("p"), 32n, sym("id")],
        [sym("store"), sym("i16"), sym("p"), 40n, [sym("trunc"), sym("i16"), 2n]],
        [
          sym("store"),
          sym("i32"),
          [
            sym("i64->ptr"),
            [
              sym("+"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 72n],
              [sym("shl"), sym("slot"), 2n]
            ]
          ],
          0n,
          [sym("trunc"), sym("i32"), sym("slot")]
        ],
        [
          sym("store-rel"),
          sym("i32"),
          sym("st"),
          0n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("seq"), 1n]]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_ring_dispose",
      [[sym("r"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4256n]],
          [sym("br"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4280n]],
          [sym("idx"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4272n]]
        ],
        [
          sym("while"),
          [sym("!="), sym("a"), 0n],
          [
            sym("let"),
            [[sym("next"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 0n]]],
            [sym("call-void"), "rt_acr_udp_release_msg", sym("a")],
            [sym("call-void"), "rt_acr_udp_free_fifo", sym("a")],
            [sym("set!"), sym("a"), sym("next")]
          ]
        ],
        [sym("if"), [sym("!="), sym("idx"), 0n], [sym("sys-void"), sym("munmap"), sym("idx"), 524288n]],
        [
          sym("if"),
          [
            sym("and"),
            [sym(">"), sym("br"), 0n],
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4264n], 0n]
          ],
          [
            sym("progn"),
            [
              sym("sys-void"),
              sym("munmap"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4288n],
              17825792n
            ],
            [sym("sys-void"), sym("munmap"), sym("br"), 4096n]
          ]
        ]
      ]
    ]
  ];
}

/** Emit a live loopback probe so kernels with only single-shot RECVMSG retain readiness I/O. */
export function xaAcrUdpProbeRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_udp_probe",
      [[sym("r"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), 2n, 526338n, 0n]]],
        [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), 0n]],
        [
          sym("let"),
          [[sym("ok"), sym("i64"), [sym("call"), "rt_acr_udp_probe_fd", sym("r"), sym("fd")]]],
          [sym("sys-void"), sym("close"), sym("fd")],
          [sym("ret"), sym("ok")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_probe_fd",
      [[sym("r"), sym("i64")], [sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("sa"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
          [sym("alen"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("sa")],
          0n,
          [sym("or"), 2n, [sym("shl"), 16777343n, 32n]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 8n, 0n],
        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("alen")], 0n, [sym("trunc"), sym("i32"), 16n]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<"), [sym("sys"), sym("bind"), sym("fd"), sym("sa"), 16n], 0n],
            [sym("<"), [sym("call"), "rt_acr_sys_getsockname", sym("fd"), sym("sa"), sym("alen")], 0n],
            [sym("!="), [sym("sys"), sym("sendto"), sym("fd"), sym("sa"), 1n, 16448n, sym("sa"), 16n], 1n],
            [sym("=="), [sym("call"), "rt_acr_udp_ring_setup", sym("r")], 0n]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("let"),
          [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 4096n, 3n, 34n, -1n, 0n]]],
          [sym("if"), [sym("<="), sym("m"), 0n], [sym("ret"), 0n]],
          [sym("store"), sym("i32"), [sym("i64->ptr"), sym("m")], 8n, [sym("trunc"), sym("i32"), 28n]],
          [
            sym("let"),
            [[sym("bits"), sym("i64"), 0n], [sym("i"), sym("i64"), 0n]],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_acr_udp_sqe", sym("r"), sym("fd"), sym("m"), 1n], 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_acr_uring_submit_wait", sym("r"), 1n, 100000000n],
                [sym("set!"), sym("bits"), [sym("call"), "rt_acr_udp_probe_cq", sym("r"), 0n]],
                [
                  sym("if"),
                  [sym("=="), [sym("and"), sym("bits"), 2n], 0n],
                  [
                    sym("if"),
                    [sym("!="), [sym("call"), "rt_acr_uring_put_locked", sym("r"), 14n, -1n, 1n, 2n], 0n],
                    [
                      sym("while"),
                      [sym("and"), [sym("<"), sym("i"), 3n], [sym("=="), [sym("and"), sym("bits"), 2n], 0n]],
                      [
                        sym("call-void"),
                        "rt_acr_uring_submit_wait",
                        sym("r"),
                        [sym("call"), "rt_acr_uring_pending", sym("r")],
                        10000000n
                      ],
                      [sym("set!"), sym("bits"), [sym("call"), "rt_acr_udp_probe_cq", sym("r"), sym("bits")]],
                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("bits"), 2n], 0n],
              [sym("sys-void"), sym("munmap"), sym("m"), 4096n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4264n, 1n]
            ],
            [sym("ret"), [sym("if"), [sym("=="), sym("bits"), 3n], 1n, 0n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_probe_cq",
      [[sym("r"), sym("i64")], [sym("bits0"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("ch"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 96n]]
          ],
          [sym("h"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("ch"), 0n]]],
          [
            sym("end"),
            sym("i64"),
            [
              sym("zext"),
              sym("i64"),
              [
                sym("load-acq"),
                sym("i32"),
                [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 104n]],
                0n
              ]
            ]
          ],
          [sym("cq"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 112n]],
          [sym("bits"), sym("i64"), sym("bits0")]
        ],
        [
          sym("while"),
          [sym("!="), sym("h"), sym("end")],
          [
            sym("let"),
            [
              [
                sym("p"),
                sym("ptr"),
                [
                  sym("i64->ptr"),
                  [
                    sym("+"),
                    sym("cq"),
                    [
                      sym("shl"),
                      [sym("and"), sym("h"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 120n]],
                      4n
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), sym("p"), 0n], 1n],
              [
                sym("let"),
                [[sym("flags"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 12n]]]],
                [
                  sym("if"),
                  [sym("=="), [sym("and"), sym("flags"), 2n], 0n],
                  [sym("set!"), sym("bits"), [sym("or"), sym("bits"), 2n]]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("=="), [sym("and"), sym("flags"), 3n], 3n],
                    [sym(">="), [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 8n]], 45n]
                  ],
                  [sym("set!"), sym("bits"), [sym("or"), sym("bits"), 1n]]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("h"), [sym("and"), [sym("+"), sym("h"), 1n], 4294967295n]]
        ],
        [sym("store-rel"), sym("i32"), sym("ch"), 0n, [sym("trunc"), sym("i32"), sym("h")]],
        [sym("ret"), sym("bits")]
      ]
    ]
  ];
}

/** Emit the issuer's bounded drain before it destroys a Phase 3 ring. */
export function xaAcrP3RetireRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_p3_discard_sq",
      [[sym("r"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("and"),
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4240n], 0n],
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4256n], 0n]
        ],
        [sym("ret")]
      ],
      [
        sym("let*"),
        [
          [
            sym("head"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 56n]]
          ],
          [
            sym("tail"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 64n]]
          ],
          [sym("i"), sym("i64"), [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("head"), 0n]]],
          [sym("end"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("tail"), 0n]]]
        ],
        [
          sym("while"),
          [sym("!="), sym("i"), sym("end")],
          [
            sym("let*"),
            [
              [
                sym("slot"),
                sym("i64"),
                [sym("and"), sym("i"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 80n]]
              ],
              [
                sym("p"),
                sym("ptr"),
                [
                  sym("i64->ptr"),
                  [
                    sym("+"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 24n],
                    [sym("shl"), sym("slot"), 6n]
                  ]
                ]
              ],
              [sym("op"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0n]]],
              [sym("id"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 32n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("op"), 47n],
              [sym("call"), "rt_acr_zc_cqe", sym("r"), sym("id"), -125n, 0n]
            ],
            [
              sym("if"),
              [sym("=="), sym("op"), 10n],
              [
                sym("let"),
                [
                  [
                    sym("a"),
                    sym("i64"),
                    [
                      sym("call"),
                      "rt_acr_udp_cqe_record",
                      sym("r"),
                      [sym("-"), [sym("and"), sym("id"), 131071n], 1n],
                      sym("id")
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("a"), 0n],
                  [
                    sym("progn"),
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("a")],
                      32n,
                      [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n], 12n]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n, 0n],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("r")],
                      4264n,
                      [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4264n], 1n]
                    ],
                    [sym("call-void"), "rt_acr_p3_stat", sym("r"), 46n, -1n]
                  ]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("and"), [sym("+"), sym("i"), 1n], 4294967295n]]
        ],
        [sym("store-rel"), sym("i32"), sym("tail"), 0n, [sym("load-acq"), sym("i32"), sym("head"), 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_p3_cancel",
      [
        [sym("sb"), sym("i64")],
        [sym("r"), sym("i64")],
        [sym("id"), sym("i64")],
        [sym("wake0"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("head"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 56n]],
          [sym("tail"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 64n]],
          [
            sym("seq"),
            sym("i64"),
            [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("head")], 0n]]
          ],
          [sym("wake"), sym("i64"), sym("wake0")],
          [sym("retry"), sym("i64"), 0n]
        ],
        [
          sym("call-void"),
          "rt_acr_uring_sqe",
          sym("r"),
          sym("seq"),
          14n,
          -1n,
          sym("id"),
          [sym("xor"), sym("id"), -1n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("r")],
          256n,
          [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 256n], 1n]
        ],
        [
          sym("store-rel"),
          sym("i32"),
          [sym("i64->ptr"), sym("tail")],
          0n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("seq"), 1n]]
        ],
        [
          sym("while"),
          [
            sym("and"),
            [sym("<"), sym("retry"), 4n],
            [sym("!="), [sym("call"), "rt_acr_uring_pending", sym("r")], 0n]
          ],
          [sym("call"), "rt_acr_uring_enter", sym("r"), 1n, 0n, 1n, 0n, 0n],
          [
            sym("set!"),
            sym("wake"),
            [sym("call"), "rt_acr_uring_harvest_locked", sym("sb"), sym("r"), sym("wake")]
          ],
          [sym("set!"), sym("retry"), [sym("+"), sym("retry"), 1n]]
        ],
        [
          sym("store-rel"),
          sym("i32"),
          [sym("i64->ptr"), sym("tail")],
          0n,
          [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("head")], 0n]
        ],
        [sym("ret"), sym("wake")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_p3_cancel_writes",
      [[sym("sb"), sym("i64")], [sym("r"), sym("i64")], [sym("wake0"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4240n]],
          [sym("wake"), sym("i64"), sym("wake0")]
        ],
        [
          sym("while"),
          [sym("!="), sym("p"), 0n],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 16n], 1n], 0n],
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 24n], 0n]
            ],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 24n, 1n],
              [
                sym("set!"),
                sym("wake"),
                [
                  sym("call"),
                  "rt_acr_p3_cancel",
                  sym("sb"),
                  sym("r"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n],
                  sym("wake")
                ]
              ],
              [sym("set!"), sym("p"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4240n]]
            ],
            [sym("set!"), sym("p"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]]
          ]
        ],
        [sym("ret"), sym("wake")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_p3_retire",
      [[sym("sb"), sym("i64")], [sym("r"), sym("i64")], [sym("wake0"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("and"),
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4240n], 0n],
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4264n], 0n]
        ],
        [sym("progn"), [sym("call-void"), "rt_acr_udp_spill_all", sym("r")], [sym("ret"), sym("wake0")]]
      ],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4304n, 1n],
      [
        sym("if"),
        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4312n], 0n],
        [sym("progn"), [sym("call-void"), "rt_acr_udp_spill_all", sym("r")], [sym("ret"), sym("wake0")]]
      ],
      [
        sym("let"),
        [
          [sym("a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4256n]],
          [sym("wake"), sym("i64"), sym("wake0")],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("!="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n],
          [
            sym("set!"),
            sym("wake"),
            [sym("call"), "rt_acr_uring_harvest_locked", sym("sb"), sym("r"), sym("wake")]
          ]
        ],
        [
          sym("set!"),
          sym("wake"),
          [sym("call"), "rt_acr_p3_cancel_writes", sym("sb"), sym("r"), sym("wake")]
        ],
        [
          sym("while"),
          [sym("!="), sym("a"), 0n],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n], 1n], 0n],
            [
              sym("set!"),
              sym("wake"),
              [
                sym("call"),
                "rt_acr_p3_cancel",
                sym("sb"),
                sym("r"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n],
                sym("wake")
              ]
            ]
          ],
          [sym("set!"), sym("a"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 0n]]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), 8n],
          [
            sym("if"),
            [sym("!="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n],
            [
              sym("set!"),
              sym("wake"),
              [sym("call"), "rt_acr_uring_harvest_locked", sym("sb"), sym("r"), sym("wake")]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4240n], 0n],
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4264n], 0n]
            ],
            [sym("break")]
          ],
          [sym("call-void"), "rt_acr_uring_wait", sym("r"), 10000000n],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n],
          [
            sym("set!"),
            sym("wake"),
            [sym("call"), "rt_acr_uring_harvest_locked", sym("sb"), sym("r"), sym("wake")]
          ]
        ],
        [sym("call-void"), "rt_acr_udp_spill_all", sym("r")],
        [sym("ret"), sym("wake")]
      ]
    ]
  ];
}

/** Emit ring creation, per-shard ring setup, queue reset and deferred ring enable. */
// local
function xaAcrReactorUringSetupRoutines(): unknown {
  return [[sym("routine"), "rt_acr_uring_open", [[sym("$x7"), sym("multi"), sym("mode")]], sym("i64"), [
    sym("$x8"),
    [
      sym("test_gen"),
      [
        sym("call"),
        "rt_acr_parse_env_u64",
        [sym("val->i64"), [sym("data"), "acr_d_env_uring_test_gen"]],
        25n,
        0n,
        0n,
        2147483646n
      ],
      sym("test_fail"),
      [
        sym("call"),
        "rt_acr_parse_env_u64",
        [sym("val->i64"), [sym("data"), "acr_d_env_uring_test_fail"]],
        32n,
        0n,
        0n,
        2147483646n
      ],
      sym("p"),
      [sym("ptr->i64"), [sym("alloca"), 120n]],
      sym("probe"),
      [sym("ptr->i64"), [sym("alloca"), 136n]],
      sym("ops"),
      [sym("$x12"), sym("multi"), 15n, 8n],
      sym("i"),
      0n
    ],
    [
      sym("while"),
      [sym("<"), sym("i"), 120n],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], sym("i"), 0n],
      [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
    ],
    [
      sym("if"),
      [sym("!="), sym("mode"), 0n],
      [
        sym("store"),
        sym("i32"),
        [sym("i64->ptr"), sym("p")],
        8n,
        [sym("trunc"), sym("i32"), [sym("or"), sym("mode"), 64n]]
      ]
    ],
    [
      sym("$x8"),
      [
        sym("fd"),
        [sym("call"), "rt_acr_sys_io_uring_setup", 256n, sym("p")],
        sym("feat"),
        [sym("$x29"), [sym("i64->ptr"), sym("p")], 20n]
      ],
      [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), 0n]],
      [sym("set!"), sym("i"), 0n],
      [
        sym("while"),
        [sym("<"), sym("i"), [sym("+"), 16n, [sym("shl"), sym("ops"), 3n]]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("probe")], sym("i"), 0n],
        [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
      ],
      [
        sym("$x8"),
        [
          sym("cancel"),
          [sym("-"), sym("ops"), 1n],
          sym("off"),
          [sym("+"), 16n, [sym("shl"), sym("cancel"), 3n]]
        ],
        [
          sym("$x11"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("feat"), 258n], 258n],
            [
              sym("<"),
              [sym("call"), "rt_acr_sys_io_uring_register", sym("fd"), 8n, sym("probe"), sym("ops")],
              0n
            ],
            [sym("<"), [sym("$x5"), [sym("i64->ptr"), sym("probe")], 1n], sym("ops")],
            [sym("!="), [sym("$x5"), [sym("i64->ptr"), sym("probe")], 64n], 6n],
            [sym("!="), [sym("$x5"), [sym("i64->ptr"), sym("probe")], sym("off")], sym("cancel")],
            [
              sym("=="),
              [
                sym("and"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("probe")], 66n]],
                1n
              ],
              0n
            ],
            [
              sym("=="),
              [
                sym("and"),
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("load"), sym("i16"), [sym("i64->ptr"), sym("probe")], [sym("+"), sym("off"), 2n]]
                ],
                1n
              ],
              0n
            ],
            [
              sym("and"),
              [sym("=="), sym("mode"), 0n],
              [sym("<"), [sym("call"), "rt_acr_sys_io_uring_enter", sym("fd"), 0n, 0n, 0n, 0n, 0n], 0n]
            ]
          ],
          [sym("sys-void"), sym("close"), sym("fd")],
          [sym("ret"), 0n]
        ]
      ],
      [
        sym("$x8"),
        [
          sym("ne"),
          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 0n]],
          sym("nc"),
          [sym("$x29"), [sym("i64->ptr"), sym("p")], 4n],
          sym("arr"),
          [sym("$x29"), [sym("i64->ptr"), sym("p")], 64n],
          sym("cqe"),
          [sym("$x29"), [sym("i64->ptr"), sym("p")], 100n],
          sym("sl"),
          [sym("+"), sym("arr"), [sym("*"), sym("ne"), 4n]],
          sym("cl"),
          [sym("+"), sym("cqe"), [sym("*"), sym("nc"), 16n]],
          sym("one"),
          [sym("and"), sym("feat"), 1n],
          sym("slen"),
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("one"), 0n], [sym(">"), sym("cl"), sym("sl")]],
            sym("cl"),
            sym("sl")
          ],
          sym("elen"),
          [sym("*"), sym("ne"), 64n],
          sym("r"),
          0n
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<="), sym("ne"), 0n],
            [sym(">"), sym("ne"), 256n],
            [sym("!="), [sym("and"), sym("ne"), [sym("-"), sym("ne"), 1n]], 0n],
            [sym("<"), sym("nc"), sym("ne")],
            [sym("!="), [sym("and"), sym("nc"), [sym("-"), sym("nc"), 1n]], 0n]
          ],
          [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), 0n]]
        ],
        [sym("set!"), sym("r"), [sym("sys"), sym("mmap"), 0n, 8192n, 3n, 34n, -1n, 0n]],
        [
          sym("if"),
          [sym("<="), sym("r"), 0n],
          [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), 0n]]
        ],
        [
          sym("$x3"),
          [sym("i64->ptr"), sym("r")],
          0n,
          sym("fd"),
          32n,
          sym("slen"),
          40n,
          sym("cl"),
          48n,
          sym("elen"),
          224n,
          [sym("+"), sym("r"), 384n],
          232n,
          [sym("if"), [sym("=="), sym("mode"), 0n], 1n, 0n],
          240n,
          sym("mode")
        ],
        [
          sym("$x12"),
          [sym("and"), sym("mode"), 8192n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("r")],
            4184n,
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_batch_on"]], 0n]
          ]
        ],
        [
          sym("$x9"),
          [sym("sq"), [sym("sys"), sym("mmap"), 0n, sym("slen"), 3n, 1n, sym("fd"), 0n]],
          [
            sym("$x11"),
            [sym("<="), sym("sq"), 0n],
            [sym("call-void"), "rt_acr_uring_dispose", sym("r")],
            [sym("ret"), 0n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 8n, sym("sq")],
          [
            sym("$x9"),
            [
              sym("cq"),
              [
                sym("$x12"),
                sym("one"),
                sym("sq"),
                [sym("sys"), sym("mmap"), 0n, sym("cl"), 3n, 1n, sym("fd"), 134217728n]
              ]
            ],
            [
              sym("$x11"),
              [sym("<="), sym("cq"), 0n],
              [sym("call-void"), "rt_acr_uring_dispose", sym("r")],
              [sym("ret"), 0n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 16n, sym("cq")],
            [
              sym("$x9"),
              [sym("es"), [sym("sys"), sym("mmap"), 0n, sym("elen"), 3n, 1n, sym("fd"), 268435456n]],
              [
                sym("$x11"),
                [sym("<="), sym("es"), 0n],
                [sym("call-void"), "rt_acr_uring_dispose", sym("r")],
                [sym("ret"), 0n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 24n, sym("es")]
            ]
          ],
          [
            sym("$x8"),
            [
              sym("cq"),
              [sym("$x6"), sym("r"), 16n],
              sym("sm"),
              [
                sym("$x29"),
                [sym("i64->ptr"), [sym("+"), sym("sq"), [sym("$x29"), [sym("i64->ptr"), sym("p")], 48n]]],
                0n
              ],
              sym("cm"),
              [
                sym("$x29"),
                [sym("i64->ptr"), [sym("+"), sym("cq"), [sym("$x29"), [sym("i64->ptr"), sym("p")], 88n]]],
                0n
              ]
            ],
            [
              sym("$x11"),
              [
                sym("or"),
                [sym("!="), sym("sm"), [sym("-"), sym("ne"), 1n]],
                [sym("!="), sym("cm"), [sym("-"), sym("nc"), 1n]],
                [
                  sym("!="),
                  [
                    sym("$x29"),
                    [sym("i64->ptr"), [sym("+"), sym("sq"), [sym("$x29"), [sym("i64->ptr"), sym("p")], 52n]]],
                    0n
                  ],
                  sym("ne")
                ],
                [
                  sym("!="),
                  [
                    sym("$x29"),
                    [sym("i64->ptr"), [sym("+"), sym("cq"), [sym("$x29"), [sym("i64->ptr"), sym("p")], 92n]]],
                    0n
                  ],
                  sym("nc")
                ]
              ],
              [sym("call-void"), "rt_acr_uring_dispose", sym("r")],
              [sym("ret"), 0n]
            ],
            [
              sym("$x3"),
              [sym("i64->ptr"), sym("r")],
              56n,
              [sym("+"), sym("sq"), [sym("$x29"), [sym("i64->ptr"), sym("p")], 40n]],
              64n,
              [sym("+"), sym("sq"), [sym("$x29"), [sym("i64->ptr"), sym("p")], 44n]],
              168n,
              [sym("+"), sym("sq"), [sym("$x29"), [sym("i64->ptr"), sym("p")], 56n]],
              72n,
              [sym("+"), sym("sq"), sym("arr")],
              80n,
              sym("sm"),
              88n,
              sym("ne"),
              96n,
              [sym("+"), sym("cq"), [sym("$x29"), [sym("i64->ptr"), sym("p")], 80n]],
              104n,
              [sym("+"), sym("cq"), [sym("$x29"), [sym("i64->ptr"), sym("p")], 84n]],
              112n,
              [sym("+"), sym("cq"), sym("cqe")],
              120n,
              sym("cm"),
              136n,
              [sym("+"), sym("cq"), [sym("$x29"), [sym("i64->ptr"), sym("p")], 96n]]
            ]
          ],
          [sym("$x3"), [sym("i64->ptr"), sym("r")], 128n, sym("test_gen"), 160n, sym("test_fail")],
          [sym("ret"), sym("r")]
        ]
      ]
    ]
  ]], [
    sym("routine"),
    "rt_acr_uring_init_shards",
    [[sym("$x7"), sym("shards"), sym("ns")]],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [[sym("i"), sym("i64"), 0n]],
      [
        sym("while"),
        [sym("<"), sym("i"), sym("ns")],
        [
          sym("$x9"),
          [sym("ring"), [sym("call"), "rt_acr_uring_open", 0n, 0n]],
          [
            sym("$x13"),
            sym("ring"),
            [
              sym("progn"),
              [
                sym("while"),
                [sym(">"), sym("i"), 0n],
                [sym("set!"), sym("i"), [sym("-"), sym("i"), 1n]],
                [
                  sym("$x9"),
                  [sym("sb"), [sym("+"), sym("shards"), [sym("shl"), sym("i"), 7n]]],
                  [sym("call-void"), "rt_acr_uring_dispose", [sym("$x6"), sym("sb"), 40n]],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 40n, 0n]
                ]
              ],
              [sym("ret")]
            ]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("shards"), [sym("shl"), sym("i"), 7n]]],
            40n,
            sym("ring")
          ]
        ],
        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
      ]
    ]
  ], [
    sym("routine"),
    "rt_acr_uring_queue_locked",
    [[sym("$x7"), sym("sb"), sym("w")]],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard")],
    [
      sym("$x9"),
      [sym("last"), [sym("$x6"), sym("sb"), 56n]],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 96n, 0n],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 56n, sym("w")],
      [
        sym("$x13"),
        sym("last"),
        [
          sym("progn"),
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n, sym("w")],
          [sym("call-void"), "rt_acr_uring_kick", sym("sb")]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("last")], 96n, sym("w")]
      ]
    ]
  ], [
    sym("routine"),
    "rt_acr_uring_enable_locked",
    [[sym("r"), sym("i64")]],
    sym("i64"),
    [sym("$x12"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 232n], [sym("ret"), 1n]],
    [
      sym("$x9"),
      [sym("rc"), [sym("call"), "rt_acr_sys_io_uring_register", [sym("$x6"), sym("r"), 0n], 12n, 0n, 0n]],
      [
        sym("$x11"),
        [sym("<"), sym("rc"), 0n],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n],
        [sym("ret"), 0n]
      ]
    ],
    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 232n, 1n],
    [sym("ret"), 1n]
  ]];
}

/** Emit ring mode probing, SQE reservation, flushing and the overflow SQ queue. */
// local
function xaAcrReactorUringQueueRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_uring_probe_mode",
      [[sym("mode"), sym("i64")]],
      sym("i64"),
      [
        sym("impl"),
        [sym("apple"), [sym("ret"), 0n]],
        [sym("android"), [sym("ret"), 0n]],
        [
          sym("portable"),
          [
            sym("$x9"),
            [sym("r"), [sym("call"), "rt_acr_uring_open", 1n, sym("mode")], sym("ok"), 0n],
            [sym("if"), [sym("=="), sym("r"), 0n], [sym("ret"), 0n]],
            [
              sym("$x9"),
              [
                sym("ev"),
                [
                  sym("$x12"),
                  [sym("call"), "rt_acr_uring_enable_locked", sym("r")],
                  [sym("call"), "rt_acr_sys_eventfd2", 1n, 526336n],
                  -1n
                ]
              ],
              [
                sym("if"),
                [sym(">="), sym("ev"), 0n],
                [
                  sym("let"),
                  [[sym("ts"), sym("ptr"), [sym("alloca"), 16n]], [sym("arg"), sym("ptr"), [sym("alloca"), 24n]]],
                  [sym("call-void"), "rt_acr_uring_sqe", sym("r"), 0n, 6n, sym("ev"), 4294967297n, 1n],
                  [
                    sym("store-rel"),
                    sym("i32"),
                    [sym("i64->ptr"), [sym("$x6"), sym("r"), 64n]],
                    0n,
                    [sym("trunc"), sym("i32"), 1n]
                  ],
                  [sym("$x3"), sym("ts"), 0n, 0n, 8n, 100000000n],
                  [sym("$x3"), sym("arg"), 0n, 0n, 8n, 0n, 16n, [sym("ptr->i64"), sym("ts")]],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [
                        sym(">="),
                        [
                          sym("call"),
                          "rt_acr_sys_io_uring_enter",
                          [sym("$x6"), sym("r"), 0n],
                          1n,
                          1n,
                          9n,
                          [sym("ptr->i64"), sym("arg")],
                          24n
                        ],
                        0n
                      ],
                      [
                        sym("!="),
                        [
                          sym("load-acq"),
                          sym("i32"),
                          [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 104n]],
                          0n
                        ],
                        [sym("trunc"), sym("i32"), 0n]
                      ]
                    ],
                    [
                      sym("let"),
                      [[sym("c"), sym("ptr"), [sym("i64->ptr"), [sym("$x6"), sym("r"), 112n]]]],
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [sym("=="), [sym("load"), sym("i64"), sym("c"), 0n], 1n],
                          [
                            sym("!="),
                            [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("c"), 12n]], 2n],
                            0n
                          ]
                        ],
                        [sym("set!"), sym("ok"), 1n]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("call-void"), "rt_acr_uring_dispose", sym("r")],
              [sym("if"), [sym(">="), sym("ev"), 0n], [sym("sys-void"), sym("close"), sym("ev")]]
            ],
            [sym("ret"), sym("ok")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_choose_mode",
      null,
      sym("i64"),
      [
        sym("$x14"),
        [
          sym("and"),
          [
            sym("!="),
            [
              sym("call"),
              "rt_acr_parse_env_u64",
              [sym("val->i64"), [sym("data"), "acr_d_env_uring_defer"]],
              25n,
              1n,
              0n,
              1n
            ],
            0n
          ],
          [sym("!="), [sym("call"), "rt_acr_uring_probe_mode", 12800n], 0n]
        ],
        12801n
      ],
      [sym("$x12"), [sym("call"), "rt_acr_uring_probe_mode", 768n], [sym("ret"), 769n]],
      [sym("ret"), [sym("call"), "rt_acr_uring_probe_mode", 0n]]
    ],
    [
      sym("routine"),
      "rt_acr_uring_probe_multi",
      null,
      sym("i64"),
      [sym("ret"), [sym("$x12"), [sym("call"), "rt_acr_uring_choose_mode"], 1n, 0n]]
    ],
    [
      sym("routine"),
      "rt_acr_uring_put_locked",
      [[sym("$x7"), sym("r"), sym("op"), sym("fd"), sym("arg"), sym("id")]],
      sym("i64"),
      [
        sym("if"),
        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
        [sym("ret"), 0n]
      ],
      [
        sym("if"),
        [
          sym("and"),
          [
            sym(">="),
            [sym("call"), "rt_acr_uring_pending", sym("r")],
            [sym("call"), "rt_acr_uring_batch_limit", sym("r")]
          ],
          [sym("=="), [sym("call"), "rt_acr_uring_flush_locked", sym("r")], 0n]
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("let*"),
        [
          [sym("st"), sym("ptr"), [sym("i64->ptr"), [sym("$x6"), sym("r"), 64n]]],
          [sym("tail"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 0n]]]
        ],
        [
          sym("call-void"),
          "rt_acr_uring_sqe",
          sym("r"),
          sym("tail"),
          sym("op"),
          sym("fd"),
          sym("arg"),
          sym("id")
        ],
        [
          sym("store-rel"),
          sym("i32"),
          sym("st"),
          0n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("tail"), 1n]]
        ],
        [sym("ret"), [sym("+"), sym("tail"), 1n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_pending",
      [[sym("r"), sym("i64")]],
      sym("i64"),
      [
        sym("ret"),
        [
          sym("and"),
          [
            sym("-"),
            [
              sym("zext"),
              sym("i64"),
              [sym("load-acq"), sym("i32"), [sym("i64->ptr"), [sym("$x6"), sym("r"), 64n]], 0n]
            ],
            [
              sym("zext"),
              sym("i64"),
              [sym("load-acq"), sym("i32"), [sym("i64->ptr"), [sym("$x6"), sym("r"), 56n]], 0n]
            ]
          ],
          4294967295n
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_batch_limit",
      [[sym("r"), sym("i64")]],
      sym("i64"),
      [sym("ret"), [sym("$x6"), sym("r"), 88n]]
    ],
    [
      sym("routine"),
      "rt_acr_uring_enter",
      [[sym("$x7"), sym("r"), sym("n"), sym("minc"), sym("flags"), sym("arg"), sym("len")]],
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("rc"),
          [
            sym("call"),
            "rt_acr_sys_io_uring_enter",
            [sym("$x6"), sym("r"), 0n],
            sym("n"),
            sym("minc"),
            sym("flags"),
            sym("arg"),
            sym("len")
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("rc"), -17n],
          [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_eexist"]], 0n, 1n]
        ],
        [sym("ret"), sym("rc")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_flush_locked",
      [[sym("r"), sym("i64")]],
      sym("i64"),
      [
        sym("if"),
        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
        [sym("ret"), 0n]
      ],
      [
        sym("$x9"),
        [sym("n"), [sym("call"), "rt_acr_uring_pending", sym("r")]],
        [
          sym("while"),
          [sym("!="), sym("n"), 0n],
          [
            sym("$x9"),
            [
              sym("rc"),
              [
                sym("call"),
                "rt_acr_uring_enter",
                sym("r"),
                sym("n"),
                0n,
                [sym("if"), [sym(">"), [sym("$x6"), sym("r"), 256n], 0n], 1n, 0n],
                0n,
                0n
              ]
            ],
            [
              sym("$x15"),
              [sym("=="), sym("rc"), -16n],
              sym("rc"),
              [sym("call"), "rt_acr_uring_enter", sym("r"), sym("n"), 0n, 1n, 0n, 0n]
            ],
            [
              sym("$x11"),
              [sym("and"), [sym("<"), sym("rc"), 0n], [sym("!="), sym("rc"), -4n]],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n],
              [sym("ret"), 0n]
            ]
          ],
          [sym("set!"), sym("n"), [sym("call"), "rt_acr_uring_pending", sym("r")]]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_clear_queue",
      [[sym("r"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("first"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("r"), 384n]]],
          [sym("b"), sym("i64"), [sym("load"), sym("i64"), sym("first"), 0n]]
        ],
        [
          sym("while"),
          [sym("!="), sym("b"), 0n],
          [
            sym("$x9"),
            [sym("next"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 0n]],
            [sym("sys-void"), sym("munmap"), sym("b"), 4096n],
            [sym("set!"), sym("b"), sym("next")]
          ]
        ],
        [sym("store"), sym("i64"), sym("first"), 0n, 0n],
        [sym("store-rel"), sym("i64"), sym("first"), 8n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 224n, [sym("+"), sym("r"), 384n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_enqueue_locked",
      [[sym("$x7"), sym("r"), sym("id"), sym("out")]],
      sym("i64"),
      [
        sym("if"),
        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
        [sym("ret"), 0n]
      ],
      [
        sym("$x8"),
        [
          sym("b"),
          [sym("$x6"), sym("r"), 224n],
          sym("n"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 8n]
        ],
        [
          sym("if"),
          [sym("=="), sym("n"), [sym("if"), [sym("=="), sym("b"), [sym("+"), sym("r"), 384n]], 229n, 255n]],
          [
            sym("$x9"),
            [sym("next"), [sym("sys"), sym("mmap"), 0n, 4096n, 3n, 34n, -1n, 0n]],
            [
              sym("$x11"),
              [sym("<="), sym("next"), 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n],
              [sym("ret"), 0n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("b")], 0n, sym("next")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 224n, sym("next")],
            [sym("$x10"), sym("b"), sym("next"), sym("n"), 0n]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("entry"),
              sym("ptr"),
              [sym("i64->ptr"), [sym("+"), [sym("+"), sym("b"), 16n], [sym("shl"), sym("n"), 4n]]]
            ]
          ],
          [sym("$x3"), sym("entry"), 0n, sym("id"), 8n, sym("out")]
        ],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("b")], 8n, [sym("+"), sym("n"), 1n]],
        [
          sym("if"),
          [sym("<"), sym("id"), 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("r")],
            256n,
            [sym("+"), [sym("$x6"), sym("r"), 256n], 1n]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("id"), 0n],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), sym("r")],
            288n,
            [sym("+"), [sym("$x6"), sym("r"), 288n], 1n]
          ]
        ],
        [sym("ret"), 1n]
      ]
    ]
  ];
}

/** Emit submission, cross-thread kicks, eventfd draining and fd unwatch/forget. */
// local
function xaAcrReactorUringSubmitRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_uring_stage_batch_locked",
      [[sym("$x7"), sym("sb"), sym("r")]],
      sym("i64"),
      [
        sym("if"),
        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
        [sym("ret"), 0n]
      ],
      [
        sym("$x9"),
        [
          sym("b"),
          [sym("+"), sym("r"), 384n],
          sym("owner"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n],
          sym("tbl"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]], 0n]
        ],
        [
          sym("while"),
          [sym("!="), sym("b"), 0n],
          [
            sym("$x9"),
            [sym("i"), 0n, sym("n"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 8n]],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("n")],
              [
                sym("let*"),
                [
                  [
                    sym("entry"),
                    sym("ptr"),
                    [sym("i64->ptr"), [sym("+"), [sym("+"), sym("b"), 16n], [sym("shl"), sym("i"), 4n]]]
                  ],
                  [sym("id"), sym("i64"), [sym("load"), sym("i64"), sym("entry"), 0n]]
                ],
                [
                  sym("if"),
                  [sym("<"), sym("id"), 0n],
                  [
                    sym("$x13"),
                    [
                      sym("call"),
                      "rt_acr_uring_put_locked",
                      sym("r"),
                      14n,
                      -1n,
                      [sym("xor"), sym("id"), -1n],
                      sym("id")
                    ],
                    [sym("ret"), 0n]
                  ],
                  [
                    sym("$x12"),
                    [sym("and"), sym("id"), 4611686018427387904n],
                    [
                      sym("$x13"),
                      [
                        sym("call"),
                        "rt_acr_upb_sqe_locked",
                        sym("r"),
                        sym("id"),
                        [sym("load"), sym("i64"), sym("entry"), 8n]
                      ],
                      [sym("ret"), 0n]
                    ],
                    [
                      sym("$x8"),
                      [
                        sym("fd"),
                        [sym("-"), [sym("and"), sym("id"), 131071n], 1n],
                        sym("sp"),
                        [sym("+"), sym("tbl"), [sym("shl"), sym("fd"), 6n]]
                      ],
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [
                            sym("=="),
                            [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 16n], 65535n],
                            sym("owner")
                          ],
                          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n], sym("id")]
                        ],
                        [
                          sym("$x9"),
                          [
                            sym("arg"),
                            [sym("$x28"), [sym("or"), 8219n, [sym("load"), sym("i64"), sym("entry"), 8n]], 32n, 1n]
                          ],
                          [
                            sym("$x13"),
                            [sym("call"), "rt_acr_uring_put_locked", sym("r"), 6n, sym("fd"), sym("arg"), sym("id")],
                            [sym("ret"), 0n]
                          ],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 48n, 1n],
                          [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("r")],
                            264n,
                            [sym("+"), [sym("$x6"), sym("r"), 264n], 1n]
                          ]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ]
          ],
          [sym("set!"), sym("b"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 0n]]
        ],
        [sym("call-void"), "rt_acr_uring_clear_queue", sym("r")],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_submit_locked",
      [[sym("$x7"), sym("sb"), sym("r")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("tk"), [sym("$x6"), sym("r"), 288n]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), [sym("call"), "rt_acr_uring_stage_batch_locked", sym("sb"), sym("r")], 0n],
            [sym("=="), [sym("call"), "rt_acr_uring_flush_locked", sym("r")], 0n]
          ],
          [sym("ret"), 0n]
        ],
        [sym("tailcall"), "rt_acr_uring_drain_locked", sym("r"), sym("tk")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_poll_submit_locked",
      [[sym("$x7"), sym("sb"), sym("r")]],
      sym("i64"),
      [
        sym("$x16"),
        [
          sym("or"),
          [sym("=="), [sym("$x6"), sym("r"), 4184n], 0n],
          [sym("!="), [sym("$x6"), sym("r"), 256n], 0n],
          [sym("!="), [sym("$x6"), sym("r"), 312n], 0n]
        ],
        "rt_acr_uring_submit_locked",
        sym("sb"),
        sym("r")
      ],
      [sym("tailcall"), "rt_acr_uring_stage_batch_locked", sym("sb"), sym("r")]
    ],
    [
      sym("routine"),
      "rt_acr_uring_local_p",
      [[sym("sb"), sym("i64")]],
      sym("i64"),
      [
        sym("let"),
        [
          [
            sym("cw"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n]
          ]
        ],
        [
          sym("ret"),
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("cw"), 0n],
              [
                sym("=="),
                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 72n], 1n],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n]
              ]
            ],
            1n,
            0n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_kick",
      [[sym("sb"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("owner"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n]],
        [
          sym("$x12"),
          sym("owner"),
          [
            sym("let"),
            [
              [
                sym("warr"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]
              ]
            ],
            [
              sym("$x12"),
              sym("warr"),
              [
                sym("$x9"),
                [sym("target"), [sym("+"), sym("warr"), [sym("*"), [sym("-"), sym("owner"), 1n], 192n]]],
                [sym("fence")],
                [
                  sym("if"),
                  [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 176n], 1n],
                  [
                    sym("$x9"),
                    [sym("mode"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("target")]],
                    [
                      sym("if"),
                      [sym("!="), sym("mode"), 0n],
                      [sym("call-void"), "rt_acr_signal_worker", sym("target"), sym("mode")]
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
        [
          [sym("one"), sym("ptr"), [sym("alloca"), 8n]],
          [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 16n]]
        ],
        [sym("store"), sym("i64"), sym("one"), 0n, 1n],
        [
          sym("$x9"),
          [sym("rc"), [sym("sys"), sym("write"), sym("fd"), [sym("ptr->i64"), sym("one")], 8n]],
          [
            sym("while"),
            [sym("=="), sym("rc"), -4n],
            [sym("set!"), sym("rc"), [sym("sys"), sym("write"), sym("fd"), [sym("ptr->i64"), sym("one")], 8n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_evfd_drain",
      [[sym("sb"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x8"),
        [
          sym("buf"),
          [sym("ptr->i64"), [sym("alloca"), 8n]],
          sym("fd"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 16n],
          sym("rc"),
          [sym("sys"), sym("read"), sym("fd"), sym("buf"), 8n]
        ],
        [
          sym("while"),
          [sym("=="), sym("rc"), -4n],
          [sym("set!"), sym("rc"), [sym("sys"), sym("read"), sym("fd"), sym("buf"), 8n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_unwatch_locked",
      [[sym("$x7"), sym("r"), sym("sp")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [
          sym("p"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 32n],
          sym("n"),
          [sym("$x6"), sym("sp"), 40n]
        ],
        [
          sym("if"),
          [sym("!="), sym("p"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 40n, sym("n")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 184n, sym("n")]
        ],
        [
          sym("if"),
          [sym("!="), sym("n"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 32n, sym("p")]
        ],
        [sym("$x3"), [sym("i64->ptr"), sym("sp")], 24n, 0n, 48n, 0n, 56n, 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_cancel_token_locked",
      [[sym("$x7"), sym("r"), sym("id")]],
      sym("i64"),
      [sym("tailcall"), "rt_acr_uring_enqueue_locked", sym("r"), [sym("xor"), sym("id"), -1n], 0n]
    ],
    [
      sym("routine"),
      "rt_acr_uring_forget_locked",
      [[sym("$x7"), sym("sb"), sym("fd")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("owner"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n],
          sym("r"),
          [sym("$x13"), sym("owner"), 0n, [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]],
          sym("sp"),
          [sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("r"), 0n], [sym("=="), sym("sp"), 0n], [sym("u>="), sym("fd"), 65536n]],
          [sym("ret"), 0n]
        ],
        [
          sym("$x9"),
          [
            sym("id"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n],
            sym("armed"),
            [sym("$x6"), sym("sp"), 48n],
            sym("q"),
            [sym("call"), "rt_acr_upb_forget_locked", sym("sb"), sym("r"), sym("fd")]
          ],
          [
            sym("$x12"),
            [sym("$x6"), sym("r"), 4272n],
            [
              sym("set!"),
              sym("q"),
              [sym("or"), sym("q"), [sym("call"), "rt_acr_udp_forget", sym("sb"), sym("r"), sym("fd")]]
            ]
          ],
          [sym("$x12"), [sym("and"), sym("q"), 2n], [sym("ret"), 1n]],
          [
            sym("$x11"),
            [sym("=="), sym("id"), 0n],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("q"), 1n],
                [sym("=="), [sym("call"), "rt_acr_uring_submit_locked", sym("sb"), sym("r")], 0n]
              ],
              [sym("ret"), 1n]
            ],
            [sym("ret"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n]]
          ],
          [sym("call-void"), "rt_acr_uring_unwatch_locked", sym("r"), sym("sp")],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("r")],
            208n,
            [sym("+"), [sym("$x6"), sym("r"), 208n], 1n]
          ],
          [
            sym("$x12"),
            sym("armed"),
            [
              sym("progn"),
              [
                sym("$x13"),
                [sym("call"), "rt_acr_uring_cancel_token_locked", sym("r"), sym("id")],
                [sym("ret"), 1n]
              ],
              [
                sym("$x12"),
                [sym("call"), "rt_acr_uring_local_p", sym("sb")],
                [sym("$x13"), [sym("call"), "rt_acr_uring_submit_locked", sym("sb"), sym("r")], [sym("ret"), 1n]],
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("r")],
                    248n,
                    [sym("+"), [sym("$x6"), sym("r"), 248n], 1n]
                  ],
                  [sym("call-void"), "rt_acr_uring_kick", sym("sb")]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("q"), 1n],
              [sym("=="), sym("armed"), 0n],
              [sym("=="), [sym("call"), "rt_acr_uring_submit_locked", sym("sb"), sym("r")], 0n]
            ],
            [sym("ret"), 1n]
          ],
          [sym("ret"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n]]
        ]
      ]
    ]
  ];
}

/** Emit multishot watch arming, refresh, writer release and ring migration. */
// local
function xaAcrReactorUringWatchRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_uring_watch_locked",
      [[sym("$x7"), sym("r"), sym("sp"), sym("fd"), sym("out")]],
      sym("i64"),
      [sym("if"), [sym("u>="), sym("fd"), 65536n], [sym("ret"), 0n]],
      [
        sym("$x9"),
        [sym("old_id"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n]],
        [
          sym("$x12"),
          sym("old_id"),
          [
            sym("progn"),
            [sym("$x14"), [sym("=="), sym("out"), [sym("$x6"), sym("sp"), 56n]], 1n],
            [
              sym("$x14"),
              [
                sym("and"),
                [sym("!="), [sym("$x6"), sym("sp"), 48n], 0n],
                [sym("=="), [sym("call"), "rt_acr_uring_cancel_token_locked", sym("r"), sym("old_id")], 0n]
              ],
              0n
            ]
          ]
        ]
      ],
      [
        sym("$x8"),
        [
          sym("gen"),
          [sym("+"), [sym("$x6"), sym("r"), 128n], 1n],
          sym("id"),
          [sym("$x28"), sym("gen"), 17n, [sym("+"), sym("fd"), 1n]]
        ],
        [
          sym("$x11"),
          [sym(">="), sym("gen"), 8796093022208n],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n],
          [sym("ret"), 0n]
        ],
        [
          sym("$x13"),
          [sym("call"), "rt_acr_uring_enqueue_locked", sym("r"), sym("id"), sym("out")],
          [sym("ret"), 0n]
        ],
        [
          sym("$x9"),
          [sym("st"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0n]]],
          [
            sym("$x13"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n],
            [
              sym("$x9"),
              [sym("old"), [sym("$x6"), sym("r"), 184n]],
              [sym("$x3"), [sym("i64->ptr"), sym("sp")], 32n, 0n, 40n, sym("old")],
              [sym("$x12"), sym("old"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("old")], 32n, sym("sp")]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 184n, sym("sp")]
            ]
          ],
          [
            sym("$x13"),
            [sym("and"), sym("st"), 64n],
            [
              sym("progn"),
              [
                sym("store-rel"),
                sym("i32"),
                [sym("i64->ptr"), sym("sp")],
                4n,
                [
                  sym("trunc"),
                  sym("i32"),
                  [sym("and"), [sym("+"), [sym("$x29"), [sym("i64->ptr"), sym("sp")], 4n], 1n], 2147483647n]
                ]
              ],
              [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), sym("sp")],
                0n,
                [sym("trunc"), sym("i32"), [sym("or"), sym("st"), 64n]]
              ]
            ]
          ],
          [sym("$x3"), [sym("i64->ptr"), sym("sp")], 24n, sym("id"), 48n, 0n, 56n, sym("out")]
        ],
        [
          sym("$x3"),
          [sym("i64->ptr"), sym("r")],
          128n,
          sym("gen"),
          192n,
          [sym("+"), [sym("$x6"), sym("r"), 192n], 1n]
        ],
        [
          sym("$x9"),
          [sym("inject"), [sym("$x6"), sym("r"), 160n]],
          [
            sym("if"),
            [sym(">"), sym("inject"), 0n],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("r")],
              160n,
              [sym("if"), [sym("=="), sym("inject"), 1n], -1n, [sym("-"), sym("inject"), 1n]]
            ]
          ]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_refresh_locked",
      [[sym("$x7"), sym("r"), sym("sp"), sym("fd"), sym("more")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [
          sym("w"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8n],
          sym("active"),
          0n,
          sym("out"),
          0n
        ],
        [
          sym("while"),
          [sym("!="), sym("w"), 0n],
          [
            sym("$x11"),
            [sym("=="), [sym("$x6"), sym("w"), 112n], 2n],
            [
              sym("$x10"),
              sym("active"),
              1n,
              sym("out"),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n], 4n]
            ],
            [sym("$x12"), sym("out"), [sym("break")]]
          ],
          [sym("set!"), sym("w"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n]]
        ],
        [sym("$x13"), sym("more"), [sym("call-void"), "rt_acr_uring_unwatch_locked", sym("r"), sym("sp")]],
        [
          sym("if"),
          [sym("or"), [sym("!="), sym("more"), 0n], [sym("!="), sym("active"), 0n]],
          [sym("call"), "rt_acr_uring_watch_locked", sym("r"), sym("sp"), sym("fd"), sym("out")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_writer_left_locked",
      [[sym("$x7"), sym("sb"), sym("w")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("and"),
          [sym("=="), [sym("$x6"), sym("w"), 112n], 2n],
          [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n], 4n], 0n]
        ],
        [
          sym("$x8"),
          [
            sym("r"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n],
            sym("fd"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n],
            sym("sp"),
            [sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]
          ],
          [
            sym("$x11"),
            [sym("and"), [sym("!="), sym("r"), 0n], [sym("!="), [sym("$x6"), sym("sp"), 56n], 0n]],
            [sym("call-void"), "rt_acr_uring_refresh_locked", sym("r"), sym("sp"), sym("fd"), 2n],
            [
              sym("if"),
              [sym("=="), [sym("call"), "rt_acr_uring_local_p", sym("sb")], 0n],
              [sym("call-void"), "rt_acr_uring_kick", sym("sb")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_migrate_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("wake0")]],
      sym("i64"),
      [
        sym("$x11"),
        [
          sym("and"),
          [
            sym("or"),
            [sym("!="), [sym("$x6"), sym("r"), 4104n], 0n],
            [sym("!="), [sym("$x6"), sym("r"), 4240n], 0n],
            [sym("!="), [sym("$x6"), sym("r"), 4256n], 0n]
          ],
          [sym("=="), [sym("call"), "rt_acr_uring_local_p", sym("sb")], 0n]
        ],
        [sym("call-void"), "rt_acr_uring_kick", sym("sb")],
        [sym("ret"), sym("wake0")]
      ],
      [
        sym("$x9"),
        [
          sym("wake"),
          sym("wake0"),
          sym("whd"),
          [sym("+"), sym("sb"), 24n],
          sym("sp"),
          [sym("$x6"), sym("r"), 184n]
        ],
        [
          sym("while"),
          [sym("!="), sym("sp"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n, 0n],
          [
            sym("store"),
            sym("i32"),
            [sym("i64->ptr"), sym("sp")],
            0n,
            [
              sym("trunc"),
              sym("i32"),
              [
                sym("and"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0n]],
                -224n
              ]
            ]
          ],
          [sym("set!"), sym("sp"), [sym("$x6"), sym("sp"), 40n]]
        ],
        [
          sym("set!"),
          sym("wake"),
          [sym("call"), "rt_acr_upb_retire_locked", sym("sb"), sym("r"), sym("wake")]
        ],
        [sym("call-void"), "rt_acr_uring_dispose", sym("r")],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n, 0n],
        [
          sym("$x9"),
          [sym("w"), [sym("$x6"), sym("whd"), 0n]],
          [
            sym("while"),
            [sym("!="), sym("w"), 0n],
            [
              sym("$x9"),
              [sym("n"), [sym("$x6"), sym("w"), 0n]],
              [
                sym("$x11"),
                [sym("=="), [sym("$x6"), sym("w"), 112n], 2n],
                [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n, 0n],
                [
                  sym("$x9"),
                  [sym("rc"), [sym("call"), "rt_acr_reactor_epoll_link_locked", sym("sb"), sym("w"), 1n]],
                  [
                    sym("$x12"),
                    sym("rc"),
                    [
                      sym("progn"),
                      [sym("$x3"), [sym("i64->ptr"), sym("w")], 48n, sym("rc"), 0n, sym("wake")],
                      [sym("set!"), sym("wake"), sym("w")]
                    ],
                    [
                      sym("$x12"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n],
                      [sym("call"), "rt_acr_reactor_heap_push", sym("sb"), sym("w")]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("w"), sym("n")]
            ]
          ]
        ],
        [
          sym("store-rel"),
          sym("i64"),
          [sym("i64->ptr"), sym("sb")],
          40n,
          [
            sym("$x13"),
            [sym("$x6"), sym("sb"), 104n],
            0n,
            [sym("$x6"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 96n], 0n]
          ]
        ],
        [sym("ret"), sym("wake")]
      ]
    ]
  ];
}

/** Emit CQE harvesting, ring retirement, the bridge poll and completion readiness probes. */
// local
function xaAcrReactorUringHarvestRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_uring_harvest_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("wake0")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("ch"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 96n],
          sym("h"),
          [sym("$x29"), [sym("i64->ptr"), sym("ch")], 0n],
          sym("end"),
          [
            sym("zext"),
            sym("i64"),
            [
              sym("load-acq"),
              sym("i32"),
              [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 104n]],
              0n
            ]
          ],
          sym("cq"),
          [sym("$x6"), sym("r"), 112n],
          sym("cm"),
          [sym("$x6"), sym("r"), 120n],
          sym("whd"),
          [sym("+"), sym("sb"), 24n],
          sym("owner"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n],
          sym("tbl"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]], 0n],
          sym("more_count"),
          0n,
          sym("wake"),
          sym("wake0")
        ],
        [
          sym("while"),
          [sym("!="), sym("h"), sym("end")],
          [
            sym("let*"),
            [
              [
                sym("p"),
                sym("ptr"),
                [sym("i64->ptr"), [sym("+"), sym("cq"), [sym("shl"), [sym("and"), sym("h"), sym("cm")], 4n]]]
              ],
              [
                sym("$x2"),
                sym("id"),
                [sym("load"), sym("i64"), sym("p"), 0n],
                sym("rev"),
                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 8n]],
                sym("more"),
                [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 12n]], 2n]
              ]
            ],
            [sym("set!"), sym("h"), [sym("and"), [sym("+"), sym("h"), 1n], 4294967295n]],
            [
              sym("$x11"),
              [sym("=="), sym("id"), 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 176n, 2n],
              [
                sym("if"),
                [sym("<"), sym("rev"), 0n],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n]
              ],
              [sym("continue")]
            ],
            [
              sym("$x11"),
              [sym("<"), sym("id"), 0n],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("r")],
                256n,
                [sym("-"), [sym("$x6"), sym("r"), 256n], 1n]
              ],
              [
                sym("if"),
                [sym("=="), sym("rev"), -114n],
                [sym("call"), "rt_acr_uring_cancel_token_locked", sym("r"), [sym("xor"), sym("id"), -1n]],
                [
                  sym("if"),
                  [sym("and"), [sym("<"), sym("rev"), 0n], [sym("!="), sym("rev"), -2n]],
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n]
                ]
              ],
              [sym("continue")]
            ],
            [
              sym("$x12"),
              [sym("and"), sym("id"), 4611686018427387904n],
              [
                sym("progn"),
                [
                  sym("set!"),
                  sym("wake"),
                  [
                    sym("call"),
                    "rt_acr_upb_cqe_locked",
                    sym("sb"),
                    sym("r"),
                    sym("id"),
                    sym("rev"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 12n]],
                    sym("wake")
                  ]
                ],
                [sym("continue")]
              ]
            ],
            [
              sym("$x13"),
              sym("more"),
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("r")],
                264n,
                [sym("-"), [sym("$x6"), sym("r"), 264n], 1n]
              ]
            ],
            [
              sym("$x8"),
              [
                sym("fd"),
                [sym("-"), [sym("and"), sym("id"), 131071n], 1n],
                sym("sp"),
                [sym("if"), [sym("u<"), sym("fd"), 65536n], [sym("+"), sym("tbl"), [sym("shl"), sym("fd"), 6n]], 0n]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("sp"), 0n],
                  [
                    sym("!="),
                    [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 16n], 65535n],
                    sym("owner")
                  ],
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n], sym("id")]
                ],
                [sym("continue")]
              ],
              [
                sym("$x11"),
                [sym("<"), sym("rev"), 0n],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n],
                [sym("break")]
              ],
              [sym("$x12"), sym("more"), [sym("$x23"), sym("more_count"), 1n]],
              [
                sym("$x9"),
                [sym("w"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8n], sym("taken"), 0n],
                [
                  sym("while"),
                  [sym("!="), sym("w"), 0n],
                  [
                    sym("$x9"),
                    [
                      sym("n"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n],
                      sym("em"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n]
                    ],
                    [
                      sym("if"),
                      [sym("=="), [sym("$x6"), sym("w"), 112n], 2n],
                      [
                        sym("$x11"),
                        [
                          sym("or"),
                          [sym("!="), [sym("and"), sym("em"), sym("rev")], 0n],
                          [sym("!="), [sym("and"), sym("rev"), 24n], 0n],
                          [
                            sym("and"),
                            [sym("!="), [sym("and"), sym("em"), 1n], 0n],
                            [sym("!="), [sym("and"), sym("rev"), 8192n], 0n]
                          ]
                        ],
                        [sym("set!"), sym("taken"), [sym("or"), sym("taken"), sym("em")]],
                        [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                        [sym("$x3"), [sym("i64->ptr"), sym("w")], 48n, sym("rev"), 0n, sym("wake")],
                        [sym("set!"), sym("wake"), sym("w")]
                      ]
                    ],
                    [sym("set!"), sym("w"), sym("n")]
                  ]
                ],
                [
                  sym("call-void"),
                  "rt_acr_reactor_cache_edge_locked",
                  sym("sp"),
                  [sym("and"), sym("rev"), -5n],
                  sym("taken")
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("more"), 0n], [sym("!="), [sym("$x6"), sym("sp"), 56n], 0n]],
                  [sym("call-void"), "rt_acr_uring_refresh_locked", sym("r"), sym("sp"), sym("fd"), sym("more")]
                ]
              ]
            ]
          ]
        ],
        [
          sym("set!"),
          sym("wake"),
          [sym("call"), "rt_acr_upb_flush_dirty_locked", sym("sb"), sym("r"), sym("wake")]
        ],
        [
          sym("$x12"),
          [sym("$x6"), sym("r"), 4328n],
          [sym("set!"), sym("wake"), [sym("call"), "rt_acr_udp_flush", sym("sb"), sym("r"), sym("wake")]]
        ],
        [
          sym("$x12"),
          sym("more_count"),
          [
            sym("progn"),
            [
              sym("$x3"),
              [sym("i64->ptr"), sym("r")],
              200n,
              [sym("+"), [sym("$x6"), sym("r"), 200n], sym("more_count")],
              272n,
              1n
            ]
          ]
        ],
        [
          sym("store-rel"),
          sym("i32"),
          [sym("i64->ptr"), sym("ch")],
          0n,
          [sym("trunc"), sym("i32"), sym("h")]
        ],
        [sym("ret"), sym("wake")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_retire",
      [[sym("sb"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("held"), 0n, sym("wake"), 0n],
        [sym("call-void"), "rt_acr_uring_kick", sym("sb")],
        [
          sym("while"),
          [sym("=="), sym("held"), 0n],
          [sym("$x13"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n], [sym("ret")]],
          [
            sym("let-mv"),
            [[sym("_old"), sym("i64")], [sym("ok"), sym("b1")]],
            [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("sb")], 88n, 0n, 1n],
            [sym("if"), sym("ok"), [sym("set!"), sym("held"), 1n], [sym("spin-hint")]]
          ]
        ],
        [sym("call-void"), "rt_spin_lock", sym("sb")],
        [
          sym("let"),
          [[sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]]],
          [
            sym("$x15"),
            [
              sym("and"),
              [sym("!="), sym("r"), 0n],
              [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n]
            ],
            sym("wake"),
            [sym("call"), "rt_acr_uring_migrate_locked", sym("sb"), sym("r"), 0n]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("sb")],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 88n, 0n],
        [sym("call-void"), "rt_acr_upb_accept_release", sym("sb")],
        [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_bridge_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("wake0")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("bridge"), [sym("$x6"), sym("r"), 176n]],
        [sym("if"), [sym("=="), sym("bridge"), 1n], [sym("ret"), sym("wake0")]],
        [
          sym("$x8"),
          [
            sym("epfd"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8n],
            sym("buf"),
            [sym("ptr->i64"), [sym("alloca"), 1024n]],
            sym("wake"),
            sym("wake0"),
            sym("n"),
            [
              sym("$x13"),
              sym("bridge"),
              0n,
              [sym("call"), "rt_acr_sys_epoll_pwait", sym("epfd"), sym("buf"), 64n, 0n, 0n, 8n]
            ]
          ],
          [
            sym("if"),
            [sym(">"), sym("n"), 0n],
            [
              sym("let-mv"),
              [[sym("ready"), sym("i64")], [sym("info"), sym("i64")]],
              [sym("call"), "rt_acr_reactor_dispatch_locked", sym("sb"), sym("buf"), sym("n"), sym("wake")],
              [sym("set!"), sym("wake"), sym("ready")],
              [
                sym("$x12"),
                [sym("and"), sym("info"), 1n],
                [sym("call-void"), "rt_acr_reactor_evfd_drain", sym("sb")]
              ]
            ]
          ],
          [
            sym("$x12"),
            [sym("call"), "rt_acr_uring_put_locked", sym("r"), 6n, sym("epfd"), [sym("shl"), 1n, 32n], 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 176n, 1n]
          ],
          [sym("ret"), sym("wake")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_cq_ready",
      [[sym("r"), sym("i64")]],
      sym("i64"),
      [
        sym("ret"),
        [
          sym("if"),
          [
            sym("!="),
            [
              sym("load"),
              sym("i32"),
              [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 96n]],
              0n
            ],
            [
              sym("load-acq"),
              sym("i32"),
              [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 104n]],
              0n
            ]
          ],
          1n,
          0n
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_needs_enter",
      [[sym("r"), sym("i64")]],
      sym("i64"),
      [
        sym("ret"),
        [
          sym("and"),
          [
            sym("zext"),
            sym("i64"),
            [sym("load-acq"), sym("i32"), [sym("i64->ptr"), [sym("$x6"), sym("r"), 168n]], 0n]
          ],
          6n
        ]
      ]
    ]
  ];
}

/** Emit the GETEVENTS wait, the bounded spin and peer ring polling. */
// local
function xaAcrReactorUringWaitRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_uring_wait",
      [[sym("$x7"), sym("r"), sym("ns")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_acr_uring_submit_wait", sym("r"), 0n, sym("ns")]
    ],
    [
      sym("routine"),
      "rt_acr_uring_submit_wait",
      [[sym("$x7"), sym("r"), sym("n"), sym("ns")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("rc"), sym("i64"), 0n]],
        [
          sym("if"),
          [sym(">"), sym("ns"), 0n],
          [
            sym("let"),
            [[sym("ts"), sym("ptr"), [sym("alloca"), 16n]], [sym("arg"), sym("ptr"), [sym("alloca"), 24n]]],
            [
              sym("$x3"),
              sym("ts"),
              0n,
              [sym("sdiv"), sym("ns"), 1000000000n],
              8n,
              [sym("urem"), sym("ns"), 1000000000n]
            ],
            [sym("$x3"), sym("arg"), 0n, 0n, 8n, 0n, 16n, [sym("ptr->i64"), sym("ts")]],
            [
              sym("set!"),
              sym("rc"),
              [sym("call"), "rt_acr_uring_enter", sym("r"), sym("n"), 1n, 9n, [sym("ptr->i64"), sym("arg")], 24n]
            ]
          ],
          [
            sym("set!"),
            sym("rc"),
            [
              sym("call"),
              "rt_acr_uring_enter",
              sym("r"),
              sym("n"),
              [sym("if"), [sym("=="), sym("ns"), 0n], 0n, 1n],
              1n,
              0n,
              0n
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("<"), sym("rc"), 0n],
            [sym("!="), sym("rc"), -4n],
            [sym("!="), sym("rc"), -62n],
            [sym("!="), sym("rc"), -11n],
            [sym("!="), sym("rc"), -16n]
          ],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_handoff_locked",
      [[sym("sb"), sym("i64")]],
      sym("i64"),
      [
        sym("if"),
        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n], 0n],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [[sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]]],
        [sym("ret"), [sym("$x13"), sym("r"), 0n, [sym("$x6"), sym("r"), 4112n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_batch_wait_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("n"), sym("ns")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x3"),
        [sym("i64->ptr"), sym("r")],
        4160n,
        [sym("+"), [sym("$x6"), sym("r"), 4160n], 1n],
        4168n,
        [sym("+"), [sym("$x6"), sym("r"), 4168n], sym("n")],
        4112n,
        1n
      ],
      [sym("call-void"), "rt_spin_unlock", sym("sb")],
      [
        sym("call-void"),
        "rt_acr_uring_submit_wait",
        sym("r"),
        sym("n"),
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("ns"), 0n], [sym(">"), sym("ns"), 1000000n]],
          1000000n,
          sym("ns")
        ]
      ],
      [
        sym("$x9"),
        [sym("left"), [sym("call"), "rt_acr_uring_pending", sym("r")]],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("left"), 0n],
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n]
          ],
          [sym("call-void"), "rt_acr_uring_submit_wait", sym("r"), sym("left"), 0n]
        ]
      ],
      [sym("call-void"), "rt_spin_lock", sym("sb")],
      [
        sym("$x12"),
        [sym("call"), "rt_acr_uring_pending", sym("r")],
        [
          sym("progn"),
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n],
          [sym("call-void"), "rt_acr_p3_discard_sq", sym("r")],
          [
            sym("store-rel"),
            sym("i32"),
            [sym("i64->ptr"), [sym("$x6"), sym("r"), 64n]],
            0n,
            [sym("load-acq"), sym("i32"), [sym("i64->ptr"), [sym("$x6"), sym("r"), 56n]], 0n]
          ]
        ]
      ],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4112n, 0n]
    ],
    [
      sym("routine"),
      "rt_acr_uring_spin",
      [[sym("$x7"), sym("r"), sym("ns")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("or"),
          [sym("=="), [sym("$x6"), sym("r"), 272n], 0n],
          [sym("and"), [sym(">="), sym("ns"), 0n], [sym("<"), sym("ns"), 50000n]]
        ],
        [sym("ret")]
      ],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 272n, 0n],
      [
        sym("let"),
        [
          [
            sym("ch"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 96n]]
          ],
          [
            sym("ct"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 104n]]
          ],
          [sym("sqf"), sym("ptr"), [sym("i64->ptr"), [sym("$x6"), sym("r"), 168n]]],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [
            sym("and"),
            [sym("<"), sym("i"), 8n],
            [sym("=="), [sym("load"), sym("i32"), sym("ch"), 0n], [sym("load-acq"), sym("i32"), sym("ct"), 0n]],
            [
              sym("=="),
              [sym("and"), [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("sqf"), 0n]], 6n],
              0n
            ]
          ],
          [sym("spin-hint")],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_peer_locked",
      [[sym("$x7"), sym("sb"), sym("r")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("wake"), 0n, sym("raw"), [sym("if"), [sym("=="), [sym("$x6"), sym("r"), 176n], 1n], 0n, 1n]],
        [
          sym("$x8"),
          [
            sym("whd"),
            [sym("+"), sym("sb"), 24n],
            sym("cursor"),
            [sym("$x6"), sym("r"), 280n],
            sym("w"),
            [sym("$x13"), sym("cursor"), [sym("$x6"), sym("whd"), 0n], sym("cursor")],
            sym("pfds"),
            [sym("ptr->i64"), [sym("alloca"), 512n]],
            sym("waiters"),
            [sym("ptr->i64"), [sym("alloca"), 512n]],
            sym("ts"),
            [sym("ptr->i64"), [sym("alloca"), 16n]],
            sym("n"),
            0n,
            sym("visited"),
            0n
          ],
          [
            sym("while"),
            [sym("and"), [sym("!="), sym("w"), 0n], [sym("<"), sym("visited"), 64n]],
            [
              sym("$x9"),
              [sym("kind"), [sym("$x6"), sym("w"), 112n]],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("kind"), 2n],
                  [sym("=="), sym("kind"), 6n],
                  [
                    sym("and"),
                    [sym("=="), sym("kind"), 8n],
                    [
                      sym("!="),
                      [
                        sym("call"),
                        "rt_acr_udp_peer_p",
                        sym("r"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]
                      ],
                      0n
                    ]
                  ]
                ],
                [
                  sym("$x9"),
                  [
                    sym("off"),
                    [sym("shl"), sym("n"), 3n],
                    sym("em"),
                    [
                      sym("if"),
                      [sym("=="), sym("kind"), 2n],
                      [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n], 65535n],
                      1n
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("waiters")], sym("off"), sym("w")],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("pfds")],
                    sym("off"),
                    [
                      sym("$x20"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n],
                      [
                        sym("or"),
                        sym("em"),
                        [
                          sym("if"),
                          [sym("and"), [sym("=="), sym("kind"), 2n], [sym("!="), [sym("and"), sym("em"), 1n], 0n]],
                          8192n,
                          0n
                        ]
                      ],
                      32n
                    ]
                  ],
                  [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
                ],
                [sym("set!"), sym("raw"), 1n]
              ]
            ],
            [sym("set!"), sym("w"), [sym("$x6"), sym("w"), 0n]],
            [sym("$x23"), sym("visited"), 1n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 280n, sym("w")],
          [sym("$x3"), [sym("i64->ptr"), sym("ts")], 0n, 0n, 8n, 0n],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("n"), 0n],
              [sym(">"), [sym("sys"), sym("ppoll"), sym("pfds"), sym("n"), sym("ts"), 0n, 8n], 0n]
            ],
            [
              sym("let"),
              [[sym("i"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [
                  sym("$x9"),
                  [
                    sym("rev"),
                    [
                      sym("zext"),
                      sym("i64"),
                      [
                        sym("load"),
                        sym("i16"),
                        [sym("i64->ptr"), sym("pfds")],
                        [sym("+"), [sym("shl"), sym("i"), 3n], 6n]
                      ]
                    ]
                  ],
                  [
                    sym("$x12"),
                    sym("rev"),
                    [
                      sym("$x9"),
                      [sym("ready"), [sym("$x6"), sym("waiters"), [sym("shl"), sym("i"), 3n]]],
                      [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("ready")],
                      [sym("call-void"), "rt_acr_uring_writer_left_locked", sym("sb"), sym("ready")],
                      [
                        sym("if"),
                        [sym("=="), [sym("$x6"), sym("ready"), 112n], 8n],
                        [
                          sym("call-void"),
                          "rt_acr_udp_peer_fallback",
                          sym("sb"),
                          sym("r"),
                          [sym("$x6"), sym("ready"), 16n],
                          [sym("-"), [sym("$x6"), sym("ready"), 64n], 1n]
                        ]
                      ],
                      [
                        sym("$x3"),
                        [sym("i64->ptr"), sym("ready")],
                        48n,
                        [
                          sym("if"),
                          [
                            sym("or"),
                            [sym("=="), [sym("$x6"), sym("ready"), 112n], 6n],
                            [sym("=="), [sym("$x6"), sym("ready"), 112n], 8n]
                          ],
                          [sym("$x12"), [sym("and"), sym("rev"), 1n], -1000n, -9n],
                          [sym("$x12"), [sym("and"), sym("rev"), 32n], -9n, sym("rev")]
                        ],
                        0n,
                        sym("wake")
                      ],
                      [sym("set!"), sym("wake"), sym("ready")]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ]
          ]
        ],
        [
          sym("$x12"),
          sym("raw"),
          [
            sym("$x8"),
            [
              sym("buf"),
              [sym("ptr->i64"), [sym("alloca"), 1024n]],
              sym("n"),
              [
                sym("call"),
                "rt_acr_sys_epoll_pwait",
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8n],
                sym("buf"),
                64n,
                0n,
                0n,
                8n
              ]
            ],
            [
              sym("if"),
              [sym(">"), sym("n"), 0n],
              [
                sym("let-mv"),
                [[sym("ready"), sym("i64")], [sym("_info"), sym("i64")]],
                [sym("call"), "rt_acr_reactor_dispatch_locked", sym("sb"), sym("buf"), sym("n"), sym("wake")],
                [sym("set!"), sym("wake"), sym("ready")]
              ]
            ]
          ]
        ],
        [sym("ret"), sym("wake")]
      ]
    ]
  ];
}

/** Emit hit-adaptive zero-syscall micro-recheck for active green actors parking on an inline io_uring shard. */
// local
function xaAcrReactorUringRepollRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_uring_repoll",
      [[sym("$x7"), sym("w"), sym("r"), sym("self_act")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("stc"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n],
          sym("bud"),
          [sym("$x6"), [sym("+"), sym("stc"), 128088n], 0n]
        ],
        [
          sym("if"),
          [sym("<="), sym("bud"), 0n],
          [
            sym("$x9"),
            [sym("pc"), [sym("+"), [sym("$x6"), [sym("+"), sym("stc"), 128096n], 0n], 1n]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 128096n]], 0n, sym("pc")],
            [sym("$x12"), [sym("and"), sym("pc"), 15n], [sym("ret"), 0n]],
            [sym("set!"), sym("bud"), 2n]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("ch"),
              sym("ptr"),
              [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 96n]]
            ],
            [
              sym("ct"),
              sym("ptr"),
              [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 104n]]
            ],
            [sym("sqf"), sym("ptr"), [sym("i64->ptr"), [sym("$x6"), sym("r"), 168n]]],
            [sym("round"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("round"), sym("bud")],
            [
              sym("impl"),
              [
                sym("acr-lib"),
                [
                  sym("if"),
                  [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_lib_stopping"]], 0n],
                    0n
                  ],
                  [sym("ret"), 0n]
                ]
              ]
            ],
            [
              sym("let"),
              [[sym("s"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<"), sym("s"), 24n],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n], 0n],
                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n], 0n],
                    [
                      sym("!="),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 130304n]], 0n],
                      0n
                    ],
                    [
                      sym(">"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 128064n]], 0n],
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 128072n]], 0n]
                    ],
                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 216n], 0n],
                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 192n], 2n]
                  ],
                  [sym("ret"), 0n]
                ],
                [
                  sym("$x9"),
                  [
                    sym("cqr"),
                    [
                      sym("if"),
                      [sym("!="), [sym("load"), sym("i32"), sym("ch"), 0n], [sym("load-acq"), sym("i32"), sym("ct"), 0n]],
                      1n,
                      0n
                    ],
                    sym("ne"),
                    [sym("and"), [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("sqf"), 0n]], 6n]
                  ],
                  [
                    sym("$x11"),
                    [sym("or"), [sym("!="), sym("cqr"), 0n], [sym("!="), sym("ne"), 0n]],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("stc"), 128088n]],
                      0n,
                      [sym("if"), [sym("<"), sym("bud"), 3n], [sym("+"), sym("bud"), 1n], 3n]
                    ],
                    [sym("$x13"), sym("cqr"), [sym("call-void"), "rt_acr_uring_wait", sym("r"), 0n]],
                    [sym("ret"), 1n]
                  ]
                ],
                [sym("spin-hint")],
                [sym("spin-hint")],
                [sym("spin-hint")],
                [sym("spin-hint")],
                [sym("set!"), sym("s"), [sym("+"), sym("s"), 1n]]
              ]
            ],
            [sym("$x23"), sym("round"), 1n]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 128088n]], 0n, 0n],
        [sym("ret"), 0n]
      ]
    ]
  ];
}

/** Emit the worker inline poll, cancel slots, SQE fill and waiter token lookup. */
// local
function xaAcrReactorUringInlineRoutines(): unknown {
  return [[
    sym("routine"),
    "rt_acr_uring_inline_poll",
    [[sym("$x7"), sym("sb"), sym("r"), sym("ns"), sym("own")]],
    sym("i64"),
    [
      sym("$x9"),
      [sym("wake"), 0n, sym("may_wait"), sym("ns"), sym("pass"), 0n],
      [
        sym("$x11"),
        [
          sym("and"),
          [sym("!="), sym("own"), 0n],
          [sym("=="), [sym("$x6"), sym("r"), 176n], 1n],
          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 392n], 0n],
          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 312n], 0n],
          [
            sym("or"),
            [sym("=="), sym("ns"), 0n],
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 4200n], 0n]
          ],
          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
          [
            sym("=="),
            [sym("load-acq"), sym("i32"), [sym("i64->ptr"), [sym("$x6"), sym("r"), 136n]], 0n],
            [sym("trunc"), sym("i32"), 0n]
          ],
          [sym("=="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n]
        ],
        [
          sym("if"),
          [sym("!="), sym("ns"), 0n],
          [sym("call-void"), "rt_acr_uring_spin", sym("r"), sym("ns")]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n],
            [sym("!="), [sym("call"), "rt_acr_uring_needs_enter", sym("r")], 0n]
          ],
          [sym("call-void"), "rt_acr_uring_wait", sym("r"), 0n]
        ],
        [
          sym("if"),
          [sym("=="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n],
          [
            sym("if"),
            [sym("!="), sym("ns"), 0n],
            [sym("call-void"), "rt_acr_uring_wait", sym("r"), sym("ns")],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("$x14"),
          [
            sym("and"),
            [sym("=="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n],
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
            [
              sym("=="),
              [sym("load-acq"), sym("i32"), [sym("i64->ptr"), [sym("$x6"), sym("r"), 136n]], 0n],
              [sym("trunc"), sym("i32"), 0n]
            ]
          ],
          0n
        ],
        [sym("set!"), sym("may_wait"), 0n]
      ],
      [
        sym("while"),
        [sym("<"), sym("pass"), 2n],
        [sym("call-void"), "rt_spin_lock", sym("sb")],
        [
          sym("$x15"),
          [sym("!="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n],
          sym("wake"),
          [sym("call"), "rt_acr_uring_harvest_locked", sym("sb"), sym("r"), sym("wake")]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("own"), 0n],
            [sym("!="), sym("may_wait"), 0n],
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n]
          ],
          [sym("call-void"), "rt_acr_upb_accept_idle_locked", sym("sb"), sym("r")]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("own"), 0n],
            [sym("!="), sym("pass"), 0n],
            [sym("!="), [sym("$x6"), sym("r"), 4184n], 0n],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 392n], 0n]
          ],
          [sym("call"), "rt_acr_uring_submit_locked", sym("sb"), sym("r")]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("own"), 0n],
            [sym("=="), sym("pass"), 0n],
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
            [sym(">="), [sym("$x6"), sym("r"), 160n], 0n],
            [sym("!="), [sym("call"), "rt_acr_uring_enable_locked", sym("r")], 0n]
          ],
          [
            sym("$x8"),
            [
              sym("bridge"),
              [sym("$x6"), sym("r"), 176n],
              sym("queued"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 392n]
            ],
            [sym("$x15"), [sym("=="), sym("bridge"), 2n], sym("may_wait"), 0n],
            [
              sym("$x15"),
              [sym("!="), sym("bridge"), 1n],
              sym("wake"),
              [sym("call"), "rt_acr_uring_bridge_locked", sym("sb"), sym("r"), sym("wake")]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), sym("queued"), 0n],
                [sym("!="), sym("bridge"), 1n],
                [sym("!="), [sym("$x6"), sym("r"), 312n], 0n]
              ],
              [sym("call"), "rt_acr_uring_poll_submit_locked", sym("sb"), sym("r")]
            ],
            [
              sym("$x9"),
              [sym("n"), [sym("call"), "rt_acr_uring_pending", sym("r")]],
              [
                sym("$x11"),
                [
                  sym("and"),
                  [sym("!="), sym("n"), 0n],
                  [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n]
                ],
                [
                  sym("call-void"),
                  "rt_acr_uring_batch_wait_locked",
                  sym("sb"),
                  sym("r"),
                  sym("n"),
                  [sym("$x13"), sym("wake"), sym("may_wait"), 0n]
                ],
                [sym("$x10"), sym("may_wait"), 0n, sym("pass"), 1n]
              ]
            ],
            [
              sym("$x11"),
              [
                sym("and"),
                [sym("!="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n],
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n]
              ],
              [
                sym("set!"),
                sym("wake"),
                [sym("call"), "rt_acr_uring_harvest_locked", sym("sb"), sym("r"), sym("wake")]
              ],
              [sym("$x15"), [sym("=="), [sym("$x6"), sym("r"), 176n], 2n], sym("may_wait"), 0n],
              [
                sym("if"),
                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 392n], 0n],
                [sym("call"), "rt_acr_uring_submit_locked", sym("sb"), sym("r")]
              ],
              [
                sym("$x15"),
                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 392n], 0n],
                sym("may_wait"),
                0n
              ]
            ]
          ]
        ],
        [
          sym("$x11"),
          [
            sym("or"),
            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
            [sym("<"), [sym("$x6"), sym("r"), 160n], 0n],
            [
              sym("!="),
              [sym("load-acq"), sym("i32"), [sym("i64->ptr"), [sym("$x6"), sym("r"), 136n]], 0n],
              [sym("trunc"), sym("i32"), 0n]
            ]
          ],
          [
            sym("set!"),
            sym("wake"),
            [sym("call"), "rt_acr_uring_migrate_locked", sym("sb"), sym("r"), sym("wake")]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("sb")],
          [sym("ret"), sym("wake")]
        ],
        [
          sym("$x15"),
          [
            sym("and"),
            [sym("=="), sym("own"), 0n],
            [sym("=="), sym("wake"), 0n],
            [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32n], 0n]
          ],
          sym("wake"),
          [sym("call"), "rt_acr_uring_peer_locked", sym("sb"), sym("r")]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("sb")],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("own"), 0n],
            [sym("!="), sym("pass"), 0n],
            [
              sym("and"),
              [sym("!="), sym("wake"), 0n],
              [sym("=="), [sym("call"), "rt_acr_uring_needs_enter", sym("r")], 0n]
            ]
          ],
          [sym("ret"), sym("wake")]
        ],
        [sym("$x12"), sym("wake"), [sym("set!"), sym("may_wait"), 0n]],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n],
            [sym("!="), [sym("call"), "rt_acr_uring_needs_enter", sym("r")], 0n]
          ],
          [sym("call-void"), "rt_acr_uring_wait", sym("r"), 0n]
        ],
        [
          sym("$x13"),
          [sym("call"), "rt_acr_uring_cq_ready", sym("r")],
          [
            sym("$x12"),
            sym("may_wait"),
            [sym("call-void"), "rt_acr_uring_wait", sym("r"), sym("may_wait")],
            [sym("ret"), sym("wake")]
          ]
        ],
        [sym("set!"), sym("pass"), 1n]
      ],
      [sym("ret"), sym("wake")]
    ]
  ]];
}

/** Emit cancel slot lookup, SQE encoding and waiter token allocation. */
// local
function xaAcrReactorUringTokenRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_uring_cancel_slot",
      [[sym("$x7"), sym("r"), sym("id")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("slot"), [sym("+"), sym("r"), 144n]],
        [
          sym("while"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n], 0n],
          [
            sym("$x9"),
            [sym("w"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]],
            [sym("$x14"), [sym("=="), [sym("$x6"), sym("w"), 104n], sym("id")], sym("slot")],
            [sym("set!"), sym("slot"), sym("w")]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_cancel_done",
      [[sym("$x7"), sym("slot"), sym("clear"), sym("wake")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("w"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n],
          sym("state"),
          [
            sym("and"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n],
            [sym("xor"), sym("clear"), -1n]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n, sym("state")],
        [sym("$x12"), sym("state"), [sym("ret"), sym("wake")]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n, [sym("$x6"), sym("w"), 0n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, sym("wake")],
        [sym("ret"), sym("w")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_sqe",
      [[sym("$x7"), sym("r"), sym("tail"), sym("op"), sym("fd"), sym("arg"), sym("id")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("slot"), sym("i64"), [sym("and"), sym("tail"), [sym("$x6"), sym("r"), 80n]]],
          [
            sym("p"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("$x6"), sym("r"), 24n], [sym("shl"), sym("slot"), 6n]]]
          ],
          [
            sym("arr"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("$x6"), sym("r"), 72n], [sym("shl"), sym("slot"), 2n]]]
          ]
        ],
        [
          sym("$x3"),
          sym("p"),
          0n,
          [
            sym("$x20"),
            [sym("if"), [sym("=="), sym("op"), 13n], [sym("$x20"), sym("op"), sym("arg"), 16n], sym("op")],
            sym("fd"),
            32n
          ],
          8n,
          0n,
          16n,
          [sym("if"), [sym("or"), [sym("=="), sym("op"), 7n], [sym("=="), sym("op"), 14n]], sym("arg"), 0n],
          24n,
          [
            sym("if"),
            [sym("=="), sym("op"), 13n],
            [sym("shl"), 526336n, 32n],
            [sym("if"), [sym("=="), sym("op"), 6n], sym("arg"), 0n]
          ],
          32n,
          sym("id"),
          40n,
          0n,
          48n,
          0n,
          56n,
          0n
        ],
        [sym("store"), sym("i32"), sym("arr"), 0n, [sym("trunc"), sym("i32"), sym("slot")]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_find_locked",
      [[sym("$x7"), sym("whd"), sym("id")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("fd"), [sym("-"), [sym("and"), sym("id"), 4294967295n], 1n]],
        [
          sym("if"),
          [sym("!="), [sym("call"), "rt_acr_reactor_shard_ptr", sym("fd")], [sym("-"), sym("whd"), 24n]],
          [sym("ret"), 0n]
        ],
        [
          sym("let-mv"),
          [[sym("c0"), sym("i64")], [sym("noff"), sym("i64")]],
          [sym("call"), "rt_acr_reactor_fd_iter", sym("whd"), sym("fd")],
          [
            sym("$x9"),
            [sym("w"), sym("c0")],
            [
              sym("while"),
              [sym("!="), sym("w"), 0n],
              [sym("$x14"), [sym("=="), [sym("$x6"), sym("w"), 104n], sym("id")], sym("w")],
              [sym("set!"), sym("w"), [sym("$x6"), [sym("+"), sym("w"), sym("noff")], 0n]]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_token_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("fd")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("gen"), [sym("$x6"), sym("r"), 128n]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [sym("set!"), sym("gen"), [sym("+"), sym("gen"), 1n]],
          [
            sym("$x11"),
            [sym(">"), sym("gen"), 2147483646n],
            [sym("set!"), sym("gen"), 1n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 152n, 1n]
          ],
          [
            sym("$x9"),
            [sym("token"), [sym("$x28"), sym("gen"), 32n, [sym("+"), sym("fd"), 1n]]],
            [
              sym("$x11"),
              [
                sym("or"),
                [sym("=="), [sym("$x6"), sym("r"), 152n], 0n],
                [
                  sym("and"),
                  [sym("=="), [sym("call"), "rt_acr_uring_find_locked", [sym("+"), sym("sb"), 24n], sym("token")], 0n],
                  [
                    sym("=="),
                    [sym("call"), "rt_acr_uring_cancel_slot", sym("r"), [sym("xor"), sym("token"), -1n]],
                    0n
                  ]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 128n, sym("gen")],
              [sym("ret"), sym("token")]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ]
  ];
}

/** Emit deferred relative-timeout arming and shard deadline expiry under the shard lock. */
// local
function xaAcrReactorExpireRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_reactor_arm_rel_locked",
      [[sym("$x7"), sym("sb"), sym("now"), sym("wake0")]],
      sym("i64"),
      [
        sym("store-rel"),
        sym("i64"),
        [sym("i64->ptr"), sym("sb")],
        80n,
        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 80n], -3n]
      ],
      [
        sym("$x9"),
        [
          sym("whd"),
          [sym("+"), sym("sb"), 24n],
          sym("cur"),
          [sym("$x6"), [sym("+"), sym("sb"), 24n], 0n],
          sym("wake"),
          sym("wake0")
        ],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("$x9"),
            [
              sym("nxt"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n],
              sym("tns"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 144n]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("tns"), 0n],
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 88n], 0n]
              ],
              [
                sym("if"),
                [sym("<"), sym("now"), 4611686018427387904n],
                [
                  sym("progn"),
                  [sym("$x3"), [sym("i64->ptr"), sym("cur")], 32n, [sym("+"), sym("now"), sym("tns")], 144n, 0n],
                  [
                    sym("$x11"),
                    [sym("<"), [sym("call"), "rt_acr_reactor_heap_push", sym("sb"), sym("cur")], 0n],
                    [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("cur")],
                    [
                      sym("if"),
                      [sym("=="), [sym("$x6"), sym("cur"), 112n], 2n],
                      [sym("call-void"), "rt_acr_uring_writer_left_locked", sym("sb"), sym("cur")]
                    ],
                    [sym("$x3"), [sym("i64->ptr"), sym("cur")], 48n, 0n, 0n, sym("wake")],
                    [sym("set!"), sym("wake"), sym("cur")]
                  ]
                ],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 144n, 0n],
                  [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("cur")],
                  [
                    sym("if"),
                    [sym("=="), [sym("$x6"), sym("cur"), 112n], 2n],
                    [sym("call-void"), "rt_acr_uring_writer_left_locked", sym("sb"), sym("cur")]
                  ],
                  [sym("$x3"), [sym("i64->ptr"), sym("cur")], 48n, 0n, 0n, sym("wake")],
                  [sym("set!"), sym("wake"), sym("cur")]
                ]
              ]
            ],
            [sym("set!"), sym("cur"), sym("nxt")]
          ]
        ],
        [sym("ret"), sym("wake")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_reactor_expire_locked",
      [[sym("$x7"), sym("sb"), sym("now"), sym("wake0")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("$x8"),
        [
          sym("hint"),
          [sym("if"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n], 0n], 32n, 40n],
          sym("whd"),
          [sym("+"), sym("sb"), 24n],
          sym("wake"),
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n], 0n],
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 80n], 2n], 0n]
            ],
            [sym("call"), "rt_acr_reactor_arm_rel_locked", sym("sb"), sym("now"), sym("wake0")],
            sym("wake0")
          ],
          sym("hp"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 96n],
          sym("cnt"),
          0n
        ],
        [
          sym("while"),
          [sym(">"), [sym("$x6"), sym("sb"), 104n], 0n],
          [
            sym("if"),
            [
              sym("or"),
              [sym(">="), sym("cnt"), 256n],
              [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n], sym("now")]
            ],
            [sym("break")]
          ],
          [
            sym("$x9"),
            [sym("w"), [sym("$x6"), sym("hp"), 8n]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n], 0n],
                [sym("<"), sym("now"), 4611686018427387904n]
              ],
              [
                sym("$x9"),
                [sym("adl"), [sym("+"), sym("now"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n]]],
                [sym("$x3"), [sym("i64->ptr"), sym("w")], 32n, sym("adl"), 144n, 0n],
                [
                  sym("call-void"),
                  "rt_acr_reactor_heap_down",
                  sym("hp"),
                  [sym("$x6"), sym("sb"), 104n],
                  0n,
                  sym("adl"),
                  sym("w")
                ],
                [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]],
                [sym("continue")]
              ]
            ],
            [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
            [
              sym("if"),
              [sym("=="), [sym("$x6"), sym("w"), 112n], 2n],
              [sym("call-void"), "rt_acr_uring_writer_left_locked", sym("sb"), sym("w")]
            ],
            [
              sym("if"),
              [sym("=="), [sym("$x6"), sym("w"), 112n], 8n],
              [
                sym("call-void"),
                "rt_acr_udp_wait_cancelled",
                sym("sb"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]
              ]
            ],
            [
              sym("$x12"),
              [sym("and"), [sym("$x6"), sym("w"), 112n], 1n],
              [sym("call-void"), "rt_acr_uring_cancel_locked", sym("sb"), sym("w"), 0n],
              [
                sym("$x9"),
                [sym("fd"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("=="), [sym("$x6"), sym("w"), 112n], 0n],
                    [sym("=="), [sym("call"), "rt_acr_reactor_fd_et_locked", sym("fd")], 0n]
                  ],
                  [
                    sym("call-void"),
                    "rt_acr_reactor_rearm_or_del_locked",
                    sym("whd"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8n],
                    sym("fd")
                  ]
                ],
                [sym("$x3"), [sym("i64->ptr"), sym("w")], 48n, 0n, 0n, sym("wake")],
                [sym("set!"), sym("wake"), sym("w")]
              ]
            ]
          ],
          [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]]
        ],
        [
          sym("$x9"),
          [
            sym("next"),
            [
              sym("if"),
              [sym(">"), [sym("$x6"), sym("sb"), 104n], 0n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n],
              0n
            ]
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("sb"), sym("hint")]],
            0n,
            sym("next")
          ],
          [sym("ret"), sym("next"), sym("wake")]
        ]
      ]
    ]
  ];
}

/** Emit SQ staging of parked waiters and ring failure fallback under the shard lock. */
// local
function xaAcrReactorUringStageRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_uring_stage_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("tail0"), sym("arm"), sym("wake0")]],
      sym("->"),
      [sym("i64"), sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("tail"), sym("tail0"), sym("wake"), sym("wake0"), sym("left"), [sym("$x6"), sym("r"), 88n]],
        [
          sym("$x12"),
          sym("arm"),
          [
            sym("progn"),
            [
              sym("call-void"),
              "rt_acr_uring_sqe",
              sym("r"),
              sym("tail"),
              6n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8n],
              [sym("shl"), 1n, 32n],
              0n
            ],
            [sym("$x23"), sym("tail"), 1n],
            [sym("set!"), sym("left"), [sym("-"), sym("left"), 1n]]
          ]
        ],
        [
          sym("while"),
          [sym(">"), sym("left"), 0n],
          [
            sym("$x9"),
            [sym("w"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]],
            [sym("if"), [sym("=="), sym("w"), 0n], [sym("break")]],
            [
              sym("$x8"),
              [sym("n"), [sym("$x6"), sym("w"), 96n], sym("id"), [sym("$x6"), sym("w"), 104n]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n, sym("n")],
              [
                sym("if"),
                [sym("=="), sym("n"), 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 56n, 0n]
              ],
              [
                sym("if"),
                [sym("<"), sym("id"), 0n],
                [
                  sym("if"),
                  [sym("=="), sym("id"), -1n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, sym("wake")],
                    [sym("set!"), sym("wake"), sym("w")]
                  ],
                  [
                    sym("$x9"),
                    [sym("slot"), [sym("call"), "rt_acr_uring_cancel_slot", sym("r"), sym("id")]],
                    [
                      sym("$x13"),
                      [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72n], 1n],
                      [sym("set!"), sym("wake"), [sym("call"), "rt_acr_uring_cancel_done", sym("slot"), 6n, sym("wake")]],
                      [
                        sym("progn"),
                        [
                          sym("call-void"),
                          "rt_acr_uring_sqe",
                          sym("r"),
                          sym("tail"),
                          7n,
                          -1n,
                          [sym("xor"), sym("id"), -1n],
                          sym("id")
                        ],
                        [sym("$x23"), sym("tail"), 1n],
                        [sym("set!"), sym("left"), [sym("-"), sym("left"), 1n]],
                        [sym("set!"), sym("wake"), [sym("call"), "rt_acr_uring_cancel_done", sym("slot"), 4n, sym("wake")]]
                      ]
                    ]
                  ]
                ],
                [
                  sym("$x8"),
                  [
                    sym("fd"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n],
                    sym("token"),
                    [sym("call"), "rt_acr_uring_token_locked", sym("sb"), sym("r"), sym("fd")],
                    sym("inject"),
                    [sym("$x6"), sym("r"), 160n]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 104n, sym("token")],
                  [
                    sym("call-void"),
                    "rt_acr_uring_sqe",
                    sym("r"),
                    sym("tail"),
                    6n,
                    sym("fd"),
                    [sym("shl"), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24n], 65535n], 32n],
                    sym("token")
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("inject"), 0n],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("r")],
                      160n,
                      [sym("if"), [sym("=="), sym("inject"), 1n], -1n, [sym("-"), sym("inject"), 1n]]
                    ]
                  ],
                  [sym("$x23"), sym("tail"), 1n],
                  [sym("set!"), sym("left"), [sym("-"), sym("left"), 1n]]
                ]
              ]
            ]
          ]
        ],
        [
          sym("store-rel"),
          sym("i32"),
          [sym("i64->ptr"), [sym("$x6"), sym("r"), 64n]],
          0n,
          [sym("trunc"), sym("i32"), sym("tail")]
        ],
        [
          sym("ret"),
          [sym("-"), sym("tail"), sym("tail0")],
          sym("wake"),
          [sym("$x13"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n], 0n, 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_fail",
      [[sym("$x7"), sym("sb"), sym("r")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("whd"), [sym("+"), sym("sb"), 24n], sym("wake"), 0n],
        [sym("call-void"), "rt_spin_lock", sym("sb")],
        [
          sym("$x9"),
          [sym("w"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]],
          [
            sym("while"),
            [sym("!="), sym("w"), 0n],
            [
              sym("$x9"),
              [sym("n"), [sym("$x6"), sym("w"), 96n]],
              [
                sym("$x11"),
                [sym("=="), [sym("$x6"), sym("w"), 104n], -1n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, sym("wake")],
                [sym("set!"), sym("wake"), sym("w")]
              ],
              [sym("set!"), sym("w"), sym("n")]
            ]
          ]
        ],
        [
          sym("$x9"),
          [sym("w"), [sym("$x6"), sym("r"), 144n]],
          [
            sym("while"),
            [sym("!="), sym("w"), 0n],
            [
              sym("$x9"),
              [sym("n"), [sym("$x6"), sym("w"), 0n]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, sym("wake")],
              [sym("$x10"), sym("wake"), sym("w"), sym("w"), sym("n")]
            ]
          ]
        ],
        [sym("call-void"), "rt_acr_uring_dispose", sym("r")],
        [sym("$x3"), [sym("i64->ptr"), sym("sb")], 48n, 0n, 56n, 0n],
        [
          sym("$x9"),
          [sym("w"), [sym("$x6"), sym("whd"), 0n]],
          [
            sym("while"),
            [sym("!="), sym("w"), 0n],
            [
              sym("$x9"),
              [sym("n"), [sym("$x6"), sym("w"), 0n]],
              [
                sym("$x12"),
                [sym("$x6"), sym("w"), 112n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n, 0n],
                  [
                    sym("$x9"),
                    [sym("rc"), [sym("call"), "rt_acr_reactor_epoll_link_locked", sym("sb"), sym("w"), 1n]],
                    [
                      sym("$x12"),
                      sym("rc"),
                      [
                        sym("progn"),
                        [sym("$x3"), [sym("i64->ptr"), sym("w")], 48n, sym("rc"), 0n, sym("wake")],
                        [sym("set!"), sym("wake"), sym("w")]
                      ],
                      [
                        sym("$x12"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n],
                        [sym("call"), "rt_acr_reactor_heap_push", sym("sb"), sym("w")]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("w"), sym("n")]
            ]
          ]
        ],
        [
          sym("store-rel"),
          sym("i64"),
          [sym("i64->ptr"), sym("sb")],
          32n,
          [
            sym("$x13"),
            [sym("$x6"), sym("sb"), 104n],
            0n,
            [sym("$x6"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 96n], 0n]
          ]
        ],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 40n, 0n],
        [sym("call-void"), "rt_spin_unlock", sym("sb")],
        [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")]
      ]
    ]
  ];
}

/** Emit the dedicated oneshot ring reactor thread loop. */
// local
function xaAcrReactorUringEntryRoutines(): unknown {
  return [[sym("routine"), "rt_acr_uring_entry", [[sym("sb"), sym("i64")]], sym("->"), null, [sym("attrs"), sym("noguard")], [sym("$x8"), [
    sym("r"),
    [sym("$x6"), sym("sb"), 40n],
    sym("fd"),
    [sym("$x6"), sym("r"), 0n],
    sym("epfd"),
    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 8n],
    sym("whd"),
    [sym("+"), sym("sb"), 24n],
    sym("sh"),
    [sym("$x6"), sym("r"), 56n],
    sym("st"),
    [sym("$x6"), sym("r"), 64n],
    sym("ch"),
    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 96n],
    sym("ct"),
    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 104n],
    sym("cq"),
    [sym("$x6"), sym("r"), 112n],
    sym("cm"),
    [sym("$x6"), sym("r"), 120n],
    sym("overflow"),
    [sym("$x6"), sym("r"), 136n],
    sym("evbuf"),
    [sym("ptr->i64"), [sym("alloca"), 1024n]],
    sym("arg"),
    [sym("ptr->i64"), [sym("alloca"), 24n]],
    sym("ts"),
    [sym("ptr->i64"), [sym("alloca"), 16n]],
    sym("retry_ts"),
    [sym("ptr->i64"), [sym("alloca"), 16n]],
    sym("arm"),
    1n,
    sym("retries"),
    0n,
    sym("failed"),
    0n
  ], [sym("$x3"), [sym("i64->ptr"), sym("retry_ts")], 0n, 0n, 8n, 1000000n], [sym("$x3"), [sym("i64->ptr"), sym("arg")], 0n, 0n, 8n, 0n, 16n, sym("ts")], [sym("while"), [sym("=="), sym("failed"), 0n], [
    sym("$x9"),
    [sym("wake"), 0n, sym("submit"), 0n, sym("more"), 0n, sym("next"), 0n],
    [sym("call-void"), "rt_spin_lock", sym("sb")],
    [
      sym("if"),
      [
        sym("!="),
        [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("overflow")], 0n],
        [sym("trunc"), sym("i32"), 0n]
      ],
      [sym("set!"), sym("failed"), 1n]
    ],
    [
      sym("$x9"),
      [
        sym("h"),
        [sym("$x29"), [sym("i64->ptr"), sym("ch")], 0n],
        sym("t0"),
        [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("ct")], 0n]]
      ],
      [sym("$x15"), [sym("!="), sym("h"), sym("t0")], sym("retries"), 0n],
      [
        sym("while"),
        [sym("and"), [sym("=="), sym("failed"), 0n], [sym("!="), sym("h"), sym("t0")]],
        [
          sym("let*"),
          [
            [
              sym("p"),
              sym("ptr"),
              [sym("i64->ptr"), [sym("+"), sym("cq"), [sym("shl"), [sym("and"), sym("h"), sym("cm")], 4n]]]
            ],
            [
              sym("$x2"),
              sym("id"),
              [sym("load"), sym("i64"), sym("p"), 0n],
              sym("res"),
              [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 8n]]
            ]
          ],
          [
            sym("$x13"),
            sym("id"),
            [
              sym("if"),
              [sym("<"), sym("res"), 0n],
              [sym("set!"), sym("failed"), 1n],
              [
                sym("$x9"),
                [sym("n"), [sym("call"), "rt_acr_sys_epoll_pwait", sym("epfd"), sym("evbuf"), 64n, 0n, 0n, 8n]],
                [
                  sym("if"),
                  [sym(">"), sym("n"), 0n],
                  [
                    sym("let-mv"),
                    [[sym("ready"), sym("i64")], [sym("info"), sym("i64")]],
                    [sym("call"), "rt_acr_reactor_dispatch_locked", sym("sb"), sym("evbuf"), sym("n"), sym("wake")],
                    [sym("set!"), sym("wake"), sym("ready")],
                    [
                      sym("$x12"),
                      [sym("and"), sym("info"), 1n],
                      [sym("call-void"), "rt_acr_reactor_evfd_drain", sym("sb")]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym("<"), sym("n"), 0n], [sym("!="), sym("n"), -4n]],
                    [sym("set!"), sym("failed"), 1n]
                  ]
                ],
                [sym("set!"), sym("arm"), 1n]
              ]
            ],
            [
              sym("if"),
              [sym("<"), sym("id"), 0n],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("<"), sym("res"), 0n],
                  [sym("!="), sym("res"), -2n],
                  [sym("!="), sym("res"), -114n]
                ],
                [sym("set!"), sym("failed"), 1n],
                [
                  sym("$x9"),
                  [sym("slot"), [sym("call"), "rt_acr_uring_cancel_slot", sym("r"), sym("id")]],
                  [
                    sym("$x15"),
                    [sym("!="), sym("slot"), 0n],
                    sym("wake"),
                    [sym("call"), "rt_acr_uring_cancel_done", sym("slot"), 2n, sym("wake")]
                  ]
                ]
              ],
              [
                sym("$x9"),
                [sym("w"), [sym("call"), "rt_acr_uring_find_locked", sym("whd"), sym("id")]],
                [
                  sym("$x12"),
                  sym("w"),
                  [
                    sym("if"),
                    [sym("<"), sym("res"), 0n],
                    [sym("set!"), sym("failed"), 1n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                      [sym("$x3"), [sym("i64->ptr"), sym("w")], 48n, sym("res"), 0n, sym("wake")],
                      [sym("set!"), sym("wake"), sym("w")]
                    ]
                  ],
                  [
                    sym("$x9"),
                    [sym("slot"), [sym("call"), "rt_acr_uring_cancel_slot", sym("r"), [sym("xor"), sym("id"), -1n]]],
                    [
                      sym("$x15"),
                      [sym("!="), sym("slot"), 0n],
                      sym("wake"),
                      [sym("call"), "rt_acr_uring_cancel_done", sym("slot"), 1n, sym("wake")]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("set!"), sym("h"), [sym("and"), [sym("+"), sym("h"), 1n], 4294967295n]]
      ],
      [
        sym("store-rel"),
        sym("i32"),
        [sym("i64->ptr"), sym("ch")],
        0n,
        [sym("trunc"), sym("i32"), sym("h")]
      ]
    ],
    [
      sym("$x13"),
      sym("failed"),
      [
        sym("progn"),
        [
          sym("$x12"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32n],
          [
            sym("$x8"),
            [
              sym("now"),
              [sym("call"), "rt_acr_now_ns"],
              sym("sample"),
              [sym("if"), [sym("<"), sym("now"), 0n], 9223372036854775807n, sym("now")]
            ],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let-mv"),
                [[sym("deadline"), sym("i64")], [sym("ready"), sym("i64")]],
                [sym("call"), "rt_acr_reactor_expire_locked", sym("sb"), sym("sample"), sym("wake")],
                [sym("$x10"), sym("next"), sym("deadline"), sym("wake"), sym("ready")]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("next"), 0n], [sym(">"), sym("next"), sym("sample")]],
                [sym("break")]
              ],
              [sym("call-void"), "rt_spin_unlock", sym("sb")],
              [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")],
              [sym("set!"), sym("wake"), 0n],
              [sym("call-void"), "rt_spin_lock", sym("sb")]
            ]
          ]
        ],
        [
          sym("$x9"),
          [
            sym("tail"),
            [sym("$x29"), [sym("i64->ptr"), sym("st")], 0n],
            sym("head"),
            [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("sh")], 0n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("head"), sym("tail")],
            [
              sym("if"),
              [sym("<"), [sym("$x6"), sym("r"), 160n], 0n],
              [sym("set!"), sym("failed"), 1n],
              [
                sym("let-mv"),
                [[sym("count"), sym("i64")], [sym("ready"), sym("i64")], [sym("backlog"), sym("i64")]],
                [
                  sym("call"),
                  "rt_acr_uring_stage_locked",
                  sym("sb"),
                  sym("r"),
                  sym("tail"),
                  sym("arm"),
                  sym("wake")
                ],
                [
                  sym("$x10"),
                  sym("submit"),
                  sym("count"),
                  sym("wake"),
                  sym("ready"),
                  sym("more"),
                  [sym("if"), [sym("<"), [sym("$x6"), sym("r"), 160n], 0n], 1n, sym("backlog")],
                  sym("arm"),
                  0n
                ]
              ]
            ],
            [
              sym("progn"),
              [
                sym("$x10"),
                sym("submit"),
                [sym("and"), [sym("-"), sym("tail"), sym("head")], 4294967295n],
                sym("more"),
                1n
              ]
            ]
          ]
        ]
      ]
    ],
    [sym("call-void"), "rt_spin_unlock", sym("sb")],
    [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")],
    [
      sym("$x13"),
      sym("failed"),
      [
        sym("$x9"),
        [
          sym("flags"),
          1n,
          sym("ap"),
          0n,
          sym("alen"),
          0n,
          sym("minc"),
          [sym("if"), [sym("=="), sym("more"), 0n], 1n, 0n]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("minc"), 0n], [sym("!="), sym("next"), 0n]],
          [
            sym("$x9"),
            [sym("ns"), [sym("-"), sym("next"), [sym("call"), "rt_acr_now_ns"]]],
            [
              sym("if"),
              [sym("<="), sym("ns"), 0n],
              [sym("set!"), sym("minc"), 0n],
              [
                sym("progn"),
                [
                  sym("$x3"),
                  [sym("i64->ptr"), sym("ts")],
                  0n,
                  [sym("sdiv"), sym("ns"), 1000000000n],
                  8n,
                  [sym("urem"), sym("ns"), 1000000000n]
                ],
                [sym("$x10"), sym("flags"), 9n, sym("ap"), sym("arg"), sym("alen"), 24n]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), sym("minc"), 0n],
            [sym("=="), sym("submit"), 0n],
            [
              sym("=="),
              [
                sym("and"),
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("load-acq"), sym("i32"), [sym("i64->ptr"), [sym("$x6"), sym("r"), 168n]], 0n]
                ],
                6n
              ],
              0n
            ]
          ],
          [sym("continue")]
        ],
        [
          sym("$x9"),
          [
            sym("rc"),
            [
              sym("call"),
              "rt_acr_sys_io_uring_enter",
              sym("fd"),
              sym("submit"),
              sym("minc"),
              sym("flags"),
              sym("ap"),
              sym("alen")
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("rc"), -11n], [sym("=="), sym("rc"), -16n]],
            [
              sym("progn"),
              [sym("set!"), sym("retries"), [sym("+"), sym("retries"), 1n]],
              [
                sym("if"),
                [sym(">="), sym("retries"), 64n],
                [sym("set!"), sym("failed"), 1n],
                [sym("sys-void"), sym("nanosleep"), sym("retry_ts"), 0n]
              ]
            ],
            [
              sym("progn"),
              [sym("set!"), sym("retries"), 0n],
              [
                sym("if"),
                [sym("and"), [sym("<"), sym("rc"), 0n], [sym("!="), sym("rc"), -4n], [sym("!="), sym("rc"), -62n]],
                [sym("set!"), sym("failed"), 1n]
              ]
            ]
          ]
        ]
      ]
    ]
  ]], [sym("call-void"), "rt_acr_uring_fail", sym("sb"), sym("r")], [sym("tailcall"), "rt_acr_reactor_entry", sym("sb")]]]];
}

/**
 * Return the optional ring backends: dedicated oneshot or worker-integrated multishot.
 * Inline ring metadata: +168 SQ flags pointer, +176 bridge (0 new, 1 armed, 2 ready), +184 watch list,
 * +192/+200/+208 ADD/MORE/forget counters, +216 retirement requested, +224 queue tail block,
 * +232 enabled, +240 setup flags, +248 foreign forgets, +256 undrained cancels, +264 live kernel polls,
 * +272 spin credit, +288/+296 cancel tickets taken/drained, +304 stalled-owner mark (drained ticket + 1),
 * +312 close drain requested, +320..+376 and +4064..+4088 completion I/O (src/xa_acr_uring_pbuf.aln),
 * +384 first queue block (229 entries, ending at +4064).
 */
export function xaAcrReactorUringRoutines(): unknown {
  return xaAirRtW1nExpandList(
    xaAcrReactorConcat(
      [
        xaAcrReactorUringSetupRoutines(),
        xaAcrReactorUringQueueRoutines(),
        xaAcrReactorUringSubmitRoutines(),
        xaAcrReactorUringWatchRoutines(),
        xaAcrReactorUringHarvestRoutines(),
        xaAcrReactorUringWaitRoutines(),
        xaAcrReactorUringRepollRoutines(),
        xaAcrReactorUringInlineRoutines(),
        xaAcrReactorUringTokenRoutines(),
        xaAcrReactorExpireRoutines(),
        xaAcrReactorUringStageRoutines(),
        xaAcrReactorUringEntryRoutines()
      ]
    ),
    null,
    xaAirRtW1nStmpl(),
    null
  );
}

/** Return the close-release routines: a ring owner's multishot poll pins its socket until that owner runs the cancel. */
export function xaAcrReactorCloseRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_uring_drain_locked",
      [[sym("r"), sym("i64")], [sym("tk"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("live"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 264n]],
          [
            sym("left"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 240n], 8192n], 0n],
              0n,
              [sym("+"), [sym("shr"), [sym("if"), [sym("<"), sym("live"), 0n], 0n, sym("live")], 3n], 4n]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym(">"), sym("left"), 0n],
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 312n], 0n]
          ],
          [sym("ret"), 1n]
        ],
        [
          sym("while"),
          [
            sym("and"),
            [sym(">"), sym("left"), 0n],
            [sym("!="), [sym("and"), [sym("call"), "rt_acr_uring_needs_enter", sym("r")], 4n], 0n]
          ],
          [sym("call-void"), "rt_acr_uring_wait", sym("r"), 0n],
          [sym("set!"), sym("left"), [sym("-"), sym("left"), 1n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
          [sym("ret"), 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 312n, 0n],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 296n, sym("tk")],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_close_sync",
      [[sym("sp"), sym("i64")], [sym("moved"), sym("i64")], [sym("req"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("shs"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0n]
          ],
          [
            sym("n"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), sym("moved"), 0n],
              1n,
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0n]
            ]
          ],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("let"),
            [
              [
                sym("sb"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), sym("moved"), 0n],
                  sym("sp"),
                  [sym("+"), sym("shs"), [sym("shl"), sym("i"), 7n]]
                ]
              ],
              [sym("r"), sym("i64"), 0n],
              [sym("tk"), sym("i64"), 0n],
              [sym("own"), sym("i64"), 0n],
              [sym("bad"), sym("i64"), 0n]
            ],
            [sym("call-void"), "rt_spin_lock", sym("sb")],
            [
              sym("set!"),
              sym("r"),
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n], 0n],
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]
              ]
            ],
            [
              sym("set!"),
              sym("bad"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("r"), 0n],
                  [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n]
                ],
                1n,
                0n
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("bad"), 0n],
                [sym("!="), sym("r"), 0n],
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 232n], 0n]
              ],
              [
                sym("progn"),
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("!="), sym("req"), 0n],
                    [
                      sym("!="),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 296n],
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 288n]
                    ]
                  ],
                  [
                    sym("progn"),
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 312n, 1n],
                    [sym("set!"), sym("tk"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 288n]]
                  ]
                ],
                [sym("set!"), sym("own"), [sym("call"), "rt_acr_uring_local_p", sym("sb")]],
                [
                  sym("if"),
                  [sym("and"), [sym("=="), sym("own"), 0n], [sym("!="), sym("tk"), 0n]],
                  [sym("call-void"), "rt_acr_uring_kick", sym("sb")]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("!="), sym("own"), 0n],
                    [
                      sym("or"),
                      [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 392n], 0n],
                      [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 312n], 0n]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("bad"),
                    [
                      sym("if"),
                      [sym("=="), [sym("call"), "rt_acr_uring_submit_locked", sym("sb"), sym("r")], 0n],
                      1n,
                      0n
                    ]
                  ]
                ]
              ]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("sb")],
            [sym("if"), [sym("!="), sym("bad"), 0n], [sym("call-void"), "rt_acr_uring_retire", sym("sb")]],
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("tk"), 0n], [sym("=="), sym("own"), 0n]],
              [sym("call-void"), "rt_acr_uring_await_ack", sym("sb"), sym("r"), sym("tk")]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_await_ack",
      [[sym("sb"), sym("i64")], [sym("r"), sym("i64")], [sym("tk"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
          [
            sym("warr"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]
          ],
          [
            sym("w"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), sym("warr"), 0n],
              0n,
              [
                sym("+"),
                sym("warr"),
                [sym("*"), [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n], 1n], 192n]
              ]
            ]
          ],
          [
            sym("cw"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n]
          ],
          [
            sym("wid"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), sym("cw"), 0n],
              -1n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 72n]
            ]
          ],
          [
            sym("me"),
            sym("i64"),
            [
              sym("if"),
              [
                sym("or"),
                [sym("<"), sym("wid"), 0n],
                [
                  sym(">="),
                  sym("wid"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0n]
                ]
              ],
              0n,
              [
                sym("+"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0n],
                [sym("shl"), sym("wid"), 7n]
              ]
            ]
          ],
          [sym("i"), sym("i64"), 0n],
          [sym("t0"), sym("i64"), 0n],
          [sym("tp"), sym("i64"), 0n],
          [sym("tick"), sym("i64"), -1n],
          [sym("now"), sym("i64"), 0n],
          [sym("bad"), sym("i64"), 0n],
          [sym("done"), sym("i64"), 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 20000n],
        [
          sym("while"),
          [sym("=="), sym("done"), 0n],
          [
            sym("if"),
            [sym(">="), sym("i"), 64n],
            [
              sym("progn"),
              [sym("set!"), sym("now"), [sym("call"), "rt_acr_now_ns"]],
              [sym("if"), [sym("=="), sym("t0"), 0n], [sym("set!"), sym("t0"), sym("now")]]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym(">="), sym("i"), 64n],
              [
                sym("or"),
                [sym("=="), sym("w"), 0n],
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 176n], 2n],
                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n], sym("tick")]
              ]
            ],
            [
              sym("progn"),
              [sym("set!"), sym("tp"), sym("now")],
              [
                sym("if"),
                [sym("!="), sym("w"), 0n],
                [sym("set!"), sym("tick"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n]]
              ]
            ]
          ],
          [sym("call-void"), "rt_spin_lock", sym("sb")],
          [
            sym("let*"),
            [
              [
                sym("on"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n], sym("r")],
                  1n,
                  0n
                ]
              ],
              [
                sym("ack"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("!="), sym("on"), 0n],
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 296n],
                  0n
                ]
              ]
            ],
            [
              sym("set!"),
              sym("bad"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("on"), 0n],
                  [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n]
                ],
                1n,
                0n
              ]
            ],
            [
              sym("set!"),
              sym("done"),
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("on"), 0n],
                  [sym("!="), sym("bad"), 0n],
                  [sym(">="), [sym("-"), sym("ack"), sym("tk")], 0n],
                  [
                    sym("=="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 304n],
                    [sym("+"), sym("ack"), 1n]
                  ]
                ],
                1n,
                0n
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("done"), 0n],
                [sym("!="), sym("t0"), 0n],
                [
                  sym("or"),
                  [sym("<"), sym("now"), sym("t0")],
                  [sym(">"), [sym("-"), sym("now"), sym("t0")], 1000000000n],
                  [sym(">"), [sym("-"), sym("now"), sym("tp")], 50000000n]
                ]
              ],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 304n, [sym("+"), sym("ack"), 1n]],
                [sym("set!"), sym("done"), 1n]
              ]
            ]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("sb")],
          [sym("if"), [sym("!="), sym("bad"), 0n], [sym("call-void"), "rt_acr_uring_retire", sym("sb")]],
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("done"), 0n], [sym("!="), sym("me"), 0n]],
            [sym("call-void"), "rt_acr_uring_close_sync", sym("me"), 0n, 0n]
          ],
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("done"), 0n], [sym("<"), sym("i"), 64n]],
            [sym("spin-hint")]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("done"), 0n],
              [sym(">="), sym("i"), 64n],
              [sym("=="), [sym("and"), sym("i"), 255n], 0n]
            ],
            [sym("call-void"), "rt_acr_uring_kick", sym("sb")]
          ],
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("done"), 0n], [sym(">="), sym("i"), 64n]],
            [sym("sys-void"), sym("nanosleep"), sym("ts"), 0n]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ]
    ]
  ];
}


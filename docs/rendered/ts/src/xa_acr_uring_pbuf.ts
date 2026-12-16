// [Alien pure view (ts) | 28 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Return the environment key read once when the DEFER ring mode is chosen. */
// local
function xaAcrUpbDataForms(): unknown {
  return [
    [sym("data"), "acr_d_env_uring_pbuf", "raw", "ALIEN_ACR_URING_PBUF="],
    [sym("data"), "acr_d_env_uring_send_all", "raw", "ALIEN_ACR_URING_SEND_ALL="],
    [sym("data"), "acr_d_env_uring_accept", "raw", "ALIEN_ACR_URING_ACCEPT="],
    [sym("data"), "acr_d_env_uring_batch", "raw", "ALIEN_ACR_URING_BATCH="],
    [sym("data"), "acr_d_env_uring_send_pool_cap", "raw", "ALIEN_ACR_URING_SEND_POOL_CAP="],
    [sym("data"), "acr_d_env_uring_udp_mshot", "raw", "ALIEN_ACR_URING_UDP_MSHOT="],
    [sym("data"), "acr_d_env_uring_send_zc", "raw", "ALIEN_ACR_URING_SEND_ZC="]
  ];
}

/**
 * Return the provided-buffer-ring lifecycle routines: mode choice, setup, teardown and
 * buffer return. Setup runs on the enabled ring owner under the shard lock.
 */
// local
function xaAcrUpbRingRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_upb_choose",
      null,
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("v"),
          [
            sym("call"),
            "rt_acr_parse_env_u64",
            [sym("val->i64"), [sym("data"), "acr_d_env_uring_pbuf"]],
            21n,
            1n,
            0n,
            256n
          ],
          sym("sa"),
          [
            sym("call"),
            "rt_acr_parse_env_u64",
            [sym("val->i64"), [sym("data"), "acr_d_env_uring_send_all"]],
            25n,
            0n,
            0n,
            1n
          ],
          sym("n"),
          2n
        ],
        [sym("$x15"), [sym("=="), sym("v"), 1n], sym("v"), 256n],
        [
          sym("while"),
          [sym("<="), [sym("shl"), sym("n"), 1n], sym("v")],
          [sym("set!"), sym("n"), [sym("shl"), sym("n"), 1n]]
        ],
        [
          sym("store-rel"),
          sym("i64"),
          [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_pbuf_on"]],
          0n,
          [sym("if"), [sym("<"), sym("v"), 2n], 0n, [sym("$x20"), sym("n"), sym("sa"), 16n]]
        ],
        [
          sym("$x9"),
          [
            sym("batch"),
            [
              sym("call"),
              "rt_acr_parse_env_u64",
              [sym("val->i64"), [sym("data"), "acr_d_env_uring_batch"]],
              22n,
              0n,
              0n,
              1n
            ],
            sym("accept"),
            [
              sym("$x12"),
              [
                sym("call"),
                "rt_acr_parse_env_u64",
                [sym("val->i64"), [sym("data"), "acr_d_env_uring_accept"]],
                23n,
                1n,
                0n,
                1n
              ],
              [sym("call"), "rt_acr_upb_accept_probe"],
              0n
            ]
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_batch_on"]],
            0n,
            sym("batch")
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_accept_ok"]],
            0n,
            sym("accept")
          ]
        ],
        [
          sym("$x9"),
          [
            sym("pc"),
            [
              sym("call"),
              "rt_acr_parse_env_u64",
              [sym("val->i64"), [sym("data"), "acr_d_env_uring_send_pool_cap"]],
              30n,
              4194304n,
              0n,
              8388608n
            ]
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_upb_stg_cap"]],
            0n,
            [sym("+"), [sym("shr"), sym("pc"), 16n], 1n]
          ]
        ],
        [
          sym("$x9"),
          [sym("p3"), [sym("call"), "rt_acr_p3_probe"]],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_p3_ok"]],
            0n,
            [sym("and"), sym("p3"), [sym("if"), [sym("<"), sym("v"), 2n], 2n, 6n]]
          ]
        ],
        [sym("ret"), 12801n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_setup",
      [[sym("r"), sym("i64")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("n"),
          [
            sym("and"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_pbuf_on"]], 0n],
            65535n
          ],
          sym("st"),
          [sym("if"), [sym("<"), sym("n"), 2n], 0n, [sym("sys"), sym("mmap"), 0n, 2105344n, 3n, 34n, -1n, 0n]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("st"), 0n], [sym("u>"), sym("st"), -4096n]],
          [sym("ret"), 0n]
        ],
        [
          sym("$x9"),
          [
            sym("base"),
            [sym("sys"), sym("mmap"), 0n, [sym("shl"), sym("n"), 12n], 3n, 34n, -1n, 0n],
            sym("reg"),
            [sym("ptr->i64"), [sym("alloca"), 40n]],
            sym("i"),
            0n
          ],
          [
            sym("$x11"),
            [sym("or"), [sym("<="), sym("base"), 0n], [sym("u>"), sym("base"), -4096n]],
            [sym("sys-void"), sym("munmap"), sym("st"), 2105344n],
            [sym("ret"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("n")],
            [
              sym("$x9"),
              [sym("e"), [sym("+"), sym("st"), [sym("shl"), sym("i"), 4n]]],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("e")],
                0n,
                [sym("+"), sym("base"), [sym("shl"), sym("i"), 12n]]
              ],
              [sym("store"), sym("i32"), [sym("i64->ptr"), sym("e")], 8n, [sym("trunc"), sym("i32"), 4096n]],
              [sym("store"), sym("i16"), [sym("i64->ptr"), sym("e")], 12n, [sym("trunc"), sym("i16"), sym("i")]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [
            sym("store-rel"),
            sym("i16"),
            [sym("i64->ptr"), sym("st")],
            14n,
            [sym("trunc"), sym("i16"), sym("n")]
          ],
          [sym("memset"), [sym("i64->ptr"), sym("reg")], 0n, 40n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("reg")], 0n, sym("st")],
          [sym("store"), sym("i32"), [sym("i64->ptr"), sym("reg")], 8n, [sym("trunc"), sym("i32"), sym("n")]],
          [sym("store"), sym("i16"), [sym("i64->ptr"), sym("reg")], 12n, [sym("trunc"), sym("i16"), 1n]],
          [
            sym("$x11"),
            [
              sym("<"),
              [sym("call"), "rt_acr_sys_io_uring_register", [sym("$x6"), sym("r"), 0n], 22n, sym("reg"), 1n],
              0n
            ],
            [sym("sys-void"), sym("munmap"), sym("base"), [sym("shl"), sym("n"), 12n]],
            [sym("sys-void"), sym("munmap"), sym("st"), 2105344n],
            [sym("ret"), 0n]
          ],
          [
            sym("$x3"),
            [sym("i64->ptr"), sym("r")],
            4072n,
            sym("base"),
            4080n,
            sym("n"),
            4088n,
            0n,
            4208n,
            0n,
            4216n,
            0n,
            4064n,
            sym("st")
          ],
          [sym("ret"), sym("n")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_uring_dispose",
      [[sym("r"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [
          sym("sq"),
          [sym("$x6"), sym("r"), 8n],
          sym("cq"),
          [sym("$x6"), sym("r"), 16n],
          sym("es"),
          [sym("$x6"), sym("r"), 24n],
          sym("st"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4064n]
        ],
        [
          sym("$x12"),
          sym("st"),
          [
            sym("$x9"),
            [sym("reg"), [sym("ptr->i64"), [sym("alloca"), 40n]]],
            [sym("memset"), [sym("i64->ptr"), sym("reg")], 0n, 40n],
            [sym("store"), sym("i16"), [sym("i64->ptr"), sym("reg")], 12n, [sym("trunc"), sym("i16"), 1n]],
            [sym("call"), "rt_acr_sys_io_uring_register", [sym("$x6"), sym("r"), 0n], 23n, sym("reg"), 1n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4064n, 0n]
          ]
        ],
        [sym("$x12"), sym("es"), [sym("sys-void"), sym("munmap"), sym("es"), [sym("$x6"), sym("r"), 48n]]],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("cq"), 0n], [sym("!="), sym("cq"), sym("sq")]],
          [sym("sys-void"), sym("munmap"), sym("cq"), [sym("$x6"), sym("r"), 40n]]
        ],
        [sym("$x12"), sym("sq"), [sym("sys-void"), sym("munmap"), sym("sq"), [sym("$x6"), sym("r"), 32n]]],
        [sym("sys-void"), sym("close"), [sym("$x6"), sym("r"), 0n]],
        [
          sym("$x12"),
          sym("st"),
          [
            sym("progn"),
            [
              sym("sys-void"),
              sym("munmap"),
              [sym("$x6"), sym("r"), 4072n],
              [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 376n], 12n]
            ],
            [sym("sys-void"), sym("munmap"), sym("st"), 2105344n]
          ]
        ],
        [sym("call-void"), "rt_acr_uring_clear_queue", sym("r")],
        [
          sym("$x9"),
          [sym("m"), [sym("$x6"), sym("r"), 4096n]],
          [sym("if"), [sym("!="), sym("m"), 0n], [sym("sys-void"), sym("munmap"), sym("m"), 524288n]]
        ],
        [sym("call-void"), "rt_acr_udp_ring_dispose", sym("r")],
        [sym("call-void"), "rt_acr_zc_abandon", sym("r")],
        [sym("call-void"), "rt_acr_p3_stat_retire", sym("r")],
        [sym("call-void"), "rt_acr_upb_stg_drain"],
        [sym("sys-void"), sym("munmap"), sym("r"), 8192n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_recycle_locked",
      [[sym("$x7"), sym("r"), sym("bid")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x8"),
        [
          sym("ring"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4064n],
          sym("tail"),
          [sym("$x6"), sym("r"), 4080n],
          sym("e"),
          [
            sym("+"),
            sym("ring"),
            [
              sym("shl"),
              [
                sym("and"),
                sym("tail"),
                [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 376n], 1n]
              ],
              4n
            ]
          ]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("e")],
          0n,
          [sym("+"), [sym("$x6"), sym("r"), 4072n], [sym("shl"), sym("bid"), 12n]]
        ],
        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("e")], 8n, [sym("trunc"), sym("i32"), 4096n]],
        [sym("store"), sym("i16"), [sym("i64->ptr"), sym("e")], 12n, [sym("trunc"), sym("i16"), sym("bid")]],
        [sym("set!"), sym("tail"), [sym("and"), [sym("+"), sym("tail"), 1n], 65535n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4080n, sym("tail")],
        [
          sym("store-rel"),
          sym("i16"),
          [sym("i64->ptr"), sym("ring")],
          14n,
          [sym("trunc"), sym("i16"), sym("tail")]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("r")],
          344n,
          [sym("+"), [sym("$x6"), sym("r"), 344n], 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_ent",
      [[sym("$x7"), sym("r"), sym("fd")]],
      sym("i64"),
      [
        sym("ret"),
        [
          sym("$x40"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4064n],
          8192n,
          [sym("shl"), sym("fd"), 5n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_pinned",
      [[sym("$x7"), sym("sb"), sym("fd")]],
      sym("i64"),
      [
        sym("if"),
        [
          sym("or"),
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n], 0n],
          [sym("u>="), sym("fd"), 65536n]
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [[sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]]],
        [sym("if"), [sym("=="), sym("r"), 0n], [sym("ret"), 0n]],
        [sym("$x12"), [sym("call"), "rt_acr_upb_accept_state", sym("r"), sym("fd")], [sym("ret"), 1n]],
        [
          sym("$x12"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4064n],
          [
            sym("let"),
            [[sym("e"), sym("i64"), [sym("call"), "rt_acr_upb_ent", sym("r"), sym("fd")]]],
            [
              sym("$x12"),
              [
                sym("or"),
                [
                  sym("or"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n],
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 8n]
                ],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 24n]
              ],
              [sym("ret"), 1n]
            ]
          ]
        ],
        [
          sym("$x9"),
          [sym("idx"), [sym("$x6"), sym("r"), 4272n]],
          [
            sym("ret"),
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("idx"), 0n],
                [sym("!="), [sym("$x6"), [sym("+"), sym("idx"), [sym("shl"), sym("fd"), 3n]], 0n], 0n]
              ],
              1n,
              0n
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Emit the private live ACCEPT probe; no listener state is installed on its test ring. */
// local
function xaAcrUpbAcceptProbeRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_upb_accept_probe",
      null,
      sym("i64"),
      [
        sym("impl"),
        [sym("apple"), [sym("ret"), 0n]],
        [sym("android"), [sym("ret"), 0n]],
        [
          sym("portable"),
          [
            sym("$x9"),
            [sym("r"), [sym("call"), "rt_acr_uring_open", 1n, 12800n], sym("ok"), 0n],
            [sym("if"), [sym("=="), sym("r"), 0n], [sym("ret"), 0n]],
            [
              sym("$x12"),
              [sym("call"), "rt_acr_uring_enable_locked", sym("r")],
              [
                sym("$x9"),
                [sym("lfd"), [sym("sys"), sym("socket"), 2n, 526337n, 0n]],
                [
                  sym("$x11"),
                  [sym(">="), sym("lfd"), 0n],
                  [sym("set!"), sym("ok"), [sym("call"), "rt_acr_upb_accept_probe_connect", sym("r"), sym("lfd")]],
                  [sym("call-void"), "rt_acr_uring_dispose", sym("r")],
                  [sym("sys-void"), sym("close"), sym("lfd")],
                  [sym("ret"), sym("ok")]
                ]
              ]
            ],
            [sym("call-void"), "rt_acr_uring_dispose", sym("r")],
            [sym("ret"), 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_probe_connect",
      [[sym("$x7"), sym("r"), sym("lfd")]],
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("sa"),
          [sym("ptr->i64"), [sym("alloca"), 16n]],
          sym("alen"),
          [sym("ptr->i64"), [sym("alloca"), 8n]],
          sym("ok"),
          0n
        ],
        [sym("$x3"), [sym("i64->ptr"), sym("sa")], 0n, [sym("$x20"), 2n, 16777343n, 32n], 8n, 0n],
        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("alen")], 0n, [sym("trunc"), sym("i32"), 16n]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<"), [sym("sys"), sym("bind"), sym("lfd"), sym("sa"), 16n], 0n],
            [sym("<"), [sym("sys"), sym("listen"), sym("lfd"), 1n], 0n],
            [sym("<"), [sym("call"), "rt_acr_sys_getsockname", sym("lfd"), sym("sa"), sym("alen")], 0n]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("let"),
          [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), 2n, 526337n, 0n]]],
          [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), 0n]],
          [
            sym("$x9"),
            [sym("rc"), [sym("sys"), sym("connect"), sym("fd"), sym("sa"), 16n]],
            [
              sym("$x11"),
              [
                sym("and"),
                [sym("or"), [sym("=="), sym("rc"), 0n], [sym("=="), sym("rc"), -115n]],
                [sym("!="), [sym("call"), "rt_acr_uring_put_locked", sym("r"), 13n, sym("lfd"), 1n, 1n], 0n]
              ],
              [sym("call-void"), "rt_acr_uring_submit_wait", sym("r"), 1n, 100000000n],
              [
                sym("$x12"),
                [sym("call"), "rt_acr_uring_put_locked", sym("r"), 14n, -1n, 1n, -2n],
                [
                  sym("call-void"),
                  "rt_acr_uring_submit_wait",
                  sym("r"),
                  [sym("call"), "rt_acr_uring_pending", sym("r")],
                  0n
                ]
              ],
              [sym("set!"), sym("ok"), [sym("call"), "rt_acr_upb_accept_probe_drain", sym("r")]]
            ]
          ],
          [sym("sys-void"), sym("close"), sym("fd")]
        ],
        [sym("ret"), sym("ok")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_probe_drain",
      [[sym("r"), sym("i64")]],
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("head"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 96n],
          sym("tail"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 104n],
          sym("cq"),
          [sym("$x6"), sym("r"), 112n],
          sym("mask"),
          [sym("$x6"), sym("r"), 120n],
          sym("ok"),
          0n
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("$x9"),
            [
              sym("h"),
              [sym("$x29"), [sym("i64->ptr"), sym("head")], 0n],
              sym("end"),
              [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("tail")], 0n]]
            ],
            [
              sym("while"),
              [sym("!="), sym("h"), sym("end")],
              [
                sym("let*"),
                [
                  [
                    sym("c"),
                    sym("ptr"),
                    [sym("i64->ptr"), [sym("+"), sym("cq"), [sym("shl"), [sym("and"), sym("h"), sym("mask")], 4n]]]
                  ],
                  [sym("fd"), sym("i64"), [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("c"), 8n]]]
                ],
                [
                  sym("$x11"),
                  [sym("and"), [sym("=="), [sym("load"), sym("i64"), sym("c"), 0n], 1n], [sym(">="), sym("fd"), 0n]],
                  [
                    sym("$x12"),
                    [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("c"), 12n]], 2n],
                    [sym("set!"), sym("ok"), 1n]
                  ],
                  [sym("sys-void"), sym("close"), sym("fd")]
                ]
              ],
              [sym("set!"), sym("h"), [sym("and"), [sym("+"), sym("h"), 1n], 4294967295n]]
            ],
            [
              sym("store-rel"),
              sym("i32"),
              [sym("i64->ptr"), sym("head")],
              0n,
              [sym("trunc"), sym("i32"), sym("h")]
            ]
          ],
          [sym("$x13"), [sym("call"), "rt_acr_uring_needs_enter", sym("r")], [sym("ret"), sym("ok")]],
          [
            sym("$x9"),
            [sym("rc"), [sym("call"), "rt_acr_uring_enter", sym("r"), 0n, 0n, 1n, 0n, 0n]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("<"), sym("rc"), 0n],
                [sym("!="), sym("rc"), -4n],
                [sym("!="), sym("rc"), -16n],
                [sym("!="), sym("rc"), -11n]
              ],
              [sym("ret"), 0n]
            ]
          ]
        ],
        [sym("ret"), sym("ok")]
      ]
    ]
  ];
}

/** Emit the listener table protected by each home shard's lock. */
// local
function xaAcrUpbAcceptTableRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_upb_accept_state",
      [[sym("$x7"), sym("r"), sym("fd")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("m"), [sym("$x6"), sym("r"), 4096n]],
        [
          sym("ret"),
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("m"), 0n], [sym("u>="), sym("fd"), 65535n]],
            0n,
            [sym("$x6"), [sym("+"), sym("m"), [sym("shl"), sym("fd"), 3n]], 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_new_locked",
      [[sym("$x7"), sym("r"), sym("fd"), sym("h")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("old"), [sym("call"), "rt_acr_upb_accept_state", sym("r"), sym("fd")]],
        [sym("$x12"), sym("old"), [sym("ret"), sym("old")]]
      ],
      [
        sym("$x9"),
        [sym("m"), [sym("$x6"), sym("r"), 4096n]],
        [
          sym("$x13"),
          sym("m"),
          [
            sym("progn"),
            [sym("set!"), sym("m"), [sym("sys"), sym("mmap"), 0n, 524288n, 3n, 34n, -1n, 0n]],
            [
              sym("$x11"),
              [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("r")],
                4192n,
                [sym("+"), [sym("$x6"), sym("r"), 4192n], 1n]
              ],
              [sym("ret"), 0n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4096n, sym("m")]
          ]
        ],
        [
          sym("$x9"),
          [
            sym("a"),
            [sym("sys"), sym("mmap"), 0n, 266240n, 3n, 34n, -1n, 0n],
            sym("head"),
            [sym("$x6"), sym("r"), 4104n]
          ],
          [
            sym("$x11"),
            [sym("or"), [sym("<="), sym("a"), 0n], [sym("u>"), sym("a"), -4096n]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("r")],
              4192n,
              [sym("+"), [sym("$x6"), sym("r"), 4192n], 1n]
            ],
            [sym("ret"), 0n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 0n, sym("head")],
          [
            sym("if"),
            [sym("!="), sym("head"), 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("head")], 8n, sym("a")]
          ],
          [sym("$x3"), [sym("i64->ptr"), sym("a")], 16n, sym("fd"), 56n, sym("h")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4104n, sym("a")],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("m"), [sym("shl"), sym("fd"), 3n]]],
            0n,
            sym("a")
          ],
          [sym("ret"), sym("a")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_pop_locked",
      [[sym("$x7"), sym("r"), sym("a")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("$x9"),
        [
          sym("head"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 40n],
          sym("end"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 48n]
        ],
        [sym("if"), [sym("=="), sym("head"), sym("end")], [sym("ret"), -1n]],
        [
          sym("if"),
          [sym("=="), [sym("+"), sym("head"), 1n], sym("end")],
          [sym("progn"), [sym("$x3"), [sym("i64->ptr"), sym("a")], 40n, 0n, 48n, 0n]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 40n, [sym("+"), sym("head"), 1n]]
        ],
        [
          sym("$x12"),
          sym("r"),
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("r")],
            4176n,
            [sym("-"), [sym("$x6"), sym("r"), 4176n], 1n]
          ]
        ],
        [
          sym("ret"),
          [
            sym("$x29"),
            [sym("i64->ptr"), [sym("+"), sym("a"), [sym("shl"), [sym("and"), sym("head"), 65535n], 2n]]],
            64n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_push_locked",
      [[sym("$x7"), sym("r"), sym("a"), sym("fd")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [
          sym("head"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 40n],
          sym("tail"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 48n]
        ],
        [
          sym("$x11"),
          [sym(">="), [sym("-"), sym("tail"), sym("head")], 65536n],
          [sym("sys-void"), sym("close"), sym("fd")],
          [sym("ret")]
        ],
        [
          sym("store"),
          sym("i32"),
          [sym("i64->ptr"), [sym("+"), sym("a"), [sym("shl"), [sym("and"), sym("tail"), 65535n], 2n]]],
          64n,
          [sym("trunc"), sym("i32"), sym("fd")]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 48n, [sym("+"), sym("tail"), 1n]],
        [
          sym("$x12"),
          sym("r"),
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("r")],
            4176n,
            [sym("+"), [sym("$x6"), sym("r"), 4176n], 1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_detach_locked",
      [[sym("$x7"), sym("r"), sym("a")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [
          sym("next"),
          [sym("$x6"), sym("a"), 0n],
          sym("prev"),
          [sym("$x6"), sym("a"), 8n],
          sym("fd"),
          [sym("$x6"), sym("a"), 16n]
        ],
        [
          sym("if"),
          [sym("=="), sym("prev"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4104n, sym("next")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n, sym("next")]
        ],
        [
          sym("if"),
          [sym("!="), sym("next"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("next")], 8n, sym("prev")]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), [sym("$x6"), sym("r"), 4096n], [sym("shl"), sym("fd"), 3n]]],
          0n,
          0n
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_clear_locked",
      [[sym("$x7"), sym("r"), sym("a")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("while"),
        [sym("=="), 1n, 1n],
        [
          sym("$x9"),
          [sym("cfd"), [sym("call"), "rt_acr_upb_accept_pop_locked", sym("r"), sym("a")]],
          [sym("if"), [sym("<"), sym("cfd"), 0n], [sym("ret")]],
          [sym("sys-void"), sym("close"), sym("cfd")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_drop_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("a")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_acr_upb_accept_detach_locked", sym("r"), sym("a")],
      [sym("call-void"), "rt_acr_upb_accept_clear_locked", sym("r"), sym("a")],
      [
        sym("$x13"),
        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n], 8n],
        [sym("sys-void"), sym("munmap"), sym("a"), 266240n],
        [
          sym("progn"),
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 0n, [sym("$x6"), sym("sb"), 56n]],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 56n, sym("a")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_release",
      [[sym("sb"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("or"),
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n], 0n],
          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sb")], 56n], 0n]
        ],
        [sym("ret")]
      ],
      [sym("call-void"), "rt_spin_lock", sym("sb")],
      [
        sym("$x9"),
        [sym("a"), [sym("$x6"), sym("sb"), 56n]],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 56n, 0n],
        [sym("call-void"), "rt_spin_unlock", sym("sb")],
        [
          sym("while"),
          [sym("!="), sym("a"), 0n],
          [
            sym("$x9"),
            [sym("next"), [sym("$x6"), sym("a"), 0n], sym("h"), [sym("$x6"), sym("a"), 56n]],
            [sym("sys-void"), sym("munmap"), sym("a"), 266240n],
            [sym("call-void"), "rt_acr_tcp_fd_put", sym("h")],
            [sym("set!"), sym("a"), sym("next")]
          ]
        ]
      ]
    ]
  ];
}

/** Emit listener token publication and CQE delivery. A waiter owns a raw fd only after unlinking. */
// local
function xaAcrUpbAcceptCqeRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_upb_accept_arm_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("a")]],
      sym("i64"),
      [
        sym("if"),
        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n], 0n],
        [sym("ret"), 1n]
      ],
      [
        sym("$x12"),
        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n], 2n],
        [sym("ret"), 0n]
      ],
      [
        sym("$x9"),
        [
          sym("id"),
          [
            sym("or"),
            65536n,
            [sym("call"), "rt_acr_upb_token_locked", sym("r"), [sym("$x6"), sym("a"), 16n], 0n]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("id"), 65536n],
            [sym("=="), [sym("call"), "rt_acr_uring_enqueue_locked", sym("r"), sym("id"), 0n], 0n]
          ],
          [sym("ret"), 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n, sym("id")],
        [
          sym("if"),
          [sym("=="), [sym("call"), "rt_acr_uring_local_p", sym("sb")], 0n],
          [sym("call-void"), "rt_acr_uring_kick", sym("sb")]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_sqe_locked",
      [[sym("$x7"), sym("r"), sym("id")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("fd"),
          [sym("-"), [sym("and"), sym("id"), 131071n], 65537n],
          sym("a"),
          [sym("call"), "rt_acr_upb_accept_state", sym("r"), sym("fd")]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("a"), 0n],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n], sym("id")],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n], 2n], 0n]
          ],
          [sym("ret"), 1n]
        ],
        [
          sym("$x9"),
          [
            sym("mode"),
            [sym("$x6"), sym("r"), 4232n],
            sym("f"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n]
          ],
          [
            sym("$x13"),
            [
              sym("call"),
              "rt_acr_uring_put_locked",
              sym("r"),
              13n,
              sym("fd"),
              [sym("if"), [sym("=="), sym("mode"), 0n], 1n, 0n],
              sym("id")
            ],
            [sym("ret"), 0n]
          ],
          [
            sym("if"),
            [sym("!="), sym("mode"), 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4232n, 0n]
          ],
          [
            sym("$x12"),
            [sym("and"), sym("f"), 4n],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("r")],
              4144n,
              [sym("+"), [sym("$x6"), sym("r"), 4144n], 1n]
            ]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("a")],
            32n,
            [sym("or"), sym("f"), [sym("if"), [sym("=="), sym("mode"), 2n], 69n, 5n]]
          ]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("r")],
          4120n,
          [sym("+"), [sym("$x6"), sym("r"), 4120n], 1n]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_disarm_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("a")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [
          sym("id"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n],
          sym("f"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("id"), 0n], [sym("!="), [sym("and"), sym("f"), 18n], 0n]],
          [sym("ret")]
        ],
        [
          sym("$x13"),
          [sym("and"), sym("f"), 1n],
          [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n, 0n], [sym("ret")]]
        ],
        [
          sym("$x12"),
          [sym("call"), "rt_acr_uring_cancel_token_locked", sym("r"), sym("id")],
          [
            sym("progn"),
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n, [sym("or"), sym("f"), 16n]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("r")],
              4152n,
              [sym("+"), [sym("$x6"), sym("r"), 4152n], 1n]
            ],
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
      "rt_acr_upb_accept_has_waiter",
      [[sym("$x7"), sym("fd"), sym("backend")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("w"), [sym("$x6"), [sym("call"), "rt_acr_reactor_fdwt_ptr", sym("fd")], 0n]],
        [
          sym("while"),
          [sym("!="), sym("w"), 0n],
          [sym("$x14"), [sym("=="), [sym("$x6"), sym("w"), 112n], sym("backend")], 1n],
          [sym("set!"), sym("w"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n]]
        ]
      ],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_idle_locked",
      [[sym("$x7"), sym("sb"), sym("r")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("$x13"), [sym("$x6"), sym("r"), 4200n], [sym("ret")]],
      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 4200n, 0n],
      [
        sym("$x9"),
        [sym("a"), [sym("$x6"), sym("r"), 4104n]],
        [
          sym("while"),
          [sym("!="), sym("a"), 0n],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n], 0n],
              [sym("=="), [sym("call"), "rt_acr_upb_accept_has_waiter", [sym("$x6"), sym("a"), 16n], 6n], 0n]
            ],
            [sym("call-void"), "rt_acr_upb_accept_disarm_locked", sym("sb"), sym("r"), sym("a")]
          ],
          [sym("set!"), sym("a"), [sym("$x6"), sym("a"), 0n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_deliver_locked",
      [[sym("$x7"), sym("sb"), sym("fd"), sym("res"), sym("all"), sym("wake0")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("wake"), sym("wake0")],
        [
          sym("let-mv"),
          [[sym("c0"), sym("i64")], [sym("off"), sym("i64")]],
          [sym("call"), "rt_acr_reactor_fd_iter", [sym("+"), sym("sb"), 24n], sym("fd")],
          [
            sym("$x9"),
            [sym("w"), sym("c0")],
            [
              sym("while"),
              [sym("!="), sym("w"), 0n],
              [
                sym("$x9"),
                [sym("next"), [sym("$x6"), [sym("+"), sym("w"), sym("off")], 0n]],
                [
                  sym("$x11"),
                  [
                    sym("and"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n], sym("fd")],
                    [sym("=="), [sym("$x6"), sym("w"), 112n], 6n]
                  ],
                  [sym("call-void"), "rt_acr_reactor_unlink_locked", [sym("+"), sym("sb"), 24n], sym("w")],
                  [sym("$x3"), [sym("i64->ptr"), sym("w")], 48n, sym("res"), 0n, sym("wake")],
                  [sym("set!"), sym("wake"), sym("w")],
                  [sym("$x13"), sym("all"), [sym("ret"), sym("wake"), 1n]]
                ],
                [sym("set!"), sym("w"), sym("next")]
              ]
            ]
          ]
        ],
        [sym("ret"), sym("wake"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_offer_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("a"), sym("cfd"), sym("wake0")]],
      sym("i64"),
      [
        sym("let-mv"),
        [[sym("wake"), sym("i64")], [sym("taken"), sym("i64")]],
        [
          sym("call"),
          "rt_acr_upb_accept_deliver_locked",
          sym("sb"),
          [sym("$x6"), sym("a"), 16n],
          [sym("+"), sym("cfd"), 1n],
          0n,
          sym("wake0")
        ],
        [
          sym("$x13"),
          sym("taken"),
          [
            sym("progn"),
            [sym("call-void"), "rt_acr_upb_accept_push_locked", sym("r"), sym("a"), sym("cfd")],
            [
              sym("if"),
              [
                sym(">="),
                [
                  sym("-"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 48n],
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 40n]
                ],
                128n
              ],
              [sym("call-void"), "rt_acr_upb_accept_disarm_locked", sym("sb"), sym("r"), sym("a")]
            ]
          ]
        ],
        [sym("ret"), sym("wake")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_cqe_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("id"), sym("result"), sym("flags"), sym("wake0")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("fd"),
          [sym("-"), [sym("and"), sym("id"), 131071n], 65537n],
          sym("a"),
          [sym("call"), "rt_acr_upb_accept_state", sym("r"), sym("fd")],
          sym("terminal"),
          [sym("$x13"), [sym("and"), sym("flags"), 2n], 1n, 0n],
          sym("wake"),
          sym("wake0")
        ],
        [
          sym("$x11"),
          [
            sym("or"),
            [sym("=="), sym("a"), 0n],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n], sym("id")]
          ],
          [sym("if"), [sym(">="), sym("result"), 0n], [sym("sys-void"), sym("close"), sym("result")]],
          [sym("ret"), sym("wake")]
        ],
        [
          sym("$x9"),
          [sym("f"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n], sym("res"), sym("result")],
          [
            sym("$x12"),
            sym("terminal"),
            [
              sym("progn"),
              [sym("$x3"), [sym("i64->ptr"), sym("a")], 24n, 0n, 32n, [sym("and"), sym("f"), -114n]],
              [
                sym("$x11"),
                [sym("and"), [sym("!="), [sym("and"), sym("f"), 64n], 0n], [sym(">="), sym("res"), 0n]],
                [sym("sys-void"), sym("close"), sym("res")],
                [sym("set!"), sym("res"), -24n]
              ]
            ]
          ],
          [
            sym("$x11"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("f"), 2n], 0n],
              [sym("=="), sym("res"), -9n],
              [sym("=="), [sym("call"), "rt_acr_tcp_fd_live_p", [sym("$x6"), sym("a"), 56n]], 0n]
            ],
            [sym("if"), [sym(">="), sym("res"), 0n], [sym("sys-void"), sym("close"), sym("res")]],
            [
              sym("let-mv"),
              [[sym("w"), sym("i64")], [sym("_taken"), sym("i64")]],
              [sym("call"), "rt_acr_upb_accept_deliver_locked", sym("sb"), sym("fd"), -9n, 1n, sym("wake")],
              [sym("set!"), sym("wake"), sym("w")]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("terminal"), 0n],
                [sym("!="), [sym("and"), sym("f"), 8n], 0n],
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n]
              ],
              [sym("call-void"), "rt_acr_upb_accept_drop_locked", sym("sb"), sym("r"), sym("a")]
            ],
            [sym("ret"), sym("wake")]
          ],
          [
            sym("$x11"),
            [sym(">="), sym("res"), 0n],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("r")],
              4128n,
              [sym("+"), [sym("$x6"), sym("r"), 4128n], 1n]
            ],
            [
              sym("$x12"),
              sym("terminal"),
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("r")],
                4224n,
                [sym("+"), [sym("$x6"), sym("r"), 4224n], 1n]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 272n, 1n],
            [
              sym("if"),
              [sym("u>="), sym("res"), 1048576n],
              [sym("sys-void"), sym("close"), sym("res")],
              [
                sym("set!"),
                sym("wake"),
                [
                  sym("call"),
                  "rt_acr_upb_accept_offer_locked",
                  sym("sb"),
                  sym("r"),
                  sym("a"),
                  sym("res"),
                  sym("wake")
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("terminal"), 0n],
              [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym(">="), sym("res"), 0n],
                [sym("=="), sym("res"), -11n],
                [sym("=="), sym("res"), -103n],
                [sym("=="), sym("res"), -4n],
                [sym("=="), sym("res"), -125n]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("!="), [sym("call"), "rt_acr_upb_accept_has_waiter", sym("fd"), 6n], 0n],
                  [
                    sym("and"),
                    [sym("!="), [sym("and"), sym("f"), 32n], 0n],
                    [
                      sym("<"),
                      [
                        sym("-"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 48n],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 40n]
                      ],
                      64n
                    ]
                  ]
                ],
                [sym("call"), "rt_acr_upb_accept_arm_locked", sym("sb"), sym("r"), sym("a")]
              ],
              [
                sym("let-mv"),
                [[sym("w"), sym("i64")], [sym("_taken"), sym("i64")]],
                [sym("call"), "rt_acr_upb_accept_deliver_locked", sym("sb"), sym("fd"), sym("res"), 0n, sym("wake")],
                [
                  sym("let-mv"),
                  [[sym("retry"), sym("i64")], [sym("_taken"), sym("i64")]],
                  [sym("call"), "rt_acr_upb_accept_deliver_locked", sym("sb"), sym("fd"), -1000n, 1n, sym("w")],
                  [sym("set!"), sym("wake"), sym("retry")]
                ]
              ]
            ]
          ]
        ],
        [sym("ret"), sym("wake")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_stat_locked",
      [[sym("$x7"), sym("r"), sym("which")]],
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("off"),
          [
            sym("if"),
            [sym("<"), sym("which"), 32n],
            [sym("+"), 4120n, [sym("shl"), [sym("-"), sym("which"), 27n], 3n]],
            [
              sym("if"),
              [sym("=="), sym("which"), 32n],
              4176n,
              [
                sym("if"),
                [sym("=="), sym("which"), 33n],
                4192n,
                [sym("+"), 4160n, [sym("shl"), [sym("-"), sym("which"), 34n], 3n]]
              ]
            ]
          ]
        ],
        [
          sym("ret"),
          [
            sym("if"),
            [sym("=="), sym("which"), 38n],
            [sym("$x6"), sym("r"), 4224n],
            [sym("$x6"), sym("r"), sym("off")]
          ]
        ]
      ]
    ]
  ];
}

/** Emit listener registration and the accept entry point, both using the handle's existing borrow. */
// local
function xaAcrUpbAcceptActorRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_upb_accept_kind",
      [[sym("h"), sym("i64")]],
      sym("i64"),
      [
        sym("let"),
        [
          [
            sym("tbl"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n]
          ]
        ],
        [
          sym("ret"),
          [
            sym("$x13"),
            [sym("$x6"), [sym("+"), sym("tbl"), [sym("shl"), [sym("and"), sym("h"), 1048575n], 6n]], 24n],
            1n,
            0n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_ring_locked",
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
        [
          sym("ret"),
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("r"), 0n],
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 240n], 8192n], 0n]
            ],
            sym("r"),
            0n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept",
      [[sym("$x7"), sym("h"), sym("fd"), sym("tmo"), sym("dp")]],
      sym("i64"),
      [
        sym("if"),
        [
          sym("or"),
          [sym("u>="), sym("fd"), 65535n],
          [sym("=="), [sym("call"), "rt_acr_upb_accept_kind", sym("h")], 0n]
        ],
        [sym("ret"), -1000n]
      ],
      [
        sym("if"),
        [
          sym("and"),
          [sym("!="), sym("tmo"), 0n],
          [
            sym("=="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0n],
            0n
          ],
          [
            sym("!="),
            [
              sym("call"),
              "rt_acr_parse_env_u64",
              [sym("val->i64"), [sym("data"), "acr_d_env_uring"]],
              19n,
              0n,
              0n,
              1n
            ],
            0n
          ]
        ],
        [sym("call-void"), "rt_acr_reactor_ensure"]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [
            sym("=="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0n],
            0n
          ],
          [
            sym("=="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_accept_ok"]], 0n],
            0n
          ]
        ],
        [sym("ret"), -1000n]
      ],
      [
        sym("$x8"),
        [
          sym("tbl"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n],
          sym("slot"),
          [sym("+"), sym("tbl"), [sym("shl"), [sym("and"), sym("h"), 1048575n], 6n]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("$x12"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("slot")], 32n],
            [sym("ret"), -1000n]
          ],
          [
            sym("$x8"),
            [
              sym("sb"),
              [sym("call"), "rt_acr_reactor_lock_route", sym("fd"), 1n],
              sym("r"),
              [sym("call"), "rt_acr_upb_accept_ring_locked", sym("sb")]
            ],
            [
              sym("$x13"),
              [sym("call"), "rt_acr_tcp_fd_live_p", sym("h")],
              [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("sb")], [sym("ret"), -9n]]
            ],
            [
              sym("$x11"),
              [
                sym("or"),
                [sym("=="), sym("r"), 0n],
                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("slot")], 32n], 0n]
              ],
              [sym("call-void"), "rt_spin_unlock", sym("sb")],
              [sym("ret"), -1000n]
            ],
            [
              sym("$x9"),
              [
                sym("rc"),
                [
                  sym("call"),
                  "rt_acr_upb_accept_wait_locked",
                  sym("sb"),
                  sym("r"),
                  sym("h"),
                  sym("fd"),
                  sym("tmo"),
                  sym("dp")
                ]
              ],
              [sym("if"), [sym("!="), sym("rc"), -1001n], [sym("ret"), sym("rc")]]
            ]
          ]
        ]
      ],
      [sym("ret"), -1000n]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_resume_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("a")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("f"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n]],
        [
          sym("$x11"),
          [
            sym("=="),
            [
              sym("-"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 48n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 40n]
            ],
            63n
          ],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("f"), 16n], 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n, [sym("or"), sym("f"), 32n]],
            [sym("call"), "rt_acr_upb_accept_arm_locked", sym("sb"), sym("r"), sym("a")]
          ],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 4200n, 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_wait_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("h"), sym("fd"), sym("tmo"), sym("dp")]],
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("a"),
          [sym("call"), "rt_acr_upb_accept_state", sym("r"), sym("fd")],
          sym("act"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122888n]], 0n],
          sym("cfd"),
          -1n
        ],
        [
          sym("$x11"),
          [
            sym("and"),
            [sym("!="), sym("act"), 0n],
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("sb")],
          [sym("ret"), -4n]
        ],
        [
          sym("$x12"),
          sym("a"),
          [
            sym("progn"),
            [sym("set!"), sym("cfd"), [sym("call"), "rt_acr_upb_accept_pop_locked", sym("r"), sym("a")]],
            [
              sym("$x11"),
              [sym(">="), sym("cfd"), 0n],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("r")],
                4136n,
                [sym("+"), [sym("$x6"), sym("r"), 4136n], 1n]
              ],
              [sym("call-void"), "rt_acr_upb_accept_resume_locked", sym("sb"), sym("r"), sym("a")]
            ]
          ]
        ],
        [
          sym("$x11"),
          [sym("<"), sym("cfd"), 0n],
          [sym("set!"), sym("cfd"), [sym("sys"), sym("accept4"), sym("fd"), 0n, 0n, 526336n]],
          [
            sym("while"),
            [sym("=="), sym("cfd"), -4n],
            [sym("set!"), sym("cfd"), [sym("sys"), sym("accept4"), sym("fd"), 0n, 0n, 526336n]]
          ]
        ],
        [
          sym("$x11"),
          [sym("or"), [sym("!="), sym("cfd"), -11n], [sym("=="), sym("tmo"), 0n]],
          [sym("call-void"), "rt_spin_unlock", sym("sb")],
          [sym("if"), [sym("<"), sym("cfd"), 0n], [sym("ret"), sym("cfd")]],
          [
            sym("tailcall"),
            "rt_acr_upb_accept_result",
            sym("act"),
            sym("h"),
            sym("fd"),
            [sym("+"), sym("cfd"), 1n]
          ]
        ],
        [
          sym("$x11"),
          [
            sym("and"),
            [sym("=="), sym("a"), 0n],
            [
              sym("or"),
              [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
              [sym("!="), [sym("call"), "rt_acr_upb_accept_has_waiter", sym("fd"), 0n], 0n],
              [sym("!="), [sym("call"), "rt_acr_upb_accept_has_waiter", sym("fd"), 2n], 0n]
            ]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("sb")],
          [sym("ret"), -1000n]
        ],
        [
          sym("$x15"),
          [sym("=="), sym("a"), 0n],
          sym("a"),
          [sym("call"), "rt_acr_upb_accept_new_locked", sym("r"), sym("fd"), sym("h")]
        ],
        [
          sym("$x11"),
          [
            sym("or"),
            [sym("=="), sym("a"), 0n],
            [
              sym("and"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n], 0n],
              [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n]
            ]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("sb")],
          [sym("ret"), -1000n]
        ],
        [
          sym("$x9"),
          [sym("w"), [sym("ptr->i64"), [sym("alloca"), 208n]], sym("dl"), 0n],
          [
            sym("if"),
            [sym(">"), sym("tmo"), 0n],
            [
              sym("let-mv"),
              [[sym("deadline"), sym("i64")], [sym("end"), sym("i64")]],
              [
                sym("call"),
                "rt_acr_net_wait_dl",
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dp")], 0n],
                sym("tmo")
              ],
              [
                sym("$x11"),
                [sym("<"), sym("end"), 0n],
                [sym("call-void"), "rt_spin_unlock", sym("sb")],
                [sym("ret"), -11n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("dp")], 0n, sym("deadline")],
              [sym("set!"), sym("dl"), sym("end")]
            ]
          ],
          [
            sym("$x13"),
            [sym("call"), "rt_acr_upb_accept_arm_locked", sym("sb"), sym("r"), sym("a")],
            [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("sb")], [sym("ret"), -1000n]]
          ],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 4200n, 1n],
          [sym("call-void"), "rt_acr_upb_fill", sym("w"), sym("fd"), sym("h"), 13n, 0n, sym("dl")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n, 6n],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("call"), "rt_acr_upb_park", sym("sb"), sym("w"), 0n]]],
            [sym("$x14"), [sym("=="), sym("rc"), -1000n], -1001n],
            [sym("tailcall"), "rt_acr_upb_accept_result", sym("act"), sym("h"), sym("fd"), sym("rc")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_result",
      [[sym("$x7"), sym("act"), sym("h"), sym("lfd"), sym("rc")]],
      sym("i64"),
      [sym("$x14"), [sym("<="), sym("rc"), 0n], [sym("if"), [sym("=="), sym("rc"), 0n], -11n, sym("rc")]],
      [
        sym("$x9"),
        [sym("fd"), [sym("-"), sym("rc"), 1n]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("act"), 0n],
            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n]
          ],
          [sym("ret"), sym("fd")]
        ],
        [
          sym("$x8"),
          [
            sym("sb"),
            [sym("call"), "rt_acr_reactor_lock_home", sym("lfd")],
            sym("r"),
            [sym("call"), "rt_acr_upb_accept_ring_locked", sym("sb")],
            sym("a"),
            [
              sym("if"),
              [sym("=="), sym("r"), 0n],
              0n,
              [sym("call"), "rt_acr_upb_accept_state", sym("r"), sym("lfd")]
            ],
            sym("wake"),
            0n
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("u<"), sym("fd"), 1048576n],
              [sym("=="), [sym("call"), "rt_acr_tcp_fd_live_p", sym("h")], 1n]
            ],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_acr_upb_accept_saved", sym("h"), sym("fd")], -1n],
              [sym("set!"), sym("fd"), -1n],
              [
                sym("progn"),
                [
                  sym("$x15"),
                  [
                    sym("and"),
                    [sym("=="), sym("a"), 0n],
                    [sym("!="), sym("r"), 0n],
                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
                    [sym("=="), [sym("call"), "rt_acr_upb_accept_has_waiter", sym("lfd"), 0n], 0n],
                    [sym("=="), [sym("call"), "rt_acr_upb_accept_has_waiter", sym("lfd"), 2n], 0n]
                  ],
                  sym("a"),
                  [sym("call"), "rt_acr_upb_accept_new_locked", sym("r"), sym("lfd"), sym("h")]
                ],
                [
                  sym("$x12"),
                  sym("a"),
                  [
                    sym("progn"),
                    [
                      sym("$x10"),
                      sym("wake"),
                      [sym("call"), "rt_acr_upb_accept_offer_locked", sym("sb"), sym("r"), sym("a"), sym("fd"), 0n],
                      sym("fd"),
                      -1n
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("call-void"), "rt_acr_upb_unlock_wake", sym("sb"), sym("wake")],
          [sym("if"), [sym(">="), sym("fd"), 0n], [sym("sys-void"), sym("close"), sym("fd")]]
        ],
        [sym("ret"), -4n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_saved",
      [[sym("$x7"), sym("h"), sym("fd")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("tbl"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n],
          sym("ep"),
          [sym("+"), sym("tbl"), [sym("shl"), [sym("and"), sym("h"), 1048575n], 6n]],
          sym("out"),
          -1n
        ],
        [
          sym("if"),
          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 32n], 0n],
          [sym("ret"), -1n]
        ],
        [
          sym("let"),
          [[sym("lk"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_lock_ptr", sym("h")]]],
          [sym("call-void"), "rt_spin_lock", sym("lk")],
          [
            sym("let"),
            [[sym("a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 32n]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("a"), 0n],
                [sym("!="), [sym("call"), "rt_acr_tcp_fd_slot_locked", sym("h")], 0n],
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 24n], 0n]
              ],
              [
                sym("if"),
                [sym("<"), sym("fd"), 0n],
                [
                  sym("progn"),
                  [sym("set!"), sym("out"), [sym("call"), "rt_acr_upb_accept_pop_locked", 0n, sym("a")]],
                  [
                    sym("$x11"),
                    [sym("<"), sym("out"), 0n],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("ep")], 32n, 0n],
                    [sym("sys-void"), sym("munmap"), sym("a"), 266240n]
                  ]
                ],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_acr_upb_accept_push_locked", 0n, sym("a"), sym("fd")],
                  [sym("set!"), sym("out"), sym("fd")]
                ]
              ]
            ]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("lk")]
        ],
        [sym("ret"), sym("out")]
      ]
    ]
  ];
}

/** Emit strict listener cancellation and retirement. Only terminal CQEs release active tokens. */
// local
function xaAcrUpbAcceptCloseRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_upb_accept_close",
      [[sym("$x7"), sym("h"), sym("fd")]],
      sym("i64"),
      [
        sym("if"),
        [
          sym("or"),
          [
            sym("=="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0n],
            0n
          ],
          [
            sym("=="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_accept_ok"]], 0n],
            0n
          ],
          [sym("=="), [sym("call"), "rt_acr_upb_accept_kind", sym("h")], 0n]
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("$x9"),
        [sym("sb"), [sym("call"), "rt_acr_reactor_lock_home", sym("fd")]],
        [
          sym("$x8"),
          [
            sym("r"),
            [sym("call"), "rt_acr_upb_accept_ring_locked", sym("sb")],
            sym("a"),
            [
              sym("if"),
              [sym("=="), sym("r"), 0n],
              0n,
              [sym("call"), "rt_acr_upb_accept_state", sym("r"), sym("fd")]
            ]
          ],
          [
            sym("$x11"),
            [sym("=="), sym("a"), 0n],
            [sym("call-void"), "rt_spin_unlock", sym("sb")],
            [sym("ret"), 0n]
          ],
          [
            sym("$x9"),
            [
              sym("bits"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n],
              sym("id"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n]
            ],
            [
              sym("$x11"),
              [sym("or"), [sym("=="), sym("id"), 0n], [sym("=="), [sym("and"), sym("bits"), 1n], 0n]],
              [sym("call-void"), "rt_acr_upb_accept_drop_locked", sym("sb"), sym("r"), sym("a")],
              [sym("call-void"), "rt_spin_unlock", sym("sb")],
              [sym("ret"), 0n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n, [sym("or"), sym("bits"), 2n]],
            [sym("call-void"), "rt_acr_upb_accept_clear_locked", sym("r"), sym("a")],
            [
              sym("$x13"),
              [sym("and"), sym("bits"), 16n],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("r")],
                  4152n,
                  [sym("+"), [sym("$x6"), sym("r"), 4152n], 1n]
                ],
                [sym("call"), "rt_acr_uring_cancel_token_locked", sym("r"), sym("id")]
              ]
            ]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("sb")]
        ],
        [sym("call-void"), "rt_acr_uring_close_sync", sym("sb"), 0n, 1n],
        [sym("tailcall"), "rt_acr_upb_accept_await", sym("sb"), sym("fd")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_await",
      [[sym("$x7"), sym("sb"), sym("fd")]],
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("cw"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n],
          sym("ts"),
          [sym("ptr->i64"), [sym("alloca"), 16n]],
          sym("tries"),
          0n
        ],
        [sym("$x3"), [sym("i64->ptr"), sym("ts")], 0n, 0n, 8n, 20000n],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [sym("call-void"), "rt_spin_lock", sym("sb")],
          [
            sym("$x8"),
            [
              sym("r"),
              [sym("call"), "rt_acr_upb_accept_ring_locked", sym("sb")],
              sym("a"),
              [
                sym("if"),
                [sym("=="), sym("r"), 0n],
                0n,
                [sym("call"), "rt_acr_upb_accept_state", sym("r"), sym("fd")]
              ]
            ],
            [
              sym("$x11"),
              [
                sym("or"),
                [sym("=="), sym("a"), 0n],
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n], 0n]
              ],
              [
                sym("if"),
                [sym("!="), sym("a"), 0n],
                [sym("call-void"), "rt_acr_upb_accept_drop_locked", sym("sb"), sym("r"), sym("a")]
              ],
              [sym("call-void"), "rt_spin_unlock", sym("sb")],
              [sym("ret"), 0n]
            ],
            [
              sym("$x11"),
              [sym(">="), sym("tries"), 64n],
              [sym("sys-void"), sym("shutdown"), sym("fd"), 2n],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("a")],
                32n,
                [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n], 8n]
              ],
              [sym("call-void"), "rt_acr_uring_kick", sym("sb")],
              [sym("call-void"), "rt_spin_unlock", sym("sb")],
              [sym("ret"), 1n]
            ]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("sb")],
          [sym("$x13"), [sym("and"), sym("tries"), 15n], [sym("call-void"), "rt_acr_uring_kick", sym("sb")]],
          [
            sym("if"),
            [sym("!="), sym("cw"), 0n],
            [sym("call-void"), "rt_acr_reactor_poll_shard", sym("cw"), 0n, 0n, 0n, 0n]
          ],
          [sym("if"), [sym(">"), sym("tries"), 8n], [sym("sys-void"), sym("nanosleep"), sym("ts"), 0n]],
          [sym("set!"), sym("tries"), [sym("+"), sym("tries"), 1n]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_retire_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("wake0")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("a"), [sym("$x6"), sym("r"), 4104n], sym("wake"), sym("wake0")],
        [sym("if"), [sym("=="), sym("a"), 0n], [sym("ret"), sym("wake")]],
        [
          sym("$x9"),
          [sym("tailp"), [sym("$x6"), sym("r"), 64n], sym("headp"), [sym("$x6"), sym("r"), 56n]],
          [
            sym("store-rel"),
            sym("i32"),
            [sym("i64->ptr"), sym("tailp")],
            0n,
            [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("headp")], 0n]
          ],
          [
            sym("while"),
            [sym("!="), sym("a"), 0n],
            [
              sym("$x8"),
              [
                sym("fd"),
                [sym("$x6"), sym("a"), 16n],
                sym("id"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n],
                sym("tail"),
                [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("headp")], 0n]]
              ],
              [
                sym("$x11"),
                [
                  sym("and"),
                  [sym("!="), sym("id"), 0n],
                  [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n], 1n], 0n]
                ],
                [
                  sym("call-void"),
                  "rt_acr_uring_sqe",
                  sym("r"),
                  sym("tail"),
                  14n,
                  -1n,
                  sym("id"),
                  [sym("xor"), sym("id"), -1n]
                ],
                [
                  sym("store-rel"),
                  sym("i32"),
                  [sym("i64->ptr"), sym("tailp")],
                  0n,
                  [sym("trunc"), sym("i32"), [sym("+"), sym("tail"), 1n]]
                ],
                [
                  sym("set!"),
                  sym("wake"),
                  [sym("call"), "rt_acr_upb_accept_retire_cancel_locked", sym("sb"), sym("r"), sym("wake")]
                ],
                [
                  sym("store-rel"),
                  sym("i32"),
                  [sym("i64->ptr"), sym("tailp")],
                  0n,
                  [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("headp")], 0n]
                ]
              ],
              [
                sym("let-mv"),
                [[sym("w"), sym("i64")], [sym("_taken"), sym("i64")]],
                [sym("call"), "rt_acr_upb_accept_deliver_locked", sym("sb"), sym("fd"), -1000n, 1n, sym("wake")],
                [sym("set!"), sym("wake"), sym("w")]
              ]
            ],
            [sym("set!"), sym("a"), [sym("$x6"), sym("a"), 0n]]
          ]
        ],
        [
          sym("set!"),
          sym("wake"),
          [sym("call"), "rt_acr_upb_accept_drain_locked", sym("sb"), sym("r"), sym("wake"), 6n]
        ],
        [
          sym("while"),
          [sym("!="), [sym("$x6"), sym("r"), 4104n], 0n],
          [
            sym("call-void"),
            "rt_acr_upb_accept_save_locked",
            sym("sb"),
            sym("r"),
            [sym("$x6"), sym("r"), 4104n]
          ]
        ],
        [sym("ret"), sym("wake")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_save_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("a")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x8"),
        [
          sym("h"),
          [sym("$x6"), sym("a"), 56n],
          sym("lk"),
          [sym("call"), "rt_acr_tcp_fd_lock_ptr", sym("h")]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("$x9"),
          [sym("ep"), [sym("call"), "rt_acr_tcp_fd_slot_locked", sym("h")]],
          [
            sym("$x11"),
            [
              sym("and"),
              [sym("!="), sym("ep"), 0n],
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 24n], 0n]
            ],
            [sym("call-void"), "rt_acr_upb_accept_detach_locked", sym("r"), sym("a")],
            [
              sym("$x9"),
              [sym("old"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 32n]],
              [
                sym("$x13"),
                sym("old"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("ep")], 32n, sym("a")],
                [
                  sym("progn"),
                  [
                    sym("$x9"),
                    [sym("fd"), [sym("call"), "rt_acr_upb_accept_pop_locked", sym("r"), sym("a")]],
                    [
                      sym("while"),
                      [sym(">="), sym("fd"), 0n],
                      [sym("call-void"), "rt_acr_upb_accept_push_locked", 0n, sym("old"), sym("fd")],
                      [sym("set!"), sym("fd"), [sym("call"), "rt_acr_upb_accept_pop_locked", sym("r"), sym("a")]]
                    ]
                  ],
                  [sym("sys-void"), sym("munmap"), sym("a"), 266240n]
                ]
              ]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("lk")],
            [sym("ret")]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("lk")],
        [sym("call-void"), "rt_acr_upb_accept_drop_locked", sym("sb"), sym("r"), sym("a")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_retire_cancel_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("wake0")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("wake"), sym("wake0")],
        [
          sym("while"),
          [sym("!="), [sym("call"), "rt_acr_uring_pending", sym("r")], 0n],
          [
            sym("$x9"),
            [sym("rc"), [sym("call"), "rt_acr_uring_enter", sym("r"), 1n, 0n, 1n, 0n, 0n]],
            [
              sym("set!"),
              sym("wake"),
              [sym("call"), "rt_acr_upb_accept_drain_locked", sym("sb"), sym("r"), sym("wake"), 2n]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("<"), sym("rc"), 0n],
                [sym("!="), sym("rc"), -4n],
                [sym("!="), sym("rc"), -16n],
                [sym("!="), sym("rc"), -11n]
              ],
              [sym("break")]
            ]
          ]
        ],
        [sym("ret"), sym("wake")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_accept_drain_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("wake0"), sym("mask")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("wake"), sym("wake0")],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("while"),
            [sym("!="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n],
            [
              sym("set!"),
              sym("wake"),
              [sym("call"), "rt_acr_uring_harvest_locked", sym("sb"), sym("r"), sym("wake")]
            ]
          ],
          [
            sym("$x13"),
            [sym("and"), [sym("call"), "rt_acr_uring_needs_enter", sym("r")], sym("mask")],
            [sym("ret"), sym("wake")]
          ],
          [
            sym("$x9"),
            [sym("rc"), [sym("call"), "rt_acr_uring_enter", sym("r"), 0n, 0n, 1n, 0n, 0n]],
            [
              sym("$x11"),
              [
                sym("and"),
                [sym("<"), sym("rc"), 0n],
                [sym("!="), sym("rc"), -4n],
                [sym("!="), sym("rc"), -16n],
                [sym("!="), sym("rc"), -11n]
              ],
              [
                sym("while"),
                [sym("!="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n],
                [
                  sym("set!"),
                  sym("wake"),
                  [sym("call"), "rt_acr_uring_harvest_locked", sym("sb"), sym("r"), sym("wake")]
                ]
              ],
              [sym("ret"), sym("wake")]
            ]
          ]
        ],
        [sym("ret"), sym("wake")]
      ]
    ]
  ];
}

/**
 * Emit ordinary SEND/RECV SQE staging without touching SEND_ZC ownership or test state.
 * The zero-copy variant shares the same SQ layout but publishes an independent slab.
 */
// local
function xaAcrUpbPutSqeForm(zc: unknown): unknown {
  return [sym("routine"), (al_truthy(zc) ? "rt_acr_upb_put_zc_sqe" : "rt_acr_upb_put_sqe"), [[sym("r"), sym("i64")], [sym("id"), sym("i64")], [sym("w"), sym("i64")], [sym("ms"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("if"), [sym("and"), [sym(">="), [sym("call"), "rt_acr_uring_pending", sym("r")], [sym("call"), "rt_acr_uring_batch_limit", sym("r")]], [sym("=="), [sym("call"), "rt_acr_uring_flush_locked", sym("r")], 0n]], [sym("ret"), 0n]], [sym("let*"), [[sym("st"), sym("ptr"), [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 64n]]], [sym("tail"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 0n]]], [sym("slot"), sym("i64"), [sym("and"), sym("tail"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 80n]]], [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 24n], [sym("shl"), sym("slot"), 6n]]]]], ...(
    al_truthy(zc)
      ? [[sym("call-void"), "rt_acr_zc_publish", sym("r"), sym("id"), sym("w")]]
      : null
  ), [sym("store"), sym("i64"), sym("p"), 0n, [sym("or"), (al_truthy(zc) ? 524335n : [sym("if"), [sym("!="), sym("ms"), 0n], 204827n, 26n]), [sym("shl"), [sym("-"), [sym("and"), sym("id"), 131071n], 1n], 32n]]], [sym("store"), sym("i64"), sym("p"), 8n, 0n], [sym("store"), sym("i64"), sym("p"), 16n, [sym("if"), [sym("!="), sym("ms"), 0n], 0n, [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 184n]]], [sym("store"), sym("i64"), sym("p"), 24n, [sym("if"), [sym("!="), sym("ms"), 0n], 0n, [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 192n], [sym("shl"), 16384n, 32n]]]], [sym("store"), sym("i64"), sym("p"), 32n, sym("id")], [sym("store"), sym("i64"), sym("p"), 40n, sym("ms")], [sym("store"), sym("i64"), sym("p"), 48n, 0n], [sym("store"), sym("i64"), sym("p"), 56n, 0n], [sym("store"), sym("i32"), [sym("i64->ptr"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 72n], [sym("shl"), sym("slot"), 2n]]], 0n, [sym("trunc"), sym("i32"), sym("slot")]], [sym("store-rel"), sym("i32"), sym("st"), 0n, [sym("trunc"), sym("i32"), [sym("+"), sym("tail"), 1n]]], [sym("let"), [[sym("off"), sym("i64"), [sym("if"), [sym("!="), sym("ms"), 0n], 320n, 328n]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], sym("off"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], sym("off")], 1n]]], ...(
    al_truthy(zc)
      ? [
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4320n], 0n],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4320n], 3n],
              [sym("call"), "rt_acr_uring_flush_locked", sym("r")]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n],
            [sym("ret"), 0n]
          ]
        ]
      ]
      : null
  ), [sym("ret"), 1n]]];
}

/** Return the SQE and stash routines, including the forget hook for a closing fd. */
// local
function xaAcrUpbStashRoutines(): unknown {
  return [[sym("routine"), "rt_acr_upb_sqe_locked", [[sym("r"), sym("i64")], [sym("id"), sym("i64")], [sym("w"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("if"), [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n], [sym("ret"), 0n]], [sym("let"), [[sym("kind"), sym("i64"), [sym("shr"), sym("id"), 60n]]], [sym("if"), [sym("=="), sym("kind"), 6n], [sym("progn"), [sym("if"), [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("call"), "rt_acr_upb_ent", sym("r"), [sym("-"), [sym("and"), sym("id"), 131071n], 1n]]], 0n], sym("id")], [sym("ret"), 1n]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 192n, [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 192n], 1n]], [sym("tailcall"), "rt_acr_upb_put_sqe", sym("r"), sym("id"), sym("w"), 1n]]], [sym("if"), [sym("=="), sym("kind"), 4n], [sym("if"), [sym("u>"), [sym("and"), sym("id"), 131071n], 65536n], [sym("tailcall"), "rt_acr_upb_accept_sqe_locked", sym("r"), sym("id")], [sym("tailcall"), "rt_acr_upb_put_sqe", sym("r"), sym("id"), sym("w"), 0n]]], [sym("if"), [sym("=="), sym("kind"), 5n], [sym("tailcall"), "rt_acr_udp_stage", sym("r"), sym("id")]], [sym("tailcall"), "rt_acr_upb_put_zc_sqe", sym("r"), sym("id"), sym("w"), 0n]]], xaAcrUpbPutSqeForm(null), xaAcrUpbPutSqeForm(true), [sym("routine"), "rt_acr_upb_push_locked", [[sym("r"), sym("i64")], [sym("e"), sym("i64")], [sym("bid"), sym("i64")], [sym("n"), sym("i64")]], sym("->"), null, [sym("attrs"), sym("noguard")], [sym("let*"), [[sym("meta"), sym("i64"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4064n], 4096n]], [sym("m"), sym("i64"), [sym("+"), sym("meta"), [sym("shl"), sym("bid"), 3n]]], [sym("tail"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("e")], 12n]]]], [sym("store"), sym("i32"), [sym("i64->ptr"), sym("m")], 0n, [sym("trunc"), sym("i32"), 0n]], [sym("store"), sym("i32"), [sym("i64->ptr"), sym("m")], 4n, [sym("trunc"), sym("i32"), sym("n")]], [sym("if"), [sym("!="), sym("tail"), 0n], [sym("store"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("meta"), [sym("shl"), [sym("-"), sym("tail"), 1n], 3n]]], 0n, [sym("trunc"), sym("i32"), [sym("+"), sym("bid"), 1n]]], [sym("store"), sym("i32"), [sym("i64->ptr"), sym("e")], 8n, [sym("trunc"), sym("i32"), [sym("+"), sym("bid"), 1n]]]], [sym("store"), sym("i32"), [sym("i64->ptr"), sym("e")], 12n, [sym("trunc"), sym("i32"), [sym("+"), sym("bid"), 1n]]]]], [sym("routine"), "rt_acr_upb_take_locked", [[sym("r"), sym("i64")], [sym("e"), sym("i64")], [sym("dst"), sym("i64")], [sym("max"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("let"), [[sym("got"), sym("i64"), 0n], [sym("meta"), sym("i64"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4064n], 4096n]], [sym("base"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4072n]]], [sym("while"), [sym("and"), [sym("<"), sym("got"), sym("max")], [sym("!="), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("e")], 8n], [sym("trunc"), sym("i32"), 0n]]], [sym("let*"), [[sym("bid"), sym("i64"), [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("e")], 8n]], 1n]], [sym("m"), sym("i64"), [sym("+"), sym("meta"), [sym("shl"), sym("bid"), 3n]]], [sym("off"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 16n]], [sym("left"), sym("i64"), [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("m")], 4n]], sym("off")]], [sym("k"), sym("i64"), [sym("if"), [sym(">"), sym("left"), [sym("-"), sym("max"), sym("got")]], [sym("-"), sym("max"), sym("got")], sym("left")]]], [sym("if"), [sym(">"), sym("k"), 0n], [sym("memcpy"), [sym("i64->ptr"), [sym("+"), sym("dst"), sym("got")]], [sym("i64->ptr"), [sym("+"), [sym("+"), sym("base"), [sym("shl"), sym("bid"), 12n]], sym("off")]], sym("k")]], [sym("set!"), sym("got"), [sym("+"), sym("got"), sym("k")]], [sym("if"), [sym("=="), sym("k"), sym("left")], [sym("progn"), [sym("store"), sym("i32"), [sym("i64->ptr"), sym("e")], 8n, [sym("load"), sym("i32"), [sym("i64->ptr"), sym("m")], 0n]], [sym("if"), [sym("=="), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("e")], 8n], [sym("trunc"), sym("i32"), 0n]], [sym("store"), sym("i32"), [sym("i64->ptr"), sym("e")], 12n, [sym("trunc"), sym("i32"), 0n]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 16n, 0n], [sym("call-void"), "rt_acr_upb_recycle_locked", sym("r"), sym("bid")]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 16n, [sym("+"), sym("off"), sym("k")]]]]], [sym("ret"), sym("got")]]], [sym("routine"), "rt_acr_upb_forget_locked", [[sym("sb"), sym("i64")], [sym("r"), sym("i64")], [sym("fd"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("if"), [sym("or"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4064n], 0n], [sym("u>="), sym("fd"), 65536n]], [sym("ret"), 0n]], [sym("let*"), [[sym("e"), sym("i64"), [sym("call"), "rt_acr_upb_ent", sym("r"), sym("fd")]], [sym("id"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n]], [sym("meta"), sym("i64"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4064n], 4096n]]], [sym("while"), [sym("!="), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("e")], 8n], [sym("trunc"), sym("i32"), 0n]], [sym("let"), [[sym("bid"), sym("i64"), [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("e")], 8n]], 1n]]], [sym("store"), sym("i32"), [sym("i64->ptr"), sym("e")], 8n, [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("meta"), [sym("shl"), sym("bid"), 3n]]], 0n]], [sym("call-void"), "rt_acr_upb_recycle_locked", sym("r"), sym("bid")]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n, 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 8n, 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 16n, 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 24n, 0n], [sym("if"), [sym("!="), sym("id"), 0n], [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 208n, [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 208n], 1n]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 360n, [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 360n], 1n]], [sym("if"), [sym("=="), [sym("call"), "rt_acr_uring_cancel_token_locked", sym("r"), sym("id")], 0n], [sym("ret"), 2n]], [sym("if"), [sym("!="), [sym("call"), "rt_acr_uring_local_p", sym("sb")], 0n], [sym("ret"), 1n]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 248n, [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 248n], 1n]], [sym("call-void"), "rt_acr_uring_kick", sym("sb")]]], [sym("ret"), 0n]]]];
}

/** Return the direct single-reader CQE->waiter fast-delivery form for rt_acr_upb_ms_cqe_locked. */
// local
function xaAcrUpbMsCqeFastForm(): unknown {
  return [
    sym("if"),
    [
      sym("and"),
      [sym("!="), sym("buf"), 0n],
      [sym(">"), sym("res"), 0n],
      [
        sym("=="),
        [sym("load"), sym("i32"), [sym("i64->ptr"), sym("e")], 8n],
        [sym("trunc"), sym("i32"), 0n]
      ]
    ],
    [
      sym("let*"),
      [
        [
          sym("fdst"),
          sym("i64"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_fdst"]], 0n]
        ],
        [
          sym("slot"),
          sym("i64"),
          [sym("if"), [sym("!="), sym("fdst"), 0n], [sym("+"), sym("fdst"), [sym("shl"), sym("fd"), 6n]], 0n]
        ],
        [
          sym("w"),
          sym("i64"),
          [
            sym("if"),
            [sym("!="), sym("slot"), 0n],
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8n],
            0n
          ]
        ]
      ],
      [
        sym("if"),
        [
          sym("and"),
          [sym("!="), sym("w"), 0n],
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n], 4n],
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n], 0n],
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 88n], 0n],
          [sym("<="), sym("res"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 192n]]
        ],
        [
          sym("let*"),
          [
            [sym("base"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4072n]],
            [sym("ring"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4064n]],
            [sym("tail"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4080n]],
            [
              sym("re"),
              sym("i64"),
              [
                sym("+"),
                sym("ring"),
                [
                  sym("shl"),
                  [
                    sym("and"),
                    sym("tail"),
                    [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 376n], 1n]
                  ],
                  4n
                ]
              ]
            ],
            [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n]],
            [sym("prv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n]],
            [
              sym("rem"),
              sym("i64"),
              [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32n], 1n]
            ]
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 184n]],
            [sym("i64->ptr"), [sym("+"), sym("base"), [sym("shl"), sym("bid"), 12n]]],
            sym("res")
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("re")],
            0n,
            [sym("+"), sym("base"), [sym("shl"), sym("bid"), 12n]]
          ],
          [sym("store"), sym("i32"), [sym("i64->ptr"), sym("re")], 8n, [sym("trunc"), sym("i32"), 4096n]],
          [
            sym("store"),
            sym("i16"),
            [sym("i64->ptr"), sym("re")],
            12n,
            [sym("trunc"), sym("i16"), sym("bid")]
          ],
          [sym("set!"), sym("tail"), [sym("and"), [sym("+"), sym("tail"), 1n], 65535n]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4080n, sym("tail")],
          [
            sym("store-rel"),
            sym("i16"),
            [sym("i64->ptr"), sym("ring")],
            14n,
            [sym("trunc"), sym("i16"), sym("tail")]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("r")],
            344n,
            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 344n], 1n]
          ],
          [
            sym("if"),
            [sym("=="), [sym("and"), sym("flags"), 2n], 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n, 0n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 272n, 1n],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("flags"), 2n], 0n],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("r")],
              200n,
              [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 200n], 1n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("prv"), 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prv")], 0n, sym("nxt")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 24n, sym("nxt")]
          ],
          [
            sym("if"),
            [sym("!="), sym("nxt"), 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], 8n, sym("prv")]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 128n, 0n],
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 280n], sym("w")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 280n, sym("nxt")]
          ],
          [
            sym("if"),
            [sym("=="), sym("rem"), 0n],
            [
              sym("progn"),
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 80n, 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 40n, 0n]
            ]
          ],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 32n, sym("rem")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n, sym("res")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, sym("wake0")],
          [sym("ret"), sym("w")]
        ]
      ]
    ]
  ];
}

/**
 * Return the completion-side routines: multishot RECV and SEND CQE delivery, SEND
 * cancellation and ring teardown. Each keeps kernel-visible memory reserved until it is safe.
 */
// local
function xaAcrUpbCqeRoutines(): unknown {
  return [[sym("routine"), "rt_acr_upb_dirty_mark_locked", [[sym("r"), sym("i64")], [sym("fd"), sym("i64")]], sym("->"), null, [sym("attrs"), sym("noguard")], [sym("let"), [[sym("e"), sym("i64"), [sym("call"), "rt_acr_upb_ent", sym("r"), sym("fd")]]], [sym("if"), [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 16n], -4294967296n], 0n], [sym("ret")]], [sym("let"), [[sym("tail"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4216n]]], [sym("if"), [sym("=="), sym("tail"), 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4208n, [sym("+"), sym("fd"), 1n]], [sym("let"), [[sym("te"), sym("i64"), [sym("call"), "rt_acr_upb_ent", sym("r"), [sym("-"), sym("tail"), 1n]]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("te")], 16n, [sym("or"), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("te")], 16n], 4294967295n], [sym("shl"), [sym("+"), sym("fd"), 2n], 32n]]]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4216n, [sym("+"), sym("fd"), 1n]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 16n, [sym("or"), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 16n], 4294967295n], [sym("shl"), 1n, 32n]]]]]], [sym("routine"), "rt_acr_upb_ms_cqe_locked", [[sym("sb"), sym("i64")], [sym("r"), sym("i64")], [sym("id"), sym("i64")], [sym("res"), sym("i64")], [sym("flags"), sym("i64")], [sym("wake0"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("let*"), [[sym("fd"), sym("i64"), [sym("-"), [sym("and"), sym("id"), 131071n], 1n]], [sym("e"), sym("i64"), [sym("call"), "rt_acr_upb_ent", sym("r"), sym("fd")]], [sym("bid"), sym("i64"), [sym("and"), [sym("shr"), sym("flags"), 16n], 65535n]], [sym("buf"), sym("i64"), [sym("if"), [sym("and"), [sym("!="), [sym("and"), sym("flags"), 1n], 0n], [sym("!="), sym("res"), -105n], [sym("u<"), sym("bid"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 376n]]], 1n, 0n]]], [sym("if"), [sym("!="), sym("buf"), 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 336n, [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 336n], 1n]]], [sym("if"), [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n], sym("id")], [sym("progn"), [sym("if"), [sym("!="), sym("buf"), 0n], [sym("call-void"), "rt_acr_upb_recycle_locked", sym("r"), sym("bid")]], [sym("ret"), sym("wake0")]]], xaAcrUpbMsCqeFastForm(), [sym("if"), [sym("!="), sym("buf"), 0n], [sym("if"), [sym(">"), sym("res"), 0n], [sym("call-void"), "rt_acr_upb_push_locked", sym("r"), sym("e"), sym("bid"), sym("res")], [sym("call-void"), "rt_acr_upb_recycle_locked", sym("r"), sym("bid")]]], [sym("if"), [sym("=="), [sym("and"), sym("flags"), 2n], 0n], [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n, 0n], [sym("if"), [sym("=="), sym("res"), -105n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 352n, [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 352n], 1n]]], [sym("if"), [sym("or"), [sym("=="), sym("res"), 0n], [sym("and"), [sym("<"), sym("res"), 0n], [sym("!="), sym("res"), -105n], [sym("!="), sym("res"), -125n]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 24n, [sym("if"), [sym("=="), sym("res"), 0n], 1n, sym("res")]]]]], [sym("if"), [sym(">"), sym("res"), 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 272n, 1n]], [sym("if"), [sym("!="), [sym("and"), sym("flags"), 2n], 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 200n, [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 200n], 1n]]], [sym("call-void"), "rt_acr_upb_dirty_mark_locked", sym("r"), sym("fd")], [sym("ret"), sym("wake0")]]], [sym("routine"), "rt_acr_upb_deliver_locked", [[sym("sb"), sym("i64")], [sym("r"), sym("i64")], [sym("fd"), sym("i64")], [sym("wake0"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("let"), [[sym("e"), sym("i64"), [sym("call"), "rt_acr_upb_ent", sym("r"), sym("fd")]], [sym("wake"), sym("i64"), sym("wake0")]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 16n, [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 16n], 4294967295n]], [sym("let-mv"), [[sym("c0"), sym("i64")], [sym("noff"), sym("i64")]], [sym("call"), "rt_acr_reactor_fd_iter", [sym("+"), sym("sb"), 24n], sym("fd")], [sym("let"), [[sym("w"), sym("i64"), sym("c0")]], [sym("while"), [sym("!="), sym("w"), 0n], [sym("let"), [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("noff")]], 0n]]], [sym("if"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n], 4n], [sym("let"), [[sym("rc"), sym("i64"), [sym("call"), "rt_acr_upb_take_locked", sym("r"), sym("e"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 184n], [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 192n]]]], [sym("if"), [sym("=="), sym("rc"), 0n], [sym("let"), [[sym("end"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 24n]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 24n, 0n], [sym("set!"), sym("rc"), [sym("if"), [sym("=="), sym("end"), 1n], -2000n, [sym("if"), [sym("!="), sym("end"), 0n], sym("end"), [sym("if"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n], 0n], -105n, 0n]]]]]], [sym("if"), [sym("=="), sym("rc"), 0n], [sym("ret"), sym("wake")]], [sym("call-void"), "rt_acr_reactor_unlink_locked", [sym("+"), sym("sb"), 24n], sym("w")], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n, sym("rc")], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, sym("wake")], [sym("set!"), sym("wake"), sym("w")]]], [sym("set!"), sym("w"), sym("n")]]]]], [sym("ret"), sym("wake")]]], [sym("routine"), "rt_acr_upb_flush_dirty_locked", [[sym("sb"), sym("i64")], [sym("r"), sym("i64")], [sym("wake0"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("if"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4064n], 0n], [sym("ret"), sym("wake0")]], [sym("let"), [[sym("wake"), sym("i64"), sym("wake0")]], [sym("while"), [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4208n], 0n], [sym("let*"), [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4208n]], [sym("fd"), sym("i64"), [sym("-"), sym("cur"), 1n]], [sym("e"), sym("i64"), [sym("call"), "rt_acr_upb_ent", sym("r"), sym("fd")]], [sym("code"), sym("i64"), [sym("and"), [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 16n], 32n], 4294967295n]], [sym("next"), sym("i64"), [sym("if"), [sym("<="), sym("code"), 1n], 0n, [sym("-"), sym("code"), 1n]]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 16n, [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 16n], 4294967295n]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4208n, sym("next")], [sym("if"), [sym("=="), sym("next"), 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4216n, 0n]], [sym("set!"), sym("wake"), [sym("call"), "rt_acr_upb_deliver_locked", sym("sb"), sym("r"), sym("fd"), sym("wake")]]]], [sym("ret"), sym("wake")]]], [sym("routine"), "rt_acr_upb_find_locked", [[sym("whd"), sym("i64")], [sym("r"), sym("i64")], [sym("fd"), sym("i64")], [sym("id"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("let-mv"), [[sym("c0"), sym("i64")], [sym("noff"), sym("i64")]], [sym("call"), "rt_acr_reactor_fd_iter", sym("whd"), sym("fd")], [sym("let"), [[sym("w"), sym("i64"), sym("c0")]], [sym("while"), [sym("!="), sym("w"), 0n], [sym("if"), [sym("and"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 104n], sym("id")], [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112n], 3n]], [sym("ret"), sym("w")]], [sym("set!"), sym("w"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("noff")]], 0n]]]]], [sym("let"), [[sym("slot"), sym("i64"), [sym("+"), sym("r"), 4088n]]], [sym("while"), [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n], 0n], [sym("let"), [[sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]]], [sym("if"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 104n], sym("id")], [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n, [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n]], [sym("ret"), [sym("-"), 0n, sym("w")]]]], [sym("set!"), sym("slot"), sym("w")]]]], [sym("ret"), 0n]], [sym("routine"), "rt_acr_upb_cqe_locked", [[sym("sb"), sym("i64")], [sym("r"), sym("i64")], [sym("id"), sym("i64")], [sym("res"), sym("i64")], [sym("flags"), sym("i64")], [sym("wake0"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("let"), [[sym("kind"), sym("i64"), [sym("shr"), sym("id"), 60n]], [sym("rc"), sym("i64"), sym("res")]], [sym("if"), [sym("=="), sym("kind"), 6n], [sym("tailcall"), "rt_acr_upb_ms_cqe_locked", sym("sb"), sym("r"), sym("id"), sym("res"), sym("flags"), sym("wake0")]], [sym("if"), [sym("=="), sym("kind"), 4n], [sym("if"), [sym("u>"), [sym("and"), sym("id"), 131071n], 65536n], [sym("tailcall"), "rt_acr_upb_accept_cqe_locked", sym("sb"), sym("r"), sym("id"), sym("res"), sym("flags"), sym("wake0")]], [sym("if"), [sym("=="), sym("kind"), 5n], [sym("tailcall"), "rt_acr_udp_cqe", sym("sb"), sym("r"), sym("id"), sym("res"), sym("flags"), sym("wake0")], [sym("progn"), [sym("set!"), sym("rc"), [sym("call"), "rt_acr_zc_cqe", sym("r"), sym("id"), sym("res"), sym("flags")]], [sym("if"), [sym("!="), [sym("and"), sym("flags"), 8n], 0n], [sym("ret"), sym("wake0")]]]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 368n, [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 368n], 1n]], [sym("let*"), [[sym("whd"), sym("i64"), [sym("+"), sym("sb"), 24n]], [sym("w0"), sym("i64"), [sym("call"), "rt_acr_upb_find_locked", sym("whd"), sym("r"), [sym("-"), [sym("and"), sym("id"), 131071n], 1n], sym("id")]], [sym("w"), sym("i64"), [sym("if"), [sym("<"), sym("w0"), 0n], [sym("-"), 0n, sym("w0")], sym("w0")]]], [sym("if"), [sym("=="), sym("w"), 0n], [sym("ret"), sym("wake0")]], [sym("if"), [sym(">"), sym("w0"), 0n], [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n, [sym("if"), [sym("and"), [sym("<"), sym("w0"), 0n], [sym("<="), sym("rc"), 0n]], -125n, sym("rc")]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 176n, sym("flags")], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, sym("wake0")], [sym("ret"), sym("w")]]]]];
}

/**
 * Return the cancellation and teardown routines: reserved-waiter cancellation (oneshot ADDs and SEND
 * ops), ring retirement, and the test counters. None releases memory the kernel may still touch.
 */
// local
function xaAcrUpbCancelRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_uring_cancel_locked",
      [[sym("$x7"), sym("sb"), sym("w"), sym("res")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x11"),
        [sym("=="), [sym("$x6"), sym("w"), 112n], 3n],
        [sym("call-void"), "rt_acr_upb_cancel_locked", sym("sb"), sym("w"), sym("res")],
        [sym("ret")]
      ],
      [
        sym("$x9"),
        [sym("id"), [sym("$x6"), sym("w"), 104n]],
        [sym("$x3"), [sym("i64->ptr"), sym("w")], 48n, sym("res"), 104n, [sym("xor"), sym("id"), -1n]],
        [
          sym("if"),
          [sym(">"), sym("id"), 0n],
          [
            sym("$x9"),
            [sym("r"), [sym("$x6"), sym("sb"), 40n]],
            [sym("$x3"), [sym("i64->ptr"), sym("w")], 72n, 7n, 0n, [sym("$x6"), sym("r"), 144n]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 144n, sym("w")],
            [sym("call-void"), "rt_acr_uring_queue_locked", sym("sb"), sym("w")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_cancel_locked",
      [[sym("$x7"), sym("sb"), sym("w"), sym("res")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]]],
        [sym("if"), [sym("=="), sym("r"), 0n], [sym("ret")]],
        [
          sym("$x3"),
          [sym("i64->ptr"), sym("w")],
          160n,
          1n,
          168n,
          sym("res"),
          0n,
          [sym("$x6"), sym("r"), 4088n]
        ],
        [
          sym("$x3"),
          [sym("i64->ptr"), sym("r")],
          4088n,
          sym("w"),
          360n,
          [sym("+"), [sym("$x6"), sym("r"), 360n], 1n]
        ],
        [sym("call"), "rt_acr_uring_cancel_token_locked", sym("r"), [sym("$x6"), sym("w"), 104n]],
        [
          sym("if"),
          [sym("=="), [sym("call"), "rt_acr_uring_local_p", sym("sb")], 0n],
          [sym("call-void"), "rt_acr_uring_kick", sym("sb")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_retire_locked",
      [[sym("$x7"), sym("sb"), sym("r"), sym("wake0")]],
      sym("i64"),
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4304n, 1n],
      [sym("call-void"), "rt_acr_p3_discard_sq", sym("r")],
      [
        sym("$x8"),
        [sym("wake1"), [sym("call"), "rt_acr_upb_accept_retire_locked", sym("sb"), sym("r"), sym("wake0")]],
        [sym("set!"), sym("wake1"), [sym("call"), "rt_acr_p3_retire", sym("sb"), sym("r"), sym("wake1")]],
        [
          sym("$x8"),
          [
            sym("whd"),
            [sym("+"), sym("sb"), 24n],
            sym("wake"),
            [sym("call"), "rt_acr_uring_harvest_locked", sym("sb"), sym("r"), sym("wake1")],
            sym("w"),
            [sym("$x6"), sym("whd"), 0n]
          ],
          [
            sym("while"),
            [sym("!="), sym("w"), 0n],
            [
              sym("$x9"),
              [sym("n"), [sym("$x6"), sym("w"), 0n]],
              [
                sym("if"),
                [sym(">="), [sym("$x6"), sym("w"), 112n], 3n],
                [
                  sym("$x8"),
                  [
                    sym("e"),
                    [
                      sym("call"),
                      "rt_acr_upb_ent",
                      sym("r"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]
                    ],
                    sym("kind"),
                    [sym("$x6"), sym("w"), 112n],
                    sym("got"),
                    [
                      sym("if"),
                      [sym("!="), sym("kind"), 4n],
                      0n,
                      [
                        sym("call"),
                        "rt_acr_upb_take_locked",
                        sym("r"),
                        sym("e"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 184n],
                        [sym("$x6"), sym("w"), 192n]
                      ]
                    ],
                    sym("end"),
                    [
                      sym("if"),
                      [sym("or"), [sym(">"), sym("got"), 0n], [sym("!="), sym("kind"), 4n]],
                      0n,
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 24n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("end"), 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 24n, 0n]
                  ],
                  [sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                  [
                    sym("$x3"),
                    [sym("i64->ptr"), sym("w")],
                    48n,
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("=="), sym("kind"), 3n],
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 152n], 47n],
                        [sym("!="), [sym("call"), "rt_acr_zc_owned_p", sym("r"), [sym("$x6"), sym("w"), 104n]], 0n]
                      ],
                      -5n,
                      [
                        sym("if"),
                        [sym(">"), sym("got"), 0n],
                        sym("got"),
                        [
                          sym("if"),
                          [sym("=="), sym("end"), 1n],
                          -2000n,
                          [sym("if"), [sym("!="), sym("end"), 0n], sym("end"), -1000n]
                        ]
                      ]
                    ],
                    0n,
                    sym("wake")
                  ],
                  [sym("set!"), sym("wake"), sym("w")]
                ]
              ],
              [sym("set!"), sym("w"), sym("n")]
            ]
          ],
          [sym("set!"), sym("w"), [sym("$x6"), sym("r"), 4088n]],
          [
            sym("while"),
            [sym("!="), sym("w"), 0n],
            [
              sym("$x9"),
              [sym("n"), [sym("$x6"), sym("w"), 0n]],
              [sym("$x3"), [sym("i64->ptr"), sym("w")], 48n, -125n, 0n, sym("wake")],
              [sym("$x10"), sym("wake"), sym("w"), sym("w"), sym("n")]
            ]
          ],
          [sym("$x3"), [sym("i64->ptr"), sym("r")], 4088n, 0n, 368n, 0n],
          [sym("call-void"), "rt_acr_upb_spill_all_locked", sym("r")],
          [sym("ret"), sym("wake")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_test_stat",
      [[sym("which"), sym("i64")]],
      sym("i64"),
      [sym("$x16"), [sym("<"), sym("which"), 16n], "rt_acr_uring_test_stat", sym("which")],
      [
        sym("$x14"),
        [sym("=="), sym("which"), 25n],
        [
          sym("and"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_pbuf_on"]], 0n],
          65535n
        ]
      ],
      [
        sym("$x14"),
        [sym("=="), sym("which"), 36n],
        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_accept_ok"]], 0n]
      ],
      [sym("$x16"), [sym("=="), sym("which"), 40n], "rt_acr_upb_stg_cached"],
      [
        sym("$x14"),
        [sym("=="), sym("which"), 41n],
        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_upb_stg_miss"]], 0n]
      ],
      [
        sym("$x14"),
        [sym("=="), sym("which"), 42n],
        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_msg_cnt"]], 0n]
      ],
      [
        sym("$x16"),
        [
          sym("or"),
          [sym("and"), [sym(">="), sym("which"), 43n], [sym("<="), sym("which"), 52n]],
          [sym("=="), sym("which"), 55n],
          [sym("=="), sym("which"), 56n]
        ],
        "rt_acr_p3_stat_read",
        sym("which")
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("u>"), sym("which"), 58n],
          [sym("and"), [sym("u>"), sym("which"), 39n], [sym("u<"), sym("which"), 53n]],
          [
            sym("=="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0n],
            0n
          ]
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("$x9"),
        [
          sym("ws"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0n],
          sym("nw"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0n],
          sym("i"),
          0n,
          sym("n"),
          0n
        ],
        [
          sym("while"),
          [sym("and"), [sym("!="), sym("ws"), 0n], [sym("<"), sym("i"), sym("nw")]],
          [
            sym("$x9"),
            [sym("sb"), [sym("+"), sym("ws"), [sym("shl"), sym("i"), 7n]]],
            [sym("call-void"), "rt_spin_lock", sym("sb")],
            [
              sym("let"),
              [[sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]]],
              [
                sym("$x11"),
                [
                  sym("and"),
                  [
                    sym("or"),
                    [sym("=="), sym("which"), 54n],
                    [sym("=="), sym("which"), 57n],
                    [sym("=="), sym("which"), 58n]
                  ],
                  [sym("!="), sym("r"), 0n],
                  [sym(">"), [sym("$x6"), sym("r"), 160n], 0n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("r")],
                  4320n,
                  [sym("if"), [sym("=="), sym("which"), 54n], 1n, [sym("-"), sym("which"), 55n]]
                ],
                [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
              ],
              [
                sym("$x11"),
                [
                  sym("and"),
                  [sym("or"), [sym("=="), sym("which"), 26n], [sym("=="), sym("which"), 53n]],
                  [sym("!="), sym("r"), 0n],
                  [sym(">"), [sym("$x6"), sym("r"), 160n], 0n]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("which"), 53n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4312n, 1n]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n],
                [sym("call-void"), "rt_acr_uring_kick", sym("sb")],
                [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
              ],
              [
                sym("$x15"),
                [
                  sym("and"),
                  [sym("<"), sym("which"), 26n],
                  [sym("!="), sym("r"), 0n],
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4064n], 0n]
                ],
                sym("n"),
                [
                  sym("+"),
                  sym("n"),
                  [
                    sym("if"),
                    [sym("=="), sym("which"), 16n],
                    1n,
                    [sym("$x6"), sym("r"), [sym("+"), 320n, [sym("shl"), [sym("-"), sym("which"), 17n], 3n]]]
                  ]
                ]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym(">="), sym("which"), 27n],
                  [sym("<"), sym("which"), 40n],
                  [sym("!="), sym("r"), 0n]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("which"), 37n], [sym("=="), sym("which"), 39n]],
                  [
                    sym("progn"),
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("r")],
                      4232n,
                      [sym("if"), [sym("=="), sym("which"), 39n], 2n, 1n]
                    ],
                    [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
                  ],
                  [sym("$x23"), sym("n"), [sym("call"), "rt_acr_upb_accept_stat_locked", sym("r"), sym("which")]]
                ]
              ]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("sb")]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), sym("n")]
      ]
    ]
  ];
}

/** Return the actor-side routing routines that acquire and enable the home ring. */
// local
function xaAcrUpbBeginRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_upb_begin",
      [[sym("fd"), sym("i64")]],
      sym("i64"),
      [sym("tailcall"), "rt_acr_upb_begin_mode", sym("fd"), 1n]
    ],
    [
      sym("routine"),
      "rt_acr_upb_begin_mode",
      [[sym("$x7"), sym("fd"), sym("persist")]],
      sym("i64"),
      [sym("if"), [sym("u>="), sym("fd"), 65536n], [sym("ret"), 0n]],
      [sym("call-void"), "rt_acr_reactor_ensure"],
      [
        sym("$x9"),
        [sym("sb"), [sym("call"), "rt_acr_reactor_lock_route", sym("fd"), sym("persist")]],
        [
          sym("$x13"),
          [sym("call"), "rt_acr_uring_local_p", sym("sb")],
          [
            sym("progn"),
            [sym("$x12"), [sym("call"), "rt_acr_upb_pinned", sym("sb"), sym("fd")], [sym("ret"), sym("sb")]],
            [sym("call-void"), "rt_spin_unlock", sym("sb")],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("let"),
          [[sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]]],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("r"), 0n],
              [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 232n], 0n],
              [sym(">="), [sym("$x6"), sym("r"), 160n], 0n],
              [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 240n], 8192n], 0n]
            ],
            [sym("call"), "rt_acr_uring_enable_locked", sym("r")]
          ],
          [
            sym("$x11"),
            [
              sym("or"),
              [sym("=="), sym("r"), 0n],
              [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n],
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 232n], 0n],
              [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 240n], 8192n], 0n]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("r"), 0n],
                [sym("!="), [sym("call"), "rt_acr_upb_pinned", sym("sb"), sym("fd")], 0n]
              ],
              [sym("ret"), sym("sb")]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("sb")],
            [sym("ret"), 0n]
          ],
          [
            sym("$x13"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 376n],
            [
              sym("$x9"),
              [sym("n"), [sym("call"), "rt_acr_upb_setup", sym("r")]],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("r")],
                376n,
                [sym("if"), [sym("=="), sym("n"), 0n], -1n, sym("n")]
              ]
            ]
          ],
          [
            sym("$x11"),
            [sym("<="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 376n], 0n],
            [sym("call-void"), "rt_spin_unlock", sym("sb")],
            [sym("ret"), 0n]
          ],
          [sym("ret"), [sym("or"), sym("sb"), 1n]]
        ]
      ]
    ]
  ];
}

/** Return the actor-side parking, token allocation, stream check and waiter fill routines. */
// local
function xaAcrUpbOpRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_upb_park",
      [[sym("$x7"), sym("sb"), sym("w"), sym("subtype")]],
      sym("i64"),
      [sym("tailcall"), "rt_acr_upb_park_wk", sym("sb"), sym("w"), sym("subtype"), 0n]
    ],
    [
      sym("routine"),
      "rt_acr_upb_park_wk",
      [[sym("$x7"), sym("sb"), sym("w"), sym("subtype"), sym("wk")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("r"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n],
          sym("act"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 40n],
          sym("dl"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n],
          sym("kind"),
          [sym("$x6"), sym("w"), 112n],
          sym("op"),
          [sym("if"), [sym("=="), sym("kind"), 3n], 1n, 0n],
          sym("owner"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 64n],
          sym("cw"),
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("op"), 0n], [sym("!="), sym("owner"), 0n]],
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n],
            0n
          ],
          sym("local"),
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("cw"), 0n],
              [
                sym("=="),
                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 72n], 1n],
                sym("owner")
              ]
            ],
            1n,
            0n
          ],
          sym("defer_rel"),
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("local"), 0n],
              [sym("or"), [sym("=="), sym("kind"), 4n], [sym("=="), sym("kind"), 6n]],
              [sym(">="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n], 50000000n]
            ],
            1n,
            0n
          ]
        ],
        [
          sym("$x11"),
          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n],
          [
            sym("if"),
            [sym("=="), sym("kind"), 8n],
            [
              sym("call-void"),
              "rt_acr_udp_wait_cancelled",
              sym("sb"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]
            ]
          ],
          [sym("call-void"), "rt_acr_upb_unlock_wake", sym("sb"), sym("wk")],
          [sym("ret"), -4n]
        ],
        [
          sym("$x13"),
          [sym("call"), "rt_acr_tcp_fd_live_p", [sym("-"), [sym("$x6"), sym("w"), 64n], 1n]],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("=="), sym("kind"), 8n],
              [
                sym("call-void"),
                "rt_acr_udp_wait_cancelled",
                sym("sb"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]
              ]
            ],
            [sym("call-void"), "rt_acr_upb_unlock_wake", sym("sb"), sym("wk")],
            [sym("ret"), -9n]
          ]
        ],
        [
          sym("$x12"),
          sym("defer_rel"),
          [
            sym("progn"),
            [sym("set!"), sym("dl"), 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n, 0n]
          ]
        ],
        [
          sym("$x3"),
          [sym("i64->ptr"), sym("w")],
          48n,
          0n,
          56n,
          0n,
          72n,
          0n,
          80n,
          0n,
          88n,
          0n,
          104n,
          0n,
          160n,
          0n
        ],
        [
          sym("$x12"),
          sym("op"),
          [
            sym("$x9"),
            [
              sym("tok"),
              [
                sym("call"),
                "rt_acr_upb_token_locked",
                sym("r"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n],
                sym("subtype")
              ]
            ],
            [
              sym("$x11"),
              [sym("=="), sym("tok"), 0n],
              [sym("call-void"), "rt_acr_upb_unlock_wake", sym("sb"), sym("wk")],
              [sym("ret"), -1000n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 104n, sym("tok")]
          ]
        ],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 216n, 0n],
        [
          sym("$x11"),
          [
            sym("and"),
            [sym("!="), sym("dl"), 0n],
            [sym("<"), [sym("call"), "rt_acr_reactor_heap_push", sym("sb"), sym("w")], 0n]
          ],
          [
            sym("if"),
            [sym("=="), sym("kind"), 8n],
            [
              sym("call-void"),
              "rt_acr_udp_wait_cancelled",
              sym("sb"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]
            ]
          ],
          [sym("call-void"), "rt_acr_upb_unlock_wake", sym("sb"), sym("wk")],
          [sym("ret"), -12n]
        ],
        [
          sym("$x11"),
          [
            sym("and"),
            [sym("!="), sym("op"), 0n],
            [
              sym("=="),
              [sym("call"), "rt_acr_uring_enqueue_locked", sym("r"), [sym("$x6"), sym("w"), 104n], sym("w")],
              0n
            ]
          ],
          [sym("call-void"), "rt_acr_reactor_heap_remove", sym("sb"), sym("w")],
          [sym("call-void"), "rt_acr_upb_unlock_wake", sym("sb"), sym("wk")],
          [sym("ret"), -1000n]
        ],
        [sym("call-void"), "rt_acr_reactor_link_locked", [sym("+"), sym("sb"), 24n], sym("w")],
        [
          sym("$x12"),
          sym("op"),
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("r")],
            368n,
            [sym("+"), [sym("$x6"), sym("r"), 368n], 1n]
          ]
        ],
        [
          sym("$x12"),
          sym("defer_rel"),
          [
            sym("progn"),
            [
              sym("let"),
              [[sym("sbf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 80n]]],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("sbf"), 2n], 0n],
                [
                  sym("let"),
                  [[sym("stc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 48n]]],
                  [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 127512n]], 0n], 0n],
                    [
                      sym("let"),
                      [
                        [
                          sym("ln"),
                          sym("i64"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 126464n]], 0n]
                        ]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("stc"), 127512n]],
                        0n,
                        [sym("if"), [sym(">"), sym("ln"), 0n], sym("ln"), 1n]
                      ]
                    ]
                  ],
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 80n, [sym("or"), sym("sbf"), 2n]]
                ]
              ]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sb")], 0n, 0n]
          ],
          [sym("call-void"), "rt_acr_reactor_publish_wait", sym("sb"), sym("owner"), sym("dl"), 2n]
        ],
        [sym("if"), [sym("!="), sym("wk"), 0n], [sym("call-void"), "rt_acr_reactor_wake_list", sym("wk")]],
        [sym("call-void"), "rt_acr_park_wait_io", sym("act")],
        [
          sym("while"),
          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 56n], 0n],
          [sym("call-void"), "rt_acr_park_wait_io", sym("act")]
        ],
        [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_token_locked",
      [[sym("$x7"), sym("r"), sym("fd"), sym("kind")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("gen"), [sym("+"), [sym("$x6"), sym("r"), 128n], 1n]],
        [
          sym("$x11"),
          [sym(">="), sym("gen"), 8796093022208n],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n, 1n],
          [sym("ret"), 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 128n, sym("gen")],
        [
          sym("ret"),
          [
            sym("or"),
            [sym("$x20"), [sym("shl"), [sym("+"), 4n, sym("kind")], 60n], sym("gen"), 17n],
            [sym("+"), sym("fd"), 1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_stream_p",
      [[sym("th"), sym("i64")]],
      sym("i64"),
      [
        sym("let"),
        [
          [
            sym("tbl"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n]
          ]
        ],
        [
          sym("ret"),
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("tbl"), 0n],
              [
                sym("=="),
                [sym("$x6"), [sym("+"), sym("tbl"), [sym("shl"), [sym("and"), sym("th"), 1048575n], 6n]], 24n],
                1n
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
      "rt_acr_upb_fill",
      [[sym("$x7"), sym("w"), sym("fd"), sym("th"), sym("op"), sym("rel"), sym("dl")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]]],
        [
          sym("$x3"),
          [sym("i64->ptr"), sym("w")],
          16n,
          sym("fd"),
          24n,
          [sym("if"), [sym("=="), sym("op"), 27n], 1n, 4n],
          32n,
          [sym("if"), [sym("!="), sym("rel"), 0n], 1n, sym("dl")],
          40n,
          sym("act"),
          64n,
          [sym("+"), sym("th"), 1n],
          112n,
          [sym("if"), [sym("=="), sym("op"), 27n], 4n, 3n],
          144n,
          sym("rel"),
          152n,
          sym("op"),
          168n,
          0n,
          176n,
          0n
        ]
      ]
    ]
  ];
}

/**
 * Return the read routines: stash drain or RECV arm and park under the home shard lock, and the
 * rt_acr_tcp_read hook that turns the result into an Alien string or hands over to epoll.
 */
// local
function xaAcrUpbReadRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_upb_unlock_wake",
      [[sym("$x7"), sym("sb"), sym("wake")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_spin_unlock", sym("sb")],
      [sym("$x12"), sym("wake"), [sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")]]
    ],
    [
      sym("routine"),
      "rt_acr_upb_recv_locked",
      [[sym("$x7"), sym("sb"), sym("w"), sym("fd"), sym("local")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("r"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n],
          sym("e"),
          [sym("call"), "rt_acr_upb_ent", sym("r"), sym("fd")],
          sym("detach"),
          [sym("$x6"), sym("w"), 168n],
          sym("wk"),
          0n
        ],
        [
          sym("$x11"),
          [
            sym("and"),
            [sym("!="), sym("local"), 0n],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n], 0n],
            [
              sym("=="),
              [sym("load"), sym("i32"), [sym("i64->ptr"), sym("e")], 8n],
              [sym("trunc"), sym("i32"), 0n]
            ],
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 24n], 0n],
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n]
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
            [
              sym("and"),
              [sym("!="), [sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0n],
              [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n]
            ],
            [sym("set!"), sym("wk"), [sym("call"), "rt_acr_uring_harvest_locked", sym("sb"), sym("r"), 0n]]
          ]
        ],
        [
          sym("$x9"),
          [
            sym("got"),
            [
              sym("call"),
              "rt_acr_upb_take_locked",
              sym("r"),
              sym("e"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 184n],
              [sym("$x6"), sym("w"), 192n]
            ]
          ],
          [
            sym("$x11"),
            [sym(">"), sym("got"), 0n],
            [sym("call-void"), "rt_acr_upb_unlock_wake", sym("sb"), sym("wk")],
            [sym("ret"), sym("got")]
          ],
          [
            sym("let"),
            [[sym("end"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 24n]]],
            [
              sym("$x11"),
              [sym("!="), sym("end"), 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 24n, 0n],
              [sym("call-void"), "rt_acr_upb_unlock_wake", sym("sb"), sym("wk")],
              [sym("ret"), [sym("if"), [sym("=="), sym("end"), 1n], -2000n, sym("end")]]
            ]
          ],
          [
            sym("$x11"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n], -1n],
            [sym("call-void"), "rt_acr_upb_unlock_wake", sym("sb"), sym("wk")],
            [
              sym("ret"),
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n], 0n],
                -1000n,
                -11n
              ]
            ]
          ],
          [
            sym("$x11"),
            [
              sym("and"),
              [sym("!="), sym("detach"), 0n],
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n], 0n]
            ],
            [sym("call-void"), "rt_acr_upb_unlock_wake", sym("sb"), sym("wk")],
            [sym("ret"), -1000n]
          ],
          [
            sym("$x13"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n],
            [
              sym("$x9"),
              [
                sym("tok"),
                [sym("$x13"), sym("local"), 0n, [sym("call"), "rt_acr_upb_token_locked", sym("r"), sym("fd"), 2n]],
                sym("sp"),
                [sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]
              ],
              [
                sym("$x11"),
                [
                  sym("or"),
                  [sym("=="), sym("tok"), 0n],
                  [sym("=="), [sym("call"), "rt_acr_uring_enqueue_locked", sym("r"), sym("tok"), 0n], 0n]
                ],
                [sym("call-void"), "rt_acr_upb_unlock_wake", sym("sb"), sym("wk")],
                [sym("ret"), -1000n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n, sym("tok")],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n], 0n],
                  [sym("=="), [sym("$x6"), [sym("call"), "rt_acr_reactor_fdwt_ptr", sym("fd")], 0n], 0n]
                ],
                [
                  sym("$x9"),
                  [
                    sym("wid"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n],
                    sym("armed"),
                    [sym("$x6"), sym("sp"), 48n]
                  ],
                  [sym("call-void"), "rt_acr_uring_unwatch_locked", sym("r"), sym("sp")],
                  [sym("$x12"), sym("armed"), [sym("call"), "rt_acr_uring_cancel_token_locked", sym("r"), sym("wid")]]
                ]
              ]
            ]
          ],
          [
            sym("$x11"),
            [sym("or"), [sym("=="), sym("local"), 0n], [sym("!="), sym("detach"), 0n]],
            [
              sym("call"),
              "rt_acr_uring_cancel_token_locked",
              sym("r"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n]
            ],
            [sym("$x13"), sym("local"), [sym("call-void"), "rt_acr_uring_kick", sym("sb")]]
          ],
          [sym("tailcall"), "rt_acr_upb_park_wk", sym("sb"), sym("w"), 0n, sym("wk")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_ring_read",
      [[sym("$x7"), sym("sbl"), sym("w"), sym("fd"), sym("th"), sym("stg"), sym("max_b"), sym("tmo_ms")]],
      sym("i64"),
      [
        sym("let"),
        [
          [
            sym("rel"),
            sym("i64"),
            [
              sym("if"),
              [sym(">"), sym("tmo_ms"), 0n],
              [sym("*"), [sym("if"), [sym(">"), sym("tmo_ms"), 86400000n], 86400000n, sym("tmo_ms")], 1000000n],
              0n
            ]
          ]
        ],
        [sym("call-void"), "rt_acr_upb_fill", sym("w"), sym("fd"), sym("th"), 27n, sym("rel"), 0n],
        [
          sym("$x3"),
          [sym("i64->ptr"), sym("w")],
          184n,
          sym("stg"),
          192n,
          [sym("if"), [sym(">"), sym("max_b"), 65536n], 65536n, sym("max_b")]
        ],
        [
          sym("if"),
          [sym("=="), sym("tmo_ms"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n, -1n]
        ],
        [
          sym("if"),
          [sym("and"), [sym("=="), [sym("and"), sym("sbl"), 1n], 0n], [sym("!="), sym("rel"), 0n]],
          [
            sym("let"),
            [[sym("now"), sym("i64"), [sym("call"), "rt_acr_now_ns"]]],
            [
              sym("$x3"),
              [sym("i64->ptr"), sym("w")],
              144n,
              0n,
              32n,
              [sym("if"), [sym("<"), sym("now"), 0n], 1n, [sym("+"), sym("now"), sym("rel")]]
            ]
          ]
        ],
        [
          sym("tailcall"),
          "rt_acr_upb_recv_locked",
          [sym("and"), sym("sbl"), -2n],
          sym("w"),
          sym("fd"),
          [sym("and"), sym("sbl"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_read_result",
      [[sym("$x7"), sym("th"), sym("rc0"), sym("stg")]],
      sym("->"),
      [sym("val")],
      [
        sym("$x9"),
        [
          sym("rc"),
          sym("rc0"),
          sym("tslot"),
          [
            sym("+"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n],
            [sym("shl"), [sym("and"), sym("th"), 1048575n], 6n]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), sym("rc"), -2000n],
            [
              sym("!="),
              [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 8n], 2097152n],
              0n
            ]
          ],
          [sym("set!"), sym("rc"), -1n]
        ],
        [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
        [sym("if"), [sym("=="), sym("rc"), -2000n], [sym("ret"), [sym("data"), "acr_d_reactor_empty"]]],
        [sym("if"), [sym("<="), sym("rc"), 0n], [sym("ret"), [null]]],
        [
          sym("let"),
          [[sym("out"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("stg"), sym("rc")]]],
          [sym("ret"), sym("out")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_read_staged",
      [[sym("$x7"), sym("th"), sym("fd"), sym("stg"), sym("limit"), sym("tmo_ms")]],
      sym("->"),
      [sym("val")],
      [
        sym("$x9"),
        [sym("rc"), [sym("call"), "rt_acr_upb_spill_take", sym("th"), sym("stg"), sym("limit")]],
        [
          sym("$x16"),
          [sym("!="), sym("rc"), 0n],
          "rt_acr_upb_read_result",
          sym("th"),
          sym("rc"),
          sym("stg")
        ],
        [
          sym("$x9"),
          [sym("sbl"), [sym("call"), "rt_acr_upb_begin", sym("fd")]],
          [
            sym("$x12"),
            sym("sbl"),
            [
              sym("$x9"),
              [
                sym("w"),
                [sym("ptr->i64"), [sym("alloca"), 208n]],
                sym("tslot"),
                [
                  sym("+"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n],
                  [sym("shl"), [sym("and"), sym("th"), 1048575n], 6n]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 16n, 0n],
              [
                sym("set!"),
                sym("rc"),
                [
                  sym("call"),
                  "rt_acr_upb_ring_read",
                  sym("sbl"),
                  sym("w"),
                  sym("fd"),
                  sym("th"),
                  sym("stg"),
                  sym("limit"),
                  sym("tmo_ms")
                ]
              ],
              [
                sym("$x16"),
                [sym("and"), [sym("!="), sym("rc"), -1000n], [sym("!="), sym("rc"), -105n]],
                "rt_acr_upb_read_result",
                sym("th"),
                sym("rc"),
                sym("stg")
              ]
            ]
          ]
        ],
        [
          sym("set!"),
          sym("rc"),
          [sym("call"), "rt_acr_upb_spill_take", sym("th"), sym("stg"), sym("limit")]
        ],
        [
          sym("$x16"),
          [sym("!="), sym("rc"), 0n],
          "rt_acr_upb_read_result",
          sym("th"),
          sym("rc"),
          sym("stg")
        ],
        [sym("ret"), [sym("fix-word"), 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_read_large",
      [[sym("$x7"), sym("th"), sym("fd"), sym("limit"), sym("tmo_ms")]],
      sym("->"),
      [sym("val")],
      [
        sym("$x9"),
        [sym("stg"), [sym("ptr->i64"), [sym("alloca"), 65536n]]],
        [
          sym("ret"),
          [
            sym("call"),
            "rt_acr_upb_read_staged",
            sym("th"),
            sym("fd"),
            sym("stg"),
            sym("limit"),
            sym("tmo_ms")
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_read",
      [[sym("$x7"), sym("th"), sym("fd"), sym("max_b"), sym("tmo_ms")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [
          sym("or"),
          [
            sym("=="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_pbuf_on"]], 0n],
            0n
          ],
          [sym("=="), [sym("call"), "rt_acr_upb_stream_p", sym("th")], 0n]
        ],
        [sym("ret"), [sym("fix-word"), 0n]]
      ],
      [
        sym("let"),
        [[sym("sbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]]],
        [
          sym("if"),
          [sym(">"), sym("max_b"), 4096n],
          [
            sym("$x9"),
            [
              sym("floor"),
              [sym("tc-load"), sym("stack-limit")],
              sym("limit"),
              [sym("if"), [sym(">"), sym("max_b"), 65536n], 65536n, sym("max_b")]
            ],
            [
              sym("$x16"),
              [
                sym("and"),
                [sym("!="), sym("floor"), 0n],
                [sym("u>"), sym("sbuf"), [sym("+"), sym("floor"), 98304n]]
              ],
              "rt_acr_upb_read_large",
              sym("th"),
              sym("fd"),
              sym("limit"),
              sym("tmo_ms")
            ],
            [
              sym("$x9"),
              [sym("m"), [sym("call"), "rt_acr_upb_stg_get"]],
              [
                sym("if"),
                [sym("!="), sym("m"), 0n],
                [
                  sym("let"),
                  [
                    [
                      sym("v"),
                      sym("val"),
                      [sym("call"), "rt_acr_upb_read_staged", sym("th"), sym("fd"), sym("m"), sym("limit"), sym("tmo_ms")]
                    ]
                  ],
                  [sym("call-void"), "rt_acr_upb_stg_put", sym("m")],
                  [sym("ret"), sym("v")]
                ]
              ]
            ]
          ]
        ],
        [
          sym("ret"),
          [
            sym("call"),
            "rt_acr_upb_read_staged",
            sym("th"),
            sym("fd"),
            sym("sbuf"),
            [sym("if"), [sym(">"), sym("max_b"), 4096n], 4096n, sym("max_b")],
            sym("tmo_ms")
          ]
        ]
      ]
    ]
  ];
}

/**
 * Return the spill routines: a retired ring hands every undelivered stash and end to its handle's
 * slot +32 so the next read (or splice) of that handle consumes them before the socket.
 */
// local
function xaAcrUpbSpillRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_upb_spill_all_locked",
      [[sym("r"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x8"),
        [
          sym("tbl"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n],
          sym("hi0"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_hi"]], 0n],
          sym("hi"),
          [sym("if"), [sym("u>"), sym("hi0"), 1048576n], 1048576n, sym("hi0")],
          sym("i"),
          0n
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("tbl"), 0n],
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4064n], 0n]
          ],
          [sym("ret")]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("hi")],
          [
            sym("$x8"),
            [
              sym("ep"),
              [sym("+"), sym("tbl"), [sym("shl"), sym("i"), 6n]],
              sym("fd"),
              [
                sym("-"),
                [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n], 2097151n],
                1n
              ]
            ],
            [
              sym("if"),
              [sym("and"), [sym(">="), sym("fd"), 0n], [sym("u<"), sym("fd"), 65536n]],
              [
                sym("let"),
                [[sym("e"), sym("i64"), [sym("call"), "rt_acr_upb_ent", sym("r"), sym("fd")]]],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [
                      sym("!="),
                      [sym("load"), sym("i32"), [sym("i64->ptr"), sym("e")], 8n],
                      [sym("trunc"), sym("i32"), 0n]
                    ],
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 24n], 0n]
                  ],
                  [sym("call-void"), "rt_acr_upb_spill_put_locked", sym("r"), sym("e"), sym("i"), sym("fd")]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_spill_put_locked",
      [[sym("$x7"), sym("r"), sym("e"), sym("i"), sym("fd")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x8"),
        [
          sym("meta"),
          [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("r")], 4064n], 4096n],
          sym("bid"),
          [sym("$x29"), [sym("i64->ptr"), sym("e")], 8n],
          sym("n"),
          [sym("-"), 0n, [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 16n]],
          sym("ep"),
          [
            sym("+"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n],
            [sym("shl"), sym("i"), 6n]
          ],
          sym("lk"),
          [sym("call"), "rt_acr_tcp_fd_lock_ptr", sym("i")],
          sym("end"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 24n]
        ],
        [
          sym("while"),
          [sym("!="), sym("bid"), 0n],
          [
            sym("$x23"),
            sym("n"),
            [
              sym("$x29"),
              [sym("i64->ptr"), [sym("+"), sym("meta"), [sym("shl"), [sym("-"), sym("bid"), 1n], 3n]]],
              4n
            ]
          ],
          [
            sym("set!"),
            sym("bid"),
            [
              sym("$x29"),
              [sym("i64->ptr"), [sym("+"), sym("meta"), [sym("shl"), [sym("-"), sym("bid"), 1n], 3n]]],
              0n
            ]
          ]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("if"),
          [
            sym("or"),
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n], 2097151n],
              [sym("+"), sym("fd"), 1n]
            ],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 24n], 1n]
          ],
          [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret")]]
        ],
        [
          sym("$x8"),
          [
            sym("old"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 32n],
            sym("olen"),
            [
              sym("if"),
              [sym("u>"), sym("old"), 1n],
              [sym("-"), [sym("$x6"), sym("old"), 8n], [sym("$x6"), sym("old"), 16n]],
              0n
            ],
            sym("sz"),
            [sym("and"), [sym("$x40"), sym("n"), sym("olen"), 4127n], -4096n],
            sym("p"),
            [
              sym("if"),
              [sym("=="), sym("old"), 1n],
              0n,
              [sym("sys"), sym("mmap"), 0n, sym("sz"), 3n, 34n, -1n, 0n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<="), sym("p"), 0n], [sym("u>"), sym("p"), -4096n]],
            [
              sym("progn"),
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("ep")], 32n, 1n],
              [sym("set!"), sym("p"), 0n]
            ],
            [
              sym("progn"),
              [
                sym("$x3"),
                [sym("i64->ptr"), sym("p")],
                0n,
                sym("sz"),
                8n,
                [sym("+"), sym("n"), sym("olen")],
                16n,
                0n,
                24n,
                [
                  sym("$x12"),
                  sym("end"),
                  sym("end"),
                  [sym("if"), [sym("u>"), sym("old"), 1n], [sym("$x6"), sym("old"), 24n], 0n]
                ]
              ],
              [
                sym("if"),
                [sym(">"), sym("olen"), 0n],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), [sym("+"), sym("p"), 32n]],
                  [sym("i64->ptr"), [sym("$x40"), sym("old"), 32n, [sym("$x6"), sym("old"), 16n]]],
                  sym("olen")
                ]
              ],
              [
                sym("call"),
                "rt_acr_upb_take_locked",
                sym("r"),
                sym("e"),
                [sym("+"), [sym("+"), sym("p"), 32n], sym("olen")],
                sym("n")
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("ep")], 32n, sym("p")]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 24n, 0n],
          [sym("call-void"), "rt_spin_unlock", sym("lk")],
          [
            sym("if"),
            [sym("u>"), sym("old"), 1n],
            [sym("sys-void"), sym("munmap"), sym("old"), [sym("$x6"), sym("old"), 0n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_spill_take",
      [[sym("$x7"), sym("th"), sym("dst"), sym("max")]],
      sym("i64"),
      [
        sym("let"),
        [
          [
            sym("ep"),
            sym("i64"),
            [
              sym("+"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n],
              [sym("shl"), [sym("and"), sym("th"), 1048575n], 6n]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 32n], 0n],
          [sym("ret"), 0n]
        ],
        [
          sym("$x9"),
          [sym("lk"), [sym("call"), "rt_acr_tcp_fd_lock_ptr", sym("th")], sym("rc"), 0n, sym("dead"), 0n],
          [sym("call-void"), "rt_spin_lock", sym("lk")],
          [
            sym("$x9"),
            [sym("p"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 32n]],
            [sym("$x15"), [sym("=="), sym("p"), 1n], sym("rc"), -5n],
            [
              sym("if"),
              [sym("u>"), sym("p"), 1n],
              [
                sym("$x8"),
                [
                  sym("off"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 16n],
                  sym("left"),
                  [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n], sym("off")],
                  sym("k"),
                  [sym("if"), [sym(">"), sym("left"), sym("max")], sym("max"), sym("left")],
                  sym("end"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 24n]
                ],
                [
                  sym("if"),
                  [sym(">"), sym("k"), 0n],
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), sym("dst")],
                    [sym("i64->ptr"), [sym("+"), [sym("+"), sym("p"), 32n], sym("off")]],
                    sym("k")
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 16n, [sym("+"), sym("off"), sym("k")]],
                [
                  sym("set!"),
                  sym("rc"),
                  [
                    sym("if"),
                    [sym(">"), sym("k"), 0n],
                    sym("k"),
                    [sym("if"), [sym("=="), sym("end"), 1n], -2000n, sym("end")]
                  ]
                ],
                [
                  sym("$x11"),
                  [
                    sym("or"),
                    [sym("=="), sym("k"), 0n],
                    [sym("and"), [sym("=="), sym("k"), sym("left")], [sym("=="), sym("end"), 0n]]
                  ],
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("ep")], 32n, 0n],
                  [sym("set!"), sym("dead"), sym("p")]
                ]
              ]
            ]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("lk")],
          [
            sym("$x12"),
            sym("dead"),
            [sym("sys-void"), sym("munmap"), sym("dead"), [sym("$x6"), sym("dead"), 0n]]
          ],
          [sym("ret"), sym("rc")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_spill_drop",
      [[sym("ep"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("$x9"),
        [
          sym("kind"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 24n],
          sym("p"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 32n]
        ],
        [sym("$x3"), [sym("i64->ptr"), sym("ep")], 32n, 0n, 40n, 0n],
        [
          sym("$x13"),
          sym("kind"),
          [
            sym("$x11"),
            [sym("!="), sym("p"), 0n],
            [sym("call-void"), "rt_acr_upb_accept_clear_locked", 0n, sym("p")],
            [sym("sys-void"), sym("munmap"), sym("p"), 266240n]
          ],
          [
            sym("if"),
            [sym("u>"), sym("p"), 1n],
            [
              sym("if"),
              [sym("=="), sym("kind"), 2n],
              [sym("call-void"), "rt_acr_udp_free_fifo", sym("p")],
              [
                sym("sys-void"),
                sym("munmap"),
                sym("p"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Return the splice routines: rt_acr_tcp_xfer op 2's relay, which first hands the source's
 * completion-path bytes over and disarms its RECV so splice(2) never skips or races them.
 */
// local
function xaAcrUpbSpliceRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_upb_relay",
      [[sym("$x7"), sym("th"), sym("fd"), sym("sh"), sym("stg"), sym("n"), sym("stp")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("off"), 0n, sym("tmo_ms"), [sym("$x6"), sym("stp"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("off"), sym("n")],
          [
            sym("$x9"),
            [
              sym("rc"),
              [
                sym("sys"),
                sym("sendto"),
                sym("fd"),
                [sym("+"), sym("stg"), sym("off")],
                [sym("-"), sym("n"), sym("off")],
                16448n,
                0n,
                0n
              ]
            ],
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [
              sym("$x11"),
              [sym("=="), sym("rc"), -11n],
              [sym("if"), [sym("=="), sym("tmo_ms"), 0n], [sym("ret"), 0n]],
              [
                sym("let-mv"),
                [[sym("wr"), sym("i64")], [sym("d2"), sym("i64")]],
                [
                  sym("call"),
                  "rt_acr_reactor_wait_op",
                  sym("fd"),
                  4n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("stp")], 8n],
                  sym("tmo_ms"),
                  [sym("+"), sym("th"), 1n],
                  [sym("+"), sym("sh"), 1n]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stp")], 8n, sym("d2")],
                [sym("if"), [sym("<="), sym("wr"), 0n], [sym("ret"), 0n]]
              ],
              [sym("continue")]
            ],
            [sym("if"), [sym("<="), sym("rc"), 0n], [sym("ret"), 0n]],
            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
          ]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_detach_read",
      [[sym("$x7"), sym("sh"), sym("sfd"), sym("w"), sym("stg"), sym("want"), sym("stp")]],
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("sbl"),
          [sym("call"), "rt_acr_upb_begin", sym("sfd")],
          sym("dl"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("stp")], 8n]
        ],
        [sym("$x13"), sym("sbl"), [sym("ret"), -1000n]],
        [
          sym("call-void"),
          "rt_acr_upb_fill",
          sym("w"),
          sym("sfd"),
          sym("sh"),
          27n,
          0n,
          [sym("if"), [sym("<"), sym("dl"), 0n], 0n, sym("dl")]
        ],
        [sym("$x3"), [sym("i64->ptr"), sym("w")], 168n, 1n, 184n, sym("stg"), 192n, sym("want")],
        [
          sym("$x13"),
          [sym("$x6"), sym("stp"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n, -1n]
        ],
        [
          sym("tailcall"),
          "rt_acr_upb_recv_locked",
          [sym("and"), sym("sbl"), -2n],
          sym("w"),
          sym("sfd"),
          [sym("and"), sym("sbl"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_splice_pre",
      [[sym("$x7"), sym("th"), sym("fd"), sym("sh"), sym("sfd"), sym("cnt"), sym("stp")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("or"),
          [
            sym("=="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_pbuf_on"]], 0n],
            0n
          ],
          [sym("=="), [sym("call"), "rt_acr_upb_stream_p", sym("sh")], 0n]
        ],
        [sym("ret"), 0n, 0n]
      ],
      [
        sym("$x9"),
        [
          sym("w"),
          [sym("ptr->i64"), [sym("alloca"), 208n]],
          sym("stg"),
          [sym("ptr->i64"), [sym("alloca"), 4096n]],
          sym("act"),
          [sym("call"), "rt_acr_current_actor"],
          sym("ep"),
          [
            sym("+"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n],
            [sym("shl"), [sym("and"), sym("sh"), 1048575n], 6n]
          ],
          sym("tot"),
          0n
        ],
        [
          sym("while"),
          [sym("or"), [sym("<"), sym("cnt"), 0n], [sym("<"), sym("tot"), sym("cnt")]],
          [
            sym("$x13"),
            [
              sym("call"),
              "rt_acr_xfer_live",
              sym("act"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("stp")], 8n]
            ],
            [sym("ret"), sym("tot"), 2n]
          ],
          [
            sym("$x8"),
            [
              sym("want"),
              [
                sym("if"),
                [sym("or"), [sym("<"), sym("cnt"), 0n], [sym(">"), [sym("-"), sym("cnt"), sym("tot")], 4096n]],
                4096n,
                [sym("-"), sym("cnt"), sym("tot")]
              ],
              sym("sp"),
              [sym("call"), "rt_acr_upb_spill_take", sym("sh"), sym("stg"), sym("want")],
              sym("rc"),
              [
                sym("if"),
                [sym("!="), sym("sp"), 0n],
                sym("sp"),
                [
                  sym("call"),
                  "rt_acr_upb_detach_read",
                  sym("sh"),
                  sym("sfd"),
                  sym("w"),
                  sym("stg"),
                  sym("want"),
                  sym("stp")
                ]
              ]
            ],
            [
              sym("$x11"),
              [sym("or"), [sym("=="), sym("rc"), -1000n], [sym("=="), sym("rc"), -105n]],
              [
                sym("if"),
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ep")], 32n], 0n],
                [sym("ret"), sym("tot"), 0n]
              ],
              [sym("continue")]
            ],
            [
              sym("if"),
              [sym("=="), sym("rc"), -2000n],
              [
                sym("ret"),
                sym("tot"),
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("=="), [sym("call"), "rt_acr_tcp_fd_live_p", sym("sh")], 0n],
                    [sym("=="), [sym("call"), "rt_acr_tcp_fd_live_p", sym("th")], 0n]
                  ],
                  2n,
                  1n
                ]
              ]
            ],
            [sym("if"), [sym("<="), sym("rc"), 0n], [sym("ret"), sym("tot"), 2n]],
            [
              sym("$x13"),
              [
                sym("call"),
                "rt_acr_upb_relay",
                sym("th"),
                sym("fd"),
                sym("sh"),
                sym("stg"),
                sym("rc"),
                sym("stp")
              ],
              [sym("ret"), sym("tot"), 2n]
            ],
            [sym("set!"), sym("tot"), [sym("+"), sym("tot"), sym("rc")]]
          ]
        ],
        [sym("ret"), sym("tot"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_tcp_splice_impl",
      [[sym("$x7"), sym("th"), sym("fd"), sym("sh"), sym("sfd"), sym("cnt"), sym("tmo_ms")]],
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("stp"),
          [sym("ptr->i64"), [sym("alloca"), 24n]],
          sym("dl"),
          [sym("call"), "rt_acr_xfer_deadline", sym("tmo_ms")]
        ],
        [sym("$x3"), [sym("i64->ptr"), sym("stp")], 0n, sym("tmo_ms"), 8n, sym("dl")],
        [
          sym("let-mv"),
          [[sym("pre"), sym("i64")], [sym("pst"), sym("i64")]],
          [
            sym("call"),
            "rt_acr_upb_splice_pre",
            sym("th"),
            sym("fd"),
            sym("sh"),
            sym("sfd"),
            sym("cnt"),
            sym("stp")
          ],
          [sym("$x12"), sym("pst"), [sym("ret"), [sym("if"), [sym("=="), sym("pst"), 1n], sym("pre"), -1n]]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stp")], 16n, sym("pre")],
          [
            sym("ret"),
            [
              sym("call"),
              "rt_acr_upb_splice_pipe",
              sym("th"),
              sym("fd"),
              sym("sh"),
              sym("sfd"),
              sym("cnt"),
              sym("stp")
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_splice_pipe",
      [[sym("$x7"), sym("th"), sym("fd"), sym("sh"), sym("sfd"), sym("cnt"), sym("stp")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("pfds"),
          [sym("ptr->i64"), [sym("alloca"), 8n]],
          sym("tmo_ms"),
          [sym("$x6"), sym("stp"), 0n],
          sym("deadline"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("stp")], 8n],
          sym("act"),
          [sym("call"), "rt_acr_current_actor"],
          sym("prc"),
          [sym("sys"), sym("pipe2"), sym("pfds"), 526336n]
        ],
        [sym("if"), [sym("<"), sym("prc"), 0n], [sym("ret"), -1n]],
        [
          sym("$x9"),
          [
            sym("pr"),
            [sym("$x29"), [sym("i64->ptr"), sym("pfds")], 0n],
            sym("pw"),
            [sym("$x29"), [sym("i64->ptr"), sym("pfds")], 4n],
            sym("tot"),
            [sym("$x6"), sym("stp"), 16n],
            sym("inpipe"),
            0n,
            sym("eof"),
            0n,
            sym("ok"),
            1n
          ],
          [
            sym("while"),
            [sym("!="), sym("ok"), 0n],
            [
              sym("if"),
              [sym("=="), [sym("call"), "rt_acr_xfer_live", sym("act"), sym("deadline")], 0n],
              [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
            ],
            [
              sym("$x13"),
              sym("inpipe"),
              [
                sym("progn"),
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("!="), sym("eof"), 0n],
                    [sym("and"), [sym(">="), sym("cnt"), 0n], [sym(">="), sym("tot"), sym("cnt")]]
                  ],
                  [sym("break")]
                ],
                [
                  sym("$x9"),
                  [
                    sym("want"),
                    [
                      sym("if"),
                      [sym("or"), [sym("<"), sym("cnt"), 0n], [sym(">"), [sym("-"), sym("cnt"), sym("tot")], 65536n]],
                      65536n,
                      [sym("-"), sym("cnt"), sym("tot")]
                    ]
                  ],
                  [
                    sym("$x9"),
                    [sym("rc"), [sym("call"), "rt_acr_sys_splice", sym("sfd"), 0n, sym("pw"), 0n, sym("want"), 3n]],
                    [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                    [
                      sym("$x11"),
                      [sym("=="), sym("rc"), -11n],
                      [
                        sym("if"),
                        [sym("=="), sym("tmo_ms"), 0n],
                        [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                      ],
                      [
                        sym("let-mv"),
                        [[sym("wr"), sym("i64")], [sym("d2"), sym("i64")]],
                        [
                          sym("call"),
                          "rt_acr_reactor_wait_op",
                          sym("sfd"),
                          1n,
                          sym("deadline"),
                          sym("tmo_ms"),
                          [sym("+"), sym("sh"), 1n],
                          [sym("+"), sym("th"), 1n]
                        ],
                        [sym("set!"), sym("deadline"), sym("d2")],
                        [sym("if"), [sym("<="), sym("wr"), 0n], [sym("set!"), sym("ok"), 0n]]
                      ],
                      [sym("continue")]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("rc"), 0n],
                      [
                        sym("if"),
                        [
                          sym("or"),
                          [sym("=="), [sym("call"), "rt_acr_tcp_fd_live_p", sym("sh")], 0n],
                          [sym("=="), [sym("call"), "rt_acr_tcp_fd_live_p", sym("th")], 0n]
                        ],
                        [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]],
                        [sym("progn"), [sym("set!"), sym("eof"), 1n], [sym("continue")]]
                      ]
                    ],
                    [sym("if"), [sym("<"), sym("rc"), 0n], [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]],
                    [sym("set!"), sym("inpipe"), sym("rc")]
                  ]
                ]
              ],
              [
                sym("$x9"),
                [sym("rc"), [sym("call"), "rt_acr_sys_splice", sym("pr"), 0n, sym("fd"), 0n, sym("inpipe"), 3n]],
                [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                [
                  sym("$x11"),
                  [sym("=="), sym("rc"), -11n],
                  [
                    sym("if"),
                    [sym("=="), sym("tmo_ms"), 0n],
                    [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                  ],
                  [
                    sym("let-mv"),
                    [[sym("wr"), sym("i64")], [sym("d2"), sym("i64")]],
                    [
                      sym("call"),
                      "rt_acr_reactor_wait_op",
                      sym("fd"),
                      4n,
                      sym("deadline"),
                      sym("tmo_ms"),
                      [sym("+"), sym("th"), 1n],
                      [sym("+"), sym("sh"), 1n]
                    ],
                    [sym("set!"), sym("deadline"), sym("d2")],
                    [sym("if"), [sym("<="), sym("wr"), 0n], [sym("set!"), sym("ok"), 0n]]
                  ],
                  [sym("continue")]
                ],
                [
                  sym("if"),
                  [sym("<="), sym("rc"), 0n],
                  [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                ],
                [sym("$x24"), sym("inpipe"), sym("rc")],
                [sym("set!"), sym("tot"), [sym("+"), sym("tot"), sym("rc")]]
              ]
            ]
          ],
          [sym("sys-void"), sym("close"), sym("pr")],
          [sym("sys-void"), sym("close"), sym("pw")],
          [sym("ret"), [sym("if"), [sym("!="), sym("ok"), 0n], sym("tot"), -1n]]
        ]
      ]
    ]
  ];
}

/**
 * Return the staging slab pool: a lock-free array of up to 128 cached 64 KiB mappings (default 4 MiB, set by
 * ALIEN_ACR_URING_SEND_POOL_CAP in bytes, 0 disables) so > 4 KiB io_uring writes and large reads map nothing per call.
 */
// local
function xaAcrUpbStgRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_upb_stg_get",
      null,
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("n"),
          [
            sym("-"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_upb_stg_cap"]], 0n],
            1n
          ],
          sym("base"),
          [sym("sym-addr"), "acr_upb_stg_slots"],
          sym("i"),
          0n
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("$x9"),
            [sym("sp"), [sym("+"), sym("base"), [sym("shl"), sym("i"), 3n]]],
            [
              sym("$x12"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n],
              [
                sym("$x9"),
                [sym("p"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n, 0n]],
                [sym("if"), [sym("!="), sym("p"), 0n], [sym("ret"), sym("p")]]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [
          sym("$x9"),
          [sym("m"), [sym("sys"), sym("mmap"), 0n, 65536n, 3n, 34n, -1n, 0n]],
          [sym("if"), [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]], [sym("ret"), 0n]],
          [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_upb_stg_miss"]], 0n, 1n],
          [sym("ret"), sym("m")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_stg_put",
      [[sym("p"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("p"), 0n], [sym("ret")]],
      [
        sym("$x9"),
        [
          sym("n"),
          [
            sym("-"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_upb_stg_cap"]], 0n],
            1n
          ],
          sym("base"),
          [sym("sym-addr"), "acr_upb_stg_slots"],
          sym("i"),
          0n
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("$x9"),
            [sym("sp"), [sym("+"), sym("base"), [sym("shl"), sym("i"), 3n]]],
            [
              sym("$x13"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n],
              [
                sym("let-mv"),
                [[sym("_old"), sym("i64")], [sym("ok"), sym("b1")]],
                [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n, 0n, sym("p")],
                [sym("if"), sym("ok"), [sym("ret")]]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("sys-void"), sym("munmap"), sym("p"), 65536n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_stg_drain",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("$x9"),
        [sym("base"), [sym("sym-addr"), "acr_upb_stg_slots"], sym("i"), 0n],
        [
          sym("while"),
          [sym("<"), sym("i"), 128n],
          [
            sym("$x9"),
            [
              sym("p"),
              [
                sym("xchg"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("base"), [sym("shl"), sym("i"), 3n]]],
                0n,
                0n
              ]
            ],
            [sym("if"), [sym("!="), sym("p"), 0n], [sym("sys-void"), sym("munmap"), sym("p"), 65536n]]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_stg_cached",
      null,
      sym("i64"),
      [
        sym("$x9"),
        [sym("base"), [sym("sym-addr"), "acr_upb_stg_slots"], sym("i"), 0n, sym("c"), 0n],
        [
          sym("while"),
          [sym("<"), sym("i"), 128n],
          [
            sym("$x12"),
            [
              sym("load-acq"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("base"), [sym("shl"), sym("i"), 3n]]],
              0n
            ],
            [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), sym("c")]
      ]
    ]
  ];
}

/**
 * Return the SEND routines: staged chunk loop, the write hook and the synchronous tail
 * that finishes a write whose ring retired mid-transfer without resending any byte.
 */
// local
function xaAcrUpbSendRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_upb_send_loop",
      [
        [sym("$x7"), sym("sb"), sym("th"), sym("fd")],
        [sym("data"), sym("val")],
        [sym("$x7"), sym("tmo_ms"), sym("stg"), sym("off0")]
      ],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("$x8"),
        [
          sym("slen"),
          [sym("$x6"), [sym("-"), [sym("val->i64"), sym("data")], 2n], 8n],
          sym("cap"),
          [sym("if"), [sym(">"), [sym("-"), sym("slen"), sym("off0")], 4096n], 65536n, 4096n],
          sym("w"),
          [sym("ptr->i64"), [sym("alloca"), 208n]],
          sym("lk"),
          sym("sb"),
          sym("off"),
          sym("off0"),
          sym("deadline"),
          -1n,
          sym("first"),
          1n
        ],
        [
          sym("while"),
          [sym("<"), sym("off"), sym("slen")],
          [
            sym("$x9"),
            [
              sym("chunk"),
              [
                sym("if"),
                [sym(">"), [sym("-"), sym("slen"), sym("off")], sym("cap")],
                sym("cap"),
                [sym("-"), sym("slen"), sym("off")]
              ],
              sym("sent"),
              0n
            ],
            [
              sym("if"),
              [sym("!="), sym("off"), sym("off0")],
              [
                sym("memcpy"),
                [sym("i64->ptr"), sym("stg")],
                [
                  sym("i64->ptr"),
                  [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("data")], 2n], 16n], sym("off")]
                ],
                sym("chunk")
              ]
            ],
            [
              sym("while"),
              [sym("<"), sym("sent"), sym("chunk")],
              [
                sym("$x9"),
                [sym("rel"), 0n, sym("dl"), 0n],
                [
                  sym("if"),
                  [sym(">"), sym("tmo_ms"), 0n],
                  [
                    sym("if"),
                    [sym("!="), sym("first"), 0n],
                    [
                      sym("set!"),
                      sym("rel"),
                      [sym("*"), [sym("if"), [sym(">"), sym("tmo_ms"), 86400000n], 86400000n, sym("tmo_ms")], 1000000n]
                    ],
                    [
                      sym("let-mv"),
                      [[sym("d2"), sym("i64")], [sym("w2"), sym("i64")]],
                      [sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo_ms")],
                      [sym("$x10"), sym("deadline"), sym("d2"), sym("dl"), sym("w2")]
                    ]
                  ]
                ],
                [sym("set!"), sym("first"), 0n],
                [sym("if"), [sym("<"), sym("dl"), 0n], [sym("ret"), [sym("+"), sym("off"), sym("sent")], 1n]],
                [
                  sym("$x13"),
                  sym("lk"),
                  [
                    sym("$x9"),
                    [sym("b"), [sym("call"), "rt_acr_upb_begin_mode", sym("fd"), 2n]],
                    [
                      sym("$x13"),
                      [sym("and"), sym("b"), 1n],
                      [
                        sym("progn"),
                        [sym("if"), [sym("!="), sym("b"), 0n], [sym("call-void"), "rt_spin_unlock", sym("b")]],
                        [sym("ret"), [sym("+"), sym("off"), sym("sent")], 2n]
                      ]
                    ],
                    [sym("set!"), sym("lk"), [sym("and"), sym("b"), -2n]]
                  ]
                ],
                [sym("call-void"), "rt_acr_upb_fill", sym("w"), sym("fd"), sym("th"), 26n, sym("rel"), sym("dl")],
                [
                  sym("$x3"),
                  [sym("i64->ptr"), sym("w")],
                  184n,
                  [sym("+"), sym("stg"), sym("sent")],
                  192n,
                  [sym("-"), sym("chunk"), sym("sent")]
                ],
                [
                  sym("$x9"),
                  [sym("rc"), [sym("call"), "rt_acr_upb_park", sym("lk"), sym("w"), 0n]],
                  [sym("set!"), sym("lk"), 0n],
                  [
                    sym("$x15"),
                    [
                      sym("and"),
                      [sym("!="), sym("rel"), 0n],
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 144n], 0n]
                    ],
                    sym("deadline"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n]
                  ],
                  [sym("if"), [sym("=="), sym("rc"), -1000n], [sym("ret"), [sym("+"), sym("off"), sym("sent")], 2n]],
                  [sym("if"), [sym("<="), sym("rc"), 0n], [sym("ret"), [sym("+"), sym("off"), sym("sent")], 1n]],
                  [sym("$x23"), sym("sent"), sym("rc")]
                ]
              ]
            ],
            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("chunk")]]
          ]
        ],
        [sym("ret"), sym("off"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_send_sync",
      [
        [sym("$x7"), sym("th"), sym("fd")],
        [sym("data"), sym("val")],
        [sym("$x7"), sym("off0"), sym("tmo_ms")]
      ],
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("slen"),
          [sym("$x6"), [sym("-"), [sym("val->i64"), sym("data")], 2n], 8n],
          sym("off"),
          sym("off0"),
          sym("deadline"),
          -1n
        ],
        [
          sym("while"),
          [sym("<"), sym("off"), sym("slen")],
          [
            sym("$x8"),
            [
              sym("p"),
              [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("data")], 2n], 16n], sym("off")],
              sym("rc"),
              [
                sym("sys"),
                sym("sendto"),
                sym("fd"),
                sym("p"),
                [sym("-"), sym("slen"), sym("off")],
                16448n,
                0n,
                0n
              ]
            ],
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [
              sym("if"),
              [sym("=="), sym("rc"), -11n],
              [
                sym("let"),
                [[sym("wdl"), sym("i64"), -1n]],
                [sym("if"), [sym("=="), sym("tmo_ms"), 0n], [sym("ret"), -1n]],
                [
                  sym("if"),
                  [sym(">"), sym("tmo_ms"), 0n],
                  [
                    sym("let-mv"),
                    [[sym("d2"), sym("i64")], [sym("w2"), sym("i64")]],
                    [sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo_ms")],
                    [sym("set!"), sym("deadline"), sym("d2")],
                    [sym("set!"), sym("wdl"), sym("w2")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym(">"), sym("tmo_ms"), 0n], [sym("<"), sym("wdl"), 0n]],
                  [sym("ret"), -1n]
                ],
                [
                  sym("if"),
                  [
                    sym("<="),
                    [sym("call"), "rt_acr_reactor_wait_fd_dl", sym("fd"), 4n, sym("wdl"), [sym("+"), sym("th"), 1n]],
                    0n
                  ],
                  [sym("ret"), -1n]
                ],
                [sym("continue")]
              ]
            ],
            [sym("if"), [sym("<="), sym("rc"), 0n], [sym("ret"), -1n]],
            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
          ]
        ],
        [sym("ret"), sym("off")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_write_sync",
      [
        [sym("$x7"), sym("th"), sym("fd")],
        [sym("data"), sym("val")],
        [sym("$x7"), sym("off0"), sym("tmo_ms")]
      ],
      sym("->"),
      [sym("val")],
      [sym("$x13"), sym("off0"), [sym("ret"), [sym("fix-word"), -8n]]],
      [
        sym("$x9"),
        [
          sym("total"),
          [sym("call"), "rt_acr_upb_send_sync", sym("th"), sym("fd"), sym("data"), sym("off0"), sym("tmo_ms")]
        ],
        [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
        [
          sym("ret"),
          [
            sym("if"),
            [sym(">="), sym("total"), 0n],
            [sym("fix-word"), [sym("shl"), sym("total"), 3n]],
            [null]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_write_ops",
      [
        [sym("$x7"), sym("th"), sym("fd")],
        [sym("data"), sym("val")],
        [sym("$x7"), sym("tmo_ms"), sym("off0")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("$x8"),
        [
          sym("slen"),
          [sym("$x6"), [sym("-"), [sym("val->i64"), sym("data")], 2n], 8n],
          sym("big"),
          [sym("if"), [sym(">"), [sym("-"), sym("slen"), sym("off0")], 4096n], 1n, 0n],
          sym("sbuf"),
          [sym("ptr->i64"), [sym("alloca"), 4096n]],
          sym("tslot"),
          [
            sym("+"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n],
            [sym("shl"), [sym("and"), sym("th"), 1048575n], 6n]
          ],
          sym("stg"),
          [sym("if"), [sym("!="), sym("big"), 0n], [sym("call"), "rt_acr_upb_stg_get"], sym("sbuf")]
        ],
        [
          sym("$x13"),
          sym("stg"),
          [
            sym("tailcall"),
            "rt_acr_upb_write_sync",
            sym("th"),
            sym("fd"),
            sym("data"),
            sym("off0"),
            sym("tmo_ms")
          ]
        ],
        [
          sym("$x9"),
          [
            sym("chunk"),
            [
              sym("if"),
              [
                sym(">"),
                [sym("-"), sym("slen"), sym("off0")],
                [sym("if"), [sym("!="), sym("big"), 0n], 65536n, 4096n]
              ],
              [sym("if"), [sym("!="), sym("big"), 0n], 65536n, 4096n],
              [sym("-"), sym("slen"), sym("off0")]
            ]
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), sym("stg")],
            [
              sym("i64->ptr"),
              [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("data")], 2n], 16n], sym("off0")]
            ],
            sym("chunk")
          ]
        ],
        [
          sym("$x9"),
          [sym("sbl"), [sym("call"), "rt_acr_upb_begin_mode", sym("fd"), 2n]],
          [
            sym("$x13"),
            [sym("and"), sym("sbl"), 1n],
            [
              sym("progn"),
              [sym("$x12"), sym("sbl"), [sym("call-void"), "rt_spin_unlock", sym("sbl")]],
              [sym("if"), [sym("!="), sym("big"), 0n], [sym("call-void"), "rt_acr_upb_stg_put", sym("stg")]],
              [
                sym("tailcall"),
                "rt_acr_upb_write_sync",
                sym("th"),
                sym("fd"),
                sym("data"),
                sym("off0"),
                sym("tmo_ms")
              ]
            ]
          ],
          [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 40n, 1n],
          [
            sym("let-mv"),
            [[sym("off"), sym("i64")], [sym("status"), sym("i64")]],
            [
              sym("call"),
              "rt_acr_upb_send_loop",
              [sym("and"), sym("sbl"), -2n],
              sym("th"),
              sym("fd"),
              sym("data"),
              sym("tmo_ms"),
              sym("stg"),
              sym("off0")
            ],
            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 40n, -1n],
            [
              sym("if"),
              [sym("!="), sym("big"), 0n],
              [
                sym("if"),
                [sym("=="), sym("status"), 0n],
                [sym("call-void"), "rt_acr_upb_stg_put", sym("stg")],
                [sym("sys-void"), sym("munmap"), sym("stg"), 65536n]
              ]
            ],
            [
              sym("$x9"),
              [
                sym("total"),
                [
                  sym("if"),
                  [sym("=="), sym("status"), 0n],
                  sym("off"),
                  [
                    sym("if"),
                    [sym("=="), sym("status"), 2n],
                    [sym("call"), "rt_acr_upb_send_sync", sym("th"), sym("fd"), sym("data"), sym("off"), sym("tmo_ms")],
                    -1n
                  ]
                ]
              ],
              [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
              [
                sym("ret"),
                [
                  sym("if"),
                  [sym(">="), sym("total"), 0n],
                  [sym("fix-word"), [sym("shl"), sym("total"), 3n]],
                  [null]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_upb_write",
      [[sym("$x7"), sym("th"), sym("fd")], [sym("data"), sym("val")], [sym("tmo_ms"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("$x8"),
        [
          sym("on"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_pbuf_on"]], 0n],
          sym("slen"),
          [sym("$x6"), [sym("-"), [sym("val->i64"), sym("data")], 2n], 8n],
          sym("tslot"),
          [
            sym("+"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n],
            [sym("shl"), [sym("and"), sym("th"), 1048575n], 6n]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("on"), 0n],
            [sym("=="), sym("tmo_ms"), 0n],
            [sym("=="), sym("slen"), 0n],
            [sym(">"), sym("slen"), 1048576n],
            [sym("u>="), sym("fd"), 65536n],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 24n], 1n]
          ],
          [sym("ret"), [sym("fix-word"), -8n]]
        ],
        [
          sym("$x16"),
          [
            sym("and"),
            [sym(">="), sym("slen"), 16384n],
            [
              sym("!="),
              [
                sym("and"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_uring_p3_ok"]], 0n],
                4n
              ],
              0n
            ]
          ],
          "rt_acr_zc_write",
          sym("th"),
          sym("fd"),
          sym("data"),
          sym("tmo_ms")
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym(">"), sym("slen"), 65536n],
            [sym("!="), [sym("and"), sym("on"), 65536n], 0n],
            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 40n], 0n]
          ],
          "rt_acr_upb_write_ops",
          sym("th"),
          sym("fd"),
          sym("data"),
          sym("tmo_ms"),
          0n
        ],
        [
          sym("$x9"),
          [
            sym("rc"),
            [
              sym("sys"),
              sym("sendto"),
              sym("fd"),
              [sym("+"), [sym("-"), [sym("val->i64"), sym("data")], 2n], 16n],
              sym("slen"),
              16448n,
              0n,
              0n
            ]
          ],
          [
            sym("$x16"),
            [sym("or"), [sym("=="), sym("rc"), -11n], [sym("=="), sym("rc"), -4n]],
            "rt_acr_upb_write_ops",
            sym("th"),
            sym("fd"),
            sym("data"),
            sym("tmo_ms"),
            0n
          ],
          [
            sym("$x16"),
            [sym("and"), [sym(">"), sym("rc"), 0n], [sym("<"), sym("rc"), sym("slen")]],
            "rt_acr_upb_write_ops",
            sym("th"),
            sym("fd"),
            sym("data"),
            sym("tmo_ms"),
            sym("rc")
          ],
          [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
          [
            sym("ret"),
            [sym("if"), [sym(">"), sym("rc"), 0n], [sym("fix-word"), [sym("shl"), sym("rc"), 3n]], [null]]
          ]
        ]
      ]
    ]
  ];
}

/** Emit ring-owned SEND_ZC slab accounting. The first 32 bytes are reactor-only metadata. */
// local
function xaAcrUpbZcCqeRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_zc_publish",
      [[sym("$x7"), sym("r"), sym("id"), sym("w")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("p"), [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 184n], 32n]],
        [
          sym("$x3"),
          [sym("i64->ptr"), sym("p")],
          0n,
          [sym("$x6"), sym("r"), 4240n],
          8n,
          sym("id"),
          16n,
          1n,
          24n,
          0n
        ],
        [
          sym("$x3"),
          [sym("i64->ptr"), sym("r")],
          4240n,
          sym("p"),
          4248n,
          [sym("+"), [sym("$x6"), sym("r"), 4248n], 1n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 200n, 1n],
        [sym("call-void"), "rt_acr_p3_stat", sym("r"), 48n, 1n],
        [sym("call-void"), "rt_acr_p3_stat", sym("r"), 51n, 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_zc_cqe",
      [[sym("$x7"), sym("r"), sym("id"), sym("res"), sym("flags")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("link"), [sym("+"), sym("r"), 4240n], sym("rc"), sym("res")],
        [
          sym("while"),
          [sym("!="), [sym("$x6"), sym("link"), 0n], 0n],
          [
            sym("$x8"),
            [
              sym("p"),
              [sym("$x6"), sym("link"), 0n],
              sym("refs"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 16n]
            ],
            [
              sym("$x11"),
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n], sym("id")],
              [sym("set!"), sym("link"), sym("p")],
              [sym("continue")]
            ],
            [
              sym("$x12"),
              [sym("and"), sym("flags"), 8n],
              [
                sym("progn"),
                [
                  sym("$x14"),
                  [
                    sym("and"),
                    [sym("!="), [sym("$x6"), sym("r"), 4304n], 0n],
                    [sym("=="), [sym("$x6"), sym("r"), 4320n], 2n]
                  ],
                  sym("res")
                ],
                [sym("call-void"), "rt_acr_p3_stat", sym("r"), 49n, 1n],
                [
                  sym("$x12"),
                  [sym("and"), sym("res"), 2147483648n],
                  [sym("call-void"), "rt_acr_p3_stat", sym("r"), 50n, 1n]
                ],
                [
                  sym("$x12"),
                  [sym("$x6"), sym("r"), 4304n],
                  [sym("call-void"), "rt_acr_p3_stat", sym("r"), 55n, 1n]
                ],
                [sym("set!"), sym("refs"), [sym("or"), [sym("and"), sym("refs"), 1n], 4n]]
              ],
              [
                sym("progn"),
                [
                  sym("$x12"),
                  [sym("$x6"), sym("r"), 4304n],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), sym("flags"), 2n], 0n],
                      [sym("call-void"), "rt_acr_p3_stat", sym("r"), 56n, 1n]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("=="), sym("res"), -125n],
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 24n], 1n]
                      ],
                      [sym("set!"), sym("rc"), -1000n]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("!="), [sym("and"), sym("flags"), 2n], 0n],
                    [sym("=="), [sym("and"), sym("refs"), 4n], 0n]
                  ],
                  [sym("$x10"), sym("refs"), 2n, sym("refs"), 0n]
                ]
              ]
            ],
            [
              sym("$x12"),
              [sym("and"), sym("refs"), 3n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 16n, sym("refs")],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("link")],
                  0n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("r")],
                  4248n,
                  [sym("-"), [sym("$x6"), sym("r"), 4248n], 1n]
                ],
                [sym("call-void"), "rt_acr_p3_stat", sym("r"), 51n, -1n],
                [sym("call-void"), "rt_acr_upb_stg_put", sym("p")]
              ]
            ],
            [sym("ret"), sym("rc")]
          ]
        ],
        [sym("ret"), sym("rc")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_zc_owned_p",
      [[sym("$x7"), sym("r"), sym("id")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("p"), [sym("$x6"), sym("r"), 4240n]],
        [
          sym("while"),
          [sym("!="), sym("p"), 0n],
          [
            sym("$x14"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n], sym("id")],
            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 16n], 1n]
          ],
          [sym("set!"), sym("p"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_zc_abandon",
      [[sym("r"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("n"), [sym("$x6"), sym("r"), 4248n]],
        [
          sym("if"),
          [sym("!="), sym("n"), 0n],
          [sym("call-void"), "rt_acr_p3_stat", sym("r"), 52n, sym("n")]
        ]
      ]
    ]
  ];
}

/** Emit the TCP write path that stages a different slab for each SEND_ZC attempt. */
// local
function xaAcrUpbZcWriteRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_zc_write",
      [[sym("$x7"), sym("th"), sym("fd")], [sym("data"), sym("val")], [sym("tmo"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("$x9"),
        [
          sym("total"),
          [sym("$x6"), [sym("-"), [sym("val->i64"), sym("data")], 2n], 8n],
          sym("off"),
          0n,
          sym("deadline"),
          -1n,
          sym("dl"),
          0n,
          sym("result"),
          -1n,
          sym("w"),
          [sym("ptr->i64"), [sym("alloca"), 208n]],
          sym("tslot"),
          [
            sym("+"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n],
            [sym("shl"), [sym("and"), sym("th"), 1048575n], 6n]
          ]
        ],
        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 40n, 1n],
        [
          sym("while"),
          [sym("<"), sym("off"), sym("total")],
          [
            sym("if"),
            [sym(">"), sym("tmo"), 0n],
            [
              sym("let-mv"),
              [[sym("next"), sym("i64")], [sym("wdl"), sym("i64")]],
              [sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo")],
              [sym("$x10"), sym("deadline"), sym("next"), sym("dl"), sym("wdl")]
            ]
          ],
          [sym("if"), [sym("<"), sym("dl"), 0n], [sym("break")]],
          [
            sym("$x8"),
            [
              sym("n"),
              [
                sym("if"),
                [sym(">"), [sym("-"), sym("total"), sym("off")], 65504n],
                65504n,
                [sym("-"), sym("total"), sym("off")]
              ],
              sym("p"),
              [sym("if"), [sym("<"), sym("n"), 16384n], 0n, [sym("call"), "rt_acr_upb_stg_get"]],
              sym("rc"),
              -1000n
            ],
            [
              sym("$x12"),
              sym("p"),
              [
                sym("progn"),
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), [sym("+"), sym("p"), 32n]],
                  [
                    sym("i64->ptr"),
                    [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("data")], 2n], 16n], sym("off")]
                  ],
                  sym("n")
                ],
                [
                  sym("$x9"),
                  [sym("sb"), [sym("call"), "rt_acr_upb_begin_mode", sym("fd"), 2n]],
                  [
                    sym("$x12"),
                    sym("sb"),
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("!="), [sym("and"), sym("sb"), 1n], 0n],
                        [sym("<"), [sym("call"), "rt_acr_zc_pressure", [sym("and"), sym("sb"), -2n]], 128n]
                      ],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_acr_upb_fill", sym("w"), sym("fd"), sym("th"), 47n, 0n, sym("dl")],
                        [sym("$x3"), [sym("i64->ptr"), sym("w")], 184n, [sym("+"), sym("p"), 32n], 192n, sym("n"), 200n, 0n],
                        [
                          sym("set!"),
                          sym("rc"),
                          [sym("call"), "rt_acr_upb_park", [sym("and"), sym("sb"), -2n], sym("w"), 3n]
                        ],
                        [sym("$x12"), [sym("$x6"), sym("w"), 200n], [sym("set!"), sym("p"), 0n]]
                      ],
                      [sym("call-void"), "rt_spin_unlock", [sym("and"), sym("sb"), -2n]]
                    ]
                  ]
                ],
                [sym("call-void"), "rt_acr_upb_stg_put", sym("p")]
              ]
            ],
            [
              sym("$x11"),
              [
                sym("or"),
                [sym("=="), sym("rc"), -1000n],
                [sym("=="), sym("rc"), -11n],
                [sym("=="), sym("rc"), -12n],
                [sym("=="), sym("rc"), -22n],
                [sym("=="), sym("rc"), -95n],
                [sym("=="), sym("rc"), -105n]
              ],
              [
                sym("set!"),
                sym("result"),
                [sym("call"), "rt_acr_zc_sync", sym("th"), sym("fd"), sym("data"), sym("off"), sym("deadline")]
              ],
              [sym("break")]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("rc"), 0n], [sym(">"), sym("rc"), sym("n")]],
              [sym("break")]
            ],
            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
          ]
        ],
        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 40n, -1n],
        [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
        [sym("$x15"), [sym("=="), sym("off"), sym("total")], sym("result"), sym("off")],
        [
          sym("ret"),
          [
            sym("if"),
            [sym(">="), sym("result"), 0n],
            [sym("fix-word"), [sym("shl"), sym("result"), 3n]],
            [null]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_zc_pressure",
      [[sym("sb"), sym("i64")]],
      sym("i64"),
      [
        sym("let"),
        [[sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]]],
        [sym("ret"), [sym("+"), [sym("$x6"), sym("r"), 4248n], [sym("$x6"), sym("r"), 368n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_zc_sync",
      [
        [sym("$x7"), sym("th"), sym("fd")],
        [sym("data"), sym("val")],
        [sym("$x7"), sym("off"), sym("deadline")]
      ],
      sym("i64"),
      [
        sym("$x16"),
        [sym("<"), sym("deadline"), 0n],
        "rt_acr_upb_send_sync",
        sym("th"),
        sym("fd"),
        sym("data"),
        sym("off"),
        -1n
      ],
      [
        sym("let"),
        [[sym("now"), sym("i64"), [sym("call"), "rt_acr_now_ns"]]],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("now"), 0n], [sym(">="), sym("now"), sym("deadline")]],
          [sym("ret"), -1n]
        ],
        [
          sym("tailcall"),
          "rt_acr_upb_send_sync",
          sym("th"),
          sym("fd"),
          sym("data"),
          sym("off"),
          [sym("sdiv"), [sym("+"), [sym("-"), sym("deadline"), sym("now")], 999999n], 1000000n]
        ]
      ]
    ]
  ];
}

/** Emit UDP socket records and cancellation transitions under the shard lock. */
// local
function xaAcrUpbUdpStateRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_udp_state",
      [[sym("$x7"), sym("r"), sym("fd")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("idx"), [sym("$x6"), sym("r"), 4272n]],
        [
          sym("ret"),
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("idx"), 0n], [sym("u>="), sym("fd"), 65536n]],
            0n,
            [sym("$x6"), [sym("+"), sym("idx"), [sym("shl"), sym("fd"), 3n]], 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_new",
      [[sym("$x7"), sym("r"), sym("fd"), sym("th")]],
      sym("i64"),
      [sym("if"), [sym("u>="), sym("fd"), 65536n], [sym("ret"), 0n]],
      [
        sym("$x9"),
        [sym("idx"), [sym("$x6"), sym("r"), 4272n]],
        [
          sym("$x13"),
          sym("idx"),
          [
            sym("progn"),
            [sym("set!"), sym("idx"), [sym("sys"), sym("mmap"), 0n, 524288n, 3n, 34n, -1n, 0n]],
            [sym("if"), [sym("<="), sym("idx"), 0n], [sym("ret"), 0n]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4272n, sym("idx")]
          ]
        ],
        [
          sym("$x9"),
          [
            sym("a"),
            [sym("sys"), sym("mmap"), 0n, 4460544n, 3n, 34n, -1n, 0n],
            sym("first"),
            [sym("$x6"), sym("r"), 4256n]
          ],
          [sym("if"), [sym("<="), sym("a"), 0n], [sym("ret"), 0n]],
          [
            sym("let"),
            [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 4096n, 3n, 34n, -1n, 0n]]],
            [
              sym("$x11"),
              [sym("<="), sym("m"), 0n],
              [sym("call-void"), "rt_acr_udp_free_fifo", sym("a")],
              [sym("ret"), 0n]
            ],
            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("m")], 8n, [sym("trunc"), sym("i32"), 28n]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 64n, sym("m")]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 0n, sym("first")],
          [
            sym("if"),
            [sym("!="), sym("first"), 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("first")], 8n, sym("a")]
          ],
          [sym("$x3"), [sym("i64->ptr"), sym("a")], 16n, sym("fd"), 56n, sym("th")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4256n, sym("a")],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("idx"), [sym("shl"), sym("fd"), 3n]]],
            0n,
            sym("a")
          ],
          [sym("ret"), sym("a")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_unlink",
      [[sym("$x7"), sym("r"), sym("a")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("next"), [sym("$x6"), sym("a"), 0n], sym("prev"), [sym("$x6"), sym("a"), 8n]],
        [
          sym("if"),
          [sym("=="), sym("prev"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4256n, sym("next")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n, sym("next")]
        ],
        [
          sym("if"),
          [sym("!="), sym("next"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("next")], 8n, sym("prev")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_drop",
      [[sym("$x7"), sym("r"), sym("a")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_acr_udp_unlink", sym("r"), sym("a")],
      [sym("call-void"), "rt_acr_udp_release_msg", sym("a")],
      [sym("call-void"), "rt_acr_udp_free_fifo", sym("a")]
    ],
    [
      sym("routine"),
      "rt_acr_udp_free_fifo",
      [[sym("a"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("sys-void"), sym("munmap"), sym("a"), 4460544n]
    ],
    [
      sym("routine"),
      "rt_acr_udp_release_msg",
      [[sym("a"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x13"),
        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n], 1n],
        [sym("sys-void"), sym("munmap"), [sym("$x6"), sym("a"), 64n], 4096n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_cancel",
      [[sym("$x7"), sym("sb"), sym("r"), sym("a")]],
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("id"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n],
          sym("f"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("id"), 0n], [sym("!="), [sym("and"), sym("f"), 2n], 0n]],
          [sym("ret"), 0n]
        ],
        [
          sym("$x13"),
          [sym("and"), sym("f"), 1n],
          [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n, 0n], [sym("ret"), 0n]]
        ],
        [
          sym("$x13"),
          [sym("call"), "rt_acr_uring_cancel_token_locked", sym("r"), sym("id")],
          [sym("progn"), [sym("call-void"), "rt_acr_uring_kick", sym("sb")], [sym("ret"), 2n]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n, [sym("or"), sym("f"), 2n]],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("r")],
          208n,
          [sym("+"), [sym("$x6"), sym("r"), 208n], 1n]
        ],
        [sym("$x12"), [sym("call"), "rt_acr_uring_local_p", sym("sb")], [sym("ret"), 1n]],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("r")],
          248n,
          [sym("+"), [sym("$x6"), sym("r"), 248n], 1n]
        ],
        [sym("call-void"), "rt_acr_uring_kick", sym("sb")],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_forget",
      [[sym("$x7"), sym("sb"), sym("r"), sym("fd")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("a"), [sym("call"), "rt_acr_udp_state", sym("r"), sym("fd")]],
        [sym("if"), [sym("=="), sym("a"), 0n], [sym("ret"), 0n]],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), [sym("$x6"), sym("r"), 4272n], [sym("shl"), sym("fd"), 3n]]],
          0n,
          0n
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("a")],
          32n,
          [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n], 4n]
        ],
        [
          sym("$x9"),
          [sym("q"), [sym("call"), "rt_acr_udp_cancel", sym("sb"), sym("r"), sym("a")]],
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n], 0n],
            [sym("call-void"), "rt_acr_udp_drop", sym("r"), sym("a")]
          ],
          [sym("ret"), sym("q")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_wait_cancelled",
      [[sym("$x7"), sym("sb"), sym("fd")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 48n]]],
        [sym("if"), [sym("=="), sym("r"), 0n], [sym("ret")]],
        [
          sym("$x9"),
          [sym("a"), [sym("call"), "rt_acr_udp_state", sym("r"), sym("fd")]],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("a"), 0n],
              [sym("=="), [sym("call"), "rt_acr_upb_accept_has_waiter", sym("fd"), 8n], 0n]
            ],
            [sym("call"), "rt_acr_udp_cancel", sym("sb"), sym("r"), sym("a")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_stage",
      [[sym("$x7"), sym("r"), sym("id")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("fd"),
          [sym("-"), [sym("and"), sym("id"), 131071n], 1n],
          sym("a"),
          [sym("call"), "rt_acr_udp_state", sym("r"), sym("fd")]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("a"), 0n],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n], sym("id")]
          ],
          [sym("ret"), 1n]
        ],
        [
          sym("$x13"),
          [sym("call"), "rt_acr_udp_ring_setup", sym("r")],
          [
            sym("progn"),
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n, 8n],
            [
              sym("ret"),
              [sym("$x13"), [sym("call"), "rt_acr_uring_put_locked", sym("r"), 0n, -1n, 0n, sym("id")], 0n, 1n]
            ]
          ]
        ],
        [
          sym("$x13"),
          [sym("call"), "rt_acr_udp_sqe", sym("r"), sym("fd"), [sym("$x6"), sym("a"), 64n], sym("id")],
          [sym("ret"), 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n, 1n],
        [
          sym("$x3"),
          [sym("i64->ptr"), sym("r")],
          4264n,
          [sym("+"), [sym("$x6"), sym("r"), 4264n], 1n],
          192n,
          [sym("+"), [sym("$x6"), sym("r"), 192n], 1n]
        ],
        [sym("call-void"), "rt_acr_p3_stat", sym("r"), 43n, 1n],
        [sym("call-void"), "rt_acr_p3_stat", sym("r"), 46n, 1n],
        [sym("ret"), 1n]
      ]
    ]
  ];
}

/** Emit UDP completion handlers that validate bounds and preserve whole datagrams in FIFO order. */
// local
function xaAcrUpbUdpCqeRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_udp_stash",
      [[sym("$x7"), sym("sb"), sym("r"), sym("a")], [sym("src"), sym("ptr")], [sym("res"), sym("i64")]],
      sym("i64"),
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("res"), 44n], [sym(">"), sym("res"), 69632n]],
        [sym("ret"), 0n]
      ],
      [
        sym("$x8"),
        [
          sym("name"),
          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("src"), 0n]],
          sym("control"),
          [sym("$x29"), sym("src"), 4n],
          sym("payload"),
          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("src"), 8n]],
          sym("flags"),
          [sym("$x29"), sym("src"), 12n],
          sym("family"),
          [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("src"), 16n]],
          sym("tail"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 48n]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [
              sym("and"),
              [sym("not"), [sym("and"), [sym("=="), sym("name"), 16n], [sym("=="), sym("family"), 2n]]],
              [sym("not"), [sym("and"), [sym("=="), sym("name"), 28n], [sym("=="), sym("family"), 10n]]]
            ],
            [sym("!="), sym("control"), 0n],
            [sym("!="), [sym("and"), sym("flags"), 40n], 0n],
            [sym(">"), sym("payload"), [sym("-"), sym("res"), 44n]]
          ],
          [sym("ret"), 0n]
        ],
        [sym("call-void"), "rt_acr_udp_mark", sym("sb"), sym("r"), sym("a")],
        [
          sym("$x9"),
          [sym("w"), [sym("$x6"), sym("a"), 80n]],
          [
            sym("$x12"),
            sym("w"),
            [
              sym("$x9"),
              [sym("n"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 176n]],
              [
                sym("$x11"),
                [sym("<"), sym("n"), [sym("$x6"), sym("w"), 192n]],
                [
                  sym("call-void"),
                  "rt_acr_udp_copy_msg",
                  sym("src"),
                  [
                    sym("i64->ptr"),
                    [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 184n], [sym("shl"), sym("n"), 6n]]
                  ],
                  [sym("$x6"), sym("w"), 168n]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 176n, [sym("+"), sym("n"), 1n]],
                [sym("ret"), 1n]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym(">="),
            [sym("-"), sym("tail"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 40n]],
            64n
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("$x8"),
          [
            sym("off"),
            [sym("*"), [sym("and"), sym("tail"), 63n], 69632n],
            sym("bytes"),
            [sym("+"), 44n, sym("payload")],
            sym("hi"),
            [sym("+"), sym("off"), sym("bytes")]
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), [sym("+"), sym("a"), 4096n], sym("off")]],
            sym("src"),
            sym("bytes")
          ],
          [
            sym("if"),
            [sym(">"), sym("hi"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 88n]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 88n, sym("hi")]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 48n, [sym("+"), sym("tail"), 1n]],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_cqe_record",
      [[sym("$x7"), sym("r"), sym("fd"), sym("id")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("a"), [sym("call"), "rt_acr_udp_state", sym("r"), sym("fd")]],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("a"), 0n],
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n], sym("id")]
          ],
          [sym("ret"), sym("a")]
        ],
        [sym("set!"), sym("a"), [sym("$x6"), sym("r"), 4256n]],
        [
          sym("while"),
          [sym("!="), sym("a"), 0n],
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n], sym("id")],
            [sym("ret"), sym("a")]
          ],
          [sym("set!"), sym("a"), [sym("$x6"), sym("a"), 0n]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_mark",
      [[sym("$x7"), sym("sb"), sym("r"), sym("a")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("$x12"), [sym("$x6"), sym("a"), 72n], [sym("ret")]],
      [
        sym("store"),
        sym("i64"),
        [sym("i64->ptr"), sym("a")],
        72n,
        [sym("or"), [sym("$x6"), sym("r"), 4328n], 1n]
      ],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4328n, sym("a")],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 40n],
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 48n]
        ],
        [sym("ret")]
      ],
      [
        sym("let-mv"),
        [[sym("first"), sym("i64")], [sym("noff"), sym("i64")]],
        [sym("call"), "rt_acr_reactor_fd_iter", [sym("+"), sym("sb"), 24n], [sym("$x6"), sym("a"), 16n]],
        [
          sym("$x9"),
          [sym("w"), sym("first")],
          [
            sym("while"),
            [sym("!="), sym("w"), 0n],
            [
              sym("$x11"),
              [sym("=="), [sym("$x6"), sym("w"), 112n], 8n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 80n, sym("w")],
              [sym("ret")]
            ],
            [sym("set!"), sym("w"), [sym("$x6"), [sym("+"), sym("w"), sym("noff")], 0n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_flush",
      [[sym("$x7"), sym("sb"), sym("r"), sym("wake0")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("a"), [sym("$x6"), sym("r"), 4328n], sym("wake"), sym("wake0")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("r")], 4328n, 0n],
        [
          sym("while"),
          [sym("!="), sym("a"), 0n],
          [
            sym("$x9"),
            [sym("next"), [sym("and"), [sym("$x6"), sym("a"), 72n], -2n], sym("w"), [sym("$x6"), sym("a"), 80n]],
            [sym("$x3"), [sym("i64->ptr"), sym("a")], 72n, 0n, 80n, 0n],
            [
              sym("$x11"),
              [
                sym("and"),
                [sym("!="), sym("w"), 0n],
                [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 176n], 0n]
              ],
              [sym("call-void"), "rt_acr_reactor_unlink_locked", [sym("+"), sym("sb"), 24n], sym("w")],
              [sym("$x3"), [sym("i64->ptr"), sym("w")], 48n, 1n, 0n, sym("wake")],
              [sym("set!"), sym("wake"), sym("w")]
            ],
            [
              sym("$x9"),
              [
                sym("queued"),
                [
                  sym("-"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 48n],
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 40n]
                ]
              ],
              [
                sym("$x11"),
                [
                  sym("and"),
                  [sym(">"), sym("queued"), 0n],
                  [sym("=="), [sym("$x6"), sym("r"), 4304n], 0n],
                  [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("r")], 216n], 0n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("a")],
                  32n,
                  [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n], 16n]
                ],
                [sym("call"), "rt_acr_udp_cancel", sym("sb"), sym("r"), sym("a")]
              ],
              [
                sym("$x15"),
                [
                  sym("or"),
                  [sym(">"), sym("queued"), 0n],
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n], 0n]
                ],
                sym("wake"),
                [sym("call"), "rt_acr_udp_wake", sym("sb"), [sym("$x6"), sym("a"), 16n], sym("wake")]
              ]
            ],
            [sym("set!"), sym("a"), sym("next")]
          ]
        ],
        [sym("ret"), sym("wake")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_wake",
      [[sym("$x7"), sym("sb"), sym("fd"), sym("wake0")]],
      sym("i64"),
      [
        sym("let-mv"),
        [[sym("first"), sym("i64")], [sym("noff"), sym("i64")]],
        [sym("call"), "rt_acr_reactor_fd_iter", [sym("+"), sym("sb"), 24n], sym("fd")],
        [
          sym("$x9"),
          [sym("w"), sym("first"), sym("wake"), sym("wake0")],
          [
            sym("while"),
            [sym("!="), sym("w"), 0n],
            [
              sym("$x9"),
              [sym("next"), [sym("$x6"), [sym("+"), sym("w"), sym("noff")], 0n]],
              [
                sym("$x11"),
                [sym("=="), [sym("$x6"), sym("w"), 112n], 8n],
                [sym("call-void"), "rt_acr_reactor_unlink_locked", [sym("+"), sym("sb"), 24n], sym("w")],
                [sym("$x3"), [sym("i64->ptr"), sym("w")], 48n, 1n, 0n, sym("wake")],
                [sym("set!"), sym("wake"), sym("w")]
              ],
              [sym("set!"), sym("w"), sym("next")]
            ]
          ],
          [sym("ret"), sym("wake")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_cqe",
      [[sym("$x7"), sym("sb"), sym("r"), sym("id"), sym("res"), sym("flags"), sym("wake")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("fd"),
          [sym("-"), [sym("and"), sym("id"), 131071n], 1n],
          sym("a"),
          [sym("call"), "rt_acr_udp_cqe_record", sym("r"), sym("fd"), sym("id")],
          sym("f"),
          [
            sym("if"),
            [sym("=="), sym("a"), 0n],
            0n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n]
          ],
          sym("bid"),
          [sym("shr"), sym("flags"), 16n]
        ],
        [
          sym("$x11"),
          [
            sym("and"),
            [sym("!="), [sym("and"), sym("flags"), 1n], 0n],
            [sym("u<"), sym("bid"), 256n],
            [sym("!="), sym("res"), -105n]
          ],
          [sym("call-void"), "rt_acr_p3_stat", sym("r"), 47n, 1n],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("a"), 0n], [sym("=="), [sym("and"), sym("f"), 4n], 0n]],
            [
              sym("let*"),
              [
                [
                  sym("src"),
                  sym("ptr"),
                  [sym("i64->ptr"), [sym("+"), [sym("$x6"), sym("r"), 4288n], [sym("*"), sym("bid"), 69632n]]]
                ],
                [
                  sym("taken"),
                  sym("i64"),
                  [sym("call"), "rt_acr_udp_stash", sym("sb"), sym("r"), sym("a"), sym("src"), sym("res")]
                ]
              ],
              [sym("call-void"), "rt_acr_p3_stat", sym("r"), [sym("$x13"), sym("taken"), 45n, 44n], 1n]
            ]
          ],
          [sym("call-void"), "rt_acr_udp_recycle", sym("r"), sym("bid")],
          [sym("call-void"), "rt_acr_p3_stat", sym("r"), 47n, -1n]
        ],
        [sym("if"), [sym("=="), sym("a"), 0n], [sym("ret"), sym("wake")]],
        [
          sym("$x12"),
          [sym("and"), sym("flags"), 2n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("r")],
            200n,
            [sym("+"), [sym("$x6"), sym("r"), 200n], 1n]
          ]
        ],
        [
          sym("$x13"),
          [sym("and"), sym("flags"), 2n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 24n, 0n],
            [
              sym("$x12"),
              [sym("and"), sym("f"), 1n],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("r")],
                  4264n,
                  [sym("-"), [sym("$x6"), sym("r"), 4264n], 1n]
                ],
                [sym("call-void"), "rt_acr_p3_stat", sym("r"), 46n, -1n]
              ]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("a")],
              32n,
              [
                sym("or"),
                [sym("and"), sym("f"), 28n],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("<"), sym("res"), 0n],
                    [sym("!="), sym("res"), -105n],
                    [sym("!="), sym("res"), -125n]
                  ],
                  8n,
                  0n
                ]
              ]
            ],
            [
              sym("$x12"),
              [sym("and"), sym("f"), 4n],
              [
                sym("progn"),
                [
                  sym("$x13"),
                  [sym("$x6"), sym("r"), 4304n],
                  [sym("call-void"), "rt_acr_udp_drop", sym("r"), sym("a")]
                ],
                [sym("ret"), sym("wake")]
              ]
            ],
            [sym("call-void"), "rt_acr_udp_mark", sym("sb"), sym("r"), sym("a")]
          ]
        ],
        [sym("ret"), sym("wake")]
      ]
    ]
  ];
}

/** Emit the UDP FIFO transfer to a live handle and safe stalled-owner fallback. */
// local
function xaAcrUpbUdpSpillRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_udp_spill_all",
      [[sym("r"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("a"), [sym("$x6"), sym("r"), 4256n]],
        [
          sym("while"),
          [sym("!="), sym("a"), 0n],
          [
            sym("$x9"),
            [sym("next"), [sym("$x6"), sym("a"), 0n]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n], 4n], 0n],
                [
                  sym("!="),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 40n],
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 48n]
                ]
              ],
              [
                sym("$x8"),
                [
                  sym("th"),
                  [sym("$x6"), sym("a"), 56n],
                  sym("lk"),
                  [sym("call"), "rt_acr_tcp_fd_lock_ptr", sym("th")]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                  sym("$x9"),
                  [sym("ep"), [sym("call"), "rt_acr_tcp_fd_slot_locked", sym("th")]],
                  [
                    sym("$x11"),
                    [
                      sym("and"),
                      [sym("!="), sym("ep"), 0n],
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 24n], 2n]
                    ],
                    [sym("call-void"), "rt_acr_udp_unlink", sym("r"), sym("a")],
                    [sym("call-void"), "rt_acr_udp_release_msg", sym("a")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("a")], 64n, 0n],
                    [
                      sym("store"),
                      sym("i64"),
                      [
                        sym("i64->ptr"),
                        [sym("+"), [sym("$x6"), sym("r"), 4272n], [sym("shl"), [sym("$x6"), sym("a"), 16n], 3n]]
                      ],
                      0n,
                      0n
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("ep")], 32n, sym("a")],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("ep")], 16n, 1n]
                  ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("lk")]
              ]
            ],
            [sym("set!"), sym("a"), sym("next")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_peer_p",
      [[sym("$x7"), sym("r"), sym("fd")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("a"), [sym("call"), "rt_acr_udp_state", sym("r"), sym("fd")]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("a"), 0n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 32n], 1n], 0n],
            [
              sym("!="),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 40n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("a")], 48n]
            ]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("$x9"),
          [sym("w"), [sym("$x6"), [sym("call"), "rt_acr_reactor_fdwt_ptr", sym("fd")], 0n], sym("n"), 0n],
          [
            sym("while"),
            [sym("!="), sym("w"), 0n],
            [sym("$x15"), [sym("=="), [sym("$x6"), sym("w"), 112n], 8n], sym("n"), [sym("+"), sym("n"), 1n]],
            [sym("if"), [sym(">"), sym("n"), 1n], [sym("ret"), 0n]],
            [sym("set!"), sym("w"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120n]]
          ],
          [sym("ret"), [sym("if"), [sym("=="), sym("n"), 1n], 1n, 0n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_udp_peer_fallback",
      [[sym("$x7"), sym("sb"), sym("r"), sym("fd"), sym("th")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("ep"),
            sym("i64"),
            [
              sym("+"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0n],
              [sym("shl"), [sym("and"), sym("th"), 1048575n], 6n]
            ]
          ]
        ],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("ep")], 16n, 1n],
        [sym("call"), "rt_acr_udp_forget", sym("sb"), sym("r"), sym("fd")]
      ]
    ]
  ];
}

/** Return every completion I/O Alien-S v2 form, appended to the reactor's form list. */
export function xaAcrUpbRoutines(): unknown {
  return xaAppendFast(
    xaAcrUpbDataForms(),
    xaAirRtW1nExpandList(
      xaAcrReactorConcat(
        [
          xaAcrUpbRingRoutines(),
          xaAcrUpbAcceptProbeRoutines(),
          xaAcrUpbAcceptTableRoutines(),
          xaAcrUpbAcceptCqeRoutines(),
          xaAcrUpbAcceptActorRoutines(),
          xaAcrUpbAcceptCloseRoutines(),
          xaAcrUpbStashRoutines(),
          xaAcrUpbCqeRoutines(),
          xaAcrUpbCancelRoutines(),
          xaAcrUpbBeginRoutines(),
          xaAcrUpbOpRoutines(),
          xaAcrUpbReadRoutines(),
          xaAcrUpbSpillRoutines(),
          xaAcrUpbSpliceRoutines(),
          xaAcrUpbStgRoutines(),
          xaAcrUpbSendRoutines(),
          xaAcrUpbZcCqeRoutines(),
          xaAcrUpbZcWriteRoutines(),
          xaAcrUpbUdpStateRoutines(),
          xaAcrUpbUdpCqeRoutines(),
          xaAcrUpbUdpSpillRoutines()
        ]
      ),
      null,
      xaAirRtW1nStmpl(),
      null
    )
  );
}

/** Return the exact signature allowlist for every routine in xa-acr-upb-routines. */
export function xaAcrUpbExpectedSigs(): unknown {
  return [
    ["rt_acr_upb_choose", null, ["i64"]],
    ["rt_acr_upb_setup", ["i64"], ["i64"]],
    ["rt_acr_uring_dispose", ["i64"], null],
    ["rt_acr_upb_recycle_locked", ["i64", "i64"], null],
    ["rt_acr_upb_ent", ["i64", "i64"], ["i64"]],
    ["rt_acr_upb_pinned", ["i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_probe", null, ["i64"]],
    ["rt_acr_upb_accept_probe_connect", ["i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_probe_drain", ["i64"], ["i64"]],
    ["rt_acr_upb_accept_state", ["i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_new_locked", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_pop_locked", ["i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_push_locked", ["i64", "i64", "i64"], null],
    ["rt_acr_upb_accept_detach_locked", ["i64", "i64"], null],
    ["rt_acr_upb_accept_clear_locked", ["i64", "i64"], null],
    ["rt_acr_upb_accept_drop_locked", ["i64", "i64", "i64"], null],
    ["rt_acr_upb_accept_release", ["i64"], null],
    ["rt_acr_upb_accept_arm_locked", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_sqe_locked", ["i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_disarm_locked", ["i64", "i64", "i64"], null],
    ["rt_acr_upb_accept_has_waiter", ["i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_idle_locked", ["i64", "i64"], null],
    ["rt_acr_upb_accept_deliver_locked", ["i64", "i64", "i64", "i64", "i64"], ["i64", "i64"]],
    ["rt_acr_upb_accept_offer_locked", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_cqe_locked", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_stat_locked", ["i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_kind", ["i64"], ["i64"]],
    ["rt_acr_upb_accept_ring_locked", ["i64"], ["i64"]],
    ["rt_acr_upb_accept", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_resume_locked", ["i64", "i64", "i64"], null],
    ["rt_acr_upb_accept_wait_locked", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_result", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_saved", ["i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_close", ["i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_await", ["i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_retire_locked", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_save_locked", ["i64", "i64", "i64"], null],
    ["rt_acr_upb_accept_retire_cancel_locked", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_accept_drain_locked", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_sqe_locked", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_put_sqe", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_put_zc_sqe", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_push_locked", ["i64", "i64", "i64", "i64"], null],
    ["rt_acr_upb_take_locked", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_forget_locked", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_dirty_mark_locked", ["i64", "i64"], null],
    ["rt_acr_upb_ms_cqe_locked", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_deliver_locked", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_flush_dirty_locked", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_find_locked", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_cqe_locked", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_cancel_locked", ["i64", "i64", "i64"], null],
    ["rt_acr_upb_retire_locked", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_test_stat", ["i64"], ["i64"]],
    ["rt_acr_upb_begin", ["i64"], ["i64"]],
    ["rt_acr_upb_begin_mode", ["i64", "i64"], ["i64"]],
    ["rt_acr_upb_park", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_park_wk", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_token_locked", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_stream_p", ["i64"], ["i64"]],
    ["rt_acr_upb_fill", ["i64", "i64", "i64", "i64", "i64", "i64"], null],
    ["rt_acr_upb_unlock_wake", ["i64", "i64"], null],
    ["rt_acr_upb_recv_locked", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_ring_read", ["i64", "i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_read_result", ["i64", "i64", "i64"], ["val"]],
    ["rt_acr_upb_read_staged", ["i64", "i64", "i64", "i64", "i64"], ["val"]],
    ["rt_acr_upb_read_large", ["i64", "i64", "i64", "i64"], ["val"]],
    ["rt_acr_upb_read", ["i64", "i64", "i64", "i64"], ["val"]],
    ["rt_acr_upb_spill_all_locked", ["i64"], null],
    ["rt_acr_upb_spill_put_locked", ["i64", "i64", "i64", "i64"], null],
    ["rt_acr_upb_spill_take", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_spill_drop", ["i64"], null],
    ["rt_acr_upb_relay", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_detach_read", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_splice_pre", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64", "i64"]],
    ["rt_acr_tcp_splice_impl", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_splice_pipe", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_stg_get", null, ["i64"]],
    ["rt_acr_upb_stg_put", ["i64"], null],
    ["rt_acr_upb_stg_drain", null, null],
    ["rt_acr_upb_stg_cached", null, ["i64"]],
    ["rt_acr_upb_send_loop", ["i64", "i64", "i64", "val", "i64", "i64", "i64"], ["i64", "i64"]],
    ["rt_acr_upb_send_sync", ["i64", "i64", "val", "i64", "i64"], ["i64"]],
    ["rt_acr_upb_write_sync", ["i64", "i64", "val", "i64", "i64"], ["val"]],
    ["rt_acr_upb_write_ops", ["i64", "i64", "val", "i64", "i64"], ["val"]],
    ["rt_acr_upb_write", ["i64", "i64", "val", "i64"], ["val"]],
    ["rt_acr_zc_publish", ["i64", "i64", "i64"], null],
    ["rt_acr_zc_cqe", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_zc_owned_p", ["i64", "i64"], ["i64"]],
    ["rt_acr_zc_abandon", ["i64"], null],
    ["rt_acr_zc_write", ["i64", "i64", "val", "i64"], ["val"]],
    ["rt_acr_zc_pressure", ["i64"], ["i64"]],
    ["rt_acr_zc_sync", ["i64", "i64", "val", "i64", "i64"], ["i64"]],
    ["rt_acr_udp_state", ["i64", "i64"], ["i64"]],
    ["rt_acr_udp_new", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_udp_unlink", ["i64", "i64"], null],
    ["rt_acr_udp_drop", ["i64", "i64"], null],
    ["rt_acr_udp_free_fifo", ["i64"], null],
    ["rt_acr_udp_release_msg", ["i64"], null],
    ["rt_acr_udp_cancel", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_udp_forget", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_udp_wait_cancelled", ["i64", "i64"], null],
    ["rt_acr_udp_stage", ["i64", "i64"], ["i64"]],
    ["rt_acr_udp_stash", ["i64", "i64", "i64", "ptr", "i64"], ["i64"]],
    ["rt_acr_udp_mark", ["i64", "i64", "i64"], null],
    ["rt_acr_udp_flush", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_udp_cqe_record", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_udp_wake", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_udp_cqe", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_udp_spill_all", ["i64"], null],
    ["rt_acr_udp_peer_p", ["i64", "i64"], ["i64"]],
    ["rt_acr_udp_peer_fallback", ["i64", "i64", "i64", "i64"], null]
  ];
}

/** Prepend n zero quads to the reversed data IR acc (the staging slab pool slots). */
// local
function xaAcrUpbZeroQuads(acc: unknown, n: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaAcrUpbZeroQuads(xaAsm(acc, quadData(0n)), al_wrap((n - 1n)));
  }
}

/**
 * Return the trailing uring-only .data IR: the issuer-rejection counter, the requested buffer count, and the
 * staging slab pool (slot count + 1, map count, 128 slots). Emitters place it after all other data so no epoll
 * offset moves.
 */
export function xaAcrUpbUringDataIr(): unknown {
  return reverse(
    xaAcrUpbZeroQuads(xaAsm(
      null,
      label("acr_uring_eexist"),
      quadData(0n),
      label("acr_uring_pbuf_on"),
      quadData(0n),
      label("acr_uring_batch_on"),
      quadData(0n),
      label("acr_uring_accept_ok"),
      quadData(0n),
      label("acr_upb_stg_cap"),
      quadData(0n),
      label("acr_upb_stg_miss"),
      quadData(0n),
      label("acr_uring_p3_ok"),
      quadData(0n),
      label("acr_uring_p3_stats"),
      quadData(0n),
      quadData(0n),
      quadData(0n),
      quadData(0n),
      quadData(0n),
      quadData(0n),
      quadData(0n),
      quadData(0n),
      quadData(0n),
      quadData(0n),
      quadData(0n),
      quadData(0n),
      quadData(0n),
      quadData(0n),
      label("acr_upb_stg_slots")
    ), 128n)
  );
}


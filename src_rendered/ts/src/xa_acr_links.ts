// [Alien pure view (ts) | 3 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/** Return static AIR (data ...) forms for supervision exit symbols and error diagnostics. */
export function xaAcrLinksDataForms(): unknown {
  return [
    [sym("data"), "acr_d_sym_exit", "string", "exit"],
    [sym("data"), "acr_d_sym_kill", "string", "kill"],
    [sym("data"), "acr_d_msg_noproc", "string", "link: target process does not exist\n"],
    [sym("data"), "acr_d_msg_killed", "string", "actor exited by signal\n"]
  ];
}

/**
 * Return Alien-S v2 runtime routines implementing actor links, trap-exit, exit signals,
 * and reap-time link propagation.
 */
export function xaAcrLinksRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_otp_link_has_locked",
      [[sym("act"), sym("i64")], [sym("peer"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 176n]]],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], sym("peer")],
            [sym("ret"), 1n]
          ],
          [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_otp_link_remove_locked",
      [[sym("act"), sym("i64")], [sym("peer"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 176n]],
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
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], sym("peer")],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("=="), sym("prev"), 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 176n, sym("nxt")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 8n, sym("nxt")]
                ],
                [sym("call-void"), "rt_w2p_mon_free", sym("cur")],
                [sym("call-void"), "rt_acr_desc_release", sym("peer")],
                [sym("ret"), 1n]
              ]
            ],
            [sym("set!"), sym("prev"), sym("cur")],
            [sym("set!"), sym("cur"), sym("nxt")]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_otp_force_exit",
      [[sym("target"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("widx"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 8n]]],
        [sym("if"), [sym("<"), sym("widx"), 0n], [sym("ret")]],
        [
          sym("let"),
          [
            [
              sym("warr"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]
            ]
          ],
          [sym("if"), [sym("=="), sym("warr"), 0n], [sym("ret")]],
          [
            sym("let"),
            [
              [sym("mlk"), sym("i64"), [sym("+"), sym("target"), 64n]],
              [sym("w"), sym("i64"), 0n],
              [sym("need_wake"), sym("i64"), 0n],
              [sym("marked"), sym("i64"), 0n]
            ],
            [sym("call-void"), "rt_spin_lock", sym("mlk")],
            [
              sym("if"),
              [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88n], 0n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("target")], 192n, 2n],
                [sym("set!"), sym("marked"), 1n],
                [sym("set!"), sym("widx"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 8n]],
                [
                  sym("if"),
                  [sym(">="), sym("widx"), 0n],
                  [
                    sym("while"),
                    [sym("=="), 1n, 1n],
                    [sym("set!"), sym("w"), [sym("+"), sym("warr"), [sym("*"), sym("widx"), 192n]]],
                    [sym("call-void"), "rt_spin_lock", sym("w")],
                    [
                      sym("let"),
                      [[sym("widx2"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 8n]]],
                      [
                        sym("if"),
                        [sym("=="), sym("widx2"), sym("widx")],
                        [
                          sym("progn"),
                          [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("target")], 16n], 4n],
                            [
                              sym("progn"),
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("target")], 16n, 0n],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("target")], 128n, 0n],
                              [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("target")],
                              [sym("set!"), sym("need_wake"), [sym("call"), "rt_acr_claim_worker_wake", sym("w")]]
                            ]
                          ],
                          [sym("call-void"), "rt_spin_unlock", sym("w")],
                          [sym("break")]
                        ],
                        [
                          sym("progn"),
                          [sym("call-void"), "rt_spin_unlock", sym("w")],
                          [sym("set!"), sym("widx"), sym("widx2")],
                          [sym("if"), [sym("<"), sym("widx"), 0n], [sym("break")]]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("mlk")],
            [
              sym("if"),
              [sym("!="), sym("need_wake"), 0n],
              [sym("sys-void"), sym("futex"), [sym("+"), sym("w"), 32n], 129n, 1n, 0n, 0n, 0n]
            ],
            [
              sym("if"),
              [sym("!="), sym("marked"), 0n],
              [sym("call-void"), "rt_acr_reactor_cancel_actor", sym("target")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_otp_deliver_exit_sym",
      [[sym("dst_act"), sym("i64")], [sym("raw_pid"), sym("i64")], [sym("kind"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("enc"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", 0n]]],
        [sym("if"), [sym("=="), sym("enc"), 0n], [sym("ret")]],
        [
          sym("let"),
          [
            [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("enc"), 24n]]],
            [sym("plen"), sym("i64"), 33n]
          ],
          [sym("store"), sym("i8"), sym("p"), 0n, [sym("trunc"), sym("i8"), 5n]],
          [sym("store"), sym("i8"), sym("p"), 1n, [sym("trunc"), sym("i8"), 4n]],
          [sym("store"), sym("i32"), sym("p"), 2n, [sym("trunc"), sym("i32"), 4n]],
          [sym("store"), sym("i8"), sym("p"), 6n, [sym("trunc"), sym("i8"), 101n]],
          [sym("store"), sym("i8"), sym("p"), 7n, [sym("trunc"), sym("i8"), 120n]],
          [sym("store"), sym("i8"), sym("p"), 8n, [sym("trunc"), sym("i8"), 105n]],
          [sym("store"), sym("i8"), sym("p"), 9n, [sym("trunc"), sym("i8"), 116n]],
          [sym("store"), sym("i8"), sym("p"), 10n, [sym("trunc"), sym("i8"), 5n]],
          [sym("store"), sym("i8"), sym("p"), 11n, [sym("trunc"), sym("i8"), 8n]],
          [sym("store"), sym("i64"), sym("p"), 12n, sym("raw_pid")],
          [sym("store"), sym("i8"), sym("p"), 20n, [sym("trunc"), sym("i8"), 5n]],
          [sym("store"), sym("i8"), sym("p"), 21n, [sym("trunc"), sym("i8"), 4n]],
          [
            sym("if"),
            [sym("=="), sym("kind"), 0n],
            [
              sym("progn"),
              [sym("store"), sym("i32"), sym("p"), 22n, [sym("trunc"), sym("i32"), 6n]],
              [sym("store"), sym("i8"), sym("p"), 26n, [sym("trunc"), sym("i8"), 110n]],
              [sym("store"), sym("i8"), sym("p"), 27n, [sym("trunc"), sym("i8"), 111n]],
              [sym("store"), sym("i8"), sym("p"), 28n, [sym("trunc"), sym("i8"), 114n]],
              [sym("store"), sym("i8"), sym("p"), 29n, [sym("trunc"), sym("i8"), 109n]],
              [sym("store"), sym("i8"), sym("p"), 30n, [sym("trunc"), sym("i8"), 97n]],
              [sym("store"), sym("i8"), sym("p"), 31n, [sym("trunc"), sym("i8"), 108n]],
              [sym("store"), sym("i8"), sym("p"), 32n, [sym("trunc"), sym("i8"), 0n]],
              [sym("set!"), sym("plen"), 33n]
            ],
            [
              sym("if"),
              [sym("=="), sym("kind"), 3n],
              [
                sym("progn"),
                [sym("store"), sym("i32"), sym("p"), 22n, [sym("trunc"), sym("i32"), 6n]],
                [sym("store"), sym("i8"), sym("p"), 26n, [sym("trunc"), sym("i8"), 110n]],
                [sym("store"), sym("i8"), sym("p"), 27n, [sym("trunc"), sym("i8"), 111n]],
                [sym("store"), sym("i8"), sym("p"), 28n, [sym("trunc"), sym("i8"), 112n]],
                [sym("store"), sym("i8"), sym("p"), 29n, [sym("trunc"), sym("i8"), 114n]],
                [sym("store"), sym("i8"), sym("p"), 30n, [sym("trunc"), sym("i8"), 111n]],
                [sym("store"), sym("i8"), sym("p"), 31n, [sym("trunc"), sym("i8"), 99n]],
                [sym("store"), sym("i8"), sym("p"), 32n, [sym("trunc"), sym("i8"), 0n]],
                [sym("set!"), sym("plen"), 33n]
              ],
              [
                sym("progn"),
                [sym("store"), sym("i32"), sym("p"), 22n, [sym("trunc"), sym("i32"), 5n]],
                [sym("store"), sym("i8"), sym("p"), 26n, [sym("trunc"), sym("i8"), 101n]],
                [sym("store"), sym("i8"), sym("p"), 27n, [sym("trunc"), sym("i8"), 114n]],
                [sym("store"), sym("i8"), sym("p"), 28n, [sym("trunc"), sym("i8"), 114n]],
                [sym("store"), sym("i8"), sym("p"), 29n, [sym("trunc"), sym("i8"), 111n]],
                [sym("store"), sym("i8"), sym("p"), 30n, [sym("trunc"), sym("i8"), 114n]],
                [sym("store"), sym("i8"), sym("p"), 31n, [sym("trunc"), sym("i8"), 0n]],
                [sym("set!"), sym("plen"), 32n]
              ]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("enc")], 16n, sym("plen")],
          [
            sym("if"),
            [sym("<="), [sym("call"), "rt_acr_deliver_msg", sym("dst_act"), sym("enc"), 0n], 0n],
            [sym("call-void"), "rt_w2p_msg_free", sym("enc")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_link",
      [[sym("target_pid_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [
        sym("let"),
        [[sym("wp"), sym("i64"), [sym("val->i64"), sym("target_pid_val")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wp"), 7n], 5n],
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5n]], 0n], 248n],
              72n
            ]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_not_pid"]],
            [sym("ret"), [null]]
          ]
        ],
        [sym("call-void"), "rt_w2p_enter_multicore"],
        [
          sym("let*"),
          [
            [sym("self_act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
            [
              sym("raw_pid"),
              sym("i64"),
              [
                sym("load"),
                sym("i64"),
                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("target_pid_val")], 5n]],
                8n
              ]
            ],
            [sym("dst_node"), sym("i64"), [sym("shr"), sym("raw_pid"), 32n]],
            [sym("dst_local"), sym("i64"), [sym("and"), sym("raw_pid"), 4294967295n]],
            [
              sym("my_node"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("dst_node"), sym("my_node")],
            [
              sym("let"),
              [[sym("target"), sym("i64"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]],
              [
                sym("if"),
                [sym("=="), sym("target"), sym("self_act")],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_acr_desc_release", sym("target")],
                  [sym("ret"), [sym("true")]]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("target"), 0n],
                [
                  sym("let"),
                  [
                    [sym("n1"), sym("i64"), [sym("call"), "rt_w2p_mon_alloc"]],
                    [sym("n2"), sym("i64"), [sym("call"), "rt_w2p_mon_alloc"]]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("n1"), 0n], [sym("=="), sym("n2"), 0n]],
                    [
                      sym("progn"),
                      [sym("if"), [sym("!="), sym("n1"), 0n], [sym("call-void"), "rt_w2p_mon_free", sym("n1")]],
                      [sym("if"), [sym("!="), sym("n2"), 0n], [sym("call-void"), "rt_w2p_mon_free", sym("n2")]],
                      [sym("call-void"), "rt_acr_desc_release", sym("target")],
                      [sym("call-void"), "rt_gc_oom"],
                      [sym("ret"), [null]]
                    ]
                  ],
                  [
                    sym("let*"),
                    [
                      [
                        sym("lo"),
                        sym("i64"),
                        [sym("if"), [sym("u<"), sym("self_act"), sym("target")], sym("self_act"), sym("target")]
                      ],
                      [
                        sym("hi"),
                        sym("i64"),
                        [sym("if"), [sym("u<"), sym("self_act"), sym("target")], sym("target"), sym("self_act")]
                      ],
                      [sym("lo_lk"), sym("i64"), [sym("+"), sym("lo"), 64n]],
                      [sym("hi_lk"), sym("i64"), [sym("+"), sym("hi"), 64n]],
                      [sym("linked"), sym("i64"), 0n]
                    ],
                    [sym("call-void"), "rt_spin_lock", sym("lo_lk")],
                    [sym("call-void"), "rt_spin_lock", sym("hi_lk")],
                    [
                      sym("if"),
                      [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88n], 0n],
                      [
                        sym("progn"),
                        [sym("set!"), sym("linked"), 1n],
                        [
                          sym("if"),
                          [sym("=="), [sym("call"), "rt_acr_otp_link_has_locked", sym("self_act"), sym("target")], 0n],
                          [
                            sym("progn"),
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 208n, 1n],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("target")], 208n, 1n],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n1")], 0n, sym("target")],
                            [
                              sym("store"),
                              sym("i64"),
                              [sym("i64->ptr"), sym("n1")],
                              8n,
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 176n]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 176n, sym("n1")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n2")], 0n, sym("self_act")],
                            [
                              sym("store"),
                              sym("i64"),
                              [sym("i64->ptr"), sym("n2")],
                              8n,
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("target")], 176n]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("target")], 176n, sym("n2")],
                            [sym("set!"), sym("n1"), 0n],
                            [sym("set!"), sym("n2"), 0n]
                          ]
                        ]
                      ]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("hi_lk")],
                    [sym("call-void"), "rt_spin_unlock", sym("lo_lk")],
                    [sym("if"), [sym("!="), sym("n1"), 0n], [sym("call-void"), "rt_w2p_mon_free", sym("n1")]],
                    [sym("if"), [sym("!="), sym("n2"), 0n], [sym("call-void"), "rt_w2p_mon_free", sym("n2")]],
                    [sym("call-void"), "rt_acr_desc_release", sym("target")],
                    [sym("if"), [sym("!="), sym("linked"), 0n], [sym("ret"), [sym("true")]]]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 184n], 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_acr_otp_deliver_exit_sym", sym("self_act"), sym("raw_pid"), 3n],
              [sym("ret"), [sym("true")]]
            ],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_noproc"]],
              [sym("ret"), [null]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_unlink",
      [[sym("target_pid_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [
        sym("let"),
        [[sym("wp"), sym("i64"), [sym("val->i64"), sym("target_pid_val")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wp"), 7n], 5n],
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5n]], 0n], 248n],
              72n
            ]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_not_pid"]],
            [sym("ret"), [null]]
          ]
        ],
        [sym("call-void"), "rt_w2p_enter_multicore"],
        [
          sym("let*"),
          [
            [sym("self_act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
            [
              sym("raw_pid"),
              sym("i64"),
              [
                sym("load"),
                sym("i64"),
                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("target_pid_val")], 5n]],
                8n
              ]
            ],
            [sym("dst_node"), sym("i64"), [sym("shr"), sym("raw_pid"), 32n]],
            [sym("dst_local"), sym("i64"), [sym("and"), sym("raw_pid"), 4294967295n]],
            [
              sym("my_node"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("dst_node"), sym("my_node")],
            [
              sym("let"),
              [[sym("target"), sym("i64"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("target"), 0n], [sym("!="), sym("target"), sym("self_act")]],
                [
                  sym("let*"),
                  [
                    [
                      sym("lo"),
                      sym("i64"),
                      [sym("if"), [sym("u<"), sym("self_act"), sym("target")], sym("self_act"), sym("target")]
                    ],
                    [
                      sym("hi"),
                      sym("i64"),
                      [sym("if"), [sym("u<"), sym("self_act"), sym("target")], sym("target"), sym("self_act")]
                    ],
                    [sym("lo_lk"), sym("i64"), [sym("+"), sym("lo"), 64n]],
                    [sym("hi_lk"), sym("i64"), [sym("+"), sym("hi"), 64n]]
                  ],
                  [sym("call-void"), "rt_spin_lock", sym("lo_lk")],
                  [sym("call-void"), "rt_spin_lock", sym("hi_lk")],
                  [
                    sym("let"),
                    [
                      [
                        sym("_r1"),
                        sym("i64"),
                        [sym("call"), "rt_acr_otp_link_remove_locked", sym("self_act"), sym("target")]
                      ],
                      [
                        sym("_r2"),
                        sym("i64"),
                        [sym("call"), "rt_acr_otp_link_remove_locked", sym("target"), sym("self_act")]
                      ]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("hi_lk")],
                    [sym("call-void"), "rt_spin_unlock", sym("lo_lk")]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("target"), 0n],
                [sym("call-void"), "rt_acr_desc_release", sym("target")]
              ]
            ]
          ],
          [sym("ret"), [sym("true")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_trap_exit",
      [[sym("flag_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("self_act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("new_f"), sym("i64"), [sym("if"), [sym("=="), [sym("val->i64"), sym("flag_val")], 7n], 0n, 1n]],
          [sym("mlk"), sym("i64"), [sym("+"), sym("self_act"), 64n]],
          [sym("prev"), sym("i64"), 0n]
        ],
        [sym("call-void"), "rt_spin_lock", sym("mlk")],
        [sym("set!"), sym("prev"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 184n]],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 184n, sym("new_f")],
        [sym("call-void"), "rt_spin_unlock", sym("mlk")],
        [sym("ret"), [sym("if"), [sym("!="), sym("prev"), 0n], [sym("true")], [null]]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_exit_signal",
      [[sym("target_pid_val"), sym("val")], [sym("reason_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [
        sym("let"),
        [[sym("wp"), sym("i64"), [sym("val->i64"), sym("target_pid_val")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wp"), 7n], 5n],
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5n]], 0n], 248n],
              72n
            ]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_not_pid"]],
            [sym("ret"), [null]]
          ]
        ],
        [sym("call-void"), "rt_w2p_enter_multicore"],
        [
          sym("let*"),
          [
            [sym("pid_keep"), sym("val"), sym("target_pid_val")],
            [sym("reason_keep"), sym("val"), sym("reason_val")],
            [
              sym("kill_sym"),
              sym("val"),
              [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_kill"]]
            ],
            [
              sym("norm_sym"),
              sym("val"),
              [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_normal"]]
            ],
            [
              sym("is_kill"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), [sym("val->i64"), sym("reason_keep")], [sym("val->i64"), sym("kill_sym")]],
                1n,
                0n
              ]
            ],
            [
              sym("is_norm"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), [sym("val->i64"), sym("reason_keep")], [sym("val->i64"), sym("norm_sym")]],
                1n,
                0n
              ]
            ],
            [
              sym("raw_pid"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pid_keep")], 5n]], 8n]
            ],
            [sym("dst_node"), sym("i64"), [sym("shr"), sym("raw_pid"), 32n]],
            [sym("dst_local"), sym("i64"), [sym("and"), sym("raw_pid"), 4294967295n]],
            [
              sym("my_node"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
            ]
          ],
          [
            sym("let"),
            [[sym("self_act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]]],
            [sym("if"), [sym("!="), sym("dst_node"), sym("my_node")], [sym("ret"), [sym("true")]]],
            [
              sym("let"),
              [[sym("target"), sym("i64"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]],
              [sym("if"), [sym("=="), sym("target"), 0n], [sym("ret"), [sym("true")]]],
              [
                sym("if"),
                [sym("!="), sym("is_kill"), 0n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("=="), sym("target"), sym("self_act")],
                      [sym(">="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 8n], 0n]
                    ],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_acr_desc_release", sym("target")],
                      [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_killed"]],
                      [sym("ret"), [sym("true")]]
                    ]
                  ],
                  [sym("call-void"), "rt_acr_otp_force_exit", sym("target")],
                  [sym("call-void"), "rt_acr_desc_release", sym("target")],
                  [sym("ret"), [sym("true")]]
                ]
              ],
              [
                sym("let"),
                [[sym("trap"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 184n]]],
                [
                  sym("if"),
                  [sym("=="), sym("trap"), 0n],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("=="), sym("is_norm"), 0n],
                      [
                        sym("progn"),
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("=="), sym("target"), sym("self_act")],
                            [sym(">="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 8n], 0n]
                          ],
                          [
                            sym("progn"),
                            [sym("call-void"), "rt_acr_desc_release", sym("target")],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_killed"]],
                            [sym("ret"), [sym("true")]]
                          ]
                        ],
                        [sym("call-void"), "rt_acr_otp_force_exit", sym("target")]
                      ]
                    ],
                    [sym("call-void"), "rt_acr_desc_release", sym("target")],
                    [sym("ret"), [sym("true")]]
                  ]
                ]
              ],
              [sym("call-void"), "rt_acr_desc_release", sym("target")],
              [
                sym("let*"),
                [
                  [sym("sender_pid"), sym("val"), [sym("call"), "rt_acr_self"]],
                  [
                    sym("exit_sym"),
                    sym("val"),
                    [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_exit"]]
                  ],
                  [sym("tail1"), sym("val"), [sym("call"), "rt_b_cons", sym("reason_keep"), [null]]],
                  [sym("tail2"), sym("val"), [sym("call"), "rt_b_cons", sym("sender_pid"), sym("tail1")]],
                  [sym("msg_val"), sym("val"), [sym("call"), "rt_b_cons", sym("exit_sym"), sym("tail2")]],
                  [sym("enc"), sym("i64"), [sym("call"), "rt_wire_encode", sym("msg_val"), 256n]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("enc"), 0n],
                  [
                    sym("let"),
                    [
                      [sym("dst"), sym("i64"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]],
                      [sym("delivered"), sym("i64"), 0n]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("dst"), 0n],
                      [
                        sym("progn"),
                        [
                          sym("if"),
                          [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("dst")], 184n], 0n],
                          [sym("set!"), sym("delivered"), [sym("call"), "rt_acr_deliver_msg", sym("dst"), sym("enc"), 0n]],
                          [
                            sym("if"),
                            [sym("=="), sym("is_norm"), 0n],
                            [
                              sym("if"),
                              [
                                sym("and"),
                                [sym("=="), sym("dst"), sym("self_act")],
                                [sym(">="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("dst")], 8n], 0n]
                              ],
                              [
                                sym("progn"),
                                [sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                                [sym("set!"), sym("enc"), 0n],
                                [sym("call-void"), "rt_acr_desc_release", sym("dst")],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_killed"]],
                                [sym("ret"), [sym("true")]]
                              ],
                              [sym("call-void"), "rt_acr_otp_force_exit", sym("dst")]
                            ]
                          ]
                        ],
                        [sym("call-void"), "rt_acr_desc_release", sym("dst")]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("and"), [sym("!="), sym("enc"), 0n], [sym("<="), sym("delivered"), 0n]],
                      [sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                    ]
                  ]
                ],
                [sym("ret"), [sym("true")]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_propagate_links",
      [[sym("dying_act"), sym("i64")], [sym("is_err"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("mlk"), sym("i64"), [sym("+"), sym("dying_act"), 64n]], [sym("links"), sym("i64"), 0n]],
        [sym("call-void"), "rt_spin_lock", sym("mlk")],
        [sym("set!"), sym("links"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dying_act")], 176n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("dying_act")], 176n, 0n],
        [sym("call-void"), "rt_spin_unlock", sym("mlk")],
        [sym("if"), [sym("=="), sym("links"), 0n], [sym("ret")]],
        [
          sym("let*"),
          [
            [
              sym("nid"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
            ],
            [
              sym("lid"),
              sym("i64"),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dying_act")], 0n], 4294967295n]
            ],
            [sym("raw_pid"), sym("i64"), [sym("or"), [sym("shl"), sym("nid"), 32n], sym("lid")]],
            [sym("cur"), sym("i64"), sym("links")]
          ],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("let"),
              [
                [sym("peer"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
              ],
              [sym("call-void"), "rt_w2p_mon_free", sym("cur")],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("peer"), 0n], [sym("!="), sym("peer"), sym("dying_act")]],
                [
                  sym("let"),
                  [
                    [sym("plk"), sym("i64"), [sym("+"), sym("peer"), 64n]],
                    [sym("removed"), sym("i64"), 0n],
                    [sym("palive"), sym("i64"), 0n],
                    [sym("ptrap"), sym("i64"), 0n]
                  ],
                  [sym("call-void"), "rt_spin_lock", sym("plk")],
                  [
                    sym("set!"),
                    sym("removed"),
                    [sym("call"), "rt_acr_otp_link_remove_locked", sym("peer"), sym("dying_act")]
                  ],
                  [sym("set!"), sym("palive"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 88n]],
                  [sym("set!"), sym("ptrap"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 184n]],
                  [sym("call-void"), "rt_spin_unlock", sym("plk")],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("removed"), 0n], [sym("!="), sym("palive"), 0n]],
                    [
                      sym("if"),
                      [sym("!="), sym("ptrap"), 0n],
                      [
                        sym("call-void"),
                        "rt_acr_otp_deliver_exit_sym",
                        sym("peer"),
                        sym("raw_pid"),
                        [sym("if"), [sym("=="), sym("is_err"), 0n], 0n, 1n]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("is_err"), 0n],
                        [sym("call-void"), "rt_acr_otp_force_exit", sym("peer")]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("call-void"), "rt_acr_desc_release", sym("peer")],
              [sym("set!"), sym("cur"), sym("nxt")]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Return the exact signature allowlist matching every (routine ...) in xa-acr-links-routines. */
export function xaAcrLinksExpectedSigs(): unknown {
  return [
    ["rt_acr_otp_link_has_locked", ["i64", "i64"], ["i64"]],
    ["rt_acr_otp_link_remove_locked", ["i64", "i64"], ["i64"]],
    ["rt_acr_otp_force_exit", ["i64"], null],
    ["rt_acr_otp_deliver_exit_sym", ["i64", "i64", "i64"], null],
    ["rt_acr_link", ["val"], ["val"]],
    ["rt_acr_unlink", ["val"], ["val"]],
    ["rt_acr_trap_exit", ["val"], ["val"]],
    ["rt_acr_exit_signal", ["val", "val"], ["val"]],
    ["rt_acr_propagate_links", ["i64", "i64"], null]
  ];
}


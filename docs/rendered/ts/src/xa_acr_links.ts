// [Alien pure view (ts) | 32 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)

/** Return static AIR (data ...) forms for supervision exit symbols and error diagnostics. */
export function xaAcrLinksDataForms(): unknown {
  return [
    [sym("data"), "acr_d_sym_exit", "string", "exit"],
    [sym("data"), "acr_d_sym_kill", "string", "kill"],
    [sym("data"), "acr_d_msg_noproc", "string", "link: target process does not exist\n"],
    [sym("data"), "acr_d_msg_killed", "string", "actor exited by signal\n"]
  ];
}

/** Collect the locked link-list operations that manage peer pins and in-flight nodes. */
// local
function xaAcrLinksLinkNodes(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_otp_link_has_locked",
      [[sym("$x7"), sym("act"), sym("peer")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("cur"), [sym("$x6"), sym("act"), 176n]],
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
      [[sym("$x7"), sym("act"), sym("peer")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("cur"), [sym("$x6"), sym("act"), 176n], sym("prev"), 0n],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("let"),
            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]],
            [
              sym("$x11"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], sym("peer")],
              [
                sym("if"),
                [sym("=="), sym("prev"), 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 176n, sym("nxt")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 8n, sym("nxt")]
              ],
              [sym("call-void"), "rt_w2p_mon_free", sym("cur")],
              [sym("call-void"), "rt_acr_desc_release", sym("peer")],
              [sym("ret"), 1n]
            ],
            [sym("$x10"), sym("prev"), sym("cur"), sym("cur"), sym("nxt")]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_otp_link_remove_lid_locked",
      [[sym("$x7"), sym("act"), sym("lid")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("cur"), [sym("$x6"), sym("act"), 176n], sym("prev"), 0n],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("$x8"),
            [
              sym("nxt"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n],
              sym("praw"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n],
              sym("peer"),
              [sym("and"), sym("praw"), -2n]
            ],
            [
              sym("$x11"),
              [
                sym("and"),
                [sym("!="), sym("peer"), 0n],
                [
                  sym("=="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("peer")], 0n], 4294967295n],
                  sym("lid")
                ]
              ],
              [sym("$x12"), [sym("and"), sym("praw"), 1n], [sym("ret"), 2n]],
              [
                sym("if"),
                [sym("=="), sym("prev"), 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 176n, sym("nxt")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 8n, sym("nxt")]
              ],
              [sym("call-void"), "rt_w2p_mon_free", sym("cur")],
              [sym("call-void"), "rt_acr_desc_release", sym("peer")],
              [sym("ret"), 1n]
            ],
            [sym("$x10"), sym("prev"), sym("cur"), sym("cur"), sym("nxt")]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_otp_link_mark_locked",
      [[sym("$x7"), sym("act"), sym("peer")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("cur"), [sym("$x6"), sym("act"), 176n]],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("$x11"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], sym("peer")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, [sym("or"), sym("peer"), 1n]],
            [sym("ret"), 1n]
          ],
          [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_otp_link_unmark_locked",
      [[sym("$x7"), sym("act"), sym("peer")]],
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("cur"),
          [sym("$x6"), sym("act"), 176n],
          sym("prev"),
          0n,
          sym("tag"),
          [sym("or"), sym("peer"), 1n]
        ],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("let"),
            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]],
            [
              sym("$x11"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], sym("tag")],
              [
                sym("if"),
                [sym("=="), sym("prev"), 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 176n, sym("nxt")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 8n, sym("nxt")]
              ],
              [sym("call-void"), "rt_w2p_mon_free", sym("cur")],
              [sym("call-void"), "rt_acr_desc_release", sym("peer")],
              [sym("ret"), 1n]
            ],
            [sym("$x10"), sym("prev"), sym("cur"), sym("cur"), sym("nxt")]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ]
  ];
}

/** Collect helpers to force a local exit or deliver a detached exit message. */
// local
function xaAcrLinksExitDelivery(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_otp_force_exit",
      [[sym("target"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("widx"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 8n]],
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
            sym("$x9"),
            [
              sym("mlk"),
              [sym("+"), sym("target"), 64n],
              sym("w"),
              0n,
              sym("need_wake"),
              0n,
              sym("pushed"),
              0n,
              sym("marked"),
              0n
            ],
            [sym("call-void"), "rt_spin_lock", sym("mlk")],
            [
              sym("$x12"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("target")], 192n, 2n],
                [
                  sym("$x9"),
                  [sym("tc"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 32n]],
                  [
                    sym("$x12"),
                    sym("tc"),
                    [
                      sym("$x9"),
                      [sym("job"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122984n]], 0n]],
                      [
                        sym("$x12"),
                        sym("job"),
                        [
                          sym("$x9"),
                          [sym("child_pid"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("job")], 120n]],
                          [sym("if"), [sym(">"), sym("child_pid"), 1n], [sym("sys-void"), sym("kill"), sym("child_pid"), 9n]]
                        ]
                      ]
                    ]
                  ]
                ],
                [
                  sym("$x10"),
                  sym("marked"),
                  1n,
                  sym("widx"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 8n]
                ],
                [
                  sym("if"),
                  [sym(">="), sym("widx"), 0n],
                  [
                    sym("while"),
                    [sym("=="), 1n, 1n],
                    [sym("set!"), sym("w"), [sym("+"), sym("warr"), [sym("*"), sym("widx"), 192n]]],
                    [sym("call-void"), "rt_spin_lock", sym("w")],
                    [
                      sym("$x9"),
                      [sym("widx2"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 8n]],
                      [
                        sym("if"),
                        [sym("=="), sym("widx2"), sym("widx")],
                        [
                          sym("progn"),
                          [
                            sym("if"),
                            [sym("=="), [sym("$x6"), sym("target"), 16n], 4n],
                            [
                              sym("let-mv"),
                              [[sym("_old_fe"), sym("i64")], [sym("fe_ok"), sym("b1")]],
                              [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("target")], 16n, 4n, 0n],
                              [
                                sym("if"),
                                sym("fe_ok"),
                                [
                                  sym("progn"),
                                  [sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("target")],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("target")], 128n, 0n],
                                  [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("target")],
                                  [sym("$x10"), sym("pushed"), 1n, sym("need_wake"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]]
                                ]
                              ]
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
              sym("$x12"),
              sym("need_wake"),
              [sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("need_wake")],
              [sym("$x12"), sym("pushed"), [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]]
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
      [[sym("$x7"), sym("dst_act"), sym("raw_pid"), sym("kind")]],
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
          [sym("$x4"), sym("p"), 6n, 101n],
          [sym("$x4"), sym("p"), 7n, 120n],
          [sym("$x4"), sym("p"), 8n, 105n],
          [sym("$x4"), sym("p"), 9n, 116n],
          [sym("store"), sym("i8"), sym("p"), 10n, [sym("trunc"), sym("i8"), 5n]],
          [sym("store"), sym("i8"), sym("p"), 11n, [sym("trunc"), sym("i8"), 8n]],
          [sym("store"), sym("i64"), sym("p"), 12n, sym("raw_pid")],
          [sym("store"), sym("i8"), sym("p"), 20n, [sym("trunc"), sym("i8"), 5n]],
          [sym("store"), sym("i8"), sym("p"), 21n, [sym("trunc"), sym("i8"), 4n]],
          [
            sym("$x13"),
            sym("kind"),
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
                [sym("$x4"), sym("p"), 28n, 112n],
                [sym("$x4"), sym("p"), 29n, 114n],
                [sym("$x4"), sym("p"), 30n, 111n],
                [sym("$x4"), sym("p"), 31n, 99n],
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
    ]
  ];
}

/** Collect local link, unlink, liveness and trap-exit entry points. */
// local
function xaAcrLinksLinkApi(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_link",
      [[sym("target_pid_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [
        sym("$x9"),
        [sym("wp"), [sym("val->i64"), sym("target_pid_val")]],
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
          sym("$x8"),
          [
            sym("self_act"),
            [sym("call"), "rt_acr_current_actor"],
            sym("raw_pid"),
            [sym("$x6"), [sym("-"), [sym("val->i64"), sym("target_pid_val")], 5n], 8n],
            sym("dst_node"),
            [sym("shr"), sym("raw_pid"), 32n],
            sym("dst_local"),
            [sym("and"), sym("raw_pid"), 4294967295n],
            sym("my_node"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("dst_node"), sym("my_node")], [sym("=="), sym("dst_node"), 0n]],
            [
              sym("$x9"),
              [sym("target"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]],
              [
                sym("$x11"),
                [sym("=="), sym("target"), sym("self_act")],
                [sym("call-void"), "rt_acr_desc_release", sym("target")],
                [sym("ret"), [sym("true")]]
              ],
              [
                sym("$x12"),
                sym("target"),
                [
                  sym("$x9"),
                  [sym("n1"), [sym("call"), "rt_w2p_mon_alloc"], sym("n2"), [sym("call"), "rt_w2p_mon_alloc"]],
                  [
                    sym("$x11"),
                    [sym("or"), [sym("=="), sym("n1"), 0n], [sym("=="), sym("n2"), 0n]],
                    [sym("$x12"), sym("n1"), [sym("call-void"), "rt_w2p_mon_free", sym("n1")]],
                    [sym("$x12"), sym("n2"), [sym("call-void"), "rt_w2p_mon_free", sym("n2")]],
                    [sym("call-void"), "rt_acr_desc_release", sym("target")],
                    [sym("call-void"), "rt_gc_oom"],
                    [sym("ret"), [null]]
                  ],
                  [
                    sym("$x8"),
                    [
                      sym("lo"),
                      [sym("if"), [sym("u<"), sym("self_act"), sym("target")], sym("self_act"), sym("target")],
                      sym("hi"),
                      [sym("if"), [sym("u<"), sym("self_act"), sym("target")], sym("target"), sym("self_act")],
                      sym("lo_lk"),
                      [sym("+"), sym("lo"), 64n],
                      sym("hi_lk"),
                      [sym("+"), sym("hi"), 64n],
                      sym("linked"),
                      0n
                    ],
                    [sym("call-void"), "rt_spin_lock", sym("lo_lk")],
                    [sym("call-void"), "rt_spin_lock", sym("hi_lk")],
                    [
                      sym("$x12"),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88n],
                      [
                        sym("progn"),
                        [sym("set!"), sym("linked"), 1n],
                        [
                          sym("$x13"),
                          [sym("call"), "rt_acr_otp_link_has_locked", sym("self_act"), sym("target")],
                          [
                            sym("progn"),
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 208n, 1n],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("target")], 208n, 1n],
                            [
                              sym("$x3"),
                              [sym("i64->ptr"), sym("n1")],
                              0n,
                              sym("target"),
                              8n,
                              [sym("$x6"), sym("self_act"), 176n]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 176n, sym("n1")],
                            [
                              sym("$x3"),
                              [sym("i64->ptr"), sym("n2")],
                              0n,
                              sym("self_act"),
                              8n,
                              [sym("$x6"), sym("target"), 176n]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("target")], 176n, sym("n2")],
                            [sym("$x10"), sym("n1"), 0n, sym("n2"), 0n]
                          ]
                        ]
                      ]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("hi_lk")],
                    [sym("call-void"), "rt_spin_unlock", sym("lo_lk")],
                    [sym("$x12"), sym("n1"), [sym("call-void"), "rt_w2p_mon_free", sym("n1")]],
                    [sym("$x12"), sym("n2"), [sym("call-void"), "rt_w2p_mon_free", sym("n2")]],
                    [sym("call-void"), "rt_acr_desc_release", sym("target")],
                    [sym("$x12"), sym("linked"), [sym("ret"), [sym("true")]]]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("$x12"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 184n],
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
        sym("$x9"),
        [sym("wp"), [sym("val->i64"), sym("target_pid_val")]],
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
          sym("$x8"),
          [
            sym("self_act"),
            [sym("call"), "rt_acr_current_actor"],
            sym("raw_pid"),
            [sym("$x6"), [sym("-"), [sym("val->i64"), sym("target_pid_val")], 5n], 8n],
            sym("dst_node"),
            [sym("shr"), sym("raw_pid"), 32n],
            sym("dst_local"),
            [sym("and"), sym("raw_pid"), 4294967295n],
            sym("my_node"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("dst_node"), sym("my_node")], [sym("=="), sym("dst_node"), 0n]],
            [
              sym("$x9"),
              [sym("target"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("target"), 0n], [sym("!="), sym("target"), sym("self_act")]],
                [
                  sym("$x8"),
                  [
                    sym("lo"),
                    [sym("if"), [sym("u<"), sym("self_act"), sym("target")], sym("self_act"), sym("target")],
                    sym("hi"),
                    [sym("if"), [sym("u<"), sym("self_act"), sym("target")], sym("target"), sym("self_act")],
                    sym("lo_lk"),
                    [sym("+"), sym("lo"), 64n],
                    sym("hi_lk"),
                    [sym("+"), sym("hi"), 64n]
                  ],
                  [sym("call-void"), "rt_spin_lock", sym("lo_lk")],
                  [sym("call-void"), "rt_spin_lock", sym("hi_lk")],
                  [
                    sym("$x9"),
                    [
                      sym("_r1"),
                      [sym("call"), "rt_acr_otp_link_remove_locked", sym("self_act"), sym("target")],
                      sym("_r2"),
                      [sym("call"), "rt_acr_otp_link_remove_locked", sym("target"), sym("self_act")]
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
              ],
              [
                sym("if"),
                [sym("!="), sym("target"), sym("self_act")],
                [
                  sym("$x9"),
                  [sym("mlk"), [sym("+"), sym("self_act"), 64n], sym("st"), 0n],
                  [
                    sym("while"),
                    [sym("=="), 1n, 1n],
                    [sym("call-void"), "rt_spin_lock", sym("mlk")],
                    [
                      sym("set!"),
                      sym("st"),
                      [sym("call"), "rt_acr_otp_link_remove_lid_locked", sym("self_act"), sym("dst_local")]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                    [sym("if"), [sym("!="), sym("st"), 2n], [sym("break")]],
                    [sym("sys-void"), sym("sched_yield")]
                  ]
                ]
              ]
            ]
          ],
          [sym("ret"), [sym("true")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_pid_alive",
      [[sym("target_pid_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [
        sym("$x9"),
        [sym("wp"), [sym("val->i64"), sym("target_pid_val")]],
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
        [
          sym("$x8"),
          [
            sym("raw_pid"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5n]], 8n],
            sym("dst_node"),
            [sym("shr"), sym("raw_pid"), 32n],
            sym("dst_local"),
            [sym("and"), sym("raw_pid"), 4294967295n],
            sym("my_node"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("dst_node"), sym("my_node")], [sym("!="), sym("dst_node"), 0n]],
            [sym("ret"), [sym("true")]]
          ],
          [
            sym("$x9"),
            [sym("lf"), [sym("call"), "rt_acr_tbl_alive_lf", sym("dst_local")]],
            [sym("$x14"), [sym(">="), sym("lf"), 0n], [sym("$x12"), sym("lf"), [sym("true")], [null]]]
          ],
          [
            sym("$x9"),
            [sym("target"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]],
            [sym("$x13"), sym("target"), [sym("ret"), [null]]],
            [
              sym("$x9"),
              [sym("live"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88n]],
              [sym("call-void"), "rt_acr_desc_release", sym("target")],
              [sym("ret"), [sym("if"), [sym("!="), sym("live"), 0n], [sym("true")], [null]]]
            ]
          ]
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
        sym("$x8"),
        [
          sym("self_act"),
          [sym("call"), "rt_acr_current_actor"],
          sym("new_f"),
          [sym("if"), [sym("=="), [sym("val->i64"), sym("flag_val")], 7n], 0n, 1n],
          sym("mlk"),
          [sym("+"), sym("self_act"), 64n],
          sym("prev"),
          0n
        ],
        [sym("call-void"), "rt_spin_lock", sym("mlk")],
        [sym("set!"), sym("prev"), [sym("$x6"), sym("self_act"), 184n]],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 184n, sym("new_f")],
        [sym("call-void"), "rt_spin_unlock", sym("mlk")],
        [sym("ret"), [sym("if"), [sym("!="), sym("prev"), 0n], [sym("true")], [null]]]
      ]
    ]
  ];
}

/** Collect the explicit exit-signal entry point and the reaper propagation hook. */
// local
function xaAcrLinksExitPropagation(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_exit_signal",
      [[sym("target_pid_val"), sym("val")], [sym("reason_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [
        sym("$x9"),
        [sym("wp"), [sym("val->i64"), sym("target_pid_val")]],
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
              sym("$x2"),
              sym("is_kill"),
              [
                sym("if"),
                [sym("=="), [sym("val->i64"), sym("reason_keep")], [sym("val->i64"), sym("kill_sym")]],
                1n,
                0n
              ],
              sym("is_norm"),
              [
                sym("if"),
                [sym("=="), [sym("val->i64"), sym("reason_keep")], [sym("val->i64"), sym("norm_sym")]],
                1n,
                0n
              ],
              sym("raw_pid"),
              [sym("$x6"), [sym("-"), [sym("val->i64"), sym("pid_keep")], 5n], 8n],
              sym("dst_node"),
              [sym("shr"), sym("raw_pid"), 32n],
              sym("dst_local"),
              [sym("and"), sym("raw_pid"), 4294967295n],
              sym("my_node"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
            ]
          ],
          [
            sym("$x9"),
            [sym("self_act"), [sym("call"), "rt_acr_current_actor"]],
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("dst_node"), sym("my_node")], [sym("!="), sym("dst_node"), 0n]],
              [sym("ret"), [sym("true")]]
            ],
            [
              sym("$x9"),
              [sym("target"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]],
              [sym("$x13"), sym("target"), [sym("ret"), [sym("true")]]],
              [
                sym("$x12"),
                sym("is_kill"),
                [
                  sym("progn"),
                  [
                    sym("$x11"),
                    [
                      sym("and"),
                      [sym("=="), sym("target"), sym("self_act")],
                      [sym(">="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 8n], 0n]
                    ],
                    [sym("call-void"), "rt_acr_desc_release", sym("target")],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_killed"]],
                    [sym("ret"), [sym("true")]]
                  ],
                  [sym("call-void"), "rt_acr_otp_force_exit", sym("target")],
                  [sym("call-void"), "rt_acr_desc_release", sym("target")],
                  [sym("ret"), [sym("true")]]
                ]
              ],
              [
                sym("$x9"),
                [sym("trap"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 184n]],
                [
                  sym("$x13"),
                  sym("trap"),
                  [
                    sym("progn"),
                    [
                      sym("$x13"),
                      sym("is_norm"),
                      [
                        sym("progn"),
                        [
                          sym("$x11"),
                          [
                            sym("and"),
                            [sym("=="), sym("target"), sym("self_act")],
                            [sym(">="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 8n], 0n]
                          ],
                          [sym("call-void"), "rt_acr_desc_release", sym("target")],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_killed"]],
                          [sym("ret"), [sym("true")]]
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
                  sym("$x12"),
                  sym("enc"),
                  [
                    sym("$x9"),
                    [sym("dst"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")], sym("delivered"), 0n],
                    [
                      sym("$x12"),
                      sym("dst"),
                      [
                        sym("progn"),
                        [
                          sym("$x12"),
                          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("dst")], 184n],
                          [sym("set!"), sym("delivered"), [sym("call"), "rt_acr_deliver_msg", sym("dst"), sym("enc"), 0n]],
                          [
                            sym("$x13"),
                            sym("is_norm"),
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
      [[sym("$x7"), sym("dying_act"), sym("is_err")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("mlk"), [sym("+"), sym("dying_act"), 64n], sym("links"), 0n],
        [sym("call-void"), "rt_spin_lock", sym("mlk")],
        [sym("set!"), sym("links"), [sym("$x6"), sym("dying_act"), 176n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("dying_act")], 176n, 0n],
        [sym("call-void"), "rt_spin_unlock", sym("mlk")],
        [sym("$x13"), sym("links"), [sym("ret")]],
        [
          sym("$x8"),
          [
            sym("nid"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n],
            sym("lid"),
            [sym("and"), [sym("$x6"), sym("dying_act"), 0n], 4294967295n],
            sym("raw_pid"),
            [sym("or"), [sym("shl"), sym("nid"), 32n], sym("lid")],
            sym("cur"),
            sym("links")
          ],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("$x9"),
              [
                sym("peer"),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], -2n],
                sym("nxt"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]
              ],
              [sym("call-void"), "rt_w2p_mon_free", sym("cur")],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("peer"), 0n], [sym("!="), sym("peer"), sym("dying_act")]],
                [
                  sym("$x9"),
                  [sym("plk"), [sym("+"), sym("peer"), 64n], sym("marked"), 0n, sym("palive"), 0n, sym("ptrap"), 0n],
                  [sym("call-void"), "rt_spin_lock", sym("plk")],
                  [
                    sym("$x10"),
                    sym("marked"),
                    [sym("call"), "rt_acr_otp_link_mark_locked", sym("peer"), sym("dying_act")],
                    sym("palive"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 88n],
                    sym("ptrap"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 184n]
                  ],
                  [sym("call-void"), "rt_spin_unlock", sym("plk")],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("marked"), 0n], [sym("!="), sym("palive"), 0n]],
                    [
                      sym("$x12"),
                      sym("ptrap"),
                      [
                        sym("call-void"),
                        "rt_acr_otp_deliver_exit_sym",
                        sym("peer"),
                        sym("raw_pid"),
                        [sym("if"), [sym("=="), sym("is_err"), 0n], 0n, 1n]
                      ],
                      [sym("$x12"), sym("is_err"), [sym("call-void"), "rt_acr_otp_force_exit", sym("peer")]]
                    ]
                  ],
                  [
                    sym("$x12"),
                    sym("marked"),
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_spin_lock", sym("plk")],
                      [
                        sym("$x9"),
                        [sym("_r"), [sym("call"), "rt_acr_otp_link_unmark_locked", sym("peer"), sym("dying_act")]],
                        [sym("call-void"), "rt_spin_unlock", sym("plk")]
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

/** Collect connection lifecycle and outgoing remote-monitor bookkeeping routines. */
// local
function xaAcrLinksRemoteMonitorNodes(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_conn_alloc",
      null,
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("lk"),
          [sym("sym-addr"), "acr_conn_fl_lock"],
          sym("fl"),
          [sym("sym-addr"), "acr_conn_fl_head"],
          sym("n"),
          0n
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [sym("set!"), sym("n"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0n]],
        [
          sym("if"),
          [sym("!="), sym("n"), 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("fl")],
            0n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("n")], 0n]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("lk")],
        [sym("$x15"), [sym("=="), sym("n"), 0n], sym("n"), [sym("call"), "rt_perm_alloc_try", 48n]],
        [
          sym("$x12"),
          sym("n"),
          [
            sym("let"),
            [[sym("np"), sym("ptr"), [sym("i64->ptr"), sym("n")]]],
            [sym("store"), sym("i64"), sym("np"), 0n, 0n],
            [sym("store-rel"), sym("i64"), sym("np"), 8n, -1n],
            [sym("store-rel"), sym("i64"), sym("np"), 16n, 1n],
            [sym("$x3"), sym("np"), 24n, -1n, 32n, 0n, 40n, 0n]
          ]
        ],
        [sym("ret"), sym("n")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_conn_release",
      [[sym("conn"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("$x13"), sym("conn"), [sym("ret")]],
      [
        sym("$x9"),
        [sym("prev"), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("conn")], 16n, -1n]],
        [
          sym("if"),
          [sym("=="), sym("prev"), 1n],
          [
            sym("$x9"),
            [sym("lk"), [sym("sym-addr"), "acr_conn_fl_lock"], sym("fl"), [sym("sym-addr"), "acr_conn_fl_head"]],
            [sym("call-void"), "rt_spin_lock", sym("lk")],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("conn")],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0n, sym("conn")],
            [sym("call-void"), "rt_spin_unlock", sym("lk")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_conn_close",
      [[sym("conn"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("$x13"), sym("conn"), [sym("ret")]],
      [
        sym("$x9"),
        [sym("old_fd"), -1n],
        [sym("call-void"), "rt_spin_lock", sym("conn")],
        [sym("set!"), sym("old_fd"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("conn")], 8n]],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("conn")], 8n, -1n],
        [sym("call-void"), "rt_spin_unlock", sym("conn")],
        [sym("if"), [sym(">="), sym("old_fd"), 0n], [sym("sys-void"), sym("close"), sym("old_fd")]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_rmon_alloc",
      null,
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("lk"),
          [sym("sym-addr"), "acr_rmon_fl_lock"],
          sym("fl"),
          [sym("sym-addr"), "acr_rmon_fl_head"],
          sym("n"),
          0n
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [sym("set!"), sym("n"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0n]],
        [
          sym("if"),
          [sym("!="), sym("n"), 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("fl")],
            0n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("n")], 0n]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("lk")],
        [
          sym("if"),
          [sym("=="), sym("n"), 0n],
          [sym("set!"), sym("n"), [sym("call"), "rt_perm_alloc_try", 64n]]
        ],
        [sym("ret"), sym("n")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_rmon_free",
      [[sym("n"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret")]],
      [
        sym("$x9"),
        [sym("lk"), [sym("sym-addr"), "acr_rmon_fl_lock"], sym("fl"), [sym("sym-addr"), "acr_rmon_fl_head"]],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("n")],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0n, sym("n")],
        [sym("call-void"), "rt_spin_unlock", sym("lk")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_rmon_add",
      [
        [
          sym("$x7"),
          sym("ref"),
          sym("watcher_node"),
          sym("watcher_lid"),
          sym("remote_pid"),
          sym("target_node"),
          sym("conn_gen")
        ]
      ],
      sym("i64"),
      [
        sym("$x9"),
        [sym("n"), [sym("call"), "rt_acr_rmon_alloc"]],
        [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), 0n]],
        [
          sym("$x9"),
          [sym("lk"), [sym("sym-addr"), "acr_rmon_lock"], sym("hd"), [sym("sym-addr"), "acr_rmon_head"]],
          [
            sym("$x3"),
            [sym("i64->ptr"), sym("n")],
            8n,
            sym("ref"),
            16n,
            sym("watcher_lid"),
            24n,
            sym("remote_pid"),
            32n,
            sym("target_node"),
            40n,
            sym("conn_gen"),
            48n,
            sym("watcher_node"),
            56n,
            0n
          ],
          [sym("call-void"), "rt_spin_lock", sym("lk")],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("n")],
            0n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n]
          ],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n, sym("n")],
          [sym("call-void"), "rt_spin_unlock", sym("lk")],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_rmon_take_node",
      [[sym("$x7"), sym("ref"), sym("req_owner")]],
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("lk"),
          [sym("sym-addr"), "acr_rmon_lock"],
          sym("hd"),
          [sym("sym-addr"), "acr_rmon_head"],
          sym("node"),
          0n
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("$x9"),
          [sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n], sym("prev"), 0n],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("let"),
              [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
              [
                sym("$x11"),
                [
                  sym("and"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n], sym("ref")],
                  [
                    sym("or"),
                    [sym("=="), sym("req_owner"), 0n],
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], sym("req_owner")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("prev"), 0n],
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n, sym("nxt")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n, sym("nxt")]
                ],
                [sym("set!"), sym("node"), sym("cur")],
                [sym("break")]
              ],
              [sym("$x10"), sym("prev"), sym("cur"), sym("cur"), sym("nxt")]
            ]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("lk")],
        [sym("ret"), sym("node")]
      ]
    ]
  ];
}

/** Collect the encoding and authenticated delivery routines for remote DOWN messages. */
// local
function xaAcrLinksRemoteMonitorDelivery(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_deliver_rmon_down",
      [[sym("$x7"), sym("dst_act"), sym("ref"), sym("remote_pid"), sym("reason_code")]],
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
            [sym("plen"), sym("i64"), 44n]
          ],
          [sym("store"), sym("i8"), sym("p"), 0n, [sym("trunc"), sym("i8"), 5n]],
          [sym("store"), sym("i8"), sym("p"), 1n, [sym("trunc"), sym("i8"), 4n]],
          [sym("store"), sym("i32"), sym("p"), 2n, [sym("trunc"), sym("i32"), 5n]],
          [sym("$x4"), sym("p"), 6n, 58n],
          [sym("$x4"), sym("p"), 7n, 100n],
          [sym("$x4"), sym("p"), 8n, 111n],
          [sym("$x4"), sym("p"), 9n, 119n],
          [sym("$x4"), sym("p"), 10n, 110n],
          [sym("$x4"), sym("p"), 11n, 5n],
          [sym("$x4"), sym("p"), 12n, 1n],
          [sym("store"), sym("i64"), sym("p"), 13n, sym("ref")],
          [sym("$x4"), sym("p"), 21n, 5n],
          [sym("$x4"), sym("p"), 22n, 8n],
          [sym("store"), sym("i64"), sym("p"), 23n, sym("remote_pid")],
          [sym("$x4"), sym("p"), 31n, 5n],
          [sym("$x4"), sym("p"), 32n, 4n],
          [
            sym("$x13"),
            sym("reason_code"),
            [
              sym("progn"),
              [sym("store"), sym("i32"), sym("p"), 33n, [sym("trunc"), sym("i32"), 6n]],
              [sym("$x4"), sym("p"), 37n, 110n],
              [sym("$x4"), sym("p"), 38n, 111n],
              [sym("$x4"), sym("p"), 39n, 114n],
              [sym("$x4"), sym("p"), 40n, 109n],
              [sym("$x4"), sym("p"), 41n, 97n],
              [sym("$x4"), sym("p"), 42n, 108n],
              [sym("$x4"), sym("p"), 43n, 0n],
              [sym("set!"), sym("plen"), 44n]
            ],
            [
              sym("if"),
              [sym("=="), sym("reason_code"), 1n],
              [
                sym("progn"),
                [sym("store"), sym("i32"), sym("p"), 33n, [sym("trunc"), sym("i32"), 5n]],
                [sym("$x4"), sym("p"), 37n, 101n],
                [sym("$x4"), sym("p"), 38n, 114n],
                [sym("$x4"), sym("p"), 39n, 114n],
                [sym("$x4"), sym("p"), 40n, 111n],
                [sym("$x4"), sym("p"), 41n, 114n],
                [sym("$x4"), sym("p"), 42n, 0n],
                [sym("set!"), sym("plen"), 43n]
              ],
              [
                sym("if"),
                [sym("=="), sym("reason_code"), 2n],
                [
                  sym("progn"),
                  [sym("store"), sym("i32"), sym("p"), 33n, [sym("trunc"), sym("i32"), 6n]],
                  [sym("$x4"), sym("p"), 37n, 110n],
                  [sym("$x4"), sym("p"), 38n, 111n],
                  [sym("$x4"), sym("p"), 39n, 112n],
                  [sym("$x4"), sym("p"), 40n, 114n],
                  [sym("$x4"), sym("p"), 41n, 111n],
                  [sym("$x4"), sym("p"), 42n, 99n],
                  [sym("$x4"), sym("p"), 43n, 0n],
                  [sym("set!"), sym("plen"), 44n]
                ],
                [
                  sym("progn"),
                  [sym("store"), sym("i32"), sym("p"), 33n, [sym("trunc"), sym("i32"), 13n]],
                  [sym("$x4"), sym("p"), 37n, 58n],
                  [sym("$x4"), sym("p"), 38n, 110n],
                  [sym("$x4"), sym("p"), 39n, 111n],
                  [sym("$x4"), sym("p"), 40n, 99n],
                  [sym("$x4"), sym("p"), 41n, 111n],
                  [sym("$x4"), sym("p"), 42n, 110n],
                  [sym("$x4"), sym("p"), 43n, 110n],
                  [sym("$x4"), sym("p"), 44n, 101n],
                  [sym("$x4"), sym("p"), 45n, 99n],
                  [sym("$x4"), sym("p"), 46n, 116n],
                  [sym("$x4"), sym("p"), 47n, 105n],
                  [sym("$x4"), sym("p"), 48n, 111n],
                  [sym("$x4"), sym("p"), 49n, 110n],
                  [sym("$x4"), sym("p"), 50n, 0n],
                  [sym("set!"), sym("plen"), 51n]
                ]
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
      "rt_acr_rmon_handle_down",
      [[sym("$x7"), sym("peer_node"), sym("conn_gen"), sym("ref"), sym("remote_pid"), sym("reason_code")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("or"),
          [sym("<"), sym("reason_code"), 0n],
          [sym(">"), sym("reason_code"), 3n],
          [sym("!="), [sym("shr"), sym("remote_pid"), 32n], sym("peer_node")]
        ],
        [sym("ret")]
      ],
      [
        sym("$x9"),
        [
          sym("lk"),
          [sym("sym-addr"), "acr_rmon_lock"],
          sym("hd"),
          [sym("sym-addr"), "acr_rmon_head"],
          sym("wl"),
          0n,
          sym("node"),
          0n
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("$x9"),
          [sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n], sym("prev"), 0n],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("let"),
              [
                [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]
              ],
              [
                sym("$x11"),
                [
                  sym("and"),
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 8n], sym("ref")],
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 24n], sym("remote_pid")],
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 32n], sym("peer_node")],
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 40n], sym("conn_gen")]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("prev"), 0n],
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n, sym("nxt")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n, sym("nxt")]
                ],
                [sym("$x10"), sym("wl"), [sym("load"), sym("i64"), sym("cp"), 16n], sym("node"), sym("cur")],
                [sym("break")]
              ],
              [sym("$x10"), sym("prev"), sym("cur"), sym("cur"), sym("nxt")]
            ]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("lk")],
        [
          sym("$x12"),
          sym("node"),
          [
            sym("progn"),
            [sym("call-void"), "rt_acr_rmon_free", sym("node")],
            [
              sym("$x9"),
              [sym("wact"), [sym("call"), "rt_acr_tbl_lookup", sym("wl")]],
              [
                sym("$x11"),
                [sym("!="), sym("wact"), 0n],
                [
                  sym("call-void"),
                  "rt_acr_deliver_rmon_down",
                  sym("wact"),
                  sym("ref"),
                  sym("remote_pid"),
                  sym("reason_code")
                ],
                [sym("call-void"), "rt_acr_desc_release", sym("wact")]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Collect generation-scoped remote-monitor cleanup and incoming watcher allocation. */
// local
function xaAcrLinksRemoteMonitorCleanup(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_rmon_flush_node_gen",
      [[sym("$x7"), sym("peer_node"), sym("conn_gen")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x13"),
        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rmon_head"]], 0n],
        [sym("ret")]
      ],
      [
        sym("$x9"),
        [
          sym("lk"),
          [sym("sym-addr"), "acr_rmon_lock"],
          sym("hd"),
          [sym("sym-addr"), "acr_rmon_head"],
          sym("detached"),
          0n
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("$x9"),
          [sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n], sym("prev"), 0n],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("let"),
              [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n], sym("peer_node")],
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 40n], sym("conn_gen")]
                ],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("=="), sym("prev"), 0n],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n, sym("nxt")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n, sym("nxt")]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, sym("detached")],
                  [sym("set!"), sym("detached"), sym("cur")]
                ],
                [sym("set!"), sym("prev"), sym("cur")]
              ],
              [sym("set!"), sym("cur"), sym("nxt")]
            ]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("lk")],
        [
          sym("$x9"),
          [sym("c"), sym("detached")],
          [
            sym("while"),
            [sym("!="), sym("c"), 0n],
            [
              sym("$x9"),
              [
                sym("nxt"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 0n],
                sym("ref"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 8n],
                sym("wl"),
                [sym("$x6"), sym("c"), 16n],
                sym("rp"),
                [sym("$x6"), sym("c"), 24n]
              ],
              [sym("call-void"), "rt_acr_rmon_free", sym("c")],
              [
                sym("$x9"),
                [sym("wact"), [sym("call"), "rt_acr_tbl_lookup", sym("wl")]],
                [
                  sym("$x11"),
                  [sym("!="), sym("wact"), 0n],
                  [sym("call-void"), "rt_acr_deliver_rmon_down", sym("wact"), sym("ref"), sym("rp"), 3n],
                  [sym("call-void"), "rt_acr_desc_release", sym("wact")]
                ]
              ],
              [sym("set!"), sym("c"), sym("nxt")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_rmon_purge_watcher",
      [[sym("watcher_lid"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [
          sym("lk"),
          [sym("sym-addr"), "acr_rmon_lock"],
          sym("hd"),
          [sym("sym-addr"), "acr_rmon_head"],
          sym("detached"),
          0n
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("$x9"),
          [sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n], sym("prev"), 0n],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("let"),
              [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], sym("watcher_lid")],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("=="), sym("prev"), 0n],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n, sym("nxt")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n, sym("nxt")]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, sym("detached")],
                  [sym("set!"), sym("detached"), sym("cur")]
                ],
                [sym("set!"), sym("prev"), sym("cur")]
              ],
              [sym("set!"), sym("cur"), sym("nxt")]
            ]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("lk")],
        [
          sym("$x9"),
          [sym("c"), sym("detached")],
          [
            sym("while"),
            [sym("!="), sym("c"), 0n],
            [
              sym("let*"),
              [
                [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("c")]],
                [
                  sym("$x2"),
                  sym("nxt"),
                  [sym("load"), sym("i64"), sym("cp"), 0n],
                  sym("ref"),
                  [sym("load"), sym("i64"), sym("cp"), 8n],
                  sym("rp"),
                  [sym("load"), sym("i64"), sym("cp"), 24n],
                  sym("tn"),
                  [sym("load"), sym("i64"), sym("cp"), 32n],
                  sym("cgen"),
                  [sym("load"), sym("i64"), sym("cp"), 40n],
                  sym("wn"),
                  [sym("load"), sym("i64"), sym("cp"), 48n]
                ]
              ],
              [sym("call-void"), "rt_acr_rmon_free", sym("c")],
              [
                sym("call-void"),
                "rt_acr_node_send_demon_async",
                sym("rp"),
                sym("tn"),
                sym("wn"),
                sym("watcher_lid"),
                sym("ref"),
                sym("cgen")
              ],
              [sym("set!"), sym("c"), sym("nxt")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_rwatch_alloc",
      null,
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("lk"),
          [sym("sym-addr"), "acr_rwatch_fl_lock"],
          sym("fl"),
          [sym("sym-addr"), "acr_rwatch_fl_head"],
          sym("n"),
          0n
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [sym("set!"), sym("n"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0n]],
        [
          sym("if"),
          [sym("!="), sym("n"), 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("fl")],
            0n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("n")], 0n]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("lk")],
        [
          sym("if"),
          [sym("=="), sym("n"), 0n],
          [sym("set!"), sym("n"), [sym("call"), "rt_perm_alloc_try", 64n]]
        ],
        [sym("ret"), sym("n")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_rwatch_free",
      [[sym("n"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret")]],
      [
        sym("$x9"),
        [
          sym("lk"),
          [sym("sym-addr"), "acr_rwatch_fl_lock"],
          sym("fl"),
          [sym("sym-addr"), "acr_rwatch_fl_head"]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("n")],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0n, sym("n")],
        [sym("call-void"), "rt_spin_unlock", sym("lk")]
      ]
    ]
  ];
}

/** Collect the operations that attach, remove and purge incoming watchers. */
// local
function xaAcrLinksRemoteWatcherRegistry(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_rwatch_attach",
      [
        [
          sym("$x7"),
          sym("target_lid"),
          sym("remote_pid"),
          sym("watcher_node"),
          sym("watcher_lid"),
          sym("ref"),
          sym("conn")
        ]
      ],
      sym("i64"),
      [sym("$x13"), sym("conn"), [sym("ret"), -1n]],
      [
        sym("$x9"),
        [sym("target"), [sym("call"), "rt_acr_tbl_lookup", sym("target_lid")]],
        [sym("$x13"), sym("target"), [sym("ret"), 0n]],
        [
          sym("$x9"),
          [sym("rn"), [sym("call"), "rt_acr_rwatch_alloc"]],
          [
            sym("$x13"),
            sym("rn"),
            [sym("progn"), [sym("call-void"), "rt_acr_desc_release", sym("target")], [sym("ret"), -1n]]
          ],
          [
            sym("$x9"),
            [sym("mlk"), [sym("+"), sym("target"), 64n], sym("status"), 0n],
            [
              sym("$x3"),
              [sym("i64->ptr"), sym("rn")],
              8n,
              sym("target_lid"),
              16n,
              sym("remote_pid"),
              24n,
              sym("watcher_node"),
              32n,
              sym("watcher_lid"),
              40n,
              sym("ref"),
              48n,
              sym("conn"),
              56n,
              0n
            ],
            [sym("call-void"), "rt_spin_lock", sym("mlk")],
            [
              sym("$x12"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88n],
              [
                sym("$x9"),
                [
                  sym("rlk"),
                  [sym("sym-addr"), "acr_rwatch_lock"],
                  sym("rhd"),
                  [sym("sym-addr"), "acr_rwatch_head"],
                  sym("dup"),
                  0n
                ],
                [sym("call-void"), "rt_spin_lock", sym("rlk")],
                [
                  sym("$x9"),
                  [sym("cur"), [sym("$x6"), sym("rhd"), 0n]],
                  [
                    sym("while"),
                    [sym("!="), sym("cur"), 0n],
                    [
                      sym("let"),
                      [[sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                      [
                        sym("$x11"),
                        [
                          sym("and"),
                          [sym("=="), [sym("load"), sym("i64"), sym("cp"), 24n], sym("watcher_node")],
                          [sym("=="), [sym("load"), sym("i64"), sym("cp"), 32n], sym("watcher_lid")],
                          [sym("=="), [sym("load"), sym("i64"), sym("cp"), 40n], sym("ref")]
                        ],
                        [sym("set!"), sym("dup"), 1n],
                        [sym("break")]
                      ]
                    ],
                    [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]
                  ]
                ],
                [
                  sym("$x12"),
                  sym("dup"),
                  [sym("set!"), sym("status"), 2n],
                  [
                    sym("$x9"),
                    [
                      sym("gcnt"),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]], 0n],
                      sym("ccnt"),
                      [sym("$x6"), sym("conn"), 32n]
                    ],
                    [
                      sym("if"),
                      [sym("or"), [sym(">="), sym("ccnt"), 4096n], [sym(">="), sym("gcnt"), 16384n]],
                      [sym("set!"), sym("status"), -1n],
                      [
                        sym("progn"),
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("conn")], 16n, 1n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("conn")], 32n, [sym("+"), sym("ccnt"), 1n]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rn")], 0n, [sym("$x6"), sym("rhd"), 0n]],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0n, sym("rn")],
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]], 0n, 1n],
                        [sym("set!"), sym("status"), 1n]
                      ]
                    ]
                  ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("rlk")]
              ]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("mlk")],
            [sym("call-void"), "rt_acr_desc_release", sym("target")],
            [sym("if"), [sym("!="), sym("status"), 1n], [sym("call-void"), "rt_acr_rwatch_free", sym("rn")]],
            [sym("ret"), sym("status")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_rwatch_remove",
      [[sym("$x7"), sym("conn"), sym("target_lid"), sym("watcher_node"), sym("watcher_lid"), sym("ref")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("or"),
          [sym("=="), sym("conn"), 0n],
          [
            sym("=="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]], 0n],
            0n
          ]
        ],
        [sym("ret")]
      ],
      [
        sym("$x9"),
        [
          sym("rlk"),
          [sym("sym-addr"), "acr_rwatch_lock"],
          sym("rhd"),
          [sym("sym-addr"), "acr_rwatch_head"],
          sym("found"),
          0n
        ],
        [sym("call-void"), "rt_spin_lock", sym("rlk")],
        [
          sym("$x9"),
          [sym("cur"), [sym("$x6"), sym("rhd"), 0n], sym("prev"), 0n],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("let"),
              [
                [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]
              ],
              [
                sym("$x11"),
                [
                  sym("and"),
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 48n], sym("conn")],
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 8n], sym("target_lid")],
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 24n], sym("watcher_node")],
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 32n], sym("watcher_lid")],
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 40n], sym("ref")]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("prev"), 0n],
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0n, sym("nxt")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n, sym("nxt")]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("conn")],
                  32n,
                  [sym("-"), [sym("$x6"), sym("conn"), 32n], 1n]
                ],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]], 0n, -1n],
                [sym("set!"), sym("found"), sym("cur")],
                [sym("break")]
              ],
              [sym("$x10"), sym("prev"), sym("cur"), sym("cur"), sym("nxt")]
            ]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("rlk")],
        [
          sym("$x12"),
          sym("found"),
          [
            sym("progn"),
            [sym("call-void"), "rt_acr_rwatch_free", sym("found")],
            [sym("call-void"), "rt_acr_conn_release", sym("conn")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_rwatch_purge_conn",
      [[sym("conn"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("or"),
          [sym("=="), sym("conn"), 0n],
          [
            sym("=="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]], 0n],
            0n
          ]
        ],
        [sym("ret")]
      ],
      [
        sym("$x9"),
        [
          sym("rlk"),
          [sym("sym-addr"), "acr_rwatch_lock"],
          sym("rhd"),
          [sym("sym-addr"), "acr_rwatch_head"],
          sym("detached"),
          0n,
          sym("removed"),
          0n
        ],
        [sym("call-void"), "rt_spin_lock", sym("rlk")],
        [
          sym("$x9"),
          [sym("cur"), [sym("$x6"), sym("rhd"), 0n], sym("prev"), 0n],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("let"),
              [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
              [
                sym("if"),
                [sym("=="), [sym("$x6"), sym("cur"), 48n], sym("conn")],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("=="), sym("prev"), 0n],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0n, sym("nxt")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n, sym("nxt")]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, sym("detached")],
                  [sym("set!"), sym("detached"), sym("cur")],
                  [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 1n]]
                ],
                [sym("set!"), sym("prev"), sym("cur")]
              ],
              [sym("set!"), sym("cur"), sym("nxt")]
            ]
          ]
        ],
        [
          sym("$x11"),
          [sym(">"), sym("removed"), 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("conn")],
            32n,
            [sym("-"), [sym("$x6"), sym("conn"), 32n], sym("removed")]
          ],
          [
            sym("xadd"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]],
            0n,
            [sym("-"), 0n, sym("removed")]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("rlk")],
        [
          sym("$x9"),
          [sym("c"), sym("detached")],
          [
            sym("while"),
            [sym("!="), sym("c"), 0n],
            [
              sym("$x9"),
              [sym("nxt"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 0n]],
              [sym("call-void"), "rt_acr_rwatch_free", sym("c")],
              [sym("call-void"), "rt_acr_conn_release", sym("conn")],
              [sym("set!"), sym("c"), sym("nxt")]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Collect the reaper notification and outgoing demonitor routines. */
// local
function xaAcrLinksRemoteWatchExit(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_rwatch_on_exit",
      [[sym("$x7"), sym("target_lid"), sym("is_err")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [
          sym("rlk"),
          [sym("sym-addr"), "acr_rwatch_lock"],
          sym("rhd"),
          [sym("sym-addr"), "acr_rwatch_head"],
          sym("detached"),
          0n,
          sym("removed"),
          0n
        ],
        [sym("call-void"), "rt_spin_lock", sym("rlk")],
        [
          sym("$x9"),
          [sym("cur"), [sym("$x6"), sym("rhd"), 0n], sym("prev"), 0n],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("let"),
              [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n], sym("target_lid")],
                [
                  sym("$x9"),
                  [sym("cn"), [sym("$x6"), sym("cur"), 48n]],
                  [
                    sym("if"),
                    [sym("=="), sym("prev"), 0n],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0n, sym("nxt")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n, sym("nxt")]
                  ],
                  [
                    sym("$x12"),
                    sym("cn"),
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("cn")],
                      32n,
                      [sym("-"), [sym("$x6"), sym("cn"), 32n], 1n]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, sym("detached")],
                  [sym("set!"), sym("detached"), sym("cur")],
                  [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 1n]]
                ],
                [sym("set!"), sym("prev"), sym("cur")]
              ],
              [sym("set!"), sym("cur"), sym("nxt")]
            ]
          ]
        ],
        [
          sym("if"),
          [sym(">"), sym("removed"), 0n],
          [
            sym("xadd"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]],
            0n,
            [sym("-"), 0n, sym("removed")]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("rlk")],
        [
          sym("$x9"),
          [sym("c"), sym("detached"), sym("rc"), [sym("if"), [sym("=="), sym("is_err"), 0n], 0n, 1n]],
          [
            sym("while"),
            [sym("!="), sym("c"), 0n],
            [
              sym("$x8"),
              [
                sym("nxt"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 0n],
                sym("rpid"),
                [sym("$x6"), sym("c"), 16n],
                sym("wl"),
                [sym("$x6"), sym("c"), 32n],
                sym("ref"),
                [sym("$x6"), sym("c"), 40n],
                sym("conn"),
                [sym("$x6"), sym("c"), 48n]
              ],
              [sym("call-void"), "rt_acr_rwatch_free", sym("c")],
              [
                sym("call-void"),
                "rt_acr_node_send_down_async",
                sym("conn"),
                sym("rpid"),
                sym("wl"),
                sym("ref"),
                sym("rc")
              ],
              [sym("set!"), sym("c"), sym("nxt")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_demonitor",
      [[sym("ref_val"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [
        sym("$x9"),
        [sym("w"), [sym("val->i64"), sym("ref_val")]],
        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 0n], [sym("ret"), [sym("true")]]],
        [
          sym("$x9"),
          [sym("ref"), [sym("sar"), sym("w"), 3n]],
          [sym("if"), [sym("<="), sym("ref"), 0n], [sym("ret"), [sym("true")]]],
          [sym("call-void"), "rt_w2p_enter_multicore"],
          [
            sym("$x8"),
            [
              sym("self_act"),
              [sym("call"), "rt_acr_current_actor"],
              sym("my_lid"),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 0n], 4294967295n],
              sym("node"),
              [sym("call"), "rt_acr_rmon_take_node", sym("ref"), sym("my_lid")]
            ],
            [
              sym("$x12"),
              sym("node"),
              [
                sym("let*"),
                [
                  [sym("np"), sym("ptr"), [sym("i64->ptr"), sym("node")]],
                  [
                    sym("$x2"),
                    sym("rpid"),
                    [sym("load"), sym("i64"), sym("np"), 24n],
                    sym("tn"),
                    [sym("load"), sym("i64"), sym("np"), 32n],
                    sym("cgen"),
                    [sym("load"), sym("i64"), sym("np"), 40n],
                    sym("wn"),
                    [sym("load"), sym("i64"), sym("np"), 48n]
                  ]
                ],
                [sym("call-void"), "rt_acr_rmon_free", sym("node")],
                [
                  sym("call-void"),
                  "rt_acr_node_send_demon_async",
                  sym("rpid"),
                  sym("tn"),
                  sym("wn"),
                  sym("my_lid"),
                  sym("ref"),
                  sym("cgen")
                ]
              ]
            ],
            [sym("ret"), [sym("true")]]
          ]
        ]
      ]
    ]
  ];
}

/** Emit the per-word delta pack and relative-word recheck routines for template-delta parked images. */
export function xaAcrLinksDimgPack(): unknown {
  return [[sym("routine"), "rt_acr_dimg_pack", [
    [sym("p"), sym("i64")],
    [sym("n"), sym("i64")],
    [sym("bit0"), sym("i64")],
    [sym("d"), sym("i64")],
    [sym("ctx"), sym("i64")]
  ], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("if"), [sym("=="), sym("d"), 0n], [sym("ret"), 0n]], [sym("let"), [
    [true, sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 16n]],
    [sym("i"), sym("i64"), 0n],
    [sym("q"), sym("i64"), sym("d")]
  ], [sym("while"), [sym("<"), sym("i"), sym("n")], [
    sym("let*"),
    [
      [sym("idx"), sym("i64"), [sym("+"), sym("bit0"), sym("i")]],
      [sym("sh"), sym("i64"), [sym("and"), sym("idx"), 63n]],
      [sym("room"), sym("i64"), [sym("-"), 64n, sym("sh")]],
      [
        sym("take"),
        sym("i64"),
        [
          sym("if"),
          [sym("<"), [sym("-"), sym("n"), sym("i")], sym("room")],
          [sym("-"), sym("n"), sym("i")],
          sym("room")
        ]
      ],
      [
        sym("msk"),
        sym("i64"),
        [sym("if"), [sym("<"), sym("take"), 64n], [sym("-"), [sym("shl"), 1n, sym("take")], 1n], -1n]
      ],
      [sym("wo"), sym("i64"), [sym("+"), true, [sym("shl"), [sym("shr"), sym("idx"), 6n], 3n]]],
      [
        sym("rtw"),
        sym("i64"),
        [
          sym("and"),
          [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wo")], 32n], sym("sh")],
          sym("msk")
        ]
      ],
      [
        sym("raw"),
        sym("i64"),
        [
          sym("and"),
          [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wo")], 80n], sym("sh")],
          sym("msk")
        ]
      ],
      [sym("mm"), sym("i64"), 0n],
      [sym("k"), sym("i64"), 0n],
      [sym("pp"), sym("i64"), [sym("+"), sym("p"), [sym("shl"), sym("i"), 3n]]],
      [sym("tp"), sym("i64"), [sym("+"), [sym("+"), true, 176n], [sym("shl"), sym("idx"), 3n]]],
      [sym("bit"), sym("i64"), 1n]
    ],
    [
      sym("while"),
      [sym("<="), [sym("+"), sym("k"), 4n], sym("take")],
      [
        sym("let"),
        [
          [sym("pp_p"), sym("ptr"), [sym("i64->ptr"), sym("pp")]],
          [sym("tp_p"), sym("ptr"), [sym("i64->ptr"), sym("tp")]]
        ],
        [
          sym("if"),
          [
            sym("!="),
            [
              sym("or"),
              [
                sym("or"),
                [sym("xor"), [sym("load"), sym("i64"), sym("pp_p"), 0n], [sym("load"), sym("i64"), sym("tp_p"), 0n]],
                [sym("xor"), [sym("load"), sym("i64"), sym("pp_p"), 8n], [sym("load"), sym("i64"), sym("tp_p"), 8n]]
              ],
              [
                sym("or"),
                [
                  sym("xor"),
                  [sym("load"), sym("i64"), sym("pp_p"), 16n],
                  [sym("load"), sym("i64"), sym("tp_p"), 16n]
                ],
                [
                  sym("xor"),
                  [sym("load"), sym("i64"), sym("pp_p"), 24n],
                  [sym("load"), sym("i64"), sym("tp_p"), 24n]
                ]
              ]
            ],
            0n
          ],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("!="), [sym("load"), sym("i64"), sym("pp_p"), 0n], [sym("load"), sym("i64"), sym("tp_p"), 0n]],
              [sym("set!"), sym("mm"), [sym("or"), sym("mm"), sym("bit")]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("load"), sym("i64"), sym("pp_p"), 8n], [sym("load"), sym("i64"), sym("tp_p"), 8n]],
              [sym("set!"), sym("mm"), [sym("or"), sym("mm"), [sym("shl"), sym("bit"), 1n]]]
            ],
            [
              sym("if"),
              [
                sym("!="),
                [sym("load"), sym("i64"), sym("pp_p"), 16n],
                [sym("load"), sym("i64"), sym("tp_p"), 16n]
              ],
              [sym("set!"), sym("mm"), [sym("or"), sym("mm"), [sym("shl"), sym("bit"), 2n]]]
            ],
            [
              sym("if"),
              [
                sym("!="),
                [sym("load"), sym("i64"), sym("pp_p"), 24n],
                [sym("load"), sym("i64"), sym("tp_p"), 24n]
              ],
              [sym("set!"), sym("mm"), [sym("or"), sym("mm"), [sym("shl"), sym("bit"), 3n]]]
            ]
          ]
        ]
      ],
      [sym("set!"), sym("pp"), [sym("+"), sym("pp"), 32n]],
      [sym("set!"), sym("tp"), [sym("+"), sym("tp"), 32n]],
      [sym("set!"), sym("bit"), [sym("shl"), sym("bit"), 4n]],
      [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
    ],
    [
      sym("while"),
      [sym("<"), sym("k"), sym("take")],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pp")], 0n],
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tp")], 0n]
        ],
        [sym("set!"), sym("mm"), [sym("or"), sym("mm"), sym("bit")]]
      ],
      [sym("set!"), sym("pp"), [sym("+"), sym("pp"), 8n]],
      [sym("set!"), sym("tp"), [sym("+"), sym("tp"), 8n]],
      [sym("set!"), sym("bit"), [sym("shl"), sym("bit"), 1n]],
      [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
    ],
    [
      sym("if"),
      [sym("!="), sym("rtw"), 0n],
      [
        sym("let"),
        [
          [sym("otop"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 24n]],
          [sym("pp0"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("p"), [sym("shl"), sym("i"), 3n]]]],
          [
            sym("tp0"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("+"), true, 176n], [sym("shl"), sym("idx"), 3n]]]
          ]
        ],
        [
          sym("while"),
          [sym("!="), sym("rtw"), 0n],
          [
            sym("let*"),
            [
              [sym("rk"), sym("i64"), [sym("ctz"), sym("rtw")]],
              [sym("rb"), sym("i64"), [sym("shl"), 1n, sym("rk")]]
            ],
            [
              sym("if"),
              [
                sym("=="),
                [sym("loadx"), sym("i64"), sym("pp0"), sym("rk"), 8n, 0n],
                [sym("+"), [sym("loadx"), sym("i64"), sym("tp0"), sym("rk"), 8n, 0n], sym("otop")]
              ],
              [sym("set!"), sym("mm"), [sym("and"), sym("mm"), [sym("xor"), sym("rb"), -1n]]],
              [sym("set!"), sym("mm"), [sym("or"), sym("mm"), sym("rb")]]
            ],
            [sym("set!"), sym("rtw"), [sym("and"), sym("rtw"), [sym("-"), sym("rtw"), 1n]]]
          ]
        ]
      ]
    ],
    [
      sym("if"),
      [sym("!="), sym("raw"), 0n],
      [
        sym("let"),
        [
          [sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 32n]],
          [sym("pp0"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("p"), [sym("shl"), sym("i"), 3n]]]],
          [
            sym("tp0"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("+"), true, 176n], [sym("shl"), sym("idx"), 3n]]]
          ]
        ],
        [
          sym("while"),
          [sym("!="), sym("raw"), 0n],
          [
            sym("let*"),
            [
              [sym("rk"), sym("i64"), [sym("ctz"), sym("raw")]],
              [sym("rb"), sym("i64"), [sym("shl"), 1n, sym("rk")]]
            ],
            [
              sym("if"),
              [
                sym("=="),
                [sym("loadx"), sym("i64"), sym("pp0"), sym("rk"), 8n, 0n],
                [sym("+"), [sym("loadx"), sym("i64"), sym("tp0"), sym("rk"), 8n, 0n], sym("act")]
              ],
              [sym("set!"), sym("mm"), [sym("and"), sym("mm"), [sym("xor"), sym("rb"), -1n]]],
              [sym("set!"), sym("mm"), [sym("or"), sym("mm"), sym("rb")]]
            ],
            [sym("set!"), sym("raw"), [sym("and"), sym("raw"), [sym("-"), sym("raw"), 1n]]]
          ]
        ]
      ]
    ],
    [
      sym("if"),
      [sym("!="), sym("mm"), 0n],
      [
        sym("let"),
        [
          [
            sym("bp"),
            sym("ptr"),
            [
              sym("i64->ptr"),
              [
                sym("+"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0n],
                [sym("shl"), [sym("shr"), sym("idx"), 6n], 3n]
              ]
            ]
          ],
          [sym("lim"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 8n]],
          [sym("pp0"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("p"), [sym("shl"), sym("i"), 3n]]]]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("bp"),
          0n,
          [sym("or"), [sym("load"), sym("i64"), sym("bp"), 0n], [sym("shl"), sym("mm"), sym("sh")]]
        ],
        [
          sym("while"),
          [sym("!="), sym("mm"), 0n],
          [sym("if"), [sym("u>"), [sym("+"), sym("q"), 8n], sym("lim")], [sym("ret"), 0n]],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("q")],
            0n,
            [sym("loadx"), sym("i64"), sym("pp0"), [sym("ctz"), sym("mm")], 8n, 0n]
          ],
          [sym("set!"), sym("q"), [sym("+"), sym("q"), 8n]],
          [sym("set!"), sym("mm"), [sym("and"), sym("mm"), [sym("-"), sym("mm"), 1n]]]
        ]
      ]
    ],
    [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("take")]]
  ]], [sym("ret"), sym("q")]]]];
}

/** Emit the per-word delta unpack and whole-image trial pack for template-delta parked images. */
export function xaAcrLinksDimgUnpack(): unknown {
  return [[
    sym("routine"),
    "rt_acr_dimg_unpack",
    [
      [sym("p"), sym("i64")],
      [sym("n"), sym("i64")],
      [sym("bit0"), sym("i64")],
      [sym("q0"), sym("i64")],
      [sym("ctx"), sym("i64")],
      [sym("skipz"), sym("i64")]
    ],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [
        [true, sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 16n]],
        [sym("i"), sym("i64"), 0n],
        [sym("q"), sym("i64"), sym("q0")]
      ],
      [
        sym("if"),
        [sym("=="), sym("skipz"), 0n],
        [
          sym("if"),
          [sym(">="), sym("n"), 16n],
          [
            sym("memcpy"),
            [sym("i64->ptr"), sym("p")],
            [sym("i64->ptr"), [sym("+"), [sym("+"), true, 176n], [sym("shl"), sym("bit0"), 3n]]],
            [sym("shl"), sym("n"), 3n]
          ],
          [
            sym("let"),
            [
              [sym("dst"), sym("i64"), sym("p")],
              [sym("src"), sym("i64"), [sym("+"), [sym("+"), true, 176n], [sym("shl"), sym("bit0"), 3n]]],
              [sym("rem"), sym("i64"), sym("n")]
            ],
            [
              sym("while"),
              [sym(">="), sym("rem"), 4n],
              [
                sym("let"),
                [
                  [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                  [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]]
                ],
                [sym("store"), sym("i64"), sym("dp"), 0n, [sym("load"), sym("i64"), sym("sp"), 0n]],
                [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("sp"), 8n]],
                [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("sp"), 16n]],
                [sym("store"), sym("i64"), sym("dp"), 24n, [sym("load"), sym("i64"), sym("sp"), 24n]]
              ],
              [sym("set!"), sym("dst"), [sym("+"), sym("dst"), 32n]],
              [sym("set!"), sym("src"), [sym("+"), sym("src"), 32n]],
              [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 4n]]
            ],
            [
              sym("while"),
              [sym(">"), sym("rem"), 0n],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("dst")],
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("src")], 0n]
              ],
              [sym("set!"), sym("dst"), [sym("+"), sym("dst"), 8n]],
              [sym("set!"), sym("src"), [sym("+"), sym("src"), 8n]],
              [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 1n]]
            ]
          ]
        ]
      ],
      [
        sym("while"),
        [sym("<"), sym("i"), sym("n")],
        [
          sym("let*"),
          [
            [sym("idx"), sym("i64"), [sym("+"), sym("bit0"), sym("i")]],
            [sym("sh"), sym("i64"), [sym("and"), sym("idx"), 63n]],
            [sym("room"), sym("i64"), [sym("-"), 64n, sym("sh")]],
            [
              sym("take"),
              sym("i64"),
              [
                sym("if"),
                [sym("<"), [sym("-"), sym("n"), sym("i")], sym("room")],
                [sym("-"), sym("n"), sym("i")],
                sym("room")
              ]
            ],
            [
              sym("msk"),
              sym("i64"),
              [sym("if"), [sym("<"), sym("take"), 64n], [sym("-"), [sym("shl"), 1n, sym("take")], 1n], -1n]
            ],
            [sym("widx"), sym("i64"), [sym("shl"), [sym("shr"), sym("idx"), 6n], 3n]],
            [sym("wo"), sym("i64"), [sym("+"), true, sym("widx")]],
            [
              sym("bw"),
              sym("i64"),
              [
                sym("and"),
                [
                  sym("shr"),
                  [
                    sym("load"),
                    sym("i64"),
                    [
                      sym("i64->ptr"),
                      [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0n], sym("widx")]
                    ],
                    0n
                  ],
                  sym("sh")
                ],
                sym("msk")
              ]
            ],
            [sym("nbw"), sym("i64"), [sym("xor"), sym("bw"), -1n]],
            [
              sym("rtw"),
              sym("i64"),
              [
                sym("and"),
                [
                  sym("and"),
                  [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wo")], 32n], sym("sh")],
                  sym("msk")
                ],
                sym("nbw")
              ]
            ],
            [
              sym("raw"),
              sym("i64"),
              [
                sym("and"),
                [
                  sym("and"),
                  [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wo")], 80n], sym("sh")],
                  sym("msk")
                ],
                sym("nbw")
              ]
            ],
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("p"), [sym("shl"), sym("i"), 3n]]]],
            [
              sym("tp"),
              sym("ptr"),
              [sym("i64->ptr"), [sym("+"), [sym("+"), true, 176n], [sym("shl"), sym("idx"), 3n]]]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("skipz"), 0n],
            [
              sym("let"),
              [
                [
                  sym("nzw"),
                  sym("i64"),
                  [
                    sym("and"),
                    [
                      sym("and"),
                      [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wo")], 128n], sym("sh")],
                      sym("msk")
                    ],
                    sym("nbw")
                  ]
                ]
              ],
              [
                sym("while"),
                [sym("!="), sym("nzw"), 0n],
                [
                  sym("let"),
                  [[sym("k"), sym("i64"), [sym("ctz"), sym("nzw")]]],
                  [
                    sym("storex"),
                    sym("i64"),
                    sym("pp"),
                    sym("k"),
                    8n,
                    0n,
                    [sym("loadx"), sym("i64"), sym("tp"), sym("k"), 8n, 0n]
                  ],
                  [sym("set!"), sym("nzw"), [sym("and"), sym("nzw"), [sym("-"), sym("nzw"), 1n]]]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("or"), [sym("or"), sym("rtw"), sym("raw")], sym("bw")], 0n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("!="), sym("rtw"), 0n],
                [
                  sym("let"),
                  [[sym("otop"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 24n]]],
                  [
                    sym("while"),
                    [sym("!="), sym("rtw"), 0n],
                    [
                      sym("let"),
                      [[sym("k"), sym("i64"), [sym("ctz"), sym("rtw")]]],
                      [
                        sym("storex"),
                        sym("i64"),
                        sym("pp"),
                        sym("k"),
                        8n,
                        0n,
                        [sym("+"), [sym("loadx"), sym("i64"), sym("tp"), sym("k"), 8n, 0n], sym("otop")]
                      ],
                      [sym("set!"), sym("rtw"), [sym("and"), sym("rtw"), [sym("-"), sym("rtw"), 1n]]]
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("raw"), 0n],
                [
                  sym("let"),
                  [[sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 32n]]],
                  [
                    sym("while"),
                    [sym("!="), sym("raw"), 0n],
                    [
                      sym("let"),
                      [[sym("k"), sym("i64"), [sym("ctz"), sym("raw")]]],
                      [
                        sym("storex"),
                        sym("i64"),
                        sym("pp"),
                        sym("k"),
                        8n,
                        0n,
                        [sym("+"), [sym("loadx"), sym("i64"), sym("tp"), sym("k"), 8n, 0n], sym("act")]
                      ],
                      [sym("set!"), sym("raw"), [sym("and"), sym("raw"), [sym("-"), sym("raw"), 1n]]]
                    ]
                  ]
                ]
              ],
              [
                sym("while"),
                [sym("!="), sym("bw"), 0n],
                [
                  sym("storex"),
                  sym("i64"),
                  sym("pp"),
                  [sym("ctz"), sym("bw")],
                  8n,
                  0n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("q")], 0n]
                ],
                [sym("set!"), sym("q"), [sym("+"), sym("q"), 8n]],
                [sym("set!"), sym("bw"), [sym("and"), sym("bw"), [sym("-"), sym("bw"), 1n]]]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("take")]]
        ]
      ],
      [sym("ret"), sym("q")]
    ]
  ], [
    sym("routine"),
    "rt_acr_dimg_try",
    [
      [true, sym("i64")],
      [sym("tc"), sym("i64")],
      [sym("srsp"), sym("i64")],
      [sym("used"), sym("i64")],
      [sym("bm"), sym("i64")],
      [sym("nbw"), sym("i64")],
      [sym("lim"), sym("i64")],
      [sym("otop"), sym("i64")],
      [sym("act"), sym("i64")]
    ],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("memset"),
      [sym("i64->ptr"), sym("bm")],
      [sym("trunc"), sym("i8"), 0n],
      [sym("shl"), sym("nbw"), 3n]
    ],
    [
      sym("let"),
      [[sym("ctx"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 40n]]]],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 0n, sym("bm")],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 8n, sym("lim")],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 16n, true],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 24n, sym("otop")],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ctx")], 32n, sym("act")],
      [
        sym("let*"),
        [
          [
            sym("q0"),
            sym("i64"),
            [
              sym("call"),
              "rt_acr_dimg_pack",
              [sym("+"), sym("tc"), 122880n],
              14n,
              0n,
              [sym("+"), sym("bm"), [sym("shl"), sym("nbw"), 3n]],
              sym("ctx")
            ]
          ],
          [
            sym("q1"),
            sym("i64"),
            [sym("call"), "rt_acr_dimg_pack", [sym("+"), sym("tc"), 8n], 63n, 14n, sym("q0"), sym("ctx")]
          ],
          [
            sym("q2"),
            sym("i64"),
            [sym("call"), "rt_acr_dimg_pack", [sym("+"), sym("tc"), 63392n], 4n, 77n, sym("q1"), sym("ctx")]
          ],
          [
            sym("q3"),
            sym("i64"),
            [sym("call"), "rt_acr_dimg_pack", [sym("+"), sym("tc"), 65472n], 8n, 81n, sym("q2"), sym("ctx")]
          ],
          [
            sym("q4"),
            sym("i64"),
            [sym("call"), "rt_acr_dimg_pack", [sym("+"), sym("tc"), 69632n], 21n, 89n, sym("q3"), sym("ctx")]
          ]
        ],
        [
          sym("ret"),
          [
            sym("call"),
            "rt_acr_dimg_pack",
            sym("srsp"),
            [sym("shr"), sym("used"), 3n],
            110n,
            sym("q4"),
            sym("ctx")
          ]
        ]
      ]
    ]
  ]];
}

/**
 * Emit the lock-free fan-in lane of native main's mailbox: green senders on workers push single immediate words onto
 * a Treiber stack instead of contending for main's mailbox lock. Every locked delivery to main first spills the lane
 * into the queue, and main takes the lane under its lock only once the queue is empty. The head word packs the
 * newest node with the lane depth in bits 48..63; nodes are 16 bytes (+0 next, +8 word) from worker magazines
 * (sched TC+127696) refilled from the worker return batch (slot+8) or the shared free stack acr_mlane_free.
 */
export function xaAcrLinksMlane(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_mlane_node",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("mw"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n]
          ],
          [
            sym("slot"),
            sym("i64"),
            [
              sym("if"),
              [sym("!="), sym("mw"), 0n],
              [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mw")], 48n], 127696n],
              0n
            ]
          ]
        ],
        [sym("if"), [sym("=="), sym("slot"), 0n], [sym("ret"), 0n]],
        [
          sym("let"),
          [[sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]]],
          [
            sym("if"),
            [sym("=="), sym("h"), 0n],
            [
              sym("progn"),
              [sym("set!"), sym("h"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8n]],
              [
                sym("if"),
                [sym("!="), sym("h"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 16n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 24n, 0n]
                ],
                [
                  sym("set!"),
                  sym("h"),
                  [sym("xchg"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_mlane_free"]], 0n, 0n]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("h"), 0n],
                [
                  sym("let"),
                  [
                    [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 65536n, 3n, 34n, -1n, 0n]],
                    [sym("i"), sym("i64"), 1n]
                  ],
                  [sym("if"), [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]], [sym("ret"), 0n]],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), 4096n],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("m"), [sym("shl"), sym("i"), 4n]]],
                      0n,
                      [
                        sym("if"),
                        [sym("<"), sym("i"), 4095n],
                        [sym("+"), sym("m"), [sym("shl"), [sym("+"), sym("i"), 1n], 4n]],
                        0n
                      ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 0n, [sym("+"), sym("m"), 16n]],
                  [sym("set!"), sym("h"), sym("m")]
                ]
              ]
            ]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("slot")],
            0n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("h")], 0n]
          ],
          [sym("ret"), sym("h")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_mlane_free_chain",
      [[sym("first"), sym("i64")], [sym("last"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("fp"), sym("i64"), [sym("sym-addr"), "acr_mlane_free"]], [sym("done"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("=="), sym("done"), 0n],
          [
            sym("let"),
            [[sym("old"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("last")], 0n, sym("old")],
            [
              sym("let-mv"),
              [[sym("_seen"), sym("i64")], [sym("ok"), sym("b1")]],
              [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n, sym("old"), sym("first")],
              [sym("if"), sym("ok"), [sym("set!"), sym("done"), 1n]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_mlane_push",
      [[sym("act"), sym("i64")], [sym("word"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("impl"), [sym("acr-lib"), [sym("ret"), 0n]]],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0n],
          0n
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("let*"),
        [
          [
            sym("mcap"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_max_mbox"]], 0n]
          ],
          [sym("hp"), sym("i64"), [sym("sym-addr"), "acr_mlane_head"]],
          [sym("h"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<"), sym("mcap"), 65536n],
            [
              sym(">="),
              [
                sym("+"),
                [
                  sym("+"),
                  [
                    sym("+"),
                    [sym("shr"), sym("h"), 48n],
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n]
                  ],
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 224n]
                ],
                8192n
              ],
              sym("mcap")
            ]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("if"),
          [sym(">="), [sym("shr"), sym("h"), 48n], 64n],
          [
            sym("let"),
            [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64n]]],
            [
              sym("if"),
              [sym("=="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 1n], 0n],
              [
                sym("let"),
                [[sym("sr"), sym("i64"), [sym("call"), "rt_acr_mlane_spill_locked", sym("act")]]],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n],
                [sym("if"), [sym("<"), sym("sr"), 0n], [sym("ret"), 0n]],
                [sym("set!"), sym("h"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n]]
              ]
            ]
          ]
        ],
        [sym("if"), [sym(">="), [sym("shr"), sym("h"), 48n], 4096n], [sym("ret"), 0n]],
        [
          sym("let"),
          [[sym("n"), sym("i64"), [sym("call"), "rt_acr_mlane_node"]], [sym("done"), sym("i64"), 0n]],
          [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), 0n]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 8n, sym("word")],
          [
            sym("while"),
            [sym("=="), sym("done"), 0n],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("n")],
              0n,
              [sym("and"), sym("h"), 281474976710655n]
            ],
            [
              sym("let-mv"),
              [[sym("seen"), sym("i64")], [sym("ok"), sym("b1")]],
              [
                sym("cas"),
                sym("i64"),
                [sym("i64->ptr"), sym("hp")],
                0n,
                sym("h"),
                [sym("or"), sym("n"), [sym("shl"), [sym("+"), [sym("shr"), sym("h"), 48n], 1n], 48n]]
              ],
              [
                sym("if"),
                sym("ok"),
                [sym("set!"), sym("done"), 1n],
                [
                  sym("progn"),
                  [sym("set!"), sym("h"), sym("seen")],
                  [
                    sym("if"),
                    [sym(">="), [sym("shr"), sym("h"), 48n], 4096n],
                    [
                      sym("let"),
                      [[sym("slot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 127696n]]],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("n")],
                        0n,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n, sym("n")],
                      [sym("ret"), 0n]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("h"), 0n],
              [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 120n], 0n]
            ],
            [
              sym("progn"),
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("act")], 152n, 1n],
              [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 152n], 129n, 1n, 0n, 0n, 0n]
            ]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_wake_stats"]], 0n],
              1n
            ],
            [sym("call-void"), "rt_acr_wake_stat_k", 6n]
          ],
          [sym("ret"), 1n]
        ]
      ]
    ]
  ];
}

/** Emit lock-free per-green-actor immediate fan-in lane (act+152) and worker return-batch helpers. */
// local
function xaAcrLinksGlaneRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_mlane_ret_one",
      [[sym("node"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x8"),
        [
          sym("mw"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n],
          sym("slot"),
          [
            sym("if"),
            [sym("!="), sym("mw"), 0n],
            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mw")], 48n], 127696n],
            0n
          ]
        ],
        [
          sym("$x13"),
          sym("slot"),
          [
            sym("progn"),
            [sym("call-void"), "rt_acr_mlane_free_chain", sym("node"), sym("node")],
            [sym("ret")]
          ]
        ],
        [
          sym("$x9"),
          [
            sym("hd"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8n],
            sym("cnt"),
            [sym("+"), [sym("$x6"), sym("slot"), 24n], 1n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("node")], 0n, sym("hd")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8n, sym("node")],
          [
            sym("if"),
            [sym("=="), sym("hd"), 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 16n, sym("node")]
          ],
          [
            sym("if"),
            [sym(">="), sym("cnt"), 256n],
            [
              sym("$x9"),
              [sym("tl"), [sym("$x6"), sym("slot"), 16n]],
              [sym("$x3"), [sym("i64->ptr"), sym("slot")], 8n, 0n, 16n, 0n, 24n, 0n],
              [sym("call-void"), "rt_acr_mlane_free_chain", sym("node"), sym("tl")]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 24n, sym("cnt")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_mlane_free_list",
      [[sym("first"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("first"), 0n], [sym("ret")]],
      [
        sym("$x9"),
        [sym("p"), sym("first"), sym("last"), sym("first")],
        [
          sym("while"),
          [sym("!="), sym("p"), 0n],
          [
            sym("$x10"),
            sym("last"),
            sym("p"),
            sym("p"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]
          ]
        ],
        [sym("call-void"), "rt_acr_mlane_free_chain", sym("first"), sym("last")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_glane_wake",
      [[sym("act"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [
          sym("mlk"),
          [sym("+"), sym("act"), 64n],
          sym("warr"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n],
          sym("cur_w"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n],
          sym("w"),
          0n,
          sym("need_wake"),
          0n,
          sym("wake_peer"),
          0n
        ],
        [
          sym("if"),
          [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 1n], 0n],
          [sym("call-void"), "rt_spin_lock", sym("mlk")]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 88n], 0n],
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n], 4n],
            [sym("!="), sym("warr"), 0n]
          ],
          [
            sym("let"),
            [[sym("widx"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">="), sym("widx"), 0n],
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n], 0n],
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 144n], 0n],
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n], 4n],
                [
                  sym("=="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0n],
                  0n
                ]
              ],
              [
                sym("$x8"),
                [
                  sym("tw"),
                  [sym("+"), sym("warr"), [sym("*"), sym("widx"), 192n]],
                  sym("tstc"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("tw")], 48n]
                ],
                [
                  sym("$x12"),
                  sym("tstc"),
                  [
                    sym("progn"),
                    [sym("$x3"), [sym("i64->ptr"), sym("act")], 16n, 0n, 128n, 0n],
                    [
                      sym("$x9"),
                      [sym("ir"), [sym("call"), "rt_acr_inbox_push", sym("tw"), sym("act"), 0n]],
                      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n],
                      [sym("call-void"), "rt_acr_inbox_wake", sym("tw"), sym("ir")],
                      [sym("ret")]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("while"),
              [sym(">="), sym("widx"), 0n],
              [sym("set!"), sym("w"), [sym("+"), sym("warr"), [sym("*"), sym("widx"), 192n]]],
              [
                sym("if"),
                [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, 1n], 0n],
                [sym("call-void"), "rt_spin_lock", sym("w")]
              ],
              [
                sym("let"),
                [[sym("widx2"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n]]],
                [
                  sym("if"),
                  [sym("=="), sym("widx2"), sym("widx")],
                  [
                    sym("progn"),
                    [
                      sym("$x11"),
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n], 4n],
                      [
                        sym("$x12"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 144n],
                        [sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("act")]
                      ],
                      [sym("$x3"), [sym("i64->ptr"), sym("act")], 16n, 0n, 128n, 0n],
                      [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                      [sym("set!"), sym("wake_peer"), 1n],
                      [
                        sym("if"),
                        [sym("!="), sym("w"), sym("cur_w")],
                        [sym("set!"), sym("need_wake"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]]
                      ]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, 0n],
                    [sym("break")]
                  ],
                  [
                    sym("progn"),
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, 0n],
                    [sym("set!"), sym("widx"), sym("widx2")]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n],
        [
          sym("if"),
          [sym("!="), sym("need_wake"), 0n],
          [sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("need_wake")]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("wake_peer"), 0n], [sym("=="), sym("need_wake"), 0n]],
          [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_glane_push",
      [[sym("$x7"), sym("act"), sym("word")]],
      sym("i64"),
      [sym("impl"), [sym("acr-lib"), [sym("ret"), 0n]]],
      [
        sym("$x8"),
        [
          sym("mcap"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_max_mbox"]], 0n],
          sym("hp"),
          [sym("+"), sym("act"), 152n],
          sym("h"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n]
        ],
        [sym("$x12"), [sym("and"), sym("h"), 1n], [sym("ret"), -3n]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), [sym("and"), sym("h"), 2n], 0n],
            [sym("<"), sym("mcap"), 65536n],
            [sym(">="), [sym("shr"), sym("h"), 48n], 4096n]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("$x9"),
          [
            sym("dm"),
            [
              sym("+"),
              [sym("shr"), sym("h"), 48n],
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n]
            ]
          ],
          [
            sym("if"),
            [sym(">="), [sym("+"), sym("dm"), 12288n], sym("mcap")],
            [
              sym("$x9"),
              [
                sym("plen"),
                [
                  sym("$x13"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 112n],
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 224n],
                  0n
                ]
              ],
              [sym("$x14"), [sym(">="), [sym("$x40"), sym("dm"), sym("plen"), 8192n], sym("mcap")], 0n]
            ]
          ]
        ],
        [
          sym("$x8"),
          [
            sym("mw"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n],
            sym("slot"),
            [
              sym("if"),
              [sym("!="), sym("mw"), 0n],
              [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mw")], 48n], 127696n],
              0n
            ],
            sym("n"),
            [
              sym("if"),
              [sym("!="), sym("slot"), 0n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n],
              0n
            ],
            sym("done"),
            0n
          ],
          [
            sym("if"),
            [sym("!="), sym("n"), 0n],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("slot")],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("n")], 0n]
            ],
            [sym("set!"), sym("n"), [sym("call"), "rt_acr_mlane_node"]]
          ],
          [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), 0n]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 8n, sym("word")],
          [
            sym("while"),
            [sym("=="), sym("done"), 0n],
            [
              sym("$x11"),
              [sym("!="), [sym("and"), sym("h"), 3n], 2n],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("n")],
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n, sym("n")],
              [sym("ret"), [sym("$x12"), [sym("and"), sym("h"), 1n], -3n, 0n]]
            ],
            [
              sym("$x11"),
              [sym(">="), [sym("shr"), sym("h"), 48n], 4096n],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("n")],
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n, sym("n")],
              [sym("ret"), 0n]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("n")],
              0n,
              [sym("and"), sym("h"), 281474976710652n]
            ],
            [
              sym("let-mv"),
              [[sym("seen"), sym("i64")], [sym("ok"), sym("b1")]],
              [
                sym("cas"),
                sym("i64"),
                [sym("i64->ptr"), sym("hp")],
                0n,
                sym("h"),
                [sym("$x20"), [sym("or"), sym("n"), 2n], [sym("+"), [sym("shr"), sym("h"), 48n], 1n], 48n]
              ],
              [
                sym("if"),
                sym("ok"),
                [sym("set!"), sym("done"), 1n],
                [sym("progn"), [sym("spin-hint")], [sym("set!"), sym("h"), sym("seen")]]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n], 4n],
            [sym("call-void"), "rt_acr_glane_wake", sym("act")]
          ],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_glane_spill_locked",
      [[sym("act"), sym("i64")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("hp"),
          [sym("+"), sym("act"), 152n],
          sym("h0"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), [sym("shr"), sym("h0"), 48n], 0n],
            [sym("!="), [sym("and"), sym("h0"), 1n], 0n]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("$x9"),
          [sym("c"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n, 2n]],
          [sym("$x13"), [sym("shr"), sym("c"), 48n], [sym("ret"), 0n]],
          [
            sym("$x9"),
            [
              sym("rem"),
              [
                sym("call"),
                "rt_acr_mlane_append_chain",
                sym("act"),
                [sym("call"), "rt_acr_mlane_reverse", [sym("and"), sym("c"), 281474976710652n]]
              ]
            ],
            [
              sym("$x11"),
              [sym("!="), sym("rem"), 0n],
              [sym("call-void"), "rt_acr_mlane_free_list", sym("rem")],
              [sym("ret"), -2n]
            ],
            [sym("ret"), 0n]
          ]
        ]
      ]
    ]
  ];
}

/** Emit batched worker local ID allocation and worker send-target cache helpers. */
// local
function xaAcrLinksFastHelpers(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_alloc_lid",
      null,
      sym("i64"),
      [
        sym("if"),
        [
          sym("and"),
          [
            sym(">"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0n],
            256n
          ],
          [
            sym("=="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0n],
            0n
          ]
        ],
        [
          sym("$x8"),
          [
            sym("mw"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n],
            sym("slot"),
            [
              sym("if"),
              [sym("!="), sym("mw"), 0n],
              [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mw")], 48n], 127552n],
              0n
            ]
          ],
          [
            sym("$x12"),
            sym("slot"),
            [
              sym("$x9"),
              [
                sym("cur"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n],
                sym("end"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8n]
              ],
              [
                sym("$x11"),
                [sym("<"), sym("cur"), sym("end")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n, [sym("+"), sym("cur"), 1n]],
                [sym("ret"), sym("cur")]
              ],
              [
                sym("let"),
                [[sym("ap"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_next_local_id"]]]],
                [
                  sym("while"),
                  [sym("=="), 1n, 1n],
                  [
                    sym("$x8"),
                    [
                      sym("g"),
                      [sym("load-acq"), sym("i64"), sym("ap"), 0n],
                      sym("base"),
                      [sym("if"), [sym("<"), sym("g"), 2n], 2n, sym("g")]
                    ],
                    [sym("if"), [sym("u>="), sym("base"), 4294967230n], [sym("break")]],
                    [
                      sym("let-mv"),
                      [[sym("_old"), sym("i64")], [sym("ok"), sym("b1")]],
                      [sym("cas"), sym("i64"), sym("ap"), 0n, sym("g"), [sym("+"), sym("base"), 64n]],
                      [
                        sym("$x11"),
                        sym("ok"),
                        [
                          sym("$x3"),
                          [sym("i64->ptr"), sym("slot")],
                          0n,
                          [sym("+"), sym("base"), 1n],
                          8n,
                          [sym("+"), sym("base"), 64n]
                        ],
                        [sym("ret"), sym("base")]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ]
      ],
      [sym("tailcall"), "rt_w2p_alloc_local_id"]
    ],
    [
      sym("routine"),
      "rt_acr_wsc_set",
      [[sym("$x7"), sym("w"), sym("act"), sym("lid")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x8"),
        [
          sym("stc"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n],
          sym("old"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 127536n]], 0n]
        ],
        [
          sym("$x11"),
          [sym("=="), sym("old"), sym("act")],
          [sym("call-void"), "rt_acr_desc_release", sym("act")],
          [sym("ret")]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 127536n]], 0n, sym("act")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 127544n]], 0n, sym("lid")],
        [sym("$x12"), sym("old"), [sym("call-void"), "rt_acr_desc_release", sym("old")]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_wsc_clear",
      [[sym("stc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("old"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 127536n]], 0n]],
        [
          sym("$x12"),
          sym("old"),
          [
            sym("progn"),
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 127536n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 127544n]], 0n, 0n],
            [sym("call-void"), "rt_acr_desc_release", sym("old")]
          ]
        ]
      ]
    ]
  ];
}

/** Emit zero-GC scheduler-side direct park evacuation for small pid/pair-only nurseries (inverse of park_heap_direct). */
// local
function xaAcrLinksParkDirect(): unknown {
  return [[
    sym("routine"),
    "rt_acr_nursery_direct_p",
    [[sym("$x7"), sym("tc"), sym("cns"), sym("used")]],
    sym("i64"),
    [
      sym("if"),
      [
        sym("or"),
        [sym("<"), sym("used"), 0n],
        [sym(">"), sym("used"), 128n],
        [sym("!="), [sym("and"), sym("used"), 7n], 0n]
      ],
      [sym("ret"), 0n]
    ],
    [
      sym("let"),
      [[sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]]],
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 40n], 0n],
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 64n], 0n],
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 72n], 0n],
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 96n], 0n],
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 104n], 0n],
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 112n], 0n],
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 128n], 0n],
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 200n], 0n],
          [sym("=="), [sym("load"), sym("i64"), sym("tp"), 272n], 0n],
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 280n], 0n],
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 320n], 0n],
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 400n], 0n],
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 480n], 0n],
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 65496n], 0n],
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 69648n], 0n],
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 69720n], 0n],
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 70056n], 0n],
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 73696n], 0n],
          [sym("!="), [sym("load"), sym("i64"), sym("tp"), 73704n], 0n]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("$x9"),
      [sym("p"), sym("cns"), sym("end"), [sym("+"), sym("cns"), sym("used")]],
      [
        sym("while"),
        [sym("u<"), sym("p"), sym("end")],
        [
          sym("$x9"),
          [sym("h"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]],
          [
            sym("if"),
            [sym("=="), sym("h"), 4168n],
            [sym("set!"), sym("p"), [sym("+"), sym("p"), 16n]],
            [
              sym("if"),
              [sym("=="), sym("h"), 6152n],
              [sym("set!"), sym("p"), [sym("+"), sym("p"), 24n]],
              [sym("ret"), 0n]
            ]
          ]
        ]
      ],
      [sym("ret"), [sym("if"), [sym("=="), sym("p"), sym("end")], 1n, 0n]]
    ]
  ], [
    sym("routine"),
    "rt_acr_park_evac_direct",
    [[sym("$x7"), sym("act"), sym("atc")]],
    sym("i64"),
    [
      sym("$x8"),
      [
        sym("stk"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n],
        sym("ssz"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48n],
        sym("srsp"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n],
        sym("top"),
        [sym("+"), [sym("+"), sym("stk"), sym("ssz")], 2560n],
        sym("cns"),
        [sym("+"), sym("top"), 896n],
        sym("nsz"),
        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0n],
        sym("x64"),
        [sym("if"), [sym("=="), [sym("arch-id")], 0n], 1n, 0n]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("=="), sym("stk"), 0n],
          [sym("=="), sym("srsp"), 0n],
          [sym("=="), sym("atc"), [sym("+"), sym("stk"), sym("ssz")]]
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("$x14"),
        [
          sym("or"),
          [sym("!="), [sym("$x6"), sym("atc"), 16n], sym("cns")],
          [sym("!="), [sym("$x6"), sym("atc"), 24n], [sym("+"), sym("cns"), sym("nsz")]],
          [sym("!="), [sym("$x6"), sym("atc"), 120n], [sym("+"), sym("cns"), sym("nsz")]],
          [sym("!="), [sym("$x6"), sym("atc"), 136n], 512n]
        ],
        0n
      ],
      [
        sym("$x14"),
        [
          sym("or"),
          [sym("!="), [sym("$x6"), sym("atc"), 344n], 0n],
          [sym("!="), [sym("$x6"), sym("atc"), 352n], 0n],
          [sym("!="), [sym("$x6"), sym("atc"), 360n], 0n],
          [sym("!="), [sym("$x6"), sym("atc"), 376n], 0n],
          [sym("!="), [sym("$x6"), sym("atc"), 384n], 0n],
          [sym("!="), [sym("$x6"), sym("atc"), 392n], 0n]
        ],
        0n
      ],
      [
        sym("let"),
        [
          [
            sym("sv"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122920n]], 0n]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("u<"), sym("sv"), sym("srsp")],
            [sym("u>"), [sym("+"), sym("sv"), 48n], sym("top")]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 0n], 0n],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 8n], 0n],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 16n], 0n],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 24n], 0n],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 32n], 0n],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 40n], 0n]
          ],
          [sym("ret"), 0n]
        ]
      ],
      [
        sym("$x8"),
        [
          sym("hp_off"),
          [sym("if"), [sym("!="), sym("x64"), 0n], 24n, 80n],
          sym("saved_hp"),
          [sym("$x6"), [sym("+"), sym("srsp"), sym("hp_off")], 0n],
          sym("hlen"),
          [sym("-"), sym("saved_hp"), sym("cns")],
          sym("stk_u"),
          [sym("-"), sym("top"), sym("srsp")]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<="), sym("stk_u"), 0n],
            [sym(">"), [sym("+"), 96n, sym("stk_u")], 2048n],
            [sym("!="), [sym("and"), sym("stk_u"), 7n], 0n]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("$x13"),
          [sym("call"), "rt_acr_nursery_direct_p", sym("atc"), sym("cns"), sym("hlen")],
          [sym("ret"), 0n]
        ],
        [
          sym("$x8"),
          [
            sym("soff"),
            [sym("+"), 64n, [sym("and"), [sym("+"), sym("hlen"), 15n], -16n]],
            sym("hkey"),
            [sym("+"), [sym("shl"), sym("stk_u"), 16n], sym("hlen")],
            sym("hc"),
            [sym("call"), "rt_acr_dimg_hint", sym("hkey"), 32n],
            sym("cls"),
            [
              sym("if"),
              [sym("<"), sym("hc"), 32n],
              sym("hc"),
              [
                sym("shr"),
                [
                  sym("-"),
                  [sym("$x40"), sym("soff"), [sym("call"), "rt_acr_park_snap_bytes", sym("atc")], sym("stk_u")],
                  1n
                ],
                6n
              ]
            ],
            sym("blk"),
            [sym("if"), [sym("<="), sym("cls"), 31n], [sym("call"), "rt_acr_cblk_alloc", sym("cls")], 0n]
          ],
          [sym("if"), [sym("=="), sym("blk"), 0n], [sym("ret"), 0n]],
          [
            sym("if"),
            [sym(">"), sym("hlen"), 0n],
            [
              sym("$x8"),
              [
                sym("hb"),
                [sym("+"), sym("blk"), 64n],
                sym("delta"),
                [sym("-"), sym("hb"), sym("cns")],
                sym("rs"),
                [sym("+"), sym("srsp"), [sym("if"), [sym("!="), sym("x64"), 0n], 0n, 16n]],
                sym("fp"),
                [sym("$x6"), [sym("+"), sym("srsp"), [sym("if"), [sym("!="), sym("x64"), 0n], 40n, 0n]], 0n]
              ],
              [sym("memcpy"), [sym("i64->ptr"), sym("hb")], [sym("i64->ptr"), sym("cns")], sym("hlen")],
              [
                sym("call-void"),
                "rt_acr_rebase_range",
                sym("rs"),
                [sym("+"), sym("rs"), [sym("if"), [sym("!="), sym("x64"), 0n], 16n, 32n]],
                sym("cns"),
                sym("hlen"),
                sym("delta")
              ],
              [
                sym("if"),
                [sym("!="), sym("x64"), 0n],
                [
                  sym("call-void"),
                  "rt_acr_rebase_range",
                  [sym("+"), sym("srsp"), 32n],
                  [sym("+"), sym("srsp"), 40n],
                  sym("cns"),
                  sym("hlen"),
                  sym("delta")
                ]
              ],
              [
                sym("while"),
                [sym("and"), [sym("!="), sym("fp"), 0n], [sym("=="), [sym("and"), sym("fp"), 7n], 0n]],
                [
                  sym("$x9"),
                  [sym("n"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("fp"), 8n]], 0n]],
                  [
                    sym("if"),
                    [sym("and"), [sym(">"), sym("n"), 0n], [sym("<"), sym("n"), 65536n]],
                    [
                      sym("call-void"),
                      "rt_acr_rebase_range",
                      [sym("-"), sym("fp"), [sym("shl"), [sym("+"), sym("n"), 1n], 3n]],
                      [sym("-"), sym("fp"), 8n],
                      sym("cns"),
                      sym("hlen"),
                      sym("delta")
                    ]
                  ]
                ],
                [sym("set!"), sym("fp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n]]
              ],
              [
                sym("call-void"),
                "rt_acr_rebase_range",
                [sym("+"), sym("atc"), 232n],
                [sym("+"), sym("atc"), 264n],
                sym("cns"),
                sym("hlen"),
                sym("delta")
              ],
              [
                sym("call-void"),
                "rt_acr_rebase_range",
                [sym("+"), sym("atc"), 65480n],
                [sym("+"), sym("atc"), 65488n],
                sym("cns"),
                sym("hlen"),
                sym("delta")
              ],
              [
                sym("call-void"),
                "rt_acr_rebase_range",
                [sym("+"), sym("atc"), 69744n],
                [sym("+"), sym("atc"), 69800n],
                sym("cns"),
                sym("hlen"),
                sym("delta")
              ],
              [
                sym("call-void"),
                "rt_acr_rebase_pairs",
                sym("hb"),
                [sym("+"), sym("hb"), sym("hlen")],
                sym("cns"),
                sym("hlen"),
                sym("delta")
              ],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("srsp"), sym("hp_off")]],
                0n,
                sym("cns")
              ]
            ]
          ],
          [
            sym("$x3"),
            [sym("i64->ptr"), sym("blk")],
            0n,
            sym("cls"),
            8n,
            0n,
            16n,
            sym("hlen"),
            24n,
            0n,
            56n,
            [sym("or"), sym("hkey"), [sym("if"), [sym("<"), sym("hc"), 32n], [sym("shl"), 1n, 40n], 0n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n, sym("blk")],
          [sym("ret"), sym("blk")]
        ]
      ]
    ]
  ]];
}

/** Emit frameless leaf local green immediate delivery and dTLB-clean recv-match stash helpers. */
// local
function xaAcrLinksFastMsg(): unknown {
  return [[sym("routine"), "rt_acr_deliver_imm_wake", [[sym("cur_w"), sym("i64")], [sym("mlk"), sym("i64")], [sym("old_rn"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("if"), [sym("!="), sym("old_rn"), 0n], [sym("progn"), xaAcrClPushPubForm(sym("cur_w"), sym("old_rn"), null), [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n], [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("cur_w")], [sym("ret"), 1n]]], [sym("call-void"), "rt_acr_signal_sleeping_peer", sym("cur_w")], [sym("ret"), 1n]], [sym("routine"), "rt_acr_deliver_imm_fast", [[sym("act"), sym("i64")], [sym("payload"), sym("i64")], [sym("cur_w"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("if"), [sym("or"), [sym("=="), sym("cur_w"), 0n], [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_glane_any"]], 0n], 0n], [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0n], 0n], [sym("<="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_max_mbox"]], 0n], 1n], [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 80n], 0n], [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 8n], 0n]], [sym("tailcall"), "rt_acr_deliver_msg", sym("act"), sym("payload"), 1n]], [sym("let"), [[sym("cl_em0"), sym("i64"), 0n]], xaAcrClOwnerEmptyForm(sym("cur_w"), sym("cl_em0")), [sym("if"), [sym("=="), sym("cl_em0"), 0n], [sym("tailcall"), "rt_acr_deliver_msg", sym("act"), sym("payload"), 1n]]], [sym("let"), [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64n]]], [sym("if"), [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 1n], 0n], [sym("tailcall"), "rt_acr_deliver_msg", sym("act"), sym("payload"), 1n]], [sym("let"), [[sym("btc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n]]], [sym("if"), [sym("or"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 88n], 0n], [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n], 4n], [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n], 0n], [sym("and"), [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 112n], 0n], [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 224n], 0n]], [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 144n], 0n], [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n], -2n], [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n], [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 72n]], [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 152n], 0n], [sym("=="), sym("btc"), 0n], [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n], 0n], [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n], 0n], [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("btc"), 122960n]], 0n], 0n]], [sym("progn"), [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n], [sym("tailcall"), "rt_acr_deliver_msg", sym("act"), sym("payload"), 1n]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("btc"), 122960n]], 0n, [sym("xor"), sym("payload"), 3n]], [sym("let"), [[sym("old_rn"), sym("i64"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 80n, sym("act")]]], [sym("if"), [sym("!="), sym("old_rn"), 0n], [sym("tailcall"), "rt_acr_deliver_imm_wake", sym("cur_w"), sym("mlk"), sym("old_rn")]], [sym("let"), [[sym("wake_i"), sym("i64"), [sym("if"), [sym("and"), [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_nappers"]], 0n], 0n], [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n], 0n]], 1n, 0n]]], [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n], [sym("if"), [sym("!="), sym("wake_i"), 0n], [sym("tailcall"), "rt_acr_deliver_imm_wake", sym("cur_w"), 0n, 0n]], [sym("ret"), 1n]]]]]], [sym("routine"), "rt_acr_recv_stash_take", null, sym("->"), [sym("val")], [sym("attrs"), sym("noguard")], [sym("if"), [sym("and"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n], [sym("=="), [sym("and"), [sym("tc-load"), sym("caps-mask")], 32n], 0n]], [sym("tailcall"), "rt_w2p_sb_cap_err_val"]], [sym("if"), [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122968n]], 0n], 0n], [sym("ret"), [null]]], [sym("let"), [[sym("st"), sym("val"), [sym("tc-load"), sym("root-stash")]]], [sym("tc-store"), sym("root-stash"), [null]], [sym("ret"), [sym("if"), [sym("=="), [sym("val->i64"), sym("st")], 0n], [null], sym("st")]]]], [sym("routine"), "rt_acr_recv_stash_put", [[sym("lst"), sym("val")]], sym("->"), [sym("val")], [sym("attrs"), sym("noguard")], [sym("if"), [sym("and"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n], [sym("=="), [sym("and"), [sym("tc-load"), sym("caps-mask")], 32n], 0n]], [sym("tailcall"), "rt_w2p_sb_cap_err_val"]], [sym("let"), [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]], [sym("if"), [sym("!="), [sym("val->i64"), sym("lst")], 7n], [sym("progn"), [sym("if"), [sym("!="), [sym("and"), [sym("val->i64"), sym("lst")], 7n], 1n], [sym("tailcall"), "rt_w2p_err_type_val"]], [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122968n]], 0n, 1n], [sym("let"), [[sym("ad"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]], [sym("if"), [sym(">"), sym("ad"), 0n], [sym("let"), [[sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("lst")], 1n]], [sym("a0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 63424n]], 0n]], [sym("cur_hp"), sym("i64"), [sym("hp-get")]]], [sym("if"), [sym("and"), [sym("u>="), sym("obj"), sym("a0")], [sym("u<"), sym("obj"), sym("cur_hp")]], [sym("let"), [[sym("top"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("tc"), 63424n], [sym("shl"), [sym("-"), sym("ad"), 1n], 5n]]]]], [sym("store"), sym("i64"), sym("top"), 16n, [sym("or"), [sym("load"), sym("i64"), sym("top"), 16n], 1n]]]]]]]]], [sym("if"), [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122968n]], 0n], 0n], [sym("tc-store"), sym("root-stash"), sym("lst")]], [sym("ret"), [null]]]], [sym("routine"), "rt_acr_pool_lock", [[sym("lk"), sym("i64")]], sym("->"), null, [sym("attrs"), sym("noguard")], [sym("let"), [[sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("lk")]]], [sym("if"), [sym("=="), [sym("xchg"), sym("i64"), sym("lp"), 0n, 1n], 0n], [sym("ret")]], [sym("let"), [[sym("sp"), sym("i64"), 0n]], [sym("while"), [sym("=="), 1n, 1n], [sym("while"), [sym("!="), [sym("load-acq"), sym("i64"), sym("lp"), 0n], 0n], [sym("set!"), sym("sp"), [sym("+"), sym("sp"), 1n]], [sym("if"), [sym(">="), sym("sp"), 64n], [sym("progn"), [sym("sys-void"), sym("sched_yield")], [sym("set!"), sym("sp"), 0n]], [sym("spin-hint")]]], [sym("if"), [sym("=="), [sym("xchg"), sym("i64"), sym("lp"), 0n, 1n], 0n], [sym("ret")]]]]]]];
}

/** Emit native-main actor bootstrap and current-actor lookup (shared by xa-acr-rt-core-routines). */
export function xaAcrRtCoreMainActor(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_no_thp_main",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("linux-kernel"),
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 123000n]],
            0n,
            1n
          ],
          [
            sym("if"),
            [
              sym("and"),
              [
                sym("=="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0n],
                0n
              ],
              [sym("!="), [sym("tc-load"), sym("sandbox")], 2n]
            ],
            [
              sym("let*"),
              [
                [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                [
                  sym("rb"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0n]
                ],
                [
                  sym("re"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_end"]], 0n]
                ],
                [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
                [sym("as"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
                [sym("ae"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("rb"), 0n],
                  [sym("=="), sym("rb"), sym("ns")],
                  [sym("u>"), sym("re"), sym("rb")]
                ],
                [sym("sys-void"), sym("madvise"), sym("rb"), [sym("-"), sym("re"), sym("rb")], 15n]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("as"), 1n], 0n],
                [
                  sym("let*"),
                  [
                    [sym("sb"), sym("i64"), [sym("and"), sym("as"), -2n]],
                    [sym("rr"), sym("i64"), [sym("-"), sym("ae"), sym("sb")]]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("rr"), 0n]],
                    [sym("sys-void"), sym("madvise"), sym("os"), sym("rr"), 15n]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("sb"), 0n], [sym("u>"), sym("rr"), 0n]],
                    [sym("sys-void"), sym("madvise"), sym("sb"), sym("rr"), 15n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
                  [sym("sys-void"), sym("madvise"), sym("os"), [sym("-"), sym("oe"), sym("os")], 15n]
                ]
              ]
            ]
          ]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_ensure_main",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("mp"), sym("i64"), [sym("sym-addr"), "acr_main_act"]],
          [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("mp")], 0n]]
        ],
        [sym("if"), [sym("!="), sym("cur"), 0n], [sym("ret"), sym("cur")]],
        [
          sym("let"),
          [[sym("lk"), sym("i64"), [sym("sym-addr"), "acr_main_lock"]]],
          [sym("call-void"), "rt_spin_lock", sym("lk")],
          [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("mp")], 0n]],
          [
            sym("if"),
            [sym("!="), sym("cur"), 0n],
            [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), sym("cur")]]
          ],
          [
            sym("let"),
            [[sym("act"), sym("i64"), [sym("call"), "rt_acr_desc_alloc"]]],
            [
              sym("if"),
              [sym("=="), sym("act"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [sym("call-void"), "rt_gc_oom"],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("let"),
              [[sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]]],
              [sym("store"), sym("i64"), sym("ap"), 0n, 1n],
              [sym("store"), sym("i64"), sym("ap"), 8n, -1n],
              [sym("store"), sym("i64"), sym("ap"), 16n, 7n],
              [sym("store"), sym("i64"), sym("ap"), 32n, 0n],
              [sym("store-rel"), sym("i64"), sym("ap"), 88n, 1n],
              [sym("store"), sym("val"), sym("ap"), 104n, [null]]
            ],
            [
              sym("let"),
              [[sym("tk"), sym("i64"), [sym("tc-load"), sym("thread-kind")]]],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("tk"), 4294967295n], 0n],
                [
                  sym("let"),
                  [
                    [
                      sym("nid"),
                      sym("i64"),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
                    ]
                  ],
                  [sym("tc-store"), sym("thread-kind"), [sym("or"), [sym("shl"), sym("nid"), 32n], 1n]]
                ]
              ]
            ],
            [sym("call-void"), "rt_acr_tbl_insert", sym("act")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mp")], 0n, sym("act")],
            [sym("call-void"), "rt_spin_unlock", sym("lk")],
            [sym("call-void"), "rt_acr_no_thp_main"],
            [
              sym("if"),
              [
                sym("=="),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_msg_cap"]], 0n],
                0n
              ],
              [
                sym("let*"),
                [
                  [sym("mdef"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 1024n, 4096n]],
                  [
                    sym("mcap"),
                    sym("i64"),
                    [
                      sym("call"),
                      "rt_acr_parse_env_u64",
                      [sym("val->i64"), [sym("data"), "acr_d_env_msg_pool_cap"]],
                      23n,
                      sym("mdef"),
                      0n,
                      65536n
                    ]
                  ]
                ],
                [
                  sym("store-rel"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("sym-addr"), "acr_msg_cap"]],
                  0n,
                  [sym("+"), sym("mcap"), 1n]
                ]
              ]
            ],
            [
              sym("if"),
              [
                sym("<="),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_old_pool_cap"]], 0n],
                0n
              ],
              [
                sym("let"),
                [
                  [
                    sym("ocap"),
                    sym("i64"),
                    [
                      sym("call"),
                      "rt_acr_parse_env_u64",
                      [sym("val->i64"), [sym("data"), "acr_d_env_old_pool_cap"]],
                      23n,
                      67108864n,
                      0n,
                      1073741824n
                    ]
                  ]
                ],
                [
                  sym("store-rel"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("sym-addr"), "acr_old_pool_cap"]],
                  0n,
                  [sym("+"), sym("ocap"), 1n]
                ]
              ]
            ],
            [sym("ret"), sym("act")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_current_actor",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("act"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888n]], 0n]
          ]
        ],
        [sym("if"), [sym("!="), sym("act"), 0n], [sym("ret"), sym("act")]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896n]], 0n], 0n],
            [
              sym("and"),
              [sym("!="), [sym("tc-load"), sym("thread-kind")], 0n],
              [sym("!="), [sym("and"), [sym("tc-load"), sym("thread-kind")], 4294967295n], 1n]
            ]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_not_actor"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("tailcall"), "rt_acr_ensure_main"]
      ]
    ]
  ];
}

/** Emit rt_acr_stpl_alloc with mmap outside acr_stpl_lock so 128..256 workers never convoy on first detach. */
export function xaAcrLinksStplAlloc(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_stpl_alloc",
      [[sym("sz"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_stpl_lock"]],
          [sym("r"), sym("i64"), 0n],
          [sym("drop_m"), sym("i64"), 0n]
        ],
        [sym("call-void"), "rt_acr_pool_lock", sym("lk")],
        [
          sym("let"),
          [
            [
              sym("p"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_stpl_ptr"]], 0n]
            ],
            [
              sym("e"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_stpl_end"]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("p"), 0n], [sym("u>"), [sym("+"), sym("p"), sym("sz")], sym("e")]],
            [
              sym("if"),
              [
                sym("<"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_stpl_bytes"]], 0n],
                4194304n
              ],
              [
                sym("progn"),
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [
                  sym("let"),
                  [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 65536n, 3n, 34n, -1n, 0n]]],
                  [sym("if"), [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]], [sym("ret"), 0n]],
                  [sym("call-void"), "rt_acr_pool_lock", sym("lk")],
                  [
                    sym("set!"),
                    sym("p"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_stpl_ptr"]], 0n]
                  ],
                  [
                    sym("set!"),
                    sym("e"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_stpl_end"]], 0n]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("p"), 0n], [sym("u<="), [sym("+"), sym("p"), sym("sz")], sym("e")]],
                    [sym("set!"), sym("drop_m"), sym("m")],
                    [
                      sym("if"),
                      [
                        sym("<"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_stpl_bytes"]], 0n],
                        4194304n
                      ],
                      [
                        sym("progn"),
                        [sym("impl"), [sym("acr-lib"), [sym("call-void"), "rt_acr_lib_track", sym("m"), 65536n]]],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("sym-addr"), "acr_stpl_bytes"]],
                          0n,
                          [
                            sym("+"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_stpl_bytes"]], 0n],
                            65536n
                          ]
                        ],
                        [sym("set!"), sym("p"), sym("m")],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("sym-addr"), "acr_stpl_end"]],
                          0n,
                          [sym("+"), sym("m"), 65536n]
                        ]
                      ],
                      [sym("progn"), [sym("set!"), sym("drop_m"), sym("m")], [sym("set!"), sym("p"), 0n]]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("p"), 0n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("p"), 0n],
            [
              sym("progn"),
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("sym-addr"), "acr_stpl_ptr"]],
                0n,
                [sym("+"), sym("p"), sym("sz")]
              ],
              [sym("set!"), sym("r"), sym("p")]
            ]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("lk")],
        [sym("if"), [sym("!="), sym("drop_m"), 0n], [sym("sys-void"), sym("munmap"), sym("drop_m"), 65536n]],
        [sym("ret"), sym("r")]
      ]
    ]
  ];
}

/** Emit static .data globals for the grown-nursery slab pool, chunk-grow serialization and idle-trim hysteresis. */
export function xaAcrLinksDataIr(acc: unknown): unknown {
  return xaAsm(
    acc,
    label("acr_slab_growing"),
    quadData(0n),
    label("acr_tcp_growing"),
    quadData(0n),
    label("acr_slab_act"),
    quadData(0n),
    label("acr_slab_trim_seen"),
    quadData(0n),
    label("acr_slab_trim_ns"),
    quadData(0n),
    label("acr_cap_act"),
    quadData(0n),
    label("acr_cap_trim_seen"),
    quadData(0n),
    label("acr_cap_trim_ns"),
    quadData(0n),
    label("acr_nur_pool_lock"),
    quadData(0n),
    label("acr_nur_pool_free"),
    quadData(0n),
    quadData(0n),
    quadData(0n),
    quadData(0n),
    label("acr_nur_pool_cnt"),
    quadData(0n),
    quadData(0n),
    quadData(0n),
    quadData(0n),
    label("acr_nur_pool_cap"),
    quadData(0n),
    label("acr_nur_pool_bytes"),
    quadData(0n),
    label("acr_nur_bkt_act"),
    quadData(0n),
    quadData(0n),
    quadData(0n),
    quadData(0n),
    label("acr_nur_bkt_seen"),
    quadData(0n),
    quadData(0n),
    quadData(0n),
    quadData(0n),
    label("acr_nur_bkt_ns"),
    quadData(0n),
    quadData(0n),
    quadData(0n),
    quadData(0n)
  );
}

/** Return the static .data labels emitted by xa-acr-links-data-ir. */
export function xaAcrLinksDataLabels(): unknown {
  return [
    "acr_slab_growing",
    "acr_tcp_growing",
    "acr_slab_act",
    "acr_slab_trim_seen",
    "acr_slab_trim_ns",
    "acr_cap_act",
    "acr_cap_trim_seen",
    "acr_cap_trim_ns",
    "acr_nur_pool_lock",
    "acr_nur_pool_free",
    "acr_nur_pool_cnt",
    "acr_nur_pool_cap",
    "acr_nur_pool_bytes",
    "acr_nur_bkt_act",
    "acr_nur_bkt_seen",
    "acr_nur_bkt_ns"
  ];
}

/** Emit grown-nursery pool allocation and release (32K, 64K, 128K, 256K; lock-free worker mags at TC+130176). */
// local
function xaAcrLinksNurPoolCore(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_nur_bucket",
      [[sym("sz"), sym("i64")]],
      sym("i64"),
      [sym("if"), [sym("=="), sym("sz"), 32768n], [sym("ret"), 0n]],
      [sym("if"), [sym("=="), sym("sz"), 65536n], [sym("ret"), 1n]],
      [sym("if"), [sym("=="), sym("sz"), 131072n], [sym("ret"), 2n]],
      [sym("if"), [sym("=="), sym("sz"), 262144n], [sym("ret"), 3n]],
      [sym("ret"), -1n]
    ],
    [
      sym("routine"),
      "rt_acr_nur_pool_cap",
      null,
      sym("i64"),
      [
        sym("if"),
        [
          sym("<"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nur_pool_cap"]], 0n],
          0n
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("if"),
        [
          sym("<="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_pool_cap"]], 0n],
          0n
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [
          [
            sym("bud"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nur_budget"]], 0n]
          ]
        ],
        [
          sym("ret"),
          [
            sym("if"),
            [sym("<"), sym("bud"), 33554432n],
            33554432n,
            [sym("if"), [sym(">"), sym("bud"), 268435456n], 268435456n, sym("bud")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_nur_pool_reserve",
      [[sym("$x7"), sym("sz"), sym("cap")]],
      sym("i64"),
      [
        sym("let"),
        [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nur_pool_bytes"]]]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("bp"), 0n]]],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("cur"), 0n], [sym("u>"), [sym("+"), sym("cur"), sym("sz")], sym("cap")]],
              [sym("ret"), 0n]
            ],
            [
              sym("let-mv"),
              [[sym("_old"), sym("i64")], [sym("ok"), sym("b1")]],
              [sym("cas"), sym("i64"), sym("bp"), 0n, sym("cur"), [sym("+"), sym("cur"), sym("sz")]],
              [sym("if"), sym("ok"), [sym("ret"), 1n]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_nur_alloc",
      [[sym("sz"), sym("i64")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("b"),
          [sym("call"), "rt_acr_nur_bucket", sym("sz")],
          sym("cap"),
          [sym("if"), [sym(">="), sym("b"), 0n], [sym("call"), "rt_acr_nur_pool_cap"], 0n]
        ],
        [
          sym("$x11"),
          [sym("and"), [sym(">="), sym("b"), 0n], [sym(">"), sym("cap"), 0n]],
          [
            sym("$x9"),
            [sym("mslot"), [sym("call"), "rt_acr_mag_slot", [sym("+"), 130176n, [sym("shl"), sym("b"), 4n]]]],
            [
              sym("if"),
              [sym("!="), sym("mslot"), 0n],
              [
                sym("let"),
                [[sym("hd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mslot")], 0n]]],
                [
                  sym("if"),
                  [sym("!="), sym("hd"), 0n],
                  [
                    sym("progn"),
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("mslot")],
                      0n,
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n]
                    ],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("mslot")],
                      8n,
                      [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mslot")], 8n], 1n]
                    ],
                    [sym("ret"), sym("hd")]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("$x8"),
            [
              sym("lk"),
              [sym("sym-addr"), "acr_nur_pool_lock"],
              sym("fp"),
              [sym("+"), [sym("sym-addr"), "acr_nur_pool_free"], [sym("shl"), sym("b"), 3n]],
              sym("cp"),
              [sym("+"), [sym("sym-addr"), "acr_nur_pool_cnt"], [sym("shl"), sym("b"), 3n]]
            ],
            [
              sym("$x12"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("lk")], 0n, 1n], 0n],
                  [sym("call-void"), "rt_spin_lock", sym("lk")]
                ],
                [
                  sym("let"),
                  [[sym("hd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n]]],
                  [
                    sym("$x11"),
                    [sym("!="), sym("hd"), 0n],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("fp")],
                      0n,
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n]
                    ],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("cp")],
                      0n,
                      [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cp")], 0n], 1n]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("lk")], 0n, 0n],
                    [
                      sym("xadd"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("sym-addr"), "acr_nur_pool_bytes"]],
                      0n,
                      [sym("-"), 0n, sym("sz")]
                    ],
                    [
                      sym("xadd"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_nur_bkt_act"], [sym("shl"), sym("b"), 3n]]],
                      0n,
                      1n
                    ],
                    [sym("ret"), sym("hd")]
                  ]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("lk")], 0n, 0n]
              ]
            ]
          ],
          [
            sym("xadd"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_nur_bkt_act"], [sym("shl"), sym("b"), 3n]]],
            0n,
            1n
          ]
        ],
        [sym("ret"), [sym("sys"), sym("mmap"), 0n, sym("sz"), 3n, 34n, -1n, 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_nur_free",
      [[sym("$x7"), sym("p"), sym("sz")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("or"), [sym("=="), sym("p"), 0n], [sym("<="), sym("sz"), 0n]], [sym("ret")]],
      [
        sym("$x8"),
        [
          sym("b"),
          [sym("call"), "rt_acr_nur_bucket", sym("sz")],
          sym("cap"),
          [sym("if"), [sym(">="), sym("b"), 0n], [sym("call"), "rt_acr_nur_pool_cap"], 0n]
        ],
        [
          sym("if"),
          [sym("and"), [sym(">="), sym("b"), 0n], [sym(">"), sym("cap"), 0n]],
          [
            sym("$x9"),
            [
              sym("mslot"),
              [sym("call"), "rt_acr_mag_slot", [sym("+"), 130176n, [sym("shl"), sym("b"), 4n]]],
              sym("wcap"),
              [sym("shr"), 8n, sym("b")]
            ],
            [
              sym("if"),
              [sym("!="), sym("mslot"), 0n],
              [
                sym("let"),
                [[sym("cnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mslot")], 8n]]],
                [
                  sym("if"),
                  [sym("<"), sym("cnt"), sym("wcap")],
                  [
                    sym("progn"),
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("p")],
                      0n,
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mslot")], 0n]
                    ],
                    [sym("$x3"), [sym("i64->ptr"), sym("mslot")], 0n, sym("p"), 8n, [sym("+"), sym("cnt"), 1n]],
                    [
                      sym("if"),
                      [sym("=="), sym("cnt"), [sym("if"), [sym("=="), sym("b"), 0n], 1n, 0n]],
                      [
                        sym("xadd"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_nur_bkt_act"], [sym("shl"), sym("b"), 3n]]],
                        0n,
                        1n
                      ]
                    ],
                    [sym("ret")]
                  ]
                ]
              ]
            ],
            [
              sym("$x12"),
              [sym("call"), "rt_acr_nur_pool_reserve", sym("sz"), sym("cap")],
              [
                sym("$x8"),
                [
                  sym("lk"),
                  [sym("sym-addr"), "acr_nur_pool_lock"],
                  sym("fp"),
                  [sym("+"), [sym("sym-addr"), "acr_nur_pool_free"], [sym("shl"), sym("b"), 3n]],
                  sym("cp"),
                  [sym("+"), [sym("sym-addr"), "acr_nur_pool_cnt"], [sym("shl"), sym("b"), 3n]]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("lk")], 0n, 1n], 0n],
                  [sym("call-void"), "rt_spin_lock", sym("lk")]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("p")],
                  0n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n, sym("p")],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("cp")],
                  0n,
                  [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cp")], 0n], 1n]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("lk")], 0n, 0n],
                [
                  sym("xadd"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_nur_bkt_act"], [sym("shl"), sym("b"), 3n]]],
                  0n,
                  1n
                ],
                [sym("ret")]
              ]
            ]
          ]
        ],
        [sym("sys-void"), sym("munmap"), sym("p"), sym("sz")],
        [sym("ret")]
      ]
    ]
  ];
}

/** Emit grown-nursery pool idle trimming (250 ms hysteresis) and --lib no-TC drain. */
// local
function xaAcrLinksNurPoolMaint(): unknown {
  return [[
    sym("routine"),
    "rt_acr_nur_keep_floor",
    null,
    sym("i64"),
    [
      sym("let"),
      [
        [
          sym("pcap"),
          sym("i64"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_pool_cap"]], 0n]
        ]
      ],
      [sym("ret"), [sym("if"), [sym("<="), sym("pcap"), 16n], 0n, 2097152n]]
    ]
  ], [
    sym("routine"),
    "rt_acr_nur_bkt_idle",
    [[sym("$x7"), sym("b"), sym("now")]],
    sym("i64"),
    [
      sym("$x8"),
      [
        sym("o"),
        [sym("shl"), sym("b"), 3n],
        sym("act"),
        [
          sym("load-acq"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_nur_bkt_act"], sym("o")]],
          0n
        ],
        sym("sp"),
        [sym("+"), [sym("sym-addr"), "acr_nur_bkt_seen"], sym("o")],
        sym("tp"),
        [sym("+"), [sym("sym-addr"), "acr_nur_bkt_ns"], sym("o")],
        sym("ts"),
        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("tp")], 0n]
      ],
      [sym("if"), [sym("<="), sym("now"), 0n], [sym("ret"), 1n]],
      [
        sym("if"),
        [
          sym("or"),
          [sym("=="), sym("ts"), 0n],
          [sym("!="), sym("act"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n]]
        ],
        [
          sym("progn"),
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n, sym("act")],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("tp")], 0n, sym("now")],
          [sym("ret"), 0n]
        ]
      ],
      [sym("ret"), [sym("if"), [sym(">="), [sym("-"), sym("now"), sym("ts")], 250000000n], 1n, 0n]]
    ]
  ], [
    sym("routine"),
    "rt_acr_nur_trim_due",
    null,
    sym("i64"),
    [
      sym("$x9"),
      [
        sym("keep_b"),
        [sym("call"), "rt_acr_nur_keep_floor"],
        sym("bytes"),
        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nur_pool_bytes"]], 0n]
      ],
      [sym("if"), [sym("=="), sym("keep_b"), 0n], [sym("ret"), 0n]],
      [
        sym("$x9"),
        [sym("b"), 0n, sym("ts"), 0n],
        [
          sym("while"),
          [sym("<"), sym("b"), 4n],
          [
            sym("$x9"),
            [
              sym("bt"),
              [
                sym("load-acq"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_nur_bkt_ns"], [sym("shl"), sym("b"), 3n]]],
                0n
              ],
              sym("ms"),
              [sym("call"), "rt_acr_mag_slot", [sym("+"), 130176n, [sym("shl"), sym("b"), 4n]]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("bt"), 0n],
                [sym("or"), [sym("=="), sym("ts"), 0n], [sym("<"), sym("bt"), sym("ts")]],
                [
                  sym("or"),
                  [
                    sym("and"),
                    [sym(">"), sym("bytes"), sym("keep_b")],
                    [
                      sym("!="),
                      [
                        sym("load-acq"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_nur_pool_cnt"], [sym("shl"), sym("b"), 3n]]],
                        0n
                      ],
                      0n
                    ]
                  ],
                  [
                    sym("and"),
                    [sym("!="), sym("ms"), 0n],
                    [
                      sym(">"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ms")], 8n],
                      [sym("if"), [sym("=="), sym("b"), 0n], 1n, 0n]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("ts"), sym("bt")]
            ]
          ],
          [sym("set!"), sym("b"), [sym("+"), sym("b"), 1n]]
        ],
        [sym("if"), [sym("=="), sym("ts"), 0n], [sym("ret"), 0n]],
        [
          sym("let"),
          [
            [sym("now"), sym("i64"), [sym("call"), "rt_acr_now_ns"]],
            [sym("due"), sym("i64"), [sym("+"), sym("ts"), 251000000n]]
          ],
          [sym("if"), [sym("<="), sym("now"), 0n], [sym("ret"), 0n]],
          [
            sym("ret"),
            [sym("if"), [sym(">"), sym("due"), sym("now")], sym("due"), [sym("+"), sym("now"), 10000000n]]
          ]
        ]
      ]
    ]
  ], [sym("routine"), "rt_acr_nur_pool_trim_idle", [[sym("$x7"), sym("w"), sym("wseq_s"), sym("dl"), sym("epfd")]], sym("->"), null, [sym("attrs"), sym("noguard")], [
    sym("$x8"),
    [
      sym("keep_b"),
      [sym("call"), "rt_acr_nur_keep_floor"],
      sym("ba"),
      [sym("sym-addr"), "acr_nur_pool_bytes"],
      sym("lk"),
      [sym("sym-addr"), "acr_nur_pool_lock"],
      sym("now"),
      0n
    ],
    [
      sym("$x11"),
      [
        sym("and"),
        [sym("!="), sym("keep_b"), 0n],
        [sym("<="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ba")], 0n], sym("keep_b")]
      ],
      [
        sym("$x12"),
        sym("w"),
        [
          sym("$x9"),
          [sym("has_m"), 0n, sym("bm"), 0n],
          [
            sym("while"),
            [sym("<"), sym("bm"), 4n],
            [
              sym("$x15"),
              [
                sym(">"),
                [
                  sym("$x6"),
                  [
                    sym("+"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n],
                    [sym("+"), 130176n, [sym("shl"), sym("bm"), 4n]]
                  ],
                  8n
                ],
                [sym("if"), [sym("=="), sym("bm"), 0n], 1n, 0n]
              ],
              sym("has_m"),
              1n
            ],
            [sym("$x23"), sym("bm"), 1n]
          ],
          [sym("$x13"), sym("has_m"), [sym("ret")]]
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("if"),
      [sym("!="), sym("keep_b"), 0n],
      [sym("set!"), sym("now"), [sym("call"), "rt_acr_now_ns"]]
    ],
    [
      sym("if"),
      [
        sym("and"),
        [sym("!="), sym("w"), 0n],
        [sym("or"), [sym("=="), sym("keep_b"), 0n], [sym("!="), sym("now"), 0n]]
      ],
      [
        sym("let"),
        [[sym("b"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("b"), 4n],
          [
            sym("$x9"),
            [
              sym("mslot"),
              [
                sym("+"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n],
                [sym("+"), 130176n, [sym("shl"), sym("b"), 4n]]
              ],
              sym("sz"),
              [sym("shl"), 32768n, sym("b")],
              sym("mkeep"),
              [sym("if"), [sym("or"), [sym("=="), sym("keep_b"), 0n], [sym(">"), sym("b"), 0n]], 0n, 1n]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mslot")], 8n], sym("mkeep")],
                [
                  sym("or"),
                  [sym("=="), sym("keep_b"), 0n],
                  [sym("!="), [sym("call"), "rt_acr_nur_bkt_idle", sym("b"), sym("now")], 0n]
                ]
              ],
              [
                sym("while"),
                [
                  sym("and"),
                  [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mslot")], 8n], sym("mkeep")],
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mslot")], 0n], 0n],
                  [
                    sym("=="),
                    [sym("call"), "rt_acr_slab_reclaim_yield", sym("w"), sym("wseq_s"), sym("dl"), sym("epfd")],
                    0n
                  ]
                ],
                [
                  sym("$x8"),
                  [
                    sym("hd"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mslot")], 0n],
                    sym("nx"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n]
                  ],
                  [
                    sym("$x3"),
                    [sym("i64->ptr"), sym("mslot")],
                    0n,
                    sym("nx"),
                    8n,
                    [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mslot")], 8n], 1n]
                  ],
                  [sym("sys-void"), sym("munmap"), sym("hd"), sym("sz")]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("b"), [sym("+"), sym("b"), 1n]]
        ]
      ]
    ],
    [
      sym("while"),
      [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ba")], 0n], sym("keep_b")],
      [
        sym("if"),
        [
          sym("and"),
          [sym("!="), sym("w"), 0n],
          [
            sym("!="),
            [sym("call"), "rt_acr_slab_reclaim_yield", sym("w"), sym("wseq_s"), sym("dl"), sym("epfd")],
            0n
          ]
        ],
        [sym("ret")]
      ],
      [
        sym("$x9"),
        [sym("b"), 3n, sym("popped"), 0n],
        [
          sym("while"),
          [sym(">="), sym("b"), 0n],
          [
            sym("$x8"),
            [
              sym("sz"),
              [sym("shl"), 32768n, sym("b")],
              sym("fp"),
              [sym("+"), [sym("sym-addr"), "acr_nur_pool_free"], [sym("shl"), sym("b"), 3n]],
              sym("cp"),
              [sym("+"), [sym("sym-addr"), "acr_nur_pool_cnt"], [sym("shl"), sym("b"), 3n]],
              sym("batch"),
              0n,
              sym("n"),
              0n
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n], 0n],
                [
                  sym("or"),
                  [sym("=="), sym("keep_b"), 0n],
                  [sym("!="), [sym("call"), "rt_acr_nur_bkt_idle", sym("b"), sym("now")], 0n]
                ]
              ],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("lk")], 0n, 1n], 0n],
                  [sym("call-void"), "rt_spin_lock", sym("lk")]
                ],
                [
                  sym("$x9"),
                  [
                    sym("cur_b"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ba")], 0n],
                    sym("cur"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n],
                    sym("cnt"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cp")], 0n]
                  ],
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("=="), sym("w"), 0n],
                      [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 32n], sym("wseq_s")]
                    ],
                    [
                      sym("while"),
                      [
                        sym("and"),
                        [sym(">"), sym("cur_b"), sym("keep_b")],
                        [sym("!="), sym("cur"), 0n],
                        [sym("<"), sym("n"), 8n]
                      ],
                      [
                        sym("let"),
                        [[sym("nx"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, sym("batch")],
                        [sym("set!"), sym("batch"), sym("cur")],
                        [sym("set!"), sym("cur"), sym("nx")],
                        [sym("set!"), sym("cnt"), [sym("-"), sym("cnt"), 1n]],
                        [sym("set!"), sym("cur_b"), [sym("-"), sym("cur_b"), sym("sz")]],
                        [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
                      ]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n, sym("cur")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cp")], 0n, sym("cnt")]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("lk")], 0n, 0n],
                [
                  sym("$x11"),
                  [sym(">"), sym("n"), 0n],
                  [
                    sym("xadd"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("ba")],
                    0n,
                    [sym("-"), 0n, [sym("*"), sym("n"), sym("sz")]]
                  ],
                  [sym("set!"), sym("popped"), [sym("+"), sym("popped"), sym("n")]],
                  [
                    sym("while"),
                    [sym("!="), sym("batch"), 0n],
                    [
                      sym("let"),
                      [[sym("nx"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("batch")], 0n]]],
                      [sym("sys-void"), sym("munmap"), sym("batch"), sym("sz")],
                      [sym("set!"), sym("batch"), sym("nx")]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("b"), [sym("-"), sym("b"), 1n]]
        ],
        [sym("if"), [sym("=="), sym("popped"), 0n], [sym("ret")]]
      ]
    ]
  ]], [
    sym("routine"),
    "rt_acr_nur_pool_drain",
    null,
    sym("->"),
    null,
    [sym("attrs"), sym("noguard"), sym("no-tc")],
    [
      sym("let*"),
      [
        [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nur_pool_lock"]]],
        [
          sym("$x2"),
          sym("fbase"),
          [sym("sym-addr"), "acr_nur_pool_free"],
          sym("cbase"),
          [sym("sym-addr"), "acr_nur_pool_cnt"],
          sym("hds"),
          [sym("ptr->i64"), [sym("alloca"), 32n]],
          sym("b"),
          0n
        ]
      ],
      [
        sym("while"),
        [sym("!="), [sym("xchg"), sym("i64"), sym("lp"), 0n, 1n], 0n],
        [sym("while"), [sym("!="), [sym("load-acq"), sym("i64"), sym("lp"), 0n], 0n], [sym("spin-hint")]]
      ],
      [
        sym("while"),
        [sym("<"), sym("b"), 4n],
        [
          sym("storex"),
          sym("i64"),
          [sym("i64->ptr"), sym("hds")],
          sym("b"),
          8n,
          0n,
          [
            sym("load"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("fbase"), [sym("shl"), sym("b"), 3n]]],
            0n
          ]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("fbase"), [sym("shl"), sym("b"), 3n]]],
          0n,
          0n
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("cbase"), [sym("shl"), sym("b"), 3n]]],
          0n,
          0n
        ],
        [
          sym("store-rel"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_nur_bkt_seen"], [sym("shl"), sym("b"), 3n]]],
          0n,
          [
            sym("load-acq"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_nur_bkt_act"], [sym("shl"), sym("b"), 3n]]],
            0n
          ]
        ],
        [
          sym("store-rel"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_nur_bkt_ns"], [sym("shl"), sym("b"), 3n]]],
          0n,
          0n
        ],
        [sym("set!"), sym("b"), [sym("+"), sym("b"), 1n]]
      ],
      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nur_pool_bytes"]], 0n, 0n],
      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nur_pool_cap"]], 0n, -1n],
      [sym("store-rel"), sym("i64"), sym("lp"), 0n, 0n],
      [sym("set!"), sym("b"), 0n],
      [
        sym("while"),
        [sym("<"), sym("b"), 4n],
        [
          sym("$x9"),
          [
            sym("cur"),
            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("hds")], sym("b"), 8n, 0n],
            sym("sz"),
            [sym("shl"), 32768n, sym("b")]
          ],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("let"),
              [[sym("nx"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
              [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("sz")],
              [sym("set!"), sym("cur"), sym("nx")]
            ]
          ]
        ],
        [sym("set!"), sym("b"), [sym("+"), sym("b"), 1n]]
      ],
      [sym("ret")]
    ]
  ]];
}

/** Emit idle-trim hysteresis for slab slots/TC batches (20 ms), capture blocks (250 ms), and combined trim deadline. */
// local
function xaAcrLinksSlabHyst(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_slab_trim_ready",
      null,
      sym("i64"),
      [
        sym("if"),
        [
          sym("<="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_pool_cap"]], 0n],
          16n
        ],
        [sym("ret"), 1n]
      ],
      [
        sym("$x9"),
        [
          sym("act"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_act"]], 0n],
          sym("now"),
          [sym("call"), "rt_acr_now_ns"],
          sym("ts"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_trim_ns"]], 0n]
        ],
        [sym("if"), [sym("<="), sym("now"), 0n], [sym("ret"), 1n]],
        [
          sym("$x11"),
          [
            sym("or"),
            [sym("=="), sym("ts"), 0n],
            [
              sym("!="),
              sym("act"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_trim_seen"]], 0n]
            ]
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_trim_seen"]],
            0n,
            sym("act")
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_trim_ns"]],
            0n,
            sym("now")
          ],
          [sym("ret"), 0n]
        ],
        [sym("ret"), [sym("if"), [sym(">="), [sym("-"), sym("now"), sym("ts")], 20000000n], 1n, 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_slab_trim_due",
      null,
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("pcap"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_pool_cap"]], 0n],
          sym("nw"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0n],
          sym("keep"),
          [
            sym("if"),
            [sym("<="), sym("pcap"), 16n],
            0n,
            [sym("if"), [sym(">"), sym("nw"), 16n], [sym("shl"), sym("nw"), 2n], 64n]
          ],
          sym("ts"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_trim_ns"]], 0n]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("ts"), 0n], [sym("<="), sym("pcap"), 16n]],
          [sym("ret"), 0n]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [
              sym("<="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_warm_count"]], 0n],
              sym("keep")
            ],
            [
              sym("=="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_batches"]], 0n],
              0n
            ]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("$x9"),
          [sym("now"), [sym("call"), "rt_acr_now_ns"], sym("due"), [sym("+"), sym("ts"), 21000000n]],
          [sym("if"), [sym("<="), sym("now"), 0n], [sym("ret"), 0n]],
          [
            sym("ret"),
            [sym("if"), [sym(">"), sym("due"), sym("now")], sym("due"), [sym("+"), sym("now"), 10000000n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_cap_trim_ready",
      null,
      sym("i64"),
      [
        sym("if"),
        [
          sym("<="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_pool_cap"]], 0n],
          16n
        ],
        [sym("ret"), 1n]
      ],
      [
        sym("$x9"),
        [
          sym("act"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_cap_act"]], 0n],
          sym("now"),
          [sym("call"), "rt_acr_now_ns"],
          sym("ts"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_cap_trim_ns"]], 0n]
        ],
        [sym("if"), [sym("<="), sym("now"), 0n], [sym("ret"), 1n]],
        [
          sym("$x11"),
          [
            sym("or"),
            [sym("=="), sym("ts"), 0n],
            [
              sym("!="),
              sym("act"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_cap_trim_seen"]], 0n]
            ]
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_cap_trim_seen"]],
            0n,
            sym("act")
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_cap_trim_ns"]],
            0n,
            sym("now")
          ],
          [sym("ret"), 0n]
        ],
        [sym("ret"), [sym("if"), [sym(">="), [sym("-"), sym("now"), sym("ts")], 250000000n], 1n, 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_cap_trim_due",
      null,
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("pcap"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_pool_cap"]], 0n],
          sym("ts"),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_cap_trim_ns"]], 0n],
          sym("ms"),
          [sym("call"), "rt_acr_mag_slot", 127520n]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("ts"), 0n], [sym("<="), sym("pcap"), 16n]],
          [sym("ret"), 0n]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [
              sym("<="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_cap_cnt"]], 0n],
              4n
            ],
            [
              sym("or"),
              [sym("=="), sym("ms"), 0n],
              [sym("<="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ms")], 8n], 4n]
            ]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("let"),
          [
            [sym("now"), sym("i64"), [sym("call"), "rt_acr_now_ns"]],
            [sym("due"), sym("i64"), [sym("+"), sym("ts"), 251000000n]]
          ],
          [sym("if"), [sym("<="), sym("now"), 0n], [sym("ret"), 0n]],
          [
            sym("ret"),
            [sym("if"), [sym(">"), sym("due"), sym("now")], sym("due"), [sym("+"), sym("now"), 10000000n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_all_trim_due",
      null,
      sym("i64"),
      [
        sym("$x9"),
        [
          sym("best"),
          [sym("call"), "rt_acr_msg_trim_due"],
          sym("d1"),
          [sym("call"), "rt_acr_old_trim_due"],
          sym("d2"),
          [sym("call"), "rt_acr_nur_trim_due"],
          sym("d3"),
          [sym("call"), "rt_acr_slab_trim_due"],
          sym("d4"),
          [sym("call"), "rt_acr_cap_trim_due"]
        ],
        [
          sym("$x15"),
          [
            sym("and"),
            [sym(">"), sym("d1"), 0n],
            [sym("or"), [sym("=="), sym("best"), 0n], [sym("<"), sym("d1"), sym("best")]]
          ],
          sym("best"),
          sym("d1")
        ],
        [
          sym("$x15"),
          [
            sym("and"),
            [sym(">"), sym("d2"), 0n],
            [sym("or"), [sym("=="), sym("best"), 0n], [sym("<"), sym("d2"), sym("best")]]
          ],
          sym("best"),
          sym("d2")
        ],
        [
          sym("$x15"),
          [
            sym("and"),
            [sym(">"), sym("d3"), 0n],
            [sym("or"), [sym("=="), sym("best"), 0n], [sym("<"), sym("d3"), sym("best")]]
          ],
          sym("best"),
          sym("d3")
        ],
        [
          sym("$x15"),
          [
            sym("and"),
            [sym(">"), sym("d4"), 0n],
            [sym("or"), [sym("=="), sym("best"), 0n], [sym("<"), sym("d4"), sym("best")]]
          ],
          sym("best"),
          sym("d4")
        ],
        [sym("ret"), sym("best")]
      ]
    ]
  ];
}

/** Return the shared lock-free Treiber MPSC inbox CAS push form (sets res_sym to 1 on 0->non-empty, 2 otherwise). */
// local
function xaAcrLinksInboxPushForm(stc_sym: unknown, act_sym: unknown, ld_sym: unknown, res_sym: unknown): unknown {
  return [sym("progn"), [sym("if"), [sym("!="), ld_sym, 0n], [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), stc_sym, 130312n]], 0n, ld_sym]], [sym("let*"), [[sym("hp"), sym("i64"), [sym("+"), stc_sym, 130304n]], [sym("old"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n]]], [sym("while"), [sym("=="), 1n, 1n], [sym("store"), sym("i64"), [sym("i64->ptr"), act_sym], 56n, sym("old")], [sym("let-mv"), [[sym("seen"), sym("i64")], [sym("ok"), sym("b1")]], [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n, sym("old"), act_sym], [sym("if"), sym("ok"), [sym("progn"), [sym("set!"), res_sym, [sym("if"), [sym("=="), sym("old"), 0n], 1n, 2n]], [sym("break")]]], [sym("spin-hint")], [sym("set!"), sym("old"), sym("seen")]]]]];
}

/** Emit lock-free intrusive MPSC remote inbox push, wake, owner drain, and work-stealing routines (sched TC +130304/+130312). */
// local
function xaAcrLinksInboxCore(): unknown {
  return [[sym("routine"), "rt_acr_inbox_push", [[sym("w"), sym("i64")], [sym("act"), sym("i64")], [sym("ld"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("let"), [[sym("stc"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n]], [sym("ires"), sym("i64"), -1n]], [sym("if"), [sym("=="), sym("stc"), 0n], [sym("ret"), -1n]], xaAcrLinksInboxPushForm(sym("stc"), sym("act"), sym("ld"), sym("ires")), [sym("ret"), sym("ires")]]], [sym("routine"), "rt_acr_inbox_wake", [[sym("w"), sym("i64")], [sym("ires"), sym("i64")]], sym("->"), null, [sym("attrs"), sym("noguard")], [sym("if"), [sym("<="), sym("ires"), 0n], [sym("ret")]], [sym("fence")], [sym("let"), [[sym("need"), sym("i64"), 0n]], [sym("if"), [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 176n], 0n], [sym("set!"), sym("need"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]]], [sym("if"), [sym("!="), sym("need"), 0n], [sym("progn"), [sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("need")], [sym("ret")]]], [sym("if"), [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n], 0n], [sym("call-void"), "rt_acr_signal_sleeping_peer", sym("w")]]]], [sym("routine"), "rt_acr_inbox_drain", [[sym("w"), sym("i64")], [sym("tc"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("let"), [[sym("hp"), sym("i64"), [sym("+"), sym("tc"), 130304n]]], [sym("if"), [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n], 0n], [sym("ret"), 0n]], [sym("let"), [[sym("raw"), sym("i64"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("hp")], 0n, 0n]]], [sym("if"), [sym("=="), sym("raw"), 0n], [sym("ret"), 0n]], [sym("if"), [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 130312n]], 0n], 0n], [sym("let"), [[sym("ld"), sym("i64"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 130312n]], 0n, 0n]]], [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 127576n]], 0n, [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 127576n]], 0n], sym("ld")]]]], [sym("let"), [[sym("prev"), sym("i64"), 0n], [sym("p"), sym("i64"), sym("raw")], [sym("cnt"), sym("i64"), 0n]], [sym("while"), [sym("!="), sym("p"), 0n], [sym("let"), [[sym("nx"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 56n]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 56n, sym("prev")], [sym("set!"), sym("prev"), sym("p")], [sym("set!"), sym("p"), sym("nx")], [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]]]], [sym("let*"), [[sym("first"), sym("i64"), sym("prev")], [sym("rest"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("first")], 56n]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("first")], 56n, 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("first")], 16n, 1n], [sym("if"), [sym("=="), sym("rest"), 0n], [sym("progn"), [sym("if"), [sym("and"), [sym("<="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 128064n]], 0n], [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 128072n]], 0n]], [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 152n], 0n]], [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("w")], 160n, 1n]], [sym("ret"), sym("first")]]], [sym("let*"), [[sym("cl_b"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 128064n]], 0n]], [sym("cl_t"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 128072n]], 0n]]], [sym("if"), [sym("<"), [sym("-"), 256n, [sym("-"), sym("cl_b"), sym("cl_t")]], [sym("-"), sym("cnt"), 1n]], [sym("progn"), [sym("set!"), sym("cl_t"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 127936n]], 0n]], [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 128072n]], 0n, sym("cl_t")]]], [sym("let"), [[sym("room"), sym("i64"), [sym("-"), 256n, [sym("-"), sym("cl_b"), sym("cl_t")]]], [sym("pushed"), sym("i64"), 0n]], [sym("while"), [sym("and"), [sym("!="), sym("rest"), 0n], [sym("<"), sym("pushed"), sym("room")]], [sym("let"), [[sym("nx2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rest")], 56n]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rest")], 56n, 0n], [sym("storex"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 128128n]], [sym("and"), [sym("+"), sym("cl_b"), sym("pushed")], 255n], 8n, 0n, sym("rest")], [sym("set!"), sym("pushed"), [sym("+"), sym("pushed"), 1n]], [sym("set!"), sym("rest"), sym("nx2")]]], [sym("if"), [sym(">"), sym("pushed"), 0n], [sym("let"), [[sym("nb"), sym("i64"), [sym("+"), sym("cl_b"), sym("pushed")]]], [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 128064n]], 0n, sym("nb")], [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 128000n]], 0n, sym("nb")]]]]], [sym("if"), [sym("!="), sym("rest"), 0n], [sym("let"), [[sym("rtail"), sym("i64"), sym("rest")], [sym("rcnt"), sym("i64"), 1n]], [sym("while"), [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rtail")], 56n], 0n], [sym("set!"), sym("rtail"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rtail")], 56n]], [sym("set!"), sym("rcnt"), [sym("+"), sym("rcnt"), 1n]]], [sym("if"), [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, 1n], 0n], [sym("call-void"), "rt_spin_lock", sym("w")]], [sym("let"), [[sym("tl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]]], [sym("if"), [sym("=="), sym("tl"), 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n, sym("rest")], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tl")], 56n, sym("rest")]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n, sym("rtail")], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 152n, [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 152n], sym("rcnt")]]], [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, 0n]]], [sym("fence")], [sym("if"), [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n], 0n], [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]], [sym("ret"), sym("first")]]]]]], [sym("routine"), "rt_acr_inbox_steal", [[sym("w"), sym("i64")], [sym("wid"), sym("i64")], [sym("victim"), sym("i64")], [sym("v_stc"), sym("i64")], [sym("snap"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("let"), [[sym("raw"), sym("i64"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("v_stc"), 130304n]], 0n, 0n]]], [sym("if"), [sym("=="), sym("raw"), 0n], [sym("ret"), 0n]], [sym("let"), [[sym("prev"), sym("i64"), 0n], [sym("p"), sym("i64"), sym("raw")], [sym("got"), sym("i64"), 0n]], [sym("while"), [sym("!="), sym("p"), 0n], [sym("let"), [[sym("nx"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 56n]]], [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n, sym("wid")], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 56n, sym("prev")], [sym("set!"), sym("prev"), sym("p")], [sym("set!"), sym("p"), sym("nx")], [sym("set!"), sym("got"), [sym("+"), sym("got"), 1n]]]], [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("v_stc"), 127944n]], 0n, sym("got")], [sym("let"), [[sym("ldp"), sym("i64"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n], 127576n]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ldp")], 0n, [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ldp")], 0n], sym("got")]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("snap")], 8n, 0n], [sym("let*"), [[sym("first"), sym("i64"), sym("prev")], [sym("rest"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("first")], 56n]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("first")], 56n, 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("first")], 16n, 1n], [sym("while"), [sym("!="), sym("rest"), 0n], [sym("let"), [[sym("nx2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rest")], 56n]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rest")], 56n, 0n], xaAcrClPushPubForm(sym("w"), sym("rest"), null), [sym("set!"), sym("rest"), sym("nx2")]]], [sym("if"), [sym(">"), sym("got"), 1n], [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]], [sym("ret"), sym("first")]]]]]];
}

/** Emit lock-free remote delivery wake and spawn enqueue helpers using the MPSC remote inbox. */
// local
function xaAcrLinksInboxOps(): unknown {
  return [[sym("routine"), "rt_acr_deliver_remote_lf", [[sym("act"), sym("i64")], [sym("mlk"), sym("i64")], [sym("w"), sym("i64")], [sym("cur_w"), sym("i64")], [sym("cur_act"), sym("i64")], [sym("can_direct"), sym("i64")], [sym("payload"), sym("i64")], [sym("offload"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("let"), [[sym("steal_en"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_steal_enabled"]], 0n]], [sym("tw"), sym("i64"), sym("w")], [sym("ld"), sym("i64"), 0n]], [sym("if"), [sym("and"), [sym("=="), sym("offload"), 0n], [sym("!="), sym("cur_act"), 0n], [sym("!="), sym("cur_w"), 0n], [sym("!="), sym("steal_en"), 0n], [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 80n], 0n], [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 8n], 0n]], [sym("let"), [[sym("cl_em"), sym("i64"), 0n], [sym("w_stc"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 48n]]], xaAcrClOwnerEmptyForm(sym("cur_w"), sym("cl_em")), [sym("if"), [sym("and"), [sym("!="), sym("cl_em"), 0n], [sym("!="), sym("w_stc"), 0n]], [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n], [sym("if"), [sym("!="), sym("can_direct"), 0n], [sym("let"), [[sym("btc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n]]], [sym("if"), [sym("and"), [sym("!="), sym("btc"), 0n], [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n], 0n], [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n], 0n], [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("btc"), 122960n]], 0n], 0n]], [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("btc"), 122960n]], 0n, [sym("xor"), sym("payload"), 3n]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 200n, 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n, 0n]]]]], [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n, [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 72n]], [sym("let"), [[sym("ldp"), sym("i64"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 48n], 127576n]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ldp")], 0n, [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ldp")], 0n], 1n]]], [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w_stc"), 127944n]], 0n, 1n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 56n, 0n], [sym("let"), [[sym("old_rn"), sym("i64"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 80n, sym("act")]]], [sym("if"), [sym("!="), sym("old_rn"), 0n], xaAcrClPushPubForm(sym("cur_w"), sym("old_rn"), null)], [sym("let"), [[sym("wake_i"), sym("i64"), [sym("if"), [sym("and"), [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_nappers"]], 0n], 0n], [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n], 0n]], 1n, 0n]]], [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n], [sym("if"), [sym("!="), sym("old_rn"), 0n], [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("cur_w")], [sym("if"), [sym("!="), sym("wake_i"), 0n], [sym("call-void"), "rt_acr_signal_sleeping_peer", sym("cur_w")]]], [sym("ret"), 1n]]]]]]], [sym("let"), [[sym("tstc"), sym("i64"), 0n]], [sym("if"), [sym("!="), sym("offload"), 0n], [sym("let*"), [[sym("nw"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0n]], [sym("warr"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]]], [sym("if"), [sym("<="), sym("nw"), 1n], [sym("ret"), 0n]], [sym("let*"), [[sym("cidx"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 72n]], [sym("aid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0n]], [sym("nmask"), sym("i64"), [sym("-"), sym("nw"), 1n]], [sym("r"), sym("i64"), [sym("and"), sym("aid"), sym("nmask")]], [sym("oidx"), sym("i64"), [sym("if"), [sym("=="), [sym("and"), sym("nw"), sym("nmask")], 0n], [sym("if"), [sym("=="), sym("r"), sym("cidx")], [sym("and"), [sym("+"), sym("r"), 1n], sym("nmask")], sym("r")], [sym("urem"), [sym("+"), [sym("+"), sym("cidx"), 1n], [sym("urem"), sym("aid"), sym("nmask")]], sym("nw")]]]], [sym("set!"), sym("tw"), [sym("+"), sym("warr"), [sym("*"), sym("oidx"), 192n]]], [sym("set!"), sym("tstc"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("tw")], 48n]], [sym("if"), [sym("=="), sym("tstc"), 0n], [sym("ret"), 0n]], [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 8n, sym("oidx")], [sym("let"), [[sym("ldp"), sym("i64"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 48n], 127576n]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ldp")], 0n, [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ldp")], 0n], 1n]]], [sym("set!"), sym("ld"), 1n]]], [sym("progn"), [sym("set!"), sym("tstc"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("tw")], 48n]], [sym("if"), [sym("=="), sym("tstc"), 0n], [sym("ret"), 0n]]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n], [sym("if"), [sym("!="), sym("can_direct"), 0n], [sym("let"), [[sym("btc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n]]], [sym("if"), [sym("and"), [sym("!="), sym("btc"), 0n], [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n], 0n], [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248n], 0n], [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("btc"), 122960n]], 0n], 0n]], [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("btc"), 122960n]], 0n, [sym("xor"), sym("payload"), 3n]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 200n, 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 168n, 0n]]]]], [sym("let"), [[sym("ir"), sym("i64"), 0n]], xaAcrLinksInboxPushForm(sym("tstc"), sym("act"), sym("ld"), sym("ir")), [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0n, 0n], [sym("fence")], [sym("let"), [[sym("need"), sym("i64"), 0n]], [sym("if"), [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("tw")], 176n], 0n], [sym("set!"), sym("need"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("tw")]]], [sym("if"), [sym("!="), sym("need"), 0n], [sym("call-void"), "rt_acr_signal_worker", sym("tw"), sym("need")], [sym("if"), [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n], 0n], [sym("call-void"), "rt_acr_signal_sleeping_peer", sym("tw")]]]], [sym("ret"), 1n]]]]], [sym("routine"), "rt_acr_spawn_enqueue", [[sym("w"), sym("i64")], [sym("cur_w"), sym("i64")], [sym("act"), sym("i64")]], sym("->"), null, [sym("attrs"), sym("noguard")], [sym("if"), [sym("and"), [sym("!="), sym("cur_w"), 0n], [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0n], 0n]], [sym("if"), [sym("=="), sym("w"), sym("cur_w")], [sym("let"), [[sym("ldp"), sym("i64"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 48n], 127576n]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ldp")], 0n, [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ldp")], 0n], 1n]], xaAcrClPushPubForm(sym("cur_w"), sym("act"), null), [sym("let"), [[sym("ql_s"), sym("i64"), 0n]], xaAcrClLenSetForm(sym("cur_w"), sym("ql_s")), [sym("if"), [sym("or"), [sym("=="), sym("ql_s"), 1n], [sym("=="), sym("ql_s"), 2n], [sym("and"), [sym(">="), sym("ql_s"), 256n], [sym("=="), [sym("and"), sym("ql_s"), 255n], 0n]]], [sym("progn"), [sym("fence")], [sym("if"), [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n], 0n], [sym("call-void"), "rt_acr_signal_sleeping_peer", sym("cur_w")]]]]], [sym("ret")]], [sym("let"), [[sym("ir"), sym("i64"), [sym("call"), "rt_acr_inbox_push", sym("w"), sym("act"), 1n]]], [sym("if"), [sym(">"), sym("ir"), 0n], [sym("progn"), [sym("call-void"), "rt_acr_inbox_wake", sym("w"), sym("ir")], [sym("ret")]]]]]], [sym("if"), [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, 1n], 0n], [sym("call-void"), "rt_spin_lock", sym("w")]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 56n, [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 56n], 1n]], [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")], [sym("let"), [[sym("sim_main"), sym("b1"), [sym("and"), [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0n], 0n], [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122888n]], 0n], 0n], [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_started"]], 0n], 0n]]], [sym("ql"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 152n]]], [sym("let"), [[sym("wake"), sym("i64"), [sym("if"), [sym("or"), sym("sim_main"), [sym("=="), sym("w"), sym("cur_w")], [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 176n], 0n]], 0n, [sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]]]], [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 0n, 0n], [sym("if"), [sym("!="), sym("wake"), 0n], [sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("wake")]], [sym("if"), [sym("and"), [sym("or"), [sym(">"), sym("ql"), 1n], [sym("=="), sym("wake"), 0n]], [sym("or"), [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0n], 0n], [sym("if"), [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0n], 256n], [sym("or"), [sym("<="), sym("ql"), 2n], [sym("=="), [sym("and"), sym("ql"), 255n], 0n]], [sym("or"), [sym("<="), sym("ql"), 4n], [sym("=="), [sym("and"), sym("ql"), 15n], 0n]]]]], [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]]]]]];
}

/** Return the lock-free glane private-batch pop form (odd-tagged act+232 chain); mv_p selects (ret v 1) vs (ret v). */
export function xaAcrLinksRecvPbatchForm(mv_p: unknown): unknown {
  return [sym("let"), [[sym("sp_r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 232n]]], [sym("if"), [sym("and"), [sym("!="), sym("sp_r"), 0n], [sym("!="), [sym("and"), sym("sp_r"), 1n], 0n]], [sym("let*"), [[sym("c_r"), sym("i64"), [sym("-"), sym("sp_r"), 1n]], [sym("w_r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c_r")], 8n]], [sym("nx_r"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c_r")], 0n]]], [sym("if"), [sym("!="), sym("nx_r"), 0n], [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 232n, [sym("or"), sym("nx_r"), 1n]], [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 224n, [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 224n], 1n]]], [sym("progn"), [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 224n, 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 232n, 0n]]], [sym("call-void"), "rt_acr_mlane_ret_one", sym("c_r")], [sym("if"), [sym("=="), [sym("and"), sym("w_r"), 7n], 0n], (
    al_truthy(mv_p)
      ? [sym("ret"), [sym("i64->val"), sym("w_r")], 1n]
      : [sym("ret"), [sym("i64->val"), sym("w_r")]]
  )], [sym("if"), [sym("=="), [sym("and"), sym("w_r"), 7n], 2n], (
    al_truthy(mv_p)
      ? [sym("ret"), [sym("call"), "rt_acr_decode_local_down", sym("w_r")], 1n]
      : [sym("ret"), [sym("call"), "rt_acr_decode_local_down", sym("w_r")]]
  )], (
    al_truthy(mv_p)
      ? [
        sym("ret"),
        [sym("if"), [sym("=="), sym("w_r"), 6n], [sym("true")], [sym("i64->val"), sym("w_r")]],
        1n
      ]
      : [sym("ret"), [sym("if"), [sym("=="), sym("w_r"), 6n], [sym("true")], [sym("i64->val"), sym("w_r")]]]
  )]]];
}

/** Return the shared inline w+8 direct actor->actor handoff form for I/O waiters (max_slm caps consecutive handoffs). */
export function xaAcrLinksIoFastHandoffForm(max_slm: unknown): unknown {
  return [sym("let"), [[sym("handed_io"), sym("i64"), 0n]], [sym("if"), [sym("and"), [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cw")], 8n], 0n], [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 184n], 0n], [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 144n], 0n], [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 216n], 0n]], [sym("let*"), [[sym("stc_io"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 48n]], [sym("th_io"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cw")], 24n]], [sym("stk_io"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 120n]], [sym("slm_io"), sym("i64"), [sym("if"), [sym("or"), [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc_io"), 126472n]], 0n], 0n], [sym("and"), [sym("!="), sym("th_io"), 0n], [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("th_io")], 0n], 0n]]], 15n, [sym("if"), [sym("and"), [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cw")], 80n], 0n], [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc_io"), 130304n]], 0n], 0n]], max_slm, 63n]]]], [sym("if"), [sym("<"), sym("stk_io"), sym("slm_io")], [sym("progn"), [sym("if"), [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("cw")], 0n, 1n], 0n], [sym("call-void"), "rt_spin_lock", sym("cw")]], [sym("if"), [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 216n], 0n], [sym("let"), [[sym("nx_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 8n]]], [sym("if"), [sym("and"), [sym("!="), sym("nx_a"), 0n], [sym("!="), sym("nx_a"), sym("act")], [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("nx_a")], 24n], 0n], [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("nx_a")], 32n], 0n]], [sym("let*"), [[sym("nx2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("nx_a")], 56n]], [sym("ql_io"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cw")], 152n], 1n]], [sym("ntc_io"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("nx_a")], 32n]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nx_a")], 56n, 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cw")], 8n, sym("nx2")], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cw")], 152n, sym("ql_io")], [sym("if"), [sym("=="), sym("ql_io"), 0n], [sym("if"), [sym("and"), [sym("<="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc_io"), 128064n]], 0n], [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc_io"), 127936n]], 0n]], [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc_io"), 130304n]], 0n], 0n]], [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cw")], 160n, 1n]]], [sym("if"), [sym("=="), sym("nx2"), 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cw")], 16n, 0n]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 5n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 120n, [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 120n], 1n]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc_io"), 122896n]], 0n, sym("cw")], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nx_a")], 16n, 1n], [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc_io"), 122912n]], 0n, 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc_io"), 122928n]], 0n, 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc_io"), 122880n]], 0n, [sym("if"), [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("nx_a")], 192n], 2n], 0n, [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slice_budget"]], 0n]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cw")], 88n, sym("nx_a")], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cw")], 96n, [sym("-"), sym("cw"), 64n]], [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cw")], 120n, [sym("+"), sym("stk_io"), 1n]], [sym("set!"), sym("handed_io"), 1n], [sym("call-void"), "rt_acr_ctx_switch", [sym("+"), sym("act"), 24n], [sym("load"), sym("i64"), [sym("i64->ptr"), sym("nx_a")], 24n], sym("ntc_io")], [sym("let"), [[sym("w2_io"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896n]], 0n]]], [sym("if"), [sym("!="), sym("w2_io"), 0n], [sym("let"), [[sym("pr_io"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w2_io")], 96n]]], [sym("if"), [sym("!="), sym("pr_io"), 0n], [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w2_io")], 96n, 0n], [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("pr_io")], 64n, 0n]]]]]], [sym("if"), [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n], 0n], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128n, 0n], [sym("if"), [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 216n], 0n], [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("act")], 216n, 0n]]], [sym("if"), [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n], [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122880n]], 0n, 0n]]], [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cw")], 0n, 0n]]], [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cw")], 0n, 0n]]]]]], [sym("if"), [sym("=="), sym("handed_io"), 0n], [sym("call-void"), "rt_acr_park_wait_io", sym("act")]]];
}

/** Return the adaptive post-run spin form (brief <=8w pre-spin + single-spinner acr_idle_spinner slot). */
export function xaAcrLinksWorkerSpin(): unknown {
  return [
    sym("if"),
    [sym("and"), [sym("=="), sym("act"), 0n], [sym("!="), sym("ran"), 0n], [sym("=="), sym("sim"), 0n]],
    [
      sym("let"),
      [[sym("spin_ok"), sym("i64"), 1n]],
      [
        sym("impl"),
        [sym("acr-no-reactor"), [sym("progn")]],
        [
          sym("portable"),
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")], 0n],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pdl_i")], 0n], 0n]
            ],
            [sym("set!"), sym("spin_ok"), 0n]
          ]
        ]
      ],
      [
        sym("if"),
        [sym("!="), sym("spin_ok"), 0n],
        [
          sym("let"),
          [
            [sym("sp"), sym("i64"), 0n],
            [
              sym("nw_sp"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0n]
            ],
            [sym("spa"), sym("i64"), [sym("sym-addr"), "acr_idle_spinner"]]
          ],
          [
            sym("if"),
            [sym("and"), [sym(">"), sym("nw_sp"), 1n], [sym("<="), sym("nw_sp"), 8n]],
            [
              sym("let"),
              [[sym("ps"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<"), sym("ps"), 512n],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n], 0n],
                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n], 0n],
                    [
                      sym("!="),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 130304n]], 0n],
                      0n
                    ],
                    [
                      sym(">"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 128064n]], 0n],
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 127936n]], 0n]
                    ]
                  ],
                  [sym("break")]
                ],
                [sym("spin-hint")],
                [sym("set!"), sym("ps"), [sym("+"), sym("ps"), 1n]]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n], 0n],
                  [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n], 0n],
                  [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 130304n]], 0n],
                    0n
                  ],
                  [
                    sym(">"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 128064n]], 0n],
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 127936n]], 0n]
                  ]
                ],
                [sym("continue")]
              ]
            ]
          ],
          [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("spa")], 0n, sym("w")],
          [
            sym("while"),
            [sym("<"), sym("sp"), 4096n],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n], 0n],
                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n], 0n],
                [
                  sym("!="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 130304n]], 0n],
                  0n
                ],
                [
                  sym(">"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 128064n]], 0n],
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 127936n]], 0n]
                ],
                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("spa")], 0n], sym("w")]
              ],
              [sym("break")]
            ],
            [sym("spin-hint")],
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("sp"), 255n], 255n],
              [
                sym("progn"),
                [sym("set!"), sym("act"), [sym("call"), "rt_acr_try_steal", sym("w"), 0n]],
                [sym("if"), [sym("!="), sym("act"), 0n], [sym("break")]]
              ]
            ],
            [sym("set!"), sym("sp"), [sym("+"), sym("sp"), 1n]]
          ],
          [
            sym("let-mv"),
            [[sym("_sp_old"), sym("i64")], [sym("_sp_ok"), sym("b1")]],
            [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("spa")], 0n, sym("w"), 0n],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("act"), 0n],
                [
                  sym("or"),
                  [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 80n], 0n],
                  [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n], 0n],
                  [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 130304n]], 0n],
                    0n
                  ],
                  [
                    sym(">"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 128064n]], 0n],
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 127936n]], 0n]
                  ]
                ]
              ],
              [sym("continue")]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Return the ACR supervision and remote-monitor runtime routines in manifest order. */
export function xaAcrLinksRoutines(): unknown {
  return xaAirRtW1nExpandList(
    xaAppendFast(
      xaAcrLinksLinkNodes(),
      xaAppendFast(
        xaAcrLinksExitDelivery(),
        xaAppendFast(
          xaAcrLinksLinkApi(),
          xaAppendFast(
            xaAcrLinksExitPropagation(),
            xaAppendFast(
              xaAcrLinksRemoteMonitorNodes(),
              xaAppendFast(
                xaAcrLinksRemoteMonitorDelivery(),
                xaAppendFast(
                  xaAcrLinksRemoteMonitorCleanup(),
                  xaAppendFast(
                    xaAcrLinksRemoteWatcherRegistry(),
                    xaAppendFast(
                      xaAcrLinksRemoteWatchExit(),
                      xaAppendFast(
                        xaAcrLinksGlaneRoutines(),
                        xaAppendFast(
                          xaAcrLinksFastHelpers(),
                          xaAppendFast(
                            xaAcrLinksParkDirect(),
                            xaAppendFast(
                              xaAcrLinksFastMsg(),
                              xaAppendFast(
                                xaAcrLinksNurPoolCore(),
                                xaAppendFast(
                                  xaAcrLinksNurPoolMaint(),
                                  xaAppendFast(xaAcrLinksSlabHyst(), xaAppendFast(xaAcrLinksInboxCore(), xaAcrLinksInboxOps()))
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
          )
        )
      )
    ),
    null,
    xaAirRtW1nStmpl(),
    null
  );
}

/** Return the exact signature allowlist matching every (routine ...) in xa-acr-links-routines. */
export function xaAcrLinksExpectedSigs(): unknown {
  return [
    ["rt_acr_otp_link_has_locked", ["i64", "i64"], ["i64"]],
    ["rt_acr_otp_link_remove_locked", ["i64", "i64"], ["i64"]],
    ["rt_acr_otp_link_remove_lid_locked", ["i64", "i64"], ["i64"]],
    ["rt_acr_otp_link_mark_locked", ["i64", "i64"], ["i64"]],
    ["rt_acr_otp_link_unmark_locked", ["i64", "i64"], ["i64"]],
    ["rt_acr_otp_force_exit", ["i64"], null],
    ["rt_acr_otp_deliver_exit_sym", ["i64", "i64", "i64"], null],
    ["rt_acr_link", ["val"], ["val"]],
    ["rt_acr_unlink", ["val"], ["val"]],
    ["rt_acr_pid_alive", ["val"], ["val"]],
    ["rt_acr_trap_exit", ["val"], ["val"]],
    ["rt_acr_exit_signal", ["val", "val"], ["val"]],
    ["rt_acr_propagate_links", ["i64", "i64"], null],
    ["rt_acr_conn_alloc", null, ["i64"]],
    ["rt_acr_conn_release", ["i64"], null],
    ["rt_acr_conn_close", ["i64"], null],
    ["rt_acr_rmon_alloc", null, ["i64"]],
    ["rt_acr_rmon_free", ["i64"], null],
    ["rt_acr_rmon_add", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_rmon_take_node", ["i64", "i64"], ["i64"]],
    ["rt_acr_deliver_rmon_down", ["i64", "i64", "i64", "i64"], null],
    ["rt_acr_rmon_handle_down", ["i64", "i64", "i64", "i64", "i64"], null],
    ["rt_acr_rmon_flush_node_gen", ["i64", "i64"], null],
    ["rt_acr_rmon_purge_watcher", ["i64"], null],
    ["rt_acr_rwatch_alloc", null, ["i64"]],
    ["rt_acr_rwatch_free", ["i64"], null],
    ["rt_acr_rwatch_attach", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_rwatch_remove", ["i64", "i64", "i64", "i64", "i64"], null],
    ["rt_acr_rwatch_purge_conn", ["i64"], null],
    ["rt_acr_rwatch_on_exit", ["i64", "i64"], null],
    ["rt_acr_demonitor", ["val"], ["val"]],
    ["rt_acr_mlane_ret_one", ["i64"], null],
    ["rt_acr_mlane_free_list", ["i64"], null],
    ["rt_acr_glane_wake", ["i64"], null],
    ["rt_acr_glane_push", ["i64", "i64"], ["i64"]],
    ["rt_acr_glane_spill_locked", ["i64"], ["i64"]],
    ["rt_acr_alloc_lid", null, ["i64"]],
    ["rt_acr_wsc_set", ["i64", "i64", "i64"], null],
    ["rt_acr_wsc_clear", ["i64"], null],
    ["rt_acr_nursery_direct_p", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_park_evac_direct", ["i64", "i64"], ["i64"]],
    ["rt_acr_deliver_imm_wake", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_deliver_imm_fast", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_recv_stash_take", null, ["val"]],
    ["rt_acr_recv_stash_put", ["val"], ["val"]],
    ["rt_acr_pool_lock", ["i64"], null],
    ["rt_acr_nur_bucket", ["i64"], ["i64"]],
    ["rt_acr_nur_pool_cap", null, ["i64"]],
    ["rt_acr_nur_pool_reserve", ["i64", "i64"], ["i64"]],
    ["rt_acr_nur_alloc", ["i64"], ["i64"]],
    ["rt_acr_nur_free", ["i64", "i64"], null],
    ["rt_acr_nur_keep_floor", null, ["i64"]],
    ["rt_acr_nur_bkt_idle", ["i64", "i64"], ["i64"]],
    ["rt_acr_nur_trim_due", null, ["i64"]],
    ["rt_acr_nur_pool_trim_idle", ["i64", "i64", "i64", "i64"], null],
    ["rt_acr_nur_pool_drain", null, null],
    ["rt_acr_slab_trim_ready", null, ["i64"]],
    ["rt_acr_slab_trim_due", null, ["i64"]],
    ["rt_acr_cap_trim_ready", null, ["i64"]],
    ["rt_acr_cap_trim_due", null, ["i64"]],
    ["rt_acr_all_trim_due", null, ["i64"]],
    ["rt_acr_inbox_push", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_inbox_wake", ["i64", "i64"], null],
    ["rt_acr_inbox_drain", ["i64", "i64"], ["i64"]],
    ["rt_acr_inbox_steal", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_deliver_remote_lf", ["i64", "i64", "i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_spawn_enqueue", ["i64", "i64", "i64"], null]
  ];
}


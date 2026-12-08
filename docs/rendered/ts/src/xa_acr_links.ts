// [Alien pure view (ts) | 12 fns, 0 structs | 0 effectful]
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

/** Collect the locked link-list operations that manage peer pins and in-flight nodes. */
// local
function xaAcrLinksLinkNodes(): unknown {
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
      "rt_acr_otp_link_remove_lid_locked",
      [[sym("act"), sym("i64")], [sym("lid"), sym("i64")]],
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
            sym("let*"),
            [
              [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]],
              [sym("praw"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
              [sym("peer"), sym("i64"), [sym("and"), sym("praw"), -2n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("peer"), 0n],
                [
                  sym("=="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("peer")], 0n], 4294967295n],
                  sym("lid")
                ]
              ],
              [
                sym("progn"),
                [sym("if"), [sym("!="), [sym("and"), sym("praw"), 1n], 0n], [sym("ret"), 2n]],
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
      "rt_acr_otp_link_mark_locked",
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
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, [sym("or"), sym("peer"), 1n]],
              [sym("ret"), 1n]
            ]
          ],
          [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_otp_link_unmark_locked",
      [[sym("act"), sym("i64")], [sym("peer"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 176n]],
          [sym("prev"), sym("i64"), 0n],
          [sym("tag"), sym("i64"), [sym("or"), sym("peer"), 1n]]
        ],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("let"),
            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], sym("tag")],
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
              [sym("pushed"), sym("i64"), 0n],
              [sym("marked"), sym("i64"), 0n]
            ],
            [sym("call-void"), "rt_spin_lock", sym("mlk")],
            [
              sym("if"),
              [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88n], 0n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("target")], 192n, 2n],
                [
                  sym("let"),
                  [[sym("tc"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 32n]]],
                  [
                    sym("if"),
                    [sym("!="), sym("tc"), 0n],
                    [
                      sym("let"),
                      [
                        [
                          sym("job"),
                          sym("i64"),
                          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122984n]], 0n]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("job"), 0n],
                        [
                          sym("let"),
                          [[sym("child_pid"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("job")], 120n]]],
                          [sym("if"), [sym(">"), sym("child_pid"), 1n], [sym("sys-void"), sym("kill"), sym("child_pid"), 9n]]
                        ]
                      ]
                    ]
                  ]
                ],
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
                                  [sym("set!"), sym("pushed"), 1n],
                                  [sym("set!"), sym("need_wake"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]]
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
              sym("if"),
              [sym("!="), sym("need_wake"), 0n],
              [sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("need_wake")],
              [
                sym("if"),
                [sym("!="), sym("pushed"), 0n],
                [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
              ]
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
            [sym("or"), [sym("=="), sym("dst_node"), sym("my_node")], [sym("=="), sym("dst_node"), 0n]],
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
            [sym("or"), [sym("=="), sym("dst_node"), sym("my_node")], [sym("=="), sym("dst_node"), 0n]],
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
              ],
              [
                sym("if"),
                [sym("!="), sym("target"), sym("self_act")],
                [
                  sym("let"),
                  [[sym("mlk"), sym("i64"), [sym("+"), sym("self_act"), 64n]], [sym("st"), sym("i64"), 0n]],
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
        [
          sym("let*"),
          [
            [
              sym("raw_pid"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5n]], 8n]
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
            [sym("and"), [sym("!="), sym("dst_node"), sym("my_node")], [sym("!="), sym("dst_node"), 0n]],
            [sym("ret"), [sym("true")]]
          ],
          [
            sym("let"),
            [[sym("lf"), sym("i64"), [sym("call"), "rt_acr_tbl_alive_lf", sym("dst_local")]]],
            [
              sym("if"),
              [sym(">="), sym("lf"), 0n],
              [sym("ret"), [sym("if"), [sym("!="), sym("lf"), 0n], [sym("true")], [null]]]
            ]
          ],
          [
            sym("let"),
            [[sym("target"), sym("i64"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]],
            [sym("if"), [sym("=="), sym("target"), 0n], [sym("ret"), [null]]],
            [
              sym("let"),
              [[sym("live"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88n]]],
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
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("dst_node"), sym("my_node")], [sym("!="), sym("dst_node"), 0n]],
              [sym("ret"), [sym("true")]]
            ],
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
                [
                  sym("peer"),
                  sym("i64"),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], -2n]
                ],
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
                    [sym("marked"), sym("i64"), 0n],
                    [sym("palive"), sym("i64"), 0n],
                    [sym("ptrap"), sym("i64"), 0n]
                  ],
                  [sym("call-void"), "rt_spin_lock", sym("plk")],
                  [
                    sym("set!"),
                    sym("marked"),
                    [sym("call"), "rt_acr_otp_link_mark_locked", sym("peer"), sym("dying_act")]
                  ],
                  [sym("set!"), sym("palive"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 88n]],
                  [sym("set!"), sym("ptrap"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 184n]],
                  [sym("call-void"), "rt_spin_unlock", sym("plk")],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("marked"), 0n], [sym("!="), sym("palive"), 0n]],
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
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("marked"), 0n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_spin_lock", sym("plk")],
                      [
                        sym("let"),
                        [
                          [
                            sym("_r"),
                            sym("i64"),
                            [sym("call"), "rt_acr_otp_link_unmark_locked", sym("peer"), sym("dying_act")]
                          ]
                        ],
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
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_conn_fl_lock"]],
          [sym("fl"), sym("i64"), [sym("sym-addr"), "acr_conn_fl_head"]],
          [sym("n"), sym("i64"), 0n]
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
          [sym("set!"), sym("n"), [sym("call"), "rt_perm_alloc_try", 48n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("n"), 0n],
          [
            sym("let"),
            [[sym("np"), sym("ptr"), [sym("i64->ptr"), sym("n")]]],
            [sym("store"), sym("i64"), sym("np"), 0n, 0n],
            [sym("store-rel"), sym("i64"), sym("np"), 8n, -1n],
            [sym("store-rel"), sym("i64"), sym("np"), 16n, 1n],
            [sym("store"), sym("i64"), sym("np"), 24n, -1n],
            [sym("store"), sym("i64"), sym("np"), 32n, 0n],
            [sym("store"), sym("i64"), sym("np"), 40n, 0n]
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
      [sym("if"), [sym("=="), sym("conn"), 0n], [sym("ret")]],
      [
        sym("let"),
        [[sym("prev"), sym("i64"), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("conn")], 16n, -1n]]],
        [
          sym("if"),
          [sym("=="), sym("prev"), 1n],
          [
            sym("let"),
            [
              [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_conn_fl_lock"]],
              [sym("fl"), sym("i64"), [sym("sym-addr"), "acr_conn_fl_head"]]
            ],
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
      [sym("if"), [sym("=="), sym("conn"), 0n], [sym("ret")]],
      [
        sym("let"),
        [[sym("old_fd"), sym("i64"), -1n]],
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
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rmon_fl_lock"]],
          [sym("fl"), sym("i64"), [sym("sym-addr"), "acr_rmon_fl_head"]],
          [sym("n"), sym("i64"), 0n]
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
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rmon_fl_lock"]],
          [sym("fl"), sym("i64"), [sym("sym-addr"), "acr_rmon_fl_head"]]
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
    ],
    [
      sym("routine"),
      "rt_acr_rmon_add",
      [
        [sym("ref"), sym("i64")],
        [sym("watcher_node"), sym("i64")],
        [sym("watcher_lid"), sym("i64")],
        [sym("remote_pid"), sym("i64")],
        [sym("target_node"), sym("i64")],
        [sym("conn_gen"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("n"), sym("i64"), [sym("call"), "rt_acr_rmon_alloc"]]],
        [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), 0n]],
        [
          sym("let"),
          [
            [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rmon_lock"]],
            [sym("hd"), sym("i64"), [sym("sym-addr"), "acr_rmon_head"]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 8n, sym("ref")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 16n, sym("watcher_lid")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 24n, sym("remote_pid")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 32n, sym("target_node")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 40n, sym("conn_gen")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 48n, sym("watcher_node")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 56n, 0n],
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
      [[sym("ref"), sym("i64")], [sym("req_owner"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rmon_lock"]],
          [sym("hd"), sym("i64"), [sym("sym-addr"), "acr_rmon_head"]],
          [sym("node"), sym("i64"), 0n]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("let"),
          [
            [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n]],
            [sym("prev"), sym("i64"), 0n]
          ],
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
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n], sym("ref")],
                  [
                    sym("or"),
                    [sym("=="), sym("req_owner"), 0n],
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], sym("req_owner")]
                  ]
                ],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("=="), sym("prev"), 0n],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n, sym("nxt")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n, sym("nxt")]
                  ],
                  [sym("set!"), sym("node"), sym("cur")],
                  [sym("break")]
                ]
              ],
              [sym("set!"), sym("prev"), sym("cur")],
              [sym("set!"), sym("cur"), sym("nxt")]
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
      [
        [sym("dst_act"), sym("i64")],
        [sym("ref"), sym("i64")],
        [sym("remote_pid"), sym("i64")],
        [sym("reason_code"), sym("i64")]
      ],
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
          [sym("store"), sym("i8"), sym("p"), 6n, [sym("trunc"), sym("i8"), 58n]],
          [sym("store"), sym("i8"), sym("p"), 7n, [sym("trunc"), sym("i8"), 100n]],
          [sym("store"), sym("i8"), sym("p"), 8n, [sym("trunc"), sym("i8"), 111n]],
          [sym("store"), sym("i8"), sym("p"), 9n, [sym("trunc"), sym("i8"), 119n]],
          [sym("store"), sym("i8"), sym("p"), 10n, [sym("trunc"), sym("i8"), 110n]],
          [sym("store"), sym("i8"), sym("p"), 11n, [sym("trunc"), sym("i8"), 5n]],
          [sym("store"), sym("i8"), sym("p"), 12n, [sym("trunc"), sym("i8"), 1n]],
          [sym("store"), sym("i64"), sym("p"), 13n, sym("ref")],
          [sym("store"), sym("i8"), sym("p"), 21n, [sym("trunc"), sym("i8"), 5n]],
          [sym("store"), sym("i8"), sym("p"), 22n, [sym("trunc"), sym("i8"), 8n]],
          [sym("store"), sym("i64"), sym("p"), 23n, sym("remote_pid")],
          [sym("store"), sym("i8"), sym("p"), 31n, [sym("trunc"), sym("i8"), 5n]],
          [sym("store"), sym("i8"), sym("p"), 32n, [sym("trunc"), sym("i8"), 4n]],
          [
            sym("if"),
            [sym("=="), sym("reason_code"), 0n],
            [
              sym("progn"),
              [sym("store"), sym("i32"), sym("p"), 33n, [sym("trunc"), sym("i32"), 6n]],
              [sym("store"), sym("i8"), sym("p"), 37n, [sym("trunc"), sym("i8"), 110n]],
              [sym("store"), sym("i8"), sym("p"), 38n, [sym("trunc"), sym("i8"), 111n]],
              [sym("store"), sym("i8"), sym("p"), 39n, [sym("trunc"), sym("i8"), 114n]],
              [sym("store"), sym("i8"), sym("p"), 40n, [sym("trunc"), sym("i8"), 109n]],
              [sym("store"), sym("i8"), sym("p"), 41n, [sym("trunc"), sym("i8"), 97n]],
              [sym("store"), sym("i8"), sym("p"), 42n, [sym("trunc"), sym("i8"), 108n]],
              [sym("store"), sym("i8"), sym("p"), 43n, [sym("trunc"), sym("i8"), 0n]],
              [sym("set!"), sym("plen"), 44n]
            ],
            [
              sym("if"),
              [sym("=="), sym("reason_code"), 1n],
              [
                sym("progn"),
                [sym("store"), sym("i32"), sym("p"), 33n, [sym("trunc"), sym("i32"), 5n]],
                [sym("store"), sym("i8"), sym("p"), 37n, [sym("trunc"), sym("i8"), 101n]],
                [sym("store"), sym("i8"), sym("p"), 38n, [sym("trunc"), sym("i8"), 114n]],
                [sym("store"), sym("i8"), sym("p"), 39n, [sym("trunc"), sym("i8"), 114n]],
                [sym("store"), sym("i8"), sym("p"), 40n, [sym("trunc"), sym("i8"), 111n]],
                [sym("store"), sym("i8"), sym("p"), 41n, [sym("trunc"), sym("i8"), 114n]],
                [sym("store"), sym("i8"), sym("p"), 42n, [sym("trunc"), sym("i8"), 0n]],
                [sym("set!"), sym("plen"), 43n]
              ],
              [
                sym("if"),
                [sym("=="), sym("reason_code"), 2n],
                [
                  sym("progn"),
                  [sym("store"), sym("i32"), sym("p"), 33n, [sym("trunc"), sym("i32"), 6n]],
                  [sym("store"), sym("i8"), sym("p"), 37n, [sym("trunc"), sym("i8"), 110n]],
                  [sym("store"), sym("i8"), sym("p"), 38n, [sym("trunc"), sym("i8"), 111n]],
                  [sym("store"), sym("i8"), sym("p"), 39n, [sym("trunc"), sym("i8"), 112n]],
                  [sym("store"), sym("i8"), sym("p"), 40n, [sym("trunc"), sym("i8"), 114n]],
                  [sym("store"), sym("i8"), sym("p"), 41n, [sym("trunc"), sym("i8"), 111n]],
                  [sym("store"), sym("i8"), sym("p"), 42n, [sym("trunc"), sym("i8"), 99n]],
                  [sym("store"), sym("i8"), sym("p"), 43n, [sym("trunc"), sym("i8"), 0n]],
                  [sym("set!"), sym("plen"), 44n]
                ],
                [
                  sym("progn"),
                  [sym("store"), sym("i32"), sym("p"), 33n, [sym("trunc"), sym("i32"), 13n]],
                  [sym("store"), sym("i8"), sym("p"), 37n, [sym("trunc"), sym("i8"), 58n]],
                  [sym("store"), sym("i8"), sym("p"), 38n, [sym("trunc"), sym("i8"), 110n]],
                  [sym("store"), sym("i8"), sym("p"), 39n, [sym("trunc"), sym("i8"), 111n]],
                  [sym("store"), sym("i8"), sym("p"), 40n, [sym("trunc"), sym("i8"), 99n]],
                  [sym("store"), sym("i8"), sym("p"), 41n, [sym("trunc"), sym("i8"), 111n]],
                  [sym("store"), sym("i8"), sym("p"), 42n, [sym("trunc"), sym("i8"), 110n]],
                  [sym("store"), sym("i8"), sym("p"), 43n, [sym("trunc"), sym("i8"), 110n]],
                  [sym("store"), sym("i8"), sym("p"), 44n, [sym("trunc"), sym("i8"), 101n]],
                  [sym("store"), sym("i8"), sym("p"), 45n, [sym("trunc"), sym("i8"), 99n]],
                  [sym("store"), sym("i8"), sym("p"), 46n, [sym("trunc"), sym("i8"), 116n]],
                  [sym("store"), sym("i8"), sym("p"), 47n, [sym("trunc"), sym("i8"), 105n]],
                  [sym("store"), sym("i8"), sym("p"), 48n, [sym("trunc"), sym("i8"), 111n]],
                  [sym("store"), sym("i8"), sym("p"), 49n, [sym("trunc"), sym("i8"), 110n]],
                  [sym("store"), sym("i8"), sym("p"), 50n, [sym("trunc"), sym("i8"), 0n]],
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
      [
        [sym("peer_node"), sym("i64")],
        [sym("conn_gen"), sym("i64")],
        [sym("ref"), sym("i64")],
        [sym("remote_pid"), sym("i64")],
        [sym("reason_code"), sym("i64")]
      ],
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
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rmon_lock"]],
          [sym("hd"), sym("i64"), [sym("sym-addr"), "acr_rmon_head"]],
          [sym("wl"), sym("i64"), 0n],
          [sym("node"), sym("i64"), 0n]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("let"),
          [
            [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n]],
            [sym("prev"), sym("i64"), 0n]
          ],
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
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 8n], sym("ref")],
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 24n], sym("remote_pid")],
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 32n], sym("peer_node")],
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 40n], sym("conn_gen")]
                ],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("=="), sym("prev"), 0n],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n, sym("nxt")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n, sym("nxt")]
                  ],
                  [sym("set!"), sym("wl"), [sym("load"), sym("i64"), sym("cp"), 16n]],
                  [sym("set!"), sym("node"), sym("cur")],
                  [sym("break")]
                ]
              ],
              [sym("set!"), sym("prev"), sym("cur")],
              [sym("set!"), sym("cur"), sym("nxt")]
            ]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("lk")],
        [
          sym("if"),
          [sym("!="), sym("node"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_acr_rmon_free", sym("node")],
            [
              sym("let"),
              [[sym("wact"), sym("i64"), [sym("call"), "rt_acr_tbl_lookup", sym("wl")]]],
              [
                sym("if"),
                [sym("!="), sym("wact"), 0n],
                [
                  sym("progn"),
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
      [[sym("peer_node"), sym("i64")], [sym("conn_gen"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("=="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rmon_head"]], 0n],
          0n
        ],
        [sym("ret")]
      ],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rmon_lock"]],
          [sym("hd"), sym("i64"), [sym("sym-addr"), "acr_rmon_head"]],
          [sym("detached"), sym("i64"), 0n]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("let"),
          [
            [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n]],
            [sym("prev"), sym("i64"), 0n]
          ],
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
          sym("let"),
          [[sym("c"), sym("i64"), sym("detached")]],
          [
            sym("while"),
            [sym("!="), sym("c"), 0n],
            [
              sym("let"),
              [
                [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 0n]],
                [sym("ref"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 8n]],
                [sym("wl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 16n]],
                [sym("rp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 24n]]
              ],
              [sym("call-void"), "rt_acr_rmon_free", sym("c")],
              [
                sym("let"),
                [[sym("wact"), sym("i64"), [sym("call"), "rt_acr_tbl_lookup", sym("wl")]]],
                [
                  sym("if"),
                  [sym("!="), sym("wact"), 0n],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_acr_deliver_rmon_down", sym("wact"), sym("ref"), sym("rp"), 3n],
                    [sym("call-void"), "rt_acr_desc_release", sym("wact")]
                  ]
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
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rmon_lock"]],
          [sym("hd"), sym("i64"), [sym("sym-addr"), "acr_rmon_head"]],
          [sym("detached"), sym("i64"), 0n]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("let"),
          [
            [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n]],
            [sym("prev"), sym("i64"), 0n]
          ],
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
          sym("let"),
          [[sym("c"), sym("i64"), sym("detached")]],
          [
            sym("while"),
            [sym("!="), sym("c"), 0n],
            [
              sym("let*"),
              [
                [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("c")]],
                [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]],
                [sym("ref"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]],
                [sym("rp"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 24n]],
                [sym("tn"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 32n]],
                [sym("cgen"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 40n]],
                [sym("wn"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 48n]]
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
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rwatch_fl_lock"]],
          [sym("fl"), sym("i64"), [sym("sym-addr"), "acr_rwatch_fl_head"]],
          [sym("n"), sym("i64"), 0n]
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
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rwatch_fl_lock"]],
          [sym("fl"), sym("i64"), [sym("sym-addr"), "acr_rwatch_fl_head"]]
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
        [sym("target_lid"), sym("i64")],
        [sym("remote_pid"), sym("i64")],
        [sym("watcher_node"), sym("i64")],
        [sym("watcher_lid"), sym("i64")],
        [sym("ref"), sym("i64")],
        [sym("conn"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("conn"), 0n], [sym("ret"), -1n]],
      [
        sym("let"),
        [[sym("target"), sym("i64"), [sym("call"), "rt_acr_tbl_lookup", sym("target_lid")]]],
        [sym("if"), [sym("=="), sym("target"), 0n], [sym("ret"), 0n]],
        [
          sym("let"),
          [[sym("rn"), sym("i64"), [sym("call"), "rt_acr_rwatch_alloc"]]],
          [
            sym("if"),
            [sym("=="), sym("rn"), 0n],
            [sym("progn"), [sym("call-void"), "rt_acr_desc_release", sym("target")], [sym("ret"), -1n]]
          ],
          [
            sym("let"),
            [[sym("mlk"), sym("i64"), [sym("+"), sym("target"), 64n]], [sym("status"), sym("i64"), 0n]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rn")], 8n, sym("target_lid")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rn")], 16n, sym("remote_pid")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rn")], 24n, sym("watcher_node")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rn")], 32n, sym("watcher_lid")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rn")], 40n, sym("ref")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rn")], 48n, sym("conn")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rn")], 56n, 0n],
            [sym("call-void"), "rt_spin_lock", sym("mlk")],
            [
              sym("if"),
              [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88n], 0n],
              [
                sym("let"),
                [
                  [sym("rlk"), sym("i64"), [sym("sym-addr"), "acr_rwatch_lock"]],
                  [sym("rhd"), sym("i64"), [sym("sym-addr"), "acr_rwatch_head"]],
                  [sym("dup"), sym("i64"), 0n]
                ],
                [sym("call-void"), "rt_spin_lock", sym("rlk")],
                [
                  sym("let"),
                  [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0n]]],
                  [
                    sym("while"),
                    [sym("!="), sym("cur"), 0n],
                    [
                      sym("let"),
                      [[sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [sym("=="), [sym("load"), sym("i64"), sym("cp"), 24n], sym("watcher_node")],
                          [sym("=="), [sym("load"), sym("i64"), sym("cp"), 32n], sym("watcher_lid")],
                          [sym("=="), [sym("load"), sym("i64"), sym("cp"), 40n], sym("ref")]
                        ],
                        [sym("progn"), [sym("set!"), sym("dup"), 1n], [sym("break")]]
                      ]
                    ],
                    [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("dup"), 0n],
                  [sym("set!"), sym("status"), 2n],
                  [
                    sym("let"),
                    [
                      [
                        sym("gcnt"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]], 0n]
                      ],
                      [sym("ccnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("conn")], 32n]]
                    ],
                    [
                      sym("if"),
                      [sym("or"), [sym(">="), sym("ccnt"), 4096n], [sym(">="), sym("gcnt"), 16384n]],
                      [sym("set!"), sym("status"), -1n],
                      [
                        sym("progn"),
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("conn")], 16n, 1n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("conn")], 32n, [sym("+"), sym("ccnt"), 1n]],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("rn")],
                          0n,
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0n]
                        ],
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
      [
        [sym("conn"), sym("i64")],
        [sym("target_lid"), sym("i64")],
        [sym("watcher_node"), sym("i64")],
        [sym("watcher_lid"), sym("i64")],
        [sym("ref"), sym("i64")]
      ],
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
        sym("let"),
        [
          [sym("rlk"), sym("i64"), [sym("sym-addr"), "acr_rwatch_lock"]],
          [sym("rhd"), sym("i64"), [sym("sym-addr"), "acr_rwatch_head"]],
          [sym("found"), sym("i64"), 0n]
        ],
        [sym("call-void"), "rt_spin_lock", sym("rlk")],
        [
          sym("let"),
          [
            [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0n]],
            [sym("prev"), sym("i64"), 0n]
          ],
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
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 48n], sym("conn")],
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 8n], sym("target_lid")],
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 24n], sym("watcher_node")],
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 32n], sym("watcher_lid")],
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 40n], sym("ref")]
                ],
                [
                  sym("progn"),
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
                    [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("conn")], 32n], 1n]
                  ],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]], 0n, -1n],
                  [sym("set!"), sym("found"), sym("cur")],
                  [sym("break")]
                ]
              ],
              [sym("set!"), sym("prev"), sym("cur")],
              [sym("set!"), sym("cur"), sym("nxt")]
            ]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("rlk")],
        [
          sym("if"),
          [sym("!="), sym("found"), 0n],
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
        sym("let"),
        [
          [sym("rlk"), sym("i64"), [sym("sym-addr"), "acr_rwatch_lock"]],
          [sym("rhd"), sym("i64"), [sym("sym-addr"), "acr_rwatch_head"]],
          [sym("detached"), sym("i64"), 0n],
          [sym("removed"), sym("i64"), 0n]
        ],
        [sym("call-void"), "rt_spin_lock", sym("rlk")],
        [
          sym("let"),
          [
            [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0n]],
            [sym("prev"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("let"),
              [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 48n], sym("conn")],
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
          sym("if"),
          [sym(">"), sym("removed"), 0n],
          [
            sym("progn"),
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("conn")],
              32n,
              [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("conn")], 32n], sym("removed")]
            ],
            [
              sym("xadd"),
              sym("i64"),
              [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]],
              0n,
              [sym("-"), 0n, sym("removed")]
            ]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("rlk")],
        [
          sym("let"),
          [[sym("c"), sym("i64"), sym("detached")]],
          [
            sym("while"),
            [sym("!="), sym("c"), 0n],
            [
              sym("let"),
              [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 0n]]],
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
      [[sym("target_lid"), sym("i64")], [sym("is_err"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("rlk"), sym("i64"), [sym("sym-addr"), "acr_rwatch_lock"]],
          [sym("rhd"), sym("i64"), [sym("sym-addr"), "acr_rwatch_head"]],
          [sym("detached"), sym("i64"), 0n],
          [sym("removed"), sym("i64"), 0n]
        ],
        [sym("call-void"), "rt_spin_lock", sym("rlk")],
        [
          sym("let"),
          [
            [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0n]],
            [sym("prev"), sym("i64"), 0n]
          ],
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
                  sym("let"),
                  [[sym("cn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 48n]]],
                  [
                    sym("if"),
                    [sym("=="), sym("prev"), 0n],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0n, sym("nxt")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n, sym("nxt")]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("cn"), 0n],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("cn")],
                      32n,
                      [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cn")], 32n], 1n]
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
          sym("let"),
          [
            [sym("c"), sym("i64"), sym("detached")],
            [sym("rc"), sym("i64"), [sym("if"), [sym("=="), sym("is_err"), 0n], 0n, 1n]]
          ],
          [
            sym("while"),
            [sym("!="), sym("c"), 0n],
            [
              sym("let*"),
              [
                [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 0n]],
                [sym("rpid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 16n]],
                [sym("wl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 32n]],
                [sym("ref"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 40n]],
                [sym("conn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 48n]]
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
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("ref_val")]]],
        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 0n], [sym("ret"), [sym("true")]]],
        [
          sym("let"),
          [[sym("ref"), sym("i64"), [sym("sar"), sym("w"), 3n]]],
          [sym("if"), [sym("<="), sym("ref"), 0n], [sym("ret"), [sym("true")]]],
          [sym("call-void"), "rt_w2p_enter_multicore"],
          [
            sym("let*"),
            [
              [sym("self_act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
              [
                sym("my_lid"),
                sym("i64"),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 0n], 4294967295n]
              ],
              [sym("node"), sym("i64"), [sym("call"), "rt_acr_rmon_take_node", sym("ref"), sym("my_lid")]]
            ],
            [
              sym("if"),
              [sym("!="), sym("node"), 0n],
              [
                sym("let*"),
                [
                  [sym("np"), sym("ptr"), [sym("i64->ptr"), sym("node")]],
                  [sym("rpid"), sym("i64"), [sym("load"), sym("i64"), sym("np"), 24n]],
                  [sym("tn"), sym("i64"), [sym("load"), sym("i64"), sym("np"), 32n]],
                  [sym("cgen"), sym("i64"), [sym("load"), sym("i64"), sym("np"), 40n]],
                  [sym("wn"), sym("i64"), [sym("load"), sym("i64"), sym("np"), 48n]]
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

/** Return the ACR supervision and remote-monitor runtime routines in manifest order. */
export function xaAcrLinksRoutines(): unknown {
  return xaAppendFast(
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
                xaAppendFast(xaAcrLinksRemoteWatcherRegistry(), xaAcrLinksRemoteWatchExit())
              )
            )
          )
        )
      )
    )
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
    ["rt_acr_demonitor", ["val"], ["val"]]
  ];
}


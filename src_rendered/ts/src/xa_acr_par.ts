// [Alien pure view (ts) | 13 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)

/** Tail-recursively reverse-prepend elements of rxs onto acc. */
// local
function xaAcrParRevPrepend(rxs: unknown, acc: unknown): unknown {
  if ((rxs === null)) {
    return acc;
  } else {
    return xaAcrParRevPrepend(tail(rxs), cons(head(rxs), acc));
  }
}

/** Tail-recursively fold a list of form groups into a single reversed accumulator. */
// local
function xaAcrParConcatRev(groups: unknown, acc: unknown): unknown {
  if ((groups === null)) {
    return acc;
  } else {
    return xaAcrParConcatRev(tail(groups), xaAcrParRevPrepend(head(groups), acc));
  }
}

/** Flatten a list of Alien-S v2 form groups preserving declaration order. */
// local
function xaAcrParConcat(groups: unknown): unknown {
  return reverse(xaAcrParConcatRev(groups, null));
}

/** Emit forward normalized x86-64 .data IR for the 6 ACR parallel builtin closures. */
export function xaAcrParDataIr(): unknown {
  return reverse(
    (() => {
      const __th_1 = xaAsm(null, align8());
      const __th_2 = xaRtDataBclo("rt_acr_clo_future", "rt_acr_future", 1n, __th_1);
      const __th_3 = xaRtDataBclo("rt_acr_clo_force", "rt_acr_force", 1n, __th_2);
      const __th_4 = xaRtDataBclo("rt_acr_clo_pmap", "rt_acr_pmap", 2n, __th_3);
      const __th_5 = xaRtDataBclo("rt_acr_clo_pmap_vec", "rt_acr_pmap_vec", 2n, __th_4);
      const __th_6 = xaRtDataBclo("rt_acr_clo_pfold", "rt_acr_pfold", 4n, __th_5);
      return xaRtDataBclo("rt_acr_clo_par_run", "rt_acr_par_run", 1n, __th_6);
    })()
  );
}

/** Return the exact list of static .data labels defined by xa-acr-par-data-ir. */
export function xaAcrParDataLabels(): unknown {
  return [
    "rt_acr_clo_future",
    "rt_acr_clo_force",
    "rt_acr_clo_pmap",
    "rt_acr_clo_pmap_vec",
    "rt_acr_clo_pfold",
    "rt_acr_clo_par_run"
  ];
}

/** Return the exact quad-label relocation targets referenced by xa-acr-par-data-ir. */
export function xaAcrParRelocTargets(): unknown {
  return [
    "rt_acr_future",
    "rt_acr_force",
    "rt_acr_pmap",
    "rt_acr_pmap_vec",
    "rt_acr_pfold",
    "rt_acr_par_run"
  ];
}

/** Return Alien-S v2 static string data forms for ACR parallel error messages. */
// local
function xaAcrParDataForms(): unknown {
  return [
    [sym("data"), "acr_d_par_msg_not_fut", "string", "Expected future\n"],
    [sym("data"), "acr_d_par_msg_sb_fut", "string", "Cannot force pending future inside sandbox"],
    [
      sym("data"),
      "acr_d_par_msg_xfer_cell",
      "string",
      "Task value holds a mutable cell and cannot be transferred between threads\n"
    ]
  ];
}

/**
 * Return Alien-S v2 internal helpers: capability-free green spawn, future worker,
 * caching/cleanup helpers, and chunked par-run worker closure entry.
 */
// local
function xaAcrParHelperRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_par_spawn_green",
      [[sym("fn"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [
        sym("let*"),
        [
          [sym("fn_keep"), sym("val"), sym("fn")],
          [sym("lid"), sym("i64"), [sym("call"), "rt_w2p_alloc_local_id"]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("lid"), 0n], [sym("u>="), sym("lid"), 4294967295n]],
          [sym("ret"), 0n]
        ],
        [
          sym("let*"),
          [
            [
              sym("nid"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
            ],
            [
              sym("raw_pid"),
              sym("i64"),
              [sym("or"), [sym("shl"), sym("nid"), 32n], [sym("and"), sym("lid"), 4294967295n]]
            ],
            [
              sym("max_l"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_max_live"]], 0n]
            ],
            [
              sym("prev_l"),
              sym("i64"),
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0n, 1n]
            ]
          ],
          [
            sym("if"),
            [sym(">="), sym("prev_l"), sym("max_l")],
            [
              sym("progn"),
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0n, -1n],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("let"),
            [[sym("act"), sym("i64"), [sym("call"), "rt_acr_desc_alloc"]]],
            [
              sym("if"),
              [sym("=="), sym("act"), 0n],
              [
                sym("progn"),
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0n, -1n],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("let*"),
              [
                [
                  sym("nw"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0n]
                ],
                [
                  sym("warr"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0n]
                ],
                [sym("widx"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [sym(">"), sym("nw"), 1n],
                [
                  sym("let*"),
                  [
                    [
                      sym("s"),
                      sym("i64"),
                      [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rr_seed"]], 0n, 1n]
                    ],
                    [sym("i1"), sym("i64"), [sym("urem"), sym("s"), sym("nw")]],
                    [sym("h"), sym("i64"), [sym("shr"), [sym("*"), sym("s"), 2654435761n], 16n]],
                    [
                      sym("i2"),
                      sym("i64"),
                      [
                        sym("urem"),
                        [sym("+"), [sym("+"), sym("i1"), 1n], [sym("urem"), sym("h"), [sym("-"), sym("nw"), 1n]]],
                        sym("nw")
                      ]
                    ],
                    [
                      sym("l1"),
                      sym("i64"),
                      [
                        sym("load-acq"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("warr"), [sym("*"), sym("i1"), 192n]]],
                        56n
                      ]
                    ],
                    [
                      sym("l2"),
                      sym("i64"),
                      [
                        sym("load-acq"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("warr"), [sym("*"), sym("i2"), 192n]]],
                        56n
                      ]
                    ]
                  ],
                  [sym("set!"), sym("widx"), [sym("if"), [sym("<="), sym("l1"), sym("l2")], sym("i1"), sym("i2")]]
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("w"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("widx"), 192n]]],
                  [
                    sym("stk_bytes"),
                    sym("i64"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_stack_bytes"]], 0n]
                  ],
                  [
                    sym("guard_off"),
                    sym("i64"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_guard_bytes"]], 0n]
                  ],
                  [sym("stk"), sym("i64"), 0n],
                  [sym("tc"), sym("i64"), 0n],
                  [sym("ns0"), sym("i64"), 0n],
                  [sym("rb0"), sym("i64"), 0n]
                ],
                [
                  sym("if"),
                  [
                    sym(">"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_pool_cap"]], 0n],
                    0n
                  ],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_spin_lock", sym("w")],
                    [
                      sym("let"),
                      [[sym("phead"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 128n]]],
                      [
                        sym("if"),
                        [sym("!="), sym("phead"), 0n],
                        [
                          sym("let"),
                          [
                            [
                              sym("pssz"),
                              sym("i64"),
                              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("phead"), 122960n]], 0n]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("pssz"), sym("stk_bytes")],
                            [
                              sym("let"),
                              [
                                [
                                  sym("pnxt"),
                                  sym("i64"),
                                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("phead"), 122944n]], 0n]
                                ],
                                [
                                  sym("psb"),
                                  sym("i64"),
                                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("phead"), 122952n]], 0n]
                                ],
                                [
                                  sym("pns"),
                                  sym("i64"),
                                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("phead"), 122968n]], 0n]
                                ],
                                [
                                  sym("prb"),
                                  sym("i64"),
                                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("phead"), 122976n]], 0n]
                                ],
                                [sym("pcnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 136n]]
                              ],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 128n, sym("pnxt")],
                              [
                                sym("if"),
                                [sym(">"), sym("pcnt"), 0n],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 136n, [sym("-"), sym("pcnt"), 1n]]
                              ],
                              [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("w")],
                                160n,
                                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 160n], 1n]
                              ],
                              [sym("set!"), sym("tc"), sym("phead")],
                              [sym("set!"), sym("stk"), sym("psb")],
                              [sym("set!"), sym("ns0"), sym("pns")],
                              [sym("set!"), sym("rb0"), sym("prb")]
                            ]
                          ]
                        ]
                      ]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("w")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("tc"), 0n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122944n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122952n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122960n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122968n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122976n]], 0n, 0n],
                    [
                      sym("if"),
                      [sym("=="), sym("ns0"), 0n],
                      [
                        sym("progn"),
                        [sym("set!"), sym("ns0"), [sym("sys"), sym("mmap"), 0n, 65536n, 3n, 34n, -1n, 0n]],
                        [
                          sym("if"),
                          [sym("or"), [sym("<="), sym("ns0"), 0n], [sym("u>"), sym("ns0"), -4096n]],
                          [
                            sym("progn"),
                            [sym("if"), [sym("!="), sym("rb0"), 0n], [sym("sys-void"), sym("munmap"), sym("rb0"), 4096n]],
                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                            [sym("sys-void"), sym("munmap"), sym("stk"), sym("stk_bytes")],
                            [sym("call-void"), "rt_acr_desc_release", sym("act")],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0n, -1n],
                            [sym("ret"), 0n]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("rb0"), 0n],
                      [
                        sym("progn"),
                        [sym("set!"), sym("rb0"), [sym("sys"), sym("mmap"), 0n, 4096n, 3n, 34n, -1n, 0n]],
                        [
                          sym("if"),
                          [sym("or"), [sym("<="), sym("rb0"), 0n], [sym("u>"), sym("rb0"), -4096n]],
                          [
                            sym("progn"),
                            [sym("sys-void"), sym("munmap"), sym("ns0"), 65536n],
                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                            [sym("sys-void"), sym("munmap"), sym("stk"), sym("stk_bytes")],
                            [sym("call-void"), "rt_acr_desc_release", sym("act")],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0n, -1n],
                            [sym("ret"), 0n]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("let"),
                      [[sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]]],
                      [sym("store"), sym("i64"), sym("tp"), 0n, sym("tc")],
                      [sym("store"), sym("i64"), sym("tp"), 8n, sym("raw_pid")],
                      [sym("store"), sym("i64"), sym("tp"), 16n, sym("ns0")],
                      [sym("store"), sym("i64"), sym("tp"), 24n, [sym("+"), sym("ns0"), 65536n]],
                      [sym("store"), sym("i64"), sym("tp"), 32n, 65536n],
                      [sym("store"), sym("i64"), sym("tp"), 80n, 65536n],
                      [sym("store"), sym("i64"), sym("tp"), 120n, sym("rb0")],
                      [sym("store"), sym("i64"), sym("tp"), 136n, 512n],
                      [sym("store"), sym("val"), sym("tp"), 232n, [null]],
                      [sym("store"), sym("val"), sym("tp"), 240n, [null]],
                      [sym("store"), sym("val"), sym("tp"), 248n, [null]],
                      [sym("store"), sym("val"), sym("tp"), 256n, [null]],
                      [sym("store"), sym("i64"), sym("tp"), 272n, 1n],
                      [sym("store"), sym("i64"), sym("tp"), 504n, [sym("+"), sym("stk"), sym("guard_off")]],
                      [sym("store"), sym("val"), sym("tp"), 65480n, [null]]
                    ]
                  ],
                  [
                    sym("progn"),
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("w")], 168n, 1n],
                    [sym("set!"), sym("stk"), [sym("sys"), sym("mmap"), 0n, sym("stk_bytes"), 3n, 34n, -1n, 0n]],
                    [
                      sym("if"),
                      [sym("or"), [sym("<="), sym("stk"), 0n], [sym("u>"), sym("stk"), -4096n]],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_acr_desc_release", sym("act")],
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0n, -1n],
                        [sym("ret"), 0n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("<"), [sym("sys"), sym("mprotect"), sym("stk"), 4096n, 0n], 0n],
                      [
                        sym("progn"),
                        [sym("sys-void"), sym("munmap"), sym("stk"), sym("stk_bytes")],
                        [sym("call-void"), "rt_acr_desc_release", sym("act")],
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0n, -1n],
                        [sym("ret"), 0n]
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("tc"),
                      [
                        sym("call"),
                        "rt_w2p_alloc_thread_tc",
                        sym("lid"),
                        1n,
                        65536n,
                        [sym("+"), sym("stk"), sym("guard_off")],
                        0n,
                        0n,
                        0n
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("tc"), 0n],
                      [
                        sym("progn"),
                        [sym("sys-void"), sym("munmap"), sym("stk"), sym("stk_bytes")],
                        [sym("call-void"), "rt_acr_desc_release", sym("act")],
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0n, -1n],
                        [sym("ret"), 0n]
                      ]
                    ]
                  ]
                ],
                [
                  sym("let-mv"),
                  [
                    [sym("c_fn"), sym("val")],
                    [sym("cap_b"), sym("i64")],
                    [sym("cap_bump"), sym("i64")],
                    [sym("cap_e"), sym("i64")]
                  ],
                  [sym("call"), "rt_w2p_copy_capture", sym("fn_keep"), sym("tc")],
                  [
                    sym("if"),
                    [sym("<"), sym("cap_b"), 0n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1n],
                      [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0n],
                      [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                      [sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
                      [
                        sym("let"),
                        [
                          [sym("ns0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16n]],
                          [sym("rb0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 120n]],
                          [sym("rc0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 136n]]
                        ],
                        [sym("if"), [sym("!="), sym("ns0"), 0n], [sym("sys-void"), sym("munmap"), sym("ns0"), 65536n]],
                        [
                          sym("if"),
                          [sym("and"), [sym("!="), sym("rb0"), 0n], [sym(">"), sym("rc0"), 0n]],
                          [sym("sys-void"), sym("munmap"), sym("rb0"), [sym("shl"), sym("rc0"), 3n]]
                        ]
                      ],
                      [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                      [sym("sys-void"), sym("munmap"), sym("stk"), sym("stk_bytes")],
                      [sym("call-void"), "rt_acr_desc_release", sym("act")],
                      [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0n, -1n],
                      [sym("ret"), -2n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("cap_b"), 0n],
                    [
                      sym("let"),
                      [[sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]]],
                      [sym("store"), sym("i64"), sym("tp"), 40n, sym("cap_b")],
                      [sym("store"), sym("i64"), sym("tp"), 48n, sym("cap_e")],
                      [sym("store"), sym("i64"), sym("tp"), 56n, sym("cap_bump")],
                      [sym("store"), sym("i64"), sym("tp"), 64n, 0n],
                      [sym("store"), sym("i64"), sym("tp"), 72n, 0n]
                    ]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("ns"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16n]],
                      [sym("ne"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 24n]],
                      [
                        sym("saved_rsp"),
                        sym("i64"),
                        [
                          sym("call"),
                          "rt_acr_ctx_init_frame",
                          [sym("+"), sym("stk"), sym("stk_bytes")],
                          [sym("sym-addr"), "rt_acr_actor_entry"],
                          sym("ns"),
                          sym("ne")
                        ]
                      ],
                      [
                        sym("budget"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slice_budget"]], 0n]
                      ],
                      [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122880n]], 0n, sym("budget")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888n]], 0n, sym("act")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896n]], 0n, sym("w")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122904n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122912n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122920n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122928n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122936n]], 0n, 0n],
                    [sym("store"), sym("i64"), sym("ap"), 0n, sym("lid")],
                    [sym("store"), sym("i64"), sym("ap"), 8n, sym("widx")],
                    [sym("store"), sym("i64"), sym("ap"), 16n, 0n],
                    [sym("store"), sym("i64"), sym("ap"), 24n, sym("saved_rsp")],
                    [sym("store"), sym("i64"), sym("ap"), 32n, sym("tc")],
                    [sym("store"), sym("i64"), sym("ap"), 40n, sym("stk")],
                    [sym("store"), sym("i64"), sym("ap"), 48n, sym("stk_bytes")],
                    [sym("store-rel"), sym("i64"), sym("ap"), 88n, 1n],
                    [sym("store"), sym("val"), sym("ap"), 104n, sym("c_fn")],
                    [sym("store"), sym("i64"), sym("ap"), 112n, 0n],
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("w")], 56n, 1n],
                    [sym("call-void"), "rt_acr_tbl_insert", sym("act")],
                    [
                      sym("let"),
                      [[sym("wake_peer"), sym("i64"), 0n], [sym("need_wake"), sym("i64"), 0n]],
                      [sym("call-void"), "rt_spin_lock", sym("w")],
                      [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                      [
                        sym("if"),
                        [
                          sym("!="),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8n],
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16n]
                        ],
                        [sym("set!"), sym("wake_peer"), 1n]
                      ],
                      [sym("set!"), sym("need_wake"), [sym("call"), "rt_acr_claim_worker_wake", sym("w")]],
                      [sym("call-void"), "rt_spin_unlock", sym("w")],
                      [
                        sym("if"),
                        [sym("!="), sym("need_wake"), 0n],
                        [sym("sys-void"), sym("futex"), [sym("+"), sym("w"), 32n], 129n, 1n, 0n, 0n, 0n]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("wake_peer"), 0n],
                        [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                      ]
                    ],
                    [sym("ret"), 1n]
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
      "rt_acr_par_fut_worker",
      null,
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("self"), sym("val"), [sym("clo-self")]],
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("self")], 4n]]],
          [sym("thunk"), sym("val"), [sym("load"), sym("val"), sym("sp"), 40n]],
          [
            sym("lo32"),
            sym("i64"),
            [sym("shr"), [sym("val->i64"), [sym("load"), sym("val"), sym("sp"), 48n]], 3n]
          ],
          [
            sym("hi32"),
            sym("i64"),
            [sym("shr"), [sym("val->i64"), [sym("load"), sym("val"), sym("sp"), 56n]], 3n]
          ],
          [
            sym("cell"),
            sym("i64"),
            [sym("or"), [sym("and"), sym("lo32"), 4294967295n], [sym("shl"), sym("hi32"), 32n]]
          ],
          [sym("res"), sym("val"), [sym("call-rt"), "rt_b_xa_try", sym("thunk")]],
          [sym("rp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("res")], 5n]]],
          [sym("tag"), sym("val"), [sym("load"), sym("val"), sym("rp"), 16n]],
          [sym("payload"), sym("val"), [sym("load"), sym("val"), sym("rp"), 24n]],
          [
            sym("is_err"),
            sym("i64"),
            [sym("if"), [sym("!="), [sym("call"), "rt_w2p_is_ok_sym", sym("tag")], 0n], 0n, 1n]
          ]
        ],
        [
          sym("let-mv"),
          [[sym("enc"), sym("i64")], [sym("eok"), sym("i64")]],
          [sym("call"), "rt_w2p_pool_try_enc", sym("payload"), sym("is_err")],
          [
            sym("let"),
            [
              [
                sym("final_st"),
                sym("i64"),
                [sym("if"), [sym("and"), [sym("=="), sym("is_err"), 0n], [sym("!="), sym("eok"), 0n]], 1n, 2n]
              ],
              [sym("lk"), sym("i64"), [sym("+"), sym("cell"), 8n]],
              [sym("whead"), sym("i64"), 0n]
            ],
            [sym("call-void"), "rt_spin_lock", sym("lk")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cell")], 40n, sym("enc")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cell")], 0n, sym("final_st")],
            [sym("set!"), sym("whead"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cell")], 16n]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cell")], 16n, 0n],
            [sym("call-void"), "rt_spin_unlock", sym("lk")],
            [
              sym("let"),
              [[sym("cur"), sym("i64"), sym("whead")]],
              [
                sym("while"),
                [sym("!="), sym("cur"), 0n],
                [
                  sym("let"),
                  [
                    [sym("wact"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
                  ],
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n, 1n],
                  [sym("call-void"), "rt_acr_wake_from_io", sym("wact")],
                  [sym("call-void"), "rt_acr_desc_release", sym("wact")],
                  [sym("set!"), sym("cur"), sym("nxt")]
                ]
              ]
            ],
            [sym("call-void"), "rt_w2p_fut_release_blk", sym("cell")],
            [sym("ret"), [null]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_par_can_cache",
      [[sym("fobj"), sym("i64")], [sym("cell"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
        [sym("if"), [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n], [sym("ret"), 0n]],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("cell"), 0n],
            [
              sym("or"),
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cell")], 24n], sym("tc")],
              [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cell"), 64n]], 0n], 0n]
            ]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("let"),
          [
            [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
            [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
            [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
            [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [
                sym("and"),
                [sym("!="), sym("ns"), 0n],
                [sym("u>="), sym("fobj"), sym("ns")],
                [sym("u<"), sym("fobj"), sym("ne")]
              ],
              [
                sym("and"),
                [sym("!="), sym("os"), 0n],
                [sym("u>="), sym("fobj"), sym("os")],
                [sym("u<"), sym("fobj"), sym("oe")]
              ]
            ],
            [sym("ret"), 1n]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_par_cache_and_free",
      [
        [sym("fut"), sym("val")],
        [sym("res"), sym("val")],
        [sym("cell"), sym("i64")],
        [sym("is_err"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("fobj0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fut")], 5n]]],
        [
          sym("if"),
          [sym("=="), [sym("call"), "rt_acr_par_can_cache", sym("fobj0"), sym("cell")], 0n],
          [sym("ret"), sym("res")]
        ],
        [
          sym("let"),
          [[sym("flk"), sym("i64"), [sym("sym-addr"), "rt_pool_fut_lock"]], [sym("freed"), sym("i64"), 0n]],
          [sym("call-void"), "rt_spin_lock", sym("flk")],
          [sym("call-void"), "rt_w2p_tc_lock_set", 32n],
          [
            sym("let"),
            [[sym("fobj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fut")], 5n]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("fobj")], 16n], sym("cell")],
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cell"), 64n]], 0n], 0n]
              ],
              [
                sym("progn"),
                [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fobj"), 8n], [sym("val->i64"), sym("res")]],
                [
                  sym("store-rel"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("fobj")],
                  16n,
                  [sym("if"), [sym("=="), sym("is_err"), 0n], 0n, 2n]
                ],
                [sym("set!"), sym("freed"), 1n]
              ]
            ]
          ],
          [sym("call-void"), "rt_w2p_tc_lock_clr", 32n],
          [sym("call-void"), "rt_spin_unlock", sym("flk")],
          [
            sym("if"),
            [sym("!="), sym("freed"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1s_fut_weak_unreg", sym("cell")],
              [sym("call-void"), "rt_w2p_fut_release_blk", sym("cell")]
            ]
          ],
          [sym("ret"), sym("res")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_par_run_chunk_entry",
      null,
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("self"), sym("val"), [sym("clo-self")]],
          [
            sym("subv"),
            sym("val"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("self")], 4n]], 40n]
          ],
          [
            sym("cnt"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("subv")], 5n]], 8n]
          ],
          [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("cnt")]],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("cnt")],
          [
            sym("let*"),
            [
              [
                sym("th"),
                sym("val"),
                [
                  sym("loadx"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("subv")], 5n]],
                  sym("i"),
                  8n,
                  16n
                ]
              ],
              [sym("rv"), sym("val"), [sym("call-clo"), sym("th")]]
            ],
            [
              sym("call-void"),
              "rt_rem_slot",
              [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5n], [sym("+"), 16n, [sym("*"), sym("i"), 8n]]],
              [sym("val->i64"), sym("rv")]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), sym("out")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_par_slice_vec",
      [[sym("v"), sym("val")], [sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("cnt"), sym("i64"), [sym("-"), sym("hi"), sym("lo")]],
          [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("cnt")]],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("cnt")],
          [
            sym("let"),
            [
              [
                sym("el"),
                sym("val"),
                [
                  sym("loadx"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                  [sym("+"), sym("lo"), sym("i")],
                  8n,
                  16n
                ]
              ]
            ],
            [
              sym("call-void"),
              "rt_rem_slot",
              [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5n], [sym("+"), 16n, [sym("*"), sym("i"), 8n]]],
              [sym("val->i64"), sym("el")]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), sym("out")]
      ]
    ]
  ];
}

/** Return Alien-S v2 public ACR ABI routines: future, force, pmap, pmap-vec, pfold, par-run. */
// local
function xaAcrParAbiRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_future",
      [[sym("thunk"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("thunk")], 7n], 4n],
        [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [null]]]
      ],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("let"),
          [[sym("fp"), sym("i64"), [sym("call"), "rt_alloc", 24n]]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n, 6320n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 16n, 1n],
          [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fp"), 8n], [sym("val->i64"), sym("thunk")]],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("fp"), 5n]]]
        ]
      ],
      [sym("call-void"), "rt_acr_ensure_sched"],
      [sym("call-void"), "rt_w2p_fut_drain_dead", [sym("tc-load"), sym("base")]],
      [
        sym("let*"),
        [
          [sym("fp0"), sym("i64"), [sym("call"), "rt_alloc", 24n]],
          [sym("fval"), sym("val"), [sym("i64->val"), [sym("or"), sym("fp0"), 5n]]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp0")], 0n, 6320n],
        [sym("store"), sym("val"), [sym("i64->ptr"), sym("fp0")], 8n, [null]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp0")], 16n, 1n],
        [
          sym("let"),
          [[sym("cell"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", 0n]]],
          [
            sym("if"),
            [sym("=="), sym("cell"), 0n],
            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cell")]]],
            [sym("store"), sym("i64"), sym("cp"), 0n, 0n],
            [sym("store"), sym("i64"), sym("cp"), 8n, 0n],
            [sym("store"), sym("i64"), sym("cp"), 16n, 0n],
            [sym("store"), sym("i64"), sym("cp"), 24n, [sym("tc-load"), sym("base")]],
            [sym("store"), sym("i64"), sym("cp"), 32n, 0n],
            [sym("store"), sym("i64"), sym("cp"), 40n, 0n],
            [sym("store"), sym("i64"), sym("cp"), 48n, 0n],
            [sym("store"), sym("i64"), sym("cp"), 56n, 2n],
            [sym("store"), sym("i64"), sym("cp"), 64n, 0n]
          ],
          [
            sym("let"),
            [
              [
                sym("wreg"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_w1s_fut_weak_reg",
                  [sym("-"), [sym("val->i64"), sym("fval")], 5n],
                  sym("cell"),
                  0n
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("wreg"), 0n],
              [
                sym("let"),
                [
                  [
                    sym("wclo"),
                    sym("val"),
                    [sym("call"), "rt_alloc_clo", [sym("sym-addr"), "rt_acr_par_fut_worker"], 0n, 3n, [null]]
                  ]
                ],
                [
                  sym("store"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4n]],
                  48n,
                  [sym("fix-word"), [sym("shl"), [sym("and"), sym("cell"), 4294967295n], 3n]]
                ],
                [
                  sym("store"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4n]],
                  56n,
                  [sym("fix-word"), [sym("shl"), [sym("shr"), sym("cell"), 32n], 3n]]
                ],
                [
                  sym("call-void"),
                  "rt_rem_slot",
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("wclo")], 4n], 40n],
                  [sym("val->i64"), sym("thunk")]
                ],
                [
                  sym("let"),
                  [[sym("sp_rc"), sym("i64"), [sym("call"), "rt_acr_par_spawn_green", sym("wclo")]]],
                  [
                    sym("if"),
                    [sym("=="), sym("sp_rc"), 1n],
                    [
                      sym("progn"),
                      [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("fval")], 5n]],
                        16n,
                        sym("cell")
                      ],
                      [sym("ret"), sym("fval")]
                    ]
                  ],
                  [sym("call-void"), "rt_w1s_fut_weak_unreg", sym("cell")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cell")], 8n, 4096n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cell")], 16n, 0n],
                  [sym("call-void"), "rt_w2p_msg_free", sym("cell")],
                  [
                    sym("if"),
                    [sym("=="), sym("sp_rc"), -2n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_par_msg_xfer_cell"]],
                      [sym("ret"), [null]]
                    ]
                  ]
                ]
              ],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cell")], 8n, 4096n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cell")], 16n, 0n],
                [sym("call-void"), "rt_w2p_msg_free", sym("cell")]
              ]
            ],
            [
              sym("let"),
              [[sym("fp"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fval")], 5n]]],
              [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fp"), 8n], [sym("val->i64"), sym("thunk")]],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("fp")], 16n, 1n],
              [sym("ret"), sym("fval")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_force",
      [[sym("fut"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w2p_fut_drain_dead", [sym("tc-load"), sym("base")]],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("fut")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              176n
            ]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_par_msg_not_fut"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("st"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 16n]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("st"), 0n],
            [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("st"), 2n],
            [
              sym("let"),
              [
                [
                  sym("emsg"),
                  sym("val"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]
                ]
              ],
              [sym("call-void"), "rt_fatal_str", sym("emsg")],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("st"), 1n],
            [
              sym("let*"),
              [
                [sym("th"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
                [sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task", sym("th"), 0n, 0n]],
                [sym("fobj0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fut")], 5n]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("call"), "rt_acr_par_can_cache", sym("fobj0"), 0n], 0n],
                [
                  sym("let"),
                  [[sym("flk"), sym("i64"), [sym("sym-addr"), "rt_pool_fut_lock"]]],
                  [sym("call-void"), "rt_spin_lock", sym("flk")],
                  [sym("call-void"), "rt_w2p_tc_lock_set", 32n],
                  [
                    sym("let"),
                    [[sym("fobj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fut")], 5n]]],
                    [
                      sym("if"),
                      [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("fobj")], 16n], 1n],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fobj"), 8n], [sym("val->i64"), sym("rv")]],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("fobj")], 16n, 0n]
                      ]
                    ]
                  ],
                  [sym("call-void"), "rt_w2p_tc_lock_clr", 32n],
                  [sym("call-void"), "rt_spin_unlock", sym("flk")]
                ]
              ],
              [sym("ret"), sym("rv")]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("cell"), sym("i64"), sym("st")],
              [sym("cst"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cell")], 0n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("cst"), 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_par_msg_sb_fut"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [sym("wnode"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 24n]]],
                    [sym("lk"), sym("i64"), [sym("+"), sym("cell"), 8n]],
                    [sym("enqueued"), sym("i64"), 0n]
                  ],
                  [sym("call-void"), "rt_spin_lock", sym("lk")],
                  [sym("set!"), sym("cst"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cell")], 0n]],
                  [
                    sym("if"),
                    [sym("=="), sym("cst"), 0n],
                    [
                      sym("progn"),
                      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 216n, 0n],
                      [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("act")], 208n, 1n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wnode")], 0n, sym("act")],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("wnode")],
                        8n,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cell")], 16n]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wnode")], 16n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cell")], 16n, sym("wnode")],
                      [sym("set!"), sym("enqueued"), 1n]
                    ]
                  ],
                  [sym("call-void"), "rt_spin_unlock", sym("lk")],
                  [
                    sym("if"),
                    [sym("!="), sym("enqueued"), 0n],
                    [
                      sym("progn"),
                      [
                        sym("while"),
                        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("wnode")], 16n], 0n],
                        [sym("call-void"), "rt_acr_park_wait_io", sym("act")]
                      ],
                      [sym("set!"), sym("cst"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cell")], 0n]]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("let"),
              [[sym("enc"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cell")], 40n]]],
              [
                sym("if"),
                [sym("=="), sym("cst"), 1n],
                [
                  sym("let"),
                  [[sym("dv"), sym("val"), [sym("call"), "rt_w2p_pool_dec_out", sym("enc"), 1n]]],
                  [sym("tailcall"), "rt_acr_par_cache_and_free", sym("fut"), sym("dv"), sym("cell"), 0n]
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("err_msg"), sym("val"), [sym("call"), "rt_w2p_pool_dec_out", sym("enc"), 1n]],
                  [
                    sym("emsg"),
                    sym("val"),
                    [
                      sym("if"),
                      [sym("=="), [sym("and"), [sym("val->i64"), sym("err_msg")], 7n], 2n],
                      sym("err_msg"),
                      [sym("call"), "rt_b_format_sexp", sym("err_msg")]
                    ]
                  ]
                ],
                [sym("call"), "rt_acr_par_cache_and_free", sym("fut"), sym("emsg"), sym("cell"), 1n],
                [sym("call-void"), "rt_fatal_str", sym("emsg")],
                [sym("ret"), [null]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_pmap_vec",
      [[sym("fn"), sym("val")], [sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("fn")], 7n], 4n],
        [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [null]]]
      ],
      [
        sym("let"),
        [[sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wv"), 7n], 5n],
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5n]], 0n], 248n],
              104n
            ]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5n]], 8n]]],
          [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), [sym("call"), "rt_w2p_alloc_vec_nil", 0n]]],
          [
            sym("if"),
            [sym("or"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n], [sym("<"), sym("n"), 4n]],
            [
              sym("let"),
              [
                [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                [sym("av"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 1n]],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [sym("call-void"), "rt_w1s_sb_tick"],
                [
                  sym("let"),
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
                    ]
                  ],
                  [
                    sym("call-void"),
                    "rt_rem_slot",
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("av")], 5n], 16n],
                    [sym("val->i64"), sym("el")]
                  ],
                  [
                    sym("let"),
                    [[sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5n], [sym("+"), 16n, [sym("*"), sym("i"), 8n]]],
                      [sym("val->i64"), sym("rv")]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("ret"), sym("out")]
            ]
          ],
          [sym("call-void"), "rt_acr_ensure_sched"],
          [
            sym("let*"),
            [
              [
                sym("nw"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0n]
              ],
              [sym("nc0"), sym("i64"), [sym("shl"), sym("nw"), 2n]],
              [
                sym("nc1"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("<"), sym("nc0"), 2n],
                  2n,
                  [sym("if"), [sym(">"), sym("nc0"), 64n], 64n, sym("nc0")]
                ]
              ],
              [sym("nchunks"), sym("i64"), [sym("if"), [sym(">"), sym("nc1"), sym("n")], sym("n"), sym("nc1")]],
              [sym("cfuts"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("nchunks")]],
              [sym("c"), sym("i64"), 1n]
            ],
            [
              sym("while"),
              [sym("<"), sym("c"), sym("nchunks")],
              [
                sym("let*"),
                [
                  [sym("lo"), sym("i64"), [sym("udiv"), [sym("*"), sym("c"), sym("n")], sym("nchunks")]],
                  [
                    sym("hi"),
                    sym("i64"),
                    [sym("udiv"), [sym("*"), [sym("+"), sym("c"), 1n], sym("n")], sym("nchunks")]
                  ],
                  [sym("subv"), sym("val"), [sym("call"), "rt_acr_par_slice_vec", sym("v"), sym("lo"), sym("hi")]],
                  [
                    sym("cclo"),
                    sym("val"),
                    [sym("call"), "rt_alloc_clo", [sym("sym-addr"), "rt_w2p_pmap_chunk_entry"], 0n, 4n, [null]]
                  ]
                ],
                [
                  sym("store"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cclo")], 4n]],
                  56n,
                  [sym("fix-word"), 0n]
                ],
                [
                  sym("store"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cclo")], 4n]],
                  64n,
                  [sym("fix-word"), [sym("shl"), [sym("-"), sym("hi"), sym("lo")], 3n]]
                ],
                [
                  sym("call-void"),
                  "rt_rem_slot",
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("cclo")], 4n], 40n],
                  [sym("val->i64"), sym("fn")]
                ],
                [
                  sym("call-void"),
                  "rt_rem_slot",
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("cclo")], 4n], 48n],
                  [sym("val->i64"), sym("subv")]
                ],
                [
                  sym("let"),
                  [[sym("f"), sym("val"), [sym("call"), "rt_acr_future", sym("cclo")]]],
                  [
                    sym("call-void"),
                    "rt_rem_slot",
                    [
                      sym("+"),
                      [sym("-"), [sym("val->i64"), sym("cfuts")], 5n],
                      [sym("+"), 16n, [sym("*"), sym("c"), 8n]]
                    ],
                    [sym("val->i64"), sym("f")]
                  ]
                ]
              ],
              [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]]
            ],
            [
              sym("let*"),
              [
                [sym("hi0"), sym("i64"), [sym("udiv"), sym("n"), sym("nchunks")]],
                [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                [sym("av"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 1n]],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("hi0")],
                [
                  sym("let"),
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
                    ]
                  ],
                  [
                    sym("call-void"),
                    "rt_rem_slot",
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("av")], 5n], 16n],
                    [sym("val->i64"), sym("el")]
                  ],
                  [
                    sym("let"),
                    [[sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5n], [sym("+"), 16n, [sym("*"), sym("i"), 8n]]],
                      [sym("val->i64"), sym("rv")]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [
                sym("let"),
                [[sym("wp"), sym("i64"), sym("hi0")], [sym("ci"), sym("i64"), 1n]],
                [
                  sym("while"),
                  [sym("<"), sym("ci"), sym("nchunks")],
                  [
                    sym("let*"),
                    [
                      [
                        sym("f"),
                        sym("val"),
                        [
                          sym("loadx"),
                          sym("val"),
                          [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cfuts")], 5n]],
                          sym("ci"),
                          8n,
                          16n
                        ]
                      ],
                      [sym("subres"), sym("val"), [sym("call"), "rt_acr_force", sym("f")]],
                      [
                        sym("sn"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("subres")], 5n]], 8n]
                      ],
                      [sym("si"), sym("i64"), 0n]
                    ],
                    [
                      sym("while"),
                      [sym("<"), sym("si"), sym("sn")],
                      [
                        sym("let"),
                        [
                          [
                            sym("el"),
                            sym("val"),
                            [
                              sym("loadx"),
                              sym("val"),
                              [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("subres")], 5n]],
                              sym("si"),
                              8n,
                              16n
                            ]
                          ]
                        ],
                        [
                          sym("call-void"),
                          "rt_rem_slot",
                          [
                            sym("+"),
                            [sym("-"), [sym("val->i64"), sym("out")], 5n],
                            [sym("+"), 16n, [sym("*"), sym("wp"), 8n]]
                          ],
                          [sym("val->i64"), sym("el")]
                        ]
                      ],
                      [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1n]],
                      [sym("set!"), sym("si"), [sym("+"), sym("si"), 1n]]
                    ]
                  ],
                  [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1n]]
                ]
              ],
              [sym("ret"), sym("out")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_pmap",
      [[sym("fn"), sym("val")], [sym("xs"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("progn"), [sym("call-void"), "rt_sb_cap_err"], [sym("ret"), [null]]]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("fn")], 7n], 4n],
        [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [null]]]
      ],
      [sym("if"), [sym("=="), [sym("val->i64"), sym("xs")], 7n], [sym("ret"), [null]]],
      [
        sym("let"),
        [[sym("cur"), sym("val"), sym("xs")], [sym("cnt"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("!="), [sym("val->i64"), sym("cur")], 7n],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
            [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
          ],
          [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]],
          [
            sym("set!"),
            sym("cur"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("cnt"), 4n],
          [
            sym("let"),
            [
              [sym("racc"), sym("val"), [null]],
              [sym("c3"), sym("val"), sym("xs")],
              [sym("av"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 1n]]
            ],
            [
              sym("while"),
              [sym("=="), [sym("and"), [sym("val->i64"), sym("c3")], 7n], 1n],
              [
                sym("let"),
                [
                  [
                    sym("hd"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c3")], 1n]], 8n]
                  ],
                  [
                    sym("tl"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c3")], 1n]], 16n]
                  ]
                ],
                [sym("set!"), sym("c3"), sym("tl")],
                [
                  sym("call-void"),
                  "rt_rem_slot",
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("av")], 5n], 16n],
                  [sym("val->i64"), sym("hd")]
                ],
                [
                  sym("let"),
                  [[sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
                  [sym("set!"), sym("racc"), [sym("call"), "rt_b_cons", sym("rv"), sym("racc")]]
                ]
              ]
            ],
            [sym("ret"), [sym("call"), "rt_b_reverse", sym("racc")]]
          ]
        ],
        [
          sym("let"),
          [
            [sym("v"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("cnt")]],
            [sym("c2"), sym("val"), sym("xs")],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("cnt")],
            [
              sym("let"),
              [
                [
                  sym("hd"),
                  sym("val"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]], 8n]
                ],
                [
                  sym("tl"),
                  sym("val"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]], 16n]
                ]
              ],
              [
                sym("call-void"),
                "rt_rem_slot",
                [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5n], [sym("+"), 16n, [sym("*"), sym("i"), 8n]]],
                [sym("val->i64"), sym("hd")]
              ],
              [sym("set!"), sym("c2"), sym("tl")]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [
            sym("let"),
            [
              [sym("rv"), sym("val"), [sym("call"), "rt_acr_pmap_vec", sym("fn"), sym("v")]],
              [sym("acc"), sym("val"), [null]],
              [sym("k"), sym("i64"), [sym("-"), sym("cnt"), 1n]]
            ],
            [
              sym("while"),
              [sym(">="), sym("k"), 0n],
              [
                sym("let"),
                [
                  [
                    sym("el"),
                    sym("val"),
                    [
                      sym("loadx"),
                      sym("val"),
                      [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rv")], 5n]],
                      sym("k"),
                      8n,
                      16n
                    ]
                  ]
                ],
                [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("el"), sym("acc")]]
              ],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
            ],
            [sym("ret"), sym("acc")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_pfold",
      [
        [sym("map_fn"), sym("val")],
        [sym("combine"), sym("val")],
        [sym("init"), sym("val")],
        [sym("xs"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), [sym("and"), [sym("val->i64"), sym("map_fn")], 7n], 4n],
          [sym("!="), [sym("and"), [sym("val->i64"), sym("combine")], 7n], 4n]
        ],
        [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [null]]]
      ],
      [sym("if"), [sym("=="), [sym("val->i64"), sym("xs")], 7n], [sym("ret"), sym("init")]],
      [
        sym("let"),
        [
          [sym("is_list"), sym("i64"), 0n],
          [sym("sub"), sym("i64"), 0n],
          [sym("n"), sym("i64"), 0n],
          [sym("wx"), sym("i64"), [sym("val->i64"), sym("xs")]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("and"), sym("wx"), 7n], 1n],
          [
            sym("let"),
            [[sym("cur"), sym("val"), sym("xs")]],
            [sym("set!"), sym("is_list"), 1n],
            [
              sym("while"),
              [sym("!="), [sym("val->i64"), sym("cur")], 7n],
              [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
                [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
              ],
              [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]],
              [
                sym("set!"),
                sym("cur"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), [sym("and"), sym("wx"), 7n], 5n],
            [
              sym("progn"),
              [
                sym("set!"),
                sym("sub"),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wx"), 5n]], 0n], 248n]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("sub"), 104n],
                  [sym("=="), sym("sub"), 136n],
                  [sym("=="), sym("sub"), 56n],
                  [sym("=="), sym("sub"), 88n],
                  [sym("=="), sym("sub"), 184n],
                  [sym("=="), sym("sub"), 248n]
                ],
                [sym("set!"), sym("n"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wx"), 5n]], 8n]],
                [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [null]]]
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [null]]]
          ]
        ],
        [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), sym("init")]],
        [
          sym("if"),
          [sym("or"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n], [sym("<"), sym("n"), 64n]],
          [
            sym("let*"),
            [
              [sym("k0"), sym("i64"), [sym("shr"), sym("n"), 5n]],
              [
                sym("nchunks"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("<"), sym("k0"), 1n],
                  1n,
                  [sym("if"), [sym(">"), sym("k0"), 4096n], 4096n, sym("k0")]
                ]
              ],
              [sym("c"), sym("i64"), 0n],
              [sym("idx"), sym("i64"), 0n],
              [sym("cur"), sym("val"), sym("xs")],
              [sym("total"), sym("val"), sym("init")],
              [sym("av1"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 1n]],
              [sym("av2"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 2n]]
            ],
            [
              sym("while"),
              [sym("<"), sym("c"), sym("nchunks")],
              [
                sym("let"),
                [
                  [
                    sym("hi"),
                    sym("i64"),
                    [sym("udiv"), [sym("*"), [sym("+"), sym("c"), 1n], sym("n")], sym("nchunks")]
                  ],
                  [sym("cacc"), sym("val"), sym("init")]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("idx"), sym("hi")],
                  [sym("call-void"), "rt_w1s_sb_tick"],
                  [
                    sym("let"),
                    [[sym("el"), sym("val"), [null]]],
                    [
                      sym("if"),
                      [sym("!="), sym("is_list"), 0n],
                      [
                        sym("progn"),
                        [
                          sym("set!"),
                          sym("el"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
                        ],
                        [
                          sym("set!"),
                          sym("cur"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
                        ]
                      ],
                      [sym("set!"), sym("el"), [sym("call"), "rt_w2p_coll_elem", sym("xs"), sym("idx")]]
                    ],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("av1")], 5n], 16n],
                      [sym("val->i64"), sym("el")]
                    ],
                    [
                      sym("let"),
                      [[sym("mv"), sym("val"), [sym("call"), "rt_call_clo_task_vec", sym("map_fn"), sym("av1")]]],
                      [
                        sym("call-void"),
                        "rt_rem_slot",
                        [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5n], 16n],
                        [sym("val->i64"), sym("cacc")]
                      ],
                      [
                        sym("call-void"),
                        "rt_rem_slot",
                        [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5n], 24n],
                        [sym("val->i64"), sym("mv")]
                      ],
                      [sym("set!"), sym("cacc"), [sym("call"), "rt_call_clo_task_vec", sym("combine"), sym("av2")]]
                    ]
                  ],
                  [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1n]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("c"), 0n],
                  [sym("set!"), sym("total"), sym("cacc")],
                  [
                    sym("progn"),
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5n], 16n],
                      [sym("val->i64"), sym("total")]
                    ],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5n], 24n],
                      [sym("val->i64"), sym("cacc")]
                    ],
                    [sym("set!"), sym("total"), [sym("call"), "rt_call_clo_task_vec", sym("combine"), sym("av2")]]
                  ]
                ]
              ],
              [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]]
            ],
            [sym("ret"), sym("total")]
          ]
        ],
        [sym("call-void"), "rt_acr_ensure_sched"],
        [
          sym("let"),
          [[sym("coll"), sym("val"), sym("xs")]],
          [
            sym("if"),
            [sym("!="), sym("is_list"), 0n],
            [
              sym("let"),
              [
                [sym("v"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                [sym("c2"), sym("val"), sym("xs")],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [
                  sym("let"),
                  [
                    [
                      sym("hd"),
                      sym("val"),
                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]], 8n]
                    ],
                    [
                      sym("tl"),
                      sym("val"),
                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]], 16n]
                    ]
                  ],
                  [
                    sym("call-void"),
                    "rt_rem_slot",
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5n], [sym("+"), 16n, [sym("*"), sym("i"), 8n]]],
                    [sym("val->i64"), sym("hd")]
                  ],
                  [sym("set!"), sym("c2"), sym("tl")]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("set!"), sym("coll"), sym("v")],
              [sym("set!"), sym("sub"), 104n]
            ]
          ],
          [
            sym("let*"),
            [
              [
                sym("nw"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0n]
              ],
              [sym("max_c0"), sym("i64"), [sym("shl"), sym("nw"), 2n]],
              [
                sym("max_c"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("<"), sym("max_c0"), 2n],
                  2n,
                  [sym("if"), [sym(">"), sym("max_c0"), 64n], 64n, sym("max_c0")]
                ]
              ],
              [sym("k0"), sym("i64"), [sym("shr"), sym("n"), 5n]],
              [
                sym("nchunks"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("<"), sym("k0"), 2n],
                  2n,
                  [sym("if"), [sym(">"), sym("k0"), sym("max_c")], sym("max_c"), sym("k0")]
                ]
              ],
              [sym("cfuts"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("nchunks")]],
              [sym("c"), sym("i64"), 1n]
            ],
            [
              sym("while"),
              [sym("<"), sym("c"), sym("nchunks")],
              [
                sym("let*"),
                [
                  [sym("lo"), sym("i64"), [sym("udiv"), [sym("*"), sym("c"), sym("n")], sym("nchunks")]],
                  [
                    sym("hi"),
                    sym("i64"),
                    [sym("udiv"), [sym("*"), [sym("+"), sym("c"), 1n], sym("n")], sym("nchunks")]
                  ],
                  [sym("c_coll"), sym("val"), sym("coll")],
                  [sym("c_lo"), sym("i64"), sym("lo")],
                  [sym("c_hi"), sym("i64"), sym("hi")]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 104n],
                  [
                    sym("progn"),
                    [
                      sym("set!"),
                      sym("c_coll"),
                      [sym("call"), "rt_acr_par_slice_vec", sym("coll"), sym("lo"), sym("hi")]
                    ],
                    [sym("set!"), sym("c_lo"), 0n],
                    [sym("set!"), sym("c_hi"), [sym("-"), sym("hi"), sym("lo")]]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("cclo"),
                      sym("val"),
                      [sym("call"), "rt_alloc_clo", [sym("sym-addr"), "rt_w2p_pfold_chunk_entry"], 0n, 6n, [null]]
                    ]
                  ],
                  [
                    sym("store"),
                    sym("val"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cclo")], 4n]],
                    72n,
                    [sym("fix-word"), [sym("shl"), sym("c_lo"), 3n]]
                  ],
                  [
                    sym("store"),
                    sym("val"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cclo")], 4n]],
                    80n,
                    [sym("fix-word"), [sym("shl"), sym("c_hi"), 3n]]
                  ],
                  [
                    sym("call-void"),
                    "rt_rem_slot",
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("cclo")], 4n], 40n],
                    [sym("val->i64"), sym("map_fn")]
                  ],
                  [
                    sym("call-void"),
                    "rt_rem_slot",
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("cclo")], 4n], 48n],
                    [sym("val->i64"), sym("combine")]
                  ],
                  [
                    sym("call-void"),
                    "rt_rem_slot",
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("cclo")], 4n], 56n],
                    [sym("val->i64"), sym("init")]
                  ],
                  [
                    sym("call-void"),
                    "rt_rem_slot",
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("cclo")], 4n], 64n],
                    [sym("val->i64"), sym("c_coll")]
                  ],
                  [
                    sym("let"),
                    [[sym("f"), sym("val"), [sym("call"), "rt_acr_future", sym("cclo")]]],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [
                        sym("+"),
                        [sym("-"), [sym("val->i64"), sym("cfuts")], 5n],
                        [sym("+"), 16n, [sym("*"), sym("c"), 8n]]
                      ],
                      [sym("val->i64"), sym("f")]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]]
            ],
            [
              sym("let*"),
              [
                [sym("hi0"), sym("i64"), [sym("udiv"), sym("n"), sym("nchunks")]],
                [sym("acc"), sym("val"), sym("init")],
                [sym("av1"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 1n]],
                [sym("av2"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 2n]],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("hi0")],
                [
                  sym("let"),
                  [
                    [
                      sym("el"),
                      sym("val"),
                      [
                        sym("if"),
                        [sym("=="), sym("sub"), 104n],
                        [
                          sym("loadx"),
                          sym("val"),
                          [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("coll")], 5n]],
                          sym("i"),
                          8n,
                          16n
                        ],
                        [sym("call"), "rt_w2p_coll_elem", sym("coll"), sym("i")]
                      ]
                    ]
                  ],
                  [
                    sym("call-void"),
                    "rt_rem_slot",
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("av1")], 5n], 16n],
                    [sym("val->i64"), sym("el")]
                  ],
                  [
                    sym("let"),
                    [[sym("mv"), sym("val"), [sym("call"), "rt_call_clo_task_vec", sym("map_fn"), sym("av1")]]],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5n], 16n],
                      [sym("val->i64"), sym("acc")]
                    ],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5n], 24n],
                      [sym("val->i64"), sym("mv")]
                    ],
                    [sym("set!"), sym("acc"), [sym("call"), "rt_call_clo_task_vec", sym("combine"), sym("av2")]]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [
                sym("let"),
                [[sym("ci"), sym("i64"), 1n]],
                [
                  sym("while"),
                  [sym("<"), sym("ci"), sym("nchunks")],
                  [
                    sym("let*"),
                    [
                      [
                        sym("f"),
                        sym("val"),
                        [
                          sym("loadx"),
                          sym("val"),
                          [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cfuts")], 5n]],
                          sym("ci"),
                          8n,
                          16n
                        ]
                      ],
                      [sym("cr"), sym("val"), [sym("call"), "rt_acr_force", sym("f")]]
                    ],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5n], 16n],
                      [sym("val->i64"), sym("acc")]
                    ],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5n], 24n],
                      [sym("val->i64"), sym("cr")]
                    ],
                    [sym("set!"), sym("acc"), [sym("call"), "rt_call_clo_task_vec", sym("combine"), sym("av2")]]
                  ],
                  [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1n]]
                ]
              ],
              [sym("ret"), sym("acc")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_par_run",
      [[sym("thunks"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("wt"), sym("i64"), [sym("val->i64"), sym("thunks")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wt"), 7n], 5n],
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wt"), 5n]], 0n], 248n],
              104n
            ]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wt"), 5n]], 8n]],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("n")],
            [
              sym("let"),
              [
                [
                  sym("th"),
                  sym("val"),
                  [
                    sym("loadx"),
                    sym("val"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5n]],
                    sym("i"),
                    8n,
                    16n
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("th")], 7n], 4n],
                [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [null]]]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), [sym("call"), "rt_w2p_alloc_vec_nil", 0n]]],
          [
            sym("if"),
            [sym("or"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n], [sym("=="), sym("n"), 1n]],
            [
              sym("let"),
              [
                [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                [sym("k"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("n")],
                [sym("call-void"), "rt_w1s_sb_tick"],
                [
                  sym("let*"),
                  [
                    [
                      sym("th"),
                      sym("val"),
                      [
                        sym("loadx"),
                        sym("val"),
                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5n]],
                        sym("k"),
                        8n,
                        16n
                      ]
                    ],
                    [sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task", sym("th"), 0n, 0n]]
                  ],
                  [
                    sym("call-void"),
                    "rt_rem_slot",
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5n], [sym("+"), 16n, [sym("*"), sym("k"), 8n]]],
                    [sym("val->i64"), sym("rv")]
                  ]
                ],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
              ],
              [sym("ret"), sym("out")]
            ]
          ],
          [sym("call-void"), "rt_acr_ensure_sched"],
          [
            sym("let*"),
            [
              [
                sym("nw"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0n]
              ],
              [sym("max_dir0"), sym("i64"), [sym("shl"), sym("nw"), 2n]],
              [
                sym("max_dir"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("<"), sym("max_dir0"), 16n],
                  16n,
                  [sym("if"), [sym(">"), sym("max_dir0"), 64n], 64n, sym("max_dir0")]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("<="), sym("n"), sym("max_dir")],
              [
                sym("let"),
                [
                  [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                  [sym("k"), sym("i64"), 1n]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("k"), sym("n")],
                  [
                    sym("let*"),
                    [
                      [
                        sym("th"),
                        sym("val"),
                        [
                          sym("loadx"),
                          sym("val"),
                          [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5n]],
                          sym("k"),
                          8n,
                          16n
                        ]
                      ],
                      [sym("f"), sym("val"), [sym("call"), "rt_acr_future", sym("th")]]
                    ],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5n], [sym("+"), 16n, [sym("*"), sym("k"), 8n]]],
                      [sym("val->i64"), sym("f")]
                    ]
                  ],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                ],
                [
                  sym("let*"),
                  [
                    [
                      sym("th0"),
                      sym("val"),
                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5n]], 16n]
                    ],
                    [sym("r0"), sym("val"), [sym("call"), "rt_call_clo_task", sym("th0"), 0n, 0n]]
                  ],
                  [
                    sym("call-void"),
                    "rt_rem_slot",
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5n], 16n],
                    [sym("val->i64"), sym("r0")]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("m"), sym("i64"), 1n]],
                  [
                    sym("while"),
                    [sym("<"), sym("m"), sym("n")],
                    [
                      sym("let*"),
                      [
                        [
                          sym("f"),
                          sym("val"),
                          [
                            sym("loadx"),
                            sym("val"),
                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("out")], 5n]],
                            sym("m"),
                            8n,
                            16n
                          ]
                        ],
                        [sym("rm"), sym("val"), [sym("call"), "rt_acr_force", sym("f")]]
                      ],
                      [
                        sym("call-void"),
                        "rt_rem_slot",
                        [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5n], [sym("+"), 16n, [sym("*"), sym("m"), 8n]]],
                        [sym("val->i64"), sym("rm")]
                      ]
                    ],
                    [sym("set!"), sym("m"), [sym("+"), sym("m"), 1n]]
                  ]
                ],
                [sym("ret"), sym("out")]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("nchunks"), sym("i64"), sym("max_dir")],
                [sym("cfuts"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("nchunks")]],
                [sym("c"), sym("i64"), 1n]
              ],
              [
                sym("while"),
                [sym("<"), sym("c"), sym("nchunks")],
                [
                  sym("let*"),
                  [
                    [sym("lo"), sym("i64"), [sym("udiv"), [sym("*"), sym("c"), sym("n")], sym("nchunks")]],
                    [
                      sym("hi"),
                      sym("i64"),
                      [sym("udiv"), [sym("*"), [sym("+"), sym("c"), 1n], sym("n")], sym("nchunks")]
                    ],
                    [
                      sym("subv"),
                      sym("val"),
                      [sym("call"), "rt_acr_par_slice_vec", sym("thunks"), sym("lo"), sym("hi")]
                    ],
                    [
                      sym("cclo"),
                      sym("val"),
                      [sym("call"), "rt_alloc_clo", [sym("sym-addr"), "rt_acr_par_run_chunk_entry"], 0n, 1n, [null]]
                    ]
                  ],
                  [
                    sym("call-void"),
                    "rt_rem_slot",
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("cclo")], 4n], 40n],
                    [sym("val->i64"), sym("subv")]
                  ],
                  [
                    sym("let"),
                    [[sym("f"), sym("val"), [sym("call"), "rt_acr_future", sym("cclo")]]],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [
                        sym("+"),
                        [sym("-"), [sym("val->i64"), sym("cfuts")], 5n],
                        [sym("+"), 16n, [sym("*"), sym("c"), 8n]]
                      ],
                      [sym("val->i64"), sym("f")]
                    ]
                  ]
                ],
                [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]]
              ],
              [
                sym("let*"),
                [
                  [sym("hi0"), sym("i64"), [sym("udiv"), sym("n"), sym("nchunks")]],
                  [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                  [sym("k"), sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("k"), sym("hi0")],
                  [
                    sym("let*"),
                    [
                      [
                        sym("th"),
                        sym("val"),
                        [
                          sym("loadx"),
                          sym("val"),
                          [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5n]],
                          sym("k"),
                          8n,
                          16n
                        ]
                      ],
                      [sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task", sym("th"), 0n, 0n]]
                    ],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5n], [sym("+"), 16n, [sym("*"), sym("k"), 8n]]],
                      [sym("val->i64"), sym("rv")]
                    ]
                  ],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                ],
                [
                  sym("let"),
                  [[sym("wp"), sym("i64"), sym("hi0")], [sym("ci"), sym("i64"), 1n]],
                  [
                    sym("while"),
                    [sym("<"), sym("ci"), sym("nchunks")],
                    [
                      sym("let*"),
                      [
                        [
                          sym("f"),
                          sym("val"),
                          [
                            sym("loadx"),
                            sym("val"),
                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cfuts")], 5n]],
                            sym("ci"),
                            8n,
                            16n
                          ]
                        ],
                        [sym("subres"), sym("val"), [sym("call"), "rt_acr_force", sym("f")]],
                        [
                          sym("sn"),
                          sym("i64"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("subres")], 5n]], 8n]
                        ],
                        [sym("si"), sym("i64"), 0n]
                      ],
                      [
                        sym("while"),
                        [sym("<"), sym("si"), sym("sn")],
                        [
                          sym("let"),
                          [
                            [
                              sym("el"),
                              sym("val"),
                              [
                                sym("loadx"),
                                sym("val"),
                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("subres")], 5n]],
                                sym("si"),
                                8n,
                                16n
                              ]
                            ]
                          ],
                          [
                            sym("call-void"),
                            "rt_rem_slot",
                            [
                              sym("+"),
                              [sym("-"), [sym("val->i64"), sym("out")], 5n],
                              [sym("+"), 16n, [sym("*"), sym("wp"), 8n]]
                            ],
                            [sym("val->i64"), sym("el")]
                          ]
                        ],
                        [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1n]],
                        [sym("set!"), sym("si"), [sym("+"), sym("si"), 1n]]
                      ]
                    ],
                    [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1n]]
                  ]
                ],
                [sym("ret"), sym("out")]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Return the complete list of trusted Alien-S v2 forms for the ACR structured parallelism module. */
export function xaAcrParForms(): unknown {
  return xaAcrParConcat([xaAcrParDataForms(), xaAcrParHelperRoutines(), xaAcrParAbiRoutines()]);
}

/** Return the exact signature allowlist matching every (routine ...) in xa-acr-par-forms. */
export function xaAcrParExpectedSigs(): unknown {
  return [
    ["rt_acr_par_spawn_green", ["val"], ["i64"]],
    ["rt_acr_par_fut_worker", null, ["val"]],
    ["rt_acr_par_can_cache", ["i64", "i64"], ["i64"]],
    ["rt_acr_par_cache_and_free", ["val", "val", "i64", "i64"], ["val"]],
    ["rt_acr_par_run_chunk_entry", null, ["val"]],
    ["rt_acr_par_slice_vec", ["val", "i64", "i64"], ["val"]],
    ["rt_acr_future", ["val"], ["val"]],
    ["rt_acr_force", ["val"], ["val"]],
    ["rt_acr_pmap_vec", ["val", "val"], ["val"]],
    ["rt_acr_pmap", ["val", "val"], ["val"]],
    ["rt_acr_pfold", ["val", "val", "val", "val"], ["val"]],
    ["rt_acr_par_run", ["val"], ["val"]]
  ];
}

/** Extend fn-lbl-map with first-class ACR parallel builtin closure mappings. */
export function xaAcrParBcloFnLbls(fnLblMap: unknown): unknown {
  const __th_1 = fnLblMap;
  const __th_2 = xaSbPut("__acr_b_future", ["rt_acr_future", "rt_acr_clo_future", 1n], __th_1);
  const __th_3 = xaSbPut("__acr_b_force", ["rt_acr_force", "rt_acr_clo_force", 1n], __th_2);
  const __th_4 = xaSbPut("__acr_b_pmap", ["rt_acr_pmap", "rt_acr_clo_pmap", 2n], __th_3);
  const __th_5 = xaSbPut("__acr_b_pmap_vec", ["rt_acr_pmap_vec", "rt_acr_clo_pmap_vec", 2n], __th_4);
  const __th_6 = xaSbPut("__acr_b_pfold", ["rt_acr_pfold", "rt_acr_clo_pfold", 4n], __th_5);
  return xaSbPut("__acr_b_par_run", ["rt_acr_par_run", "rt_acr_clo_par_run", 1n], __th_6);
}

/** Verify combined ACR runtime + structured parallelism manifest validation and AIR verification. */
export function xaAcrSelftestPar(): unknown {
  const man = xaAcrMkManifest(
    "xa_acr_runtime_par",
    xaAppendFast(xaAcrRtForms(), xaAcrParForms()),
    xaAppendFast(xaAcrRtExpectedSigs(), xaAcrParExpectedSigs()),
    null,
    xaAcrRtAsmIr(),
    xaAcrRtAsmRoots(),
    xaAppendFast(xaAcrRtDataIr(), xaAcrParDataIr()),
    xaAppendFast(xaAcrRtDataLabels(), xaAcrParDataLabels()),
    xaAppendFast(xaAcrRtRelocTargets(), xaAcrParRelocTargets())
  );
  const vr = xaAcrValidateManifest(man);
  if ((!al_truthy(xaAcrOkP(vr)))) {
    throw new Error(("acr-par-selftest: manifest validation failed: " + tail(vr)));
  } else {
    const vv = tail(vr);
    const optData = nth(0n, vv);
    const optRforms = nth(1n, vv);
    const optSigs = nth(2n, vv);
    const stockRaw = xaAirRtFullRawAndLblMap();
    const mergedSigs = (() => {
      const __th_1 = xaAcrMergeMap(optSigs, nth(2n, stockRaw));
      const __th_2 = xaSbPut("rt_acr_reactor_ensure", null, __th_1);
      const __th_3 = xaSbPut("rt_acr_node_send_remote", ["val"], __th_2);
      const __th_4 = xaSbPut("rt_acr_node_send_mon_req", ["i64"], __th_3);
      const __th_5 = xaSbPut("rt_acr_node_send_down_async", null, __th_4);
      return xaSbPut("rt_acr_node_send_demon_async", null, __th_5);
    })();
    const optFns0 = xaAirRtLowerRoutines(optRforms, "x86-64", mergedSigs);
    const optFns = xaAirLFixEffectsOpts(optFns0, true);
    const _asmOk = xaAcrCheckAsmCalls(optFns, xaAcrManAsmRoots(man));
    const optLmod = xaAirMkMod(xaAcrManName(man), optData, optFns, ["privileged"]);
    const ver = xaAirVerifyModOpts(optLmod, true);
    if ((nth(0n, ver) === null)) {
      throw new Error(("acr-par-selftest: AIR verify failed: " + xaBeX64JoinErrs(nth(1n, ver))));
    } else {
      return ("acr-par-selftest ok (" + String(xaListLen(optFns)) + " routines, " + String(xaListLen(xaAcrParDataLabels())) + " par data labels, AIR verified)");
    }
  }
}


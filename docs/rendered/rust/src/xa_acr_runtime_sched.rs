// [Alien pure view (rust) | 36 fns, 0 structs | 0 effectful]

/// Emit worker-local pooling and initial actor context setup.
// local
fn xa_acr_rt_sched_init_tc() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_pool_pop",
            vec![vec![sym("$x7"), sym("w"), sym("ssz")]],
            sym("->"),
            vec![sym("i64"), sym("i64"), sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("call-void"), "rt_spin_lock", sym("w")],
            vec![
                sym("$x9"),
                vec![sym("phead"), vec![sym("@l"), sym("w"), 128]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("phead"), 0],
                        vec![sym("=="), vec![sym("@l"), vec![sym("+"), sym("phead"), 122960], 0], sym("ssz")]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("pcnt"), vec![sym("@l"), sym("w"), 136]],
                        vec![sym("@s"), sym("w"), 128, vec![sym("@l"), vec![sym("+"), sym("phead"), 122944], 0]],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("pcnt"), 0],
                            vec![sym("@s"), sym("w"), 136, vec![sym("-"), sym("pcnt"), 1]]
                        ],
                        vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                        vec![
                            sym("ret"),
                            sym("phead"),
                            vec![sym("@l"), vec![sym("+"), sym("phead"), 122952], 0],
                            vec![sym("@l"), vec![sym("+"), sym("phead"), 122968], 0],
                            vec![sym("@l"), vec![sym("+"), sym("phead"), 122976], 0]
                        ]
                    ]
                ]
            ],
            vec![sym("call-void"), "rt_spin_unlock", sym("w")],
            vec![sym("ret"), 0, 0, 0, 0]
        ],
        vec![
            sym("routine"),
            "rt_acr_init_tc",
            vec![vec![sym("$x7"), sym("act"), sym("w"), sym("ns"), sym("rb")]],
            sym("i64"),
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("tc"),
                        vec![sym("@l"), sym("act"), 32],
                        sym("stk"),
                        vec![sym("@l"), sym("act"), 40],
                        sym("ssz"),
                        vec![sym("@l"), sym("act"), 48],
                        sym("slab_on"),
                        vec![sym("@gla"), "acr_slab_enabled"],
                        sym("top"),
                        vec![
                            sym("$x13"),
                            sym("slab_on"),
                            sym("tc"),
                            vec![sym("+"), vec![sym("+"), sym("stk"), sym("ssz")], 2560]
                        ]
                    ],
                    vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("tc")]],
                    vec![
                        sym("$x2"),
                        sym("nsz"),
                        vec![sym("@gla"), "acr_nursery_bytes"],
                        sym("guard_off"),
                        vec![sym("@gla"), "acr_guard_bytes"],
                        sym("nid"),
                        vec![sym("@gla"), "rt_node_id"]
                    ]
                ],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 63392], 0, 0],
                vec![
                    sym("$x3"),
                    sym("tp"),
                    0,
                    sym("tc"),
                    8,
                    vec![
                        sym("or"),
                        vec![sym("shl"), sym("nid"), 32],
                        vec![sym("and"), vec![sym("@l"), sym("act"), 0], 4294967295]
                    ],
                    16,
                    sym("ns"),
                    24,
                    vec![sym("+"), sym("ns"), sym("nsz")],
                    32,
                    sym("nsz"),
                    80,
                    sym("nsz"),
                    120,
                    sym("rb"),
                    136,
                    512
                ],
                vec![sym("store"), sym("val"), sym("tp"), 232, vec![None]],
                vec![sym("store"), sym("val"), sym("tp"), 240, vec![None]],
                vec![sym("store"), sym("val"), sym("tp"), 248, vec![None]],
                vec![sym("store"), sym("val"), sym("tp"), 256, vec![None]],
                vec![sym("$x3"), sym("tp"), 272, 1, 504, vec![sym("+"), sym("stk"), sym("guard_off")]],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122880], 0, vec![sym("@gla"), "acr_slice_budget"]],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122888], 0, sym("act")],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122896], 0, sym("w")],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122904], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122912], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122920], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122928], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122936], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122944], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122952], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122960], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122968], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122976], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 184], 0, 0],
                vec![
                    sym("$x9"),
                    vec![sym("pol"), vec![sym("@gla"), "acr_nursery_max"]],
                    vec![
                        sym("@s"),
                        vec![sym("+"), sym("tc"), 122992],
                        0,
                        vec![sym("if"), vec![sym("<"), sym("pol"), 0], vec![sym("-"), 0, sym("pol")], sym("pol")]
                    ]
                ],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 123000], 0, 0],
                vec![
                    sym("ret"),
                    vec![
                        sym("call"),
                        "rt_acr_ctx_init_frame",
                        sym("top"),
                        vec![sym("sym-addr"), "rt_acr_actor_entry"],
                        sym("ns"),
                        vec![sym("+"), sym("ns"), sym("nsz")]
                    ]
                ]
            ]
        ]
    ]
}

/// Build locked mailbox admission, inline publication, and enqueue forms.
// local
fn xa_acr_rt_sched_delivery_mailbox() -> Val {
    vec![sym("let*"), vec![vec![sym("mlen"), sym("i64"), vec![sym("@l"), sym("act"), 168]], vec![sym("plen"), sym("i64"), vec![sym("if"), vec![sym("=="), vec![sym("@la"), sym("act"), 112], 0], vec![sym("@la"), sym("act"), 224], 0]], vec![sym("mcap"), sym("i64"), vec![sym("@gla"), "acr_max_mbox"]], vec![sym("tot"), sym("i64"), vec![sym("+"), sym("mlen"), sym("plen")]]], vec![sym("if"), vec![sym(">="), vec![sym("+"), sym("tot"), 1], sym("mcap")], vec![sym("let"), vec![vec![sym("dlen"), sym("i64"), 0]], vec![sym("if"), vec![sym("<"), sym("tot"), sym("mcap")], vec![sym("let"), vec![vec![sym("btc0"), sym("i64"), vec![sym("@la"), sym("act"), 32]]], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("btc0"), 0], vec![sym("!="), vec![sym("@la"), vec![sym("+"), sym("btc0"), 122960], 0], 0]], vec![sym("set!"), sym("dlen"), 1]]]], vec![sym("if"), vec![sym(">="), vec![sym("+"), sym("tot"), sym("dlen")], sym("mcap")], vec![sym("progn"), vec![sym("@unspin"), sym("mlk")], vec![sym("ret"), -1]]]]], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("immediate"), 1], vec![sym("=="), sym("mlen"), 0], vec![sym("=="), sym("plen"), 0], vec![sym(">"), sym("mcap"), 1], vec![sym("=="), vec![sym("@la"), sym("act"), 16], 4], vec![sym("=="), vec![sym("@l"), sym("act"), 144], 0], vec![sym("!="), vec![sym("@l"), sym("act"), 128], -2]], vec![sym("let*"), vec![vec![sym("cur_tc"), sym("i64"), vec![sym("tc-load"), sym("base")]], vec![sym("cur_act"), sym("i64"), vec![sym("@l"), vec![sym("+"), sym("cur_tc"), 122888], 0]], vec![sym("cur_w"), sym("i64"), vec![sym("@l"), vec![sym("+"), sym("cur_tc"), 122896], 0]]], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("cur_act"), 0], vec![sym("!="), sym("cur_w"), 0], vec![sym("=="), vec![sym("@la"), sym("act"), 8], vec![sym("@l"), sym("cur_w"), 72]], vec![sym("=="), vec![sym("@l"), sym("cur_w"), 80], 0], vec![sym("=="), vec![sym("@la"), sym("cur_w"), 8], 0], vec![sym("=="), vec![sym("@gla"), "acr_sim_seed"], 0]], vec![sym("let"), vec![vec![sym("cl_em0"), sym("i64"), 0]], xa_acr_cl_owner_empty_form(sym("cur_w"), sym("cl_em0")), vec![sym("if"), vec![sym("!="), sym("cl_em0"), 0], vec![sym("let"), vec![vec![sym("btc"), sym("i64"), vec![sym("@l"), sym("act"), 32]]], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("btc"), 0], vec![sym("!="), vec![sym("@l"), sym("act"), 24], 0], vec![sym("=="), vec![sym("@l"), sym("act"), 248], 0], vec![sym("=="), vec![sym("@l"), vec![sym("+"), sym("btc"), 122960], 0], 0]], vec![sym("progn"), vec![sym("@s"), sym("act"), 16, 0], vec![sym("@s"), vec![sym("+"), sym("btc"), 122960], 0, vec![sym("xor"), sym("payload"), 3]], vec![sym("let"), vec![vec![sym("old_rn"), sym("i64"), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 80, sym("act")]]], vec![sym("if"), vec![sym("!="), sym("old_rn"), 0], xa_acr_cl_push_pub_form(sym("cur_w"), sym("old_rn"), None)], vec![sym("let"), vec![vec![sym("wake_i"), sym("i64"), vec![sym("if"), vec![sym("and"), vec![sym("=="), vec![sym("@gla"), "acr_idle_nappers"], 0], vec![sym("!="), vec![sym("@gla"), "acr_idle_sleepers"], 0]], 1, 0]]], vec![sym("@unspin"), sym("mlk")], vec![sym("if"), vec![sym("!="), sym("old_rn"), 0], vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("cur_w")], vec![sym("if"), vec![sym("!="), sym("wake_i"), 0], vec![sym("call-void"), "rt_acr_signal_sleeping_peer", sym("cur_w")]]], vec![sym("ret"), 1]]]]]]]]]]], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("immediate"), 1], vec![sym("=="), sym("mlen"), 0]], vec![sym("progn"), vec![sym("@s"), sym("act"), 200, vec![sym("xor"), sym("payload"), 3]], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("plen"), 0], vec![sym(">"), sym("mcap"), 1]], vec![sym("set!"), sym("can_direct"), 1]]], vec![sym("let"), vec![vec![sym("tl"), sym("i64"), vec![sym("@l"), sym("act"), 80]], vec![sym("msg"), sym("i64"), sym("payload")], vec![sym("append_node"), sym("i64"), 1]], vec![sym("if"), vec![sym("=="), sym("immediate"), 1], vec![sym("let"), vec![vec![sym("wi"), sym("i64"), vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("tl"), 0], vec![sym("!="), vec![sym("and"), vec![sym("@l"), sym("tl"), 16], vec![sym("shl"), 1, 59]], 0]], vec![sym("@l"), sym("tl"), 32], 256]]], vec![sym("if"), vec![sym("<"), sym("wi"), 256], vec![sym("progn"), vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("tl")], sym("wi"), 8, 40, sym("payload")], vec![sym("@s"), sym("tl"), 32, vec![sym("+"), sym("wi"), 1]], vec![sym("set!"), sym("append_node"), 0]], vec![sym("progn"), vec![sym("set!"), sym("msg"), vec![sym("call"), "rt_acr_msg_alloc"]], vec![sym("if"), vec![sym("=="), sym("msg"), 0], vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("mlk")], vec![sym("ret"), -2]]], vec![sym("@s"), sym("msg"), 16, vec![sym("shl"), 1, 59]], vec![sym("@s"), sym("msg"), 24, 0], vec![sym("@s"), sym("msg"), 32, 1], vec![sym("@s"), sym("msg"), 40, sym("payload")]]]], vec![sym("if"), vec![sym("=="), sym("immediate"), 2], vec![sym("let"), vec![vec![sym("c0"), sym("i64"), vec![sym("@l"), sym("payload"), 0]], vec![sym("c1"), sym("i64"), vec![sym("@l"), sym("payload"), 8]], vec![sym("wi"), sym("i64"), vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("tl"), 0], vec![sym("!="), vec![sym("and"), vec![sym("@l"), sym("tl"), 16], vec![sym("shl"), 1, 59]], 0]], vec![sym("@l"), sym("tl"), 32], 256]]], vec![sym("if"), vec![sym("<="), sym("wi"), 253], vec![sym("progn"), vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("tl")], sym("wi"), 8, 40, 4], vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("tl")], vec![sym("+"), sym("wi"), 1], 8, 40, sym("c0")], vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("tl")], vec![sym("+"), sym("wi"), 2], 8, 40, sym("c1")], vec![sym("@s"), sym("tl"), 32, vec![sym("+"), sym("wi"), 3]], vec![sym("set!"), sym("append_node"), 0]], vec![sym("progn"), vec![sym("set!"), sym("msg"), vec![sym("call"), "rt_acr_msg_alloc"]], vec![sym("if"), vec![sym("=="), sym("msg"), 0], vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("mlk")], vec![sym("ret"), -2]]], vec![sym("@s"), sym("msg"), 16, vec![sym("shl"), 1, 59]], vec![sym("@s"), sym("msg"), 24, 0], vec![sym("@s"), sym("msg"), 32, 3], vec![sym("@s"), sym("msg"), 40, 4], vec![sym("@s"), sym("msg"), 48, sym("c0")], vec![sym("@s"), sym("msg"), 56, sym("c1")]]]]]], vec![sym("if"), vec![sym("!="), sym("append_node"), 0], vec![sym("progn"), vec![sym("@s"), sym("msg"), 0, 0], vec![sym("if"), vec![sym("=="), sym("tl"), 0], vec![sym("@s"), sym("act"), 72, sym("msg")], vec![sym("@s"), sym("tl"), 0, sym("msg")]], vec![sym("@s"), sym("act"), 80, sym("msg")]]]]], vec![sym("set!"), sym("notify"), vec![sym("if"), vec![sym("=="), sym("mlen"), 0], 1, 0]], vec![sym("@s"), sym("act"), 168, vec![sym("+"), sym("mlen"), 1]]]
}

/// Build the worker-locked wake and handoff retry loop.
// local
fn xa_acr_rt_sched_delivery_wake_loop() -> Val {
    vec![sym("while"), vec![sym("=="), 1, 1], vec![sym("set!"), sym("w"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("widx"), 192]]], vec![sym("@spin"), sym("w")], vec![sym("let"), vec![vec![sym("widx2"), sym("i64"), vec![sym("@l"), sym("act"), 8]]], vec![sym("if"), vec![sym("=="), sym("widx2"), sym("widx")], vec![sym("let"), vec![vec![sym("timed"), sym("i64"), vec![sym("if"), vec![sym("or"), vec![sym("!="), vec![sym("@l"), sym("act"), 144], 0], vec![sym("=="), vec![sym("@l"), sym("act"), 128], -2]], 1, 0]], vec![sym("sim_d"), sym("i64"), vec![sym("@gla"), "acr_sim_seed"]]], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("timed"), 0], vec![sym("=="), vec![sym("@l"), sym("act"), 16], 4]], vec![sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("act")]], vec![sym("if"), vec![sym("=="), vec![sym("@l"), sym("act"), 16], 4], vec![sym("progn"), vec![sym("@s"), sym("act"), 16, 0], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("can_direct"), 0], vec![sym("=="), sym("timed"), 0]], vec![sym("let"), vec![vec![sym("btc"), sym("i64"), vec![sym("@l"), sym("act"), 32]]], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("btc"), 0], vec![sym("!="), vec![sym("@l"), sym("act"), 24], 0], vec![sym("=="), vec![sym("@l"), sym("act"), 248], 0], vec![sym("=="), vec![sym("@l"), vec![sym("+"), sym("btc"), 122960], 0], 0]], vec![sym("progn"), vec![sym("@s"), vec![sym("+"), sym("btc"), 122960], 0, vec![sym("xor"), sym("payload"), 3]], vec![sym("@s"), sym("act"), 200, 0], vec![sym("@s"), sym("act"), 168, 0]]]]], vec![sym("let"), vec![vec![sym("cw_cl"), sym("i64"), 0]], vec![sym("if"), vec![sym("!="), sym("cur_w"), 0], xa_acr_cl_len_set_form(sym("cur_w"), sym("cw_cl"))], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("cur_act"), 0], vec![sym("!="), sym("cur_w"), 0], vec![sym("=="), sym("sim_d"), 0], vec![sym("or"), vec![sym("=="), sym("timed"), 0], vec![sym("and"), vec![sym("=="), vec![sym("@l"), sym("w"), 8], 0], vec![sym("=="), vec![sym("@la"), sym("cur_w"), 8], 0], vec![sym("=="), sym("cw_cl"), 0]]], vec![sym("=="), vec![sym("@l"), sym("cur_w"), 80], 0]], vec![sym("progn"), vec![sym("@s"), sym("act"), 128, 0], vec![sym("if"), vec![sym("!="), sym("w"), sym("cur_w")], vec![sym("progn"), vec![sym("@sr"), sym("act"), 8, vec![sym("@l"), sym("cur_w"), 72]], vec![sym("@s"), sym("w"), 56, vec![sym("-"), vec![sym("@l"), sym("w"), 56], 1]], vec![sym("@unspin"), sym("w")], vec![sym("set!"), sym("w"), sym("cur_w")], vec![sym("@spin"), sym("w")], vec![sym("@s"), sym("w"), 56, vec![sym("+"), vec![sym("@l"), sym("w"), 56], 1]]]], vec![sym("@s"), sym("act"), 56, 0], vec![sym("let"), vec![vec![sym("old_next"), sym("i64"), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80, sym("act")]], vec![sym("w_cl0"), sym("i64"), 0]], vec![sym("if"), vec![sym("!="), sym("old_next"), 0], xa_acr_cl_push_pub_form(sym("w"), sym("old_next"), true)], xa_acr_cl_len_set_form(sym("w"), sym("w_cl0")), vec![sym("if"), vec![sym("or"), vec![sym("!="), vec![sym("@l"), sym("w"), 8], 0], vec![sym("!="), sym("w_cl0"), 0]], vec![sym("set!"), sym("wake_peer"), 1], vec![sym("if"), vec![sym("and"), vec![sym("!="), vec![sym("@gla"), "acr_idle_sleepers"], 0], vec![sym("=="), vec![sym("@gla"), "acr_idle_nappers"], 0]], vec![sym("set!"), sym("wake_idle"), 1]]]], vec![sym("@unspin"), sym("w")], vec![sym("set!"), sym("handoff"), 1]], vec![sym("progn"), vec![sym("@s"), sym("act"), 128, 0], vec![sym("let"), vec![vec![sym("cdep"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("cur_w"), 0], vec![sym("+"), vec![sym("@la"), sym("cur_w"), 152], sym("cw_cl")], 0]]], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("w"), sym("cur_w")], vec![sym("!="), sym("cur_act"), 0], vec![sym("!="), sym("cur_w"), 0], vec![sym("=="), sym("timed"), 0], vec![sym("<"), sym("cdep"), 64], vec![sym("=="), sym("sim_d"), 0]], vec![sym("progn"), vec![sym("@sr"), sym("act"), 8, vec![sym("@l"), sym("cur_w"), 72]], vec![sym("@s"), sym("w"), 56, vec![sym("-"), vec![sym("@l"), sym("w"), 56], 1]], vec![sym("@unspin"), sym("w")], vec![sym("set!"), sym("w"), sym("cur_w")], vec![sym("@spin"), sym("w")], vec![sym("@s"), sym("w"), 56, vec![sym("+"), vec![sym("@l"), sym("w"), 56], 1]]]], vec![sym("let"), vec![vec![sym("nwk"), sym("i64"), vec![sym("@gla"), "acr_nworkers"]]], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("w"), sym("cur_w")], vec![sym("!="), sym("cur_act"), 0], vec![sym(">"), sym("nwk"), 1], vec![sym("=="), sym("timed"), 0], vec![sym(">="), sym("cdep"), 64]], vec![sym("let*"), vec![vec![sym("cidx"), sym("i64"), vec![sym("@l"), sym("cur_w"), 72]], vec![sym("aid"), sym("i64"), vec![sym("@l"), sym("act"), 0]], vec![sym("nmask"), sym("i64"), vec![sym("-"), sym("nwk"), 1]], vec![sym("r"), sym("i64"), vec![sym("and"), sym("aid"), sym("nmask")]], vec![sym("oidx"), sym("i64"), vec![sym("if"), vec![sym("=="), vec![sym("and"), sym("nwk"), sym("nmask")], 0], vec![sym("if"), vec![sym("=="), sym("r"), sym("cidx")], vec![sym("and"), vec![sym("+"), sym("r"), 1], sym("nmask")], sym("r")], vec![sym("urem"), vec![sym("+"), vec![sym("+"), sym("cidx"), 1], vec![sym("urem"), sym("aid"), sym("nmask")]], sym("nwk")]]], vec![sym("ow"), sym("i64"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("oidx"), 192]]]], vec![sym("@sr"), sym("act"), 8, sym("oidx")], vec![sym("@s"), sym("w"), 56, vec![sym("-"), vec![sym("@l"), sym("w"), 56], 1]], vec![sym("@unspin"), sym("w")], vec![sym("set!"), sym("w"), sym("ow")], vec![sym("@spin"), sym("w")], vec![sym("@s"), sym("w"), 56, vec![sym("+"), vec![sym("@l"), sym("w"), 56], 1]]]]]], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("w"), sym("cur_w")], vec![sym("=="), sym("sim_d"), 0], vec![sym("=="), sym("timed"), 0]], xa_acr_cl_push_pub_form(sym("w"), sym("act"), true), vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")]], vec![sym("let"), vec![vec![sym("w_cl1"), sym("i64"), 0]], vec![sym("if"), vec![sym("=="), sym("w"), sym("cur_w")], xa_acr_cl_len_set_form(sym("w"), sym("w_cl1"))], vec![sym("let"), vec![vec![sym("ql"), sym("i64"), vec![sym("+"), vec![sym("@l"), sym("w"), 152], sym("w_cl1")]]], vec![sym("if"), vec![sym("or"), vec![sym("<="), sym("ql"), 2], vec![sym("=="), vec![sym("and"), sym("ql"), 255], 0], vec![sym("!="), vec![sym("@gla"), "acr_idle_sleepers"], 0], vec![sym("<="), vec![sym("@gl"), "acr_live_actors"], 256]], vec![sym("set!"), sym("wake_peer"), 1]]]], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("w"), sym("cur_w")], vec![sym("!="), vec![sym("@la"), sym("w"), 176], 0]], vec![sym("set!"), sym("need_wake"), vec![sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]]]]]]]], vec![sym("if"), vec![sym("=="), sym("handoff"), 0], vec![sym("@unspin"), sym("w")]], vec![sym("break")]], vec![sym("progn"), vec![sym("@unspin"), sym("w")], vec![sym("set!"), sym("widx"), sym("widx2")]]]]]
}

/// Build lock-free cur_w local wake fast paths (empty-queue runnext handoff OR shallow Chase-Lev push, zero cur_w.lock).
// local
fn xa_acr_rt_sched_delivery_local_fast() -> Val {
    vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("cur_act"), 0], vec![sym("!="), sym("cur_w"), 0], vec![sym("=="), sym("widx"), vec![sym("@l"), sym("cur_w"), 72]], vec![sym("=="), vec![sym("@l"), sym("act"), 144], 0], vec![sym("!="), vec![sym("@l"), sym("act"), 128], -2], vec![sym("=="), vec![sym("@gla"), "acr_sim_seed"], 0]], vec![sym("let"), vec![vec![sym("cl_em1"), sym("i64"), 0]], xa_acr_cl_owner_empty_form(sym("cur_w"), sym("cl_em1")), vec![sym("if"), vec![sym("and"), vec![sym("=="), vec![sym("@l"), sym("cur_w"), 80], 0], vec![sym("=="), vec![sym("@la"), sym("cur_w"), 8], 0], vec![sym("!="), sym("cl_em1"), 0]], vec![sym("progn"), vec![sym("@s"), sym("act"), 16, 0], vec![sym("if"), vec![sym("!="), sym("can_direct"), 0], vec![sym("let"), vec![vec![sym("btc"), sym("i64"), vec![sym("@l"), sym("act"), 32]]], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("btc"), 0], vec![sym("!="), vec![sym("@l"), sym("act"), 24], 0], vec![sym("=="), vec![sym("@l"), sym("act"), 248], 0], vec![sym("=="), vec![sym("@l"), vec![sym("+"), sym("btc"), 122960], 0], 0]], vec![sym("progn"), vec![sym("@s"), vec![sym("+"), sym("btc"), 122960], 0, vec![sym("xor"), sym("payload"), 3]], vec![sym("@s"), sym("act"), 200, 0], vec![sym("@s"), sym("act"), 168, 0]]]]], vec![sym("@s"), sym("act"), 128, 0], vec![sym("@s"), sym("act"), 56, 0], vec![sym("let"), vec![vec![sym("old_rn"), sym("i64"), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 80, sym("act")]]], vec![sym("if"), vec![sym("!="), sym("old_rn"), 0], xa_acr_cl_push_pub_form(sym("cur_w"), sym("old_rn"), None)], vec![sym("let"), vec![vec![sym("wake_i"), sym("i64"), vec![sym("if"), vec![sym("and"), vec![sym("=="), vec![sym("@gla"), "acr_idle_nappers"], 0], vec![sym("!="), vec![sym("@gla"), "acr_idle_sleepers"], 0]], 1, 0]]], vec![sym("@unspin"), sym("mlk")], vec![sym("if"), vec![sym("!="), sym("old_rn"), 0], vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("cur_w")], vec![sym("if"), vec![sym("!="), sym("wake_i"), 0], vec![sym("call-void"), "rt_acr_signal_sleeping_peer", sym("cur_w")]]], vec![sym("ret"), 1]]]], vec![sym("let"), vec![vec![sym("cw_cl1"), sym("i64"), 0]], xa_acr_cl_owner_depth_form(sym("cur_w"), sym("cw_cl1")), vec![sym("let"), vec![vec![sym("cdep1"), sym("i64"), vec![sym("+"), vec![sym("@la"), sym("cur_w"), 152], sym("cw_cl1")]]], vec![sym("if"), vec![sym("or"), vec![sym("<"), sym("cdep1"), 128], vec![sym("<="), vec![sym("@gla"), "acr_nworkers"], 1]], vec![sym("progn"), vec![sym("@s"), sym("act"), 16, 0], vec![sym("if"), vec![sym("!="), sym("can_direct"), 0], vec![sym("let"), vec![vec![sym("btc"), sym("i64"), vec![sym("@l"), sym("act"), 32]]], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("btc"), 0], vec![sym("!="), vec![sym("@l"), sym("act"), 24], 0], vec![sym("=="), vec![sym("@l"), sym("act"), 248], 0], vec![sym("=="), vec![sym("@l"), vec![sym("+"), sym("btc"), 122960], 0], 0]], vec![sym("progn"), vec![sym("@s"), vec![sym("+"), sym("btc"), 122960], 0, vec![sym("xor"), sym("payload"), 3]], vec![sym("@s"), sym("act"), 200, 0], vec![sym("@s"), sym("act"), 168, 0]]]]], vec![sym("@s"), sym("act"), 128, 0], vec![sym("@s"), sym("act"), 56, 0], xa_acr_cl_push_pub_form(sym("cur_w"), sym("act"), None), vec![sym("@unspin"), sym("mlk")], vec![sym("if"), vec![sym("and"), vec![sym("!="), vec![sym("@gla"), "acr_steal_enabled"], 0], vec![sym(">"), vec![sym("@gla"), "acr_nworkers"], 1]], vec![sym("progn"), vec![sym("fence")], vec![sym("if"), vec![sym("and"), vec![sym("=="), vec![sym("@gla"), "acr_idle_nappers"], 0], vec![sym("!="), vec![sym("@gla"), "acr_idle_sleepers"], 0]], vec![sym("call-void"), "rt_acr_signal_sleeping_peer", sym("cur_w")]]]], vec![sym("ret"), 1]]]]]]]]
}

/// Assemble the mailbox delivery routine without introducing runtime calls.
// local
fn xa_acr_rt_sched_delivery() -> Val {
    vec![vec![sym("routine"), "rt_acr_deliver_msg", vec![vec![sym("act"), sym("i64")], vec![sym("payload"), sym("i64")], vec![sym("immediate"), sym("i64")]], sym("->"), vec![sym("i64")], vec![sym("attrs"), sym("noguard")], vec![sym("if"), vec![sym("!="), vec![sym("@gla"), "acr_glane_any"], 0], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("immediate"), 1], vec![sym(">="), vec![sym("@l"), sym("act"), 8], 0]], vec![sym("let"), vec![vec![sym("gh0"), sym("i64"), vec![sym("@la"), sym("act"), 152]]], vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("gh0"), 1], 0], vec![sym("ret"), 0]], vec![sym("if"), vec![sym("and"), vec![sym("!="), vec![sym("and"), sym("gh0"), 2], 0], vec![sym("!="), vec![sym("@la"), sym("act"), 16], 4]], vec![sym("let"), vec![vec![sym("gr"), sym("i64"), vec![sym("call"), "rt_acr_glane_push", sym("act"), sym("payload")]]], vec![sym("if"), vec![sym(">"), sym("gr"), 0], vec![sym("ret"), 1]], vec![sym("if"), vec![sym("=="), sym("gr"), -3], vec![sym("ret"), 0]]]]]]], vec![sym("let"), vec![vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("act"), 64]], vec![sym("notify"), sym("i64"), 0], vec![sym("can_direct"), sym("i64"), 0]], vec![sym("if"), vec![sym("!="), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("mlk")], 0, 1], 0], vec![sym("progn"), vec![sym("if"), vec![sym("and"), vec![sym("!="), vec![sym("@gla"), "acr_glane_any"], 0], vec![sym("=="), sym("immediate"), 1], vec![sym(">="), vec![sym("@l"), sym("act"), 8], 0], vec![sym("!="), vec![sym("and"), vec![sym("@la"), sym("act"), 152], 2], 0]], vec![sym("let"), vec![vec![sym("gr"), sym("i64"), vec![sym("call"), "rt_acr_glane_push", sym("act"), sym("payload")]]], vec![sym("if"), vec![sym(">"), sym("gr"), 0], vec![sym("ret"), 1]], vec![sym("if"), vec![sym("=="), sym("gr"), -3], vec![sym("ret"), 0]]]], vec![sym("call-void"), "rt_spin_lock", sym("mlk")], vec![sym("impl"), vec![sym("acr-lib"), vec![sym("progn")]], vec![sym("portable"), vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("immediate"), 1], vec![sym("!="), vec![sym("@l"), sym("act"), 88], 0], vec![sym(">="), vec![sym("@l"), sym("act"), 8], 0], vec![sym("!="), vec![sym("@la"), sym("act"), 16], 4], vec![sym("=="), vec![sym("@l"), sym("act"), 152], 0], vec![sym(">="), vec![sym("@gl"), "acr_live_actors"], 256], vec![sym(">="), vec![sym("@gla"), "acr_max_mbox"], 65536], vec![sym("=="), vec![sym("@gla"), "acr_sim_seed"], 0]], vec![sym("progn"), vec![sym("@gsr"), "acr_glane_any", 1], vec![sym("@sr"), sym("act"), 152, 2]]]]]]], vec![sym("if"), vec![sym("=="), vec![sym("@l"), sym("act"), 88], 0], vec![sym("progn"), vec![sym("@unspin"), sym("mlk")], vec![sym("ret"), 0]]], vec![sym("if"), vec![sym("<"), vec![sym("@l"), sym("act"), 8], 0], vec![sym("progn"), vec![sym("if"), vec![sym("or"), vec![sym("!="), vec![sym("@gla"), "acr_mlane_head"], 0], vec![sym("!="), vec![sym("@gl"), "acr_mlane_ovf"], 0]], vec![sym("if"), vec![sym("<"), vec![sym("call"), "rt_acr_mlane_spill_locked", sym("act")], 0], vec![sym("progn"), vec![sym("@unspin"), sym("mlk")], vec![sym("ret"), -2]]]], xa_acr_rt_sched_delivery_mailbox(), vec![sym("if"), vec![sym("!="), sym("notify"), 0], vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 152, 1]], vec![sym("call-void"), "rt_spin_unlock", sym("mlk")], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("notify"), 0], vec![sym("!="), vec![sym("@la"), sym("act"), 120], 0]], vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("act"), 152], 129, 1, 0, 0, 0]], vec![sym("ret"), 1]]], vec![sym("if"), vec![sym("!="), vec![sym("@gla"), "acr_glane_any"], 0], vec![sym("let"), vec![vec![sym("gh"), sym("i64"), vec![sym("@la"), sym("act"), 152]]], vec![sym("if"), vec![sym("and"), vec![sym("!="), vec![sym("shr"), sym("gh"), 48], 0], vec![sym("=="), vec![sym("and"), sym("gh"), 1], 0]], vec![sym("if"), vec![sym("<"), vec![sym("call"), "rt_acr_glane_spill_locked", sym("act")], 0], vec![sym("progn"), vec![sym("@unspin"), sym("mlk")], vec![sym("ret"), -2]]]]]], xa_acr_rt_sched_delivery_mailbox(), vec![sym("if"), vec![sym("!="), vec![sym("@la"), sym("act"), 16], 4], vec![sym("progn"), vec![sym("impl"), vec![sym("acr-lib"), vec![sym("progn")]], vec![sym("portable"), vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("immediate"), 1], vec![sym(">="), vec![sym("@l"), sym("act"), 168], 128], vec![sym("=="), vec![sym("@l"), sym("act"), 152], 0], vec![sym(">="), vec![sym("@gla"), "acr_max_mbox"], 65536], vec![sym("=="), vec![sym("@gla"), "acr_sim_seed"], 0]], vec![sym("progn"), vec![sym("@gsr"), "acr_glane_any", 1], vec![sym("@sr"), sym("act"), 152, 2]]]]], vec![sym("@unspin"), sym("mlk")], vec![sym("ret"), 1]]], vec![sym("let*"), vec![vec![sym("widx"), sym("i64"), vec![sym("@la"), sym("act"), 8]], vec![sym("warr"), sym("i64"), vec![sym("@gla"), "acr_workers_ptr"]], vec![sym("cur_tc"), sym("i64"), vec![sym("tc-load"), sym("base")]], vec![sym("cur_act"), sym("i64"), vec![sym("@l"), vec![sym("+"), sym("cur_tc"), 122888], 0]], vec![sym("cur_w"), sym("i64"), vec![sym("@l"), vec![sym("+"), sym("cur_tc"), 122896], 0]], vec![sym("w"), sym("i64"), 0], vec![sym("need_wake"), sym("i64"), 0], vec![sym("wake_peer"), sym("i64"), 0], vec![sym("wake_idle"), sym("i64"), 0], vec![sym("handoff"), sym("i64"), 0]], xa_acr_rt_sched_delivery_local_fast(), vec![sym("if"), vec![sym("and"), vec![sym("=="), vec![sym("@la"), sym("act"), 128], 0], vec![sym("=="), vec![sym("@la"), sym("act"), 144], 0], vec![sym("=="), vec![sym("@la"), sym("act"), 16], 4], vec![sym("or"), vec![sym("=="), sym("cur_w"), 0], vec![sym("!="), sym("widx"), vec![sym("@l"), sym("cur_w"), 72]], vec![sym("!="), sym("cur_act"), 0]], vec![sym("=="), vec![sym("@gla"), "acr_sim_seed"], 0]], vec![sym("if"), vec![sym("!="), vec![sym("call"), "rt_acr_deliver_remote_lf", sym("act"), sym("mlk"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("widx"), 192]], sym("cur_w"), sym("cur_act"), sym("can_direct"), sym("payload"), vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("cur_w"), 0], vec![sym("=="), sym("widx"), vec![sym("@l"), sym("cur_w"), 72]]], 1, 0]], 0], vec![sym("ret"), 1]]], xa_acr_rt_sched_delivery_wake_loop(), vec![sym("@unspin"), sym("mlk")], vec![sym("if"), vec![sym("!="), sym("need_wake"), 0], vec![sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("need_wake")]], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("wake_peer"), 0], vec![sym("=="), sym("need_wake"), 0]], vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]], vec![sym("if"), vec![sym("!="), sym("wake_idle"), 0], vec![sym("call-void"), "rt_acr_signal_sleeping_peer", sym("w")]], vec![sym("ret"), 1]]]]]
}

/// Emit receiver handoff and local monitor delivery routines.
// local
fn xa_acr_rt_sched_handoff() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_finish_handoff",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x9"),
                vec![sym("w"), vec![sym("@l"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122896], 0]],
                vec![
                    sym("$x12"),
                    sym("w"),
                    vec![
                        sym("$x9"),
                        vec![sym("prev"), vec![sym("@l"), sym("w"), 96]],
                        vec![
                            sym("$x11"),
                            vec![sym("!="), sym("prev"), 0],
                            vec![sym("@s"), sym("w"), 96, 0],
                            vec![sym("@sr"), sym("prev"), 64, 0]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_try_recv_handoff",
            vec![vec![sym("act"), sym("i64")]],
            sym("i64"),
            vec![
                sym("$x8"),
                vec![
                    sym("tc"),
                    vec![sym("tc-load"), sym("base")],
                    sym("w"),
                    vec![sym("@l"), vec![sym("+"), sym("tc"), 122896], 0],
                    sym("mlk"),
                    vec![sym("+"), sym("act"), 64]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("=="), sym("w"), 0],
                    vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("streak"), vec![sym("@l"), sym("w"), 120]],
                    vec![
                        sym("$x11"),
                        vec![
                            sym("or"),
                            vec![sym(">="), sym("streak"), 64],
                            vec![sym("=="), vec![sym("@la"), sym("w"), 80], 0],
                            vec![sym("=="), vec![sym("@la"), sym("act"), 192], 2],
                            vec![sym("!="), vec![sym("shr"), vec![sym("@la"), sym("act"), 152], 48], 0],
                            vec![sym(">"), vec![sym("@gl"), "acr_tc_attached"], vec![sym("@gl"), "acr_tc_eff_cap"]]
                        ],
                        vec![sym("@unspin"), sym("mlk")],
                        vec![sym("ret"), 0]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("next"), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80, 0]],
                        vec![
                            sym("$x11"),
                            vec![sym("=="), sym("next"), 0],
                            vec![sym("@unspin"), sym("mlk")],
                            vec![sym("ret"), 0]
                        ],
                        vec![
                            sym("$x11"),
                            vec![
                                sym("or"),
                                vec![sym("=="), vec![sym("@l"), sym("next"), 24], 0],
                                vec![sym("=="), vec![sym("@l"), sym("next"), 32], 0]
                            ],
                            vec![sym("@sr"), sym("w"), 80, sym("next")],
                            vec![sym("@unspin"), sym("mlk")],
                            vec![sym("ret"), 0]
                        ],
                        vec![
                            sym("$x13"),
                            vec![sym("@la"), sym("act"), 152],
                            vec![sym("@sr"), sym("act"), 16, 4],
                            vec![
                                sym("progn"),
                                vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 4],
                                vec![
                                    sym("$x12"),
                                    vec![sym("shr"), vec![sym("@la"), sym("act"), 152], 48],
                                    vec![
                                        sym("progn"),
                                        vec![sym("@s"), sym("act"), 16, 1],
                                        vec![sym("@sr"), sym("w"), 80, sym("next")],
                                        vec![sym("@unspin"), sym("mlk")],
                                        vec![sym("ret"), 0]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("$x9"),
                            vec![sym("ntc"), vec![sym("@l"), sym("next"), 32]],
                            vec![sym("@s"), vec![sym("+"), sym("ntc"), 122896], 0, sym("w")],
                            vec![sym("@s"), sym("act"), 120, vec![sym("+"), vec![sym("@l"), sym("act"), 120], 1]],
                            vec![sym("@s"), sym("act"), 128, 0],
                            vec![sym("@s"), sym("next"), 16, 1],
                            vec![sym("@s"), vec![sym("+"), sym("ntc"), 122912], 0, 0],
                            vec![sym("@s"), vec![sym("+"), sym("ntc"), 122928], 0, 0],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("@la"), sym("next"), 192], 2],
                                vec![sym("@s"), vec![sym("+"), sym("ntc"), 122880], 0, 0]
                            ],
                            vec![sym("@s"), sym("w"), 88, sym("next")],
                            vec![sym("@s"), sym("w"), 96, sym("act")],
                            vec![sym("@sr"), sym("w"), 120, vec![sym("+"), sym("streak"), 1]],
                            vec![
                                sym("call-void"),
                                "rt_acr_ctx_switch",
                                vec![sym("+"), sym("act"), 24],
                                vec![sym("@l"), sym("next"), 24],
                                sym("ntc")
                            ],
                            vec![
                                sym("$x9"),
                                vec![sym("w2"), vec![sym("@l"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122896], 0]],
                                vec![
                                    sym("$x12"),
                                    sym("w2"),
                                    vec![
                                        sym("$x9"),
                                        vec![sym("prev"), vec![sym("@l"), sym("w2"), 96]],
                                        vec![
                                            sym("$x11"),
                                            vec![sym("!="), sym("prev"), 0],
                                            vec![sym("@s"), sym("w2"), 96, 0],
                                            vec![sym("@sr"), sym("prev"), 64, 0]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("ret"), 1]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_decode_local_down",
            vec![vec![sym("word"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("$x8"),
                vec![
                    sym("lid"),
                    vec![sym("shr"), sym("word"), 4],
                    sym("err_bit"),
                    vec![sym("$x21"), sym("word"), 3, 1],
                    sym("p"),
                    vec![sym("call"), "rt_alloc", 16]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("p"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), vec![None]]]
                ],
                vec![sym("@s"), sym("p"), 0, 4168],
                vec![sym("@s"), sym("p"), 8, sym("lid")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("pid_val"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]],
                        vec![
                            sym("$x2"),
                            sym("dn_w"),
                            vec![sym("@gla"), "acr_sym_down"],
                            sym("rsn_addr"),
                            vec![
                                sym("$x13"),
                                sym("err_bit"),
                                vec![sym("sym-addr"), "acr_sym_normal"],
                                vec![sym("sym-addr"), "acr_sym_error"]
                            ],
                            sym("rsn_w"),
                            0
                        ]
                    ],
                    vec![
                        sym("$x13"),
                        sym("dn_w"),
                        vec![
                            sym("progn"),
                            vec![
                                sym("set!"),
                                sym("dn_w"),
                                vec![
                                    sym("val->i64"),
                                    vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_down"]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("dn_w"), 7], 3],
                                vec![sym("@gsr"), "acr_sym_down", sym("dn_w")]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("rsn_w"), vec![sym("@la"), sym("rsn_addr"), 0]],
                    vec![
                        sym("$x13"),
                        sym("rsn_w"),
                        vec![
                            sym("progn"),
                            vec![
                                sym("set!"),
                                sym("rsn_w"),
                                vec![
                                    sym("val->i64"),
                                    vec![
                                        sym("call"),
                                        "rt_b_string_to_symbol",
                                        vec![
                                            sym("$x13"),
                                            sym("err_bit"),
                                            vec![sym("data"), "acr_d_sym_normal"],
                                            vec![sym("data"), "acr_d_sym_error"]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("rsn_w"), 7], 3],
                                vec![sym("@sr"), sym("rsn_addr"), 0, sym("rsn_w")]
                            ]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("tail1"),
                                sym("val"),
                                vec![sym("call"), "rt_b_cons", vec![sym("i64->val"), sym("rsn_w")], vec![None]]
                            ],
                            vec![sym("tail2"), sym("val"), vec![sym("call"), "rt_b_cons", sym("pid_val"), sym("tail1")]]
                        ],
                        vec![sym("ret"), vec![sym("call"), "rt_b_cons", vec![sym("i64->val"), sym("dn_w")], sym("tail2")]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_deliver_local_down",
            vec![vec![sym("$x7"), sym("w"), sym("wid"), sym("raw_pid"), sym("is_err")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("cached"), sym("i64"), vec![sym("@l"), sym("w"), 104]],
                    vec![
                        sym("borrowed"),
                        sym("b1"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("cached"), 0],
                            vec![sym("=="), vec![sym("@l"), sym("w"), 112], sym("wid")],
                            vec![sym("!="), vec![sym("@la"), sym("cached"), 88], 0]
                        ]
                    ],
                    vec![
                        sym("wact"),
                        sym("i64"),
                        vec![sym("if"), sym("borrowed"), sym("cached"), vec![sym("call"), "rt_acr_tbl_lookup", sym("wid")]]
                    ]
                ],
                vec![
                    sym("$x12"),
                    sym("wact"),
                    vec![
                        sym("progn"),
                        vec![
                            sym("$x12"),
                            vec![sym("@la"), sym("wact"), 88],
                            vec![
                                sym("$x13"),
                                vec![sym("shr"), sym("raw_pid"), 32],
                                vec![
                                    sym("$x9"),
                                    vec![
                                        sym("packed"),
                                        vec![
                                            sym("$x28"),
                                            sym("raw_pid"),
                                            4,
                                            vec![sym("or"), vec![sym("if"), vec![sym("=="), sym("is_err"), 0], 0, 8], 2]
                                        ]
                                    ],
                                    vec![sym("call"), "rt_acr_deliver_msg", sym("wact"), sym("packed"), 1]
                                ],
                                vec![
                                    sym("$x9"),
                                    vec![sym("enc"), vec![sym("call"), "rt_acr_msg_alloc"]],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("enc"), 0],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("enc"), 24]]],
                                                vec![
                                                    sym("msg"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("val->i64"),
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), sym("is_err"), 0],
                                                            vec![sym("data"), "acr_d_down_normal"],
                                                            vec![sym("data"), "acr_d_down_error"]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("memcpy"), sym("p"), vec![sym("i64->ptr"), sym("msg")], 32],
                                            vec![sym("store"), sym("i64"), sym("p"), 12, sym("raw_pid")],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("is_err"), 0],
                                                vec![sym("store"), sym("i8"), sym("p"), 32, vec![sym("trunc"), sym("i8"), 0]]
                                            ],
                                            vec![sym("@s"), sym("enc"), 16, vec![sym("if"), vec![sym("=="), sym("is_err"), 0], 33, 32]],
                                            vec![
                                                sym("if"),
                                                vec![sym("<="), vec![sym("call"), "rt_acr_deliver_msg", sym("wact"), sym("enc"), 0], 0],
                                                vec![sym("call-void"), "rt_acr_msg_free", sym("enc")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("not"), sym("borrowed")],
                            vec![sym("call-void"), "rt_acr_desc_release", sym("wact")]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Emit off-stack actor cleanup and descriptor retirement.
// local
fn xa_acr_rt_sched_reap() -> Val {
    vec![vec![sym("routine"), "rt_acr_reap_actor", vec![vec![sym("$x7"), sym("w"), sym("act"), sym("is_err")]], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![
        sym("$x8"),
        vec![
            sym("sb"),
            vec![sym("@l"), sym("act"), 40],
            sym("ssz"),
            vec![sym("@l"), sym("act"), 48],
            sym("atc"),
            vec![sym("@l"), sym("act"), 32],
            sym("saved_ns"),
            vec![sym("$x12"), sym("atc"), vec![sym("@l"), vec![sym("+"), sym("atc"), 122968], 0], 0],
            sym("saved_rb"),
            vec![sym("$x12"), sym("atc"), vec![sym("@l"), vec![sym("+"), sym("atc"), 122976], 0], 0],
            sym("pcap"),
            vec![sym("@gla"), "acr_pool_cap"],
            sym("cur_stk_sz"),
            vec![sym("@gla"), "acr_stack_bytes"],
            sym("pooled"),
            0,
            sym("mlk"),
            vec![sym("+"), sym("act"), 64],
            sym("mons"),
            0,
            sym("imon"),
            0,
            sym("mhead"),
            0,
            sym("ghead"),
            0,
            sym("amsg"),
            0
        ],
        vec![sym("@s"), sym("act"), 24, 0],
        vec![
            sym("$x9"),
            vec![sym("pblk"), vec![sym("@l"), sym("act"), 248]],
            vec![
                sym("$x12"),
                sym("pblk"),
                vec![
                    sym("progn"),
                    vec![sym("@s"), sym("act"), 248, 0],
                    vec![sym("call-void"), "rt_acr_cblk_free", sym("pblk")]
                ]
            ]
        ],
        vec![sym("@spin"), sym("mlk")],
        vec![sym("@s"), sym("act"), 32, 0],
        vec![sym("@sr"), sym("act"), 88, 0],
        vec![
            sym("$x12"),
            vec![sym("@l"), sym("act"), 152],
            vec![
                sym("set!"),
                sym("ghead"),
                vec![
                    sym("and"),
                    vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 152, 1],
                    281474976710652
                ]
            ]
        ],
        vec![sym("set!"), sym("mons"), vec![sym("@l"), sym("act"), 96]],
        vec![sym("@s"), sym("act"), 96, 0],
        vec![sym("set!"), sym("imon"), vec![sym("@l"), sym("act"), 240]],
        vec![sym("@s"), sym("act"), 240, 0],
        vec![sym("set!"), sym("mhead"), vec![sym("@l"), sym("act"), 72]],
        vec![sym("@s"), sym("act"), 72, 0],
        vec![sym("@s"), sym("act"), 80, 0],
        vec![sym("@s"), sym("act"), 168, 0],
        vec![sym("@s"), sym("act"), 200, 0],
        vec![sym("set!"), sym("amsg"), vec![sym("@l"), sym("act"), 112]],
        vec![sym("@s"), sym("act"), 112, 0],
        vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("act")], 104, vec![None]],
        vec![sym("@unspin"), sym("mlk")],
        vec![sym("@s"), sym("act"), 40, 0],
        vec![sym("@s"), sym("act"), 48, 0],
        vec![
            sym("$x12"),
            sym("atc"),
            vec![
                sym("$x9"),
                vec![
                    sym("sc_act"),
                    vec![sym("@l"), vec![sym("+"), sym("atc"), 122944], 0],
                    sym("sc_lid"),
                    vec![sym("@l"), vec![sym("+"), sym("atc"), 122952], 0]
                ],
                vec![
                    sym("$x12"),
                    sym("sc_act"),
                    vec![
                        sym("progn"),
                        vec![sym("@s"), vec![sym("+"), sym("atc"), 122944], 0, 0],
                        vec![sym("@s"), vec![sym("+"), sym("atc"), 122952], 0, 0],
                        vec![
                            sym("$x9"),
                            vec![sym("old_wc"), vec![sym("@l"), sym("w"), 104]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), sym("sc_act"), sym("act")],
                                    vec![sym("=="), sym("old_wc"), sym("sc_act")],
                                    vec![sym("=="), vec![sym("@la"), sym("sc_act"), 88], 0]
                                ],
                                vec![sym("call-void"), "rt_acr_desc_release", sym("sc_act")],
                                vec![
                                    sym("progn"),
                                    vec![sym("@s"), sym("w"), 104, sym("sc_act")],
                                    vec![sym("@s"), sym("w"), 112, sym("sc_lid")],
                                    vec![sym("$x12"), sym("old_wc"), vec![sym("call-void"), "rt_acr_desc_release", sym("old_wc")]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![sym("$x12"), sym("atc"), vec![sym("call-void"), "rt_acr_tc_ffi_release", sym("atc")]],
        vec![
            sym("$x12"),
            sym("atc"),
            vec![
                sym("$x8"),
                vec![
                    sym("slab_r"),
                    vec![sym("@gla"), "acr_slab_enabled"],
                    sym("cns"),
                    vec![
                        sym("$x13"),
                        sym("slab_r"),
                        vec![sym("+"), sym("atc"), 123008],
                        vec![sym("+"), vec![sym("+"), sym("sb"), sym("ssz")], 3456]
                    ],
                    sym("bnsz"),
                    vec![sym("@gla"), "acr_nursery_bytes"]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("and"), vec![sym("!="), sym("saved_ns"), 0], vec![sym("!="), sym("saved_ns"), sym("cns")]],
                    vec![sym("call-void"), "rt_acr_nur_free", sym("saved_ns"), sym("bnsz")],
                    vec![sym("set!"), sym("saved_ns"), 0]
                ],
                vec![
                    sym("$x11"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("saved_rb"), 0],
                        vec![sym("!="), sym("saved_rb"), vec![sym("+"), sym("cns"), sym("bnsz")]]
                    ],
                    vec![sym("sys-void"), sym("munmap"), sym("saved_rb"), 4096],
                    vec![sym("set!"), sym("saved_rb"), 0]
                ]
            ]
        ],
        vec![
            sym("$x11"),
            vec![
                sym("and"),
                vec![sym(">"), sym("pcap"), 0],
                vec![sym("!="), sym("sb"), 0],
                vec![sym("!="), sym("atc"), 0],
                vec![sym("=="), sym("ssz"), sym("cur_stk_sz")],
                vec![sym(">"), sym("ssz"), 4096],
                vec![sym("=="), vec![sym("@gla"), "acr_slab_enabled"], 0],
                vec![sym("<"), vec![sym("@la"), sym("w"), 136], sym("pcap")]
            ],
            vec![sym("call-void"), "rt_acr_scrub_tc", sym("atc")],
            vec![sym("call-void"), "rt_spin_lock", sym("w")],
            vec![
                sym("$x9"),
                vec![sym("pcnt"), vec![sym("@l"), sym("w"), 136]],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("pcnt"), sym("pcap")],
                    vec![
                        sym("$x9"),
                        vec![sym("phead"), vec![sym("@l"), sym("w"), 128]],
                        vec![sym("@s"), vec![sym("+"), sym("atc"), 122944], 0, sym("phead")],
                        vec![sym("@s"), vec![sym("+"), sym("atc"), 122952], 0, sym("sb")],
                        vec![sym("@s"), vec![sym("+"), sym("atc"), 122960], 0, sym("ssz")],
                        vec![sym("@s"), vec![sym("+"), sym("atc"), 122968], 0, sym("saved_ns")],
                        vec![sym("@s"), vec![sym("+"), sym("atc"), 122976], 0, sym("saved_rb")],
                        vec![sym("@s"), sym("w"), 128, sym("atc")],
                        vec![sym("@s"), sym("w"), 136, vec![sym("+"), sym("pcnt"), 1]],
                        vec![sym("set!"), sym("pooled"), 1]
                    ]
                ]
            ],
            vec![sym("call-void"), "rt_spin_unlock", sym("w")]
        ],
        vec![
            sym("if"),
            vec![
                sym("and"),
                vec![sym("!="), vec![sym("@gla"), "acr_slab_enabled"], 0],
                vec![sym("!="), sym("atc"), 0]
            ],
            vec![
                sym("if"),
                vec![sym("!="), sym("atc"), vec![sym("@l"), vec![sym("@l"), sym("w"), 48], 124104]],
                vec![sym("call-void"), "rt_acr_tc_put", sym("atc")]
            ]
        ],
        vec![
            sym("$x13"),
            sym("pooled"),
            vec![
                sym("call-void"),
                "rt_acr_free_actor_region",
                sym("sb"),
                sym("atc"),
                sym("saved_ns"),
                sym("saved_rb"),
                sym("ssz")
            ]
        ],
        vec![sym("call-void"), "rt_acr_tbl_unlink", sym("act")],
        vec![
            sym("$x8"),
            vec![sym("stc_r"), vec![sym("@l"), sym("w"), 48], sym("ldp"), vec![sym("+"), sym("stc_r"), 127576]],
            vec![sym("@s"), sym("ldp"), 0, vec![sym("-"), vec![sym("@l"), sym("ldp"), 0], 1]],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("=="), vec![sym("@l"), vec![sym("+"), sym("stc_r"), 127592], 0], 0],
                    vec![sym("<="), vec![sym("@gl"), "acr_live_actors"], 256],
                    vec![sym("=="), vec![sym("@gl"), "acr_tc_eff_cap"], vec![sym("@gl"), "acr_tc_cache"]]
                ],
                vec![
                    sym("xadd"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_live_actors"]],
                    0,
                    -1
                ],
                vec![sym("call-void"), "rt_acr_live_put", sym("stc_r"), 0]
            ]
        ],
        vec![sym("$x12"), sym("ghead"), vec![sym("call-void"), "rt_acr_mlane_free_list", sym("ghead")]],
        vec![
            sym("if"),
            vec![sym("u>"), sym("amsg"), 15],
            vec![sym("call-void"), "rt_acr_sarg_free", sym("amsg")]
        ],
        vec![
            sym("$x9"),
            vec![sym("cur"), sym("mhead")],
            vec![
                sym("while"),
                vec![sym("!="), sym("cur"), 0],
                vec![
                    sym("$x9"),
                    vec![sym("nxt"), vec![sym("@l"), sym("cur"), 0]],
                    vec![
                        sym("$x12"),
                        vec![sym("and"), vec![sym("@l"), sym("cur"), 16], vec![sym("shl"), 1, 57]],
                        vec![sym("call-void"), "rt_acr_mv_drop", sym("cur")],
                        vec![sym("call-void"), "rt_acr_msg_free", sym("cur")]
                    ],
                    vec![sym("set!"), sym("cur"), sym("nxt")]
                ]
            ]
        ],
        vec![
            sym("$x12"),
            vec![sym("@la"), sym("act"), 176],
            vec![sym("call-void"), "rt_acr_propagate_links", sym("act"), sym("is_err")]
        ],
        vec![
            sym("impl"),
            vec![sym("acr-no-node"), vec![sym("progn")]],
            vec![
                sym("portable"),
                vec![
                    sym("$x9"),
                    vec![sym("lid_r"), vec![sym("and"), vec![sym("@l"), sym("act"), 0], 4294967295]],
                    vec![
                        sym("$x12"),
                        vec![sym("@gla"), "acr_rwatch_cnt"],
                        vec![sym("call-void"), "rt_acr_rwatch_on_exit", sym("lid_r"), sym("is_err")]
                    ],
                    vec![
                        sym("$x12"),
                        vec![sym("@gla"), "acr_rmon_head"],
                        vec![sym("call-void"), "rt_acr_rmon_purge_watcher", sym("lid_r")]
                    ]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("or"), vec![sym("!="), sym("imon"), 0], vec![sym("!="), sym("mons"), 0]],
            vec![
                sym("$x8"),
                vec![
                    sym("nid"),
                    vec![sym("@gla"), "rt_node_id"],
                    sym("lid"),
                    vec![sym("and"), vec![sym("@l"), sym("act"), 0], 4294967295],
                    sym("raw_pid"),
                    vec![sym("or"), vec![sym("shl"), sym("nid"), 32], sym("lid")]
                ],
                vec![
                    sym("$x12"),
                    sym("imon"),
                    vec![
                        sym("call-void"),
                        "rt_acr_deliver_local_down",
                        sym("w"),
                        sym("imon"),
                        sym("raw_pid"),
                        sym("is_err")
                    ]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("mc"), sym("mons")],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("mc"), 0],
                        vec![
                            sym("$x9"),
                            vec![sym("wid"), vec![sym("@l"), sym("mc"), 0], sym("nxt"), vec![sym("@l"), sym("mc"), 8]],
                            vec![sym("call-void"), "rt_w2p_mon_free", sym("mc")],
                            vec![
                                sym("call-void"),
                                "rt_acr_deliver_local_down",
                                sym("w"),
                                sym("wid"),
                                sym("raw_pid"),
                                sym("is_err")
                            ],
                            vec![sym("set!"), sym("mc"), sym("nxt")]
                        ]
                    ]
                ]
            ]
        ],
        vec![sym("call-void"), "rt_acr_desc_release", sym("act")]
    ]]]
}

/// Emit the allocation failure path for an actor without a slab slot.
// local
fn xa_acr_rt_sched_slot_oom() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_slot_oom",
            vec![vec![sym("$x7"), sym("w"), sym("act")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x9"),
                vec![sym("tc"), vec![sym("@l"), sym("act"), 32]],
                vec![
                    sym("$x12"),
                    sym("tc"),
                    vec![
                        sym("$x9"),
                        vec![
                            sym("os"),
                            vec![sym("@l"), sym("tc"), 40],
                            sym("oe"),
                            vec![sym("@l"), sym("tc"), 48],
                            sym("ob"),
                            vec![sym("@l"), sym("tc"), 56]
                        ],
                        vec![sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1],
                        vec![sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0],
                        vec![sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                        vec![sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
                        vec![
                            sym("$x9"),
                            vec![sym("os_split"), vec![sym("@l"), vec![sym("+"), sym("tc"), 184], 0]],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("os_split"), 0],
                                vec![sym("@s"), vec![sym("+"), sym("tc"), 184], 0, 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("u>"), sym("oe"), sym("os")]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("os_split"), 0],
                                    vec![sym("sys-void"), sym("munmap"), sym("os"), vec![sym("-"), sym("oe"), sym("os")]],
                                    vec![
                                        sym("call-void"),
                                        "rt_acr_old_free",
                                        sym("os"),
                                        vec![sym("-"), sym("oe"), sym("os")],
                                        vec![
                                            sym("if"),
                                            vec![sym("u>="), sym("ob"), sym("os")],
                                            vec![sym("-"), sym("ob"), sym("os")],
                                            vec![sym("-"), sym("oe"), sym("os")]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("@s"), sym("tc"), 40, 0],
                        vec![sym("@s"), sym("tc"), 48, 0],
                        vec![sym("@s"), sym("tc"), 56, 0]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_reap_actor", sym("w"), sym("act"), 1]
            ]
        ]
    ]
}

/// Build the locked timer-scan, seeded-simulator, and fallback actor selection branch.
// local
fn xa_acr_rt_sched_worker_select_locked() -> Val {
    vec![sym("let"), vec![vec![sym("preempt_hog"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("w_locked"), 2], 1, 0]]], vec![sym("if"), vec![sym("=="), sym("w_locked"), 0], vec![sym("@spin"), sym("w")], vec![sym("set!"), sym("w_locked"), 0]], xa_acr_cl_flush_load_locked_form(sym("w"), sym("tc")), vec![sym("let"), vec![vec![sym("th"), sym("i64"), vec![sym("@l"), sym("w"), 24]], vec![sym("now"), sym("i64"), 0], vec![sym("cl_em"), sym("i64"), 0]], xa_acr_cl_owner_empty_form(sym("w"), sym("cl_em")), vec![sym("if"), vec![sym("!="), vec![sym("@l"), vec![sym("+"), sym("tc"), 126472], 0], 0], vec![sym("let"), vec![vec![sym("all_p"), sym("i64"), vec![sym("if"), vec![sym("or"), vec![sym("=="), vec![sym("and"), sym("tk"), 15], 0], vec![sym("and"), vec![sym("=="), vec![sym("@l"), sym("w"), 80], 0], vec![sym("=="), vec![sym("@l"), sym("w"), 8], 0], vec![sym("!="), sym("cl_em"), 0], vec![sym("=="), vec![sym("@la"), vec![sym("+"), sym("tc"), 130304], 0], 0]]], 1, 0]]], vec![sym("if"), vec![sym("or"), vec![sym("!="), sym("all_p"), 0], vec![sym(">="), vec![sym("-"), sym("tk"), vec![sym("@l"), vec![sym("+"), sym("tc"), 126480], 0]], 2]], vec![sym("let-mv"), vec![vec![sym("rq"), sym("i64")], vec![sym("anow"), sym("i64")]], vec![sym("call"), "rt_acr_arm_pending_locked", sym("w"), sym("tc"), sym("tk"), sym("all_p")], vec![sym("if"), vec![sym("!="), sym("rq"), 0], vec![sym("set!"), sym("pushed_timer"), 1]], vec![sym("set!"), sym("now"), sym("anow")], vec![sym("set!"), sym("th"), vec![sym("@l"), sym("w"), 24]]]]]], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("th"), 0], vec![sym("!="), vec![sym("@l"), sym("th"), 0], 0], vec![sym("or"), vec![sym("=="), vec![sym("and"), sym("tk"), 15], 0], vec![sym("and"), vec![sym("=="), vec![sym("@l"), sym("w"), 80], 0], vec![sym("=="), vec![sym("@l"), sym("w"), 8], 0], vec![sym("!="), sym("cl_em"), 0], vec![sym("=="), vec![sym("@la"), vec![sym("+"), sym("tc"), 130304], 0], 0]]]], vec![sym("let"), vec![vec![sym("fired"), sym("i64"), 0]], vec![sym("if"), vec![sym("=="), sym("now"), 0], vec![sym("set!"), sym("now"), vec![sym("call"), "rt_acr_clock_now", sym("tc")]]], vec![sym("while"), vec![sym("and"), vec![sym("!="), sym("th"), 0], vec![sym("!="), vec![sym("@l"), sym("th"), 0], 0], vec![sym("<"), sym("fired"), 1024], vec![sym("or"), vec![sym("<"), sym("now"), 0], vec![sym(">="), sym("now"), vec![sym("@l"), sym("th"), 16]]]], vec![sym("let"), vec![vec![sym("cur"), sym("i64"), vec![sym("@l"), sym("th"), 24]], vec![sym("dl"), sym("i64"), vec![sym("@l"), sym("th"), 16]]], vec![sym("call-void"), "rt_acr_theap_delete", sym("th"), 0], vec![sym("@s"), sym("cur"), 136, 0], vec![sym("@s"), sym("cur"), 144, 0], vec![sym("if"), vec![sym("and"), vec![sym("=="), vec![sym("@l"), sym("cur"), 16], 4], vec![sym("=="), vec![sym("@l"), sym("cur"), 128], sym("dl")]], vec![sym("let-mv"), vec![vec![sym("_old_tm"), sym("i64")], vec![sym("tm_ok"), sym("b1")]], vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16, 4, 0], vec![sym("if"), sym("tm_ok"), vec![sym("progn"), vec![sym("@s"), sym("cur"), 128, -1], vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("cur")], vec![sym("set!"), sym("pushed_timer"), 1]]]]], vec![sym("call-void"), "rt_acr_desc_release", sym("cur")], vec![sym("set!"), sym("fired"), vec![sym("+"), sym("fired"), 1]]]], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("th"), 0], vec![sym("!="), vec![sym("@l"), sym("th"), 0], 0]], vec![sym("set!"), sym("min_dl"), vec![sym("@l"), sym("th"), 16]]]]]], vec![sym("let"), vec![vec![sym("unlocked"), sym("i64"), 0]], vec![sym("if"), vec![sym("!="), sym("sim"), 0], vec![sym("if"), vec![sym("!="), vec![sym("@gla"), "acr_sim_started"], 0], vec![sym("set!"), sym("act"), vec![sym("call"), "rt_acr_pop_ready", sym("w")]]], vec![sym("progn"), vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("preempt_hog"), 0], vec![sym("=="), vec![sym("@l"), sym("w"), 8], vec![sym("@l"), sym("w"), 16]]], vec![sym("progn"), xa_acr_cl_pop_top_form(sym("w"), sym("act")), vec![sym("if"), vec![sym("!="), sym("act"), 0], vec![sym("@s"), sym("act"), 16, 1]]]], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("act"), 0], vec![sym("=="), sym("pushed_timer"), 0], vec![sym("or"), vec![sym(">="), sym("streak"), 64], vec![sym("=="), vec![sym("and"), sym("tk"), 127], 64]], vec![sym("!="), vec![sym("@la"), vec![sym("+"), sym("tc"), 130304], 0], 0]], vec![sym("progn"), vec![sym("@unspin"), sym("w")], vec![sym("set!"), sym("unlocked"), 1], vec![sym("set!"), sym("act"), vec![sym("call"), "rt_acr_inbox_drain", sym("w"), sym("tc")]]]], vec![sym("if"), vec![sym("=="), sym("act"), 0], vec![sym("if"), vec![sym("and"), vec![sym("!="), vec![sym("@l"), sym("w"), 8], 0], vec![sym("or"), vec![sym("!="), sym("pushed_timer"), 0], vec![sym(">="), sym("streak"), 64], vec![sym("=="), vec![sym("and"), sym("tk"), 63], 0]]], vec![sym("let"), vec![vec![sym("rn"), sym("i64"), vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("preempt_hog"), 0], vec![sym("!="), vec![sym("@la"), sym("w"), 80], 0]], vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80, 0], 0]]], vec![sym("if"), vec![sym("!="), sym("rn"), 0], vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("rn")]], xa_acr_cl_drain_ovf_unlock_form(sym("w"), sym("tc"), sym("act")), vec![sym("set!"), sym("unlocked"), 1]], vec![sym("progn"), vec![sym("if"), vec![sym("and"), vec![sym("=="), vec![sym("and"), sym("tk"), 15], 0], vec![sym("=="), sym("preempt_hog"), 0]], vec![sym("progn"), xa_acr_cl_pop_top_form(sym("w"), sym("act")), vec![sym("if"), vec![sym("!="), sym("act"), 0], vec![sym("@s"), sym("act"), 16, 1]]]], vec![sym("if"), vec![sym("=="), sym("act"), 0], vec![sym("progn"), vec![sym("set!"), sym("act"), vec![sym("if"), vec![sym("!="), vec![sym("@la"), sym("w"), 80], 0], vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80, 0], 0]], vec![sym("if"), vec![sym("!="), sym("act"), 0], vec![sym("@s"), sym("act"), 16, 1], vec![sym("progn"), xa_acr_cl_pop_bottom_form(sym("w"), sym("act")), vec![sym("if"), vec![sym("!="), sym("act"), 0], vec![sym("@s"), sym("act"), 16, 1], vec![sym("if"), vec![sym("!="), vec![sym("@l"), sym("w"), 8], 0], vec![sym("progn"), xa_acr_cl_drain_ovf_unlock_form(sym("w"), sym("tc"), sym("act")), vec![sym("set!"), sym("unlocked"), 1]]]]]]]]]]]]], vec![sym("if"), vec![sym("=="), sym("unlocked"), 0], vec![sym("@unspin"), sym("w")]], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("act"), 0], vec![sym("=="), sym("sim"), 0], vec![sym("!="), vec![sym("@la"), vec![sym("+"), sym("tc"), 130304], 0], 0]], vec![sym("set!"), sym("act"), vec![sym("call"), "rt_acr_inbox_drain", sym("w"), sym("tc")]]], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("pushed_timer"), 0], vec![sym("or"), vec![sym("!="), vec![sym("@la"), sym("w"), 8], 0], vec![sym(">"), vec![sym("@l"), vec![sym("+"), sym("tc"), 128064], 0], vec![sym("@l"), vec![sym("+"), sym("tc"), 128072], 0]]]], vec![sym("set!"), sym("wake_peer_t"), 1]], vec![sym("if"), vec![sym("!="), sym("wake_peer_t"), 0], vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]]]]
}

/// Build lock-free Split Chase-Lev actor selection with fallback to the locked timer/inbox path.
// local
fn xa_acr_rt_sched_worker_select() -> Val {
    vec![sym("let*"), vec![vec![sym("tk"), sym("i64"), vec![sym("+"), vec![sym("@l"), sym("w"), 144], 1]], vec![sym("streak"), sym("i64"), vec![sym("@l"), sym("w"), 120]], vec![sym("th0"), sym("i64"), vec![sym("@la"), sym("w"), 24]], vec![sym("has_arm"), sym("i64"), vec![sym("if"), vec![sym("!="), vec![sym("@l"), vec![sym("+"), sym("tc"), 126472], 0], 0], 1, 0]], vec![sym("has_th"), sym("i64"), vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("th0"), 0], vec![sym("!="), vec![sym("@la"), sym("th0"), 0], 0]], 1, 0]], vec![sym("cl_has"), sym("i64"), vec![sym("if"), vec![sym(">"), vec![sym("@l"), vec![sym("+"), sym("tc"), 128064], 0], vec![sym("@l"), vec![sym("+"), sym("tc"), 128072], 0]], 1, 0]], vec![sym("rn_has"), sym("i64"), vec![sym("if"), vec![sym("!="), vec![sym("@la"), sym("w"), 80], 0], 1, 0]], vec![sym("ovf_has"), sym("i64"), vec![sym("if"), vec![sym("!="), vec![sym("@la"), sym("w"), 8], 0], 1, 0]], vec![sym("inb_chk"), sym("i64"), vec![sym("if"), vec![sym("or"), vec![sym("=="), vec![sym("and"), sym("tk"), 15], 8], vec![sym("and"), vec![sym("=="), sym("rn_has"), 0], vec![sym("=="), sym("cl_has"), 0], vec![sym("=="), sym("ovf_has"), 0]]], 1, 0]], vec![sym("inb_has"), sym("i64"), vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("inb_chk"), 0], vec![sym("!="), vec![sym("@la"), vec![sym("+"), sym("tc"), 130304], 0], 0]], 1, 0]], vec![sym("need_tm"), sym("i64"), vec![sym("if"), vec![sym("or"), vec![sym("!="), sym("has_arm"), 0], vec![sym("and"), vec![sym("!="), sym("has_th"), 0], vec![sym("or"), vec![sym("=="), vec![sym("and"), sym("tk"), 15], 0], vec![sym("and"), vec![sym("=="), sym("rn_has"), 0], vec![sym("=="), sym("cl_has"), 0], vec![sym("=="), sym("ovf_has"), 0], vec![sym("=="), sym("inb_has"), 0]]]]], 1, 0]]], vec![sym("@sr"), sym("w"), 144, sym("tk")], vec![sym("@s"), sym("w"), 120, 0], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("sim"), 0], vec![sym("=="), sym("w_locked"), 0], vec![sym("=="), sym("need_tm"), 0]], vec![sym("progn"), vec![sym("if"), vec![sym("and"), vec![sym("<"), sym("streak"), 64], vec![sym("!="), vec![sym("and"), sym("tk"), 15], 0], vec![sym("!="), vec![sym("and"), sym("tk"), 15], 8], vec![sym("!="), sym("rn_has"), 0]], vec![sym("progn"), vec![sym("set!"), sym("act"), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80, 0]], vec![sym("if"), vec![sym("!="), sym("act"), 0], vec![sym("@s"), sym("act"), 16, 1]]]], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("act"), 0], vec![sym("or"), vec![sym(">="), sym("streak"), 64], vec![sym("=="), vec![sym("and"), sym("tk"), 15], 8]], vec![sym("!="), sym("inb_has"), 0]], vec![sym("set!"), sym("act"), vec![sym("call"), "rt_acr_inbox_drain", sym("w"), sym("tc")]]], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("act"), 0], vec![sym("or"), vec![sym(">="), sym("streak"), 64], vec![sym("=="), vec![sym("and"), sym("tk"), 15], 0]]], vec![sym("if"), vec![sym("or"), vec![sym("=="), sym("ovf_has"), 0], vec![sym("and"), vec![sym("<"), sym("streak"), 64], vec![sym("!="), vec![sym("and"), sym("tk"), 63], 0]]], vec![sym("progn"), xa_acr_cl_pop_top_form(sym("w"), sym("act")), vec![sym("if"), vec![sym("!="), sym("act"), 0], vec![sym("@s"), sym("act"), 16, 1]]]]], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("act"), 0], vec![sym("<"), sym("streak"), 64], vec![sym("!="), vec![sym("and"), sym("tk"), 15], 0]], vec![sym("progn"), xa_acr_cl_pop_bottom_form(sym("w"), sym("act")), vec![sym("if"), vec![sym("!="), sym("act"), 0], vec![sym("@s"), sym("act"), 16, 1]]]], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("act"), 0], vec![sym("!="), vec![sym("@la"), vec![sym("+"), sym("tc"), 130304], 0], 0]], vec![sym("set!"), sym("act"), vec![sym("call"), "rt_acr_inbox_drain", sym("w"), sym("tc")]]], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("act"), 0], vec![sym("!="), vec![sym("@la"), sym("w"), 8], 0]], vec![sym("progn"), vec![sym("@spin"), sym("w")], xa_acr_cl_flush_load_locked_form(sym("w"), sym("tc")), vec![sym("if"), vec![sym("and"), vec![sym("or"), vec![sym(">="), sym("streak"), 64], vec![sym("=="), vec![sym("and"), sym("tk"), 15], 0]], vec![sym("!="), vec![sym("@la"), sym("w"), 80], 0]], vec![sym("let"), vec![vec![sym("rn"), sym("i64"), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80, 0]]], vec![sym("if"), vec![sym("!="), sym("rn"), 0], vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("rn")]]]], xa_acr_cl_drain_ovf_unlock_form(sym("w"), sym("tc"), sym("act"))]], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("act"), 0], vec![sym("!="), vec![sym("@la"), sym("w"), 80], 0]], vec![sym("progn"), vec![sym("set!"), sym("act"), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80, 0]], vec![sym("if"), vec![sym("!="), sym("act"), 0], vec![sym("@s"), sym("act"), 16, 1]]]], vec![sym("if"), vec![sym("=="), sym("act"), 0], vec![sym("progn"), xa_acr_cl_pop_bottom_form(sym("w"), sym("act")), vec![sym("if"), vec![sym("!="), sym("act"), 0], vec![sym("@s"), sym("act"), 16, 1]]]], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("act"), 0], vec![sym("!="), vec![sym("@la"), vec![sym("+"), sym("tc"), 130304], 0], 0]], vec![sym("set!"), sym("act"), vec![sym("call"), "rt_acr_inbox_drain", sym("w"), sym("tc")]]]], xa_acr_rt_sched_worker_select_locked()], vec![sym("impl"), vec![sym("acr-no-reactor"), vec![sym("progn")]], vec![sym("portable"), vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("act"), 0], vec![sym("=="), sym("sim"), 0], vec![sym("or"), vec![sym("=="), vec![sym("and"), sym("tk"), 7], 0], vec![sym("and"), vec![sym(">="), sym("streak"), 32], vec![sym("=="), vec![sym("@la"), sym("w"), 8], 0]]], vec![sym("!="), vec![sym("@gla"), "acr_reactor_wshards"], 0]], vec![sym("progn"), vec![sym("if"), vec![sym("!="), vec![sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")], 0], vec![sym("call-void"), "rt_acr_reactor_poll_shard", sym("w"), 0, 0, 0, 0]], vec![sym("if"), vec![sym("=="), vec![sym("and"), sym("tk"), 63], 0], vec![sym("call-void"), "rt_acr_reactor_steal_poll_peers", sym("w"), 0, 0, 0]]]]]]]
}

/// Build the epoll/futex blocking sleep tail for xa-acr-rt-sched-worker-idle (keeps each helper under 150 LOC).
// local
fn xa_acr_rt_sched_worker_sleep() -> Val {
    vec![
        sym("if"),
        vec![sym("=="), sym("smode"), 2],
        vec![
            sym("impl"),
            vec![sym("acr-no-reactor"), vec![sym("progn")]],
            vec![
                sym("portable"),
                vec![sym("@s"), sym("oa_i"), 0, 0],
                vec![sym("call-void"), "rt_acr_reactor_poll_shard", sym("w"), 1, sym("min_dl"), 1, sym("oa_i")],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("cand"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("xadd"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_sleepers"]],
                            0,
                            -1
                        ],
                        vec![sym("@s"), sym("lg_p"), 0, 4]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 176, 0], 0],
                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_w_asleep"]], 0, -1]
                ],
                vec![sym("call-void"), "rt_acr_sleep_bit", vec![sym("@l"), sym("w"), 72], 0],
                vec![sym("set!"), sym("act"), vec![sym("@l"), sym("oa_i"), 0]],
                vec![sym("if"), vec![sym("=="), sym("act"), 0], vec![sym("continue")]]
            ]
        ],
        vec![
            sym("progn"),
            vec![
                sym("if"),
                vec![sym(">"), sym("min_dl"), 0],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("sec"), sym("i64"), vec![sym("udiv"), sym("min_dl"), 1000000000]],
                        vec![sym("nsec"), sym("i64"), vec![sym("-"), sym("min_dl"), vec![sym("*"), sym("sec"), 1000000000]]],
                        vec![sym("tsp"), sym("ptr"), vec![sym("i64->ptr"), sym("ts_i")]]
                    ],
                    vec![sym("store"), sym("i64"), sym("tsp"), 0, sym("sec")],
                    vec![sym("store"), sym("i64"), sym("tsp"), 8, sym("nsec")],
                    vec![
                        sym("sys-void"),
                        sym("futex"),
                        vec![sym("+"), sym("w"), 32],
                        137,
                        sym("wseq_s"),
                        sym("ts_i"),
                        0,
                        -1
                    ]
                ],
                vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("w"), 32], 128, sym("wseq_s"), 0, 0, 0]
            ],
            vec![
                sym("if"),
                vec![sym("!="), sym("cand"), 0],
                vec![
                    sym("progn"),
                    vec![
                        sym("xadd"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_sleepers"]],
                        0,
                        -1
                    ],
                    vec![sym("@s"), sym("lg_p"), 0, 4]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 176, 0], 0],
                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_w_asleep"]], 0, -1]
            ],
            vec![sym("call-void"), "rt_acr_sleep_bit", vec![sym("@l"), sym("w"), 72], 0],
            vec![sym("continue")]
        ]
    ]
}

/// Build the idle recheck and sleep path.
// local
fn xa_acr_rt_sched_worker_idle() -> Val {
    vec![sym("if"), vec![sym("=="), sym("act"), 0], vec![sym("let"), vec![vec![sym("wseq_s"), sym("i64"), vec![sym("@la"), sym("w"), 32]], vec![sym("smode"), sym("i64"), 1]], vec![sym("set!"), sym("ran"), 0], vec![sym("impl"), vec![sym("acr-no-reactor"), vec![sym("progn")]], vec![sym("portable"), vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("sim"), 0], vec![sym("!="), vec![sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")], 0]], vec![sym("set!"), sym("smode"), 2]]]], vec![sym("if"), vec![sym("!="), vec![sym("@l"), vec![sym("+"), sym("tc"), 127536], 0], 0], vec![sym("call-void"), "rt_acr_wsc_clear", sym("tc")]], vec![sym("if"), vec![sym("!="), vec![sym("@l"), vec![sym("+"), sym("tc"), 127592], 0], 0], vec![sym("call-void"), "rt_acr_live_put", sym("tc"), 1]], vec![sym("impl"), vec![sym("acr-lib"), vec![sym("if"), vec![sym("!="), vec![sym("@gla"), "acr_lib_stopping"], 0], vec![sym("break")]]]], vec![sym("let*"), vec![vec![sym("tdp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), vec![sym("@l"), sym("w"), 48], 124112]]], vec![sym("td"), sym("i64"), vec![sym("load"), sym("i64"), sym("tdp"), 0]]], vec![sym("if"), vec![sym("!="), sym("td"), 0], vec![sym("progn"), vec![sym("store"), sym("i64"), sym("tdp"), 0, 0], vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_attached"]], 0, sym("td")]]]], vec![sym("call-void"), "rt_acr_sleep_bit", vec![sym("@l"), sym("w"), 72], 1], vec![sym("let-mv"), vec![vec![sym("_sf_old"), sym("i64")], vec![sym("_sf_ok"), sym("b1")]], vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 176, 0, sym("smode")], vec![sym("if"), sym("_sf_ok"), vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_w_asleep"]], 0, 1]], vec![sym("call-void"), "rt_spin_lock", sym("w")], xa_acr_cl_flush_load_locked_form(sym("w"), sym("tc")), vec![sym("let*"), vec![vec![sym("local_head"), sym("i64"), vec![sym("@l"), sym("w"), 8]], vec![sym("local_next"), sym("i64"), vec![sym("@l"), sym("w"), 80]], vec![sym("local_cl"), sym("i64"), vec![sym("if"), vec![sym(">"), vec![sym("@l"), vec![sym("+"), sym("tc"), 128064], 0], vec![sym("@la"), vec![sym("+"), sym("tc"), 127936], 0]], 1, 0]], vec![sym("local_inb"), sym("i64"), vec![sym("@la"), vec![sym("+"), sym("tc"), 130304], 0]], vec![sym("thx"), sym("i64"), vec![sym("@l"), sym("w"), 24]], vec![sym("local_tm"), sym("i64"), vec![sym("if"), vec![sym("or"), vec![sym("!="), vec![sym("@l"), vec![sym("+"), sym("tc"), 126472], 0], 0], vec![sym("and"), vec![sym("!="), sym("thx"), 0], vec![sym("!="), vec![sym("@l"), sym("thx"), 0], 0], vec![sym("or"), vec![sym("=="), sym("min_dl"), 0], vec![sym("<"), vec![sym("@l"), sym("thx"), 16], sym("min_dl")]]]], 1, 0]]], vec![sym("call-void"), "rt_spin_unlock", sym("w")], vec![sym("if"), vec![sym("and"), vec![sym("or"), vec![sym("!="), sym("local_head"), 0], vec![sym("!="), sym("local_next"), 0], vec![sym("!="), sym("local_cl"), 0], vec![sym("!="), sym("local_inb"), 0], vec![sym("!="), sym("local_tm"), 0]], vec![sym("or"), vec![sym("=="), sym("sim"), 0], vec![sym("!="), vec![sym("@gla"), "acr_sim_started"], 0]]], vec![sym("progn"), vec![sym("if"), vec![sym("!="), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 176, 0], 0], vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_w_asleep"]], 0, -1]], vec![sym("call-void"), "rt_acr_sleep_bit", vec![sym("@l"), sym("w"), 72], 0], vec![sym("continue")]]]], vec![sym("impl"), vec![sym("acr-no-reactor"), vec![sym("progn")]], vec![sym("portable"), vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("smode"), 1], vec![sym("=="), sym("sim"), 0], vec![sym("!="), vec![sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")], 0]], vec![sym("progn"), vec![sym("if"), vec![sym("!="), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 176, 0], 0], vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_w_asleep"]], 0, -1]], vec![sym("call-void"), "rt_acr_sleep_bit", vec![sym("@l"), sym("w"), 72], 0], vec![sym("continue")]]]]], vec![sym("let*"), vec![vec![sym("lg_p"), sym("i64"), vec![sym("+"), vec![sym("@l"), sym("w"), 48], 124080]], vec![sym("lg"), sym("i64"), vec![sym("@l"), sym("lg_p"), 0]], vec![sym("mw"), sym("i64"), vec![sym("if"), vec![sym("and"), vec![sym("!="), vec![sym("@gla"), "acr_steal_enabled"], 0], vec![sym(">"), vec![sym("@gla"), "acr_nworkers"], 1]], 1, 0]], vec![sym("cand"), sym("i64"), vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("mw"), 0], vec![sym("=="), sym("lg"), 0]], 1, 0]]], vec![sym("if"), vec![sym("!="), sym("cand"), 0], vec![sym("progn"), vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_sleepers"]], 0, 1], vec![sym("fence")]]], vec![sym("set!"), sym("act"), vec![sym("call"), "rt_acr_try_steal", sym("w"), 1]], vec![sym("impl"), vec![sym("acr-no-reactor"), vec![sym("progn")]], vec![sym("portable"), vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("act"), 0], vec![sym("=="), sym("sim"), 0]], vec![sym("progn"), vec![sym("@s"), sym("oa_i"), 0, 0], vec![sym("call-void"), "rt_acr_reactor_steal_poll_peers", sym("w"), 1, sym("oa_i"), sym("pdl_i")], vec![sym("set!"), sym("act"), vec![sym("@l"), sym("oa_i"), 0]]]]]], vec![sym("if"), vec![sym("!="), sym("act"), 0], vec![sym("progn"), vec![sym("if"), vec![sym("!="), sym("cand"), 0], vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_sleepers"]], 0, -1]], vec![sym("if"), vec![sym("!="), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 176, 0], 0], vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_w_asleep"]], 0, -1]], vec![sym("call-void"), "rt_acr_sleep_bit", vec![sym("@l"), sym("w"), 72], 0]], vec![sym("let*"), vec![vec![sym("seen"), sym("i64"), vec![sym("@l"), sym("w"), 168]], vec![sym("short"), sym("i64"), vec![sym("if"), vec![sym("or"), vec![sym("!="), vec![sym("and"), sym("seen"), 1], 0], vec![sym("and"), vec![sym("!="), sym("mw"), 0], vec![sym("=="), sym("cand"), 0]]], 1, 0]], vec![sym("watch"), sym("i64"), vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("short"), 0], vec![sym("!="), vec![sym("and"), sym("seen"), 2], 0], vec![sym("!="), sym("cand"), 0], vec![sym("=="), vec![sym("-"), vec![sym("@gla"), "acr_idle_nappers"], sym("probing")], 0]], 1, 0]]], vec![sym("impl"), vec![sym("acr-no-reactor"), vec![sym("progn")]], vec![sym("portable"), vec![sym("let"), vec![vec![sym("pdl"), sym("i64"), vec![sym("@l"), sym("pdl_i"), 0]]], vec![sym("if"), vec![sym("and"), vec![sym(">"), sym("pdl"), 0], vec![sym("or"), vec![sym("=="), sym("min_dl"), 0], vec![sym("<"), sym("pdl"), sym("min_dl")]]], vec![sym("set!"), sym("min_dl"), sym("pdl")]]]]], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("short"), 0], vec![sym("=="), sym("watch"), 0], vec![sym("!="), sym("cand"), 0]], vec![sym("progn"), vec![sym("if"), vec![sym("!="), sym("probing"), 0], vec![sym("progn"), vec![sym("set!"), sym("probing"), 0], vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_nappers"]], 0, -1]]], vec![sym("if"), vec![sym("!="), vec![sym("call"), "rt_acr_peer_runnext_locked", sym("w")], 0], vec![sym("set!"), sym("watch"), 1]]]], vec![sym("if"), vec![sym("or"), vec![sym("!="), sym("short"), 0], vec![sym("!="), sym("watch"), 0]], vec![sym("let"), vec![vec![sym("bd"), sym("i64"), vec![sym("+"), vec![sym("call"), "rt_acr_clock_now", sym("tc")], vec![sym("if"), vec![sym("!="), sym("short"), 0], 250000, 2000000]]]], vec![sym("if"), vec![sym("=="), sym("probing"), 0], vec![sym("progn"), vec![sym("set!"), sym("probing"), 1], vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_nappers"]], 0, 1]]], vec![sym("if"), vec![sym("!="), sym("cand"), 0], vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_sleepers"]], 0, -1]], vec![sym("@s"), sym("lg_p"), 0, vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("seen"), 1], 0], 4, vec![sym("if"), vec![sym(">"), sym("lg"), 0], vec![sym("-"), sym("lg"), 1], 0]]], vec![sym("set!"), sym("cand"), 0], vec![sym("if"), vec![sym("or"), vec![sym("=="), sym("min_dl"), 0], vec![sym("<"), sym("bd"), sym("min_dl")]], vec![sym("set!"), sym("min_dl"), sym("bd")]]]], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("sim"), 0], vec![sym("=="), vec![sym("and"), sym("seen"), 1], 0], vec![sym("=="), sym("lg"), 0]], vec![sym("progn"), vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("short"), 0], vec![sym("=="), sym("watch"), 0]], vec![sym("call-void"), "rt_acr_cap_reclaim_idle", sym("w"), sym("wseq_s"), sym("min_dl")]], vec![sym("call-void"), "rt_acr_slab_reclaim_idle", sym("w"), sym("wseq_s"), sym("min_dl")], vec![sym("let"), vec![vec![sym("td"), sym("i64"), vec![sym("call"), "rt_acr_all_trim_due"]]], vec![sym("if"), vec![sym("and"), vec![sym(">"), sym("td"), 0], vec![sym("or"), vec![sym("=="), sym("min_dl"), 0], vec![sym("<"), sym("td"), sym("min_dl")]]], vec![sym("set!"), sym("min_dl"), sym("td")]]]]], xa_acr_rt_sched_worker_sleep()]]]]]]
}

/// Build the YIELD_PARK / YIELD_PARK_RECV commit, TC/stack detachment, and Dekker lane recheck.
// local
fn xa_acr_rt_sched_worker_park() -> Val {
    vec![sym("let*"), vec![vec![sym("park_dl"), sym("i64"), vec![sym("@l"), vec![sym("+"), sym("atc"), 122936], 0]], vec![sym("stk_c"), sym("i64"), vec![sym("@l"), sym("act"), 40]], vec![sym("ssz_c"), sym("i64"), vec![sym("@l"), sym("act"), 48]], vec![sym("detach"), sym("i64"), vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("yk"), 6], vec![sym("!="), vec![sym("@gla"), "acr_slab_enabled"], 0], vec![sym("!="), sym("stk_c"), 0]], vec![sym("if"), vec![sym("and"), vec![sym(">"), vec![sym("@gl"), "acr_tc_attached"], vec![sym("@gl"), "acr_tc_eff_cap"]], vec![sym("=="), vec![sym("@la"), sym("act"), 168], 0], vec![sym("=="), vec![sym("shr"), vec![sym("@la"), sym("act"), 152], 48], 0], vec![sym("!="), vec![sym("@la"), sym("act"), 192], 2], vec![sym("!="), vec![sym("call"), "rt_acr_tc_clean", sym("atc")], 0]], 1, 0], 0]], vec![sym("b"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("stk_c"), vec![sym("@l"), sym("act"), 48]], 2560]], vec![sym("blk_c"), sym("i64"), vec![sym("@l"), sym("act"), 248]], vec![sym("sdet"), sym("i64"), 0]], vec![sym("if"), vec![sym("!="), sym("detach"), 0], vec![sym("let"), vec![vec![sym("sc_act"), sym("i64"), vec![sym("@l"), vec![sym("+"), sym("atc"), 122944], 0]], vec![sym("sc_lid"), sym("i64"), vec![sym("@l"), vec![sym("+"), sym("atc"), 122952], 0]]], vec![sym("if"), vec![sym("!="), sym("sc_act"), 0], vec![sym("progn"), vec![sym("@s"), vec![sym("+"), sym("atc"), 122944], 0, 0], vec![sym("@s"), vec![sym("+"), sym("atc"), 122952], 0, 0], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("sc_act"), sym("act")], vec![sym("!="), vec![sym("@la"), sym("sc_act"), 88], 0]], vec![sym("call-void"), "rt_acr_wsc_set", sym("w"), sym("sc_act"), sym("sc_lid")], vec![sym("call-void"), "rt_acr_desc_release", sym("sc_act")]]]]]], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("detach"), 0], vec![sym("=="), sym("blk_c"), 0]], vec![sym("set!"), sym("blk_c"), vec![sym("call"), "rt_acr_park_evac_direct", sym("act"), sym("atc")]]], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("detach"), 0], vec![sym("!="), sym("blk_c"), 0]], vec![sym("set!"), sym("sdet"), vec![sym("call"), "rt_acr_stk_detach", sym("act"), sym("atc"), sym("blk_c")]]], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("detach"), 0], vec![sym("=="), sym("sdet"), 0]], vec![sym("call-void"), "rt_acr_tc_snapshot", sym("atc"), sym("b"), 0]], vec![sym("let"), vec![vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("act"), 64]], vec![sym("wake_p"), sym("i64"), 0]], vec![sym("@spin"), sym("mlk")], vec![sym("if"), vec![sym("!="), sym("detach"), 0], vec![sym("@s"), sym("act"), 32, 0]], vec![sym("if"), vec![sym("!="), sym("sdet"), 0], vec![sym("@s"), sym("act"), 40, 0]], vec![sym("let*"), vec![vec![sym("gh"), sym("i64"), vec![sym("@la"), sym("act"), 152]], vec![sym("ready"), sym("i64"), vec![sym("if"), vec![sym("or"), vec![sym("!="), vec![sym("@l"), sym("act"), 168], 0], vec![sym("!="), vec![sym("shr"), sym("gh"), 48], 0], vec![sym("=="), vec![sym("@la"), sym("act"), 192], 2]], 1, 0]]], vec![sym("if"), vec![sym("and"), vec![sym(">"), sym("park_dl"), -2], vec![sym("<="), sym("park_dl"), 0], vec![sym("=="), sym("ready"), 0], vec![sym("=="), vec![sym("@l"), sym("act"), 144], 0]], vec![sym("progn"), vec![sym("@s"), sym("act"), 128, 0], vec![sym("@s"), sym("act"), 120, vec![sym("+"), vec![sym("@l"), sym("act"), 120], 1]], vec![sym("if"), vec![sym("=="), sym("gh"), 0], vec![sym("@sr"), sym("act"), 16, 4], vec![sym("progn"), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 4], vec![sym("if"), vec![sym("!="), vec![sym("shr"), vec![sym("@la"), sym("act"), 152], 48], 0], vec![sym("if"), vec![sym("=="), sym("sim"), 0], vec![sym("progn"), vec![sym("@s"), sym("act"), 16, 0], xa_acr_cl_push_form(sym("w"), sym("act"), None), vec![sym("set!"), sym("wake_p"), 1]], vec![sym("progn"), vec![sym("@spin"), sym("w")], vec![sym("@s"), sym("act"), 16, 0], vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")], vec![sym("if"), vec![sym("!="), vec![sym("@l"), sym("w"), 8], vec![sym("@l"), sym("w"), 16]], vec![sym("set!"), sym("wake_p"), 1]], vec![sym("@unspin"), sym("w")]]]]]]], vec![sym("if"), vec![sym("and"), vec![sym("!="), sym("ready"), 0], vec![sym("=="), vec![sym("@l"), sym("act"), 144], 0], vec![sym("=="), sym("sim"), 0]], vec![sym("progn"), vec![sym("@s"), sym("act"), 16, 0], vec![sym("@s"), sym("act"), 128, 0], xa_acr_cl_push_form(sym("w"), sym("act"), None), vec![sym("set!"), sym("wake_p"), 1]], vec![sym("progn"), vec![sym("@spin"), sym("w")], vec![sym("if"), vec![sym("!="), sym("ready"), 0], vec![sym("progn"), vec![sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("act")], vec![sym("@s"), sym("act"), 16, 0], vec![sym("@s"), sym("act"), 128, 0], vec![sym("if"), vec![sym("=="), sym("sim"), 0], xa_acr_cl_push_form(sym("w"), sym("act"), true), vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")]], vec![sym("let"), vec![vec![sym("wp_cl"), sym("i64"), 0]], xa_acr_cl_len_set_form(sym("w"), sym("wp_cl")), vec![sym("if"), vec![sym("or"), vec![sym("!="), vec![sym("@l"), sym("w"), 8], vec![sym("@l"), sym("w"), 16]], vec![sym(">"), sym("wp_cl"), 1]], vec![sym("set!"), sym("wake_p"), 1]]]], vec![sym("progn"), vec![sym("@s"), sym("act"), 120, vec![sym("+"), vec![sym("@l"), sym("act"), 120], 1]], vec![sym("let"), vec![vec![sym("gl_hit"), sym("i64"), 0]], vec![sym("if"), vec![sym("=="), sym("gh"), 0], vec![sym("@sr"), sym("act"), 16, 4], vec![sym("progn"), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 4], vec![sym("if"), vec![sym("!="), vec![sym("shr"), vec![sym("@la"), sym("act"), 152], 48], 0], vec![sym("set!"), sym("gl_hit"), 1]]]], vec![sym("if"), vec![sym("or"), vec![sym("!="), sym("gl_hit"), 0], vec![sym("=="), vec![sym("call"), "rt_acr_park_timer_locked", sym("w"), sym("act"), sym("park_dl")], 0]], vec![sym("progn"), vec![sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("act")], vec![sym("@s"), sym("act"), 16, 0], vec![sym("@s"), sym("act"), 128, 0], vec![sym("if"), vec![sym("=="), sym("sim"), 0], xa_acr_cl_push_form(sym("w"), sym("act"), true), vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")]], vec![sym("let"), vec![vec![sym("wp_cl2"), sym("i64"), 0]], xa_acr_cl_len_set_form(sym("w"), sym("wp_cl2")), vec![sym("if"), vec![sym("or"), vec![sym("!="), vec![sym("@l"), sym("w"), 8], vec![sym("@l"), sym("w"), 16]], vec![sym(">"), sym("wp_cl2"), 1]], vec![sym("set!"), sym("wake_p"), 1]]]]]]]], vec![sym("@unspin"), sym("w")]]]]], vec![sym("@unspin"), sym("mlk")], vec![sym("if"), vec![sym("!="), sym("detach"), 0], vec![sym("call-void"), "rt_acr_tc_put", sym("atc")]], vec![sym("if"), vec![sym("!="), sym("sdet"), 0], vec![sym("let"), vec![vec![sym("cn"), sym("i64"), vec![sym("+"), sym("b"), 896]]], vec![sym("call-void"), "rt_acr_free_actor_region", sym("stk_c"), 0, sym("cn"), vec![sym("+"), sym("cn"), vec![sym("@gla"), "acr_nursery_bytes"]], sym("ssz_c")]]], vec![sym("if"), vec![sym("!="), sym("wake_p"), 0], vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]]]]
}

/// Build the context switch and post-switch yield handling.
// local
fn xa_acr_rt_sched_worker_dispatch() -> Val {
    vec![sym("let*"), vec![vec![sym("atc"), sym("i64"), vec![sym("@l"), sym("act"), 32]], vec![sym("budget"), sym("i64"), vec![sym("@gla"), "acr_slice_budget"]], vec![sym("slice"), sym("i64"), vec![sym("if"), vec![sym("=="), vec![sym("@l"), sym("w"), 184], 0], sym("budget"), vec![sym("+"), 1, vec![sym("urem"), vec![sym("call"), "rt_acr_sim_rand"], sym("budget")]]]]], vec![sym("@s"), vec![sym("+"), sym("atc"), 122880], 0, sym("slice")], vec![sym("@s"), vec![sym("+"), sym("atc"), 122896], 0, sym("w")], vec![sym("@s"), vec![sym("+"), sym("atc"), 122912], 0, 0], vec![sym("@s"), vec![sym("+"), sym("atc"), 122928], 0, 0], vec![sym("@s"), sym("w"), 88, sym("act")], vec![sym("call-void"), "rt_acr_ctx_switch", vec![sym("+"), sym("w"), 40], vec![sym("@l"), sym("act"), 24], sym("atc")], vec![sym("let"), vec![vec![sym("hprev"), sym("i64"), vec![sym("@l"), sym("w"), 96]]], vec![sym("if"), vec![sym("!="), sym("hprev"), 0], vec![sym("progn"), vec![sym("@s"), sym("w"), 96, 0], vec![sym("call-void"), "rt_spin_unlock", vec![sym("+"), sym("hprev"), 64]]]]], vec![sym("set!"), sym("act"), vec![sym("@l"), sym("w"), 88]], vec![sym("set!"), sym("atc"), vec![sym("@l"), sym("act"), 32]], vec![sym("let"), vec![vec![sym("yk"), sym("i64"), vec![sym("@l"), vec![sym("+"), sym("atc"), 122928], 0]]], vec![sym("if"), vec![sym("=="), sym("yk"), 1], vec![sym("let"), vec![vec![sym("wake_p"), sym("i64"), 0]], vec![sym("let"), vec![vec![sym("cl_pb"), sym("i64"), vec![sym("@l"), vec![sym("+"), sym("tc"), 128064], 0]]], vec![sym("if"), vec![sym(">"), sym("cl_pb"), vec![sym("@l"), vec![sym("+"), sym("tc"), 128000], 0]], vec![sym("@sr"), vec![sym("+"), sym("tc"), 128000], 0, sym("cl_pb")]]], vec![sym("call-void"), "rt_spin_lock", sym("w")], vec![sym("@s"), sym("act"), 16, 0], vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")], vec![sym("if"), vec![sym("or"), vec![sym("!="), vec![sym("@l"), sym("w"), 8], vec![sym("@l"), sym("w"), 16]], vec![sym(">"), vec![sym("@l"), vec![sym("+"), sym("tc"), 128064], 0], vec![sym("@l"), vec![sym("+"), sym("tc"), 128072], 0]], vec![sym("!="), vec![sym("@la"), vec![sym("+"), sym("tc"), 130304], 0], 0]], vec![sym("set!"), sym("wake_p"), 1]], vec![sym("if"), vec![sym("!="), sym("wake_p"), 0], vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("w")], vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]], vec![sym("set!"), sym("w_locked"), 2]]], vec![sym("if"), vec![sym("or"), vec![sym("=="), sym("yk"), 2], vec![sym("=="), sym("yk"), 6]], xa_acr_rt_sched_worker_park(), vec![sym("if"), vec![sym("or"), vec![sym("=="), sym("yk"), 3], vec![sym("=="), sym("yk"), 4]], vec![sym("call-void"), "rt_acr_reap_actor", sym("w"), sym("act"), vec![sym("if"), vec![sym("=="), sym("yk"), 3], 0, 1]], vec![sym("if"), vec![sym("=="), sym("yk"), 5], vec![sym("let"), vec![vec![sym("wake_p"), sym("i64"), 0]], vec![sym("call-void"), "rt_spin_lock", sym("w")], vec![sym("if"), vec![sym("!="), vec![sym("@l"), sym("act"), 144], 0], vec![sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("act")]], vec![sym("if"), vec![sym("!="), vec![sym("@la"), sym("act"), 216], 0], vec![sym("progn"), vec![sym("@s"), sym("act"), 16, 0], vec![sym("@s"), sym("act"), 128, 0], vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")], vec![sym("if"), vec![sym("!="), vec![sym("@l"), sym("w"), 8], vec![sym("@l"), sym("w"), 16]], vec![sym("set!"), sym("wake_p"), 1]]], vec![sym("progn"), vec![sym("@s"), sym("act"), 16, 5], vec![sym("@s"), sym("act"), 120, vec![sym("+"), vec![sym("@l"), sym("act"), 120], 1]], vec![sym("@s"), sym("act"), 128, 0]]], vec![sym("if"), vec![sym("!="), sym("wake_p"), 0], vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("w")], vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]], vec![sym("set!"), sym("w_locked"), 1]]], vec![sym("sys-void"), sym("exit_group"), 125]]]]]]]
}

/// Build the adaptive post-run spin of an idle worker (delegated to xa-acr-links-worker-spin).
// local
fn xa_acr_rt_sched_worker_spin() -> Val {
    xa_acr_links_worker_spin()
}

/// Assemble the worker loop with the original lexical scopes.
// local
fn xa_acr_rt_sched_worker_loop() -> Val {
    vec![vec![sym("routine"), "rt_acr_worker_entry", vec![vec![sym("w"), sym("i64")]], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![sym("let"), vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]], vec![sym("ts_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]], vec![sym("oa_i"), sym("i64"), 0], vec![sym("pdl_i"), sym("i64"), 0], vec![sym("probing"), sym("i64"), 0], vec![sym("ran"), sym("i64"), 0], vec![sym("w_locked"), sym("i64"), 0]], vec![sym("impl"), vec![sym("acr-no-reactor"), vec![sym("progn")]], vec![sym("portable"), vec![sym("set!"), sym("oa_i"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]], vec![sym("set!"), sym("pdl_i"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]]], vec![sym("@s"), sym("w"), 48, sym("tc")], vec![sym("@s"), vec![sym("+"), sym("tc"), 122888], 0, 0], vec![sym("@s"), vec![sym("+"), sym("tc"), 122896], 0, sym("w")], vec![sym("@s"), vec![sym("+"), sym("tc"), 114688], 0, 0], vec![sym("@s"), vec![sym("+"), sym("tc"), 118784], 0, 0], vec![sym("@sr"), sym("w"), 64, 1], vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("w"), 64], 129, 2147483647, 0, 0, 0], vec![sym("while"), vec![sym("=="), 1, 1], vec![sym("let"), vec![vec![sym("act"), sym("i64"), 0], vec![sym("min_dl"), sym("i64"), 0], vec![sym("pushed_timer"), sym("i64"), 0], vec![sym("wake_peer_t"), sym("i64"), 0], vec![sym("sim"), sym("i64"), vec![sym("@l"), sym("w"), 184]]], xa_acr_rt_sched_worker_select(), xa_acr_rt_sched_worker_poll(), vec![sym("if"), vec![sym("=="), sym("act"), 0], vec![sym("set!"), sym("act"), vec![sym("call"), "rt_acr_try_steal", sym("w"), 0]]], xa_acr_rt_sched_worker_spin(), xa_acr_rt_sched_worker_idle(), vec![sym("if"), vec![sym("or"), vec![sym("=="), sym("ran"), 0], vec![sym("!="), sym("probing"), 0]], vec![sym("let*"), vec![vec![sym("np"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_nappers"]]], vec![sym("left"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("probing"), 0], vec![sym("-"), vec![sym("xadd"), sym("i64"), sym("np"), 0, -1], 1], vec![sym("load-acq"), sym("i64"), sym("np"), 0]]]], vec![sym("set!"), sym("probing"), 0], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("left"), 0], vec![sym("!="), vec![sym("@gla"), "acr_idle_sleepers"], 0], vec![sym("!="), vec![sym("call"), "rt_acr_peer_runnext_locked", sym("w")], 0]], vec![sym("call-void"), "rt_acr_signal_sleeping_peer", sym("w")]]]], vec![sym("set!"), sym("ran"), 1], vec![sym("if"), vec![sym("and"), vec![sym("=="), vec![sym("@l"), sym("act"), 32], 0], vec![sym("=="), vec![sym("@l"), sym("act"), 40], 0], vec![sym("!="), vec![sym("@l"), sym("act"), 24], 0], vec![sym("!="), vec![sym("@l"), sym("act"), 248], 0]], vec![sym("if"), vec![sym("=="), vec![sym("call"), "rt_acr_stk_attach", sym("act")], 0], vec![sym("progn"), vec![sym("call-void"), "rt_acr_reap_actor", sym("w"), sym("act"), 1], vec![sym("continue")]]]], vec![sym("if"), vec![sym("=="), vec![sym("@l"), sym("act"), 32], 0], vec![sym("let*"), vec![vec![sym("started"), sym("i64"), vec![sym("@l"), sym("act"), 24]], vec![sym("ntc"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("started"), 0], vec![sym("call"), "rt_acr_tc_fresh"], vec![sym("if"), vec![sym("=="), vec![sym("@gl"), "acr_sim_tc_oom"], 0], vec![sym("call"), "rt_acr_tc_alloc"], 0]]]], vec![sym("if"), vec![sym("=="), sym("ntc"), 0], vec![sym("progn"), vec![sym("set!"), sym("ntc"), vec![sym("@l"), vec![sym("@l"), sym("w"), 48], 124104]], vec![sym("call-void"), "rt_acr_clear_tc", sym("ntc")], vec![sym("@s"), sym("ntc"), 0, sym("ntc")], vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("ntc")], 65480, vec![None]], vec![sym("@sr"), sym("act"), 192, 2]]], vec![sym("if"), vec![sym("!="), sym("started"), 0], vec![sym("progn"), vec![sym("call-void"), "rt_acr_tc_snapshot", sym("ntc"), vec![sym("+"), vec![sym("+"), vec![sym("@l"), sym("act"), 40], vec![sym("@l"), sym("act"), 48]], 2560], 1], vec![sym("let"), vec![vec![sym("pol"), sym("i64"), vec![sym("@gla"), "acr_nursery_max"]]], vec![sym("@s"), vec![sym("+"), sym("ntc"), 122992], 0, vec![sym("if"), vec![sym("<"), sym("pol"), 0], vec![sym("-"), 0, sym("pol")], sym("pol")]]], vec![sym("@s"), vec![sym("+"), sym("ntc"), 123000], 0, 0]]], vec![sym("@sr"), sym("act"), 32, sym("ntc")]]], vec![sym("if"), vec![sym("and"), vec![sym("=="), vec![sym("@l"), sym("act"), 24], 0], vec![sym("=="), vec![sym("@l"), sym("act"), 40], 0]], vec![sym("let-mv"), vec![vec![sym("fstk"), sym("i64")], vec![sym("_ftc"), sym("i64")], vec![sym("_fns"), sym("i64")], vec![sym("_frb"), sym("i64")]], vec![sym("call"), "rt_acr_alloc_actor_region"], vec![sym("if"), vec![sym("=="), sym("fstk"), 0], vec![sym("progn"), vec![sym("call-void"), "rt_acr_slot_oom", sym("w"), sym("act")], vec![sym("continue")]]], vec![sym("@s"), sym("act"), 40, sym("fstk")]]], vec![sym("if"), vec![sym("=="), vec![sym("@l"), sym("act"), 24], 0], vec![sym("let*"), vec![vec![sym("lns"), sym("i64"), vec![sym("+"), vec![sym("+"), vec![sym("@l"), sym("act"), 40], vec![sym("@l"), sym("act"), 48]], 3456]], vec![sym("srsp"), sym("i64"), vec![sym("call"), "rt_acr_init_tc", sym("act"), sym("w"), sym("lns"), vec![sym("+"), sym("lns"), vec![sym("@gla"), "acr_nursery_bytes"]]]]], vec![sym("@s"), sym("act"), 24, sym("srsp")]]], xa_acr_rt_sched_worker_dispatch()]]]]]
}

/// Emit simulator release and scheduler I/O parking/wake paths.
// local
fn xa_acr_rt_sched_io_and_sim() -> Val {
    vec![vec![sym("routine"), "rt_acr_sim_release", None, sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![sym("if"), vec![sym("=="), vec![sym("@gla"), "acr_sim_seed"], 0], vec![sym("ret")]], vec![sym("let"), vec![vec![sym("sw"), sym("i64"), vec![sym("@gla"), "acr_workers_ptr"]]], vec![sym("if"), vec![sym("=="), sym("sw"), 0], vec![sym("ret")]], vec![sym("if"), vec![sym("=="), vec![sym("@gla"), "acr_sim_started"], 0], vec![sym("progn"), vec![sym("@gsr"), "acr_sim_started", 1], vec![sym("fence")]]], vec![sym("let"), vec![vec![sym("wk"), sym("i64"), vec![sym("call"), "rt_acr_claim_worker_wake_ex", sym("sw")]]], vec![sym("if"), vec![sym("!="), sym("wk"), 0], vec![sym("call-void"), "rt_acr_signal_worker", sym("sw"), sym("wk")]]]]], vec![sym("routine"), "rt_acr_park_wait_io", vec![vec![sym("act"), sym("i64")]], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![sym("let"), vec![vec![sym("oa_p"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]], vec![sym("while"), vec![sym("=="), vec![sym("if"), vec![sym("=="), vec![sym("@la"), sym("act"), 216], 0], 0, vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 216, 0]], 0], vec![sym("if"), vec![sym("<"), vec![sym("@l"), sym("act"), 8], 0], vec![sym("progn"), vec![sym("call-void"), "rt_acr_sim_release"], vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("act"), 216], 128, 0, 0, 0, 0]], vec![sym("let*"), vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]], vec![sym("w"), sym("i64"), vec![sym("@l"), vec![sym("+"), sym("tc"), 122896], 0]], vec![sym("streak"), sym("i64"), vec![sym("@l"), sym("w"), 120]], vec![sym("handed"), sym("i64"), 0]], xa_acr_cl_park_io_handoff_form(), vec![sym("if"), vec![sym("=="), sym("handed"), 0], vec![sym("let"), vec![vec![sym("sched_rsp"), sym("i64"), vec![sym("@l"), sym("w"), 40]], vec![sym("sched_tc"), sym("i64"), vec![sym("@l"), sym("w"), 48]]], vec![sym("@s"), vec![sym("+"), sym("tc"), 122928], 0, 5], vec![sym("call-void"), "rt_acr_ctx_switch", vec![sym("+"), sym("act"), 24], sym("sched_rsp"), sym("sched_tc")], vec![sym("let"), vec![vec![sym("w2"), sym("i64"), vec![sym("@l"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122896], 0]]], vec![sym("if"), vec![sym("!="), sym("w2"), 0], vec![sym("let"), vec![vec![sym("prev"), sym("i64"), vec![sym("@l"), sym("w2"), 96]]], vec![sym("if"), vec![sym("!="), sym("prev"), 0], vec![sym("progn"), vec![sym("@s"), sym("w2"), 96, 0], vec![sym("@sr"), sym("prev"), 64, 0]]]]]]]], vec![sym("if"), vec![sym("!="), vec![sym("@l"), sym("act"), 128], 0], vec![sym("progn"), vec![sym("@s"), sym("act"), 128, 0], vec![sym("break")]]]]]]], vec![sym("if"), vec![sym("and"), vec![sym(">="), vec![sym("@l"), sym("act"), 8], 0], vec![sym("=="), vec![sym("@la"), sym("act"), 192], 2]], vec![sym("@s"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122880], 0, 0]]]]
}

/// Emit cross-thread I/O wake helper.
// local
fn xa_acr_rt_sched_io_wake() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_wake_from_io",
            vec![vec![sym("act"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("act"), 64]]],
                vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                vec![sym("@sr"), sym("act"), 216, 1],
                vec![
                    sym("$x9"),
                    vec![sym("widx"), vec![sym("@la"), sym("act"), 8]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("widx"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                            vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("act"), 216], 129, 1, 0, 0, 0],
                            vec![sym("ret")]
                        ],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("warr"),
                                vec![sym("@gla"), "acr_workers_ptr"],
                                sym("w"),
                                0,
                                sym("need_wake"),
                                0,
                                sym("wake_peer"),
                                0
                            ],
                            vec![
                                sym("while"),
                                vec![sym("=="), 1, 1],
                                vec![sym("set!"), sym("w"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("widx"), 192]]],
                                vec![sym("call-void"), "rt_spin_lock", sym("w")],
                                vec![
                                    sym("$x9"),
                                    vec![sym("widx2"), vec![sym("@la"), sym("act"), 8]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("widx2"), sym("widx")],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("$x11"),
                                                vec![sym("=="), vec![sym("@l"), sym("act"), 16], 5],
                                                vec![sym("@s"), sym("act"), 16, 0],
                                                vec![sym("@s"), sym("act"), 128, 0],
                                                vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                                                vec![
                                                    sym("$x10"),
                                                    sym("wake_peer"),
                                                    1,
                                                    sym("need_wake"),
                                                    vec![sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]
                                                ],
                                                vec![
                                                    sym("$x15"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("!="), sym("need_wake"), 0],
                                                        vec![sym("=="), vec![sym("@l"), sym("w"), 8], vec![sym("@l"), sym("w"), 16]]
                                                    ],
                                                    sym("wake_peer"),
                                                    0
                                                ]
                                            ],
                                            vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                                            vec![sym("break")]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                                            vec![sym("set!"), sym("widx"), sym("widx2")],
                                            vec![sym("if"), vec![sym("<"), sym("widx"), 0], vec![sym("break")]]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("need_wake"), 0],
                                vec![sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("need_wake")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("wake_peer"), 0],
                                vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Emit hardware and kernel probes used during initialization.
// local
fn xa_acr_rt_sched_platform_probes() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_probe_fsgsbase",
            None,
            sym("i64"),
            vec![sym("$x12"), vec![sym("arch-id")], vec![sym("ret"), 0]],
            vec![
                sym("$x9"),
                vec![
                    sym("afd"),
                    vec![
                        sym("sys"),
                        sym("openat"),
                        -100,
                        vec![sym("val->i64"), vec![sym("data"), "acr_d_auxv_path"]],
                        524288,
                        0
                    ]
                ],
                vec![sym("if"), vec![sym("<"), sym("afd"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("abuf"), sym("ptr"), vec![sym("alloca"), 1024]],
                        vec![sym("$x2"), sym("rem"), 0, sym("use_fsgs"), 0, sym("done_aux"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("=="), sym("done_aux"), 0],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("nr"),
                                vec![
                                    sym("sys"),
                                    sym("read"),
                                    sym("afd"),
                                    vec![sym("+"), vec![sym("ptr->i64"), sym("abuf")], sym("rem")],
                                    vec![sym("-"), 1024, sym("rem")]
                                ]
                            ],
                            vec![sym("if"), vec![sym("=="), sym("nr"), -4], vec![sym("continue")]],
                            vec![sym("if"), vec![sym("<="), sym("nr"), 0], vec![sym("break")]],
                            vec![
                                sym("$x9"),
                                vec![sym("tot"), vec![sym("+"), sym("rem"), sym("nr")], sym("off"), 0],
                                vec![
                                    sym("while"),
                                    vec![sym("<="), vec![sym("+"), sym("off"), 16], sym("tot")],
                                    vec![
                                        sym("$x9"),
                                        vec![
                                            sym("at"),
                                            vec![sym("load"), sym("i64"), sym("abuf"), sym("off")],
                                            sym("av"),
                                            vec![sym("load"), sym("i64"), sym("abuf"), vec![sym("+"), sym("off"), 8]]
                                        ],
                                        vec![
                                            sym("$x11"),
                                            vec![sym("=="), sym("at"), 0],
                                            vec![sym("set!"), sym("done_aux"), 1],
                                            vec![sym("break")]
                                        ],
                                        vec![
                                            sym("$x11"),
                                            vec![sym("and"), vec![sym("=="), sym("at"), 26], vec![sym("!="), vec![sym("and"), sym("av"), 2], 0]],
                                            vec![sym("$x10"), sym("use_fsgs"), 1, sym("done_aux"), 1],
                                            vec![sym("break")]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), 16]]
                                ],
                                vec![
                                    sym("$x13"),
                                    sym("done_aux"),
                                    vec![
                                        sym("$x9"),
                                        vec![sym("new_rem"), vec![sym("-"), sym("tot"), sym("off")]],
                                        vec![
                                            sym("if"),
                                            vec![sym(">"), sym("off"), 0],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("j"), sym("i64"), 0]],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("<"), sym("j"), sym("new_rem")],
                                                    vec![
                                                        sym("store"),
                                                        sym("i8"),
                                                        sym("abuf"),
                                                        sym("j"),
                                                        vec![sym("load"), sym("i8"), sym("abuf"), vec![sym("+"), sym("off"), sym("j")]]
                                                    ],
                                                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                                ]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("rem"), sym("new_rem")]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("sys-void"), sym("close"), sym("afd")],
                    vec![sym("ret"), sym("use_fsgs")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_probe_pagesz",
            None,
            sym("i64"),
            vec![
                sym("impl"),
                vec![sym("apple"), vec![sym("ret"), 16384]],
                vec![sym("android"), vec![sym("tailcall"), "rt_acr_auxv_pagesz"]],
                vec![
                    sym("portable"),
                    vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 0], vec![sym("ret"), 4096]],
                    vec![sym("tailcall"), "rt_acr_auxv_pagesz"]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_auxv_pagesz",
            None,
            sym("i64"),
            vec![
                sym("impl"),
                vec![sym("apple"), vec![sym("ret"), 0]],
                vec![
                    sym("portable"),
                    vec![
                        sym("$x9"),
                        vec![
                            sym("afd"),
                            vec![
                                sym("sys"),
                                sym("openat"),
                                -100,
                                vec![sym("val->i64"), vec![sym("data"), "acr_d_auxv_path"]],
                                524288,
                                0
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("afd"), 0], vec![sym("ret"), 65536]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("ent"), sym("ptr"), vec![sym("alloca"), 16]],
                                vec![sym("$x2"), sym("got"), 0, sym("pg"), 65536]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("got"), 16],
                                vec![
                                    sym("$x9"),
                                    vec![
                                        sym("nr"),
                                        vec![
                                            sym("sys"),
                                            sym("read"),
                                            sym("afd"),
                                            vec![sym("+"), vec![sym("ptr->i64"), sym("ent")], sym("got")],
                                            vec![sym("-"), 16, sym("got")]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("=="), sym("nr"), -4], vec![sym("continue")]],
                                    vec![sym("if"), vec![sym("<="), sym("nr"), 0], vec![sym("break")]],
                                    vec![sym("$x23"), sym("got"), sym("nr")],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("got"), 16],
                                        vec![
                                            sym("$x9"),
                                            vec![sym("at"), vec![sym("load"), sym("i64"), sym("ent"), 0]],
                                            vec![
                                                sym("$x15"),
                                                vec![sym("=="), sym("at"), 6],
                                                sym("pg"),
                                                vec![sym("load"), sym("i64"), sym("ent"), 8]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("and"), vec![sym("!="), sym("at"), 0], vec![sym("!="), sym("at"), 6]],
                                                vec![sym("set!"), sym("got"), 0]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("sys-void"), sym("close"), sym("afd")],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), sym("pg"), 4096],
                                    vec![sym("=="), sym("pg"), 16384],
                                    vec![sym("=="), sym("pg"), 65536]
                                ],
                                vec![sym("ret"), sym("pg")]
                            ],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Build allocation and platform-specific worker launch, including lib teardown tracking.
// local
fn xa_acr_rt_sched_startup_workers() -> Val {
    vec![sym("let*"), vec![
        vec![
            sym("wbytes"),
            sym("i64"),
            vec![sym("and"), vec![sym("+"), vec![sym("*"), sym("nw"), 192], 4095], -4096]
        ],
        vec![sym("warr"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("wbytes"), 3, 34, -1, 0]]
    ], vec![
        sym("if"),
        vec![sym("or"), vec![sym("<="), sym("warr"), 0], vec![sym("u>"), sym("warr"), -4096]],
        vec![
            sym("progn"),
            vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
            vec![sym("ret")]
        ]
    ], vec![sym("@gsr"), "acr_workers_ptr", sym("warr")], vec![sym("let"), vec![vec![sym("i"), sym("i64"), 0]], vec![sym("while"), vec![sym("<"), sym("i"), sym("nw")], vec![
        sym("impl"),
        vec![
            sym("apple"),
            vec![
                sym("let"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("i"), 192]]],
                    vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                    vec![sym("tid_out"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tc"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("slab_en"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("etc"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 131072, 3, 34, -1, 0]]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("etc"), 0], vec![sym("u>"), sym("etc"), -4096]],
                            vec![
                                sym("progn"),
                                vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![sym("@s"), sym("tc"), 124104, sym("etc")]
                    ]
                ],
                vec![sym("@s"), sym("w"), 72, sym("i")],
                vec![sym("@s"), sym("w"), 184, sym("sim_seed")],
                vec![sym("@s"), sym("w"), 48, sym("tc")],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122880], 0, 1125899906842624],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122888], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122896], 0, sym("w")],
                vec![
                    sym("if"),
                    vec![
                        sym("<"),
                        vec![
                            sym("call"),
                            "rt_pal_thread_spawn_tc",
                            vec![sym("sym-addr"), "rt_acr_worker_entry"],
                            sym("w"),
                            sym("tc"),
                            sym("tid_out")
                        ],
                        0
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("slab_en"), 0],
                            vec![sym("sys-void"), sym("munmap"), vec![sym("@l"), sym("tc"), 124104], 131072]
                        ],
                        vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                        vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                        vec![sym("ret")]
                    ]
                ]
            ]
        ],
        vec![
            sym("android"),
            vec![
                sym("let"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("i"), 192]]],
                    vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                    vec![sym("tid_out"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tc"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("slab_en"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("etc"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 131072, 3, 34, -1, 0]]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("etc"), 0], vec![sym("u>"), sym("etc"), -4096]],
                            vec![
                                sym("progn"),
                                vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![sym("@s"), sym("tc"), 124104, sym("etc")]
                    ]
                ],
                vec![sym("@s"), sym("w"), 72, sym("i")],
                vec![sym("@s"), sym("w"), 184, sym("sim_seed")],
                vec![sym("@s"), sym("w"), 48, sym("tc")],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122880], 0, 1125899906842624],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122888], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122896], 0, sym("w")],
                vec![
                    sym("if"),
                    vec![
                        sym("<"),
                        vec![
                            sym("call"),
                            "rt_pal_thread_spawn_tc",
                            vec![sym("sym-addr"), "rt_acr_worker_entry"],
                            sym("w"),
                            sym("tc"),
                            sym("tid_out")
                        ],
                        0
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("slab_en"), 0],
                            vec![sym("sys-void"), sym("munmap"), vec![sym("@l"), sym("tc"), 124104], 131072]
                        ],
                        vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                        vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                        vec![sym("ret")]
                    ]
                ]
            ]
        ],
        vec![
            sym("portable"),
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("i"), 192]]],
                    vec![
                        sym("map_sz"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("=="), sym("slab_en"), 0], 2097152, 2228224]
                    ],
                    vec![sym("stk"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("map_sz"), 3, 34, -1, 0]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("stk"), 0], vec![sym("u>"), sym("stk"), -4096]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), vec![sym("sys"), sym("mprotect"), sym("stk"), 4096, 0], 0],
                    vec![
                        sym("progn"),
                        vec![sym("sys-void"), sym("munmap"), sym("stk"), sym("map_sz")],
                        vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("tc"),
                            sym("i64"),
                            vec![sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, vec![sym("+"), sym("stk"), 131072], 0, 0, 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("tc"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("sys-void"), sym("munmap"), sym("stk"), sym("map_sz")],
                            vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("slab_en"), 0],
                        vec![sym("@s"), sym("tc"), 124104, vec![sym("+"), sym("stk"), 2097152]]
                    ],
                    vec![sym("@s"), sym("w"), 72, sym("i")],
                    vec![sym("@s"), sym("w"), 184, sym("sim_seed")],
                    vec![sym("@s"), sym("w"), 48, sym("tc")],
                    vec![sym("@s"), vec![sym("+"), sym("tc"), 122880], 0, 1125899906842624],
                    vec![sym("@s"), vec![sym("+"), sym("tc"), 122888], 0, 0],
                    vec![sym("@s"), vec![sym("+"), sym("tc"), 122896], 0, sym("w")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("tid"),
                                sym("i64"),
                                vec![
                                    sym("call"),
                                    "rt_clone_thread",
                                    vec![sym("sym-addr"), "rt_acr_worker_entry"],
                                    sym("w"),
                                    vec![sym("+"), sym("stk"), 2097136],
                                    sym("tc")
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("tid"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                vec![sym("sys-void"), sym("munmap"), sym("stk"), sym("map_sz")],
                                vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                                vec![sym("ret")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ], vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]]], vec![
        sym("let"),
        vec![vec![sym("j"), sym("i64"), 0]],
        vec![
            sym("while"),
            vec![sym("<"), sym("j"), sym("nw")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("j"), 192]]]],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("@la"), sym("w"), 64], 0],
                    vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("w"), 64], 128, 0, 0, 0, 0]
                ]
            ],
            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
        ]
    ], vec![sym("@gsr"), "acr_inited", 1], vec![sym("call-void"), "rt_spin_unlock", sym("slk")]]
}

/// Assemble scheduler initialization, including joinable library workers.
// local
fn xa_acr_rt_sched_startup() -> Val {
    vec![vec![sym("routine"), "rt_acr_ensure_sched", None, sym("->"), None, vec![sym("if"), vec![sym("!="), vec![sym("@gla"), "acr_inited"], 0], vec![sym("ret")]], vec![sym("call-void"), "rt_w2p_enter_multicore"], vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_ok"]], vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_err"]], vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_down"]], vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_normal"]], vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_error"]], vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_noproc"]], vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_exit"]], vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_kill"]], vec![sym("call"), "rt_acr_tbl_ensure"], vec![sym("call"), "rt_acr_ensure_main"], vec![sym("let"), vec![vec![sym("slk"), sym("i64"), vec![sym("sym-addr"), "acr_sched_lock"]]], vec![sym("call-void"), "rt_spin_lock", sym("slk")], vec![sym("if"), vec![sym("!="), vec![sym("@gla"), "acr_inited"], 0], vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("slk")], vec![sym("ret")]]], vec![sym("let"), vec![vec![sym("tfd"), sym("i64"), vec![sym("sys"), sym("fcntl"), 0, 1030, 512]]], vec![sym("if"), vec![sym(">="), sym("tfd"), 0], vec![sym("sys-void"), sym("close"), sym("tfd")]]], vec![sym("let*"), vec![vec![sym("ncpu"), sym("i64"), vec![sym("call"), "rt_w2p_count_online_cpus"]], vec![sym("ncpu_al"), sym("i64"), vec![sym("call"), "rt_w2p_count_allowed_cpus"]], vec![sym("ncpu_eff"), sym("i64"), vec![sym("if"), vec![sym("<="), sym("ncpu_al"), 0], 0, vec![sym("if"), vec![sym("and"), vec![sym(">"), sym("ncpu"), 0], vec![sym("<"), sym("ncpu"), sym("ncpu_al")]], sym("ncpu"), sym("ncpu_al")]]], vec![sym("def_w"), sym("i64"), vec![sym("if"), vec![sym(">"), sym("ncpu_eff"), 0], vec![sym("if"), vec![sym(">"), sym("ncpu_eff"), 4], 4, sym("ncpu_eff")], vec![sym("if"), vec![sym("<="), sym("ncpu"), 0], 1, vec![sym("if"), vec![sym(">"), sym("ncpu"), 4], 4, sym("ncpu")]]]], vec![sym("sim_seed"), sym("i64"), vec![sym("call"), "rt_acr_parse_sim_seed"]], vec![sym("nw_env"), sym("i64"), vec![sym("call"), "rt_acr_parse_env_u64", vec![sym("val->i64"), vec![sym("data"), "acr_d_env_workers"]], 18, sym("def_w"), 1, 256]], vec![sym("nw"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("sim_seed"), 0], 1, sym("nw_env")]], vec![sym("nur_budget"), sym("i64"), vec![sym("if"), vec![sym("<"), sym("nw"), 8], 33554432, vec![sym("*"), sym("nw"), 4194304]]], vec![sym("budget"), sym("i64"), vec![sym("call"), "rt_acr_parse_env_u64", vec![sym("val->i64"), vec![sym("data"), "acr_d_env_budget"]], 17, 2000, 1, 100000000]], vec![sym("stk_kb"), sym("i64"), vec![sym("call"), "rt_acr_parse_env_u64", vec![sym("val->i64"), vec![sym("data"), "acr_d_env_stack_kb"]], 19, 256, 64, 2048]], vec![sym("mframe"), sym("i64"), vec![sym("@gla"), "acr_max_frame"]], vec![sym("guard_bytes"), sym("i64"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], vec![sym("+"), 278528, vec![sym("and"), vec![sym("+"), sym("mframe"), 16383], -16384]], vec![sym("+"), 266240, vec![sym("and"), vec![sym("+"), sym("mframe"), 4095], -4096]]]], vec![sym("stk_bytes"), sym("i64"), vec![sym("+"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], vec![sym("and"), vec![sym("+"), vec![sym("*"), sym("stk_kb"), 1024], 16383], -16384], vec![sym("and"), vec![sym("+"), vec![sym("*"), sym("stk_kb"), 1024], 4095], -4096]], sym("guard_bytes")]], vec![sym("max_live"), sym("i64"), vec![sym("call"), "rt_acr_parse_env_u64", vec![sym("val->i64"), vec![sym("data"), "acr_d_env_max_live"]], 19, 100000, 1, 1000000]], vec![sym("max_mbox"), sym("i64"), vec![sym("call"), "rt_acr_parse_env_u64", vec![sym("val->i64"), vec![sym("data"), "acr_d_env_max_mbox"]], 19, 1000000, 1, 100000000]], vec![sym("pool_cap_def"), sym("i64"), vec![sym("if"), vec![sym(">"), sym("nw"), 32], vec![sym("if"), vec![sym(">"), vec![sym("shl"), sym("nw"), 3], 1024], 1024, vec![sym("shl"), sym("nw"), 3]], 256]], vec![sym("pool_cap"), sym("i64"), vec![sym("call"), "rt_acr_parse_env_u64", vec![sym("val->i64"), vec![sym("data"), "acr_d_env_pool_cap"]], 19, sym("pool_cap_def"), 0, 1024]], vec![sym("steal_env"), sym("i64"), vec![sym("call"), "rt_acr_parse_env_u64", vec![sym("val->i64"), vec![sym("data"), "acr_d_env_work_steal"]], 21, 1, 0, 1]], vec![sym("steal_en"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("sim_seed"), 0], 0, sym("steal_env")]], vec![sym("guard_pg"), sym("i64"), vec![sym("call"), "rt_acr_parse_env_u64", vec![sym("val->i64"), vec![sym("data"), "acr_d_env_guard_pages"]], 22, 0, 0, 1]], vec![sym("slab_en"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("guard_pg"), 0], 0, vec![sym("call"), "rt_acr_parse_env_u64", vec![sym("val->i64"), vec![sym("data"), "acr_d_env_slab"]], 15, 1, 0, 1]]], vec![sym("nur_kb"), sym("i64"), vec![sym("call"), "rt_acr_parse_env_u64", vec![sym("val->i64"), vec![sym("data"), "acr_d_env_nursery_kb"]], 21, 16, 16, 256]], vec![sym("nur_bytes"), sym("i64"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], vec![sym("and"), vec![sym("+"), vec![sym("*"), sym("nur_kb"), 1024], 16383], -16384], vec![sym("and"), vec![sym("+"), vec![sym("*"), sym("nur_kb"), 1024], 4095], -4096]]], vec![sym("tc_cache_def"), sym("i64"), vec![sym("if"), vec![sym(">"), sym("nw"), 128], vec![sym("shl"), sym("nw"), 3], 1024]], vec![sym("tc_cache"), sym("i64"), vec![sym("call"), "rt_acr_parse_env_u64", vec![sym("val->i64"), vec![sym("data"), "acr_d_env_tc_cache"]], 19, sym("tc_cache_def"), 0, 1000000]], vec![sym("msg_cap_base"), sym("i64"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 1024, 4096]], vec![sym("msg_cap_s"), sym("i64"), vec![sym("if"), vec![sym(">"), sym("nw"), 8], vec![sym("*"), sym("msg_cap_base"), vec![sym("shr"), vec![sym("+"), sym("nw"), 7], 3]], sym("msg_cap_base")]], vec![sym("msg_cap_def"), sym("i64"), vec![sym("if"), vec![sym(">"), sym("msg_cap_s"), 65536], 65536, sym("msg_cap_s")]], vec![sym("msg_cap"), sym("i64"), vec![sym("call"), "rt_acr_parse_env_u64", vec![sym("val->i64"), vec![sym("data"), "acr_d_env_msg_pool_cap"]], 23, sym("msg_cap_def"), 0, 65536]], vec![sym("old_cap_def"), sym("i64"), vec![sym("if"), vec![sym(">"), sym("nw"), 8], vec![sym("if"), vec![sym(">"), vec![sym("shl"), sym("nw"), 23], 536870912], 536870912, vec![sym("shl"), sym("nw"), 23]], 67108864]], vec![sym("old_cap"), sym("i64"), vec![sym("call"), "rt_acr_parse_env_u64", vec![sym("val->i64"), vec![sym("data"), "acr_d_env_old_pool_cap"]], 23, sym("old_cap_def"), 0, 1073741824]], vec![sym("fsgs_env"), sym("i64"), vec![sym("call"), "rt_acr_parse_env_u64", vec![sym("val->i64"), vec![sym("data"), "acr_d_env_fsgsbase"]], 19, 1, 0, 1]], vec![sym("use_fsgs"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("fsgs_env"), 0], vec![sym("call"), "rt_acr_probe_fsgsbase"], 0]]], vec![sym("@gsr"), "acr_use_fsgsbase", sym("use_fsgs")], vec![sym("call"), "rt_acr_pagesz"], vec![sym("call-void"), "rt_acr_vdso_init"], vec![sym("@gsr"), "acr_sim_seed", sym("sim_seed")], vec![sym("@gs"), "acr_sim_rng", sym("sim_seed")], vec![sym("@gs"), "acr_sim_started", 0], vec![sym("if"), vec![sym("!="), sym("sim_seed"), 0], vec![sym("let"), vec![vec![sym("fail_reattach"), sym("i64"), vec![sym("call"), "rt_acr_parse_env_u64", vec![sym("val->i64"), vec![sym("data"), "acr_d_env_sim_tc_oom"]], 21, 0, 0, 1]]], vec![sym("@gs"), "acr_sim_tc_oom", sym("fail_reattach")]]], vec![sym("@gsr"), "acr_slab_enabled", sym("slab_en")], vec![sym("@gsr"), "acr_nursery_bytes", sym("nur_bytes")], vec![sym("let*"), vec![vec![sym("raw_nur"), sym("i64"), vec![sym("call"), "rt_acr_parse_env_u64", vec![sym("val->i64"), vec![sym("data"), "acr_d_env_nursery_max"]], 22, -1, 0, 262144]], vec![sym("max_nur"), sym("i64"), vec![sym("if"), vec![sym("<"), sym("raw_nur"), 0], 262144, sym("raw_nur")]], vec![sym("main_nur"), sym("i64"), vec![sym("tc-load"), sym("nursery-size")]], vec![sym("cap"), sym("i64"), vec![sym("if"), vec![sym("and"), vec![sym(">"), sym("main_nur"), 0], vec![sym("<"), sym("main_nur"), sym("max_nur")]], sym("main_nur"), sym("max_nur")]], vec![sym("aligned"), sym("i64"), vec![sym("and"), sym("cap"), -16384]]], vec![sym("@gsr"), "acr_nursery_max", vec![sym("if"), vec![sym("=="), sym("slab_en"), 0], 0, vec![sym("if"), vec![sym("<"), sym("raw_nur"), 0], vec![sym("-"), 0, sym("aligned")], sym("aligned")]]]], vec![sym("@gsr"), "acr_tc_cache", sym("tc_cache")], vec![sym("@gsr"), "acr_tc_eff_cap", sym("tc_cache")], vec![sym("@gsr"), "acr_msg_cap", vec![sym("+"), sym("msg_cap"), 1]], vec![sym("@gsr"), "acr_old_pool_cap", vec![sym("+"), sym("old_cap"), 1]], vec![sym("@gsr"), "acr_nur_pool_cap", 0], vec![sym("@gsr"), "acr_pool_cap", sym("pool_cap")], vec![sym("@gsr"), "acr_steal_enabled", sym("steal_en")], vec![sym("@gsr"), "acr_nworkers", sym("nw")], vec![sym("@gsr"), "acr_allowed_cpus", sym("ncpu_eff")], vec![sym("@gsr"), "acr_w_asleep", 0], vec![sym("@gsr"), "acr_main_spin_ns", 0], vec![sym("@gsr"), "acr_main_spin_streak", 0], vec![sym("@gsr"), "acr_nur_budget", sym("nur_budget")], vec![sym("@gsr"), "acr_slice_budget", sym("budget")], vec![sym("@gsr"), "acr_stack_bytes", sym("stk_bytes")], vec![sym("@gsr"), "acr_guard_bytes", sym("guard_bytes")], vec![sym("@gsr"), "acr_max_live", sym("max_live")], vec![sym("@gsr"), "acr_max_mbox", sym("max_mbox")], xa_acr_rt_sched_startup_workers()]]]]
}

/// Emit heap reclamation and actor exception handling.
// local
fn xa_acr_rt_sched_actor_catch() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_reclaim_heap_keep_rb",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("call-void"), "rt_w2p_pool_reset_scratch"],
            vec![sym("tc-store"), sym("is-major"), 0],
            vec![
                sym("$x13"),
                vec![sym("@l"), vec![sym("+"), sym("tc"), 69632], 0],
                vec![
                    sym("$x9"),
                    vec![
                        sym("os"),
                        vec![sym("tc-load"), sym("old-start")],
                        sym("oe"),
                        vec![sym("tc-load"), sym("old-end")],
                        sym("alt_s"),
                        vec![sym("tc-load"), sym("old-alt-start")],
                        sym("alt_e"),
                        vec![sym("tc-load"), sym("old-alt-end")],
                        sym("rb"),
                        vec![sym("tc-load"), sym("remset-buf")],
                        sym("rc"),
                        vec![sym("tc-load"), sym("remset-cap")],
                        sym("ns"),
                        vec![sym("tc-load"), sym("nursery-start")]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("os_split"), vec![sym("@l"), vec![sym("+"), sym("tc"), 184], 0]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("os_split"), 0],
                            vec![sym("@s"), vec![sym("+"), sym("tc"), 184], 0, 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("u>"), sym("oe"), sym("os")]],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("os_split"), 0],
                                vec![sym("sys-void"), sym("munmap"), sym("os"), vec![sym("-"), sym("oe"), sym("os")]],
                                vec![sym("call-void"), "rt_acr_old_free", sym("os"), vec![sym("-"), sym("oe"), sym("os")], -1]
                            ]
                        ]
                    ],
                    vec![sym("tc-store"), sym("old-start"), 0],
                    vec![sym("tc-store"), sym("old-end"), 0],
                    vec![sym("tc-store"), sym("old-bump"), 0],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("alt_s"), 0],
                            vec![sym("!="), sym("alt_s"), sym("os")],
                            vec![sym("!="), sym("alt_s"), sym("ns")],
                            vec![sym("u>"), sym("alt_e"), sym("alt_s")]
                        ],
                        vec![sym("sys-void"), sym("munmap"), sym("alt_s"), vec![sym("-"), sym("alt_e"), sym("alt_s")]]
                    ],
                    vec![sym("tc-store"), sym("old-alt-start"), 0],
                    vec![sym("tc-store"), sym("old-alt-end"), 0],
                    vec![sym("tc-store"), sym("remset-count"), 0],
                    vec![
                        sym("$x11"),
                        vec![sym("and"), vec![sym("!="), sym("rb"), 0], vec![sym("!="), sym("rc"), 512]],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("rc"), 0],
                            vec![sym("sys-void"), sym("munmap"), sym("rb"), vec![sym("shl"), sym("rc"), 3]]
                        ],
                        vec![sym("tc-store"), sym("remset-buf"), 0],
                        vec![sym("tc-store"), sym("remset-cap"), 0]
                    ],
                    vec![sym("tc-store"), sym("semi-size"), vec![sym("@gla"), "acr_nursery_bytes"]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_actor_catch",
            vec![vec![sym("msg"), sym("val")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![
                sym("$x8"),
                vec![
                    sym("tc"),
                    vec![sym("tc-load"), sym("base")],
                    sym("sv"),
                    vec![sym("@l"), vec![sym("+"), sym("tc"), 122920], 0]
                ],
                vec![
                    sym("@s"),
                    vec![sym("+"), sym("tc"), 122904],
                    0,
                    vec![sym("+"), vec![sym("@l"), vec![sym("+"), sym("tc"), 122904], 0], 1]
                ],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 63392], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 504], 0, 0],
                vec![
                    sym("$x12"),
                    vec![sym("@l"), vec![sym("+"), sym("tc"), 69632], 0],
                    vec![sym("progn"), vec![sym("sys-void"), sym("exit_group"), 125], vec![sym("ret")]]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("=="), sym("sv"), 0],
                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "acr_d_err_pfx"]],
                    vec![sym("call-void"), "rt_write_cstr", 2, sym("msg")],
                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "acr_d_nl"]],
                    vec![sym("sys-void"), sym("exit_group"), 1],
                    vec![sym("ret")]
                ],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 344], 0, vec![sym("@l"), sym("sv"), 0]],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 352], 0, vec![sym("@l"), sym("sv"), 8]],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 360], 0, vec![sym("@l"), sym("sv"), 16]],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 376], 0, vec![sym("@l"), sym("sv"), 24]],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 384], 0, vec![sym("@l"), sym("sv"), 32]],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 392], 0, vec![sym("@l"), sym("sv"), 40]],
                vec![sym("call-void"), "rt_sb_unlock_locks", sym("msg")],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("$x9"),
                        vec![sym("node"), vec![sym("@l"), vec![sym("+"), sym("tc"), 400], 0]],
                        vec![sym("if"), vec![sym("=="), sym("node"), 0], vec![sym("break")]],
                        vec![
                            sym("@s"),
                            vec![sym("+"), sym("tc"), 400],
                            0,
                            vec![sym("@l"), vec![sym("+"), sym("node"), 33554424], 0]
                        ],
                        vec![sym("sys-void"), sym("munmap"), sym("node"), 33554432]
                    ]
                ],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 280], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 288], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 296], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 304], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 480], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 488], 0, 0],
                vec![
                    sym("let"),
                    vec![vec![sym("sblim"), sym("i64"), vec![sym("tc-load"), sym("sb-stack-limit")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("sblim"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("tc-store"), sym("sb-stack-limit"), 0],
                            vec![sym("sys-void"), sym("munmap"), vec![sym("-"), sym("sblim"), 131072], 16777216]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_reclaim_heap_keep_rb", sym("tc")],
                vec![sym("hp-set"), vec![sym("tc-load"), sym("nursery-start")]],
                vec![sym("hl-set"), vec![sym("tc-load"), sym("nursery-end")]],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122904], 0, 0],
                vec![sym("call-void"), "rt_acr_actor_finish", 1],
                vec![sym("ret")]
            ]
        ]
    ]
}

/// Emit green-actor entry and apply-list dispatch.
// local
fn xa_acr_rt_sched_actor_start() -> Val {
    vec![vec![sym("routine"), "rt_acr_apply_list_entry", None, sym("->"), vec![sym("val")], vec![
        sym("let*"),
        vec![
            vec![
                sym("$x2"),
                sym("tc0"),
                vec![sym("tc-load"), sym("base")],
                sym("act"),
                vec![sym("@l"), vec![sym("+"), sym("tc0"), 122888], 0]
            ],
            vec![sym("sv"), sym("ptr"), vec![sym("alloca"), 48]],
            vec![
                sym("$x2"),
                sym("ab"),
                vec![sym("ptr->i64"), vec![sym("alloca"), 16]],
                sym("sw0"),
                vec![sym("@l"), sym("act"), 224],
                sym("sw1"),
                vec![sym("@l"), sym("act"), 232]
            ]
        ],
        vec![sym("@s"), sym("act"), 232, 0],
        vec![sym("@sr"), sym("act"), 224, 0],
        vec![
            sym("$x3"),
            sym("sv"),
            0,
            vec![sym("@l"), vec![sym("+"), sym("tc0"), 344], 0],
            8,
            vec![sym("@l"), vec![sym("+"), sym("tc0"), 352], 0],
            16,
            vec![sym("@l"), vec![sym("+"), sym("tc0"), 360], 0],
            24,
            vec![sym("@l"), vec![sym("+"), sym("tc0"), 376], 0],
            32,
            vec![sym("@l"), vec![sym("+"), sym("tc0"), 384], 0],
            40,
            vec![sym("@l"), vec![sym("+"), sym("tc0"), 392], 0]
        ],
        vec![sym("@s"), vec![sym("+"), sym("tc0"), 122920], 0, vec![sym("ptr->i64"), sym("sv")]],
        vec![
            sym("if"),
            vec![sym("=="), vec![sym("@la"), sym("act"), 192], 2],
            vec![
                sym("$x9"),
                vec![sym("kmsg"), vec![sym("@l"), sym("act"), 112]],
                vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("act")], 104, vec![None]],
                vec![sym("@sr"), sym("act"), 112, 0],
                vec![sym("call-void"), "rt_acr_sarg_free", sym("kmsg")],
                vec![sym("call-void"), "rt_acr_actor_finish", 1]
            ]
        ],
        vec![sym("@s"), vec![sym("+"), sym("tc0"), 63392], 0, vec![sym("sym-addr"), "rt_acr_actor_catch"]],
        vec![sym("tc-store"), sym("sandbox"), 0],
        vec![
            sym("let*"),
            vec![
                vec![sym("fn"), sym("val"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("act")], 104]],
                vec![sym("amsg"), sym("i64"), vec![sym("@l"), sym("act"), 112]]
            ],
            vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("act")], 104, vec![None]],
            vec![
                sym("let"),
                vec![vec![sym("args"), sym("val"), vec![None]]],
                vec![
                    sym("$x12"),
                    sym("amsg"),
                    vec![
                        sym("if"),
                        vec![sym("u<="), sym("amsg"), 15],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("$x2"),
                                    sym("w0"),
                                    sym("sw0"),
                                    sym("w1"),
                                    sym("sw1"),
                                    sym("argc"),
                                    vec![sym("and"), sym("amsg"), 3]
                                ],
                                vec![sym("v0"), sym("val"), vec![None]]
                            ],
                            vec![sym("@sr"), sym("act"), 112, 0],
                            vec![
                                sym("$x12"),
                                vec![sym("and"), sym("amsg"), 4],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("p0"), sym("i64"), vec![sym("call"), "rt_alloc", 16]]],
                                    vec![
                                        sym("$x13"),
                                        sym("p0"),
                                        vec![sym("call-void"), "rt_gc_oom"],
                                        vec![
                                            sym("progn"),
                                            vec![sym("@s"), sym("p0"), 0, 4168],
                                            vec![sym("@s"), sym("p0"), 8, sym("w0")],
                                            vec![sym("set!"), sym("v0"), vec![sym("i64->val"), vec![sym("or"), sym("p0"), 5]]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("v0"),
                                    vec![sym("if"), vec![sym("=="), sym("w0"), 6], vec![sym("true")], vec![sym("i64->val"), sym("w0")]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("v1"), sym("val"), vec![None]],
                                    vec![sym("n"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("argc"), 1], 1, 2]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("n"), 2],
                                    vec![
                                        sym("$x12"),
                                        vec![sym("and"), sym("amsg"), 8],
                                        vec![
                                            sym("$x9"),
                                            vec![sym("p1"), vec![sym("call"), "rt_alloc", 16]],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("p1"), 0],
                                                vec![sym("call-void"), "rt_gc_oom"],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("@s"), sym("p1"), 0, 4168],
                                                    vec![sym("@s"), sym("p1"), 8, sym("w1")],
                                                    vec![sym("set!"), sym("v1"), vec![sym("i64->val"), vec![sym("or"), sym("p1"), 5]]]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("set!"),
                                            sym("v1"),
                                            vec![sym("if"), vec![sym("=="), sym("w1"), 6], vec![sym("true")], vec![sym("i64->val"), sym("w1")]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("$x11"),
                                    vec![
                                        sym("and"),
                                        vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("fn")], 7], 4],
                                        vec![sym("=="), vec![sym("@l"), vec![sym("-"), vec![sym("val->i64"), sym("fn")], 4], 16], sym("n")]
                                    ],
                                    vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("ab")], 0, sym("v0")],
                                    vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("ab")], 8, sym("v1")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("_r"), sym("val"), vec![sym("call-rt"), "rt_call_clo", sym("fn"), sym("n"), sym("ab")]]],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("n"), 1],
                                    vec![sym("set!"), sym("args"), vec![sym("call"), "rt_b_cons", sym("v0"), vec![None]]],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("tail1"), sym("val"), vec![sym("call"), "rt_b_cons", sym("v1"), vec![None]]]],
                                        vec![sym("set!"), sym("args"), vec![sym("call"), "rt_b_cons", sym("v0"), sym("tail1")]]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let-mv"),
                            vec![vec![sym("dec"), sym("val")], vec![sym("ok"), sym("i64")]],
                            vec![sym("call"), "rt_wire_decode", sym("amsg")],
                            vec![sym("@sr"), sym("act"), 112, 0],
                            vec![sym("call-void"), "rt_acr_sarg_free", sym("amsg")],
                            vec![sym("if"), vec![sym("!="), sym("ok"), 0], vec![sym("set!"), sym("args"), sym("dec")]]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("_ign"), sym("val"), vec![sym("call-rt"), "rt_apply_list", sym("fn"), sym("args")]]],
                    vec![sym("ret"), vec![None]]
                ]
            ]
        ]
    ]], vec![
        sym("routine"),
        "rt_acr_actor_entry",
        None,
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard"), sym("noreturn")],
        vec![sym("call-void"), "rt_acr_finish_handoff"],
        vec![
            sym("let"),
            vec![vec![sym("_res"), sym("val"), vec![sym("call"), "rt_acr_apply_list_entry"]]],
            vec![sym("call-void"), "rt_acr_actor_finish", 0],
            vec![sym("ret")]
        ]
    ]]
}

/// Emit actor termination and deferred preemption.
// local
fn xa_acr_rt_sched_actor_exit() -> Val {
    vec![vec![sym("routine"), "rt_acr_actor_finish", vec![vec![sym("err_in"), sym("i64")]], sym("->"), None, vec![sym("attrs"), sym("noguard"), sym("noreturn")], vec![sym("$x8"), vec![
        sym("tc1"),
        vec![sym("tc-load"), sym("base")],
        sym("act"),
        vec![sym("@l"), vec![sym("+"), sym("tc1"), 122888], 0]
    ], vec![
        sym("$x9"),
        vec![
            sym("is_err"),
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("=="), sym("err_in"), 0],
                    vec![sym("!="), vec![sym("@la"), sym("act"), 192], 2]
                ],
                0,
                1
            ],
            sym("pbatch"),
            vec![sym("@l"), sym("act"), 232]
        ],
        vec![
            sym("$x12"),
            sym("pbatch"),
            vec![
                sym("progn"),
                vec![sym("@sr"), sym("act"), 224, 0],
                vec![sym("@s"), sym("act"), 232, 0],
                vec![
                    sym("$x12"),
                    vec![sym("and"), sym("pbatch"), 1],
                    vec![sym("call-void"), "rt_acr_mlane_free_list", vec![sym("-"), sym("pbatch"), 1]],
                    vec![sym("call-void"), "rt_acr_msg_free", sym("pbatch")]
                ]
            ]
        ],
        vec![
            sym("$x12"),
            vec![sym("@l"), vec![sym("+"), sym("tc1"), 63392], 0],
            vec![sym("@s"), vec![sym("+"), sym("tc1"), 63392], 0, 0]
        ],
        vec![sym("@s"), vec![sym("+"), sym("tc1"), 122920], 0, 0],
        vec![sym("@s"), vec![sym("+"), sym("tc1"), 122904], 0, 1],
        vec![
            sym("while"),
            vec![sym("=="), 1, 1],
            vec![
                sym("$x9"),
                vec![sym("node"), vec![sym("@l"), vec![sym("+"), sym("tc1"), 400], 0]],
                vec![sym("if"), vec![sym("=="), sym("node"), 0], vec![sym("break")]],
                vec![
                    sym("@s"),
                    vec![sym("+"), sym("tc1"), 400],
                    0,
                    vec![sym("@l"), vec![sym("+"), sym("node"), 33554424], 0]
                ],
                vec![sym("sys-void"), sym("munmap"), sym("node"), 33554432]
            ]
        ],
        vec![
            sym("let"),
            vec![vec![sym("sblim"), sym("i64"), vec![sym("tc-load"), sym("sb-stack-limit")]]],
            vec![
                sym("if"),
                vec![sym("!="), sym("sblim"), 0],
                vec![
                    sym("progn"),
                    vec![sym("tc-store"), sym("sb-stack-limit"), 0],
                    vec![sym("sys-void"), sym("munmap"), vec![sym("-"), sym("sblim"), 131072], 16777216]
                ]
            ]
        ],
        vec![
            sym("$x12"),
            vec![sym("@l"), vec![sym("+"), sym("tc1"), 69648], 0],
            vec![sym("call-void"), "rt_w2p_sbin_release_all", 1],
            vec![
                sym("progn"),
                vec![
                    sym("$x12"),
                    vec![sym("@l"), vec![sym("+"), sym("tc1"), 69704], 0],
                    vec![sym("@s"), vec![sym("+"), sym("tc1"), 69704], 0, 0]
                ],
                vec![
                    sym("$x12"),
                    vec![sym("@l"), vec![sym("+"), sym("tc1"), 69712], 0],
                    vec![sym("@s"), vec![sym("+"), sym("tc1"), 69712], 0, 0]
                ]
            ]
        ],
        vec![
            sym("$x12"),
            vec![sym("@l"), vec![sym("+"), sym("tc1"), 69720], 0],
            vec![
                sym("progn"),
                vec![sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc1"), 0],
                vec![sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc1")],
                vec![sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc1")]
            ]
        ],
        vec![
            sym("$x9"),
            vec![
                sym("ns"),
                vec![sym("tc-load"), sym("nursery-start")],
                sym("nsz"),
                vec![sym("tc-load"), sym("nursery-size")],
                sym("os"),
                vec![sym("tc-load"), sym("old-start")],
                sym("oe"),
                vec![sym("tc-load"), sym("old-end")],
                sym("ob"),
                vec![sym("tc-load"), sym("old-bump")],
                sym("alt_s"),
                vec![sym("tc-load"), sym("old-alt-start")],
                sym("alt_e"),
                vec![sym("tc-load"), sym("old-alt-end")],
                sym("rb"),
                vec![sym("tc-load"), sym("remset-buf")],
                sym("rc"),
                vec![sym("tc-load"), sym("remset-cap")]
            ],
            vec![sym("hp-set"), 0],
            vec![sym("hl-set"), 0],
            vec![sym("tc-store"), sym("nursery-start"), 0],
            vec![sym("tc-store"), sym("nursery-end"), 0],
            vec![sym("tc-store"), sym("nursery-size"), 0],
            vec![sym("tc-store"), sym("old-start"), 0],
            vec![sym("tc-store"), sym("old-end"), 0],
            vec![sym("tc-store"), sym("old-bump"), 0],
            vec![sym("tc-store"), sym("old-alt-start"), 0],
            vec![sym("tc-store"), sym("old-alt-end"), 0],
            vec![sym("tc-store"), sym("remset-buf"), 0],
            vec![sym("tc-store"), sym("remset-count"), 0],
            vec![sym("tc-store"), sym("remset-cap"), 0],
            vec![
                sym("$x8"),
                vec![
                    sym("base_nsz"),
                    vec![sym("@gla"), "acr_nursery_bytes"],
                    sym("stk1"),
                    vec![sym("@l"), sym("act"), 40],
                    sym("ssz1"),
                    vec![sym("@l"), sym("act"), 48],
                    sym("slab1"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("stk1"), 0],
                            vec![sym("!="), vec![sym("@gla"), "acr_slab_enabled"], 0]
                        ],
                        1,
                        0
                    ],
                    sym("cns"),
                    vec![
                        sym("$x12"),
                        sym("slab1"),
                        vec![sym("$x40"), sym("stk1"), sym("ssz1"), 3456],
                        vec![sym("+"), sym("tc1"), 123008]
                    ],
                    sym("keep_ns"),
                    vec![sym("if"), vec![sym("=="), sym("ns"), sym("cns")], 1, 0],
                    sym("keep_rb"),
                    vec![sym("if"), vec![sym("=="), sym("rb"), vec![sym("+"), sym("cns"), sym("base_nsz")]], 1, 0]
                ],
                vec![
                    sym("$x12"),
                    sym("keep_ns"),
                    vec![sym("@s"), vec![sym("+"), sym("tc1"), 122968], 0, sym("ns")],
                    vec![
                        sym("progn"),
                        vec![sym("@s"), vec![sym("+"), sym("tc1"), 122968], 0, 0],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("ns"), 0], vec![sym(">"), sym("nsz"), 0]],
                            vec![
                                sym("$x12"),
                                sym("slab1"),
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_acr_nur_free", sym("ns"), sym("nsz")],
                                    vec![
                                        sym("xadd"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nur_grown"]],
                                        0,
                                        vec![sym("-"), 0, sym("nsz")]
                                    ]
                                ],
                                vec![sym("sys-void"), sym("munmap"), sym("ns"), sym("nsz")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("$x12"),
                    sym("keep_rb"),
                    vec![sym("@s"), vec![sym("+"), sym("tc1"), 122976], 0, sym("rb")],
                    vec![
                        sym("progn"),
                        vec![sym("@s"), vec![sym("+"), sym("tc1"), 122976], 0, 0],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("rb"), 0], vec![sym(">"), sym("rc"), 0]],
                            vec![sym("sys-void"), sym("munmap"), sym("rb"), vec![sym("shl"), sym("rc"), 3]]
                        ]
                    ]
                ]
            ],
            vec![
                sym("$x9"),
                vec![sym("os_split"), vec![sym("@l"), vec![sym("+"), sym("tc1"), 184], 0]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("os_split"), 0],
                    vec![sym("@s"), vec![sym("+"), sym("tc1"), 184], 0, 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("u>"), sym("oe"), sym("os")]],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("os_split"), 0],
                        vec![sym("sys-void"), sym("munmap"), sym("os"), vec![sym("-"), sym("oe"), sym("os")]],
                        vec![
                            sym("call-void"),
                            "rt_acr_old_free",
                            sym("os"),
                            vec![sym("-"), sym("oe"), sym("os")],
                            vec![
                                sym("if"),
                                vec![sym("u>="), sym("ob"), sym("os")],
                                vec![sym("-"), sym("ob"), sym("os")],
                                vec![sym("-"), sym("oe"), sym("os")]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("!="), sym("alt_s"), 0],
                    vec![sym("!="), sym("alt_s"), sym("os")],
                    vec![sym("!="), sym("alt_s"), sym("ns")],
                    vec![sym("u>"), sym("alt_e"), sym("alt_s")]
                ],
                vec![sym("sys-void"), sym("munmap"), sym("alt_s"), vec![sym("-"), sym("alt_e"), sym("alt_s")]]
            ]
        ],
        vec![
            sym("$x15"),
            vec![
                sym("and"),
                vec![sym("=="), sym("is_err"), 0],
                vec![sym("=="), vec![sym("@la"), sym("act"), 192], 2]
            ],
            sym("is_err"),
            1
        ],
        vec![
            sym("@s"),
            vec![sym("+"), sym("tc1"), 122928],
            0,
            vec![sym("if"), vec![sym("=="), sym("is_err"), 0], 3, 4]
        ],
        vec![
            sym("$x8"),
            vec![
                sym("w1"),
                vec![sym("@l"), vec![sym("+"), sym("tc1"), 122896], 0],
                sym("sched_rsp"),
                vec![sym("@l"), sym("w1"), 40],
                sym("sched_tc"),
                vec![sym("@l"), sym("w1"), 48]
            ],
            vec![
                sym("call-void"),
                "rt_acr_ctx_switch",
                vec![sym("+"), sym("act"), 24],
                sym("sched_rsp"),
                sym("sched_tc")
            ]
        ],
        vec![sym("sys-void"), sym("exit_group"), 124],
        vec![sym("ret")]
    ]]], vec![
        sym("routine"),
        "rt_acr_poll_slow",
        None,
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("$x8"),
            vec![
                sym("tc"),
                vec![sym("tc-load"), sym("base")],
                sym("act"),
                vec![sym("@l"), vec![sym("+"), sym("tc"), 122888], 0]
            ],
            vec![
                sym("$x11"),
                vec![sym("=="), sym("act"), 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122880], 0, 1125899906842624],
                vec![sym("ret")]
            ],
            vec![
                sym("$x11"),
                vec![sym(">"), vec![sym("@l"), vec![sym("+"), sym("tc"), 122904], 0], 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122912], 0, 1],
                vec![sym("ret")]
            ],
            vec![
                sym("$x11"),
                vec![sym("=="), vec![sym("@la"), sym("act"), 192], 2],
                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_killed"]],
                vec![sym("ret")]
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("w"),
                    vec![sym("@l"), vec![sym("+"), sym("tc"), 122896], 0],
                    sym("sched_rsp"),
                    vec![sym("@l"), sym("w"), 40],
                    sym("sched_tc"),
                    vec![sym("@l"), sym("w"), 48]
                ],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122912], 0, 0],
                vec![sym("@s"), vec![sym("+"), sym("tc"), 122928], 0, 1],
                vec![
                    sym("call-void"),
                    "rt_acr_ctx_switch",
                    vec![sym("+"), sym("act"), 24],
                    sym("sched_rsp"),
                    sym("sched_tc")
                ],
                vec![sym("call-void"), "rt_acr_finish_handoff"],
                vec![sym("ret")]
            ]
        ]
    ]]
}

/// Emit Linux ELF64 vDSO auxv reader and symbol resolver.
// local
fn xa_acr_rt_sched_vdso_elf() -> Val {
    vec![vec![
        sym("routine"),
        "rt_acr_auxv_ehdr",
        None,
        sym("i64"),
        vec![
            sym("impl"),
            vec![sym("apple"), vec![sym("ret"), 0]],
            vec![sym("android"), vec![sym("ret"), 0]],
            vec![
                sym("portable"),
                vec![
                    sym("$x9"),
                    vec![
                        sym("afd"),
                        vec![
                            sym("sys"),
                            sym("openat"),
                            -100,
                            vec![sym("val->i64"), vec![sym("data"), "acr_d_auxv_path"]],
                            524288,
                            0
                        ]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("afd"), 0], vec![sym("ret"), 0]],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("ent"), sym("ptr"), vec![sym("alloca"), 16]],
                            vec![sym("$x2"), sym("got"), 0, sym("ehdr"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("got"), 16],
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("nr"),
                                    vec![
                                        sym("sys"),
                                        sym("read"),
                                        sym("afd"),
                                        vec![sym("+"), vec![sym("ptr->i64"), sym("ent")], sym("got")],
                                        vec![sym("-"), 16, sym("got")]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("nr"), -4], vec![sym("continue")]],
                                vec![sym("if"), vec![sym("<="), sym("nr"), 0], vec![sym("break")]],
                                vec![sym("$x23"), sym("got"), sym("nr")],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("got"), 16],
                                    vec![
                                        sym("$x9"),
                                        vec![sym("at"), vec![sym("load"), sym("i64"), sym("ent"), 0]],
                                        vec![
                                            sym("$x15"),
                                            vec![sym("=="), sym("at"), 33],
                                            sym("ehdr"),
                                            vec![sym("load"), sym("i64"), sym("ent"), 8]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym("!="), sym("at"), 0], vec![sym("!="), sym("at"), 33]],
                                            vec![sym("set!"), sym("got"), 0]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("sys-void"), sym("close"), sym("afd")],
                        vec![sym("ret"), sym("ehdr")]
                    ]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_acr_vdso_cstr_eq",
        vec![vec![sym("$x7"), sym("a"), sym("b")]],
        sym("i64"),
        vec![
            sym("let"),
            vec![vec![sym("i"), sym("i64"), 0]],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), 64],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("ca"),
                            sym("i64"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("a")], sym("i")]
                            ]
                        ],
                        vec![
                            sym("cb"),
                            sym("i64"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("b")], sym("i")]
                            ]
                        ]
                    ],
                    vec![sym("if"), vec![sym("!="), sym("ca"), sym("cb")], vec![sym("ret"), 0]],
                    vec![sym("if"), vec![sym("=="), sym("ca"), 0], vec![sym("ret"), 1]],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ]
            ],
            vec![sym("ret"), 0]
        ]
    ], vec![
        sym("routine"),
        "rt_acr_vdso_gnu_nsyms",
        vec![vec![sym("gh"), sym("i64")]],
        sym("i64"),
        vec![
            sym("let*"),
            vec![
                vec![sym("gp"), sym("ptr"), vec![sym("i64->ptr"), sym("gh")]],
                vec![
                    sym("$x2"),
                    sym("nb"),
                    vec![sym("and"), vec![sym("$x29"), sym("gp"), 0], 4294967295],
                    sym("symoff"),
                    vec![sym("and"), vec![sym("$x29"), sym("gp"), 4], 4294967295],
                    sym("bsz"),
                    vec![sym("and"), vec![sym("$x29"), sym("gp"), 8], 4294967295]
                ]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("=="), sym("nb"), 0],
                    vec![sym(">"), sym("nb"), 4096],
                    vec![sym(">"), sym("bsz"), 4096]
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("buckets"),
                    vec![sym("$x40"), sym("gh"), 16, vec![sym("shl"), sym("bsz"), 3]],
                    sym("max_s"),
                    0,
                    sym("i"),
                    0
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("nb")],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("b"),
                            vec![
                                sym("and"),
                                vec![sym("$x29"), vec![sym("i64->ptr"), sym("buckets")], vec![sym("shl"), sym("i"), 2]],
                                4294967295
                            ]
                        ],
                        vec![sym("$x15"), vec![sym(">"), sym("b"), sym("max_s")], sym("max_s"), sym("b")]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("$x14"), vec![sym("<"), sym("max_s"), sym("symoff")], sym("symoff")],
                vec![
                    sym("$x9"),
                    vec![
                        sym("chains"),
                        vec![sym("+"), sym("buckets"), vec![sym("shl"), sym("nb"), 2]],
                        sym("cur"),
                        sym("max_s"),
                        sym("guard"),
                        0
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("guard"), 1024],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("cv"),
                                vec![
                                    sym("and"),
                                    vec![
                                        sym("$x29"),
                                        vec![sym("i64->ptr"), sym("chains")],
                                        vec![sym("shl"), vec![sym("-"), sym("cur"), sym("symoff")], 2]
                                    ],
                                    4294967295
                                ]
                            ],
                            vec![sym("$x12"), vec![sym("and"), sym("cv"), 1], vec![sym("ret"), vec![sym("+"), sym("cur"), 1]]],
                            vec![sym("set!"), sym("cur"), vec![sym("+"), sym("cur"), 1]],
                            vec![sym("$x23"), sym("guard"), 1]
                        ]
                    ],
                    vec![sym("ret"), 0]
                ]
            ]
        ]
    ], vec![sym("routine"), "rt_acr_vdso_lookup", vec![vec![sym("$x7"), sym("base"), sym("target")]], sym("i64"), vec![sym("if"), vec![sym("=="), sym("base"), 0], vec![sym("ret"), 0]], vec![
        sym("let"),
        vec![vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("base")]]],
        vec![
            sym("if"),
            vec![
                sym("!="),
                vec![
                    sym("and"),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("bp"), 0]],
                    4294967295
                ],
                1179403647
            ],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("$x14"),
            vec![
                sym("or"),
                vec![sym("!="), vec![sym("$x5"), sym("bp"), 4], 2],
                vec![sym("!="), vec![sym("$x5"), sym("bp"), 5], 1]
            ],
            0
        ],
        vec![
            sym("$x9"),
            vec![
                sym("phoff"),
                vec![sym("load"), sym("i64"), sym("bp"), 32],
                sym("phent"),
                vec![sym("and"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("bp"), 54]], 65535],
                sym("phnum"),
                vec![sym("and"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("bp"), 56]], 65535]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("=="), sym("phoff"), 0],
                    vec![sym("<"), sym("phent"), 56],
                    vec![sym("=="), sym("phnum"), 0],
                    vec![sym(">"), sym("phnum"), 64]
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("$x9"),
                vec![sym("load_bias"), 0, sym("has_load"), 0, sym("dyn_va"), 0, sym("has_dyn"), 0, sym("i"), 0],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("phnum")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("ph"),
                                sym("ptr"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![sym("$x40"), sym("base"), sym("phoff"), vec![sym("*"), sym("i"), sym("phent")]]
                                ]
                            ],
                            vec![
                                sym("$x2"),
                                sym("pt"),
                                vec![sym("and"), vec![sym("$x29"), sym("ph"), 0], 4294967295],
                                sym("po"),
                                vec![sym("load"), sym("i64"), sym("ph"), 8],
                                sym("pva"),
                                vec![sym("load"), sym("i64"), sym("ph"), 16]
                            ]
                        ],
                        vec![
                            sym("$x11"),
                            vec![sym("and"), vec![sym("=="), sym("pt"), 1], vec![sym("=="), sym("has_load"), 0]],
                            vec![
                                sym("$x10"),
                                sym("load_bias"),
                                vec![sym("-"), vec![sym("+"), sym("base"), sym("po")], sym("pva")],
                                sym("has_load"),
                                1
                            ]
                        ],
                        vec![
                            sym("$x11"),
                            vec![sym("=="), sym("pt"), 2],
                            vec![sym("$x10"), sym("dyn_va"), sym("pva"), sym("has_dyn"), 1]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("has_load"), 0], vec![sym("=="), sym("has_dyn"), 0]],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("dyn"),
                        vec![sym("+"), sym("load_bias"), sym("dyn_va")],
                        sym("strtab"),
                        0,
                        sym("symtab"),
                        0,
                        sym("sysv_h"),
                        0,
                        sym("gnu_h"),
                        0,
                        sym("di"),
                        0
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("di"), 256],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("tag"),
                                vec![sym("@l"), vec![sym("+"), sym("dyn"), vec![sym("shl"), sym("di"), 4]], 0],
                                sym("dv"),
                                vec![sym("@l"), vec![sym("+"), sym("dyn"), vec![sym("shl"), sym("di"), 4]], 8]
                            ],
                            vec![sym("if"), vec![sym("=="), sym("tag"), 0], vec![sym("break")]],
                            vec![
                                sym("$x15"),
                                vec![sym("=="), sym("tag"), 5],
                                sym("strtab"),
                                vec![sym("+"), sym("load_bias"), sym("dv")]
                            ],
                            vec![
                                sym("$x15"),
                                vec![sym("=="), sym("tag"), 6],
                                sym("symtab"),
                                vec![sym("+"), sym("load_bias"), sym("dv")]
                            ],
                            vec![
                                sym("$x15"),
                                vec![sym("=="), sym("tag"), 4],
                                sym("sysv_h"),
                                vec![sym("+"), sym("load_bias"), sym("dv")]
                            ],
                            vec![
                                sym("$x15"),
                                vec![sym("=="), sym("tag"), 1879047925],
                                sym("gnu_h"),
                                vec![sym("+"), sym("load_bias"), sym("dv")]
                            ]
                        ],
                        vec![sym("set!"), sym("di"), vec![sym("+"), sym("di"), 1]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("strtab"), 0], vec![sym("=="), sym("symtab"), 0]],
                        vec![sym("ret"), 0]
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("nsyms"),
                            vec![
                                sym("$x12"),
                                sym("sysv_h"),
                                vec![sym("and"), vec![sym("$x29"), vec![sym("i64->ptr"), sym("sysv_h")], 4], 4294967295],
                                vec![sym("$x12"), sym("gnu_h"), vec![sym("call"), "rt_acr_vdso_gnu_nsyms", sym("gnu_h")], 0]
                            ],
                            sym("si"),
                            1
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("nsyms"), 1], vec![sym(">"), sym("nsyms"), 1024]],
                            vec![sym("ret"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("si"), sym("nsyms")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("sp"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("symtab"), vec![sym("*"), sym("si"), 24]]]
                                    ],
                                    vec![
                                        sym("$x2"),
                                        sym("sname"),
                                        vec![sym("and"), vec![sym("$x29"), sym("sp"), 0], 4294967295],
                                        sym("sinfo"),
                                        vec![sym("$x5"), sym("sp"), 4],
                                        sym("shndx"),
                                        vec![sym("and"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("sp"), 6]], 65535],
                                        sym("sval"),
                                        vec![sym("load"), sym("i64"), sym("sp"), 8],
                                        sym("stype"),
                                        vec![sym("and"), sym("sinfo"), 15]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("shndx"), 0],
                                        vec![sym("!="), sym("sval"), 0],
                                        vec![sym("or"), vec![sym("=="), sym("stype"), 2], vec![sym("=="), sym("stype"), 0]]
                                    ],
                                    vec![
                                        sym("$x12"),
                                        vec![sym("call"), "rt_acr_vdso_cstr_eq", vec![sym("+"), sym("strtab"), sym("sname")], sym("target")],
                                        vec![sym("ret"), vec![sym("+"), sym("load_bias"), sym("sval")]]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("si"), vec![sym("+"), sym("si"), 1]]
                        ],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ]
    ]]]
}

/// Emit Linux vDSO clock_gettime initialization and fast monotonic nanosecond reader.
// local
fn xa_acr_rt_sched_vdso_clock() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_vdso_init",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![sym("apple"), vec![sym("ret")]],
                vec![sym("android"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("$x12"),
                        vec![
                            sym("call"),
                            "rt_acr_parse_env_u64",
                            vec![sym("val->i64"), vec![sym("data"), "acr_d_env_no_vdso"]],
                            18,
                            0,
                            0,
                            1
                        ],
                        vec![sym("ret")]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("ehdr"), vec![sym("call"), "rt_acr_auxv_ehdr"]],
                        vec![sym("$x13"), sym("ehdr"), vec![sym("ret")]],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("tname"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("arch-id")], 1],
                                    vec![sym("val->i64"), vec![sym("data"), "acr_d_vdso_sym_a64"]],
                                    vec![sym("val->i64"), vec![sym("data"), "acr_d_vdso_sym_x64"]]
                                ],
                                sym("fn"),
                                vec![sym("call"), "rt_acr_vdso_lookup", sym("ehdr"), sym("tname")]
                            ],
                            vec![
                                sym("$x12"),
                                sym("fn"),
                                vec![
                                    sym("$x9"),
                                    vec![sym("clo"), vec![sym("sym-addr"), "acr_vdso_clock_clo"]],
                                    vec![sym("@s"), sym("clo"), 0, 8224],
                                    vec![sym("@s"), sym("clo"), 16, 2],
                                    vec![sym("@s"), sym("clo"), 24, 0],
                                    vec![sym("@sr"), sym("clo"), 8, sym("fn")],
                                    vec![sym("@gsr"), "acr_vdso_clock_fn", sym("fn")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_now_ns",
            None,
            sym("i64"),
            vec![
                sym("impl"),
                vec![sym("apple"), vec![sym("tailcall"), "rt_w1s_now_ns"]],
                vec![sym("android"), vec![sym("tailcall"), "rt_w1s_now_ns"]],
                vec![
                    sym("portable"),
                    vec![
                        sym("$x9"),
                        vec![sym("fn"), vec![sym("@gla"), "acr_vdso_clock_fn"]],
                        vec![
                            sym("$x12"),
                            sym("fn"),
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("ts_i"),
                                    vec![sym("ptr->i64"), vec![sym("alloca"), 16]],
                                    sym("rc"),
                                    vec![
                                        sym("val->i64"),
                                        vec![
                                            sym("call-clo"),
                                            vec![sym("i64->val"), vec![sym("or"), vec![sym("sym-addr"), "acr_vdso_clock_clo"], 4]],
                                            vec![sym("i64->val"), 1],
                                            vec![sym("i64->val"), sym("ts_i")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("$x13"),
                                    vec![sym("and"), sym("rc"), 4294967295],
                                    vec![
                                        sym("ret"),
                                        vec![sym("$x22"), vec![sym("@l"), sym("ts_i"), 0], 1000000000, vec![sym("@l"), sym("ts_i"), 8]]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("tailcall"), "rt_w1s_now_ns"]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_sys_time_ns",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 1],
            vec![
                sym("let"),
                vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_acr_now_ns"]]],
                vec![sym("if"), vec![sym("<"), sym("now"), 0], vec![sym("ret"), vec![sym("fix-word"), 0]]],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("sar"), vec![sym("shl"), sym("now"), 3], 3], sym("now")],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("now"), 3]]]
                ],
                vec![sym("ret"), vec![sym("call-rt"), "rt_u64_to_val", sym("now")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_wall_sec",
            None,
            sym("i64"),
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("$x9"),
                        vec![sym("ts_i"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                        vec![sym("@s"), sym("ts_i"), 0, 0],
                        vec![sym("@s"), sym("ts_i"), 8, 0],
                        vec![
                            sym("if"),
                            vec![sym("<"), vec![sym("sys"), sym("clock_gettime"), 0, sym("ts_i")], 0],
                            vec![sym("ret"), -1]
                        ],
                        vec![sym("ret"), vec![sym("@l"), sym("ts_i"), 0]]
                    ]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("$x9"),
                        vec![sym("ts_i"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                        vec![sym("@s"), sym("ts_i"), 0, 0],
                        vec![sym("@s"), sym("ts_i"), 8, 0],
                        vec![
                            sym("if"),
                            vec![sym("<"), vec![sym("sys"), sym("clock_gettime"), 0, sym("ts_i")], 0],
                            vec![sym("ret"), -1]
                        ],
                        vec![sym("ret"), vec![sym("@l"), sym("ts_i"), 0]]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("$x9"),
                        vec![
                            sym("fn"),
                            vec![sym("@gla"), "acr_vdso_clock_fn"],
                            sym("ts_i"),
                            vec![sym("ptr->i64"), vec![sym("alloca"), 16]]
                        ],
                        vec![sym("@s"), sym("ts_i"), 0, 0],
                        vec![sym("@s"), sym("ts_i"), 8, 0],
                        vec![
                            sym("$x12"),
                            sym("fn"),
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("rc"),
                                    vec![
                                        sym("val->i64"),
                                        vec![
                                            sym("call-clo"),
                                            vec![sym("i64->val"), vec![sym("or"), vec![sym("sym-addr"), "acr_vdso_clock_clo"], 4]],
                                            vec![sym("i64->val"), 0],
                                            vec![sym("i64->val"), sym("ts_i")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("$x13"),
                                    vec![sym("and"), sym("rc"), 4294967295],
                                    vec![sym("ret"), vec![sym("@l"), sym("ts_i"), 0]]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), vec![sym("sys"), sym("clock_gettime"), 0, sym("ts_i")], 0],
                            vec![sym("ret"), -1]
                        ],
                        vec![sym("ret"), vec![sym("@l"), sym("ts_i"), 0]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_sys_wall_seconds",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 1],
            vec![
                sym("$x9"),
                vec![sym("sec"), vec![sym("call"), "rt_acr_wall_sec"]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym(">="), sym("sec"), 0],
                        vec![sym("=="), vec![sym("sar"), vec![sym("shl"), sym("sec"), 3], 3], sym("sec")]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("sec"), 3]]]
                ],
                vec![sym("ret"), vec![sym("fix-word"), -8]]
            ]
        ]
    ]
}

/// Emit the GC-free restore of a stack-detached actor's pid/pair-only parked heap (a copy plus a linear root rebase).
// local
fn xa_acr_rt_sched_park_direct() -> Val {
    vec![vec![
        sym("routine"),
        "rt_acr_rebase_range",
        vec![vec![sym("$x7"), sym("s"), sym("e"), sym("hb"), sym("hlen"), sym("delta")]],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("$x9"),
            vec![sym("p"), sym("s")],
            vec![
                sym("while"),
                vec![sym("u<"), sym("p"), sym("e")],
                vec![
                    sym("$x9"),
                    vec![sym("v"), vec![sym("@l"), sym("p"), 0]],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("u<"), vec![sym("-"), sym("v"), sym("hb")], sym("hlen")],
                            vec![sym("u<"), vec![sym("-"), vec![sym("and"), sym("v"), 7], 1], 6]
                        ],
                        vec![sym("@s"), sym("p"), 0, vec![sym("+"), sym("v"), sym("delta")]]
                    ]
                ],
                vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 8]]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_acr_count_range",
        vec![vec![sym("$x7"), sym("s"), sym("e"), sym("hb"), sym("hlen")]],
        sym("i64"),
        vec![
            sym("$x9"),
            vec![sym("p"), sym("s"), sym("n"), 0],
            vec![
                sym("while"),
                vec![sym("u<"), sym("p"), sym("e")],
                vec![
                    sym("$x9"),
                    vec![sym("v"), vec![sym("@l"), sym("p"), 0]],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("u<"), vec![sym("-"), sym("v"), sym("hb")], sym("hlen")],
                            vec![sym("u<"), vec![sym("-"), vec![sym("and"), sym("v"), 7], 1], 6]
                        ],
                        vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                    ]
                ],
                vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 8]]
            ],
            vec![sym("ret"), sym("n")]
        ]
    ], vec![
        sym("routine"),
        "rt_acr_rebase_pairs",
        vec![vec![sym("$x7"), sym("q"), sym("e"), sym("hb"), sym("hlen"), sym("delta")]],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("while"),
            vec![sym("u<"), sym("q"), sym("e")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("@l"), sym("q"), 0], 6152],
                vec![
                    sym("$x9"),
                    vec![sym("a"), vec![sym("@l"), sym("q"), 8], sym("d"), vec![sym("@l"), sym("q"), 16]],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("u<"), vec![sym("-"), sym("a"), sym("hb")], sym("hlen")],
                            vec![sym("u<"), vec![sym("-"), vec![sym("and"), sym("a"), 7], 1], 6]
                        ],
                        vec![sym("@s"), sym("q"), 8, vec![sym("+"), sym("a"), sym("delta")]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("u<"), vec![sym("-"), sym("d"), sym("hb")], sym("hlen")],
                            vec![sym("u<"), vec![sym("-"), vec![sym("and"), sym("d"), 7], 1], 6]
                        ],
                        vec![sym("@s"), sym("q"), 16, vec![sym("+"), sym("d"), sym("delta")]]
                    ],
                    vec![sym("$x23"), sym("q"), 24]
                ],
                vec![sym("set!"), sym("q"), vec![sym("+"), sym("q"), 16]]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_acr_park_heap_direct",
        vec![vec![sym("$x7"), sym("tc"), sym("blk"), sym("srsp"), sym("ns")]],
        sym("i64"),
        vec![
            sym("$x8"),
            vec![
                sym("hlen"),
                vec![sym("@l"), sym("blk"), 16],
                sym("hb"),
                vec![sym("+"), sym("blk"), 64],
                sym("pairs"),
                0
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("<="), sym("hlen"), 0],
                    vec![sym(">"), sym("hlen"), 1024],
                    vec![sym("!="), vec![sym("and"), sym("hlen"), 7], 0]
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("$x9"),
                vec![sym("p"), sym("hb")],
                vec![
                    sym("while"),
                    vec![sym("u<"), sym("p"), vec![sym("+"), sym("hb"), sym("hlen")]],
                    vec![
                        sym("$x9"),
                        vec![sym("h"), vec![sym("@l"), sym("p"), 0]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("h"), 4168],
                            vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 16]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("h"), 6152],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 24]],
                                    vec![sym("set!"), sym("pairs"), 1]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("@gl"), "acr_wake_stats"], 1],
                                        vec![sym("call-void"), "rt_acr_wake_stat_fb"]
                                    ],
                                    vec![sym("ret"), 0]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("p"), vec![sym("+"), sym("hb"), sym("hlen")]],
                    vec![sym("ret"), 0]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("tc")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 40], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 64], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 72], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 96], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 104], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 112], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 128], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 200], 0],
                        vec![sym("=="), vec![sym("load"), sym("i64"), sym("tp"), 272], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 280], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 320], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 400], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 480], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 65496], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 69648], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 69720], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 70056], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 73696], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 73704], 0]
                    ],
                    vec![sym("ret"), 0]
                ]
            ],
            vec![sym("memcpy"), vec![sym("i64->ptr"), sym("ns")], vec![sym("i64->ptr"), sym("hb")], sym("hlen")],
            vec![
                sym("$x8"),
                vec![
                    sym("delta"),
                    vec![sym("-"), sym("ns"), sym("hb")],
                    sym("x64"),
                    vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 0], 1, 0],
                    sym("rs"),
                    vec![sym("+"), sym("srsp"), vec![sym("if"), vec![sym("!="), sym("x64"), 0], 0, 16]],
                    sym("fp"),
                    vec![
                        sym("@l"),
                        vec![sym("+"), sym("srsp"), vec![sym("if"), vec![sym("!="), sym("x64"), 0], 40, 0]],
                        0
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("@gl"), "acr_wake_stats"], 1],
                    vec![
                        sym("call-void"),
                        "rt_acr_wake_stat_ok",
                        sym("tc"),
                        sym("srsp"),
                        sym("hb"),
                        sym("hlen"),
                        sym("pairs")
                    ]
                ],
                vec![
                    sym("call-void"),
                    "rt_acr_rebase_range",
                    sym("rs"),
                    vec![sym("+"), sym("rs"), vec![sym("if"), vec![sym("!="), sym("x64"), 0], 16, 32]],
                    sym("hb"),
                    sym("hlen"),
                    sym("delta")
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("x64"), 0],
                    vec![
                        sym("call-void"),
                        "rt_acr_rebase_range",
                        vec![sym("+"), sym("srsp"), 32],
                        vec![sym("+"), sym("srsp"), 40],
                        sym("hb"),
                        sym("hlen"),
                        sym("delta")
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("and"), vec![sym("!="), sym("fp"), 0], vec![sym("=="), vec![sym("and"), sym("fp"), 7], 0]],
                    vec![
                        sym("$x9"),
                        vec![sym("n"), vec![sym("@l"), vec![sym("-"), sym("fp"), 8], 0]],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym(">"), sym("n"), 0], vec![sym("<"), sym("n"), 65536]],
                            vec![
                                sym("call-void"),
                                "rt_acr_rebase_range",
                                vec![sym("-"), sym("fp"), vec![sym("shl"), vec![sym("+"), sym("n"), 1], 3]],
                                vec![sym("-"), sym("fp"), 8],
                                sym("hb"),
                                sym("hlen"),
                                sym("delta")
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("fp"), vec![sym("@l"), sym("fp"), 0]]
                ],
                vec![
                    sym("call-void"),
                    "rt_acr_rebase_range",
                    vec![sym("+"), sym("tc"), 232],
                    vec![sym("+"), sym("tc"), 264],
                    sym("hb"),
                    sym("hlen"),
                    sym("delta")
                ],
                vec![
                    sym("call-void"),
                    "rt_acr_rebase_range",
                    vec![sym("+"), sym("tc"), 65480],
                    vec![sym("+"), sym("tc"), 65488],
                    sym("hb"),
                    sym("hlen"),
                    sym("delta")
                ],
                vec![
                    sym("call-void"),
                    "rt_acr_rebase_range",
                    vec![sym("+"), sym("tc"), 69744],
                    vec![sym("+"), sym("tc"), 69800],
                    sym("hb"),
                    sym("hlen"),
                    sym("delta")
                ],
                vec![
                    sym("$x12"),
                    sym("pairs"),
                    vec![
                        sym("call-void"),
                        "rt_acr_rebase_pairs",
                        sym("ns"),
                        vec![sym("+"), sym("ns"), sym("hlen")],
                        sym("hb"),
                        sym("hlen"),
                        sym("delta")
                    ]
                ],
                vec![sym("memset"), vec![sym("i64->ptr"), sym("hb")], vec![sym("trunc"), sym("i8"), 0], sym("hlen")],
                vec![sym("ret"), 1]
            ]
        ]
    ]]
}

/// Emit the locked spill of native main's fan-in lane into its queue and main's own lane batch.
// local
fn xa_acr_rt_sched_mlane_drain() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_mbox_append_imm_locked",
            vec![vec![sym("$x7"), sym("act"), sym("w")]],
            sym("i64"),
            vec![
                sym("$x8"),
                vec![
                    sym("tl"),
                    vec![sym("@l"), sym("act"), 80],
                    sym("wi"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("tl"), 0],
                            vec![sym("!="), vec![sym("and"), vec![sym("@l"), sym("tl"), 16], vec![sym("shl"), 1, 59]], 0]
                        ],
                        vec![sym("@l"), sym("tl"), 32],
                        256
                    ]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("<"), sym("wi"), 256],
                    vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("tl")], sym("wi"), 8, 40, sym("w")],
                    vec![sym("@s"), sym("tl"), 32, vec![sym("+"), sym("wi"), 1]],
                    vec![sym("ret"), 1]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("msg"), vec![sym("call"), "rt_acr_msg_alloc"]],
                    vec![sym("if"), vec![sym("=="), sym("msg"), 0], vec![sym("ret"), 0]],
                    vec![sym("@s"), sym("msg"), 0, 0],
                    vec![sym("@s"), sym("msg"), 16, vec![sym("shl"), 1, 59]],
                    vec![sym("@s"), sym("msg"), 24, 0],
                    vec![sym("@s"), sym("msg"), 32, 1],
                    vec![sym("@s"), sym("msg"), 40, sym("w")],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("tl"), 0],
                        vec![sym("@s"), sym("act"), 72, sym("msg")],
                        vec![sym("@s"), sym("tl"), 0, sym("msg")]
                    ],
                    vec![sym("@s"), sym("act"), 80, sym("msg")],
                    vec![sym("ret"), 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_mlane_append_chain",
            vec![vec![sym("$x7"), sym("act"), sym("first")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![sym("p"), sym("first"), sym("last"), 0, sym("k"), 0],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("p"), 0],
                    vec![
                        sym("$x13"),
                        vec![sym("call"), "rt_acr_mbox_append_imm_locked", sym("act"), vec![sym("@l"), sym("p"), 8]],
                        vec![sym("break")]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]],
                    vec![sym("$x10"), sym("last"), sym("p"), sym("p"), vec![sym("@l"), sym("p"), 0]]
                ],
                vec![sym("@s"), sym("act"), 168, vec![sym("+"), vec![sym("@l"), sym("act"), 168], sym("k")]],
                vec![
                    sym("$x12"),
                    sym("last"),
                    vec![sym("call-void"), "rt_acr_mlane_free_chain", sym("first"), sym("last")]
                ],
                vec![sym("ret"), sym("p")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_mlane_reverse",
            vec![vec![sym("c"), sym("i64")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![sym("prev"), 0, sym("p"), vec![sym("and"), sym("c"), 281474976710655]],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("p"), 0],
                    vec![
                        sym("$x9"),
                        vec![sym("nx"), vec![sym("@l"), sym("p"), 0]],
                        vec![sym("@s"), sym("p"), 0, sym("prev")],
                        vec![sym("$x10"), sym("prev"), sym("p"), sym("p"), sym("nx")]
                    ]
                ],
                vec![sym("ret"), sym("prev")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_mlane_spill_locked",
            vec![vec![sym("act"), sym("i64")]],
            sym("i64"),
            vec![
                sym("$x8"),
                vec![
                    sym("ovp"),
                    vec![sym("sym-addr"), "acr_mlane_ovf"],
                    sym("mlen0"),
                    vec![sym("@l"), sym("act"), 168],
                    sym("r"),
                    vec![sym("call"), "rt_acr_mlane_append_chain", sym("act"), vec![sym("@l"), sym("ovp"), 0]]
                ],
                vec![sym("@sr"), sym("ovp"), 0, sym("r")],
                vec![
                    sym("$x13"),
                    sym("r"),
                    vec![
                        sym("$x9"),
                        vec![
                            sym("c"),
                            vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_mlane_head"]], 0, 0]
                        ],
                        vec![
                            sym("$x12"),
                            sym("c"),
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("r2"),
                                    vec![
                                        sym("call"),
                                        "rt_acr_mlane_append_chain",
                                        sym("act"),
                                        vec![sym("call"), "rt_acr_mlane_reverse", sym("c")]
                                    ]
                                ],
                                vec![sym("@sr"), sym("ovp"), 0, sym("r2")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("$x11"),
                    vec![
                        sym("and"),
                        vec![sym("=="), sym("mlen0"), 0],
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("@l"), sym("act"), 168], 0],
                            vec![sym("!="), vec![sym("@la"), sym("ovp"), 0], 0]
                        ]
                    ],
                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 152, 1],
                    vec![
                        sym("$x12"),
                        vec![sym("@la"), sym("act"), 120],
                        vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("act"), 152], 129, 1, 0, 0, 0]
                    ]
                ],
                vec![sym("ret"), vec![sym("$x12"), vec![sym("@l"), sym("ovp"), 0], -2, 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_mlane_take_locked",
            vec![vec![sym("act"), sym("i64")]],
            sym("i64"),
            vec![
                sym("$x8"),
                vec![
                    sym("ovp"),
                    vec![sym("sym-addr"), "acr_mlane_ovf"],
                    sym("f"),
                    vec![sym("@l"), sym("ovp"), 0],
                    sym("cnt"),
                    0
                ],
                vec![
                    sym("$x13"),
                    sym("f"),
                    vec![
                        sym("let"),
                        vec![vec![sym("hp"), sym("i64"), vec![sym("sym-addr"), "acr_mlane_head"]]],
                        vec![sym("$x13"), vec![sym("@la"), sym("hp"), 0], vec![sym("ret"), 0]],
                        vec![
                            sym("$x9"),
                            vec![sym("c"), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("hp")], 0, 0]],
                            vec![
                                sym("$x10"),
                                sym("cnt"),
                                vec![sym("shr"), sym("c"), 48],
                                sym("f"),
                                vec![sym("call"), "rt_acr_mlane_reverse", sym("c")]
                            ]
                        ]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("p"), sym("f")],
                        vec![sym("@unspin"), sym("ovp")],
                        vec![
                            sym("while"),
                            vec![sym("!="), sym("p"), 0],
                            vec![sym("set!"), sym("cnt"), vec![sym("+"), sym("cnt"), 1]],
                            vec![sym("set!"), sym("p"), vec![sym("@l"), sym("p"), 0]]
                        ]
                    ]
                ],
                vec![sym("@sr"), sym("act"), 224, sym("cnt")],
                vec![sym("@gs"), "acr_mlane_pfirst", sym("f")],
                vec![sym("@gs"), "acr_mlane_pcur", sym("f")],
                vec![sym("ret"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_mlane_pop",
            vec![vec![sym("act"), sym("i64")]],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x8"),
                vec![sym("cp"), vec![sym("sym-addr"), "acr_mlane_pcur"], sym("c"), vec![sym("@l"), sym("cp"), 0]],
                vec![sym("if"), vec![sym("=="), sym("c"), 0], vec![sym("ret"), 0, 0]],
                vec![
                    sym("$x9"),
                    vec![sym("w"), vec![sym("@l"), sym("c"), 8], sym("nx"), vec![sym("@l"), sym("c"), 0]],
                    vec![sym("@s"), sym("cp"), 0, sym("nx")],
                    vec![
                        sym("$x13"),
                        sym("nx"),
                        vec![
                            sym("$x9"),
                            vec![sym("fp"), vec![sym("sym-addr"), "acr_mlane_pfirst"]],
                            vec![sym("@sr"), sym("act"), 224, 0],
                            vec![sym("call-void"), "rt_acr_mlane_free_chain", vec![sym("@l"), sym("fp"), 0], sym("c")],
                            vec![sym("@s"), sym("fp"), 0, 0]
                        ],
                        vec![sym("@sr"), sym("act"), 224, vec![sym("-"), vec![sym("@l"), sym("act"), 224], 1]]
                    ],
                    vec![sym("ret"), sym("w"), 1]
                ]
            ]
        ]
    ]
}

/// Emit the template-delta codec of stack-detached parked images: actors parked at one code point share almost every
/// TC and stack word, so a block keeps only the words that differ from a per-worker template of the same shape.
// local
fn xa_acr_rt_sched_dimg() -> Val {
    vec![unquote_splicing(xa_acr_links_stpl_alloc()), vec![sym("routine"), "rt_acr_stpl_fill", vec![vec![true, sym("i64")], vec![sym("p"), sym("i64")], vec![sym("n"), sym("i64")], vec![sym("bit0"), sym("i64")], vec![sym("otop"), sym("i64")], vec![sym("act"), sym("i64")]], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![sym("let"), vec![vec![sym("i"), sym("i64"), 0]], vec![sym("while"), vec![sym("<"), sym("i"), sym("n")], vec![sym("let*"), vec![vec![sym("idx"), sym("i64"), vec![sym("+"), sym("bit0"), sym("i")]], vec![sym("wo"), sym("i64"), vec![sym("+"), true, vec![sym("shl"), vec![sym("shr"), sym("idx"), 6], 3]]], vec![sym("bit"), sym("i64"), vec![sym("shl"), 1, vec![sym("and"), sym("idx"), 63]]], vec![sym("v"), sym("i64"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("p")], sym("i"), 8, 0]], vec![sym("dt"), sym("i64"), vec![sym("-"), sym("v"), sym("otop")]]], vec![sym("if"), vec![sym("u<"), vec![sym("+"), sym("dt"), 1048576], 2097152], vec![sym("progn"), vec![sym("@s"), sym("wo"), 32, vec![sym("or"), vec![sym("@l"), sym("wo"), 32], sym("bit")]], vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), true], sym("idx"), 8, 176, sym("dt")]], vec![sym("if"), vec![sym("u<"), vec![sym("-"), sym("v"), sym("act")], 256], vec![sym("progn"), vec![sym("@s"), sym("wo"), 80, vec![sym("or"), vec![sym("@l"), sym("wo"), 80], sym("bit")]], vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), true], sym("idx"), 8, 176, vec![sym("-"), sym("v"), sym("act")]]], vec![sym("progn"), vec![sym("if"), vec![sym("!="), sym("v"), 0], vec![sym("@s"), sym("wo"), 128, vec![sym("or"), vec![sym("@l"), sym("wo"), 128], sym("bit")]]], vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), true], sym("idx"), 8, 176, sym("v")]]]]], vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]]]], vec![sym("routine"), "rt_acr_stpl_new", vec![vec![sym("tc"), sym("i64")], vec![sym("srsp"), sym("i64")], vec![sym("used"), sym("i64")], vec![sym("otop"), sym("i64")], vec![sym("act"), sym("i64")]], sym("->"), vec![sym("i64")], vec![sym("attrs"), sym("noguard")], vec![sym("let*"), vec![vec![sym("nw"), sym("i64"), vec![sym("+"), 110, vec![sym("shr"), sym("used"), 3]]], vec![true, sym("i64"), vec![sym("call"), "rt_acr_stpl_alloc", vec![sym("+"), 176, vec![sym("shl"), sym("nw"), 3]]]]], vec![sym("if"), vec![sym("=="), true, 0], vec![sym("ret"), 0]], vec![sym("@s"), true, 0, sym("used")], vec![sym("@s"), true, 8, sym("nw")], vec![sym("call-void"), "rt_acr_stpl_fill", true, vec![sym("+"), sym("tc"), 122880], 14, 0, sym("otop"), sym("act")], vec![sym("call-void"), "rt_acr_stpl_fill", true, vec![sym("+"), sym("tc"), 8], 63, 14, sym("otop"), sym("act")], vec![sym("call-void"), "rt_acr_stpl_fill", true, vec![sym("+"), sym("tc"), 63392], 4, 77, sym("otop"), sym("act")], vec![sym("call-void"), "rt_acr_stpl_fill", true, vec![sym("+"), sym("tc"), 65472], 8, 81, sym("otop"), sym("act")], vec![sym("call-void"), "rt_acr_stpl_fill", true, vec![sym("+"), sym("tc"), 69632], 21, 89, sym("otop"), sym("act")], vec![sym("call-void"), "rt_acr_stpl_fill", true, sym("srsp"), vec![sym("shr"), sym("used"), 3], 110, sym("otop"), sym("act")], vec![sym("ret"), true]]]]
}

/// Emit the per-worker template choice of a detaching image and the shared block-class hints.
// local
fn xa_acr_rt_sched_dimg_store() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_dimg_store",
            vec![
                vec![
                    sym("$x7"),
                    sym("act"),
                    sym("tc"),
                    sym("blk"),
                    sym("off"),
                    sym("srsp"),
                    sym("used"),
                    sym("otop"),
                    sym("lim")
                ]
            ],
            sym("i64"),
            vec![sym("@s"), sym("blk"), 8, 0],
            vec![
                sym("$x8"),
                vec![
                    sym("nw"),
                    vec![sym("+"), 110, vec![sym("shr"), sym("used"), 3]],
                    sym("nbw"),
                    vec![sym("shr"), vec![sym("+"), sym("nw"), 63], 6],
                    sym("bm"),
                    vec![sym("+"), sym("blk"), sym("off")],
                    sym("mw"),
                    vec![sym("@l"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122896], 0],
                    sym("slots"),
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("mw"), 0],
                        vec![sym("+"), vec![sym("@l"), sym("mw"), 48], 127616],
                        0
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("slots"), 0],
                        vec![sym(">"), sym("nw"), 384],
                        vec![sym("u>"), vec![sym("+"), sym("bm"), vec![sym("shl"), sym("nbw"), 3]], sym("lim")]
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("q"),
                        vec![
                            sym("call"),
                            "rt_acr_dimg_scan",
                            sym("slots"),
                            sym("tc"),
                            sym("srsp"),
                            sym("used"),
                            sym("bm"),
                            sym("nbw"),
                            sym("lim"),
                            sym("otop"),
                            sym("act"),
                            1
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("q"), 0],
                            vec![sym("=="), vec![sym("shr"), vec![sym("@l"), sym("blk"), 56], 40], 0]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_acr_dimg_learn",
                            vec![sym("and"), vec![sym("@l"), sym("blk"), 56], 1099511627775],
                            vec![sym("shr"), vec![sym("+"), vec![sym("-"), sym("q"), sym("blk")], 31], 6]
                        ]
                    ],
                    vec![
                        sym("$x13"),
                        sym("q"),
                        vec![
                            sym("$x9"),
                            vec![
                                sym("nt"),
                                vec![sym("call"), "rt_acr_stpl_new", sym("tc"), sym("srsp"), sym("used"), sym("otop"), sym("act")]
                            ],
                            vec![
                                sym("$x12"),
                                sym("nt"),
                                vec![
                                    sym("$x9"),
                                    vec![sym("k"), vec![sym("call"), "rt_acr_dimg_free_slot", sym("slots")]],
                                    vec![sym("@s"), vec![sym("+"), sym("slots"), vec![sym("shl"), sym("k"), 3]], 0, sym("nt")],
                                    vec![sym("@s"), vec![sym("+"), sym("slots"), vec![sym("shl"), sym("k"), 3]], 112, 0],
                                    vec![sym("@s"), sym("slots"), 72, sym("k")],
                                    vec![
                                        sym("set!"),
                                        sym("q"),
                                        vec![
                                            sym("call"),
                                            "rt_acr_dimg_try",
                                            sym("nt"),
                                            sym("tc"),
                                            sym("srsp"),
                                            sym("used"),
                                            sym("bm"),
                                            sym("nbw"),
                                            sym("lim"),
                                            sym("otop"),
                                            sym("act")
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("q"),
                                    vec![
                                        sym("call"),
                                        "rt_acr_dimg_scan",
                                        sym("slots"),
                                        sym("tc"),
                                        sym("srsp"),
                                        sym("used"),
                                        sym("bm"),
                                        sym("nbw"),
                                        sym("lim"),
                                        sym("otop"),
                                        sym("act"),
                                        0
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("$x12"),
                        sym("q"),
                        vec![
                            sym("progn"),
                            vec![
                                sym("@s"),
                                sym("blk"),
                                8,
                                vec![
                                    sym("@l"),
                                    vec![sym("+"), sym("slots"), vec![sym("shl"), vec![sym("@l"), sym("slots"), 72], 3]],
                                    0
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("@gl"), "acr_wake_stats"], 1],
                                vec![sym("call-void"), "rt_acr_wake_stat_k", 4]
                            ]
                        ]
                    ],
                    vec![sym("ret"), sym("q")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dimg_scan",
            vec![
                vec![
                    sym("$x7"),
                    sym("slots"),
                    sym("tc"),
                    sym("srsp"),
                    sym("used"),
                    sym("bm"),
                    sym("nbw"),
                    sym("lim"),
                    sym("otop"),
                    sym("act"),
                    sym("strict")
                ]
            ],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("mru"),
                    vec![sym("and"), vec![sym("@l"), sym("slots"), 72], 7],
                    sym("q0"),
                    vec![sym("+"), sym("bm"), vec![sym("shl"), sym("nbw"), 3]],
                    sym("s"),
                    0
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("s"), 8],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("k"),
                            vec![sym("and"), vec![sym("+"), sym("mru"), sym("s")], 7],
                            sym("sp"),
                            vec![sym("+"), sym("slots"), vec![sym("shl"), sym("k"), 3]],
                            true,
                            vec![sym("@l"), sym("sp"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), true, 0], vec![sym("=="), vec![sym("@l"), true, 0], sym("used")]],
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("base"),
                                    vec![sym("@l"), sym("sp"), 112],
                                    sym("nw8"),
                                    vec![sym("shr"), vec![sym("+"), 110, vec![sym("shr"), sym("used"), 3]], 3],
                                    sym("allow"),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("base"), 0],
                                            vec![sym(">"), vec![sym("+"), sym("base"), 15], sym("nw8")]
                                        ],
                                        vec![sym("+"), sym("base"), 15],
                                        vec![sym("shl"), sym("nw8"), vec![sym("if"), vec![sym("=="), sym("base"), 0], 1, 0]]
                                    ],
                                    sym("cap"),
                                    vec![sym("+"), sym("q0"), vec![sym("shl"), sym("allow"), 3]],
                                    sym("q"),
                                    vec![
                                        sym("call"),
                                        "rt_acr_dimg_try",
                                        true,
                                        sym("tc"),
                                        sym("srsp"),
                                        sym("used"),
                                        sym("bm"),
                                        sym("nbw"),
                                        vec![
                                            sym("if"),
                                            vec![sym("or"), vec![sym("=="), sym("strict"), 0], vec![sym("u<"), sym("lim"), sym("cap")]],
                                            sym("lim"),
                                            sym("cap")
                                        ],
                                        sym("otop"),
                                        sym("act")
                                    ]
                                ],
                                vec![
                                    sym("$x12"),
                                    sym("q"),
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("base"), 0],
                                            vec![
                                                sym("@s"),
                                                sym("sp"),
                                                112,
                                                vec![sym("+"), 1, vec![sym("shr"), vec![sym("-"), sym("q"), sym("q0")], 3]]
                                            ]
                                        ],
                                        vec![sym("@s"), sym("slots"), 72, sym("k")],
                                        vec![sym("ret"), sym("q")]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("s"), vec![sym("+"), sym("s"), 1]]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dimg_hint",
            vec![vec![sym("$x7"), sym("key"), sym("cls")]],
            sym("i64"),
            vec![
                sym("$x8"),
                vec![
                    sym("ep"),
                    vec![
                        sym("+"),
                        vec![sym("sym-addr"), "acr_dimg_hints"],
                        vec![sym("shl"), vec![sym("shr"), vec![sym("*"), sym("key"), -7046029254386353131], 58], 3]
                    ],
                    sym("e"),
                    vec![sym("@la"), sym("ep"), 0],
                    sym("hc"),
                    vec![sym("-"), vec![sym("and"), sym("e"), 255], 1]
                ],
                vec![
                    sym("$x14"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("shr"), sym("e"), 8], sym("key")],
                        vec![sym(">="), sym("hc"), 0],
                        vec![sym("<"), sym("hc"), sym("cls")]
                    ],
                    sym("hc")
                ],
                vec![sym("ret"), sym("cls")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dimg_learn",
            vec![vec![sym("$x7"), sym("key"), sym("cls")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x8"),
                vec![
                    sym("ep"),
                    vec![
                        sym("+"),
                        vec![sym("sym-addr"), "acr_dimg_hints"],
                        vec![sym("shl"), vec![sym("shr"), vec![sym("*"), sym("key"), -7046029254386353131], 58], 3]
                    ],
                    sym("e"),
                    vec![sym("@la"), sym("ep"), 0],
                    sym("old"),
                    vec![sym("-"), vec![sym("and"), sym("e"), 255], 1],
                    sym("nc"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), vec![sym("shr"), sym("e"), 8], sym("key")],
                            vec![sym(">="), sym("cls"), 0],
                            vec![sym(">"), sym("old"), sym("cls")]
                        ],
                        sym("old"),
                        sym("cls")
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("e"), vec![sym("$x28"), sym("key"), 8, vec![sym("+"), sym("nc"), 1]]],
                    vec![sym("@sr"), sym("ep"), 0, vec![sym("$x28"), sym("key"), 8, vec![sym("+"), sym("nc"), 1]]]
                ]
            ]
        ]
    ]
}

/// Emit template slot replacement and the restore and word lookup of a delta-coded parked image.
// local
fn xa_acr_rt_sched_dimg_restore() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_dimg_free_slot",
            vec![vec![sym("slots"), sym("i64")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![vec![sym("s"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("s"), 8],
                    vec![
                        sym("$x13"),
                        vec![sym("@l"), vec![sym("+"), sym("slots"), vec![sym("shl"), sym("s"), 3]], 0],
                        vec![sym("ret"), sym("s")]
                    ],
                    vec![sym("set!"), sym("s"), vec![sym("+"), sym("s"), 1]]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("c"), vec![sym("@l"), sym("slots"), 64]],
                    vec![sym("@s"), sym("slots"), 64, vec![sym("+"), sym("c"), 1]],
                    vec![sym("ret"), vec![sym("and"), sym("c"), 7]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dimg_restore",
            vec![vec![sym("$x7"), sym("act"), sym("blk"), sym("tc"), sym("top"), sym("fresh")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x8"),
                vec![
                    true,
                    vec![sym("@l"), sym("blk"), 8],
                    sym("used"),
                    vec![sym("@l"), sym("blk"), 32],
                    sym("otop"),
                    vec![sym("@l"), sym("blk"), 40],
                    sym("bm"),
                    vec![sym("+"), sym("blk"), vec![sym("@l"), sym("blk"), 48]],
                    sym("nbw"),
                    vec![sym("shr"), vec![sym("+"), vec![sym("+"), 110, vec![sym("shr"), sym("used"), 3]], 63], 6],
                    sym("ctx"),
                    vec![sym("ptr->i64"), vec![sym("alloca"), 40]]
                ],
                vec![sym("@s"), sym("ctx"), 0, sym("bm")],
                vec![sym("@s"), sym("ctx"), 8, 0],
                vec![sym("@s"), sym("ctx"), 16, true],
                vec![sym("@s"), sym("ctx"), 24, sym("otop")],
                vec![sym("@s"), sym("ctx"), 32, sym("act")],
                vec![
                    sym("$x8"),
                    vec![
                        sym("q0"),
                        vec![
                            sym("call"),
                            "rt_acr_dimg_unpack",
                            vec![sym("+"), sym("tc"), 122880],
                            14,
                            0,
                            vec![sym("+"), sym("bm"), vec![sym("shl"), sym("nbw"), 3]],
                            sym("ctx"),
                            sym("fresh")
                        ],
                        sym("q1"),
                        vec![
                            sym("call"),
                            "rt_acr_dimg_unpack",
                            vec![sym("+"), sym("tc"), 8],
                            63,
                            14,
                            sym("q0"),
                            sym("ctx"),
                            sym("fresh")
                        ],
                        sym("q2"),
                        vec![
                            sym("call"),
                            "rt_acr_dimg_unpack",
                            vec![sym("+"), sym("tc"), 63392],
                            4,
                            77,
                            sym("q1"),
                            sym("ctx"),
                            sym("fresh")
                        ],
                        sym("q3"),
                        vec![
                            sym("call"),
                            "rt_acr_dimg_unpack",
                            vec![sym("+"), sym("tc"), 65472],
                            8,
                            81,
                            sym("q2"),
                            sym("ctx"),
                            sym("fresh")
                        ],
                        sym("q4"),
                        vec![
                            sym("call"),
                            "rt_acr_dimg_unpack",
                            vec![sym("+"), sym("tc"), 69632],
                            21,
                            89,
                            sym("q3"),
                            sym("ctx"),
                            sym("fresh")
                        ]
                    ],
                    vec![
                        sym("call"),
                        "rt_acr_dimg_unpack",
                        vec![sym("-"), sym("top"), sym("used")],
                        vec![sym("shr"), sym("used"), 3],
                        110,
                        sym("q4"),
                        sym("ctx"),
                        0
                    ],
                    vec![sym("@s"), sym("tc"), 0, sym("tc")],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("@gl"), "acr_wake_stats"], 1],
                        vec![sym("call-void"), "rt_acr_wake_stat_k", 5]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dimg_word",
            vec![vec![sym("$x7"), sym("act"), sym("blk"), sym("idx")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    true,
                    vec![sym("@l"), sym("blk"), 8],
                    sym("bm"),
                    vec![sym("+"), sym("blk"), vec![sym("@l"), sym("blk"), 48]]
                ],
                vec![
                    sym("$x13"),
                    true,
                    vec![sym("ret"), vec![sym("call"), "rt_acr_snap_word", sym("bm"), sym("idx")]]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("q"),
                        vec![
                            sym("+"),
                            sym("bm"),
                            vec![sym("shl"), vec![sym("shr"), vec![sym("+"), vec![sym("@l"), true, 8], 63], 6], 3]
                        ],
                        sym("i"),
                        0
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("idx")],
                        vec![
                            sym("$x12"),
                            vec![
                                sym("and"),
                                vec![sym("@l"), vec![sym("+"), sym("bm"), vec![sym("shl"), vec![sym("shr"), sym("i"), 6], 3]], 0],
                                vec![sym("shl"), 1, vec![sym("and"), sym("i"), 63]]
                            ],
                            vec![sym("set!"), sym("q"), vec![sym("+"), sym("q"), 8]]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("wo"),
                            vec![sym("shl"), vec![sym("shr"), sym("idx"), 6], 3],
                            sym("bit"),
                            vec![sym("shl"), 1, vec![sym("and"), sym("idx"), 63]],
                            sym("tv"),
                            vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), true], sym("idx"), 8, 176]
                        ],
                        vec![
                            sym("$x12"),
                            vec![sym("and"), vec![sym("@l"), vec![sym("+"), sym("bm"), sym("wo")], 0], sym("bit")],
                            vec![sym("ret"), vec![sym("@l"), sym("q"), 0]]
                        ],
                        vec![
                            sym("$x12"),
                            vec![sym("and"), vec![sym("@l"), vec![sym("+"), true, sym("wo")], 32], sym("bit")],
                            vec![sym("ret"), vec![sym("+"), sym("tv"), vec![sym("@l"), sym("blk"), 40]]]
                        ],
                        vec![
                            sym("$x12"),
                            vec![sym("and"), vec![sym("@l"), vec![sym("+"), true, sym("wo")], 80], sym("bit")],
                            vec![sym("ret"), vec![sym("+"), sym("tv"), sym("act")]]
                        ],
                        vec![sym("ret"), sym("tv")]
                    ]
                ]
            ]
        ]
    ]
}

/// Emit the opt-in ALIEN_ACR_WAKE_STATS wake-restore counters: a one-shot env probe and a counter bump that reports
/// each counter's first event on stderr, so tests can prove which restore path ran; all counting runs only when on.
// local
fn xa_acr_rt_sched_wake_stats() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_wake_stats_probe",
            None,
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("st"),
                    vec![
                        sym("+"),
                        1,
                        vec![
                            sym("call"),
                            "rt_acr_parse_env_u64",
                            vec![sym("val->i64"), vec![sym("data"), "acr_d_env_wake_stats"]],
                            21,
                            0,
                            0,
                            1
                        ]
                    ]
                ],
                vec![sym("@gsr"), "acr_wake_stats", sym("st")],
                vec![sym("ret"), sym("st")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_wake_stat",
            vec![vec![sym("k"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x9"),
                vec![
                    sym("old"),
                    vec![
                        sym("xadd"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_wake_stats"]],
                        vec![sym("+"), 8, vec![sym("shl"), sym("k"), 3]],
                        1
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("old"), 0],
                    vec![
                        sym("sys-void"),
                        sym("write"),
                        2,
                        vec![
                            sym("+"),
                            vec![sym("val->i64"), vec![sym("data"), "acr_d_wake_stat_names"]],
                            vec![sym("*"), sym("k"), 26]
                        ],
                        26
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_wake_stat_k",
            vec![vec![sym("k"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x9"),
                vec![sym("st"), vec![sym("@gl"), "acr_wake_stats"]],
                vec![
                    sym("$x15"),
                    vec![sym("=="), sym("st"), 0],
                    sym("st"),
                    vec![sym("call"), "rt_acr_wake_stats_probe"]
                ],
                vec![sym("if"), vec![sym("=="), sym("st"), 2], vec![sym("call-void"), "rt_acr_wake_stat", sym("k")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_wake_stat_fb",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x9"),
                vec![sym("st"), vec![sym("@gl"), "acr_wake_stats"]],
                vec![
                    sym("$x15"),
                    vec![sym("=="), sym("st"), 0],
                    sym("st"),
                    vec![sym("call"), "rt_acr_wake_stats_probe"]
                ],
                vec![sym("if"), vec![sym("=="), sym("st"), 2], vec![sym("call-void"), "rt_acr_wake_stat", 3]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_wake_stat_ok",
            vec![vec![sym("$x7"), sym("tc"), sym("srsp"), sym("hb"), sym("hlen"), sym("pairs")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x9"),
                vec![sym("st"), vec![sym("@gl"), "acr_wake_stats"]],
                vec![
                    sym("$x15"),
                    vec![sym("=="), sym("st"), 0],
                    sym("st"),
                    vec![sym("call"), "rt_acr_wake_stats_probe"]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("st"), 2],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("x64"),
                            vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 0], 1, 0],
                            sym("rs"),
                            vec![sym("+"), sym("srsp"), vec![sym("if"), vec![sym("!="), sym("x64"), 0], 0, 16]],
                            sym("rr"),
                            vec![
                                sym("call"),
                                "rt_acr_count_range",
                                sym("rs"),
                                vec![sym("+"), sym("rs"), vec![sym("if"), vec![sym("!="), sym("x64"), 0], 16, 32]],
                                sym("hb"),
                                sym("hlen")
                            ]
                        ],
                        vec![
                            sym("$x12"),
                            sym("x64"),
                            vec![
                                sym("$x23"),
                                sym("rr"),
                                vec![
                                    sym("call"),
                                    "rt_acr_count_range",
                                    vec![sym("+"), sym("srsp"), 32],
                                    vec![sym("+"), sym("srsp"), 40],
                                    sym("hb"),
                                    sym("hlen")
                                ]
                            ]
                        ],
                        vec![
                            sym("$x23"),
                            sym("rr"),
                            vec![
                                sym("call"),
                                "rt_acr_count_range",
                                vec![sym("+"), sym("tc"), 232],
                                vec![sym("+"), sym("tc"), 264],
                                sym("hb"),
                                sym("hlen")
                            ]
                        ],
                        vec![
                            sym("$x23"),
                            sym("rr"),
                            vec![
                                sym("call"),
                                "rt_acr_count_range",
                                vec![sym("+"), sym("tc"), 65480],
                                vec![sym("+"), sym("tc"), 65488],
                                sym("hb"),
                                sym("hlen")
                            ]
                        ],
                        vec![
                            sym("$x23"),
                            sym("rr"),
                            vec![
                                sym("call"),
                                "rt_acr_count_range",
                                vec![sym("+"), sym("tc"), 69744],
                                vec![sym("+"), sym("tc"), 69800],
                                sym("hb"),
                                sym("hlen")
                            ]
                        ],
                        vec![sym("call-void"), "rt_acr_wake_stat", 0],
                        vec![sym("$x12"), sym("pairs"), vec![sym("call-void"), "rt_acr_wake_stat", 1]],
                        vec![sym("$x12"), sym("rr"), vec![sym("call-void"), "rt_acr_wake_stat", 2]]
                    ]
                ]
            ]
        ]
    ]
}

/// Poll local and peer shards before stealing work; closed actor-only images have no shard deadlines.
// local
fn xa_acr_rt_sched_worker_poll() -> Val {
    vec![
        sym("impl"),
        vec![sym("acr-no-reactor"), vec![sym("progn")]],
        vec![
            sym("portable"),
            vec![sym("@s"), sym("pdl_i"), 0, 0],
            vec![
                sym("let"),
                vec![vec![sym("skip_ep"), sym("i64"), vec![sym("@l"), vec![sym("+"), sym("tc"), 128080], 0]]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("skip_ep"), 0],
                    vec![sym("@s"), vec![sym("+"), sym("tc"), 128080], 0, 0]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), sym("act"), 0],
                        vec![sym("=="), sym("sim"), 0],
                        vec![sym("=="), sym("skip_ep"), 0]
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")], 0],
                            vec![
                                sym("progn"),
                                vec![sym("@s"), sym("oa_i"), 0, 0],
                                vec![sym("call-void"), "rt_acr_reactor_poll_shard", sym("w"), 0, 0, 1, sym("oa_i")],
                                vec![sym("set!"), sym("act"), vec![sym("@l"), sym("oa_i"), 0]]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("@s"), sym("oa_i"), 0, 0],
                                vec![sym("call-void"), "rt_acr_reactor_steal_poll_peers", sym("w"), 1, sym("oa_i"), sym("pdl_i")],
                                vec![sym("set!"), sym("act"), vec![sym("@l"), sym("oa_i"), 0]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Emit the 4x64-bit cache-line-separated sleeping-worker bitset (256 workers max) into static .data.
pub fn xa_acr_rt_data_sleep_ir(acc: Val) -> Val {
    xa_asm(
        acc,
        label("acr_sleep_bits"),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0),
        quad_data(0)
    )
}

/// Emit the 4x64-bit sleeping-worker bitset update and O(1)/O(4) ctz peer-wake scanner.
// local
fn xa_acr_rt_sched_sleep_bits() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_sleep_bit",
            vec![vec![sym("$x7"), sym("wid"), sym("on")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("u>="), sym("wid"), 256], vec![sym("ret")]],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("p"),
                        sym("ptr"),
                        vec![
                            sym("i64->ptr"),
                            vec![
                                sym("+"),
                                vec![sym("sym-addr"), "acr_sleep_bits"],
                                vec![sym("shl"), vec![sym("shr"), sym("wid"), 6], 6]
                            ]
                        ]
                    ],
                    vec![sym("bit"), sym("i64"), vec![sym("shl"), 1, vec![sym("and"), sym("wid"), 63]]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("old"),
                            vec![sym("load-acq"), sym("i64"), sym("p"), 0],
                            sym("nxt"),
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("on"), 0],
                                vec![sym("or"), sym("old"), sym("bit")],
                                vec![sym("and"), sym("old"), vec![sym("xor"), sym("bit"), -1]]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("nxt"), sym("old")], vec![sym("ret")]],
                        vec![
                            sym("let-mv"),
                            vec![vec![sym("_s"), sym("i64")], vec![sym("ok"), sym("b1")]],
                            vec![sym("cas"), sym("i64"), sym("p"), 0, sym("old"), sym("nxt")],
                            vec![sym("if"), sym("ok"), vec![sym("ret")]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_signal_sleeping_peer",
            vec![vec![sym("skip_w"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x9"),
                vec![sym("nw"), vec![sym("@gla"), "acr_nworkers"]],
                vec![sym("if"), vec![sym("<="), sym("nw"), 1], vec![sym("ret")]],
                vec![
                    sym("$x9"),
                    vec![sym("warr"), vec![sym("@gla"), "acr_workers_ptr"]],
                    vec![sym("if"), vec![sym("=="), sym("warr"), 0], vec![sym("ret")]],
                    vec![sym("fence")],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("base_id"),
                            vec![sym("@l"), sym("skip_w"), 72],
                            sym("nwords"),
                            vec![sym("+"), vec![sym("shr"), vec![sym("-"), sym("nw"), 1], 6], 1],
                            sym("bits_base"),
                            vec![sym("sym-addr"), "acr_sleep_bits"],
                            sym("start_w"),
                            vec![sym("shr"), sym("base_id"), 6],
                            sym("rot0"),
                            vec![sym("and"), vec![sym("+"), sym("base_id"), 1], 63],
                            sym("wi"),
                            0
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("wi"), sym("nwords")],
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("widx"),
                                    vec![sym("+"), sym("start_w"), sym("wi")],
                                    sym("widx2"),
                                    vec![
                                        sym("if"),
                                        vec![sym(">="), sym("widx"), sym("nwords")],
                                        vec![sym("-"), sym("widx"), sym("nwords")],
                                        sym("widx")
                                    ],
                                    sym("m0"),
                                    vec![sym("@la"), vec![sym("+"), sym("bits_base"), vec![sym("shl"), sym("widx2"), 6]], 0],
                                    sym("m"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("widx2"), sym("start_w")],
                                        vec![
                                            sym("and"),
                                            sym("m0"),
                                            vec![sym("xor"), vec![sym("shl"), 1, vec![sym("and"), sym("base_id"), 63]], -1]
                                        ],
                                        sym("m0")
                                    ],
                                    sym("rot"),
                                    vec![sym("if"), vec![sym("=="), sym("widx2"), sym("start_w")], sym("rot0"), 0],
                                    sym("rm"),
                                    vec![
                                        sym("$x13"),
                                        sym("rot"),
                                        sym("m"),
                                        vec![sym("$x20"), vec![sym("shr"), sym("m"), sym("rot")], sym("m"), vec![sym("-"), 64, sym("rot")]]
                                    ]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("!="), sym("rm"), 0],
                                    vec![
                                        sym("$x8"),
                                        vec![
                                            sym("b"),
                                            vec![sym("and"), vec![sym("+"), vec![sym("ctz"), sym("rm")], sym("rot")], 63],
                                            sym("pid"),
                                            vec![sym("+"), vec![sym("shl"), sym("widx2"), 6], sym("b")]
                                        ],
                                        vec![sym("set!"), sym("rm"), vec![sym("and"), sym("rm"), vec![sym("-"), sym("rm"), 1]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("pid"), sym("nw")],
                                            vec![
                                                sym("$x8"),
                                                vec![
                                                    sym("peer"),
                                                    vec![sym("+"), sym("warr"), vec![sym("*"), sym("pid"), 192]],
                                                    sym("wk"),
                                                    vec![sym("call"), "rt_acr_claim_worker_wake_ex", sym("peer")]
                                                ],
                                                vec![
                                                    sym("$x11"),
                                                    vec![sym("!="), sym("wk"), 0],
                                                    vec![sym("call-void"), "rt_acr_signal_worker", sym("peer"), sym("wk")],
                                                    vec![sym("ret")]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("wi"), vec![sym("+"), sym("wi"), 1]]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Return Alien-S v2 routines for message delivery, off-stack reaping, worker scheduling loop,
/// lazy scheduler startup, green-actor entry/catch, and preemption slow path.
pub fn xa_acr_rt_sched_routines() -> Val {
    xa_acr_rt_core_expand(
        xa_air_rt_w1n_expand_list(
            vec![unquote_splicing(xa_acr_rt_sched_sleep_bits()), unquote_splicing(xa_acr_rt_sched_init_tc()), unquote_splicing(xa_acr_rt_sched_delivery()), unquote_splicing(xa_acr_rt_sched_handoff()), unquote_splicing(xa_acr_rt_sched_reap()), unquote_splicing(xa_acr_rt_sched_slot_oom()), unquote_splicing(xa_acr_rt_sched_worker_loop()), unquote_splicing(xa_acr_rt_sched_io_and_sim()), unquote_splicing(xa_acr_rt_sched_io_wake()), unquote_splicing(xa_acr_rt_sched_platform_probes()), unquote_splicing(xa_acr_rt_sched_vdso_elf()), unquote_splicing(xa_acr_rt_sched_vdso_clock()), unquote_splicing(xa_acr_rt_sched_startup()), unquote_splicing(xa_acr_rt_sched_actor_catch()), unquote_splicing(xa_acr_rt_sched_actor_start()), unquote_splicing(xa_acr_rt_sched_actor_exit()), unquote_splicing(xa_acr_rt_sched_park_direct()), unquote_splicing(xa_acr_rt_sched_dimg()), unquote_splicing(xa_acr_links_dimg_pack()), unquote_splicing(xa_acr_links_dimg_unpack()), unquote_splicing(xa_acr_rt_sched_dimg_store()), unquote_splicing(xa_acr_rt_sched_dimg_restore()), unquote_splicing(xa_acr_links_mlane()), unquote_splicing(xa_acr_rt_sched_mlane_drain()), unquote_splicing(xa_acr_rt_sched_wake_stats())],
            None,
            xa_air_rt_w1n_stmpl(),
            None
        )
    )
}


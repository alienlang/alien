% [Alien pure view (erlang) | 12 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_acr_links_data_forms/0, xa_acr_links_routines/0, xa_acr_links_expected_sigs/0]).

%% Return static AIR (data ...) forms for supervision exit symbols and error diagnostics.
xa_acr_links_data_forms() ->
    [
        [data, "acr_d_sym_exit", "string", "exit"],
        [data, "acr_d_sym_kill", "string", "kill"],
        [data, "acr_d_msg_noproc", "string", "link: target process does not exist\n"],
        [data, "acr_d_msg_killed", "string", "actor exited by signal\n"]
    ].

%% Collect the locked link-list operations that manage peer pins and in-flight nodes.
% local
xa_acr_links_link_nodes() ->
    [
        [
            routine,
            "rt_acr_otp_link_has_locked",
            [[act, i64], [peer, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[cur, i64, [load, i64, ['i64->ptr', act], 176]]],
                [
                    while,
                    ['!=', cur, 0],
                    ['if', ['==', [load, i64, ['i64->ptr', cur], 0], peer], [ret, 1]],
                    ['set!', cur, [load, i64, ['i64->ptr', cur], 8]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_otp_link_remove_locked",
            [[act, i64], [peer, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[cur, i64, [load, i64, ['i64->ptr', act], 176]], [prev, i64, 0]],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'let',
                        [[nxt, i64, [load, i64, ['i64->ptr', cur], 8]]],
                        [
                            'if',
                            ['==', [load, i64, ['i64->ptr', cur], 0], peer],
                            [
                                progn,
                                [
                                    'if',
                                    ['==', prev, 0],
                                    [store, i64, ['i64->ptr', act], 176, nxt],
                                    [store, i64, ['i64->ptr', prev], 8, nxt]
                                ],
                                ['call-void', "rt_w2p_mon_free", cur],
                                ['call-void', "rt_acr_desc_release", peer],
                                [ret, 1]
                            ]
                        ],
                        ['set!', prev, cur],
                        ['set!', cur, nxt]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_otp_link_remove_lid_locked",
            [[act, i64], [lid, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[cur, i64, [load, i64, ['i64->ptr', act], 176]], [prev, i64, 0]],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'let*',
                        [
                            [nxt, i64, [load, i64, ['i64->ptr', cur], 8]],
                            [praw, i64, [load, i64, ['i64->ptr', cur], 0]],
                            [peer, i64, ['and', praw, -2]]
                        ],
                        [
                            'if',
                            ['and', ['!=', peer, 0], ['==', ['and', [load, i64, ['i64->ptr', peer], 0], 4294967295], lid]],
                            [
                                progn,
                                ['if', ['!=', ['and', praw, 1], 0], [ret, 2]],
                                [
                                    'if',
                                    ['==', prev, 0],
                                    [store, i64, ['i64->ptr', act], 176, nxt],
                                    [store, i64, ['i64->ptr', prev], 8, nxt]
                                ],
                                ['call-void', "rt_w2p_mon_free", cur],
                                ['call-void', "rt_acr_desc_release", peer],
                                [ret, 1]
                            ]
                        ],
                        ['set!', prev, cur],
                        ['set!', cur, nxt]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_otp_link_mark_locked",
            [[act, i64], [peer, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[cur, i64, [load, i64, ['i64->ptr', act], 176]]],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', cur], 0], peer],
                        [progn, [store, i64, ['i64->ptr', cur], 0, ['or', peer, 1]], [ret, 1]]
                    ],
                    ['set!', cur, [load, i64, ['i64->ptr', cur], 8]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_otp_link_unmark_locked",
            [[act, i64], [peer, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[cur, i64, [load, i64, ['i64->ptr', act], 176]], [prev, i64, 0], [tag, i64, ['or', peer, 1]]],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'let',
                        [[nxt, i64, [load, i64, ['i64->ptr', cur], 8]]],
                        [
                            'if',
                            ['==', [load, i64, ['i64->ptr', cur], 0], tag],
                            [
                                progn,
                                [
                                    'if',
                                    ['==', prev, 0],
                                    [store, i64, ['i64->ptr', act], 176, nxt],
                                    [store, i64, ['i64->ptr', prev], 8, nxt]
                                ],
                                ['call-void', "rt_w2p_mon_free", cur],
                                ['call-void', "rt_acr_desc_release", peer],
                                [ret, 1]
                            ]
                        ],
                        ['set!', prev, cur],
                        ['set!', cur, nxt]
                    ]
                ],
                [ret, 0]
            ]
        ]
    ].

%% Collect helpers to force a local exit or deliver a detached exit message.
% local
xa_acr_links_exit_delivery() ->
    [
        [
            routine,
            "rt_acr_otp_force_exit",
            [[target, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[widx, i64, ['load-acq', i64, ['i64->ptr', target], 8]]],
                ['if', ['<', widx, 0], [ret]],
                [
                    'let',
                    [[warr, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]]],
                    ['if', ['==', warr, 0], [ret]],
                    [
                        'let',
                        [
                            [mlk, i64, ['+', target, 64]],
                            [w, i64, 0],
                            [need_wake, i64, 0],
                            [pushed, i64, 0],
                            [marked, i64, 0]
                        ],
                        ['call-void', "rt_spin_lock", mlk],
                        [
                            'if',
                            ['!=', ['load-acq', i64, ['i64->ptr', target], 88], 0],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', target], 192, 2],
                                [
                                    'let',
                                    [[tc, i64, ['load-acq', i64, ['i64->ptr', target], 32]]],
                                    [
                                        'if',
                                        ['!=', tc, 0],
                                        [
                                            'let',
                                            [[job, i64, ['load-acq', i64, ['i64->ptr', ['+', tc, 122984]], 0]]],
                                            [
                                                'if',
                                                ['!=', job, 0],
                                                [
                                                    'let',
                                                    [[child_pid, i64, ['load-acq', i64, ['i64->ptr', job], 120]]],
                                                    ['if', ['>', child_pid, 1], ['sys-void', kill, child_pid, 9]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                ['set!', marked, 1],
                                ['set!', widx, ['load-acq', i64, ['i64->ptr', target], 8]],
                                [
                                    'if',
                                    ['>=', widx, 0],
                                    [
                                        while,
                                        ['==', 1, 1],
                                        ['set!', w, ['+', warr, ['*', widx, 192]]],
                                        ['call-void', "rt_spin_lock", w],
                                        [
                                            'let',
                                            [[widx2, i64, ['load-acq', i64, ['i64->ptr', target], 8]]],
                                            [
                                                'if',
                                                ['==', widx2, widx],
                                                [
                                                    progn,
                                                    [
                                                        'if',
                                                        ['==', [load, i64, ['i64->ptr', target], 16], 4],
                                                        [
                                                            'let-mv',
                                                            [['_old_fe', i64], [fe_ok, b1]],
                                                            [cas, i64, ['i64->ptr', target], 16, 4, 0],
                                                            [
                                                                'if',
                                                                fe_ok,
                                                                [
                                                                    progn,
                                                                    ['call-void', "rt_acr_timer_remove_locked", w, target],
                                                                    [store, i64, ['i64->ptr', target], 128, 0],
                                                                    ['call-void', "rt_acr_runq_push_locked", w, target],
                                                                    ['set!', pushed, 1],
                                                                    ['set!', need_wake, [call, "rt_acr_claim_worker_wake_ex", w]]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    ['call-void', "rt_spin_unlock", w],
                                                    [break]
                                                ],
                                                [progn, ['call-void', "rt_spin_unlock", w], ['set!', widx, widx2], ['if', ['<', widx, 0], [break]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['call-void', "rt_spin_unlock", mlk],
                        [
                            'if',
                            ['!=', need_wake, 0],
                            ['call-void', "rt_acr_signal_worker", w, need_wake],
                            ['if', ['!=', pushed, 0], ['call-void', "rt_acr_wake_sleeping_peer", w]]
                        ],
                        ['if', ['!=', marked, 0], ['call-void', "rt_acr_reactor_cancel_actor", target]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_otp_deliver_exit_sym",
            [[dst_act, i64], [raw_pid, i64], [kind, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[enc, i64, [call, "rt_w2p_msg_alloc", 0]]],
                ['if', ['==', enc, 0], [ret]],
                [
                    'let',
                    [[p, ptr, ['i64->ptr', ['+', enc, 24]]], [plen, i64, 33]],
                    [store, i8, p, 0, [trunc, i8, 5]],
                    [store, i8, p, 1, [trunc, i8, 4]],
                    [store, i32, p, 2, [trunc, i32, 4]],
                    [store, i8, p, 6, [trunc, i8, 101]],
                    [store, i8, p, 7, [trunc, i8, 120]],
                    [store, i8, p, 8, [trunc, i8, 105]],
                    [store, i8, p, 9, [trunc, i8, 116]],
                    [store, i8, p, 10, [trunc, i8, 5]],
                    [store, i8, p, 11, [trunc, i8, 8]],
                    [store, i64, p, 12, raw_pid],
                    [store, i8, p, 20, [trunc, i8, 5]],
                    [store, i8, p, 21, [trunc, i8, 4]],
                    [
                        'if',
                        ['==', kind, 0],
                        [
                            progn,
                            [store, i32, p, 22, [trunc, i32, 6]],
                            [store, i8, p, 26, [trunc, i8, 110]],
                            [store, i8, p, 27, [trunc, i8, 111]],
                            [store, i8, p, 28, [trunc, i8, 114]],
                            [store, i8, p, 29, [trunc, i8, 109]],
                            [store, i8, p, 30, [trunc, i8, 97]],
                            [store, i8, p, 31, [trunc, i8, 108]],
                            [store, i8, p, 32, [trunc, i8, 0]],
                            ['set!', plen, 33]
                        ],
                        [
                            'if',
                            ['==', kind, 3],
                            [
                                progn,
                                [store, i32, p, 22, [trunc, i32, 6]],
                                [store, i8, p, 26, [trunc, i8, 110]],
                                [store, i8, p, 27, [trunc, i8, 111]],
                                [store, i8, p, 28, [trunc, i8, 112]],
                                [store, i8, p, 29, [trunc, i8, 114]],
                                [store, i8, p, 30, [trunc, i8, 111]],
                                [store, i8, p, 31, [trunc, i8, 99]],
                                [store, i8, p, 32, [trunc, i8, 0]],
                                ['set!', plen, 33]
                            ],
                            [
                                progn,
                                [store, i32, p, 22, [trunc, i32, 5]],
                                [store, i8, p, 26, [trunc, i8, 101]],
                                [store, i8, p, 27, [trunc, i8, 114]],
                                [store, i8, p, 28, [trunc, i8, 114]],
                                [store, i8, p, 29, [trunc, i8, 111]],
                                [store, i8, p, 30, [trunc, i8, 114]],
                                [store, i8, p, 31, [trunc, i8, 0]],
                                ['set!', plen, 32]
                            ]
                        ]
                    ],
                    [store, i64, ['i64->ptr', enc], 16, plen],
                    [
                        'if',
                        ['<=', [call, "rt_acr_deliver_msg", dst_act, enc, 0], 0],
                        ['call-void', "rt_w2p_msg_free", enc]
                    ]
                ]
            ]
        ]
    ].

%% Collect local link, unlink, liveness and trap-exit entry points.
% local
xa_acr_links_link_api() ->
    [
        [
            routine,
            "rt_acr_link",
            [[target_pid_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [
                'let',
                [[wp, i64, ['val->i64', target_pid_val]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wp, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', wp, 5]], 0], 248], 72]
                    ],
                    [progn, ['call-void', "rt_fatal_str", [data, "acr_d_msg_not_pid"]], [ret, [nil]]]
                ],
                ['call-void', "rt_w2p_enter_multicore"],
                [
                    'let*',
                    [
                        [self_act, i64, [call, "rt_acr_current_actor"]],
                        [raw_pid, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', target_pid_val], 5]], 8]],
                        [dst_node, i64, [shr, raw_pid, 32]],
                        [dst_local, i64, ['and', raw_pid, 4294967295]],
                        [my_node, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]]
                    ],
                    [
                        'if',
                        ['or', ['==', dst_node, my_node], ['==', dst_node, 0]],
                        [
                            'let',
                            [[target, i64, [call, "rt_acr_tbl_lookup", dst_local]]],
                            [
                                'if',
                                ['==', target, self_act],
                                [progn, ['call-void', "rt_acr_desc_release", target], [ret, ['$alien:sym:true']]]
                            ],
                            [
                                'if',
                                ['!=', target, 0],
                                [
                                    'let',
                                    [[n1, i64, [call, "rt_w2p_mon_alloc"]], [n2, i64, [call, "rt_w2p_mon_alloc"]]],
                                    [
                                        'if',
                                        ['or', ['==', n1, 0], ['==', n2, 0]],
                                        [
                                            progn,
                                            ['if', ['!=', n1, 0], ['call-void', "rt_w2p_mon_free", n1]],
                                            ['if', ['!=', n2, 0], ['call-void', "rt_w2p_mon_free", n2]],
                                            ['call-void', "rt_acr_desc_release", target],
                                            ['call-void', "rt_gc_oom"],
                                            [ret, [nil]]
                                        ]
                                    ],
                                    [
                                        'let*',
                                        [
                                            [lo, i64, ['if', ['u<', self_act, target], self_act, target]],
                                            [hi, i64, ['if', ['u<', self_act, target], target, self_act]],
                                            [lo_lk, i64, ['+', lo, 64]],
                                            [hi_lk, i64, ['+', hi, 64]],
                                            [linked, i64, 0]
                                        ],
                                        ['call-void', "rt_spin_lock", lo_lk],
                                        ['call-void', "rt_spin_lock", hi_lk],
                                        [
                                            'if',
                                            ['!=', ['load-acq', i64, ['i64->ptr', target], 88], 0],
                                            [
                                                progn,
                                                ['set!', linked, 1],
                                                [
                                                    'if',
                                                    ['==', [call, "rt_acr_otp_link_has_locked", self_act, target], 0],
                                                    [
                                                        progn,
                                                        [xadd, i64, ['i64->ptr', self_act], 208, 1],
                                                        [xadd, i64, ['i64->ptr', target], 208, 1],
                                                        [store, i64, ['i64->ptr', n1], 0, target],
                                                        [store, i64, ['i64->ptr', n1], 8, [load, i64, ['i64->ptr', self_act], 176]],
                                                        [store, i64, ['i64->ptr', self_act], 176, n1],
                                                        [store, i64, ['i64->ptr', n2], 0, self_act],
                                                        [store, i64, ['i64->ptr', n2], 8, [load, i64, ['i64->ptr', target], 176]],
                                                        [store, i64, ['i64->ptr', target], 176, n2],
                                                        ['set!', n1, 0],
                                                        ['set!', n2, 0]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        ['call-void', "rt_spin_unlock", hi_lk],
                                        ['call-void', "rt_spin_unlock", lo_lk],
                                        ['if', ['!=', n1, 0], ['call-void', "rt_w2p_mon_free", n1]],
                                        ['if', ['!=', n2, 0], ['call-void', "rt_w2p_mon_free", n2]],
                                        ['call-void', "rt_acr_desc_release", target],
                                        ['if', ['!=', linked, 0], [ret, ['$alien:sym:true']]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', self_act], 184], 0],
                        [
                            progn,
                            ['call-void', "rt_acr_otp_deliver_exit_sym", self_act, raw_pid, 3],
                            [ret, ['$alien:sym:true']]
                        ],
                        [progn, ['call-void', "rt_fatal_str", [data, "acr_d_msg_noproc"]], [ret, [nil]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_unlink",
            [[target_pid_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [
                'let',
                [[wp, i64, ['val->i64', target_pid_val]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wp, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', wp, 5]], 0], 248], 72]
                    ],
                    [progn, ['call-void', "rt_fatal_str", [data, "acr_d_msg_not_pid"]], [ret, [nil]]]
                ],
                ['call-void', "rt_w2p_enter_multicore"],
                [
                    'let*',
                    [
                        [self_act, i64, [call, "rt_acr_current_actor"]],
                        [raw_pid, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', target_pid_val], 5]], 8]],
                        [dst_node, i64, [shr, raw_pid, 32]],
                        [dst_local, i64, ['and', raw_pid, 4294967295]],
                        [my_node, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]]
                    ],
                    [
                        'if',
                        ['or', ['==', dst_node, my_node], ['==', dst_node, 0]],
                        [
                            'let',
                            [[target, i64, [call, "rt_acr_tbl_lookup", dst_local]]],
                            [
                                'if',
                                ['and', ['!=', target, 0], ['!=', target, self_act]],
                                [
                                    'let*',
                                    [
                                        [lo, i64, ['if', ['u<', self_act, target], self_act, target]],
                                        [hi, i64, ['if', ['u<', self_act, target], target, self_act]],
                                        [lo_lk, i64, ['+', lo, 64]],
                                        [hi_lk, i64, ['+', hi, 64]]
                                    ],
                                    ['call-void', "rt_spin_lock", lo_lk],
                                    ['call-void', "rt_spin_lock", hi_lk],
                                    [
                                        'let',
                                        [
                                            ['_r1', i64, [call, "rt_acr_otp_link_remove_locked", self_act, target]],
                                            ['_r2', i64, [call, "rt_acr_otp_link_remove_locked", target, self_act]]
                                        ],
                                        ['call-void', "rt_spin_unlock", hi_lk],
                                        ['call-void', "rt_spin_unlock", lo_lk]
                                    ]
                                ]
                            ],
                            ['if', ['!=', target, 0], ['call-void', "rt_acr_desc_release", target]],
                            [
                                'if',
                                ['!=', target, self_act],
                                [
                                    'let',
                                    [[mlk, i64, ['+', self_act, 64]], [st, i64, 0]],
                                    [
                                        while,
                                        ['==', 1, 1],
                                        ['call-void', "rt_spin_lock", mlk],
                                        ['set!', st, [call, "rt_acr_otp_link_remove_lid_locked", self_act, dst_local]],
                                        ['call-void', "rt_spin_unlock", mlk],
                                        ['if', ['!=', st, 2], [break]],
                                        ['sys-void', sched_yield]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [ret, ['$alien:sym:true']]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_pid_alive",
            [[target_pid_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [
                'let',
                [[wp, i64, ['val->i64', target_pid_val]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wp, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', wp, 5]], 0], 248], 72]
                    ],
                    [progn, ['call-void', "rt_fatal_str", [data, "acr_d_msg_not_pid"]], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [raw_pid, i64, [load, i64, ['i64->ptr', ['-', wp, 5]], 8]],
                        [dst_node, i64, [shr, raw_pid, 32]],
                        [dst_local, i64, ['and', raw_pid, 4294967295]],
                        [my_node, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]]
                    ],
                    ['if', ['and', ['!=', dst_node, my_node], ['!=', dst_node, 0]], [ret, ['$alien:sym:true']]],
                    [
                        'let',
                        [[lf, i64, [call, "rt_acr_tbl_alive_lf", dst_local]]],
                        ['if', ['>=', lf, 0], [ret, ['if', ['!=', lf, 0], ['$alien:sym:true'], [nil]]]]
                    ],
                    [
                        'let',
                        [[target, i64, [call, "rt_acr_tbl_lookup", dst_local]]],
                        ['if', ['==', target, 0], [ret, [nil]]],
                        [
                            'let',
                            [[live, i64, ['load-acq', i64, ['i64->ptr', target], 88]]],
                            ['call-void', "rt_acr_desc_release", target],
                            [ret, ['if', ['!=', live, 0], ['$alien:sym:true'], [nil]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_trap_exit",
            [[flag_val, val]],
            '->',
            [val],
            [
                'let*',
                [
                    [self_act, i64, [call, "rt_acr_current_actor"]],
                    [new_f, i64, ['if', ['==', ['val->i64', flag_val], 7], 0, 1]],
                    [mlk, i64, ['+', self_act, 64]],
                    [prev, i64, 0]
                ],
                ['call-void', "rt_spin_lock", mlk],
                ['set!', prev, [load, i64, ['i64->ptr', self_act], 184]],
                ['store-rel', i64, ['i64->ptr', self_act], 184, new_f],
                ['call-void', "rt_spin_unlock", mlk],
                [ret, ['if', ['!=', prev, 0], ['$alien:sym:true'], [nil]]]
            ]
        ]
    ].

%% Collect the explicit exit-signal entry point and the reaper propagation hook.
% local
xa_acr_links_exit_propagation() ->
    [
        [
            routine,
            "rt_acr_exit_signal",
            [[target_pid_val, val], [reason_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [
                'let',
                [[wp, i64, ['val->i64', target_pid_val]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wp, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', wp, 5]], 0], 248], 72]
                    ],
                    [progn, ['call-void', "rt_fatal_str", [data, "acr_d_msg_not_pid"]], [ret, [nil]]]
                ],
                ['call-void', "rt_w2p_enter_multicore"],
                [
                    'let*',
                    [
                        [pid_keep, val, target_pid_val],
                        [reason_keep, val, reason_val],
                        [kill_sym, val, [call, "rt_b_string_to_symbol", [data, "acr_d_sym_kill"]]],
                        [norm_sym, val, [call, "rt_b_string_to_symbol", [data, "acr_d_sym_normal"]]],
                        [is_kill, i64, ['if', ['==', ['val->i64', reason_keep], ['val->i64', kill_sym]], 1, 0]],
                        [is_norm, i64, ['if', ['==', ['val->i64', reason_keep], ['val->i64', norm_sym]], 1, 0]],
                        [raw_pid, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', pid_keep], 5]], 8]],
                        [dst_node, i64, [shr, raw_pid, 32]],
                        [dst_local, i64, ['and', raw_pid, 4294967295]],
                        [my_node, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]]
                    ],
                    [
                        'let',
                        [[self_act, i64, [call, "rt_acr_current_actor"]]],
                        ['if', ['and', ['!=', dst_node, my_node], ['!=', dst_node, 0]], [ret, ['$alien:sym:true']]],
                        [
                            'let',
                            [[target, i64, [call, "rt_acr_tbl_lookup", dst_local]]],
                            ['if', ['==', target, 0], [ret, ['$alien:sym:true']]],
                            [
                                'if',
                                ['!=', is_kill, 0],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['and', ['==', target, self_act], ['>=', ['load-acq', i64, ['i64->ptr', target], 8], 0]],
                                        [
                                            progn,
                                            ['call-void', "rt_acr_desc_release", target],
                                            ['call-void', "rt_fatal_str", [data, "acr_d_msg_killed"]],
                                            [ret, ['$alien:sym:true']]
                                        ]
                                    ],
                                    ['call-void', "rt_acr_otp_force_exit", target],
                                    ['call-void', "rt_acr_desc_release", target],
                                    [ret, ['$alien:sym:true']]
                                ]
                            ],
                            [
                                'let',
                                [[trap, i64, ['load-acq', i64, ['i64->ptr', target], 184]]],
                                [
                                    'if',
                                    ['==', trap, 0],
                                    [
                                        progn,
                                        [
                                            'if',
                                            ['==', is_norm, 0],
                                            [
                                                progn,
                                                [
                                                    'if',
                                                    ['and', ['==', target, self_act], ['>=', ['load-acq', i64, ['i64->ptr', target], 8], 0]],
                                                    [
                                                        progn,
                                                        ['call-void', "rt_acr_desc_release", target],
                                                        ['call-void', "rt_fatal_str", [data, "acr_d_msg_killed"]],
                                                        [ret, ['$alien:sym:true']]
                                                    ]
                                                ],
                                                ['call-void', "rt_acr_otp_force_exit", target]
                                            ]
                                        ],
                                        ['call-void', "rt_acr_desc_release", target],
                                        [ret, ['$alien:sym:true']]
                                    ]
                                ]
                            ],
                            ['call-void', "rt_acr_desc_release", target],
                            [
                                'let*',
                                [
                                    [sender_pid, val, [call, "rt_acr_self"]],
                                    [exit_sym, val, [call, "rt_b_string_to_symbol", [data, "acr_d_sym_exit"]]],
                                    [tail1, val, [call, "rt_b_cons", reason_keep, [nil]]],
                                    [tail2, val, [call, "rt_b_cons", sender_pid, tail1]],
                                    [msg_val, val, [call, "rt_b_cons", exit_sym, tail2]],
                                    [enc, i64, [call, "rt_wire_encode", msg_val, 256]]
                                ],
                                [
                                    'if',
                                    ['!=', enc, 0],
                                    [
                                        'let',
                                        [[dst, i64, [call, "rt_acr_tbl_lookup", dst_local]], [delivered, i64, 0]],
                                        [
                                            'if',
                                            ['!=', dst, 0],
                                            [
                                                progn,
                                                [
                                                    'if',
                                                    ['!=', ['load-acq', i64, ['i64->ptr', dst], 184], 0],
                                                    ['set!', delivered, [call, "rt_acr_deliver_msg", dst, enc, 0]],
                                                    [
                                                        'if',
                                                        ['==', is_norm, 0],
                                                        [
                                                            'if',
                                                            ['and', ['==', dst, self_act], ['>=', ['load-acq', i64, ['i64->ptr', dst], 8], 0]],
                                                            [
                                                                progn,
                                                                ['call-void', "rt_w2p_msg_free", enc],
                                                                ['set!', enc, 0],
                                                                ['call-void', "rt_acr_desc_release", dst],
                                                                ['call-void', "rt_fatal_str", [data, "acr_d_msg_killed"]],
                                                                [ret, ['$alien:sym:true']]
                                                            ],
                                                            ['call-void', "rt_acr_otp_force_exit", dst]
                                                        ]
                                                    ]
                                                ],
                                                ['call-void', "rt_acr_desc_release", dst]
                                            ]
                                        ],
                                        ['if', ['and', ['!=', enc, 0], ['<=', delivered, 0]], ['call-void', "rt_w2p_msg_free", enc]]
                                    ]
                                ],
                                [ret, ['$alien:sym:true']]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_propagate_links",
            [[dying_act, i64], [is_err, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[mlk, i64, ['+', dying_act, 64]], [links, i64, 0]],
                ['call-void', "rt_spin_lock", mlk],
                ['set!', links, [load, i64, ['i64->ptr', dying_act], 176]],
                [store, i64, ['i64->ptr', dying_act], 176, 0],
                ['call-void', "rt_spin_unlock", mlk],
                ['if', ['==', links, 0], [ret]],
                [
                    'let*',
                    [
                        [nid, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]],
                        [lid, i64, ['and', [load, i64, ['i64->ptr', dying_act], 0], 4294967295]],
                        [raw_pid, i64, ['or', [shl, nid, 32], lid]],
                        [cur, i64, links]
                    ],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            'let',
                            [
                                [peer, i64, ['and', [load, i64, ['i64->ptr', cur], 0], -2]],
                                [nxt, i64, [load, i64, ['i64->ptr', cur], 8]]
                            ],
                            ['call-void', "rt_w2p_mon_free", cur],
                            [
                                'if',
                                ['and', ['!=', peer, 0], ['!=', peer, dying_act]],
                                [
                                    'let',
                                    [[plk, i64, ['+', peer, 64]], [marked, i64, 0], [palive, i64, 0], [ptrap, i64, 0]],
                                    ['call-void', "rt_spin_lock", plk],
                                    ['set!', marked, [call, "rt_acr_otp_link_mark_locked", peer, dying_act]],
                                    ['set!', palive, ['load-acq', i64, ['i64->ptr', peer], 88]],
                                    ['set!', ptrap, ['load-acq', i64, ['i64->ptr', peer], 184]],
                                    ['call-void', "rt_spin_unlock", plk],
                                    [
                                        'if',
                                        ['and', ['!=', marked, 0], ['!=', palive, 0]],
                                        [
                                            'if',
                                            ['!=', ptrap, 0],
                                            ['call-void', "rt_acr_otp_deliver_exit_sym", peer, raw_pid, ['if', ['==', is_err, 0], 0, 1]],
                                            ['if', ['!=', is_err, 0], ['call-void', "rt_acr_otp_force_exit", peer]]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['!=', marked, 0],
                                        [
                                            progn,
                                            ['call-void', "rt_spin_lock", plk],
                                            [
                                                'let',
                                                [['_r', i64, [call, "rt_acr_otp_link_unmark_locked", peer, dying_act]]],
                                                ['call-void', "rt_spin_unlock", plk]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['call-void', "rt_acr_desc_release", peer],
                            ['set!', cur, nxt]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Collect connection lifecycle and outgoing remote-monitor bookkeeping routines.
% local
xa_acr_links_remote_monitor_nodes() ->
    [
        [
            routine,
            "rt_acr_conn_alloc",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "acr_conn_fl_lock"]],
                    [fl, i64, ['sym-addr', "acr_conn_fl_head"]],
                    [n, i64, 0]
                ],
                ['call-void', "rt_spin_lock", lk],
                ['set!', n, [load, i64, ['i64->ptr', fl], 0]],
                ['if', ['!=', n, 0], [store, i64, ['i64->ptr', fl], 0, [load, i64, ['i64->ptr', n], 0]]],
                ['call-void', "rt_spin_unlock", lk],
                ['if', ['==', n, 0], ['set!', n, [call, "rt_perm_alloc_try", 48]]],
                [
                    'if',
                    ['!=', n, 0],
                    [
                        'let',
                        [[np, ptr, ['i64->ptr', n]]],
                        [store, i64, np, 0, 0],
                        ['store-rel', i64, np, 8, -1],
                        ['store-rel', i64, np, 16, 1],
                        [store, i64, np, 24, -1],
                        [store, i64, np, 32, 0],
                        [store, i64, np, 40, 0]
                    ]
                ],
                [ret, n]
            ]
        ],
        [
            routine,
            "rt_acr_conn_release",
            [[conn, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', conn, 0], [ret]],
            [
                'let',
                [[prev, i64, [xadd, i64, ['i64->ptr', conn], 16, -1]]],
                [
                    'if',
                    ['==', prev, 1],
                    [
                        'let',
                        [[lk, i64, ['sym-addr', "acr_conn_fl_lock"]], [fl, i64, ['sym-addr', "acr_conn_fl_head"]]],
                        ['call-void', "rt_spin_lock", lk],
                        [store, i64, ['i64->ptr', conn], 0, [load, i64, ['i64->ptr', fl], 0]],
                        [store, i64, ['i64->ptr', fl], 0, conn],
                        ['call-void', "rt_spin_unlock", lk]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_conn_close",
            [[conn, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', conn, 0], [ret]],
            [
                'let',
                [[old_fd, i64, -1]],
                ['call-void', "rt_spin_lock", conn],
                ['set!', old_fd, ['load-acq', i64, ['i64->ptr', conn], 8]],
                ['store-rel', i64, ['i64->ptr', conn], 8, -1],
                ['call-void', "rt_spin_unlock", conn],
                ['if', ['>=', old_fd, 0], ['sys-void', close, old_fd]]
            ]
        ],
        [
            routine,
            "rt_acr_rmon_alloc",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "acr_rmon_fl_lock"]],
                    [fl, i64, ['sym-addr', "acr_rmon_fl_head"]],
                    [n, i64, 0]
                ],
                ['call-void', "rt_spin_lock", lk],
                ['set!', n, [load, i64, ['i64->ptr', fl], 0]],
                ['if', ['!=', n, 0], [store, i64, ['i64->ptr', fl], 0, [load, i64, ['i64->ptr', n], 0]]],
                ['call-void', "rt_spin_unlock", lk],
                ['if', ['==', n, 0], ['set!', n, [call, "rt_perm_alloc_try", 64]]],
                [ret, n]
            ]
        ],
        [
            routine,
            "rt_acr_rmon_free",
            [[n, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', n, 0], [ret]],
            [
                'let',
                [[lk, i64, ['sym-addr', "acr_rmon_fl_lock"]], [fl, i64, ['sym-addr', "acr_rmon_fl_head"]]],
                ['call-void', "rt_spin_lock", lk],
                [store, i64, ['i64->ptr', n], 0, [load, i64, ['i64->ptr', fl], 0]],
                [store, i64, ['i64->ptr', fl], 0, n],
                ['call-void', "rt_spin_unlock", lk]
            ]
        ],
        [
            routine,
            "rt_acr_rmon_add",
            [
                [ref, i64],
                [watcher_node, i64],
                [watcher_lid, i64],
                [remote_pid, i64],
                [target_node, i64],
                [conn_gen, i64]
            ],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[n, i64, [call, "rt_acr_rmon_alloc"]]],
                ['if', ['==', n, 0], [ret, 0]],
                [
                    'let',
                    [[lk, i64, ['sym-addr', "acr_rmon_lock"]], [hd, i64, ['sym-addr', "acr_rmon_head"]]],
                    [store, i64, ['i64->ptr', n], 8, ref],
                    [store, i64, ['i64->ptr', n], 16, watcher_lid],
                    [store, i64, ['i64->ptr', n], 24, remote_pid],
                    [store, i64, ['i64->ptr', n], 32, target_node],
                    [store, i64, ['i64->ptr', n], 40, conn_gen],
                    [store, i64, ['i64->ptr', n], 48, watcher_node],
                    [store, i64, ['i64->ptr', n], 56, 0],
                    ['call-void', "rt_spin_lock", lk],
                    [store, i64, ['i64->ptr', n], 0, [load, i64, ['i64->ptr', hd], 0]],
                    ['store-rel', i64, ['i64->ptr', hd], 0, n],
                    ['call-void', "rt_spin_unlock", lk],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_rmon_take_node",
            [[ref, i64], [req_owner, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[lk, i64, ['sym-addr', "acr_rmon_lock"]], [hd, i64, ['sym-addr', "acr_rmon_head"]], [node, i64, 0]],
                ['call-void', "rt_spin_lock", lk],
                [
                    'let',
                    [[cur, i64, [load, i64, ['i64->ptr', hd], 0]], [prev, i64, 0]],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                            [
                                'if',
                                [
                                    'and',
                                    ['==', [load, i64, ['i64->ptr', cur], 8], ref],
                                    ['or', ['==', req_owner, 0], ['==', [load, i64, ['i64->ptr', cur], 16], req_owner]]
                                ],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['==', prev, 0],
                                        ['store-rel', i64, ['i64->ptr', hd], 0, nxt],
                                        [store, i64, ['i64->ptr', prev], 0, nxt]
                                    ],
                                    ['set!', node, cur],
                                    [break]
                                ]
                            ],
                            ['set!', prev, cur],
                            ['set!', cur, nxt]
                        ]
                    ]
                ],
                ['call-void', "rt_spin_unlock", lk],
                [ret, node]
            ]
        ]
    ].

%% Collect the encoding and authenticated delivery routines for remote DOWN messages.
% local
xa_acr_links_remote_monitor_delivery() ->
    [
        [
            routine,
            "rt_acr_deliver_rmon_down",
            [[dst_act, i64], [ref, i64], [remote_pid, i64], [reason_code, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[enc, i64, [call, "rt_w2p_msg_alloc", 0]]],
                ['if', ['==', enc, 0], [ret]],
                [
                    'let',
                    [[p, ptr, ['i64->ptr', ['+', enc, 24]]], [plen, i64, 44]],
                    [store, i8, p, 0, [trunc, i8, 5]],
                    [store, i8, p, 1, [trunc, i8, 4]],
                    [store, i32, p, 2, [trunc, i32, 5]],
                    [store, i8, p, 6, [trunc, i8, 58]],
                    [store, i8, p, 7, [trunc, i8, 100]],
                    [store, i8, p, 8, [trunc, i8, 111]],
                    [store, i8, p, 9, [trunc, i8, 119]],
                    [store, i8, p, 10, [trunc, i8, 110]],
                    [store, i8, p, 11, [trunc, i8, 5]],
                    [store, i8, p, 12, [trunc, i8, 1]],
                    [store, i64, p, 13, ref],
                    [store, i8, p, 21, [trunc, i8, 5]],
                    [store, i8, p, 22, [trunc, i8, 8]],
                    [store, i64, p, 23, remote_pid],
                    [store, i8, p, 31, [trunc, i8, 5]],
                    [store, i8, p, 32, [trunc, i8, 4]],
                    [
                        'if',
                        ['==', reason_code, 0],
                        [
                            progn,
                            [store, i32, p, 33, [trunc, i32, 6]],
                            [store, i8, p, 37, [trunc, i8, 110]],
                            [store, i8, p, 38, [trunc, i8, 111]],
                            [store, i8, p, 39, [trunc, i8, 114]],
                            [store, i8, p, 40, [trunc, i8, 109]],
                            [store, i8, p, 41, [trunc, i8, 97]],
                            [store, i8, p, 42, [trunc, i8, 108]],
                            [store, i8, p, 43, [trunc, i8, 0]],
                            ['set!', plen, 44]
                        ],
                        [
                            'if',
                            ['==', reason_code, 1],
                            [
                                progn,
                                [store, i32, p, 33, [trunc, i32, 5]],
                                [store, i8, p, 37, [trunc, i8, 101]],
                                [store, i8, p, 38, [trunc, i8, 114]],
                                [store, i8, p, 39, [trunc, i8, 114]],
                                [store, i8, p, 40, [trunc, i8, 111]],
                                [store, i8, p, 41, [trunc, i8, 114]],
                                [store, i8, p, 42, [trunc, i8, 0]],
                                ['set!', plen, 43]
                            ],
                            [
                                'if',
                                ['==', reason_code, 2],
                                [
                                    progn,
                                    [store, i32, p, 33, [trunc, i32, 6]],
                                    [store, i8, p, 37, [trunc, i8, 110]],
                                    [store, i8, p, 38, [trunc, i8, 111]],
                                    [store, i8, p, 39, [trunc, i8, 112]],
                                    [store, i8, p, 40, [trunc, i8, 114]],
                                    [store, i8, p, 41, [trunc, i8, 111]],
                                    [store, i8, p, 42, [trunc, i8, 99]],
                                    [store, i8, p, 43, [trunc, i8, 0]],
                                    ['set!', plen, 44]
                                ],
                                [
                                    progn,
                                    [store, i32, p, 33, [trunc, i32, 13]],
                                    [store, i8, p, 37, [trunc, i8, 58]],
                                    [store, i8, p, 38, [trunc, i8, 110]],
                                    [store, i8, p, 39, [trunc, i8, 111]],
                                    [store, i8, p, 40, [trunc, i8, 99]],
                                    [store, i8, p, 41, [trunc, i8, 111]],
                                    [store, i8, p, 42, [trunc, i8, 110]],
                                    [store, i8, p, 43, [trunc, i8, 110]],
                                    [store, i8, p, 44, [trunc, i8, 101]],
                                    [store, i8, p, 45, [trunc, i8, 99]],
                                    [store, i8, p, 46, [trunc, i8, 116]],
                                    [store, i8, p, 47, [trunc, i8, 105]],
                                    [store, i8, p, 48, [trunc, i8, 111]],
                                    [store, i8, p, 49, [trunc, i8, 110]],
                                    [store, i8, p, 50, [trunc, i8, 0]],
                                    ['set!', plen, 51]
                                ]
                            ]
                        ]
                    ],
                    [store, i64, ['i64->ptr', enc], 16, plen],
                    [
                        'if',
                        ['<=', [call, "rt_acr_deliver_msg", dst_act, enc, 0], 0],
                        ['call-void', "rt_w2p_msg_free", enc]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_rmon_handle_down",
            [[peer_node, i64], [conn_gen, i64], [ref, i64], [remote_pid, i64], [reason_code, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['or', ['<', reason_code, 0], ['>', reason_code, 3], ['!=', [shr, remote_pid, 32], peer_node]],
                [ret]
            ],
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "acr_rmon_lock"]],
                    [hd, i64, ['sym-addr', "acr_rmon_head"]],
                    [wl, i64, 0],
                    [node, i64, 0]
                ],
                ['call-void', "rt_spin_lock", lk],
                [
                    'let',
                    [[cur, i64, [load, i64, ['i64->ptr', hd], 0]], [prev, i64, 0]],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]], [cp, ptr, ['i64->ptr', cur]]],
                            [
                                'if',
                                [
                                    'and',
                                    ['==', [load, i64, cp, 8], ref],
                                    ['==', [load, i64, cp, 24], remote_pid],
                                    ['==', [load, i64, cp, 32], peer_node],
                                    ['==', [load, i64, cp, 40], conn_gen]
                                ],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['==', prev, 0],
                                        ['store-rel', i64, ['i64->ptr', hd], 0, nxt],
                                        [store, i64, ['i64->ptr', prev], 0, nxt]
                                    ],
                                    ['set!', wl, [load, i64, cp, 16]],
                                    ['set!', node, cur],
                                    [break]
                                ]
                            ],
                            ['set!', prev, cur],
                            ['set!', cur, nxt]
                        ]
                    ]
                ],
                ['call-void', "rt_spin_unlock", lk],
                [
                    'if',
                    ['!=', node, 0],
                    [
                        progn,
                        ['call-void', "rt_acr_rmon_free", node],
                        [
                            'let',
                            [[wact, i64, [call, "rt_acr_tbl_lookup", wl]]],
                            [
                                'if',
                                ['!=', wact, 0],
                                [
                                    progn,
                                    ['call-void', "rt_acr_deliver_rmon_down", wact, ref, remote_pid, reason_code],
                                    ['call-void', "rt_acr_desc_release", wact]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Collect generation-scoped remote-monitor cleanup and incoming watcher allocation.
% local
xa_acr_links_remote_monitor_cleanup() ->
    [
        [
            routine,
            "rt_acr_rmon_flush_node_gen",
            [[peer_node, i64], [conn_gen, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_rmon_head"]], 0], 0], [ret]],
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "acr_rmon_lock"]],
                    [hd, i64, ['sym-addr', "acr_rmon_head"]],
                    [detached, i64, 0]
                ],
                ['call-void', "rt_spin_lock", lk],
                [
                    'let',
                    [[cur, i64, [load, i64, ['i64->ptr', hd], 0]], [prev, i64, 0]],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                            [
                                'if',
                                [
                                    'and',
                                    ['==', [load, i64, ['i64->ptr', cur], 32], peer_node],
                                    ['==', [load, i64, ['i64->ptr', cur], 40], conn_gen]
                                ],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['==', prev, 0],
                                        ['store-rel', i64, ['i64->ptr', hd], 0, nxt],
                                        [store, i64, ['i64->ptr', prev], 0, nxt]
                                    ],
                                    [store, i64, ['i64->ptr', cur], 0, detached],
                                    ['set!', detached, cur]
                                ],
                                ['set!', prev, cur]
                            ],
                            ['set!', cur, nxt]
                        ]
                    ]
                ],
                ['call-void', "rt_spin_unlock", lk],
                [
                    'let',
                    [[c, i64, detached]],
                    [
                        while,
                        ['!=', c, 0],
                        [
                            'let',
                            [
                                [nxt, i64, [load, i64, ['i64->ptr', c], 0]],
                                [ref, i64, [load, i64, ['i64->ptr', c], 8]],
                                [wl, i64, [load, i64, ['i64->ptr', c], 16]],
                                [rp, i64, [load, i64, ['i64->ptr', c], 24]]
                            ],
                            ['call-void', "rt_acr_rmon_free", c],
                            [
                                'let',
                                [[wact, i64, [call, "rt_acr_tbl_lookup", wl]]],
                                [
                                    'if',
                                    ['!=', wact, 0],
                                    [
                                        progn,
                                        ['call-void', "rt_acr_deliver_rmon_down", wact, ref, rp, 3],
                                        ['call-void', "rt_acr_desc_release", wact]
                                    ]
                                ]
                            ],
                            ['set!', c, nxt]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_rmon_purge_watcher",
            [[watcher_lid, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "acr_rmon_lock"]],
                    [hd, i64, ['sym-addr', "acr_rmon_head"]],
                    [detached, i64, 0]
                ],
                ['call-void', "rt_spin_lock", lk],
                [
                    'let',
                    [[cur, i64, [load, i64, ['i64->ptr', hd], 0]], [prev, i64, 0]],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                            [
                                'if',
                                ['==', [load, i64, ['i64->ptr', cur], 16], watcher_lid],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['==', prev, 0],
                                        ['store-rel', i64, ['i64->ptr', hd], 0, nxt],
                                        [store, i64, ['i64->ptr', prev], 0, nxt]
                                    ],
                                    [store, i64, ['i64->ptr', cur], 0, detached],
                                    ['set!', detached, cur]
                                ],
                                ['set!', prev, cur]
                            ],
                            ['set!', cur, nxt]
                        ]
                    ]
                ],
                ['call-void', "rt_spin_unlock", lk],
                [
                    'let',
                    [[c, i64, detached]],
                    [
                        while,
                        ['!=', c, 0],
                        [
                            'let*',
                            [
                                [cp, ptr, ['i64->ptr', c]],
                                [nxt, i64, [load, i64, cp, 0]],
                                [ref, i64, [load, i64, cp, 8]],
                                [rp, i64, [load, i64, cp, 24]],
                                [tn, i64, [load, i64, cp, 32]],
                                [cgen, i64, [load, i64, cp, 40]],
                                [wn, i64, [load, i64, cp, 48]]
                            ],
                            ['call-void', "rt_acr_rmon_free", c],
                            ['call-void', "rt_acr_node_send_demon_async", rp, tn, wn, watcher_lid, ref, cgen],
                            ['set!', c, nxt]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_rwatch_alloc",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "acr_rwatch_fl_lock"]],
                    [fl, i64, ['sym-addr', "acr_rwatch_fl_head"]],
                    [n, i64, 0]
                ],
                ['call-void', "rt_spin_lock", lk],
                ['set!', n, [load, i64, ['i64->ptr', fl], 0]],
                ['if', ['!=', n, 0], [store, i64, ['i64->ptr', fl], 0, [load, i64, ['i64->ptr', n], 0]]],
                ['call-void', "rt_spin_unlock", lk],
                ['if', ['==', n, 0], ['set!', n, [call, "rt_perm_alloc_try", 64]]],
                [ret, n]
            ]
        ],
        [
            routine,
            "rt_acr_rwatch_free",
            [[n, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', n, 0], [ret]],
            [
                'let',
                [[lk, i64, ['sym-addr', "acr_rwatch_fl_lock"]], [fl, i64, ['sym-addr', "acr_rwatch_fl_head"]]],
                ['call-void', "rt_spin_lock", lk],
                [store, i64, ['i64->ptr', n], 0, [load, i64, ['i64->ptr', fl], 0]],
                [store, i64, ['i64->ptr', fl], 0, n],
                ['call-void', "rt_spin_unlock", lk]
            ]
        ]
    ].

%% Collect the operations that attach, remove and purge incoming watchers.
% local
xa_acr_links_remote_watcher_registry() ->
    [
        [
            routine,
            "rt_acr_rwatch_attach",
            [
                [target_lid, i64],
                [remote_pid, i64],
                [watcher_node, i64],
                [watcher_lid, i64],
                [ref, i64],
                [conn, i64]
            ],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', conn, 0], [ret, -1]],
            [
                'let',
                [[target, i64, [call, "rt_acr_tbl_lookup", target_lid]]],
                ['if', ['==', target, 0], [ret, 0]],
                [
                    'let',
                    [[rn, i64, [call, "rt_acr_rwatch_alloc"]]],
                    ['if', ['==', rn, 0], [progn, ['call-void', "rt_acr_desc_release", target], [ret, -1]]],
                    [
                        'let',
                        [[mlk, i64, ['+', target, 64]], [status, i64, 0]],
                        [store, i64, ['i64->ptr', rn], 8, target_lid],
                        [store, i64, ['i64->ptr', rn], 16, remote_pid],
                        [store, i64, ['i64->ptr', rn], 24, watcher_node],
                        [store, i64, ['i64->ptr', rn], 32, watcher_lid],
                        [store, i64, ['i64->ptr', rn], 40, ref],
                        [store, i64, ['i64->ptr', rn], 48, conn],
                        [store, i64, ['i64->ptr', rn], 56, 0],
                        ['call-void', "rt_spin_lock", mlk],
                        [
                            'if',
                            ['!=', ['load-acq', i64, ['i64->ptr', target], 88], 0],
                            [
                                'let',
                                [
                                    [rlk, i64, ['sym-addr', "acr_rwatch_lock"]],
                                    [rhd, i64, ['sym-addr', "acr_rwatch_head"]],
                                    [dup, i64, 0]
                                ],
                                ['call-void', "rt_spin_lock", rlk],
                                [
                                    'let',
                                    [[cur, i64, [load, i64, ['i64->ptr', rhd], 0]]],
                                    [
                                        while,
                                        ['!=', cur, 0],
                                        [
                                            'let',
                                            [[cp, ptr, ['i64->ptr', cur]]],
                                            [
                                                'if',
                                                [
                                                    'and',
                                                    ['==', [load, i64, cp, 24], watcher_node],
                                                    ['==', [load, i64, cp, 32], watcher_lid],
                                                    ['==', [load, i64, cp, 40], ref]
                                                ],
                                                [progn, ['set!', dup, 1], [break]]
                                            ]
                                        ],
                                        ['set!', cur, [load, i64, ['i64->ptr', cur], 0]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['!=', dup, 0],
                                    ['set!', status, 2],
                                    [
                                        'let',
                                        [
                                            [gcnt, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_rwatch_cnt"]], 0]],
                                            [ccnt, i64, [load, i64, ['i64->ptr', conn], 32]]
                                        ],
                                        [
                                            'if',
                                            ['or', ['>=', ccnt, 4096], ['>=', gcnt, 16384]],
                                            ['set!', status, -1],
                                            [
                                                progn,
                                                [xadd, i64, ['i64->ptr', conn], 16, 1],
                                                [store, i64, ['i64->ptr', conn], 32, ['+', ccnt, 1]],
                                                [store, i64, ['i64->ptr', rn], 0, [load, i64, ['i64->ptr', rhd], 0]],
                                                ['store-rel', i64, ['i64->ptr', rhd], 0, rn],
                                                [xadd, i64, ['i64->ptr', ['sym-addr', "acr_rwatch_cnt"]], 0, 1],
                                                ['set!', status, 1]
                                            ]
                                        ]
                                    ]
                                ],
                                ['call-void', "rt_spin_unlock", rlk]
                            ]
                        ],
                        ['call-void', "rt_spin_unlock", mlk],
                        ['call-void', "rt_acr_desc_release", target],
                        ['if', ['!=', status, 1], ['call-void', "rt_acr_rwatch_free", rn]],
                        [ret, status]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_rwatch_remove",
            [[conn, i64], [target_lid, i64], [watcher_node, i64], [watcher_lid, i64], [ref, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                [
                    'or',
                    ['==', conn, 0],
                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_rwatch_cnt"]], 0], 0]
                ],
                [ret]
            ],
            [
                'let',
                [
                    [rlk, i64, ['sym-addr', "acr_rwatch_lock"]],
                    [rhd, i64, ['sym-addr', "acr_rwatch_head"]],
                    [found, i64, 0]
                ],
                ['call-void', "rt_spin_lock", rlk],
                [
                    'let',
                    [[cur, i64, [load, i64, ['i64->ptr', rhd], 0]], [prev, i64, 0]],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]], [cp, ptr, ['i64->ptr', cur]]],
                            [
                                'if',
                                [
                                    'and',
                                    ['==', [load, i64, cp, 48], conn],
                                    ['==', [load, i64, cp, 8], target_lid],
                                    ['==', [load, i64, cp, 24], watcher_node],
                                    ['==', [load, i64, cp, 32], watcher_lid],
                                    ['==', [load, i64, cp, 40], ref]
                                ],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['==', prev, 0],
                                        ['store-rel', i64, ['i64->ptr', rhd], 0, nxt],
                                        [store, i64, ['i64->ptr', prev], 0, nxt]
                                    ],
                                    [store, i64, ['i64->ptr', conn], 32, ['-', [load, i64, ['i64->ptr', conn], 32], 1]],
                                    [xadd, i64, ['i64->ptr', ['sym-addr', "acr_rwatch_cnt"]], 0, -1],
                                    ['set!', found, cur],
                                    [break]
                                ]
                            ],
                            ['set!', prev, cur],
                            ['set!', cur, nxt]
                        ]
                    ]
                ],
                ['call-void', "rt_spin_unlock", rlk],
                [
                    'if',
                    ['!=', found, 0],
                    [progn, ['call-void', "rt_acr_rwatch_free", found], ['call-void', "rt_acr_conn_release", conn]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_rwatch_purge_conn",
            [[conn, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                [
                    'or',
                    ['==', conn, 0],
                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_rwatch_cnt"]], 0], 0]
                ],
                [ret]
            ],
            [
                'let',
                [
                    [rlk, i64, ['sym-addr', "acr_rwatch_lock"]],
                    [rhd, i64, ['sym-addr', "acr_rwatch_head"]],
                    [detached, i64, 0],
                    [removed, i64, 0]
                ],
                ['call-void', "rt_spin_lock", rlk],
                [
                    'let',
                    [[cur, i64, [load, i64, ['i64->ptr', rhd], 0]], [prev, i64, 0]],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                            [
                                'if',
                                ['==', [load, i64, ['i64->ptr', cur], 48], conn],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['==', prev, 0],
                                        ['store-rel', i64, ['i64->ptr', rhd], 0, nxt],
                                        [store, i64, ['i64->ptr', prev], 0, nxt]
                                    ],
                                    [store, i64, ['i64->ptr', cur], 0, detached],
                                    ['set!', detached, cur],
                                    ['set!', removed, ['+', removed, 1]]
                                ],
                                ['set!', prev, cur]
                            ],
                            ['set!', cur, nxt]
                        ]
                    ]
                ],
                [
                    'if',
                    ['>', removed, 0],
                    [
                        progn,
                        [store, i64, ['i64->ptr', conn], 32, ['-', [load, i64, ['i64->ptr', conn], 32], removed]],
                        [xadd, i64, ['i64->ptr', ['sym-addr', "acr_rwatch_cnt"]], 0, ['-', 0, removed]]
                    ]
                ],
                ['call-void', "rt_spin_unlock", rlk],
                [
                    'let',
                    [[c, i64, detached]],
                    [
                        while,
                        ['!=', c, 0],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', c], 0]]],
                            ['call-void', "rt_acr_rwatch_free", c],
                            ['call-void', "rt_acr_conn_release", conn],
                            ['set!', c, nxt]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Collect the reaper notification and outgoing demonitor routines.
% local
xa_acr_links_remote_watch_exit() ->
    [
        [
            routine,
            "rt_acr_rwatch_on_exit",
            [[target_lid, i64], [is_err, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [rlk, i64, ['sym-addr', "acr_rwatch_lock"]],
                    [rhd, i64, ['sym-addr', "acr_rwatch_head"]],
                    [detached, i64, 0],
                    [removed, i64, 0]
                ],
                ['call-void', "rt_spin_lock", rlk],
                [
                    'let',
                    [[cur, i64, [load, i64, ['i64->ptr', rhd], 0]], [prev, i64, 0]],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                            [
                                'if',
                                ['==', [load, i64, ['i64->ptr', cur], 8], target_lid],
                                [
                                    'let',
                                    [[cn, i64, [load, i64, ['i64->ptr', cur], 48]]],
                                    [
                                        'if',
                                        ['==', prev, 0],
                                        ['store-rel', i64, ['i64->ptr', rhd], 0, nxt],
                                        [store, i64, ['i64->ptr', prev], 0, nxt]
                                    ],
                                    [
                                        'if',
                                        ['!=', cn, 0],
                                        [store, i64, ['i64->ptr', cn], 32, ['-', [load, i64, ['i64->ptr', cn], 32], 1]]
                                    ],
                                    [store, i64, ['i64->ptr', cur], 0, detached],
                                    ['set!', detached, cur],
                                    ['set!', removed, ['+', removed, 1]]
                                ],
                                ['set!', prev, cur]
                            ],
                            ['set!', cur, nxt]
                        ]
                    ]
                ],
                [
                    'if',
                    ['>', removed, 0],
                    [xadd, i64, ['i64->ptr', ['sym-addr', "acr_rwatch_cnt"]], 0, ['-', 0, removed]]
                ],
                ['call-void', "rt_spin_unlock", rlk],
                [
                    'let',
                    [[c, i64, detached], [rc, i64, ['if', ['==', is_err, 0], 0, 1]]],
                    [
                        while,
                        ['!=', c, 0],
                        [
                            'let*',
                            [
                                [nxt, i64, [load, i64, ['i64->ptr', c], 0]],
                                [rpid, i64, [load, i64, ['i64->ptr', c], 16]],
                                [wl, i64, [load, i64, ['i64->ptr', c], 32]],
                                [ref, i64, [load, i64, ['i64->ptr', c], 40]],
                                [conn, i64, [load, i64, ['i64->ptr', c], 48]]
                            ],
                            ['call-void', "rt_acr_rwatch_free", c],
                            ['call-void', "rt_acr_node_send_down_async", conn, rpid, wl, ref, rc],
                            ['set!', c, nxt]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_demonitor",
            [[ref_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [
                'let',
                [[w, i64, ['val->i64', ref_val]]],
                ['if', ['!=', ['and', w, 7], 0], [ret, ['$alien:sym:true']]],
                [
                    'let',
                    [[ref, i64, [sar, w, 3]]],
                    ['if', ['<=', ref, 0], [ret, ['$alien:sym:true']]],
                    ['call-void', "rt_w2p_enter_multicore"],
                    [
                        'let*',
                        [
                            [self_act, i64, [call, "rt_acr_current_actor"]],
                            [my_lid, i64, ['and', [load, i64, ['i64->ptr', self_act], 0], 4294967295]],
                            [node, i64, [call, "rt_acr_rmon_take_node", ref, my_lid]]
                        ],
                        [
                            'if',
                            ['!=', node, 0],
                            [
                                'let*',
                                [
                                    [np, ptr, ['i64->ptr', node]],
                                    [rpid, i64, [load, i64, np, 24]],
                                    [tn, i64, [load, i64, np, 32]],
                                    [cgen, i64, [load, i64, np, 40]],
                                    [wn, i64, [load, i64, np, 48]]
                                ],
                                ['call-void', "rt_acr_rmon_free", node],
                                ['call-void', "rt_acr_node_send_demon_async", rpid, tn, wn, my_lid, ref, cgen]
                            ]
                        ],
                        [ret, ['$alien:sym:true']]
                    ]
                ]
            ]
        ]
    ].

%% Return the ACR supervision and remote-monitor runtime routines in manifest order.
xa_acr_links_routines() ->
    xa_append_fast(
        xa_acr_links_link_nodes(),
        xa_append_fast(
            xa_acr_links_exit_delivery(),
            xa_append_fast(
                xa_acr_links_link_api(),
                xa_append_fast(
                    xa_acr_links_exit_propagation(),
                    xa_append_fast(
                        xa_acr_links_remote_monitor_nodes(),
                        xa_append_fast(
                            xa_acr_links_remote_monitor_delivery(),
                            xa_append_fast(
                                xa_acr_links_remote_monitor_cleanup(),
                                xa_append_fast(xa_acr_links_remote_watcher_registry(), xa_acr_links_remote_watch_exit())
                            )
                        )
                    )
                )
            )
        )
    ).

%% Return the exact signature allowlist matching every (routine ...) in xa-acr-links-routines.
xa_acr_links_expected_sigs() ->
    [
        ["rt_acr_otp_link_has_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_otp_link_remove_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_otp_link_remove_lid_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_otp_link_mark_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_otp_link_unmark_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_otp_force_exit", ["i64"], nil],
        ["rt_acr_otp_deliver_exit_sym", ["i64", "i64", "i64"], nil],
        ["rt_acr_link", ["val"], ["val"]],
        ["rt_acr_unlink", ["val"], ["val"]],
        ["rt_acr_pid_alive", ["val"], ["val"]],
        ["rt_acr_trap_exit", ["val"], ["val"]],
        ["rt_acr_exit_signal", ["val", "val"], ["val"]],
        ["rt_acr_propagate_links", ["i64", "i64"], nil],
        ["rt_acr_conn_alloc", nil, ["i64"]],
        ["rt_acr_conn_release", ["i64"], nil],
        ["rt_acr_conn_close", ["i64"], nil],
        ["rt_acr_rmon_alloc", nil, ["i64"]],
        ["rt_acr_rmon_free", ["i64"], nil],
        ["rt_acr_rmon_add", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_rmon_take_node", ["i64", "i64"], ["i64"]],
        ["rt_acr_deliver_rmon_down", ["i64", "i64", "i64", "i64"], nil],
        ["rt_acr_rmon_handle_down", ["i64", "i64", "i64", "i64", "i64"], nil],
        ["rt_acr_rmon_flush_node_gen", ["i64", "i64"], nil],
        ["rt_acr_rmon_purge_watcher", ["i64"], nil],
        ["rt_acr_rwatch_alloc", nil, ["i64"]],
        ["rt_acr_rwatch_free", ["i64"], nil],
        ["rt_acr_rwatch_attach", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_rwatch_remove", ["i64", "i64", "i64", "i64", "i64"], nil],
        ["rt_acr_rwatch_purge_conn", ["i64"], nil],
        ["rt_acr_rwatch_on_exit", ["i64", "i64"], nil],
        ["rt_acr_demonitor", ["val"], ["val"]]
    ].


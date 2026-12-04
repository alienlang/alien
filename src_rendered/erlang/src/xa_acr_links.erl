% [Alien pure view (erlang) | 3 fns, 0 structs | 0 effectful]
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

%% Return Alien-S v2 runtime routines implementing actor links, trap-exit, exit signals,
%% and reap-time link propagation.
xa_acr_links_routines() ->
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
                        [[mlk, i64, ['+', target, 64]], [w, i64, 0], [need_wake, i64, 0], [marked, i64, 0]],
                        ['call-void', "rt_spin_lock", mlk],
                        [
                            'if',
                            ['!=', ['load-acq', i64, ['i64->ptr', target], 88], 0],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', target], 192, 2],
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
                                                            progn,
                                                            [store, i64, ['i64->ptr', target], 16, 0],
                                                            [store, i64, ['i64->ptr', target], 128, 0],
                                                            ['call-void', "rt_acr_runq_push_locked", w, target],
                                                            ['set!', need_wake, [call, "rt_acr_claim_worker_wake", w]]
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
                        ['if', ['!=', need_wake, 0], ['sys-void', futex, ['+', w, 32], 129, 1, 0, 0, 0]],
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
        ],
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
                        ['==', dst_node, my_node],
                        [
                            'let',
                            [[target, i64, [call, "rt_acr_tbl_lookup", dst_local]]],
                            [
                                'if',
                                ['==', target, self_act],
                                [progn, ['call-void', "rt_acr_desc_release", target], [ret, [true]]]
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
                                        ['if', ['!=', linked, 0], [ret, [true]]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', self_act], 184], 0],
                        [progn, ['call-void', "rt_acr_otp_deliver_exit_sym", self_act, raw_pid, 3], [ret, [true]]],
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
                        ['==', dst_node, my_node],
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
                            ['if', ['!=', target, 0], ['call-void', "rt_acr_desc_release", target]]
                        ]
                    ],
                    [ret, [true]]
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
                [ret, ['if', ['!=', prev, 0], [true], [nil]]]
            ]
        ],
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
                        ['if', ['!=', dst_node, my_node], [ret, [true]]],
                        [
                            'let',
                            [[target, i64, [call, "rt_acr_tbl_lookup", dst_local]]],
                            ['if', ['==', target, 0], [ret, [true]]],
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
                                            [ret, [true]]
                                        ]
                                    ],
                                    ['call-void', "rt_acr_otp_force_exit", target],
                                    ['call-void', "rt_acr_desc_release", target],
                                    [ret, [true]]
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
                                                        [ret, [true]]
                                                    ]
                                                ],
                                                ['call-void', "rt_acr_otp_force_exit", target]
                                            ]
                                        ],
                                        ['call-void', "rt_acr_desc_release", target],
                                        [ret, [true]]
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
                                                                [ret, [true]]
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
                                [ret, [true]]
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
                            [[peer, i64, [load, i64, ['i64->ptr', cur], 0]], [nxt, i64, [load, i64, ['i64->ptr', cur], 8]]],
                            ['call-void', "rt_w2p_mon_free", cur],
                            [
                                'if',
                                ['and', ['!=', peer, 0], ['!=', peer, dying_act]],
                                [
                                    'let',
                                    [[plk, i64, ['+', peer, 64]], [removed, i64, 0], [palive, i64, 0], [ptrap, i64, 0]],
                                    ['call-void', "rt_spin_lock", plk],
                                    ['set!', removed, [call, "rt_acr_otp_link_remove_locked", peer, dying_act]],
                                    ['set!', palive, ['load-acq', i64, ['i64->ptr', peer], 88]],
                                    ['set!', ptrap, ['load-acq', i64, ['i64->ptr', peer], 184]],
                                    ['call-void', "rt_spin_unlock", plk],
                                    [
                                        'if',
                                        ['and', ['!=', removed, 0], ['!=', palive, 0]],
                                        [
                                            'if',
                                            ['!=', ptrap, 0],
                                            ['call-void', "rt_acr_otp_deliver_exit_sym", peer, raw_pid, ['if', ['==', is_err, 0], 0, 1]],
                                            ['if', ['!=', is_err, 0], ['call-void', "rt_acr_otp_force_exit", peer]]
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

%% Return the exact signature allowlist matching every (routine ...) in xa-acr-links-routines.
xa_acr_links_expected_sigs() ->
    [
        ["rt_acr_otp_link_has_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_otp_link_remove_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_otp_force_exit", ["i64"], nil],
        ["rt_acr_otp_deliver_exit_sym", ["i64", "i64", "i64"], nil],
        ["rt_acr_link", ["val"], ["val"]],
        ["rt_acr_unlink", ["val"], ["val"]],
        ["rt_acr_trap_exit", ["val"], ["val"]],
        ["rt_acr_exit_signal", ["val", "val"], ["val"]],
        ["rt_acr_propagate_links", ["i64", "i64"], nil]
    ].


% [Alien pure view (erlang) | 32 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w2p_rev_prepend/2, xa_air_rt_w2p_append/2, xa_air_rt_w2p_concat_rev/2, xa_air_rt_w2p_concat/1, xa_air_rt_w2p_lc256_rev/2, xa_air_rt_w2p_mask8_entry_rev/3, xa_air_rt_w2p_mask8_rev/2, xa_air_rt_w2p_data/0, xa_air_rt_w2p_lock_codec_routines/0, xa_air_rt_w2p_lc_binds/3, xa_air_rt_w2p_cls_binds/3, xa_air_rt_w2p_sym_probe/2, xa_air_rt_w2p_cls_miss/3, xa_air_rt_w2p_sym_lookup_short/5, xa_air_rt_w2p_sym_lookup/4, xa_air_rt_w2p_sym_match/2, xa_air_rt_w2p_intern_short_classes/3, xa_air_rt_w2p_intern_ptr_routine/1, xa_air_rt_w2p_intern_str_short_routine/0, xa_air_rt_w2p_srsym_routine/0, xa_air_rt_w2p_intern_long_routine/1, xa_air_rt_w2p_sym_hash_tail/0, xa_air_rt_w2p_sym_hash_let/2, xa_air_rt_w2p_sym_hash_routine/0, xa_air_rt_w2p_intern_xlong_routine/0, xa_air_rt_w2p_intern_xlong_fold_routine/0, xa_air_rt_w2p_sym_routines/0, xa_air_rt_w2p_pool_routines/0, xa_air_rt_w2p_actor_routines/0, xa_air_rt_w2p_tcp_routines/0, xa_air_rt_w2p_pool_grow_routines/0, xa_air_rt_w2p_routines/0]).

%% Stage-0 tail-recursive reverse-prepend helper used to flatten Wave 2 Parallel routine lists.
xa_air_rt_w2p_rev_prepend(Rxs, Acc) ->
    case (Rxs =:= nil orelse Rxs =:= []) of
        true -> Acc;
        false -> xa_air_rt_w2p_rev_prepend(al_cdr(Rxs), al_cons(al_car(Rxs), Acc))
    end.

%% Stage-0 tail-recursive list append preserving element order without stack growth.
xa_air_rt_w2p_append(Xs, Ys) ->
    xa_air_rt_w2p_rev_prepend(lists:reverse(Xs), Ys).

%% Tail-recursively folds a list of routine groups into a single reversed accumulator.
xa_air_rt_w2p_concat_rev(Groups, Acc) ->
    case (Groups =:= nil orelse Groups =:= []) of
        true -> Acc;
        false -> xa_air_rt_w2p_concat_rev(al_cdr(Groups), xa_air_rt_w2p_rev_prepend(al_car(Groups), Acc))
    end.

%% Flattens Wave 2 Parallel routine-group lists in declaration order.
xa_air_rt_w2p_concat(Groups) ->
    lists:reverse(xa_air_rt_w2p_concat_rev(Groups, nil)).

%% Builds the 256-byte ASCII lowercase map rt_intern_buf_ptr folds 1..4-byte names through (A-Z -> a-z, every
%% other byte unchanged, matching rt_w2p_copy_lower) in reverse countdown order.
xa_air_rt_w2p_lc256_rev(I, Acc) ->
    case (I < 0) of
        true -> Acc;
        false ->
            xa_air_rt_w2p_lc256_rev(
                (I - 1),
                al_cons(case ((I < 65) orelse (I > 90)) of
                    true -> I;
                    false -> (I + 32)
                end, Acc)
            )
    end.

%% Appends 8 little-endian mask bytes for one entry of rt_d_w2p_mask8 (low k bytes 255, high 8-k bytes 0).
xa_air_rt_w2p_mask8_entry_rev(K, B, Acc) ->
    case (B < 0) of
        true -> Acc;
        false ->
            xa_air_rt_w2p_mask8_entry_rev(
                K,
                (B - 1),
                al_cons(case (B < K) of
                    true -> 255;
                    false -> 0
                end, Acc)
            )
    end.

%% Builds the 64-byte little-endian u64 mask table rt_d_w2p_mask8[0..7] = (1 << (8*k)) - 1 for branchless 1..7B loads.
xa_air_rt_w2p_mask8_rev(K, Acc) ->
    case (K < 0) of
        true -> Acc;
        false -> xa_air_rt_w2p_mask8_rev((K - 1), xa_air_rt_w2p_mask8_entry_rev(K, 7, Acc))
    end.

%% Public export returning Wave 2 Parallel static (data ...) forms: actor/future/network errors,
%% monitor/result symbols, ALNODE02 handshake tags, /proc or /sys paths, and the symbol-interning lowercase/mask maps.
xa_air_rt_w2p_data() ->
    [[data, "rt_d_w2p_lc256", "raw", xa_air_rt_w2p_lc256_rev(255, nil)] | al_cons([data, "rt_d_w2p_mask8", "raw", xa_air_rt_w2p_mask8_rev(7, nil)], [
    [data, "rt_d_w2p_msg_not_pid", "string", "Expected pid\n"],
    [data, "rt_d_w2p_msg_pid_rng", "string", "make-pid expects node and local ids in 0..4294967295\n"],
    [data, "rt_d_w2p_msg_not_fut", "string", "Expected future\n"],
    [data, "rt_d_w2p_msg_msg_err", "string", "Message encoding/decoding error"],
    [data, "rt_d_w2p_msg_unser", "string", "Unserializable message value\n"],
    [data, "rt_d_w2p_msg_clone_err", "string", "Thread spawn/pool error"],
    [data, "rt_d_w2p_msg_jit_spawn", "string", "spawn is not allowed inside xa-jit-call"],
    [data, "rt_d_w2p_spawn_list", "string", "spawn: expected proper list, got "],
    [data, "rt_d_w2p_msg_net_err", "string", "Actor network error"],
    [data, "rt_d_w2p_msg_sb_fut", "string", "Cannot force pending future inside sandbox"],
    [
        data,
        "rt_d_w2p_msg_cookie",
        "string",
        "node-listen/node-connect require env ALIEN_NODE_COOKIE (shared secret, 16..256 bytes)\n"
    ],
    [
        data,
        "rt_d_w2p_msg_bind",
        "string",
        "ALIEN_NODE_BIND must be a dotted-quad IPv4 address (node-listen binds 127.0.0.1 by default)\n"
    ],
    [
        data,
        "rt_d_w2p_msg_nc_cap",
        "string",
        "node-connect: listener closed or refused the connection (listener at capacity, or not an Alien node); retry later\n"
    ],
    [
        data,
        "rt_d_w2p_msg_nc_to",
        "string",
        "node-connect: timed out waiting for the listener's handshake greeting (not an Alien node, or listener overloaded)\n"
    ],
    [
        data,
        "rt_d_w2p_msg_nc_sh",
        "string",
        "node-connect: truncated handshake greeting (listener closed the connection or timed out mid-greeting; not an Alien node?)\n"
    ],
    [
        data,
        "rt_d_w2p_msg_nc_rst",
        "string",
        "node-connect: network error while reading the listener's handshake greeting (connection reset)\n"
    ],
    [
        data,
        "rt_d_w2p_msg_auth",
        "string",
        "node-connect: peer failed ALIEN_NODE_COOKIE authentication (wrong cookie, not an Alien node, or handshake timeout)\n"
    ],
    [
        data,
        "rt_d_w2p_msg_id0",
        "string",
        "node-listen/node-connect: node ids 0 (the local alias of pids minted before node-listen) and 4294967295 (unroutable remote pids) are reserved; use 1..4294967294\n"
    ],
    [
        data,
        "rt_d_w2p_msg_xfer_big",
        "string",
        "Task value too large to transfer between threads (over 512 MiB)\n"
    ],
    [
        data,
        "rt_d_w2p_msg_xfer_cell",
        "string",
        "Task value holds a mutable cell and cannot be transferred between threads\n"
    ],
    [data, "rt_d_w2p_msg_xfer_bad", "string", "Task value has a corrupt object header\n"],
    [data, "rt_d_w2p_msg_intern_heap", "string", "rt_intern_buf: on-heap buffer > 512 bytes"],
    [data, "rt_d_w2p_sym_ok", "string", "ok"],
    [data, "rt_d_w2p_sym_err", "string", "err"],
    [data, "rt_d_w2p_sym_down", "string", "down"],
    [data, "rt_d_w2p_sym_normal", "string", "normal"],
    [data, "rt_d_w2p_sym_error", "string", "error"],
    [data, "rt_d_w2p_sym_noproc", "string", "noproc"],
    [data, "rt_d_w2p_nsec_magic", "raw", [65, 76, 78, 79, 68, 69, 48, 50]],
    [data, "rt_d_w2p_nsec_lbl_c", "raw", [65, 76, 78, 79, 68, 69, 45, 67]],
    [data, "rt_d_w2p_nsec_lbl_s", "raw", [65, 76, 78, 79, 68, 69, 45, 83]],
    [data, "rt_d_w2p_env_cookie", "raw", "ALIEN_NODE_COOKIE="],
    [data, "rt_d_w2p_env_bind", "raw", "ALIEN_NODE_BIND="],
    [data, "rt_d_w2p_thread_status", "raw", "/proc/thread-self/status"],
    [data, "rt_d_w2p_cpu_online", "raw", "/sys/devices/system/cpu/online"],
    [data, "rt_d_w2p_proc_task", "raw", "/proc/self/task/"],
    [data, "rt_d_w2p_localhost", "raw", "localhost"]
])].

%% Returns Wave 2 Parallel TTAS spinlocks, permanent allocator, multicore symbol interning,
%% per-thread TC/dead-thread reaping, shared-bin lifecycle, and cross-heap wire codec routines.
xa_air_rt_w2p_lock_codec_routines() ->
    [
        [
            routine,
            "rt_spin_lock",
            [[lock_ptr, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[lp, ptr, ['i64->ptr', lock_ptr]]],
                ['if', ['==', [xchg, i64, lp, 0, 1], 0], [ret]],
                [
                    while,
                    ['==', 1, 1],
                    [while, ['!=', ['load-acq', i64, lp, 0], 0], ['spin-hint']],
                    ['if', ['==', [xchg, i64, lp, 0, 1], 0], [ret]]
                ]
            ]
        ],
        [
            routine,
            "rt_spin_unlock",
            [[lock_ptr, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['store-rel', i64, ['i64->ptr', lock_ptr], 0, 0]
        ],
        [
            routine,
            "rt_w2p_tc_lock_set",
            [[bit, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[lp, ptr, ['i64->ptr', ['+', ['tc-load', base], 432]]]],
                [store, i64, lp, 0, ['or', [load, i64, lp, 0], bit]]
            ]
        ],
        [
            routine,
            "rt_w2p_tc_lock_clr",
            [[bit, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[lp, ptr, ['i64->ptr', ['+', ['tc-load', base], 432]]]],
                [store, i64, lp, 0, ['and', [load, i64, lp, 0], ['xor', -1, bit]]]
            ]
        ],
        [
            routine,
            "rt_perm_alloc_try",
            [[nbytes, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['u>', nbytes, 536870912], [ret, 0]],
            [
                'let*',
                [
                    [sz, i64, ['if', ['<=', nbytes, 0], 8, ['and', ['+', nbytes, 7], -8]]],
                    [tc, i64, ['tc-load', base]],
                    [sb, i64, [load, i64, ['i64->ptr', ['+', tc, 320]], 0]]
                ],
                [
                    'if',
                    ['and', ['!=', sb, 2], ['u<=', sz, 4096]],
                    [
                        'let',
                        [
                            [tp, i64, [load, i64, ['i64->ptr', ['+', tc, 69936]], 0]],
                            [te, i64, [load, i64, ['i64->ptr', ['+', tc, 69944]], 0]]
                        ],
                        [
                            'if',
                            ['and', ['u<=', tp, te], ['u<=', sz, ['-', te, tp]]],
                            [progn, [store, i64, ['i64->ptr', ['+', tc, 69936]], 0, ['+', tp, sz]], [ret, tp]]
                        ],
                        [
                            'let*',
                            [
                                [laddr, i64, ['sym-addr', "rt_perm_lock"]],
                                [lp, ptr, ['i64->ptr', laddr]],
                                [tlp, ptr, ['i64->ptr', ['+', tc, 432]]]
                            ],
                            ['if', ['!=', [xchg, i64, lp, 0, 1], 0], ['call-void', "rt_spin_lock", laddr]],
                            [store, i64, tlp, 0, ['or', [load, i64, tlp, 0], 1]],
                            [
                                'let*',
                                [
                                    [pp_addr, ptr, ['i64->ptr', ['sym-addr', "rt_perm_ptr"]]],
                                    [pe_addr, ptr, ['i64->ptr', ['sym-addr', "rt_perm_end"]]],
                                    [p, i64, [load, i64, pp_addr, 0]],
                                    [pend, i64, [load, i64, pe_addr, 0]]
                                ],
                                [
                                    'if',
                                    ['u>', ['+', p, 32768], pend],
                                    [
                                        'let',
                                        [[m, i64, [sys, mmap, 0, 8388608, 3, 34, -1, 0]]],
                                        [
                                            'if',
                                            ['or', ['<=', m, 0], ['u>', m, -4096]],
                                            [
                                                progn,
                                                [store, i64, tlp, 0, ['and', [load, i64, tlp, 0], -2]],
                                                ['store-rel', i64, lp, 0, 0],
                                                [ret, 0]
                                            ]
                                        ],
                                        [
                                            impl,
                                            [static, ['set!', p, m], ['set!', pend, ['+', m, 8388608]], [store, i64, pe_addr, 0, pend]],
                                            [
                                                portable,
                                                [
                                                    'let',
                                                    [[hp_addr, ptr, ['i64->ptr', ['sym-addr', "rt_perm_chunk_head"]]]],
                                                    [store, i64, ['i64->ptr', m], 0, [load, i64, hp_addr, 0]],
                                                    [store, i64, ['i64->ptr', m], 8, 8388608],
                                                    [store, i64, hp_addr, 0, m]
                                                ],
                                                ['set!', p, ['+', m, 16]],
                                                ['set!', pend, ['+', m, 8388608]],
                                                [store, i64, pe_addr, 0, pend]
                                            ]
                                        ]
                                    ]
                                ],
                                [store, i64, pp_addr, 0, ['+', p, 32768]],
                                [store, i64, tlp, 0, ['and', [load, i64, tlp, 0], -2]],
                                ['store-rel', i64, lp, 0, 0],
                                [store, i64, ['i64->ptr', ['+', tc, 69936]], 0, ['+', p, sz]],
                                [store, i64, ['i64->ptr', ['+', tc, 69944]], 0, ['+', p, 32768]],
                                [ret, p]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', sb, 2],
                    [
                        'let*',
                        [
                            [cur_hp, i64, ['hp-get']],
                            [sbhp, i64, [load, i64, ['i64->ptr', ['+', tc, 408]], 0]],
                            [used, i64, ['if', ['u>', cur_hp, sbhp], ['-', cur_hp, sbhp], 0]],
                            [mlft, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]]
                        ],
                        [
                            'if',
                            ['or', ['u>', used, mlft], ['u>', sz, ['-', mlft, used]]],
                            [progn, ['call-void', "rt_sandbox_mem_err"], [ret, 0]]
                        ],
                        [
                            'let*',
                            [
                                [nrem, i64, ['-', ['-', mlft, used], sz]],
                                [orig_hl, i64, [load, i64, ['i64->ptr', ['+', tc, 368]], 0]],
                                [avail, i64, ['if', ['u>=', orig_hl, cur_hp], ['-', orig_hl, cur_hp], 0]]
                            ],
                            [store, i64, ['i64->ptr', ['+', tc, 336]], 0, nrem],
                            [store, i64, ['i64->ptr', ['+', tc, 408]], 0, cur_hp],
                            [store, i64, ['i64->ptr', ['+', tc, 416]], 0, cur_hp],
                            ['hl-set', ['if', ['u<', nrem, avail], ['+', cur_hp, nrem], orig_hl]]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [laddr, i64, ['sym-addr', "rt_perm_lock"]],
                        [lp, ptr, ['i64->ptr', laddr]],
                        [tlp, ptr, ['i64->ptr', ['+', tc, 432]]]
                    ],
                    ['if', ['!=', [xchg, i64, lp, 0, 1], 0], ['call-void', "rt_spin_lock", laddr]],
                    [store, i64, tlp, 0, ['or', [load, i64, tlp, 0], 1]],
                    [
                        'let*',
                        [
                            [pp_addr, ptr, ['i64->ptr', ['sym-addr', "rt_perm_ptr"]]],
                            [pe_addr, ptr, ['i64->ptr', ['sym-addr', "rt_perm_end"]]],
                            [p, i64, [load, i64, pp_addr, 0]],
                            [pend, i64, [load, i64, pe_addr, 0]]
                        ],
                        [
                            'if',
                            ['u>', ['+', p, sz], pend],
                            [
                                'let*',
                                [
                                    [need, i64, ['+', sz, 16]],
                                    [chunk, i64, ['if', ['u<', need, 8388608], 8388608, ['and', ['+', need, 4095], -4096]]],
                                    [m, i64, [sys, mmap, 0, chunk, 3, 34, -1, 0]]
                                ],
                                [
                                    'if',
                                    ['or', ['<=', m, 0], ['u>', m, -4096]],
                                    [
                                        progn,
                                        [store, i64, tlp, 0, ['and', [load, i64, tlp, 0], -2]],
                                        ['store-rel', i64, lp, 0, 0],
                                        [ret, 0]
                                    ]
                                ],
                                [
                                    impl,
                                    [static, ['set!', p, m], ['set!', pend, ['+', m, chunk]], [store, i64, pe_addr, 0, pend]],
                                    [
                                        portable,
                                        [
                                            'let',
                                            [[hp_addr, ptr, ['i64->ptr', ['sym-addr', "rt_perm_chunk_head"]]]],
                                            [store, i64, ['i64->ptr', m], 0, [load, i64, hp_addr, 0]],
                                            [store, i64, ['i64->ptr', m], 8, chunk],
                                            [store, i64, hp_addr, 0, m]
                                        ],
                                        ['set!', p, ['+', m, 16]],
                                        ['set!', pend, ['+', m, chunk]],
                                        [store, i64, pe_addr, 0, pend]
                                    ]
                                ]
                            ]
                        ],
                        [store, i64, pp_addr, 0, ['+', p, sz]],
                        [store, i64, tlp, 0, ['and', [load, i64, tlp, 0], -2]],
                        ['store-rel', i64, lp, 0, 0],
                        [ret, p]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_perm_alloc",
            [[nbytes, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['u>', nbytes, 536870912], [progn, ['call-void', "rt_prim_oob"], [ret, 0]]],
            [
                'let',
                [[p, i64, [call, "rt_perm_alloc_try", nbytes]]],
                ['if', ['==', p, 0], [progn, ['call-void', "rt_gc_oom"], [ret, 0]]],
                [ret, p]
            ]
        ],
        [
            routine,
            "rt_w2p_alloc_local_id",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[ap, ptr, ['i64->ptr', ['sym-addr', "rt_next_local_id"]]]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let*',
                        [
                            [cur, i64, ['load-acq', i64, ap, 0]],
                            [base, i64, ['if', ['<', cur, 2], 2, cur]],
                            [nxt, i64, ['+', base, 1]]
                        ],
                        ['let-mv', [[old, i64], [ok, b1]], [cas, i64, ap, 0, cur, nxt], ['if', ok, [ret, base]]]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2p_semi_sz",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[s, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_semi_size"]], 0]]],
                [ret, ['if', ['<=', s, 0], 33554432, s]]
            ]
        ],
        [
            routine,
            "rt_w2p_sym_find_range",
            [[cur_in, i64], [stop, i64], [src_bytes, i64], [slen, i64], [h, i64], [downcase_src, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [
                    [m80, i64, -9187201950435737472],
                    [c3f, i64, 4557430888798830399],
                    [c25, i64, 2676586395008836901],
                    [cur, i64, cur_in]
                ],
                [
                    while,
                    ['and', ['!=', cur, 0], ['!=', cur, stop]],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', cur], 16], h],
                        [
                            'let*',
                            [
                                [nv, val, [load, val, ['i64->ptr', cur], 8]],
                                [no, i64, ['-', ['val->i64', nv], 2]],
                                [nl, i64, [load, i64, ['i64->ptr', no], 8]]
                            ],
                            [
                                'if',
                                ['==', nl, slen],
                                [
                                    'let',
                                    [[sb, i64, ['+', no, 16]], [k, i64, 0], [ok, i64, 1]],
                                    [
                                        while,
                                        ['<=', ['+', k, 8], slen],
                                        [
                                            'let',
                                            [
                                                [q1, i64, [load, i64, ['i64->ptr', ['+', src_bytes, k]], 0]],
                                                [q2, i64, [load, i64, ['i64->ptr', ['+', sb, k]], 0]]
                                            ],
                                            [
                                                'if',
                                                ['!=', q1, q2],
                                                [
                                                    'if',
                                                    ['and', ['!=', downcase_src, 0], ['==', ['and', q1, m80], 0]],
                                                    [
                                                        'let',
                                                        [[up, i64, ['and', ['xor', ['+', q1, c3f], ['+', q1, c25]], m80]]],
                                                        ['if', ['!=', ['or', q1, [shr, up, 2]], q2], [progn, ['set!', ok, 0], [break]]]
                                                    ],
                                                    ['if', ['==', downcase_src, 0], [progn, ['set!', ok, 0], [break]], [break]]
                                                ]
                                            ]
                                        ],
                                        ['set!', k, ['+', k, 8]]
                                    ],
                                    [
                                        'if',
                                        ['!=', ok, 0],
                                        [
                                            while,
                                            ['<', k, slen],
                                            [
                                                'let',
                                                [
                                                    [c1, i64, [zext, i64, [load, i8, ['i64->ptr', src_bytes], k]]],
                                                    [c2, i64, [zext, i64, [load, i8, ['i64->ptr', sb], k]]]
                                                ],
                                                [
                                                    'if',
                                                    ['!=', c1, c2],
                                                    [
                                                        'if',
                                                        ['or', ['==', downcase_src, 0], ['u>=', ['-', c1, 65], 26], ['!=', ['+', c1, 32], c2]],
                                                        [progn, ['set!', ok, 0], [break]]
                                                    ]
                                                ],
                                                ['set!', k, ['+', k, 1]]
                                            ]
                                        ]
                                    ],
                                    ['if', ['!=', ok, 0], [ret, ['i64->val', ['or', cur, 3]]]]
                                ]
                            ]
                        ]
                    ],
                    ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 24]]
                ],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_w2p_sym_find_bucket",
            [[bkt, i64], [src_bytes, i64], [slen, i64], [h, i64], [downcase_src, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [bkts, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]],
                    [cur, i64, ['load-acq', i64, ['i64->ptr', ['+', bkts, [shl, bkt, 3]]], 0]]
                ],
                [tailcall, "rt_w2p_sym_find_range", cur, 0, src_bytes, slen, h, downcase_src]
            ]
        ],
        [
            routine,
            "rt_w2p_copy_lower",
            [[dst, i64], [buf, i64], [slen, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [m80, i64, -9187201950435737472],
                    [c3f, i64, 4557430888798830399],
                    [c25, i64, 2676586395008836901],
                    [j, i64, 0]
                ],
                [
                    while,
                    ['<=', ['+', j, 8], slen],
                    [
                        'let',
                        [[w, i64, [load, i64, ['i64->ptr', ['+', buf, j]], 0]]],
                        [
                            'if',
                            ['==', ['and', w, m80], 0],
                            [
                                'let',
                                [[up, i64, ['and', ['xor', ['+', w, c3f], ['+', w, c25]], m80]]],
                                [store, i64, ['i64->ptr', ['+', dst, j]], 0, ['or', w, [shr, up, 2]]]
                            ],
                            [
                                'let',
                                [[e8, i64, ['+', j, 8]], [k, i64, j]],
                                [
                                    while,
                                    ['<', k, e8],
                                    [
                                        'let',
                                        [[c, i64, [zext, i64, [load, i8, ['i64->ptr', buf], k]]]],
                                        ['if', ['u<', ['-', c, 65], 26], ['set!', c, ['+', c, 32]]],
                                        [store, i8, ['i64->ptr', dst], k, [trunc, i8, c]],
                                        ['set!', k, ['+', k, 1]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['set!', j, ['+', j, 8]]
                ],
                [
                    while,
                    ['<', j, slen],
                    [
                        'let',
                        [[c, i64, [zext, i64, [load, i8, ['i64->ptr', buf], j]]]],
                        ['if', ['u<', ['-', c, 65], 26], ['set!', c, ['+', c, 32]]],
                        [store, i8, ['i64->ptr', dst], j, [trunc, i8, c]],
                        ['set!', j, ['+', j, 1]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_perm_sym_str_ptr",
            [[buf, i64], [slen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [stot, i64, ['and', ['+', ['+', 16, slen], 8], -8]],
                    [sp, i64, [call, "rt_perm_alloc", stot]],
                    [spp, ptr, ['i64->ptr', sp]]
                ],
                ['if', ['==', sp, 0], [ret, 0]],
                [store, i64, spp, 0, ['or', [shl, stot, 8], 16]],
                [store, i64, spp, 8, slen],
                ['call-void', "rt_w2p_copy_lower", ['+', sp, 16], buf, slen],
                [store, i8, ['i64->ptr', ['+', sp, 16]], slen, [trunc, i8, 0]],
                [ret, sp]
            ]
        ],
        [
            routine,
            "rt_w2p_perm_sym_str",
            [[s, val], [slen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[os3, i64, ['-', ['val->i64', s], 2]]],
                [tailcall, "rt_w2p_perm_sym_str_ptr", ['+', os3, 16], slen]
            ]
        ],
        [
            routine,
            "rt_w2p_perm_alloc_sym",
            [[tot, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                ['u<=', tot, 64],
                [
                    'let*',
                    [[tc, i64, ['tc-load', base]], [sb, i64, [load, i64, ['i64->ptr', ['+', tc, 320]], 0]]],
                    [
                        'if',
                        ['!=', sb, 2],
                        [
                            'let*',
                            [
                                [tp, i64, [load, i64, ['i64->ptr', ['+', tc, 69936]], 0]],
                                [te, i64, [load, i64, ['i64->ptr', ['+', tc, 69944]], 0]],
                                [ap, i64, ['and', ['+', tp, 63], -64]]
                            ],
                            [
                                'if',
                                ['and', ['u>=', ap, tp], ['u<=', ['+', ap, 64], te]],
                                [progn, [store, i64, ['i64->ptr', ['+', tc, 69936]], 0, ['+', ap, 64]], [ret, ap]]
                            ]
                        ]
                    ]
                ]
            ],
            [tailcall, "rt_perm_alloc", tot]
        ],
        [
            routine,
            "rt_intern_buf_miss",
            [[buf, i64], [n, i64], [bkt, i64], [h, i64]],
            '->',
            [val],
            [
                'if',
                ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0],
                [
                    'let*',
                    [
                        [bkts, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]],
                        [slot_a, i64, ['+', bkts, [shl, bkt, 3]]],
                        [head0, i64, ['load-acq', i64, ['i64->ptr', slot_a], 0]]
                    ],
                    [
                        'if',
                        ['!=', head0, 0],
                        [
                            'let',
                            [[found, val, [call, "rt_w2p_sym_find_range", head0, 0, buf, n, h, 1]]],
                            ['if', ['!=', ['val->i64', found], 7], [ret, found]]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [stot, i64, ['and', ['+', ['+', 16, n], 8], -8]],
                            [np, i64, [call, "rt_w2p_perm_alloc_sym", ['+', 32, stot]]]
                        ],
                        ['if', ['==', np, 0], [ret, [nil]]],
                        [
                            'let',
                            [[sp, i64, ['+', np, 32]]],
                            [store, i64, ['i64->ptr', sp], 0, ['or', [shl, stot, 8], 16]],
                            [store, i64, ['i64->ptr', sp], 8, n],
                            ['call-void', "rt_w2p_copy_lower", ['+', sp, 16], buf, n],
                            [store, i8, ['i64->ptr', ['+', sp, 16]], n, [trunc, i8, 0]],
                            [store, i64, ['i64->ptr', np], 0, 8216],
                            [store, val, ['i64->ptr', np], 8, ['i64->val', ['or', sp, 2]]],
                            [store, i64, ['i64->ptr', np], 16, h],
                            [
                                'let',
                                [[head, i64, head0], [checked, i64, head0]],
                                [
                                    while,
                                    ['==', 1, 1],
                                    [
                                        'if',
                                        ['!=', head, checked],
                                        [
                                            'let',
                                            [[f2, val, [call, "rt_w2p_sym_find_range", head, checked, buf, n, h, 1]]],
                                            ['if', ['!=', ['val->i64', f2], 7], [ret, f2]],
                                            ['set!', checked, head]
                                        ]
                                    ],
                                    [store, i64, ['i64->ptr', np], 24, head],
                                    [
                                        'let-mv',
                                        [[old, i64], [ok, b1]],
                                        [cas, i64, ['i64->ptr', slot_a], 0, head, np],
                                        ['if', ok, [ret, ['i64->val', ['or', np, 3]]]],
                                        ['set!', head, old]
                                    ]
                                ]
                            ],
                            [ret, [nil]]
                        ]
                    ]
                ]
            ],
            [
                'if',
                ['>', ['tc-load', 'arena-depth'], 0],
                [
                    'let*',
                    [
                        [stot, i64, ['and', ['+', ['+', 16, n], 8], -8]],
                        [np, i64, [call, "rt_w2p_perm_alloc_sym", ['+', 32, stot]]]
                    ],
                    ['if', ['==', np, 0], [ret, [nil]]],
                    [
                        'let*',
                        [
                            [sp, i64, ['+', np, 32]],
                            [spp, ptr, ['i64->ptr', sp]],
                            [npp, ptr, ['i64->ptr', np]],
                            [bkts, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]],
                            [slot_a, i64, ['+', bkts, [shl, bkt, 3]]],
                            [head, i64, [load, i64, ['i64->ptr', slot_a], 0]]
                        ],
                        [store, i64, spp, 0, ['or', [shl, stot, 8], 16]],
                        [store, i64, spp, 8, n],
                        ['call-void', "rt_w2p_copy_lower", ['+', sp, 16], buf, n],
                        [store, i8, ['i64->ptr', ['+', sp, 16]], n, [trunc, i8, 0]],
                        [store, i64, npp, 0, 8216],
                        [store, val, npp, 8, ['i64->val', ['or', sp, 2]]],
                        [store, i64, npp, 16, h],
                        [store, i64, npp, 24, head],
                        ['store-rel', i64, ['i64->ptr', slot_a], 0, np],
                        [ret, ['i64->val', ['or', np, 3]]]
                    ]
                ]
            ],
            [
                'let',
                [[nm, val, [data, "rt_d_empty"]]],
                [
                    'if',
                    ['>', n, 0],
                    [
                        'if',
                        ['<=', n, 512],
                        [
                            'let',
                            [[tmp_i, i64, ['ptr->i64', [alloca, 512]]]],
                            ['call-void', "rt_w2p_copy_lower", tmp_i, buf, n],
                            ['set!', nm, [call, "rt_str_alloc", n]],
                            [memcpy, ['i64->ptr', ['+', ['-', ['val->i64', nm], 2], 16]], ['i64->ptr', tmp_i], n]
                        ],
                        [
                            progn,
                            [
                                'let',
                                [
                                    [ns, i64, ['tc-load', 'nursery-start']],
                                    [ne, i64, ['tc-load', 'nursery-end']],
                                    [os, i64, ['tc-load', 'old-start']],
                                    [oe, i64, ['tc-load', 'old-end']]
                                ],
                                [
                                    'if',
                                    [
                                        'or',
                                        ['and', ['!=', ns, 0], ['u>=', buf, ns], ['u<', buf, ne]],
                                        ['and', ['!=', os, 0], ['u>=', buf, os], ['u<', buf, oe]]
                                    ],
                                    ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_intern_heap"]]
                                ]
                            ],
                            ['set!', nm, [call, "rt_str_alloc", n]],
                            ['call-void', "rt_w2p_copy_lower", ['+', ['-', ['val->i64', nm], 2], 16], buf, n]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [p, i64, [call, "rt_alloc", 32]],
                        [pp, ptr, ['i64->ptr', p]],
                        [slot_a, i64, ['+', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0], [shl, bkt, 3]]],
                        [head, i64, [load, i64, ['i64->ptr', slot_a], 0]]
                    ],
                    [store, i64, pp, 0, 8216],
                    [store, val, pp, 8, nm],
                    [store, i64, pp, 16, h],
                    [store, i64, pp, 24, head],
                    ['call-void', "rt_rem_slot", ['+', p, 8], ['val->i64', nm]],
                    ['store-rel', i64, ['i64->ptr', slot_a], 0, p],
                    ['tc-store', 'weak-sym-dirty', ['or', ['tc-load', 'weak-sym-dirty'], 1]],
                    [ret, ['i64->val', ['or', p, 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_enter_multicore",
            nil,
            '->',
            nil,
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0], [ret]],
            [
                'let',
                [[slk, i64, ['sym-addr', "rt_sym_lock"]], [sb_mc, i64, [call, "rt_w2s_freeze_enter"]]],
                ['call-void', "rt_spin_lock", slk],
                ['call-void', "rt_w2p_tc_lock_set", 2],
                [
                    'if',
                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0],
                    [
                        progn,
                        ['call-void', "rt_w2p_tc_lock_clr", 2],
                        ['call-void', "rt_spin_unlock", slk],
                        [tailcall, "rt_w2s_freeze_leave", sb_mc, 0]
                    ]
                ],
                [
                    'if',
                    ['and', ['==', ['tc-load', 'weak-sym-dirty'], 0], ['==', ['tc-load', 'weak-sym-head'], 0]],
                    [
                        progn,
                        [
                            'let',
                            [[bkts0, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]], [poff, i64, 0]],
                            [
                                while,
                                ['<', poff, 131072],
                                ['let', [[p, ptr, ['i64->ptr', ['+', bkts0, poff]]]], [store, i64, p, 0, [load, i64, p, 0]]],
                                ['set!', poff, ['+', poff, 4096]]
                            ]
                        ],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0, 1],
                        ['call-void', "rt_w2p_tc_lock_clr", 2],
                        ['call-void', "rt_spin_unlock", slk],
                        [tailcall, "rt_w2s_freeze_leave", sb_mc, [call, "rt_w2s_freeze_chain_gc"]]
                    ]
                ],
                [
                    'let',
                    [
                        [bkts, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]],
                        [ns, i64, ['tc-load', 'nursery-start']],
                        [ne, i64, ['tc-load', 'nursery-end']],
                        [os, i64, ['tc-load', 'old-start']],
                        [oe, i64, ['tc-load', 'old-end']],
                        [need_gc, i64, 0],
                        [bkt, i64, 0]
                    ],
                    [
                        while,
                        ['<', bkt, 16384],
                        [
                            'let*',
                            [[pa, i64, ['+', bkts, [shl, bkt, 3]]], [cur, i64, [load, i64, ['i64->ptr', pa], 0]]],
                            [
                                while,
                                ['!=', cur, 0],
                                [
                                    'let*',
                                    [
                                        [nxt, i64, [load, i64, ['i64->ptr', cur], 24]],
                                        [h, i64, [load, i64, ['i64->ptr', cur], 16]],
                                        [in_n, b1, ['and', ['!=', ns, 0], ['u>=', cur, ns], ['u<', cur, ne]]],
                                        [in_o, b1, ['and', ['!=', os, 0], ['u>=', cur, os], ['u<', cur, oe]]]
                                    ],
                                    [
                                        'if',
                                        ['or', in_n, in_o],
                                        [
                                            'let*',
                                            [
                                                [nv, i64, [load, i64, ['i64->ptr', cur], 8]],
                                                [fnv, i64, [call, "rt_w1s_freeze_val", nv]],
                                                [np, i64, [call, "rt_perm_alloc", 32]],
                                                [npp, ptr, ['i64->ptr', np]]
                                            ],
                                            [
                                                'if',
                                                ['!=', np, 0],
                                                [
                                                    progn,
                                                    [store, i64, npp, 0, 8216],
                                                    [store, i64, npp, 8, fnv],
                                                    [store, i64, npp, 16, h],
                                                    [store, i64, npp, 24, nxt],
                                                    [store, i64, ['i64->ptr', pa], 0, np],
                                                    [store, i64, ['i64->ptr', cur], 0, ['or', np, 1]],
                                                    ['set!', pa, ['+', np, 24]],
                                                    ['set!', need_gc, 1]
                                                ],
                                                ['set!', pa, ['+', cur, 24]]
                                            ]
                                        ],
                                        [
                                            'let*',
                                            [[nv, i64, [load, i64, ['i64->ptr', cur], 8]], [fnv, i64, [call, "rt_w1s_freeze_val", nv]]],
                                            [store, i64, ['i64->ptr', cur], 8, fnv],
                                            ['set!', pa, ['+', cur, 24]]
                                        ]
                                    ],
                                    ['set!', cur, nxt]
                                ]
                            ]
                        ],
                        ['set!', bkt, ['+', bkt, 1]]
                    ],
                    [
                        'let',
                        [[wcur, i64, ['tc-load', 'weak-sym-head']]],
                        [
                            while,
                            ['!=', wcur, 0],
                            [
                                'let*',
                                [
                                    [nxt, i64, [load, i64, ['i64->ptr', wcur], 24]],
                                    [h, i64, [load, i64, ['i64->ptr', wcur], 16]],
                                    [wbkt, i64, ['and', h, 16383]],
                                    [in_n, b1, ['and', ['!=', ns, 0], ['u>=', wcur, ns], ['u<', wcur, ne]]],
                                    [in_o, b1, ['and', ['!=', os, 0], ['u>=', wcur, os], ['u<', wcur, oe]]]
                                ],
                                [
                                    'if',
                                    ['or', in_n, in_o],
                                    [
                                        'let*',
                                        [
                                            [nv, i64, [load, i64, ['i64->ptr', wcur], 8]],
                                            [fnv, i64, [call, "rt_w1s_freeze_val", nv]],
                                            [np, i64, [call, "rt_perm_alloc", 32]],
                                            [npp, ptr, ['i64->ptr', np]],
                                            [head, i64, [loadx, i64, ['i64->ptr', bkts], wbkt, 8, 0]]
                                        ],
                                        [
                                            'if',
                                            ['!=', np, 0],
                                            [
                                                progn,
                                                [store, i64, npp, 0, 8216],
                                                [store, i64, npp, 8, fnv],
                                                [store, i64, npp, 16, h],
                                                [store, i64, npp, 24, head],
                                                [storex, i64, ['i64->ptr', bkts], wbkt, 8, 0, np],
                                                [store, i64, ['i64->ptr', wcur], 0, ['or', np, 1]],
                                                ['set!', need_gc, 1]
                                            ]
                                        ]
                                    ],
                                    [
                                        'let*',
                                        [
                                            [nv, i64, [load, i64, ['i64->ptr', wcur], 8]],
                                            [fnv, i64, [call, "rt_w1s_freeze_val", nv]],
                                            [head, i64, [loadx, i64, ['i64->ptr', bkts], wbkt, 8, 0]]
                                        ],
                                        [store, i64, ['i64->ptr', wcur], 8, fnv],
                                        [store, i64, ['i64->ptr', wcur], 24, head],
                                        [storex, i64, ['i64->ptr', bkts], wbkt, 8, 0, wcur]
                                    ]
                                ],
                                ['set!', wcur, nxt]
                            ]
                        ],
                        ['tc-store', 'weak-sym-head', 0],
                        ['tc-store', 'weak-sym-dirty', 0]
                    ],
                    [
                        'let',
                        [[poff, i64, 0]],
                        [
                            while,
                            ['<', poff, 131072],
                            ['let', [[p, ptr, ['i64->ptr', ['+', bkts, poff]]]], [store, i64, p, 0, [load, i64, p, 0]]],
                            ['set!', poff, ['+', poff, 4096]]
                        ]
                    ],
                    [
                        'let',
                        [[tc_mc, i64, ['tc-load', base]]],
                        [store, i64, ['i64->ptr', ['+', tc_mc, 73712]], 0, -1],
                        [store, i64, ['i64->ptr', ['+', tc_mc, 73720]], 0, -1]
                    ],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0, 1],
                    ['call-void', "rt_w2p_tc_lock_clr", 2],
                    ['call-void', "rt_spin_unlock", slk],
                    [
                        'let',
                        [[gc_mc, i64, ['or', [call, "rt_w2s_freeze_chain_roots"], need_gc]]],
                        ['if', ['!=', gc_mc, 0], [progn, ['tc-store', 'is-major', 1], ['call-void', "rt_gc_entry"]]],
                        [tailcall, "rt_w2s_freeze_leave", sb_mc, gc_mc]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_alloc_thread_tc",
            [
                [local_id, i64],
                [kind, i64],
                [nursery_sz, i64],
                [stack_guard, i64],
                [cap_base, i64],
                [cap_bump, i64],
                [cap_end, i64]
            ],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tc, i64, [sys, mmap, 0, 131072, 3, 34, -1, 0]]],
                ['if', ['or', ['<=', tc, 0], ['u>', tc, -4096]], [ret, 0]],
                [
                    'let',
                    [
                        [ns, i64, 0],
                        [ne, i64, 0],
                        [os, i64, cap_base],
                        [oe, i64, cap_end],
                        [ob, i64, cap_bump],
                        [rb, i64, 0],
                        [rcap, i64, 0]
                    ],
                    [
                        'if',
                        ['>', nursery_sz, 0],
                        [
                            progn,
                            ['set!', ns, [sys, mmap, 0, nursery_sz, 3, 34, -1, 0]],
                            [
                                'if',
                                ['or', ['<=', ns, 0], ['u>', ns, -4096]],
                                [progn, ['sys-void', munmap, tc, 131072], [ret, 0]]
                            ],
                            ['set!', ne, ['+', ns, nursery_sz]],
                            [
                                'let',
                                [[rbytes, i64, ['if', ['==', kind, 2], 16384, 4096]]],
                                ['set!', rcap, [shr, rbytes, 3]],
                                ['set!', rb, [sys, mmap, 0, rbytes, 3, 34, -1, 0]],
                                [
                                    'if',
                                    ['or', ['<=', rb, 0], ['u>', rb, -4096]],
                                    [progn, ['sys-void', munmap, ns, nursery_sz], ['sys-void', munmap, tc, 131072], [ret, 0]]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [
                            [tp, ptr, ['i64->ptr', tc]],
                            [nid, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]]
                        ],
                        [store, i64, tp, 0, tc],
                        [store, i64, tp, 8, ['or', [shl, nid, 32], ['and', local_id, 4294967295]]],
                        [store, i64, tp, 16, ns],
                        [store, i64, tp, 24, ne],
                        [store, i64, tp, 32, nursery_sz],
                        [store, i64, tp, 40, os],
                        [store, i64, tp, 48, oe],
                        [store, i64, tp, 56, ob],
                        [store, i64, tp, 64, 0],
                        [store, i64, tp, 72, 0],
                        [
                            'let',
                            [[fb_nsz, i64, nursery_sz]],
                            [
                                'if',
                                ['<=', fb_nsz, 0],
                                [
                                    'let',
                                    [[s, i64, [call, "rt_w2p_semi_sz"]]],
                                    ['set!', fb_nsz, ['if', ['u>', s, 2097152], 2097152, s]]
                                ]
                            ],
                            [store, i64, tp, 80, fb_nsz]
                        ],
                        [store, i64, tp, 120, rb],
                        [store, i64, tp, 136, rcap],
                        [store, val, tp, 232, [nil]],
                        [store, val, tp, 240, [nil]],
                        [store, val, tp, 248, [nil]],
                        [store, val, tp, 256, [nil]],
                        [store, i64, tp, 272, kind],
                        [store, i64, tp, 504, stack_guard],
                        [store, val, tp, 65480, [nil]],
                        [store, i64, tp, 69648, 0],
                        [ret, tc]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_dead_push",
            [[sbase, i64], [ssz, i64], [tc, i64], [tid, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[node, i64, [call, "rt_perm_alloc_try", 40]]],
                [
                    'if',
                    ['!=', node, 0],
                    [
                        'let',
                        [
                            [np, ptr, ['i64->ptr', node]],
                            [lk, i64, ['sym-addr', "rt_dead_thr_lock"]],
                            [hd_addr, ptr, ['i64->ptr', ['sym-addr', "rt_dead_thr_head"]]]
                        ],
                        [store, i64, np, 0, sbase],
                        [store, i64, np, 8, ssz],
                        [store, i64, np, 16, tc],
                        [store, i64, np, 24, tid],
                        ['call-void', "rt_spin_lock", lk],
                        [store, i64, np, 32, [load, i64, hd_addr, 0]],
                        [store, i64, hd_addr, 0, node],
                        ['call-void', "rt_spin_unlock", lk]
                    ]
                ]
            ],
            [
                impl,
                [static, [ret]],
                [linux, [xadd, i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0, -1], [ret]],
                [
                    apple,
                    ['if', ['<', tid, 0], [xadd, i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0, -1]],
                    [ret]
                ],
                [
                    android,
                    ['if', ['<', tid, 0], [xadd, i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0, -1]],
                    [ret]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_w2p_tid_dead_p",
            [[tid, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', tid, 0], [ret, 0]],
            [impl, [static, [progn]], [linux, [ret, [call, "rt_pal_thread_tryjoin", tid]]]],
            [
                'let',
                [[pbuf, ptr, [alloca, 64]], [pfx, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_w2p_proc_task"]]]]],
                [memcpy, pbuf, pfx, 16],
                [
                    'let',
                    [[tmp, ptr, [alloca, 32]], [u, i64, tid], [len_d, i64, 0]],
                    [
                        while,
                        ['>', u, 0],
                        [store, i8, tmp, len_d, [trunc, i8, ['+', [urem, u, 10], 48]]],
                        ['set!', u, [udiv, u, 10]],
                        ['set!', len_d, ['+', len_d, 1]]
                    ],
                    [
                        'let',
                        [[i, i64, 0]],
                        [
                            while,
                            ['<', i, len_d],
                            [store, i8, pbuf, ['+', 16, i], [load, i8, tmp, ['-', ['-', len_d, 1], i]]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [store, i8, pbuf, ['+', 16, len_d], [trunc, i8, 0]],
                    [
                        'let',
                        [[fd, i64, [sys, openat, -100, ['ptr->i64', pbuf], 0, 0]]],
                        ['if', ['>=', fd, 0], [progn, ['sys-void', close, fd], [ret, 0]]],
                        [
                            'if',
                            ['==', fd, -2],
                            [
                                'let',
                                [[dfd, i64, [sys, openat, -100, ['val->i64', [data, "rt_d_w2p_proc_task"]], 0, 0]]],
                                ['if', ['>=', dfd, 0], [progn, ['sys-void', close, dfd], [ret, 1]]]
                            ]
                        ],
                        [ret, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_reap_dead_threads",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [impl, [static, [progn]], [portable, ['call-void', "rt_lib_drain_orphans"]]],
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "rt_dead_thr_lock"]],
                    [hd_addr, ptr, ['i64->ptr', ['sym-addr', "rt_dead_thr_head"]]]
                ],
                ['if', ['==', ['load-acq', i64, hd_addr, 0], 0], [ret]],
                ['call-void', "rt_spin_lock", lk],
                [
                    'let',
                    [[list, i64, [load, i64, hd_addr, 0]]],
                    [store, i64, hd_addr, 0, 0],
                    ['call-void', "rt_spin_unlock", lk],
                    [
                        'let',
                        [[keep, i64, 0], [cur, i64, list]],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                'let',
                                [[nxt, i64, [load, i64, ['i64->ptr', cur], 32]], [tid, i64, [load, i64, ['i64->ptr', cur], 24]]],
                                [
                                    impl,
                                    [
                                        apple,
                                        [
                                            'if',
                                            ['!=', ['load-acq', i64, ['i64->ptr', ['+', [load, i64, ['i64->ptr', cur], 16], 192]], 0], 0],
                                            [
                                                'let',
                                                [
                                                    [sb, i64, [load, i64, ['i64->ptr', cur], 0]],
                                                    [ssz, i64, [load, i64, ['i64->ptr', cur], 8]],
                                                    [tc, i64, [load, i64, ['i64->ptr', cur], 16]]
                                                ],
                                                ['call-void', "rt_pal_thread_join", tid],
                                                ['if', ['and', ['!=', sb, 0], ['>', ssz, 0]], ['sys-void', munmap, sb, ssz]],
                                                ['if', ['!=', tc, 0], ['sys-void', munmap, tc, 131072]]
                                            ],
                                            [progn, [store, i64, ['i64->ptr', cur], 32, keep], ['set!', keep, cur]]
                                        ]
                                    ],
                                    [
                                        android,
                                        [
                                            'if',
                                            ['!=', ['load-acq', i64, ['i64->ptr', ['+', [load, i64, ['i64->ptr', cur], 16], 192]], 0], 0],
                                            [
                                                'let',
                                                [
                                                    [sb, i64, [load, i64, ['i64->ptr', cur], 0]],
                                                    [ssz, i64, [load, i64, ['i64->ptr', cur], 8]],
                                                    [tc, i64, [load, i64, ['i64->ptr', cur], 16]]
                                                ],
                                                ['if', ['<', tid, 0], ['call-void', "rt_pal_thread_join", tid]],
                                                ['if', ['and', ['!=', sb, 0], ['>', ssz, 0]], ['sys-void', munmap, sb, ssz]],
                                                ['if', ['!=', tc, 0], ['sys-void', munmap, tc, 131072]]
                                            ],
                                            [progn, [store, i64, ['i64->ptr', cur], 32, keep], ['set!', keep, cur]]
                                        ]
                                    ],
                                    [
                                        portable,
                                        [
                                            'if',
                                            ['!=', [call, "rt_w2p_tid_dead_p", tid], 0],
                                            [
                                                'let',
                                                [
                                                    [sb, i64, [load, i64, ['i64->ptr', cur], 0]],
                                                    [ssz, i64, [load, i64, ['i64->ptr', cur], 8]],
                                                    [tc, i64, [load, i64, ['i64->ptr', cur], 16]]
                                                ],
                                                ['if', ['and', ['!=', sb, 0], ['>', ssz, 0]], ['sys-void', munmap, sb, ssz]],
                                                ['if', ['!=', tc, 0], ['sys-void', munmap, tc, 131072]]
                                            ],
                                            [progn, [store, i64, ['i64->ptr', cur], 32, keep], ['set!', keep, cur]]
                                        ]
                                    ]
                                ],
                                ['set!', cur, nxt]
                            ]
                        ],
                        [
                            'if',
                            ['!=', keep, 0],
                            [
                                progn,
                                ['call-void', "rt_spin_lock", lk],
                                [
                                    'let',
                                    [[tail, i64, keep]],
                                    [
                                        while,
                                        ['!=', [load, i64, ['i64->ptr', tail], 32], 0],
                                        ['set!', tail, [load, i64, ['i64->ptr', tail], 32]]
                                    ],
                                    [store, i64, ['i64->ptr', tail], 32, [load, i64, hd_addr, 0]],
                                    [store, i64, hd_addr, 0, keep]
                                ],
                                ['call-void', "rt_spin_unlock", lk]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_msg_alloc",
            [[cap_hint, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['u>', cap_hint, 67108864], [progn, ['call-void', "rt_prim_oob"], [ret, 0]]],
            [
                'let',
                [
                    [need, i64, ['and', ['+', ['+', cap_hint, 24], 4095], -4096]],
                    [nsz, i64, ['if', ['==', ['arch-id'], 1], 16384, 4096]],
                    [nsh, i64, ['if', ['==', ['arch-id'], 1], 14, 12]],
                    [ncap, i64, ['if', ['==', ['arch-id'], 1], 64, 256]]
                ],
                [
                    'if',
                    ['<=', need, nsz],
                    [
                        'let*',
                        [
                            [lk, i64, ['sym-addr', "rt_msg_slab_lock"]],
                            [lkp, ptr, ['i64->ptr', lk]],
                            [hd_a, ptr, ['i64->ptr', ['sym-addr', "rt_msg_slab_head"]]],
                            [cnt_a, ptr, ['i64->ptr', ['sym-addr', "rt_msg_slab_cnt"]]]
                        ],
                        ['if', ['!=', [xchg, i64, lkp, 0, 1], 0], ['call-void', "rt_spin_lock", lk]],
                        [
                            'let',
                            [[n, i64, [load, i64, hd_a, 0]]],
                            [
                                'if',
                                ['!=', n, 0],
                                [
                                    progn,
                                    [store, i64, hd_a, 0, [load, i64, ['i64->ptr', n], 0]],
                                    [store, i64, cnt_a, 0, ['-', [load, i64, cnt_a, 0], 1]],
                                    ['store-rel', i64, lkp, 0, 0],
                                    [store, i64, ['i64->ptr', n], 0, 0],
                                    [store, i64, ['i64->ptr', n], 8, nsz],
                                    [store, i64, ['i64->ptr', n], 16, 0],
                                    [ret, n]
                                ]
                            ]
                        ],
                        ['store-rel', i64, lkp, 0, 0],
                        [
                            'let',
                            [[bm, i64, [sys, mmap, 0, 65536, 3, 34, -1, 0]], [nper, i64, [shr, 65536, nsh]]],
                            [
                                'if',
                                ['and', ['>', bm, 0], ['u<=', bm, -4096]],
                                [
                                    progn,
                                    [
                                        'let',
                                        [[k, i64, 1]],
                                        [
                                            while,
                                            ['<', k, ['-', nper, 1]],
                                            [store, i64, ['i64->ptr', ['+', bm, [shl, k, nsh]]], 0, ['+', bm, [shl, ['+', k, 1], nsh]]],
                                            ['set!', k, ['+', k, 1]]
                                        ]
                                    ],
                                    ['if', ['!=', [xchg, i64, lkp, 0, 1], 0], ['call-void', "rt_spin_lock", lk]],
                                    [
                                        'let',
                                        [[cnt, i64, [load, i64, cnt_a, 0]]],
                                        [
                                            'if',
                                            ['<', ['+', cnt, ['-', nper, 1]], ncap],
                                            [
                                                progn,
                                                [store, i64, ['i64->ptr', ['+', bm, ['-', 65536, nsz]]], 0, [load, i64, hd_a, 0]],
                                                [store, i64, hd_a, 0, ['+', bm, nsz]],
                                                [store, i64, cnt_a, 0, ['+', cnt, ['-', nper, 1]]],
                                                ['store-rel', i64, lkp, 0, 0]
                                            ],
                                            [progn, ['store-rel', i64, lkp, 0, 0], ['sys-void', munmap, ['+', bm, nsz], ['-', 65536, nsz]]]
                                        ]
                                    ],
                                    [store, i64, ['i64->ptr', bm], 0, 0],
                                    [store, i64, ['i64->ptr', bm], 8, nsz],
                                    [store, i64, ['i64->ptr', bm], 16, 0],
                                    [ret, bm]
                                ]
                            ]
                        ],
                        ['set!', need, nsz]
                    ]
                ],
                [
                    'let',
                    [[m, i64, [sys, mmap, 0, need, 3, 34, -1, 0]]],
                    ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0]],
                    [store, i64, ['i64->ptr', m], 0, 0],
                    [store, i64, ['i64->ptr', m], 8, need],
                    [store, i64, ['i64->ptr', m], 16, 0],
                    [ret, m]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_msg_free_sbins",
            [[cur_in, i64], ['end', i64], [depth, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['>=', depth, 260], ['u>=', cur_in, 'end']], [ret, 0]],
            [
                'let',
                [[op, i64, [zext, i64, [load, i8, ['i64->ptr', cur_in], 0]]], [cur, i64, ['+', cur_in, 1]]],
                ['if', ['==', op, 0], [ret, cur]],
                [
                    'if',
                    ['or', ['==', op, 1], ['==', op, 8], ['==', op, 11]],
                    [ret, ['if', ['u>', ['+', cur, 8], 'end'], 0, ['+', cur, 8]]]
                ],
                [
                    'if',
                    ['==', op, 10],
                    [
                        progn,
                        ['if', ['u>', ['+', cur, 8], 'end'], [ret, 0]],
                        [
                            'let*',
                            [[sv, i64, [load, i64, ['i64->ptr', cur], 0]], [m, i64, ['-', ['-', sv, 2], 16]]],
                            [
                                'if',
                                ['==', [xadd, i64, ['i64->ptr', m], 8, -1], 1],
                                ['sys-void', munmap, m, [load, i64, ['i64->ptr', m], 0]]
                            ]
                        ],
                        [ret, ['+', cur, 8]]
                    ]
                ],
                [
                    'if',
                    ['or', ['==', op, 3], ['==', op, 4], ['==', op, 15]],
                    [
                        progn,
                        ['if', ['u>', ['+', cur, 4], 'end'], [ret, 0]],
                        [
                            'let',
                            [[n, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 0]]], [p0, i64, ['+', cur, 4]]],
                            [ret, ['if', ['u>', n, ['-', 'end', p0]], 0, ['+', p0, n]]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', op, 2],
                    [
                        progn,
                        ['if', ['u>', ['+', cur, 12], 'end'], [ret, 0]],
                        [
                            'let*',
                            [
                                [nl, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 8]]],
                                [p0, i64, ['+', cur, 12]],
                                [lb, i64, [shl, nl, 2]]
                            ],
                            [ret, ['if', ['u>', lb, ['-', 'end', p0]], 0, ['+', p0, lb]]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', op, 5],
                    [
                        'let',
                        [[c, i64, cur]],
                        [
                            while,
                            ['==', 1, 1],
                            ['set!', c, [call, "rt_w2p_msg_free_sbins", c, 'end', ['+', depth, 1]]],
                            ['if', ['or', ['==', c, 0], ['u>=', c, 'end']], [ret, 0]],
                            [
                                'if',
                                ['==', [zext, i64, [load, i8, ['i64->ptr', c], 0]], 5],
                                ['set!', c, ['+', c, 1]],
                                [ret, [call, "rt_w2p_msg_free_sbins", c, 'end', ['+', depth, 1]]]
                            ]
                        ],
                        [ret, 0]
                    ]
                ],
                [
                    'if',
                    ['or', ['==', op, 6], ['==', op, 7]],
                    [
                        progn,
                        ['if', ['u>', ['+', cur, 4], 'end'], [ret, 0]],
                        [
                            'let',
                            [[cnt, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 0]]], [c, i64, ['+', cur, 4]], [i, i64, 0]],
                            ['if', ['==', op, 7], ['set!', cnt, [shl, cnt, 1]]],
                            [
                                while,
                                ['<', i, cnt],
                                ['set!', c, [call, "rt_w2p_msg_free_sbins", c, 'end', ['+', depth, 1]]],
                                ['if', ['==', c, 0], [ret, 0]],
                                ['set!', i, ['+', i, 1]]
                            ],
                            [ret, c]
                        ]
                    ]
                ],
                [
                    'if',
                    ['or', ['==', op, 12], ['==', op, 21], ['==', op, 16], ['==', op, 17], ['==', op, 18]],
                    [
                        progn,
                        ['if', ['u>', ['+', cur, 4], 'end'], [ret, 0]],
                        [
                            'let*',
                            [
                                [cnt, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 0]]],
                                [p0, i64, ['+', cur, 4]],
                                [
                                    eb,
                                    i64,
                                    [
                                        'if',
                                        ['or', ['==', op, 12], ['==', op, 21]],
                                        8,
                                        ['if', ['or', ['==', op, 16], ['==', op, 17]], 4, 1]
                                    ]
                                ],
                                [db, i64, ['*', cnt, eb]]
                            ],
                            [ret, ['if', ['u>', db, ['-', 'end', p0]], 0, ['+', p0, db]]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['or', ['==', op, 13], ['==', op, 14]],
                    [
                        progn,
                        ['if', ['u>', ['+', cur, 4], 'end'], [ret, 0]],
                        [
                            'let*',
                            [
                                [nf, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 0]]],
                                [c, i64, [call, "rt_w2p_msg_free_sbins", ['+', cur, 4], 'end', ['+', depth, 1]]],
                                [db, i64, [shl, nf, 3]]
                            ],
                            [ret, ['if', ['or', ['==', c, 0], ['u>', db, ['-', 'end', c]]], 0, ['+', c, db]]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', op, 19],
                    [
                        progn,
                        ['if', ['u>', ['+', cur, 8], 'end'], [ret, 0]],
                        [
                            'let',
                            [[pend, i64, [load, i64, ['i64->ptr', cur], 0]]],
                            [
                                'if',
                                ['and', ['!=', pend, 0], ['!=', pend, 1], ['!=', pend, 2]],
                                ['call-void', "rt_w2p_fut_release_blk", pend]
                            ]
                        ],
                        [ret, [call, "rt_w2p_msg_free_sbins", ['+', cur, 8], 'end', ['+', depth, 1]]]
                    ]
                ],
                [
                    'if',
                    ['==', op, 20],
                    [
                        progn,
                        ['if', ['u>', ['+', cur, 20], 'end'], [ret, 0]],
                        [
                            'let',
                            [
                                [cnt, i64, ['+', [zext, i64, [load, i32, ['i64->ptr', cur], 16]], 1]],
                                [c, i64, ['+', cur, 20]],
                                [i, i64, 0]
                            ],
                            [
                                while,
                                ['<', i, cnt],
                                ['set!', c, [call, "rt_w2p_msg_free_sbins", c, 'end', ['+', depth, 1]]],
                                ['if', ['==', c, 0], [ret, 0]],
                                ['set!', i, ['+', i, 1]]
                            ],
                            [ret, c]
                        ]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2p_msg_free",
            [[msg, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', msg, 0], [ret]],
            [
                'let*',
                [[mp, ptr, ['i64->ptr', msg]], [fl, i64, [load, i64, mp, 16]], [ab, i64, [load, i64, mp, 8]]],
                [
                    'if',
                    ['!=', ['and', fl, 3746994889972252672], 0],
                    [
                        progn,
                        [
                            'if',
                            ['!=', ['and', [shr, fl, 58], 1], 0],
                            [
                                'call-void',
                                "rt_w2p_xf_release_refs",
                                ['+', ['+', msg, 48], [load, i64, mp, 32]],
                                [load, i64, mp, 40]
                            ]
                        ],
                        [
                            'if',
                            ['and', ['==', ['and', [shr, fl, 62], 1], 0], ['!=', ['and', [shr, fl, 60], 1], 0]],
                            [
                                'let',
                                [[plen, i64, ['and', fl, 4294967295]]],
                                [
                                    'if',
                                    ['>', plen, 0],
                                    [call, "rt_w2p_msg_free_sbins", ['+', msg, 24], ['+', ['+', msg, 24], plen], 0]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['!=', ['and', [shr, fl, 61], 1], 0],
                            [
                                'let',
                                [[tok, i64, ['and', [shr, fl, 32], 2097151]], [gen, i64, 0], [idx, i64, 0]],
                                [xadd, i64, ['i64->ptr', ['sym-addr', "rt_remote_pend"]], 0, ['-', 0, ab]],
                                ['set!', gen, [shr, tok, 8]],
                                ['set!', idx, ['and', tok, 255]],
                                [
                                    'let',
                                    [[slot_p, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_conn_pend"], [shl, idx, 3]]]]],
                                    [
                                        while,
                                        ['==', 1, 1],
                                        [
                                            'let*',
                                            [
                                                [cur, i64, ['load-acq', i64, slot_p, 0]],
                                                [cgen, i64, ['and', [shr, cur, 48], 8191]],
                                                [cnt, i64, ['and', cur, 1099511627775]]
                                            ],
                                            ['if', ['or', ['!=', cgen, gen], ['u<', cnt, ab]], [break]],
                                            ['let-mv', [[old, i64], [ok, b1]], [cas, i64, slot_p, 0, cur, ['-', cur, ab]], ['if', ok, [break]]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', ab, 256],
                    [
                        'let',
                        [[sc, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0]]],
                        [
                            'if',
                            ['!=', sc, 0],
                            [
                                'let*',
                                [
                                    [slk, i64, ['+', sc, 2128]],
                                    [slkp, ptr, ['i64->ptr', slk]],
                                    [shd_a, ptr, ['i64->ptr', ['+', sc, 2136]]]
                                ],
                                ['if', ['!=', [xchg, i64, slkp, 0, 1], 0], ['call-void', "rt_spin_lock", slk]],
                                [store, i64, mp, 0, [load, i64, shd_a, 0]],
                                [store, i64, shd_a, 0, msg],
                                ['store-rel', i64, slkp, 0, 0],
                                [ret]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', ab, ['if', ['==', ['arch-id'], 1], 16384, 4096]],
                    [
                        'let*',
                        [
                            [lk, i64, ['sym-addr', "rt_msg_slab_lock"]],
                            [lkp, ptr, ['i64->ptr', lk]],
                            [hd_a, ptr, ['i64->ptr', ['sym-addr', "rt_msg_slab_head"]]],
                            [cnt_a, ptr, ['i64->ptr', ['sym-addr', "rt_msg_slab_cnt"]]]
                        ],
                        ['if', ['!=', [xchg, i64, lkp, 0, 1], 0], ['call-void', "rt_spin_lock", lk]],
                        [
                            'let',
                            [[cnt, i64, [load, i64, cnt_a, 0]]],
                            [
                                'if',
                                ['<', cnt, ['if', ['==', ['arch-id'], 1], 64, 256]],
                                [
                                    progn,
                                    [store, i64, mp, 0, [load, i64, hd_a, 0]],
                                    [store, i64, hd_a, 0, msg],
                                    [store, i64, cnt_a, 0, ['+', cnt, 1]],
                                    ['store-rel', i64, lkp, 0, 0],
                                    [ret]
                                ]
                            ]
                        ],
                        ['store-rel', i64, lkp, 0, 0]
                    ]
                ],
                [tailcall, "rt_w2p_xf_blk_release", msg, ab]
            ]
        ],
        [
            routine,
            "rt_w2p_fut_drain_dead",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[tab, i64, [load, i64, ['i64->ptr', ['+', tc, 69720]], 0]]],
                ['if', ['==', tab, 0], [ret]],
                [
                    'let',
                    [[cur, i64, [load, i64, ['i64->ptr', tab], 16]]],
                    ['if', ['==', cur, 0], [ret]],
                    [store, i64, ['i64->ptr', tab], 16, 0],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            'let*',
                            [
                                [nxt, i64, [load, i64, ['i64->ptr', cur], 0]],
                                [enc, i64, ['load-acq', i64, ['i64->ptr', ['+', cur, 40]], 0]]
                            ],
                            [
                                'if',
                                ['and', ['!=', ['and', enc, 7], 0], ['!=', enc, 7]],
                                ['call-void', "rt_w2p_msg_free", ['and', enc, -8]]
                            ],
                            [store, i64, ['i64->ptr', cur], 8, ['if', ['==', ['arch-id'], 1], 16384, 4096]],
                            [store, i64, ['i64->ptr', cur], 16, 0],
                            ['call-void', "rt_w2p_msg_free", cur],
                            ['set!', cur, nxt]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_sbin_register_tc",
            [[tc, i64], [m, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tab, i64, [load, i64, ['i64->ptr', ['+', tc, 69648]], 0]]],
                [
                    'if',
                    ['!=', tab, 0],
                    [
                        'let',
                        [
                            [len, i64, [load, i64, ['i64->ptr', tab], 8]],
                            [cap, i64, [load, i64, ['i64->ptr', tab], 0]],
                            [ep, i64, ['+', tab, 16]],
                            [i, i64, 0]
                        ],
                        [
                            while,
                            ['<', i, len],
                            ['if', ['==', [load, i64, ['i64->ptr', ep], [shl, i, 4]], m], [ret, 1]],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [
                            'if',
                            ['>=', len, cap],
                            [
                                'let*',
                                [
                                    [old_bytes, i64, ['and', ['+', ['+', 16, [shl, cap, 4]], 4095], -4096]],
                                    [new_bytes, i64, [shl, old_bytes, 1]],
                                    [new_cap, i64, [shr, ['-', new_bytes, 16], 4]],
                                    [ntab, i64, [sys, mmap, 0, new_bytes, 3, 34, -1, 0]]
                                ],
                                ['if', ['or', ['<=', ntab, 0], ['u>', ntab, -4096]], [ret, 0]],
                                [memcpy, ['i64->ptr', ntab], ['i64->ptr', tab], ['+', 16, [shl, len, 4]]],
                                ['sys-void', munmap, tab, old_bytes],
                                [store, i64, ['i64->ptr', ntab], 0, new_cap],
                                [store, i64, ['i64->ptr', ['+', tc, 69648]], 0, ntab],
                                ['set!', tab, ntab]
                            ]
                        ]
                    ],
                    [
                        progn,
                        ['set!', tab, [sys, mmap, 0, 4096, 3, 34, -1, 0]],
                        ['if', ['or', ['<=', tab, 0], ['u>', tab, -4096]], [ret, 0]],
                        [store, i64, ['i64->ptr', tab], 0, 255],
                        [store, i64, ['i64->ptr', tab], 8, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 69648]], 0, tab]
                    ]
                ],
                [
                    'let*',
                    [[len2, i64, [load, i64, ['i64->ptr', tab], 8]], [woff, i64, [shl, len2, 4]]],
                    [store, i64, ['i64->ptr', ['+', tab, 16]], woff, m],
                    [store, i64, ['i64->ptr', ['+', tab, 16]], ['+', woff, 8], 0],
                    [store, i64, ['i64->ptr', tab], 8, ['+', len2, 1]],
                    [xadd, i64, ['i64->ptr', m], 8, 1],
                    [
                        store,
                        i64,
                        ['i64->ptr', ['+', tc, 69704]],
                        0,
                        ['+', [load, i64, ['i64->ptr', ['+', tc, 69704]], 0], [load, i64, ['i64->ptr', m], 0]]
                    ],
                    [
                        store,
                        i64,
                        ['i64->ptr', ['+', tc, 69712]],
                        0,
                        ['+', [load, i64, ['i64->ptr', ['+', tc, 69712]], 0], 1]
                    ],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_sbin_register",
            [[m, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_w2p_sbin_register_tc", ['tc-load', base], m]
        ],
        [
            routine,
            "rt_w2p_sbin_release_all_tc",
            [[tc, i64], [unmap_tab, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [store, i64, ['i64->ptr', ['+', tc, 69704]], 0, 0],
            [store, i64, ['i64->ptr', ['+', tc, 69712]], 0, 0],
            [
                'let',
                [[tab, i64, [load, i64, ['i64->ptr', ['+', tc, 69648]], 0]]],
                ['if', ['==', tab, 0], [ret]],
                [
                    'let',
                    [
                        [len, i64, [load, i64, ['i64->ptr', tab], 8]],
                        [cap, i64, [load, i64, ['i64->ptr', tab], 0]],
                        [ep, i64, ['+', tab, 16]],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<', i, len],
                        [
                            'let',
                            [[m, i64, [load, i64, ['i64->ptr', ep], [shl, i, 4]]]],
                            [
                                'if',
                                ['==', [xadd, i64, ['i64->ptr', m], 8, -1], 1],
                                [
                                    impl,
                                    [apple, ['call-void', "rt_pal_munmap_raw", m, [load, i64, ['i64->ptr', m], 0]]],
                                    [portable, ['sys-void', munmap, m, [load, i64, ['i64->ptr', m], 0]]]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [store, i64, ['i64->ptr', tab], 8, 0],
                    [
                        'if',
                        ['!=', unmap_tab, 0],
                        [
                            'let',
                            [[bytes, i64, ['and', ['+', ['+', 16, [shl, cap, 4]], 4095], -4096]]],
                            [store, i64, ['i64->ptr', ['+', tc, 69648]], 0, 0],
                            [
                                impl,
                                [apple, ['call-void', "rt_pal_munmap_raw", tab, bytes]],
                                [portable, ['sys-void', munmap, tab, bytes]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_sbin_release_all",
            [[unmap_tab, i64]],
            '->',
            nil,
            [attrs, noguard],
            [tailcall, "rt_w2p_sbin_release_all_tc", ['tc-load', base], unmap_tab]
        ],
        [
            routine,
            "rt_w2p_enc_abort",
            [[est, i64], [err_kind, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [ep, ptr, ['i64->ptr', est]],
                    [m, i64, [load, i64, ep, 0]],
                    [used, i64, [load, i64, ep, 8]],
                    [no_throw, i64, [load, i64, ep, 32]]
                ],
                [store, i64, ep, 40, err_kind],
                [
                    'if',
                    ['!=', m, 0],
                    [
                        'let',
                        [[old_fl, i64, [load, i64, ['i64->ptr', m], 16]]],
                        [store, i64, ['i64->ptr', m], 16, ['or', ['and', old_fl, [shl, 1, 60]], used]],
                        [store, i64, ep, 0, 0],
                        ['call-void', "rt_w2p_msg_free", m]
                    ]
                ],
                ['if', ['!=', no_throw, 0], [ret]],
                [
                    'if',
                    ['==', err_kind, 1],
                    ['call-void', "rt_prim_oob"],
                    [
                        'if',
                        ['==', err_kind, 2],
                        ['call-void', "rt_gc_oom"],
                        [
                            'if',
                            ['==', err_kind, 3],
                            ['call-void', "rt_sb_stack_err"],
                            [
                                'if',
                                ['==', err_kind, 4],
                                ['call-void', "rt_sandbox_fuel_err"],
                                ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_unser"]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_enc_reserve",
            [[est, i64], [need, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[ep, ptr, ['i64->ptr', est]], [old_msg, i64, [load, i64, ep, 0]]],
                ['if', ['==', old_msg, 0], [ret]],
                [
                    'let*',
                    [[used, i64, [load, i64, ep, 8]], [cap, i64, [load, i64, ep, 16]], ['rem', i64, ['-', cap, used]]],
                    ['if', ['u>=', 'rem', need], [ret]],
                    [
                        'let*',
                        [
                            [is_rem, i64, [load, i64, ep, 24]],
                            [lim, i64, ['if', ['==', is_rem, 1], 16781312, 67108864]],
                            [old_ab, i64, [load, i64, ['i64->ptr', old_msg], 8]],
                            [req, i64, ['+', ['+', 24, used], need]],
                            [new_ab, i64, [shl, old_ab, 1]]
                        ],
                        [while, ['u<', new_ab, req], ['set!', new_ab, [shl, new_ab, 1]]],
                        ['set!', new_ab, ['and', ['+', new_ab, 4095], -4096]],
                        ['if', ['u>', new_ab, lim], [progn, ['call-void', "rt_w2p_enc_abort", est, 0], [ret]]],
                        [
                            'let',
                            [[nm, i64, [call, "rt_w2p_msg_alloc", ['-', new_ab, 24]]]],
                            ['if', ['==', nm, 0], [progn, ['call-void', "rt_w2p_enc_abort", est, 2], [ret]]],
                            [memcpy, ['i64->ptr', nm], ['i64->ptr', old_msg], ['+', 24, used]],
                            [store, i64, ['i64->ptr', nm], 8, new_ab],
                            [store, i64, ['i64->ptr', old_msg], 16, 0],
                            ['call-void', "rt_w2p_msg_free", old_msg],
                            [
                                'let',
                                [[ep2, ptr, ['i64->ptr', est]]],
                                [store, i64, ep2, 0, nm],
                                [store, i64, ep2, 16, ['-', new_ab, 24]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_enc_u8",
            [[est, i64], [b, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[m, i64, [load, i64, ['i64->ptr', est], 0]], [u, i64, [load, i64, ['i64->ptr', est], 8]]],
                [
                    'if',
                    ['or', ['==', m, 0], ['u>=', u, [load, i64, ['i64->ptr', est], 16]]],
                    [
                        progn,
                        ['call-void', "rt_w2p_enc_reserve", est, 1],
                        ['set!', m, [load, i64, ['i64->ptr', est], 0]],
                        ['if', ['==', m, 0], [ret]]
                    ]
                ],
                [store, i8, ['i64->ptr', ['+', m, 24]], u, [trunc, i8, b]],
                [store, i64, ['i64->ptr', est], 8, ['+', u, 1]]
            ]
        ],
        [
            routine,
            "rt_w2p_enc_u32",
            [[est, i64], [v, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[m, i64, [load, i64, ['i64->ptr', est], 0]], [u, i64, [load, i64, ['i64->ptr', est], 8]]],
                [
                    'if',
                    ['or', ['==', m, 0], ['u>', ['+', u, 4], [load, i64, ['i64->ptr', est], 16]]],
                    [
                        progn,
                        ['call-void', "rt_w2p_enc_reserve", est, 4],
                        ['set!', m, [load, i64, ['i64->ptr', est], 0]],
                        ['if', ['==', m, 0], [ret]]
                    ]
                ],
                [store, i32, ['i64->ptr', ['+', m, 24]], u, [trunc, i32, v]],
                [store, i64, ['i64->ptr', est], 8, ['+', u, 4]]
            ]
        ],
        [
            routine,
            "rt_w2p_enc_u64",
            [[est, i64], [v, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[m, i64, [load, i64, ['i64->ptr', est], 0]], [u, i64, [load, i64, ['i64->ptr', est], 8]]],
                [
                    'if',
                    ['or', ['==', m, 0], ['u>', ['+', u, 8], [load, i64, ['i64->ptr', est], 16]]],
                    [
                        progn,
                        ['call-void', "rt_w2p_enc_reserve", est, 8],
                        ['set!', m, [load, i64, ['i64->ptr', est], 0]],
                        ['if', ['==', m, 0], [ret]]
                    ]
                ],
                [store, i64, ['i64->ptr', ['+', m, 24]], u, v],
                [store, i64, ['i64->ptr', est], 8, ['+', u, 8]]
            ]
        ],
        [
            routine,
            "rt_w2p_enc_bytes",
            [[est, i64], [src, i64], [n, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['<=', n, 0], [ret]],
            [
                'let*',
                [[ep, ptr, ['i64->ptr', est]], [m, i64, [load, i64, ep, 0]], [u, i64, [load, i64, ep, 8]]],
                [
                    'if',
                    ['or', ['==', m, 0], ['u>', ['+', u, n], [load, i64, ep, 16]]],
                    [
                        progn,
                        ['call-void', "rt_w2p_enc_reserve", est, n],
                        ['set!', m, [load, i64, ['i64->ptr', est], 0]],
                        ['if', ['==', m, 0], [ret]]
                    ]
                ],
                [
                    'let',
                    [[dst, i64, ['+', ['+', m, 24], u]]],
                    [
                        'if',
                        ['<', n, 64],
                        [
                            'let',
                            [[dp, ptr, ['i64->ptr', dst]], [sp, ptr, ['i64->ptr', src]], [k, i64, 0]],
                            [while, ['<=', ['+', k, 8], n], [store, i64, dp, k, [load, i64, sp, k]], ['set!', k, ['+', k, 8]]],
                            [while, ['<', k, n], [store, i8, dp, k, [load, i8, sp, k]], ['set!', k, ['+', k, 1]]]
                        ],
                        [memcpy, ['i64->ptr', dst], ['i64->ptr', src], n]
                    ]
                ],
                [store, i64, ['i64->ptr', est], 8, ['+', u, n]]
            ]
        ],
        [
            routine,
            "rt_w2p_enc_str",
            [[est, i64], [s, val]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [w, i64, ['val->i64', s]],
                    [obj, i64, ['-', w, 2]],
                    [hdr, i64, [load, i64, ['i64->ptr', obj], 0]],
                    [slen, i64, [load, i64, ['i64->ptr', obj], 8]],
                    [is_rem, i64, [load, i64, ['i64->ptr', est], 24]]
                ],
                [
                    'if',
                    ['and', ['==', is_rem, 0], ['u>=', slen, 4096]],
                    [
                        progn,
                        [
                            'if',
                            ['==', ['and', hdr, 248], 144],
                            [
                                progn,
                                ['call-void', "rt_w2p_enc_reserve", est, 9],
                                ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]],
                                [xadd, i64, ['i64->ptr', ['-', obj, 16]], 8, 1],
                                ['call-void', "rt_w2p_enc_u8", est, 10],
                                ['call-void', "rt_w2p_enc_u64", est, w],
                                [
                                    'let',
                                    [[m_cur, i64, [load, i64, ['i64->ptr', est], 0]]],
                                    [
                                        'if',
                                        ['!=', m_cur, 0],
                                        [store, i64, ['i64->ptr', m_cur], 16, ['or', [load, i64, ['i64->ptr', m_cur], 16], [shl, 1, 60]]]
                                    ]
                                ],
                                [ret]
                            ]
                        ],
                        ['if', ['u>', slen, 67108864], [progn, ['call-void', "rt_w2p_enc_abort", est, 1], [ret]]],
                        ['call-void', "rt_w2p_enc_reserve", est, 9],
                        ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]],
                        [
                            'let*',
                            [[mbytes, i64, ['and', ['+', slen, 4128], -4096]], [m, i64, [sys, mmap, 0, mbytes, 3, 34, -1, 0]]],
                            [
                                'if',
                                ['or', ['<=', m, 0], ['u>', m, -4096]],
                                [progn, ['call-void', "rt_w2p_enc_abort", est, 2], [ret]]
                            ],
                            [
                                'let*',
                                [
                                    [mp, ptr, ['i64->ptr', m]],
                                    [atotb, i64, ['and', ['+', slen, 24], -8]],
                                    [shdr, i64, ['or', [shl, atotb, 8], 144]],
                                    [obj2, i64, ['-', ['val->i64', s], 2]]
                                ],
                                [store, i64, mp, 0, mbytes],
                                [store, i64, mp, 8, 1],
                                [store, i64, mp, 16, shdr],
                                [store, i64, mp, 24, slen],
                                [memcpy, ['i64->ptr', ['+', m, 32]], ['i64->ptr', ['+', obj2, 16]], slen],
                                [store, i8, ['i64->ptr', ['+', m, 32]], slen, [trunc, i8, 0]],
                                ['call-void', "rt_w2p_enc_u8", est, 10],
                                ['call-void', "rt_w2p_enc_u64", est, ['or', ['+', m, 16], 2]],
                                [
                                    'let',
                                    [[m_cur, i64, [load, i64, ['i64->ptr', est], 0]]],
                                    [
                                        'if',
                                        ['!=', m_cur, 0],
                                        [store, i64, ['i64->ptr', m_cur], 16, ['or', [load, i64, ['i64->ptr', m_cur], 16], [shl, 1, 60]]]
                                    ]
                                ],
                                [ret]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [ep, ptr, ['i64->ptr', est]],
                        [m, i64, [load, i64, ep, 0]],
                        [u, i64, [load, i64, ep, 8]],
                        [need, i64, ['+', 5, slen]]
                    ],
                    [
                        'if',
                        ['or', ['==', m, 0], ['u>', ['+', u, need], [load, i64, ep, 16]]],
                        [
                            progn,
                            ['call-void', "rt_w2p_enc_reserve", est, need],
                            ['set!', m, [load, i64, ['i64->ptr', est], 0]],
                            ['if', ['==', m, 0], [ret]]
                        ]
                    ],
                    [
                        'let*',
                        [[bp, i64, ['+', ['+', m, 24], u]], [src, i64, ['+', ['-', ['val->i64', s], 2], 16]]],
                        [store, i8, ['i64->ptr', bp], 0, [trunc, i8, 3]],
                        [store, i32, ['i64->ptr', bp], 1, [trunc, i32, slen]],
                        [
                            'if',
                            ['<', slen, 64],
                            [
                                'let',
                                [[dp, ptr, ['i64->ptr', ['+', bp, 5]]], [sp, ptr, ['i64->ptr', src]], [k, i64, 0]],
                                [
                                    while,
                                    ['<=', ['+', k, 8], slen],
                                    [store, i64, dp, k, [load, i64, sp, k]],
                                    ['set!', k, ['+', k, 8]]
                                ],
                                [while, ['<', k, slen], [store, i8, dp, k, [load, i8, sp, k]], ['set!', k, ['+', k, 1]]]
                            ],
                            [memcpy, ['i64->ptr', ['+', bp, 5]], ['i64->ptr', src], slen]
                        ],
                        [store, i64, ['i64->ptr', est], 8, ['+', u, need]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_enc_hnode",
            [[est, i64], [hn, val], [depth, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', hn]]],
                ['if', ['==', w, 7], [ret]],
                [
                    'let',
                    [
                        [tg, i64, ['and', w, 7]],
                        [sb_fast, b1, ['and', ['!=', ['tc-load', sandbox], 2], ['<=', depth, 256]]]
                    ],
                    [
                        'if',
                        ['==', tg, 1],
                        [
                            'let*',
                            [
                                [pp, ptr, ['i64->ptr', ['-', w, 1]]],
                                [pk, val, [load, val, pp, 8]],
                                [pv, val, [load, val, pp, 16]]
                            ],
                            ['call-void', "rt_w2p_enc_val", est, pk, depth],
                            ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]],
                            ['call-void', "rt_w2p_enc_val", est, pv, depth],
                            [ret]
                        ]
                    ],
                    ['if', ['!=', tg, 5], [ret]],
                    [
                        'let*',
                        [[totb, i64, [shr, [load, i64, ['i64->ptr', ['-', w, 5]], 0], 8]], [off, i64, 16]],
                        [
                            while,
                            ['u<', off, totb],
                            [
                                'let*',
                                [[el, val, [load, val, ['i64->ptr', ['-', ['val->i64', hn], 5]], off]], [ew, i64, ['val->i64', el]]],
                                [
                                    'if',
                                    ['==', ['and', ew, 7], 1],
                                    [
                                        'let*',
                                        [
                                            [pp, ptr, ['i64->ptr', ['-', ew, 1]]],
                                            [pk, val, [load, val, pp, 8]],
                                            [pv, val, [load, val, pp, 16]],
                                            [pkw, i64, ['val->i64', pk]],
                                            [kdone, i64, 0]
                                        ],
                                        [
                                            'if',
                                            sb_fast,
                                            [
                                                'let*',
                                                [
                                                    [ep, ptr, ['i64->ptr', est]],
                                                    [m, i64, [load, i64, ep, 0]],
                                                    [u, i64, [load, i64, ep, 8]],
                                                    [cap, i64, [load, i64, ep, 16]]
                                                ],
                                                ['if', ['==', m, 0], [ret]],
                                                [
                                                    'if',
                                                    ['==', ['and', pkw, 7], 3],
                                                    [
                                                        'let*',
                                                        [
                                                            [ns, val, [load, val, ['i64->ptr', ['-', pkw, 3]], 8]],
                                                            [no, i64, ['-', ['val->i64', ns], 2]],
                                                            [nl, i64, [load, i64, ['i64->ptr', no], 8]]
                                                        ],
                                                        [
                                                            'if',
                                                            ['and', ['u<=', nl, 56], ['u<=', ['+', ['+', u, 13], nl], cap]],
                                                            [
                                                                'let',
                                                                [[bp, i64, ['+', ['+', m, 24], u]]],
                                                                [store, i8, ['i64->ptr', bp], 0, [trunc, i8, 4]],
                                                                [store, i32, ['i64->ptr', bp], 1, [trunc, i32, nl]],
                                                                [
                                                                    'let',
                                                                    [[dp, ptr, ['i64->ptr', ['+', bp, 5]]], [sp, ptr, ['i64->ptr', ['+', no, 16]]], [k, i64, 0]],
                                                                    [while, ['<', k, nl], [store, i64, dp, k, [load, i64, sp, k]], ['set!', k, ['+', k, 8]]]
                                                                ],
                                                                [store, i64, ep, 8, ['+', ['+', u, 5], nl]],
                                                                ['set!', kdone, 1]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        ['and', ['==', ['and', pkw, 7], 0], ['u<=', ['+', u, 9], cap]],
                                                        [
                                                            'let',
                                                            [[bp, ptr, ['i64->ptr', ['+', ['+', m, 24], u]]]],
                                                            [store, i8, bp, 0, [trunc, i8, 1]],
                                                            [store, i64, bp, 1, [sar, pkw, 3]],
                                                            [store, i64, ep, 8, ['+', u, 9]],
                                                            ['set!', kdone, 1]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        ['if', ['==', kdone, 0], ['call-void', "rt_w2p_enc_val", est, pk, depth]],
                                        [
                                            'let*',
                                            [[ep, ptr, ['i64->ptr', est]], [m, i64, [load, i64, ep, 0]], [vdone, i64, 0]],
                                            ['if', ['==', m, 0], [ret]],
                                            [
                                                'if',
                                                sb_fast,
                                                [
                                                    'let',
                                                    [[pvw, i64, ['val->i64', pv]], [u, i64, [load, i64, ep, 8]], [cap, i64, [load, i64, ep, 16]]],
                                                    [
                                                        'if',
                                                        ['and', ['==', ['and', pvw, 7], 0], ['u<=', ['+', u, 9], cap]],
                                                        [
                                                            'let',
                                                            [[bp, ptr, ['i64->ptr', ['+', ['+', m, 24], u]]]],
                                                            [store, i8, bp, 0, [trunc, i8, 1]],
                                                            [store, i64, bp, 1, [sar, pvw, 3]],
                                                            [store, i64, ep, 8, ['+', u, 9]],
                                                            ['set!', vdone, 1]
                                                        ],
                                                        [
                                                            'if',
                                                            ['and', ['==', pvw, 7], ['u<', u, cap]],
                                                            [
                                                                progn,
                                                                [store, i8, ['i64->ptr', ['+', m, 24]], u, [trunc, i8, 0]],
                                                                [store, i64, ep, 8, ['+', u, 1]],
                                                                ['set!', vdone, 1]
                                                            ],
                                                            [
                                                                'if',
                                                                ['==', ['and', pvw, 7], 2],
                                                                [
                                                                    'let*',
                                                                    [[so, i64, ['-', pvw, 2]], [sl, i64, [load, i64, ['i64->ptr', so], 8]]],
                                                                    [
                                                                        'if',
                                                                        ['and', ['u<=', sl, 56], ['u<=', ['+', ['+', u, 13], sl], cap]],
                                                                        [
                                                                            'let',
                                                                            [[bp, i64, ['+', ['+', m, 24], u]]],
                                                                            [store, i8, ['i64->ptr', bp], 0, [trunc, i8, 3]],
                                                                            [store, i32, ['i64->ptr', bp], 1, [trunc, i32, sl]],
                                                                            [
                                                                                'let',
                                                                                [[dp, ptr, ['i64->ptr', ['+', bp, 5]]], [sp, ptr, ['i64->ptr', ['+', so, 16]]], [k, i64, 0]],
                                                                                [while, ['<', k, sl], [store, i64, dp, k, [load, i64, sp, k]], ['set!', k, ['+', k, 8]]]
                                                                            ],
                                                                            [store, i64, ep, 8, ['+', ['+', u, 5], sl]],
                                                                            ['set!', vdone, 1]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    'if',
                                                                    ['==', ['and', pvw, 7], 3],
                                                                    [
                                                                        'let*',
                                                                        [
                                                                            [ns, val, [load, val, ['i64->ptr', ['-', pvw, 3]], 8]],
                                                                            [no, i64, ['-', ['val->i64', ns], 2]],
                                                                            [nl, i64, [load, i64, ['i64->ptr', no], 8]]
                                                                        ],
                                                                        [
                                                                            'if',
                                                                            ['and', ['u<=', nl, 56], ['u<=', ['+', ['+', u, 13], nl], cap]],
                                                                            [
                                                                                'let',
                                                                                [[bp, i64, ['+', ['+', m, 24], u]]],
                                                                                [store, i8, ['i64->ptr', bp], 0, [trunc, i8, 4]],
                                                                                [store, i32, ['i64->ptr', bp], 1, [trunc, i32, nl]],
                                                                                [
                                                                                    'let',
                                                                                    [[dp, ptr, ['i64->ptr', ['+', bp, 5]]], [sp, ptr, ['i64->ptr', ['+', no, 16]]], [k, i64, 0]],
                                                                                    [while, ['<', k, nl], [store, i64, dp, k, [load, i64, sp, k]], ['set!', k, ['+', k, 8]]]
                                                                                ],
                                                                                [store, i64, ep, 8, ['+', ['+', u, 5], nl]],
                                                                                ['set!', vdone, 1]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['==', vdone, 0],
                                                [
                                                    progn,
                                                    ['call-void', "rt_w2p_enc_val", est, pv, depth],
                                                    ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', ['and', ew, 7], 5],
                                        [
                                            progn,
                                            ['call-void', "rt_w2p_enc_hnode", est, el, depth],
                                            ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', off, ['+', off, 8]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_enc_val",
            [[est, i64], [v, val], [depth, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[tc, i64, ['tc-load', base]], [slim, i64, ['tc-load', 'stack-limit']]],
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', ['+', tc, 320]], 0], 2],
                    [
                        'let',
                        [[f, i64, ['-', [load, i64, ['i64->ptr', ['+', tc, 328]], 0], 1]]],
                        [store, i64, ['i64->ptr', ['+', tc, 328]], 0, f],
                        ['if', ['<', f, 0], [progn, ['call-void', "rt_w2p_enc_abort", est, 4], [ret]]]
                    ]
                ],
                [
                    'if',
                    ['and', ['!=', slim, 0], ['u<=', ['fp-get'], slim]],
                    [progn, ['call-void', "rt_w2p_enc_abort", est, 3], [ret]]
                ]
            ],
            ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]],
            ['if', ['>', depth, 256], [progn, ['call-void', "rt_w2p_enc_abort", est, 0], [ret]]],
            [
                'let*',
                [[w, i64, ['val->i64', v]], [tg, i64, ['and', w, 7]]],
                [
                    'if',
                    ['==', tg, 0],
                    [
                        'let*',
                        [[ep, ptr, ['i64->ptr', est]], [m, i64, [load, i64, ep, 0]], [u, i64, [load, i64, ep, 8]]],
                        [
                            'if',
                            ['u<=', ['+', u, 9], [load, i64, ep, 16]],
                            [
                                'let',
                                [[bp, ptr, ['i64->ptr', ['+', ['+', m, 24], u]]]],
                                [store, i8, bp, 0, [trunc, i8, 1]],
                                [store, i64, bp, 1, [sar, w, 3]],
                                [store, i64, ep, 8, ['+', u, 9]],
                                [ret]
                            ]
                        ],
                        ['call-void', "rt_w2p_enc_u8", est, 1],
                        ['call-void', "rt_w2p_enc_u64", est, [sar, w, 3]],
                        [ret]
                    ]
                ],
                [
                    'if',
                    ['==', w, 7],
                    [
                        'let*',
                        [[ep, ptr, ['i64->ptr', est]], [m, i64, [load, i64, ep, 0]], [u, i64, [load, i64, ep, 8]]],
                        [
                            'if',
                            ['u<', u, [load, i64, ep, 16]],
                            [
                                progn,
                                [store, i8, ['i64->ptr', ['+', m, 24]], u, [trunc, i8, 0]],
                                [store, i64, ep, 8, ['+', u, 1]],
                                [ret]
                            ]
                        ],
                        ['call-void', "rt_w2p_enc_u8", est, 0],
                        [ret]
                    ]
                ],
                [
                    'if',
                    ['==', tg, 1],
                    [
                        'let',
                        [[cur, val, v], [sb_fast, b1, ['and', ['!=', ['tc-load', sandbox], 2], ['<', depth, 256]]]],
                        [
                            while,
                            ['==', ['and', ['val->i64', cur], 7], 1],
                            [
                                'let*',
                                [
                                    [cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 1]]],
                                    [hd, val, [load, val, cp, 8]],
                                    [tl, val, [load, val, cp, 16]],
                                    [hw, i64, ['val->i64', hd]],
                                    [htg, i64, ['and', hw, 7]],
                                    [ep, ptr, ['i64->ptr', est]],
                                    [m, i64, [load, i64, ep, 0]],
                                    [u, i64, [load, i64, ep, 8]],
                                    [cap, i64, [load, i64, ep, 16]],
                                    [done, i64, 0]
                                ],
                                ['if', ['==', m, 0], [ret]],
                                [
                                    'if',
                                    sb_fast,
                                    [
                                        'if',
                                        ['and', ['==', htg, 0], ['u<=', ['+', u, 10], cap]],
                                        [
                                            'let',
                                            [[bp, ptr, ['i64->ptr', ['+', ['+', m, 24], u]]]],
                                            [store, i8, bp, 0, [trunc, i8, 5]],
                                            [store, i8, bp, 1, [trunc, i8, 1]],
                                            [store, i64, bp, 2, [sar, hw, 3]],
                                            [store, i64, ep, 8, ['+', u, 10]],
                                            ['set!', done, 1]
                                        ],
                                        [
                                            'if',
                                            ['and', ['==', hw, 7], ['u<=', ['+', u, 2], cap]],
                                            [
                                                'let',
                                                [[bp, ptr, ['i64->ptr', ['+', ['+', m, 24], u]]]],
                                                [store, i8, bp, 0, [trunc, i8, 5]],
                                                [store, i8, bp, 1, [trunc, i8, 0]],
                                                [store, i64, ep, 8, ['+', u, 2]],
                                                ['set!', done, 1]
                                            ],
                                            [
                                                'if',
                                                ['==', htg, 3],
                                                [
                                                    'let*',
                                                    [
                                                        [ns, val, [load, val, ['i64->ptr', ['-', hw, 3]], 8]],
                                                        [no, i64, ['-', ['val->i64', ns], 2]],
                                                        [nl, i64, [load, i64, ['i64->ptr', no], 8]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['and', ['u<=', nl, 56], ['u<=', ['+', ['+', u, 14], nl], cap]],
                                                        [
                                                            'let',
                                                            [[bp, i64, ['+', ['+', m, 24], u]]],
                                                            [store, i8, ['i64->ptr', bp], 0, [trunc, i8, 5]],
                                                            [store, i8, ['i64->ptr', bp], 1, [trunc, i8, 4]],
                                                            [store, i32, ['i64->ptr', bp], 2, [trunc, i32, nl]],
                                                            [
                                                                'let',
                                                                [[dp, ptr, ['i64->ptr', ['+', bp, 6]]], [sp, ptr, ['i64->ptr', ['+', no, 16]]], [k, i64, 0]],
                                                                [while, ['<', k, nl], [store, i64, dp, k, [load, i64, sp, k]], ['set!', k, ['+', k, 8]]]
                                                            ],
                                                            [store, i64, ep, 8, ['+', ['+', u, 6], nl]],
                                                            ['set!', done, 1]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    ['==', htg, 2],
                                                    [
                                                        'let*',
                                                        [[so, i64, ['-', hw, 2]], [sl, i64, [load, i64, ['i64->ptr', so], 8]]],
                                                        [
                                                            'if',
                                                            ['and', ['u<=', sl, 56], ['u<=', ['+', ['+', u, 14], sl], cap]],
                                                            [
                                                                'let',
                                                                [[bp, i64, ['+', ['+', m, 24], u]]],
                                                                [store, i8, ['i64->ptr', bp], 0, [trunc, i8, 5]],
                                                                [store, i8, ['i64->ptr', bp], 1, [trunc, i8, 3]],
                                                                [store, i32, ['i64->ptr', bp], 2, [trunc, i32, sl]],
                                                                [
                                                                    'let',
                                                                    [[dp, ptr, ['i64->ptr', ['+', bp, 6]]], [sp, ptr, ['i64->ptr', ['+', so, 16]]], [k, i64, 0]],
                                                                    [while, ['<', k, sl], [store, i64, dp, k, [load, i64, sp, k]], ['set!', k, ['+', k, 8]]]
                                                                ],
                                                                [store, i64, ep, 8, ['+', ['+', u, 6], sl]],
                                                                ['set!', done, 1]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', done, 0],
                                    [
                                        progn,
                                        [
                                            'if',
                                            ['u<', u, cap],
                                            [
                                                progn,
                                                [store, i8, ['i64->ptr', ['+', m, 24]], u, [trunc, i8, 5]],
                                                [store, i64, ep, 8, ['+', u, 1]]
                                            ],
                                            [
                                                progn,
                                                ['call-void', "rt_w2p_enc_u8", est, 5],
                                                ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]]
                                            ]
                                        ],
                                        ['call-void', "rt_w2p_enc_val", est, hd, ['+', depth, 1]],
                                        ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]]
                                    ]
                                ],
                                ['set!', cur, tl]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [cw, i64, ['val->i64', cur]],
                                [ep, ptr, ['i64->ptr', est]],
                                [m, i64, [load, i64, ep, 0]],
                                [u, i64, [load, i64, ep, 8]]
                            ],
                            ['if', ['==', m, 0], [ret]],
                            [
                                'if',
                                ['and', sb_fast, ['==', cw, 7], ['u<', u, [load, i64, ep, 16]]],
                                [
                                    progn,
                                    [store, i8, ['i64->ptr', ['+', m, 24]], u, [trunc, i8, 0]],
                                    [store, i64, ep, 8, ['+', u, 1]],
                                    [ret]
                                ]
                            ]
                        ],
                        ['call-void', "rt_w2p_enc_val", est, cur, ['+', depth, 1]],
                        [ret]
                    ]
                ],
                [
                    'if',
                    ['==', tg, 3],
                    [
                        'let*',
                        [
                            [ns, val, [load, val, ['i64->ptr', ['-', w, 3]], 8]],
                            [no, i64, ['-', ['val->i64', ns], 2]],
                            [nl, i64, [load, i64, ['i64->ptr', no], 8]],
                            [ep, ptr, ['i64->ptr', est]],
                            [m, i64, [load, i64, ep, 0]],
                            [u, i64, [load, i64, ep, 8]],
                            [need, i64, ['+', 5, nl]]
                        ],
                        [
                            'if',
                            ['or', ['==', m, 0], ['u>', ['+', u, need], [load, i64, ep, 16]]],
                            [
                                progn,
                                ['call-void', "rt_w2p_enc_reserve", est, need],
                                ['set!', m, [load, i64, ['i64->ptr', est], 0]],
                                ['if', ['==', m, 0], [ret]]
                            ]
                        ],
                        [
                            'let',
                            [[bp, i64, ['+', ['+', m, 24], u]], [cap2, i64, [load, i64, ['i64->ptr', est], 16]]],
                            [store, i8, ['i64->ptr', bp], 0, [trunc, i8, 4]],
                            [store, i32, ['i64->ptr', bp], 1, [trunc, i32, nl]],
                            [
                                'if',
                                ['and', ['<', nl, 64], ['u<=', ['+', ['+', u, need], 8], cap2]],
                                [
                                    'let',
                                    [[dp, ptr, ['i64->ptr', ['+', bp, 5]]], [sp, ptr, ['i64->ptr', ['+', no, 16]]], [k, i64, 0]],
                                    [while, ['<', k, nl], [store, i64, dp, k, [load, i64, sp, k]], ['set!', k, ['+', k, 8]]]
                                ],
                                [memcpy, ['i64->ptr', ['+', bp, 5]], ['i64->ptr', ['+', no, 16]], nl]
                            ],
                            [store, i64, ['i64->ptr', est], 8, ['+', u, need]],
                            [ret]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', tg, 2],
                    [
                        'let*',
                        [
                            [obj, i64, ['-', w, 2]],
                            [slen, i64, [load, i64, ['i64->ptr', obj], 8]],
                            [ep, ptr, ['i64->ptr', est]]
                        ],
                        [
                            'if',
                            ['and', ['==', [load, i64, ep, 24], 0], ['u>=', slen, 4096]],
                            [progn, ['call-void', "rt_w2p_enc_str", est, v], [ret]]
                        ],
                        [
                            'let',
                            [[m, i64, [load, i64, ep, 0]], [u, i64, [load, i64, ep, 8]], [need, i64, ['+', 5, slen]]],
                            [
                                'if',
                                ['or', ['==', m, 0], ['u>', ['+', u, need], [load, i64, ep, 16]]],
                                [
                                    progn,
                                    ['call-void', "rt_w2p_enc_reserve", est, need],
                                    ['set!', m, [load, i64, ['i64->ptr', est], 0]],
                                    ['if', ['==', m, 0], [ret]]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [bp, i64, ['+', ['+', m, 24], u]],
                                    [src, i64, ['+', ['-', ['val->i64', v], 2], 16]],
                                    [cap2, i64, [load, i64, ['i64->ptr', est], 16]]
                                ],
                                [store, i8, ['i64->ptr', bp], 0, [trunc, i8, 3]],
                                [store, i32, ['i64->ptr', bp], 1, [trunc, i32, slen]],
                                [
                                    'if',
                                    ['and', ['<', slen, 64], ['u<=', ['+', ['+', u, need], 8], cap2]],
                                    [
                                        'let',
                                        [[dp, ptr, ['i64->ptr', ['+', bp, 5]]], [sp, ptr, ['i64->ptr', src]], [k, i64, 0]],
                                        [while, ['<', k, slen], [store, i64, dp, k, [load, i64, sp, k]], ['set!', k, ['+', k, 8]]]
                                    ],
                                    [memcpy, ['i64->ptr', ['+', bp, 5]], ['i64->ptr', src], slen]
                                ],
                                [store, i64, ['i64->ptr', est], 8, ['+', u, need]],
                                [ret]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let*',
                        [[hdr, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 0]], [sub, i64, ['and', hdr, 248]]],
                        [
                            'if',
                            ['==', sub, 104],
                            [
                                'let*',
                                [
                                    [n, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 8]],
                                    [ep, ptr, ['i64->ptr', est]],
                                    [m, i64, [load, i64, ep, 0]],
                                    [u, i64, [load, i64, ep, 8]],
                                    [sb_fast, b1, ['and', ['!=', ['tc-load', sandbox], 2], ['<', depth, 256]]],
                                    [i, i64, 0]
                                ],
                                [
                                    'if',
                                    ['u<=', ['+', u, 5], [load, i64, ep, 16]],
                                    [
                                        'let',
                                        [[bp, ptr, ['i64->ptr', ['+', ['+', m, 24], u]]]],
                                        [store, i8, bp, 0, [trunc, i8, 6]],
                                        [store, i32, bp, 1, [trunc, i32, n]],
                                        [store, i64, ep, 8, ['+', u, 5]]
                                    ],
                                    [
                                        progn,
                                        ['call-void', "rt_w2p_enc_u8", est, 6],
                                        ['call-void', "rt_w2p_enc_u32", est, n],
                                        ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]]
                                    ]
                                ],
                                [
                                    while,
                                    ['<', i, n],
                                    [
                                        'let*',
                                        [
                                            [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', v], 5]], i, 8, 16]],
                                            [ew, i64, ['val->i64', el]],
                                            [etg, i64, ['and', ew, 7]],
                                            [ep2, ptr, ['i64->ptr', est]],
                                            [m2, i64, [load, i64, ep2, 0]],
                                            [u2, i64, [load, i64, ep2, 8]],
                                            [cap2, i64, [load, i64, ep2, 16]],
                                            [done, i64, 0]
                                        ],
                                        ['if', ['==', m2, 0], [ret]],
                                        [
                                            'if',
                                            sb_fast,
                                            [
                                                'if',
                                                ['and', ['==', etg, 0], ['u<=', ['+', u2, 9], cap2]],
                                                [
                                                    'let',
                                                    [[bp2, ptr, ['i64->ptr', ['+', ['+', m2, 24], u2]]]],
                                                    [store, i8, bp2, 0, [trunc, i8, 1]],
                                                    [store, i64, bp2, 1, [sar, ew, 3]],
                                                    [store, i64, ep2, 8, ['+', u2, 9]],
                                                    ['set!', done, 1]
                                                ],
                                                [
                                                    'if',
                                                    ['and', ['==', ew, 7], ['u<', u2, cap2]],
                                                    [
                                                        progn,
                                                        [store, i8, ['i64->ptr', ['+', m2, 24]], u2, [trunc, i8, 0]],
                                                        [store, i64, ep2, 8, ['+', u2, 1]],
                                                        ['set!', done, 1]
                                                    ],
                                                    [
                                                        'if',
                                                        ['==', etg, 3],
                                                        [
                                                            'let*',
                                                            [
                                                                [ns, val, [load, val, ['i64->ptr', ['-', ew, 3]], 8]],
                                                                [no, i64, ['-', ['val->i64', ns], 2]],
                                                                [nl, i64, [load, i64, ['i64->ptr', no], 8]]
                                                            ],
                                                            [
                                                                'if',
                                                                ['and', ['u<=', nl, 56], ['u<=', ['+', ['+', u2, 13], nl], cap2]],
                                                                [
                                                                    'let',
                                                                    [[bp2, i64, ['+', ['+', m2, 24], u2]]],
                                                                    [store, i8, ['i64->ptr', bp2], 0, [trunc, i8, 4]],
                                                                    [store, i32, ['i64->ptr', bp2], 1, [trunc, i32, nl]],
                                                                    [
                                                                        'let',
                                                                        [[dp, ptr, ['i64->ptr', ['+', bp2, 5]]], [sp, ptr, ['i64->ptr', ['+', no, 16]]], [k, i64, 0]],
                                                                        [while, ['<', k, nl], [store, i64, dp, k, [load, i64, sp, k]], ['set!', k, ['+', k, 8]]]
                                                                    ],
                                                                    [store, i64, ep2, 8, ['+', ['+', u2, 5], nl]],
                                                                    ['set!', done, 1]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            'if',
                                                            ['==', etg, 2],
                                                            [
                                                                'let*',
                                                                [[so, i64, ['-', ew, 2]], [sl, i64, [load, i64, ['i64->ptr', so], 8]]],
                                                                [
                                                                    'if',
                                                                    ['and', ['u<=', sl, 56], ['u<=', ['+', ['+', u2, 13], sl], cap2]],
                                                                    [
                                                                        'let',
                                                                        [[bp2, i64, ['+', ['+', m2, 24], u2]]],
                                                                        [store, i8, ['i64->ptr', bp2], 0, [trunc, i8, 3]],
                                                                        [store, i32, ['i64->ptr', bp2], 1, [trunc, i32, sl]],
                                                                        [
                                                                            'let',
                                                                            [[dp, ptr, ['i64->ptr', ['+', bp2, 5]]], [sp, ptr, ['i64->ptr', ['+', so, 16]]], [k, i64, 0]],
                                                                            [while, ['<', k, sl], [store, i64, dp, k, [load, i64, sp, k]], ['set!', k, ['+', k, 8]]]
                                                                        ],
                                                                        [store, i64, ep2, 8, ['+', ['+', u2, 5], sl]],
                                                                        ['set!', done, 1]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['==', done, 0],
                                            [
                                                progn,
                                                ['call-void', "rt_w2p_enc_val", est, el, ['+', depth, 1]],
                                                ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]]
                                            ]
                                        ]
                                    ],
                                    ['set!', i, ['+', i, 1]]
                                ],
                                [ret]
                            ]
                        ],
                        [
                            'if',
                            ['==', sub, 168],
                            [
                                'let*',
                                [
                                    [cnt, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 8]],
                                    [root, val, [load, val, ['i64->ptr', ['-', w, 5]], 16]],
                                    [ep, ptr, ['i64->ptr', est]],
                                    [m, i64, [load, i64, ep, 0]],
                                    [u, i64, [load, i64, ep, 8]]
                                ],
                                [
                                    'if',
                                    ['u<=', ['+', u, 5], [load, i64, ep, 16]],
                                    [
                                        'let',
                                        [[bp, ptr, ['i64->ptr', ['+', ['+', m, 24], u]]]],
                                        [store, i8, bp, 0, [trunc, i8, 7]],
                                        [store, i32, bp, 1, [trunc, i32, cnt]],
                                        [store, i64, ep, 8, ['+', u, 5]]
                                    ],
                                    [
                                        progn,
                                        ['call-void', "rt_w2p_enc_u8", est, 7],
                                        ['call-void', "rt_w2p_enc_u32", est, cnt],
                                        ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]]
                                    ]
                                ],
                                ['call-void', "rt_w2p_enc_hnode", est, root, ['+', depth, 1]],
                                [ret]
                            ]
                        ],
                        [
                            'if',
                            ['or', ['==', sub, 72], ['==', sub, 216]],
                            [
                                'let*',
                                [
                                    [raw0, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 8]],
                                    [op, i64, ['if', ['==', sub, 72], 8, 11]],
                                    [ep, ptr, ['i64->ptr', est]],
                                    [
                                        raw_v,
                                        i64,
                                        [
                                            'if',
                                            ['and', ['==', sub, 72], ['==', [load, i64, ep, 24], 1], ['==', [shr, raw0, 32], 0]],
                                            ['or', raw0, [shl, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0], 32]],
                                            raw0
                                        ]
                                    ],
                                    [m, i64, [load, i64, ep, 0]],
                                    [u, i64, [load, i64, ep, 8]]
                                ],
                                [
                                    'if',
                                    ['u<=', ['+', u, 9], [load, i64, ep, 16]],
                                    [
                                        'let',
                                        [[bp, ptr, ['i64->ptr', ['+', ['+', m, 24], u]]]],
                                        [store, i8, bp, 0, [trunc, i8, op]],
                                        [store, i64, bp, 1, raw_v],
                                        [store, i64, ep, 8, ['+', u, 9]],
                                        [ret]
                                    ]
                                ],
                                ['call-void', "rt_w2p_enc_u8", est, op],
                                ['call-void', "rt_w2p_enc_u64", est, raw_v],
                                [ret]
                            ]
                        ],
                        [
                            'if',
                            ['or', ['==', sub, 136], ['==', sub, 56]],
                            [
                                'let',
                                [[n, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 8]]],
                                ['call-void', "rt_w2p_enc_u8", est, ['if', ['==', sub, 136], 12, 21]],
                                ['call-void', "rt_w2p_enc_u32", est, n],
                                ['call-void', "rt_w2p_enc_bytes", est, ['+', ['-', ['val->i64', v], 5], 16], [shl, n, 3]],
                                [ret]
                            ]
                        ],
                        [
                            'if',
                            ['or', ['==', sub, 88], ['==', sub, 184]],
                            [
                                'let',
                                [[n, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 8]]],
                                ['call-void', "rt_w2p_enc_u8", est, ['if', ['==', sub, 88], 16, 17]],
                                ['call-void', "rt_w2p_enc_u32", est, n],
                                ['call-void', "rt_w2p_enc_bytes", est, ['+', ['-', ['val->i64', v], 5], 16], [shl, n, 2]],
                                [ret]
                            ]
                        ],
                        [
                            'if',
                            ['==', sub, 248],
                            [
                                'let',
                                [[n, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 8]]],
                                ['call-void', "rt_w2p_enc_u8", est, 18],
                                ['call-void', "rt_w2p_enc_u32", est, n],
                                ['call-void', "rt_w2p_enc_bytes", est, ['+', ['-', ['val->i64', v], 5], 16], n],
                                [ret]
                            ]
                        ],
                        [
                            'if',
                            ['or', ['==', sub, 120], ['==', sub, 152]],
                            [
                                'let',
                                [
                                    [nf, i64, [shr, ['-', [shr, hdr, 8], 16], 3]],
                                    [tval, val, [load, val, ['i64->ptr', ['-', w, 5]], 8]]
                                ],
                                ['call-void', "rt_w2p_enc_u8", est, ['if', ['==', sub, 120], 13, 14]],
                                ['call-void', "rt_w2p_enc_u32", est, nf],
                                ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]],
                                ['call-void', "rt_w2p_enc_val", est, tval, ['+', depth, 1]],
                                ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]],
                                ['call-void', "rt_w2p_enc_bytes", est, ['+', ['-', ['val->i64', v], 5], 16], [shl, nf, 3]],
                                [ret]
                            ]
                        ],
                        [
                            'if',
                            ['==', sub, 200],
                            [
                                'let*',
                                [
                                    [op2, ptr, ['i64->ptr', ['-', w, 5]]],
                                    [bstr, val, [load, val, op2, 8]],
                                    [off, i64, [load, i64, op2, 16]],
                                    [slen, i64, [load, i64, op2, 24]]
                                ],
                                ['call-void', "rt_w2p_enc_u8", est, 15],
                                ['call-void', "rt_w2p_enc_u32", est, slen],
                                ['call-void', "rt_w2p_enc_bytes", est, ['+', ['+', ['-', ['val->i64', bstr], 2], 16], off], slen],
                                [ret]
                            ]
                        ],
                        [
                            'if',
                            ['==', sub, 176],
                            [
                                'let',
                                [[is_rem, i64, [load, i64, ['i64->ptr', est], 24]]],
                                ['if', ['==', is_rem, 1], [progn, ['call-void', "rt_w2p_enc_abort", est, 0], [ret]]],
                                ['call-void', "rt_w2p_enc_reserve", est, 9],
                                ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]],
                                [
                                    'let',
                                    [[pend, i64, ['load-acq', i64, ['i64->ptr', ['-', w, 5]], 16]]],
                                    [
                                        'if',
                                        ['and', ['!=', pend, 0], ['!=', pend, 1], ['!=', pend, 2]],
                                        [
                                            progn,
                                            ['store-rel', i64, ['i64->ptr', ['+', pend, 64]], 0, 1],
                                            [xadd, i64, ['i64->ptr', ['+', pend, 56]], 0, 1],
                                            [
                                                'let',
                                                [[m_cur, i64, [load, i64, ['i64->ptr', est], 0]]],
                                                [
                                                    'if',
                                                    ['!=', m_cur, 0],
                                                    [store, i64, ['i64->ptr', m_cur], 16, ['or', [load, i64, ['i64->ptr', m_cur], 16], [shl, 1, 60]]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        'let',
                                        [[fslot, val, [load, val, ['i64->ptr', ['-', w, 5]], 8]]],
                                        ['call-void', "rt_w2p_enc_u8", est, 19],
                                        ['call-void', "rt_w2p_enc_u64", est, pend],
                                        ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]],
                                        ['call-void', "rt_w2p_enc_val", est, fslot, ['+', depth, 1]],
                                        [ret]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', tg, 6],
                    [
                        'let*',
                        [
                            [op, ptr, ['i64->ptr', ['-', w, 6]]],
                            [sign, i64, [load, i64, op, 8]],
                            [nl, i64, [load, i64, op, 16]]
                        ],
                        ['call-void', "rt_w2p_enc_u8", est, 2],
                        ['call-void', "rt_w2p_enc_u64", est, sign],
                        ['call-void', "rt_w2p_enc_u32", est, nl],
                        ['call-void', "rt_w2p_enc_bytes", est, ['+', ['-', w, 6], 24], [shl, nl, 2]],
                        [ret]
                    ]
                ],
                [
                    'if',
                    ['==', tg, 4],
                    [
                        'let',
                        [[is_rem, i64, [load, i64, ['i64->ptr', est], 24]]],
                        [
                            'if',
                            ['or', ['==', is_rem, 1], ['!=', [load, i64, ['i64->ptr', est], 48], 0]],
                            [progn, ['call-void', "rt_w2p_enc_abort", est, 0], [ret]]
                        ],
                        [
                            'let*',
                            [
                                [cp, ptr, ['i64->ptr', ['-', w, 4]]],
                                [fn_p, i64, [load, i64, cp, 8]],
                                [ar, i64, [load, i64, cp, 16]],
                                [nenv, i64, [load, i64, cp, 24]],
                                [sv, val, [load, val, cp, 32]],
                                [i, i64, 0]
                            ],
                            ['call-void', "rt_w2p_enc_u8", est, 20],
                            ['call-void', "rt_w2p_enc_u64", est, fn_p],
                            ['call-void', "rt_w2p_enc_u64", est, ar],
                            ['call-void', "rt_w2p_enc_u32", est, nenv],
                            ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]],
                            ['call-void', "rt_w2p_enc_val", est, sv, ['+', depth, 1]],
                            ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]],
                            [
                                while,
                                ['<', i, nenv],
                                [
                                    'let',
                                    [[ev, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', v], 4]], i, 8, 40]]],
                                    ['call-void', "rt_w2p_enc_val", est, ev, ['+', depth, 1]],
                                    ['if', ['==', [load, i64, ['i64->ptr', est], 0], 0], [ret]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            [ret]
                        ]
                    ]
                ],
                ['call-void', "rt_w2p_enc_abort", est, 0]
            ]
        ],
        [
            routine,
            "rt_w2p_encode_impl",
            [[v, val], [is_remote, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let',
                [[msg, i64, [call, "rt_w2p_msg_alloc", 0]]],
                ['if', ['==', msg, 0], [ret, 0, 2]],
                [
                    'let*',
                    [[est, i64, ['ptr->i64', [alloca, 56]]], [ep, ptr, ['i64->ptr', est]]],
                    [store, i64, ep, 0, msg],
                    [store, i64, ep, 8, 0],
                    [store, i64, ep, 16, ['-', [load, i64, ['i64->ptr', msg], 8], 24]],
                    [store, i64, ep, 24, ['and', is_remote, 255]],
                    [store, i64, ep, 32, 1],
                    [store, i64, ep, 40, 0],
                    [store, i64, ep, 48, [shr, is_remote, 8]],
                    ['call-void', "rt_w2p_enc_val", est, v, 0],
                    [
                        'let*',
                        [
                            [ep2, ptr, ['i64->ptr', est]],
                            [fmsg, i64, [load, i64, ep2, 0]],
                            [used, i64, [load, i64, ep2, 8]],
                            [ek, i64, [load, i64, ep2, 40]]
                        ],
                        ['if', ['==', fmsg, 0], [ret, 0, ek]],
                        [
                            'let',
                            [[old_fl, i64, [load, i64, ['i64->ptr', fmsg], 16]]],
                            [store, i64, ['i64->ptr', fmsg], 16, ['or', ['and', old_fl, [shl, 1, 60]], used]],
                            [ret, fmsg, 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_wire_encode_status",
            [[v, val], [is_remote, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let-mv',
                [[fmsg, i64], [ek, i64]],
                [call, "rt_w2p_encode_impl", v, is_remote],
                [ret, fmsg, ['if', ['!=', fmsg, 0], 1, 0]]
            ]
        ],
        [
            routine,
            "rt_wire_encode",
            [[v, val], [is_remote, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let-mv',
                [[fmsg, i64], [ek, i64]],
                [call, "rt_w2p_encode_impl", v, is_remote],
                ['if', ['!=', fmsg, 0], [ret, fmsg]],
                [
                    'if',
                    ['==', ek, 1],
                    ['call-void', "rt_prim_oob"],
                    [
                        'if',
                        ['==', ek, 2],
                        ['call-void', "rt_gc_oom"],
                        [
                            'if',
                            ['==', ek, 3],
                            ['call-void', "rt_sb_stack_err"],
                            [
                                'if',
                                ['==', ek, 4],
                                ['call-void', "rt_sandbox_fuel_err"],
                                ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_unser"]]
                            ]
                        ]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2p_dec_fail",
            [[cst, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[cp, ptr, ['i64->ptr', cst]]],
                [store, i64, cp, 16, 0],
                [
                    'if',
                    ['==', [load, i64, cp, 24], 0],
                    ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_msg_err"]]
                ],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_w2p_dec_val",
            [[cst, i64], [depth, i64]],
            '->',
            [val],
            ['if', ['>', depth, 256], [ret, [call, "rt_w2p_dec_fail", cst]]],
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1s_sb_tick"]],
            [
                'let*',
                [
                    [cp, ptr, ['i64->ptr', cst]],
                    [cur, i64, [load, i64, cp, 0]],
                    ['end', i64, [load, i64, cp, 8]],
                    [is_rem, i64, [load, i64, cp, 24]]
                ],
                ['if', ['u>=', cur, 'end'], [ret, [call, "rt_w2p_dec_fail", cst]]],
                [
                    'let',
                    [[op, i64, [zext, i64, [load, i8, ['i64->ptr', cur], 0]]]],
                    ['set!', cur, ['+', cur, 1]],
                    [store, i64, cp, 0, cur],
                    [
                        'if',
                        ['==', op, 1],
                        [
                            progn,
                            ['if', ['u>', ['+', cur, 8], 'end'], [ret, [call, "rt_w2p_dec_fail", cst]]],
                            [
                                'let',
                                [[xv, i64, [load, i64, ['i64->ptr', cur], 0]]],
                                [store, i64, cp, 0, ['+', cur, 8]],
                                ['if', ['!=', [sar, [shl, xv, 3], 3], xv], [ret, [call, "rt_w2p_dec_fail", cst]]],
                                [ret, ['fix-word', [shl, xv, 3]]]
                            ]
                        ]
                    ],
                    ['if', ['==', op, 0], [ret, [nil]]],
                    [
                        'if',
                        ['==', op, 5],
                        [
                            'let',
                            [
                                [rlst, val, [nil]],
                                [cont, i64, 1],
                                [sb_fast, b1, ['and', ['!=', ['tc-load', sandbox], 2], ['<', depth, 256]]]
                            ],
                            [
                                while,
                                ['!=', cont, 0],
                                [
                                    'let',
                                    [
                                        [el, val, [nil]],
                                        [c0, i64, [load, i64, ['i64->ptr', cst], 0]],
                                        [e0, i64, [load, i64, ['i64->ptr', cst], 8]],
                                        [fast, i64, 0]
                                    ],
                                    [
                                        'if',
                                        ['and', sb_fast, ['u<', c0, e0]],
                                        [
                                            'let',
                                            [[eop, i64, [zext, i64, [load, i8, ['i64->ptr', c0], 0]]]],
                                            [
                                                'if',
                                                ['==', eop, 0],
                                                [progn, [store, i64, ['i64->ptr', cst], 0, ['+', c0, 1]], ['set!', fast, 1]],
                                                [
                                                    'if',
                                                    ['and', ['==', eop, 1], ['u<=', ['+', c0, 9], e0]],
                                                    [
                                                        'let',
                                                        [[xv, i64, [load, i64, ['i64->ptr', c0], 1]]],
                                                        [
                                                            'if',
                                                            ['==', [sar, [shl, xv, 3], 3], xv],
                                                            [
                                                                progn,
                                                                [store, i64, ['i64->ptr', cst], 0, ['+', c0, 9]],
                                                                ['set!', el, ['fix-word', [shl, xv, 3]]],
                                                                ['set!', fast, 1]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        ['and', ['==', eop, 4], ['u<=', ['+', c0, 5], e0]],
                                                        [
                                                            'let',
                                                            [[slen, i64, [zext, i64, [load, i32, ['i64->ptr', c0], 1]]], [p0, i64, ['+', c0, 5]]],
                                                            [
                                                                'if',
                                                                ['and', ['u<=', slen, 4096], ['u<=', ['+', p0, slen], e0]],
                                                                [
                                                                    progn,
                                                                    [store, i64, ['i64->ptr', cst], 0, ['+', p0, slen]],
                                                                    ['set!', el, [call, "rt_intern_buf_ptr", p0, slen]],
                                                                    ['set!', fast, 1]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            'if',
                                                            ['and', ['==', eop, 3], ['u<=', ['+', c0, 5], e0]],
                                                            [
                                                                'let',
                                                                [[slen, i64, [zext, i64, [load, i32, ['i64->ptr', c0], 1]]], [p0, i64, ['+', c0, 5]]],
                                                                [
                                                                    'if',
                                                                    ['and', ['u<=', slen, 67108864], ['u<=', ['+', p0, slen], e0]],
                                                                    [
                                                                        progn,
                                                                        [store, i64, ['i64->ptr', cst], 0, ['+', p0, slen]],
                                                                        ['set!', el, [call, "rt_w1s_str_from_buf", p0, slen]],
                                                                        ['set!', fast, 1]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', fast, 0],
                                        [
                                            progn,
                                            ['set!', el, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]],
                                            ['if', ['==', [load, i64, ['i64->ptr', cst], 16], 0], [ret, [nil]]]
                                        ]
                                    ],
                                    [
                                        'let*',
                                        [[hp0, i64, ['hp-get']], [nxt, i64, ['+', hp0, 24]]],
                                        [
                                            'if',
                                            ['and', ['u>=', nxt, hp0], ['u<=', nxt, ['hl-get']]],
                                            [
                                                'let',
                                                [[pp, ptr, ['i64->ptr', hp0]]],
                                                ['hp-set', nxt],
                                                [store, i64, pp, 0, 6152],
                                                [store, val, pp, 8, el],
                                                [store, val, pp, 16, rlst],
                                                ['set!', rlst, ['i64->val', ['or', hp0, 1]]]
                                            ],
                                            ['set!', rlst, [call, "rt_b_cons", el, rlst]]
                                        ]
                                    ]
                                ],
                                [
                                    'let',
                                    [[nc, i64, [load, i64, ['i64->ptr', cst], 0]], [ne, i64, [load, i64, ['i64->ptr', cst], 8]]],
                                    ['if', ['u>=', nc, ne], [ret, [call, "rt_w2p_dec_fail", cst]]],
                                    [
                                        'if',
                                        ['==', [zext, i64, [load, i8, ['i64->ptr', nc], 0]], 5],
                                        [store, i64, ['i64->ptr', cst], 0, ['+', nc, 1]],
                                        ['set!', cont, 0]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [
                                    [tl, val, [nil]],
                                    [c1, i64, [load, i64, ['i64->ptr', cst], 0]],
                                    [e1, i64, [load, i64, ['i64->ptr', cst], 8]]
                                ],
                                [
                                    'if',
                                    ['and', sb_fast, ['u<', c1, e1], ['==', [zext, i64, [load, i8, ['i64->ptr', c1], 0]], 0]],
                                    [store, i64, ['i64->ptr', cst], 0, ['+', c1, 1]],
                                    [
                                        progn,
                                        ['set!', tl, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]],
                                        ['if', ['==', [load, i64, ['i64->ptr', cst], 16], 0], [ret, [nil]]]
                                    ]
                                ],
                                [
                                    'let',
                                    [
                                        [acc, val, tl],
                                        [rc, val, rlst],
                                        [ns, i64, ['tc-load', 'nursery-start']],
                                        [ne, i64, ['tc-load', 'nursery-end']]
                                    ],
                                    [
                                        while,
                                        ['==', ['and', ['val->i64', rc], 7], 1],
                                        [
                                            'let*',
                                            [[obj, i64, ['-', ['val->i64', rc], 1]], [nx, val, [load, val, ['i64->ptr', obj], 16]]],
                                            [
                                                'if',
                                                ['and', ['u>=', obj, ns], ['u<', obj, ne]],
                                                [store, val, ['i64->ptr', obj], 16, acc],
                                                ['call-void', "rt_rem_slot", ['+', obj, 16], ['val->i64', acc]]
                                            ],
                                            ['set!', acc, rc],
                                            ['set!', rc, nx]
                                        ]
                                    ],
                                    [ret, acc]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', op, 3],
                        [
                            progn,
                            ['if', ['u>', ['+', cur, 4], 'end'], [ret, [call, "rt_w2p_dec_fail", cst]]],
                            [
                                'let',
                                [[slen, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 0]]], [p0, i64, ['+', cur, 4]]],
                                [
                                    'if',
                                    ['or', ['u>', slen, 67108864], ['u>', ['+', p0, slen], 'end']],
                                    [ret, [call, "rt_w2p_dec_fail", cst]]
                                ],
                                [store, i64, cp, 0, ['+', p0, slen]],
                                [ret, [call, "rt_w1s_str_from_buf", p0, slen]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', op, 4],
                        [
                            progn,
                            ['if', ['u>', ['+', cur, 4], 'end'], [ret, [call, "rt_w2p_dec_fail", cst]]],
                            [
                                'let',
                                [[slen, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 0]]], [p0, i64, ['+', cur, 4]]],
                                [
                                    'if',
                                    ['or', ['u>', slen, 4096], ['u>', ['+', p0, slen], 'end']],
                                    [ret, [call, "rt_w2p_dec_fail", cst]]
                                ],
                                [store, i64, cp, 0, ['+', p0, slen]],
                                [ret, [call, "rt_intern_buf_ptr", p0, slen]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', op, 6],
                        [
                            progn,
                            ['if', ['u>', ['+', cur, 4], 'end'], [ret, [call, "rt_w2p_dec_fail", cst]]],
                            [
                                'let',
                                [[cnt, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 0]]], [p0, i64, ['+', cur, 4]]],
                                [
                                    'if',
                                    ['or', ['u>', cnt, 33554432], ['u>', cnt, ['-', 'end', p0]]],
                                    [ret, [call, "rt_w2p_dec_fail", cst]]
                                ],
                                [store, i64, cp, 0, p0],
                                [
                                    'let',
                                    [
                                        [out, val, [call, "rt_w2p_alloc_vec_nil", cnt]],
                                        [sb_fast, b1, ['and', ['!=', ['tc-load', sandbox], 2], ['<', depth, 256]]],
                                        [i, i64, 0]
                                    ],
                                    [
                                        while,
                                        ['<', i, cnt],
                                        [
                                            'let',
                                            [
                                                [el, val, [nil]],
                                                [c0, i64, [load, i64, ['i64->ptr', cst], 0]],
                                                [e0, i64, [load, i64, ['i64->ptr', cst], 8]],
                                                [fast, i64, 0]
                                            ],
                                            [
                                                'if',
                                                ['and', sb_fast, ['u<', c0, e0]],
                                                [
                                                    'let',
                                                    [[eop, i64, [zext, i64, [load, i8, ['i64->ptr', c0], 0]]]],
                                                    [
                                                        'if',
                                                        ['==', eop, 0],
                                                        [progn, [store, i64, ['i64->ptr', cst], 0, ['+', c0, 1]], ['set!', fast, 1]],
                                                        [
                                                            'if',
                                                            ['and', ['==', eop, 1], ['u<=', ['+', c0, 9], e0]],
                                                            [
                                                                'let',
                                                                [[xv, i64, [load, i64, ['i64->ptr', c0], 1]]],
                                                                [
                                                                    'if',
                                                                    ['==', [sar, [shl, xv, 3], 3], xv],
                                                                    [
                                                                        progn,
                                                                        [store, i64, ['i64->ptr', cst], 0, ['+', c0, 9]],
                                                                        ['set!', el, ['fix-word', [shl, xv, 3]]],
                                                                        ['set!', fast, 1]
                                                                    ]
                                                                ]
                                                            ],
                                                            [
                                                                'if',
                                                                ['and', ['==', eop, 4], ['u<=', ['+', c0, 5], e0]],
                                                                [
                                                                    'let',
                                                                    [[slen, i64, [zext, i64, [load, i32, ['i64->ptr', c0], 1]]], [sp0, i64, ['+', c0, 5]]],
                                                                    [
                                                                        'if',
                                                                        ['and', ['u<=', slen, 4096], ['u<=', ['+', sp0, slen], e0]],
                                                                        [
                                                                            progn,
                                                                            [store, i64, ['i64->ptr', cst], 0, ['+', sp0, slen]],
                                                                            ['set!', el, [call, "rt_intern_buf_ptr", sp0, slen]],
                                                                            ['set!', fast, 2]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    'if',
                                                                    ['and', ['==', eop, 3], ['u<=', ['+', c0, 5], e0]],
                                                                    [
                                                                        'let',
                                                                        [[slen, i64, [zext, i64, [load, i32, ['i64->ptr', c0], 1]]], [sp0, i64, ['+', c0, 5]]],
                                                                        [
                                                                            'if',
                                                                            ['and', ['u<=', slen, 67108864], ['u<=', ['+', sp0, slen], e0]],
                                                                            [
                                                                                progn,
                                                                                [store, i64, ['i64->ptr', cst], 0, ['+', sp0, slen]],
                                                                                ['set!', el, [call, "rt_w1s_str_from_buf", sp0, slen]],
                                                                                ['set!', fast, 2]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['==', fast, 1],
                                                [storex, val, ['i64->ptr', ['-', ['val->i64', out], 5]], i, 8, 16, el],
                                                [
                                                    progn,
                                                    [
                                                        'if',
                                                        ['==', fast, 0],
                                                        [
                                                            progn,
                                                            ['set!', el, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]],
                                                            ['if', ['==', [load, i64, ['i64->ptr', cst], 16], 0], [ret, [nil]]]
                                                        ]
                                                    ],
                                                    [
                                                        'let',
                                                        [
                                                            [vobj, i64, ['-', ['val->i64', out], 5]],
                                                            [ns, i64, ['tc-load', 'nursery-start']],
                                                            [ne, i64, ['tc-load', 'nursery-end']]
                                                        ],
                                                        [
                                                            'if',
                                                            ['and', ['u>=', vobj, ns], ['u<', vobj, ne]],
                                                            [storex, val, ['i64->ptr', vobj], i, 8, 16, el],
                                                            ['call-void', "rt_rem_slot", ['+', vobj, ['+', 16, [shl, i, 3]]], ['val->i64', el]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        ['set!', i, ['+', i, 1]]
                                    ],
                                    [ret, out]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', op, 7],
                        [
                            progn,
                            ['if', ['u>', ['+', cur, 4], 'end'], [ret, [call, "rt_w2p_dec_fail", cst]]],
                            [
                                'let',
                                [[cnt, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 0]]], [p0, i64, ['+', cur, 4]]],
                                [
                                    'if',
                                    ['or', ['u>', cnt, 16777216], ['u>', [shl, cnt, 1], ['-', 'end', p0]]],
                                    [ret, [call, "rt_w2p_dec_fail", cst]]
                                ],
                                [store, i64, cp, 0, p0],
                                [
                                    'let',
                                    [
                                        [m, val, [call, "rt_b_make_map"]],
                                        [sb_fast, b1, ['and', ['!=', ['tc-load', sandbox], 2], ['<', depth, 256]]],
                                        [i, i64, 0]
                                    ],
                                    [
                                        while,
                                        ['<', i, cnt],
                                        [
                                            'let',
                                            [
                                                [mk, val, [nil]],
                                                [c0, i64, [load, i64, ['i64->ptr', cst], 0]],
                                                [e0, i64, [load, i64, ['i64->ptr', cst], 8]],
                                                [kfast, i64, 0]
                                            ],
                                            [
                                                'if',
                                                ['and', sb_fast, ['u<', c0, e0]],
                                                [
                                                    'let',
                                                    [[kop, i64, [zext, i64, [load, i8, ['i64->ptr', c0], 0]]]],
                                                    [
                                                        'if',
                                                        ['and', ['==', kop, 4], ['u<=', ['+', c0, 5], e0]],
                                                        [
                                                            'let',
                                                            [[slen, i64, [zext, i64, [load, i32, ['i64->ptr', c0], 1]]], [kp0, i64, ['+', c0, 5]]],
                                                            [
                                                                'if',
                                                                ['and', ['u<=', slen, 4096], ['u<=', ['+', kp0, slen], e0]],
                                                                [
                                                                    progn,
                                                                    [store, i64, ['i64->ptr', cst], 0, ['+', kp0, slen]],
                                                                    ['set!', mk, [call, "rt_intern_buf_ptr", kp0, slen]],
                                                                    ['set!', kfast, 1]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            'if',
                                                            ['and', ['==', kop, 1], ['u<=', ['+', c0, 9], e0]],
                                                            [
                                                                'let',
                                                                [[xv, i64, [load, i64, ['i64->ptr', c0], 1]]],
                                                                [
                                                                    'if',
                                                                    ['==', [sar, [shl, xv, 3], 3], xv],
                                                                    [
                                                                        progn,
                                                                        [store, i64, ['i64->ptr', cst], 0, ['+', c0, 9]],
                                                                        ['set!', mk, ['fix-word', [shl, xv, 3]]],
                                                                        ['set!', kfast, 1]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['==', kfast, 0],
                                                [
                                                    progn,
                                                    ['set!', mk, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]],
                                                    ['if', ['==', [load, i64, ['i64->ptr', cst], 16], 0], [ret, [nil]]]
                                                ]
                                            ],
                                            [
                                                'let',
                                                [
                                                    [mv, val, [nil]],
                                                    [c1, i64, [load, i64, ['i64->ptr', cst], 0]],
                                                    [e1, i64, [load, i64, ['i64->ptr', cst], 8]],
                                                    [vfast, i64, 0]
                                                ],
                                                [
                                                    'if',
                                                    ['and', sb_fast, ['u<', c1, e1]],
                                                    [
                                                        'let',
                                                        [[vop, i64, [zext, i64, [load, i8, ['i64->ptr', c1], 0]]]],
                                                        [
                                                            'if',
                                                            ['==', vop, 0],
                                                            [progn, [store, i64, ['i64->ptr', cst], 0, ['+', c1, 1]], ['set!', vfast, 1]],
                                                            [
                                                                'if',
                                                                ['and', ['==', vop, 1], ['u<=', ['+', c1, 9], e1]],
                                                                [
                                                                    'let',
                                                                    [[xv, i64, [load, i64, ['i64->ptr', c1], 1]]],
                                                                    [
                                                                        'if',
                                                                        ['==', [sar, [shl, xv, 3], 3], xv],
                                                                        [
                                                                            progn,
                                                                            [store, i64, ['i64->ptr', cst], 0, ['+', c1, 9]],
                                                                            ['set!', mv, ['fix-word', [shl, xv, 3]]],
                                                                            ['set!', vfast, 1]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    'if',
                                                                    ['and', ['==', vop, 3], ['u<=', ['+', c1, 5], e1]],
                                                                    [
                                                                        'let',
                                                                        [[slen, i64, [zext, i64, [load, i32, ['i64->ptr', c1], 1]]], [vp0, i64, ['+', c1, 5]]],
                                                                        [
                                                                            'if',
                                                                            ['and', ['u<=', slen, 67108864], ['u<=', ['+', vp0, slen], e1]],
                                                                            [
                                                                                progn,
                                                                                [store, i64, ['i64->ptr', cst], 0, ['+', vp0, slen]],
                                                                                ['set!', mv, [call, "rt_w1s_str_from_buf", vp0, slen]],
                                                                                ['set!', vfast, 1]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        'if',
                                                                        ['and', ['==', vop, 4], ['u<=', ['+', c1, 5], e1]],
                                                                        [
                                                                            'let',
                                                                            [[slen, i64, [zext, i64, [load, i32, ['i64->ptr', c1], 1]]], [vp0, i64, ['+', c1, 5]]],
                                                                            [
                                                                                'if',
                                                                                ['and', ['u<=', slen, 4096], ['u<=', ['+', vp0, slen], e1]],
                                                                                [
                                                                                    progn,
                                                                                    [store, i64, ['i64->ptr', cst], 0, ['+', vp0, slen]],
                                                                                    ['set!', mv, [call, "rt_intern_buf_ptr", vp0, slen]],
                                                                                    ['set!', vfast, 1]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    ['==', vfast, 0],
                                                    [
                                                        progn,
                                                        ['set!', mv, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]],
                                                        ['if', ['==', [load, i64, ['i64->ptr', cst], 16], 0], [ret, [nil]]]
                                                    ]
                                                ],
                                                ['set!', m, [call, "rt_fbip_map_put", m, mk, mv]]
                                            ]
                                        ],
                                        ['set!', i, ['+', i, 1]]
                                    ],
                                    [ret, m]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', op, 10],
                        [
                            progn,
                            [
                                'if',
                                ['or', ['!=', is_rem, 0], ['u>', ['+', cur, 8], 'end']],
                                [ret, [call, "rt_w2p_dec_fail", cst]]
                            ],
                            [
                                'let*',
                                [[sv, i64, [load, i64, ['i64->ptr', cur], 0]], [m, i64, ['-', ['-', sv, 2], 16]]],
                                [store, i64, cp, 0, ['+', cur, 8]],
                                ['if', ['==', [call, "rt_w2p_sbin_register", m], 0], [ret, [call, "rt_w2p_dec_fail", cst]]],
                                [ret, ['i64->val', ['or', ['+', m, 16], 2]]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['or', ['==', op, 8], ['==', op, 11]],
                        [
                            progn,
                            ['if', ['u>', ['+', cur, 8], 'end'], [ret, [call, "rt_w2p_dec_fail", cst]]],
                            [
                                'let*',
                                [
                                    [raw0, i64, [load, i64, ['i64->ptr', cur], 0]],
                                    [hdr, i64, ['if', ['==', op, 8], 4168, 4312]],
                                    [
                                        raw_v,
                                        i64,
                                        [
                                            'if',
                                            ['and', ['==', op, 8], ['!=', is_rem, 0], ['==', [shr, raw0, 32], 0]],
                                            ['or', raw0, -4294967296],
                                            raw0
                                        ]
                                    ]
                                ],
                                [store, i64, cp, 0, ['+', cur, 8]],
                                [
                                    'let',
                                    [[p, i64, [call, "rt_alloc", 16]]],
                                    [store, i64, ['i64->ptr', p], 0, hdr],
                                    [store, i64, ['i64->ptr', p], 8, raw_v],
                                    [ret, ['i64->val', ['or', p, 5]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', op, 2],
                        [
                            progn,
                            ['if', ['u>', ['+', cur, 12], 'end'], [ret, [call, "rt_w2p_dec_fail", cst]]],
                            [
                                'let*',
                                [
                                    [sign, i64, [load, i64, ['i64->ptr', cur], 0]],
                                    [nl, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 8]]],
                                    [p0, i64, ['+', cur, 12]],
                                    [lbytes, i64, [shl, nl, 2]]
                                ],
                                [
                                    'if',
                                    [
                                        'or',
                                        ['and', ['!=', sign, 1], ['!=', sign, -1]],
                                        ['==', nl, 0],
                                        ['u>', nl, 65536],
                                        ['u>', ['+', p0, lbytes], 'end']
                                    ],
                                    [ret, [call, "rt_w2p_dec_fail", cst]]
                                ],
                                [
                                    'if',
                                    ['==', [loadx, i32, ['i64->ptr', p0], ['-', nl, 1], 4, 0], 0],
                                    [ret, [call, "rt_w2p_dec_fail", cst]]
                                ],
                                [store, i64, cp, 0, ['+', p0, lbytes]],
                                [
                                    'let*',
                                    [
                                        [totb, i64, ['and', ['+', ['+', 24, lbytes], 7], -8]],
                                        [p, i64, [call, "rt_alloc", totb]],
                                        [pp, ptr, ['i64->ptr', p]]
                                    ],
                                    [store, i64, pp, 0, ['or', [shl, totb, 8], 48]],
                                    [store, i64, pp, 8, sign],
                                    [store, i64, pp, 16, nl],
                                    ['if', ['>', totb, 24], [store, i64, ['i64->ptr', ['+', p, totb]], -8, 0]],
                                    [memcpy, ['i64->ptr', ['+', p, 24]], ['i64->ptr', p0], lbytes],
                                    [ret, [call, "rt_big_norm", ['i64->val', ['or', p, 6]]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['or', ['==', op, 12], ['==', op, 21], ['==', op, 16], ['==', op, 17], ['==', op, 18]],
                        [
                            progn,
                            ['if', ['u>', ['+', cur, 4], 'end'], [ret, [call, "rt_w2p_dec_fail", cst]]],
                            [
                                'let*',
                                [
                                    [cnt, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 0]]],
                                    [p0, i64, ['+', cur, 4]],
                                    [eb, i64, ['if', ['or', ['==', op, 12], ['==', op, 21]], 8, ['if', ['==', op, 18], 1, 4]]],
                                    [
                                        maxc,
                                        i64,
                                        [
                                            'if',
                                            ['or', ['==', op, 12], ['==', op, 21]],
                                            33554430,
                                            ['if', ['==', op, 18], 268435456, 134217724]
                                        ]
                                    ],
                                    [
                                        sub,
                                        i64,
                                        [
                                            'if',
                                            ['==', op, 12],
                                            136,
                                            ['if', ['==', op, 21], 56, ['if', ['==', op, 16], 88, ['if', ['==', op, 17], 184, 248]]]
                                        ]
                                    ],
                                    [dbytes, i64, ['*', cnt, eb]]
                                ],
                                [
                                    'if',
                                    ['or', ['u>', cnt, maxc], ['u>', ['+', p0, dbytes], 'end']],
                                    [ret, [call, "rt_w2p_dec_fail", cst]]
                                ],
                                [store, i64, cp, 0, ['+', p0, dbytes]],
                                [
                                    'let*',
                                    [[totb, i64, ['and', ['+', ['+', 16, dbytes], 7], -8]], [p, i64, [call, "rt_alloc", totb]]],
                                    [store, i64, ['i64->ptr', p], 0, ['or', [shl, totb, 8], sub]],
                                    [store, i64, ['i64->ptr', p], 8, cnt],
                                    ['if', ['>', totb, 16], [store, i64, ['i64->ptr', ['+', p, totb]], -8, 0]],
                                    ['if', ['>', dbytes, 0], [memcpy, ['i64->ptr', ['+', p, 16]], ['i64->ptr', p0], dbytes]],
                                    [ret, ['i64->val', ['or', p, 5]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['or', ['==', op, 13], ['==', op, 14]],
                        [
                            progn,
                            ['if', ['u>', ['+', cur, 4], 'end'], [ret, [call, "rt_w2p_dec_fail", cst]]],
                            [
                                'let',
                                [
                                    [nf, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 0]]],
                                    [sub, i64, ['if', ['==', op, 13], 120, 152]]
                                ],
                                ['if', ['u>', nf, 33554432], [ret, [call, "rt_w2p_dec_fail", cst]]],
                                [store, i64, cp, 0, ['+', cur, 4]],
                                [
                                    'let',
                                    [[tval, val, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]]],
                                    ['if', ['==', [load, i64, ['i64->ptr', cst], 16], 0], [ret, [nil]]],
                                    [
                                        'let*',
                                        [
                                            [c2, i64, [load, i64, ['i64->ptr', cst], 0]],
                                            [e2, i64, [load, i64, ['i64->ptr', cst], 8]],
                                            [dbytes, i64, [shl, nf, 3]]
                                        ],
                                        ['if', ['u>', ['+', c2, dbytes], e2], [ret, [call, "rt_w2p_dec_fail", cst]]],
                                        [store, i64, ['i64->ptr', cst], 0, ['+', c2, dbytes]],
                                        [
                                            'let*',
                                            [[totb, i64, ['+', 16, dbytes]], [p, i64, [call, "rt_alloc", totb]]],
                                            [store, i64, ['i64->ptr', p], 0, ['or', [shl, totb, 8], sub]],
                                            [store, val, ['i64->ptr', p], 8, tval],
                                            ['if', ['>', dbytes, 0], [memcpy, ['i64->ptr', ['+', p, 16]], ['i64->ptr', c2], dbytes]],
                                            [ret, ['i64->val', ['or', p, 5]]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', op, 15],
                        [
                            progn,
                            ['if', ['u>', ['+', cur, 4], 'end'], [ret, [call, "rt_w2p_dec_fail", cst]]],
                            [
                                'let',
                                [[slen, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 0]]], [p0, i64, ['+', cur, 4]]],
                                [
                                    'if',
                                    ['or', ['u>', slen, 67108864], ['u>', ['+', p0, slen], 'end']],
                                    [ret, [call, "rt_w2p_dec_fail", cst]]
                                ],
                                [store, i64, cp, 0, ['+', p0, slen]],
                                [
                                    'let*',
                                    [[bstr, val, [call, "rt_w1s_str_from_buf", p0, slen]], [sp, i64, [call, "rt_alloc", 32]]],
                                    [store, i64, ['i64->ptr', sp], 0, 8392],
                                    [store, val, ['i64->ptr', sp], 8, bstr],
                                    [store, i64, ['i64->ptr', sp], 16, 0],
                                    [store, i64, ['i64->ptr', sp], 24, slen],
                                    [ret, ['i64->val', ['or', sp, 5]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', op, 19],
                        [
                            progn,
                            [
                                'if',
                                ['or', ['!=', is_rem, 0], ['u>', ['+', cur, 8], 'end']],
                                [ret, [call, "rt_w2p_dec_fail", cst]]
                            ],
                            [
                                'let',
                                [[pend, i64, [load, i64, ['i64->ptr', cur], 0]]],
                                [store, i64, cp, 0, ['+', cur, 8]],
                                [
                                    'let',
                                    [[fslot, val, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]]],
                                    ['if', ['==', [load, i64, ['i64->ptr', cst], 16], 0], [ret, [nil]]],
                                    [
                                        'let',
                                        [[fp, i64, [call, "rt_alloc", 24]]],
                                        [store, i64, ['i64->ptr', fp], 0, 6320],
                                        [store, val, ['i64->ptr', fp], 8, fslot],
                                        [store, i64, ['i64->ptr', fp], 16, pend],
                                        [
                                            'if',
                                            ['and', ['!=', pend, 0], ['!=', pend, 1], ['!=', pend, 2]],
                                            [
                                                'if',
                                                ['==', [call, "rt_w1s_fut_weak_reg", fp, pend, 0], 0],
                                                [ret, [call, "rt_w2p_dec_fail", cst]],
                                                [xadd, i64, ['i64->ptr', ['+', pend, 56]], 0, 1]
                                            ]
                                        ],
                                        [ret, ['i64->val', ['or', fp, 5]]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', op, 20],
                        [
                            progn,
                            [
                                'if',
                                ['or', ['!=', is_rem, 0], ['u>', ['+', cur, 20], 'end']],
                                [ret, [call, "rt_w2p_dec_fail", cst]]
                            ],
                            [
                                'let',
                                [
                                    [fn_p, i64, [load, i64, ['i64->ptr', cur], 0]],
                                    [ar, i64, [load, i64, ['i64->ptr', cur], 8]],
                                    [nenv, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 16]]],
                                    [p0, i64, ['+', cur, 20]]
                                ],
                                [
                                    'if',
                                    ['or', ['u>', nenv, 65536], ['u>', nenv, ['-', 'end', p0]]],
                                    [ret, [call, "rt_w2p_dec_fail", cst]]
                                ],
                                [store, i64, cp, 0, p0],
                                [
                                    'let',
                                    [[sv, val, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]]],
                                    ['if', ['==', [load, i64, ['i64->ptr', cst], 16], 0], [ret, [nil]]],
                                    [
                                        'let',
                                        [[clo, val, [call, "rt_alloc_clo", fn_p, ar, nenv, sv]], [i, i64, 0]],
                                        [
                                            while,
                                            ['<', i, nenv],
                                            [
                                                'let',
                                                [[ev, val, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]]],
                                                ['if', ['==', [load, i64, ['i64->ptr', cst], 16], 0], [ret, [nil]]],
                                                [
                                                    'let',
                                                    [
                                                        [cobj, i64, ['-', ['val->i64', clo], 4]],
                                                        [ns, i64, ['tc-load', 'nursery-start']],
                                                        [ne, i64, ['tc-load', 'nursery-end']]
                                                    ],
                                                    [
                                                        'if',
                                                        ['and', ['u>=', cobj, ns], ['u<', cobj, ne]],
                                                        [storex, val, ['i64->ptr', cobj], i, 8, 40, ev],
                                                        ['call-void', "rt_rem_slot", ['+', cobj, ['+', 40, [shl, i, 3]]], ['val->i64', ev]]
                                                    ]
                                                ]
                                            ],
                                            ['set!', i, ['+', i, 1]]
                                        ],
                                        [ret, clo]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [ret, [call, "rt_w2p_dec_fail", cst]]
                ]
            ]
        ],
        [
            routine,
            "rt_wire_decode",
            [[msg, i64]],
            '->',
            [val, i64],
            [
                'let*',
                [
                    [mp, ptr, ['i64->ptr', msg]],
                    [fl, i64, [load, i64, mp, 16]],
                    [is_rem, i64, ['and', [shr, fl, 62], 1]],
                    [plen, i64, ['and', fl, 4294967295]],
                    [beg, i64, ['+', msg, 24]],
                    ['end', i64, ['+', beg, plen]],
                    [cst, i64, ['ptr->i64', [alloca, 32]]],
                    [cp, ptr, ['i64->ptr', cst]]
                ],
                [store, i64, cp, 0, beg],
                [store, i64, cp, 8, 'end'],
                [store, i64, cp, 16, 1],
                [store, i64, cp, 24, is_rem],
                [
                    'let*',
                    [
                        [v, val, [call, "rt_w2p_dec_val", cst, 0]],
                        [cp2, ptr, ['i64->ptr', cst]],
                        [ok, i64, [load, i64, cp2, 16]]
                    ],
                    [
                        'if',
                        ['and', ['!=', ok, 0], ['!=', is_rem, 0], ['!=', [load, i64, cp2, 0], [load, i64, cp2, 8]]],
                        ['set!', ok, 0]
                    ],
                    [ret, ['if', ['!=', ok, 0], v, [nil]], ok]
                ]
            ]
        ],
        [
            routine,
            "rt_xheap_copy",
            [[v, val]],
            '->',
            [val],
            [
                'let',
                [[msg, i64, [call, "rt_wire_encode", v, 0]]],
                [
                    'let-mv',
                    [[out, val], [ok, i64]],
                    [call, "rt_wire_decode", msg],
                    ['call-void', "rt_w2p_msg_free", msg],
                    ['if', ['==', ok, 0], ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_msg_err"]]],
                    [ret, out]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_zero_qwords",
            [[base, i64], [nbytes, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[p, i64, base], [e, i64, ['+', base, nbytes]]],
                [
                    impl,
                    [
                        'x86-64',
                        [
                            'let',
                            [[z, [vec, i64, 2], [vzero, [vec, i64, 2]]]],
                            [
                                while,
                                ['u<', p, e],
                                [
                                    'let',
                                    [[pp, ptr, ['i64->ptr', p]]],
                                    [vstore, [vec, i64, 2], pp, 0, z],
                                    [vstore, [vec, i64, 2], pp, 16, z],
                                    [vstore, [vec, i64, 2], pp, 32, z],
                                    [vstore, [vec, i64, 2], pp, 48, z]
                                ],
                                ['set!', p, ['+', p, 64]]
                            ]
                        ]
                    ],
                    [
                        aarch64,
                        [
                            'let',
                            [[z, [vec, i64, 2], [vzero, [vec, i64, 2]]]],
                            [
                                while,
                                ['u<', p, e],
                                [
                                    'let',
                                    [[pp, ptr, ['i64->ptr', p]]],
                                    [vstore, [vec, i64, 2], pp, 0, z],
                                    [vstore, [vec, i64, 2], pp, 16, z],
                                    [vstore, [vec, i64, 2], pp, 32, z],
                                    [vstore, [vec, i64, 2], pp, 48, z]
                                ],
                                ['set!', p, ['+', p, 64]]
                            ]
                        ]
                    ],
                    [
                        portable,
                        [
                            while,
                            ['u<', p, e],
                            [
                                'let',
                                [[pp, ptr, ['i64->ptr', p]]],
                                [store, i64, pp, 0, 0],
                                [store, i64, pp, 8, 0],
                                [store, i64, pp, 16, 0],
                                [store, i64, pp, 24, 0],
                                [store, i64, pp, 32, 0],
                                [store, i64, pp, 40, 0],
                                [store, i64, pp, 48, 0],
                                [store, i64, pp, 56, 0]
                            ],
                            ['set!', p, ['+', p, 64]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_xf_fields",
            [[obj, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [hdr, i64, [load, i64, ['i64->ptr', obj], 0]],
                    [sub, i64, ['and', hdr, 248]],
                    [totb, i64, [shr, hdr, 8]],
                    [fs, i64, 0],
                    [fe, i64, 0]
                ],
                [
                    'if',
                    ['==', sub, 8],
                    [progn, ['set!', fs, 8], ['set!', fe, 24]],
                    [
                        'if',
                        [
                            'or',
                            ['==', sub, 24],
                            ['==', sub, 40],
                            ['==', sub, 120],
                            ['==', sub, 152],
                            ['==', sub, 176],
                            ['==', sub, 200]
                        ],
                        [progn, ['set!', fs, 8], ['set!', fe, 16]],
                        [
                            'if',
                            ['==', sub, 32],
                            [progn, ['set!', fs, 32], ['set!', fe, totb]],
                            [
                                'if',
                                ['==', sub, 104],
                                [progn, ['set!', fs, 16], ['set!', fe, ['+', 16, [shl, [load, i64, ['i64->ptr', obj], 8], 3]]]],
                                [
                                    'if',
                                    ['==', sub, 168],
                                    [progn, ['set!', fs, 16], ['set!', fe, 24]],
                                    ['if', ['==', sub, 232], [progn, ['set!', fs, 16], ['set!', fe, totb]]]
                                ]
                            ]
                        ]
                    ]
                ],
                ['if', ['u>', fe, totb], ['set!', fe, totb]],
                [ret, fs, fe]
            ]
        ],
        [
            routine,
            "rt_w2p_xf_blk_cls",
            [[bytes, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', bytes, 65536], [ret, 0]],
            ['if', ['==', bytes, 262144], [ret, 1]],
            ['if', ['==', bytes, 1048576], [ret, 2]],
            ['if', ['==', bytes, 4194304], [ret, 3]],
            ['if', ['==', bytes, 16777216], [ret, 4]],
            [ret, -1]
        ],
        [
            routine,
            "rt_w2p_xf_blk_get",
            [[bytes, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[cls, i64, [call, "rt_w2p_xf_blk_cls", bytes]]],
                ['if', ['<', cls, 0], [ret, 0]],
                [
                    'let*',
                    [
                        [lk, i64, ['sym-addr', "rt_xf_blk_lock"]],
                        [lkp, ptr, ['i64->ptr', lk]],
                        [off, i64, [shl, cls, 3]],
                        [hd_a, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_xf_blk_head"], off]]],
                        [cnt_a, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_xf_blk_cnt"], off]]]
                    ],
                    ['if', ['!=', [xchg, i64, lkp, 0, 1], 0], ['call-void', "rt_spin_lock", lk]],
                    [
                        'let',
                        [[b, i64, [load, i64, hd_a, 0]]],
                        [
                            'if',
                            ['!=', b, 0],
                            [
                                progn,
                                [store, i64, hd_a, 0, [load, i64, ['i64->ptr', b], 0]],
                                [store, i64, cnt_a, 0, ['-', [load, i64, cnt_a, 0], 1]]
                            ]
                        ],
                        ['store-rel', i64, lkp, 0, 0],
                        [ret, b]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_xf_blk_release",
            [[m, i64], [bytes, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[cls, i64, [call, "rt_w2p_xf_blk_cls", bytes]]],
                [
                    'if',
                    ['>=', cls, 0],
                    [
                        'let*',
                        [
                            [cap, i64, ['if', ['==', cls, 0], 32, ['if', ['==', cls, 3], 8, ['if', ['==', cls, 4], 4, 16]]]],
                            [lk, i64, ['sym-addr', "rt_xf_blk_lock"]],
                            [lkp, ptr, ['i64->ptr', lk]],
                            [off, i64, [shl, cls, 3]],
                            [hd_a, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_xf_blk_head"], off]]],
                            [cnt_a, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_xf_blk_cnt"], off]]]
                        ],
                        ['if', ['!=', [xchg, i64, lkp, 0, 1], 0], ['call-void', "rt_spin_lock", lk]],
                        [
                            'let',
                            [[cnt, i64, [load, i64, cnt_a, 0]]],
                            [
                                'if',
                                ['<', cnt, cap],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', m], 0, [load, i64, hd_a, 0]],
                                    [store, i64, hd_a, 0, m],
                                    [store, i64, cnt_a, 0, ['+', cnt, 1]],
                                    ['store-rel', i64, lkp, 0, 0],
                                    [ret]
                                ]
                            ]
                        ],
                        ['store-rel', i64, lkp, 0, 0]
                    ]
                ]
            ],
            ['sys-void', munmap, m, bytes]
        ],
        [
            routine,
            "rt_w2p_xf_reserve",
            [[st, i64], [need, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [used, i64, [load, i64, ['i64->ptr', st], 16]],
                    [total, i64, ['+', used, need]],
                    [cap, i64, [load, i64, ['i64->ptr', st], 8]]
                ],
                [
                    'if',
                    ['or', ['u<', total, used], ['u>', total, 536870912]],
                    [progn, [store, i64, ['i64->ptr', st], 48, 3], [ret, 0]]
                ],
                ['if', ['u<=', ['+', total, 48], cap], [ret, 1]],
                [
                    'let*',
                    [
                        [ncap0, i64, ['and', ['+', total, 4143], -4096]],
                        [grown, i64, ['if', ['u<', cap, 16777216], [shl, cap, 2], [shl, cap, 1]]],
                        [ncap1, i64, ['if', ['u>', grown, 65536], grown, 65536]],
                        [ncap2, i64, ['if', ['u>', ncap1, 536875008], 536875008, ncap1]],
                        [ncap, i64, ['if', ['u>', ncap2, ncap0], ncap2, ncap0]]
                    ],
                    [
                        'if',
                        ['u<=', ncap, 16777216],
                        [
                            'if',
                            ['u<=', ncap, 65536],
                            ['set!', ncap, 65536],
                            [
                                'if',
                                ['u<=', ncap, 262144],
                                ['set!', ncap, 262144],
                                [
                                    'if',
                                    ['u<=', ncap, 1048576],
                                    ['set!', ncap, 1048576],
                                    ['if', ['u<=', ncap, 4194304], ['set!', ncap, 4194304], ['set!', ncap, 16777216]]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [nb0, i64, [call, "rt_w2p_xf_blk_get", ncap]],
                            [nb, i64, ['if', ['!=', nb0, 0], nb0, [sys, mmap, 0, ncap, 3, 34, -1, 0]]]
                        ],
                        [
                            'if',
                            ['or', ['<=', nb, 0], ['u>', nb, -4096]],
                            [progn, [store, i64, ['i64->ptr', st], 48, 2], [ret, 0]]
                        ],
                        [memcpy, ['i64->ptr', nb], ['i64->ptr', [load, i64, ['i64->ptr', st], 0]], ['+', used, 48]],
                        [
                            'if',
                            ['!=', [load, i64, ['i64->ptr', st], 56], 0],
                            ['call-void', "rt_w2p_xf_blk_release", [load, i64, ['i64->ptr', st], 0], cap]
                        ],
                        [store, i64, ['i64->ptr', st], 0, nb],
                        [store, i64, ['i64->ptr', st], 8, ncap],
                        [store, i64, ['i64->ptr', st], 56, 1],
                        [ret, 1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_xf_htgrow",
            [[st, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [stp, ptr, ['i64->ptr', st]],
                    [ht, i64, [load, i64, stp, 24]],
                    [cap, i64, [load, i64, stp, 32]],
                    [old_vals, ptr, ['i64->ptr', ['+', ht, [shl, cap, 3]]]],
                    [old_keys, ptr, ['i64->ptr', ht]],
                    [ncap, i64, 0],
                    [nt, i64, 0],
                    [nt_mmap, i64, 0]
                ],
                [
                    'if',
                    ['==', cap, 32],
                    [
                        progn,
                        ['set!', ncap, 512],
                        ['set!', nt, [load, i64, stp, 104]],
                        ['call-void', "rt_w2p_zero_qwords", nt, 4096]
                    ],
                    [
                        'let*',
                        [
                            [ncap0, i64, ['if', ['u>', [shl, cap, 2], 4096], [shl, cap, 2], 4096]],
                            [nbytes, i64, [shl, ncap0, 4]],
                            [kbytes, i64, [shl, ncap0, 3]],
                            [nt0, i64, [call, "rt_w2p_xf_blk_get", nbytes]],
                            [nt1, i64, ['if', ['!=', nt0, 0], nt0, [sys, mmap, 0, nbytes, 3, 34, -1, 0]]]
                        ],
                        [
                            'if',
                            ['or', ['<=', nt1, 0], ['u>', nt1, -4096]],
                            [progn, [store, i64, ['i64->ptr', st], 48, 2], [ret, 0]]
                        ],
                        [
                            'if',
                            ['!=', nt0, 0],
                            ['call-void', "rt_w2p_zero_qwords", nt1, kbytes],
                            [
                                'let',
                                [[poff, i64, 0]],
                                [
                                    while,
                                    ['u<', poff, kbytes],
                                    [store, i64, ['i64->ptr', ['+', nt1, poff]], 0, 0],
                                    ['set!', poff, ['+', poff, 4096]]
                                ]
                            ]
                        ],
                        ['set!', ncap, ncap0],
                        ['set!', nt, nt1],
                        ['set!', nt_mmap, 1]
                    ]
                ],
                [
                    'let*',
                    [
                        [mask, i64, ['-', ncap, 1]],
                        [new_keys, ptr, ['i64->ptr', nt]],
                        [new_vals, ptr, ['i64->ptr', ['+', nt, [shl, ncap, 3]]]],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<', i, cap],
                        [
                            'let',
                            [[k, i64, [loadx, i64, old_keys, i, 8, 0]]],
                            [
                                'if',
                                ['!=', k, 0],
                                [
                                    'let',
                                    [[j, i64, ['and', [shr, ['*', [shr, k, 3], -7046029254386353131], 32], mask]]],
                                    [while, ['!=', [loadx, i64, new_keys, j, 8, 0], 0], ['set!', j, ['and', ['+', j, 1], mask]]],
                                    [storex, i64, new_keys, j, 8, 0, k],
                                    [storex, i64, new_vals, j, 8, 0, [loadx, i64, old_vals, i, 8, 0]]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', st], 64], 0],
                    ['call-void', "rt_w2p_xf_blk_release", ht, [shl, cap, 4]]
                ],
                [
                    'let',
                    [[stp2, ptr, ['i64->ptr', st]]],
                    [store, i64, stp2, 24, nt],
                    [store, i64, stp2, 32, ncap],
                    [store, i64, stp2, 64, nt_mmap],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_xf_addref",
            [[st, i64], [r, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[n, i64, [load, i64, ['i64->ptr', st], 88]], [cap, i64, [load, i64, ['i64->ptr', st], 80]]],
                [
                    'if',
                    ['>=', n, cap],
                    [
                        'let*',
                        [
                            [ncap, i64, ['if', ['u>', [shl, cap, 1], 512], [shl, cap, 1], 512]],
                            [nr, i64, [sys, mmap, 0, [shl, ncap, 3], 3, 34, -1, 0]]
                        ],
                        [
                            'if',
                            ['or', ['<=', nr, 0], ['u>', nr, -4096]],
                            [progn, [store, i64, ['i64->ptr', st], 48, 2], [ret, 0]]
                        ],
                        [memcpy, ['i64->ptr', nr], ['i64->ptr', [load, i64, ['i64->ptr', st], 72]], [shl, n, 3]],
                        [
                            'if',
                            ['!=', [load, i64, ['i64->ptr', st], 96], 0],
                            ['sys-void', munmap, [load, i64, ['i64->ptr', st], 72], [shl, cap, 3]]
                        ],
                        [store, i64, ['i64->ptr', st], 72, nr],
                        [store, i64, ['i64->ptr', st], 80, ncap],
                        [store, i64, ['i64->ptr', st], 96, 1]
                    ]
                ],
                [storex, i64, ['i64->ptr', [load, i64, ['i64->ptr', st], 72]], n, 8, 0, r],
                [store, i64, ['i64->ptr', st], 88, ['+', n, 1]],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_w2p_xf_release_refs",
            [[refs, i64], [n, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[i, i64, 0]],
                [
                    while,
                    ['<', i, n],
                    [
                        'let*',
                        [
                            [e, i64, [loadx, i64, ['i64->ptr', refs], i, 8, 0]],
                            [k, i64, ['and', e, 7]],
                            [p, i64, ['-', e, k]]
                        ],
                        [
                            'if',
                            ['==', k, 1],
                            [
                                'if',
                                ['==', [xadd, i64, ['i64->ptr', p], 8, -1], 1],
                                ['sys-void', munmap, p, [load, i64, ['i64->ptr', p], 0]]
                            ],
                            ['if', ['==', k, 2], ['call-void', "rt_w2p_fut_release_blk", p]]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_xf_val_slow",
            [[st, i64], [w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tg, i64, ['and', w, 7]]],
                ['if', ['or', ['==', tg, 0], ['==', tg, 7], ['==', tg, 3]], [ret, w]],
                [
                    'let*',
                    [
                        [obj, i64, ['-', w, tg]],
                        [hdr, i64, [load, i64, ['i64->ptr', obj], 0]],
                        [sub, i64, ['and', hdr, 248]],
                        [is_sbin, b1, ['and', ['==', tg, 2], ['==', sub, 144]]]
                    ],
                    ['if', ['==', sub, 40], [progn, [store, i64, ['i64->ptr', st], 48, 1], [ret, 0]]],
                    [
                        'if',
                        ['and', ['not', is_sbin], ['!=', ['and', hdr, 1799], 0]],
                        [progn, [store, i64, ['i64->ptr', st], 48, 4], [ret, 0]]
                    ],
                    [
                        while,
                        ['==', 1, 1],
                        [
                            'let*',
                            [
                                [stp, ptr, ['i64->ptr', st]],
                                [ht, i64, [load, i64, stp, 24]],
                                [cap, i64, [load, i64, stp, 32]],
                                [keys, ptr, ['i64->ptr', ht]],
                                [vals, ptr, ['i64->ptr', ['+', ht, [shl, cap, 3]]]],
                                [mask, i64, ['-', cap, 1]],
                                [j, i64, ['and', [shr, ['*', [shr, obj, 3], -7046029254386353131], 32], mask]],
                                [k, i64, [loadx, i64, keys, j, 8, 0]]
                            ],
                            [
                                while,
                                ['and', ['!=', k, 0], ['!=', k, obj]],
                                ['set!', j, ['and', ['+', j, 1], mask]],
                                ['set!', k, [loadx, i64, keys, j, 8, 0]]
                            ],
                            ['if', ['==', k, obj], [ret, [loadx, i64, vals, j, 8, 0]]],
                            [
                                'if',
                                ['and', is_sbin, ['u<=', [shl, ['+', [load, i64, stp, 40], 1], 1], cap]],
                                [
                                    progn,
                                    ['if', ['==', [call, "rt_w2p_xf_addref", st, ['or', ['-', obj, 16], 1]], 0], [ret, 0]],
                                    [xadd, i64, ['i64->ptr', ['-', obj, 16]], 8, 1],
                                    [storex, i64, keys, j, 8, 0, obj],
                                    [storex, i64, vals, j, 8, 0, w],
                                    [store, i64, ['i64->ptr', st], 40, ['+', [load, i64, ['i64->ptr', st], 40], 1]],
                                    [ret, w]
                                ]
                            ],
                            [
                                'if',
                                ['u<=', [shl, ['+', [load, i64, stp, 40], 1], 1], cap],
                                [
                                    'let',
                                    [[totb, i64, [shr, hdr, 8]]],
                                    ['if', ['u<', totb, 16], [progn, [store, i64, ['i64->ptr', st], 48, 4], [ret, 0]]],
                                    ['if', ['==', [call, "rt_w2p_xf_reserve", st, totb], 0], [ret, 0]],
                                    [
                                        'let*',
                                        [
                                            [stp2, ptr, ['i64->ptr', st]],
                                            [off, i64, [load, i64, stp2, 16]],
                                            [ref, i64, ['or', ['or', off, tg], -9223372036854775808]]
                                        ],
                                        [memcpy, ['i64->ptr', ['+', ['+', [load, i64, stp2, 0], 48], off]], ['i64->ptr', obj], totb],
                                        [store, i64, stp2, 16, ['+', off, totb]],
                                        [storex, i64, keys, j, 8, 0, obj],
                                        [storex, i64, vals, j, 8, 0, ref],
                                        [store, i64, stp2, 40, ['+', [load, i64, stp2, 40], 1]],
                                        [
                                            'if',
                                            ['==', sub, 176],
                                            [
                                                'let',
                                                [[pend, i64, ['load-acq', i64, ['i64->ptr', obj], 16]]],
                                                [
                                                    'if',
                                                    ['and', ['!=', pend, 0], ['!=', pend, 1], ['!=', pend, 2]],
                                                    [
                                                        progn,
                                                        ['if', ['==', [call, "rt_w2p_xf_addref", st, ['or', pend, 2]], 0], [ret, 0]],
                                                        ['store-rel', i64, ['i64->ptr', ['+', pend, 64]], 0, 1],
                                                        [xadd, i64, ['i64->ptr', ['+', pend, 56]], 0, 1]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [ret, ref]
                                    ]
                                ]
                            ],
                            ['if', ['==', [call, "rt_w2p_xf_htgrow", st], 0], [ret, 0]]
                        ]
                    ],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_xf_val",
            [[st, i64], [w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['==', ['and', w, 7], 0], ['==', ['and', w, 3], 3]], [ret, w]],
            [
                'let*',
                [
                    [obj, i64, ['and', w, -8]],
                    [hdr, i64, [load, i64, ['i64->ptr', obj], 0]],
                    [sub, i64, ['and', hdr, 248]]
                ],
                [
                    'if',
                    ['or', ['==', sub, 40], ['==', sub, 144], ['==', sub, 176], ['!=', ['and', hdr, 1799], 0]],
                    [tailcall, "rt_w2p_xf_val_slow", st, w]
                ],
                [
                    'let*',
                    [
                        [stp, ptr, ['i64->ptr', st]],
                        [keys, ptr, ['i64->ptr', [load, i64, stp, 24]]],
                        [cap, i64, [load, i64, stp, 32]],
                        [mask, i64, ['-', cap, 1]],
                        [j, i64, ['and', [shr, ['*', [shr, obj, 3], -7046029254386353131], 32], mask]],
                        [k, i64, [loadx, i64, keys, j, 8, 0]]
                    ],
                    [
                        while,
                        ['and', ['!=', k, 0], ['!=', k, obj]],
                        ['set!', j, ['and', ['+', j, 1], mask]],
                        ['set!', k, [loadx, i64, keys, j, 8, 0]]
                    ],
                    ['if', ['==', k, obj], [ret, [loadx, i64, keys, ['+', j, cap], 8, 0]]],
                    [
                        'let*',
                        [
                            [cnt, i64, [load, i64, stp, 40]],
                            [totb, i64, [shr, hdr, 8]],
                            [used, i64, [load, i64, stp, 16]],
                            [bcap, i64, [load, i64, stp, 8]]
                        ],
                        [
                            'if',
                            [
                                'or',
                                ['u>=', cnt, [shr, cap, 1]],
                                ['u<', totb, 16],
                                ['u>', totb, 64],
                                ['u>', ['+', ['+', used, totb], 48], bcap]
                            ],
                            [tailcall, "rt_w2p_xf_val_slow", st, w]
                        ],
                        [
                            'let*',
                            [
                                [dst, ptr, ['i64->ptr', ['+', ['+', [load, i64, stp, 0], 48], used]]],
                                [src, ptr, ['i64->ptr', obj]],
                                [ref, i64, ['or', ['or', used, ['and', w, 7]], -9223372036854775808]]
                            ],
                            [
                                'if',
                                ['==', totb, 24],
                                [
                                    progn,
                                    [store, i64, dst, 0, [load, i64, src, 0]],
                                    [store, i64, dst, 8, [load, i64, src, 8]],
                                    [store, i64, dst, 16, [load, i64, src, 16]]
                                ],
                                [
                                    'let',
                                    [[off, i64, 0]],
                                    [
                                        while,
                                        ['u<', off, totb],
                                        [store, i64, dst, off, [load, i64, src, off]],
                                        ['set!', off, ['+', off, 8]]
                                    ]
                                ]
                            ],
                            [store, i64, stp, 16, ['+', used, totb]],
                            [storex, i64, keys, j, 8, 0, obj],
                            [storex, i64, keys, ['+', j, cap], 8, 0, ref],
                            [store, i64, stp, 40, ['+', cnt, 1]],
                            [ret, ref]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_xf_pack_loop",
            [[st, i64], [scan_in, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [stp, ptr, ['i64->ptr', st]],
                    [buf_base, i64, ['+', [load, i64, stp, 0], 48]],
                    [used, i64, [load, i64, stp, 16]],
                    [keys, ptr, ['i64->ptr', [load, i64, stp, 24]]],
                    [cap, i64, [load, i64, stp, 32]],
                    [cnt, i64, [load, i64, stp, 40]],
                    [mask, i64, ['-', cap, 1]],
                    [scan, i64, scan_in]
                ],
                [
                    while,
                    ['u<', scan, used],
                    [
                        'let*',
                        [
                            [obj_p, ptr, ['i64->ptr', ['+', buf_base, scan]]],
                            [hdr, i64, [load, i64, obj_p, 0]],
                            [sub, i64, ['and', hdr, 248]],
                            [totb, i64, [shr, hdr, 8]],
                            [fs, i64, 0],
                            [fe, i64, 0]
                        ],
                        [
                            'if',
                            ['==', sub, 8],
                            [progn, ['set!', fs, 8], ['set!', fe, 24]],
                            [
                                'if',
                                ['==', sub, 16],
                                [progn, ['set!', scan, ['+', scan, totb]], [continue]],
                                [
                                    'if',
                                    ['==', sub, 104],
                                    [progn, ['set!', fs, 16], ['set!', fe, ['+', 16, [shl, [load, i64, obj_p, 8], 3]]]],
                                    [
                                        'if',
                                        ['==', sub, 232],
                                        [progn, ['set!', fs, 16], ['set!', fe, totb]],
                                        [
                                            'if',
                                            ['==', sub, 168],
                                            [progn, ['set!', fs, 16], ['set!', fe, 24]],
                                            [
                                                'if',
                                                ['==', sub, 32],
                                                [progn, ['set!', fs, 32], ['set!', fe, totb]],
                                                [
                                                    'if',
                                                    [
                                                        'or',
                                                        ['==', sub, 24],
                                                        ['==', sub, 40],
                                                        ['==', sub, 120],
                                                        ['==', sub, 152],
                                                        ['==', sub, 176],
                                                        ['==', sub, 200]
                                                    ],
                                                    [progn, ['set!', fs, 8], ['set!', fe, 16]],
                                                    [progn, ['set!', scan, ['+', scan, totb]], [continue]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['if', ['u>', fe, totb], ['set!', fe, totb]],
                        [
                            'let',
                            [[f, i64, fs]],
                            [
                                while,
                                ['u<', f, fe],
                                [
                                    'let',
                                    [[fw, i64, [load, i64, obj_p, f]]],
                                    [
                                        'if',
                                        ['and', ['>', fw, 0], ['!=', ['and', fw, 7], 0], ['!=', ['and', fw, 3], 3]],
                                        [
                                            'let*',
                                            [
                                                [cobj, i64, ['and', fw, -8]],
                                                [chdr, i64, [load, i64, ['i64->ptr', cobj], 0]],
                                                [csub, i64, ['and', chdr, 248]]
                                            ],
                                            [
                                                'if',
                                                ['or', ['==', csub, 40], ['==', csub, 144], ['==', csub, 176], ['!=', ['and', chdr, 1799], 0]],
                                                [progn, [store, i64, stp, 16, used], [store, i64, stp, 40, cnt], [ret, scan]]
                                            ],
                                            [
                                                'let',
                                                [[j, i64, ['and', [shr, ['*', [shr, cobj, 3], -7046029254386353131], 32], mask]], [k, i64, 0]],
                                                ['set!', k, [loadx, i64, keys, j, 8, 0]],
                                                [
                                                    while,
                                                    ['and', ['!=', k, 0], ['!=', k, cobj]],
                                                    ['set!', j, ['and', ['+', j, 1], mask]],
                                                    ['set!', k, [loadx, i64, keys, j, 8, 0]]
                                                ],
                                                [
                                                    'if',
                                                    ['==', k, cobj],
                                                    [store, i64, obj_p, f, [loadx, i64, keys, ['+', j, cap], 8, 0]],
                                                    [
                                                        'let',
                                                        [[ctotb, i64, [shr, chdr, 8]]],
                                                        [
                                                            'if',
                                                            [
                                                                'or',
                                                                ['u>=', cnt, [shr, cap, 1]],
                                                                ['u<', ctotb, 16],
                                                                ['u>', ctotb, 64],
                                                                ['u>', ['+', ['+', used, ctotb], 48], [load, i64, stp, 8]]
                                                            ],
                                                            [progn, [store, i64, stp, 16, used], [store, i64, stp, 40, cnt], [ret, scan]]
                                                        ],
                                                        [
                                                            'let*',
                                                            [
                                                                [dst, ptr, ['i64->ptr', ['+', buf_base, used]]],
                                                                [src, ptr, ['i64->ptr', cobj]],
                                                                [ref, i64, ['or', ['or', used, ['and', fw, 7]], -9223372036854775808]]
                                                            ],
                                                            [
                                                                'if',
                                                                ['==', ctotb, 24],
                                                                [
                                                                    progn,
                                                                    [store, i64, dst, 0, [load, i64, src, 0]],
                                                                    [store, i64, dst, 8, [load, i64, src, 8]],
                                                                    [store, i64, dst, 16, [load, i64, src, 16]]
                                                                ],
                                                                [
                                                                    'let',
                                                                    [[off, i64, 0]],
                                                                    [
                                                                        while,
                                                                        ['u<', off, ctotb],
                                                                        [store, i64, dst, off, [load, i64, src, off]],
                                                                        ['set!', off, ['+', off, 8]]
                                                                    ]
                                                                ]
                                                            ],
                                                            [storex, i64, keys, j, 8, 0, cobj],
                                                            [storex, i64, keys, ['+', j, cap], 8, 0, ref],
                                                            [store, i64, obj_p, f, ref],
                                                            ['set!', used, ['+', used, ctotb]],
                                                            ['set!', cnt, ['+', cnt, 1]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                ['set!', f, ['+', f, 8]]
                            ]
                        ],
                        ['set!', scan, ['+', scan, totb]]
                    ]
                ],
                [store, i64, stp, 16, used],
                [store, i64, stp, 40, cnt],
                [ret, scan]
            ]
        ],
        [
            routine,
            "rt_w2p_smsg_alloc",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[sc, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0]]],
                ['if', ['==', sc, 0], [tailcall, "rt_w2p_msg_alloc", 232]],
                [
                    'let*',
                    [
                        [slk, i64, ['+', sc, 2128]],
                        [slkp, ptr, ['i64->ptr', slk]],
                        [shd_a, ptr, ['i64->ptr', ['+', sc, 2136]]],
                        [stot_a, ptr, ['i64->ptr', ['+', sc, 2144]]]
                    ],
                    ['if', ['!=', [xchg, i64, slkp, 0, 1], 0], ['call-void', "rt_spin_lock", slk]],
                    [
                        'let',
                        [[n, i64, [load, i64, shd_a, 0]]],
                        [
                            'if',
                            ['!=', n, 0],
                            [
                                progn,
                                [store, i64, shd_a, 0, [load, i64, ['i64->ptr', n], 0]],
                                ['store-rel', i64, slkp, 0, 0],
                                [store, i64, ['i64->ptr', n], 0, 0],
                                [store, i64, ['i64->ptr', n], 8, 256],
                                [store, i64, ['i64->ptr', n], 16, 0],
                                [ret, n]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[tot, i64, [load, i64, stot_a, 0]]],
                        [
                            'if',
                            ['>=', tot, 4096],
                            [progn, ['store-rel', i64, slkp, 0, 0], [tailcall, "rt_w2p_msg_alloc", 232]]
                        ],
                        [store, i64, stot_a, 0, ['+', tot, 64]],
                        ['store-rel', i64, slkp, 0, 0]
                    ],
                    [
                        'let',
                        [[bm, i64, [sys, mmap, 0, 16384, 3, 34, -1, 0]]],
                        [
                            'if',
                            ['or', ['<=', bm, 0], ['u>', bm, -4096]],
                            [
                                progn,
                                ['if', ['!=', [xchg, i64, slkp, 0, 1], 0], ['call-void', "rt_spin_lock", slk]],
                                [store, i64, stot_a, 0, ['-', [load, i64, stot_a, 0], 64]],
                                ['store-rel', i64, slkp, 0, 0],
                                [ret, 0]
                            ]
                        ],
                        [
                            'let',
                            [[k, i64, 1]],
                            [
                                while,
                                ['<', k, 63],
                                [store, i64, ['i64->ptr', ['+', bm, [shl, k, 8]]], 0, ['+', bm, [shl, ['+', k, 1], 8]]],
                                ['set!', k, ['+', k, 1]]
                            ]
                        ],
                        ['if', ['!=', [xchg, i64, slkp, 0, 1], 0], ['call-void', "rt_spin_lock", slk]],
                        [
                            'let',
                            [[ci, i64, [load, i64, ['i64->ptr', ['+', sc, 2152]], 0]]],
                            [
                                'if',
                                ['<', ci, 64],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ['+', ['+', sc, 2160], [shl, ci, 3]]], 0, bm],
                                    [store, i64, ['i64->ptr', ['+', sc, 2152]], 0, ['+', ci, 1]]
                                ]
                            ]
                        ],
                        [store, i64, ['i64->ptr', ['+', bm, 16128]], 0, [load, i64, shd_a, 0]],
                        [store, i64, shd_a, 0, ['+', bm, 256]],
                        ['store-rel', i64, slkp, 0, 0],
                        [store, i64, ['i64->ptr', bm], 0, 0],
                        [store, i64, ['i64->ptr', bm], 8, 256],
                        [store, i64, ['i64->ptr', bm], 16, 0],
                        [ret, bm]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_xfer_pack_opt",
            [[v, val], [allow_small, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let*',
                [[vw, i64, ['val->i64', v]], [vtg, i64, ['and', vw, 7]]],
                [
                    'if',
                    ['or', ['==', vtg, 0], ['==', ['and', vtg, 3], 3]],
                    [
                        'let',
                        [
                            [
                                msg0,
                                i64,
                                ['if', ['!=', allow_small, 0], [call, "rt_w2p_smsg_alloc"], [call, "rt_w2p_msg_alloc", 24]]
                            ]
                        ],
                        ['if', ['==', msg0, 0], [ret, 0, 2]],
                        [
                            'let',
                            [[mp, ptr, ['i64->ptr', msg0]]],
                            [store, i64, mp, 16, 24],
                            [store, i64, mp, 24, vw],
                            [store, i64, mp, 32, 0],
                            [store, i64, mp, 40, 0],
                            [ret, msg0, 0]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [vobj, i64, ['-', vw, vtg]],
                        [vhdr, i64, [load, i64, ['i64->ptr', vobj], 0]],
                        [vsub, i64, ['and', vhdr, 248]],
                        [vtotb, i64, [shr, vhdr, 8]]
                    ],
                    [
                        'if',
                        [
                            'and',
                            ['==', ['and', vhdr, 1799], 0],
                            ['u>=', vtotb, 16],
                            ['u<=', vtotb, 4048],
                            [
                                'or',
                                ['==', vsub, 16],
                                ['==', vsub, 72],
                                ['==', vsub, 216],
                                ['==', vsub, 48],
                                ['==', vsub, 56],
                                ['==', vsub, 88],
                                ['==', vsub, 136],
                                ['==', vsub, 184],
                                ['==', vsub, 248]
                            ]
                        ],
                        [
                            'let',
                            [
                                [
                                    msg1,
                                    i64,
                                    [
                                        'if',
                                        ['and', ['!=', allow_small, 0], ['u<=', vtotb, 208]],
                                        [call, "rt_w2p_smsg_alloc"],
                                        [call, "rt_w2p_msg_alloc", ['+', 24, vtotb]]
                                    ]
                                ]
                            ],
                            ['if', ['==', msg1, 0], [ret, 0, 2]],
                            [
                                'let',
                                [[mp, ptr, ['i64->ptr', msg1]]],
                                [memcpy, ['i64->ptr', ['+', msg1, 48]], ['i64->ptr', vobj], vtotb],
                                [store, i64, mp, 16, ['+', 24, vtotb]],
                                [store, i64, mp, 24, ['or', vtg, -9223372036854775808]],
                                [store, i64, mp, 32, vtotb],
                                [store, i64, mp, 40, 0],
                                [ret, msg1, 0]
                            ]
                        ]
                    ],
                    [
                        'if',
                        [
                            'and',
                            ['==', vtg, 5],
                            ['==', vsub, 104],
                            ['==', ['and', vhdr, 1799], 0],
                            ['u>=', vtotb, 16],
                            ['u<=', vtotb, 4048]
                        ],
                        [
                            'let*',
                            [[vlen, i64, [load, i64, ['i64->ptr', vobj], 8]], [fe, i64, ['+', 16, [shl, vlen, 3]]]],
                            [
                                'if',
                                ['u<=', fe, vtotb],
                                [
                                    'let',
                                    [[f, i64, 16], [all_imm, i64, 1]],
                                    [
                                        while,
                                        ['u<', f, fe],
                                        [
                                            'let',
                                            [[el, i64, [load, i64, ['i64->ptr', vobj], f]]],
                                            [
                                                'if',
                                                ['not', ['or', ['==', ['and', el, 7], 0], ['and', ['>=', el, 0], ['==', ['and', el, 3], 3]]]],
                                                [progn, ['set!', all_imm, 0], [break]]
                                            ]
                                        ],
                                        ['set!', f, ['+', f, 8]]
                                    ],
                                    [
                                        'if',
                                        ['!=', all_imm, 0],
                                        [
                                            'let',
                                            [
                                                [
                                                    msg2,
                                                    i64,
                                                    [
                                                        'if',
                                                        ['and', ['!=', allow_small, 0], ['u<=', vtotb, 208]],
                                                        [call, "rt_w2p_smsg_alloc"],
                                                        [call, "rt_w2p_msg_alloc", ['+', 24, vtotb]]
                                                    ]
                                                ]
                                            ],
                                            ['if', ['==', msg2, 0], [ret, 0, 2]],
                                            [
                                                'let',
                                                [[mp, ptr, ['i64->ptr', msg2]]],
                                                [memcpy, ['i64->ptr', ['+', msg2, 48]], ['i64->ptr', vobj], vtotb],
                                                [store, i64, mp, 16, ['+', 24, vtotb]],
                                                [store, i64, mp, 24, ['or', vtg, -9223372036854775808]],
                                                [store, i64, mp, 32, vtotb],
                                                [store, i64, mp, 40, 0],
                                                [ret, msg2, 0]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [st, i64, ['ptr->i64', [alloca, 112]]],
                    [sbuf, i64, ['ptr->i64', [alloca, 4096]]],
                    [sht0, i64, ['ptr->i64', [alloca, 512]]],
                    [sht1, i64, ['ptr->i64', [alloca, 8192]]],
                    [sref, i64, ['ptr->i64', [alloca, 256]]],
                    [stp, ptr, ['i64->ptr', st]],
                    [root, i64, 0],
                    [scan, i64, 0]
                ],
                [store, i64, stp, 0, sbuf],
                [store, i64, stp, 8, 4096],
                [store, i64, stp, 16, 0],
                [store, i64, stp, 24, sht0],
                [store, i64, stp, 32, 32],
                [store, i64, stp, 40, 0],
                [store, i64, stp, 48, 0],
                [store, i64, stp, 56, 0],
                [store, i64, stp, 64, 0],
                [store, i64, stp, 72, sref],
                [store, i64, stp, 80, 32],
                [store, i64, stp, 88, 0],
                [store, i64, stp, 96, 0],
                [store, i64, stp, 104, sht1],
                ['call-void', "rt_w2p_zero_qwords", sht0, 256],
                ['set!', root, [call, "rt_w2p_xf_val", st, ['val->i64', v]]],
                [
                    while,
                    [
                        'and',
                        ['==', [load, i64, ['i64->ptr', st], 48], 0],
                        ['u<', scan, [load, i64, ['i64->ptr', st], 16]]
                    ],
                    ['set!', scan, [call, "rt_w2p_xf_pack_loop", st, scan]],
                    [
                        'if',
                        [
                            'and',
                            ['==', [load, i64, ['i64->ptr', st], 48], 0],
                            ['u<', scan, [load, i64, ['i64->ptr', st], 16]]
                        ],
                        [
                            'let*',
                            [
                                [obj_p, i64, ['+', ['+', [load, i64, ['i64->ptr', st], 0], 48], scan]],
                                [totb, i64, [shr, [load, i64, ['i64->ptr', obj_p], 0], 8]]
                            ],
                            [
                                'let-mv',
                                [[fs, i64], [fe, i64]],
                                [call, "rt_w2p_xf_fields", obj_p],
                                [
                                    'let',
                                    [[f, i64, fs]],
                                    [
                                        while,
                                        ['and', ['==', [load, i64, ['i64->ptr', st], 48], 0], ['u<', f, fe]],
                                        [
                                            'let*',
                                            [
                                                [fa, i64, ['+', ['+', ['+', [load, i64, ['i64->ptr', st], 0], 48], scan], f]],
                                                [fw, i64, [load, i64, ['i64->ptr', fa], 0]]
                                            ],
                                            [
                                                'if',
                                                ['and', ['>', fw, 0], ['!=', ['and', fw, 7], 0], ['!=', ['and', fw, 3], 3]],
                                                [
                                                    'let',
                                                    [[nw, i64, [call, "rt_w2p_xf_val", st, fw]]],
                                                    [
                                                        store,
                                                        i64,
                                                        ['i64->ptr', ['+', ['+', ['+', [load, i64, ['i64->ptr', st], 0], 48], scan], f]],
                                                        0,
                                                        nw
                                                    ]
                                                ]
                                            ]
                                        ],
                                        ['set!', f, ['+', f, 8]]
                                    ]
                                ]
                            ],
                            ['set!', scan, ['+', scan, totb]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['and', ['==', [load, i64, ['i64->ptr', st], 48], 0], ['!=', [load, i64, ['i64->ptr', st], 56], 0]],
                    [call, "rt_w2p_xf_reserve", st, [shl, [load, i64, ['i64->ptr', st], 88], 3]]
                ],
                [
                    'let*',
                    [
                        [status, i64, [load, i64, ['i64->ptr', st], 48]],
                        [used, i64, [load, i64, ['i64->ptr', st], 16]],
                        [nref, i64, [load, i64, ['i64->ptr', st], 88]],
                        [plen, i64, ['+', ['+', 24, used], [shl, nref, 3]]],
                        [need, i64, ['and', ['+', plen, 4119], -4096]],
                        [msg, i64, 0]
                    ],
                    [
                        'if',
                        ['and', ['==', status, 0], ['!=', [load, i64, ['i64->ptr', st], 56], 0]],
                        [
                            'let',
                            [[cap, i64, [load, i64, ['i64->ptr', st], 8]]],
                            ['set!', msg, [load, i64, ['i64->ptr', st], 0]],
                            [store, i64, ['i64->ptr', st], 56, 0],
                            [
                                'let',
                                [[keep, i64, ['if', ['==', ['arch-id'], 1], ['and', ['+', need, 16383], -16384], need]]],
                                [
                                    'if',
                                    ['and', ['<', [call, "rt_w2p_xf_blk_cls", cap], 0], ['>=', ['-', cap, keep], 65536]],
                                    [progn, ['sys-void', munmap, ['+', msg, keep], ['-', cap, keep]], ['set!', cap, keep]]
                                ]
                            ],
                            [store, i64, ['i64->ptr', msg], 0, 0],
                            [store, i64, ['i64->ptr', msg], 8, cap]
                        ],
                        [
                            'if',
                            ['==', status, 0],
                            [
                                progn,
                                [
                                    'set!',
                                    msg,
                                    [
                                        'if',
                                        ['and', ['!=', allow_small, 0], ['u<=', plen, 232]],
                                        [call, "rt_w2p_smsg_alloc"],
                                        [call, "rt_w2p_msg_alloc", plen]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', msg, 0],
                                    ['set!', status, 2],
                                    [
                                        progn,
                                        [
                                            'if',
                                            ['>', need, ['if', ['==', ['arch-id'], 1], 16384, 4096]],
                                            [progn, [store, i64, ['i64->ptr', msg], 0, 0], [store, i64, ['i64->ptr', msg], 8, need]]
                                        ],
                                        [
                                            memcpy,
                                            ['i64->ptr', ['+', msg, 48]],
                                            ['i64->ptr', ['+', [load, i64, ['i64->ptr', st], 0], 48]],
                                            used
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', status, 0],
                        [
                            progn,
                            [store, i64, ['i64->ptr', msg], 16, ['if', ['>', nref, 0], ['or', plen, 288230376151711744], plen]],
                            [store, i64, ['i64->ptr', msg], 24, root],
                            [store, i64, ['i64->ptr', msg], 32, used],
                            [store, i64, ['i64->ptr', msg], 40, nref],
                            [
                                'if',
                                ['>', nref, 0],
                                [
                                    memcpy,
                                    ['i64->ptr', ['+', ['+', msg, 48], used]],
                                    ['i64->ptr', [load, i64, ['i64->ptr', st], 72]],
                                    [shl, nref, 3]
                                ]
                            ]
                        ],
                        ['call-void', "rt_w2p_xf_release_refs", [load, i64, ['i64->ptr', st], 72], nref]
                    ],
                    [
                        'if',
                        ['!=', [load, i64, ['i64->ptr', st], 56], 0],
                        [
                            'call-void',
                            "rt_w2p_xf_blk_release",
                            [load, i64, ['i64->ptr', st], 0],
                            [load, i64, ['i64->ptr', st], 8]
                        ]
                    ],
                    [
                        'if',
                        ['!=', [load, i64, ['i64->ptr', st], 64], 0],
                        [
                            'call-void',
                            "rt_w2p_xf_blk_release",
                            [load, i64, ['i64->ptr', st], 24],
                            [shl, [load, i64, ['i64->ptr', st], 32], 4]
                        ]
                    ],
                    [
                        'if',
                        ['!=', [load, i64, ['i64->ptr', st], 96], 0],
                        ['sys-void', munmap, [load, i64, ['i64->ptr', st], 72], [shl, [load, i64, ['i64->ptr', st], 80], 3]]
                    ],
                    [ret, msg, status]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_xfer_pack",
            [[v, val]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [tailcall, "rt_w2p_xfer_pack_opt", v, 0]
        ],
        [
            routine,
            "rt_w2p_xfer_fail_msg",
            [[status, i64]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', status, 3], [ret, [data, "rt_d_w2p_msg_xfer_big"]]],
            ['if', ['==', status, 1], [ret, [data, "rt_d_w2p_msg_xfer_cell"]]],
            [ret, [data, "rt_d_w2p_msg_xfer_bad"]]
        ],
        [
            routine,
            "rt_w2p_xfer_raise",
            [[status, i64]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            ['if', ['==', status, 2], ['call-void', "rt_gc_oom"]],
            ['let', [[m, val, [call, "rt_w2p_xfer_fail_msg", status]]], [tailcall, "rt_fatal_str", m]]
        ],
        [
            routine,
            "rt_w2p_xf_reloc_range",
            [[dst, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [p, i64, dst],
                    ['end', i64, ['+', dst, n]],
                    [bias, i64, ['xor', dst, -9223372036854775808]],
                    [has_fut, i64, 0]
                ],
                [
                    while,
                    ['u<', p, 'end'],
                    [
                        'let*',
                        [
                            [pp, ptr, ['i64->ptr', p]],
                            [hdr, i64, [load, i64, pp, 0]],
                            [sub, i64, ['and', hdr, 248]],
                            [totb, i64, [shr, hdr, 8]]
                        ],
                        [
                            'if',
                            ['==', sub, 8],
                            [
                                'let',
                                [[w0, i64, [load, i64, pp, 8]], [w1, i64, [load, i64, pp, 16]]],
                                ['if', ['and', ['<', w0, 0], ['!=', ['and', w0, 7], 0]], [store, i64, pp, 8, ['+', w0, bias]]],
                                ['if', ['and', ['<', w1, 0], ['!=', ['and', w1, 7], 0]], [store, i64, pp, 16, ['+', w1, bias]]]
                            ],
                            [
                                'if',
                                ['!=', sub, 16],
                                [
                                    'if',
                                    ['==', sub, 104],
                                    [
                                        'let*',
                                        [
                                            [fe0, i64, ['+', 16, [shl, [load, i64, pp, 8], 3]]],
                                            [fe, i64, ['if', ['u>', fe0, totb], totb, fe0]],
                                            [f, i64, 16]
                                        ],
                                        [
                                            while,
                                            ['u<', f, fe],
                                            [
                                                'let',
                                                [[w, i64, [load, i64, pp, f]]],
                                                ['if', ['and', ['<', w, 0], ['!=', ['and', w, 7], 0]], [store, i64, pp, f, ['+', w, bias]]]
                                            ],
                                            ['set!', f, ['+', f, 8]]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', sub, 232],
                                        [
                                            'let',
                                            [[f, i64, 16]],
                                            [
                                                while,
                                                ['u<', f, totb],
                                                [
                                                    'let',
                                                    [[w, i64, [load, i64, pp, f]]],
                                                    ['if', ['and', ['<', w, 0], ['!=', ['and', w, 7], 0]], [store, i64, pp, f, ['+', w, bias]]]
                                                ],
                                                ['set!', f, ['+', f, 8]]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['==', sub, 168],
                                            [
                                                'let',
                                                [[w, i64, [load, i64, pp, 16]]],
                                                ['if', ['and', ['<', w, 0], ['!=', ['and', w, 7], 0]], [store, i64, pp, 16, ['+', w, bias]]]
                                            ],
                                            [
                                                'if',
                                                ['==', sub, 32],
                                                [
                                                    'let',
                                                    [[f, i64, 32]],
                                                    [
                                                        while,
                                                        ['u<', f, totb],
                                                        [
                                                            'let',
                                                            [[w, i64, [load, i64, pp, f]]],
                                                            ['if', ['and', ['<', w, 0], ['!=', ['and', w, 7], 0]], [store, i64, pp, f, ['+', w, bias]]]
                                                        ],
                                                        ['set!', f, ['+', f, 8]]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    [
                                                        'or',
                                                        ['==', sub, 24],
                                                        ['==', sub, 40],
                                                        ['==', sub, 120],
                                                        ['==', sub, 152],
                                                        ['==', sub, 176],
                                                        ['==', sub, 200]
                                                    ],
                                                    [
                                                        progn,
                                                        [
                                                            'let',
                                                            [[w, i64, [load, i64, pp, 8]]],
                                                            ['if', ['and', ['<', w, 0], ['!=', ['and', w, 7], 0]], [store, i64, pp, 8, ['+', w, bias]]]
                                                        ],
                                                        [
                                                            'if',
                                                            ['==', sub, 176],
                                                            [
                                                                'let',
                                                                [[pend, i64, [load, i64, pp, 16]]],
                                                                ['if', ['and', ['!=', pend, 0], ['!=', pend, 1], ['!=', pend, 2]], ['set!', has_fut, 1]]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', p, ['+', p, totb]]
                    ]
                ],
                [ret, has_fut]
            ]
        ],
        [
            routine,
            "rt_w2p_xfer_unpack",
            [[msg, i64]],
            '->',
            [val],
            ['if', ['==', msg, 0], [progn, ['call-void', "rt_gc_oom"], [ret, [nil]]]],
            [
                'let*',
                [
                    [mp, ptr, ['i64->ptr', msg]],
                    [root, i64, [load, i64, mp, 24]],
                    [n, i64, [load, i64, mp, 32]],
                    [nref, i64, [load, i64, mp, 40]],
                    [dst, i64, ['if', ['==', n, 0], 0, [call, "rt_alloc", n]]],
                    [i, i64, 0]
                ],
                [
                    while,
                    ['<', i, nref],
                    [
                        'let',
                        [[e, i64, [loadx, i64, ['i64->ptr', ['+', ['+', msg, 48], n]], i, 8, 0]]],
                        [
                            'if',
                            ['==', ['and', e, 7], 1],
                            ['if', ['==', [call, "rt_w2p_sbin_register", ['-', e, 1]], 0], ['call-void', "rt_gc_oom"]]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                ['if', ['==', n, 0], [ret, ['i64->val', root]]],
                [memcpy, ['i64->ptr', dst], ['i64->ptr', ['+', msg, 48]], n],
                [
                    'if',
                    ['!=', [call, "rt_w2p_xf_reloc_range", dst, n], 0],
                    [
                        'let',
                        [[p, i64, dst], ['end', i64, ['+', dst, n]]],
                        [
                            while,
                            ['u<', p, 'end'],
                            [
                                'let',
                                [[hdr, i64, [load, i64, ['i64->ptr', p], 0]]],
                                [
                                    'if',
                                    ['==', ['and', hdr, 248], 176],
                                    [
                                        'let',
                                        [[pend, i64, [load, i64, ['i64->ptr', p], 16]]],
                                        [
                                            'if',
                                            ['and', ['!=', pend, 0], ['!=', pend, 1], ['!=', pend, 2]],
                                            [
                                                'if',
                                                ['==', [call, "rt_w1s_fut_weak_reg", p, pend, 0], 0],
                                                ['call-void', "rt_gc_oom"],
                                                [xadd, i64, ['i64->ptr', ['+', pend, 56]], 0, 1]
                                            ]
                                        ]
                                    ]
                                ],
                                ['set!', p, ['+', p, [shr, hdr, 8]]]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['and', ['<', root, 0], ['!=', ['and', root, 7], 0]],
                    [ret, ['i64->val', ['+', root, ['xor', dst, -9223372036854775808]]]]
                ],
                [ret, ['i64->val', root]]
            ]
        ]
    ].

%% Alien-S let* bindings for t = w & 0x7f.. and out = the i64 variable w with every ASCII A-Z byte lane folded to
%% a-z: the lane test ((t + 0x3f..) ^ (t + 0x25..)) & ~(w | 0x7f..) is branch-free and exact for all 256 byte
%% values (lanes >= 0x80 never fold), matching rt_w2p_copy_lower and rt_d_w2p_lc256.
xa_air_rt_w2p_lc_binds(W, Tv, Out) ->
    [
        [Tv, i64, ['and', W, 9187201950435737471]],
        [
            Out,
            i64,
            [
                'or',
                W,
                [
                    shr,
                    [
                        'and',
                        ['xor', ['+', Tv, 4557430888798830399], ['+', Tv, 2676586395008836901]],
                        ['xor', ['or', W, 9187201950435737471], -1]
                    ],
                    2
                ]
            ]
        ]
    ].

%% Alien-S let* bindings of the 2..4-byte class word lw: without fold, raw little-endian bytes (using a masked i32
%% load for k=3 when str-safe guarantees an Alien string with NUL terminator); with fold, SWAR-lowercased in place.
xa_air_rt_w2p_cls_binds(Fold, StrSafe, K) ->
    RawExpr = case (K == 2) of
        true -> [zext, i64, [load, i16, bp, 0]];
        false -> case (K == 3) of
            true -> case al_truthy(StrSafe) of
                true -> ['and', [zext, i64, [load, i32, bp, 0]], 16777215];
                false -> ['or', [zext, i64, [load, i16, bp, 0]], [shl, [zext, i64, [load, i8, bp, 2]], 16]]
            end;
            false -> [zext, i64, [load, i32, bp, 0]]
        end
    end,
    case al_truthy(Fold) of
        true -> al_cons([w, i64, RawExpr], xa_air_rt_w2p_lc_binds(w, t1, lw));
        false -> [[lw, i64, RawExpr]]
    end.

%% Alien-S statements probing the symbol table with hash h bound by the enclosing let*: load the bucket head (plain
%% indexed load on x86-64, whose loads already have acquire order; load-acq elsewhere), walk the chain checking the
%% exact name predicate `match` directly (no redundant [cur+16]==h compare for <=16B classes). Probe the head
%% before entering the chain loop, so a first-hit lookup falls through instead of jumping into a loop header.
xa_air_rt_w2p_sym_probe(Match, Miss) ->
    Probe = [
        'let',
        [[nvp, ptr, ['i64->ptr', [load, i64, ['i64->ptr', cur], 8]]]],
        ['if', Match, [ret, ['i64->val', ['+', cur, 3]]]]
    ],
    Next = ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 24]],
    [
        [
            impl,
            [
                'x86-64',
                [
                    'set!',
                    cur,
                    [
                        loadx,
                        i64,
                        ['i64->ptr', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]],
                        ['and', h, 16383],
                        8,
                        0
                    ]
                ]
            ],
            [
                portable,
                [
                    'set!',
                    cur,
                    [
                        'load-acq',
                        i64,
                        [
                            'i64->ptr',
                            ['+', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0], [shl, ['and', h, 16383], 3]]
                        ],
                        0
                    ]
                ]
            ]
        ],
        ['if', ['!=', cur, 0], [progn, Probe, Next, [while, ['!=', cur, 0], Probe, Next]]],
        Miss
    ].

%% Miss statement of a class lookup: the case-folding lookups (fold) insert through rt_intern_buf_miss with length nlen;
%% the raw lookups retry the name in their folding twin `twin` (rt_w2p_intern_fold or rt_w2p_intern_long_fold).
xa_air_rt_w2p_cls_miss(Fold, Nlen, Twin) ->
    case al_truthy(Fold) of
        true -> [tailcall, "rt_intern_buf_miss", ['ptr->i64', bp], Nlen, ['and', h, 16383], h];
        false -> [tailcall, Twin, ['ptr->i64', bp], n]
    end.

%% One 1-imul keyed bijective lookup for 0..4B classes (where input fits in 32 bits and multiplier y is independent
%% of input bytes, so m = (x_expr ^ seed) * (y_expr | 1), h = m ^ (m >> 32) achieves full SAC avalanche across all
%% bucket/HAMT bits without 128-bit mul/umulh), then probes the bucket for `match` or runs `miss`.
xa_air_rt_w2p_sym_lookup_short(Binds, XExpr, YExpr, Match, Miss) ->
    ['let*' | al_cons(xa_air_rt_w2p_append(
    Binds,
    [
        [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
        [hm, i64, ['*', ['xor', XExpr, seed], ['or', YExpr, 1]]],
        [h, i64, ['xor', hm, [shr, hm, 32]]],
        [cur, i64, 0]
    ]
), xa_air_rt_w2p_sym_probe(Match, Miss))].

%% One 128-bit wymix lookup for 5..16B names (64-bit packed inputs needing full 128-bit product mixing):
%% m = wymix(lw ^ seed, y), h = m ^ (m >> 32), then probes the bucket for `match` or runs `miss`.
xa_air_rt_w2p_sym_lookup(Binds, Y, Match, Miss) ->
    ['let*' | al_cons(xa_air_rt_w2p_append(
    Binds,
    [
        [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
        [x, i64, ['xor', lw, seed]],
        [y, i64, Y],
        [hm, i64, ['xor', ['*', x, y], [umulh, x, y]]],
        [h, i64, ['xor', hm, [shr, hm, 32]]],
        [cur, i64, 0]
    ]
), xa_air_rt_w2p_sym_probe(Match, Miss))].

%% Match test of the 1..4-byte classes: the stored name has length nlen and its word `sword` equals lw.
xa_air_rt_w2p_sym_match(Nlen, Sword) ->
    ['and', ['==', [load, i64, nvp, 6], Nlen], ['==', Sword, lw]].

%% Alien-S dispatch over length classes 0..7 for bp and n < 8 (when long-opt is non-nil, n >= 8 branches to long-opt).
%% 0..4B hashes lw with 1-imul keyed mix; 5..7B packs the overlapping u32 halves into 64-bit lw and hashes with
%% 128-bit wymix(lw ^ seed, seed + K + n) for unbiased SAC across all bits; fold=t SWAR-lowercases first.
xa_air_rt_w2p_intern_short_classes(Fold, StrSafe, LongOpt) ->
    Cls47 = [
        'if',
        ['==', n, 4],
        xa_air_rt_w2p_sym_lookup_short(
            xa_air_rt_w2p_cls_binds(Fold, StrSafe, 4),
            lw,
            ['+', seed, 2135587865],
            xa_air_rt_w2p_sym_match(4, [zext, i64, [load, i32, nvp, 14]]),
            xa_air_rt_w2p_cls_miss(Fold, 4, "rt_w2p_intern_fold")
        ),
        xa_air_rt_w2p_sym_lookup(
            case al_truthy(Fold) of
                true ->
                    al_cons([
                w0,
                i64,
                ['or', [zext, i64, [load, i32, bp, 0]], [shl, [zext, i64, [load, i32, ['ptr+', bp, n], -4]], 32]]
            ], xa_air_rt_w2p_lc_binds(w0, t1, lw));
                false ->
                    [
                        [
                            lw,
                            i64,
                            ['or', [zext, i64, [load, i32, bp, 0]], [shl, [zext, i64, [load, i32, ['ptr+', bp, n], -4]], 32]]
                        ]
                    ]
            end,
            ['+', ['+', seed, n], 2135587861],
            [
                'and',
                ['==', [load, i64, nvp, 6], n],
                [
                    '==',
                    ['or', [zext, i64, [load, i32, nvp, 14]], [shl, [zext, i64, [load, i32, ['ptr+', nvp, n], 10]], 32]],
                    lw
                ]
            ],
            xa_air_rt_w2p_cls_miss(Fold, n, "rt_w2p_intern_fold")
        )
    ],
    [
        'if',
        ['u<', n, 4],
        [
            'if',
            ['==', n, 3],
            xa_air_rt_w2p_sym_lookup_short(
                xa_air_rt_w2p_cls_binds(Fold, StrSafe, 3),
                lw,
                ['+', seed, 2135587864],
                xa_air_rt_w2p_sym_match(3, [zext, i64, [load, i32, nvp, 14]]),
                xa_air_rt_w2p_cls_miss(Fold, 3, "rt_w2p_intern_fold")
            ),
            [
                'if',
                ['==', n, 2],
                xa_air_rt_w2p_sym_lookup_short(
                    xa_air_rt_w2p_cls_binds(Fold, StrSafe, 2),
                    lw,
                    ['+', seed, 2135587863],
                    xa_air_rt_w2p_sym_match(2, ['and', [zext, i64, [load, i32, nvp, 14]], 65535]),
                    xa_air_rt_w2p_cls_miss(Fold, 2, "rt_w2p_intern_fold")
                ),
                [
                    'if',
                    ['==', n, 0],
                    [tailcall, "rt_w2p_intern_empty", ['ptr->i64', bp]],
                    [
                        'let',
                        [
                            [
                                lw,
                                i64,
                                case al_truthy(Fold) of
                                    true ->
                                        [
                                            zext,
                                            i64,
                                            [
                                                loadx,
                                                i8,
                                                ['i64->ptr', ['val->i64', [data, "rt_d_w2p_lc256"]]],
                                                [zext, i64, [load, i8, bp, 0]],
                                                1,
                                                0
                                            ]
                                        ];
                                    false -> [zext, i64, [load, i8, bp, 0]]
                                end
                            ]
                        ],
                        [
                            'if',
                            ['==', lw, 116],
                            [
                                'let',
                                [[tv, i64, ['val->i64', [true]]]],
                                ['if', ['and', ['!=', tv, 0], ['!=', tv, 7]], [ret, ['i64->val', tv]]]
                            ]
                        ],
                        xa_air_rt_w2p_sym_lookup_short(
                            nil,
                            lw,
                            ['+', seed, 2135587862],
                            xa_air_rt_w2p_sym_match(1, [zext, i64, [load, i8, nvp, 14]]),
                            xa_air_rt_w2p_cls_miss(Fold, 1, "rt_w2p_intern_fold")
                        )
                    ]
                ]
            ]
        ],
        case (LongOpt =:= nil orelse LongOpt =:= []) of
            true -> Cls47;
            false -> ['if', ['u>=', n, 8], LongOpt, Cls47]
        end
    ].

%% rt_w2p_intern_ptr_core (fold nil), the lock-free bucket-table lookup behind arbitrary-buffer interning, and its
%% case-folding twin rt_w2p_intern_fold (fold t): n >= 8 routes to rt_intern_buf_long / rt_w2p_intern_long_fold.
xa_air_rt_w2p_intern_ptr_routine(Fold) ->
    [
        routine,
        case al_truthy(Fold) of
            true -> "rt_w2p_intern_fold";
            false -> "rt_w2p_intern_ptr_core"
        end,
        [[buf, i64], [n, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[bp, ptr, ['i64->ptr', buf]]],
            xa_air_rt_w2p_intern_short_classes(
                Fold,
                nil,
                [
                    tailcall,
                    case al_truthy(Fold) of
                        true -> "rt_w2p_intern_long_fold";
                        false -> "rt_intern_buf_long"
                    end,
                    ['ptr->i64', bp],
                    n
                ]
            )
        ]
    ].

%% rt_w2p_intern_str_short: frameless n < 8 bucket-table lookup for known Alien string buffers (miss path of
%% rt_str_range_to_sym); omits n >= 8 and uses a masked 32-bit load for n == 3 (in-bounds via NUL terminator).
xa_air_rt_w2p_intern_str_short_routine() ->
    [
        routine,
        "rt_w2p_intern_str_short",
        [[buf, i64], [n, i64]],
        '->',
        [val],
        [attrs, noguard],
        ['let', [[bp, ptr, ['i64->ptr', buf]]], xa_air_rt_w2p_intern_short_classes(nil, true, nil)]
    ].

%% rt_str_range_to_sym, the fused (sym (slice s i j)) entry (overrides W1): frameless tag/bounds checks, then
%% epoch-guarded 1..7B cache probe (TC+81920, 1024x16B) and direct tailcall to rt_intern_buf_long for 8..512B.
%% That path probes the 8..16B cache (TC+98304, 512x32B); both 16 KiB tables are touched only on cache use.
xa_air_rt_w2p_srsym_routine() ->
    [
        routine,
        "rt_str_range_to_sym",
        [[s, val], [i, val], [j, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [[p, i64, ['+', ['val->i64', s], 14]], [wi, i64, ['val->i64', i]], [wj, i64, ['val->i64', j]]],
            [
                'if',
                ['!=', ['and', ['or', p, ['or', wi, wj]], 7], 0],
                [tailcall, "rt_w2p_srsym_slow", ['i64->val', ['-', p, 14]], ['i64->val', wi], ['i64->val', wj]]
            ],
            [
                'let',
                [[slen, i64, [load, i64, ['i64->ptr', p], -8]]],
                [
                    'if',
                    ['or', ['u>', wi, wj], ['u>', wj, [shl, slen, 3]]],
                    [tailcall, "rt_w2p_srsym_slow", ['i64->val', ['-', p, 14]], ['i64->val', wi], ['i64->val', wj]]
                ],
                [
                    'let',
                    [[si, i64, [sar, wi, 3]], [n, i64, [sar, ['-', wj, wi], 3]]],
                    [
                        'let',
                        [[buf, i64, ['+', p, si]]],
                        [
                            'if',
                            ['and', ['u<', ['-', n, 1], 7], ['u<=', ['+', si, 8], slen]],
                            [
                                'let*',
                                [
                                    [raw, i64, [load, i64, ['i64->ptr', buf], 0]],
                                    [mask, i64, [loadx, i64, ['i64->ptr', ['val->i64', [data, "rt_d_w2p_mask8"]]], n, 8, 0]],
                                    [key, i64, ['or', ['and', raw, mask], [shl, n, 56]]],
                                    [off, i64, ['and', [shr, ['*', key, -7046029254386353131], 50], 16368]],
                                    [tc, i64, ['tc-load', base]],
                                    [ep, i64, ['+', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 1]]
                                ],
                                [
                                    'if',
                                    ['==', [load, i64, ['i64->ptr', ['+', tc, 73712]], 0], ep],
                                    [
                                        'let',
                                        [[ent, ptr, ['i64->ptr', ['+', ['+', tc, 81920], off]]]],
                                        ['if', ['==', [load, i64, ent, 0], key], [ret, [load, val, ent, 8]]]
                                    ]
                                ],
                                [tailcall, "rt_w2p_sym_c1_miss", buf, n, key, off]
                            ]
                        ],
                        ['if', ['u<', n, 8], [tailcall, "rt_w2p_intern_str_short", buf, n]],
                        [
                            'if',
                            ['u>', n, 512],
                            [tailcall, "rt_w2p_srsym_slow", ['i64->val', ['-', p, 14]], ['i64->val', wi], ['i64->val', wj]]
                        ],
                        [tailcall, "rt_intern_buf_long", buf, n]
                    ]
                ]
            ]
        ]
    ].

%% rt_w2p_intern_long_core (fold nil) and its case-folding twin rt_w2p_intern_long_fold (fold t), the 8..16-byte
%% bucket-table lookups (n >= 17: rt_w2p_intern_xlong, resp. its twin): qwords lw = q[0], b = q[n-8] hash as m =
%% wymix(lw ^ seed, b ^ (seed + K + n)), h = m ^ (m >> 32); the twin inserts on a miss, the raw lookup retries folded.
xa_air_rt_w2p_intern_long_routine(Fold) ->
    [
        routine,
        case al_truthy(Fold) of
            true -> "rt_w2p_intern_long_fold";
            false -> "rt_w2p_intern_long_core"
        end,
        [[buf, i64], [n, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[bp, ptr, ['i64->ptr', buf]]],
            [
                'if',
                ['u>', n, 16],
                [
                    tailcall,
                    case al_truthy(Fold) of
                        true -> "rt_w2p_intern_xlong_fold";
                        false -> "rt_w2p_intern_xlong"
                    end,
                    ['ptr->i64', bp],
                    n
                ]
            ],
            xa_air_rt_w2p_sym_lookup(
                case al_truthy(Fold) of
                    true ->
                        al_cons([wa, i64, [load, i64, bp, 0]], xa_air_rt_w2p_append(
                    xa_air_rt_w2p_lc_binds(wa, ta, lw),
                    al_cons([wb, i64, [load, i64, ['ptr+', bp, n], -8]], xa_air_rt_w2p_lc_binds(wb, tb, b))
                ));
                    false -> [[lw, i64, [load, i64, bp, 0]], [b, i64, [load, i64, ['ptr+', bp, n], -8]]]
                end,
                ['xor', b, ['+', ['+', seed, n], 2135587861]],
                [
                    'and',
                    ['==', [load, i64, nvp, 6], n],
                    ['==', [load, i64, nvp, 14], lw],
                    ['==', [load, i64, ['ptr+', nvp, n], 6], b]
                ],
                xa_air_rt_w2p_cls_miss(Fold, n, "rt_w2p_intern_long_fold")
            )
        ]
    ].

%% Final let* bindings of the n >= 17-byte hash, from the last two qwords la and lb and the absorbed acc.
xa_air_rt_w2p_sym_hash_tail() ->
    [
        [xa, i64, ['xor', la, seed]],
        [yb, i64, ['xor', lb, acc]],
        [hm, i64, ['xor', ['*', xa, yb], [umulh, xa, yb]]],
        [h, i64, ['xor', hm, [shr, hm, 32]]]
    ].

%% Alien-S let* binding h, the keyed wymix hash of the n >= 17-byte name at buf, around `body`: acc = seed + K + n
%% absorbs each prefix qword before the last 16 bytes via keyed 128-bit wymix(acc, q ^ seed), then finishes with
%% 128-bit keyed wymix(q[n-16] ^ seed, q[n-8] ^ acc), h = m ^ (m >> 32).
xa_air_rt_w2p_sym_hash_let(Fold, Body) ->
    [
        'let*',
        [
            [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
            [acc, i64, ['+', ['+', seed, n], 2135587861]],
            [p, i64, buf],
            [e, i64, ['+', buf, ['-', n, 16]]]
        ],
        [
            while,
            ['u<', p, e],
            [
                'let*',
                case al_truthy(Fold) of
                    true -> al_cons([w, i64, [load, i64, ['i64->ptr', p], 0]], xa_air_rt_w2p_append(xa_air_rt_w2p_lc_binds(w, t1, lw), [[x, i64, ['xor', lw, seed]]]));
                    false -> [[x, i64, ['xor', [load, i64, ['i64->ptr', p], 0], seed]]]
                end,
                ['set!', acc, ['xor', ['*', acc, x], [umulh, acc, x]]],
                ['set!', p, ['+', p, 8]]
            ]
        ],
        ['let*' | al_cons(case al_truthy(Fold) of
            true ->
                al_cons([wa, i64, [load, i64, ['i64->ptr', e], 0]], xa_air_rt_w2p_append(
            xa_air_rt_w2p_lc_binds(wa, ta, la),
            al_cons([wb, i64, [load, i64, ['i64->ptr', e], 8]], xa_air_rt_w2p_append(xa_air_rt_w2p_lc_binds(wb, tb, lb), xa_air_rt_w2p_sym_hash_tail()))
        ));
            false -> [[la, i64, [load, i64, ['i64->ptr', e], 0]] | al_cons([lb, i64, [load, i64, ['i64->ptr', e], 8]], xa_air_rt_w2p_sym_hash_tail())]
        end, Body)]
    ].

%% rt_w2p_sym_hash, the case-folding n >= 17-byte name hash (rt_w2p_intern_xlong_fold and the cold string->symbol path).
xa_air_rt_w2p_sym_hash_routine() ->
    [
        routine,
        "rt_w2p_sym_hash",
        [[buf, i64], [n, i64]],
        '->',
        [i64],
        [attrs, noguard],
        xa_air_rt_w2p_sym_hash_let(true, [[ret, h]])
    ].

%% rt_w2p_intern_xlong, the frameless n >= 17 lookup: zero-loop 3-qword fast path for 17..24B (q0, q[n-16], q[n-8]
%% loaded once and compared directly in registers), and general loop for n >= 25B; misses retry folded.
xa_air_rt_w2p_intern_xlong_routine() ->
    [
        routine,
        "rt_w2p_intern_xlong",
        [[buf, i64], [n, i64]],
        '->',
        [val],
        [attrs, noguard],
        ['if', ['u>', n, 1024], ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w2p_sb_sym_cap"]]],
        [
            'if',
            ['u<=', n, 24],
            [
                'let*',
                [
                    [bp, ptr, ['i64->ptr', buf]],
                    [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
                    [q0, i64, [load, i64, bp, 0]],
                    [e, ptr, ['ptr+', bp, ['-', n, 16]]],
                    [la, i64, [load, i64, e, 0]],
                    [lb, i64, [load, i64, e, 8]],
                    [acc0, i64, ['+', ['+', seed, n], 2135587861]],
                    [x0, i64, ['xor', q0, seed]],
                    [acc, i64, ['xor', ['*', acc0, x0], [umulh, acc0, x0]]],
                    [xa, i64, ['xor', la, seed]],
                    [yb, i64, ['xor', lb, acc]],
                    [hm, i64, ['xor', ['*', xa, yb], [umulh, xa, yb]]],
                    [h, i64, ['xor', hm, [shr, hm, 32]]],
                    [cur, i64, 0]
                ],
                [
                    impl,
                    [
                        'x86-64',
                        [
                            'set!',
                            cur,
                            [
                                loadx,
                                i64,
                                ['i64->ptr', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]],
                                ['and', h, 16383],
                                8,
                                0
                            ]
                        ]
                    ],
                    [
                        portable,
                        [
                            'set!',
                            cur,
                            [
                                'load-acq',
                                i64,
                                [
                                    'i64->ptr',
                                    ['+', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0], [shl, ['and', h, 16383], 3]]
                                ],
                                0
                            ]
                        ]
                    ]
                ],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'let',
                        [[nvp, ptr, ['i64->ptr', [load, i64, ['i64->ptr', cur], 8]]]],
                        [
                            'if',
                            [
                                'and',
                                ['==', [load, i64, nvp, 6], n],
                                ['==', [load, i64, nvp, 14], q0],
                                ['==', [load, i64, ['ptr+', nvp, n], -2], la],
                                ['==', [load, i64, ['ptr+', nvp, n], 6], lb]
                            ],
                            [ret, ['i64->val', ['+', cur, 3]]]
                        ]
                    ],
                    ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 24]]
                ],
                [tailcall, "rt_w2p_intern_xlong_fold", ['ptr->i64', bp], n]
            ],
            xa_air_rt_w2p_sym_hash_let(
                nil,
                [
                    [
                        'let',
                        [[bp, ptr, ['i64->ptr', buf]], [cur, i64, 0]],
                        [
                            impl,
                            [
                                'x86-64',
                                [
                                    'set!',
                                    cur,
                                    [
                                        loadx,
                                        i64,
                                        ['i64->ptr', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]],
                                        ['and', h, 16383],
                                        8,
                                        0
                                    ]
                                ]
                            ],
                            [
                                portable,
                                [
                                    'set!',
                                    cur,
                                    [
                                        'load-acq',
                                        i64,
                                        [
                                            'i64->ptr',
                                            ['+', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0], [shl, ['and', h, 16383], 3]]
                                        ],
                                        0
                                    ]
                                ]
                            ]
                        ],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                'if',
                                ['==', [load, i64, ['i64->ptr', cur], 16], h],
                                [
                                    'let',
                                    [[nvp, ptr, ['i64->ptr', [load, i64, ['i64->ptr', cur], 8]]]],
                                    [
                                        'if',
                                        ['==', [load, i64, nvp, 6], n],
                                        [
                                            'if',
                                            ['and', ['==', [load, i64, ['ptr+', nvp, n], -2], la], ['==', [load, i64, ['ptr+', nvp, n], 6], lb]],
                                            [
                                                'let',
                                                [[j, i64, 0], [jn, i64, [shr, ['-', n, 9], 3]]],
                                                [
                                                    while,
                                                    ['<', j, jn],
                                                    [
                                                        'if',
                                                        ['!=', [loadx, i64, bp, j, 8, 0], [loadx, i64, nvp, j, 8, 14]],
                                                        [tailcall, "rt_w2p_intern_xlong_fold", ['ptr->i64', bp], n]
                                                    ],
                                                    ['set!', j, ['+', j, 1]]
                                                ],
                                                [ret, ['i64->val', ['+', cur, 3]]]
                                            ],
                                            [tailcall, "rt_w2p_intern_xlong_fold", ['ptr->i64', bp], n]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 24]]
                        ],
                        [tailcall, "rt_w2p_intern_xlong_fold", ['ptr->i64', bp], n]
                    ]
                ]
            )
        ]
    ].

%% Case-folding n >= 17 lookup (rt_w2p_intern_xlong's retry): hashes via rt_w2p_sym_hash, then compares each
%% qword SWAR-lowercased so mixed-case long symbols hit directly without deferring to rt_w2p_intern_ci.
xa_air_rt_w2p_intern_xlong_fold_routine() ->
    [
        routine,
        "rt_w2p_intern_xlong_fold",
        [[buf, i64], [n, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [[h, i64, [call, "rt_w2p_sym_hash", buf, n]], [bp, ptr, ['i64->ptr', buf]], [cur, i64, 0]],
            [
                impl,
                [
                    'x86-64',
                    [
                        'set!',
                        cur,
                        [
                            loadx,
                            i64,
                            ['i64->ptr', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]],
                            ['and', h, 16383],
                            8,
                            0
                        ]
                    ]
                ],
                [
                    portable,
                    [
                        'set!',
                        cur,
                        [
                            'load-acq',
                            i64,
                            [
                                'i64->ptr',
                                ['+', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0], [shl, ['and', h, 16383], 3]]
                            ],
                            0
                        ]
                    ]
                ]
            ],
            [
                while,
                ['!=', cur, 0],
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', cur], 16], h],
                    [
                        'let',
                        [[nvp, ptr, ['i64->ptr', [load, i64, ['i64->ptr', cur], 8]]]],
                        [
                            'if',
                            ['==', [load, i64, nvp, 6], n],
                            [
                                'let',
                                [[j, i64, 0], [jn, i64, [shr, ['-', n, 1], 3]]],
                                [
                                    while,
                                    ['<', j, jn],
                                    [
                                        'let*',
                                        al_cons([w, i64, [loadx, i64, bp, j, 8, 0]], xa_air_rt_w2p_lc_binds(w, t1, lw)),
                                        [
                                            'if',
                                            ['!=', lw, [loadx, i64, nvp, j, 8, 14]],
                                            [tailcall, "rt_w2p_intern_ci", ['ptr->i64', bp], n, h]
                                        ]
                                    ],
                                    ['set!', j, ['+', j, 1]]
                                ],
                                [
                                    'let*',
                                    al_cons([wt, i64, [load, i64, ['ptr+', bp, n], -8]], xa_air_rt_w2p_lc_binds(wt, tt, lwt)),
                                    ['if', ['==', lwt, [load, i64, ['ptr+', nvp, n], 6]], [ret, ['i64->val', ['+', cur, 3]]]],
                                    [tailcall, "rt_w2p_intern_ci", ['ptr->i64', bp], n, h]
                                ]
                            ]
                        ]
                    ]
                ],
                ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 24]]
            ],
            [tailcall, "rt_intern_buf_miss", ['ptr->i64', bp], n, ['and', h, 16383], h]
        ]
    ].

%% Returns the symbol interning fast paths: rt_intern_buf_ptr, rt_w2p_intern_str_short, rt_intern_buf_long,
%% rt_w2p_intern_xlong with case-folding twins, rt_w2p_intern_empty, rt_intern_buf, string->symbol, and
%% the fused (sym (slice ...)) entry rt_str_range_to_sym with its slow path.
xa_air_rt_w2p_sym_routines() ->
    al_cons(xa_air_rt_w2p_sym_hash_routine(), xa_air_rt_w2p_append(
    [
        [
            routine,
            "rt_w2p_intern_ci",
            [[buf, i64], [n, i64], [h, i64]],
            '->',
            [val],
            [
                'let',
                [[found, val, [call, "rt_w2p_sym_find_bucket", ['and', h, 16383], buf, n, h, 1]]],
                ['if', ['!=', ['val->i64', found], 7], [ret, found]],
                [tailcall, "rt_intern_buf_miss", buf, n, ['and', h, 16383], h]
            ]
        ],
        xa_air_rt_w2p_intern_xlong_fold_routine()
    ],
    [[
        routine,
        "rt_w2p_intern_empty",
        [[buf, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[bp, ptr, ['i64->ptr', buf]], [lw, i64, 0]],
            xa_air_rt_w2p_sym_lookup_short(
                nil,
                lw,
                ['+', seed, 2135587861],
                ['==', [load, i64, nvp, 6], 0],
                xa_air_rt_w2p_cls_miss(true, 0, nil)
            )
        ]
    ] | [xa_air_rt_w2p_intern_xlong_routine() | [xa_air_rt_w2p_intern_long_routine(true) | [xa_air_rt_w2p_intern_long_routine(nil) | [xa_air_rt_w2p_intern_str_short_routine() | [xa_air_rt_w2p_intern_ptr_routine(true) | [xa_air_rt_w2p_intern_ptr_routine(nil) | al_cons(xa_air_rt_w2p_srsym_routine(), [
        [
            routine,
            "rt_w2p_sym_c1_miss",
            [[buf, i64], [n, i64], [key, i64], [off, i64]],
            '->',
            [val],
            [
                'let',
                [[res, val, [call, "rt_w2p_intern_str_short", buf, n]]],
                [
                    'if',
                    [
                        'and',
                        ['==', ['and', ['val->i64', res], 7], 3],
                        ['!=', ['tc-load', sandbox], 2],
                        ['!=', ['tc-load', 'non-main'], 1],
                        ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0], 0]
                    ],
                    [
                        'let*',
                        [
                            [tc, i64, ['tc-load', base]],
                            [ep, i64, ['+', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 1]],
                            [cur_ep, i64, [load, i64, ['i64->ptr', ['+', tc, 73712]], 0]]
                        ],
                        [
                            'if',
                            ['!=', cur_ep, ep],
                            [
                                progn,
                                ['if', ['!=', cur_ep, 0], [memset, ['i64->ptr', ['+', tc, 81920]], [trunc, i8, 0], 16384]],
                                [store, i64, ['i64->ptr', ['+', tc, 73712]], 0, ep]
                            ]
                        ],
                        [
                            'let',
                            [[ent, ptr, ['i64->ptr', ['+', ['+', tc, 81920], off]]]],
                            [store, i64, ent, 0, key],
                            [store, val, ent, 8, res]
                        ]
                    ]
                ],
                [ret, res]
            ]
        ],
        [
            routine,
            "rt_w2p_sym_c1_ptr_miss",
            [[buf, i64], [n, i64], [key, i64], [off, i64]],
            '->',
            [val],
            [
                'let',
                [[res, val, [call, "rt_w2p_intern_ptr_core", buf, n]]],
                [
                    'if',
                    [
                        'and',
                        ['==', ['and', ['val->i64', res], 7], 3],
                        ['!=', ['tc-load', sandbox], 2],
                        ['!=', ['tc-load', 'non-main'], 1],
                        ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0], 0]
                    ],
                    [
                        'let*',
                        [
                            [tc, i64, ['tc-load', base]],
                            [ep, i64, ['+', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 1]],
                            [cur_ep, i64, [load, i64, ['i64->ptr', ['+', tc, 73712]], 0]]
                        ],
                        [
                            'if',
                            ['!=', cur_ep, ep],
                            [
                                progn,
                                ['if', ['!=', cur_ep, 0], [memset, ['i64->ptr', ['+', tc, 81920]], [trunc, i8, 0], 16384]],
                                [store, i64, ['i64->ptr', ['+', tc, 73712]], 0, ep]
                            ]
                        ],
                        [
                            'let',
                            [[ent, ptr, ['i64->ptr', ['+', ['+', tc, 81920], off]]]],
                            [store, i64, ent, 0, key],
                            [store, val, ent, 8, res]
                        ]
                    ]
                ],
                [ret, res]
            ]
        ],
        [
            routine,
            "rt_w2p_sym_c2_miss",
            [[buf, i64], [n, i64], [q0, i64], [q1, i64], [off, i64]],
            '->',
            [val],
            [
                'let',
                [[res, val, [call, "rt_w2p_intern_long_core", buf, n]]],
                [
                    'if',
                    [
                        'and',
                        ['==', ['and', ['val->i64', res], 7], 3],
                        ['!=', ['tc-load', sandbox], 2],
                        ['!=', ['tc-load', 'non-main'], 1],
                        ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0], 0]
                    ],
                    [
                        'let*',
                        [
                            [tc, i64, ['tc-load', base]],
                            [ep, i64, ['+', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 1]],
                            [cur_ep, i64, [load, i64, ['i64->ptr', ['+', tc, 73720]], 0]]
                        ],
                        [
                            'if',
                            ['!=', cur_ep, ep],
                            [
                                progn,
                                ['if', ['!=', cur_ep, 0], [memset, ['i64->ptr', ['+', tc, 98304]], [trunc, i8, 0], 16384]],
                                [store, i64, ['i64->ptr', ['+', tc, 73720]], 0, ep]
                            ]
                        ],
                        [
                            'let',
                            [[ent, i64, ['+', ['+', tc, 98304], off]]],
                            [store, i64, ['i64->ptr', ent], 0, q0],
                            [store, i64, ['i64->ptr', ent], 8, q1],
                            [store, i64, ['i64->ptr', ent], 16, n],
                            [store, val, ['i64->ptr', ent], 24, res]
                        ]
                    ]
                ],
                [ret, res]
            ]
        ],
        [
            routine,
            "rt_intern_buf_long",
            [[buf, i64], [n, i64]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['u>', n, 16], [tailcall, "rt_w2p_intern_xlong", buf, n]],
            [
                'let*',
                [
                    [bp, ptr, ['i64->ptr', buf]],
                    [q0, i64, [load, i64, bp, 0]],
                    [q1, i64, [load, i64, ['ptr+', bp, n], -8]],
                    [
                        off,
                        i64,
                        ['and', [shr, ['*', ['xor', ['xor', q0, [shl, q1, 5]], n], -7046029254386353131], 50], 16352]
                    ],
                    [tc, i64, ['tc-load', base]],
                    [ep, i64, ['+', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 1]]
                ],
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', ['+', tc, 73720]], 0], ep],
                    [
                        'let',
                        [[ent, i64, ['+', ['+', tc, 98304], off]]],
                        [
                            'if',
                            [
                                'and',
                                ['==', [load, i64, ['i64->ptr', ent], 16], n],
                                ['==', [load, i64, ['i64->ptr', ent], 0], q0],
                                ['==', [load, i64, ['i64->ptr', ent], 8], q1]
                            ],
                            [ret, [load, val, ['i64->ptr', ent], 24]]
                        ]
                    ]
                ],
                [tailcall, "rt_w2p_sym_c2_miss", buf, n, q0, q1, off]
            ]
        ],
        [
            routine,
            "rt_intern_buf_ptr",
            [[buf, i64], [n, i64]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['u>=', n, 8], [tailcall, "rt_intern_buf_long", buf, n]],
            ['if', ['==', n, 0], [tailcall, "rt_w2p_intern_empty", buf]],
            [
                'let',
                [[bp, ptr, ['i64->ptr', buf]], [raw, i64, 0]],
                [
                    'if',
                    ['u<', n, 4],
                    [
                        'if',
                        ['==', n, 3],
                        ['set!', raw, ['or', [zext, i64, [load, i16, bp, 0]], [shl, [zext, i64, [load, i8, bp, 2]], 16]]],
                        [
                            'if',
                            ['==', n, 2],
                            ['set!', raw, [zext, i64, [load, i16, bp, 0]]],
                            ['set!', raw, [zext, i64, [load, i8, bp, 0]]]
                        ]
                    ],
                    [
                        'if',
                        ['==', n, 4],
                        ['set!', raw, [zext, i64, [load, i32, bp, 0]]],
                        [
                            'set!',
                            raw,
                            [
                                'or',
                                [zext, i64, [load, i32, bp, 0]],
                                [shl, [zext, i64, [load, i32, ['ptr+', bp, n], -4]], [shl, ['-', n, 4], 3]]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [key, i64, ['or', raw, [shl, n, 56]]],
                        [off, i64, ['and', [shr, ['*', key, -7046029254386353131], 50], 16368]],
                        [tc, i64, ['tc-load', base]],
                        [ep, i64, ['+', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 1]]
                    ],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', ['+', tc, 73712]], 0], ep],
                        [
                            'let',
                            [[ent, ptr, ['i64->ptr', ['+', ['+', tc, 81920], off]]]],
                            ['if', ['==', [load, i64, ent, 0], key], [ret, [load, val, ent, 8]]]
                        ]
                    ],
                    [tailcall, "rt_w2p_sym_c1_ptr_miss", buf, n, key, off]
                ]
            ]
        ],
        [
            routine,
            "rt_intern_buf",
            [[buf, i64], [n, i64]],
            '->',
            [val],
            [tailcall, "rt_intern_buf_ptr", buf, n]
        ],
        [
            routine,
            "rt_b_string_to_symbol",
            [[s, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', ws, 7], 2], [tailcall, "rt_w2p_s2sym_bad"]],
                [
                    'let',
                    [[slen, i64, [load, i64, ['i64->ptr', ws], 6]]],
                    ['if', ['u<', slen, 8], [tailcall, "rt_intern_buf_ptr", ['+', ws, 14], slen]],
                    [
                        'if',
                        [
                            'or',
                            ['u<=', slen, 512],
                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0],
                            ['>', ['tc-load', 'arena-depth'], 0]
                        ],
                        [tailcall, "rt_intern_buf_long", ['+', ws, 14], slen]
                    ],
                    [tailcall, "rt_w2p_s2sym_cold", s, slen]
                ]
            ]
        ],
        [routine, "rt_w2p_s2sym_bad", nil, '->', [val], ['call-void', "rt_err_not_str"], [ret, [nil]]],
        [
            routine,
            "rt_w2p_sb_sym_cap",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_sandbox_mem_err"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w2p_s2sym_cold",
            [[s, val], [slen, i64]],
            '->',
            [val],
            ['if', ['u>', slen, 1024], ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w2p_sb_sym_cap"]]],
            [
                'let*',
                [
                    [h, i64, [call, "rt_w2p_sym_hash", ['+', ['val->i64', s], 14], slen]],
                    [bkt, i64, ['and', h, 16383]],
                    [found, val, [call, "rt_w2p_sym_find_bucket", bkt, ['+', ['val->i64', s], 14], slen, h, 1]]
                ],
                ['if', ['!=', ['val->i64', found], 7], [ret, found]],
                [
                    'let*',
                    [
                        [nm, val, [call, "rt_b_string_downcase", s]],
                        [p, i64, [call, "rt_alloc", 32]],
                        [pp, ptr, ['i64->ptr', p]],
                        [slot_a, i64, ['+', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0], [shl, bkt, 3]]],
                        [head, i64, [load, i64, ['i64->ptr', slot_a], 0]]
                    ],
                    [store, i64, pp, 0, 8216],
                    [store, val, pp, 8, nm],
                    [store, i64, pp, 16, h],
                    [store, i64, pp, 24, head],
                    ['call-void', "rt_rem_slot", ['+', p, 8], ['val->i64', nm]],
                    ['store-rel', i64, ['i64->ptr', slot_a], 0, p],
                    ['tc-store', 'weak-sym-dirty', ['or', ['tc-load', 'weak-sym-dirty'], 1]],
                    [ret, ['i64->val', ['or', p, 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_srsym_slow",
            [[s, val], [i, val], [j, val]],
            '->',
            [val],
            [
                'let',
                [[wi, i64, ['val->i64', i]], [wj, i64, ['val->i64', j]]],
                [
                    'if',
                    ['or', ['!=', ['and', wi, 7], 0], ['!=', ['and', wj, 7], 0]],
                    [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [si, i64, [sar, wi, 3]],
                        [sj, i64, [sar, wj, 3]],
                        [ws, i64, ['val->i64', s]],
                        [ts, i64, ['and', ws, 7]],
                        [slen, i64, 0],
                        [is_slice, i64, 0]
                    ],
                    [
                        'if',
                        ['==', ts, 2],
                        ['set!', slen, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        [
                            'if',
                            ['and', ['==', ts, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', ws, 5]], 0], 248], 200]],
                            [progn, ['set!', slen, [load, i64, ['i64->ptr', ['-', ws, 5]], 24]], ['set!', is_slice, 1]],
                            [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                        ]
                    ],
                    [
                        'if',
                        ['or', ['<', si, 0], ['>', si, sj], ['>', sj, slen]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [[rlen, i64, ['-', sj, si]]],
                        [
                            'if',
                            ['<=', rlen, 512],
                            [
                                'let',
                                [[src, i64, 0]],
                                [
                                    'if',
                                    ['==', is_slice, 0],
                                    ['set!', src, ['+', ['+', ['-', ['val->i64', s], 2], 16], si]],
                                    [
                                        'let*',
                                        [
                                            [sp, ptr, ['i64->ptr', ['-', ['val->i64', s], 5]]],
                                            [bstr, val, [load, val, sp, 8]],
                                            [off, i64, [load, i64, sp, 16]]
                                        ],
                                        ['set!', src, ['+', ['+', ['-', ['val->i64', bstr], 2], ['+', 16, off]], si]]
                                    ]
                                ],
                                [tailcall, "rt_intern_buf_ptr", src, rlen]
                            ],
                            [
                                'let',
                                [[tmp, val, [call, "rt_str_range_to_str", s, i, j]]],
                                [tailcall, "rt_b_string_to_symbol", tmp]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ])]]]]]]]
)).

%% Returns Wave 2 Parallel work-stealing thread pool, task/future execution with catch barriers,
%% parallel combinators (pmap, pmap-vec, pfold, par-run), and future/force routines.
xa_air_rt_w2p_pool_routines() ->
    [
        [
            routine,
            "rt_w2p_in_jit_call_p",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[node, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 400]], 0]]],
                [
                    while,
                    ['!=', node, 0],
                    ['if', ['!=', [load, i64, ['i64->ptr', ['+', node, 33554352]], 0], 2], [ret, 1]],
                    ['set!', node, [load, i64, ['i64->ptr', ['+', node, 33554424]], 0]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2p_run_fresh_arena",
            [[th, val], [direct, i64]],
            '->',
            [val],
            [
                'let',
                [[d, i64, ['tc-load', 'arena-depth']]],
                [
                    'if',
                    ['==', d, 0],
                    [
                        ret,
                        [
                            'if',
                            ['!=', direct, 0],
                            [call, "rt_w2p_call_clo_barrier", th, 0, 0],
                            ['call-rt', "rt_b_xa_try", th]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [tc, i64, ['tc-load', base]],
                        [cd, i64, ['if', ['u>', d, 64], 64, d]],
                        [nb, i64, [shl, cd, 5]],
                        [sbuf, i64, ['ptr->i64', [alloca, 2048]]],
                        [abase, i64, ['tc-load', 'arena-base']],
                        [ep0, i64, ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']]]
                    ],
                    [memcpy, ['i64->ptr', sbuf], ['i64->ptr', ['+', tc, 63424]], nb],
                    ['tc-store', 'arena-depth', 0],
                    ['tc-store', 'arena-base', 0],
                    [
                        'let',
                        [
                            [
                                res,
                                val,
                                [
                                    'if',
                                    ['!=', direct, 0],
                                    [call, "rt_w2p_call_clo_barrier", th, 0, 0],
                                    ['call-rt', "rt_b_xa_try", th]
                                ]
                            ]
                        ],
                        [memcpy, ['i64->ptr', ['+', tc, 63424]], ['i64->ptr', sbuf], nb],
                        ['tc-store', 'arena-depth', cd],
                        [
                            'if',
                            ['!=', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], ep0],
                            [
                                'let',
                                [[ns, i64, ['tc-load', 'nursery-start']], [i, i64, 0]],
                                [
                                    while,
                                    ['<', i, cd],
                                    [store, i64, ['i64->ptr', ['+', ['+', tc, 63424], [shl, i, 5]]], 0, ns],
                                    ['set!', i, ['+', i, 1]]
                                ],
                                ['tc-store', 'arena-base', ns]
                            ],
                            ['tc-store', 'arena-base', abase]
                        ],
                        [
                            'let',
                            [[top, i64, ['+', ['+', tc, 63424], [shl, ['-', cd, 1], 5]]]],
                            [store, i64, ['i64->ptr', top], 16, ['or', [load, i64, ['i64->ptr', top], 16], 1]]
                        ],
                        [ret, res]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_try_fresh_arena",
            [[th, val]],
            '->',
            [val],
            [tailcall, "rt_w2p_run_fresh_arena", th, 0]
        ],
        [
            routine,
            "rt_w2p_task_fresh_arena",
            [[th, val]],
            '->',
            [val],
            ['if', ['==', ['tc-load', sandbox], 0], [tailcall, "rt_w2p_run_fresh_arena", th, 1]],
            [
                'let*',
                [
                    [res, val, [call, "rt_w2p_run_fresh_arena", th, 0]],
                    [rp, ptr, ['i64->ptr', ['-', ['val->i64', res], 5]]],
                    [tag, val, [load, val, rp, 16]],
                    [payload, val, [load, val, rp, 24]]
                ],
                ['if', ['!=', [call, "rt_w2p_is_ok_sym", tag], 0], [ret, payload]],
                ['call-void', "rt_fatal_str", payload],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_w2p_task_vec_entry",
            nil,
            '->',
            [val],
            [
                'let*',
                [
                    [self, val, ['clo-self']],
                    [sp, ptr, ['i64->ptr', ['-', ['val->i64', self], 4]]],
                    [fn, val, [load, val, sp, 40]],
                    [av, val, [load, val, sp, 48]]
                ],
                [ret, ['call-rt', "rt_call_clo_vec", fn, av]]
            ]
        ],
        [
            routine,
            "rt_w2p_task_fresh_p",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', ['tc-load', 'arena-depth'], 0], [ret, 0]],
            [
                'let',
                [[sb, i64, ['tc-load', sandbox]]],
                [ret, ['if', ['or', ['==', sb, 0], ['==', sb, 3]], 1, 0]]
            ]
        ],
        [
            routine,
            "rt_call_clo_task",
            [[clo, val], [argc, i64], [argv_i, i64]],
            '->',
            [val],
            [
                'if',
                ['and', ['==', argc, 0], ['!=', [call, "rt_w2p_task_fresh_p"], 0]],
                [tailcall, "rt_w2p_task_fresh_arena", clo]
            ],
            [tailcall, "rt_w2p_call_clo_barrier", clo, argc, argv_i]
        ],
        [
            routine,
            "rt_w2p_call_clo_barrier",
            [[clo, val], [argc, i64], [argv_i, i64]],
            '->',
            [val],
            [
                'let',
                [[saved_ct, i64, ['tc-load', 'catch-top']]],
                ['if', ['==', saved_ct, 0], [ret, ['call-rt', "rt_call_clo", clo, argc, argv_i]]],
                [
                    'let*',
                    [[tc, i64, ['tc-load', base]], [rec, i64, ['+', saved_ct, 32]]],
                    [
                        'if',
                        ['==', rec, ['+', tc, 63392]],
                        ['set!', rec, ['+', tc, 66624]],
                        ['if', ['u>=', rec, ['+', tc, 69632]], [progn, ['call-void', "rt_err_catch_depth"], [ret, [nil]]]]
                    ],
                    [
                        'let',
                        [[rp, ptr, ['i64->ptr', rec]]],
                        [store, i64, rp, 0, saved_ct],
                        [store, i64, rp, 8, ['fp-get']],
                        [store, i64, rp, 16, ['ptr->i64', [alloca, 8]]],
                        [store, i64, rp, 24, ['sym-addr', "rt_bad_ret"]],
                        ['tc-store', 'catch-top', rec],
                        [
                            'let',
                            [[res, val, ['call-rt', "rt_call_clo", clo, argc, argv_i]]],
                            ['tc-store', 'catch-top', saved_ct],
                            [ret, res]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_call_clo_task_vec",
            [[clo, val], [args_vec, val]],
            '->',
            [val],
            [
                'if',
                ['!=', [call, "rt_w2p_task_fresh_p"], 0],
                [
                    'let',
                    [[th, val, [call, "rt_alloc_clo", ['sym-addr', "rt_w2p_task_vec_entry"], 0, 2, [nil]]]],
                    [store, val, ['i64->ptr', ['-', ['val->i64', th], 4]], 40, clo],
                    [store, val, ['i64->ptr', ['-', ['val->i64', th], 4]], 48, args_vec],
                    [tailcall, "rt_w2p_task_fresh_arena", th]
                ]
            ],
            [
                'let',
                [[saved_ct, i64, ['tc-load', 'catch-top']]],
                ['if', ['==', saved_ct, 0], [ret, ['call-rt', "rt_call_clo_vec", clo, args_vec]]],
                [
                    'let*',
                    [[tc, i64, ['tc-load', base]], [rec, i64, ['+', saved_ct, 32]]],
                    [
                        'if',
                        ['==', rec, ['+', tc, 63392]],
                        ['set!', rec, ['+', tc, 66624]],
                        ['if', ['u>=', rec, ['+', tc, 69632]], [progn, ['call-void', "rt_err_catch_depth"], [ret, [nil]]]]
                    ],
                    [
                        'let',
                        [[rp, ptr, ['i64->ptr', rec]]],
                        [store, i64, rp, 0, saved_ct],
                        [store, i64, rp, 8, ['fp-get']],
                        [store, i64, rp, 16, ['ptr->i64', [alloca, 8]]],
                        [store, i64, rp, 24, ['sym-addr', "rt_bad_ret"]],
                        ['tc-store', 'catch-top', rec],
                        [
                            'let',
                            [[res, val, ['call-rt', "rt_call_clo_vec", clo, args_vec]]],
                            ['tc-store', 'catch-top', saved_ct],
                            [ret, res]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_apply1_entry",
            nil,
            '->',
            [val],
            [
                'let*',
                [
                    [self, val, ['clo-self']],
                    [sp, ptr, ['i64->ptr', ['-', ['val->i64', self], 4]]],
                    [fn, val, [load, val, sp, 40]],
                    [arg, val, [load, val, sp, 48]]
                ],
                [ret, ['call-clo', fn, arg]]
            ]
        ],
        [
            routine,
            "rt_w2p_actor_reclaim_heap",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['call-void', "rt_w2p_pool_reset_scratch"],
            ['tc-store', 'is-major', 0],
            [
                'if',
                ['==', [load, i64, ['i64->ptr', ['+', tc, 69632]], 0], 0],
                [
                    'let',
                    [
                        [os, i64, ['tc-load', 'old-start']],
                        [oe, i64, ['tc-load', 'old-end']],
                        [alt_s, i64, ['tc-load', 'old-alt-start']],
                        [alt_e, i64, ['tc-load', 'old-alt-end']],
                        [rb, i64, ['tc-load', 'remset-buf']],
                        [rc, i64, ['tc-load', 'remset-cap']],
                        [ns, i64, ['tc-load', 'nursery-start']],
                        [ne, i64, ['tc-load', 'nursery-end']]
                    ],
                    ['if', ['and', ['!=', os, 0], ['u>', oe, os]], ['sys-void', munmap, os, ['-', oe, os]]],
                    ['tc-store', 'old-start', 0],
                    ['tc-store', 'old-end', 0],
                    ['tc-store', 'old-bump', 0],
                    [
                        'if',
                        ['and', ['!=', alt_s, 0], ['!=', alt_s, os], ['!=', alt_s, ns], ['u>', alt_e, alt_s]],
                        ['sys-void', munmap, alt_s, ['-', alt_e, alt_s]]
                    ],
                    ['tc-store', 'old-alt-start', 0],
                    ['tc-store', 'old-alt-end', 0],
                    ['if', ['and', ['!=', rb, 0], ['>', rc, 0]], ['sys-void', munmap, rb, [shl, rc, 3]]],
                    ['tc-store', 'remset-buf', 0],
                    ['tc-store', 'remset-count', 0],
                    ['tc-store', 'remset-cap', 0],
                    [
                        'if',
                        ['and', ['!=', ns, 0], ['u>', ne, ns], ['u>', ['-', ne, ns], 65536]],
                        [
                            'let',
                            [[nend, i64, ['+', ns, 65536]]],
                            ['sys-void', munmap, nend, ['-', ne, nend]],
                            ['tc-store', 'nursery-end', nend],
                            ['tc-store', 'nursery-size', 65536],
                            ['hl-set', nend]
                        ]
                    ],
                    ['tc-store', 'semi-size', 65536]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_actor_catch",
            [[msg, val]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            [
                'let*',
                [
                    [tc, i64, ['tc-load', base]],
                    [act, i64, [load, i64, ['i64->ptr', ['+', tc, 264]], 0]],
                    [sv, i64, ['if', ['!=', act, 0], [load, i64, ['i64->ptr', act], 96], 0]],
                    [cur_msg, val, msg]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 63392]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 504]], 0, 0],
                [
                    'if',
                    ['==', sv, 0],
                    [
                        progn,
                        ['call-void', "rt_write_cstr", 2, [data, "rt_d_err_pfx"]],
                        ['call-void', "rt_write_cstr", 2, cur_msg],
                        ['call-void', "rt_write_cstr", 2, [data, "rt_d_nl"]],
                        ['sys-void', exit_group, 1],
                        [ret]
                    ]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 344]], 0, [load, i64, ['i64->ptr', sv], 0]],
                [store, i64, ['i64->ptr', ['+', tc, 352]], 0, [load, i64, ['i64->ptr', sv], 8]],
                [store, i64, ['i64->ptr', ['+', tc, 360]], 0, [load, i64, ['i64->ptr', sv], 16]],
                [store, i64, ['i64->ptr', ['+', tc, 376]], 0, [load, i64, ['i64->ptr', sv], 24]],
                [store, i64, ['i64->ptr', ['+', tc, 384]], 0, [load, i64, ['i64->ptr', sv], 32]],
                [store, i64, ['i64->ptr', ['+', tc, 392]], 0, [load, i64, ['i64->ptr', sv], 40]],
                [
                    while,
                    ['!=', [load, i64, ['i64->ptr', ['+', tc, 69632]], 0], 0],
                    ['call-void', "rt_sb_unlock_locks", cur_msg],
                    [
                        'let*',
                        [
                            [sb_ptr, i64, [load, i64, ['i64->ptr', ['+', tc, 69632]], 0]],
                            [is_n, i64, [load, i64, ['i64->ptr', sb_ptr], 2376]],
                            [in_sblim, i64, ['tc-load', 'sb-stack-limit']],
                            [out_sblim, i64, [load, i64, ['i64->ptr', sb_ptr], 216]],
                            [mw, i64, ['val->i64', cur_msg]],
                            [mobj, i64, ['and', mw, -8]],
                            [ns0, i64, ['tc-load', 'nursery-start']],
                            [ne0, i64, ['tc-load', 'nursery-end']],
                            [os0, i64, ['tc-load', 'old-start']],
                            [oe0, i64, ['tc-load', 'old-end']]
                        ],
                        [
                            'if',
                            ['and', ['!=', in_sblim, 0], ['!=', in_sblim, out_sblim]],
                            [progn, ['tc-store', 'sb-stack-limit', 0], ['sys-void', munmap, ['-', in_sblim, 131072], 16777216]]
                        ],
                        [
                            'if',
                            [
                                'or',
                                ['and', ['!=', ns0, 0], ['u>=', mobj, ns0], ['u<', mobj, ne0]],
                                ['and', ['!=', os0, 0], ['u>=', mobj, os0], ['u<', mobj, oe0]]
                            ],
                            ['set!', cur_msg, [data, "rt_d_msg_user"]]
                        ],
                        [
                            'if',
                            ['==', is_n, 0],
                            [
                                'let',
                                [[j0, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_job"]], 0]]],
                                [
                                    'if',
                                    ['!=', j0, 0],
                                    [
                                        'let',
                                        [
                                            [jn, i64, [load, i64, ['i64->ptr', j0], 8]],
                                            [nw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0]],
                                            [done_p, ptr, ['i64->ptr', ['sym-addr', "rt_pool_l0_done"]]]
                                        ],
                                        [xchg, i64, ['i64->ptr', j0], 16, jn],
                                        [
                                            while,
                                            ['==', 1, 1],
                                            [
                                                'let',
                                                [[d, i64, ['load-acq', i64, done_p, 0]]],
                                                ['if', ['u>=', d, nw], [break]],
                                                ['sys-void', futex, ['sym-addr', "rt_pool_l0_done"], 128, d, 0, 0, 0]
                                            ]
                                        ],
                                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_job"]], 0, 0],
                                        [
                                            'let',
                                            [
                                                [out_a, i64, [load, i64, ['i64->ptr', j0], 40]],
                                                [mbytes, i64, [load, i64, ['i64->ptr', j0], 48]],
                                                [k, i64, 0]
                                            ],
                                            [
                                                'if',
                                                ['!=', out_a, 0],
                                                [
                                                    while,
                                                    ['<', k, jn],
                                                    [
                                                        'let',
                                                        [[e, i64, [loadx, i64, ['i64->ptr', out_a], k, 8, 0]]],
                                                        [
                                                            'if',
                                                            ['or', ['==', ['and', e, 7], 1], ['==', ['and', e, 7], 3]],
                                                            ['call-void', "rt_w2p_msg_free", ['and', e, -8]]
                                                        ]
                                                    ],
                                                    ['set!', k, ['+', k, 1]]
                                                ]
                                            ],
                                            ['if', ['!=', mbytes, 0], ['sys-void', munmap, j0, mbytes]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[j1, i64, [xchg, i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_job"]], 0, 0]]],
                                ['if', ['!=', j1, 0], [xchg, i64, ['i64->ptr', j1], 16, [load, i64, ['i64->ptr', j1], 8]]],
                                [
                                    while,
                                    ['==', 1, 1],
                                    [
                                        'let',
                                        [[h, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_helpers"]], 0]]],
                                        ['if', ['==', h, 0], [break]],
                                        ['sys-void', futex, ['sym-addr', "rt_pool_l1_helpers"], 128, h, 0, 0, 0]
                                    ]
                                ],
                                [
                                    'if',
                                    ['!=', j1, 0],
                                    [
                                        'let',
                                        [
                                            [jn1, i64, [load, i64, ['i64->ptr', j1], 8]],
                                            [out_a, i64, [load, i64, ['i64->ptr', j1], 40]],
                                            [k, i64, 0]
                                        ],
                                        [
                                            'if',
                                            ['!=', out_a, 0],
                                            [
                                                while,
                                                ['<', k, jn1],
                                                [
                                                    'let',
                                                    [[e, i64, [loadx, i64, ['i64->ptr', out_a], k, 8, 0]]],
                                                    [
                                                        'if',
                                                        ['or', ['==', ['and', e, 7], 1], ['==', ['and', e, 7], 3]],
                                                        ['call-void', "rt_w2p_msg_free", ['and', e, -8]]
                                                    ]
                                                ],
                                                ['set!', k, ['+', k, 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['call-void', "rt_w2p_pool_exit_steal", sb_ptr]
                    ]
                ],
                ['call-void', "rt_sb_unlock_locks", cur_msg],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[node, i64, [load, i64, ['i64->ptr', ['+', tc, 400]], 0]]],
                        ['if', ['==', node, 0], [break]],
                        [store, i64, ['i64->ptr', ['+', tc, 400]], 0, [load, i64, ['i64->ptr', ['+', node, 33554424]], 0]],
                        ['sys-void', munmap, node, 33554432]
                    ]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 280]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 288]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 296]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 304]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 480]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 488]], 0, 0],
                [
                    'let',
                    [[sblim, i64, ['tc-load', 'sb-stack-limit']]],
                    [
                        'if',
                        ['!=', sblim, 0],
                        [progn, ['tc-store', 'sb-stack-limit', 0], ['sys-void', munmap, ['-', sblim, 131072], 16777216]]
                    ]
                ],
                ['call-void', "rt_w2p_actor_reclaim_heap", tc],
                ['call-void', "rt_sb_longjmp", [nil]],
                [ret]
            ]
        ],
        [
            routine,
            "rt_w2p_apply_list_entry",
            nil,
            '->',
            [val],
            [
                'let*',
                [
                    [tc0, i64, ['tc-load', base]],
                    [act, i64, [load, i64, ['i64->ptr', ['+', tc0, 264]], 0]],
                    [sv, ptr, [alloca, 48]]
                ],
                [store, i64, sv, 0, [load, i64, ['i64->ptr', ['+', tc0, 344]], 0]],
                [store, i64, sv, 8, [load, i64, ['i64->ptr', ['+', tc0, 352]], 0]],
                [store, i64, sv, 16, [load, i64, ['i64->ptr', ['+', tc0, 360]], 0]],
                [store, i64, sv, 24, [load, i64, ['i64->ptr', ['+', tc0, 376]], 0]],
                [store, i64, sv, 32, [load, i64, ['i64->ptr', ['+', tc0, 384]], 0]],
                [store, i64, sv, 40, [load, i64, ['i64->ptr', ['+', tc0, 392]], 0]],
                [store, i64, ['i64->ptr', act], 96, ['ptr->i64', sv]],
                [store, i64, ['i64->ptr', ['+', tc0, 63392]], 0, ['sym-addr', "rt_w2p_actor_catch"]],
                ['tc-store', sandbox, 0],
                [
                    'let*',
                    [[fn, val, [load, val, ['i64->ptr', act], 80]], [amsg, i64, [load, i64, ['i64->ptr', act], 88]]],
                    [store, val, ['i64->ptr', act], 80, [nil]],
                    [
                        'let',
                        [[args, val, [nil]]],
                        [
                            'if',
                            ['!=', amsg, 0],
                            [
                                'let-mv',
                                [[dec, val], [ok, i64]],
                                [call, "rt_wire_decode", amsg],
                                [store, i64, ['i64->ptr', act], 88, 0],
                                ['call-void', "rt_w2p_msg_free", amsg],
                                ['if', ['!=', ok, 0], ['set!', args, dec]]
                            ]
                        ],
                        [
                            'let',
                            [['_ign', val, ['call-rt', "rt_apply_list", fn, args]]],
                            [
                                'let*',
                                [[tc1, i64, ['tc-load', base]], [act1, i64, [load, i64, ['i64->ptr', ['+', tc1, 264]], 0]]],
                                [store, i64, ['i64->ptr', ['+', tc1, 63392]], 0, 0],
                                ['if', ['!=', act1, 0], [store, i64, ['i64->ptr', act1], 96, 0]],
                                ['call-void', "rt_w2p_actor_reclaim_heap", tc1]
                            ],
                            [ret, [nil]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_pmap_chunk_entry",
            nil,
            '->',
            [val],
            [
                'let*',
                [
                    [self, val, ['clo-self']],
                    [sp, ptr, ['i64->ptr', ['-', ['val->i64', self], 4]]],
                    [fn, val, [load, val, sp, 40]],
                    [v, val, [load, val, sp, 48]],
                    [lo, i64, [sar, ['val->i64', [load, val, sp, 56]], 3]],
                    [hi, i64, [sar, ['val->i64', [load, val, sp, 64]], 3]],
                    [cnt, i64, ['-', hi, lo]],
                    [out, val, [call, "rt_w2p_alloc_vec_nil", cnt]],
                    [i, i64, 0]
                ],
                [
                    while,
                    ['<', i, cnt],
                    [
                        'let*',
                        [
                            [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', v], 5]], ['+', lo, i], 8, 16]],
                            [res, val, ['call-clo', fn, el]],
                            [oobj, i64, ['-', ['val->i64', out], 5]],
                            [ns, i64, ['tc-load', 'nursery-start']],
                            [ne, i64, ['tc-load', 'nursery-end']]
                        ],
                        [
                            'if',
                            ['and', ['u>=', oobj, ns], ['u<', oobj, ne]],
                            [storex, val, ['i64->ptr', oobj], i, 8, 16, res],
                            ['call-void', "rt_rem_slot", ['+', oobj, ['+', 16, [shl, i, 3]]], ['val->i64', res]]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, out]
            ]
        ],
        [
            routine,
            "rt_w2p_coll_elem",
            [[coll, val], [idx, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [w, i64, ['val->i64', coll]],
                    [sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]],
                    [iv, val, ['fix-word', [shl, idx, 3]]]
                ],
                ['if', ['==', sub, 104], [ret, [loadx, val, ['i64->ptr', ['-', w, 5]], idx, 8, 16]]],
                ['if', ['==', sub, 136], [ret, [call, "rt_b_i64_vec_ref", coll, iv]]],
                ['if', ['==', sub, 56], [ret, [call, "rt_b_f64_vec_ref", coll, iv]]],
                ['if', ['==', sub, 88], [ret, [call, "rt_b_f32_vec_ref", coll, iv]]],
                ['if', ['==', sub, 184], [ret, [call, "rt_b_i32_vec_ref", coll, iv]]],
                [ret, [call, "rt_b_u8_vec_ref", coll, iv]]
            ]
        ],
        [
            routine,
            "rt_w2p_pfold_chunk_entry",
            nil,
            '->',
            [val],
            [
                'let*',
                [
                    [self, val, ['clo-self']],
                    [sp, ptr, ['i64->ptr', ['-', ['val->i64', self], 4]]],
                    [map_fn, val, [load, val, sp, 40]],
                    [comb, val, [load, val, sp, 48]],
                    [acc, val, [load, val, sp, 56]],
                    [xs, val, [load, val, sp, 64]],
                    [lo, i64, [sar, ['val->i64', [load, val, sp, 72]], 3]],
                    [hi, i64, [sar, ['val->i64', [load, val, sp, 80]], 3]],
                    [sub, i64, ['and', [load, i64, ['i64->ptr', ['-', ['val->i64', xs], 5]], 0], 248]],
                    [i, i64, lo]
                ],
                [
                    'if',
                    [
                        'and',
                        ['==', sub, 104],
                        ['==', [load, i64, ['i64->ptr', ['-', ['val->i64', comb], 4]], 8], ['sym-addr', "rt_b_add"]]
                    ],
                    [
                        progn,
                        [
                            while,
                            ['<', i, hi],
                            [
                                'let*',
                                [
                                    [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', xs], 5]], i, 8, 16]],
                                    [mv, val, ['call-clo', map_fn, el]],
                                    [aw, i64, ['val->i64', acc]],
                                    [mw, i64, ['val->i64', mv]]
                                ],
                                [
                                    'if',
                                    ['==', ['and', ['or', aw, mw], 7], 0],
                                    [
                                        'let-mv',
                                        [[sw, i64], [ov, b1]],
                                        ['add-ovf', aw, mw],
                                        ['if', ov, ['set!', acc, ['call-clo', comb, acc, mv]], ['set!', acc, ['i64->val', sw]]]
                                    ],
                                    ['set!', acc, ['call-clo', comb, acc, mv]]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [ret, acc]
                    ]
                ],
                [
                    'if',
                    ['==', sub, 104],
                    [
                        while,
                        ['<', i, hi],
                        [
                            'let*',
                            [
                                [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', xs], 5]], i, 8, 16]],
                                [mv, val, ['call-clo', map_fn, el]]
                            ],
                            ['set!', acc, ['call-clo', comb, acc, mv]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [
                        'if',
                        ['==', sub, 136],
                        [
                            while,
                            ['<', i, hi],
                            [
                                'let*',
                                [
                                    [raw, i64, [loadx, i64, ['i64->ptr', ['-', ['val->i64', xs], 5]], i, 8, 16]],
                                    [
                                        el,
                                        val,
                                        [
                                            'if',
                                            ['==', [sar, [shl, raw, 3], 3], raw],
                                            ['fix-word', [shl, raw, 3]],
                                            [call, "rt_i64_to_val", raw]
                                        ]
                                    ],
                                    [mv, val, ['call-clo', map_fn, el]]
                                ],
                                ['set!', acc, ['call-clo', comb, acc, mv]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [
                            'if',
                            ['==', sub, 248],
                            [
                                while,
                                ['<', i, hi],
                                [
                                    'let*',
                                    [
                                        [
                                            el,
                                            val,
                                            [
                                                'fix-word',
                                                [shl, [zext, i64, [load, i8, ['i64->ptr', ['+', ['-', ['val->i64', xs], 5], 16]], i]], 3]
                                            ]
                                        ],
                                        [mv, val, ['call-clo', map_fn, el]]
                                    ],
                                    ['set!', acc, ['call-clo', comb, acc, mv]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            [
                                'if',
                                ['==', sub, 184],
                                [
                                    while,
                                    ['<', i, hi],
                                    [
                                        'let*',
                                        [
                                            [
                                                el,
                                                val,
                                                [
                                                    'fix-word',
                                                    [shl, [sext, i64, [loadx, i32, ['i64->ptr', ['-', ['val->i64', xs], 5]], i, 4, 16]], 3]
                                                ]
                                            ],
                                            [mv, val, ['call-clo', map_fn, el]]
                                        ],
                                        ['set!', acc, ['call-clo', comb, acc, mv]]
                                    ],
                                    ['set!', i, ['+', i, 1]]
                                ],
                                [
                                    while,
                                    ['<', i, hi],
                                    [
                                        'let*',
                                        [[el, val, [call, "rt_w2p_coll_elem", xs, i]], [mv, val, ['call-clo', map_fn, el]]],
                                        ['set!', acc, ['call-clo', comb, acc, mv]]
                                    ],
                                    ['set!', i, ['+', i, 1]]
                                ]
                            ]
                        ]
                    ]
                ],
                [ret, acc]
            ]
        ],
        [
            routine,
            "rt_w2p_alloc_vec_nil",
            [[n, i64]],
            '->',
            [val],
            ['if', ['or', ['<', n, 0], ['>', n, 33554432]], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
            [
                'let*',
                [
                    [totb, i64, ['+', 16, ['*', n, 8]]],
                    [p, i64, [call, "rt_alloc", totb]],
                    [pp, ptr, ['i64->ptr', p]],
                    [i, i64, 0]
                ],
                [store, i64, pp, 0, ['or', [shl, totb, 8], 104]],
                [store, i64, pp, 8, n],
                [while, ['<', i, n], [storex, val, pp, i, 8, 16, [nil]], ['set!', i, ['+', i, 1]]],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ],
        [
            routine,
            "rt_w2p_count_allowed_cpus",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[fd, i64, [sys, openat, -100, ['val->i64', [data, "rt_d_w2p_thread_status"]], 0, 0]]],
                ['if', ['<', fd, 0], [ret, 0]],
                [
                    'let*',
                    [[buf, ptr, [alloca, 4096]], [nr, i64, [sys, read, fd, ['ptr->i64', buf], 4096]], [i, i64, 0]],
                    ['sys-void', close, fd],
                    [
                        while,
                        ['<=', ['+', i, 13], nr],
                        [
                            'let',
                            [[p, ptr, ['ptr+', buf, i]]],
                            [
                                'if',
                                [
                                    'and',
                                    ['==', [load, i64, p, 0], 7812726516167831619],
                                    ['==', [zext, i64, [load, i32, p, 8]], 1684371311],
                                    ['==', [zext, i64, [load, i8, p, 12]], 58]
                                ],
                                [
                                    'let',
                                    [[cnt, i64, 0]],
                                    ['set!', i, ['+', i, 13]],
                                    [
                                        while,
                                        ['<', i, nr],
                                        [
                                            'let*',
                                            [[c, i64, [zext, i64, [load, i8, buf, i]]], [lc, i64, ['or', c, 32]]],
                                            ['if', ['==', c, 10], [ret, cnt]],
                                            [
                                                'if',
                                                ['and', ['>=', c, 48], ['<=', c, 57]],
                                                ['set!', cnt, ['+', cnt, [popcnt, ['-', c, 48]]]],
                                                [
                                                    'if',
                                                    ['and', ['>=', lc, 97], ['<=', lc, 102]],
                                                    ['set!', cnt, ['+', cnt, [popcnt, ['-', lc, 87]]]],
                                                    ['if', ['and', ['!=', c, 44], ['!=', c, 9], ['!=', c, 32]], [ret, 0]]
                                                ]
                                            ],
                                            ['set!', i, ['+', i, 1]]
                                        ]
                                    ],
                                    [ret, 0]
                                ]
                            ]
                        ],
                        [
                            while,
                            ['and', ['<', i, nr], ['!=', [zext, i64, [load, i8, buf, i]], 10]],
                            ['set!', i, ['+', i, 1]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_count_online_cpus",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[fd, i64, [sys, openat, -100, ['val->i64', [data, "rt_d_w2p_cpu_online"]], 0, 0]]],
                ['if', ['<', fd, 0], [ret, 4]],
                [
                    'let*',
                    [[buf, ptr, [alloca, 128]], [nr, i64, [sys, read, fd, ['ptr->i64', buf], 127]]],
                    ['sys-void', close, fd],
                    ['if', ['<=', nr, 0], [ret, 4]],
                    [
                        'let',
                        [[cnt, i64, 0], [i, i64, 0]],
                        [
                            while,
                            ['<', i, nr],
                            [
                                'let',
                                [[c, i64, [zext, i64, [load, i8, buf, i]]]],
                                [
                                    'if',
                                    ['and', ['>=', c, 48], ['<=', c, 57]],
                                    [
                                        'let',
                                        [[a, i64, 0]],
                                        [
                                            while,
                                            [
                                                'and',
                                                ['<', i, nr],
                                                ['>=', [zext, i64, [load, i8, buf, i]], 48],
                                                ['<=', [zext, i64, [load, i8, buf, i]], 57]
                                            ],
                                            ['set!', a, ['+', ['*', a, 10], ['-', [zext, i64, [load, i8, buf, i]], 48]]],
                                            ['set!', i, ['+', i, 1]]
                                        ],
                                        [
                                            'if',
                                            ['and', ['<', i, nr], ['==', [zext, i64, [load, i8, buf, i]], 45]],
                                            [
                                                'let',
                                                [[b, i64, 0]],
                                                ['set!', i, ['+', i, 1]],
                                                [
                                                    while,
                                                    [
                                                        'and',
                                                        ['<', i, nr],
                                                        ['>=', [zext, i64, [load, i8, buf, i]], 48],
                                                        ['<=', [zext, i64, [load, i8, buf, i]], 57]
                                                    ],
                                                    ['set!', b, ['+', ['*', b, 10], ['-', [zext, i64, [load, i8, buf, i]], 48]]],
                                                    ['set!', i, ['+', i, 1]]
                                                ],
                                                ['if', ['>=', b, a], ['set!', cnt, ['+', cnt, ['+', ['-', b, a], 1]]]]
                                            ],
                                            ['set!', cnt, ['+', cnt, 1]]
                                        ]
                                    ],
                                    ['set!', i, ['+', i, 1]]
                                ]
                            ]
                        ],
                        [ret, ['if', ['>', cnt, 0], cnt, 4]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_worker_count",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[ncpu, i64, [call, "rt_w2p_count_allowed_cpus"]]],
                ['if', ['<=', ncpu, 0], ['set!', ncpu, [call, "rt_w2p_count_online_cpus"]]],
                [ret, [call, "rt_w2p_pool_cap_of", ncpu]]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_nursery_sz",
            nil,
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let*',
                [[semi, i64, [call, "rt_w2p_semi_sz"]], [wsz, i64, ['if', ['u>', semi, 16777216], 16777216, semi]]],
                ['if', ['u<', semi, 16777216], [ret, wsz, 34]],
                [
                    'if',
                    [
                        'and',
                        ['==', [load, i64, ['i64->ptr', ['sym-addr', "rt_opt_sbworker"]], 0], 0],
                        ['!=', [call, "rt_w1s_rlim_inf", 9], 0],
                        ['!=', [call, "rt_w1s_rlim_inf", 2], 0]
                    ],
                    [ret, wsz, 16418]
                ],
                [ret, wsz, 34]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_alloc_scratch",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[sc, i64, [call, "rt_perm_alloc", 2672]]],
                ['if', ['==', sc, 0], [ret, 0]],
                [
                    'let-mv',
                    [[ssz0, i64], [mfl0, i64]],
                    [call, "rt_w2p_pool_nursery_sz"],
                    [
                        'let*',
                        [[ssz, i64, ssz0], [mfl, i64, mfl0], [ns, i64, [sys, mmap, 0, ssz, 3, mfl, -1, 0]]],
                        [
                            'if',
                            ['and', ['or', ['<=', ns, 0], ['u>', ns, -4096]], ['!=', mfl, 34]],
                            [progn, ['set!', ssz, 16777216], ['set!', mfl, 34], ['set!', ns, [sys, mmap, 0, ssz, 3, 34, -1, 0]]]
                        ],
                        ['if', ['or', ['<=', ns, 0], ['u>', ns, -4096]], [ret, 0]],
                        ['if', ['==', mfl, 16418], ['call-void', "rt_w1s_thp_hint", ns, ssz, 0]],
                        [
                            'let',
                            [[os, i64, 0], [oe, i64, 0]],
                            [
                                'if',
                                ['==', mfl, 16418],
                                [
                                    'let*',
                                    [[osz, i64, [shl, ssz, 1]], [om, i64, [sys, mmap, 0, osz, 3, 16418, -1, 0]]],
                                    [
                                        'if',
                                        ['and', ['>', om, 0], ['u<=', om, -4096]],
                                        [progn, ['set!', os, om], ['set!', oe, ['+', om, osz]]]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[sp, ptr, ['i64->ptr', sc]]],
                                [store, i64, sp, 0, ns],
                                [store, i64, sp, 8, ['+', ns, ssz]],
                                [store, i64, sp, 16, ssz],
                                [store, i64, sp, 24, os],
                                [store, i64, sp, 32, oe],
                                [store, i64, sp, 40, os],
                                [store, i64, sp, 48, 0],
                                [store, i64, sp, 56, 0],
                                [store, i64, sp, 64, ssz],
                                [store, i64, sp, 72, ['+', sc, 80]],
                                [store, i64, ['i64->ptr', ['+', sc, 2128]], 0, 0],
                                [store, i64, ['i64->ptr', ['+', sc, 2136]], 0, 0],
                                [store, i64, ['i64->ptr', ['+', sc, 2144]], 0, 0],
                                [store, i64, ['i64->ptr', ['+', sc, 2152]], 0, 0],
                                [ret, sc]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_reset_scratch",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [sc, ptr, ['i64->ptr', ['+', tc, 69648]]]],
                [
                    'if',
                    ['!=', [load, i64, sc, 0], 0],
                    ['call-void', "rt_w2p_sbin_release_all", 0],
                    [progn, [store, i64, sc, 56, 0], [store, i64, sc, 64, 0]]
                ],
                [
                    'if',
                    ['!=', [load, i64, sc, 72], 0],
                    [
                        progn,
                        ['call-void', "rt_w1s_fut_weak_release_all", tc, 0],
                        ['call-void', "rt_w2p_fut_drain_dead", tc]
                    ]
                ],
                [store, i64, sc, 104, 0],
                [store, i64, sc, 112, 0],
                [store, i64, sc, 120, 0],
                [store, i64, sc, 128, 0],
                [store, i64, sc, 136, 0],
                [store, i64, sc, 144, 0]
            ],
            [
                'let',
                [
                    [ns, i64, ['tc-load', 'nursery-start']],
                    [ne, i64, ['tc-load', 'nursery-end']],
                    [os, i64, ['tc-load', 'old-start']]
                ],
                ['hp-set', ns],
                ['hl-set', ne],
                ['tc-store', 'old-bump', os],
                ['tc-store', 'remset-count', 0],
                ['tc-store', 'arena-depth', 0],
                ['tc-store', 'arena-base', 0],
                ['tc-store', 'mv-count', 0],
                ['tc-store', 'mv-marker', 0],
                ['tc-store', 'catch-top', 0],
                ['tc-store', 'mv-roots', 0, [nil]],
                ['tc-store', 'mv-roots', 1, [nil]],
                ['tc-store', 'mv-roots', 2, [nil]],
                ['tc-store', 'mv-roots', 3, [nil]],
                ['tc-store', 'root-stash', [nil]]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_enter_steal",
            [[save_buf, i64], [is_nest, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[sc, i64, 0], [tc, i64, ['tc-load', base]]],
                [
                    'if',
                    ['==', is_nest, 0],
                    [
                        'let',
                        [[sc0, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0]]],
                        ['set!', sc, sc0],
                        [
                            'if',
                            ['==', sc, 0],
                            [
                                progn,
                                ['set!', sc, [call, "rt_w2p_pool_alloc_scratch"]],
                                ['if', ['==', sc, 0], ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]]],
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0, sc]
                            ]
                        ]
                    ],
                    [
                        progn,
                        ['set!', sc, [load, i64, ['i64->ptr', ['+', tc, 69640]], 0]],
                        [
                            'if',
                            ['==', sc, 0],
                            [
                                progn,
                                ['set!', sc, [call, "rt_w2p_pool_alloc_scratch"]],
                                ['if', ['==', sc, 0], ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]]],
                                [store, i64, ['i64->ptr', ['+', tc, 69640]], 0, sc]
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [[sb, ptr, ['i64->ptr', save_buf]]],
                    [store, i64, sb, 0, ['hp-get']],
                    [store, i64, sb, 8, ['hl-get']],
                    [store, i64, sb, 16, ['tc-load', 'nursery-start']],
                    [store, i64, sb, 24, ['tc-load', 'nursery-end']],
                    [store, i64, sb, 32, ['tc-load', 'nursery-size']],
                    [store, i64, sb, 40, ['tc-load', 'old-start']],
                    [store, i64, sb, 48, ['tc-load', 'old-end']],
                    [store, i64, sb, 56, ['tc-load', 'old-bump']],
                    [store, i64, sb, 64, ['tc-load', 'old-alt-start']],
                    [store, i64, sb, 72, ['tc-load', 'old-alt-end']],
                    [store, i64, sb, 80, ['tc-load', 'semi-size']],
                    [store, i64, sb, 88, ['tc-load', 'remset-buf']],
                    [store, i64, sb, 96, ['tc-load', 'remset-count']],
                    [store, i64, sb, 104, ['tc-load', 'remset-cap']],
                    [store, i64, sb, 112, ['tc-load', 'arena-base']],
                    [store, i64, sb, 120, ['tc-load', 'arena-depth']],
                    [store, i64, sb, 128, ['tc-load', 'non-main']],
                    [store, val, sb, 136, ['tc-load', 'mv-roots', 0]],
                    [store, val, sb, 144, ['tc-load', 'mv-roots', 1]],
                    [store, val, sb, 152, ['tc-load', 'mv-roots', 2]],
                    [store, val, sb, 160, ['tc-load', 'mv-roots', 3]],
                    [store, val, sb, 168, ['tc-load', 'root-stash']],
                    [store, i64, sb, 176, ['tc-load', 'catch-top']],
                    [store, i64, sb, 184, ['tc-load', 'mv-count']],
                    [store, i64, sb, 192, ['tc-load', 'mv-marker']],
                    [store, i64, sb, 200, sc],
                    [store, i64, sb, 208, ['tc-load', sandbox]],
                    [store, i64, sb, 216, ['tc-load', 'sb-stack-limit']],
                    [store, i64, sb, 224, [load, i64, ['i64->ptr', ['+', tc, 69632]], 0]],
                    [store, i64, sb, 232, [load, i64, ['i64->ptr', ['+', tc, 432]], 0]],
                    [store, i64, sb, 240, [load, i64, ['i64->ptr', ['+', tc, 69648]], 0]],
                    [store, i64, sb, 248, [load, i64, ['i64->ptr', ['+', tc, 69696]], 0]],
                    [store, i64, sb, 2304, [load, i64, ['i64->ptr', ['+', tc, 69704]], 0]],
                    [store, i64, sb, 2312, [load, i64, ['i64->ptr', ['+', tc, 69712]], 0]],
                    [store, i64, sb, 2320, [load, i64, ['i64->ptr', ['+', tc, 69720]], 0]],
                    [store, i64, sb, 2328, [load, i64, ['i64->ptr', ['+', tc, 69752]], 0]],
                    [store, i64, sb, 2336, [load, i64, ['i64->ptr', ['+', tc, 69760]], 0]],
                    [store, i64, sb, 2344, [load, i64, ['i64->ptr', ['+', tc, 69768]], 0]],
                    [store, i64, sb, 2352, [load, i64, ['i64->ptr', ['+', tc, 69776]], 0]],
                    [store, i64, sb, 2360, [load, i64, ['i64->ptr', ['+', tc, 69784]], 0]],
                    [store, i64, sb, 2368, [load, i64, ['i64->ptr', ['+', tc, 69792]], 0]],
                    [store, i64, sb, 2376, is_nest],
                    [
                        'let',
                        [[ad, i64, ['tc-load', 'arena-depth']]],
                        [
                            'if',
                            ['>', ad, 0],
                            [
                                'let',
                                [[cad, i64, ['if', ['>', ad, 64], 64, ad]]],
                                [memcpy, ['i64->ptr', ['+', save_buf, 256]], ['i64->ptr', ['+', tc, 63424]], [shl, cad, 5]]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[scp, ptr, ['i64->ptr', sc]]],
                        ['hp-set', [load, i64, scp, 0]],
                        ['hl-set', [load, i64, scp, 8]],
                        ['tc-store', 'nursery-start', [load, i64, scp, 0]],
                        ['tc-store', 'nursery-end', [load, i64, scp, 8]],
                        ['tc-store', 'nursery-size', [load, i64, scp, 16]],
                        ['tc-store', 'old-start', [load, i64, scp, 24]],
                        ['tc-store', 'old-end', [load, i64, scp, 32]],
                        ['tc-store', 'old-bump', [load, i64, scp, 40]],
                        ['tc-store', 'old-alt-start', 0],
                        ['tc-store', 'old-alt-end', 0],
                        ['tc-store', 'remset-buf', [load, i64, scp, 48]],
                        ['tc-store', 'remset-count', 0],
                        ['tc-store', 'remset-cap', [load, i64, scp, 56]],
                        ['tc-store', 'semi-size', [load, i64, scp, 64]],
                        ['tc-store', 'arena-base', 0],
                        ['tc-store', 'arena-depth', 0],
                        ['tc-store', 'non-main', 2],
                        ['tc-store', sandbox, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 69632]], 0, save_buf],
                        [store, i64, ['i64->ptr', ['+', tc, 432]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 69648]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 69696]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 69704]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 69712]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 69720]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 69752]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 69760]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 69768]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 69776]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 69784]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 69792]], 0, 0],
                        ['tc-store', 'catch-top', 0],
                        ['tc-store', 'mv-count', 0],
                        ['tc-store', 'mv-marker', 0],
                        ['tc-store', 'mv-roots', 0, [nil]],
                        ['tc-store', 'mv-roots', 1, [nil]],
                        ['tc-store', 'mv-roots', 2, [nil]],
                        ['tc-store', 'mv-roots', 3, [nil]],
                        ['tc-store', 'root-stash', [nil]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_exit_steal",
            [[save_buf, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [sb, ptr, ['i64->ptr', save_buf]],
                    [sc, i64, [load, i64, sb, 200]],
                    [scp, ptr, ['i64->ptr', sc]],
                    [tc, i64, ['tc-load', base]]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['+', tc, 69648]], 0], 0],
                    ['call-void', "rt_w2p_sbin_release_all", 1],
                    [
                        progn,
                        [store, i64, ['i64->ptr', ['+', tc, 69704]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 69712]], 0, 0]
                    ]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['+', tc, 69720]], 0], 0],
                    [
                        progn,
                        ['call-void', "rt_w1s_fut_weak_release_all", tc, 0],
                        ['call-void', "rt_w2p_fut_drain_dead", tc],
                        ['call-void', "rt_w1s_fut_weak_unmap_tab", tc]
                    ]
                ],
                [store, i64, scp, 0, ['tc-load', 'nursery-start']],
                [store, i64, scp, 8, ['tc-load', 'nursery-end']],
                [store, i64, scp, 16, ['tc-load', 'nursery-size']],
                [store, i64, scp, 24, ['tc-load', 'old-start']],
                [store, i64, scp, 32, ['tc-load', 'old-end']],
                [store, i64, scp, 40, ['tc-load', 'old-start']],
                [store, i64, scp, 48, ['tc-load', 'remset-buf']],
                [store, i64, scp, 56, ['tc-load', 'remset-cap']],
                [store, i64, scp, 64, ['tc-load', 'semi-size']],
                [
                    'let',
                    [[sa, i64, ['tc-load', 'old-alt-start']], [se, i64, ['tc-load', 'old-alt-end']]],
                    [
                        'if',
                        [
                            'and',
                            ['!=', sa, 0],
                            ['u>', se, sa],
                            ['!=', sa, ['tc-load', 'nursery-start']],
                            ['!=', sa, ['tc-load', 'old-start']]
                        ],
                        ['sys-void', munmap, sa, ['-', se, sa]]
                    ]
                ],
                ['hp-set', [load, i64, sb, 0]],
                ['hl-set', [load, i64, sb, 8]],
                ['tc-store', 'nursery-start', [load, i64, sb, 16]],
                ['tc-store', 'nursery-end', [load, i64, sb, 24]],
                ['tc-store', 'nursery-size', [load, i64, sb, 32]],
                ['tc-store', 'old-start', [load, i64, sb, 40]],
                ['tc-store', 'old-end', [load, i64, sb, 48]],
                ['tc-store', 'old-bump', [load, i64, sb, 56]],
                ['tc-store', 'old-alt-start', [load, i64, sb, 64]],
                ['tc-store', 'old-alt-end', [load, i64, sb, 72]],
                ['tc-store', 'semi-size', [load, i64, sb, 80]],
                ['tc-store', 'remset-buf', [load, i64, sb, 88]],
                ['tc-store', 'remset-count', [load, i64, sb, 96]],
                ['tc-store', 'remset-cap', [load, i64, sb, 104]],
                ['tc-store', 'arena-base', [load, i64, sb, 112]],
                [
                    'let',
                    [[ad, i64, [load, i64, sb, 120]]],
                    ['tc-store', 'arena-depth', ad],
                    [
                        'if',
                        ['>', ad, 0],
                        [
                            'let',
                            [[cad, i64, ['if', ['>', ad, 64], 64, ad]]],
                            [memcpy, ['i64->ptr', ['+', tc, 63424]], ['i64->ptr', ['+', save_buf, 256]], [shl, cad, 5]]
                        ]
                    ]
                ],
                ['tc-store', 'non-main', [load, i64, sb, 128]],
                ['tc-store', 'mv-roots', 0, [load, val, sb, 136]],
                ['tc-store', 'mv-roots', 1, [load, val, sb, 144]],
                ['tc-store', 'mv-roots', 2, [load, val, sb, 152]],
                ['tc-store', 'mv-roots', 3, [load, val, sb, 160]],
                ['tc-store', 'root-stash', [load, val, sb, 168]],
                ['tc-store', 'catch-top', [load, i64, sb, 176]],
                ['tc-store', 'mv-count', [load, i64, sb, 184]],
                ['tc-store', 'mv-marker', [load, i64, sb, 192]],
                ['tc-store', sandbox, [load, i64, sb, 208]],
                ['tc-store', 'sb-stack-limit', [load, i64, sb, 216]],
                [store, i64, ['i64->ptr', ['+', tc, 69632]], 0, [load, i64, sb, 224]],
                [store, i64, ['i64->ptr', ['+', tc, 432]], 0, [load, i64, sb, 232]],
                [store, i64, ['i64->ptr', ['+', tc, 69648]], 0, [load, i64, sb, 240]],
                [store, i64, ['i64->ptr', ['+', tc, 69696]], 0, [load, i64, sb, 248]],
                [store, i64, ['i64->ptr', ['+', tc, 69704]], 0, [load, i64, sb, 2304]],
                [store, i64, ['i64->ptr', ['+', tc, 69712]], 0, [load, i64, sb, 2312]],
                [store, i64, ['i64->ptr', ['+', tc, 69720]], 0, [load, i64, sb, 2320]],
                [store, i64, ['i64->ptr', ['+', tc, 69752]], 0, [load, i64, sb, 2328]],
                [store, i64, ['i64->ptr', ['+', tc, 69760]], 0, [load, i64, sb, 2336]],
                [store, i64, ['i64->ptr', ['+', tc, 69768]], 0, [load, i64, sb, 2344]],
                [store, i64, ['i64->ptr', ['+', tc, 69776]], 0, [load, i64, sb, 2352]],
                [store, i64, ['i64->ptr', ['+', tc, 69784]], 0, [load, i64, sb, 2360]],
                [store, i64, ['i64->ptr', ['+', tc, 69792]], 0, [load, i64, sb, 2368]]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_enc_out",
            [[v, val]],
            '->',
            [i64],
            [
                'let',
                [[w, i64, ['val->i64', v]]],
                ['if', ['or', ['==', ['and', w, 7], 0], ['==', w, 7]], [ret, w]],
                [
                    'let-mv',
                    [[m, i64], [st, i64]],
                    [call, "rt_w2p_xfer_pack", v],
                    ['if', ['==', m, 0], ['call-void', "rt_w2p_xfer_raise", st]],
                    [ret, ['or', m, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_dec_out",
            [[enc, i64], [keep, i64]],
            '->',
            [val],
            ['if', ['or', ['==', ['and', enc, 7], 0], ['==', enc, 7]], [ret, ['i64->val', enc]]],
            [
                'let*',
                [[msg, i64, ['and', enc, -8]], [v, val, [call, "rt_w2p_xfer_unpack", msg]]],
                ['if', ['==', keep, 0], ['call-void', "rt_w2p_msg_free", msg]],
                [ret, v]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_check_traps",
            [[out_arr, i64], [n, i64], [free_job, i64], [job, i64], [lock_addr, i64]],
            '->',
            nil,
            [
                'let',
                [[i, i64, 0], [found, i64, -1]],
                [
                    while,
                    ['<', i, n],
                    [
                        'let',
                        [[e, i64, ['load-acq', i64, ['i64->ptr', ['+', out_arr, [shl, i, 3]]], 0]]],
                        ['if', ['==', ['and', e, 7], 3], [progn, ['set!', found, i], [break]]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                ['if', ['<', found, 0], [ret]],
                [
                    'let',
                    [[err_enc, i64, [loadx, i64, ['i64->ptr', out_arr], found, 8, 0]], [j, i64, 0]],
                    [
                        while,
                        ['<', j, n],
                        [
                            'if',
                            ['!=', j, found],
                            [
                                'let',
                                [[e, i64, [loadx, i64, ['i64->ptr', out_arr], j, 8, 0]]],
                                [
                                    'if',
                                    ['or', ['==', ['and', e, 7], 1], ['==', ['and', e, 7], 3]],
                                    ['call-void', "rt_w2p_msg_free", ['and', e, -8]]
                                ]
                            ]
                        ],
                        ['set!', j, ['+', j, 1]]
                    ],
                    ['if', ['!=', free_job, 0], ['sys-void', munmap, job, [load, i64, ['i64->ptr', job], 48]]],
                    [
                        'if',
                        ['!=', lock_addr, 0],
                        [progn, ['call-void', "rt_w2p_tc_lock_clr", 12], ['call-void', "rt_spin_unlock", lock_addr]]
                    ],
                    [
                        'let',
                        [[one, i64, ['ptr->i64', [alloca, 8]]], [tcr, i64, ['tc-load', base]]],
                        [store, i64, ['i64->ptr', one], 0, err_enc],
                        [store, i64, ['i64->ptr', ['+', tcr, 69656]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tcr, 69664]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tcr, 69672]], 0, one],
                        [store, i64, ['i64->ptr', ['+', tcr, 69680]], 0, 1],
                        [store, i64, ['i64->ptr', ['+', tcr, 69688]], 0, 0]
                    ],
                    [
                        'let*',
                        [
                            [err_msg, val, [call, "rt_w2p_pool_dec_out", err_enc, 0]],
                            ['_clr', i64, [call, "rt_w2p_pool_rec_clear"]],
                            [
                                emsg,
                                val,
                                ['if', ['==', ['and', ['val->i64', err_msg], 7], 2], err_msg, [call, "rt_b_format_sexp", err_msg]]
                            ],
                            [av, ptr, [alloca, 8]]
                        ],
                        [store, val, av, 0, emsg],
                        ['call-void', "rt_b_error", 1, av]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_rec_clear",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tc, i64, ['tc-load', base]]],
                [store, i64, ['i64->ptr', ['+', tc, 69656]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 69664]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 69672]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 69680]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 69688]], 0, 0],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_prep_job",
            [[kind, i64], [n, i64], [lock_to_unlk, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[j, i64, 0], [in_a, i64, 0], [out_a, i64, 0], [mbytes, i64, 0]],
                [
                    'if',
                    ['<=', n, 126],
                    [
                        progn,
                        ['set!', j, ['sym-addr', "rt_pool_l0_inline_job"]],
                        ['set!', in_a, ['+', j, 64]],
                        ['set!', out_a, ['+', j, 1088]]
                    ],
                    [
                        progn,
                        [
                            'if',
                            ['u>', n, 1048576],
                            [
                                progn,
                                [
                                    'if',
                                    ['!=', lock_to_unlk, 0],
                                    [progn, ['call-void', "rt_w2p_tc_lock_clr", 4], ['call-void', "rt_spin_unlock", lock_to_unlk]]
                                ],
                                ['call-void', "rt_prim_oob"],
                                [ret, 0]
                            ]
                        ],
                        ['set!', mbytes, ['and', ['+', [shl, n, 4], 4159], -4096]],
                        ['set!', j, [sys, mmap, 0, mbytes, 3, 34, -1, 0]],
                        [
                            'if',
                            ['or', ['<=', j, 0], ['u>', j, -4096]],
                            [
                                progn,
                                [
                                    'if',
                                    ['!=', lock_to_unlk, 0],
                                    [progn, ['call-void', "rt_w2p_tc_lock_clr", 4], ['call-void', "rt_spin_unlock", lock_to_unlk]]
                                ],
                                ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                                [ret, 0]
                            ]
                        ],
                        ['set!', in_a, ['+', j, 64]],
                        ['set!', out_a, ['+', in_a, [shl, n, 3]]]
                    ]
                ],
                [
                    'let',
                    [[jp, ptr, ['i64->ptr', j]]],
                    [store, i64, jp, 0, kind],
                    [store, i64, jp, 8, n],
                    [store, i64, jp, 16, 0],
                    [store, i64, jp, 24, 0],
                    [store, i64, jp, 32, in_a],
                    [store, i64, jp, 40, out_a],
                    [store, i64, jp, 48, mbytes],
                    [store, val, jp, 56, [nil]],
                    [memset, ['i64->ptr', out_a], [trunc, i8, 0], [shl, n, 3]],
                    [ret, j]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_enc_entry",
            nil,
            '->',
            [val],
            [
                'let*',
                [
                    [self, val, ['clo-self']],
                    [sp, ptr, ['i64->ptr', ['-', ['val->i64', self], 4]]],
                    [payload, val, [load, val, sp, 40]],
                    [is_err, i64, [sar, ['val->i64', [load, val, sp, 48]], 3]],
                    [enc_box, val, [load, val, sp, 56]],
                    [enc, i64, 0]
                ],
                [
                    'if',
                    ['==', is_err, 0],
                    ['set!', enc, [call, "rt_w2p_pool_enc_out", payload]],
                    ['let-mv', [[e, i64], [eok, i64]], [call, "rt_w2p_pool_try_enc", payload, 1], ['set!', enc, e]]
                ],
                [store, i64, ['i64->ptr', ['-', ['val->i64', enc_box], 5]], 16, enc],
                [ret, [true]]
            ]
        ],
        [
            routine,
            "rt_w2p_is_ok_sym",
            [[x, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', x]]],
                ['if', ['!=', ['and', w, 7], 3], [ret, 0]],
                [
                    'let*',
                    [[sn, val, [load, val, ['i64->ptr', ['-', w, 3]], 8]], [sw, i64, ['val->i64', sn]]],
                    ['if', ['!=', ['and', sw, 7], 2], [ret, 0]],
                    [
                        'let',
                        [[sp, ptr, ['i64->ptr', ['-', sw, 2]]]],
                        ['if', ['!=', [load, i64, sp, 8], 2], [ret, 0]],
                        [ret, [select, ['==', [zext, i64, [load, i16, sp, 16]], 27503], 1, 0]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_try_enc_opt",
            [[payload, val], [is_err, i64], [allow_small, i64]],
            '->',
            [i64, i64],
            [
                'if',
                ['==', is_err, 0],
                [
                    'let',
                    [[pw, i64, ['val->i64', payload]]],
                    ['if', ['or', ['==', ['and', pw, 7], 0], ['==', pw, 7]], [ret, pw, 1]]
                ]
            ],
            [
                'let-mv',
                [[msg, i64], [st, i64]],
                [call, "rt_w2p_xfer_pack_opt", payload, allow_small],
                ['if', ['!=', msg, 0], [ret, ['or', msg, ['if', ['==', is_err, 0], 1, 3]], 1]],
                ['if', ['==', st, 2], [ret, 3, 0]],
                [
                    'let',
                    [[why, val, [call, "rt_w2p_xfer_fail_msg", st]]],
                    [
                        'let-mv',
                        [[fmsg, i64], [fst, i64]],
                        [call, "rt_w2p_xfer_pack_opt", why, allow_small],
                        [ret, ['or', fmsg, 3], 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_try_enc",
            [[payload, val], [is_err, i64]],
            '->',
            [i64, i64],
            [tailcall, "rt_w2p_pool_try_enc_opt", payload, is_err, 0]
        ],
        [
            routine,
            "rt_pool_exec_task",
            [[job, i64], [idx, i64]],
            '->',
            nil,
            [
                'let*',
                [
                    [jp, ptr, ['i64->ptr', job]],
                    [kind, i64, [load, i64, jp, 0]],
                    [in_a, i64, [load, i64, jp, 32]],
                    [wclo, val, [nil]]
                ],
                [
                    'if',
                    ['==', kind, 0],
                    [
                        'let',
                        [[fn, val, [load, val, jp, 56]], [el, val, [loadx, val, ['i64->ptr', in_a], idx, 8, 0]]],
                        ['set!', wclo, [call, "rt_alloc_clo", ['sym-addr', "rt_w2p_apply1_entry"], 0, 2, [nil]]],
                        [store, val, ['i64->ptr', ['-', ['val->i64', wclo], 4]], 40, fn],
                        [store, val, ['i64->ptr', ['-', ['val->i64', wclo], 4]], 48, el]
                    ],
                    [
                        'if',
                        ['==', kind, 1],
                        ['set!', wclo, [loadx, val, ['i64->ptr', in_a], idx, 8, 0]],
                        [
                            'if',
                            ['==', kind, 3],
                            [
                                'let*',
                                [
                                    [bounds, i64, [loadx, i64, ['i64->ptr', in_a], idx, 8, 0]],
                                    [lo, i64, [shr, bounds, 32]],
                                    [hi, i64, ['and', bounds, 4294967295]],
                                    [fn, val, [load, val, jp, 56]],
                                    [vv, val, [load, val, jp, 24]]
                                ],
                                ['set!', wclo, [call, "rt_alloc_clo", ['sym-addr', "rt_w2p_pmap_chunk_entry"], 0, 4, [nil]]],
                                [store, val, ['i64->ptr', ['-', ['val->i64', wclo], 4]], 40, fn],
                                [store, val, ['i64->ptr', ['-', ['val->i64', wclo], 4]], 48, vv],
                                [store, val, ['i64->ptr', ['-', ['val->i64', wclo], 4]], 56, ['fix-word', [shl, lo, 3]]],
                                [store, val, ['i64->ptr', ['-', ['val->i64', wclo], 4]], 64, ['fix-word', [shl, hi, 3]]]
                            ],
                            [
                                'let*',
                                [
                                    [bounds, i64, [loadx, i64, ['i64->ptr', in_a], idx, 8, 0]],
                                    [lo, i64, [shr, bounds, 32]],
                                    [hi, i64, ['and', bounds, 4294967295]],
                                    [mfn, val, [load, val, jp, 56]],
                                    [ctxp, ptr, ['i64->ptr', [load, i64, jp, 24]]],
                                    [xs, val, [load, val, ctxp, 0]],
                                    [comb, val, [load, val, ctxp, 8]],
                                    [init_v, val, [load, val, ctxp, 16]]
                                ],
                                ['set!', wclo, [call, "rt_alloc_clo", ['sym-addr', "rt_w2p_pfold_chunk_entry"], 0, 6, [nil]]],
                                [store, val, ['i64->ptr', ['-', ['val->i64', wclo], 4]], 40, mfn],
                                [store, val, ['i64->ptr', ['-', ['val->i64', wclo], 4]], 48, comb],
                                [store, val, ['i64->ptr', ['-', ['val->i64', wclo], 4]], 56, init_v],
                                [store, val, ['i64->ptr', ['-', ['val->i64', wclo], 4]], 64, xs],
                                [store, val, ['i64->ptr', ['-', ['val->i64', wclo], 4]], 72, ['fix-word', [shl, lo, 3]]],
                                [store, val, ['i64->ptr', ['-', ['val->i64', wclo], 4]], 80, ['fix-word', [shl, hi, 3]]]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [res, val, ['call-rt', "rt_b_xa_try", wclo]],
                        [rp, ptr, ['i64->ptr', ['-', ['val->i64', res], 5]]],
                        [tag, val, [load, val, rp, 16]],
                        [payload, val, [load, val, rp, 24]],
                        [is_err, i64, ['if', ['!=', [call, "rt_w2p_is_ok_sym", tag], 0], 0, 1]],
                        [pw, i64, ['val->i64', payload]]
                    ],
                    [
                        'if',
                        ['and', ['==', is_err, 0], ['or', ['==', ['and', pw, 7], 0], ['==', pw, 7]]],
                        [
                            'let',
                            [[out_a, i64, [load, i64, ['i64->ptr', job], 40]]],
                            ['store-rel', i64, ['i64->ptr', ['+', out_a, [shl, idx, 3]]], 0, pw],
                            ['call-void', "rt_w2p_pool_reset_scratch"]
                        ],
                        [
                            'let-mv',
                            [[enc, i64], [eok, i64]],
                            [call, "rt_w2p_pool_try_enc_opt", payload, is_err, 1],
                            [
                                'let',
                                [[out_a, i64, [load, i64, ['i64->ptr', job], 40]]],
                                ['store-rel', i64, ['i64->ptr', ['+', out_a, [shl, idx, 3]]], 0, enc]
                            ],
                            ['call-void', "rt_w2p_pool_reset_scratch"]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_fut_release_blk",
            [[blk, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['<=', blk, 2], [ret]],
            [
                'let',
                [[old, i64, [xadd, i64, ['i64->ptr', ['+', blk, 56]], 0, -1]]],
                [
                    'if',
                    ['==', old, 1],
                    [
                        'let',
                        [[enc, i64, ['load-acq', i64, ['i64->ptr', ['+', blk, 40]], 0]]],
                        [
                            'if',
                            ['and', ['!=', ['and', enc, 7], 0], ['!=', enc, 7]],
                            ['call-void', "rt_w2p_msg_free", ['and', enc, -8]]
                        ],
                        [store, i64, ['i64->ptr', blk], 8, ['if', ['==', ['arch-id'], 1], 16384, 4096]],
                        [store, i64, ['i64->ptr', blk], 16, 0],
                        ['call-void', "rt_w2p_msg_free", blk]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_fut_build_clo",
            [[blk, i64], [clear_env_first, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [bp, ptr, ['i64->ptr', blk]],
                    [env_msg, i64, ['if', ['!=', clear_env_first, 0], [xchg, i64, bp, 32, 0], [load, i64, bp, 32]]],
                    [env_lst, val, [nil]]
                ],
                [
                    'if',
                    ['!=', env_msg, 0],
                    [
                        'let',
                        [[ev, val, [call, "rt_w2p_xfer_unpack", env_msg]]],
                        ['if', ['==', clear_env_first, 0], [store, i64, ['i64->ptr', blk], 32, 0]],
                        ['call-void', "rt_w2p_msg_free", env_msg],
                        ['set!', env_lst, ev]
                    ]
                ],
                [
                    'let*',
                    [
                        [bp2, ptr, ['i64->ptr', blk]],
                        [fn_p, i64, [load, i64, bp2, 8]],
                        [ar, i64, [load, i64, bp2, 16]],
                        [nenv, i64, [load, i64, bp2, 24]],
                        [
                            sv,
                            val,
                            [
                                'if',
                                ['==', ['and', ['val->i64', env_lst], 7], 1],
                                [load, val, ['i64->ptr', ['-', ['val->i64', env_lst], 1]], 8],
                                [nil]
                            ]
                        ],
                        [clo, val, [call, "rt_alloc_clo", fn_p, ar, nenv, sv]],
                        [
                            cur,
                            val,
                            [
                                'if',
                                ['==', ['and', ['val->i64', env_lst], 7], 1],
                                [load, val, ['i64->ptr', ['-', ['val->i64', env_lst], 1]], 16],
                                [nil]
                            ]
                        ],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<', i, nenv],
                        [
                            'if',
                            ['==', ['and', ['val->i64', cur], 7], 1],
                            [
                                'let',
                                [
                                    [ev, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]],
                                    [nx, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                                ],
                                [
                                    'call-void',
                                    "rt_rem_slot",
                                    ['+', ['-', ['val->i64', clo], 4], ['+', 40, ['*', i, 8]]],
                                    ['val->i64', ev]
                                ],
                                ['set!', cur, nx]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, clo]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_fut_run_entry",
            nil,
            '->',
            [val],
            [
                'let*',
                [
                    [self, val, ['clo-self']],
                    [blk, i64, ['val->i64', [load, val, ['i64->ptr', ['-', ['val->i64', self], 4]], 40]]],
                    [clo, val, [call, "rt_w2p_fut_build_clo", blk, 0]]
                ],
                [ret, ['call-rt', "rt_call_clo", clo, 0, 0]]
            ]
        ],
        [
            routine,
            "rt_pool_exec_future",
            [[blk, i64]],
            '->',
            [val],
            [
                'let',
                [[wclo, val, [call, "rt_alloc_clo", ['sym-addr', "rt_w2p_fut_run_entry"], 0, 1, [nil]]]],
                [store, val, ['i64->ptr', ['-', ['val->i64', wclo], 4]], 40, ['i64->val', blk]],
                [
                    'let*',
                    [
                        [res, val, [call, "rt_w2p_try_fresh_arena", wclo]],
                        [left, i64, [xchg, i64, ['i64->ptr', blk], 32, 0]]
                    ],
                    ['if', ['!=', left, 0], ['call-void', "rt_w2p_msg_free", left]],
                    [
                        'let*',
                        [
                            [rp, ptr, ['i64->ptr', ['-', ['val->i64', res], 5]]],
                            [tag, val, [load, val, rp, 16]],
                            [payload, val, [load, val, rp, 24]],
                            [is_err, i64, ['if', ['!=', [call, "rt_w2p_is_ok_sym", tag], 0], 0, 1]]
                        ],
                        [
                            'let-mv',
                            [[enc, i64], [eok, i64]],
                            [call, "rt_w2p_pool_try_enc", payload, is_err],
                            [
                                'if',
                                ['and', ['==', is_err, 0], ['!=', eok, 0]],
                                [
                                    progn,
                                    ['store-rel', i64, ['i64->ptr', blk], 40, enc],
                                    ['store-rel', i64, ['i64->ptr', blk], 0, 2],
                                    ['sys-void', futex, blk, 129, 2147483647, 0, 0, 0],
                                    ['call-void', "rt_w2p_fut_release_blk", blk],
                                    [ret, payload]
                                ],
                                [
                                    progn,
                                    ['store-rel', i64, ['i64->ptr', blk], 40, enc],
                                    ['store-rel', i64, ['i64->ptr', blk], 0, 3],
                                    ['sys-void', futex, blk, 129, 2147483647, 0, 0, 0],
                                    ['call-void', "rt_w2p_fut_release_blk", blk],
                                    [ret, payload]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_exec_future_inline_try",
            [[blk, i64], [prev_blk, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [clo, val, [call, "rt_w2p_fut_build_clo", blk, 0]],
                    [payload, val, [call, "rt_call_clo_task", clo, 0, 0]]
                ],
                [
                    'let-mv',
                    [[enc, i64], [eok, i64]],
                    [call, "rt_w2p_pool_try_enc", payload, 0],
                    [store, i64, ['i64->ptr', ['+', ['tc-load', base], 69696]], 0, prev_blk],
                    [store, i64, ['i64->ptr', blk], 72, 0],
                    [
                        'if',
                        ['!=', eok, 0],
                        [
                            progn,
                            ['store-rel', i64, ['i64->ptr', blk], 40, enc],
                            ['store-rel', i64, ['i64->ptr', blk], 0, 2],
                            ['sys-void', futex, blk, 129, 2147483647, 0, 0, 0],
                            ['call-void', "rt_w2p_fut_release_blk", blk],
                            [ret, payload]
                        ],
                        [
                            progn,
                            ['store-rel', i64, ['i64->ptr', blk], 40, enc],
                            ['store-rel', i64, ['i64->ptr', blk], 0, 3],
                            ['sys-void', futex, blk, 129, 2147483647, 0, 0, 0],
                            ['call-void', "rt_w2p_fut_release_blk", blk],
                            [ret, payload]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pool_worker_entry",
            [[arg, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[l0_gen_seen, i64, 0], [trim_gen, i64, ['if', ['!=', ['tc-load', 'old-start'], 0], 0, -1]]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        impl,
                        [static, [progn]],
                        [
                            linux,
                            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0], 0], [break]]
                        ],
                        [
                            android,
                            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0], 0], [break]]
                        ],
                        [
                            apple,
                            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0], 0], [break]]
                        ]
                    ],
                    [
                        'let',
                        [
                            [l0_gen, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_gen"]], 0]],
                            [did_work, i64, 0]
                        ],
                        [
                            'if',
                            ['!=', l0_gen, l0_gen_seen],
                            [
                                'let',
                                [[j0, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_job"]], 0]]],
                                ['set!', l0_gen_seen, l0_gen],
                                [
                                    'if',
                                    ['!=', j0, 0],
                                    [
                                        'let',
                                        [[jn, i64, [load, i64, ['i64->ptr', j0], 8]]],
                                        [
                                            while,
                                            ['==', 1, 1],
                                            [
                                                'let',
                                                [[idx, i64, [xadd, i64, ['i64->ptr', j0], 16, 1]]],
                                                ['if', ['u>=', idx, jn], [break]],
                                                ['call-void', "rt_pool_exec_task", j0, idx],
                                                ['set!', did_work, 1]
                                            ]
                                        ],
                                        [
                                            'let*',
                                            [
                                                [done_p, ptr, ['i64->ptr', ['sym-addr', "rt_pool_l0_done"]]],
                                                [prev, i64, [xadd, i64, done_p, 0, 1]]
                                            ],
                                            [
                                                'if',
                                                ['u>=', ['+', prev, 1], ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0]],
                                                ['sys-void', futex, ['sym-addr', "rt_pool_l0_done"], 129, 2147483647, 0, 0, 0]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[j1, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_job"]], 0]]],
                            [
                                'if',
                                ['!=', j1, 0],
                                [
                                    progn,
                                    [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_helpers"]], 0, 1],
                                    [
                                        'let',
                                        [[j1b, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_job"]], 0]]],
                                        [
                                            'if',
                                            ['!=', j1b, 0],
                                            [
                                                'let',
                                                [[jn1, i64, [load, i64, ['i64->ptr', j1b], 8]]],
                                                [
                                                    while,
                                                    ['==', 1, 1],
                                                    [
                                                        'let',
                                                        [[idx, i64, [xadd, i64, ['i64->ptr', j1b], 16, 1]]],
                                                        ['if', ['u>=', idx, jn1], [break]],
                                                        ['call-void', "rt_pool_exec_task", j1b, idx],
                                                        ['set!', did_work, 1],
                                                        [
                                                            'let',
                                                            [[p1, i64, [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_done"]], 0, 1]]],
                                                            [
                                                                'if',
                                                                ['u>=', ['+', p1, 1], jn1],
                                                                ['sys-void', futex, ['sym-addr', "rt_pool_l1_done"], 129, 2147483647, 0, 0, 0]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        'let',
                                        [[hp, i64, [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_helpers"]], 0, -1]]],
                                        [
                                            'if',
                                            ['==', hp, 1],
                                            ['sys-void', futex, ['sym-addr', "rt_pool_l1_helpers"], 129, 2147483647, 0, 0, 0]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[ring, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_ring"]], 0]]],
                            [
                                'if',
                                ['!=', ring, 0],
                                [
                                    'let',
                                    [
                                        [hd, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_head"]], 0]],
                                        [tl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_tail"]], 0]]
                                    ],
                                    [
                                        'if',
                                        ['!=', hd, tl],
                                        [
                                            'let',
                                            [[flk, i64, ['sym-addr', "rt_pool_fut_lock"]], [blk, i64, 0]],
                                            ['call-void', "rt_spin_lock", flk],
                                            ['call-void', "rt_w2p_tc_lock_set", 32],
                                            [
                                                'let',
                                                [
                                                    [hd2, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_head"]], 0]],
                                                    [tl2, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_tail"]], 0]]
                                                ],
                                                [
                                                    'if',
                                                    ['!=', hd2, tl2],
                                                    [
                                                        progn,
                                                        ['set!', blk, [loadx, i64, ['i64->ptr', ring], ['and', hd2, 255], 8, 0]],
                                                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_head"]], 0, ['+', hd2, 1]]
                                                    ]
                                                ]
                                            ],
                                            ['call-void', "rt_w2p_tc_lock_clr", 32],
                                            ['call-void', "rt_spin_unlock", flk],
                                            [
                                                'if',
                                                ['!=', blk, 0],
                                                [
                                                    'let-mv',
                                                    [[old, i64], [ok, b1]],
                                                    [cas, i64, ['i64->ptr', blk], 0, 0, 1],
                                                    [
                                                        'if',
                                                        ok,
                                                        [
                                                            progn,
                                                            [call, "rt_pool_exec_future", blk],
                                                            ['call-void', "rt_w2p_pool_reset_scratch"],
                                                            ['set!', did_work, 1]
                                                        ],
                                                        ['call-void', "rt_w2p_fut_release_blk", blk]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['==', did_work, 0],
                            [
                                'let',
                                [[sp, i64, 0], [got_w, i64, 0]],
                                [
                                    while,
                                    ['<', sp, 256],
                                    [
                                        'if',
                                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_gen"]], 0], l0_gen_seen],
                                        [progn, ['set!', got_w, 1], [break]]
                                    ],
                                    [
                                        'if',
                                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_job"]], 0], 0],
                                        [progn, ['set!', got_w, 1], [break]]
                                    ],
                                    [
                                        'let',
                                        [[r2, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_ring"]], 0]]],
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['!=', r2, 0],
                                                [
                                                    '!=',
                                                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_head"]], 0],
                                                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_tail"]], 0]
                                                ]
                                            ],
                                            [progn, ['set!', got_w, 1], [break]]
                                        ]
                                    ],
                                    ['spin-hint'],
                                    ['set!', sp, ['+', sp, 1]]
                                ],
                                ['if', ['==', got_w, 0], ['set!', trim_gen, [call, "rt_w2p_pool_park_trim", trim_gen, l0_gen_seen]]],
                                [
                                    'if',
                                    ['==', got_w, 0],
                                    [
                                        'let',
                                        [[ws2, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_wake_seq"]], 0]]],
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_gen"]], 0], l0_gen_seen],
                                                ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_job"]], 0], 0]
                                            ],
                                            [
                                                'let',
                                                [[r3, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_ring"]], 0]]],
                                                [
                                                    'if',
                                                    [
                                                        'or',
                                                        ['==', r3, 0],
                                                        [
                                                            '==',
                                                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_head"]], 0],
                                                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_tail"]], 0]
                                                        ]
                                                    ],
                                                    [
                                                        impl,
                                                        [static, ['sys-void', futex, ['sym-addr', "rt_pool_wake_seq"], 128, ws2, 0, 0, 0]],
                                                        [
                                                            linux,
                                                            [
                                                                'if',
                                                                ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0], 0],
                                                                ['sys-void', futex, ['sym-addr', "rt_pool_wake_seq"], 128, ws2, 0, 0, 0]
                                                            ]
                                                        ],
                                                        [
                                                            android,
                                                            [
                                                                'if',
                                                                ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0], 0],
                                                                ['sys-void', futex, ['sym-addr', "rt_pool_wake_seq"], 128, ws2, 0, 0, 0]
                                                            ]
                                                        ],
                                                        [
                                                            apple,
                                                            [
                                                                'if',
                                                                ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0], 0],
                                                                ['sys-void', futex, ['sym-addr', "rt_pool_wake_seq"], 128, ws2, 0, 0, 0]
                                                            ]
                                                        ],
                                                        [portable, ['sys-void', futex, ['sym-addr', "rt_pool_wake_seq"], 128, ws2, 0, 0, 0]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_init_abort",
            [[spawned, i64], [plk, i64]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, spawned],
            [
                'if',
                ['>', spawned, 0],
                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0, ['or', 1, [shl, spawned, 8]]]
            ],
            ['call-void', "rt_spin_unlock", plk],
            [tailcall, "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]]
        ],
        [
            routine,
            "rt_pool_ensure_init",
            nil,
            '->',
            nil,
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0], 0], [ret]],
            [
                'let',
                [[plk, i64, ['sym-addr', "rt_pool_lock"]]],
                ['call-void', "rt_spin_lock", plk],
                [
                    'if',
                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0], 0],
                    [progn, ['call-void', "rt_spin_unlock", plk], [ret]]
                ],
                [
                    'let-mv',
                    [[wsz0, i64], [mfl0, i64]],
                    [call, "rt_w2p_pool_nursery_sz"],
                    [
                        'let*',
                        [
                            [cap, i64, [call, "rt_w2p_pool_worker_count"]],
                            [nw, i64, ['if', ['>', cap, 7], 7, cap]],
                            [nid, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]],
                            [descs, i64, ['ptr->i64', [alloca, 280]]],
                            [i, i64, 0]
                        ],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, nw],
                        [
                            while,
                            ['<', i, nw],
                            [
                                'let',
                                [[blk, i64, [sys, mmap, 0, 2228224, 3, 34, -1, 0]]],
                                [
                                    'if',
                                    ['or', ['<=', blk, 0], ['u>', blk, -4096]],
                                    [
                                        'let',
                                        [[k, i64, 0]],
                                        [
                                            while,
                                            ['<', k, i],
                                            [
                                                'let*',
                                                [
                                                    [dp, ptr, ['i64->ptr', ['+', descs, ['*', k, 40]]]],
                                                    [kb, i64, [load, i64, dp, 0]],
                                                    [kn, i64, [load, i64, dp, 8]],
                                                    [kw, i64, [load, i64, dp, 16]],
                                                    [ko, i64, [load, i64, dp, 24]],
                                                    [ke, i64, [load, i64, dp, 32]]
                                                ],
                                                ['if', ['and', ['!=', ko, 0], ['u>', ke, ko]], ['sys-void', munmap, ko, ['-', ke, ko]]],
                                                ['sys-void', munmap, kn, kw],
                                                ['sys-void', munmap, kb, 2228224]
                                            ],
                                            ['set!', k, ['+', k, 1]]
                                        ],
                                        ['call-void', "rt_w2p_pool_init_abort", 0, plk]
                                    ]
                                ],
                                [
                                    'if',
                                    ['<', [sys, mprotect, blk, 4096, 0], 0],
                                    [
                                        'let',
                                        [[k, i64, 0]],
                                        ['sys-void', munmap, blk, 2228224],
                                        [
                                            while,
                                            ['<', k, i],
                                            [
                                                'let*',
                                                [
                                                    [dp, ptr, ['i64->ptr', ['+', descs, ['*', k, 40]]]],
                                                    [kb, i64, [load, i64, dp, 0]],
                                                    [kn, i64, [load, i64, dp, 8]],
                                                    [kw, i64, [load, i64, dp, 16]],
                                                    [ko, i64, [load, i64, dp, 24]],
                                                    [ke, i64, [load, i64, dp, 32]]
                                                ],
                                                ['if', ['and', ['!=', ko, 0], ['u>', ke, ko]], ['sys-void', munmap, ko, ['-', ke, ko]]],
                                                ['sys-void', munmap, kn, kw],
                                                ['sys-void', munmap, kb, 2228224]
                                            ],
                                            ['set!', k, ['+', k, 1]]
                                        ],
                                        ['call-void', "rt_w2p_pool_init_abort", 0, plk]
                                    ]
                                ],
                                [
                                    'let*',
                                    [[wsz, i64, wsz0], [mfl, i64, mfl0], [ns, i64, [sys, mmap, 0, wsz, 3, mfl, -1, 0]]],
                                    [
                                        'if',
                                        ['and', ['or', ['<=', ns, 0], ['u>', ns, -4096]], ['!=', mfl, 34]],
                                        [progn, ['set!', wsz, 16777216], ['set!', mfl, 34], ['set!', ns, [sys, mmap, 0, wsz, 3, 34, -1, 0]]]
                                    ],
                                    [
                                        'if',
                                        ['or', ['<=', ns, 0], ['u>', ns, -4096]],
                                        [
                                            'let',
                                            [[k, i64, 0]],
                                            ['sys-void', munmap, blk, 2228224],
                                            [
                                                while,
                                                ['<', k, i],
                                                [
                                                    'let*',
                                                    [
                                                        [dp, ptr, ['i64->ptr', ['+', descs, ['*', k, 40]]]],
                                                        [kb, i64, [load, i64, dp, 0]],
                                                        [kn, i64, [load, i64, dp, 8]],
                                                        [kw, i64, [load, i64, dp, 16]],
                                                        [ko, i64, [load, i64, dp, 24]],
                                                        [ke, i64, [load, i64, dp, 32]]
                                                    ],
                                                    ['if', ['and', ['!=', ko, 0], ['u>', ke, ko]], ['sys-void', munmap, ko, ['-', ke, ko]]],
                                                    ['sys-void', munmap, kn, kw],
                                                    ['sys-void', munmap, kb, 2228224]
                                                ],
                                                ['set!', k, ['+', k, 1]]
                                            ],
                                            ['call-void', "rt_w2p_pool_init_abort", 0, plk]
                                        ]
                                    ],
                                    ['if', ['==', mfl, 16418], ['call-void', "rt_w1s_thp_hint", ns, wsz, 0]],
                                    [
                                        'let',
                                        [[os, i64, 0], [oe, i64, 0]],
                                        [
                                            'if',
                                            ['==', mfl, 16418],
                                            [
                                                'let*',
                                                [[osz, i64, [shl, wsz, 1]], [om, i64, [sys, mmap, 0, osz, 3, 16418, -1, 0]]],
                                                [
                                                    'if',
                                                    ['and', ['>', om, 0], ['u<=', om, -4096]],
                                                    [progn, ['set!', os, om], ['set!', oe, ['+', om, osz]]]
                                                ]
                                            ]
                                        ],
                                        [
                                            'let*',
                                            [
                                                [lid, i64, [call, "rt_w2p_alloc_local_id"]],
                                                [tc, i64, ['+', blk, 2097152]],
                                                [tp, ptr, ['i64->ptr', tc]],
                                                [dp, ptr, ['i64->ptr', ['+', descs, ['*', i, 40]]]]
                                            ],
                                            [store, i64, tp, 0, tc],
                                            [store, i64, tp, 8, ['or', [shl, nid, 32], ['and', lid, 4294967295]]],
                                            [store, i64, tp, 16, ns],
                                            [store, i64, tp, 24, ['+', ns, wsz]],
                                            [store, i64, tp, 32, wsz],
                                            [store, i64, tp, 40, os],
                                            [store, i64, tp, 48, oe],
                                            [store, i64, tp, 56, os],
                                            [store, i64, tp, 64, 0],
                                            [store, i64, tp, 72, 0],
                                            [store, i64, tp, 80, wsz],
                                            [store, i64, tp, 120, 0],
                                            [store, i64, tp, 136, 0],
                                            [store, val, tp, 232, [nil]],
                                            [store, val, tp, 240, [nil]],
                                            [store, val, tp, 248, [nil]],
                                            [store, val, tp, 256, [nil]],
                                            [store, i64, tp, 272, 2],
                                            [store, i64, tp, 504, ['+', blk, 131072]],
                                            [store, val, tp, 65480, [nil]],
                                            [store, i64, tp, 69648, 0],
                                            [store, i64, dp, 0, blk],
                                            [store, i64, dp, 8, ns],
                                            [store, i64, dp, 16, wsz],
                                            [store, i64, dp, 24, os],
                                            [store, i64, dp, 32, oe]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        ['set!', i, 0],
                        [
                            while,
                            ['<', i, nw],
                            [
                                impl,
                                [
                                    apple,
                                    [
                                        'let*',
                                        [
                                            [dp, ptr, ['i64->ptr', ['+', descs, ['*', i, 40]]]],
                                            [blk, i64, [load, i64, dp, 0]],
                                            [tc, i64, ['+', blk, 2097152]],
                                            [hout, i64, ['ptr->i64', [alloca, 8]]],
                                            [
                                                tid,
                                                i64,
                                                [call, "rt_pal_thread_spawn_tc_lib", ['sym-addr', "rt_pool_worker_entry"], 0, tc, hout, 0]
                                            ]
                                        ],
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['>=', tid, 0],
                                                ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 0]
                                            ],
                                            [
                                                'let',
                                                [[ep, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_lib_pool_thr"], [shl, i, 4]]]]],
                                                [store, i64, ep, 0, ['or', [load, i64, ['i64->ptr', hout], 0], [shl, 1, 63]]],
                                                [store, i64, ep, 8, tc]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['<', tid, 0],
                                            [
                                                'let',
                                                [[k, i64, i]],
                                                [
                                                    while,
                                                    ['<', k, nw],
                                                    [
                                                        'let*',
                                                        [
                                                            [dp2, ptr, ['i64->ptr', ['+', descs, ['*', k, 40]]]],
                                                            [kb, i64, [load, i64, dp2, 0]],
                                                            [kn, i64, [load, i64, dp2, 8]],
                                                            [kw, i64, [load, i64, dp2, 16]],
                                                            [ko, i64, [load, i64, dp2, 24]],
                                                            [ke, i64, [load, i64, dp2, 32]]
                                                        ],
                                                        ['if', ['and', ['!=', ko, 0], ['u>', ke, ko]], ['sys-void', munmap, ko, ['-', ke, ko]]],
                                                        ['sys-void', munmap, kn, kw],
                                                        ['sys-void', munmap, kb, 2228224]
                                                    ],
                                                    ['set!', k, ['+', k, 1]]
                                                ],
                                                ['call-void', "rt_w2p_pool_init_abort", i, plk]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    android,
                                    [
                                        'let*',
                                        [
                                            [dp, ptr, ['i64->ptr', ['+', descs, ['*', i, 40]]]],
                                            [blk, i64, [load, i64, dp, 0]],
                                            [tc, i64, ['+', blk, 2097152]],
                                            [hout, i64, ['ptr->i64', [alloca, 8]]],
                                            [tid, i64, [call, "rt_pal_thread_spawn_tc", ['sym-addr', "rt_pool_worker_entry"], 0, tc, hout]]
                                        ],
                                        [
                                            'if',
                                            ['>=', tid, 0],
                                            [
                                                'let',
                                                [[ep, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_lib_pool_thr"], [shl, i, 4]]]]],
                                                [store, i64, ep, 0, [load, i64, ['i64->ptr', hout], 0]],
                                                [store, i64, ep, 8, tc]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['<', tid, 0],
                                            [
                                                'let',
                                                [[k, i64, i]],
                                                [
                                                    while,
                                                    ['<', k, nw],
                                                    [
                                                        'let*',
                                                        [
                                                            [dp2, ptr, ['i64->ptr', ['+', descs, ['*', k, 40]]]],
                                                            [kb, i64, [load, i64, dp2, 0]],
                                                            [kn, i64, [load, i64, dp2, 8]],
                                                            [kw, i64, [load, i64, dp2, 16]],
                                                            [ko, i64, [load, i64, dp2, 24]],
                                                            [ke, i64, [load, i64, dp2, 32]]
                                                        ],
                                                        ['if', ['and', ['!=', ko, 0], ['u>', ke, ko]], ['sys-void', munmap, ko, ['-', ke, ko]]],
                                                        ['sys-void', munmap, kn, kw],
                                                        ['sys-void', munmap, kb, 2228224]
                                                    ],
                                                    ['set!', k, ['+', k, 1]]
                                                ],
                                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, i],
                                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0, ['or', 1, [shl, i, 8]]],
                                                ['call-void', "rt_spin_unlock", plk],
                                                [ret]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    portable,
                                    [
                                        'let*',
                                        [
                                            [dp, ptr, ['i64->ptr', ['+', descs, ['*', i, 40]]]],
                                            [blk, i64, [load, i64, dp, 0]],
                                            [tc, i64, ['+', blk, 2097152]],
                                            [
                                                tid,
                                                i64,
                                                [call, "rt_pal_spawn_thread", ['sym-addr', "rt_pool_worker_entry"], 0, blk, 2097152, tc, 0]
                                            ]
                                        ],
                                        [
                                            impl,
                                            [static, [progn]],
                                            [
                                                linux,
                                                [
                                                    'if',
                                                    ['u<=', tid, -4096],
                                                    [
                                                        'let',
                                                        [[ep, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_lib_pool_thr"], [shl, i, 4]]]]],
                                                        [store, i64, ep, 0, tid],
                                                        [store, i64, ep, 8, tc]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['u>', tid, -4096],
                                            [
                                                'let',
                                                [[k, i64, i]],
                                                [
                                                    while,
                                                    ['<', k, nw],
                                                    [
                                                        'let*',
                                                        [
                                                            [dp2, ptr, ['i64->ptr', ['+', descs, ['*', k, 40]]]],
                                                            [kb, i64, [load, i64, dp2, 0]],
                                                            [kn, i64, [load, i64, dp2, 8]],
                                                            [kw, i64, [load, i64, dp2, 16]],
                                                            [ko, i64, [load, i64, dp2, 24]],
                                                            [ke, i64, [load, i64, dp2, 32]]
                                                        ],
                                                        ['if', ['and', ['!=', ko, 0], ['u>', ke, ko]], ['sys-void', munmap, ko, ['-', ke, ko]]],
                                                        ['sys-void', munmap, kn, kw],
                                                        ['sys-void', munmap, kb, 2228224]
                                                    ],
                                                    ['set!', k, ['+', k, 1]]
                                                ],
                                                ['call-void', "rt_w2p_pool_init_abort", i, plk]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [
                            'store-rel',
                            i64,
                            ['i64->ptr', ['sym-addr', "rt_pool_inited"]],
                            0,
                            ['or', 1, [shl, ['if', ['==', mfl0, 16418], cap, nw], 8]]
                        ],
                        ['call-void', "rt_spin_unlock", plk]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_run_l0",
            [[job, i64]],
            '->',
            nil,
            [
                'let',
                [[save_buf, i64, ['ptr->i64', [alloca, 2560]]], [jn, i64, [load, i64, ['i64->ptr', job], 8]]],
                ['call-void', "rt_w2p_pool_enter_steal", save_buf, 0],
                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_done"]], 0, 0],
                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_job"]], 0, job],
                [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_gen"]], 0, 1],
                [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_wake_seq"]], 0, 1],
                [
                    'sys-void',
                    futex,
                    ['sym-addr', "rt_pool_wake_seq"],
                    129,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0],
                    0,
                    0,
                    0
                ],
                ['call-void', "rt_w2p_pool_grow", ['-', jn, 1]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[idx, i64, [xadd, i64, ['i64->ptr', job], 16, 1]]],
                        ['if', ['u>=', idx, jn], [break]],
                        ['call-void', "rt_pool_exec_task", job, idx]
                    ]
                ],
                [
                    'let',
                    [
                        [nw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0]],
                        [done_p, ptr, ['i64->ptr', ['sym-addr', "rt_pool_l0_done"]]],
                        [sp, i64, 0]
                    ],
                    [
                        while,
                        ['<', sp, 1024],
                        ['if', ['u>=', ['load-acq', i64, done_p, 0], nw], [break]],
                        ['spin-hint'],
                        ['set!', sp, ['+', sp, 1]]
                    ],
                    [
                        while,
                        ['==', 1, 1],
                        [
                            'let',
                            [[d, i64, ['load-acq', i64, done_p, 0]]],
                            ['if', ['u>=', d, nw], [break]],
                            ['sys-void', futex, ['sym-addr', "rt_pool_l0_done"], 128, d, 0, 0, 0]
                        ]
                    ]
                ],
                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_job"]], 0, 0],
                ['call-void', "rt_w2p_pool_exit_steal", save_buf]
            ]
        ],
        [
            routine,
            "rt_b_pmap",
            [[fn, val], [xs, val]],
            '->',
            [val],
            ['if', ['==', ['tc-load', sandbox], 2], [progn, ['call-void', "rt_sb_cap_err"], [ret, [nil]]]],
            [
                'if',
                ['!=', ['and', ['val->i64', fn], 7], 4],
                [progn, ['call-void', "rt_err_notfn"], [ret, [nil]]]
            ],
            ['if', ['==', ['val->i64', xs], 7], [ret, [nil]]],
            [
                'let',
                [[cur, val, xs], [cnt, i64, 0]],
                [
                    while,
                    ['!=', ['val->i64', cur], 7],
                    [
                        'if',
                        ['!=', ['and', ['val->i64', cur], 7], 1],
                        [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]
                    ],
                    ['set!', cnt, ['+', cnt, 1]],
                    ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                ],
                [
                    'if',
                    ['==', cnt, 1],
                    [
                        'let*',
                        [
                            [el, val, [load, val, ['i64->ptr', ['-', ['val->i64', xs], 1]], 8]],
                            [av, val, [call, "rt_w2p_alloc_vec_nil", 1]]
                        ],
                        ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', av], 5], 16], ['val->i64', el]],
                        ['let', [[r, val, [call, "rt_call_clo_task_vec", fn, av]]], [ret, [call, "rt_b_cons", r, [nil]]]]
                    ]
                ],
                [
                    'let',
                    [[use_pool, i64, 0], [l0lk, i64, ['sym-addr', "rt_pool_l0_lock"]]],
                    [
                        'if',
                        ['and', ['!=', ['tc-load', 'non-main'], 2], ['==', [call, "rt_w2p_in_jit_call_p"], 0]],
                        [
                            progn,
                            ['call-void', "rt_w2p_enter_multicore"],
                            ['call-void', "rt_pool_ensure_init"],
                            [
                                'let-mv',
                                [[old, i64], [ok, b1]],
                                [cas, i64, ['i64->ptr', l0lk], 0, 0, 1],
                                ['if', ok, [progn, ['call-void', "rt_w2p_tc_lock_set", 4], ['set!', use_pool, 1]]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['!=', use_pool, 0],
                        [
                            'let*',
                            [
                                [job, i64, [call, "rt_w2p_pool_prep_job", 0, cnt, l0lk]],
                                [in_a, i64, [load, i64, ['i64->ptr', job], 32]],
                                [c2, val, xs],
                                [i, i64, 0]
                            ],
                            [store, val, ['i64->ptr', job], 56, fn],
                            [
                                while,
                                ['<', i, cnt],
                                [
                                    'let',
                                    [
                                        [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', c2], 1]], 8]],
                                        [tl, val, [load, val, ['i64->ptr', ['-', ['val->i64', c2], 1]], 16]]
                                    ],
                                    [storex, val, ['i64->ptr', in_a], i, 8, 0, hd],
                                    ['set!', c2, tl],
                                    ['set!', i, ['+', i, 1]]
                                ]
                            ],
                            ['call-void', "rt_w2p_pool_run_l0", job],
                            [
                                'let*',
                                [
                                    [out_a, i64, [load, i64, ['i64->ptr', job], 40]],
                                    [mbytes, i64, [load, i64, ['i64->ptr', job], 48]],
                                    [local_out, i64, ['ptr->i64', [alloca, 1008]]],
                                    [res_arr, i64, out_a]
                                ],
                                [
                                    'if',
                                    ['==', mbytes, 0],
                                    [
                                        progn,
                                        [memcpy, ['i64->ptr', local_out], ['i64->ptr', out_a], [shl, cnt, 3]],
                                        ['set!', res_arr, local_out]
                                    ]
                                ],
                                ['call-void', "rt_w2p_tc_lock_clr", 4],
                                ['call-void', "rt_spin_unlock", l0lk],
                                ['call-void', "rt_w2p_pool_check_traps", res_arr, cnt, ['if', ['!=', mbytes, 0], 1, 0], job, 0],
                                [
                                    'let',
                                    [[tc0, i64, ['tc-load', base]]],
                                    [store, i64, ['i64->ptr', ['+', tc0, 69656]], 0, ['if', ['!=', mbytes, 0], job, 0]],
                                    [store, i64, ['i64->ptr', ['+', tc0, 69664]], 0, mbytes],
                                    [store, i64, ['i64->ptr', ['+', tc0, 69672]], 0, res_arr],
                                    [store, i64, ['i64->ptr', ['+', tc0, 69680]], 0, cnt],
                                    [store, i64, ['i64->ptr', ['+', tc0, 69688]], 0, 0]
                                ],
                                [
                                    'let',
                                    [[acc, val, [nil]], [k, i64, ['-', cnt, 1]]],
                                    [
                                        while,
                                        ['>=', k, 0],
                                        [
                                            'let*',
                                            [
                                                [enc, i64, [loadx, i64, ['i64->ptr', res_arr], k, 8, 0]],
                                                [dv, val, [call, "rt_w2p_pool_dec_out", enc, 0]]
                                            ],
                                            [storex, i64, ['i64->ptr', res_arr], k, 8, 0, 0],
                                            ['set!', acc, [call, "rt_b_cons", dv, acc]]
                                        ],
                                        ['set!', k, ['-', k, 1]]
                                    ],
                                    ['if', ['!=', mbytes, 0], ['sys-void', munmap, job, mbytes]],
                                    [
                                        'let',
                                        [[tc1, i64, ['tc-load', base]]],
                                        [store, i64, ['i64->ptr', ['+', tc1, 69656]], 0, 0],
                                        [store, i64, ['i64->ptr', ['+', tc1, 69664]], 0, 0],
                                        [store, i64, ['i64->ptr', ['+', tc1, 69672]], 0, 0],
                                        [store, i64, ['i64->ptr', ['+', tc1, 69680]], 0, 0],
                                        [store, i64, ['i64->ptr', ['+', tc1, 69688]], 0, 0]
                                    ],
                                    [ret, acc]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[racc, val, [nil]], [c3, val, xs], [av, val, [call, "rt_w2p_alloc_vec_nil", 1]]],
                        [
                            while,
                            ['==', ['and', ['val->i64', c3], 7], 1],
                            ['call-void', "rt_w1s_sb_tick"],
                            [
                                'let',
                                [
                                    [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', c3], 1]], 8]],
                                    [tl, val, [load, val, ['i64->ptr', ['-', ['val->i64', c3], 1]], 16]]
                                ],
                                ['set!', c3, tl],
                                ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', av], 5], 16], ['val->i64', hd]],
                                [
                                    'let',
                                    [[rv, val, [call, "rt_call_clo_task_vec", fn, av]]],
                                    ['set!', racc, [call, "rt_b_cons", rv, racc]]
                                ]
                            ]
                        ],
                        [ret, [call, "rt_b_reverse", racc]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_pmap_vec",
            [[fn, val], [v, val]],
            '->',
            [val],
            [
                'if',
                ['!=', ['and', ['val->i64', fn], 7], 4],
                [progn, ['call-void', "rt_err_notfn"], [ret, [nil]]]
            ],
            [
                'let',
                [[wv, i64, ['val->i64', v]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wv, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', wv, 5]], 0], 248], 104]
                    ],
                    [progn, ['call-void', "rt_err_type"], [ret, [nil]]]
                ],
                [
                    'let',
                    [[n, i64, [load, i64, ['i64->ptr', ['-', wv, 5]], 8]]],
                    ['if', ['==', n, 0], [ret, [call, "rt_w2p_alloc_vec_nil", 0]]],
                    [
                        'let',
                        [[use_pool, i64, 0], [l0lk, i64, ['sym-addr', "rt_pool_l0_lock"]]],
                        [
                            'if',
                            [
                                'and',
                                ['!=', ['tc-load', sandbox], 2],
                                ['!=', ['tc-load', 'non-main'], 2],
                                ['>=', n, 4],
                                ['==', [call, "rt_w2p_in_jit_call_p"], 0]
                            ],
                            [
                                progn,
                                ['call-void', "rt_w2p_enter_multicore"],
                                ['call-void', "rt_pool_ensure_init"],
                                [
                                    'let-mv',
                                    [[old, i64], [ok, b1]],
                                    [cas, i64, ['i64->ptr', l0lk], 0, 0, 1],
                                    ['if', ok, [progn, ['call-void', "rt_w2p_tc_lock_set", 4], ['set!', use_pool, 1]]]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['!=', use_pool, 0],
                            [
                                'if',
                                ['<=', n, 126],
                                [
                                    'let*',
                                    [
                                        [job, i64, [call, "rt_w2p_pool_prep_job", 0, n, l0lk]],
                                        [in_a, i64, [load, i64, ['i64->ptr', job], 32]],
                                        [i, i64, 0]
                                    ],
                                    [store, val, ['i64->ptr', job], 56, fn],
                                    [
                                        while,
                                        ['<', i, n],
                                        [
                                            storex,
                                            val,
                                            ['i64->ptr', in_a],
                                            i,
                                            8,
                                            0,
                                            [loadx, val, ['i64->ptr', ['-', ['val->i64', v], 5]], i, 8, 16]
                                        ],
                                        ['set!', i, ['+', i, 1]]
                                    ],
                                    ['call-void', "rt_w2p_pool_run_l0", job],
                                    [
                                        'let',
                                        [[out_a, i64, [load, i64, ['i64->ptr', job], 40]], [local_out, i64, ['ptr->i64', [alloca, 1008]]]],
                                        [memcpy, ['i64->ptr', local_out], ['i64->ptr', out_a], [shl, n, 3]],
                                        ['call-void', "rt_w2p_tc_lock_clr", 4],
                                        ['call-void', "rt_spin_unlock", l0lk],
                                        ['call-void', "rt_w2p_pool_check_traps", local_out, n, 0, 0, 0],
                                        [
                                            'let',
                                            [[tc0, i64, ['tc-load', base]]],
                                            [store, i64, ['i64->ptr', ['+', tc0, 69656]], 0, 0],
                                            [store, i64, ['i64->ptr', ['+', tc0, 69664]], 0, 0],
                                            [store, i64, ['i64->ptr', ['+', tc0, 69672]], 0, local_out],
                                            [store, i64, ['i64->ptr', ['+', tc0, 69680]], 0, n],
                                            [store, i64, ['i64->ptr', ['+', tc0, 69688]], 0, 0]
                                        ],
                                        [
                                            'let',
                                            [[out, val, [call, "rt_w2p_alloc_vec_nil", n]], [k, i64, 0]],
                                            [
                                                while,
                                                ['<', k, n],
                                                [
                                                    'let',
                                                    [[dv, val, [call, "rt_w2p_pool_dec_out", [loadx, i64, ['i64->ptr', local_out], k, 8, 0], 0]]],
                                                    [storex, i64, ['i64->ptr', local_out], k, 8, 0, 0],
                                                    [store, i64, ['i64->ptr', ['+', ['tc-load', base], 69688]], 0, ['+', k, 1]],
                                                    [
                                                        'call-void',
                                                        "rt_rem_slot",
                                                        ['+', ['-', ['val->i64', out], 5], ['+', 16, ['*', k, 8]]],
                                                        ['val->i64', dv]
                                                    ]
                                                ],
                                                ['set!', k, ['+', k, 1]]
                                            ],
                                            [
                                                'let',
                                                [[tc1, i64, ['tc-load', base]]],
                                                [store, i64, ['i64->ptr', ['+', tc1, 69672]], 0, 0],
                                                [store, i64, ['i64->ptr', ['+', tc1, 69680]], 0, 0],
                                                [store, i64, ['i64->ptr', ['+', tc1, 69688]], 0, 0]
                                            ],
                                            [ret, out]
                                        ]
                                    ]
                                ],
                                [
                                    'let*',
                                    [
                                        [nw, i64, [call, "rt_w2p_pool_chunk_workers"]],
                                        [nchunks, i64, [shl, ['+', nw, 1], 1]],
                                        [job, i64, [call, "rt_w2p_pool_prep_job", 3, nchunks, l0lk]],
                                        [in_a, i64, [load, i64, ['i64->ptr', job], 32]],
                                        [c, i64, 0],
                                        [prev, i64, 0]
                                    ],
                                    [store, val, ['i64->ptr', job], 56, fn],
                                    [store, val, ['i64->ptr', job], 24, v],
                                    [
                                        while,
                                        ['<', c, nchunks],
                                        [
                                            'let',
                                            [[hi, i64, [udiv, ['*', ['+', c, 1], n], nchunks]]],
                                            [storex, i64, ['i64->ptr', in_a], c, 8, 0, ['or', [shl, prev, 32], hi]],
                                            ['set!', prev, hi]
                                        ],
                                        ['set!', c, ['+', c, 1]]
                                    ],
                                    ['call-void', "rt_w2p_pool_run_l0", job],
                                    [
                                        'let',
                                        [[out_a, i64, [load, i64, ['i64->ptr', job], 40]], [local_out, i64, ['ptr->i64', [alloca, 256]]]],
                                        [memcpy, ['i64->ptr', local_out], ['i64->ptr', out_a], [shl, nchunks, 3]],
                                        ['call-void', "rt_w2p_tc_lock_clr", 4],
                                        ['call-void', "rt_spin_unlock", l0lk],
                                        ['call-void', "rt_w2p_pool_check_traps", local_out, nchunks, 0, 0, 0],
                                        [
                                            'let',
                                            [[tc0, i64, ['tc-load', base]]],
                                            [store, i64, ['i64->ptr', ['+', tc0, 69656]], 0, 0],
                                            [store, i64, ['i64->ptr', ['+', tc0, 69664]], 0, 0],
                                            [store, i64, ['i64->ptr', ['+', tc0, 69672]], 0, local_out],
                                            [store, i64, ['i64->ptr', ['+', tc0, 69680]], 0, nchunks],
                                            [store, i64, ['i64->ptr', ['+', tc0, 69688]], 0, 0]
                                        ],
                                        [
                                            'let',
                                            [[out, val, [call, "rt_w2p_alloc_vec_nil", n]], [wp, i64, 0], [ci, i64, 0]],
                                            [
                                                while,
                                                ['<', ci, nchunks],
                                                [
                                                    'let*',
                                                    [
                                                        [subv, val, [call, "rt_w2p_pool_dec_out", [loadx, i64, ['i64->ptr', local_out], ci, 8, 0], 0]],
                                                        [sn, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', subv], 5]], 8]],
                                                        [si, i64, 0]
                                                    ],
                                                    [storex, i64, ['i64->ptr', local_out], ci, 8, 0, 0],
                                                    [store, i64, ['i64->ptr', ['+', ['tc-load', base], 69688]], 0, ['+', ci, 1]],
                                                    [
                                                        while,
                                                        ['<', si, sn],
                                                        [
                                                            'let',
                                                            [[el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', subv], 5]], si, 8, 16]]],
                                                            [
                                                                'call-void',
                                                                "rt_rem_slot",
                                                                ['+', ['-', ['val->i64', out], 5], ['+', 16, ['*', wp, 8]]],
                                                                ['val->i64', el]
                                                            ]
                                                        ],
                                                        ['set!', wp, ['+', wp, 1]],
                                                        ['set!', si, ['+', si, 1]]
                                                    ]
                                                ],
                                                ['set!', ci, ['+', ci, 1]]
                                            ],
                                            [
                                                'let',
                                                [[tc1, i64, ['tc-load', base]]],
                                                [store, i64, ['i64->ptr', ['+', tc1, 69672]], 0, 0],
                                                [store, i64, ['i64->ptr', ['+', tc1, 69680]], 0, 0],
                                                [store, i64, ['i64->ptr', ['+', tc1, 69688]], 0, 0]
                                            ],
                                            [ret, out]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [
                                [out, val, [call, "rt_w2p_alloc_vec_nil", n]],
                                [i, i64, 0],
                                [av, val, [call, "rt_w2p_alloc_vec_nil", 1]]
                            ],
                            [
                                while,
                                ['<', i, n],
                                ['call-void', "rt_w1s_sb_tick"],
                                [
                                    'let',
                                    [[el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', v], 5]], i, 8, 16]]],
                                    ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', av], 5], 16], ['val->i64', el]],
                                    [
                                        'let',
                                        [[rv, val, [call, "rt_call_clo_task_vec", fn, av]]],
                                        [
                                            'call-void',
                                            "rt_rem_slot",
                                            ['+', ['-', ['val->i64', out], 5], ['+', 16, ['*', i, 8]]],
                                            ['val->i64', rv]
                                        ]
                                    ]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_pfold",
            [[map_fn, val], [combine, val], [init, val], [xs, val]],
            '->',
            [val],
            [
                'if',
                ['or', ['!=', ['and', ['val->i64', map_fn], 7], 4], ['!=', ['and', ['val->i64', combine], 7], 4]],
                [progn, ['call-void', "rt_err_notfn"], [ret, [nil]]]
            ],
            ['if', ['==', ['val->i64', xs], 7], [ret, init]],
            [
                'let',
                [[is_list, i64, 0], [n, i64, 0], [wx, i64, ['val->i64', xs]]],
                [
                    'if',
                    ['==', ['and', wx, 7], 1],
                    [
                        'let',
                        [[cur, val, xs]],
                        ['set!', is_list, 1],
                        [
                            while,
                            ['!=', ['val->i64', cur], 7],
                            [
                                'if',
                                ['!=', ['and', ['val->i64', cur], 7], 1],
                                [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]
                            ],
                            ['set!', n, ['+', n, 1]],
                            ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                        ]
                    ],
                    [
                        'if',
                        ['==', ['and', wx, 7], 5],
                        [
                            'let',
                            [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', wx, 5]], 0], 248]]],
                            [
                                'if',
                                [
                                    'or',
                                    ['==', sub, 104],
                                    ['==', sub, 136],
                                    ['==', sub, 56],
                                    ['==', sub, 88],
                                    ['==', sub, 184],
                                    ['==', sub, 248]
                                ],
                                ['set!', n, [load, i64, ['i64->ptr', ['-', wx, 5]], 8]],
                                [progn, ['call-void', "rt_err_type"], [ret, [nil]]]
                            ]
                        ],
                        [progn, ['call-void', "rt_err_type"], [ret, [nil]]]
                    ]
                ],
                ['if', ['==', n, 0], [ret, init]],
                [
                    'let*',
                    [
                        [k0, i64, [shr, n, 5]],
                        [nchunks, i64, ['if', ['<', k0, 1], 1, ['if', ['>', k0, 4096], 4096, k0]]],
                        [use_pool, i64, 0],
                        [l0lk, i64, ['sym-addr', "rt_pool_l0_lock"]]
                    ],
                    [
                        'if',
                        [
                            'and',
                            ['!=', ['tc-load', sandbox], 2],
                            ['!=', ['tc-load', 'non-main'], 2],
                            ['>=', nchunks, 2],
                            ['==', [call, "rt_w2p_in_jit_call_p"], 0]
                        ],
                        [
                            progn,
                            ['call-void', "rt_w2p_enter_multicore"],
                            ['call-void', "rt_pool_ensure_init"],
                            [
                                'let-mv',
                                [[old, i64], [ok, b1]],
                                [cas, i64, ['i64->ptr', l0lk], 0, 0, 1],
                                ['if', ok, [progn, ['call-void', "rt_w2p_tc_lock_set", 4], ['set!', use_pool, 1]]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['!=', use_pool, 0],
                        [
                            'let',
                            [[coll, val, xs]],
                            [
                                'if',
                                ['!=', is_list, 0],
                                [
                                    'let',
                                    [[v, val, [call, "rt_w2p_alloc_vec_nil", n]], [c2, val, xs], [i, i64, 0]],
                                    [
                                        while,
                                        ['<', i, n],
                                        [
                                            'let',
                                            [
                                                [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', c2], 1]], 8]],
                                                [tl, val, [load, val, ['i64->ptr', ['-', ['val->i64', c2], 1]], 16]]
                                            ],
                                            [storex, val, ['i64->ptr', ['-', ['val->i64', v], 5]], i, 8, 16, hd],
                                            ['set!', c2, tl]
                                        ],
                                        ['set!', i, ['+', i, 1]]
                                    ],
                                    ['set!', coll, v]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [ctx, i64, ['ptr->i64', [alloca, 24]]],
                                    [job, i64, [call, "rt_w2p_pool_prep_job", 4, nchunks, l0lk]],
                                    [in_a, i64, [load, i64, ['i64->ptr', job], 32]],
                                    [c, i64, 0],
                                    [prev, i64, 0]
                                ],
                                [store, val, ['i64->ptr', ctx], 0, coll],
                                [store, val, ['i64->ptr', ctx], 8, combine],
                                [store, val, ['i64->ptr', ctx], 16, init],
                                [store, i64, ['i64->ptr', job], 24, ctx],
                                [store, val, ['i64->ptr', job], 56, map_fn],
                                [
                                    while,
                                    ['<', c, nchunks],
                                    [
                                        'let',
                                        [[hi, i64, [udiv, ['*', ['+', c, 1], n], nchunks]]],
                                        [storex, i64, ['i64->ptr', in_a], c, 8, 0, ['or', [shl, prev, 32], hi]],
                                        ['set!', prev, hi]
                                    ],
                                    ['set!', c, ['+', c, 1]]
                                ],
                                ['call-void', "rt_w2p_pool_run_l0", job],
                                [
                                    'let*',
                                    [
                                        [out_a, i64, [load, i64, ['i64->ptr', job], 40]],
                                        [mbytes, i64, [load, i64, ['i64->ptr', job], 48]],
                                        [local_out, i64, ['ptr->i64', [alloca, 1008]]],
                                        [res_arr, i64, out_a]
                                    ],
                                    [
                                        'if',
                                        ['==', mbytes, 0],
                                        [
                                            progn,
                                            [memcpy, ['i64->ptr', local_out], ['i64->ptr', out_a], [shl, nchunks, 3]],
                                            ['set!', res_arr, local_out]
                                        ]
                                    ],
                                    ['call-void', "rt_w2p_tc_lock_clr", 4],
                                    ['call-void', "rt_spin_unlock", l0lk],
                                    [
                                        'let',
                                        [[tc0, i64, ['tc-load', base]]],
                                        [store, i64, ['i64->ptr', ['+', tc0, 69656]], 0, ['if', ['!=', mbytes, 0], job, 0]],
                                        [store, i64, ['i64->ptr', ['+', tc0, 69664]], 0, mbytes],
                                        [store, i64, ['i64->ptr', ['+', tc0, 69672]], 0, res_arr],
                                        [store, i64, ['i64->ptr', ['+', tc0, 69680]], 0, nchunks],
                                        [store, i64, ['i64->ptr', ['+', tc0, 69688]], 0, 0]
                                    ],
                                    [
                                        'let',
                                        [[cvec, val, [call, "rt_w2p_alloc_vec_nil", nchunks]], [ci, i64, 0], [errj, i64, -1]],
                                        [
                                            while,
                                            ['<', ci, nchunks],
                                            [
                                                'if',
                                                ['==', ['and', ['load-acq', i64, ['i64->ptr', ['+', res_arr, [shl, ci, 3]]], 0], 7], 3],
                                                [progn, ['set!', errj, ci], [break]]
                                            ],
                                            [
                                                'let',
                                                [[dv, val, [call, "rt_w2p_pool_dec_out", [loadx, i64, ['i64->ptr', res_arr], ci, 8, 0], 0]]],
                                                [storex, i64, ['i64->ptr', res_arr], ci, 8, 0, 0],
                                                [store, i64, ['i64->ptr', ['+', ['tc-load', base], 69688]], 0, ['+', ci, 1]],
                                                [
                                                    'call-void',
                                                    "rt_rem_slot",
                                                    ['+', ['-', ['val->i64', cvec], 5], ['+', 16, ['*', ci, 8]]],
                                                    ['val->i64', dv]
                                                ]
                                            ],
                                            ['set!', ci, ['+', ci, 1]]
                                        ],
                                        [
                                            'if',
                                            ['<', errj, 0],
                                            [
                                                progn,
                                                ['if', ['!=', mbytes, 0], ['sys-void', munmap, job, mbytes]],
                                                [
                                                    'let',
                                                    [[tc1, i64, ['tc-load', base]]],
                                                    [store, i64, ['i64->ptr', ['+', tc1, 69656]], 0, 0],
                                                    [store, i64, ['i64->ptr', ['+', tc1, 69664]], 0, 0],
                                                    [store, i64, ['i64->ptr', ['+', tc1, 69672]], 0, 0],
                                                    [store, i64, ['i64->ptr', ['+', tc1, 69680]], 0, 0],
                                                    [store, i64, ['i64->ptr', ['+', tc1, 69688]], 0, 0]
                                                ]
                                            ]
                                        ],
                                        [
                                            'let',
                                            [
                                                [acc, val, [load, val, ['i64->ptr', ['-', ['val->i64', cvec], 5]], 16]],
                                                [av2, val, [call, "rt_w2p_alloc_vec_nil", 2]],
                                                [k, i64, 1],
                                                [kend, i64, ['if', ['<', errj, 0], nchunks, errj]]
                                            ],
                                            [
                                                while,
                                                ['<', k, kend],
                                                ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', av2], 5], 16], ['val->i64', acc]],
                                                [
                                                    'call-void',
                                                    "rt_rem_slot",
                                                    ['+', ['-', ['val->i64', av2], 5], 24],
                                                    ['val->i64', [loadx, val, ['i64->ptr', ['-', ['val->i64', cvec], 5]], k, 8, 16]]
                                                ],
                                                ['set!', acc, [call, "rt_call_clo_task_vec", combine, av2]],
                                                ['set!', k, ['+', k, 1]]
                                            ],
                                            [
                                                'if',
                                                ['>=', errj, 0],
                                                [
                                                    'let',
                                                    [[tc2, i64, ['tc-load', base]]],
                                                    [store, i64, ['i64->ptr', ['+', tc2, 69656]], 0, 0],
                                                    [store, i64, ['i64->ptr', ['+', tc2, 69664]], 0, 0],
                                                    [store, i64, ['i64->ptr', ['+', tc2, 69672]], 0, 0],
                                                    [store, i64, ['i64->ptr', ['+', tc2, 69680]], 0, 0],
                                                    [store, i64, ['i64->ptr', ['+', tc2, 69688]], 0, 0],
                                                    ['call-void', "rt_w2p_pool_check_traps", res_arr, nchunks, ['if', ['!=', mbytes, 0], 1, 0], job, 0]
                                                ]
                                            ],
                                            [ret, acc]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [
                            [c, i64, 0],
                            [idx, i64, 0],
                            [cur, val, xs],
                            [total, val, init],
                            [av1, val, [call, "rt_w2p_alloc_vec_nil", 1]],
                            [av2, val, [call, "rt_w2p_alloc_vec_nil", 2]]
                        ],
                        [
                            while,
                            ['<', c, nchunks],
                            [
                                'let',
                                [[hi, i64, [udiv, ['*', ['+', c, 1], n], nchunks]], [cacc, val, init]],
                                [
                                    while,
                                    ['<', idx, hi],
                                    ['call-void', "rt_w1s_sb_tick"],
                                    [
                                        'let',
                                        [[el, val, [nil]]],
                                        [
                                            'if',
                                            ['!=', is_list, 0],
                                            [
                                                progn,
                                                ['set!', el, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]],
                                                ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                                            ],
                                            ['set!', el, [call, "rt_w2p_coll_elem", xs, idx]]
                                        ],
                                        ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', av1], 5], 16], ['val->i64', el]],
                                        [
                                            'let',
                                            [[mv, val, [call, "rt_call_clo_task_vec", map_fn, av1]]],
                                            ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', av2], 5], 16], ['val->i64', cacc]],
                                            ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', av2], 5], 24], ['val->i64', mv]],
                                            ['set!', cacc, [call, "rt_call_clo_task_vec", combine, av2]]
                                        ]
                                    ],
                                    ['set!', idx, ['+', idx, 1]]
                                ],
                                [
                                    'if',
                                    ['==', c, 0],
                                    ['set!', total, cacc],
                                    [
                                        progn,
                                        ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', av2], 5], 16], ['val->i64', total]],
                                        ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', av2], 5], 24], ['val->i64', cacc]],
                                        ['set!', total, [call, "rt_call_clo_task_vec", combine, av2]]
                                    ]
                                ]
                            ],
                            ['set!', c, ['+', c, 1]]
                        ],
                        [ret, total]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_par_run",
            [[thunks, val]],
            '->',
            [val],
            [
                'let',
                [[wt, i64, ['val->i64', thunks]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wt, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', wt, 5]], 0], 248], 104]
                    ],
                    [progn, ['call-void', "rt_err_type"], [ret, [nil]]]
                ],
                [
                    'let',
                    [[n, i64, [load, i64, ['i64->ptr', ['-', wt, 5]], 8]], [i, i64, 0]],
                    [
                        while,
                        ['<', i, n],
                        [
                            'let',
                            [[th, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', thunks], 5]], i, 8, 16]]],
                            [
                                'if',
                                ['!=', ['and', ['val->i64', th], 7], 4],
                                [progn, ['call-void', "rt_err_notfn"], [ret, [nil]]]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    ['if', ['==', n, 0], [ret, [call, "rt_w2p_alloc_vec_nil", 0]]],
                    [
                        'if',
                        ['and', ['!=', ['tc-load', sandbox], 2], ['>', n, 1], ['==', [call, "rt_w2p_in_jit_call_p"], 0]],
                        [
                            'if',
                            ['!=', ['tc-load', 'non-main'], 2],
                            [
                                'let',
                                [[l0lk, i64, ['sym-addr', "rt_pool_l0_lock"]]],
                                ['call-void', "rt_w2p_enter_multicore"],
                                ['call-void', "rt_pool_ensure_init"],
                                [
                                    'let-mv',
                                    [[old, i64], [ok, b1]],
                                    [cas, i64, ['i64->ptr', l0lk], 0, 0, 1],
                                    [
                                        'if',
                                        ok,
                                        [
                                            progn,
                                            ['call-void', "rt_w2p_tc_lock_set", 4],
                                            [
                                                'let*',
                                                [
                                                    [job, i64, [call, "rt_w2p_pool_prep_job", 1, n, l0lk]],
                                                    [in_a, i64, [load, i64, ['i64->ptr', job], 32]],
                                                    [k, i64, 0]
                                                ],
                                                [
                                                    while,
                                                    ['<', k, n],
                                                    [
                                                        storex,
                                                        val,
                                                        ['i64->ptr', in_a],
                                                        k,
                                                        8,
                                                        0,
                                                        [loadx, val, ['i64->ptr', ['-', ['val->i64', thunks], 5]], k, 8, 16]
                                                    ],
                                                    ['set!', k, ['+', k, 1]]
                                                ],
                                                ['call-void', "rt_w2p_pool_run_l0", job],
                                                [
                                                    'let*',
                                                    [
                                                        [out_a, i64, [load, i64, ['i64->ptr', job], 40]],
                                                        [mbytes, i64, [load, i64, ['i64->ptr', job], 48]],
                                                        [local_out, i64, ['ptr->i64', [alloca, 1008]]],
                                                        [res_arr, i64, out_a]
                                                    ],
                                                    [
                                                        'if',
                                                        ['==', mbytes, 0],
                                                        [
                                                            progn,
                                                            [memcpy, ['i64->ptr', local_out], ['i64->ptr', out_a], [shl, n, 3]],
                                                            ['set!', res_arr, local_out]
                                                        ]
                                                    ],
                                                    ['call-void', "rt_w2p_tc_lock_clr", 4],
                                                    ['call-void', "rt_spin_unlock", l0lk],
                                                    ['call-void', "rt_w2p_pool_check_traps", res_arr, n, ['if', ['!=', mbytes, 0], 1, 0], job, 0],
                                                    [
                                                        'let',
                                                        [[tc0, i64, ['tc-load', base]]],
                                                        [store, i64, ['i64->ptr', ['+', tc0, 69656]], 0, ['if', ['!=', mbytes, 0], job, 0]],
                                                        [store, i64, ['i64->ptr', ['+', tc0, 69664]], 0, mbytes],
                                                        [store, i64, ['i64->ptr', ['+', tc0, 69672]], 0, res_arr],
                                                        [store, i64, ['i64->ptr', ['+', tc0, 69680]], 0, n],
                                                        [store, i64, ['i64->ptr', ['+', tc0, 69688]], 0, 0]
                                                    ],
                                                    [
                                                        'let',
                                                        [[out, val, [call, "rt_w2p_alloc_vec_nil", n]], [m, i64, 0]],
                                                        [
                                                            while,
                                                            ['<', m, n],
                                                            [
                                                                'let',
                                                                [[dv, val, [call, "rt_w2p_pool_dec_out", [loadx, i64, ['i64->ptr', res_arr], m, 8, 0], 0]]],
                                                                [storex, i64, ['i64->ptr', res_arr], m, 8, 0, 0],
                                                                [store, i64, ['i64->ptr', ['+', ['tc-load', base], 69688]], 0, ['+', m, 1]],
                                                                [
                                                                    'call-void',
                                                                    "rt_rem_slot",
                                                                    ['+', ['-', ['val->i64', out], 5], ['+', 16, ['*', m, 8]]],
                                                                    ['val->i64', dv]
                                                                ]
                                                            ],
                                                            ['set!', m, ['+', m, 1]]
                                                        ],
                                                        ['if', ['!=', mbytes, 0], ['sys-void', munmap, job, mbytes]],
                                                        [
                                                            'let',
                                                            [[tc1, i64, ['tc-load', base]]],
                                                            [store, i64, ['i64->ptr', ['+', tc1, 69656]], 0, 0],
                                                            [store, i64, ['i64->ptr', ['+', tc1, 69664]], 0, 0],
                                                            [store, i64, ['i64->ptr', ['+', tc1, 69672]], 0, 0],
                                                            [store, i64, ['i64->ptr', ['+', tc1, 69680]], 0, 0],
                                                            [store, i64, ['i64->ptr', ['+', tc1, 69688]], 0, 0]
                                                        ],
                                                        [ret, out]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['and', ['==', [load, i64, ['i64->ptr', ['+', ['tc-load', base], 69632]], 0], 0], ['<=', n, 16]],
                                [
                                    'let',
                                    [[l1lk, i64, ['sym-addr', "rt_pool_l1_lock"]]],
                                    [
                                        'let-mv',
                                        [[old, i64], [ok, b1]],
                                        [cas, i64, ['i64->ptr', l1lk], 0, 0, 1],
                                        [
                                            'if',
                                            ok,
                                            [
                                                progn,
                                                ['call-void', "rt_w2p_tc_lock_set", 8],
                                                [
                                                    'let*',
                                                    [
                                                        [j1, i64, ['sym-addr', "rt_pool_l1_inline_job"]],
                                                        [j1p, ptr, ['i64->ptr', j1]],
                                                        [in_a, i64, ['+', j1, 64]],
                                                        [out_a, i64, ['+', j1, 192]],
                                                        [save_buf, i64, ['ptr->i64', [alloca, 2560]]],
                                                        [local_out, i64, ['ptr->i64', [alloca, 128]]],
                                                        [k, i64, 0]
                                                    ],
                                                    [store, i64, j1p, 0, 1],
                                                    [store, i64, j1p, 8, n],
                                                    [store, i64, j1p, 16, 0],
                                                    [store, i64, j1p, 24, 0],
                                                    [store, i64, j1p, 32, in_a],
                                                    [store, i64, j1p, 40, out_a],
                                                    [store, i64, j1p, 48, 0],
                                                    [store, val, j1p, 56, [nil]],
                                                    [memset, ['i64->ptr', out_a], [trunc, i8, 0], [shl, n, 3]],
                                                    [
                                                        while,
                                                        ['<', k, n],
                                                        [
                                                            storex,
                                                            val,
                                                            ['i64->ptr', in_a],
                                                            k,
                                                            8,
                                                            0,
                                                            [loadx, val, ['i64->ptr', ['-', ['val->i64', thunks], 5]], k, 8, 16]
                                                        ],
                                                        ['set!', k, ['+', k, 1]]
                                                    ],
                                                    ['call-void', "rt_w2p_pool_enter_steal", save_buf, 1],
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_done"]], 0, 0],
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_job"]], 0, j1],
                                                    [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_wake_seq"]], 0, 1],
                                                    [
                                                        'sys-void',
                                                        futex,
                                                        ['sym-addr', "rt_pool_wake_seq"],
                                                        129,
                                                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0],
                                                        0,
                                                        0,
                                                        0
                                                    ],
                                                    [
                                                        while,
                                                        ['==', 1, 1],
                                                        [
                                                            'let',
                                                            [[idx, i64, [xadd, i64, ['i64->ptr', j1], 16, 1]]],
                                                            ['if', ['u>=', idx, n], [break]],
                                                            ['call-void', "rt_pool_exec_task", j1, idx],
                                                            [
                                                                'let',
                                                                [[p1, i64, [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_done"]], 0, 1]]],
                                                                [
                                                                    'if',
                                                                    ['u>=', ['+', p1, 1], n],
                                                                    ['sys-void', futex, ['sym-addr', "rt_pool_l1_done"], 129, 2147483647, 0, 0, 0]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        while,
                                                        ['==', 1, 1],
                                                        [
                                                            'let',
                                                            [[d, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_done"]], 0]]],
                                                            ['if', ['u>=', d, n], [break]],
                                                            ['sys-void', futex, ['sym-addr', "rt_pool_l1_done"], 128, d, 0, 0, 0]
                                                        ]
                                                    ],
                                                    [xchg, i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_job"]], 0, 0],
                                                    [
                                                        while,
                                                        ['==', 1, 1],
                                                        [
                                                            'let',
                                                            [[h, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_helpers"]], 0]]],
                                                            ['if', ['==', h, 0], [break]],
                                                            ['sys-void', futex, ['sym-addr', "rt_pool_l1_helpers"], 128, h, 0, 0, 0]
                                                        ]
                                                    ],
                                                    ['call-void', "rt_w2p_pool_exit_steal", save_buf],
                                                    [memcpy, ['i64->ptr', local_out], ['i64->ptr', out_a], [shl, n, 3]],
                                                    ['call-void', "rt_w2p_tc_lock_clr", 8],
                                                    ['call-void', "rt_spin_unlock", l1lk],
                                                    ['call-void', "rt_w2p_pool_check_traps", local_out, n, 0, 0, 0],
                                                    [
                                                        'let',
                                                        [[tc0, i64, ['tc-load', base]]],
                                                        [store, i64, ['i64->ptr', ['+', tc0, 69656]], 0, 0],
                                                        [store, i64, ['i64->ptr', ['+', tc0, 69664]], 0, 0],
                                                        [store, i64, ['i64->ptr', ['+', tc0, 69672]], 0, local_out],
                                                        [store, i64, ['i64->ptr', ['+', tc0, 69680]], 0, n],
                                                        [store, i64, ['i64->ptr', ['+', tc0, 69688]], 0, 0]
                                                    ],
                                                    [
                                                        'let',
                                                        [[out, val, [call, "rt_w2p_alloc_vec_nil", n]], [m, i64, 0]],
                                                        [
                                                            while,
                                                            ['<', m, n],
                                                            [
                                                                'let',
                                                                [[dv, val, [call, "rt_w2p_pool_dec_out", [loadx, i64, ['i64->ptr', local_out], m, 8, 0], 0]]],
                                                                [storex, i64, ['i64->ptr', local_out], m, 8, 0, 0],
                                                                [store, i64, ['i64->ptr', ['+', ['tc-load', base], 69688]], 0, ['+', m, 1]],
                                                                [
                                                                    'call-void',
                                                                    "rt_rem_slot",
                                                                    ['+', ['-', ['val->i64', out], 5], ['+', 16, ['*', m, 8]]],
                                                                    ['val->i64', dv]
                                                                ]
                                                            ],
                                                            ['set!', m, ['+', m, 1]]
                                                        ],
                                                        [
                                                            'let',
                                                            [[tc1, i64, ['tc-load', base]]],
                                                            [store, i64, ['i64->ptr', ['+', tc1, 69672]], 0, 0],
                                                            [store, i64, ['i64->ptr', ['+', tc1, 69680]], 0, 0],
                                                            [store, i64, ['i64->ptr', ['+', tc1, 69688]], 0, 0]
                                                        ],
                                                        [ret, out]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[out, val, [call, "rt_w2p_alloc_vec_nil", n]], [k, i64, 0]],
                        [
                            while,
                            ['<', k, n],
                            ['call-void', "rt_w1s_sb_tick"],
                            [
                                'let*',
                                [
                                    [th, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', thunks], 5]], k, 8, 16]],
                                    [rv, val, [call, "rt_call_clo_task", th, 0, 0]]
                                ],
                                [
                                    'call-void',
                                    "rt_rem_slot",
                                    ['+', ['-', ['val->i64', out], 5], ['+', 16, ['*', k, 8]]],
                                    ['val->i64', rv]
                                ]
                            ],
                            ['set!', k, ['+', k, 1]]
                        ],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_future",
            [[thunk, val]],
            '->',
            [val],
            [
                'if',
                ['!=', ['and', ['val->i64', thunk], 7], 4],
                [progn, ['call-void', "rt_err_notfn"], [ret, [nil]]]
            ],
            [
                'if',
                ['or', ['==', ['tc-load', sandbox], 2], ['!=', [call, "rt_w2p_in_jit_call_p"], 0]],
                [
                    'let',
                    [[fp, i64, [call, "rt_alloc", 24]]],
                    [store, i64, ['i64->ptr', fp], 0, 6320],
                    [store, i64, ['i64->ptr', fp], 16, 1],
                    ['call-void', "rt_rem_slot", ['+', fp, 8], ['val->i64', thunk]],
                    [ret, ['i64->val', ['or', fp, 5]]]
                ]
            ],
            ['call-void', "rt_w2p_enter_multicore"],
            ['call-void', "rt_pool_ensure_init"],
            [
                impl,
                [
                    android,
                    [
                        'if',
                        ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0], 0],
                        [
                            'let',
                            [[fp, i64, [call, "rt_alloc", 24]]],
                            [store, i64, ['i64->ptr', fp], 0, 6320],
                            [store, i64, ['i64->ptr', fp], 16, 1],
                            ['call-void', "rt_rem_slot", ['+', fp, 8], ['val->i64', thunk]],
                            [ret, ['i64->val', ['or', fp, 5]]]
                        ]
                    ]
                ],
                [portable]
            ],
            ['call-void', "rt_w2p_fut_drain_dead", ['tc-load', base]],
            [
                'let*',
                [[fp0, i64, [call, "rt_alloc", 24]], [fval, val, ['i64->val', ['or', fp0, 5]]]],
                [store, i64, ['i64->ptr', fp0], 0, 6320],
                [store, val, ['i64->ptr', fp0], 8, [nil]],
                [store, i64, ['i64->ptr', fp0], 16, 1],
                [
                    'let*',
                    [
                        [cp, ptr, ['i64->ptr', ['-', ['val->i64', thunk], 4]]],
                        [fn_p, i64, [load, i64, cp, 8]],
                        [ar, i64, [load, i64, cp, 16]],
                        [nenv, i64, [load, i64, cp, 24]],
                        [sv, val, [load, val, cp, 32]],
                        [env_msg, i64, 0]
                    ],
                    [
                        'if',
                        ['or', ['>', nenv, 0], ['!=', ['val->i64', sv], 7]],
                        [
                            'let',
                            [[acc, val, [nil]], [i, i64, ['-', nenv, 1]]],
                            [
                                while,
                                ['>=', i, 0],
                                [
                                    'let',
                                    [[ev, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', thunk], 4]], i, 8, 40]]],
                                    ['set!', acc, [call, "rt_b_cons", ev, acc]]
                                ],
                                ['set!', i, ['-', i, 1]]
                            ],
                            ['set!', acc, [call, "rt_b_cons", sv, acc]],
                            [
                                'let-mv',
                                [[em, i64], [es, i64]],
                                [call, "rt_w2p_xfer_pack", acc],
                                ['if', ['==', em, 0], ['call-void', "rt_w2p_xfer_raise", es]],
                                ['set!', env_msg, em]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[blk, i64, [call, "rt_w2p_msg_alloc", 0]]],
                        [
                            'if',
                            ['==', blk, 0],
                            [
                                progn,
                                ['if', ['!=', env_msg, 0], ['call-void', "rt_w2p_msg_free", env_msg]],
                                ['call-void', "rt_gc_oom"],
                                [ret, [nil]]
                            ]
                        ],
                        [
                            'let',
                            [[bp, ptr, ['i64->ptr', blk]]],
                            [store, i64, bp, 0, 0],
                            [store, i64, bp, 8, fn_p],
                            [store, i64, bp, 16, ar],
                            [store, i64, bp, 24, nenv],
                            [store, i64, bp, 32, env_msg],
                            [store, i64, bp, 40, 0],
                            [store, i64, bp, 48, ['tc-load', base]],
                            [store, i64, bp, 56, 2],
                            [store, i64, bp, 64, 0],
                            [store, i64, bp, 72, 0]
                        ],
                        [
                            'let',
                            [
                                [wreg, i64, [call, "rt_w1s_fut_weak_reg", ['-', ['val->i64', fval], 5], blk, 0]],
                                [flk, i64, ['sym-addr', "rt_pool_fut_lock"]],
                                [pushed, i64, 0]
                            ],
                            [
                                'if',
                                ['!=', wreg, 0],
                                [
                                    progn,
                                    ['call-void', "rt_spin_lock", flk],
                                    ['call-void', "rt_w2p_tc_lock_set", 32],
                                    [
                                        'let',
                                        [[ring, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_ring"]], 0]]],
                                        [
                                            'if',
                                            ['==', ring, 0],
                                            [
                                                progn,
                                                ['set!', ring, [call, "rt_perm_alloc", 2048]],
                                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_ring"]], 0, ring]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['!=', ring, 0],
                                            [
                                                'let*',
                                                [
                                                    [hd, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_head"]], 0]],
                                                    [tl, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_tail"]], 0]]
                                                ],
                                                [
                                                    'if',
                                                    ['<', ['-', tl, hd], 256],
                                                    [
                                                        progn,
                                                        [storex, i64, ['i64->ptr', ring], ['and', tl, 255], 8, 0, blk],
                                                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_tail"]], 0, ['+', tl, 1]],
                                                        ['set!', pushed, 1]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['call-void', "rt_w2p_tc_lock_clr", 32],
                                    ['call-void', "rt_spin_unlock", flk]
                                ]
                            ],
                            [
                                'if',
                                ['!=', pushed, 0],
                                [
                                    progn,
                                    ['store-rel', i64, ['i64->ptr', ['-', ['val->i64', fval], 5]], 16, blk],
                                    [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_wake_seq"]], 0, 1],
                                    ['sys-void', futex, ['sym-addr', "rt_pool_wake_seq"], 129, 1, 0, 0, 0],
                                    [ret, fval]
                                ],
                                [
                                    progn,
                                    ['if', ['!=', wreg, 0], ['call-void', "rt_w1s_fut_weak_unreg", blk]],
                                    [store, i64, ['i64->ptr', blk], 8, ['if', ['==', ['arch-id'], 1], 16384, 4096]],
                                    [store, i64, ['i64->ptr', blk], 16, 0],
                                    ['call-void', "rt_w2p_msg_free", blk],
                                    ['if', ['!=', env_msg, 0], ['call-void', "rt_w2p_msg_free", env_msg]],
                                    [
                                        'let',
                                        [[fp, i64, ['-', ['val->i64', fval], 5]]],
                                        ['call-void', "rt_rem_slot", ['+', fp, 8], ['val->i64', thunk]],
                                        ['store-rel', i64, ['i64->ptr', fp], 16, 1],
                                        [ret, fval]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_futurep",
            [[x, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', x]]],
                ['if', ['!=', ['and', w, 7], 5], [ret, [nil]]],
                ['if', ['==', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 176], [ret, [true]]],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_w2p_fut_can_cache",
            [[fobj, i64], [blk, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tc, i64, ['tc-load', base]]],
                ['if', ['!=', ['tc-load', 'arena-depth'], 0], [ret, 0]],
                ['if', ['!=', [load, i64, ['i64->ptr', ['+', tc, 69632]], 0], 0], [ret, 0]],
                [
                    'if',
                    [
                        'and',
                        ['!=', blk, 0],
                        [
                            'or',
                            ['!=', [load, i64, ['i64->ptr', blk], 48], tc],
                            ['!=', ['load-acq', i64, ['i64->ptr', ['+', blk, 64]], 0], 0]
                        ]
                    ],
                    [ret, 0]
                ],
                [
                    'let',
                    [
                        [ns, i64, ['tc-load', 'nursery-start']],
                        [ne, i64, ['tc-load', 'nursery-end']],
                        [os, i64, ['tc-load', 'old-start']],
                        [oe, i64, ['tc-load', 'old-end']]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['and', ['!=', ns, 0], ['u>=', fobj, ns], ['u<', fobj, ne]],
                            ['and', ['!=', os, 0], ['u>=', fobj, os], ['u<', fobj, oe]]
                        ],
                        [ret, 1]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2p_fut_cache_and_free",
            [[fut, val], [res, val], [blk, i64], [is_err, i64]],
            '->',
            [val],
            [
                'let',
                [[fobj0, i64, ['-', ['val->i64', fut], 5]]],
                ['if', ['==', [call, "rt_w2p_fut_can_cache", fobj0, blk], 0], [ret, res]],
                [
                    'let',
                    [[flk, i64, ['sym-addr', "rt_pool_fut_lock"]], [freed, i64, 0]],
                    ['call-void', "rt_spin_lock", flk],
                    ['call-void', "rt_w2p_tc_lock_set", 32],
                    [
                        'let',
                        [[fobj, i64, ['-', ['val->i64', fut], 5]]],
                        [
                            'if',
                            [
                                'and',
                                ['==', ['load-acq', i64, ['i64->ptr', fobj], 16], blk],
                                ['==', ['load-acq', i64, ['i64->ptr', ['+', blk, 64]], 0], 0]
                            ],
                            [
                                progn,
                                ['call-void', "rt_rem_slot", ['+', fobj, 8], ['val->i64', res]],
                                ['store-rel', i64, ['i64->ptr', fobj], 16, ['if', ['==', is_err, 0], 0, 2]],
                                ['set!', freed, 1]
                            ]
                        ]
                    ],
                    ['call-void', "rt_w2p_tc_lock_clr", 32],
                    ['call-void', "rt_spin_unlock", flk],
                    [
                        'if',
                        ['!=', freed, 0],
                        [progn, ['call-void', "rt_w1s_fut_weak_unreg", blk], ['call-void', "rt_w2p_fut_release_blk", blk]]
                    ],
                    [ret, res]
                ]
            ]
        ],
        [
            routine,
            "rt_b_force",
            [[fut, val]],
            '->',
            [val],
            ['call-void', "rt_w2p_fut_drain_dead", ['tc-load', base]],
            [
                'let',
                [[w, i64, ['val->i64', fut]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', w, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 176]
                    ],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_not_fut"]], [ret, [nil]]]
                ],
                [
                    'let',
                    [[st, i64, ['load-acq', i64, ['i64->ptr', ['-', w, 5]], 16]]],
                    ['if', ['==', st, 0], [ret, [load, val, ['i64->ptr', ['-', w, 5]], 8]]],
                    [
                        'if',
                        ['==', st, 2],
                        [
                            'let',
                            [[av, ptr, [alloca, 8]]],
                            [store, val, av, 0, [load, val, ['i64->ptr', ['-', w, 5]], 8]],
                            ['call-void', "rt_b_error", 1, av],
                            [ret, [nil]]
                        ]
                    ],
                    [
                        'if',
                        ['==', st, 1],
                        [
                            'let*',
                            [
                                [th, val, [load, val, ['i64->ptr', ['-', w, 5]], 8]],
                                [rv, val, [call, "rt_call_clo_task", th, 0, 0]],
                                [fobj0, i64, ['-', ['val->i64', fut], 5]]
                            ],
                            [
                                'if',
                                ['!=', [call, "rt_w2p_fut_can_cache", fobj0, 0], 0],
                                [
                                    'let',
                                    [[flk, i64, ['sym-addr', "rt_pool_fut_lock"]]],
                                    ['call-void', "rt_spin_lock", flk],
                                    ['call-void', "rt_w2p_tc_lock_set", 32],
                                    [
                                        'let',
                                        [[fobj, i64, ['-', ['val->i64', fut], 5]]],
                                        [
                                            'if',
                                            ['==', ['load-acq', i64, ['i64->ptr', fobj], 16], 1],
                                            [
                                                progn,
                                                ['call-void', "rt_rem_slot", ['+', fobj, 8], ['val->i64', rv]],
                                                ['store-rel', i64, ['i64->ptr', fobj], 16, 0]
                                            ]
                                        ]
                                    ],
                                    ['call-void', "rt_w2p_tc_lock_clr", 32],
                                    ['call-void', "rt_spin_unlock", flk]
                                ]
                            ],
                            [ret, rv]
                        ]
                    ],
                    [
                        'let*',
                        [[blk, i64, st], [bst, i64, ['load-acq', i64, ['i64->ptr', blk], 0]]],
                        [
                            'if',
                            ['==', bst, 0],
                            [
                                progn,
                                [
                                    'if',
                                    ['==', ['tc-load', sandbox], 2],
                                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_sb_fut"]], [ret, [nil]]]
                                ],
                                [
                                    'let-mv',
                                    [[old, i64], [ok, b1]],
                                    [cas, i64, ['i64->ptr', blk], 0, 0, 1],
                                    [
                                        'if',
                                        ok,
                                        [
                                            'let',
                                            [[saved_sb, i64, ['tc-load', sandbox]], [rv, val, [nil]]],
                                            [xadd, i64, ['i64->ptr', ['+', blk, 56]], 0, 1],
                                            [
                                                'if',
                                                ['==', saved_sb, 3],
                                                [
                                                    'let*',
                                                    [[tc, i64, ['tc-load', base]], [prev_blk, i64, [load, i64, ['i64->ptr', ['+', tc, 69696]], 0]]],
                                                    [store, i64, ['i64->ptr', blk], 72, prev_blk],
                                                    [store, i64, ['i64->ptr', ['+', tc, 69696]], 0, blk],
                                                    ['set!', rv, [call, "rt_w2p_exec_future_inline_try", blk, prev_blk]]
                                                ],
                                                [
                                                    progn,
                                                    ['tc-store', sandbox, 0],
                                                    ['set!', rv, [call, "rt_pool_exec_future", blk]],
                                                    ['tc-store', sandbox, saved_sb]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['==', ['load-acq', i64, ['i64->ptr', blk], 0], 3],
                                                [
                                                    'let*',
                                                    [
                                                        [err_v, val, [call, "rt_w2p_pool_dec_out", ['load-acq', i64, ['i64->ptr', blk], 40], 1]],
                                                        [
                                                            emsg,
                                                            val,
                                                            ['if', ['==', ['and', ['val->i64', err_v], 7], 2], err_v, [call, "rt_b_format_sexp", err_v]]
                                                        ]
                                                    ],
                                                    [call, "rt_w2p_fut_cache_and_free", fut, emsg, blk, 1],
                                                    [
                                                        'let',
                                                        [[av, ptr, [alloca, 8]]],
                                                        [store, val, av, 0, emsg],
                                                        ['call-void', "rt_b_error", 1, av],
                                                        [ret, [nil]]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'let',
                                                [[dv, val, [call, "rt_w2p_pool_dec_out", ['load-acq', i64, ['i64->ptr', blk], 40], 1]]],
                                                [tailcall, "rt_w2p_fut_cache_and_free", fut, dv, blk, 0]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            while,
                            ['==', 1, 1],
                            ['set!', bst, ['load-acq', i64, ['i64->ptr', blk], 0]],
                            ['if', ['or', ['==', bst, 2], ['==', bst, 3]], [break]],
                            [
                                'if',
                                ['==', ['tc-load', sandbox], 2],
                                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_sb_fut"]], [ret, [nil]]]
                            ],
                            ['sys-void', futex, blk, 128, bst, 0, 0, 0]
                        ],
                        [
                            'let',
                            [[enc, i64, ['load-acq', i64, ['i64->ptr', blk], 40]]],
                            [
                                'if',
                                ['==', bst, 2],
                                [
                                    'let',
                                    [[dv, val, [call, "rt_w2p_pool_dec_out", enc, 1]]],
                                    [tailcall, "rt_w2p_fut_cache_and_free", fut, dv, blk, 0]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [err_msg, val, [call, "rt_w2p_pool_dec_out", enc, 1]],
                                    [
                                        emsg,
                                        val,
                                        ['if', ['==', ['and', ['val->i64', err_msg], 7], 2], err_msg, [call, "rt_b_format_sexp", err_msg]]
                                    ]
                                ],
                                [call, "rt_w2p_fut_cache_and_free", fut, emsg, blk, 1],
                                [
                                    'let',
                                    [[av, ptr, [alloca, 8]]],
                                    [store, val, av, 0, emsg],
                                    ['call-void', "rt_b_error", 1, av],
                                    [ret, [nil]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Returns Wave 2 Parallel actor PID/mailbox/stash primitives, cell-free capture freezing,
%% spawn/send/recv/recv-timeout, and actor exit monitor notification routines.
xa_air_rt_w2p_actor_routines() ->
    [
        [
            routine,
            "rt_w2p_mon_alloc",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "rt_mon_fl_lock"]],
                    [fl, ptr, ['i64->ptr', ['sym-addr', "rt_mon_freelist"]]]
                ],
                ['call-void', "rt_spin_lock", lk],
                [
                    'let',
                    [[n, i64, [load, i64, fl, 0]]],
                    [
                        'if',
                        ['!=', n, 0],
                        [
                            progn,
                            [store, i64, fl, 0, [load, i64, ['i64->ptr', n], 8]],
                            ['call-void', "rt_spin_unlock", lk],
                            [ret, n]
                        ]
                    ]
                ],
                ['call-void', "rt_spin_unlock", lk],
                [ret, [call, "rt_perm_alloc", 16]]
            ]
        ],
        [
            routine,
            "rt_w2p_mon_free",
            [[n, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', n, 0], [ret]],
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "rt_mon_fl_lock"]],
                    [fl, ptr, ['i64->ptr', ['sym-addr', "rt_mon_freelist"]]]
                ],
                ['call-void', "rt_spin_lock", lk],
                [store, i64, ['i64->ptr', n], 8, [load, i64, fl, 0]],
                [store, i64, fl, 0, n],
                ['call-void', "rt_spin_unlock", lk]
            ]
        ],
        [
            routine,
            "rt_w2p_actor_ensure_self",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [cur_act, i64, [load, i64, ['i64->ptr', ['+', tc, 264]], 0]]],
                ['if', ['!=', cur_act, 0], [ret, cur_act]],
                [
                    'let',
                    [
                        [tk, i64, ['tc-load', 'thread-kind']],
                        [nid, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]],
                        [lid, i64, 0]
                    ],
                    ['set!', lid, ['and', tk, 4294967295]],
                    [
                        'if',
                        ['==', lid, 0],
                        [
                            progn,
                            ['set!', lid, ['if', ['!=', ['tc-load', 'non-main'], 0], [call, "rt_w2p_alloc_local_id"], 1]],
                            ['tc-store', 'thread-kind', ['or', [shl, nid, 32], lid]]
                        ]
                    ],
                    [
                        'let',
                        [[act, i64, [call, "rt_perm_alloc", 120]]],
                        ['if', ['==', act, 0], [progn, ['call-void', "rt_gc_oom"], [ret, 0]]],
                        [memset, ['i64->ptr', act], [trunc, i8, 0], 120],
                        [store, i64, ['i64->ptr', act], 0, lid],
                        ['store-rel', i64, ['i64->ptr', act], 40, 1],
                        [
                            'let*',
                            [
                                [alk, i64, ['sym-addr', "rt_actor_lock"]],
                                [bkt, i64, ['and', lid, 1023]],
                                [slot, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_actor_buckets"], [shl, bkt, 3]]]]
                            ],
                            ['call-void', "rt_spin_lock", alk],
                            [store, i64, ['i64->ptr', act], 8, [load, i64, slot, 0]],
                            ['store-rel', i64, slot, 0, act],
                            ['call-void', "rt_spin_unlock", alk]
                        ],
                        [store, i64, ['i64->ptr', ['+', tc, 264]], 0, act],
                        [ret, act]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_actor_lookup",
            [[local_id, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[lid, i64, ['and', local_id, 4294967295]], [cur, i64, 0]],
                [
                    impl,
                    [
                        'x86-64',
                        [
                            'set!',
                            cur,
                            [loadx, i64, ['i64->ptr', ['sym-addr', "rt_actor_buckets"]], ['and', lid, 1023], 8, 0]
                        ]
                    ],
                    [
                        portable,
                        [
                            'set!',
                            cur,
                            [
                                'load-acq',
                                i64,
                                ['i64->ptr', ['+', ['sym-addr', "rt_actor_buckets"], [shl, ['and', lid, 1023], 3]]],
                                0
                            ]
                        ]
                    ]
                ],
                [
                    while,
                    ['!=', cur, 0],
                    ['if', ['==', [load, i64, ['i64->ptr', cur], 0], lid], [ret, cur]],
                    ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 8]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2p_actor_unlink",
            [[act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [lid, i64, ['and', [load, i64, ['i64->ptr', act], 0], 4294967295]],
                    [alk, i64, ['sym-addr', "rt_actor_lock"]],
                    [bkt, i64, ['and', lid, 1023]],
                    [slot, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_actor_buckets"], [shl, bkt, 3]]]]
                ],
                ['call-void', "rt_spin_lock", alk],
                [
                    'let',
                    [[cur, i64, [load, i64, slot, 0]], [prev, i64, 0]],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', cur], 8]]],
                            [
                                'if',
                                ['==', cur, act],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['==', prev, 0],
                                        ['store-rel', i64, slot, 0, nxt],
                                        ['store-rel', i64, ['i64->ptr', prev], 8, nxt]
                                    ],
                                    [break]
                                ]
                            ],
                            ['set!', prev, cur],
                            ['set!', cur, nxt]
                        ]
                    ]
                ],
                ['call-void', "rt_spin_unlock", alk]
            ]
        ],
        [
            routine,
            "rt_w2p_actor_push_msg",
            [[act, i64], [msg, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[ap, ptr, ['i64->ptr', act]], [mp, ptr, ['i64->ptr', msg]]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[hd, i64, ['load-acq', i64, ap, 16]]],
                        ['if', ['==', hd, 1], [progn, ['call-void', "rt_w2p_msg_free", msg], [ret]]],
                        [store, i64, mp, 0, hd],
                        ['let-mv', [[old, i64], [ok, b1]], [cas, i64, ap, 16, hd, msg], ['if', ok, [break]]]
                    ]
                ],
                [
                    'if',
                    ['!=', ['and', [xadd, i64, ap, 32, 2], 1], 0],
                    ['sys-void', futex, ['+', act, 32], 129, 1, 0, 0, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_actor_send_if_alive",
            [[act, i64], [msg, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[ap, ptr, ['i64->ptr', act]], [mp, ptr, ['i64->ptr', msg]]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[hd, i64, ['load-acq', i64, ap, 16]]],
                        ['if', ['==', hd, 1], [ret, 0]],
                        [store, i64, mp, 0, hd],
                        ['let-mv', [[old, i64], [ok, b1]], [cas, i64, ap, 16, hd, msg], ['if', ok, [break]]]
                    ]
                ],
                [
                    'if',
                    ['!=', ['and', [xadd, i64, ap, 32, 2], 1], 0],
                    ['sys-void', futex, ['+', act, 32], 129, 1, 0, 0, 0]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_w2p_actor_drain_lifo",
            [[act, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[ap, ptr, ['i64->ptr', act]], [cur, i64, [xchg, i64, ap, 16, 0]]],
                ['if', ['==', cur, 0], [ret, 0]],
                [
                    'let',
                    [[rev, i64, 0]],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                            [store, i64, ['i64->ptr', cur], 0, rev],
                            ['set!', rev, cur],
                            ['set!', cur, nxt]
                        ]
                    ],
                    [store, i64, ap, 24, rev],
                    [ret, rev]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_cap_copy_one",
            [
                [vw, i64],
                [ns, i64],
                [hp, i64],
                [os, i64],
                [ob, i64],
                [n_used, i64],
                [memo_base, i64],
                [bump_slot, i64],
                [dst_tc, i64]
            ],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tg, i64, ['and', vw, 7]]],
                ['if', ['or', ['==', tg, 0], ['==', vw, 7]], [ret, vw]],
                [
                    'let',
                    [[obj, i64, ['-', vw, tg]], [midx, i64, -1]],
                    [
                        'if',
                        ['and', ['!=', ns, 0], ['u>=', obj, ns], ['u<', obj, hp]],
                        ['set!', midx, [shr, ['-', obj, ns], 3]],
                        [
                            'if',
                            ['and', ['!=', os, 0], ['u>=', obj, os], ['u<', obj, ob]],
                            ['set!', midx, ['+', [shr, n_used, 3], [shr, ['-', obj, os], 3]]]
                        ]
                    ],
                    [
                        'if',
                        ['<', midx, 0],
                        [
                            progn,
                            [
                                'if',
                                ['and', ['==', tg, 5], ['==', ['and', [load, i64, ['i64->ptr', obj], 0], 248], 40]],
                                [ret, -1]
                            ],
                            [
                                'if',
                                ['and', ['==', tg, 2], ['==', ['and', [load, i64, ['i64->ptr', obj], 0], 248], 144]],
                                ['if', ['==', [call, "rt_w2p_sbin_register_tc", dst_tc, ['-', obj, 16]], 0], [ret, -1]]
                            ],
                            [
                                'if',
                                ['and', ['==', tg, 5], ['==', ['and', [load, i64, ['i64->ptr', obj], 0], 248], 176]],
                                [
                                    'let',
                                    [[pend, i64, ['load-acq', i64, ['i64->ptr', obj], 16]]],
                                    [
                                        'if',
                                        ['and', ['!=', pend, 0], ['!=', pend, 1], ['!=', pend, 2]],
                                        ['store-rel', i64, ['i64->ptr', ['+', pend, 64]], 0, 1]
                                    ]
                                ]
                            ],
                            [ret, vw]
                        ]
                    ],
                    [
                        'let*',
                        [[mp, ptr, ['i64->ptr', ['+', memo_base, [shl, midx, 3]]]], [cached, i64, [load, i64, mp, 0]]],
                        ['if', ['!=', cached, 0], [ret, cached]],
                        [
                            'let*',
                            [
                                [hdr, i64, [load, i64, ['i64->ptr', obj], 0]],
                                [sub, i64, ['and', hdr, 248]],
                                [totb, i64, [shr, hdr, 8]]
                            ],
                            ['if', ['and', ['==', tg, 5], ['==', sub, 40]], [ret, -1]],
                            [
                                'if',
                                ['and', ['==', tg, 5], ['==', sub, 176]],
                                [
                                    'let',
                                    [[pend, i64, ['load-acq', i64, ['i64->ptr', obj], 16]]],
                                    [
                                        'if',
                                        ['and', ['!=', pend, 0], ['!=', pend, 1], ['!=', pend, 2]],
                                        ['store-rel', i64, ['i64->ptr', ['+', pend, 64]], 0, 1]
                                    ]
                                ]
                            ],
                            [
                                'let*',
                                [[bp, ptr, ['i64->ptr', bump_slot]], [dst, i64, [load, i64, bp, 0]], [nv, i64, ['or', dst, tg]]],
                                [store, i64, bp, 0, ['+', dst, totb]],
                                [store, i64, mp, 0, nv],
                                [memcpy, ['i64->ptr', dst], ['i64->ptr', obj], totb],
                                [
                                    'if',
                                    ['and', ['==', tg, 5], ['==', sub, 176]],
                                    [
                                        'let',
                                        [[pend2, i64, ['load-acq', i64, ['i64->ptr', dst], 16]]],
                                        [
                                            'if',
                                            ['and', ['!=', pend2, 0], ['!=', pend2, 1], ['!=', pend2, 2]],
                                            [
                                                'if',
                                                ['==', [call, "rt_w1s_fut_weak_reg_tc", dst_tc, dst, pend2, 0], 0],
                                                [ret, -1],
                                                [xadd, i64, ['i64->ptr', ['+', pend2, 56]], 0, 1]
                                            ]
                                        ]
                                    ]
                                ],
                                [ret, nv]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_copy_capture",
            [[clo, val], [dst_tc, i64]],
            '->',
            [val, i64, i64, i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [cw, i64, ['val->i64', clo]],
                    [cobj, i64, ['-', cw, 4]],
                    [ns, i64, ['tc-load', 'nursery-start']],
                    [hp, i64, ['hp-get']],
                    [os, i64, ['tc-load', 'old-start']],
                    [ob, i64, ['tc-load', 'old-bump']],
                    [in_n, b1, ['and', ['!=', ns, 0], ['u>=', cobj, ns], ['u<', cobj, hp]]],
                    [in_o, b1, ['and', ['!=', os, 0], ['u>=', cobj, os], ['u<', cobj, ob]]]
                ],
                ['if', ['not', ['or', in_n, in_o]], [ret, clo, 0, 0, 0]],
                [
                    'let*',
                    [
                        [
                            n_used,
                            i64,
                            ['if', ['and', ['!=', ns, 0], ['u>', hp, ns]], ['and', ['+', ['-', hp, ns], 7], -8], 0]
                        ],
                        [
                            o_used,
                            i64,
                            ['if', ['and', ['!=', os, 0], ['u>', ob, os]], ['and', ['+', ['-', ob, os], 7], -8], 0]
                        ],
                        [pgz, i64, ['if', ['==', ['arch-id'], 1], 16384, 4096]],
                        [
                            cap_sz0,
                            i64,
                            [
                                'if',
                                ['==', ['arch-id'], 1],
                                ['and', ['+', ['+', n_used, o_used], 16383], -16384],
                                ['and', ['+', ['+', n_used, o_used], 4095], -4096]
                            ]
                        ],
                        [cap_sz, i64, ['if', ['u<', cap_sz0, pgz], pgz, cap_sz0]],
                        [tot_map, i64, [shl, cap_sz, 1]],
                        [m, i64, [sys, mmap, 0, tot_map, 3, 34, -1, 0]]
                    ],
                    ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, [nil], -1, 0, 0]],
                    [
                        'let*',
                        [[memo_base, i64, ['+', m, cap_sz]], [bump_slot, i64, ['ptr->i64', [alloca, 8]]]],
                        [store, i64, ['i64->ptr', bump_slot], 0, m],
                        [
                            'let',
                            [[ncw, i64, [call, "rt_w2p_cap_copy_one", cw, ns, hp, os, ob, n_used, memo_base, bump_slot, dst_tc]]],
                            ['if', ['==', ncw, -1], [progn, ['sys-void', munmap, m, tot_map], [ret, [nil], -1, 0, 0]]],
                            [
                                'let',
                                [[scan, i64, m]],
                                [
                                    while,
                                    ['u<', scan, [load, i64, ['i64->ptr', bump_slot], 0]],
                                    [
                                        'let*',
                                        [
                                            [hdr, i64, [load, i64, ['i64->ptr', scan], 0]],
                                            [sub, i64, ['and', hdr, 248]],
                                            [totb, i64, [shr, hdr, 8]],
                                            [sbeg, i64, 0],
                                            [send, i64, 0]
                                        ],
                                        [
                                            'if',
                                            ['==', sub, 8],
                                            [progn, ['set!', sbeg, ['+', scan, 8]], ['set!', send, ['+', scan, 24]]],
                                            [
                                                'if',
                                                ['or', ['==', sub, 24], ['==', sub, 120], ['==', sub, 152], ['==', sub, 176], ['==', sub, 200]],
                                                [progn, ['set!', sbeg, ['+', scan, 8]], ['set!', send, ['+', scan, 16]]],
                                                [
                                                    'if',
                                                    ['==', sub, 168],
                                                    [progn, ['set!', sbeg, ['+', scan, 16]], ['set!', send, ['+', scan, 24]]],
                                                    [
                                                        'if',
                                                        ['==', sub, 32],
                                                        [progn, ['set!', sbeg, ['+', scan, 32]], ['set!', send, ['+', scan, totb]]],
                                                        [
                                                            'if',
                                                            ['or', ['==', sub, 104], ['==', sub, 232]],
                                                            [progn, ['set!', sbeg, ['+', scan, 16]], ['set!', send, ['+', scan, totb]]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            'let',
                                            [[p, i64, sbeg]],
                                            [
                                                while,
                                                ['u<', p, send],
                                                [
                                                    'let*',
                                                    [
                                                        [ov, i64, [load, i64, ['i64->ptr', p], 0]],
                                                        [nv, i64, [call, "rt_w2p_cap_copy_one", ov, ns, hp, os, ob, n_used, memo_base, bump_slot, dst_tc]]
                                                    ],
                                                    ['if', ['==', nv, -1], [progn, ['sys-void', munmap, m, tot_map], [ret, [nil], -1, 0, 0]]],
                                                    [store, i64, ['i64->ptr', p], 0, nv]
                                                ],
                                                ['set!', p, ['+', p, 8]]
                                            ]
                                        ],
                                        ['set!', scan, ['+', scan, totb]]
                                    ]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [final_bump, i64, [load, i64, ['i64->ptr', bump_slot], 0]],
                                    [
                                        keep_end,
                                        i64,
                                        [
                                            '+',
                                            m,
                                            [
                                                'if',
                                                ['==', ['arch-id'], 1],
                                                ['and', ['+', ['-', final_bump, m], 16383], -16384],
                                                ['and', ['+', ['-', final_bump, m], 4095], -4096]
                                            ]
                                        ]
                                    ],
                                    [unmap_beg, i64, keep_end],
                                    [unmap_sz, i64, ['-', ['+', m, tot_map], unmap_beg]]
                                ],
                                ['if', ['>', unmap_sz, 0], ['sys-void', munmap, unmap_beg, unmap_sz]],
                                [ret, ['i64->val', ncw], m, final_bump, keep_end]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_make_pid",
            [[node, val], [local, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'let',
                [[wn, i64, ['val->i64', node]], [wl, i64, ['val->i64', local]]],
                [
                    'if',
                    ['or', ['!=', ['and', wn, 7], 0], ['!=', ['and', wl, 7], 0]],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_pid_rng"]], [ret, [nil]]]
                ],
                [
                    'let',
                    [[ni, i64, [sar, wn, 3]], [li, i64, [sar, wl, 3]]],
                    [
                        'if',
                        ['or', ['<', ni, 0], ['u>', ni, 4294967295], ['<', li, 0], ['u>', li, 4294967295]],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_pid_rng"]], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [[raw, i64, ['or', [shl, ni, 32], ['and', li, 4294967295]]], [p, i64, [call, "rt_alloc", 16]]],
                        [store, i64, ['i64->ptr', p], 0, 4168],
                        [store, i64, ['i64->ptr', p], 8, raw],
                        [ret, ['i64->val', ['or', p, 5]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_pidp",
            [[x, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', x]]],
                ['if', ['!=', ['and', w, 7], 5], [ret, [nil]]],
                ['if', ['==', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 72], [ret, [true]]],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_b_self",
            nil,
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [call, "rt_w2p_actor_ensure_self"],
            [
                'let*',
                [
                    [nid, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]],
                    [lid, i64, ['and', ['tc-load', 'thread-kind'], 4294967295]],
                    [raw, i64, ['or', [shl, nid, 32], lid]],
                    [p, i64, [call, "rt_alloc", 16]]
                ],
                [store, i64, ['i64->ptr', p], 0, 4168],
                [store, i64, ['i64->ptr', p], 8, raw],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ],
        [
            routine,
            "rt_w2p_actor_exit_cleanup",
            [[act, i64], [err_flag, i64]],
            '->',
            nil,
            ['call-void', "rt_w2p_actor_unlink", act],
            [
                'let',
                [[mlk, i64, ['+', act, 48]], [mons, i64, 0]],
                ['call-void', "rt_spin_lock", mlk],
                ['store-rel', i64, ['i64->ptr', act], 40, 0],
                ['set!', mons, [load, i64, ['i64->ptr', act], 56]],
                [store, i64, ['i64->ptr', act], 56, 0],
                ['call-void', "rt_spin_unlock", mlk],
                [
                    'let',
                    [[pend_amsg, i64, [load, i64, ['i64->ptr', act], 88]]],
                    [
                        'if',
                        ['!=', pend_amsg, 0],
                        [progn, [store, i64, ['i64->ptr', act], 88, 0], ['call-void', "rt_w2p_msg_free", pend_amsg]]
                    ]
                ],
                [
                    'let',
                    [[fcur, i64, [load, i64, ['i64->ptr', act], 24]]],
                    [store, i64, ['i64->ptr', act], 24, 0],
                    [
                        while,
                        ['!=', fcur, 0],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', fcur], 0]]],
                            ['call-void', "rt_w2p_msg_free", fcur],
                            ['set!', fcur, nxt]
                        ]
                    ]
                ],
                [
                    'let',
                    [[lcur, i64, [xchg, i64, ['i64->ptr', act], 16, 1]]],
                    [
                        while,
                        ['and', ['!=', lcur, 0], ['!=', lcur, 1]],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', lcur], 0]]],
                            ['call-void', "rt_w2p_msg_free", lcur],
                            ['set!', lcur, nxt]
                        ]
                    ]
                ],
                ['call-void', "rt_w2p_sbin_release_all", 1],
                [
                    'let',
                    [[tc, i64, ['tc-load', base]]],
                    ['call-void', "rt_w1s_fut_weak_release_all", tc, 0],
                    ['call-void', "rt_w2p_fut_drain_dead", tc],
                    ['call-void', "rt_w1s_fut_weak_unmap_tab", tc]
                ],
                [
                    'if',
                    ['!=', mons, 0],
                    [
                        'let*',
                        [
                            [nid, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]],
                            [lid, i64, ['and', [load, i64, ['i64->ptr', act], 0], 4294967295]],
                            [raw_pid, i64, ['or', [shl, nid, 32], lid]],
                            [mc, i64, mons]
                        ],
                        [
                            while,
                            ['!=', mc, 0],
                            [
                                'let',
                                [[wid, i64, [load, i64, ['i64->ptr', mc], 0]], [nxt, i64, [load, i64, ['i64->ptr', mc], 8]]],
                                ['call-void', "rt_w2p_mon_free", mc],
                                [
                                    'let',
                                    [[wact, i64, [call, "rt_w2p_actor_lookup", wid]]],
                                    [
                                        'if',
                                        ['and', ['!=', wact, 0], ['!=', ['load-acq', i64, ['i64->ptr', wact], 40], 0]],
                                        [
                                            'let',
                                            [[enc, i64, [call, "rt_w2p_msg_alloc", 0]]],
                                            [
                                                'if',
                                                ['!=', enc, 0],
                                                [
                                                    'let',
                                                    [[p, ptr, ['i64->ptr', ['+', enc, 24]]], [plen, i64, 33]],
                                                    [store, i8, p, 0, [trunc, i8, 5]],
                                                    [store, i8, p, 1, [trunc, i8, 4]],
                                                    [store, i32, p, 2, [trunc, i32, 4]],
                                                    [store, i8, p, 6, [trunc, i8, 100]],
                                                    [store, i8, p, 7, [trunc, i8, 111]],
                                                    [store, i8, p, 8, [trunc, i8, 119]],
                                                    [store, i8, p, 9, [trunc, i8, 110]],
                                                    [store, i8, p, 10, [trunc, i8, 5]],
                                                    [store, i8, p, 11, [trunc, i8, 8]],
                                                    [store, i64, p, 12, raw_pid],
                                                    [store, i8, p, 20, [trunc, i8, 5]],
                                                    [store, i8, p, 21, [trunc, i8, 4]],
                                                    [
                                                        'if',
                                                        ['==', err_flag, 0],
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
                                                    ],
                                                    [store, i64, ['i64->ptr', enc], 16, plen],
                                                    [
                                                        'if',
                                                        ['==', [call, "rt_w2p_actor_send_if_alive", wact, enc], 0],
                                                        ['call-void', "rt_w2p_msg_free", enc]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                ['set!', mc, nxt]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_actor_child_entry",
            [[act, i64]],
            '->',
            nil,
            [
                'let',
                [[tc, i64, ['tc-load', base]]],
                [store, i64, ['i64->ptr', ['+', tc, 264]], 0, act],
                [impl, [static, [progn]], [linux, ['call-void', "rt_lib_thr_key_set", tc]]],
                [
                    'let*',
                    [
                        [wclo, val, [call, "rt_alloc_clo", ['sym-addr', "rt_w2p_apply_list_entry"], 0, 0, [nil]]],
                        [res, val, ['call-rt', "rt_b_xa_try", wclo]]
                    ],
                    [store, i64, ['i64->ptr', ['+', ['tc-load', base], 63392]], 0, 0],
                    [store, i64, ['i64->ptr', act], 96, 0],
                    [
                        'let*',
                        [
                            [tag, val, [load, val, ['i64->ptr', ['-', ['val->i64', res], 5]], 16]],
                            [is_err, i64, ['if', ['!=', [call, "rt_w2p_is_ok_sym", tag], 0], 0, 1]],
                            [tc1, i64, ['tc-load', base]]
                        ],
                        [
                            'if',
                            ['==', [load, i64, ['i64->ptr', ['+', tc1, 69632]], 0], 0],
                            [
                                'let',
                                [
                                    [ns, i64, ['tc-load', 'nursery-start']],
                                    [nsz, i64, ['tc-load', 'nursery-size']],
                                    [os, i64, ['tc-load', 'old-start']],
                                    [oe, i64, ['tc-load', 'old-end']],
                                    [alt_s, i64, ['tc-load', 'old-alt-start']],
                                    [alt_e, i64, ['tc-load', 'old-alt-end']],
                                    [rb, i64, ['tc-load', 'remset-buf']],
                                    [rc, i64, ['tc-load', 'remset-cap']]
                                ],
                                ['hp-set', 0],
                                ['hl-set', 0],
                                ['tc-store', 'nursery-start', 0],
                                ['tc-store', 'nursery-end', 0],
                                ['tc-store', 'nursery-size', 0],
                                ['tc-store', 'old-start', 0],
                                ['tc-store', 'old-end', 0],
                                ['tc-store', 'old-bump', 0],
                                ['tc-store', 'old-alt-start', 0],
                                ['tc-store', 'old-alt-end', 0],
                                ['tc-store', 'remset-buf', 0],
                                ['tc-store', 'remset-count', 0],
                                ['tc-store', 'remset-cap', 0],
                                ['if', ['and', ['!=', ns, 0], ['>', nsz, 0]], ['sys-void', munmap, ns, nsz]],
                                ['if', ['and', ['!=', os, 0], ['u>', oe, os]], ['sys-void', munmap, os, ['-', oe, os]]],
                                [
                                    'if',
                                    ['and', ['!=', alt_s, 0], ['!=', alt_s, os], ['!=', alt_s, ns], ['u>', alt_e, alt_s]],
                                    ['sys-void', munmap, alt_s, ['-', alt_e, alt_s]]
                                ],
                                ['if', ['and', ['!=', rb, 0], ['>', rc, 0]], ['sys-void', munmap, rb, [shl, rc, 3]]]
                            ]
                        ],
                        ['call-void', "rt_w2p_actor_exit_cleanup", act, is_err]
                    ]
                ]
            ],
            [
                impl,
                [static, [progn]],
                [
                    linux,
                    ['call-void', "rt_ffi_cleanup_unwind", 0],
                    ['call-void', "rt_lib_thr_key_clear", ['tc-load', base]]
                ],
                [apple, ['call-void', "rt_ffi_cleanup_unwind", 0]],
                [android, ['call-void', "rt_ffi_cleanup_unwind", 0]]
            ],
            [
                'let',
                [
                    [sb, i64, [load, i64, ['i64->ptr', act], 64]],
                    [ssz, i64, [load, i64, ['i64->ptr', act], 72]],
                    [tc, i64, ['tc-load', base]],
                    [tid, i64, [call, "rt_pal_thread_handle"]]
                ],
                ['call-void', "rt_w2p_dead_push", sb, ssz, tc, tid]
            ]
        ],
        [
            routine,
            "rt_b_spawn",
            [[fn, val], [args, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]], [ret, [nil]]]
            ],
            [
                'if',
                ['!=', [call, "rt_w2p_in_jit_call_p"], 0],
                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_jit_spawn"]], [ret, [nil]]]
            ],
            [
                'if',
                ['!=', ['and', ['val->i64', fn], 7], 4],
                [progn, ['call-void', "rt_err_notfn"], [ret, [nil]]]
            ],
            [
                'let',
                [[cur, i64, ['val->i64', args]]],
                [
                    while,
                    ['==', ['and', cur, 7], 1],
                    ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]]
                ],
                [
                    'if',
                    ['!=', cur, 7],
                    [progn, ['call-void', "rt_err_expects", [data, "rt_d_w2p_spawn_list"], cur], [ret, [nil]]]
                ]
            ],
            [
                impl,
                [static, [progn]],
                [linux, ['call-void', "rt_lib_stop_check"]],
                [apple, ['call-void', "rt_lib_stop_check"]],
                [android, ['call-void', "rt_lib_stop_check"]]
            ],
            ['call-void', "rt_w2p_reap_dead_threads"],
            ['call-void', "rt_w2p_enter_multicore"],
            [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_ok"]],
            [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_err"]],
            [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_down"]],
            [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_normal"]],
            [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_error"]],
            [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_noproc"]],
            [call, "rt_w2p_actor_ensure_self"],
            [
                'let',
                [[amsg, i64, [call, "rt_wire_encode", args, 256]]],
                [
                    'let',
                    [[lid, i64, [call, "rt_w2p_alloc_local_id"]], [act, i64, [call, "rt_perm_alloc_try", 120]]],
                    [
                        'if',
                        ['==', act, 0],
                        [progn, ['call-void', "rt_w2p_msg_free", amsg], ['call-void', "rt_gc_oom"], [ret, [nil]]]
                    ],
                    [
                        impl,
                        [
                            apple,
                            [
                                'let*',
                                [
                                    [semi, i64, [call, "rt_w2p_semi_sz"]],
                                    [nsz, i64, ['if', ['u>', semi, 2097152], 2097152, semi]],
                                    [tc, i64, [call, "rt_w2p_alloc_thread_tc", lid, 1, nsz, 0, 0, 0, 0]]
                                ],
                                [
                                    'if',
                                    ['==', tc, 0],
                                    [
                                        progn,
                                        ['call-void', "rt_w2p_msg_free", amsg],
                                        ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                                        [ret, [nil]]
                                    ]
                                ],
                                [
                                    'let-mv',
                                    [[c_fn, val], [cap_b, i64], [cap_bump, i64], [cap_e, i64]],
                                    [call, "rt_w2p_copy_capture", fn, tc],
                                    [
                                        'if',
                                        ['<', cap_b, 0],
                                        [
                                            progn,
                                            ['call-void', "rt_w2p_sbin_release_all_tc", tc, 1],
                                            ['call-void', "rt_w1s_fut_weak_release_all", tc, 0],
                                            ['call-void', "rt_w2p_fut_drain_dead", tc],
                                            ['call-void', "rt_w1s_fut_weak_unmap_tab", tc],
                                            [
                                                'let',
                                                [
                                                    [ns0, i64, [load, i64, ['i64->ptr', tc], 16]],
                                                    [rb0, i64, [load, i64, ['i64->ptr', tc], 120]],
                                                    [rc0, i64, [load, i64, ['i64->ptr', tc], 136]]
                                                ],
                                                ['if', ['!=', ns0, 0], ['sys-void', munmap, ns0, nsz]],
                                                ['if', ['and', ['!=', rb0, 0], ['>', rc0, 0]], ['sys-void', munmap, rb0, [shl, rc0, 3]]]
                                            ],
                                            ['sys-void', munmap, tc, 131072],
                                            ['call-void', "rt_w2p_msg_free", amsg],
                                            ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_msg_err"]],
                                            [ret, [nil]]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['>', cap_b, 0],
                                        [
                                            'let',
                                            [[tp, ptr, ['i64->ptr', tc]]],
                                            [store, i64, tp, 40, cap_b],
                                            [store, i64, tp, 48, cap_e],
                                            [store, i64, tp, 56, cap_bump],
                                            [store, i64, tp, 64, 0],
                                            [store, i64, tp, 72, 0]
                                        ]
                                    ],
                                    [
                                        'let',
                                        [[ap, ptr, ['i64->ptr', act]]],
                                        [memset, ap, [trunc, i8, 0], 120],
                                        [store, i64, ap, 0, lid],
                                        ['store-rel', i64, ap, 40, 1],
                                        [store, i64, ap, 64, 0],
                                        [store, i64, ap, 72, 0],
                                        [store, val, ap, 80, c_fn],
                                        [store, i64, ap, 88, amsg],
                                        [store, i64, ap, 96, cap_b],
                                        [store, i64, ap, 104, cap_bump],
                                        [store, i64, ap, 112, cap_e]
                                    ],
                                    [
                                        'let*',
                                        [
                                            [alk, i64, ['sym-addr', "rt_actor_lock"]],
                                            [bkt, i64, ['and', lid, 1023]],
                                            [slot, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_actor_buckets"], [shl, bkt, 3]]]]
                                        ],
                                        ['call-void', "rt_spin_lock", alk],
                                        [store, i64, ['i64->ptr', act], 8, [load, i64, slot, 0]],
                                        ['store-rel', i64, slot, 0, act],
                                        ['call-void', "rt_spin_unlock", alk]
                                    ],
                                    [
                                        'let',
                                        [
                                            [
                                                tid,
                                                i64,
                                                [
                                                    call,
                                                    "rt_pal_thread_spawn_tc_lib",
                                                    ['sym-addr', "rt_w2p_actor_child_entry"],
                                                    act,
                                                    tc,
                                                    ['ptr->i64', [alloca, 8]],
                                                    1
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['<', tid, 0],
                                            [
                                                progn,
                                                ['call-void', "rt_w2p_actor_unlink", act],
                                                ['store-rel', i64, ['i64->ptr', act], 40, 0],
                                                [
                                                    'let',
                                                    [[lcur, i64, [xchg, i64, ['i64->ptr', act], 16, 1]]],
                                                    [
                                                        while,
                                                        ['and', ['!=', lcur, 0], ['!=', lcur, 1]],
                                                        [
                                                            'let',
                                                            [[nxt, i64, [load, i64, ['i64->ptr', lcur], 0]]],
                                                            ['call-void', "rt_w2p_msg_free", lcur],
                                                            ['set!', lcur, nxt]
                                                        ]
                                                    ]
                                                ],
                                                ['call-void', "rt_w2p_sbin_release_all_tc", tc, 1],
                                                ['call-void', "rt_w1s_fut_weak_release_all", tc, 0],
                                                ['call-void', "rt_w2p_fut_drain_dead", tc],
                                                ['call-void', "rt_w1s_fut_weak_unmap_tab", tc],
                                                [
                                                    'let',
                                                    [
                                                        [ns0, i64, [load, i64, ['i64->ptr', tc], 16]],
                                                        [rb0, i64, [load, i64, ['i64->ptr', tc], 120]],
                                                        [rc0, i64, [load, i64, ['i64->ptr', tc], 136]]
                                                    ],
                                                    ['if', ['!=', ns0, 0], ['sys-void', munmap, ns0, nsz]],
                                                    ['if', ['and', ['!=', rb0, 0], ['>', rc0, 0]], ['sys-void', munmap, rb0, [shl, rc0, 3]]]
                                                ],
                                                ['sys-void', munmap, tc, 131072],
                                                ['if', ['>', cap_b, 0], ['sys-void', munmap, cap_b, ['-', cap_e, cap_b]]],
                                                ['call-void', "rt_w2p_msg_free", amsg],
                                                ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                                                [ret, [nil]]
                                            ]
                                        ],
                                        [
                                            'let*',
                                            [
                                                [nid, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]],
                                                [raw, i64, ['or', [shl, nid, 32], ['and', lid, 4294967295]]],
                                                [p, i64, [call, "rt_alloc", 16]]
                                            ],
                                            [store, i64, ['i64->ptr', p], 0, 4168],
                                            [store, i64, ['i64->ptr', p], 8, raw],
                                            [ret, ['i64->val', ['or', p, 5]]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            portable,
                            [
                                'let',
                                [[stk, i64, [sys, mmap, 0, 2097152, 3, 34, -1, 0]]],
                                [
                                    'if',
                                    ['or', ['<=', stk, 0], ['u>', stk, -4096]],
                                    [
                                        progn,
                                        ['call-void', "rt_w2p_msg_free", amsg],
                                        ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                                        [ret, [nil]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['<', [sys, mprotect, stk, 4096, 0], 0],
                                    [
                                        progn,
                                        ['sys-void', munmap, stk, 2097152],
                                        ['call-void', "rt_w2p_msg_free", amsg],
                                        ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                                        [ret, [nil]]
                                    ]
                                ],
                                [
                                    'let*',
                                    [
                                        [semi, i64, [call, "rt_w2p_semi_sz"]],
                                        [nsz, i64, ['if', ['u>', semi, 2097152], 2097152, semi]],
                                        [tc, i64, [call, "rt_w2p_alloc_thread_tc", lid, 1, nsz, ['+', stk, 131072], 0, 0, 0]]
                                    ],
                                    [
                                        'if',
                                        ['==', tc, 0],
                                        [
                                            progn,
                                            ['sys-void', munmap, stk, 2097152],
                                            ['call-void', "rt_w2p_msg_free", amsg],
                                            ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                                            [ret, [nil]]
                                        ]
                                    ],
                                    [
                                        'let-mv',
                                        [[c_fn, val], [cap_b, i64], [cap_bump, i64], [cap_e, i64]],
                                        [call, "rt_w2p_copy_capture", fn, tc],
                                        [
                                            'if',
                                            ['<', cap_b, 0],
                                            [
                                                progn,
                                                ['call-void', "rt_w2p_sbin_release_all_tc", tc, 1],
                                                ['call-void', "rt_w1s_fut_weak_release_all", tc, 0],
                                                ['call-void', "rt_w2p_fut_drain_dead", tc],
                                                ['call-void', "rt_w1s_fut_weak_unmap_tab", tc],
                                                [
                                                    'let',
                                                    [
                                                        [ns0, i64, [load, i64, ['i64->ptr', tc], 16]],
                                                        [rb0, i64, [load, i64, ['i64->ptr', tc], 120]],
                                                        [rc0, i64, [load, i64, ['i64->ptr', tc], 136]]
                                                    ],
                                                    ['if', ['!=', ns0, 0], ['sys-void', munmap, ns0, nsz]],
                                                    ['if', ['and', ['!=', rb0, 0], ['>', rc0, 0]], ['sys-void', munmap, rb0, [shl, rc0, 3]]]
                                                ],
                                                ['sys-void', munmap, tc, 131072],
                                                ['sys-void', munmap, stk, 2097152],
                                                ['call-void', "rt_w2p_msg_free", amsg],
                                                ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_msg_err"]],
                                                [ret, [nil]]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['>', cap_b, 0],
                                            [
                                                'let',
                                                [[tp, ptr, ['i64->ptr', tc]]],
                                                [store, i64, tp, 40, cap_b],
                                                [store, i64, tp, 48, cap_e],
                                                [store, i64, tp, 56, cap_bump],
                                                [store, i64, tp, 64, 0],
                                                [store, i64, tp, 72, 0]
                                            ]
                                        ],
                                        [
                                            'let',
                                            [[ap, ptr, ['i64->ptr', act]]],
                                            [memset, ap, [trunc, i8, 0], 120],
                                            [store, i64, ap, 0, lid],
                                            ['store-rel', i64, ap, 40, 1],
                                            [store, i64, ap, 64, stk],
                                            [store, i64, ap, 72, 2097152],
                                            [store, val, ap, 80, c_fn],
                                            [store, i64, ap, 88, amsg],
                                            [store, i64, ap, 96, cap_b],
                                            [store, i64, ap, 104, cap_bump],
                                            [store, i64, ap, 112, cap_e]
                                        ],
                                        [
                                            'let*',
                                            [
                                                [alk, i64, ['sym-addr', "rt_actor_lock"]],
                                                [bkt, i64, ['and', lid, 1023]],
                                                [slot, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_actor_buckets"], [shl, bkt, 3]]]]
                                            ],
                                            ['call-void', "rt_spin_lock", alk],
                                            [store, i64, ['i64->ptr', act], 8, [load, i64, slot, 0]],
                                            ['store-rel', i64, slot, 0, act],
                                            ['call-void', "rt_spin_unlock", alk]
                                        ],
                                        [
                                            'let',
                                            [
                                                [
                                                    tid,
                                                    i64,
                                                    [call, "rt_pal_spawn_thread", ['sym-addr', "rt_w2p_actor_child_entry"], act, stk, 2097152, tc, 1]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['u>', tid, -4096],
                                                [
                                                    progn,
                                                    ['call-void', "rt_w2p_actor_unlink", act],
                                                    ['store-rel', i64, ['i64->ptr', act], 40, 0],
                                                    [
                                                        'let',
                                                        [[lcur, i64, [xchg, i64, ['i64->ptr', act], 16, 1]]],
                                                        [
                                                            while,
                                                            ['and', ['!=', lcur, 0], ['!=', lcur, 1]],
                                                            [
                                                                'let',
                                                                [[nxt, i64, [load, i64, ['i64->ptr', lcur], 0]]],
                                                                ['call-void', "rt_w2p_msg_free", lcur],
                                                                ['set!', lcur, nxt]
                                                            ]
                                                        ]
                                                    ],
                                                    ['call-void', "rt_w2p_sbin_release_all_tc", tc, 1],
                                                    ['call-void', "rt_w1s_fut_weak_release_all", tc, 0],
                                                    ['call-void', "rt_w2p_fut_drain_dead", tc],
                                                    ['call-void', "rt_w1s_fut_weak_unmap_tab", tc],
                                                    [
                                                        'let',
                                                        [
                                                            [ns0, i64, [load, i64, ['i64->ptr', tc], 16]],
                                                            [rb0, i64, [load, i64, ['i64->ptr', tc], 120]],
                                                            [rc0, i64, [load, i64, ['i64->ptr', tc], 136]]
                                                        ],
                                                        ['if', ['!=', ns0, 0], ['sys-void', munmap, ns0, nsz]],
                                                        ['if', ['and', ['!=', rb0, 0], ['>', rc0, 0]], ['sys-void', munmap, rb0, [shl, rc0, 3]]]
                                                    ],
                                                    ['sys-void', munmap, tc, 131072],
                                                    ['sys-void', munmap, stk, 2097152],
                                                    ['if', ['>', cap_b, 0], ['sys-void', munmap, cap_b, ['-', cap_e, cap_b]]],
                                                    ['call-void', "rt_w2p_msg_free", amsg],
                                                    ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                                                    [ret, [nil]]
                                                ]
                                            ],
                                            [
                                                'let*',
                                                [
                                                    [nid, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]],
                                                    [raw, i64, ['or', [shl, nid, 32], ['and', lid, 4294967295]]],
                                                    [p, i64, [call, "rt_alloc", 16]]
                                                ],
                                                [store, i64, ['i64->ptr', p], 0, 4168],
                                                [store, i64, ['i64->ptr', p], 8, raw],
                                                [ret, ['i64->val', ['or', p, 5]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_sb_cap_err_val",
            nil,
            '->',
            [val],
            [attrs, noguard],
            ['call-void', "rt_sb_cap_err"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w2p_err_type_val",
            nil,
            '->',
            [val],
            [attrs, noguard],
            ['call-void', "rt_err_type"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w2p_send_remote",
            [[raw_pid, i64], [dst_node, i64], [msg, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[peer, i64, [call, "rt_w2p_peer_lookup", dst_node]]],
                [
                    'if',
                    ['==', peer, 0],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_net_err"]], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [enc, i64, [call, "rt_wire_encode", msg, 1]],
                        [plen, i64, ['and', [load, i64, ['i64->ptr', enc], 16], 4294967295]],
                        [hdr, ptr, [alloca, 16]],
                        [now, i64, [call, "rt_w1s_now_ns"]]
                    ],
                    [
                        'if',
                        ['<', now, 0],
                        [
                            progn,
                            ['call-void', "rt_w2p_msg_free", enc],
                            ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_net_err"]],
                            [ret, [nil]]
                        ]
                    ],
                    [
                        'let',
                        [[dl, i64, ['+', now, 999999999]]],
                        [
                            'if',
                            ['!=', [call, "rt_w2p_tcp_lock_until", ['+', peer, 16], dl], 0],
                            [
                                progn,
                                ['call-void', "rt_w2p_msg_free", enc],
                                ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_net_err"]],
                                [ret, [nil]]
                            ]
                        ],
                        [
                            'let',
                            [[fd, i64, ['load-acq', i64, ['i64->ptr', peer], 8]]],
                            [
                                'if',
                                ['<', fd, 0],
                                [
                                    progn,
                                    ['call-void', "rt_spin_unlock", ['+', peer, 16]],
                                    ['call-void', "rt_w2p_msg_free", enc],
                                    ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_net_err"]],
                                    [ret, [nil]]
                                ]
                            ],
                            [store, i32, hdr, 0, [trunc, i32, plen]],
                            [store, i64, hdr, 4, raw_pid],
                            [
                                'let*',
                                [
                                    [ok1, i64, [call, "rt_w2p_tcp_write_until", fd, ['ptr->i64', hdr], 12, dl]],
                                    [
                                        ok2,
                                        i64,
                                        ['if', ['==', ok1, 0], [call, "rt_w2p_tcp_write_until", fd, ['+', enc, 24], plen, dl], -1]
                                    ]
                                ],
                                [
                                    'if',
                                    ['<', ok2, 0],
                                    [
                                        progn,
                                        ['store-rel', i64, ['i64->ptr', peer], 8, -1],
                                        ['sys-void', close, fd],
                                        ['call-void', "rt_spin_unlock", ['+', peer, 16]],
                                        ['call-void', "rt_w2p_msg_free", enc],
                                        ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_net_err"]],
                                        [ret, [nil]]
                                    ]
                                ],
                                ['call-void', "rt_spin_unlock", ['+', peer, 16]],
                                ['call-void', "rt_w2p_msg_free", enc],
                                [ret, msg]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_send",
            [[pid, val], [msg, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 32], 0]],
                [tailcall, "rt_w2p_sb_cap_err_val"]
            ],
            [
                'let',
                [[wp, i64, ['val->i64', pid]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wp, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', wp, 5]], 0], 248], 72]
                    ],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_not_pid"]], [ret, [nil]]]
                ],
                [
                    'let',
                    [[raw_pid, i64, [load, i64, ['i64->ptr', ['-', wp, 5]], 8]]],
                    [
                        'if',
                        ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0],
                        ['call-void', "rt_w2p_enter_multicore"]
                    ],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', ['+', ['tc-load', base], 264]], 0], 0],
                        [call, "rt_w2p_actor_ensure_self"]
                    ],
                    [
                        'let',
                        [
                            [dst_node, i64, [shr, raw_pid, 32]],
                            [dst_local, i64, ['and', raw_pid, 4294967295]],
                            [my_node, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]]
                        ],
                        [
                            'if',
                            ['and', ['!=', dst_node, my_node], ['!=', dst_node, 0]],
                            [tailcall, "rt_w2p_send_remote", raw_pid, dst_node, msg]
                        ],
                        [
                            'let*',
                            [
                                [mw, i64, ['val->i64', msg]],
                                [is_fx, b1, ['==', ['and', mw, 7], 0]],
                                [is_nil, b1, ['==', mw, 7]],
                                [is_t, b1, ['==', mw, ['val->i64', [true]]]],
                                [enc, i64, 0]
                            ],
                            [
                                'if',
                                ['or', is_fx, is_nil, is_t],
                                [
                                    progn,
                                    ['set!', enc, [call, "rt_w2p_msg_alloc", 0]],
                                    ['if', ['==', enc, 0], [progn, ['call-void', "rt_gc_oom"], [ret, [nil]]]],
                                    [store, i64, ['i64->ptr', enc], 16, ['if', is_t, ['or', [shl, 1, 59], 1], [shl, 1, 59]]],
                                    [store, i64, ['i64->ptr', enc], 24, ['if', is_t, 0, mw]]
                                ],
                                ['set!', enc, [call, "rt_wire_encode", msg, 256]]
                            ],
                            [
                                'let',
                                [[act, i64, [call, "rt_w2p_actor_lookup", dst_local]]],
                                [
                                    'if',
                                    ['or', ['==', act, 0], ['==', [call, "rt_w2p_actor_send_if_alive", act, enc], 0]],
                                    ['call-void', "rt_w2p_msg_free", enc]
                                ]
                            ],
                            [ret, msg]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_recv_mbox_impl",
            [[dl_ns, i64]],
            '->',
            [val, i64],
            [
                'let',
                [[tc0, i64, ['tc-load', base]]],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['+', tc0, 69720]], 0], 0],
                    ['call-void', "rt_w2p_fut_drain_dead", tc0]
                ],
                [
                    'let',
                    [[act, i64, [load, i64, ['i64->ptr', ['+', tc0, 264]], 0]], [ts_i, i64, ['ptr->i64', [alloca, 16]]]],
                    ['if', ['==', act, 0], ['set!', act, [call, "rt_w2p_actor_ensure_self"]]],
                    [
                        while,
                        ['==', 1, 1],
                        [
                            'let*',
                            [[ap, ptr, ['i64->ptr', act]], [m, i64, [load, i64, ap, 24]]],
                            [
                                'if',
                                ['==', m, 0],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['!=', ['load-acq', i64, ap, 16], 0],
                                        [
                                            'let',
                                            [[raw, i64, [xchg, i64, ap, 16, 0]]],
                                            [
                                                'if',
                                                ['!=', raw, 0],
                                                [
                                                    'if',
                                                    ['==', [load, i64, ['i64->ptr', raw], 0], 0],
                                                    ['set!', m, raw],
                                                    [
                                                        'let',
                                                        [[rev, i64, 0], [c, i64, raw]],
                                                        [
                                                            while,
                                                            ['!=', c, 0],
                                                            [
                                                                'let',
                                                                [[nx, i64, [load, i64, ['i64->ptr', c], 0]]],
                                                                [store, i64, ['i64->ptr', c], 0, rev],
                                                                ['set!', rev, c],
                                                                ['set!', c, nx]
                                                            ]
                                                        ],
                                                        [store, i64, ap, 24, [load, i64, ['i64->ptr', rev], 0]],
                                                        ['set!', m, rev]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', m, 0],
                                        [
                                            progn,
                                            ['if', ['==', dl_ns, 0], [ret, [nil], 0]],
                                            [
                                                'let',
                                                [[s1, i64, ['+', [xadd, i64, ap, 32, 1], 1]]],
                                                ['if', ['!=', ['load-acq', i64, ap, 16], 0], [progn, [xadd, i64, ap, 32, -1], [continue]]],
                                                [
                                                    impl,
                                                    [static, [progn]],
                                                    [
                                                        linux,
                                                        [
                                                            'if',
                                                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0], 0],
                                                            [progn, [xadd, i64, ap, 32, -1], ['call-void', "rt_lib_stop_check"], [ret, [nil], 0]]
                                                        ]
                                                    ],
                                                    [
                                                        apple,
                                                        [
                                                            'if',
                                                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0], 0],
                                                            [progn, [xadd, i64, ap, 32, -1], ['call-void', "rt_lib_stop_check"], [ret, [nil], 0]]
                                                        ]
                                                    ],
                                                    [
                                                        android,
                                                        [
                                                            'if',
                                                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0], 0],
                                                            [progn, [xadd, i64, ap, 32, -1], ['call-void', "rt_lib_stop_check"], [ret, [nil], 0]]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    ['>', dl_ns, 0],
                                                    [
                                                        'let',
                                                        [[now, i64, [call, "rt_w1s_now_ns"]]],
                                                        ['if', ['or', ['<', now, 0], ['>=', now, dl_ns]], [progn, [xadd, i64, ap, 32, -1], [ret, [nil], 0]]],
                                                        [
                                                            'let*',
                                                            [
                                                                ['rem', i64, ['-', dl_ns, now]],
                                                                [sec, i64, [udiv, 'rem', 1000000000]],
                                                                [nsec, i64, ['-', 'rem', ['*', sec, 1000000000]]],
                                                                [tsp, ptr, ['i64->ptr', ts_i]]
                                                            ],
                                                            [store, i64, tsp, 0, sec],
                                                            [store, i64, tsp, 8, nsec],
                                                            ['sys-void', futex, ['+', act, 32], 128, ['and', s1, 4294967295], ts_i, 0, 0]
                                                        ]
                                                    ],
                                                    ['sys-void', futex, ['+', act, 32], 128, ['and', s1, 4294967295], 0, 0, 0]
                                                ],
                                                [xadd, i64, ap, 32, -1]
                                            ],
                                            [continue]
                                        ]
                                    ]
                                ],
                                [store, i64, ap, 24, [load, i64, ['i64->ptr', m], 0]]
                            ],
                            [
                                'let',
                                [[fl, i64, [load, i64, ['i64->ptr', m], 16]]],
                                [
                                    'if',
                                    ['!=', ['and', fl, [shl, 1, 59]], 0],
                                    [
                                        'let',
                                        [[imm, i64, [load, i64, ['i64->ptr', m], 24]]],
                                        ['call-void', "rt_w2p_msg_free", m],
                                        ['if', ['!=', ['and', fl, 1], 0], [ret, [true], 1], [ret, ['i64->val', imm], 1]]
                                    ]
                                ]
                            ],
                            [
                                'let-mv',
                                [[mv, val], [ok, i64]],
                                [call, "rt_wire_decode", m],
                                ['call-void', "rt_w2p_msg_free", m],
                                [
                                    'let',
                                    [[tc1, i64, ['tc-load', base]]],
                                    [
                                        'if',
                                        ['!=', [load, i64, ['i64->ptr', ['+', tc1, 69720]], 0], 0],
                                        ['call-void', "rt_w2p_fut_drain_dead", tc1]
                                    ]
                                ],
                                ['if', ['!=', ok, 0], [ret, mv, 1]]
                            ]
                        ]
                    ],
                    [ret, [nil], 0]
                ]
            ]
        ],
        [
            routine,
            "rt_b_recv",
            nil,
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 32], 0]],
                [tailcall, "rt_w2p_sb_cap_err_val"]
            ],
            [
                'let',
                [[st, val, ['tc-load', 'root-stash']]],
                [
                    'if',
                    ['==', ['and', ['val->i64', st], 7], 1],
                    [
                        'let',
                        [
                            [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', st], 1]], 8]],
                            [tl, val, [load, val, ['i64->ptr', ['-', ['val->i64', st], 1]], 16]]
                        ],
                        ['if', ['!=', ['and', ['val->i64', hd], 7], 1], [tailcall, "rt_w2p_err_type_val"]],
                        ['tc-store', 'root-stash', tl],
                        [ret, [load, val, ['i64->ptr', ['-', ['val->i64', hd], 1]], 8]]
                    ]
                ]
            ],
            ['let-mv', [[mv, val], [ok, i64]], [call, "rt_w2p_recv_mbox_impl", -1], [ret, mv]]
        ],
        [
            routine,
            "rt_b_recv_timeout",
            [[ms, val]],
            '->',
            [val],
            [
                'if',
                ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 32], 0]],
                [tailcall, "rt_w2p_sb_cap_err_val"]
            ],
            [
                'let',
                [[wm, i64, ['val->i64', ms]]],
                ['if', ['!=', ['and', wm, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let',
                    [[st, val, ['tc-load', 'root-stash']]],
                    [
                        'if',
                        ['==', ['and', ['val->i64', st], 7], 1],
                        [
                            'let*',
                            [
                                [env, val, [load, val, ['i64->ptr', ['-', ['val->i64', st], 1]], 8]],
                                [tl, val, [load, val, ['i64->ptr', ['-', ['val->i64', st], 1]], 16]]
                            ],
                            ['if', ['!=', ['and', ['val->i64', env], 7], 1], [tailcall, "rt_w2p_err_type_val"]],
                            ['tc-store', 'root-stash', tl],
                            [
                                'let*',
                                [
                                    [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', env], 1]], 8]],
                                    [ok_s, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_ok"]]]
                                ],
                                [ret, [call, "rt_b_cons", ok_s, hd]]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [[m, i64, [sar, wm, 3]], [dl, i64, 0]],
                    [
                        'if',
                        ['>', m, 0],
                        [
                            'let',
                            [[mc, i64, ['if', ['>', m, 4611686018427], 4611686018427, m]], [now, i64, [call, "rt_w1s_now_ns"]]],
                            ['if', ['>=', now, 0], ['set!', dl, ['+', now, ['*', mc, 1000000]]]]
                        ]
                    ],
                    [
                        'let-mv',
                        [[mv, val], [ok, i64]],
                        [call, "rt_w2p_recv_mbox_impl", dl],
                        ['if', ['==', ok, 0], [ret, [nil]]],
                        [
                            'let',
                            [[mv_keep, val, mv], [ok_s, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_ok"]]]],
                            [ret, [call, "rt_b_cons", ok_s, mv_keep]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_recv_stash_take",
            nil,
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 32], 0]],
                [tailcall, "rt_w2p_sb_cap_err_val"]
            ],
            [
                'let',
                [[st, val, ['tc-load', 'root-stash']]],
                ['tc-store', 'root-stash', [nil]],
                [ret, ['if', ['==', ['val->i64', st], 0], [nil], st]]
            ]
        ],
        [
            routine,
            "rt_b_recv_stash_put",
            [[lst, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 32], 0]],
                [tailcall, "rt_w2p_sb_cap_err_val"]
            ],
            [
                'if',
                ['!=', ['val->i64', lst], 7],
                [
                    progn,
                    ['if', ['!=', ['and', ['val->i64', lst], 7], 1], [tailcall, "rt_w2p_err_type_val"]],
                    [
                        'let',
                        [[ad, i64, ['tc-load', 'arena-depth']]],
                        [
                            'if',
                            ['>', ad, 0],
                            [
                                'let',
                                [
                                    [tc, i64, ['tc-load', base]],
                                    [obj, i64, ['-', ['val->i64', lst], 1]],
                                    [a0, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 63424]], 0]],
                                    [cur_hp, i64, ['hp-get']]
                                ],
                                [
                                    'if',
                                    ['and', ['u>=', obj, a0], ['u<', obj, cur_hp]],
                                    [
                                        'let',
                                        [[top, ptr, ['i64->ptr', ['+', ['+', tc, 63424], [shl, ['-', ad, 1], 5]]]]],
                                        [store, i64, top, 16, ['or', [load, i64, top, 16], 1]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            ['tc-store', 'root-stash', lst],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_b_recv_deadline",
            [[ms, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 32], 0]],
                [tailcall, "rt_w2p_sb_cap_err_val"]
            ],
            [
                'let',
                [[wm, i64, ['val->i64', ms]]],
                ['if', ['==', wm, 7], [ret, ['i64->val', -8]]],
                ['if', ['!=', ['and', wm, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let',
                    [[m, i64, [sar, wm, 3]]],
                    ['if', ['<=', m, 0], [ret, ['i64->val', 0]]],
                    [
                        'let',
                        [[mc, i64, ['if', ['>', m, 1000000000], 1000000000, m]], [now, i64, [call, "rt_w1s_now_ns"]]],
                        ['if', ['<', now, 0], [ret, ['i64->val', 0]]],
                        [
                            'let*',
                            [
                                [dl, i64, ['+', now, ['*', mc, 1000000]]],
                                [mx, i64, 1152921504606846975],
                                [clamped, i64, ['if', ['u>', dl, mx], mx, dl]]
                            ],
                            [ret, ['fix-word', [shl, clamped, 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_recv_mbox_raw",
            [[dl, val]],
            '->',
            [val],
            [
                'if',
                ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 32], 0]],
                [tailcall, "rt_w2p_sb_cap_err_val"]
            ],
            [
                'let',
                [[wd, i64, ['val->i64', dl]]],
                ['if', ['!=', ['and', wd, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let-mv',
                    [[mv, val], [ok, i64]],
                    [call, "rt_w2p_recv_mbox_impl", [sar, wd, 3]],
                    ['if', ['==', ok, 0], [ret, [nil]]],
                    [
                        'let',
                        [[mv_keep, val, mv], [ok_s, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_ok"]]]],
                        [ret, [call, "rt_b_cons", ok_s, mv_keep]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_monitor",
            [[pid, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [
                'let',
                [[wp, i64, ['val->i64', pid]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wp, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', wp, 5]], 0], 248], 72]
                    ],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_not_pid"]], [ret, [nil]]]
                ],
                ['call-void', "rt_w2p_enter_multicore"],
                [
                    'let*',
                    [
                        [self_act, i64, [call, "rt_w2p_actor_ensure_self"]],
                        [raw_pid, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', pid], 5]], 8]],
                        [dst_node, i64, [shr, raw_pid, 32]],
                        [dst_local, i64, ['and', raw_pid, 4294967295]],
                        [my_node, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]]
                    ],
                    [
                        'if',
                        ['or', ['==', dst_node, my_node], ['==', dst_node, 0]],
                        [
                            'let',
                            [[target, i64, [call, "rt_w2p_actor_lookup", dst_local]]],
                            [
                                'if',
                                ['!=', target, 0],
                                [
                                    'let',
                                    [[mn, i64, [call, "rt_w2p_mon_alloc"]], [mlk, i64, ['+', target, 48]]],
                                    ['if', ['==', mn, 0], [progn, ['call-void', "rt_gc_oom"], [ret, [nil]]]],
                                    ['call-void', "rt_spin_lock", mlk],
                                    [
                                        'if',
                                        ['!=', ['load-acq', i64, ['i64->ptr', target], 40], 0],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', mn], 0, [load, i64, ['i64->ptr', self_act], 0]],
                                            [store, i64, ['i64->ptr', mn], 8, [load, i64, ['i64->ptr', target], 56]],
                                            [store, i64, ['i64->ptr', target], 56, mn],
                                            ['call-void', "rt_spin_unlock", mlk],
                                            [ret, [true]]
                                        ]
                                    ],
                                    ['call-void', "rt_spin_unlock", mlk],
                                    ['call-void', "rt_w2p_mon_free", mn]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [np, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_noproc"]]],
                            [dn, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_down"]]],
                            [msg_val, val, [call, "rt_b_cons", dn, [call, "rt_b_cons", pid, [call, "rt_b_cons", np, [nil]]]]],
                            [enc, i64, [call, "rt_wire_encode", msg_val, 0]]
                        ],
                        ['call-void', "rt_w2p_actor_push_msg", self_act, enc],
                        [ret, [true]]
                    ]
                ]
            ]
        ]
    ].

%% Returns Wave 2 Parallel distributed TCP actor transport: node-listen, node-connect,
%% ALIEN_NODE_COOKIE ALNODE02 HMAC-SHA256 mutual auth handshake, and framed wire dispatch.
xa_air_rt_w2p_tcp_routines() ->
    [
        [
            routine,
            "rt_w2p_env_get",
            [[key_ptr, i64], [key_len, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let',
                [[ep, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0]]],
                ['if', ['==', ep, 0], [ret, 0, 0]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[ent, i64, [load, i64, ['i64->ptr', ep], 0]]],
                        ['if', ['==', ent, 0], [ret, 0, 0]],
                        [
                            'let',
                            [[match, i64, 1], [i, i64, 0]],
                            [
                                while,
                                ['<', i, key_len],
                                [
                                    'let',
                                    [
                                        [ce, i64, [zext, i64, [load, i8, ['i64->ptr', ent], i]]],
                                        [ck, i64, [zext, i64, [load, i8, ['i64->ptr', key_ptr], i]]]
                                    ],
                                    ['if', ['or', ['==', ce, 0], ['!=', ce, ck]], [progn, ['set!', match, 0], [break]]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            [
                                'if',
                                ['!=', match, 0],
                                [
                                    'let',
                                    [[vptr, i64, ['+', ent, key_len]], [vlen, i64, 0]],
                                    [
                                        while,
                                        ['!=', [zext, i64, [load, i8, ['i64->ptr', vptr], vlen]], 0],
                                        ['set!', vlen, ['+', vlen, 1]]
                                    ],
                                    [ret, vptr, vlen]
                                ]
                            ]
                        ]
                    ],
                    ['set!', ep, ['+', ep, 8]]
                ],
                [ret, 0, 0]
            ]
        ],
        [
            routine,
            "rt_w2p_cookie_get",
            nil,
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let-mv',
                [[vp, i64], [vl, i64]],
                [call, "rt_w2p_env_get", ['val->i64', [data, "rt_d_w2p_env_cookie"]], 18],
                ['if', ['or', ['==', vp, 0], ['<', vl, 16], ['>', vl, 256]], [ret, 0, 0]],
                [ret, vp, vl]
            ]
        ],
        [
            routine,
            "rt_w2p_parse_ipv4",
            [[s_ptr, i64], [slen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                ['==', slen, 9],
                [
                    'let',
                    [[lc, i64, ['val->i64', [data, "rt_d_w2p_localhost"]]], [eq_p, i64, 1], [k, i64, 0]],
                    [
                        while,
                        ['<', k, 9],
                        [
                            'if',
                            [
                                '!=',
                                [zext, i64, [load, i8, ['i64->ptr', s_ptr], k]],
                                [zext, i64, [load, i8, ['i64->ptr', lc], k]]
                            ],
                            [progn, ['set!', eq_p, 0], [break]]
                        ],
                        ['set!', k, ['+', k, 1]]
                    ],
                    ['if', ['!=', eq_p, 0], [ret, 16777343]]
                ]
            ],
            [
                'let',
                [[out, i64, 0], [shift, i64, 0], [pos, i64, 0], [oct, i64, 0]],
                [
                    while,
                    ['<', oct, 4],
                    ['if', ['>=', pos, slen], [ret, -1]],
                    [
                        'let',
                        [[d0, i64, ['-', [zext, i64, [load, i8, ['i64->ptr', s_ptr], pos]], 48]]],
                        ['if', ['or', ['<', d0, 0], ['>', d0, 9]], [ret, -1]],
                        [
                            'let',
                            [[val_o, i64, d0]],
                            ['set!', pos, ['+', pos, 1]],
                            [
                                while,
                                ['<', pos, slen],
                                [
                                    'let',
                                    [[d, i64, ['-', [zext, i64, [load, i8, ['i64->ptr', s_ptr], pos]], 48]]],
                                    ['if', ['or', ['<', d, 0], ['>', d, 9]], [break]],
                                    ['set!', val_o, ['+', ['*', val_o, 10], d]],
                                    ['if', ['>', val_o, 255], [ret, -1]],
                                    ['set!', pos, ['+', pos, 1]]
                                ]
                            ],
                            ['set!', out, ['or', out, [shl, val_o, shift]]],
                            ['set!', shift, ['+', shift, 8]],
                            ['set!', oct, ['+', oct, 1]],
                            [
                                'if',
                                ['<', oct, 4],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['or', ['>=', pos, slen], ['!=', [zext, i64, [load, i8, ['i64->ptr', s_ptr], pos]], 46]],
                                        [ret, -1]
                                    ],
                                    ['set!', pos, ['+', pos, 1]]
                                ]
                            ]
                        ]
                    ]
                ],
                ['if', ['!=', pos, slen], [ret, -1]],
                [ret, out]
            ]
        ],
        [
            routine,
            "rt_w2p_bind_addr",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let-mv',
                [[vp, i64], [vl, i64]],
                [call, "rt_w2p_env_get", ['val->i64', [data, "rt_d_w2p_env_bind"]], 16],
                ['if', ['or', ['==', vp, 0], ['==', vl, 0]], [ret, 16777343]],
                [
                    'let',
                    [[ip, i64, [call, "rt_w2p_parse_ipv4", vp, vl]]],
                    ['if', ['<', ip, 0], ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_bind"]]],
                    [ret, ip]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_hmac_sha256_raw",
            [[k_ptr, i64], [k_len, i64], [m_ptr, i64], [m_len, i64], [out32, i64]],
            '->',
            nil,
            [attrs, noguard],
            [tailcall, "rt_hmac_sha256_raw", k_ptr, k_len, m_ptr, m_len, out32]
        ],
        [
            routine,
            "rt_w2p_mac",
            [[lbl8_ptr, i64], [n1_ptr, i64], [n2_ptr, i64], [out32, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let-mv',
                [[ck_p, i64], [ck_l, i64]],
                [call, "rt_w2p_cookie_get"],
                ['if', ['==', ck_p, 0], [ret, 0]],
                [
                    'let',
                    [[buf, ptr, [alloca, 72]]],
                    [memcpy, buf, ['i64->ptr', lbl8_ptr], 8],
                    [memcpy, ['ptr+', buf, 8], ['i64->ptr', n1_ptr], 32],
                    [memcpy, ['ptr+', buf, 40], ['i64->ptr', n2_ptr], 32],
                    ['call-void', "rt_w2p_hmac_sha256_raw", ck_p, ck_l, ['ptr->i64', buf], 72, out32],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_ct_eq",
            [[a, i64], [b, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[acc, i64, 0], [i, i64, 0]],
                [
                    while,
                    ['<', i, n],
                    [
                        'set!',
                        acc,
                        [
                            'or',
                            acc,
                            ['xor', [zext, i64, [load, i8, ['i64->ptr', a], i]], [zext, i64, [load, i8, ['i64->ptr', b], i]]]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, ['if', ['==', acc, 0], 1, 0]]
            ]
        ],
        [
            routine,
            "rt_w2p_hs_reg",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[slots, i64, ['sym-addr', "rt_hs_slots"]], [v, i64, ['+', fd, 1]], [e_bit, i64, [shl, 1, 40]]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[i, i64, 0]],
                        [
                            while,
                            ['<', i, 32],
                            [
                                'let',
                                [[sp, ptr, ['i64->ptr', ['+', slots, [shl, i, 3]]]]],
                                [
                                    'if',
                                    ['==', ['load-acq', i64, sp, 0], 0],
                                    ['let-mv', [[old, i64], [ok, b1]], [cas, i64, sp, 0, 0, v], ['if', ok, [ret, 1]]]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [
                        'let',
                        [
                            [start, i64, ['and', [xadd, i64, ['i64->ptr', ['sym-addr', "rt_hs_next"]], 0, 1], 31]],
                            [d, i64, 0],
                            [ev_done, i64, 0]
                        ],
                        [
                            while,
                            ['<', d, 32],
                            [
                                'let*',
                                [
                                    [idx, i64, ['and', ['+', start, d], 31]],
                                    [sp, ptr, ['i64->ptr', ['+', slots, [shl, idx, 3]]]],
                                    [cur, i64, ['load-acq', i64, sp, 0]]
                                ],
                                [
                                    'if',
                                    ['and', ['!=', cur, 0], ['u<', cur, e_bit]],
                                    [
                                        'let-mv',
                                        [[old, i64], [ok, b1]],
                                        [cas, i64, sp, 0, cur, ['or', cur, e_bit]],
                                        [
                                            'if',
                                            ok,
                                            [
                                                progn,
                                                ['sys-void', shutdown, ['-', cur, 1], 2],
                                                ['store-rel', i64, sp, 0, ['or', cur, [shl, 1, 41]]],
                                                [
                                                    'let',
                                                    [[wt, i64, 0]],
                                                    [
                                                        while,
                                                        ['and', ['<', wt, 100000], ['!=', ['load-acq', i64, sp, 0], 0]],
                                                        ['sys-void', sched_yield],
                                                        ['set!', wt, ['+', wt, 1]]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    ['==', ['load-acq', i64, sp, 0], 0],
                                                    ['let-mv', [[o2, i64], [ok2, b1]], [cas, i64, sp, 0, 0, v], ['if', ok2, [ret, 1]]]
                                                ],
                                                ['set!', ev_done, 1],
                                                [break]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', d, ['+', d, 1]]
                        ],
                        ['if', ['==', ev_done, 0], [ret, 0]]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2p_hs_rel",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [slots, i64, ['sym-addr', "rt_hs_slots"]],
                    [v, i64, ['+', fd, 1]],
                    [e_bit, i64, [shl, 1, 40]],
                    [d_bit, i64, [shl, 1, 41]],
                    [i, i64, 0]
                ],
                [
                    while,
                    ['<', i, 32],
                    [
                        'let*',
                        [[sp, ptr, ['i64->ptr', ['+', slots, [shl, i, 3]]]], [cur, i64, ['load-acq', i64, sp, 0]]],
                        [
                            'if',
                            ['or', ['==', cur, v], ['==', cur, ['or', v, e_bit]], ['==', cur, ['or', v, d_bit]]],
                            [
                                while,
                                ['==', 1, 1],
                                ['set!', cur, ['load-acq', i64, sp, 0]],
                                [
                                    'if',
                                    ['==', cur, v],
                                    ['let-mv', [[old, i64], [ok, b1]], [cas, i64, sp, 0, v, 0], ['if', ok, [ret, 1]]]
                                ],
                                ['if', ['!=', ['and', cur, e_bit], 0], [progn, ['sys-void', sched_yield], [continue]]],
                                ['if', ['!=', ['and', cur, d_bit], 0], [progn, ['store-rel', i64, sp, 0, 0], [ret, 0]]],
                                [ret, 0]
                            ]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2p_cpend_claim",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [tbl, i64, ['sym-addr', "rt_conn_pend"]],
                    [s0, i64, ['and', [xadd, i64, ['i64->ptr', ['sym-addr', "rt_cpend_next"]], 0, 1], 255]],
                    [idx, i64, ['if', ['==', s0, 0], 1, s0]],
                    [d, i64, 0]
                ],
                [
                    while,
                    ['<', d, 255],
                    [
                        'let*',
                        [[sp, ptr, ['i64->ptr', ['+', tbl, [shl, idx, 3]]]], [cur, i64, ['load-acq', i64, sp, 0]]],
                        [
                            'if',
                            ['==', ['and', [shr, cur, 62], 1], 0],
                            [
                                'let*',
                                [[ng, i64, ['and', ['+', [shr, cur, 48], 1], 8191]], [nv, i64, ['or', [shl, ng, 48], [shl, 1, 62]]]],
                                [
                                    'let-mv',
                                    [[old, i64], [ok, b1]],
                                    [cas, i64, sp, 0, cur, nv],
                                    ['if', ok, [ret, ['or', [shl, ng, 8], idx]]]
                                ]
                            ]
                        ]
                    ],
                    ['set!', idx, ['+', idx, 1]],
                    ['if', ['>=', idx, 256], ['set!', idx, 1]],
                    ['set!', d, ['+', d, 1]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2p_read_exact",
            [[fd, i64], [buf, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [off, i64, 0],
                    [pfd, ptr, [alloca, 8]],
                    [ts, ptr, [alloca, 16]],
                    [apfd, i64, ['ptr->i64', [alloca, 8]]],
                    [ats, i64, ['ptr->i64', [alloca, 16]]]
                ],
                [
                    while,
                    ['<', off, n],
                    [
                        impl,
                        [static, [progn]],
                        [
                            linux,
                            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0], 0], [ret, 0]],
                            [store, i32, pfd, 0, [trunc, i32, fd]],
                            [store, i16, pfd, 4, [trunc, i16, 1]],
                            [store, i16, pfd, 6, [trunc, i16, 0]],
                            [store, i64, ts, 0, 0],
                            [store, i64, ts, 8, 100000000],
                            [
                                'let',
                                [[prc, i64, [sys, ppoll, ['ptr->i64', pfd], 1, ['ptr->i64', ts], 0, 8]]],
                                ['if', ['or', ['==', prc, 0], ['==', prc, -4]], [continue]]
                            ]
                        ],
                        [
                            android,
                            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0], 0], [ret, 0]],
                            [store, i32, pfd, 0, [trunc, i32, fd]],
                            [store, i16, pfd, 4, [trunc, i16, 1]],
                            [store, i16, pfd, 6, [trunc, i16, 0]],
                            [store, i64, ts, 0, 0],
                            [store, i64, ts, 8, 100000000],
                            [
                                'let',
                                [[prc, i64, [sys, ppoll, ['ptr->i64', pfd], 1, ['ptr->i64', ts], 0, 8]]],
                                ['if', ['or', ['==', prc, 0], ['==', prc, -4]], [continue]]
                            ]
                        ],
                        [
                            apple,
                            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0], 0], [ret, 0]],
                            [store, i32, ['i64->ptr', apfd], 0, [trunc, i32, fd]],
                            [store, i16, ['i64->ptr', apfd], 4, [trunc, i16, 1]],
                            [store, i16, ['i64->ptr', apfd], 6, [trunc, i16, 0]],
                            [store, i64, ['i64->ptr', ats], 0, 0],
                            [store, i64, ['i64->ptr', ats], 8, 100000000],
                            [
                                'let',
                                [[prc, i64, [sys, ppoll, apfd, 1, ats, 0, 8]]],
                                ['if', ['or', ['==', prc, 0], ['==', prc, -4]], [continue]]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[rc, i64, [sys, read, fd, ['+', buf, off], ['-', n, off]]]],
                        ['if', ['==', rc, -4], [continue]],
                        ['if', ['<=', rc, 0], [ret, 0]],
                        ['set!', off, ['+', off, rc]]
                    ]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_w2p_tcp_write_until",
            [[fd, i64], [buf, i64], [cnt, i64], [dl_ns, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[off, i64, 0], [pfd, ptr, [alloca, 8]], [ts, ptr, [alloca, 16]]],
                [
                    while,
                    ['<', off, cnt],
                    [
                        'let',
                        [[rc, i64, [sys, sendto, fd, ['+', buf, off], ['-', cnt, off], 16448, 0, 0]]],
                        ['if', ['>', rc, 0], [progn, ['set!', off, ['+', off, rc]], [continue]]],
                        ['if', ['==', rc, -4], [continue]],
                        ['if', ['!=', rc, -11], [ret, -1]],
                        [
                            'let',
                            [[now, i64, [call, "rt_w1s_now_ns"]]],
                            ['if', ['or', ['<', now, 0], ['>=', now, dl_ns]], [ret, -1]],
                            [
                                'let',
                                [['rem', i64, ['-', dl_ns, now]]],
                                [store, i64, ts, 0, [udiv, 'rem', 1000000000]],
                                [store, i64, ts, 8, [urem, 'rem', 1000000000]],
                                [store, i32, pfd, 0, [trunc, i32, fd]],
                                [store, i16, pfd, 4, [trunc, i16, 4]],
                                [store, i16, pfd, 6, [trunc, i16, 0]],
                                [
                                    'let',
                                    [[prc, i64, [sys, ppoll, ['ptr->i64', pfd], 1, ['ptr->i64', ts], 0, 8]]],
                                    ['if', ['==', prc, -4], [continue]],
                                    ['if', ['<=', prc, 0], [ret, -1]],
                                    [
                                        'let',
                                        [[rev, i64, ['and', [zext, i64, [load, i16, pfd, 6]], 65535]]],
                                        ['if', ['!=', ['and', rev, 56], 0], [ret, -1]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2p_tcp_lock_until",
            [[lock_ptr, i64], [dl_ns, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[lp, ptr, ['i64->ptr', lock_ptr]], [ts, ptr, [alloca, 16]]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'if',
                        ['==', ['load-acq', i64, lp, 0], 0],
                        ['let-mv', [[old, i64], [ok, b1]], [cas, i64, lp, 0, 0, 1], ['if', ok, [ret, 0]]]
                    ],
                    [
                        'let',
                        [[now, i64, [call, "rt_w1s_now_ns"]]],
                        ['if', ['or', ['<', now, 0], ['>=', now, dl_ns]], [ret, -1]],
                        [store, i64, ts, 0, 0],
                        [store, i64, ts, 8, 100000],
                        ['sys-void', nanosleep, ['ptr->i64', ts], 0]
                    ]
                ],
                [ret, -1]
            ]
        ],
        [
            routine,
            "rt_w2p_nsec_server_hs",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tv, ptr, [alloca, 16]]],
                [store, i64, tv, 0, 5],
                [store, i64, tv, 8, 0],
                ['if', ['<', [sys, setsockopt, fd, 1, 20, ['ptr->i64', tv], 16], 0], [ret, 0]],
                [
                    'let-mv',
                    [[ck_p, i64], [ck_l, i64]],
                    [call, "rt_w2p_cookie_get"],
                    ['if', ['==', ck_p, 0], [ret, 0]]
                ],
                [
                    'let*',
                    [
                        [sbuf, ptr, [alloca, 40]],
                        [ns_p, i64, ['+', ['ptr->i64', sbuf], 8]],
                        [cbuf, ptr, [alloca, 64]],
                        [nc_p, i64, ['ptr->i64', cbuf]],
                        [cmac_p, i64, ['+', nc_p, 32]],
                        [exp_p, i64, ['ptr->i64', [alloca, 32]]],
                        [smac_p, i64, ['ptr->i64', [alloca, 32]]]
                    ],
                    [memcpy, sbuf, ['i64->ptr', ['val->i64', [data, "rt_d_w2p_nsec_magic"]]], 8],
                    ['if', ['!=', [sys, getrandom, ns_p, 32, 0], 32], [ret, 0]],
                    [
                        'let',
                        [[wn1, i64, [call, "rt_w1s_now_ns"]]],
                        ['if', ['<', wn1, 0], [ret, 0]],
                        [
                            'if',
                            ['<', [call, "rt_w2p_tcp_write_until", fd, ['ptr->i64', sbuf], 40, ['+', wn1, 5000000000]], 0],
                            [ret, 0]
                        ]
                    ],
                    [
                        'let',
                        [[rrc, i64, -4]],
                        [while, ['==', rrc, -4], ['set!', rrc, [sys, recvfrom, fd, nc_p, 64, 256, 0, 0]]],
                        ['if', ['!=', rrc, 64], [ret, 0]]
                    ],
                    [
                        'if',
                        ['==', [call, "rt_w2p_mac", ['val->i64', [data, "rt_d_w2p_nsec_lbl_c"]], ns_p, nc_p, exp_p], 0],
                        [ret, 0]
                    ],
                    ['if', ['==', [call, "rt_w2p_ct_eq", exp_p, cmac_p, 32], 0], [ret, 0]],
                    [
                        'if',
                        ['==', [call, "rt_w2p_mac", ['val->i64', [data, "rt_d_w2p_nsec_lbl_s"]], nc_p, ns_p, smac_p], 0],
                        [ret, 0]
                    ],
                    ['if', ['==', [call, "rt_w2p_hs_rel", fd], 0], [ret, 0]],
                    [
                        'let*',
                        [[cnt_p, ptr, ['i64->ptr', ['sym-addr', "rt_tcp_conn_cnt"]]], [prev, i64, [xadd, i64, cnt_p, 0, 1]]],
                        [
                            'if',
                            ['u>=', prev, 128],
                            [
                                progn,
                                [xadd, i64, cnt_p, 0, -1],
                                [
                                    'let',
                                    [[wn_c, i64, [call, "rt_w1s_now_ns"]]],
                                    [
                                        'if',
                                        ['>=', wn_c, 0],
                                        [
                                            call,
                                            "rt_w2p_tcp_write_until",
                                            fd,
                                            ['val->i64', [data, "rt_d_w2p_nsec_magic"]],
                                            8,
                                            ['+', wn_c, 5000000000]
                                        ]
                                    ]
                                ],
                                [ret, 0]
                            ]
                        ],
                        [
                            'let',
                            [[wn2, i64, [call, "rt_w1s_now_ns"]]],
                            [
                                'if',
                                [
                                    'or',
                                    ['<', wn2, 0],
                                    ['<', [call, "rt_w2p_tcp_write_until", fd, smac_p, 32, ['+', wn2, 5000000000]], 0]
                                ],
                                [progn, [xadd, i64, cnt_p, 0, -1], [ret, 0]]
                            ]
                        ],
                        [store, i64, tv, 0, 30],
                        [store, i64, tv, 8, 0],
                        [
                            'if',
                            ['<', [sys, setsockopt, fd, 1, 20, ['ptr->i64', tv], 16], 0],
                            [progn, [xadd, i64, cnt_p, 0, -1], [ret, 0]]
                        ],
                        [ret, 1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_nsec_client_hs",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tv, ptr, [alloca, 16]]],
                [store, i64, tv, 0, 5],
                [store, i64, tv, 8, 0],
                ['if', ['<', [sys, setsockopt, fd, 1, 20, ['ptr->i64', tv], 16], 0], [ret, 0]],
                [
                    'let-mv',
                    [[ck_p, i64], [ck_l, i64]],
                    [call, "rt_w2p_cookie_get"],
                    ['if', ['==', ck_p, 0], [ret, 0]]
                ],
                [
                    'let*',
                    [
                        [sbuf, ptr, [alloca, 40]],
                        [ns_p, i64, ['+', ['ptr->i64', sbuf], 8]],
                        [cbuf, ptr, [alloca, 64]],
                        [nc_p, i64, ['ptr->i64', cbuf]],
                        [cmac_p, i64, ['+', nc_p, 32]],
                        [smac_rx, i64, ['ptr->i64', [alloca, 32]]],
                        [smac_exp, i64, ['ptr->i64', [alloca, 32]]]
                    ],
                    [
                        'let',
                        [[r1, i64, -4]],
                        [while, ['==', r1, -4], ['set!', r1, [sys, recvfrom, fd, ['ptr->i64', sbuf], 40, 256, 0, 0]]],
                        [
                            'if',
                            ['!=', r1, 40],
                            [
                                progn,
                                ['if', ['==', r1, 0], [ret, 2]],
                                ['if', ['>', r1, 0], [ret, 4]],
                                ['if', ['==', r1, -11], [ret, 3]],
                                [ret, 5]
                            ]
                        ]
                    ],
                    [
                        'if',
                        [
                            '!=',
                            [load, i64, sbuf, 0],
                            [load, i64, ['i64->ptr', ['val->i64', [data, "rt_d_w2p_nsec_magic"]]], 0]
                        ],
                        [ret, 0]
                    ],
                    ['if', ['!=', [sys, getrandom, nc_p, 32, 0], 32], [ret, 0]],
                    [
                        'if',
                        ['==', [call, "rt_w2p_mac", ['val->i64', [data, "rt_d_w2p_nsec_lbl_c"]], ns_p, nc_p, cmac_p], 0],
                        [ret, 0]
                    ],
                    [
                        'let',
                        [[wn3, i64, [call, "rt_w1s_now_ns"]]],
                        ['if', ['<', wn3, 0], [ret, 0]],
                        ['if', ['<', [call, "rt_w2p_tcp_write_until", fd, nc_p, 64, ['+', wn3, 5000000000]], 0], [ret, 0]]
                    ],
                    [
                        'let',
                        [[r2, i64, -4]],
                        [while, ['==', r2, -4], ['set!', r2, [sys, recvfrom, fd, smac_rx, 32, 256, 0, 0]]],
                        ['if', ['!=', r2, 32], [ret, ['if', ['>', r2, 0], 2, 0]]]
                    ],
                    [
                        'if',
                        ['==', [call, "rt_w2p_mac", ['val->i64', [data, "rt_d_w2p_nsec_lbl_s"]], nc_p, ns_p, smac_exp], 0],
                        [ret, 0]
                    ],
                    ['if', ['==', [call, "rt_w2p_ct_eq", smac_exp, smac_rx, 32], 0], [ret, 0]],
                    [store, i64, tv, 0, 0],
                    [store, i64, tv, 8, 0],
                    ['if', ['<', [sys, setsockopt, fd, 1, 20, ['ptr->i64', tv], 16], 0], [ret, 0]],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_peer_lookup",
            [[nid, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [plk, i64, ['sym-addr', "rt_peer_lock"]],
                    [bkt, i64, ['and', nid, 255]],
                    [bkts, ptr, ['i64->ptr', ['sym-addr', "rt_peer_buckets"]]]
                ],
                ['call-void', "rt_spin_lock", plk],
                [
                    'let',
                    [[cur, i64, [loadx, i64, bkts, bkt, 8, 0]]],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            'if',
                            ['==', [load, i64, ['i64->ptr', cur], 0], nid],
                            [progn, ['call-void', "rt_spin_unlock", plk], [ret, cur]]
                        ],
                        ['set!', cur, [load, i64, ['i64->ptr', cur], 24]]
                    ],
                    ['call-void', "rt_spin_unlock", plk],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_validate_wire",
            [[cur, i64], ['end', i64], [depth, i64], [sym_bgt_ptr, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['>=', depth, 256], ['u>=', cur, 'end']], [ret, 0]],
            [
                'let*',
                [[bp, ptr, ['i64->ptr', sym_bgt_ptr]], [nb, i64, ['-', [load, i64, bp, 8], 1]]],
                ['if', ['<', nb, 0], [ret, 0]],
                [store, i64, bp, 8, nb]
            ],
            [
                'let',
                [[op, i64, [zext, i64, [load, i8, ['i64->ptr', cur], 0]]]],
                ['set!', cur, ['+', cur, 1]],
                [
                    'if',
                    ['==', op, 1],
                    [
                        progn,
                        ['if', ['u>', ['+', cur, 8], 'end'], [ret, 0]],
                        [
                            'let',
                            [[xv, i64, [load, i64, ['i64->ptr', cur], 0]]],
                            ['if', ['!=', [sar, [shl, xv, 3], 3], xv], [ret, 0]],
                            [ret, ['+', cur, 8]]
                        ]
                    ]
                ],
                ['if', ['==', op, 0], [ret, cur]],
                [
                    'if',
                    ['==', op, 5],
                    [
                        'let',
                        [[c, i64, cur], [bp, ptr, ['i64->ptr', sym_bgt_ptr]], [d1, i64, ['+', depth, 1]]],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let',
                                [[handled, i64, 0]],
                                [
                                    'if',
                                    ['and', ['<', d1, 256], ['u<', c, 'end']],
                                    [
                                        'let',
                                        [[eop, i64, [zext, i64, [load, i8, ['i64->ptr', c], 0]]]],
                                        [
                                            'if',
                                            ['==', eop, 0],
                                            [
                                                'let',
                                                [[nb1, i64, ['-', [load, i64, bp, 8], 1]]],
                                                ['if', ['<', nb1, 0], [ret, 0]],
                                                [store, i64, bp, 8, nb1],
                                                ['set!', c, ['+', c, 1]],
                                                ['set!', handled, 1]
                                            ],
                                            [
                                                'if',
                                                ['and', ['==', eop, 1], ['u<=', ['+', c, 9], 'end']],
                                                [
                                                    'let',
                                                    [[nb1, i64, ['-', [load, i64, bp, 8], 1]], [xv, i64, [load, i64, ['i64->ptr', c], 1]]],
                                                    ['if', ['or', ['<', nb1, 0], ['!=', [sar, [shl, xv, 3], 3], xv]], [ret, 0]],
                                                    [store, i64, bp, 8, nb1],
                                                    ['set!', c, ['+', c, 9]],
                                                    ['set!', handled, 1]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                ['if', ['==', handled, 0], ['set!', c, [call, "rt_w2p_validate_wire", c, 'end', d1, sym_bgt_ptr]]]
                            ],
                            ['if', ['or', ['==', c, 0], ['u>=', c, 'end']], [ret, 0]],
                            [
                                'if',
                                ['==', [zext, i64, [load, i8, ['i64->ptr', c], 0]], 5],
                                [
                                    'let',
                                    [[nb2, i64, ['-', [load, i64, bp, 8], 1]]],
                                    ['if', ['<', nb2, 0], [ret, 0]],
                                    [store, i64, bp, 8, nb2],
                                    ['set!', c, ['+', c, 1]]
                                ],
                                [
                                    'if',
                                    ['and', ['<', d1, 256], ['==', [zext, i64, [load, i8, ['i64->ptr', c], 0]], 0]],
                                    [
                                        'let',
                                        [[nb3, i64, ['-', [load, i64, bp, 8], 1]]],
                                        ['if', ['<', nb3, 0], [ret, 0]],
                                        [store, i64, bp, 8, nb3],
                                        [ret, ['+', c, 1]]
                                    ],
                                    [ret, [call, "rt_w2p_validate_wire", c, 'end', d1, sym_bgt_ptr]]
                                ]
                            ]
                        ],
                        [ret, 0]
                    ]
                ],
                [
                    'if',
                    ['==', op, 3],
                    [
                        progn,
                        ['if', ['u>', ['+', cur, 4], 'end'], [ret, 0]],
                        [
                            'let',
                            [[n, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 0]]], [p0, i64, ['+', cur, 4]]],
                            [ret, ['if', ['u>', n, ['-', 'end', p0]], 0, ['+', p0, n]]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', op, 4],
                    [
                        progn,
                        [
                            'let',
                            [[bgt, i64, [load, i64, ['i64->ptr', sym_bgt_ptr], 0]]],
                            ['if', ['<=', bgt, 0], [ret, 0]],
                            [store, i64, ['i64->ptr', sym_bgt_ptr], 0, ['-', bgt, 1]]
                        ],
                        ['if', ['u>', ['+', cur, 4], 'end'], [ret, 0]],
                        [
                            'let',
                            [[n, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 0]]], [p0, i64, ['+', cur, 4]]],
                            ['if', ['or', ['u>', n, 4096], ['u>', n, ['-', 'end', p0]]], [ret, 0]],
                            [ret, ['+', p0, n]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['or', ['==', op, 6], ['==', op, 7]],
                    [
                        progn,
                        ['if', ['u>', ['+', cur, 4], 'end'], [ret, 0]],
                        [
                            'let*',
                            [
                                [cnt0, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 0]]],
                                [p0, i64, ['+', cur, 4]],
                                ['rem', i64, ['-', 'end', p0]]
                            ],
                            [
                                'if',
                                ['==', op, 7],
                                [
                                    'let',
                                    [[mb, i64, ['-', [load, i64, ['i64->ptr', sym_bgt_ptr], 16], cnt0]]],
                                    ['if', ['or', ['<', mb, 0], ['u>', cnt0, [shr, 'rem', 1]]], [ret, 0]],
                                    [store, i64, ['i64->ptr', sym_bgt_ptr], 16, mb],
                                    ['set!', cnt0, [shl, cnt0, 1]]
                                ],
                                [
                                    'if',
                                    ['or', ['u>', cnt0, 'rem'], ['u>', cnt0, [load, i64, ['i64->ptr', sym_bgt_ptr], 8]]],
                                    [ret, 0]
                                ]
                            ],
                            [
                                'let',
                                [[c, i64, p0], [i, i64, 0]],
                                [
                                    while,
                                    ['<', i, cnt0],
                                    ['set!', c, [call, "rt_w2p_validate_wire", c, 'end', ['+', depth, 1], sym_bgt_ptr]],
                                    ['if', ['==', c, 0], [ret, 0]],
                                    ['set!', i, ['+', i, 1]]
                                ],
                                [ret, c]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['or', ['==', op, 8], ['==', op, 11]],
                    [ret, ['if', ['u>', ['+', cur, 8], 'end'], 0, ['+', cur, 8]]]
                ],
                [
                    'if',
                    ['==', op, 2],
                    [
                        progn,
                        ['if', ['u>', ['+', cur, 12], 'end'], [ret, 0]],
                        [
                            'let*',
                            [
                                [sg, i64, [load, i64, ['i64->ptr', cur], 0]],
                                [nl, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 8]]],
                                [p0, i64, ['+', cur, 12]],
                                [lb, i64, [shl, nl, 2]]
                            ],
                            [
                                'if',
                                [
                                    'or',
                                    ['and', ['!=', sg, 1], ['!=', sg, -1]],
                                    ['==', nl, 0],
                                    ['u>', nl, 65536],
                                    ['u>', lb, ['-', 'end', p0]]
                                ],
                                [ret, 0]
                            ],
                            ['if', ['==', [loadx, i32, ['i64->ptr', p0], ['-', nl, 1], 4, 0], 0], [ret, 0]],
                            [ret, ['+', p0, lb]]
                        ]
                    ]
                ],
                [
                    'if',
                    [
                        'or',
                        ['==', op, 12],
                        ['==', op, 21],
                        ['==', op, 15],
                        ['==', op, 16],
                        ['==', op, 17],
                        ['==', op, 18]
                    ],
                    [
                        progn,
                        ['if', ['u>', ['+', cur, 4], 'end'], [ret, 0]],
                        [
                            'let*',
                            [
                                [cnt, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 0]]],
                                [p0, i64, ['+', cur, 4]],
                                [
                                    eb,
                                    i64,
                                    [
                                        'if',
                                        ['or', ['==', op, 12], ['==', op, 21]],
                                        8,
                                        ['if', ['or', ['==', op, 16], ['==', op, 17]], 4, 1]
                                    ]
                                ],
                                [
                                    maxc,
                                    i64,
                                    [
                                        'if',
                                        ['or', ['==', op, 12], ['==', op, 21]],
                                        33554430,
                                        [
                                            'if',
                                            ['or', ['==', op, 16], ['==', op, 17]],
                                            134217724,
                                            ['if', ['==', op, 15], 67108864, 268435456]
                                        ]
                                    ]
                                ],
                                [db, i64, ['*', cnt, eb]]
                            ],
                            ['if', ['or', ['u>', cnt, maxc], ['u>', db, ['-', 'end', p0]]], [ret, 0]],
                            [ret, ['+', p0, db]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['or', ['==', op, 13], ['==', op, 14]],
                    [
                        progn,
                        ['if', ['u>', ['+', cur, 4], 'end'], [ret, 0]],
                        [
                            'let',
                            [[nf, i64, [zext, i64, [load, i32, ['i64->ptr', cur], 0]]]],
                            ['if', ['u>', nf, 33554432], [ret, 0]],
                            [
                                'let',
                                [
                                    [c, i64, [call, "rt_w2p_validate_wire", ['+', cur, 4], 'end', ['+', depth, 1], sym_bgt_ptr]],
                                    [db, i64, [shl, nf, 3]]
                                ],
                                ['if', ['or', ['==', c, 0], ['u>', db, ['-', 'end', c]]], [ret, 0]],
                                [ret, ['+', c, db]]
                            ]
                        ]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2p_tcl_reserve",
            [[fd, i64], [tok, i64], [plen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [raw_ab, i64, ['and', ['+', plen, 4119], -4096]],
                    [nsz, i64, ['if', ['==', ['arch-id'], 1], 16384, 4096]],
                    [ab, i64, ['if', ['<=', raw_ab, nsz], nsz, raw_ab]],
                    [idx, i64, ['and', tok, 255]],
                    [gen, i64, [shr, tok, 8]],
                    [cslot, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_conn_pend"], [shl, idx, 3]]]],
                    [gptr, ptr, ['i64->ptr', ['sym-addr', "rt_remote_pend"]]],
                    [bms, i64, 1],
                    [waited, i64, 0],
                    [t0, i64, [call, "rt_w1s_now_ns"]],
                    [pfd, ptr, [alloca, 8]],
                    [ts, ptr, [alloca, 16]],
                    [avail, ptr, [alloca, 8]]
                ],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[c_ok, i64, 0], [after_c, i64, 0]],
                        [
                            'if',
                            ['==', idx, 0],
                            ['set!', c_ok, 1],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    'let*',
                                    [
                                        [cur, i64, ['load-acq', i64, cslot, 0]],
                                        [cgen, i64, ['and', [shr, cur, 48], 8191]],
                                        [cnt, i64, ['and', cur, 1099511627775]]
                                    ],
                                    ['if', ['!=', cgen, gen], [progn, ['set!', c_ok, 1], [break]]],
                                    ['if', ['and', ['!=', cnt, 0], ['u>', ['+', cnt, ab], 16777216]], [break]],
                                    [
                                        'let-mv',
                                        [[old, i64], [ok, b1]],
                                        [cas, i64, cslot, 0, cur, ['+', cur, ab]],
                                        ['if', ok, [progn, ['set!', c_ok, 1], ['set!', after_c, ['+', cnt, ab]], [break]]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['!=', c_ok, 0],
                            [
                                'let*',
                                [
                                    [gp, i64, [xadd, i64, gptr, 0, ab]],
                                    [gtot, i64, ['+', gp, ab]],
                                    [cap, i64, ['if', ['and', ['!=', idx, 0], ['u<=', after_c, 262144]], 301989888, 268435456]]
                                ],
                                ['if', ['u<=', gtot, cap], [ret, 1]],
                                [xadd, i64, gptr, 0, ['-', 0, ab]],
                                [
                                    'if',
                                    ['!=', idx, 0],
                                    [
                                        while,
                                        ['==', 1, 1],
                                        [
                                            'let*',
                                            [
                                                [cur, i64, ['load-acq', i64, cslot, 0]],
                                                [cgen, i64, ['and', [shr, cur, 48], 8191]],
                                                [cnt, i64, ['and', cur, 1099511627775]]
                                            ],
                                            ['if', ['or', ['!=', cgen, gen], ['u<', cnt, ab]], [break]],
                                            ['let-mv', [[old, i64], [ok, b1]], [cas, i64, cslot, 0, cur, ['-', cur, ab]], ['if', ok, [break]]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[now, i64, [call, "rt_w1s_now_ns"]]],
                            [
                                'if',
                                ['and', ['>=', t0, 0], ['>=', now, 0]],
                                ['if', ['>=', ['-', now, t0], 30000000000], [ret, 0]],
                                ['if', ['>=', waited, 30000], [ret, 0]]
                            ]
                        ],
                        [store, i32, pfd, 0, [trunc, i32, fd]],
                        [
                            impl,
                            [apple, [store, i16, pfd, 4, [trunc, i16, 0]]],
                            [portable, [store, i16, pfd, 4, [trunc, i16, 8192]]]
                        ],
                        [store, i16, pfd, 6, [trunc, i16, 0]],
                        [store, i64, ts, 0, 0],
                        [store, i64, ts, 8, ['*', bms, 1000000]],
                        [
                            'let',
                            [[prc, i64, [sys, ppoll, ['ptr->i64', pfd], 1, ['ptr->i64', ts], 0, 8]]],
                            ['if', ['==', prc, -4], [continue]],
                            ['if', ['<', prc, 0], [ret, 0]],
                            [
                                'if',
                                ['>', prc, 0],
                                [
                                    'let',
                                    [[rev, i64, ['and', [zext, i64, [load, i16, pfd, 6]], 65535]]],
                                    ['if', ['!=', ['and', rev, 56], 0], [ret, 0]],
                                    [
                                        'if',
                                        ['!=', ['and', rev, 8192], 0],
                                        [
                                            progn,
                                            [store, i64, avail, 0, 0],
                                            [
                                                'let',
                                                [[irc, i64, [sys, ioctl, fd, 21531, ['ptr->i64', avail]]]],
                                                ['if', ['and', ['>=', irc, 0], ['u<', [zext, i64, [load, i32, avail, 0]], plen]], [ret, 0]]
                                            ],
                                            [store, i64, ts, 0, 0],
                                            [store, i64, ts, 8, ['*', bms, 1000000]],
                                            ['sys-void', nanosleep, ['ptr->i64', ts], 0]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', waited, ['+', waited, bms]],
                        ['set!', bms, [shl, bms, 1]],
                        ['if', ['>', bms, 50], ['set!', bms, 50]]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2p_tcp_conn_loop",
            [[fd, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[cnt_a_i, i64, ['sym-addr', "rt_tcp_conn_cnt"]], [hs_ok, i64, 0], [tok, i64, 0], [claimed, i64, 0]],
                [
                    'if',
                    ['u<', ['load-acq', i64, ['i64->ptr', cnt_a_i], 0], 128],
                    ['set!', hs_ok, [call, "rt_w2p_nsec_server_hs", fd]]
                ],
                [
                    'if',
                    ['!=', hs_ok, 1],
                    [call, "rt_w2p_hs_rel", fd],
                    [
                        progn,
                        ['set!', tok, [call, "rt_w2p_cpend_claim"]],
                        ['set!', claimed, 1],
                        [
                            'let',
                            [[hdr_i, i64, ['ptr->i64', [alloca, 16]]], [bgt_i, i64, ['ptr->i64', [alloca, 24]]]],
                            [
                                while,
                                ['==', 1, 1],
                                ['if', ['==', [call, "rt_w2p_read_exact", fd, hdr_i, 12], 0], [break]],
                                [
                                    'let*',
                                    [
                                        [hp, ptr, ['i64->ptr', hdr_i]],
                                        [plen, i64, [zext, i64, [load, i32, hp, 0]]],
                                        [dst_pid, i64, [load, i64, hp, 4]]
                                    ],
                                    ['if', ['u>', plen, 16777216], [break]],
                                    ['if', ['==', [call, "rt_w2p_tcl_reserve", fd, tok, plen], 0], [break]],
                                    [
                                        'let',
                                        [[msg, i64, [call, "rt_w2p_msg_alloc", plen]]],
                                        [
                                            'if',
                                            ['==', msg, 0],
                                            [
                                                'let*',
                                                [
                                                    [raw_ab, i64, ['and', ['+', plen, 4119], -4096]],
                                                    [nsz, i64, ['if', ['==', ['arch-id'], 1], 16384, 4096]],
                                                    [ab, i64, ['if', ['<=', raw_ab, nsz], nsz, raw_ab]],
                                                    [cidx, i64, ['and', tok, 255]],
                                                    [cgen0, i64, [shr, tok, 8]]
                                                ],
                                                [xadd, i64, ['i64->ptr', ['sym-addr', "rt_remote_pend"]], 0, ['-', 0, ab]],
                                                [
                                                    'if',
                                                    ['!=', cidx, 0],
                                                    [
                                                        'let',
                                                        [[csp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_conn_pend"], [shl, cidx, 3]]]]],
                                                        [
                                                            while,
                                                            ['==', 1, 1],
                                                            [
                                                                'let*',
                                                                [
                                                                    [cur, i64, ['load-acq', i64, csp, 0]],
                                                                    [cg, i64, ['and', [shr, cur, 48], 8191]],
                                                                    [cnt, i64, ['and', cur, 1099511627775]]
                                                                ],
                                                                ['if', ['or', ['!=', cg, cgen0], ['u<', cnt, ab]], [break]],
                                                                ['let-mv', [[old, i64], [ok, b1]], [cas, i64, csp, 0, cur, ['-', cur, ab]], ['if', ok, [break]]]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                [break]
                                            ]
                                        ],
                                        [store, i64, ['i64->ptr', msg], 16, ['or', [shl, 1, 62], [shl, 1, 61], [shl, tok, 32], plen]],
                                        [
                                            'if',
                                            ['and', ['>', plen, 0], ['==', [call, "rt_w2p_read_exact", fd, ['+', msg, 24], plen], 0]],
                                            [progn, ['call-void', "rt_w2p_msg_free", msg], [break]]
                                        ],
                                        [store, i64, ['i64->ptr', bgt_i], 0, 1024],
                                        [store, i64, ['i64->ptr', bgt_i], 8, 262144],
                                        [store, i64, ['i64->ptr', bgt_i], 16, 65536],
                                        [
                                            'let',
                                            [[vend, i64, [call, "rt_w2p_validate_wire", ['+', msg, 24], ['+', ['+', msg, 24], plen], 0, bgt_i]]],
                                            [
                                                'if',
                                                ['!=', vend, ['+', ['+', msg, 24], plen]],
                                                [progn, ['call-void', "rt_w2p_msg_free", msg], [break]]
                                            ]
                                        ],
                                        [
                                            'let',
                                            [
                                                [dst_node, i64, [shr, dst_pid, 32]],
                                                [dst_local, i64, ['and', dst_pid, 4294967295]],
                                                [my_node, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]]
                                            ],
                                            [
                                                'if',
                                                ['==', dst_node, my_node],
                                                [
                                                    'let',
                                                    [[act, i64, [call, "rt_w2p_actor_lookup", dst_local]]],
                                                    [
                                                        'if',
                                                        ['or', ['==', act, 0], ['==', [call, "rt_w2p_actor_send_if_alive", act, msg], 0]],
                                                        ['call-void', "rt_w2p_msg_free", msg]
                                                    ]
                                                ],
                                                ['call-void', "rt_w2p_msg_free", msg]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['and', ['!=', claimed, 0], ['!=', ['and', tok, 255], 0]],
                    [
                        'let*',
                        [
                            [idx, i64, ['and', tok, 255]],
                            [sp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_conn_pend"], [shl, idx, 3]]]]
                        ],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let',
                                [[cur, i64, ['load-acq', i64, sp, 0]]],
                                [
                                    'let-mv',
                                    [[old, i64], [ok, b1]],
                                    [cas, i64, sp, 0, cur, ['and', cur, ['xor', -1, [shl, 1, 62]]]],
                                    ['if', ok, [break]]
                                ]
                            ]
                        ]
                    ]
                ],
                ['if', ['==', hs_ok, 1], [xadd, i64, ['i64->ptr', cnt_a_i], 0, -1]],
                ['sys-void', close, fd],
                [
                    'let*',
                    [
                        [tc, i64, ['tc-load', base]],
                        [sb, i64, [load, i64, ['i64->ptr', tc], 584]],
                        [ssz, i64, [load, i64, ['i64->ptr', tc], 592]],
                        [tid, i64, [call, "rt_pal_thread_handle"]]
                    ],
                    ['call-void', "rt_w2p_dead_push", sb, ssz, tc, tid]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_tcp_accept_loop",
            [[lfd, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [one_i, i64, ['ptr->i64', [alloca, 4]]],
                    [ts_i, i64, ['ptr->i64', [alloca, 16]]],
                    [pfd, i64, ['ptr->i64', [alloca, 8]]],
                    [pts, i64, ['ptr->i64', [alloca, 16]]]
                ],
                [store, i32, ['i64->ptr', one_i], 0, [trunc, i32, 1]],
                [store, i64, ['i64->ptr', ts_i], 0, 0],
                [store, i64, ['i64->ptr', ts_i], 8, 50000000],
                [impl, [apple, ['call-void', "rt_pal_fcntl_nonblock", lfd, 1]], [portable, [progn]]],
                [
                    while,
                    ['==', 1, 1],
                    ['call-void', "rt_w2p_reap_dead_threads"],
                    [
                        impl,
                        [
                            apple,
                            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0], 0], [break]],
                            [store, i32, ['i64->ptr', pfd], 0, [trunc, i32, lfd]],
                            [store, i16, ['i64->ptr', pfd], 4, [trunc, i16, 1]],
                            [store, i16, ['i64->ptr', pfd], 6, [trunc, i16, 0]],
                            [store, i64, ['i64->ptr', pts], 0, 0],
                            [store, i64, ['i64->ptr', pts], 8, 100000000],
                            [
                                'let',
                                [[prc, i64, [sys, ppoll, pfd, 1, pts, 0, 8]]],
                                ['if', ['or', ['==', prc, 0], ['==', prc, -4]], [continue]]
                            ],
                            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0], 0], [break]]
                        ],
                        [portable, [progn]]
                    ],
                    [
                        'let',
                        [[cfd, i64, [sys, accept4, lfd, 0, 0, 524288]]],
                        ['if', ['==', cfd, -4], [continue]],
                        [impl, [apple, ['if', ['==', cfd, -11], [continue]]], [portable, [progn]]],
                        [
                            'if',
                            ['<', cfd, 0],
                            [
                                progn,
                                ['if', ['or', ['==', cfd, -9], ['==', cfd, -22], ['==', cfd, -88]], [break]],
                                ['sys-void', nanosleep, ts_i, 0],
                                [continue]
                            ]
                        ],
                        ['if', ['==', [call, "rt_w2p_hs_reg", cfd], 0], [progn, ['sys-void', close, cfd], [continue]]],
                        ['sys-void', setsockopt, cfd, 6, 1, one_i, 4],
                        [
                            impl,
                            [
                                apple,
                                [
                                    'let',
                                    [[tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]]],
                                    ['if', ['==', tc, 0], [progn, [call, "rt_w2p_hs_rel", cfd], ['sys-void', close, cfd], [continue]]],
                                    [store, i64, ['i64->ptr', tc], 584, 0],
                                    [store, i64, ['i64->ptr', tc], 592, 0],
                                    [
                                        'let',
                                        [
                                            [
                                                tid,
                                                i64,
                                                [
                                                    call,
                                                    "rt_pal_thread_spawn_tc_lib",
                                                    ['sym-addr', "rt_w2p_tcp_conn_loop"],
                                                    cfd,
                                                    tc,
                                                    ['ptr->i64', [alloca, 8]],
                                                    1
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['<', tid, 0],
                                            [progn, ['sys-void', munmap, tc, 131072], [call, "rt_w2p_hs_rel", cfd], ['sys-void', close, cfd]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                portable,
                                [
                                    'let',
                                    [[stk, i64, [sys, mmap, 0, 2097152, 3, 34, -1, 0]]],
                                    [
                                        'if',
                                        ['or', ['<=', stk, 0], ['u>', stk, -4096]],
                                        [progn, [call, "rt_w2p_hs_rel", cfd], ['sys-void', close, cfd], [continue]]
                                    ],
                                    ['sys-void', mprotect, stk, 4096, 0],
                                    [
                                        'let',
                                        [[tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, ['+', stk, 131072], 0, 0, 0]]],
                                        [
                                            'if',
                                            ['==', tc, 0],
                                            [
                                                progn,
                                                ['sys-void', munmap, stk, 2097152],
                                                [call, "rt_w2p_hs_rel", cfd],
                                                ['sys-void', close, cfd],
                                                [continue]
                                            ]
                                        ],
                                        [store, i64, ['i64->ptr', tc], 584, stk],
                                        [store, i64, ['i64->ptr', tc], 592, 2097152],
                                        [
                                            'let',
                                            [
                                                [
                                                    tid,
                                                    i64,
                                                    [call, "rt_pal_spawn_thread", ['sym-addr', "rt_w2p_tcp_conn_loop"], cfd, stk, 2097152, tc, 1]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['u>', tid, -4096],
                                                [
                                                    progn,
                                                    ['sys-void', munmap, tc, 131072],
                                                    ['sys-void', munmap, stk, 2097152],
                                                    [call, "rt_w2p_hs_rel", cfd],
                                                    ['sys-void', close, cfd]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [[tc, i64, ['tc-load', base]]],
                    [
                        'call-void',
                        "rt_w2p_dead_push",
                        [load, i64, ['i64->ptr', tc], 584],
                        [load, i64, ['i64->ptr', tc], 592],
                        tc,
                        [call, "rt_pal_thread_handle"]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_node_listen",
            [[node_id, val], [port, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]], [ret, [nil]]]
            ],
            [
                'let',
                [[wn, i64, ['val->i64', node_id]], [wp, i64, ['val->i64', port]]],
                [
                    'if',
                    ['or', ['!=', ['and', wn, 7], 0], ['!=', ['and', wp, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'let',
                    [[ni, i64, [sar, wn, 3]], [pi, i64, [sar, wp, 3]]],
                    [
                        'if',
                        ['or', ['==', ni, 0], ['==', ni, 4294967295]],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_id0"]], [ret, [nil]]]
                    ],
                    [
                        'if',
                        ['or', ['<', ni, 0], ['u>', ni, 4294967295], ['<', pi, 0], ['>', pi, 65535]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    [
                        'let-mv',
                        [[ck_p, i64], [ck_l, i64]],
                        [call, "rt_w2p_cookie_get"],
                        [
                            'if',
                            ['==', ck_p, 0],
                            [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_cookie"]], [ret, [nil]]]
                        ]
                    ],
                    [
                        'let',
                        [[baddr, i64, [call, "rt_w2p_bind_addr"]]],
                        ['call-void', "rt_w2p_enter_multicore"],
                        [call, "rt_w2p_actor_ensure_self"],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0, ni],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_port"]], 0, pi],
                        [
                            'let',
                            [[lid, i64, ['and', ['tc-load', 'thread-kind'], 4294967295]]],
                            ['tc-store', 'thread-kind', ['or', [shl, ni, 32], lid]]
                        ],
                        [
                            'let',
                            [[fd, i64, [sys, socket, 2, 524289, 0]]],
                            [
                                'if',
                                ['<', fd, 0],
                                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_net_err"]], [ret, [nil]]]
                            ],
                            [
                                'let',
                                [[one, ptr, [alloca, 4]], [sa, ptr, [alloca, 16]]],
                                [store, i32, one, 0, [trunc, i32, 1]],
                                ['sys-void', setsockopt, fd, 1, 2, ['ptr->i64', one], 4],
                                [memset, sa, [trunc, i8, 0], 16],
                                [store, i16, sa, 0, [trunc, i16, 2]],
                                [store, i8, sa, 2, [trunc, i8, [shr, pi, 8]]],
                                [store, i8, sa, 3, [trunc, i8, pi]],
                                [store, i32, sa, 4, [trunc, i32, baddr]],
                                [
                                    'if',
                                    ['<', [sys, bind, fd, ['ptr->i64', sa], 16], 0],
                                    [
                                        progn,
                                        ['sys-void', close, fd],
                                        ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_net_err"]],
                                        [ret, [nil]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['<', [sys, listen, fd, 64], 0],
                                    [
                                        progn,
                                        ['sys-void', close, fd],
                                        ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_net_err"]],
                                        [ret, [nil]]
                                    ]
                                ],
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0, fd],
                                [
                                    impl,
                                    [
                                        apple,
                                        [
                                            'let',
                                            [[tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]]],
                                            [
                                                'if',
                                                ['==', tc, 0],
                                                [
                                                    progn,
                                                    ['sys-void', close, fd],
                                                    ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                                                    [ret, [nil]]
                                                ]
                                            ],
                                            [
                                                'let',
                                                [
                                                    [
                                                        tid,
                                                        i64,
                                                        [
                                                            call,
                                                            "rt_pal_thread_spawn_tc_lib",
                                                            ['sym-addr', "rt_w2p_tcp_accept_loop"],
                                                            fd,
                                                            tc,
                                                            ['ptr->i64', [alloca, 8]],
                                                            1
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    ['<', tid, 0],
                                                    [
                                                        progn,
                                                        ['sys-void', munmap, tc, 131072],
                                                        ['sys-void', close, fd],
                                                        ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                                                        [ret, [nil]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [ret, [true]]
                                    ],
                                    [
                                        portable,
                                        [
                                            'let',
                                            [[stk, i64, [sys, mmap, 0, 2097152, 3, 34, -1, 0]]],
                                            [
                                                'if',
                                                ['or', ['<=', stk, 0], ['u>', stk, -4096]],
                                                [
                                                    progn,
                                                    ['sys-void', close, fd],
                                                    ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                                                    [ret, [nil]]
                                                ]
                                            ],
                                            ['sys-void', mprotect, stk, 4096, 0],
                                            [
                                                'let',
                                                [[tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, ['+', stk, 131072], 0, 0, 0]]],
                                                [
                                                    'if',
                                                    ['==', tc, 0],
                                                    [
                                                        progn,
                                                        ['sys-void', munmap, stk, 2097152],
                                                        ['sys-void', close, fd],
                                                        ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                                                        [ret, [nil]]
                                                    ]
                                                ],
                                                [store, i64, ['i64->ptr', tc], 584, stk],
                                                [store, i64, ['i64->ptr', tc], 592, 2097152],
                                                [
                                                    'let',
                                                    [
                                                        [
                                                            tid,
                                                            i64,
                                                            [call, "rt_pal_spawn_thread", ['sym-addr', "rt_w2p_tcp_accept_loop"], fd, stk, 2097152, tc, 1]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        ['u>', tid, -4096],
                                                        [
                                                            progn,
                                                            ['sys-void', munmap, tc, 131072],
                                                            ['sys-void', munmap, stk, 2097152],
                                                            ['sys-void', close, fd],
                                                            ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                                                            [ret, [nil]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [ret, [true]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_node_connect",
            [[node_id, val], [host, val], [port, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]], [ret, [nil]]]
            ],
            [
                'let',
                [[wn, i64, ['val->i64', node_id]], [wh, i64, ['val->i64', host]], [wp, i64, ['val->i64', port]]],
                [
                    'if',
                    ['or', ['!=', ['and', wn, 7], 0], ['!=', ['and', wp, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                ['if', ['!=', ['and', wh, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let',
                    [[ni, i64, [sar, wn, 3]], [pi, i64, [sar, wp, 3]]],
                    [
                        'if',
                        ['or', ['==', ni, 0], ['==', ni, 4294967295]],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_id0"]], [ret, [nil]]]
                    ],
                    [
                        'if',
                        ['or', ['<', ni, 0], ['u>', ni, 4294967295], ['<', pi, 1], ['>', pi, 65535]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    [
                        'let-mv',
                        [[ck_p, i64], [ck_l, i64]],
                        [call, "rt_w2p_cookie_get"],
                        [
                            'if',
                            ['==', ck_p, 0],
                            [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_cookie"]], [ret, [nil]]]
                        ]
                    ],
                    ['call-void', "rt_w2p_enter_multicore"],
                    [call, "rt_w2p_actor_ensure_self"],
                    [
                        'let*',
                        [
                            [ho, i64, ['-', ['val->i64', host], 2]],
                            [hlen, i64, [load, i64, ['i64->ptr', ho], 8]],
                            [ip, i64, [call, "rt_w2p_parse_ipv4", ['+', ho, 16], hlen]]
                        ],
                        [
                            'if',
                            ['<', ip, 0],
                            [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_net_err"]], [ret, [nil]]]
                        ],
                        [
                            'let',
                            [[fd, i64, [sys, socket, 2, 524289, 0]]],
                            [
                                'if',
                                ['<', fd, 0],
                                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_net_err"]], [ret, [nil]]]
                            ],
                            [
                                'let',
                                [[one, ptr, [alloca, 4]], [sa, ptr, [alloca, 16]]],
                                [store, i32, one, 0, [trunc, i32, 1]],
                                ['sys-void', setsockopt, fd, 6, 1, ['ptr->i64', one], 4],
                                [memset, sa, [trunc, i8, 0], 16],
                                [store, i16, sa, 0, [trunc, i16, 2]],
                                [store, i8, sa, 2, [trunc, i8, [shr, pi, 8]]],
                                [store, i8, sa, 3, [trunc, i8, pi]],
                                [store, i32, sa, 4, [trunc, i32, ip]],
                                [
                                    while,
                                    ['==', 1, 1],
                                    [
                                        'let',
                                        [[crc, i64, [sys, connect, fd, ['ptr->i64', sa], 16]]],
                                        ['if', ['==', crc, -4], [continue]],
                                        [
                                            'if',
                                            ['<', crc, 0],
                                            [
                                                progn,
                                                ['sys-void', close, fd],
                                                ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_net_err"]],
                                                [ret, [nil]]
                                            ]
                                        ],
                                        [break]
                                    ]
                                ],
                                [
                                    'let',
                                    [[hrc, i64, [call, "rt_w2p_nsec_client_hs", fd]]],
                                    [
                                        'if',
                                        ['!=', hrc, 1],
                                        [
                                            progn,
                                            ['sys-void', close, fd],
                                            [
                                                'let',
                                                [[emsg, val, [data, "rt_d_w2p_msg_auth"]]],
                                                ['if', ['==', hrc, 2], ['set!', emsg, [data, "rt_d_w2p_msg_nc_cap"]]],
                                                ['if', ['==', hrc, 3], ['set!', emsg, [data, "rt_d_w2p_msg_nc_to"]]],
                                                ['if', ['==', hrc, 4], ['set!', emsg, [data, "rt_d_w2p_msg_nc_sh"]]],
                                                ['if', ['==', hrc, 5], ['set!', emsg, [data, "rt_d_w2p_msg_nc_rst"]]],
                                                ['call-void', "rt_fatal_str", emsg]
                                            ],
                                            [ret, [nil]]
                                        ]
                                    ]
                                ],
                                [
                                    'let*',
                                    [
                                        [plk, i64, ['sym-addr', "rt_peer_lock"]],
                                        [bkt, i64, ['and', ni, 255]],
                                        [bkts_i, i64, ['sym-addr', "rt_peer_buckets"]],
                                        [new_p, i64, 0]
                                    ],
                                    ['call-void', "rt_spin_lock", plk],
                                    ['call-void', "rt_w2p_tc_lock_set", 64],
                                    [
                                        'let',
                                        [[cur, i64, [loadx, i64, ['i64->ptr', bkts_i], bkt, 8, 0]]],
                                        [
                                            while,
                                            ['!=', cur, 0],
                                            ['if', ['==', [load, i64, ['i64->ptr', cur], 0], ni], [break]],
                                            ['set!', cur, [load, i64, ['i64->ptr', cur], 24]]
                                        ],
                                        [
                                            'if',
                                            ['!=', cur, 0],
                                            [
                                                progn,
                                                ['call-void', "rt_w2p_tc_lock_clr", 64],
                                                ['call-void', "rt_spin_unlock", plk],
                                                ['call-void', "rt_spin_lock", ['+', cur, 16]],
                                                [
                                                    'let',
                                                    [[old_fd, i64, ['load-acq', i64, ['i64->ptr', cur], 8]]],
                                                    ['store-rel', i64, ['i64->ptr', cur], 8, fd],
                                                    ['if', ['>=', old_fd, 0], ['sys-void', close, old_fd]]
                                                ],
                                                ['call-void', "rt_spin_unlock", ['+', cur, 16]],
                                                [ret, [true]]
                                            ]
                                        ],
                                        ['set!', new_p, [call, "rt_perm_alloc_try", 32]],
                                        [
                                            'if',
                                            ['==', new_p, 0],
                                            [
                                                progn,
                                                ['call-void', "rt_w2p_tc_lock_clr", 64],
                                                ['call-void', "rt_spin_unlock", plk],
                                                ['sys-void', close, fd],
                                                ['call-void', "rt_gc_oom"],
                                                [ret, [nil]]
                                            ]
                                        ],
                                        [
                                            'let',
                                            [[np, ptr, ['i64->ptr', new_p]]],
                                            [store, i64, np, 0, ni],
                                            ['store-rel', i64, np, 8, fd],
                                            [store, i64, np, 16, 0],
                                            [store, i64, np, 24, [loadx, i64, ['i64->ptr', bkts_i], bkt, 8, 0]],
                                            [storex, i64, ['i64->ptr', bkts_i], bkt, 8, 0, new_p]
                                        ],
                                        ['call-void', "rt_w2p_tc_lock_clr", 64],
                                        ['call-void', "rt_spin_unlock", plk],
                                        [ret, [true]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Returns the pool sizing helpers: the worker cap, the pmap-vec chunking width, growth of a running pool toward a
%% job's task count, and the park-time heap trim of idle workers.
xa_air_rt_w2p_pool_grow_routines() ->
    [
        [
            routine,
            "rt_w2p_pool_cap_of",
            [[ncpu, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[lim, i64, 7]],
                [impl, [static, ['set!', lim, 15]], [portable, [progn]]],
                [ret, ['if', ['<=', ncpu, 1], 1, ['if', ['>', ncpu, lim], lim, ['-', ncpu, 1]]]]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_chunk_workers",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[cap, i64, [shr, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0], 8]]],
                [ret, ['if', ['>', cap, 15], 15, ['if', ['<', cap, 1], 1, cap]]]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_grow",
            [[want, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [iv, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0]],
                    [cap, i64, [shr, iv, 8]],
                    [tgt, i64, ['if', ['<', want, cap], want, cap]]
                ],
                ['if', ['<=', tgt, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0]], [ret]],
                [
                    'let',
                    [[plk, i64, ['sym-addr', "rt_pool_lock"]]],
                    ['call-void', "rt_spin_lock", plk],
                    [
                        'let-mv',
                        [[wsz0, i64], [mfl0, i64]],
                        [call, "rt_w2p_pool_nursery_sz"],
                        [
                            'let',
                            [
                                [nw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0]],
                                [nid, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]],
                                [failed, i64, 0]
                            ],
                            [
                                while,
                                ['<', nw, tgt],
                                [
                                    'let',
                                    [
                                        [blk, i64, [sys, mmap, 0, 2228224, 3, 34, -1, 0]],
                                        [ns, i64, 0],
                                        [wsz, i64, wsz0],
                                        [mfl, i64, mfl0]
                                    ],
                                    ['if', ['or', ['<=', blk, 0], ['u>', blk, -4096]], [progn, ['set!', failed, 1], [break]]],
                                    [
                                        'if',
                                        ['<', [sys, mprotect, blk, 4096, 0], 0],
                                        [progn, ['sys-void', munmap, blk, 2228224], ['set!', failed, 1], [break]]
                                    ],
                                    ['set!', ns, [sys, mmap, 0, wsz, 3, mfl, -1, 0]],
                                    [
                                        'if',
                                        ['and', ['or', ['<=', ns, 0], ['u>', ns, -4096]], ['!=', mfl, 34]],
                                        [progn, ['set!', wsz, 16777216], ['set!', mfl, 34], ['set!', ns, [sys, mmap, 0, wsz, 3, 34, -1, 0]]]
                                    ],
                                    [
                                        'if',
                                        ['or', ['<=', ns, 0], ['u>', ns, -4096]],
                                        [progn, ['sys-void', munmap, blk, 2228224], ['set!', failed, 1], [break]]
                                    ],
                                    ['if', ['==', mfl, 16418], ['call-void', "rt_w1s_thp_hint", ns, wsz, 0]],
                                    [
                                        'let',
                                        [[os, i64, 0], [oe, i64, 0]],
                                        [
                                            'if',
                                            ['==', mfl, 16418],
                                            [
                                                'let*',
                                                [[osz, i64, [shl, wsz, 1]], [om, i64, [sys, mmap, 0, osz, 3, 16418, -1, 0]]],
                                                [
                                                    'if',
                                                    ['and', ['>', om, 0], ['u<=', om, -4096]],
                                                    [progn, ['set!', os, om], ['set!', oe, ['+', om, osz]]]
                                                ]
                                            ]
                                        ],
                                        [
                                            'let*',
                                            [
                                                [lid, i64, [call, "rt_w2p_alloc_local_id"]],
                                                [tc, i64, ['+', blk, 2097152]],
                                                [tp, ptr, ['i64->ptr', tc]]
                                            ],
                                            [store, i64, tp, 0, tc],
                                            [store, i64, tp, 8, ['or', [shl, nid, 32], ['and', lid, 4294967295]]],
                                            [store, i64, tp, 16, ns],
                                            [store, i64, tp, 24, ['+', ns, wsz]],
                                            [store, i64, tp, 32, wsz],
                                            [store, i64, tp, 40, os],
                                            [store, i64, tp, 48, oe],
                                            [store, i64, tp, 56, os],
                                            [store, i64, tp, 64, 0],
                                            [store, i64, tp, 72, 0],
                                            [store, i64, tp, 80, wsz],
                                            [store, i64, tp, 120, 0],
                                            [store, i64, tp, 136, 0],
                                            [store, val, tp, 232, [nil]],
                                            [store, val, tp, 240, [nil]],
                                            [store, val, tp, 248, [nil]],
                                            [store, val, tp, 256, [nil]],
                                            [store, i64, tp, 272, 2],
                                            [store, i64, tp, 504, ['+', blk, 131072]],
                                            [store, val, tp, 65480, [nil]],
                                            [store, i64, tp, 69648, 0],
                                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, ['+', nw, 1]],
                                            [
                                                'let',
                                                [[tid, i64, 0]],
                                                [
                                                    impl,
                                                    [
                                                        apple,
                                                        [
                                                            'let*',
                                                            [
                                                                [hout, i64, ['ptr->i64', [alloca, 8]]],
                                                                [
                                                                    rc,
                                                                    i64,
                                                                    [call, "rt_pal_thread_spawn_tc_lib", ['sym-addr', "rt_pool_worker_entry"], 0, tc, hout, 0]
                                                                ]
                                                            ],
                                                            [
                                                                'set!',
                                                                tid,
                                                                [
                                                                    'if',
                                                                    ['<', rc, 0],
                                                                    rc,
                                                                    [
                                                                        'if',
                                                                        ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 0],
                                                                        0,
                                                                        ['or', [load, i64, ['i64->ptr', hout], 0], [shl, 1, 63]]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        android,
                                                        [
                                                            'let*',
                                                            [
                                                                [hout, i64, ['ptr->i64', [alloca, 8]]],
                                                                [rc, i64, [call, "rt_pal_thread_spawn_tc", ['sym-addr', "rt_pool_worker_entry"], 0, tc, hout]]
                                                            ],
                                                            ['set!', tid, ['if', ['<', rc, 0], rc, [load, i64, ['i64->ptr', hout], 0]]]
                                                        ]
                                                    ],
                                                    [
                                                        portable,
                                                        [
                                                            'set!',
                                                            tid,
                                                            [call, "rt_pal_spawn_thread", ['sym-addr', "rt_pool_worker_entry"], 0, blk, 2097152, tc, 0]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    ['u>', tid, -4096],
                                                    [
                                                        progn,
                                                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, nw],
                                                        ['if', ['and', ['!=', os, 0], ['u>', oe, os]], ['sys-void', munmap, os, ['-', oe, os]]],
                                                        ['sys-void', munmap, ns, wsz],
                                                        ['sys-void', munmap, blk, 2228224],
                                                        ['set!', failed, 1],
                                                        [break]
                                                    ]
                                                ],
                                                [
                                                    impl,
                                                    [static, [progn]],
                                                    [
                                                        linux,
                                                        [
                                                            'let',
                                                            [[ep, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_lib_pool_thr"], [shl, nw, 4]]]]],
                                                            [store, i64, ep, 0, tid],
                                                            [store, i64, ep, 8, tc]
                                                        ]
                                                    ],
                                                    [
                                                        android,
                                                        [
                                                            'let',
                                                            [[ep, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_lib_pool_thr"], [shl, nw, 4]]]]],
                                                            [store, i64, ep, 0, tid],
                                                            [store, i64, ep, 8, tc]
                                                        ]
                                                    ],
                                                    [
                                                        apple,
                                                        [
                                                            'if',
                                                            ['!=', tid, 0],
                                                            [
                                                                'let',
                                                                [[ep, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_lib_pool_thr"], [shl, nw, 4]]]]],
                                                                [store, i64, ep, 0, tid],
                                                                [store, i64, ep, 8, tc]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['set!', nw, ['+', nw, 1]]
                                ]
                            ],
                            [
                                'if',
                                ['!=', failed, 0],
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0, ['or', 1, [shl, nw, 8]]]
                            ],
                            ['call-void', "rt_spin_unlock", plk]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_park_trim",
            [[trim_gen, i64], [gen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [impl, [static, [progn]], [portable, [ret, -1]]],
            ['if', ['or', ['<', trim_gen, 0], ['==', trim_gen, gen]], [ret, trim_gen]],
            ['if', ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_opt_sbworker"]], 0], 0], [ret, -1]],
            [
                'let*',
                [
                    [ns, i64, ['tc-load', 'nursery-start']],
                    [ne, i64, ['tc-load', 'nursery-end']],
                    [os, i64, ['tc-load', 'old-start']],
                    [oe, i64, ['tc-load', 'old-end']],
                    [ks, i64, ['and', ['+', ns, 3145727], -2097152]],
                    [nlen, i64, ['and', ['-', ne, ks], -4096]],
                    [olen, i64, ['and', ['-', oe, os], -4096]]
                ],
                ['if', ['==', ns, 0], [ret, -1]],
                [
                    'if',
                    ['and', ['u>', ne, ks], ['>', nlen, 0]],
                    ['if', ['!=', [sys, madvise, ks, nlen, 4], 0], [ret, -1]]
                ],
                [
                    'if',
                    ['and', ['!=', os, 0], ['u>', oe, os], ['>', olen, 0]],
                    ['if', ['!=', [sys, madvise, os, olen, 4], 0], [ret, -1]]
                ],
                [ret, gen]
            ]
        ]
    ].

%% Public export concatenating all Wave 2 Parallel Alien-S v2 routine groups for AIR runtime assembly.
xa_air_rt_w2p_routines() ->
    xa_air_rt_w2p_concat(
        [
            xa_air_rt_w2p_lock_codec_routines(),
            xa_air_rt_w2p_sym_routines(),
            xa_air_rt_w2p_pool_routines(),
            xa_air_rt_w2p_actor_routines(),
            xa_air_rt_w2p_tcp_routines(),
            xa_air_rt_w2p_pool_grow_routines()
        ]
    ).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.


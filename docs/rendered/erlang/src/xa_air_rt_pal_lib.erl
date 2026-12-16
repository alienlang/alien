% [Alien pure view (erlang) | 33 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_pal_lib_raw/0, xa_air_rt_pal_lib_routines/0, xa_air_rt_pal_lib_routines_lazy/0, xa_air_rt_pal_fs_raw/0, xa_air_rt_pal_fs_routines/0, xa_air_rt_pal_fs_routines_lazy/0]).

%% Provide the C ABI version, lifecycle lock, error buffer, and slab cleanup.
% local
xa_air_rt_pal_lib_lifecycle_state() ->
    [
        [routine, "rt_lib_abi_version", nil, '->', [i64], [attrs, noguard, 'no-tc'], [ret, 1]],
        [
            routine,
            "rt_lib_lock_acquire",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    portable,
                    [
                        'let',
                        [[lp, ptr, ['i64->ptr', ['sym-addr', "rt_lib_lifecycle_lock"]]]],
                        [
                            while,
                            ['==', 1, 1],
                            ['let-mv', [[old, i64], [ok, b1]], [cas, i64, lp, 0, 0, 1], ['if', ok, [break]]],
                            ['spin-hint']
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_lock_release",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [portable, ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_lifecycle_lock"]], 0, 0]]
            ]
        ],
        [
            routine,
            "rt_lib_set_init_err",
            [[src_i, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    portable,
                    [
                        '$x9',
                        [dst, ['sym-addr', "rt_lib_init_errbuf"], i, 0],
                        [
                            '$x12',
                            src_i,
                            [
                                while,
                                ['<', i, 255],
                                [
                                    'let',
                                    [[b, i8, [load, i8, ['i64->ptr', ['+', src_i, i]], 0]]],
                                    ['$x13', [zext, i64, b], [break]],
                                    [store, i8, ['i64->ptr', ['+', dst, i]], 0, b],
                                    ['set!', i, ['+', i, 1]]
                                ]
                            ]
                        ],
                        ['$x4', ['i64->ptr', ['+', dst, i]], 0, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_free_perm_slabs",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    portable,
                    [
                        '$x9',
                        [cur, ['$x6', ['sym-addr', "rt_perm_chunk_head"], 0]],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                '$x9',
                                [nxt, [load, i64, ['i64->ptr', cur], 0], sz, [load, i64, ['i64->ptr', cur], 8]],
                                ['call-void', "rt_pal_munmap_raw", cur, sz],
                                ['set!', cur, nxt]
                            ]
                        ],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_perm_chunk_head"]], 0, 0],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_perm_ptr"]], 0, 0],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_perm_end"]], 0, 0],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_bss_str_cache"]], 0, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_free_scratch",
            [[sc, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            ['if', ['==', sc, 0], [ret]],
            [
                '$x9',
                [
                    ns,
                    [load, i64, ['i64->ptr', sc], 0],
                    nsz,
                    ['$x6', sc, 16],
                    os,
                    ['$x6', sc, 24],
                    oe,
                    ['$x6', sc, 32],
                    rb,
                    ['$x6', sc, 48],
                    rcap,
                    ['$x6', sc, 56],
                    nc,
                    [load, i64, ['i64->ptr', ['+', sc, 2152]], 0]
                ],
                ['if', ['and', ['!=', ns, 0], ['>', nsz, 0]], ['call-void', "rt_pal_munmap_raw", ns, nsz]],
                [
                    'if',
                    ['and', ['!=', os, 0], ['u>', oe, os]],
                    ['call-void', "rt_pal_munmap_raw", os, ['-', oe, os]]
                ],
                [
                    'if',
                    ['and', ['!=', rb, 0], ['>', rcap, 0]],
                    ['call-void', "rt_pal_munmap_raw", rb, [shl, rcap, 3]]
                ],
                ['call-void', "rt_w2p_poa_drop", ['+', sc, 2672]],
                ['$x15', ['u>', nc, 64], nc, 64],
                [
                    'let',
                    [[ci, i64, 0]],
                    [
                        while,
                        ['<', ci, nc],
                        [
                            '$x8',
                            [slot, ['+', ['+', sc, 2160], [shl, ci, 3]], ch, [load, i64, ['i64->ptr', slot], 0]],
                            [
                                '$x11',
                                ['!=', ch, 0],
                                [store, i64, ['i64->ptr', slot], 0, 0],
                                ['call-void', "rt_pal_munmap_raw", ch, 16384]
                            ]
                        ],
                        ['set!', ci, ['+', ci, 1]]
                    ]
                ],
                ['$x3', ['i64->ptr', sc], 0, 0, 8, 0, 24, 0, 32, 0, 48, 0, 56, 0],
                [store, i64, ['i64->ptr', ['+', sc, 2136]], 0, 0],
                [store, i64, ['i64->ptr', ['+', sc, 2144]], 0, 0],
                [store, i64, ['i64->ptr', ['+', sc, 2152]], 0, 0]
            ]
        ]
    ].

%% Release orphan messages and detach actors during lifecycle transitions.
% local
xa_air_rt_pal_lib_messages_and_actors() ->
    [
        [
            routine,
            "rt_lib_release_msgs",
            [[head, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    portable,
                    [
                        'let',
                        [[cur, i64, head], [oh, ptr, ['i64->ptr', ['sym-addr', "rt_lib_orphan_msgs"]]]],
                        [
                            while,
                            ['and', ['!=', cur, 0], ['!=', cur, 1]],
                            [
                                '$x9',
                                [
                                    nxt,
                                    [load, i64, ['i64->ptr', cur], 0],
                                    fl,
                                    [load, i64, ['i64->ptr', cur], 16],
                                    ab,
                                    [load, i64, ['i64->ptr', cur], 8]
                                ],
                                [
                                    '$x12',
                                    ['and', fl, 3746994889972252672],
                                    [
                                        'let',
                                        [[done, i64, 0]],
                                        [
                                            while,
                                            ['==', done, 0],
                                            [
                                                '$x9',
                                                [old, ['load-acq', i64, oh, 0]],
                                                [store, i64, ['i64->ptr', cur], 0, old],
                                                ['let-mv', [[o2, i64], [ok, b1]], [cas, i64, oh, 0, old, cur], ['if', ok, ['set!', done, 1]]]
                                            ]
                                        ]
                                    ],
                                    ['if', ['>', ab, 0], ['call-void', "rt_pal_munmap_raw", cur, ab]]
                                ],
                                ['set!', cur, nxt]
                            ]
                        ]
                    ],
                    [ret]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_drain_orphans",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [static, [ret]],
                [
                    portable,
                    [
                        'let',
                        [[oh, ptr, ['i64->ptr', ['sym-addr', "rt_lib_orphan_msgs"]]]],
                        ['$x13', ['load-acq', i64, oh, 0], [ret]],
                        [
                            '$x9',
                            [cur, [xchg, i64, oh, 0, 0]],
                            [
                                while,
                                ['!=', cur, 0],
                                [
                                    'let',
                                    [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                                    ['call-void', "rt_w2p_msg_free", cur],
                                    ['set!', cur, nxt]
                                ]
                            ]
                        ]
                    ],
                    [ret]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_free_orphans_raw",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    portable,
                    [
                        '$x9',
                        [
                            cur,
                            [xchg, i64, ['i64->ptr', ['sym-addr', "rt_lib_orphan_msgs"]], 0, 0],
                            nsz,
                            ['if', ['==', ['arch-id'], 1], 16384, 4096]
                        ],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                '$x9',
                                [nxt, [load, i64, ['i64->ptr', cur], 0], ab, [load, i64, ['i64->ptr', cur], 8]],
                                ['if', ['>=', ab, nsz], ['call-void', "rt_pal_munmap_raw", cur, ab]],
                                ['set!', cur, nxt]
                            ]
                        ]
                    ],
                    [ret]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_actor_detach",
            [[act, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    portable,
                    ['if', ['==', act, 0], [ret]],
                    [
                        'let*',
                        [
                            [ap, ptr, ['i64->ptr', act]],
                            [lid, i64, ['and', [load, i64, ap, 0], 4294967295]],
                            [alp, ptr, ['i64->ptr', ['sym-addr', "rt_actor_lock"]]],
                            [slot, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_actor_buckets"], [shl, ['and', lid, 1023], 3]]]],
                            [mlp, ptr, ['i64->ptr', ['+', act, 48]]]
                        ],
                        [while, ['!=', [xchg, i64, alp, 0, 1], 0], ['spin-hint']],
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
                        ['store-rel', i64, alp, 0, 0],
                        [while, ['!=', [xchg, i64, mlp, 0, 1], 0], ['spin-hint']],
                        ['store-rel', i64, ap, 40, 0],
                        ['store-rel', i64, mlp, 0, 0],
                        [
                            '$x9',
                            [stash, [load, i64, ap, 24]],
                            [store, i64, ap, 24, 0],
                            ['call-void', "rt_lib_release_msgs", stash]
                        ],
                        ['call-void', "rt_lib_release_msgs", [xchg, i64, ap, 16, 1]]
                    ],
                    [ret]
                ]
            ]
        ],
        [routine, "rt_lib_actor_detach_nopar", [[act, i64]], '->', nil, [attrs, noguard, 'no-tc'], [ret]]
    ].

%% Allocate, initialize, and destroy library thread contexts.
% local
xa_air_rt_pal_lib_thread_contexts() ->
    [
        [
            routine,
            "rt_lib_tc_free",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            ['if', ['==', tc, 0], [ret]],
            [
                '$x9',
                [eb_tab, ['$x6', ['+', tc, 73736], 0], eb_cap, ['$x6', ['+', tc, 73744], 0]],
                [
                    'if',
                    ['and', ['!=', eb_tab, 0], ['>', eb_cap, 0]],
                    [
                        '$x9',
                        [ei, 0],
                        [
                            while,
                            ['<', ei, eb_cap],
                            [
                                '$x9',
                                [est, ['and', ['$x6', ['+', eb_tab, [shl, ei, 6]], 0], 255]],
                                [
                                    'if',
                                    ['or', ['==', est, 1], ['==', est, 3]],
                                    ['$x9', ['_rc', [call, "rt_lib_eb_revoke_slot", tc, ei, 1, 1]], [progn]]
                                ]
                            ],
                            ['$x23', ei, 1]
                        ],
                        ['$x9', ['_mu', [call, "rt_pal_munmap_raw", eb_tab, [shl, eb_cap, 6]]], [progn]]
                    ]
                ],
                [
                    '$x11',
                    ['or', ['!=', eb_tab, 0], ['!=', ['$x6', ['+', tc, 73728], 0], 0]],
                    [store, i64, ['i64->ptr', ['+', tc, 73728]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', tc, 73736]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', tc, 73744]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', tc, 73752]], 0, 0]
                ]
            ],
            [
                '$x11',
                [
                    'or',
                    ['!=', [load, i64, ['i64->ptr', ['+', tc, 73696]], 0], 0],
                    ['!=', ['$x6', ['+', tc, 73704], 0], 0]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 73696]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 73704]], 0, 0],
                [
                    'let',
                    [[hi, i64, 0]],
                    [
                        while,
                        ['<', hi, 62],
                        ['$x9', [sb, ['+', ['+', tc, 72704], [shl, hi, 4]]], ['$x3', ['i64->ptr', sb], 0, 7, 8, 0]],
                        ['set!', hi, ['+', hi, 1]]
                    ]
                ]
            ],
            [
                '$x11',
                ['!=', [load, i64, ['i64->ptr', ['+', tc, 70048]], 0], 0],
                [store, i64, ['i64->ptr', ['+', tc, 70048]], 0, 0],
                ['call-void', "rt_lib_err_active_add", -1]
            ],
            [
                '$x9',
                [act, [load, i64, ['i64->ptr', ['+', tc, 264]], 0]],
                [
                    'if',
                    ['and', ['!=', act, 0], ['!=', ['load-acq', i64, ['i64->ptr', act], 40], 0]],
                    ['call-void', "rt_lib_actor_detach", act]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 264]], 0, 0]
            ],
            [
                '$x9',
                [cur, ['$x6', ['+', tc, 70064], 0]],
                [store, i64, ['i64->ptr', ['+', tc, 70064]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 74224]], 0, 0],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        '$x9',
                        [nxt, [load, i64, ['i64->ptr', cur], 0], sz, [load, i64, ['i64->ptr', cur], 8]],
                        [
                            'if',
                            ['==', sz, 1],
                            [progn, ['$x3', ['i64->ptr', cur], 16, 0, 24, 0, 32, 0]],
                            ['if', ['u>=', sz, 4096], ['call-void', "rt_pal_munmap_raw", cur, sz]]
                        ],
                        ['set!', cur, nxt]
                    ]
                ]
            ],
            ['call-void', "rt_w2p_sbin_release_all_tc", tc, 1],
            ['call-void', "rt_w1s_fut_weak_release_all", tc, 1],
            ['call-void', "rt_lib_free_scratch", [load, i64, ['i64->ptr', ['+', tc, 69640]], 0]],
            [
                '$x9',
                [rb, ['$x6', ['+', tc, 120], 0], rcap, ['$x6', ['+', tc, 136], 0]],
                [
                    'if',
                    ['and', ['!=', rb, 0], ['>', rcap, 0]],
                    ['call-void', "rt_pal_munmap_raw", rb, [shl, rcap, 3]]
                ]
            ],
            [
                '$x9',
                [os, [load, i64, ['i64->ptr', ['+', tc, 40]], 0], oe, [load, i64, ['i64->ptr', ['+', tc, 48]], 0]],
                [
                    'if',
                    ['and', ['!=', os, 0], ['u>', oe, os]],
                    ['call-void', "rt_pal_munmap_raw", os, ['-', oe, os]]
                ]
            ],
            [
                '$x9',
                [as, [load, i64, ['i64->ptr', ['+', tc, 64]], 0], ae, [load, i64, ['i64->ptr', ['+', tc, 72]], 0]],
                [
                    'if',
                    ['and', ['!=', as, 0], ['u>', ae, as]],
                    ['call-void', "rt_pal_munmap_raw", as, ['-', ae, as]]
                ]
            ],
            [
                '$x9',
                [ns, [load, i64, ['i64->ptr', ['+', tc, 16]], 0], ne, [load, i64, ['i64->ptr', ['+', tc, 24]], 0]],
                [
                    'if',
                    ['and', ['!=', ns, 0], ['u>', ne, ns]],
                    ['call-void', "rt_pal_munmap_raw", ns, ['-', ne, ns]]
                ]
            ],
            ['call-void', "rt_pal_munmap_raw", tc, 131072]
        ],
        [
            routine,
            "rt_lib_tc_destroy",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    portable,
                    ['if', ['==', tc, 0], [ret]],
                    ['call-void', "rt_lib_tc_free", tc],
                    ['call-void', "rt_lib_lock_acquire"],
                    [
                        'let*',
                        [[cp, ptr, ['i64->ptr', ['sym-addr', "rt_lib_tc_count"]]], [c, i64, [load, i64, cp, 0]]],
                        ['if', ['>', c, 0], [store, i64, cp, 0, ['-', c, 1]]]
                    ],
                    ['call-void', "rt_lib_lock_release"]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_alloc_tc_raw",
            [[non_main, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [slim, [call, "rt_pal_stack_limit_raw"]],
                ['if', ['==', slim, -1], [ret, 0]],
                [
                    '$x9',
                    [tc, [call, "rt_pal_mmap_anon_raw", 131072]],
                    ['if', ['or', ['<=', tc, 0], ['u>', tc, -4096]], [ret, 0]],
                    [
                        '$x9',
                        [nur, [call, "rt_pal_mmap_anon_raw", 4194304]],
                        [
                            '$x11',
                            ['or', ['<=', nur, 0], ['u>', nur, -4096]],
                            ['call-void', "rt_pal_munmap_raw", tc, 131072],
                            [ret, 0]
                        ],
                        [store, i64, ['i64->ptr', tc], 0, tc],
                        [store, i64, ['i64->ptr', ['+', tc, 16]], 0, nur],
                        [store, i64, ['i64->ptr', ['+', tc, 24]], 0, ['+', nur, 4194304]],
                        [store, i64, ['i64->ptr', ['+', tc, 32]], 0, 4194304],
                        [store, i64, ['i64->ptr', ['+', tc, 80]], 0, 4194304],
                        [store, i64, ['i64->ptr', ['+', tc, 272]], 0, non_main],
                        [store, i64, ['i64->ptr', ['+', tc, 320]], 0, 3],
                        [store, i64, ['i64->ptr', ['+', tc, 504]], 0, slim],
                        [store, i64, ['i64->ptr', ['+', tc, 73808]], 0, slim],
                        [store, i64, ['i64->ptr', ['+', tc, 70136]], 0, 1],
                        [store, i64, ['i64->ptr', ['+', tc, 70016]], 0, nur],
                        [store, i64, ['i64->ptr', ['+', tc, 70024]], 0, ['+', nur, 4194304]],
                        [ret, tc]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_init_main_tc",
            [['$x7', argc, argv, nursery_bytes]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[nur, i64, [call, "rt_pal_mmap_anon_raw", nursery_bytes]]],
                ['if', ['or', ['<=', nur, 0], ['u>', nur, -4096]], ['call-void', "rt_pal_exit", 1]],
                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_semi_size"]], 0, nursery_bytes],
                [
                    'let',
                    [['end', i64, ['+', nur, nursery_bytes]]],
                    ['tc-store', 'nursery-start', nur],
                    ['tc-store', 'nursery-end', 'end'],
                    ['tc-store', 'nursery-size', nursery_bytes],
                    ['tc-store', 'semi-size', nursery_bytes],
                    ['tc-store', 'ffi-saved-hp', nur],
                    ['tc-store', 'ffi-saved-hl', 'end'],
                    ['hp-set', nur],
                    ['hl-set', 'end']
                ],
                [store, i64, ['i64->ptr', ['sym-addr', "rt_cli_argc"]], 0, argc],
                [store, i64, ['i64->ptr', ['sym-addr', "rt_cli_argv"]], 0, argv],
                [store, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0, -7046029254386353131],
                [
                    'let',
                    [[tab, i64, [call, "rt_pal_mmap_anon_raw", 135168]]],
                    ['if', ['or', ['<=', tab, 0], ['u>', tab, -4096]], ['call-void', "rt_pal_exit", 1]],
                    [store, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0, tab]
                ],
                [
                    store,
                    i64,
                    ['i64->ptr', ['sym-addr', "rt_val_empty_str"]],
                    0,
                    ['+', ['sym-addr', "rt_str_empty"], 2]
                ],
                [
                    'let',
                    [[tv, val, [call, "rt_intern_buf", ['+', ['-', ['val->i64', [data, "rt_d_sym_t"]], 2], 16], 1]]],
                    [store, val, ['i64->ptr', ['sym-addr', "rt_val_t"]], 0, tv]
                ],
                ['tc-store', 'ffi-saved-hp', ['hp-get']],
                ['tc-store', 'ffi-saved-hl', ['hl-get']],
                ['tc-store', 'ffi-tramp-prev', 1]
            ]
        ]
    ].

%% Initialize shared globals and roll back partial library initialization.
% local
xa_air_rt_pal_lib_init_and_rollback() ->
    [
        [
            routine,
            "rt_lib_init_globals_on_tc",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [store, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0, -7046029254386353131],
            [
                'let',
                [[tab, i64, [call, "rt_pal_mmap_anon_raw", 135168]]],
                ['if', ['or', ['<=', tab, 0], ['u>', tab, -4096]], [progn, ['call-void', "rt_gc_oom"], [ret]]],
                [store, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0, tab]
            ],
            [
                store,
                i64,
                ['i64->ptr', ['sym-addr', "rt_val_empty_str"]],
                0,
                ['+', ['sym-addr', "rt_str_empty"], 2]
            ],
            [
                'let',
                [[tv, val, [call, "rt_intern_buf", ['+', ['-', ['val->i64', [data, "rt_d_sym_t"]], 2], 16], 1]]],
                [store, val, ['i64->ptr', ['sym-addr', "rt_val_t"]], 0, tv]
            ],
            ['call-void', "xa_init_program"],
            ['call-void', "rt_freeze_const_globals"]
        ],
        [
            routine,
            "rt_lib_release_globals",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    portable,
                    [
                        'let',
                        [[sb, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]]],
                        [
                            'if',
                            ['!=', sb, 0],
                            [
                                progn,
                                [store, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0, 0],
                                ['call-void', "rt_pal_munmap_raw", sb, 135168]
                            ]
                        ]
                    ],
                    [store, i64, ['i64->ptr', ['sym-addr', "rt_ffi_state_root"]], 0, 7],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0, 0],
                    ['call-void', "rt_lib_free_orphans_raw"],
                    ['call-void', "rt_lib_free_perm_slabs"],
                    [
                        'let',
                        [['_dr', i64, [call, "rt_w1s_slab_pool_op", 2, 0, 0]]],
                        ['call-void', "rt_pal_futex_table_destroy"]
                    ],
                    [ret]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_init_rollback",
            [[itc, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, -1]],
                ['acr-lib', [tailcall, "rt_acr_lib_init_rollback", itc]],
                [
                    portable,
                    [
                        '$x9',
                        [src, [call, "rt_lib_stop_threads"]],
                        ['if', ['!=', itc, 0], ['call-void', "rt_lib_tc_free", itc]],
                        ['if', ['!=', src, 0], [ret, -3]],
                        ['call-void', "rt_lib_release_globals"],
                        [ret, -1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_do_init",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, -1]],
                [
                    portable,
                    ['call-void', "rt_pal_init_fsgsbase"],
                    [
                        'let',
                        [[frc, i64, [call, "rt_pal_futex_table_init"]]],
                        [
                            '$x11',
                            ['!=', frc, 0],
                            [
                                'call-void',
                                "rt_lib_set_init_err",
                                ['+', ['-', ['val->i64', [data, "rt_d_lib_init_fail"]], 2], 16]
                            ],
                            [ret, -1]
                        ]
                    ],
                    [
                        'let',
                        [[itc, i64, [call, "rt_lib_alloc_tc_raw", 1]]],
                        [
                            '$x11',
                            ['==', itc, 0],
                            ['call-void', "rt_pal_futex_table_destroy"],
                            [
                                'call-void',
                                "rt_lib_set_init_err",
                                ['+', ['-', ['val->i64', [data, "rt_d_lib_init_fail"]], 2], 16]
                            ],
                            [ret, -4]
                        ],
                        [
                            'let',
                            [[irc, i64, [call, "rt_lib_run_init_on_tc", itc]]],
                            [
                                '$x12',
                                irc,
                                [
                                    progn,
                                    [
                                        'if',
                                        ['!=', [zext, i64, [load, i8, ['i64->ptr', ['+', itc, 65536]], 0]], 0],
                                        ['call-void', "rt_lib_set_init_err", ['+', itc, 65536]],
                                        [
                                            'call-void',
                                            "rt_lib_set_init_err",
                                            ['+', ['-', ['val->i64', [data, "rt_d_lib_init_fail"]], 2], 16]
                                        ]
                                    ],
                                    [
                                        '$x8',
                                        [rb, [call, "rt_lib_init_rollback", itc], eb, ['sym-addr', "rt_lib_init_errbuf"]],
                                        [
                                            '$x14',
                                            [
                                                'and',
                                                ['==', rb, -1],
                                                ['==', ['$x6', eb, 0], 8534075464491299923],
                                                ['==', ['$x29', ['i64->ptr', eb], 8], 1818653285]
                                            ],
                                            -4
                                        ],
                                        [ret, rb]
                                    ]
                                ]
                            ]
                        ],
                        ['call-void', "rt_lib_tc_free", itc]
                    ],
                    [
                        '$x9',
                        [
                            krc,
                            [
                                sext,
                                i64,
                                [
                                    trunc,
                                    i32,
                                    [
                                        'call-ext-raw',
                                        "pthread_key_create",
                                        0,
                                        ['sym-addr', "rt_lib_tc_key"],
                                        ['sym-addr', "rt_lib_tc_destroy"]
                                    ]
                                ]
                            ]
                        ],
                        [
                            '$x12',
                            krc,
                            [
                                progn,
                                [
                                    'call-void',
                                    "rt_lib_set_init_err",
                                    ['+', ['-', ['val->i64', [data, "rt_d_lib_init_fail"]], 2], 16]
                                ],
                                [ret, [call, "rt_lib_init_rollback", 0]]
                            ]
                        ]
                    ],
                    [ret, 0]
                ]
            ]
        ]
    ].

%% Serialize initialization and attach caller threads to the library runtime.
% local
xa_air_rt_pal_lib_init_and_attach() ->
    [
        [
            routine,
            "rt_lib_ensure_init",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, -1]],
                [
                    portable,
                    [
                        'let',
                        [[spins, i64, 0]],
                        [
                            while,
                            ['==', 1, 1],
                            ['call-void', "rt_lib_lock_acquire"],
                            [
                                'let',
                                [[st, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0]]],
                                ['if', ['==', st, 1], [progn, ['call-void', "rt_lib_lock_release"], [ret, 0]]],
                                [
                                    '$x13',
                                    st,
                                    [
                                        progn,
                                        [
                                            store,
                                            i64,
                                            ['i64->ptr', ['sym-addr', "rt_lib_init_owner"]],
                                            0,
                                            ['call-ext-raw', "pthread_self", 0]
                                        ],
                                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, 2],
                                        ['call-void', "rt_lib_lock_release"],
                                        [
                                            '$x9',
                                            [rc, [call, "rt_lib_do_init"]],
                                            ['call-void', "rt_lib_lock_acquire"],
                                            [store, i64, ['i64->ptr', ['sym-addr', "rt_lib_init_owner"]], 0, 0],
                                            [
                                                'if',
                                                ['==', rc, 0],
                                                [
                                                    progn,
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0, 1],
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0, 1],
                                                    [store, i8, ['i64->ptr', ['sym-addr', "rt_lib_init_errbuf"]], 0, [trunc, i8, 0]],
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, 1]
                                                ],
                                                [
                                                    'store-rel',
                                                    i64,
                                                    ['i64->ptr', ['sym-addr', "rt_lib_init_state"]],
                                                    0,
                                                    ['if', ['==', rc, -4], 0, rc]
                                                ]
                                            ],
                                            ['call-void', "rt_lib_lock_release"],
                                            [ret, ['if', ['==', rc, 0], 0, -1]]
                                        ]
                                    ]
                                ],
                                [
                                    '$x11',
                                    ['==', st, 2],
                                    [
                                        '$x11',
                                        ['==', ['$x6', ['sym-addr', "rt_lib_init_owner"], 0], ['call-ext-raw', "pthread_self", 0]],
                                        [
                                            'call-void',
                                            "rt_lib_set_init_err",
                                            ['+', ['-', ['val->i64', [data, "rt_d_lib_init_reent"]], 2], 16]
                                        ],
                                        ['call-void', "rt_lib_lock_release"],
                                        [ret, -1]
                                    ],
                                    ['call-void', "rt_lib_lock_release"],
                                    ['if', ['<', spins, 64], ['spin-hint'], ['call-void', "rt_pal_sched_yield_raw"]],
                                    ['set!', spins, ['+', spins, 1]],
                                    [continue]
                                ],
                                [
                                    'if',
                                    ['or', ['==', st, -2], ['==', st, 3]],
                                    [
                                        'call-void',
                                        "rt_lib_set_init_err",
                                        ['+', ['-', ['val->i64', [data, "rt_d_lib_shutdown_msg"]], 2], 16]
                                    ]
                                ],
                                ['call-void', "rt_lib_lock_release"],
                                [ret, -1]
                            ]
                        ],
                        [ret, -1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_init",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [tailcall, "rt_lib_ensure_init"]
        ],
        [
            routine,
            "rt_lib_attach_tc_slow",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, 0]],
                [
                    portable,
                    ['$x12', [call, "rt_lib_ensure_init"], [ret, 0]],
                    ['call-void', "rt_lib_lock_acquire"],
                    [
                        '$x11',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1],
                        [
                            'call-void',
                            "rt_lib_set_init_err",
                            ['+', ['-', ['val->i64', [data, "rt_d_lib_stopping_msg"]], 2], 16]
                        ],
                        ['call-void', "rt_lib_lock_release"],
                        [ret, 0]
                    ],
                    [
                        '$x8',
                        [
                            key,
                            [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0],
                            tc0,
                            ['call-ext-raw', "pthread_getspecific", 0, key]
                        ],
                        ['if', ['!=', tc0, 0], [progn, ['call-void', "rt_lib_lock_release"], [ret, tc0]]],
                        [
                            'let',
                            [[tc, i64, [call, "rt_lib_alloc_tc_raw", 1]]],
                            [
                                'if',
                                ['==', tc, 0],
                                [
                                    progn,
                                    [
                                        'call-void',
                                        "rt_lib_set_init_err",
                                        ['+', ['-', ['val->i64', [data, "rt_d_lib_attach_fail"]], 2], 16]
                                    ],
                                    ['call-void', "rt_lib_lock_release"],
                                    [ret, 0]
                                ]
                            ],
                            [
                                '$x9',
                                [src, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_setspecific", 0, key, tc]]]],
                                [
                                    'if',
                                    ['!=', src, 0],
                                    [
                                        progn,
                                        ['call-void', "rt_lib_tc_free", tc],
                                        [
                                            'call-void',
                                            "rt_lib_set_init_err",
                                            ['+', ['-', ['val->i64', [data, "rt_d_lib_attach_fail"]], 2], 16]
                                        ],
                                        ['call-void', "rt_lib_lock_release"],
                                        [ret, 0]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[cp, ptr, ['i64->ptr', ['sym-addr', "rt_lib_tc_count"]]]],
                                [store, i64, cp, 0, ['+', [load, i64, cp, 0], 1]]
                            ],
                            ['call-void', "rt_lib_lock_release"],
                            [ret, tc]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_attach_tc",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, 0]],
                [
                    portable,
                    [
                        'if',
                        ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1],
                        [
                            '$x8',
                            [
                                key,
                                [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0],
                                tc,
                                ['call-ext-raw', "pthread_getspecific", 0, key]
                            ],
                            ['if', ['!=', tc, 0], [ret, tc]]
                        ]
                    ],
                    [tailcall, "rt_lib_attach_tc_slow"]
                ]
            ]
        ]
    ].

%% Detach thread contexts and maintain thread stop bookkeeping.
% local
xa_air_rt_pal_lib_detach_and_stop_check() ->
    [
        [
            routine,
            "rt_lib_thread_detach",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, 0]],
                [
                    portable,
                    ['call-void', "rt_lib_lock_acquire"],
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1],
                        [progn, ['call-void', "rt_lib_lock_release"], [ret, 0]]
                    ],
                    [
                        '$x8',
                        [
                            key,
                            [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0],
                            tc,
                            ['call-ext-raw', "pthread_getspecific", 0, key]
                        ],
                        ['if', ['==', tc, 0], [progn, ['call-void', "rt_lib_lock_release"], [ret, 0]]],
                        [
                            '$x11',
                            [
                                'or',
                                ['!=', [load, i64, ['i64->ptr', ['+', tc, 70040]], 0], 0],
                                ['!=', [load, i64, ['i64->ptr', ['+', tc, 70072]], 0], 0],
                                ['!=', [load, i64, ['i64->ptr', ['+', tc, 73696]], 0], 0],
                                ['!=', ['$x6', ['+', tc, 73704], 0], 0],
                                ['!=', ['$x6', ['+', tc, 73752], 0], 0]
                            ],
                            ['call-void', "rt_lib_lock_release"],
                            [ret, -1]
                        ],
                        [
                            '$x9',
                            [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_setspecific", 0, key, 0]]]],
                            ['if', ['!=', rc, 0], [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]]
                        ],
                        ['call-void', "rt_lib_lock_release"],
                        ['call-void', "rt_lib_tc_free", tc],
                        ['call-void', "rt_lib_lock_acquire"],
                        [
                            'let*',
                            [[cp, ptr, ['i64->ptr', ['sym-addr', "rt_lib_tc_count"]]], [c, i64, [load, i64, cp, 0]]],
                            ['if', ['>', c, 0], [store, i64, cp, 0, ['-', c, 1]]]
                        ],
                        ['call-void', "rt_lib_lock_release"],
                        [ret, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_sched_yield_raw",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [impl, [apple, ['call-ext-raw-void', "sched_yield", 0]], [portable, ['sys-void', sched_yield]]]
        ],
        [
            routine,
            "rt_lib_thr_key_set",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    linux,
                    [store, i64, ['i64->ptr', ['+', tc, 70072]], 0, 1],
                    [
                        'if',
                        ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1],
                        [
                            'call-ext-raw-void',
                            "pthread_setspecific",
                            0,
                            [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0],
                            tc
                        ]
                    ],
                    [ret]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_lib_thr_key_clear",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    linux,
                    [
                        'let',
                        [[st, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0]]],
                        [
                            'if',
                            ['or', ['==', st, 1], ['==', st, 3]],
                            [
                                'let',
                                [[key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]]],
                                [
                                    'if',
                                    ['==', ['call-ext-raw', "pthread_getspecific", 0, key], tc],
                                    ['call-ext-raw-void', "pthread_setspecific", 0, key, 0]
                                ]
                            ]
                        ]
                    ],
                    [ret]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_lib_stop_check",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [static, [ret]],
                [
                    linux,
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0], 0],
                        ['call-void', "rt_fatal_str", [data, "rt_d_lib_stopping_msg"]]
                    ],
                    [ret]
                ],
                [
                    apple,
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0], 0],
                        ['call-void', "rt_fatal_str", [data, "rt_d_lib_stopping_msg"]]
                    ],
                    [ret]
                ],
                [
                    android,
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0], 0],
                        ['call-void', "rt_fatal_str", [data, "rt_d_lib_stopping_msg"]]
                    ],
                    [ret]
                ],
                [portable, [ret]]
            ]
        ]
    ].

%% Wake actors and evict pending handshakes during shutdown.
% local
xa_air_rt_pal_lib_wake_and_evict() ->
    [
        [
            routine,
            "rt_lib_wake_actors",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    linux,
                    [
                        '$x9',
                        [alp, ['sym-addr', "rt_actor_lock"], bkts, ['sym-addr', "rt_actor_buckets"], b, 0],
                        [while, ['!=', [xchg, i64, ['i64->ptr', alp], 0, 1], 0], ['spin-hint']],
                        [
                            while,
                            ['<', b, 1024],
                            [
                                '$x9',
                                [cur, ['load-acq', i64, ['i64->ptr', ['+', bkts, [shl, b, 3]]], 0]],
                                [
                                    while,
                                    ['!=', cur, 0],
                                    [xadd, i64, ['i64->ptr', cur], 32, 2],
                                    ['sys-void', futex, ['+', cur, 32], 129, 2147483647, 0, 0, 0],
                                    ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 8]]
                                ]
                            ],
                            ['set!', b, ['+', b, 1]]
                        ],
                        ['store-rel', i64, ['i64->ptr', alp], 0, 0]
                    ],
                    [ret]
                ],
                [
                    android,
                    [
                        '$x9',
                        [alp, ['sym-addr', "rt_actor_lock"], bkts, ['sym-addr', "rt_actor_buckets"], b, 0],
                        [while, ['!=', [xchg, i64, ['i64->ptr', alp], 0, 1], 0], ['spin-hint']],
                        [
                            while,
                            ['<', b, 1024],
                            [
                                '$x9',
                                [cur, ['load-acq', i64, ['i64->ptr', ['+', bkts, [shl, b, 3]]], 0]],
                                [
                                    while,
                                    ['!=', cur, 0],
                                    [xadd, i64, ['i64->ptr', cur], 32, 2],
                                    ['sys-void', futex, ['+', cur, 32], 129, 2147483647, 0, 0, 0],
                                    ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 8]]
                                ]
                            ],
                            ['set!', b, ['+', b, 1]]
                        ],
                        ['store-rel', i64, ['i64->ptr', alp], 0, 0]
                    ],
                    [ret]
                ],
                [
                    apple,
                    [
                        '$x9',
                        [alp, ['sym-addr', "rt_actor_lock"], bkts, ['sym-addr', "rt_actor_buckets"], b, 0],
                        [while, ['!=', [xchg, i64, ['i64->ptr', alp], 0, 1], 0], ['spin-hint']],
                        [
                            while,
                            ['<', b, 1024],
                            [
                                '$x9',
                                [cur, ['load-acq', i64, ['i64->ptr', ['+', bkts, [shl, b, 3]]], 0]],
                                [
                                    while,
                                    ['!=', cur, 0],
                                    [xadd, i64, ['i64->ptr', cur], 32, 2],
                                    ['call-void', "rt_pal_futex_wake", ['+', cur, 32], 2147483647],
                                    ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 8]]
                                ]
                            ],
                            ['set!', b, ['+', b, 1]]
                        ],
                        ['store-rel', i64, ['i64->ptr', alp], 0, 0]
                    ],
                    [ret]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_lib_evict_handshakes",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    linux,
                    [
                        '$x9',
                        [slots, ['sym-addr', "rt_hs_slots"], e_bit, [shl, 1, 40], i, 0],
                        [
                            while,
                            ['<', i, 32],
                            [
                                '$x8',
                                [sp, ['+', slots, [shl, i, 3]], cur, ['load-acq', i64, ['i64->ptr', sp], 0]],
                                [
                                    'if',
                                    ['and', ['!=', cur, 0], ['u<', cur, e_bit]],
                                    [
                                        'let-mv',
                                        [[old, i64], [ok, b1]],
                                        [cas, i64, ['i64->ptr', sp], 0, cur, ['or', cur, e_bit]],
                                        [
                                            '$x11',
                                            ok,
                                            ['sys-void', shutdown, ['-', cur, 1], 2],
                                            ['store-rel', i64, ['i64->ptr', sp], 0, ['or', cur, [shl, 1, 41]]]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [ret]
                ],
                [
                    android,
                    [
                        '$x9',
                        [slots, ['sym-addr', "rt_hs_slots"], e_bit, [shl, 1, 40], i, 0],
                        [
                            while,
                            ['<', i, 32],
                            [
                                '$x8',
                                [sp, ['+', slots, [shl, i, 3]], cur, ['load-acq', i64, ['i64->ptr', sp], 0]],
                                [
                                    'if',
                                    ['and', ['!=', cur, 0], ['u<', cur, e_bit]],
                                    [
                                        'let-mv',
                                        [[old, i64], [ok, b1]],
                                        [cas, i64, ['i64->ptr', sp], 0, cur, ['or', cur, e_bit]],
                                        [
                                            '$x11',
                                            ok,
                                            ['sys-void', shutdown, ['-', cur, 1], 2],
                                            ['store-rel', i64, ['i64->ptr', sp], 0, ['or', cur, [shl, 1, 41]]]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [ret]
                ],
                [
                    apple,
                    [
                        '$x9',
                        [slots, ['sym-addr', "rt_hs_slots"], e_bit, [shl, 1, 40], i, 0],
                        [
                            while,
                            ['<', i, 32],
                            [
                                '$x8',
                                [sp, ['+', slots, [shl, i, 3]], cur, ['load-acq', i64, ['i64->ptr', sp], 0]],
                                [
                                    'if',
                                    ['and', ['!=', cur, 0], ['u<', cur, e_bit]],
                                    [
                                        'let-mv',
                                        [[old, i64], [ok, b1]],
                                        [cas, i64, ['i64->ptr', sp], 0, cur, ['or', cur, e_bit]],
                                        [
                                            '$x11',
                                            ok,
                                            ['sys-void', shutdown, ['-', cur, 1], 2],
                                            ['store-rel', i64, ['i64->ptr', sp], 0, ['or', cur, [shl, 1, 41]]]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [ret]
                ],
                [portable, [ret]]
            ]
        ]
    ].

%% Reap actors and release message slab and transfer block storage.
% local
xa_air_rt_pal_lib_reap_and_free() ->
    [
        [
            routine,
            "rt_lib_reap_all",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    linux,
                    [
                        'let',
                        [
                            [lk, ptr, ['i64->ptr', ['sym-addr', "rt_dead_thr_lock"]]],
                            [hd, ptr, ['i64->ptr', ['sym-addr', "rt_dead_thr_head"]]]
                        ],
                        [while, ['!=', [xchg, i64, lk, 0, 1], 0], ['spin-hint']],
                        [
                            '$x9',
                            [cur, [load, i64, hd, 0]],
                            [store, i64, hd, 0, 0],
                            ['store-rel', i64, lk, 0, 0],
                            [
                                while,
                                ['!=', cur, 0],
                                [
                                    '$x9',
                                    [
                                        nxt,
                                        [load, i64, ['i64->ptr', cur], 32],
                                        sb,
                                        [load, i64, ['i64->ptr', cur], 0],
                                        ssz,
                                        [load, i64, ['i64->ptr', cur], 8],
                                        tc,
                                        [load, i64, ['i64->ptr', cur], 16],
                                        h,
                                        [load, i64, ['i64->ptr', cur], 24]
                                    ],
                                    ['call-void', "rt_pal_thread_join", h],
                                    ['if', ['!=', tc, 0], ['call-void', "rt_lib_tc_free", tc]],
                                    ['if', ['and', ['!=', sb, 0], ['>', ssz, 0]], ['call-void', "rt_pal_munmap_raw", sb, ssz]],
                                    ['set!', cur, nxt]
                                ]
                            ]
                        ]
                    ],
                    [ret]
                ],
                [
                    apple,
                    [
                        'let',
                        [
                            [lk, ptr, ['i64->ptr', ['sym-addr', "rt_dead_thr_lock"]]],
                            [hd, ptr, ['i64->ptr', ['sym-addr', "rt_dead_thr_head"]]]
                        ],
                        [while, ['!=', [xchg, i64, lk, 0, 1], 0], ['spin-hint']],
                        [
                            '$x9',
                            [cur, [load, i64, hd, 0]],
                            [store, i64, hd, 0, 0],
                            ['store-rel', i64, lk, 0, 0],
                            [
                                while,
                                ['!=', cur, 0],
                                [
                                    '$x9',
                                    [
                                        nxt,
                                        [load, i64, ['i64->ptr', cur], 32],
                                        sb,
                                        [load, i64, ['i64->ptr', cur], 0],
                                        ssz,
                                        [load, i64, ['i64->ptr', cur], 8],
                                        tc,
                                        [load, i64, ['i64->ptr', cur], 16],
                                        h,
                                        [load, i64, ['i64->ptr', cur], 24]
                                    ],
                                    ['call-void', "rt_pal_thread_join", h],
                                    [
                                        'if',
                                        ['and', ['>=', h, 0], ['!=', tc, 0]],
                                        [
                                            while,
                                            ['==', ['load-acq', i64, ['i64->ptr', ['+', tc, 192]], 0], 0],
                                            ['call-void', "rt_pal_sched_yield_raw"]
                                        ]
                                    ],
                                    ['if', ['!=', tc, 0], ['call-void', "rt_lib_tc_free", tc]],
                                    ['if', ['and', ['!=', sb, 0], ['>', ssz, 0]], ['call-void', "rt_pal_munmap_raw", sb, ssz]],
                                    ['set!', cur, nxt]
                                ]
                            ]
                        ]
                    ],
                    [ret]
                ],
                [
                    android,
                    [
                        'let',
                        [
                            [lk, ptr, ['i64->ptr', ['sym-addr', "rt_dead_thr_lock"]]],
                            [hd, ptr, ['i64->ptr', ['sym-addr', "rt_dead_thr_head"]]]
                        ],
                        [while, ['!=', [xchg, i64, lk, 0, 1], 0], ['spin-hint']],
                        [
                            '$x9',
                            [cur, [load, i64, hd, 0]],
                            [store, i64, hd, 0, 0],
                            ['store-rel', i64, lk, 0, 0],
                            [
                                while,
                                ['!=', cur, 0],
                                [
                                    '$x9',
                                    [
                                        nxt,
                                        [load, i64, ['i64->ptr', cur], 32],
                                        sb,
                                        [load, i64, ['i64->ptr', cur], 0],
                                        ssz,
                                        [load, i64, ['i64->ptr', cur], 8],
                                        tc,
                                        [load, i64, ['i64->ptr', cur], 16],
                                        h,
                                        [load, i64, ['i64->ptr', cur], 24]
                                    ],
                                    ['call-void', "rt_pal_thread_join", h],
                                    [
                                        'if',
                                        ['and', ['>=', h, 0], ['!=', tc, 0]],
                                        [
                                            while,
                                            ['==', ['load-acq', i64, ['i64->ptr', ['+', tc, 192]], 0], 0],
                                            ['call-void', "rt_pal_sched_yield_raw"]
                                        ]
                                    ],
                                    ['if', ['!=', tc, 0], ['call-void', "rt_lib_tc_free", tc]],
                                    ['if', ['and', ['!=', sb, 0], ['>', ssz, 0]], ['call-void', "rt_pal_munmap_raw", sb, ssz]],
                                    ['set!', cur, nxt]
                                ]
                            ]
                        ]
                    ],
                    [ret]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_lib_free_msg_slabs",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [hd, ['sym-addr', "rt_msg_slab_head"], nsz, ['if', ['==', ['arch-id'], 1], 16384, 4096], cur, 0],
                ['set!', cur, [load, i64, ['i64->ptr', hd], 0]],
                [store, i64, ['i64->ptr', hd], 0, 0],
                [store, i64, ['i64->ptr', ['sym-addr', "rt_msg_slab_cnt"]], 0, 0],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'let',
                        [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                        ['call-void', "rt_pal_munmap_raw", cur, nsz],
                        ['set!', cur, nxt]
                    ]
                ],
                [ret]
            ]
        ],
        [
            routine,
            "rt_lib_free_xf_blks",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [cls, 0],
                [
                    while,
                    ['<', cls, 5],
                    [
                        '$x8',
                        [
                            hd,
                            ['+', ['sym-addr', "rt_xf_blk_head"], [shl, cls, 3]],
                            bytes,
                            [shl, 65536, [shl, cls, 1]],
                            cur,
                            [load, i64, ['i64->ptr', hd], 0]
                        ],
                        [store, i64, ['i64->ptr', hd], 0, 0],
                        [store, i64, ['i64->ptr', ['+', ['sym-addr', "rt_xf_blk_cnt"], [shl, cls, 3]]], 0, 0],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                'let',
                                [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                                ['call-void', "rt_pal_munmap_raw", cur, bytes],
                                ['set!', cur, nxt]
                            ]
                        ]
                    ],
                    ['$x23', cls, 1]
                ],
                [ret]
            ]
        ]
    ].

%% Stop and drain library pool workers before teardown.
% local
xa_air_rt_pal_lib_stop_pool() ->
    [
        [
            routine,
            "rt_lib_stop_pool",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    linux,
                    [
                        '$x12',
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0],
                        [
                            '$x9',
                            [
                                nw,
                                ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0],
                                tab,
                                ['sym-addr', "rt_lib_pool_thr"],
                                i,
                                0
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 1],
                            [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_wake_seq"]], 0, 1],
                            ['sys-void', futex, ['sym-addr', "rt_pool_wake_seq"], 129, 2147483647, 0, 0, 0],
                            ['$x15', ['>', nw, 8], nw, 8],
                            [
                                while,
                                ['<', i, nw],
                                [
                                    '$x8',
                                    [
                                        ep,
                                        ['+', tab, [shl, i, 4]],
                                        h,
                                        [load, i64, ['i64->ptr', ep], 0],
                                        tc,
                                        [load, i64, ['i64->ptr', ep], 8]
                                    ],
                                    [
                                        '$x11',
                                        ['!=', h, 0],
                                        ['call-void', "rt_pal_thread_join", h],
                                        ['call-void', "rt_lib_tc_free", tc],
                                        ['call-void', "rt_pal_munmap_raw", ['-', tc, 2097152], 2097152]
                                    ],
                                    ['$x3', ['i64->ptr', ep], 0, 0, 8, 0]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 0]
                        ]
                    ],
                    [
                        '$x9',
                        [sc, [load, i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0]],
                        ['call-void', "rt_lib_free_scratch", sc],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0, 0]
                    ],
                    ['call-void', "rt_lib_free_msg_slabs"],
                    ['call-void', "rt_lib_free_xf_blks"],
                    [ret]
                ],
                [
                    apple,
                    [
                        '$x12',
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0],
                        [
                            '$x9',
                            [
                                nw,
                                ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0],
                                tab,
                                ['sym-addr', "rt_lib_pool_thr"],
                                i,
                                0
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 1],
                            [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_wake_seq"]], 0, 1],
                            ['call-void', "rt_pal_futex_wake", ['sym-addr', "rt_pool_wake_seq"], 2147483647],
                            ['$x15', ['>', nw, 8], nw, 8],
                            [
                                while,
                                ['<', i, nw],
                                [
                                    '$x8',
                                    [
                                        ep,
                                        ['+', tab, [shl, i, 4]],
                                        h,
                                        [load, i64, ['i64->ptr', ep], 0],
                                        tc,
                                        [load, i64, ['i64->ptr', ep], 8]
                                    ],
                                    [
                                        '$x11',
                                        ['!=', h, 0],
                                        ['call-void', "rt_pal_thread_join", h],
                                        ['call-void', "rt_lib_tc_free", tc],
                                        ['call-void', "rt_pal_munmap_raw", ['-', tc, 2097152], 2097152]
                                    ],
                                    ['$x3', ['i64->ptr', ep], 0, 0, 8, 0]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 0]
                        ]
                    ],
                    [
                        '$x9',
                        [sc, [load, i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0]],
                        ['call-void', "rt_lib_free_scratch", sc],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0, 0]
                    ],
                    ['call-void', "rt_lib_free_msg_slabs"],
                    ['call-void', "rt_lib_free_xf_blks"],
                    [ret]
                ],
                [
                    android,
                    [
                        '$x12',
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0],
                        [
                            '$x9',
                            [
                                nw,
                                ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0],
                                tab,
                                ['sym-addr', "rt_lib_pool_thr"],
                                i,
                                0
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 1],
                            [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_wake_seq"]], 0, 1],
                            ['sys-void', futex, ['sym-addr', "rt_pool_wake_seq"], 129, 2147483647, 0, 0, 0],
                            ['$x15', ['>', nw, 8], nw, 8],
                            [
                                while,
                                ['<', i, nw],
                                [
                                    '$x8',
                                    [
                                        ep,
                                        ['+', tab, [shl, i, 4]],
                                        h,
                                        [load, i64, ['i64->ptr', ep], 0],
                                        tc,
                                        [load, i64, ['i64->ptr', ep], 8]
                                    ],
                                    [
                                        '$x11',
                                        ['!=', h, 0],
                                        ['call-void', "rt_pal_thread_join", h],
                                        ['call-void', "rt_lib_tc_free", tc],
                                        ['call-void', "rt_pal_munmap_raw", ['-', tc, 2097152], 2097152]
                                    ],
                                    ['$x3', ['i64->ptr', ep], 0, 0, 8, 0]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 0]
                        ]
                    ],
                    [
                        '$x9',
                        [sc, [load, i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0]],
                        ['call-void', "rt_lib_free_scratch", sc],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0, 0]
                    ],
                    ['call-void', "rt_lib_free_msg_slabs"],
                    ['call-void', "rt_lib_free_xf_blks"],
                    [ret]
                ],
                [portable, [ret]]
            ]
        ]
    ].

%% Stop and join library actor threads before teardown.
% local
xa_air_rt_pal_lib_stop_threads() ->
    [
        [
            routine,
            "rt_lib_stop_threads",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, 0]],
                [
                    linux,
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 1],
                    ['call-void', "rt_lib_wake_actors"],
                    [
                        '$x9',
                        [lfd, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]],
                        ['if', ['>=', lfd, 0], ['sys-void', shutdown, lfd, 2]]
                    ],
                    ['call-void', "rt_lib_evict_handshakes"],
                    [
                        '$x9',
                        [waited, 0, ts, ['ptr->i64', [alloca, 16]]],
                        ['$x3', ['i64->ptr', ts], 0, 0, 8, 1000000],
                        [
                            while,
                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0], 0],
                            [
                                '$x11',
                                ['>=', waited, 5000],
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 0],
                                [ret, -1]
                            ],
                            [
                                '$x13',
                                ['and', waited, 63],
                                [progn, ['call-void', "rt_lib_wake_actors"], ['call-void', "rt_lib_evict_handshakes"]]
                            ],
                            ['sys-void', nanosleep, ts, 0],
                            ['set!', waited, ['+', waited, 1]]
                        ]
                    ],
                    ['call-void', "rt_lib_reap_all"],
                    [
                        '$x9',
                        [lfd2, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]],
                        [
                            '$x11',
                            ['>=', lfd2, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0, -1],
                            ['sys-void', close, lfd2]
                        ]
                    ],
                    ['call-void', "rt_lib_stop_pool"],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 0],
                    [ret, 0]
                ],
                [
                    apple,
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 1],
                    ['call-void', "rt_lib_wake_actors"],
                    [
                        '$x9',
                        [lfd, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]],
                        ['if', ['>=', lfd, 0], ['sys-void', shutdown, lfd, 2]]
                    ],
                    ['call-void', "rt_lib_evict_handshakes"],
                    [
                        '$x9',
                        [waited, 0, ts, ['ptr->i64', [alloca, 16]]],
                        ['$x3', ['i64->ptr', ts], 0, 0, 8, 1000000],
                        [
                            while,
                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0], 0],
                            [
                                '$x11',
                                ['>=', waited, 5000],
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 0],
                                [ret, -1]
                            ],
                            [
                                '$x13',
                                ['and', waited, 63],
                                [progn, ['call-void', "rt_lib_wake_actors"], ['call-void', "rt_lib_evict_handshakes"]]
                            ],
                            ['sys-void', nanosleep, ts, 0],
                            ['set!', waited, ['+', waited, 1]]
                        ]
                    ],
                    ['call-void', "rt_lib_reap_all"],
                    [
                        '$x9',
                        [lfd2, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]],
                        [
                            '$x11',
                            ['>=', lfd2, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0, -1],
                            ['sys-void', close, lfd2]
                        ]
                    ],
                    ['call-void', "rt_lib_stop_pool"],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 0],
                    [ret, 0]
                ],
                [
                    android,
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 1],
                    ['call-void', "rt_lib_wake_actors"],
                    [
                        '$x9',
                        [lfd, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]],
                        ['if', ['>=', lfd, 0], ['sys-void', shutdown, lfd, 2]]
                    ],
                    ['call-void', "rt_lib_evict_handshakes"],
                    [
                        '$x9',
                        [waited, 0, ts, ['ptr->i64', [alloca, 16]]],
                        ['$x3', ['i64->ptr', ts], 0, 0, 8, 1000000],
                        [
                            while,
                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0], 0],
                            [
                                '$x11',
                                ['>=', waited, 5000],
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 0],
                                [ret, -1]
                            ],
                            [
                                '$x13',
                                ['and', waited, 63],
                                [progn, ['call-void', "rt_lib_wake_actors"], ['call-void', "rt_lib_evict_handshakes"]]
                            ],
                            ['sys-void', nanosleep, ts, 0],
                            ['set!', waited, ['+', waited, 1]]
                        ]
                    ],
                    ['call-void', "rt_lib_reap_all"],
                    [
                        '$x9',
                        [lfd2, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]],
                        [
                            '$x11',
                            ['>=', lfd2, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0, -1],
                            ['sys-void', close, lfd2]
                        ]
                    ],
                    ['call-void', "rt_lib_stop_pool"],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 0],
                    [ret, 0]
                ],
                [portable, [ret, 0]]
            ]
        ],
        [routine, "rt_lib_stop_threads_nopar", nil, '->', [i64], [attrs, noguard, 'no-tc'], [ret, 0]]
    ].

%% Finish library shutdown and retrieve the current error string.
% local
xa_air_rt_pal_lib_shutdown_and_error() ->
    [
        [
            routine,
            "rt_lib_shutdown",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, 0]],
                [
                    portable,
                    ['call-void', "rt_lib_lock_acquire"],
                    [
                        'let',
                        [[st, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0]]],
                        ['if', ['==', st, -2], [progn, ['call-void', "rt_lib_lock_release"], [ret, 0]]],
                        [
                            'if',
                            ['==', st, 0],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -2],
                                ['call-void', "rt_lib_lock_release"],
                                [ret, 0]
                            ]
                        ],
                        [
                            '$x11',
                            ['==', st, -1],
                            [
                                'if',
                                [
                                    'or',
                                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0], 0],
                                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0], 0]
                                ],
                                [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -2],
                            ['call-void', "rt_lib_lock_release"],
                            [ret, 0]
                        ],
                        [
                            '$x11',
                            ['==', st, -3],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, 4],
                            ['call-void', "rt_lib_lock_release"],
                            [
                                '$x9',
                                [frc, [call, "rt_lib_stop_threads"]],
                                ['call-void', "rt_lib_lock_acquire"],
                                [
                                    '$x11',
                                    ['!=', frc, 0],
                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -3],
                                    ['call-void', "rt_lib_lock_release"],
                                    [ret, -1]
                                ],
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -2],
                                ['call-void', "rt_lib_release_globals"],
                                ['call-void', "rt_lib_lock_release"],
                                [ret, 0]
                            ]
                        ],
                        ['if', ['!=', st, 1], [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]],
                        [
                            'if',
                            ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_count"]], 0], 0],
                            [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]
                        ],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, 3],
                        ['call-void', "rt_lib_lock_release"]
                    ],
                    [
                        '$x9',
                        [src, [call, "rt_lib_stop_threads"]],
                        ['call-void', "rt_lib_lock_acquire"],
                        [
                            '$x11',
                            ['or', ['!=', src, 0], ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_count"]], 0], 0]],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, 1],
                            ['call-void', "rt_lib_lock_release"],
                            [ret, -1]
                        ]
                    ],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -2],
                    [
                        'let',
                        [[key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]]],
                        ['call-ext-raw-void', "pthread_key_delete", 0, key]
                    ],
                    ['call-void', "rt_lib_eb_reclaim_private"],
                    ['call-void', "rt_lib_release_globals"],
                    ['call-void', "rt_lib_lock_release"],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_last_error",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, 0]],
                [
                    portable,
                    ['call-void', "rt_lib_lock_acquire"],
                    [
                        '$x9',
                        [st, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], res, 0],
                        [
                            '$x13',
                            st,
                            [
                                '$x9',
                                [eb0, ['sym-addr', "rt_lib_init_errbuf"]],
                                ['$x12', ['$x5', ['i64->ptr', eb0], 0], ['set!', res, eb0]]
                            ],
                            [
                                'if',
                                ['!=', st, 1],
                                [
                                    'let',
                                    [[eb, i64, ['sym-addr', "rt_lib_init_errbuf"]]],
                                    ['if', ['!=', [zext, i64, [load, i8, ['i64->ptr', eb], 0]], 0], ['set!', res, eb]]
                                ],
                                [
                                    '$x8',
                                    [
                                        key,
                                        [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0],
                                        tc,
                                        ['call-ext-raw', "pthread_getspecific", 0, key]
                                    ],
                                    [
                                        'if',
                                        ['==', tc, 0],
                                        [
                                            'let',
                                            [[eb, i64, ['sym-addr', "rt_lib_init_errbuf"]]],
                                            ['if', ['!=', [zext, i64, [load, i8, ['i64->ptr', eb], 0]], 0], ['set!', res, eb]]
                                        ],
                                        ['if', ['!=', [load, i64, ['i64->ptr', ['+', tc, 70048]], 0], 0], ['set!', res, ['+', tc, 65536]]]
                                    ]
                                ]
                            ]
                        ],
                        ['call-void', "rt_lib_lock_release"],
                        [ret, res]
                    ]
                ]
            ]
        ]
    ].

%% Per-thread GC-rooted R1 library handle table: 62 slots at TC+72704..73695 (16B each: val @+0, meta @+8),
%% 64-bit live-slot bitmask at TC+73696, and 64-bit busy-slot bitmask at TC+73704.
%% Fail-closed on Tier-1 sandboxes (sandbox == 2), par-pool workers (non-main == 2), and ACR green actors (TC+122888 != 0).
% local
xa_air_rt_pal_ffi_handles_rw() ->
    [
        [
            routine,
            "rt_ffi_handle_bad_thread",
            nil,
            val,
            ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_handle_thread"]],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_ffi_handle_poison_busy",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                '$x8',
                [tc, ['tc-load', base], bm, ['$x6', ['+', tc, 73704], 0]],
                ['if', ['==', bm, 0], [ret]],
                [store, i64, ['i64->ptr', ['+', tc, 73704]], 0, 0],
                [
                    '$x9',
                    [lm, [load, i64, ['i64->ptr', ['+', tc, 73696]], 0], i, 0],
                    [
                        while,
                        ['<', i, 62],
                        [
                            '$x12',
                            ['and', bm, [shl, 1, i]],
                            [
                                '$x8',
                                [sb, ['+', ['+', tc, 72704], [shl, i, 4]], meta, [load, i64, ['i64->ptr', sb], 8]],
                                [
                                    '$x9',
                                    [prev, [load, i64, ['i64->ptr', sb], 0]],
                                    [store, val, ['i64->ptr', sb], 0, [nil]],
                                    ['call-void', "rt_lib_drop_idle_if_ten", tc, prev, 7]
                                ],
                                [store, i64, ['i64->ptr', sb], 8, ['or', ['and', meta, -5], 2]],
                                ['set!', lm, ['and', lm, ['xor', [shl, 1, i], -1]]]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [store, i64, ['i64->ptr', ['+', tc, 73696]], 0, lm]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_handle_new",
            [[v, val]],
            val,
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[tc, i64, ['tc-load', base]]],
                [
                    '$x16',
                    [
                        'or',
                        ['==', ['tc-load', 'non-main'], 2],
                        ['!=', [load, i64, ['i64->ptr', ['+', tc, 122888]], 0], 0]
                    ],
                    "rt_ffi_handle_bad_thread"
                ],
                [
                    '$x9',
                    [base, ['+', tc, 72704], i, 0],
                    [
                        while,
                        ['<', i, 62],
                        [
                            '$x8',
                            [sb, ['+', base, [shl, i, 4]], meta, [load, i64, ['i64->ptr', sb], 8]],
                            [
                                '$x13',
                                ['and', meta, 1],
                                [
                                    '$x8',
                                    [
                                        raw_g,
                                        ['+', [xadd, i64, ['i64->ptr', ['sym-addr', "rt_ffi_handle_next_gen"]], 0, 1], 1],
                                        ng0,
                                        ['and', raw_g, 281474976710655],
                                        ng,
                                        ['$x13', ng0, 1, ng0],
                                        depth,
                                        ['tc-load', 'arena-depth']
                                    ],
                                    [
                                        'if',
                                        ['>', depth, 0],
                                        [
                                            '$x9',
                                            [arr, ['+', tc, 63424], ai, 0],
                                            [
                                                while,
                                                ['<', ai, depth],
                                                [
                                                    '$x9',
                                                    [ent, ['+', arr, [shl, ai, 5]]],
                                                    [store, i64, ['i64->ptr', ent], 16, ['or', [load, i64, ['i64->ptr', ent], 16], 1]]
                                                ],
                                                ['set!', ai, ['+', ai, 1]]
                                            ]
                                        ]
                                    ],
                                    [store, val, ['i64->ptr', sb], 0, v],
                                    [store, i64, ['i64->ptr', sb], 8, ['or', [shl, ng, 8], 1]],
                                    [
                                        store,
                                        i64,
                                        ['i64->ptr', ['+', tc, 73696]],
                                        0,
                                        ['$x20', [load, i64, ['i64->ptr', ['+', tc, 73696]], 0], 1, i]
                                    ],
                                    [ret, ['fix-word', [shl, ['or', [shl, ng, 8], ['+', i, 1]], 3]]]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, ['fix-word', 0]]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_handle_get",
            [[h, val]],
            val,
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[tc, i64, ['tc-load', base]]],
                [
                    '$x16',
                    [
                        'or',
                        ['==', ['tc-load', 'non-main'], 2],
                        ['!=', [load, i64, ['i64->ptr', ['+', tc, 122888]], 0], 0]
                    ],
                    "rt_ffi_handle_bad_thread"
                ],
                [
                    'let',
                    [[hw, i64, ['val->i64', h]]],
                    ['if', ['!=', ['and', hw, 7], 0], [ret, [nil]]],
                    [
                        '$x8',
                        [tok, [sar, hw, 3], slot, ['-', ['and', tok, 255], 1], wgen, [shr, tok, 8]],
                        ['if', ['or', ['<=', tok, 0], ['<', slot, 0], ['>=', slot, 62], ['==', wgen, 0]], [ret, [nil]]],
                        [
                            '$x8',
                            [sb, ['+', ['+', tc, 72704], [shl, slot, 4]], meta, [load, i64, ['i64->ptr', sb], 8]],
                            [
                                '$x14',
                                ['or', ['!=', ['and', meta, 7], 1], ['!=', ['$x21', meta, 8, 281474976710655], wgen]],
                                [nil]
                            ],
                            [ret, [load, val, ['i64->ptr', sb], 0]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_handle_set",
            [[h, val], [v, val]],
            val,
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[tc, i64, ['tc-load', base]]],
                [
                    '$x16',
                    [
                        'or',
                        ['==', ['tc-load', 'non-main'], 2],
                        ['!=', [load, i64, ['i64->ptr', ['+', tc, 122888]], 0], 0]
                    ],
                    "rt_ffi_handle_bad_thread"
                ],
                [
                    'let',
                    [[hw, i64, ['val->i64', h]]],
                    ['if', ['!=', ['and', hw, 7], 0], [ret, ['fix-word', 0]]],
                    [
                        '$x8',
                        [tok, [sar, hw, 3], slot, ['-', ['and', tok, 255], 1], wgen, [shr, tok, 8]],
                        [
                            'if',
                            ['or', ['<=', tok, 0], ['<', slot, 0], ['>=', slot, 62], ['==', wgen, 0]],
                            [ret, ['fix-word', 0]]
                        ],
                        [
                            '$x8',
                            [sb, ['+', ['+', tc, 72704], [shl, slot, 4]], meta, [load, i64, ['i64->ptr', sb], 8]],
                            [
                                '$x14',
                                ['or', ['!=', ['and', meta, 7], 1], ['!=', ['$x21', meta, 8, 281474976710655], wgen]],
                                ['fix-word', 0]
                            ],
                            [
                                'let',
                                [[depth, i64, ['tc-load', 'arena-depth']]],
                                [
                                    'if',
                                    ['>', depth, 0],
                                    [
                                        '$x9',
                                        [arr, ['+', tc, 63424], ai, 0],
                                        [
                                            while,
                                            ['<', ai, depth],
                                            [
                                                '$x9',
                                                [ent, ['+', arr, [shl, ai, 5]]],
                                                [store, i64, ['i64->ptr', ent], 16, ['or', [load, i64, ['i64->ptr', ent], 16], 1]]
                                            ],
                                            ['set!', ai, ['+', ai, 1]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                '$x9',
                                [prev, [load, i64, ['i64->ptr', sb], 0]],
                                [store, val, ['i64->ptr', sb], 0, v],
                                ['call-void', "rt_lib_drop_idle_if_ten", tc, prev, ['val->i64', v]]
                            ],
                            [ret, ['fix-word', 8]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Per-thread R1 library handle busy-transition, poison, free, and status-query primitives.
% local
xa_air_rt_pal_ffi_handles_ctl() ->
    [
        [
            routine,
            "rt_ffi_handle_take",
            [[h, val]],
            val,
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[tc, i64, ['tc-load', base]]],
                [
                    '$x16',
                    [
                        'or',
                        ['==', ['tc-load', 'non-main'], 2],
                        ['!=', [load, i64, ['i64->ptr', ['+', tc, 122888]], 0], 0]
                    ],
                    "rt_ffi_handle_bad_thread"
                ],
                [
                    'let',
                    [[hw, i64, ['val->i64', h]]],
                    ['if', ['!=', ['and', hw, 7], 0], [ret, [nil]]],
                    [
                        '$x8',
                        [tok, [sar, hw, 3], slot, ['-', ['and', tok, 255], 1], wgen, [shr, tok, 8]],
                        ['if', ['or', ['<=', tok, 0], ['<', slot, 0], ['>=', slot, 62], ['==', wgen, 0]], [ret, [nil]]],
                        [
                            '$x8',
                            [sb, ['+', ['+', tc, 72704], [shl, slot, 4]], meta, [load, i64, ['i64->ptr', sb], 8]],
                            [
                                '$x14',
                                ['or', ['!=', ['and', meta, 7], 1], ['!=', ['$x21', meta, 8, 281474976710655], wgen]],
                                [nil]
                            ],
                            [store, i64, ['i64->ptr', sb], 8, ['or', meta, 4]],
                            [store, i64, ['i64->ptr', ['+', tc, 73704]], 0, ['$x20', ['$x6', ['+', tc, 73704], 0], 1, slot]],
                            [ret, [load, val, ['i64->ptr', sb], 0]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_handle_put",
            [[h, val], [v, val]],
            val,
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[tc, i64, ['tc-load', base]]],
                [
                    '$x16',
                    [
                        'or',
                        ['==', ['tc-load', 'non-main'], 2],
                        ['!=', [load, i64, ['i64->ptr', ['+', tc, 122888]], 0], 0]
                    ],
                    "rt_ffi_handle_bad_thread"
                ],
                [
                    'let',
                    [[hw, i64, ['val->i64', h]]],
                    ['if', ['!=', ['and', hw, 7], 0], [ret, ['fix-word', 0]]],
                    [
                        '$x8',
                        [tok, [sar, hw, 3], slot, ['-', ['and', tok, 255], 1], wgen, [shr, tok, 8]],
                        [
                            'if',
                            ['or', ['<=', tok, 0], ['<', slot, 0], ['>=', slot, 62], ['==', wgen, 0]],
                            [ret, ['fix-word', 0]]
                        ],
                        [
                            '$x8',
                            [sb, ['+', ['+', tc, 72704], [shl, slot, 4]], meta, [load, i64, ['i64->ptr', sb], 8]],
                            [
                                '$x14',
                                ['or', ['!=', ['and', meta, 7], 5], ['!=', ['$x21', meta, 8, 281474976710655], wgen]],
                                ['fix-word', 0]
                            ],
                            [
                                'let',
                                [[depth, i64, ['tc-load', 'arena-depth']]],
                                [
                                    'if',
                                    ['>', depth, 0],
                                    [
                                        '$x9',
                                        [arr, ['+', tc, 63424], ai, 0],
                                        [
                                            while,
                                            ['<', ai, depth],
                                            [
                                                '$x9',
                                                [ent, ['+', arr, [shl, ai, 5]]],
                                                [store, i64, ['i64->ptr', ent], 16, ['or', [load, i64, ['i64->ptr', ent], 16], 1]]
                                            ],
                                            ['set!', ai, ['+', ai, 1]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                '$x9',
                                [prev, [load, i64, ['i64->ptr', sb], 0]],
                                [store, val, ['i64->ptr', sb], 0, v],
                                ['call-void', "rt_lib_drop_idle_if_ten", tc, prev, ['val->i64', v]]
                            ],
                            [store, i64, ['i64->ptr', sb], 8, ['and', meta, -5]],
                            [
                                store,
                                i64,
                                ['i64->ptr', ['+', tc, 73704]],
                                0,
                                ['and', ['$x6', ['+', tc, 73704], 0], ['xor', [shl, 1, slot], -1]]
                            ],
                            [ret, ['fix-word', 8]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_handle_poison",
            [[h, val]],
            val,
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[tc, i64, ['tc-load', base]]],
                [
                    '$x16',
                    [
                        'or',
                        ['==', ['tc-load', 'non-main'], 2],
                        ['!=', [load, i64, ['i64->ptr', ['+', tc, 122888]], 0], 0]
                    ],
                    "rt_ffi_handle_bad_thread"
                ],
                [
                    'let',
                    [[hw, i64, ['val->i64', h]]],
                    ['if', ['!=', ['and', hw, 7], 0], [ret, ['fix-word', 0]]],
                    [
                        '$x8',
                        [tok, [sar, hw, 3], slot, ['-', ['and', tok, 255], 1], wgen, [shr, tok, 8]],
                        [
                            'if',
                            ['or', ['<=', tok, 0], ['<', slot, 0], ['>=', slot, 62], ['==', wgen, 0]],
                            [ret, ['fix-word', 0]]
                        ],
                        [
                            '$x8',
                            [sb, ['+', ['+', tc, 72704], [shl, slot, 4]], meta, [load, i64, ['i64->ptr', sb], 8]],
                            [
                                '$x14',
                                ['or', ['==', ['and', meta, 1], 0], ['!=', ['$x21', meta, 8, 281474976710655], wgen]],
                                ['fix-word', 0]
                            ],
                            [
                                '$x9',
                                [prev, [load, i64, ['i64->ptr', sb], 0]],
                                [store, val, ['i64->ptr', sb], 0, [nil]],
                                ['call-void', "rt_lib_drop_idle_if_ten", tc, prev, 7]
                            ],
                            [store, i64, ['i64->ptr', sb], 8, ['or', ['and', meta, -5], 2]],
                            [
                                store,
                                i64,
                                ['i64->ptr', ['+', tc, 73696]],
                                0,
                                ['and', [load, i64, ['i64->ptr', ['+', tc, 73696]], 0], ['xor', [shl, 1, slot], -1]]
                            ],
                            [
                                store,
                                i64,
                                ['i64->ptr', ['+', tc, 73704]],
                                0,
                                ['and', ['$x6', ['+', tc, 73704], 0], ['xor', [shl, 1, slot], -1]]
                            ],
                            [ret, ['fix-word', 8]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_handle_free",
            [[h, val]],
            val,
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[tc, i64, ['tc-load', base]]],
                [
                    '$x16',
                    [
                        'or',
                        ['==', ['tc-load', 'non-main'], 2],
                        ['!=', [load, i64, ['i64->ptr', ['+', tc, 122888]], 0], 0]
                    ],
                    "rt_ffi_handle_bad_thread"
                ],
                [
                    'let',
                    [[hw, i64, ['val->i64', h]]],
                    ['if', ['!=', ['and', hw, 7], 0], [ret, ['fix-word', 0]]],
                    [
                        '$x8',
                        [tok, [sar, hw, 3], slot, ['-', ['and', tok, 255], 1], wgen, [shr, tok, 8]],
                        [
                            'if',
                            ['or', ['<=', tok, 0], ['<', slot, 0], ['>=', slot, 62], ['==', wgen, 0]],
                            [ret, ['fix-word', 0]]
                        ],
                        [
                            '$x8',
                            [sb, ['+', ['+', tc, 72704], [shl, slot, 4]], meta, [load, i64, ['i64->ptr', sb], 8]],
                            [
                                '$x14',
                                [
                                    'or',
                                    ['==', ['and', meta, 1], 0],
                                    ['!=', ['and', meta, 4], 0],
                                    ['!=', ['$x21', meta, 8, 281474976710655], wgen]
                                ],
                                ['fix-word', 0]
                            ],
                            [
                                '$x9',
                                [prev, [load, i64, ['i64->ptr', sb], 0]],
                                [store, val, ['i64->ptr', sb], 0, [nil]],
                                ['call-void', "rt_lib_drop_idle_if_ten", tc, prev, 7]
                            ],
                            [store, i64, ['i64->ptr', sb], 8, ['and', meta, -8]],
                            [
                                store,
                                i64,
                                ['i64->ptr', ['+', tc, 73696]],
                                0,
                                ['and', [load, i64, ['i64->ptr', ['+', tc, 73696]], 0], ['xor', [shl, 1, slot], -1]]
                            ],
                            [ret, ['fix-word', 8]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_handle_valid_p",
            [[h, val]],
            val,
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[tc, i64, ['tc-load', base]]],
                [
                    '$x16',
                    [
                        'or',
                        ['==', ['tc-load', 'non-main'], 2],
                        ['!=', [load, i64, ['i64->ptr', ['+', tc, 122888]], 0], 0]
                    ],
                    "rt_ffi_handle_bad_thread"
                ],
                [
                    'let',
                    [[hw, i64, ['val->i64', h]]],
                    ['if', ['!=', ['and', hw, 7], 0], [ret, ['fix-word', 0]]],
                    [
                        '$x8',
                        [tok, [sar, hw, 3], slot, ['-', ['and', tok, 255], 1], wgen, [shr, tok, 8]],
                        [
                            'if',
                            ['or', ['<=', tok, 0], ['<', slot, 0], ['>=', slot, 62], ['==', wgen, 0]],
                            [ret, ['fix-word', 0]]
                        ],
                        [
                            '$x8',
                            [sb, ['+', ['+', tc, 72704], [shl, slot, 4]], meta, [load, i64, ['i64->ptr', sb], 8]],
                            [
                                '$x14',
                                ['or', ['==', ['and', meta, 1], 0], ['!=', ['$x21', meta, 8, 281474976710655], wgen]],
                                ['fix-word', 0]
                            ],
                            ['$x12', ['and', meta, 2], [ret, ['fix-word', -8]]],
                            ['$x12', ['and', meta, 4], [ret, ['fix-word', 16]]],
                            [ret, ['fix-word', 8]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% R2 ext-bytes C-ABI registry helpers: active registry lookup, spinlock, page size, TC validation, table growth.
% local
xa_air_rt_pal_ext_bytes_core() ->
    [
        [
            routine,
            "rt_lib_eb_reg",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [p, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_ext_bytes_reg_ptr"]], 0]],
                ['if', ['!=', p, 0], [ret, p]],
                [ret, ['sym-addr', "rt_ext_bytes_default_reg"]]
            ]
        ],
        [
            routine,
            "rt_lib_eb_lock",
            [[reg, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                while,
                ['==', 1, 1],
                [
                    'let-mv',
                    [[old, i64], [ok, b1]],
                    [cas, i64, ['i64->ptr', ['+', reg, 16]], 0, 0, 1],
                    ['if', ok, [break]]
                ],
                ['call-void', "rt_pal_sched_yield_raw"]
            ],
            [ret]
        ],
        [
            routine,
            "rt_lib_eb_unlock",
            [[reg, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            ['store-rel', i64, ['i64->ptr', ['+', reg, 16]], 0, 0],
            [ret]
        ],
        [
            routine,
            "rt_lib_eb_pagesz",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, 4096]],
                [
                    apple,
                    [
                        'let*',
                        [
                            [cp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_lib_pagesz"]]]],
                            [c, i64, ['load-acq', i64, cp, 0]]
                        ],
                        ['if', ['!=', c, 0], [ret, c]],
                        [
                            '$x8',
                            [
                                pg0,
                                [sext, i64, [trunc, i32, ['call-ext-raw', "getpagesize", 0]]],
                                pg,
                                ['if', ['and', ['>=', pg0, 4096], ['==', ['and', pg0, ['-', pg0, 1]], 0]], pg0, 4096]
                            ],
                            ['store-rel', i64, cp, 0, pg],
                            [ret, pg]
                        ]
                    ]
                ],
                [
                    android,
                    [
                        'let*',
                        [
                            [cp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_lib_pagesz"]]]],
                            [c, i64, ['load-acq', i64, cp, 0]]
                        ],
                        ['if', ['!=', c, 0], [ret, c]],
                        [
                            '$x8',
                            [
                                pg0,
                                [sext, i64, [trunc, i32, ['call-ext-raw', "getpagesize", 0]]],
                                pg,
                                ['if', ['and', ['>=', pg0, 4096], ['==', ['and', pg0, ['-', pg0, 1]], 0]], pg0, 4096]
                            ],
                            ['store-rel', i64, cp, 0, pg],
                            [ret, pg]
                        ]
                    ]
                ],
                [windows, [ret, 4096]],
                ['x86-64', [ret, 4096]],
                [portable, [tailcall, "rt_pal_auxv_query", 0, 0]]
            ]
        ],
        [
            routine,
            "rt_lib_eb_peek_tc",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, -1]],
                [
                    portable,
                    ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1], [ret, -1]],
                    [
                        '$x8',
                        [
                            key,
                            [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0],
                            tc,
                            ['call-ext-raw', "pthread_getspecific", 0, key]
                        ],
                        ['if', ['==', tc, 0], [ret, 0]],
                        [
                            '$x14',
                            [
                                'or',
                                ['==', ['$x6', ['+', tc, 272], 0], 2],
                                ['==', [load, i64, ['i64->ptr', ['+', tc, 320]], 0], 2],
                                ['!=', [load, i64, ['i64->ptr', ['+', tc, 122888]], 0], 0],
                                ['!=', [load, i64, ['i64->ptr', ['+', tc, 70072]], 0], 0]
                            ],
                            -1
                        ],
                        [ret, tc]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_eb_get_tc",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, 0]],
                [
                    portable,
                    ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1], [ret, 0]],
                    [
                        '$x8',
                        [
                            key,
                            [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0],
                            tc0,
                            ['call-ext-raw', "pthread_getspecific", 0, key],
                            tc,
                            ['if', ['!=', tc0, 0], tc0, [call, "rt_lib_attach_tc"]]
                        ],
                        ['if', ['==', tc, 0], [ret, 0]],
                        [
                            '$x14',
                            [
                                'or',
                                ['==', ['$x6', ['+', tc, 272], 0], 2],
                                ['==', [load, i64, ['i64->ptr', ['+', tc, 320]], 0], 2],
                                ['!=', [load, i64, ['i64->ptr', ['+', tc, 122888]], 0], 0],
                                ['!=', [load, i64, ['i64->ptr', ['+', tc, 70072]], 0], 0]
                            ],
                            0
                        ],
                        [ret, tc]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_eb_ensure_f_cap",
            [['$x7', reg, need]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [fcap, ['$x6', reg, 104]],
                ['if', ['u>=', fcap, need], [ret, 0]],
                [
                    '$x9',
                    [ncap, ['$x13', fcap, 64, fcap]],
                    [while, ['u<', ncap, need], ['set!', ncap, [shl, ncap, 1]]],
                    [
                        '$x8',
                        [nbytes, ['*', ncap, 48], nbuf, [call, "rt_pal_mmap_anon_raw", nbytes]],
                        ['if', ['or', ['<=', nbuf, 0], ['u>', nbuf, -4096]], [ret, -3]],
                        [
                            '$x9',
                            [fptr, ['$x6', reg, 88], flen, ['$x6', reg, 96]],
                            [
                                'if',
                                ['and', ['!=', fptr, 0], ['>', flen, 0]],
                                [memcpy, ['i64->ptr', nbuf], ['i64->ptr', fptr], ['*', flen, 48]]
                            ],
                            ['$x12', fptr, ['$x9', ['_u', [call, "rt_pal_munmap_raw", fptr, ['*', fcap, 48]]], [progn]]],
                            ['$x3', ['i64->ptr', reg], 88, nbuf, 104, ncap],
                            [ret, 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_eb_ensure_r_cap",
            [['$x7', reg, need]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [rcap, ['$x6', reg, 72]],
                ['if', ['u>=', rcap, need], [ret, 0]],
                [
                    '$x9',
                    [ncap, ['$x13', rcap, 64, rcap]],
                    [while, ['u<', ncap, need], ['set!', ncap, [shl, ncap, 1]]],
                    [
                        '$x8',
                        [nbytes, [shl, ncap, 4], nbuf, [call, "rt_pal_mmap_anon_raw", nbytes]],
                        ['if', ['or', ['<=', nbuf, 0], ['u>', nbuf, -4096]], [ret, -3]],
                        [
                            '$x9',
                            [rptr, ['$x6', reg, 56], rlen, ['$x6', reg, 64]],
                            [
                                'if',
                                ['and', ['!=', rptr, 0], ['>', rlen, 0]],
                                [memcpy, ['i64->ptr', nbuf], ['i64->ptr', rptr], [shl, rlen, 4]]
                            ],
                            ['$x12', rptr, ['$x9', ['_u', [call, "rt_pal_munmap_raw", rptr, [shl, rcap, 4]]], [progn]]],
                            ['$x3', ['i64->ptr', reg], 56, nbuf, 72, ncap],
                            [ret, 0]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% R2 ext-bytes C-ABI registry init/bind/disable and VA cap/reserve/release/quarantine routines.
% local
xa_air_rt_pal_ext_bytes_va() ->
    [
        [
            routine,
            "rt_lib_ext_bytes_registry_init",
            [['$x7', reg, reg_size, abi_ver]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [av, ['and', abi_ver, 4294967295]],
                ['if', ['or', ['==', reg, 0], ['!=', reg_size, 128], ['!=', av, 1]], [ret, -1]],
                [
                    'let',
                    [[rp, ptr, ['i64->ptr', reg]], [magic, i64, ['$x28', 1379026264, 32, 1413634388]]],
                    ['if', ['==', ['load-acq', i64, rp, 0], magic], [ret, -2]],
                    [memset, rp, [trunc, i8, 0], 128],
                    ['$x3', rp, 8, 549755813889, 24, 1, 32, 1, 40, 536870912, 80, 1],
                    ['store-rel', i64, rp, 0, magic],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_ext_bytes_bind_registry",
            [[reg, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['$x13', reg, [ret, -1]],
            [
                'let',
                [[rp, ptr, ['i64->ptr', reg]], [magic, i64, ['$x28', 1379026264, 32, 1413634388]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['load-acq', i64, rp, 0], magic],
                        ['!=', [load, i64, rp, 8], 549755813889],
                        ['==', ['load-acq', i64, rp, 24], 0],
                        ['==', ['load-acq', i64, rp, 32], 0],
                        ['!=', [load, i64, rp, 120], 0]
                    ],
                    [ret, -1]
                ]
            ],
            [
                while,
                ['==', 1, 1],
                [
                    '$x9',
                    [st, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_ext_bytes_state"]], 0]],
                    [
                        '$x12',
                        ['and', st, 8],
                        ['call-void', "rt_pal_sched_yield_raw"],
                        [
                            '$x12',
                            st,
                            [ret, -2],
                            [
                                'let-mv',
                                [[old, i64], [ok, b1]],
                                [cas, i64, ['i64->ptr', ['sym-addr', "rt_ext_bytes_state"]], 0, 0, 8],
                                [
                                    '$x11',
                                    ok,
                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_ext_bytes_reg_ptr"]], 0, reg],
                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_ext_bytes_state"]], 0, 1],
                                    [ret, 0]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [ret, -2]
        ],
        [
            routine,
            "rt_lib_ext_bytes_disable_host_reg",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                while,
                ['==', 1, 1],
                [
                    '$x9',
                    [st, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_ext_bytes_state"]], 0]],
                    [
                        '$x12',
                        ['and', st, 8],
                        ['call-void', "rt_pal_sched_yield_raw"],
                        [
                            '$x12',
                            ['and', st, 6],
                            [ret, -2],
                            [
                                'let-mv',
                                [[old, i64], [ok, b1]],
                                [cas, i64, ['i64->ptr', ['sym-addr', "rt_ext_bytes_state"]], 0, st, ['or', st, 4]],
                                ['if', ok, [ret, 0]]
                            ]
                        ]
                    ]
                ]
            ],
            [ret, -2]
        ],
        [
            routine,
            "rt_lib_ext_bytes_set_va_cap",
            [[cap_bytes, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [reg, [call, "rt_lib_eb_reg"]],
                ['call-void', "rt_lib_eb_lock", reg],
                [store, i64, ['i64->ptr', reg], 40, cap_bytes],
                ['call-void', "rt_lib_eb_unlock", reg],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_lib_ext_bytes_va_reserve",
            [['$x7', byte_len, out_res_id]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['if', ['or', ['==', out_res_id, 0], ['<=', byte_len, 0], ['u>', byte_len, 1073741824]], [ret, -1]],
            ['$x12', [call, "rt_lib_eb_mark_used"], [ret, -1]],
            [
                '$x8',
                [pg, [call, "rt_lib_eb_pagesz"], pm, ['-', pg, 1]],
                ['if', ['u>', byte_len, ['-', -1, pm]], [ret, -5]],
                [
                    '$x8',
                    [rounded, ['and', ['+', byte_len, pm], ['xor', pm, -1]], reg, [call, "rt_lib_eb_reg"]],
                    ['call-void', "rt_lib_eb_lock", reg],
                    [
                        '$x9',
                        [vcap, ['$x6', reg, 40], vres, ['$x6', reg, 48]],
                        [
                            '$x11',
                            ['or', ['==', vcap, 0], ['u>', rounded, vcap], ['u>', vres, ['-', vcap, rounded]]],
                            ['call-void', "rt_lib_eb_unlock", reg],
                            [ret, -4]
                        ],
                        [
                            '$x9',
                            [flen, ['$x6', reg, 96], rlen, ['$x6', reg, 64]],
                            [
                                '$x12',
                                [call, "rt_lib_eb_ensure_f_cap", reg, ['$x40', flen, rlen, 1]],
                                [progn, ['call-void', "rt_lib_eb_unlock", reg], [ret, -3]]
                            ],
                            [
                                '$x12',
                                [call, "rt_lib_eb_ensure_r_cap", reg, ['+', rlen, 1]],
                                [progn, ['call-void', "rt_lib_eb_unlock", reg], [ret, -3]]
                            ],
                            [
                                '$x9',
                                [rid, ['$x6', reg, 80]],
                                ['$x11', ['or', ['==', rid, 0], ['==', rid, -1]], ['call-void', "rt_lib_eb_unlock", reg], [ret, -5]],
                                [store, i64, ['i64->ptr', reg], 80, ['+', rid, 1]],
                                [
                                    'let',
                                    [[re, ptr, ['i64->ptr', ['+', ['$x6', reg, 56], [shl, rlen, 4]]]]],
                                    ['$x3', re, 0, rid, 8, rounded]
                                ],
                                ['$x3', ['i64->ptr', reg], 64, ['+', rlen, 1], 48, ['+', vres, rounded]],
                                ['call-void', "rt_lib_eb_unlock", reg],
                                [store, i64, ['i64->ptr', out_res_id], 0, rid],
                                [ret, 0]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% R2 ext-bytes C-ABI VA release, quarantine_raw, state CAS, and private table reclaim routines.
% local
xa_air_rt_pal_ext_bytes_va_rel() ->
    [
        [
            routine,
            "rt_lib_eb_reclaim_private",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            ['$x12', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_ext_bytes_reg_ptr"]], 0], [ret]],
            [
                '$x9',
                [reg, ['sym-addr', "rt_ext_bytes_default_reg"]],
                ['call-void', "rt_lib_eb_lock", reg],
                [
                    'if',
                    ['and', ['==', ['$x6', reg, 64], 0], ['==', ['$x6', reg, 96], 0]],
                    [
                        '$x9',
                        [rptr, ['$x6', reg, 56], rcap, ['$x6', reg, 72], fptr, ['$x6', reg, 88], fcap, ['$x6', reg, 104]],
                        [
                            'if',
                            ['and', ['!=', rptr, 0], ['>', rcap, 0]],
                            [
                                '$x9',
                                ['_ur', [call, "rt_pal_munmap_raw", rptr, [shl, rcap, 4]]],
                                ['$x3', ['i64->ptr', reg], 56, 0, 72, 0]
                            ]
                        ],
                        [
                            'if',
                            ['and', ['!=', fptr, 0], ['>', fcap, 0]],
                            [
                                '$x9',
                                ['_uf', [call, "rt_pal_munmap_raw", fptr, ['*', fcap, 48]]],
                                ['$x3', ['i64->ptr', reg], 88, 0, 104, 0]
                            ]
                        ]
                    ]
                ],
                ['call-void', "rt_lib_eb_unlock", reg],
                [ret]
            ]
        ],
        [
            routine,
            "rt_lib_eb_mark_used",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                while,
                ['==', 1, 1],
                [
                    '$x9',
                    [st, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_ext_bytes_state"]], 0]],
                    [
                        '$x12',
                        ['and', st, 8],
                        ['call-void', "rt_pal_sched_yield_raw"],
                        [
                            '$x12',
                            ['and', st, 4],
                            [ret, -1],
                            [
                                'if',
                                ['!=', ['and', st, 2], 0],
                                [ret, 0],
                                [
                                    'let-mv',
                                    [[old, i64], [ok, b1]],
                                    [cas, i64, ['i64->ptr', ['sym-addr', "rt_ext_bytes_state"]], 0, st, ['or', st, 2]],
                                    ['if', ok, [ret, 0]]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [ret, -1]
        ],
        [
            routine,
            "rt_lib_ext_bytes_va_release",
            [[res_id, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['$x13', res_id, [ret, -1]],
            [
                '$x9',
                [reg, [call, "rt_lib_eb_reg"]],
                ['call-void', "rt_lib_eb_lock", reg],
                [
                    'let*',
                    [[rp, ptr, ['i64->ptr', reg]], ['$x2', rptr, [load, i64, rp, 56], rlen, [load, i64, rp, 64], i, 0]],
                    [
                        while,
                        ['<', i, rlen],
                        [
                            'let',
                            [[re, ptr, ['i64->ptr', ['+', rptr, [shl, i, 4]]]]],
                            [
                                'if',
                                ['==', [load, i64, re, 0], res_id],
                                [
                                    '$x9',
                                    [rounded, [load, i64, re, 8], last, ['-', rlen, 1]],
                                    [
                                        'if',
                                        ['<', i, last],
                                        [
                                            'let',
                                            [[le, ptr, ['i64->ptr', ['+', rptr, [shl, last, 4]]]]],
                                            ['$x3', re, 0, [load, i64, le, 0], 8, [load, i64, le, 8]]
                                        ]
                                    ],
                                    ['$x3', rp, 64, last, 48, ['-', [load, i64, rp, 48], rounded]],
                                    ['call-void', "rt_lib_eb_unlock", reg],
                                    [ret, 0]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                ['call-void', "rt_lib_eb_unlock", reg],
                [ret, -1]
            ]
        ],
        [
            routine,
            "rt_lib_ext_bytes_va_quarantine_raw",
            [['$x7', res_id, foot_lo, foot_hi]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['if', ['or', ['==', res_id, 0], ['u>=', foot_lo, foot_hi]], [ret, -1]],
            [
                '$x9',
                [reg, [call, "rt_lib_eb_reg"]],
                ['call-void', "rt_lib_eb_lock", reg],
                [
                    'let*',
                    [[rp, ptr, ['i64->ptr', reg]], ['$x2', rptr, [load, i64, rp, 56], rlen, [load, i64, rp, 64], i, 0]],
                    [
                        while,
                        ['<', i, rlen],
                        [
                            'let',
                            [[re, ptr, ['i64->ptr', ['+', rptr, [shl, i, 4]]]]],
                            [
                                'if',
                                ['==', [load, i64, re, 0], res_id],
                                [
                                    '$x9',
                                    [rounded, [load, i64, re, 8], last, ['-', rlen, 1]],
                                    [
                                        '$x11',
                                        ['!=', ['-', foot_hi, foot_lo], rounded],
                                        ['call-void', "rt_lib_eb_unlock", reg],
                                        [ret, -1]
                                    ],
                                    [
                                        'if',
                                        ['<', i, last],
                                        [
                                            'let',
                                            [[le, ptr, ['i64->ptr', ['+', rptr, [shl, last, 4]]]]],
                                            ['$x3', re, 0, [load, i64, le, 0], 8, [load, i64, le, 8]]
                                        ]
                                    ],
                                    [store, i64, rp, 64, last],
                                    [
                                        'let*',
                                        [
                                            [flen, i64, [load, i64, rp, 96]],
                                            [fe, ptr, ['i64->ptr', ['+', [load, i64, rp, 88], ['*', flen, 48]]]]
                                        ],
                                        ['$x3', fe, 0, 0, 8, 0, 16, foot_lo, 24, foot_hi, 32, rounded, 40, 13],
                                        [store, i64, rp, 96, ['+', flen, 1]]
                                    ],
                                    ['call-void', "rt_lib_eb_unlock", reg],
                                    [ret, 0]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                ['call-void', "rt_lib_eb_unlock", reg],
                [ret, -1]
            ]
        ]
    ].

%% R2 ext-bytes per-TC slot preparation and C-ABI register routine.
% local
xa_air_rt_pal_ext_bytes_reg() ->
    [
        [
            routine,
            "rt_lib_eb_prep_slot",
            [['$x7', tc, reg]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [oid, ['$x6', ['+', tc, 73728], 0]],
                [
                    '$x13',
                    oid,
                    [
                        'let',
                        [[got, i64, 0]],
                        [
                            while,
                            ['==', got, 0],
                            [
                                '$x9',
                                [cur, ['load-acq', i64, ['i64->ptr', ['+', reg, 24]], 0]],
                                ['$x14', ['or', ['==', cur, 0], ['==', cur, -1]], -8],
                                [
                                    'let-mv',
                                    [[old, i64], [ok, b1]],
                                    [cas, i64, ['i64->ptr', ['+', reg, 24]], 0, cur, ['+', cur, 1]],
                                    ['$x15', ok, got, cur]
                                ]
                            ]
                        ],
                        [store, i64, ['i64->ptr', ['+', tc, 73728]], 0, got]
                    ]
                ]
            ],
            [
                '$x9',
                [tptr, ['$x6', ['+', tc, 73736], 0], tcap, ['$x6', ['+', tc, 73744], 0]],
                [
                    'if',
                    ['==', tptr, 0],
                    [
                        'let',
                        [[nb, i64, [call, "rt_pal_mmap_anon_raw", 4096]]],
                        ['if', ['or', ['<=', nb, 0], ['u>', nb, -4096]], [ret, -3]],
                        [store, i64, ['i64->ptr', ['+', tc, 73736]], 0, nb],
                        [store, i64, ['i64->ptr', ['+', tc, 73744]], 0, 64],
                        [ret, 0]
                    ]
                ],
                [
                    'let',
                    [[i, i64, 0]],
                    [
                        while,
                        ['<', i, tcap],
                        ['$x13', ['and', ['$x6', ['+', tptr, [shl, i, 6]], 0], 255], [ret, i]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                ['$x14', ['>=', tcap, 4096], -14],
                [
                    '$x8',
                    [ncap, [shl, tcap, 1], nb, [call, "rt_pal_mmap_anon_raw", [shl, ncap, 6]]],
                    ['if', ['or', ['<=', nb, 0], ['u>', nb, -4096]], [ret, -3]],
                    [memcpy, ['i64->ptr', nb], ['i64->ptr', tptr], [shl, tcap, 6]],
                    ['$x9', ['_u', [call, "rt_pal_munmap_raw", tptr, [shl, tcap, 6]]], [progn]],
                    [store, i64, ['i64->ptr', ['+', tc, 73736]], 0, nb],
                    [store, i64, ['i64->ptr', ['+', tc, 73744]], 0, ncap],
                    [ret, tcap]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_eb_check_overlap",
            [['$x7', reg, tc_oid, foot_lo, foot_hi, umode]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let*',
                [[rp, ptr, ['i64->ptr', reg]], ['$x2', fptr, [load, i64, rp, 88], flen, [load, i64, rp, 96], i, 0]],
                [
                    while,
                    ['<', i, flen],
                    [
                        'let*',
                        [
                            [fe, ptr, ['i64->ptr', ['+', fptr, ['*', i, 48]]]],
                            ['$x2', elo, [load, i64, fe, 16], ehi, [load, i64, fe, 24]]
                        ],
                        [
                            'if',
                            ['and', ['u<', foot_lo, ehi], ['u<', elo, foot_hi]],
                            [
                                'if',
                                ['==', umode, 1],
                                [ret, -7],
                                [
                                    '$x8',
                                    [ms, [load, i64, fe, 40], em, ['and', ms, 3], es, ['$x21', ms, 2, 3]],
                                    ['$x14', ['or', ['==', em, 1], ['==', es, 3], ['==', [load, i64, fe, 0], tc_oid]], -7]
                                ]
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
            "rt_lib_ext_bytes_register",
            [['$x7', base, blen, owner_tag, umode_raw, res_id]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [umode, ['and', umode_raw, 4294967295]],
                [
                    'if',
                    [
                        'or',
                        ['==', base, 0],
                        ['<=', blen, 0],
                        ['u>', blen, 1073741824],
                        ['and', ['!=', umode, 0], ['!=', umode, 1]]
                    ],
                    [ret, -1]
                ],
                ['$x12', [call, "rt_lib_eb_mark_used"], [ret, -1]],
                [
                    '$x9',
                    [tc, [call, "rt_lib_eb_get_tc"]],
                    ['if', ['==', tc, 0], [ret, -1]],
                    [
                        '$x8',
                        [pg, [call, "rt_lib_eb_pagesz"], pm, ['-', pg, 1], va_chg, 0, foot_hi, 0],
                        [
                            'if',
                            ['==', umode, 1],
                            [
                                progn,
                                ['$x13', res_id, [ret, -1]],
                                ['$x12', ['and', base, pm], [ret, -6]],
                                ['if', ['u>', blen, ['-', -1, pm]], [ret, -5]],
                                ['set!', va_chg, ['and', ['+', blen, pm], ['xor', pm, -1]]],
                                ['if', ['u>', va_chg, ['-', -1, base]], [ret, -5]],
                                ['set!', foot_hi, ['+', base, va_chg]]
                            ],
                            [
                                progn,
                                ['$x12', res_id, [ret, -1]],
                                ['if', ['u>', blen, ['-', -1, base]], [ret, -5]],
                                ['set!', foot_hi, ['+', base, blen]]
                            ]
                        ],
                        [
                            '$x8',
                            [reg, [call, "rt_lib_eb_reg"], sidx, [call, "rt_lib_eb_prep_slot", tc, reg]],
                            ['$x14', ['<', sidx, 0], sidx],
                            [
                                '$x9',
                                [tc_oid, ['$x6', ['+', tc, 73728], 0], ridx, -1],
                                ['call-void', "rt_lib_eb_lock", reg],
                                [
                                    'if',
                                    ['==', umode, 1],
                                    [
                                        '$x9',
                                        [rptr, ['$x6', reg, 56], rlen, ['$x6', reg, 64], ri, 0],
                                        [
                                            while,
                                            ['<', ri, rlen],
                                            [
                                                'let',
                                                [[re, ptr, ['i64->ptr', ['+', rptr, [shl, ri, 4]]]]],
                                                [
                                                    '$x11',
                                                    ['==', [load, i64, re, 0], res_id],
                                                    ['$x15', ['==', [load, i64, re, 8], va_chg], ridx, ri],
                                                    [break]
                                                ]
                                            ],
                                            ['set!', ri, ['+', ri, 1]]
                                        ],
                                        ['$x11', ['<', ridx, 0], ['call-void', "rt_lib_eb_unlock", reg], [ret, -1]]
                                    ]
                                ],
                                [
                                    '$x12',
                                    [call, "rt_lib_eb_check_overlap", reg, tc_oid, base, foot_hi, umode],
                                    [progn, ['call-void', "rt_lib_eb_unlock", reg], [ret, -7]]
                                ],
                                [
                                    '$x13',
                                    umode,
                                    [
                                        '$x12',
                                        [call, "rt_lib_eb_ensure_f_cap", reg, ['$x40', ['$x6', reg, 96], ['$x6', reg, 64], 1]],
                                        [progn, ['call-void', "rt_lib_eb_unlock", reg], [ret, -3]]
                                    ]
                                ],
                                [
                                    '$x9',
                                    [gen, ['$x6', reg, 32]],
                                    [
                                        '$x11',
                                        ['or', ['==', gen, 0], ['u>=', gen, 281474976710655]],
                                        ['call-void', "rt_lib_eb_unlock", reg],
                                        [ret, -9]
                                    ],
                                    [store, i64, ['i64->ptr', reg], 32, ['+', gen, 1]],
                                    [
                                        'if',
                                        ['==', umode, 1],
                                        [
                                            '$x8',
                                            [rptr, ['$x6', reg, 56], last, ['-', ['$x6', reg, 64], 1]],
                                            [
                                                'if',
                                                ['<', ridx, last],
                                                [
                                                    'let',
                                                    [
                                                        [re, ptr, ['i64->ptr', ['+', rptr, [shl, ridx, 4]]]],
                                                        [le, ptr, ['i64->ptr', ['+', rptr, [shl, last, 4]]]]
                                                    ],
                                                    ['$x3', re, 0, [load, i64, le, 0], 8, [load, i64, le, 8]]
                                                ]
                                            ],
                                            [store, i64, ['i64->ptr', reg], 64, last]
                                        ]
                                    ],
                                    [
                                        'let*',
                                        [[flen, i64, ['$x6', reg, 96]], [fe, ptr, ['i64->ptr', ['+', ['$x6', reg, 88], ['*', flen, 48]]]]],
                                        ['$x3', fe, 0, tc_oid, 8, sidx, 16, base, 24, foot_hi, 32, va_chg, 40, umode],
                                        [store, i64, ['i64->ptr', reg], 96, ['+', flen, 1]]
                                    ],
                                    ['call-void', "rt_lib_eb_unlock", reg],
                                    [
                                        'let',
                                        [[sl, ptr, ['i64->ptr', ['+', ['$x6', ['+', tc, 73736], 0], [shl, sidx, 6]]]]],
                                        [
                                            '$x3',
                                            sl,
                                            8,
                                            base,
                                            16,
                                            blen,
                                            24,
                                            1,
                                            32,
                                            owner_tag,
                                            40,
                                            umode,
                                            48,
                                            va_chg,
                                            56,
                                            0,
                                            0,
                                            ['or', [shl, gen, 8], 1]
                                        ]
                                    ],
                                    [store, i64, ['i64->ptr', ['+', tc, 73752]], 0, ['+', ['$x6', ['+', tc, 73752], 0], 1]],
                                    [ret, ['or', [shl, gen, 12], sidx]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% R2 ext-bytes C-ABI pin, unpin, revoke, force_revoke_tag, and force_revoke_thread routines.
% local
xa_air_rt_pal_ext_bytes_revoke() ->
    [
        [
            routine,
            "rt_lib_eb_f_update",
            [['$x7', reg, tc_oid, sidx, op, new_st]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            ['call-void', "rt_lib_eb_lock", reg],
            [
                'let*',
                [[rp, ptr, ['i64->ptr', reg]], ['$x2', fptr, [load, i64, rp, 88], flen, [load, i64, rp, 96], i, 0]],
                [
                    while,
                    ['<', i, flen],
                    [
                        'let',
                        [[fe, ptr, ['i64->ptr', ['+', fptr, ['*', i, 48]]]]],
                        [
                            '$x11',
                            ['and', ['==', [load, i64, fe, 0], tc_oid], ['==', [load, i64, fe, 8], sidx]],
                            [
                                '$x13',
                                op,
                                [store, i64, fe, 40, ['$x20', ['and', [load, i64, fe, 40], 3], new_st, 2]],
                                [
                                    'if',
                                    ['==', op, 1],
                                    [
                                        '$x9',
                                        [vc, [load, i64, fe, 32], last, ['-', flen, 1]],
                                        [store, i64, rp, 48, ['-', [load, i64, rp, 48], vc]],
                                        ['if', ['<', i, last], [memcpy, fe, ['i64->ptr', ['+', fptr, ['*', last, 48]]], 48]],
                                        [store, i64, rp, 96, last]
                                    ],
                                    [progn, ['$x3', fe, 0, 0, 8, 0, 40, ['or', ['and', [load, i64, fe, 40], 3], 12]]]
                                ]
                            ],
                            [break]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ]
            ],
            ['call-void', "rt_lib_eb_unlock", reg],
            [ret]
        ],
        [
            routine,
            "rt_lib_eb_revoke_slot",
            [['$x7', tc, sidx, force_p, quar_p]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x8',
                [
                    tptr,
                    ['$x6', ['+', tc, 73736], 0],
                    sl_a,
                    ['+', tptr, [shl, sidx, 6]],
                    sg,
                    ['$x6', sl_a, 0],
                    st,
                    ['and', sg, 255],
                    gen,
                    [shr, sg, 8],
                    tc_oid,
                    ['$x6', ['+', tc, 73728], 0],
                    reg,
                    [call, "rt_lib_eb_reg"]
                ],
                [
                    'if',
                    ['==', st, 1],
                    [
                        progn,
                        ['$x14', ['and', ['==', force_p, 0], ['!=', ['$x6', sl_a, 24], 0]], -11],
                        [store, i64, ['i64->ptr', sl_a], 0, ['or', [shl, gen, 8], 2]],
                        ['call-void', "rt_lib_eb_f_update", reg, tc_oid, sidx, 0, 1]
                    ],
                    ['if', ['!=', st, 3], [ret, -12]]
                ],
                [
                    '$x8',
                    [
                        bptr,
                        ['$x6', sl_a, 8],
                        mlen,
                        ['$x6', sl_a, 16],
                        umode,
                        ['$x6', sl_a, 40],
                        rc,
                        ['if', ['==', umode, 1], [call, "rt_pal_munmap_raw", bptr, mlen], 0]
                    ],
                    [
                        '$x13',
                        rc,
                        [
                            progn,
                            ['call-void', "rt_lib_eb_f_update", reg, tc_oid, sidx, 1, 0],
                            [
                                'let',
                                [[sl, ptr, ['i64->ptr', sl_a]]],
                                ['$x3', sl, 0, [shl, gen, 8], 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0]
                            ],
                            [store, i64, ['i64->ptr', ['+', tc, 73752]], 0, ['-', ['$x6', ['+', tc, 73752], 0], 1]],
                            [ret, 0]
                        ]
                    ],
                    [
                        '$x12',
                        quar_p,
                        [
                            progn,
                            ['call-void', "rt_lib_eb_f_update", reg, tc_oid, sidx, 2, 3],
                            [
                                'let',
                                [[sl, ptr, ['i64->ptr', sl_a]]],
                                ['$x3', sl, 0, [shl, gen, 8], 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0]
                            ],
                            [store, i64, ['i64->ptr', ['+', tc, 73752]], 0, ['-', ['$x6', ['+', tc, 73752], 0], 1]],
                            [ret, -13]
                        ]
                    ],
                    [store, i64, ['i64->ptr', sl_a], 0, ['or', [shl, gen, 8], 3]],
                    ['call-void', "rt_lib_eb_f_update", reg, tc_oid, sidx, 0, 2],
                    [ret, -13]
                ]
            ]
        ]
    ].

%% R2 ext-bytes C-ABI pin, unpin, revoke, force_revoke_tag, and force_revoke_thread public entrypoints.
% local
xa_air_rt_pal_ext_bytes_revoke_api() ->
    [
        [
            routine,
            "rt_lib_ext_bytes_pin",
            [[tok, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [tc, [call, "rt_lib_eb_peek_tc"]],
                ['if', ['or', ['<=', tc, 0], ['<=', tok, 0]], [ret, -12]],
                [
                    '$x8',
                    [
                        sidx,
                        ['and', tok, 4095],
                        gen,
                        [shr, tok, 12],
                        tptr,
                        ['$x6', ['+', tc, 73736], 0],
                        tcap,
                        ['$x6', ['+', tc, 73744], 0]
                    ],
                    ['if', ['or', ['==', tptr, 0], ['u>=', sidx, tcap]], [ret, -12]],
                    [
                        'let',
                        [[sl, ptr, ['i64->ptr', ['+', tptr, [shl, sidx, 6]]]]],
                        ['if', ['!=', [load, i64, sl, 0], ['or', [shl, gen, 8], 1]], [ret, -12]],
                        [
                            '$x9',
                            [pc, [load, i64, sl, 24]],
                            ['if', ['==', pc, -1], [ret, -5]],
                            [store, i64, sl, 24, ['+', pc, 1]],
                            [ret, 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_ext_bytes_unpin",
            [[tok, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [tc, [call, "rt_lib_eb_peek_tc"]],
                ['if', ['or', ['<=', tc, 0], ['<=', tok, 0]], [ret, -12]],
                [
                    '$x8',
                    [
                        sidx,
                        ['and', tok, 4095],
                        gen,
                        [shr, tok, 12],
                        tptr,
                        ['$x6', ['+', tc, 73736], 0],
                        tcap,
                        ['$x6', ['+', tc, 73744], 0]
                    ],
                    ['if', ['or', ['==', tptr, 0], ['u>=', sidx, tcap]], [ret, -12]],
                    [
                        'let',
                        [[sl, ptr, ['i64->ptr', ['+', tptr, [shl, sidx, 6]]]]],
                        ['if', ['!=', [load, i64, sl, 0], ['or', [shl, gen, 8], 1]], [ret, -12]],
                        [
                            '$x9',
                            [pc, [load, i64, sl, 24]],
                            ['$x13', pc, [ret, -5]],
                            [store, i64, sl, 24, ['-', pc, 1]],
                            [ret, 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_ext_bytes_revoke",
            [[tok, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [tc, [call, "rt_lib_eb_peek_tc"]],
                ['if', ['<', tc, 0], [ret, -1]],
                ['if', ['==', tc, 0], [ret, -12]],
                ['$x14', ['!=', [load, i64, ['i64->ptr', ['+', tc, 70040]], 0], 0], -10],
                ['if', ['<=', tok, 0], [ret, -12]],
                [
                    '$x8',
                    [
                        sidx,
                        ['and', tok, 4095],
                        gen,
                        [shr, tok, 12],
                        tptr,
                        ['$x6', ['+', tc, 73736], 0],
                        tcap,
                        ['$x6', ['+', tc, 73744], 0]
                    ],
                    ['if', ['or', ['==', tptr, 0], ['u>=', sidx, tcap]], [ret, -12]],
                    [
                        '$x8',
                        [sg, [load, i64, ['i64->ptr', ['+', tptr, [shl, sidx, 6]]], 0], st, ['and', sg, 255]],
                        ['if', ['or', ['!=', [shr, sg, 8], gen], ['and', ['!=', st, 1], ['!=', st, 3]]], [ret, -12]],
                        [tailcall, "rt_lib_eb_revoke_slot", tc, sidx, 0, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_ext_bytes_force_revoke_tag",
            [['$x7', owner_tag, flags_raw]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [flags, ['and', flags_raw, 4294967295]],
                ['if', ['and', ['!=', flags, 0], ['!=', flags, 1]], [ret, -1]],
                [
                    '$x9',
                    [tc, [call, "rt_lib_eb_peek_tc"]],
                    ['if', ['<', tc, 0], [ret, -1]],
                    ['if', ['==', tc, 0], [ret, 0]],
                    ['$x14', ['!=', [load, i64, ['i64->ptr', ['+', tc, 70040]], 0], 0], -10],
                    [
                        '$x9',
                        [tptr, ['$x6', ['+', tc, 73736], 0], tcap, ['$x6', ['+', tc, 73744], 0], i, 0, res, 0],
                        ['if', ['==', tptr, 0], [ret, 0]],
                        [
                            while,
                            ['<', i, tcap],
                            [
                                'let*',
                                [[sl, ptr, ['i64->ptr', ['+', tptr, [shl, i, 6]]]], [st, i64, ['and', [load, i64, sl, 0], 255]]],
                                [
                                    'if',
                                    ['and', ['or', ['==', st, 1], ['==', st, 3]], ['==', [load, i64, sl, 32], owner_tag]],
                                    ['$x12', [call, "rt_lib_eb_revoke_slot", tc, i, 1, flags], ['set!', res, -13]]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [ret, res]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_ext_bytes_force_revoke_thread",
            [[flags_raw, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [flags, ['and', flags_raw, 4294967295]],
                ['if', ['and', ['!=', flags, 0], ['!=', flags, 1]], [ret, -1]],
                [
                    '$x9',
                    [tc, [call, "rt_lib_eb_peek_tc"]],
                    ['if', ['<', tc, 0], [ret, -1]],
                    ['if', ['==', tc, 0], [ret, 0]],
                    ['$x14', ['!=', [load, i64, ['i64->ptr', ['+', tc, 70040]], 0], 0], -10],
                    [
                        '$x9',
                        [tptr, ['$x6', ['+', tc, 73736], 0], tcap, ['$x6', ['+', tc, 73744], 0], i, 0, res, 0],
                        ['if', ['==', tptr, 0], [ret, 0]],
                        [
                            while,
                            ['<', i, tcap],
                            [
                                'let*',
                                [[sl, ptr, ['i64->ptr', ['+', tptr, [shl, i, 6]]]], [st, i64, ['and', [load, i64, sl, 0], 255]]],
                                [
                                    'if',
                                    ['or', ['==', st, 1], ['==', st, 3]],
                                    ['$x12', [call, "rt_lib_eb_revoke_slot", tc, i, 1, flags], ['set!', res, -13]]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [ret, res]
                    ]
                ]
            ]
        ]
    ].

%% No-TC page-safe SIMD c-str length and single-byte scan helpers for zero-copy export-c leaves.
% local
xa_air_rt_pal_lib_cstr_len_byte() ->
    [
        [
            routine,
            "rt_lib_cstr_len",
            [[p, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['if', ['==', p, 0], [ret, -1]],
            [
                impl,
                [
                    'x86-64',
                    [
                        'let*',
                        [
                            ['$x2', aligned, ['and', p, -16], off, ['and', p, 15]],
                            [vz, [vec, i8, 16], [vbcast, [vec, i8, 16], 0]],
                            [m0, i64, [shr, [vmask, [veq, [vload, [vec, i8, 16], ['i64->ptr', aligned], 0], vz]], off]]
                        ],
                        ['$x14', ['!=', m0, 0], [ctz, m0]],
                        [
                            '$x9',
                            [n, ['-', 16, off], m1, [vmask, [veq, [vload, [vec, i8, 16], ['i64->ptr', aligned], 16], vz]]],
                            ['$x14', ['!=', m1, 0], ['+', n, [ctz, m1]]],
                            [
                                '$x9',
                                [q, ['+', aligned, 32]],
                                ['$x23', n, 16],
                                [
                                    '$x12',
                                    ['and', q, 16],
                                    [
                                        progn,
                                        [
                                            '$x9',
                                            [m2, [vmask, [veq, [vload, [vec, i8, 16], ['i64->ptr', q], 0], vz]]],
                                            ['$x14', ['!=', m2, 0], ['+', n, [ctz, m2]]]
                                        ],
                                        ['set!', q, ['+', q, 16]],
                                        ['$x23', n, 16]
                                    ]
                                ],
                                [
                                    while,
                                    ['<', n, 16777216],
                                    [
                                        'let',
                                        [
                                            [v0, [vec, i8, 16], [veq, [vload, [vec, i8, 16], ['i64->ptr', q], 0], vz]],
                                            [v1, [vec, i8, 16], [veq, [vload, [vec, i8, 16], ['i64->ptr', q], 16], vz]]
                                        ],
                                        [
                                            '$x12',
                                            [vmask, [vor, v0, v1]],
                                            [
                                                '$x8',
                                                [
                                                    ma,
                                                    [vmask, v0],
                                                    res,
                                                    ['if', ['!=', ma, 0], ['+', n, [ctz, ma]], ['+', ['+', n, 16], [ctz, [vmask, v1]]]]
                                                ],
                                                [ret, ['if', ['<', res, 16777216], res, -1]]
                                            ]
                                        ]
                                    ],
                                    ['$x23', q, 32],
                                    ['$x23', n, 32]
                                ],
                                [ret, -1]
                            ]
                        ]
                    ]
                ],
                [
                    portable,
                    [
                        'let',
                        [[n, i64, 0]],
                        [
                            while,
                            ['<', n, 16777216],
                            ['if', ['==', [zext, i64, [load, i8, ['i64->ptr', ['+', p, n]], 0]], 0], [ret, n]],
                            ['set!', n, ['+', n, 1]]
                        ],
                        [ret, -1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_cstr_find_byte_raw",
            [[sp, ptr], ['$x7', pos, slen, target]],
            '->',
            [val],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [
                    'x86-64',
                    [
                        'if',
                        ['<=', ['+', pos, 16], slen],
                        [
                            'let*',
                            [
                                [vt, [vec, i8, 16], [vbcast, [vec, i8, 16], target]],
                                [m0, i64, [vmask, [veq, [vload, [vec, i8, 16], sp, pos], vt]]]
                            ],
                            ['if', ['!=', m0, 0], [ret, ['fix-word', [shl, ['+', pos, [ctz, m0]], 3]]]],
                            ['set!', pos, ['+', pos, 16]],
                            [
                                while,
                                ['<=', ['+', pos, 32], slen],
                                [
                                    'let',
                                    [
                                        [v0, [vec, i8, 16], [veq, [vload, [vec, i8, 16], sp, pos], vt]],
                                        [v1, [vec, i8, 16], [veq, [vload, [vec, i8, 16], sp, ['+', pos, 16]], vt]]
                                    ],
                                    [
                                        'if',
                                        ['!=', [vmask, [vor, v0, v1]], 0],
                                        [
                                            'let',
                                            [[ma, i64, [vmask, v0]]],
                                            [
                                                'if',
                                                ['!=', ma, 0],
                                                [ret, ['fix-word', [shl, ['+', pos, [ctz, ma]], 3]]],
                                                [ret, ['fix-word', [shl, ['+', ['+', pos, 16], [ctz, [vmask, v1]]], 3]]]
                                            ]
                                        ]
                                    ]
                                ],
                                ['set!', pos, ['+', pos, 32]]
                            ],
                            [
                                'if',
                                ['<=', ['+', pos, 16], slen],
                                [
                                    'let',
                                    [[m1, i64, [vmask, [veq, [vload, [vec, i8, 16], sp, pos], vt]]]],
                                    ['if', ['!=', m1, 0], [ret, ['fix-word', [shl, ['+', pos, [ctz, m1]], 3]]]],
                                    ['set!', pos, ['+', pos, 16]]
                                ]
                            ],
                            [
                                'if',
                                ['<', pos, slen],
                                [
                                    '$x8',
                                    [
                                        tpos,
                                        ['-', slen, 16],
                                        mt,
                                        [shr, [vmask, [veq, [vload, [vec, i8, 16], sp, tpos], vt]], ['-', pos, tpos]]
                                    ],
                                    ['$x14', ['!=', mt, 0], ['fix-word', [shl, ['+', pos, [ctz, mt]], 3]]]
                                ]
                            ],
                            [ret, ['i64->val', -8]]
                        ]
                    ],
                    [
                        'if',
                        ['>=', slen, 16],
                        [
                            'let*',
                            [
                                [tpos, i64, ['-', slen, 16]],
                                [vt, [vec, i8, 16], [vbcast, [vec, i8, 16], target]],
                                [mt, i64, [shr, [vmask, [veq, [vload, [vec, i8, 16], sp, tpos], vt]], ['-', pos, tpos]]]
                            ],
                            ['$x14', ['!=', mt, 0], ['fix-word', [shl, ['+', pos, [ctz, mt]], 3]]],
                            [ret, ['i64->val', -8]]
                        ]
                    ],
                    [
                        while,
                        ['<', pos, slen],
                        ['if', ['==', [zext, i64, [load, i8, sp, pos]], target], [ret, ['fix-word', [shl, pos, 3]]]],
                        ['set!', pos, ['+', pos, 1]]
                    ],
                    [ret, ['i64->val', -8]]
                ],
                [
                    portable,
                    [
                        while,
                        ['<', pos, slen],
                        ['if', ['==', [zext, i64, [load, i8, sp, pos]], target], [ret, ['fix-word', [shl, pos, 3]]]],
                        ['set!', pos, ['+', pos, 1]]
                    ],
                    [ret, ['i64->val', -8]]
                ]
            ]
        ]
    ].

%% No-TC zero-copy string-find and string-eq-at helpers accepting borrowed c-str descriptors or static strings.
% local
xa_air_rt_pal_lib_cstr_find() ->
    [
        [
            routine,
            "rt_lib_cstr_find_multi",
            [[hp, ptr], [hlen, i64], [np, ptr], ['$x7', nlen, si]],
            '->',
            [val],
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[lim, i64, ['-', hlen, nlen]]],
                ['if', ['>', si, lim], [ret, ['i64->val', -8]]],
                [
                    '$x9',
                    [
                        last,
                        ['-', nlen, 1],
                        c0,
                        [zext, i64, [load, i8, np, 0]],
                        cl,
                        [zext, i64, [load, i8, np, ['-', nlen, 1]]]
                    ],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'if',
                                ['<=', ['+', si, 15], lim],
                                [
                                    'let',
                                    [
                                        [vc0, [vec, i8, 16], [vbcast, [vec, i8, 16], c0]],
                                        [vcl, [vec, i8, 16], [vbcast, [vec, i8, 16], cl]]
                                    ],
                                    [
                                        while,
                                        ['<=', ['+', si, 15], lim],
                                        [
                                            '$x9',
                                            [
                                                m,
                                                [
                                                    'and',
                                                    [vmask, [veq, [vload, [vec, i8, 16], hp, si], vc0]],
                                                    [vmask, [veq, [vload, [vec, i8, 16], hp, ['+', si, last]], vcl]]
                                                ]
                                            ],
                                            [
                                                while,
                                                ['!=', m, 0],
                                                [
                                                    '$x9',
                                                    [cand, ['+', si, [ctz, m]]],
                                                    ['if', ['==', nlen, 2], [ret, ['fix-word', [shl, cand, 3]]]],
                                                    [
                                                        '$x9',
                                                        [ok, 1, k, 1],
                                                        [
                                                            while,
                                                            ['<=', ['+', k, 8], last],
                                                            [
                                                                'if',
                                                                ['!=', [load, i64, hp, ['+', cand, k]], [load, i64, np, k]],
                                                                [progn, ['set!', ok, 0], [break]]
                                                            ],
                                                            ['set!', k, ['+', k, 8]]
                                                        ],
                                                        [
                                                            'if',
                                                            ['!=', ok, 0],
                                                            [
                                                                while,
                                                                ['<', k, last],
                                                                [
                                                                    'if',
                                                                    ['!=', [zext, i64, [load, i8, hp, ['+', cand, k]]], [zext, i64, [load, i8, np, k]]],
                                                                    [progn, ['set!', ok, 0], [break]]
                                                                ],
                                                                ['set!', k, ['+', k, 1]]
                                                            ]
                                                        ],
                                                        ['if', ['!=', ok, 0], [ret, ['fix-word', [shl, cand, 3]]]]
                                                    ]
                                                ],
                                                ['set!', m, ['and', m, ['-', m, 1]]]
                                            ]
                                        ],
                                        ['$x23', si, 16]
                                    ]
                                ]
                            ]
                        ],
                        [portable, [progn]]
                    ],
                    [
                        while,
                        ['<=', si, lim],
                        [
                            '$x11',
                            ['and', ['==', ['$x5', hp, si], c0], ['==', ['$x5', hp, ['+', si, last]], cl]],
                            ['$x14', ['==', nlen, 2], ['fix-word', [shl, si, 3]]],
                            [
                                '$x9',
                                [ok, 1, k, 1],
                                [
                                    while,
                                    ['<=', ['+', k, 8], last],
                                    ['if', ['!=', [load, i64, hp, ['+', si, k]], [load, i64, np, k]], [progn, ['set!', ok, 0], [break]]],
                                    ['set!', k, ['+', k, 8]]
                                ],
                                [
                                    '$x12',
                                    ok,
                                    [
                                        while,
                                        ['<', k, last],
                                        [
                                            '$x11',
                                            ['!=', ['$x5', hp, ['+', si, k]], [zext, i64, [load, i8, np, k]]],
                                            ['set!', ok, 0],
                                            [break]
                                        ],
                                        ['set!', k, ['+', k, 1]]
                                    ]
                                ],
                                ['$x14', ['!=', ok, 0], ['fix-word', [shl, si, 3]]]
                            ]
                        ],
                        ['set!', si, ['+', si, 1]]
                    ],
                    [ret, ['i64->val', -8]]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_cstr_find",
            [[hay, val], [needle, val], [start, val]],
            '->',
            [val],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [wh, ['val->i64', hay], wn, ['val->i64', needle], ws, ['val->i64', start]],
                [
                    '$x14',
                    ['!=', ['and', ['or', ['or', ['xor', wh, 2], ['xor', wn, 2]], ws], 7], 0],
                    ['i64->val', 15]
                ],
                [
                    '$x8',
                    [hlen, [load, i64, ['i64->ptr', wh], 6], nlen, [load, i64, ['i64->ptr', wn], 6], si, [sar, ws, 3]],
                    ['if', ['<', si, 0], ['set!', si, 0]],
                    [
                        'if',
                        ['==', nlen, 0],
                        [ret, ['if', ['>', si, hlen], ['i64->val', -8], ['fix-word', [shl, si, 3]]]]
                    ],
                    [
                        'let*',
                        [
                            ['$x2', hh, ['$x6', wh, -2], nh, ['$x6', wn, -2]],
                            [hp, ptr, ['i64->ptr', ['if', ['<', hh, 0], ['$x6', wh, 14], ['+', wh, 14]]]],
                            [np, ptr, ['i64->ptr', ['if', ['<', nh, 0], ['$x6', wn, 14], ['+', wn, 14]]]]
                        ],
                        [
                            '$x11',
                            ['==', nlen, 1],
                            ['if', ['>=', si, hlen], [ret, ['i64->val', -8]]],
                            [tailcall, "rt_lib_cstr_find_byte_raw", hp, si, hlen, [zext, i64, [load, i8, np, 0]]]
                        ],
                        [tailcall, "rt_lib_cstr_find_multi", hp, hlen, np, nlen, si]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_cstr_eq_at",
            [[s, val], [idx, val], [sub, val]],
            '->',
            [val],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [ws, ['val->i64', s], wsub, ['val->i64', sub], wi, ['val->i64', idx]],
                [
                    '$x14',
                    ['!=', ['and', ['or', ['or', ['xor', ws, 2], ['xor', wsub, 2]], wi], 7], 0],
                    ['i64->val', 15]
                ],
                [
                    '$x8',
                    [i, [sar, wi, 3], slen, [load, i64, ['i64->ptr', ws], 6], n, [load, i64, ['i64->ptr', wsub], 6]],
                    ['if', ['or', ['<', slen, n], ['u>', i, ['-', slen, n]]], [ret, [nil]]],
                    [
                        'let*',
                        [
                            [tv, val, [load, val, ['i64->ptr', ['sym-addr', "rt_val_t"]], 0]],
                            ['$x2', sh, ['$x6', ws, -2], bh, ['$x6', wsub, -2]],
                            [
                                a,
                                ptr,
                                ['i64->ptr', ['+', ['if', ['<', sh, 0], [load, i64, ['i64->ptr', ws], 14], ['+', ws, 14]], i]]
                            ],
                            [b, ptr, ['i64->ptr', ['if', ['<', bh, 0], ['$x6', wsub, 14], ['+', wsub, 14]]]]
                        ],
                        [
                            '$x11',
                            ['<', n, 16],
                            [
                                '$x14',
                                ['>=', n, 8],
                                [
                                    select,
                                    [
                                        '==',
                                        [
                                            'or',
                                            ['xor', [load, i64, a, 0], [load, i64, b, 0]],
                                            ['xor', [load, i64, a, ['-', n, 8]], [load, i64, b, ['-', n, 8]]]
                                        ],
                                        0
                                    ],
                                    tv,
                                    [nil]
                                ]
                            ],
                            [
                                '$x14',
                                ['>=', n, 4],
                                [
                                    select,
                                    [
                                        '==',
                                        [
                                            'or',
                                            ['xor', [zext, i64, [load, i32, a, 0]], [zext, i64, [load, i32, b, 0]]],
                                            ['xor', [zext, i64, [load, i32, a, ['-', n, 4]]], [zext, i64, [load, i32, b, ['-', n, 4]]]]
                                        ],
                                        0
                                    ],
                                    tv,
                                    [nil]
                                ]
                            ],
                            [
                                '$x14',
                                ['>=', n, 2],
                                [
                                    select,
                                    [
                                        '==',
                                        [
                                            'or',
                                            ['xor', [zext, i64, [load, i16, a, 0]], [zext, i64, [load, i16, b, 0]]],
                                            ['xor', [zext, i64, [load, i16, a, ['-', n, 2]]], [zext, i64, [load, i16, b, ['-', n, 2]]]]
                                        ],
                                        0
                                    ],
                                    tv,
                                    [nil]
                                ]
                            ],
                            [
                                '$x14',
                                ['==', n, 1],
                                [select, ['==', [zext, i64, [load, i8, a, 0]], [zext, i64, [load, i8, b, 0]]], tv, [nil]]
                            ],
                            [ret, tv]
                        ],
                        [
                            'let',
                            [[k, i64, 0]],
                            [
                                impl,
                                [
                                    'x86-64',
                                    [
                                        while,
                                        ['<=', ['+', k, 16], n],
                                        [
                                            'if',
                                            ['!=', [vmask, [veq, [vload, [vec, i8, 16], a, k], [vload, [vec, i8, 16], b, k]]], 65535],
                                            [ret, [nil]]
                                        ],
                                        ['set!', k, ['+', k, 16]]
                                    ],
                                    [
                                        'if',
                                        [
                                            '!=',
                                            [vmask, [veq, [vload, [vec, i8, 16], a, ['-', n, 16]], [vload, [vec, i8, 16], b, ['-', n, 16]]]],
                                            65535
                                        ],
                                        [ret, [nil]]
                                    ],
                                    [ret, tv]
                                ],
                                [
                                    portable,
                                    [
                                        while,
                                        ['<=', ['+', k, 8], n],
                                        ['if', ['!=', [load, i64, a, k], [load, i64, b, k]], [ret, [nil]]],
                                        ['set!', k, ['+', k, 8]]
                                    ],
                                    [
                                        while,
                                        ['<', k, n],
                                        ['$x14', ['!=', ['$x5', a, k], ['$x5', b, k]], [nil]],
                                        ['set!', k, ['+', k, 1]]
                                    ],
                                    [ret, tv]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% No-TC zero-copy byte/whitespace/JSON/HTML scanner helpers for c-str export-c leaves.
% local
xa_air_rt_pal_lib_cstr_scan() ->
    [
        [
            routine,
            "rt_lib_cstr_find_byte",
            [[s, val], [start, val], [byte_v, val]],
            '->',
            [val],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [ws, ['val->i64', s], wstart, ['val->i64', start], wb, ['val->i64', byte_v]],
                ['$x12', ['and', ['or', ['xor', ws, 2], ['or', wstart, wb]], 7], [ret, ['i64->val', 15]]],
                [
                    '$x9',
                    [pos, [sar, wstart, 3], slen, [load, i64, ['i64->ptr', ws], 6]],
                    ['$x14', ['<', pos, 0], ['i64->val', 15]],
                    ['if', ['>=', pos, slen], [ret, ['i64->val', -8]]],
                    [
                        'let*',
                        [
                            [sh, i64, ['$x6', ws, -2]],
                            [sp, ptr, ['i64->ptr', ['if', ['<', sh, 0], [load, i64, ['i64->ptr', ws], 14], ['+', ws, 14]]]]
                        ],
                        [tailcall, "rt_lib_cstr_find_byte_raw", sp, pos, slen, ['and', [sar, wb, 3], 255]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_cstr_find_byte_in",
            [[s, val], [start, val], ['end', val], [ch, val]],
            '->',
            [val],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [ws, ['val->i64', s], a, ['val->i64', start], b, ['val->i64', 'end'], wch, ['val->i64', ch]],
                ['$x14', ['!=', ['and', ['or', ['or', ['xor', ws, 2], a], ['or', b, wch]], 7], 0], ['i64->val', 15]],
                [
                    '$x8',
                    [n, [load, i64, ['i64->ptr', ws], 6], lo, [sar, a, 3], hi, [sar, b, 3]],
                    ['if', ['<', hi, 0], ['set!', hi, 0]],
                    ['if', ['>', hi, n], ['set!', hi, n]],
                    ['if', ['<', lo, 0], ['set!', lo, 0]],
                    ['if', ['>', lo, hi], ['set!', lo, hi]],
                    ['if', ['==', lo, hi], [ret, ['i64->val', -8]]],
                    [
                        'let*',
                        [
                            [sh, i64, ['$x6', ws, -2]],
                            [sp, ptr, ['i64->ptr', ['if', ['<', sh, 0], [load, i64, ['i64->ptr', ws], 14], ['+', ws, 14]]]]
                        ],
                        [tailcall, "rt_lib_cstr_find_byte_raw", sp, lo, hi, ['and', [sar, wch, 3], 255]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_cstr_skip_ws",
            [[s, val], [start, val]],
            '->',
            [val],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [ws, ['val->i64', s], wstart, ['val->i64', start]],
                ['$x12', ['and', ['or', ['xor', ws, 2], wstart], 7], [ret, ['i64->val', 15]]],
                [
                    '$x9',
                    [pos, [sar, wstart, 3], slen, [load, i64, ['i64->ptr', ws], 6]],
                    ['$x14', ['<', pos, 0], ['i64->val', 15]],
                    ['if', ['>=', pos, slen], [ret, ['fix-word', [shl, slen, 3]]]],
                    [
                        'let*',
                        [
                            [sh, i64, ['$x6', ws, -2]],
                            [sp, ptr, ['i64->ptr', ['if', ['<', sh, 0], [load, i64, ['i64->ptr', ws], 14], ['+', ws, 14]]]]
                        ],
                        [
                            while,
                            ['<', pos, slen],
                            [
                                'let',
                                [[c, i64, [zext, i64, [load, i8, sp, pos]]]],
                                [
                                    'if',
                                    ['and', ['!=', c, 32], ['and', ['!=', c, 9], ['and', ['!=', c, 10], ['!=', c, 13]]]],
                                    [ret, ['fix-word', [shl, pos, 3]]]
                                ]
                            ],
                            ['set!', pos, ['+', pos, 1]]
                        ],
                        [ret, ['fix-word', [shl, slen, 3]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_cstr_find_json_special",
            [[s, val], [start, val], ['end', val]],
            '->',
            [val],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [ws, ['val->i64', s], a, ['val->i64', start], b, ['val->i64', 'end']],
                ['$x14', ['!=', ['and', ['or', ['xor', ws, 2], ['or', a, b]], 7], 0], ['i64->val', 15]],
                [
                    '$x8',
                    [n, [load, i64, ['i64->ptr', ws], 6], lo, [sar, a, 3], hi, [sar, b, 3]],
                    ['if', ['<', hi, 0], ['set!', hi, 0]],
                    ['if', ['>', hi, n], ['set!', hi, n]],
                    ['if', ['<', lo, 0], ['set!', lo, 0]],
                    ['if', ['>', lo, hi], ['set!', lo, hi]],
                    ['if', ['==', lo, hi], [ret, ['fix-word', [shl, hi, 3]]]],
                    [
                        'let*',
                        [
                            [sh, i64, ['$x6', ws, -2]],
                            [sp, ptr, ['i64->ptr', ['if', ['<', sh, 0], [load, i64, ['i64->ptr', ws], 14], ['+', ws, 14]]]]
                        ],
                        [
                            impl,
                            [
                                'x86-64',
                                [
                                    'if',
                                    ['<=', ['+', lo, 16], hi],
                                    [
                                        'let',
                                        [
                                            [v32, [vec, i8, 16], [vbcast, [vec, i8, 16], 32]],
                                            [vq, [vec, i8, 16], [vbcast, [vec, i8, 16], 34]],
                                            [vs, [vec, i8, 16], [vbcast, [vec, i8, 16], 92]]
                                        ],
                                        [
                                            while,
                                            ['<=', ['+', lo, 16], hi],
                                            [
                                                'let*',
                                                [
                                                    [w, [vec, i8, 16], [vload, [vec, i8, 16], sp, lo]],
                                                    [m, i64, [vmask, [vor, [vgt, v32, w], [vor, [veq, w, vq], [veq, w, vs]]]]]
                                                ],
                                                ['if', ['!=', m, 0], [ret, ['fix-word', [shl, ['+', lo, [ctz, m]], 3]]]]
                                            ],
                                            ['set!', lo, ['+', lo, 16]]
                                        ]
                                    ]
                                ]
                            ],
                            [portable, [progn]]
                        ],
                        [
                            while,
                            ['<', lo, hi],
                            [
                                'let',
                                [[c, i64, [zext, i64, [load, i8, sp, lo]]]],
                                [
                                    'if',
                                    ['or', ['<', c, 32], ['>=', c, 128], ['==', c, 34], ['==', c, 92]],
                                    [ret, ['fix-word', [shl, lo, 3]]]
                                ]
                            ],
                            ['set!', lo, ['+', lo, 1]]
                        ],
                        [ret, ['fix-word', [shl, hi, 3]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_cstr_find_html_special",
            [[s, val], [start, val]],
            '->',
            [val],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [ws, ['val->i64', s], wstart, ['val->i64', start]],
                ['$x12', ['and', ['or', ['xor', ws, 2], wstart], 7], [ret, ['i64->val', 15]]],
                [
                    '$x9',
                    [pos, [sar, wstart, 3], slen, [load, i64, ['i64->ptr', ws], 6]],
                    ['if', ['<', pos, 0], ['set!', pos, 0]],
                    ['if', ['>=', pos, slen], [ret, ['i64->val', -8]]],
                    [
                        'let*',
                        [
                            [sh, i64, ['$x6', ws, -2]],
                            [sp, ptr, ['i64->ptr', ['if', ['<', sh, 0], [load, i64, ['i64->ptr', ws], 14], ['+', ws, 14]]]]
                        ],
                        [
                            impl,
                            [
                                'x86-64',
                                [
                                    'if',
                                    ['<=', ['+', pos, 16], slen],
                                    [
                                        'let',
                                        [
                                            [k34, [vec, i8, 16], [vbcast, [vec, i8, 16], 34]],
                                            [k1, [vec, i8, 16], [vbcast, [vec, i8, 16], 1]],
                                            [k39, [vec, i8, 16], [vbcast, [vec, i8, 16], 39]],
                                            [k2, [vec, i8, 16], [vbcast, [vec, i8, 16], 2]],
                                            [k62, [vec, i8, 16], [vbcast, [vec, i8, 16], 62]]
                                        ],
                                        [
                                            while,
                                            ['<=', ['+', pos, 16], slen],
                                            [
                                                'let*',
                                                [
                                                    [v, [vec, i8, 16], [vload, [vec, i8, 16], sp, pos]],
                                                    [m, i64, [vmask, [vor, [veq, v, k34], [vor, [veq, [vor, v, k1], k39], [veq, [vor, v, k2], k62]]]]]
                                                ],
                                                ['if', ['!=', m, 0], [ret, ['fix-word', [shl, ['+', pos, [ctz, m]], 3]]]]
                                            ],
                                            ['set!', pos, ['+', pos, 16]]
                                        ]
                                    ]
                                ]
                            ],
                            [portable, [progn]]
                        ],
                        [
                            while,
                            ['<', pos, slen],
                            [
                                'let',
                                [[c, i64, [zext, i64, [load, i8, sp, pos]]]],
                                [
                                    'if',
                                    ['or', ['==', c, 34], ['==', ['or', c, 1], 39], ['==', ['or', c, 2], 62]],
                                    [ret, ['fix-word', [shl, pos, 3]]]
                                ]
                            ],
                            ['set!', pos, ['+', pos, 1]]
                        ],
                        [ret, ['i64->val', -8]]
                    ]
                ]
            ]
        ]
    ].

%% Raw compact --lib lifecycle and FFI handle routine bundle.
xa_air_rt_pal_lib_raw() ->
    _Th1 = xa_air_rt_pal_lib_shutdown_and_error(),
    _Th2 = xa_append_fast(xa_air_rt_pal_lib_cstr_scan(), _Th1),
    _Th3 = xa_append_fast(xa_air_rt_pal_lib_cstr_find(), _Th2),
    _Th4 = xa_append_fast(xa_air_rt_pal_lib_cstr_len_byte(), _Th3),
    _Th5 = xa_append_fast(xa_air_rt_pal_ext_bytes_revoke_api(), _Th4),
    _Th6 = xa_append_fast(xa_air_rt_pal_ext_bytes_revoke(), _Th5),
    _Th7 = xa_append_fast(xa_air_rt_pal_ext_bytes_reg(), _Th6),
    _Th8 = xa_append_fast(xa_air_rt_pal_ext_bytes_va_rel(), _Th7),
    _Th9 = xa_append_fast(xa_air_rt_pal_ext_bytes_va(), _Th8),
    _Th10 = xa_append_fast(xa_air_rt_pal_ext_bytes_core(), _Th9),
    _Th11 = xa_append_fast(xa_air_rt_pal_ffi_handles_ctl(), _Th10),
    _Th12 = xa_append_fast(xa_air_rt_pal_ffi_handles_rw(), _Th11),
    _Th13 = xa_append_fast(xa_air_rt_pal_lib_stop_threads(), _Th12),
    _Th14 = xa_append_fast(xa_air_rt_pal_lib_stop_pool(), _Th13),
    _Th15 = xa_append_fast(xa_air_rt_pal_lib_reap_and_free(), _Th14),
    _Th16 = xa_append_fast(xa_air_rt_pal_lib_wake_and_evict(), _Th15),
    _Th17 = xa_append_fast(xa_air_rt_pal_lib_detach_and_stop_check(), _Th16),
    _Th18 = xa_append_fast(xa_air_rt_pal_lib_init_and_attach(), _Th17),
    _Th19 = xa_append_fast(xa_air_rt_pal_lib_init_and_rollback(), _Th18),
    _Th20 = xa_append_fast(xa_air_rt_pal_lib_thread_contexts(), _Th19),
    _Th21 = xa_append_fast(xa_air_rt_pal_lib_messages_and_actors(), _Th20),
    xa_append_fast(xa_air_rt_pal_lib_lifecycle_state(), _Th21).

%% Return linearizable --lib lifecycle routines (eagerly expanded).
xa_air_rt_pal_lib_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_pal_lib_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Lazy --lib lifecycle routines expanded on demand only when reachable.
xa_air_rt_pal_lib_routines_lazy() ->
    xa_air_rt_w1n_lazy_list(xa_air_rt_pal_lib_raw(), w2p, nil, nil).

%% Provide fd I/O and normalize path and fd stat results.
% local
xa_air_rt_pal_fs_file_io() ->
    [
        [
            routine,
            "rt_pal_open",
            [['$x7', path, pal_flags, mode]],
            i64,
            [
                '$x9',
                [os_fl, [call, "rt_pal_map_open_flags", pal_flags]],
                [
                    impl,
                    [
                        apple,
                        [
                            '$x9',
                            [fd, [sext, i64, [trunc, i32, ['call-ext-raw', "open", 2, path, os_fl, mode]]]],
                            ['if', ['<', fd, 0], [tailcall, "rt_pal_neg_errno"]],
                            [ret, fd]
                        ]
                    ],
                    [portable, [ret, [sys, openat, -100, path, os_fl, mode]]]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_close",
            [[fd, i64]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "close", 0, fd]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, close, fd]]]
            ]
        ],
        [
            routine,
            "rt_pal_read",
            [['$x7', fd, buf, n]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, ['call-ext-raw', "read", 0, fd, buf, n]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, rc]
                    ]
                ],
                [portable, [ret, [sys, read, fd, buf, n]]]
            ]
        ],
        [
            routine,
            "rt_pal_write",
            [['$x7', fd, buf, n]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, ['call-ext-raw', "write", 0, fd, buf, n]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, rc]
                    ]
                ],
                [portable, [ret, [sys, write, fd, buf, n]]]
            ]
        ],
        [
            routine,
            "rt_pal_stat",
            [['$x7', path, nofollow, out_i]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x8',
                        [
                            sb_i,
                            ['ptr->i64', [alloca, 160]],
                            rc,
                            [
                                'if',
                                ['!=', nofollow, 0],
                                [sext, i64, [trunc, i32, ['call-ext-raw', "lstat", 0, path, sb_i]]],
                                [sext, i64, [trunc, i32, ['call-ext-raw', "stat", 0, path, sb_i]]]
                            ]
                        ],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            'let*',
                            [[sbp, ptr, ['i64->ptr', sb_i]], [out, ptr, ['i64->ptr', out_i]], [sdev, i64, ['$x29', sbp, 0]]],
                            [store, i32, out, 0, [zext, i32, [load, i16, sbp, 4]]],
                            [store, i32, out, 4, [trunc, i32, 0]],
                            [
                                '$x3',
                                out,
                                8,
                                [load, i64, sbp, 96],
                                16,
                                [load, i64, sbp, 48],
                                24,
                                [load, i64, sbp, 56],
                                32,
                                [load, i64, sbp, 8],
                                40,
                                ['$x28', ['$x21', sdev, 24, 255], 32, ['and', sdev, 16777215]]
                            ],
                            [ret, 0]
                        ]
                    ]
                ],
                [
                    portable,
                    [
                        'let*',
                        [[tmp, ptr, [alloca, 48]], [rc, i64, [call, "rt_w1s_stat_path", path, nofollow, tmp]]],
                        ['if', ['!=', rc, 0], [ret, rc]],
                        [
                            'let',
                            [[out, ptr, ['i64->ptr', out_i]]],
                            [store, i32, out, 0, [trunc, i32, [load, i64, tmp, 0]]],
                            [store, i32, out, 4, [trunc, i32, 0]],
                            [
                                '$x3',
                                out,
                                8,
                                [load, i64, tmp, 8],
                                16,
                                [load, i64, tmp, 16],
                                24,
                                0,
                                32,
                                [load, i64, tmp, 24],
                                40,
                                [load, i64, tmp, 32]
                            ],
                            [ret, 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_fstat",
            [['$x7', fd, out_i]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x8',
                        [
                            sb_i,
                            ['ptr->i64', [alloca, 160]],
                            rc,
                            [sext, i64, [trunc, i32, ['call-ext-raw', "fstat", 0, fd, sb_i]]]
                        ],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            'let*',
                            [[sbp, ptr, ['i64->ptr', sb_i]], [out, ptr, ['i64->ptr', out_i]], [sdev, i64, ['$x29', sbp, 0]]],
                            [store, i32, out, 0, [zext, i32, [load, i16, sbp, 4]]],
                            [store, i32, out, 4, [trunc, i32, 0]],
                            [
                                '$x3',
                                out,
                                8,
                                [load, i64, sbp, 96],
                                16,
                                [load, i64, sbp, 48],
                                24,
                                [load, i64, sbp, 56],
                                32,
                                [load, i64, sbp, 8],
                                40,
                                ['$x28', ['$x21', sdev, 24, 255], 32, ['and', sdev, 16777215]]
                            ],
                            [ret, 0]
                        ]
                    ]
                ],
                [
                    portable,
                    [
                        'let*',
                        [[tmp, ptr, [alloca, 48]], [rc, i64, [call, "rt_w1s_stat_fd", fd, tmp]]],
                        ['if', ['!=', rc, 0], [ret, rc]],
                        [
                            'let',
                            [[out, ptr, ['i64->ptr', out_i]]],
                            [store, i32, out, 0, [trunc, i32, [load, i64, tmp, 0]]],
                            [store, i32, out, 4, [trunc, i32, 0]],
                            [
                                '$x3',
                                out,
                                8,
                                [load, i64, tmp, 8],
                                16,
                                [load, i64, tmp, 16],
                                24,
                                0,
                                32,
                                [load, i64, tmp, 24],
                                40,
                                [load, i64, tmp, 32]
                            ],
                            [ret, 0]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Wrap path operations and descriptor flag changes in the PAL ABI.
% local
xa_air_rt_pal_fs_paths_and_flags() ->
    [
        [
            routine,
            "rt_pal_mkdir",
            [['$x7', path, mode]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "mkdir", 0, path, mode]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, mkdirat, -100, path, mode]]]
            ]
        ],
        [
            routine,
            "rt_pal_unlink",
            [[path, i64]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "unlink", 0, path]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, unlinkat, -100, path, 0]]]
            ]
        ],
        [
            routine,
            "rt_pal_rename",
            [['$x7', src, dst]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "rename", 0, src, dst]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, renameat, -100, src, -100, dst]]]
            ]
        ],
        [
            routine,
            "rt_pal_readlink",
            [['$x7', path, buf, buflen]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, ['call-ext-raw', "readlink", 0, path, buf, buflen]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, rc]
                    ]
                ],
                [portable, [ret, [sys, readlinkat, -100, path, buf, buflen]]]
            ]
        ],
        [
            routine,
            "rt_pal_getcwd",
            [['$x7', buf, buflen]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [p, ['call-ext-raw', "getcwd", 0, buf, buflen]],
                        ['if', ['==', p, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            'let',
                            [[n, i64, 0]],
                            [
                                while,
                                ['and', ['<', n, buflen], ['!=', ['$x5', ['i64->ptr', ['+', buf, n]], 0], 0]],
                                ['set!', n, ['+', n, 1]]
                            ],
                            [ret, ['+', n, 1]]
                        ]
                    ]
                ],
                [portable, [ret, [sys, getcwd, buf, buflen]]]
            ]
        ],
        [
            routine,
            "rt_pal_chmod",
            [['$x7', path, mode]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "chmod", 0, path, mode]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, fchmodat, -100, path, mode, 0]]]
            ]
        ],
        [
            routine,
            "rt_pal_fcntl_nonblock",
            [['$x7', fd, on]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [fl, [sext, i64, [trunc, i32, ['call-ext-raw', "fcntl", 2, fd, 3]]]],
                        ['if', ['<', fl, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            '$x8',
                            [
                                nfl,
                                ['if', ['!=', on, 0], ['or', fl, 4], ['and', fl, -5]],
                                rc,
                                [sext, i64, [trunc, i32, ['call-ext-raw', "fcntl", 2, fd, 4, nfl]]]
                            ],
                            ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                            [ret, 0]
                        ]
                    ]
                ],
                [
                    portable,
                    [
                        '$x9',
                        [fl, [sys, fcntl, fd, 3, 0]],
                        ['$x14', ['<', fl, 0], fl],
                        [
                            '$x9',
                            [nfl, ['if', ['!=', on, 0], ['or', fl, 2048], ['and', fl, -2049]]],
                            [ret, [sys, fcntl, fd, 4, nfl]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_fcntl_cloexec",
            [[fd, i64]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "fcntl", 2, fd, 2, 1]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, fcntl, fd, 2, 1]]]
            ]
        ]
    ].

%% Provide clocks, RNG, exit, pipes, and executable path lookup.
% local
xa_air_rt_pal_fs_process_basics() ->
    [
        [
            routine,
            "rt_pal_clock_ns",
            nil,
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x8',
                        [
                            ts_i,
                            ['ptr->i64', [alloca, 16]],
                            rc,
                            [sext, i64, [trunc, i32, ['call-ext-raw', "clock_gettime", 0, 6, ts_i]]]
                        ],
                        ['if', ['<', rc, 0], [ret, 0]],
                        [
                            'let',
                            [[ts, ptr, ['i64->ptr', ts_i]]],
                            [ret, ['+', ['*', [load, i64, ts, 0], 1000000000], [load, i64, ts, 8]]]
                        ]
                    ]
                ],
                [
                    portable,
                    [
                        'let*',
                        [[ts, ptr, [alloca, 16]], ['_rc', i64, [sys, clock_gettime, 1, ['ptr->i64', ts]]]],
                        [ret, ['+', ['*', [load, i64, ts, 0], 1000000000], [load, i64, ts, 8]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_nanosleep",
            [[ns, i64]],
            i64,
            ['if', ['<=', ns, 0], [ret, 0]],
            [
                'let*',
                [[ts_i, i64, ['ptr->i64', [alloca, 16]]], [ts, ptr, ['i64->ptr', ts_i]]],
                ['$x3', ts, 0, [sdiv, ns, 1000000000], 8, [srem, ns, 1000000000]],
                [
                    impl,
                    [
                        apple,
                        [
                            '$x9',
                            [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "nanosleep", 0, ts_i, 0]]]],
                            ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                            [ret, 0]
                        ]
                    ],
                    [portable, [ret, [sys, nanosleep, ts_i, 0]]]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_getrandom",
            [['$x7', buf, n]],
            i64,
            [
                impl,
                [apple, ['call-ext-raw-void', "arc4random_buf", 0, buf, n], [ret, n]],
                [portable, [ret, [sys, getrandom, buf, n, 0]]]
            ]
        ],
        [
            routine,
            "rt_pal_exit",
            [[code, i64]],
            '->',
            nil,
            [attrs, noguard],
            [impl, [apple, ['call-ext-raw-void', "_exit", 0, code]], [portable, ['sys-void', exit_group, code]]]
        ],
        [
            routine,
            "rt_pal_pipe",
            [[fds_ptr, i64]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "pipe", 0, fds_ptr]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            '$x9',
                            [
                                rfd,
                                [sext, i64, [load, i32, ['i64->ptr', fds_ptr], 0]],
                                wfd,
                                [sext, i64, [load, i32, ['i64->ptr', fds_ptr], 4]]
                            ],
                            ['call-void', "rt_pal_fcntl_cloexec", rfd],
                            ['call-void', "rt_pal_fcntl_cloexec", wfd],
                            [ret, 0]
                        ]
                    ]
                ],
                [portable, [ret, [sys, pipe2, fds_ptr, 524288]]]
            ]
        ],
        [
            routine,
            "rt_pal_self_exe",
            [['$x7', buf, buflen]],
            i64,
            [
                impl,
                [
                    darwin,
                    [
                        '$x9',
                        [sz_i, ['ptr->i64', [alloca, 8]]],
                        [store, i32, ['i64->ptr', sz_i], 0, [trunc, i32, buflen]],
                        [
                            '$x9',
                            [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "_NSGetExecutablePath", 0, buf, sz_i]]]],
                            ['if', ['!=', rc, 0], [ret, -34]],
                            [
                                'let',
                                [[n, i64, 0]],
                                [
                                    while,
                                    ['and', ['<', n, buflen], ['!=', ['$x5', ['i64->ptr', ['+', buf, n]], 0], 0]],
                                    ['set!', n, ['+', n, 1]]
                                ],
                                [ret, n]
                            ]
                        ]
                    ]
                ],
                [ios, [ret, -38]],
                ['ios-sim', [ret, -38]],
                [portable, [ret, -38]]
            ]
        ]
    ].

%% Enumerate directory entries through the native filesystem ABI.
% local
xa_air_rt_pal_fs_directory_list() ->
    [
        [
            routine,
            "rt_pal_dir_list",
            [[path_cstr, i64]],
            val,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [dirp, ['call-ext-raw', "opendir", 0, path_cstr]],
                        ['if', ['==', dirp, 0], [ret, [nil]]],
                        [
                            '$x9',
                            [buf, [sys, mmap, 0, 65536, 3, 34, -1, 0], cap, 65536, used, 0, oom, 0],
                            [
                                '$x11',
                                ['or', ['<=', buf, 0], ['u>', buf, -4096]],
                                ['call-ext-raw-void', "closedir", 0, dirp],
                                ['call-void', "rt_gc_oom"],
                                [ret, [nil]]
                            ],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    'let',
                                    [[ent, i64, ['call-ext-raw', "readdir", 0, dirp]]],
                                    ['if', ['==', ent, 0], [break]],
                                    [
                                        '$x8',
                                        [namlen, [zext, i64, [load, i16, ['i64->ptr', ent], 18]], name_p, ['+', ent, 21], skip, 0],
                                        [
                                            'if',
                                            ['==', namlen, 1],
                                            ['if', ['==', [zext, i64, [load, i8, ['i64->ptr', name_p], 0]], 46], ['set!', skip, 1]]
                                        ],
                                        [
                                            'if',
                                            ['==', namlen, 2],
                                            [
                                                'if',
                                                [
                                                    'and',
                                                    ['==', [zext, i64, [load, i8, ['i64->ptr', name_p], 0]], 46],
                                                    ['==', [zext, i64, [load, i8, ['i64->ptr', name_p], 1]], 46]
                                                ],
                                                ['set!', skip, 1]
                                            ]
                                        ],
                                        [
                                            '$x13',
                                            skip,
                                            [
                                                progn,
                                                [
                                                    'if',
                                                    ['u>', ['$x40', used, namlen, 2], cap],
                                                    [
                                                        '$x9',
                                                        [nb, [sys, mmap, 0, [shl, cap, 1], 3, 34, -1, 0]],
                                                        ['$x11', ['or', ['<=', nb, 0], ['u>', nb, -4096]], ['set!', oom, 1], [break]],
                                                        [memcpy, ['i64->ptr', nb], ['i64->ptr', buf], used],
                                                        ['sys-void', munmap, buf, cap],
                                                        ['$x10', buf, nb, cap, [shl, cap, 1]]
                                                    ]
                                                ],
                                                [store, i16, ['i64->ptr', ['+', buf, used]], 0, [trunc, i16, namlen]],
                                                [
                                                    'if',
                                                    ['>', namlen, 0],
                                                    [memcpy, ['i64->ptr', ['$x40', buf, used, 2]], ['i64->ptr', name_p], namlen]
                                                ],
                                                ['set!', used, ['$x40', used, namlen, 2]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['call-ext-raw-void', "closedir", 0, dirp],
                            ['$x12', oom, [progn, ['sys-void', munmap, buf, cap], ['call-void', "rt_gc_oom"], [ret, [nil]]]],
                            [
                                'let',
                                [[tc, i64, ['tc-load', base]], [acc, val, [nil]], [off, i64, 0]],
                                [store, i64, ['i64->ptr', ['+', tc, 88]], 0, buf],
                                [store, i64, ['i64->ptr', ['+', tc, 312]], 0, cap],
                                [
                                    while,
                                    ['<', off, used],
                                    [
                                        'let*',
                                        [
                                            [nl, i64, [zext, i64, [load, i16, ['i64->ptr', ['+', buf, off]], 0]]],
                                            [s, val, [call, "rt_str_alloc", nl]],
                                            [dst, i64, ['+', ['-', ['val->i64', s], 2], 16]]
                                        ],
                                        ['if', ['>', nl, 0], [memcpy, ['i64->ptr', dst], ['i64->ptr', ['+', ['+', buf, off], 2]], nl]],
                                        ['$x10', acc, [call, "rt_b_cons", s, acc], off, ['$x40', off, nl, 2]]
                                    ]
                                ],
                                [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                ['sys-void', munmap, buf, cap],
                                [ret, acc]
                            ]
                        ]
                    ]
                ],
                [portable, [ret, [nil]]]
            ]
        ]
    ].

%% Provide process spawning and PATH-based executable lookup.
% local
xa_air_rt_pal_fs_spawn() ->
    [
        [
            routine,
            "rt_pal_posix_spawn",
            [['$x7', pid_out, path, file_actions, attrp, argv, envp]],
            i64,
            [
                impl,
                [
                    darwin,
                    [
                        '$x9',
                        [
                            rc,
                            [
                                sext,
                                i64,
                                [trunc, i32, ['call-ext-raw', "posix_spawn", 0, pid_out, path, file_actions, attrp, argv, envp]]
                            ]
                        ],
                        ['$x14', ['!=', rc, 0], ['-', 0, [call, "rt_pal_map_os_errno", rc]]],
                        [ret, 0]
                    ]
                ],
                [ios, [ret, -38]],
                ['ios-sim', [ret, -38]],
                [portable, [ret, -38]]
            ]
        ],
        [
            routine,
            "rt_pal_spawn_exec",
            [['$x7', path, argv, envp, in_fd, out_fd, err_fd]],
            i64,
            [
                impl,
                [
                    darwin,
                    [
                        '$x8',
                        [
                            attr_i,
                            ['ptr->i64', [alloca, 8]],
                            fa_i,
                            ['ptr->i64', [alloca, 8]],
                            sigset_i,
                            ['ptr->i64', [alloca, 8]],
                            pid_i,
                            ['ptr->i64', [alloca, 8]],
                            rc1,
                            [sext, i64, [trunc, i32, ['call-ext-raw', "posix_spawnattr_init", 0, attr_i]]]
                        ],
                        ['$x12', rc1, [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc1]]]],
                        ['call-ext-raw-void', "posix_spawnattr_setflags", 0, attr_i, 16388],
                        [store, i32, ['i64->ptr', sigset_i], 0, [trunc, i32, 16781312]],
                        ['call-ext-raw-void', "posix_spawnattr_setsigdefault", 0, attr_i, sigset_i],
                        [
                            '$x9',
                            [rc2, [sext, i64, [trunc, i32, ['call-ext-raw', "posix_spawn_file_actions_init", 0, fa_i]]]],
                            [
                                '$x12',
                                rc2,
                                [
                                    progn,
                                    ['call-ext-raw-void', "posix_spawnattr_destroy", 0, attr_i],
                                    [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc2]]]
                                ]
                            ],
                            [
                                'if',
                                ['and', ['>=', in_fd, 0], ['!=', in_fd, 0]],
                                ['call-ext-raw-void', "posix_spawn_file_actions_adddup2", 0, fa_i, in_fd, 0],
                                ['call-ext-raw-void', "posix_spawn_file_actions_addinherit_np", 0, fa_i, 0]
                            ],
                            [
                                'if',
                                ['and', ['>=', out_fd, 0], ['!=', out_fd, 1]],
                                ['call-ext-raw-void', "posix_spawn_file_actions_adddup2", 0, fa_i, out_fd, 1],
                                ['call-ext-raw-void', "posix_spawn_file_actions_addinherit_np", 0, fa_i, 1]
                            ],
                            [
                                'if',
                                ['and', ['>=', err_fd, 0], ['!=', err_fd, 2]],
                                ['call-ext-raw-void', "posix_spawn_file_actions_adddup2", 0, fa_i, err_fd, 2],
                                ['call-ext-raw-void', "posix_spawn_file_actions_addinherit_np", 0, fa_i, 2]
                            ],
                            [store, i32, ['i64->ptr', pid_i], 0, [trunc, i32, 0]],
                            [
                                '$x9',
                                [
                                    rc3,
                                    [
                                        sext,
                                        i64,
                                        [
                                            trunc,
                                            i32,
                                            [
                                                'call-ext-raw',
                                                "posix_spawn",
                                                0,
                                                pid_i,
                                                path,
                                                fa_i,
                                                attr_i,
                                                argv,
                                                ['$x12', envp, envp, ['$x6', ['call-ext-raw', "_NSGetEnviron", 0], 0]]
                                            ]
                                        ]
                                    ]
                                ],
                                ['call-ext-raw-void', "posix_spawn_file_actions_destroy", 0, fa_i],
                                ['call-ext-raw-void', "posix_spawnattr_destroy", 0, attr_i],
                                ['$x12', rc3, [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc3]]]],
                                [ret, [sext, i64, [load, i32, ['i64->ptr', pid_i], 0]]]
                            ]
                        ]
                    ]
                ],
                [ios, [ret, -38]],
                ['ios-sim', [ret, -38]],
                [portable, [ret, -38]]
            ]
        ],
        [
            routine,
            "rt_pal_spawn_exec_search",
            [['$x7', cmd, argv, envp, in_fd, out_fd, err_fd]],
            i64,
            [
                impl,
                [
                    darwin,
                    [
                        '$x9',
                        [
                            clen,
                            0,
                            has_slash,
                            0,
                            pid,
                            -2,
                            k,
                            0,
                            pbuf,
                            ['ptr->i64', [alloca, 512]],
                            st_buf,
                            ['ptr->i64', [alloca, 160]]
                        ],
                        [
                            while,
                            ['<', clen, 4096],
                            [
                                '$x9',
                                [c, ['$x5', ['i64->ptr', cmd], clen]],
                                ['if', ['==', c, 0], [break]],
                                ['if', ['==', c, 47], ['set!', has_slash, 1]]
                            ],
                            ['set!', clen, ['+', clen, 1]]
                        ],
                        ['$x13', clen, [ret, -2]],
                        ['$x16', ['!=', has_slash, 0], "rt_pal_spawn_exec", cmd, argv, envp, in_fd, out_fd, err_fd],
                        ['$x14', ['>=', clen, 480], -36],
                        [
                            while,
                            ['<', k, 3],
                            [
                                'let*',
                                [
                                    [
                                        pv,
                                        val,
                                        [
                                            'if',
                                            ['==', k, 0],
                                            [data, "rt_d_w1s_usrbin"],
                                            ['if', ['==', k, 1], [data, "rt_d_w1s_bin"], [data, "rt_d_w1s_usrlocbin"]]
                                        ]
                                    ],
                                    ['$x2', po, ['-', ['val->i64', pv], 2], pl, [load, i64, ['i64->ptr', po], 8]]
                                ],
                                [memcpy, ['i64->ptr', pbuf], ['i64->ptr', ['+', po, 16]], pl],
                                [memcpy, ['i64->ptr', ['+', pbuf, pl]], ['i64->ptr', cmd], ['+', clen, 1]],
                                [
                                    '$x13',
                                    [sext, i64, [trunc, i32, ['call-ext-raw', "stat", 0, pbuf, st_buf]]],
                                    [
                                        progn,
                                        ['set!', pid, [call, "rt_pal_spawn_exec", pbuf, argv, envp, in_fd, out_fd, err_fd]],
                                        [break]
                                    ]
                                ]
                            ],
                            ['set!', k, ['+', k, 1]]
                        ],
                        [ret, pid]
                    ]
                ],
                [portable, [ret, -38]]
            ]
        ]
    ].

%% Raw compact PAL file, filesystem, time, RNG, and process routines.
xa_air_rt_pal_fs_raw() ->
    _Th1 = xa_air_rt_pal_fs_spawn(),
    _Th2 = xa_append_fast(xa_air_rt_pal_fs_directory_list(), _Th1),
    _Th3 = xa_append_fast(xa_air_rt_pal_fs_process_basics(), _Th2),
    _Th4 = xa_append_fast(xa_air_rt_pal_fs_paths_and_flags(), _Th3),
    xa_append_fast(xa_air_rt_pal_fs_file_io(), _Th4).

%% Return PAL file, filesystem, time, RNG, and process routines (eagerly expanded).
xa_air_rt_pal_fs_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_pal_fs_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Lazy PAL file, filesystem, time, RNG, and process routines expanded on demand only when reachable.
xa_air_rt_pal_fs_routines_lazy() ->
    xa_air_rt_w1n_lazy_list(xa_air_rt_pal_fs_raw(), w2p, nil, nil).


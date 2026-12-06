% [Alien pure view (erlang) | 12 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_pal_lib_routines/0]).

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
                        'let',
                        [[dst, i64, ['sym-addr', "rt_lib_init_errbuf"]], [i, i64, 0]],
                        [
                            'if',
                            ['!=', src_i, 0],
                            [
                                while,
                                ['<', i, 255],
                                [
                                    'let',
                                    [[b, i8, [load, i8, ['i64->ptr', ['+', src_i, i]], 0]]],
                                    ['if', ['==', [zext, i64, b], 0], [break]],
                                    [store, i8, ['i64->ptr', ['+', dst, i]], 0, b],
                                    ['set!', i, ['+', i, 1]]
                                ]
                            ]
                        ],
                        [store, i8, ['i64->ptr', ['+', dst, i]], 0, [trunc, i8, 0]]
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
                        'let',
                        [[cur, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_perm_chunk_head"]], 0]]],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                'let',
                                [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]], [sz, i64, [load, i64, ['i64->ptr', cur], 8]]],
                                ['call-void', "rt_pal_munmap_raw", cur, sz],
                                ['set!', cur, nxt]
                            ]
                        ],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_perm_chunk_head"]], 0, 0],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_perm_ptr"]], 0, 0],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_perm_end"]], 0, 0]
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
                'let',
                [
                    [ns, i64, [load, i64, ['i64->ptr', sc], 0]],
                    [nsz, i64, [load, i64, ['i64->ptr', sc], 16]],
                    [os, i64, [load, i64, ['i64->ptr', sc], 24]],
                    [oe, i64, [load, i64, ['i64->ptr', sc], 32]],
                    [rb, i64, [load, i64, ['i64->ptr', sc], 48]],
                    [rcap, i64, [load, i64, ['i64->ptr', sc], 56]],
                    [nc, i64, [load, i64, ['i64->ptr', ['+', sc, 2152]], 0]]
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
                ['if', ['u>', nc, 64], ['set!', nc, 64]],
                [
                    'let',
                    [[ci, i64, 0]],
                    [
                        while,
                        ['<', ci, nc],
                        [
                            'let*',
                            [[slot, i64, ['+', ['+', sc, 2160], [shl, ci, 3]]], [ch, i64, [load, i64, ['i64->ptr', slot], 0]]],
                            [
                                'if',
                                ['!=', ch, 0],
                                [progn, [store, i64, ['i64->ptr', slot], 0, 0], ['call-void', "rt_pal_munmap_raw", ch, 16384]]
                            ]
                        ],
                        ['set!', ci, ['+', ci, 1]]
                    ]
                ],
                [store, i64, ['i64->ptr', sc], 0, 0],
                [store, i64, ['i64->ptr', sc], 8, 0],
                [store, i64, ['i64->ptr', sc], 24, 0],
                [store, i64, ['i64->ptr', sc], 32, 0],
                [store, i64, ['i64->ptr', sc], 48, 0],
                [store, i64, ['i64->ptr', sc], 56, 0],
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
                                'let',
                                [
                                    [nxt, i64, [load, i64, ['i64->ptr', cur], 0]],
                                    [fl, i64, [load, i64, ['i64->ptr', cur], 16]],
                                    [ab, i64, [load, i64, ['i64->ptr', cur], 8]]
                                ],
                                [
                                    'if',
                                    ['!=', ['and', fl, 3746994889972252672], 0],
                                    [
                                        'let',
                                        [[done, i64, 0]],
                                        [
                                            while,
                                            ['==', done, 0],
                                            [
                                                'let',
                                                [[old, i64, ['load-acq', i64, oh, 0]]],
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
                        ['if', ['==', ['load-acq', i64, oh, 0], 0], [ret]],
                        [
                            'let',
                            [[cur, i64, [xchg, i64, oh, 0, 0]]],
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
                        'let',
                        [
                            [cur, i64, [xchg, i64, ['i64->ptr', ['sym-addr', "rt_lib_orphan_msgs"]], 0, 0]],
                            [nsz, i64, ['if', ['==', ['arch-id'], 1], 16384, 4096]]
                        ],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                'let',
                                [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]], [ab, i64, [load, i64, ['i64->ptr', cur], 8]]],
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
                            'let',
                            [[stash, i64, [load, i64, ap, 24]]],
                            [store, i64, ap, 24, 0],
                            ['call-void', "rt_lib_release_msgs", stash]
                        ],
                        ['call-void', "rt_lib_release_msgs", [xchg, i64, ap, 16, 1]]
                    ],
                    [ret]
                ]
            ]
        ]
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
                'if',
                ['!=', [load, i64, ['i64->ptr', ['+', tc, 70048]], 0], 0],
                [
                    progn,
                    [store, i64, ['i64->ptr', ['+', tc, 70048]], 0, 0],
                    ['call-void', "rt_lib_err_active_add", -1]
                ]
            ],
            [
                'let',
                [[act, i64, [load, i64, ['i64->ptr', ['+', tc, 264]], 0]]],
                [
                    'if',
                    ['and', ['!=', act, 0], ['!=', ['load-acq', i64, ['i64->ptr', act], 40], 0]],
                    ['call-void', "rt_lib_actor_detach", act]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 264]], 0, 0]
            ],
            [
                'let',
                [[cur, i64, [load, i64, ['i64->ptr', ['+', tc, 70064]], 0]]],
                [store, i64, ['i64->ptr', ['+', tc, 70064]], 0, 0],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'let',
                        [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]], [sz, i64, [load, i64, ['i64->ptr', cur], 8]]],
                        ['if', ['!=', sz, 0], ['call-void', "rt_pal_munmap_raw", cur, sz]],
                        ['set!', cur, nxt]
                    ]
                ]
            ],
            ['call-void', "rt_w2p_sbin_release_all_tc", tc, 1],
            ['call-void', "rt_w1s_fut_weak_release_all", tc, 1],
            ['call-void', "rt_lib_free_scratch", [load, i64, ['i64->ptr', ['+', tc, 69640]], 0]],
            [
                'let',
                [
                    [rb, i64, [load, i64, ['i64->ptr', ['+', tc, 120]], 0]],
                    [rcap, i64, [load, i64, ['i64->ptr', ['+', tc, 136]], 0]]
                ],
                [
                    'if',
                    ['and', ['!=', rb, 0], ['>', rcap, 0]],
                    ['call-void', "rt_pal_munmap_raw", rb, [shl, rcap, 3]]
                ]
            ],
            [
                'let',
                [
                    [os, i64, [load, i64, ['i64->ptr', ['+', tc, 40]], 0]],
                    [oe, i64, [load, i64, ['i64->ptr', ['+', tc, 48]], 0]]
                ],
                [
                    'if',
                    ['and', ['!=', os, 0], ['u>', oe, os]],
                    ['call-void', "rt_pal_munmap_raw", os, ['-', oe, os]]
                ]
            ],
            [
                'let',
                [
                    [as, i64, [load, i64, ['i64->ptr', ['+', tc, 64]], 0]],
                    [ae, i64, [load, i64, ['i64->ptr', ['+', tc, 72]], 0]]
                ],
                [
                    'if',
                    ['and', ['!=', as, 0], ['u>', ae, as]],
                    ['call-void', "rt_pal_munmap_raw", as, ['-', ae, as]]
                ]
            ],
            [
                'let',
                [
                    [ns, i64, [load, i64, ['i64->ptr', ['+', tc, 16]], 0]],
                    [ne, i64, [load, i64, ['i64->ptr', ['+', tc, 24]], 0]]
                ],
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
                'let',
                [[tc, i64, [call, "rt_pal_mmap_anon_raw", 131072]]],
                ['if', ['or', ['<=', tc, 0], ['u>', tc, -4096]], [ret, 0]],
                [
                    'let',
                    [[nur, i64, [call, "rt_pal_mmap_anon_raw", 4194304]]],
                    [
                        'if',
                        ['or', ['<=', nur, 0], ['u>', nur, -4096]],
                        [progn, ['call-void', "rt_pal_munmap_raw", tc, 131072], [ret, 0]]
                    ],
                    [store, i64, ['i64->ptr', tc], 0, tc],
                    [store, i64, ['i64->ptr', ['+', tc, 16]], 0, nur],
                    [store, i64, ['i64->ptr', ['+', tc, 24]], 0, ['+', nur, 4194304]],
                    [store, i64, ['i64->ptr', ['+', tc, 32]], 0, 4194304],
                    [store, i64, ['i64->ptr', ['+', tc, 80]], 0, 4194304],
                    [store, i64, ['i64->ptr', ['+', tc, 272]], 0, non_main],
                    [store, i64, ['i64->ptr', ['+', tc, 320]], 0, 3],
                    [store, i64, ['i64->ptr', ['+', tc, 70016]], 0, nur],
                    [store, i64, ['i64->ptr', ['+', tc, 70024]], 0, ['+', nur, 4194304]],
                    [
                        'let',
                        [[slim, i64, [call, "rt_pal_stack_limit_raw"]]],
                        [store, i64, ['i64->ptr', ['+', tc, 504]], 0, slim]
                    ],
                    [ret, tc]
                ]
            ]
        ],
        [
            routine,
            "rt_init_main_tc",
            [[argc, i64], [argv, i64], [nursery_bytes, i64]],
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
                    ['call-void', "rt_pal_futex_table_destroy"],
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
                        'let',
                        [[src, i64, [call, "rt_lib_stop_threads"]]],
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
                            'if',
                            ['!=', frc, 0],
                            [
                                progn,
                                [
                                    'call-void',
                                    "rt_lib_set_init_err",
                                    ['+', ['-', ['val->i64', [data, "rt_d_lib_init_fail"]], 2], 16]
                                ],
                                [ret, -1]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[itc, i64, [call, "rt_lib_alloc_tc_raw", 1]]],
                        [
                            'if',
                            ['==', itc, 0],
                            [
                                progn,
                                ['call-void', "rt_pal_futex_table_destroy"],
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
                            [[irc, i64, [call, "rt_lib_run_init_on_tc", itc]]],
                            [
                                'if',
                                ['!=', irc, 0],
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
                                    [ret, [call, "rt_lib_init_rollback", itc]]
                                ]
                            ]
                        ],
                        ['call-void', "rt_lib_tc_free", itc]
                    ],
                    [
                        'let',
                        [
                            [
                                krc,
                                i64,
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
                            ]
                        ],
                        [
                            'if',
                            ['!=', krc, 0],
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
                                    'if',
                                    ['==', st, 0],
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
                                            'let',
                                            [[rc, i64, [call, "rt_lib_do_init"]]],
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
                                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, rc]
                                            ],
                                            ['call-void', "rt_lib_lock_release"],
                                            [ret, ['if', ['==', rc, 0], 0, -1]]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', st, 2],
                                    [
                                        progn,
                                        [
                                            'if',
                                            [
                                                '==',
                                                [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_init_owner"]], 0],
                                                ['call-ext-raw', "pthread_self", 0]
                                            ],
                                            [
                                                progn,
                                                [
                                                    'call-void',
                                                    "rt_lib_set_init_err",
                                                    ['+', ['-', ['val->i64', [data, "rt_d_lib_init_reent"]], 2], 16]
                                                ],
                                                ['call-void', "rt_lib_lock_release"],
                                                [ret, -1]
                                            ]
                                        ],
                                        ['call-void', "rt_lib_lock_release"],
                                        ['if', ['<', spins, 64], ['spin-hint'], ['call-void', "rt_pal_sched_yield_raw"]],
                                        ['set!', spins, ['+', spins, 1]],
                                        [continue]
                                    ]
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
                            'let*',
                            [
                                [key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]],
                                [tc, i64, ['call-ext-raw', "pthread_getspecific", 0, key]]
                            ],
                            ['if', ['!=', tc, 0], [ret, tc]]
                        ]
                    ],
                    ['if', ['!=', [call, "rt_lib_ensure_init"], 0], [ret, 0]],
                    ['call-void', "rt_lib_lock_acquire"],
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1],
                        [
                            progn,
                            [
                                'call-void',
                                "rt_lib_set_init_err",
                                ['+', ['-', ['val->i64', [data, "rt_d_lib_stopping_msg"]], 2], 16]
                            ],
                            ['call-void', "rt_lib_lock_release"],
                            [ret, 0]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]],
                            [tc0, i64, ['call-ext-raw', "pthread_getspecific", 0, key]]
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
                                'let',
                                [[src, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_setspecific", 0, key, tc]]]]],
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
                        'let*',
                        [
                            [key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]],
                            [tc, i64, ['call-ext-raw', "pthread_getspecific", 0, key]]
                        ],
                        ['if', ['==', tc, 0], [progn, ['call-void', "rt_lib_lock_release"], [ret, 0]]],
                        [
                            'if',
                            [
                                'or',
                                ['!=', [load, i64, ['i64->ptr', ['+', tc, 70040]], 0], 0],
                                ['!=', [load, i64, ['i64->ptr', ['+', tc, 70072]], 0], 0]
                            ],
                            [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]
                        ],
                        [
                            'let',
                            [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_setspecific", 0, key, 0]]]]],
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
                        'let',
                        [
                            [alp, i64, ['sym-addr', "rt_actor_lock"]],
                            [bkts, i64, ['sym-addr', "rt_actor_buckets"]],
                            [b, i64, 0]
                        ],
                        [while, ['!=', [xchg, i64, ['i64->ptr', alp], 0, 1], 0], ['spin-hint']],
                        [
                            while,
                            ['<', b, 1024],
                            [
                                'let',
                                [[cur, i64, ['load-acq', i64, ['i64->ptr', ['+', bkts, [shl, b, 3]]], 0]]],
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
                        'let',
                        [
                            [alp, i64, ['sym-addr', "rt_actor_lock"]],
                            [bkts, i64, ['sym-addr', "rt_actor_buckets"]],
                            [b, i64, 0]
                        ],
                        [while, ['!=', [xchg, i64, ['i64->ptr', alp], 0, 1], 0], ['spin-hint']],
                        [
                            while,
                            ['<', b, 1024],
                            [
                                'let',
                                [[cur, i64, ['load-acq', i64, ['i64->ptr', ['+', bkts, [shl, b, 3]]], 0]]],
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
                        'let',
                        [
                            [alp, i64, ['sym-addr', "rt_actor_lock"]],
                            [bkts, i64, ['sym-addr', "rt_actor_buckets"]],
                            [b, i64, 0]
                        ],
                        [while, ['!=', [xchg, i64, ['i64->ptr', alp], 0, 1], 0], ['spin-hint']],
                        [
                            while,
                            ['<', b, 1024],
                            [
                                'let',
                                [[cur, i64, ['load-acq', i64, ['i64->ptr', ['+', bkts, [shl, b, 3]]], 0]]],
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
                        'let',
                        [[slots, i64, ['sym-addr', "rt_hs_slots"]], [e_bit, i64, [shl, 1, 40]], [i, i64, 0]],
                        [
                            while,
                            ['<', i, 32],
                            [
                                'let*',
                                [[sp, i64, ['+', slots, [shl, i, 3]]], [cur, i64, ['load-acq', i64, ['i64->ptr', sp], 0]]],
                                [
                                    'if',
                                    ['and', ['!=', cur, 0], ['u<', cur, e_bit]],
                                    [
                                        'let-mv',
                                        [[old, i64], [ok, b1]],
                                        [cas, i64, ['i64->ptr', sp], 0, cur, ['or', cur, e_bit]],
                                        [
                                            'if',
                                            ok,
                                            [
                                                progn,
                                                ['sys-void', shutdown, ['-', cur, 1], 2],
                                                ['store-rel', i64, ['i64->ptr', sp], 0, ['or', cur, [shl, 1, 41]]]
                                            ]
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
                        'let',
                        [[slots, i64, ['sym-addr', "rt_hs_slots"]], [e_bit, i64, [shl, 1, 40]], [i, i64, 0]],
                        [
                            while,
                            ['<', i, 32],
                            [
                                'let*',
                                [[sp, i64, ['+', slots, [shl, i, 3]]], [cur, i64, ['load-acq', i64, ['i64->ptr', sp], 0]]],
                                [
                                    'if',
                                    ['and', ['!=', cur, 0], ['u<', cur, e_bit]],
                                    [
                                        'let-mv',
                                        [[old, i64], [ok, b1]],
                                        [cas, i64, ['i64->ptr', sp], 0, cur, ['or', cur, e_bit]],
                                        [
                                            'if',
                                            ok,
                                            [
                                                progn,
                                                ['sys-void', shutdown, ['-', cur, 1], 2],
                                                ['store-rel', i64, ['i64->ptr', sp], 0, ['or', cur, [shl, 1, 41]]]
                                            ]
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
                        'let',
                        [[slots, i64, ['sym-addr', "rt_hs_slots"]], [e_bit, i64, [shl, 1, 40]], [i, i64, 0]],
                        [
                            while,
                            ['<', i, 32],
                            [
                                'let*',
                                [[sp, i64, ['+', slots, [shl, i, 3]]], [cur, i64, ['load-acq', i64, ['i64->ptr', sp], 0]]],
                                [
                                    'if',
                                    ['and', ['!=', cur, 0], ['u<', cur, e_bit]],
                                    [
                                        'let-mv',
                                        [[old, i64], [ok, b1]],
                                        [cas, i64, ['i64->ptr', sp], 0, cur, ['or', cur, e_bit]],
                                        [
                                            'if',
                                            ok,
                                            [
                                                progn,
                                                ['sys-void', shutdown, ['-', cur, 1], 2],
                                                ['store-rel', i64, ['i64->ptr', sp], 0, ['or', cur, [shl, 1, 41]]]
                                            ]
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
                            'let',
                            [[cur, i64, [load, i64, hd, 0]]],
                            [store, i64, hd, 0, 0],
                            ['store-rel', i64, lk, 0, 0],
                            [
                                while,
                                ['!=', cur, 0],
                                [
                                    'let',
                                    [
                                        [nxt, i64, [load, i64, ['i64->ptr', cur], 32]],
                                        [sb, i64, [load, i64, ['i64->ptr', cur], 0]],
                                        [ssz, i64, [load, i64, ['i64->ptr', cur], 8]],
                                        [tc, i64, [load, i64, ['i64->ptr', cur], 16]],
                                        [h, i64, [load, i64, ['i64->ptr', cur], 24]]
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
                            'let',
                            [[cur, i64, [load, i64, hd, 0]]],
                            [store, i64, hd, 0, 0],
                            ['store-rel', i64, lk, 0, 0],
                            [
                                while,
                                ['!=', cur, 0],
                                [
                                    'let',
                                    [
                                        [nxt, i64, [load, i64, ['i64->ptr', cur], 32]],
                                        [sb, i64, [load, i64, ['i64->ptr', cur], 0]],
                                        [ssz, i64, [load, i64, ['i64->ptr', cur], 8]],
                                        [tc, i64, [load, i64, ['i64->ptr', cur], 16]],
                                        [h, i64, [load, i64, ['i64->ptr', cur], 24]]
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
                            'let',
                            [[cur, i64, [load, i64, hd, 0]]],
                            [store, i64, hd, 0, 0],
                            ['store-rel', i64, lk, 0, 0],
                            [
                                while,
                                ['!=', cur, 0],
                                [
                                    'let',
                                    [
                                        [nxt, i64, [load, i64, ['i64->ptr', cur], 32]],
                                        [sb, i64, [load, i64, ['i64->ptr', cur], 0]],
                                        [ssz, i64, [load, i64, ['i64->ptr', cur], 8]],
                                        [tc, i64, [load, i64, ['i64->ptr', cur], 16]],
                                        [h, i64, [load, i64, ['i64->ptr', cur], 24]]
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
                'let',
                [
                    [hd, i64, ['sym-addr', "rt_msg_slab_head"]],
                    [nsz, i64, ['if', ['==', ['arch-id'], 1], 16384, 4096]],
                    [cur, i64, 0]
                ],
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
                'let',
                [[cls, i64, 0]],
                [
                    while,
                    ['<', cls, 5],
                    [
                        'let*',
                        [
                            [hd, i64, ['+', ['sym-addr', "rt_xf_blk_head"], [shl, cls, 3]]],
                            [bytes, i64, [shl, 65536, [shl, cls, 1]]],
                            [cur, i64, [load, i64, ['i64->ptr', hd], 0]]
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
                    ['set!', cls, ['+', cls, 1]]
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
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0], 0],
                        [
                            'let',
                            [
                                [nw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0]],
                                [tab, i64, ['sym-addr', "rt_lib_pool_thr"]],
                                [i, i64, 0]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 1],
                            [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_wake_seq"]], 0, 1],
                            ['sys-void', futex, ['sym-addr', "rt_pool_wake_seq"], 129, 2147483647, 0, 0, 0],
                            ['if', ['>', nw, 8], ['set!', nw, 8]],
                            [
                                while,
                                ['<', i, nw],
                                [
                                    'let*',
                                    [
                                        [ep, i64, ['+', tab, [shl, i, 4]]],
                                        [h, i64, [load, i64, ['i64->ptr', ep], 0]],
                                        [tc, i64, [load, i64, ['i64->ptr', ep], 8]]
                                    ],
                                    [
                                        'if',
                                        ['!=', h, 0],
                                        [
                                            progn,
                                            ['call-void', "rt_pal_thread_join", h],
                                            ['call-void', "rt_lib_tc_free", tc],
                                            ['call-void', "rt_pal_munmap_raw", ['-', tc, 2097152], 2097152]
                                        ]
                                    ],
                                    [store, i64, ['i64->ptr', ep], 0, 0],
                                    [store, i64, ['i64->ptr', ep], 8, 0]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 0]
                        ]
                    ],
                    [
                        'let',
                        [[sc, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0]]],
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
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0], 0],
                        [
                            'let',
                            [
                                [nw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0]],
                                [tab, i64, ['sym-addr', "rt_lib_pool_thr"]],
                                [i, i64, 0]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 1],
                            [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_wake_seq"]], 0, 1],
                            ['call-void', "rt_pal_futex_wake", ['sym-addr', "rt_pool_wake_seq"], 2147483647],
                            ['if', ['>', nw, 8], ['set!', nw, 8]],
                            [
                                while,
                                ['<', i, nw],
                                [
                                    'let*',
                                    [
                                        [ep, i64, ['+', tab, [shl, i, 4]]],
                                        [h, i64, [load, i64, ['i64->ptr', ep], 0]],
                                        [tc, i64, [load, i64, ['i64->ptr', ep], 8]]
                                    ],
                                    [
                                        'if',
                                        ['!=', h, 0],
                                        [
                                            progn,
                                            ['call-void', "rt_pal_thread_join", h],
                                            ['call-void', "rt_lib_tc_free", tc],
                                            ['call-void', "rt_pal_munmap_raw", ['-', tc, 2097152], 2097152]
                                        ]
                                    ],
                                    [store, i64, ['i64->ptr', ep], 0, 0],
                                    [store, i64, ['i64->ptr', ep], 8, 0]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 0]
                        ]
                    ],
                    [
                        'let',
                        [[sc, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0]]],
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
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0], 0],
                        [
                            'let',
                            [
                                [nw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0]],
                                [tab, i64, ['sym-addr', "rt_lib_pool_thr"]],
                                [i, i64, 0]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 1],
                            [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_wake_seq"]], 0, 1],
                            ['sys-void', futex, ['sym-addr', "rt_pool_wake_seq"], 129, 2147483647, 0, 0, 0],
                            ['if', ['>', nw, 8], ['set!', nw, 8]],
                            [
                                while,
                                ['<', i, nw],
                                [
                                    'let*',
                                    [
                                        [ep, i64, ['+', tab, [shl, i, 4]]],
                                        [h, i64, [load, i64, ['i64->ptr', ep], 0]],
                                        [tc, i64, [load, i64, ['i64->ptr', ep], 8]]
                                    ],
                                    [
                                        'if',
                                        ['!=', h, 0],
                                        [
                                            progn,
                                            ['call-void', "rt_pal_thread_join", h],
                                            ['call-void', "rt_lib_tc_free", tc],
                                            ['call-void', "rt_pal_munmap_raw", ['-', tc, 2097152], 2097152]
                                        ]
                                    ],
                                    [store, i64, ['i64->ptr', ep], 0, 0],
                                    [store, i64, ['i64->ptr', ep], 8, 0]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 0]
                        ]
                    ],
                    [
                        'let',
                        [[sc, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0]]],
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
                        'let',
                        [[lfd, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]]],
                        ['if', ['>=', lfd, 0], ['sys-void', shutdown, lfd, 2]]
                    ],
                    ['call-void', "rt_lib_evict_handshakes"],
                    [
                        'let',
                        [[waited, i64, 0], [ts, i64, ['ptr->i64', [alloca, 16]]]],
                        [store, i64, ['i64->ptr', ts], 0, 0],
                        [store, i64, ['i64->ptr', ts], 8, 1000000],
                        [
                            while,
                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0], 0],
                            [
                                'if',
                                ['>=', waited, 5000],
                                [progn, ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 0], [ret, -1]]
                            ],
                            [
                                'if',
                                ['==', ['and', waited, 63], 0],
                                [progn, ['call-void', "rt_lib_wake_actors"], ['call-void', "rt_lib_evict_handshakes"]]
                            ],
                            ['sys-void', nanosleep, ts, 0],
                            ['set!', waited, ['+', waited, 1]]
                        ]
                    ],
                    ['call-void', "rt_lib_reap_all"],
                    [
                        'let',
                        [[lfd2, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]]],
                        [
                            'if',
                            ['>=', lfd2, 0],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0, -1],
                                ['sys-void', close, lfd2]
                            ]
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
                        'let',
                        [[lfd, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]]],
                        ['if', ['>=', lfd, 0], ['sys-void', shutdown, lfd, 2]]
                    ],
                    ['call-void', "rt_lib_evict_handshakes"],
                    [
                        'let',
                        [[waited, i64, 0], [ts, i64, ['ptr->i64', [alloca, 16]]]],
                        [store, i64, ['i64->ptr', ts], 0, 0],
                        [store, i64, ['i64->ptr', ts], 8, 1000000],
                        [
                            while,
                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0], 0],
                            [
                                'if',
                                ['>=', waited, 5000],
                                [progn, ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 0], [ret, -1]]
                            ],
                            [
                                'if',
                                ['==', ['and', waited, 63], 0],
                                [progn, ['call-void', "rt_lib_wake_actors"], ['call-void', "rt_lib_evict_handshakes"]]
                            ],
                            ['sys-void', nanosleep, ts, 0],
                            ['set!', waited, ['+', waited, 1]]
                        ]
                    ],
                    ['call-void', "rt_lib_reap_all"],
                    [
                        'let',
                        [[lfd2, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]]],
                        [
                            'if',
                            ['>=', lfd2, 0],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0, -1],
                                ['sys-void', close, lfd2]
                            ]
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
                        'let',
                        [[lfd, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]]],
                        ['if', ['>=', lfd, 0], ['sys-void', shutdown, lfd, 2]]
                    ],
                    ['call-void', "rt_lib_evict_handshakes"],
                    [
                        'let',
                        [[waited, i64, 0], [ts, i64, ['ptr->i64', [alloca, 16]]]],
                        [store, i64, ['i64->ptr', ts], 0, 0],
                        [store, i64, ['i64->ptr', ts], 8, 1000000],
                        [
                            while,
                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0], 0],
                            [
                                'if',
                                ['>=', waited, 5000],
                                [progn, ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 0], [ret, -1]]
                            ],
                            [
                                'if',
                                ['==', ['and', waited, 63], 0],
                                [progn, ['call-void', "rt_lib_wake_actors"], ['call-void', "rt_lib_evict_handshakes"]]
                            ],
                            ['sys-void', nanosleep, ts, 0],
                            ['set!', waited, ['+', waited, 1]]
                        ]
                    ],
                    ['call-void', "rt_lib_reap_all"],
                    [
                        'let',
                        [[lfd2, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]]],
                        [
                            'if',
                            ['>=', lfd2, 0],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0, -1],
                                ['sys-void', close, lfd2]
                            ]
                        ]
                    ],
                    ['call-void', "rt_lib_stop_pool"],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 0],
                    [ret, 0]
                ],
                [portable, [ret, 0]]
            ]
        ]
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
                            'if',
                            ['==', st, -1],
                            [
                                progn,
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
                            ]
                        ],
                        [
                            'if',
                            ['==', st, -3],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, 4],
                                ['call-void', "rt_lib_lock_release"],
                                [
                                    'let',
                                    [[frc, i64, [call, "rt_lib_stop_threads"]]],
                                    ['call-void', "rt_lib_lock_acquire"],
                                    [
                                        'if',
                                        ['!=', frc, 0],
                                        [
                                            progn,
                                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -3],
                                            ['call-void', "rt_lib_lock_release"],
                                            [ret, -1]
                                        ]
                                    ],
                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -2],
                                    ['call-void', "rt_lib_release_globals"],
                                    ['call-void', "rt_lib_lock_release"],
                                    [ret, 0]
                                ]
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
                        'let',
                        [[src, i64, [call, "rt_lib_stop_threads"]]],
                        ['call-void', "rt_lib_lock_acquire"],
                        [
                            'if',
                            ['or', ['!=', src, 0], ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_count"]], 0], 0]],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, 1],
                                ['call-void', "rt_lib_lock_release"],
                                [ret, -1]
                            ]
                        ]
                    ],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -2],
                    [
                        'let',
                        [[key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]]],
                        ['call-ext-raw-void', "pthread_key_delete", 0, key]
                    ],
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
                        'let',
                        [[st, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0]], [res, i64, 0]],
                        [
                            'if',
                            ['==', st, 0],
                            ['set!', res, 0],
                            [
                                'if',
                                ['!=', st, 1],
                                [
                                    'let',
                                    [[eb, i64, ['sym-addr', "rt_lib_init_errbuf"]]],
                                    ['if', ['!=', [zext, i64, [load, i8, ['i64->ptr', eb], 0]], 0], ['set!', res, eb]]
                                ],
                                [
                                    'let*',
                                    [
                                        [key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]],
                                        [tc, i64, ['call-ext-raw', "pthread_getspecific", 0, key]]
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

%% Return linearizable --lib lifecycle routines (rt_lib_lifecycle_lock, init, attach, detach, shutdown, last_error).
xa_air_rt_pal_lib_routines() ->
    _Th1 = xa_air_rt_pal_lib_shutdown_and_error(),
    _Th2 = xa_append_fast(xa_air_rt_pal_lib_stop_threads(), _Th1),
    _Th3 = xa_append_fast(xa_air_rt_pal_lib_stop_pool(), _Th2),
    _Th4 = xa_append_fast(xa_air_rt_pal_lib_reap_and_free(), _Th3),
    _Th5 = xa_append_fast(xa_air_rt_pal_lib_wake_and_evict(), _Th4),
    _Th6 = xa_append_fast(xa_air_rt_pal_lib_detach_and_stop_check(), _Th5),
    _Th7 = xa_append_fast(xa_air_rt_pal_lib_init_and_attach(), _Th6),
    _Th8 = xa_append_fast(xa_air_rt_pal_lib_init_and_rollback(), _Th7),
    _Th9 = xa_append_fast(xa_air_rt_pal_lib_thread_contexts(), _Th8),
    _Th10 = xa_append_fast(xa_air_rt_pal_lib_messages_and_actors(), _Th9),
    xa_append_fast(xa_air_rt_pal_lib_lifecycle_state(), _Th10).


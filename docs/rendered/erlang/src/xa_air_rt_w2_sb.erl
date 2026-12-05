% [Alien pure view (erlang) | 11 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w2s_rev_prepend/2, xa_air_rt_w2s_concat_rev/2, xa_air_rt_w2s_data/0, xa_air_rt_w2s_guard_routines/0, xa_air_rt_w2s_jit_helpers/0, xa_air_rt_w2s_jev_routines/0, xa_air_rt_w2s_sb_routines/0, xa_air_rt_w2s_iso_codec_routines/0, xa_air_rt_w2s_iso_routines/0, xa_air_rt_w2s_pool_routines/0, xa_air_rt_w2s_routines/0]).

%% Stage-0 tail-recursive reverse-prepend helper for assembling Wave 2 Sandbox routine lists.
xa_air_rt_w2s_rev_prepend(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_air_rt_w2s_rev_prepend(al_cdr(Xs), al_cons(al_car(Xs), Acc))
    end.

%% Tail-recursively flattens reversed routine-group lists while preserving routine order.
xa_air_rt_w2s_concat_rev(RevLists, Acc) ->
    case (RevLists =:= nil orelse RevLists =:= []) of
        true -> Acc;
        false ->
            xa_air_rt_w2s_concat_rev(
                al_cdr(RevLists),
                xa_air_rt_w2s_rev_prepend(lists:reverse(al_car(RevLists)), Acc)
            )
    end.

%% Public export returning Wave 2 Sandbox static (data ...) forms: fuel/mem/stack/capability traps,
%% isolated-sandbox diagnostics, worker exec flags, and ok/err result tags.
xa_air_rt_w2s_data() ->
    [
        [data, "rt_d_w2s_ok", "string", "ok"],
        [data, "rt_d_w2s_err", "string", "err"],
        [data, "rt_d_w2s_jit_comp", "string", "xa-jit-compile"],
        [data, "rt_d_w2s_jit_dem", "string", "xa-jit-compile-demand"],
        [data, "rt_d_w2s_jit_sb", "string", "xa-jit-compile-sandbox"],
        [data, "rt_d_w2s_msg_sb_fuel", "string", "Sandbox fuel limit exceeded"],
        [data, "rt_d_w2s_msg_sb_mem", "string", "Sandbox memory limit exceeded"],
        [data, "rt_d_w2s_msg_sb_stack", "string", "Sandbox stack limit exceeded"],
        [data, "rt_d_w2s_msg_sb_cap", "string", "Capability violation"],
        [data, "rt_d_w2s_msg_sb_lim", "string", "Sandbox invalid limits"],
        [data, "rt_d_w2s_msg_sb_arity", "string", "xa-jit-sandbox expects 6 arguments"],
        [data, "rt_d_w2s_msg_sb_err", "string", "Sandbox runtime error"],
        [data, "rt_d_w2s_msg_sb_jitcall", "string", "xa-jit-call is not allowed inside a sandbox"],
        [
            data,
            "rt_d_w2s_msg_sb_nested",
            "string",
            "xa-jit-sandbox cannot be nested inside a sandbox or xa-try"
        ],
        [data, "rt_d_w2s_msg_sb_try", "string", "xa-try is not available inside a sandbox"],
        [data, "rt_d_w2s_msg_jit_oom", "string", "JIT compilation or mmap failed"],
        [data, "rt_d_w2s_msg_notfound", "string", "Function not found"],
        [
            data,
            "rt_d_w2s_msg_nojit",
            "string",
            "JIT compiler is not available in this binary (JIT needs the embedded compiler)"
        ],
        [data, "rt_d_w2s_msg_clo_jit", "string", "JIT function cannot return closure"],
        [data, "rt_d_w2s_msg_depth", "string", "Maximum recursion depth exceeded\n"],
        [data, "rt_d_w2s_iso_self_exe", "string", "/proc/self/exe"],
        [data, "rt_d_w2s_iso_worker_flag", "string", "--sandbox-worker"],
        [data, "rt_d_w2s_iso_notc_flag", "string", "--no-typecheck"],
        [data, "rt_d_w2s_iso_strict_flag", "string", "--strict-types"],
        [data, "rt_d_w2s_iso_dashdash", "string", "--"],
        [data, "rt_d_w2s_iso_f_call", "string", "--call"],
        [data, "rt_d_w2s_iso_f_args", "string", "--args"],
        [data, "rt_d_w2s_iso_f_arg", "string", "--arg"],
        [data, "rt_d_w2s_iso_f_intarg", "string", "--int-arg"],
        [data, "rt_d_w2s_iso_f_farg", "string", "--file-arg"],
        [data, "rt_d_w2s_iso_f_farg2", "string", "--file-arg2"],
        [data, "rt_d_w2s_iso_f_larg", "string", "--aln-file-arg"],
        [data, "rt_d_w2s_iso_f_lman", "string", "--aln-manifest"],
        [data, "rt_d_w2s_iso_f_out", "string", "--out"],
        [data, "rt_d_w2s_iso_f_oelf", "string", "--out-elf"],
        [data, "rt_d_w2s_iso_f_ohex", "string", "--out-elf-hex"],
        [data, "rt_d_w2s_iso_f_jit", "string", "--jit-aln"],
        [data, "rt_d_w2s_iso_f_gcsz", "string", "--gc-size"],
        [data, "rt_d_w2s_iso_f_gcth", "string", "--gc-thresh"],
        [data, "rt_d_w2s_iso_f_bench", "string", "--bench"],
        [data, "rt_d_w2s_iso_f_rinit", "string", "--repl-init"],
        [data, "rt_d_w2s_iso_f_rstep", "string", "--repl-step"],
        [data, "rt_d_w2s_iso_f_rrep", "string", "--repl-reply"],
        [data, "rt_d_w2s_iso_f_tsep", "string", "--turn-sep"],
        [data, "rt_d_w2s_iso_f_sfile", "string", "--script-file"],
        [data, "rt_d_w2s_iso_f_s", "string", "-s"],
        [data, "rt_d_w2s_iso_none", "string", "none"],
        [data, "rt_d_w2s_iso_arity", "string", "xa-jit-sandbox-isolated expects 6 or 7 arguments"],
        [data, "rt_d_w2s_iso_fn", "string", "Isolated sandbox invalid fn-name"],
        [data, "rt_d_w2s_iso_args", "string", "Isolated sandbox invalid args"],
        [data, "rt_d_w2s_iso_caps", "string", "Isolated sandbox requires caps=none"],
        [data, "rt_d_w2s_iso_limits", "string", "Isolated sandbox invalid limits"],
        [data, "rt_d_w2s_iso_enc", "string", "Isolated sandbox request encode failed"],
        [data, "rt_d_w2s_iso_pipe", "string", "Isolated sandbox pipe failed"],
        [data, "rt_d_w2s_iso_fork", "string", "Isolated sandbox fork failed"],
        [data, "rt_d_w2s_iso_timeout", "string", "Isolated sandbox timeout"],
        [data, "rt_d_w2s_iso_seccomp", "string", "Isolated sandbox seccomp violation"],
        [data, "rt_d_w2s_iso_xcpu", "string", "Isolated sandbox CPU limit exceeded"],
        [data, "rt_d_w2s_iso_segv", "string", "Isolated sandbox memory/stack fault"],
        [data, "rt_d_w2s_iso_term", "string", "Isolated sandbox terminated"],
        [data, "rt_d_w2s_iso_inv_rep", "string", "Isolated sandbox invalid reply"],
        [data, "rt_d_w2s_iso_mal_rep", "string", "Isolated sandbox malformed reply"],
        [data, "rt_d_w2s_iso_rep_big", "string", "Isolated sandbox reply too large"],
        [data, "rt_d_w2s_iso_forms", "string", "Isolated sandbox invalid forms"],
        [
            data,
            "rt_d_w2s_jit_cache",
            "bytes",
            [
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0
            ]
        ]
    ].

%% Returns Wave 2 Sandbox abort/unwind guards (lock cleanup, rt_fatal_str, rt_b_error),
%% fuel/stack/memory-budget traps, capability checks, and sandbox-aware rt_alloc_slow.
xa_air_rt_w2s_guard_routines() ->
    [
        [
            routine,
            "rt_sb_unlock_locks",
            [[msg, val]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [locks, i64, [load, i64, ['i64->ptr', ['+', tc, 432]], 0]]],
                [
                    'if',
                    ['!=', locks, 0],
                    [
                        progn,
                        [
                            'if',
                            ['!=', ['and', locks, 1], 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_perm_lock"]], 0, 0]
                        ],
                        [
                            'if',
                            ['!=', ['and', locks, 2], 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_sym_lock"]], 0, 0]
                        ],
                        [
                            'if',
                            ['!=', ['and', locks, 4], 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_lock"]], 0, 0]
                        ],
                        [
                            'if',
                            ['!=', ['and', locks, 8], 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_lock"]], 0, 0]
                        ],
                        [
                            'if',
                            ['!=', ['and', locks, 16], 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_ux_fd_lock"]], 0, 0]
                        ],
                        [
                            'if',
                            ['!=', ['and', locks, 32], 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_lock"]], 0, 0]
                        ],
                        [
                            'if',
                            ['!=', ['and', locks, 64], 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_peer_lock"]], 0, 0]
                        ]
                    ]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 432]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 440]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 448]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 456]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 464]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 472]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 496]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 504]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 63400]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 65528]], 0, 0],
                [
                    'let',
                    [
                        [jht, i64, [load, i64, ['i64->ptr', ['+', tc, 69728]], 0]],
                        [jhsz, i64, [load, i64, ['i64->ptr', ['+', tc, 69736]], 0]]
                    ],
                    [store, i64, ['i64->ptr', ['+', tc, 69728]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', tc, 69736]], 0, 0],
                    [store, val, ['i64->ptr', ['+', tc, 69744]], 0, [nil]],
                    ['if', ['!=', jht, 0], ['sys-void', munmap, jht, jhsz]]
                ],
                ['tc-store', 'is-major', 0],
                ['tc-store', 'mv-count', 0],
                [
                    'let',
                    [[mv, ptr, ['i64->ptr', ['+', tc, 232]]]],
                    [store, val, mv, 0, [nil]],
                    [store, val, mv, 8, [nil]],
                    [store, val, mv, 16, [nil]],
                    [store, val, mv, 24, [nil]]
                ],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 3],
                    [
                        'let',
                        [[stop_node, i64, [load, i64, ['i64->ptr', ['+', tc, 63408]], 0]]],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let',
                                [[node, i64, [load, i64, ['i64->ptr', ['+', tc, 400]], 0]]],
                                ['if', ['or', ['==', node, 0], ['==', node, stop_node]], [break]],
                                ['if', ['!=', [load, i64, ['i64->ptr', ['+', node, 33554352]], 0], 1], [break]],
                                [store, i64, ['i64->ptr', ['+', tc, 280]], 0, [load, i64, ['i64->ptr', ['+', node, 33554360]], 0]],
                                [store, i64, ['i64->ptr', ['+', tc, 288]], 0, [load, i64, ['i64->ptr', ['+', node, 33554368]], 0]],
                                [store, i64, ['i64->ptr', ['+', tc, 296]], 0, [load, i64, ['i64->ptr', ['+', node, 33554376]], 0]],
                                [store, i64, ['i64->ptr', ['+', tc, 304]], 0, [load, i64, ['i64->ptr', ['+', node, 33554384]], 0]],
                                [store, i64, ['i64->ptr', ['+', tc, 480]], 0, [load, i64, ['i64->ptr', ['+', node, 33554392]], 0]],
                                [store, i64, ['i64->ptr', ['+', tc, 488]], 0, [load, i64, ['i64->ptr', ['+', node, 33554400]], 0]],
                                [
                                    'let',
                                    [[nxt, i64, [load, i64, ['i64->ptr', ['+', node, 33554424]], 0]]],
                                    [store, i64, ['i64->ptr', ['+', tc, 400]], 0, nxt],
                                    ['sys-void', munmap, node, 33554432]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [
                        [maddr, i64, [load, i64, ['i64->ptr', ['+', tc, 88]], 0]],
                        [msz, i64, [load, i64, ['i64->ptr', ['+', tc, 312]], 0]]
                    ],
                    [
                        'if',
                        ['!=', maddr, 0],
                        [
                            progn,
                            [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                            [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                            ['sys-void', munmap, maddr, msz]
                        ]
                    ]
                ],
                [
                    'let',
                    [
                        [ebuf, i64, [load, i64, ['i64->ptr', ['+', tc, 65504]], 0]],
                        [esz, i64, [load, i64, ['i64->ptr', ['+', tc, 65512]], 0]]
                    ],
                    [store, i64, ['i64->ptr', ['+', tc, 65504]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', tc, 65512]], 0, 0],
                    ['if', ['!=', ebuf, 0], ['sys-void', munmap, ebuf, esz]]
                ],
                [
                    'let',
                    [[fdp1, i64, [load, i64, ['i64->ptr', ['+', tc, 65520]], 0]]],
                    [
                        'if',
                        ['!=', fdp1, 0],
                        [progn, [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0], ['sys-void', close, ['-', fdp1, 1]]]
                    ]
                ],
                [
                    'let',
                    [
                        [pjob, i64, [load, i64, ['i64->ptr', ['+', tc, 69656]], 0]],
                        [pmbytes, i64, [load, i64, ['i64->ptr', ['+', tc, 69664]], 0]],
                        [pout, i64, [load, i64, ['i64->ptr', ['+', tc, 69672]], 0]],
                        [pcnt, i64, [load, i64, ['i64->ptr', ['+', tc, 69680]], 0]],
                        [pidx, i64, [load, i64, ['i64->ptr', ['+', tc, 69688]], 0]]
                    ],
                    [store, i64, ['i64->ptr', ['+', tc, 69656]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', tc, 69664]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', tc, 69672]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', tc, 69680]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', tc, 69688]], 0, 0],
                    [
                        'if',
                        ['!=', pout, 0],
                        [
                            'let',
                            [[i, i64, pidx]],
                            [
                                while,
                                ['<', i, pcnt],
                                [
                                    'let',
                                    [[e, i64, [loadx, i64, ['i64->ptr', pout], i, 8, 0]]],
                                    [
                                        'if',
                                        ['or', ['==', ['and', e, 7], 1], ['==', ['and', e, 7], 3]],
                                        ['call-void', "rt_w2p_msg_free", ['and', e, -8]]
                                    ]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ]
                    ],
                    ['if', ['and', ['!=', pjob, 0], ['!=', pmbytes, 0]], ['sys-void', munmap, pjob, pmbytes]]
                ],
                [
                    'let',
                    [[fblk, i64, [load, i64, ['i64->ptr', ['+', tc, 69696]], 0]]],
                    [store, i64, ['i64->ptr', ['+', tc, 69696]], 0, 0],
                    [
                        while,
                        ['!=', fblk, 0],
                        [
                            'let',
                            [
                                [nxt_fblk, i64, [load, i64, ['i64->ptr', fblk], 72]],
                                [fenv, i64, [load, i64, ['i64->ptr', fblk], 32]]
                            ],
                            [store, i64, ['i64->ptr', fblk], 72, 0],
                            [
                                'if',
                                ['!=', fenv, 0],
                                [progn, [store, i64, ['i64->ptr', fblk], 32, 0], ['call-void', "rt_w2p_msg_free", fenv]]
                            ],
                            [
                                'let-mv',
                                [[fenc, i64], [fok, i64]],
                                [call, "rt_w2p_pool_try_enc", msg, 1],
                                ['store-rel', i64, ['i64->ptr', fblk], 40, fenc]
                            ],
                            ['store-rel', i64, ['i64->ptr', fblk], 0, 3],
                            ['sys-void', futex, fblk, 129, 2147483647, 0, 0, 0],
                            ['call-void', "rt_w2p_fut_release_blk", fblk],
                            ['set!', fblk, nxt_fblk]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_unwind_try_jit",
            [[msg_in, val]],
            '->',
            [val],
            [attrs, noguard],
            ['call-void', "rt_w2s_jev_memo_end"],
            [
                'let',
                [
                    [tc, i64, ['tc-load', base]],
                    [
                        stop_node,
                        i64,
                        [
                            'if',
                            ['==', ['tc-load', sandbox], 3],
                            [load, i64, ['i64->ptr', ['+', ['tc-load', base], 63408]], 0],
                            0
                        ]
                    ],
                    [msg, val, msg_in]
                ],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[node, i64, [load, i64, ['i64->ptr', ['+', tc, 400]], 0]]],
                        ['if', ['or', ['==', node, 0], ['==', node, stop_node]], [break]],
                        ['if', ['!=', [load, i64, ['i64->ptr', ['+', node, 33554352]], 0], 1], [break]],
                        [store, i64, ['i64->ptr', ['+', tc, 280]], 0, [load, i64, ['i64->ptr', ['+', node, 33554360]], 0]],
                        [store, i64, ['i64->ptr', ['+', tc, 288]], 0, [load, i64, ['i64->ptr', ['+', node, 33554368]], 0]],
                        [store, i64, ['i64->ptr', ['+', tc, 296]], 0, [load, i64, ['i64->ptr', ['+', node, 33554376]], 0]],
                        [store, i64, ['i64->ptr', ['+', tc, 304]], 0, [load, i64, ['i64->ptr', ['+', node, 33554384]], 0]],
                        [store, i64, ['i64->ptr', ['+', tc, 480]], 0, [load, i64, ['i64->ptr', ['+', node, 33554392]], 0]],
                        [store, i64, ['i64->ptr', ['+', tc, 488]], 0, [load, i64, ['i64->ptr', ['+', node, 33554400]], 0]],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', ['+', node, 33554424]], 0]]],
                            [store, i64, ['i64->ptr', ['+', tc, 400]], 0, nxt]
                        ],
                        [
                            'let',
                            [
                                [maddr, i64, [load, i64, ['i64->ptr', ['+', tc, 88]], 0]],
                                [msz, i64, [load, i64, ['i64->ptr', ['+', tc, 312]], 0]]
                            ],
                            [
                                'if',
                                ['!=', maddr, 0],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                    [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                    ['sys-void', munmap, maddr, msz]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [
                                [ebuf, i64, [load, i64, ['i64->ptr', ['+', tc, 65504]], 0]],
                                [esz, i64, [load, i64, ['i64->ptr', ['+', tc, 65512]], 0]]
                            ],
                            [
                                'if',
                                ['!=', ebuf, 0],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ['+', tc, 65504]], 0, 0],
                                    [store, i64, ['i64->ptr', ['+', tc, 65512]], 0, 0],
                                    ['sys-void', munmap, ebuf, esz]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[fdp1, i64, [load, i64, ['i64->ptr', ['+', tc, 65520]], 0]]],
                            [
                                'if',
                                ['!=', fdp1, 0],
                                [progn, [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0], ['sys-void', close, ['-', fdp1, 1]]]
                            ]
                        ],
                        [store, i64, ['i64->ptr', ['+', tc, 88]], 0, node],
                        [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 33554432],
                        [store, i64, ['i64->ptr', ['+', tc, 448]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 472]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 65528]], 0, 0],
                        [
                            'let',
                            [[stash0, val, ['tc-load', 'root-stash']]],
                            ['tc-store', 'root-stash', [nil]],
                            ['if', ['==', ['and', ['val->i64', msg], 7], 4], ['set!', msg, [data, "rt_d_w2s_msg_clo_jit"]]],
                            ['set!', msg, [call, "rt_jit_evacuate_val", msg, node, ['+', node, 33554432]]],
                            [
                                'let',
                                [[sw, i64, ['val->i64', stash0]]],
                                [
                                    'if',
                                    ['!=', sw, 7],
                                    [
                                        'if',
                                        ['==', ['and', sw, 7], 0],
                                        ['tc-store', 'root-stash', stash0],
                                        [
                                            'if',
                                            ['!=', ['and', sw, 7], 4],
                                            ['tc-store', 'root-stash', [call, "rt_jit_evacuate_val", stash0, node, ['+', node, 33554432]]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                        ['sys-void', munmap, node, 33554432]
                    ]
                ],
                [ret, msg]
            ]
        ],
        [
            routine,
            "rt_fatal_str",
            [[msg, val]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            [
                'let',
                [[sb, i64, ['tc-load', sandbox]]],
                [
                    'if',
                    ['!=', sb, 0],
                    [
                        'let',
                        [[tc, ptr, ['i64->ptr', ['tc-load', base]]]],
                        ['tc-store', 'stack-limit', 0],
                        [
                            'if',
                            ['==', sb, 2],
                            [
                                progn,
                                [store, i64, tc, 416, ['hp-get']],
                                ['let', [[orig_hl, i64, [load, i64, tc, 368]]], ['if', ['!=', orig_hl, 0], ['hl-set', orig_hl]]]
                            ]
                        ],
                        [
                            'if',
                            ['==', sb, 3],
                            [
                                'let',
                                [[node, i64, ['val->i64', ['tc-load', 'jit-chain']]]],
                                [
                                    'if',
                                    ['and', ['!=', node, 0], ['!=', node, [load, i64, tc, 63408]]],
                                    ['set!', msg, [call, "rt_w2s_unwind_try_jit", msg]]
                                ]
                            ]
                        ],
                        ['call-void', "rt_sb_unlock_locks", msg],
                        ['call-void', "rt_sb_longjmp", msg],
                        [ret]
                    ]
                ]
            ],
            [
                'let',
                [[act_catch, i64, [load, i64, ['i64->ptr', ['tc-load', base]], 63392]]],
                ['call-void', "rt_w2s_jev_memo_end"],
                [
                    'if',
                    ['!=', act_catch, 0],
                    [
                        'let',
                        [[av, ptr, [alloca, 8]]],
                        [store, val, av, 0, msg],
                        [
                            'let',
                            [['_ign', val, ['call-rt', "rt_jit_invoke_tramp", act_catch, 1, ['ptr->i64', av], 0, 0, 0, 0]]],
                            ['sys-void', exit_group, 1],
                            [ret]
                        ]
                    ]
                ]
            ],
            ['call-void', "rt_write_cstr", 2, [data, "rt_d_err_pfx"]],
            ['call-void', "rt_write_cstr", 2, msg],
            ['call-void', "rt_fatal_nl", msg],
            ['call-void', "rt_print_backtrace"],
            ['sys-void', exit_group, 1],
            [ret]
        ],
        [
            routine,
            "rt_b_error",
            [[argc, i64], [argv, ptr]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            [
                'let',
                [[sb, i64, ['tc-load', sandbox]]],
                ['if', ['==', sb, 0], [tailcall, "rt_w2s_error_uncaught", argc, argv]],
                ['if', ['<=', argc, 0], [tailcall, "rt_fatal_str", [data, "rt_d_msg_error"]]],
                ['if', ['>', argc, 1], [tailcall, "rt_w2s_error_join_fatal", argc, argv]],
                [
                    'let*',
                    [[msg, val, [load, val, argv, 0]], [tg, i64, ['and', ['val->i64', msg], 7]]],
                    ['if', ['==', tg, 2], [tailcall, "rt_fatal_str", msg]],
                    [
                        'if',
                        ['and', ['==', sb, 2], ['!=', tg, 0], ['!=', tg, 3], ['!=', tg, 7]],
                        [tailcall, "rt_fatal_str", [data, "rt_d_w2s_msg_sb_err"]]
                    ],
                    [tailcall, "rt_w2s_error_format", msg]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_error_format",
            [[msg, val]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            ['let', [[s, val, [call, "rt_b_format_sexp", msg]]], [tailcall, "rt_fatal_str", s]]
        ],
        [
            routine,
            "rt_w2s_error_join_fatal",
            [[argc, i64], [argv, ptr]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            ['let', [[s, val, [call, "rt_w2s_error_join", argc, argv]]], [tailcall, "rt_fatal_str", s]]
        ],
        [
            routine,
            "rt_w2s_error_join",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            ['if', ['<=', argc, 0], [ret, [data, "rt_d_msg_error"]]],
            [
                'let',
                [[av, i64, ['ptr->i64', argv]], [i, i64, 0]],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    [
                        while,
                        ['<', i, argc],
                        [
                            'let',
                            [[tg, i64, ['and', ['val->i64', [loadx, val, ['i64->ptr', av], i, 8, 0]], 7]]],
                            [
                                'if',
                                ['and', ['!=', tg, 0], ['!=', tg, 2], ['!=', tg, 3], ['!=', tg, 7]],
                                [ret, [data, "rt_d_w2s_msg_sb_err"]]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [
                    'let',
                    [[acc, val, [call, "rt_w2s_error_part", [load, val, ['i64->ptr', av], 0]]], [j, i64, 1]],
                    [
                        while,
                        ['<', j, argc],
                        [
                            'let*',
                            [
                                [sp, val, [call, "rt_str_append2", acc, [data, "rt_d_sp"]]],
                                [part, val, [call, "rt_w2s_error_part", [loadx, val, ['i64->ptr', av], j, 8, 0]]]
                            ],
                            ['set!', acc, [call, "rt_str_append2", sp, part]]
                        ],
                        ['set!', j, ['+', j, 1]]
                    ],
                    [ret, acc]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_error_part",
            [[x, val]],
            '->',
            [val],
            ['if', ['==', ['and', ['val->i64', x], 7], 2], [ret, x]],
            [tailcall, "rt_b_format_sexp", x]
        ],
        [
            routine,
            "rt_w2s_error_uncaught",
            [[argc, i64], [argv, ptr]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            [
                'let',
                [[act_catch, i64, [load, i64, ['i64->ptr', ['tc-load', base]], 63392]]],
                ['call-void', "rt_w2s_jev_memo_end"],
                [
                    'if',
                    ['!=', act_catch, 0],
                    [
                        'let',
                        [[msg, val, [call, "rt_w2s_error_join", argc, argv]]],
                        [
                            'let',
                            [[av, ptr, [alloca, 8]]],
                            [store, val, av, 0, msg],
                            [
                                'let',
                                [['_ign', val, ['call-rt', "rt_jit_invoke_tramp", act_catch, 1, ['ptr->i64', av], 0, 0, 0, 0]]],
                                ['sys-void', exit_group, 1],
                                [ret]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'let',
                [[av_i, i64, ['ptr->i64', argv]], [i, i64, 0]],
                ['call-void', "rt_write_cstr", 2, [data, "rt_d_err_pfx"]],
                ['if', ['<=', argc, 0], ['call-void', "rt_write_cstr", 2, [data, "rt_d_msg_error"]]],
                [
                    while,
                    ['<', i, argc],
                    ['if', ['>', i, 0], ['call-void', "rt_write_cstr", 2, [data, "rt_d_sp"]]],
                    [
                        'let',
                        [[arg, val, [loadx, val, ['i64->ptr', av_i], i, 8, 0]]],
                        [
                            'if',
                            ['==', ['and', ['val->i64', arg], 7], 2],
                            ['call-void', "rt_write_cstr", 2, arg],
                            ['let', [[s, val, [call, "rt_b_format_sexp", arg]]], ['call-void', "rt_write_cstr", 2, s]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                ['call-void', "rt_write_cstr", 2, [data, "rt_d_nl"]],
                ['call-void', "rt_print_backtrace"],
                ['sys-void', exit_group, 1],
                [ret]
            ]
        ],
        [
            routine,
            "rt_sb_stack_err",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_fatal_str", [data, "rt_d_w2s_msg_sb_stack"]]],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_stk_ovf"]]
        ],
        [
            routine,
            "rt_sandbox_stack_err",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_w2s_msg_sb_stack"]]
        ],
        [
            routine,
            "rt_sandbox_fuel_err",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_w2s_msg_sb_fuel"]]
        ],
        [
            routine,
            "rt_sandbox_mem_err",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            ['let', [[tc, i64, ['tc-load', base]]], [store, i64, ['i64->ptr', ['+', tc, 424]], 0, 1]],
            [tailcall, "rt_fatal_str", [data, "rt_d_w2s_msg_sb_mem"]]
        ],
        [
            routine,
            "rt_sandbox_tick",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [
                    'let*',
                    [[tc, ptr, ['i64->ptr', ['tc-load', base]]], [f, i64, ['-', [load, i64, tc, 328], 1]]],
                    [store, i64, tc, 328, f],
                    ['if', ['<', f, 0], [tailcall, "rt_sandbox_fuel_err"]]
                ]
            ],
            [
                'let',
                [[slim, i64, ['tc-load', 'stack-limit']]],
                ['if', ['and', ['!=', slim, 0], ['u<=', ['fp-get'], slim]], ['call-void', "rt_sb_stack_err"]]
            ]
        ],
        [
            routine,
            "rt_sb_chk_cap",
            [[need, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [
                    'if',
                    ['or', ['==', need, 0], ['!=', ['and', ['tc-load', 'caps-mask'], need], need]],
                    ['call-void', "rt_sb_cap_err"]
                ]
            ]
        ],
        [
            routine,
            "rt_alloc_slow",
            [[nbytes, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['u>', nbytes, 536870912], [progn, ['call-void', "rt_prim_oob"], [ret, 0]]],
            [
                'let*',
                [
                    [sz, i64, ['if', ['<=', nbytes, 0], 8, ['and', ['+', nbytes, 7], -8]]],
                    [tc, i64, ['tc-load', base]]
                ],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    [
                        'let*',
                        [
                            [tc_p, ptr, ['i64->ptr', tc]],
                            [cur_hp, i64, ['hp-get']],
                            [sbhp, i64, [load, i64, tc_p, 408]],
                            [used, i64, ['-', cur_hp, sbhp]],
                            [mlft, i64, [load, i64, tc_p, 336]]
                        ],
                        ['if', ['u>', used, mlft], [progn, ['call-void', "rt_sandbox_mem_err"], [ret, 0]]],
                        [
                            'let',
                            [['rem', i64, ['-', mlft, used]]],
                            ['if', ['u>', sz, 'rem'], [progn, ['call-void', "rt_sandbox_mem_err"], [ret, 0]]],
                            [
                                'let*',
                                [
                                    [nrem, i64, ['-', 'rem', sz]],
                                    [orig_hl, i64, [load, i64, tc_p, 368]],
                                    [avail, i64, ['-', orig_hl, cur_hp]]
                                ],
                                [store, i64, tc_p, 336, nrem],
                                [
                                    'if',
                                    ['u<=', sz, avail],
                                    [
                                        'let',
                                        [[nhp, i64, ['+', cur_hp, sz]]],
                                        ['hp-set', nhp],
                                        [store, i64, tc_p, 408, nhp],
                                        [store, i64, tc_p, 416, nhp],
                                        ['hl-set', ['if', ['u<', nrem, ['-', avail, sz]], ['+', nhp, nrem], orig_hl]],
                                        [ret, cur_hp]
                                    ]
                                ],
                                ['hl-set', orig_hl]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [[c0, i64, ['hp-get']], [l0, i64, ['hl-get']], [n0, i64, ['+', c0, sz]]],
                    [
                        'if',
                        [
                            'and',
                            ['not', ['and', ['u>=', n0, c0], ['u<=', n0, l0]]],
                            ['or', ['u<', n0, c0], ['==', [call, "rt_w1s_arena_grow", n0], 0]]
                        ],
                        [
                            progn,
                            [
                                'if',
                                ['!=', [call, "rt_w2s_large_old_p", sz], 0],
                                [
                                    'let',
                                    [[sbm, i64, ['tc-load', sandbox]]],
                                    ['if', ['==', sbm, 2], [store, i64, ['i64->ptr', tc], 408, ['hp-get']]],
                                    [
                                        'let',
                                        [[lp, i64, [call, "rt_w2s_alloc_old_large", sz]]],
                                        [
                                            'if',
                                            ['==', sbm, 2],
                                            [
                                                'let*',
                                                [
                                                    [tc_p, ptr, ['i64->ptr', tc]],
                                                    [lhp, i64, ['hp-get']],
                                                    [lhl0, i64, [load, i64, tc_p, 368]],
                                                    [lhl, i64, ['if', ['==', lhl0, 0], ['hl-get'], lhl0]],
                                                    [lmlft, i64, [load, i64, tc_p, 336]],
                                                    [lavail, i64, ['if', ['u>=', lhl, lhp], ['-', lhl, lhp], 0]]
                                                ],
                                                [store, i64, tc_p, 368, lhl],
                                                [store, i64, tc_p, 408, lhp],
                                                [store, i64, tc_p, 416, lhp],
                                                ['hl-set', ['if', ['u<', lmlft, lavail], ['+', lhp, lmlft], lhl]]
                                            ]
                                        ],
                                        [ret, lp]
                                    ]
                                ]
                            ],
                            ['call-void', "rt_gc_entry"],
                            [
                                'let*',
                                [[c1, i64, ['hp-get']], [l1, i64, ['hl-get']], [n1, i64, ['+', c1, sz]]],
                                [
                                    'if',
                                    ['not', ['and', ['u>=', n1, c1], ['u<=', n1, l1]]],
                                    [
                                        progn,
                                        ['call-void', "rt_gc_grow_for", sz],
                                        [
                                            'let*',
                                            [[c2, i64, ['hp-get']], [l2, i64, ['hl-get']], [n2, i64, ['+', c2, sz]]],
                                            [
                                                'if',
                                                ['not', ['and', ['u>=', n2, c2], ['u<=', n2, l2]]],
                                                [progn, ['call-void', "rt_gc_oom"], [ret, 0]]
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
                    [[p, i64, ['hp-get']], [np, i64, ['+', p, sz]]],
                    ['hp-set', np],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        [
                            'let*',
                            [
                                [tc_p, ptr, ['i64->ptr', tc]],
                                [nhl, i64, ['hl-get']],
                                [mlft2, i64, [load, i64, tc_p, 336]],
                                [avail2, i64, ['-', nhl, np]]
                            ],
                            [store, i64, tc_p, 368, nhl],
                            [store, i64, tc_p, 408, np],
                            [store, i64, tc_p, 416, np],
                            ['if', ['u<', mlft2, avail2], ['hl-set', ['+', np, mlft2]]]
                        ]
                    ],
                    [ret, p]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_large_old_p",
            [[sz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[nsz, i64, ['tc-load', 'nursery-size']]],
                [
                    'if',
                    ['or', ['==', nsz, 0], ['==', ['tc-load', 'nursery-start'], 0], ['u<=', sz, [shr, nsz, 1]]],
                    [ret, 0]
                ],
                [ret, ['if', ['or', ['u<', nsz, 4194304], ['u>', sz, [shl, nsz, 2]]], 1, 0]]
            ]
        ],
        [
            routine,
            "rt_w2s_alloc_old_large",
            [[sz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[p, i64, [call, "rt_old_alloc", sz]]],
                ['if', ['==', p, 0], [ret, 0]],
                ['if', ['==', ['tc-load', 'non-main'], 2], [memset, ['i64->ptr', p], [trunc, i8, 0], sz]],
                [store, i64, ['i64->ptr', p], 0, ['or', [shl, sz, 8], 16]],
                ['call-void', "rt_w2s_rem_push_obj", p],
                [
                    'let',
                    [[ad, i64, ['tc-load', 'arena-depth']]],
                    [
                        'if',
                        ['>', ad, 0],
                        [
                            'let*',
                            [
                                [ent, i64, ['+', ['+', ['tc-load', base], 63424], [shl, ['-', ad, 1], 5]]],
                                [fl, i64, [load, i64, ['i64->ptr', ent], 16]]
                            ],
                            [store, i64, ['i64->ptr', ent], 16, ['or', fl, 2]]
                        ]
                    ]
                ],
                [ret, p]
            ]
        ],
        [
            routine,
            "rt_w2s_rem_push_obj",
            [[obj, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [cnt, i64, ['tc-load', 'remset-count']],
                    [cap, i64, ['tc-load', 'remset-cap']],
                    [buf, i64, ['tc-load', 'remset-buf']]
                ],
                [
                    'if',
                    ['or', ['==', buf, 0], ['>=', cnt, cap]],
                    [
                        'let*',
                        [
                            [ncap, i64, ['if', ['<=', cap, 0], 512, [shl, cap, 1]]],
                            [nbytes, i64, [shl, ncap, 3]],
                            [m, i64, [sys, mmap, 0, nbytes, 3, 34, -1, 0]]
                        ],
                        ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [progn, ['call-void', "rt_gc_oom"], [ret]]],
                        [
                            'if',
                            ['and', ['!=', buf, 0], ['>', cnt, 0]],
                            [memcpy, ['i64->ptr', m], ['i64->ptr', buf], [shl, cnt, 3]]
                        ],
                        ['if', ['and', ['!=', buf, 0], ['>', cap, 0]], ['sys-void', munmap, buf, [shl, cap, 3]]],
                        ['set!', buf, m],
                        ['tc-store', 'remset-buf', m],
                        ['tc-store', 'remset-cap', ncap]
                    ]
                ],
                [storex, i64, ['i64->ptr', buf], cnt, 8, 0, ['or', obj, 1]],
                ['tc-store', 'remset-count', ['+', cnt, 1]]
            ]
        ]
    ].

%% Returns Wave 2 Sandbox JIT export/symbol-table lookup, NUL-safe string builders,
%% code-chunk unpacking, W^X mmap helpers, and monotonic timestamp utilities.
xa_air_rt_w2s_jit_helpers() ->
    [
        [
            routine,
            "rt_w2s_cstr_len",
            [[p, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[n, i64, 0]],
                [while, ['!=', [zext, i64, [load, i8, ['i64->ptr', p], n]], 0], ['set!', n, ['+', n, 1]]],
                [ret, n]
            ]
        ],
        [
            routine,
            "rt_w2s_cstr_eq",
            [[a, i64], [b, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[i, i64, 0]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [
                            [ca, i64, [zext, i64, [load, i8, ['i64->ptr', a], i]]],
                            [cb, i64, [zext, i64, [load, i8, ['i64->ptr', b], i]]]
                        ],
                        ['if', ['!=', ca, cb], [ret, 0]],
                        ['if', ['==', ca, 0], [ret, 1]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2s_str_has_nul",
            [[s, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[obj, i64, ['-', ['val->i64', s], 2]], [slen, i64, [load, i64, ['i64->ptr', obj], 8]], [i, i64, 0]],
                [
                    while,
                    ['<', i, slen],
                    ['if', ['==', [zext, i64, [load, i8, ['i64->ptr', ['+', obj, 16]], i]], 0], [ret, 1]],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2s_check_no_nul",
            [[s, val]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', w, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret]]],
                ['if', ['!=', [call, "rt_w2s_str_has_nul", s], 0], [progn, ['call-void', "rt_w1s_io_err"], [ret]]]
            ]
        ],
        [
            routine,
            "rt_w2s_str_from_buf",
            [[buf, i64], [n, i64]],
            '->',
            [val],
            ['if', ['<=', n, 0], [ret, [data, "rt_d_empty"]]],
            [
                'let',
                [[out, val, [call, "rt_str_alloc", n]]],
                [memcpy, ['i64->ptr', ['+', ['-', ['val->i64', out], 2], 16]], ['i64->ptr', buf], n],
                [ret, out]
            ]
        ],
        [
            routine,
            "rt_w2s_str_from_cstr",
            [[p, i64]],
            '->',
            [val],
            ['let', [[n, i64, [call, "rt_w2s_cstr_len", p]]], [tailcall, "rt_w2s_str_from_buf", p, n]]
        ],
        [
            routine,
            "rt_find_export",
            [[tbl, i64], [name_cstr, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[cur, ptr, ['i64->ptr', tbl]], [name_p, ptr, ['i64->ptr', name_cstr]]],
                ['if', ['==', tbl, 0], [ret, ['i64->val', 0]]],
                ['if', ['==', [load, i64, cur, 0], 0], [ret, ['i64->val', 0]]],
                [
                    'let',
                    [[first, i64, [zext, i64, [load, i8, name_p, 0]]]],
                    [
                        while,
                        ['==', 1, 1],
                        [
                            'let',
                            [[nm, i64, [load, i64, cur, 0]]],
                            ['if', ['==', nm, 0], [ret, ['i64->val', 0]]],
                            [
                                'let',
                                [[nm_p, ptr, ['i64->ptr', nm]]],
                                [
                                    'if',
                                    ['==', first, [zext, i64, [load, i8, nm_p, 0]]],
                                    [
                                        'let',
                                        [[i, i64, 1]],
                                        ['if', ['==', first, 0], [ret, ['i64->val', ['+', [load, i64, cur, 8], 4]]]],
                                        [
                                            while,
                                            ['==', 1, 1],
                                            [
                                                'let',
                                                [[ch, i64, [zext, i64, [load, i8, nm_p, i]]]],
                                                ['if', ['!=', ch, [zext, i64, [load, i8, name_p, i]]], [break]],
                                                ['if', ['==', ch, 0], [ret, ['i64->val', ['+', [load, i64, cur, 8], 4]]]],
                                                ['set!', i, ['+', i, 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', cur, ['i64->ptr', ['+', ['ptr->i64', cur], 24]]]
                        ]
                    ]
                ],
                [ret, ['i64->val', 0]]
            ]
        ],
        [
            routine,
            "rt_w2s_jit_cache_cells",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [ret, ['+', ['-', ['val->i64', [data, "rt_d_w2s_jit_cache"]], 2], 16]]
        ],
        [
            routine,
            "rt_w2s_host_export_cached",
            [[cell, i64], [name_cstr, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [slot, i64, ['+', [call, "rt_w2s_jit_cache_cells"], cell]],
                    [c, i64, ['load-acq', i64, ['i64->ptr', slot], 0]]
                ],
                ['if', ['!=', c, 0], [ret, ['i64->val', c]]],
                [
                    'let',
                    [[clo, val, [call, "rt_find_export", ['sym-addr', "xa_exports_table"], name_cstr]]],
                    ['if', ['!=', ['val->i64', clo], 0], ['store-rel', i64, ['i64->ptr', slot], 0, ['val->i64', clo]]],
                    [ret, clo]
                ]
            ]
        ],
        [
            routine,
            "rt_jit_lookup_sym",
            [[symtab, i64], [name_cstr, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[cur, i64, symtab]],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'let',
                        [[nm, i64, [load, i64, ['i64->ptr', cur], 0]]],
                        ['if', ['==', nm, 0], [ret, 0]],
                        ['if', ['!=', [call, "rt_w2s_cstr_eq", nm, name_cstr], 0], [ret, [load, i64, ['i64->ptr', cur], 8]]],
                        ['set!', cur, ['+', cur, 16]]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_build_jit_symalist",
            nil,
            '->',
            [val],
            [
                impl,
                [
                    static,
                    [
                        'let*',
                        [[slot, i64, [call, "rt_w2s_jit_cache_cells"]], [c, i64, ['load-acq', i64, ['i64->ptr', slot], 0]]],
                        ['if', ['!=', c, 0], [ret, ['i64->val', c]]],
                        ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w2s_symalist_heap"]],
                        [
                            'let',
                            [[p, i64, [call, "rt_w2s_symalist_perm"]]],
                            ['if', ['==', p, 0], [tailcall, "rt_w2s_symalist_heap"]],
                            [
                                'let-mv',
                                [[old, i64], [ok, b1]],
                                [cas, i64, ['i64->ptr', slot], 0, 0, p],
                                ['if', ok, [ret, ['i64->val', p]]],
                                [ret, ['i64->val', old]]
                            ]
                        ]
                    ]
                ],
                [portable, [tailcall, "rt_w2s_symalist_heap"]]
            ]
        ],
        [
            routine,
            "rt_w2s_symalist_perm",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[cur, i64, ['sym-addr', "rt_jit_symtab"]], [total, i64, 0]],
                [
                    while,
                    ['!=', [load, i64, ['i64->ptr', cur], 0], 0],
                    [
                        'let',
                        [[n, i64, [call, "rt_w2s_cstr_len", [load, i64, ['i64->ptr', cur], 0]]]],
                        ['if', ['u>', ['-', n, 1], 67108863], [ret, 0]],
                        ['set!', total, ['+', total, ['+', ['and', ['+', n, 24], -8], 48]]]
                    ],
                    ['set!', cur, ['+', cur, 16]]
                ],
                ['if', ['==', total, 0], [ret, 7]],
                [
                    'let',
                    [[p, i64, [call, "rt_perm_alloc_try", total]], [acc, i64, 7]],
                    ['if', ['==', p, 0], [ret, 0]],
                    ['set!', cur, ['sym-addr', "rt_jit_symtab"]],
                    [
                        while,
                        ['!=', [load, i64, ['i64->ptr', cur], 0], 0],
                        [
                            'let*',
                            [
                                [nm, i64, [load, i64, ['i64->ptr', cur], 0]],
                                [n, i64, [call, "rt_w2s_cstr_len", nm]],
                                [sbytes, i64, ['and', ['+', n, 24], -8]],
                                [sp, ptr, ['i64->ptr', p]],
                                [pair, i64, ['+', p, sbytes]],
                                [pp, ptr, ['i64->ptr', pair]]
                            ],
                            [store, i64, sp, 0, ['or', [shl, sbytes, 8], 16]],
                            [store, i64, sp, 8, n],
                            [store, i64, sp, ['-', sbytes, 8], 0],
                            [memcpy, ['i64->ptr', ['+', p, 16]], ['i64->ptr', nm], n],
                            [store, i64, pp, 0, 6152],
                            [store, i64, pp, 8, ['or', p, 2]],
                            [store, i64, pp, 16, [shl, [load, i64, ['i64->ptr', cur], 8], 3]],
                            [store, i64, pp, 24, 6152],
                            [store, i64, pp, 32, ['or', pair, 1]],
                            [store, i64, pp, 40, acc],
                            ['set!', acc, ['or', ['+', pair, 24], 1]],
                            ['set!', p, ['+', pair, 48]]
                        ],
                        ['set!', cur, ['+', cur, 16]]
                    ],
                    [ret, acc]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_symalist_heap",
            nil,
            '->',
            [val],
            [
                'let',
                [[acc, val, [nil]], [cur, i64, ['sym-addr', "rt_jit_symtab"]]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[nm, i64, [load, i64, ['i64->ptr', cur], 0]]],
                        ['if', ['==', nm, 0], [ret, acc]],
                        [
                            'let*',
                            [
                                [addr, val, ['fix-word', [shl, [load, i64, ['i64->ptr', cur], 8], 3]]],
                                [n, i64, [call, "rt_w2s_cstr_len", nm]],
                                [sbytes, i64, ['and', ['+', n, 24], -8]],
                                [hp, i64, ['hp-get']],
                                [next, i64, ['+', ['+', hp, sbytes], 48]]
                            ],
                            [
                                'if',
                                ['and', ['u<=', ['-', n, 1], 67108863], ['u<=', next, ['hl-get']]],
                                [
                                    'let*',
                                    [[sp, ptr, ['i64->ptr', hp]], [pair, i64, ['+', hp, sbytes]], [pp, ptr, ['i64->ptr', pair]]],
                                    ['hp-set', next],
                                    [store, i64, sp, 0, ['or', [shl, sbytes, 8], 16]],
                                    [store, i64, sp, 8, n],
                                    [store, i64, sp, ['-', sbytes, 8], 0],
                                    [memcpy, ['i64->ptr', ['+', hp, 16]], ['i64->ptr', nm], n],
                                    [store, i64, pp, 0, 6152],
                                    [store, val, pp, 8, ['i64->val', ['or', hp, 2]]],
                                    [store, val, pp, 16, addr],
                                    [store, i64, pp, 24, 6152],
                                    [store, val, pp, 32, ['i64->val', ['or', pair, 1]]],
                                    [store, val, pp, 40, acc],
                                    ['set!', acc, ['i64->val', ['or', ['+', pair, 24], 1]]]
                                ],
                                [
                                    'let*',
                                    [[s, val, [call, "rt_w2s_str_from_buf", nm, n]], [entry, val, [call, "rt_b_cons", s, addr]]],
                                    ['set!', acc, [call, "rt_b_cons", entry, acc]]
                                ]
                            ]
                        ],
                        ['set!', cur, ['+', cur, 16]]
                    ]
                ],
                [ret, acc]
            ]
        ],
        [
            routine,
            "rt_apply_list",
            [[clo, val], [args, val]],
            '->',
            [val],
            [
                'if',
                ['!=', ['and', ['val->i64', clo], 7], 4],
                [progn, ['call-void', "rt_err_notfn"], [ret, [nil]]]
            ],
            [tailcall, "rt_w1s_apply", clo, args, 0, 0, 0]
        ],
        [
            routine,
            "rt_w2s_unpack_chunks",
            [[dst_start, i64], [chunks, val], [dst_end, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[p, i64, dst_start], [cur, i64, ['val->i64', chunks]]],
                [
                    while,
                    ['==', ['and', cur, 7], 1],
                    [
                        'let',
                        [[el, i64, [load, i64, ['i64->ptr', ['-', cur, 1]], 8]]],
                        ['set!', cur, [load, i64, ['i64->ptr', ['-', cur, 1]], 16]],
                        [
                            'if',
                            ['==', ['and', el, 7], 0],
                            [
                                'let',
                                [[v, i64, [sar, el, 3]]],
                                [
                                    'if',
                                    ['<', v, 0],
                                    [
                                        'let',
                                        [[zc, i64, ['-', 0, v]]],
                                        ['if', ['u>', zc, ['-', dst_end, p]], [ret, -1]],
                                        ['set!', p, ['+', p, zc]]
                                    ],
                                    [
                                        'let',
                                        [[cnt, i64, [shr, v, 56]]],
                                        ['if', ['or', ['u>', cnt, 7], ['u>', cnt, ['-', dst_end, p]]], [ret, -1]],
                                        [
                                            'let*',
                                            [[wide, i64, ['and', cnt, 4]], [mid, i64, ['and', cnt, 2]], [tail, i64, ['+', wide, mid]]],
                                            ['if', ['!=', wide, 0], [store, i32, ['i64->ptr', p], 0, [trunc, i32, v]]],
                                            [
                                                'if',
                                                ['!=', mid, 0],
                                                [store, i16, ['i64->ptr', ['+', p, wide]], 0, [trunc, i16, [shr, v, [shl, wide, 3]]]]
                                            ],
                                            [
                                                'if',
                                                ['!=', ['and', cnt, 1], 0],
                                                [store, i8, ['i64->ptr', ['+', p, tail]], 0, [trunc, i8, [shr, v, [shl, tail, 3]]]]
                                            ],
                                            ['set!', p, ['+', p, cnt]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['==', ['and', el, 7], 2],
                                [
                                    'let*',
                                    [[sobj, i64, ['-', el, 2]], [slen, i64, [load, i64, ['i64->ptr', sobj], 8]]],
                                    ['if', ['u>', slen, ['-', dst_end, p]], [ret, -1]],
                                    ['if', ['>', slen, 0], [memcpy, ['i64->ptr', p], ['i64->ptr', ['+', sobj, 16]], slen]],
                                    ['set!', p, ['+', p, slen]]
                                ],
                                [ret, -1]
                            ]
                        ]
                    ]
                ],
                ['if', ['or', ['!=', cur, 7], ['!=', p, dst_end]], [ret, -1]],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2s_install_jit",
            [[base, i64], [pkg, val]],
            '->',
            [i64, i64, i64, i64],
            [attrs, noguard],
            [
                'let',
                [[cur, i64, ['val->i64', pkg]], [fields, ptr, [alloca, 48]], [i, i64, 0]],
                [
                    while,
                    ['<', i, 6],
                    ['if', ['!=', ['and', cur, 7], 1], [ret, 0, 0, 0, 0]],
                    [
                        'let*',
                        [[cell, ptr, ['i64->ptr', ['-', cur, 1]]], [w, i64, [load, i64, cell, 8]]],
                        ['if', ['!=', ['and', w, 7], 0], [ret, 0, 0, 0, 0]],
                        [storex, i64, fields, i, 8, 0, [sar, w, 3]],
                        ['set!', cur, [load, i64, cell, 16]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', cur, 7], 1], ['!=', [load, i64, ['i64->ptr', ['-', cur, 1]], 16], 7]],
                    [ret, 0, 0, 0, 0]
                ],
                [
                    'let*',
                    [
                        [total, i64, [load, i64, fields, 0]],
                        [code, i64, [load, i64, fields, 8]],
                        [entry, i64, [load, i64, fields, 16]],
                        [exports, i64, [load, i64, fields, 24]],
                        [roots_lo, i64, [load, i64, fields, 32]],
                        [roots_hi, i64, [load, i64, fields, 40]],
                        [align_mask, i64, ['if', ['==', ['arch-id'], 1], 65535, 4095]],
                        [data_lo, i64, ['+', base, code]],
                        ['end', i64, ['+', base, total]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['<=', code, 0],
                            ['u>', code, 33488896],
                            ['u>', total, 33554344],
                            ['u>', code, total],
                            ['!=', ['and', code, align_mask], 0],
                            ['u>=', ['-', entry, base], code],
                            ['and', ['==', ['arch-id'], 1], ['!=', ['and', entry, 3], 0]],
                            [
                                'and',
                                ['!=', exports, 0],
                                [
                                    'or',
                                    ['u<', exports, data_lo],
                                    ['u>', exports, 'end'],
                                    ['u<', ['-', 'end', exports], 24],
                                    ['!=', ['and', exports, 7], 0]
                                ]
                            ],
                            [
                                'and',
                                ['or', ['!=', roots_lo, 0], ['!=', roots_hi, 0]],
                                [
                                    'or',
                                    ['u<', roots_lo, data_lo],
                                    ['u>', roots_lo, roots_hi],
                                    ['u>', roots_hi, 'end'],
                                    ['!=', ['and', ['or', roots_lo, roots_hi], 7], 0]
                                ]
                            ]
                        ],
                        [ret, 0, 0, 0, 0]
                    ],
                    [
                        impl,
                        [
                            darwin,
                            [
                                'let',
                                [
                                    [mj, i64, [load, i64, ['i64->ptr', base], 33554344]],
                                    [chunks, val, [load, val, ['i64->ptr', ['-', cur, 1]], 8]]
                                ],
                                [
                                    'if',
                                    ['and', ['!=', mj, 0], ['u<', code, 33488896]],
                                    [
                                        'if',
                                        ['!=', [sys, mmap, ['+', base, code], ['-', 33488896, code], 3, 50, -1, 0], ['+', base, code]],
                                        [ret, 0, 0, 0, 0]
                                    ]
                                ],
                                ['call-void', "rt_pal_jit_write_protect", 1],
                                [
                                    'let',
                                    [[urc, i64, [call, "rt_w2s_unpack_chunks", base, chunks, 'end']]],
                                    ['call-void', "rt_pal_jit_write_protect", 0],
                                    ['if', ['!=', urc, 0], [ret, 0, 0, 0, 0]]
                                ],
                                ['call-void', "rt_pal_jit_icache_invalidate", base, code],
                                ['if', ['==', mj, 0], ['if', ['<', [sys, mprotect, base, code, 5], 0], [ret, 0, 0, 0, 0]]]
                            ]
                        ],
                        [
                            portable,
                            [store, i64, ['i64->ptr', base], 33554344, total],
                            [
                                'let',
                                [[chunks, val, [load, val, ['i64->ptr', ['-', cur, 1]], 8]]],
                                ['if', ['!=', [call, "rt_w2s_unpack_chunks", base, chunks, 'end'], 0], [ret, 0, 0, 0, 0]]
                            ],
                            ['icache-flush', base, code],
                            ['if', ['<', [sys, mprotect, base, code, 5], 0], [ret, 0, 0, 0, 0]]
                        ]
                    ],
                    [store, i64, ['i64->ptr', base], 33554408, roots_lo],
                    [store, i64, ['i64->ptr', base], 33554416, roots_hi],
                    [ret, entry, exports, roots_lo, roots_hi]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_jit_mmap",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    darwin,
                    [
                        'let',
                        [[mj, i64, [call, "rt_pal_jit_alloc", 33554432]]],
                        [
                            'if',
                            ['and', ['>', mj, 0], ['u<=', mj, -4096]],
                            [
                                progn,
                                [
                                    'if',
                                    ['==', [sys, mmap, ['+', mj, 33488896], 65536, 3, 50, -1, 0], ['+', mj, 33488896]],
                                    [progn, [store, i64, ['i64->ptr', mj], 33554344, 1], [ret, mj]]
                                ],
                                ['sys-void', munmap, mj, 33554432]
                            ]
                        ]
                    ]
                ],
                [portable]
            ],
            [
                'if',
                ['==', ['arch-id'], 0],
                [
                    'let',
                    [[m, i64, [sys, mmap, 0, 33554432, 3, 98, -1, 0]]],
                    ['if', ['and', ['>', m, 0], ['u<=', m, -4096]], [ret, m]]
                ]
            ],
            [
                'let',
                [[m2, i64, [sys, mmap, 0, 33554432, 3, 34, -1, 0]]],
                ['if', ['or', ['<=', m2, 0], ['u>', m2, -4096]], [ret, -1]],
                [ret, m2]
            ]
        ],
        [
            routine,
            "rt_w2s_now_ns",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[ts, ptr, [alloca, 16]], [rc, i64, [sys, clock_gettime, 1, ['ptr->i64', ts]]]],
                ['if', ['<', rc, 0], [ret, 0]],
                [
                    'let',
                    [[sec, i64, [load, i64, ts, 0]], [nsec, i64, [load, i64, ts, 8]]],
                    [ret, ['+', ['*', sec, 1000000000], nsec]]
                ]
            ]
        ]
    ].

%% Returns Wave 2 Sandbox GC-safe JIT result evacuation (cycle/sharing memoization, closure rejection)
%% and JIT mapping-chain cleanup routines so sandbox results survive code unmapping.
xa_air_rt_w2s_jev_routines() ->
    [
        [
            routine,
            "rt_w2s_jev_charge",
            [[nbytes, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [left, i64, [load, i64, ['i64->ptr', ['+', tc, 65528]], 0]]],
                [
                    'if',
                    ['!=', left, 0],
                    [
                        'if',
                        ['u>=', nbytes, left],
                        [progn, ['call-void', "rt_w2s_jev_memo_end"], ['call-void', "rt_sandbox_mem_err"]],
                        [store, i64, ['i64->ptr', ['+', tc, 65528]], 0, ['-', left, nbytes]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_jev_depth_inc",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [d, i64, ['+', [load, i64, ['i64->ptr', ['+', tc, 448]], 0], 1]]],
                [
                    'if',
                    ['u>', d, 256],
                    [
                        progn,
                        [store, i64, ['i64->ptr', ['+', tc, 448]], 0, 0],
                        ['call-void', "rt_w2s_jev_memo_end"],
                        ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_depth"]],
                        [ret]
                    ]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 448]], 0, d]
            ]
        ],
        [
            routine,
            "rt_w2s_jev_depth_dec",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [d, i64, [load, i64, ['i64->ptr', ['+', tc, 448]], 0]]],
                ['if', ['>', d, 0], [store, i64, ['i64->ptr', ['+', tc, 448]], 0, ['-', d, 1]]]
            ]
        ],
        [
            routine,
            "rt_w2s_jev_memo_end",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [tc, i64, ['tc-load', base]],
                    [ht, i64, [load, i64, ['i64->ptr', ['+', tc, 69728]], 0]],
                    [hbytes, i64, [load, i64, ['i64->ptr', ['+', tc, 69736]], 0]]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 448]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 69728]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 69736]], 0, 0],
                [store, val, ['i64->ptr', ['+', tc, 69744]], 0, [nil]],
                ['if', ['!=', ht, 0], ['sys-void', munmap, ht, hbytes]]
            ]
        ],
        [
            routine,
            "rt_w2s_jev_memo_sync",
            [[ht, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[ep, i64, ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']]]],
                ['if', ['==', ep, [load, i64, ['i64->ptr', ht], 32]], [ret]],
                [
                    'let*',
                    [
                        [tc, i64, ['tc-load', base]],
                        [cap, i64, [load, i64, ['i64->ptr', ht], 0]],
                        [vlen, i64, [load, i64, ['i64->ptr', ht], 16]],
                        [slots, i64, ['+', ht, 48]],
                        [mask, i64, ['-', cap, 1]],
                        [vv, val, [load, val, ['i64->ptr', ['+', tc, 69744]], 0]],
                        [vv_p, i64, ['-', ['val->i64', vv], 5]],
                        [i, i64, 0]
                    ],
                    [memset, ['i64->ptr', slots], 0, [shl, cap, 4]],
                    [
                        while,
                        ['<', i, vlen],
                        [
                            'let*',
                            [
                                [orig, val, [loadx, val, ['i64->ptr', vv_p], [shl, i, 1], 8, 16]],
                                [ek, i64, ['val->i64', orig]],
                                [k, i64, [shr, ek, 3]],
                                [j, i64, ['and', ['*', ['xor', k, [shr, k, 30]], -7046029254386353131], mask]]
                            ],
                            [
                                while,
                                ['!=', [load, i64, ['i64->ptr', slots], [shl, j, 4]], 0],
                                ['set!', j, ['and', ['+', j, 1], mask]]
                            ],
                            [
                                'let',
                                [[off, i64, [shl, j, 4]]],
                                [store, i64, ['i64->ptr', slots], off, ek],
                                [store, i64, ['i64->ptr', slots], ['+', off, 8], ['+', i, 1]]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [store, i64, ['i64->ptr', ht], 32, ep]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_jev_memo_get",
            [[src_val, val]],
            '->',
            [val, i64],
            [attrs, noguard],
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [ht, i64, [load, i64, ['i64->ptr', ['+', tc, 69728]], 0]]],
                ['if', ['==', ht, 0], [ret, [nil], 0]],
                ['call-void', "rt_w2s_jev_memo_sync", ht],
                [
                    'let*',
                    [
                        [key, i64, ['val->i64', src_val]],
                        [cap, i64, [load, i64, ['i64->ptr', ht], 0]],
                        [mask, i64, ['-', cap, 1]],
                        [k, i64, [shr, key, 3]],
                        [idx, i64, ['and', ['*', ['xor', k, [shr, k, 30]], -7046029254386353131], mask]],
                        [slots, i64, ['+', ht, 48]]
                    ],
                    [
                        while,
                        ['==', 1, 1],
                        [
                            'let*',
                            [[off, i64, [shl, idx, 4]], [ek, i64, [load, i64, ['i64->ptr', slots], off]]],
                            ['if', ['==', ek, 0], [ret, [nil], 0]],
                            [
                                'if',
                                ['==', ek, key],
                                [
                                    'let*',
                                    [
                                        [sidx, i64, ['-', [load, i64, ['i64->ptr', slots], ['+', off, 8]], 1]],
                                        [vv, val, [load, val, ['i64->ptr', ['+', tc, 69744]], 0]]
                                    ],
                                    [ret, [loadx, val, ['i64->ptr', ['-', ['val->i64', vv], 5]], ['+', [shl, sidx, 1], 1], 8, 16], 1]
                                ]
                            ],
                            ['set!', idx, ['and', ['+', idx, 1], mask]]
                        ]
                    ],
                    [ret, [nil], 0]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_jev_memo_put",
            [[src_val, val], [ev_val, val]],
            '->',
            nil,
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [ht, i64, [load, i64, ['i64->ptr', ['+', tc, 69728]], 0]]],
                [
                    'if',
                    ['==', ht, 0],
                    [
                        'let',
                        [[m, i64, [sys, mmap, 0, 4096, 3, 34, -1, 0]]],
                        ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [progn, ['call-void', "rt_gc_oom"], [ret]]],
                        [store, i64, ['i64->ptr', m], 0, 128],
                        [store, i64, ['i64->ptr', m], 8, 0],
                        [store, i64, ['i64->ptr', m], 16, 0],
                        [store, i64, ['i64->ptr', m], 24, 64],
                        [store, i64, ['i64->ptr', m], 32, ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']]],
                        [store, i64, ['i64->ptr', m], 40, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 69728]], 0, m],
                        [store, i64, ['i64->ptr', ['+', tc, 69736]], 0, 4096],
                        ['set!', ht, m],
                        [
                            'let*',
                            [[vp, i64, [call, "rt_alloc", 1040]], [vpp, ptr, ['i64->ptr', vp]], [i, i64, 0]],
                            [store, i64, vpp, 0, ['or', [shl, 1040, 8], 104]],
                            [store, i64, vpp, 8, 128],
                            [while, ['<', i, 128], [storex, val, vpp, i, 8, 16, [nil]], ['set!', i, ['+', i, 1]]],
                            [store, val, ['i64->ptr', ['+', tc, 69744]], 0, ['i64->val', ['or', vp, 5]]]
                        ]
                    ]
                ],
                [
                    'let',
                    [
                        [cap, i64, [load, i64, ['i64->ptr', ht], 0]],
                        [cnt, i64, [load, i64, ['i64->ptr', ht], 8]],
                        [vlen, i64, [load, i64, ['i64->ptr', ht], 16]],
                        [vcap, i64, [load, i64, ['i64->ptr', ht], 24]]
                    ],
                    [
                        'if',
                        ['>=', vlen, vcap],
                        [
                            'let*',
                            [
                                [nvcap, i64, [shl, vcap, 1]],
                                [nlen, i64, [shl, nvcap, 1]],
                                [ntot, i64, ['+', 16, [shl, nvcap, 4]]],
                                [nvp, i64, [call, "rt_alloc", ntot]],
                                [nvpp, ptr, ['i64->ptr', nvp]],
                                [old_vv, val, [load, val, ['i64->ptr', ['+', tc, 69744]], 0]],
                                [old_p, i64, ['-', ['val->i64', old_vv], 5]],
                                [copy_cnt, i64, [shl, vlen, 1]],
                                [i, i64, 0]
                            ],
                            [store, i64, nvpp, 0, ['or', [shl, ntot, 8], 104]],
                            [store, i64, nvpp, 8, nlen],
                            [while, ['<', i, nlen], [storex, val, nvpp, i, 8, 16, [nil]], ['set!', i, ['+', i, 1]]],
                            ['set!', i, 0],
                            [
                                while,
                                ['<', i, copy_cnt],
                                [
                                    'call-void',
                                    "rt_rem_slot",
                                    ['+', nvp, ['+', 16, [shl, i, 3]]],
                                    ['val->i64', [loadx, val, ['i64->ptr', old_p], i, 8, 16]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            [store, val, ['i64->ptr', ['+', tc, 69744]], 0, ['i64->val', ['or', nvp, 5]]],
                            [store, i64, ['i64->ptr', ht], 24, nvcap]
                        ]
                    ],
                    ['call-void', "rt_w2s_jev_memo_sync", ht],
                    [
                        'if',
                        ['>=', [shl, cnt, 1], cap],
                        [
                            'let*',
                            [
                                [old_bytes, i64, [load, i64, ['i64->ptr', ['+', tc, 69736]], 0]],
                                [new_bytes, i64, [shl, old_bytes, 1]],
                                [new_cap, i64, [shl, cap, 1]],
                                [nmask, i64, ['-', new_cap, 1]],
                                [nht, i64, [sys, mmap, 0, new_bytes, 3, 34, -1, 0]]
                            ],
                            [
                                'if',
                                ['or', ['<=', nht, 0], ['u>', nht, -4096]],
                                [progn, ['call-void', "rt_w2s_jev_memo_end"], ['call-void', "rt_gc_oom"], [ret]]
                            ],
                            [store, i64, ['i64->ptr', nht], 0, new_cap],
                            [store, i64, ['i64->ptr', nht], 8, cnt],
                            [store, i64, ['i64->ptr', nht], 16, vlen],
                            [store, i64, ['i64->ptr', nht], 24, [load, i64, ['i64->ptr', ht], 24]],
                            [store, i64, ['i64->ptr', nht], 32, [load, i64, ['i64->ptr', ht], 32]],
                            [store, i64, ['i64->ptr', nht], 40, 0],
                            [
                                'let',
                                [[oslots, i64, ['+', ht, 48]], [nslots, i64, ['+', nht, 48]], [i, i64, 0]],
                                [
                                    while,
                                    ['<', i, cap],
                                    [
                                        'let*',
                                        [[off, i64, [shl, i, 4]], [ek, i64, [load, i64, ['i64->ptr', oslots], off]]],
                                        [
                                            'if',
                                            ['!=', ek, 0],
                                            [
                                                'let*',
                                                [
                                                    [ev, i64, [load, i64, ['i64->ptr', oslots], ['+', off, 8]]],
                                                    [k, i64, [shr, ek, 3]],
                                                    [j, i64, ['and', ['*', ['xor', k, [shr, k, 30]], -7046029254386353131], nmask]]
                                                ],
                                                [
                                                    while,
                                                    ['!=', [load, i64, ['i64->ptr', nslots], [shl, j, 4]], 0],
                                                    ['set!', j, ['and', ['+', j, 1], nmask]]
                                                ],
                                                [
                                                    'let',
                                                    [[noff, i64, [shl, j, 4]]],
                                                    [store, i64, ['i64->ptr', nslots], noff, ek],
                                                    [store, i64, ['i64->ptr', nslots], ['+', noff, 8], ev]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['set!', i, ['+', i, 1]]
                                ]
                            ],
                            ['sys-void', munmap, ht, old_bytes],
                            [store, i64, ['i64->ptr', ['+', tc, 69728]], 0, nht],
                            [store, i64, ['i64->ptr', ['+', tc, 69736]], 0, new_bytes],
                            ['set!', ht, nht],
                            ['set!', cap, new_cap]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [sk, i64, ['val->i64', src_val]],
                            [mask, i64, ['-', cap, 1]],
                            [k, i64, [shr, sk, 3]],
                            [idx, i64, ['and', ['*', ['xor', k, [shr, k, 30]], -7046029254386353131], mask]],
                            [slots, i64, ['+', ht, 48]],
                            [vv, val, [load, val, ['i64->ptr', ['+', tc, 69744]], 0]],
                            [vp, i64, ['-', ['val->i64', vv], 5]]
                        ],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let*',
                                [[off, i64, [shl, idx, 4]], [ek, i64, [load, i64, ['i64->ptr', slots], off]]],
                                [
                                    'if',
                                    ['==', ek, sk],
                                    [
                                        'let',
                                        [[sidx, i64, ['-', [load, i64, ['i64->ptr', slots], ['+', off, 8]], 1]]],
                                        ['call-void', "rt_rem_slot", ['+', vp, ['+', 24, [shl, sidx, 4]]], ['val->i64', ev_val]],
                                        [ret]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', ek, 0],
                                    [
                                        progn,
                                        ['call-void', "rt_rem_slot", ['+', vp, ['+', 16, [shl, vlen, 4]]], sk],
                                        ['call-void', "rt_rem_slot", ['+', vp, ['+', 24, [shl, vlen, 4]]], ['val->i64', ev_val]],
                                        [store, i64, ['i64->ptr', ht], 16, ['+', vlen, 1]],
                                        [store, i64, ['i64->ptr', slots], off, sk],
                                        [store, i64, ['i64->ptr', slots], ['+', off, 8], ['+', vlen, 1]],
                                        [store, i64, ['i64->ptr', ht], 8, ['+', cnt, 1]],
                                        [ret]
                                    ]
                                ],
                                ['set!', idx, ['and', ['+', idx, 1], mask]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_jev_rawbox",
            [[v, val], [lo, i64], [hi, i64]],
            '->',
            [val],
            [
                'let*',
                [[w, i64, ['val->i64', v]], [tg, i64, ['and', w, 7]], [obj, i64, ['-', w, tg]]],
                ['if', ['or', ['u<', obj, lo], ['u>=', obj, hi]], [ret, v]],
                [
                    'let*',
                    [[hdr, i64, [load, i64, ['i64->ptr', obj], 0]], [totb, i64, [shr, hdr, 8]]],
                    ['call-void', "rt_w2s_jev_charge", totb],
                    [
                        'let*',
                        [[dst, i64, [call, "rt_alloc", totb]], [src, i64, ['-', ['val->i64', v], tg]]],
                        [memcpy, ['i64->ptr', dst], ['i64->ptr', src], totb],
                        [
                            'let',
                            [[res, val, ['i64->val', ['or', dst, tg]]]],
                            ['call-void', "rt_w2s_jev_memo_put", v, res],
                            [ret, res]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_jev_tagbox1",
            [[v, val], [lo, i64], [hi, i64]],
            '->',
            [val],
            ['call-void', "rt_w2s_jev_depth_inc"],
            [
                'let*',
                [
                    [w0, i64, ['val->i64', v]],
                    [obj0, i64, ['-', w0, 5]],
                    [in_jit, i64, ['if', ['and', ['u>=', obj0, lo], ['u<', obj0, hi]], 1, 0]]
                ],
                [
                    'if',
                    ['!=', in_jit, 0],
                    [
                        'let*',
                        [[hdr0, i64, [load, i64, ['i64->ptr', obj0], 0]], [totb, i64, [shr, hdr0, 8]]],
                        ['call-void', "rt_w2s_jev_charge", totb],
                        [
                            'let*',
                            [[dst, i64, [call, "rt_alloc", totb]], [dv, val, ['i64->val', ['or', dst, 5]]]],
                            [memcpy, ['i64->ptr', dst], ['i64->ptr', obj0], totb],
                            [store, val, ['i64->ptr', dst], 8, [nil]],
                            ['call-void', "rt_w2s_jev_memo_put", v, dv],
                            [
                                'let*',
                                [[f0, val, [load, val, ['i64->ptr', obj0], 8]], [f1, val, [call, "rt_w2s_jev_rec", f0, lo, hi]]],
                                ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', dv], 5], 8], ['val->i64', f1]],
                                ['call-void', "rt_w2s_jev_depth_dec"],
                                [ret, dv]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [f0, val, [load, val, ['i64->ptr', obj0], 8]],
                        [f1, val, [call, "rt_w2s_jev_rec", f0, lo, hi]],
                        [obj, i64, ['-', ['val->i64', v], 5]]
                    ],
                    [
                        'if',
                        ['==', ['val->i64', f1], ['val->i64', [load, val, ['i64->ptr', obj], 8]]],
                        [progn, ['call-void', "rt_w2s_jev_memo_put", v, v], ['call-void', "rt_w2s_jev_depth_dec"], [ret, v]]
                    ],
                    [
                        'let',
                        [[totb, i64, [shr, [load, i64, ['i64->ptr', obj], 0], 8]]],
                        ['call-void', "rt_w2s_jev_charge", totb],
                        [
                            'let*',
                            [[dst, i64, [call, "rt_alloc", totb]], [src, i64, ['-', ['val->i64', v], 5]]],
                            [memcpy, ['i64->ptr', dst], ['i64->ptr', src], totb],
                            ['call-void', "rt_rem_slot", ['+', dst, 8], ['val->i64', f1]],
                            [
                                'let',
                                [[res, val, ['i64->val', ['or', dst, 5]]]],
                                ['call-void', "rt_w2s_jev_memo_put", v, res],
                                ['call-void', "rt_w2s_jev_depth_dec"],
                                [ret, res]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_jev_map",
            [[v, val], [lo, i64], [hi, i64]],
            '->',
            [val],
            ['call-void', "rt_w2s_jev_depth_inc"],
            [
                'let*',
                [
                    [obj0, i64, ['-', ['val->i64', v], 5]],
                    [in_jit, i64, ['if', ['and', ['u>=', obj0, lo], ['u<', obj0, hi]], 1, 0]]
                ],
                [
                    'if',
                    ['!=', in_jit, 0],
                    [
                        progn,
                        ['call-void', "rt_w2s_jev_charge", 24],
                        [
                            'let*',
                            [
                                [dst, i64, [call, "rt_alloc", 24]],
                                [dp, ptr, ['i64->ptr', dst]],
                                [dv, val, ['i64->val', ['or', dst, 5]]]
                            ],
                            [store, i64, dp, 0, 6312],
                            [store, i64, dp, 8, [load, i64, ['i64->ptr', obj0], 8]],
                            [store, val, dp, 16, [nil]],
                            ['call-void', "rt_w2s_jev_memo_put", v, dv],
                            [
                                'let*',
                                [[r0, val, [load, val, ['i64->ptr', obj0], 16]], [r1, val, [call, "rt_w2s_jev_rec", r0, lo, hi]]],
                                ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', dv], 5], 16], ['val->i64', r1]],
                                ['call-void', "rt_w2s_jev_depth_dec"],
                                [ret, dv]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [r0, val, [load, val, ['i64->ptr', obj0], 16]],
                        [r1, val, [call, "rt_w2s_jev_rec", r0, lo, hi]],
                        [obj, i64, ['-', ['val->i64', v], 5]]
                    ],
                    [
                        'if',
                        ['==', ['val->i64', r1], ['val->i64', [load, val, ['i64->ptr', obj], 16]]],
                        [progn, ['call-void', "rt_w2s_jev_memo_put", v, v], ['call-void', "rt_w2s_jev_depth_dec"], [ret, v]]
                    ],
                    ['call-void', "rt_w2s_jev_charge", 24],
                    [
                        'let*',
                        [
                            [dst, i64, [call, "rt_alloc", 24]],
                            [src, i64, ['-', ['val->i64', v], 5]],
                            [dp, ptr, ['i64->ptr', dst]]
                        ],
                        [store, i64, dp, 0, 6312],
                        [store, i64, dp, 8, [load, i64, ['i64->ptr', src], 8]],
                        ['call-void', "rt_rem_slot", ['+', dst, 16], ['val->i64', r1]],
                        [
                            'let',
                            [[res, val, ['i64->val', ['or', dst, 5]]]],
                            ['call-void', "rt_w2s_jev_memo_put", v, res],
                            ['call-void', "rt_w2s_jev_depth_dec"],
                            [ret, res]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_jev_hnode",
            [[v, val], [lo, i64], [hi, i64]],
            '->',
            [val],
            ['call-void', "rt_w2s_jev_depth_inc"],
            [
                'let*',
                [
                    [obj0, i64, ['-', ['val->i64', v], 5]],
                    [hdr0, i64, [load, i64, ['i64->ptr', obj0], 0]],
                    [totb, i64, [shr, hdr0, 8]],
                    [nslots, i64, [shr, ['-', totb, 16], 3]],
                    [in_jit, i64, ['if', ['and', ['u>=', obj0, lo], ['u<', obj0, hi]], 1, 0]],
                    [dv, val, v],
                    [cloned, i64, 0],
                    [k, i64, 0]
                ],
                [
                    'if',
                    ['!=', in_jit, 0],
                    [
                        progn,
                        ['call-void', "rt_w2s_jev_charge", totb],
                        [
                            'let*',
                            [
                                [dst, i64, [call, "rt_alloc", totb]],
                                [obj, i64, ['-', ['val->i64', v], 5]],
                                [dp, ptr, ['i64->ptr', dst]],
                                [i, i64, 0]
                            ],
                            [store, i64, dp, 0, [load, i64, ['i64->ptr', obj], 0]],
                            [store, i64, dp, 8, [load, i64, ['i64->ptr', obj], 8]],
                            [while, ['<', i, nslots], [storex, val, dp, i, 8, 16, [nil]], ['set!', i, ['+', i, 1]]],
                            ['set!', dv, ['i64->val', ['or', dst, 5]]],
                            ['set!', cloned, 1],
                            ['call-void', "rt_w2s_jev_memo_put", v, dv]
                        ]
                    ]
                ],
                [
                    while,
                    ['<', k, nslots],
                    [
                        'let*',
                        [
                            [src_i, i64, ['-', ['val->i64', v], 5]],
                            [ov, val, [loadx, val, ['i64->ptr', src_i], k, 8, 16]],
                            [nv, val, [call, "rt_w2s_jev_rec", ov, lo, hi]]
                        ],
                        [
                            'if',
                            ['==', cloned, 0],
                            [
                                'let',
                                [[ov2, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', v], 5]], k, 8, 16]]],
                                [
                                    'if',
                                    ['!=', ['val->i64', nv], ['val->i64', ov2]],
                                    [
                                        progn,
                                        ['call-void', "rt_w2s_jev_charge", totb],
                                        [
                                            'let*',
                                            [
                                                [dst, i64, [call, "rt_alloc", totb]],
                                                [src2, i64, ['-', ['val->i64', v], 5]],
                                                [dp, ptr, ['i64->ptr', dst]],
                                                [j, i64, 0]
                                            ],
                                            [store, i64, dp, 0, [load, i64, ['i64->ptr', src2], 0]],
                                            [store, i64, dp, 8, [load, i64, ['i64->ptr', src2], 8]],
                                            [while, ['<', j, nslots], [storex, val, dp, j, 8, 16, [nil]], ['set!', j, ['+', j, 1]]],
                                            ['set!', dv, ['i64->val', ['or', dst, 5]]],
                                            ['set!', cloned, 1],
                                            ['set!', j, 0],
                                            [
                                                while,
                                                ['<', j, k],
                                                [
                                                    'let',
                                                    [[el_j, val, [loadx, val, ['i64->ptr', src2], j, 8, 16]], [dst_j, i64, ['-', ['val->i64', dv], 5]]],
                                                    ['call-void', "rt_rem_slot", ['+', dst_j, 16, ['*', j, 8]], ['val->i64', el_j]]
                                                ],
                                                ['set!', j, ['+', j, 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['!=', cloned, 0],
                            [
                                'let',
                                [[dst_i, i64, ['-', ['val->i64', dv], 5]]],
                                ['call-void', "rt_rem_slot", ['+', dst_i, 16, ['*', k, 8]], ['val->i64', nv]]
                            ]
                        ]
                    ],
                    ['set!', k, ['+', k, 1]]
                ],
                ['if', ['==', in_jit, 0], ['call-void', "rt_w2s_jev_memo_put", v, dv]],
                ['call-void', "rt_w2s_jev_depth_dec"],
                [ret, dv]
            ]
        ],
        [
            routine,
            "rt_w2s_jev_vec",
            [[v, val], [lo, i64], [hi, i64]],
            '->',
            [val],
            ['call-void', "rt_w2s_jev_depth_inc"],
            [
                'let*',
                [
                    [obj0, i64, ['-', ['val->i64', v], 5]],
                    [n, i64, [load, i64, ['i64->ptr', obj0], 8]],
                    [totb, i64, ['+', 16, ['*', n, 8]]],
                    [in_jit, i64, ['if', ['and', ['u>=', obj0, lo], ['u<', obj0, hi]], 1, 0]],
                    [dv, val, v],
                    [cloned, i64, 0],
                    [k, i64, 0]
                ],
                [
                    'if',
                    ['!=', in_jit, 0],
                    [
                        progn,
                        ['call-void', "rt_w2s_jev_charge", totb],
                        [
                            'let*',
                            [[dst, i64, [call, "rt_alloc", totb]], [dp, ptr, ['i64->ptr', dst]], [i, i64, 0]],
                            [store, i64, dp, 0, ['or', [shl, totb, 8], 104]],
                            [store, i64, dp, 8, n],
                            [while, ['<', i, n], [storex, val, dp, i, 8, 16, [nil]], ['set!', i, ['+', i, 1]]],
                            ['set!', dv, ['i64->val', ['or', dst, 5]]],
                            ['set!', cloned, 1],
                            ['call-void', "rt_w2s_jev_memo_put", v, dv]
                        ]
                    ]
                ],
                [
                    while,
                    ['<', k, n],
                    [
                        'let*',
                        [
                            [src_i, i64, ['-', ['val->i64', v], 5]],
                            [ov, val, [loadx, val, ['i64->ptr', src_i], k, 8, 16]],
                            [nv, val, [call, "rt_w2s_jev_rec", ov, lo, hi]]
                        ],
                        [
                            'if',
                            ['==', cloned, 0],
                            [
                                'let',
                                [[ov2, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', v], 5]], k, 8, 16]]],
                                [
                                    'if',
                                    ['!=', ['val->i64', nv], ['val->i64', ov2]],
                                    [
                                        progn,
                                        ['call-void', "rt_w2s_jev_charge", totb],
                                        [
                                            'let*',
                                            [
                                                [dst, i64, [call, "rt_alloc", totb]],
                                                [src2, i64, ['-', ['val->i64', v], 5]],
                                                [dp, ptr, ['i64->ptr', dst]],
                                                [j, i64, 0]
                                            ],
                                            [store, i64, dp, 0, ['or', [shl, totb, 8], 104]],
                                            [store, i64, dp, 8, n],
                                            [while, ['<', j, n], [storex, val, dp, j, 8, 16, [nil]], ['set!', j, ['+', j, 1]]],
                                            ['set!', dv, ['i64->val', ['or', dst, 5]]],
                                            ['set!', cloned, 1],
                                            ['set!', j, 0],
                                            [
                                                while,
                                                ['<', j, k],
                                                [
                                                    'let',
                                                    [[el_j, val, [loadx, val, ['i64->ptr', src2], j, 8, 16]], [dst_j, i64, ['-', ['val->i64', dv], 5]]],
                                                    ['call-void', "rt_rem_slot", ['+', dst_j, 16, ['*', j, 8]], ['val->i64', el_j]]
                                                ],
                                                ['set!', j, ['+', j, 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['!=', cloned, 0],
                            [
                                'let',
                                [[dst_i, i64, ['-', ['val->i64', dv], 5]]],
                                ['call-void', "rt_rem_slot", ['+', dst_i, 16, ['*', k, 8]], ['val->i64', nv]]
                            ]
                        ]
                    ],
                    ['set!', k, ['+', k, 1]]
                ],
                ['if', ['==', in_jit, 0], ['call-void', "rt_w2s_jev_memo_put", v, dv]],
                ['call-void', "rt_w2s_jev_depth_dec"],
                [ret, dv]
            ]
        ],
        [
            routine,
            "rt_w2s_jev_pair_mark_clean",
            [[v, val], [clean_cnt, i64]],
            '->',
            [val],
            [
                'let',
                [[p, val, v], [i, i64, 0]],
                [
                    while,
                    ['<', i, clean_cnt],
                    ['call-void', "rt_w2s_jev_memo_put", p, p],
                    ['set!', p, [load, val, ['i64->ptr', ['-', ['val->i64', p], 1]], 16]],
                    ['set!', i, ['+', i, 1]]
                ]
            ],
            ['call-void', "rt_w2s_jev_depth_dec"],
            [ret, v]
        ],
        [
            routine,
            "rt_w2s_jev_pair_copy_prefix",
            [[v, val], [clean_cnt, i64]],
            '->',
            [val, val],
            [
                'let',
                [[head_res, val, [nil]], [prev, val, [nil]], [p, val, v], [i, i64, 0]],
                [
                    while,
                    ['<', i, clean_cnt],
                    ['call-void', "rt_w2s_jev_charge", 24],
                    [
                        'let*',
                        [
                            [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', p], 1]], 8]],
                            [nc, val, [call, "rt_b_cons", hd, [nil]]]
                        ],
                        ['call-void', "rt_w2s_jev_memo_put", p, nc],
                        ['set!', p, [load, val, ['i64->ptr', ['-', ['val->i64', p], 1]], 16]],
                        [
                            'if',
                            ['==', ['val->i64', prev], 7],
                            ['set!', head_res, nc],
                            ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', prev], 1], 16], ['val->i64', nc]]
                        ],
                        ['set!', prev, nc]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, head_res, prev]
            ]
        ],
        [
            routine,
            "rt_w2s_jev_pair_finish_prefix",
            [[v, val], [clean_cnt, i64], [tail, val]],
            '->',
            [val],
            [
                'let',
                [[head_res, val, [nil]], [prev, val, [nil]]],
                [
                    'let-mv',
                    [[hp, val], [pv, val]],
                    [call, "rt_w2s_jev_pair_copy_prefix", v, clean_cnt],
                    ['set!', head_res, hp],
                    ['set!', prev, pv]
                ],
                [
                    'if',
                    ['==', ['val->i64', prev], 7],
                    ['set!', head_res, tail],
                    ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', prev], 1], 16], ['val->i64', tail]]
                ],
                ['call-void', "rt_w2s_jev_depth_dec"],
                [ret, head_res]
            ]
        ],
        [
            routine,
            "rt_w2s_jev_pair",
            [[v, val], [lo, i64], [hi, i64]],
            '->',
            [val],
            ['call-void', "rt_w2s_jev_depth_inc"],
            [
                'let',
                [[cur, val, v], [clean_cnt, i64, 0], [dirty_has_eh, i64, 0], [first_eh, val, [nil]]],
                [
                    while,
                    ['==', ['and', ['val->i64', cur], 7], 1],
                    [
                        'let',
                        [[obj, i64, ['-', ['val->i64', cur], 1]]],
                        ['if', ['and', ['u>=', obj, lo], ['u<', obj, hi]], [break]],
                        [
                            'let-mv',
                            [[cached, val], [hit, i64]],
                            [call, "rt_w2s_jev_memo_get", cur],
                            [
                                'if',
                                ['!=', hit, 0],
                                [
                                    'if',
                                    ['==', ['val->i64', cached], ['val->i64', cur]],
                                    [tailcall, "rt_w2s_jev_pair_mark_clean", v, clean_cnt],
                                    [tailcall, "rt_w2s_jev_pair_finish_prefix", v, clean_cnt, cached]
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [hd, val, [load, val, ['i64->ptr', obj], 8]],
                                [eh, val, [call, "rt_w2s_jev_rec", hd, lo, hi]],
                                [hd2, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]]
                            ],
                            [
                                'if',
                                ['!=', ['val->i64', eh], ['val->i64', hd2]],
                                [progn, ['set!', first_eh, eh], ['set!', dirty_has_eh, 1], [break]]
                            ],
                            ['set!', clean_cnt, ['+', clean_cnt, 1]],
                            ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['!=', ['and', ['val->i64', cur], 7], 1],
                    [
                        'let',
                        [[acc, val, [call, "rt_w2s_jev_rec", cur, lo, hi]]],
                        [
                            'if',
                            ['==', ['val->i64', acc], ['val->i64', cur]],
                            [tailcall, "rt_w2s_jev_pair_mark_clean", v, clean_cnt],
                            [tailcall, "rt_w2s_jev_pair_finish_prefix", v, clean_cnt, acc]
                        ]
                    ]
                ],
                [
                    'let',
                    [[head_res, val, [nil]], [prev, val, [nil]]],
                    [
                        'let-mv',
                        [[hp, val], [pv, val]],
                        [call, "rt_w2s_jev_pair_copy_prefix", v, clean_cnt],
                        ['set!', head_res, hp],
                        ['set!', prev, pv]
                    ],
                    [
                        'if',
                        ['!=', dirty_has_eh, 0],
                        [
                            progn,
                            ['call-void', "rt_w2s_jev_charge", 24],
                            [
                                'let',
                                [[nc, val, [call, "rt_b_cons", first_eh, [nil]]]],
                                ['call-void', "rt_w2s_jev_memo_put", cur, nc],
                                [
                                    'if',
                                    ['==', ['val->i64', prev], 7],
                                    ['set!', head_res, nc],
                                    ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', prev], 1], 16], ['val->i64', nc]]
                                ],
                                ['set!', prev, nc],
                                ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                            ]
                        ]
                    ],
                    [
                        while,
                        ['==', ['and', ['val->i64', cur], 7], 1],
                        [
                            'let-mv',
                            [[cached, val], [hit, i64]],
                            [call, "rt_w2s_jev_memo_get", cur],
                            [
                                'if',
                                ['!=', hit, 0],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['==', ['val->i64', prev], 7],
                                        ['set!', head_res, cached],
                                        ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', prev], 1], 16], ['val->i64', cached]]
                                    ],
                                    ['call-void', "rt_w2s_jev_depth_dec"],
                                    [ret, head_res]
                                ]
                            ]
                        ],
                        ['call-void', "rt_w2s_jev_charge", 24],
                        [
                            'let',
                            [[nc, val, [call, "rt_b_cons", [nil], [nil]]]],
                            ['call-void', "rt_w2s_jev_memo_put", cur, nc],
                            [
                                'if',
                                ['==', ['val->i64', prev], 7],
                                ['set!', head_res, nc],
                                ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', prev], 1], 16], ['val->i64', nc]]
                            ],
                            ['set!', prev, nc],
                            [
                                'let*',
                                [
                                    [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]],
                                    [eh, val, [call, "rt_w2s_jev_rec", hd, lo, hi]]
                                ],
                                ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', nc], 1], 8], ['val->i64', eh]],
                                ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[acc, val, [call, "rt_w2s_jev_rec", cur, lo, hi]]],
                        [
                            'if',
                            ['==', ['val->i64', prev], 7],
                            ['set!', head_res, acc],
                            ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', prev], 1], 16], ['val->i64', acc]]
                        ],
                        ['call-void', "rt_w2s_jev_depth_dec"],
                        [ret, head_res]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_jev_rec",
            [[v, val], [lo, i64], [hi, i64]],
            '->',
            [val],
            [
                'let*',
                [[w, i64, ['val->i64', v]], [tg, i64, ['and', w, 7]]],
                ['if', ['or', ['==', tg, 0], ['==', w, 7]], [ret, v]],
                [
                    'let*',
                    [[tc, i64, ['tc-load', base]], [bud, i64, [load, i64, ['i64->ptr', ['+', tc, 472]], 0]]],
                    [
                        'if',
                        ['!=', bud, 0],
                        [
                            'let',
                            [[nb, i64, ['-', bud, 1]]],
                            [
                                'if',
                                ['<=', nb, 0],
                                [progn, ['call-void', "rt_w2s_jev_memo_end"], ['call-void', "rt_sandbox_mem_err"]]
                            ],
                            [store, i64, ['i64->ptr', ['+', tc, 472]], 0, nb]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', tg, 4],
                    [
                        progn,
                        ['call-void', "rt_w2s_jev_memo_end"],
                        ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_clo_jit"]],
                        [ret, [nil]]
                    ]
                ],
                [
                    'let*',
                    [[obj, i64, ['-', w, tg]], [in_jit, i64, ['if', ['and', ['u>=', obj, lo], ['u<', obj, hi]], 1, 0]]],
                    [
                        'if',
                        ['==', tg, 3],
                        [
                            'let*',
                            [[sv, val, [load, val, ['i64->ptr', obj], 8]], [so, i64, ['-', ['val->i64', sv], 2]]],
                            [
                                'if',
                                ['or', ['!=', in_jit, 0], ['and', ['u>=', so, lo], ['u<', so, hi]]],
                                [
                                    progn,
                                    [
                                        'let-mv',
                                        [[cached, val], [hit, i64]],
                                        [call, "rt_w2s_jev_memo_get", v],
                                        ['if', ['!=', hit, 0], [ret, cached]]
                                    ],
                                    [
                                        'let*',
                                        [
                                            [slen, i64, [load, i64, ['i64->ptr', so], 8]],
                                            [chgb, i64, ['+', 32, ['and', ['+', slen, 24], -8]]]
                                        ],
                                        ['call-void', "rt_w2s_jev_charge", chgb],
                                        [
                                            'let',
                                            [[res, val, [call, "rt_b_string_to_symbol", sv]]],
                                            ['call-void', "rt_w2s_jev_memo_put", v, res],
                                            [ret, res]
                                        ]
                                    ]
                                ]
                            ],
                            [ret, v]
                        ]
                    ],
                    [
                        'if',
                        ['==', tg, 6],
                        [
                            progn,
                            ['if', ['==', in_jit, 0], [ret, v]],
                            [
                                'let-mv',
                                [[cached, val], [hit, i64]],
                                [call, "rt_w2s_jev_memo_get", v],
                                ['if', ['!=', hit, 0], [ret, cached]]
                            ],
                            [tailcall, "rt_w2s_jev_rawbox", v, lo, hi]
                        ]
                    ],
                    [
                        'if',
                        ['==', tg, 2],
                        [
                            progn,
                            ['if', ['==', in_jit, 0], [ret, v]],
                            [
                                'let-mv',
                                [[cached, val], [hit, i64]],
                                [call, "rt_w2s_jev_memo_get", v],
                                ['if', ['!=', hit, 0], [ret, cached]]
                            ],
                            [
                                'let*',
                                [[slen, i64, [load, i64, ['i64->ptr', obj], 8]], [chgb, i64, ['and', ['+', slen, 24], -8]]],
                                ['call-void', "rt_w2s_jev_charge", chgb],
                                [
                                    'let',
                                    [[res, val, [call, "rt_w2s_str_from_buf", ['+', obj, 16], slen]]],
                                    ['call-void', "rt_w2s_jev_memo_put", v, res],
                                    [ret, res]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', tg, 1],
                        [
                            progn,
                            [
                                'let-mv',
                                [[cached, val], [hit, i64]],
                                [call, "rt_w2s_jev_memo_get", v],
                                ['if', ['!=', hit, 0], [ret, cached]]
                            ],
                            [tailcall, "rt_w2s_jev_pair", v, lo, hi]
                        ]
                    ],
                    [
                        'if',
                        ['==', tg, 5],
                        [
                            'let',
                            [[sub, i64, ['and', [load, i64, ['i64->ptr', obj], 0], 248]]],
                            [
                                'if',
                                [
                                    'or',
                                    ['==', sub, 56],
                                    ['==', sub, 72],
                                    ['==', sub, 88],
                                    ['==', sub, 136],
                                    ['==', sub, 184],
                                    ['==', sub, 208],
                                    ['==', sub, 216],
                                    ['==', sub, 248]
                                ],
                                [
                                    progn,
                                    ['if', ['==', in_jit, 0], [ret, v]],
                                    [
                                        'let-mv',
                                        [[cached, val], [hit, i64]],
                                        [call, "rt_w2s_jev_memo_get", v],
                                        ['if', ['!=', hit, 0], [ret, cached]]
                                    ],
                                    [tailcall, "rt_w2s_jev_rawbox", v, lo, hi]
                                ]
                            ],
                            [
                                'if',
                                [
                                    'or',
                                    ['==', sub, 104],
                                    ['==', sub, 232],
                                    ['==', sub, 168],
                                    ['==', sub, 40],
                                    ['==', sub, 120],
                                    ['==', sub, 152],
                                    ['==', sub, 176],
                                    ['==', sub, 200]
                                ],
                                [
                                    progn,
                                    [
                                        'let-mv',
                                        [[cached, val], [hit, i64]],
                                        [call, "rt_w2s_jev_memo_get", v],
                                        ['if', ['!=', hit, 0], [ret, cached]]
                                    ],
                                    ['if', ['==', sub, 104], [tailcall, "rt_w2s_jev_vec", v, lo, hi]],
                                    ['if', ['==', sub, 232], [tailcall, "rt_w2s_jev_hnode", v, lo, hi]],
                                    ['if', ['==', sub, 168], [tailcall, "rt_w2s_jev_map", v, lo, hi]],
                                    [tailcall, "rt_w2s_jev_tagbox1", v, lo, hi]
                                ]
                            ]
                        ]
                    ],
                    [ret, v]
                ]
            ]
        ],
        [
            routine,
            "rt_jit_evacuate_val",
            [[v, val], [lo, i64], [hi, i64]],
            '->',
            [val],
            [
                'let*',
                [[w, i64, ['val->i64', v]], [tg, i64, ['and', w, 7]]],
                ['if', ['or', ['==', tg, 0], ['==', w, 7]], [ret, v]],
                [
                    'let',
                    [[res, val, [call, "rt_w2s_jev_rec", v, lo, hi]]],
                    ['call-void', "rt_w2s_jev_memo_end"],
                    [ret, res]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_cleanup_jit_chain",
            [[stop_node, i64], [kept_in, val]],
            '->',
            [val],
            [
                'let',
                [[tc, i64, ['tc-load', base]], [kept, val, kept_in]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[node, i64, [load, i64, ['i64->ptr', ['+', tc, 400]], 0]]],
                        ['if', ['or', ['==', node, 0], ['==', node, stop_node]], [break]],
                        [store, i64, ['i64->ptr', ['+', tc, 448]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 472]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 65528]], 0, 0],
                        ['set!', kept, [call, "rt_jit_evacuate_val", kept, node, ['+', node, 33554432]]],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', ['+', node, 33554424]], 0]]],
                            [store, i64, ['i64->ptr', ['+', tc, 400]], 0, nxt],
                            ['sys-void', munmap, node, 33554432]
                        ]
                    ]
                ],
                [ret, kept]
            ]
        ]
    ].

%% Returns Wave 2 Sandbox capability CSV parsing, W^X xa-jit-call, in-process xa-jit-sandbox
%% execution, CLI JIT runner, and xa-jit-sandbox-stats reporting routines.
xa_air_rt_w2s_sb_routines() ->
    [
        [
            routine,
            "rt_sb_parse_cap_tok",
            [[buf, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[p, ptr, ['i64->ptr', buf]]],
                [
                    'if',
                    ['==', n, 2],
                    [
                        'let',
                        [[c0, i64, [zext, i64, [load, i8, p, 0]]], [c1, i64, [zext, i64, [load, i8, p, 1]]]],
                        ['if', ['and', ['==', c0, 105], ['==', c1, 111]], [ret, 1]],
                        ['if', ['and', ['==', c0, 102], ['==', c1, 115]], [ret, 6]],
                        [ret, 0]
                    ]
                ],
                [
                    'if',
                    ['==', n, 3],
                    [
                        'let',
                        [
                            [c0, i64, [zext, i64, [load, i8, p, 0]]],
                            [c1, i64, [zext, i64, [load, i8, p, 1]]],
                            [c2, i64, [zext, i64, [load, i8, p, 2]]]
                        ],
                        ['if', ['and', ['==', c0, 110], ['==', c1, 101], ['==', c2, 116]], [ret, 8]],
                        ['if', ['and', ['==', c0, 106], ['==', c1, 105], ['==', c2, 116]], [ret, 0]],
                        ['if', ['and', ['==', c0, 102], ['==', c1, 102], ['==', c2, 105]], [ret, 0]],
                        ['if', ['and', ['==', c0, 116], ['==', c1, 114], ['==', c2, 121]], [ret, 128]],
                        ['if', ['and', ['==', c0, 100], ['==', c1, 121], ['==', c2, 110]], [ret, 256]],
                        [ret, 0]
                    ]
                ],
                [
                    'if',
                    ['==', n, 4],
                    [
                        'if',
                        [
                            'and',
                            ['==', [zext, i64, [load, i8, p, 0]], 101],
                            ['==', [zext, i64, [load, i8, p, 1]], 120],
                            ['==', [zext, i64, [load, i8, p, 2]], 101],
                            ['==', [zext, i64, [load, i8, p, 3]], 99]
                        ],
                        [ret, 16],
                        [ret, 0]
                    ]
                ],
                [
                    'if',
                    ['==', n, 5],
                    [
                        progn,
                        [
                            'if',
                            [
                                'and',
                                ['==', [zext, i64, [load, i8, p, 0]], 102],
                                ['==', [zext, i64, [load, i8, p, 1]], 115],
                                ['==', [zext, i64, [load, i8, p, 2]], 45],
                                ['==', [zext, i64, [load, i8, p, 3]], 114]
                            ],
                            [
                                'let',
                                [[c4, i64, [zext, i64, [load, i8, p, 4]]]],
                                ['if', ['==', c4, 111], [ret, 2]],
                                ['if', ['==', c4, 119], [ret, 6]]
                            ]
                        ],
                        [ret, 0]
                    ]
                ],
                [
                    'if',
                    ['==', n, 6],
                    [
                        'if',
                        [
                            'and',
                            ['==', [zext, i64, [load, i8, p, 0]], 97],
                            ['==', [zext, i64, [load, i8, p, 1]], 99],
                            ['==', [zext, i64, [load, i8, p, 2]], 116],
                            ['==', [zext, i64, [load, i8, p, 3]], 111],
                            ['==', [zext, i64, [load, i8, p, 4]], 114],
                            ['==', [zext, i64, [load, i8, p, 5]], 115]
                        ],
                        [ret, 32]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2s_sb_is_all_str",
            [[s, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [obj, i64, ['-', ['val->i64', s], 2]],
                    [sp, ptr, ['i64->ptr', obj]],
                    [slen, i64, [load, i64, sp, 8]]
                ],
                ['if', ['and', ['==', slen, 1], ['==', [zext, i64, [load, i8, sp, 16]], 42]], [ret, 191]],
                [
                    'if',
                    [
                        'and',
                        ['==', slen, 3],
                        ['==', [zext, i64, [load, i8, sp, 16]], 97],
                        ['==', [zext, i64, [load, i8, sp, 17]], 108],
                        ['==', [zext, i64, [load, i8, sp, 18]], 108]
                    ],
                    [ret, 191]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2s_sb_parse_str_csv",
            [[s, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [obj, i64, ['-', ['val->i64', s], 2]],
                    [slen, i64, [load, i64, ['i64->ptr', obj], 8]],
                    [base_p, i64, ['+', obj, 16]],
                    [i, i64, 0],
                    [mask, i64, 0]
                ],
                [
                    while,
                    ['<', i, slen],
                    [
                        'let',
                        [[start, i64, i]],
                        [
                            while,
                            ['and', ['<', i, slen], ['!=', [zext, i64, [load, i8, ['i64->ptr', base_p], i]], 44]],
                            ['set!', i, ['+', i, 1]]
                        ],
                        ['set!', mask, ['or', mask, [call, "rt_sb_parse_cap_tok", ['+', base_p, start], ['-', i, start]]]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, mask]
            ]
        ],
        [
            routine,
            "rt_sb_parse_caps",
            [[caps, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[w, i64, ['val->i64', caps]], [tg, i64, ['and', w, 7]]],
                ['if', ['==', w, 7], [ret, 0]],
                [
                    'if',
                    ['or', ['==', tg, 2], ['==', tg, 3]],
                    [
                        'let*',
                        [
                            [sv, val, ['if', ['==', tg, 2], caps, [load, val, ['i64->ptr', ['-', w, 3]], 8]]],
                            [allm, i64, [call, "rt_w2s_sb_is_all_str", sv]]
                        ],
                        ['if', ['!=', allm, 0], [ret, allm]],
                        [tailcall, "rt_w2s_sb_parse_str_csv", sv]
                    ]
                ],
                ['if', ['!=', tg, 1], [ret, 0]],
                [
                    'let',
                    [
                        [hd, val, [load, val, ['i64->ptr', ['-', w, 1]], 8]],
                        [tl, val, [load, val, ['i64->ptr', ['-', w, 1]], 16]]
                    ],
                    [
                        'if',
                        ['==', ['val->i64', tl], 7],
                        [
                            'let*',
                            [[hw, i64, ['val->i64', hd]], [htg, i64, ['and', hw, 7]]],
                            [
                                'if',
                                ['or', ['==', htg, 2], ['==', htg, 3]],
                                [
                                    'let*',
                                    [
                                        [sv, val, ['if', ['==', htg, 2], hd, [load, val, ['i64->ptr', ['-', hw, 3]], 8]]],
                                        [allm, i64, [call, "rt_w2s_sb_is_all_str", sv]]
                                    ],
                                    ['if', ['!=', allm, 0], [ret, allm]],
                                    [
                                        ret,
                                        [
                                            call,
                                            "rt_sb_parse_cap_tok",
                                            ['+', ['-', ['val->i64', sv], 2], 16],
                                            [load, i64, ['i64->ptr', ['-', ['val->i64', sv], 2]], 8]
                                        ]
                                    ]
                                ]
                            ],
                            [ret, 0]
                        ]
                    ],
                    [
                        'let',
                        [[cur, val, caps], [mask, i64, 0]],
                        [
                            while,
                            ['==', ['and', ['val->i64', cur], 7], 1],
                            [
                                'let*',
                                [
                                    [el, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]],
                                    [ew, i64, ['val->i64', el]],
                                    [etg, i64, ['and', ew, 7]]
                                ],
                                [
                                    'if',
                                    ['or', ['==', etg, 2], ['==', etg, 3]],
                                    [
                                        'let',
                                        [[sv, val, ['if', ['==', etg, 2], el, [load, val, ['i64->ptr', ['-', ew, 3]], 8]]]],
                                        [
                                            'set!',
                                            mask,
                                            [
                                                'or',
                                                mask,
                                                [
                                                    call,
                                                    "rt_sb_parse_cap_tok",
                                                    ['+', ['-', ['val->i64', sv], 2], 16],
                                                    [load, i64, ['i64->ptr', ['-', ['val->i64', sv], 2]], 8]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                        ],
                        [ret, mask]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_xa_jit_call",
            [[forms, val], [fn_name, val], [args, val]],
            '->',
            [val],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_sb_jitcall"]], [ret, [nil]]]
            ],
            [
                'if',
                ['!=', ['and', ['val->i64', fn_name], 7], 2],
                [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
            ],
            ['call-void', "rt_w2s_check_no_nul", fn_name],
            [
                'let',
                [
                    [
                        comp_clo,
                        val,
                        [
                            call,
                            "rt_w2s_host_export_cached",
                            8,
                            ['+', ['-', ['val->i64', [data, "rt_d_w2s_jit_comp"]], 2], 16]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', ['val->i64', comp_clo], 0],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_nojit"]], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [tc, i64, ['tc-load', base]],
                        [sb0, i64, ['tc-load', sandbox]],
                        [saved_jrs, i64, [load, i64, ['i64->ptr', ['+', tc, 280]], 0]],
                        [saved_jre, i64, [load, i64, ['i64->ptr', ['+', tc, 288]], 0]],
                        [saved_exp, i64, [load, i64, ['i64->ptr', ['+', tc, 296]], 0]],
                        [saved_ini, i64, [load, i64, ['i64->ptr', ['+', tc, 304]], 0]],
                        [saved_480, i64, [load, i64, ['i64->ptr', ['+', tc, 480]], 0]],
                        [saved_488, i64, [load, i64, ['i64->ptr', ['+', tc, 488]], 0]],
                        [saved_chain, i64, [load, i64, ['i64->ptr', ['+', tc, 400]], 0]],
                        [jit_buf, i64, [call, "rt_w2s_jit_acquire"]]
                    ],
                    [
                        'if',
                        ['<=', jit_buf, 0],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_jit_oom"]], [ret, [nil]]]
                    ],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554352]], 0, ['if', ['==', sb0, 3], 1, 0]],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554360]], 0, saved_jrs],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554368]], 0, saved_jre],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554376]], 0, saved_exp],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554384]], 0, saved_ini],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554392]], 0, saved_480],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554400]], 0, saved_488],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554408]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554416]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554424]], 0, saved_chain],
                    [store, i64, ['i64->ptr', ['+', tc, 400]], 0, jit_buf],
                    [
                        'let*',
                        [
                            [symalist, val, [call, "rt_build_jit_symalist"]],
                            [
                                cargs,
                                val,
                                [
                                    call,
                                    "rt_b_cons",
                                    forms,
                                    [call, "rt_b_cons", symalist, [call, "rt_b_cons", ['i64->val', [shl, jit_buf, 3]], [nil]]]
                                ]
                            ],
                            [pkg, val, [call, "rt_apply_list", comp_clo, cargs]]
                        ],
                        [
                            'let-mv',
                            [[init_fn, i64], [jit_exp, i64], [r_start, i64], [r_end, i64]],
                            [call, "rt_w2s_install_jit", jit_buf, pkg],
                            [
                                'if',
                                ['==', init_fn, 0],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ['+', tc, 400]], 0, saved_chain],
                                    ['call-void', "rt_w2s_jit_release", jit_buf],
                                    ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_jit_oom"]],
                                    [ret, [nil]]
                                ]
                            ],
                            [
                                'let',
                                [
                                    [saved_ct, i64, ['tc-load', 'catch-top']],
                                    [saved_224, i64, [load, i64, ['i64->ptr', ['+', tc, 224]], 0]]
                                ],
                                [
                                    'if',
                                    ['!=', saved_ct, 0],
                                    [
                                        'let',
                                        [[rec, i64, ['+', saved_ct, 32]]],
                                        [
                                            'if',
                                            ['==', rec, ['+', tc, 63392]],
                                            ['set!', rec, ['+', tc, 66624]],
                                            [
                                                'if',
                                                ['u>=', rec, ['+', tc, 69632]],
                                                [
                                                    progn,
                                                    [store, i64, ['i64->ptr', ['+', tc, 400]], 0, saved_chain],
                                                    ['call-void', "rt_w2s_jit_release", jit_buf],
                                                    ['call-void', "rt_err_catch_depth"],
                                                    [ret, [nil]]
                                                ]
                                            ]
                                        ],
                                        [
                                            'let',
                                            [[rp, ptr, ['i64->ptr', rec]]],
                                            [store, i64, rp, 0, saved_ct],
                                            [store, i64, rp, 8, ['fp-get']],
                                            [store, i64, rp, 16, ['ptr->i64', [alloca, 8]]],
                                            [store, i64, rp, 24, ['sym-addr', "rt_bad_ret"]],
                                            ['tc-store', 'catch-top', rec]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', saved_480, 0],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', ['+', tc, 480]], 0, saved_jrs],
                                        [store, i64, ['i64->ptr', ['+', tc, 488]], 0, saved_jre]
                                    ]
                                ],
                                [store, i64, ['i64->ptr', ['+', tc, 280]], 0, r_start],
                                [store, i64, ['i64->ptr', ['+', tc, 288]], 0, r_end],
                                [store, i64, ['i64->ptr', ['+', tc, 296]], 0, jit_exp],
                                [store, i64, ['i64->ptr', ['+', tc, 304]], 0, init_fn],
                                [
                                    'let',
                                    [['_init_ign', val, ['call-rt', "rt_jit_invoke_tramp", init_fn, 0, 0, 0, 0, 0, 0]]],
                                    [
                                        'let',
                                        [[fn_clo, val, [call, "rt_find_export", jit_exp, ['+', ['-', ['val->i64', fn_name], 2], 16]]]],
                                        [
                                            'if',
                                            ['==', ['val->i64', fn_clo], 0],
                                            [
                                                progn,
                                                ['tc-store', 'catch-top', saved_ct],
                                                [store, i64, ['i64->ptr', ['+', tc, 224]], 0, saved_224],
                                                ['tc-store', 'mv-count', 0],
                                                [store, i64, ['i64->ptr', ['+', tc, 280]], 0, saved_jrs],
                                                [store, i64, ['i64->ptr', ['+', tc, 288]], 0, saved_jre],
                                                [store, i64, ['i64->ptr', ['+', tc, 296]], 0, saved_exp],
                                                [store, i64, ['i64->ptr', ['+', tc, 304]], 0, saved_ini],
                                                [store, i64, ['i64->ptr', ['+', tc, 480]], 0, saved_480],
                                                [store, i64, ['i64->ptr', ['+', tc, 488]], 0, saved_488],
                                                [store, i64, ['i64->ptr', ['+', tc, 400]], 0, saved_chain],
                                                ['call-void', "rt_w2s_jit_release", jit_buf],
                                                ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_notfound"]],
                                                [ret, [nil]]
                                            ]
                                        ],
                                        [
                                            'let',
                                            [[raw_res, val, [call, "rt_apply_list", fn_clo, args]]],
                                            ['tc-store', 'catch-top', saved_ct],
                                            [store, i64, ['i64->ptr', ['+', tc, 224]], 0, saved_224],
                                            ['tc-store', 'mv-count', 0],
                                            [
                                                'let*',
                                                [
                                                    [ev_res, val, [call, "rt_jit_evacuate_val", raw_res, jit_buf, ['+', jit_buf, 33554432]]],
                                                    [stash0, val, ['tc-load', 'root-stash']]
                                                ],
                                                [
                                                    'if',
                                                    ['!=', ['val->i64', stash0], 7],
                                                    ['tc-store', 'root-stash', [call, "rt_jit_evacuate_val", stash0, jit_buf, ['+', jit_buf, 33554432]]]
                                                ],
                                                [store, i64, ['i64->ptr', ['+', tc, 280]], 0, saved_jrs],
                                                [store, i64, ['i64->ptr', ['+', tc, 288]], 0, saved_jre],
                                                [store, i64, ['i64->ptr', ['+', tc, 296]], 0, saved_exp],
                                                [store, i64, ['i64->ptr', ['+', tc, 304]], 0, saved_ini],
                                                [store, i64, ['i64->ptr', ['+', tc, 480]], 0, saved_480],
                                                [store, i64, ['i64->ptr', ['+', tc, 488]], 0, saved_488],
                                                [store, i64, ['i64->ptr', ['+', tc, 400]], 0, saved_chain],
                                                ['call-void', "rt_w2s_jit_release", jit_buf],
                                                [ret, ev_res]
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
            "rt_w2s_jit_cli_cleanup",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [node, i64, [load, i64, ['i64->ptr', ['+', tc, 400]], 0]]],
                [
                    'if',
                    ['and', ['!=', node, 0], ['==', [load, i64, ['i64->ptr', ['+', node, 33554352]], 0], 2]],
                    [
                        progn,
                        [store, i64, ['i64->ptr', ['+', tc, 280]], 0, [load, i64, ['i64->ptr', ['+', node, 33554360]], 0]],
                        [store, i64, ['i64->ptr', ['+', tc, 288]], 0, [load, i64, ['i64->ptr', ['+', node, 33554368]], 0]],
                        [store, i64, ['i64->ptr', ['+', tc, 296]], 0, [load, i64, ['i64->ptr', ['+', node, 33554376]], 0]],
                        [store, i64, ['i64->ptr', ['+', tc, 304]], 0, [load, i64, ['i64->ptr', ['+', node, 33554384]], 0]],
                        [store, i64, ['i64->ptr', ['+', tc, 480]], 0, [load, i64, ['i64->ptr', ['+', node, 33554392]], 0]],
                        [store, i64, ['i64->ptr', ['+', tc, 488]], 0, [load, i64, ['i64->ptr', ['+', node, 33554400]], 0]],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', ['+', node, 33554424]], 0]]],
                            [store, i64, ['i64->ptr', ['+', tc, 400]], 0, nxt],
                            [
                                'if',
                                ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0],
                                ['sys-void', munmap, node, 33554432]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_jit_cli_exec",
            [[forms, val], [call_name_cstr, i64], [call_args, val]],
            '->',
            [val],
            [
                'let',
                [
                    [
                        comp_clo,
                        val,
                        [
                            call,
                            "rt_w2s_host_export_cached",
                            8,
                            ['+', ['-', ['val->i64', [data, "rt_d_w2s_jit_comp"]], 2], 16]
                        ]
                    ],
                    [dem_clo, val, ['i64->val', 0]]
                ],
                [
                    'if',
                    ['==', ['val->i64', comp_clo], 0],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_nojit"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['!=', call_name_cstr, 0],
                    [
                        'set!',
                        dem_clo,
                        [
                            call,
                            "rt_find_export",
                            ['sym-addr', "xa_exports_table"],
                            ['+', ['-', ['val->i64', [data, "rt_d_w2s_jit_dem"]], 2], 16]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [tc, i64, ['tc-load', base]],
                        [saved_jrs, i64, [load, i64, ['i64->ptr', ['+', tc, 280]], 0]],
                        [saved_jre, i64, [load, i64, ['i64->ptr', ['+', tc, 288]], 0]],
                        [saved_exp, i64, [load, i64, ['i64->ptr', ['+', tc, 296]], 0]],
                        [saved_ini, i64, [load, i64, ['i64->ptr', ['+', tc, 304]], 0]],
                        [saved_480, i64, [load, i64, ['i64->ptr', ['+', tc, 480]], 0]],
                        [saved_488, i64, [load, i64, ['i64->ptr', ['+', tc, 488]], 0]],
                        [saved_chain, i64, [load, i64, ['i64->ptr', ['+', tc, 400]], 0]],
                        [jit_buf, i64, [call, "rt_w2s_jit_mmap"]]
                    ],
                    [
                        'if',
                        ['<=', jit_buf, 0],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_jit_oom"]], [ret, [nil]]]
                    ],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554352]], 0, 2],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554360]], 0, saved_jrs],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554368]], 0, saved_jre],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554376]], 0, saved_exp],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554384]], 0, saved_ini],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554392]], 0, saved_480],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554400]], 0, saved_488],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554408]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554416]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554424]], 0, saved_chain],
                    [store, i64, ['i64->ptr', ['+', tc, 400]], 0, jit_buf],
                    [
                        'let*',
                        [[symalist, val, [call, "rt_build_jit_symalist"]], [pkg, val, [nil]]],
                        [
                            'if',
                            ['!=', ['val->i64', dem_clo], 0],
                            [
                                'set!',
                                pkg,
                                [
                                    call,
                                    "rt_apply_list",
                                    dem_clo,
                                    [
                                        call,
                                        "rt_b_cons",
                                        forms,
                                        [
                                            call,
                                            "rt_b_cons",
                                            symalist,
                                            [
                                                call,
                                                "rt_b_cons",
                                                ['i64->val', [shl, jit_buf, 3]],
                                                [call, "rt_b_cons", [call, "rt_w1s_str_from_cstr", call_name_cstr], [nil]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'set!',
                                pkg,
                                [
                                    call,
                                    "rt_apply_list",
                                    comp_clo,
                                    [
                                        call,
                                        "rt_b_cons",
                                        forms,
                                        [call, "rt_b_cons", symalist, [call, "rt_b_cons", ['i64->val', [shl, jit_buf, 3]], [nil]]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'let-mv',
                            [[init_fn, i64], [jit_exp, i64], [r_start, i64], [r_end, i64]],
                            [call, "rt_w2s_install_jit", jit_buf, pkg],
                            [
                                'if',
                                ['==', init_fn, 0],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ['+', tc, 400]], 0, saved_chain],
                                    ['sys-void', munmap, jit_buf, 33554432],
                                    ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_jit_oom"]],
                                    [ret, [nil]]
                                ]
                            ],
                            [
                                'if',
                                ['==', saved_480, 0],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ['+', tc, 480]], 0, saved_jrs],
                                    [store, i64, ['i64->ptr', ['+', tc, 488]], 0, saved_jre]
                                ]
                            ],
                            [store, i64, ['i64->ptr', ['+', tc, 280]], 0, r_start],
                            [store, i64, ['i64->ptr', ['+', tc, 288]], 0, r_end],
                            [store, i64, ['i64->ptr', ['+', tc, 296]], 0, jit_exp],
                            [store, i64, ['i64->ptr', ['+', tc, 304]], 0, init_fn],
                            [
                                'let',
                                [['_init_ign', val, ['call-rt', "rt_jit_invoke_tramp", init_fn, 0, 0, 0, 0, 0, 0]]],
                                ['call-void', "rt_w2s_cli_freeze", 1],
                                ['if', ['==', call_name_cstr, 0], [progn, ['call-void', "rt_w2s_jit_cli_cleanup"], [ret, [nil]]]],
                                [
                                    'let',
                                    [[fn_clo, val, [call, "rt_find_export", jit_exp, call_name_cstr]]],
                                    [
                                        'if',
                                        ['==', ['val->i64', fn_clo], 0],
                                        [
                                            progn,
                                            ['call-void', "rt_w2s_jit_cli_cleanup"],
                                            ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_notfound"]],
                                            [ret, [nil]]
                                        ]
                                    ],
                                    ['let', [[raw_res, val, [call, "rt_apply_list", fn_clo, call_args]]], [ret, raw_res]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_capture_sb_stats",
            [[stats_ptr, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [sp, ptr, ['i64->ptr', stats_ptr]],
                    [now, i64, [call, "rt_w2s_now_ns"]],
                    [t0, i64, [load, i64, sp, 0]],
                    [ns_el, i64, ['-', now, t0]]
                ],
                ['if', ['<', ns_el, 0], ['set!', ns_el, 0]],
                [store, i64, sp, 40, ns_el],
                [
                    'if',
                    ['==', [load, i64, sp, 8], 0],
                    [progn, [store, i64, sp, 24, 0], [store, i64, sp, 32, 0], [store, i64, sp, 16, 1], [ret]]
                ],
                [
                    'let*',
                    [
                        [tc, i64, ['tc-load', base]],
                        [max_s, i64, [load, i64, sp, 56]],
                        [rem_s, i64, [load, i64, ['i64->ptr', ['+', tc, 328]], 0]],
                        [st_used, i64, ['-', max_s, rem_s]]
                    ],
                    ['if', ['<', st_used, 0], ['set!', st_used, 0]],
                    ['if', ['>', st_used, max_s], ['set!', st_used, max_s]],
                    [store, i64, sp, 24, st_used],
                    [
                        'let',
                        [[mem_b, i64, [load, i64, sp, 64]], [oom_f, i64, [load, i64, ['i64->ptr', ['+', tc, 424]], 0]]],
                        [
                            'if',
                            ['!=', oom_f, 0],
                            [store, i64, sp, 32, mem_b],
                            [
                                'let*',
                                [
                                    [hwm, i64, [load, i64, ['i64->ptr', ['+', tc, 416]], 0]],
                                    [sbhp, i64, [load, i64, ['i64->ptr', ['+', tc, 408]], 0]],
                                    [rem_m, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]],
                                    [cur_used, i64, ['if', ['u>', hwm, sbhp], ['-', hwm, sbhp], 0]],
                                    [m_used, i64, ['-', mem_b, ['-', rem_m, cur_used]]]
                                ],
                                ['if', ['<', m_used, 0], ['set!', m_used, 0]],
                                ['if', ['>', m_used, mem_b], ['set!', m_used, mem_b]],
                                [store, i64, sp, 32, m_used]
                            ]
                        ]
                    ],
                    [store, i64, sp, 16, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_sb_runner",
            [[req, val], [stats_ptr, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [rp, ptr, ['i64->ptr', ['-', ['val->i64', req], 5]]],
                    [forms, val, [load, val, rp, 16]],
                    [fn_name, val, [load, val, rp, 24]],
                    [fn_args, val, [load, val, rp, 32]],
                    [caps, val, [load, val, rp, 40]],
                    [sp, ptr, ['i64->ptr', stats_ptr]],
                    [want_stats, i64, [load, i64, sp, 48]],
                    [max_steps, i64, [load, i64, sp, 56]],
                    [mem_bytes, i64, [load, i64, sp, 64]],
                    [caps_mask, i64, [load, i64, sp, 72]],
                    [tc, i64, ['tc-load', base]],
                    [saved_chain, i64, [load, i64, ['i64->ptr', ['+', tc, 400]], 0]]
                ],
                ['if', ['!=', want_stats, 0], [store, i64, ['i64->ptr', stats_ptr], 0, [call, "rt_w2s_now_ns"]]],
                [
                    'let',
                    [[jit_buf, i64, [call, "rt_w2s_jit_mmap"]]],
                    [
                        'if',
                        ['<=', jit_buf, 0],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_jit_oom"]], [ret, [nil]]]
                    ],
                    [
                        store,
                        i64,
                        ['i64->ptr', ['+', jit_buf, 33554376]],
                        0,
                        [load, i64, ['i64->ptr', ['+', tc, 296]], 0]
                    ],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554408]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554416]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', jit_buf, 33554424]], 0, saved_chain],
                    [store, i64, ['i64->ptr', ['+', tc, 400]], 0, jit_buf],
                    [
                        'let*',
                        [
                            [symalist, val, [call, "rt_build_jit_symalist"]],
                            [
                                cargs,
                                val,
                                [
                                    call,
                                    "rt_b_cons",
                                    forms,
                                    [
                                        call,
                                        "rt_b_cons",
                                        symalist,
                                        [call, "rt_b_cons", ['i64->val', [shl, jit_buf, 3]], [call, "rt_b_cons", caps, [nil]]]
                                    ]
                                ]
                            ],
                            [
                                comp_clo,
                                val,
                                [
                                    call,
                                    "rt_w2s_host_export_cached",
                                    16,
                                    ['+', ['-', ['val->i64', [data, "rt_d_w2s_jit_sb"]], 2], 16]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['==', ['val->i64', comp_clo], 0],
                            [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_nojit"]], [ret, [nil]]]
                        ],
                        [
                            'let',
                            [[pkg, val, [call, "rt_apply_list", comp_clo, cargs]]],
                            [
                                'let-mv',
                                [[init_fn, i64], [jit_exp, i64], [r_start, i64], [r_end, i64]],
                                [call, "rt_w2s_install_jit", jit_buf, pkg],
                                [
                                    'if',
                                    ['==', init_fn, 0],
                                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_jit_oom"]], [ret, [nil]]]
                                ],
                                [
                                    'if',
                                    ['==', [load, i64, ['i64->ptr', ['+', tc, 480]], 0], 0],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', ['+', tc, 480]], 0, [load, i64, ['i64->ptr', ['+', tc, 280]], 0]],
                                        [store, i64, ['i64->ptr', ['+', tc, 488]], 0, [load, i64, ['i64->ptr', ['+', tc, 288]], 0]]
                                    ]
                                ],
                                [store, i64, ['i64->ptr', ['+', tc, 280]], 0, r_start],
                                [store, i64, ['i64->ptr', ['+', tc, 288]], 0, r_end],
                                [store, i64, ['i64->ptr', ['+', tc, 296]], 0, jit_exp],
                                [store, i64, ['i64->ptr', ['+', tc, 304]], 0, init_fn],
                                [
                                    'let',
                                    [[cur_hp, i64, ['hp-get']], [cur_hl, i64, ['hl-get']]],
                                    [store, i64, ['i64->ptr', ['+', tc, 328]], 0, max_steps],
                                    [store, i64, ['i64->ptr', ['+', tc, 336]], 0, mem_bytes],
                                    [store, i64, ['i64->ptr', ['+', tc, 368]], 0, cur_hl],
                                    [store, i64, ['i64->ptr', ['+', tc, 408]], 0, cur_hp],
                                    [store, i64, ['i64->ptr', ['+', tc, 416]], 0, cur_hp],
                                    [store, i64, ['i64->ptr', ['+', tc, 424]], 0, 0],
                                    [store, i64, ['i64->ptr', ['+', tc, 496]], 0, caps_mask],
                                    ['if', ['u<', mem_bytes, ['-', cur_hl, cur_hp]], ['hl-set', ['+', cur_hp, mem_bytes]]]
                                ],
                                [store, i64, ['i64->ptr', stats_ptr], 8, 1],
                                ['if', ['!=', want_stats, 0], [store, i64, ['i64->ptr', stats_ptr], 0, [call, "rt_w2s_now_ns"]]],
                                ['tc-store', sandbox, 2],
                                [
                                    'let',
                                    [['_init_ign', val, ['call-rt', "rt_jit_invoke_tramp", init_fn, 0, 0, 0, 0, 0, 0]]],
                                    [
                                        'let',
                                        [[fn_clo, val, [call, "rt_find_export", jit_exp, ['+', ['-', ['val->i64', fn_name], 2], 16]]]],
                                        [
                                            'if',
                                            ['==', ['val->i64', fn_clo], 0],
                                            [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_notfound"]], [ret, [nil]]]
                                        ],
                                        [
                                            'let',
                                            [[raw_res, val, [call, "rt_apply_list", fn_clo, fn_args]]],
                                            [store, i64, ['i64->ptr', ['+', tc, 416]], 0, ['hp-get']],
                                            ['hl-set', [load, i64, ['i64->ptr', ['+', tc, 368]], 0]],
                                            ['tc-store', 'caps-mask', 0],
                                            ['tc-store', sandbox, 1],
                                            [store, i64, ['i64->ptr', stats_ptr], 16, 0],
                                            [store, i64, ['i64->ptr', ['+', tc, 448]], 0, 0],
                                            [
                                                'let*',
                                                [
                                                    [bud0, i64, [shr, mem_bytes, 3]],
                                                    [bud1, i64, ['if', ['u<', bud0, 65536], 65536, bud0]],
                                                    [bud2, i64, ['if', ['u>', bud1, 4194304], 4194304, bud1]]
                                                ],
                                                [store, i64, ['i64->ptr', ['+', tc, 472]], 0, bud2]
                                            ],
                                            [
                                                'let',
                                                [[cap_b, i64, ['if', ['u<', mem_bytes, 16777216], mem_bytes, 16777216]]],
                                                [store, i64, ['i64->ptr', ['+', tc, 65528]], 0, ['+', cap_b, 1]]
                                            ],
                                            [
                                                'let',
                                                [[ev_res, val, [call, "rt_jit_evacuate_val", raw_res, jit_buf, ['+', jit_buf, 33554432]]]],
                                                [store, i64, ['i64->ptr', ['+', tc, 472]], 0, 0],
                                                [store, i64, ['i64->ptr', ['+', tc, 65528]], 0, 0],
                                                ['if', ['!=', want_stats, 0], ['call-void', "rt_w2s_capture_sb_stats", stats_ptr]],
                                                [ret, ev_res]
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
            "rt_w2s_sb_early_err",
            [[msg, val], [want_stats, i64], [t0, i64]],
            '->',
            [val],
            [
                'let',
                [[esym, val, [call, "rt_intern_buf", ['+', ['-', ['val->i64', [data, "rt_d_w2s_err"]], 2], 16], 3]]],
                ['if', ['==', want_stats, 0], [tailcall, "rt_w2s_iso_mk_pair", esym, msg]],
                [
                    'let*',
                    [
                        [el0, i64, ['-', [call, "rt_w2s_now_ns"], t0]],
                        [el, i64, ['if', ['<', el0, 0], 0, el0]],
                        [nv, val, ['call-rt', "rt_u64_to_val", el]],
                        [vp, i64, [call, "rt_alloc", 56]],
                        [vpp, ptr, ['i64->ptr', vp]]
                    ],
                    [store, i64, vpp, 0, 14440],
                    [store, i64, vpp, 8, 5],
                    [storex, val, vpp, 0, 8, 16, esym],
                    [storex, val, vpp, 1, 8, 16, msg],
                    [storex, val, vpp, 2, 8, 16, ['i64->val', 0]],
                    [storex, val, vpp, 3, 8, 16, ['i64->val', 0]],
                    [storex, val, vpp, 4, 8, 16, nv],
                    [ret, ['i64->val', ['or', vp, 5]]]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_sb_common",
            [[argc, i64], [argv, ptr], [want_stats, i64]],
            '->',
            [val],
            [
                'if',
                ['!=', argc, 6],
                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_sb_arity"]], [ret, [nil]]]
            ],
            [
                'if',
                ['!=', ['tc-load', sandbox], 0],
                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_sb_nested"]], [ret, [nil]]]
            ],
            [
                'let*',
                [
                    [av, i64, ['ptr->i64', argv]],
                    [t0, i64, ['if', ['!=', want_stats, 0], [call, "rt_w2s_now_ns"], 0]],
                    [forms, val, [loadx, val, ['i64->ptr', av], 0, 8, 0]],
                    [fn_name, val, [loadx, val, ['i64->ptr', av], 1, 8, 0]],
                    [fn_args, val, [loadx, val, ['i64->ptr', av], 2, 8, 0]],
                    [caps, val, [loadx, val, ['i64->ptr', av], 3, 8, 0]],
                    [mem_v, val, [loadx, val, ['i64->ptr', av], 4, 8, 0]],
                    [steps_v, val, [loadx, val, ['i64->ptr', av], 5, 8, 0]],
                    [mw, i64, ['val->i64', mem_v]],
                    [sw, i64, ['val->i64', steps_v]]
                ],
                [
                    'if',
                    ['!=', ['and', mw, 7], 0],
                    [ret, [call, "rt_w2s_sb_early_err", [data, "rt_d_msg_not_num"], want_stats, t0]]
                ],
                [
                    'if',
                    ['<=', mw, 0],
                    [ret, [call, "rt_w2s_sb_early_err", [data, "rt_d_w2s_msg_sb_lim"], want_stats, t0]]
                ],
                [
                    'if',
                    ['!=', ['and', sw, 7], 0],
                    [ret, [call, "rt_w2s_sb_early_err", [data, "rt_d_msg_not_num"], want_stats, t0]]
                ],
                [
                    'if',
                    ['<=', sw, 0],
                    [ret, [call, "rt_w2s_sb_early_err", [data, "rt_d_w2s_msg_sb_lim"], want_stats, t0]]
                ],
                [
                    'if',
                    ['!=', ['and', ['val->i64', fn_name], 7], 2],
                    [ret, [call, "rt_w2s_sb_early_err", [data, "rt_d_msg_not_str"], want_stats, t0]]
                ],
                [
                    'if',
                    ['!=', [call, "rt_w2s_str_has_nul", fn_name], 0],
                    [ret, [call, "rt_w2s_sb_early_err", [data, "rt_d_w1s_io"], want_stats, t0]]
                ],
                [
                    'let',
                    [[mem_b0, i64, [sar, mw, 3]], [steps0, i64, [sar, sw, 3]]],
                    [
                        'let*',
                        [
                            [mem_bytes, i64, ['if', ['>', mem_b0, 67108864], 67108864, mem_b0]],
                            [max_steps, i64, ['if', ['>', steps0, 1000000000], 1000000000, steps0]],
                            [caps_mask, i64, [call, "rt_sb_parse_caps", caps]],
                            [tc, i64, ['tc-load', base]],
                            [saved_jrs, i64, [load, i64, ['i64->ptr', ['+', tc, 280]], 0]],
                            [saved_jre, i64, [load, i64, ['i64->ptr', ['+', tc, 288]], 0]],
                            [saved_exp, i64, [load, i64, ['i64->ptr', ['+', tc, 296]], 0]],
                            [saved_ini, i64, [load, i64, ['i64->ptr', ['+', tc, 304]], 0]],
                            [saved_480, i64, [load, i64, ['i64->ptr', ['+', tc, 480]], 0]],
                            [saved_488, i64, [load, i64, ['i64->ptr', ['+', tc, 488]], 0]],
                            [saved_chain, i64, [load, i64, ['i64->ptr', ['+', tc, 400]], 0]],
                            [saved_stash, val, ['tc-load', 'root-stash']],
                            [stats_i, i64, ['ptr->i64', [alloca, 96]]],
                            [sb_stk, i64, [sys, mmap, 0, 16777216, 3, 16418, -1, 0]]
                        ],
                        [
                            'if',
                            ['or', ['<=', sb_stk, 0], ['u>', sb_stk, -4096]],
                            [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_jit_oom"]], [ret, [nil]]]
                        ],
                        [
                            'if',
                            ['<', [sys, mprotect, sb_stk, 65536, 0], 0],
                            [
                                progn,
                                ['sys-void', munmap, sb_stk, 16777216],
                                ['call-void', "rt_fatal_str", [data, "rt_d_w2s_msg_jit_oom"]],
                                [ret, [nil]]
                            ]
                        ],
                        ['tc-store', 'root-stash', [nil]],
                        ['tc-store', 'sb-stack-limit', ['+', sb_stk, 131072]],
                        [memset, ['i64->ptr', stats_i], 0, 96],
                        [store, i64, ['i64->ptr', stats_i], 48, want_stats],
                        [store, i64, ['i64->ptr', stats_i], 56, max_steps],
                        [store, i64, ['i64->ptr', stats_i], 64, mem_bytes],
                        [store, i64, ['i64->ptr', stats_i], 72, caps_mask],
                        [
                            'let*',
                            [[req_p, i64, [call, "rt_alloc", 48]], [req_pp, ptr, ['i64->ptr', req_p]]],
                            [store, i64, req_pp, 0, 12392],
                            [store, i64, req_pp, 8, 4],
                            [storex, val, req_pp, 0, 8, 16, forms],
                            [storex, val, req_pp, 1, 8, 16, fn_name],
                            [storex, val, req_pp, 2, 8, 16, fn_args],
                            [storex, val, req_pp, 3, 8, 16, caps],
                            [
                                'let*',
                                [[req, val, ['i64->val', ['or', req_p, 5]]], [rav, ptr, [alloca, 16]]],
                                [store, val, rav, 0, req],
                                [store, i64, rav, 8, stats_i],
                                [
                                    'let',
                                    [
                                        [
                                            res_pair,
                                            val,
                                            [
                                                'call-rt',
                                                "rt_jit_invoke_tramp",
                                                ['sym-addr', "rt_w2s_sb_runner"],
                                                2,
                                                ['ptr->i64', rav],
                                                1,
                                                max_steps,
                                                mem_bytes,
                                                caps_mask
                                            ]
                                        ]
                                    ],
                                    ['tc-store', 'sb-stack-limit', 0],
                                    ['sys-void', munmap, sb_stk, 16777216],
                                    [
                                        'if',
                                        ['and', ['!=', want_stats, 0], ['==', [load, i64, ['i64->ptr', stats_i], 16], 0]],
                                        ['call-void', "rt_w2s_capture_sb_stats", stats_i]
                                    ],
                                    [
                                        'let*',
                                        [
                                            [rp, ptr, ['i64->ptr', ['-', ['val->i64', res_pair], 5]]],
                                            [tag_s, val, [load, val, rp, 16]],
                                            [payload, val, [load, val, rp, 24]],
                                            [ev_pl, val, [call, "rt_w2s_cleanup_jit_chain", saved_chain, payload]]
                                        ],
                                        [store, i64, ['i64->ptr', ['+', tc, 280]], 0, saved_jrs],
                                        [store, i64, ['i64->ptr', ['+', tc, 288]], 0, saved_jre],
                                        [store, i64, ['i64->ptr', ['+', tc, 296]], 0, saved_exp],
                                        [store, i64, ['i64->ptr', ['+', tc, 304]], 0, saved_ini],
                                        [store, i64, ['i64->ptr', ['+', tc, 480]], 0, saved_480],
                                        [store, i64, ['i64->ptr', ['+', tc, 488]], 0, saved_488],
                                        [store, i64, ['i64->ptr', ['+', tc, 400]], 0, saved_chain],
                                        [store, i64, ['i64->ptr', ['+', tc, 424]], 0, 0],
                                        ['tc-store', 'root-stash', saved_stash],
                                        ['if', ['==', want_stats, 0], [tailcall, "rt_w2s_iso_mk_pair", tag_s, ev_pl]],
                                        [
                                            'let*',
                                            [
                                                [sv, val, ['call-rt', "rt_u64_to_val", [load, i64, ['i64->ptr', stats_i], 24]]],
                                                [mv, val, ['call-rt', "rt_u64_to_val", [load, i64, ['i64->ptr', stats_i], 32]]],
                                                [nv, val, ['call-rt', "rt_u64_to_val", [load, i64, ['i64->ptr', stats_i], 40]]],
                                                [vp, i64, [call, "rt_alloc", 56]],
                                                [vpp, ptr, ['i64->ptr', vp]]
                                            ],
                                            [store, i64, vpp, 0, 14440],
                                            [store, i64, vpp, 8, 5],
                                            [storex, val, vpp, 0, 8, 16, tag_s],
                                            [storex, val, vpp, 1, 8, 16, ev_pl],
                                            [storex, val, vpp, 2, 8, 16, sv],
                                            [storex, val, vpp, 3, 8, 16, mv],
                                            [storex, val, vpp, 4, 8, 16, nv],
                                            [ret, ['i64->val', ['or', vp, 5]]]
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
            "rt_b_xa_jit_sandbox",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            [tailcall, "rt_w2s_sb_common", argc, argv, 0]
        ],
        [
            routine,
            "rt_b_xa_jit_sandbox_stats",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            [tailcall, "rt_w2s_sb_common", argc, argv, 1]
        ]
    ].

%% Returns Wave 2 Sandbox self-contained bounded binary IPC codec (encode/decode over cursor structs)
%% used to serialize requests and replies across the isolated sandbox pipe.
xa_air_rt_w2s_iso_codec_routines() ->
    [
        [
            routine,
            "rt_w2s_iso_enc_u8",
            [[cur_ptr, i64], [b, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[cp, ptr, ['i64->ptr', cur_ptr]], [p, i64, [load, i64, cp, 0]], [e, i64, [load, i64, cp, 8]]],
                ['if', ['u>=', p, e], [ret, -1]],
                [store, i8, ['i64->ptr', p], 0, [trunc, i8, b]],
                [store, i64, cp, 0, ['+', p, 1]],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_enc_u32",
            [[cur_ptr, i64], [v, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[cp, ptr, ['i64->ptr', cur_ptr]], [p, i64, [load, i64, cp, 0]], [e, i64, [load, i64, cp, 8]]],
                ['if', ['u>', ['+', p, 4], e], [ret, -1]],
                [store, i32, ['i64->ptr', p], 0, [trunc, i32, v]],
                [store, i64, cp, 0, ['+', p, 4]],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_enc_i64",
            [[cur_ptr, i64], [v, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[cp, ptr, ['i64->ptr', cur_ptr]], [p, i64, [load, i64, cp, 0]], [e, i64, [load, i64, cp, 8]]],
                ['if', ['u>', ['+', p, 8], e], [ret, -1]],
                [store, i64, ['i64->ptr', p], 0, v],
                [store, i64, cp, 0, ['+', p, 8]],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_enc_bytes",
            [[cur_ptr, i64], [src, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<', n, 0], [ret, -1]],
            [
                'let*',
                [[cp, ptr, ['i64->ptr', cur_ptr]], [p, i64, [load, i64, cp, 0]], [e, i64, [load, i64, cp, 8]]],
                ['if', ['u>', n, ['-', e, p]], [ret, -1]],
                ['if', ['>', n, 0], [memcpy, ['i64->ptr', p], ['i64->ptr', src], n]],
                [store, i64, cp, 0, ['+', p, n]],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_count_hnode",
            [[hn, val], [d, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['>', d, 64], [ret, -1]],
            [
                'let*',
                [
                    [op, ptr, ['i64->ptr', ['-', ['val->i64', hn], 5]]],
                    [totb, i64, [shr, [load, i64, op, 0], 8]],
                    [nslots, i64, [shr, ['-', totb, 16], 3]],
                    [cnt, i64, 0],
                    [i, i64, 0]
                ],
                [
                    while,
                    ['<', i, nslots],
                    [
                        'let*',
                        [[el, val, [loadx, val, op, i, 8, 16]], [ew, i64, ['val->i64', el]]],
                        [
                            'if',
                            ['==', ['and', ew, 7], 1],
                            ['set!', cnt, ['+', cnt, 1]],
                            [
                                'if',
                                ['==', ['and', ew, 7], 5],
                                [
                                    'let',
                                    [[sub, i64, [call, "rt_w2s_iso_count_hnode", el, ['+', d, 1]]]],
                                    ['if', ['<', sub, 0], [ret, -1]],
                                    ['set!', cnt, ['+', cnt, sub]]
                                ]
                            ]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, cnt]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_enc_hnode",
            [[cur_ptr, i64], [hn, val], [d, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['>', d, 64], [ret, -1]],
            [
                'let*',
                [
                    [op, ptr, ['i64->ptr', ['-', ['val->i64', hn], 5]]],
                    [totb, i64, [shr, [load, i64, op, 0], 8]],
                    [nslots, i64, [shr, ['-', totb, 16], 3]],
                    [i, i64, 0]
                ],
                [
                    while,
                    ['<', i, nslots],
                    [
                        'let*',
                        [[el, val, [loadx, val, op, i, 8, 16]], [ew, i64, ['val->i64', el]]],
                        [
                            'if',
                            ['==', ['and', ew, 7], 1],
                            [
                                'let*',
                                [[pp, ptr, ['i64->ptr', ['-', ew, 1]]], [k, val, [load, val, pp, 8]], [v, val, [load, val, pp, 16]]],
                                ['if', ['<', [call, "rt_w2s_iso_enc_val", cur_ptr, k, ['+', d, 1]], 0], [ret, -1]],
                                ['if', ['<', [call, "rt_w2s_iso_enc_val", cur_ptr, v, ['+', d, 1]], 0], [ret, -1]]
                            ],
                            [
                                'if',
                                ['==', ['and', ew, 7], 5],
                                ['if', ['<', [call, "rt_w2s_iso_enc_hnode", cur_ptr, el, ['+', d, 1]], 0], [ret, -1]]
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
            "rt_w2s_iso_enc_val",
            [[cur_ptr, i64], [v, val], [d, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['>', d, 256], [ret, -1]],
            [
                'let*',
                [[w, i64, ['val->i64', v]], [tg, i64, ['and', w, 7]]],
                ['if', ['==', w, 7], [tailcall, "rt_w2s_iso_enc_u8", cur_ptr, 0]],
                [
                    'if',
                    ['==', tg, 0],
                    [
                        progn,
                        ['if', ['<', [call, "rt_w2s_iso_enc_u8", cur_ptr, 1], 0], [ret, -1]],
                        [tailcall, "rt_w2s_iso_enc_i64", cur_ptr, [sar, w, 3]]
                    ]
                ],
                [
                    'if',
                    ['==', tg, 2],
                    [
                        'let*',
                        [[so, i64, ['-', w, 2]], [slen, i64, [load, i64, ['i64->ptr', so], 8]]],
                        ['if', ['or', ['<', slen, 0], ['u>', slen, 4194304]], [ret, -1]],
                        ['if', ['<', [call, "rt_w2s_iso_enc_u8", cur_ptr, 3], 0], [ret, -1]],
                        ['if', ['<', [call, "rt_w2s_iso_enc_u32", cur_ptr, slen], 0], [ret, -1]],
                        [tailcall, "rt_w2s_iso_enc_bytes", cur_ptr, ['+', so, 16], slen]
                    ]
                ],
                [
                    'if',
                    ['==', tg, 3],
                    [
                        'let*',
                        [
                            [sv, val, [load, val, ['i64->ptr', ['-', w, 3]], 8]],
                            [so, i64, ['-', ['val->i64', sv], 2]],
                            [slen, i64, [load, i64, ['i64->ptr', so], 8]]
                        ],
                        ['if', ['or', ['<', slen, 0], ['u>', slen, 4096]], [ret, -1]],
                        ['if', ['<', [call, "rt_w2s_iso_enc_u8", cur_ptr, 4], 0], [ret, -1]],
                        ['if', ['<', [call, "rt_w2s_iso_enc_u32", cur_ptr, slen], 0], [ret, -1]],
                        [tailcall, "rt_w2s_iso_enc_bytes", cur_ptr, ['+', so, 16], slen]
                    ]
                ],
                [
                    'if',
                    ['==', tg, 6],
                    [
                        'let*',
                        [
                            [bo, i64, ['-', w, 6]],
                            [sign, i64, [load, i64, ['i64->ptr', bo], 8]],
                            [nl, i64, [load, i64, ['i64->ptr', bo], 16]]
                        ],
                        ['if', ['or', ['<=', nl, 0], ['u>', nl, 65536]], [ret, -1]],
                        ['if', ['<', [call, "rt_w2s_iso_enc_u8", cur_ptr, 2], 0], [ret, -1]],
                        ['if', ['<', [call, "rt_w2s_iso_enc_i64", cur_ptr, sign], 0], [ret, -1]],
                        ['if', ['<', [call, "rt_w2s_iso_enc_u32", cur_ptr, nl], 0], [ret, -1]],
                        [tailcall, "rt_w2s_iso_enc_bytes", cur_ptr, ['+', bo, 24], [shl, nl, 2]]
                    ]
                ],
                [
                    'if',
                    ['==', tg, 1],
                    [
                        'let',
                        [[cur, val, v], [n_el, i64, 0]],
                        [
                            while,
                            ['==', ['and', ['val->i64', cur], 7], 1],
                            ['set!', n_el, ['+', n_el, 1]],
                            ['if', ['>', n_el, 65536], [ret, -1]],
                            ['if', ['<', [call, "rt_w2s_iso_enc_u8", cur_ptr, 5], 0], [ret, -1]],
                            [
                                'let',
                                [[hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]]],
                                ['if', ['<', [call, "rt_w2s_iso_enc_val", cur_ptr, hd, ['+', d, 1]], 0], [ret, -1]]
                            ],
                            ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                        ],
                        [tailcall, "rt_w2s_iso_enc_val", cur_ptr, cur, ['+', d, 1]]
                    ]
                ],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let*',
                        [
                            [obj, i64, ['-', w, 5]],
                            [hdr, i64, [load, i64, ['i64->ptr', obj], 0]],
                            [sub, i64, ['and', hdr, 248]]
                        ],
                        [
                            'if',
                            ['==', sub, 216],
                            [
                                progn,
                                ['if', ['<', [call, "rt_w2s_iso_enc_u8", cur_ptr, 11], 0], [ret, -1]],
                                [tailcall, "rt_w2s_iso_enc_i64", cur_ptr, [load, i64, ['i64->ptr', obj], 8]]
                            ]
                        ],
                        [
                            'if',
                            ['or', ['==', sub, 120], ['==', sub, 152]],
                            [
                                'let*',
                                [
                                    [totb, i64, [shr, hdr, 8]],
                                    [nf, i64, [shr, ['-', totb, 16], 3]],
                                    [tcode, i64, ['if', ['==', sub, 120], 13, 14]],
                                    [tval, val, [load, val, ['i64->ptr', obj], 8]]
                                ],
                                ['if', ['or', ['<', nf, 0], ['u>', nf, 65536]], [ret, -1]],
                                ['if', ['<', [call, "rt_w2s_iso_enc_u8", cur_ptr, tcode], 0], [ret, -1]],
                                ['if', ['<', [call, "rt_w2s_iso_enc_u32", cur_ptr, nf], 0], [ret, -1]],
                                ['if', ['<', [call, "rt_w2s_iso_enc_val", cur_ptr, tval, ['+', d, 1]], 0], [ret, -1]],
                                [tailcall, "rt_w2s_iso_enc_bytes", cur_ptr, ['+', obj, 16], [shl, nf, 3]]
                            ]
                        ],
                        [
                            'if',
                            ['==', sub, 104],
                            [
                                'let',
                                [[n, i64, [load, i64, ['i64->ptr', obj], 8]], [i, i64, 0]],
                                ['if', ['or', ['<', n, 0], ['u>', n, 65536]], [ret, -1]],
                                ['if', ['<', [call, "rt_w2s_iso_enc_u8", cur_ptr, 6], 0], [ret, -1]],
                                ['if', ['<', [call, "rt_w2s_iso_enc_u32", cur_ptr, n], 0], [ret, -1]],
                                [
                                    while,
                                    ['<', i, n],
                                    [
                                        'let',
                                        [[el, val, [loadx, val, ['i64->ptr', obj], i, 8, 16]]],
                                        ['if', ['<', [call, "rt_w2s_iso_enc_val", cur_ptr, el, ['+', d, 1]], 0], [ret, -1]]
                                    ],
                                    ['set!', i, ['+', i, 1]]
                                ],
                                [ret, 0]
                            ]
                        ],
                        [
                            'if',
                            ['==', sub, 168],
                            [
                                'let',
                                [[root, val, [load, val, ['i64->ptr', obj], 16]]],
                                ['if', ['<', [call, "rt_w2s_iso_enc_u8", cur_ptr, 7], 0], [ret, -1]],
                                ['if', ['==', ['val->i64', root], 7], [tailcall, "rt_w2s_iso_enc_u32", cur_ptr, 0]],
                                [
                                    'let',
                                    [[cnt, i64, [call, "rt_w2s_iso_count_hnode", root, 0]]],
                                    ['if', ['<', cnt, 0], [ret, -1]],
                                    ['if', ['<', [call, "rt_w2s_iso_enc_u32", cur_ptr, cnt], 0], [ret, -1]],
                                    [tailcall, "rt_w2s_iso_enc_hnode", cur_ptr, root, 0]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['or', ['==', sub, 136], ['==', sub, 56]],
                            [
                                'let',
                                [[n, i64, [load, i64, ['i64->ptr', obj], 8]], [tcode, i64, ['if', ['==', sub, 136], 12, 21]]],
                                ['if', ['or', ['<', n, 0], ['u>', n, 524288]], [ret, -1]],
                                ['if', ['<', [call, "rt_w2s_iso_enc_u8", cur_ptr, tcode], 0], [ret, -1]],
                                ['if', ['<', [call, "rt_w2s_iso_enc_u32", cur_ptr, n], 0], [ret, -1]],
                                [tailcall, "rt_w2s_iso_enc_bytes", cur_ptr, ['+', obj, 16], [shl, n, 3]]
                            ]
                        ],
                        [
                            'if',
                            ['or', ['==', sub, 88], ['==', sub, 184]],
                            [
                                'let',
                                [[n, i64, [load, i64, ['i64->ptr', obj], 8]], [tcode, i64, ['if', ['==', sub, 88], 16, 17]]],
                                ['if', ['or', ['<', n, 0], ['u>', n, 1048576]], [ret, -1]],
                                ['if', ['<', [call, "rt_w2s_iso_enc_u8", cur_ptr, tcode], 0], [ret, -1]],
                                ['if', ['<', [call, "rt_w2s_iso_enc_u32", cur_ptr, n], 0], [ret, -1]],
                                [tailcall, "rt_w2s_iso_enc_bytes", cur_ptr, ['+', obj, 16], [shl, n, 2]]
                            ]
                        ],
                        [
                            'if',
                            ['==', sub, 248],
                            [
                                'let',
                                [[n, i64, [load, i64, ['i64->ptr', obj], 8]]],
                                ['if', ['or', ['<', n, 0], ['u>', n, 4194304]], [ret, -1]],
                                ['if', ['<', [call, "rt_w2s_iso_enc_u8", cur_ptr, 18], 0], [ret, -1]],
                                ['if', ['<', [call, "rt_w2s_iso_enc_u32", cur_ptr, n], 0], [ret, -1]],
                                [tailcall, "rt_w2s_iso_enc_bytes", cur_ptr, ['+', obj, 16], n]
                            ]
                        ],
                        [
                            'if',
                            ['==', sub, 200],
                            [
                                'let*',
                                [
                                    [bk, val, [load, val, ['i64->ptr', obj], 8]],
                                    [off, i64, [load, i64, ['i64->ptr', obj], 16]],
                                    [slen, i64, [load, i64, ['i64->ptr', obj], 24]],
                                    [bko, i64, ['-', ['val->i64', bk], 2]]
                                ],
                                ['if', ['or', ['<', slen, 0], ['u>', slen, 4194304]], [ret, -1]],
                                ['if', ['<', [call, "rt_w2s_iso_enc_u8", cur_ptr, 3], 0], [ret, -1]],
                                ['if', ['<', [call, "rt_w2s_iso_enc_u32", cur_ptr, slen], 0], [ret, -1]],
                                [tailcall, "rt_w2s_iso_enc_bytes", cur_ptr, ['+', bko, 16, off], slen]
                            ]
                        ]
                    ]
                ],
                [ret, -1]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_encode_into",
            [[v, val], [buf, i64], [max_len, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[cp, ptr, [alloca, 16]]],
                [store, i64, cp, 0, buf],
                [store, i64, cp, 8, ['+', buf, max_len]],
                ['if', ['<', [call, "rt_w2s_iso_enc_val", ['ptr->i64', cp], v, 0], 0], [ret, -1]],
                [ret, ['-', [load, i64, cp, 0], buf]]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_dec_u8",
            [[cur_ptr, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[cp, ptr, ['i64->ptr', cur_ptr]], [p, i64, [load, i64, cp, 0]], [e, i64, [load, i64, cp, 8]]],
                ['if', ['u>=', p, e], [progn, [store, i64, cp, 16, 0], [ret, 0]]],
                [
                    'let',
                    [[b, i64, [zext, i64, [load, i8, ['i64->ptr', p], 0]]]],
                    [store, i64, cp, 0, ['+', p, 1]],
                    [ret, b]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_dec_u32",
            [[cur_ptr, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[cp, ptr, ['i64->ptr', cur_ptr]], [p, i64, [load, i64, cp, 0]], [e, i64, [load, i64, cp, 8]]],
                ['if', ['u>', ['+', p, 4], e], [progn, [store, i64, cp, 16, 0], [ret, 0]]],
                [
                    'let',
                    [[v, i64, [zext, i64, [load, i32, ['i64->ptr', p], 0]]]],
                    [store, i64, cp, 0, ['+', p, 4]],
                    [ret, v]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_dec_i64",
            [[cur_ptr, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[cp, ptr, ['i64->ptr', cur_ptr]], [p, i64, [load, i64, cp, 0]], [e, i64, [load, i64, cp, 8]]],
                ['if', ['u>', ['+', p, 8], e], [progn, [store, i64, cp, 16, 0], [ret, 0]]],
                ['let', [[v, i64, [load, i64, ['i64->ptr', p], 0]]], [store, i64, cp, 0, ['+', p, 8]], [ret, v]]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_dec_val",
            [[cur_ptr, i64], [d, i64]],
            '->',
            [val],
            [
                'let',
                [[cp0, ptr, ['i64->ptr', cur_ptr]]],
                ['if', ['==', [load, i64, cp0, 16], 0], [ret, [nil]]],
                ['if', ['>', d, 256], [progn, [store, i64, cp0, 16, 0], [ret, [nil]]]],
                [
                    'let',
                    [[tag, i64, [call, "rt_w2s_iso_dec_u8", cur_ptr]]],
                    ['if', ['==', [load, i64, ['i64->ptr', cur_ptr], 16], 0], [ret, [nil]]],
                    ['if', ['==', tag, 0], [ret, [nil]]],
                    [
                        'if',
                        ['==', tag, 1],
                        [
                            'let',
                            [[x, i64, [call, "rt_w2s_iso_dec_i64", cur_ptr]]],
                            ['if', ['==', [load, i64, ['i64->ptr', cur_ptr], 16], 0], [ret, [nil]]],
                            [
                                'if',
                                ['!=', [sar, [shl, x, 3], 3], x],
                                [progn, [store, i64, ['i64->ptr', cur_ptr], 16, 0], [ret, [nil]]]
                            ],
                            [ret, ['i64->val', [shl, x, 3]]]
                        ]
                    ],
                    [
                        'if',
                        ['==', tag, 11],
                        [
                            'let',
                            [[bits, i64, [call, "rt_w2s_iso_dec_i64", cur_ptr]]],
                            ['if', ['==', [load, i64, ['i64->ptr', cur_ptr], 16], 0], [ret, [nil]]],
                            [
                                'let*',
                                [[p, i64, [call, "rt_alloc", 16]], [pp, ptr, ['i64->ptr', p]]],
                                [store, i64, pp, 0, 4312],
                                [store, i64, pp, 8, bits],
                                [ret, ['i64->val', ['or', p, 5]]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['or', ['==', tag, 13], ['==', tag, 14]],
                        [
                            'let*',
                            [[nf, i64, [call, "rt_w2s_iso_dec_u32", cur_ptr]], [sub, i64, ['if', ['==', tag, 13], 120, 152]]],
                            [
                                'if',
                                ['or', ['==', [load, i64, ['i64->ptr', cur_ptr], 16], 0], ['u>', nf, 65536]],
                                [progn, [store, i64, ['i64->ptr', cur_ptr], 16, 0], [ret, [nil]]]
                            ],
                            [
                                'let',
                                [[tval, val, [call, "rt_w2s_iso_dec_val", cur_ptr, ['+', d, 1]]]],
                                [
                                    'if',
                                    ['or', ['==', [load, i64, ['i64->ptr', cur_ptr], 16], 0], ['!=', ['and', ['val->i64', tval], 7], 3]],
                                    [progn, [store, i64, ['i64->ptr', cur_ptr], 16, 0], [ret, [nil]]]
                                ],
                                [
                                    'let*',
                                    [
                                        [cp, ptr, ['i64->ptr', cur_ptr]],
                                        [p, i64, [load, i64, cp, 0]],
                                        [e, i64, [load, i64, cp, 8]],
                                        [dbytes, i64, [shl, nf, 3]]
                                    ],
                                    [
                                        'if',
                                        ['or', ['u>', dbytes, ['-', e, p]], ['u>', dbytes, 4194304]],
                                        [progn, [store, i64, cp, 16, 0], [ret, [nil]]]
                                    ],
                                    [store, i64, cp, 0, ['+', p, dbytes]],
                                    [
                                        'let*',
                                        [[totb, i64, ['+', 16, dbytes]], [vp, i64, [call, "rt_alloc", totb]]],
                                        [store, i64, ['i64->ptr', vp], 0, ['or', [shl, totb, 8], sub]],
                                        [store, val, ['i64->ptr', vp], 8, tval],
                                        ['if', ['>', dbytes, 0], [memcpy, ['i64->ptr', ['+', vp, 16]], ['i64->ptr', p], dbytes]],
                                        [ret, ['i64->val', ['or', vp, 5]]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', tag, 3],
                        [
                            'let*',
                            [
                                [slen, i64, [call, "rt_w2s_iso_dec_u32", cur_ptr]],
                                [cp, ptr, ['i64->ptr', cur_ptr]],
                                [p, i64, [load, i64, cp, 0]],
                                [e, i64, [load, i64, cp, 8]]
                            ],
                            [
                                'if',
                                ['or', ['==', [load, i64, cp, 16], 0], ['u>', slen, ['-', e, p]], ['u>', slen, 4194304]],
                                [progn, [store, i64, cp, 16, 0], [ret, [nil]]]
                            ],
                            [store, i64, cp, 0, ['+', p, slen]],
                            [ret, [call, "rt_w2s_str_from_buf", p, slen]]
                        ]
                    ],
                    [
                        'if',
                        ['==', tag, 4],
                        [
                            'let*',
                            [
                                [slen, i64, [call, "rt_w2s_iso_dec_u32", cur_ptr]],
                                [cp, ptr, ['i64->ptr', cur_ptr]],
                                [p, i64, [load, i64, cp, 0]],
                                [e, i64, [load, i64, cp, 8]]
                            ],
                            [
                                'if',
                                ['or', ['==', [load, i64, cp, 16], 0], ['u>', slen, ['-', e, p]], ['u>', slen, 4096]],
                                [progn, [store, i64, cp, 16, 0], [ret, [nil]]]
                            ],
                            [
                                'let',
                                [[k, i64, 0]],
                                [
                                    while,
                                    ['<', k, slen],
                                    [
                                        'if',
                                        ['==', [zext, i64, [load, i8, ['i64->ptr', p], k]], 0],
                                        [progn, [store, i64, cp, 16, 0], [ret, [nil]]]
                                    ],
                                    ['set!', k, ['+', k, 1]]
                                ]
                            ],
                            [store, i64, cp, 0, ['+', p, slen]],
                            [ret, [call, "rt_intern_buf", p, slen]]
                        ]
                    ],
                    [
                        'if',
                        ['==', tag, 2],
                        [
                            'let*',
                            [
                                [sign, i64, [call, "rt_w2s_iso_dec_i64", cur_ptr]],
                                [nl, i64, [call, "rt_w2s_iso_dec_u32", cur_ptr]],
                                [cp, ptr, ['i64->ptr', cur_ptr]],
                                [p, i64, [load, i64, cp, 0]],
                                [e, i64, [load, i64, cp, 8]],
                                [nbytes, i64, [shl, nl, 2]]
                            ],
                            [
                                'if',
                                [
                                    'or',
                                    ['==', [load, i64, cp, 16], 0],
                                    ['and', ['!=', sign, 1], ['!=', sign, -1]],
                                    ['<=', nl, 0],
                                    ['u>', nl, 65536],
                                    ['u>', nbytes, ['-', e, p]]
                                ],
                                [progn, [store, i64, cp, 16, 0], [ret, [nil]]]
                            ],
                            [
                                'if',
                                ['==', [zext, i64, [load, i32, ['i64->ptr', p], ['*', ['-', nl, 1], 4]]], 0],
                                [progn, [store, i64, cp, 16, 0], [ret, [nil]]]
                            ],
                            [store, i64, cp, 0, ['+', p, nbytes]],
                            [
                                'let*',
                                [
                                    [totb, i64, ['and', ['+', 24, nbytes, 7], -8]],
                                    [bp, i64, [call, "rt_alloc", totb]],
                                    [bpp, ptr, ['i64->ptr', bp]]
                                ],
                                [store, i64, bpp, 0, ['or', [shl, totb, 8], 48]],
                                [store, i64, bpp, 8, sign],
                                [store, i64, bpp, 16, nl],
                                [store, i64, bpp, ['-', totb, 8], 0],
                                [memcpy, ['i64->ptr', ['+', bp, 24]], ['i64->ptr', p], nbytes],
                                [ret, [call, "rt_big_norm", ['i64->val', ['or', bp, 6]]]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', tag, 5],
                        [
                            'let',
                            [[rev, val, [nil]], [cnt, i64, 0]],
                            [
                                while,
                                ['==', 1, 1],
                                ['set!', cnt, ['+', cnt, 1]],
                                ['if', ['>', cnt, 65536], [progn, [store, i64, ['i64->ptr', cur_ptr], 16, 0], [ret, [nil]]]],
                                [
                                    'let',
                                    [[hd, val, [call, "rt_w2s_iso_dec_val", cur_ptr, ['+', d, 1]]]],
                                    ['if', ['==', [load, i64, ['i64->ptr', cur_ptr], 16], 0], [ret, [nil]]],
                                    ['set!', rev, [call, "rt_b_cons", hd, rev]]
                                ],
                                [
                                    'let*',
                                    [[cp, ptr, ['i64->ptr', cur_ptr]], [p, i64, [load, i64, cp, 0]], [e, i64, [load, i64, cp, 8]]],
                                    ['if', ['u>=', p, e], [progn, [store, i64, cp, 16, 0], [ret, [nil]]]],
                                    ['if', ['!=', [zext, i64, [load, i8, ['i64->ptr', p], 0]], 5], [break]],
                                    [store, i64, cp, 0, ['+', p, 1]]
                                ]
                            ],
                            [
                                'let',
                                [[acc, val, [call, "rt_w2s_iso_dec_val", cur_ptr, ['+', d, 1]]]],
                                ['if', ['==', [load, i64, ['i64->ptr', cur_ptr], 16], 0], [ret, [nil]]],
                                [
                                    while,
                                    ['==', ['and', ['val->i64', rev], 7], 1],
                                    [
                                        'let',
                                        [
                                            [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', rev], 1]], 8]],
                                            [tl, val, [load, val, ['i64->ptr', ['-', ['val->i64', rev], 1]], 16]]
                                        ],
                                        ['set!', rev, tl],
                                        ['set!', acc, [call, "rt_b_cons", hd, acc]]
                                    ]
                                ],
                                [ret, acc]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', tag, 6],
                        [
                            'let',
                            [[n, i64, [call, "rt_w2s_iso_dec_u32", cur_ptr]]],
                            [
                                'if',
                                ['or', ['==', [load, i64, ['i64->ptr', cur_ptr], 16], 0], ['u>', n, 65536]],
                                [progn, [store, i64, ['i64->ptr', cur_ptr], 16, 0], [ret, [nil]]]
                            ],
                            [
                                'let',
                                [[rev, val, [nil]], [i, i64, 0]],
                                [
                                    while,
                                    ['<', i, n],
                                    [
                                        'let',
                                        [[el, val, [call, "rt_w2s_iso_dec_val", cur_ptr, ['+', d, 1]]]],
                                        ['if', ['==', [load, i64, ['i64->ptr', cur_ptr], 16], 0], [ret, [nil]]],
                                        ['set!', rev, [call, "rt_b_cons", el, rev]]
                                    ],
                                    ['set!', i, ['+', i, 1]]
                                ],
                                [
                                    'let*',
                                    [
                                        [totb, i64, ['+', 16, ['*', n, 8]]],
                                        [vp, i64, [call, "rt_alloc", totb]],
                                        [vpp, ptr, ['i64->ptr', vp]],
                                        [k, i64, ['-', n, 1]]
                                    ],
                                    [store, i64, vpp, 0, ['or', [shl, totb, 8], 104]],
                                    [store, i64, vpp, 8, n],
                                    [
                                        while,
                                        ['>=', k, 0],
                                        [
                                            'let',
                                            [
                                                [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', rev], 1]], 8]],
                                                [tl, val, [load, val, ['i64->ptr', ['-', ['val->i64', rev], 1]], 16]]
                                            ],
                                            ['set!', rev, tl],
                                            [storex, val, vpp, k, 8, 16, hd]
                                        ],
                                        ['set!', k, ['-', k, 1]]
                                    ],
                                    [ret, ['i64->val', ['or', vp, 5]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', tag, 7],
                        [
                            'let',
                            [[cnt, i64, [call, "rt_w2s_iso_dec_u32", cur_ptr]]],
                            [
                                'if',
                                ['or', ['==', [load, i64, ['i64->ptr', cur_ptr], 16], 0], ['u>', cnt, 65536]],
                                [progn, [store, i64, ['i64->ptr', cur_ptr], 16, 0], [ret, [nil]]]
                            ],
                            [
                                'let',
                                [[m, val, ['call-rt', "rt_b_make_map"]], [i, i64, 0]],
                                [
                                    while,
                                    ['<', i, cnt],
                                    [
                                        'let*',
                                        [
                                            [k, val, [call, "rt_w2s_iso_dec_val", cur_ptr, ['+', d, 1]]],
                                            [v, val, [call, "rt_w2s_iso_dec_val", cur_ptr, ['+', d, 1]]]
                                        ],
                                        ['if', ['==', [load, i64, ['i64->ptr', cur_ptr], 16], 0], [ret, [nil]]],
                                        ['set!', m, ['call-rt', "rt_b_map_put", m, k, v]]
                                    ],
                                    ['set!', i, ['+', i, 1]]
                                ],
                                [ret, m]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['or', ['==', tag, 12], ['==', tag, 21], ['==', tag, 16], ['==', tag, 17], ['==', tag, 18]],
                        [
                            'let*',
                            [
                                [n, i64, [call, "rt_w2s_iso_dec_u32", cur_ptr]],
                                [
                                    shift,
                                    i64,
                                    [
                                        'if',
                                        ['or', ['==', tag, 12], ['==', tag, 21]],
                                        3,
                                        ['if', ['or', ['==', tag, 16], ['==', tag, 17]], 2, 0]
                                    ]
                                ],
                                [
                                    sub,
                                    i64,
                                    [
                                        'if',
                                        ['==', tag, 12],
                                        136,
                                        ['if', ['==', tag, 21], 56, ['if', ['==', tag, 16], 88, ['if', ['==', tag, 17], 184, 248]]]
                                    ]
                                ],
                                [nbytes, i64, [shl, n, shift]],
                                [cp, ptr, ['i64->ptr', cur_ptr]],
                                [p, i64, [load, i64, cp, 0]],
                                [e, i64, [load, i64, cp, 8]]
                            ],
                            [
                                'if',
                                ['or', ['==', [load, i64, cp, 16], 0], ['u>', nbytes, ['-', e, p]], ['u>', nbytes, 4194304]],
                                [progn, [store, i64, cp, 16, 0], [ret, [nil]]]
                            ],
                            [store, i64, cp, 0, ['+', p, nbytes]],
                            [
                                'let*',
                                [
                                    [totb, i64, ['and', ['+', 16, nbytes, 7], -8]],
                                    [vp, i64, [call, "rt_alloc", totb]],
                                    [vpp, ptr, ['i64->ptr', vp]]
                                ],
                                [store, i64, vpp, 0, ['or', [shl, totb, 8], sub]],
                                [store, i64, vpp, 8, n],
                                ['if', ['>', totb, 16], [store, i64, vpp, ['-', totb, 8], 0]],
                                ['if', ['>', nbytes, 0], [memcpy, ['i64->ptr', ['+', vp, 16]], ['i64->ptr', p], nbytes]],
                                [ret, ['i64->val', ['or', vp, 5]]]
                            ]
                        ]
                    ],
                    [store, i64, ['i64->ptr', cur_ptr], 16, 0],
                    [ret, [nil]]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_decode_from",
            [[buf, i64], [nbytes, i64], [ok_out, i64]],
            '->',
            [val],
            [
                'let*',
                [[cp, ptr, [alloca, 24]], [cp_i, i64, ['ptr->i64', cp]]],
                [store, i64, cp, 0, buf],
                [store, i64, cp, 8, ['+', buf, nbytes]],
                [store, i64, cp, 16, 1],
                [
                    'let*',
                    [
                        [v, val, [call, "rt_w2s_iso_dec_val", cp_i, 0]],
                        [ok, i64, [load, i64, ['i64->ptr', cp_i], 16]],
                        [endp, i64, [load, i64, ['i64->ptr', cp_i], 0]]
                    ],
                    [
                        'if',
                        ['or', ['==', ok, 0], ['!=', endp, ['+', buf, nbytes]]],
                        [progn, [store, i64, ['i64->ptr', ok_out], 0, 0], [ret, [nil]]]
                    ],
                    [store, i64, ['i64->ptr', ok_out], 0, 1],
                    [ret, v]
                ]
            ]
        ]
    ].

%% Returns Wave 2 Sandbox arch-aware seccomp-BPF filter builder, timed pipe IPC,
%% fork/exec xa-jit-sandbox-isolated, rlimit/prctl lockdown, and rt_sandbox_worker_main.
xa_air_rt_w2s_iso_routines() ->
    [
        [
            routine,
            "rt_w2s_emit_bpf_ins",
            [[buf_i64, i64], [idx, i64], [code, i64], [jt, i64], [jf, i64], [k, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[p, ptr, ['i64->ptr', ['+', buf_i64, ['*', idx, 8]]]]],
                [store, i16, p, 0, [trunc, i16, code]],
                [store, i8, p, 2, [trunc, i8, jt]],
                [store, i8, p, 3, [trunc, i8, jf]],
                [store, i32, p, 4, [trunc, i32, k]]
            ]
        ],
        [
            routine,
            "rt_build_seccomp_bpf",
            [[buf, ptr], [is_a64, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [bi, i64, ['ptr->i64', buf]],
                    [a64, b1, ['!=', is_a64, 0]],
                    [arch_c, i64, ['if', a64, 3221225655, 3221225534]],
                    [nr_rd, i64, ['if', a64, 63, 0]],
                    [nr_wr, i64, ['if', a64, 64, 1]],
                    [nr_mp, i64, ['if', a64, 222, 9]],
                    [nr_pr, i64, ['if', a64, 226, 10]],
                    [nr_mu, i64, ['if', a64, 215, 11]],
                    [nr_ex, i64, ['if', a64, 93, 60]],
                    [nr_eg, i64, ['if', a64, 94, 231]]
                ],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 0, 32, 0, 0, 4],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 1, 21, 0, 32, arch_c],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 2, 32, 0, 0, 0],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 3, 21, 6, 0, nr_rd],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 4, 21, 9, 0, nr_wr],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 5, 21, 12, 0, nr_mp],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 6, 21, 21, 0, nr_pr],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 7, 21, 25, 0, nr_mu],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 8, 21, 24, 0, nr_ex],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 9, 21, 23, 24, nr_eg],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 10, 32, 0, 0, 20],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 11, 21, 0, 22, 0],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 12, 32, 0, 0, 16],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 13, 21, 19, 20, 0],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 14, 32, 0, 0, 20],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 15, 21, 0, 18, 0],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 16, 32, 0, 0, 16],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 17, 21, 15, 16, 1],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 18, 32, 0, 0, 36],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 19, 21, 0, 14, 0],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 20, 32, 0, 0, 32],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 21, 69, 12, 0, 4],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 22, 32, 0, 0, 40],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 23, 69, 0, 10, 32],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 24, 32, 0, 0, 52],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 25, 21, 0, 8, 4294967295],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 26, 32, 0, 0, 48],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 27, 21, 5, 6, 4294967295],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 28, 32, 0, 0, 36],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 29, 21, 0, 4, 0],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 30, 32, 0, 0, 32],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 31, 69, 0, 1, 2],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 32, 69, 1, 0, 4],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 33, 6, 0, 0, 2147418112],
                ['call-void', "rt_w2s_emit_bpf_ins", bi, 34, 6, 0, 0, 2147483648],
                [ret, 35]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_mk_pair",
            [[tag, val], [payload, val]],
            '->',
            [val],
            [
                'let*',
                [[p, i64, [call, "rt_alloc", 32]], [pp, ptr, ['i64->ptr', p]]],
                [store, i64, pp, 0, 8296],
                [store, i64, pp, 8, 2],
                [store, val, pp, 16, tag],
                [store, val, pp, 24, payload],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_mk_err",
            [[msg, val]],
            '->',
            [val],
            [
                'let',
                [[esym, val, [call, "rt_intern_buf", ['+', ['-', ['val->i64', [data, "rt_d_w2s_err"]], 2], 16], 3]]],
                [tailcall, "rt_w2s_iso_mk_pair", esym, msg]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_now_ms",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[ts, ptr, [alloca, 16]], [rc, i64, [sys, clock_gettime, 1, ['ptr->i64', ts]]]],
                ['if', ['<', rc, 0], [ret, 0]],
                [ret, ['+', ['*', [load, i64, ts, 0], 1000], [sdiv, [load, i64, ts, 8], 1000000]]]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_write_timed",
            [[fd, i64], [buf_in, i64], [n_in, i64], [deadline_ms, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [buf, i64, buf_in],
                    ['rem', i64, n_in],
                    [pfd, i64, ['ptr->i64', [alloca, 8]]],
                    [ts, i64, ['ptr->i64', [alloca, 16]]]
                ],
                [
                    while,
                    ['>', 'rem', 0],
                    [
                        'let',
                        [[left_ms, i64, ['-', deadline_ms, [call, "rt_w2s_iso_now_ms"]]]],
                        ['if', ['<=', left_ms, 0], [ret, -2]],
                        [store, i32, ['i64->ptr', pfd], 0, [trunc, i32, fd]],
                        [store, i16, ['i64->ptr', pfd], 4, [trunc, i16, 4]],
                        [store, i16, ['i64->ptr', pfd], 6, [trunc, i16, 0]],
                        [store, i64, ['i64->ptr', ts], 0, [sdiv, left_ms, 1000]],
                        [store, i64, ['i64->ptr', ts], 8, ['*', [srem, left_ms, 1000], 1000000]],
                        [
                            'let',
                            [[prc, i64, [sys, ppoll, pfd, 1, ts, 0, 8]]],
                            ['if', ['==', prc, -4], [continue]],
                            ['if', ['==', prc, 0], [ret, -2]],
                            ['if', ['<', prc, 0], [ret, -1]],
                            [
                                'let',
                                [[rev, i64, ['and', [zext, i64, [load, i16, ['i64->ptr', pfd], 6]], 65535]]],
                                ['if', ['!=', ['and', rev, 56], 0], [ret, -1]],
                                ['if', ['==', ['and', rev, 4], 0], [continue]]
                            ],
                            [
                                'let*',
                                [[chunk, i64, ['if', ['>', 'rem', 4096], 4096, 'rem']], [wrc, i64, [sys, write, fd, buf, chunk]]],
                                ['if', ['or', ['==', wrc, -4], ['==', wrc, -11]], [continue]],
                                ['if', ['<=', wrc, 0], [ret, -1]],
                                ['set!', buf, ['+', buf, wrc]],
                                ['set!', 'rem', ['-', 'rem', wrc]]
                            ]
                        ]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_read_timed",
            [[fd, i64], [buf_in, i64], [n_in, i64], [deadline_ms, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [buf, i64, buf_in],
                    ['rem', i64, n_in],
                    [pfd, i64, ['ptr->i64', [alloca, 8]]],
                    [ts, i64, ['ptr->i64', [alloca, 16]]]
                ],
                [
                    while,
                    ['>', 'rem', 0],
                    [
                        'let',
                        [[left_ms, i64, ['-', deadline_ms, [call, "rt_w2s_iso_now_ms"]]]],
                        ['if', ['<=', left_ms, 0], [ret, -2]],
                        [store, i32, ['i64->ptr', pfd], 0, [trunc, i32, fd]],
                        [store, i16, ['i64->ptr', pfd], 4, [trunc, i16, 1]],
                        [store, i16, ['i64->ptr', pfd], 6, [trunc, i16, 0]],
                        [store, i64, ['i64->ptr', ts], 0, [sdiv, left_ms, 1000]],
                        [store, i64, ['i64->ptr', ts], 8, ['*', [srem, left_ms, 1000], 1000000]],
                        [
                            'let',
                            [[prc, i64, [sys, ppoll, pfd, 1, ts, 0, 8]]],
                            ['if', ['==', prc, -4], [continue]],
                            ['if', ['==', prc, 0], [ret, -2]],
                            ['if', ['<', prc, 0], [ret, -1]],
                            [
                                'let',
                                [[rev, i64, ['and', [zext, i64, [load, i16, ['i64->ptr', pfd], 6]], 65535]]],
                                ['if', ['==', ['and', rev, 1], 0], [ret, -1]]
                            ],
                            [
                                'let',
                                [[rrc, i64, [sys, read, fd, buf, 'rem']]],
                                ['if', ['or', ['==', rrc, -4], ['==', rrc, -11]], [continue]],
                                ['if', ['<=', rrc, 0], [ret, -1]],
                                ['set!', buf, ['+', buf, rrc]],
                                ['set!', 'rem', ['-', 'rem', rrc]]
                            ]
                        ]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_read_exact",
            [[fd, i64], [buf_in, i64], [n_in, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[buf, i64, buf_in], ['rem', i64, n_in]],
                [
                    while,
                    ['>', 'rem', 0],
                    [
                        'let',
                        [[rc, i64, [sys, read, fd, buf, 'rem']]],
                        ['if', ['==', rc, -4], [continue]],
                        ['if', ['<=', rc, 0], [ret, 0]],
                        ['set!', buf, ['+', buf, rc]],
                        ['set!', 'rem', ['-', 'rem', rc]]
                    ]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_write_all_chk",
            [[fd, i64], [buf_in, i64], [n_in, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[buf, i64, buf_in], ['rem', i64, n_in]],
                [
                    while,
                    ['>', 'rem', 0],
                    [
                        'let',
                        [[rc, i64, [sys, write, fd, buf, 'rem']]],
                        ['if', ['==', rc, -4], [continue]],
                        ['if', ['<=', rc, 0], [ret, -1]],
                        ['set!', buf, ['+', buf, rc]],
                        ['set!', 'rem', ['-', 'rem', rc]]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_wait_reap",
            [[pid, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[wst, i64, ['ptr->i64', [alloca, 8]]]],
                [store, i64, ['i64->ptr', wst], 0, 0],
                [while, ['==', [sys, wait4, pid, wst, 0, 0], -4], ['set!', pid, pid]],
                [ret, [zext, i64, [load, i32, ['i64->ptr', wst], 0]]]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_reap_err",
            [[pid, i64]],
            '->',
            [val],
            [
                'let',
                [
                    [wst, i64, ['ptr->i64', [alloca, 8]]],
                    [ts, i64, ['ptr->i64', [alloca, 16]]],
                    [tries, i64, 10],
                    [status, i64, 0],
                    [got, i64, 0]
                ],
                [
                    while,
                    ['>', tries, 0],
                    [store, i64, ['i64->ptr', wst], 0, 0],
                    [
                        'let',
                        [[wrc, i64, [sys, wait4, pid, wst, 1, 0]]],
                        ['if', ['==', wrc, -4], [continue]],
                        [
                            'if',
                            ['>', wrc, 0],
                            [progn, ['set!', status, [zext, i64, [load, i32, ['i64->ptr', wst], 0]]], ['set!', got, 1], [break]]
                        ],
                        ['if', ['<', wrc, 0], [progn, ['set!', got, 1], [break]]]
                    ],
                    ['set!', tries, ['-', tries, 1]],
                    [
                        'if',
                        ['>', tries, 0],
                        [
                            progn,
                            [store, i64, ['i64->ptr', ts], 0, 0],
                            [store, i64, ['i64->ptr', ts], 8, 5000000],
                            ['sys-void', nanosleep, ts, 0]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', got, 0],
                    [progn, ['sys-void', kill, pid, 9], ['set!', status, [call, "rt_w2s_iso_wait_reap", pid]]]
                ],
                [
                    'let',
                    [[sig, i64, ['and', status, 127]]],
                    ['if', ['==', sig, 31], [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_seccomp"]]],
                    ['if', ['==', sig, 24], [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_xcpu"]]],
                    ['if', ['==', sig, 11], [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_segv"]]],
                    [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_term"]]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_move_fd_ge2",
            [[fd_in, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['>=', fd_in, 2], [ret, fd_in]],
            ['let', [[nfd, i64, [sys, fcntl, fd_in, 0, 3]]], [ret, nfd]]
        ],
        [
            routine,
            "rt_w2s_iso_dup3_retry",
            [[oldfd, i64], [newfd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', oldfd, newfd], [ret, 0]],
            [
                while,
                ['==', 1, 1],
                [
                    'let',
                    [[rc, i64, [sys, dup3, oldfd, newfd, 0]]],
                    ['if', ['==', rc, -4], [continue]],
                    ['if', ['<', rc, 0], [ret, -1]],
                    [ret, 0]
                ]
            ],
            [ret, -1]
        ],
        [
            routine,
            "rt_b_xa_jit_sandbox_isolated",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            [
                'let',
                [[sb, i64, ['tc-load', sandbox]]],
                ['if', ['or', ['==', sb, 2], ['==', sb, 1]], [progn, ['call-void', "rt_sb_cap_err"], [ret, [nil]]]]
            ],
            [
                'if',
                ['and', ['!=', argc, 6], ['!=', argc, 7]],
                [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_arity"]]
            ],
            [
                'let*',
                [
                    [av, i64, ['ptr->i64', argv]],
                    [forms, val, [loadx, val, ['i64->ptr', av], 0, 8, 0]],
                    [fn_name, val, [loadx, val, ['i64->ptr', av], 1, 8, 0]],
                    [fn_args, val, [loadx, val, ['i64->ptr', av], 2, 8, 0]],
                    [caps, val, [loadx, val, ['i64->ptr', av], 3, 8, 0]],
                    [mem_v, val, [loadx, val, ['i64->ptr', av], 4, 8, 0]],
                    [steps_v, val, [loadx, val, ['i64->ptr', av], 5, 8, 0]]
                ],
                [
                    'let*',
                    [[fw, i64, ['val->i64', forms]], [ftg, i64, ['and', fw, 7]]],
                    [
                        'if',
                        ['and', ['!=', fw, 7], ['!=', ftg, 1]],
                        [
                            'if',
                            ['or', ['!=', ftg, 2], ['u>', [load, i64, ['i64->ptr', ['-', fw, 2]], 8], 1048576]],
                            [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_forms"]]
                        ]
                    ]
                ],
                [
                    'let',
                    [[fnw, i64, ['val->i64', fn_name]]],
                    ['if', ['!=', ['and', fnw, 7], 2], [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_fn"]]],
                    [
                        'let*',
                        [[fno, i64, ['-', fnw, 2]], [fnlen, i64, [load, i64, ['i64->ptr', fno], 8]], [i, i64, 0]],
                        [
                            'if',
                            ['or', ['<', fnlen, 1], ['>', fnlen, 255]],
                            [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_fn"]]
                        ],
                        [
                            while,
                            ['<', i, fnlen],
                            [
                                'if',
                                ['==', [zext, i64, [load, i8, ['i64->ptr', ['+', fno, 16]], i]], 0],
                                [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_fn"]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ]
                ],
                [
                    'let',
                    [[aw, i64, ['val->i64', fn_args]]],
                    [
                        'if',
                        ['and', ['!=', aw, 7], ['!=', ['and', aw, 7], 1]],
                        [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_args"]]
                    ]
                ],
                [
                    'let',
                    [[cw, i64, ['val->i64', caps]]],
                    [
                        'if',
                        ['!=', cw, 7],
                        [
                            progn,
                            ['if', ['!=', ['and', cw, 7], 2], [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_caps"]]],
                            [
                                'let',
                                [[co, ptr, ['i64->ptr', ['-', cw, 2]]]],
                                [
                                    'if',
                                    ['or', ['!=', [load, i64, co, 8], 4], ['!=', [zext, i64, [load, i32, co, 16]], 1701736302]],
                                    [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_caps"]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [[mw, i64, ['val->i64', mem_v]], [sw, i64, ['val->i64', steps_v]]],
                    [
                        'if',
                        ['or', ['!=', ['and', mw, 7], 0], ['!=', ['and', sw, 7], 0]],
                        [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_limits"]]
                    ],
                    [
                        'let',
                        [[mb, i64, [sar, mw, 3]], [ms, i64, [sar, sw, 3]], [tmo_ms, i64, 5000]],
                        [
                            'if',
                            ['or', ['<', mb, 1], ['>', mb, 67108864], ['<', ms, 1], ['>', ms, 1000000000]],
                            [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_limits"]]
                        ],
                        [
                            'if',
                            ['==', argc, 7],
                            [
                                'let',
                                [[tw, i64, ['val->i64', [loadx, val, ['i64->ptr', av], 6, 8, 0]]]],
                                ['if', ['!=', ['and', tw, 7], 0], [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_limits"]]],
                                ['set!', tmo_ms, [sar, tw, 3]],
                                [
                                    'if',
                                    ['or', ['<', tmo_ms, 1], ['>', tmo_ms, 60000]],
                                    [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_limits"]]
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [[req_p, i64, [call, "rt_alloc", 56]], [req_pp, ptr, ['i64->ptr', req_p]]],
                            [store, i64, req_pp, 0, 14440],
                            [store, i64, req_pp, 8, 5],
                            [storex, val, req_pp, 0, 8, 16, forms],
                            [storex, val, req_pp, 1, 8, 16, fn_name],
                            [storex, val, req_pp, 2, 8, 16, fn_args],
                            [storex, val, req_pp, 3, 8, 16, mem_v],
                            [storex, val, req_pp, 4, 8, 16, steps_v],
                            [
                                'let*',
                                [[req, val, ['i64->val', ['or', req_p, 5]]], [ipc_buf, i64, [sys, mmap, 0, 4198400, 3, 34, -1, 0]]],
                                [
                                    'if',
                                    ['or', ['<=', ipc_buf, 0], ['u>', ipc_buf, -4096]],
                                    [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_enc"]]
                                ],
                                [
                                    'let',
                                    [[enc_len, i64, [call, "rt_w2s_iso_encode_into", req, ['+', ipc_buf, 24], 4194304]]],
                                    [
                                        'if',
                                        ['or', ['<=', enc_len, 0], ['u>', enc_len, 4194304]],
                                        [
                                            progn,
                                            ['sys-void', munmap, ipc_buf, 4198400],
                                            [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_enc"]]
                                        ]
                                    ],
                                    [
                                        'let',
                                        [[p0, i64, ['ptr->i64', [alloca, 8]]], [p1, i64, ['ptr->i64', [alloca, 8]]]],
                                        [
                                            'if',
                                            ['<', [sys, pipe2, p0, 524288], 0],
                                            [
                                                progn,
                                                ['sys-void', munmap, ipc_buf, 4198400],
                                                [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_pipe"]]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['<', [sys, pipe2, p1, 524288], 0],
                                            [
                                                progn,
                                                ['sys-void', close, [sext, i64, [load, i32, ['i64->ptr', p0], 0]]],
                                                ['sys-void', close, [sext, i64, [load, i32, ['i64->ptr', p0], 4]]],
                                                ['sys-void', munmap, ipc_buf, 4198400],
                                                [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_pipe"]]
                                            ]
                                        ],
                                        [
                                            'let*',
                                            [
                                                [p0_rd, i64, [sext, i64, [load, i32, ['i64->ptr', p0], 0]]],
                                                [p0_wr, i64, [sext, i64, [load, i32, ['i64->ptr', p0], 4]]],
                                                [p1_rd, i64, [sext, i64, [load, i32, ['i64->ptr', p1], 0]]],
                                                [p1_wr, i64, [sext, i64, [load, i32, ['i64->ptr', p1], 4]]],
                                                [pid, i64, [sys, clone, 17, 0, 0, 0, 0]]
                                            ],
                                            [
                                                'if',
                                                ['<', pid, 0],
                                                [
                                                    progn,
                                                    ['sys-void', close, p0_rd],
                                                    ['sys-void', close, p0_wr],
                                                    ['sys-void', close, p1_rd],
                                                    ['sys-void', close, p1_wr],
                                                    ['sys-void', munmap, ipc_buf, 4198400],
                                                    [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_fork"]]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['==', pid, 0],
                                                [
                                                    'let',
                                                    [
                                                        [fd_in, i64, [call, "rt_w2s_iso_move_fd_ge2", p0_rd]],
                                                        [fd_out, i64, [call, "rt_w2s_iso_move_fd_ge2", p1_wr]]
                                                    ],
                                                    [
                                                        'if',
                                                        [
                                                            'or',
                                                            ['<', fd_in, 0],
                                                            ['<', fd_out, 0],
                                                            ['<', [call, "rt_w2s_iso_dup3_retry", fd_in, 0], 0],
                                                            ['<', [call, "rt_w2s_iso_dup3_retry", fd_out, 1], 0]
                                                        ],
                                                        ['sys-void', exit_group, 127]
                                                    ],
                                                    ['sys-void', close, 2],
                                                    ['if', ['>', fd_in, 2], ['sys-void', close, fd_in]],
                                                    ['if', ['>', fd_out, 2], ['sys-void', close, fd_out]],
                                                    [
                                                        'if',
                                                        ['<', [sys, close_range, 3, 4294967295, 0], 0],
                                                        [
                                                            'let',
                                                            [[cfd, i64, 3]],
                                                            [while, ['<=', cfd, 1024], ['sys-void', close, cfd], ['set!', cfd, ['+', cfd, 1]]]
                                                        ]
                                                    ],
                                                    [
                                                        'let',
                                                        [
                                                            [av_exec, ptr, [alloca, 40]],
                                                            [ev_exec, ptr, [alloca, 8]],
                                                            [notc, i64, 0],
                                                            [argc, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_argc"]], 0]],
                                                            [argv_base, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_argv"]], 0]],
                                                            [ai, i64, 1]
                                                        ],
                                                        [
                                                            while,
                                                            ['<', ai, argc],
                                                            [
                                                                'let',
                                                                [[ap, i64, [load, i64, ['i64->ptr', ['+', argv_base, [shl, ai, 3]]], 0]]],
                                                                ['if', ['==', ap, 0], [break]],
                                                                [
                                                                    'if',
                                                                    [
                                                                        '!=',
                                                                        [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_dashdash"]], 2], 16]],
                                                                        0
                                                                    ],
                                                                    [break]
                                                                ],
                                                                [
                                                                    'if',
                                                                    [
                                                                        '!=',
                                                                        [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_notc_flag"]], 2], 16]],
                                                                        0
                                                                    ],
                                                                    [progn, ['set!', notc, ['or', notc, 1]], ['set!', ai, ['+', ai, 1]], [continue]]
                                                                ],
                                                                [
                                                                    'if',
                                                                    [
                                                                        '!=',
                                                                        [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_strict_flag"]], 2], 16]],
                                                                        0
                                                                    ],
                                                                    [progn, ['set!', notc, ['or', notc, 2]], ['set!', ai, ['+', ai, 1]], [continue]]
                                                                ],
                                                                [
                                                                    'if',
                                                                    [
                                                                        'or',
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_call"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_args"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_arg"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_intarg"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_farg"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_farg2"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_larg"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_lman"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_out"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_oelf"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_ohex"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_jit"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_gcsz"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_gcth"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_bench"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_rinit"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_rstep"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_rrep"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_tsep"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_sfile"]], 2], 16]],
                                                                            0
                                                                        ],
                                                                        [
                                                                            '!=',
                                                                            [call, "rt_w2s_cstr_eq", ap, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_f_s"]], 2], 16]],
                                                                            0
                                                                        ]
                                                                    ],
                                                                    ['set!', ai, ['+', ai, 2]],
                                                                    ['set!', ai, ['+', ai, 1]]
                                                                ]
                                                            ]
                                                        ],
                                                        [store, i64, av_exec, 0, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_self_exe"]], 2], 16]],
                                                        [store, i64, av_exec, 8, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_worker_flag"]], 2], 16]],
                                                        [
                                                            'if',
                                                            ['==', notc, 3],
                                                            [
                                                                progn,
                                                                [store, i64, av_exec, 16, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_notc_flag"]], 2], 16]],
                                                                [store, i64, av_exec, 24, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_strict_flag"]], 2], 16]],
                                                                [store, i64, av_exec, 32, 0]
                                                            ],
                                                            [
                                                                'if',
                                                                ['==', notc, 1],
                                                                [
                                                                    progn,
                                                                    [store, i64, av_exec, 16, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_notc_flag"]], 2], 16]],
                                                                    [store, i64, av_exec, 24, 0]
                                                                ],
                                                                [
                                                                    'if',
                                                                    ['==', notc, 2],
                                                                    [
                                                                        progn,
                                                                        [store, i64, av_exec, 16, ['+', ['-', ['val->i64', [data, "rt_d_w2s_iso_strict_flag"]], 2], 16]],
                                                                        [store, i64, av_exec, 24, 0]
                                                                    ],
                                                                    [store, i64, av_exec, 16, 0]
                                                                ]
                                                            ]
                                                        ],
                                                        [store, i64, ev_exec, 0, 0],
                                                        ['sys-void', execve, [load, i64, av_exec, 0], ['ptr->i64', av_exec], ['ptr->i64', ev_exec]],
                                                        ['sys-void', exit_group, 127]
                                                    ]
                                                ]
                                            ],
                                            ['sys-void', close, p0_rd],
                                            ['sys-void', close, p1_wr],
                                            [
                                                'let',
                                                [[deadline, i64, ['+', [call, "rt_w2s_iso_now_ms"], tmo_ms]]],
                                                [store, i32, ['i64->ptr', ['+', ipc_buf, 20]], 0, [trunc, i32, enc_len]],
                                                [
                                                    'let',
                                                    [[wrc, i64, [call, "rt_w2s_iso_write_timed", p0_wr, ['+', ipc_buf, 20], ['+', enc_len, 4], deadline]]],
                                                    ['sys-void', close, p0_wr],
                                                    [
                                                        'if',
                                                        ['==', wrc, -2],
                                                        [
                                                            progn,
                                                            ['sys-void', close, p1_rd],
                                                            ['sys-void', kill, pid, 9],
                                                            ['call-void', "rt_w2s_iso_wait_reap", pid],
                                                            ['sys-void', munmap, ipc_buf, 4198400],
                                                            [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_timeout"]]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        ['<', wrc, 0],
                                                        [
                                                            progn,
                                                            ['sys-void', close, p1_rd],
                                                            ['sys-void', munmap, ipc_buf, 4198400],
                                                            [tailcall, "rt_w2s_iso_reap_err", pid]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    'let',
                                                    [[rrc, i64, [call, "rt_w2s_iso_read_timed", p1_rd, ['+', ipc_buf, 20], 4, deadline]]],
                                                    [
                                                        'if',
                                                        ['==', rrc, -2],
                                                        [
                                                            progn,
                                                            ['sys-void', close, p1_rd],
                                                            ['sys-void', kill, pid, 9],
                                                            ['call-void', "rt_w2s_iso_wait_reap", pid],
                                                            ['sys-void', munmap, ipc_buf, 4198400],
                                                            [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_timeout"]]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        ['<', rrc, 0],
                                                        [
                                                            progn,
                                                            ['sys-void', close, p1_rd],
                                                            ['sys-void', munmap, ipc_buf, 4198400],
                                                            [tailcall, "rt_w2s_iso_reap_err", pid]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    'let',
                                                    [
                                                        [rep_len, i64, [zext, i64, [load, i32, ['i64->ptr', ['+', ipc_buf, 20]], 0]]],
                                                        [rep_cap, i64, ['if', ['<', mb, 4096], 4096, ['if', ['>', mb, 4194304], 4194304, mb]]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['or', ['<', rep_len, 1], ['u>', rep_len, rep_cap]],
                                                        [
                                                            progn,
                                                            ['sys-void', close, p1_rd],
                                                            ['sys-void', kill, pid, 9],
                                                            ['call-void', "rt_w2s_iso_wait_reap", pid],
                                                            ['sys-void', munmap, ipc_buf, 4198400],
                                                            [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_inv_rep"]]
                                                        ]
                                                    ],
                                                    [
                                                        'let',
                                                        [[rrc2, i64, [call, "rt_w2s_iso_read_timed", p1_rd, ['+', ipc_buf, 24], rep_len, deadline]]],
                                                        ['sys-void', close, p1_rd],
                                                        [
                                                            'if',
                                                            ['==', rrc2, -2],
                                                            [
                                                                progn,
                                                                ['sys-void', kill, pid, 9],
                                                                ['call-void', "rt_w2s_iso_wait_reap", pid],
                                                                ['sys-void', munmap, ipc_buf, 4198400],
                                                                [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_timeout"]]
                                                            ]
                                                        ],
                                                        [
                                                            'if',
                                                            ['<', rrc2, 0],
                                                            [progn, ['sys-void', munmap, ipc_buf, 4198400], [tailcall, "rt_w2s_iso_reap_err", pid]]
                                                        ]
                                                    ],
                                                    ['sys-void', kill, pid, 9],
                                                    ['call-void', "rt_w2s_iso_wait_reap", pid],
                                                    [
                                                        'let*',
                                                        [
                                                            [bgt, ptr, [alloca, 24]],
                                                            [nb0, i64, [shr, mb, 3]],
                                                            [nb1, i64, ['if', ['<', nb0, 512], 512, ['if', ['>', nb0, 262144], 262144, nb0]]],
                                                            [mb0, i64, [shr, mb, 8]],
                                                            [mb1, i64, ['if', ['<', mb0, 64], 64, ['if', ['>', mb0, 65536], 65536, mb0]]],
                                                            [rbuf, i64, ['+', ipc_buf, 24]],
                                                            [rend, i64, ['+', rbuf, rep_len]]
                                                        ],
                                                        [store, i64, bgt, 0, 1024],
                                                        [store, i64, bgt, 8, nb1],
                                                        [store, i64, bgt, 16, mb1],
                                                        [
                                                            'if',
                                                            ['!=', [call, "rt_w2p_validate_wire", rbuf, rend, 0, ['ptr->i64', bgt]], rend],
                                                            [
                                                                progn,
                                                                ['sys-void', munmap, ipc_buf, 4198400],
                                                                [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_inv_rep"]]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        'let*',
                                                        [[tc, i64, ['tc-load', base]], [ok_i, i64, ['ptr->i64', [alloca, 8]]]],
                                                        [store, i64, ['i64->ptr', ['+', tc, 88]], 0, ipc_buf],
                                                        [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 4198400],
                                                        [
                                                            'let',
                                                            [
                                                                [rep, val, [call, "rt_w2s_iso_decode_from", ['+', ipc_buf, 24], rep_len, ok_i]],
                                                                [ok, i64, [load, i64, ['i64->ptr', ok_i], 0]]
                                                            ],
                                                            [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                                            [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                                            ['sys-void', munmap, ipc_buf, 4198400],
                                                            ['if', ['==', ok, 0], [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_inv_rep"]]],
                                                            [
                                                                'let',
                                                                [[rw, i64, ['val->i64', rep]]],
                                                                ['if', ['!=', ['and', rw, 7], 5], [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_mal_rep"]]],
                                                                [
                                                                    'let',
                                                                    [[rp, ptr, ['i64->ptr', ['-', rw, 5]]]],
                                                                    [
                                                                        'if',
                                                                        ['or', ['!=', ['and', [load, i64, rp, 0], 248], 104], ['!=', [load, i64, rp, 8], 2]],
                                                                        [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_mal_rep"]]
                                                                    ],
                                                                    [
                                                                        'let*',
                                                                        [
                                                                            [tag_v, val, [load, val, rp, 16]],
                                                                            [ok_sym, val, [call, "rt_intern_buf", ['+', ['-', ['val->i64', [data, "rt_d_w2s_ok"]], 2], 16], 2]]
                                                                        ],
                                                                        ['if', ['==', ['val->i64', tag_v], ['val->i64', ok_sym]], [ret, rep]],
                                                                        [
                                                                            'let*',
                                                                            [
                                                                                [rp2, ptr, ['i64->ptr', ['-', ['val->i64', rep], 5]]],
                                                                                [tag2, val, [load, val, rp2, 16]],
                                                                                [
                                                                                    err_sym,
                                                                                    val,
                                                                                    [call, "rt_intern_buf", ['+', ['-', ['val->i64', [data, "rt_d_w2s_err"]], 2], 16], 3]
                                                                                ]
                                                                            ],
                                                                            ['if', ['==', ['val->i64', tag2], ['val->i64', err_sym]], [ret, rep]]
                                                                        ],
                                                                        [tailcall, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_mal_rep"]]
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
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_set_rlimit",
            [[res, i64], [lim_in, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[rl, ptr, [alloca, 16]], [rl_i, i64, ['ptr->i64', rl]], [lim, i64, lim_in]],
                [
                    'if',
                    ['==', [sys, prlimit64, 0, res, 0, rl_i], 0],
                    ['let', [[hmax, i64, [load, i64, rl, 8]]], ['if', ['u<', hmax, lim], ['set!', lim, hmax]]]
                ],
                [store, i64, rl, 0, lim],
                [store, i64, rl, 8, lim],
                ['if', ['<', [sys, prlimit64, 0, res, rl_i, 0], 0], ['sys-void', exit_group, 125]]
            ]
        ],
        [
            routine,
            "rt_w2s_iso_prctl",
            [[opt, i64], [a2, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['<', [sys, prctl, opt, a2, 0, 0, 0], 0], ['sys-void', exit_group, 124]]
        ],
        [
            routine,
            "rt_sandbox_worker_main",
            nil,
            '->',
            nil,
            [attrs, noreturn],
            ['call-void', "rt_w2s_iso_set_rlimit", 4, 0],
            ['call-void', "rt_w2s_iso_set_rlimit", 1, 0],
            ['call-void', "rt_w2s_iso_set_rlimit", 6, 0],
            ['call-void', "rt_w2s_iso_set_rlimit", 7, 4],
            ['call-void', "rt_w2s_iso_set_rlimit", 0, 60],
            ['call-void', "rt_w2s_iso_set_rlimit", 9, 536870912],
            ['call-void', "rt_w2s_iso_prctl", 1, 9],
            ['call-void', "rt_w2s_iso_prctl", 4, 0],
            ['call-void', "rt_w2s_iso_prctl", 38, 1],
            [
                'let*',
                [
                    [bpf_buf, ptr, [alloca, 512]],
                    [n_insns, i64, [call, "rt_build_seccomp_bpf", bpf_buf, ['arch-id']]],
                    [prog, ptr, [alloca, 16]]
                ],
                [store, i16, prog, 0, [trunc, i16, n_insns]],
                [store, i64, prog, 8, ['ptr->i64', bpf_buf]],
                ['if', ['!=', [sys, seccomp, 1, 0, ['ptr->i64', prog]], 0], ['sys-void', exit_group, 123]]
            ],
            [
                'let',
                [[ipc_buf, i64, [sys, mmap, 0, 4198400, 3, 34, -1, 0]]],
                ['if', ['or', ['<=', ipc_buf, 0], ['u>', ipc_buf, -4096]], ['sys-void', exit_group, 1]],
                [
                    'if',
                    ['==', [call, "rt_w2s_iso_read_exact", 0, ['+', ipc_buf, 20], 4], 0],
                    ['sys-void', exit_group, 1]
                ],
                [
                    'let',
                    [[req_len, i64, [zext, i64, [load, i32, ['i64->ptr', ['+', ipc_buf, 20]], 0]]]],
                    ['if', ['or', ['<', req_len, 1], ['u>', req_len, 4194304]], ['sys-void', exit_group, 1]],
                    [
                        'if',
                        ['==', [call, "rt_w2s_iso_read_exact", 0, ['+', ipc_buf, 24], req_len], 0],
                        ['sys-void', exit_group, 1]
                    ],
                    [
                        'let*',
                        [
                            [ok_i, i64, ['ptr->i64', [alloca, 8]]],
                            [req, val, [call, "rt_w2s_iso_decode_from", ['+', ipc_buf, 24], req_len, ok_i]]
                        ],
                        ['if', ['==', [load, i64, ['i64->ptr', ok_i], 0], 0], ['sys-void', exit_group, 1]],
                        [
                            'let',
                            [[rw, i64, ['val->i64', req]]],
                            ['if', ['!=', ['and', rw, 7], 5], ['sys-void', exit_group, 1]],
                            [
                                'let',
                                [[rp, ptr, ['i64->ptr', ['-', rw, 5]]]],
                                [
                                    'if',
                                    ['or', ['!=', ['and', [load, i64, rp, 0], 248], 104], ['!=', [load, i64, rp, 8], 5]],
                                    ['sys-void', exit_group, 1]
                                ],
                                [
                                    'let*',
                                    [
                                        [forms, val, [load, val, rp, 16]],
                                        [fn_name, val, [load, val, rp, 24]],
                                        [fn_args, val, [load, val, rp, 32]],
                                        [mem_v, val, [load, val, rp, 40]],
                                        [mem_v_orig, val, mem_v],
                                        [steps_v, val, [load, val, rp, 48]],
                                        [rep, val, [nil]],
                                        [parse_err, i64, 0]
                                    ],
                                    [
                                        'if',
                                        ['==', ['and', ['val->i64', forms], 7], 2],
                                        [
                                            'let',
                                            [
                                                [fo, ptr, ['i64->ptr', ['-', ['val->i64', forms], 2]]],
                                                [mw, i64, ['val->i64', mem_v]],
                                                [sw, i64, ['val->i64', steps_v]]
                                            ],
                                            [
                                                'if',
                                                ['or', ['u>', [load, i64, fo, 8], 1048576], ['!=', ['and', mw, 7], 0], ['!=', ['and', sw, 7], 0]],
                                                ['sys-void', exit_group, 1]
                                            ],
                                            [
                                                'let',
                                                [[mb, i64, [sar, mw, 3]], [ms, i64, [sar, sw, 3]]],
                                                [
                                                    'if',
                                                    ['or', ['<', mb, 1], ['>', mb, 67108864], ['<', ms, 1], ['>', ms, 1000000000]],
                                                    ['sys-void', exit_group, 1]
                                                ],
                                                [
                                                    'let',
                                                    [
                                                        [pav, ptr, [alloca, 8]],
                                                        [tc, i64, ['tc-load', base]],
                                                        [cur_hp, i64, ['hp-get']],
                                                        [cur_hl, i64, ['hl-get']]
                                                    ],
                                                    [store, i64, ['i64->ptr', ['+', tc, 408]], 0, cur_hp],
                                                    [store, i64, ['i64->ptr', ['+', tc, 368]], 0, cur_hl],
                                                    [store, i64, ['i64->ptr', ['+', tc, 416]], 0, 0],
                                                    [store, i64, ['i64->ptr', ['+', tc, 424]], 0, 0],
                                                    [
                                                        'let',
                                                        [[end_mb, i64, ['+', cur_hp, mb]]],
                                                        ['if', ['and', ['u>=', end_mb, cur_hp], ['u<', end_mb, cur_hl]], ['hl-set', end_mb]]
                                                    ],
                                                    [store, val, pav, 0, forms],
                                                    [
                                                        'let',
                                                        [
                                                            [
                                                                pres,
                                                                val,
                                                                [
                                                                    'call-rt',
                                                                    "rt_jit_invoke_tramp",
                                                                    ['sym-addr', "rt_parse_lisp"],
                                                                    1,
                                                                    ['ptr->i64', pav],
                                                                    2,
                                                                    ms,
                                                                    mb,
                                                                    0
                                                                ]
                                                            ],
                                                            [orig_hl, i64, [load, i64, ['i64->ptr', ['+', tc, 368]], 0]]
                                                        ],
                                                        ['if', ['!=', orig_hl, 0], ['hl-set', orig_hl]],
                                                        [
                                                            'let*',
                                                            [
                                                                [prp, ptr, ['i64->ptr', ['-', ['val->i64', pres], 5]]],
                                                                [ptag, val, [load, val, prp, 16]],
                                                                [pval, val, [load, val, prp, 24]],
                                                                [ok_sym, val, [call, "rt_intern_buf", ['+', ['-', ['val->i64', [data, "rt_d_w2s_ok"]], 2], 16], 2]]
                                                            ],
                                                            [
                                                                'if',
                                                                ['==', ['val->i64', ptag], ['val->i64', ok_sym]],
                                                                [
                                                                    'let*',
                                                                    [
                                                                        [rem_ms, i64, [load, i64, ['i64->ptr', ['+', tc, 328]], 0]],
                                                                        [rem_m, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]],
                                                                        [sbhp, i64, [load, i64, ['i64->ptr', ['+', tc, 408]], 0]],
                                                                        [oom_f, i64, [load, i64, ['i64->ptr', ['+', tc, 424]], 0]],
                                                                        [cur_hp2, i64, ['hp-get']],
                                                                        [cur_used, i64, ['if', ['u>', cur_hp2, sbhp], ['-', cur_hp2, sbhp], 0]],
                                                                        [rem_mb, i64, ['if', ['!=', oom_f, 0], 0, ['-', rem_m, cur_used]]]
                                                                    ],
                                                                    [
                                                                        'if',
                                                                        ['<=', rem_mb, 0],
                                                                        [
                                                                            progn,
                                                                            ['set!', rep, [call, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_msg_sb_mem"]]],
                                                                            ['set!', parse_err, 1]
                                                                        ],
                                                                        [
                                                                            'if',
                                                                            ['<=', rem_ms, 0],
                                                                            [
                                                                                progn,
                                                                                ['set!', rep, [call, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_msg_sb_fuel"]]],
                                                                                ['set!', parse_err, 1]
                                                                            ],
                                                                            [
                                                                                progn,
                                                                                ['set!', mem_v, ['fix-word', [shl, rem_mb, 3]]],
                                                                                ['set!', steps_v, ['fix-word', [shl, rem_ms, 3]]],
                                                                                ['set!', forms, pval]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [progn, ['set!', rep, pres], ['set!', parse_err, 1]]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', parse_err, 0],
                                        [
                                            'let',
                                            [[sba, ptr, [alloca, 48]]],
                                            [storex, val, sba, 0, 8, 0, forms],
                                            [storex, val, sba, 1, 8, 0, fn_name],
                                            [storex, val, sba, 2, 8, 0, fn_args],
                                            [storex, val, sba, 3, 8, 0, [data, "rt_d_w2s_iso_none"]],
                                            [storex, val, sba, 4, 8, 0, mem_v],
                                            [storex, val, sba, 5, 8, 0, steps_v],
                                            ['set!', rep, [call, "rt_w2s_sb_common", 6, sba, 0]]
                                        ]
                                    ],
                                    [
                                        'let*',
                                        [
                                            [mw_o, i64, ['val->i64', mem_v_orig]],
                                            [mb_o, i64, ['if', ['==', ['and', mw_o, 7], 0], [sar, mw_o, 3], 4194304]],
                                            [rep_cap, i64, ['if', ['<', mb_o, 4096], 4096, ['if', ['>', mb_o, 4194304], 4194304, mb_o]]],
                                            [rep_len, i64, [call, "rt_w2s_iso_encode_into", rep, ['+', ipc_buf, 24], rep_cap]]
                                        ],
                                        [
                                            'if',
                                            ['or', ['<=', rep_len, 0], ['u>', rep_len, rep_cap]],
                                            [
                                                'let',
                                                [[er, val, [call, "rt_w2s_iso_mk_err", [data, "rt_d_w2s_iso_rep_big"]]]],
                                                ['set!', rep_len, [call, "rt_w2s_iso_encode_into", er, ['+', ipc_buf, 24], 4096]],
                                                ['if', ['or', ['<=', rep_len, 0], ['u>', rep_len, 4096]], ['sys-void', exit_group, 1]]
                                            ]
                                        ],
                                        [store, i32, ['i64->ptr', ['+', ipc_buf, 20]], 0, [trunc, i32, rep_len]],
                                        ['call-void', "rt_w2s_iso_write_all_chk", 1, ['+', ipc_buf, 20], ['+', rep_len, 4]],
                                        ['sys-void', exit_group, 0],
                                        [ret]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Returns the Wave 2 Sandbox region cache (rt_w2s_jit_acquire / rt_w2s_jit_release) and the JIT-unit constant
%% freeze hooks (rt_w2s_freeze_chain_roots, rt_w2s_freeze_chain_gc, rt_w2s_cli_freeze, rt_w2s_jit_init_freeze).
xa_air_rt_w2s_pool_routines() ->
    [
        [
            routine,
            "rt_w2s_jit_acquire",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    static,
                    [
                        'let',
                        [[cells, i64, [call, "rt_w2s_jit_cache_cells"]], [i, i64, 0]],
                        [
                            while,
                            ['<', i, 2],
                            [
                                'let*',
                                [[sp, i64, ['+', cells, ['+', 24, [shl, i, 3]]]], [r, i64, ['load-acq', i64, ['i64->ptr', sp], 0]]],
                                [
                                    'if',
                                    ['!=', r, 0],
                                    ['let-mv', [[old, i64], [ok, b1]], [cas, i64, ['i64->ptr', sp], 0, r, 0], ['if', ok, [ret, r]]]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [tailcall, "rt_w2s_jit_mmap"]
                    ]
                ],
                [portable, [tailcall, "rt_w2s_jit_mmap"]]
            ]
        ],
        [
            routine,
            "rt_w2s_jit_release",
            [[base, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [
                    static,
                    [
                        'let',
                        [[ext, i64, [load, i64, ['i64->ptr', base], 33554344]]],
                        [
                            'if',
                            ['or', ['u>', ext, 1048576], ['and', ['!=', ext, 0], ['<', [sys, mprotect, base, ext, 3], 0]]],
                            [progn, ['sys-void', munmap, base, 33554432], [ret]]
                        ],
                        ['if', ['!=', ext, 0], [memset, ['i64->ptr', base], 0, ext]],
                        [memset, ['i64->ptr', ['+', base, 33554344]], 0, 88],
                        [
                            'let',
                            [[cells, i64, [call, "rt_w2s_jit_cache_cells"]], [i, i64, 0]],
                            [
                                while,
                                ['<', i, 2],
                                [
                                    'let-mv',
                                    [[old, i64], [ok, b1]],
                                    [cas, i64, ['i64->ptr', ['+', cells, ['+', 24, [shl, i, 3]]]], 0, 0, base],
                                    ['if', ok, [ret]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ],
                        ['sys-void', munmap, base, 33554432]
                    ]
                ],
                [portable, ['sys-void', munmap, base, 33554432]]
            ]
        ],
        [
            routine,
            "rt_w2s_freeze_chain_roots",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[node, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 400]], 0]], [changed, i64, 0]],
                [
                    while,
                    ['!=', node, 0],
                    [
                        'let',
                        [
                            [cur, i64, [load, i64, ['i64->ptr', ['+', node, 33554408]], 0]],
                            [hi, i64, [load, i64, ['i64->ptr', ['+', node, 33554416]], 0]]
                        ],
                        [
                            'if',
                            ['!=', cur, 0],
                            [
                                while,
                                ['u<', cur, hi],
                                [
                                    'let*',
                                    [[v, i64, [load, i64, ['i64->ptr', cur], 0]], [fv, i64, [call, "rt_w1s_freeze_val", v]]],
                                    ['if', ['!=', fv, v], [progn, [store, i64, ['i64->ptr', cur], 0, fv], ['set!', changed, 1]]]
                                ],
                                ['set!', cur, ['+', cur, 8]]
                            ]
                        ]
                    ],
                    ['set!', node, [load, i64, ['i64->ptr', ['+', node, 33554424]], 0]]
                ],
                [ret, changed]
            ]
        ],
        [
            routine,
            "rt_w2s_freeze_chain_gc",
            nil,
            '->',
            [i64],
            [
                'let*',
                [[sb, i64, [call, "rt_w2s_freeze_enter"]], [gc, i64, [call, "rt_w2s_freeze_chain_roots"]]],
                ['if', ['!=', gc, 0], [progn, ['tc-store', 'is-major', 1], ['call-void', "rt_gc_entry"]]],
                ['call-void', "rt_w2s_freeze_leave", sb, gc],
                [ret, gc]
            ]
        ],
        [
            routine,
            "rt_w2s_cli_freeze",
            [[late, i64]],
            '->',
            nil,
            ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0], [ret]],
            [
                'let',
                [[node, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 400]], 0]]],
                ['if', ['==', node, 0], [ret]],
                ['if', ['!=', [load, i64, ['i64->ptr', ['+', node, 33554352]], 0], 2], [ret]],
                [
                    'let*',
                    [[sb, i64, [call, "rt_w2s_freeze_enter"]], [moved, i64, [call, "rt_w2s_freeze_chain_roots"]]],
                    [
                        'if',
                        ['and', ['!=', moved, 0], ['!=', late, 0]],
                        [progn, ['tc-store', 'is-major', 1], ['call-void', "rt_gc_entry"]]
                    ],
                    ['if', ['and', ['!=', moved, 0], ['==', late, 0]], ['call-void', "rt_w1s_fwd_all_roots"]],
                    [tailcall, "rt_w2s_freeze_leave", sb, ['if', ['==', late, 0], 0, moved]]
                ]
            ]
        ],
        [
            routine,
            "rt_w2s_jit_init_freeze",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [tailcall, "rt_w2s_cli_freeze", 0]
        ],
        [
            routine,
            "rt_w2s_freeze_enter",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[sb, i64, ['tc-load', sandbox]]],
                ['if', ['==', sb, 0], [ret, 0]],
                [
                    'let',
                    [[slim, i64, ['tc-load', 'stack-limit']]],
                    [
                        'if',
                        ['and', ['!=', slim, 0], ['u<=', ['-', ['fp-get'], 16384], slim]],
                        ['call-void', "rt_sb_stack_err"]
                    ]
                ],
                [
                    'if',
                    ['==', sb, 2],
                    [
                        'let*',
                        [
                            [tc_p, ptr, ['i64->ptr', ['tc-load', base]]],
                            [cur_hp, i64, ['hp-get']],
                            [sbhp, i64, [load, i64, tc_p, 408]],
                            [used, i64, ['if', ['u>', cur_hp, sbhp], ['-', cur_hp, sbhp], 0]],
                            [mlft, i64, [load, i64, tc_p, 336]]
                        ],
                        [store, i64, tc_p, 336, ['if', ['u>', used, mlft], 0, ['-', mlft, used]]],
                        [store, i64, tc_p, 408, cur_hp],
                        [store, i64, tc_p, 416, cur_hp]
                    ]
                ],
                ['tc-store', sandbox, 0],
                [ret, sb]
            ]
        ],
        [
            routine,
            "rt_w2s_freeze_leave",
            [[sb, i64], [gc, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', sb, 0], [ret]],
            [
                'if',
                ['and', ['==', sb, 2], ['!=', gc, 0]],
                [
                    'let*',
                    [
                        [tc_p, ptr, ['i64->ptr', ['tc-load', base]]],
                        [cur_hp, i64, ['hp-get']],
                        [cur_hl, i64, ['hl-get']],
                        [mlft, i64, [load, i64, tc_p, 336]]
                    ],
                    [store, i64, tc_p, 368, cur_hl],
                    [store, i64, tc_p, 408, cur_hp],
                    [store, i64, tc_p, 416, cur_hp],
                    ['if', ['u<', mlft, ['-', cur_hl, cur_hp]], ['hl-set', ['+', cur_hp, mlft]]]
                ]
            ],
            ['tc-store', sandbox, sb]
        ]
    ].

%% Public export concatenating all Wave 2 Sandbox Alien-S v2 routine groups for AIR runtime assembly.
xa_air_rt_w2s_routines() ->
    xa_air_rt_w2s_concat_rev(
        lists:reverse([
            xa_air_rt_w2s_guard_routines(),
            xa_air_rt_w2s_jit_helpers(),
            xa_air_rt_w2s_jev_routines(),
            xa_air_rt_w2s_sb_routines(),
            xa_air_rt_w2s_iso_codec_routines(),
            xa_air_rt_w2s_iso_routines(),
            xa_air_rt_w2s_pool_routines()
        ]),
        nil
    ).

%% Alien semantics helpers

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.


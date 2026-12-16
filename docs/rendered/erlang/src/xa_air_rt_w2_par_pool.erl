% [Alien pure view (erlang) | 26 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w2p_pool_routines/0, xa_air_rt_w2p_pool_routines_lazy/0]).

%% Compact Wave 2 parallel work-stealing pool routines (part 1).
% local
xa_air_rt_w2p_pool_g_1() ->
    [
        [
            routine,
            "rt_w2p_in_jit_call_p",
            nil,
            i64,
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
                '$x9',
                [d, ['tc-load', 'arena-depth']],
                [
                    '$x13',
                    d,
                    [ret, ['$x12', direct, [call, "rt_w2p_call_clo_barrier", th, 0, 0], ['call-rt', "rt_b_xa_try", th]]]
                ],
                [
                    '$x8',
                    [
                        tc,
                        ['tc-load', base],
                        cd,
                        ['if', ['u>', d, 64], 64, d],
                        nb,
                        [shl, cd, 5],
                        sbuf,
                        ['ptr->i64', [alloca, 2560]],
                        abase,
                        ['tc-load', 'arena-base'],
                        aep,
                        ['tc-load', 'arena-epoch'],
                        ep0,
                        ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']]
                    ],
                    [memcpy, ['i64->ptr', sbuf], ['i64->ptr', ['+', tc, 63424]], nb],
                    [
                        'if',
                        ['>', cd, 1],
                        [memcpy, ['i64->ptr', ['+', sbuf, 2048]], ['i64->ptr', ['+', tc, 72192]], [shl, cd, 3]]
                    ],
                    ['tc-store', 'arena-depth', 0],
                    ['tc-store', 'arena-base', 0],
                    ['tc-store', 'arena-epoch', 0],
                    [
                        'let',
                        [
                            [
                                res,
                                val,
                                ['$x12', direct, [call, "rt_w2p_call_clo_barrier", th, 0, 0], ['call-rt', "rt_b_xa_try", th]]
                            ]
                        ],
                        [memcpy, ['i64->ptr', ['+', tc, 63424]], ['i64->ptr', sbuf], nb],
                        [
                            'if',
                            ['>', cd, 1],
                            [memcpy, ['i64->ptr', ['+', tc, 72192]], ['i64->ptr', ['+', sbuf, 2048]], [shl, cd, 3]]
                        ],
                        ['tc-store', 'arena-depth', cd],
                        ['tc-store', 'arena-epoch', aep],
                        [
                            'if',
                            ['!=', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], ep0],
                            [
                                '$x9',
                                [ns, ['tc-load', 'nursery-start'], i, 0],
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
                            '$x9',
                            [top, ['+', ['+', tc, 63424], [shl, ['-', cd, 1], 5]]],
                            [store, i64, ['i64->ptr', top], 16, ['or', ['$x6', top, 16], 1]]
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
            ['$x16', ['==', ['tc-load', sandbox], 0], "rt_w2p_run_fresh_arena", th, 1],
            [
                'let*',
                [
                    [res, val, [call, "rt_w2p_run_fresh_arena", th, 0]],
                    [rp, ptr, ['i64->ptr', ['-', ['val->i64', res], 5]]],
                    [tag, val, [load, val, rp, 16]],
                    [payload, val, [load, val, rp, 24]]
                ],
                ['$x14', ['!=', [call, "rt_w2p_is_ok_sym", tag], 0], payload],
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
            i64,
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
            [[clo, val], ['$x7', argc, argv_i]],
            '->',
            [val],
            [
                '$x16',
                ['and', ['==', argc, 0], ['!=', [call, "rt_w2p_task_fresh_p"], 0]],
                "rt_w2p_task_fresh_arena",
                clo
            ],
            [tailcall, "rt_w2p_call_clo_barrier", clo, argc, argv_i]
        ],
        [
            routine,
            "rt_w2p_call_clo_barrier",
            [[clo, val], ['$x7', argc, argv_i]],
            '->',
            [val],
            [
                'let',
                [[saved_ct, i64, ['tc-load', 'catch-top']]],
                ['$x13', saved_ct, [ret, ['call-rt', "rt_call_clo", clo, argc, argv_i]]],
                [
                    '$x8',
                    [tc, ['tc-load', base], rec, ['+', saved_ct, 32]],
                    [
                        'if',
                        ['==', rec, ['+', tc, 63392]],
                        ['set!', rec, ['+', tc, 66624]],
                        ['$x11', ['u>=', rec, ['+', tc, 69632]], ['call-void', "rt_err_catch_depth"], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [[rp, ptr, ['i64->ptr', rec]]],
                        [
                            '$x3',
                            rp,
                            0,
                            saved_ct,
                            8,
                            ['fp-get'],
                            16,
                            ['ptr->i64', [alloca, 8]],
                            24,
                            ['sym-addr', "rt_bad_ret"]
                        ],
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
                ['$x13', saved_ct, [ret, ['call-rt', "rt_call_clo_vec", clo, args_vec]]],
                [
                    '$x8',
                    [tc, ['tc-load', base], rec, ['+', saved_ct, 32]],
                    [
                        'if',
                        ['==', rec, ['+', tc, 63392]],
                        ['set!', rec, ['+', tc, 66624]],
                        ['$x11', ['u>=', rec, ['+', tc, 69632]], ['call-void', "rt_err_catch_depth"], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [[rp, ptr, ['i64->ptr', rec]]],
                        [
                            '$x3',
                            rp,
                            0,
                            saved_ct,
                            8,
                            ['fp-get'],
                            16,
                            ['ptr->i64', [alloca, 8]],
                            24,
                            ['sym-addr', "rt_bad_ret"]
                        ],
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
        ]
    ].

%% Compact Wave 2 parallel work-stealing pool routines (part 2).
% local
xa_air_rt_w2p_pool_g_2() ->
    [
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
                ['==', ['$x6', ['+', tc, 69632], 0], 0],
                [
                    '$x9',
                    [
                        os,
                        ['tc-load', 'old-start'],
                        oe,
                        ['tc-load', 'old-end'],
                        alt_s,
                        ['tc-load', 'old-alt-start'],
                        alt_e,
                        ['tc-load', 'old-alt-end'],
                        rb,
                        ['tc-load', 'remset-buf'],
                        rc,
                        ['tc-load', 'remset-cap'],
                        ns,
                        ['tc-load', 'nursery-start'],
                        ne,
                        ['tc-load', 'nursery-end']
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
                            '$x9',
                            [nend, ['+', ns, 65536]],
                            ['sys-void', munmap, nend, ['-', ne, nend]],
                            ['tc-store', 'nursery-end', nend],
                            ['tc-store', 'nursery-size', 65536],
                            ['hl-set', nend]
                        ]
                    ],
                    ['tc-store', 'semi-size', 65536]
                ]
            ]
        ]
    ].

%% Compact Wave 2 parallel work-stealing pool routines (part 3).
% local
xa_air_rt_w2p_pool_g_3() ->
    [[routine, "rt_w2p_actor_catch", [[msg, val]], '->', nil, [attrs, noguard, noreturn], [
        'let*',
        [
            [
                '$x2',
                tc,
                ['tc-load', base],
                act,
                [load, i64, ['i64->ptr', ['+', tc, 264]], 0],
                sv,
                ['$x12', act, ['$x6', act, 96], 0]
            ],
            [cur_msg, val, msg]
        ],
        [store, i64, ['i64->ptr', ['+', tc, 63392]], 0, 0],
        [store, i64, ['i64->ptr', ['+', tc, 504]], 0, 0],
        [
            '$x11',
            ['==', sv, 0],
            ['call-void', "rt_write_cstr", 2, [data, "rt_d_err_pfx"]],
            ['call-void', "rt_write_cstr", 2, cur_msg],
            ['call-void', "rt_write_cstr", 2, [data, "rt_d_nl"]],
            ['sys-void', exit_group, 1],
            [ret]
        ],
        [store, i64, ['i64->ptr', ['+', tc, 344]], 0, [load, i64, ['i64->ptr', sv], 0]],
        [store, i64, ['i64->ptr', ['+', tc, 352]], 0, [load, i64, ['i64->ptr', sv], 8]],
        [store, i64, ['i64->ptr', ['+', tc, 360]], 0, [load, i64, ['i64->ptr', sv], 16]],
        [store, i64, ['i64->ptr', ['+', tc, 376]], 0, [load, i64, ['i64->ptr', sv], 24]],
        [store, i64, ['i64->ptr', ['+', tc, 384]], 0, [load, i64, ['i64->ptr', sv], 32]],
        [store, i64, ['i64->ptr', ['+', tc, 392]], 0, [load, i64, ['i64->ptr', sv], 40]],
        [
            while,
            ['!=', ['$x6', ['+', tc, 69632], 0], 0],
            ['call-void', "rt_sb_unlock_locks", cur_msg],
            [
                '$x8',
                [
                    sb_ptr,
                    ['$x6', ['+', tc, 69632], 0],
                    is_n,
                    ['$x6', sb_ptr, 2376],
                    in_sblim,
                    ['tc-load', 'sb-stack-limit'],
                    out_sblim,
                    ['$x6', sb_ptr, 216],
                    mw,
                    ['val->i64', cur_msg],
                    mobj,
                    ['and', mw, -8],
                    ns0,
                    ['tc-load', 'nursery-start'],
                    ne0,
                    ['tc-load', 'nursery-end'],
                    os0,
                    ['tc-load', 'old-start'],
                    oe0,
                    ['tc-load', 'old-end']
                ],
                [
                    '$x11',
                    ['and', ['!=', in_sblim, 0], ['!=', in_sblim, out_sblim]],
                    ['tc-store', 'sb-stack-limit', 0],
                    ['sys-void', munmap, ['-', in_sblim, 131072], 16777216]
                ],
                [
                    '$x15',
                    [
                        'or',
                        ['and', ['!=', ns0, 0], ['u>=', mobj, ns0], ['u<', mobj, ne0]],
                        ['and', ['!=', os0, 0], ['u>=', mobj, os0], ['u<', mobj, oe0]]
                    ],
                    cur_msg,
                    [data, "rt_d_msg_user"]
                ],
                [
                    '$x13',
                    is_n,
                    [
                        '$x9',
                        [j0, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_job"]], 0]],
                        [
                            '$x12',
                            j0,
                            [
                                'let',
                                [
                                    [
                                        '$x2',
                                        jn,
                                        ['$x6', j0, 8],
                                        nw,
                                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0]
                                    ],
                                    [done_p, ptr, ['i64->ptr', ['sym-addr', "rt_pool_l0_done"]]]
                                ],
                                [xchg, i64, ['i64->ptr', j0], 16, jn],
                                [
                                    while,
                                    ['==', 1, 1],
                                    [
                                        '$x9',
                                        [d, ['load-acq', i64, done_p, 0]],
                                        ['if', ['u>=', d, nw], [break]],
                                        ['sys-void', futex, ['sym-addr', "rt_pool_l0_done"], 128, d, 0, 0, 0]
                                    ]
                                ],
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_job"]], 0, 0],
                                [
                                    '$x9',
                                    [out_a, ['$x6', j0, 40], mbytes, ['$x6', j0, 48], k, 0],
                                    [
                                        '$x12',
                                        out_a,
                                        [
                                            while,
                                            ['<', k, jn],
                                            [
                                                '$x9',
                                                [e, [loadx, i64, ['i64->ptr', out_a], k, 8, 0]],
                                                [
                                                    'if',
                                                    ['or', ['==', ['and', e, 7], 1], ['==', ['and', e, 7], 3]],
                                                    ['call-void', "rt_w2p_msg_free", ['and', e, -8]]
                                                ]
                                            ],
                                            ['set!', k, ['+', k, 1]]
                                        ]
                                    ],
                                    ['$x12', mbytes, ['sys-void', munmap, j0, mbytes]]
                                ]
                            ]
                        ]
                    ],
                    [
                        '$x9',
                        [j1, [xchg, i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_job"]], 0, 0]],
                        ['$x12', j1, [xchg, i64, ['i64->ptr', j1], 16, ['$x6', j1, 8]]],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                '$x9',
                                [h, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_helpers"]], 0]],
                                ['if', ['==', h, 0], [break]],
                                ['sys-void', futex, ['sym-addr', "rt_pool_l1_helpers"], 128, h, 0, 0, 0]
                            ]
                        ],
                        [
                            '$x12',
                            j1,
                            [
                                '$x9',
                                [jn1, ['$x6', j1, 8], out_a, ['$x6', j1, 40], k, 0],
                                [
                                    '$x12',
                                    out_a,
                                    [
                                        while,
                                        ['<', k, jn1],
                                        [
                                            '$x9',
                                            [e, [loadx, i64, ['i64->ptr', out_a], k, 8, 0]],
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
    ]]].

%% Compact Wave 2 parallel work-stealing pool routines (part 4).
% local
xa_air_rt_w2p_pool_g_4() ->
    [
        [
            routine,
            "rt_w2p_apply_list_entry",
            nil,
            '->',
            [val],
            [
                'let*',
                [
                    ['$x2', tc0, ['tc-load', base], act, [load, i64, ['i64->ptr', ['+', tc0, 264]], 0]],
                    [sv, ptr, [alloca, 48]]
                ],
                [
                    '$x3',
                    sv,
                    0,
                    ['$x6', ['+', tc0, 344], 0],
                    8,
                    ['$x6', ['+', tc0, 352], 0],
                    16,
                    ['$x6', ['+', tc0, 360], 0],
                    24,
                    ['$x6', ['+', tc0, 376], 0],
                    32,
                    ['$x6', ['+', tc0, 384], 0],
                    40,
                    ['$x6', ['+', tc0, 392], 0]
                ],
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
                                '$x8',
                                [tc1, ['tc-load', base], act1, ['$x6', ['+', tc1, 264], 0]],
                                [store, i64, ['i64->ptr', ['+', tc1, 63392]], 0, 0],
                                ['$x12', act1, [store, i64, ['i64->ptr', act1], 96, 0]],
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
                    [
                        '$x2',
                        lo,
                        [sar, ['val->i64', [load, val, sp, 56]], 3],
                        hi,
                        [sar, ['val->i64', [load, val, sp, 64]], 3],
                        cnt,
                        ['-', hi, lo]
                    ],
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
                            [
                                '$x2',
                                oobj,
                                ['-', ['val->i64', out], 5],
                                ns,
                                ['tc-load', 'nursery-start'],
                                ne,
                                ['tc-load', 'nursery-end']
                            ]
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
                    ['$x2', w, ['val->i64', coll], sub, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]],
                    [iv, val, ['fix-word', [shl, idx, 3]]]
                ],
                ['$x14', ['==', sub, 104], [loadx, val, ['i64->ptr', ['-', w, 5]], idx, 8, 16]],
                ['$x14', ['==', sub, 136], [call, "rt_b_i64_vec_ref", coll, iv]],
                ['$x14', ['==', sub, 56], [call, "rt_b_f64_vec_ref", coll, iv]],
                ['$x14', ['==', sub, 88], [call, "rt_b_f32_vec_ref", coll, iv]],
                ['$x14', ['==', sub, 184], [call, "rt_b_i32_vec_ref", coll, iv]],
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
                    [
                        '$x2',
                        lo,
                        [sar, ['val->i64', [load, val, sp, 72]], 3],
                        hi,
                        [sar, ['val->i64', [load, val, sp, 80]], 3],
                        sub,
                        ['$x42', ['val->i64', xs]],
                        i,
                        lo
                    ]
                ],
                [
                    '$x11',
                    [
                        'and',
                        ['==', sub, 104],
                        ['==', ['$x6', ['-', ['val->i64', comb], 4], 8], ['sym-addr', "rt_b_add"]]
                    ],
                    [
                        while,
                        ['<', i, hi],
                        [
                            'let*',
                            [
                                [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', xs], 5]], i, 8, 16]],
                                [mv, val, ['call-clo', map_fn, el]],
                                ['$x2', aw, ['val->i64', acc], mw, ['val->i64', mv]]
                            ],
                            [
                                '$x13',
                                ['and', ['or', aw, mw], 7],
                                [
                                    'let-mv',
                                    [[sw, i64], [ov, b1]],
                                    ['add-ovf', aw, mw],
                                    ['if', ov, ['$x10', acc, ['call-clo', comb, acc, mv], acc, ['i64->val', sw]]]
                                ],
                                ['set!', acc, ['call-clo', comb, acc, mv]]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, acc]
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
                                        [el, val, ['fix-word', [shl, ['$x5', ['i64->ptr', ['+', ['-', ['val->i64', xs], 5], 16]], i], 3]]],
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
        ]
    ].

%% Compact Wave 2 parallel work-stealing pool routines (part 5).
% local
xa_air_rt_w2p_pool_g_5() ->
    [
        [
            routine,
            "rt_w2p_count_allowed_cpus",
            nil,
            i64,
            [
                '$x9',
                [fd, [sys, openat, -100, ['val->i64', [data, "rt_d_w2p_thread_status"]], 0, 0]],
                ['if', ['<', fd, 0], [ret, 0]],
                [
                    'let*',
                    [[buf, ptr, [alloca, 4096]], ['$x2', nr, [sys, read, fd, ['ptr->i64', buf], 4096], i, 0]],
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
                                    ['==', ['$x5', p, 12], 58]
                                ],
                                [
                                    'let',
                                    [[cnt, i64, 0]],
                                    ['$x23', i, 13],
                                    [
                                        while,
                                        ['<', i, nr],
                                        [
                                            '$x8',
                                            [c, ['$x5', buf, i], lc, ['or', c, 32]],
                                            ['if', ['==', c, 10], [ret, cnt]],
                                            [
                                                'if',
                                                ['and', ['>=', c, 48], ['<=', c, 57]],
                                                ['$x23', cnt, [popcnt, ['-', c, 48]]],
                                                [
                                                    'if',
                                                    ['and', ['>=', lc, 97], ['<=', lc, 102]],
                                                    ['$x23', cnt, [popcnt, ['-', lc, 87]]],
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
                        [while, ['and', ['<', i, nr], ['!=', ['$x5', buf, i], 10]], ['set!', i, ['+', i, 1]]],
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
            i64,
            [
                '$x9',
                [fd, [sys, openat, -100, ['val->i64', [data, "rt_d_w2p_cpu_online"]], 0, 0]],
                ['if', ['<', fd, 0], [ret, 4]],
                [
                    'let*',
                    [[buf, ptr, [alloca, 128]], [nr, i64, [sys, read, fd, ['ptr->i64', buf], 127]]],
                    ['sys-void', close, fd],
                    ['if', ['<=', nr, 0], [ret, 4]],
                    [
                        '$x9',
                        [cnt, 0, i, 0],
                        [
                            while,
                            ['<', i, nr],
                            [
                                '$x9',
                                [c, ['$x5', buf, i]],
                                [
                                    'if',
                                    ['and', ['>=', c, 48], ['<=', c, 57]],
                                    [
                                        '$x9',
                                        [a, 0],
                                        [
                                            while,
                                            ['and', ['<', i, nr], ['>=', ['$x5', buf, i], 48], ['<=', ['$x5', buf, i], 57]],
                                            ['set!', a, ['$x22', a, 10, ['-', ['$x5', buf, i], 48]]],
                                            ['set!', i, ['+', i, 1]]
                                        ],
                                        [
                                            'if',
                                            ['and', ['<', i, nr], ['==', ['$x5', buf, i], 45]],
                                            [
                                                'let',
                                                [[b, i64, 0]],
                                                ['set!', i, ['+', i, 1]],
                                                [
                                                    while,
                                                    ['and', ['<', i, nr], ['>=', ['$x5', buf, i], 48], ['<=', ['$x5', buf, i], 57]],
                                                    ['set!', b, ['$x22', b, 10, ['-', ['$x5', buf, i], 48]]],
                                                    ['set!', i, ['+', i, 1]]
                                                ],
                                                ['$x15', ['>=', b, a], cnt, ['+', cnt, ['+', ['-', b, a], 1]]]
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
            "rt_w2p_env_max_workers",
            nil,
            i64,
            [
                'let-mv',
                [[vp, i64], [vl, i64]],
                [call, "rt_w2p_env_get", ['val->i64', [data, "rt_d_w2p_env_max_workers"]], 23],
                ['if', ['or', ['==', vp, 0], ['==', vl, 0]], [ret, -1]],
                [
                    '$x9',
                    [acc, 0, i, 0],
                    [
                        while,
                        ['<', i, vl],
                        [
                            '$x9',
                            [ch, [zext, i64, [load, i8, ['i64->ptr', vp], i]]],
                            ['if', ['or', ['<', ch, 48], ['>', ch, 57]], [ret, 1]],
                            [
                                '$x9',
                                [d, ['-', ch, 48]],
                                [
                                    'if',
                                    ['or', ['u>', acc, 922337203685477580], ['and', ['==', acc, 922337203685477580], ['>', d, 7]]],
                                    [ret, 1]
                                ],
                                ['set!', acc, ['+', ['*', acc, 10], d]]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    ['if', ['==', acc, 0], [ret, 1]],
                    [ret, ['if', ['>', acc, 1024], 1024, acc]]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_worker_count",
            nil,
            i64,
            [
                '$x8',
                [
                    ncpu0,
                    [call, "rt_w2p_count_allowed_cpus"],
                    ncpu,
                    ['if', ['<=', ncpu0, 0], [call, "rt_w2p_count_online_cpus"], ncpu0],
                    base,
                    [call, "rt_w2p_pool_cap_of", ncpu],
                    env_tot,
                    [call, "rt_w2p_env_max_workers"]
                ],
                [
                    'if',
                    ['>=', env_tot, 1],
                    ['$x9', [ecap, ['-', env_tot, 1]], [ret, ['if', ['<', ecap, base], ecap, base]]]
                ],
                [ret, base]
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
                '$x8',
                [semi, [call, "rt_w2p_semi_sz"], wsz, ['if', ['u>', semi, 16777216], 16777216, semi]],
                ['if', ['u<', semi, 16777216], [ret, wsz, 34]],
                [
                    'if',
                    [
                        'and',
                        ['==', [load, i64, ['i64->ptr', ['sym-addr', "rt_opt_sbworker"]], 0], 0],
                        ['!=', [call, "rt_w1s_rlim_ge2", -1], 0]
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
            i64,
            [
                '$x9',
                [sc, [call, "rt_perm_alloc", 2688]],
                ['if', ['==', sc, 0], [ret, 0]],
                [
                    'let-mv',
                    [[ssz0, i64], [mfl0, i64]],
                    [call, "rt_w2p_pool_nursery_sz"],
                    [
                        '$x8',
                        [ssz, ssz0, mfl, mfl0, ns, [sys, mmap, 0, ssz, 3, mfl, -1, 0]],
                        [
                            '$x11',
                            ['and', ['or', ['<=', ns, 0], ['u>', ns, -4096]], ['!=', mfl, 34]],
                            ['$x10', ssz, 16777216, mfl, 34, ns, [sys, mmap, 0, ssz, 3, 34, -1, 0]]
                        ],
                        ['if', ['or', ['<=', ns, 0], ['u>', ns, -4096]], [ret, 0]],
                        ['if', ['==', mfl, 16418], ['call-void', "rt_w1s_thp_hint", ns, ssz, 0]],
                        [
                            '$x9',
                            [os, 0, oe, 0],
                            [
                                'if',
                                ['==', mfl, 16418],
                                [
                                    '$x8',
                                    [osz, [shl, ssz, 1], om, [sys, mmap, 0, osz, 3, 16418, -1, 0]],
                                    ['$x11', ['and', ['>', om, 0], ['u<=', om, -4096]], ['$x10', os, om, oe, ['+', om, osz]]]
                                ]
                            ],
                            [
                                'let',
                                [[sp, ptr, ['i64->ptr', sc]]],
                                [
                                    '$x3',
                                    sp,
                                    0,
                                    ns,
                                    8,
                                    ['+', ns, ssz],
                                    16,
                                    ssz,
                                    24,
                                    os,
                                    32,
                                    oe,
                                    40,
                                    os,
                                    48,
                                    0,
                                    56,
                                    0,
                                    64,
                                    ssz,
                                    72,
                                    ['+', sc, 80]
                                ],
                                [store, i64, ['i64->ptr', ['+', sc, 2128]], 0, 0],
                                [store, i64, ['i64->ptr', ['+', sc, 2136]], 0, 0],
                                [store, i64, ['i64->ptr', ['+', sc, 2144]], 0, 0],
                                [store, i64, ['i64->ptr', ['+', sc, 2152]], 0, 0],
                                [store, i64, ['i64->ptr', ['+', sc, 2672]], 0, 0],
                                [store, i64, ['i64->ptr', ['+', sc, 2680]], 0, 0],
                                [ret, sc]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Compact Wave 2 parallel work-stealing pool routines (part 6).
% local
xa_air_rt_w2p_pool_g_6() ->
    [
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
                    '$x12',
                    [load, i64, sc, 0],
                    ['call-void', "rt_w2p_sbin_release_all", 0],
                    [progn, ['$x3', sc, 56, 0, 64, 0], [store, i64, ['i64->ptr', ['+', tc, 69992]], 0, 0]]
                ],
                [
                    '$x12',
                    [load, i64, sc, 72],
                    [
                        progn,
                        ['call-void', "rt_w1s_fut_weak_release_all", tc, 0],
                        ['call-void', "rt_w2p_fut_drain_dead", tc]
                    ]
                ],
                ['$x3', sc, 104, 0, 112, 0, 120, 0, 128, 0, 136, 0, 144, 0],
                [store, i64, ['i64->ptr', ['+', tc, 73768]], 0, 0]
            ],
            [
                '$x9',
                [ns, ['tc-load', 'nursery-start'], ne, ['tc-load', 'nursery-end'], os, ['tc-load', 'old-start']],
                ['hp-set', ns],
                ['hl-set', ne],
                ['tc-store', 'old-bump', os],
                ['tc-store', 'gc-bytes-live', 0],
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
        ]
    ].

%% Compact Wave 2 parallel work-stealing pool routines (sub-part 7.1).
% local
xa_air_rt_w2p_pool_g_7_s1() ->
    [
        'let',
        [[sb, ptr, ['i64->ptr', save_buf]]],
        [
            '$x3',
            sb,
            0,
            ['hp-get'],
            8,
            ['hl-get'],
            16,
            ['tc-load', 'nursery-start'],
            24,
            ['tc-load', 'nursery-end'],
            32,
            ['tc-load', 'nursery-size'],
            40,
            ['tc-load', 'old-start'],
            48,
            ['tc-load', 'old-end'],
            56,
            ['tc-load', 'old-bump'],
            64,
            ['tc-load', 'old-alt-start'],
            72,
            ['tc-load', 'old-alt-end'],
            80,
            ['tc-load', 'semi-size'],
            88,
            ['tc-load', 'remset-buf'],
            96,
            ['tc-load', 'remset-count'],
            104,
            ['tc-load', 'remset-cap'],
            112,
            ['tc-load', 'arena-base'],
            120,
            ['tc-load', 'arena-depth'],
            128,
            ['tc-load', 'non-main']
        ],
        [store, val, sb, 136, ['tc-load', 'mv-roots', 0]],
        [store, val, sb, 144, ['tc-load', 'mv-roots', 1]],
        [store, val, sb, 152, ['tc-load', 'mv-roots', 2]],
        [store, val, sb, 160, ['tc-load', 'mv-roots', 3]],
        [store, val, sb, 168, ['tc-load', 'root-stash']],
        [
            '$x3',
            sb,
            176,
            ['tc-load', 'catch-top'],
            184,
            ['tc-load', 'mv-count'],
            192,
            ['tc-load', 'mv-marker'],
            200,
            sc,
            208,
            ['tc-load', sandbox],
            216,
            ['tc-load', 'sb-stack-limit'],
            224,
            ['$x6', ['+', tc, 69632], 0],
            232,
            [load, i64, ['i64->ptr', ['+', tc, 432]], 0],
            240,
            [load, i64, ['i64->ptr', ['+', tc, 69648]], 0],
            248,
            [load, i64, ['i64->ptr', ['+', tc, 69696]], 0],
            2304,
            [load, i64, ['i64->ptr', ['+', tc, 69704]], 0],
            2312,
            [load, i64, ['i64->ptr', ['+', tc, 69712]], 0],
            2320,
            [load, i64, ['i64->ptr', ['+', tc, 69720]], 0],
            2328,
            [load, i64, ['i64->ptr', ['+', tc, 69752]], 0],
            2336,
            [load, i64, ['i64->ptr', ['+', tc, 69760]], 0],
            2344,
            [load, i64, ['i64->ptr', ['+', tc, 69768]], 0],
            2352,
            [load, i64, ['i64->ptr', ['+', tc, 69776]], 0],
            2360,
            [load, i64, ['i64->ptr', ['+', tc, 69784]], 0],
            2368,
            [load, i64, ['i64->ptr', ['+', tc, 69792]], 0],
            2376,
            is_nest,
            2384,
            ['tc-load', 'arena-epoch'],
            2904,
            [load, i64, ['i64->ptr', ['+', tc, 73768]], 0]
        ],
        [progn, ['$x3', sb, 2936, ['tc-load', 'gc-bytes-live'], 2944, ['$x6', ['+', tc, 69992], 0]]],
        [
            impl,
            [
                apple,
                [
                    '$x3',
                    sb,
                    2912,
                    [load, i64, ['i64->ptr', ['+', tc, 73776]], 0],
                    2920,
                    [load, i64, ['i64->ptr', ['+', tc, 73784]], 0],
                    2928,
                    [load, i64, ['i64->ptr', ['+', tc, 73792]], 0]
                ]
            ]
        ],
        [
            'let',
            [[ad, i64, ['tc-load', 'arena-depth']]],
            [
                'if',
                ['>', ad, 0],
                [
                    '$x9',
                    [cad, ['if', ['>', ad, 64], 64, ad]],
                    [memcpy, ['i64->ptr', ['+', save_buf, 256]], ['i64->ptr', ['+', tc, 63424]], [shl, cad, 5]],
                    [
                        'if',
                        ['>', cad, 1],
                        [memcpy, ['i64->ptr', ['+', save_buf, 2392]], ['i64->ptr', ['+', tc, 72192]], [shl, cad, 3]]
                    ]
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
            ['tc-store', 'arena-epoch', 0],
            ['tc-store', 'non-main', 2],
            ['tc-store', sandbox, 0],
            [store, i64, ['i64->ptr', ['+', tc, 69632]], 0, save_buf],
            [store, i64, ['i64->ptr', ['+', tc, 432]], 0, 0],
            [store, i64, ['i64->ptr', ['+', tc, 69648]], 0, 0],
            [store, i64, ['i64->ptr', ['+', tc, 69696]], 0, 0],
            [store, i64, ['i64->ptr', ['+', tc, 69704]], 0, 0],
            [store, i64, ['i64->ptr', ['+', tc, 69712]], 0, 0],
            [progn, [store, i64, ['i64->ptr', ['+', tc, 69992]], 0, 0], ['tc-store', 'gc-bytes-live', 0]],
            [store, i64, ['i64->ptr', ['+', tc, 69720]], 0, 0],
            [store, i64, ['i64->ptr', ['+', tc, 69752]], 0, 0],
            [store, i64, ['i64->ptr', ['+', tc, 69760]], 0, 0],
            [store, i64, ['i64->ptr', ['+', tc, 69768]], 0, 0],
            [store, i64, ['i64->ptr', ['+', tc, 69776]], 0, 0],
            [store, i64, ['i64->ptr', ['+', tc, 69784]], 0, 0],
            [store, i64, ['i64->ptr', ['+', tc, 69792]], 0, 0],
            [store, i64, ['i64->ptr', ['+', tc, 73768]], 0, 0],
            [
                impl,
                [
                    apple,
                    [store, i64, ['i64->ptr', ['+', tc, 73776]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', tc, 73784]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', tc, 73792]], 0, 0]
                ]
            ],
            ['tc-store', 'catch-top', 0],
            ['tc-store', 'mv-count', 0],
            ['tc-store', 'mv-marker', 0],
            ['tc-store', 'mv-roots', 0, [nil]],
            ['tc-store', 'mv-roots', 1, [nil]],
            ['tc-store', 'mv-roots', 2, [nil]],
            ['tc-store', 'mv-roots', 3, [nil]],
            ['tc-store', 'root-stash', [nil]]
        ]
    ].

%% Compact Wave 2 parallel work-stealing pool routines (part 7).
% local
xa_air_rt_w2p_pool_g_7() ->
    [
        ([routine, "rt_w2p_pool_enter_steal", [['$x7', save_buf, is_nest]], '->', nil] ++ [
            [attrs, noguard],
            [
                '$x9',
                [sc, 0, tc, ['tc-load', base]],
                [
                    '$x13',
                    is_nest,
                    [
                        '$x9',
                        [sc0, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0]],
                        ['set!', sc, sc0],
                        [
                            '$x11',
                            ['==', sc, 0],
                            ['set!', sc, [call, "rt_w2p_pool_alloc_scratch"]],
                            ['if', ['==', sc, 0], ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]]],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0, sc]
                        ]
                    ],
                    [
                        progn,
                        ['set!', sc, [load, i64, ['i64->ptr', ['+', tc, 69640]], 0]],
                        [
                            '$x11',
                            ['==', sc, 0],
                            ['set!', sc, [call, "rt_w2p_pool_alloc_scratch"]],
                            ['if', ['==', sc, 0], ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]]],
                            [store, i64, ['i64->ptr', ['+', tc, 69640]], 0, sc]
                        ]
                    ]
                ],
                xa_air_rt_w2p_pool_g_7_s1()
            ]
        ])
    ].

%% Compact Wave 2 parallel work-stealing pool routines (part 8).
% local
xa_air_rt_w2p_pool_g_8() ->
    [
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
                        [store, i64, ['i64->ptr', ['+', tc, 69712]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 69992]], 0, 0]
                    ]
                ],
                [
                    '$x11',
                    ['!=', [load, i64, ['i64->ptr', ['+', tc, 69720]], 0], 0],
                    ['call-void', "rt_w1s_fut_weak_release_all", tc, 0],
                    ['call-void', "rt_w2p_fut_drain_dead", tc],
                    ['call-void', "rt_w1s_fut_weak_unmap_tab", tc]
                ],
                [
                    '$x3',
                    scp,
                    0,
                    ['tc-load', 'nursery-start'],
                    8,
                    ['tc-load', 'nursery-end'],
                    16,
                    ['tc-load', 'nursery-size'],
                    24,
                    ['tc-load', 'old-start'],
                    32,
                    ['tc-load', 'old-end'],
                    40,
                    ['tc-load', 'old-start'],
                    48,
                    ['tc-load', 'remset-buf'],
                    56,
                    ['tc-load', 'remset-cap'],
                    64,
                    ['tc-load', 'semi-size']
                ],
                [
                    '$x9',
                    [sa, ['tc-load', 'old-alt-start'], se, ['tc-load', 'old-alt-end']],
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
                ['tc-store', 'arena-epoch', [load, i64, sb, 2384]],
                [
                    '$x9',
                    [ad, [load, i64, sb, 120]],
                    ['tc-store', 'arena-depth', ad],
                    [
                        'if',
                        ['>', ad, 0],
                        [
                            '$x9',
                            [cad, ['if', ['>', ad, 64], 64, ad]],
                            [memcpy, ['i64->ptr', ['+', tc, 63424]], ['i64->ptr', ['+', save_buf, 256]], [shl, cad, 5]],
                            [
                                'if',
                                ['>', cad, 1],
                                [memcpy, ['i64->ptr', ['+', tc, 72192]], ['i64->ptr', ['+', save_buf, 2392]], [shl, cad, 3]]
                            ]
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
                [store, i64, ['i64->ptr', ['+', tc, 69792]], 0, [load, i64, sb, 2368]],
                [store, i64, ['i64->ptr', ['+', tc, 73768]], 0, [load, i64, sb, 2904]],
                [
                    progn,
                    ['tc-store', 'gc-bytes-live', [load, i64, sb, 2936]],
                    [store, i64, ['i64->ptr', ['+', tc, 69992]], 0, [load, i64, sb, 2944]]
                ],
                [
                    impl,
                    [
                        apple,
                        [store, i64, ['i64->ptr', ['+', tc, 73776]], 0, [load, i64, sb, 2912]],
                        [store, i64, ['i64->ptr', ['+', tc, 73784]], 0, [load, i64, sb, 2920]],
                        [store, i64, ['i64->ptr', ['+', tc, 73792]], 0, [load, i64, sb, 2928]]
                    ]
                ]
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
            [['$x7', enc, keep]],
            '->',
            [val],
            ['$x14', ['or', ['==', ['and', enc, 7], 0], ['==', enc, 7]], ['i64->val', enc]],
            [
                'let*',
                [[msg, i64, ['and', enc, -8]], [v, val, [call, "rt_w2p_xfer_unpack", msg]]],
                ['$x13', keep, ['call-void', "rt_w2p_msg_free", msg]],
                [ret, v]
            ]
        ]
    ].

%% Compact Wave 2 parallel work-stealing pool routines (part 9).
% local
xa_air_rt_w2p_pool_g_9() ->
    [
        [
            routine,
            "rt_w2p_pool_check_traps",
            [['$x7', out_arr, n, free_job, job, lock_addr]],
            '->',
            nil,
            [
                '$x9',
                [i, 0, found, -1],
                [
                    while,
                    ['<', i, n],
                    [
                        '$x9',
                        [e, ['load-acq', i64, ['i64->ptr', ['+', out_arr, [shl, i, 3]]], 0]],
                        ['$x11', ['==', ['and', e, 7], 3], ['set!', found, i], [break]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                ['if', ['<', found, 0], [ret]],
                [
                    '$x9',
                    [err_enc, [loadx, i64, ['i64->ptr', out_arr], found, 8, 0], j, 0],
                    [
                        while,
                        ['<', j, n],
                        [
                            'if',
                            ['!=', j, found],
                            [
                                '$x9',
                                [e, [loadx, i64, ['i64->ptr', out_arr], j, 8, 0]],
                                [
                                    'if',
                                    ['or', ['==', ['and', e, 7], 1], ['==', ['and', e, 7], 3]],
                                    ['call-void', "rt_w2p_msg_free", ['and', e, -8]]
                                ]
                            ]
                        ],
                        ['set!', j, ['+', j, 1]]
                    ],
                    ['$x12', free_job, ['sys-void', munmap, job, [load, i64, ['i64->ptr', job], 48]]],
                    [
                        '$x12',
                        lock_addr,
                        [progn, ['call-void', "rt_w2p_tc_lock_clr", 12], ['call-void', "rt_spin_unlock", lock_addr]]
                    ],
                    [
                        '$x9',
                        [one, ['ptr->i64', [alloca, 8]], tcr, ['tc-load', base]],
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
            "rt_w2p_pfold_take_err",
            [['$x7', res_arr, errj, nchunks, mbytes, job]],
            '->',
            [val],
            [
                '$x9',
                [err_enc, [loadx, i64, ['i64->ptr', res_arr], errj, 8, 0], j, ['+', errj, 1]],
                [storex, i64, ['i64->ptr', res_arr], errj, 8, 0, 0],
                [
                    while,
                    ['<', j, nchunks],
                    [
                        '$x9',
                        [e, [loadx, i64, ['i64->ptr', res_arr], j, 8, 0]],
                        [
                            'if',
                            ['or', ['==', ['and', e, 7], 1], ['==', ['and', e, 7], 3]],
                            ['call-void', "rt_w2p_msg_free", ['and', e, -8]]
                        ],
                        [storex, i64, ['i64->ptr', res_arr], j, 8, 0, 0]
                    ],
                    ['set!', j, ['+', j, 1]]
                ],
                ['$x12', mbytes, ['sys-void', munmap, job, mbytes]],
                [
                    '$x9',
                    [one, ['ptr->i64', [alloca, 8]], tcr, ['tc-load', base]],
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
                        ['_clr', i64, [call, "rt_w2p_pool_rec_clear"]]
                    ],
                    [ret, err_msg]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_rec_clear",
            nil,
            i64,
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
            [['$x7', kind, n, lock_to_unlk]],
            i64,
            [
                '$x9',
                [j, 0, in_a, 0, out_a, 0, mbytes, 0],
                [
                    'if',
                    ['<=', n, 126],
                    [
                        progn,
                        ['$x10', j, ['sym-addr', "rt_pool_l0_inline_job"], in_a, ['+', j, 64], out_a, ['+', j, 1088]]
                    ],
                    [
                        progn,
                        [
                            '$x11',
                            ['u>', n, 1048576],
                            [
                                '$x12',
                                lock_to_unlk,
                                [progn, ['call-void', "rt_w2p_tc_lock_clr", 4], ['call-void', "rt_spin_unlock", lock_to_unlk]]
                            ],
                            ['call-void', "rt_prim_oob"],
                            [ret, 0]
                        ],
                        ['$x10', mbytes, ['and', ['+', [shl, n, 4], 4159], -4096], j, [sys, mmap, 0, mbytes, 3, 34, -1, 0]],
                        [
                            '$x11',
                            ['or', ['<=', j, 0], ['u>', j, -4096]],
                            [
                                '$x12',
                                lock_to_unlk,
                                [progn, ['call-void', "rt_w2p_tc_lock_clr", 4], ['call-void', "rt_spin_unlock", lock_to_unlk]]
                            ],
                            ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                            [ret, 0]
                        ],
                        ['$x10', in_a, ['+', j, 64], out_a, ['+', in_a, [shl, n, 3]]]
                    ]
                ],
                [
                    'let',
                    [[jp, ptr, ['i64->ptr', j]]],
                    ['$x3', jp, 0, kind, 8, n, 16, 0, 24, 0, 32, in_a, 40, out_a, 48, mbytes],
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
                [ret, ['$alien:sym:true']]
            ]
        ],
        [
            routine,
            "rt_w2p_is_ok_sym",
            [[x, val]],
            i64,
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
            [[payload, val], ['$x7', is_err, allow_small]],
            '->',
            [i64, i64],
            [
                '$x13',
                is_err,
                [
                    '$x9',
                    [pw, ['val->i64', payload]],
                    ['if', ['or', ['==', ['and', pw, 7], 0], ['==', pw, 7]], [ret, pw, 1]]
                ]
            ],
            [
                'let-mv',
                [[msg, i64], [st, i64]],
                [call, "rt_w2p_xfer_pack_opt", payload, allow_small],
                ['$x12', msg, [ret, ['or', msg, ['if', ['==', is_err, 0], 1, 3]], 1]],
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
        ]
    ].

%% Compact Wave 2 parallel work-stealing pool routines (part 10).
% local
xa_air_rt_w2p_pool_g_10() ->
    [
        [
            routine,
            "rt_pool_exec_task",
            [['$x7', job, idx]],
            '->',
            nil,
            [
                'let*',
                [
                    [jp, ptr, ['i64->ptr', job]],
                    ['$x2', kind, [load, i64, jp, 0], in_a, [load, i64, jp, 32]],
                    [wclo, val, [nil]]
                ],
                [
                    'if',
                    ['==', kind, 5],
                    [
                        '$x9',
                        [msg, [loadx, i64, ['i64->ptr', in_a], idx, 8, 0]],
                        [
                            '$x12',
                            msg,
                            [
                                '$x9',
                                [
                                    dst,
                                    [loadx, i64, ['i64->ptr', [load, i64, jp, 40]], idx, 8, 0],
                                    n,
                                    [load, i64, ['i64->ptr', msg], 32]
                                ],
                                [memcpy, ['i64->ptr', dst], ['i64->ptr', ['+', msg, 48]], n],
                                [call, "rt_w2p_xf_reloc_range", dst, n]
                            ]
                        ],
                        [ret]
                    ]
                ],
                [
                    '$x13',
                    kind,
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
                                    [
                                        '$x2',
                                        bounds,
                                        [loadx, i64, ['i64->ptr', in_a], idx, 8, 0],
                                        lo,
                                        [shr, bounds, 32],
                                        hi,
                                        ['and', bounds, 4294967295]
                                    ],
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
                                    [
                                        '$x2',
                                        bounds,
                                        [loadx, i64, ['i64->ptr', in_a], idx, 8, 0],
                                        lo,
                                        [shr, bounds, 32],
                                        hi,
                                        ['and', bounds, 4294967295]
                                    ],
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
                        ['$x2', is_err, ['if', ['!=', [call, "rt_w2p_is_ok_sym", tag], 0], 0, 1], pw, ['val->i64', payload]]
                    ],
                    [
                        'if',
                        ['and', ['==', is_err, 0], ['or', ['==', ['and', pw, 7], 0], ['==', pw, 7]]],
                        [
                            '$x9',
                            [out_a, [load, i64, ['i64->ptr', job], 40]],
                            ['store-rel', i64, ['i64->ptr', ['+', out_a, [shl, idx, 3]]], 0, pw],
                            ['call-void', "rt_w2p_pool_reset_scratch"]
                        ],
                        [
                            'let-mv',
                            [[enc, i64], [eok, i64]],
                            [call, "rt_w2p_pool_try_enc_opt", payload, is_err, 1],
                            [
                                '$x9',
                                [out_a, [load, i64, ['i64->ptr', job], 40]],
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
                        ['$x3', ['i64->ptr', blk], 8, ['if', ['==', ['arch-id'], 1], 16384, 4096], 16, 0],
                        ['call-void', "rt_w2p_msg_free", blk]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_fut_build_clo",
            [['$x7', blk, clear_env_first]],
            '->',
            [val],
            [
                'let*',
                [
                    [bp, ptr, ['i64->ptr', blk]],
                    [env_msg, i64, ['$x12', clear_env_first, [xchg, i64, bp, 32, 0], [load, i64, bp, 32]]],
                    [env_lst, val, [nil]]
                ],
                [
                    '$x12',
                    env_msg,
                    [
                        'let',
                        [[ev, val, [call, "rt_w2p_xfer_unpack", env_msg]]],
                        ['$x13', clear_env_first, [store, i64, ['i64->ptr', blk], 32, 0]],
                        ['call-void', "rt_w2p_msg_free", env_msg],
                        ['set!', env_lst, ev]
                    ]
                ],
                [
                    'let*',
                    [
                        [bp2, ptr, ['i64->ptr', blk]],
                        ['$x2', fn_p, [load, i64, bp2, 8], ar, [load, i64, bp2, 16], nenv, [load, i64, bp2, 24]],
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
        ]
    ].

%% Compact Wave 2 parallel work-stealing pool routines (part 11).
% local
xa_air_rt_w2p_pool_g_11() ->
    [[
        routine,
        "rt_w2p_exec_future_inline_try",
        [['$x7', blk, prev_blk]],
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
    ], [routine, "rt_pool_worker_entry", [[arg, i64]], '->', nil, [attrs, noguard], ['$x9', [l0_gen_seen, 0, trim_gen, ['if', ['!=', ['tc-load', 'old-start'], 0], 0, -1]], [while, ['==', 1, 1], [
        impl,
        [static, [progn]],
        [linux, ['$x12', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0], [break]]],
        [android, ['$x12', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0], [break]]],
        [apple, ['$x12', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0], [break]]]
    ], [
        '$x9',
        [l0_gen, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_gen"]], 0], did_work, 0],
        [
            'if',
            ['!=', l0_gen, l0_gen_seen],
            [
                '$x9',
                [j0, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_job"]], 0]],
                ['set!', l0_gen_seen, l0_gen],
                [
                    '$x12',
                    j0,
                    [
                        '$x9',
                        [jn, ['$x6', j0, 8]],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                '$x9',
                                [idx, [xadd, i64, ['i64->ptr', j0], 16, 1]],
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
            '$x9',
            [j1, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_job"]], 0]],
            [
                '$x12',
                j1,
                [
                    progn,
                    [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_helpers"]], 0, 1],
                    [
                        '$x9',
                        [j1b, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_job"]], 0]],
                        [
                            '$x12',
                            j1b,
                            [
                                '$x9',
                                [jn1, ['$x6', j1b, 8]],
                                [
                                    while,
                                    ['==', 1, 1],
                                    [
                                        '$x9',
                                        [idx, [xadd, i64, ['i64->ptr', j1b], 16, 1]],
                                        ['if', ['u>=', idx, jn1], [break]],
                                        ['call-void', "rt_pool_exec_task", j1b, idx],
                                        ['set!', did_work, 1],
                                        [
                                            '$x9',
                                            [p1, [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_done"]], 0, 1]],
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
                        '$x9',
                        [hp, [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_helpers"]], 0, -1]],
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
            '$x9',
            [ring, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_ring"]], 0]],
            [
                '$x12',
                ring,
                [
                    '$x9',
                    [
                        hd,
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_head"]], 0],
                        tl,
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_tail"]], 0]
                    ],
                    [
                        'if',
                        ['!=', hd, tl],
                        [
                            '$x9',
                            [flk, ['sym-addr', "rt_pool_fut_lock"], blk, 0],
                            ['call-void', "rt_spin_lock", flk],
                            ['call-void', "rt_w2p_tc_lock_set", 32],
                            [
                                '$x9',
                                [
                                    hd2,
                                    ['$x6', ['sym-addr', "rt_pool_fut_head"], 0],
                                    tl2,
                                    ['$x6', ['sym-addr', "rt_pool_fut_tail"], 0]
                                ],
                                [
                                    '$x11',
                                    ['!=', hd2, tl2],
                                    ['set!', blk, [loadx, i64, ['i64->ptr', ring], ['and', hd2, 255], 8, 0]],
                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_head"]], 0, ['+', hd2, 1]]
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
            '$x13',
            did_work,
            [
                '$x9',
                [sp, 0, got_w, 0],
                [
                    while,
                    ['<', sp, 256],
                    [
                        '$x11',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_gen"]], 0], l0_gen_seen],
                        ['set!', got_w, 1],
                        [break]
                    ],
                    [
                        '$x12',
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_job"]], 0],
                        [progn, ['set!', got_w, 1], [break]]
                    ],
                    [
                        '$x9',
                        [r2, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_ring"]], 0]],
                        [
                            '$x11',
                            [
                                'and',
                                ['!=', r2, 0],
                                [
                                    '!=',
                                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_head"]], 0],
                                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_tail"]], 0]
                                ]
                            ],
                            ['set!', got_w, 1],
                            [break]
                        ]
                    ],
                    ['spin-hint'],
                    ['set!', sp, ['+', sp, 1]]
                ],
                [
                    '$x13',
                    got_w,
                    [
                        '$x9',
                        [ws2, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_wake_seq"]], 0]],
                        [
                            'if',
                            [
                                'and',
                                ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_gen"]], 0], l0_gen_seen],
                                ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_job"]], 0], 0]
                            ],
                            [
                                '$x9',
                                [r3, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_ring"]], 0]],
                                [
                                    '$x15',
                                    [
                                        'or',
                                        ['==', r3, 0],
                                        [
                                            '==',
                                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_head"]], 0],
                                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_tail"]], 0]
                                        ]
                                    ],
                                    trim_gen,
                                    [call, "rt_w2p_pool_park", ws2, trim_gen, l0_gen_seen]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]], ['call-void', "rt_w2p_poa_drop", ['+', ['tc-load', base], 69952]]]]].

%% Compact Wave 2 parallel work-stealing pool routines (part 12).
% local
xa_air_rt_w2p_pool_g_12() ->
    [
        [
            routine,
            "rt_w2p_pool_park",
            [['$x7', ws2, trim_gen, gen]],
            i64,
            [
                '$x11',
                ['and', ['>=', trim_gen, 0], ['!=', trim_gen, gen]],
                [
                    '$x12',
                    [call, "rt_w2p_pool_park_grace", ws2],
                    [ret, [call, "rt_w2p_pool_park_trim", trim_gen, gen]]
                ],
                [ret, trim_gen]
            ],
            [
                impl,
                [static, ['sys-void', futex, ['sym-addr', "rt_pool_wake_seq"], 128, ws2, 0, 0, 0]],
                [
                    linux,
                    [
                        '$x13',
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0],
                        ['sys-void', futex, ['sym-addr', "rt_pool_wake_seq"], 128, ws2, 0, 0, 0]
                    ]
                ],
                [
                    android,
                    [
                        '$x13',
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0],
                        ['sys-void', futex, ['sym-addr', "rt_pool_wake_seq"], 128, ws2, 0, 0, 0]
                    ]
                ],
                [
                    apple,
                    [
                        '$x13',
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0],
                        ['sys-void', futex, ['sym-addr', "rt_pool_wake_seq"], 128, ws2, 0, 0, 0]
                    ]
                ],
                [portable, ['sys-void', futex, ['sym-addr', "rt_pool_wake_seq"], 128, ws2, 0, 0, 0]]
            ],
            [ret, trim_gen]
        ],
        [
            routine,
            "rt_w2p_pool_park_grace",
            [[ws, i64]],
            i64,
            [
                impl,
                [
                    static,
                    [
                        'let',
                        [[ts, ptr, [alloca, 16]]],
                        ['$x3', ts, 0, 0, 8, 50000000],
                        [
                            ret,
                            [
                                select,
                                ['==', [sys, futex, ['sym-addr', "rt_pool_wake_seq"], 128, ws, ['ptr->i64', ts], 0, 0], -110],
                                1,
                                0
                            ]
                        ]
                    ]
                ],
                [portable, [ret, 1]]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_init_abort",
            [['$x7', spawned, plk]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, spawned],
            [
                'if',
                ['>', spawned, 0],
                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0, ['$x20', 1, spawned, 8]]
            ],
            ['call-void', "rt_spin_unlock", plk],
            [tailcall, "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]]
        ]
    ].

%% Compact Wave 2 parallel work-stealing pool routines (part 13).
% local
xa_air_rt_w2p_pool_g_13() ->
    [[routine, "rt_pool_ensure_init", nil, '->', nil, ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0], 0], [ret]], ['$x9', [plk, ['sym-addr', "rt_pool_lock"]], ['call-void', "rt_spin_lock", plk], [
        '$x11',
        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0], 0],
        ['call-void', "rt_spin_unlock", plk],
        [ret]
    ], ['let-mv', [[wsz0, i64], [mfl0, i64]], [call, "rt_w2p_pool_nursery_sz"], ['$x8', [
        cap,
        [call, "rt_w2p_pool_worker_count"],
        nw,
        ['if', ['>', cap, 7], 7, cap],
        nid,
        ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0],
        descs,
        ['ptr->i64', [alloca, 280]],
        i,
        0
    ], [
        '$x11',
        ['<=', cap, 0],
        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, 0],
        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0, 1],
        ['call-void', "rt_spin_unlock", plk],
        [ret]
    ], ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, nw], [
        while,
        ['<', i, nw],
        [
            '$x9',
            [blk, [sys, mmap, 0, 2228224, 3, 34, -1, 0]],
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
                                [
                                    '$x2',
                                    kb,
                                    [load, i64, dp, 0],
                                    kn,
                                    [load, i64, dp, 8],
                                    kw,
                                    [load, i64, dp, 16],
                                    ko,
                                    [load, i64, dp, 24],
                                    ke,
                                    [load, i64, dp, 32]
                                ]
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
                                [
                                    '$x2',
                                    kb,
                                    [load, i64, dp, 0],
                                    kn,
                                    [load, i64, dp, 8],
                                    kw,
                                    [load, i64, dp, 16],
                                    ko,
                                    [load, i64, dp, 24],
                                    ke,
                                    [load, i64, dp, 32]
                                ]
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
                '$x8',
                [wsz, wsz0, mfl, mfl0, ns, [sys, mmap, 0, wsz, 3, mfl, -1, 0]],
                [
                    '$x11',
                    ['and', ['or', ['<=', ns, 0], ['u>', ns, -4096]], ['!=', mfl, 34]],
                    ['$x10', wsz, 16777216, mfl, 34, ns, [sys, mmap, 0, wsz, 3, 34, -1, 0]]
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
                                    [
                                        '$x2',
                                        kb,
                                        [load, i64, dp, 0],
                                        kn,
                                        [load, i64, dp, 8],
                                        kw,
                                        [load, i64, dp, 16],
                                        ko,
                                        [load, i64, dp, 24],
                                        ke,
                                        [load, i64, dp, 32]
                                    ]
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
                    '$x9',
                    [os, 0, oe, 0],
                    [
                        'if',
                        ['==', mfl, 16418],
                        [
                            '$x8',
                            [osz, [shl, wsz, 1], om, [sys, mmap, 0, osz, 3, 16418, -1, 0]],
                            ['$x11', ['and', ['>', om, 0], ['u<=', om, -4096]], ['$x10', os, om, oe, ['+', om, osz]]]
                        ]
                    ],
                    [
                        'let*',
                        [
                            ['$x2', lid, [call, "rt_w2p_alloc_local_id"], tc, ['+', blk, 2097152]],
                            [tp, ptr, ['i64->ptr', tc]],
                            [dp, ptr, ['i64->ptr', ['+', descs, ['*', i, 40]]]]
                        ],
                        [
                            '$x3',
                            tp,
                            0,
                            tc,
                            8,
                            ['or', [shl, nid, 32], ['and', lid, 4294967295]],
                            16,
                            ns,
                            24,
                            ['+', ns, wsz],
                            32,
                            wsz,
                            40,
                            os,
                            48,
                            oe,
                            56,
                            os,
                            64,
                            0,
                            72,
                            0,
                            80,
                            wsz,
                            120,
                            0,
                            136,
                            0
                        ],
                        [store, val, tp, 232, [nil]],
                        [store, val, tp, 240, [nil]],
                        [store, val, tp, 248, [nil]],
                        [store, val, tp, 256, [nil]],
                        ['$x3', tp, 272, 2, 504, ['+', blk, 131072]],
                        [store, val, tp, 65480, [nil]],
                        [store, i64, tp, 69648, 0],
                        ['$x3', dp, 0, blk, 8, ns, 16, wsz, 24, os, 32, oe]
                    ]
                ]
            ]
        ],
        ['set!', i, ['+', i, 1]]
    ], ['set!', i, 0], [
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
                        [
                            '$x2',
                            blk,
                            [load, i64, dp, 0],
                            tc,
                            ['+', blk, 2097152],
                            hout,
                            ['ptr->i64', [alloca, 8]],
                            tid,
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
                            ['$x3', ep, 0, ['$x20', ['$x6', hout, 0], 1, 63], 8, tc]
                        ]
                    ],
                    [
                        'if',
                        ['<', tid, 0],
                        [
                            '$x9',
                            [k, i],
                            [
                                while,
                                ['<', k, nw],
                                [
                                    'let*',
                                    [
                                        [dp2, ptr, ['i64->ptr', ['+', descs, ['*', k, 40]]]],
                                        [
                                            '$x2',
                                            kb,
                                            [load, i64, dp2, 0],
                                            kn,
                                            [load, i64, dp2, 8],
                                            kw,
                                            [load, i64, dp2, 16],
                                            ko,
                                            [load, i64, dp2, 24],
                                            ke,
                                            [load, i64, dp2, 32]
                                        ]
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
                        [
                            '$x2',
                            blk,
                            [load, i64, dp, 0],
                            tc,
                            ['+', blk, 2097152],
                            hout,
                            ['ptr->i64', [alloca, 8]],
                            tid,
                            [call, "rt_pal_thread_spawn_tc", ['sym-addr', "rt_pool_worker_entry"], 0, tc, hout]
                        ]
                    ],
                    [
                        'if',
                        ['>=', tid, 0],
                        [
                            'let',
                            [[ep, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_lib_pool_thr"], [shl, i, 4]]]]],
                            ['$x3', ep, 0, ['$x6', hout, 0], 8, tc]
                        ]
                    ],
                    [
                        'if',
                        ['<', tid, 0],
                        [
                            '$x9',
                            [k, i],
                            [
                                while,
                                ['<', k, nw],
                                [
                                    'let*',
                                    [
                                        [dp2, ptr, ['i64->ptr', ['+', descs, ['*', k, 40]]]],
                                        [
                                            '$x2',
                                            kb,
                                            [load, i64, dp2, 0],
                                            kn,
                                            [load, i64, dp2, 8],
                                            kw,
                                            [load, i64, dp2, 16],
                                            ko,
                                            [load, i64, dp2, 24],
                                            ke,
                                            [load, i64, dp2, 32]
                                        ]
                                    ],
                                    ['if', ['and', ['!=', ko, 0], ['u>', ke, ko]], ['sys-void', munmap, ko, ['-', ke, ko]]],
                                    ['sys-void', munmap, kn, kw],
                                    ['sys-void', munmap, kb, 2228224]
                                ],
                                ['set!', k, ['+', k, 1]]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, i],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0, ['$x20', 1, i, 8]],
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
                        [
                            '$x2',
                            blk,
                            [load, i64, dp, 0],
                            tc,
                            ['+', blk, 2097152],
                            tid,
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
                                    ['$x3', ep, 0, tid, 8, tc]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['u>', tid, -4096],
                        [
                            '$x9',
                            [k, i],
                            [
                                while,
                                ['<', k, nw],
                                [
                                    'let*',
                                    [
                                        [dp2, ptr, ['i64->ptr', ['+', descs, ['*', k, 40]]]],
                                        [
                                            '$x2',
                                            kb,
                                            [load, i64, dp2, 0],
                                            kn,
                                            [load, i64, dp2, 8],
                                            kw,
                                            [load, i64, dp2, 16],
                                            ko,
                                            [load, i64, dp2, 24],
                                            ke,
                                            [load, i64, dp2, 32]
                                        ]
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
    ], [
        'store-rel',
        i64,
        ['i64->ptr', ['sym-addr', "rt_pool_inited"]],
        0,
        ['$x20', 1, ['if', ['==', mfl0, 16418], cap, nw], 8]
    ], ['call-void', "rt_spin_unlock", plk]]]]]].

%% Compact Wave 2 parallel work-stealing pool routines (part 14).
% local
xa_air_rt_w2p_pool_g_14() ->
    [[
        routine,
        "rt_w2p_pool_run_l0",
        [[job, i64]],
        '->',
        nil,
        [
            '$x8',
            [
                save_buf,
                ['ptr->i64', [alloca, 3088]],
                jn,
                [load, i64, ['i64->ptr', job], 8],
                slim,
                ['tc-load', 'stack-limit'],
                can_steal,
                [
                    'if',
                    ['or', ['==', slim, 0], ['and', ['u<=', slim, -8193], ['u>', ['fp-get'], ['+', slim, 8192]]]],
                    1,
                    0
                ]
            ],
            ['$x12', can_steal, ['call-void', "rt_w2p_pool_enter_steal", save_buf, 0]],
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
            [
                '$x12',
                can_steal,
                [
                    progn,
                    ['call-void', "rt_w2p_pool_grow", ['-', jn, 1]],
                    [
                        while,
                        ['==', 1, 1],
                        [
                            '$x9',
                            [idx, [xadd, i64, ['i64->ptr', job], 16, 1]],
                            ['if', ['u>=', idx, jn], [break]],
                            ['call-void', "rt_pool_exec_task", job, idx]
                        ]
                    ]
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
                        '$x9',
                        [d, ['load-acq', i64, done_p, 0]],
                        ['if', ['u>=', d, nw], [break]],
                        ['sys-void', futex, ['sym-addr', "rt_pool_l0_done"], 128, d, 0, 0, 0]
                    ]
                ]
            ],
            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_job"]], 0, 0],
            ['$x12', can_steal, ['call-void', "rt_w2p_pool_exit_steal", save_buf]]
        ]
    ], [routine, "rt_b_pmap", [[fn, val], [xs, val]], '->', [val], ['if', ['==', ['tc-load', sandbox], 2], [progn, ['call-void', "rt_sb_cap_err"], [ret, [nil]]]], [
        'if',
        ['!=', ['and', ['val->i64', fn], 7], 4],
        [progn, ['call-void', "rt_err_notfn"], [ret, [nil]]]
    ], [
        impl,
        [wasm32, [progn]],
        [
            portable,
            ['call-void', "rt_ext_bytes_prescan_no_host", ['val->i64', fn]],
            ['call-void', "rt_ext_bytes_prescan_no_host", ['val->i64', xs]]
        ]
    ], ['if', ['==', ['val->i64', xs], 7], [ret, [nil]]], ['let', [[cur, val, xs], [cnt, i64, 0]], [
        while,
        ['!=', ['val->i64', cur], 7],
        [
            'if',
            ['!=', ['and', ['val->i64', cur], 7], 1],
            [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]
        ],
        ['set!', cnt, ['+', cnt, 1]],
        ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
    ], [
        impl,
        [
            wasm32,
            [
                'let',
                [[racc, val, [nil]], [c3, val, xs]],
                [
                    while,
                    ['==', ['and', ['val->i64', c3], 7], 1],
                    [
                        'let',
                        [
                            [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', c3], 1]], 8]],
                            [tl, val, [load, val, ['i64->ptr', ['-', ['val->i64', c3], 1]], 16]]
                        ],
                        ['set!', c3, tl],
                        [
                            'let',
                            [
                                [
                                    rv,
                                    val,
                                    [
                                        'if',
                                        ['==', ['tc-load', 'arena-depth'], 0],
                                        ['call-clo', fn, hd],
                                        [call, "rt_w2p_wasm_call1", fn, hd]
                                    ]
                                ]
                            ],
                            ['set!', racc, [call, "rt_b_cons", rv, racc]]
                        ]
                    ]
                ],
                [ret, [call, "rt_b_reverse", racc]]
            ]
        ],
        [
            portable,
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
                '$x9',
                [use_pool, 0, l0lk, ['sym-addr', "rt_pool_l0_lock"]],
                [
                    '$x11',
                    ['and', ['!=', ['tc-load', 'non-main'], 2], ['==', [call, "rt_w2p_in_jit_call_p"], 0]],
                    ['call-void', "rt_w2p_enter_multicore"],
                    ['call-void', "rt_pool_ensure_init"],
                    [
                        'if',
                        ['>', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0], 0],
                        [
                            'let-mv',
                            [[old, i64], [ok, b1]],
                            [cas, i64, ['i64->ptr', l0lk], 0, 0, 1],
                            ['$x11', ok, ['call-void', "rt_w2p_tc_lock_set", 4], ['set!', use_pool, 1]]
                        ]
                    ]
                ],
                [
                    '$x12',
                    use_pool,
                    [
                        'let*',
                        [
                            ['$x2', job, [call, "rt_w2p_pool_prep_job", 0, cnt, l0lk], in_a, [load, i64, ['i64->ptr', job], 32]],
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
                            '$x8',
                            [
                                out_a,
                                [load, i64, ['i64->ptr', job], 40],
                                mbytes,
                                [load, i64, ['i64->ptr', job], 48],
                                local_out,
                                ['ptr->i64', [alloca, 1008]],
                                res_arr,
                                out_a
                            ],
                            [
                                '$x13',
                                mbytes,
                                [
                                    progn,
                                    [memcpy, ['i64->ptr', local_out], ['i64->ptr', out_a], [shl, cnt, 3]],
                                    ['set!', res_arr, local_out]
                                ]
                            ],
                            ['call-void', "rt_w2p_tc_lock_clr", 4],
                            ['call-void', "rt_spin_unlock", l0lk],
                            ['call-void', "rt_w2p_pool_check_traps", res_arr, cnt, ['$x12', mbytes, 1, 0], job, 0],
                            [
                                'let',
                                [[tc0, i64, ['tc-load', base]]],
                                [store, i64, ['i64->ptr', ['+', tc0, 69656]], 0, ['$x12', mbytes, job, 0]],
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
                                ['$x12', mbytes, ['sys-void', munmap, job, mbytes]],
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
    ]]]].

%% Compact Wave 2 parallel work-stealing pool routines (part 15).
% local
xa_air_rt_w2p_pool_g_15() ->
    [[routine, "rt_b_pmap_vec", [[fn, val], [v, val]], '->', [val], [
        'if',
        ['!=', ['and', ['val->i64', fn], 7], 4],
        [progn, ['call-void', "rt_err_notfn"], [ret, [nil]]]
    ], [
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
            impl,
            [wasm32, [progn]],
            [
                portable,
                ['call-void', "rt_ext_bytes_prescan_no_host", ['val->i64', fn]],
                ['call-void', "rt_ext_bytes_prescan_no_host", wv]
            ]
        ],
        [
            'let',
            [[n, i64, [load, i64, ['i64->ptr', ['-', wv, 5]], 8]]],
            ['if', ['==', n, 0], [ret, [call, "rt_w2p_alloc_vec_nil", 0]]],
            [
                impl,
                [
                    wasm32,
                    [
                        'let',
                        [[out, val, [call, "rt_w2p_alloc_vec_nil", n]], [i, i64, 0]],
                        [
                            while,
                            ['<', i, n],
                            [
                                'let*',
                                [
                                    [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', v], 5]], i, 8, 16]],
                                    [
                                        rv,
                                        val,
                                        [
                                            'if',
                                            ['==', ['tc-load', 'arena-depth'], 0],
                                            ['call-clo', fn, el],
                                            [call, "rt_w2p_wasm_call1", fn, el]
                                        ]
                                    ]
                                ],
                                [
                                    'call-void',
                                    "rt_rem_slot",
                                    ['+', ['-', ['val->i64', out], 5], ['+', 16, [shl, i, 3]]],
                                    ['val->i64', rv]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [ret, out]
                    ]
                ],
                [
                    portable,
                    [
                        '$x9',
                        [use_pool, 0, l0lk, ['sym-addr', "rt_pool_l0_lock"]],
                        [
                            '$x11',
                            [
                                'and',
                                ['!=', ['tc-load', sandbox], 2],
                                ['!=', ['tc-load', 'non-main'], 2],
                                ['>=', n, 4],
                                ['==', [call, "rt_w2p_in_jit_call_p"], 0]
                            ],
                            ['call-void', "rt_w2p_enter_multicore"],
                            ['call-void', "rt_pool_ensure_init"],
                            [
                                'if',
                                ['>', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0], 0],
                                [
                                    'let-mv',
                                    [[old, i64], [ok, b1]],
                                    [cas, i64, ['i64->ptr', l0lk], 0, 0, 1],
                                    ['$x11', ok, ['call-void', "rt_w2p_tc_lock_set", 4], ['set!', use_pool, 1]]
                                ]
                            ]
                        ],
                        [
                            '$x12',
                            use_pool,
                            [
                                'if',
                                ['<=', n, 126],
                                [
                                    '$x8',
                                    [job, [call, "rt_w2p_pool_prep_job", 0, n, l0lk], in_a, [load, i64, ['i64->ptr', job], 32], i, 0],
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
                                        '$x9',
                                        [out_a, [load, i64, ['i64->ptr', job], 40], local_out, ['ptr->i64', [alloca, 1008]]],
                                        [memcpy, ['i64->ptr', local_out], ['i64->ptr', out_a], [shl, n, 3]],
                                        ['call-void', "rt_w2p_tc_lock_clr", 4],
                                        ['call-void', "rt_spin_unlock", l0lk],
                                        ['call-void', "rt_w2p_pool_check_traps", local_out, n, 0, 0, 0],
                                        [ret, [call, "rt_w2p_pmap_vec_dec_direct", local_out, n]]
                                    ]
                                ],
                                [
                                    '$x8',
                                    [
                                        nw,
                                        [call, "rt_w2p_pool_chunk_workers"],
                                        nchunks,
                                        [shl, ['+', nw, 1], 1],
                                        job,
                                        [call, "rt_w2p_pool_prep_job", 3, nchunks, l0lk],
                                        in_a,
                                        [load, i64, ['i64->ptr', job], 32],
                                        c,
                                        0,
                                        prev,
                                        0
                                    ],
                                    [store, val, ['i64->ptr', job], 56, fn],
                                    [store, val, ['i64->ptr', job], 24, v],
                                    [
                                        while,
                                        ['<', c, nchunks],
                                        [
                                            'let',
                                            [[hi, i64, [udiv, ['*', ['+', c, 1], n], nchunks]]],
                                            [storex, i64, ['i64->ptr', in_a], c, 8, 0, ['$x28', prev, 32, hi]],
                                            ['set!', prev, hi]
                                        ],
                                        ['set!', c, ['+', c, 1]]
                                    ],
                                    ['call-void', "rt_w2p_pool_run_l0", job],
                                    [
                                        '$x9',
                                        [out_a, [load, i64, ['i64->ptr', job], 40], local_out, ['ptr->i64', [alloca, 256]]],
                                        [memcpy, ['i64->ptr', local_out], ['i64->ptr', out_a], [shl, nchunks, 3]],
                                        ['call-void', "rt_w2p_tc_lock_clr", 4],
                                        ['call-void', "rt_spin_unlock", l0lk],
                                        ['call-void', "rt_w2p_pool_check_traps", local_out, nchunks, 0, 0, 0],
                                        [ret, [call, "rt_w2p_pmap_vec_dec_chunks", local_out, nchunks, n]]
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
        ]
    ]], [
        routine,
        "rt_w2p_pool_rec_set",
        [['$x7', arr, m]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [[tc, i64, ['tc-load', base]]],
            [store, i64, ['i64->ptr', ['+', tc, 69656]], 0, 0],
            [store, i64, ['i64->ptr', ['+', tc, 69664]], 0, 0],
            [store, i64, ['i64->ptr', ['+', tc, 69672]], 0, arr],
            [store, i64, ['i64->ptr', ['+', tc, 69680]], 0, m],
            [store, i64, ['i64->ptr', ['+', tc, 69688]], 0, 0]
        ]
    ], [
        routine,
        "rt_w2p_pool_dec_par_p",
        [[e, i64]],
        i64,
        ['if', ['!=', ['and', e, 7], 1], [ret, 0]],
        [
            '$x9',
            [msg, ['and', e, -8]],
            ['$x12', ['$x6', msg, 40], [ret, 0]],
            [ret, [select, ['!=', [load, i64, ['i64->ptr', msg], 32], 0], 1, 0]]
        ]
    ]].

%% Compact Wave 2 parallel work-stealing pool routines (part 16).
% local
xa_air_rt_w2p_pool_g_16() ->
    [
        [
            routine,
            "rt_w2p_pool_decode_par",
            [['$x7', arr, m]],
            '->',
            [i64],
            ['if', ['<', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0], 2], [ret, 0]],
            [
                '$x9',
                [total, 0, k, 0, l0lk, ['sym-addr', "rt_pool_l0_lock"]],
                [
                    while,
                    ['<', k, m],
                    [
                        '$x9',
                        [e, [loadx, i64, ['i64->ptr', arr], k, 8, 0]],
                        ['$x12', [call, "rt_w2p_pool_dec_par_p", e], ['$x23', total, ['$x6', ['and', e, -8], 32]]]
                    ],
                    ['set!', k, ['+', k, 1]]
                ],
                ['if', ['or', ['u<', total, 65536], ['u>', total, 536870912]], [ret, 0]],
                [
                    'let-mv',
                    [[old, i64], [ok, b1]],
                    [cas, i64, ['i64->ptr', l0lk], 0, 0, 1],
                    ['if', ['not', ok], [ret, 0]]
                ],
                ['call-void', "rt_w2p_tc_lock_set", 4],
                [
                    '$x8',
                    [
                        base,
                        [call, "rt_alloc", total],
                        job,
                        [call, "rt_w2p_pool_prep_job", 5, m, l0lk],
                        in_a,
                        [load, i64, ['i64->ptr', job], 32],
                        out_a,
                        [load, i64, ['i64->ptr', job], 40],
                        off,
                        base
                    ],
                    ['set!', k, 0],
                    [
                        while,
                        ['<', k, m],
                        [
                            '$x9',
                            [e, [loadx, i64, ['i64->ptr', arr], k, 8, 0]],
                            [
                                '$x12',
                                [call, "rt_w2p_pool_dec_par_p", e],
                                [
                                    progn,
                                    [storex, i64, ['i64->ptr', in_a], k, 8, 0, ['and', e, -8]],
                                    [storex, i64, ['i64->ptr', out_a], k, 8, 0, off],
                                    ['$x23', off, ['$x6', ['and', e, -8], 32]]
                                ],
                                [storex, i64, ['i64->ptr', in_a], k, 8, 0, 0]
                            ]
                        ],
                        ['set!', k, ['+', k, 1]]
                    ],
                    ['call-void', "rt_w2p_pool_run_l0", job],
                    ['call-void', "rt_w2p_tc_lock_clr", 4],
                    ['call-void', "rt_spin_unlock", l0lk],
                    [ret, base]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_pool_dec_at",
            [['$x7', e, dst]],
            '->',
            [val],
            [
                '$x8',
                [msg, ['and', e, -8], root, ['$x6', msg, 24]],
                ['call-void', "rt_w2p_msg_free", msg],
                [
                    '$x14',
                    ['and', ['<', root, 0], ['!=', ['and', root, 7], 0]],
                    ['i64->val', ['+', root, ['xor', dst, -9223372036854775808]]]
                ],
                [ret, ['i64->val', root]]
            ]
        ],
        [
            routine,
            "rt_w2p_pmap_vec_dec_direct",
            [['$x7', arr, n]],
            '->',
            [val],
            ['call-void', "rt_w2p_pool_rec_set", arr, n],
            [
                'let*',
                [
                    [out, val, [call, "rt_w2p_alloc_vec_nil", n]],
                    ['$x2', off, [call, "rt_w2p_pool_decode_par", arr, n], k, 0]
                ],
                [
                    '$x12',
                    off,
                    [
                        while,
                        ['<', k, n],
                        [
                            '$x9',
                            [e, [loadx, i64, ['i64->ptr', arr], k, 8, 0]],
                            [
                                '$x12',
                                [call, "rt_w2p_pool_dec_par_p", e],
                                [
                                    '$x9',
                                    [sz, ['$x6', ['and', e, -8], 32]],
                                    [storex, i64, ['i64->ptr', arr], k, 8, 0, 5],
                                    [
                                        'let',
                                        [[dv, val, [call, "rt_w2p_pool_dec_at", e, off]]],
                                        [
                                            'call-void',
                                            "rt_rem_slot",
                                            ['+', ['-', ['val->i64', out], 5], ['+', 16, [shl, k, 3]]],
                                            ['val->i64', dv]
                                        ]
                                    ],
                                    ['$x23', off, sz]
                                ]
                            ]
                        ],
                        ['set!', k, ['+', k, 1]]
                    ]
                ],
                ['set!', k, 0],
                [
                    while,
                    ['<', k, n],
                    [
                        '$x9',
                        [e, [loadx, i64, ['i64->ptr', arr], k, 8, 0]],
                        [
                            'if',
                            ['!=', e, 5],
                            [
                                'let',
                                [[dv, val, [call, "rt_w2p_pool_dec_out", e, 0]]],
                                [storex, i64, ['i64->ptr', arr], k, 8, 0, 5],
                                [
                                    'call-void',
                                    "rt_rem_slot",
                                    ['+', ['-', ['val->i64', out], 5], ['+', 16, [shl, k, 3]]],
                                    ['val->i64', dv]
                                ]
                            ]
                        ]
                    ],
                    ['set!', k, ['+', k, 1]]
                ],
                [call, "rt_w2p_pool_rec_clear"],
                [ret, out]
            ]
        ],
        [
            routine,
            "rt_w2p_pmap_vec_put_chunk",
            [[out, val], [subv, val], [lo, i64]],
            '->',
            nil,
            [
                '$x9',
                [sn, [load, i64, ['i64->ptr', ['-', ['val->i64', subv], 5]], 8], si, 0],
                [
                    while,
                    ['<', si, sn],
                    [
                        'let',
                        [[el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', subv], 5]], si, 8, 16]]],
                        [
                            'call-void',
                            "rt_rem_slot",
                            ['+', ['-', ['val->i64', out], 5], ['+', 16, [shl, ['+', lo, si], 3]]],
                            ['val->i64', el]
                        ]
                    ],
                    ['set!', si, ['+', si, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_pmap_vec_dec_chunks",
            [['$x7', arr, nchunks, n]],
            '->',
            [val],
            ['call-void', "rt_w2p_pool_rec_set", arr, nchunks],
            [
                'let*',
                [
                    [out, val, [call, "rt_w2p_alloc_vec_nil", n]],
                    ['$x2', off, [call, "rt_w2p_pool_decode_par", arr, nchunks], ci, 0]
                ],
                [
                    '$x12',
                    off,
                    [
                        while,
                        ['<', ci, nchunks],
                        [
                            '$x9',
                            [e, [loadx, i64, ['i64->ptr', arr], ci, 8, 0]],
                            [
                                '$x12',
                                [call, "rt_w2p_pool_dec_par_p", e],
                                [
                                    '$x9',
                                    [sz, ['$x6', ['and', e, -8], 32]],
                                    [storex, i64, ['i64->ptr', arr], ci, 8, 0, 5],
                                    [
                                        'let',
                                        [[subv, val, [call, "rt_w2p_pool_dec_at", e, off]]],
                                        ['call-void', "rt_w2p_pmap_vec_put_chunk", out, subv, [udiv, ['*', ci, n], nchunks]]
                                    ],
                                    ['$x23', off, sz]
                                ]
                            ]
                        ],
                        ['set!', ci, ['+', ci, 1]]
                    ]
                ],
                ['set!', ci, 0],
                [
                    while,
                    ['<', ci, nchunks],
                    [
                        '$x9',
                        [e, [loadx, i64, ['i64->ptr', arr], ci, 8, 0]],
                        [
                            'if',
                            ['!=', e, 5],
                            [
                                'let',
                                [[subv, val, [call, "rt_w2p_pool_dec_out", e, 0]]],
                                [storex, i64, ['i64->ptr', arr], ci, 8, 0, 5],
                                ['call-void', "rt_w2p_pmap_vec_put_chunk", out, subv, [udiv, ['*', ci, n], nchunks]]
                            ]
                        ]
                    ],
                    ['set!', ci, ['+', ci, 1]]
                ],
                [call, "rt_w2p_pool_rec_clear"],
                [ret, out]
            ]
        ]
    ].

%% Compact Wave 2 parallel work-stealing pool routines (sub-part 17.1).
% local
xa_air_rt_w2p_pool_g_17_s1() ->
    ['$x9', [is_list, 0, n, 0, wx, ['val->i64', xs]], [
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
                '$x9',
                [sub, ['and', [load, i64, ['i64->ptr', ['-', wx, 5]], 0], 248]],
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
    ], ['if', ['==', n, 0], [ret, init]], [impl, [
        wasm32,
        [
            'let*',
            [
                [
                    '$x2',
                    k0,
                    [shr, n, 5],
                    nchunks,
                    ['if', ['<', k0, 1], 1, ['if', ['>', k0, 4096], 4096, k0]],
                    c,
                    0,
                    idx,
                    0
                ],
                [cur, val, xs],
                [total, val, init]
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
                            [
                                'let',
                                [
                                    [
                                        mv,
                                        val,
                                        [
                                            'if',
                                            ['==', ['tc-load', 'arena-depth'], 0],
                                            ['call-clo', map_fn, el],
                                            [call, "rt_w2p_wasm_call1", map_fn, el]
                                        ]
                                    ]
                                ],
                                [
                                    'set!',
                                    cacc,
                                    [
                                        'if',
                                        ['==', ['tc-load', 'arena-depth'], 0],
                                        ['call-clo', combine, cacc, mv],
                                        [call, "rt_w2p_wasm_call2", combine, cacc, mv]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', idx, ['+', idx, 1]]
                    ],
                    [
                        'if',
                        ['==', c, 0],
                        [
                            '$x10',
                            total,
                            cacc,
                            total,
                            [
                                'if',
                                ['==', ['tc-load', 'arena-depth'], 0],
                                ['call-clo', combine, total, cacc],
                                [call, "rt_w2p_wasm_call2", combine, total, cacc]
                            ]
                        ]
                    ]
                ],
                ['set!', c, ['+', c, 1]]
            ],
            [ret, total]
        ]
    ], [portable, [
        '$x8',
        [
            k0,
            [shr, n, 5],
            nchunks,
            ['if', ['<', k0, 1], 1, ['if', ['>', k0, 4096], 4096, k0]],
            use_pool,
            0,
            l0lk,
            ['sym-addr', "rt_pool_l0_lock"]
        ],
        [
            '$x11',
            [
                'and',
                ['!=', ['tc-load', sandbox], 2],
                ['!=', ['tc-load', 'non-main'], 2],
                ['>=', nchunks, 2],
                ['==', [call, "rt_w2p_in_jit_call_p"], 0]
            ],
            ['call-void', "rt_w2p_enter_multicore"],
            ['call-void', "rt_pool_ensure_init"],
            [
                'if',
                ['>', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0], 0],
                [
                    'let-mv',
                    [[old, i64], [ok, b1]],
                    [cas, i64, ['i64->ptr', l0lk], 0, 0, 1],
                    ['$x11', ok, ['call-void', "rt_w2p_tc_lock_set", 4], ['set!', use_pool, 1]]
                ]
            ]
        ],
        [
            '$x12',
            use_pool,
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
                    '$x8',
                    [
                        ctx,
                        ['ptr->i64', [alloca, 24]],
                        job,
                        [call, "rt_w2p_pool_prep_job", 4, nchunks, l0lk],
                        in_a,
                        [load, i64, ['i64->ptr', job], 32],
                        c,
                        0,
                        prev,
                        0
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
                            [storex, i64, ['i64->ptr', in_a], c, 8, 0, ['$x28', prev, 32, hi]],
                            ['set!', prev, hi]
                        ],
                        ['set!', c, ['+', c, 1]]
                    ],
                    ['call-void', "rt_w2p_pool_run_l0", job],
                    [
                        '$x8',
                        [
                            out_a,
                            [load, i64, ['i64->ptr', job], 40],
                            mbytes,
                            [load, i64, ['i64->ptr', job], 48],
                            local_out,
                            ['ptr->i64', [alloca, 1008]],
                            res_arr,
                            out_a
                        ],
                        [
                            '$x13',
                            mbytes,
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
                            [store, i64, ['i64->ptr', ['+', tc0, 69656]], 0, ['$x12', mbytes, job, 0]],
                            [store, i64, ['i64->ptr', ['+', tc0, 69664]], 0, mbytes],
                            [store, i64, ['i64->ptr', ['+', tc0, 69672]], 0, res_arr],
                            [store, i64, ['i64->ptr', ['+', tc0, 69680]], 0, nchunks],
                            [store, i64, ['i64->ptr', ['+', tc0, 69688]], 0, 0]
                        ],
                        [
                            'let',
                            [
                                [cvec, val, [call, "rt_w2p_alloc_vec_nil", nchunks]],
                                ['$x2', ci, 0, errj, -1],
                                [err_msg, val, [nil]]
                            ],
                            [
                                while,
                                ['<', ci, nchunks],
                                [
                                    '$x11',
                                    ['==', ['and', ['load-acq', i64, ['i64->ptr', ['+', res_arr, [shl, ci, 3]]], 0], 7], 3],
                                    ['set!', errj, ci],
                                    [break]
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
                                    ['$x12', mbytes, ['sys-void', munmap, job, mbytes]],
                                    ['let', [['_clr', i64, [call, "rt_w2p_pool_rec_clear"]]], ['set!', '_clr', 0]]
                                ],
                                ['set!', err_msg, [call, "rt_w2p_pfold_take_err", res_arr, errj, nchunks, mbytes, job]]
                            ],
                            [
                                'let',
                                [
                                    [acc, val, [load, val, ['i64->ptr', ['-', ['val->i64', cvec], 5]], 16]],
                                    [av2, val, [call, "rt_w2p_alloc_vec_nil", 2]],
                                    ['$x2', k, 1, kend, ['if', ['<', errj, 0], nchunks, errj]]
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
                                        [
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
                ['$x2', c, 0, idx, 0],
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
    ]]]].

%% Compact Wave 2 parallel work-stealing pool routines (part 17).
% local
xa_air_rt_w2p_pool_g_17() ->
    [
        ([routine, "rt_b_pfold", [[map_fn, val], [combine, val], [init, val], [xs, val]], '->', [val]] ++ [
            [
                'if',
                ['or', ['!=', ['and', ['val->i64', map_fn], 7], 4], ['!=', ['and', ['val->i64', combine], 7], 4]],
                [progn, ['call-void', "rt_err_notfn"], [ret, [nil]]]
            ],
            [
                impl,
                [wasm32, [progn]],
                [
                    portable,
                    ['call-void', "rt_ext_bytes_prescan_no_host", ['val->i64', map_fn]],
                    ['call-void', "rt_ext_bytes_prescan_no_host", ['val->i64', combine]],
                    ['call-void', "rt_ext_bytes_prescan_no_host", ['val->i64', init]],
                    ['call-void', "rt_ext_bytes_prescan_no_host", ['val->i64', xs]]
                ]
            ],
            ['if', ['==', ['val->i64', xs], 7], [ret, init]],
            xa_air_rt_w2p_pool_g_17_s1()
        ])
    ].

%% Compact Wave 2 parallel work-stealing pool routines (part 18).
% local
xa_air_rt_w2p_pool_g_18() ->
    [[routine, "rt_b_par_run", [[thunks, val]], '->', [val], ['let', [[wt, i64, ['val->i64', thunks]]], [
        'if',
        [
            'or',
            ['!=', ['and', wt, 7], 5],
            ['!=', ['and', [load, i64, ['i64->ptr', ['-', wt, 5]], 0], 248], 104]
        ],
        [progn, ['call-void', "rt_err_type"], [ret, [nil]]]
    ], [impl, [wasm32, [progn]], [portable, ['call-void', "rt_ext_bytes_prescan_no_host", wt]]], ['$x9', [n, [load, i64, ['i64->ptr', ['-', wt, 5]], 8], i, 0], [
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
    ], ['if', ['==', n, 0], [ret, [call, "rt_w2p_alloc_vec_nil", 0]]], [impl, [
        wasm32,
        [
            'let',
            [[out, val, [call, "rt_w2p_alloc_vec_nil", n]], [k, i64, 0]],
            [
                while,
                ['<', k, n],
                [
                    'let*',
                    [
                        [th, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', thunks], 5]], k, 8, 16]],
                        [
                            rv,
                            val,
                            ['if', ['==', ['tc-load', 'arena-depth'], 0], ['call-clo', th], [call, "rt_w2p_wasm_call0", th]]
                        ]
                    ],
                    [
                        'call-void',
                        "rt_rem_slot",
                        ['+', ['-', ['val->i64', out], 5], ['+', 16, [shl, k, 3]]],
                        ['val->i64', rv]
                    ]
                ],
                ['set!', k, ['+', k, 1]]
            ],
            [ret, out]
        ]
    ], [portable, ['if', ['and', ['!=', ['tc-load', sandbox], 2], ['>', n, 1], ['==', [call, "rt_w2p_in_jit_call_p"], 0]], [
        'if',
        ['!=', ['tc-load', 'non-main'], 2],
        [
            '$x9',
            [l0lk, ['sym-addr', "rt_pool_l0_lock"]],
            ['call-void', "rt_w2p_enter_multicore"],
            ['call-void', "rt_pool_ensure_init"],
            [
                'if',
                ['>', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0], 0],
                [
                    'let-mv',
                    [[old, i64], [ok, b1]],
                    [cas, i64, ['i64->ptr', l0lk], 0, 0, 1],
                    [
                        '$x11',
                        ok,
                        ['call-void', "rt_w2p_tc_lock_set", 4],
                        [
                            '$x8',
                            [job, [call, "rt_w2p_pool_prep_job", 1, n, l0lk], in_a, [load, i64, ['i64->ptr', job], 32], k, 0],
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
                                '$x8',
                                [
                                    out_a,
                                    [load, i64, ['i64->ptr', job], 40],
                                    mbytes,
                                    [load, i64, ['i64->ptr', job], 48],
                                    local_out,
                                    ['ptr->i64', [alloca, 1008]],
                                    res_arr,
                                    out_a
                                ],
                                [
                                    '$x13',
                                    mbytes,
                                    [
                                        progn,
                                        [memcpy, ['i64->ptr', local_out], ['i64->ptr', out_a], [shl, n, 3]],
                                        ['set!', res_arr, local_out]
                                    ]
                                ],
                                ['call-void', "rt_w2p_tc_lock_clr", 4],
                                ['call-void', "rt_spin_unlock", l0lk],
                                ['call-void', "rt_w2p_pool_check_traps", res_arr, n, ['$x12', mbytes, 1, 0], job, 0],
                                [
                                    'let',
                                    [[tc0, i64, ['tc-load', base]]],
                                    [store, i64, ['i64->ptr', ['+', tc0, 69656]], 0, ['$x12', mbytes, job, 0]],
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
                                        ['let', [[dv, val, [call, "rt_w2p_pool_dec_out", [loadx, i64, ['i64->ptr', res_arr], m, 8, 0], 0]]], [storex, i64, ['i64->ptr', res_arr], m, 8, 0, 0], [store, i64, ['i64->ptr', ['+', ['tc-load', base], 69688]], 0, ['+', m, 1]], ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', out], 5], ['+', 16, ['*', m, 8]]], ['val->i64', dv]]],
                                        ['set!', m, ['+', m, 1]]
                                    ],
                                    ['$x12', mbytes, ['sys-void', munmap, job, mbytes]],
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
            ['and', ['==', ['$x6', ['+', ['tc-load', base], 69632], 0], 0], ['<=', n, 16]],
            [
                '$x9',
                [l1lk, ['sym-addr', "rt_pool_l1_lock"]],
                [
                    'let-mv',
                    [[old, i64], [ok, b1]],
                    [cas, i64, ['i64->ptr', l1lk], 0, 0, 1],
                    [
                        '$x11',
                        ok,
                        ['call-void', "rt_w2p_tc_lock_set", 8],
                        [
                            'let*',
                            [
                                [j1, i64, ['sym-addr', "rt_pool_l1_inline_job"]],
                                [j1p, ptr, ['i64->ptr', j1]],
                                [
                                    '$x2',
                                    in_a,
                                    ['+', j1, 64],
                                    out_a,
                                    ['+', j1, 192],
                                    save_buf,
                                    ['ptr->i64', [alloca, 3088]],
                                    local_out,
                                    ['ptr->i64', [alloca, 128]],
                                    k,
                                    0
                                ]
                            ],
                            ['$x3', j1p, 0, 1, 8, n, 16, 0, 24, 0, 32, in_a, 40, out_a, 48, 0],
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
                                    '$x9',
                                    [idx, [xadd, i64, ['i64->ptr', j1], 16, 1]],
                                    ['if', ['u>=', idx, n], [break]],
                                    ['call-void', "rt_pool_exec_task", j1, idx],
                                    [
                                        '$x9',
                                        [p1, [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_done"]], 0, 1]],
                                        ['if', ['u>=', ['+', p1, 1], n], ['sys-void', futex, ['sym-addr', "rt_pool_l1_done"], 129, 2147483647, 0, 0, 0]]
                                    ]
                                ]
                            ],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    '$x9',
                                    [d, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_done"]], 0]],
                                    ['if', ['u>=', d, n], [break]],
                                    ['sys-void', futex, ['sym-addr', "rt_pool_l1_done"], 128, d, 0, 0, 0]
                                ]
                            ],
                            [xchg, i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_job"]], 0, 0],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    '$x9',
                                    [h, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l1_helpers"]], 0]],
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
                                        ['call-void', "rt_rem_slot", ['+', ['-', ['val->i64', out], 5], ['+', 16, ['*', m, 8]]], ['val->i64', dv]]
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
    ]], [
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
    ]]]]]]].

%% Compact Wave 2 parallel work-stealing pool routines (part 19).
% local
xa_air_rt_w2p_pool_g_19() ->
    [[routine, "rt_b_future", [[thunk, val]], '->', [val], [
        'if',
        ['!=', ['and', ['val->i64', thunk], 7], 4],
        [progn, ['call-void', "rt_err_notfn"], [ret, [nil]]]
    ], [
        impl,
        [
            wasm32,
            [
                'let',
                [[fp, i64, [call, "rt_alloc", 24]]],
                [store, i64, ['i64->ptr', fp], 0, 6320],
                [store, i64, ['i64->ptr', fp], 16, 1],
                ['call-void', "rt_rem_slot", ['+', fp, 8], ['val->i64', thunk]],
                [ret, ['i64->val', ['or', fp, 5]]]
            ]
        ],
        [
            portable,
            ['call-void', "rt_ext_bytes_prescan_no_host", ['val->i64', thunk]],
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
                '$x13',
                ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0],
                [
                    'let',
                    [[fp, i64, [call, "rt_alloc", 24]]],
                    [store, i64, ['i64->ptr', fp], 0, 6320],
                    [store, i64, ['i64->ptr', fp], 16, 1],
                    ['call-void', "rt_rem_slot", ['+', fp, 8], ['val->i64', thunk]],
                    [ret, ['i64->val', ['or', fp, 5]]]
                ]
            ],
            ['call-void', "rt_w2p_fut_gc_pressure"],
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
                        ['$x2', fn_p, [load, i64, cp, 8], ar, [load, i64, cp, 16], nenv, [load, i64, cp, 24]],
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
                                ['$x13', em, ['call-void', "rt_w2p_xfer_raise", es]],
                                ['set!', env_msg, em]
                            ]
                        ]
                    ],
                    [
                        '$x9',
                        [blk, [call, "rt_w2p_msg_alloc", 0]],
                        [
                            '$x13',
                            blk,
                            [
                                progn,
                                ['$x12', env_msg, ['call-void', "rt_w2p_msg_free", env_msg]],
                                ['call-void', "rt_gc_oom"],
                                [ret, [nil]]
                            ]
                        ],
                        [
                            'let',
                            [[bp, ptr, ['i64->ptr', blk]]],
                            [
                                '$x3',
                                bp,
                                0,
                                0,
                                8,
                                fn_p,
                                16,
                                ar,
                                24,
                                nenv,
                                32,
                                env_msg,
                                40,
                                0,
                                48,
                                ['tc-load', base],
                                56,
                                2,
                                64,
                                0,
                                72,
                                0
                            ]
                        ],
                        [
                            '$x9',
                            [
                                wreg,
                                [call, "rt_w1s_fut_weak_reg", ['-', ['val->i64', fval], 5], blk, 0],
                                flk,
                                ['sym-addr', "rt_pool_fut_lock"],
                                pushed,
                                0
                            ],
                            [
                                '$x12',
                                wreg,
                                [
                                    progn,
                                    ['call-void', "rt_spin_lock", flk],
                                    ['call-void', "rt_w2p_tc_lock_set", 32],
                                    [
                                        '$x9',
                                        [ring, [load, i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_ring"]], 0]],
                                        [
                                            '$x11',
                                            ['==', ring, 0],
                                            ['set!', ring, [call, "rt_perm_alloc_try", 2048]],
                                            ['if', ['!=', ring, 0], ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_ring"]], 0, ring]]
                                        ],
                                        [
                                            '$x12',
                                            ring,
                                            [
                                                '$x8',
                                                [hd, ['$x6', ['sym-addr', "rt_pool_fut_head"], 0], tl, ['$x6', ['sym-addr', "rt_pool_fut_tail"], 0]],
                                                [
                                                    '$x11',
                                                    ['<', ['-', tl, hd], 256],
                                                    [storex, i64, ['i64->ptr', ring], ['and', tl, 255], 8, 0, blk],
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_fut_tail"]], 0, ['+', tl, 1]],
                                                    ['set!', pushed, 1]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['call-void', "rt_w2p_tc_lock_clr", 32],
                                    ['call-void', "rt_spin_unlock", flk]
                                ]
                            ],
                            [
                                '$x12',
                                pushed,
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
                                    ['$x3', ['i64->ptr', blk], 8, ['if', ['==', ['arch-id'], 1], 16384, 4096], 16, 0],
                                    ['call-void', "rt_w2p_msg_free", blk],
                                    ['$x12', env_msg, ['call-void', "rt_w2p_msg_free", env_msg]],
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
        ]
    ]], [
        routine,
        "rt_b_futurep",
        [[x, val]],
        val,
        [
            'let',
            [[w, i64, ['val->i64', x]]],
            ['if', ['!=', ['and', w, 7], 5], [ret, [nil]]],
            [
                'if',
                ['==', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 176],
                [ret, ['$alien:sym:true']]
            ],
            [ret, [nil]]
        ]
    ], [
        routine,
        "rt_w2p_fut_gc_pressure",
        nil,
        '->',
        nil,
        [
            '$x9',
            [tab, ['$x6', ['+', ['tc-load', base], 69720], 0], sb, ['tc-load', sandbox]],
            ['if', ['==', tab, 0], [ret]],
            [
                '$x9',
                [flen, [load, i64, ['i64->ptr', tab], 8], fhd, [load, i64, ['i64->ptr', tab], 24]],
                [
                    'if',
                    ['and', ['!=', sb, 1], ['!=', sb, 2], ['>=', flen, 64], ['>=', flen, [shl, [shr, fhd, 32], 1]]],
                    [progn, ['tc-store', 'is-major', 1], ['call-void', "rt_gc_entry"]]
                ]
            ]
        ],
        ['call-void', "rt_w2p_fut_drain_dead", ['tc-load', base]]
    ], [
        routine,
        "rt_w2p_hold_gc_pressure",
        nil,
        '->',
        nil,
        [
            'let',
            [[sb, i64, ['tc-load', sandbox]]],
            [
                'if',
                ['and', ['!=', sb, 1], ['!=', sb, 2]],
                [
                    'let',
                    [[stats, ptr, ['i64->ptr', ['+', ['tc-load', base], 69704]]]],
                    [
                        'if',
                        ['or', ['u>=', [load, i64, stats, 0], 134217728], ['u>=', [load, i64, stats, 8], 256]],
                        [progn, ['tc-store', 'is-major', 1], ['call-void', "rt_gc_entry"]]
                    ]
                ]
            ]
        ],
        [tailcall, "rt_w2p_fut_gc_pressure"]
    ], [
        routine,
        "rt_w2p_fut_can_cache",
        [['$x7', fobj, blk]],
        i64,
        [
            'let',
            [[tc, i64, ['tc-load', base]]],
            ['if', ['!=', ['tc-load', 'arena-depth'], 0], [ret, 0]],
            ['$x12', ['$x6', ['+', tc, 69632], 0], [ret, 0]],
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
    ]].

%% Compact Wave 2 parallel work-stealing pool routines (part 20).
% local
xa_air_rt_w2p_pool_g_20() ->
    [[
        routine,
        "rt_w2p_fut_cache_and_free",
        [[fut, val], [res, val], ['$x7', blk, is_err]],
        '->',
        [val],
        [
            'let',
            [[fobj0, i64, ['-', ['val->i64', fut], 5]]],
            ['$x13', [call, "rt_w2p_fut_can_cache", fobj0, blk], [ret, res]],
            [
                '$x9',
                [flk, ['sym-addr', "rt_pool_fut_lock"], freed, 0],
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
                    '$x11',
                    ['!=', freed, 0],
                    ['call-void', "rt_w1s_fut_weak_unreg", blk],
                    ['call-void', "rt_w2p_fut_release_blk", blk]
                ],
                [ret, res]
            ]
        ]
    ], [routine, "rt_b_force", [[fut, val]], '->', [val], [impl, [
        wasm32,
        [
            'let',
            [[w, i64, ['val->i64', fut]]],
            [
                '$x11',
                [
                    'or',
                    ['!=', ['and', w, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 176]
                ],
                ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_not_fut"]],
                [ret, [nil]]
            ],
            [
                '$x9',
                [st, [load, i64, ['i64->ptr', ['-', w, 5]], 16]],
                ['if', ['==', st, 0], [ret, [load, val, ['i64->ptr', ['-', w, 5]], 8]]],
                [
                    '$x11',
                    ['==', st, 2],
                    ['call-void', "rt_fatal_str", [load, val, ['i64->ptr', ['-', w, 5]], 8]],
                    [ret, [nil]]
                ],
                [
                    'let*',
                    [
                        [th, val, [load, val, ['i64->ptr', ['-', w, 5]], 8]],
                        [
                            rv,
                            val,
                            ['if', ['==', ['tc-load', 'arena-depth'], 0], ['call-clo', th], [call, "rt_w2p_wasm_call0", th]]
                        ]
                    ],
                    [
                        '$x9',
                        [
                            fobj,
                            ['-', ['val->i64', fut], 5],
                            ns,
                            ['tc-load', 'nursery-start'],
                            ne,
                            ['tc-load', 'nursery-end'],
                            os,
                            ['tc-load', 'old-start'],
                            oe,
                            ['tc-load', 'old-end']
                        ],
                        [
                            '$x11',
                            [
                                'or',
                                ['and', ['!=', ns, 0], ['u>=', fobj, ns], ['u<', fobj, ne]],
                                ['and', ['!=', os, 0], ['u>=', fobj, os], ['u<', fobj, oe]]
                            ],
                            ['call-void', "rt_rem_slot", ['+', fobj, 8], ['val->i64', rv]],
                            [store, i64, ['i64->ptr', fobj], 16, 0]
                        ]
                    ],
                    [ret, rv]
                ]
            ]
        ]
    ], [
        portable,
        ['call-void', "rt_w2p_fut_drain_dead", ['tc-load', base]],
        [
            'let',
            [[w, i64, ['val->i64', fut]]],
            [
                '$x11',
                [
                    'or',
                    ['!=', ['and', w, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 176]
                ],
                ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_not_fut"]],
                [ret, [nil]]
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
                            '$x12',
                            [call, "rt_w2p_fut_can_cache", fobj0, 0],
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
                    '$x8',
                    [blk, st, bst, ['load-acq', i64, ['i64->ptr', blk], 0]],
                    [
                        '$x13',
                        bst,
                        [
                            progn,
                            [
                                '$x11',
                                ['==', ['tc-load', sandbox], 2],
                                ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_sb_fut"]],
                                [ret, [nil]]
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
                                                '$x8',
                                                [tc, ['tc-load', base], prev_blk, [load, i64, ['i64->ptr', ['+', tc, 69696]], 0]],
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
                            '$x11',
                            ['==', ['tc-load', sandbox], 2],
                            ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_sb_fut"]],
                            [ret, [nil]]
                        ],
                        ['sys-void', futex, blk, 128, bst, 0, 0, 0]
                    ],
                    [
                        '$x9',
                        [enc, ['load-acq', i64, ['i64->ptr', blk], 40]],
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
    ]]]].

%% Compact Wave 2 parallel work-stealing pool routines (part 21).
% local
xa_air_rt_w2p_pool_g_21() ->
    [
        [
            routine,
            "rt_w2p_wasm_arena_save",
            [[sbuf, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [
                    wasm32,
                    ['$x11', ['==', sbuf, 0], ['call-void', "rt_w2p_wasm_arena_unwind", 0], [ret]],
                    [
                        '$x8',
                        [tc, ['tc-load', base], d, ['tc-load', 'arena-depth'], cd, ['if', ['u>', d, 64], 64, d]],
                        [
                            '$x3',
                            ['i64->ptr', sbuf],
                            0,
                            ['$x6', ['+', tc, 70088], 0],
                            8,
                            cd,
                            16,
                            ['tc-load', 'arena-base'],
                            24,
                            ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']],
                            32,
                            ['tc-load', 'arena-epoch']
                        ],
                        [memcpy, ['i64->ptr', ['+', sbuf, 40]], ['i64->ptr', ['+', tc, 63424]], [shl, cd, 5]],
                        [
                            'if',
                            ['>', cd, 1],
                            [memcpy, ['i64->ptr', ['+', sbuf, 2088]], ['i64->ptr', ['+', tc, 72192]], [shl, cd, 3]]
                        ],
                        [store, i64, ['i64->ptr', ['+', tc, 70088]], 0, sbuf],
                        ['tc-store', 'arena-depth', 0],
                        ['tc-store', 'arena-base', 0],
                        ['tc-store', 'arena-epoch', 0],
                        [ret]
                    ]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_w2p_wasm_arena_restore",
            [[sbuf, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [
                    wasm32,
                    [
                        '$x8',
                        [
                            tc,
                            ['tc-load', base],
                            prev,
                            [load, i64, ['i64->ptr', sbuf], 0],
                            cd,
                            ['$x6', sbuf, 8],
                            abase,
                            ['$x6', sbuf, 16],
                            ep0,
                            ['$x6', sbuf, 24],
                            aep,
                            ['$x6', sbuf, 32]
                        ],
                        [store, i64, ['i64->ptr', ['+', tc, 70088]], 0, prev],
                        [memcpy, ['i64->ptr', ['+', tc, 63424]], ['i64->ptr', ['+', sbuf, 40]], [shl, cd, 5]],
                        [
                            'if',
                            ['>', cd, 1],
                            [memcpy, ['i64->ptr', ['+', tc, 72192]], ['i64->ptr', ['+', sbuf, 2088]], [shl, cd, 3]]
                        ],
                        ['tc-store', 'arena-depth', cd],
                        ['tc-store', 'arena-epoch', aep],
                        ['$x13', cd, [progn, ['tc-store', 'arena-base', 0], [ret]]],
                        [
                            'if',
                            ['!=', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], ep0],
                            [
                                '$x9',
                                [ns, ['tc-load', 'nursery-start'], i, 0],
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
                            '$x9',
                            [top, ['+', ['+', tc, 63424], [shl, ['-', cd, 1], 5]]],
                            [store, i64, ['i64->ptr', top], 16, ['or', ['$x6', top, 16], 1]]
                        ],
                        [ret]
                    ]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_w2p_wasm_arena_unwind",
            [[limit_ssp, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [
                    wasm32,
                    [
                        '$x8',
                        [tc, ['tc-load', base], node, ['$x6', ['+', tc, 70088], 0]],
                        [
                            while,
                            ['and', ['!=', node, 0], ['u<', node, limit_ssp]],
                            ['call-void', "rt_w2p_wasm_arena_restore", node],
                            ['set!', node, ['$x6', ['+', tc, 70088], 0]]
                        ],
                        [ret]
                    ]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_w2p_wasm_call0",
            [[th, val]],
            '->',
            [val],
            [
                impl,
                [
                    wasm32,
                    [
                        '$x9',
                        [sbuf, ['ptr->i64', [alloca, 2600]]],
                        ['call-void', "rt_w2p_wasm_arena_save", sbuf],
                        [
                            'let',
                            [[res, val, ['call-clo', th]]],
                            ['call-void', "rt_w2p_wasm_arena_restore", sbuf],
                            [ret, res]
                        ]
                    ]
                ],
                [portable, [ret, [nil]]]
            ]
        ],
        [
            routine,
            "rt_w2p_wasm_call1",
            [[fn, val], [a, val]],
            '->',
            [val],
            [
                impl,
                [
                    wasm32,
                    [
                        '$x9',
                        [sbuf, ['ptr->i64', [alloca, 2600]]],
                        ['call-void', "rt_w2p_wasm_arena_save", sbuf],
                        [
                            'let',
                            [[res, val, ['call-clo', fn, a]]],
                            ['call-void', "rt_w2p_wasm_arena_restore", sbuf],
                            [ret, res]
                        ]
                    ]
                ],
                [portable, [ret, [nil]]]
            ]
        ],
        [
            routine,
            "rt_w2p_wasm_call2",
            [[fn, val], [a, val], [b, val]],
            '->',
            [val],
            [
                impl,
                [
                    wasm32,
                    [
                        '$x9',
                        [sbuf, ['ptr->i64', [alloca, 2600]]],
                        ['call-void', "rt_w2p_wasm_arena_save", sbuf],
                        [
                            'let',
                            [[res, val, ['call-clo', fn, a, b]]],
                            ['call-void', "rt_w2p_wasm_arena_restore", sbuf],
                            [ret, res]
                        ]
                    ]
                ],
                [portable, [ret, [nil]]]
            ]
        ]
    ].

%% Raw compact work-stealing pool routine group for w2_par_pool.
% local
xa_air_rt_w2p_pool_raw() ->
    (xa_air_rt_w2p_pool_g_1() ++ (xa_air_rt_w2p_pool_g_2() ++ (xa_air_rt_w2p_pool_g_3() ++ (xa_air_rt_w2p_pool_g_4() ++ (xa_air_rt_w2p_pool_g_5() ++ (xa_air_rt_w2p_pool_g_6() ++ (xa_air_rt_w2p_pool_g_7() ++ (xa_air_rt_w2p_pool_g_8() ++ (xa_air_rt_w2p_pool_g_9() ++ (xa_air_rt_w2p_pool_g_10() ++ (xa_air_rt_w2p_pool_g_11() ++ (xa_air_rt_w2p_pool_g_12() ++ (xa_air_rt_w2p_pool_g_13() ++ (xa_air_rt_w2p_pool_g_14() ++ (xa_air_rt_w2p_pool_g_15() ++ (xa_air_rt_w2p_pool_g_16() ++ (xa_air_rt_w2p_pool_g_17() ++ (xa_air_rt_w2p_pool_g_18() ++ (xa_air_rt_w2p_pool_g_19() ++ (xa_air_rt_w2p_pool_g_20() ++ xa_air_rt_w2p_pool_g_21())))))))))))))))))))).

%% Public export returning Wave 2 parallel work-stealing pool Alien-S v2 routines (eagerly expanded).
xa_air_rt_w2p_pool_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_w2p_pool_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Lazy work-stealing pool routines expanded on demand only when reachable.
xa_air_rt_w2p_pool_routines_lazy() ->
    xa_air_rt_w1n_lazy_list(xa_air_rt_w2p_pool_raw(), w2p, nil, nil).


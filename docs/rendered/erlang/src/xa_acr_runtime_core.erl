% [Alien pure view (erlang) | 34 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_acr_rt_core_expand/1, xa_acr_rt_core_routines/0]).

%% Emit configuration parsing, simulator RNG, and TC cleanup routines.
% local
xa_acr_rt_core_env_and_tc_cleanup() ->
    [
        [
            routine,
            "rt_acr_parse_env_u64",
            [['$x7', key_ptr, key_len, def_val, min_val, max_val]],
            i64,
            [
                'let-mv',
                [[vp, i64], [vl, i64]],
                [call, "rt_w2p_env_get", key_ptr, key_len],
                ['$x14', ['or', ['==', vp, 0], ['<=', vl, 0]], def_val],
                [
                    '$x9',
                    [acc, 0, i, 0],
                    [
                        while,
                        ['<', i, vl],
                        [
                            '$x9',
                            [c, [zext, i64, [load, i8, ['i64->ptr', vp], i]]],
                            ['$x14', ['or', ['<', c, 48], ['>', c, 57]], def_val],
                            [
                                'if',
                                ['>', acc, 900000000000000000],
                                ['set!', acc, max_val],
                                [
                                    progn,
                                    ['set!', acc, ['+', ['*', acc, 10], ['-', c, 48]]],
                                    ['$x15', ['>', acc, max_val], acc, max_val]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    ['$x14', ['<', acc, min_val], min_val],
                    ['$x14', ['>', acc, max_val], max_val],
                    [ret, acc]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_parse_sim_seed",
            nil,
            i64,
            [
                'let-mv',
                [[vp, i64], [vl, i64]],
                [call, "rt_w2p_env_get", ['val->i64', [data, "acr_d_env_sim_seed"]], 19],
                ['if', ['or', ['==', vp, 0], ['<=', vl, 0]], [ret, 0]],
                [
                    '$x9',
                    [acc, 0, i, 0],
                    [
                        while,
                        ['<', i, vl],
                        [
                            '$x8',
                            [c, [zext, i64, [load, i8, ['i64->ptr', vp], i]], digit, ['-', c, 48]],
                            ['if', ['or', ['<', c, 48], ['>', c, 57]], [ret, 0]],
                            ['if', ['u>', acc, [udiv, ['-', -1, digit], 10]], [ret, 0]],
                            ['set!', acc, ['+', ['*', acc, 10], digit]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, acc]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_sim_rand",
            nil,
            i64,
            [
                '$x8',
                [
                    rp,
                    ['sym-addr', "acr_sim_rng"],
                    x0,
                    ['@l', rp, 0],
                    x1,
                    ['xor', x0, [shr, x0, 12]],
                    x2,
                    ['xor', x1, [shl, x1, 25]],
                    x3,
                    ['xor', x2, [shr, x2, 27]]
                ],
                ['@s', rp, 0, x3],
                [ret, ['*', x3, 2685821657736338717]]
            ]
        ],
        [
            routine,
            "rt_acr_scrub_qwords",
            [['$x7', p, n]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[i, i64, 0]],
                [
                    while,
                    ['<', i, n],
                    ['$x12', [loadx, i64, ['i64->ptr', p], i, 8, 0], [storex, i64, ['i64->ptr', p], i, 8, 0, 0]],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_scrub_tc",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['call-void', "rt_acr_scrub_qwords", tc, 64],
            ['call-void', "rt_acr_scrub_qwords", ['+', tc, 63392], 4],
            ['call-void', "rt_acr_scrub_qwords", ['+', tc, 65472], 8],
            ['call-void', "rt_acr_scrub_qwords", ['+', tc, 69632], 21],
            ['call-void', "rt_acr_scrub_qwords", ['+', tc, 69968], 4],
            ['call-void', "rt_acr_scrub_qwords", ['+', tc, 72704], 126],
            ['call-void', "rt_acr_scrub_qwords", ['+', tc, 122880], 16]
        ],
        [
            routine,
            "rt_acr_tc_ffi_release",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [cur, ['@l', ['+', tc, 70064], 0]],
                [
                    '$x12',
                    cur,
                    [
                        progn,
                        ['@s', ['+', tc, 70064], 0, 0],
                        ['@s', ['+', tc, 74224], 0, 0],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                '$x9',
                                [nxt, ['@l', cur, 0], sz, ['@l', cur, 8]],
                                [
                                    'if',
                                    ['==', sz, 1],
                                    [progn, ['@s', cur, 16, 0], ['@s', cur, 24, 0], ['@s', cur, 32, 0]],
                                    ['if', ['u>=', sz, 4096], ['sys-void', munmap, cur, sz]]
                                ],
                                ['set!', cur, nxt]
                            ]
                        ]
                    ]
                ]
            ],
            ['$x12', ['@l', ['+', tc, 70080], 0], ['@s', ['+', tc, 70080], 0, 0]],
            ['$x12', ['@l', ['+', tc, 73816], 0], ['@s', ['+', tc, 73816], 0, 0]],
            ['$x12', ['@l', ['+', tc, 73824], 0], ['@s', ['+', tc, 73824], 0, 0]]
        ]
    ].

%% Emit the cold-slot ledger and actor-region allocator.
% local
xa_acr_rt_core_slab_alloc() ->
    [
        [
            routine,
            "rt_acr_slab_cold_push_locked",
            [[stk, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x8',
                [cp, ['sym-addr', "acr_slab_cold_pages"], pg, ['@l', cp, 0]],
                [
                    'if',
                    ['or', ['==', pg, 0], ['>=', ['@l', pg, 8], 510]],
                    [
                        '$x9',
                        [np, [sys, mmap, 0, 4096, 3, 34, -1, 0]],
                        ['if', ['or', ['<=', np, 0], ['u>', np, -4096]], [ret]],
                        ['@s', np, 0, pg],
                        ['@s', np, 8, 0],
                        ['@s', cp, 0, np],
                        ['set!', pg, np]
                    ]
                ],
                [
                    '$x9',
                    [cnt, ['@l', pg, 8]],
                    [storex, i64, ['i64->ptr', pg], cnt, 8, 16, stk],
                    ['@s', pg, 8, ['+', cnt, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_slab_cold_pop_locked",
            nil,
            i64,
            [
                '$x8',
                [cp, ['sym-addr', "acr_slab_cold_pages"], pg, ['@l', cp, 0]],
                ['if', ['==', pg, 0], [ret, 0]],
                [
                    '$x9',
                    [cnt, ['@l', pg, 8]],
                    ['$x11', ['<=', cnt, 0], ['@s', cp, 0, ['@l', pg, 0]], ['sys-void', munmap, pg, 4096], [ret, 0]],
                    [
                        '$x8',
                        [ni, ['-', cnt, 1], stk, [loadx, i64, ['i64->ptr', pg], ni, 8, 16]],
                        [
                            'if',
                            ['==', ni, 0],
                            [progn, ['@s', cp, 0, ['@l', pg, 0]], ['sys-void', munmap, pg, 4096]],
                            ['@s', pg, 8, ni]
                        ],
                        [ret, stk]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_alloc_actor_region",
            nil,
            '->',
            [i64, i64, i64, i64],
            [attrs, noguard],
            [
                '$x8',
                [
                    ssz,
                    ['@gla', "acr_stack_bytes"],
                    nsz,
                    ['@gla', "acr_nursery_bytes"],
                    slab,
                    ['@gla', "acr_slab_enabled"]
                ],
                [
                    '$x13',
                    slab,
                    [
                        '$x8',
                        [
                            slot_sz,
                            ['$x40', ssz, ['if', ['==', ['arch-id'], 1], 147456, 135168], nsz],
                            m,
                            [sys, mmap, 0, slot_sz, 3, 34, -1, 0]
                        ],
                        ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0, 0, 0, 0]],
                        [
                            '$x11',
                            ['<', [sys, mprotect, m, ['if', ['==', ['arch-id'], 1], 16384, 4096], 0], 0],
                            ['sys-void', munmap, m, slot_sz],
                            [ret, 0, 0, 0, 0]
                        ],
                        ['$x8', [tc, ['+', m, ssz], ns, ['+', tc, 123008]], [ret, m, tc, ns, ['+', ns, nsz]]]
                    ]
                ],
                [
                    '$x8',
                    [
                        slot_sz,
                        ['$x40', ssz, nsz, ['if', ['==', ['arch-id'], 1], 16384, 12288]],
                        lk,
                        ['sym-addr', "acr_slab_lock"],
                        fp,
                        ['sym-addr', "acr_slab_free"],
                        stk,
                        0
                    ],
                    [
                        '$x8',
                        [
                            mw,
                            ['@l', ['+', ['tc-load', base], 122896], 0],
                            mslot,
                            ['if', ['!=', mw, 0], ['+', ['@l', mw, 48], 124064], 0]
                        ],
                        [
                            '$x12',
                            mslot,
                            [
                                '$x9',
                                [b, [call, "rt_acr_mag_pop", mslot, 112, 120, lk, ['sym-addr', "acr_slab_batches"]]],
                                ['$x12', b, ['$x9', [ns, ['+', b, 896]], [ret, ['-', ['-', b, ssz], 2560], 0, ns, ['+', ns, nsz]]]]
                            ]
                        ]
                    ],
                    ['call-void', "rt_acr_pool_lock", lk],
                    [
                        '$x9',
                        [b, [call, "rt_acr_glob_pop", fp, ['sym-addr', "acr_slab_batches"], 112, 120]],
                        [
                            '$x12',
                            b,
                            [
                                progn,
                                ['call-void', "rt_acr_slab_warm_add_locked", -1],
                                ['call-void', "rt_spin_unlock", lk],
                                ['$x9', [ns, ['+', b, 896]], [ret, ['-', ['-', b, ssz], 2560], 0, ns, ['+', ns, nsz]]]
                            ]
                        ]
                    ],
                    [
                        '$x9',
                        [cstk, [call, "rt_acr_slab_cold_pop_locked"]],
                        [
                            '$x12',
                            cstk,
                            [
                                progn,
                                ['call-void', "rt_spin_unlock", lk],
                                ['$x9', [ns, ['$x40', cstk, ssz, 3456]], [ret, cstk, 0, ns, ['+', ns, nsz]]]
                            ]
                        ]
                    ],
                    [
                        '$x9',
                        [chunk_sz, ['*', slot_sz, 256]],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                '$x9',
                                [cur, ['@gl', "acr_slab_cur"], 'end', ['@gl', "acr_slab_end"]],
                                [
                                    '$x11',
                                    ['and', ['!=', cur, 0], ['u<=', ['+', cur, slot_sz], 'end']],
                                    ['set!', stk, cur],
                                    ['@gs', "acr_slab_cur", ['+', cur, slot_sz]],
                                    ['call-void', "rt_spin_unlock", lk],
                                    [break]
                                ],
                                [
                                    '$x13',
                                    ['@gl', "acr_slab_growing"],
                                    [
                                        progn,
                                        ['@gsr', "acr_slab_growing", 1],
                                        ['call-void', "rt_spin_unlock", lk],
                                        [
                                            '$x9',
                                            [m, [sys, mmap, 0, chunk_sz, 3, 34, -1, 0]],
                                            ['call-void', "rt_acr_pool_lock", lk],
                                            ['@gsr', "acr_slab_growing", 0],
                                            [
                                                '$x11',
                                                ['or', ['<=', m, 0], ['u>', m, -4096]],
                                                ['call-void', "rt_spin_unlock", lk],
                                                [ret, 0, 0, 0, 0]
                                            ],
                                            [impl, ['acr-lib', ['call-void', "rt_acr_lib_track", m, chunk_sz]]],
                                            ['@gs', "acr_slab_end", ['+', m, chunk_sz]],
                                            ['@gs', "acr_slab_cur", ['+', m, slot_sz]],
                                            ['set!', stk, m],
                                            ['call-void', "rt_spin_unlock", lk],
                                            [break]
                                        ]
                                    ]
                                ],
                                ['call-void', "rt_spin_unlock", lk],
                                [
                                    '$x9',
                                    [spn, 0],
                                    [
                                        while,
                                        ['!=', ['@gla', "acr_slab_growing"], 0],
                                        [
                                            'if',
                                            ['<', spn, 64],
                                            [progn, ['spin-hint'], ['$x23', spn, 1]],
                                            [progn, ['sys-void', sched_yield], ['set!', spn, 0]]
                                        ]
                                    ]
                                ],
                                ['call-void', "rt_acr_pool_lock", lk]
                            ]
                        ]
                    ],
                    ['$x9', [ns, ['+', ['+', stk, ssz], 3456]], [ret, stk, 0, ns, ['+', ns, nsz]]]
                ]
            ]
        ]
    ].

%% Emit slot release and bounded slab reclamation on yield.
% local
xa_acr_rt_core_slab_release() ->
    [
        [
            routine,
            "rt_acr_free_actor_region",
            [['$x7', stk, tc, ns, rb, ssz]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['or', ['==', stk, 0], ['<=', ssz, 0]], [ret]],
            [
                '$x8',
                [
                    nsz,
                    ['@gla', "acr_nursery_bytes"],
                    slab,
                    ['@gla', "acr_slab_enabled"],
                    b,
                    ['+', ['+', stk, ssz], 2560],
                    cns,
                    ['if', ['==', slab, 0], ['+', tc, 123008], ['+', b, 896]]
                ],
                ['if', ['and', ['!=', ns, 0], ['!=', ns, cns]], ['call-void', "rt_acr_nur_free", ns, nsz]],
                ['if', ['and', ['!=', rb, 0], ['!=', rb, ['+', cns, nsz]]], ['sys-void', munmap, rb, 4096]],
                [
                    '$x12',
                    slab,
                    [
                        '$x8',
                        [
                            lk,
                            ['sym-addr', "acr_slab_lock"],
                            fp,
                            ['sym-addr', "acr_slab_free"],
                            mw,
                            ['@l', ['+', ['tc-load', base], 122896], 0],
                            mslot,
                            ['if', ['!=', mw, 0], ['+', ['@l', mw, 48], 124064], 0]
                        ],
                        [
                            '$x11',
                            ['!=', mslot, 0],
                            ['call-void', "rt_acr_mag_push", mslot, b, 112, 120, lk, ['sym-addr', "acr_slab_batches"]],
                            [ret]
                        ],
                        ['call-void', "rt_spin_lock", lk],
                        ['@s', b, 112, ['@l', fp, 0]],
                        ['@s', fp, 0, b],
                        ['call-void', "rt_acr_slab_warm_add_locked", 1],
                        ['call-void', "rt_spin_unlock", lk],
                        [ret]
                    ]
                ],
                [
                    'if',
                    ['==', tc, ['+', stk, ssz]],
                    ['sys-void', munmap, stk, ['$x40', ssz, ['if', ['==', ['arch-id'], 1], 147456, 135168], nsz]],
                    [progn, ['sys-void', munmap, tc, 131072], ['sys-void', munmap, stk, ssz]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_slab_warm_add_locked",
            [[delta, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[p, ptr, ['i64->ptr', ['sym-addr', "acr_slab_warm_count"]]]],
                ['store-rel', i64, p, 0, ['+', [load, i64, p, 0], delta]],
                [xadd, i64, ['i64->ptr', ['sym-addr', "acr_slab_act"]], 0, 1]
            ]
        ],
        [
            routine,
            "rt_acr_slab_detach_excess",
            [['$x7', gb, fp, keep]],
            i64,
            [
                '$x9',
                [bp, gb, sp, fp, room, keep],
                [
                    while,
                    ['>=', room, 32],
                    [
                        '$x9',
                        [b, ['@l', bp, 0]],
                        ['if', ['==', b, 0], [break]],
                        ['set!', bp, ['+', b, 120]],
                        ['$x24', room, 32]
                    ]
                ],
                [
                    '$x9',
                    [b, ['@l', bp, 0]],
                    [
                        '$x11',
                        ['!=', b, 0],
                        ['@s', bp, 0, ['@l', b, 120]],
                        ['call-void', "rt_acr_slab_warm_add_locked", -32],
                        [ret, b]
                    ]
                ],
                [
                    while,
                    ['>', room, 0],
                    [
                        '$x9',
                        [s, ['@l', sp, 0]],
                        ['if', ['==', s, 0], [ret, 0]],
                        ['set!', sp, ['+', s, 112]],
                        ['$x24', room, 1]
                    ]
                ],
                [
                    '$x9',
                    [s, ['@l', sp, 0]],
                    [
                        '$x12',
                        s,
                        [
                            '$x9',
                            [last, s, k, 1],
                            [
                                while,
                                ['and', ['<', k, 32], ['!=', ['@l', last, 112], 0]],
                                ['set!', last, ['@l', last, 112]],
                                ['set!', k, ['+', k, 1]]
                            ],
                            ['@s', sp, 0, ['@l', last, 112]],
                            ['@s', last, 112, 0],
                            ['call-void', "rt_acr_slab_warm_add_locked", ['-', 0, k]]
                        ]
                    ],
                    [ret, s]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_slab_reclaim_yield",
            [['$x7', w, wseq_s, dl, epfd]],
            i64,
            ['if', ['!=', ['@la', w, 32], wseq_s], [ret, 1]],
            [
                'if',
                ['>', dl, 0],
                [
                    'let',
                    [[now, i64, [call, "rt_acr_now_ns"]]],
                    ['if', ['or', ['<', now, 0], ['>=', now, dl]], [ret, 1]]
                ]
            ],
            [
                impl,
                ['acr-no-reactor', [progn]],
                [
                    portable,
                    ['if', ['>=', epfd, 0], ['if', ['>', [call, "rt_w1s_ppoll_fd", epfd, 1, 0], 0], [ret, 1]]]
                ]
            ],
            [ret, 0]
        ]
    ].

%% Set the idle reclaimer's optional epoll fd; no shard state exists in the actor-only variant.
% local
xa_acr_rt_core_idle_epfd() ->
    [
        impl,
        ['acr-no-reactor', [progn]],
        [
            portable,
            [
                'let*',
                [
                    [shs, i64, ['@gla', "acr_reactor_wshards"]],
                    [wid, i64, ['@l', w, 72]],
                    [
                        sh,
                        i64,
                        [
                            'if',
                            ['and', ['!=', shs, 0], ['>=', wid, 0], ['<', wid, ['@gla', "acr_reactor_nwshards"]]],
                            ['+', shs, [shl, wid, 7]],
                            0
                        ]
                    ]
                ],
                ['if', ['and', ['!=', sh, 0], ['>', ['@la', sh, 32], 0]], ['set!', epfd, ['@l', sh, 8]]]
            ]
        ]
    ].

%% Emit the idle slab reclamation path.
% local
xa_acr_rt_core_slab_idle() ->
    [[routine, "rt_acr_slab_reclaim_idle", [[w, i64], [wseq_s, i64], [dl, i64]], '->', nil, [attrs, noguard], ['if', ['==', ['@gla', "acr_slab_enabled"], 0], [progn, ['call-void', "rt_acr_msg_pool_trim_idle", w, wseq_s, dl, -1], ['call-void', "rt_acr_old_pool_trim_idle", w, wseq_s, dl, -1], [ret]]], ['let*', [[ssz, i64, ['@gla', "acr_stack_bytes"]], [nsz, i64, ['@gla', "acr_nursery_bytes"]], [slot_sz, i64, ['+', ['+', ssz, nsz], ['if', ['==', ['arch-id'], 1], 16384, 12288]]], [pcap, i64, ['@gla', "acr_pool_cap"]], [nw_r, i64, ['@gla', "acr_nworkers"]], [keep, i64, ['if', ['<=', pcap, 16], 0, ['if', ['>', nw_r, 16], [shl, nw_r, 2], 64]]], [warm, i64, ['sym-addr', "acr_slab_warm_count"]], [lk, i64, ['sym-addr', "acr_slab_lock"]], [gb, i64, ['sym-addr', "acr_slab_batches"]], [fp, i64, ['sym-addr', "acr_slab_free"]], [sp_buf, i64, ['ptr->i64', [alloca, 256]]], [epfd, i64, -1], [trim_ok, i64, 0]], xa_acr_rt_core_idle_epfd(), ['if', ['<=', pcap, 16], ['let', [[mslot, i64, ['+', ['@l', w, 48], 124064]]], [while, ['and', ['>', ['@l', mslot, 8], pcap], ['==', [call, "rt_acr_slab_reclaim_yield", w, wseq_s, dl, epfd], 0]], ['let*', [[b, i64, ['@l', mslot, 0]], [nxt, i64, ['@l', b, 112]], [s0, i64, ['-', ['-', b, ssz], 2560]]], ['@s', mslot, 0, nxt], ['@s', mslot, 8, ['-', ['@l', mslot, 8], 1]], ['call-void', "rt_acr_madvise_inward", s0, ['+', s0, slot_sz]], ['call-void', "rt_spin_lock", lk], ['call-void', "rt_acr_slab_cold_push_locked", s0], ['call-void', "rt_spin_unlock", lk]]]]], ['if', ['or', ['>', ['@la', warm, 0], keep], ['!=', ['@gla', "acr_tcp_batches"], 0]], ['set!', trim_ok, [call, "rt_acr_slab_trim_ready"]]], [while, ['and', ['!=', trim_ok, 0], ['>', ['@la', warm, 0], keep], ['==', [call, "rt_acr_slab_reclaim_yield", w, wseq_s, dl, epfd], 0]], ['let', [[batch, i64, 0], [cnt, i64, 0]], ['call-void', "rt_spin_lock", lk], ['if', ['and', ['==', ['@la', w, 32], wseq_s], ['>', ['@l', warm, 0], keep]], ['set!', batch, [call, "rt_acr_slab_detach_excess", gb, fp, keep]]], ['call-void', "rt_spin_unlock", lk], ['if', ['==', batch, 0], [break]], ['let', [[cur, i64, batch]], [while, ['!=', cur, 0], ['let', [[nxt, i64, ['@l', cur, 112]], [s0, i64, ['-', ['-', cur, ssz], 2560]]], ['call-void', "rt_acr_madvise_inward", s0, ['+', s0, slot_sz]], ['if', ['<', cnt, 32], [progn, [storex, i64, ['i64->ptr', sp_buf], cnt, 8, 0, s0], ['set!', cnt, ['+', cnt, 1]]], [progn, ['call-void', "rt_spin_lock", lk], ['call-void', "rt_acr_slab_cold_push_locked", s0], ['call-void', "rt_spin_unlock", lk]]], ['set!', cur, nxt]]]], ['if', ['>', cnt, 0], [progn, ['call-void', "rt_spin_lock", lk], ['let', [[j, i64, 0]], [while, ['<', j, cnt], ['call-void', "rt_acr_slab_cold_push_locked", [loadx, i64, ['i64->ptr', sp_buf], j, 8, 0]], ['set!', j, ['+', j, 1]]]], ['call-void', "rt_spin_unlock", lk]]]]], ['let', [[tlk, i64, ['sym-addr', "acr_tcp_lock"]], [tgb, i64, ['sym-addr', "acr_tcp_batches"]], [keep_b, i64, ['if', ['<=', pcap, 16], 0, ['if', ['>', nw_r, 16], [shr, ['+', nw_r, 15], 4], 2]]]], [while, ['and', ['!=', trim_ok, 0], ['!=', ['@la', tgb, 0], 0], ['==', [call, "rt_acr_slab_reclaim_yield", w, wseq_s, dl, epfd], 0]], ['let', [[tb, i64, 0]], ['call-void', "rt_spin_lock", tlk], ['if', ['==', ['@la', w, 32], wseq_s], ['let', [[prev, i64, 0], [cur, i64, ['@l', tgb, 0]], [seen, i64, 0]], [while, ['and', ['!=', cur, 0], ['<', seen, keep_b]], ['set!', prev, cur], ['set!', cur, ['@l', ['+', cur, 122952], 0]], ['set!', seen, ['+', seen, 1]]], ['if', ['and', ['!=', cur, 0], ['==', ['@l', ['+', cur, 122992], 0], 0]], ['let', [[nxt, i64, ['@l', ['+', cur, 122952], 0]]], ['if', ['==', prev, 0], ['@s', tgb, 0, nxt], ['@s', ['+', prev, 122952], 0, nxt]], ['@s', ['+', cur, 122952], 0, 0], ['set!', tb, cur]]]]], ['call-void', "rt_spin_unlock", tlk], ['if', ['==', tb, 0], [break]], ['let', [[c, i64, tb]], [while, ['!=', c, 0], ['let', [[nx, i64, ['@l', ['+', c, 122944], 0]]], ['call-void', "rt_acr_tc_drop_cold_pages", c], ['set!', c, nx]]]], ['@s', ['+', tb, 122992], 0, 1], ['call-void', "rt_spin_lock", tlk], ['let', [[tail, i64, ['@l', tgb, 0]]], ['if', ['==', tail, 0], ['@s', tgb, 0, tb], [progn, [while, ['!=', ['@l', ['+', tail, 122952], 0], 0], ['set!', tail, ['@l', ['+', tail, 122952], 0]]], ['@s', ['+', tail, 122952], 0, tb]]]], ['call-void', "rt_spin_unlock", tlk]]]], ['if', ['!=', trim_ok, 0], ['if', ['and', ['<=', ['@la', warm, 0], keep], ['==', [call, "rt_acr_slab_reclaim_yield", w, wseq_s, dl, epfd], 0]], ['@gsr', "acr_slab_trim_ns", 0]]], ['call-void', "rt_acr_msg_pool_trim_idle", w, wseq_s, dl, epfd], ['call-void', "rt_acr_old_pool_trim_idle", w, wseq_s, dl, epfd], ['call-void', "rt_acr_nur_pool_trim_idle", w, wseq_s, dl, epfd]]]].

%% Emit batch and TC acquisition plus cold-page advice.
% local
xa_acr_rt_core_tc_pool_get() ->
    [
        [
            routine,
            "rt_acr_glob_pop",
            [['$x7', fp, gbatch, link, blink]],
            i64,
            [
                '$x9',
                [h, ['@l', fp, 0]],
                ['$x11', ['!=', h, 0], ['@s', fp, 0, ['@l', ['+', h, link], 0]], [ret, h]]
            ],
            [
                '$x9',
                [b, ['@l', gbatch, 0]],
                ['if', ['==', b, 0], [ret, 0]],
                ['@s', gbatch, 0, ['@l', ['+', b, blink], 0]],
                ['@s', fp, 0, ['@l', ['+', b, link], 0]],
                [ret, b]
            ]
        ],
        [
            routine,
            "rt_acr_tc_bump",
            [[cp, i64]],
            i64,
            [
                while,
                ['==', 0, 0],
                [
                    '$x8',
                    [cur, ['@la', cp, 0], slot, ['and', cur, 63]],
                    ['if', ['or', ['==', cur, 0], ['==', slot, 32]], [ret, 0]],
                    [
                        'let-mv',
                        [['_old', i64], [ok, b1]],
                        [cas, i64, ['i64->ptr', cp], 0, cur, ['+', cur, 1]],
                        ['$x14', ok, ['+', ['-', cur, slot], ['*', slot, 135168]]]
                    ]
                ]
            ],
            [ret, 0]
        ],
        [
            routine,
            "rt_acr_tc_get_ex",
            nil,
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                '$x8',
                [
                    lk,
                    ['sym-addr', "acr_tcp_lock"],
                    fp,
                    ['sym-addr', "acr_tcp_free"],
                    batches,
                    ['sym-addr', "acr_tcp_batches"],
                    cp,
                    ['sym-addr', "acr_tcp_cur"],
                    mw,
                    ['@l', ['+', ['tc-load', base], 122896], 0],
                    mslot,
                    ['if', ['!=', mw, 0], ['+', ['@l', mw, 48], 124088], 0]
                ],
                [
                    '$x12',
                    mslot,
                    [
                        '$x9',
                        [tc, [call, "rt_acr_mag_pop", mslot, 122944, 122952, lk, batches]],
                        ['if', ['!=', tc, 0], [ret, tc, 0]]
                    ]
                ],
                [
                    'if',
                    ['and', ['==', ['@la', fp, 0], 0], ['==', ['@la', batches, 0], 0]],
                    ['$x9', [tc, [call, "rt_acr_tc_bump", cp]], ['if', ['!=', tc, 0], [ret, tc, 1]]]
                ],
                ['call-void', "rt_acr_pool_lock", lk],
                [
                    '$x9',
                    [tc, [call, "rt_acr_glob_pop", fp, batches, 122944, 122952]],
                    ['$x11', ['!=', tc, 0], ['call-void', "rt_spin_unlock", lk], [ret, tc, 0]]
                ],
                [
                    while,
                    ['==', 1, 1],
                    [
                        '$x9',
                        [tc, [call, "rt_acr_tc_bump", cp]],
                        ['$x11', ['!=', tc, 0], ['call-void', "rt_spin_unlock", lk], [ret, tc, 1]]
                    ],
                    [
                        '$x13',
                        ['@gl', "acr_tcp_growing"],
                        [
                            progn,
                            ['@gsr', "acr_tcp_growing", 1],
                            ['call-void', "rt_spin_unlock", lk],
                            [
                                '$x9',
                                [m, [sys, mmap, 0, 4325376, 3, 34, -1, 0]],
                                ['call-void', "rt_acr_pool_lock", lk],
                                ['@gsr', "acr_tcp_growing", 0],
                                ['$x11', ['or', ['<=', m, 0], ['u>', m, -4096]], ['call-void', "rt_spin_unlock", lk], [ret, 0, 0]],
                                [impl, ['acr-lib', ['call-void', "rt_acr_lib_track", m, ['or', 4325376, [shl, 1, 62]]]]],
                                ['@sr', cp, 0, ['+', m, 1]],
                                ['call-void', "rt_spin_unlock", lk],
                                [ret, m, 1]
                            ]
                        ]
                    ],
                    ['call-void', "rt_spin_unlock", lk],
                    [
                        '$x9',
                        [spn, 0],
                        [
                            while,
                            ['!=', ['@gla', "acr_tcp_growing"], 0],
                            [
                                'if',
                                ['<', spn, 64],
                                [progn, ['spin-hint'], ['$x23', spn, 1]],
                                [progn, ['sys-void', sched_yield], ['set!', spn, 0]]
                            ]
                        ]
                    ],
                    ['call-void', "rt_acr_pool_lock", lk]
                ],
                [ret, 0, 0]
            ]
        ],
        [
            routine,
            "rt_acr_tc_get",
            nil,
            i64,
            ['let-mv', [[tc, i64], ['_fresh', i64]], [call, "rt_acr_tc_get_ex"], [ret, tc]]
        ],
        [
            routine,
            "rt_acr_madvise_pages",
            [['$x7', lo, hi, pg]],
            i64,
            [
                '$x9',
                [a, ['and', ['+', lo, ['-', pg, 1]], ['-', 0, pg]], b, ['and', hi, ['-', 0, pg]]],
                ['if', ['u>=', a, b], [ret, 0]],
                [ret, [call, "rt_acr_madvise", a, ['-', b, a], 4]]
            ]
        ],
        [
            routine,
            "rt_acr_pagesz",
            nil,
            i64,
            [
                '$x9',
                [pg, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tc_pgsz"]], 0]],
                [
                    '$x11',
                    ['==', pg, 0],
                    ['set!', pg, [call, "rt_acr_probe_pagesz"]],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_tc_pgsz"]], 0, ['if', ['==', pg, 0], -1, pg]]
                ],
                [ret, ['if', ['<', pg, 0], 0, pg]]
            ]
        ],
        [
            routine,
            "rt_acr_madvise_inward",
            [['$x7', lo, hi]],
            i64,
            [
                '$x9',
                [pg, 0],
                [impl, [apple, ['set!', pg, 16384]], [portable, ['set!', pg, [call, "rt_acr_pagesz"]]]],
                [ret, [call, "rt_acr_madvise_pages", lo, hi, pg]]
            ]
        ],
        [
            routine,
            "rt_acr_tc_drop_cold_pages",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [pg, 0, room, ['if', ['u<', ['@l', ['+', tc, 69936], 0], ['@l', ['+', tc, 69944], 0]], 1, 0]],
                [impl, [apple, ['set!', pg, 16384]], [portable, ['set!', pg, [call, "rt_acr_pagesz"]]]],
                ['if', ['==', pg, 0], [ret]],
                [
                    '$x12',
                    room,
                    [
                        progn,
                        ['call-void', "rt_acr_madvise_pages", tc, ['+', tc, 69632], pg],
                        ['call-void', "rt_acr_madvise_pages", ['+', tc, 73760], ['+', tc, 122880], pg]
                    ],
                    ['call-void', "rt_acr_madvise_pages", tc, ['+', tc, 122880], pg]
                ],
                [ret]
            ]
        ]
    ].

%% Emit TC pooling, acquisition policy, and state snapshots.
% local
xa_acr_rt_core_tc_pool_state() ->
    [
        [
            routine,
            "rt_acr_tc_put",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x8',
                [
                    lk,
                    ['sym-addr', "acr_tcp_lock"],
                    fp,
                    ['sym-addr', "acr_tcp_free"],
                    mw,
                    ['@l', ['+', ['tc-load', base], 122896], 0],
                    mslot,
                    ['if', ['!=', mw, 0], ['+', ['@l', mw, 48], 124088], 0]
                ],
                [
                    'if',
                    ['and', ['!=', mslot, 0], ['>=', ['@gl', "acr_tc_cache"], 64]],
                    [
                        'let*',
                        [[dp, ptr, ['i64->ptr', ['+', mslot, 24]]], [d, i64, ['-', [load, i64, dp, 0], 1]]],
                        [
                            'if',
                            ['<=', d, -16],
                            [progn, [store, i64, dp, 0, 0], [xadd, i64, ['i64->ptr', ['sym-addr', "acr_tc_attached"]], 0, d]],
                            [store, i64, dp, 0, d]
                        ]
                    ],
                    [xadd, i64, ['i64->ptr', ['sym-addr', "acr_tc_attached"]], 0, -1]
                ],
                ['@s', ['+', tc, 122992], 0, 0],
                ['@s', ['+', tc, 123000], 0, 0],
                ['$x12', ['@l', ['+', tc, 73816], 0], ['@s', ['+', tc, 73816], 0, 0]],
                ['$x12', ['@l', ['+', tc, 73824], 0], ['@s', ['+', tc, 73824], 0, 0]],
                ['if', ['<=', ['@gla', "acr_pool_cap"], 16], ['call-void', "rt_acr_tc_drop_cold_pages", tc]],
                [
                    '$x11',
                    ['!=', mslot, 0],
                    ['call-void', "rt_acr_mag_push", mslot, tc, 122944, 122952, lk, ['sym-addr', "acr_tcp_batches"]],
                    [ret]
                ],
                ['call-void', "rt_acr_pool_lock", lk],
                ['@s', ['+', tc, 122944], 0, ['@l', fp, 0]],
                ['@s', fp, 0, tc],
                ['call-void', "rt_spin_unlock", lk]
            ]
        ],
        [
            routine,
            "rt_acr_tc_fresh",
            nil,
            i64,
            [
                'let-mv',
                [[tc, i64], [fresh, i64]],
                [call, "rt_acr_tc_alloc_ex"],
                ['if', ['==', tc, 0], [ret, 0]],
                ['if', ['==', fresh, 0], ['call-void', "rt_acr_clear_tc", tc]],
                ['@s', tc, 0, tc],
                [ret, tc]
            ]
        ],
        [
            routine,
            "rt_acr_tc_alloc_ex",
            nil,
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let-mv',
                [[tc, i64], [fresh, i64]],
                [call, "rt_acr_tc_get_ex"],
                [
                    '$x12',
                    tc,
                    [
                        progn,
                        ['if', ['==', fresh, 0], ['@s', ['+', tc, 122992], 0, 0]],
                        [
                            '$x9',
                            [mslot, [call, "rt_acr_mag_slot", 124088]],
                            [
                                'if',
                                ['and', ['!=', mslot, 0], ['>=', ['@gl', "acr_tc_cache"], 64]],
                                [
                                    'let*',
                                    [[dp, ptr, ['i64->ptr', ['+', mslot, 24]]], [d, i64, ['+', [load, i64, dp, 0], 1]]],
                                    [
                                        'if',
                                        ['>=', d, 16],
                                        [progn, [store, i64, dp, 0, 0], [xadd, i64, ['i64->ptr', ['sym-addr', "acr_tc_attached"]], 0, d]],
                                        [store, i64, dp, 0, d]
                                    ]
                                ],
                                [xadd, i64, ['i64->ptr', ['sym-addr', "acr_tc_attached"]], 0, 1]
                            ]
                        ]
                    ]
                ],
                [ret, tc, fresh]
            ]
        ],
        [
            routine,
            "rt_acr_tc_alloc",
            nil,
            i64,
            ['let-mv', [[tc, i64], ['_fresh', i64]], [call, "rt_acr_tc_alloc_ex"], [ret, tc]]
        ],
        [
            routine,
            "rt_acr_fn_needs_tc",
            [[fn, val]],
            i64,
            [
                '$x8',
                [
                    obj,
                    ['-', ['val->i64', fn], 4],
                    ns,
                    ['tc-load', 'nursery-start'],
                    hp,
                    ['hp-get'],
                    os,
                    ['tc-load', 'old-start'],
                    ob,
                    ['tc-load', 'old-bump']
                ],
                [
                    ret,
                    [
                        'if',
                        [
                            'or',
                            ['and', ['!=', ns, 0], ['u>=', obj, ns], ['u<', obj, hp]],
                            ['and', ['!=', os, 0], ['u>=', obj, os], ['u<', obj, ob]]
                        ],
                        1,
                        0
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tc_clean",
            [[tc, i64]],
            i64,
            [
                'let',
                [[tp, ptr, ['i64->ptr', tc]]],
                [
                    ret,
                    [
                        'if',
                        [
                            'or',
                            ['!=', [load, i64, tp, 208], 0],
                            ['!=', [load, i64, tp, 200], 0],
                            ['!=', [load, i64, tp, 320], 0],
                            ['!=', [load, i64, tp, 400], 0],
                            ['!=', [load, i64, tp, 65472], 0],
                            ['!=', [load, i64, tp, 65496], 0],
                            ['!=', [load, i64, tp, 69632], 0],
                            ['!=', [load, i64, tp, 70040], 0],
                            ['!=', [load, i64, tp, 70056], 0],
                            ['!=', [load, i64, tp, 70064], 0],
                            ['!=', [load, i64, tp, 73696], 0],
                            ['!=', [load, i64, tp, 73704], 0],
                            ['!=', [load, i64, tp, 122904], 0],
                            ['!=', [load, i64, tp, 122984], 0]
                        ],
                        0,
                        1
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tc_snapshot",
            [['$x7', tc, b, restore]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x13',
                restore,
                [
                    progn,
                    [memcpy, ['i64->ptr', b], ['i64->ptr', ['+', tc, 122880]], 112],
                    [memcpy, ['i64->ptr', ['+', b, 112]], ['i64->ptr', ['+', tc, 8]], 504],
                    [memcpy, ['i64->ptr', ['+', b, 616]], ['i64->ptr', ['+', tc, 63392]], 32],
                    [memcpy, ['i64->ptr', ['+', b, 648]], ['i64->ptr', ['+', tc, 65472]], 64],
                    [memcpy, ['i64->ptr', ['+', b, 712]], ['i64->ptr', ['+', tc, 69632]], 168]
                ],
                [
                    progn,
                    [memcpy, ['i64->ptr', ['+', tc, 122880]], ['i64->ptr', b], 112],
                    [memcpy, ['i64->ptr', ['+', tc, 8]], ['i64->ptr', ['+', b, 112]], 504],
                    [memcpy, ['i64->ptr', ['+', tc, 63392]], ['i64->ptr', ['+', b, 616]], 32],
                    [memcpy, ['i64->ptr', ['+', tc, 65472]], ['i64->ptr', ['+', b, 648]], 64],
                    [memcpy, ['i64->ptr', ['+', tc, 69632]], ['i64->ptr', ['+', b, 712]], 168],
                    ['@s', tc, 0, tc]
                ]
            ]
        ]
    ].

%% Emit allocation and recycling for compact parked-actor blocks.
% local
xa_acr_rt_core_compact_blocks() ->
    [
        [
            routine,
            "rt_acr_cblk_alloc",
            [[cls, i64]],
            i64,
            [
                '$x8',
                [
                    lk,
                    ['sym-addr', "acr_cblk_lock"],
                    fp,
                    ['+', ['sym-addr', "acr_cblk_free"], [shl, cls, 3]],
                    gb,
                    ['+', ['sym-addr', "acr_cblk_batches"], [shl, cls, 3]],
                    bsz,
                    [shl, ['+', cls, 1], 6],
                    mw,
                    ['@l', ['+', ['tc-load', base], 122896], 0],
                    stc,
                    ['if', ['!=', mw, 0], ['@l', mw, 48], 0],
                    mslot,
                    ['$x12', stc, ['+', stc, ['+', 124128, [shl, cls, 4]]], 0]
                ],
                [
                    '$x12',
                    mslot,
                    [
                        '$x9',
                        [mb, [call, "rt_acr_mag_pop", mslot, 0, 8, lk, gb]],
                        ['$x14', ['!=', mb, 0], mb],
                        [
                            'if',
                            ['<', cls, 31],
                            [
                                '$x9',
                                [ub, [call, "rt_acr_mag_pop", ['+', mslot, 16], 0, 8, lk, ['+', gb, 8]]],
                                ['$x12', ub, [ret, ub]]
                            ]
                        ],
                        [
                            '$x8',
                            [bp, ['+', stc, 124640], p, ['@l', bp, 0]],
                            [
                                'if',
                                ['or', ['==', p, 0], ['u>', ['+', p, bsz], ['@l', bp, 8]]],
                                [
                                    '$x9',
                                    [m, [sys, mmap, 0, 262144, 3, 32802, -1, 0]],
                                    ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0]],
                                    ['set!', p, m],
                                    [impl, ['acr-lib', ['call-void', "rt_acr_lib_track", m, 262144]]],
                                    ['@s', bp, 8, ['+', m, 262144]]
                                ]
                            ],
                            ['@s', bp, 0, ['+', p, bsz]],
                            [ret, p]
                        ]
                    ]
                ],
                ['call-void', "rt_acr_pool_lock", lk],
                [
                    '$x9',
                    [gbk, [call, "rt_acr_glob_pop", fp, gb, 0, 8]],
                    ['$x12', gbk, [progn, ['call-void', "rt_spin_unlock", lk], [ret, gbk]]]
                ],
                [
                    '$x9',
                    [p, ['@gl', "acr_cblk_ptr"], e, ['@gl', "acr_cblk_end"], drop_m, 0],
                    [
                        '$x11',
                        ['or', ['==', p, 0], ['u>', ['+', p, bsz], e]],
                        ['call-void', "rt_spin_unlock", lk],
                        [
                            '$x9',
                            [m, [sys, mmap, 0, 1048576, 3, 34, -1, 0]],
                            ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0]],
                            ['call-void', "rt_acr_pool_lock", lk],
                            ['$x10', p, ['@gl', "acr_cblk_ptr"], e, ['@gl', "acr_cblk_end"]],
                            [
                                'if',
                                ['and', ['!=', p, 0], ['u<=', ['+', p, bsz], e]],
                                ['set!', drop_m, m],
                                [
                                    progn,
                                    ['set!', p, m],
                                    [impl, ['acr-lib', ['call-void', "rt_acr_lib_track", m, 1048576]]],
                                    ['@gs', "acr_cblk_end", ['+', m, 1048576]]
                                ]
                            ]
                        ]
                    ],
                    ['@gs', "acr_cblk_ptr", ['+', p, bsz]],
                    ['call-void', "rt_spin_unlock", lk],
                    ['if', ['!=', drop_m, 0], ['sys-void', munmap, drop_m, 1048576]],
                    [ret, p]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_cblk_pop_free",
            [[cls, i64]],
            i64,
            [
                '$x9',
                [
                    lk,
                    ['sym-addr', "acr_cblk_lock"],
                    fp,
                    ['+', ['sym-addr', "acr_cblk_free"], [shl, cls, 3]],
                    gb,
                    ['+', ['sym-addr', "acr_cblk_batches"], [shl, cls, 3]],
                    mslot,
                    [call, "rt_acr_mag_slot", ['+', 124128, [shl, cls, 4]]]
                ],
                [
                    '$x12',
                    mslot,
                    ['$x9', [mb, [call, "rt_acr_mag_pop", mslot, 0, 8, lk, gb]], ['$x14', ['!=', mb, 0], mb]]
                ],
                ['if', ['and', ['==', ['@la', fp, 0], 0], ['==', ['@la', gb, 0], 0]], [ret, 0]],
                ['call-void', "rt_spin_lock", lk],
                [
                    '$x9',
                    [gbk, [call, "rt_acr_glob_pop", fp, gb, 0, 8]],
                    ['call-void', "rt_spin_unlock", lk],
                    [ret, gbk]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_cblk_shrink",
            [['$x7', act, b, ncls, used_bytes]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [cls, ['@l', b, 0], bp, [call, "rt_acr_mag_slot", 124640]],
                ['if', ['or', ['==', bp, 0], ['<', ncls, 0], ['>=', ncls, cls]], [ret]],
                [
                    '$x8',
                    [
                        newest,
                        ['if', ['==', ['@l', bp, 0], ['+', b, [shl, ['+', cls, 1], 6]]], 1, 0],
                        mslot,
                        [call, "rt_acr_mag_slot", ['+', 124128, [shl, ncls, 4]]],
                        has_free,
                        [
                            'if',
                            [
                                'or',
                                ['and', ['!=', mslot, 0], ['!=', ['@l', mslot, 0], 0]],
                                ['!=', ['@la', ['+', ['sym-addr', "acr_cblk_batches"], [shl, ncls, 3]], 0], 0],
                                ['!=', ['@la', ['+', ['sym-addr', "acr_cblk_free"], [shl, ncls, 3]], 0], 0]
                            ],
                            1,
                            0
                        ]
                    ],
                    [
                        'if',
                        ['and', ['!=', has_free, 0], ['==', ['@l', b, 16], 0]],
                        [
                            '$x9',
                            [nb, [call, "rt_acr_cblk_pop_free", ncls]],
                            [
                                '$x12',
                                nb,
                                [
                                    progn,
                                    [memcpy, ['i64->ptr', nb], ['i64->ptr', b], used_bytes],
                                    ['@s', nb, 0, ncls],
                                    ['@s', act, 248, nb],
                                    ['$x12', newest, ['@s', bp, 0, b], ['call-void', "rt_acr_cblk_free", b]],
                                    [ret]
                                ]
                            ]
                        ]
                    ],
                    ['$x12', newest, [progn, ['@s', bp, 0, ['+', b, [shl, ['+', ncls, 1], 6]]], ['@s', b, 0, ncls]]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_cblk_free",
            [[b, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x8',
                [
                    cls,
                    ['@l', b, 0],
                    lk,
                    ['sym-addr', "acr_cblk_lock"],
                    fp,
                    ['+', ['sym-addr', "acr_cblk_free"], [shl, cls, 3]],
                    mw,
                    ['@l', ['+', ['tc-load', base], 122896], 0],
                    mslot,
                    ['if', ['!=', mw, 0], ['+', ['@l', mw, 48], ['+', 124128, [shl, cls, 4]]], 0]
                ],
                [
                    '$x11',
                    ['!=', mslot, 0],
                    [
                        'call-void',
                        "rt_acr_mag_push",
                        mslot,
                        b,
                        0,
                        8,
                        lk,
                        ['+', ['sym-addr', "acr_cblk_batches"], [shl, cls, 3]]
                    ],
                    [ret]
                ],
                ['call-void', "rt_spin_lock", lk],
                ['@s', b, 0, ['@l', fp, 0]],
                ['@s', fp, 0, b],
                ['call-void', "rt_spin_unlock", lk]
            ]
        ]
    ].

%% Emit the per-worker message-node magazine: a lock-free [head, count] list at sched TC+127600 that refills from
%% and spills to acr_msg_batches in B-node batches (B = 32 x 4 KiB on x86-64, 8 x 16 KiB on AArch64), so steady fanout
%% takes acr_msg_lock once per B nodes. A magazine keeps at most 2B nodes (256 KiB) warm per worker and is never trimmed;
%% the global pool counts only nodes on acr_msg_head and acr_msg_batches (acr_msg_cnt = |head| + B * |batches|).
% local
xa_acr_rt_core_msg_mag() ->
    [
        [
            routine,
            "rt_acr_msg_mag",
            [[cap, i64]],
            i64,
            ['if', ['<', cap, 512], [ret, 0]],
            [tailcall, "rt_acr_mag_slot", 127600]
        ],
        [
            routine,
            "rt_acr_msg_node_init",
            [['$x7', n, nsz]],
            i64,
            ['@s', n, 0, 0],
            ['@s', n, 8, nsz],
            ['@s', n, 16, 0],
            [ret, n]
        ],
        [
            routine,
            "rt_acr_msg_refill",
            [['$x7', ms, nsz]],
            i64,
            [
                '$x9',
                [
                    lk,
                    ['sym-addr', "acr_msg_lock"],
                    hd,
                    ['sym-addr', "acr_msg_head"],
                    gb,
                    ['sym-addr', "acr_msg_batches"],
                    ca,
                    ['sym-addr', "acr_msg_cnt"],
                    ga,
                    ['sym-addr', "acr_msg_gact"],
                    bsz,
                    ['if', ['==', ['arch-id'], 1], 8, 32],
                    fst,
                    0,
                    n,
                    0
                ],
                ['if', ['and', ['==', ['@la', gb, 0], 0], ['==', ['@la', hd, 0], 0]], [ret, 0]],
                ['@spin', lk],
                ['set!', fst, ['@l', gb, 0]],
                [
                    '$x12',
                    fst,
                    [progn, ['@s', gb, 0, ['@l', fst, 8]], ['set!', n, bsz]],
                    [
                        '$x9',
                        [cur, ['@l', hd, 0], lst, 0],
                        ['set!', fst, cur],
                        [
                            while,
                            ['and', ['!=', cur, 0], ['<', n, bsz]],
                            ['$x10', lst, cur, cur, ['@l', cur, 0]],
                            ['set!', n, ['+', n, 1]]
                        ],
                        ['$x12', lst, ['@s', lst, 0, 0]],
                        ['@s', hd, 0, cur]
                    ]
                ],
                [
                    '$x11',
                    ['!=', n, 0],
                    ['@s', ca, 0, ['-', ['@l', ca, 0], n]],
                    ['@s', ga, 0, ['+', ['@l', ga, 0], 1]]
                ],
                ['@unspin', lk],
                ['if', ['==', n, 0], [ret, 0]],
                ['@s', ms, 0, ['@l', fst, 0]],
                ['@s', ms, 8, ['-', n, 1]],
                [tailcall, "rt_acr_msg_node_init", fst, nsz]
            ]
        ],
        [
            routine,
            "rt_acr_msg_spill",
            [['$x7', ms, cap, nsz]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [
                    b,
                    ['@l', ms, 0],
                    lst,
                    ['@l', ms, 0],
                    bsz,
                    ['if', ['==', ['arch-id'], 1], 8, 32],
                    i,
                    1,
                    lk,
                    ['sym-addr', "acr_msg_lock"],
                    ca,
                    ['sym-addr', "acr_msg_cnt"]
                ],
                [while, ['<', i, bsz], ['set!', lst, ['@l', lst, 0]], ['set!', i, ['+', i, 1]]],
                ['@s', ms, 0, ['@l', lst, 0]],
                ['@s', ms, 8, ['-', ['@l', ms, 8], bsz]],
                ['@s', lst, 0, 0],
                ['@spin', lk],
                [
                    '$x9',
                    [cnt, ['@l', ca, 0]],
                    [
                        'if',
                        ['<=', ['+', cnt, bsz], cap],
                        [
                            '$x9',
                            [gb, ['sym-addr', "acr_msg_batches"], ga, ['sym-addr', "acr_msg_gact"]],
                            ['@s', b, 8, ['@l', gb, 0]],
                            ['@s', gb, 0, b],
                            ['@s', ca, 0, ['+', cnt, bsz]],
                            ['@s', ga, 0, ['+', ['@l', ga, 0], 1]],
                            ['@unspin', lk],
                            [ret]
                        ]
                    ]
                ],
                ['@unspin', lk],
                [while, ['!=', b, 0], ['$x9', [nx, ['@l', b, 0]], ['sys-void', munmap, b, nsz], ['set!', b, nx]]]
            ]
        ]
    ].

%% Emit ACR-dedicated message-node pool (page-size-aware 16 MiB default cap, overridable via
%% ALIEN_ACR_MSG_POOL_CAP) and wire encoder so high-fanout non-immediate bursts reuse nodes without
%% 256-node munmap TLB shootdowns or touching stock w2_par.
% local
xa_acr_rt_core_msg_pool() ->
    [
        [
            routine,
            "rt_acr_msg_alloc",
            nil,
            i64,
            [
                '$x8',
                [
                    nsz,
                    ['if', ['==', ['arch-id'], 1], 16384, 4096],
                    raw_cap,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_msg_cap"]], 0],
                    cap,
                    ['if', ['>', raw_cap, 0], ['-', raw_cap, 1], ['if', ['==', ['arch-id'], 1], 1024, 4096]],
                    ms,
                    [call, "rt_acr_msg_mag", cap]
                ],
                [
                    '$x12',
                    ms,
                    [
                        '$x9',
                        [h, ['$x6', ms, 0]],
                        [
                            '$x12',
                            h,
                            [
                                progn,
                                [
                                    '$x3',
                                    ['i64->ptr', ms],
                                    0,
                                    [load, i64, ['i64->ptr', h], 0],
                                    8,
                                    ['-', [load, i64, ['i64->ptr', ms], 8], 1]
                                ],
                                [tailcall, "rt_acr_msg_node_init", h, nsz]
                            ]
                        ],
                        ['$x9', [r, [call, "rt_acr_msg_refill", ms, nsz]], ['if', ['!=', r, 0], [ret, r]]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_msg_head"]], 0], 0],
                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_msg_batches"]], 0], 0]
                        ],
                        [
                            '$x9',
                            [lk, ['sym-addr', "acr_msg_lock"], n, 0],
                            ['if', ['!=', [xchg, i64, ['i64->ptr', lk], 0, 1], 0], ['call-void', "rt_spin_lock", lk]],
                            [
                                'set!',
                                n,
                                [call, "rt_acr_glob_pop", ['sym-addr', "acr_msg_head"], ['sym-addr', "acr_msg_batches"], 0, 8]
                            ],
                            [
                                '$x12',
                                n,
                                [
                                    '$x9',
                                    [ca, ['sym-addr', "acr_msg_cnt"], ga, ['sym-addr', "acr_msg_gact"]],
                                    [store, i64, ['i64->ptr', ca], 0, ['-', ['$x6', ca, 0], 1]],
                                    [store, i64, ['i64->ptr', ga], 0, ['+', ['$x6', ga, 0], 1]]
                                ]
                            ],
                            ['store-rel', i64, ['i64->ptr', lk], 0, 0],
                            ['$x16', ['!=', n, 0], "rt_acr_msg_node_init", n, nsz]
                        ]
                    ]
                ],
                [tailcall, "rt_acr_msg_alloc_fresh", ms, cap, nsz]
            ]
        ],
        [
            routine,
            "rt_acr_msg_alloc_fresh",
            [['$x7', ms, cap, nsz]],
            i64,
            [
                '$x8',
                [
                    nsh,
                    ['if', ['==', nsz, 16384], 14, 12],
                    nper,
                    [shr, 65536, nsh],
                    bm,
                    [sys, mmap, 0, 65536, 3, 34, -1, 0]
                ],
                ['$x16', ['or', ['<=', bm, 0], ['u>', bm, -4096]], "rt_w2p_msg_alloc", 0],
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
                [
                    '$x12',
                    ms,
                    [
                        progn,
                        ['$x3', ['i64->ptr', ms], 0, ['+', bm, nsz], 8, ['-', nper, 1]],
                        [tailcall, "rt_acr_msg_node_init", bm, nsz]
                    ]
                ],
                [
                    '$x9',
                    [
                        lk,
                        ['sym-addr', "acr_msg_lock"],
                        hd,
                        ['sym-addr', "acr_msg_head"],
                        ca,
                        ['sym-addr', "acr_msg_cnt"]
                    ],
                    ['if', ['!=', [xchg, i64, ['i64->ptr', lk], 0, 1], 0], ['call-void', "rt_spin_lock", lk]],
                    [
                        '$x9',
                        [cnt, ['$x6', ca, 0]],
                        [
                            'if',
                            ['<', ['+', cnt, ['-', nper, 1]], cap],
                            [
                                '$x9',
                                [ga, ['sym-addr', "acr_msg_gact"]],
                                [store, i64, ['i64->ptr', ['+', bm, ['-', 65536, nsz]]], 0, [load, i64, ['i64->ptr', hd], 0]],
                                [store, i64, ['i64->ptr', hd], 0, ['+', bm, nsz]],
                                [store, i64, ['i64->ptr', ca], 0, ['+', cnt, ['-', nper, 1]]],
                                [store, i64, ['i64->ptr', ga], 0, ['+', ['$x6', ga, 0], 1]],
                                ['store-rel', i64, ['i64->ptr', lk], 0, 0]
                            ],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', lk], 0, 0],
                                ['sys-void', munmap, ['+', bm, nsz], ['-', 65536, nsz]]
                            ]
                        ]
                    ]
                ],
                [tailcall, "rt_acr_msg_node_init", bm, nsz]
            ]
        ],
        [
            routine,
            "rt_acr_msg_free",
            [[msg, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', msg, 0], [ret]],
            [
                '$x8',
                [
                    fl,
                    ['$x6', msg, 16],
                    ab,
                    [load, i64, ['i64->ptr', msg], 8],
                    nsz,
                    ['if', ['==', ['arch-id'], 1], 16384, 4096],
                    raw_cap,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_msg_cap"]], 0],
                    cap,
                    ['if', ['>', raw_cap, 0], ['-', raw_cap, 1], ['if', ['==', ['arch-id'], 1], 1024, 4096]]
                ],
                [
                    'if',
                    ['and', ['==', ['and', fl, 3746994889972252672], 0], ['==', ab, nsz]],
                    [
                        '$x9',
                        [ms, [call, "rt_acr_msg_mag", cap]],
                        [
                            '$x12',
                            ms,
                            [
                                '$x9',
                                [c, ['+', [load, i64, ['i64->ptr', ms], 8], 1]],
                                [store, i64, ['i64->ptr', msg], 0, ['$x6', ms, 0]],
                                ['$x3', ['i64->ptr', ms], 0, msg, 8, c],
                                ['if', ['<', c, ['if', ['==', ['arch-id'], 1], 16, 64]], [ret]],
                                [tailcall, "rt_acr_msg_spill", ms, cap, nsz]
                            ]
                        ],
                        [
                            '$x8',
                            [
                                lk,
                                ['sym-addr', "acr_msg_lock"],
                                hd,
                                ['sym-addr', "acr_msg_head"],
                                ca,
                                ['sym-addr', "acr_msg_cnt"]
                            ],
                            ['if', ['!=', [xchg, i64, ['i64->ptr', lk], 0, 1], 0], ['call-void', "rt_spin_lock", lk]],
                            [
                                '$x9',
                                [cnt, ['$x6', ca, 0]],
                                [
                                    'if',
                                    ['<', cnt, cap],
                                    [
                                        '$x9',
                                        [ga, ['sym-addr', "acr_msg_gact"]],
                                        [store, i64, ['i64->ptr', msg], 0, [load, i64, ['i64->ptr', hd], 0]],
                                        [store, i64, ['i64->ptr', hd], 0, msg],
                                        [store, i64, ['i64->ptr', ca], 0, ['+', cnt, 1]],
                                        [store, i64, ['i64->ptr', ga], 0, ['+', ['$x6', ga, 0], 1]],
                                        ['store-rel', i64, ['i64->ptr', lk], 0, 0],
                                        [ret]
                                    ]
                                ]
                            ],
                            ['store-rel', i64, ['i64->ptr', lk], 0, 0]
                        ]
                    ]
                ],
                [tailcall, "rt_w2p_msg_free", msg]
            ]
        ],
        [
            routine,
            "rt_acr_wire_encode",
            [[v, val], [is_remote, i64]],
            i64,
            ['call-void', "rt_ext_bytes_prescan_no_host", ['val->i64', v]],
            [
                '$x9',
                [msg, [call, "rt_acr_msg_alloc"]],
                ['if', ['==', msg, 0], [progn, ['call-void', "rt_gc_oom"], [ret, 0]]],
                [
                    'let*',
                    [[est, i64, ['ptr->i64', [alloca, 56]]], [ep, ptr, ['i64->ptr', est]]],
                    [
                        '$x3',
                        ep,
                        0,
                        msg,
                        8,
                        0,
                        16,
                        ['-', [load, i64, ['i64->ptr', msg], 8], 24],
                        24,
                        ['and', is_remote, 255],
                        32,
                        1,
                        40,
                        0,
                        48,
                        [shr, is_remote, 8]
                    ],
                    ['call-void', "rt_w2p_enc_val", est, v, 0],
                    [
                        'let*',
                        [
                            [ep2, ptr, ['i64->ptr', est]],
                            ['$x2', fmsg, [load, i64, ep2, 0], used, [load, i64, ep2, 8], ek, [load, i64, ep2, 40]]
                        ],
                        [
                            'if',
                            ['!=', fmsg, 0],
                            [
                                'let',
                                [[old_fl, i64, [load, i64, ['i64->ptr', fmsg], 16]]],
                                [store, i64, ['i64->ptr', fmsg], 16, ['or', ['and', old_fl, [shl, 1, 60]], used]],
                                [ret, fmsg]
                            ]
                        ],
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
                                        ['call-void', "rt_fatal_str", [data, "acr_d_msg_unser"]]
                                    ]
                                ]
                            ]
                        ],
                        [ret, 0]
                    ]
                ]
            ]
        ]
    ].

%% Emit ACR message-node pool shutdown drain (no-TC, for --acr --lib) and the hysteresis-gated idle trimmer.
% local
xa_acr_rt_core_msg_pool_maint() ->
    [
        [
            routine,
            "rt_acr_msg_pool_drain",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'let*',
                [
                    [nsz, i64, ['if', ['==', ['arch-id'], 1], 16384, 4096]],
                    [lp, ptr, ['i64->ptr', ['sym-addr', "acr_msg_lock"]]],
                    ['$x2', hd, ['sym-addr', "acr_msg_head"], gb, ['sym-addr', "acr_msg_batches"], cur, 0, bat, 0]
                ],
                [
                    while,
                    ['!=', [xchg, i64, lp, 0, 1], 0],
                    [while, ['!=', ['load-acq', i64, lp, 0], 0], ['spin-hint']]
                ],
                ['$x10', cur, [load, i64, ['i64->ptr', hd], 0], bat, ['$x6', gb, 0]],
                [store, i64, ['i64->ptr', hd], 0, 0],
                [store, i64, ['i64->ptr', gb], 0, 0],
                [store, i64, ['i64->ptr', ['sym-addr', "acr_msg_cnt"]], 0, 0],
                [store, i64, ['i64->ptr', ['sym-addr', "acr_msg_gact"]], 0, 0],
                [store, i64, ['i64->ptr', ['sym-addr', "acr_msg_trim_act"]], 0, 0],
                [store, i64, ['i64->ptr', ['sym-addr', "acr_msg_trim_ns"]], 0, 0],
                ['store-rel', i64, lp, 0, 0],
                [
                    while,
                    ['!=', bat, 0],
                    [
                        '$x9',
                        [nb, ['$x6', bat, 8]],
                        [
                            while,
                            ['!=', bat, 0],
                            ['$x9', [nx, ['$x6', bat, 0]], ['call-void', "rt_pal_munmap_raw", bat, nsz], ['set!', bat, nx]]
                        ],
                        ['set!', bat, nb]
                    ]
                ],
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
            "rt_acr_msg_trim_ready",
            nil,
            i64,
            [
                '$x9',
                [
                    act,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_msg_gact"]], 0],
                    now,
                    [call, "rt_acr_now_ns"],
                    ts,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_msg_trim_ns"]], 0]
                ],
                ['if', ['<=', now, 0], [ret, 1]],
                [
                    '$x11',
                    [
                        'or',
                        ['==', ts, 0],
                        ['!=', act, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_msg_trim_act"]], 0]]
                    ],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_msg_trim_act"]], 0, act],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_msg_trim_ns"]], 0, now],
                    [ret, 0]
                ],
                [ret, ['if', ['>=', ['-', now, ts], 250000000], 1, 0]]
            ]
        ],
        [
            routine,
            "rt_acr_msg_trim_due",
            nil,
            i64,
            [
                '$x9',
                [
                    keep,
                    ['if', ['==', ['arch-id'], 1], 64, 256],
                    ts,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_msg_trim_ns"]], 0]
                ],
                [
                    'if',
                    ['or', ['==', ts, 0], ['<=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_msg_cnt"]], 0], keep]],
                    [ret, 0]
                ],
                [
                    'let',
                    [[now, i64, [call, "rt_acr_now_ns"]], [due, i64, ['+', ts, 251000000]]],
                    ['if', ['<=', now, 0], [ret, 0]],
                    [ret, ['if', ['>', due, now], due, ['+', now, 10000000]]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_msg_trim_detach",
            [[keep, i64]],
            i64,
            [
                '$x9',
                [
                    lk,
                    ['sym-addr', "acr_msg_lock"],
                    hd,
                    ['sym-addr', "acr_msg_head"],
                    gb,
                    ['sym-addr', "acr_msg_batches"],
                    ca,
                    ['sym-addr', "acr_msg_cnt"],
                    batch,
                    0
                ],
                ['if', ['!=', [xchg, i64, ['i64->ptr', lk], 0, 1], 0], ['call-void', "rt_spin_lock", lk]],
                [
                    '$x9',
                    [cnt, ['$x6', ca, 0], b, ['$x6', gb, 0]],
                    [
                        '$x11',
                        ['and', ['>', cnt, keep], ['!=', b, 0], ['==', [load, i64, ['i64->ptr', hd], 0], 0]],
                        [store, i64, ['i64->ptr', gb], 0, [load, i64, ['i64->ptr', b], 8]],
                        [store, i64, ['i64->ptr', ca], 0, ['-', cnt, ['if', ['==', ['arch-id'], 1], 8, 32]]],
                        ['store-rel', i64, ['i64->ptr', lk], 0, 0],
                        [ret, b]
                    ],
                    [
                        '$x9',
                        [cur, [load, i64, ['i64->ptr', hd], 0], n, 0],
                        [
                            while,
                            ['and', ['>', cnt, keep], ['!=', cur, 0], ['<', n, 64]],
                            [
                                'let',
                                [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                                [store, i64, ['i64->ptr', cur], 0, batch],
                                ['$x10', batch, cur, cur, nxt],
                                ['set!', cnt, ['-', cnt, 1]],
                                ['set!', n, ['+', n, 1]]
                            ]
                        ],
                        [store, i64, ['i64->ptr', hd], 0, cur],
                        [store, i64, ['i64->ptr', ca], 0, cnt]
                    ]
                ],
                ['store-rel', i64, ['i64->ptr', lk], 0, 0],
                [ret, batch]
            ]
        ],
        [
            routine,
            "rt_acr_msg_pool_trim_idle",
            [['$x7', w, wseq_s, dl, epfd]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x8',
                [
                    nsz,
                    ['if', ['==', ['arch-id'], 1], 16384, 4096],
                    keep,
                    ['if', ['==', ['arch-id'], 1], 64, 256],
                    ca,
                    ['sym-addr', "acr_msg_cnt"],
                    done,
                    0
                ],
                ['if', ['<=', ['load-acq', i64, ['i64->ptr', ca], 0], keep], [ret]],
                ['$x13', [call, "rt_acr_msg_trim_ready"], [ret]],
                [
                    while,
                    ['>', ['load-acq', i64, ['i64->ptr', ca], 0], keep],
                    ['if', ['and', ['==', w, 0], ['>=', done, 256]], [ret]],
                    [
                        'if',
                        ['and', ['!=', w, 0], ['!=', [call, "rt_acr_slab_reclaim_yield", w, wseq_s, dl, epfd], 0]],
                        [ret]
                    ],
                    [
                        '$x9',
                        [batch, [call, "rt_acr_msg_trim_detach", keep]],
                        ['$x13', batch, [ret]],
                        [
                            while,
                            ['!=', batch, 0],
                            [
                                '$x9',
                                [nxt, [load, i64, ['i64->ptr', batch], 0]],
                                ['sys-void', munmap, batch, nsz],
                                ['set!', batch, nxt],
                                ['$x23', done, 1]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Emit the sparse TC encoding used for parked actors.
% local
xa_acr_rt_core_sparse_snapshot() ->
    [
        [
            routine,
            "rt_acr_nz_range",
            [['$x7', p, n]],
            i64,
            [
                '$x9',
                [i, 0, c, 0],
                [
                    while,
                    ['<', i, n],
                    ['$x12', [loadx, i64, ['i64->ptr', p], i, 8, 0], ['set!', c, ['+', c, 1]]],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, c]
            ]
        ],
        [
            routine,
            "rt_acr_snap_nnz",
            [[tc, i64]],
            i64,
            [
                ret,
                [
                    '$x40',
                    ['+', [call, "rt_acr_nz_range", ['+', tc, 122880], 14], [call, "rt_acr_nz_range", ['+', tc, 8], 63]],
                    [
                        '+',
                        [call, "rt_acr_nz_range", ['+', tc, 63392], 4],
                        [call, "rt_acr_nz_range", ['+', tc, 65472], 8]
                    ],
                    [call, "rt_acr_nz_range", ['+', tc, 69632], 21]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_spk_pack",
            [['$x7', p, n, bm, bit0, d, lim]],
            i64,
            ['if', ['==', d, 0], [ret, 0]],
            [
                '$x9',
                [i, 0, q, d],
                [
                    while,
                    ['<', i, n],
                    [
                        '$x9',
                        [v, [loadx, i64, ['i64->ptr', p], i, 8, 0]],
                        [
                            '$x12',
                            v,
                            [
                                '$x8',
                                [bit, ['+', bit0, i], wp, ['+', bm, [shl, [shr, bit, 6], 3]]],
                                ['if', ['u>', ['+', q, 8], lim], [ret, 0]],
                                [store, i64, ['i64->ptr', wp], 0, ['$x20', [load, i64, ['i64->ptr', wp], 0], 1, ['and', bit, 63]]],
                                [store, i64, ['i64->ptr', q], 0, v],
                                ['set!', q, ['+', q, 8]]
                            ]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, q]
            ]
        ],
        [
            routine,
            "rt_acr_spk_unpack",
            [['$x7', p, n, bm, bit0, q0]],
            i64,
            [
                '$x9',
                [i, 0, q, q0],
                [
                    while,
                    ['<', i, n],
                    [
                        '$x8',
                        [
                            bit,
                            ['+', bit0, i],
                            sh,
                            ['and', bit, 63],
                            room,
                            ['-', 64, sh],
                            take,
                            ['if', ['<', ['-', n, i], room], ['-', n, i], room],
                            wv0,
                            [shr, ['$x6', ['+', bm, [shl, [shr, bit, 6], 3]], 0], sh],
                            wv,
                            ['if', ['<', take, 64], ['and', wv0, ['-', [shl, 1, take], 1]], wv0]
                        ],
                        [
                            while,
                            ['!=', wv, 0],
                            [storex, i64, ['i64->ptr', p], ['+', i, [ctz, wv]], 8, 0, [load, i64, ['i64->ptr', q], 0]],
                            ['set!', q, ['+', q, 8]],
                            ['set!', wv, ['and', wv, ['-', wv, 1]]]
                        ],
                        ['set!', i, ['+', i, take]]
                    ]
                ],
                [ret, q]
            ]
        ],
        [
            routine,
            "rt_acr_snap_sparse",
            [['$x7', tc, s, restore, lim]],
            i64,
            [
                '$x13',
                restore,
                [
                    progn,
                    ['$x3', ['i64->ptr', s], 0, 0, 8, 0],
                    [
                        '$x8',
                        [
                            d0,
                            [call, "rt_acr_spk_pack", ['+', tc, 122880], 14, s, 0, ['+', s, 16], lim],
                            d1,
                            [call, "rt_acr_spk_pack", ['+', tc, 8], 63, s, 14, d0, lim],
                            d2,
                            [call, "rt_acr_spk_pack", ['+', tc, 63392], 4, s, 77, d1, lim],
                            d3,
                            [call, "rt_acr_spk_pack", ['+', tc, 65472], 8, s, 81, d2, lim]
                        ],
                        [ret, [call, "rt_acr_spk_pack", ['+', tc, 69632], 21, s, 89, d3, lim]]
                    ]
                ]
            ],
            [
                '$x8',
                [
                    q0,
                    [call, "rt_acr_spk_unpack", ['+', tc, 122880], 14, s, 0, ['+', s, 16]],
                    q1,
                    [call, "rt_acr_spk_unpack", ['+', tc, 8], 63, s, 14, q0],
                    q2,
                    [call, "rt_acr_spk_unpack", ['+', tc, 63392], 4, s, 77, q1],
                    q3,
                    [call, "rt_acr_spk_unpack", ['+', tc, 65472], 8, s, 81, q2],
                    q4,
                    [call, "rt_acr_spk_unpack", ['+', tc, 69632], 21, s, 89, q3]
                ],
                [store, i64, ['i64->ptr', tc], 0, tc],
                [ret, q4]
            ]
        ]
    ].

%% Emit stack detachment and restoration routines.
% local
xa_acr_rt_core_stack_image() ->
    [
        [
            routine,
            "rt_acr_stk_detach",
            [['$x7', act, atc, blk]],
            i64,
            [
                '$x8',
                [
                    stk,
                    [load, i64, ['i64->ptr', act], 40],
                    top,
                    ['+', ['+', stk, [load, i64, ['i64->ptr', act], 48]], 2560],
                    srsp,
                    [load, i64, ['i64->ptr', act], 24],
                    used,
                    ['-', top, srsp],
                    prev,
                    srsp,
                    fp,
                    ['$x6', ['+', srsp, ['if', ['==', ['arch-id'], 0], 40, 0]], 0],
                    sv,
                    [load, i64, ['i64->ptr', ['+', atc, 122920]], 0],
                    cap,
                    [shl, ['+', [load, i64, ['i64->ptr', blk], 0], 1], 6]
                ],
                ['$x14', ['or', ['!=', ['$x6', blk, 24], 0], ['!=', ['$x6', atc, 128], 0]], 0],
                ['if', ['or', ['<=', used, 0], ['>', used, 4096], ['!=', ['and', used, 7], 0]], [ret, 0]],
                ['if', ['or', ['u<', sv, srsp], ['u>', ['+', sv, 48], top]], [ret, 0]],
                [
                    while,
                    ['!=', fp, 0],
                    ['if', ['or', ['!=', ['and', fp, 7], 0], ['u<=', fp, prev], ['u>', ['+', fp, 16], top]], [ret, 0]],
                    ['$x10', prev, fp, fp, [load, i64, ['i64->ptr', fp], 0]]
                ],
                [
                    '$x8',
                    [
                        soff,
                        ['+', 64, ['and', ['+', ['$x6', blk, 16], 15], -16]],
                        hkey,
                        ['and', ['$x6', blk, 56], 1099511627775],
                        hinted,
                        [shr, ['$x6', blk, 56], 40],
                        dend,
                        [call, "rt_acr_dimg_store", act, atc, blk, soff, srsp, used, top, ['+', blk, cap]],
                        send,
                        [
                            'if',
                            ['or', ['!=', dend, 0], ['u>', ['$x40', 96, ['$x6', blk, 16], used], cap]],
                            0,
                            [call, "rt_acr_snap_sparse", atc, ['+', blk, soff], 0, ['+', blk, ['and', ['-', cap, used], -16]]]
                        ]
                    ],
                    ['$x13', dend, ['call-void', "rt_acr_dimg_learn", hkey, -1]],
                    [
                        '$x12',
                        dend,
                        [
                            progn,
                            ['$x3', ['i64->ptr', blk], 32, used, 40, top, 48, soff, 56, 0, 24, 1],
                            [
                                '$x13',
                                hinted,
                                [
                                    'call-void',
                                    "rt_acr_cblk_shrink",
                                    act,
                                    blk,
                                    [shr, ['+', ['-', dend, blk], 31], 6],
                                    ['-', dend, blk]
                                ]
                            ],
                            [ret, 1]
                        ]
                    ],
                    ['$x13', send, [ret, 0]],
                    [
                        '$x9',
                        [stoff, ['and', ['+', ['-', send, blk], 15], -16]],
                        [memcpy, ['i64->ptr', ['+', blk, stoff]], ['i64->ptr', srsp], used],
                        ['$x3', ['i64->ptr', blk], 32, used, 40, top, 48, soff, 56, stoff, 24, 1],
                        [
                            'call-void',
                            "rt_acr_cblk_shrink",
                            act,
                            blk,
                            [shr, ['-', ['+', stoff, used], 1], 6],
                            ['+', stoff, used]
                        ],
                        [ret, 1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_snap_word",
            [['$x7', s, idx]],
            i64,
            [
                '$x9',
                [i, 0, q, ['+', s, 16]],
                [
                    while,
                    ['<', i, idx],
                    [
                        '$x12',
                        ['and', ['$x6', ['+', s, [shl, [shr, i, 6], 3]], 0], [shl, 1, ['and', i, 63]]],
                        ['set!', q, ['+', q, 8]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [
                    '$x13',
                    ['and', ['$x6', ['+', s, [shl, [shr, idx, 6], 3]], 0], [shl, 1, ['and', idx, 63]]],
                    [ret, 0]
                ],
                [ret, [load, i64, ['i64->ptr', q], 0]]
            ]
        ]
    ].

%% Emit the release and the re-attach of a stack-detached parked image.
% local
xa_acr_rt_core_stack_attach() ->
    [
        [
            routine,
            "rt_acr_stk_drop",
            [[act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x8',
                [
                    blk,
                    [load, i64, ['i64->ptr', act], 248],
                    os,
                    [call, "rt_acr_dimg_word", act, blk, 18],
                    oe,
                    [call, "rt_acr_dimg_word", act, blk, 19],
                    ob,
                    [call, "rt_acr_dimg_word", act, blk, 20],
                    os_split,
                    [call, "rt_acr_dimg_word", act, blk, 36]
                ],
                [
                    'if',
                    ['and', ['!=', os, 0], ['u>', oe, os]],
                    [
                        'if',
                        ['!=', os_split, 0],
                        ['sys-void', munmap, os, ['-', oe, os]],
                        [
                            'call-void',
                            "rt_acr_old_free",
                            os,
                            ['-', oe, os],
                            ['if', ['u>=', ob, os], ['-', ob, os], ['-', oe, os]]
                        ]
                    ]
                ],
                [store, i64, ['i64->ptr', act], 248, 0],
                ['call-void', "rt_acr_cblk_free", blk]
            ]
        ],
        [
            routine,
            "rt_acr_stk_attach",
            [[act, i64]],
            i64,
            [
                '$x8',
                [
                    blk,
                    [load, i64, ['i64->ptr', act], 248],
                    bend,
                    ['+', blk, [shl, ['+', [load, i64, ['i64->ptr', blk], 0], 1], 6]],
                    tp,
                    ['+', blk, 64],
                    tch,
                    0,
                    ntc,
                    0,
                    nfresh,
                    0
                ],
                [
                    while,
                    ['u<', tp, bend],
                    ['set!', tch, ['xor', tch, [load, i64, ['i64->ptr', tp], 0]]],
                    ['$x23', tp, 64]
                ],
                ['if', ['==', tch, 1], ['spin-hint']],
                [
                    '$x13',
                    ['$x6', ['sym-addr', "acr_sim_tc_oom"], 0],
                    ['let-mv', [[tc0, i64], [fr0, i64]], [call, "rt_acr_tc_alloc_ex"], ['$x10', ntc, tc0, nfresh, fr0]]
                ],
                ['$x13', ntc, [progn, ['call-void', "rt_acr_stk_drop", act], [ret, 0]]],
                [
                    'let-mv',
                    [[stk, i64], ['_tc0', i64], [ns, i64], [rb, i64]],
                    [call, "rt_acr_alloc_actor_region"],
                    [
                        '$x11',
                        ['==', stk, 0],
                        ['call-void', "rt_acr_tc_put", ntc],
                        ['call-void', "rt_acr_stk_drop", act],
                        [ret, 0]
                    ],
                    [
                        '$x8',
                        [
                            ssz,
                            [load, i64, ['i64->ptr', act], 48],
                            top,
                            ['+', ['+', stk, ssz], 2560],
                            used,
                            ['$x6', blk, 32],
                            otop,
                            [load, i64, ['i64->ptr', blk], 40],
                            ostk,
                            ['-', ['-', otop, 2560], ssz],
                            delta,
                            ['-', top, otop],
                            srsp,
                            ['+', [load, i64, ['i64->ptr', act], 24], delta],
                            nsz,
                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nursery_bytes"]], 0],
                            x64,
                            ['if', ['==', ['arch-id'], 0], 1, 0],
                            slot,
                            ['+', srsp, ['if', ['!=', x64, 0], 40, 0]]
                        ],
                        [
                            '$x12',
                            ['$x6', blk, 8],
                            ['call-void', "rt_acr_dimg_restore", act, blk, ntc, top, nfresh],
                            [
                                progn,
                                ['$x13', nfresh, ['call-void', "rt_acr_clear_tc", ntc]],
                                [call, "rt_acr_snap_sparse", ntc, ['+', blk, [load, i64, ['i64->ptr', blk], 48]], 1, 0],
                                [memcpy, ['i64->ptr', ['-', top, used]], ['i64->ptr', ['+', blk, ['$x6', blk, 56]]], used]
                            ]
                        ],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                '$x9',
                                [ofp, [load, i64, ['i64->ptr', slot], 0]],
                                ['$x13', ofp, [break]],
                                [store, i64, ['i64->ptr', slot], 0, ['+', ofp, delta]],
                                ['set!', slot, ['+', ofp, delta]]
                            ]
                        ],
                        [
                            '$x9',
                            [sv, ['$x6', ['+', ntc, 122920], 0], mvm, ['$x6', ['+', ntc, 224], 0]],
                            [store, i64, ['i64->ptr', ['+', ntc, 122920]], 0, ['+', sv, delta]],
                            [
                                'if',
                                ['and', ['u>=', mvm, ostk], ['u<', mvm, otop]],
                                [store, i64, ['i64->ptr', ['+', ntc, 224]], 0, ['+', mvm, delta]]
                            ]
                        ],
                        [store, i64, ['i64->ptr', ['+', ntc, 16]], 0, ns],
                        [store, i64, ['i64->ptr', ['+', ntc, 24]], 0, ['+', ns, nsz]],
                        [store, i64, ['i64->ptr', ['+', ntc, 120]], 0, rb],
                        [
                            store,
                            i64,
                            ['i64->ptr', ['+', ntc, 504]],
                            0,
                            ['+', stk, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_guard_bytes"]], 0]]
                        ],
                        [
                            '$x9',
                            [hd, [call, "rt_acr_park_heap_direct", ntc, blk, srsp, ns]],
                            [
                                store,
                                i64,
                                ['i64->ptr', ['+', srsp, ['if', ['!=', x64, 0], 24, 80]]],
                                0,
                                ['+', ns, ['$x12', hd, ['$x6', blk, 16], 0]]
                            ],
                            [store, i64, ['i64->ptr', ['+', srsp, ['if', ['!=', x64, 0], 16, 72]]], 0, ['+', ns, nsz]],
                            [store, i64, ['i64->ptr', blk], 24, 0],
                            [
                                '$x11',
                                ['!=', hd, 0],
                                [store, i64, ['i64->ptr', act], 248, 0],
                                ['call-void', "rt_acr_cblk_free", blk]
                            ]
                        ],
                        [
                            'let',
                            [[pol, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nursery_max"]], 0]]],
                            [store, i64, ['i64->ptr', ['+', ntc, 122992]], 0, ['if', ['<', pol, 0], ['-', 0, pol], pol]]
                        ],
                        [store, i64, ['i64->ptr', ['+', ntc, 123000]], 0, 0],
                        ['$x3', ['i64->ptr', act], 24, srsp, 40, stk],
                        ['store-rel', i64, ['i64->ptr', act], 32, ntc],
                        [ret, 1]
                    ]
                ]
            ]
        ]
    ].

%% Emit inline and compact spawn-argument handling.
% local
xa_acr_rt_core_spawn_args() ->
    [
        [
            routine,
            "rt_acr_sarg_try_inline",
            [[args, val]],
            '->',
            [i64, i64, i64],
            [attrs, noguard],
            [
                '$x9',
                [aw, ['val->i64', args]],
                ['if', ['==', aw, 7], [ret, 0, 0, 0]],
                ['if', ['!=', ['and', aw, 7], 1], [ret, -1, 0, 0]],
                [
                    '$x8',
                    [
                        true_w,
                        ['val->i64', ['$alien:sym:true']],
                        a0,
                        ['$x6', ['-', aw, 1], 8],
                        tl1,
                        ['$x6', ['-', aw, 1], 16],
                        w0,
                        0,
                        p0,
                        0
                    ],
                    [
                        'if',
                        ['or', ['==', ['and', a0, 7], 0], ['==', ['and', a0, 7], 3], ['==', a0, 7], ['==', a0, true_w]],
                        ['set!', w0, ['if', ['==', a0, true_w], 6, a0]],
                        [
                            'if',
                            ['and', ['==', ['and', a0, 7], 5], ['==', ['$x42', a0], 72]],
                            [progn, ['$x10', w0, ['$x6', ['-', a0, 5], 8], p0, 4]],
                            [ret, -1, 0, 0]
                        ]
                    ],
                    ['if', ['==', tl1, 7], [ret, ['or', 1, p0], w0, 0]],
                    ['if', ['!=', ['and', tl1, 7], 1], [ret, -1, 0, 0]],
                    [
                        '$x9',
                        [tl2, ['$x6', ['-', tl1, 1], 16]],
                        ['if', ['!=', tl2, 7], [ret, -1, 0, 0]],
                        [
                            '$x9',
                            [a1, ['$x6', ['-', tl1, 1], 8], w1, 0, p1, 0],
                            [
                                'if',
                                ['or', ['==', ['and', a1, 7], 0], ['==', ['and', a1, 7], 3], ['==', a1, 7], ['==', a1, true_w]],
                                ['set!', w1, ['if', ['==', a1, true_w], 6, a1]],
                                [
                                    'if',
                                    ['and', ['==', ['and', a1, 7], 5], ['==', ['$x42', a1], 72]],
                                    [progn, ['$x10', w1, ['$x6', ['-', a1, 5], 8], p1, 8]],
                                    [ret, -1, 0, 0]
                                ]
                            ],
                            [ret, ['or', ['or', 2, p0], p1], w0, w1]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_sarg_compact",
            [[m, i64]],
            i64,
            ['if', ['u<=', m, 15], [ret, m]],
            [
                '$x8',
                [fl, [load, i64, ['i64->ptr', m], 16], plen, ['and', fl, 4294967295]],
                ['if', ['or', ['!=', [shr, fl, 32], 0], ['u>', plen, 232]], [ret, m]],
                [
                    '$x9',
                    [
                        lk,
                        ['sym-addr', "acr_sarg_lock"],
                        fp,
                        ['sym-addr', "acr_sarg_free"],
                        slot,
                        [call, "rt_acr_mag_slot", 124048],
                        c,
                        0
                    ],
                    [
                        '$x15',
                        ['!=', slot, 0],
                        c,
                        [call, "rt_acr_mag_pop", slot, 0, 16, lk, ['sym-addr', "acr_sarg_batches"]]
                    ],
                    [
                        '$x13',
                        c,
                        [
                            progn,
                            ['call-void', "rt_acr_pool_lock", lk],
                            ['set!', c, [call, "rt_acr_glob_pop", fp, ['sym-addr', "acr_sarg_batches"], 0, 16]],
                            [
                                'let',
                                [[drop_m, i64, 0]],
                                [
                                    '$x13',
                                    c,
                                    [
                                        '$x9',
                                        [p, ['$x6', ['sym-addr', "acr_sarg_ptr"], 0], e, ['$x6', ['sym-addr', "acr_sarg_end"], 0]],
                                        [
                                            '$x11',
                                            ['or', ['==', p, 0], ['u>', ['+', p, 256], e]],
                                            ['call-void', "rt_spin_unlock", lk],
                                            [
                                                '$x9',
                                                [nm, [sys, mmap, 0, 1048576, 3, 34, -1, 0]],
                                                ['if', ['or', ['<=', nm, 0], ['u>', nm, -4096]], [ret, m]],
                                                ['call-void', "rt_acr_pool_lock", lk],
                                                ['$x10', p, ['$x6', ['sym-addr', "acr_sarg_ptr"], 0], e, ['$x6', ['sym-addr', "acr_sarg_end"], 0]],
                                                [
                                                    'if',
                                                    ['and', ['!=', p, 0], ['u<=', ['+', p, 256], e]],
                                                    ['set!', drop_m, nm],
                                                    [
                                                        progn,
                                                        ['set!', p, nm],
                                                        [impl, ['acr-lib', ['call-void', "rt_acr_lib_track", nm, 1048576]]],
                                                        [store, i64, ['i64->ptr', ['sym-addr', "acr_sarg_end"]], 0, ['+', nm, 1048576]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [store, i64, ['i64->ptr', ['sym-addr', "acr_sarg_ptr"]], 0, ['+', p, 256]],
                                        ['set!', c, p]
                                    ]
                                ],
                                ['call-void', "rt_spin_unlock", lk],
                                ['if', ['!=', drop_m, 0], ['sys-void', munmap, drop_m, 1048576]]
                            ]
                        ]
                    ],
                    ['$x3', ['i64->ptr', c], 0, 0, 8, 256, 16, fl],
                    [memcpy, ['i64->ptr', ['+', c, 24]], ['i64->ptr', ['+', m, 24]], plen],
                    ['call-void', "rt_acr_msg_free", m],
                    [ret, c]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_sarg_free",
            [[m, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['u<=', m, 15], [ret]],
            ['$x16', ['!=', ['$x6', m, 8], 256], "rt_acr_msg_free", m],
            [
                '$x9',
                [
                    lk,
                    ['sym-addr', "acr_sarg_lock"],
                    fp,
                    ['sym-addr', "acr_sarg_free"],
                    slot,
                    [call, "rt_acr_mag_slot", 124048]
                ],
                [
                    '$x11',
                    ['!=', slot, 0],
                    ['call-void', "rt_acr_mag_push", slot, m, 0, 16, lk, ['sym-addr', "acr_sarg_batches"]],
                    [ret]
                ],
                ['call-void', "rt_spin_lock", lk],
                [store, i64, ['i64->ptr', m], 0, [load, i64, ['i64->ptr', fp], 0]],
                [store, i64, ['i64->ptr', fp], 0, m],
                ['call-void', "rt_spin_unlock", lk]
            ]
        ]
    ].

%% Emit slab magazines and descriptor allocation and recycling.
% local
xa_acr_rt_core_descriptors() ->
    [
        [
            routine,
            "rt_acr_mag_slot",
            [[off, i64]],
            i64,
            [
                '$x9',
                [w, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0]],
                ['if', ['==', w, 0], [ret, 0]],
                [ret, ['+', [load, i64, ['i64->ptr', w], 48], off]]
            ]
        ],
        [
            routine,
            "rt_acr_mag_pop",
            [['$x7', slot, link, blink, glock, gbatch]],
            i64,
            [
                'let',
                [[h, i64, [load, i64, ['i64->ptr', slot], 0]]],
                [
                    '$x12',
                    h,
                    [
                        progn,
                        [
                            '$x3',
                            ['i64->ptr', slot],
                            0,
                            ['$x6', ['+', h, link], 0],
                            8,
                            ['-', [load, i64, ['i64->ptr', slot], 8], 1]
                        ],
                        [ret, h]
                    ]
                ]
            ],
            ['$x13', ['load-acq', i64, ['i64->ptr', gbatch], 0], [ret, 0]],
            ['call-void', "rt_acr_pool_lock", glock],
            [
                '$x9',
                [b, ['$x6', gbatch, 0]],
                [
                    '$x12',
                    b,
                    [
                        progn,
                        [store, i64, ['i64->ptr', gbatch], 0, ['$x6', ['+', b, blink], 0]],
                        [
                            'if',
                            ['==', gbatch, ['sym-addr', "acr_slab_batches"]],
                            ['call-void', "rt_acr_slab_warm_add_locked", -32],
                            [
                                'if',
                                ['==', gbatch, ['sym-addr', "acr_tcp_batches"]],
                                [xadd, i64, ['i64->ptr', ['sym-addr', "acr_slab_act"]], 0, 1]
                            ]
                        ]
                    ]
                ],
                ['call-void', "rt_spin_unlock", glock],
                ['if', ['==', b, 0], [ret, 0]],
                ['$x3', ['i64->ptr', slot], 0, ['$x6', ['+', b, link], 0], 8, 31],
                [ret, b]
            ]
        ],
        [
            routine,
            "rt_acr_mag_push",
            [['$x7', slot, node, link, blink, glock, gbatch]],
            '->',
            nil,
            [attrs, noguard],
            [store, i64, ['i64->ptr', ['+', node, link]], 0, [load, i64, ['i64->ptr', slot], 0]],
            [store, i64, ['i64->ptr', slot], 0, node],
            [
                '$x9',
                [c, ['+', [load, i64, ['i64->ptr', slot], 8], 1]],
                ['$x11', ['<', c, 64], [store, i64, ['i64->ptr', slot], 8, c], [ret]],
                [
                    '$x9',
                    [last, node, i, 1],
                    [while, ['<', i, 32], ['set!', last, ['$x6', ['+', last, link], 0]], ['set!', i, ['+', i, 1]]],
                    ['$x3', ['i64->ptr', slot], 0, ['$x6', ['+', last, link], 0], 8, 32],
                    [store, i64, ['i64->ptr', ['+', last, link]], 0, 0],
                    ['call-void', "rt_acr_pool_lock", glock],
                    [store, i64, ['i64->ptr', ['+', node, blink]], 0, ['$x6', gbatch, 0]],
                    [store, i64, ['i64->ptr', gbatch], 0, node],
                    [
                        'if',
                        ['==', gbatch, ['sym-addr', "acr_slab_batches"]],
                        ['call-void', "rt_acr_slab_warm_add_locked", 32],
                        [
                            'if',
                            ['==', gbatch, ['sym-addr', "acr_tcp_batches"]],
                            [xadd, i64, ['i64->ptr', ['sym-addr', "acr_slab_act"]], 0, 1]
                        ]
                    ],
                    ['call-void', "rt_spin_unlock", glock]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_desc_alloc",
            nil,
            i64,
            [
                '$x8',
                [
                    lk,
                    ['sym-addr', "acr_desc_lock"],
                    pp,
                    ['sym-addr', "acr_desc_ptr"],
                    pe,
                    ['sym-addr', "acr_desc_end"],
                    fp,
                    ['sym-addr', "acr_desc_free"],
                    mw,
                    [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0],
                    slot,
                    ['if', ['!=', mw, 0], ['+', [load, i64, ['i64->ptr', mw], 48], 124032], 0]
                ],
                [
                    '$x12',
                    slot,
                    [
                        '$x9',
                        [mp, [call, "rt_acr_mag_pop", slot, 160, 168, lk, ['sym-addr', "acr_desc_batches"]]],
                        [
                            '$x12',
                            mp,
                            [
                                progn,
                                ['call-void', "rt_acr_clear_desc", mp],
                                ['store-rel', i64, ['i64->ptr', mp], 208, 1],
                                [ret, mp]
                            ]
                        ]
                    ]
                ],
                ['call-void', "rt_acr_pool_lock", lk],
                [
                    '$x9',
                    [free, [call, "rt_acr_glob_pop", fp, ['sym-addr', "acr_desc_batches"], 160, 168]],
                    [
                        '$x12',
                        free,
                        [
                            progn,
                            ['call-void', "rt_spin_unlock", lk],
                            ['call-void', "rt_acr_clear_desc", free],
                            ['store-rel', i64, ['i64->ptr', free], 208, 1],
                            [ret, free]
                        ]
                    ]
                ],
                [
                    '$x8',
                    [
                        p,
                        [load, i64, ['i64->ptr', pp], 0],
                        e,
                        [load, i64, ['i64->ptr', pe], 0],
                        want,
                        ['if', ['!=', slot, 0], 8192, 256],
                        drop_m,
                        0
                    ],
                    [
                        '$x11',
                        ['or', ['==', p, 0], ['u>', ['+', p, want], e]],
                        ['call-void', "rt_spin_unlock", lk],
                        [
                            '$x9',
                            [m, [sys, mmap, 0, 1048576, 3, 34, -1, 0]],
                            ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0]],
                            ['call-void', "rt_acr_pool_lock", lk],
                            ['$x10', p, [load, i64, ['i64->ptr', pp], 0], e, [load, i64, ['i64->ptr', pe], 0]],
                            [
                                'if',
                                ['and', ['!=', p, 0], ['u<=', ['+', p, want], e]],
                                ['set!', drop_m, m],
                                [
                                    progn,
                                    ['$x10', p, m, e, ['+', m, 1048576]],
                                    [impl, ['acr-lib', ['call-void', "rt_acr_lib_track", m, 1048576]]],
                                    [store, i64, ['i64->ptr', pe], 0, e]
                                ]
                            ]
                        ]
                    ],
                    [store, i64, ['i64->ptr', pp], 0, ['+', p, want]],
                    ['call-void', "rt_spin_unlock", lk],
                    ['if', ['!=', drop_m, 0], ['sys-void', munmap, drop_m, 1048576]],
                    [
                        '$x12',
                        slot,
                        [
                            'let',
                            [[i, i64, 1]],
                            [
                                while,
                                ['<', i, 32],
                                [
                                    '$x9',
                                    [d, ['+', p, ['*', i, 256]]],
                                    [store, i64, ['i64->ptr', d], 160, ['if', ['<', i, 31], ['+', d, 256], 0]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            ['$x3', ['i64->ptr', slot], 0, ['+', p, 256], 8, 31]
                        ]
                    ],
                    ['store-rel', i64, ['i64->ptr', p], 208, 1],
                    [ret, p]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_desc_recycle",
            [[act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x8',
                [
                    lk,
                    ['sym-addr', "acr_desc_lock"],
                    fp,
                    ['sym-addr', "acr_desc_free"],
                    mw,
                    [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0],
                    slot,
                    ['if', ['!=', mw, 0], ['+', [load, i64, ['i64->ptr', mw], 48], 124032], 0]
                ],
                [
                    '$x11',
                    ['!=', slot, 0],
                    ['call-void', "rt_acr_mag_push", slot, act, 160, 168, lk, ['sym-addr', "acr_desc_batches"]],
                    [ret]
                ],
                ['call-void', "rt_spin_lock", lk],
                [store, i64, ['i64->ptr', act], 160, [load, i64, ['i64->ptr', fp], 0]],
                [store, i64, ['i64->ptr', fp], 0, act],
                ['call-void', "rt_spin_unlock", lk]
            ]
        ]
    ].

%% Emit sharded actor-table operations and reference acquisition.
% local
xa_acr_rt_core_actor_table() ->
    [
        [
            routine,
            "rt_acr_tbl_ensure",
            nil,
            i64,
            [
                '$x8',
                [tp, ['sym-addr', "acr_tbl_ptr"], tbl, ['load-acq', i64, ['i64->ptr', tp], 0]],
                ['if', ['!=', tbl, 0], [ret, tbl]],
                [
                    '$x9',
                    [lk, ['sym-addr', "acr_tbl_lock"]],
                    ['call-void', "rt_spin_lock", lk],
                    ['set!', tbl, ['load-acq', i64, ['i64->ptr', tp], 0]],
                    ['$x11', ['!=', tbl, 0], ['call-void', "rt_spin_unlock", lk], [ret, tbl]],
                    [
                        '$x9',
                        [m, [sys, mmap, 0, 2113536, 3, 34, -1, 0]],
                        [
                            'if',
                            ['or', ['<=', m, 0], ['u>', m, -4096]],
                            [progn, ['call-void', "rt_spin_unlock", lk], ['call-void', "rt_gc_oom"], [ret, 0]]
                        ],
                        ['store-rel', i64, ['i64->ptr', tp], 0, m],
                        ['call-void', "rt_spin_unlock", lk],
                        [ret, m]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tbl_insert",
            [[act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [tbl, [call, "rt_acr_tbl_ensure"]],
                ['if', ['==', tbl, 0], [ret]],
                [
                    '$x8',
                    [
                        lid,
                        ['and', [load, i64, ['i64->ptr', act], 0], 4294967295],
                        bkt,
                        ['and', lid, 262143],
                        lk,
                        ['$x40', tbl, 2097152, [shl, ['and', bkt, 255], 6]]
                    ],
                    ['if', ['!=', [xchg, i64, ['i64->ptr', lk], 0, 1], 0], ['call-void', "rt_spin_lock", lk]],
                    [store, i64, ['i64->ptr', act], 160, [loadx, i64, ['i64->ptr', tbl], bkt, 8, 0]],
                    ['store-rel', i64, ['i64->ptr', ['+', tbl, [shl, bkt, 3]]], 0, act],
                    ['store-rel', i64, ['i64->ptr', lk], 0, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tbl_lookup",
            [[local_id, i64]],
            i64,
            [
                'if',
                ['==', local_id, 1],
                [
                    '$x9',
                    [main, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_main_act"]], 0]],
                    ['$x12', main, [xadd, i64, ['i64->ptr', main], 208, 1]],
                    [ret, main]
                ]
            ],
            [
                '$x9',
                [
                    tbl,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tbl_ptr"]], 0],
                    lid,
                    ['and', local_id, 4294967295]
                ],
                ['if', ['or', ['==', tbl, 0], ['==', lid, 0]], [ret, 0]],
                [
                    '$x8',
                    [
                        bkt,
                        ['and', lid, 262143],
                        lk,
                        ['$x40', tbl, 2097152, [shl, ['and', bkt, 255], 6]],
                        sqp,
                        ['+', lk, 8],
                        hdp,
                        ['+', tbl, [shl, bkt, 3]],
                        tries,
                        0
                    ],
                    [
                        while,
                        ['<', tries, 4],
                        [
                            '$x9',
                            [s1, ['load-acq', i64, ['i64->ptr', sqp], 0], cur, 0, steps, 0],
                            [
                                '$x13',
                                ['and', s1, 1],
                                [
                                    progn,
                                    ['set!', cur, ['load-acq', i64, ['i64->ptr', hdp], 0]],
                                    [
                                        while,
                                        ['and', ['!=', cur, 0], ['<', steps, 64]],
                                        [
                                            'if',
                                            ['==', ['load-acq', i64, ['i64->ptr', cur], 0], lid],
                                            [
                                                '$x9',
                                                [r, ['load-acq', i64, ['i64->ptr', cur], 208]],
                                                [
                                                    while,
                                                    ['>', r, 0],
                                                    [
                                                        'let-mv',
                                                        [[old, i64], [ok, b1]],
                                                        [cas, i64, ['i64->ptr', cur], 208, r, ['+', r, 1]],
                                                        [
                                                            'if',
                                                            ok,
                                                            [
                                                                progn,
                                                                ['if', ['==', ['load-acq', i64, ['i64->ptr', cur], 0], lid], [ret, cur]],
                                                                ['call-void', "rt_acr_desc_release", cur],
                                                                ['set!', r, 0]
                                                            ],
                                                            ['set!', r, old]
                                                        ]
                                                    ]
                                                ],
                                                [ret, 0]
                                            ]
                                        ],
                                        ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 160]],
                                        ['set!', steps, ['+', steps, 1]]
                                    ],
                                    ['if', ['and', ['==', cur, 0], ['==', ['load-acq', i64, ['i64->ptr', sqp], 0], s1]], [ret, 0]]
                                ],
                                ['spin-hint']
                            ],
                            ['set!', tries, ['+', tries, 1]]
                        ]
                    ],
                    ['call-void', "rt_spin_lock", lk],
                    [
                        '$x9',
                        [cur, [loadx, i64, ['i64->ptr', tbl], bkt, 8, 0]],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                '$x11',
                                ['==', [load, i64, ['i64->ptr', cur], 0], lid],
                                ['if', ['==', [load, i64, ['i64->ptr', cur], 88], 2], ['spin-hint']],
                                [xadd, i64, ['i64->ptr', cur], 208, 1],
                                ['call-void', "rt_spin_unlock", lk],
                                [ret, cur]
                            ],
                            ['set!', cur, ['$x6', cur, 160]]
                        ],
                        ['call-void', "rt_spin_unlock", lk],
                        [ret, 0]
                    ]
                ]
            ]
        ]
    ].

%% Emit lock-free actor liveness and stripe-unlinked removal routines.
% local
xa_acr_rt_core_actor_table_unlink() ->
    [
        [
            routine,
            "rt_acr_tbl_alive_lf",
            [[local_id, i64]],
            i64,
            [
                '$x9',
                [lid, ['and', local_id, 4294967295]],
                ['if', ['==', lid, 0], [ret, 0]],
                [
                    'if',
                    ['==', lid, 1],
                    [
                        '$x9',
                        [main, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_main_act"]], 0]],
                        ['$x13', main, [ret, 0]],
                        [ret, ['$x12', ['load-acq', i64, ['i64->ptr', main], 88], 1, 0]]
                    ]
                ],
                [
                    '$x9',
                    [tbl, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tbl_ptr"]], 0]],
                    ['if', ['==', tbl, 0], [ret, 0]],
                    [
                        '$x8',
                        [
                            bkt,
                            ['and', lid, 262143],
                            sqp,
                            ['$x40', ['+', tbl, 2097152], [shl, ['and', bkt, 255], 6], 8],
                            hdp,
                            ['+', tbl, [shl, bkt, 3]],
                            tries,
                            0
                        ],
                        [
                            while,
                            ['<', tries, 4],
                            [
                                '$x9',
                                [s1, ['load-acq', i64, ['i64->ptr', sqp], 0], cur, 0, steps, 0],
                                [
                                    '$x13',
                                    ['and', s1, 1],
                                    [
                                        progn,
                                        ['set!', cur, ['load-acq', i64, ['i64->ptr', hdp], 0]],
                                        [
                                            while,
                                            ['and', ['!=', cur, 0], ['<', steps, 64]],
                                            [
                                                'if',
                                                ['==', ['load-acq', i64, ['i64->ptr', cur], 0], lid],
                                                [
                                                    '$x9',
                                                    [live, ['load-acq', i64, ['i64->ptr', cur], 88]],
                                                    [ret, ['if', ['and', ['!=', live, 0], ['==', ['load-acq', i64, ['i64->ptr', cur], 0], lid]], 1, 0]]
                                                ]
                                            ],
                                            ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 160]],
                                            ['set!', steps, ['+', steps, 1]]
                                        ],
                                        ['if', ['and', ['==', cur, 0], ['==', ['load-acq', i64, ['i64->ptr', sqp], 0], s1]], [ret, 0]]
                                    ],
                                    ['spin-hint']
                                ],
                                ['set!', tries, ['+', tries, 1]]
                            ]
                        ],
                        [ret, -1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tbl_unlink",
            [[act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [tbl, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tbl_ptr"]], 0]],
                ['if', ['==', tbl, 0], [ret]],
                [
                    '$x8',
                    [
                        lid,
                        ['and', [load, i64, ['i64->ptr', act], 0], 4294967295],
                        bkt,
                        ['and', lid, 262143],
                        lk,
                        ['$x40', tbl, 2097152, [shl, ['and', bkt, 255], 6]]
                    ],
                    ['if', ['!=', [xchg, i64, ['i64->ptr', lk], 0, 1], 0], ['call-void', "rt_spin_lock", lk]],
                    [
                        '$x9',
                        [cur, [loadx, i64, ['i64->ptr', tbl], bkt, 8, 0], prev, 0],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                '$x9',
                                [nxt, ['$x6', cur, 160]],
                                [
                                    'if',
                                    ['==', cur, act],
                                    [
                                        '$x9',
                                        [sq, ['$x6', lk, 8]],
                                        ['store-rel', i64, ['i64->ptr', lk], 8, ['+', sq, 1]],
                                        [
                                            'if',
                                            ['==', prev, 0],
                                            ['store-rel', i64, ['i64->ptr', ['+', tbl, [shl, bkt, 3]]], 0, nxt],
                                            ['store-rel', i64, ['i64->ptr', prev], 160, nxt]
                                        ],
                                        ['store-rel', i64, ['i64->ptr', act], 160, 0],
                                        ['store-rel', i64, ['i64->ptr', lk], 8, ['+', sq, 2]],
                                        [break]
                                    ]
                                ],
                                ['$x10', prev, cur, cur, nxt]
                            ]
                        ]
                    ],
                    ['store-rel', i64, ['i64->ptr', lk], 0, 0]
                ]
            ]
        ]
    ].

%% Emit runqueue push and timer-heap bookkeeping.
% local
xa_acr_rt_core_timer_heap() ->
    [
        [
            routine,
            "rt_acr_runq_push_locked",
            [['$x7', w, act]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[wp, ptr, ['i64->ptr', w]], [ap, ptr, ['i64->ptr', act]]],
                [store, i64, ap, 56, 0],
                [store, i64, wp, 152, ['+', [load, i64, wp, 152], 1]],
                [
                    '$x9',
                    [tl, [load, i64, wp, 16]],
                    [
                        'if',
                        ['==', tl, 0],
                        [progn, ['$x3', wp, 8, act, 16, act]],
                        [progn, [store, i64, ['i64->ptr', tl], 56, act], [store, i64, wp, 16, act]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_theap_up",
            [['$x7', h, i, dl, act]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[hp, ptr, ['i64->ptr', h]], [j, i64, i]],
                [
                    while,
                    ['>', j, 0],
                    [
                        '$x8',
                        [p, [shr, ['-', j, 1], 1], pdl, [loadx, i64, hp, [shl, p, 1], 8, 16]],
                        ['if', ['<=', pdl, dl], [break]],
                        [
                            '$x9',
                            [pact, [loadx, i64, hp, [shl, p, 1], 8, 24]],
                            [storex, i64, hp, [shl, j, 1], 8, 16, pdl],
                            [storex, i64, hp, [shl, j, 1], 8, 24, pact],
                            [store, i64, ['i64->ptr', pact], 136, j]
                        ],
                        ['set!', j, p]
                    ]
                ],
                [storex, i64, hp, [shl, j, 1], 8, 16, dl],
                [storex, i64, hp, [shl, j, 1], 8, 24, act],
                [store, i64, ['i64->ptr', act], 136, j]
            ]
        ],
        [
            routine,
            "rt_acr_theap_down",
            [['$x7', h, i, dl, act]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[hp, ptr, ['i64->ptr', h]], ['$x2', n, [load, i64, ['i64->ptr', h], 0], j, i]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        '$x9',
                        [c, ['+', [shl, j, 1], 1]],
                        ['if', ['>=', c, n], [break]],
                        [
                            '$x9',
                            [cdl, [loadx, i64, hp, [shl, c, 1], 8, 16]],
                            [
                                'if',
                                ['<', ['+', c, 1], n],
                                [
                                    '$x9',
                                    [c2dl, [loadx, i64, hp, [shl, ['+', c, 1], 1], 8, 16]],
                                    ['$x11', ['<', c2dl, cdl], ['set!', c, ['+', c, 1]], ['set!', cdl, c2dl]]
                                ]
                            ],
                            ['if', ['>=', cdl, dl], [break]],
                            [
                                '$x9',
                                [cact, [loadx, i64, hp, [shl, c, 1], 8, 24]],
                                [storex, i64, hp, [shl, j, 1], 8, 16, cdl],
                                [storex, i64, hp, [shl, j, 1], 8, 24, cact],
                                [store, i64, ['i64->ptr', cact], 136, j]
                            ],
                            ['set!', j, c]
                        ]
                    ]
                ],
                [storex, i64, hp, [shl, j, 1], 8, 16, dl],
                [storex, i64, hp, [shl, j, 1], 8, 24, act],
                [store, i64, ['i64->ptr', act], 136, j]
            ]
        ],
        [
            routine,
            "rt_acr_theap_delete",
            [['$x7', h, i]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[hp, ptr, ['i64->ptr', h]], [last, i64, ['-', [load, i64, hp, 0], 1]]],
                [store, i64, hp, 0, last],
                [
                    'if',
                    ['!=', i, last],
                    [
                        '$x9',
                        [ldl, [loadx, i64, hp, [shl, last, 1], 8, 16], lact, [loadx, i64, hp, [shl, last, 1], 8, 24]],
                        [
                            'if',
                            ['and', ['>', i, 0], ['<', ldl, [loadx, i64, hp, [shl, [shr, ['-', i, 1], 1], 1], 8, 16]]],
                            ['call-void', "rt_acr_theap_up", h, i, ldl, lact],
                            ['call-void', "rt_acr_theap_down", h, i, ldl, lact]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_timer_insert_locked",
            [['$x7', w, act, dl]],
            i64,
            [
                '$x9',
                [h, [load, i64, ['i64->ptr', w], 24]],
                [
                    'if',
                    ['or', ['==', h, 0], ['>=', [load, i64, ['i64->ptr', h], 0], [load, i64, ['i64->ptr', h], 8]]],
                    [
                        '$x8',
                        [
                            ocap,
                            ['if', ['==', h, 0], 0, [load, i64, ['i64->ptr', h], 8]],
                            obytes,
                            ['+', [shl, ocap, 4], 16],
                            nbytes,
                            ['if', ['==', h, 0], 4096, [shl, obytes, 1]],
                            m,
                            [sys, mmap, 0, nbytes, 3, 34, -1, 0]
                        ],
                        ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0]],
                        [
                            '$x11',
                            ['!=', h, 0],
                            [memcpy, ['i64->ptr', m], ['i64->ptr', h], ['+', [shl, [load, i64, ['i64->ptr', h], 0], 4], 16]],
                            ['sys-void', munmap, h, obytes]
                        ],
                        [store, i64, ['i64->ptr', m], 8, ['-', [shr, nbytes, 4], 1]],
                        [store, i64, ['i64->ptr', w], 24, m],
                        ['set!', h, m]
                    ]
                ],
                [xadd, i64, ['i64->ptr', act], 208, 1],
                [store, i64, ['i64->ptr', act], 144, 1],
                [
                    '$x9',
                    [n, [load, i64, ['i64->ptr', h], 0]],
                    [store, i64, ['i64->ptr', h], 0, ['+', n, 1]],
                    ['call-void', "rt_acr_theap_up", h, n, dl, act]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_timer_update_locked",
            [['$x7', w, act, dl]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x8',
                [
                    h,
                    [load, i64, ['i64->ptr', w], 24],
                    i,
                    ['$x6', act, 136],
                    old,
                    [loadx, i64, ['i64->ptr', h], [shl, i, 1], 8, 16]
                ],
                [
                    'if',
                    ['<', dl, old],
                    ['call-void', "rt_acr_theap_up", h, i, dl, act],
                    ['call-void', "rt_acr_theap_down", h, i, dl, act]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_timer_remove_locked",
            [['$x7', w, act]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', [load, i64, ['i64->ptr', act], 144], 0], [ret]],
            [
                '$x8',
                [h, [load, i64, ['i64->ptr', w], 24], i, ['$x6', act, 136]],
                [
                    '$x11',
                    [
                        'or',
                        ['==', h, 0],
                        ['u>=', i, [load, i64, ['i64->ptr', h], 0]],
                        ['!=', [loadx, i64, ['i64->ptr', h], [shl, i, 1], 8, 24], act]
                    ],
                    ['sys-void', exit_group, 125],
                    [ret]
                ],
                ['call-void', "rt_acr_theap_delete", h, i],
                ['$x3', ['i64->ptr', act], 144, 0, 136, 0],
                ['call-void', "rt_acr_desc_release", act]
            ]
        ]
    ].

%% Emit runqueue accounting and ready-actor selection.
% local
xa_acr_rt_core_runqueue_pop() ->
    [
        [
            routine,
            "rt_acr_runq_dec_locked",
            [['$x7', w, n]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [l, ['-', [load, i64, ['i64->ptr', w], 152], n]],
                [store, i64, ['i64->ptr', w], 152, l],
                [
                    '$x13',
                    l,
                    [
                        'let',
                        [[stc, i64, ['load-acq', i64, ['i64->ptr', w], 48]]],
                        [
                            'if',
                            [
                                'or',
                                ['==', stc, 0],
                                [
                                    'and',
                                    [
                                        '<=',
                                        ['load-acq', i64, ['i64->ptr', ['+', stc, 128064]], 0],
                                        ['load-acq', i64, ['i64->ptr', ['+', stc, 127936]], 0]
                                    ],
                                    ['==', ['load-acq', i64, ['i64->ptr', ['+', stc, 130304]], 0], 0]
                                ]
                            ],
                            [xadd, i64, ['i64->ptr', w], 160, 1]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_pop_ready",
            [[w, i64]],
            i64,
            [
                'let',
                [[wp, ptr, ['i64->ptr', w]], [sim, i64, [load, i64, ['i64->ptr', w], 184]]],
                [
                    '$x13',
                    sim,
                    [
                        '$x9',
                        [act, [load, i64, wp, 80]],
                        [
                            '$x12',
                            act,
                            [store, i64, wp, 80, 0],
                            [
                                progn,
                                ['set!', act, [load, i64, wp, 8]],
                                [
                                    '$x12',
                                    act,
                                    [
                                        '$x9',
                                        [nxt, [load, i64, ['i64->ptr', act], 56]],
                                        ['$x3', wp, 8, nxt, 152, ['-', [load, i64, wp, 152], 1]],
                                        ['$x13', [load, i64, wp, 152], ['store-rel', i64, wp, 160, ['+', [load, i64, wp, 160], 1]]],
                                        ['if', ['==', nxt, 0], [store, i64, wp, 16, 0]]
                                    ]
                                ]
                            ]
                        ],
                        ['$x11', ['!=', act, 0], ['$x3', ['i64->ptr', act], 56, 0, 16, 1]],
                        [ret, act]
                    ]
                ],
                [
                    '$x9',
                    [rn, [load, i64, wp, 80]],
                    ['$x12', rn, [progn, [store, i64, wp, 80, 0], ['call-void', "rt_acr_runq_push_locked", w, rn]]]
                ],
                [
                    '$x9',
                    [head, [load, i64, wp, 8]],
                    ['$x13', head, [ret, 0]],
                    [
                        '$x9',
                        [qlen, 0, cur, head],
                        [while, ['!=', cur, 0], ['$x23', qlen, 1], ['set!', cur, ['$x6', cur, 56]]],
                        [
                            '$x9',
                            [pick, [urem, [call, "rt_acr_sim_rand"], qlen], prev, 0],
                            ['set!', cur, head],
                            [while, ['>', pick, 0], ['$x10', prev, cur, cur, ['$x6', cur, 56]], ['$x24', pick, 1]],
                            [
                                '$x9',
                                [nxt, ['$x6', cur, 56]],
                                ['if', ['==', prev, 0], [store, i64, wp, 8, nxt], [store, i64, ['i64->ptr', prev], 56, nxt]],
                                [store, i64, wp, 152, ['-', [load, i64, wp, 152], 1]],
                                ['$x13', [load, i64, wp, 152], ['store-rel', i64, wp, 160, ['+', [load, i64, wp, 160], 1]]],
                                ['if', ['==', [load, i64, wp, 16], cur], [store, i64, wp, 16, prev]],
                                ['$x3', ['i64->ptr', cur], 56, 0, 16, 1],
                                [ret, cur]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Emit idle peer wakeups and runnext probes.
% local
xa_acr_rt_core_peer_wake() ->
    [[routine, "rt_acr_wake_sleeping_peer", [[skip_w, i64]], '->', nil, [attrs, noguard], ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_steal_enabled"]], 0], 0], [ret]], ['let', [[cl_q, i64, 0], [stc_q, i64, ['load-acq', i64, ['i64->ptr', skip_w], 48]]], xa_acr_cl_len_set_form(skip_w, cl_q), ['let', [[ql, i64, ['+', ['+', ['load-acq', i64, ['i64->ptr', skip_w], 152], cl_q], ['if', ['and', ['!=', stc_q, 0], ['!=', ['load-acq', i64, ['i64->ptr', ['+', stc_q, 130304]], 0], 0]], 1, 0]]]], ['if', ['<=', ql, 0], [ret]], ['if', ['and', ['!=', ql, 2], ['or', ['<', ql, 256], ['!=', ['and', ql, 255], 0]]], [progn, [fence], ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_idle_sleepers"]], 0], 0], [ret]]]]]], [tailcall, "rt_acr_signal_sleeping_peer", skip_w]], [routine, "rt_acr_wake_sleeping_peer_io", [[w, i64]], '->', nil, [attrs, noguard], ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_steal_enabled"]], 0], 0], [ret]], ['let', [[cl_q, i64, 0]], xa_acr_cl_len_set_form(w, cl_q), ['let', [[ql, i64, ['+', ['load-acq', i64, ['i64->ptr', w], 152], cl_q]]], ['if', ['<=', ql, 0], [ret]], [fence], ['if', ['and', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_idle_nappers"]], 0], 0], ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_idle_sleepers"]], 0], 0]], [tailcall, "rt_acr_signal_sleeping_peer", w]], ['if', ['<=', ql, 1], [ret]], ['let', [[ep, i64, ['load-acq', i64, ['i64->ptr', w], 160]], [slot, i64, ['+', [load, i64, ['i64->ptr', w], 48], 124120]]], ['if', ['!=', ep, [load, i64, ['i64->ptr', slot], 0]], [progn, [store, i64, ['i64->ptr', slot], 0, ep], [ret]]]], ['if', ['or', ['==', ql, 2], ['and', ['>=', ql, 256], ['==', ['and', ql, 255], 0]]], [tailcall, "rt_acr_signal_sleeping_peer", w]]]]], [routine, "rt_acr_peer_runnext_locked", [[w, i64]], '->', [i64], [attrs, noguard], ['let', [[nw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nworkers"]], 0]], [warr, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]], [k, i64, 0]], ['if', ['or', ['<=', nw, 1], ['==', warr, 0]], [ret, 0]], [fence], [while, ['<', k, nw], ['let*', [[peer, i64, ['+', warr, ['*', k, 192]]], [stc, i64, ['load-acq', i64, ['i64->ptr', peer], 48]]], ['if', ['and', ['!=', peer, w], ['or', ['!=', ['load-acq', i64, ['i64->ptr', peer], 80], 0], ['!=', ['load-acq', i64, ['i64->ptr', peer], 152], 0], ['and', ['!=', stc, 0], ['or', ['<', ['load-acq', i64, ['i64->ptr', ['+', stc, 127936]], 0], ['load-acq', i64, ['i64->ptr', ['+', stc, 128000]], 0]], ['!=', ['load-acq', i64, ['i64->ptr', ['+', stc, 130304]], 0], 0]]]]], [ret, 1]]], ['set!', k, ['+', k, 1]]], [ret, 0]]], [routine, "rt_acr_rn_tag", [[w, i64]], '->', [i64], [attrs, noguard], [ret, ['or', [shl, ['+', [shl, ['load-acq', i64, ['i64->ptr', w], 144], 7], ['load-acq', i64, ['i64->ptr', w], 120]], 1], 1]]]].

%% Emit the cross-worker stealing path (lock-free Chase-Lev steal first, then overflow FIFO & runnext rescue).
% local
xa_acr_rt_core_steal() ->
    [[routine, "rt_acr_try_steal", [[w, i64], [full, i64]], '->', [i64], [attrs, noguard], ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_steal_enabled"]], 0], 0], [ret, 0]], ['let', [[nw_s, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nworkers"]], 0]]], ['if', ['<=', nw_s, 1], [ret, 0]], ['let*', [[wid, i64, [load, i64, ['i64->ptr', w], 72]], [warr_s, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]], [stc, i64, [load, i64, ['i64->ptr', w], 48]], [bounded, i64, ['if', ['and', ['==', full, 0], ['>', nw_s, 17]], 1, 0]], [max_k, i64, ['if', ['!=', bounded, 0], 16, ['-', nw_s, 1]]], [cur_c, i64, ['if', ['!=', bounded, 0], [load, i64, ['i64->ptr', ['+', stc, 123008]], 0], 0]], [vid, i64, ['if', ['and', ['!=', bounded, 0], ['>', cur_c, 0], ['<=', cur_c, nw_s]], ['-', cur_c, 1], ['+', wid, 1]]], [seen, i64, 0], [k, i64, 0]], ['if', ['==', warr_s, 0], [ret, 0]], ['if', ['>=', vid, nw_s], ['set!', vid, 0]], ['if', ['!=', bounded, 0], ['let', [[nc, i64, ['+', vid, 16]]], [store, i64, ['i64->ptr', ['+', stc, 123008]], 0, ['+', ['if', ['>=', nc, nw_s], ['-', nc, nw_s], nc], 1]]]], [while, ['<', k, max_k], ['if', ['>=', vid, nw_s], ['set!', vid, 0]], ['if', ['==', vid, wid], [progn, ['set!', vid, ['+', vid, 1]], ['if', ['>=', vid, nw_s], ['set!', vid, 0]]]], ['let*', [[victim, i64, ['+', warr_s, ['*', vid, 192]]], [v_stc, i64, ['load-acq', i64, ['i64->ptr', victim], 48]], [v_cl0, i64, ['if', ['!=', v_stc, 0], ['-', ['load-acq', i64, ['i64->ptr', ['+', v_stc, 128000]], 0], ['load-acq', i64, ['i64->ptr', ['+', v_stc, 127936]], 0]], 0]], [v_cl, i64, ['if', ['>', v_cl0, 0], v_cl0, 0]], [v_inb, i64, ['if', ['and', ['!=', v_stc, 0], ['!=', ['load-acq', i64, ['i64->ptr', ['+', v_stc, 130304]], 0], 0]], 1, 0]], [vlen, i64, ['+', ['+', v_cl, v_inb], ['load-acq', i64, ['i64->ptr', victim], 152]]], [vrn_h, i64, ['if', ['>', vlen, 0], 0, ['load-acq', i64, ['i64->ptr', victim], 80]]], [snap, i64, ['+', ['+', stc, 114688], [shl, ['and', vid, 255], 4]]], [go, i64, ['if', ['>=', vlen, 256], 1, 0]]], ['if', ['>', vlen, 0], ['set!', seen, ['or', seen, 1]]], ['if', ['==', ['load-acq', i64, ['i64->ptr', victim], 176], 0], ['set!', seen, ['or', seen, 2]]], ['if', ['and', ['or', ['>', vlen, 0], ['!=', vrn_h, 0]], ['==', go, 0]], ['let', [[tag, i64, ['if', ['>', vlen, 0], [shl, ['load-acq', i64, ['i64->ptr', victim], 160], 1], [call, "rt_acr_rn_tag", victim]]]], ['if', ['!=', tag, [load, i64, ['i64->ptr', snap], 0]], [progn, [store, i64, ['i64->ptr', snap], 0, tag], [store, i64, ['i64->ptr', snap], 8, 0], ['if', ['!=', vrn_h, 0], ['set!', seen, ['or', seen, 2]]]], ['let', [[now, i64, [call, "rt_acr_clock_now", stc]], [t0, i64, [load, i64, ['i64->ptr', snap], 8]]], ['set!', seen, ['or', seen, 1]], ['if', ['==', t0, 0], [store, i64, ['i64->ptr', snap], 8, ['if', ['==', now, 0], 1, now]], ['if', ['or', ['<', now, t0], ['>=', ['-', now, t0], 200000]], ['set!', go, 1]]]]]]], ['if', ['and', ['!=', go, 0], ['>', v_cl, 0], ['!=', v_stc, 0]], xa_acr_cl_steal_victim_form(w, wid, victim, v_stc, v_cl, snap)], ['if', ['and', ['!=', go, 0], ['!=', v_inb, 0], ['!=', v_stc, 0]], ['let', [[isa, i64, [call, "rt_acr_inbox_steal", w, wid, victim, v_stc, snap]]], ['if', ['!=', isa, 0], [ret, isa]]]], ['if', ['and', ['!=', go, 0], ['or', ['!=', ['load-acq', i64, ['i64->ptr', victim], 8], 0], ['!=', ['load-acq', i64, ['i64->ptr', victim], 80], 0]], ['==', ['load-acq', i64, ['i64->ptr', victim], 0], 0]], ['let-mv', [[old_lk, i64], [got_lk, b1]], [cas, i64, ['i64->ptr', victim], 0, 0, 1], ['if', got_lk, ['let*', [[cur, i64, 0], [prev, i64, 0], [want, i64, [shr, [load, i64, ['i64->ptr', victim], 152], 1]], [lim, i64, ['if', ['<', want, 1], 1, ['if', ['>', want, 32], 32, want]]], [got, i64, 0], [scanned, i64, 0], [first, i64, 0], [last, i64, 0]], ['set!', cur, [load, i64, ['i64->ptr', victim], 8]], [while, ['and', ['!=', cur, 0], ['<', got, lim], ['<', scanned, 64]], ['let', [[vnxt, i64, [load, i64, ['i64->ptr', cur], 56]]], ['set!', scanned, ['+', scanned, 1]], ['if', ['and', ['==', [load, i64, ['i64->ptr', cur], 16], 0], ['==', [load, i64, ['i64->ptr', cur], 144], 0]], [progn, ['if', ['==', prev, 0], [store, i64, ['i64->ptr', victim], 8, vnxt], [store, i64, ['i64->ptr', prev], 56, vnxt]], ['if', ['==', vnxt, 0], [store, i64, ['i64->ptr', victim], 16, prev]], ['store-rel', i64, ['i64->ptr', cur], 8, wid], ['if', ['==', first, 0], ['set!', first, cur], [store, i64, ['i64->ptr', last], 56, cur]], ['set!', last, cur], ['set!', got, ['+', got, 1]]], ['set!', prev, cur]], ['set!', cur, vnxt]]], ['if', ['>', got, 0], [progn, ['call-void', "rt_acr_runq_dec_locked", victim, got], [store, i64, ['i64->ptr', victim], 56, ['-', [load, i64, ['i64->ptr', victim], 56], got]], [store, i64, ['i64->ptr', last], 56, 0], ['call-void', "rt_spin_unlock", victim], [store, i64, ['i64->ptr', snap], 8, 0], [store, i64, ['i64->ptr', first], 16, 1], ['let', [[rest, i64, [load, i64, ['i64->ptr', first], 56]], [ldp, i64, ['+', [load, i64, ['i64->ptr', w], 48], 127576]]], [store, i64, ['i64->ptr', first], 56, 0], [store, i64, ['i64->ptr', ldp], 0, ['+', [load, i64, ['i64->ptr', ldp], 0], got]], ['if', ['!=', rest, 0], [progn, [while, ['!=', rest, 0], ['let', [[rn, i64, [load, i64, ['i64->ptr', rest], 56]]], [store, i64, ['i64->ptr', rest], 56, 0], xa_acr_cl_push_pub_form(w, rest, nil), ['set!', rest, rn]]], ['call-void', "rt_acr_wake_sleeping_peer", w]]]], [ret, first]], ['let', [[vrn, i64, ['load-acq', i64, ['i64->ptr', victim], 80]]], ['if', ['and', ['!=', vrn, 0], ['==', [load, i64, ['i64->ptr', vrn], 16], 0], ['==', [load, i64, ['i64->ptr', vrn], 144], 0], ['==', [call, "rt_acr_rn_tag", victim], [load, i64, ['i64->ptr', snap], 0]]], ['let-mv', [['_old_rn', i64], [rn_ok, b1]], [cas, i64, ['i64->ptr', victim], 80, vrn, 0], ['if', rn_ok, [progn, ['store-rel', i64, ['i64->ptr', vrn], 8, wid], [store, i64, ['i64->ptr', vrn], 56, 0], [store, i64, ['i64->ptr', vrn], 16, 1], [store, i64, ['i64->ptr', victim], 56, ['-', [load, i64, ['i64->ptr', victim], 56], 1]], ['call-void', "rt_spin_unlock", victim], ['let', [[ldp, i64, ['+', [load, i64, ['i64->ptr', w], 48], 127576]]], [store, i64, ['i64->ptr', ldp], 0, ['+', [load, i64, ['i64->ptr', ldp], 0], 1]]], [store, i64, ['i64->ptr', snap], 8, 0], [ret, vrn]], ['call-void', "rt_spin_unlock", victim]]], ['call-void', "rt_spin_unlock", victim]]]]]]]]], ['set!', vid, ['+', vid, 1]], ['set!', k, ['+', k, 1]]], [store, i64, ['i64->ptr', w], 168, seen], [ret, 0]]]]].

%% Emit worker wake claims and local I/O notification.
% local
xa_acr_rt_core_io_wake() ->
    [
        [
            routine,
            "rt_acr_claim_worker_wake_ex",
            [[w, i64]],
            i64,
            [
                'let*',
                [[wp, ptr, ['i64->ptr', w]], [sf, i64, ['load-acq', i64, wp, 176]]],
                ['$x13', sf, [ret, 0]],
                [
                    'if',
                    ['==', sf, 1],
                    [
                        'let-mv',
                        [['_old', i64], [claimed, b1]],
                        [cas, i64, wp, 176, 1, 0],
                        ['$x11', claimed, [xadd, i64, wp, 32, 1], [ret, 1]]
                    ]
                ],
                [
                    impl,
                    ['acr-no-reactor', [progn]],
                    [
                        portable,
                        [
                            'if',
                            ['==', sf, 2],
                            [
                                'let-mv',
                                [['_old2', i64], [claimed2, b1]],
                                [cas, i64, wp, 176, 2, 0],
                                ['$x11', claimed2, [xadd, i64, wp, 32, 1], [ret, 2]]
                            ]
                        ]
                    ]
                ]
            ],
            [ret, 0]
        ],
        [
            routine,
            "rt_acr_claim_worker_wake",
            [[w, i64]],
            i64,
            ['$x9', [k, [call, "rt_acr_claim_worker_wake_ex", w]], [ret, ['if', ['!=', k, 0], 1, 0]]]
        ],
        [
            routine,
            "rt_acr_reactor_shard_has_waiters",
            [[w, i64]],
            i64,
            [
                'let',
                [[shs, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]]],
                ['if', ['==', shs, 0], [ret, 0]],
                [
                    '$x9',
                    [
                        wid,
                        [load, i64, ['i64->ptr', w], 72],
                        nsh,
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]
                    ],
                    ['if', ['or', ['<', wid, 0], ['>=', wid, nsh]], [ret, 0]],
                    [
                        '$x9',
                        [sh, ['+', shs, [shl, wid, 7]]],
                        ['if', ['>', ['load-acq', i64, ['i64->ptr', sh], 32], 0], [ret, 1]],
                        ['if', ['==', ['load-acq', i64, ['i64->ptr', sh], 48], 0], [ret, 0]],
                        ['if', ['!=', [xchg, i64, ['i64->ptr', sh], 0, 1], 0], ['call-void', "rt_spin_lock", sh]],
                        [
                            '$x8',
                            [
                                r,
                                [load, i64, ['i64->ptr', sh], 48],
                                act,
                                [
                                    'if',
                                    [
                                        'and',
                                        ['!=', r, 0],
                                        [
                                            'or',
                                            ['!=', ['load-acq', i64, ['i64->ptr', r], 232], 0],
                                            ['!=', ['load-acq', i64, ['i64->ptr', r], 392], 0],
                                            ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0]
                                        ]
                                    ],
                                    1,
                                    0
                                ]
                            ],
                            ['store-rel', i64, ['i64->ptr', sh], 0, 0],
                            [ret, act]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_kick_worker",
            [[w, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[shs, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]]],
                ['if', ['==', shs, 0], [ret]],
                [
                    '$x9',
                    [
                        wid,
                        [load, i64, ['i64->ptr', w], 72],
                        nsh,
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]
                    ],
                    ['if', ['or', ['<', wid, 0], ['>=', wid, nsh]], [ret]],
                    [
                        '$x9',
                        [evfd, ['$x6', ['+', shs, [shl, wid, 7]], 16], one, ['ptr->i64', [alloca, 8]]],
                        [
                            '$x11',
                            ['>=', evfd, 0],
                            [store, i64, ['i64->ptr', one], 0, 1],
                            [
                                '$x9',
                                [rc, [sys, write, evfd, one, 8]],
                                [while, ['==', rc, -4], ['set!', rc, [sys, write, evfd, one, 8]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_signal_worker",
            [['$x7', w, kind]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['==', kind, 1],
                ['sys-void', futex, ['+', w, 32], 129, 1, 0, 0, 0],
                [
                    impl,
                    ['acr-no-reactor', [progn]],
                    [portable, ['if', ['==', kind, 2], ['call-void', "rt_acr_reactor_kick_worker", w]]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_wake_local_io",
            [['$x7', w, wid, act, waiter, take]],
            i64,
            ['call-void', "rt_spin_lock", w],
            [
                '$x11',
                [
                    'or',
                    ['!=', ['load-acq', i64, ['i64->ptr', act], 8], wid],
                    ['!=', [load, i64, ['i64->ptr', act], 16], 5]
                ],
                ['call-void', "rt_spin_unlock", w],
                [ret, 0]
            ],
            ['store-rel', i64, ['i64->ptr', waiter], 56, 1],
            ['$x3', ['i64->ptr', act], 128, 1, 16, ['$x12', take, 1, 0]],
            ['$x13', take, ['call-void', "rt_acr_runq_push_locked", w, act]],
            ['call-void', "rt_spin_unlock", w],
            [ret, ['$x12', take, 2, 1]]
        ]
    ].

%% Emit batched I/O wakeup and handoff bookkeeping.
% local
xa_acr_rt_core_io_wake_batch() ->
    [[routine, "rt_acr_wake_batch_on_worker", [['$x7', w, wlist, take_first]], i64, [
        '$x9',
        [
            warr,
            ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0],
            wid,
            [load, i64, ['i64->ptr', w], 72],
            self_act,
            [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122888]], 0],
            first_act,
            0,
            pushed_w,
            0,
            cur,
            wlist,
            rest_head,
            0,
            rest_tail,
            0
        ],
        ['if', ['!=', [xchg, i64, ['i64->ptr', w], 0, 1], 0], ['call-void', "rt_spin_lock", w]],
        [
            '$x9',
            [bh, 0, bt, 0, bc, 0],
            [
                while,
                ['!=', cur, 0],
                [
                    '$x8',
                    [nxt, [load, i64, ['i64->ptr', cur], 0], act, [load, i64, ['i64->ptr', cur], 40]],
                    [
                        'if',
                        ['and', ['!=', act, 0], ['==', act, self_act]],
                        [progn, ['store-rel', i64, ['i64->ptr', act], 216, 1], ['store-rel', i64, ['i64->ptr', cur], 56, 1]],
                        [
                            'if',
                            [
                                'and',
                                ['!=', act, 0],
                                ['==', ['load-acq', i64, ['i64->ptr', act], 8], wid],
                                ['==', [load, i64, ['i64->ptr', act], 16], 5]
                            ],
                            [
                                '$x9',
                                [take, ['if', ['and', ['==', first_act, 0], ['!=', take_first, 0]], 1, 0]],
                                ['store-rel', i64, ['i64->ptr', cur], 56, 1],
                                ['$x3', ['i64->ptr', act], 128, 1, 16, take],
                                [
                                    '$x12',
                                    take,
                                    ['set!', first_act, act],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', act], 56, 0],
                                        ['$x13', bt, ['set!', bh, act], [store, i64, ['i64->ptr', bt], 56, act]],
                                        ['set!', bt, act],
                                        ['$x23', bc, 1]
                                    ]
                                ]
                            ],
                            [
                                progn,
                                [store, i64, ['i64->ptr', cur], 0, 0],
                                ['$x13', rest_tail, ['set!', rest_head, cur], [store, i64, ['i64->ptr', rest_tail], 0, cur]],
                                ['set!', rest_tail, cur]
                            ]
                        ]
                    ],
                    ['set!', cur, nxt]
                ]
            ],
            [
                'if',
                ['>', bc, 0],
                [
                    'let',
                    [[wp, ptr, ['i64->ptr', w]], [tl, i64, [load, i64, ['i64->ptr', w], 16]]],
                    [store, i64, wp, 152, ['+', [load, i64, wp, 152], bc]],
                    ['if', ['==', tl, 0], [store, i64, wp, 8, bh], [store, i64, ['i64->ptr', tl], 56, bh]],
                    [store, i64, wp, 16, bt],
                    ['set!', pushed_w, 1]
                ]
            ]
        ],
        ['store-rel', i64, ['i64->ptr', w], 0, 0],
        ['set!', cur, rest_head],
        [
            while,
            ['!=', cur, 0],
            [
                '$x8',
                [nxt, [load, i64, ['i64->ptr', cur], 0], act, [load, i64, ['i64->ptr', cur], 40]],
                [
                    'if',
                    ['and', ['!=', act, 0], ['==', ['load-acq', i64, ['i64->ptr', act], 8], wid]],
                    [
                        '$x9',
                        [
                            local,
                            [call, "rt_acr_wake_local_io", w, wid, act, cur, ['if', ['==', first_act, 0], take_first, 0]]
                        ],
                        [
                            '$x12',
                            local,
                            [
                                progn,
                                ['if', ['==', local, 2], ['$x10', first_act, act, pushed_w, 1]],
                                ['set!', cur, nxt],
                                [continue]
                            ]
                        ]
                    ]
                ],
                ['if', ['!=', act, 0], [xadd, i64, ['i64->ptr', act], 208, 1]],
                [store, i64, ['i64->ptr', cur], 0, 0],
                ['store-rel', i64, ['i64->ptr', cur], 56, 1],
                [
                    '$x12',
                    act,
                    [
                        'let',
                        [[mlk, i64, ['+', act, 64]]],
                        ['call-void', "rt_spin_lock", mlk],
                        ['store-rel', i64, ['i64->ptr', act], 216, 1],
                        [
                            'let',
                            [[widx, i64, ['load-acq', i64, ['i64->ptr', act], 8]]],
                            [
                                'if',
                                ['<', widx, 0],
                                [progn, ['call-void', "rt_spin_unlock", mlk], ['sys-void', futex, ['+', act, 216], 129, 1, 0, 0, 0]],
                                [
                                    '$x9',
                                    [ow, 0, taken, 0, need_wake, 0, wake_peer, 0],
                                    [
                                        while,
                                        ['==', 1, 1],
                                        ['set!', ow, ['+', warr, ['*', widx, 192]]],
                                        ['call-void', "rt_spin_lock", ow],
                                        [
                                            'let',
                                            [[widx2, i64, ['load-acq', i64, ['i64->ptr', act], 8]]],
                                            [
                                                'if',
                                                ['==', widx2, widx],
                                                [
                                                    progn,
                                                    [
                                                        '$x11',
                                                        ['==', [load, i64, ['i64->ptr', act], 16], 5],
                                                        [store, i64, ['i64->ptr', act], 128, 0],
                                                        [
                                                            '$x11',
                                                            ['and', ['!=', ow, w], ['==', [load, i64, ['i64->ptr', act], 144], 0]],
                                                            ['store-rel', i64, ['i64->ptr', act], 8, wid],
                                                            [store, i64, ['i64->ptr', ow], 56, ['-', ['$x6', ow, 56], 1]],
                                                            ['call-void', "rt_spin_unlock", ow],
                                                            ['set!', ow, w],
                                                            ['call-void', "rt_spin_lock", ow],
                                                            [store, i64, ['i64->ptr', w], 56, ['+', [load, i64, ['i64->ptr', w], 56], 1]]
                                                        ],
                                                        [
                                                            'if',
                                                            ['and', ['==', ow, w], ['!=', take_first, 0], ['==', first_act, 0]],
                                                            [progn, [store, i64, ['i64->ptr', act], 16, 1], ['$x10', first_act, act, taken, 1]],
                                                            [progn, [store, i64, ['i64->ptr', act], 16, 0], ['call-void', "rt_acr_runq_push_locked", ow, act], ['if', ['==', ow, w], ['set!', pushed_w, 1], [progn, ['$x10', wake_peer, 1, need_wake, [call, "rt_acr_claim_worker_wake_ex", ow]], ['$x15', ['and', ['!=', need_wake, 0], ['==', ['$x6', ow, 8], ['$x6', ow, 16]]], wake_peer, 0]]]]
                                                        ]
                                                    ],
                                                    ['call-void', "rt_spin_unlock", ow],
                                                    [break]
                                                ],
                                                [progn, ['call-void', "rt_spin_unlock", ow], ['set!', widx, widx2], ['if', ['<', widx, 0], [break]]]
                                            ]
                                        ]
                                    ],
                                    ['call-void', "rt_spin_unlock", mlk],
                                    ['if', ['!=', need_wake, 0], ['call-void', "rt_acr_signal_worker", ow, need_wake]],
                                    ['if', ['!=', wake_peer, 0], ['call-void', "rt_acr_wake_sleeping_peer", ow]]
                                ]
                            ]
                        ]
                    ]
                ],
                ['if', ['!=', act, 0], ['call-void', "rt_acr_desc_release", act]],
                ['set!', cur, nxt]
            ]
        ],
        ['$x12', pushed_w, ['call-void', "rt_acr_wake_sleeping_peer_io", w]],
        [ret, first_act]
    ]]].

%% Emit pooled 4 KiB (16 KiB AArch64) closure-capture block allocation and bounded release.
% local
xa_acr_rt_core_cap_pool() ->
    [[routine, "rt_acr_cap_pgz", nil, '->', [i64], [attrs, noguard], [ret, ['if', ['==', ['arch-id'], 1], 16384, 4096]]], [routine, "rt_acr_cap_alloc", nil, '->', [i64], [attrs, noguard], ['let', [[mslot, i64, [call, "rt_acr_mag_slot", 127520]]], ['if', ['!=', mslot, 0], ['let', [[hd, i64, [load, i64, ['i64->ptr', mslot], 0]]], ['if', ['!=', hd, 0], [progn, [store, i64, ['i64->ptr', mslot], 0, [load, i64, ['i64->ptr', hd], 0]], [store, i64, ['i64->ptr', mslot], 8, ['-', [load, i64, ['i64->ptr', mslot], 8], 1]], [ret, hd]]]]]], ['let', [[lk, i64, ['sym-addr', "acr_cap_lock"]], [fp, i64, ['sym-addr', "acr_cap_free"]], [cp, i64, ['sym-addr', "acr_cap_cnt"]]], ['call-void', "rt_spin_lock", lk], ['let', [[hd, i64, [load, i64, ['i64->ptr', fp], 0]]], ['if', ['!=', hd, 0], [progn, [store, i64, ['i64->ptr', fp], 0, [load, i64, ['i64->ptr', hd], 0]], [store, i64, ['i64->ptr', cp], 0, ['-', [load, i64, ['i64->ptr', cp], 0], 1]], [xadd, i64, ['i64->ptr', ['sym-addr', "acr_cap_act"]], 0, 1], ['call-void', "rt_spin_unlock", lk], [ret, hd]]]], ['call-void', "rt_spin_unlock", lk]], ['let*', [[pgz, i64, [call, "rt_acr_cap_pgz"]], [m, i64, [sys, mmap, 0, pgz, 3, 34, -1, 0]]], ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0]], [ret, m]]], [routine, "rt_acr_cap_release", [[base, i64], [sz, i64]], '->', nil, [attrs, noguard], ['if', ['or', ['==', base, 0], ['<=', sz, 0]], [ret]], ['let', [[pgz, i64, [call, "rt_acr_cap_pgz"]], [pcap, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_pool_cap"]], 0]]], ['if', ['and', ['==', sz, pgz], ['>', pcap, 0]], [progn, ['let', [[mslot, i64, [call, "rt_acr_mag_slot", 127520]], [wcap, i64, ['if', ['<', pcap, 16], pcap, 16]]], ['if', ['!=', mslot, 0], ['let', [[cnt, i64, [load, i64, ['i64->ptr', mslot], 8]]], ['if', ['<', cnt, wcap], [progn, [store, i64, ['i64->ptr', base], 0, [load, i64, ['i64->ptr', mslot], 0]], [store, i64, ['i64->ptr', mslot], 0, base], [store, i64, ['i64->ptr', mslot], 8, ['+', cnt, 1]], ['if', ['==', cnt, 4], [xadd, i64, ['i64->ptr', ['sym-addr', "acr_cap_act"]], 0, 1]], [ret]]]]]], ['let*', [[lk, i64, ['sym-addr', "acr_cap_lock"]], [fp, i64, ['sym-addr', "acr_cap_free"]], [cp, i64, ['sym-addr', "acr_cap_cnt"]], [nw_c, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nworkers"]], 0]], [gmax, i64, ['if', ['>', nw_c, 16], [shl, nw_c, 4], 256]], [gcap, i64, ['if', ['<', pcap, 16], pcap, gmax]]], ['call-void', "rt_spin_lock", lk], ['let', [[gcnt, i64, [load, i64, ['i64->ptr', cp], 0]]], ['if', ['<', gcnt, gcap], [progn, [store, i64, ['i64->ptr', base], 0, [load, i64, ['i64->ptr', fp], 0]], [store, i64, ['i64->ptr', fp], 0, base], [store, i64, ['i64->ptr', cp], 0, ['+', gcnt, 1]], [xadd, i64, ['i64->ptr', ['sym-addr', "acr_cap_act"]], 0, 1], ['call-void', "rt_spin_unlock", lk], [ret]]]], ['call-void', "rt_spin_unlock", lk]]]]], ['sys-void', munmap, base, sz], [ret]], [routine, "rt_acr_cap_reclaim_idle", [[w, i64], [wseq_s, i64], [dl, i64]], '->', nil, [attrs, noguard], ['let*', [[pcap, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_pool_cap"]], 0]], [keep, i64, ['if', ['<=', pcap, 16], 0, 4]], [pgz, i64, [call, "rt_acr_cap_pgz"]], [epfd, i64, -1], [mslot, i64, ['+', [load, i64, ['i64->ptr', w], 48], 127520]]], xa_acr_rt_core_idle_epfd(), ['if', ['and', ['>', keep, 0], ['<=', [load, i64, ['i64->ptr', mslot], 8], keep], ['<=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_cap_cnt"]], 0], keep]], [ret]], ['if', ['and', ['>', keep, 0], ['==', [call, "rt_acr_cap_trim_ready"], 0]], [ret]], [while, ['and', ['>', [load, i64, ['i64->ptr', mslot], 8], keep], ['!=', [load, i64, ['i64->ptr', mslot], 0], 0], ['==', [call, "rt_acr_slab_reclaim_yield", w, wseq_s, dl, epfd], 0]], ['let*', [[hd, i64, [load, i64, ['i64->ptr', mslot], 0]], [nx, i64, [load, i64, ['i64->ptr', hd], 0]]], [store, i64, ['i64->ptr', mslot], 0, nx], [store, i64, ['i64->ptr', mslot], 8, ['-', [load, i64, ['i64->ptr', mslot], 8], 1]], ['sys-void', munmap, hd, pgz]]], ['let', [[cp, i64, ['sym-addr', "acr_cap_cnt"]], [fp, i64, ['sym-addr', "acr_cap_free"]], [lk, i64, ['sym-addr', "acr_cap_lock"]]], [while, ['and', ['>', ['load-acq', i64, ['i64->ptr', cp], 0], keep], ['==', [call, "rt_acr_slab_reclaim_yield", w, wseq_s, dl, epfd], 0]], ['let', [[batch, i64, 0]], ['call-void', "rt_spin_lock", lk], ['let', [[gcnt, i64, [load, i64, ['i64->ptr', cp], 0]]], ['if', ['and', ['==', ['load-acq', i64, ['i64->ptr', w], 32], wseq_s], ['>', gcnt, keep]], ['let', [[want, i64, ['-', gcnt, keep]], [n, i64, 0]], ['if', ['>', want, 16], ['set!', want, 16]], [while, ['<', n, want], ['let', [[hd, i64, [load, i64, ['i64->ptr', fp], 0]]], ['if', ['==', hd, 0], [break]], [store, i64, ['i64->ptr', fp], 0, [load, i64, ['i64->ptr', hd], 0]], [store, i64, ['i64->ptr', hd], 0, batch], ['set!', batch, hd], ['set!', n, ['+', n, 1]]]], [store, i64, ['i64->ptr', cp], 0, ['-', gcnt, n]]]]], ['call-void', "rt_spin_unlock", lk], ['if', ['==', batch, 0], [break]], [while, ['!=', batch, 0], ['let', [[nx, i64, [load, i64, ['i64->ptr', batch], 0]]], ['sys-void', munmap, batch, pgz], ['set!', batch, nx]]]]]], [ret]]]].

%% Emit zero-mmap small closure-capture copying with fallback to rt_w2p_copy_capture.
% local
xa_acr_rt_core_cap_copy() ->
    [
        [
            routine,
            "rt_acr_cap_copy_one_small",
            [['$x7', vw, ns, hp, os, ob, tab, cnt_slot, bump_slot, end_lim, dst_tc]],
            i64,
            [
                'let',
                [[tg, i64, ['and', vw, 7]]],
                ['if', ['or', ['==', tg, 0], ['==', vw, 7]], [ret, vw]],
                [
                    'let*',
                    [
                        [obj, i64, ['-', vw, tg]],
                        [
                            in_src,
                            b1,
                            [
                                'or',
                                ['and', ['!=', ns, 0], ['u>=', obj, ns], ['u<', obj, hp]],
                                ['and', ['!=', os, 0], ['u>=', obj, os], ['u<', obj, ob]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['not', in_src],
                        [
                            progn,
                            [
                                'if',
                                ['and', ['==', tg, 5], ['==', ['and', [load, i64, ['i64->ptr', obj], 0], 248], 40]],
                                [ret, -1]
                            ],
                            [
                                'if',
                                ['or', ['==', tg, 2], ['==', tg, 5]],
                                [
                                    'let',
                                    [[hdr, i64, [load, i64, ['i64->ptr', obj], 0]]],
                                    [
                                        'if',
                                        ['or', ['!=', ['and', hdr, 4], 0], ['==', ['and', hdr, 248], 144]],
                                        ['if', ['==', [call, "rt_w2p_sbin_register_tc", dst_tc, ['-', obj, 16]], 0], [ret, -3]]
                                    ]
                                ]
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
                        '$x9',
                        [idx, ['and', ['xor', [shr, obj, 3], [shr, obj, 10]], 63]],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                '$x9',
                                [k, ['$x6', ['+', tab, [shl, idx, 4]], 0]],
                                ['if', ['==', k, 0], [break]],
                                ['$x14', ['==', k, obj], ['$x6', ['+', tab, [shl, idx, 4]], 8]],
                                ['set!', idx, ['and', ['+', idx, 1], 63]]
                            ]
                        ],
                        [
                            '$x8',
                            [
                                cnt,
                                ['$x6', cnt_slot, 0],
                                hdr,
                                [load, i64, ['i64->ptr', obj], 0],
                                sub,
                                ['and', hdr, 248],
                                totb,
                                [shr, hdr, 8],
                                dst,
                                [load, i64, ['i64->ptr', bump_slot], 0]
                            ],
                            ['if', ['and', ['==', tg, 5], ['==', sub, 40]], [ret, -1]],
                            ['if', ['or', ['>=', cnt, 48], ['u>', ['+', dst, totb], end_lim]], [ret, -2]],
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
                                '$x9',
                                [nv, ['or', dst, tg]],
                                [store, i64, ['i64->ptr', bump_slot], 0, ['+', dst, totb]],
                                ['$x3', ['i64->ptr', ['+', tab, [shl, idx, 4]]], 0, obj, 8, nv],
                                [store, i64, ['i64->ptr', cnt_slot], 0, ['+', cnt, 1]],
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
                                                [ret, -3],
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
            "rt_acr_copy_capture",
            [[clo, val], [dst_tc, i64]],
            '->',
            [val, i64, i64, i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [
                        '$x2',
                        cw,
                        ['val->i64', clo],
                        cobj,
                        ['-', cw, 4],
                        ns,
                        ['tc-load', 'nursery-start'],
                        hp,
                        ['hp-get'],
                        os,
                        ['tc-load', 'old-start'],
                        ob,
                        ['tc-load', 'old-bump']
                    ],
                    [in_n, b1, ['and', ['!=', ns, 0], ['u>=', cobj, ns], ['u<', cobj, hp]]],
                    [in_o, b1, ['and', ['!=', os, 0], ['u>=', cobj, os], ['u<', cobj, ob]]]
                ],
                ['if', ['not', ['or', in_n, in_o]], [ret, clo, 0, 0, 0]],
                [
                    '$x8',
                    [pgz, [call, "rt_acr_cap_pgz"], blk, [call, "rt_acr_cap_alloc"]],
                    ['$x16', ['==', blk, 0], "rt_w2p_copy_capture", clo, dst_tc],
                    [
                        '$x8',
                        [
                            tab,
                            ['ptr->i64', [alloca, 1024]],
                            cnt_slot,
                            ['ptr->i64', [alloca, 8]],
                            bump_slot,
                            ['ptr->i64', [alloca, 8]],
                            end_lim,
                            ['+', blk, pgz],
                            zi,
                            0
                        ],
                        [while, ['<', zi, 1024], [store, i64, ['i64->ptr', ['+', tab, zi]], 0, 0], ['$x23', zi, 16]],
                        [store, i64, ['i64->ptr', cnt_slot], 0, 0],
                        [store, i64, ['i64->ptr', bump_slot], 0, blk],
                        [
                            '$x9',
                            [
                                ncw,
                                [call, "rt_acr_cap_copy_one_small", cw, ns, hp, os, ob, tab, cnt_slot, bump_slot, end_lim, dst_tc],
                                ovf,
                                0
                            ],
                            [
                                '$x11',
                                ['or', ['==', ncw, -1], ['==', ncw, -3]],
                                ['call-void', "rt_acr_cap_release", blk, pgz],
                                [ret, [nil], ncw, 0, 0]
                            ],
                            ['$x15', ['==', ncw, -2], ovf, 1],
                            [
                                '$x9',
                                [scan, blk],
                                [
                                    while,
                                    ['and', ['==', ovf, 0], ['u<', scan, [load, i64, ['i64->ptr', bump_slot], 0]]],
                                    [
                                        '$x8',
                                        [
                                            hdr,
                                            [load, i64, ['i64->ptr', scan], 0],
                                            sub,
                                            ['and', hdr, 248],
                                            totb,
                                            [shr, hdr, 8],
                                            sbeg,
                                            0,
                                            send,
                                            0
                                        ],
                                        [
                                            'if',
                                            ['==', sub, 8],
                                            [progn, ['set!', sbeg, ['+', scan, 8]], ['set!', send, ['+', scan, 24]]],
                                            [
                                                'if',
                                                [
                                                    'or',
                                                    ['==', sub, 24],
                                                    ['==', sub, 64],
                                                    ['==', sub, 120],
                                                    ['==', sub, 152],
                                                    ['==', sub, 176],
                                                    ['==', sub, 200]
                                                ],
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
                                                    '$x8',
                                                    [
                                                        ov,
                                                        [load, i64, ['i64->ptr', p], 0],
                                                        nv,
                                                        [call, "rt_acr_cap_copy_one_small", ov, ns, hp, os, ob, tab, cnt_slot, bump_slot, end_lim, dst_tc]
                                                    ],
                                                    [
                                                        '$x11',
                                                        ['or', ['==', nv, -1], ['==', nv, -3]],
                                                        ['call-void', "rt_acr_cap_release", blk, pgz],
                                                        [ret, [nil], nv, 0, 0]
                                                    ],
                                                    ['$x11', ['==', nv, -2], ['set!', ovf, 1], [break]],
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
                                '$x12',
                                ovf,
                                [
                                    progn,
                                    ['call-void', "rt_w2p_sbin_release_all_tc", dst_tc, 1],
                                    ['call-void', "rt_w1s_fut_weak_release_all", dst_tc, 0],
                                    ['call-void', "rt_w2p_fut_drain_dead", dst_tc],
                                    ['call-void', "rt_w1s_fut_weak_unmap_tab", dst_tc],
                                    ['call-void', "rt_acr_cap_release", blk, pgz],
                                    [tailcall, "rt_w2p_copy_capture", clo, dst_tc]
                                ]
                            ],
                            [ret, ['i64->val', ncw], blk, [load, i64, ['i64->ptr', bump_slot], 0], end_lim]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Emit the ACR old-gen slab pool's size classes (buckets: 64K, 128K, 256K, 512K, 1M, 2M), the promotion limit of a
%% pooled slab, and the byte cap with its CAS reservation.
% local
xa_acr_rt_core_old_pool_sizing() ->
    [
        [
            routine,
            "rt_acr_old_bucket",
            [[sz, i64]],
            i64,
            ['if', ['==', sz, 65536], [ret, 0]],
            ['if', ['==', sz, 131072], [ret, 1]],
            ['if', ['==', sz, 262144], [ret, 2]],
            ['if', ['==', sz, 524288], [ret, 3]],
            ['if', ['==', sz, 1048576], [ret, 4]],
            ['if', ['==', sz, 2097152], [ret, 5]],
            [ret, -1]
        ],
        [
            routine,
            "rt_acr_old_soft_end",
            [['$x7', tc, os, oe, nsz]],
            i64,
            [
                'let',
                [[osz, i64, ['-', oe, os]]],
                [
                    '$x14',
                    [
                        'or',
                        ['u<', osz, 65536],
                        ['u>', osz, 2097152],
                        ['!=', ['and', osz, ['-', osz, 1]], 0],
                        ['!=', ['$x6', tc, 122904], 0]
                    ],
                    oe
                ],
                [
                    '$x8',
                    [
                        semi,
                        ['$x6', tc, 80],
                        lim,
                        ['$x40', os, ['+', ['if', ['u<', semi, 65536], 65536, semi], nsz], 4096]
                    ],
                    [ret, ['if', ['u<', lim, oe], lim, oe]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_old_pool_reserve",
            [['$x7', sz, cap]],
            i64,
            [
                'let',
                [[bp, ptr, ['i64->ptr', ['sym-addr', "acr_old_pool_bytes"]]]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[cur, i64, ['load-acq', i64, bp, 0]]],
                        ['if', ['or', ['<', cur, 0], ['u>', ['+', cur, sz], cap]], [ret, 0]],
                        ['let-mv', [['_old', i64], [ok, b1]], [cas, i64, bp, 0, cur, ['+', cur, sz]], ['if', ok, [ret, 1]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_old_pool_cap",
            nil,
            i64,
            [
                '$x8',
                [cp, ['sym-addr', "acr_old_pool_cap"], raw, ['load-acq', i64, ['i64->ptr', cp], 0]],
                [
                    'if',
                    ['==', raw, 0],
                    [
                        'let',
                        [
                            [
                                ocap,
                                i64,
                                [
                                    call,
                                    "rt_acr_parse_env_u64",
                                    ['val->i64', [data, "acr_d_env_old_pool_cap"]],
                                    23,
                                    67108864,
                                    0,
                                    1073741824
                                ]
                            ]
                        ],
                        [
                            'let-mv',
                            [[old, i64], [ok, b1]],
                            [cas, i64, ['i64->ptr', cp], 0, 0, ['+', ocap, 1]],
                            ['set!', raw, ['if', ok, ['+', ocap, 1], old]]
                        ]
                    ]
                ],
                [ret, ['if', ['>', raw, 0], ['-', raw, 1], 0]]
            ]
        ]
    ].

%% Emit byte-capped power-of-2 ACR old-gen slab pool allocation and release (zero-filled reuse, warm or page-dropped).
% local
xa_acr_rt_core_old_pool() ->
    [
        [
            routine,
            "rt_acr_old_alloc",
            [[sz, i64]],
            i64,
            [
                '$x8',
                [b, [call, "rt_acr_old_bucket", sz], cap, ['if', ['>=', b, 0], [call, "rt_acr_old_pool_cap"], 0]],
                [
                    '$x11',
                    ['and', ['>=', b, 0], ['>', cap, 0]],
                    [xadd, i64, ['i64->ptr', ['+', ['sym-addr', "acr_old_bkt_act"], [shl, b, 3]]], 0, 1],
                    [
                        '$x9',
                        [mslot, [call, "rt_acr_mag_slot", ['+', 127792, [shl, b, 4]]]],
                        [
                            'if',
                            ['!=', mslot, 0],
                            [
                                'let',
                                [[hd, i64, [load, i64, ['i64->ptr', mslot], 0]]],
                                [
                                    'if',
                                    ['!=', hd, 0],
                                    [
                                        progn,
                                        [
                                            '$x3',
                                            ['i64->ptr', mslot],
                                            0,
                                            [load, i64, ['i64->ptr', hd], 0],
                                            8,
                                            ['-', [load, i64, ['i64->ptr', mslot], 8], 1]
                                        ],
                                        [store, i64, ['i64->ptr', hd], 0, 0],
                                        [xadd, i64, ['i64->ptr', ['sym-addr', "acr_old_pool_bytes"]], 0, ['-', 0, sz]],
                                        [xadd, i64, ['i64->ptr', ['sym-addr', "acr_old_pool_hits"]], 0, 1],
                                        [ret, hd]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        '$x8',
                        [
                            lk,
                            ['sym-addr', "acr_old_pool_lock"],
                            fp,
                            ['+', ['sym-addr', "acr_old_pool_free"], [shl, b, 3]],
                            cp,
                            ['+', ['sym-addr', "acr_old_pool_cnt"], [shl, b, 3]]
                        ],
                        [
                            '$x12',
                            ['load-acq', i64, ['i64->ptr', fp], 0],
                            [
                                progn,
                                ['if', ['!=', [xchg, i64, ['i64->ptr', lk], 0, 1], 0], ['call-void', "rt_spin_lock", lk]],
                                [
                                    'let',
                                    [[hd, i64, [load, i64, ['i64->ptr', fp], 0]]],
                                    [
                                        '$x11',
                                        ['!=', hd, 0],
                                        [store, i64, ['i64->ptr', fp], 0, [load, i64, ['i64->ptr', hd], 0]],
                                        [store, i64, ['i64->ptr', cp], 0, ['-', [load, i64, ['i64->ptr', cp], 0], 1]],
                                        ['store-rel', i64, ['i64->ptr', lk], 0, 0],
                                        [store, i64, ['i64->ptr', hd], 0, 0],
                                        [xadd, i64, ['i64->ptr', ['sym-addr', "acr_old_pool_bytes"]], 0, ['-', 0, sz]],
                                        [xadd, i64, ['i64->ptr', ['sym-addr', "acr_old_pool_hits"]], 0, 1],
                                        [ret, hd]
                                    ]
                                ],
                                ['store-rel', i64, ['i64->ptr', lk], 0, 0]
                            ]
                        ]
                    ],
                    [xadd, i64, ['i64->ptr', ['sym-addr', "acr_old_pool_misses"]], 0, 1]
                ],
                [ret, [sys, mmap, 0, sz, 3, 34, -1, 0]]
            ]
        ],
        [
            routine,
            "rt_acr_old_dn_zero",
            [['$x7', p, pg]],
            i64,
            [
                impl,
                [apple, [ret, 0]],
                [
                    portable,
                    [
                        '$x8',
                        [st, ['sym-addr', "acr_old_pool_dnz"], v, ['load-acq', i64, ['i64->ptr', st], 0]],
                        ['$x14', ['!=', v, 0], ['if', ['==', v, 1], 1, 0]],
                        [store, i64, ['i64->ptr', p], 0, -1],
                        [
                            '$x8',
                            [
                                rc,
                                [call, "rt_acr_madvise_inward", p, ['+', p, pg]],
                                ok,
                                ['if', ['and', ['==', rc, 0], ['==', [load, i64, ['i64->ptr', p], 0], 0]], 1, 0]
                            ],
                            ['if', ['==', ok, 0], [store, i64, ['i64->ptr', p], 0, 0]],
                            ['store-rel', i64, ['i64->ptr', st], 0, ['if', ['==', ok, 0], 2, 1]],
                            [ret, ok]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_old_zero",
            [['$x7', p, sz, zlen]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[pg, i64, [call, "rt_acr_pagesz"]]],
                [
                    'if',
                    [
                        'and',
                        [
                            'u>',
                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_old_pool_bytes"]], 0],
                            [call, "rt_acr_old_warm_cap"]
                        ],
                        ['>=', pg, 4096],
                        ['u<', pg, zlen],
                        ['==', ['and', p, ['-', pg, 1]], 0],
                        ['==', ['and', sz, ['-', pg, 1]], 0],
                        ['!=', [call, "rt_acr_old_dn_zero", ['+', p, pg], pg], 0]
                    ],
                    [
                        progn,
                        [memset, ['i64->ptr', p], [trunc, i8, 0], pg],
                        [
                            '$x12',
                            [
                                call,
                                "rt_acr_madvise_inward",
                                ['+', p, pg],
                                ['+', p, ['and', ['+', zlen, ['-', pg, 1]], ['-', 0, pg]]]
                            ],
                            [memset, ['i64->ptr', ['+', p, pg]], [trunc, i8, 0], ['-', zlen, pg]]
                        ]
                    ],
                    [memset, ['i64->ptr', p], [trunc, i8, 0], zlen]
                ],
                [ret]
            ]
        ],
        [
            routine,
            "rt_acr_old_free",
            [['$x7', p, sz, used]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['or', ['==', p, 0], ['<=', sz, 0]], [ret]],
            ['$x16', ['==', sz, [call, "rt_acr_cap_pgz"]], "rt_acr_cap_release", p, sz],
            [
                '$x8',
                [b, [call, "rt_acr_old_bucket", sz], cap, ['if', ['>=', b, 0], [call, "rt_acr_old_pool_cap"], 0]],
                [
                    'if',
                    ['and', ['>=', b, 0], ['>', cap, 0]],
                    [
                        '$x12',
                        [call, "rt_acr_old_pool_reserve", sz, cap],
                        [
                            '$x8',
                            [
                                zlen0,
                                ['if', ['or', ['<', used, 0], ['u>', used, sz]], sz, ['and', ['+', used, 7], -8]],
                                zlen,
                                ['if', ['u>', zlen0, sz], sz, zlen0],
                                mslot,
                                [call, "rt_acr_mag_slot", ['+', 127792, [shl, b, 4]]],
                                wcap,
                                ['if', ['>', b, 3], 1, [shr, 8, b]]
                            ],
                            [
                                '$x12',
                                mslot,
                                [
                                    'let',
                                    [[cnt, i64, [load, i64, ['i64->ptr', mslot], 8]]],
                                    [
                                        '$x11',
                                        ['<', cnt, wcap],
                                        ['if', ['>', zlen, 0], [memset, ['i64->ptr', p], [trunc, i8, 0], zlen]],
                                        [store, i64, ['i64->ptr', p], 0, [load, i64, ['i64->ptr', mslot], 0]],
                                        ['$x3', ['i64->ptr', mslot], 0, p, 8, ['+', cnt, 1]],
                                        [ret]
                                    ]
                                ]
                            ],
                            ['if', ['>', zlen, 0], ['call-void', "rt_acr_old_zero", p, sz, zlen]],
                            [
                                '$x8',
                                [
                                    lk,
                                    ['sym-addr', "acr_old_pool_lock"],
                                    fp,
                                    ['+', ['sym-addr', "acr_old_pool_free"], [shl, b, 3]],
                                    cp,
                                    ['+', ['sym-addr', "acr_old_pool_cnt"], [shl, b, 3]]
                                ],
                                ['if', ['!=', [xchg, i64, ['i64->ptr', lk], 0, 1], 0], ['call-void', "rt_spin_lock", lk]],
                                [store, i64, ['i64->ptr', p], 0, [load, i64, ['i64->ptr', fp], 0]],
                                [store, i64, ['i64->ptr', fp], 0, p],
                                [store, i64, ['i64->ptr', cp], 0, ['+', [load, i64, ['i64->ptr', cp], 0], 1]],
                                ['store-rel', i64, ['i64->ptr', lk], 0, 0]
                            ],
                            [
                                'if',
                                [
                                    'u>',
                                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_old_pool_bytes"]], 0],
                                    [call, "rt_acr_old_warm_cap"]
                                ],
                                ['call-void', "rt_acr_old_pool_trim_idle", 0, 0, 0, -1]
                            ],
                            [ret]
                        ]
                    ]
                ]
            ],
            ['sys-void', munmap, p, sz],
            [ret]
        ]
    ].

%% Zip parallel key and value lists into an alist of `(key . val)` pairs for `xa-air-rt-pal-ffi-sub`.
% local
xa_acr_rt_core_zip_pairs(Keys, Vals, Acc) ->
    case ((Keys =:= nil orelse Keys =:= []) orelse (Vals =:= nil orelse Vals =:= [])) of
        true -> Acc;
        false ->
            xa_acr_rt_core_zip_pairs(
                al_cdr(Keys),
                al_cdr(Vals),
                al_cons(al_cons(al_car(Keys), al_car(Vals)), Acc)
            )
    end.

%% Reverse proper list `xs` onto improper or proper tail `tail` in one tail-recursive pass.
% local
xa_acr_rt_core_rev_tail(Xs, Tail) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Tail;
        false -> xa_acr_rt_core_rev_tail(al_cdr(Xs), al_cons(al_car(Xs), Tail))
    end.

%% Rewrite one expanded ACR runtime shorthand form via a quoted `(op arity . tmpl)` table; wrong arity fails closed.
% local
xa_acr_rt_core_rewrite(X) ->
    case (not (is_list(X) andalso X =/= [])) of
        true -> X;
        false ->
            Hit = assoc(
                al_car(X),
                [
                    ['@l', 2, load, i64, ['i64->ptr', '_a_'], '_b_'],
                    ['@la', 2, 'load-acq', i64, ['i64->ptr', '_a_'], '_b_'],
                    ['@s', 3, store, i64, ['i64->ptr', '_a_'], '_b_', '_c_'],
                    ['@sr', 3, 'store-rel', i64, ['i64->ptr', '_a_'], '_b_', '_c_'],
                    ['@gl', 1, load, i64, ['i64->ptr', ['sym-addr', '_a_']], 0],
                    ['@gla', 1, 'load-acq', i64, ['i64->ptr', ['sym-addr', '_a_']], 0],
                    ['@gs', 2, store, i64, ['i64->ptr', ['sym-addr', '_a_']], 0, '_b_'],
                    ['@gsr', 2, 'store-rel', i64, ['i64->ptr', ['sym-addr', '_a_']], 0, '_b_'],
                    [
                        '@spin',
                        1,
                        'if',
                        ['!=', [xchg, i64, ['i64->ptr', '_a_'], 0, 1], 0],
                        ['call-void', "rt_spin_lock", '_a_']
                    ],
                    ['@unspin', 1, 'store-rel', i64, ['i64->ptr', '_a_'], 0, 0]
                ]
            ),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> X;
                false ->
                    Arity = al_car(al_cdr(Hit)),
                    Tmpl = al_cdr(al_cdr(Hit)),
                    Args = al_cdr(X),
                    case (not (al_len(Args) == Arity)) of
                        true -> error("xa-acr-rt-core-rewrite: arity mismatch");
                        false -> xa_air_rt_pal_ffi_sub(Tmpl, xa_acr_rt_core_zip_pairs(['_a_', '_b_', '_c_'], Args, nil))
                    end
            end
    end.

%% Iterative explicit-stack bottom-up tree walker for `xa-acr-rt-core-expand` (proper lists and dotted pairs).
% local
xa_acr_rt_core_expand_walk(Stk) ->
    Fr = al_car(Stk),
    Pending = al_car(Fr),
    Done = al_cdr(Fr),
    case (not (is_list(Pending) andalso Pending =/= [])) of
        true -> Built = case (Pending =:= nil orelse Pending =:= []) of
            true -> xa_acr_rt_core_rewrite(lists:reverse(Done));
            false -> xa_acr_rt_core_rev_tail(Done, Pending)
        end,
        case al_null(al_cdr(Stk)) of
            true -> Built;
            false ->
                Pfr = al_car(al_cdr(Stk)),
                xa_acr_rt_core_expand_walk(al_cons([al_car(Pfr) | al_cons(Built, al_cdr(Pfr))], al_cdr(al_cdr(Stk))))
        end;
        false -> case al_pairp(al_car(Pending)) of
            true -> xa_acr_rt_core_expand_walk([[al_car(Pending)] | al_cons(al_cons(al_cdr(Pending), Done), al_cdr(Stk))]);
            false -> xa_acr_rt_core_expand_walk(al_cons([al_cdr(Pending) | al_cons(al_car(Pending), Done)], al_cdr(Stk)))
        end
    end.

%% Expand compact ACR pointer/atomic/spinlock shorthands across a routine list.
xa_acr_rt_core_expand(Forms) ->
    xa_acr_rt_core_expand_walk([[Forms]]).

%% Return Alien-S v2 routines for env config parsing, the refcounted descriptor pool,
%% 65536-bucket actor hash table, runqueue helpers, and lazy main actor setup.
xa_acr_rt_core_routines() ->
    xa_acr_rt_core_expand(
        xa_air_rt_w1n_expand_list(
            (xa_acr_rt_core_env_and_tc_cleanup() ++ xa_acr_rt_core_slab_alloc() ++ xa_acr_rt_core_slab_release() ++ xa_acr_rt_core_slab_idle() ++ xa_acr_rt_core_tc_pool_get() ++ xa_acr_rt_core_tc_pool_state() ++ xa_acr_rt_core_cap_pool() ++ xa_acr_rt_core_cap_copy() ++ xa_acr_rt_core_old_pool_sizing() ++ xa_acr_rt_core_old_pool() ++ xa_acr_rt_old_pool_maint() ++ xa_acr_rt_old_pool_drain() ++ xa_acr_rt_core_compact_blocks() ++ xa_acr_rt_core_msg_mag() ++ xa_acr_rt_core_msg_pool() ++ xa_acr_rt_core_msg_pool_maint() ++ xa_acr_rt_core_sparse_snapshot() ++ xa_acr_rt_core_stack_image() ++ xa_acr_rt_core_stack_attach() ++ xa_acr_rt_core_spawn_args() ++ xa_acr_rt_core_descriptors() ++ xa_acr_rt_core_actor_table() ++ xa_acr_rt_core_actor_table_unlink() ++ xa_acr_rt_core_timer_heap() ++ xa_acr_rt_core_runqueue_pop() ++ xa_acr_rt_core_peer_wake() ++ xa_acr_rt_core_steal() ++ xa_acr_rt_core_io_wake() ++ xa_acr_rt_core_io_wake_batch() ++ xa_acr_rt_core_main_actor()),
            nil,
            xa_air_rt_w1n_stmpl(),
            nil
        )
    ).

%% Alien semantics helpers

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.


% [Alien pure view (erlang) | 26 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w2p_lock_codec_routines/0, xa_air_rt_w2p_lock_codec_routines_lazy/0]).

%% Compact Wave 2 parallel lock, channel, and codec routines (part 1).
% local
xa_air_rt_w2p_lock_g_1() ->
    [
        [
            routine,
            "rt_spin_lock",
            [[lock_ptr, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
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
            i64,
            ['if', ['u>', nbytes, 536870912], [ret, 0]],
            [
                '$x8',
                [
                    sz,
                    ['if', ['<=', nbytes, 0], 8, ['and', ['+', nbytes, 7], -8]],
                    tc,
                    ['tc-load', base],
                    sb,
                    [load, i64, ['i64->ptr', ['+', tc, 320]], 0]
                ],
                [
                    'if',
                    ['and', ['!=', sb, 2], ['u<=', sz, 4096]],
                    [
                        '$x9',
                        [tp, ['$x6', ['+', tc, 69936], 0], te, ['$x6', ['+', tc, 69944], 0]],
                        [
                            '$x11',
                            ['and', ['u<=', tp, te], ['u<=', sz, ['-', te, tp]]],
                            [store, i64, ['i64->ptr', ['+', tc, 69936]], 0, ['+', tp, sz]],
                            [ret, tp]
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
                                    ['$x2', p, [load, i64, pp_addr, 0], pend, [load, i64, pe_addr, 0]]
                                ],
                                [
                                    'if',
                                    ['u>', ['+', p, 32768], pend],
                                    [
                                        '$x9',
                                        [m, [sys, mmap, 0, 8388608, 3, 34, -1, 0]],
                                        [
                                            '$x11',
                                            ['or', ['<=', m, 0], ['u>', m, -4096]],
                                            [store, i64, tlp, 0, ['and', [load, i64, tlp, 0], -2]],
                                            ['store-rel', i64, lp, 0, 0],
                                            [ret, 0]
                                        ],
                                        [
                                            impl,
                                            [static, ['$x10', p, m, pend, ['+', m, 8388608]], [store, i64, pe_addr, 0, pend]],
                                            [
                                                portable,
                                                [
                                                    'let',
                                                    [[hp_addr, ptr, ['i64->ptr', ['sym-addr', "rt_perm_chunk_head"]]]],
                                                    ['$x3', ['i64->ptr', m], 0, [load, i64, hp_addr, 0], 8, 8388608],
                                                    [store, i64, hp_addr, 0, m]
                                                ],
                                                ['$x10', p, ['+', m, 16], pend, ['+', m, 8388608]],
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
                        '$x8',
                        [
                            cur_hp,
                            ['hp-get'],
                            sbhp,
                            [load, i64, ['i64->ptr', ['+', tc, 408]], 0],
                            used,
                            ['if', ['u>', cur_hp, sbhp], ['-', cur_hp, sbhp], 0],
                            mlft,
                            [load, i64, ['i64->ptr', ['+', tc, 336]], 0]
                        ],
                        [
                            'if',
                            ['or', ['u>', used, mlft], ['u>', sz, ['-', mlft, used]]],
                            [progn, ['call-void', "rt_sandbox_mem_err"], [ret, 0]]
                        ],
                        [
                            '$x8',
                            [
                                nrem,
                                ['-', ['-', mlft, used], sz],
                                orig_hl,
                                [load, i64, ['i64->ptr', ['+', tc, 368]], 0],
                                avail,
                                ['if', ['u>=', orig_hl, cur_hp], ['-', orig_hl, cur_hp], 0]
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
                            ['$x2', p, [load, i64, pp_addr, 0], pend, [load, i64, pe_addr, 0]]
                        ],
                        [
                            'if',
                            ['u>', ['+', p, sz], pend],
                            [
                                '$x8',
                                [
                                    need,
                                    ['+', sz, 16],
                                    chunk,
                                    ['if', ['u<', need, 8388608], 8388608, ['and', ['+', need, 4095], -4096]],
                                    m,
                                    [sys, mmap, 0, chunk, 3, 34, -1, 0]
                                ],
                                [
                                    '$x11',
                                    ['or', ['<=', m, 0], ['u>', m, -4096]],
                                    [store, i64, tlp, 0, ['and', [load, i64, tlp, 0], -2]],
                                    ['store-rel', i64, lp, 0, 0],
                                    [ret, 0]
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
            i64,
            ['if', ['u>', nbytes, 536870912], [progn, ['call-void', "rt_prim_oob"], [ret, 0]]],
            [
                '$x9',
                [p, [call, "rt_perm_alloc_try", nbytes]],
                ['if', ['==', p, 0], [progn, ['call-void', "rt_gc_oom"], [ret, 0]]],
                [ret, p]
            ]
        ],
        [
            routine,
            "rt_w2p_alloc_local_id",
            nil,
            i64,
            [
                'let',
                [[ap, ptr, ['i64->ptr', ['sym-addr', "rt_next_local_id"]]]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        '$x8',
                        [cur, ['load-acq', i64, ap, 0], base, ['if', ['<', cur, 2], 2, cur], nxt, ['+', base, 1]],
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
            i64,
            [
                '$x9',
                [s, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_semi_size"]], 0]],
                [ret, ['if', ['<=', s, 0], 33554432, s]]
            ]
        ]
    ].

%% Compact Wave 2 parallel lock, channel, and codec routines (part 2).
% local
xa_air_rt_w2p_lock_g_2() ->
    [
        [
            routine,
            "rt_w2p_sym_find_range",
            [['$x7', cur_in, stop, src_bytes, slen, h, downcase_src]],
            val,
            [
                '$x9',
                [m80, -9187201950435737472, c3f, 4557430888798830399, c25, 2676586395008836901, cur, cur_in],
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
                                ['$x2', no, ['-', ['val->i64', nv], 2], nl, [load, i64, ['i64->ptr', no], 8]]
                            ],
                            [
                                'if',
                                ['==', nl, slen],
                                [
                                    '$x9',
                                    [sb, ['+', no, 16], k, 0, ok, 1],
                                    [
                                        while,
                                        ['<=', ['+', k, 8], slen],
                                        [
                                            '$x9',
                                            [q1, ['$x6', ['+', src_bytes, k], 0], q2, ['$x6', ['+', sb, k], 0]],
                                            [
                                                'if',
                                                ['!=', q1, q2],
                                                [
                                                    'if',
                                                    ['and', ['!=', downcase_src, 0], ['==', ['and', q1, m80], 0]],
                                                    [
                                                        '$x9',
                                                        [up, ['and', ['xor', ['+', q1, c3f], ['+', q1, c25]], m80]],
                                                        ['if', ['!=', ['or', q1, [shr, up, 2]], q2], [progn, ['set!', ok, 0], [break]]]
                                                    ],
                                                    ['$x13', downcase_src, [progn, ['set!', ok, 0], [break]], [break]]
                                                ]
                                            ]
                                        ],
                                        ['set!', k, ['+', k, 8]]
                                    ],
                                    [
                                        '$x12',
                                        ok,
                                        [
                                            while,
                                            ['<', k, slen],
                                            [
                                                '$x9',
                                                [c1, ['$x5', ['i64->ptr', src_bytes], k], c2, ['$x5', ['i64->ptr', sb], k]],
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
            [['$x7', bkt, src_bytes, slen, h, downcase_src]],
            val,
            [
                '$x8',
                [
                    bkts,
                    [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0],
                    cur,
                    ['load-acq', i64, ['i64->ptr', ['+', bkts, [shl, bkt, 3]]], 0]
                ],
                [tailcall, "rt_w2p_sym_find_range", cur, 0, src_bytes, slen, h, downcase_src]
            ]
        ],
        [
            routine,
            "rt_w2p_copy_lower",
            [['$x7', dst, buf, slen]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [m80, -9187201950435737472, c3f, 4557430888798830399, c25, 2676586395008836901, j, 0],
                [
                    while,
                    ['<=', ['+', j, 8], slen],
                    [
                        '$x9',
                        [w, ['$x6', ['+', buf, j], 0]],
                        [
                            '$x13',
                            ['and', w, m80],
                            [
                                'let',
                                [[up, i64, ['and', ['xor', ['+', w, c3f], ['+', w, c25]], m80]]],
                                [store, i64, ['i64->ptr', ['+', dst, j]], 0, ['or', w, [shr, up, 2]]]
                            ],
                            [
                                '$x9',
                                [e8, ['+', j, 8], k, j],
                                [
                                    while,
                                    ['<', k, e8],
                                    [
                                        '$x9',
                                        [c, [zext, i64, [load, i8, ['i64->ptr', buf], k]]],
                                        ['if', ['u<', ['-', c, 65], 26], ['set!', c, ['+', c, 32]]],
                                        ['$x4', ['i64->ptr', dst], k, c],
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
                        '$x9',
                        [c, ['$x5', ['i64->ptr', buf], j]],
                        ['if', ['u<', ['-', c, 65], 26], ['set!', c, ['+', c, 32]]],
                        ['$x4', ['i64->ptr', dst], j, c],
                        ['set!', j, ['+', j, 1]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_perm_sym_str_ptr",
            [['$x7', buf, slen]],
            i64,
            [
                'let*',
                [
                    ['$x2', stot, ['and', ['+', ['+', 16, slen], 8], -8], sp, [call, "rt_perm_alloc", stot]],
                    [spp, ptr, ['i64->ptr', sp]]
                ],
                ['if', ['==', sp, 0], [ret, 0]],
                ['$x3', spp, 0, ['$x28', stot, 8, 16], 8, slen],
                ['call-void', "rt_w2p_copy_lower", ['+', sp, 16], buf, slen],
                ['$x4', ['i64->ptr', ['+', sp, 16]], slen, 0],
                [ret, sp]
            ]
        ],
        [
            routine,
            "rt_w2p_perm_sym_str",
            [[s, val], [slen, i64]],
            i64,
            [
                '$x9',
                [os3, ['-', ['val->i64', s], 2]],
                [tailcall, "rt_w2p_perm_sym_str_ptr", ['+', os3, 16], slen]
            ]
        ],
        [
            routine,
            "rt_w2p_perm_alloc_sym",
            [[tot, i64]],
            i64,
            [
                'if',
                ['u<=', tot, 64],
                [
                    '$x8',
                    [tc, ['tc-load', base], sb, [load, i64, ['i64->ptr', ['+', tc, 320]], 0]],
                    [
                        'if',
                        ['!=', sb, 2],
                        [
                            '$x8',
                            [
                                tp,
                                ['$x6', ['+', tc, 69936], 0],
                                te,
                                ['$x6', ['+', tc, 69944], 0],
                                ap,
                                ['and', ['+', tp, 63], -64]
                            ],
                            [
                                '$x11',
                                ['and', ['u>=', ap, tp], ['u<=', ['+', ap, 64], te]],
                                [store, i64, ['i64->ptr', ['+', tc, 69936]], 0, ['+', ap, 64]],
                                [ret, ap]
                            ]
                        ]
                    ]
                ]
            ],
            [tailcall, "rt_perm_alloc", tot]
        ]
    ].

%% Compact Wave 2 parallel lock, channel, and codec routines (part 3).
% local
xa_air_rt_w2p_lock_g_3() ->
    [
        [
            routine,
            "rt_intern_buf_miss",
            [['$x7', buf, n, bkt, h]],
            '->',
            [val],
            [
                '$x12',
                ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0],
                [
                    '$x8',
                    [
                        bkts,
                        [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0],
                        slot_a,
                        ['+', bkts, [shl, bkt, 3]],
                        head0,
                        ['load-acq', i64, ['i64->ptr', slot_a], 0]
                    ],
                    [
                        '$x12',
                        head0,
                        [
                            'let',
                            [[found, val, [call, "rt_w2p_sym_find_range", head0, 0, buf, n, h, 1]]],
                            ['if', ['!=', ['val->i64', found], 7], [ret, found]]
                        ]
                    ],
                    [
                        '$x8',
                        [stot, ['and', ['+', ['+', 16, n], 8], -8], np, [call, "rt_w2p_perm_alloc_sym", ['+', 32, stot]]],
                        ['if', ['==', np, 0], [ret, [nil]]],
                        [
                            '$x9',
                            [sp, ['+', np, 32]],
                            ['$x3', ['i64->ptr', sp], 0, ['$x28', stot, 8, 16], 8, n],
                            ['call-void', "rt_w2p_copy_lower", ['+', sp, 16], buf, n],
                            ['$x4', ['i64->ptr', ['+', sp, 16]], n, 0],
                            [store, i64, ['i64->ptr', np], 0, 8216],
                            [store, val, ['i64->ptr', np], 8, ['i64->val', ['or', sp, 2]]],
                            [store, i64, ['i64->ptr', np], 16, h],
                            [
                                '$x9',
                                [head, head0, checked, head0],
                                [
                                    while,
                                    ['==', 1, 1],
                                    [
                                        'if',
                                        ['!=', head, checked],
                                        [
                                            'let',
                                            [[f2, val, [call, "rt_w2p_sym_find_range", head, checked, buf, n, h, 1]]],
                                            ['$x14', ['!=', ['val->i64', f2], 7], f2],
                                            ['set!', checked, head]
                                        ]
                                    ],
                                    [store, i64, ['i64->ptr', np], 24, head],
                                    [
                                        'let-mv',
                                        [[old, i64], [ok, b1]],
                                        [cas, i64, ['i64->ptr', slot_a], 0, head, np],
                                        ['$x14', ok, ['i64->val', ['or', np, 3]]],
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
                    '$x8',
                    [stot, ['and', ['+', ['+', 16, n], 8], -8], np, [call, "rt_w2p_perm_alloc_sym", ['+', 32, stot]]],
                    ['if', ['==', np, 0], [ret, [nil]]],
                    [
                        'let*',
                        [
                            [sp, i64, ['+', np, 32]],
                            [spp, ptr, ['i64->ptr', sp]],
                            [npp, ptr, ['i64->ptr', np]],
                            [
                                '$x2',
                                bkts,
                                [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0],
                                slot_a,
                                ['+', bkts, [shl, bkt, 3]],
                                head,
                                [load, i64, ['i64->ptr', slot_a], 0]
                            ]
                        ],
                        ['$x3', spp, 0, ['$x28', stot, 8, 16], 8, n],
                        ['call-void', "rt_w2p_copy_lower", ['+', sp, 16], buf, n],
                        ['$x4', ['i64->ptr', ['+', sp, 16]], n, 0],
                        [store, i64, npp, 0, 8216],
                        [store, val, npp, 8, ['i64->val', ['or', sp, 2]]],
                        ['$x3', npp, 16, h, 24, head],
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
                                '$x9',
                                [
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
                        [
                            '$x2',
                            slot_a,
                            ['+', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0], [shl, bkt, 3]],
                            head,
                            [load, i64, ['i64->ptr', slot_a], 0]
                        ]
                    ],
                    [store, i64, pp, 0, 8216],
                    [store, val, pp, 8, nm],
                    ['$x3', pp, 16, h, 24, head],
                    ['call-void', "rt_rem_slot", ['+', p, 8], ['val->i64', nm]],
                    ['store-rel', i64, ['i64->ptr', slot_a], 0, p],
                    ['call-void', "rt_w2p_sym_young", bkt],
                    [ret, ['i64->val', ['or', p, 3]]]
                ]
            ]
        ]
    ].

%% Compact Wave 2 parallel lock, channel, and codec routines (part 4).
% local
xa_air_rt_w2p_lock_g_4() ->
    [[
        routine,
        "rt_w2p_enter_multicore",
        nil,
        '->',
        nil,
        ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0], [ret]],
        [
            '$x9',
            [slk, ['sym-addr', "rt_sym_lock"], sb_mc, [call, "rt_w2s_freeze_enter"]],
            ['call-void', "rt_spin_lock", slk],
            ['call-void', "rt_w2p_tc_lock_set", 2],
            [
                '$x11',
                ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0],
                ['call-void', "rt_w2p_tc_lock_clr", 2],
                ['call-void', "rt_spin_unlock", slk],
                [tailcall, "rt_w2s_freeze_leave", sb_mc, 0]
            ],
            [
                '$x11',
                ['and', ['==', ['tc-load', 'weak-sym-dirty'], 0], ['==', ['tc-load', 'weak-sym-head'], 0]],
                [
                    '$x9',
                    [bkts0, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0], poff, 0],
                    [
                        while,
                        ['<', poff, 131072],
                        ['let', [[p, ptr, ['i64->ptr', ['+', bkts0, poff]]]], [store, i64, p, 0, [load, i64, p, 0]]],
                        ['$x23', poff, 4096]
                    ]
                ],
                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0, 1],
                ['call-void', "rt_w2p_tc_lock_clr", 2],
                ['call-void', "rt_spin_unlock", slk],
                [tailcall, "rt_w2s_freeze_leave", sb_mc, [call, "rt_w2s_freeze_chain_gc"]]
            ],
            [
                '$x9',
                [
                    bkts,
                    [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0],
                    ns,
                    ['tc-load', 'nursery-start'],
                    ne,
                    ['tc-load', 'nursery-end'],
                    os,
                    ['tc-load', 'old-start'],
                    oe,
                    ['tc-load', 'old-end'],
                    need_gc,
                    0,
                    bkt,
                    0
                ],
                [
                    while,
                    ['<', bkt, 16384],
                    [
                        '$x8',
                        [pa, ['+', bkts, [shl, bkt, 3]], cur, ['$x6', pa, 0]],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                'let*',
                                [
                                    ['$x2', nxt, [load, i64, ['i64->ptr', cur], 24], h, [load, i64, ['i64->ptr', cur], 16]],
                                    [in_n, b1, ['and', ['!=', ns, 0], ['u>=', cur, ns], ['u<', cur, ne]]],
                                    [in_o, b1, ['and', ['!=', os, 0], ['u>=', cur, os], ['u<', cur, oe]]]
                                ],
                                [
                                    'if',
                                    ['or', in_n, in_o],
                                    [
                                        'let*',
                                        [
                                            [
                                                '$x2',
                                                nv,
                                                [load, i64, ['i64->ptr', cur], 8],
                                                fnv,
                                                [call, "rt_w1s_freeze_val", nv],
                                                np,
                                                [call, "rt_perm_alloc", 32]
                                            ],
                                            [npp, ptr, ['i64->ptr', np]]
                                        ],
                                        [
                                            '$x12',
                                            np,
                                            [
                                                progn,
                                                ['$x3', npp, 0, 8216, 8, fnv, 16, h, 24, nxt],
                                                [store, i64, ['i64->ptr', pa], 0, np],
                                                [store, i64, ['i64->ptr', cur], 0, ['or', np, 1]],
                                                ['$x10', pa, ['+', np, 24], need_gc, 1]
                                            ],
                                            ['set!', pa, ['+', cur, 24]]
                                        ]
                                    ],
                                    [
                                        '$x8',
                                        [nv, [load, i64, ['i64->ptr', cur], 8], fnv, [call, "rt_w1s_freeze_val", nv]],
                                        ['$x11', ['!=', fnv, nv], [store, i64, ['i64->ptr', cur], 8, fnv], ['set!', need_gc, 1]],
                                        ['set!', pa, ['+', cur, 24]]
                                    ]
                                ],
                                ['set!', cur, nxt]
                            ]
                        ]
                    ],
                    ['$x23', bkt, 1]
                ],
                [
                    '$x9',
                    [wcur, ['tc-load', 'weak-sym-head']],
                    [
                        while,
                        ['!=', wcur, 0],
                        [
                            'let*',
                            [
                                ['$x2', nxt, ['$x6', wcur, 24], h, ['$x6', wcur, 16], wbkt, ['and', h, 16383]],
                                [in_n, b1, ['and', ['!=', ns, 0], ['u>=', wcur, ns], ['u<', wcur, ne]]],
                                [in_o, b1, ['and', ['!=', os, 0], ['u>=', wcur, os], ['u<', wcur, oe]]]
                            ],
                            [
                                'if',
                                ['or', in_n, in_o],
                                [
                                    'let*',
                                    [
                                        ['$x2', nv, ['$x6', wcur, 8], fnv, [call, "rt_w1s_freeze_val", nv], np, [call, "rt_perm_alloc", 32]],
                                        [npp, ptr, ['i64->ptr', np]],
                                        [head, i64, [loadx, i64, ['i64->ptr', bkts], wbkt, 8, 0]]
                                    ],
                                    [
                                        '$x12',
                                        np,
                                        [
                                            progn,
                                            ['$x3', npp, 0, 8216, 8, fnv, 16, h, 24, head],
                                            [storex, i64, ['i64->ptr', bkts], wbkt, 8, 0, np],
                                            [store, i64, ['i64->ptr', wcur], 0, ['or', np, 1]],
                                            ['set!', need_gc, 1]
                                        ]
                                    ]
                                ],
                                [
                                    '$x8',
                                    [
                                        nv,
                                        ['$x6', wcur, 8],
                                        fnv,
                                        [call, "rt_w1s_freeze_val", nv],
                                        head,
                                        [loadx, i64, ['i64->ptr', bkts], wbkt, 8, 0]
                                    ],
                                    ['$x15', ['!=', fnv, nv], need_gc, 1],
                                    ['$x3', ['i64->ptr', wcur], 8, fnv, 24, head],
                                    [storex, i64, ['i64->ptr', bkts], wbkt, 8, 0, wcur]
                                ]
                            ],
                            ['set!', wcur, nxt]
                        ]
                    ],
                    ['tc-store', 'weak-sym-head', 0],
                    ['call-void', "rt_w2p_sym_young_clear"]
                ],
                [
                    '$x9',
                    [poff, 0],
                    [
                        while,
                        ['<', poff, 131072],
                        ['let', [[p, ptr, ['i64->ptr', ['+', bkts, poff]]]], [store, i64, p, 0, [load, i64, p, 0]]],
                        ['$x23', poff, 4096]
                    ]
                ],
                [
                    '$x9',
                    [tc_mc, ['tc-load', base]],
                    [store, i64, ['i64->ptr', ['+', tc_mc, 73712]], 0, -1],
                    [store, i64, ['i64->ptr', ['+', tc_mc, 73720]], 0, -1]
                ],
                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0, 1],
                ['call-void', "rt_w2p_tc_lock_clr", 2],
                ['call-void', "rt_spin_unlock", slk],
                [
                    '$x9',
                    [gc_mc, ['or', [call, "rt_w2s_freeze_chain_roots"], need_gc]],
                    ['$x12', gc_mc, [progn, ['tc-store', 'is-major', 1], ['call-void', "rt_gc_entry"]]],
                    [tailcall, "rt_w2s_freeze_leave", sb_mc, gc_mc]
                ]
            ]
        ]
    ]].

%% Compact Wave 2 parallel lock, channel, and codec routines (part 5).
% local
xa_air_rt_w2p_lock_g_5() ->
    [
        [
            routine,
            "rt_w2p_alloc_thread_tc",
            [['$x7', local_id, kind, nursery_sz, stack_guard, cap_base, cap_bump, cap_end]],
            i64,
            [
                '$x9',
                [tc, [sys, mmap, 0, 131072, 3, 34, -1, 0]],
                ['if', ['or', ['<=', tc, 0], ['u>', tc, -4096]], [ret, 0]],
                [
                    '$x9',
                    [ns, 0, ne, 0, os, cap_base, oe, cap_end, ob, cap_bump, rb, 0, rcap, 0],
                    [
                        '$x11',
                        ['>', nursery_sz, 0],
                        ['set!', ns, [sys, mmap, 0, nursery_sz, 3, 34, -1, 0]],
                        ['$x11', ['or', ['<=', ns, 0], ['u>', ns, -4096]], ['sys-void', munmap, tc, 131072], [ret, 0]],
                        ['set!', ne, ['+', ns, nursery_sz]],
                        [
                            '$x9',
                            [rbytes, ['if', ['==', kind, 2], 16384, 4096]],
                            ['$x10', rcap, [shr, rbytes, 3], rb, [sys, mmap, 0, rbytes, 3, 34, -1, 0]],
                            [
                                '$x11',
                                ['or', ['<=', rb, 0], ['u>', rb, -4096]],
                                ['sys-void', munmap, ns, nursery_sz],
                                ['sys-void', munmap, tc, 131072],
                                [ret, 0]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [
                            [tp, ptr, ['i64->ptr', tc]],
                            [nid, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]]
                        ],
                        [
                            '$x3',
                            tp,
                            0,
                            tc,
                            8,
                            ['or', [shl, nid, 32], ['and', local_id, 4294967295]],
                            16,
                            ns,
                            24,
                            ne,
                            32,
                            nursery_sz,
                            40,
                            os,
                            48,
                            oe,
                            56,
                            ob,
                            64,
                            0,
                            72,
                            0
                        ],
                        [
                            '$x9',
                            [fb_nsz, nursery_sz],
                            [
                                'if',
                                ['<=', fb_nsz, 0],
                                ['$x9', [s, [call, "rt_w2p_semi_sz"]], ['set!', fb_nsz, ['if', ['u>', s, 2097152], 2097152, s]]]
                            ],
                            [store, i64, tp, 80, fb_nsz]
                        ],
                        ['$x3', tp, 120, rb, 136, rcap],
                        [store, val, tp, 232, [nil]],
                        [store, val, tp, 240, [nil]],
                        [store, val, tp, 248, [nil]],
                        [store, val, tp, 256, [nil]],
                        ['$x3', tp, 272, kind, 504, stack_guard],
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
            [['$x7', sbase, ssz, tc, tid]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [node, [call, "rt_perm_alloc_try", 40]],
                [
                    '$x12',
                    node,
                    [
                        'let',
                        [
                            [np, ptr, ['i64->ptr', node]],
                            [lk, i64, ['sym-addr', "rt_dead_thr_lock"]],
                            [hd_addr, ptr, ['i64->ptr', ['sym-addr', "rt_dead_thr_head"]]]
                        ],
                        ['$x3', np, 0, sbase, 8, ssz, 16, tc, 24, tid],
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
            i64,
            ['$x13', tid, [ret, 0]],
            [impl, [static, [progn]], [linux, [ret, [call, "rt_pal_thread_tryjoin", tid]]]],
            [
                'let',
                [[pbuf, ptr, [alloca, 64]], [pfx, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_w2p_proc_task"]]]]],
                [memcpy, pbuf, pfx, 16],
                [
                    'let',
                    [[tmp, ptr, [alloca, 32]], ['$x2', u, tid, len_d, 0]],
                    [
                        while,
                        ['>', u, 0],
                        ['$x4', tmp, len_d, ['+', [urem, u, 10], 48]],
                        ['set!', u, [udiv, u, 10]],
                        ['$x23', len_d, 1]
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
                    ['$x4', pbuf, ['+', 16, len_d], 0],
                    [
                        '$x9',
                        [fd, [sys, openat, -100, ['ptr->i64', pbuf], 0, 0]],
                        ['if', ['>=', fd, 0], [progn, ['sys-void', close, fd], [ret, 0]]],
                        [
                            'if',
                            ['==', fd, -2],
                            [
                                '$x9',
                                [dfd, [sys, openat, -100, ['val->i64', [data, "rt_d_w2p_proc_task"]], 0, 0]],
                                ['$x11', ['>=', dfd, 0], ['sys-void', close, dfd], [ret, 1]]
                            ]
                        ],
                        [ret, 0]
                    ]
                ]
            ]
        ]
    ].

%% Compact Wave 2 parallel lock, channel, and codec routines (part 6).
% local
xa_air_rt_w2p_lock_g_6() ->
    [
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
                ['$x13', ['load-acq', i64, hd_addr, 0], [ret]],
                ['call-void', "rt_spin_lock", lk],
                [
                    '$x9',
                    [list, [load, i64, hd_addr, 0]],
                    [store, i64, hd_addr, 0, 0],
                    ['call-void', "rt_spin_unlock", lk],
                    [
                        '$x9',
                        [keep, 0, cur, list],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                '$x9',
                                [nxt, [load, i64, ['i64->ptr', cur], 32], tid, [load, i64, ['i64->ptr', cur], 24]],
                                [
                                    impl,
                                    [
                                        apple,
                                        [
                                            'if',
                                            ['!=', ['load-acq', i64, ['i64->ptr', ['+', [load, i64, ['i64->ptr', cur], 16], 192]], 0], 0],
                                            [
                                                '$x9',
                                                [
                                                    sb,
                                                    [load, i64, ['i64->ptr', cur], 0],
                                                    ssz,
                                                    [load, i64, ['i64->ptr', cur], 8],
                                                    tc,
                                                    [load, i64, ['i64->ptr', cur], 16]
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
                                                '$x9',
                                                [
                                                    sb,
                                                    [load, i64, ['i64->ptr', cur], 0],
                                                    ssz,
                                                    [load, i64, ['i64->ptr', cur], 8],
                                                    tc,
                                                    [load, i64, ['i64->ptr', cur], 16]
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
                                                '$x9',
                                                [
                                                    sb,
                                                    [load, i64, ['i64->ptr', cur], 0],
                                                    ssz,
                                                    [load, i64, ['i64->ptr', cur], 8],
                                                    tc,
                                                    [load, i64, ['i64->ptr', cur], 16]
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
                            '$x12',
                            keep,
                            [
                                progn,
                                ['call-void', "rt_spin_lock", lk],
                                [
                                    '$x9',
                                    [tail, keep],
                                    [while, ['!=', ['$x6', tail, 32], 0], ['set!', tail, ['$x6', tail, 32]]],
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
            i64,
            ['if', ['u>', cap_hint, 67108864], [progn, ['call-void', "rt_prim_oob"], [ret, 0]]],
            [
                '$x9',
                [
                    need,
                    ['and', ['$x40', cap_hint, 24, 4095], -4096],
                    nsz,
                    ['if', ['==', ['arch-id'], 1], 16384, 4096],
                    nsh,
                    ['if', ['==', ['arch-id'], 1], 14, 12],
                    ncap,
                    ['if', ['==', ['arch-id'], 1], 64, 256]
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
                        ['$x12', [xchg, i64, lkp, 0, 1], ['call-void', "rt_spin_lock", lk]],
                        [
                            '$x9',
                            [n, [load, i64, hd_a, 0]],
                            [
                                '$x12',
                                n,
                                [
                                    progn,
                                    [store, i64, hd_a, 0, [load, i64, ['i64->ptr', n], 0]],
                                    [store, i64, cnt_a, 0, ['-', [load, i64, cnt_a, 0], 1]],
                                    ['store-rel', i64, lkp, 0, 0],
                                    ['$x3', ['i64->ptr', n], 0, 0, 8, nsz, 16, 0],
                                    [ret, n]
                                ]
                            ]
                        ],
                        ['store-rel', i64, lkp, 0, 0],
                        [
                            '$x9',
                            [bm, [sys, mmap, 0, 65536, 3, 34, -1, 0], nper, [shr, 65536, nsh]],
                            [
                                '$x11',
                                ['and', ['>', bm, 0], ['u<=', bm, -4096]],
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
                                ['$x12', [xchg, i64, lkp, 0, 1], ['call-void', "rt_spin_lock", lk]],
                                [
                                    '$x9',
                                    [cnt, [load, i64, cnt_a, 0]],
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
                                ['$x3', ['i64->ptr', bm], 0, 0, 8, nsz, 16, 0],
                                [ret, bm]
                            ]
                        ],
                        ['set!', need, nsz]
                    ]
                ],
                [
                    '$x9',
                    [m, [sys, mmap, 0, need, 3, 34, -1, 0]],
                    ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0]],
                    ['$x3', ['i64->ptr', m], 0, 0, 8, need, 16, 0],
                    [ret, m]
                ]
            ]
        ]
    ].

%% Compact Wave 2 parallel lock, channel, and codec routines (part 7).
% local
xa_air_rt_w2p_lock_g_7() ->
    [
        [
            routine,
            "rt_w2p_msg_free_sbins",
            [['$x7', cur_in, 'end', depth]],
            i64,
            ['if', ['or', ['>=', depth, 260], ['u>=', cur_in, 'end']], [ret, 0]],
            [
                '$x9',
                [op, ['$x5', ['i64->ptr', cur_in], 0], cur, ['+', cur_in, 1]],
                ['if', ['==', op, 0], [ret, cur]],
                [
                    '$x14',
                    ['or', ['==', op, 1], ['==', op, 8], ['==', op, 11]],
                    ['if', ['u>', ['+', cur, 8], 'end'], 0, ['+', cur, 8]]
                ],
                [
                    '$x11',
                    ['==', op, 10],
                    ['if', ['u>', ['+', cur, 8], 'end'], [ret, 0]],
                    [
                        '$x8',
                        [sv, [load, i64, ['i64->ptr', cur], 0], m, ['-', ['-', sv, 2], 16]],
                        [
                            'if',
                            ['==', [xadd, i64, ['i64->ptr', m], 8, -1], 1],
                            ['sys-void', munmap, m, [load, i64, ['i64->ptr', m], 0]]
                        ]
                    ],
                    [ret, ['+', cur, 8]]
                ],
                [
                    '$x11',
                    ['or', ['==', op, 3], ['==', op, 4], ['==', op, 15]],
                    ['if', ['u>', ['+', cur, 4], 'end'], [ret, 0]],
                    [
                        '$x9',
                        [n, ['$x29', ['i64->ptr', cur], 0], p0, ['+', cur, 4]],
                        [ret, ['if', ['u>', n, ['-', 'end', p0]], 0, ['+', p0, n]]]
                    ]
                ],
                [
                    '$x11',
                    ['==', op, 2],
                    ['if', ['u>', ['+', cur, 12], 'end'], [ret, 0]],
                    [
                        '$x8',
                        [nl, ['$x29', ['i64->ptr', cur], 8], p0, ['+', cur, 12], lb, [shl, nl, 2]],
                        [ret, ['if', ['u>', lb, ['-', 'end', p0]], 0, ['+', p0, lb]]]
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
                                ['==', ['$x5', ['i64->ptr', c], 0], 5],
                                ['set!', c, ['+', c, 1]],
                                [ret, [call, "rt_w2p_msg_free_sbins", c, 'end', ['+', depth, 1]]]
                            ]
                        ],
                        [ret, 0]
                    ]
                ],
                [
                    '$x11',
                    ['or', ['==', op, 6], ['==', op, 7]],
                    ['if', ['u>', ['+', cur, 4], 'end'], [ret, 0]],
                    [
                        '$x9',
                        [cnt, ['$x29', ['i64->ptr', cur], 0], c, ['+', cur, 4], i, 0],
                        ['$x15', ['==', op, 7], cnt, [shl, cnt, 1]],
                        [
                            while,
                            ['<', i, cnt],
                            ['set!', c, [call, "rt_w2p_msg_free_sbins", c, 'end', ['+', depth, 1]]],
                            ['if', ['==', c, 0], [ret, 0]],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [ret, c]
                    ]
                ],
                [
                    '$x11',
                    ['or', ['==', op, 12], ['==', op, 21], ['==', op, 16], ['==', op, 17], ['==', op, 18]],
                    ['if', ['u>', ['+', cur, 4], 'end'], [ret, 0]],
                    [
                        '$x8',
                        [
                            cnt,
                            ['$x29', ['i64->ptr', cur], 0],
                            p0,
                            ['+', cur, 4],
                            eb,
                            [
                                'if',
                                ['or', ['==', op, 12], ['==', op, 21]],
                                8,
                                ['if', ['or', ['==', op, 16], ['==', op, 17]], 4, 1]
                            ],
                            db,
                            ['*', cnt, eb]
                        ],
                        [ret, ['if', ['u>', db, ['-', 'end', p0]], 0, ['+', p0, db]]]
                    ]
                ],
                [
                    '$x11',
                    ['or', ['==', op, 13], ['==', op, 14]],
                    ['if', ['u>', ['+', cur, 4], 'end'], [ret, 0]],
                    [
                        '$x8',
                        [
                            nf,
                            ['$x29', ['i64->ptr', cur], 0],
                            c,
                            [call, "rt_w2p_msg_free_sbins", ['+', cur, 4], 'end', ['+', depth, 1]],
                            db,
                            [shl, nf, 3]
                        ],
                        [ret, ['if', ['or', ['==', c, 0], ['u>', db, ['-', 'end', c]]], 0, ['+', c, db]]]
                    ]
                ],
                [
                    '$x11',
                    ['==', op, 19],
                    ['if', ['u>', ['+', cur, 8], 'end'], [ret, 0]],
                    [
                        '$x9',
                        [pend, [load, i64, ['i64->ptr', cur], 0]],
                        [
                            'if',
                            ['and', ['!=', pend, 0], ['!=', pend, 1], ['!=', pend, 2]],
                            ['call-void', "rt_w2p_fut_release_blk", pend]
                        ]
                    ],
                    [ret, [call, "rt_w2p_msg_free_sbins", ['+', cur, 8], 'end', ['+', depth, 1]]]
                ],
                [
                    '$x11',
                    ['==', op, 20],
                    ['if', ['u>', ['+', cur, 20], 'end'], [ret, 0]],
                    [
                        '$x9',
                        [cnt, ['+', ['$x29', ['i64->ptr', cur], 16], 1], c, ['+', cur, 20], i, 0],
                        [
                            while,
                            ['<', i, cnt],
                            ['set!', c, [call, "rt_w2p_msg_free_sbins", c, 'end', ['+', depth, 1]]],
                            ['if', ['==', c, 0], [ret, 0]],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [ret, c]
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
                [[mp, ptr, ['i64->ptr', msg]], ['$x2', fl, [load, i64, mp, 16], ab, [load, i64, mp, 8]]],
                [
                    '$x12',
                    ['and', fl, 3746994889972252672],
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
                            '$x12',
                            ['and', [shr, fl, 61], 1],
                            [
                                '$x9',
                                [tok, ['and', [shr, fl, 32], 2097151], gen, 0, idx, 0],
                                [xadd, i64, ['i64->ptr', ['sym-addr', "rt_remote_pend"]], 0, ['-', 0, ab]],
                                ['$x10', gen, [shr, tok, 8], idx, ['and', tok, 255]],
                                [
                                    'let',
                                    [[slot_p, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_conn_pend"], [shl, idx, 3]]]]],
                                    [
                                        while,
                                        ['==', 1, 1],
                                        [
                                            '$x8',
                                            [
                                                cur,
                                                ['load-acq', i64, slot_p, 0],
                                                cgen,
                                                ['and', [shr, cur, 48], 8191],
                                                cnt,
                                                ['and', cur, 1099511627775]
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
                ['$x16', ['==', ab, 1], "rt_w2p_poa_unref", [load, i64, mp, 0]],
                [
                    'if',
                    ['==', ab, 256],
                    [
                        '$x9',
                        [sc, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0]],
                        [
                            '$x12',
                            sc,
                            [
                                'let*',
                                [
                                    [slk, i64, ['+', sc, 2128]],
                                    [slkp, ptr, ['i64->ptr', slk]],
                                    [shd_a, ptr, ['i64->ptr', ['+', sc, 2136]]]
                                ],
                                ['$x12', [xchg, i64, slkp, 0, 1], ['call-void', "rt_spin_lock", slk]],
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
                        ['$x12', [xchg, i64, lkp, 0, 1], ['call-void', "rt_spin_lock", lk]],
                        [
                            '$x9',
                            [cnt, [load, i64, cnt_a, 0]],
                            [
                                '$x11',
                                ['<', cnt, ['if', ['==', ['arch-id'], 1], 64, 256]],
                                [store, i64, mp, 0, [load, i64, hd_a, 0]],
                                [store, i64, hd_a, 0, msg],
                                [store, i64, cnt_a, 0, ['+', cnt, 1]],
                                ['store-rel', i64, lkp, 0, 0],
                                [ret]
                            ]
                        ],
                        ['store-rel', i64, lkp, 0, 0]
                    ]
                ],
                [tailcall, "rt_w2p_xf_blk_release", msg, ab]
            ]
        ]
    ].

%% Compact Wave 2 parallel lock, channel, and codec routines (part 8).
% local
xa_air_rt_w2p_lock_g_8() ->
    [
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
                    '$x9',
                    [cur, [load, i64, ['i64->ptr', tab], 16]],
                    ['if', ['==', cur, 0], [ret]],
                    [store, i64, ['i64->ptr', tab], 16, 0],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            '$x8',
                            [nxt, [load, i64, ['i64->ptr', cur], 0], enc, ['load-acq', i64, ['i64->ptr', ['+', cur, 40]], 0]],
                            [
                                'if',
                                ['and', ['!=', ['and', enc, 7], 0], ['!=', enc, 7]],
                                ['call-void', "rt_w2p_msg_free", ['and', enc, -8]]
                            ],
                            ['$x3', ['i64->ptr', cur], 8, ['if', ['==', ['arch-id'], 1], 16384, 4096], 16, 0],
                            ['call-void', "rt_w2p_msg_free", cur],
                            ['set!', cur, nxt]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_sbin_drop",
            [[m, i64]],
            '->',
            nil,
            [attrs, noguard],
            [tailcall, "rt_w1s_slab_drop_tc", ['tc-load', base], m]
        ],
        [
            routine,
            "rt_w2p_sbin_grow",
            [['$x7', tc, tab]],
            i64,
            [
                '$x8',
                [
                    cap,
                    ['if', ['==', tab, 0], 0, [load, i64, ['i64->ptr', tab], 0]],
                    len,
                    ['if', ['==', tab, 0], 0, [load, i64, ['i64->ptr', tab], 8]],
                    ncap,
                    ['if', ['==', cap, 0], 128, [shl, cap, 1]],
                    sz,
                    [call, "rt_w1s_sbin_bytes", ncap],
                    ntab,
                    [sys, mmap, 0, sz, 3, 34, -1, 0]
                ],
                ['if', ['or', ['<=', ntab, 0], ['u>', ntab, -4096]], [ret, 0]],
                ['$x3', ['i64->ptr', ntab], 0, ncap, 8, len],
                [
                    '$x11',
                    ['!=', tab, 0],
                    [memcpy, ['i64->ptr', ['+', ntab, 16]], ['i64->ptr', ['+', tab, 16]], [shl, len, 3]],
                    ['call-void', "rt_w1s_sbin_reindex", ntab, len],
                    ['sys-void', munmap, tab, [call, "rt_w1s_sbin_bytes", cap]]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 69648]], 0, ntab],
                [ret, ntab]
            ]
        ],
        [
            routine,
            "rt_w2p_sbin_register_tc",
            [['$x7', tc, m]],
            i64,
            [
                '$x8',
                [tab, [load, i64, ['i64->ptr', ['+', tc, 69648]], 0], slot, 0, len, 0],
                [
                    '$x11',
                    ['!=', tab, 0],
                    ['set!', slot, [call, "rt_w1s_sbin_slot", tab, m]],
                    ['if', ['!=', [load, i64, ['i64->ptr', slot], 0], 0], [ret, 1]],
                    ['set!', len, [load, i64, ['i64->ptr', tab], 8]]
                ],
                [
                    '$x11',
                    ['or', ['==', tab, 0], ['>=', len, [load, i64, ['i64->ptr', tab], 0]]],
                    ['set!', tab, [call, "rt_w2p_sbin_grow", tc, tab]],
                    ['if', ['==', tab, 0], [ret, 0]],
                    ['set!', slot, [call, "rt_w1s_sbin_slot", tab, m]]
                ],
                [storex, i64, ['i64->ptr', ['+', tab, 16]], len, 8, 0, m],
                [store, i64, ['i64->ptr', slot], 0, ['+', len, 1]],
                [store, i64, ['i64->ptr', tab], 8, ['+', len, 1]],
                [xadd, i64, ['i64->ptr', m], 8, 1],
                [
                    'let*',
                    [
                        [p, ptr, ['i64->ptr', ['+', tc, 69968]]],
                        [
                            '$x2',
                            mbytes,
                            [load, i64, ['i64->ptr', m], 0],
                            x,
                            ['+', [load, i64, p, 24], mbytes],
                            y,
                            ['+', ['$x6', ['+', tc, 168], 0], x]
                        ]
                    ],
                    [
                        store,
                        i64,
                        ['i64->ptr', ['+', tc, 69704]],
                        0,
                        ['+', [load, i64, ['i64->ptr', ['+', tc, 69704]], 0], mbytes]
                    ],
                    [store, i64, p, 24, x],
                    ['if', ['u>', x, [load, i64, p, 8]], [store, i64, p, 8, x]],
                    ['if', ['u>', y, [load, i64, p, 0]], [store, i64, p, 0, y]],
                    [
                        store,
                        i64,
                        ['i64->ptr', ['+', tc, 69712]],
                        0,
                        ['+', [load, i64, ['i64->ptr', ['+', tc, 69712]], 0], 1]
                    ]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_w2p_sbin_register",
            [[m, i64]],
            i64,
            [tailcall, "rt_w2p_sbin_register_tc", ['tc-load', base], m]
        ],
        [
            routine,
            "rt_w2p_sbin_release_all_tc",
            [['$x7', tc, unmap_tab]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [store, i64, ['i64->ptr', ['+', tc, 69704]], 0, 0],
            [store, i64, ['i64->ptr', ['+', tc, 69712]], 0, 0],
            [store, i64, ['i64->ptr', ['+', tc, 69992]], 0, 0],
            [
                'let',
                [[tab, i64, [load, i64, ['i64->ptr', ['+', tc, 69648]], 0]]],
                ['if', ['==', tab, 0], [ret]],
                [
                    'let',
                    [
                        [
                            '$x2',
                            len,
                            [load, i64, ['i64->ptr', tab], 8],
                            cap,
                            [load, i64, ['i64->ptr', tab], 0],
                            ep,
                            ['+', tab, 16]
                        ],
                        [
                            direct,
                            b1,
                            ['or', ['!=', unmap_tab, 0], ['!=', [load, i64, ['i64->ptr', ['+', tc, 122888]], 0], 0]]
                        ],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<', i, len],
                        [
                            'let',
                            [[m, i64, ['and', [loadx, i64, ['i64->ptr', ep], i, 8, 0], -2]]],
                            ['if', direct, ['call-void', "rt_w1s_los_drop", m], ['call-void', "rt_w1s_slab_drop_tc", tc, m]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [store, i64, ['i64->ptr', tab], 8, 0],
                    [
                        'if',
                        ['!=', unmap_tab, 0],
                        [
                            'let',
                            [[bytes, i64, [call, "rt_w1s_sbin_bytes", cap]]],
                            [store, i64, ['i64->ptr', ['+', tc, 69648]], 0, 0],
                            [
                                impl,
                                [apple, ['call-void', "rt_pal_munmap_raw", tab, bytes]],
                                [portable, ['sys-void', munmap, tab, bytes]]
                            ]
                        ],
                        ['if', ['!=', len, 0], ['call-void', "rt_w1s_sbin_reindex", tab, 0]]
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
            [['$x7', est, err_kind]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [ep, ptr, ['i64->ptr', est]],
                    ['$x2', m, [load, i64, ep, 0], used, [load, i64, ep, 8], no_throw, [load, i64, ep, 32]]
                ],
                [store, i64, ep, 40, err_kind],
                [
                    '$x12',
                    m,
                    [
                        '$x9',
                        [old_fl, [load, i64, ['i64->ptr', m], 16]],
                        [store, i64, ['i64->ptr', m], 16, ['or', ['and', old_fl, [shl, 1, 60]], used]],
                        [store, i64, ep, 0, 0],
                        ['call-void', "rt_w2p_msg_free", m]
                    ]
                ],
                ['$x12', no_throw, [ret]],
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
        ]
    ].

%% Compact Wave 2 parallel lock, channel, and codec routines (part 9).
% local
xa_air_rt_w2p_lock_g_9() ->
    [
        [
            routine,
            "rt_w2p_enc_reserve",
            [['$x7', est, need]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[ep, ptr, ['i64->ptr', est]], [old_msg, i64, [load, i64, ep, 0]]],
                ['$x13', old_msg, [ret]],
                [
                    '$x8',
                    [used, [load, i64, ep, 8], cap, [load, i64, ep, 16], 'rem', ['-', cap, used]],
                    ['if', ['u>=', 'rem', need], [ret]],
                    [
                        '$x8',
                        [
                            is_rem,
                            [load, i64, ep, 24],
                            lim,
                            ['if', ['==', is_rem, 1], 16781312, 67108864],
                            old_ab,
                            ['$x6', old_msg, 8],
                            req,
                            ['+', ['+', 24, used], need],
                            new_ab,
                            [shl, old_ab, 1]
                        ],
                        [while, ['u<', new_ab, req], ['set!', new_ab, [shl, new_ab, 1]]],
                        ['set!', new_ab, ['and', ['+', new_ab, 4095], -4096]],
                        ['$x11', ['u>', new_ab, lim], ['call-void', "rt_w2p_enc_abort", est, 0], [ret]],
                        [
                            '$x9',
                            [nm, [call, "rt_w2p_msg_alloc", ['-', new_ab, 24]]],
                            ['$x11', ['==', nm, 0], ['call-void', "rt_w2p_enc_abort", est, 2], [ret]],
                            [memcpy, ['i64->ptr', nm], ['i64->ptr', old_msg], ['+', 24, used]],
                            [store, i64, ['i64->ptr', nm], 8, new_ab],
                            [store, i64, ['i64->ptr', old_msg], 16, 0],
                            ['call-void', "rt_w2p_msg_free", old_msg],
                            ['let', [[ep2, ptr, ['i64->ptr', est]]], ['$x3', ep2, 0, nm, 16, ['-', new_ab, 24]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_enc_u8",
            [['$x7', est, b]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [m, ['$x6', est, 0], u, ['$x6', est, 8]],
                [
                    '$x11',
                    ['or', ['==', m, 0], ['u>=', u, ['$x6', est, 16]]],
                    ['call-void', "rt_w2p_enc_reserve", est, 1],
                    ['set!', m, ['$x6', est, 0]],
                    ['if', ['==', m, 0], [ret]]
                ],
                ['$x4', ['i64->ptr', ['+', m, 24]], u, b],
                [store, i64, ['i64->ptr', est], 8, ['+', u, 1]]
            ]
        ],
        [
            routine,
            "rt_w2p_enc_u32",
            [['$x7', est, v]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [m, ['$x6', est, 0], u, ['$x6', est, 8]],
                [
                    '$x11',
                    ['or', ['==', m, 0], ['u>', ['+', u, 4], ['$x6', est, 16]]],
                    ['call-void', "rt_w2p_enc_reserve", est, 4],
                    ['set!', m, ['$x6', est, 0]],
                    ['if', ['==', m, 0], [ret]]
                ],
                [store, i32, ['i64->ptr', ['+', m, 24]], u, [trunc, i32, v]],
                [store, i64, ['i64->ptr', est], 8, ['+', u, 4]]
            ]
        ],
        [
            routine,
            "rt_w2p_enc_u64",
            [['$x7', est, v]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [m, ['$x6', est, 0], u, ['$x6', est, 8]],
                [
                    '$x11',
                    ['or', ['==', m, 0], ['u>', ['+', u, 8], ['$x6', est, 16]]],
                    ['call-void', "rt_w2p_enc_reserve", est, 8],
                    ['set!', m, ['$x6', est, 0]],
                    ['if', ['==', m, 0], [ret]]
                ],
                [store, i64, ['i64->ptr', ['+', m, 24]], u, v],
                [store, i64, ['i64->ptr', est], 8, ['+', u, 8]]
            ]
        ],
        [
            routine,
            "rt_w2p_enc_bytes",
            [['$x7', est, src, n]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['<=', n, 0], [ret]],
            [
                'let*',
                [[ep, ptr, ['i64->ptr', est]], ['$x2', m, [load, i64, ep, 0], u, [load, i64, ep, 8]]],
                [
                    '$x11',
                    ['or', ['==', m, 0], ['u>', ['+', u, n], [load, i64, ep, 16]]],
                    ['call-void', "rt_w2p_enc_reserve", est, n],
                    ['set!', m, ['$x6', est, 0]],
                    ['if', ['==', m, 0], [ret]]
                ],
                [
                    '$x9',
                    [dst, ['+', ['+', m, 24], u]],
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
        ]
    ].

%% Compact Wave 2 parallel lock, channel, and codec routines (part 10).
% local
xa_air_rt_w2p_lock_g_10() ->
    [
        [
            routine,
            "rt_w2p_enc_str",
            [[est, i64], [s, val]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x8',
                [
                    w,
                    ['val->i64', s],
                    obj,
                    ['-', w, 2],
                    hdr,
                    [load, i64, ['i64->ptr', obj], 0],
                    slen,
                    [load, i64, ['i64->ptr', obj], 8],
                    is_rem,
                    ['$x6', est, 24]
                ],
                [
                    '$x11',
                    ['and', ['==', is_rem, 0], ['u>=', slen, 4096]],
                    [
                        '$x11',
                        ['==', ['and', hdr, 248], 144],
                        ['call-void', "rt_w2p_enc_reserve", est, 9],
                        ['$x13', ['$x6', est, 0], [ret]],
                        [xadd, i64, ['i64->ptr', ['-', obj, 16]], 8, 1],
                        ['call-void', "rt_w2p_enc_u8", est, 10],
                        ['call-void', "rt_w2p_enc_u64", est, w],
                        [
                            '$x9',
                            [m_cur, ['$x6', est, 0]],
                            ['$x12', m_cur, [store, i64, ['i64->ptr', m_cur], 16, ['$x20', ['$x6', m_cur, 16], 1, 60]]]
                        ],
                        [ret]
                    ],
                    [
                        'let',
                        [[sb, i64, ['tc-load', sandbox]]],
                        [
                            '$x11',
                            ['and', ['u>=', ['-', sb, 1], 2], ['==', [call, "rt_w1s_max_heap_cap"], 0]],
                            ['$x11', ['u>', slen, 67108864], ['call-void', "rt_w2p_enc_abort", est, 1], [ret]],
                            ['call-void', "rt_w2p_enc_reserve", est, 9],
                            ['$x13', ['$x6', est, 0], [ret]],
                            [
                                '$x8',
                                [mbytes, ['and', ['+', slen, 4128], -4096], m, [sys, mmap, 0, mbytes, 3, 34, -1, 0]],
                                ['$x11', ['or', ['<=', m, 0], ['u>', m, -4096]], ['call-void', "rt_w2p_enc_abort", est, 2], [ret]],
                                [
                                    'let*',
                                    [
                                        [mp, ptr, ['i64->ptr', m]],
                                        [
                                            '$x2',
                                            atotb,
                                            ['and', ['+', slen, 24], -8],
                                            shdr,
                                            ['$x28', atotb, 8, 144],
                                            obj2,
                                            ['-', ['val->i64', s], 2]
                                        ]
                                    ],
                                    ['$x3', mp, 0, mbytes, 8, 1, 16, shdr, 24, slen],
                                    [memcpy, ['i64->ptr', ['+', m, 32]], ['i64->ptr', ['+', obj2, 16]], slen],
                                    ['$x4', ['i64->ptr', ['+', m, 32]], slen, 0],
                                    ['call-void', "rt_w2p_enc_u8", est, 10],
                                    ['call-void', "rt_w2p_enc_u64", est, ['or', ['+', m, 16], 2]],
                                    [
                                        '$x9',
                                        [m_cur, ['$x6', est, 0]],
                                        ['$x12', m_cur, [store, i64, ['i64->ptr', m_cur], 16, ['$x20', ['$x6', m_cur, 16], 1, 60]]]
                                    ],
                                    [ret]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [ep, ptr, ['i64->ptr', est]],
                        ['$x2', m, [load, i64, ep, 0], u, [load, i64, ep, 8], need, ['+', 5, slen]]
                    ],
                    [
                        '$x11',
                        ['or', ['==', m, 0], ['u>', ['+', u, need], [load, i64, ep, 16]]],
                        ['call-void', "rt_w2p_enc_reserve", est, need],
                        ['set!', m, ['$x6', est, 0]],
                        ['if', ['==', m, 0], [ret]]
                    ],
                    [
                        '$x8',
                        [bp, ['+', ['+', m, 24], u], src, ['+', ['-', ['val->i64', s], 2], 16]],
                        ['$x4', ['i64->ptr', bp], 0, 3],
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
        ]
    ].

%% Compact Wave 2 parallel lock, channel, and codec routines (part 11).
% local
xa_air_rt_w2p_lock_g_11() ->
    [[routine, "rt_w2p_enc_hnode", [[est, i64], [hn, val], [depth, i64]], '->', nil, [attrs, noguard], ['$x9', [w, ['val->i64', hn]], ['if', ['==', w, 7], [ret]], [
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
                ['$x13', ['$x6', est, 0], [ret]],
                ['call-void', "rt_w2p_enc_val", est, pv, depth],
                [ret]
            ]
        ],
        ['if', ['!=', tg, 5], [ret]],
        [
            '$x8',
            [totb, [shr, [load, i64, ['i64->ptr', ['-', w, 5]], 0], 8], off, 16],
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
                                ['$x2', pkw, ['val->i64', pk], kdone, 0]
                            ],
                            [
                                'if',
                                sb_fast,
                                [
                                    'let*',
                                    [
                                        [ep, ptr, ['i64->ptr', est]],
                                        ['$x2', m, [load, i64, ep, 0], u, [load, i64, ep, 8], cap, [load, i64, ep, 16]]
                                    ],
                                    ['if', ['==', m, 0], [ret]],
                                    [
                                        'if',
                                        ['==', ['and', pkw, 7], 3],
                                        [
                                            'let*',
                                            [
                                                [ns, val, [load, val, ['i64->ptr', ['-', pkw, 3]], 8]],
                                                ['$x2', no, ['-', ['val->i64', ns], 2], nl, [load, i64, ['i64->ptr', no], 8]]
                                            ],
                                            [
                                                'if',
                                                ['and', ['u<=', nl, 56], ['u<=', ['$x40', u, 13, nl], cap]],
                                                [
                                                    '$x9',
                                                    [bp, ['+', ['+', m, 24], u]],
                                                    ['$x4', ['i64->ptr', bp], 0, 4],
                                                    [store, i32, ['i64->ptr', bp], 1, [trunc, i32, nl]],
                                                    [
                                                        'let',
                                                        [[dp, ptr, ['i64->ptr', ['+', bp, 5]]], [sp, ptr, ['i64->ptr', ['+', no, 16]]], [k, i64, 0]],
                                                        [while, ['<', k, nl], [store, i64, dp, k, [load, i64, sp, k]], ['set!', k, ['+', k, 8]]]
                                                    ],
                                                    [store, i64, ep, 8, ['$x40', u, 5, nl]],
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
                                                ['$x4', bp, 0, 1],
                                                [store, i64, bp, 1, [sar, pkw, 3]],
                                                [store, i64, ep, 8, ['+', u, 9]],
                                                ['set!', kdone, 1]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['$x13', kdone, ['call-void', "rt_w2p_enc_val", est, pk, depth]],
                            [
                                'let*',
                                [[ep, ptr, ['i64->ptr', est]], ['$x2', m, [load, i64, ep, 0], vdone, 0]],
                                ['if', ['==', m, 0], [ret]],
                                [
                                    'if',
                                    sb_fast,
                                    [
                                        '$x9',
                                        [pvw, ['val->i64', pv], u, [load, i64, ep, 8], cap, [load, i64, ep, 16]],
                                        [
                                            'if',
                                            ['and', ['==', ['and', pvw, 7], 0], ['u<=', ['+', u, 9], cap]],
                                            [
                                                'let',
                                                [[bp, ptr, ['i64->ptr', ['+', ['+', m, 24], u]]]],
                                                ['$x4', bp, 0, 1],
                                                [store, i64, bp, 1, [sar, pvw, 3]],
                                                [store, i64, ep, 8, ['+', u, 9]],
                                                ['set!', vdone, 1]
                                            ],
                                            [
                                                'if',
                                                ['and', ['==', pvw, 7], ['u<', u, cap]],
                                                [
                                                    progn,
                                                    ['$x4', ['i64->ptr', ['+', m, 24]], u, 0],
                                                    [store, i64, ep, 8, ['+', u, 1]],
                                                    ['set!', vdone, 1]
                                                ],
                                                [
                                                    'if',
                                                    ['==', ['and', pvw, 7], 2],
                                                    [
                                                        '$x8',
                                                        [so, ['-', pvw, 2], sl, [load, i64, ['i64->ptr', so], 8]],
                                                        ['if', ['and', ['u<=', sl, 56], ['u<=', ['$x40', u, 13, sl], cap]], ['$x9', [bp, ['+', ['+', m, 24], u]], ['$x4', ['i64->ptr', bp], 0, 3], [store, i32, ['i64->ptr', bp], 1, [trunc, i32, sl]], ['let', [[dp, ptr, ['i64->ptr', ['+', bp, 5]]], [sp, ptr, ['i64->ptr', ['+', so, 16]]], [k, i64, 0]], [while, ['<', k, sl], [store, i64, dp, k, [load, i64, sp, k]], ['set!', k, ['+', k, 8]]]], [store, i64, ep, 8, ['$x40', u, 5, sl]], ['set!', vdone, 1]]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['==', ['and', pvw, 7], 3],
                                                        ['let*', [[ns, val, [load, val, ['i64->ptr', ['-', pvw, 3]], 8]], ['$x2', no, ['-', ['val->i64', ns], 2], nl, [load, i64, ['i64->ptr', no], 8]]], ['if', ['and', ['u<=', nl, 56], ['u<=', ['$x40', u, 13, nl], cap]], ['$x9', [bp, ['+', ['+', m, 24], u]], ['$x4', ['i64->ptr', bp], 0, 4], [store, i32, ['i64->ptr', bp], 1, [trunc, i32, nl]], ['let', [[dp, ptr, ['i64->ptr', ['+', bp, 5]]], [sp, ptr, ['i64->ptr', ['+', no, 16]]], [k, i64, 0]], [while, ['<', k, nl], [store, i64, dp, k, [load, i64, sp, k]], ['set!', k, ['+', k, 8]]]], [store, i64, ep, 8, ['$x40', u, 5, nl]], ['set!', vdone, 1]]]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    '$x13',
                                    vdone,
                                    [progn, ['call-void', "rt_w2p_enc_val", est, pv, depth], ['$x13', ['$x6', est, 0], [ret]]]
                                ]
                            ]
                        ],
                        [
                            '$x11',
                            ['==', ['and', ew, 7], 5],
                            ['call-void', "rt_w2p_enc_hnode", est, el, depth],
                            ['$x13', ['$x6', est, 0], [ret]]
                        ]
                    ]
                ],
                ['set!', off, ['+', off, 8]]
            ]
        ]
    ]]]].

%% Compact Wave 2 parallel lock, channel, and codec routines (sub-part 12.1).
% local
xa_air_rt_w2p_lock_g_12_s1() ->
    ['if', ['==', tg, 5], [
        '$x8',
        [hdr, [load, i64, ['i64->ptr', ['-', w, 5]], 0], sub, ['and', hdr, 248]],
        [
            'if',
            ['==', sub, 104],
            [
                'let*',
                [
                    [n, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 8]],
                    [ep, ptr, ['i64->ptr', est]],
                    ['$x2', m, [load, i64, ep, 0], u, [load, i64, ep, 8]],
                    [sb_fast, b1, ['and', ['!=', ['tc-load', sandbox], 2], ['<', depth, 256]]],
                    [i, i64, 0]
                ],
                [
                    'if',
                    ['u<=', ['+', u, 5], [load, i64, ep, 16]],
                    [
                        'let',
                        [[bp, ptr, ['i64->ptr', ['+', ['+', m, 24], u]]]],
                        ['$x4', bp, 0, 6],
                        [store, i32, bp, 1, [trunc, i32, n]],
                        [store, i64, ep, 8, ['+', u, 5]]
                    ],
                    [
                        progn,
                        ['call-void', "rt_w2p_enc_u8", est, 6],
                        ['call-void', "rt_w2p_enc_u32", est, n],
                        ['$x13', ['$x6', est, 0], [ret]]
                    ]
                ],
                [
                    while,
                    ['<', i, n],
                    [
                        'let*',
                        [
                            [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', v], 5]], i, 8, 16]],
                            ['$x2', ew, ['val->i64', el], etg, ['and', ew, 7]],
                            [ep2, ptr, ['i64->ptr', est]],
                            ['$x2', m2, [load, i64, ep2, 0], u2, [load, i64, ep2, 8], cap2, [load, i64, ep2, 16], done, 0]
                        ],
                        ['$x13', m2, [ret]],
                        [
                            'if',
                            sb_fast,
                            [
                                'if',
                                ['and', ['==', etg, 0], ['u<=', ['+', u2, 9], cap2]],
                                [
                                    'let',
                                    [[bp2, ptr, ['i64->ptr', ['$x40', m2, 24, u2]]]],
                                    ['$x4', bp2, 0, 1],
                                    [store, i64, bp2, 1, [sar, ew, 3]],
                                    [store, i64, ep2, 8, ['+', u2, 9]],
                                    ['set!', done, 1]
                                ],
                                [
                                    'if',
                                    ['and', ['==', ew, 7], ['u<', u2, cap2]],
                                    [
                                        progn,
                                        ['$x4', ['i64->ptr', ['+', m2, 24]], u2, 0],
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
                                                ['$x2', no, ['-', ['val->i64', ns], 2], nl, [load, i64, ['i64->ptr', no], 8]]
                                            ],
                                            [
                                                'if',
                                                ['and', ['u<=', nl, 56], ['u<=', ['$x40', u2, 13, nl], cap2]],
                                                [
                                                    '$x9',
                                                    [bp2, ['$x40', m2, 24, u2]],
                                                    ['$x4', ['i64->ptr', bp2], 0, 4],
                                                    [store, i32, ['i64->ptr', bp2], 1, [trunc, i32, nl]],
                                                    [
                                                        'let',
                                                        [[dp, ptr, ['i64->ptr', ['+', bp2, 5]]], [sp, ptr, ['i64->ptr', ['+', no, 16]]], [k, i64, 0]],
                                                        [while, ['<', k, nl], [store, i64, dp, k, [load, i64, sp, k]], ['set!', k, ['+', k, 8]]]
                                                    ],
                                                    [store, i64, ep2, 8, ['$x40', u2, 5, nl]],
                                                    ['set!', done, 1]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['==', etg, 2],
                                            [
                                                '$x8',
                                                [so, ['-', ew, 2], sl, [load, i64, ['i64->ptr', so], 8]],
                                                [
                                                    'if',
                                                    ['and', ['u<=', sl, 56], ['u<=', ['$x40', u2, 13, sl], cap2]],
                                                    [
                                                        '$x9',
                                                        [bp2, ['$x40', m2, 24, u2]],
                                                        ['$x4', ['i64->ptr', bp2], 0, 3],
                                                        [store, i32, ['i64->ptr', bp2], 1, [trunc, i32, sl]],
                                                        [
                                                            'let',
                                                            [[dp, ptr, ['i64->ptr', ['+', bp2, 5]]], [sp, ptr, ['i64->ptr', ['+', so, 16]]], [k, i64, 0]],
                                                            [while, ['<', k, sl], [store, i64, dp, k, [load, i64, sp, k]], ['set!', k, ['+', k, 8]]]
                                                        ],
                                                        [store, i64, ep2, 8, ['$x40', u2, 5, sl]],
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
                            '$x13',
                            done,
                            [progn, ['call-void', "rt_w2p_enc_val", est, el, ['+', depth, 1]], ['$x13', ['$x6', est, 0], [ret]]]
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
                    ['$x2', m, [load, i64, ep, 0], u, [load, i64, ep, 8]]
                ],
                [
                    'if',
                    ['u<=', ['+', u, 5], [load, i64, ep, 16]],
                    [
                        'let',
                        [[bp, ptr, ['i64->ptr', ['+', ['+', m, 24], u]]]],
                        ['$x4', bp, 0, 7],
                        [store, i32, bp, 1, [trunc, i32, cnt]],
                        [store, i64, ep, 8, ['+', u, 5]]
                    ],
                    [
                        progn,
                        ['call-void', "rt_w2p_enc_u8", est, 7],
                        ['call-void', "rt_w2p_enc_u32", est, cnt],
                        ['$x13', ['$x6', est, 0], [ret]]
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
                    ['$x2', raw0, [load, i64, ['i64->ptr', ['-', w, 5]], 8], op, ['if', ['==', sub, 72], 8, 11]],
                    [ep, ptr, ['i64->ptr', est]],
                    [
                        '$x2',
                        raw_v,
                        [
                            'if',
                            ['and', ['==', sub, 72], ['==', [load, i64, ep, 24], 1], ['==', [shr, raw0, 32], 0]],
                            ['$x20', raw0, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0], 32],
                            raw0
                        ],
                        m,
                        [load, i64, ep, 0],
                        u,
                        [load, i64, ep, 8]
                    ]
                ],
                [
                    'if',
                    ['u<=', ['+', u, 9], [load, i64, ep, 16]],
                    [
                        'let',
                        [[bp, ptr, ['i64->ptr', ['+', ['+', m, 24], u]]]],
                        ['$x4', bp, 0, op],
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
                ['$x13', ['$x6', est, 0], [ret]],
                ['call-void', "rt_w2p_enc_val", est, tval, ['+', depth, 1]],
                ['$x13', ['$x6', est, 0], [ret]],
                ['call-void', "rt_w2p_enc_bytes", est, ['+', ['-', ['val->i64', v], 5], 16], [shl, nf, 3]],
                [ret]
            ]
        ],
        ['$x11', ['==', sub, 64], ['call-void', "rt_w2p_enc_abort", est, 0], [ret]],
        [
            'if',
            ['==', sub, 200],
            [
                'let*',
                [
                    [op2, ptr, ['i64->ptr', ['-', w, 5]]],
                    [bstr, val, [load, val, op2, 8]],
                    ['$x2', off, [load, i64, op2, 16], slen, [load, i64, op2, 24]]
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
                '$x9',
                [is_rem, ['$x6', est, 24]],
                ['$x11', ['==', is_rem, 1], ['call-void', "rt_w2p_enc_abort", est, 0], [ret]],
                ['call-void', "rt_w2p_enc_reserve", est, 9],
                ['$x13', ['$x6', est, 0], [ret]],
                [
                    '$x9',
                    [pend, ['load-acq', i64, ['i64->ptr', ['-', w, 5]], 16]],
                    [
                        '$x11',
                        ['and', ['!=', pend, 0], ['!=', pend, 1], ['!=', pend, 2]],
                        ['store-rel', i64, ['i64->ptr', ['+', pend, 64]], 0, 1],
                        [xadd, i64, ['i64->ptr', ['+', pend, 56]], 0, 1],
                        [
                            '$x9',
                            [m_cur, ['$x6', est, 0]],
                            ['$x12', m_cur, [store, i64, ['i64->ptr', m_cur], 16, ['$x20', ['$x6', m_cur, 16], 1, 60]]]
                        ]
                    ],
                    [
                        'let',
                        [[fslot, val, [load, val, ['i64->ptr', ['-', w, 5]], 8]]],
                        ['call-void', "rt_w2p_enc_u8", est, 19],
                        ['call-void', "rt_w2p_enc_u64", est, pend],
                        ['$x13', ['$x6', est, 0], [ret]],
                        ['call-void', "rt_w2p_enc_val", est, fslot, ['+', depth, 1]],
                        [ret]
                    ]
                ]
            ]
        ]
    ]].

%% Compact Wave 2 parallel lock, channel, and codec routines (sub-part 12.2).
% local
xa_air_rt_w2p_lock_g_12_s2() ->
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
                        ['$x2', hw, ['val->i64', hd], htg, ['and', hw, 7]],
                        [ep, ptr, ['i64->ptr', est]],
                        ['$x2', m, [load, i64, ep, 0], u, [load, i64, ep, 8], cap, [load, i64, ep, 16], done, 0]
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
                                ['$x4', bp, 0, 5],
                                ['$x4', bp, 1, 1],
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
                                    ['$x4', bp, 0, 5],
                                    ['$x4', bp, 1, 0],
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
                                            ['$x2', no, ['-', ['val->i64', ns], 2], nl, [load, i64, ['i64->ptr', no], 8]]
                                        ],
                                        [
                                            'if',
                                            ['and', ['u<=', nl, 56], ['u<=', ['$x40', u, 14, nl], cap]],
                                            [
                                                '$x9',
                                                [bp, ['+', ['+', m, 24], u]],
                                                ['$x4', ['i64->ptr', bp], 0, 5],
                                                ['$x4', ['i64->ptr', bp], 1, 4],
                                                [store, i32, ['i64->ptr', bp], 2, [trunc, i32, nl]],
                                                [
                                                    'let',
                                                    [[dp, ptr, ['i64->ptr', ['+', bp, 6]]], [sp, ptr, ['i64->ptr', ['+', no, 16]]], [k, i64, 0]],
                                                    [while, ['<', k, nl], [store, i64, dp, k, [load, i64, sp, k]], ['set!', k, ['+', k, 8]]]
                                                ],
                                                [store, i64, ep, 8, ['$x40', u, 6, nl]],
                                                ['set!', done, 1]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', htg, 2],
                                        [
                                            '$x8',
                                            [so, ['-', hw, 2], sl, [load, i64, ['i64->ptr', so], 8]],
                                            [
                                                'if',
                                                ['and', ['u<=', sl, 56], ['u<=', ['$x40', u, 14, sl], cap]],
                                                [
                                                    '$x9',
                                                    [bp, ['+', ['+', m, 24], u]],
                                                    ['$x4', ['i64->ptr', bp], 0, 5],
                                                    ['$x4', ['i64->ptr', bp], 1, 3],
                                                    [store, i32, ['i64->ptr', bp], 2, [trunc, i32, sl]],
                                                    [
                                                        'let',
                                                        [[dp, ptr, ['i64->ptr', ['+', bp, 6]]], [sp, ptr, ['i64->ptr', ['+', so, 16]]], [k, i64, 0]],
                                                        [while, ['<', k, sl], [store, i64, dp, k, [load, i64, sp, k]], ['set!', k, ['+', k, 8]]]
                                                    ],
                                                    [store, i64, ep, 8, ['$x40', u, 6, sl]],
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
                        '$x13',
                        done,
                        [
                            progn,
                            [
                                'if',
                                ['u<', u, cap],
                                [progn, ['$x4', ['i64->ptr', ['+', m, 24]], u, 5], [store, i64, ep, 8, ['+', u, 1]]],
                                [progn, ['call-void', "rt_w2p_enc_u8", est, 5], ['$x13', ['$x6', est, 0], [ret]]]
                            ],
                            ['call-void', "rt_w2p_enc_val", est, hd, ['+', depth, 1]],
                            ['$x13', ['$x6', est, 0], [ret]]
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
                    ['$x2', m, [load, i64, ep, 0], u, [load, i64, ep, 8]]
                ],
                ['if', ['==', m, 0], [ret]],
                [
                    '$x11',
                    ['and', sb_fast, ['==', cw, 7], ['u<', u, [load, i64, ep, 16]]],
                    ['$x4', ['i64->ptr', ['+', m, 24]], u, 0],
                    [store, i64, ep, 8, ['+', u, 1]],
                    [ret]
                ]
            ],
            ['call-void', "rt_w2p_enc_val", est, cur, ['+', depth, 1]],
            [ret]
        ]
    ].

%% Compact Wave 2 parallel lock, channel, and codec routines (part 12).
% local
xa_air_rt_w2p_lock_g_12() ->
    [([routine, "rt_w2p_enc_val", [[est, i64], [v, val], [depth, i64]], '->', nil] ++ [
        [attrs, noguard],
        [
            '$x9',
            [tc, ['tc-load', base], slim, ['tc-load', 'stack-limit']],
            [
                'if',
                ['==', [load, i64, ['i64->ptr', ['+', tc, 320]], 0], 2],
                [
                    '$x9',
                    [f, ['-', [load, i64, ['i64->ptr', ['+', tc, 328]], 0], 1]],
                    [store, i64, ['i64->ptr', ['+', tc, 328]], 0, f],
                    ['$x11', ['<', f, 0], ['call-void', "rt_w2p_enc_abort", est, 4], [ret]]
                ]
            ],
            [
                '$x11',
                ['and', ['!=', slim, 0], ['u<=', ['fp-get'], slim]],
                ['call-void', "rt_w2p_enc_abort", est, 3],
                [ret]
            ]
        ],
        ['$x13', ['$x6', est, 0], [ret]],
        ['$x11', ['>', depth, 256], ['call-void', "rt_w2p_enc_abort", est, 0], [ret]],
        [
            '$x8',
            [w, ['val->i64', v], tg, ['and', w, 7]],
            [
                '$x13',
                tg,
                [
                    'let*',
                    [[ep, ptr, ['i64->ptr', est]], ['$x2', m, [load, i64, ep, 0], u, [load, i64, ep, 8]]],
                    [
                        'if',
                        ['u<=', ['+', u, 9], [load, i64, ep, 16]],
                        [
                            'let',
                            [[bp, ptr, ['i64->ptr', ['+', ['+', m, 24], u]]]],
                            ['$x4', bp, 0, 1],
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
                    [[ep, ptr, ['i64->ptr', est]], ['$x2', m, [load, i64, ep, 0], u, [load, i64, ep, 8]]],
                    [
                        '$x11',
                        ['u<', u, [load, i64, ep, 16]],
                        ['$x4', ['i64->ptr', ['+', m, 24]], u, 0],
                        [store, i64, ep, 8, ['+', u, 1]],
                        [ret]
                    ],
                    ['call-void', "rt_w2p_enc_u8", est, 0],
                    [ret]
                ]
            ],
            xa_air_rt_w2p_lock_g_12_s2(),
            [
                'if',
                ['==', tg, 3],
                [
                    'let*',
                    [
                        [ns, val, [load, val, ['i64->ptr', ['-', w, 3]], 8]],
                        ['$x2', no, ['-', ['val->i64', ns], 2], nl, [load, i64, ['i64->ptr', no], 8]],
                        [ep, ptr, ['i64->ptr', est]],
                        ['$x2', m, [load, i64, ep, 0], u, [load, i64, ep, 8], need, ['+', 5, nl]]
                    ],
                    [
                        '$x11',
                        ['or', ['==', m, 0], ['u>', ['+', u, need], [load, i64, ep, 16]]],
                        ['call-void', "rt_w2p_enc_reserve", est, need],
                        ['set!', m, ['$x6', est, 0]],
                        ['if', ['==', m, 0], [ret]]
                    ],
                    [
                        '$x9',
                        [bp, ['+', ['+', m, 24], u], cap2, ['$x6', est, 16]],
                        ['$x4', ['i64->ptr', bp], 0, 4],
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
                    [['$x2', obj, ['-', w, 2], slen, [load, i64, ['i64->ptr', obj], 8]], [ep, ptr, ['i64->ptr', est]]],
                    [
                        '$x11',
                        ['and', ['==', [load, i64, ep, 24], 0], ['u>=', slen, 4096]],
                        ['call-void', "rt_w2p_enc_str", est, v],
                        [ret]
                    ],
                    [
                        'let',
                        [['$x2', m, [load, i64, ep, 0], u, [load, i64, ep, 8], need, ['+', 5, slen]]],
                        [
                            '$x11',
                            ['or', ['==', m, 0], ['u>', ['+', u, need], [load, i64, ep, 16]]],
                            ['call-void', "rt_w2p_enc_reserve", est, need],
                            ['set!', m, ['$x6', est, 0]],
                            ['if', ['==', m, 0], [ret]]
                        ],
                        [
                            '$x8',
                            [bp, ['+', ['+', m, 24], u], src, ['+', ['-', ['val->i64', v], 2], 16], cap2, ['$x6', est, 16]],
                            ['$x4', ['i64->ptr', bp], 0, 3],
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
            xa_air_rt_w2p_lock_g_12_s1(),
            [
                'if',
                ['==', tg, 6],
                [
                    'let*',
                    [[op, ptr, ['i64->ptr', ['-', w, 6]]], ['$x2', sign, [load, i64, op, 8], nl, [load, i64, op, 16]]],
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
                    '$x9',
                    [is_rem, ['$x6', est, 24]],
                    [
                        '$x11',
                        ['or', ['==', is_rem, 1], ['!=', ['$x6', est, 48], 0]],
                        ['call-void', "rt_w2p_enc_abort", est, 0],
                        [ret]
                    ],
                    [
                        'let*',
                        [
                            [cp, ptr, ['i64->ptr', ['-', w, 4]]],
                            ['$x2', fn_p, [load, i64, cp, 8], ar, [load, i64, cp, 16], nenv, [load, i64, cp, 24]],
                            [sv, val, [load, val, cp, 32]],
                            [i, i64, 0]
                        ],
                        ['call-void', "rt_w2p_enc_u8", est, 20],
                        ['call-void', "rt_w2p_enc_u64", est, fn_p],
                        ['call-void', "rt_w2p_enc_u64", est, ar],
                        ['call-void', "rt_w2p_enc_u32", est, nenv],
                        ['$x13', ['$x6', est, 0], [ret]],
                        ['call-void', "rt_w2p_enc_val", est, sv, ['+', depth, 1]],
                        ['$x13', ['$x6', est, 0], [ret]],
                        [
                            while,
                            ['<', i, nenv],
                            [
                                'let',
                                [[ev, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', v], 4]], i, 8, 40]]],
                                ['call-void', "rt_w2p_enc_val", est, ev, ['+', depth, 1]],
                                ['$x13', ['$x6', est, 0], [ret]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [ret]
                    ]
                ]
            ],
            ['call-void', "rt_w2p_enc_abort", est, 0]
        ]
    ])].

%% Compact Wave 2 parallel lock, channel, and codec routines (part 13).
% local
xa_air_rt_w2p_lock_g_13() ->
    [
        [
            routine,
            "rt_w2p_encode_impl",
            [[v, val], [is_remote, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            ['if', ['!=', [call, "rt_ext_bytes_prescan_no_host_chk", ['val->i64', v]], 0], [ret, 0, 1]],
            [
                '$x9',
                [msg, [call, "rt_w2p_msg_alloc", 0]],
                ['if', ['==', msg, 0], [ret, 0, 2]],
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
                        ['$x13', fmsg, [ret, 0, ek]],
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
            i64,
            [
                'let-mv',
                [[fmsg, i64], [ek, i64]],
                [call, "rt_w2p_encode_impl", v, is_remote],
                ['if', ['!=', fmsg, 0], [ret, fmsg]],
                [
                    'if',
                    ['==', ek, 1],
                    ['call-void', "rt_fatal_str", [data, "rt_d_w2p_eb_escape"]],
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
            val,
            [
                'let',
                [[cp, ptr, ['i64->ptr', cst]]],
                [store, i64, cp, 16, 0],
                ['$x13', [load, i64, cp, 24], ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_msg_err"]]],
                [ret, [nil]]
            ]
        ]
    ].

%% Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.1).
% local
xa_air_rt_w2p_lock_g_14_s1() ->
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
                    [[el, val, [nil]], ['$x2', c0, ['$x6', cst, 0], e0, ['$x6', cst, 8], fast, 0]],
                    [
                        'if',
                        ['and', sb_fast, ['u<', c0, e0]],
                        [
                            '$x9',
                            [eop, ['$x5', ['i64->ptr', c0], 0]],
                            [
                                '$x13',
                                eop,
                                [progn, [store, i64, ['i64->ptr', cst], 0, ['+', c0, 1]], ['set!', fast, 1]],
                                [
                                    'if',
                                    ['and', ['==', eop, 1], ['u<=', ['+', c0, 9], e0]],
                                    [
                                        '$x9',
                                        [xv, ['$x6', c0, 1]],
                                        [
                                            '$x11',
                                            ['==', [sar, [shl, xv, 3], 3], xv],
                                            [store, i64, ['i64->ptr', cst], 0, ['+', c0, 9]],
                                            ['$x10', el, ['fix-word', [shl, xv, 3]], fast, 1]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['and', ['==', eop, 4], ['u<=', ['+', c0, 5], e0]],
                                        [
                                            '$x9',
                                            [slen, ['$x29', ['i64->ptr', c0], 1], p0, ['+', c0, 5]],
                                            [
                                                '$x11',
                                                ['and', ['u<=', slen, 4096], ['u<=', ['+', p0, slen], e0]],
                                                [store, i64, ['i64->ptr', cst], 0, ['+', p0, slen]],
                                                ['$x10', el, [call, "rt_intern_buf_ptr", p0, slen], fast, 1]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['and', ['==', eop, 3], ['u<=', ['+', c0, 5], e0]],
                                            [
                                                '$x9',
                                                [slen, ['$x29', ['i64->ptr', c0], 1], p0, ['+', c0, 5]],
                                                [
                                                    '$x11',
                                                    ['and', ['u<=', slen, 67108864], ['u<=', ['+', p0, slen], e0]],
                                                    [store, i64, ['i64->ptr', cst], 0, ['+', p0, slen]],
                                                    ['$x10', el, [call, "rt_w1s_str_from_buf", p0, slen], fast, 1]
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
                        fast,
                        [
                            progn,
                            ['set!', el, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]],
                            ['$x13', ['$x6', cst, 16], [ret, [nil]]]
                        ]
                    ],
                    [
                        '$x8',
                        [hp0, ['hp-get'], nxt, ['+', hp0, 24]],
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
                    '$x9',
                    [nc, ['$x6', cst, 0], ne, ['$x6', cst, 8]],
                    ['$x14', ['u>=', nc, ne], [call, "rt_w2p_dec_fail", cst]],
                    [
                        'if',
                        ['==', ['$x5', ['i64->ptr', nc], 0], 5],
                        [store, i64, ['i64->ptr', cst], 0, ['+', nc, 1]],
                        ['set!', cont, 0]
                    ]
                ]
            ],
            [
                'let',
                [[tl, val, [nil]], ['$x2', c1, ['$x6', cst, 0], e1, ['$x6', cst, 8]]],
                [
                    'if',
                    ['and', sb_fast, ['u<', c1, e1], ['==', ['$x5', ['i64->ptr', c1], 0], 0]],
                    [store, i64, ['i64->ptr', cst], 0, ['+', c1, 1]],
                    [
                        progn,
                        ['set!', tl, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]],
                        ['$x13', ['$x6', cst, 16], [ret, [nil]]]
                    ]
                ],
                [
                    'let',
                    [
                        [acc, val, tl],
                        [rc, val, rlst],
                        ['$x2', ns, ['tc-load', 'nursery-start'], ne, ['tc-load', 'nursery-end']]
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
                            ['$x10', acc, rc, rc, nx]
                        ]
                    ],
                    [ret, acc]
                ]
            ]
        ]
    ].

%% Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.2).
% local
xa_air_rt_w2p_lock_g_14_s2() ->
    [
        '$x11',
        ['==', op, 7],
        ['$x14', ['u>', ['+', cur, 4], 'end'], [call, "rt_w2p_dec_fail", cst]],
        [
            '$x9',
            [cnt, ['$x29', ['i64->ptr', cur], 0], p0, ['+', cur, 4]],
            [
                '$x14',
                ['or', ['u>', cnt, 16777216], ['u>', [shl, cnt, 1], ['-', 'end', p0]]],
                [call, "rt_w2p_dec_fail", cst]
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
                        [[mk, val, [nil]], ['$x2', c0, ['$x6', cst, 0], e0, ['$x6', cst, 8], kfast, 0]],
                        [
                            'if',
                            ['and', sb_fast, ['u<', c0, e0]],
                            [
                                '$x9',
                                [kop, ['$x5', ['i64->ptr', c0], 0]],
                                [
                                    'if',
                                    ['and', ['==', kop, 4], ['u<=', ['+', c0, 5], e0]],
                                    [
                                        '$x9',
                                        [slen, ['$x29', ['i64->ptr', c0], 1], kp0, ['+', c0, 5]],
                                        [
                                            '$x11',
                                            ['and', ['u<=', slen, 4096], ['u<=', ['+', kp0, slen], e0]],
                                            [store, i64, ['i64->ptr', cst], 0, ['+', kp0, slen]],
                                            ['$x10', mk, [call, "rt_intern_buf_ptr", kp0, slen], kfast, 1]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['and', ['==', kop, 1], ['u<=', ['+', c0, 9], e0]],
                                        [
                                            '$x9',
                                            [xv, ['$x6', c0, 1]],
                                            [
                                                '$x11',
                                                ['==', [sar, [shl, xv, 3], 3], xv],
                                                [store, i64, ['i64->ptr', cst], 0, ['+', c0, 9]],
                                                ['$x10', mk, ['fix-word', [shl, xv, 3]], kfast, 1]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            '$x13',
                            kfast,
                            [
                                progn,
                                ['set!', mk, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]],
                                ['$x13', ['$x6', cst, 16], [ret, [nil]]]
                            ]
                        ],
                        [
                            'let',
                            [[mv, val, [nil]], ['$x2', c1, ['$x6', cst, 0], e1, ['$x6', cst, 8], vfast, 0]],
                            [
                                'if',
                                ['and', sb_fast, ['u<', c1, e1]],
                                [
                                    '$x9',
                                    [vop, ['$x5', ['i64->ptr', c1], 0]],
                                    [
                                        '$x13',
                                        vop,
                                        [progn, [store, i64, ['i64->ptr', cst], 0, ['+', c1, 1]], ['set!', vfast, 1]],
                                        [
                                            'if',
                                            ['and', ['==', vop, 1], ['u<=', ['+', c1, 9], e1]],
                                            [
                                                '$x9',
                                                [xv, ['$x6', c1, 1]],
                                                [
                                                    '$x11',
                                                    ['==', [sar, [shl, xv, 3], 3], xv],
                                                    [store, i64, ['i64->ptr', cst], 0, ['+', c1, 9]],
                                                    ['$x10', mv, ['fix-word', [shl, xv, 3]], vfast, 1]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['and', ['==', vop, 3], ['u<=', ['+', c1, 5], e1]],
                                                [
                                                    '$x9',
                                                    [slen, ['$x29', ['i64->ptr', c1], 1], vp0, ['+', c1, 5]],
                                                    [
                                                        '$x11',
                                                        ['and', ['u<=', slen, 67108864], ['u<=', ['+', vp0, slen], e1]],
                                                        [store, i64, ['i64->ptr', cst], 0, ['+', vp0, slen]],
                                                        ['$x10', mv, [call, "rt_w1s_str_from_buf", vp0, slen], vfast, 1]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    ['and', ['==', vop, 4], ['u<=', ['+', c1, 5], e1]],
                                                    [
                                                        '$x9',
                                                        [slen, ['$x29', ['i64->ptr', c1], 1], vp0, ['+', c1, 5]],
                                                        [
                                                            '$x11',
                                                            ['and', ['u<=', slen, 4096], ['u<=', ['+', vp0, slen], e1]],
                                                            [store, i64, ['i64->ptr', cst], 0, ['+', vp0, slen]],
                                                            ['$x10', mv, [call, "rt_intern_buf_ptr", vp0, slen], vfast, 1]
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
                                vfast,
                                [
                                    progn,
                                    ['set!', mv, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]],
                                    ['$x13', ['$x6', cst, 16], [ret, [nil]]]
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
    ].

%% Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.3).
% local
xa_air_rt_w2p_lock_g_14_s3() ->
    [
        '$x11',
        ['==', op, 6],
        ['$x14', ['u>', ['+', cur, 4], 'end'], [call, "rt_w2p_dec_fail", cst]],
        [
            '$x9',
            [cnt, ['$x29', ['i64->ptr', cur], 0], p0, ['+', cur, 4]],
            [
                '$x14',
                ['or', ['u>', cnt, 33554432], ['u>', cnt, ['-', 'end', p0]]],
                [call, "rt_w2p_dec_fail", cst]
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
                        [[el, val, [nil]], ['$x2', c0, ['$x6', cst, 0], e0, ['$x6', cst, 8], fast, 0]],
                        [
                            'if',
                            ['and', sb_fast, ['u<', c0, e0]],
                            [
                                '$x9',
                                [eop, ['$x5', ['i64->ptr', c0], 0]],
                                [
                                    '$x13',
                                    eop,
                                    [progn, [store, i64, ['i64->ptr', cst], 0, ['+', c0, 1]], ['set!', fast, 1]],
                                    [
                                        'if',
                                        ['and', ['==', eop, 1], ['u<=', ['+', c0, 9], e0]],
                                        [
                                            '$x9',
                                            [xv, ['$x6', c0, 1]],
                                            [
                                                '$x11',
                                                ['==', [sar, [shl, xv, 3], 3], xv],
                                                [store, i64, ['i64->ptr', cst], 0, ['+', c0, 9]],
                                                ['$x10', el, ['fix-word', [shl, xv, 3]], fast, 1]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['and', ['==', eop, 4], ['u<=', ['+', c0, 5], e0]],
                                            [
                                                '$x9',
                                                [slen, ['$x29', ['i64->ptr', c0], 1], sp0, ['+', c0, 5]],
                                                [
                                                    '$x11',
                                                    ['and', ['u<=', slen, 4096], ['u<=', ['+', sp0, slen], e0]],
                                                    [store, i64, ['i64->ptr', cst], 0, ['+', sp0, slen]],
                                                    ['$x10', el, [call, "rt_intern_buf_ptr", sp0, slen], fast, 2]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['and', ['==', eop, 3], ['u<=', ['+', c0, 5], e0]],
                                                [
                                                    '$x9',
                                                    [slen, ['$x29', ['i64->ptr', c0], 1], sp0, ['+', c0, 5]],
                                                    [
                                                        '$x11',
                                                        ['and', ['u<=', slen, 67108864], ['u<=', ['+', sp0, slen], e0]],
                                                        [store, i64, ['i64->ptr', cst], 0, ['+', sp0, slen]],
                                                        ['$x10', el, [call, "rt_w1s_str_from_buf", sp0, slen], fast, 2]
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
                                    '$x13',
                                    fast,
                                    [
                                        progn,
                                        ['set!', el, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]],
                                        ['$x13', ['$x6', cst, 16], [ret, [nil]]]
                                    ]
                                ],
                                [
                                    '$x9',
                                    [
                                        vobj,
                                        ['-', ['val->i64', out], 5],
                                        ns,
                                        ['tc-load', 'nursery-start'],
                                        ne,
                                        ['tc-load', 'nursery-end']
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
    ].

%% Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.4).
% local
xa_air_rt_w2p_lock_g_14_s4() ->
    [
        '$x11',
        ['or', ['==', op, 12], ['==', op, 21], ['==', op, 16], ['==', op, 17], ['==', op, 18]],
        ['$x14', ['u>', ['+', cur, 4], 'end'], [call, "rt_w2p_dec_fail", cst]],
        [
            '$x8',
            [
                cnt,
                ['$x29', ['i64->ptr', cur], 0],
                p0,
                ['+', cur, 4],
                eb,
                ['if', ['or', ['==', op, 12], ['==', op, 21]], 8, ['if', ['==', op, 18], 1, 4]],
                maxc,
                [
                    'if',
                    ['or', ['==', op, 12], ['==', op, 21]],
                    33554430,
                    ['if', ['==', op, 18], 268435456, 134217724]
                ],
                sub,
                [
                    'if',
                    ['==', op, 12],
                    136,
                    ['if', ['==', op, 21], 56, ['if', ['==', op, 16], 88, ['if', ['==', op, 17], 184, 248]]]
                ],
                dbytes,
                ['*', cnt, eb]
            ],
            [
                '$x14',
                ['or', ['u>', cnt, maxc], ['u>', ['+', p0, dbytes], 'end']],
                [call, "rt_w2p_dec_fail", cst]
            ],
            [store, i64, cp, 0, ['+', p0, dbytes]],
            [
                '$x8',
                [totb, ['and', ['+', ['+', 16, dbytes], 7], -8], p, [call, "rt_alloc", totb]],
                ['$x3', ['i64->ptr', p], 0, ['or', [shl, totb, 8], sub], 8, cnt],
                ['if', ['>', totb, 16], [store, i64, ['i64->ptr', ['+', p, totb]], -8, 0]],
                ['if', ['>', dbytes, 0], [memcpy, ['i64->ptr', ['+', p, 16]], ['i64->ptr', p0], dbytes]],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ]
    ].

%% Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.5).
% local
xa_air_rt_w2p_lock_g_14_s5() ->
    [
        '$x11',
        ['or', ['==', op, 13], ['==', op, 14]],
        ['$x14', ['u>', ['+', cur, 4], 'end'], [call, "rt_w2p_dec_fail", cst]],
        [
            '$x9',
            [nf, ['$x29', ['i64->ptr', cur], 0], sub, ['if', ['==', op, 13], 120, 152]],
            ['$x14', ['u>', nf, 33554432], [call, "rt_w2p_dec_fail", cst]],
            [store, i64, cp, 0, ['+', cur, 4]],
            [
                'let',
                [[tval, val, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]]],
                ['$x13', ['$x6', cst, 16], [ret, [nil]]],
                ['$x14', ['!=', ['and', ['val->i64', tval], 7], 3], [call, "rt_w2p_dec_fail", cst]],
                [
                    '$x8',
                    [c2, ['$x6', cst, 0], e2, ['$x6', cst, 8], dbytes, [shl, nf, 3]],
                    ['$x14', ['u>', ['+', c2, dbytes], e2], [call, "rt_w2p_dec_fail", cst]],
                    [store, i64, ['i64->ptr', cst], 0, ['+', c2, dbytes]],
                    [
                        '$x8',
                        [totb, ['+', 16, dbytes], p, [call, "rt_alloc", totb]],
                        [store, i64, ['i64->ptr', p], 0, ['or', [shl, totb, 8], sub]],
                        [store, val, ['i64->ptr', p], 8, tval],
                        ['if', ['>', dbytes, 0], [memcpy, ['i64->ptr', ['+', p, 16]], ['i64->ptr', c2], dbytes]],
                        [ret, ['i64->val', ['or', p, 5]]]
                    ]
                ]
            ]
        ]
    ].

%% Compact Wave 2 parallel lock, channel, and codec routines (sub-part 14.6).
% local
xa_air_rt_w2p_lock_g_14_s6() ->
    [
        '$x11',
        ['==', op, 20],
        ['$x14', ['or', ['!=', is_rem, 0], ['u>', ['+', cur, 20], 'end']], [call, "rt_w2p_dec_fail", cst]],
        [
            '$x9',
            [
                fn_p,
                [load, i64, ['i64->ptr', cur], 0],
                ar,
                [load, i64, ['i64->ptr', cur], 8],
                nenv,
                ['$x29', ['i64->ptr', cur], 16],
                p0,
                ['+', cur, 20]
            ],
            [
                '$x14',
                ['or', ['u>', nenv, 65536], ['u>', nenv, ['-', 'end', p0]]],
                [call, "rt_w2p_dec_fail", cst]
            ],
            [store, i64, cp, 0, p0],
            [
                'let',
                [[sv, val, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]]],
                ['$x13', ['$x6', cst, 16], [ret, [nil]]],
                [
                    'let',
                    [[clo, val, [call, "rt_alloc_clo", fn_p, ar, nenv, sv]], [i, i64, 0]],
                    [
                        while,
                        ['<', i, nenv],
                        [
                            'let',
                            [[ev, val, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]]],
                            ['$x13', ['$x6', cst, 16], [ret, [nil]]],
                            [
                                '$x9',
                                [
                                    cobj,
                                    ['-', ['val->i64', clo], 4],
                                    ns,
                                    ['tc-load', 'nursery-start'],
                                    ne,
                                    ['tc-load', 'nursery-end']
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
    ].

%% Compact Wave 2 parallel lock, channel, and codec routines (part 14).
% local
xa_air_rt_w2p_lock_g_14() ->
    [([routine, "rt_w2p_dec_val", [['$x7', cst, depth]], '->', [val]] ++ [
        ['$x14', ['>', depth, 256], [call, "rt_w2p_dec_fail", cst]],
        ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1s_sb_tick"]],
        [
            'let*',
            [
                [cp, ptr, ['i64->ptr', cst]],
                ['$x2', cur, [load, i64, cp, 0], 'end', [load, i64, cp, 8], is_rem, [load, i64, cp, 24]]
            ],
            ['$x14', ['u>=', cur, 'end'], [call, "rt_w2p_dec_fail", cst]],
            [
                '$x9',
                [op, ['$x5', ['i64->ptr', cur], 0]],
                ['set!', cur, ['+', cur, 1]],
                [store, i64, cp, 0, cur],
                [
                    '$x11',
                    ['==', op, 1],
                    ['$x14', ['u>', ['+', cur, 8], 'end'], [call, "rt_w2p_dec_fail", cst]],
                    [
                        '$x9',
                        [xv, [load, i64, ['i64->ptr', cur], 0]],
                        [store, i64, cp, 0, ['+', cur, 8]],
                        ['$x14', ['!=', [sar, [shl, xv, 3], 3], xv], [call, "rt_w2p_dec_fail", cst]],
                        [ret, ['fix-word', [shl, xv, 3]]]
                    ]
                ],
                ['if', ['==', op, 0], [ret, [nil]]],
                xa_air_rt_w2p_lock_g_14_s1(),
                [
                    '$x11',
                    ['==', op, 3],
                    ['$x14', ['u>', ['+', cur, 4], 'end'], [call, "rt_w2p_dec_fail", cst]],
                    [
                        '$x9',
                        [slen, ['$x29', ['i64->ptr', cur], 0], p0, ['+', cur, 4]],
                        [
                            '$x14',
                            ['or', ['u>', slen, 67108864], ['u>', ['+', p0, slen], 'end']],
                            [call, "rt_w2p_dec_fail", cst]
                        ],
                        [store, i64, cp, 0, ['+', p0, slen]],
                        [ret, [call, "rt_w1s_str_from_buf", p0, slen]]
                    ]
                ],
                [
                    '$x11',
                    ['==', op, 4],
                    ['$x14', ['u>', ['+', cur, 4], 'end'], [call, "rt_w2p_dec_fail", cst]],
                    [
                        '$x9',
                        [slen, ['$x29', ['i64->ptr', cur], 0], p0, ['+', cur, 4]],
                        ['$x14', ['or', ['u>', slen, 4096], ['u>', ['+', p0, slen], 'end']], [call, "rt_w2p_dec_fail", cst]],
                        [store, i64, cp, 0, ['+', p0, slen]],
                        [ret, [call, "rt_intern_buf_ptr", p0, slen]]
                    ]
                ],
                xa_air_rt_w2p_lock_g_14_s3(),
                xa_air_rt_w2p_lock_g_14_s2(),
                [
                    '$x11',
                    ['==', op, 10],
                    ['$x14', ['or', ['!=', is_rem, 0], ['u>', ['+', cur, 8], 'end']], [call, "rt_w2p_dec_fail", cst]],
                    [
                        '$x8',
                        [sv, [load, i64, ['i64->ptr', cur], 0], m, ['-', ['-', sv, 2], 16], sb, ['tc-load', sandbox]],
                        [store, i64, cp, 0, ['+', cur, 8]],
                        [
                            '$x14',
                            ['or', ['==', sb, 1], ['==', sb, 2], ['>', [call, "rt_w1s_max_heap_cap"], 0]],
                            [call, "rt_w1s_str_from_buf", ['+', m, 32], [load, i64, ['i64->ptr', m], 24]]
                        ],
                        ['$x13', [call, "rt_w2p_sbin_register", m], [ret, [call, "rt_w2p_dec_fail", cst]]],
                        [ret, ['i64->val', ['or', ['+', m, 16], 2]]]
                    ]
                ],
                [
                    '$x11',
                    ['or', ['==', op, 8], ['==', op, 11]],
                    ['$x14', ['u>', ['+', cur, 8], 'end'], [call, "rt_w2p_dec_fail", cst]],
                    [
                        '$x8',
                        [
                            raw0,
                            [load, i64, ['i64->ptr', cur], 0],
                            hdr,
                            ['if', ['==', op, 8], 4168, 4312],
                            raw_v,
                            [
                                'if',
                                ['and', ['==', op, 8], ['!=', is_rem, 0], ['==', [shr, raw0, 32], 0]],
                                ['or', raw0, -4294967296],
                                raw0
                            ]
                        ],
                        [store, i64, cp, 0, ['+', cur, 8]],
                        [
                            'let',
                            [[p, i64, [call, "rt_alloc", 16]]],
                            ['$x3', ['i64->ptr', p], 0, hdr, 8, raw_v],
                            [ret, ['i64->val', ['or', p, 5]]]
                        ]
                    ]
                ],
                [
                    '$x11',
                    ['==', op, 2],
                    ['$x14', ['u>', ['+', cur, 12], 'end'], [call, "rt_w2p_dec_fail", cst]],
                    [
                        '$x8',
                        [
                            sign,
                            [load, i64, ['i64->ptr', cur], 0],
                            nl,
                            ['$x29', ['i64->ptr', cur], 8],
                            p0,
                            ['+', cur, 12],
                            lbytes,
                            [shl, nl, 2]
                        ],
                        [
                            '$x14',
                            [
                                'or',
                                ['and', ['!=', sign, 1], ['!=', sign, -1]],
                                ['==', nl, 0],
                                ['u>', nl, 65536],
                                ['u>', ['+', p0, lbytes], 'end']
                            ],
                            [call, "rt_w2p_dec_fail", cst]
                        ],
                        ['$x13', [loadx, i32, ['i64->ptr', p0], ['-', nl, 1], 4, 0], [ret, [call, "rt_w2p_dec_fail", cst]]],
                        [store, i64, cp, 0, ['+', p0, lbytes]],
                        [
                            'let*',
                            [
                                ['$x2', totb, ['and', ['$x40', 24, lbytes, 7], -8], p, [call, "rt_alloc", totb]],
                                [pp, ptr, ['i64->ptr', p]]
                            ],
                            ['$x3', pp, 0, ['or', [shl, totb, 8], 48], 8, sign, 16, nl],
                            ['if', ['>', totb, 24], [store, i64, ['i64->ptr', ['+', p, totb]], -8, 0]],
                            [memcpy, ['i64->ptr', ['+', p, 24]], ['i64->ptr', p0], lbytes],
                            [ret, [call, "rt_big_norm", ['i64->val', ['or', p, 6]]]]
                        ]
                    ]
                ],
                xa_air_rt_w2p_lock_g_14_s4(),
                xa_air_rt_w2p_lock_g_14_s5(),
                [
                    '$x11',
                    ['==', op, 15],
                    ['$x14', ['u>', ['+', cur, 4], 'end'], [call, "rt_w2p_dec_fail", cst]],
                    [
                        '$x9',
                        [slen, ['$x29', ['i64->ptr', cur], 0], p0, ['+', cur, 4]],
                        [
                            '$x14',
                            ['or', ['u>', slen, 67108864], ['u>', ['+', p0, slen], 'end']],
                            [call, "rt_w2p_dec_fail", cst]
                        ],
                        [store, i64, cp, 0, ['+', p0, slen]],
                        [
                            'let*',
                            [[bstr, val, [call, "rt_w1s_str_from_buf", p0, slen]], [sp, i64, [call, "rt_alloc", 32]]],
                            [store, i64, ['i64->ptr', sp], 0, 8392],
                            [store, val, ['i64->ptr', sp], 8, bstr],
                            ['$x3', ['i64->ptr', sp], 16, 0, 24, slen],
                            [ret, ['i64->val', ['or', sp, 5]]]
                        ]
                    ]
                ],
                [
                    '$x11',
                    ['==', op, 19],
                    ['$x14', ['or', ['!=', is_rem, 0], ['u>', ['+', cur, 8], 'end']], [call, "rt_w2p_dec_fail", cst]],
                    [
                        '$x9',
                        [pend, [load, i64, ['i64->ptr', cur], 0]],
                        [store, i64, cp, 0, ['+', cur, 8]],
                        [
                            'let',
                            [[fslot, val, [call, "rt_w2p_dec_val", cst, ['+', depth, 1]]]],
                            ['$x13', ['$x6', cst, 16], [ret, [nil]]],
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
                                        '$x13',
                                        [call, "rt_w1s_fut_weak_reg", fp, pend, 0],
                                        [ret, [call, "rt_w2p_dec_fail", cst]],
                                        [xadd, i64, ['i64->ptr', ['+', pend, 56]], 0, 1]
                                    ]
                                ],
                                [ret, ['i64->val', ['or', fp, 5]]]
                            ]
                        ]
                    ]
                ],
                xa_air_rt_w2p_lock_g_14_s6(),
                [ret, [call, "rt_w2p_dec_fail", cst]]
            ]
        ]
    ])].

%% Compact Wave 2 parallel lock, channel, and codec routines (part 15).
% local
xa_air_rt_w2p_lock_g_15() ->
    [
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
                    [
                        '$x2',
                        fl,
                        [load, i64, mp, 16],
                        is_rem,
                        ['and', [shr, fl, 62], 1],
                        plen,
                        ['and', fl, 4294967295],
                        beg,
                        ['+', msg, 24],
                        'end',
                        ['+', beg, plen],
                        cst,
                        ['ptr->i64', [alloca, 32]]
                    ]
                ],
                [
                    'if',
                    ['and', ['==', is_rem, 0], ['!=', ['and', fl, [shl, 1, 60]], 0]],
                    ['call-void', "rt_w2p_hold_gc_pressure"]
                ],
                ['let', [[cp, ptr, ['i64->ptr', cst]]], ['$x3', cp, 0, beg, 8, 'end', 16, 1, 24, is_rem]],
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
                '$x9',
                [msg, [call, "rt_wire_encode", v, 0], one, ['ptr->i64', [alloca, 8]], tcr, ['tc-load', base]],
                [store, i64, ['i64->ptr', one], 0, ['or', msg, 1]],
                [store, i64, ['i64->ptr', ['+', tcr, 69656]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tcr, 69664]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tcr, 69672]], 0, one],
                [store, i64, ['i64->ptr', ['+', tcr, 69680]], 0, 1],
                [store, i64, ['i64->ptr', ['+', tcr, 69688]], 0, 0],
                [
                    'let-mv',
                    [[out, val], [ok, i64]],
                    [call, "rt_wire_decode", msg],
                    [call, "rt_w2p_pool_rec_clear"],
                    ['call-void', "rt_w2p_msg_free", msg],
                    ['if', ['==', ok, 0], ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_msg_err"]]],
                    [ret, out]
                ]
            ]
        ]
    ].

%% Raw compact lock, channel, and codec routine group for w2_par_lock.
% local
xa_air_rt_w2p_lock_raw() ->
    (xa_air_rt_w2p_lock_g_1() ++ (xa_air_rt_w2p_lock_g_2() ++ (xa_air_rt_w2p_lock_g_3() ++ (xa_air_rt_w2p_lock_g_4() ++ (xa_air_rt_w2p_lock_g_5() ++ (xa_air_rt_w2p_lock_g_6() ++ (xa_air_rt_w2p_lock_g_7() ++ (xa_air_rt_w2p_lock_g_8() ++ (xa_air_rt_w2p_lock_g_9() ++ (xa_air_rt_w2p_lock_g_10() ++ (xa_air_rt_w2p_lock_g_11() ++ (xa_air_rt_w2p_lock_g_12() ++ (xa_air_rt_w2p_lock_g_13() ++ (xa_air_rt_w2p_lock_g_14() ++ xa_air_rt_w2p_lock_g_15())))))))))))))).

%% Public export returning Wave 2 parallel lock, channel, and codec Alien-S v2 routines (eagerly expanded).
xa_air_rt_w2p_lock_codec_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_w2p_lock_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Lazy lock, channel, and codec routines expanded on demand only when reachable.
xa_air_rt_w2p_lock_codec_routines_lazy() ->
    xa_air_rt_w1n_lazy_list(xa_air_rt_w2p_lock_raw(), w2p, nil, nil).


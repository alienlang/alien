% [Alien pure view (erlang) | 68 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_wasm_build_rt/9, xa_be_wasm_stub_missing_dep/2, xa_be_wasm_verify_live_stubs/3, xa_be_wasm_spec_print_mod/2]).

%% Compact Wasm32 no-op Linux/multicore GC hook overrides plus 2-gen weak-symbol sweeper (`rt_w1s_gc_sweep_syms_2gen`).
%% Preserves the portable 2-generation GC (`rt_gc_run`, `rt_alloc_slow`, `rt_gc_grow_for`, `rt_old_alloc`, `rt_rem_slot`)
%% so peak linear memory, large-live-heap churn, and `alien_wasm_gc_stress` match native 2-gen GC.
% local
xa_be_wasm_diet_gc_hooks(UsesSyms, RtSet) ->
    H0 = [
        case al_truthy(UsesSyms) of
            true ->
                [
                    routine,
                    "rt_w1s_gc_sweep_syms_2gen",
                    [[tc, i64], [ns, i64], [ne, i64], [os, i64], [oe, i64], [is_maj, i64]],
                    '->',
                    nil,
                    [attrs, noguard],
                    [
                        'let',
                        [[dirty, i64, ['tc-load', 'weak-sym-dirty']]],
                        [
                            'if',
                            ['==', is_maj, 0],
                            ['if', ['==', ['and', dirty, 1], 0], [ret]],
                            ['if', ['==', ['and', dirty, 3], 0], [ret]]
                        ],
                        [
                            'let',
                            [[bkts, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]]],
                            ['if', ['==', bkts, 0], [ret]],
                            [
                                'let*',
                                [
                                    [nsz, i64, ['if', ['and', ['!=', ns, 0], ['u>', ne, ns]], ['-', ne, ns], 0]],
                                    [osz, i64, ['if', ['and', ['!=', is_maj, 0], ['!=', os, 0], ['u>', oe, os]], ['-', oe, os], 0]],
                                    [bp, i64, bkts],
                                    [bend, i64, ['+', bkts, 131072]],
                                    [any_surv, i64, 0]
                                ],
                                [
                                    while,
                                    ['u<', bp, bend],
                                    [
                                        'let',
                                        [[cur, i64, [load, i64, ['i64->ptr', bp], 0]]],
                                        [
                                            'if',
                                            ['!=', cur, 0],
                                            [
                                                'let',
                                                [[pa, i64, bp]],
                                                [
                                                    while,
                                                    ['!=', cur, 0],
                                                    [
                                                        'let',
                                                        [[nxt, i64, [load, i64, ['i64->ptr', cur], 24]]],
                                                        [
                                                            'if',
                                                            ['or', ['u<', ['-', cur, ns], nsz], ['u<', ['-', cur, os], osz]],
                                                            [
                                                                'let',
                                                                [[hdr, i64, [load, i64, ['i64->ptr', cur], 0]]],
                                                                [
                                                                    'if',
                                                                    ['!=', ['and', hdr, 1], 0],
                                                                    [
                                                                        'let',
                                                                        [[mv, i64, ['-', hdr, 1]]],
                                                                        [store, i64, ['i64->ptr', pa], 0, mv],
                                                                        [store, i64, ['i64->ptr', mv], 24, nxt],
                                                                        ['set!', pa, ['+', mv, 24]],
                                                                        ['set!', any_surv, 1]
                                                                    ],
                                                                    [store, i64, ['i64->ptr', pa], 0, nxt]
                                                                ]
                                                            ],
                                                            ['set!', pa, ['+', cur, 24]]
                                                        ],
                                                        ['set!', cur, nxt]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['set!', bp, ['+', bp, 8]]
                                ],
                                [
                                    'if',
                                    ['!=', is_maj, 0],
                                    ['tc-store', 'weak-sym-dirty', ['if', ['!=', any_surv, 0], 2, 0]],
                                    [
                                        'if',
                                        ['==', ['tc-load', 'old-start'], 0],
                                        ['tc-store', 'weak-sym-dirty', ['if', ['!=', any_surv, 0], 1, 0]],
                                        [
                                            'tc-store',
                                            'weak-sym-dirty',
                                            ['if', ['or', ['!=', any_surv, 0], ['!=', ['and', dirty, 2], 0]], 2, 0]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ];
            false ->
                [
                    routine,
                    "rt_w1s_gc_sweep_syms_2gen",
                    [[tc, i64], [ns, i64], [ne, i64], [os, i64], [oe, i64], [is_maj, i64]],
                    '->',
                    nil,
                    [attrs, noguard],
                    [ret]
                ]
        end,
        [
            routine,
            "rt_w1s_fut_weak_sweep",
            [[tc, i64], [ns, i64], [ne, i64], [os, i64], [oe, i64], [is_maj, i64]],
            '->',
            nil,
            [attrs, noguard],
            [ret]
        ],
        [routine, "rt_w1s_sbin_sweep", [[tc, i64]], '->', nil, [attrs, noguard], [ret]],
        [routine, "rt_w1s_ring_ok", [[ns, i64]], '->', [i64], [attrs, noguard], [ret, 0]],
        [routine, "rt_w1s_ring_leave", [[os, i64], [oe, i64]], '->', nil, [attrs, noguard], [ret]],
        [routine, "rt_w1s_ring_cap", nil, '->', [i64], [attrs, noguard], [ret, 0]],
        [
            routine,
            "rt_w1s_thp_hint",
            [[base, i64], [sz, i64], [skip, i64]],
            '->',
            nil,
            [attrs, noguard],
            [ret]
        ],
        [routine, "rt_w1s_thp_hint_heap", [[base, i64], [sz, i64]], '->', nil, [attrs, noguard], [ret]],
        [routine, "rt_w1s_env_old_va_cap", nil, '->', [i64], [attrs, noguard], [ret, -1]]
    ],
    case (not al_null(maps:get("rt_w1s_gc_scan_major_loop", RtSet, nil))) of
        true ->
            al_cons([
    routine,
    "rt_w1s_gc_scan_major_loop_sbin",
    [[scan_s, i64], [to_p_in, i64], [ns, i64], [nsz, i64], [os, i64], [osz, i64]],
    '->',
    [i64],
    [attrs, noguard],
    [tailcall, "rt_w1s_gc_scan_major_loop", scan_s, to_p_in, ns, nsz, os, osz]
], H0);
        false -> H0
    end.

%% Compact single-threaded Wasm32 symbol interner core routines (hash, hit probe, arena-safe old-gen alloc, `rt_intern_buf*`).
% local
xa_be_wasm_diet_sym_core() ->
    [
        [
            routine,
            "rt_wasm_sym_hash",
            [[buf, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[h, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]], [i, i64, 0]],
                [
                    while,
                    ['<', i, n],
                    [
                        'let*',
                        [
                            [c0, i64, [zext, i64, [load, i8, ['i64->ptr', buf], i]]],
                            [c, i64, ['if', ['and', ['>=', c0, 65], ['<=', c0, 90]], ['+', c0, 32], c0]]
                        ],
                        ['set!', h, ['*', ['xor', h, c], 1099511628211]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, ['xor', h, [shr, h, 33]]]
            ]
        ],
        [
            routine,
            "rt_wasm_intern_hit",
            [[buf, i64], [n, i64], [h, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [bkts, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]],
                    [cur, i64, [load, i64, ['i64->ptr', ['+', bkts, [shl, ['and', h, 16383], 3]]], 0]]
                ],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', cur], 16], h],
                        [
                            'let*',
                            [
                                [nm, i64, ['-', [load, i64, ['i64->ptr', cur], 8], 2]],
                                [nlen, i64, [load, i64, ['i64->ptr', nm], 8]]
                            ],
                            [
                                'if',
                                ['==', nlen, n],
                                [
                                    'let',
                                    [[k, i64, 0], [eqp, i64, 1]],
                                    [
                                        while,
                                        ['<', k, n],
                                        [
                                            'let*',
                                            [
                                                [c0, i64, [zext, i64, [load, i8, ['i64->ptr', buf], k]]],
                                                [c, i64, ['if', ['and', ['>=', c0, 65], ['<=', c0, 90]], ['+', c0, 32], c0]]
                                            ],
                                            [
                                                'if',
                                                ['!=', c, [zext, i64, [load, i8, ['i64->ptr', ['+', nm, 16]], k]]],
                                                [progn, ['set!', eqp, 0], [break]]
                                            ]
                                        ],
                                        ['set!', k, ['+', k, 1]]
                                    ],
                                    ['if', ['!=', eqp, 0], [ret, ['i64->val', ['or', cur, 3]]]]
                                ]
                            ]
                        ]
                    ],
                    ['set!', cur, [load, i64, ['i64->ptr', cur], 24]]
                ],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_intern_str_wasm",
            [[n, i64]],
            '->',
            [val],
            ['if', ['==', ['tc-load', 'arena-depth'], 0], [tailcall, "rt_str_alloc", n]],
            [
                'let*',
                [
                    [sz, i64, ['and', ['+', ['+', n, 16], 7], -8]],
                    [p, i64, [call, "rt_old_alloc", sz]],
                    [pp, ptr, ['i64->ptr', p]]
                ],
                [store, i64, pp, 0, ['or', [shl, sz, 8], 16]],
                [store, i64, pp, 8, n],
                [ret, ['i64->val', ['or', p, 2]]]
            ]
        ],
        [
            routine,
            "rt_intern_link_wasm",
            [[nm, val], [h, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [in_ar, i64, ['if', ['!=', ['tc-load', 'arena-depth'], 0], 1, 0]],
                    [p, i64, ['if', ['!=', in_ar, 0], [call, "rt_old_alloc", 32], [call, "rt_alloc", 32]]],
                    [pp, ptr, ['i64->ptr', p]],
                    [
                        slot_a,
                        i64,
                        ['+', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0], [shl, ['and', h, 16383], 3]]
                    ],
                    [head, i64, [load, i64, ['i64->ptr', slot_a], 0]]
                ],
                [store, i64, pp, 0, 8216],
                [store, val, pp, 8, nm],
                [store, i64, pp, 16, h],
                [store, i64, pp, 24, head],
                [store, i64, ['i64->ptr', slot_a], 0, p],
                [
                    'tc-store',
                    'weak-sym-dirty',
                    ['or', ['tc-load', 'weak-sym-dirty'], ['if', ['!=', in_ar, 0], 2, 1]]
                ],
                [ret, ['i64->val', ['or', p, 3]]]
            ]
        ],
        [
            routine,
            "rt_intern_buf_ptr",
            [[buf, i64], [n, i64]],
            '->',
            [val],
            [
                'let*',
                [[h, i64, [call, "rt_wasm_sym_hash", buf, n]], [hit, val, [call, "rt_wasm_intern_hit", buf, n, h]]],
                ['if', ['!=', ['val->i64', hit], 7], [ret, hit]],
                [
                    'if',
                    ['==', n, 0],
                    [tailcall, "rt_intern_link_wasm", [load, val, ['i64->ptr', ['sym-addr', "rt_val_empty_str"]], 0], h]
                ],
                [
                    'if',
                    ['<=', n, 512],
                    [
                        'let',
                        [[tmp, ptr, [alloca, 512]], [i, i64, 0]],
                        [
                            while,
                            ['<', i, n],
                            [
                                'let*',
                                [
                                    [c0, i64, [zext, i64, [load, i8, ['i64->ptr', buf], i]]],
                                    [c, i64, ['if', ['and', ['>=', c0, 65], ['<=', c0, 90]], ['+', c0, 32], c0]]
                                ],
                                [store, i8, tmp, i, [trunc, i8, c]],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ],
                        [
                            'let',
                            [[nm, val, [call, "rt_intern_str_wasm", n]]],
                            [memcpy, ['i64->ptr', ['+', ['-', ['val->i64', nm], 2], 16]], tmp, n],
                            [tailcall, "rt_intern_link_wasm", nm, h]
                        ]
                    ]
                ],
                [
                    'let',
                    [[nm, val, [call, "rt_intern_str_wasm", n]], [i, i64, 0]],
                    [
                        while,
                        ['<', i, n],
                        [
                            'let*',
                            [
                                [c0, i64, [zext, i64, [load, i8, ['i64->ptr', buf], i]]],
                                [c, i64, ['if', ['and', ['>=', c0, 65], ['<=', c0, 90]], ['+', c0, 32], c0]]
                            ],
                            [store, i8, ['i64->ptr', ['+', ['-', ['val->i64', nm], 2], 16]], i, [trunc, i8, c]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [tailcall, "rt_intern_link_wasm", nm, h]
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
        ]
    ].

%% Compact single-threaded Wasm32 symbol string/range entrypoints and startup blob initializers.
% local
xa_be_wasm_diet_sym_routines(HasCstrNum) ->
    Tail = [
        [
            routine,
            "rt_b_string_to_symbol",
            [[s, val]],
            '->',
            [val],
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let',
                    [[slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                    ['if', ['<=', slen, 512], [tailcall, "rt_intern_buf_ptr", ['+', ['-', ws, 2], 16], slen]],
                    [
                        'let*',
                        [
                            [h, i64, [call, "rt_wasm_sym_hash", ['+', ['-', ws, 2], 16], slen]],
                            [hit, val, [call, "rt_wasm_intern_hit", ['+', ['-', ws, 2], 16], slen, h]]
                        ],
                        ['if', ['!=', ['val->i64', hit], 7], [ret, hit]],
                        [
                            'let',
                            [[nm, val, [call, "rt_intern_str_wasm", slen]], [i, i64, 0]],
                            [
                                'let',
                                [
                                    [src, i64, ['+', ['-', ['val->i64', s], 2], 16]],
                                    [dst, i64, ['+', ['-', ['val->i64', nm], 2], 16]]
                                ],
                                [
                                    while,
                                    ['<', i, slen],
                                    [
                                        'let*',
                                        [
                                            [c0, i64, [zext, i64, [load, i8, ['i64->ptr', src], i]]],
                                            [c, i64, ['if', ['and', ['>=', c0, 65], ['<=', c0, 90]], ['+', c0, 32], c0]]
                                        ],
                                        [store, i8, ['i64->ptr', dst], i, [trunc, i8, c]],
                                        ['set!', i, ['+', i, 1]]
                                    ]
                                ]
                            ],
                            [tailcall, "rt_intern_link_wasm", nm, h]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_str_range_to_sym",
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
                        [bstr, val, s],
                        [off, i64, 0],
                        [slen, i64, 0]
                    ],
                    [
                        'if',
                        ['==', ts, 2],
                        ['set!', slen, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        [
                            'if',
                            ['and', ['==', ts, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', ws, 5]], 0], 248], 200]],
                            [
                                'let',
                                [[sp, ptr, ['i64->ptr', ['-', ws, 5]]]],
                                ['set!', bstr, [load, val, sp, 8]],
                                ['set!', off, [load, i64, sp, 16]],
                                ['set!', slen, [load, i64, sp, 24]]
                            ],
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
                                tailcall,
                                "rt_intern_buf_ptr",
                                ['+', ['+', ['-', ['val->i64', bstr], 2], ['+', 16, off]], si],
                                rlen
                            ]
                        ],
                        [
                            'let',
                            [[tmp, val, [call, "rt_str_alloc", rlen]]],
                            [
                                memcpy,
                                ['i64->ptr', ['+', ['-', ['val->i64', tmp], 2], 16]],
                                ['i64->ptr', ['+', ['+', ['-', ['val->i64', bstr], 2], ['+', 16, off]], si]],
                                rlen
                            ],
                            [tailcall, "rt_b_string_to_symbol", tmp]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_init_syms_wasm",
            [[slots, i64], [cnt, i64], [blob, i64]],
            '->',
            nil,
            [
                'let',
                [[i, i64, 0], [p, i64, blob]],
                [
                    while,
                    ['<', i, cnt],
                    [
                        'let*',
                        [
                            [n, i64, [zext, i64, [load, i32, ['i64->ptr', p], 0]]],
                            [sv, val, [call, "rt_intern_buf_ptr", ['+', p, 4], n]]
                        ],
                        [store, val, ['i64->ptr', ['+', slots, [shl, i, 3]]], 0, sv],
                        ['set!', p, ['+', ['+', p, 4], n]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ]
            ]
        ]
    ],
    xa_append_fast(
        xa_be_wasm_diet_sym_core(),
        case al_truthy(HasCstrNum) of
            true ->
                al_cons([
            routine,
            "rt_init_bigs_wasm",
            [[slots, i64], [cnt, i64], [blob, i64]],
            '->',
            nil,
            [
                'let',
                [[i, i64, 0], [p, i64, blob]],
                [
                    while,
                    ['<', i, cnt],
                    [
                        'let*',
                        [
                            [n, i64, [zext, i64, [load, i32, ['i64->ptr', p], 0]]],
                            [bv, val, [call, "rt_cstr_to_num", ['+', p, 4], n]]
                        ],
                        [store, val, ['i64->ptr', ['+', slots, [shl, i, 3]]], 0, bv],
                        ['set!', p, ['+', ['+', p, 4], n]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ]
            ]
        ], Tail);
            false -> Tail
        end
    ).

%% Compact Wasm32 `rt_init_main_tc` routine: skips `rt_sym_buckets`/`rt_intern_buf` when `uses-syms` is nil
%% and skips unused nursery mmap when `uses-heap` is nil.
% local
xa_be_wasm_diet_init_tc_routine(UsesSyms, UsesHeap) ->
    [
        routine,
        "rt_init_main_tc",
        [[argc, i64], [argv, i64], [nursery_bytes, i64]],
        '->',
        nil,
        [attrs, noguard],
        case al_truthy(UsesHeap) of
            true ->
                [
                    'let',
                    [[nur, i64, [call, "rt_pal_mmap_anon_raw", nursery_bytes]]],
                    ['if', ['or', ['<=', nur, 0], ['u>', nur, -4096]], ['call-void', "rt_pal_exit", 1]],
                    [store, i64, ['i64->ptr', ['sym-addr', "rt_semi_size"]], 0, nursery_bytes],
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
                    ]
                ];
            false -> [store, i64, ['i64->ptr', ['sym-addr', "rt_semi_size"]], 0, nursery_bytes]
        end,
        [store, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0, -7046029254386353131],
        [
            store,
            i64,
            ['i64->ptr', ['sym-addr', "rt_val_empty_str"]],
            0,
            ['+', ['sym-addr', "rt_str_empty"], 2]
        ],
        case al_truthy(UsesSyms) of
            true ->
                [
                    progn,
                    [
                        'let',
                        [[tab, i64, [call, "rt_pal_mmap_anon_raw", 135168]]],
                        ['if', ['or', ['<=', tab, 0], ['u>', tab, -4096]], ['call-void', "rt_pal_exit", 1]],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0, tab]
                    ],
                    [
                        'let',
                        [[tv, val, [call, "rt_intern_buf_ptr", ['+', ['sym-addr', "rt_wasm_static_str_t"], 16], 1]]],
                        [store, val, ['i64->ptr', ['sym-addr', "rt_val_t"]], 0, tv]
                    ]
                ];
            false ->
                [
                    progn,
                    [
                        store,
                        i64,
                        ['i64->ptr', ['sym-addr', "rt_wasm_static_sym_t"]],
                        8,
                        ['+', ['sym-addr', "rt_wasm_static_str_t"], 2]
                    ],
                    [
                        store,
                        i64,
                        ['i64->ptr', ['sym-addr', "rt_val_t"]],
                        0,
                        ['+', ['sym-addr', "rt_wasm_static_sym_t"], 3]
                    ]
                ]
        end,
        ['tc-store', 'ffi-saved-hp', ['hp-get']],
        ['tc-store', 'ffi-saved-hl', ['hl-get']],
        ['tc-store', 'ffi-tramp-prev', 1]
    ].

%% Compact `rt_b_number_to_string` (dropping the 2.4 KiB `rt_d_w1n_i100_strs` table and pruning `rt_w1n_fmt_big` when
%% `has-big` is false), plus a compact loop `rt_w1n_fmt_u64` under `--wasm-compact` (dropping ~4.4 KiB of unrolled helpers).
% local
xa_be_wasm_diet_fmt_num_routines(HasBig, CompactP) ->
    N2s = [
        routine,
        "rt_b_number_to_string",
        [[n, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', n]]],
            [
                'if',
                ['==', ['and', w, 7], 0],
                [
                    'let',
                    [[mask, i64, [sar, w, 63]], [x, i64, [sar, w, 3]]],
                    [tailcall, "rt_w1n_fmt_u64", ['-', ['xor', x, mask], mask], ['and', mask, 1]]
                ]
            ],
            case al_truthy(HasBig) of
                true -> ['if', ['==', ['and', w, 7], 6], [tailcall, "rt_w1n_fmt_big", n]];
                false -> ['set!', w, w]
            end,
            ['call-void', "rt_err_not_num"],
            [ret, [nil]]
        ]
    ],
    case (not al_truthy(CompactP)) of
        true -> [N2s];
        false ->
            [
                N2s,
                [
                    routine,
                    "rt_w1n_fmt_u64",
                    [[u, i64], [neg, i64]],
                    '->',
                    [val],
                    [
                        'let',
                        [[tmp, i64, u], [nd, i64, ['if', ['!=', neg, 0], 2, 1]]],
                        [while, ['u>=', tmp, 10], ['set!', nd, ['+', nd, 1]], ['set!', tmp, [udiv, tmp, 10]]],
                        [
                            'let*',
                            [
                                [out, val, [call, "rt_str_alloc", nd]],
                                [oo, i64, ['-', ['val->i64', out], 2]],
                                ['rem', i64, u],
                                [idx, i64, ['-', nd, 1]]
                            ],
                            [
                                while,
                                ['u>=', 'rem', 10],
                                [store, i8, ['i64->ptr', ['+', oo, 16]], idx, [trunc, i8, ['+', [urem, 'rem', 10], 48]]],
                                ['set!', 'rem', [udiv, 'rem', 10]],
                                ['set!', idx, ['-', idx, 1]]
                            ],
                            [store, i8, ['i64->ptr', ['+', oo, 16]], idx, [trunc, i8, ['+', 'rem', 48]]],
                            ['if', ['!=', neg, 0], [store, i8, ['i64->ptr', ['+', oo, 16]], 0, [trunc, i8, 45]]],
                            [ret, out]
                        ]
                    ]
                ]
            ]
    end.

%% Compact Wasm32 `rt_w1d_strbuf_push_i64` and `rt_fbip_strbuf_push_i64` (replaces 4 KiB unrolled SWAR8).
% local
xa_be_wasm_diet_strbuf_i64_routines() ->
    [
        [
            routine,
            "rt_w1d_strbuf_push_i64",
            [[sb, val], [value, val], [unique, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [x, i64, [call, "rt_w1d_val_to_i64", value]],
                    [neg, i64, ['if', ['<', x, 0], 1, 0]],
                    [u, i64, ['if', ['<', x, 0], ['-', 0, x], x]],
                    [buf, ptr, [alloca, 24]],
                    [idx, i64, 24]
                ],
                [
                    'if',
                    ['==', u, 0],
                    [progn, ['set!', idx, 23], [store, i8, buf, 23, [trunc, i8, 48]]],
                    [
                        while,
                        ['!=', u, 0],
                        ['set!', idx, ['-', idx, 1]],
                        [store, i8, buf, idx, [trunc, i8, ['+', [urem, u, 10], 48]]],
                        ['set!', u, [udiv, u, 10]]
                    ]
                ],
                [
                    'if',
                    ['!=', neg, 0],
                    [progn, ['set!', idx, ['-', idx, 1]], [store, i8, buf, idx, [trunc, i8, 45]]]
                ],
                [
                    'let',
                    [[cnt, i64, ['-', 24, idx]]],
                    [
                        'let-mv',
                        [[out, val], [n, i64]],
                        [call, "rt_w1d_strbuf_reserve", sb, cnt, unique],
                        [
                            'let',
                            [[p, ptr, ['i64->ptr', ['val->i64', out]]]],
                            [memcpy, ['ptr+', p, ['+', n, 19]], ['ptr+', buf, idx], cnt],
                            [store, i64, p, 3, ['+', n, cnt]],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_fbip_strbuf_push_i64",
            [[sb, val], [x, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_w1d_strbuf_push_i64", sb, x, 1]
        ]
    ].

%% Compact Wasm32 `rt_crc32c_sw` building its 4x256 slice-by-4 Castagnoli table lazily in BSS (0 B in `.data`, full speed).
% local
xa_be_wasm_diet_crc32c_routines() ->
    [
        [
            routine,
            "rt_crc32c_sw",
            [[seed, i64], [base, i64], [len, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tab, i64, ['sym-addr', "rt_wasm_crc32c_tab"]]],
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', ['sym-addr', "rt_wasm_crc32c_init"]], 0], 0],
                    [
                        'let',
                        [[i, i64, 0]],
                        [
                            while,
                            ['<', i, 256],
                            [
                                'let',
                                [[c, i64, i], [k, i64, 0]],
                                [
                                    while,
                                    ['<', k, 8],
                                    ['set!', c, ['if', ['!=', ['and', c, 1], 0], ['xor', [shr, c, 1], 2197175160], [shr, c, 1]]],
                                    ['set!', k, ['+', k, 1]]
                                ],
                                [store, i32, ['i64->ptr', tab], [shl, i, 2], [trunc, i32, c]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        ['set!', i, 0],
                        [
                            while,
                            ['<', i, 256],
                            [
                                'let*',
                                [
                                    [c0, i64, [zext, i64, [load, i32, ['i64->ptr', tab], [shl, i, 2]]]],
                                    [
                                        c1,
                                        i64,
                                        ['xor', [shr, c0, 8], [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', c0, 255], 2]]]]
                                    ],
                                    [
                                        c2,
                                        i64,
                                        ['xor', [shr, c1, 8], [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', c1, 255], 2]]]]
                                    ],
                                    [
                                        c3,
                                        i64,
                                        ['xor', [shr, c2, 8], [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', c2, 255], 2]]]]
                                    ]
                                ],
                                [store, i32, ['i64->ptr', ['+', tab, 1024]], [shl, i, 2], [trunc, i32, c1]],
                                [store, i32, ['i64->ptr', ['+', tab, 2048]], [shl, i, 2], [trunc, i32, c2]],
                                [store, i32, ['i64->ptr', ['+', tab, 3072]], [shl, i, 2], [trunc, i32, c3]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_wasm_crc32c_init"]], 0, 1]
                    ]
                ],
                [
                    'let',
                    [
                        [crc, i64, ['xor', ['and', seed, 4294967295], 4294967295]],
                        [pos, i64, 0],
                        [lim4, i64, ['-', len, 3]]
                    ],
                    [
                        while,
                        ['<', pos, lim4],
                        [
                            'let*',
                            [
                                [w, i64, ['xor', crc, [zext, i64, [load, i32, ['i64->ptr', base], pos]]]],
                                [t3, i64, [zext, i64, [load, i32, ['i64->ptr', ['+', tab, 3072]], [shl, ['and', w, 255], 2]]]],
                                [
                                    t2,
                                    i64,
                                    [zext, i64, [load, i32, ['i64->ptr', ['+', tab, 2048]], [shl, ['and', [shr, w, 8], 255], 2]]]
                                ],
                                [
                                    t1,
                                    i64,
                                    [zext, i64, [load, i32, ['i64->ptr', ['+', tab, 1024]], [shl, ['and', [shr, w, 16], 255], 2]]]
                                ],
                                [t0, i64, [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', [shr, w, 24], 255], 2]]]]
                            ],
                            ['set!', crc, ['xor', ['xor', t3, t2], ['xor', t1, t0]]],
                            ['set!', pos, ['+', pos, 4]]
                        ]
                    ],
                    [
                        while,
                        ['<', pos, len],
                        [
                            'let',
                            [[b, i64, [zext, i64, [load, i8, ['i64->ptr', base], pos]]]],
                            [
                                'set!',
                                crc,
                                [
                                    'xor',
                                    [shr, crc, 8],
                                    [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', ['xor', crc, b], 255], 2]]]
                                ]
                            ],
                            ['set!', pos, ['+', pos, 1]]
                        ]
                    ],
                    [ret, ['xor', ['and', crc, 4294967295], 4294967295]]
                ]
            ]
        ]
    ].

%% Compact Wasm32 `rt_b_error` formatting multi-argument user errors without native actor/JIT sandbox hooks.
% local
xa_be_wasm_diet_error_routines() ->
    [
        [
            routine,
            "rt_b_error",
            [[argc, i64], [argv, ptr]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            [
                'let',
                [[av, i64, ['ptr->i64', argv]], [i, i64, 0]],
                ['call-void', "rt_restore_heap_regs"],
                ['call-void', "rt_write_cstr", 2, [data, "rt_d_err_pfx"]],
                ['if', ['<=', argc, 0], ['call-void', "rt_write_cstr", 2, [data, "rt_d_msg_error"]]],
                [
                    while,
                    ['<', i, argc],
                    ['if', ['>', i, 0], ['call-void', "rt_write_cstr", 2, [data, "rt_d_sp"]]],
                    [
                        'let*',
                        [
                            [a, val, [loadx, val, ['i64->ptr', av], i, 8, 0]],
                            [s, val, ['if', ['==', ['and', ['val->i64', a], 7], 2], a, [call, "rt_b_format_sexp", a]]]
                        ],
                        ['call-void', "rt_write_cstr", 2, s]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                ['call-void', "rt_write_cstr", 2, [data, "rt_d_nl"]],
                ['sys-void', exit_group, 1],
                [ret]
            ]
        ]
    ].

%% Compact Wasm32 `rt_w1d_has_nan` (returns 0 when no float subtypes exist; DAG/cycle-safe compact scan otherwise).
% local
xa_be_wasm_diet_has_nan_routines(HasFlt) ->
    case (not al_truthy(HasFlt)) of
        true ->
            [
                [routine, "rt_w1d_has_nan", [[root_w, i64]], '->', [i64], [attrs, noguard], [ret, 0]],
                [routine, "rt_w1d_eq_self_fast", [[w, i64]], '->', [i64], [attrs, noguard], [ret, 1]]
            ];
        false ->
            [
                [
                    routine,
                    "rt_wasm_nan_vis",
                    [[w, i64], [st, ptr]],
                    '->',
                    [i64],
                    [attrs, noguard],
                    [
                        'let*',
                        [[vp, i64, [load, i64, st, 0]], [vc, i64, [load, i64, st, 8]], [vl, i64, [load, i64, st, 16]]],
                        [
                            'if',
                            ['>=', ['+', vl, vl], vc],
                            [
                                'let*',
                                [
                                    [nc, i64, ['if', ['==', vc, 64], 512, [shl, vc, 1]]],
                                    [nv, i64, [sys, mmap, 0, [shl, nc, 3], 3, 34, -1, 0]]
                                ],
                                ['if', ['or', ['<=', nv, 0], ['u>', nv, -4096]], [ret, -1]],
                                [
                                    'let',
                                    [[j, i64, 0], [nm, i64, ['-', nc, 1]]],
                                    [
                                        while,
                                        ['<', j, vc],
                                        [
                                            'let',
                                            [[k, i64, [loadx, i64, ['i64->ptr', vp], j, 8, 0]]],
                                            [
                                                'if',
                                                ['!=', k, 0],
                                                [
                                                    'let',
                                                    [[sl, i64, ['and', ['*', [shr, k, 3], -7046029254386353131], nm]]],
                                                    [
                                                        while,
                                                        ['!=', [loadx, i64, ['i64->ptr', nv], sl, 8, 0], 0],
                                                        ['set!', sl, ['and', ['+', sl, 1], nm]]
                                                    ],
                                                    [storex, i64, ['i64->ptr', nv], sl, 8, 0, k]
                                                ]
                                            ]
                                        ],
                                        ['set!', j, ['+', j, 1]]
                                    ]
                                ],
                                ['if', ['!=', vc, 64], ['sys-void', munmap, vp, [shl, vc, 3]]],
                                ['set!', vp, nv],
                                ['set!', vc, nc],
                                [store, i64, st, 0, vp],
                                [store, i64, st, 8, vc]
                            ]
                        ],
                        [
                            'let*',
                            [[msk, i64, ['-', vc, 1]], [sl, i64, ['and', ['*', [shr, w, 3], -7046029254386353131], msk]]],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    'let',
                                    [[e, i64, [loadx, i64, ['i64->ptr', vp], sl, 8, 0]]],
                                    ['if', ['==', e, w], [ret, 1]],
                                    [
                                        'if',
                                        ['==', e, 0],
                                        [progn, [storex, i64, ['i64->ptr', vp], sl, 8, 0, w], [store, i64, st, 16, ['+', vl, 1]], [ret, 0]]
                                    ],
                                    ['set!', sl, ['and', ['+', sl, 1], msk]]
                                ]
                            ],
                            [ret, 0]
                        ]
                    ]
                ],
                [
                    routine,
                    "rt_wasm_nan_push",
                    [[w, i64], [st, ptr]],
                    '->',
                    [i64],
                    [attrs, noguard],
                    [
                        'let',
                        [[tg, i64, ['and', w, 7]]],
                        ['if', ['and', ['!=', tg, 1], ['!=', tg, 5]], [ret, 0]],
                        [
                            'let',
                            [[sp, i64, [load, i64, st, 24]], [sc, i64, [load, i64, st, 32]], [sl, i64, [load, i64, st, 40]]],
                            [
                                'if',
                                ['>=', sl, sc],
                                [
                                    'let*',
                                    [
                                        [nc, i64, ['if', ['==', sc, 64], 512, [shl, sc, 1]]],
                                        [ns, i64, [sys, mmap, 0, [shl, nc, 3], 3, 34, -1, 0]]
                                    ],
                                    ['if', ['or', ['<=', ns, 0], ['u>', ns, -4096]], [ret, 1]],
                                    [memcpy, ['i64->ptr', ns], ['i64->ptr', sp], [shl, sl, 3]],
                                    ['if', ['!=', sc, 64], ['sys-void', munmap, sp, [shl, sc, 3]]],
                                    ['set!', sp, ns],
                                    ['set!', sc, nc],
                                    [store, i64, st, 24, sp],
                                    [store, i64, st, 32, sc]
                                ]
                            ],
                            [storex, i64, ['i64->ptr', sp], sl, 8, 0, w],
                            [store, i64, st, 40, ['+', sl, 1]],
                            [ret, 0]
                        ]
                    ]
                ],
                [
                    routine,
                    "rt_w1d_has_nan",
                    [[root_w, i64]],
                    '->',
                    [i64],
                    [attrs, noguard],
                    [
                        'let',
                        [[tg0, i64, ['and', root_w, 7]]],
                        ['if', ['and', ['!=', tg0, 1], ['!=', tg0, 5]], [ret, 0]],
                        [
                            'let*',
                            [[vbuf, ptr, [alloca, 512]], [sbuf, ptr, [alloca, 512]], [st, ptr, [alloca, 48]], [res, i64, 0]],
                            [memset, vbuf, [trunc, i8, 0], 512],
                            [store, i64, st, 0, ['ptr->i64', vbuf]],
                            [store, i64, st, 8, 64],
                            [store, i64, st, 16, 0],
                            [store, i64, st, 24, ['ptr->i64', sbuf]],
                            [store, i64, st, 32, 64],
                            [store, i64, st, 40, 1],
                            [store, i64, sbuf, 0, root_w],
                            [
                                while,
                                ['>', [load, i64, st, 40], 0],
                                [
                                    'let*',
                                    [
                                        [sl, i64, ['-', [load, i64, st, 40], 1]],
                                        [cur, i64, [loadx, i64, ['i64->ptr', [load, i64, st, 24]], sl, 8, 0]],
                                        [tg, i64, ['and', cur, 7]]
                                    ],
                                    [store, i64, st, 40, sl],
                                    [
                                        'if',
                                        ['==', tg, 1],
                                        [
                                            'let',
                                            [[vr, i64, [call, "rt_wasm_nan_vis", cur, st]]],
                                            ['if', ['<', vr, 0], [progn, ['set!', res, 4], [break]]],
                                            [
                                                'if',
                                                ['==', vr, 0],
                                                [
                                                    'let',
                                                    [[pp, ptr, ['i64->ptr', ['-', cur, 1]]]],
                                                    [
                                                        'if',
                                                        [
                                                            'or',
                                                            ['!=', [call, "rt_wasm_nan_push", [load, i64, pp, 16], st], 0],
                                                            ['!=', [call, "rt_wasm_nan_push", [load, i64, pp, 8], st], 0]
                                                        ],
                                                        [progn, ['set!', res, 4], [break]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['==', tg, 5],
                                            [
                                                'let*',
                                                [
                                                    [op, ptr, ['i64->ptr', ['-', cur, 5]]],
                                                    [hdr, i64, [load, i64, op, 0]],
                                                    [sub, i64, ['and', hdr, 248]]
                                                ],
                                                [
                                                    'if',
                                                    ['==', sub, 216],
                                                    [
                                                        'let',
                                                        [[fv, f64, [load, f64, op, 8]]],
                                                        ['if', ['not', ['f-ord', fv, fv]], [progn, ['set!', res, 1], [break]]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['or', ['==', sub, 56], ['==', sub, 88], ['==', sub, 120]],
                                                        [
                                                            'let',
                                                            [[vr, i64, [call, "rt_wasm_nan_vis", cur, st]]],
                                                            ['if', ['<', vr, 0], [progn, ['set!', res, 4], [break]]],
                                                            [
                                                                'if',
                                                                ['==', vr, 0],
                                                                [
                                                                    'let',
                                                                    [
                                                                        [n, i64, ['if', ['==', sub, 120], [shr, ['-', [shr, hdr, 8], 16], 3], [load, i64, op, 8]]],
                                                                        [k, i64, 0]
                                                                    ],
                                                                    [
                                                                        'if',
                                                                        ['and', ['==', sub, 120], ['!=', [call, "rt_wasm_nan_push", [load, i64, op, 8], st], 0]],
                                                                        [progn, ['set!', res, 4], [break]]
                                                                    ],
                                                                    [
                                                                        while,
                                                                        ['<', k, n],
                                                                        [
                                                                            'let',
                                                                            [
                                                                                [
                                                                                    fv,
                                                                                    f64,
                                                                                    ['if', ['==', sub, 88], ['f32->f64', [loadx, f32, op, k, 4, 16]], [loadx, f64, op, k, 8, 16]]
                                                                                ]
                                                                            ],
                                                                            ['if', ['not', ['f-ord', fv, fv]], [progn, ['set!', res, 1], [break]]]
                                                                        ],
                                                                        ['set!', k, ['+', k, 1]]
                                                                    ],
                                                                    ['if', ['!=', res, 0], [break]]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            'if',
                                                            ['==', sub, 168],
                                                            [
                                                                'let',
                                                                [[rh, i64, [load, i64, op, 16]]],
                                                                [
                                                                    'if',
                                                                    ['and', ['>', [load, i64, op, 8], 0], ['!=', rh, 7]],
                                                                    ['if', ['!=', [call, "rt_wasm_nan_push", rh, st], 0], [progn, ['set!', res, 4], [break]]]
                                                                ]
                                                            ],
                                                            [
                                                                'if',
                                                                ['or', ['==', sub, 104], ['==', sub, 232]],
                                                                [
                                                                    'let',
                                                                    [[vr, i64, [call, "rt_wasm_nan_vis", cur, st]]],
                                                                    ['if', ['<', vr, 0], [progn, ['set!', res, 4], [break]]],
                                                                    [
                                                                        'if',
                                                                        ['==', vr, 0],
                                                                        [
                                                                            'let',
                                                                            [
                                                                                [n, i64, ['if', ['==', sub, 104], [load, i64, op, 8], [shr, ['-', [shr, hdr, 8], 16], 3]]],
                                                                                [k, i64, 0]
                                                                            ],
                                                                            [
                                                                                while,
                                                                                ['<', k, n],
                                                                                [
                                                                                    'if',
                                                                                    ['!=', [call, "rt_wasm_nan_push", [loadx, i64, op, k, 8, 16], st], 0],
                                                                                    [progn, ['set!', res, 4], [break]]
                                                                                ],
                                                                                ['set!', k, ['+', k, 1]]
                                                                            ],
                                                                            ['if', ['!=', res, 0], [break]]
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
                                'if',
                                ['!=', [load, i64, st, 8], 64],
                                ['sys-void', munmap, [load, i64, st, 0], [shl, [load, i64, st, 8], 3]]
                            ],
                            [
                                'if',
                                ['!=', [load, i64, st, 32], 64],
                                ['sys-void', munmap, [load, i64, st, 24], [shl, [load, i64, st, 32], 3]]
                            ],
                            ['if', ['==', res, 4], [progn, ['call-void', "rt_gc_oom"], [ret, 0]]],
                            [ret, res]
                        ]
                    ]
                ],
                [
                    routine,
                    "rt_w1d_eq_self_fast",
                    [[w, i64]],
                    '->',
                    [i64],
                    [attrs, noguard],
                    [
                        'let',
                        [[tg, i64, ['and', w, 7]]],
                        ['if', ['and', ['!=', tg, 1], ['!=', tg, 5]], [ret, 1]],
                        [ret, ['if', ['==', [call, "rt_w1d_has_nan", w], 0], 1, 0]]
                    ]
                ]
            ]
    end.

%% Subtype-pruned `rt_b_put` omitting unreachable typed-vector / map arms proven unconstructible in `caps`.
% local
xa_be_wasm_diet_put_routine(Caps, RtSet) ->
    A0 = case (al_truthy(maps:get("has-u8v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_u8_vec_set", RtSet, nil)))) of
        true -> [['if', ['==', sub, 248], [tailcall, "rt_b_u8_vec_set", col, k, v]]];
        false -> nil
    end,
    A1 = case (al_truthy(maps:get("has-i32v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_i32_vec_set", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 184], [tailcall, "rt_b_i32_vec_set", col, k, v]], A0);
        false -> A0
    end,
    A2 = case (al_truthy(maps:get("has-f32v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_f32_vec_set", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 88], [tailcall, "rt_b_f32_vec_set", col, k, v]], A1);
        false -> A1
    end,
    A3 = case (al_truthy(maps:get("has-f64v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_f64_vec_set", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 56], [tailcall, "rt_b_f64_vec_set", col, k, v]], A2);
        false -> A2
    end,
    A4 = case (al_truthy(maps:get("has-i64v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_i64_vec_set", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 136], [tailcall, "rt_b_i64_vec_set", col, k, v]], A3);
        false -> A3
    end,
    A5 = case ((al_truthy(maps:get("has-vec", Caps, nil)) orelse
            al_truthy(maps:get("has-f64s", Caps, nil)) orelse
            al_truthy(maps:get("has-i64s", Caps, nil))) andalso
        (not al_null(maps:get("rt_b_vec_set", RtSet, nil)))) of
        true ->
            al_cons([
    'if',
    ['or', ['==', sub, 104], ['==', sub, 120], ['==', sub, 152]],
    [tailcall, "rt_b_vec_set", col, k, v]
], A4);
        false -> A4
    end,
    A6 = case (al_truthy(maps:get("has-map", Caps, nil)) andalso
        (not al_null(maps:get("rt_w1d_map_put_unchecked", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 168], [tailcall, "rt_w1d_map_put_unchecked", col, k, v]], A5);
        false -> A5
    end,
    [
        routine,
        "rt_b_put",
        [[col, val], [k, val], [v, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [[w, i64, ['val->i64', col]], [tg, i64, ['and', w, 7]]],
            case (A6 =:= nil orelse A6 =:= []) of
                true -> ['set!', tg, tg];
                false ->
                    [
                        'if',
                        ['==', tg, 5],
                        ['let' | al_cons([[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]], A6)]
                    ]
            end,
            [tailcall, "rt_w1d_err_expects_val", [data, "rt_d_ef_put"], w]
        ]
    ].

%% Subtype-pruned `rt_b_at` omitting unreachable typed-vector / slice / raw-struct arms proven unconstructible in `caps`.
% local
xa_be_wasm_diet_at_routine(Caps, RtSet) ->
    A0 = case (al_truthy(maps:get("has-u8v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_u8_vec_ref", RtSet, nil)))) of
        true -> [['if', ['==', sub, 248], [tailcall, "rt_b_u8_vec_ref", col, idx]]];
        false -> nil
    end,
    A1 = case (al_truthy(maps:get("has-i32v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_i32_vec_ref", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 184], [tailcall, "rt_b_i32_vec_ref", col, idx]], A0);
        false -> A0
    end,
    A2 = case (al_truthy(maps:get("has-f32v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_f32_vec_ref", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 88], [tailcall, "rt_b_f32_vec_ref", col, idx]], A1);
        false -> A1
    end,
    A3 = case (al_truthy(maps:get("has-f64v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_f64_vec_ref", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 56], [tailcall, "rt_b_f64_vec_ref", col, idx]], A2);
        false -> A2
    end,
    A4 = case (al_truthy(maps:get("has-i64v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_i64_vec_ref", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 136], [tailcall, "rt_b_i64_vec_ref", col, idx]], A3);
        false -> A3
    end,
    A5 = case (al_truthy(maps:get("has-slice", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_slice_ref", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 200], [tailcall, "rt_b_slice_ref", col, idx]], A4);
        false -> A4
    end,
    A6 = case (al_truthy(maps:get("has-i64s", Caps, nil)) andalso
        (not al_null(maps:get("rt_w1d_raws_at", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 152], [tailcall, "rt_w1d_raws_at", col, idx, 1]], A5);
        false -> A5
    end,
    A7 = case (al_truthy(maps:get("has-f64s", Caps, nil)) andalso
        (not al_null(maps:get("rt_w1d_raws_at", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 120], [tailcall, "rt_w1d_raws_at", col, idx, 0]], A6);
        false -> A6
    end,
    A8 = case (al_truthy(maps:get("has-vec", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_vec_ref", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 104], [tailcall, "rt_b_vec_ref", col, idx]], A7);
        false -> A7
    end,
    [
        routine,
        "rt_b_at",
        [[col, val], [idx, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [[w, i64, ['val->i64', col]], [tg, i64, ['and', w, 7]]],
            ['if', ['==', tg, 2], [tailcall, "rt_b_char_code_at", col, idx]],
            ['if', ['or', ['==', tg, 1], ['==', w, 7]], [tailcall, "rt_b_nth", idx, col]],
            case (A8 =:= nil orelse A8 =:= []) of
                true -> ['set!', tg, tg];
                false ->
                    [
                        'if',
                        ['==', tg, 5],
                        ['let' | al_cons([[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]], A8)]
                    ]
            end,
            [tailcall, "rt_w1d_err_expects_val", [data, "rt_d_ef_at"], w]
        ]
    ].

%% Subtype-pruned `rt_b_str` omitting `rt_b_f64_to_str` and `rt_b_slice_to_string` when unconstructible.
% local
xa_be_wasm_diet_str_routine(Caps, RtSet) ->
    A0 = case (al_truthy(maps:get("has-f64", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_f64_to_str", RtSet, nil)))) of
        true -> [['if', ['==', sub, 216], [tailcall, "rt_b_f64_to_str", x]]];
        false -> nil
    end,
    A1 = case (al_truthy(maps:get("has-slice", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_slice_to_string", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 200], [tailcall, "rt_b_slice_to_string", x]], A0);
        false -> A0
    end,
    [
        routine,
        "rt_b_str",
        [[x, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
            ['if', ['==', tg, 2], [ret, x]],
            ['if', ['or', ['==', tg, 0], ['==', tg, 6]], [tailcall, "rt_b_number_to_string", x]],
            ['if', ['or', ['==', tg, 3], ['==', w, 7]], [tailcall, "rt_b_symbol_to_string", x]],
            case (A1 =:= nil orelse A1 =:= []) of
                true -> ['set!', tg, tg];
                false ->
                    [
                        'if',
                        ['==', tg, 5],
                        ['let' | al_cons([[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]], A1)]
                    ]
            end,
            [tailcall, "rt_b_format_sexp", x]
        ]
    ].

%% Subtype-pruned `rt_w1d_fmt_inner` omitting unreachable float, symbol, slice, typed-vec, map, pid, and vec arms.
% local
xa_be_wasm_diet_fmt_inner_routine(Caps, RtSet) ->
    Noop = ['set!', sub, sub],
    F64Arm = case (al_truthy(maps:get("has-f64", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_f64_to_str", RtSet, nil)))) of
        true -> ['if', ['==', sub, 216], [ret, ['call-rt', "rt_b_f64_to_str", x]]];
        false -> Noop
    end,
    SymArm = case al_truthy(maps:get("uses-syms", Caps, nil)) of
        true -> ['if', ['==', tg, 3], [tailcall, "rt_w1d_fmt_sym", x]];
        false -> ['set!', tg, tg]
    end,
    SlcArm = case al_truthy(maps:get("has-slice", Caps, nil)) of
        true -> ['if', ['==', sub, 200], [tailcall, "rt_w1d_quote_bytes", x, 1]];
        false -> Noop
    end,
    MapArm = case al_truthy(maps:get("has-map", Caps, nil)) of
        true ->
            [
                'if',
                ['==', sub, 168],
                [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_map_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
            ];
        false -> Noop
    end,
    I64vArm = case al_truthy(maps:get("has-i64v", Caps, nil)) of
        true ->
            [
                'if',
                ['==', sub, 136],
                [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_i64v_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
            ];
        false -> Noop
    end,
    F64vArm = case al_truthy(maps:get("has-f64v", Caps, nil)) of
        true ->
            [
                'if',
                ['==', sub, 56],
                [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_f64v_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
            ];
        false -> Noop
    end,
    F32vArm = case al_truthy(maps:get("has-f32v", Caps, nil)) of
        true ->
            [
                'if',
                ['==', sub, 88],
                [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_f32v_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
            ];
        false -> Noop
    end,
    I32vArm = case al_truthy(maps:get("has-i32v", Caps, nil)) of
        true ->
            [
                'if',
                ['==', sub, 184],
                [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_i32v_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
            ];
        false -> Noop
    end,
    U8vArm = case al_truthy(maps:get("has-u8v", Caps, nil)) of
        true ->
            [
                'if',
                ['==', sub, 248],
                [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_u8v_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
            ];
        false -> Noop
    end,
    PidArm = case al_truthy(maps:get("has-pid", Caps, nil)) of
        true ->
            [
                'if',
                ['==', sub, 72],
                [
                    'let*',
                    [
                        [pv, i64, [load, i64, ['i64->ptr', op_i], 8]],
                        [ns, val, [call, "rt_w1d_u64_to_str", [shr, pv, 32]]],
                        [ls, val, [call, "rt_w1d_u64_to_str", ['and', pv, 4294967295]]],
                        [s1, val, [call, "rt_str_append2", [data, "rt_d_fmt_pid_pfx"], ns]],
                        [s2, val, [call, "rt_str_append2", s1, [data, "rt_d_fmt_dotch"]]],
                        [s3, val, [call, "rt_str_append2", s2, ls]]
                    ],
                    [tailcall, "rt_str_append2", s3, [data, "rt_d_fmt_gt"]]
                ]
            ];
        false -> Noop
    end,
    VecArm = case al_truthy(maps:get("has-vec", Caps, nil)) of
        true ->
            [
                'if',
                ['==', sub, 104],
                [
                    'let',
                    [
                        [n, i64, [load, i64, ['i64->ptr', op_i], 8]],
                        [rchunks, val, [call, "rt_b_cons", [data, "rt_d_vec_open"], [nil]]],
                        [tot, i64, 2],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<', i, n],
                        [
                            'if',
                            ['>', i, 0],
                            [
                                progn,
                                ['set!', rchunks, [call, "rt_b_cons", [data, "rt_d_sp"], rchunks]],
                                ['set!', tot, ['+', tot, 1]]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', x], 5]], i, 8, 16]],
                                [es, val, [call, "rt_b_format_sexp", el]]
                            ],
                            ['set!', rchunks, [call, "rt_b_cons", es, rchunks]],
                            ['set!', tot, ['+', tot, [load, i64, ['i64->ptr', ['-', ['val->i64', es], 2]], 8]]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    ['set!', rchunks, [call, "rt_b_cons", [data, "rt_d_rparen"], rchunks]],
                    [tailcall, "rt_w1d_join_rev_chunks", rchunks, ['+', tot, 1]]
                ]
            ];
        false -> Noop
    end,
    RawsArm = case ((al_truthy(maps:get("has-f64s", Caps, nil)) orelse al_truthy(maps:get("has-i64s", Caps, nil))) andalso
        (not al_null(maps:get("rt_w1d_i64_to_val", RtSet, nil)))) of
        true ->
            [
                'if',
                ['or', ['==', sub, 120], ['==', sub, 152]],
                [
                    'let',
                    [
                        [n, i64, [shr, ['-', [shr, hdr, 8], 8], 3]],
                        [rchunks, val, [call, "rt_b_cons", [data, "rt_d_vec_open"], [nil]]],
                        [tot, i64, 2],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<', i, n],
                        [
                            'if',
                            ['>', i, 0],
                            [
                                progn,
                                ['set!', rchunks, [call, "rt_b_cons", [data, "rt_d_sp"], rchunks]],
                                ['set!', tot, ['+', tot, 1]]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [oc, i64, ['-', ['val->i64', x], 5]],
                                [
                                    el,
                                    val,
                                    [
                                        'if',
                                        ['==', i, 0],
                                        [load, val, ['i64->ptr', oc], 8],
                                        case (al_truthy(maps:get("has-f64s", Caps, nil)) andalso
                                            (not al_null(maps:get("rt_f64_box", RtSet, nil)))) of
                                            true ->
                                                [
                                                    'if',
                                                    ['==', sub, 120],
                                                    [call, "rt_f64_box", [loadx, f64, ['i64->ptr', oc], i, 8, 8]],
                                                    [call, "rt_w1d_i64_to_val", [loadx, i64, ['i64->ptr', oc], i, 8, 8]]
                                                ];
                                            false -> [call, "rt_w1d_i64_to_val", [loadx, i64, ['i64->ptr', oc], i, 8, 8]]
                                        end
                                    ]
                                ],
                                [es, val, [call, "rt_b_format_sexp", el]]
                            ],
                            ['set!', rchunks, [call, "rt_b_cons", es, rchunks]],
                            ['set!', tot, ['+', tot, [load, i64, ['i64->ptr', ['-', ['val->i64', es], 2]], 8]]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    ['set!', rchunks, [call, "rt_b_cons", [data, "rt_d_rparen"], rchunks]],
                    [tailcall, "rt_w1d_join_rev_chunks", rchunks, ['+', tot, 1]]
                ]
            ];
        false -> Noop
    end,
    [
        routine,
        "rt_w1d_fmt_inner",
        [[x, val]],
        '->',
        [val],
        [
            'let*',
            [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
            ['if', ['==', w, 7], [ret, [data, "rt_d_nil"]]],
            ['if', ['==', w, ['val->i64', ['$alien:sym:true']]], [ret, [data, "rt_d_t"]]],
            ['if', ['or', ['==', tg, 0], ['==', tg, 6]], [tailcall, "rt_b_number_to_string", x]],
            ['if', ['==', tg, 2], [tailcall, "rt_w1d_quote_bytes", x, 0]],
            SymArm,
            ['if', ['==', tg, 4], [ret, [data, "rt_d_clo_str"]]],
            ['if', ['==', tg, 1], [tailcall, "rt_w1d_fmt_list", x]],
            [
                'if',
                ['==', tg, 5],
                [
                    'let*',
                    [
                        [op_i, i64, ['-', w, 5]],
                        [hdr, i64, [load, i64, ['i64->ptr', op_i], 0]],
                        [sub, i64, ['and', hdr, 248]]
                    ],
                    F64Arm,
                    SlcArm,
                    MapArm,
                    I64vArm,
                    F64vArm,
                    F32vArm,
                    I32vArm,
                    U8vArm,
                    ['if', ['==', sub, 176], [ret, [data, "rt_d_fmt_fut"]]],
                    PidArm,
                    VecArm,
                    RawsArm
                ]
            ],
            [ret, [data, "rt_d_obj_str"]]
        ]
    ].

%% Build one zero-float stub routine `(a val) (b val) -> val` raising `rt_err_not_num`.
% local
xa_be_wasm_diet_no_f64_one(Nm) ->
    [
        routine,
        Nm,
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        ['call-void', "rt_err_not_num"],
        [ret, [nil]]
    ].

%% Zero-float stubs for `rt_b_f64_{add,sub,mul,div}` when `has-f64` is provably false.
% local
xa_be_wasm_diet_no_f64_arith(RtSet) ->
    R0 = case (not al_null(maps:get("rt_b_f64_div", RtSet, nil))) of
        true -> [xa_be_wasm_diet_no_f64_one("rt_b_f64_div")];
        false -> nil
    end,
    R1 = case (not al_null(maps:get("rt_b_f64_mul", RtSet, nil))) of
        true -> al_cons(xa_be_wasm_diet_no_f64_one("rt_b_f64_mul"), R0);
        false -> R0
    end,
    R2 = case (not al_null(maps:get("rt_b_f64_sub", RtSet, nil))) of
        true -> al_cons(xa_be_wasm_diet_no_f64_one("rt_b_f64_sub"), R1);
        false -> R1
    end,
    case (not al_null(maps:get("rt_b_f64_add", RtSet, nil))) of
        true -> al_cons(xa_be_wasm_diet_no_f64_one("rt_b_f64_add"), R2);
        false -> R2
    end.

%% Compact HAMT map entrypoints delegating to the generic `rt_w1d_map_put_slow` / `rt_w1d_map_find_slow` routines,
%% dropping ~16 KiB of duplicated 2-level unrolled native-x64 HAMT specializations while keeping exact semantics.
% local
xa_be_wasm_diet_hamt_routines(RtSet) ->
    HasErr = (not al_null(maps:get("rt_w1d_err_not_map_val", RtSet, nil))),
    P0 = case (al_truthy(HasErr) andalso (not al_null(maps:get("rt_w1d_map_put_slow", RtSet, nil)))) of
        true ->
            [
                [
                    routine,
                    "rt_w1d_map_put_unchecked",
                    [[m, val], [k, val], [v, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [tailcall, "rt_w1d_map_put_slow", m, k, v]
                ],
                [
                    routine,
                    "rt_b_map_put",
                    [[m, val], [k, val], [v, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [
                        'let',
                        [[w, i64, ['val->i64', m]]],
                        [
                            'if',
                            [
                                'or',
                                ['!=', ['and', w, 7], 5],
                                ['!=', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 168]
                            ],
                            [tailcall, "rt_w1d_err_not_map_val"]
                        ],
                        [tailcall, "rt_w1d_map_put_slow", m, k, v]
                    ]
                ],
                [
                    routine,
                    "rt_fbip_map_put",
                    [[m, val], [k, val], [v, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [tailcall, "rt_b_map_put", m, k, v]
                ]
            ];
        false -> nil
    end,
    G0 = case (al_truthy(HasErr) andalso (not al_null(maps:get("rt_w1d_map_find_slow", RtSet, nil)))) of
        true ->
            [
                [
                    routine,
                    "rt_b_map_get_raw",
                    [[m, val], [k, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [
                        'let',
                        [[r, val, [load, val, ['i64->ptr', ['val->i64', m]], 11]]],
                        ['if', ['==', ['val->i64', r], 7], [ret, [nil]]],
                        [tailcall, "rt_w1d_map_find_slow", r, k, 1]
                    ]
                ],
                [
                    routine,
                    "rt_b_map_has_raw",
                    [[m, val], [k, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [
                        'let',
                        [[r, val, [load, val, ['i64->ptr', ['val->i64', m]], 11]]],
                        ['if', ['==', ['val->i64', r], 7], [ret, [nil]]],
                        [tailcall, "rt_w1d_map_find_slow", r, k, 2]
                    ]
                ],
                [
                    routine,
                    "rt_b_map_get",
                    [[m, val], [k, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [
                        'let',
                        [[w, i64, ['val->i64', m]]],
                        [
                            'if',
                            ['or', ['!=', ['and', w, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', w], -5], 248], 168]],
                            [tailcall, "rt_w1d_err_not_map_val"]
                        ],
                        [tailcall, "rt_b_map_get_raw", m, k]
                    ]
                ],
                [
                    routine,
                    "rt_b_map_has",
                    [[m, val], [k, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [
                        'let',
                        [[w, i64, ['val->i64', m]]],
                        [
                            'if',
                            ['or', ['!=', ['and', w, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', w], -5], 248], 168]],
                            [tailcall, "rt_w1d_err_not_map_val"]
                        ],
                        [tailcall, "rt_b_map_has_raw", m, k]
                    ]
                ]
            ];
        false -> nil
    end,
    xa_append_fast(P0, G0).

%% Assemble all compact Wasm32 runtime overrides for raw-level overlay (pruned by closed-world `caps`).
% local
xa_be_wasm_rt_diet_overrides_for(Caps, RtSet, CompactP) ->
    UsesSyms = (not al_null(maps:get("uses-syms", Caps, nil))),
    UsesHeap = (not al_null(maps:get("uses-heap", Caps, nil))),
    HasBig = (not al_null(maps:get("has-big", Caps, nil))),
    HasFlt = ((not al_null(maps:get("has-f64", Caps, nil))) orelse
        (not al_null(maps:get("has-f64v", Caps, nil))) orelse
        (not al_null(maps:get("has-f32v", Caps, nil))) orelse
        (not al_null(maps:get("has-f64s", Caps, nil)))),
    R0 = [[routine, "rt_restore_heap_regs", nil, '->', nil, [attrs, noguard], [ret]] | al_cons(xa_be_wasm_diet_init_tc_routine(UsesSyms, UsesHeap), xa_append_fast(
    xa_be_wasm_diet_gc_hooks(UsesSyms, RtSet),
    xa_append_fast(xa_be_wasm_diet_hamt_routines(RtSet), xa_be_wasm_diet_sym_routines(true))
))],
    R1 = case al_truthy(HasFlt) of
        true -> R0;
        false -> xa_append_fast(xa_be_wasm_diet_no_f64_arith(RtSet), R0)
    end,
    R2 = al_cons([
    routine,
    "rt_f64_parse_fast_raw",
    [[s, val], [slen, i64]],
    '->',
    [val],
    [attrs, noguard],
    [tailcall, "rt_w1n_f64_parse_general", s, slen]
], R1),
    R3 = xa_append_fast(
        xa_be_wasm_diet_fmt_num_routines(HasBig, CompactP),
        xa_append_fast(
            xa_be_wasm_diet_strbuf_i64_routines(),
            xa_append_fast(
                xa_be_wasm_diet_crc32c_routines(),
                xa_append_fast(
                    xa_be_wasm_diet_error_routines(),
                    xa_append_fast(xa_be_wasm_diet_has_nan_routines(HasFlt), R2)
                )
            )
        )
    ),
    [xa_be_wasm_diet_put_routine(Caps, RtSet) | [xa_be_wasm_diet_at_routine(Caps, RtSet) | [xa_be_wasm_diet_str_routine(Caps, RtSet) | al_cons(xa_be_wasm_diet_fmt_inner_routine(Caps, RtSet), R3)]]].

%% True when `nm` is a generic arithmetic/formatting dispatcher whose `rt_f64_box` edge only runs if an f64 already exists.
% local
xa_be_wasm_generic_f64_hub_p(Nm) ->
    xa_be_wasm_str_case(
        Nm,
        (("rt_add2")("rt_sub2", "rt_mul2", "rt_div2", "rt_mod2", "rt_w1n_add_slow", "rt_w1n_sub_slow", "rt_w1n_mul_slow", "rt_b_f64_add", "rt_b_f64_sub", "rt_b_f64_mul", "rt_b_f64_div", "rt_w1n_f64_add_slow", "rt_w1n_f64_sub_slow", "rt_w1n_f64_mul_slow", "rt_w1n_f64_div_slow", "rt_w1d_raws_at", "rt_w1d_fmt_inner", "rt_f64_box", "rt_w1d_f64_box", "rt_ffi_box_f64", "rt_b_f64_vec_ref", "rt_b_f32_vec_ref", "rt_vec_ref_raw"))(true),
        else_(nil)
    ).

%% True when any non-hub surviving raw routine in `ks` calls `rt_f64_box` or `rt_w1d_f64_box`.
% local
xa_be_wasm_raw_has_f64_prod_p(Ks, BodyM, Td, BcloTbl) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false ->
            Nm = al_car(Ks),
            Bh = case al_truthy(xa_be_wasm_generic_f64_hub_p(Nm)) of
                true -> nil;
                false -> xa_sb_get(Nm, BodyM)
            end,
            Refs = case (Bh =:= nil orelse Bh =:= []) of
                true -> nil;
                false -> xa_air_rt_raw_scan_body(al_cdr(Bh), Td, BcloTbl, nil)
            end,
            case (al_truthy(xa_air_v_in_list_p("rt_f64_box", Refs)) orelse
                al_truthy(xa_air_v_in_list_p("rt_w1d_f64_box", Refs))) of
                true -> true;
                false -> xa_be_wasm_raw_has_f64_prod_p(al_cdr(Ks), BodyM, Td, BcloTbl)
            end
    end.

%% True when any routine name in `names` is retained in shaken runtime set `rt-set`.
% local
xa_be_wasm_rt_any_p(Names, RtSet) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false -> case (not al_null(maps:get(al_car(Names), RtSet, nil))) of
            true -> true;
            false -> xa_be_wasm_rt_any_p(al_cdr(Names), RtSet)
        end
    end.

%% Set capability key `k` in `m` when already set or any runtime producer in `prods` survived in `rt-set`.
% local
xa_be_wasm_cap_or_rt(M, K, Prods, RtSet) ->
    case ((not al_null(maps:get(K, M, nil))) orelse al_truthy(xa_be_wasm_rt_any_p(Prods, RtSet))) of
        true -> al_put(M, K, true);
        false -> M
    end.

%% Refine closed-world capability flags from raw shaken `visited` + `body-m` before lowering, ensuring
%% runtime-constructed BigInts, typed vectors, slices, pids, symbols, arenas, heap, and floats are never missed.
% local
xa_be_wasm_refine_caps_raw(Caps0, Visited, BodyM, Td, BcloTbl) ->
    C1 = xa_be_wasm_cap_or_rt(
        Caps0,
        "has-big",
        [
            "rt_alloc_big",
            "rt_w1n_alloc_big_raw",
            "rt_i64_to_val",
            "rt_u64_to_val",
            "rt_w1d_i64_to_val",
            "rt_big_norm",
            "rt_cstr_to_num"
        ],
        Visited
    ),
    C2 = xa_be_wasm_cap_or_rt(
        C1,
        "has-u8v",
        [
            "rt_b_u8_vec_make",
            "rt_b_u8_vec_from_list",
            "rt_w1d_u8_vec_make_slow",
            "rt_b_f64_vec_mask_filter",
            "rt_b_i32_vec_mask_range",
            "rt_b_sys_fd_read_bytes",
            "rt_ffi_read_bytes"
        ],
        Visited
    ),
    C3 = xa_be_wasm_cap_or_rt(
        C2,
        "has-i32v",
        [
            "rt_b_i32_vec_make",
            "rt_b_i32_vec_from_list",
            "rt_w1d_i32_vec_make_slow",
            "rt_b_f64_vec_filter_sel",
            "rt_b_i32_vec_filter_range",
            "rt_b_i32_vec_filter_sel",
            "rt_b_i32_vec_pack_cond",
            "rt_b_i32_vec_add"
        ],
        Visited
    ),
    C4 = xa_be_wasm_cap_or_rt(
        C3,
        "has-i64v",
        [
            "rt_b_i64_vec_make",
            "rt_b_i64_vec_from_list",
            "rt_w1d_i64_vec_make_slow",
            "rt_b_i32_vec_hist",
            "rt_b_i64_vec_radix_part8",
            "rt_ffi_read_i64_vec"
        ],
        Visited
    ),
    C5 = xa_be_wasm_cap_or_rt(
        C4,
        "has-f32v",
        [
            "rt_b_f32_vec_make",
            "rt_b_f32_vec_from_list",
            "rt_w1d_f32_vec_make_slow",
            "rt_b_f32_vec_add",
            "rt_b_f32_vec_scale"
        ],
        Visited
    ),
    C6 = xa_be_wasm_cap_or_rt(
        C5,
        "has-f64v",
        [
            "rt_b_f64_vec_make",
            "rt_b_f64_vec_from_list",
            "rt_w1d_f64_vec_make_slow",
            "rt_b_i64_vec_hash_sum",
            "rt_b_i64_vec_radix_part8",
            "rt_ffi_read_f64_vec",
            "rt_b_fd_mmap_read_f64_vec"
        ],
        Visited
    ),
    C7 = xa_be_wasm_cap_or_rt(C6, "has-slice", ["rt_b_slice", "rt_w1d_slice_alloc_slow"], Visited),
    C7b = xa_be_wasm_cap_or_rt(C7, "has-pid", ["rt_b_spawn", "rt_b_self", "rt_b_make_pid"], Visited),
    C8 = xa_be_wasm_cap_or_rt(
        C7b,
        "uses-syms",
        [
            "rt_intern_buf",
            "rt_intern_buf_ptr",
            "rt_b_string_to_symbol",
            "rt_str_range_to_sym",
            "rt_init_syms_wasm"
        ],
        Visited
    ),
    C9 = xa_be_wasm_cap_or_rt(
        C8,
        "uses-arena",
        ["rt_arena_enter", "rt_arena_exit", "rt_arena_exit_mv", "rt_w2p_wasm_arena_unwind"],
        Visited
    ),
    C10 = xa_be_wasm_cap_or_rt(
        C9,
        "uses-heap",
        [
            "rt_alloc",
            "rt_alloc_slow",
            "rt_str_alloc",
            "rt_old_alloc",
            "rt_gc_run",
            "rt_b_cons",
            "rt_b_vec",
            "rt_b_map_from_pairs",
            "rt_intern_buf_ptr"
        ],
        Visited
    ),
    C11 = case al_truthy(maps:get("uses-syms", C10, nil)) of
        true -> al_put(C10, "uses-heap", true);
        false -> C10
    end,
    HasF64 = case (not al_null(maps:get("has-f64", C11, nil))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not al_null(maps:get("has-f64v", C11, nil))) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (not al_null(maps:get("has-f32v", C11, nil))) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case ((not al_null(maps:get("rt_f64_box", Visited, nil))) orelse
                                (not al_null(maps:get("rt_w1d_f64_box", Visited, nil)))) of
                                true ->
                                    xa_be_wasm_raw_has_f64_prod_p(maps:keys(Visited), BodyM, Td, BcloTbl);
                                false -> nil
                            end
                    end
            end
    end,
    case al_truthy(HasF64) of
        true -> al_put(C11, "has-f64", true);
        false -> C11
    end.

%% Overlay Alien-S routine forms `forms` onto `(list body-m alias-m sigs lbl-m form-m ovr-set)`.
% local
xa_be_wasm_overlay_forms(Forms, St, MarkOvr) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> St;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (xa_air_rt_kw_str(al_car(F)) =:= "routine")) of
                true ->
                    Hdr = xa_air_rt_parse_routine_hdr(F),
                    Nm = al_nth(0, Hdr),
                    Ps = al_nth(1, Hdr),
                    Rs = al_nth(2, Hdr),
                    Ats = al_nth(3, Hdr),
                    Bd = al_nth(4, Hdr),
                    Ar = case al_truthy(xa_air_rt_variadic_rt_p(Nm)) of
                        true -> -1;
                        false -> xa_list_len(Ps)
                    end,
                    xa_be_wasm_overlay_forms(
                        al_cdr(Forms),
                        [
                            xa_sb_put(Nm, Bd, al_nth(0, St)),
                            xa_air_rt_shake_reg_attr_aliases(Ats, Nm, xa_sb_put(Nm, Nm, al_nth(1, St))),
                            xa_sb_put(Nm, Rs, al_nth(2, St)),
                            xa_air_rt_reg_entry_aliases(Ats, Ar, xa_sb_put(Nm, [Nm, nil, Ar], al_nth(3, St))),
                            al_put(al_nth(4, St), Nm, F),
                            case al_truthy(MarkOvr) of
                                true -> al_put(al_nth(5, St), Nm, true);
                                false -> al_nth(5, St)
                            end
                        ],
                        MarkOvr
                    );
                false -> xa_be_wasm_overlay_forms(al_cdr(Forms), St, MarkOvr)
            end
    end.

%% Collect exact Wasm32 runtime roots from user AIR operands `ops` (`const-p` true only for `h.const`).
% local
xa_be_wasm_root_ops(Ops, Dm, ConstP, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Acc;
        false ->
            Op = al_car(Ops),
            Tg = xa_air_v_op_tag(Op),
            A1 = xa_air_v_op_arg1(Op),
            Acc1 = case (al_truthy(ConstP) andalso
                (Tg =:= 'imm-sym') andalso
                (not (string:lowercase(al_str(A1)) =:= "t"))) of
                true -> ["rt_init_syms_wasm" | al_cons("rt_intern_buf_ptr", Acc)];
                false -> case (al_truthy(ConstP) andalso
                    (Tg =:= 'imm-i') andalso
                    is_number(A1) andalso
                    (not is_float(A1)) andalso
                    (not al_truthy(xa_be_a64_fixnum_fits(A1)))) of
                    true -> ["rt_init_bigs_wasm" | al_cons("rt_cstr_to_num", Acc)];
                    false -> case (Tg =:= 'imm-data') of
                        true -> E = case (Dm =:= nil orelse Dm =:= []) of
                            true -> nil;
                            false -> maps:get(A1, Dm, nil)
                        end,
                        Kd = case (E =:= nil orelse E =:= []) of
                            true -> "";
                            false -> al_nth(0, E)
                        end,
                        case (Kd =:= "symbol") of
                            true -> ["rt_init_syms_wasm" | al_cons("rt_intern_buf_ptr", Acc)];
                            false -> case (Kd =:= "bigint") of
                                true -> ["rt_init_bigs_wasm" | al_cons("rt_cstr_to_num", Acc)];
                                false -> case ((Kd =:= "pair") orelse (Kd =:= "vec") orelse (Kd =:= "map")) of
                                    true -> ["rt_b_cons" | ["rt_b_vec" | ["rt_b_map_from_pairs" | ["rt_init_syms_wasm" | al_cons("rt_intern_buf_ptr", Acc)]]]];
                                    false -> Acc
                                end
                            end
                        end;
                        false -> Acc
                    end
                end
            end,
            xa_be_wasm_root_ops(al_cdr(Ops), Dm, ConstP, Acc1)
    end.

%% Collect exact Wasm32 runtime roots from user AIR instructions `i..n-1` onto `acc`.
% local
xa_be_wasm_root_insts(Insts, I, N, Dm, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            A0 = xa_be_wasm_root_ops(Args, Dm, (Op =:= "h.const"), Acc),
            A1 = case ((Op =:= "call") orelse (Op =:= "call.u") orelse (Op =:= "call.rt")) of
                true -> Cn = xa_air_v_callee_name(Args),
                case (is_list(Cn) andalso al_truthy(string_eq_at(Cn, 0, "rt_"))) of
                    true -> al_cons(Cn, A0);
                    false -> A0
                end;
                false -> case (Op =:= "l.sym.addr") of
                    true -> Sn = al_str(xa_air_v_op_arg1(al_car(Args))),
                    case al_truthy(string_eq_at(Sn, 0, "rt_")) of
                        true -> al_cons(Sn, A0);
                        false -> A0
                    end;
                    false -> case (Op =:= "l.alloc") of
                        true -> ["rt_cons_slow" | ["rt_alloc_slow" | ["rt_alloc" | al_cons("rt_gc_run", A0)]]];
                        false -> case (Op =:= "l.alloc.fill") of
                            true -> ["rt_alloc_slow" | ["rt_alloc" | ["rt_gc_run" | ["rt_wasm_alloc_fill" | al_cons("rt_rem_slot", A0)]]]];
                            false -> case (Op =:= "l.store.wb") of
                                true -> al_cons("rt_rem_slot", A0);
                                false -> case (Op =:= "h.clo.new") of
                                    true -> case (xa_list_len(Args) > 1) of
                                        true -> ["rt_alloc_clo" | ["rt_alloc_slow" | ["rt_gc_run" | al_cons("rt_err_arity_clo", A0)]]];
                                        false -> al_cons("rt_err_arity_clo", A0)
                                    end;
                                    false -> case ((Op =:= "call.clo") orelse (Op =:= "h.mv.call")) of
                                        true -> ["rt_err_notfn" | al_cons("rt_err_arity_clo", A0)];
                                        false -> case ((Op =:= "l.sdiv") orelse (Op =:= "l.udiv") orelse (Op =:= "l.srem") orelse (Op =:= "l.urem")) of
                                            true -> al_cons("rt_div_zero", A0);
                                            false -> case ((Op =:= "h.arena.enter") orelse (Op =:= "h.arena.exit")) of
                                                true -> ["rt_arena_enter" | ["rt_arena_exit" | ["rt_arena_exit_mv" | ["rt_arena_unwind_to_depth" | al_cons("rt_w2p_wasm_arena_unwind", A0)]]]];
                                                false -> case (Op =:= "l.bswap") of
                                                    true -> al_cons("rt_wasm_bswap64", A0);
                                                    false -> case (Op =:= "l.mulh") of
                                                        true -> al_cons("rt_wasm_mulh", A0);
                                                        false -> case (Op =:= "l.umulh") of
                                                            true -> al_cons("rt_wasm_umulh", A0);
                                                            false -> case (Op =:= "l.sys") of
                                                                true -> al_cons(("rt_wasm_sys_" ++ al_str(xa_air_v_op_arg1(al_car(Args)))), A0);
                                                                false -> case ((Op =:= "l.fma") orelse (Op =:= "v.fma")) of
                                                                    true -> ["rt_fma_soft_f64" | al_cons("rt_fma_soft_f32", A0)];
                                                                    false -> case ((Op =:= "l.fmsub") orelse (Op =:= "v.fmsub")) of
                                                                        true -> ["rt_fmsub_soft_f64" | al_cons("rt_fmsub_soft_f32", A0)];
                                                                        false -> case ((Op =:= "l.f16.widen") orelse (Op =:= "v.f16.widen")) of
                                                                            true -> al_cons("rt_f16_to_f32", A0);
                                                                            false -> case ((Op =:= "l.f16.narrow") orelse (Op =:= "v.f16.narrow")) of
                                                                                true -> al_cons("rt_f32_to_f16", A0);
                                                                                false -> A0
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end,
            xa_be_wasm_root_insts(Insts, al_wrap((I + 1)), N, Dm, A1)
    end.

%% Collect exact Wasm32 runtime roots across blocks `bi..nb-1` of a user function (including `unreachable` -> `rt_err_type`).
% local
xa_be_wasm_root_blks(Blks, Bi, Nb, Dm, Acc) ->
    case (Bi >= Nb) of
        true -> Acc;
        false ->
            B = xa_air_v_blk_at(Blks, Bi),
            Insts = xa_air_blk_insts(B),
            A0 = xa_be_wasm_root_insts(Insts, 0, xa_air_v_ninsts(Insts), Dm, Acc),
            Tm = xa_air_blk_term(B),
            Top = case (Tm =:= nil orelse Tm =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Tm))
            end,
            Targs = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> xa_air_term_args(Tm)
            end,
            A1 = xa_be_wasm_root_ops(Targs, Dm, nil, A0),
            Rg = case ((not (Tm =:= nil orelse Tm =:= [])) andalso
                (not al_null(xa_be_wasm_retguard(xa_air_term_attrs(Tm))))) of
                true -> ["rt_wasm_retguard" | ["rt_err_i64_val" | al_cons("rt_err_type", A1)]];
                false -> A1
            end,
            A2 = case ((Top =:= "tailcall") orelse (Top =:= "tailcall.u") orelse (Top =:= "tailcall.rt")) of
                true -> Cn = xa_air_v_callee_name(Targs),
                case (is_list(Cn) andalso al_truthy(string_eq_at(Cn, 0, "rt_"))) of
                    true -> al_cons(Cn, Rg);
                    false -> Rg
                end;
                false -> case (Top =:= "tailcall.clo") of
                    true -> ["rt_err_notfn" | al_cons("rt_err_arity_clo", Rg)];
                    false -> case (Top =:= "trap") of
                        true -> K = al_str(xa_air_v_op_arg1(al_car(Targs))),
                        al_cons(case (K =:= "user") of
    true -> "rt_b_error";
    false -> xa_air_rt_trap_label(K)
end, Rg);
                        false -> case (Top =:= "unreachable") of
                            true -> al_cons("rt_err_type", Rg);
                            false -> Rg
                        end
                    end
                end
            end,
            xa_be_wasm_root_blks(Blks, al_wrap((Bi + 1)), Nb, Dm, A2)
    end.

%% Collect exact Wasm32 runtime roots across all user functions `fns`.
% local
xa_be_wasm_root_fns(Fns, Dm, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Acc;
        false ->
            Blks = xa_air_fn_blocks(al_car(Fns)),
            xa_be_wasm_root_fns(al_cdr(Fns), Dm, xa_be_wasm_root_blks(Blks, 0, xa_air_v_nblks(Blks), Dm, Acc))
    end.

%% True when every symbol in `ks` is either in `own-alias`, a non-allocating `rt_wasm_*` stub, or a static runtime data cell.
% local
xa_be_wasm_all_fast_ok_p(Ks, OwnAlias) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false ->
            S = al_car(Ks),
            case (al_truthy(xa_sb_has_p(S, OwnAlias)) orelse
                al_truthy(string_eq_at(S, 0, "rt_wasm_")) orelse
                (S =:= "rt_semi_size") orelse
                (S =:= "rt_hash_seed") orelse
                (S =:= "rt_val_empty_str") orelse
                (S =:= "rt_str_empty") orelse
                (S =:= "rt_val_t") orelse
                (S =:= "rt_main_stk_limit")) of
                true -> xa_be_wasm_all_fast_ok_p(al_cdr(Ks), OwnAlias);
                false -> nil
            end
    end.

%% Filter routine forms in `forms` to those visited in `vis` and matching `want-ovr` membership in `ovr-set`.
% local
xa_be_wasm_pick_forms(Forms, Vis, OvrSet, WantOvr, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (xa_air_rt_kw_str(al_car(F)) =:= "routine")) of
                true ->
                    Nm = xa_air_rt_routine_name(F),
                    Keep = ((not al_null(maps:get(Nm, Vis, nil))) andalso
                        ((not al_null(maps:get(Nm, OvrSet, nil))) =:= WantOvr)),
                    xa_be_wasm_pick_forms(
                        al_cdr(Forms),
                        Vis,
                        OvrSet,
                        WantOvr,
                        case al_truthy(Keep) of
                            true -> al_cons(F, Acc);
                            false -> Acc
                        end
                    );
                false -> xa_be_wasm_pick_forms(al_cdr(Forms), Vis, OvrSet, WantOvr, Acc)
            end
    end.

%% Collect visited own/override forms from `form-m` in deterministic order `names` (deduplicated via `seen`).
% local
xa_be_wasm_pick_own(Names, Vis, FormM, Seen, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nm = al_car(Names),
            case (al_null(maps:get(Nm, Vis, nil)) orelse (not al_null(maps:get(Nm, Seen, nil)))) of
                true -> xa_be_wasm_pick_own(al_cdr(Names), Vis, FormM, Seen, Acc);
                false ->
                    F = maps:get(Nm, FormM, nil),
                    xa_be_wasm_pick_own(
                        al_cdr(Names),
                        Vis,
                        FormM,
                        al_put(Seen, Nm, true),
                        case (F =:= nil orelse F =:= []) of
                            true -> Acc;
                            false -> al_cons(F, Acc)
                        end
                    )
            end
    end.

%% True when every key in `ks` is mapped to a non-nil value in `m2`.
% local
xa_be_wasm_map_keys_in_p(Ks, M2) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false -> case al_null(maps:get(al_car(Ks), M2, nil)) of
            true -> nil;
            false -> xa_be_wasm_map_keys_in_p(al_cdr(Ks), M2)
        end
    end.

%% True when maps `m1` and `m2` contain the exact same key set (used for monotonic fixpoint convergence).
% local
xa_be_wasm_map_eq_p(M1, M2) ->
    case (al_len(M1) =:= al_len(M2)) of
        true ->
            xa_be_wasm_map_keys_in_p(maps:keys(M1), M2);
        false -> nil
    end.

%% Compute exact raw-shaking roots for one fixpoint iteration given base `roots`, current `caps`, and previous `vis`.
% local
xa_be_wasm_rt_iter_roots(Roots, Caps, Vis) ->
    W0 = case al_truthy(maps:get("uses-heap", Caps, nil)) of
        true -> xa_append_fast(["rt_gc_run", "rt_alloc_slow", "rt_rem_slot", "rt_wasm_alloc_fill"], Roots);
        false -> Roots
    end,
    W1 = case al_truthy(maps:get("uses-arena", Caps, nil)) of
        true -> xa_append_fast(["rt_arena_unwind_to_depth", "rt_w2p_wasm_arena_unwind"], W0);
        false -> W0
    end,
    W2 = case al_truthy(maps:get("uses-syms", Caps, nil)) of
        true -> ["rt_init_syms_wasm" | al_cons("rt_intern_buf_ptr", W1)];
        false -> W1
    end,
    W3 = case al_truthy(maps:get("has-big", Caps, nil)) of
        true -> ["rt_init_bigs_wasm" | al_cons("rt_cstr_to_num", W2)];
        false -> W2
    end,
    W4 = case ((not (Vis =:= nil orelse Vis =:= [])) andalso al_truthy(maps:get("rt_call_clo", Vis, nil))) of
        true -> al_cons("rt_err_notfn", W3);
        false -> W3
    end,
    case ((not (Vis =:= nil orelse Vis =:= [])) andalso al_truthy(maps:get("rt_call_clo_vec", Vis, nil))) of
        true -> ["rt_err_notfn" | ["rt_err_not_vec" | al_cons("rt_prim_oob", W4)]];
        false -> W4
    end.

%% Run monotonic capability-refinement and raw runtime shaking to a genuine fixpoint (fails closed if `rem` exhausts).
% local
xa_be_wasm_rt_fixpoint(Rem, Caps, Vis, St0, RtFullSet, OwnBase, BaseRoots, Td, BcloTbl, CompactP) ->
    Ovrs = xa_append_fast(
        OwnBase,
        xa_append_fast(
            xa_be_wasm_rt_override_routines(),
            xa_be_wasm_rt_diet_overrides_for(Caps, RtFullSet, CompactP)
        )
    ),
    St = xa_be_wasm_overlay_forms(Ovrs, St0, true),
    W = xa_be_wasm_rt_iter_roots(BaseRoots, Caps, Vis),
    VisNext = xa_air_rt_raw_worklist_indexed(W, #{}, al_nth(1, St), al_nth(0, St), Td, BcloTbl, nil),
    CapsNext = xa_be_wasm_refine_caps_raw(Caps, VisNext, al_nth(0, St), Td, BcloTbl),
    case ((not (Vis =:= nil orelse Vis =:= [])) andalso
        al_truthy(xa_be_wasm_map_eq_p(Caps, CapsNext)) andalso
        al_truthy(xa_be_wasm_map_eq_p(Vis, VisNext))) of
        true -> [CapsNext, VisNext, St];
        false -> case (Rem =< 1) of
            true -> error("xa-be-wasm: runtime capability/shaking fixpoint did not converge");
            false -> xa_be_wasm_rt_fixpoint(
                al_wrap((Rem - 1)),
                CapsNext,
                VisNext,
                St0,
                RtFullSet,
                OwnBase,
                BaseRoots,
                Td,
                BcloTbl,
                CompactP
            )
        end
    end.

%% Build Wasm32 runtime functions and data in a single pre-lowering pass with a zero-portable fast path.
%% Returns `(list rfns own-fns rt-dm rt-lbl-map rt-mod-data caps bclo-refs1)`.
xa_be_wasm_build_rt(Td, Lmod, Cmod, Dm, BcloFlbls, BcloRefs0, Exps, Exts, Caps0) ->
    BcloTbl = xa_air_rt_bclo_table(),
    R0 = xa_be_wasm_root_fns(
        xa_air_mod_funcs(Lmod),
        Dm,
        xa_append_fast(BcloFlbls, ["rt_init_main_tc", "rt_wasm_ffi_alloc", "rt_wasm_ffi_free"])
    ),
    R1 = case (is_list(BcloFlbls) andalso BcloFlbls =/= []) of
        true -> al_cons("rt_err_arity_clo", R0);
        false -> R0
    end,
    R2 = case (is_list(Exps) andalso Exps =/= []) of
        true ->
            xa_append_fast(
                [
                    "rt_ffi_i64_to_val",
                    "rt_ffi_u64_to_val",
                    "rt_ffi_bool_to_val",
                    "rt_ffi_box_f64",
                    "rt_ffi_cstr_to_val",
                    "rt_ffi_val_to_i64",
                    "rt_ffi_val_to_u64",
                    "rt_ffi_val_to_i32",
                    "rt_ffi_val_to_u32",
                    "rt_ffi_val_to_bool",
                    "rt_ffi_val_to_f64",
                    "rt_ffi_val_to_f32",
                    "rt_ffi_cleanup_unwind"
                ],
                R1
            );
        false -> R1
    end,
    R3 = case ((is_list(Exts) andalso Exts =/= []) orelse al_truthy(maps:get("uses-ffi-cleanup", Caps0, nil))) of
        true -> al_cons("rt_ffi_cleanup_unwind", R2);
        false -> R2
    end,
    R4 = case al_truthy(maps:get("uses-arena", Caps0, nil)) of
        true ->
            xa_append_fast(
                [
                    "rt_arena_unwind_to_depth",
                    "rt_w2p_wasm_arena_unwind",
                    "rt_arena_enter",
                    "rt_arena_exit",
                    "rt_arena_exit_mv"
                ],
                R3
            );
        false -> R3
    end,
    R5 = case al_truthy(maps:get("uses-syms", Caps0, nil)) of
        true -> ["rt_init_syms_wasm" | al_cons("rt_intern_buf_ptr", R4)];
        false -> R4
    end,
    R6 = case al_truthy(maps:get("has-big", Caps0, nil)) of
        true -> ["rt_init_bigs_wasm" | al_cons("rt_cstr_to_num", R5)];
        false -> R5
    end,
    OwnBase = xa_append_fast(
        xa_be_wasm_rt_sys_routines(),
        xa_append_fast(xa_be_wasm_rt_helper_routines(), xa_be_wasm_rt_ffi_routines())
    ),
    FastTry = (al_null(maps:get("uses-heap", Caps0, nil)) andalso
        al_null(maps:get("uses-syms", Caps0, nil)) andalso
        al_null(maps:get("uses-arena", Caps0, nil)) andalso
        al_null(maps:get("uses-ffi-cleanup", Caps0, nil)) andalso
        (Exps =:= nil orelse Exps =:= []) andalso
        (Exts =:= nil orelse Exts =:= []) andalso
        (BcloFlbls =:= nil orelse BcloFlbls =:= [])),
    FastForms = case al_truthy(FastTry) of
        true ->
            [xa_be_wasm_diet_init_tc_routine(nil, nil) | [[routine, "rt_restore_heap_regs", nil, '->', nil, [attrs, noguard], [ret]] | al_cons([
    routine,
    "rt_sb_stack_err",
    nil,
    '->',
    nil,
    [attrs, noguard, noreturn],
    ['call-void', "rt_wasm_stack_trap"],
    [ret]
], OwnBase)]];
        false -> nil
    end,
    Fst = case al_truthy(FastTry) of
        true ->
            xa_be_wasm_overlay_forms(
                FastForms,
                [#{}, #{}, xa_be_wasm_intrinsic_sigs(xa_air_rt_default_sigs()), #{}, #{}, #{}],
                true
            );
        false -> nil
    end,
    Fvis = case al_truthy(FastTry) of
        true -> xa_air_rt_raw_worklist_indexed(R6, #{}, al_nth(1, Fst), al_nth(0, Fst), Td, BcloTbl, nil);
        false -> nil
    end,
    case (al_truthy(FastTry) andalso
        al_truthy(xa_be_wasm_all_fast_ok_p(maps:keys(Fvis), al_nth(1, Fst)))) of
        true ->
            Ofrms = xa_be_wasm_pick_own(maps:keys(al_nth(5, Fst)), Fvis, al_nth(4, Fst), #{}, nil),
            Ofns = xa_air_rt_lower_routines(Ofrms, Td, al_nth(2, Fst)),
            [nil, Ofns, #{}, #{}, nil, Caps0, BcloRefs0];
        false -> xa_be_wasm_build_rt_general(Td, Cmod, R6, OwnBase, BcloRefs0, BcloTbl, Caps0)
    end.

%% General single-pass Wasm32 runtime builder when at least one portable runtime routine is reachable.
% local
xa_be_wasm_build_rt_general(Td, Cmod, Roots, OwnBase, BcloRefs0, BcloTbl, Caps0) ->
    Wo = al_nth(8, Td),
    CompactP = ((not (Wo =:= nil orelse Wo =:= [])) andalso (not al_null(maps:get("compact", Wo, nil)))),
    Forms = xa_air_rt_full_merged_forms_for(Td),
    Maps = xa_air_rt_raw_build_maps_and_lbls(
        Forms,
        #{},
        #{},
        xa_be_wasm_intrinsic_sigs(xa_air_rt_default_sigs()),
        nil,
        #{}
    ),
    St0 = [al_nth(0, Maps), al_nth(1, Maps), al_nth(2, Maps), al_nth(4, Maps), #{}, #{}],
    RtFullSet = al_nth(0, Maps),
    SysRoots = [
        "rt_sb_stack_err",
        "rt_wasm_sys_mmap",
        "rt_wasm_sys_munmap",
        "rt_wasm_sys_write",
        "rt_wasm_sys_read",
        "rt_wasm_sys_exit_group",
        "rt_wasm_sys_exit",
        "rt_wasm_sys_clock_gettime",
        "rt_wasm_bswap64",
        "rt_wasm_umulh",
        "rt_wasm_mulh"
    ],
    BaseRoots = xa_append_fast(SysRoots, Roots),
    Fp = xa_be_wasm_rt_fixpoint(16, Caps0, nil, St0, RtFullSet, OwnBase, BaseRoots, Td, BcloTbl, CompactP),
    Caps = al_nth(0, Fp),
    Vis = al_nth(1, Fp),
    St = al_nth(2, Fp),
    Dr = xa_air_rt_split_mod_items(Forms, nil, nil),
    RtModData = xa_air_rt_raw_live_data(al_car(Dr), Vis, nil),
    RfnsRaw = xa_be_wasm_pick_forms(al_cdr(Dr), Vis, al_nth(5, St), nil, nil),
    OwnRaw = xa_be_wasm_pick_own(maps:keys(al_nth(5, St)), Vis, al_nth(4, St), #{}, nil),
    Rfns = xa_air_rt_lower_routines(RfnsRaw, Td, al_nth(2, St)),
    OwnFns = xa_air_rt_lower_routines(OwnRaw, Td, al_nth(2, St)),
    RtMod = xa_air_mk_mod("xa_rt_full", RtModData, xa_append_fast(Rfns, OwnFns), ["privileged"]),
    BcloRefs1 = xa_air_m4b_merge_bclos(BcloRefs0, xa_air_rt_collect_bclo_refs(RtMod, Cmod)),
    RtDm = xa_air_build_data_map_loop(RtModData, #{}),
    RtLblMap = xa_air_rt_add_tramp_lbls(al_nth(3, St)),
    [Rfns, OwnFns, RtDm, RtLblMap, RtModData, Caps, BcloRefs1].

%% Return the first missing runtime dependency name for stub `nm` in `mc`, or nil when all required helpers exist.
xa_be_wasm_stub_missing_dep(Nm, Mc) ->
    xa_be_wasm_str_case(
        Nm,
        ("rt_gc_entry")(case al_null(xa_be_wasm_fn_info("rt_gc_run", Mc)) of
            true -> "rt_gc_run";
            false -> nil
        end),
        ("rt_call_clo")(case al_null(xa_be_wasm_fn_info("rt_err_notfn", Mc)) of
            true -> "rt_err_notfn";
            false -> nil
        end),
        ("rt_call_clo_vec")(case al_null(xa_be_wasm_fn_info("rt_err_notfn", Mc)) of
            true -> "rt_err_notfn";
            false -> case al_null(xa_be_wasm_fn_info("rt_err_not_vec", Mc)) of
                true -> "rt_err_not_vec";
                false -> case al_null(xa_be_wasm_fn_info("rt_prim_oob", Mc)) of
                    true -> "rt_prim_oob";
                    false -> nil
                end
            end
        end),
        ("__wasm_alloc_hdr")(case al_null(xa_be_wasm_fn_info("rt_alloc_slow", Mc)) of
            true -> "rt_alloc_slow";
            false -> nil
        end),
        (("__wasm_sdiv")("__wasm_udiv", "__wasm_srem", "__wasm_urem"))(case al_null(xa_be_wasm_fn_info("rt_div_zero", Mc)) of
            true -> "rt_div_zero";
            false -> nil
        end),
        else_(nil)
    ).

%% Fail closed at build time if any reachable stub in `live-seen` is missing a required runtime dependency.
xa_be_wasm_verify_live_stubs(Specs, LiveSeen, Mc) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> true;
        false ->
            Nm = al_nth(0, al_car(Specs)),
            Idx = xa_be_wasm_fidx(Nm, Mc),
            Dep = case al_null(maps:get(Idx, LiveSeen, nil)) of
                true -> nil;
                false -> xa_be_wasm_stub_missing_dep(Nm, Mc)
            end,
            case (not (Dep =:= nil orelse Dep =:= [])) of
                true -> error(("xa-be-wasm: reachable stub " ++ Nm ++ " missing required runtime helper " ++ Dep));
                false -> xa_be_wasm_verify_live_stubs(al_cdr(Specs), LiveSeen, Mc)
            end
    end.

%% True when runtime builtin `nm` always returns a tagged string (tag 2).
% local
xa_be_wasm_str_rt_p(Nm) ->
    xa_be_wasm_str_case(
        Nm,
        (("rt_b_str")("rt_str_append2", "rt_b_string_append", "rt_b_string_join", "rt_b_substring", "rt_b_string_downcase", "rt_b_symbol_to_string", "rt_b_number_to_string", "rt_b_format_sexp", "rt_b_f64_to_str", "rt_b_slice_to_string", "rt_b_strbuf_to_str", "rt_b_bytes_concat", "rt_b_read_file", "rt_b_mmap_file", "rt_wasm_print_str_fd"))(true),
        else_(nil)
    ).

%% True when `fn` mentions any `rt_b_print`, `rt_b_print_err`, or `rt_b_str` direct call or tail call.
% local
xa_be_wasm_fn_has_ps_p(Blks, Bi, Nb) ->
    case (Bi >= Nb) of
        true -> nil;
        false ->
            B = xa_air_v_blk_at(Blks, Bi),
            Tm = xa_air_blk_term(B),
            Tn = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "tailcall.rt")) of
                true -> xa_air_v_callee_name(xa_air_term_args(Tm));
                false -> nil
            end,
            case ((Tn =:= "rt_b_print") orelse
                (Tn =:= "rt_b_print_err") orelse
                (Tn =:= "rt_b_str") orelse
                al_truthy(xa_be_wasm_insts_has_ps_p(xa_air_blk_insts(B), 0, xa_air_v_ninsts(xa_air_blk_insts(B))))) of
                true -> true;
                false -> xa_be_wasm_fn_has_ps_p(Blks, al_wrap((Bi + 1)), Nb)
            end
    end.

%% Helper for `xa-be-wasm-fn-has-ps-p` over block instructions `i..n-1`.
% local
xa_be_wasm_insts_has_ps_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Cn = case (al_str(xa_air_inst_op(Ins)) =:= "call.rt") of
                true -> xa_air_v_callee_name(xa_air_inst_args(Ins));
                false -> nil
            end,
            case ((Cn =:= "rt_b_print") orelse (Cn =:= "rt_b_print_err") orelse (Cn =:= "rt_b_str")) of
                true -> true;
                false -> xa_be_wasm_insts_has_ps_p(Insts, al_wrap((I + 1)), N)
            end
    end.

%% Collect direct string-typed and fixnum-typed SSA defs across instructions `i..n-1` into `(cons sm fm)`.
% local
xa_be_wasm_sf_insts(Insts, I, N, Dm, Sm, Fm) ->
    case (I >= N) of
        true -> al_cons(Sm, Fm);
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Ds = xa_air_inst_dsts(Ins),
            case ((Ds =:= nil orelse Ds =:= []) orelse al_pairp(al_cdr(Ds))) of
                true -> xa_be_wasm_sf_insts(Insts, al_wrap((I + 1)), N, Dm, Sm, Fm);
                false ->
                    Dn = xa_air_v_dst_name(al_car(Ds)),
                    Op = al_str(xa_air_inst_op(Ins)),
                    Args = xa_air_inst_args(Ins),
                    Fk = xa_air_h2l_extract_fact_kind(xa_air_inst_facts(Ins)),
                    IsS = case (Fk =:= "string") of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case case (Op =:= "h.const") of
                                true ->
                                    case (is_list(Args) andalso Args =/= []) of
                                        true ->
                                            case (xa_air_v_op_tag(al_car(Args)) =:= 'imm-str') of
                                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                _ ->
                                                    case (xa_air_v_op_tag(al_car(Args)) =:= 'imm-data') of
                                                        true ->
                                                            begin
                                                                E = case (Dm =:= nil orelse Dm =:= []) of
                                                                    true -> nil;
                                                                    false -> maps:get(xa_air_v_op_arg1(al_car(Args)), Dm, nil)
                                                                end,
                                                                ((is_list(E) andalso E =/= []) andalso (al_nth(0, E) =:= "string"))
                                                            end;
                                                        false -> nil
                                                    end
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case ((Op =:= "l.tag") andalso
                                        al_pairp(al_cdr(Args)) andalso
                                        (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-i') andalso
                                        (xa_air_v_op_arg1(al_nth(1, Args)) =:= 2)) of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case (Op =:= "call.rt") of
                                                true ->
                                                    xa_be_wasm_str_rt_p(xa_air_v_callee_name(Args));
                                                false -> nil
                                            end
                                    end
                            end
                    end,
                    IsF = case (Fk =:= "fix") of
                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                        _ ->
                            case (Op =:= "l.fix.word") of
                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                _ ->
                                    case (Op =:= "h.const") of
                                        true ->
                                            case (is_list(Args) andalso Args =/= []) of
                                                true ->
                                                    case (xa_air_v_op_tag(al_car(Args)) =:= 'imm-i') of
                                                        true ->
                                                            case is_number(xa_air_v_op_arg1(al_car(Args))) of
                                                                true ->
                                                                    case (not is_float(xa_air_v_op_arg1(al_car(Args)))) of
                                                                        true ->
                                                                            xa_be_a64_fixnum_fits(xa_air_v_op_arg1(al_car(Args)));
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end
                            end
                    end,
                    xa_be_wasm_sf_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Dm,
                        case al_truthy(IsS) of
                            true -> al_put(Sm, Dn, true);
                            false -> Sm
                        end,
                        case al_truthy(IsF) of
                            true -> al_put(Fm, Dn, true);
                            false -> Fm
                        end
                    )
            end
    end.

%% Collect `(blk-ref name args)` nodes from an operand worklist `stk` onto `acc` (100% tail-recursive).
% local
xa_be_wasm_collect_brefs(Stk, Acc) ->
    case (not (is_list(Stk) andalso Stk =/= [])) of
        true -> Acc;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case (not (is_list(X) andalso X =/= [])) of
                true -> xa_be_wasm_collect_brefs(Rem, Acc);
                false -> case (al_car(X) =:= 'blk-ref') of
                    true -> xa_be_wasm_collect_brefs(Rem, al_cons(X, Acc));
                    false -> case (al_car(X) =:= var) of
                        true -> xa_be_wasm_collect_brefs(Rem, Acc);
                        false -> case is_atom(al_car(X)) of
                            true -> xa_be_wasm_collect_brefs(al_cons(al_cdr(X), Rem), Acc);
                            false -> xa_be_wasm_collect_brefs([al_car(X) | al_cons(al_cdr(X), Rem)], Acc)
                        end
                    end
                end
            end
    end.

%% Collect `(blk-ref ...)` nodes from block instructions `i..n-1` (covers `h.catch.enter` handler edges).
% local
xa_be_wasm_inst_brefs(Insts, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            xa_be_wasm_inst_brefs(
                Insts,
                al_wrap((I + 1)),
                N,
                xa_be_wasm_collect_brefs(xa_air_inst_args(Ins), Acc)
            )
    end.

%% Collect direct `(sm fm)` facts and per-block outgoing `(blk-ref ...)` edges (instructions + terminators).
% local
xa_be_wasm_sf_blks(Blks, Bi, Nb, Dm, Sm, Fm, Bmap, RawEdges) ->
    case (Bi >= Nb) of
        true -> [Sm, Fm, Bmap, RawEdges];
        false ->
            B = xa_air_v_blk_at(Blks, Bi),
            Bn = xa_air_blk_name(B),
            Insts = xa_air_blk_insts(B),
            Ni = xa_air_v_ninsts(Insts),
            Sf = xa_be_wasm_sf_insts(Insts, 0, Ni, Dm, Sm, Fm),
            Tm = xa_air_blk_term(B),
            Eb0 = xa_be_wasm_inst_brefs(Insts, 0, Ni, nil),
            Ebs = case (Tm =:= nil orelse Tm =:= []) of
                true -> Eb0;
                false -> xa_be_wasm_collect_brefs(xa_air_term_args(Tm), Eb0)
            end,
            xa_be_wasm_sf_blks(
                Blks,
                al_wrap((Bi + 1)),
                Nb,
                Dm,
                al_car(Sf),
                al_cdr(Sf),
                al_put(Bmap, Bn, B),
                al_put(RawEdges, Bn, Ebs)
            )
    end.

%% Prepend target block names of block-refs `brs` onto worklist `wl`.
% local
xa_be_wasm_push_bref_tgts(Brs, Wl) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> Wl;
        false -> xa_be_wasm_push_bref_tgts(al_cdr(Brs), al_cons(al_nth(1, al_car(Brs)), Wl))
    end.

%% Compute the exact set of block names reachable from entry worklist `wl` over `raw-edges`.
% local
xa_be_wasm_cfg_reach(Wl, Reach, RawEdges) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Reach;
        false -> case (not al_null(maps:get(al_car(Wl), Reach, nil))) of
            true -> xa_be_wasm_cfg_reach(al_cdr(Wl), Reach, RawEdges);
            false -> Bn = al_car(Wl),
            xa_be_wasm_cfg_reach(
                xa_be_wasm_push_bref_tgts(maps:get(Bn, RawEdges, nil), al_cdr(Wl)),
                al_put(Reach, Bn, true),
                RawEdges
            )
        end
    end.

%% Record reachable outgoing edges `brs` from `src-bn` into `(list in-cnt rpreds rincs)` (counting multiplicity).
% local
xa_be_wasm_add_reach_edges(Brs, SrcBn, InCnt, Rpreds, Rincs) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> [InCnt, Rpreds, Rincs];
        false ->
            Br = al_car(Brs),
            Tn = al_nth(1, Br),
            As = al_nth(2, Br),
            C = maps:get(Tn, InCnt, nil),
            xa_be_wasm_add_reach_edges(
                al_cdr(Brs),
                SrcBn,
                al_put(InCnt, Tn, case (C =:= nil orelse C =:= []) of
                    true -> 1;
                    false -> al_wrap((C + 1))
                end),
                al_put(Rpreds, Tn, al_cons(SrcBn, maps:get(Tn, Rpreds, nil))),
                case (As =:= nil orelse As =:= []) of
                    true -> Rincs;
                    false -> al_put(Rincs, Tn, al_cons(al_cons(SrcBn, As), maps:get(Tn, Rincs, nil)))
                end
            )
    end.

%% Build `(list in-cnt rpreds rincs)` restricted to edges leaving reachable blocks in `reach`.
% local
xa_be_wasm_build_reach_cfg(Blks, Bi, Nb, Reach, RawEdges, InCnt, Rpreds, Rincs) ->
    case (Bi >= Nb) of
        true -> [InCnt, Rpreds, Rincs];
        false ->
            Bn = xa_air_blk_name(xa_air_v_blk_at(Blks, Bi)),
            case al_null(maps:get(Bn, Reach, nil)) of
                true -> xa_be_wasm_build_reach_cfg(Blks, al_wrap((Bi + 1)), Nb, Reach, RawEdges, InCnt, Rpreds, Rincs);
                false ->
                    St = xa_be_wasm_add_reach_edges(maps:get(Bn, RawEdges, nil), Bn, InCnt, Rpreds, Rincs),
                    xa_be_wasm_build_reach_cfg(
                        Blks,
                        al_wrap((Bi + 1)),
                        Nb,
                        Reach,
                        RawEdges,
                        al_nth(0, St),
                        al_nth(1, St),
                        al_nth(2, St)
                    )
            end
    end.

%% Scan block instructions for `(l.eq (l.and (l.val.bits v) 7) 2)` tag-2 guard on `cond-nm`; return `v` or nil.
% local
xa_be_wasm_blk_tag2_var(Insts, I, N, CondNm, Bm, Am, Em) ->
    case (I >= N) of
        true -> maps:get(CondNm, Em, nil);
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Ds = xa_air_inst_dsts(Ins),
            Dn = case ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds))) of
                true -> xa_air_v_dst_name(al_car(Ds));
                false -> nil
            end,
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            Bm1 = case (al_truthy(Dn) andalso
                (Op =:= "l.val.bits") andalso
                (is_list(Args) andalso Args =/= []) andalso
                (xa_air_v_op_tag(al_car(Args)) =:= var)) of
                true -> al_put(Bm, Dn, xa_air_v_op_arg1(al_car(Args)));
                false -> Bm
            end,
            Am1 = case (al_truthy(Dn) andalso
                (Op =:= "l.and") andalso
                al_pairp(al_cdr(Args)) andalso
                (xa_air_v_op_tag(al_car(Args)) =:= var) andalso
                (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_nth(1, Args)) =:= 7) andalso
                al_truthy(maps:get(xa_air_v_op_arg1(al_car(Args)), Bm1, nil))) of
                true -> al_put(Am, Dn, maps:get(xa_air_v_op_arg1(al_car(Args)), Bm1, nil));
                false -> Am
            end,
            Em1 = case (al_truthy(Dn) andalso
                (Op =:= "l.eq") andalso
                al_pairp(al_cdr(Args)) andalso
                (xa_air_v_op_tag(al_car(Args)) =:= var) andalso
                (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_nth(1, Args)) =:= 2) andalso
                al_truthy(maps:get(xa_air_v_op_arg1(al_car(Args)), Am1, nil))) of
                true -> al_put(Em, Dn, maps:get(xa_air_v_op_arg1(al_car(Args)), Am1, nil));
                false -> Em
            end,
            xa_be_wasm_blk_tag2_var(Insts, al_wrap((I + 1)), N, CondNm, Bm1, Am1, Em1)
    end.

%% Attach tag-2 guard var `gv` strictly to single-predecessor true-branch targets (`in-cnt[tn] == 1`, `tn != entry`,
%% `tn != g`, `tn != fn-blk`), never to the guard block `g` itself or any block before it.
% local
xa_be_wasm_seed_guards(Blks, Bi, Nb, Entry, Reach, InCnt, Sg) ->
    case (Bi >= Nb) of
        true -> Sg;
        false ->
            B = xa_air_v_blk_at(Blks, Bi),
            Bn = xa_air_blk_name(B),
            case al_null(maps:get(Bn, Reach, nil)) of
                true -> xa_be_wasm_seed_guards(Blks, al_wrap((Bi + 1)), Nb, Entry, Reach, InCnt, Sg);
                false ->
                    Tm = xa_air_blk_term(B),
                    Top = case (Tm =:= nil orelse Tm =:= []) of
                        true -> "";
                        false -> al_str(xa_air_term_op(Tm))
                    end,
                    Targs = case (Tm =:= nil orelse Tm =:= []) of
                        true -> nil;
                        false -> xa_air_term_args(Tm)
                    end,
                    Sg1 = case ((Top =:= "br") andalso
                        (xa_list_len(Targs) >= 3) andalso
                        (xa_air_v_op_tag(al_car(Targs)) =:= var) andalso
                        (al_car(al_nth(1, Targs)) =:= 'blk-ref') andalso
                        (al_car(al_nth(2, Targs)) =:= 'blk-ref')) of
                        true ->
                            Tn = al_nth(1, al_nth(1, Targs)),
                            Fn = al_nth(1, al_nth(2, Targs)),
                            Ic = begin
                                V = maps:get(Tn, InCnt, nil),
                                case (V =:= nil orelse V =:= []) of
                                    true -> 0;
                                    false -> V
                                end
                            end,
                            case ((not (Tn =:= Entry)) andalso (not (Tn =:= Bn)) andalso (not (Tn =:= Fn)) andalso (Ic =:= 1)) of
                                true ->
                                    Gv = xa_be_wasm_blk_tag2_var(
                                        xa_air_blk_insts(B),
                                        0,
                                        xa_air_v_ninsts(xa_air_blk_insts(B)),
                                        xa_air_v_op_arg1(al_car(Targs)),
                                        #{},
                                        #{},
                                        #{}
                                    ),
                                    case (Gv =:= nil orelse Gv =:= []) of
                                        true -> Sg;
                                        false -> al_put(Sg, Tn, Gv)
                                    end;
                                false -> Sg
                            end;
                        false -> Sg
                    end,
                    xa_be_wasm_seed_guards(Blks, al_wrap((Bi + 1)), Nb, Entry, Reach, InCnt, Sg1)
            end
    end.

%% Intersect key sets of map `m1` (keys `ks`) and map `m2` into `acc`.
% local
xa_be_wasm_map_inter(Ks, M2, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            xa_be_wasm_map_inter(
                al_cdr(Ks),
                M2,
                case al_null(maps:get(K, M2, nil)) of
                    true -> Acc;
                    false -> al_put(Acc, K, true)
                end
            )
    end.

%% Intersect predecessor guard maps across `preds` in `eff` (missing entry = `'top`).
% local
xa_be_wasm_pred_inter(Preds, Eff, Acc) ->
    case (Preds =:= nil orelse Preds =:= []) of
        true -> Acc;
        false ->
            Pv = maps:get(al_car(Preds), Eff, nil),
            case (Pv =:= nil orelse Pv =:= []) of
                true -> xa_be_wasm_pred_inter(al_cdr(Preds), Eff, Acc);
                false -> case (Acc =:= top) of
                    true -> xa_be_wasm_pred_inter(al_cdr(Preds), Eff, Pv);
                    false -> xa_be_wasm_pred_inter(al_cdr(Preds), Eff, xa_be_wasm_map_inter(maps:keys(Acc), Pv, #{}))
                end
            end
    end.

%% One forward must-analysis pass computing per-block guard-proven string vars `eff` (intersection of preds union seed).
% local
xa_be_wasm_eff_pass(Blks, Bi, Nb, Entry, Reach, Rpreds, Sg, Eff, Changed) ->
    case (Bi >= Nb) of
        true -> al_cons(Eff, Changed);
        false ->
            Bn = xa_air_blk_name(xa_air_v_blk_at(Blks, Bi)),
            case ((Bn =:= Entry) orelse al_null(maps:get(Bn, Reach, nil))) of
                true -> xa_be_wasm_eff_pass(Blks, al_wrap((Bi + 1)), Nb, Entry, Reach, Rpreds, Sg, Eff, Changed);
                false ->
                    Inter = xa_be_wasm_pred_inter(maps:get(Bn, Rpreds, nil), Eff, top),
                    case (Inter =:= top) of
                        true -> xa_be_wasm_eff_pass(Blks, al_wrap((Bi + 1)), Nb, Entry, Reach, Rpreds, Sg, Eff, Changed);
                        false ->
                            Gv = maps:get(Bn, Sg, nil),
                            Nxt = case (Gv =:= nil orelse Gv =:= []) of
                                true -> Inter;
                                false -> al_put(Inter, Gv, true)
                            end,
                            Old = maps:get(Bn, Eff, nil),
                            Diff = ((Old =:= nil orelse Old =:= []) orelse (not al_truthy(xa_be_wasm_map_eq_p(Old, Nxt)))),
                            xa_be_wasm_eff_pass(
                                Blks,
                                al_wrap((Bi + 1)),
                                Nb,
                                Entry,
                                Reach,
                                Rpreds,
                                Sg,
                                case al_truthy(Diff) of
                                    true -> al_put(Eff, Bn, Nxt);
                                    false -> Eff
                                end,
                                case Changed of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Diff end
                            )
                    end
            end
    end.

%% Iterate forward must-analysis to fixed point, returning `eff` mapping each reachable block to its guarded string vars.
% local
xa_be_wasm_eff_loop(Blks, Nb, Entry, Reach, Rpreds, Sg, Eff) ->
    Pr = xa_be_wasm_eff_pass(Blks, 0, Nb, Entry, Reach, Rpreds, Sg, Eff, nil),
    case al_truthy(al_cdr(Pr)) of
        true -> xa_be_wasm_eff_loop(Blks, Nb, Entry, Reach, Rpreds, Sg, al_car(Pr));
        false -> al_car(Pr)
    end.

%% Compute flow-sensitive per-block guarded string-var maps `eff` (empty map when no tag-2 guards exist).
% local
xa_be_wasm_compute_eff(Blks, Nb, Entry, Reach, Rpreds, Sg) ->
    case (al_len(Sg) =:= 0) of
        true -> #{};
        false -> xa_be_wasm_eff_loop(Blks, Nb, Entry, Reach, Rpreds, Sg, al_put(#{}, Entry, #{}))
    end.

%% Look up guard-proven string map for block `bn` (nil when absent or unreachable).
% local
xa_be_wasm_blk_gm(Bn, Eff) ->
    V = maps:get(Bn, Eff, nil),
    case is_map(V) of
        true -> V;
        false -> nil
    end.

%% True when SSA var `v` is proven a string either unconditionally (`sm`) or on entry to the current block (`gm`).
% local
xa_be_wasm_is_str_var_p(V, Sm, Gm) ->
    ((not al_null(maps:get(V, Sm, nil))) orelse
        ((not (Gm =:= nil orelse Gm =:= [])) andalso (not al_null(maps:get(V, Gm, nil))))).

%% True when every reachable incoming `(pred . args)` edge in `iedges` passes a string-proven var at index `k`.
% local
xa_be_wasm_all_inc_str_p(Iedges, K, Sm, Eff) ->
    case (Iedges =:= nil orelse Iedges =:= []) of
        true -> true;
        false -> case al_truthy(begin
            Ie = al_car(Iedges),
            Op = al_nth(K, al_cdr(Ie)),
            case (is_list(Op) andalso Op =/= []) of
                true ->
                    case (xa_air_v_op_tag(Op) =:= var) of
                        true ->
                            xa_be_wasm_is_str_var_p(xa_air_v_op_arg1(Op), Sm, xa_be_wasm_blk_gm(al_car(Ie), Eff));
                        false -> nil
                    end;
                false -> nil
            end
        end) of
            true -> xa_be_wasm_all_inc_str_p(al_cdr(Iedges), K, Sm, Eff);
            false -> nil
        end
    end.

%% Check block parameters `ps` from index `k` against reachable incoming `iedges` and add all-string params to `sm`.
% local
xa_be_wasm_bparam_loop(Ps, K, Iedges, Sm, Eff) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Sm;
        false ->
            Pn = xa_air_v_param_name(al_car(Ps)),
            xa_be_wasm_bparam_loop(
                al_cdr(Ps),
                al_wrap((K + 1)),
                Iedges,
                case (al_null(maps:get(Pn, Sm, nil)) andalso al_truthy(xa_be_wasm_all_inc_str_p(Iedges, K, Sm, Eff))) of
                    true -> al_put(Sm, Pn, true);
                    false -> Sm
                end,
                Eff
            )
    end.

%% One pass marking block parameters of reachable non-entry, non-handler blocks whose every incoming edge carries a proven string.
% local
xa_be_wasm_bparam_pass(Blks, Bi, Nb, Reach, InCnt, Rincs, Eff, Sm) ->
    case (Bi >= Nb) of
        true -> Sm;
        false ->
            B = xa_air_v_blk_at(Blks, Bi),
            Bn = xa_air_blk_name(B),
            Ps = xa_air_blk_params(B),
            Ic = maps:get(Bn, InCnt, nil),
            Iedges = case ((Bi =:= 0) orelse
                (Ps =:= nil orelse Ps =:= []) orelse
                al_null(maps:get(Bn, Reach, nil)) orelse
                (Ic =:= nil orelse Ic =:= []) orelse
                al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(B), "handler"))) of
                true -> nil;
                false ->
                    Es = maps:get(Bn, Rincs, nil),
                    case ((not (Es =:= nil orelse Es =:= [])) andalso (xa_list_len(Es) =:= Ic)) of
                        true -> Es;
                        false -> nil
                    end
            end,
            xa_be_wasm_bparam_pass(
                Blks,
                al_wrap((Bi + 1)),
                Nb,
                Reach,
                InCnt,
                Rincs,
                Eff,
                case (Iedges =:= nil orelse Iedges =:= []) of
                    true -> Sm;
                    false -> xa_be_wasm_bparam_loop(Ps, 0, Iedges, Sm, Eff)
                end
            )
    end.

%% Propagate string-proven block parameters across reachable blocks to fixed point.
% local
xa_be_wasm_bparam_strs(Blks, Nb, Reach, InCnt, Rincs, Eff, Sm) ->
    Sm1 = xa_be_wasm_bparam_pass(Blks, 0, Nb, Reach, InCnt, Rincs, Eff, Sm),
    case (al_len(Sm1) > al_len(Sm)) of
        true -> xa_be_wasm_bparam_strs(Blks, Nb, Reach, InCnt, Rincs, Eff, Sm1);
        false -> Sm1
    end.

%% True when every operand in `ops` is a var proven string in `(sm, gm)`.
% local
xa_be_wasm_all_str_ops_p(Ops, Sm, Gm) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> true;
        false -> case ((xa_air_v_op_tag(al_car(Ops)) =:= var) andalso
            al_truthy(xa_be_wasm_is_str_var_p(xa_air_v_op_arg1(al_car(Ops)), Sm, Gm))) of
            true -> xa_be_wasm_all_str_ops_p(al_cdr(Ops), Sm, Gm);
            false -> nil
        end
    end.

%% Emit prefix `rt_wasm_print_str_sp` calls for `ops[0..len-2]` onto reversed `acc`, returning `(cons last-op acc)`.
% local
xa_be_wasm_emit_print_sp_pfx(Fd, Ops, Src, Attrs, Acc) ->
    case al_null(al_cdr(Ops)) of
        true -> al_cons(al_car(Ops), Acc);
        false ->
            xa_be_wasm_emit_print_sp_pfx(
                Fd,
                al_cdr(Ops),
                Src,
                Attrs,
                al_cons(xa_air_mk_inst(
                    nil,
                    "call.rt",
                    [['imm-sym', "rt_wasm_print_str_sp"], ['imm-i', Fd], al_car(Ops)],
                    nil,
                    Src,
                    Attrs
                ), Acc)
            )
    end.

%% Rewrite string-proven `rt_b_print`/`rt_b_print_err` and fixnum `rt_b_str` calls in block instructions `i..n-1`.
% local
xa_be_wasm_spec_insts(Insts, I, N, Sm, Gm, Fm, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            Nm = case (Op =:= "call.rt") of
                true -> xa_air_v_callee_name(Args);
                false -> nil
            end,
            Cargs = case (Nm =:= nil orelse Nm =:= []) of
                true -> nil;
                false -> al_cdr(Args)
            end,
            Src = xa_air_inst_src(Ins),
            At = xa_air_inst_attrs(Ins),
            case ((Nm =:= "rt_b_str") andalso
                (xa_list_len(Cargs) =:= 1) andalso
                (xa_air_v_op_tag(al_car(Cargs)) =:= var) andalso
                al_truthy(maps:get(xa_air_v_op_arg1(al_car(Cargs)), Fm, nil))) of
                true -> xa_be_wasm_spec_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    Sm,
                    Gm,
                    Fm,
                    al_cons(xa_air_mk_inst(
                        xa_air_inst_dsts(Ins),
                        "call.rt",
                        al_cons(['imm-sym', "rt_b_number_to_string"], Cargs),
                        xa_air_inst_facts(Ins),
                        Src,
                        At
                    ), Acc)
                );
                false -> case (((Nm =:= "rt_b_print") orelse (Nm =:= "rt_b_print_err")) andalso
                    al_truthy(xa_be_wasm_all_str_ops_p(Cargs, Sm, Gm))) of
                    true -> Fd = case (Nm =:= "rt_b_print") of
                        true -> 1;
                        false -> 2
                    end,
                    case (Cargs =:= nil orelse Cargs =:= []) of
                        true ->
                            xa_be_wasm_spec_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Sm,
                                Gm,
                                Fm,
                                al_cons(xa_air_mk_inst(
                                    xa_air_inst_dsts(Ins),
                                    "call.rt",
                                    [['imm-sym', "rt_wasm_print_nl_fd"], ['imm-i', Fd]],
                                    xa_air_inst_facts(Ins),
                                    Src,
                                    At
                                ), Acc)
                            );
                        false ->
                            Pr = xa_be_wasm_emit_print_sp_pfx(Fd, Cargs, Src, At, Acc),
                            xa_be_wasm_spec_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Sm,
                                Gm,
                                Fm,
                                al_cons(xa_air_mk_inst(
                                    xa_air_inst_dsts(Ins),
                                    "call.rt",
                                    [['imm-sym', "rt_wasm_print_str_fd"], ['imm-i', Fd], al_car(Pr)],
                                    xa_air_inst_facts(Ins),
                                    Src,
                                    At
                                ), al_cdr(Pr))
                            )
                    end;
                    false -> xa_be_wasm_spec_insts(Insts, al_wrap((I + 1)), N, Sm, Gm, Fm, al_cons(Ins, Acc))
                end
            end
    end.

%% Rewrite all blocks of one function for flow-sensitive string-print and fixnum-`str` specialization.
% local
xa_be_wasm_spec_blks(Blks, Bi, Nb, Reach, Eff, Sm, Fm, Acc) ->
    case (Bi >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            B = xa_air_v_blk_at(Blks, Bi),
            Bn = xa_air_blk_name(B),
            Gm = case al_null(maps:get(Bn, Reach, nil)) of
                true -> nil;
                false -> xa_be_wasm_blk_gm(Bn, Eff)
            end,
            Insts = xa_air_blk_insts(B),
            Irev = xa_be_wasm_spec_insts(Insts, 0, xa_air_v_ninsts(Insts), Sm, Gm, Fm, nil),
            Tm = xa_air_blk_term(B),
            Top = case (Tm =:= nil orelse Tm =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Tm))
            end,
            Targs = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> xa_air_term_args(Tm)
            end,
            Tnm = case (Top =:= "tailcall.rt") of
                true -> xa_air_v_callee_name(Targs);
                false -> nil
            end,
            Tcargs = case (Tnm =:= nil orelse Tnm =:= []) of
                true -> nil;
                false -> al_cdr(Targs)
            end,
            Tat = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> xa_air_term_attrs(Tm)
            end,
            Tsrc = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> xa_air_term_src(Tm)
            end,
            Pair = case ((Tnm =:= "rt_b_str") andalso
                (xa_list_len(Tcargs) =:= 1) andalso
                (xa_air_v_op_tag(al_car(Tcargs)) =:= var) andalso
                al_truthy(maps:get(xa_air_v_op_arg1(al_car(Tcargs)), Fm, nil))) of
                true -> al_cons(Irev, xa_air_mk_term("tailcall.rt", al_cons(['imm-sym', "rt_b_number_to_string"], Tcargs), Tsrc, Tat));
                false -> case (((Tnm =:= "rt_b_print") orelse (Tnm =:= "rt_b_print_err")) andalso
                    al_truthy(xa_be_wasm_all_str_ops_p(Tcargs, Sm, Gm))) of
                    true -> Fd = case (Tnm =:= "rt_b_print") of
                        true -> 1;
                        false -> 2
                    end,
                    case (Tcargs =:= nil orelse Tcargs =:= []) of
                        true -> al_cons(Irev, xa_air_mk_term("tailcall.rt", [['imm-sym', "rt_wasm_print_nl_fd"], ['imm-i', Fd]], Tsrc, Tat));
                        false ->
                            Pr = xa_be_wasm_emit_print_sp_pfx(Fd, Tcargs, Tsrc, nil, Irev),
                            al_cons(al_cdr(Pr), xa_air_mk_term(
    "tailcall.rt",
    [['imm-sym', "rt_wasm_print_str_fd"], ['imm-i', Fd], al_car(Pr)],
    Tsrc,
    Tat
))
                    end;
                    false -> al_cons(Irev, Tm)
                end
            end,
            xa_be_wasm_spec_blks(
                Blks,
                al_wrap((Bi + 1)),
                Nb,
                Reach,
                Eff,
                Sm,
                Fm,
                al_cons(xa_air_mk_blk(
                    xa_air_blk_id(B),
                    Bn,
                    xa_air_blk_params(B),
                    xa_air_list_to_vec(lists:reverse(al_car(Pair))),
                    al_cdr(Pair),
                    xa_air_blk_attrs(B)
                ), Acc)
            )
    end.

%% Apply flow-sensitive string-print and fixnum-`str` specialization across function list `fns`.
% local
xa_be_wasm_spec_print_fns(Fns, Dm, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fn = al_car(Fns),
            Blks = xa_air_fn_blocks(Fn),
            Nb = xa_air_v_nblks(Blks),
            xa_be_wasm_spec_print_fns(
                al_cdr(Fns),
                Dm,
                al_cons(case ((Nb =< 0) orelse (not al_truthy(xa_be_wasm_fn_has_ps_p(Blks, 0, Nb)))) of
                    true -> Fn;
                    false ->
                        Entry = xa_air_blk_name(xa_air_v_blk_at(Blks, 0)),
                        St = xa_be_wasm_sf_blks(Blks, 0, Nb, Dm, #{}, #{}, #{}, #{}),
                        Reach = xa_be_wasm_cfg_reach([Entry], #{}, al_nth(3, St)),
                        Rcfg = xa_be_wasm_build_reach_cfg(Blks, 0, Nb, Reach, al_nth(3, St), #{}, #{}, #{}),
                        Sg = xa_be_wasm_seed_guards(Blks, 0, Nb, Entry, Reach, al_nth(0, Rcfg), #{}),
                        Eff = xa_be_wasm_compute_eff(Blks, Nb, Entry, Reach, al_nth(1, Rcfg), Sg),
                        Sm = xa_be_wasm_bparam_strs(Blks, Nb, Reach, al_nth(0, Rcfg), al_nth(2, Rcfg), Eff, al_nth(0, St)),
                        xa_air_mk_fn(
                            xa_air_fn_name(Fn),
                            xa_air_fn_params(Fn),
                            xa_air_fn_rets(Fn),
                            xa_air_fn_effects(Fn),
                            xa_air_fn_caps(Fn),
                            xa_be_wasm_spec_blks(Blks, 0, Nb, Reach, Eff, Sm, al_nth(1, St), nil),
                            xa_air_fn_valtbl(Fn),
                            xa_air_fn_valord(Fn),
                            xa_air_fn_blkidx(Fn),
                            xa_air_fn_attrs(Fn)
                        )
                end, Acc)
            )
    end.

%% Specialize statically-proven all-string `rt_b_print`/`rt_b_print_err` and fixnum `rt_b_str` calls in user `lmod`.
xa_be_wasm_spec_print_mod(Lmod, Dm) ->
    xa_air_mk_mod(
        xa_air_mod_name(Lmod),
        xa_air_mod_data(Lmod),
        xa_be_wasm_spec_print_fns(xa_air_mod_funcs(Lmod), Dm, nil),
        xa_air_mod_attrs(Lmod)
    ).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.


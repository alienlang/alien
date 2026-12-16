% [Alien pure view (erlang) | 20 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_core_str_routines/0, xa_air_rt_core_str_routines_lazy/0, xa_air_rt_core_vec_io_routines/0, xa_air_rt_core_vec_io_routines_lazy/0]).

%% Core string and symbol routines rt_str_alloc_slow through rt_b_char_code_at (part 1 of 9 of xa-air-rt-core-str-routines).
% local
xa_air_rt_core_str_part_1() ->
    [
        [
            routine,
            "rt_str_alloc_slow",
            [['$x7', nbytes, totb]],
            val,
            [
                'let*',
                [[p, i64, [call, "rt_alloc", totb]], [pp, ptr, ['i64->ptr', p]]],
                ['$x3', pp, 0, ['or', [shl, totb, 8], 16], 8, nbytes, ['-', totb, 8], 0],
                [ret, ['i64->val', ['or', p, 2]]]
            ]
        ],
        [
            routine,
            "rt_str_alloc",
            [[nbytes, i64]],
            val,
            [
                'if',
                ['u>', ['-', nbytes, 1], 67108863],
                [
                    'if',
                    ['==', nbytes, 0],
                    [ret, [data, "rt_d_empty"]],
                    ['if', ['<', nbytes, 0], [tailcall, "rt_prim_oob_val"], [tailcall, "rt_err_str_big_val"]]
                ]
            ],
            [
                '$x8',
                [totb, ['and', ['+', nbytes, 24], -8], cur, ['hp-get'], nxt, ['+', cur, totb]],
                ['$x16', ['u>', nxt, ['hl-get']], "rt_str_alloc_slow", nbytes, totb],
                ['hp-set', nxt],
                [
                    'let',
                    [[pp, ptr, ['i64->ptr', cur]]],
                    ['$x3', pp, 0, ['or', [shl, totb, 8], 16], 8, nbytes],
                    [store, i64, ['i64->ptr', nxt], -8, 0],
                    [ret, ['i64->val', ['or', cur, 2]]]
                ]
            ]
        ],
        [
            routine,
            "rt_str_alloc_any",
            [[nbytes, i64]],
            val,
            ['$x16', ['u<=', nbytes, 67108864], "rt_str_alloc", nbytes],
            ['if', ['u>', nbytes, 536870888], [tailcall, "rt_prim_oob_val"]],
            [tailcall, "rt_str_alloc_slow", nbytes, ['and', ['+', nbytes, 24], -8]]
        ],
        [
            routine,
            "rt_b_string_length",
            [[s, val]],
            val,
            [
                'let',
                [[w, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', w, 7], 2], [tailcall, "rt_err_not_str_val"]],
                [ret, ['fix-word', [shl, [load, i64, ['i64->ptr', w], 6], 3]]]
            ]
        ],
        [
            routine,
            "rt_b_char_code_at",
            [[s, val], [idx, val]],
            val,
            [
                '$x9',
                [ws, ['val->i64', s], wi, ['val->i64', idx]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                ['$x11', ['!=', ['and', wi, 7], 0], ['call-void', "rt_err_not_num"], [ret, [nil]]],
                [
                    '$x8',
                    [slen, [load, i64, ['i64->ptr', ['-', ws, 2]], 8], i, [sar, wi, 3]],
                    ['if', ['<', i, 0], ['set!', i, ['+', i, slen]]],
                    ['if', ['or', ['<', i, 0], ['>=', i, slen]], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    [
                        'let',
                        [[b, i8, [load, i8, ['i64->ptr', ['-', ws, 2]], ['+', 16, i]]]],
                        [ret, ['fix-word', [shl, [zext, i64, b], 3]]]
                    ]
                ]
            ]
        ]
    ].

%% Core string and symbol routines rt_str_append2 through rt_str_fill2 (part 2 of 9 of xa-air-rt-core-str-routines).
% local
xa_air_rt_core_str_part_2() ->
    [
        [
            routine,
            "rt_str_append2",
            [[a, val], [b, val]],
            val,
            [
                '$x16',
                [
                    'or',
                    ['!=', ['and', ['or', ['xor', ['val->i64', a], 2], ['xor', ['val->i64', b], 2]], 7], 0],
                    ['==', ['tc-load', sandbox], 2]
                ],
                "rt_str_append2_slow",
                a,
                b
            ],
            [
                '$x9',
                [
                    la,
                    [load, i64, ['i64->ptr', ['val->i64', a]], 6],
                    lb,
                    [load, i64, ['i64->ptr', ['val->i64', b]], 6]
                ],
                ['if', ['==', la, 0], [ret, b]],
                ['if', ['==', lb, 0], [ret, a]],
                [
                    '$x8',
                    [n, ['+', la, lb], cur, ['hp-get'], nxt, ['+', cur, ['and', ['+', n, 24], -8]]],
                    ['$x16', ['or', ['u>', n, 67108864], ['u>', nxt, ['hl-get']]], "rt_str_append2_slow", a, b],
                    ['hp-set', nxt],
                    [store, i64, ['i64->ptr', nxt], -8, 0],
                    ['$x3', ['i64->ptr', cur], 0, ['$x28', ['-', nxt, cur], 8, 16], 8, n],
                    [
                        '$x11',
                        ['u<=', la, 16],
                        [
                            'if',
                            ['u<', la, 8],
                            [
                                'if',
                                ['u<', la, 4],
                                [
                                    'if',
                                    ['u<', la, 2],
                                    [store, i8, ['i64->ptr', cur], 16, [load, i8, ['i64->ptr', ['val->i64', a]], 14]],
                                    [
                                        progn,
                                        [store, i16, ['i64->ptr', cur], 16, [load, i16, ['i64->ptr', ['val->i64', a]], 14]],
                                        [
                                            store,
                                            i16,
                                            ['i64->ptr', ['+', cur, la]],
                                            14,
                                            [load, i16, ['i64->ptr', ['+', ['val->i64', a], la]], 12]
                                        ]
                                    ]
                                ],
                                [
                                    progn,
                                    [store, i32, ['i64->ptr', cur], 16, [load, i32, ['i64->ptr', ['val->i64', a]], 14]],
                                    [
                                        store,
                                        i32,
                                        ['i64->ptr', ['+', cur, la]],
                                        12,
                                        [load, i32, ['i64->ptr', ['+', ['val->i64', a], la]], 10]
                                    ]
                                ]
                            ],
                            [
                                progn,
                                [store, i64, ['i64->ptr', cur], 16, ['$x6', ['val->i64', a], 14]],
                                [store, i64, ['i64->ptr', ['+', cur, la]], 8, ['$x6', ['+', ['val->i64', a], la], 6]]
                            ]
                        ],
                        [
                            '$x9',
                            [db, ['+', cur, la]],
                            [
                                '$x11',
                                ['u<=', lb, 16],
                                [
                                    'if',
                                    ['u<', lb, 8],
                                    [
                                        'if',
                                        ['u<', lb, 4],
                                        [
                                            'if',
                                            ['u<', lb, 2],
                                            [store, i8, ['i64->ptr', db], 16, [load, i8, ['i64->ptr', ['val->i64', b]], 14]],
                                            [
                                                progn,
                                                [store, i16, ['i64->ptr', db], 16, [load, i16, ['i64->ptr', ['val->i64', b]], 14]],
                                                [
                                                    store,
                                                    i16,
                                                    ['i64->ptr', ['+', db, lb]],
                                                    14,
                                                    [load, i16, ['i64->ptr', ['+', ['val->i64', b], lb]], 12]
                                                ]
                                            ]
                                        ],
                                        [
                                            progn,
                                            [store, i32, ['i64->ptr', db], 16, [load, i32, ['i64->ptr', ['val->i64', b]], 14]],
                                            [
                                                store,
                                                i32,
                                                ['i64->ptr', ['+', db, lb]],
                                                12,
                                                [load, i32, ['i64->ptr', ['+', ['val->i64', b], lb]], 10]
                                            ]
                                        ]
                                    ],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', db], 16, ['$x6', ['val->i64', b], 14]],
                                        [store, i64, ['i64->ptr', ['+', db, lb]], 8, ['$x6', ['+', ['val->i64', b], lb], 6]]
                                    ]
                                ],
                                [ret, ['i64->val', ['or', cur, 2]]]
                            ],
                            [tailcall, "rt_str_fill_at", cur, db, ['val->i64', b], lb]
                        ]
                    ],
                    [
                        'if',
                        ['u<=', lb, 16],
                        [
                            '$x9',
                            [db, ['+', cur, la]],
                            [
                                'if',
                                ['u<', lb, 8],
                                [
                                    'if',
                                    ['u<', lb, 4],
                                    [
                                        'if',
                                        ['u<', lb, 2],
                                        [store, i8, ['i64->ptr', db], 16, [load, i8, ['i64->ptr', ['val->i64', b]], 14]],
                                        [
                                            progn,
                                            [store, i16, ['i64->ptr', db], 16, [load, i16, ['i64->ptr', ['val->i64', b]], 14]],
                                            [
                                                store,
                                                i16,
                                                ['i64->ptr', ['+', db, lb]],
                                                14,
                                                [load, i16, ['i64->ptr', ['+', ['val->i64', b], lb]], 12]
                                            ]
                                        ]
                                    ],
                                    [
                                        progn,
                                        [store, i32, ['i64->ptr', db], 16, [load, i32, ['i64->ptr', ['val->i64', b]], 14]],
                                        [
                                            store,
                                            i32,
                                            ['i64->ptr', ['+', db, lb]],
                                            12,
                                            [load, i32, ['i64->ptr', ['+', ['val->i64', b], lb]], 10]
                                        ]
                                    ]
                                ],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', db], 16, ['$x6', ['val->i64', b], 14]],
                                    [store, i64, ['i64->ptr', ['+', db, lb]], 8, ['$x6', ['+', ['val->i64', b], lb], 6]]
                                ]
                            ],
                            [tailcall, "rt_str_fill_at", cur, cur, ['val->i64', a], la]
                        ]
                    ],
                    [tailcall, "rt_str_fill2", cur, ['val->i64', a], la, ['val->i64', b], lb]
                ]
            ]
        ],
        [
            routine,
            "rt_str_fill2",
            [['$x7', dst, wa, la, wb, lb]],
            val,
            [
                'if',
                ['u>=', la, 64],
                [memcpy, ['i64->ptr', ['+', dst, 16]], ['i64->ptr', ['+', wa, 14]], la],
                [
                    '$x9',
                    [off, 8, lim, ['-', la, 8]],
                    [store, i64, ['i64->ptr', dst], 16, [load, i64, ['i64->ptr', wa], 14]],
                    [store, i64, ['i64->ptr', ['+', dst, la]], 8, [load, i64, ['i64->ptr', ['+', wa, la]], 6]],
                    [
                        while,
                        ['u<', off, lim],
                        [store, i64, ['i64->ptr', ['+', dst, off]], 16, ['$x6', ['+', wa, off], 14]],
                        ['set!', off, ['+', off, 8]]
                    ]
                ]
            ],
            [tailcall, "rt_str_fill_at", dst, ['+', dst, la], wb, lb]
        ]
    ].

%% Core string and symbol routines rt_str_append2_slow through rt_str_append_fill (part 3 of 9 of xa-air-rt-core-str-routines).
% local
xa_air_rt_core_str_part_3() ->
    [
        [
            routine,
            "rt_str_append2_slow",
            [[a, val], [b, val]],
            '->',
            [val],
            [
                '$x9',
                [wa, ['val->i64', a], wb, ['val->i64', b]],
                [
                    'if',
                    ['or', ['!=', ['and', wa, 7], 2], ['!=', ['and', wb, 7], 2]],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    '$x9',
                    [la, [load, i64, ['i64->ptr', ['-', wa, 2]], 8], lb, [load, i64, ['i64->ptr', ['-', wb, 2]], 8]],
                    ['$x11', ['==', la, 0], ['call-void', "rt_sb_charge", 1], [ret, b]],
                    ['$x11', ['==', lb, 0], ['call-void', "rt_sb_charge", 1], [ret, a]],
                    ['call-void', "rt_sb_charge", ['+', 1, [shr, ['+', la, lb], 6]]],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc", ['+', la, lb]]],
                            [
                                '$x2',
                                oo,
                                ['-', ['val->i64', out], 2],
                                oa,
                                ['-', ['val->i64', a], 2],
                                ob,
                                ['-', ['val->i64', b], 2]
                            ]
                        ],
                        [
                            'if',
                            ['<', la, 64],
                            [
                                'let',
                                [[da, ptr, ['i64->ptr', ['+', oo, 16]]], [sa, ptr, ['i64->ptr', ['+', oa, 16]]], [k, i64, 0]],
                                [while, ['<=', ['+', k, 8], la], [store, i64, da, k, [load, i64, sa, k]], ['set!', k, ['+', k, 8]]],
                                [while, ['<', k, la], [store, i8, da, k, [load, i8, sa, k]], ['set!', k, ['+', k, 1]]]
                            ],
                            [memcpy, ['i64->ptr', ['+', oo, 16]], ['i64->ptr', ['+', oa, 16]], la]
                        ],
                        [
                            'if',
                            ['<', lb, 64],
                            [
                                'let',
                                [
                                    [db, ptr, ['i64->ptr', ['+', ['+', oo, 16], la]]],
                                    [sb, ptr, ['i64->ptr', ['+', ob, 16]]],
                                    [k, i64, 0]
                                ],
                                [while, ['<=', ['+', k, 8], lb], [store, i64, db, k, [load, i64, sb, k]], ['set!', k, ['+', k, 8]]],
                                [while, ['<', k, lb], [store, i8, db, k, [load, i8, sb, k]], ['set!', k, ['+', k, 1]]]
                            ],
                            [memcpy, ['i64->ptr', ['+', ['+', oo, 16], la]], ['i64->ptr', ['+', ob, 16]], lb]
                        ],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_string_append",
            [[argc, i64], [argv, ptr]],
            val,
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [tailcall, "rt_variadic_string_append", [nil], argc, ['ptr->i64', argv]]
            ],
            [
                '$x9',
                [tot, 0, i, 0],
                [
                    while,
                    ['<', i, argc],
                    [
                        'let',
                        [[ws, i64, ['val->i64', [loadx, val, argv, i, 8, 0]]]],
                        [
                            'if',
                            ['!=', ['and', ws, 7], 2],
                            [tailcall, "rt_variadic_string_append", [nil], argc, ['ptr->i64', argv]]
                        ],
                        ['$x23', tot, [load, i64, ['i64->ptr', ws], 6]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                ['if', ['==', tot, 0], [ret, [data, "rt_d_empty"]]],
                [
                    '$x8',
                    [cur, ['hp-get'], nxt, ['+', cur, ['and', ['+', tot, 24], -8]]],
                    [
                        'if',
                        ['or', ['u>', tot, 67108864], ['u>', nxt, ['hl-get']]],
                        [tailcall, "rt_variadic_string_append", [nil], argc, ['ptr->i64', argv]]
                    ],
                    ['hp-set', nxt],
                    [store, i64, ['i64->ptr', nxt], -8, 0],
                    ['$x3', ['i64->ptr', cur], 0, ['$x28', ['-', nxt, cur], 8, 16], 8, tot],
                    [tailcall, "rt_str_append_fill", cur, argc, ['ptr->i64', argv]]
                ]
            ]
        ],
        [
            routine,
            "rt_str_append_fill",
            [['$x7', dst, argc, argv]],
            val,
            [
                '$x9',
                [dw, dst, i, 0],
                [
                    while,
                    ['<', i, argc],
                    [
                        '$x8',
                        [ws, ['val->i64', [loadx, val, ['i64->ptr', argv], i, 8, 0]], n, [load, i64, ['i64->ptr', ws], 6]],
                        [
                            '$x12',
                            n,
                            [
                                'if',
                                ['u<=', n, 16],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['u<', n, 8],
                                        [
                                            'if',
                                            ['u<', n, 4],
                                            [
                                                'if',
                                                ['u<', n, 2],
                                                [store, i8, ['i64->ptr', dw], 16, [load, i8, ['i64->ptr', ws], 14]],
                                                [
                                                    progn,
                                                    [store, i16, ['i64->ptr', dw], 16, [load, i16, ['i64->ptr', ws], 14]],
                                                    [store, i16, ['i64->ptr', ['+', dw, n]], 14, [load, i16, ['i64->ptr', ['+', ws, n]], 12]]
                                                ]
                                            ],
                                            [
                                                progn,
                                                [store, i32, ['i64->ptr', dw], 16, [load, i32, ['i64->ptr', ws], 14]],
                                                [store, i32, ['i64->ptr', ['+', dw, n]], 12, [load, i32, ['i64->ptr', ['+', ws, n]], 10]]
                                            ]
                                        ],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', dw], 16, [load, i64, ['i64->ptr', ws], 14]],
                                            [store, i64, ['i64->ptr', ['+', dw, n]], 8, ['$x6', ['+', ws, n], 6]]
                                        ]
                                    ],
                                    ['$x23', dw, n]
                                ],
                                [
                                    '$x9',
                                    [off, 8, lim, ['-', n, 8]],
                                    [store, i64, ['i64->ptr', dw], 16, [load, i64, ['i64->ptr', ws], 14]],
                                    [store, i64, ['i64->ptr', ['+', dw, n]], 8, ['$x6', ['+', ws, n], 6]],
                                    [
                                        while,
                                        ['u<', off, lim],
                                        [store, i64, ['i64->ptr', ['+', dw, off]], 16, ['$x6', ['+', ws, off], 14]],
                                        ['set!', off, ['+', off, 8]]
                                    ],
                                    ['$x23', dw, ['+', lim, 8]]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, ['i64->val', ['or', dst, 2]]]
            ]
        ]
    ].

%% Core string and symbol routines rt_variadic_string_append through rt_str_join_fill0 (part 4 of 9 of xa-air-rt-core-str-routines).
% local
xa_air_rt_core_str_part_4() ->
    [
        [
            routine,
            "rt_variadic_string_append",
            [[args, val], ['$x7', argc, argv]],
            '->',
            [val],
            ['call-void', "rt_sb_charge", ['+', 1, argc]],
            [
                '$x9',
                [av, argv, tot, 0, i, 0],
                [
                    while,
                    ['<', i, argc],
                    [
                        'let*',
                        [[s, val, [call, "rt_variadic_arg", args, av, i]], [ws, i64, ['val->i64', s]]],
                        [
                            '$x11',
                            ['!=', ['and', ws, 7], 2],
                            [
                                'if',
                                ['>', argc, 1030],
                                ['call-void', "rt_err_expects", [data, "rt_d_efs_sapp"], ws],
                                ['call-void', "rt_err_not_str"]
                            ],
                            [ret, [nil]]
                        ],
                        ['$x23', tot, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                ['if', ['==', tot, 0], [ret, [data, "rt_d_empty"]]],
                ['call-void', "rt_sb_charge", [shr, ['if', ['u>', tot, 67108864], 67108864, tot], 6]],
                [
                    'let*',
                    [[out, val, [call, "rt_str_alloc", tot]], ['$x2', dst_off, 0, j, 0]],
                    [
                        while,
                        ['<', j, argc],
                        [
                            'let*',
                            [
                                [s, val, [call, "rt_variadic_arg", args, av, j]],
                                [
                                    '$x2',
                                    os,
                                    ['-', ['val->i64', s], 2],
                                    slen,
                                    [load, i64, ['i64->ptr', os], 8],
                                    oo,
                                    ['-', ['val->i64', out], 2]
                                ]
                            ],
                            [
                                'if',
                                ['>', slen, 0],
                                [
                                    'if',
                                    ['<', slen, 64],
                                    [
                                        'let',
                                        [
                                            [da, ptr, ['i64->ptr', ['+', ['+', oo, 16], dst_off]]],
                                            [sa, ptr, ['i64->ptr', ['+', os, 16]]],
                                            [k, i64, 0]
                                        ],
                                        [
                                            while,
                                            ['<=', ['+', k, 8], slen],
                                            [store, i64, da, k, [load, i64, sa, k]],
                                            ['set!', k, ['+', k, 8]]
                                        ],
                                        [while, ['<', k, slen], [store, i8, da, k, [load, i8, sa, k]], ['set!', k, ['+', k, 1]]]
                                    ],
                                    [memcpy, ['i64->ptr', ['+', ['+', oo, 16], dst_off]], ['i64->ptr', ['+', os, 16]], slen]
                                ]
                            ],
                            ['$x23', dst_off, slen],
                            ['set!', j, ['+', j, 1]]
                        ]
                    ],
                    [ret, out]
                ]
            ]
        ],
        [
            routine,
            "rt_b_string_join",
            [[lst, val], [sep, val]],
            val,
            [
                '$x16',
                ['or', ['!=', ['and', ['val->i64', sep], 7], 2], ['==', ['tc-load', sandbox], 2]],
                "rt_string_join_slow",
                lst,
                sep
            ],
            [
                '$x9',
                [c, ['val->i64', lst], cnt, 0, sum, 0],
                [
                    while,
                    ['==', ['and', c, 7], 1],
                    [
                        'let',
                        [[we, i64, ['val->i64', [load, val, ['i64->ptr', c], 7]]]],
                        ['$x16', ['!=', ['and', we, 7], 2], "rt_string_join_slow", lst, sep],
                        ['$x23', sum, [load, i64, ['i64->ptr', we], 6]],
                        ['set!', cnt, ['+', cnt, 1]],
                        ['set!', c, ['val->i64', [load, val, ['i64->ptr', c], 15]]]
                    ]
                ],
                ['$x16', ['!=', c, 7], "rt_string_join_slow", lst, sep],
                ['if', ['==', cnt, 0], [ret, [data, "rt_d_empty"]]],
                ['$x14', ['==', cnt, 1], [load, val, ['i64->ptr', ['val->i64', lst]], 7]],
                [
                    '$x9',
                    [tot, ['+', sum, ['*', ['-', cnt, 1], [load, i64, ['i64->ptr', ['val->i64', sep]], 6]]]],
                    ['if', ['==', tot, 0], [ret, [data, "rt_d_empty"]]],
                    [
                        '$x8',
                        [cur, ['hp-get'], nxt, ['+', cur, ['and', ['+', tot, 24], -8]]],
                        ['$x16', ['or', ['u>', tot, 67108864], ['u>', nxt, ['hl-get']]], "rt_string_join_slow", lst, sep],
                        ['hp-set', nxt],
                        [store, i64, ['i64->ptr', nxt], -8, 0],
                        ['$x3', ['i64->ptr', cur], 0, ['$x28', ['-', nxt, cur], 8, 16], 8, tot],
                        [
                            '$x13',
                            [load, i64, ['i64->ptr', ['val->i64', sep]], 6],
                            [tailcall, "rt_str_join_fill0", cur, ['val->i64', lst]]
                        ],
                        [tailcall, "rt_str_join_fill", cur, ['val->i64', lst], ['val->i64', sep]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_str_join_fill0",
            [['$x7', dst, c]],
            val,
            [
                'let',
                [[dp, ptr, ['i64->ptr', dst]], [cv, val, ['i64->val', c]]],
                [
                    while,
                    ['!=', ['val->i64', cv], 7],
                    [
                        'let',
                        [[wv, val, [load, val, cv, 7]]],
                        [
                            'if',
                            ['u<=', [load, i64, wv, 6], 16],
                            [
                                '$x9',
                                [n, [load, i64, wv, 6]],
                                [
                                    '$x12',
                                    n,
                                    [
                                        progn,
                                        [
                                            'if',
                                            ['u<', n, 8],
                                            [
                                                'if',
                                                ['u<', n, 4],
                                                [
                                                    'if',
                                                    ['u<', n, 2],
                                                    [store, i8, dp, 16, [load, i8, wv, 14]],
                                                    [
                                                        progn,
                                                        [store, i16, dp, 16, [load, i16, wv, 14]],
                                                        [store, i16, ['ptr+', dp, n], 14, [load, i16, ['i64->ptr', ['+', ['val->i64', wv], n]], 12]]
                                                    ]
                                                ],
                                                [
                                                    progn,
                                                    [store, i32, dp, 16, [load, i32, wv, 14]],
                                                    [store, i32, ['ptr+', dp, n], 12, [load, i32, ['i64->ptr', ['+', ['val->i64', wv], n]], 10]]
                                                ]
                                            ],
                                            [
                                                progn,
                                                [store, i64, dp, 16, [load, i64, wv, 14]],
                                                [store, i64, ['ptr+', dp, n], 8, ['$x6', ['+', ['val->i64', wv], n], 6]]
                                            ]
                                        ],
                                        ['set!', dp, ['ptr+', dp, n]]
                                    ]
                                ]
                            ],
                            [
                                '$x8',
                                [n, [load, i64, wv, 6], off, 8, lim, ['-', n, 8]],
                                [store, i64, dp, 16, [load, i64, wv, 14]],
                                [store, i64, ['ptr+', dp, n], 8, ['$x6', ['+', ['val->i64', wv], n], 6]],
                                [
                                    while,
                                    ['u<', off, lim],
                                    [store, i64, ['ptr+', dp, off], 16, ['$x6', ['+', ['val->i64', wv], off], 14]],
                                    ['set!', off, ['+', off, 8]]
                                ],
                                ['set!', dp, ['ptr+', dp, ['+', lim, 8]]]
                            ]
                        ]
                    ],
                    ['set!', cv, [load, val, cv, 15]]
                ],
                [ret, ['i64->val', ['or', dst, 2]]]
            ]
        ]
    ].

%% Core string and symbol routines rt_str_join_fill through rt_string_join_slow (part 5 of 9 of xa-air-rt-core-str-routines).
% local
xa_air_rt_core_str_part_5() ->
    [
        [
            routine,
            "rt_str_join_fill",
            [['$x7', dst, c, wsep]],
            val,
            [
                '$x9',
                [dw, dst],
                [
                    while,
                    ['==', 1, 1],
                    [
                        '$x8',
                        [we, ['val->i64', [load, val, ['i64->ptr', c], 7]], n, [load, i64, ['i64->ptr', we], 6]],
                        [
                            '$x12',
                            n,
                            [
                                'if',
                                ['u<=', n, 16],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['u<', n, 8],
                                        [
                                            'if',
                                            ['u<', n, 4],
                                            [
                                                'if',
                                                ['u<', n, 2],
                                                [store, i8, ['i64->ptr', dw], 16, [load, i8, ['i64->ptr', we], 14]],
                                                [
                                                    progn,
                                                    [store, i16, ['i64->ptr', dw], 16, [load, i16, ['i64->ptr', we], 14]],
                                                    [store, i16, ['i64->ptr', ['+', dw, n]], 14, [load, i16, ['i64->ptr', ['+', we, n]], 12]]
                                                ]
                                            ],
                                            [
                                                progn,
                                                [store, i32, ['i64->ptr', dw], 16, [load, i32, ['i64->ptr', we], 14]],
                                                [store, i32, ['i64->ptr', ['+', dw, n]], 12, [load, i32, ['i64->ptr', ['+', we, n]], 10]]
                                            ]
                                        ],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', dw], 16, ['$x6', we, 14]],
                                            [store, i64, ['i64->ptr', ['+', dw, n]], 8, ['$x6', ['+', we, n], 6]]
                                        ]
                                    ],
                                    ['$x23', dw, n]
                                ],
                                [
                                    '$x9',
                                    [off, 8, lim, ['-', n, 8]],
                                    [store, i64, ['i64->ptr', dw], 16, ['$x6', we, 14]],
                                    [store, i64, ['i64->ptr', ['+', dw, n]], 8, ['$x6', ['+', we, n], 6]],
                                    [
                                        while,
                                        ['u<', off, lim],
                                        [store, i64, ['i64->ptr', ['+', dw, off]], 16, ['$x6', ['+', we, off], 14]],
                                        ['set!', off, ['+', off, 8]]
                                    ],
                                    ['$x23', dw, ['+', lim, 8]]
                                ]
                            ]
                        ]
                    ],
                    ['set!', c, ['val->i64', [load, val, ['i64->ptr', c], 15]]],
                    ['if', ['==', c, 7], [break]],
                    [
                        '$x9',
                        [sl, [load, i64, ['i64->ptr', wsep], 6]],
                        [
                            'if',
                            ['u<=', sl, 16],
                            [
                                progn,
                                [
                                    'if',
                                    ['u<', sl, 8],
                                    [
                                        'if',
                                        ['u<', sl, 4],
                                        [
                                            'if',
                                            ['u<', sl, 2],
                                            [store, i8, ['i64->ptr', dw], 16, [load, i8, ['i64->ptr', wsep], 14]],
                                            [
                                                progn,
                                                [store, i16, ['i64->ptr', dw], 16, [load, i16, ['i64->ptr', wsep], 14]],
                                                [store, i16, ['i64->ptr', ['+', dw, sl]], 14, [load, i16, ['i64->ptr', ['+', wsep, sl]], 12]]
                                            ]
                                        ],
                                        [
                                            progn,
                                            [store, i32, ['i64->ptr', dw], 16, [load, i32, ['i64->ptr', wsep], 14]],
                                            [store, i32, ['i64->ptr', ['+', dw, sl]], 12, [load, i32, ['i64->ptr', ['+', wsep, sl]], 10]]
                                        ]
                                    ],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', dw], 16, ['$x6', wsep, 14]],
                                        [store, i64, ['i64->ptr', ['+', dw, sl]], 8, ['$x6', ['+', wsep, sl], 6]]
                                    ]
                                ],
                                ['$x23', dw, sl]
                            ],
                            [
                                '$x9',
                                [off, 8, lim, ['-', sl, 8]],
                                [store, i64, ['i64->ptr', dw], 16, ['$x6', wsep, 14]],
                                [store, i64, ['i64->ptr', ['+', dw, sl]], 8, ['$x6', ['+', wsep, sl], 6]],
                                [
                                    while,
                                    ['u<', off, lim],
                                    [store, i64, ['i64->ptr', ['+', dw, off]], 16, ['$x6', ['+', wsep, off], 14]],
                                    ['set!', off, ['+', off, 8]]
                                ],
                                ['$x23', dw, ['+', lim, 8]]
                            ]
                        ]
                    ]
                ],
                [ret, ['i64->val', ['or', dst, 2]]]
            ]
        ],
        [
            routine,
            "rt_string_join_slow",
            [[lst, val], [sep, val]],
            '->',
            [val],
            [
                'let',
                [[wsep, i64, ['val->i64', sep]]],
                ['if', ['!=', ['and', wsep, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                ['call-void', "rt_sb_charge", 1],
                [
                    'let',
                    [[cur, val, lst], ['$x2', sb, ['tc-load', sandbox], cnt, 0, sum, 0]],
                    [
                        while,
                        ['==', ['and', ['val->i64', cur], 7], 1],
                        ['if', ['==', sb, 2], ['call-void', "rt_sb_charge", 1]],
                        [
                            'let*',
                            [
                                [cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 1]]],
                                [el, val, [load, val, cp, 8]],
                                [we, i64, ['val->i64', el]]
                            ],
                            ['if', ['!=', ['and', we, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                            [
                                'let',
                                [[elen, i64, [load, i64, ['i64->ptr', ['-', we, 2]], 8]]],
                                ['set!', sum, ['+', sum, elen]],
                                ['set!', cnt, ['+', cnt, 1]],
                                ['set!', cur, [load, val, cp, 16]]
                            ]
                        ]
                    ],
                    ['if', ['!=', ['val->i64', cur], 7], [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]],
                    ['if', ['==', cnt, 0], [ret, [data, "rt_d_empty"]]],
                    ['if', ['==', cnt, 1], [ret, [load, val, ['i64->ptr', ['-', ['val->i64', lst], 1]], 8]]],
                    [
                        '$x8',
                        [seplen, ['$x6', ['-', ['val->i64', sep], 2], 8], tot, ['+', sum, ['*', ['-', cnt, 1], seplen]]],
                        ['if', ['==', tot, 0], [ret, [data, "rt_d_empty"]]],
                        [
                            'if',
                            ['==', sb, 2],
                            ['call-void', "rt_sb_charge", [shr, ['if', ['u>', tot, 67108864], 67108864, tot], 6]]
                        ],
                        [
                            'let',
                            [[out, val, [call, "rt_str_alloc", tot]], [dst_off, i64, 0], [c2, val, lst], [fst, i64, 1]],
                            [
                                while,
                                ['==', ['and', ['val->i64', c2], 7], 1],
                                [
                                    '$x13',
                                    fst,
                                    [
                                        '$x8',
                                        [
                                            os,
                                            ['-', ['val->i64', sep], 2],
                                            sl,
                                            [load, i64, ['i64->ptr', os], 8],
                                            oo,
                                            ['-', ['val->i64', out], 2]
                                        ],
                                        [
                                            'if',
                                            ['>', sl, 0],
                                            [memcpy, ['i64->ptr', ['+', ['+', oo, 16], dst_off]], ['i64->ptr', ['+', os, 16]], sl]
                                        ],
                                        ['$x23', dst_off, sl]
                                    ]
                                ],
                                ['set!', fst, 0],
                                [
                                    'let*',
                                    [
                                        [cp, ptr, ['i64->ptr', ['-', ['val->i64', c2], 1]]],
                                        [el, val, [load, val, cp, 8]],
                                        [tl, val, [load, val, cp, 16]],
                                        [
                                            '$x2',
                                            oe,
                                            ['-', ['val->i64', el], 2],
                                            el_len,
                                            [load, i64, ['i64->ptr', oe], 8],
                                            oo,
                                            ['-', ['val->i64', out], 2]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['>', el_len, 0],
                                        [memcpy, ['i64->ptr', ['+', ['+', oo, 16], dst_off]], ['i64->ptr', ['+', oe, 16]], el_len]
                                    ],
                                    ['$x23', dst_off, el_len],
                                    ['set!', c2, tl]
                                ]
                            ],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Core string and symbol routines rt_b_substring through rt_str_fill_at (part 6 of 9 of xa-air-rt-core-str-routines).
% local
xa_air_rt_core_str_part_6() ->
    [
        [
            routine,
            "rt_b_substring",
            [[s, val], [start, val], ['end', val]],
            val,
            [
                '$x16',
                [
                    'or',
                    [
                        '!=',
                        ['and', ['or', ['xor', ['val->i64', s], 2], ['or', ['val->i64', start], ['val->i64', 'end']]], 7],
                        0
                    ],
                    ['==', ['tc-load', sandbox], 2]
                ],
                "rt_substring_slow",
                s,
                start,
                'end'
            ],
            [
                '$x8',
                [
                    slen,
                    [load, i64, ['i64->ptr', ['val->i64', s]], 6],
                    si,
                    [sar, ['val->i64', start], 3],
                    ei,
                    [sar, ['val->i64', 'end'], 3]
                ],
                [
                    'if',
                    ['u>', si, slen],
                    [
                        'if',
                        ['<', si, 0],
                        [progn, ['set!', si, ['+', si, slen]], ['if', ['<', si, 0], ['set!', si, 0]]],
                        ['set!', si, slen]
                    ]
                ],
                [
                    'if',
                    ['u>', ei, slen],
                    [
                        'if',
                        ['<', ei, 0],
                        [progn, ['set!', ei, ['+', ei, slen]], ['if', ['<', ei, 0], ['set!', ei, 0]]],
                        ['set!', ei, slen]
                    ]
                ],
                [
                    '$x9',
                    [n, ['-', ei, si]],
                    ['if', ['<=', n, 0], [ret, [data, "rt_d_empty"]]],
                    ['if', ['==', n, slen], [ret, s]],
                    [
                        '$x8',
                        [cur, ['hp-get'], nxt, ['+', cur, ['and', ['+', n, 24], -8]], w, ['+', ['val->i64', s], si]],
                        ['$x16', ['or', ['u>', n, 67108864], ['u>', nxt, ['hl-get']]], "rt_substring_slow", s, start, 'end'],
                        ['hp-set', nxt],
                        [store, i64, ['i64->ptr', nxt], -8, 0],
                        ['$x3', ['i64->ptr', cur], 0, ['$x28', ['-', nxt, cur], 8, 16], 8, n],
                        [
                            'if',
                            ['u<=', n, 16],
                            [
                                'if',
                                ['u<', n, 8],
                                [
                                    'if',
                                    ['u<', n, 4],
                                    [
                                        'if',
                                        ['u<', n, 2],
                                        [
                                            progn,
                                            [store, i8, ['i64->ptr', cur], 16, [load, i8, ['i64->ptr', w], 14]],
                                            [ret, ['i64->val', ['or', cur, 2]]]
                                        ],
                                        [
                                            progn,
                                            [store, i16, ['i64->ptr', cur], 16, [load, i16, ['i64->ptr', w], 14]],
                                            [store, i16, ['i64->ptr', ['+', cur, n]], 14, [load, i16, ['i64->ptr', ['+', w, n]], 12]],
                                            [ret, ['i64->val', ['or', cur, 2]]]
                                        ]
                                    ],
                                    [
                                        progn,
                                        [store, i32, ['i64->ptr', cur], 16, [load, i32, ['i64->ptr', w], 14]],
                                        [store, i32, ['i64->ptr', ['+', cur, n]], 12, [load, i32, ['i64->ptr', ['+', w, n]], 10]],
                                        [ret, ['i64->val', ['or', cur, 2]]]
                                    ]
                                ],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', cur], 16, [load, i64, ['i64->ptr', w], 14]],
                                    [store, i64, ['i64->ptr', ['+', cur, n]], 8, ['$x6', ['+', w, n], 6]],
                                    [ret, ['i64->val', ['or', cur, 2]]]
                                ]
                            ]
                        ],
                        [tailcall, "rt_str_fill_long", cur, w, n]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_str_fill_long",
            [['$x7', dst, w, n]],
            val,
            [
                'if',
                ['u>=', n, 64],
                [memcpy, ['i64->ptr', ['+', dst, 16]], ['i64->ptr', ['+', w, 14]], n],
                [
                    '$x9',
                    [off, 8, lim, ['-', n, 8]],
                    [store, i64, ['i64->ptr', dst], 16, [load, i64, ['i64->ptr', w], 14]],
                    [store, i64, ['i64->ptr', ['+', dst, n]], 8, ['$x6', ['+', w, n], 6]],
                    [
                        while,
                        ['u<', off, lim],
                        [store, i64, ['i64->ptr', ['+', dst, off]], 16, ['$x6', ['+', w, off], 14]],
                        ['set!', off, ['+', off, 8]]
                    ]
                ]
            ],
            [ret, ['i64->val', ['or', dst, 2]]]
        ],
        [
            routine,
            "rt_str_fill_at",
            [['$x7', dst, d, w, n]],
            val,
            [
                'if',
                ['u<=', n, 16],
                [
                    'if',
                    ['u<', n, 8],
                    [
                        'if',
                        ['u<', n, 4],
                        [
                            'if',
                            ['u<', n, 2],
                            [store, i8, ['i64->ptr', d], 16, [load, i8, ['i64->ptr', w], 14]],
                            [
                                progn,
                                [store, i16, ['i64->ptr', d], 16, [load, i16, ['i64->ptr', w], 14]],
                                [store, i16, ['i64->ptr', ['+', d, n]], 14, [load, i16, ['i64->ptr', ['+', w, n]], 12]]
                            ]
                        ],
                        [
                            progn,
                            [store, i32, ['i64->ptr', d], 16, [load, i32, ['i64->ptr', w], 14]],
                            [store, i32, ['i64->ptr', ['+', d, n]], 12, [load, i32, ['i64->ptr', ['+', w, n]], 10]]
                        ]
                    ],
                    [
                        progn,
                        [store, i64, ['i64->ptr', d], 16, [load, i64, ['i64->ptr', w], 14]],
                        [store, i64, ['i64->ptr', ['+', d, n]], 8, ['$x6', ['+', w, n], 6]]
                    ]
                ],
                [
                    'if',
                    ['u>=', n, 64],
                    [memcpy, ['i64->ptr', ['+', d, 16]], ['i64->ptr', ['+', w, 14]], n],
                    [
                        '$x9',
                        [off, 8, lim, ['-', n, 8]],
                        [store, i64, ['i64->ptr', d], 16, [load, i64, ['i64->ptr', w], 14]],
                        [store, i64, ['i64->ptr', ['+', d, n]], 8, ['$x6', ['+', w, n], 6]],
                        [
                            while,
                            ['u<', off, lim],
                            [store, i64, ['i64->ptr', ['+', d, off]], 16, ['$x6', ['+', w, off], 14]],
                            ['set!', off, ['+', off, 8]]
                        ]
                    ]
                ]
            ],
            [ret, ['i64->val', ['or', dst, 2]]]
        ]
    ].

%% Core string and symbol routines rt_substring_slow through rt_b_string_downcase (part 7 of 9 of xa-air-rt-core-str-routines).
% local
xa_air_rt_core_str_part_7() ->
    [
        [
            routine,
            "rt_substring_slow",
            [[s, val], [start, val], ['end', val]],
            '->',
            [val],
            [
                '$x9',
                [ws, ['val->i64', s], w1, ['val->i64', start], w2, ['val->i64', 'end']],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'if',
                    ['or', ['!=', ['and', w1, 7], 0], ['!=', ['and', w2, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    '$x8',
                    [slen, [load, i64, ['i64->ptr', ['-', ws, 2]], 8], si, [sar, w1, 3], ei, [sar, w2, 3]],
                    ['$x15', ['<', si, 0], si, ['+', si, slen]],
                    ['if', ['<', si, 0], ['set!', si, 0]],
                    ['if', ['>', si, slen], ['set!', si, slen]],
                    ['$x15', ['<', ei, 0], ei, ['+', ei, slen]],
                    ['if', ['<', ei, 0], ['set!', ei, 0]],
                    ['if', ['>', ei, slen], ['set!', ei, slen]],
                    [
                        'let',
                        [[sub_len, i64, ['-', ei, si]]],
                        ['$x11', ['<=', sub_len, 0], ['call-void', "rt_sb_charge", 1], [ret, [data, "rt_d_empty"]]],
                        ['call-void', "rt_sb_charge", ['+', 1, [shr, sub_len, 6]]],
                        ['if', ['==', sub_len, slen], [ret, s]],
                        [
                            'let*',
                            [
                                [out, val, [call, "rt_str_alloc_any", sub_len]],
                                ['$x2', oo, ['-', ['val->i64', out], 2], os, ['-', ['val->i64', s], 2]]
                            ],
                            [memcpy, ['i64->ptr', ['+', oo, 16]], ['i64->ptr', ['+', ['+', os, 16], si]], sub_len],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_string_downcase_slow",
            [[s, val]],
            '->',
            [val],
            [
                '$x8',
                [ws, ['val->i64', s], slen, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                ['call-void', "rt_sb_charge", ['+', 1, [shr, slen, 6]]],
                ['if', ['==', slen, 0], [ret, [data, "rt_d_empty"]]],
                [
                    'let',
                    [
                        [sp, ptr, ['i64->ptr', ['+', ['-', ws, 2], 16]]],
                        [
                            '$x2',
                            m80,
                            -9187201950435737472,
                            c3f,
                            4557430888798830399,
                            c25,
                            2676586395008836901,
                            has_up,
                            0,
                            si,
                            0
                        ]
                    ],
                    [
                        while,
                        ['<=', ['+', si, 8], slen],
                        [
                            '$x9',
                            [w, [load, i64, sp, si]],
                            [
                                '$x13',
                                ['and', w, m80],
                                ['$x12', ['and', ['xor', ['+', w, c3f], ['+', w, c25]], m80], [progn, ['set!', has_up, 1], [break]]],
                                [
                                    '$x9',
                                    [e8, ['+', si, 8], j, si],
                                    [
                                        while,
                                        ['<', j, e8],
                                        [
                                            'let',
                                            [[c, i64, [zext, i64, [load, i8, sp, j]]]],
                                            ['$x11', ['u<', ['-', c, 65], 26], ['set!', has_up, 1], [break]]
                                        ],
                                        ['set!', j, ['+', j, 1]]
                                    ],
                                    ['$x12', has_up, [break]]
                                ]
                            ]
                        ],
                        ['$x23', si, 8]
                    ],
                    [
                        '$x13',
                        has_up,
                        [
                            while,
                            ['<', si, slen],
                            ['$x9', [c, ['$x5', sp, si]], ['$x11', ['u<', ['-', c, 65], 26], ['set!', has_up, 1], [break]]],
                            ['set!', si, ['+', si, 1]]
                        ]
                    ],
                    ['$x13', has_up, [ret, s]]
                ],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc_any", slen]],
                        [
                            '$x2',
                            oo,
                            ['+', ['-', ['val->i64', out], 2], 16],
                            os,
                            ['+', ['-', ['val->i64', s], 2], 16],
                            m80,
                            -9187201950435737472,
                            c3f,
                            4557430888798830399,
                            c25,
                            2676586395008836901,
                            i,
                            0
                        ]
                    ],
                    [
                        while,
                        ['<=', ['+', i, 8], slen],
                        [
                            '$x9',
                            [w, ['$x6', ['+', os, i], 0]],
                            [
                                '$x13',
                                ['and', w, m80],
                                [
                                    'let',
                                    [[up, i64, ['and', ['xor', ['+', w, c3f], ['+', w, c25]], m80]]],
                                    [store, i64, ['i64->ptr', ['+', oo, i]], 0, ['or', w, [shr, up, 2]]]
                                ],
                                [
                                    '$x9',
                                    [e8, ['+', i, 8], j, i],
                                    [
                                        while,
                                        ['<', j, e8],
                                        [
                                            '$x9',
                                            [c, ['$x5', ['i64->ptr', os], j]],
                                            ['if', ['u<', ['-', c, 65], 26], ['set!', c, ['+', c, 32]]],
                                            ['$x4', ['i64->ptr', oo], j, c],
                                            ['set!', j, ['+', j, 1]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 8]]
                    ],
                    [
                        while,
                        ['<', i, slen],
                        [
                            '$x9',
                            [c, ['$x5', ['i64->ptr', os], i]],
                            ['if', ['u<', ['-', c, 65], 26], ['set!', c, ['+', c, 32]]],
                            ['$x4', ['i64->ptr', oo], i, c],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [ret, out]
                ]
            ]
        ],
        [
            routine,
            "rt_b_string_downcase",
            [[s, val]],
            val,
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', ws, 7], 2], [tailcall, "rt_err_not_str_val"]],
                ['$x16', ['==', ['tc-load', sandbox], 2], "rt_string_downcase_slow", s],
                [
                    'let',
                    [[slen, i64, [load, i64, ['i64->ptr', ws], 6]]],
                    ['if', ['==', slen, 0], [ret, [data, "rt_d_empty"]]],
                    [
                        'let',
                        [[sp, ptr, ['i64->ptr', ['+', ws, 14]]], [w, i64, 0]],
                        [
                            'if',
                            ['u<=', slen, 8],
                            ['set!', w, ['and', [load, i64, sp, 0], [shr, -1, [shl, ['-', 8, slen], 3]]]],
                            [
                                '$x9',
                                [si, 0, lim, ['-', slen, 8]],
                                [
                                    while,
                                    ['u<', si, lim],
                                    [
                                        '$x8',
                                        [cw, [load, i64, sp, si], lo, ['and', cw, 9187201950435737471]],
                                        [
                                            '$x12',
                                            [
                                                'and',
                                                ['and', ['xor', ['+', lo, 4557430888798830399], ['+', lo, 2676586395008836901]], ['xor', cw, -1]],
                                                -9187201950435737472
                                            ],
                                            [tailcall, "rt_string_downcase_slow", s]
                                        ]
                                    ],
                                    ['$x23', si, 8]
                                ],
                                ['set!', w, [load, i64, sp, lim]]
                            ]
                        ],
                        [
                            '$x9',
                            [lo, ['and', w, 9187201950435737471]],
                            [
                                '$x12',
                                [
                                    'and',
                                    ['and', ['xor', ['+', lo, 4557430888798830399], ['+', lo, 2676586395008836901]], ['xor', w, -1]],
                                    -9187201950435737472
                                ],
                                [tailcall, "rt_string_downcase_slow", s]
                            ]
                        ],
                        [ret, s]
                    ]
                ]
            ]
        ]
    ].

%% Core string and symbol routines rt_b_string_ref through rt_b_str (part 8 of 9 of xa-air-rt-core-str-routines).
% local
xa_air_rt_core_str_part_8() ->
    [
        [
            routine,
            "rt_b_string_ref",
            [[s, val], [idx, val]],
            '->',
            [val],
            [
                '$x9',
                [ws, ['val->i64', s], wi, ['val->i64', idx]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                ['$x11', ['!=', ['and', wi, 7], 0], ['call-void', "rt_err_not_num"], [ret, [nil]]],
                [
                    '$x8',
                    [slen, [load, i64, ['i64->ptr', ['-', ws, 2]], 8], i, [sar, wi, 3]],
                    ['if', ['<', i, 0], ['set!', i, ['+', i, slen]]],
                    ['if', ['or', ['<', i, 0], ['>=', i, slen]], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc", 1]],
                            ['$x2', os, ['-', ['val->i64', s], 2], oo, ['-', ['val->i64', out], 2]],
                            [b, i8, [load, i8, ['i64->ptr', ['+', os, 16]], i]]
                        ],
                        [store, i8, ['i64->ptr', ['+', oo, 16]], 0, b],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_char_code",
            [[s, val]],
            val,
            [
                'let',
                [[w, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', w, 7], 2], [tailcall, "rt_err_not_str_val"]],
                [
                    '$x9',
                    [slen, [load, i64, ['i64->ptr', w], 6]],
                    ['if', ['<=', slen, 0], [ret, ['i64->val', 0]]],
                    ['let', [[b, i8, [load, i8, ['i64->ptr', w], 14]]], [ret, ['fix-word', [shl, [zext, i64, b], 3]]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_symbol_to_string",
            [[sym, val]],
            val,
            [
                '$x9',
                [w, ['val->i64', sym]],
                ['$x13', ['and', ['-', w, 3], 7], [ret, [load, val, ['i64->ptr', w], 5]]],
                ['if', ['==', w, 7], [ret, [data, "rt_d_nil"]]],
                ['if', ['==', w, ['val->i64', ['$alien:sym:true']]], [ret, [data, "rt_d_t"]]],
                [tailcall, "rt_err_type_val"]
            ]
        ],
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
                    'let*',
                    [['$x2', os, ['-', ws, 2], slen, [load, i64, ['i64->ptr', os], 8]]],
                    [
                        'if',
                        ['==', slen, 1],
                        [
                            '$x9',
                            [c0, ['$x5', ['i64->ptr', ['+', os, 16]], 0]],
                            [
                                'if',
                                ['or', ['==', c0, 116], ['==', c0, 84]],
                                [
                                    'let',
                                    [[tv, i64, ['val->i64', ['$alien:sym:true']]]],
                                    ['if', ['!=', tv, 7], [ret, ['i64->val', tv]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        '$x9',
                        [h, -3750763034362895579, i, 0],
                        [
                            while,
                            ['<', i, slen],
                            [
                                '$x9',
                                [c, ['$x5', ['i64->ptr', ['+', os, 16]], i]],
                                ['if', ['and', ['>=', c, 65], ['<=', c, 90]], ['set!', c, ['+', c, 32]]],
                                ['set!', h, ['*', ['xor', h, c], 1099511628211]],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ],
                        [
                            'let',
                            [[cur, i64, ['tc-load', 'weak-sym-head']]],
                            [
                                while,
                                ['!=', cur, 0],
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
                                                [eq_p, 1, k, 0],
                                                [
                                                    while,
                                                    ['<', k, slen],
                                                    [
                                                        '$x9',
                                                        [c1, ['$x5', ['i64->ptr', ['+', os, 16]], k], c2, ['$x5', ['i64->ptr', ['+', no, 16]], k]],
                                                        ['$x15', ['and', ['>=', c1, 65], ['<=', c1, 90]], c1, ['+', c1, 32]],
                                                        ['if', ['!=', c1, c2], [progn, ['set!', eq_p, 0], [break]]],
                                                        ['set!', k, ['+', k, 1]]
                                                    ]
                                                ],
                                                ['if', ['!=', eq_p, 0], [ret, ['i64->val', ['or', cur, 3]]]]
                                            ]
                                        ]
                                    ]
                                ],
                                ['set!', cur, [load, i64, ['i64->ptr', cur], 24]]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [nm, val, [call, "rt_b_string_downcase", s]],
                                [p, i64, [call, "rt_alloc", 32]],
                                [pp, ptr, ['i64->ptr', p]],
                                [head, i64, ['tc-load', 'weak-sym-head']]
                            ],
                            [store, i64, pp, 0, 8216],
                            [store, val, pp, 8, nm],
                            ['$x3', pp, 16, h, 24, head],
                            ['tc-store', 'weak-sym-head', p],
                            [ret, ['i64->val', ['or', p, 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_intern_buf",
            [['$x7', buf, n]],
            '->',
            [val],
            [
                'let',
                [[s, val, [call, "rt_str_alloc", n]]],
                [
                    'if',
                    ['>', n, 0],
                    [
                        'let',
                        [[os, i64, ['-', ['val->i64', s], 2]]],
                        [memcpy, ['i64->ptr', ['+', os, 16]], ['i64->ptr', buf], n]
                    ]
                ],
                [tailcall, "rt_b_string_to_symbol", s]
            ]
        ],
        [
            routine,
            "rt_b_sym",
            [[x, val]],
            '->',
            [val],
            [
                'let',
                [[tg, i64, ['and', ['val->i64', x], 7]]],
                ['if', ['==', tg, 3], [ret, x]],
                ['if', ['==', tg, 2], [tailcall, "rt_b_string_to_symbol", x]],
                ['call-void', "rt_err_user"],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_b_str",
            [[x, val]],
            '->',
            [val],
            [
                '$x8',
                [w, ['val->i64', x], tg, ['and', w, 7]],
                ['if', ['==', tg, 2], [ret, x]],
                ['if', ['==', tg, 0], [tailcall, "rt_b_number_to_string", x]],
                ['if', ['or', ['==', tg, 3], ['==', w, 7]], [tailcall, "rt_b_symbol_to_string", x]],
                [tailcall, "rt_b_format_sexp", x]
            ]
        ]
    ].

%% Core string and symbol routines rt_b_number_to_string through rt_b_int (part 9 of 9 of xa-air-rt-core-str-routines).
% local
xa_air_rt_core_str_part_9() ->
    [
        [
            routine,
            "rt_b_number_to_string",
            [[n, val]],
            '->',
            [val],
            [
                'let',
                [[w, i64, ['val->i64', n]]],
                ['if', ['!=', ['and', w, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    '$x8',
                    [
                        x,
                        [sar, w, 3],
                        neg,
                        ['if', ['<', x, 0], 1, 0],
                        u,
                        ['if', ['<', x, 0], ['-', 0, x], x],
                        tmp,
                        u,
                        nd,
                        1
                    ],
                    [while, ['u>=', tmp, 10], ['set!', nd, ['+', nd, 1]], ['set!', tmp, [udiv, tmp, 10]]],
                    [
                        'let*',
                        [
                            [tot, i64, ['+', nd, neg]],
                            [out, val, [call, "rt_str_alloc", tot]],
                            ['$x2', oo, ['-', ['val->i64', out], 2], idx, ['-', tot, 1]]
                        ],
                        [
                            while,
                            ['u>=', u, 10],
                            [
                                '$x9',
                                [d, ['+', [urem, u, 10], 48]],
                                ['$x4', ['i64->ptr', ['+', oo, 16]], idx, d],
                                ['set!', u, [udiv, u, 10]],
                                ['set!', idx, ['-', idx, 1]]
                            ]
                        ],
                        ['$x4', ['i64->ptr', ['+', oo, 16]], idx, ['+', u, 48]],
                        ['if', ['!=', neg, 0], [store, i8, ['i64->ptr', ['+', oo, 16]], 0, [trunc, i8, 45]]],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_string_to_number",
            [[s, val]],
            val,
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    '$x8',
                    [os, ['-', ws, 2], slen, [load, i64, ['i64->ptr', os], 8], i, 0, sign, 1],
                    [
                        while,
                        ['<', i, slen],
                        [
                            '$x9',
                            [c, ['$x5', ['i64->ptr', ['+', os, 16]], i]],
                            [
                                'if',
                                ['or', ['==', c, 32], ['==', c, 10], ['==', c, 9], ['==', c, 13]],
                                ['set!', i, ['+', i, 1]],
                                [break]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['<', i, slen],
                        [
                            '$x9',
                            [c, ['$x5', ['i64->ptr', ['+', os, 16]], i]],
                            [
                                'if',
                                ['==', c, 45],
                                [progn, ['set!', sign, -1], ['set!', i, ['+', i, 1]]],
                                ['if', ['==', c, 43], ['set!', i, ['+', i, 1]]]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[acc, i64, 0]],
                        [
                            while,
                            ['<', i, slen],
                            [
                                '$x9',
                                [d, ['-', ['$x5', ['i64->ptr', ['+', os, 16]], i], 48]],
                                ['if', ['or', ['<', d, 0], ['>', d, 9]], [break]],
                                ['set!', acc, ['+', ['*', acc, 10], d]],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ],
                        [ret, ['fix-word', [shl, ['*', acc, sign], 3]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_int",
            [[x, val]],
            val,
            [
                'let',
                [[tg, i64, ['and', ['val->i64', x], 7]]],
                ['if', ['==', tg, 0], [ret, x]],
                ['if', ['==', tg, 2], [tailcall, "rt_b_string_to_number", x]],
                ['call-void', "rt_err_not_num"],
                [ret, [nil]]
            ]
        ]
    ].

%% Returns M4a core string allocation, indexing, concatenation, downcasing, symbol interning, and number/string conversions.
%% Raw compacted core string/symbol routines.
% local
xa_air_rt_core_str_raw() ->
    _Th1 = xa_air_rt_core_str_part_9(),
    _Th2 = xa_append_fast(xa_air_rt_core_str_part_8(), _Th1),
    _Th3 = xa_append_fast(xa_air_rt_core_str_part_7(), _Th2),
    _Th4 = xa_append_fast(xa_air_rt_core_str_part_6(), _Th3),
    _Th5 = xa_append_fast(xa_air_rt_core_str_part_5(), _Th4),
    _Th6 = xa_append_fast(xa_air_rt_core_str_part_4(), _Th5),
    _Th7 = xa_append_fast(xa_air_rt_core_str_part_3(), _Th6),
    _Th8 = xa_append_fast(xa_air_rt_core_str_part_2(), _Th7),
    xa_append_fast(xa_air_rt_core_str_part_1(), _Th8).

%% Public export assembling core string/symbol routines (eagerly expanded).
xa_air_rt_core_str_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_core_str_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Lazy core string/symbol routines keeping compacted bodies unexpanded until reachable.
xa_air_rt_core_str_routines_lazy() ->
    xa_air_rt_w1n_lazy_list(xa_air_rt_core_str_raw(), w2p, nil, nil).

%% Core vector, formatting and printing routines rt_vec_slow through rt_vec_ref_raw (part 1 of 5 of xa-air-rt-core-vec-io-routines).
% local
xa_air_rt_core_vec_io_part_1() ->
    [
        [
            routine,
            "rt_vec_slow",
            [[argc, i64], [argv, ptr]],
            val,
            ['if', ['u>', argc, 33554432], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
            [
                'let*',
                [
                    ['$x2', av, ['ptr->i64', argv], totb, ['+', 16, [shl, argc, 3]], p, [call, "rt_alloc", totb]],
                    [pp, ptr, ['i64->ptr', p]]
                ],
                ['$x3', pp, 0, ['or', [shl, totb, 8], 104], 8, argc],
                ['if', ['>', argc, 0], [memcpy, ['i64->ptr', ['+', p, 16]], ['i64->ptr', av], [shl, argc, 3]]],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ],
        [
            routine,
            "rt_b_vec",
            [[argc, i64], [argv, ptr]],
            val,
            ['$x16', ['u>', argc, 33554432], "rt_vec_slow", argc, argv],
            [
                '$x8',
                [bytes, [shl, argc, 3], totb, ['+', 16, bytes], cur, ['hp-get'], nxt, ['+', cur, totb]],
                ['$x16', ['u>', nxt, ['hl-get']], "rt_vec_slow", argc, argv],
                ['hp-set', nxt],
                [
                    'let',
                    [[pp, ptr, ['i64->ptr', cur]]],
                    ['$x3', pp, 0, ['or', [shl, totb, 8], 104], 8, argc],
                    [
                        'if',
                        ['u>=', bytes, 32],
                        [
                            'let',
                            [[dp, ptr, ['ptr+', pp, 16]], [sp, ptr, argv], [end32, i64, ['-', nxt, 32]]],
                            [
                                while,
                                ['u<', ['ptr->i64', dp], end32],
                                [store, val, dp, 0, [load, val, sp, 0]],
                                [store, val, dp, 8, [load, val, sp, 8]],
                                [store, val, dp, 16, [load, val, sp, 16]],
                                [store, val, dp, 24, [load, val, sp, 24]],
                                ['$x10', dp, ['ptr+', dp, 32], sp, ['ptr+', sp, 32]]
                            ],
                            [
                                'let',
                                [[ts, ptr, ['ptr+', argv, ['-', bytes, 32]]], [td, ptr, ['i64->ptr', end32]]],
                                [store, val, td, 0, [load, val, ts, 0]],
                                [store, val, td, 8, [load, val, ts, 8]],
                                [store, val, td, 16, [load, val, ts, 16]],
                                [store, val, td, 24, [load, val, ts, 24]]
                            ]
                        ],
                        [
                            '$x11',
                            ['>', bytes, 0],
                            [store, val, pp, 16, [load, val, argv, 0]],
                            [
                                '$x11',
                                ['u>=', bytes, 16],
                                [store, val, pp, 24, [load, val, argv, 8]],
                                ['if', ['==', bytes, 24], [store, val, pp, 32, [load, val, argv, 16]]]
                            ]
                        ]
                    ],
                    [ret, ['i64->val', ['or', cur, 5]]]
                ]
            ]
        ],
        [
            routine,
            "rt_vec2_slow",
            [[a, val], [b, val]],
            val,
            [
                'let*',
                [[p, i64, [call, "rt_alloc", 32]], [pp, ptr, ['i64->ptr', p]]],
                ['$x3', pp, 0, 8296, 8, 2],
                [store, val, pp, 16, a],
                [store, val, pp, 24, b],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ],
        [
            routine,
            "rt_b_vec2",
            [[a, val], [b, val]],
            val,
            [
                '$x8',
                [cur, ['hp-get'], nxt, ['+', cur, 32]],
                [
                    'if',
                    ['u<=', nxt, ['hl-get']],
                    [
                        progn,
                        ['hp-set', nxt],
                        [
                            'let',
                            [[pp, ptr, ['i64->ptr', cur]]],
                            ['$x3', pp, 0, 8296, 8, 2],
                            [store, val, pp, 16, a],
                            [store, val, pp, 24, b],
                            [ret, ['i64->val', ['or', cur, 5]]]
                        ]
                    ],
                    [tailcall, "rt_vec2_slow", a, b]
                ]
            ]
        ],
        [
            routine,
            "rt_b_vec_len",
            [[v, val]],
            val,
            [
                'let',
                [[w, i64, ['val->i64', v]]],
                ['if', ['!=', ['and', w, 7], 5], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                [
                    '$x8',
                    [hdr, [load, i64, ['i64->ptr', ['-', w, 5]], 0], sub, ['and', hdr, 248]],
                    ['if', ['or', ['==', sub, 120], ['==', sub, 152]], [ret, ['fix-word', ['-', [shr, hdr, 8], 8]]]],
                    ['if', ['!=', sub, 104], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    [ret, ['fix-word', [shl, [load, i64, ['i64->ptr', ['-', w, 5]], 8], 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_f64_box",
            [[x, f64]],
            val,
            [
                '$x8',
                [cur, ['hp-get'], nxt, ['+', cur, 16]],
                [
                    'if',
                    ['u<=', nxt, ['hl-get']],
                    [
                        progn,
                        ['hp-set', nxt],
                        [
                            'let',
                            [[pp, ptr, ['i64->ptr', cur]]],
                            [store, i64, pp, 0, 4312],
                            [store, f64, pp, 8, x],
                            [ret, ['i64->val', ['or', cur, 5]]]
                        ]
                    ],
                    [tailcall, "rt_f64_box_slow", x]
                ]
            ]
        ],
        [
            routine,
            "rt_f64_box_slow",
            [[x, f64]],
            val,
            [
                'let*',
                [['$x2', bits, ['f64->bits', x], p, [call, "rt_alloc", 16]], [pp, ptr, ['i64->ptr', p]]],
                ['$x3', pp, 0, 4312, 8, bits],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ],
        [
            routine,
            "rt_b_vec_ref",
            [[v, val], [idx, val]],
            val,
            [
                '$x9',
                [wv, ['val->i64', v], wi, ['val->i64', idx]],
                [
                    '$x11',
                    ['!=', ['and', wv, 7], 5],
                    ['call-void', "rt_err_expects", [data, "rt_d_ef_vref"], wv],
                    [ret, [nil]]
                ],
                [
                    'let',
                    [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', wv, 5]], 0], 248]]],
                    ['if', ['==', sub, 120], [tailcall, "rt_vec_ref_raw", v, idx, 0]],
                    ['if', ['==', sub, 152], [tailcall, "rt_vec_ref_raw", v, idx, 1]],
                    [
                        '$x11',
                        ['!=', sub, 104],
                        ['call-void', "rt_err_expects", [data, "rt_d_ef_vref"], wv],
                        [ret, [nil]]
                    ],
                    ['if', ['!=', ['and', wi, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    [
                        '$x8',
                        [n, [load, i64, ['i64->ptr', ['-', wv, 5]], 8], i, [sar, wi, 3]],
                        ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                        ['$x11', ['or', ['<', i, 0], ['>=', i, n]], ['call-void', "rt_prim_oob"], [ret, [nil]]],
                        [ret, [loadx, val, ['i64->ptr', ['-', wv, 5]], i, 8, 16]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_vec_ref_raw",
            [[col, val], [idx, val], [is_i64, i64]],
            '->',
            [val],
            [
                '$x8',
                [
                    oc,
                    ['-', ['val->i64', col], 5],
                    hdr,
                    ['$x6', oc, 0],
                    n,
                    [shr, ['-', [shr, hdr, 8], 8], 3],
                    wi,
                    ['val->i64', idx],
                    i,
                    [sar, wi, 3]
                ],
                ['if', ['!=', ['and', wi, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                ['$x11', ['or', ['<', i, 0], ['>=', i, n]], ['call-void', "rt_prim_oob"], [ret, [nil]]],
                ['if', ['==', i, 0], [ret, [load, val, ['i64->ptr', oc], 8]]],
                [
                    'if',
                    ['!=', is_i64, 0],
                    [tailcall, "rt_i64_to_val", [loadx, i64, ['i64->ptr', oc], i, 8, 8]],
                    [tailcall, "rt_f64_box", [loadx, f64, ['i64->ptr', oc], i, 8, 8]]
                ]
            ]
        ]
    ].

%% Core vector, formatting and printing routines rt_try_unbox_i64 through rt_b_at (part 2 of 5 of xa-air-rt-core-vec-io-routines).
% local
xa_air_rt_core_vec_io_part_2() ->
    [
        [
            routine,
            "rt_try_unbox_i64",
            [[x, val]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                '$x8',
                [w, ['val->i64', x], tag, ['and', w, 7]],
                ['if', ['==', tag, 0], [ret, [sar, w, 3], 1]],
                ['if', ['!=', tag, 6], [ret, 0, 0]],
                [
                    'let*',
                    [[p, ptr, ['i64->ptr', ['-', w, 6]]], [n, i64, [load, i64, p, 16]]],
                    ['if', ['u>', n, 2], [ret, 0, 0]],
                    [
                        '$x9',
                        [mag, ['if', ['>', n, 0], [zext, i64, [load, i32, p, 24]], 0]],
                        ['$x15', ['==', n, 2], mag, ['$x20', mag, [zext, i64, [load, i32, p, 28]], 32]],
                        [
                            '$x11',
                            ['<', [load, i64, p, 8], 0],
                            ['if', ['u>', mag, -9223372036854775808], [ret, 0, 0]],
                            [ret, ['-', 0, mag], 1]
                        ],
                        ['if', ['<', mag, 0], [ret, 0, 0]],
                        [ret, mag, 1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_vec_set_raw",
            [[v, val], [idx, val], [replacement, val], [sub, i64]],
            '->',
            [val],
            [
                '$x8',
                [
                    totb,
                    [shr, [load, i64, ['i64->ptr', ['-', ['val->i64', v], 5]], 0], 8],
                    n,
                    [shr, ['-', totb, 8], 3],
                    wi,
                    ['val->i64', idx],
                    i,
                    [sar, wi, 3],
                    raw_bits,
                    0,
                    raw_ok,
                    0
                ],
                ['if', ['!=', ['and', wi, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                ['$x11', ['or', ['<', i, 0], ['>=', i, n]], ['call-void', "rt_prim_oob"], [ret, [nil]]],
                [
                    'if',
                    ['>', i, 0],
                    [
                        'if',
                        ['==', sub, 152],
                        [
                            'let-mv',
                            [[bits, i64], [ok, i64]],
                            [call, "rt_try_unbox_i64", replacement],
                            ['$x10', raw_bits, bits, raw_ok, ok]
                        ],
                        [
                            '$x9',
                            [w, ['val->i64', replacement]],
                            [
                                'if',
                                ['==', ['and', w, 7], 5],
                                [
                                    'let',
                                    [[p, ptr, ['i64->ptr', ['-', w, 5]]]],
                                    [
                                        '$x11',
                                        ['==', ['and', [load, i64, p, 0], 248], 216],
                                        ['$x10', raw_bits, [load, i64, p, 8], raw_ok, 1]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    '$x12',
                    raw_ok,
                    [
                        'let*',
                        [[p, i64, [call, "rt_alloc", totb]], [src, ptr, ['i64->ptr', ['-', ['val->i64', v], 5]]]],
                        [memcpy, ['i64->ptr', p], src, totb],
                        [store, i64, ['i64->ptr', p], 0, ['or', [shl, totb, 8], sub]],
                        [storex, i64, ['i64->ptr', p], i, 8, 8, raw_bits],
                        [ret, ['i64->val', ['or', p, 5]]]
                    ]
                ],
                [
                    'let',
                    [[rev, val, [nil]], [j, i64, 0]],
                    [
                        while,
                        ['<', j, n],
                        [
                            'let',
                            [
                                [
                                    el,
                                    val,
                                    [
                                        'if',
                                        ['==', j, i],
                                        replacement,
                                        [call, "rt_vec_ref_raw", v, ['fix-word', [shl, j, 3]], ['if', ['==', sub, 152], 1, 0]]
                                    ]
                                ]
                            ],
                            ['set!', rev, [call, "rt_b_cons", el, rev]]
                        ],
                        ['set!', j, ['+', j, 1]]
                    ],
                    [
                        'let*',
                        [
                            ['$x2', size, ['+', 16, ['*', n, 8]], p, [call, "rt_alloc", size]],
                            [cur, val, rev],
                            [j2, i64, ['-', n, 1]]
                        ],
                        ['$x3', ['i64->ptr', p], 0, ['or', [shl, size, 8], 104], 8, n],
                        [
                            while,
                            ['>=', j2, 0],
                            [
                                'let',
                                [[cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 1]]]],
                                [storex, val, ['i64->ptr', p], j2, 8, 16, [load, val, cp, 8]],
                                ['set!', cur, [load, val, cp, 16]]
                            ],
                            ['$x24', j2, 1]
                        ],
                        [ret, ['i64->val', ['or', p, 5]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_vec_set",
            [[v, val], [idx, val], [val_v, val]],
            '->',
            [val],
            [
                '$x9',
                [wv, ['val->i64', v], wi, ['val->i64', idx]],
                [
                    '$x11',
                    ['!=', ['and', wv, 7], 5],
                    ['call-void', "rt_err_expects", [data, "rt_d_ef_vset"], wv],
                    [ret, [nil]]
                ],
                [
                    'let',
                    [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', wv, 5]], 0], 248]]],
                    ['if', ['or', ['==', sub, 120], ['==', sub, 152]], [tailcall, "rt_vec_set_raw", v, idx, val_v, sub]],
                    [
                        '$x11',
                        ['!=', sub, 104],
                        ['call-void', "rt_err_expects", [data, "rt_d_ef_vset"], wv],
                        [ret, [nil]]
                    ]
                ],
                ['if', ['!=', ['and', wi, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                [
                    '$x8',
                    [n, [load, i64, ['i64->ptr', ['-', wv, 5]], 8], i, [sar, wi, 3]],
                    ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                    ['$x11', ['or', ['<', i, 0], ['>=', i, n]], ['call-void', "rt_prim_oob"], [ret, [nil]]],
                    [
                        '$x8',
                        [totb, ['+', 16, ['*', n, 8]], p, [call, "rt_alloc", totb], ov, ['-', ['val->i64', v], 5]],
                        [memcpy, ['i64->ptr', p], ['i64->ptr', ov], totb],
                        [storex, val, ['i64->ptr', p], i, 8, 16, val_v],
                        [ret, ['i64->val', ['or', p, 5]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_len",
            [[v, val]],
            '->',
            [val],
            [
                '$x8',
                [w, ['val->i64', v], tg, ['and', w, 7]],
                ['if', ['==', w, 7], [ret, ['i64->val', 0]]],
                ['if', ['==', tg, 2], [tailcall, "rt_b_string_length", v]],
                ['if', ['==', tg, 1], [tailcall, "rt_b_length", v]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let',
                        [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]],
                        ['$x16', ['or', ['==', sub, 104], ['==', sub, 120], ['==', sub, 152]], "rt_b_vec_len", v]
                    ]
                ],
                ['call-void', "rt_err_len_type", v],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_b_at",
            [[col, val], [idx, val]],
            '->',
            [val],
            [
                '$x8',
                [w, ['val->i64', col], tg, ['and', w, 7]],
                ['if', ['==', tg, 2], [tailcall, "rt_b_char_code_at", col, idx]],
                ['if', ['or', ['==', tg, 1], ['==', w, 7]], [tailcall, "rt_b_nth", idx, col]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let',
                        [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]],
                        [
                            'if',
                            ['or', ['==', sub, 104], ['==', sub, 120], ['==', sub, 152]],
                            [tailcall, "rt_b_vec_ref", col, idx]
                        ]
                    ]
                ],
                ['call-void', "rt_err_user"],
                [ret, [nil]]
            ]
        ]
    ].

%% Core vector, formatting and printing routines rt_b_put through rt_b_print_err (part 3 of 5 of xa-air-rt-core-vec-io-routines).
% local
xa_air_rt_core_vec_io_part_3() ->
    [
        [
            routine,
            "rt_b_put",
            [[col, val], [k, val], [v, val]],
            '->',
            [val],
            [
                '$x8',
                [w, ['val->i64', col], tg, ['and', w, 7]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let',
                        [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]],
                        [
                            'if',
                            ['or', ['==', sub, 104], ['==', sub, 120], ['==', sub, 152]],
                            [tailcall, "rt_b_vec_set", col, k, v]
                        ]
                    ]
                ],
                ['call-void', "rt_err_not_vec"],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_quote_str",
            [[s, val]],
            '->',
            [val],
            [
                '$x8',
                [os0, ['-', ['val->i64', s], 2], slen, [load, i64, ['i64->ptr', os0], 8], extra, 2, i, 0],
                [
                    while,
                    ['<', i, slen],
                    [
                        '$x9',
                        [c, ['$x5', ['i64->ptr', ['+', os0, 16]], i]],
                        ['if', ['or', ['==', c, 34], ['==', c, 92]], ['set!', extra, ['+', extra, 1]]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc", ['+', slen, extra]]],
                        ['$x2', oo, ['-', ['val->i64', out], 2], os, ['-', ['val->i64', s], 2], wp, 1, j, 0]
                    ],
                    [store, i8, ['i64->ptr', ['+', oo, 16]], 0, [trunc, i8, 34]],
                    [
                        while,
                        ['<', j, slen],
                        [
                            '$x9',
                            [c, ['$x5', ['i64->ptr', ['+', os, 16]], j]],
                            [
                                '$x11',
                                ['or', ['==', c, 34], ['==', c, 92]],
                                [store, i8, ['i64->ptr', ['+', oo, 16]], wp, [trunc, i8, 92]],
                                ['set!', wp, ['+', wp, 1]]
                            ],
                            [store, i8, ['i64->ptr', ['+', oo, 16]], wp, [trunc, i8, c]],
                            ['set!', wp, ['+', wp, 1]],
                            ['set!', j, ['+', j, 1]]
                        ]
                    ],
                    [store, i8, ['i64->ptr', ['+', oo, 16]], wp, [trunc, i8, 34]],
                    [ret, out]
                ]
            ]
        ],
        [
            routine,
            "rt_b_format_sexp",
            [[x, val]],
            '->',
            [val],
            [
                '$x8',
                [w, ['val->i64', x], tg, ['and', w, 7]],
                ['if', ['==', w, 7], [ret, [data, "rt_d_nil"]]],
                ['if', ['==', w, ['val->i64', ['$alien:sym:true']]], [ret, [data, "rt_d_t"]]],
                ['if', ['==', tg, 0], [tailcall, "rt_b_number_to_string", x]],
                ['$x16', ['==', tg, 2], "rt_quote_str", x],
                ['if', ['==', tg, 3], [tailcall, "rt_b_symbol_to_string", x]],
                ['if', ['==', tg, 4], [ret, [data, "rt_d_clo_str"]]],
                ['$x14', ['==', tg, 6], [data, "rt_d_big_str"]],
                [
                    'if',
                    ['==', tg, 1],
                    [
                        'let*',
                        [
                            [hd, val, [call, "rt_b_car", x]],
                            [hs, val, [call, "rt_b_format_sexp", hd]],
                            [acc, val, [call, "rt_str_append2", [data, "rt_d_lparen"], hs]],
                            [cur, val, [call, "rt_b_cdr", x]]
                        ],
                        [
                            while,
                            ['==', ['and', ['val->i64', cur], 7], 1],
                            [
                                'let*',
                                [
                                    [eh, val, [call, "rt_b_car", cur]],
                                    [es, val, [call, "rt_b_format_sexp", eh]],
                                    [sp, val, [call, "rt_str_append2", acc, [data, "rt_d_sp"]]]
                                ],
                                ['$x10', acc, [call, "rt_str_append2", sp, es], cur, [call, "rt_b_cdr", cur]]
                            ]
                        ],
                        [
                            'if',
                            ['!=', ['val->i64', cur], 7],
                            [
                                'let*',
                                [
                                    [ds, val, [call, "rt_str_append2", acc, [data, "rt_d_dot"]]],
                                    [ts, val, [call, "rt_b_format_sexp", cur]]
                                ],
                                ['set!', acc, [call, "rt_str_append2", ds, ts]]
                            ]
                        ],
                        [tailcall, "rt_str_append2", acc, [data, "rt_d_rparen"]]
                    ]
                ],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let',
                        [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]],
                        ['$x14', ['==', sub, 216], [data, "rt_d_f64_str"]],
                        [
                            'if',
                            ['==', sub, 104],
                            [
                                'let',
                                [
                                    [n, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 8]],
                                    [acc, val, [data, "rt_d_vec_open"]],
                                    [i, i64, 0]
                                ],
                                [
                                    while,
                                    ['<', i, n],
                                    ['$x15', ['>', i, 0], acc, [call, "rt_str_append2", acc, [data, "rt_d_sp"]]],
                                    [
                                        'let*',
                                        [
                                            [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', x], 5]], i, 8, 16]],
                                            [es, val, [call, "rt_b_format_sexp", el]]
                                        ],
                                        ['set!', acc, [call, "rt_str_append2", acc, es]],
                                        ['set!', i, ['+', i, 1]]
                                    ]
                                ],
                                [tailcall, "rt_str_append2", acc, [data, "rt_d_rparen"]]
                            ]
                        ]
                    ]
                ],
                [ret, [data, "rt_d_obj_str"]]
            ]
        ],
        [
            routine,
            "rt_print_fd",
            [['$x7', fd, argc], [argv, ptr]],
            '->',
            [val],
            [
                'let',
                [[av, i64, ['ptr->i64', argv]], [last, val, [nil]], [i, i64, 0]],
                [
                    'if',
                    ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 1], 0]],
                    ['call-void', "rt_sb_cap_err"]
                ],
                [
                    while,
                    ['<', i, argc],
                    ['if', ['>', i, 0], ['call-void', "rt_write_cstr", fd, [data, "rt_d_sp"]]],
                    [
                        'let',
                        [[arg, val, [loadx, val, ['i64->ptr', av], i, 8, 0]]],
                        ['set!', last, arg],
                        [
                            'if',
                            ['==', ['and', ['val->i64', arg], 7], 2],
                            ['call-void', "rt_write_cstr", fd, arg],
                            ['let', [[s, val, [call, "rt_b_format_sexp", arg]]], ['call-void', "rt_write_cstr", fd, s]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                ['call-void', "rt_write_cstr", fd, [data, "rt_d_nl"]],
                [ret, last]
            ]
        ],
        [
            routine,
            "rt_b_print",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            [tailcall, "rt_print_fd", 1, argc, argv]
        ],
        [
            routine,
            "rt_b_print_err",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            [tailcall, "rt_print_fd", 2, argc, argv]
        ],
        [
            routine,
            "rt_b_print_str",
            [[s, val]],
            '->',
            [val],
            [
                'if',
                ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 1], 0]],
                ['call-void', "rt_sb_cap_err"]
            ],
            ['if', ['!=', ['and', ['val->i64', s], 7], 2], ['call-void', "rt_err_type"]],
            ['call-void', "rt_write_cstr", 1, s],
            ['call-void', "rt_write_cstr", 1, [data, "rt_d_nl"]],
            [ret, s]
        ],
        [
            routine,
            "rt_b_print_err_str",
            [[s, val]],
            '->',
            [val],
            [
                'if',
                ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 1], 0]],
                ['call-void', "rt_sb_cap_err"]
            ],
            ['if', ['!=', ['and', ['val->i64', s], 7], 2], ['call-void', "rt_err_type"]],
            ['call-void', "rt_write_cstr", 2, s],
            ['call-void', "rt_write_cstr", 2, [data, "rt_d_nl"]],
            [ret, s]
        ]
    ].

%% Core vector, formatting and printing routines rt_b_error_str through rt_prof_write_u00xx (part 4 of 5 of xa-air-rt-core-vec-io-routines).
% local
xa_air_rt_core_vec_io_part_4() ->
    [
        [
            routine,
            "rt_b_error_str",
            [[msg, val]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            ['if', ['!=', ['and', ['val->i64', msg], 7], 2], ['set!', msg, [data, "rt_d_msg_error"]]],
            [
                'if',
                [
                    'or',
                    ['!=', ['tc-load', sandbox], 0],
                    ['!=', [load, i64, ['i64->ptr', ['+', ['tc-load', base], 63392]], 0], 0]
                ],
                [tailcall, "rt_fatal_str", msg]
            ],
            [tailcall, "rt_fatal_str_ex", msg, 1]
        ],
        [
            routine,
            "rt_b_error",
            [[argc, i64], [argv, ptr]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            [
                '$x9',
                [av, ['ptr->i64', argv], i, 0],
                ['call-void', "rt_restore_heap_regs"],
                ['call-void', "rt_write_cstr", 2, [data, "rt_d_err_pfx"]],
                ['if', ['<=', argc, 0], ['call-void', "rt_write_cstr", 2, [data, "rt_d_msg_error"]]],
                [
                    while,
                    ['<', i, argc],
                    ['if', ['>', i, 0], ['call-void', "rt_write_cstr", 2, [data, "rt_d_sp"]]],
                    [
                        'let',
                        [[arg, val, [loadx, val, ['i64->ptr', av], i, 8, 0]]],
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
            "rt_err_val",
            [[arg, val]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            ['if', ['==', ['and', ['val->i64', arg], 7], 2], [tailcall, "rt_fatal_str_ex", arg, 1]],
            ['call-void', "rt_restore_heap_regs"],
            ['let', [[s, val, [call, "rt_b_format_sexp", arg]]], [tailcall, "rt_fatal_str_ex", s, 1]]
        ],
        [
            routine,
            "rt_b_sys_time_ns",
            nil,
            '->',
            [val],
            [
                'let',
                [[ts, ptr, [alloca, 16]]],
                ['$x3', ts, 0, 0, 8, 0],
                [
                    '$x8',
                    [
                        '_rc',
                        [sys, clock_gettime, 1, ['ptr->i64', ts]],
                        sec,
                        [load, i64, ts, 0],
                        nsec,
                        [load, i64, ts, 8],
                        tot,
                        ['+', ['*', sec, 1000000000], nsec]
                    ],
                    [ret, ['fix-word', [shl, tot, 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_sys_wall_seconds",
            nil,
            '->',
            [val],
            [
                'let',
                [[ts, ptr, [alloca, 16]]],
                [store, i64, ts, 0, 0],
                [store, i64, ts, 8, 0],
                [
                    'let',
                    [[rc, i64, [sys, clock_gettime, 0, ['ptr->i64', ts]]]],
                    ['if', ['<', rc, 0], [ret, ['fix-word', -8]]],
                    [
                        'let',
                        [[sec, i64, [load, i64, ts, 0]]],
                        [
                            'if',
                            ['and', ['>=', sec, 0], ['==', [sar, [shl, sec, 3], 3], sec]],
                            [ret, ['fix-word', [shl, sec, 3]]]
                        ],
                        [ret, ['fix-word', -8]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_prof_write_u64",
            [['$x7', fd, v]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[buf, ptr, [alloca, 24]], ['$x2', pos, 24, u, v]],
                [
                    '$x13',
                    u,
                    [progn, ['set!', pos, 23], [store, i8, buf, 23, [trunc, i8, 48]]],
                    [
                        while,
                        ['!=', u, 0],
                        ['set!', pos, ['-', pos, 1]],
                        ['$x4', buf, pos, ['+', [urem, u, 10], 48]],
                        ['set!', u, [udiv, u, 10]]
                    ]
                ],
                ['call-void', "rt_write_all", fd, ['+', ['ptr->i64', buf], pos], ['-', 24, pos]]
            ]
        ],
        [
            routine,
            "rt_prof_write_cstr_raw",
            [['$x7', fd, cstr]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', cstr, 0], [ret]],
            [
                'let',
                [[p, ptr, ['i64->ptr', cstr]], [n, i64, 0]],
                [while, ['!=', [zext, i64, [load, i8, p, n]], 0], ['set!', n, ['+', n, 1]]],
                ['if', ['>', n, 0], ['call-void', "rt_write_all", fd, cstr, n]]
            ]
        ],
        [
            routine,
            "rt_prof_utf8_len",
            [[p, ptr], ['$x7', i, b]],
            i64,
            [
                'if',
                ['and', ['>=', b, 194], ['<=', b, 223]],
                [
                    '$x9',
                    [b1, [zext, i64, [load, i8, p, ['+', i, 1]]]],
                    ['if', ['and', ['>=', b1, 128], ['<=', b1, 191]], [ret, 2], [ret, 0]]
                ]
            ],
            [
                'if',
                ['and', ['>=', b, 224], ['<=', b, 239]],
                [
                    '$x9',
                    [b1, [zext, i64, [load, i8, p, ['+', i, 1]]]],
                    ['$x13', b1, [ret, 0]],
                    [
                        '$x9',
                        [b2, ['$x5', p, ['+', i, 2]]],
                        ['if', ['or', ['<', b2, 128], ['>', b2, 191]], [ret, 0]],
                        [
                            'if',
                            ['==', b, 224],
                            ['if', ['and', ['>=', b1, 160], ['<=', b1, 191]], [ret, 3], [ret, 0]],
                            [
                                'if',
                                ['==', b, 237],
                                ['if', ['and', ['>=', b1, 128], ['<=', b1, 159]], [ret, 3], [ret, 0]],
                                ['if', ['and', ['>=', b1, 128], ['<=', b1, 191]], [ret, 3], [ret, 0]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'if',
                ['and', ['>=', b, 240], ['<=', b, 244]],
                [
                    '$x9',
                    [b1, [zext, i64, [load, i8, p, ['+', i, 1]]]],
                    ['$x13', b1, [ret, 0]],
                    [
                        '$x9',
                        [b2, ['$x5', p, ['+', i, 2]]],
                        ['if', ['or', ['<', b2, 128], ['>', b2, 191]], [ret, 0]],
                        [
                            '$x9',
                            [b3, ['$x5', p, ['+', i, 3]]],
                            ['if', ['or', ['<', b3, 128], ['>', b3, 191]], [ret, 0]],
                            [
                                'if',
                                ['==', b, 240],
                                ['if', ['and', ['>=', b1, 144], ['<=', b1, 191]], [ret, 4], [ret, 0]],
                                [
                                    'if',
                                    ['==', b, 244],
                                    ['if', ['and', ['>=', b1, 128], ['<=', b1, 143]], [ret, 4], [ret, 0]],
                                    ['if', ['and', ['>=', b1, 128], ['<=', b1, 191]], [ret, 4], [ret, 0]]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [ret, 0]
        ],
        [
            routine,
            "rt_prof_write_u00xx",
            [['$x7', fd, b]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [buf, ptr, [alloca, 8]],
                    [
                        '$x2',
                        hi,
                        ['and', [shr, b, 4], 15],
                        lo,
                        ['and', b, 15],
                        hc,
                        ['if', ['<', hi, 10], ['+', hi, 48], ['+', hi, 87]],
                        lc,
                        ['if', ['<', lo, 10], ['+', lo, 48], ['+', lo, 87]]
                    ]
                ],
                [store, i8, buf, 0, [trunc, i8, 92]],
                ['$x4', buf, 1, 117],
                ['$x4', buf, 2, 48],
                ['$x4', buf, 3, 48],
                ['$x4', buf, 4, hc],
                ['$x4', buf, 5, lc],
                ['call-void', "rt_write_all", fd, ['ptr->i64', buf], 6]
            ]
        ]
    ].

%% Core vector, formatting and printing routines rt_prof_write_json_cstr through rt_cli_env_telemetry (part 5 of 5 of xa-air-rt-core-vec-io-routines).
% local
xa_air_rt_core_vec_io_part_5() ->
    [
        [
            routine,
            "rt_prof_write_json_cstr",
            [['$x7', fd, cstr]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', cstr, 0], [ret]],
            [
                'let',
                [[p, ptr, ['i64->ptr', cstr]], ['$x2', start, 0, i, 0]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        '$x9',
                        [b, [zext, i64, [load, i8, p, i]]],
                        ['if', ['==', b, 0], [break]],
                        [
                            'if',
                            ['>=', b, 128],
                            [
                                '$x9',
                                [k, [call, "rt_prof_utf8_len", p, i, b]],
                                [
                                    'if',
                                    ['>', k, 0],
                                    ['set!', i, ['+', i, k]],
                                    [
                                        progn,
                                        ['if', ['>', i, start], ['call-void', "rt_write_all", fd, ['+', cstr, start], ['-', i, start]]],
                                        ['call-void', "rt_write_cstr", fd, [data, "rt_d_profj_ufffd"]],
                                        ['set!', i, ['+', i, 1]],
                                        ['set!', start, i]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['or', ['==', b, 34], ['==', b, 92], ['<', b, 32], ['==', b, 127]],
                                [
                                    progn,
                                    ['if', ['>', i, start], ['call-void', "rt_write_all", fd, ['+', cstr, start], ['-', i, start]]],
                                    [
                                        'if',
                                        ['==', b, 34],
                                        ['call-void', "rt_write_cstr", fd, [data, "rt_d_profj_esc_q"]],
                                        [
                                            'if',
                                            ['==', b, 92],
                                            ['call-void', "rt_write_cstr", fd, [data, "rt_d_profj_esc_bs"]],
                                            ['call-void', "rt_prof_write_u00xx", fd, b]
                                        ]
                                    ],
                                    ['set!', i, ['+', i, 1]],
                                    ['set!', start, i]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ]
                    ]
                ],
                ['if', ['>', i, start], ['call-void', "rt_write_all", fd, ['+', cstr, start], ['-', i, start]]]
            ]
        ],
        [
            routine,
            "rt_print_profile",
            [[json_flag, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [tab, ['sym-addr', "xa_prof_table"], emitted, 0, top, 0],
                [
                    '$x13',
                    json_flag,
                    [
                        progn,
                        ['$x13', [load, i64, ['i64->ptr', tab], 0], [ret]],
                        ['call-void', "rt_write_cstr", 2, [data, "rt_d_prof_hdr"]]
                    ],
                    [
                        progn,
                        ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_hdr"]],
                        [
                            '$x13',
                            [load, i64, ['i64->ptr', tab], 0],
                            [progn, ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_end"]], [ret]]
                        ]
                    ]
                ],
                [
                    while,
                    ['<', top, 25],
                    [
                        '$x9',
                        [cur, tab, best_p, 0, best_cyc, 0],
                        [
                            while,
                            ['!=', [load, i64, ['i64->ptr', cur], 0], 0],
                            [
                                '$x9',
                                [calls, [load, i64, ['i64->ptr', cur], 8], cyc, [load, i64, ['i64->ptr', cur], 16]],
                                [
                                    '$x11',
                                    ['and', ['u>', calls, 0], ['or', ['==', best_p, 0], ['u>', cyc, best_cyc]]],
                                    ['$x10', best_p, cur, best_cyc, cyc]
                                ]
                            ],
                            ['$x23', cur, 24]
                        ],
                        ['$x13', best_p, [break]],
                        [
                            '$x9',
                            [nm, ['$x6', best_p, 0], calls, ['$x6', best_p, 8], cyc, ['$x6', best_p, 16]],
                            [
                                '$x13',
                                json_flag,
                                [
                                    progn,
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_prof_at"]],
                                    ['call-void', "rt_prof_write_cstr_raw", 2, nm],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_prof_calls"]],
                                    ['call-void', "rt_prof_write_u64", 2, calls],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_prof_cyc"]],
                                    ['call-void', "rt_prof_write_u64", 2, cyc],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_nl"]]
                                ],
                                [
                                    progn,
                                    ['if', ['>', emitted, 0], ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_comma"]]],
                                    ['$x23', emitted, 1],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_fn"]],
                                    ['call-void', "rt_prof_write_json_cstr", 2, nm],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_calls"]],
                                    ['call-void', "rt_prof_write_u64", 2, calls],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_cyc"]],
                                    ['call-void', "rt_prof_write_u64", 2, cyc],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_rbrace"]]
                                ]
                            ],
                            [store, i64, ['i64->ptr', best_p], 8, 0],
                            ['$x23', top, 1]
                        ]
                    ]
                ],
                ['$x12', json_flag, ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_end"]]]
            ]
        ],
        [
            routine,
            "rt_print_profile_empty",
            [[json_flag, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x12',
                json_flag,
                [
                    progn,
                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_hdr"]],
                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_end"]]
                ]
            ]
        ],
        [
            routine,
            "rt_cli_env_prefix_eq1",
            [[ent, i64], [pfx_s, val], [plen, i64]],
            i64,
            [
                'let',
                [
                    [ep, ptr, ['i64->ptr', ent]],
                    [pp, ptr, ['i64->ptr', ['+', ['-', ['val->i64', pfx_s], 2], 16]]],
                    [i, i64, 0]
                ],
                [
                    while,
                    ['<', i, plen],
                    ['$x14', ['!=', ['$x5', ep, i], ['$x5', pp, i]], 0],
                    ['set!', i, ['+', i, 1]]
                ],
                [
                    'if',
                    ['and', ['==', ['$x5', ep, plen], 49], ['==', ['$x5', ep, ['+', plen, 1]], 0]],
                    [ret, 1],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_cli_env_telemetry",
            nil,
            i64,
            [
                '$x9',
                [envp, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0], flags, 0, idx, 0],
                ['if', ['==', envp, 0], [ret, 0]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[ent, i64, [loadx, i64, ['i64->ptr', envp], idx, 8, 0]]],
                        ['if', ['==', ent, 0], [break]],
                        [
                            '$x11',
                            ['==', ['$x5', ['i64->ptr', ent], 0], 65],
                            [
                                '$x12',
                                [call, "rt_cli_env_prefix_eq1", ent, [data, "rt_d_env_gcstats"], 15],
                                ['set!', flags, ['or', flags, 1]]
                            ],
                            [
                                '$x12',
                                [call, "rt_cli_env_prefix_eq1", ent, [data, "rt_d_env_profjson"], 19],
                                ['set!', flags, ['or', flags, 2]]
                            ],
                            [
                                '$x12',
                                [call, "rt_cli_env_prefix_eq1", ent, [data, "rt_d_env_noavx2"], 14],
                                ['set!', flags, ['or', flags, 4]]
                            ]
                        ],
                        ['set!', idx, ['+', idx, 1]]
                    ]
                ],
                [ret, flags]
            ]
        ]
    ].

%% Returns M4a core vector ops, f64 boxing, polymorphic len/at/put stubs, S-exp formatter, print, and error routines.
%% Raw compacted core vector/formatting/printing routines.
% local
xa_air_rt_core_vec_io_raw() ->
    _Th1 = xa_air_rt_core_vec_io_part_5(),
    _Th2 = xa_append_fast(xa_air_rt_core_vec_io_part_4(), _Th1),
    _Th3 = xa_append_fast(xa_air_rt_core_vec_io_part_3(), _Th2),
    _Th4 = xa_append_fast(xa_air_rt_core_vec_io_part_2(), _Th3),
    xa_append_fast(xa_air_rt_core_vec_io_part_1(), _Th4).

%% Public export assembling core vector/formatting/printing routines (eagerly expanded).
xa_air_rt_core_vec_io_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_core_vec_io_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Lazy core vector/formatting/printing routines keeping compacted bodies unexpanded until reachable.
xa_air_rt_core_vec_io_routines_lazy() ->
    xa_air_rt_w1n_lazy_list(xa_air_rt_core_vec_io_raw(), w2p, nil, nil).


% [Alien pure view (erlang) | 58 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_pal_ffi_sub/2, xa_air_rt_sub_rows/4, xa_air_rt_pal_ffi_expand/1, xa_air_rt_pal_ffi_routines/0, xa_air_rt_pal_ffi_routines_lazy/0, xa_air_rt_pal_ffi_bmi2_nonx64_stubs/0, xa_air_rt_pal_ffi_scan_routines/0, xa_air_rt_pal_ffi_scan_routines_lazy/0]).

%% Enforce the foreign-memory capability gate and marshal scalar values.
% local
xa_air_rt_pal_ffi_scalars() ->
    [
        [
            routine,
            "rt_ffi_sb_cap_val",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_sb_cap_err"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_ffi_sb_cap_i64",
            nil,
            '->',
            [i64],
            [attrs, noguard, noreturn],
            ['call-void', "rt_sb_cap_err"],
            [ret, 0]
        ],
        [
            routine,
            "rt_ffi_trap_msg",
            [[msg, val]],
            '->',
            nil,
            [attrs, noguard],
            [tailcall, "rt_fatal_str", msg]
        ],
        [routine, "rt_ffi_i64_to_val", [[x, i64]], val, [tailcall, "rt_i64_to_val", x]],
        [routine, "rt_ffi_u64_to_val", [[x, i64]], val, [tailcall, "rt_u64_to_val", x]],
        [routine, "rt_ffi_val_to_i64", [[v, val]], i64, [tailcall, "rt_val_to_raw_i64", v]],
        [
            routine,
            "rt_ffi_val_to_u64",
            [[v, val]],
            i64,
            [
                '$x8',
                [w, ['val->i64', v], tg, ['and', w, 7]],
                [
                    'if',
                    ['==', tg, 0],
                    [
                        'let',
                        [[n, i64, [sar, w, 3]]],
                        ['if', ['<', n, 0], [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_int_ovf"]], [ret, 0]]],
                        [ret, n]
                    ]
                ],
                ['if', ['!=', tg, 6], [progn, ['call-void', "rt_err_not_num"], [ret, 0]]],
                [
                    '$x8',
                    [obj, ['-', w, 6], sign, [load, i64, ['i64->ptr', obj], 8], nl, [load, i64, ['i64->ptr', obj], 16]],
                    [
                        'if',
                        ['or', ['<', sign, 0], ['u>', nl, 2]],
                        [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_int_ovf"]], [ret, 0]]
                    ],
                    [
                        'let',
                        [[u, i64, 0]],
                        [
                            'if',
                            ['>', nl, 0],
                            [
                                'let',
                                [[lp, ptr, ['i64->ptr', ['+', obj, 24]]]],
                                ['set!', u, [zext, i64, [load, i32, lp, 0]]],
                                ['if', ['==', nl, 2], ['set!', u, ['or', u, [shl, [zext, i64, [load, i32, lp, 4]], 32]]]]
                            ]
                        ],
                        [ret, u]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_val_to_i32",
            [[v, val]],
            i64,
            [
                '$x9',
                [x, [call, "rt_ffi_val_to_i64", v]],
                [
                    'if',
                    ['or', ['<', x, -2147483648], ['>', x, 2147483647]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_int_ovf"]], [ret, 0]]
                ],
                [ret, x]
            ]
        ],
        [
            routine,
            "rt_ffi_val_to_u32",
            [[v, val]],
            i64,
            [
                '$x9',
                [x, [call, "rt_ffi_val_to_u64", v]],
                [
                    'if',
                    ['u>', x, 4294967295],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_int_ovf"]], [ret, 0]]
                ],
                [ret, x]
            ]
        ],
        [routine, "rt_ffi_val_to_f64", [[v, val]], f64, [tailcall, "rt_f64_unbox", v]],
        [
            routine,
            "rt_ffi_val_to_f32",
            [[v, val]],
            f32,
            ['let', [[d, f64, [call, "rt_f64_unbox", v]]], [ret, ['f64->f32', d]]]
        ],
        [
            routine,
            "rt_ffi_val_to_bool",
            [[v, val]],
            i64,
            ['if', ['==', ['val->i64', v], 7], [ret, 0], [ret, 1]]
        ],
        [routine, "rt_ffi_box_f64", [[x, f64]], val, ['$x27', x]],
        [
            routine,
            "rt_ffi_bool_to_val",
            [[b, i64]],
            val,
            ['if', ['==', b, 0], [ret, [nil]], [ret, [load, val, ['i64->ptr', ['sym-addr', "rt_val_t"]], 0]]]
        ]
    ].

%% Marshal C strings and unwind temporary allocations.
% local
xa_air_rt_pal_ffi_strings_and_cleanup() ->
    [
        [
            routine,
            "rt_ffi_cstr_to_val",
            [[p, i64]],
            val,
            '__sb__',
            ['if', ['==', p, 0], '__nul__'],
            [
                '$x9',
                [n, 0, found, 0],
                [
                    impl,
                    [
                        wasm32,
                        [
                            'let',
                            [[top, i64, [shl, [call, "rt_wasm_memory_size"], 16]]],
                            ['if', ['u>=', p, top], '__oob__'],
                            [
                                while,
                                ['<', n, 16777216],
                                ['if', ['u>=', n, ['-', top, p]], '__oob__'],
                                [
                                    'if',
                                    ['==', [zext, i64, [load, i8, ['i64->ptr', ['+', p, n]], 0]], 0],
                                    [progn, ['set!', found, 1], [break]]
                                ],
                                ['set!', n, ['+', n, 1]]
                            ]
                        ]
                    ],
                    [
                        portable,
                        [
                            while,
                            ['<', n, 16777216],
                            [
                                '$x11',
                                ['u<', ['+', p, n], p],
                                ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_ptr_ovf"]],
                                [ret, [nil]]
                            ],
                            [
                                'if',
                                ['==', [zext, i64, [load, i8, ['i64->ptr', ['+', p, n]], 0]], 0],
                                [progn, ['set!', found, 1], [break]]
                            ],
                            ['set!', n, ['+', n, 1]]
                        ]
                    ]
                ],
                [
                    '$x11',
                    ['==', found, 0],
                    ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_cstr_term"]],
                    [ret, [nil]]
                ],
                [
                    'let*',
                    [[s, val, [call, "rt_str_alloc", n]], [dst, i64, ['+', ['-', ['val->i64', s], 2], 16]]],
                    ['if', ['>', n, 0], [memcpy, ['i64->ptr', dst], ['i64->ptr', p], n]],
                    [ret, s]
                ]
            ]
        ]
    ].

%% Marshal C byte slices `(ptr, len)` into immutable Alien `str` values with a frameless fast path.
% local
xa_air_rt_pal_ffi_cbytes() ->
    [
        [
            routine,
            "rt_ffi_cbytes_to_val",
            [['$x7', p, n]],
            val,
            '__sb__',
            ['if', ['==', n, 0], [ret, [data, "rt_d_empty"]]],
            [
                impl,
                [wasm32, [tailcall, "rt_ffi_cbytes_to_val_slow", p, n]],
                [
                    portable,
                    [
                        'if',
                        ['and', ['!=', p, 0], ['u<=', ['-', n, 1], 67108863], ['u>=', ['+', p, n], p]],
                        [
                            '$x8',
                            [totb, ['and', ['+', n, 24], -8], cur, ['hp-get'], nxt, ['+', cur, totb]],
                            [
                                '$x11',
                                ['and', ['u>=', nxt, cur], ['u<=', nxt, ['hl-get']]],
                                ['hp-set', nxt],
                                [
                                    'let',
                                    [[pp, ptr, ['i64->ptr', cur]]],
                                    ['$x3', pp, 0, ['or', [shl, totb, 8], 16], 8, n],
                                    [store, i64, ['i64->ptr', nxt], -8, 0],
                                    [
                                        impl,
                                        [
                                            'x86-64',
                                            [
                                                'if',
                                                ['u<=', n, 64],
                                                [tailcall, "rt_w1f_u8_copy_short", ['i64->val', ['or', cur, 2]], ['+', cur, 16], p, n],
                                                [
                                                    'if',
                                                    ['u<=', n, 2048],
                                                    [tailcall, "rt_w1f_u8_copy_avx_ret", ['i64->val', ['or', cur, 2]], ['+', cur, 16], p, n],
                                                    [memcpy, ['i64->ptr', ['+', cur, 16]], ['i64->ptr', p], n]
                                                ]
                                            ]
                                        ],
                                        [
                                            aarch64,
                                            [
                                                'if',
                                                ['u<=', n, 64],
                                                [tailcall, "rt_w1f_u8_copy_short", ['i64->val', ['or', cur, 2]], ['+', cur, 16], p, n],
                                                [tailcall, "rt_w1f_u8_copy_avx_ret", ['i64->val', ['or', cur, 2]], ['+', cur, 16], p, n]
                                            ]
                                        ],
                                        [portable, [memcpy, ['i64->ptr', ['+', cur, 16]], ['i64->ptr', p], n]]
                                    ],
                                    [ret, ['i64->val', ['or', cur, 2]]]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [tailcall, "rt_ffi_cbytes_to_val_slow", p, n]
        ],
        [
            routine,
            "rt_ffi_cbytes_to_val_slow",
            [['$x7', p, n]],
            val,
            ['if', ['or', ['<', n, 0], ['>', n, 1073741824]], '__oob__'],
            ['$x16', ['==', n, 0], "rt_str_alloc", 0],
            ['if', ['==', p, 0], '__nul__'],
            [call, "rt_ffi_ptr_add_raw", p, n],
            [
                'let*',
                [[s, val, [call, "rt_str_alloc", n]], [dst, i64, ['+', ['-', ['val->i64', s], 2], 16]]],
                [memcpy, ['i64->ptr', dst], ['i64->ptr', p], n],
                [ret, s]
            ]
        ]
    ].

%% Marshal Alien strings into NUL-terminated foreign buffers and unwind LIFO FFI cleanup nodes.
% local
xa_air_rt_pal_ffi_cstr_cleanup() ->
    [
        [
            routine,
            "rt_ffi_val_to_cstr_buf",
            [[v, val]],
            i64,
            ['$x16', ['==', ['tc-load', sandbox], 2], "rt_ffi_sb_cap_i64"],
            [
                'let',
                [[w, i64, ['val->i64', v]]],
                ['if', ['!=', ['and', w, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, 0]]],
                [
                    '$x8',
                    [obj, ['-', w, 2], slen, [load, i64, ['i64->ptr', obj], 8], src, ['+', obj, 16], i, 0],
                    [
                        '$x11',
                        ['u>', slen, 268435456],
                        ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]],
                        [ret, 0]
                    ],
                    [
                        while,
                        ['u<=', ['+', i, 8], slen],
                        [
                            '$x9',
                            [x, ['$x6', ['+', src, i], 0]],
                            [
                                '$x12',
                                ['and', ['and', ['-', x, 72340172838076673], ['xor', x, -1]], -9187201950435737472],
                                [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_cstr_nul"]], [ret, 0]]
                            ],
                            ['set!', i, ['+', i, 8]]
                        ]
                    ],
                    [
                        while,
                        ['<', i, slen],
                        [
                            '$x13',
                            ['$x5', ['i64->ptr', ['+', src, i]], 0],
                            [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_cstr_nul"]], [ret, 0]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [
                        'if',
                        ['u<', slen, 1024],
                        [
                            '$x8',
                            [tc, ['tc-load', base], top, ['$x6', ['+', tc, 70080], 0], need, ['and', ['+', slen, 32], -16]],
                            [
                                'if',
                                ['and', ['>=', top, 0], ['u<=', ['+', top, need], 2048]],
                                [
                                    '$x9',
                                    [node, ['$x40', tc, 70144, top]],
                                    ['$x3', ['i64->ptr', node], 0, ['tc-load', 'ffi-cleanup-top'], 8, 0],
                                    ['tc-store', 'ffi-cleanup-top', node],
                                    [store, i64, ['i64->ptr', ['+', tc, 70080]], 0, ['+', top, need]],
                                    ['if', ['>', slen, 0], [memcpy, ['i64->ptr', ['+', node, 16]], ['i64->ptr', src], slen]],
                                    ['$x4', ['i64->ptr', ['$x40', node, 16, slen]], 0, 0],
                                    [ret, ['+', node, 16]]
                                ]
                            ]
                        ]
                    ],
                    [
                        '$x8',
                        [tot, ['and', ['$x40', slen, 17, 4095], -4096], m, [call, "rt_pal_mmap_anon", tot]],
                        ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [progn, ['call-void', "rt_gc_oom"], [ret, 0]]],
                        [
                            '$x9',
                            [prev, ['tc-load', 'ffi-cleanup-top']],
                            ['$x3', ['i64->ptr', m], 0, prev, 8, tot],
                            ['tc-store', 'ffi-cleanup-top', m]
                        ],
                        ['if', ['>', slen, 0], [memcpy, ['i64->ptr', ['+', m, 16]], ['i64->ptr', src], slen]],
                        ['$x4', ['i64->ptr', ['+', ['+', m, 16], slen]], 0, 0],
                        [ret, ['+', m, 16]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_cleanup_free_node",
            [['$x7', node, sz]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['==', sz, 0],
                [
                    'let',
                    [[tc, i64, ['tc-load', base]]],
                    [store, i64, ['i64->ptr', ['+', tc, 70080]], 0, ['-', node, ['+', tc, 70144]]],
                    [ret]
                ]
            ],
            [
                'if',
                ['==', sz, 1],
                [
                    'let',
                    [[np, ptr, ['i64->ptr', node]], [tc, i64, ['tc-load', base]]],
                    ['$x3', np, 16, 0, 24, 0, 32, 0],
                    [store, i64, ['i64->ptr', ['+', tc, 74224]], 0, [load, i64, np, 40]],
                    [ret]
                ]
            ],
            ['call-void', "rt_pal_munmap_raw", node, sz]
        ],
        [
            routine,
            "rt_ffi_cleanup_pop_one",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [cur, ['tc-load', 'ffi-cleanup-top']],
                [
                    '$x12',
                    cur,
                    [
                        '$x9',
                        [prev, [load, i64, ['i64->ptr', cur], 0], sz, [load, i64, ['i64->ptr', cur], 8]],
                        ['tc-store', 'ffi-cleanup-top', prev],
                        ['call-void', "rt_ffi_cleanup_free_node", cur, sz]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_cleanup_unwind",
            [[target_top, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [cur, ['tc-load', 'ffi-cleanup-top']],
                [
                    while,
                    ['and', ['!=', cur, 0], ['!=', cur, target_top]],
                    [
                        '$x9',
                        [prev, [load, i64, ['i64->ptr', cur], 0], sz, [load, i64, ['i64->ptr', cur], 8]],
                        ['tc-store', 'ffi-cleanup-top', prev],
                        ['call-void', "rt_ffi_cleanup_free_node", cur, sz],
                        ['set!', cur, prev]
                    ]
                ],
                ['tc-store', 'ffi-cleanup-top', target_top]
            ]
        ]
    ].

%% Track FFI errors and implement checked pointer arithmetic.
% local
xa_air_rt_pal_ffi_errors_and_pointers() ->
    [
        [
            routine,
            "rt_lib_err_active_add",
            [[delta, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [portable, [xadd, i64, ['i64->ptr', ['sym-addr', "rt_lib_err_active"]], 0, delta], [ret]]
            ]
        ],
        [
            routine,
            "rt_ffi_set_last_err",
            [['$x7', msg_ptr, msg_len]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x8',
                [
                    tc,
                    ['tc-load', base],
                    dst,
                    ['+', tc, 65536],
                    n,
                    ['if', ['<', msg_len, 0], 0, ['if', ['>', msg_len, 1023], 1023, msg_len]]
                ],
                [
                    'if',
                    ['and', ['!=', msg_ptr, 0], ['>', n, 0]],
                    [memcpy, ['i64->ptr', dst], ['i64->ptr', msg_ptr], n]
                ],
                ['$x4', ['i64->ptr', ['+', dst, n]], 0, 0],
                [
                    '$x13',
                    ['tc-load', 'ffi-last-err'],
                    [progn, ['tc-store', 'ffi-last-err', 1], ['call-void', "rt_lib_err_active_add", 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_clear_last_err",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                '$x12',
                ['tc-load', 'ffi-last-err'],
                [progn, ['tc-store', 'ffi-last-err', 0], ['call-void', "rt_lib_err_active_add", -1]]
            ]
        ],
        [
            routine,
            "rt_ffi_set_last_err_val",
            [[v, val]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x8',
                [w, ['val->i64', v], tg, ['and', w, 7]],
                [
                    'if',
                    ['==', tg, 2],
                    [
                        '$x8',
                        [obj, ['-', w, 2], slen, [load, i64, ['i64->ptr', obj], 8]],
                        ['call-void', "rt_ffi_set_last_err", ['+', obj, 16], slen],
                        [ret]
                    ]
                ],
                [
                    '$x8',
                    [fb, ['-', ['val->i64', [data, "rt_d_ffi_generic_err"]], 2], fblen, ['$x6', fb, 8]],
                    ['call-void', "rt_ffi_set_last_err", ['+', fb, 16], fblen]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_set_last_err_val_h",
            [[v, val]],
            '->',
            nil,
            [attrs, noguard],
            ['call-void', "rt_ffi_handle_poison_busy"],
            ['call-void', "rt_ffi_set_last_err_val", v]
        ],
        [
            routine,
            "rt_ffi_ptr_add_raw",
            [['$x7', p, off]],
            i64,
            ['$x11', ['==', p, 0], ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, 0]],
            [
                impl,
                [
                    wasm32,
                    [
                        'let',
                        [[top, i64, [shl, [call, "rt_wasm_memory_size"], 16]]],
                        [
                            '$x11',
                            [
                                'or',
                                ['u>', p, top],
                                ['and', ['>=', off, 0], ['u>', off, ['-', top, p]]],
                                ['and', ['<', off, 0], ['u>', ['-', 0, off], p]]
                            ],
                            ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]],
                            [ret, 0]
                        ]
                    ]
                ],
                [portable, [progn]]
            ],
            [
                '$x9',
                [res, ['+', p, off]],
                [
                    '$x11',
                    ['and', ['>=', off, 0], ['u<', res, p]],
                    ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_ptr_ovf"]],
                    [ret, 0]
                ],
                [
                    '$x11',
                    ['and', ['<', off, 0], ['u>', res, p]],
                    ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_ptr_ovf"]],
                    [ret, 0]
                ],
                [ret, res]
            ]
        ],
        [routine, "rt_ffi_null_ptr", nil, '->', [val], [attrs, noguard], [ret, ['i64->val', 0]]],
        [
            routine,
            "rt_ffi_ptr_null_p",
            [[pv, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                '$x8',
                [w, ['val->i64', pv], tg, ['and', w, 7]],
                ['if', ['and', ['!=', tg, 0], ['!=', tg, 6]], [tailcall, "rt_err_not_num_val"]],
                [ret, ['if', ['==', w, 0], ['$alien:sym:true'], [nil]]]
            ]
        ],
        [
            routine,
            "rt_ffi_ptr_add",
            [[pv, val], [offv, val]],
            val,
            [
                impl,
                [wasm32, [progn]],
                [
                    portable,
                    [
                        '$x9',
                        [wp, ['val->i64', pv], wo, ['val->i64', offv]],
                        [
                            'if',
                            ['and', ['==', ['and', ['or', wp, wo], 7], 0], ['>', wp, 0]],
                            [
                                '$x9',
                                [sum, ['+', wp, wo]],
                                [
                                    '$x14',
                                    ['and', ['>=', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]]],
                                    ['i64->val', sum]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                '$x8',
                [
                    p,
                    [call, "rt_ffi_val_to_u64", pv],
                    off,
                    [call, "rt_ffi_val_to_i64", offv],
                    res,
                    [call, "rt_ffi_ptr_add_raw", p, off]
                ],
                [tailcall, "rt_ffi_u64_to_val", res]
            ]
        ]
    ].

%% Read and write foreign byte buffers and decode foreign strings.
% local
xa_air_rt_pal_ffi_bytes_and_strings() ->
    [
        [
            routine,
            "rt_ffi_read_bytes",
            [[pv, val], [nv, val]],
            val,
            '__sb__',
            [
                impl,
                [wasm32, [tailcall, "rt_ffi_read_bytes_slow", pv, nv]],
                [
                    portable,
                    [
                        '$x9',
                        [wp, ['val->i64', pv], wn, ['val->i64', nv]],
                        [
                            'if',
                            ['and', ['==', ['and', ['or', wp, wn], 7], 0], ['>', wp, 0], ['u<=', wn, 2147483648]],
                            [
                                '$x8',
                                [
                                    p,
                                    [shr, wp, 3],
                                    n,
                                    [shr, wn, 3],
                                    totb,
                                    ['and', ['+', n, 23], -8],
                                    cur,
                                    ['hp-get'],
                                    nxt,
                                    ['+', cur, totb]
                                ],
                                [
                                    '$x11',
                                    ['and', ['u>=', nxt, cur], ['u<=', nxt, ['hl-get']]],
                                    ['hp-set', nxt],
                                    [
                                        'let',
                                        [[pp, ptr, ['i64->ptr', cur]]],
                                        ['$x3', pp, 0, ['or', [shl, totb, 8], 248], 8, n],
                                        [
                                            '$x11',
                                            ['>', n, 0],
                                            [store, i64, ['i64->ptr', nxt], -8, 0],
                                            [
                                                impl,
                                                [
                                                    'x86-64',
                                                    [
                                                        'if',
                                                        ['u<=', n, 64],
                                                        [tailcall, "rt_w1f_u8_copy_short", ['i64->val', ['or', cur, 5]], ['+', cur, 16], p, n],
                                                        [
                                                            'if',
                                                            ['u<=', n, 2048],
                                                            [tailcall, "rt_w1f_u8_copy_avx_ret", ['i64->val', ['or', cur, 5]], ['+', cur, 16], p, n],
                                                            [memcpy, ['i64->ptr', ['+', cur, 16]], ['i64->ptr', p], n]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    aarch64,
                                                    [
                                                        'if',
                                                        ['u<=', n, 64],
                                                        [tailcall, "rt_w1f_u8_copy_short", ['i64->val', ['or', cur, 5]], ['+', cur, 16], p, n],
                                                        [tailcall, "rt_w1f_u8_copy_avx_ret", ['i64->val', ['or', cur, 5]], ['+', cur, 16], p, n]
                                                    ]
                                                ],
                                                [portable, [memcpy, ['i64->ptr', ['+', cur, 16]], ['i64->ptr', p], n]]
                                            ]
                                        ],
                                        [ret, ['i64->val', ['or', cur, 5]]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [tailcall, "rt_ffi_read_bytes_slow", pv, nv]
        ],
        [
            routine,
            "rt_ffi_write_bytes",
            [[pv, val], [capv, val], [b, val]],
            val,
            '__sb__',
            [
                impl,
                [wasm32, [tailcall, "rt_ffi_write_bytes_slow", pv, capv, b]],
                [
                    portable,
                    [
                        '$x9',
                        [wp, ['val->i64', pv], wc, ['val->i64', capv], wb, ['val->i64', b]],
                        [
                            'if',
                            ['and', ['==', ['and', ['or', wp, wc], 7], 0], ['>', wp, 0], ['u<=', wc, 2147483648]],
                            [
                                '$x9',
                                [tg, ['and', wb, 7]],
                                [
                                    'if',
                                    ['==', tg, 2],
                                    [
                                        '$x8',
                                        [obj, ['-', wb, 2], n, [load, i64, ['i64->ptr', obj], 8]],
                                        ['$x16', ['u<=', n, [shr, wc, 3]], "rt_ffi_memcpy_raw", [shr, wp, 3], ['+', obj, 16], n]
                                    ],
                                    [
                                        'if',
                                        ['==', tg, 5],
                                        [
                                            '$x8',
                                            [obj, ['-', wb, 5], hdr, [load, i64, ['i64->ptr', obj], 0]],
                                            [
                                                'if',
                                                ['==', ['and', hdr, 248], 248],
                                                [
                                                    'let',
                                                    [[n, i64, [load, i64, ['i64->ptr', obj], 8]]],
                                                    ['$x16', ['u<=', n, [shr, wc, 3]], "rt_ffi_memcpy_raw", [shr, wp, 3], ['+', obj, 16], n]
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
            [tailcall, "rt_ffi_write_bytes_slow", pv, capv, b]
        ],
        [
            routine,
            "rt_ffi_read_str",
            [[pv, val], [nv, val]],
            val,
            '__sb__',
            [
                impl,
                [wasm32, [tailcall, "rt_ffi_read_str_slow", pv, nv]],
                [
                    portable,
                    [
                        '$x9',
                        [wp, ['val->i64', pv], wn, ['val->i64', nv]],
                        [
                            '$x11',
                            ['and', ['==', ['and', ['or', wp, wn], 7], 0], ['>', wp, 0], ['u<=', wn, 536870912]],
                            ['$x13', wn, [ret, [data, "rt_d_empty"]]],
                            [
                                '$x8',
                                [
                                    p,
                                    [shr, wp, 3],
                                    n,
                                    [shr, wn, 3],
                                    totb,
                                    ['and', ['+', n, 24], -8],
                                    cur,
                                    ['hp-get'],
                                    nxt,
                                    ['+', cur, totb]
                                ],
                                [
                                    '$x11',
                                    ['and', ['u>=', nxt, cur], ['u<=', nxt, ['hl-get']]],
                                    ['hp-set', nxt],
                                    [
                                        'let',
                                        [[pp, ptr, ['i64->ptr', cur]]],
                                        ['$x3', pp, 0, ['or', [shl, totb, 8], 16], 8, n],
                                        [store, i64, ['i64->ptr', nxt], -8, 0],
                                        [
                                            impl,
                                            [
                                                'x86-64',
                                                [
                                                    'if',
                                                    ['u<=', n, 64],
                                                    [tailcall, "rt_w1f_u8_copy_short", ['i64->val', ['or', cur, 2]], ['+', cur, 16], p, n],
                                                    [
                                                        'if',
                                                        ['u<=', n, 2048],
                                                        [tailcall, "rt_w1f_u8_copy_avx_ret", ['i64->val', ['or', cur, 2]], ['+', cur, 16], p, n],
                                                        [memcpy, ['i64->ptr', ['+', cur, 16]], ['i64->ptr', p], n]
                                                    ]
                                                ]
                                            ],
                                            [
                                                aarch64,
                                                [
                                                    'if',
                                                    ['u<=', n, 64],
                                                    [tailcall, "rt_w1f_u8_copy_short", ['i64->val', ['or', cur, 2]], ['+', cur, 16], p, n],
                                                    [tailcall, "rt_w1f_u8_copy_avx_ret", ['i64->val', ['or', cur, 2]], ['+', cur, 16], p, n]
                                                ]
                                            ],
                                            [portable, [memcpy, ['i64->ptr', ['+', cur, 16]], ['i64->ptr', p], n]]
                                        ],
                                        [ret, ['i64->val', ['or', cur, 2]]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [tailcall, "rt_ffi_read_str_slow", pv, nv]
        ],
        [
            routine,
            "rt_ffi_read_cstr",
            [[pv, val], [maxv, val]],
            val,
            '__sb__',
            [
                '$x8',
                [p, [call, "rt_ffi_val_to_u64", pv], max_n, [call, "rt_ffi_val_to_i64", maxv]],
                ['if', ['==', p, 0], [ret, [nil]]],
                ['if', ['<', max_n, 0], '__oob__'],
                [
                    '$x9',
                    [lim, ['if', ['>', max_n, 16777216], 16777216, max_n], top, 0, n, 0, found, 0],
                    [
                        impl,
                        [wasm32, ['set!', top, [shl, [call, "rt_wasm_memory_size"], 16]], ['if', ['u>', p, top], '__oob__']],
                        [portable, [progn]]
                    ],
                    [
                        while,
                        ['<', n, lim],
                        [
                            '$x9',
                            [addr, ['+', p, n]],
                            [
                                '$x11',
                                ['and', ['>', n, 0], ['u<', addr, p]],
                                ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_ptr_ovf"]],
                                [ret, [nil]]
                            ],
                            [impl, [wasm32, ['if', ['u>=', addr, top], '__oob__']], [portable, [progn]]],
                            ['$x13', ['$x5', ['i64->ptr', addr], 0], [progn, ['set!', found, 1], [break]]]
                        ],
                        ['set!', n, ['+', n, 1]]
                    ],
                    [
                        '$x11',
                        ['==', found, 0],
                        ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_cstr_term"]],
                        [ret, [nil]]
                    ],
                    [
                        'let*',
                        [[s, val, [call, "rt_str_alloc", n]], [dst, i64, ['+', ['-', ['val->i64', s], 2], 16]]],
                        ['if', ['>', n, 0], [memcpy, ['i64->ptr', dst], ['i64->ptr', p], n]],
                        [ret, s]
                    ]
                ]
            ]
        ]
    ].

%% Cold slow paths for rt_ffi_read_bytes, rt_ffi_write_bytes, and rt_ffi_read_str.
% local
xa_air_rt_pal_ffi_bytes_slow() ->
    [
        [
            routine,
            "rt_ffi_read_bytes_slow",
            [[pv, val], [nv, val]],
            val,
            [
                '$x8',
                [p, [call, "rt_ffi_val_to_u64", pv], n, [call, "rt_ffi_val_to_i64", nv]],
                ['if', ['==', p, 0], '__nul__'],
                ['if', ['or', ['<', n, 0], ['u>', n, 268435456]], '__oob__'],
                ['if', ['>', n, 0], [call, "rt_ffi_ptr_add_raw", p, n]],
                [
                    'let*',
                    [
                        ['$x2', totb, ['and', ['+', ['+', 16, n], 7], -8], raw, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', raw]]
                    ],
                    ['$x3', pp, 0, ['or', [shl, totb, 8], 248], 8, n],
                    [
                        '$x11',
                        ['>', n, 0],
                        [store, i64, pp, ['-', totb, 8], 0],
                        [
                            impl,
                            [aarch64, [call, "rt_ffi_memcpy_raw", ['+', raw, 16], p, n]],
                            [portable, [memcpy, ['i64->ptr', ['+', raw, 16]], ['i64->ptr', p], n]]
                        ]
                    ],
                    [ret, ['i64->val', ['or', raw, 5]]]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_write_bytes_slow",
            [[pv, val], [capv, val], [b, val]],
            val,
            [
                '$x8',
                [p, [call, "rt_ffi_val_to_u64", pv], cap, [call, "rt_ffi_val_to_i64", capv]],
                ['if', ['==', p, 0], '__nul__'],
                [
                    '$x8',
                    [w, ['val->i64', b], tg, ['and', w, 7]],
                    [
                        'if',
                        ['==', tg, 5],
                        [
                            '$x8',
                            [obj, ['-', w, 5], hdr, [load, i64, ['i64->ptr', obj], 0]],
                            [
                                '$x11',
                                ['!=', ['and', hdr, 248], 248],
                                ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_not_u8v_or_str"]],
                                [ret, [nil]]
                            ],
                            [
                                'let',
                                [[n, i64, [load, i64, ['i64->ptr', obj], 8]]],
                                ['if', ['or', ['<', cap, 0], ['u>', n, cap]], '__oob__'],
                                [
                                    '$x11',
                                    ['>', n, 0],
                                    [call, "rt_ffi_ptr_add_raw", p, n],
                                    [memcpy, ['i64->ptr', p], ['i64->ptr', ['+', obj, 16]], n]
                                ],
                                [ret, ['fix-word', [shl, n, 3]]]
                            ]
                        ]
                    ],
                    [
                        '$x11',
                        ['!=', tg, 2],
                        ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_not_u8v_or_str"]],
                        [ret, [nil]]
                    ],
                    [
                        '$x8',
                        [obj, ['-', w, 2], n, [load, i64, ['i64->ptr', obj], 8]],
                        ['if', ['or', ['<', cap, 0], ['u>', n, cap]], '__oob__'],
                        [
                            '$x11',
                            ['>', n, 0],
                            [call, "rt_ffi_ptr_add_raw", p, n],
                            [memcpy, ['i64->ptr', p], ['i64->ptr', ['+', obj, 16]], n]
                        ],
                        [ret, ['fix-word', [shl, n, 3]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_read_str_slow",
            [[pv, val], [nv, val]],
            val,
            [
                '$x8',
                [p, [call, "rt_ffi_val_to_u64", pv], n, [call, "rt_ffi_val_to_i64", nv]],
                ['if', ['==', p, 0], '__nul__'],
                ['if', ['or', ['<', n, 0], ['u>', n, 268435456]], '__oob__'],
                ['if', ['>', n, 0], [call, "rt_ffi_ptr_add_raw", p, n]],
                [
                    'let*',
                    [[s, val, [call, "rt_str_alloc", n]], [dst, i64, ['+', ['-', ['val->i64', s], 2], 16]]],
                    [
                        'if',
                        ['>', n, 0],
                        [
                            impl,
                            [aarch64, [call, "rt_ffi_memcpy_raw", dst, p, n]],
                            [portable, [memcpy, ['i64->ptr', dst], ['i64->ptr', p], n]]
                        ]
                    ],
                    [ret, s]
                ]
            ]
        ]
    ].

%% Look up interned symbol `el` in a small `(sym . val)` alist via pointer `eq`, returning `el` unchanged on miss.
% local
xa_air_rt_alist_val(El, Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> El;
        false -> case (El =:= al_car(al_car(Ps))) of
            true -> al_cdr(al_car(Ps));
            false -> xa_air_rt_alist_val(El, al_cdr(Ps))
        end
    end.

%% Reverse proper list `xs` onto improper or proper tail `tail` in one tail-recursive pass.
% local
xa_air_rt_rev_tail(Xs, Tail) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Tail;
        false -> xa_air_rt_rev_tail(al_cdr(Xs), al_cons(al_car(Xs), Tail))
    end.

%% Single-pass explicit-stack substitution for a single `(k . v)` pair with `pending` and `done` kept in registers
%% (1 cons + 1 pointer `eq` per atom; zero stack-frame re-boxing, zero map allocation).
% local
xa_air_rt_sub1_walk(Pending, Done, Stk, K, V) ->
    case (not (is_list(Pending) andalso Pending =/= [])) of
        true -> Built = xa_air_rt_rev_tail(
            Done,
            case (Pending =:= K) of
                true -> V;
                false -> Pending
            end
        ),
        case (Stk =:= nil orelse Stk =:= []) of
            true -> Built;
            false ->
                Up = al_car(Stk),
                xa_air_rt_sub1_walk(al_car(Up), al_cons(Built, al_cdr(Up)), al_cdr(Stk), K, V)
        end;
        false -> case al_pairp(al_car(Pending)) of
            true -> xa_air_rt_sub1_walk(al_car(Pending), nil, al_cons(al_cons(al_cdr(Pending), Done), Stk), K, V);
            false -> El = al_car(Pending),
            xa_air_rt_sub1_walk(
                al_cdr(Pending),
                al_cons(case (El =:= K) of
                    true -> V;
                    false -> El
                end, Done),
                Stk,
                K,
                V
            )
        end
    end.

%% Single-pass explicit-stack substitution for 2 `(k . v)` pairs kept in registers (zero alist/symbolp/map overhead).
% local
xa_air_rt_sub2_walk(Pending, Done, Stk, K1, V1, K2, V2) ->
    case (not (is_list(Pending) andalso Pending =/= [])) of
        true -> Tail = case (Pending =:= K1) of
            true -> V1;
            false -> case (Pending =:= K2) of
                true -> V2;
                false -> Pending
            end
        end,
        Built = xa_air_rt_rev_tail(Done, Tail),
        case (Stk =:= nil orelse Stk =:= []) of
            true -> Built;
            false ->
                Up = al_car(Stk),
                xa_air_rt_sub2_walk(al_car(Up), al_cons(Built, al_cdr(Up)), al_cdr(Stk), K1, V1, K2, V2)
        end;
        false -> case al_pairp(al_car(Pending)) of
            true -> xa_air_rt_sub2_walk(
                al_car(Pending),
                nil,
                al_cons(al_cons(al_cdr(Pending), Done), Stk),
                K1,
                V1,
                K2,
                V2
            );
            false -> El = al_car(Pending),
            Nel = case (El =:= K1) of
                true -> V1;
                false -> case (El =:= K2) of
                    true -> V2;
                    false -> El
                end
            end,
            xa_air_rt_sub2_walk(al_cdr(Pending), al_cons(Nel, Done), Stk, K1, V1, K2, V2)
        end
    end.

%% Single-pass explicit-stack substitution for 3 `(k . v)` pairs kept in registers (zero alist/symbolp/map overhead).
% local
xa_air_rt_sub3_walk(Pending, Done, Stk, K1, V1, K2, V2, K3, V3) ->
    case (not (is_list(Pending) andalso Pending =/= [])) of
        true -> Tail = case (Pending =:= K1) of
            true -> V1;
            false -> case (Pending =:= K2) of
                true -> V2;
                false -> case (Pending =:= K3) of
                    true -> V3;
                    false -> Pending
                end
            end
        end,
        Built = xa_air_rt_rev_tail(Done, Tail),
        case (Stk =:= nil orelse Stk =:= []) of
            true -> Built;
            false ->
                Up = al_car(Stk),
                xa_air_rt_sub3_walk(al_car(Up), al_cons(Built, al_cdr(Up)), al_cdr(Stk), K1, V1, K2, V2, K3, V3)
        end;
        false -> case al_pairp(al_car(Pending)) of
            true -> xa_air_rt_sub3_walk(
                al_car(Pending),
                nil,
                al_cons(al_cons(al_cdr(Pending), Done), Stk),
                K1,
                V1,
                K2,
                V2,
                K3,
                V3
            );
            false -> El = al_car(Pending),
            Nel = case (El =:= K1) of
                true -> V1;
                false -> case (El =:= K2) of
                    true -> V2;
                    false -> case (El =:= K3) of
                        true -> V3;
                        false -> El
                    end
                end
            end,
            xa_air_rt_sub3_walk(al_cdr(Pending), al_cons(Nel, Done), Stk, K1, V1, K2, V2, K3, V3)
        end
    end.

%% Single-pass explicit-stack tree substitution over `(sym . val)` alist `ps` via pointer `eq` with `pending`/`done`
%% in registers. Handles both proper lists and improper (dotted) pairs without recursing into substituted values.
% local
xa_air_rt_sub_walk(Pending, Done, Stk, Ps) ->
    case (not (is_list(Pending) andalso Pending =/= [])) of
        true -> Tail = case ((not (Pending =:= nil orelse Pending =:= [])) andalso is_atom(Pending)) of
            true -> xa_air_rt_alist_val(Pending, Ps);
            false -> Pending
        end,
        Built = xa_air_rt_rev_tail(Done, Tail),
        case (Stk =:= nil orelse Stk =:= []) of
            true -> Built;
            false ->
                Up = al_car(Stk),
                xa_air_rt_sub_walk(al_car(Up), al_cons(Built, al_cdr(Up)), al_cdr(Stk), Ps)
        end;
        false -> case al_pairp(al_car(Pending)) of
            true -> xa_air_rt_sub_walk(al_car(Pending), nil, al_cons(al_cons(al_cdr(Pending), Done), Stk), Ps);
            false -> El = al_car(Pending),
            Nel = case ((not (El =:= nil orelse El =:= [])) andalso is_atom(El)) of
                true -> xa_air_rt_alist_val(El, Ps);
                false -> El
            end,
            xa_air_rt_sub_walk(al_cdr(Pending), al_cons(Nel, Done), Stk, Ps)
        end
    end.

%% Substitute every `(sym . val)` pair in `pairs` throughout `form` in a single pass (last-wins on duplicate keys).
%% Non-symbol or `nil` keys are ignored across all arities so proper list terminators and integer literals stay intact.
xa_air_rt_pal_ffi_sub(Form, Pairs) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Form;
        false -> case (not (is_list(Form) andalso Form =/= [])) of
            true -> case ((not (Form =:= nil orelse Form =:= [])) andalso is_atom(Form)) of
                true -> xa_air_rt_alist_val(Form, lists:reverse(Pairs));
                false -> Form
            end;
            false -> case al_null(al_cdr(Pairs)) of
                true -> P1 = al_car(Pairs),
                K1 = al_car(P1),
                case ((not (K1 =:= nil orelse K1 =:= [])) andalso is_atom(K1)) of
                    true -> xa_air_rt_sub1_walk(Form, nil, nil, K1, al_cdr(P1));
                    false -> Form
                end;
                false -> case al_null(al_cdr(al_cdr(Pairs))) of
                    true -> P1_1 = al_car(Pairs),
                    P2 = al_car(al_cdr(Pairs)),
                    K1_1 = al_car(P1_1),
                    K2 = al_car(P2),
                    case ((not (K1_1 =:= nil orelse K1_1 =:= [])) andalso
                        is_atom(K1_1) andalso
                        (not (K2 =:= nil orelse K2 =:= [])) andalso
                        is_atom(K2)) of
                        true -> xa_air_rt_sub2_walk(Form, nil, nil, K2, al_cdr(P2), K1_1, al_cdr(P1_1));
                        false -> xa_air_rt_sub_walk(Form, nil, nil, lists:reverse(Pairs))
                    end;
                    false -> case al_null(al_cdr(al_cdr(al_cdr(Pairs)))) of
                        true -> P1_2 = al_car(Pairs),
                        P2_1 = al_car(al_cdr(Pairs)),
                        P3 = al_car(al_cdr(al_cdr(Pairs))),
                        K1_2 = al_car(P1_2),
                        K2_1 = al_car(P2_1),
                        K3 = al_car(P3),
                        case ((not (K1_2 =:= nil orelse K1_2 =:= [])) andalso
                            is_atom(K1_2) andalso
                            (not (K2_1 =:= nil orelse K2_1 =:= [])) andalso
                            is_atom(K2_1) andalso
                            (not (K3 =:= nil orelse K3 =:= [])) andalso
                            is_atom(K3)) of
                            true -> xa_air_rt_sub3_walk(Form, nil, nil, K3, al_cdr(P3), K2_1, al_cdr(P2_1), K1_2, al_cdr(P1_2));
                            false -> xa_air_rt_sub_walk(Form, nil, nil, lists:reverse(Pairs))
                        end;
                        false -> xa_air_rt_sub_walk(Form, nil, nil, lists:reverse(Pairs))
                    end
                end
            end
        end
    end.

%% Pair parallel lists `keys` and `vals` into a `(sym . val)` alist in last-wins order for `xa-air-rt-sub-walk`.
% local
xa_air_rt_zip_alist(Keys, Vals, Acc) ->
    case ((Keys =:= nil orelse Keys =:= []) orelse (Vals =:= nil orelse Vals =:= [])) of
        true -> Acc;
        false -> xa_air_rt_zip_alist(al_cdr(Keys), al_cdr(Vals), al_cons(al_cons(al_car(Keys), al_car(Vals)), Acc))
    end.

%% Instantiate `tmpl` once per value row in `rows` by substituting `keys` -> row values in a single pass (last-wins).
%% A row with one extra leading `routine` tag before a string routine name drops that tag so `sync-doc-links`
%% indexes `(routine "<name>"` without colliding with a legitimate `routine` value; mismatched arity fails closed.
xa_air_rt_sub_rows(Tmpl, Keys, Rows, Acc) ->
    case (Rows =:= nil orelse Rows =:= []) of
        true -> lists:reverse(Acc);
        false ->
            R0 = al_car(Rows),
            Klen = al_len(Keys),
            Vals = case ((is_list(R0) andalso R0 =/= []) andalso
                (al_car(R0) =:= routine) andalso
                al_pairp(al_cdr(R0)) andalso
                is_list(al_car(al_cdr(R0))) andalso
                (al_len(al_cdr(R0)) == Klen)) of
                true -> al_cdr(R0);
                false -> R0
            end,
            case (not (al_len(Vals) == Klen)) of
                true -> error("xa-air-rt-sub-rows: row arity mismatch");
                false ->
                    Built = case (Klen =:= 0) of
                        true -> Tmpl;
                        false -> case (not (is_list(Tmpl) andalso Tmpl =/= [])) of
                            true -> case ((not (Tmpl =:= nil orelse Tmpl =:= [])) andalso is_atom(Tmpl)) of
                                true -> xa_air_rt_alist_val(Tmpl, xa_air_rt_zip_alist(Keys, Vals, nil));
                                false -> Tmpl
                            end;
                            false -> case (Klen =:= 1) of
                                true -> K1 = al_car(Keys),
                                case ((not (K1 =:= nil orelse K1 =:= [])) andalso is_atom(K1)) of
                                    true -> xa_air_rt_sub1_walk(Tmpl, nil, nil, K1, al_car(Vals));
                                    false -> Tmpl
                                end;
                                false -> case (Klen =:= 2) of
                                    true -> K1_1 = al_car(Keys),
                                    K2 = al_nth(1, Keys),
                                    case ((not (K1_1 =:= nil orelse K1_1 =:= [])) andalso
                                        is_atom(K1_1) andalso
                                        (not (K2 =:= nil orelse K2 =:= [])) andalso
                                        is_atom(K2)) of
                                        true -> xa_air_rt_sub2_walk(Tmpl, nil, nil, K2, al_nth(1, Vals), K1_1, al_car(Vals));
                                        false -> xa_air_rt_sub_walk(Tmpl, nil, nil, xa_air_rt_zip_alist(Keys, Vals, nil))
                                    end;
                                    false -> case (Klen =:= 3) of
                                        true -> K1_2 = al_car(Keys),
                                        K2_1 = al_nth(1, Keys),
                                        K3 = al_nth(2, Keys),
                                        case ((not (K1_2 =:= nil orelse K1_2 =:= [])) andalso
                                            is_atom(K1_2) andalso
                                            (not (K2_1 =:= nil orelse K2_1 =:= [])) andalso
                                            is_atom(K2_1) andalso
                                            (not (K3 =:= nil orelse K3 =:= [])) andalso
                                            is_atom(K3)) of
                                            true -> xa_air_rt_sub3_walk(Tmpl, nil, nil, K3, al_nth(2, Vals), K2_1, al_nth(1, Vals), K1_2, al_car(Vals));
                                            false -> xa_air_rt_sub_walk(Tmpl, nil, nil, xa_air_rt_zip_alist(Keys, Vals, nil))
                                        end;
                                        false -> xa_air_rt_sub_walk(Tmpl, nil, nil, xa_air_rt_zip_alist(Keys, Vals, nil))
                                    end
                                end
                            end
                        end
                    end,
                    xa_air_rt_sub_rows(Tmpl, Keys, al_cdr(Rows), al_cons(Built, Acc))
            end
    end.

%% Specialized 4-key register-passed walker for `xa-air-rt-pal-ffi-expand` (`__SB__`, `__NUL__`, `__OOB__`, `__OVF__`).
% local
xa_air_rt_ffi_exp_walk(Pending, Done, Stk, Sb, Nul, Oob, Ovf) ->
    case (not (is_list(Pending) andalso Pending =/= [])) of
        true -> Tail = case (Pending =:= '__sb__') of
            true -> Sb;
            false -> case (Pending =:= '__nul__') of
                true -> Nul;
                false -> case (Pending =:= '__oob__') of
                    true -> Oob;
                    false -> case (Pending =:= '__ovf__') of
                        true -> Ovf;
                        false -> Pending
                    end
                end
            end
        end,
        Built = xa_air_rt_rev_tail(Done, Tail),
        case (Stk =:= nil orelse Stk =:= []) of
            true -> Built;
            false ->
                Up = al_car(Stk),
                xa_air_rt_ffi_exp_walk(al_car(Up), al_cons(Built, al_cdr(Up)), al_cdr(Stk), Sb, Nul, Oob, Ovf)
        end;
        false -> case al_pairp(al_car(Pending)) of
            true -> xa_air_rt_ffi_exp_walk(
                al_car(Pending),
                nil,
                al_cons(al_cons(al_cdr(Pending), Done), Stk),
                Sb,
                Nul,
                Oob,
                Ovf
            );
            false -> El = al_car(Pending),
            Nel = case (El =:= '__sb__') of
                true -> Sb;
                false -> case (El =:= '__nul__') of
                    true -> Nul;
                    false -> case (El =:= '__oob__') of
                        true -> Oob;
                        false -> case (El =:= '__ovf__') of
                            true -> Ovf;
                            false -> El
                        end
                    end
                end
            end,
            xa_air_rt_ffi_exp_walk(al_cdr(Pending), al_cons(Nel, Done), Stk, Sb, Nul, Oob, Ovf)
        end
    end.

%% Expand repeated sandbox-gate and FFI trap shorthands across a routine bundle.
xa_air_rt_pal_ffi_expand(Forms) ->
    Sb = ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
    Nul = [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]],
    Oob = [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]],
    Ovf = [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_int_ovf"]], [ret, [nil]]],
    case (is_list(Forms) andalso Forms =/= []) of
        true -> xa_air_rt_ffi_exp_walk(Forms, nil, nil, Sb, Nul, Oob, Ovf);
        false -> case (Forms =:= '__sb__') of
            true -> Sb;
            false -> case (Forms =:= '__nul__') of
                true -> Nul;
                false -> case (Forms =:= '__oob__') of
                    true -> Oob;
                    false -> case (Forms =:= '__ovf__') of
                        true -> Ovf;
                        false -> Forms
                    end
                end
            end
        end
    end.

%% Build scalar FFI read/write routines from a quoted spec table `((r|w|ru|wu name sz fast slow) ...)`.
% local
xa_air_rt_pal_ffi_scalar_list(Specs, Acc) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Sp = al_car(Specs),
            Kd = al_car(Sp),
            Tmpl = case (Kd =:= r) of
                true -> [
                    routine,
                    '__nm__',
                    [[pv, val], [offv, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    '__sb__',
                    [
                        'let',
                        [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]]],
                        [
                            'if',
                            ['and', ['==', ['and', ['or', wp, wo], 7], 0], ['>', wp, 0]],
                            [
                                'let',
                                [[sum, i64, ['+', wp, wo]]],
                                ['if', ['and', ['>', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]]], '__fast__']
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                            [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                            [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]]
                        ],
                        ['if', ['==', addr, 0], '__nul__'],
                        [call, "rt_ffi_ptr_add_raw", addr, '__sz__'],
                        '__slow__'
                    ]
                ];
                false -> case (Kd =:= ru) of
                    true -> [
                        routine,
                        '__nm__',
                        [[pv, val], [offv, val]],
                        '->',
                        [f64],
                        [attrs, noguard],
                        [
                            'if',
                            ['==', ['tc-load', sandbox], 2],
                            [progn, ['call-void', "rt_ffi_sb_cap_val"], [ret, [f, 0.0]]]
                        ],
                        [
                            'let',
                            [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]]],
                            [
                                'if',
                                ['and', ['==', ['and', ['or', wp, wo], 7], 0], ['>', wp, 0]],
                                [
                                    'let',
                                    [[sum, i64, ['+', wp, wo]]],
                                    ['if', ['and', ['>', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]]], '__fast__']
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                                [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                                [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]]
                            ],
                            [
                                'if',
                                ['==', addr, 0],
                                [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [f, 0.0]]]
                            ],
                            [call, "rt_ffi_ptr_add_raw", addr, '__sz__'],
                            '__slow__'
                        ]
                    ];
                    false -> case (Kd =:= wu) of
                        true -> [
                            routine,
                            '__nm__',
                            [[pv, val], [offv, val], [x, f64]],
                            '->',
                            [val],
                            [attrs, noguard],
                            '__sb__',
                            [
                                'let',
                                [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]]],
                                [
                                    'if',
                                    ['and', ['==', ['and', ['or', wp, wo], 7], 0], ['>', wp, 0]],
                                    [
                                        'let',
                                        [[sum, i64, ['+', wp, wo]]],
                                        ['if', ['and', ['>', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]]], '__fast__']
                                    ]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                                    [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                                    [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]]
                                ],
                                ['if', ['==', addr, 0], '__nul__'],
                                [call, "rt_ffi_ptr_add_raw", addr, '__sz__'],
                                '__slow__'
                            ]
                        ];
                        false -> [
                            routine,
                            '__nm__',
                            [[pv, val], [offv, val], [v, val]],
                            '->',
                            [val],
                            [attrs, noguard],
                            '__sb__',
                            '__fast__',
                            '__slow__'
                        ]
                    end
                end
            end,
            R = xa_air_rt_pal_ffi_sub(
                Tmpl,
                [
                    al_cons('__nm__', al_nth(1, Sp)),
                    al_cons('__sz__', al_nth(2, Sp)),
                    al_cons('__fast__', al_nth(3, Sp)),
                    al_cons('__slow__', al_nth(4, Sp))
                ]
            ),
            xa_air_rt_pal_ffi_scalar_list(al_cdr(Specs), al_cons(R, Acc))
    end.

%% Build a bulk foreign-to/from-typed-vector routine for 8-byte element subtag (`err-fn` nil => read, non-nil => write).
% local
xa_air_rt_pal_ffi_vec_rw(Name, Sub, ErrFn) ->
    xa_air_rt_pal_ffi_sub(
        case (ErrFn =:= nil orelse ErrFn =:= []) of
            true ->
                [
                    routine,
                    '__nm__',
                    [[pv, val], [nv, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    '__sb__',
                    [
                        'let*',
                        [[p, i64, [call, "rt_ffi_val_to_u64", pv]], [n, i64, [call, "rt_ffi_val_to_i64", nv]]],
                        ['if', ['==', p, 0], '__nul__'],
                        ['if', ['or', ['<', n, 0], ['u>', n, 33554432]], '__oob__'],
                        ['if', ['>', n, 0], [call, "rt_ffi_ptr_add_raw", p, [shl, n, 3]]],
                        [
                            'let*',
                            [
                                [totb, i64, ['+', 16, [shl, n, 3]]],
                                [raw, i64, [call, "rt_alloc", totb]],
                                [pp, ptr, ['i64->ptr', raw]]
                            ],
                            [store, i64, pp, 0, ['or', [shl, totb, 8], '__sub__']],
                            [store, i64, pp, 8, n],
                            [
                                'if',
                                ['>', n, 0],
                                [
                                    impl,
                                    [aarch64, [call, "rt_ffi_memcpy_raw", ['+', raw, 16], p, [shl, n, 3]]],
                                    [portable, [memcpy, ['i64->ptr', ['+', raw, 16]], ['i64->ptr', p], [shl, n, 3]]]
                                ]
                            ],
                            [ret, ['i64->val', ['or', raw, 5]]]
                        ]
                    ]
                ];
            false ->
                [
                    routine,
                    '__nm__',
                    [[pv, val], [capv, val], [v, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    '__sb__',
                    [
                        'let*',
                        [[p, i64, [call, "rt_ffi_val_to_u64", pv]], [cap, i64, [call, "rt_ffi_val_to_i64", capv]]],
                        ['if', ['==', p, 0], '__nul__'],
                        [
                            'let',
                            [[w, i64, ['val->i64', v]]],
                            ['if', ['!=', ['and', w, 7], 5], [tailcall, '__err__', w]],
                            [
                                'let*',
                                [[ov, i64, ['-', w, 5]], [hdr, i64, [load, i64, ['i64->ptr', ov], 0]]],
                                ['if', ['!=', ['and', hdr, 248], '__sub__'], [tailcall, '__err__', w]],
                                [
                                    'let',
                                    [[n, i64, [load, i64, ['i64->ptr', ov], 8]]],
                                    ['if', ['or', ['<', cap, 0], ['u>', n, cap]], '__oob__'],
                                    [
                                        'if',
                                        ['>', n, 0],
                                        [
                                            progn,
                                            [call, "rt_ffi_ptr_add_raw", p, [shl, n, 3]],
                                            [
                                                impl,
                                                [aarch64, [call, "rt_ffi_memcpy_raw", p, ['+', ov, 16], [shl, n, 3]]],
                                                [portable, [memcpy, ['i64->ptr', p], ['i64->ptr', ['+', ov, 16]], [shl, n, 3]]]
                                            ]
                                        ]
                                    ],
                                    [tailcall, "rt_ffi_i64_to_val", n]
                                ]
                            ]
                        ]
                    ]
                ]
        end,
        [al_cons('__nm__', Name), al_cons('__sub__', Sub), al_cons('__err__', ErrFn)]
    ).

%% Fixed-width scalar FFI reads/writes (i64, f64, i64-fx, i32, u32).
% local
xa_air_rt_pal_ffi_wide_scalars() ->
    xa_air_rt_pal_ffi_scalar_list([
        [
            r,
            "rt_ffi_read_i64",
            8,
            [
                'let*',
                [[x, i64, [load, i64, ['i64->ptr', [sar, sum, 3]], 0]], [s, i64, [shl, x, 3]]],
                ['if', ['==', [sar, s, 3], x], [ret, ['i64->val', s]]],
                [tailcall, "rt_i64_to_val", x]
            ],
            ['let', [[x, i64, [load, i64, ['i64->ptr', addr], 0]]], [tailcall, "rt_ffi_i64_to_val", x]]
        ],
        [
            w,
            "rt_ffi_write_i64",
            8,
            [
                'let',
                [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]], [wv, i64, ['val->i64', v]]],
                [
                    'if',
                    ['and', ['==', ['and', ['or', ['or', wp, wo], wv], 7], 0], ['>', wp, 0]],
                    [
                        'let',
                        [[sum, i64, ['+', wp, wo]]],
                        [
                            'if',
                            ['and', ['>', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]]],
                            [progn, [store, i64, ['i64->ptr', [sar, sum, 3]], 0, [sar, wv, 3]], [ret, [nil]]]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                    [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]]
                ],
                ['if', ['==', addr, 0], '__nul__'],
                [call, "rt_ffi_ptr_add_raw", addr, 8],
                [
                    'let',
                    [[x, i64, [call, "rt_ffi_val_to_i64", v]]],
                    [store, i64, ['i64->ptr', addr], 0, x],
                    [ret, [nil]]
                ]
            ]
        ],
        [
            ru,
            "rt_ffi_read_f64_u",
            8,
            [ret, [load, f64, ['i64->ptr', [sar, sum, 3]], 0]],
            [ret, [load, f64, ['i64->ptr', addr], 0]]
        ],
        [
            wu,
            "rt_ffi_write_f64_u",
            8,
            [progn, [store, f64, ['i64->ptr', [sar, sum, 3]], 0, x], [ret, [nil]]],
            [progn, [store, f64, ['i64->ptr', addr], 0, x], [ret, [nil]]]
        ],
        [
            w,
            "rt_ffi_write_f64",
            8,
            [
                'let',
                [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]]],
                [
                    'if',
                    ['and', ['==', ['and', ['or', wp, wo], 7], 0], ['>', wp, 0]],
                    [
                        'let',
                        [[sum, i64, ['+', wp, wo]]],
                        [
                            'if',
                            ['and', ['>', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]]],
                            [
                                'let',
                                [[x, f64, [call, "rt_f64_unbox", v]]],
                                [store, f64, ['i64->ptr', [sar, sum, 3]], 0, x],
                                [ret, [nil]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                    [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]]
                ],
                ['if', ['==', addr, 0], '__nul__'],
                [call, "rt_ffi_ptr_add_raw", addr, 8],
                ['let', [[x, f64, [call, "rt_f64_unbox", v]]], [store, f64, ['i64->ptr', addr], 0, x], [ret, [nil]]]
            ]
        ],
        [
            r,
            "rt_ffi_read_i64_fx",
            8,
            [
                'let*',
                [[x, i64, [load, i64, ['i64->ptr', [sar, sum, 3]], 0]], [s, i64, [shl, x, 3]]],
                ['if', ['==', [sar, s, 3], x], [ret, ['i64->val', s]]],
                ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_int_ovf"]],
                [ret, [nil]]
            ],
            [
                'let*',
                [[x, i64, [load, i64, ['i64->ptr', addr], 0]], [s, i64, [shl, x, 3]]],
                ['if', ['!=', [sar, s, 3], x], '__ovf__'],
                [ret, ['i64->val', s]]
            ]
        ],
        [
            r,
            "rt_ffi_read_u16",
            2,
            [
                'let',
                [[w, i16, [load, i16, ['i64->ptr', [sar, sum, 3]], 0]]],
                [ret, ['i64->val', [shl, [zext, i64, w], 3]]]
            ],
            [
                'let',
                [[w, i16, [load, i16, ['i64->ptr', addr], 0]]],
                [ret, ['i64->val', [shl, [zext, i64, w], 3]]]
            ]
        ],
        [
            w,
            "rt_ffi_write_u16",
            2,
            [
                'let',
                [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]], [wv, i64, ['val->i64', v]]],
                [
                    'if',
                    ['and', ['==', ['and', ['or', ['or', wp, wo], wv], 7], 0], ['>', wp, 0]],
                    [
                        'let',
                        [[sum, i64, ['+', wp, wo]], [iv, i64, [sar, wv, 3]]],
                        [
                            'if',
                            ['and', ['>', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]], ['u<=', iv, 65535]],
                            [progn, [store, i16, ['i64->ptr', [sar, sum, 3]], 0, [trunc, i16, iv]], [ret, [nil]]]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                    [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]],
                    [x, i64, [call, "rt_ffi_val_to_i64", v]]
                ],
                ['if', ['==', addr, 0], '__nul__'],
                [call, "rt_ffi_ptr_add_raw", addr, 2],
                ['if', ['or', ['<', x, 0], ['>', x, 65535]], '__ovf__'],
                [store, i16, ['i64->ptr', addr], 0, [trunc, i16, x]],
                [ret, [nil]]
            ]
        ],
        [
            r,
            "rt_ffi_read_u64",
            8,
            [
                'let',
                [[x, i64, [load, i64, ['i64->ptr', [sar, sum, 3]], 0]]],
                ['if', ['u<', x, 1152921504606846976], [ret, ['i64->val', [shl, x, 3]]]],
                [tailcall, "rt_u64_to_val", x]
            ],
            [tailcall, "rt_ffi_u64_to_val", [load, i64, ['i64->ptr', addr], 0]]
        ],
        [
            r,
            "rt_ffi_read_i32",
            4,
            [
                'let',
                [[w, i32, [load, i32, ['i64->ptr', [sar, sum, 3]], 0]]],
                [ret, ['i64->val', [shl, [sext, i64, w], 3]]]
            ],
            [
                'let',
                [[w, i32, [load, i32, ['i64->ptr', addr], 0]]],
                [ret, ['i64->val', [shl, [sext, i64, w], 3]]]
            ]
        ],
        [
            r,
            "rt_ffi_read_u32",
            4,
            [
                'let',
                [[w, i32, [load, i32, ['i64->ptr', [sar, sum, 3]], 0]]],
                [ret, ['i64->val', [shl, [zext, i64, w], 3]]]
            ],
            [
                'let',
                [[w, i32, [load, i32, ['i64->ptr', addr], 0]]],
                [ret, ['i64->val', [shl, [zext, i64, w], 3]]]
            ]
        ],
        [
            w,
            "rt_ffi_write_i32",
            4,
            [
                'let',
                [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]], [wv, i64, ['val->i64', v]]],
                [
                    'if',
                    ['and', ['==', ['and', ['or', ['or', wp, wo], wv], 7], 0], ['>', wp, 0]],
                    [
                        'let',
                        [[sum, i64, ['+', wp, wo]], [iv, i64, [sar, wv, 3]]],
                        [
                            'if',
                            [
                                'and',
                                ['>', sum, 0],
                                ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]],
                                ['u<=', ['+', iv, 2147483648], 6442450943]
                            ],
                            [progn, [store, i32, ['i64->ptr', [sar, sum, 3]], 0, [trunc, i32, iv]], [ret, [nil]]]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                    [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]],
                    [x, i64, [call, "rt_ffi_val_to_i64", v]]
                ],
                ['if', ['==', addr, 0], '__nul__'],
                [call, "rt_ffi_ptr_add_raw", addr, 4],
                ['if', ['or', ['<', x, -2147483648], ['>', x, 4294967295]], '__ovf__'],
                [store, i32, ['i64->ptr', addr], 0, [trunc, i32, x]],
                [ret, [nil]]
            ]
        ]
    ], [
        [
            routine,
            "rt_ffi_read_f64",
            [[pv, val], [offv, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_f64_box", [call, "rt_ffi_read_f64_u", pv, offv]]
        ],
        [
            routine,
            "rt_ffi_err_int_ovf",
            nil,
            '->',
            [val],
            [attrs, noguard],
            ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_int_ovf"]],
            [ret, [nil]]
        ]
    ]).

%% Secret key storage outside the moving GC heap: a page-aligned anonymous mapping excluded from core dumps and
%% dropped from fork children, plus a wipe that the optimizer can never merge, sink or delete.
% local
xa_air_rt_pal_ffi_secret_memory() ->
    [
        [
            routine,
            "rt_ffi_secret_alloc",
            [[nv, val]],
            val,
            '__sb__',
            [
                '$x9',
                [n, [call, "rt_ffi_val_to_i64", nv], lk, 0],
                ['$x11', ['<', n, 0], ['$x10', n, ['-', 0, n], lk, 1]],
                ['if', ['or', ['<=', n, 0], ['u>', n, 268435456]], '__oob__'],
                [
                    '$x8',
                    [sz, ['and', ['+', n, 4095], -4096], m, [call, "rt_pal_mmap_anon", sz]],
                    ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [progn, ['call-void', "rt_gc_oom"], [ret, [nil]]]],
                    [call, "rt_pal_madvise", m, sz, 16],
                    [call, "rt_pal_madvise", m, sz, 18],
                    ['$x12', lk, [store, i64, ['i64->ptr', m], 0, [call, "rt_pal_mlock", m, sz]]],
                    [tailcall, "rt_ffi_u64_to_val", m]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_zeroize",
            [[pv, val], [nv, val]],
            val,
            '__sb__',
            [
                '$x8',
                [d, [call, "rt_ffi_val_to_u64", pv], n, [call, "rt_ffi_val_to_i64", nv]],
                ['if', ['==', d, 0], '__nul__'],
                ['if', ['or', ['<', n, 0], ['u>', n, 268435456]], '__oob__'],
                [
                    '$x11',
                    ['>', n, 0],
                    [call, "rt_ffi_ptr_add_raw", d, n],
                    [
                        'let',
                        [[i, i64, 0]],
                        [
                            while,
                            ['and', ['<', i, n], ['!=', ['and', ['+', d, i], 7], 0]],
                            ['store-rel', i8, ['i64->ptr', ['+', d, i]], 0, [trunc, i8, 0]],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [
                            while,
                            ['<=', ['+', i, 8], n],
                            ['store-rel', i64, ['i64->ptr', ['+', d, i]], 0, 0],
                            ['set!', i, ['+', i, 8]]
                        ],
                        [
                            while,
                            ['<', i, n],
                            ['store-rel', i8, ['i64->ptr', ['+', d, i]], 0, [trunc, i8, 0]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [fence]
                ],
                [tailcall, "rt_ffi_i64_to_val", n]
            ]
        ]
    ].

%% Read and write foreign u8 values and provide byte copy and fill.
% local
xa_air_rt_pal_ffi_byte_memory() ->
    [
        [
            routine,
            "rt_ffi_read_u8",
            [[pv, val], [offv, val]],
            val,
            '__sb__',
            [
                '$x9',
                [wp, ['val->i64', pv], wo, ['val->i64', offv]],
                [
                    'if',
                    ['and', ['==', ['and', ['or', wp, wo], 7], 0], ['>', wp, 0]],
                    [
                        '$x9',
                        [sum, ['+', wp, wo]],
                        [
                            'if',
                            ['and', ['>', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]]],
                            [
                                'let',
                                [[b, i8, [load, i8, ['i64->ptr', [sar, sum, 3]], 0]]],
                                [ret, ['i64->val', [shl, [zext, i64, b], 3]]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                '$x8',
                [
                    p,
                    [call, "rt_ffi_val_to_u64", pv],
                    off,
                    [call, "rt_ffi_val_to_i64", offv],
                    addr,
                    [call, "rt_ffi_ptr_add_raw", p, off]
                ],
                ['if', ['==', addr, 0], '__nul__'],
                ['let', [[b, i8, [load, i8, ['i64->ptr', addr], 0]]], [ret, ['i64->val', [shl, [zext, i64, b], 3]]]]
            ]
        ],
        [
            routine,
            "rt_ffi_write_u8",
            [[pv, val], [offv, val], [bv, val]],
            val,
            '__sb__',
            [
                '$x9',
                [wp, ['val->i64', pv], wo, ['val->i64', offv], wb, ['val->i64', bv]],
                [
                    'if',
                    ['and', ['==', ['and', ['or', ['or', wp, wo], wb], 7], 0], ['>', wp, 0]],
                    [
                        '$x9',
                        [sum, ['+', wp, wo], bi, [sar, wb, 3]],
                        [
                            '$x11',
                            [
                                'and',
                                ['and', ['>', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]]],
                                ['and', ['>=', bi, 0], ['<=', bi, 255]]
                            ],
                            ['$x4', ['i64->ptr', [sar, sum, 3]], 0, bi],
                            [ret, [nil]]
                        ]
                    ]
                ]
            ],
            [
                '$x8',
                [
                    p,
                    [call, "rt_ffi_val_to_u64", pv],
                    off,
                    [call, "rt_ffi_val_to_i64", offv],
                    addr,
                    [call, "rt_ffi_ptr_add_raw", p, off],
                    bi,
                    [call, "rt_ffi_val_to_i64", bv]
                ],
                ['if', ['==', addr, 0], '__nul__'],
                ['if', ['or', ['<', bi, 0], ['>', bi, 255]], '__ovf__'],
                ['$x4', ['i64->ptr', addr], 0, bi],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_ffi_memcpy",
            [[dstv, val], [srcv, val], [nv, val]],
            val,
            '__sb__',
            [
                '$x9',
                [wd, ['val->i64', dstv], ws, ['val->i64', srcv], wn, ['val->i64', nv]],
                [
                    '$x16',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', wd, ws], wn], 7], 0],
                        ['<=', wd, 0],
                        ['<=', ws, 0],
                        ['u>', wn, 2147483648]
                    ],
                    "rt_ffi_memcpy_slow",
                    dstv,
                    srcv,
                    nv
                ],
                [tailcall, "rt_ffi_memcpy_raw", [shr, wd, 3], [shr, ws, 3], [shr, wn, 3]]
            ]
        ],
        [
            routine,
            "rt_ffi_memset",
            [[dstv, val], [bv, val], [nv, val]],
            val,
            '__sb__',
            [
                impl,
                [wasm32, [tailcall, "rt_ffi_memset_slow", dstv, bv, nv]],
                [
                    portable,
                    [
                        '$x9',
                        [wd, ['val->i64', dstv], wb, ['val->i64', bv], wn, ['val->i64', nv]],
                        [
                            '$x16',
                            [
                                'or',
                                ['!=', ['and', ['or', ['or', wd, wb], wn], 7], 0],
                                ['<=', wd, 0],
                                ['u>', wb, 2040],
                                ['u>', wn, 2147483648]
                            ],
                            "rt_ffi_memset_slow",
                            dstv,
                            bv,
                            nv
                        ],
                        ['$x13', wn, [ret, nv]],
                        [
                            '$x9',
                            [d, [shr, wd, 3], b, [shr, wb, 3], n, [shr, wn, 3]],
                            [
                                'if',
                                ['u<=', n, 128],
                                [tailcall, "rt_w1f_u8_fill_short", nv, d, b, n],
                                [tailcall, "rt_w1f_u8_fill_avx_ret", nv, d, b, n]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_memset_slow",
            [[dstv, val], [bv, val], [nv, val]],
            val,
            [
                '$x8',
                [
                    d,
                    [call, "rt_ffi_val_to_u64", dstv],
                    bi,
                    [call, "rt_ffi_val_to_i64", bv],
                    n,
                    [call, "rt_ffi_val_to_i64", nv]
                ],
                ['if', ['==', d, 0], '__nul__'],
                ['if', ['or', ['<', bi, 0], ['>', bi, 255]], '__ovf__'],
                ['if', ['or', ['<', n, 0], ['u>', n, 268435456]], '__oob__'],
                [
                    '$x11',
                    ['>', n, 0],
                    [call, "rt_ffi_ptr_add_raw", d, n],
                    [
                        'if',
                        ['u>', n, 128],
                        ['call-void', "rt_w1f_u8_fill_avx", d, bi, n],
                        [memset, ['i64->ptr', d], [trunc, i8, bi], n]
                    ]
                ],
                [tailcall, "rt_ffi_i64_to_val", n]
            ]
        ]
    ].

%% Copy foreign f64 and i64 arrays to and from runtime vectors.
% local
xa_air_rt_pal_ffi_f64_vectors() ->
    al_cons(xa_air_rt_pal_ffi_vec_rw("rt_ffi_read_f64_vec", 56, nil), ([
    [
        routine,
        "rt_ffi_read_f64_vec_into",
        [[dstv, val], [pv, val], [nv, val]],
        '->',
        [val],
        [attrs, noguard],
        '__sb__',
        [
            'let',
            [[wd, i64, ['val->i64', dstv]]],
            ['if', ['!=', ['and', wd, 7], 5], [tailcall, "rt_w1d_err_not_f64v_val", wd]],
            [
                'let*',
                [[ov, i64, ['-', wd, 5]], [hdr, i64, [load, i64, ['i64->ptr', ov], 0]]],
                ['if', ['!=', ['and', hdr, 248], 56], [tailcall, "rt_w1d_err_not_f64v_val", wd]],
                [
                    'let*',
                    [[nchk, i64, [call, "rt_ffi_val_to_i64", nv]], [dlen0, i64, [load, i64, ['i64->ptr', ov], 8]]],
                    ['if', ['or', ['<', nchk, 0], ['!=', nchk, dlen0]], '__oob__']
                ],
                [tailcall, "rt_ffi_read_f64_vec", pv, nv]
            ]
        ]
    ],
    [
        routine,
        "rt_fbip_ffi_read_f64_vec_into",
        [[dstv, val], [pv, val], [nv, val]],
        '->',
        [val],
        [attrs, noguard],
        '__sb__',
        [
            'let',
            [[wd, i64, ['val->i64', dstv]]],
            ['if', ['!=', ['and', wd, 7], 5], [tailcall, "rt_w1d_err_not_f64v_val", wd]],
            [
                'let*',
                [[ov, i64, ['-', wd, 5]], [hdr, i64, [load, i64, ['i64->ptr', ov], 0]]],
                ['if', ['!=', ['and', hdr, 248], 56], [tailcall, "rt_w1d_err_not_f64v_val", wd]],
                [
                    'let*',
                    [
                        [nchk, i64, [call, "rt_ffi_val_to_i64", nv]],
                        [dlen0, i64, [load, i64, ['i64->ptr', ['-', wd, 5]], 8]]
                    ],
                    ['if', ['or', ['<', nchk, 0], ['!=', nchk, dlen0]], '__oob__']
                ],
                [
                    'let*',
                    [
                        [ns, i64, ['tc-load', 'nursery-start']],
                        [ab, i64, ['tc-load', 'arena-base']],
                        [ne, i64, ['tc-load', 'nursery-end']],
                        [lo, i64, [select, ['u<', ns, ab], ab, ns]]
                    ],
                    [
                        'if',
                        [
                            'and',
                            ['or', ['u<', ov, lo], ['u>=', ov, ne]],
                            [
                                'or',
                                ['!=', ab, 0],
                                ['!=', ['tc-load', 'arena-depth'], 0],
                                ['and', ['!=', ['tc-load', sandbox], 0], ['!=', ['tc-load', sandbox], 3]],
                                ['u<', ov, ['tc-load', 'old-start']],
                                ['u>=', ov, ['tc-load', 'old-bump']]
                            ]
                        ],
                        [tailcall, "rt_ffi_read_f64_vec", pv, nv]
                    ]
                ],
                [
                    'let*',
                    [
                        [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                        [n, i64, [call, "rt_ffi_val_to_i64", nv]],
                        [dlen, i64, [load, i64, ['i64->ptr', ov], 8]]
                    ],
                    ['if', ['==', p, 0], '__nul__'],
                    ['if', ['or', ['<', n, 0], ['!=', n, dlen]], '__oob__'],
                    [
                        'if',
                        ['>', n, 0],
                        [
                            progn,
                            [call, "rt_ffi_ptr_add_raw", p, [shl, n, 3]],
                            [
                                impl,
                                [aarch64, [call, "rt_ffi_memcpy_raw", ['+', ov, 16], p, [shl, n, 3]]],
                                [portable, [memcpy, ['i64->ptr', ['+', ov, 16]], ['i64->ptr', p], [shl, n, 3]]]
                            ]
                        ]
                    ],
                    [ret, dstv]
                ]
            ]
        ]
    ]
] ++ [
    xa_air_rt_pal_ffi_vec_rw("rt_ffi_write_f64_vec", 56, "rt_w1d_err_not_f64v_val"),
    xa_air_rt_pal_ffi_vec_rw("rt_ffi_read_i64_vec", 136, nil),
    xa_air_rt_pal_ffi_vec_rw("rt_ffi_write_i64_vec", 136, "rt_w1d_err_not_i64v_val")
])).

%% Shared NEON (AArch64) and scalar fallback tails for rt_pal_f64_dot_{avx,sse}.
% local
xa_air_rt_pal_ffi_dot_tail() ->
    [
        [
            '__a64__',
            aarch64,
            [
                'let',
                [
                    [a0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                    [b0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                    [a1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                    [b1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                    [a2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                    [b2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                    [a3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                    [b3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                    [ca, ptr, pa],
                    [cb, ptr, pb],
                    [k, i64, 0],
                    [lim16, i64, ['and', m, -16]],
                    [res, f64, [f, 0.0]]
                ],
                [
                    while,
                    ['<', k, lim16],
                    ['set!', a0, [vfma, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0], a0]],
                    ['set!', b0, [vfma, [vload, [vec, f64, 2], ca, 16], [vload, [vec, f64, 2], cb, 16], b0]],
                    ['set!', a1, [vfma, [vload, [vec, f64, 2], ca, 32], [vload, [vec, f64, 2], cb, 32], a1]],
                    ['set!', b1, [vfma, [vload, [vec, f64, 2], ca, 48], [vload, [vec, f64, 2], cb, 48], b1]],
                    ['set!', a2, [vfma, [vload, [vec, f64, 2], ca, 64], [vload, [vec, f64, 2], cb, 64], a2]],
                    ['set!', b2, [vfma, [vload, [vec, f64, 2], ca, 80], [vload, [vec, f64, 2], cb, 80], b2]],
                    ['set!', a3, [vfma, [vload, [vec, f64, 2], ca, 96], [vload, [vec, f64, 2], cb, 96], a3]],
                    ['set!', b3, [vfma, [vload, [vec, f64, 2], ca, 112], [vload, [vec, f64, 2], cb, 112], b3]],
                    ['set!', ca, ['ptr+', ca, 128]],
                    ['set!', cb, ['ptr+', cb, 128]],
                    ['set!', k, ['+', k, 16]]
                ],
                ['set!', a0, [vadd, a0, a1]],
                ['set!', b0, [vadd, b0, b1]],
                ['set!', a2, [vadd, a2, a3]],
                ['set!', b2, [vadd, b2, b3]],
                ['set!', a0, [vadd, a0, a2]],
                ['set!', b0, [vadd, b0, b2]],
                [
                    while,
                    ['<=', ['+', k, 4], m],
                    ['set!', a0, [vfma, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0], a0]],
                    ['set!', b0, [vfma, [vload, [vec, f64, 2], ca, 16], [vload, [vec, f64, 2], cb, 16], b0]],
                    ['set!', ca, ['ptr+', ca, 32]],
                    ['set!', cb, ['ptr+', cb, 32]],
                    ['set!', k, ['+', k, 4]]
                ],
                [
                    'let',
                    [[x, [vec, f64, 2], [vadd, a0, b0]]],
                    [
                        'if',
                        ['<=', ['+', k, 2], m],
                        [
                            progn,
                            ['set!', x, [vadd, x, [vmul, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0]]]],
                            ['set!', ca, ['ptr+', ca, 16]],
                            ['set!', cb, ['ptr+', cb, 16]],
                            ['set!', k, ['+', k, 2]]
                        ]
                    ],
                    ['set!', res, [fadd, [vget, f64, x, 0], [vget, f64, x, 1]]],
                    ['if', ['<', k, m], ['set!', res, [fadd, res, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]]]
                ],
                [ret, res]
            ]
        ],
        [
            '__port__',
            portable,
            [
                'let',
                [[ca, ptr, pa], [cb, ptr, pb], [k, i64, 0], [res, f64, [f, 0.0]]],
                [
                    while,
                    ['<', k, m],
                    ['set!', res, [fadd, res, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]],
                    ['set!', ca, ['ptr+', ca, 8]],
                    ['set!', cb, ['ptr+', cb, 8]],
                    ['set!', k, ['+', k, 1]]
                ],
                [ret, res]
            ]
        ]
    ].

%% Supply the AVX2 and NEON variants of the foreign f64 dot kernel.
% local
xa_air_rt_pal_ffi_dot_avx() ->
    xa_air_rt_pal_ffi_sub(
        [
            [
                routine,
                "rt_pal_f64_dot_avx",
                [[pa, ptr], [pb, ptr], [m, i64]],
                '->',
                [f64],
                [attrs, noguard],
                [
                    impl,
                    [
                        'x86-64',
                        [
                            'let',
                            [
                                [y0, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                [y1, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                [y2, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                [y3, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                [ca, ptr, pa],
                                [cb, ptr, pb],
                                [k, i64, 0],
                                [lim16, i64, ['and', m, -16]],
                                [lim32, i64, ['and', m, -32]],
                                [res, f64, [f, 0.0]]
                            ],
                            [
                                while,
                                ['<', k, lim32],
                                ['set!', y0, [vfma, [vload, [vec, f64, 4], ca, 0], [vload, [vec, f64, 4], cb, 0], y0]],
                                ['set!', y1, [vfma, [vload, [vec, f64, 4], ca, 32], [vload, [vec, f64, 4], cb, 32], y1]],
                                ['set!', y2, [vfma, [vload, [vec, f64, 4], ca, 64], [vload, [vec, f64, 4], cb, 64], y2]],
                                ['set!', y3, [vfma, [vload, [vec, f64, 4], ca, 96], [vload, [vec, f64, 4], cb, 96], y3]],
                                ['set!', y0, [vfma, [vload, [vec, f64, 4], ca, 128], [vload, [vec, f64, 4], cb, 128], y0]],
                                ['set!', y1, [vfma, [vload, [vec, f64, 4], ca, 160], [vload, [vec, f64, 4], cb, 160], y1]],
                                ['set!', y2, [vfma, [vload, [vec, f64, 4], ca, 192], [vload, [vec, f64, 4], cb, 192], y2]],
                                ['set!', y3, [vfma, [vload, [vec, f64, 4], ca, 224], [vload, [vec, f64, 4], cb, 224], y3]],
                                ['set!', ca, ['ptr+', ca, 256]],
                                ['set!', cb, ['ptr+', cb, 256]],
                                ['set!', k, ['+', k, 32]]
                            ],
                            [
                                'if',
                                ['<', k, lim16],
                                [
                                    progn,
                                    ['set!', y0, [vfma, [vload, [vec, f64, 4], ca, 0], [vload, [vec, f64, 4], cb, 0], y0]],
                                    ['set!', y1, [vfma, [vload, [vec, f64, 4], ca, 32], [vload, [vec, f64, 4], cb, 32], y1]],
                                    ['set!', y2, [vfma, [vload, [vec, f64, 4], ca, 64], [vload, [vec, f64, 4], cb, 64], y2]],
                                    ['set!', y3, [vfma, [vload, [vec, f64, 4], ca, 96], [vload, [vec, f64, 4], cb, 96], y3]],
                                    ['set!', ca, ['ptr+', ca, 128]],
                                    ['set!', cb, ['ptr+', cb, 128]],
                                    ['set!', k, ['+', k, 16]]
                                ]
                            ],
                            ['set!', y0, [vadd, y0, y1]],
                            ['set!', y2, [vadd, y2, y3]],
                            ['set!', y0, [vadd, y0, y2]],
                            [
                                while,
                                ['<=', ['+', k, 4], m],
                                ['set!', y0, [vfma, [vload, [vec, f64, 4], ca, 0], [vload, [vec, f64, 4], cb, 0], y0]],
                                ['set!', ca, ['ptr+', ca, 32]],
                                ['set!', cb, ['ptr+', cb, 32]],
                                ['set!', k, ['+', k, 4]]
                            ],
                            [
                                'let*',
                                [
                                    [hi, [vec, f64, 2], [vget, [vec, f64, 2], y0, 1]],
                                    [lo, [vec, f64, 2], [vget, [vec, f64, 2], y0, 0]]
                                ],
                                [vzeroupper],
                                [
                                    'let',
                                    [[x, [vec, f64, 2], [vadd, lo, hi]]],
                                    [
                                        'if',
                                        ['<=', ['+', k, 2], m],
                                        [
                                            progn,
                                            ['set!', x, [vadd, x, [vmul, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0]]]],
                                            ['set!', ca, ['ptr+', ca, 16]],
                                            ['set!', cb, ['ptr+', cb, 16]],
                                            ['set!', k, ['+', k, 2]]
                                        ]
                                    ],
                                    ['set!', res, [fadd, [vget, f64, x, 0], [vget, f64, x, 1]]],
                                    ['if', ['<', k, m], ['set!', res, [fadd, res, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]]]
                                ]
                            ],
                            [ret, res]
                        ]
                    ],
                    '__a64__',
                    '__port__'
                ]
            ]
        ],
        xa_air_rt_pal_ffi_dot_tail()
    ).

%% Supply the SSE and portable variants of the foreign f64 dot kernel.
% local
xa_air_rt_pal_ffi_dot_sse() ->
    xa_air_rt_pal_ffi_sub(
        [
            [
                routine,
                "rt_pal_f64_dot_sse",
                [[pa, ptr], [pb, ptr], [m, i64]],
                '->',
                [f64],
                [attrs, noguard],
                [
                    impl,
                    [
                        'x86-64',
                        [
                            'let',
                            [
                                [x0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                [x1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                [x2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                [x3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                [ca, ptr, pa],
                                [cb, ptr, pb],
                                [k, i64, 0],
                                [lim8, i64, ['and', m, -8]],
                                [res, f64, [f, 0.0]]
                            ],
                            [
                                while,
                                ['<', k, lim8],
                                ['set!', x0, [vadd, x0, [vmul, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0]]]],
                                ['set!', x1, [vadd, x1, [vmul, [vload, [vec, f64, 2], ca, 16], [vload, [vec, f64, 2], cb, 16]]]],
                                ['set!', x2, [vadd, x2, [vmul, [vload, [vec, f64, 2], ca, 32], [vload, [vec, f64, 2], cb, 32]]]],
                                ['set!', x3, [vadd, x3, [vmul, [vload, [vec, f64, 2], ca, 48], [vload, [vec, f64, 2], cb, 48]]]],
                                ['set!', ca, ['ptr+', ca, 64]],
                                ['set!', cb, ['ptr+', cb, 64]],
                                ['set!', k, ['+', k, 8]]
                            ],
                            ['set!', x0, [vadd, x0, x1]],
                            ['set!', x2, [vadd, x2, x3]],
                            ['set!', x0, [vadd, x0, x2]],
                            [
                                while,
                                ['<=', ['+', k, 2], m],
                                ['set!', x0, [vadd, x0, [vmul, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0]]]],
                                ['set!', ca, ['ptr+', ca, 16]],
                                ['set!', cb, ['ptr+', cb, 16]],
                                ['set!', k, ['+', k, 2]]
                            ],
                            ['set!', res, [fadd, [vget, f64, x0, 0], [vget, f64, x0, 1]]],
                            ['if', ['<', k, m], ['set!', res, [fadd, res, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]]],
                            [ret, res]
                        ]
                    ],
                    '__a64__',
                    '__port__'
                ]
            ]
        ],
        xa_air_rt_pal_ffi_dot_tail()
    ).

%% Shared NEON (AArch64) and scalar fallback tails for rt_pal_f64_dot_norm_{avx,sse}.
% local
xa_air_rt_pal_ffi_dot_norm_tail() ->
    [
        [
            '__a64__',
            aarch64,
            [
                'let',
                [
                    [d0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                    [d1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                    [d2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                    [d3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                    [n0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                    [n1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                    [n2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                    [n3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                    [ca, ptr, pa],
                    [cb, ptr, pb],
                    [k, i64, 0],
                    [lim8, i64, ['and', m, -8]],
                    [dres, f64, [f, 0.0]],
                    [nres, f64, [f, 0.0]]
                ],
                [
                    while,
                    ['<', k, lim8],
                    [
                        'let',
                        [[vb0, [vec, f64, 2], [vload, [vec, f64, 2], cb, 0]]],
                        ['set!', d0, [vfma, [vload, [vec, f64, 2], ca, 0], vb0, d0]],
                        ['set!', n0, [vfma, vb0, vb0, n0]]
                    ],
                    [
                        'let',
                        [[vb1, [vec, f64, 2], [vload, [vec, f64, 2], cb, 16]]],
                        ['set!', d1, [vfma, [vload, [vec, f64, 2], ca, 16], vb1, d1]],
                        ['set!', n1, [vfma, vb1, vb1, n1]]
                    ],
                    [
                        'let',
                        [[vb2, [vec, f64, 2], [vload, [vec, f64, 2], cb, 32]]],
                        ['set!', d2, [vfma, [vload, [vec, f64, 2], ca, 32], vb2, d2]],
                        ['set!', n2, [vfma, vb2, vb2, n2]]
                    ],
                    [
                        'let',
                        [[vb3, [vec, f64, 2], [vload, [vec, f64, 2], cb, 48]]],
                        ['set!', d3, [vfma, [vload, [vec, f64, 2], ca, 48], vb3, d3]],
                        ['set!', n3, [vfma, vb3, vb3, n3]]
                    ],
                    ['set!', ca, ['ptr+', ca, 64]],
                    ['set!', cb, ['ptr+', cb, 64]],
                    ['set!', k, ['+', k, 8]]
                ],
                ['set!', d0, [vadd, d0, d1]],
                ['set!', d2, [vadd, d2, d3]],
                ['set!', d0, [vadd, d0, d2]],
                ['set!', n0, [vadd, n0, n1]],
                ['set!', n2, [vadd, n2, n3]],
                ['set!', n0, [vadd, n0, n2]],
                [
                    while,
                    ['<=', ['+', k, 2], m],
                    [
                        'let',
                        [[vb, [vec, f64, 2], [vload, [vec, f64, 2], cb, 0]]],
                        ['set!', d0, [vfma, [vload, [vec, f64, 2], ca, 0], vb, d0]],
                        ['set!', n0, [vfma, vb, vb, n0]]
                    ],
                    ['set!', ca, ['ptr+', ca, 16]],
                    ['set!', cb, ['ptr+', cb, 16]],
                    ['set!', k, ['+', k, 2]]
                ],
                ['set!', dres, [fadd, [vget, f64, d0, 0], [vget, f64, d0, 1]]],
                ['set!', nres, [fadd, [vget, f64, n0, 0], [vget, f64, n0, 1]]],
                [
                    'if',
                    ['<', k, m],
                    [
                        'let',
                        [[sb, f64, [load, f64, cb, 0]]],
                        ['set!', dres, [fadd, dres, [fmul, [load, f64, ca, 0], sb]]],
                        ['set!', nres, [fadd, nres, [fmul, sb, sb]]]
                    ]
                ],
                [ret, dres, nres]
            ]
        ],
        [
            '__port__',
            portable,
            [
                'let',
                [[ca, ptr, pa], [cb, ptr, pb], [k, i64, 0], [dres, f64, [f, 0.0]], [nres, f64, [f, 0.0]]],
                [
                    while,
                    ['<', k, m],
                    [
                        'let',
                        [[sb, f64, [load, f64, cb, 0]]],
                        ['set!', dres, [fadd, dres, [fmul, [load, f64, ca, 0], sb]]],
                        ['set!', nres, [fadd, nres, [fmul, sb, sb]]]
                    ],
                    ['set!', ca, ['ptr+', ca, 8]],
                    ['set!', cb, ['ptr+', cb, 8]],
                    ['set!', k, ['+', k, 1]]
                ],
                [ret, dres, nres]
            ]
        ]
    ].

%% Single-pass AVX2+FMA3 (x86-64) / NEON (AArch64) fused dot(a,b) and norm2(b) kernel (m >= 4).
%% Loads b[i] once into vector registers and drives 4 independent FMA chains for dot and 4 for norm2.
%% Win64 allocates only xmm0..xmm5, too few for those eight live 256-bit accumulators, so it runs the 4-chain
%% rt_pal_f64_dot_avx twice (dot(a,b), then dot(b,b)): same lane split and summation order, bit-identical results.
% local
xa_air_rt_pal_ffi_dot_norm_avx() ->
    xa_air_rt_pal_ffi_sub(
        [
            [
                routine,
                "rt_pal_f64_dot_norm_avx",
                [[pa, ptr], [pb, ptr], [m, i64]],
                '->',
                [f64, f64],
                [attrs, noguard],
                [
                    impl,
                    [
                        'x86-64-pc-windows-msvc',
                        [
                            'let',
                            [
                                [dres, f64, [call, "rt_pal_f64_dot_avx", pa, pb, m]],
                                [nres, f64, [call, "rt_pal_f64_dot_avx", pb, pb, m]]
                            ],
                            [ret, dres, nres]
                        ]
                    ],
                    [
                        'x86-64',
                        [
                            'let',
                            [
                                [d0, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                [d1, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                [d2, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                [d3, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                [n0, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                [n1, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                [n2, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                [n3, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                [ca, ptr, pa],
                                [cb, ptr, pb],
                                [k, i64, 0],
                                [lim16, i64, ['and', m, -16]],
                                [dres, f64, [f, 0.0]],
                                [nres, f64, [f, 0.0]]
                            ],
                            [
                                while,
                                ['<', k, lim16],
                                [
                                    'let',
                                    [[vb0, [vec, f64, 4], [vload, [vec, f64, 4], cb, 0]]],
                                    ['set!', d0, [vfma, [vload, [vec, f64, 4], ca, 0], vb0, d0]],
                                    ['set!', n0, [vfma, vb0, vb0, n0]]
                                ],
                                [
                                    'let',
                                    [[vb1, [vec, f64, 4], [vload, [vec, f64, 4], cb, 32]]],
                                    ['set!', d1, [vfma, [vload, [vec, f64, 4], ca, 32], vb1, d1]],
                                    ['set!', n1, [vfma, vb1, vb1, n1]]
                                ],
                                [
                                    'let',
                                    [[vb2, [vec, f64, 4], [vload, [vec, f64, 4], cb, 64]]],
                                    ['set!', d2, [vfma, [vload, [vec, f64, 4], ca, 64], vb2, d2]],
                                    ['set!', n2, [vfma, vb2, vb2, n2]]
                                ],
                                [
                                    'let',
                                    [[vb3, [vec, f64, 4], [vload, [vec, f64, 4], cb, 96]]],
                                    ['set!', d3, [vfma, [vload, [vec, f64, 4], ca, 96], vb3, d3]],
                                    ['set!', n3, [vfma, vb3, vb3, n3]]
                                ],
                                ['set!', ca, ['ptr+', ca, 128]],
                                ['set!', cb, ['ptr+', cb, 128]],
                                ['set!', k, ['+', k, 16]]
                            ],
                            ['set!', d0, [vadd, d0, d1]],
                            ['set!', d2, [vadd, d2, d3]],
                            ['set!', d0, [vadd, d0, d2]],
                            ['set!', n0, [vadd, n0, n1]],
                            ['set!', n2, [vadd, n2, n3]],
                            ['set!', n0, [vadd, n0, n2]],
                            [
                                while,
                                ['<=', ['+', k, 4], m],
                                [
                                    'let',
                                    [[vb, [vec, f64, 4], [vload, [vec, f64, 4], cb, 0]]],
                                    ['set!', d0, [vfma, [vload, [vec, f64, 4], ca, 0], vb, d0]],
                                    ['set!', n0, [vfma, vb, vb, n0]]
                                ],
                                ['set!', ca, ['ptr+', ca, 32]],
                                ['set!', cb, ['ptr+', cb, 32]],
                                ['set!', k, ['+', k, 4]]
                            ],
                            [
                                'let*',
                                [
                                    [dhi, [vec, f64, 2], [vget, [vec, f64, 2], d0, 1]],
                                    [dlo, [vec, f64, 2], [vget, [vec, f64, 2], d0, 0]],
                                    [nhi, [vec, f64, 2], [vget, [vec, f64, 2], n0, 1]],
                                    [nlo, [vec, f64, 2], [vget, [vec, f64, 2], n0, 0]]
                                ],
                                [vzeroupper],
                                [
                                    'let',
                                    [[dx, [vec, f64, 2], [vadd, dlo, dhi]], [nx, [vec, f64, 2], [vadd, nlo, nhi]]],
                                    [
                                        'if',
                                        ['<=', ['+', k, 2], m],
                                        [
                                            'let',
                                            [[vb, [vec, f64, 2], [vload, [vec, f64, 2], cb, 0]]],
                                            ['set!', dx, [vadd, dx, [vmul, [vload, [vec, f64, 2], ca, 0], vb]]],
                                            ['set!', nx, [vadd, nx, [vmul, vb, vb]]],
                                            ['set!', ca, ['ptr+', ca, 16]],
                                            ['set!', cb, ['ptr+', cb, 16]],
                                            ['set!', k, ['+', k, 2]]
                                        ]
                                    ],
                                    ['set!', dres, [fadd, [vget, f64, dx, 0], [vget, f64, dx, 1]]],
                                    ['set!', nres, [fadd, [vget, f64, nx, 0], [vget, f64, nx, 1]]],
                                    [
                                        'if',
                                        ['<', k, m],
                                        [
                                            'let',
                                            [[sb, f64, [load, f64, cb, 0]]],
                                            ['set!', dres, [fadd, dres, [fmul, [load, f64, ca, 0], sb]]],
                                            ['set!', nres, [fadd, nres, [fmul, sb, sb]]]
                                        ]
                                    ]
                                ]
                            ],
                            [ret, dres, nres]
                        ]
                    ],
                    '__a64__',
                    '__port__'
                ]
            ]
        ],
        xa_air_rt_pal_ffi_dot_norm_tail()
    ).

%% Supply the SSE and portable fused dot and norm kernel and its result boxing.
% local
xa_air_rt_pal_ffi_dot_norm_sse() ->
    xa_air_rt_pal_ffi_sub(
        [
            [
                routine,
                "rt_pal_f64_dot_norm_sse",
                [[pa, ptr], [pb, ptr], [m, i64]],
                '->',
                [f64, f64],
                [attrs, noguard],
                [
                    impl,
                    [
                        'x86-64',
                        [
                            'let',
                            [
                                [d0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                [d1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                [n0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                [n1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                [ca, ptr, pa],
                                [cb, ptr, pb],
                                [k, i64, 0],
                                [lim4, i64, ['and', m, -4]],
                                [dres, f64, [f, 0.0]],
                                [nres, f64, [f, 0.0]]
                            ],
                            [
                                while,
                                ['<', k, lim4],
                                [
                                    'let',
                                    [[vb0, [vec, f64, 2], [vload, [vec, f64, 2], cb, 0]]],
                                    ['set!', d0, [vadd, d0, [vmul, [vload, [vec, f64, 2], ca, 0], vb0]]],
                                    ['set!', n0, [vadd, n0, [vmul, vb0, vb0]]]
                                ],
                                [
                                    'let',
                                    [[vb1, [vec, f64, 2], [vload, [vec, f64, 2], cb, 16]]],
                                    ['set!', d1, [vadd, d1, [vmul, [vload, [vec, f64, 2], ca, 16], vb1]]],
                                    ['set!', n1, [vadd, n1, [vmul, vb1, vb1]]]
                                ],
                                ['set!', ca, ['ptr+', ca, 32]],
                                ['set!', cb, ['ptr+', cb, 32]],
                                ['set!', k, ['+', k, 4]]
                            ],
                            ['set!', d0, [vadd, d0, d1]],
                            ['set!', n0, [vadd, n0, n1]],
                            [
                                'if',
                                ['<=', ['+', k, 2], m],
                                [
                                    'let',
                                    [[vb, [vec, f64, 2], [vload, [vec, f64, 2], cb, 0]]],
                                    ['set!', d0, [vadd, d0, [vmul, [vload, [vec, f64, 2], ca, 0], vb]]],
                                    ['set!', n0, [vadd, n0, [vmul, vb, vb]]],
                                    ['set!', ca, ['ptr+', ca, 16]],
                                    ['set!', cb, ['ptr+', cb, 16]],
                                    ['set!', k, ['+', k, 2]]
                                ]
                            ],
                            ['set!', dres, [fadd, [vget, f64, d0, 0], [vget, f64, d0, 1]]],
                            ['set!', nres, [fadd, [vget, f64, n0, 0], [vget, f64, n0, 1]]],
                            [
                                'if',
                                ['<', k, m],
                                [
                                    'let',
                                    [[sb, f64, [load, f64, cb, 0]]],
                                    ['set!', dres, [fadd, dres, [fmul, [load, f64, ca, 0], sb]]],
                                    ['set!', nres, [fadd, nres, [fmul, sb, sb]]]
                                ]
                            ],
                            [ret, dres, nres]
                        ]
                    ],
                    '__a64__',
                    '__port__'
                ]
            ],
            [
                routine,
                "rt_pal_f64_box2",
                [[x, f64], [y, f64]],
                '->',
                [val, val],
                [attrs, noguard],
                [
                    'let*',
                    [[cur, i64, ['hp-get']], [nxt, i64, ['+', cur, 32]]],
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
                                [store, i64, pp, 16, 4312],
                                [store, f64, pp, 24, y],
                                [ret, ['i64->val', ['or', cur, 5]], ['i64->val', ['or', ['+', cur, 16], 5]]]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [xb, i64, ['f64->bits', x]],
                                [yb, i64, ['f64->bits', y]],
                                [p, i64, [call, "rt_alloc", 32]],
                                [pp, ptr, ['i64->ptr', p]]
                            ],
                            [store, i64, pp, 0, 4312],
                            [store, i64, pp, 8, xb],
                            [store, i64, pp, 16, 4312],
                            [store, i64, pp, 24, yb],
                            [ret, ['i64->val', ['or', p, 5]], ['i64->val', ['or', ['+', p, 16], 5]]]
                        ]
                    ]
                ]
            ]
        ],
        xa_air_rt_pal_ffi_dot_norm_tail()
    ).

%% Expose pointer-based dot operations and foreign buffer allocation.
% local
xa_air_rt_pal_ffi_dot_and_allocation() ->
    DotT = [
        routine,
        '__nm__',
        [[ap, val], [bp, val], [nv, val]],
        '->',
        '__rt__',
        [attrs, noguard],
        ['if', ['!=', ['tc-load', sandbox], 0], ['call-void', "rt_w1s_chk_cap", 512]],
        [
            'let',
            [[wa, i64, ['val->i64', ap]], [wb, i64, ['val->i64', bp]], [wn, i64, ['val->i64', nv]]],
            [
                'if',
                ['and', ['==', ['and', ['or', wa, ['or', wb, wn]], 7], 0], ['>=', ['or', wa, wb], 0]],
                [
                    'let',
                    [[n, i64, [sar, wn, 3]]],
                    [
                        'if',
                        ['or', ['<', n, 0], ['u>', n, 268435456]],
                        [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], '__eret__']
                    ],
                    ['if', ['==', n, 0], '__zret__'],
                    [
                        'let',
                        [[a, i64, [sar, wa, 3]], [b, i64, [sar, wb, 3]]],
                        [
                            'if',
                            ['or', ['==', a, 0], ['==', b, 0]],
                            [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], '__eret__']
                        ],
                        [
                            'if',
                            ['and', ['>=', n, 4], ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]],
                            '__avx__',
                            '__sse__'
                        ]
                    ]
                ]
            ]
        ],
        [
            'let*',
            [
                [a, i64, [call, "rt_ffi_val_to_u64", ap]],
                [b, i64, [call, "rt_ffi_val_to_u64", bp]],
                [n, i64, [call, "rt_ffi_val_to_i64", nv]]
            ],
            [
                'if',
                ['or', ['<', n, 0], ['u>', n, 268435456]],
                [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], '__eret__']
            ],
            ['if', ['==', n, 0], '__zret__'],
            [
                'if',
                ['or', ['==', a, 0], ['==', b, 0]],
                [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], '__eret__']
            ],
            [call, "rt_ffi_ptr_add_raw", a, [shl, n, 3]],
            [call, "rt_ffi_ptr_add_raw", b, [shl, n, 3]],
            [
                'if',
                ['and', ['>=', n, 4], ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]],
                '__avx__',
                '__sse__'
            ]
        ]
    ],
    Dots = xa_air_rt_sub_rows(
        DotT,
        ['__nm__', '__rt__', '__eret__', '__zret__', '__avx__', '__sse__'],
        [
            [
                routine,
                "rt_ffi_f64_dot_ptr_u",
                [f64],
                [ret, [f, 0.0]],
                [ret, [f, 0.0]],
                [tailcall, "rt_pal_f64_dot_avx", ['i64->ptr', a], ['i64->ptr', b], n],
                [tailcall, "rt_pal_f64_dot_sse", ['i64->ptr', a], ['i64->ptr', b], n]
            ],
            [
                routine,
                "rt_ffi_f64_dot_norm_ptr",
                [val, val],
                [ret, [nil], [nil]],
                [tailcall, "rt_pal_f64_box2", [f, 0.0], [f, 0.0]],
                [
                    'let-mv',
                    [[d, f64], [n2, f64]],
                    [call, "rt_pal_f64_dot_norm_avx", ['i64->ptr', a], ['i64->ptr', b], n],
                    [tailcall, "rt_pal_f64_box2", d, n2]
                ],
                [
                    'let-mv',
                    [[d, f64], [n2, f64]],
                    [call, "rt_pal_f64_dot_norm_sse", ['i64->ptr', a], ['i64->ptr', b], n],
                    [tailcall, "rt_pal_f64_box2", d, n2]
                ]
            ]
        ],
        nil
    ),
    [al_car(Dots) | [[
    routine,
    "rt_ffi_f64_dot_ptr",
    [[ap, val], [bp, val], [nv, val]],
    '->',
    [val],
    [attrs, noguard],
    [tailcall, "rt_f64_box", [call, "rt_ffi_f64_dot_ptr_u", ap, bp, nv]]
] | al_cons(al_car(al_cdr(Dots)), [
    [
        routine,
        "rt_ffi_alloc_buf",
        [[nv, val]],
        '->',
        [val],
        [attrs, noguard],
        '__sb__',
        [
            'let',
            [[n, i64, [call, "rt_ffi_val_to_i64", nv]]],
            ['if', ['or', ['<=', n, 0], ['u>', n, 1073741824]], '__oob__'],
            [
                'if',
                ['<=', n, 1024],
                [
                    'let',
                    [[m, i64, [call, "rt_ffi_slab_alloc", n]]],
                    ['if', ['==', m, 0], [progn, ['call-void', "rt_gc_oom"], [ret, [nil]]]],
                    [tailcall, "rt_ffi_u64_to_val", m]
                ]
            ],
            [
                'let*',
                [[sz, i64, ['and', ['+', n, 4095], -4096]], [m, i64, [call, "rt_pal_mmap_anon", sz]]],
                ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [progn, ['call-void', "rt_gc_oom"], [ret, [nil]]]],
                [tailcall, "rt_ffi_u64_to_val", m]
            ]
        ]
    ],
    [
        routine,
        "rt_ffi_free_buf",
        [[pv, val], [nv, val]],
        '->',
        [val],
        [attrs, noguard],
        '__sb__',
        [
            'let*',
            [[p, i64, [call, "rt_ffi_val_to_u64", pv]], [n, i64, [call, "rt_ffi_val_to_i64", nv]]],
            ['if', ['==', p, 0], '__nul__'],
            ['if', ['or', ['<=', n, 0], ['u>', n, 1073741824]], '__oob__'],
            [
                'if',
                ['and', ['<=', n, 1024], ['!=', ['and', p, 4095], 0]],
                [
                    progn,
                    [call, "rt_ffi_ptr_add_raw", p, n],
                    ['if', ['==', [call, "rt_ffi_slab_free", p, n], 0], '__oob__'],
                    [ret, [nil]]
                ]
            ],
            ['if', ['!=', ['and', p, 4095], 0], '__oob__'],
            [
                'let',
                [[sz, i64, ['and', ['+', n, 4095], -4096]]],
                [call, "rt_ffi_ptr_add_raw", p, sz],
                [call, "rt_pal_munmap", p, sz],
                [ret, [nil]]
            ]
        ]
    ]
])]].

%% Read and write file descriptors directly into foreign memory.
% local
xa_air_rt_pal_ffi_fd_buffers() ->
    xa_air_rt_sub_rows(
        [
            routine,
            '__nm__',
            [[fdv, val], [pv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            '__sb__',
            [
                'let*',
                [
                    [fd, i64, [call, "rt_ffi_val_to_i64", fdv]],
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [n, i64, [call, "rt_ffi_val_to_i64", nv]]
                ],
                ['if', ['==', p, 0], '__nul__'],
                ['if', ['or', ['<', n, 0], ['u>', n, 268435456]], '__oob__'],
                ['if', ['or', ['<', fd, 0], ['>', fd, 2147483647]], [tailcall, "rt_ffi_i64_to_val", -9]],
                ['if', ['==', n, 0], [tailcall, "rt_ffi_i64_to_val", 0]],
                [call, "rt_ffi_ptr_add_raw", p, n],
                '__body__'
            ]
        ],
        ['__nm__', '__body__'],
        [
            [
                routine,
                "rt_b_sys_fd_read_ptr",
                [
                    'let',
                    [[r, i64, -4]],
                    [while, ['==', r, -4], ['set!', r, [call, "rt_pal_read", fd, p, n]]],
                    [tailcall, "rt_ffi_i64_to_val", r]
                ]
            ],
            [
                routine,
                "rt_b_sys_fd_read_exact_ptr",
                [
                    'let',
                    [[got, i64, 0]],
                    [
                        while,
                        ['<', got, n],
                        [
                            'let',
                            [[r, i64, [call, "rt_pal_read", fd, ['+', p, got], ['-', n, got]]]],
                            ['if', ['==', r, -4], [continue]],
                            ['if', ['<', r, 0], [tailcall, "rt_ffi_i64_to_val", r]],
                            [
                                'if',
                                ['==', r, 0],
                                ['if', ['==', got, 0], [tailcall, "rt_ffi_i64_to_val", 0], [tailcall, "rt_ffi_i64_to_val", -1]]
                            ],
                            ['set!', got, ['+', got, r]]
                        ]
                    ],
                    [tailcall, "rt_ffi_i64_to_val", got]
                ]
            ],
            [
                routine,
                "rt_b_sys_fd_write_ptr",
                [
                    'let',
                    [[sent, i64, 0]],
                    [
                        while,
                        ['<', sent, n],
                        [
                            'let',
                            [[w, i64, [call, "rt_pal_write", fd, ['+', p, sent], ['-', n, sent]]]],
                            ['if', ['==', w, -4], [continue]],
                            ['if', ['<', w, 0], [tailcall, "rt_ffi_i64_to_val", w]],
                            ['if', ['==', w, 0], [tailcall, "rt_ffi_i64_to_val", -5]],
                            ['set!', sent, ['+', sent, w]]
                        ]
                    ],
                    [tailcall, "rt_ffi_i64_to_val", sent]
                ]
            ]
        ],
        nil
    ).

%% GC-rooted single-instance FFI state cell (rt_ffi_state_root in rt_static_roots_start..end).
% local
xa_air_rt_pal_ffi_state() ->
    [
        [
            routine,
            "rt_ffi_state_get",
            nil,
            val,
            '__sb__',
            [
                '$x11',
                ['!=', ['tc-load', 'non-main'], 0],
                ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_state_thread"]],
                [ret, [nil]]
            ],
            [ret, [load, val, ['i64->ptr', ['sym-addr', "rt_ffi_state_root"]], 0]]
        ],
        [
            routine,
            "rt_ffi_state_set",
            [[v, val]],
            val,
            '__sb__',
            [
                '$x11',
                ['!=', ['tc-load', 'non-main'], 0],
                ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_state_thread"]],
                [ret, [nil]]
            ],
            [
                'let',
                [[depth, i64, ['tc-load', 'arena-depth']]],
                [
                    'if',
                    ['>', depth, 0],
                    [
                        '$x9',
                        [arr, ['+', ['tc-load', base], 63424], i, 0],
                        [
                            while,
                            ['<', i, depth],
                            [
                                '$x9',
                                [ent, ['+', arr, [shl, i, 5]]],
                                [store, i64, ['i64->ptr', ent], 16, ['or', [load, i64, ['i64->ptr', ent], 16], 1]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ]
                ]
            ],
            [
                impl,
                [wasm32, [store, val, ['i64->ptr', ['sym-addr', "rt_ffi_state_root"]], 0, v]],
                [
                    portable,
                    [
                        '$x9',
                        [prev, ['$x6', ['sym-addr', "rt_ffi_state_root"], 0]],
                        [store, val, ['i64->ptr', ['sym-addr', "rt_ffi_state_root"]], 0, v],
                        ['call-void', "rt_lib_drop_idle_if_ten", ['tc-load', base], prev, ['val->i64', v]]
                    ]
                ]
            ],
            [ret, v]
        ]
    ].

%% Return FFI value marshaling, cleanup unwind, error buffer, and foreign-memory builtins (§3.2). Every builtin that
%% reads, writes, copies, allocates or frees foreign memory (and the raw-pointer sys-fd-*-ptr ones) starts with the
%% Tier-1 gate (sandbox == 2 tail-calls rt_ffi_sb_cap_val): a host closure handed to a sandbox reaches these entries
%% past every static check. So do the c-str marshalers (rt_ffi_val_to_cstr_buf, rt_ffi_cstr_to_val), behind the gate
%% air-lower emits ahead of every extern-c call and ffi-callback address. ffi-ptr-add, ffi-null-ptr, ffi-ptr-null?
%% and the scalar marshalers only compute, compare or convert integers and floats.
%% 4 KiB sub-page slab allocator for `rt_ffi_alloc_buf` / `rt_ffi_free_buf` (7 power-of-2 classes: 16..1024 B).
%% Header at slab+0..95 (32B-aligned): +0 magic, +8 class_idx, +16 live_cnt, +24 free_head, +32 prev, +40 next,
%% +48 bump_off (init 96), +56 in_list, +64..95 256-bit live-slot bitmap (O(1) double-free detection).
% local
xa_air_rt_pal_ffi_slab_routines() ->
    [
        [
            routine,
            "rt_ffi_slab_state",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc', noinline],
            [ret, ['val->i64', [data, "rt_d_ffi_slab_state"]]]
        ],
        [
            routine,
            "rt_ffi_slab_lock_acq",
            [[st, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[lp, ptr, ['i64->ptr', st]]],
                [
                    while,
                    ['==', 1, 1],
                    ['let-mv', [[old, i64], [ok, b1]], [cas, i64, lp, 0, 0, 1], ['if', ok, [break]]],
                    ['spin-hint']
                ]
            ],
            [ret]
        ],
        [
            routine,
            "rt_ffi_slab_alloc",
            [[n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [c, i64, 0],
                    [csz, i64, 16],
                    [st, i64, [call, "rt_ffi_slab_state"]],
                    [heads, i64, ['+', st, 8]],
                    [empties, i64, ['+', st, 64]],
                    [lp, ptr, ['i64->ptr', st]]
                ],
                [while, ['<', csz, n], ['set!', csz, [shl, csz, 1]], ['set!', c, ['+', c, 1]]],
                [
                    'let',
                    [[coff, i64, [shl, c, 3]], [sh, i64, ['+', c, 4]], [res, i64, 0], [need_z, i64, 0]],
                    ['call-void', "rt_ffi_slab_lock_acq", st],
                    [
                        'let',
                        [[slab, i64, [load, i64, ['i64->ptr', ['+', heads, coff]], 0]]],
                        [
                            'if',
                            ['==', slab, 0],
                            [
                                'let',
                                [[es, i64, [load, i64, ['i64->ptr', ['+', empties, coff]], 0]]],
                                [
                                    'if',
                                    ['!=', es, 0],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', ['+', empties, coff]], 0, 0],
                                        [store, i64, ['i64->ptr', ['+', es, 32]], 0, 0],
                                        [store, i64, ['i64->ptr', ['+', es, 40]], 0, 0],
                                        [store, i64, ['i64->ptr', ['+', es, 56]], 0, 1],
                                        [store, i64, ['i64->ptr', ['+', heads, coff]], 0, es],
                                        ['set!', slab, es]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['!=', slab, 0],
                            [
                                'let*',
                                [[sp, ptr, ['i64->ptr', slab]], [fh, i64, [load, i64, sp, 24]], [bo, i64, [load, i64, sp, 48]]],
                                [
                                    'if',
                                    ['!=', fh, 0],
                                    [
                                        progn,
                                        ['set!', res, fh],
                                        ['set!', need_z, 1],
                                        ['set!', fh, [load, i64, ['i64->ptr', fh], 0]],
                                        [store, i64, sp, 24, fh]
                                    ],
                                    [progn, ['set!', res, ['+', slab, bo]], ['set!', bo, ['+', bo, csz]], [store, i64, sp, 48, bo]]
                                ],
                                [
                                    'let*',
                                    [
                                        [idx, i64, [shr, ['-', ['-', res, slab], 96], sh]],
                                        [bptr, ptr, ['i64->ptr', ['+', slab, 64, [shl, [shr, idx, 6], 3]]]],
                                        [bit, i64, [shl, 1, ['and', idx, 63]]]
                                    ],
                                    [store, i64, bptr, 0, ['or', [load, i64, bptr, 0], bit]]
                                ],
                                [store, i64, sp, 16, ['+', [load, i64, sp, 16], 1]],
                                [
                                    'if',
                                    ['and', ['==', fh, 0], ['>', ['+', bo, csz], 4096]],
                                    [
                                        'let',
                                        [[nx, i64, [load, i64, sp, 40]]],
                                        [store, i64, ['i64->ptr', ['+', heads, coff]], 0, nx],
                                        ['if', ['!=', nx, 0], [store, i64, ['i64->ptr', ['+', nx, 32]], 0, 0]],
                                        [store, i64, sp, 32, 0],
                                        [store, i64, sp, 40, 0],
                                        [store, i64, sp, 56, 0]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['store-rel', i64, lp, 0, 0],
                    [
                        'if',
                        ['!=', res, 0],
                        [
                            progn,
                            [
                                'if',
                                ['!=', need_z, 0],
                                [
                                    'let',
                                    [[i, i64, 0]],
                                    [while, ['<', i, csz], [store, i64, ['i64->ptr', ['+', res, i]], 0, 0], ['set!', i, ['+', i, 8]]]
                                ]
                            ],
                            [ret, res]
                        ]
                    ],
                    [
                        'let',
                        [[ns, i64, [call, "rt_pal_mmap_anon", 4096]]],
                        ['if', ['or', ['<=', ns, 0], ['u>', ns, -4096]], [ret, 0]],
                        [
                            'let',
                            [[nsp, ptr, ['i64->ptr', ns]], [bo1, i64, ['+', 96, csz]]],
                            [store, i64, nsp, 0, 5063812098665367113],
                            [store, i64, nsp, 8, c],
                            [store, i64, nsp, 16, 1],
                            [store, i64, nsp, 24, 0],
                            [store, i64, nsp, 32, 0],
                            [store, i64, nsp, 40, 0],
                            [store, i64, nsp, 48, bo1],
                            [store, i64, nsp, 64, 1],
                            [
                                'if',
                                ['<=', ['+', bo1, csz], 4096],
                                [
                                    progn,
                                    ['call-void', "rt_ffi_slab_lock_acq", st],
                                    [
                                        'let',
                                        [[oh, i64, [load, i64, ['i64->ptr', ['+', heads, coff]], 0]]],
                                        [store, i64, nsp, 40, oh],
                                        [store, i64, nsp, 56, 1],
                                        ['if', ['!=', oh, 0], [store, i64, ['i64->ptr', ['+', oh, 32]], 0, ns]],
                                        [store, i64, ['i64->ptr', ['+', heads, coff]], 0, ns]
                                    ],
                                    ['store-rel', i64, lp, 0, 0]
                                ],
                                [store, i64, nsp, 56, 0]
                            ],
                            [ret, ['+', ns, 96]]
                        ]
                    ]
                ]
            ]
        ],
        [routine, "rt_ffi_slab_free_none", [[p, i64], [n, i64]], '->', [i64], [attrs, noguard], [ret, 0]],
        [
            routine,
            "rt_ffi_slab_free",
            [[p, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[c, i64, 0], [csz, i64, 16], [slab, i64, ['and', p, -4096]], [off, i64, ['-', p, slab]]],
                [while, ['<', csz, n], ['set!', csz, [shl, csz, 1]], ['set!', c, ['+', c, 1]]],
                [
                    'if',
                    [
                        'or',
                        ['<', off, 96],
                        ['!=', ['and', ['-', off, 96], ['-', csz, 1]], 0],
                        ['>', ['+', off, csz], 4096]
                    ],
                    [ret, 0]
                ],
                [
                    'let*',
                    [
                        [coff, i64, [shl, c, 3]],
                        [sh, i64, ['+', c, 4]],
                        [idx, i64, [shr, ['-', off, 96], sh]],
                        [bptr, ptr, ['i64->ptr', ['+', slab, 64, [shl, [shr, idx, 6], 3]]]],
                        [bit, i64, [shl, 1, ['and', idx, 63]]],
                        [st, i64, [call, "rt_ffi_slab_state"]],
                        [heads, i64, ['+', st, 8]],
                        [empties, i64, ['+', st, 64]],
                        [lp, ptr, ['i64->ptr', st]],
                        [sp, ptr, ['i64->ptr', slab]],
                        [to_unmap, i64, 0],
                        [ok, i64, 0]
                    ],
                    ['call-void', "rt_ffi_slab_lock_acq", st],
                    [
                        'let',
                        [[live, i64, [load, i64, sp, 16]], [bw, i64, [load, i64, bptr, 0]]],
                        [
                            'if',
                            [
                                'and',
                                ['==', [load, i64, sp, 0], 5063812098665367113],
                                ['==', [load, i64, sp, 8], c],
                                ['>', live, 0],
                                ['!=', ['and', bw, bit], 0]
                            ],
                            [
                                progn,
                                ['set!', ok, 1],
                                [store, i64, bptr, 0, ['xor', bw, bit]],
                                [store, i64, ['i64->ptr', p], 0, [load, i64, sp, 24]],
                                [store, i64, sp, 24, p],
                                ['set!', live, ['-', live, 1]],
                                [store, i64, sp, 16, live],
                                [
                                    'if',
                                    ['==', live, 0],
                                    [
                                        progn,
                                        [
                                            'if',
                                            ['!=', [load, i64, sp, 56], 0],
                                            [
                                                'let',
                                                [[pv, i64, [load, i64, sp, 32]], [nx, i64, [load, i64, sp, 40]]],
                                                [
                                                    'if',
                                                    ['!=', pv, 0],
                                                    [store, i64, ['i64->ptr', ['+', pv, 40]], 0, nx],
                                                    [store, i64, ['i64->ptr', ['+', heads, coff]], 0, nx]
                                                ],
                                                ['if', ['!=', nx, 0], [store, i64, ['i64->ptr', ['+', nx, 32]], 0, pv]],
                                                [store, i64, sp, 32, 0],
                                                [store, i64, sp, 40, 0],
                                                [store, i64, sp, 56, 0]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['==', [load, i64, ['i64->ptr', ['+', empties, coff]], 0], 0],
                                            [store, i64, ['i64->ptr', ['+', empties, coff]], 0, slab],
                                            [progn, [store, i64, sp, 0, 0], ['set!', to_unmap, slab]]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', [load, i64, sp, 56], 0],
                                        [
                                            'let',
                                            [[oh, i64, [load, i64, ['i64->ptr', ['+', heads, coff]], 0]]],
                                            [store, i64, sp, 32, 0],
                                            [store, i64, sp, 40, oh],
                                            [store, i64, sp, 56, 1],
                                            ['if', ['!=', oh, 0], [store, i64, ['i64->ptr', ['+', oh, 32]], 0, slab]],
                                            [store, i64, ['i64->ptr', ['+', heads, coff]], 0, slab]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['store-rel', i64, lp, 0, 0],
                    ['if', ['!=', to_unmap, 0], ['call-void', "rt_pal_munmap_raw", to_unmap, 4096]],
                    [ret, ok]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_slab_shutdown",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'let*',
                [
                    [c, i64, 0],
                    [st, i64, [call, "rt_ffi_slab_state"]],
                    [empties, i64, ['+', st, 64]],
                    [lp, ptr, ['i64->ptr', st]]
                ],
                [
                    while,
                    ['<', c, 7],
                    [
                        'let',
                        [[coff, i64, [shl, c, 3]], [es, i64, 0]],
                        ['call-void', "rt_ffi_slab_lock_acq", st],
                        ['set!', es, [load, i64, ['i64->ptr', ['+', empties, coff]], 0]],
                        [
                            'if',
                            ['!=', es, 0],
                            [
                                progn,
                                [store, i64, ['i64->ptr', ['+', empties, coff]], 0, 0],
                                [store, i64, ['i64->ptr', es], 0, 0]
                            ]
                        ],
                        ['store-rel', i64, lp, 0, 0],
                        ['if', ['!=', es, 0], ['call-void', "rt_pal_munmap_raw", es, 4096]]
                    ],
                    ['set!', c, ['+', c, 1]]
                ]
            ],
            [ret]
        ]
    ].

%% Raw unexpanded FFI routine bundle (containing both __SB__/__NUL__/__OOB__/__OVF__ and $x* shorthands).
% local
xa_air_rt_pal_ffi_raw_unexp() ->
    _Th1 = xa_air_rt_pal_ffi_fd_buffers(),
    _Th2 = xa_append_fast(xa_air_rt_pal_ffi_slab_routines(), _Th1),
    _Th3 = xa_append_fast(xa_air_rt_pal_ffi_state(), _Th2),
    _Th4 = xa_append_fast(xa_air_rt_pal_ffi_dot_and_allocation(), _Th3),
    _Th5 = xa_append_fast(xa_air_rt_pal_ffi_dot_norm_sse(), _Th4),
    _Th6 = xa_append_fast(xa_air_rt_pal_ffi_dot_norm_avx(), _Th5),
    _Th7 = xa_append_fast(xa_air_rt_pal_ffi_dot_sse(), _Th6),
    _Th8 = xa_append_fast(xa_air_rt_pal_ffi_dot_avx(), _Th7),
    _Th9 = xa_append_fast(xa_air_rt_pal_ffi_f64_vectors(), _Th8),
    _Th10 = xa_append_fast(xa_air_rt_pal_ffi_byte_memory(), _Th9),
    _Th11 = xa_append_fast(xa_air_rt_pal_ffi_secret_memory(), _Th10),
    _Th12 = xa_append_fast(xa_air_rt_pal_ffi_wide_scalars(), _Th11),
    _Th13 = xa_append_fast(xa_air_rt_pal_ffi_bytes_slow(), _Th12),
    _Th14 = xa_append_fast(xa_air_rt_pal_ffi_bytes_and_strings(), _Th13),
    _Th15 = xa_append_fast(xa_air_rt_pal_ffi_errors_and_pointers(), _Th14),
    _Th16 = xa_append_fast(xa_air_rt_pal_ffi_cstr_cleanup(), _Th15),
    _Th17 = xa_append_fast(xa_air_rt_pal_ffi_cbytes(), _Th16),
    _Th18 = xa_append_fast(xa_air_rt_pal_ffi_strings_and_cleanup(), _Th17),
    xa_append_fast(xa_air_rt_pal_ffi_scalars(), _Th18).

%% Public export assembling all FFI routines (eagerly expanded).
xa_air_rt_pal_ffi_routines() ->
    xa_air_rt_w1n_expand_list(
        xa_air_rt_pal_ffi_expand(xa_air_rt_pal_ffi_raw_unexp()),
        nil,
        xa_air_rt_w1n_stmpl(),
        nil
    ).

%% Lazy FFI routines deferring both pal-ffi-expand and $x* expansion until actually reachable.
xa_air_rt_pal_ffi_routines_lazy() ->
    xa_air_rt_w1n_lazy_list(xa_air_rt_pal_ffi_raw_unexp(), ffi, nil, nil).

%% Scan the remaining JSON string with bounded word loads, then copy only after validation.
% local
xa_air_rt_pal_ffi_json_long() ->
    [
        [
            routine,
            "rt_ffi_scan_copy_json_str_long",
            [['$x7', d, room, s, start, 'end', j]],
            val,
            [
                'let',
                [[sp, ptr, ['i64->ptr', s]]],
                [
                    impl,
                    [
                        'x86-64',
                        [
                            'if',
                            ['<=', ['+', j, 16], 'end'],
                            [
                                'let',
                                [
                                    [v32, [vec, i8, 16], [vbcast, [vec, i8, 16], 32]],
                                    [q, [vec, i8, 16], [vbcast, [vec, i8, 16], 34]],
                                    [b, [vec, i8, 16], [vbcast, [vec, i8, 16], 92]]
                                ],
                                [
                                    while,
                                    ['<=', ['+', j, 16], 'end'],
                                    [
                                        'let*',
                                        [
                                            [w, [vec, i8, 16], [vload, [vec, i8, 16], sp, j]],
                                            [hit, i64, [vmask, [vor, [vgt, v32, w], [vor, [veq, w, q], [veq, w, b]]]]]
                                        ],
                                        ['$x12', hit, [progn, ['$x23', j, [ctz, hit]], [break]]],
                                        ['set!', j, ['+', j, 16]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        portable,
                        [
                            while,
                            ['<=', ['+', j, 8], 'end'],
                            [
                                '$x8',
                                [
                                    w,
                                    [load, i64, sp, j],
                                    q,
                                    ['xor', w, 2459565876494606882],
                                    b,
                                    ['xor', w, 6655295901103053916],
                                    low,
                                    ['or', w, ['-', w, 2314885530818453536]],
                                    m,
                                    [
                                        'or',
                                        low,
                                        [
                                            'or',
                                            ['and', ['-', q, 72340172838076673], ['xor', q, -1]],
                                            ['and', ['-', b, 72340172838076673], ['xor', b, -1]]
                                        ]
                                    ],
                                    hit,
                                    ['and', m, -9187201950435737472]
                                ],
                                ['$x12', hit, [progn, ['$x23', j, [shr, [ctz, hit], 3]], [break]]],
                                ['set!', j, ['+', j, 8]]
                            ]
                        ]
                    ]
                ],
                [
                    while,
                    ['<', j, 'end'],
                    [
                        '$x9',
                        [b, [zext, i64, [load, i8, sp, j]]],
                        ['if', ['or', ['<', b, 32], ['>=', b, 128], ['==', b, 34], ['==', b, 92]], [break]]
                    ],
                    ['set!', j, ['+', j, 1]]
                ],
                ['$x14', ['==', j, 'end'], ['fix-word', -16]],
                ['if', ['!=', [zext, i64, [load, i8, sp, j]], 34], [ret, ['fix-word', -8]]],
                [
                    '$x9',
                    [n, ['-', j, start]],
                    ['$x14', ['>', n, room], ['fix-word', -32]],
                    [tailcall, "rt_ffi_json_copy_span", d, ['+', s, start], n, ['+', j, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_json_copy_span",
            [['$x7', d, s, n, next]],
            val,
            ['if', ['or', ['==', n, 0], ['==', d, s]], [ret, ['fix-word', [shl, next, 3]]]],
            [
                'let',
                [[dp, ptr, ['i64->ptr', d]], [sp, ptr, ['i64->ptr', s]]],
                [
                    'if',
                    ['or', ['u<=', ['+', s, n], d], ['u<=', ['+', d, n], s]],
                    [memcpy, dp, sp, n],
                    [
                        'if',
                        ['u>', d, s],
                        [
                            progn,
                            [while, ['>=', n, 8], ['$x24', n, 8], [store, i64, dp, n, [load, i64, sp, n]]],
                            [while, ['>', n, 0], ['set!', n, ['-', n, 1]], [store, i8, dp, n, [load, i8, sp, n]]]
                        ],
                        [
                            'let',
                            [[i, i64, 0]],
                            [while, ['<=', ['+', i, 8], n], [store, i64, dp, i, [load, i64, sp, i]], ['set!', i, ['+', i, 8]]],
                            [while, ['<', i, n], [store, i8, dp, i, [load, i8, sp, i]], ['set!', i, ['+', i, 1]]]
                        ]
                    ]
                ]
            ],
            [ret, ['fix-word', [shl, next, 3]]]
        ]
    ].

%% Emit the gated JSON scan-copy entry and its cold checked BigInt path.
% local
xa_air_rt_pal_ffi_json_entry() ->
    [
        [
            routine,
            "rt_ffi_scan_copy_json_str",
            [[dpv, val], [dov, val], [dcv, val], [spv, val], [sov, val], [sev, val]],
            val,
            '__sb__',
            [
                '$x9',
                [
                    wd,
                    ['val->i64', dpv],
                    wo,
                    ['val->i64', dov],
                    wc,
                    ['val->i64', dcv],
                    ws,
                    ['val->i64', spv],
                    wl,
                    ['val->i64', sov],
                    we,
                    ['val->i64', sev]
                ],
                [
                    '$x16',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', ['or', wd, wo], wc], ['or', ['or', ws, wl], we]], 7], 0],
                        ['<', ['or', ['or', ['-', wd, 8], wd], ['or', ['-', ws, 8], ws]], 0],
                        ['u>', wo, wc],
                        ['u>=', ['or', wc, we], 2147483648],
                        ['u>', wl, we]
                    ],
                    "rt_ffi_scan_copy_json_str_slow",
                    dpv,
                    dov,
                    dcv,
                    spv,
                    sov,
                    sev
                ],
                ['$x14', ['==', wl, we], ['fix-word', -16]],
                [
                    'let*',
                    [[s_cur, i64, [shr, ['+', ws, wl], 3]], [sp, ptr, ['i64->ptr', s_cur]]],
                    ['$x14', ['!=', ['$x5', sp, 0], 34], ['fix-word', -16]],
                    [
                        '$x9',
                        [d, [shr, ['+', wd, wo], 3], room, [shr, ['-', wc, wo], 3]],
                        [
                            impl,
                            [
                                'x86-64',
                                [
                                    'if',
                                    ['>=', ['-', we, wl], 136],
                                    [
                                        'let*',
                                        [
                                            [w, [vec, i8, 16], [vload, [vec, i8, 16], sp, 1]],
                                            [v32, [vec, i8, 16], [vbcast, [vec, i8, 16], 32]],
                                            [q, [vec, i8, 16], [vbcast, [vec, i8, 16], 34]],
                                            [b, [vec, i8, 16], [vbcast, [vec, i8, 16], 92]],
                                            [hit, i64, [vmask, [vor, [vgt, v32, w], [vor, [veq, w, q], [veq, w, b]]]]]
                                        ],
                                        [
                                            '$x13',
                                            hit,
                                            [
                                                '$x9',
                                                [s, [shr, ws, 3], start, ['+', [shr, wl, 3], 1]],
                                                [tailcall, "rt_ffi_scan_copy_json_str_long", d, room, s, start, [shr, we, 3], ['+', start, 16]]
                                            ]
                                        ],
                                        [
                                            '$x9',
                                            [n, [ctz, hit]],
                                            ['$x14', ['!=', ['$x5', sp, ['+', n, 1]], 34], ['fix-word', -8]],
                                            ['$x14', ['u>', n, room], ['fix-word', -32]],
                                            [
                                                'if',
                                                ['>', n, 0],
                                                [
                                                    'let',
                                                    [[dp, ptr, ['i64->ptr', d]], [p, ptr, ['ptr+', sp, 1]]],
                                                    [
                                                        'if',
                                                        ['==', n, 1],
                                                        [store, i8, dp, 0, [load, i8, p, 0]],
                                                        [
                                                            'if',
                                                            ['<', n, 4],
                                                            [
                                                                'let',
                                                                [[a, i16, [load, i16, p, 0]], [z, i16, [load, i16, p, ['-', n, 2]]]],
                                                                [store, i16, dp, 0, a],
                                                                [store, i16, dp, ['-', n, 2], z]
                                                            ],
                                                            [
                                                                'if',
                                                                ['<', n, 8],
                                                                [
                                                                    'let',
                                                                    [[a, i32, [load, i32, p, 0]], [z, i32, [load, i32, p, ['-', n, 4]]]],
                                                                    [store, i32, dp, 0, a],
                                                                    [store, i32, dp, ['-', n, 4], z]
                                                                ],
                                                                ['$x9', [a, [load, i64, p, 0], z, [load, i64, p, ['-', n, 8]]], ['$x3', dp, 0, a, ['-', n, 8], z]]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [ret, ['fix-word', ['+', wl, [shl, ['+', n, 2], 3]]]]
                                        ]
                                    ]
                                ],
                                [
                                    '$x9',
                                    [s, [shr, ws, 3], start, ['+', [shr, wl, 3], 1]],
                                    [tailcall, "rt_ffi_scan_copy_json_str_long", d, room, s, start, [shr, we, 3], start]
                                ]
                            ],
                            [
                                portable,
                                [
                                    '$x9',
                                    [s, [shr, ws, 3], start, ['+', [shr, wl, 3], 1]],
                                    [tailcall, "rt_ffi_scan_copy_json_str_long", d, room, s, start, [shr, we, 3], start]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_scan_copy_json_str_slow",
            [[dpv, val], [dov, val], [dcv, val], [spv, val], [sov, val], [sev, val]],
            val,
            [
                '$x8',
                [
                    d,
                    [call, "rt_ffi_val_to_u64", dpv],
                    off,
                    [call, "rt_ffi_val_to_i64", dov],
                    cap,
                    [call, "rt_ffi_val_to_i64", dcv],
                    s,
                    [call, "rt_ffi_val_to_u64", spv],
                    lo,
                    [call, "rt_ffi_val_to_i64", sov],
                    'end',
                    [call, "rt_ffi_val_to_i64", sev]
                ],
                ['if', ['or', ['==', d, 0], ['==', s, 0]], '__nul__'],
                [
                    'if',
                    ['or', ['u>', off, cap], ['u>', cap, 268435456], ['u>', lo, 'end'], ['u>', 'end', 268435456]],
                    '__oob__'
                ],
                [call, "rt_ffi_ptr_add_raw", d, cap],
                [call, "rt_ffi_ptr_add_raw", s, 'end'],
                ['$x14', ['or', ['==', lo, 'end'], ['!=', ['$x5', ['i64->ptr', s], lo], 34]], ['fix-word', -16]],
                [
                    tailcall,
                    "rt_ffi_scan_copy_json_str_long",
                    ['+', d, off],
                    ['-', cap, off],
                    s,
                    ['+', lo, 1],
                    'end',
                    ['+', lo, 1]
                ]
            ]
        ]
    ].

%% Share the unchecked decimal loop after both fast and cold paths have validated the spans.
% local
xa_air_rt_pal_ffi_parse_i64_body() ->
    [
        ['if', ['==', pos, 'end'], [ret, ['fix-word', -16]]],
        [
            'let*',
            [
                [sp, ptr, ['i64->ptr', s]],
                [b, i64, [zext, i64, [load, i8, sp, pos]]],
                [neg, i64, 0],
                [acc, i64, 0]
            ],
            [
                'if',
                ['==', b, 45],
                [
                    progn,
                    ['set!', neg, 1],
                    ['set!', pos, ['+', pos, 1]],
                    ['if', ['==', pos, 'end'], [ret, ['fix-word', -16]]],
                    ['set!', b, [zext, i64, [load, i8, sp, pos]]]
                ]
            ],
            ['set!', b, ['-', b, 48]],
            ['if', ['u>', b, 9], [ret, ['fix-word', -16]]],
            [
                while,
                ['u<=', b, 9],
                ['set!', acc, ['+', ['*', acc, 10], b]],
                ['set!', pos, ['+', pos, 1]],
                ['if', ['==', pos, 'end'], [break]],
                ['set!', b, ['-', [zext, i64, [load, i8, sp, pos]], 48]]
            ],
            ['if', ['!=', neg, 0], ['set!', acc, ['-', 0, acc]]],
            [store, i64, ['i64->ptr', out], 0, acc],
            [ret, ['fix-word', [shl, pos, 3]]]
        ]
    ].

%% Emit the gated decimal parser with no calls on the fixnum path and checked pointer math otherwise.
% local
xa_air_rt_pal_ffi_parse_i64_routines() ->
    [
        xa_append_fast(
            [
                routine,
                "rt_ffi_parse_i64_to",
                [[sv, val], [pv, val], [ev, val], [ov, val], [ofv, val]],
                '->',
                [val],
                [attrs, noguard],
                '__sb__'
            ],
            [
                xa_append_fast(
                    [
                        'let*',
                        [
                            [ws, i64, ['val->i64', sv]],
                            [wp, i64, ['val->i64', pv]],
                            [we, i64, ['val->i64', ev]],
                            [wo, i64, ['val->i64', ov]],
                            [wf, i64, ['val->i64', ofv]]
                        ],
                        [
                            'if',
                            [
                                'or',
                                ['!=', ['and', ['or', ['or', ws, wp], ['or', we, ['or', wo, wf]]], 7], 0],
                                ['<', ['or', ['or', ['-', ws, 8], ws], ['or', ['-', wo, 8], wo]], 0],
                                ['u>', wp, we],
                                ['u>', we, 2147483648],
                                ['<=', wf, ['-', 0, wo]]
                            ],
                            [tailcall, "rt_ffi_parse_i64_to_slow", sv, pv, ev, ov, ofv]
                        ]
                    ],
                    [
                        xa_append_fast(
                            [
                                'let*',
                                [
                                    [s, i64, [shr, ws, 3]],
                                    [pos, i64, [shr, wp, 3]],
                                    ['end', i64, [shr, we, 3]],
                                    [out, i64, ['+', [shr, wo, 3], [sar, wf, 3]]]
                                ]
                            ],
                            xa_air_rt_pal_ffi_parse_i64_body()
                        )
                    ]
                )
            ]
        ),
        xa_append_fast(
            [
                routine,
                "rt_ffi_parse_i64_to_slow",
                [[sv, val], [pv, val], [ev, val], [ov, val], [ofv, val]],
                '->',
                [val],
                [attrs, noguard]
            ],
            [
                xa_append_fast(
                    [
                        'let*',
                        [
                            [s, i64, [call, "rt_ffi_val_to_u64", sv]],
                            [pos, i64, [call, "rt_ffi_val_to_i64", pv]],
                            ['end', i64, [call, "rt_ffi_val_to_i64", ev]],
                            [base, i64, [call, "rt_ffi_val_to_u64", ov]],
                            [off, i64, [call, "rt_ffi_val_to_i64", ofv]]
                        ],
                        ['if', ['or', ['==', s, 0], ['==', base, 0]], '__nul__'],
                        ['if', ['or', ['u>', pos, 'end'], ['u>', 'end', 268435456]], '__oob__'],
                        [call, "rt_ffi_ptr_add_raw", s, 'end']
                    ],
                    [
                        xa_append_fast(
                            ['let', [[out, i64, [call, "rt_ffi_ptr_add_raw", base, off]]], [call, "rt_ffi_ptr_add_raw", out, 8]],
                            xa_air_rt_pal_ffi_parse_i64_body()
                        )
                    ]
                )
            ]
        )
    ].

%% Shared JSON float parser kernel reached via `tailcall` from both the fast and cold entrypoints.
%% Validates `[-]DIGITS[.DIGITS][(e|E)[+|-]DIGITS]`, accumulates up to 18 significant digits into
%% an unboxed i64 mantissa, scales by 10^|e10| computed inline via IEEE-754 square-and-multiply with
%% saturating short-circuit to +/-Inf or +/-0.0, and stores raw 8 bytes at `out`. Returns `(fix-word -16)`
%% (user-visible `-2`) on any syntax error without writing to `out`, else `(fix-word (shl pos 3))`.
%% Kept in an out-of-line helper so the fast/slow entrypoints compile 100% frameless.
% local
xa_air_rt_pal_ffi_parse_f64_core_body() ->
    [['if', ['==', pos, 'end'], [ret, ['fix-word', -16]]], [
        'let*',
        [
            [sp, ptr, ['i64->ptr', s]],
            [b, i64, [zext, i64, [load, i8, sp, pos]]],
            [neg, i64, 0],
            [m, i64, 0],
            [ndig, i64, 0],
            [e10, i64, 0]
        ],
        [
            'if',
            ['==', b, 45],
            [
                progn,
                ['set!', neg, 1],
                ['set!', pos, ['+', pos, 1]],
                ['if', ['==', pos, 'end'], [ret, ['fix-word', -16]]],
                ['set!', b, [zext, i64, [load, i8, sp, pos]]]
            ]
        ],
        ['if', ['u>', ['-', b, 48], 9], [ret, ['fix-word', -16]]],
        [
            while,
            ['<', pos, 'end'],
            [
                'let',
                [[d, i64, ['-', [zext, i64, [load, i8, sp, pos]], 48]]],
                ['if', ['u>', d, 9], [break]],
                [
                    'if',
                    ['<', ndig, 18],
                    [
                        'if',
                        ['or', ['!=', m, 0], ['!=', d, 0]],
                        [progn, ['set!', m, ['+', ['*', m, 10], d]], ['set!', ndig, ['+', ndig, 1]]]
                    ],
                    ['set!', e10, ['+', e10, 1]]
                ],
                ['set!', pos, ['+', pos, 1]]
            ]
        ],
        [
            'if',
            ['<', pos, 'end'],
            [
                'if',
                ['==', [zext, i64, [load, i8, sp, pos]], 46],
                [
                    progn,
                    ['set!', pos, ['+', pos, 1]],
                    [
                        'let',
                        [[frac_start, i64, pos]],
                        [
                            while,
                            ['<', pos, 'end'],
                            [
                                'let',
                                [[d, i64, ['-', [zext, i64, [load, i8, sp, pos]], 48]]],
                                ['if', ['u>', d, 9], [break]],
                                [
                                    'if',
                                    ['<', ndig, 18],
                                    [
                                        progn,
                                        [
                                            'if',
                                            ['or', ['!=', m, 0], ['!=', d, 0]],
                                            [progn, ['set!', m, ['+', ['*', m, 10], d]], ['set!', ndig, ['+', ndig, 1]]]
                                        ],
                                        ['set!', e10, ['-', e10, 1]]
                                    ]
                                ],
                                ['set!', pos, ['+', pos, 1]]
                            ]
                        ],
                        ['if', ['==', pos, frac_start], [ret, ['fix-word', -16]]]
                    ]
                ]
            ]
        ],
        [
            'if',
            ['<', pos, 'end'],
            [
                'let',
                [[ec, i64, [zext, i64, [load, i8, sp, pos]]]],
                [
                    'if',
                    ['or', ['==', ec, 101], ['==', ec, 69]],
                    [
                        'let',
                        [[es, i64, 0], [ev, i64, 0], [esaw, i64, 0]],
                        ['set!', pos, ['+', pos, 1]],
                        ['if', ['==', pos, 'end'], [ret, ['fix-word', -16]]],
                        [
                            'let',
                            [[eb, i64, [zext, i64, [load, i8, sp, pos]]]],
                            [
                                'if',
                                ['==', eb, 45],
                                [progn, ['set!', es, 1], ['set!', pos, ['+', pos, 1]]],
                                ['if', ['==', eb, 43], ['set!', pos, ['+', pos, 1]]]
                            ]
                        ],
                        ['if', ['==', pos, 'end'], [ret, ['fix-word', -16]]],
                        [
                            while,
                            ['<', pos, 'end'],
                            [
                                'let',
                                [[d, i64, ['-', [zext, i64, [load, i8, sp, pos]], 48]]],
                                ['if', ['u>', d, 9], [break]],
                                ['set!', esaw, 1],
                                ['if', ['<=', ev, 1000000000], ['set!', ev, ['+', ['*', ev, 10], d]]],
                                ['set!', pos, ['+', pos, 1]]
                            ]
                        ],
                        ['if', ['==', esaw, 0], [ret, ['fix-word', -16]]],
                        ['if', ['!=', es, 0], ['set!', ev, ['-', 0, ev]]],
                        ['set!', e10, ['+', e10, ev]]
                    ]
                ]
            ]
        ],
        [
            'if',
            ['==', m, 0],
            [
                progn,
                [store, f64, ['i64->ptr', out], 0, ['bits->f64', ['if', ['!=', neg, 0], -9223372036854775808, 0]]],
                [ret, ['fix-word', [shl, pos, 3]]]
            ]
        ],
        [
            'let',
            [[val, f64, ['i64->f64', m]]],
            [
                'if',
                ['>', e10, 309],
                [
                    progn,
                    [
                        store,
                        f64,
                        ['i64->ptr', out],
                        0,
                        ['bits->f64', ['if', ['!=', neg, 0], -4503599627370496, 9218868437227405312]]
                    ],
                    [ret, ['fix-word', [shl, pos, 3]]]
                ]
            ],
            [
                'if',
                ['<', e10, -342],
                [
                    progn,
                    [store, f64, ['i64->ptr', out], 0, ['bits->f64', ['if', ['!=', neg, 0], -9223372036854775808, 0]]],
                    [ret, ['fix-word', [shl, pos, 3]]]
                ]
            ],
            [
                'if',
                ['!=', e10, 0],
                [
                    'let',
                    [
                        [ae, i64, ['if', ['<', e10, 0], ['-', 0, e10], e10]],
                        [pow, f64, ['bits->f64', 4607182418800017408]]
                    ],
                    [
                        'if',
                        ['<', e10, 0],
                        [
                            progn,
                            [
                                'if',
                                ['>=', ae, 256],
                                [
                                    progn,
                                    ['set!', val, [fdiv, val, ['bits->f64', 8436737289693151036]]],
                                    ['set!', ae, ['-', ae, 256]]
                                ]
                            ],
                            ['if', ['!=', ['and', ae, 1], 0], ['set!', pow, [fmul, pow, ['bits->f64', 4621819117588971520]]]],
                            ['if', ['!=', ['and', ae, 2], 0], ['set!', pow, [fmul, pow, ['bits->f64', 4636737291354636288]]]],
                            ['if', ['!=', ['and', ae, 4], 0], ['set!', pow, [fmul, pow, ['bits->f64', 4666723172467343360]]]],
                            ['if', ['!=', ['and', ae, 8], 0], ['set!', pow, [fmul, pow, ['bits->f64', 4726483295884279808]]]],
                            ['if', ['!=', ['and', ae, 16], 0], ['set!', pow, [fmul, pow, ['bits->f64', 4846369599423283200]]]],
                            ['if', ['!=', ['and', ae, 32], 0], ['set!', pow, [fmul, pow, ['bits->f64', 5085611494797045271]]]],
                            ['if', ['!=', ['and', ae, 64], 0], ['set!', pow, [fmul, pow, ['bits->f64', 5564284217833028085]]]],
                            ['if', ['!=', ['and', ae, 128], 0], ['set!', pow, [fmul, pow, ['bits->f64', 6521906365687930162]]]],
                            ['set!', val, [fdiv, val, pow]]
                        ],
                        [
                            'let',
                            [[big256, i64, ['if', ['>', ae, 256], 1, 0]]],
                            ['if', ['!=', big256, 0], ['set!', ae, ['-', ae, 256]]],
                            ['if', ['!=', ['and', ae, 1], 0], ['set!', pow, [fmul, pow, ['bits->f64', 4621819117588971520]]]],
                            ['if', ['!=', ['and', ae, 2], 0], ['set!', pow, [fmul, pow, ['bits->f64', 4636737291354636288]]]],
                            ['if', ['!=', ['and', ae, 4], 0], ['set!', pow, [fmul, pow, ['bits->f64', 4666723172467343360]]]],
                            ['if', ['!=', ['and', ae, 8], 0], ['set!', pow, [fmul, pow, ['bits->f64', 4726483295884279808]]]],
                            ['if', ['!=', ['and', ae, 16], 0], ['set!', pow, [fmul, pow, ['bits->f64', 4846369599423283200]]]],
                            ['if', ['!=', ['and', ae, 32], 0], ['set!', pow, [fmul, pow, ['bits->f64', 5085611494797045271]]]],
                            ['if', ['!=', ['and', ae, 64], 0], ['set!', pow, [fmul, pow, ['bits->f64', 5564284217833028085]]]],
                            ['if', ['!=', ['and', ae, 128], 0], ['set!', pow, [fmul, pow, ['bits->f64', 6521906365687930162]]]],
                            ['if', ['!=', ['and', ae, 256], 0], ['set!', pow, [fmul, pow, ['bits->f64', 8436737289693151036]]]],
                            ['set!', val, [fmul, val, pow]],
                            ['if', ['!=', big256, 0], ['set!', val, [fmul, val, ['bits->f64', 8436737289693151036]]]]
                        ]
                    ]
                ]
            ],
            [
                'if',
                ['!=', neg, 0],
                ['set!', val, ['bits->f64', ['xor', ['f64->bits', val], -9223372036854775808]]]
            ],
            [store, f64, ['i64->ptr', out], 0, val],
            [ret, ['fix-word', [shl, pos, 3]]]
        ]
    ]].

%% Emit the gated f64 decimal parser: a frameless common-case inline fast path (1..15 digits,
%% optional fraction, no exponent, 1-load `rt_d_pow10_16` scaling), a cold slow path, and the
%% full-range out-of-line parse kernel (`rt_ffi_parse_f64_core`).
% local
xa_air_rt_pal_ffi_parse_f64_routines() ->
    [
        [
            routine,
            "rt_ffi_parse_f64_to",
            [[sv, val], [pv, val], [ev, val], [ov, val], [ofv, val]],
            '->',
            [val],
            [attrs, noguard],
            '__sb__',
            [
                'let*',
                [
                    [ws, i64, ['val->i64', sv]],
                    [wp, i64, ['val->i64', pv]],
                    [we, i64, ['val->i64', ev]],
                    [wo, i64, ['val->i64', ov]],
                    [wf, i64, ['val->i64', ofv]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', ws, wp], ['or', we, ['or', wo, wf]]], 7], 0],
                        ['<', ['or', ['or', ['-', ws, 8], ws], ['or', ['-', wo, 8], wo]], 0],
                        ['u>', wp, we],
                        ['u>', we, 2147483648],
                        ['<=', wf, ['-', 0, wo]]
                    ],
                    [tailcall, "rt_ffi_parse_f64_to_slow", sv, pv, ev, ov, ofv]
                ],
                [
                    'let*',
                    [
                        [s, i64, [shr, ws, 3]],
                        [pos0, i64, [shr, wp, 3]],
                        ['end', i64, [shr, we, 3]],
                        [out, i64, ['+', [shr, wo, 3], [sar, wf, 3]]]
                    ],
                    ['if', ['==', pos0, 'end'], [ret, ['fix-word', -16]]],
                    [
                        'let',
                        [[cur, i64, pos0], [m, i64, 0], [nf, i64, 0]],
                        [
                            'let',
                            [[b, i64, [zext, i64, [load, i8, ['i64->ptr', s], cur]]]],
                            [
                                'if',
                                ['==', b, 45],
                                [
                                    progn,
                                    ['set!', nf, 1],
                                    ['set!', cur, ['+', cur, 1]],
                                    ['if', ['==', cur, 'end'], [ret, ['fix-word', -16]]],
                                    ['set!', b, [zext, i64, [load, i8, ['i64->ptr', s], cur]]]
                                ]
                            ],
                            ['if', ['u>', ['-', b, 48], 9], [ret, ['fix-word', -16]]]
                        ],
                        [
                            while,
                            ['<', cur, 'end'],
                            [
                                'let',
                                [[d, i64, ['-', [zext, i64, [load, i8, ['i64->ptr', s], cur]], 48]]],
                                ['if', ['u>', d, 9], [break]],
                                ['set!', m, ['+', ['*', m, 10], d]],
                                ['if', ['>=', m, 1000000000000000], [tailcall, "rt_ffi_parse_f64_core", s, pos0, 'end', out]],
                                ['set!', cur, ['+', cur, 1]]
                            ]
                        ],
                        [
                            'if',
                            ['<', cur, 'end'],
                            [
                                'if',
                                ['==', [zext, i64, [load, i8, ['i64->ptr', s], cur]], 46],
                                [
                                    progn,
                                    ['set!', cur, ['+', cur, 1]],
                                    [
                                        while,
                                        ['<', cur, 'end'],
                                        [
                                            'let',
                                            [[d, i64, ['-', [zext, i64, [load, i8, ['i64->ptr', s], cur]], 48]]],
                                            ['if', ['u>', d, 9], [break]],
                                            ['set!', m, ['+', ['*', m, 10], d]],
                                            ['set!', nf, ['+', nf, 2]],
                                            [
                                                'if',
                                                ['or', ['>=', m, 1000000000000000], ['>=', nf, 32]],
                                                [tailcall, "rt_ffi_parse_f64_core", s, pos0, 'end', out]
                                            ],
                                            ['set!', cur, ['+', cur, 1]]
                                        ]
                                    ],
                                    ['if', ['<', nf, 2], [ret, ['fix-word', -16]]]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['<', cur, 'end'],
                            [
                                'let',
                                [[ec, i64, [zext, i64, [load, i8, ['i64->ptr', s], cur]]]],
                                [
                                    'if',
                                    ['or', ['==', ec, 101], ['==', ec, 69]],
                                    [tailcall, "rt_ffi_parse_f64_core", s, pos0, 'end', out]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[val, f64, ['i64->f64', m]], [fdig, i64, [shr, nf, 1]]],
                            [
                                'if',
                                ['!=', fdig, 0],
                                [
                                    'set!',
                                    val,
                                    [
                                        fdiv,
                                        val,
                                        [load, f64, ['i64->ptr', ['+', ['val->i64', [data, "rt_d_pow10_16"]], [shl, fdig, 3]]], 0]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['!=', ['and', nf, 1], 0],
                                ['set!', val, ['bits->f64', ['xor', ['f64->bits', val], -9223372036854775808]]]
                            ],
                            [store, f64, ['i64->ptr', out], 0, val],
                            [ret, ['fix-word', [shl, cur, 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_parse_f64_to_slow",
            [[sv, val], [pv, val], [ev, val], [ov, val], [ofv, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [s, i64, [call, "rt_ffi_val_to_u64", sv]],
                    [pos, i64, [call, "rt_ffi_val_to_i64", pv]],
                    ['end', i64, [call, "rt_ffi_val_to_i64", ev]],
                    [base, i64, [call, "rt_ffi_val_to_u64", ov]],
                    [off, i64, [call, "rt_ffi_val_to_i64", ofv]]
                ],
                ['if', ['or', ['==', s, 0], ['==', base, 0]], '__nul__'],
                ['if', ['or', ['u>', pos, 'end'], ['u>', 'end', 268435456]], '__oob__'],
                [call, "rt_ffi_ptr_add_raw", s, 'end'],
                [
                    'let',
                    [[out, i64, [call, "rt_ffi_ptr_add_raw", base, off]]],
                    [call, "rt_ffi_ptr_add_raw", out, 8],
                    [tailcall, "rt_ffi_parse_f64_core", s, pos, 'end', out]
                ]
            ]
        ],
        xa_append_fast(
            [
                routine,
                "rt_ffi_parse_f64_core",
                [[s, i64], [pos, i64], ['end', i64], [out, i64]],
                '->',
                [val],
                [attrs, noguard]
            ],
            xa_air_rt_pal_ffi_parse_f64_core_body()
        )
    ].

%% Cold slow paths for the zero-copy FFI scan, span-eq, copy-at, and memcpy entrypoints.
%% Kept out-of-line so the hot entrypoints contain zero calls and compile 100% frameless.
% local
xa_air_rt_pal_ffi_scan_slow_routines() ->
    [
        [
            routine,
            "rt_ffi_scan_slow",
            [[pv, val], [sv, val], [ev, val], [mode, i64]],
            val,
            [
                '$x8',
                [
                    p,
                    [call, "rt_ffi_val_to_u64", pv],
                    lo,
                    [call, "rt_ffi_val_to_i64", sv],
                    hi,
                    [call, "rt_ffi_val_to_i64", ev]
                ],
                ['if', ['==', p, 0], '__nul__'],
                ['if', ['or', ['or', ['<', lo, 0], ['<', hi, lo]], ['u>', hi, 268435456]], '__oob__'],
                ['if', ['>', hi, 0], [call, "rt_ffi_ptr_add_raw", p, hi]],
                [
                    'if',
                    ['==', mode, 0],
                    [tailcall, "rt_w1d_json_special", p, lo, hi],
                    [tailcall, "rt_w1d_skip_ws_rest", p, lo, hi]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_span_eq_slow",
            [[pv, val], [offv, val], [litv, val]],
            val,
            [
                '$x9',
                [wl, ['val->i64', litv]],
                ['if', ['!=', ['and', wl, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    '$x8',
                    [
                        n,
                        ['$x6', ['-', wl, 2], 8],
                        p,
                        [call, "rt_ffi_val_to_u64", pv],
                        off,
                        [call, "rt_ffi_val_to_i64", offv]
                    ],
                    ['if', ['==', p, 0], '__nul__'],
                    ['if', ['or', ['<', off, 0], ['u>', n, 268435456]], '__oob__'],
                    [
                        '$x9',
                        [addr, [call, "rt_ffi_ptr_add_raw", p, off]],
                        ['if', ['>', n, 0], [call, "rt_ffi_ptr_add_raw", addr, n]],
                        [tailcall, "rt_w1d_eq_bytes_val", addr, n, ['+', ['-', ['val->i64', litv], 2], 16], n]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_copy_at_slow",
            [[dpv, val], [dov, val], [spv, val], [sov, val], [nv, val]],
            val,
            [
                '$x8',
                [
                    dp,
                    [call, "rt_ffi_val_to_u64", dpv],
                    doff,
                    [call, "rt_ffi_val_to_i64", dov],
                    sp,
                    [call, "rt_ffi_val_to_u64", spv],
                    soff,
                    [call, "rt_ffi_val_to_i64", sov],
                    n,
                    [call, "rt_ffi_val_to_i64", nv]
                ],
                ['if', ['or', ['==', dp, 0], ['==', sp, 0]], '__nul__'],
                ['if', ['or', ['<', n, 0], ['u>', n, 268435456]], '__oob__'],
                [
                    '$x9',
                    [d, [call, "rt_ffi_ptr_add_raw", dp, doff], s, [call, "rt_ffi_ptr_add_raw", sp, soff]],
                    ['if', ['or', ['==', d, 0], ['==', s, 0]], '__nul__'],
                    ['$x11', ['>', n, 0], [call, "rt_ffi_ptr_add_raw", d, n], [call, "rt_ffi_ptr_add_raw", s, n]],
                    [tailcall, "rt_ffi_memcpy_raw", d, s, n]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_memcpy_slow",
            [[dstv, val], [srcv, val], [nv, val]],
            val,
            [
                '$x8',
                [
                    d,
                    [call, "rt_ffi_val_to_u64", dstv],
                    s,
                    [call, "rt_ffi_val_to_u64", srcv],
                    n,
                    [call, "rt_ffi_val_to_i64", nv]
                ],
                ['if', ['or', ['==', d, 0], ['==', s, 0]], '__nul__'],
                ['if', ['or', ['<', n, 0], ['u>', n, 268435456]], '__oob__'],
                ['$x11', ['>', n, 0], [call, "rt_ffi_ptr_add_raw", d, n], [call, "rt_ffi_ptr_add_raw", s, n]],
                [tailcall, "rt_ffi_memcpy_raw", d, s, n]
            ]
        ]
    ].

%% Zero-copy FFI scan, span-eq & short-span memcpy routines (tier-1 sandbox=2 gated, bounds/wrap checked).
%% Frameless foreign-buffer byte-equality comparison (`ffi-memeq p1 o1 p2 o2 n`) delegating to SIMD `rt_w1d_eq_bytes_val`.
% local
xa_air_rt_pal_ffi_memeq_routines() ->
    [
        [
            routine,
            "rt_ffi_memeq_slow",
            [[p1v, val], [o1v, val], [p2v, val], [o2v, val], [nv, val]],
            val,
            [
                '$x8',
                [
                    p1,
                    [call, "rt_ffi_val_to_u64", p1v],
                    o1,
                    [call, "rt_ffi_val_to_i64", o1v],
                    p2,
                    [call, "rt_ffi_val_to_u64", p2v],
                    o2,
                    [call, "rt_ffi_val_to_i64", o2v],
                    n,
                    [call, "rt_ffi_val_to_i64", nv]
                ],
                ['if', ['or', ['==', p1, 0], ['==', p2, 0]], '__nul__'],
                ['if', ['or', ['<', n, 0], ['u>', n, 268435456]], '__oob__'],
                [
                    '$x8',
                    [a1, [call, "rt_ffi_ptr_add_raw", p1, o1], a2, [call, "rt_ffi_ptr_add_raw", p2, o2]],
                    ['if', ['or', ['==', a1, 0], ['==', a2, 0]], '__nul__'],
                    ['$x11', ['>', n, 0], [call, "rt_ffi_ptr_add_raw", a1, n], [call, "rt_ffi_ptr_add_raw", a2, n]],
                    ['if', ['==', n, 0], [ret, ['$alien:sym:true']]],
                    [tailcall, "rt_w1d_eq_bytes_val", a1, n, a2, n]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_memeq",
            [[p1v, val], [o1v, val], [p2v, val], [o2v, val], [nv, val]],
            val,
            '__sb__',
            [
                '$x9',
                [
                    wp1,
                    ['val->i64', p1v],
                    wo1,
                    ['val->i64', o1v],
                    wp2,
                    ['val->i64', p2v],
                    wo2,
                    ['val->i64', o2v],
                    wn,
                    ['val->i64', nv]
                ],
                [
                    '$x16',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', wp1, wo1], ['or', wp2, ['or', wo2, wn]]], 7], 0],
                        ['<=', wp1, 0],
                        ['<=', wp2, 0],
                        ['<=', wo1, ['-', 0, wp1]],
                        ['<=', wo2, ['-', 0, wp2]],
                        ['u>', wn, 2147483648]
                    ],
                    "rt_ffi_memeq_slow",
                    p1v,
                    o1v,
                    p2v,
                    o2v,
                    nv
                ],
                [
                    '$x9',
                    [n, [shr, wn, 3], a1, ['+', [shr, wp1, 3], [sar, wo1, 3]], a2, ['+', [shr, wp2, 3], [sar, wo2, 3]]],
                    ['if', ['==', n, 0], [ret, ['$alien:sym:true']]],
                    [
                        '$x14',
                        ['==', n, 4],
                        [
                            'if',
                            ['==', ['$x29', ['i64->ptr', a1], 0], ['$x29', ['i64->ptr', a2], 0]],
                            ['$alien:sym:true'],
                            [nil]
                        ]
                    ],
                    [
                        '$x11',
                        ['u<=', n, 8],
                        [
                            '$x14',
                            ['u>=', n, 4],
                            [
                                'if',
                                [
                                    'and',
                                    ['==', ['$x29', ['i64->ptr', a1], 0], ['$x29', ['i64->ptr', a2], 0]],
                                    ['==', ['$x29', ['i64->ptr', a1], ['-', n, 4]], ['$x29', ['i64->ptr', a2], ['-', n, 4]]]
                                ],
                                ['$alien:sym:true'],
                                [nil]
                            ]
                        ],
                        [
                            '$x14',
                            ['u>=', n, 2],
                            [
                                'if',
                                [
                                    'and',
                                    ['==', [zext, i64, [load, i16, ['i64->ptr', a1], 0]], [zext, i64, [load, i16, ['i64->ptr', a2], 0]]],
                                    [
                                        '==',
                                        [zext, i64, [load, i16, ['i64->ptr', a1], ['-', n, 2]]],
                                        [zext, i64, [load, i16, ['i64->ptr', a2], ['-', n, 2]]]
                                    ]
                                ],
                                ['$alien:sym:true'],
                                [nil]
                            ]
                        ],
                        [
                            ret,
                            [
                                'if',
                                ['==', ['$x5', ['i64->ptr', a1], 0], ['$x5', ['i64->ptr', a2], 0]],
                                ['$alien:sym:true'],
                                [nil]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['u<=', n, 32],
                        [
                            'let',
                            [[p1, ptr, ['i64->ptr', a1]], [p2, ptr, ['i64->ptr', a2]]],
                            [
                                'if',
                                ['u<=', n, 16],
                                [
                                    ret,
                                    [
                                        '$x13',
                                        [
                                            'or',
                                            ['xor', [load, i64, p1, 0], [load, i64, p2, 0]],
                                            ['xor', [load, i64, p1, ['-', n, 8]], [load, i64, p2, ['-', n, 8]]]
                                        ],
                                        ['$alien:sym:true'],
                                        [nil]
                                    ]
                                ],
                                [
                                    ret,
                                    [
                                        '$x13',
                                        [
                                            'or',
                                            [
                                                'or',
                                                ['xor', [load, i64, p1, 0], [load, i64, p2, 0]],
                                                ['xor', [load, i64, p1, 8], [load, i64, p2, 8]]
                                            ],
                                            [
                                                'or',
                                                ['xor', [load, i64, p1, ['-', n, 16]], [load, i64, p2, ['-', n, 16]]],
                                                ['xor', [load, i64, p1, ['-', n, 8]], [load, i64, p2, ['-', n, 8]]]
                                            ]
                                        ],
                                        ['$alien:sym:true'],
                                        [nil]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [tailcall, "rt_w1d_eq_bytes_val", a1, n, a2, n]
                ]
            ]
        ]
    ].

%% Portable stubs for the x86-64 BMI1/BMI2 LEB128/ZigZag hardware leaves on non-x86-64-SysV targets.
xa_air_rt_pal_ffi_bmi2_nonx64_stubs() ->
    [
        [routine, "rt_ffi_bmi2_probe", [[dummy, i64]], '->', [i64], [attrs, noguard], [ret, 2]],
        [
            routine,
            "rt_ffi_leb128_dec_bmi2",
            [[s, i64], [pos, i64], ['end', i64], [dst, i64], [mc, i64]],
            '->',
            [val],
            [attrs, noguard],
            [ret, ['fix-word', -8]]
        ],
        [
            routine,
            "rt_ffi_leb128_enc_bmi2",
            [[src, i64], [mc, i64], [out, i64], [pos, i64], [cap, i64]],
            '->',
            [val],
            [attrs, noguard],
            [ret, ['fix-word', -8]]
        ]
    ].

%% Frameless LEB128 and ZigZag varint decoders writing full 64-bit words directly to foreign memory. Every
%% `(data "rt_d_ffi_bmi2_flags")` site lowers to its own 8-byte cell, so only the `_core` routines read the BMI2 flag
%% (each probes once and keeps its own copy); the builtins tail-call them instead of testing a cell nothing writes.
% local
xa_air_rt_pal_ffi_leb128_read_routines() ->
    [
        [
            routine,
            "rt_ffi_read_leb128_core",
            [['$x7', s, pos, 'end', out, zz]],
            val,
            [
                impl,
                [
                    'x86-64',
                    [
                        'let*',
                        [
                            [fp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_ffi_bmi2_flags"]]]],
                            [bf, i64, [load, i64, fp, 0]]
                        ],
                        ['$x13', bf, [progn, ['set!', bf, [call, "rt_ffi_bmi2_probe", 0]], [store, i64, fp, 0, bf]]],
                        ['$x16', ['==', bf, 1], "rt_ffi_leb128_dec_bmi2", s, pos, 'end', out, ['$x13', zz, -1, -2]]
                    ]
                ],
                [portable, [progn]]
            ],
            ['if', ['>=', pos, 'end'], [ret, ['fix-word', -8]]],
            [
                '$x9',
                [b0, ['$x5', ['i64->ptr', s], pos]],
                [
                    'if',
                    ['<', b0, 128],
                    [
                        '$x9',
                        [v0, ['$x13', zz, b0, ['xor', [shr, b0, 1], ['-', 0, ['and', b0, 1]]]]],
                        [store, i64, ['i64->ptr', out], 0, v0],
                        [ret, ['fix-word', [shl, ['+', pos, 1], 3]]]
                    ]
                ],
                [
                    '$x9',
                    [acc, ['and', b0, 127], p, ['+', pos, 1], sh, 7],
                    [
                        'if',
                        ['>=', ['-', 'end', pos], 10],
                        [
                            '$x9',
                            [w, [shr, ['$x6', s, pos], 8]],
                            [
                                while,
                                ['<', sh, 56],
                                [
                                    '$x9',
                                    [b, ['and', w, 255]],
                                    ['set!', p, ['+', p, 1]],
                                    ['set!', acc, ['$x20', acc, ['and', b, 127], sh]],
                                    [
                                        '$x11',
                                        ['<', b, 128],
                                        ['$x12', zz, ['set!', acc, ['xor', [shr, acc, 1], ['-', 0, ['and', acc, 1]]]]],
                                        [store, i64, ['i64->ptr', out], 0, acc],
                                        [ret, ['fix-word', [shl, p, 3]]]
                                    ],
                                    ['set!', w, [shr, w, 8]],
                                    ['$x23', sh, 7]
                                ]
                            ]
                        ]
                    ],
                    [
                        while,
                        ['<', sh, 63],
                        ['if', ['>=', p, 'end'], [ret, ['fix-word', -8]]],
                        [
                            '$x9',
                            [b, ['$x5', ['i64->ptr', s], p]],
                            ['set!', p, ['+', p, 1]],
                            ['set!', acc, ['$x20', acc, ['and', b, 127], sh]],
                            [
                                '$x13',
                                ['and', b, 128],
                                [
                                    progn,
                                    ['$x12', zz, ['set!', acc, ['xor', [shr, acc, 1], ['-', 0, ['and', acc, 1]]]]],
                                    [store, i64, ['i64->ptr', out], 0, acc],
                                    [ret, ['fix-word', [shl, p, 3]]]
                                ]
                            ],
                            ['$x23', sh, 7]
                        ]
                    ],
                    ['if', ['>=', p, 'end'], [ret, ['fix-word', -8]]],
                    [
                        '$x9',
                        [b9, ['$x5', ['i64->ptr', s], p]],
                        ['if', ['u>', b9, 1], [ret, ['fix-word', -8]]],
                        ['set!', acc, ['$x20', acc, b9, 63]],
                        ['set!', p, ['+', p, 1]],
                        ['$x12', zz, ['set!', acc, ['xor', [shr, acc, 1], ['-', 0, ['and', acc, 1]]]]],
                        [store, i64, ['i64->ptr', out], 0, acc],
                        [ret, ['fix-word', [shl, p, 3]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_read_leb128_slow",
            [[sv, val], [pv, val], [ev, val], [ov, val], [ofv, val], [zz, i64]],
            val,
            [
                '$x8',
                [
                    s,
                    [call, "rt_ffi_val_to_u64", sv],
                    pos,
                    [call, "rt_ffi_val_to_i64", pv],
                    'end',
                    [call, "rt_ffi_val_to_i64", ev],
                    base,
                    [call, "rt_ffi_val_to_u64", ov],
                    off,
                    [call, "rt_ffi_val_to_i64", ofv]
                ],
                ['if', ['or', ['==', s, 0], ['==', base, 0]], '__nul__'],
                ['if', ['or', ['<', pos, 0], ['u>', pos, 'end'], ['u>', 'end', 268435456]], '__oob__'],
                [call, "rt_ffi_ptr_add_raw", s, 'end'],
                [
                    '$x9',
                    [out, [call, "rt_ffi_ptr_add_raw", base, off]],
                    ['if', ['==', out, 0], '__nul__'],
                    [call, "rt_ffi_ptr_add_raw", out, 8],
                    [tailcall, "rt_ffi_read_leb128_core", s, pos, 'end', out, zz]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_read_leb128_to",
            [[sv, val], [pv, val], [ev, val], [ov, val], [ofv, val]],
            val,
            '__sb__',
            [
                '$x9',
                [
                    ws,
                    ['val->i64', sv],
                    wp,
                    ['val->i64', pv],
                    we,
                    ['val->i64', ev],
                    wo,
                    ['val->i64', ov],
                    wf,
                    ['val->i64', ofv]
                ],
                [
                    '$x16',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', ws, wp], ['or', we, ['or', wo, wf]]], 7], 0],
                        ['<=', ws, 0],
                        ['<=', wo, 0],
                        ['<=', wf, ['-', 0, wo]],
                        ['u>', wp, we],
                        ['u>', we, 2147483648]
                    ],
                    "rt_ffi_read_leb128_slow",
                    sv,
                    pv,
                    ev,
                    ov,
                    ofv,
                    0
                ],
                [
                    tailcall,
                    "rt_ffi_read_leb128_core",
                    [shr, ws, 3],
                    [shr, wp, 3],
                    [shr, we, 3],
                    ['+', [shr, wo, 3], [sar, wf, 3]],
                    0
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_read_zigzag_to",
            [[sv, val], [pv, val], [ev, val], [ov, val], [ofv, val]],
            val,
            '__sb__',
            [
                '$x9',
                [
                    ws,
                    ['val->i64', sv],
                    wp,
                    ['val->i64', pv],
                    we,
                    ['val->i64', ev],
                    wo,
                    ['val->i64', ov],
                    wf,
                    ['val->i64', ofv]
                ],
                [
                    '$x16',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', ws, wp], ['or', we, ['or', wo, wf]]], 7], 0],
                        ['<=', ws, 0],
                        ['<=', wo, 0],
                        ['<=', wf, ['-', 0, wo]],
                        ['u>', wp, we],
                        ['u>', we, 2147483648]
                    ],
                    "rt_ffi_read_leb128_slow",
                    sv,
                    pv,
                    ev,
                    ov,
                    ofv,
                    1
                ],
                [
                    tailcall,
                    "rt_ffi_read_leb128_core",
                    [shr, ws, 3],
                    [shr, wp, 3],
                    [shr, we, 3],
                    ['+', [shr, wo, 3], [sar, wf, 3]],
                    1
                ]
            ]
        ]
    ].

%% Frameless LEB128 and ZigZag varint encoders writing directly to foreign buffers (atomic on buffer full).
% local
xa_air_rt_pal_ffi_leb128_write_routines() ->
    [
        [
            routine,
            "rt_ffi_write_leb128_core",
            [['$x7', out, pos, cap, u]],
            val,
            [
                impl,
                [
                    'x86-64',
                    [
                        'let*',
                        [
                            [fp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_ffi_bmi2_flags"]]]],
                            [bf, i64, [load, i64, fp, 0]]
                        ],
                        ['$x13', bf, [progn, ['set!', bf, [call, "rt_ffi_bmi2_probe", 0]], [store, i64, fp, 0, bf]]],
                        ['$x16', ['==', bf, 1], "rt_ffi_leb128_enc_bmi2", u, -1, out, pos, cap]
                    ]
                ],
                [portable, [progn]]
            ],
            ['if', ['>=', pos, cap], [ret, ['fix-word', -8]]],
            [
                '$x11',
                ['u<', u, 128],
                ['$x4', ['i64->ptr', out], pos, u],
                [ret, ['fix-word', [shl, ['+', pos, 1], 3]]]
            ],
            [
                'if',
                ['>=', ['-', cap, pos], 10],
                [
                    '$x9',
                    [p, pos, v, u],
                    [
                        while,
                        ['u>=', v, 128],
                        ['$x4', ['i64->ptr', out], p, ['or', ['and', v, 127], 128]],
                        ['set!', p, ['+', p, 1]],
                        ['set!', v, [shr, v, 7]]
                    ],
                    ['$x4', ['i64->ptr', out], p, v],
                    [ret, ['fix-word', [shl, ['+', p, 1], 3]]]
                ]
            ],
            [
                '$x9',
                [true, u, need, 1],
                [while, ['u>=', true, 128], ['set!', true, [shr, true, 7]], ['$x23', need, 1]],
                ['if', ['>', ['+', pos, need], cap], [ret, ['fix-word', -8]]],
                [
                    '$x9',
                    [p, pos, v, u],
                    [
                        while,
                        ['u>=', v, 128],
                        ['$x4', ['i64->ptr', out], p, ['or', ['and', v, 127], 128]],
                        ['set!', p, ['+', p, 1]],
                        ['set!', v, [shr, v, 7]]
                    ],
                    ['$x4', ['i64->ptr', out], p, v],
                    [ret, ['fix-word', [shl, ['+', p, 1], 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_write_leb128_slow",
            [[ov, val], [pv, val], [cv, val], [vv, val], [zz, i64]],
            val,
            [
                '$x8',
                [
                    out,
                    [call, "rt_ffi_val_to_u64", ov],
                    pos,
                    [call, "rt_ffi_val_to_i64", pv],
                    cap,
                    [call, "rt_ffi_val_to_i64", cv]
                ],
                ['if', ['==', out, 0], '__nul__'],
                ['if', ['or', ['<', pos, 0], ['u>', pos, cap], ['u>', cap, 268435456]], '__oob__'],
                [call, "rt_ffi_ptr_add_raw", out, cap],
                [
                    '$x13',
                    zz,
                    [
                        '$x9',
                        [u, [call, "rt_ffi_val_to_u64", vv]],
                        [tailcall, "rt_ffi_write_leb128_core", out, pos, cap, u]
                    ],
                    [
                        '$x9',
                        [v, [call, "rt_ffi_val_to_i64", vv]],
                        [tailcall, "rt_ffi_write_leb128_core", out, pos, cap, ['xor', [shl, v, 1], [sar, v, 63]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_write_leb128",
            [[ov, val], [pv, val], [cv, val], [vv, val]],
            val,
            '__sb__',
            [
                '$x9',
                [wo, ['val->i64', ov], wp, ['val->i64', pv], wc, ['val->i64', cv], wv, ['val->i64', vv]],
                [
                    '$x16',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', wo, wp], ['or', wc, wv]], 7], 0],
                        ['<=', wo, 0],
                        ['<', wv, 0],
                        ['u>', wp, wc],
                        ['u>', wc, 2147483648]
                    ],
                    "rt_ffi_write_leb128_slow",
                    ov,
                    pv,
                    cv,
                    vv,
                    0
                ],
                [tailcall, "rt_ffi_write_leb128_core", [shr, wo, 3], [shr, wp, 3], [shr, wc, 3], [shr, wv, 3]]
            ]
        ],
        [
            routine,
            "rt_ffi_write_zigzag",
            [[ov, val], [pv, val], [cv, val], [vv, val]],
            val,
            '__sb__',
            [
                '$x9',
                [wo, ['val->i64', ov], wp, ['val->i64', pv], wc, ['val->i64', cv], wv, ['val->i64', vv]],
                [
                    '$x16',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', wo, wp], ['or', wc, wv]], 7], 0],
                        ['<=', wo, 0],
                        ['u>', wp, wc],
                        ['u>', wc, 2147483648]
                    ],
                    "rt_ffi_write_leb128_slow",
                    ov,
                    pv,
                    cv,
                    vv,
                    1
                ],
                [
                    '$x9',
                    [v, [sar, wv, 3]],
                    [
                        tailcall,
                        "rt_ffi_write_leb128_core",
                        [shr, wo, 3],
                        [shr, wp, 3],
                        [shr, wc, 3],
                        ['xor', [shl, v, 1], [sar, v, 63]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_write_zigzag_from_slow",
            [[sv, val], [sfv, val], [ov, val], [pv, val], [cv, val]],
            val,
            [
                '$x8',
                [
                    s,
                    [call, "rt_ffi_val_to_u64", sv],
                    sf,
                    [call, "rt_ffi_val_to_i64", sfv],
                    out,
                    [call, "rt_ffi_val_to_u64", ov],
                    pos,
                    [call, "rt_ffi_val_to_i64", pv],
                    cap,
                    [call, "rt_ffi_val_to_i64", cv]
                ],
                ['if', ['or', ['==', s, 0], ['==', out, 0]], '__nul__'],
                ['if', ['or', ['<', pos, 0], ['u>', pos, cap], ['u>', cap, 268435456]], '__oob__'],
                [call, "rt_ffi_ptr_add_raw", out, cap],
                [
                    '$x9',
                    [saddr, [call, "rt_ffi_ptr_add_raw", s, sf]],
                    ['$x13', saddr, '__nul__'],
                    [call, "rt_ffi_ptr_add_raw", saddr, 8],
                    [
                        '$x9',
                        [v, ['$x6', saddr, 0]],
                        [tailcall, "rt_ffi_write_leb128_core", out, pos, cap, ['xor', [shl, v, 1], [sar, v, 63]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_write_zigzag_from",
            [[sv, val], [sfv, val], [ov, val], [pv, val], [cv, val]],
            val,
            '__sb__',
            [
                '$x9',
                [
                    ws,
                    ['val->i64', sv],
                    wsf,
                    ['val->i64', sfv],
                    wo,
                    ['val->i64', ov],
                    wp,
                    ['val->i64', pv],
                    wc,
                    ['val->i64', cv]
                ],
                [
                    '$x16',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', ws, wsf], ['or', wo, ['or', wp, wc]]], 7], 0],
                        ['<=', ws, 0],
                        ['<=', wo, 0],
                        ['<=', wsf, ['-', 0, ws]],
                        ['u>', wp, wc],
                        ['u>', wc, 2147483648]
                    ],
                    "rt_ffi_write_zigzag_from_slow",
                    sv,
                    sfv,
                    ov,
                    pv,
                    cv
                ],
                [
                    '$x9',
                    [v, ['$x6', ['+', [shr, ws, 3], [sar, wsf, 3]], 0]],
                    [
                        tailcall,
                        "rt_ffi_write_leb128_core",
                        [shr, wo, 3],
                        [shr, wp, 3],
                        [shr, wc, 3],
                        ['xor', [shl, v, 1], [sar, v, 63]]
                    ]
                ]
            ]
        ]
    ].

%% Bulk frameless non-overlapping ZigZag LEB128 array decoder (`ffi-read-zigzag-array`).
%% Source and destination buffers must not overlap (same contract as `ffi-memcpy` / `ffi-copy-at`).
% local
xa_air_rt_pal_ffi_leb128_read_array_routines() ->
    [
        [
            routine,
            "rt_ffi_read_zigzag_arr_core",
            [['$x7', s, pos, 'end', dst, cnt]],
            val,
            [
                impl,
                [
                    'x86-64',
                    [
                        'let*',
                        [
                            [fp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_ffi_bmi2_flags"]]]],
                            [bf, i64, [load, i64, fp, 0]]
                        ],
                        ['$x13', bf, [progn, ['set!', bf, [call, "rt_ffi_bmi2_probe", 0]], [store, i64, fp, 0, bf]]],
                        ['$x16', ['==', bf, 1], "rt_ffi_leb128_dec_bmi2", s, pos, 'end', dst, cnt]
                    ]
                ],
                [portable, [progn]]
            ],
            [
                '$x9',
                [p, pos, d, dst, 'rem', cnt, safe, ['-', 'end', 10]],
                [
                    while,
                    ['and', ['>', 'rem', 0], ['<=', p, safe]],
                    [
                        '$x9',
                        [w, [load, i64, ['i64->ptr', s], p]],
                        [
                            '$x13',
                            ['and', w, 128],
                            [
                                '$x9',
                                [b0, ['and', w, 127]],
                                [store, i64, ['i64->ptr', d], 0, ['xor', [shr, b0, 1], ['-', 0, ['and', b0, 1]]]],
                                ['set!', p, ['+', p, 1]]
                            ],
                            [
                                '$x9',
                                [acc, ['and', w, 127], rw, [shr, w, 8], sh, 7, done, 0],
                                ['set!', p, ['+', p, 1]],
                                [
                                    while,
                                    ['and', ['<', sh, 56], ['==', done, 0]],
                                    [
                                        '$x9',
                                        [b, ['and', rw, 255]],
                                        ['set!', p, ['+', p, 1]],
                                        ['set!', acc, ['$x20', acc, ['and', b, 127], sh]],
                                        ['if', ['<', b, 128], ['set!', done, 1], [progn, ['set!', rw, [shr, rw, 8]], ['$x23', sh, 7]]]
                                    ]
                                ],
                                [
                                    '$x13',
                                    done,
                                    [
                                        '$x9',
                                        [b8, ['$x5', ['i64->ptr', s], p]],
                                        ['set!', p, ['+', p, 1]],
                                        ['set!', acc, ['$x20', acc, ['and', b8, 127], 56]],
                                        [
                                            'if',
                                            ['>=', b8, 128],
                                            [
                                                '$x9',
                                                [b9, ['$x5', ['i64->ptr', s], p]],
                                                ['if', ['u>', b9, 1], [ret, ['fix-word', -8]]],
                                                ['set!', acc, ['$x20', acc, b9, 63]],
                                                ['set!', p, ['+', p, 1]]
                                            ]
                                        ]
                                    ]
                                ],
                                [store, i64, ['i64->ptr', d], 0, ['xor', [shr, acc, 1], ['-', 0, ['and', acc, 1]]]]
                            ]
                        ]
                    ],
                    ['$x23', d, 8],
                    ['set!', 'rem', ['-', 'rem', 1]]
                ],
                [
                    while,
                    ['>', 'rem', 0],
                    ['if', ['>=', p, 'end'], [ret, ['fix-word', -8]]],
                    [
                        '$x9',
                        [b0, ['$x5', ['i64->ptr', s], p]],
                        ['set!', p, ['+', p, 1]],
                        [
                            'if',
                            ['<', b0, 128],
                            [store, i64, ['i64->ptr', d], 0, ['xor', [shr, b0, 1], ['-', 0, ['and', b0, 1]]]],
                            [
                                '$x9',
                                [acc, ['and', b0, 127], sh, 7, done, 0],
                                [
                                    while,
                                    ['and', ['<', sh, 63], ['==', done, 0]],
                                    ['if', ['>=', p, 'end'], [ret, ['fix-word', -8]]],
                                    [
                                        '$x9',
                                        [b, ['$x5', ['i64->ptr', s], p]],
                                        ['set!', p, ['+', p, 1]],
                                        ['set!', acc, ['$x20', acc, ['and', b, 127], sh]],
                                        ['$x13', ['and', b, 128], ['set!', done, 1], ['$x23', sh, 7]]
                                    ]
                                ],
                                [
                                    '$x13',
                                    done,
                                    [
                                        progn,
                                        ['if', ['>=', p, 'end'], [ret, ['fix-word', -8]]],
                                        [
                                            '$x9',
                                            [b9, ['$x5', ['i64->ptr', s], p]],
                                            ['if', ['u>', b9, 1], [ret, ['fix-word', -8]]],
                                            ['set!', acc, ['$x20', acc, b9, 63]],
                                            ['set!', p, ['+', p, 1]]
                                        ]
                                    ]
                                ],
                                [store, i64, ['i64->ptr', d], 0, ['xor', [shr, acc, 1], ['-', 0, ['and', acc, 1]]]]
                            ]
                        ]
                    ],
                    ['$x23', d, 8],
                    ['set!', 'rem', ['-', 'rem', 1]]
                ],
                [ret, ['fix-word', [shl, p, 3]]]
            ]
        ],
        [
            routine,
            "rt_ffi_read_zigzag_arr_slow",
            [[sv, val], [pv, val], [ev, val], [dv, val], [cv, val]],
            val,
            [
                '$x8',
                [
                    s,
                    [call, "rt_ffi_val_to_u64", sv],
                    pos,
                    [call, "rt_ffi_val_to_i64", pv],
                    'end',
                    [call, "rt_ffi_val_to_i64", ev],
                    dst,
                    [call, "rt_ffi_val_to_u64", dv],
                    cnt,
                    [call, "rt_ffi_val_to_i64", cv]
                ],
                ['if', ['or', ['==', s, 0], ['==', dst, 0]], '__nul__'],
                [
                    'if',
                    [
                        'or',
                        ['<', pos, 0],
                        ['u>', pos, 'end'],
                        ['u>', 'end', 268435456],
                        ['<', cnt, 0],
                        ['u>', cnt, 33554432]
                    ],
                    '__oob__'
                ],
                [call, "rt_ffi_ptr_add_raw", s, 'end'],
                ['if', ['>', cnt, 0], [call, "rt_ffi_ptr_add_raw", dst, [shl, cnt, 3]]],
                [tailcall, "rt_ffi_read_zigzag_arr_core", s, pos, 'end', dst, cnt]
            ]
        ],
        [
            routine,
            "rt_ffi_read_zigzag_array",
            [[sv, val], [pv, val], [ev, val], [dv, val], [cv, val]],
            val,
            '__sb__',
            [
                '$x9',
                [
                    ws,
                    ['val->i64', sv],
                    wp,
                    ['val->i64', pv],
                    we,
                    ['val->i64', ev],
                    wd,
                    ['val->i64', dv],
                    wc,
                    ['val->i64', cv]
                ],
                [
                    '$x16',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', ws, wp], ['or', we, ['or', wd, wc]]], 7], 0],
                        ['<=', ws, 0],
                        ['<=', wd, 0],
                        ['u>', wp, we],
                        ['u>', we, 2147483648],
                        ['u>', wc, 268435456]
                    ],
                    "rt_ffi_read_zigzag_arr_slow",
                    sv,
                    pv,
                    ev,
                    dv,
                    cv
                ],
                [
                    tailcall,
                    "rt_ffi_read_zigzag_arr_core",
                    [shr, ws, 3],
                    [shr, wp, 3],
                    [shr, we, 3],
                    [shr, wd, 3],
                    [shr, wc, 3]
                ]
            ]
        ]
    ].

%% Bulk frameless non-overlapping ZigZag LEB128 array encoder (`ffi-write-zigzag-array`).
% local
xa_air_rt_pal_ffi_leb128_write_array_routines() ->
    [
        [
            routine,
            "rt_ffi_write_zigzag_arr_core",
            [['$x7', src, cnt, out, pos, cap]],
            val,
            [
                impl,
                [
                    'x86-64',
                    [
                        'let*',
                        [
                            [fp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_ffi_bmi2_flags"]]]],
                            [bf, i64, [load, i64, fp, 0]]
                        ],
                        ['$x13', bf, [progn, ['set!', bf, [call, "rt_ffi_bmi2_probe", 0]], [store, i64, fp, 0, bf]]],
                        ['$x16', ['==', bf, 1], "rt_ffi_leb128_enc_bmi2", src, cnt, out, pos, cap]
                    ]
                ],
                [portable, [progn]]
            ],
            [
                '$x9',
                [s, src, 'rem', cnt, p, pos],
                [
                    while,
                    ['>', 'rem', 0],
                    [
                        '$x8',
                        [sv, [load, i64, ['i64->ptr', s], 0], u, ['xor', [shl, sv, 1], [sar, sv, 63]]],
                        [
                            'if',
                            ['and', ['<', p, cap], ['u<', u, 128]],
                            [progn, ['$x4', ['i64->ptr', out], p, u], ['set!', p, ['+', p, 1]]],
                            [
                                'if',
                                ['>=', ['-', cap, p], 10],
                                [
                                    progn,
                                    [
                                        while,
                                        ['u>=', u, 128],
                                        ['$x4', ['i64->ptr', out], p, ['or', ['and', u, 127], 128]],
                                        ['set!', p, ['+', p, 1]],
                                        ['set!', u, [shr, u, 7]]
                                    ],
                                    ['$x4', ['i64->ptr', out], p, u],
                                    ['set!', p, ['+', p, 1]]
                                ],
                                [
                                    '$x9',
                                    [true, u, need, 1],
                                    [while, ['u>=', true, 128], ['set!', true, [shr, true, 7]], ['$x23', need, 1]],
                                    ['if', ['>', ['+', p, need], cap], [ret, ['fix-word', -8]]],
                                    [
                                        while,
                                        ['u>=', u, 128],
                                        ['$x4', ['i64->ptr', out], p, ['or', ['and', u, 127], 128]],
                                        ['set!', p, ['+', p, 1]],
                                        ['set!', u, [shr, u, 7]]
                                    ],
                                    ['$x4', ['i64->ptr', out], p, u],
                                    ['set!', p, ['+', p, 1]]
                                ]
                            ]
                        ]
                    ],
                    ['$x23', s, 8],
                    ['set!', 'rem', ['-', 'rem', 1]]
                ],
                [ret, ['fix-word', [shl, p, 3]]]
            ]
        ],
        [
            routine,
            "rt_ffi_write_zigzag_arr_slow",
            [[sv, val], [cv, val], [ov, val], [pv, val], [capv, val]],
            val,
            [
                '$x8',
                [
                    s,
                    [call, "rt_ffi_val_to_u64", sv],
                    cnt,
                    [call, "rt_ffi_val_to_i64", cv],
                    out,
                    [call, "rt_ffi_val_to_u64", ov],
                    pos,
                    [call, "rt_ffi_val_to_i64", pv],
                    cap,
                    [call, "rt_ffi_val_to_i64", capv]
                ],
                ['if', ['or', ['==', s, 0], ['==', out, 0]], '__nul__'],
                [
                    'if',
                    [
                        'or',
                        ['<', cnt, 0],
                        ['u>', cnt, 33554432],
                        ['<', pos, 0],
                        ['u>', pos, cap],
                        ['u>', cap, 268435456]
                    ],
                    '__oob__'
                ],
                ['if', ['>', cnt, 0], [call, "rt_ffi_ptr_add_raw", s, [shl, cnt, 3]]],
                [call, "rt_ffi_ptr_add_raw", out, cap],
                [tailcall, "rt_ffi_write_zigzag_arr_core", s, cnt, out, pos, cap]
            ]
        ],
        [
            routine,
            "rt_ffi_write_zigzag_array",
            [[sv, val], [cv, val], [ov, val], [pv, val], [capv, val]],
            val,
            '__sb__',
            [
                '$x9',
                [
                    ws,
                    ['val->i64', sv],
                    wc,
                    ['val->i64', cv],
                    wo,
                    ['val->i64', ov],
                    wp,
                    ['val->i64', pv],
                    wcap,
                    ['val->i64', capv]
                ],
                [
                    '$x16',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', ws, wc], ['or', wo, ['or', wp, wcap]]], 7], 0],
                        ['<=', ws, 0],
                        ['<=', wo, 0],
                        ['u>', wc, 268435456],
                        ['u>', wp, wcap],
                        ['u>', wcap, 2147483648]
                    ],
                    "rt_ffi_write_zigzag_arr_slow",
                    sv,
                    cv,
                    ov,
                    pv,
                    capv
                ],
                [
                    tailcall,
                    "rt_ffi_write_zigzag_arr_core",
                    [shr, ws, 3],
                    [shr, wc, 3],
                    [shr, wo, 3],
                    [shr, wp, 3],
                    [shr, wcap, 3]
                ]
            ]
        ]
    ].

%% Zero-division SWAR8 decimal i64 formatter writing signed 64-bit ASCII digits into foreign memory (`ffi-write-i64-dec`).
% local
xa_air_rt_pal_ffi_write_i64_dec_routines() ->
    [
        [
            routine,
            "rt_ffi_write_i64_dec_core",
            [[out, i64], [pos, i64], [cap, i64], [v, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[neg, i64, ['if', ['<', v, 0], 1, 0]], [m, i64, ['if', ['<', v, 0], ['-', 0, v], v]]],
                [
                    'if',
                    ['u<', m, 100000000],
                    [
                        'let*',
                        [[d, i64, xa_air_rt_w1n_dlen8(m)], [need, i64, ['+', d, neg]]],
                        ['if', ['>', ['+', pos, need], cap], [ret, ['fix-word', -8]]],
                        [
                            'let',
                            [[p, ptr, ['i64->ptr', ['+', out, pos]]]],
                            ['if', ['!=', neg, 0], [progn, [store, i8, p, 0, [trunc, i8, 45]], ['set!', p, ['ptr+', p, 1]]]],
                            xa_air_rt_w1n_put_d8(p, m, d),
                            [ret, ['fix-word', [shl, ['+', pos, need], 3]]]
                        ]
                    ],
                    [
                        'if',
                        ['u<', m, 10000000000000000],
                        [
                            'let*',
                            [
                                [hi, i64, [shr, [umulh, m, -6067343680855748867], 26]],
                                [lo, i64, ['-', m, ['*', hi, 100000000]]],
                                [hd, i64, xa_air_rt_w1n_dlen8(hi)],
                                [need, i64, ['+', ['+', hd, 8], neg]]
                            ],
                            ['if', ['>', ['+', pos, need], cap], [ret, ['fix-word', -8]]],
                            [
                                'let',
                                [[p, ptr, ['i64->ptr', ['+', out, pos]]]],
                                ['if', ['!=', neg, 0], [progn, [store, i8, p, 0, [trunc, i8, 45]], ['set!', p, ['ptr+', p, 1]]]],
                                xa_air_rt_w1n_put_d8(p, hi, hd),
                                ['let*', xa_air_rt_w1n_swar8_binds(lo, dw_lo), [store, i64, p, hd, dw_lo]],
                                [ret, ['fix-word', [shl, ['+', pos, need], 3]]]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [q1, i64, [shr, [umulh, m, -6067343680855748867], 26]],
                                [lo, i64, ['-', m, ['*', q1, 100000000]]],
                                [top, i64, [shr, [umulh, q1, -6067343680855748867], 26]],
                                [mid, i64, ['-', q1, ['*', top, 100000000]]],
                                [td, i64, ['if', ['u<', top, 100], ['if', ['u<', top, 10], 1, 2], ['if', ['u<', top, 1000], 3, 4]]],
                                [need, i64, ['+', ['+', td, 16], neg]]
                            ],
                            ['if', ['>', ['+', pos, need], cap], [ret, ['fix-word', -8]]],
                            [
                                'let',
                                [[p, ptr, ['i64->ptr', ['+', out, pos]]]],
                                ['if', ['!=', neg, 0], [progn, [store, i8, p, 0, [trunc, i8, 45]], ['set!', p, ['ptr+', p, 1]]]],
                                xa_air_rt_w1n_put_d8(p, top, td),
                                ['let*', xa_air_rt_w1n_swar8_binds(mid, dw_mid), [store, i64, p, td, dw_mid]],
                                ['let*', xa_air_rt_w1n_swar8_binds(lo, dw_lo), [store, i64, p, ['+', td, 8], dw_lo]],
                                [ret, ['fix-word', [shl, ['+', pos, need], 3]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_write_i64_dec_slow",
            [[ov, val], [pv, val], [cv, val], [vv, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [out, i64, [call, "rt_ffi_val_to_u64", ov]],
                    [pos, i64, [call, "rt_ffi_val_to_i64", pv]],
                    [cap, i64, [call, "rt_ffi_val_to_i64", cv]]
                ],
                ['if', ['==', out, 0], '__nul__'],
                ['if', ['or', ['<', pos, 0], ['u>', pos, cap], ['u>', cap, 268435456]], '__oob__'],
                [call, "rt_ffi_ptr_add_raw", out, cap],
                [
                    'let',
                    [[v, i64, [call, "rt_ffi_val_to_i64", vv]]],
                    [tailcall, "rt_ffi_write_i64_dec_core", out, pos, cap, v]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_write_i64_dec",
            [[ov, val], [pv, val], [cv, val], [vv, val]],
            '->',
            [val],
            [attrs, noguard],
            '__sb__',
            [
                'let',
                [
                    [wo, i64, ['val->i64', ov]],
                    [wp, i64, ['val->i64', pv]],
                    [wc, i64, ['val->i64', cv]],
                    [wv, i64, ['val->i64', vv]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', wo, wp], ['or', wc, wv]], 7], 0],
                        ['<=', wo, 0],
                        ['u>', wp, wc],
                        ['u>', wc, 2147483648]
                    ],
                    [tailcall, "rt_ffi_write_i64_dec_slow", ov, pv, cv, vv]
                ],
                [tailcall, "rt_ffi_write_i64_dec_core", [shr, wo, 3], [shr, wp, 3], [shr, wc, 3], [sar, wv, 3]]
            ]
        ]
    ].

%% Builtins (ffi-read/write-f32, ffi-read/write-u32-be, ffi-read/write-u64-be): IEEE-754 binary32 & big-endian scalar FFI.
% local
xa_air_rt_pal_ffi_be_f32_routines() ->
    xa_air_rt_pal_ffi_scalar_list(
        [
            [
                ru,
                "rt_ffi_read_f32_u",
                4,
                [ret, ['f32->f64', [load, f32, ['i64->ptr', [sar, sum, 3]], 0]]],
                [ret, ['f32->f64', [load, f32, ['i64->ptr', addr], 0]]]
            ],
            [
                wu,
                "rt_ffi_write_f32_u",
                4,
                [progn, [store, f32, ['i64->ptr', [sar, sum, 3]], 0, ['f64->f32', x]], [ret, [nil]]],
                [progn, [store, f32, ['i64->ptr', addr], 0, ['f64->f32', x]], [ret, [nil]]]
            ],
            [
                w,
                "rt_ffi_write_f32",
                4,
                [
                    'let',
                    [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]]],
                    [
                        'if',
                        ['and', ['==', ['and', ['or', wp, wo], 7], 0], ['>', wp, 0]],
                        [
                            'let',
                            [[sum, i64, ['+', wp, wo]]],
                            [
                                'if',
                                ['and', ['>', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]]],
                                [
                                    'let',
                                    [[bits, i32, [call, "rt_w1d_val_to_f32_bits", v]]],
                                    [store, i32, ['i64->ptr', [sar, sum, 3]], 0, bits],
                                    [ret, [nil]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                        [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                        [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]]
                    ],
                    ['if', ['==', addr, 0], '__nul__'],
                    [call, "rt_ffi_ptr_add_raw", addr, 4],
                    [
                        'let',
                        [[bits, i32, [call, "rt_w1d_val_to_f32_bits", v]]],
                        [store, i32, ['i64->ptr', addr], 0, bits],
                        [ret, [nil]]
                    ]
                ]
            ],
            [
                r,
                "rt_ffi_read_u32_be",
                4,
                [ret, ['i64->val', [shl, [zext, i64, [bswap32, [load, i32, ['i64->ptr', [sar, sum, 3]], 0]]], 3]]],
                [ret, ['i64->val', [shl, [zext, i64, [bswap32, [load, i32, ['i64->ptr', addr], 0]]], 3]]]
            ],
            [
                w,
                "rt_ffi_write_u32_be",
                4,
                [
                    'let',
                    [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]], [wv, i64, ['val->i64', v]]],
                    [
                        'if',
                        ['and', ['==', ['and', ['or', ['or', wp, wo], wv], 7], 0], ['>', wp, 0]],
                        [
                            'let',
                            [[sum, i64, ['+', wp, wo]], [iv, i64, [sar, wv, 3]]],
                            [
                                'if',
                                [
                                    'and',
                                    ['>', sum, 0],
                                    ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]],
                                    ['u<=', iv, 4294967295]
                                ],
                                [progn, [store, i32, ['i64->ptr', [sar, sum, 3]], 0, [bswap32, [trunc, i32, iv]]], [ret, [nil]]]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                        [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                        [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]],
                        [x, i64, [call, "rt_ffi_val_to_u32", v]]
                    ],
                    ['if', ['==', addr, 0], '__nul__'],
                    [call, "rt_ffi_ptr_add_raw", addr, 4],
                    [store, i32, ['i64->ptr', addr], 0, [bswap32, [trunc, i32, x]]],
                    [ret, [nil]]
                ]
            ],
            [
                r,
                "rt_ffi_read_u64_be",
                8,
                [
                    'let',
                    [[x, i64, [bswap64, [load, i64, ['i64->ptr', [sar, sum, 3]], 0]]]],
                    ['if', ['u<', x, 1152921504606846976], [ret, ['i64->val', [shl, x, 3]]]],
                    [tailcall, "rt_u64_to_val", x]
                ],
                [tailcall, "rt_ffi_u64_to_val", [bswap64, [load, i64, ['i64->ptr', addr], 0]]]
            ],
            [
                w,
                "rt_ffi_write_u64_be",
                8,
                [
                    'let',
                    [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]], [wv, i64, ['val->i64', v]]],
                    [
                        'if',
                        ['and', ['==', ['and', ['or', ['or', wp, wo], wv], 7], 0], ['>', wp, 0], ['>=', wv, 0]],
                        [
                            'let',
                            [[sum, i64, ['+', wp, wo]]],
                            [
                                'if',
                                ['and', ['>', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]]],
                                [progn, [store, i64, ['i64->ptr', [sar, sum, 3]], 0, [bswap64, [shr, wv, 3]]], [ret, [nil]]]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                        [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                        [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]],
                        [x, i64, [call, "rt_ffi_val_to_u64", v]]
                    ],
                    ['if', ['==', addr, 0], '__nul__'],
                    [call, "rt_ffi_ptr_add_raw", addr, 8],
                    [store, i64, ['i64->ptr', addr], 0, [bswap64, x]],
                    [ret, [nil]]
                ]
            ]
        ],
        [
            [
                routine,
                "rt_ffi_read_f32",
                [[pv, val], [offv, val]],
                '->',
                [val],
                [attrs, noguard],
                [tailcall, "rt_f64_box", [call, "rt_ffi_read_f32_u", pv, offv]]
            ]
        ]
    ).

%% Scan routines for foreign-memory JSON parsing, copy-at, memeq, and LEB128/ZigZag codecs.
%% Zero-copy hardware-accelerated IEEE CRC32 over foreign buffers (`ffi-crc32`, `rt_ffi_crc32_slow`, `rt_lib_ffi_crc32`).
% local
xa_air_rt_pal_ffi_crc32_routines() ->
    [
        [
            routine,
            "rt_ffi_crc32",
            [[pv, val], [nv, val], [sv, val]],
            '->',
            [val],
            [attrs, noguard],
            '__sb__',
            [
                impl,
                [wasm32, [tailcall, "rt_ffi_crc32_slow", pv, nv, sv]],
                [
                    portable,
                    [
                        'let',
                        [[wp, i64, ['val->i64', pv]], [wn, i64, ['val->i64', nv]], [ws, i64, ['val->i64', sv]]],
                        [
                            'if',
                            ['and', ['==', ['and', ['or', ['or', wp, wn], ws], 7], 0], ['>', wp, 0], ['u<=', wn, 2147483648]],
                            [
                                'let',
                                [[seed, i64, ['and', [sar, ws, 3], 4294967295]], [n, i64, [shr, wn, 3]]],
                                ['if', ['==', n, 0], [ret, ['fix-word', [shl, seed, 3]]]],
                                [
                                    'let',
                                    [[c, i64, [call, "rt_crc32_ieee_raw", seed, [shr, wp, 3], n]]],
                                    [ret, ['fix-word', [shl, ['and', c, 4294967295], 3]]]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [tailcall, "rt_ffi_crc32_slow", pv, nv, sv]
        ],
        [
            routine,
            "rt_ffi_crc32_slow",
            [[pv, val], [nv, val], [sv, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [n, i64, [call, "rt_ffi_val_to_i64", nv]],
                    [tk, i64, ['and', ['val->i64', sv], 7]]
                ],
                ['if', ['and', ['!=', tk, 0], ['!=', tk, 6]], [tailcall, "rt_w1d_err_not_num_val"]],
                [
                    'let',
                    [
                        [
                            seed,
                            i64,
                            [
                                'and',
                                ['if', ['==', tk, 0], [sar, ['val->i64', sv], 3], [call, "rt_w1d_val_to_low_u64", sv]],
                                4294967295
                            ]
                        ]
                    ],
                    ['if', ['==', p, 0], '__nul__'],
                    ['if', ['or', ['<', n, 0], ['u>', n, 268435456]], '__oob__'],
                    ['if', ['>', n, 0], [call, "rt_ffi_ptr_add_raw", p, n]],
                    ['if', ['==', n, 0], [ret, ['fix-word', [shl, seed, 3]]]],
                    [ret, ['fix-word', [shl, ['and', [call, "rt_crc32_ieee_raw", seed, p, n], 4294967295], 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_ffi_crc32",
            [[pv, val], [nv, val], [sv, val]],
            '->',
            [val],
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[wp, i64, ['val->i64', pv]], [wn, i64, ['val->i64', nv]], [ws, i64, ['val->i64', sv]]],
                [
                    'if',
                    ['or', ['!=', ['and', ['or', ['or', wp, wn], ws], 7], 0], ['<=', wp, 0], ['u>', wn, 2147483648]],
                    [ret, ['i64->val', 15]]
                ],
                [
                    'let',
                    [[seed, i64, ['and', [sar, ws, 3], 4294967295]], [n, i64, [shr, wn, 3]]],
                    ['if', ['==', n, 0], [ret, ['fix-word', [shl, seed, 3]]]],
                    [
                        'let',
                        [[c, i64, [call, "rt_crc32_ieee_raw", seed, [shr, wp, 3], n]]],
                        [ret, ['fix-word', [shl, ['and', c, 4294967295], 3]]]
                    ]
                ]
            ]
        ]
    ].

%% Raw unexpanded FFI scan/JSON/LEB128/CRC32 tail routines.
% local
xa_air_rt_pal_ffi_scan_tail_raw() ->
    _Th1 = xa_air_rt_pal_ffi_be_f32_routines(),
    _Th2 = xa_append_fast(xa_air_rt_pal_ffi_write_i64_dec_routines(), _Th1),
    _Th3 = xa_append_fast(xa_air_rt_pal_ffi_leb128_write_array_routines(), _Th2),
    _Th4 = xa_append_fast(xa_air_rt_pal_ffi_leb128_read_array_routines(), _Th3),
    _Th5 = xa_append_fast(xa_air_rt_pal_ffi_leb128_write_routines(), _Th4),
    _Th6 = xa_append_fast(xa_air_rt_pal_ffi_leb128_read_routines(), _Th5),
    _Th7 = xa_append_fast(xa_air_rt_pal_ffi_memeq_routines(), _Th6),
    _Th8 = xa_append_fast(xa_air_rt_pal_ffi_parse_i64_routines(), _Th7),
    _Th9 = xa_append_fast(xa_air_rt_pal_ffi_parse_f64_routines(), _Th8),
    _Th10 = xa_append_fast(xa_air_rt_pal_ffi_json_long(), _Th9),
    _Th11 = xa_append_fast(xa_air_rt_pal_ffi_json_entry(), _Th10),
    _Th12 = xa_append_fast(xa_air_rt_pal_ffi_scan_slow_routines(), _Th11),
    xa_append_fast(xa_air_rt_pal_ffi_crc32_routines(), _Th12).

%% Assemble FFI scan routines with caller-supplied tail (eager or lazy).
% local
xa_air_rt_pal_ffi_scan_with(HeadRaw, Tail) ->
    xa_append_fast(HeadRaw, Tail).

%% Raw unexpanded FFI scan head routines.
% local
xa_air_rt_pal_ffi_scan_head_raw() ->
    [
        [
            routine,
            "rt_ffi_memcpy_raw",
            [[d, i64], [s, i64], [n, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['u>', n, 64],
                [
                    impl,
                    ['x86-64', [tailcall, "rt_w1f_u8_copy_avx_ret", ['fix-word', [shl, n, 3]], d, s, n]],
                    [aarch64, [tailcall, "rt_w1f_u8_copy_avx_ret", ['fix-word', [shl, n, 3]], d, s, n]],
                    [portable, [progn, [memcpy, ['i64->ptr', d], ['i64->ptr', s], n], [ret, ['fix-word', [shl, n, 3]]]]]
                ]
            ],
            ['if', ['<=', n, 0], [ret, ['fix-word', 0]]],
            [
                'let',
                [[dp, ptr, ['i64->ptr', d]], [sp, ptr, ['i64->ptr', s]]],
                [
                    'if',
                    ['u<=', n, 8],
                    [
                        'if',
                        ['u>=', n, 4],
                        [
                            'let',
                            [[a0, i32, [load, i32, sp, 0]], [a1, i32, [load, i32, sp, ['-', n, 4]]]],
                            [store, i32, dp, 0, a0],
                            [store, i32, dp, ['-', n, 4], a1],
                            [ret, ['fix-word', [shl, n, 3]]]
                        ],
                        [
                            'if',
                            ['u>=', n, 2],
                            [
                                'let',
                                [[a0, i16, [load, i16, sp, 0]], [a1, i16, [load, i16, sp, ['-', n, 2]]]],
                                [store, i16, dp, 0, a0],
                                [store, i16, dp, ['-', n, 2], a1],
                                [ret, ['fix-word', [shl, n, 3]]]
                            ],
                            [progn, [store, i8, dp, 0, [load, i8, sp, 0]], [ret, ['fix-word', 8]]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['u<=', n, 16],
                    [
                        'let',
                        [[b0, i64, [load, i64, sp, 0]], [b1, i64, [load, i64, sp, ['-', n, 8]]]],
                        [store, i64, dp, 0, b0],
                        [store, i64, dp, ['-', n, 8], b1],
                        [ret, ['fix-word', [shl, n, 3]]]
                    ]
                ],
                [
                    'if',
                    ['u<=', n, 32],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'let',
                                [
                                    [v0, [vec, i8, 16], [vload, [vec, i8, 16], sp, 0]],
                                    [v1, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['-', n, 16]]]
                                ],
                                [vstore, [vec, i8, 16], dp, 0, v0],
                                [vstore, [vec, i8, 16], dp, ['-', n, 16], v1],
                                [ret, ['fix-word', [shl, n, 3]]]
                            ]
                        ],
                        [
                            aarch64,
                            [
                                'let',
                                [
                                    [v0, [vec, i8, 16], [vload, [vec, i8, 16], sp, 0]],
                                    [v1, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['-', n, 16]]]
                                ],
                                [vstore, [vec, i8, 16], dp, 0, v0],
                                [vstore, [vec, i8, 16], dp, ['-', n, 16], v1],
                                [ret, ['fix-word', [shl, n, 3]]]
                            ]
                        ],
                        [
                            portable,
                            [
                                'let',
                                [
                                    [q0, i64, [load, i64, sp, 0]],
                                    [q1, i64, [load, i64, sp, 8]],
                                    [q2, i64, [load, i64, sp, ['-', n, 16]]],
                                    [q3, i64, [load, i64, sp, ['-', n, 8]]]
                                ],
                                [store, i64, dp, 0, q0],
                                [store, i64, dp, 8, q1],
                                [store, i64, dp, ['-', n, 16], q2],
                                [store, i64, dp, ['-', n, 8], q3],
                                [ret, ['fix-word', [shl, n, 3]]]
                            ]
                        ]
                    ]
                ],
                [
                    impl,
                    [
                        'x86-64',
                        [
                            'let',
                            [
                                [v0, [vec, i8, 16], [vload, [vec, i8, 16], sp, 0]],
                                [v1, [vec, i8, 16], [vload, [vec, i8, 16], sp, 16]],
                                [v2, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['-', n, 32]]],
                                [v3, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['-', n, 16]]]
                            ],
                            [vstore, [vec, i8, 16], dp, 0, v0],
                            [vstore, [vec, i8, 16], dp, 16, v1],
                            [vstore, [vec, i8, 16], dp, ['-', n, 32], v2],
                            [vstore, [vec, i8, 16], dp, ['-', n, 16], v3],
                            [ret, ['fix-word', [shl, n, 3]]]
                        ]
                    ],
                    [
                        aarch64,
                        [
                            'let',
                            [
                                [v0, [vec, i8, 16], [vload, [vec, i8, 16], sp, 0]],
                                [v1, [vec, i8, 16], [vload, [vec, i8, 16], sp, 16]],
                                [v2, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['-', n, 32]]],
                                [v3, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['-', n, 16]]]
                            ],
                            [vstore, [vec, i8, 16], dp, 0, v0],
                            [vstore, [vec, i8, 16], dp, 16, v1],
                            [vstore, [vec, i8, 16], dp, ['-', n, 32], v2],
                            [vstore, [vec, i8, 16], dp, ['-', n, 16], v3],
                            [ret, ['fix-word', [shl, n, 3]]]
                        ]
                    ],
                    [
                        portable,
                        [
                            'let',
                            [
                                [q0, i64, [load, i64, sp, 0]],
                                [q1, i64, [load, i64, sp, 8]],
                                [q2, i64, [load, i64, sp, 16]],
                                [q3, i64, [load, i64, sp, 24]],
                                [q4, i64, [load, i64, sp, ['-', n, 32]]],
                                [q5, i64, [load, i64, sp, ['-', n, 24]]],
                                [q6, i64, [load, i64, sp, ['-', n, 16]]],
                                [q7, i64, [load, i64, sp, ['-', n, 8]]]
                            ],
                            [store, i64, dp, 0, q0],
                            [store, i64, dp, 8, q1],
                            [store, i64, dp, 16, q2],
                            [store, i64, dp, 24, q3],
                            [store, i64, dp, ['-', n, 32], q4],
                            [store, i64, dp, ['-', n, 24], q5],
                            [store, i64, dp, ['-', n, 16], q6],
                            [store, i64, dp, ['-', n, 8], q7],
                            [ret, ['fix-word', [shl, n, 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_find_json_special",
            [[pv, val], [sv, val], [ev, val]],
            '->',
            [val],
            [attrs, noguard],
            '__sb__',
            [
                'let',
                [[wp, i64, ['val->i64', pv]], [ws, i64, ['val->i64', sv]], [we, i64, ['val->i64', ev]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', wp, ws], we], 7], 0],
                        ['<=', wp, 0],
                        ['<', ws, 0],
                        ['<', we, ws],
                        ['u>', we, 2147483648]
                    ],
                    [tailcall, "rt_ffi_scan_slow", pv, sv, ev, 0]
                ],
                [
                    'let',
                    [[p, i64, [shr, wp, 3]], [lo, i64, [shr, ws, 3]], [hi, i64, [shr, we, 3]]],
                    ['if', ['==', lo, hi], [ret, ev]],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'if',
                                ['<=', ['+', lo, 16], hi],
                                [
                                    'let*',
                                    [
                                        [w, [vec, i8, 16], [vload, [vec, i8, 16], ['i64->ptr', p], lo]],
                                        [v32, [vec, i8, 16], [vbcast, [vec, i8, 16], 32]],
                                        [qv, [vec, i8, 16], [vbcast, [vec, i8, 16], 34]],
                                        [sv2, [vec, i8, 16], [vbcast, [vec, i8, 16], 92]],
                                        [hit, i64, [vmask, [vor, [vgt, v32, w], [vor, [veq, w, qv], [veq, w, sv2]]]]]
                                    ],
                                    ['if', ['!=', hit, 0], [ret, ['fix-word', [shl, ['+', lo, [ctz, hit]], 3]]]],
                                    ['set!', lo, ['+', lo, 16]],
                                    ['if', ['==', lo, hi], [ret, ev]]
                                ]
                            ],
                            [tailcall, "rt_w1d_json_special", p, lo, hi]
                        ],
                        [portable, [tailcall, "rt_w1d_json_special", p, lo, hi]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_skip_json_ws",
            [[pv, val], [sv, val], [ev, val]],
            '->',
            [val],
            [attrs, noguard],
            '__sb__',
            [
                'let',
                [[wp, i64, ['val->i64', pv]], [ws, i64, ['val->i64', sv]], [we, i64, ['val->i64', ev]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', wp, ws], we], 7], 0],
                        ['<=', wp, 0],
                        ['<', ws, 0],
                        ['<', we, ws],
                        ['u>', we, 2147483648]
                    ],
                    [tailcall, "rt_ffi_scan_slow", pv, sv, ev, 1]
                ],
                [
                    'let',
                    [[p, i64, [shr, wp, 3]], [lo, i64, [shr, ws, 3]], [hi, i64, [shr, we, 3]]],
                    ['if', ['==', lo, hi], [ret, sv]],
                    ['if', ['>', [zext, i64, [load, i8, ['i64->ptr', p], lo]], 32], [ret, sv]],
                    [tailcall, "rt_w1d_skip_ws_rest", p, lo, hi]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_span_eq",
            [[pv, val], [offv, val], [litv, val]],
            '->',
            [val],
            [attrs, noguard],
            '__sb__',
            [
                'let',
                [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]], [wl, i64, ['val->i64', litv]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wl, 7], 2],
                        ['!=', ['and', ['or', wp, wo], 7], 0],
                        ['<=', wp, 0],
                        ['<', wo, 0]
                    ],
                    [tailcall, "rt_ffi_span_eq_slow", pv, offv, litv]
                ],
                [
                    'let*',
                    [[lobj, i64, ['-', wl, 2]], [n, i64, [load, i64, ['i64->ptr', lobj], 8]]],
                    ['if', ['u>', n, 268435456], [tailcall, "rt_ffi_span_eq_slow", pv, offv, litv]],
                    [tailcall, "rt_w1d_eq_bytes_val", ['+', [shr, wp, 3], [shr, wo, 3]], n, ['+', lobj, 16], n]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_copy_at",
            [[dpv, val], [dov, val], [spv, val], [sov, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            '__sb__',
            [
                'let',
                [
                    [wdp, i64, ['val->i64', dpv]],
                    [wdo, i64, ['val->i64', dov]],
                    [wsp, i64, ['val->i64', spv]],
                    [wso, i64, ['val->i64', sov]],
                    [wn, i64, ['val->i64', nv]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', ['or', wdp, wdo], ['or', wsp, wso]], wn], 7], 0],
                        ['<', ['or', ['or', ['-', wdp, 8], wdp], ['or', ['-', wsp, 8], wsp]], 0],
                        ['u>', wn, 2147483648]
                    ],
                    [tailcall, "rt_ffi_copy_at_slow", dpv, dov, spv, sov, nv]
                ],
                [
                    'let',
                    [[d, i64, ['+', [shr, wdp, 3], [sar, wdo, 3]]], [s, i64, ['+', [shr, wsp, 3], [sar, wso, 3]]]],
                    [
                        'if',
                        ['or', ['<=', d, 0], ['<=', s, 0]],
                        [tailcall, "rt_ffi_copy_at_slow", dpv, dov, spv, sov, nv]
                    ],
                    [
                        'let',
                        [[n, i64, [shr, wn, 3]]],
                        ['if', ['==', n, 0], [ret, ['fix-word', 0]]],
                        [
                            'if',
                            ['u<=', n, 16],
                            [
                                'let',
                                [[dp, ptr, ['i64->ptr', d]], [sp, ptr, ['i64->ptr', s]]],
                                [
                                    'if',
                                    ['u<=', n, 8],
                                    [
                                        'if',
                                        ['u>=', n, 4],
                                        [
                                            'let',
                                            [[a0, i32, [load, i32, sp, 0]], [a1, i32, [load, i32, sp, ['-', n, 4]]]],
                                            [store, i32, dp, 0, a0],
                                            [store, i32, dp, ['-', n, 4], a1],
                                            [ret, ['fix-word', [shl, n, 3]]]
                                        ],
                                        [
                                            'if',
                                            ['u>=', n, 2],
                                            [
                                                'let',
                                                [[a0, i16, [load, i16, sp, 0]], [a1, i16, [load, i16, sp, ['-', n, 2]]]],
                                                [store, i16, dp, 0, a0],
                                                [store, i16, dp, ['-', n, 2], a1],
                                                [ret, ['fix-word', [shl, n, 3]]]
                                            ],
                                            [progn, [store, i8, dp, 0, [load, i8, sp, 0]], [ret, ['fix-word', 8]]]
                                        ]
                                    ]
                                ],
                                [
                                    'let',
                                    [[b0, i64, [load, i64, sp, 0]], [b1, i64, [load, i64, sp, ['-', n, 8]]]],
                                    [store, i64, dp, 0, b0],
                                    [store, i64, dp, ['-', n, 8], b1],
                                    [ret, ['fix-word', [shl, n, 3]]]
                                ]
                            ]
                        ],
                        [tailcall, "rt_ffi_memcpy_raw", d, s, n]
                    ]
                ]
            ]
        ]
    ].

%% Public export assembling FFI scan routines (eagerly expanded).
xa_air_rt_pal_ffi_scan_routines() ->
    xa_air_rt_pal_ffi_scan_with(
        xa_air_rt_pal_ffi_expand(xa_air_rt_pal_ffi_scan_head_raw()),
        xa_air_rt_w1n_expand_list(
            xa_air_rt_pal_ffi_expand(xa_air_rt_pal_ffi_scan_tail_raw()),
            nil,
            xa_air_rt_w1n_stmpl(),
            nil
        )
    ).

%% Lazy FFI scan routines deferring both pal-ffi-expand and $x* expansion until reachable.
xa_air_rt_pal_ffi_scan_routines_lazy() ->
    xa_air_rt_pal_ffi_scan_with(
        xa_air_rt_w1n_lazy_list(xa_air_rt_pal_ffi_scan_head_raw(), ffi, nil, nil),
        xa_air_rt_w1n_lazy_list(xa_air_rt_pal_ffi_scan_tail_raw(), ffi, nil, nil)
    ).

%% Alien semantics helpers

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.


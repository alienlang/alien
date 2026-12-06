% [Alien pure view (erlang) | 17 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1d_slice_routines/0, xa_air_rt_w1d_crypto_routines/0, xa_air_rt_w1d_vec_make_routines/0, xa_air_rt_w1d_f32_dots_win/0]).

%% Part 1 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
%% `rt_slice_chk` .. `rt_b_slice_ref` (6 routines), verbatim in template order.
% local
xa_air_rt_w1d_slice_part_01() ->
    [
        [
            routine,
            "rt_slice_chk",
            [[s, val], [i, val], [j, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wi, i64, ['val->i64', i]], [wj, i64, ['val->i64', j]]],
                ['if', ['or', ['!=', ['and', wi, 7], 0], ['!=', ['and', wj, 7], 0]], [tailcall, "rt_prim_oob_val"]],
                [
                    'let*',
                    [
                        [si, i64, [sar, wi, 3]],
                        [sj, i64, [sar, wj, 3]],
                        [ws, i64, ['val->i64', s]],
                        [ts, i64, ['and', ws, 7]],
                        [slen, i64, 0]
                    ],
                    [
                        'if',
                        ['==', ts, 2],
                        ['set!', slen, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        [
                            'if',
                            ['and', ['==', ts, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', ws, 5]], 0], 248], 200]],
                            ['set!', slen, [load, i64, ['i64->ptr', ['-', ws, 5]], 24]],
                            [tailcall, "rt_w1d_err_not_str_val"]
                        ]
                    ],
                    ['if', ['or', ['<', si, 0], ['>', si, sj], ['>', sj, slen]], [tailcall, "rt_prim_oob_val"]],
                    [ret, [nil]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_slice_alloc_slow",
            [[bstr, val], [off, i64], [slen, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[p, i64, [call, "rt_alloc", 32]], [pp, ptr, ['i64->ptr', p]]],
                [store, i64, pp, 0, 8392],
                [store, val, pp, 8, bstr],
                [store, i64, pp, 16, off],
                [store, i64, pp, 24, slen],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ],
        [
            routine,
            "rt_b_slice",
            [[s, val], [start, val], ['end', val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w1, i64, ['val->i64', start]], [w2, i64, ['val->i64', 'end']]],
                ['if', ['or', ['!=', ['and', w1, 7], 0], ['!=', ['and', w2, 7], 0]], [tailcall, "rt_prim_oob_val"]],
                [
                    'let*',
                    [
                        [ws, i64, ['val->i64', s]],
                        [ts, i64, ['and', ws, 7]],
                        [bstr, val, s],
                        [off0, i64, 0],
                        [len0, i64, 0]
                    ],
                    [
                        'if',
                        ['==', ts, 2],
                        ['set!', len0, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        [
                            'if',
                            ['and', ['==', ts, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', ws, 5]], 0], 248], 200]],
                            [
                                'let',
                                [[sp, ptr, ['i64->ptr', ['-', ws, 5]]]],
                                ['set!', bstr, [load, val, sp, 8]],
                                ['set!', off0, [load, i64, sp, 16]],
                                ['set!', len0, [load, i64, sp, 24]]
                            ],
                            [tailcall, "rt_w1d_err_not_str_val"]
                        ]
                    ],
                    [
                        'let',
                        [[si, i64, [sar, w1, 3]], [ei, i64, [sar, w2, 3]]],
                        ['if', ['or', ['<', si, 0], ['>', si, ei], ['>', ei, len0]], [tailcall, "rt_prim_oob_val"]],
                        [
                            'let*',
                            [[cur, i64, ['hp-get']], [lim, i64, ['hl-get']], [nxt, i64, ['+', cur, 32]]],
                            [
                                'if',
                                ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                                [
                                    progn,
                                    ['hp-set', nxt],
                                    [
                                        'let',
                                        [[pp, ptr, ['i64->ptr', cur]]],
                                        [store, i64, pp, 0, 8392],
                                        [store, val, pp, 8, bstr],
                                        [store, i64, pp, 16, ['+', off0, si]],
                                        [store, i64, pp, 24, ['-', ei, si]],
                                        [ret, ['i64->val', ['or', cur, 5]]]
                                    ]
                                ]
                            ],
                            [tailcall, "rt_w1d_slice_alloc_slow", bstr, ['+', off0, si], ['-', ei, si]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_slicep",
            [[x, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', x]]],
                ['if', ['!=', ['and', w, 7], 5], [ret, [nil]]],
                [
                    'let',
                    [[hdr, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 0]]],
                    [ret, ['if', ['==', ['and', hdr, 248], 200], [true], [nil]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_slice_len",
            [[sl, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', sl]]],
                ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_slice_val"]],
                [
                    'let',
                    [[sp, ptr, ['i64->ptr', ['-', w, 5]]]],
                    ['if', ['!=', ['and', [load, i64, sp, 0], 248], 200], [tailcall, "rt_w1d_err_not_slice_val"]],
                    [ret, ['fix-word', [shl, [load, i64, sp, 24], 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_slice_ref",
            [[sl, val], [idx, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', sl]], [wi, i64, ['val->i64', idx]]],
                ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_slice_val"]],
                [
                    'let',
                    [[sp, ptr, ['i64->ptr', ['-', w, 5]]]],
                    ['if', ['!=', ['and', [load, i64, sp, 0], 248], 200], [tailcall, "rt_w1d_err_not_slice_val"]],
                    ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let*',
                        [[slen, i64, [load, i64, sp, 24]], [i, i64, [sar, wi, 3]]],
                        [
                            'if',
                            ['u>=', i, slen],
                            [
                                progn,
                                ['if', ['<', i, 0], ['set!', i, ['+', i, slen]]],
                                ['if', ['u>=', i, slen], [tailcall, "rt_prim_oob_val"]]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [bstr, val, [load, val, sp, 8]],
                                [off, i64, [load, i64, sp, 16]],
                                [b, i8, [load, i8, ['i64->ptr', ['val->i64', bstr]], ['+', ['+', 14, off], i]]]
                            ],
                            [ret, ['fix-word', [shl, [zext, i64, b], 3]]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Part 2 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
%% `rt_b_slice_eq` .. `rt_b_slice_to_symbol` (5 routines), verbatim in template order.
% local
xa_air_rt_w1d_slice_part_02() ->
    [
        [
            routine,
            "rt_b_slice_eq",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w1d_slice_eq_full", a, b]],
                [
                    'if',
                    ['==', ['and', wa, 7], 2],
                    [
                        progn,
                        [
                            'if',
                            ['==', ['and', wb, 7], 2],
                            [
                                tailcall,
                                "rt_w1d_eq_bytes_val",
                                ['+', wa, 14],
                                [load, i64, ['i64->ptr', ['-', wa, 2]], 8],
                                ['+', wb, 14],
                                [load, i64, ['i64->ptr', ['-', wb, 2]], 8]
                            ]
                        ],
                        [
                            'if',
                            [
                                'or',
                                ['!=', ['and', wb, 7], 5],
                                ['!=', ['and', [load, i64, ['i64->ptr', ['-', wb, 5]], 0], 248], 200]
                            ],
                            [tailcall, "rt_w1d_slice_eq_full", a, b]
                        ],
                        [
                            'let',
                            [[spb, ptr, ['i64->ptr', ['-', wb, 5]]]],
                            [
                                tailcall,
                                "rt_w1d_eq_bytes_val",
                                ['+', wa, 14],
                                [load, i64, ['i64->ptr', ['-', wa, 2]], 8],
                                ['+', ['+', ['val->i64', [load, val, spb, 8]], 14], [load, i64, spb, 16]],
                                [load, i64, spb, 24]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wa, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', wa, 5]], 0], 248], 200]
                    ],
                    [tailcall, "rt_w1d_slice_eq_full", a, b]
                ],
                [
                    'let*',
                    [
                        [spa, ptr, ['i64->ptr', ['-', wa, 5]]],
                        [pa, i64, ['+', ['+', ['val->i64', [load, val, spa, 8]], 14], [load, i64, spa, 16]]],
                        [la, i64, [load, i64, spa, 24]]
                    ],
                    [
                        'if',
                        ['==', ['and', wb, 7], 2],
                        [tailcall, "rt_w1d_eq_bytes_val", pa, la, ['+', wb, 14], [load, i64, ['i64->ptr', ['-', wb, 2]], 8]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['!=', ['and', wb, 7], 5],
                            ['!=', ['and', [load, i64, ['i64->ptr', ['-', wb, 5]], 0], 248], 200]
                        ],
                        [tailcall, "rt_w1d_slice_eq_full", a, b]
                    ],
                    [
                        'let',
                        [[spb, ptr, ['i64->ptr', ['-', wb, 5]]]],
                        [
                            tailcall,
                            "rt_w1d_eq_bytes_val",
                            pa,
                            la,
                            ['+', ['+', ['val->i64', [load, val, spb, 8]], 14], [load, i64, spb, 16]],
                            [load, i64, spb, 24]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_slice_eq_full",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [wa, i64, ['val->i64', a]],
                    [wb, i64, ['val->i64', b]],
                    [ta, i64, ['and', wa, 7]],
                    [tb, i64, ['and', wb, 7]],
                    [ba, i64, 0],
                    [la, i64, 0],
                    [bb, i64, 0],
                    [lb, i64, 0]
                ],
                [
                    'if',
                    ['==', ta, 2],
                    [
                        progn,
                        ['set!', la, [load, i64, ['i64->ptr', ['-', wa, 2]], 8]],
                        ['set!', ba, ['+', ['-', wa, 2], 16]]
                    ],
                    [
                        'if',
                        ['and', ['==', ta, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', wa, 5]], 0], 248], 200]],
                        [
                            'let*',
                            [[sp, ptr, ['i64->ptr', ['-', wa, 5]]], [bs, val, [load, val, sp, 8]]],
                            ['set!', la, [load, i64, sp, 24]],
                            ['set!', ba, ['+', ['+', ['-', ['val->i64', bs], 2], 16], [load, i64, sp, 16]]]
                        ],
                        [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                    ]
                ],
                [
                    'if',
                    ['==', tb, 2],
                    [
                        progn,
                        ['set!', lb, [load, i64, ['i64->ptr', ['-', wb, 2]], 8]],
                        ['set!', bb, ['+', ['-', wb, 2], 16]]
                    ],
                    [
                        'if',
                        ['and', ['==', tb, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', wb, 5]], 0], 248], 200]],
                        [
                            'let*',
                            [[sp, ptr, ['i64->ptr', ['-', wb, 5]]], [bs, val, [load, val, sp, 8]]],
                            ['set!', lb, [load, i64, sp, 24]],
                            ['set!', bb, ['+', ['+', ['-', ['val->i64', bs], 2], 16], [load, i64, sp, 16]]]
                        ],
                        [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                    ]
                ],
                ['if', ['!=', la, lb], [ret, [nil]]],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, la, 6]]]],
                ['if', ['==', ba, bb], [ret, [true]]],
                [ret, ['if', ['!=', [call, "rt_w1d_eq_bytes_raw", ba, la, bb, lb], 0], [true], [nil]]]
            ]
        ],
        [
            routine,
            "rt_b_slice_to_string",
            [[sl, val]],
            '->',
            [val],
            [
                'let',
                [[w, i64, ['val->i64', sl]]],
                ['if', ['!=', ['and', w, 7], 5], [progn, ['call-void', "rt_err_not_slice"], [ret, [nil]]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 200],
                    [progn, ['call-void', "rt_err_not_slice"], [ret, [nil]]]
                ],
                [
                    'let',
                    [[slen, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 24]]],
                    ['if', ['<=', slen, 0], [ret, [data, "rt_d_empty"]]],
                    [
                        'if',
                        ['==', slen, 1],
                        [
                            'let*',
                            [
                                [sp, ptr, ['i64->ptr', ['-', w, 5]]],
                                [bstr, val, [load, val, sp, 8]],
                                [off, i64, [load, i64, sp, 16]],
                                [b, i64, [zext, i64, [load, i8, ['i64->ptr', ['+', ['-', ['val->i64', bstr], 2], 16]], off]]],
                                [tbl, i64, ['val->i64', [data, "rt_d_byte_strs"]]]
                            ],
                            [ret, ['i64->val', ['or', ['+', tbl, ['*', b, 24]], 2]]]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc_any", slen]],
                            [oo, i64, ['-', ['val->i64', out], 2]],
                            [sp, ptr, ['i64->ptr', ['-', ['val->i64', sl], 5]]],
                            [bstr, val, [load, val, sp, 8]],
                            [off, i64, [load, i64, sp, 16]],
                            [src, i64, ['+', ['+', ['-', ['val->i64', bstr], 2], 16], off]]
                        ],
                        [memcpy, ['i64->ptr', ['+', oo, 16]], ['i64->ptr', src], slen],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_slice_to_symbol_long",
            [[sl, val]],
            '->',
            [val],
            ['let', [[s, val, [call, "rt_b_slice_to_string", sl]]], [tailcall, "rt_b_string_to_symbol", s]]
        ],
        [
            routine,
            "rt_b_slice_to_symbol",
            [[sl, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', sl]]],
                ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_slice_val"]],
                [
                    'let',
                    [[sp, ptr, ['i64->ptr', ['-', w, 5]]]],
                    ['if', ['!=', ['and', [load, i64, sp, 0], 248], 200], [tailcall, "rt_w1d_err_not_slice_val"]],
                    [
                        'let',
                        [[slen, i64, [load, i64, sp, 24]]],
                        [
                            'if',
                            ['<=', slen, 512],
                            [
                                'let*',
                                [
                                    [bstr, val, [load, val, sp, 8]],
                                    [off, i64, [load, i64, sp, 16]],
                                    [src, i64, ['+', ['+', ['-', ['val->i64', bstr], 2], 16], off]]
                                ],
                                [tailcall, "rt_intern_buf_ptr", src, slen]
                            ],
                            [tailcall, "rt_w1d_slice_to_symbol_long", sl]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Part 3 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
%% `rt_str_range_eq` .. `rt_str_range_to_sym` (4 routines), verbatim in template order.
% local
xa_air_rt_w1d_slice_part_03() ->
    [
        [
            routine,
            "rt_str_range_eq",
            [[s, val], [i, val], [j, val], [other, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wi, i64, ['val->i64', i]], [wj, i64, ['val->i64', j]]],
                ['if', ['or', ['!=', ['and', wi, 7], 0], ['!=', ['and', wj, 7], 0]], [tailcall, "rt_prim_oob_val"]],
                [
                    'let*',
                    [
                        [si, i64, [sar, wi, 3]],
                        [sj, i64, [sar, wj, 3]],
                        [ws, i64, ['val->i64', s]],
                        [ts, i64, ['and', ws, 7]],
                        [ba, i64, 0],
                        [slen, i64, 0]
                    ],
                    [
                        'if',
                        ['==', ts, 2],
                        [
                            progn,
                            ['set!', slen, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                            ['set!', ba, ['+', ['-', ws, 2], 16]]
                        ],
                        [
                            'if',
                            ['and', ['==', ts, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', ws, 5]], 0], 248], 200]],
                            [
                                'let*',
                                [[sp, ptr, ['i64->ptr', ['-', ws, 5]]], [bstr, val, [load, val, sp, 8]]],
                                ['set!', slen, [load, i64, sp, 24]],
                                ['set!', ba, ['+', ['+', ['-', ['val->i64', bstr], 2], 16], [load, i64, sp, 16]]]
                            ],
                            [tailcall, "rt_w1d_err_not_str_val"]
                        ]
                    ],
                    ['if', ['or', ['<', si, 0], ['>', si, sj], ['>', sj, slen]], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let*',
                        [[wo, i64, ['val->i64', other]], [to, i64, ['and', wo, 7]], [bb, i64, 0], [lb, i64, 0]],
                        [
                            'if',
                            ['==', to, 2],
                            [
                                progn,
                                ['set!', lb, [load, i64, ['i64->ptr', ['-', wo, 2]], 8]],
                                ['set!', bb, ['+', ['-', wo, 2], 16]]
                            ],
                            [
                                'if',
                                ['and', ['==', to, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', wo, 5]], 0], 248], 200]],
                                [
                                    'let*',
                                    [[sp2, ptr, ['i64->ptr', ['-', wo, 5]]], [bstr2, val, [load, val, sp2, 8]]],
                                    ['set!', lb, [load, i64, sp2, 24]],
                                    ['set!', bb, ['+', ['+', ['-', ['val->i64', bstr2], 2], 16], [load, i64, sp2, 16]]]
                                ],
                                [tailcall, "rt_w1d_err_not_str_val"]
                            ]
                        ],
                        [
                            'let',
                            [[rlen, i64, ['-', sj, si]]],
                            ['if', ['!=', rlen, lb], [ret, [nil]]],
                            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, rlen, 6]]]],
                            [
                                'let',
                                [[pa, i64, ['+', ba, si]]],
                                ['if', ['==', pa, bb], [ret, [true]]],
                                [
                                    'if',
                                    ['<', rlen, 16],
                                    [
                                        'let',
                                        [[a, ptr, ['i64->ptr', pa]], [b, ptr, ['i64->ptr', bb]]],
                                        [
                                            'if',
                                            ['>=', rlen, 8],
                                            [
                                                ret,
                                                [
                                                    'if',
                                                    [
                                                        'and',
                                                        ['==', [load, i64, a, 0], [load, i64, b, 0]],
                                                        ['==', [load, i64, a, ['-', rlen, 8]], [load, i64, b, ['-', rlen, 8]]]
                                                    ],
                                                    [true],
                                                    [nil]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['>=', rlen, 4],
                                            [
                                                ret,
                                                [
                                                    'if',
                                                    [
                                                        'and',
                                                        ['==', [zext, i64, [load, i32, a, 0]], [zext, i64, [load, i32, b, 0]]],
                                                        ['==', [zext, i64, [load, i32, a, ['-', rlen, 4]]], [zext, i64, [load, i32, b, ['-', rlen, 4]]]]
                                                    ],
                                                    [true],
                                                    [nil]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['>=', rlen, 2],
                                            [
                                                ret,
                                                [
                                                    'if',
                                                    [
                                                        'and',
                                                        ['==', [zext, i64, [load, i16, a, 0]], [zext, i64, [load, i16, b, 0]]],
                                                        ['==', [zext, i64, [load, i16, a, ['-', rlen, 2]]], [zext, i64, [load, i16, b, ['-', rlen, 2]]]]
                                                    ],
                                                    [true],
                                                    [nil]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['==', rlen, 1],
                                            [ret, ['if', ['==', [zext, i64, [load, i8, a, 0]], [zext, i64, [load, i8, b, 0]]], [true], [nil]]]
                                        ],
                                        [ret, [true]]
                                    ]
                                ],
                                [ret, ['if', ['!=', [call, "rt_w1d_eq_bytes_raw", pa, rlen, bb, lb], 0], [true], [nil]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_str_range_to_str",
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
                        ['if', ['==', rlen, 0], [ret, [data, "rt_d_empty"]]],
                        [
                            'let*',
                            [
                                [out, val, [call, "rt_str_alloc_any", rlen]],
                                [oo, i64, ['-', ['val->i64', out], 2]],
                                [src, i64, 0]
                            ],
                            [
                                'if',
                                ['==', is_slice, 0],
                                ['set!', src, ['+', ['-', ['val->i64', s], 2], ['+', 16, si]]],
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
                            [memcpy, ['i64->ptr', ['+', oo, 16]], ['i64->ptr', src], rlen],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_str_range_to_sym_long",
            [[s, val], [i, val], [j, val]],
            '->',
            [val],
            [
                'let',
                [[tmp, val, [call, "rt_str_range_to_str", s, i, j]]],
                [tailcall, "rt_b_string_to_symbol", tmp]
            ]
        ],
        [
            routine,
            "rt_str_range_to_sym",
            [[s, val], [i, val], [j, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wi, i64, ['val->i64', i]], [wj, i64, ['val->i64', j]]],
                ['if', ['or', ['!=', ['and', wi, 7], 0], ['!=', ['and', wj, 7], 0]], [tailcall, "rt_prim_oob_val"]],
                [
                    'let*',
                    [
                        [si, i64, [sar, wi, 3]],
                        [sj, i64, [sar, wj, 3]],
                        [ws, i64, ['val->i64', s]],
                        [ts, i64, ['and', ws, 7]]
                    ],
                    [
                        'if',
                        ['==', ts, 2],
                        [
                            'let',
                            [[slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                            ['if', ['or', ['<', si, 0], ['>', si, sj], ['>', sj, slen]], [tailcall, "rt_prim_oob_val"]],
                            [
                                'let',
                                [[rlen, i64, ['-', sj, si]]],
                                [
                                    'if',
                                    ['<=', rlen, 512],
                                    [tailcall, "rt_intern_buf_ptr", ['+', ['+', ws, 14], si], rlen],
                                    [tailcall, "rt_w1d_str_range_to_sym_long", s, i, j]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['and', ['==', ts, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', ws, 5]], 0], 248], 200]],
                        [
                            'let*',
                            [[sp, ptr, ['i64->ptr', ['-', ws, 5]]], [slen, i64, [load, i64, sp, 24]]],
                            ['if', ['or', ['<', si, 0], ['>', si, sj], ['>', sj, slen]], [tailcall, "rt_prim_oob_val"]],
                            [
                                'let',
                                [[rlen, i64, ['-', sj, si]]],
                                [
                                    'if',
                                    ['<=', rlen, 512],
                                    [
                                        'let*',
                                        [[bstr, val, [load, val, sp, 8]], [off, i64, [load, i64, sp, 16]]],
                                        [
                                            tailcall,
                                            "rt_intern_buf_ptr",
                                            ['+', ['+', ['-', ['val->i64', bstr], 2], ['+', 16, off]], si],
                                            rlen
                                        ]
                                    ],
                                    [tailcall, "rt_w1d_str_range_to_sym_long", s, i, j]
                                ]
                            ]
                        ]
                    ],
                    [tailcall, "rt_w1d_err_not_str_val"]
                ]
            ]
        ]
    ].

%% Part 4 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
%% `rt_b_string_eq_at` .. `rt_w1d_eq_bytes_val` (2 routines), verbatim in template order.
% local
xa_air_rt_w1d_slice_part_04() ->
    [
        [
            routine,
            "rt_b_string_eq_at",
            [[s, val], [idx, val], [sub, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [wsub, i64, ['val->i64', sub]], [wi, i64, ['val->i64', idx]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', ['xor', ws, 2], ['xor', wsub, 2]], wi], 7], 0],
                        ['==', ['tc-load', sandbox], 2]
                    ],
                    [tailcall, "rt_w1d_string_eq_at_full", s, idx, sub]
                ],
                [
                    'let*',
                    [
                        [i, i64, [sar, wi, 3]],
                        [slen, i64, [load, i64, ['i64->ptr', ws], 6]],
                        [n, i64, [load, i64, ['i64->ptr', wsub], 6]]
                    ],
                    ['if', ['or', ['<', slen, n], ['u>', i, ['-', slen, n]]], [ret, [nil]]],
                    [
                        'let',
                        [[a, ptr, ['i64->ptr', ['+', ws, ['+', i, 14]]]], [b, ptr, ['i64->ptr', ['+', wsub, 14]]]],
                        [
                            'if',
                            ['<', n, 16],
                            [
                                progn,
                                [
                                    'if',
                                    ['>=', n, 8],
                                    [
                                        ret,
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['==', [load, i64, a, 0], [load, i64, b, 0]],
                                                ['==', [load, i64, a, ['-', n, 8]], [load, i64, b, ['-', n, 8]]]
                                            ],
                                            [true],
                                            [nil]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['>=', n, 4],
                                    [
                                        ret,
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['==', [zext, i64, [load, i32, a, 0]], [zext, i64, [load, i32, b, 0]]],
                                                ['==', [zext, i64, [load, i32, a, ['-', n, 4]]], [zext, i64, [load, i32, b, ['-', n, 4]]]]
                                            ],
                                            [true],
                                            [nil]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['>=', n, 2],
                                    [
                                        ret,
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['==', [zext, i64, [load, i16, a, 0]], [zext, i64, [load, i16, b, 0]]],
                                                ['==', [zext, i64, [load, i16, a, ['-', n, 2]]], [zext, i64, [load, i16, b, ['-', n, 2]]]]
                                            ],
                                            [true],
                                            [nil]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', n, 1],
                                    [ret, ['if', ['==', [zext, i64, [load, i8, a, 0]], [zext, i64, [load, i8, b, 0]]], [true], [nil]]]
                                ],
                                [ret, [true]]
                            ]
                        ],
                        [
                            impl,
                            [
                                'x86-64',
                                [
                                    'let',
                                    [[k, i64, [shr, ['-', n, 1], 4]]],
                                    [
                                        'if',
                                        [
                                            '!=',
                                            [vmask, [veq, [vload, [vec, i8, 16], a, ['-', n, 16]], [vload, [vec, i8, 16], b, ['-', n, 16]]]],
                                            65535
                                        ],
                                        [ret, [nil]]
                                    ],
                                    [
                                        while,
                                        ['>', k, 0],
                                        [
                                            'if',
                                            ['!=', [vmask, [veq, [vload, [vec, i8, 16], a, 0], [vload, [vec, i8, 16], b, 0]]], 65535],
                                            [ret, [nil]]
                                        ],
                                        ['set!', a, ['ptr+', a, 16]],
                                        ['set!', b, ['ptr+', b, 16]],
                                        ['set!', k, ['-', k, 1]]
                                    ],
                                    [ret, [true]]
                                ]
                            ],
                            [
                                aarch64,
                                [
                                    'let',
                                    [[k, i64, [shr, ['-', n, 1], 4]]],
                                    [
                                        'if',
                                        [
                                            '==',
                                            [vred, max, [veq, [vload, [vec, i8, 16], a, ['-', n, 16]], [vload, [vec, i8, 16], b, ['-', n, 16]]]],
                                            0
                                        ],
                                        [ret, [nil]]
                                    ],
                                    [
                                        while,
                                        ['>', k, 0],
                                        [
                                            'if',
                                            ['==', [vred, max, [veq, [vload, [vec, i8, 16], a, 0], [vload, [vec, i8, 16], b, 0]]], 0],
                                            [ret, [nil]]
                                        ],
                                        ['set!', a, ['ptr+', a, 16]],
                                        ['set!', b, ['ptr+', b, 16]],
                                        ['set!', k, ['-', k, 1]]
                                    ],
                                    [ret, [true]]
                                ]
                            ]
                        ],
                        [tailcall, "rt_w1d_eq_bytes_val", ['+', ws, ['+', i, 14]], n, ['+', wsub, 14], n]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_eq_bytes_val",
            [[pa, i64], [n, i64], [pb, i64], [lb, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                impl,
                [
                    'x86-64',
                    ['if', ['!=', n, lb], [ret, [nil]]],
                    ['if', ['==', pa, pb], [ret, [true]]],
                    [
                        'if',
                        ['>=', n, 16],
                        [
                            'let',
                            [[a, ptr, ['i64->ptr', pa]], [b, ptr, ['i64->ptr', pb]], [k, i64, [shr, ['-', n, 1], 4]]],
                            [
                                'if',
                                [
                                    '!=',
                                    [vmask, [veq, [vload, [vec, i8, 16], a, ['-', n, 16]], [vload, [vec, i8, 16], b, ['-', n, 16]]]],
                                    65535
                                ],
                                [ret, [nil]]
                            ],
                            [
                                while,
                                ['>', k, 0],
                                [
                                    'if',
                                    ['!=', [vmask, [veq, [vload, [vec, i8, 16], a, 0], [vload, [vec, i8, 16], b, 0]]], 65535],
                                    [ret, [nil]]
                                ],
                                ['set!', a, ['ptr+', a, 16]],
                                ['set!', b, ['ptr+', b, 16]],
                                ['set!', k, ['-', k, 1]]
                            ],
                            [ret, [true]]
                        ]
                    ],
                    [
                        'let',
                        [[a, ptr, ['i64->ptr', pa]], [b, ptr, ['i64->ptr', pb]]],
                        [
                            'if',
                            ['>=', n, 8],
                            [
                                ret,
                                [
                                    'if',
                                    [
                                        'and',
                                        ['==', [load, i64, a, 0], [load, i64, b, 0]],
                                        ['==', [load, i64, a, ['-', n, 8]], [load, i64, b, ['-', n, 8]]]
                                    ],
                                    [true],
                                    [nil]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['>=', n, 4],
                            [
                                ret,
                                [
                                    'if',
                                    [
                                        'and',
                                        ['==', [zext, i64, [load, i32, a, 0]], [zext, i64, [load, i32, b, 0]]],
                                        ['==', [zext, i64, [load, i32, a, ['-', n, 4]]], [zext, i64, [load, i32, b, ['-', n, 4]]]]
                                    ],
                                    [true],
                                    [nil]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['>=', n, 2],
                            [
                                ret,
                                [
                                    'if',
                                    [
                                        'and',
                                        ['==', [zext, i64, [load, i16, a, 0]], [zext, i64, [load, i16, b, 0]]],
                                        ['==', [zext, i64, [load, i16, a, ['-', n, 2]]], [zext, i64, [load, i16, b, ['-', n, 2]]]]
                                    ],
                                    [true],
                                    [nil]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['==', n, 1],
                            [ret, ['if', ['==', [zext, i64, [load, i8, a, 0]], [zext, i64, [load, i8, b, 0]]], [true], [nil]]]
                        ],
                        [ret, [true]]
                    ]
                ],
                [
                    aarch64,
                    ['if', ['!=', n, lb], [ret, [nil]]],
                    ['if', ['==', pa, pb], [ret, [true]]],
                    [
                        'if',
                        ['>=', n, 16],
                        [
                            'let',
                            [[a, ptr, ['i64->ptr', pa]], [b, ptr, ['i64->ptr', pb]], [k, i64, [shr, ['-', n, 1], 4]]],
                            [
                                'if',
                                [
                                    '==',
                                    [vred, max, [veq, [vload, [vec, i8, 16], a, ['-', n, 16]], [vload, [vec, i8, 16], b, ['-', n, 16]]]],
                                    0
                                ],
                                [ret, [nil]]
                            ],
                            [
                                while,
                                ['>', k, 0],
                                [
                                    'if',
                                    ['==', [vred, max, [veq, [vload, [vec, i8, 16], a, 0], [vload, [vec, i8, 16], b, 0]]], 0],
                                    [ret, [nil]]
                                ],
                                ['set!', a, ['ptr+', a, 16]],
                                ['set!', b, ['ptr+', b, 16]],
                                ['set!', k, ['-', k, 1]]
                            ],
                            [ret, [true]]
                        ]
                    ],
                    [
                        'let',
                        [[a, ptr, ['i64->ptr', pa]], [b, ptr, ['i64->ptr', pb]]],
                        [
                            'if',
                            ['>=', n, 8],
                            [
                                ret,
                                [
                                    'if',
                                    [
                                        'and',
                                        ['==', [load, i64, a, 0], [load, i64, b, 0]],
                                        ['==', [load, i64, a, ['-', n, 8]], [load, i64, b, ['-', n, 8]]]
                                    ],
                                    [true],
                                    [nil]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['>=', n, 4],
                            [
                                ret,
                                [
                                    'if',
                                    [
                                        'and',
                                        ['==', [zext, i64, [load, i32, a, 0]], [zext, i64, [load, i32, b, 0]]],
                                        ['==', [zext, i64, [load, i32, a, ['-', n, 4]]], [zext, i64, [load, i32, b, ['-', n, 4]]]]
                                    ],
                                    [true],
                                    [nil]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['>=', n, 2],
                            [
                                ret,
                                [
                                    'if',
                                    [
                                        'and',
                                        ['==', [zext, i64, [load, i16, a, 0]], [zext, i64, [load, i16, b, 0]]],
                                        ['==', [zext, i64, [load, i16, a, ['-', n, 2]]], [zext, i64, [load, i16, b, ['-', n, 2]]]]
                                    ],
                                    [true],
                                    [nil]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['==', n, 1],
                            [ret, ['if', ['==', [zext, i64, [load, i8, a, 0]], [zext, i64, [load, i8, b, 0]]], [true], [nil]]]
                        ],
                        [ret, [true]]
                    ]
                ],
                [portable, [ret, ['if', ['!=', [call, "rt_w1d_eq_bytes_raw", pa, n, pb, lb], 0], [true], [nil]]]]
            ]
        ]
    ].

%% Part 5 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
%% `rt_w1d_string_eq_at_full` .. `rt_w1d_sfind_verify_resume` (4 routines), verbatim in template order.
% local
xa_air_rt_w1d_slice_part_05() ->
    [
        [
            routine,
            "rt_w1d_string_eq_at_full",
            [[s, val], [idx, val], [sub, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [wsub, i64, ['val->i64', sub]], [wi, i64, ['val->i64', idx]]],
                [
                    'if',
                    ['or', ['!=', ['and', ws, 7], 2], ['!=', ['and', wsub, 7], 2]],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    'let',
                    [[ti, i64, ['and', wi, 7]]],
                    ['if', ['==', ti, 6], [ret, [nil]]],
                    ['if', ['!=', ti, 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]]
                ],
                [
                    'let*',
                    [
                        [i, i64, [sar, wi, 3]],
                        [slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        [sublen, i64, [load, i64, ['i64->ptr', ['-', wsub, 2]], 8]]
                    ],
                    ['if', ['or', ['<', i, 0], ['>', ['+', i, sublen], slen]], [ret, [nil]]],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, sublen, 6]]]
                    ],
                    [
                        ret,
                        [
                            'if',
                            [
                                '!=',
                                [
                                    call,
                                    "rt_w1d_eq_bytes_raw",
                                    ['+', ['+', ['-', ws, 2], 16], i],
                                    sublen,
                                    ['+', ['-', wsub, 2], 16],
                                    sublen
                                ],
                                0
                            ],
                            [true],
                            [nil]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_string_find_sb",
            [[hay, val], [needle, val], [start, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [wh, i64, ['val->i64', hay]],
                    [wn, i64, ['val->i64', needle]],
                    [hlen, i64, [load, i64, ['i64->ptr', wh], 6]],
                    [nlen, i64, [load, i64, ['i64->ptr', wn], 6]],
                    [si, i64, [sar, ['val->i64', start], 3]]
                ],
                ['if', ['<', si, 0], ['set!', si, 0]],
                [
                    'if',
                    ['==', nlen, 0],
                    [
                        progn,
                        ['call-void', "rt_w1d_sb_charge", 1],
                        [ret, ['if', ['>', si, hlen], ['i64->val', -8], ['fix-word', [shl, si, 3]]]]
                    ]
                ],
                [
                    'let',
                    [[lim, i64, ['-', hlen, nlen]]],
                    ['if', ['>', si, lim], [progn, ['call-void', "rt_w1d_sb_charge", 1], [ret, ['i64->val', -8]]]],
                    [
                        'let',
                        [[c0, i64, [zext, i64, [load, i8, ['i64->ptr', wn], 14]]], [pos, i64, si]],
                        ['call-void', "rt_w1d_sb_charge", 1],
                        [
                            while,
                            ['<=', pos, lim],
                            [
                                'let',
                                [[hp1, ptr, ['i64->ptr', ['+', ['val->i64', hay], 14]]]],
                                [
                                    'if',
                                    ['!=', [zext, i64, [load, i8, hp1, pos]], c0],
                                    [
                                        progn,
                                        ['set!', pos, ['+', pos, 1]],
                                        ['if', ['==', ['and', pos, 63], 0], ['call-void', "rt_w1d_sb_charge", 1]]
                                    ],
                                    [
                                        'let',
                                        [[k, i64, 1], [ok, i64, 1]],
                                        [
                                            while,
                                            ['<', k, nlen],
                                            ['if', ['==', ['and', k, 63], 0], ['call-void', "rt_w1d_sb_charge", 1]],
                                            [
                                                'let',
                                                [
                                                    [hp2, ptr, ['i64->ptr', ['+', ['val->i64', hay], 14]]],
                                                    [np2, ptr, ['i64->ptr', ['+', ['val->i64', needle], 14]]]
                                                ],
                                                [
                                                    'if',
                                                    ['!=', [zext, i64, [load, i8, hp2, ['+', pos, k]]], [zext, i64, [load, i8, np2, k]]],
                                                    [progn, ['set!', ok, 0], [break]]
                                                ]
                                            ],
                                            ['set!', k, ['+', k, 1]]
                                        ],
                                        ['if', ['!=', ok, 0], [ret, ['fix-word', [shl, pos, 3]]]],
                                        ['call-void', "rt_w1d_sb_charge", 1],
                                        ['set!', pos, ['+', pos, 1]]
                                    ]
                                ]
                            ]
                        ],
                        [ret, ['i64->val', -8]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_sfind_tail",
            [[hp, ptr], [np, ptr], [si, i64], [lim, i64], [nlen, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [last_idx, i64, ['-', nlen, 1]],
                    [c0, i64, [zext, i64, [load, i8, np, 0]]],
                    [clast, i64, [zext, i64, [load, i8, np, last_idx]]],
                    [pos, i64, si]
                ],
                [
                    while,
                    ['<=', pos, lim],
                    [
                        'if',
                        [
                            'and',
                            ['==', [zext, i64, [load, i8, hp, pos]], c0],
                            ['==', [zext, i64, [load, i8, hp, ['+', pos, last_idx]]], clast]
                        ],
                        [
                            'let',
                            [[k, i64, 1], [ok, i64, 1]],
                            [
                                while,
                                ['<=', ['+', k, 8], last_idx],
                                [
                                    'if',
                                    ['!=', [load, i64, hp, ['+', pos, k]], [load, i64, np, k]],
                                    [progn, ['set!', ok, 0], [break]]
                                ],
                                ['set!', k, ['+', k, 8]]
                            ],
                            [
                                'if',
                                ['and', ['!=', ok, 0], ['<=', ['+', k, 4], last_idx]],
                                [
                                    'if',
                                    ['!=', [zext, i64, [load, i32, hp, ['+', pos, k]]], [zext, i64, [load, i32, np, k]]],
                                    ['set!', ok, 0],
                                    ['set!', k, ['+', k, 4]]
                                ]
                            ],
                            [
                                'if',
                                ['!=', ok, 0],
                                [
                                    while,
                                    ['<', k, last_idx],
                                    [
                                        'if',
                                        ['!=', [zext, i64, [load, i8, hp, ['+', pos, k]]], [zext, i64, [load, i8, np, k]]],
                                        [progn, ['set!', ok, 0], [break]]
                                    ],
                                    ['set!', k, ['+', k, 1]]
                                ]
                            ],
                            ['if', ['!=', ok, 0], [ret, ['fix-word', [shl, pos, 3]]]]
                        ]
                    ],
                    ['set!', pos, ['+', pos, 1]]
                ],
                [ret, ['i64->val', -8]]
            ]
        ],
        [
            routine,
            "rt_w1d_sfind_verify_resume",
            [[hp, ptr], [np, ptr], [pos, i64], [lim, i64], [nlen, i64], [m_in, i64], [step, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[last_idx, i64, ['-', nlen, 1]], [mm, i64, m_in]],
                [
                    while,
                    ['!=', mm, 0],
                    [
                        'let',
                        [[cand, ptr, ['ptr+', hp, ['+', pos, [ctz, mm]]]], [j, i64, 1]],
                        [
                            while,
                            ['and', ['<=', ['+', j, 8], last_idx], ['==', [load, i64, cand, j], [load, i64, np, j]]],
                            ['set!', j, ['+', j, 8]]
                        ],
                        [
                            'if',
                            [
                                'and',
                                ['<=', ['+', j, 4], last_idx],
                                ['==', [zext, i64, [load, i32, cand, j]], [zext, i64, [load, i32, np, j]]]
                            ],
                            ['set!', j, ['+', j, 4]]
                        ],
                        [
                            while,
                            [
                                'and',
                                ['<', j, last_idx],
                                ['==', [zext, i64, [load, i8, cand, j]], [zext, i64, [load, i8, np, j]]]
                            ],
                            ['set!', j, ['+', j, 1]]
                        ],
                        [
                            'if',
                            ['==', j, last_idx],
                            [ret, ['fix-word', [shl, ['-', ['ptr->i64', cand], ['ptr->i64', hp]], 3]]]
                        ]
                    ],
                    ['set!', mm, ['and', mm, ['-', mm, 1]]]
                ],
                [
                    'let',
                    [[nxt, i64, ['+', pos, step]]],
                    ['if', ['>', nxt, lim], [ret, ['i64->val', -8]]],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'if',
                                ['and', ['==', step, 32], ['>=', ['-', lim, nxt], 31]],
                                [tailcall, "rt_w1d_sfind_avx2", hp, np, nxt, lim, nlen]
                            ],
                            [tailcall, "rt_w1d_sfind_sse2", hp, np, nxt, lim, nlen]
                        ],
                        [aarch64, [tailcall, "rt_w1d_sfind_neon", hp, np, nxt, lim, nlen]],
                        [portable, [tailcall, "rt_w1d_sfind_tail", hp, np, nxt, lim, nlen]]
                    ]
                ]
            ]
        ]
    ].

%% Part 6 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
%% `rt_w1d_sfind_sse2` .. `rt_w1d_sfind_swar` (4 routines), verbatim in template order.
% local
xa_air_rt_w1d_slice_part_06() ->
    [
        [
            routine,
            "rt_w1d_sfind_sse2",
            [[hp, ptr], [np, ptr], [si, i64], [lim, i64], [nlen, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                impl,
                [
                    'x86-64',
                    ['if', ['<', ['-', lim, si], 15], [tailcall, "rt_w1d_sfind_tail", hp, np, si, lim, nlen]],
                    [
                        'let*',
                        [
                            [cur0, ptr, ['ptr+', hp, si]],
                            [cur1, ptr, ['ptr+', cur0, ['-', nlen, 1]]],
                            [end0, i64, ['+', ['ptr->i64', hp], ['-', lim, 15]]],
                            [vc0, [vec, i8, 16], [vbcast, [vec, i8, 16], [zext, i64, [load, i8, np, 0]]]],
                            [vcl, [vec, i8, 16], [vbcast, [vec, i8, 16], [zext, i64, [load, i8, np, ['-', nlen, 1]]]]]
                        ],
                        [
                            while,
                            ['u<=', ['ptr->i64', cur0], end0],
                            [
                                'let',
                                [
                                    [
                                        m,
                                        i64,
                                        [
                                            'and',
                                            [vmask, [veq, [vload, [vec, i8, 16], cur0, 0], vc0]],
                                            [vmask, [veq, [vload, [vec, i8, 16], cur1, 0], vcl]]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['!=', m, 0],
                                    [
                                        'let',
                                        [[pos, i64, ['-', ['ptr->i64', cur0], ['ptr->i64', hp]]]],
                                        ['if', ['==', nlen, 2], [ret, ['fix-word', [shl, ['+', pos, [ctz, m]], 3]]]],
                                        [tailcall, "rt_w1d_sfind_verify_resume", hp, np, pos, lim, nlen, m, 16]
                                    ]
                                ]
                            ],
                            ['set!', cur0, ['ptr+', cur0, 16]],
                            ['set!', cur1, ['ptr+', cur1, 16]]
                        ],
                        [
                            'let',
                            [[pos, i64, ['-', ['ptr->i64', cur0], ['ptr->i64', hp]]]],
                            ['if', ['>', pos, lim], [ret, ['i64->val', -8]]],
                            [tailcall, "rt_w1d_sfind_tail", hp, np, pos, lim, nlen]
                        ]
                    ]
                ],
                [portable, [tailcall, "rt_w1d_sfind_tail", hp, np, si, lim, nlen]]
            ]
        ],
        [
            routine,
            "rt_w1d_sfind_avx2",
            [[hp, ptr], [np, ptr], [si, i64], [lim, i64], [nlen, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                impl,
                [
                    'x86-64',
                    [
                        'let*',
                        [
                            [cur0, ptr, ['ptr+', hp, si]],
                            [cur1, ptr, ['ptr+', cur0, ['-', nlen, 1]]],
                            [end0, i64, ['+', ['ptr->i64', hp], ['-', lim, 31]]],
                            [vc0, [vec, i8, 32], [vbcast, [vec, i8, 32], [zext, i64, [load, i8, np, 0]]]],
                            [vcl, [vec, i8, 32], [vbcast, [vec, i8, 32], [zext, i64, [load, i8, np, ['-', nlen, 1]]]]]
                        ],
                        [
                            while,
                            ['u<=', ['ptr->i64', cur0], end0],
                            [
                                'let',
                                [
                                    [
                                        m,
                                        i64,
                                        [
                                            'and',
                                            [vmask, [veq, [vload, [vec, i8, 32], cur0, 0], vc0]],
                                            [vmask, [veq, [vload, [vec, i8, 32], cur1, 0], vcl]]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['!=', m, 0],
                                    [
                                        progn,
                                        [vzeroupper],
                                        [
                                            'let',
                                            [[pos, i64, ['-', ['ptr->i64', cur0], ['ptr->i64', hp]]]],
                                            ['if', ['==', nlen, 2], [ret, ['fix-word', [shl, ['+', pos, [ctz, m]], 3]]]],
                                            [tailcall, "rt_w1d_sfind_verify_resume", hp, np, pos, lim, nlen, m, 32]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', cur0, ['ptr+', cur0, 32]],
                            ['set!', cur1, ['ptr+', cur1, 32]]
                        ],
                        [vzeroupper],
                        [
                            'let',
                            [[pos, i64, ['-', ['ptr->i64', cur0], ['ptr->i64', hp]]]],
                            ['if', ['>', pos, lim], [ret, ['i64->val', -8]]],
                            [tailcall, "rt_w1d_sfind_sse2", hp, np, pos, lim, nlen]
                        ]
                    ]
                ],
                [portable, [tailcall, "rt_w1d_sfind_tail", hp, np, si, lim, nlen]]
            ]
        ],
        [
            routine,
            "rt_w1d_sfind_neon",
            [[hp, ptr], [np, ptr], [si, i64], [lim, i64], [nlen, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                impl,
                [
                    aarch64,
                    ['if', ['<', ['-', lim, si], 15], [tailcall, "rt_w1d_sfind_tail", hp, np, si, lim, nlen]],
                    [
                        'let*',
                        [
                            [cur0, ptr, ['ptr+', hp, si]],
                            [cur1, ptr, ['ptr+', cur0, ['-', nlen, 1]]],
                            [end0, i64, ['+', ['ptr->i64', hp], ['-', lim, 15]]],
                            [vc0, [vec, i8, 16], [vbcast, [vec, i8, 16], [zext, i64, [load, i8, np, 0]]]],
                            [vcl, [vec, i8, 16], [vbcast, [vec, i8, 16], [zext, i64, [load, i8, np, ['-', nlen, 1]]]]]
                        ],
                        [
                            while,
                            ['u<=', ['ptr->i64', cur0], end0],
                            [
                                'let',
                                [[e0, [vec, i8, 16], [veq, [vload, [vec, i8, 16], cur0, 0], vc0]]],
                                [
                                    'if',
                                    ['!=', [vred, min, e0], 0],
                                    [
                                        'let',
                                        [[m, i64, ['and', [vmask, e0], [vmask, [veq, [vload, [vec, i8, 16], cur1, 0], vcl]]]]],
                                        [
                                            'if',
                                            ['!=', m, 0],
                                            [
                                                'let',
                                                [[pos, i64, ['-', ['ptr->i64', cur0], ['ptr->i64', hp]]]],
                                                ['if', ['==', nlen, 2], [ret, ['fix-word', [shl, ['+', pos, [ctz, m]], 3]]]],
                                                [tailcall, "rt_w1d_sfind_verify_resume", hp, np, pos, lim, nlen, m, 16]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', cur0, ['ptr+', cur0, 16]],
                            ['set!', cur1, ['ptr+', cur1, 16]]
                        ],
                        [
                            'let',
                            [[pos, i64, ['-', ['ptr->i64', cur0], ['ptr->i64', hp]]]],
                            ['if', ['>', pos, lim], [ret, ['i64->val', -8]]],
                            [tailcall, "rt_w1d_sfind_tail", hp, np, pos, lim, nlen]
                        ]
                    ]
                ],
                [portable, [tailcall, "rt_w1d_sfind_tail", hp, np, si, lim, nlen]]
            ]
        ],
        [
            routine,
            "rt_w1d_sfind_swar",
            [[hp, ptr], [np, ptr], [si, i64], [lim, i64], [nlen, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [last_idx, i64, ['-', nlen, 1]],
                    [c0, i64, [zext, i64, [load, i8, np, 0]]],
                    [clast, i64, [zext, i64, [load, i8, np, last_idx]]],
                    [ones, i64, 72340172838076673],
                    [highs, i64, -9187201950435737472],
                    [pat0, i64, ['*', c0, ones]],
                    [patl, i64, ['*', clast, ones]],
                    [swar_lim, i64, ['-', lim, 7]],
                    [pos, i64, si]
                ],
                [
                    while,
                    ['<=', pos, swar_lim],
                    [
                        'let*',
                        [
                            [x0, i64, ['xor', [load, i64, hp, pos], pat0]],
                            [hz0, i64, ['and', ['and', ['-', x0, ones], ['xor', x0, -1]], highs]]
                        ],
                        [
                            'if',
                            ['!=', hz0, 0],
                            [
                                'let*',
                                [
                                    [x1, i64, ['xor', [load, i64, hp, ['+', pos, last_idx]], patl]],
                                    [hz, i64, ['and', hz0, ['and', ['and', ['-', x1, ones], ['xor', x1, -1]], highs]]]
                                ],
                                [
                                    while,
                                    ['!=', hz, 0],
                                    [
                                        'let*',
                                        [[off, i64, [shr, [ctz, hz], 3]], [cand, i64, ['+', pos, off]]],
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['==', [zext, i64, [load, i8, hp, cand]], c0],
                                                ['==', [zext, i64, [load, i8, hp, ['+', cand, last_idx]]], clast]
                                            ],
                                            [
                                                'let',
                                                [[ok, i64, 1], [k, i64, 1]],
                                                ['if', ['==', nlen, 2], [ret, ['fix-word', [shl, cand, 3]]]],
                                                [
                                                    while,
                                                    ['<=', ['+', k, 8], last_idx],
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
                                                        ['<', k, last_idx],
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
                                        ]
                                    ],
                                    ['set!', hz, ['and', hz, ['-', hz, 1]]]
                                ]
                            ]
                        ]
                    ],
                    ['set!', pos, ['+', pos, 8]]
                ],
                ['if', ['>', pos, lim], [ret, ['i64->val', -8]]],
                [tailcall, "rt_w1d_sfind_tail", hp, np, pos, lim, nlen]
            ]
        ]
    ].

%% Part 7 of the Group C slice/string routine bundle assembled by xa-air-rt-w1d-slice-routines:
%% `rt_w1d_string_find_dispatch` .. `rt_b_string_find` (2 routines), verbatim in template order.
% local
xa_air_rt_w1d_slice_part_07() ->
    [
        [
            routine,
            "rt_w1d_string_find_dispatch",
            [[wh, i64], [wn, i64], [si, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[hlen, i64, [load, i64, ['i64->ptr', wh], 6]], [nlen, i64, [load, i64, ['i64->ptr', wn], 6]]],
                [
                    'if',
                    ['==', nlen, 0],
                    [ret, ['if', ['>', si, hlen], ['i64->val', -8], ['fix-word', [shl, si, 3]]]]
                ],
                [
                    'if',
                    ['==', nlen, 1],
                    [
                        progn,
                        ['if', ['>=', si, hlen], [ret, ['i64->val', -8]]],
                        [
                            tailcall,
                            "rt_w1d_find_byte_words",
                            ['i64->ptr', ['+', wh, 14]],
                            si,
                            hlen,
                            [zext, i64, [load, i8, ['i64->ptr', wn], 14]]
                        ]
                    ]
                ],
                [
                    'let',
                    [[lim, i64, ['-', hlen, nlen]]],
                    ['if', ['>', si, lim], [ret, ['i64->val', -8]]],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'if',
                                [
                                    'and',
                                    ['>=', ['-', lim, si], 31],
                                    ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]
                                ],
                                [
                                    tailcall,
                                    "rt_w1d_sfind_avx2",
                                    ['i64->ptr', ['+', wh, 14]],
                                    ['i64->ptr', ['+', wn, 14]],
                                    si,
                                    lim,
                                    nlen
                                ]
                            ],
                            [
                                tailcall,
                                "rt_w1d_sfind_sse2",
                                ['i64->ptr', ['+', wh, 14]],
                                ['i64->ptr', ['+', wn, 14]],
                                si,
                                lim,
                                nlen
                            ]
                        ],
                        [
                            aarch64,
                            [
                                tailcall,
                                "rt_w1d_sfind_neon",
                                ['i64->ptr', ['+', wh, 14]],
                                ['i64->ptr', ['+', wn, 14]],
                                si,
                                lim,
                                nlen
                            ]
                        ],
                        [
                            portable,
                            [
                                tailcall,
                                "rt_w1d_sfind_swar",
                                ['i64->ptr', ['+', wh, 14]],
                                ['i64->ptr', ['+', wn, 14]],
                                si,
                                lim,
                                nlen
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_string_find",
            [[hay, val], [needle, val], [start, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wh, i64, ['val->i64', hay]], [wn, i64, ['val->i64', needle]], [ws, i64, ['val->i64', start]]],
                [
                    'if',
                    ['or', ['!=', ['and', wh, 7], 2], ['!=', ['and', wn, 7], 2]],
                    [tailcall, "rt_w1d_err_not_str_val"]
                ],
                ['if', ['!=', ['and', ws, 7], 0], [tailcall, "rt_w1d_err_not_num_val"]],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    [tailcall, "rt_w1d_string_find_sb", ['i64->val', wh], ['i64->val', wn], ['i64->val', ws]]
                ],
                [
                    'let',
                    [[si, i64, [sar, ws, 3]]],
                    ['if', ['<', si, 0], ['set!', si, 0]],
                    [tailcall, "rt_w1d_string_find_dispatch", wh, wn, si]
                ]
            ]
        ]
    ].

%% Returns Wave 1 Data zero-copy string slice routines (slice, ref, eq, conversions)
%% along with range-based string equality, search, and join utilities.
xa_air_rt_w1d_slice_routines() ->
    xa_air_rt_w1d_concat(
        [
            xa_air_rt_w1d_slice_part_01(),
            xa_air_rt_w1d_slice_part_02(),
            xa_air_rt_w1d_slice_part_03(),
            xa_air_rt_w1d_slice_part_04(),
            xa_air_rt_w1d_slice_part_05(),
            xa_air_rt_w1d_slice_part_06(),
            xa_air_rt_w1d_slice_part_07()
        ]
    ).

%% Part 1 of the Group F SHA-256/HMAC routine bundle assembled by xa-air-rt-w1d-crypto-routines:
%% `rt_w1d_sha256_block` .. `rt_w1d_sha_final` (4 routines), verbatim in template order.
% local
xa_air_rt_w1d_crypto_part_01() ->
    [
        [
            routine,
            "rt_w1d_sha256_block",
            [[st, ptr], [blk, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]], 0], 0],
                [tailcall, "rt_sha256_blocks_shani", st, blk, 1],
                [tailcall, "rt_w1d_sha256_block_scalar", st, blk]
            ]
        ],
        [
            routine,
            "rt_w1d_sha_init",
            [[st, ptr]],
            '->',
            nil,
            [attrs, noguard],
            [memcpy, st, ['i64->ptr', ['val->i64', [data, "rt_d_sha_h0"]]], 32],
            [store, i64, st, 32, 0]
        ],
        [
            routine,
            "rt_w1d_sha_update",
            [[st, ptr], [buf, i64], [n, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [tot0, i64, [load, i64, st, 32]],
                    [fill, i64, ['and', tot0, 63]],
                    [pos, i64, 0],
                    [sbuf, i64, ['+', ['ptr->i64', st], 40]]
                ],
                [store, i64, st, 32, ['+', tot0, n]],
                [
                    'if',
                    ['and', ['>', fill, 0], ['>=', ['+', fill, n], 64]],
                    [
                        'let',
                        [[need, i64, ['-', 64, fill]]],
                        [memcpy, ['i64->ptr', ['+', sbuf, fill]], ['i64->ptr', buf], need],
                        ['call-void', "rt_w1d_sha256_block", st, sbuf],
                        ['set!', pos, need],
                        ['set!', fill, 0]
                    ]
                ],
                [
                    'if',
                    ['>', n, pos],
                    [
                        'let',
                        [[rem_b, i64, [shr, ['-', n, pos], 6]]],
                        [
                            'if',
                            ['>', rem_b, 0],
                            [
                                'let',
                                [[end_p, i64, ['+', pos, [shl, rem_b, 6]]]],
                                [
                                    'if',
                                    ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]], 0], 0],
                                    [progn, ['call-void', "rt_sha256_blocks_shani", st, ['+', buf, pos], rem_b], ['set!', pos, end_p]],
                                    [
                                        while,
                                        ['<', pos, end_p],
                                        ['call-void', "rt_w1d_sha256_block_scalar", st, ['+', buf, pos]],
                                        ['set!', pos, ['+', pos, 64]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [['rem', i64, ['-', n, pos]]],
                    [
                        'if',
                        ['>', 'rem', 0],
                        [memcpy, ['i64->ptr', ['+', sbuf, fill]], ['i64->ptr', ['+', buf, pos]], 'rem']
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_sha_final",
            [[st, ptr], [out32, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [tot, i64, [load, i64, st, 32]],
                    [fill, i64, ['and', tot, 63]],
                    [sbuf, i64, ['+', ['ptr->i64', st], 40]],
                    [sptr, ptr, ['i64->ptr', sbuf]]
                ],
                [store, i8, sptr, fill, [trunc, i8, 128]],
                ['set!', fill, ['+', fill, 1]],
                [
                    'if',
                    ['>', fill, 56],
                    [
                        progn,
                        ['if', ['<', fill, 64], [memset, ['i64->ptr', ['+', sbuf, fill]], [trunc, i8, 0], ['-', 64, fill]]],
                        ['call-void', "rt_w1d_sha256_block", st, sbuf],
                        ['set!', fill, 0]
                    ]
                ],
                ['if', ['<', fill, 56], [memset, ['i64->ptr', ['+', sbuf, fill]], [trunc, i8, 0], ['-', 56, fill]]],
                [store, i64, sptr, 56, [bswap64, [shl, tot, 3]]],
                ['call-void', "rt_w1d_sha256_block", st, sbuf],
                [
                    'let',
                    [[op, ptr, ['i64->ptr', out32]]],
                    [store, i32, op, 0, [bswap32, [load, i32, st, 0]]],
                    [store, i32, op, 4, [bswap32, [load, i32, st, 4]]],
                    [store, i32, op, 8, [bswap32, [load, i32, st, 8]]],
                    [store, i32, op, 12, [bswap32, [load, i32, st, 12]]],
                    [store, i32, op, 16, [bswap32, [load, i32, st, 16]]],
                    [store, i32, op, 20, [bswap32, [load, i32, st, 20]]],
                    [store, i32, op, 24, [bswap32, [load, i32, st, 24]]],
                    [store, i32, op, 28, [bswap32, [load, i32, st, 28]]]
                ]
            ]
        ]
    ].

%% Part 2 of the Group F SHA-256/HMAC routine bundle assembled by xa-air-rt-w1d-crypto-routines:
%% `rt_sha256_raw` .. `rt_b_sha256` (2 routines), verbatim in template order.
% local
xa_air_rt_w1d_crypto_part_02() ->
    [
        [
            routine,
            "rt_sha256_raw",
            [[msg_ptr, i64], [mlen, i64], [out32_ptr, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [scratch, ptr, [alloca, 96]],
                    [st, ptr, scratch],
                    [blk, ptr, ['ptr+', scratch, 32]],
                    [h0p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha_h0"]]]],
                    [shani, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]], 0]],
                    [pos, i64, 0]
                ],
                [vstore, [vec, i8, 16], st, 0, [vload, [vec, i8, 16], h0p, 0]],
                [vstore, [vec, i8, 16], st, 16, [vload, [vec, i8, 16], h0p, 16]],
                [
                    'if',
                    ['>=', mlen, 64],
                    [
                        'let',
                        [[nblks, i64, [shr, mlen, 6]]],
                        [
                            'if',
                            ['!=', shani, 0],
                            [progn, ['call-void', "rt_sha256_blocks_shani", st, msg_ptr, nblks], ['set!', pos, [shl, nblks, 6]]],
                            [
                                'let',
                                [[end_p, i64, [shl, nblks, 6]]],
                                [
                                    while,
                                    ['<', pos, end_p],
                                    ['call-void', "rt_w1d_sha256_block_scalar", st, ['+', msg_ptr, pos]],
                                    ['set!', pos, ['+', pos, 64]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [['rem', i64, ['-', mlen, pos]], [mptr, ptr, ['i64->ptr', ['+', msg_ptr, pos]]], [i, i64, 0]],
                    [
                        while,
                        ['<=', ['+', i, 8], 'rem'],
                        [store, i64, blk, i, [load, i64, mptr, i]],
                        ['set!', i, ['+', i, 8]]
                    ],
                    [
                        'if',
                        ['>=', 'rem', 56],
                        [
                            progn,
                            [store, i64, blk, 56, 0],
                            [while, ['<', i, 'rem'], [store, i8, blk, i, [load, i8, mptr, i]], ['set!', i, ['+', i, 1]]],
                            [store, i8, blk, 'rem', [trunc, i8, 128]],
                            [
                                'if',
                                ['!=', shani, 0],
                                ['call-void', "rt_sha256_blocks_shani", st, ['ptr->i64', blk], 1],
                                ['call-void', "rt_w1d_sha256_block_scalar", st, ['ptr->i64', blk]]
                            ],
                            [store, i64, blk, 0, 0],
                            [store, i64, blk, 8, 0],
                            [store, i64, blk, 16, 0],
                            [store, i64, blk, 24, 0],
                            [store, i64, blk, 32, 0],
                            [store, i64, blk, 40, 0],
                            [store, i64, blk, 48, 0]
                        ],
                        [
                            progn,
                            ['let', [[z, i64, i]], [while, ['<', z, 56], [store, i64, blk, z, 0], ['set!', z, ['+', z, 8]]]],
                            [while, ['<', i, 'rem'], [store, i8, blk, i, [load, i8, mptr, i]], ['set!', i, ['+', i, 1]]],
                            [store, i8, blk, 'rem', [trunc, i8, 128]]
                        ]
                    ],
                    [store, i64, blk, 56, [bswap64, [shl, mlen, 3]]],
                    [
                        'if',
                        ['!=', shani, 0],
                        ['call-void', "rt_sha256_blocks_shani", st, ['ptr->i64', blk], 1],
                        ['call-void', "rt_w1d_sha256_block_scalar", st, ['ptr->i64', blk]]
                    ]
                ],
                [
                    'let',
                    [[op, ptr, ['i64->ptr', out32_ptr]]],
                    [store, i32, op, 0, [bswap32, [load, i32, st, 0]]],
                    [store, i32, op, 4, [bswap32, [load, i32, st, 4]]],
                    [store, i32, op, 8, [bswap32, [load, i32, st, 8]]],
                    [store, i32, op, 12, [bswap32, [load, i32, st, 12]]],
                    [store, i32, op, 16, [bswap32, [load, i32, st, 16]]],
                    [store, i32, op, 20, [bswap32, [load, i32, st, 20]]],
                    [store, i32, op, 24, [bswap32, [load, i32, st, 24]]],
                    [store, i32, op, 28, [bswap32, [load, i32, st, 28]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_sha256",
            [[s, val]],
            '->',
            [val],
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    [
                        'let',
                        [[slen0, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                        ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, slen0, 6]]]
                    ]
                ],
                [
                    'let*',
                    [[hp0, i64, ['hp-get']], [lim, i64, ['hl-get']], [nxt, i64, ['+', hp0, 56]]],
                    [
                        'if',
                        ['and', ['==', ['tc-load', 'arena-depth'], 0], ['u>=', nxt, hp0], ['u<=', nxt, lim]],
                        [
                            progn,
                            ['hp-set', nxt],
                            [
                                'let*',
                                [
                                    [op, ptr, ['i64->ptr', hp0]],
                                    [os, i64, ['-', ws, 2]],
                                    [slen, i64, [load, i64, ['i64->ptr', os], 8]]
                                ],
                                [store, i64, op, 0, 14352],
                                [store, i64, op, 8, 32],
                                [store, i64, op, 48, 0],
                                ['call-void', "rt_sha256_raw", ['+', os, 16], slen, ['+', hp0, 16]],
                                [ret, ['i64->val', ['or', hp0, 2]]]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc", 32]],
                            [os, i64, ['-', ['val->i64', s], 2]],
                            [slen, i64, [load, i64, ['i64->ptr', os], 8]],
                            [oo, i64, ['-', ['val->i64', out], 2]]
                        ],
                        ['call-void', "rt_sha256_raw", ['+', os, 16], slen, ['+', oo, 16]],
                        [ret, out]
                    ]
                ]
            ]
        ]
    ].

%% Piece 1 of the oversized `rt_hmac_sha256_raw` routine form: consecutive child forms of one
%% nested list, verbatim, spliced back in order by xa-air-rt-w1d-hmac-sha256-raw-form.
% local
xa_air_rt_w1d_hmac_sha256_raw_piece_1() ->
    [
        'let*',
        [
            [scratch, ptr, [alloca, 288]],
            [shani, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]], 0]]
        ],
        [
            'if',
            ['==', klen, 32],
            [
                'let*',
                [
                    [kptr, ptr, ['i64->ptr', kp]],
                    [k0, i64, [load, i64, kptr, 0]],
                    [k1, i64, [load, i64, kptr, 8]],
                    [k2, i64, [load, i64, kptr, 16]],
                    [k3, i64, [load, i64, kptr, 24]],
                    [hcp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_hmac_consts"]]]],
                    [ip16, [vec, i8, 16], [vload, [vec, i8, 16], hcp, 0]],
                    [op16, [vec, i8, 16], [vload, [vec, i8, 16], hcp, 16]]
                ],
                [store, i64, scratch, 32, ['xor', k0, 3906369333256140342]],
                [store, i64, scratch, 40, ['xor', k1, 3906369333256140342]],
                [store, i64, scratch, 48, ['xor', k2, 3906369333256140342]],
                [store, i64, scratch, 56, ['xor', k3, 3906369333256140342]],
                [vstore, [vec, i8, 16], scratch, 64, ip16],
                [vstore, [vec, i8, 16], scratch, 80, ip16],
                [store, i64, scratch, 160, ['xor', k0, 6655295901103053916]],
                [store, i64, scratch, 168, ['xor', k1, 6655295901103053916]],
                [store, i64, scratch, 176, ['xor', k2, 6655295901103053916]],
                [store, i64, scratch, 184, ['xor', k3, 6655295901103053916]],
                [vstore, [vec, i8, 16], scratch, 192, op16],
                [vstore, [vec, i8, 16], scratch, 208, op16]
            ],
            [
                'if',
                ['>', klen, 64],
                [
                    progn,
                    ['call-void', "rt_sha256_raw", kp, klen, ['+', ['ptr->i64', scratch], 32]],
                    [
                        'let',
                        [
                            [k0, i64, [load, i64, scratch, 32]],
                            [k1, i64, [load, i64, scratch, 40]],
                            [k2, i64, [load, i64, scratch, 48]],
                            [k3, i64, [load, i64, scratch, 56]],
                            [hcp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_hmac_consts"]]]]
                        ],
                        [store, i64, scratch, 32, ['xor', k0, 3906369333256140342]],
                        [store, i64, scratch, 40, ['xor', k1, 3906369333256140342]],
                        [store, i64, scratch, 48, ['xor', k2, 3906369333256140342]],
                        [store, i64, scratch, 56, ['xor', k3, 3906369333256140342]],
                        [
                            'let',
                            [
                                [ip16, [vec, i8, 16], [vload, [vec, i8, 16], hcp, 0]],
                                [op16, [vec, i8, 16], [vload, [vec, i8, 16], hcp, 16]]
                            ],
                            [vstore, [vec, i8, 16], scratch, 64, ip16],
                            [vstore, [vec, i8, 16], scratch, 80, ip16],
                            [store, i64, scratch, 160, ['xor', k0, 6655295901103053916]],
                            [store, i64, scratch, 168, ['xor', k1, 6655295901103053916]],
                            [store, i64, scratch, 176, ['xor', k2, 6655295901103053916]],
                            [store, i64, scratch, 184, ['xor', k3, 6655295901103053916]],
                            [vstore, [vec, i8, 16], scratch, 192, op16],
                            [vstore, [vec, i8, 16], scratch, 208, op16]
                        ]
                    ]
                ],
                [
                    'let',
                    [
                        [kptr, ptr, ['i64->ptr', kp]],
                        [ipad, ptr, ['ptr+', scratch, 32]],
                        [opad, ptr, ['ptr+', scratch, 160]],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<=', ['+', i, 8], klen],
                        [store, i64, ipad, i, [load, i64, kptr, i]],
                        ['set!', i, ['+', i, 8]]
                    ],
                    ['let', [[z, i64, i]], [while, ['<', z, 64], [store, i64, ipad, z, 0], ['set!', z, ['+', z, 8]]]],
                    [while, ['<', i, klen], [store, i8, ipad, i, [load, i8, kptr, i]], ['set!', i, ['+', i, 1]]],
                    [
                        'let',
                        [[j, i64, 0]],
                        [
                            while,
                            ['<', j, 8],
                            [
                                'let',
                                [[kw, i64, [loadx, i64, ipad, j, 8, 0]]],
                                [storex, i64, ipad, j, 8, 0, ['xor', kw, 3906369333256140342]],
                                [storex, i64, opad, j, 8, 0, ['xor', kw, 6655295901103053916]]
                            ],
                            ['set!', j, ['+', j, 1]]
                        ]
                    ]
                ]
            ]
        ],
        [
            'let',
            [[h0p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha_h0"]]]]],
            [vstore, [vec, i8, 16], scratch, 0, [vload, [vec, i8, 16], h0p, 0]],
            [vstore, [vec, i8, 16], scratch, 16, [vload, [vec, i8, 16], h0p, 16]]
        ]
    ].

%% Piece 2 of the oversized `rt_hmac_sha256_raw` routine form: consecutive child forms of one
%% nested list, verbatim, spliced back in order by xa-air-rt-w1d-hmac-sha256-raw-form.
% local
xa_air_rt_w1d_hmac_sha256_raw_piece_2() ->
    [
        [
            'if',
            ['<', mlen, 56],
            [
                'let',
                [[mptr, ptr, ['i64->ptr', mp]], [mblk, ptr, ['ptr+', scratch, 96]], [i, i64, 0]],
                [
                    while,
                    ['<=', ['+', i, 8], mlen],
                    [store, i64, mblk, i, [load, i64, mptr, i]],
                    ['set!', i, ['+', i, 8]]
                ],
                ['let', [[z, i64, i]], [while, ['<', z, 56], [store, i64, mblk, z, 0], ['set!', z, ['+', z, 8]]]],
                [while, ['<', i, mlen], [store, i8, mblk, i, [load, i8, mptr, i]], ['set!', i, ['+', i, 1]]],
                [store, i8, mblk, mlen, [trunc, i8, 128]],
                [store, i64, scratch, 152, [bswap64, [shl, ['+', 64, mlen], 3]]],
                [
                    'if',
                    ['!=', shani, 0],
                    ['call-void', "rt_sha256_blocks_shani", scratch, ['+', ['ptr->i64', scratch], 32], 2],
                    [
                        progn,
                        ['call-void', "rt_w1d_sha256_block_scalar", scratch, ['+', ['ptr->i64', scratch], 32]],
                        ['call-void', "rt_w1d_sha256_block_scalar", scratch, ['+', ['ptr->i64', scratch], 96]]
                    ]
                ]
            ],
            [
                progn,
                [
                    'if',
                    ['!=', shani, 0],
                    ['call-void', "rt_sha256_blocks_shani", scratch, ['+', ['ptr->i64', scratch], 32], 1],
                    ['call-void', "rt_w1d_sha256_block_scalar", scratch, ['+', ['ptr->i64', scratch], 32]]
                ],
                [
                    'let',
                    [[pos, i64, 0]],
                    [
                        'if',
                        ['>=', mlen, 64],
                        [
                            'let',
                            [[nblks, i64, [shr, mlen, 6]]],
                            [
                                'if',
                                ['!=', shani, 0],
                                [progn, ['call-void', "rt_sha256_blocks_shani", scratch, mp, nblks], ['set!', pos, [shl, nblks, 6]]],
                                [
                                    'let',
                                    [[end_p, i64, [shl, nblks, 6]]],
                                    [
                                        while,
                                        ['<', pos, end_p],
                                        ['call-void', "rt_w1d_sha256_block_scalar", scratch, ['+', mp, pos]],
                                        ['set!', pos, ['+', pos, 64]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [
                            ['rem', i64, ['-', mlen, pos]],
                            [mptr, ptr, ['i64->ptr', ['+', mp, pos]]],
                            [mblk, ptr, ['ptr+', scratch, 96]],
                            [i, i64, 0]
                        ],
                        [
                            while,
                            ['<=', ['+', i, 8], 'rem'],
                            [store, i64, mblk, i, [load, i64, mptr, i]],
                            ['set!', i, ['+', i, 8]]
                        ],
                        [
                            'if',
                            ['>=', 'rem', 56],
                            [
                                progn,
                                [store, i64, mblk, 56, 0],
                                [while, ['<', i, 'rem'], [store, i8, mblk, i, [load, i8, mptr, i]], ['set!', i, ['+', i, 1]]],
                                [store, i8, mblk, 'rem', [trunc, i8, 128]],
                                [
                                    'if',
                                    ['!=', shani, 0],
                                    ['call-void', "rt_sha256_blocks_shani", scratch, ['+', ['ptr->i64', scratch], 96], 1],
                                    ['call-void', "rt_w1d_sha256_block_scalar", scratch, ['+', ['ptr->i64', scratch], 96]]
                                ],
                                [store, i64, mblk, 0, 0],
                                [store, i64, mblk, 8, 0],
                                [store, i64, mblk, 16, 0],
                                [store, i64, mblk, 24, 0],
                                [store, i64, mblk, 32, 0],
                                [store, i64, mblk, 40, 0],
                                [store, i64, mblk, 48, 0]
                            ],
                            [
                                progn,
                                ['let', [[z, i64, i]], [while, ['<', z, 56], [store, i64, mblk, z, 0], ['set!', z, ['+', z, 8]]]],
                                [while, ['<', i, 'rem'], [store, i8, mblk, i, [load, i8, mptr, i]], ['set!', i, ['+', i, 1]]],
                                [store, i8, mblk, 'rem', [trunc, i8, 128]]
                            ]
                        ],
                        [store, i64, mblk, 56, [bswap64, [shl, ['+', 64, mlen], 3]]],
                        [
                            'if',
                            ['!=', shani, 0],
                            ['call-void', "rt_sha256_blocks_shani", scratch, ['+', ['ptr->i64', scratch], 96], 1],
                            ['call-void', "rt_w1d_sha256_block_scalar", scratch, ['+', ['ptr->i64', scratch], 96]]
                        ]
                    ]
                ]
            ]
        ],
        [store, i32, scratch, 224, [bswap32, [load, i32, scratch, 0]]],
        [store, i32, scratch, 228, [bswap32, [load, i32, scratch, 4]]],
        [store, i32, scratch, 232, [bswap32, [load, i32, scratch, 8]]],
        [store, i32, scratch, 236, [bswap32, [load, i32, scratch, 12]]],
        [store, i32, scratch, 240, [bswap32, [load, i32, scratch, 16]]],
        [store, i32, scratch, 244, [bswap32, [load, i32, scratch, 20]]],
        [store, i32, scratch, 248, [bswap32, [load, i32, scratch, 24]]],
        [store, i32, scratch, 252, [bswap32, [load, i32, scratch, 28]]],
        [
            'let',
            [
                [hcp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_hmac_consts"]]]],
                [h0p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha_h0"]]]]
            ],
            [vstore, [vec, i8, 16], scratch, 256, [vload, [vec, i8, 16], hcp, 32]],
            [vstore, [vec, i8, 16], scratch, 272, [vload, [vec, i8, 16], hcp, 48]],
            [vstore, [vec, i8, 16], scratch, 0, [vload, [vec, i8, 16], h0p, 0]],
            [vstore, [vec, i8, 16], scratch, 16, [vload, [vec, i8, 16], h0p, 16]]
        ],
        [
            'if',
            ['!=', shani, 0],
            ['call-void', "rt_sha256_blocks_shani", scratch, ['+', ['ptr->i64', scratch], 160], 2],
            [
                progn,
                ['call-void', "rt_w1d_sha256_block_scalar", scratch, ['+', ['ptr->i64', scratch], 160]],
                ['call-void', "rt_w1d_sha256_block_scalar", scratch, ['+', ['ptr->i64', scratch], 224]]
            ]
        ],
        [
            'let',
            [[op, ptr, ['i64->ptr', outp]]],
            [store, i32, op, 0, [bswap32, [load, i32, scratch, 0]]],
            [store, i32, op, 4, [bswap32, [load, i32, scratch, 4]]],
            [store, i32, op, 8, [bswap32, [load, i32, scratch, 8]]],
            [store, i32, op, 12, [bswap32, [load, i32, scratch, 12]]],
            [store, i32, op, 16, [bswap32, [load, i32, scratch, 16]]],
            [store, i32, op, 20, [bswap32, [load, i32, scratch, 20]]],
            [store, i32, op, 24, [bswap32, [load, i32, scratch, 24]]],
            [store, i32, op, 28, [bswap32, [load, i32, scratch, 28]]]
        ]
    ].

%% Rebuilds the oversized `rt_hmac_sha256_raw` routine form from inline quoted heads and same-shard
%% pieces so no helper exceeds the function size cap; the result is `equal` to the original.
% local
xa_air_rt_w1d_hmac_sha256_raw_form() ->
    xa_air_rt_w1d_concat(
        [
            [
                routine,
                "rt_hmac_sha256_raw",
                [[kp, i64], [klen, i64], [mp, i64], [mlen, i64], [outp, i64]],
                '->',
                nil,
                [attrs, noguard]
            ],
            [xa_air_rt_w1d_concat([xa_air_rt_w1d_hmac_sha256_raw_piece_1(), xa_air_rt_w1d_hmac_sha256_raw_piece_2()])]
        ]
    ).

%% Part 3 of the Group F SHA-256/HMAC routine bundle assembled by xa-air-rt-w1d-crypto-routines:
%% `rt_b_hmac_sha256`, verbatim in template order.
% local
xa_air_rt_w1d_crypto_part_03() ->
    [
        [
            routine,
            "rt_b_hmac_sha256",
            [[key, val], [msg, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wk, i64, ['val->i64', key]], [wm, i64, ['val->i64', msg]]],
                [
                    'if',
                    ['or', ['!=', ['and', wk, 7], 2], ['!=', ['and', wm, 7], 2]],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    [
                        'let*',
                        [
                            [klen0, i64, [load, i64, ['i64->ptr', ['-', wk, 2]], 8]],
                            [mlen0, i64, [load, i64, ['i64->ptr', ['-', wm, 2]], 8]],
                            [kcost, i64, ['if', ['>', klen0, 64], klen0, 0]]
                        ],
                        ['call-void', "rt_w1d_sb_charge", ['+', 2, [shr, ['+', kcost, mlen0], 6]]]
                    ]
                ],
                [
                    'let*',
                    [[hp0, i64, ['hp-get']], [lim, i64, ['hl-get']], [nxt, i64, ['+', hp0, 56]]],
                    [
                        'if',
                        ['and', ['==', ['tc-load', 'arena-depth'], 0], ['u>=', nxt, hp0], ['u<=', nxt, lim]],
                        [
                            progn,
                            ['hp-set', nxt],
                            [
                                'let*',
                                [
                                    [op, ptr, ['i64->ptr', hp0]],
                                    [ok, i64, ['-', wk, 2]],
                                    [klen, i64, [load, i64, ['i64->ptr', ok], 8]],
                                    [om, i64, ['-', wm, 2]],
                                    [mlen, i64, [load, i64, ['i64->ptr', om], 8]]
                                ],
                                [store, i64, op, 0, 14352],
                                [store, i64, op, 8, 32],
                                [store, i64, op, 48, 0],
                                ['call-void', "rt_hmac_sha256_raw", ['+', ok, 16], klen, ['+', om, 16], mlen, ['+', hp0, 16]],
                                [ret, ['i64->val', ['or', hp0, 2]]]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc", 32]],
                            [ok, i64, ['-', ['val->i64', key], 2]],
                            [klen, i64, [load, i64, ['i64->ptr', ok], 8]],
                            [om, i64, ['-', ['val->i64', msg], 2]],
                            [mlen, i64, [load, i64, ['i64->ptr', om], 8]],
                            [oo, i64, ['-', ['val->i64', out], 2]]
                        ],
                        ['call-void', "rt_hmac_sha256_raw", ['+', ok, 16], klen, ['+', om, 16], mlen, ['+', oo, 16]],
                        [ret, out]
                    ]
                ]
            ]
        ]
    ].

%% Returns Wave 1 Data streaming SHA-256 (init, block compression, update, final) and HMAC-SHA256 routines.
xa_air_rt_w1d_crypto_routines() ->
    al_cons(xa_air_rt_w1d_sha256_block_routine(), xa_air_rt_w1d_concat(
    [
        xa_air_rt_w1d_crypto_part_01(),
        xa_air_rt_w1d_crypto_part_02(),
        [xa_air_rt_w1d_hmac_sha256_raw_form()],
        xa_air_rt_w1d_crypto_part_03()
    ]
)).

%% Boxed `vec-make` routines: an inline nursery bump fill and a checked slow path that keeps the old-to-young write
%% barrier for a heap fill stored into a vector the allocator placed outside the nursery (or inside an arena).
xa_air_rt_w1d_vec_make_routines() ->
    [
        [
            routine,
            "rt_w1d_vec_make_slow",
            [[n, i64], [init, val]],
            '->',
            [val],
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', [shr, n, 6], 1]]],
            [
                'let*',
                [
                    [totb, i64, ['+', 16, [shl, n, 3]]],
                    [p, i64, [call, "rt_alloc", totb]],
                    [pp, ptr, ['i64->ptr', p]],
                    [wi, i64, ['val->i64', init]],
                    [ns, i64, ['tc-load', 'nursery-start']],
                    [ne, i64, ['tc-load', 'nursery-end']],
                    [dp, ptr, ['i64->ptr', ['+', p, 16]]],
                    [k, i64, n]
                ],
                [store, i64, pp, 0, ['or', [shl, totb, 8], 104]],
                [store, i64, pp, 8, n],
                [
                    while,
                    ['>', k, 0],
                    [store, i64, dp, 0, wi],
                    ['set!', dp, ['ptr+', dp, 8]],
                    ['set!', k, ['-', k, 1]]
                ],
                [
                    'if',
                    [
                        'and',
                        ['>', n, 0],
                        ['u<', ['-', ['and', wi, 7], 1], 6],
                        ['or', ['!=', ['tc-load', 'arena-depth'], 0], ['u>=', ['-', p, ns], ['-', ne, ns]]]
                    ],
                    ['call-void', "rt_rem_slot", ['+', p, 16], wi]
                ],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ],
        [
            routine,
            "rt_b_vec_make",
            [[n_v, val], [init, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wn, i64, ['val->i64', n_v]]],
                ['if', ['!=', ['and', wn, 7], 0], [tailcall, "rt_w1d_err_not_num_val"]],
                [
                    'let',
                    [[n, i64, [sar, wn, 3]]],
                    ['if', ['u>', n, 33554432], [tailcall, "rt_w1d_err_vsz_val", 33554432]],
                    [
                        'if',
                        ['or', ['==', ['tc-load', sandbox], 2], ['!=', ['tc-load', 'arena-depth'], 0]],
                        [tailcall, "rt_w1d_vec_make_slow", n, init]
                    ],
                    [
                        'let*',
                        [
                            [totb, i64, ['+', 16, [shl, n, 3]]],
                            [cur, i64, ['hp-get']],
                            [nxt, i64, ['+', cur, totb]],
                            [ns, i64, ['tc-load', 'nursery-start']]
                        ],
                        [
                            'if',
                            [
                                'or',
                                ['u<', nxt, cur],
                                ['u>', nxt, ['hl-get']],
                                ['u>=', ['-', cur, ns], ['-', ['tc-load', 'nursery-end'], ns]]
                            ],
                            [tailcall, "rt_w1d_vec_make_slow", n, init]
                        ],
                        ['hp-set', nxt],
                        [
                            'let',
                            [
                                [pp, ptr, ['i64->ptr', cur]],
                                [dp, ptr, ['i64->ptr', ['+', cur, 16]]],
                                [wi, i64, ['val->i64', init]],
                                [k, i64, [shr, n, 3]]
                            ],
                            [store, i64, pp, 0, ['or', [shl, totb, 8], 104]],
                            [store, i64, pp, 8, n],
                            [
                                while,
                                ['>', k, 0],
                                [store, i64, dp, 0, wi],
                                [store, i64, dp, 8, wi],
                                [store, i64, dp, 16, wi],
                                [store, i64, dp, 24, wi],
                                [store, i64, dp, 32, wi],
                                [store, i64, dp, 40, wi],
                                [store, i64, dp, 48, wi],
                                [store, i64, dp, 56, wi],
                                ['set!', dp, ['ptr+', dp, 64]],
                                ['set!', k, ['-', k, 1]]
                            ],
                            ['set!', k, ['and', n, 7]],
                            [
                                while,
                                ['>', k, 0],
                                [store, i64, dp, 0, wi],
                                ['set!', dp, ['ptr+', dp, 8]],
                                ['set!', k, ['-', k, 1]]
                            ],
                            [ret, ['i64->val', ['or', cur, 5]]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Windows x64 one-row gather-dot loop of rt_w1d_f32_dots (src/xa_air_rt_w1_data_bytes.aln, kept here for that file's
%% size cap): Win64 allocates only xmm0..xmm5, so the x86-64 arm's eight 8-lane accumulators spill and a spilled
%% 256-bit value has no lowering. Each row keeps its own two accumulators (the same 16 canonical lanes, f64 reduction
%% xa-air-rt-w1d-f32-red-x64 and unfused tail), so every result is bit-identical to the x86-64 arm.
xa_air_rt_w1d_f32_dots_win() ->
    [
        windows,
        [
            'let',
            [
                [has, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0]],
                [rb4, i64, [shl, rs, 2]],
                [lim16, i64, ['and', dim, -16]],
                [i, i64, 0]
            ],
            [
                'if',
                ['==', has, 0],
                [
                    progn,
                    [
                        while,
                        ['<', i, cnt],
                        [
                            'let',
                            [
                                [
                                    r,
                                    i64,
                                    ['if', ['==', idp, 0], ['+', start, i], [sext, i64, [loadx, i32, ['i64->ptr', idp], i, 4, 0]]]
                                ]
                            ],
                            [
                                storex,
                                f64,
                                ['i64->ptr', op],
                                i,
                                8,
                                0,
                                [call, "rt_w1d_f32_dot32_sc", qp, ['+', fp, ['*', r, rb4]], dim]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret]
                ]
            ],
            [
                while,
                ['<', i, cnt],
                [
                    'let*',
                    [
                        [
                            r0,
                            i64,
                            ['if', ['==', idp, 0], ['+', start, i], [sext, i64, [loadx, i32, ['i64->ptr', idp], i, 4, 0]]]
                        ],
                        [pa, ptr, ['i64->ptr', ['+', fp, ['*', r0, rb4]]]],
                        [pq, ptr, ['i64->ptr', qp]],
                        [a0, [vec, f32, 8], [vzero, [vec, f32, 8]]],
                        [a1, [vec, f32, 8], [vzero, [vec, f32, 8]]],
                        [k, i64, 0],
                        [da, f64, [f, 0.0]]
                    ],
                    [
                        while,
                        ['<', k, lim16],
                        ['set!', a0, [vfma, [vload, [vec, f32, 8], pa, 0], [vload, [vec, f32, 8], pq, 0], a0]],
                        ['set!', a1, [vfma, [vload, [vec, f32, 8], pa, 32], [vload, [vec, f32, 8], pq, 32], a1]],
                        ['set!', pq, ['ptr+', pq, 64]],
                        ['set!', pa, ['ptr+', pa, 64]],
                        ['set!', k, ['+', k, 16]]
                    ],
                    [
                        'if',
                        ['<=', ['+', k, 8], dim],
                        [
                            progn,
                            ['set!', a0, [vfma, [vload, [vec, f32, 8], pa, 0], [vload, [vec, f32, 8], pq, 0], a0]],
                            ['set!', pq, ['ptr+', pq, 32]],
                            ['set!', pa, ['ptr+', pa, 32]],
                            ['set!', k, ['+', k, 8]]
                        ]
                    ],
                    xa_air_rt_w1d_f32_red_x64(a0, a1, da),
                    [vzeroupper],
                    [
                        while,
                        ['<', k, dim],
                        ['set!', da, [fadd, da, [fmul, ['f32->f64', [load, f32, pq, 0]], ['f32->f64', [load, f32, pa, 0]]]]],
                        ['set!', pq, ['ptr+', pq, 4]],
                        ['set!', pa, ['ptr+', pa, 4]],
                        ['set!', k, ['+', k, 1]]
                    ],
                    [storex, f64, ['i64->ptr', op], i, 8, 0, da],
                    ['set!', i, ['+', i, 1]]
                ]
            ],
            [ret]
        ]
    ].

%% Alien semantics helpers

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].


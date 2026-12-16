% [Alien pure view (erlang) | 36 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1d_f32_red_x64/3, xa_air_rt_w1d_bytes_ntbl/0, xa_air_rt_w1d_simd_mask_f64_raw/0, xa_air_rt_w1d_simd_mask_f64/0, xa_air_rt_w1d_bytes_routines/0, xa_air_rt_w1d_bytes_routines_lazy/0]).

%% Statement setting dst to the f64 total of one row's two 8-lane f32 accumulators (lanes 0..7 and 8..15) in the
%% canonical order (x86-64 form), emitting `vzeroupper` before 128-bit SSE `vadd`/`fadd` to avoid AVX-SSE stalls.
xa_air_rt_w1d_f32_red_x64(Lo, Hi, Dst) ->
    [
        'let*',
        [
            [sv, [vec, f32, 8], [vadd, Lo, Hi]],
            [
                wv,
                [vec, f64, 4],
                [
                    vadd,
                    [vwiden, [vec, f64, 4], [vget, [vec, f32, 4], sv, 0]],
                    [vwiden, [vec, f64, 4], [vget, [vec, f32, 4], sv, 1]]
                ]
            ],
            [lo2, [vec, f64, 2], [vget, [vec, f64, 2], wv, 0]],
            [hi2, [vec, f64, 2], [vget, [vec, f64, 2], wv, 1]]
        ],
        [vzeroupper],
        [
            'let',
            [[hv, [vec, f64, 2], [vadd, lo2, hi2]]],
            ['set!', Dst, [fadd, [vget, f64, hv, 0], [vget, f64, hv, 1]]]
        ]
    ].

%% Numeric AIR routine/sub-form templates for w1_data_bytes (part 1).
% local
xa_air_rt_w1d_bntmpl_1() ->
    [
        [
            0,
            ['__nm__', '__sz__', '__body__'],
            [
                routine,
                '__nm__',
                [[s, val], [off, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    '$x9',
                    [ws, ['val->i64', s], wo, ['val->i64', off]],
                    ['if', ['!=', ['and', ws, 7], 2], [tailcall, "rt_w1d_err_not_str_val"]],
                    ['if', ['!=', ['and', wo, 7], 0], [tailcall, "rt_prim_oob_val"]],
                    [
                        '$x9',
                        [o, [sar, wo, 3], slen, [load, i64, ['i64->ptr', ws], 6]],
                        ['if', ['or', ['<', o, 0], ['>', o, ['-', slen, '__sz__']]], [tailcall, "rt_prim_oob_val"]],
                        '__body__'
                    ]
                ]
            ]
        ],
        [
            1,
            ['__nm__', '__sz__', '__a__', '__b__', '__body__'],
            [
                routine,
                '__nm__',
                [[x, val]],
                '->',
                [val],
                [
                    'let*',
                    [
                        [
                            '$x2',
                            w,
                            ['val->i64', x],
                            v,
                            ['if', ['==', ['and', w, 7], 0], [sar, w, 3], [call, "rt_w1d_val_to_low_u64", x]],
                            p,
                            [call, "rt_alloc", '__sz__']
                        ],
                        [pp, ptr, ['i64->ptr', p]]
                    ],
                    ['$x3', pp, 0, '__a__', 8, '__b__'],
                    [-70, '__body__'],
                    [ret, ['i64->val', ['or', p, 2]]]
                ]
            ]
        ],
        [
            2,
            ['__nm__', '__sz__', '__fn__', '__a__', '__b__', '__body__'],
            [
                routine,
                '__nm__',
                [[x, val]],
                val,
                [
                    'let',
                    [[w, i64, ['val->i64', x]]],
                    ['$x16', ['!=', ['and', w, 7], 0], '__fn__', x],
                    [
                        '$x8',
                        [cur, ['hp-get'], lim, ['hl-get'], nxt, ['+', cur, '__sz__']],
                        ['$x16', ['or', ['u<', nxt, cur], ['u>', nxt, lim]], '__fn__', x],
                        ['hp-set', nxt],
                        [
                            'let',
                            [[pp, ptr, ['i64->ptr', cur]]],
                            ['$x3', pp, 0, '__a__', 8, '__b__'],
                            [-70, '__body__'],
                            [ret, ['i64->val', ['or', cur, 2]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            3,
            ['__nm__', '__w__'],
            [
                routine,
                '__nm__',
                [[sb, val], [x, val]],
                val,
                [tailcall, "rt_w1d_strbuf_push_word", sb, x, '__w__', 0]
            ]
        ],
        [
            4,
            ['__nm__', '__w__'],
            [
                routine,
                '__nm__',
                [[sb, val], [x, val]],
                val,
                [tailcall, "rt_w1d_strbuf_push_word_fbip", sb, x, '__w__']
            ]
        ],
        [
            5,
            ['__nm__', '__p1__', '__body__'],
            [routine, '__nm__', [[sb, val], ['__p1__', val]], val, '__body__']
        ],
        [
            6,
            ['__nm__', '__a__'],
            [
                routine,
                '__nm__',
                [[s, val]],
                val,
                ['if', ['!=', ['and', ['val->i64', s], 7], 2], [tailcall, "rt_w1d_err_not_str_val"]],
                [tailcall, "rt_w1d_ascii_case", s, '__a__']
            ]
        ],
        [
            7,
            ['__nm__', '__mode__'],
            [
                routine,
                '__nm__',
                [[s, val], [start, val], ['end', val], [seed, val]],
                val,
                [tailcall, "rt_w1d_xxh_entry", s, start, 'end', seed, '__mode__']
            ]
        ],
        [
            8,
            ['__nm__', '__sub__', '__sh__', '__max__'],
            [
                routine,
                '__nm__',
                [[src, val], [boff_v, val], [cnt_v, val]],
                val,
                [tailcall, "rt_w1d_bytes_to_pvec", src, boff_v, cnt_v, '__sub__', '__sh__', '__max__']
            ]
        ],
        [
            9,
            ['__nm__', '__mode__', '__body__'],
            [
                routine,
                '__nm__',
                [[s, val], [start, val], ['end', val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    '$x9',
                    [ws, ['val->i64', s], a, ['val->i64', start], b, ['val->i64', 'end']],
                    [
                        '$x16',
                        ['or', ['!=', ['and', ['or', ['xor', ws, 2], ['or', a, b]], 7], 0], ['==', ['tc-load', sandbox], 2]],
                        "rt_w1d_bounded_scan",
                        s,
                        start,
                        'end',
                        '__mode__',
                        0
                    ],
                    [
                        '$x8',
                        [n, [load, i64, ['i64->ptr', ws], 6], lo, [sar, a, 3], hi, [sar, b, 3]],
                        [
                            'if',
                            ['or', ['u>', hi, n], ['u>', lo, hi]],
                            [
                                progn,
                                ['if', ['<', hi, 0], ['set!', hi, 0]],
                                ['if', ['>', hi, n], ['set!', hi, n]],
                                ['if', ['<', lo, 0], ['set!', lo, 0]],
                                ['if', ['>', lo, hi], ['set!', lo, hi]]
                            ]
                        ],
                        ['if', ['==', lo, hi], [ret, ['fix-word', [shl, hi, 3]]]],
                        [-70, '__body__']
                    ]
                ]
            ]
        ],
        [
            10,
            ['__nm__', '__params__', '__avx__', '__a__', '__b__'],
            [
                routine,
                '__nm__',
                '__params__',
                '->',
                nil,
                [attrs, noguard],
                [
                    impl,
                    [
                        'x86-64',
                        ['if', ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0], '__avx__']
                    ],
                    [aarch64, '__avx__']
                ],
                [
                    '$x9',
                    [bi, 0, nb8, ['and', nb, -8]],
                    [
                        while,
                        ['<', bi, nb8],
                        [
                            '$x9',
                            [mw, ['$x6', ['+', ['ptr->i64', mp], bi], 0]],
                            [
                                '$x13',
                                mw,
                                [store, i64, ['i64->ptr', ['+', ['ptr->i64', dp], bi]], 0, 0],
                                [
                                    '$x9',
                                    [base, ['+', lo, [shl, bi, 3]], ow, 0],
                                    [
                                        while,
                                        ['!=', mw, 0],
                                        [
                                            '$x8',
                                            [tz, [ctz, mw], idx, ['+', base, tz]],
                                            ['if', ['u>=', idx, vn], [tailcall, "rt_prim_oob"]],
                                            '__a__',
                                            ['set!', mw, ['and', mw, ['-', mw, 1]]]
                                        ]
                                    ],
                                    [store, i64, ['i64->ptr', ['+', ['ptr->i64', dp], bi]], 0, ow]
                                ]
                            ]
                        ],
                        ['$x23', bi, 8]
                    ],
                    [38, '__b__']
                ]
            ]
        ]
    ].

%% Numeric AIR routine/sub-form templates for w1_data_bytes (part 2).
% local
xa_air_rt_w1d_bntmpl_2() ->
    [
        [
            11,
            ['__nm__', '__c0__', '__c1__', '__c2__', '__a__', '__sc__'],
            [
                routine,
                '__nm__',
                [[vp, ptr], [mp, ptr], [dp, ptr], [lo, i64], [vn, i64], [nb, i64], [th, f64]],
                '->',
                nil,
                [attrs, noguard],
                [
                    impl,
                    [
                        'x86-64',
                        [
                            37,
                            [[vth, [vec, f64, 4], [vbcast, [vec, f64, 4], th]]],
                            [[m0, i64, [vmask, '__c0__']], [m1, i64, [vmask, '__c1__']]],
                            ['set!', ob, ['$x20', ob, [select, ['__sc__', [loadx, f64, vp, idx, 8, 0], th], 1, 0], tz]]
                        ]
                    ],
                    [
                        aarch64,
                        [
                            36,
                            [[vth, [vec, f64, 2], [vbcast, [vec, f64, 2], th]]],
                            [
                                [m0, i64, [vmask, '__c0__']],
                                [m1, i64, [vmask, '__c1__']],
                                [m2, i64, [vmask, '__c2__']],
                                [m3, i64, [vmask, '__a__']]
                            ],
                            ['set!', ob, ['$x20', ob, [select, ['__sc__', [loadx, f64, vp, idx, 8, 0], th], 1, 0], tz]]
                        ]
                    ],
                    [portable, [ret]]
                ]
            ]
        ],
        [
            12,
            ['__nm__', '__params__', '__a__', '__b__', '__st__'],
            [
                routine,
                '__nm__',
                '__params__',
                '->',
                [val],
                ['if', ['==', [call, "rt_w1d_f32_dots_chk", q, fl, dim_v, rs_v, cnt_v, out], 0], [ret, [nil]]],
                ['$x13', '__a__', [ret, [nil]]],
                [
                    '$x8',
                    [
                        n,
                        [load, i64, ['i64->ptr', ['val->i64', out]], 3],
                        cnt,
                        [sar, ['val->i64', cnt_v], 3],
                        totb,
                        ['+', 16, [shl, n, 3]],
                        p,
                        [call, "rt_alloc", totb]
                    ],
                    ['$x3', ['i64->ptr', p], 0, ['or', [shl, totb, 8], 56], 8, n],
                    [
                        'if',
                        ['<', cnt, n],
                        [
                            memcpy,
                            ['i64->ptr', ['+', ['+', p, 16], [shl, cnt, 3]]],
                            ['i64->ptr', ['+', ['+', ['val->i64', out], 11], [shl, cnt, 3]]],
                            [shl, ['-', n, cnt], 3]
                        ]
                    ],
                    [
                        'call-void',
                        "rt_w1d_f32_dots",
                        ['+', ['val->i64', q], 11],
                        ['+', ['val->i64', fl], 11],
                        [sar, ['val->i64', dim_v], 3],
                        [sar, ['val->i64', rs_v], 3],
                        '__b__',
                        '__st__',
                        cnt,
                        ['+', p, 16]
                    ],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ]
        ],
        [
            13,
            ['__nm__', '__params__', '__a__', '__b__', '__st__', '__fn__'],
            [
                routine,
                '__nm__',
                '__params__',
                '->',
                [val],
                [
                    'let',
                    [[wo, i64, ['val->i64', out]]],
                    ['if', ['==', [call, "rt_w1d_f64v_inplace", out], 0], '__fn__'],
                    ['if', ['==', [call, "rt_w1d_f32_dots_chk", q, fl, dim_v, rs_v, cnt_v, out], 0], [ret, [nil]]],
                    ['$x13', '__a__', [ret, [nil]]],
                    [
                        'call-void',
                        "rt_w1d_f32_dots",
                        ['+', ['val->i64', q], 11],
                        ['+', ['val->i64', fl], 11],
                        [sar, ['val->i64', dim_v], 3],
                        [sar, ['val->i64', rs_v], 3],
                        '__b__',
                        '__st__',
                        [sar, ['val->i64', cnt_v], 3],
                        ['+', wo, 11]
                    ],
                    [ret, out]
                ]
            ]
        ],
        [
            14,
            ['__nm__', '__a__', '__b__', '__c0__', '__body__'],
            [
                routine,
                '__nm__',
                [[s, val], [start, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    '$x9',
                    [ws, ['val->i64', s], wstart, ['val->i64', start]],
                    ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                    ['if', ['!=', ['and', wstart, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    [
                        '$x9',
                        [pos, [sar, wstart, 3], slen, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        ['if', ['<', pos, 0], ['set!', pos, 0]],
                        ['$x11', ['>=', pos, slen], '__a__', [ret, ['fix-word', [shl, slen, 3]]]],
                        ['let', '__b__', [25, '__c0__', [ret, ['fix-word', [shl, slen, 3]]]], [-70, '__body__']]
                    ]
                ]
            ]
        ],
        [
            17,
            ['__nm__', '__body__'],
            [
                routine,
                '__nm__',
                [[sb, val]],
                val,
                [
                    'let',
                    [[w, i64, ['val->i64', sb]]],
                    ['$x16', ['!=', ['and', w, 7], 5], "rt_w1d_strbuf_err", sb],
                    [-70, '__body__']
                ]
            ]
        ],
        [
            20,
            ['__n__'],
            [
                'if',
                ['>=', '__n__', 16],
                [
                    progn,
                    [vstore, [vec, i8, 16], dst, 0, [vload, [vec, i8, 16], src, 0]],
                    [vstore, [vec, i8, 16], dst, ['-', '__n__', 16], [vload, [vec, i8, 16], src, ['-', '__n__', 16]]]
                ],
                [21, '__n__']
            ]
        ],
        [
            21,
            ['__n__'],
            [
                'if',
                ['>=', '__n__', 8],
                [
                    progn,
                    ['$x3', dst, 0, [load, i64, src, 0], ['-', '__n__', 8], [load, i64, src, ['-', '__n__', 8]]]
                ],
                [
                    'if',
                    ['>=', '__n__', 4],
                    [
                        progn,
                        [store, i32, dst, 0, [load, i32, src, 0]],
                        [store, i32, dst, ['-', '__n__', 4], [load, i32, src, ['-', '__n__', 4]]]
                    ],
                    [
                        'if',
                        ['>=', '__n__', 2],
                        [
                            progn,
                            [store, i16, dst, 0, [load, i16, src, 0]],
                            [store, i8, dst, ['-', '__n__', 1], [load, i8, src, ['-', '__n__', 1]]]
                        ],
                        [store, i8, dst, 0, [load, i8, src, 0]]
                    ]
                ]
            ]
        ],
        [
            22,
            ['__lo__', '__src__'],
            [
                'let',
                [[p, ptr, ['i64->ptr', wb]]],
                [
                    '$x16',
                    ['!=', ['and', [load, i64, p, -5], 248], 208],
                    "rt_w1d_strbuf_copy_span",
                    sb,
                    s,
                    '__lo__',
                    count,
                    1
                ],
                ['$x13', count, [ret, sb]],
                [
                    '$x9',
                    [obj, ['-', wb, 5], ns, ['tc-load', 'nursery-start']],
                    [
                        'if',
                        [
                            'or',
                            ['u<', obj, ['tc-load', 'arena-base']],
                            ['u>=', ['-', obj, ns], ['-', ['tc-load', 'nursery-end'], ns]]
                        ],
                        [
                            '$x16',
                            ['not', [27, ['tc-load', 'arena-base'], ['tc-load', sandbox]]],
                            "rt_w1d_strbuf_copy_span",
                            sb,
                            s,
                            '__lo__',
                            count,
                            1
                        ]
                    ]
                ],
                [
                    '$x9',
                    [n, [load, i64, p, 3], cap, [load, i64, p, 11]],
                    ['$x16', ['u>', ['+', n, count], cap], "rt_w1d_strbuf_copy_span", sb, s, '__lo__', count, 1],
                    [
                        '$x16',
                        ['>', count, 32],
                        "rt_w1d_strbuf_copy_long",
                        sb,
                        '__src__',
                        ['+', wb, ['+', n, 19]],
                        count,
                        ['+', n, count]
                    ],
                    [
                        'let',
                        [[src, ptr, ['i64->ptr', '__src__']], [dst, ptr, ['ptr+', p, ['+', n, 19]]]],
                        [20, count],
                        [store, i64, p, 3, ['+', n, count]],
                        [ret, sb]
                    ]
                ]
            ]
        ]
    ].

%% Numeric AIR routine/sub-form templates for w1_data_bytes (part 3).
% local
xa_air_rt_w1d_bntmpl_3() ->
    [
        [
            24,
            ['__op__'],
            [
                while,
                ['<', pos, lim4],
                [
                    -65,
                    c0,
                    pos,
                    '__op__',
                    c1,
                    ['+', pos, 1],
                    '__op__',
                    c2,
                    ['+', pos, 2],
                    '__op__',
                    c3,
                    ['+', pos, 3],
                    '__op__'
                ],
                ['set!', pos, ['+', pos, 4]]
            ]
        ],
        [
            25,
            ['__cond__', '__ret__'],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [
                    '$x8',
                    [tc, ['tc-load', base], f, [load, i64, ['i64->ptr', ['+', tc, 328]], 0], start_pos, pos, lim, slen],
                    ['$x11', ['<=', f, 0], ['call-void', "rt_w1d_sb_charge", 1], '__ret__'],
                    [
                        '$x15',
                        ['and', ['<=', f, 1048576], ['<', ['+', start_pos, [shl, f, 6]], slen]],
                        lim,
                        ['+', start_pos, [shl, f, 6]]
                    ],
                    [while, ['<', pos, lim], '__cond__', ['set!', pos, ['+', pos, 1]]],
                    [
                        'if',
                        ['<', lim, slen],
                        ['call-void', "rt_w1d_sb_charge", ['+', f, 1]],
                        ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['-', slen, start_pos], 6]]]
                    ],
                    '__ret__'
                ]
            ]
        ],
        [
            27,
            ['__a__', '__b__'],
            [
                'and',
                ['==', '__a__', 0],
                ['==', ['tc-load', 'arena-depth'], 0],
                ['or', ['==', '__b__', 0], ['==', '__b__', 3]],
                ['u>=', obj, ['tc-load', 'old-start']],
                ['u<', obj, ['tc-load', 'old-bump']]
            ]
        ],
        [31, ['__v__'], [vor, [vgt, v32, '__v__'], [vor, [veq, '__v__', qv], [veq, '__v__', sv]]]],
        [
            32,
            ['__a__', '__b__'],
            [
                '$x12',
                '__a__',
                [
                    'let*',
                    [
                        [lut, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_lut_delim"]]]],
                        ['__b__', i64, ['+', pos, [ctz, '__a__']]]
                    ],
                    ['$x12', ['$x5', lut, ['$x5', sp, '__b__']], [ret, ['fix-word', [shl, '__b__', 3]]]],
                    ['set!', '__a__', ['and', '__a__', ['-', '__a__', 1]]],
                    [
                        while,
                        ['!=', '__a__', 0],
                        [
                            '$x9',
                            [idx, ['+', pos, [ctz, '__a__']]],
                            [
                                'if',
                                ['!=', [zext, i64, [load, i8, lut, [zext, i64, [load, i8, sp, idx]]]], 0],
                                [ret, ['fix-word', [shl, idx, 3]]]
                            ],
                            ['set!', '__a__', ['and', '__a__', ['-', '__a__', 1]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            36,
            ['__a__', '__b__', '__body__'],
            [
                'let*',
                [
                    [-70, '__a__'],
                    ['$x2', safe_b, [shr, ['-', vn, lo], 3], lim_b, [select, ['<', nb, safe_b], nb, safe_b], bi, 0],
                    [cur, ptr, ['ptr+', vp, [shl, lo, 3]]]
                ],
                [
                    while,
                    ['<', bi, lim_b],
                    [
                        'let*',
                        [
                            [mb, i64, [zext, i64, [loadx, i8, mp, bi, 1, 0]]],
                            [x0, [vec, f64, 2], [vload, [vec, f64, 2], cur, 0]],
                            [x1, [vec, f64, 2], [vload, [vec, f64, 2], cur, 16]],
                            [x2, [vec, f64, 2], [vload, [vec, f64, 2], cur, 32]],
                            [x3, [vec, f64, 2], [vload, [vec, f64, 2], cur, 48]],
                            [-70, '__b__']
                        ],
                        [
                            storex,
                            i8,
                            dp,
                            bi,
                            1,
                            0,
                            [trunc, i8, ['and', mb, ['or', ['$x20', m0, m1, 2], ['$x20', [shl, m2, 4], m3, 6]]]]
                        ],
                        ['set!', cur, ['ptr+', cur, 64]],
                        ['set!', bi, ['+', bi, 1]]
                    ]
                ],
                [38, '__body__']
            ]
        ],
        [
            37,
            ['__a__', '__b__', '__body__'],
            [
                'let*',
                [
                    [-70, '__a__'],
                    ['$x2', safe_b, [shr, ['-', vn, lo], 3], lim_b, [select, ['<', nb, safe_b], nb, safe_b], bi, 0],
                    [cur, ptr, ['ptr+', vp, [shl, lo, 3]]]
                ],
                [
                    while,
                    ['<', bi, lim_b],
                    [
                        'let*',
                        [
                            [mb, i64, [zext, i64, [loadx, i8, mp, bi, 1, 0]]],
                            [x0, [vec, f64, 4], [vload, [vec, f64, 4], cur, 0]],
                            [x1, [vec, f64, 4], [vload, [vec, f64, 4], cur, 32]],
                            [-70, '__b__']
                        ],
                        [storex, i8, dp, bi, 1, 0, [trunc, i8, ['and', mb, ['or', m0, [shl, m1, 4]]]]],
                        ['set!', cur, ['ptr+', cur, 64]],
                        ['set!', bi, ['+', bi, 1]]
                    ]
                ],
                [vzeroupper],
                [38, '__body__']
            ]
        ],
        [
            38,
            ['__body__'],
            [
                while,
                ['<', bi, nb],
                [
                    '$x9',
                    [mb, [zext, i64, [loadx, i8, mp, bi, 1, 0]], base, ['+', lo, [shl, bi, 3]], ob, 0],
                    [
                        while,
                        ['!=', mb, 0],
                        [
                            '$x8',
                            [tz, [ctz, mb], idx, ['+', base, tz]],
                            ['if', ['u>=', idx, vn], [tailcall, "rt_prim_oob"]],
                            '__body__',
                            ['set!', mb, ['and', mb, ['-', mb, 1]]]
                        ]
                    ],
                    [storex, i8, dp, bi, 1, 0, [trunc, i8, ob]]
                ],
                ['set!', bi, ['+', bi, 1]]
            ]
        ],
        [
            39,
            ['__v__'],
            [
                'and',
                [vmask, [vor, [vgt, '__v__', vmn], [veq, '__v__', vmn]]],
                [vmask, [vor, [vgt, vmx, '__v__'], [veq, '__v__', vmx]]]
            ]
        ],
        [
            49,
            ['__v__', '__n__'],
            [
                ['$x23', '__v__', ['*', [load, i64, q, '__n__'], p2]],
                ['$x9', [true, [shr, '__v__', 33]], ['set!', '__v__', ['*', ['$x28', '__v__', 31, true], p1]]]
            ]
        ],
        [
            50,
            ['__v__'],
            [
                [
                    '$x10',
                    '__v__',
                    ['*', '__v__', p2],
                    h,
                    ['$x22', ['xor', h, ['*', ['$x28', '__v__', 31, [shr, '__v__', 33]], p1]], p1, -8796714831421723037]
                ]
            ]
        ],
        [
            51,
            ['__v__', '__n__'],
            [
                [
                    'set!',
                    '__v__',
                    ['*', [rotr32, ['+', '__v__', ['*', ['$x29', q, '__n__'], -2048144777]], 19], -1640531535]
                ]
            ]
        ],
        [
            52,
            ['__s__', '__a__', '__b__', '__w__', '__l__', '__r__'],
            [
                ['__s__', [vec, f32, 8], [vadd, '__a__', '__b__']],
                [
                    '__w__',
                    [vec, f64, 4],
                    [
                        vadd,
                        [vwiden, [vec, f64, 4], [vget, [vec, f32, 4], '__s__', 0]],
                        [vwiden, [vec, f64, 4], [vget, [vec, f32, 4], '__s__', 1]]
                    ]
                ],
                ['__l__', [vec, f64, 2], [vget, [vec, f64, 2], '__w__', 0]],
                ['__r__', [vec, f64, 2], [vget, [vec, f64, 2], '__w__', 1]]
            ]
        ],
        [
            53,
            ['__a__', '__b__', '__p__'],
            [
                [
                    '$x10',
                    '__a__',
                    [vfma, [vload, [vec, f32, 8], '__p__', 0], q0, '__a__'],
                    '__b__',
                    [vfma, [vload, [vec, f32, 8], '__p__', 32], q1, '__b__']
                ]
            ]
        ],
        [
            55,
            ['__a__', '__b__', '__d__'],
            [
                'let*',
                [-52, sv, '__a__', '__b__', wv, lo2, hi2],
                [vzeroupper],
                [
                    'let',
                    [[hv, [vec, f64, 2], [vadd, lo2, hi2]]],
                    ['set!', '__d__', [fadd, [vget, f64, hv, 0], [vget, f64, hv, 1]]]
                ]
            ]
        ]
    ].

%% Numeric AIR routine/sub-form templates for w1_data_bytes (part 4).
% local
xa_air_rt_w1d_bntmpl_4() ->
    [
        [
            56,
            [
                '__w__',
                '__a1__',
                '__a2__',
                '__b1__',
                '__b2__',
                '__hit__',
                '__tail__',
                '__ret__',
                '__slow__',
                '__r1__'
            ],
            [
                'let*',
                [
                    ['$x2', z, ['and', first, 0], ca, '__a1__', cb, '__a2__'],
                    [va, [vec, i8, '__w__'], [vbcast, [vec, i8, '__w__'], ca]],
                    [vb, [vec, i8, '__w__'], [vbcast, [vec, i8, '__w__'], cb]],
                    ['$x2', i, 0, hit, 0]
                ],
                [
                    while,
                    ['<=', ['+', i, '__w__'], slen],
                    [
                        'let*',
                        [[v, [vec, i8, '__w__'], [vload, [vec, i8, '__w__'], sp, i]], [m, [vec, i8, '__w__'], '__b1__']],
                        '__hit__'
                    ],
                    ['$x23', i, '__w__']
                ],
                [
                    'if',
                    ['and', ['==', hit, 0], ['<', i, slen]],
                    [
                        'let*',
                        [
                            [last, i64, ['-', slen, '__w__']],
                            [v, [vec, i8, '__w__'], [vload, [vec, i8, '__w__'], sp, last]],
                            [m, [vec, i8, '__w__'], '__b1__']
                        ],
                        '__tail__'
                    ]
                ],
                ['if', ['==', hit, 0], '__ret__'],
                [
                    '$x8',
                    [totb, ['and', ['+', slen, 24], -8], cur, ['hp-get'], nxt, ['+', cur, totb]],
                    ['if', ['or', ['u>=', slen, 262144], ['u<', nxt, cur], ['u>', nxt, ['hl-get']]], '__slow__'],
                    ['hp-set', nxt],
                    [
                        'let',
                        [[pp, ptr, ['i64->ptr', cur]], [op, ptr, ['i64->ptr', ['+', cur, 16]]], [c, i64, 0]],
                        ['$x3', pp, 0, ['or', [shl, totb, 8], 16], 8, slen],
                        [store, i64, ['i64->ptr', ['+', cur, totb]], -8, 0],
                        [
                            while,
                            ['<=', ['+', c, '__w__'], i],
                            [vstore, [vec, i8, '__w__'], op, c, [vload, [vec, i8, '__w__'], sp, c]],
                            ['$x23', c, '__w__']
                        ],
                        [
                            'if',
                            ['<', c, i],
                            [
                                '$x9',
                                [k, ['if', ['>=', i, '__w__'], ['-', i, '__w__'], 0]],
                                [vstore, [vec, i8, '__w__'], op, k, [vload, [vec, i8, '__w__'], sp, k]]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [cnot32, i64, ['or', 223, z]],
                                [vnot32, [vec, i8, '__w__'], [vbcast, [vec, i8, '__w__'], cnot32]],
                                [j, i64, i]
                            ],
                            [
                                while,
                                ['<=', ['+', j, '__w__'], slen],
                                [
                                    'let*',
                                    [[v, [vec, i8, '__w__'], [vload, [vec, i8, '__w__'], sp, j]], [m, [vec, i8, '__w__'], '__b1__']],
                                    [vstore, [vec, i8, '__w__'], op, j, '__b2__']
                                ],
                                ['$x23', j, '__w__']
                            ],
                            [
                                'if',
                                ['<', j, slen],
                                [
                                    'let*',
                                    [
                                        [k, i64, ['-', slen, '__w__']],
                                        [v, [vec, i8, '__w__'], [vload, [vec, i8, '__w__'], sp, k]],
                                        [m, [vec, i8, '__w__'], '__b1__']
                                    ],
                                    [vstore, [vec, i8, '__w__'], op, k, '__b2__']
                                ]
                            ]
                        ],
                        '__r1__'
                    ]
                ]
            ]
        ],
        [
            58,
            ['__v__', '__a__', '__b__'],
            [
                'if',
                ['==', tg, 2],
                '__a__',
                [
                    'if',
                    ['and', ['==', tg, 5], ['==', ['and', [load, i64, ['i64->ptr', '__v__'], -5], 248], 248]],
                    '__b__',
                    [tailcall, "rt_w1d_err_not_str_val"]
                ]
            ]
        ],
        [
            62,
            ['__v__', '__n__'],
            [
                [
                    'set!',
                    '__v__',
                    [vfma, [vload, [vec, f32, 4], pa, '__n__'], [vload, [vec, f32, 4], pq, '__n__'], '__v__']
                ]
            ]
        ],
        [
            65,
            ['__v__', '__a__', '__op__'],
            [
                [
                    '$x9',
                    ['__v__', ['$x5', sp, '__a__']],
                    ['$x14', ['__op__', ['$x5', lut, '__v__'], 0], ['fix-word', [shl, '__a__', 3]]]
                ]
            ]
        ],
        [
            67,
            ['__v__', '__a__'],
            [['set!', '__v__', [fadd, '__v__', [fmul, qv, ['f32->f64', [load, f32, '__a__', 0]]]]]]
        ],
        [
            68,
            ['__v__', '__ret__'],
            [
                ['if', ['u>', '__v__', 32], '__ret__'],
                [
                    'if',
                    ['!=', '__v__', 32],
                    ['if', ['and', ['!=', '__v__', 10], ['and', ['!=', '__v__', 9], ['!=', '__v__', 13]]], '__ret__']
                ]
            ]
        ],
        [
            69,
            ['__v__', '__a__'],
            [
                ['$x14', ['u>', '__v__', 32], ['fix-word', [shl, '__a__', 3]]],
                [
                    '$x14',
                    ['and', ['!=', '__v__', 10], ['and', ['!=', '__v__', 9], ['!=', '__v__', 13]]],
                    ['fix-word', [shl, '__a__', 3]]
                ]
            ]
        ],
        [70, ['__a__'], '__a__'],
        [
            72,
            ['__v__', '__a__'],
            [['__v__', i64, [sext, i64, [loadx, i32, ['i64->ptr', idp], '__a__', 4, 0]]]]
        ],
        [73, ['__v__', '__a__'], [['__v__', ptr, ['i64->ptr', ['+', fp, ['*', '__a__', rb4]]]]]],
        [
            74,
            ['__v__', '__a__'],
            [['set!', '__v__', [fadd, [vget, f64, '__a__', 0], [vget, f64, '__a__', 1]]]]
        ],
        [
            76,
            ['__a__', '__p__'],
            [['set!', '__a__', [vfma, [vload, [vec, f32, 8], '__p__', 0], q0, '__a__']]]
        ],
        [79, ['__v__', '__a__', '__b__'], ['or', [shl, '__v__', '__a__'], [shr, '__v__', '__b__']]],
        [
            83,
            ['__a__', '__b__'],
            [fadd, '__a__', [fmul, [loadx, f64, ap, '__b__', 8, 0], [loadx, f64, bp, '__b__', 8, 0]]]
        ],
        [
            84,
            ['__p__'],
            [
                ['$x3', ['i64->ptr', '__p__'], 0, ['or', [shl, totb, 8], 56], 8, nb],
                ['if', ['>', nb, 0], [memset, ['i64->ptr', ['+', '__p__', 16]], [trunc, i8, 0], [shl, nb, 3]]]
            ]
        ],
        [
            85,
            ['__a__', '__b__'],
            [
                [
                    storex,
                    f64,
                    '__a__',
                    g,
                    8,
                    0,
                    [fadd, [loadx, f64, '__a__', g, 8, 0], [loadx, f64, '__b__', i, 8, 0]]
                ]
            ]
        ],
        [
            91,
            ['__v__', '__a__', '__b__'],
            [
                '$x9',
                ['__v__', ['$x5', ['i64->ptr', ws], ['+', lo, '__a__']]],
                [
                    'if',
                    [
                        'or',
                        ['u>', '__v__', 32],
                        ['and', ['!=', '__v__', 32], ['!=', '__v__', 10], ['!=', '__v__', 9], ['!=', '__v__', 13]]
                    ],
                    [ret, ['fix-word', [shl, '__b__', 3]]]
                ]
            ]
        ]
    ].

%% Numeric AIR routine/sub-form templates for w1_data_bytes (part 5).
% local
xa_air_rt_w1d_bntmpl_5() ->
    [
        [
            104,
            nil,
            [
                windows,
                [
                    '$x9',
                    [
                        has,
                        [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0],
                        rb4,
                        [shl, rs, 2],
                        lim16,
                        ['and', dim, -16],
                        i,
                        0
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
                            [
                                'let*',
                                [
                                    [sv, [vec, f32, 8], [vadd, a0, a1]],
                                    [
                                        wv,
                                        [vec, f64, 4],
                                        [
                                            vadd,
                                            [vwiden, [vec, f64, 4], [vget, [vec, f32, 4], sv, 0]],
                                            [vwiden, [vec, f64, 4], [vget, [vec, f32, 4], sv, 1]]
                                        ]
                                    ],
                                    [lo2, [vec, f64, 2], [vget, [vec, f64, 2], wv, 0]],
                                    [hi2, [vec, f64, 2], [vget, [vec, f64, 2], wv, 1]]
                                ],
                                [vzeroupper],
                                [
                                    'let',
                                    [[hv, [vec, f64, 2], [vadd, lo2, hi2]]],
                                    ['set!', da, [fadd, [vget, f64, hv, 0], [vget, f64, hv, 1]]]
                                ]
                            ],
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
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 1).
% local
xa_air_rt_w1d_bgrp_1() ->
    [
        [
            routine,
            "rt_w1d_bytes_byte_slow",
            [[x, val]],
            val,
            [
                '$x8',
                [
                    w,
                    ['val->i64', x],
                    n,
                    ['if', ['==', ['and', w, 7], 0], [sar, w, 3], [call, "rt_w1d_val_to_low_u64", x]],
                    b,
                    ['and', n, 255]
                ],
                [
                    impl,
                    [
                        wasm32,
                        [ret, ['i64->val', ['or', ['+', ['val->i64', [data, "rt_d_byte_strs"]], ['*', b, 24]], 2]]]
                    ],
                    [
                        portable,
                        [
                            'let',
                            [[tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_bss_str_cache"]], 0]]],
                            ['if', ['==', tbl, 0], [tailcall, "rt_w1d_byte_str_init_ng", b]],
                            [ret, ['i64->val', ['or', ['+', ['+', tbl, 2400], ['*', b, 24]], 2]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_byte",
            [[x, val]],
            val,
            [
                'let',
                [[w, i64, ['val->i64', x]]],
                ['$x16', ['!=', ['and', w, 7], 0], "rt_w1d_bytes_byte_slow", x],
                [
                    '$x9',
                    [b, ['and', [sar, w, 3], 255]],
                    [
                        impl,
                        [
                            wasm32,
                            [ret, ['i64->val', ['or', ['+', ['val->i64', [data, "rt_d_byte_strs"]], ['*', b, 24]], 2]]]
                        ],
                        [
                            portable,
                            [
                                'let',
                                [[tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_bss_str_cache"]], 0]]],
                                ['if', ['==', tbl, 0], [tailcall, "rt_w1d_byte_str_init_ng", b]],
                                [ret, ['i64->val', ['or', ['+', ['+', tbl, 2400], ['*', b, 24]], 2]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [routine, "rt_w1d_bytes_u32_slow", 1, 24, 6160, 4, [[store, i64, pp, 16, ['and', v, 4294967295]]]],
        [
            routine,
            "rt_b_bytes_u32",
            2,
            24,
            "rt_w1d_bytes_u32_slow",
            6160,
            4,
            [[store, i64, pp, 16, ['and', [sar, w, 3], 4294967295]]]
        ],
        [routine, "rt_w1d_bytes_u64_slow", 1, 32, 8208, 8, [['$x3', pp, 16, v, 24, 0]]],
        [
            routine,
            "rt_b_bytes_u64",
            2,
            32,
            "rt_w1d_bytes_u64_slow",
            8208,
            8,
            [['$x3', pp, 16, [sar, w, 3], 24, 0]]
        ],
        [
            routine,
            "rt_b_bytes_concat",
            [[lst, val]],
            val,
            ['$x16', ['==', ['tc-load', sandbox], 2], "rt_w1d_string_join_sb", lst, [data, "rt_d_empty"]],
            [tailcall, "rt_w1d_join_nosep", lst]
        ],
        [
            routine,
            "rt_b_bytes_u32_at",
            0,
            4,
            [ret, ['fix-word', [shl, ['$x29', ['i64->ptr', ['+', ws, o]], 14], 3]]]
        ],
        [
            routine,
            "rt_b_bytes_u64_at",
            0,
            8,
            [
                '$x9',
                [u, [load, i64, ['i64->ptr', ['+', ws, o]], 14]],
                ['if', ['==', [shr, u, 60], 0], [ret, ['fix-word', [shl, u, 3]]]],
                [tailcall, "rt_w1d_alloc_big2", 1, u]
            ]
        ],
        [
            routine,
            "rt_b_bytes_i64_at",
            0,
            8,
            [
                '$x8',
                [v, [load, i64, ['i64->ptr', ['+', ws, o]], 14], sv, [shl, v, 3]],
                ['$x14', ['==', [sar, sv, 3], v], ['fix-word', sv]],
                [tailcall, "rt_w1d_i64_to_val", v]
            ]
        ],
        [
            routine,
            "rt_w1d_find_non_ascii_sb",
            [[s, val], [pos, i64], [n, i64]],
            '->',
            [val],
            [
                '$x9',
                [mask, -9187201950435737472],
                [
                    while,
                    ['<', pos, n],
                    ['call-void', "rt_w1d_sb_charge", 1],
                    [
                        'let',
                        [
                            ['end', i64, ['if', ['u>', ['-', n, pos], 64], ['+', pos, 64], n]],
                            [p, ptr, ['i64->ptr', ['+', ['val->i64', s], 14]]]
                        ],
                        [
                            while,
                            ['u>=', ['-', 'end', pos], 8],
                            ['$x12', ['and', [load, i64, p, pos], mask], [break]],
                            ['set!', pos, ['+', pos, 8]]
                        ],
                        [
                            while,
                            ['<', pos, 'end'],
                            ['$x14', ['u>=', ['$x5', p, pos], 128], ['fix-word', [shl, pos, 3]]],
                            ['set!', pos, ['+', pos, 1]]
                        ]
                    ]
                ],
                [ret, ['fix-word', [shl, n, 3]]]
            ]
        ],
        [
            routine,
            "rt_b_bytes_find_non_ascii",
            [[s, val], [start, val]],
            val,
            [
                '$x9',
                [ws, ['val->i64', s], wi, ['val->i64', start]],
                ['if', ['!=', ['and', ws, 7], 2], [tailcall, "rt_w1d_err_not_str_val"]],
                ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                [
                    '$x8',
                    [n, [load, i64, ['i64->ptr', ws], 6], pos, [sar, wi, 3]],
                    ['if', ['or', ['<', pos, 0], ['>', pos, n]], [tailcall, "rt_prim_oob_val"]],
                    ['$x16', ['==', ['tc-load', sandbox], 2], "rt_w1d_find_non_ascii_sb", s, pos, n],
                    ['if', ['==', pos, n], [ret, ['fix-word', [shl, n, 3]]]],
                    [
                        'let',
                        [[sp, ptr, ['i64->ptr', ['+', ws, 14]]]],
                        [
                            impl,
                            [
                                'x86-64',
                                [
                                    '$x16',
                                    [
                                        'and',
                                        ['>=', ['-', n, pos], 64],
                                        ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]
                                    ],
                                    "rt_w1x_find_non_ascii_avx",
                                    sp,
                                    pos,
                                    n
                                ],
                                [
                                    progn,
                                    [
                                        while,
                                        ['<=', ['+', pos, 32], n],
                                        [
                                            'let',
                                            [
                                                [v0, [vec, i8, 16], [vload, [vec, i8, 16], sp, pos]],
                                                [v1, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['+', pos, 16]]]
                                            ],
                                            [
                                                '$x12',
                                                [vmask, [vor, v0, v1]],
                                                [
                                                    '$x9',
                                                    [m0, [vmask, v0]],
                                                    ['if', ['!=', m0, 0], [ret, ['fix-word', [shl, ['+', pos, [ctz, m0]], 3]]]],
                                                    [ret, ['fix-word', [shl, ['+', ['+', pos, 16], [ctz, [vmask, v1]]], 3]]]
                                                ]
                                            ]
                                        ],
                                        ['set!', pos, ['+', pos, 32]]
                                    ],
                                    [
                                        'if',
                                        ['<=', ['+', pos, 16], n],
                                        [
                                            '$x9',
                                            [m, [vmask, [vload, [vec, i8, 16], sp, pos]]],
                                            ['if', ['!=', m, 0], [ret, ['fix-word', [shl, ['+', pos, [ctz, m]], 3]]]],
                                            ['set!', pos, ['+', pos, 16]]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['and', ['<', pos, n], ['>=', n, 16]],
                                        [
                                            '$x8',
                                            [last, ['-', n, 16], m, [shr, [vmask, [vload, [vec, i8, 16], sp, last]], ['-', pos, last]]],
                                            ['if', ['!=', m, 0], [ret, ['fix-word', [shl, ['+', pos, [ctz, m]], 3]]]],
                                            [ret, ['fix-word', [shl, n, 3]]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                aarch64,
                                [
                                    while,
                                    ['<=', ['+', pos, 32], n],
                                    [
                                        'let',
                                        [
                                            [v0, [vec, i8, 16], [vload, [vec, i8, 16], sp, pos]],
                                            [v1, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['+', pos, 16]]]
                                        ],
                                        [
                                            'if',
                                            ['<', [vred, min, [vor, v0, v1]], 0],
                                            [
                                                '$x9',
                                                [m0, [vmask, v0]],
                                                ['if', ['!=', m0, 0], [ret, ['fix-word', [shl, ['+', pos, [ctz, m0]], 3]]]],
                                                [ret, ['fix-word', [shl, ['+', ['+', pos, 16], [ctz, [vmask, v1]]], 3]]]
                                            ]
                                        ]
                                    ],
                                    ['set!', pos, ['+', pos, 32]]
                                ],
                                [
                                    'if',
                                    ['<=', ['+', pos, 16], n],
                                    [
                                        'let',
                                        [[v, [vec, i8, 16], [vload, [vec, i8, 16], sp, pos]]],
                                        ['$x14', ['<', [vred, min, v], 0], ['fix-word', [shl, ['+', pos, [ctz, [vmask, v]]], 3]]],
                                        ['set!', pos, ['+', pos, 16]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['and', ['<', pos, n], ['>=', n, 16]],
                                    [
                                        'let*',
                                        [[last, i64, ['-', n, 16]], [v, [vec, i8, 16], [vload, [vec, i8, 16], sp, last]]],
                                        [
                                            'if',
                                            ['<', [vred, min, v], 0],
                                            [
                                                '$x9',
                                                [m, [shr, [vmask, v], ['-', pos, last]]],
                                                ['if', ['!=', m, 0], [ret, ['fix-word', [shl, ['+', pos, [ctz, m]], 3]]]]
                                            ]
                                        ],
                                        [ret, ['fix-word', [shl, n, 3]]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            '$x9',
                            [mask, -9187201950435737472],
                            [
                                while,
                                ['<=', ['+', pos, 8], n],
                                ['$x12', ['and', [load, i64, sp, pos], mask], [break]],
                                ['set!', pos, ['+', pos, 8]]
                            ]
                        ],
                        [
                            while,
                            ['<', pos, n],
                            ['if', ['u>=', [zext, i64, [load, i8, sp, pos]], 128], [ret, ['fix-word', [shl, pos, 3]]]],
                            ['set!', pos, ['+', pos, 1]]
                        ],
                        [ret, ['fix-word', [shl, n, 3]]]
                    ]
                ]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 2).
% local
xa_air_rt_w1d_bgrp_2() ->
    [
        [
            routine,
            "rt_w1d_bytes_patch_u32_slow",
            [[s, val], [o, i64], [val_v, val]],
            '->',
            [val],
            [
                'let',
                [[slen, i64, [load, i64, ['i64->ptr', ['val->i64', s]], 6]]],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, slen, 6]]]],
                [
                    'let*',
                    [
                        [
                            '$x2',
                            wv,
                            ['val->i64', val_v],
                            uv,
                            ['if', ['==', ['and', wv, 7], 0], [sar, wv, 3], [call, "rt_w1d_val_to_low_u64", val_v]]
                        ],
                        [out, val, [call, "rt_str_alloc_any", slen]],
                        ['$x2', oo, ['-', ['val->i64', out], 2], os, ['-', ['val->i64', s], 2]]
                    ],
                    [memcpy, ['i64->ptr', ['+', oo, 16]], ['i64->ptr', ['+', os, 16]], slen],
                    [store, i32, ['i64->ptr', ['+', ['+', oo, 16], o]], 0, [trunc, i32, uv]],
                    [ret, out]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_bytes_patch_copy_long",
            [['$x7', cur, ws, slen, o, uv]],
            val,
            [memcpy, ['i64->ptr', ['+', cur, 16]], ['i64->ptr', ['+', ws, 14]], slen],
            [store, i32, ['i64->ptr', ['+', ['+', cur, 16], o]], 0, [trunc, i32, uv]],
            [ret, ['i64->val', ['or', cur, 2]]]
        ],
        [
            routine,
            "rt_w1d_bytes_patch_fill",
            [['$x7', cur, ws, slen, o, uv]],
            val,
            [
                'let',
                [
                    [dp, ptr, ['i64->ptr', ['+', cur, 16]]],
                    [sp, ptr, ['i64->ptr', ['+', ws, 14]]],
                    ['rem', i64, slen]
                ],
                [
                    'if',
                    ['>=', 'rem', 8],
                    [
                        progn,
                        [store, i64, dp, ['-', 'rem', 8], [load, i64, sp, ['-', 'rem', 8]]],
                        [
                            while,
                            ['>', 'rem', 8],
                            [store, i64, dp, 0, [load, i64, sp, 0]],
                            ['$x10', dp, ['ptr+', dp, 8], sp, ['ptr+', sp, 8]],
                            ['set!', 'rem', ['-', 'rem', 8]]
                        ]
                    ],
                    [
                        progn,
                        [store, i32, dp, 0, [load, i32, sp, 0]],
                        [store, i32, dp, ['-', 'rem', 4], [load, i32, sp, ['-', 'rem', 4]]]
                    ]
                ],
                [store, i32, ['i64->ptr', ['+', ['+', cur, 16], o]], 0, [trunc, i32, uv]],
                [ret, ['i64->val', ['or', cur, 2]]]
            ]
        ],
        [
            routine,
            "rt_b_bytes_patch_u32",
            [[s, val], [off, val], [val_v, val]],
            val,
            [
                '$x9',
                [ws, ['val->i64', s], wo, ['val->i64', off], wv, ['val->i64', val_v]],
                ['if', ['!=', ['and', ws, 7], 2], [tailcall, "rt_w1d_err_not_str_val"]],
                ['if', ['!=', ['and', wo, 7], 0], [tailcall, "rt_prim_oob_val"]],
                [
                    '$x9',
                    [o, [sar, wo, 3], slen, [load, i64, ['i64->ptr', ws], 6]],
                    ['if', ['or', ['<', o, 0], ['>', o, ['-', slen, 4]]], [tailcall, "rt_prim_oob_val"]],
                    [
                        '$x16',
                        ['or', ['!=', ['and', wv, 7], 0], ['==', ['tc-load', sandbox], 2]],
                        "rt_w1d_bytes_patch_u32_slow",
                        ['i64->val', ws],
                        o,
                        ['i64->val', wv]
                    ],
                    [
                        '$x8',
                        [totb, ['and', ['+', slen, 24], -8], cur, ['hp-get'], nxt, ['+', cur, totb]],
                        [
                            '$x16',
                            ['or', ['u<', nxt, cur], ['u>', nxt, ['hl-get']]],
                            "rt_w1d_bytes_patch_u32_slow",
                            ['i64->val', ws],
                            o,
                            ['i64->val', wv]
                        ],
                        ['hp-set', nxt],
                        [
                            'let',
                            [[pp, ptr, ['i64->ptr', cur]]],
                            ['$x3', pp, 0, ['or', [shl, totb, 8], 16], 8, slen],
                            ['$x4', pp, ['+', 16, slen], 0]
                        ],
                        ['$x16', ['u>', slen, 64], "rt_w1d_bytes_patch_copy_long", cur, ws, slen, o, [sar, wv, 3]],
                        [tailcall, "rt_w1d_bytes_patch_fill", cur, ws, slen, o, [sar, wv, 3]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_u16_at",
            0,
            2,
            [ret, ['fix-word', [shl, [zext, i64, [load, i16, ['i64->ptr', ['+', ws, o]], 14]], 3]]]
        ],
        [
            routine,
            "rt_b_bytes_u56_at",
            0,
            7,
            [ret, ['fix-word', [shl, [shr, ['$x6', ['+', ws, o], 13], 8], 3]]]
        ],
        [
            routine,
            "rt_b_bytes_u16be_at",
            0,
            2,
            [
                ret,
                [
                    'fix-word',
                    [shl, ['and', [zext, i64, [bswap32, [load, i32, ['i64->ptr', ['+', ws, o]], 12]]], 65535], 3]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_u32be_at",
            0,
            4,
            [ret, ['fix-word', [shl, [zext, i64, [bswap32, [load, i32, ['i64->ptr', ['+', ws, o]], 14]]], 3]]]
        ],
        [
            routine,
            "rt_w1d_strbuf_word_commit",
            [[out, val], ['$x7', v, k, n]],
            val,
            [
                'let',
                [[p, ptr, ['i64->ptr', ['val->i64', out]]]],
                [
                    'if',
                    ['==', k, 8],
                    [store, i64, p, ['+', n, 19], v],
                    [
                        'if',
                        ['==', k, 7],
                        [
                            progn,
                            [store, i32, p, ['+', n, 19], [trunc, i32, v]],
                            [store, i32, p, ['+', n, 22], [trunc, i32, [shr, v, 24]]]
                        ],
                        [
                            'if',
                            ['==', k, 4],
                            [store, i32, p, ['+', n, 19], [trunc, i32, v]],
                            [store, i16, p, ['+', n, 19], [trunc, i16, v]]
                        ]
                    ]
                ],
                [store, i64, p, 3, ['+', n, k]],
                [ret, out]
            ]
        ],
        [
            routine,
            "rt_w1d_strbuf_push_word",
            [[sb, val], [x, val], ['$x7', k, unique]],
            val,
            [
                '$x9',
                [v, [call, "rt_w1d_val_to_low_u64", x]],
                [
                    'let-mv',
                    [[out, val], [n, i64]],
                    [call, "rt_w1d_strbuf_reserve", sb, k, unique],
                    [tailcall, "rt_w1d_strbuf_word_commit", out, v, k, n]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_strbuf_push_word_fbip",
            [[sb, val], [x, val], [k, i64]],
            val,
            [
                '$x9',
                [wx, ['val->i64', x], ws, ['val->i64', sb]],
                [
                    '$x16',
                    ['or', ['!=', ['and', wx, 7], 0], ['!=', ['and', ws, 7], 5], ['==', ['tc-load', sandbox], 2]],
                    "rt_w1d_strbuf_push_word",
                    sb,
                    x,
                    k,
                    1
                ],
                [
                    'let',
                    [[p, ptr, ['i64->ptr', ws]]],
                    ['$x16', ['!=', ['and', [load, i64, p, -5], 248], 208], "rt_w1d_strbuf_push_word", sb, x, k, 1],
                    [
                        'let',
                        [[n, i64, [load, i64, p, 3]]],
                        [
                            '$x16',
                            ['or', ['u>', ['+', n, k], [load, i64, p, 11]], ['==', [call, "rt_w1d_strbuf_writable", sb], 0]],
                            "rt_w1d_strbuf_push_word",
                            sb,
                            x,
                            k,
                            1
                        ],
                        [tailcall, "rt_w1d_strbuf_word_commit", sb, [sar, wx, 3], k, n]
                    ]
                ]
            ]
        ],
        [routine, "rt_b_strbuf_push_u16", 3, 2],
        [routine, "rt_fbip_strbuf_push_u16", 4, 2],
        [routine, "rt_b_strbuf_push_u32", 3, 4],
        [routine, "rt_fbip_strbuf_push_u32", 4, 4],
        [routine, "rt_b_strbuf_push_u56", 3, 7],
        [routine, "rt_fbip_strbuf_push_u56", 4, 7],
        [routine, "rt_b_strbuf_push_u64", 3, 8],
        [routine, "rt_fbip_strbuf_push_u64", 4, 8],
        [routine, "rt_b_bytes_f64_at", 0, 8, ['$x27', [load, f64, ['i64->ptr', ['+', ws, o]], 14]]],
        [
            routine,
            "rt_b_bytes_f32_at",
            0,
            4,
            ['$x27', ['f32->f64', [load, f32, ['i64->ptr', ['+', ws, o]], 14]]]
        ],
        [
            routine,
            "rt_b_bytes_f64be_at",
            0,
            8,
            ['$x27', ['bits->f64', [bswap64, [load, i64, ['i64->ptr', ['+', ws, o]], 14]]]]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 3).
% local
xa_air_rt_w1d_bgrp_3() ->
    [
        [
            routine,
            "rt_w1d_ascii_case_slow",
            [[s, val], [first, i64], [hit_i, i64]],
            '->',
            [val],
            [
                'let',
                [[slen, i64, [load, i64, ['i64->ptr', ['val->i64', s]], 6]]],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_sb_charge", ['+', 1, [shr, slen, 6]]]],
                [
                    'if',
                    ['<', hit_i, 0],
                    [
                        'let',
                        [[sp, ptr, ['i64->ptr', ['+', ['val->i64', s], 14]]], [i, i64, 0]],
                        [
                            while,
                            ['<', i, slen],
                            ['$x11', ['u<', ['-', [zext, i64, [load, i8, sp, i]], first], 26], ['set!', hit_i, i], [break]],
                            ['set!', i, ['+', i, 1]]
                        ],
                        ['if', ['<', hit_i, 0], [ret, s]]
                    ]
                ],
                [
                    'let',
                    [[out, val, [nil]]],
                    [
                        'if',
                        ['u>=', slen, 262144],
                        [
                            'let*',
                            [
                                ['$x2', tb, ['and', ['+', slen, 24], -8], p, [call, "rt_w1s_pfree_large_alloc", tb]],
                                [pp, ptr, ['i64->ptr', p]]
                            ],
                            ['$x3', pp, 0, ['$x28', tb, 8, 16], 8, slen],
                            [store, i64, ['i64->ptr', ['+', p, tb]], -8, 0],
                            ['set!', out, ['i64->val', ['or', p, 2]]]
                        ],
                        ['set!', out, [call, "rt_str_alloc_any", slen]]
                    ],
                    [
                        'let',
                        [
                            [op, ptr, ['i64->ptr', ['+', ['val->i64', out], 14]]],
                            [sp2, ptr, ['i64->ptr', ['+', ['val->i64', s], 14]]],
                            [j, i64, hit_i]
                        ],
                        ['if', ['>', hit_i, 0], [memcpy, op, sp2, hit_i]],
                        [
                            impl,
                            [
                                'x86-64',
                                [
                                    'let',
                                    [
                                        [voff, [vec, i8, 16], [vbcast, [vec, i8, 16], ['-', 128, first]]],
                                        [vlim, [vec, i8, 16], [vbcast, [vec, i8, 16], -102]],
                                        [vnot32, [vec, i8, 16], [vbcast, [vec, i8, 16], -33]]
                                    ],
                                    [
                                        while,
                                        ['<=', ['+', j, 16], slen],
                                        [
                                            'let*',
                                            [
                                                [v, [vec, i8, 16], [vload, [vec, i8, 16], sp2, j]],
                                                [m, [vec, i8, 16], [vgt, vlim, [vadd, v, voff]]]
                                            ],
                                            [vstore, [vec, i8, 16], op, j, [vxor, v, [vxor, [vor, m, vnot32], vnot32]]]
                                        ],
                                        ['set!', j, ['+', j, 16]]
                                    ]
                                ]
                            ],
                            [
                                aarch64,
                                [
                                    'let',
                                    [
                                        [voff, [vec, i8, 16], [vbcast, [vec, i8, 16], ['-', 128, first]]],
                                        [vlim, [vec, i8, 16], [vbcast, [vec, i8, 16], -102]],
                                        [vnot32, [vec, i8, 16], [vbcast, [vec, i8, 16], -33]]
                                    ],
                                    [
                                        while,
                                        ['<=', ['+', j, 16], slen],
                                        [
                                            'let*',
                                            [
                                                [v, [vec, i8, 16], [vload, [vec, i8, 16], sp2, j]],
                                                [m, [vec, i8, 16], [vgt, vlim, [vadd, v, voff]]]
                                            ],
                                            [vstore, [vec, i8, 16], op, j, [vxor, v, [vxor, [vor, m, vnot32], vnot32]]]
                                        ],
                                        ['set!', j, ['+', j, 16]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            while,
                            ['<', j, slen],
                            [
                                '$x9',
                                [c, ['$x5', sp2, j]],
                                ['$x4', op, j, ['if', ['u<', ['-', c, first], 26], ['xor', c, 32], c]]
                            ],
                            ['set!', j, ['+', j, 1]]
                        ],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1x_ascii_case_avx",
            [[s, val], [first, i64], [slen, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                impl,
                [
                    'x86-64',
                    [
                        'let',
                        [[sp, ptr, ['i64->ptr', ['+', ['val->i64', s], 14]]]],
                        [
                            56,
                            32,
                            first,
                            ['+', first, 25],
                            [vor, [vgt, va, v], [vgt, v, vb]],
                            [vxor, v, [vxor, [vor, m, vnot32], [veq, va, va]]],
                            ['$x11', ['!=', [vmask, m], 4294967295], ['set!', hit, 1], [break]],
                            ['if', ['!=', [vmask, m], 4294967295], [progn, ['$x10', i, last, hit, 1]]],
                            [progn, [vzeroupper], [ret, s]],
                            [progn, [vzeroupper], [tailcall, "rt_w1d_ascii_case_slow", s, first, i]],
                            [progn, [vzeroupper], [ret, ['i64->val', ['or', cur, 2]]]]
                        ]
                    ]
                ],
                [portable, [tailcall, "rt_w1d_ascii_case_slow", s, first, -1]]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 4).
% local
xa_air_rt_w1d_bgrp_4() ->
    [
        [
            routine,
            "rt_w1d_ascii_case",
            [[s, val], [first, i64]],
            val,
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w1d_ascii_case_slow", s, first, -1]],
            [
                'let*',
                [
                    ['$x2', ws, ['val->i64', s], slen, [load, i64, ['i64->ptr', ws], 6]],
                    [sp, ptr, ['i64->ptr', ['+', ws, 14]]]
                ],
                ['if', ['==', slen, 0], [ret, s]],
                [
                    impl,
                    [
                        'x86-64',
                        [
                            '$x16',
                            ['and', ['>=', slen, 64], ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]],
                            "rt_w1x_ascii_case_avx",
                            s,
                            first,
                            slen
                        ],
                        [
                            'if',
                            ['>=', slen, 16],
                            [
                                56,
                                16,
                                ['-', 128, first],
                                ['or', 154, z],
                                [vgt, vb, [vadd, v, va]],
                                [vxor, v, [vxor, [vor, m, vnot32], vnot32]],
                                [
                                    impl,
                                    [aarch64, ['$x11', ['<', [vred, min, m], 0], ['set!', hit, 1], [break]]],
                                    [portable, ['$x12', [vmask, m], [progn, ['set!', hit, 1], [break]]]]
                                ],
                                [
                                    impl,
                                    [aarch64, ['$x11', ['<', [vred, min, m], 0], ['$x10', i, last, hit, 1]]],
                                    [portable, ['$x12', [vmask, m], [progn, ['$x10', i, last, hit, 1]]]]
                                ],
                                [ret, s],
                                [tailcall, "rt_w1d_ascii_case_slow", s, first, i],
                                [ret, ['i64->val', ['or', cur, 2]]]
                            ]
                        ]
                    ],
                    [
                        aarch64,
                        [
                            'if',
                            ['>=', slen, 16],
                            [
                                56,
                                16,
                                ['-', 128, first],
                                ['or', 154, z],
                                [vgt, vb, [vadd, v, va]],
                                [vxor, v, [vxor, [vor, m, vnot32], vnot32]],
                                [
                                    impl,
                                    [aarch64, ['$x11', ['<', [vred, min, m], 0], ['set!', hit, 1], [break]]],
                                    [portable, ['$x12', [vmask, m], [progn, ['set!', hit, 1], [break]]]]
                                ],
                                [
                                    impl,
                                    [aarch64, ['$x11', ['<', [vred, min, m], 0], ['$x10', i, last, hit, 1]]],
                                    [portable, ['$x12', [vmask, m], [progn, ['$x10', i, last, hit, 1]]]]
                                ],
                                [ret, s],
                                [tailcall, "rt_w1d_ascii_case_slow", s, first, i],
                                [ret, ['i64->val', ['or', cur, 2]]]
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [['$x2', i, 0, hit, 0]],
                    [
                        while,
                        ['<', i, slen],
                        ['$x11', ['u<', ['-', [zext, i64, [load, i8, sp, i]], first], 26], ['set!', hit, 1], [break]],
                        ['set!', i, ['+', i, 1]]
                    ],
                    ['if', ['==', hit, 0], [ret, s]],
                    [
                        '$x8',
                        [totb, ['and', ['+', slen, 24], -8], cur, ['hp-get'], nxt, ['+', cur, totb]],
                        [
                            'if',
                            ['or', ['u>=', slen, 262144], ['u<', nxt, cur], ['u>', nxt, ['hl-get']]],
                            [tailcall, "rt_w1d_ascii_case_slow", s, first, i]
                        ],
                        ['hp-set', nxt],
                        [
                            'let',
                            [[pp, ptr, ['i64->ptr', cur]], [op, ptr, ['i64->ptr', ['+', cur, 16]]], [j, i64, 0]],
                            ['$x3', pp, 0, ['or', [shl, totb, 8], 16], 8, slen],
                            [store, i64, ['i64->ptr', ['+', cur, totb]], -8, 0],
                            [while, ['<', j, i], [store, i8, op, j, [load, i8, sp, j]], ['set!', j, ['+', j, 1]]],
                            [
                                while,
                                ['<', j, slen],
                                [
                                    'let',
                                    [[c, i64, [zext, i64, [load, i8, sp, j]]]],
                                    ['$x4', op, j, ['if', ['u<', ['-', c, first], 26], ['xor', c, 32], c]]
                                ],
                                ['set!', j, ['+', j, 1]]
                            ],
                            [ret, ['i64->val', ['or', cur, 2]]]
                        ]
                    ]
                ]
            ]
        ],
        [routine, "rt_b_bytes_ascii_upcase", 6, 97],
        [routine, "rt_b_bytes_ascii_downcase", 6, 65],
        [
            routine,
            "rt_w1d_xxh_entry",
            [[s, val], [start, val], ['end', val], [seed, val], [mode, i64]],
            val,
            [
                '$x9',
                [
                    ws,
                    ['val->i64', s],
                    ta,
                    ['and', ['val->i64', start], 7],
                    tb,
                    ['and', ['val->i64', 'end'], 7],
                    tk,
                    ['and', ['val->i64', seed], 7]
                ],
                ['if', ['!=', ['and', ws, 7], 2], [tailcall, "rt_w1d_err_not_str_val"]],
                [
                    'if',
                    [
                        'or',
                        ['or', ['and', ['!=', ta, 0], ['!=', ta, 6]], ['and', ['!=', tb, 0], ['!=', tb, 6]]],
                        ['and', ['!=', tk, 0], ['!=', tk, 6]]
                    ],
                    [tailcall, "rt_w1d_err_not_num_val"]
                ],
                ['$x12', ['or', ta, tb], [tailcall, "rt_prim_oob_val"]],
                [
                    '$x9',
                    [lo, [sar, ['val->i64', start], 3], hi, [sar, ['val->i64', 'end'], 3]],
                    [
                        'if',
                        ['or', ['or', ['<', lo, 0], ['<', hi, lo]], ['>', hi, [load, i64, ['i64->ptr', ws], 6]]],
                        [tailcall, "rt_prim_oob_val"]
                    ],
                    [
                        '$x9',
                        [k, ['if', ['==', tk, 0], [sar, ['val->i64', seed], 3], [call, "rt_w1d_val_to_low_u64", seed]]],
                        [
                            'if',
                            ['==', ['tc-load', sandbox], 2],
                            ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['-', hi, lo], 6]]]
                        ],
                        [
                            'let',
                            [[p, ptr, ['i64->ptr', ['+', ['val->i64', s], ['+', lo, 14]]]]],
                            [
                                '$x14',
                                ['==', mode, 0],
                                ['fix-word', [shl, [call, "rt_w1d_xxh32_core", p, ['-', hi, lo], ['and', k, 4294967295]], 3]]
                            ],
                            [
                                '$x9',
                                [h, [call, "rt_w1d_xxh64_core", p, ['-', hi, lo], k, -7046029288634856825, -4417276706812531889]],
                                ['$x14', ['==', mode, 2], ['fix-word', [shl, ['and', h, 4294967295], 3]]],
                                [tailcall, "rt_w1d_u64_to_val", h]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [routine, "rt_b_bytes_xxh32", 7, 0],
        [routine, "rt_b_bytes_xxh64", 7, 1],
        [routine, "rt_b_bytes_xxh64_low", 7, 2],
        [
            routine,
            "rt_w1d_xxh32_core",
            [[p, ptr], ['$x7', n, k]],
            i64,
            [
                'let',
                [[h, i64, ['+', k, 374761393]], [q, ptr, p], [m, i64, n]],
                [
                    'if',
                    ['>=', n, 16],
                    [
                        '$x9',
                        [v1, ['+', k, 606290984], v2, ['+', k, 2246822519], v3, k, v4, ['+', k, 1640531535], c, [shr, n, 4]],
                        [
                            while,
                            ['>', c, 0],
                            [-51, v1, 0, v2, 4, v3, 8, v4, 12],
                            ['set!', q, ['ptr+', q, 16]],
                            ['$x24', c, 1]
                        ],
                        [
                            '$x10',
                            h,
                            ['$x40', [rotr32, v1, 31], [rotr32, v2, 25], ['+', [rotr32, v3, 20], [rotr32, v4, 14]]],
                            m,
                            ['and', n, 15]
                        ]
                    ]
                ],
                ['$x23', h, n],
                [
                    while,
                    ['>=', m, 4],
                    [
                        '$x10',
                        h,
                        ['*', [rotr32, ['+', h, ['*', ['$x29', q, 0], -1028477379]], 15], 668265263],
                        q,
                        ['ptr+', q, 4]
                    ],
                    ['$x24', m, 4]
                ],
                [
                    while,
                    ['>', m, 0],
                    [
                        '$x10',
                        h,
                        ['*', [rotr32, ['+', h, ['*', ['$x5', q, 0], 374761393]], 21], -1640531535],
                        q,
                        ['ptr+', q, 1]
                    ],
                    ['set!', m, ['-', m, 1]]
                ],
                [
                    '$x10',
                    h,
                    ['and', h, 4294967295],
                    h,
                    ['and', ['*', ['xor', h, [shr, h, 15]], -2048144777], 4294967295],
                    h,
                    ['and', ['*', ['xor', h, [shr, h, 13]], -1028477379], 4294967295]
                ],
                [ret, ['xor', h, [shr, h, 16]]]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 5).
% local
xa_air_rt_w1d_bgrp_5() ->
    [
        [
            routine,
            "rt_w1d_xxh64_core",
            [[p, ptr], ['$x7', n, k, p1, p2]],
            i64,
            [
                'let',
                [[h, i64, ['+', k, 2870177450012600261]], [q, ptr, p], [m, i64, n]],
                [
                    'if',
                    ['>=', n, 32],
                    [
                        '$x9',
                        [v1, ['$x40', k, p1, p2], v2, ['+', k, p2], v3, k, v4, ['-', k, p1], c, [shr, n, 6]],
                        [
                            while,
                            ['>', c, 0],
                            [-49, v1, 0, v2, 8, v3, 16, v4, 24, v1, 32, v2, 40, v3, 48, v4, 56],
                            ['set!', q, ['ptr+', q, 64]],
                            ['$x24', c, 1]
                        ],
                        ['$x12', ['and', n, 32], [progn, [-49, v1, 0, v2, 8, v3, 16, v4, 24], ['set!', q, ['ptr+', q, 32]]]],
                        ['set!', h, ['$x40', [79, v1, 1, 63], [79, v2, 7, 57], ['+', [79, v3, 12, 52], [79, v4, 18, 46]]]],
                        [-50, v1, v2, v3, v4],
                        ['set!', m, ['and', n, 31]]
                    ]
                ],
                ['$x23', h, n],
                [
                    while,
                    ['>=', m, 8],
                    [
                        '$x9',
                        [w, ['*', [load, i64, q, 0], p2]],
                        [
                            '$x10',
                            h,
                            ['xor', h, ['*', [79, w, 31, 33], p1]],
                            h,
                            ['$x22', [79, h, 27, 37], p1, -8796714831421723037]
                        ]
                    ],
                    ['set!', q, ['ptr+', q, 8]],
                    ['$x24', m, 8]
                ],
                [
                    '$x11',
                    ['>=', m, 4],
                    [
                        '$x10',
                        h,
                        ['xor', h, ['*', ['$x29', q, 0], p1]],
                        h,
                        ['$x22', [79, h, 23, 41], p2, 1609587929392839161],
                        q,
                        ['ptr+', q, 4]
                    ],
                    ['$x24', m, 4]
                ],
                [
                    while,
                    ['>', m, 0],
                    [
                        '$x10',
                        h,
                        ['xor', h, ['*', ['$x5', q, 0], 2870177450012600261]],
                        h,
                        ['*', [79, h, 11, 53], p1],
                        q,
                        ['ptr+', q, 1]
                    ],
                    ['set!', m, ['-', m, 1]]
                ],
                [
                    '$x10',
                    h,
                    ['*', ['xor', h, [shr, h, 33]], p2],
                    h,
                    ['*', ['xor', h, [shr, h, 29]], 1609587929392839161]
                ],
                [ret, ['xor', h, [shr, h, 32]]]
            ]
        ],
        [
            routine,
            "rt_w1d_strbuf_push_raw",
            [[sb, val], ['$x7', v, k, unique]],
            val,
            [
                'let-mv',
                [[out, val], [n, i64]],
                [call, "rt_w1d_strbuf_reserve", sb, k, unique],
                [tailcall, "rt_w1d_strbuf_word_commit", out, v, k, n]
            ]
        ],
        [
            routine,
            "rt_w1d_strbuf_push_raw_fbip",
            [[sb, val], ['$x7', v, k]],
            val,
            [
                '$x9',
                [ws, ['val->i64', sb]],
                [
                    '$x16',
                    ['or', ['!=', ['and', ws, 7], 5], ['==', ['tc-load', sandbox], 2]],
                    "rt_w1d_strbuf_push_raw",
                    sb,
                    v,
                    k,
                    1
                ],
                [
                    'let',
                    [[p, ptr, ['i64->ptr', ws]]],
                    ['$x16', ['!=', ['and', [load, i64, p, -5], 248], 208], "rt_w1d_strbuf_push_raw", sb, v, k, 1],
                    [
                        'let',
                        [[n, i64, [load, i64, p, 3]]],
                        [
                            '$x16',
                            ['or', ['u>', ['+', n, k], [load, i64, p, 11]], ['==', [call, "rt_w1d_strbuf_writable", sb], 0]],
                            "rt_w1d_strbuf_push_raw",
                            sb,
                            v,
                            k,
                            1
                        ],
                        [tailcall, "rt_w1d_strbuf_word_commit", sb, v, k, n]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_strbuf_push_f64",
            5,
            x,
            [tailcall, "rt_w1d_strbuf_push_raw", sb, ['f64->bits', [call, "rt_w1d_val_to_f64", x]], 8, 0]
        ],
        [
            routine,
            "rt_fbip_strbuf_push_f64",
            5,
            x,
            [tailcall, "rt_w1d_strbuf_push_raw_fbip", sb, ['f64->bits', [call, "rt_w1d_val_to_f64", x]], 8]
        ],
        [
            routine,
            "rt_w1d_f32_push_bits",
            [[x, val]],
            i64,
            [
                'let',
                [[tg, i64, ['and', ['val->i64', x], 7]]],
                ['$x14', ['or', ['==', tg, 0], ['==', tg, 6]], [zext, i64, [call, "rt_w1d_val_to_f32_bits", x]]],
                [ret, [zext, i64, ['f32->bits', ['f64->f32', [call, "rt_w1d_val_to_f64", x]]]]]
            ]
        ],
        [
            routine,
            "rt_b_strbuf_push_f32",
            5,
            x,
            [tailcall, "rt_w1d_strbuf_push_raw", sb, [call, "rt_w1d_f32_push_bits", x], 4, 0]
        ],
        [
            routine,
            "rt_fbip_strbuf_push_f32",
            5,
            x,
            [tailcall, "rt_w1d_strbuf_push_raw_fbip", sb, [call, "rt_w1d_f32_push_bits", x], 4]
        ],
        [
            routine,
            "rt_w1d_find_byte_words",
            [[sp, ptr], [start, i64], [slen, i64], [target, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                impl,
                [
                    'x86-64',
                    [
                        '$x16',
                        [
                            'and',
                            ['>=', ['-', slen, start], 64],
                            ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]
                        ],
                        "rt_w1x_find_byte_avx",
                        sp,
                        start,
                        slen,
                        target
                    ],
                    [tailcall, "rt_w1x_find_byte_sse", sp, start, slen, target]
                ],
                [
                    aarch64,
                    ['$x16', ['>=', ['-', slen, start], 16], "rt_w1x_find_byte_sse", sp, start, slen, target],
                    [
                        '$x8',
                        [
                            pos,
                            start,
                            lim,
                            ['-', slen, 8],
                            ones,
                            72340172838076673,
                            highs,
                            -9187201950435737472,
                            pat,
                            ['*', target, ones]
                        ],
                        [
                            while,
                            ['<=', pos, lim],
                            [
                                '$x8',
                                [x, ['xor', [load, i64, sp, pos], pat], hz, ['and', ['and', ['-', x, ones], ['xor', x, -1]], highs]],
                                ['if', ['!=', hz, 0], [ret, ['fix-word', [shl, ['+', pos, [shr, [ctz, hz], 3]], 3]]]],
                                ['set!', pos, ['+', pos, 8]]
                            ]
                        ],
                        [
                            while,
                            ['<', pos, slen],
                            ['if', ['==', [zext, i64, [load, i8, sp, pos]], target], [ret, ['fix-word', [shl, pos, 3]]]],
                            ['set!', pos, ['+', pos, 1]]
                        ],
                        [ret, ['i64->val', -8]]
                    ]
                ],
                [
                    portable,
                    [
                        '$x8',
                        [
                            pos,
                            start,
                            lim,
                            ['-', slen, 8],
                            ones,
                            72340172838076673,
                            highs,
                            -9187201950435737472,
                            pat,
                            ['*', target, ones]
                        ],
                        [
                            while,
                            ['<=', pos, lim],
                            [
                                '$x8',
                                [x, ['xor', [load, i64, sp, pos], pat], hz, ['and', ['and', ['-', x, ones], ['xor', x, -1]], highs]],
                                ['if', ['!=', hz, 0], [ret, ['fix-word', [shl, ['+', pos, [shr, [ctz, hz], 3]], 3]]]],
                                ['set!', pos, ['+', pos, 8]]
                            ]
                        ],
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
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 6).
% local
xa_air_rt_w1d_bgrp_6() ->
    [
        [
            routine,
            "rt_w1d_find_byte_short",
            [[sp, ptr], ['$x7', p1, slen, target]],
            val,
            [
                impl,
                [
                    'x86-64',
                    [
                        'if',
                        ['<=', ['+', p1, 16], slen],
                        [
                            'let*',
                            [
                                [vt, [vec, i8, 16], [vbcast, [vec, i8, 16], target]],
                                [m0, i64, [vmask, [veq, [vload, [vec, i8, 16], sp, p1], vt]]]
                            ],
                            ['$x14', ['!=', m0, 0], ['fix-word', [shl, ['+', p1, [ctz, m0]], 3]]],
                            [
                                '$x9',
                                [pos, ['+', p1, 16], cap, ['+', p1, 144]],
                                ['$x15', ['>', cap, slen], cap, slen],
                                [
                                    while,
                                    ['<=', ['+', pos, 32], cap],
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
                                    ['<=', ['+', pos, 16], cap],
                                    [
                                        'let',
                                        [[m1, i64, [vmask, [veq, [vload, [vec, i8, 16], sp, pos], vt]]]],
                                        ['if', ['!=', m1, 0], [ret, ['fix-word', [shl, ['+', pos, [ctz, m1]], 3]]]],
                                        ['set!', pos, ['+', pos, 16]]
                                    ]
                                ],
                                ['if', ['==', pos, slen], [ret, ['i64->val', -8]]],
                                [
                                    'if',
                                    ['<', ['-', slen, pos], 16],
                                    [
                                        '$x8',
                                        [
                                            last,
                                            ['-', slen, 16],
                                            mt,
                                            [shr, [vmask, [veq, [vload, [vec, i8, 16], sp, last], vt]], ['-', pos, last]]
                                        ],
                                        [ret, ['if', ['!=', mt, 0], ['fix-word', [shl, ['+', pos, [ctz, mt]], 3]], ['i64->val', -8]]]
                                    ]
                                ],
                                [tailcall, "rt_w1d_find_byte_words", sp, pos, slen, target]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['<', ['-', slen, p1], 8],
                        [
                            '$x9',
                            [pos, p1],
                            [
                                while,
                                ['<', pos, slen],
                                ['if', ['==', [zext, i64, [load, i8, sp, pos]], target], [ret, ['fix-word', [shl, pos, 3]]]],
                                ['set!', pos, ['+', pos, 1]]
                            ],
                            [ret, ['i64->val', -8]]
                        ]
                    ],
                    [tailcall, "rt_w1d_find_byte_words", sp, p1, slen, target]
                ],
                [
                    aarch64,
                    [
                        'if',
                        ['<=', ['+', p1, 16], slen],
                        [
                            'let*',
                            [
                                [vt, [vec, i8, 16], [vbcast, [vec, i8, 16], target]],
                                [e0, [vec, i8, 16], [veq, [vload, [vec, i8, 16], ['ptr+', sp, p1], 0], vt]]
                            ],
                            ['$x14', ['!=', [vred, min, e0], 0], ['fix-word', [shl, ['+', p1, [ctz, [vmask, e0]]], 3]]],
                            [
                                '$x9',
                                [p2, ['+', p1, 16]],
                                ['if', ['==', p2, slen], [ret, ['i64->val', -8]]],
                                [
                                    'if',
                                    ['<=', ['+', p2, 16], slen],
                                    [
                                        'let',
                                        [[e1, [vec, i8, 16], [veq, [vload, [vec, i8, 16], ['ptr+', sp, p2], 0], vt]]],
                                        ['$x12', [vred, min, e1], [ret, ['fix-word', [shl, ['+', p2, [ctz, [vmask, e1]]], 3]]]],
                                        ['if', ['==', ['+', p2, 16], slen], [ret, ['i64->val', -8]]],
                                        [tailcall, "rt_w1d_find_byte_words", sp, ['+', p2, 16], slen, target]
                                    ]
                                ],
                                [tailcall, "rt_w1d_find_byte_words", sp, p2, slen, target]
                            ]
                        ]
                    ],
                    [tailcall, "rt_w1d_find_byte_words", sp, p1, slen, target]
                ],
                [
                    portable,
                    ['$x16', ['>', ['+', p1, 8], slen], "rt_w1d_find_byte_words", sp, p1, slen, target],
                    [
                        '$x8',
                        [
                            ones,
                            72340172838076673,
                            pat,
                            ['*', target, ones],
                            x0,
                            ['xor', [load, i64, sp, p1], pat],
                            hz0,
                            ['and', ['and', ['-', x0, ones], ['xor', x0, -1]], -9187201950435737472]
                        ],
                        ['$x14', ['!=', hz0, 0], ['fix-word', [shl, ['+', p1, [shr, [ctz, hz0], 3]], 3]]],
                        [tailcall, "rt_w1d_find_byte_words", sp, ['+', p1, 8], slen, target]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_find_byte",
            [[s, val], [start, val], [byte_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                '$x9',
                [ws, ['val->i64', s], wstart, ['val->i64', start], wb, ['val->i64', byte_v]],
                [
                    '$x16',
                    [
                        'or',
                        ['!=', ['and', ['or', ['+', ws, 6], ['or', wstart, wb]], 7], 0],
                        ['==', ['tc-load', sandbox], 2]
                    ],
                    "rt_w1d_bytes_find_byte_full",
                    ['i64->val', ws],
                    ['i64->val', wstart],
                    ['i64->val', wb]
                ],
                [
                    '$x9',
                    [pos, [sar, wstart, 3], slen, [load, i64, ['i64->ptr', ws], 6]],
                    [
                        'if',
                        ['u>=', pos, slen],
                        [
                            'if',
                            ['<', pos, 0],
                            [tailcall, "rt_w1d_bytes_find_byte_full", ['i64->val', ws], ['i64->val', wstart], ['i64->val', wb]],
                            [ret, ['i64->val', -8]]
                        ]
                    ],
                    [
                        tailcall,
                        "rt_w1d_find_byte_short",
                        ['i64->ptr', ['+', ws, 14]],
                        pos,
                        slen,
                        ['and', [sar, wb, 3], 255]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_skip_ws",
            [[s, val], [start, val]],
            val,
            [
                '$x9',
                [ws, ['val->i64', s], wstart, ['val->i64', start]],
                [
                    '$x16',
                    ['or', ['!=', ['and', ['or', ['+', ws, 6], wstart], 7], 0], ['==', ['tc-load', sandbox], 2]],
                    "rt_w1d_bytes_skip_ws_full",
                    ['i64->val', ws],
                    ['i64->val', wstart]
                ],
                [
                    '$x9',
                    [pos, [sar, wstart, 3], slen, [load, i64, ['i64->ptr', ws], 6]],
                    [
                        'if',
                        ['u>=', pos, slen],
                        [
                            'if',
                            ['<', pos, 0],
                            [tailcall, "rt_w1d_bytes_skip_ws_full", ['i64->val', ws], ['i64->val', wstart]],
                            [ret, ['fix-word', [shl, slen, 3]]]
                        ]
                    ],
                    ['$x9', [b0, ['$x5', ['i64->ptr', ws], ['+', pos, 14]]], [-68, b0, [ret, ['i64->val', wstart]]]],
                    [
                        '$x9',
                        [pos1, ['+', pos, 1]],
                        ['if', ['>=', pos1, slen], [ret, ['fix-word', [shl, slen, 3]]]],
                        [
                            '$x9',
                            [b1, ['$x5', ['i64->ptr', ws], ['+', pos, 15]]],
                            [-68, b1, [ret, ['i64->val', ['+', wstart, 8]]]]
                        ],
                        [
                            '$x9',
                            [pos2, ['+', pos, 2]],
                            ['if', ['>=', pos2, slen], [ret, ['fix-word', [shl, slen, 3]]]],
                            [
                                impl,
                                [
                                    'x86-64',
                                    [
                                        'let',
                                        [[sp, ptr, ['i64->ptr', ['+', ws, 14]]]],
                                        [
                                            'if',
                                            ['<=', ['+', pos2, 16], slen],
                                            [
                                                'let*',
                                                [
                                                    [vsp, [vec, i8, 16], [vload, [vec, i8, 16], ['i64->ptr', ['val->i64', [data, "rt_d_simd_ws"]]], 96]],
                                                    [m, i64, ['xor', [vmask, [veq, [vload, [vec, i8, 16], sp, pos2], vsp]], 65535]]
                                                ],
                                                [
                                                    '$x12',
                                                    m,
                                                    [
                                                        '$x8',
                                                        [p0, ['+', pos2, [ctz, m]], b, ['$x5', sp, p0]],
                                                        [-69, b, p0],
                                                        [tailcall, "rt_w1d_skip_ws_rest", ['+', ws, 14], ['+', p0, 1], slen]
                                                    ]
                                                ],
                                                [tailcall, "rt_w1d_skip_ws_rest", ['+', ws, 14], ['+', pos2, 16], slen]
                                            ]
                                        ],
                                        [tailcall, "rt_w1d_skip_ws_rest", ['+', ws, 14], pos2, slen]
                                    ]
                                ],
                                [portable, [tailcall, "rt_w1d_skip_ws_rest", ['+', ws, 14], pos2, slen]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 7).
% local
xa_air_rt_w1d_bgrp_7() ->
    [
        [
            routine,
            "rt_w1d_skip_ws_rest",
            [['$x7', sp_i, pos, slen]],
            val,
            [
                'let',
                [[sp, ptr, ['i64->ptr', sp_i]]],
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
                                    [vsp, [vec, i8, 16], [vload, [vec, i8, 16], ['i64->ptr', ['val->i64', [data, "rt_d_simd_ws"]]], 96]],
                                    [m0, i64, ['xor', [vmask, [veq, [vload, [vec, i8, 16], sp, pos], vsp]], 65535]]
                                ],
                                [
                                    '$x12',
                                    m0,
                                    [
                                        '$x8',
                                        [p0, ['+', pos, [ctz, m0]], b0, ['$x5', sp, p0]],
                                        [-69, b0, p0],
                                        ['set!', pos, ['+', p0, 1]]
                                    ],
                                    ['set!', pos, ['+', pos, 16]]
                                ],
                                [
                                    'if',
                                    ['<=', ['+', pos, 16], slen],
                                    [
                                        '$x9',
                                        [nonsp, 0],
                                        [
                                            while,
                                            ['==', 1, 1],
                                            [
                                                '$x9',
                                                [m, ['xor', [vmask, [veq, [vload, [vec, i8, 16], sp, pos], vsp]], 65535]],
                                                [
                                                    '$x13',
                                                    m,
                                                    ['set!', pos, ['+', pos, 16]],
                                                    [
                                                        progn,
                                                        ['$x23', pos, [ctz, m]],
                                                        [
                                                            'let',
                                                            [[b, i64, [zext, i64, [load, i8, sp, pos]]]],
                                                            [-69, b, pos],
                                                            ['set!', pos, ['+', pos, 1]],
                                                            ['$x23', nonsp, 1],
                                                            [
                                                                '$x16',
                                                                [
                                                                    'and',
                                                                    ['>=', nonsp, 2],
                                                                    ['>=', ['-', slen, pos], 32],
                                                                    ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]
                                                                ],
                                                                "rt_w1x_skip_ws_avx",
                                                                sp,
                                                                pos,
                                                                slen
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            ['if', ['>', ['+', pos, 16], slen], [break]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            while,
                            ['<', pos, slen],
                            ['let', [[b, i64, [zext, i64, [load, i8, sp, pos]]]], [-68, b, [ret, ['fix-word', [shl, pos, 3]]]]],
                            ['set!', pos, ['+', pos, 1]]
                        ],
                        [ret, ['fix-word', [shl, slen, 3]]]
                    ],
                    [aarch64, ['$x16', ['>=', ['-', slen, pos], 16], "rt_w1x_skip_ws_avx", sp, pos, slen]]
                ],
                [
                    'let',
                    [
                        [lut, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_lut_ws"]]]],
                        ['$x2', lim8, ['-', slen, 7], lim4, ['-', slen, 3]]
                    ],
                    [
                        while,
                        ['and', ['<', pos, lim8], ['==', [load, i64, sp, pos], 2314885530818453536]],
                        ['set!', pos, ['+', pos, 8]]
                    ],
                    [24, '=='],
                    [while, ['<', pos, slen], [-65, c, pos, '=='], ['set!', pos, ['+', pos, 1]]],
                    [ret, ['fix-word', [shl, slen, 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_scan_atom",
            [[s, val], [start, val]],
            val,
            [
                '$x9',
                [ws, ['val->i64', s], wstart, ['val->i64', start]],
                [
                    '$x16',
                    ['or', ['!=', ['and', ['or', ['+', ws, 6], wstart], 7], 0], ['==', ['tc-load', sandbox], 2]],
                    "rt_w1d_bytes_scan_atom_full",
                    ['i64->val', ws],
                    ['i64->val', wstart]
                ],
                [
                    'let',
                    [[slen, i64, [load, i64, ['i64->ptr', ws], 6]], [sp, ptr, ['i64->ptr', ['+', ws, 14]]], [w, i64, 0]],
                    [
                        'let',
                        [[pos, i64, [sar, wstart, 3]]],
                        [
                            'if',
                            ['u>=', pos, slen],
                            [
                                'if',
                                ['<', wstart, 0],
                                [tailcall, "rt_w1d_bytes_scan_atom_full", ['i64->val', ws], ['i64->val', wstart]],
                                [ret, ['fix-word', [shl, slen, 3]]]
                            ]
                        ],
                        [
                            'if',
                            ['>', ['+', pos, 8], slen],
                            [
                                'let',
                                [[lut, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_lut_delim"]]]]],
                                [
                                    while,
                                    ['<', pos, slen],
                                    ['$x12', ['$x5', lut, [zext, i64, [load, i8, sp, pos]]], [ret, ['fix-word', [shl, pos, 3]]]],
                                    ['set!', pos, ['+', pos, 1]]
                                ],
                                [ret, ['fix-word', [shl, slen, 3]]]
                            ]
                        ],
                        ['set!', w, [load, i64, sp, pos]]
                    ],
                    [
                        '$x9',
                        [m, ['or', w, ['-', w, 3255307777713450285]]],
                        [
                            '$x9',
                            [x1, ['xor', w, 4268070197446523707]],
                            ['set!', m, ['or', m, ['and', ['-', x1, 72340172838076673], ['xor', x1, -1]]]]
                        ],
                        [
                            '$x9',
                            [x2, ['xor', w, 6944656592455360608]],
                            [
                                'set!',
                                m,
                                ['and', ['or', m, ['and', ['-', x2, 72340172838076673], ['xor', x2, -1]]], -9187201950435737472]
                            ]
                        ],
                        ['$x16', ['==', m, 0], "rt_w1d_scan_atom_rest", sp, ['+', [sar, wstart, 3], 8], slen],
                        [
                            '$x8',
                            [k8, ['and', [ctz, m], 56], b, ['$x21', w, k8, 255]],
                            [
                                '$x11',
                                ['or', ['u>=', b, 64], ['==', ['$x21', 576482214255011328, b, 1], 0]],
                                ['$x14', ['==', b, 96], ['i64->val', ['+', wstart, k8]]],
                                ['set!', m, ['and', m, ['-', m, 1]]],
                                [
                                    'let',
                                    [[lut, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_lut_delim"]]]]],
                                    [
                                        while,
                                        ['!=', m, 0],
                                        [
                                            '$x9',
                                            [k2, ['and', [ctz, m], 56]],
                                            ['$x12', ['$x5', lut, ['$x21', w, k2, 255]], [ret, ['i64->val', ['+', wstart, k2]]]],
                                            ['set!', m, ['and', m, ['-', m, 1]]]
                                        ]
                                    ]
                                ],
                                [tailcall, "rt_w1d_scan_atom_rest", sp, ['+', [sar, wstart, 3], 8], slen]
                            ],
                            [ret, ['i64->val', ['+', wstart, k8]]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 8).
% local
xa_air_rt_w1d_bgrp_8() ->
    [
        [
            routine,
            "rt_w1d_scan_atom_rest",
            [[sp, ptr], ['$x7', pos, slen]],
            val,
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
                                [ak, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_simd_atom_k"]]]],
                                [k211, [vec, i8, 16], [vload, [vec, i8, 16], ak, 0]],
                                [k59, [vec, i8, 16], [vload, [vec, i8, 16], ak, 32]],
                                [k96, [vec, i8, 16], [vload, [vec, i8, 16], ak, 64]],
                                [v0, [vec, i8, 16], [vload, [vec, i8, 16], sp, pos]],
                                [m0, i64, [vmask, [vor, [vor, [vadd, v0, k211], v0], [vor, [veq, v0, k59], [veq, v0, k96]]]]]
                            ],
                            [32, m0, idx0],
                            ['set!', pos, ['+', pos, 16]],
                            [
                                'if',
                                ['<=', ['+', pos, 16], slen],
                                [
                                    'let*',
                                    [
                                        [v1, [vec, i8, 16], [vload, [vec, i8, 16], sp, pos]],
                                        [m1, i64, [vmask, [vor, [vor, [vadd, v1, k211], v1], [vor, [veq, v1, k59], [veq, v1, k96]]]]]
                                    ],
                                    [32, m1, idx1],
                                    ['set!', pos, ['+', pos, 16]]
                                ]
                            ],
                            [
                                '$x16',
                                [
                                    'and',
                                    ['>=', ['-', slen, pos], 32],
                                    ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]
                                ],
                                "rt_w1x_scan_atom_avx",
                                sp,
                                pos,
                                slen
                            ],
                            [
                                while,
                                ['<=', ['+', pos, 16], slen],
                                [
                                    'let*',
                                    [
                                        [v, [vec, i8, 16], [vload, [vec, i8, 16], sp, pos]],
                                        [m, i64, [vmask, [vor, [vor, [vadd, v, k211], v], [vor, [veq, v, k59], [veq, v, k96]]]]]
                                    ],
                                    [
                                        '$x12',
                                        m,
                                        [
                                            'let',
                                            [[lut, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_lut_delim"]]]]],
                                            [
                                                while,
                                                ['!=', m, 0],
                                                [
                                                    '$x9',
                                                    [idx, ['+', pos, [ctz, m]]],
                                                    [
                                                        'if',
                                                        ['!=', [zext, i64, [load, i8, lut, [zext, i64, [load, i8, sp, idx]]]], 0],
                                                        [ret, ['fix-word', [shl, idx, 3]]]
                                                    ],
                                                    ['set!', m, ['and', m, ['-', m, 1]]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['set!', pos, ['+', pos, 16]]
                                ]
                            ]
                        ]
                    ]
                ],
                [aarch64, ['$x16', ['<=', ['+', pos, 16], slen], "rt_w1x_scan_atom_avx", sp, pos, slen]],
                [
                    portable,
                    [
                        'let',
                        [[c01, i64, 72340172838076673], [lut, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_lut_delim"]]]]],
                        [
                            while,
                            ['<=', ['+', pos, 8], slen],
                            [
                                '$x8',
                                [
                                    w,
                                    [load, i64, sp, pos],
                                    m,
                                    ['or', w, ['-', w, 3255307777713450285]],
                                    x,
                                    ['xor', w, 4268070197446523707]
                                ],
                                [
                                    '$x10',
                                    m,
                                    ['or', m, ['and', ['-', x, c01], ['xor', x, -1]]],
                                    x,
                                    ['xor', w, 6944656592455360608],
                                    m,
                                    ['and', ['or', m, ['and', ['-', x, c01], ['xor', x, -1]]], -9187201950435737472]
                                ],
                                [
                                    '$x13',
                                    m,
                                    ['set!', pos, ['+', pos, 8]],
                                    [
                                        '$x9',
                                        [idx, ['+', pos, [shr, [ctz, m], 3]]],
                                        [
                                            'if',
                                            ['!=', [zext, i64, [load, i8, lut, [zext, i64, [load, i8, sp, idx]]]], 0],
                                            [ret, ['fix-word', [shl, idx, 3]]]
                                        ],
                                        ['set!', pos, ['+', idx, 1]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'let',
                [[lut, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_lut_delim"]]]]],
                [
                    while,
                    ['<', pos, slen],
                    ['$x12', ['$x5', lut, [zext, i64, [load, i8, sp, pos]]], [ret, ['fix-word', [shl, pos, 3]]]],
                    ['set!', pos, ['+', pos, 1]]
                ],
                [ret, ['fix-word', [shl, slen, 3]]]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 9).
% local
xa_air_rt_w1d_bgrp_9() ->
    [
        [
            routine,
            "rt_w1d_json_special",
            [['$x7', sp_i, pos, lim]],
            val,
            [
                'let',
                [[sp, ptr, ['i64->ptr', sp_i]]],
                [
                    impl,
                    [
                        'x86-64',
                        [
                            '$x16',
                            [
                                'and',
                                ['>=', ['-', lim, pos], 64],
                                ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]
                            ],
                            "rt_w1x_json_special_avx",
                            sp,
                            pos,
                            lim
                        ],
                        [
                            'if',
                            ['<=', ['+', pos, 16], lim],
                            [
                                'let',
                                [
                                    [v32, [vec, i8, 16], [vbcast, [vec, i8, 16], 32]],
                                    [qv, [vec, i8, 16], [vbcast, [vec, i8, 16], 34]],
                                    [sv, [vec, i8, 16], [vbcast, [vec, i8, 16], 92]]
                                ],
                                [
                                    while,
                                    ['<=', ['+', pos, 16], lim],
                                    [
                                        'let*',
                                        [[w, [vec, i8, 16], [vload, [vec, i8, 16], sp, pos]], [hit, i64, [vmask, [31, w]]]],
                                        ['$x14', ['!=', hit, 0], ['fix-word', [shl, ['+', pos, [ctz, hit]], 3]]]
                                    ],
                                    ['set!', pos, ['+', pos, 16]]
                                ]
                            ]
                        ]
                    ],
                    [
                        aarch64,
                        [
                            'if',
                            ['<=', ['+', pos, 16], lim],
                            [
                                'let',
                                [
                                    [v32, [vec, i8, 16], [vbcast, [vec, i8, 16], 32]],
                                    [qv, [vec, i8, 16], [vbcast, [vec, i8, 16], 34]],
                                    [sv, [vec, i8, 16], [vbcast, [vec, i8, 16], 92]]
                                ],
                                [
                                    while,
                                    ['<=', ['+', pos, 32], lim],
                                    [
                                        'let*',
                                        [
                                            [w0, [vec, i8, 16], [vload, [vec, i8, 16], sp, pos]],
                                            [w1, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['+', pos, 16]]],
                                            [e0, [vec, i8, 16], [31, w0]],
                                            [e1, [vec, i8, 16], [31, w1]]
                                        ],
                                        [
                                            'if',
                                            ['<', [vred, min, [vor, e0, e1]], 0],
                                            [
                                                'let',
                                                [[m0, i64, [vmask, e0]]],
                                                ['if', ['!=', m0, 0], [ret, ['fix-word', [shl, ['+', pos, [ctz, m0]], 3]]]],
                                                [ret, ['fix-word', [shl, ['+', ['+', pos, 16], [ctz, [vmask, e1]]], 3]]]
                                            ]
                                        ]
                                    ],
                                    ['set!', pos, ['+', pos, 32]]
                                ],
                                [
                                    'if',
                                    ['<=', ['+', pos, 16], lim],
                                    [
                                        'let*',
                                        [[w, [vec, i8, 16], [vload, [vec, i8, 16], sp, pos]], [acc, [vec, i8, 16], [31, w]]],
                                        ['$x14', ['<', [vred, min, acc], 0], ['fix-word', [shl, ['+', pos, [ctz, [vmask, acc]]], 3]]],
                                        ['set!', pos, ['+', pos, 16]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        portable,
                        [
                            while,
                            ['<=', ['+', pos, 8], lim],
                            [
                                '$x8',
                                [
                                    w,
                                    [load, i64, sp, pos],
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
                                ['$x14', ['!=', hit, 0], ['fix-word', [shl, ['+', pos, [shr, [ctz, hit], 3]], 3]]]
                            ],
                            ['set!', pos, ['+', pos, 8]]
                        ]
                    ]
                ],
                [
                    while,
                    ['<', pos, lim],
                    [
                        'let',
                        [[b, i64, [zext, i64, [load, i8, sp, pos]]]],
                        [
                            'if',
                            ['or', ['<', b, 32], ['>=', b, 128], ['==', b, 34], ['==', b, 92]],
                            [ret, ['fix-word', [shl, pos, 3]]]
                        ]
                    ],
                    ['set!', pos, ['+', pos, 1]]
                ],
                [ret, ['fix-word', [shl, lim, 3]]]
            ]
        ],
        [
            routine,
            "rt_w1x_json_special_avx",
            [[sp, ptr], ['$x7', lo, hi]],
            val,
            [
                impl,
                [
                    'x86-64',
                    [
                        'let*',
                        [
                            ['$x2', z, ['and', lo, 0], c32, ['or', 32, z], c34, ['or', 34, z], c92, ['or', 92, z]],
                            [v32, [vec, i8, 32], [vbcast, [vec, i8, 32], c32]],
                            [qv, [vec, i8, 32], [vbcast, [vec, i8, 32], c34]],
                            [sv, [vec, i8, 32], [vbcast, [vec, i8, 32], c92]]
                        ],
                        [
                            while,
                            ['<=', ['+', lo, 64], hi],
                            [
                                'let*',
                                [
                                    [w0, [vec, i8, 32], [vload, [vec, i8, 32], sp, lo]],
                                    [m0, i64, [vmask, [31, w0]]],
                                    [w1, [vec, i8, 32], [vload, [vec, i8, 32], sp, ['+', lo, 32]]],
                                    ['$x2', m1, [vmask, [31, w1]], m, ['$x20', m0, m1, 32]]
                                ],
                                ['$x11', ['!=', m, 0], [vzeroupper], [ret, ['fix-word', [shl, ['+', lo, [ctz, m]], 3]]]]
                            ],
                            ['$x23', lo, 64]
                        ],
                        [
                            'if',
                            ['<=', ['+', lo, 32], hi],
                            [
                                'let*',
                                [[w, [vec, i8, 32], [vload, [vec, i8, 32], sp, lo]], [m, i64, [vmask, [31, w]]]],
                                ['$x11', ['!=', m, 0], [vzeroupper], [ret, ['fix-word', [shl, ['+', lo, [ctz, m]], 3]]]],
                                ['$x23', lo, 32]
                            ]
                        ],
                        [
                            'if',
                            ['<', lo, hi],
                            [
                                'let*',
                                [
                                    [last, i64, ['-', hi, 32]],
                                    [w, [vec, i8, 32], [vload, [vec, i8, 32], sp, last]],
                                    [m, i64, [shr, [vmask, [31, w]], ['-', lo, last]]]
                                ],
                                ['$x11', ['!=', m, 0], [vzeroupper], [ret, ['fix-word', [shl, ['+', lo, [ctz, m]], 3]]]]
                            ]
                        ],
                        [vzeroupper],
                        [ret, ['fix-word', [shl, hi, 3]]]
                    ]
                ],
                [portable, [tailcall, "rt_w1d_json_special", ['ptr->i64', sp], lo, hi]]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 10).
% local
xa_air_rt_w1d_bgrp_10() ->
    [
        [
            routine,
            "rt_b_bytes_find_json_special",
            9,
            1,
            [
                [
                    'let',
                    [[sp, ptr, ['i64->ptr', ['+', ws, 14]]]],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                '$x16',
                                [
                                    'and',
                                    ['>=', ['-', hi, lo], 64],
                                    ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]
                                ],
                                "rt_w1x_json_special_avx",
                                sp,
                                lo,
                                hi
                            ],
                            [
                                'if',
                                ['>=', n, 16],
                                [
                                    'let',
                                    [
                                        [v32, [vec, i8, 16], [vbcast, [vec, i8, 16], 32]],
                                        [qv, [vec, i8, 16], [vbcast, [vec, i8, 16], 34]],
                                        [sv, [vec, i8, 16], [vbcast, [vec, i8, 16], 92]]
                                    ],
                                    [
                                        while,
                                        ['<=', ['+', lo, 32], hi],
                                        [
                                            'let*',
                                            [
                                                [w0, [vec, i8, 16], [vload, [vec, i8, 16], sp, lo]],
                                                [m0, i64, [vmask, [31, w0]]],
                                                [w1, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['+', lo, 16]]],
                                                ['$x2', m1, [vmask, [31, w1]], hit, ['or', m0, [shl, m1, 16]]]
                                            ],
                                            ['if', ['!=', hit, 0], [ret, ['fix-word', [shl, ['+', lo, [ctz, hit]], 3]]]]
                                        ],
                                        ['$x23', lo, 32]
                                    ],
                                    [
                                        'if',
                                        ['<=', ['+', lo, 16], hi],
                                        [
                                            'let*',
                                            [[w, [vec, i8, 16], [vload, [vec, i8, 16], sp, lo]], [hit, i64, [vmask, [31, w]]]],
                                            ['if', ['!=', hit, 0], [ret, ['fix-word', [shl, ['+', lo, [ctz, hit]], 3]]]],
                                            ['set!', lo, ['+', lo, 16]]
                                        ]
                                    ],
                                    ['if', ['==', lo, hi], [ret, ['fix-word', [shl, hi, 3]]]],
                                    [
                                        'let*',
                                        [
                                            [base, i64, [select, ['<=', ['+', lo, 16], n], lo, ['-', n, 16]]],
                                            [w, [vec, i8, 16], [vload, [vec, i8, 16], sp, base]],
                                            [hit, i64, [shr, [vmask, [31, w]], ['-', lo, base]]]
                                        ],
                                        [
                                            '$x12',
                                            hit,
                                            [
                                                '$x9',
                                                [idx, ['+', lo, [ctz, hit]]],
                                                [ret, ['fix-word', [shl, [select, ['<', idx, hi], idx, hi], 3]]]
                                            ]
                                        ],
                                        [ret, ['fix-word', [shl, hi, 3]]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            portable,
                            ['if', ['>=', ['-', hi, lo], 16], [tailcall, "rt_w1d_json_special", ['+', ws, 14], lo, hi]]
                        ]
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
        ],
        [
            routine,
            "rt_b_bytes_skip_json_ws",
            9,
            2,
            [
                [91, b0, 14, lo],
                [
                    '$x9',
                    [p1, ['+', lo, 1]],
                    ['if', ['==', p1, hi], [ret, ['fix-word', [shl, hi, 3]]]],
                    [91, b1, 15, p1],
                    [
                        '$x9',
                        [p2, ['+', lo, 2]],
                        ['if', ['==', p2, hi], [ret, ['fix-word', [shl, hi, 3]]]],
                        [tailcall, "rt_w1d_skip_ws_rest", ['+', ws, 14], p2, hi]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_strbuf_alloc",
            [[cap, i64], [n, i64]],
            '->',
            [val],
            [attrs, noguard],
            ['$x16', ['!=', ['tc-load', 'arena-depth'], 0], "rt_w1d_strbuf_alloc_arena", cap, n],
            [
                '$x8',
                [size, ['and', ['+', cap, 32], -8], cur, ['hp-get'], nxt, ['+', cur, size]],
                [
                    'if',
                    [
                        'and',
                        ['!=', ['tc-load', sandbox], 2],
                        ['u<', size, 262144],
                        ['u>=', nxt, cur],
                        ['u<=', nxt, ['hl-get']]
                    ],
                    [
                        'let',
                        [[pp, ptr, ['i64->ptr', cur]]],
                        ['hp-set', nxt],
                        ['$x3', pp, 0, ['or', [shl, size, 8], 208], 8, n, 16, cap],
                        [ret, ['i64->val', ['or', cur, 5]]]
                    ]
                ],
                [tailcall, "rt_w1d_strbuf_alloc_slow", cap, n, size]
            ]
        ],
        [
            routine,
            "rt_b_strbufp",
            [[sb, val]],
            val,
            [
                'let',
                [[w, i64, ['val->i64', sb]]],
                ['if', ['!=', ['and', w, 7], 5], [ret, [nil]]],
                [
                    ret,
                    ['if', ['==', ['and', [load, i64, ['i64->ptr', w], -5], 248], 208], ['$alien:sym:true'], [nil]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_strbuf_err",
            [[sb, val]],
            '->',
            [val],
            [attrs, noguard, noreturn],
            [tailcall, "rt_w1d_err_expects_val", [data, "rt_d_ef_strbuf"], ['val->i64', sb]]
        ],
        [
            routine,
            "rt_b_strbuf_new",
            [[cap, val]],
            val,
            [
                '$x8',
                [w, ['val->i64', cap], n, [sar, w, 3]],
                ['if', ['or', ['!=', ['and', w, 7], 0], ['u>', n, 268435456]], [tailcall, "rt_prim_oob_val"]],
                [
                    '$x9',
                    [size, ['if', ['<', n, 32], 32, n]],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, size, 6]]]],
                    [tailcall, "rt_w1d_strbuf_alloc", size, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_b_strbuf_len",
            17,
            [
                ['$x16', ['!=', ['and', [load, i64, ['i64->ptr', w], -5], 248], 208], "rt_w1d_strbuf_err", sb],
                [ret, ['fix-word', [shl, [load, i64, ['i64->ptr', w], 3], 3]]]
            ]
        ],
        [
            routine,
            "rt_w1d_strbuf_writable",
            [[sb, val]],
            i64,
            [
                '$x8',
                [
                    obj,
                    ['-', ['val->i64', sb], 5],
                    ns,
                    ['tc-load', 'nursery-start'],
                    ne,
                    ['tc-load', 'nursery-end'],
                    ab,
                    ['tc-load', 'arena-base']
                ],
                ['if', ['and', ['u>=', obj, ns], ['u>=', obj, ab], ['u<', obj, ne]], [ret, 1]],
                [
                    'let',
                    [[mode, i64, ['tc-load', sandbox]]],
                    [
                        'if',
                        [
                            'or',
                            ['and', ['!=', mode, 0], ['!=', mode, 3]],
                            ['u<', obj, ['tc-load', 'old-start']],
                            ['u>=', obj, ['tc-load', 'old-bump']]
                        ],
                        [ret, 0]
                    ],
                    ['if', ['and', ['==', ab, 0], ['==', ['tc-load', 'arena-depth'], 0]], [ret, 1]],
                    [
                        'let*',
                        [
                            [p, ptr, ['i64->ptr', obj]],
                            ['$x2', totb, [shr, [load, i64, p, 0], 8], cap, [load, i64, p, 16], ep, ['tc-load', 'arena-epoch']]
                        ],
                        [
                            ret,
                            [
                                'if',
                                [
                                    'and',
                                    ['!=', ep, 0],
                                    ['u>=', totb, ['+', cap, 33]],
                                    ['==', ['$x6', ['+', obj, ['-', totb, 8]], 0], ep]
                                ],
                                1,
                                0
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_strbuf_room",
            [[sb, val], [extra, i64]],
            i64,
            [
                'let*',
                [[w, i64, ['val->i64', sb]], [p, ptr, ['i64->ptr', w]]],
                ['if', ['or', ['!=', ['and', w, 7], 5], ['==', ['tc-load', sandbox], 2]], [ret, -1]],
                ['if', ['!=', ['and', [load, i64, p, -5], 248], 208], [ret, -1]],
                [
                    'let',
                    [[n, i64, [load, i64, p, 3]]],
                    [
                        'if',
                        ['or', ['u>', ['+', n, extra], [load, i64, p, 11]], ['==', [call, "rt_w1d_strbuf_writable", sb], 0]],
                        [ret, -1]
                    ],
                    [ret, n]
                ]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 11).
% local
xa_air_rt_w1d_bgrp_11() ->
    [
        [
            routine,
            "rt_w1d_strbuf_reserve",
            [[sb, val], [extra, i64], [unique, i64]],
            '->',
            [val, i64],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', sb]]],
                [
                    'if',
                    ['or', ['!=', ['and', w, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', w], -5], 248], 208]],
                    [progn, [call, "rt_w1d_strbuf_err", sb], [ret, [nil], 0]]
                ]
            ],
            [
                'let*',
                [
                    [p, ptr, ['i64->ptr', ['val->i64', sb]]],
                    ['$x2', n, [load, i64, p, 3], cap, [load, i64, p, 11], need, ['+', n, extra]]
                ],
                ['if', ['u>', need, 268435456], [progn, ['call-void', "rt_prim_oob"], [ret, [nil], 0]]],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, extra, 6]]]
                ],
                ['if', ['==', extra, 0], [ret, sb, n]],
                [
                    'if',
                    ['and', ['!=', unique, 0], ['<=', need, cap], ['!=', [call, "rt_w1d_strbuf_writable", sb], 0]],
                    [ret, sb, n]
                ],
                [
                    'let',
                    [[next, i64, cap]],
                    [
                        while,
                        ['<', next, need],
                        ['set!', next, ['if', ['>', next, 134217728], 268435456, [shl, next, 1]]]
                    ],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['+', next, n], 6]]]
                    ],
                    [
                        'let',
                        [[out, val, [call, "rt_w1d_strbuf_alloc", next, n]]],
                        [
                            'if',
                            ['>', n, 0],
                            [
                                '$x9',
                                [d, ['+', ['val->i64', out], 19], s, ['+', ['val->i64', sb], 19]],
                                [
                                    'if',
                                    ['u<=', n, 64],
                                    ['set!', out, [call, "rt_w1f_u8_copy_short", out, d, s, n]],
                                    [
                                        'if',
                                        ['u<=', n, 2048],
                                        ['set!', out, [call, "rt_w1f_u8_copy_avx_ret", out, d, s, n]],
                                        [memcpy, ['i64->ptr', d], ['i64->ptr', s], n]
                                    ]
                                ]
                            ]
                        ],
                        [ret, out, n]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_strbuf_push_byte",
            [[sb, val], [b, val], [unique, i64]],
            val,
            [
                'let',
                [[w, i64, ['val->i64', b]]],
                ['if', ['!=', ['and', w, 7], 0], [tailcall, "rt_w1d_err_not_num_val"]],
                [
                    'let-mv',
                    [[out, val], [n, i64]],
                    [call, "rt_w1d_strbuf_reserve", sb, 1, unique],
                    [
                        'let',
                        [[p, ptr, ['i64->ptr', ['val->i64', out]]]],
                        ['$x4', p, ['+', n, 19], [sar, w, 3]],
                        [store, i64, p, 3, ['+', n, 1]],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [routine, "rt_b_strbuf_push_byte", 5, b, [tailcall, "rt_w1d_strbuf_push_byte", sb, b, 0]],
        [
            routine,
            "rt_fbip_strbuf_push_byte",
            5,
            b,
            [
                'let',
                [[wb, i64, ['val->i64', b]]],
                ['if', ['!=', ['and', wb, 7], 0], [tailcall, "rt_w1d_err_not_num_val"]],
                [
                    '$x8',
                    [ws, ['val->i64', sb], mode, ['tc-load', sandbox]],
                    ['$x16', ['or', ['!=', ['and', ws, 7], 5], ['==', mode, 2]], "rt_w1d_strbuf_push_byte", sb, b, 1],
                    [
                        'let',
                        [[p, ptr, ['i64->ptr', ws]]],
                        ['$x16', ['!=', ['and', [load, i64, p, -5], 248], 208], "rt_w1d_strbuf_push_byte", sb, b, 1],
                        [
                            '$x9',
                            [n, [load, i64, p, 3], cap, [load, i64, p, 11]],
                            ['$x16', ['u>=', n, cap], "rt_w1d_strbuf_push_byte", sb, b, 1],
                            [
                                '$x8',
                                [
                                    obj,
                                    ['-', ws, 5],
                                    ns,
                                    ['tc-load', 'nursery-start'],
                                    ne,
                                    ['tc-load', 'nursery-end'],
                                    ab,
                                    ['tc-load', 'arena-base']
                                ],
                                [
                                    '$x11',
                                    ['or', ['and', ['u>=', obj, ns], ['u>=', obj, ab], ['u<', obj, ne]], [27, ab, mode]],
                                    ['$x4', p, ['+', n, 19], [sar, wb, 3]],
                                    [store, i64, p, 3, ['+', n, 1]],
                                    [ret, sb]
                                ]
                            ],
                            [tailcall, "rt_w1d_strbuf_push_byte", sb, b, 1]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_strbuf_copy_commit",
            [[out, val], [s, val], ['$x7', lo, count, n]],
            val,
            ['$x13', count, [ret, out]],
            [
                '$x16',
                ['>', count, 32],
                "rt_w1d_strbuf_copy_long",
                out,
                ['+', ['+', ['val->i64', s], 14], lo],
                ['+', ['val->i64', out], ['+', n, 19]],
                count,
                ['+', n, count]
            ],
            [
                'let*',
                [
                    [p, ptr, ['i64->ptr', ['val->i64', out]]],
                    [src, ptr, ['i64->ptr', ['+', ['+', ['val->i64', s], 14], lo]]],
                    [dst, ptr, ['ptr+', p, ['+', n, 19]]]
                ],
                [20, count],
                [store, i64, p, 3, ['+', n, count]],
                [ret, out]
            ]
        ],
        [
            routine,
            "rt_w1d_strbuf_copy_span",
            [[sb, val], [s, val], ['$x7', lo, count, unique]],
            val,
            [
                '$x12',
                unique,
                [
                    '$x9',
                    [n, [call, "rt_w1d_strbuf_room", sb, count]],
                    ['$x16', ['>=', n, 0], "rt_w1d_strbuf_copy_commit", sb, s, lo, count, n]
                ]
            ],
            [
                'let-mv',
                [[out, val], [n, i64]],
                [call, "rt_w1d_strbuf_reserve", sb, count, unique],
                [tailcall, "rt_w1d_strbuf_copy_commit", out, s, lo, count, n]
            ]
        ],
        [
            routine,
            "rt_w1d_strbuf_push_str",
            [[sb, val], [s, val], [unique, i64]],
            val,
            [
                'let',
                [[w, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', w, 7], 2], [tailcall, "rt_w1d_err_not_str_val"]],
                [tailcall, "rt_w1d_strbuf_copy_span", sb, s, 0, [load, i64, ['i64->ptr', w], 6], unique]
            ]
        ],
        [routine, "rt_b_strbuf_push_str", 5, s, [tailcall, "rt_w1d_strbuf_push_str", sb, s, 0]],
        [
            routine,
            "rt_fbip_strbuf_push_str",
            5,
            s,
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', ws, 7], 2], [tailcall, "rt_w1d_err_not_str_val"]],
                [
                    '$x8',
                    [count, [load, i64, ['i64->ptr', ws], 6], wb, ['val->i64', sb]],
                    [
                        '$x16',
                        ['or', ['!=', ['and', wb, 7], 5], ['==', ['tc-load', sandbox], 2]],
                        "rt_w1d_strbuf_copy_span",
                        sb,
                        s,
                        0,
                        count,
                        1
                    ],
                    [22, 0, ['+', ws, 14]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_strbuf_push_slice",
            [[sb, val], [s, val], [start, val], ['end', val], [unique, i64]],
            val,
            [
                '$x9',
                [w, ['val->i64', s], a, ['val->i64', start], b, ['val->i64', 'end']],
                ['if', ['!=', ['and', w, 7], 2], [tailcall, "rt_w1d_err_not_str_val"]],
                ['if', ['!=', ['and', ['or', a, b], 7], 0], [tailcall, "rt_prim_oob_val"]],
                [
                    '$x9',
                    [lo, [sar, a, 3], hi, [sar, b, 3]],
                    [
                        'if',
                        ['or', ['u>', lo, hi], ['u>', hi, [load, i64, ['i64->ptr', w], 6]]],
                        [tailcall, "rt_prim_oob_val"]
                    ],
                    [tailcall, "rt_w1d_strbuf_copy_span", sb, s, lo, ['-', hi, lo], unique]
                ]
            ]
        ],
        [
            routine,
            "rt_b_strbuf_push_slice",
            [[sb, val], [s, val], [start, val], ['end', val]],
            val,
            [tailcall, "rt_w1d_strbuf_push_slice", sb, s, start, 'end', 0]
        ],
        [
            routine,
            "rt_fbip_strbuf_push_slice",
            [[sb, val], [s, val], [start, val], ['end', val]],
            val,
            [
                '$x9',
                [ws, ['val->i64', s], a, ['val->i64', start], b, ['val->i64', 'end']],
                ['if', ['!=', ['and', ws, 7], 2], [tailcall, "rt_w1d_err_not_str_val"]],
                ['if', ['!=', ['and', ['or', a, b], 7], 0], [tailcall, "rt_prim_oob_val"]],
                [
                    '$x9',
                    [lo, [sar, a, 3], hi, [sar, b, 3]],
                    [
                        'if',
                        ['or', ['u>', lo, hi], ['u>', hi, [load, i64, ['i64->ptr', ws], 6]]],
                        [tailcall, "rt_prim_oob_val"]
                    ],
                    [
                        '$x8',
                        [count, ['-', hi, lo], wb, ['val->i64', sb]],
                        [
                            '$x16',
                            ['or', ['!=', ['and', wb, 7], 5], ['==', ['tc-load', sandbox], 2]],
                            "rt_w1d_strbuf_copy_span",
                            sb,
                            s,
                            lo,
                            count,
                            1
                        ],
                        [22, lo, ['+', ['+', ws, 14], lo]]
                    ]
                ]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 12).
% local
xa_air_rt_w1d_bgrp_12() ->
    [
        [
            routine,
            "rt_w1d_strbuf_push_i64",
            [[sb, val], [value, val], [unique, i64]],
            val,
            [
                '$x8',
                [
                    x,
                    [call, "rt_w1d_val_to_i64", value],
                    neg,
                    ['if', ['<', x, 0], 1, 0],
                    m,
                    ['if', ['<', x, 0], ['-', 0, x], x]
                ],
                [
                    'if',
                    ['u<', m, 100000000],
                    [
                        '$x8',
                        [d, [-101, m], count, ['+', d, neg]],
                        [
                            'let-mv',
                            [[out, val], [n, i64]],
                            [call, "rt_w1d_strbuf_reserve", sb, count, unique],
                            [
                                'let',
                                [[p, ptr, ['i64->ptr', ['val->i64', out]]]],
                                ['$x12', neg, ['$x4', p, ['+', n, 19], 45]],
                                [-102, ['ptr+', p, ['+', ['+', n, 19], neg]], m, d],
                                [store, i64, p, 3, ['+', n, count]],
                                [ret, out]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['u<', m, 10000000000000000],
                        [
                            '$x8',
                            [
                                hi,
                                [shr, [umulh, m, -6067343680855748867], 26],
                                lo,
                                ['-', m, ['*', hi, 100000000]],
                                hd,
                                [-101, hi],
                                count,
                                ['+', ['+', hd, 8], neg]
                            ],
                            [
                                'let-mv',
                                [[out, val], [n, i64]],
                                [call, "rt_w1d_strbuf_reserve", sb, count, unique],
                                [
                                    'let',
                                    [
                                        [p, ptr, ['i64->ptr', ['val->i64', out]]],
                                        [dp, ptr, ['ptr+', ['i64->ptr', ['val->i64', out]], ['+', ['+', n, 19], neg]]]
                                    ],
                                    ['$x12', neg, ['$x4', p, ['+', n, 19], 45]],
                                    [-102, dp, hi, hd],
                                    ['let*', [-103, lo, dw_lo], [store, i64, dp, hd, dw_lo]],
                                    [store, i64, p, 3, ['+', n, count]],
                                    [ret, out]
                                ]
                            ]
                        ],
                        [
                            '$x8',
                            [
                                q1,
                                [shr, [umulh, m, -6067343680855748867], 26],
                                lo,
                                ['-', m, ['*', q1, 100000000]],
                                top,
                                [shr, [umulh, q1, -6067343680855748867], 26],
                                mid,
                                ['-', q1, ['*', top, 100000000]],
                                td,
                                ['if', ['u<', top, 100], ['if', ['u<', top, 10], 1, 2], ['if', ['u<', top, 1000], 3, 4]],
                                count,
                                ['+', ['+', td, 16], neg]
                            ],
                            [
                                'let-mv',
                                [[out, val], [n, i64]],
                                [call, "rt_w1d_strbuf_reserve", sb, count, unique],
                                [
                                    'let',
                                    [
                                        [p, ptr, ['i64->ptr', ['val->i64', out]]],
                                        [dp, ptr, ['ptr+', ['i64->ptr', ['val->i64', out]], ['+', ['+', n, 19], neg]]]
                                    ],
                                    ['$x12', neg, ['$x4', p, ['+', n, 19], 45]],
                                    [-102, dp, top, td],
                                    ['let*', [-103, mid, dw_mid], [store, i64, dp, td, dw_mid]],
                                    ['let*', [-103, lo, dw_lo], [store, i64, dp, ['+', td, 8], dw_lo]],
                                    [store, i64, p, 3, ['+', n, count]],
                                    [ret, out]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [routine, "rt_b_strbuf_push_i64", 5, x, [tailcall, "rt_w1d_strbuf_push_i64", sb, x, 0]],
        [
            routine,
            "rt_fbip_strbuf_push_i64",
            5,
            x,
            [
                '$x8',
                [wx, ['val->i64', x], wb, ['val->i64', sb], mode, ['tc-load', sandbox]],
                [
                    'if',
                    ['or', ['!=', ['and', wx, 7], 0], ['!=', ['and', wb, 7], 5], ['==', mode, 2]],
                    [tailcall, "rt_w1d_strbuf_push_i64", sb, x, 1]
                ],
                [
                    'let',
                    [[p, ptr, ['i64->ptr', wb]]],
                    [
                        'if',
                        ['!=', ['and', [load, i64, p, -5], 248], 208],
                        [tailcall, "rt_w1d_strbuf_push_i64", sb, x, 1]
                    ],
                    [
                        '$x8',
                        [
                            obj,
                            ['-', wb, 5],
                            ns,
                            ['tc-load', 'nursery-start'],
                            ne,
                            ['tc-load', 'nursery-end'],
                            ab,
                            ['tc-load', 'arena-base']
                        ],
                        [
                            'if',
                            ['not', ['or', ['and', ['u>=', obj, ns], ['u>=', obj, ab], ['u<', obj, ne]], [27, ab, mode]]],
                            [tailcall, "rt_w1d_strbuf_push_i64", sb, x, 1]
                        ]
                    ],
                    [
                        '$x8',
                        [
                            v,
                            [sar, wx, 3],
                            neg,
                            ['if', ['<', v, 0], 1, 0],
                            m,
                            ['if', ['<', v, 0], ['-', 0, v], v],
                            n,
                            [load, i64, p, 3],
                            cap,
                            [load, i64, p, 11]
                        ],
                        [
                            'if',
                            ['u<', m, 100000000],
                            [
                                '$x8',
                                [d, [-101, m], count, ['+', d, neg]],
                                ['if', ['u>', ['+', n, count], cap], [tailcall, "rt_w1d_strbuf_push_i64", sb, x, 1]],
                                ['$x12', neg, ['$x4', p, ['+', n, 19], 45]],
                                [-102, ['ptr+', p, ['+', ['+', n, 19], neg]], m, d],
                                [store, i64, p, 3, ['+', n, count]],
                                [ret, sb]
                            ],
                            [
                                'if',
                                ['u<', m, 10000000000000000],
                                [
                                    '$x8',
                                    [
                                        hi,
                                        [shr, [umulh, m, -6067343680855748867], 26],
                                        lo,
                                        ['-', m, ['*', hi, 100000000]],
                                        hd,
                                        [-101, hi],
                                        count,
                                        ['+', ['+', hd, 8], neg]
                                    ],
                                    ['if', ['u>', ['+', n, count], cap], [tailcall, "rt_w1d_strbuf_push_i64", sb, x, 1]],
                                    [
                                        'let',
                                        [[dp, ptr, ['ptr+', p, ['+', ['+', n, 19], neg]]]],
                                        ['$x12', neg, ['$x4', p, ['+', n, 19], 45]],
                                        [-102, dp, hi, hd],
                                        ['let*', [-103, lo, dw_lo], [store, i64, dp, hd, dw_lo]],
                                        [store, i64, p, 3, ['+', n, count]],
                                        [ret, sb]
                                    ]
                                ],
                                [tailcall, "rt_w1d_strbuf_push_i64", sb, x, 1]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_strbuf_to_str",
            17,
            [
                ['$x16', ['!=', ['and', [load, i64, ['i64->ptr', w], -5], 248], 208], "rt_w1d_strbuf_err", sb],
                [
                    'let',
                    [[n, i64, [load, i64, ['i64->ptr', w], 3]]],
                    ['$x16', ['==', ['tc-load', sandbox], 2], "rt_w1d_strbuf_to_str_slow", sb, n],
                    ['if', ['==', n, 0], [ret, [data, "rt_d_empty"]]],
                    [
                        '$x8',
                        [cur, ['hp-get'], totb, ['and', ['+', n, 24], -8], nxt, ['+', cur, totb]],
                        ['$x16', ['or', ['u>', n, 65536], ['u>', nxt, ['hl-get']]], "rt_w1d_strbuf_to_str_slow", sb, n],
                        ['hp-set', nxt],
                        [store, i64, ['i64->ptr', nxt], -8, 0],
                        ['$x3', ['i64->ptr', cur], 0, ['or', [shl, totb, 8], 16], 8, n],
                        ['$x16', ['u>', n, 32], "rt_w1d_str_fill_long", cur, ['+', w, 19], n],
                        ['let', [[dst, ptr, ['i64->ptr', ['+', cur, 16]]], [src, ptr, ['i64->ptr', ['+', w, 19]]]], [20, n]],
                        [ret, ['i64->val', ['or', cur, 2]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_strbuf_clear",
            17,
            [
                ['$x16', ['!=', ['and', [load, i64, ['i64->ptr', w], -5], 248], 208], "rt_w1d_strbuf_err", sb],
                [
                    '$x9',
                    [cap, ['$x6', w, 11]],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, cap, 6]]]],
                    [tailcall, "rt_w1d_strbuf_alloc", cap, 0]
                ]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 13).
% local
xa_air_rt_w1d_bgrp_13() ->
    [
        [
            routine,
            "rt_fbip_strbuf_clear",
            17,
            [
                [
                    'let',
                    [[p, ptr, ['i64->ptr', w]]],
                    ['$x16', ['!=', ['and', [load, i64, p, -5], 248], 208], "rt_w1d_strbuf_err", sb],
                    [
                        '$x8',
                        [
                            obj,
                            ['-', w, 5],
                            ns,
                            ['tc-load', 'nursery-start'],
                            ne,
                            ['tc-load', 'nursery-end'],
                            ab,
                            ['tc-load', 'arena-base'],
                            mode,
                            ['tc-load', sandbox]
                        ],
                        [
                            '$x11',
                            ['or', ['and', ['u>=', obj, ab], ['u<', ['-', obj, ns], ['-', ne, ns]]], [27, ab, mode]],
                            [store, i64, p, 3, 0],
                            [ret, sb]
                        ],
                        [tailcall, "rt_w1d_strbuf_clear_slow", sb]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_bytes_find_byte_full",
            [[s, val], [start, val], [byte_v, val]],
            val,
            [
                '$x9',
                [ws, ['val->i64', s], wstart, ['val->i64', start], wb, ['val->i64', byte_v]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'if',
                    ['or', ['!=', ['and', wstart, 7], 0], ['!=', ['and', wb, 7], 0]],
                    [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                ],
                [
                    '$x9',
                    [
                        pos,
                        [sar, wstart, 3],
                        slen,
                        [load, i64, ['i64->ptr', ['-', ws, 2]], 8],
                        target,
                        ['and', [sar, wb, 3], 255]
                    ],
                    ['if', ['<', pos, 0], ['set!', pos, 0]],
                    ['if', ['>=', pos, slen], [progn, ['call-void', "rt_w1d_sb_charge", 1], [ret, ['i64->val', -8]]]],
                    [
                        'let',
                        [[sp, ptr, ['i64->ptr', ['+', ['-', ws, 2], 16]]]],
                        [
                            25,
                            [
                                '$x11',
                                ['==', [zext, i64, [load, i8, sp, pos]], target],
                                ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['-', pos, start_pos], 6]]],
                                [ret, ['fix-word', [shl, pos, 3]]]
                            ],
                            [ret, ['i64->val', -8]]
                        ],
                        ['if', ['==', [zext, i64, [load, i8, sp, pos]], target], [ret, ['fix-word', [shl, pos, 3]]]],
                        ['set!', pos, ['+', pos, 1]],
                        ['if', ['==', pos, slen], [ret, ['i64->val', -8]]],
                        ['if', ['==', [zext, i64, [load, i8, sp, pos]], target], [ret, ['fix-word', [shl, pos, 3]]]],
                        ['set!', pos, ['+', pos, 1]],
                        ['if', ['<=', pos, ['-', slen, 16]], [tailcall, "rt_w1d_find_byte_words", sp, pos, slen, target]],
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
        ],
        [
            routine,
            "rt_w1d_bytes_skip_ws_full",
            14,
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 1]],
            [
                [sp, ptr, ['i64->ptr', ['+', ['-', ws, 2], 16]]],
                [lut, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_lut_ws"]]]],
                [lim8, i64, ['-', slen, 7]],
                [lim4, i64, ['-', slen, 3]]
            ],
            [
                'let',
                [[c, i64, [zext, i64, [load, i8, sp, pos]]]],
                [
                    '$x13',
                    ['$x5', lut, c],
                    [
                        progn,
                        ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['-', pos, start_pos], 6]]],
                        [ret, ['fix-word', [shl, pos, 3]]]
                    ]
                ]
            ],
            [
                ['$x13', ['$x5', lut, [zext, i64, [load, i8, sp, pos]]], [ret, ['fix-word', [shl, pos, 3]]]],
                ['set!', pos, ['+', pos, 1]],
                [
                    while,
                    [
                        'and',
                        ['<', pos, lim8],
                        ['==', ['$x6', ['+', ['-', ws, 2], ['+', 16, pos]], 0], 2314885530818453536]
                    ],
                    ['set!', pos, ['+', pos, 8]]
                ],
                [24, '=='],
                [while, ['<', pos, slen], [-65, c, pos, '=='], ['set!', pos, ['+', pos, 1]]],
                [ret, ['fix-word', [shl, slen, 3]]]
            ]
        ],
        [
            routine,
            "rt_w1d_bytes_scan_atom_full",
            14,
            ['call-void', "rt_w1d_sb_charge", 1],
            [
                [sp, ptr, ['i64->ptr', ['+', ['-', ws, 2], 16]]],
                [lut, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_lut_delim"]]]]
            ],
            [
                'let',
                [[c, i64, [zext, i64, [load, i8, sp, pos]]]],
                [
                    '$x12',
                    ['$x5', lut, c],
                    [
                        progn,
                        ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['-', pos, start_pos], 6]]],
                        [ret, ['fix-word', [shl, pos, 3]]]
                    ]
                ]
            ],
            [
                [
                    'let',
                    [[lim4, i64, ['-', slen, 3]]],
                    [24, '!='],
                    [while, ['<', pos, slen], [-65, c, pos, '!='], ['set!', pos, ['+', pos, 1]]],
                    [ret, ['fix-word', [shl, slen, 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_write_file",
            [[data_v, val], [path, val], [mode, val]],
            '->',
            [val],
            ['call-void', "rt_sb_chk_cap", 4],
            [
                'let',
                [[sb, i64, ['tc-load', sandbox]]],
                [
                    '$x9',
                    [wp, ['val->i64', path], wd, ['val->i64', data_v], wm, ['val->i64', mode]],
                    [
                        'if',
                        ['or', ['!=', ['and', wp, 7], 2], ['!=', ['and', wd, 7], 2]],
                        [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                    ],
                    ['if', ['!=', ['and', wm, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    [
                        '$x8',
                        [plen, [load, i64, ['i64->ptr', ['-', wp, 2]], 8], pbuf, ['+', ['-', wp, 2], 16], i, 0],
                        [
                            while,
                            ['<', i, plen],
                            ['$x13', ['$x5', ['i64->ptr', pbuf], i], [progn, ['call-void', "rt_err_nul"], [ret, [nil]]]],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [
                            '$x8',
                            [
                                m,
                                ['and', [sar, wm, 3], 4095],
                                oflags,
                                ['if', ['==', sb, 2], 526913, 524865],
                                fd,
                                [sys, openat, -100, pbuf, oflags, m]
                            ],
                            ['if', ['<', fd, 0], [progn, ['call-void', "rt_err_io"], [ret, [nil]]]],
                            [
                                'let',
                                [[tc, i64, ['tc-load', base]]],
                                [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, ['+', fd, 1]],
                                [
                                    'if',
                                    ['==', sb, 2],
                                    [
                                        'let*',
                                        [
                                            [st, ptr, [alloca, 48]],
                                            [
                                                '$x2',
                                                src,
                                                [call, "rt_w1s_stat_fd", fd, st],
                                                st_mode,
                                                ['if', ['<', src, 0], 0, [load, i64, st, 0]]
                                            ]
                                        ],
                                        [
                                            '$x11',
                                            ['or', ['<', src, 0], ['!=', ['and', st_mode, 61440], 32768]],
                                            [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                                            ['sys-void', close, fd],
                                            ['call-void', "rt_err_io"],
                                            [ret, [nil]]
                                        ]
                                    ]
                                ],
                                [
                                    '$x8',
                                    [dlen, [load, i64, ['i64->ptr', ['-', wd, 2]], 8], dbuf, ['+', ['-', wd, 2], 16], off, 0],
                                    [
                                        while,
                                        ['<', off, dlen],
                                        [
                                            '$x9',
                                            [rc, [sys, write, fd, ['+', dbuf, off], ['-', dlen, off]]],
                                            ['if', ['==', rc, -4], [continue]],
                                            [
                                                '$x11',
                                                ['<=', rc, 0],
                                                [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                                                ['sys-void', close, fd],
                                                ['call-void', "rt_err_io"],
                                                [ret, [nil]]
                                            ],
                                            ['set!', off, ['+', off, rc]]
                                        ]
                                    ],
                                    ['sys-void', fchmod, fd, m],
                                    [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                                    ['sys-void', close, fd],
                                    [ret, ['$alien:sym:true']]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 14).
% local
xa_air_rt_w1d_bgrp_14() ->
    [
        [
            routine,
            "rt_w1d_strbuf_backref_commit",
            [[out, val], ['$x7', dist, count, n]],
            val,
            [
                'let*',
                [
                    [p, ptr, ['i64->ptr', ['val->i64', out]]],
                    [dst, ptr, ['ptr+', p, ['+', n, 19]]],
                    [src, ptr, ['ptr+', dst, ['-', 0, dist]]]
                ],
                [
                    'if',
                    ['==', dist, 1],
                    [memset, dst, [load, i8, src, 0], count],
                    [
                        '$x9',
                        [made, ['if', ['<', count, dist], count, dist]],
                        ['if', ['>=', made, 16], [memcpy, dst, src, made], [21, made]],
                        [
                            while,
                            ['<', made, count],
                            [
                                '$x8',
                                [left, ['-', count, made], take, ['if', ['<', left, made], left, made]],
                                [memcpy, ['ptr+', dst, made], dst, take],
                                ['$x23', made, take]
                            ]
                        ]
                    ]
                ],
                [store, i64, p, 3, ['+', n, count]],
                [ret, out]
            ]
        ],
        [
            routine,
            "rt_w1d_strbuf_push_backref",
            [[sb, val], [distance, val], [length, val], [unique, i64]],
            val,
            [
                '$x8',
                [w, ['val->i64', sb], d, ['val->i64', distance], k, ['val->i64', length]],
                ['$x16', ['!=', ['and', w, 7], 5], "rt_w1d_strbuf_err", sb],
                [
                    'let',
                    [[p, ptr, ['i64->ptr', w]]],
                    ['$x16', ['!=', ['and', [load, i64, p, -5], 248], 208], "rt_w1d_strbuf_err", sb],
                    [
                        '$x9',
                        [dist, [sar, d, 3], count, [sar, k, 3], n, [load, i64, p, 3]],
                        [
                            'if',
                            ['or', ['!=', ['and', ['or', d, k], 7], 0], ['<=', dist, 0], ['u>', dist, n], ['<', count, 0]],
                            [tailcall, "rt_prim_oob_val"]
                        ],
                        ['$x13', count, [ret, sb]],
                        [
                            '$x16',
                            [
                                'and',
                                ['!=', unique, 0],
                                ['!=', ['tc-load', sandbox], 2],
                                ['u<=', ['+', n, count], [load, i64, p, 11]],
                                ['!=', [call, "rt_w1d_strbuf_writable", sb], 0]
                            ],
                            "rt_w1d_strbuf_backref_commit",
                            sb,
                            dist,
                            count,
                            n
                        ],
                        [
                            'let-mv',
                            [[out, val], [used, i64]],
                            [call, "rt_w1d_strbuf_reserve", sb, count, unique],
                            [tailcall, "rt_w1d_strbuf_backref_commit", out, dist, count, used]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_strbuf_push_backref",
            [[sb, val], [distance, val], [length, val]],
            val,
            [tailcall, "rt_w1d_strbuf_push_backref", sb, distance, length, 0]
        ],
        [
            routine,
            "rt_w1d_strbuf_backref_short",
            [[p, ptr], [dist, i64], [count, i64], [n, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[dst, ptr, ['ptr+', p, ['+', n, 19]]], [src, ptr, ['ptr+', dst, ['-', 0, dist]]]],
                [
                    'if',
                    ['and', ['>=', dist, 8], ['>=', count, 8]],
                    [progn, ['$x3', dst, 0, [load, i64, src, 0], ['-', count, 8], [load, i64, src, ['-', count, 8]]]],
                    [
                        progn,
                        [store, i32, dst, 0, [load, i32, src, 0]],
                        [store, i32, dst, ['-', count, 4], [load, i32, src, ['-', count, 4]]]
                    ]
                ],
                [store, i64, p, 3, ['+', n, count]],
                [ret]
            ]
        ],
        [
            routine,
            "rt_w1d_strbuf_backref_wide",
            [[p, ptr], [dist, i64], [count, i64], [n, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[dst, ptr, ['ptr+', p, ['+', n, 19]]], [src, ptr, ['ptr+', dst, ['-', 0, dist]]]],
                ['$x3', dst, 0, [load, i64, src, 0], 8, [load, i64, src, 8]],
                ['$x11', ['>', count, 16], ['$x3', dst, 16, [load, i64, src, 16], 24, [load, i64, src, 24]]],
                [store, i64, p, 3, ['+', n, count]],
                [ret]
            ]
        ],
        [
            routine,
            "rt_fbip_strbuf_push_backref",
            [[sb, val], [distance, val], [length, val]],
            val,
            [
                '$x8',
                [
                    w,
                    ['val->i64', sb],
                    d,
                    ['val->i64', distance],
                    k,
                    ['val->i64', length],
                    dist,
                    [sar, d, 3],
                    count,
                    [sar, k, 3],
                    obj,
                    ['-', w, 5]
                ],
                [
                    'if',
                    [
                        'and',
                        ['u<=', ['-', count, 4], 28],
                        ['>=', dist, 4],
                        ['==', ['and', w, 7], 5],
                        ['==', ['and', ['or', d, k], 7], 0],
                        ['!=', ['tc-load', sandbox], 2],
                        [
                            'or',
                            [
                                'and',
                                ['u>=', obj, ['tc-load', 'nursery-start']],
                                ['u>=', obj, ['tc-load', 'arena-base']],
                                ['u<', obj, ['tc-load', 'nursery-end']]
                            ],
                            [27, ['tc-load', 'arena-base'], ['tc-load', sandbox]]
                        ]
                    ],
                    [
                        'let',
                        [[p, ptr, ['i64->ptr', w]]],
                        [
                            'if',
                            ['==', ['and', [load, i64, p, -5], 248], 208],
                            [
                                '$x8',
                                [n, [load, i64, p, 3], cap, [load, i64, p, 11], wide, ['if', ['<=', count, 16], 16, 32]],
                                [
                                    '$x11',
                                    ['u<=', dist, n],
                                    [
                                        '$x11',
                                        ['and', ['>=', dist, 16], ['u<=', ['+', n, wide], cap]],
                                        ['call-void', "rt_w1d_strbuf_backref_wide", p, dist, count, n],
                                        [ret, sb]
                                    ],
                                    [
                                        '$x11',
                                        ['and', ['<=', count, 16], ['or', ['>=', dist, 8], ['<=', count, 8]], ['u<=', ['+', n, count], cap]],
                                        ['call-void', "rt_w1d_strbuf_backref_short", p, dist, count, n],
                                        [ret, sb]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [tailcall, "rt_w1d_strbuf_push_backref", sb, distance, length, 1]
            ]
        ],
        [
            routine,
            "rt_b_bytes_crc32c",
            [[src, val], [start_v, val], [len_v, val]],
            val,
            [
                '$x8',
                [
                    ws,
                    ['val->i64', src],
                    w0,
                    ['val->i64', start_v],
                    w1,
                    ['val->i64', len_v],
                    tg,
                    ['and', ws, 7],
                    slen,
                    0,
                    base,
                    0
                ],
                [
                    58,
                    ws,
                    [progn, ['$x10', slen, [load, i64, ['i64->ptr', ws], 6], base, ['+', ws, 14]]],
                    [progn, ['$x10', slen, [load, i64, ['i64->ptr', ws], 3], base, ['+', ws, 11]]]
                ],
                ['if', ['or', ['!=', ['and', w0, 7], 0], ['!=', ['and', w1, 7], 0]], [tailcall, "rt_prim_oob_val"]],
                [
                    '$x9',
                    [st, [sar, w0, 3], n, [sar, w1, 3]],
                    [
                        'if',
                        ['or', ['<', st, 0], ['<', n, 0], ['>', st, slen], ['>', n, ['-', slen, st]]],
                        [tailcall, "rt_prim_oob_val"]
                    ],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, n, 6]]]],
                    [
                        '$x9',
                        [c, [call, "rt_crc32c_raw", 0, ['+', base, st], n]],
                        [ret, ['fix-word', [shl, ['and', c, 4294967295], 3]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_bytes_to_pvec_slow",
            [[src, val], [boff, i64], [cnt, i64], [poff, i64], [subtag, i64], [nbytes, i64]],
            '->',
            [val],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, nbytes, 6]]]
            ],
            [
                'let*',
                [
                    ['$x2', totb, ['and', ['+', nbytes, 23], -8], p, [call, "rt_alloc", totb]],
                    [pp, ptr, ['i64->ptr', p]]
                ],
                ['$x3', pp, 0, ['or', [shl, totb, 8], subtag], 8, cnt],
                [
                    '$x11',
                    ['>', nbytes, 0],
                    [store, i64, ['i64->ptr', ['+', p, ['-', totb, 8]]], 0, 0],
                    [memcpy, ['i64->ptr', ['+', p, 16]], ['i64->ptr', ['$x40', ['val->i64', src], poff, boff]], nbytes]
                ],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 15).
% local
xa_air_rt_w1d_bgrp_15() ->
    [
        [
            routine,
            "rt_w1d_bytes_to_pvec",
            [[src, val], [boff_v, val], [cnt_v, val], ['$x7', subtag, shift, maxc]],
            val,
            [
                '$x8',
                [
                    ws0,
                    ['val->i64', src],
                    w0,
                    ['val->i64', boff_v],
                    w1,
                    ['val->i64', cnt_v],
                    tg,
                    ['and', ws0, 7],
                    slen,
                    0,
                    poff,
                    14
                ],
                [58, ws0, ['set!', slen, ['$x6', ws0, 6]], [progn, ['$x10', slen, ['$x6', ws0, 3], poff, 11]]],
                ['if', ['or', ['!=', ['and', w0, 7], 0], ['!=', ['and', w1, 7], 0]], [tailcall, "rt_prim_oob_val"]],
                [
                    '$x9',
                    [boff, [sar, w0, 3], cnt, [sar, w1, 3]],
                    ['if', ['or', ['<', boff, 0], ['<', cnt, 0], ['u>', cnt, maxc]], [tailcall, "rt_prim_oob_val"]],
                    [
                        '$x9',
                        [nbytes, [shl, cnt, shift]],
                        ['if', ['or', ['>', boff, slen], ['>', nbytes, ['-', slen, boff]]], [tailcall, "rt_prim_oob_val"]],
                        [
                            'if',
                            ['and', ['!=', ['tc-load', sandbox], 2], ['u<', nbytes, 262144]],
                            [
                                '$x8',
                                [totb, ['and', ['+', nbytes, 23], -8], cur, ['hp-get'], nxt, ['+', cur, totb]],
                                [
                                    '$x11',
                                    ['and', ['u>=', nxt, cur], ['u<=', nxt, ['hl-get']]],
                                    ['hp-set', nxt],
                                    [
                                        'let',
                                        [[pp, ptr, ['i64->ptr', cur]], [res, val, ['i64->val', ['or', cur, 5]]]],
                                        ['$x3', pp, 0, ['or', [shl, totb, 8], subtag], 8, cnt],
                                        ['if', ['==', nbytes, 0], [ret, res]],
                                        [store, i64, ['i64->ptr', nxt], -8, 0],
                                        [
                                            '$x9',
                                            [sp, ['$x40', ws0, poff, boff]],
                                            [
                                                impl,
                                                [
                                                    'x86-64',
                                                    [
                                                        'if',
                                                        ['u<=', nbytes, 64],
                                                        [tailcall, "rt_w1f_u8_copy_short", res, ['+', cur, 16], sp, nbytes],
                                                        [
                                                            'if',
                                                            ['u<=', nbytes, 2048],
                                                            [tailcall, "rt_w1f_u8_copy_avx_ret", res, ['+', cur, 16], sp, nbytes],
                                                            [memcpy, ['i64->ptr', ['+', cur, 16]], ['i64->ptr', sp], nbytes]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    aarch64,
                                                    [
                                                        'if',
                                                        ['u<=', nbytes, 64],
                                                        [tailcall, "rt_w1f_u8_copy_short", res, ['+', cur, 16], sp, nbytes],
                                                        [tailcall, "rt_w1f_u8_copy_avx_ret", res, ['+', cur, 16], sp, nbytes]
                                                    ]
                                                ],
                                                [portable, [memcpy, ['i64->ptr', ['+', cur, 16]], ['i64->ptr', sp], nbytes]]
                                            ],
                                            [ret, res]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [tailcall, "rt_w1d_bytes_to_pvec_slow", src, boff, cnt, poff, subtag, nbytes]
                    ]
                ]
            ]
        ],
        [routine, "rt_b_bytes_to_i64_vec", 8, 136, 3, 8388608],
        [routine, "rt_b_bytes_to_f64_vec", 8, 56, 3, 8388608],
        [routine, "rt_b_bytes_to_i32_vec", 8, 184, 2, 16777216],
        [routine, "rt_b_bytes_to_f32_vec", 8, 88, 2, 16777216],
        [
            routine,
            "rt_w1d_bytes_from_tvec_slow",
            [[v, val], [st, i64], [cnt, i64], [sh, i64]],
            '->',
            [val],
            [
                '$x9',
                [nbytes, [shl, cnt, sh]],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, nbytes, 6]]]
                ],
                [
                    'let',
                    [[out, val, [call, "rt_str_alloc_any", nbytes]]],
                    [
                        'if',
                        ['>', nbytes, 0],
                        [
                            memcpy,
                            ['i64->ptr', ['+', ['val->i64', out], 14]],
                            ['i64->ptr', ['+', ['+', ['val->i64', v], 11], [shl, st, sh]]],
                            nbytes
                        ]
                    ],
                    [ret, out]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_from_tvec",
            [[v, val], [start_v, val], [cnt_v, val]],
            val,
            [
                '$x8',
                [wv0, ['val->i64', v], w0, ['val->i64', start_v], w1, ['val->i64', cnt_v]],
                ['if', ['!=', ['and', wv0, 7], 5], [tailcall, "rt_w1d_err_len_type_val", v]],
                [
                    '$x8',
                    [sub, ['and', ['$x6', wv0, -5], 248], sh, -1],
                    ['if', ['or', ['==', sub, 56], ['==', sub, 136]], ['set!', sh, 3]],
                    ['if', ['or', ['==', sub, 88], ['==', sub, 184]], ['set!', sh, 2]],
                    ['if', ['==', sub, 248], ['set!', sh, 0]],
                    ['if', ['<', sh, 0], [tailcall, "rt_w1d_err_len_type_val", v]],
                    ['if', ['or', ['!=', ['and', w0, 7], 0], ['!=', ['and', w1, 7], 0]], [tailcall, "rt_prim_oob_val"]],
                    [
                        '$x9',
                        [st, [sar, w0, 3], cnt, [sar, w1, 3], vlen, ['$x6', wv0, 3]],
                        [
                            'if',
                            ['or', ['<', st, 0], ['<', cnt, 0], ['>', st, vlen], ['>', cnt, ['-', vlen, st]]],
                            [tailcall, "rt_prim_oob_val"]
                        ],
                        [
                            '$x9',
                            [nbytes, [shl, cnt, sh]],
                            ['if', ['u>', nbytes, 67108864], [tailcall, "rt_prim_oob_val"]],
                            ['$x16', ['==', ['tc-load', sandbox], 2], "rt_w1d_bytes_from_tvec_slow", v, st, cnt, sh],
                            ['if', ['==', nbytes, 0], [ret, [data, "rt_d_empty"]]],
                            [
                                '$x9',
                                [sp, ['$x40', wv0, 11, [shl, st, sh]]],
                                [
                                    'if',
                                    ['==', nbytes, 1],
                                    [
                                        '$x9',
                                        [b, ['$x5', ['i64->ptr', sp], 0]],
                                        [
                                            impl,
                                            [
                                                wasm32,
                                                [ret, ['i64->val', ['or', ['+', ['val->i64', [data, "rt_d_byte_strs"]], ['*', b, 24]], 2]]]
                                            ],
                                            [
                                                portable,
                                                [
                                                    'let',
                                                    [[tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_bss_str_cache"]], 0]]],
                                                    ['if', ['==', tbl, 0], [tailcall, "rt_w1d_byte_str_init_get", b]],
                                                    [ret, ['i64->val', ['or', ['+', ['+', tbl, 2400], ['*', b, 24]], 2]]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['u<', nbytes, 262144],
                                    [
                                        '$x8',
                                        [totb, ['and', ['+', nbytes, 24], -8], cur, ['hp-get'], nxt, ['+', cur, totb]],
                                        [
                                            'if',
                                            ['and', ['u>=', nxt, cur], ['u<=', nxt, ['hl-get']]],
                                            [
                                                progn,
                                                ['hp-set', nxt],
                                                [
                                                    'let',
                                                    [[pp, ptr, ['i64->ptr', cur]], [res, val, ['i64->val', ['or', cur, 2]]]],
                                                    ['$x3', pp, 0, ['or', [shl, totb, 8], 16], 8, nbytes],
                                                    [store, i64, ['i64->ptr', nxt], -8, 0],
                                                    [
                                                        impl,
                                                        [
                                                            'x86-64',
                                                            [
                                                                'if',
                                                                ['u<=', nbytes, 64],
                                                                [tailcall, "rt_w1f_u8_copy_short", res, ['+', cur, 16], sp, nbytes],
                                                                [
                                                                    'if',
                                                                    ['u<=', nbytes, 2048],
                                                                    [tailcall, "rt_w1f_u8_copy_avx_ret", res, ['+', cur, 16], sp, nbytes],
                                                                    [memcpy, ['i64->ptr', ['+', cur, 16]], ['i64->ptr', sp], nbytes]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            aarch64,
                                                            [
                                                                'if',
                                                                ['u<=', nbytes, 64],
                                                                [tailcall, "rt_w1f_u8_copy_short", res, ['+', cur, 16], sp, nbytes],
                                                                [tailcall, "rt_w1f_u8_copy_avx_ret", res, ['+', cur, 16], sp, nbytes]
                                                            ]
                                                        ],
                                                        [portable, [memcpy, ['i64->ptr', ['+', cur, 16]], ['i64->ptr', sp], nbytes]]
                                                    ],
                                                    [ret, res]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [tailcall, "rt_w1d_bytes_from_tvec_slow", v, st, cnt, sh]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 16).
% local
xa_air_rt_w1d_bgrp_16() ->
    [
        [
            routine,
            "rt_w1d_f64_mul_add1_slow",
            [[a, val], [b, val], [na, i64], [alpha, f64]],
            '->',
            [val],
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, na, 5]]]],
            [
                'let*',
                [
                    ['$x2', totb, ['+', 16, [shl, na, 3]], p, [call, "rt_alloc", totb]],
                    [pp, ptr, ['i64->ptr', p]],
                    [pa, ptr, ['i64->ptr', ['+', ['val->i64', a], 11]]],
                    [pb, ptr, ['i64->ptr', ['+', ['val->i64', b], 11]]],
                    [pd, ptr, ['i64->ptr', ['+', p, 16]]]
                ],
                ['$x3', pp, 0, ['or', [shl, totb, 8], 56], 8, na],
                [
                    impl,
                    [
                        'x86-64',
                        [
                            'if',
                            ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0],
                            ['call-void', "rt_w1x_f64_mul_add1_avx", pa, pb, pd, na, alpha, 1.0],
                            ['call-void', "rt_w1x_f64_mul_add1_sse", pa, pb, pd, na, alpha, 1.0]
                        ]
                    ],
                    [aarch64, ['call-void', "rt_w1x_f64_mul_add1_sse", pa, pb, pd, na, alpha, 1.0]],
                    [
                        portable,
                        [
                            'let',
                            [[i, i64, 0]],
                            [
                                while,
                                ['<', i, na],
                                [
                                    storex,
                                    f64,
                                    pd,
                                    i,
                                    8,
                                    0,
                                    [fmul, [loadx, f64, pa, i, 8, 0], [fadd, 1.0, [fmul, alpha, [loadx, f64, pb, i, 8, 0]]]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ]
                    ]
                ],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ],
        [
            routine,
            "rt_b_f64_vec_mul_add1",
            [[a, val], [b, val], [alpha_v, val]],
            val,
            [
                '$x9',
                [wa, ['val->i64', a], wb, ['val->i64', b], wal, ['val->i64', alpha_v]],
                [
                    '$x16',
                    ['or', ['!=', ['and', wa, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wa], -5], 248], 56]],
                    "rt_w1d_err_not_f64v_val",
                    wa
                ],
                [
                    '$x16',
                    ['or', ['!=', ['and', wb, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wb], -5], 248], 56]],
                    "rt_w1d_err_not_f64v_val",
                    wb
                ],
                [
                    'let*',
                    [
                        [
                            alpha,
                            f64,
                            [
                                'if',
                                ['and', ['==', ['and', wal, 7], 5], ['==', ['and', ['$x6', wal, -5], 248], 216]],
                                [load, f64, ['i64->ptr', wal], 3],
                                [call, "rt_w1d_val_to_f64", alpha_v]
                            ]
                        ],
                        ['$x2', na, [load, i64, ['i64->ptr', wa], 3], nb, [load, i64, ['i64->ptr', wb], 3]]
                    ],
                    ['if', ['!=', na, nb], [tailcall, "rt_prim_oob_val"]],
                    [
                        '$x8',
                        [totb, ['+', 16, [shl, na, 3]], cur, ['hp-get'], nxt, ['+', cur, totb]],
                        [
                            'if',
                            [
                                'and',
                                ['!=', ['tc-load', sandbox], 2],
                                ['u<', totb, 262144],
                                ['u>=', nxt, cur],
                                ['u<=', nxt, ['hl-get']]
                            ],
                            [
                                'let',
                                [
                                    [pp, ptr, ['i64->ptr', cur]],
                                    [pa, ptr, ['i64->ptr', ['+', wa, 11]]],
                                    [pb, ptr, ['i64->ptr', ['+', wb, 11]]],
                                    [pd, ptr, ['i64->ptr', ['+', cur, 16]]]
                                ],
                                ['hp-set', nxt],
                                ['$x3', pp, 0, ['or', [shl, totb, 8], 56], 8, na],
                                [
                                    impl,
                                    [
                                        'x86-64',
                                        [
                                            'if',
                                            ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0],
                                            ['call-void', "rt_w1x_f64_mul_add1_avx", pa, pb, pd, na, alpha, 1.0],
                                            ['call-void', "rt_w1x_f64_mul_add1_sse", pa, pb, pd, na, alpha, 1.0]
                                        ]
                                    ],
                                    [aarch64, ['call-void', "rt_w1x_f64_mul_add1_sse", pa, pb, pd, na, alpha, 1.0]],
                                    [
                                        portable,
                                        [
                                            'let',
                                            [[i, i64, 0]],
                                            [
                                                while,
                                                ['<', i, na],
                                                [
                                                    storex,
                                                    f64,
                                                    pd,
                                                    i,
                                                    8,
                                                    0,
                                                    [fmul, [loadx, f64, pa, i, 8, 0], [fadd, 1.0, [fmul, alpha, [loadx, f64, pb, i, 8, 0]]]]
                                                ],
                                                ['set!', i, ['+', i, 1]]
                                            ]
                                        ]
                                    ]
                                ],
                                [ret, ['i64->val', ['or', cur, 5]]]
                            ]
                        ],
                        [tailcall, "rt_w1d_f64_mul_add1_slow", a, b, na, alpha]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_f64_vec_scatter_add2",
            [[idx, val], [va, val], [vb, val], [lo_v, val], [hi_v, val], [nb_v, val]],
            '->',
            [val],
            [
                '$x9',
                [
                    wi,
                    ['val->i64', idx],
                    wa,
                    ['val->i64', va],
                    wb,
                    ['val->i64', vb],
                    wlo,
                    ['val->i64', lo_v],
                    whi,
                    ['val->i64', hi_v],
                    wnb,
                    ['val->i64', nb_v]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wi, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wi], -5], 248], 184]],
                    [tailcall, "rt_w1d_err_not_i32v_val", wi]
                ],
                [
                    '$x16',
                    ['or', ['!=', ['and', wa, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wa], -5], 248], 56]],
                    "rt_w1d_err_not_f64v_val",
                    wa
                ],
                [
                    '$x16',
                    ['or', ['!=', ['and', wb, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wb], -5], 248], 56]],
                    "rt_w1d_err_not_f64v_val",
                    wb
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wlo, 7], 0], ['!=', ['and', whi, 7], 0], ['!=', ['and', wnb, 7], 0]],
                    [tailcall, "rt_w1d_err_not_num_val"]
                ],
                [
                    '$x9',
                    [
                        ni,
                        [load, i64, ['i64->ptr', wi], 3],
                        na,
                        [load, i64, ['i64->ptr', wa], 3],
                        nbv,
                        [load, i64, ['i64->ptr', wb], 3],
                        lo,
                        [sar, wlo, 3],
                        hi,
                        [sar, whi, 3],
                        nb,
                        [sar, wnb, 3]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['<', lo, 0],
                            ['<', hi, lo],
                            ['>', hi, ni],
                            ['>', hi, na],
                            ['>', hi, nbv],
                            ['<', nb, 0],
                            ['>', nb, 1048576]
                        ],
                        [tailcall, "rt_prim_oob_val"]
                    ],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        ['call-void', "rt_w1d_sb_charge", ['+', ['+', 1, [shr, ['-', hi, lo], 5]], [shr, nb, 2]]]
                    ],
                    [
                        '$x8',
                        [totb, ['+', 16, [shl, nb, 3]], pa, [call, "rt_alloc", totb]],
                        [-84, pa],
                        [
                            'let*',
                            [[da_v, val, ['i64->val', ['or', pa, 5]]], [pb, i64, [call, "rt_alloc", totb]]],
                            [-84, pb],
                            [
                                'let*',
                                [
                                    [db_v, val, ['i64->val', ['or', pb, 5]]],
                                    [ip, ptr, ['i64->ptr', ['+', ['val->i64', idx], 11]]],
                                    [vap, ptr, ['i64->ptr', ['+', ['val->i64', va], 11]]],
                                    [vbp, ptr, ['i64->ptr', ['+', ['val->i64', vb], 11]]],
                                    [dap, ptr, ['i64->ptr', ['+', ['val->i64', da_v], 11]]],
                                    [dbp, ptr, ['i64->ptr', ['+', ['val->i64', db_v], 11]]],
                                    [i, i64, lo]
                                ],
                                [
                                    while,
                                    ['<', i, hi],
                                    [
                                        'let',
                                        [[g, i64, [sext, i64, [loadx, i32, ip, i, 4, 0]]]],
                                        ['$x11', ['u<', g, nb], [-85, dap, vap, dbp, vbp]],
                                        ['set!', i, ['+', i, 1]]
                                    ]
                                ],
                                [ret, [call, "rt_b_cons", da_v, db_v]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 17).
% local
xa_air_rt_w1d_bgrp_17() ->
    [
        [
            routine,
            "rt_b_i32_vec_filter_sel",
            [[v, val], [sel, val], [mn_v, val], [mx_v, val]],
            '->',
            [val],
            [
                '$x9',
                [wv, ['val->i64', v], ws, ['val->i64', sel], wmn, ['val->i64', mn_v], wmx, ['val->i64', mx_v]],
                [
                    'if',
                    ['or', ['!=', ['and', wv, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wv], -5], 248], 184]],
                    [tailcall, "rt_w1d_err_not_i32v_val", wv]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', ws, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', ws], -5], 248], 184]],
                    [tailcall, "rt_w1d_err_not_i32v_val", ws]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wmn, 7], 0], ['!=', ['and', wmx, 7], 0]],
                    [tailcall, "rt_w1d_err_not_num_val"]
                ],
                [
                    '$x9',
                    [
                        vn,
                        [load, i64, ['i64->ptr', wv], 3],
                        sn,
                        [load, i64, ['i64->ptr', ws], 3],
                        mn,
                        [sar, wmn, 3],
                        mx,
                        [sar, wmx, 3]
                    ],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, sn, 5]]]],
                    [
                        'if',
                        ['or', ['==', sn, 0], ['>', mn, mx]],
                        [
                            'let*',
                            [[p0, i64, [call, "rt_alloc", 16]], [pp0, ptr, ['i64->ptr', p0]]],
                            [store, i64, pp0, 0, ['or', [shl, 16, 8], 184]],
                            [store, i64, pp0, 8, 0],
                            [ret, ['i64->val', ['or', p0, 5]]]
                        ]
                    ],
                    [
                        'let',
                        [[span, i64, ['-', mx, mn]]],
                        [
                            'if',
                            ['<=', sn, 4096],
                            [
                                'let*',
                                [
                                    [sbuf, ptr, [alloca, 16388]],
                                    [sbuf_i, i64, ['ptr->i64', sbuf]],
                                    [vp, ptr, ['i64->ptr', ['+', ['val->i64', v], 11]]],
                                    [sp, ptr, ['i64->ptr', ['+', ['val->i64', sel], 11]]],
                                    ['$x2', j, 0, k, 0]
                                ],
                                [
                                    while,
                                    ['<', j, sn],
                                    [
                                        'let',
                                        [[r, i64, [sext, i64, [loadx, i32, sp, j, 4, 0]]]],
                                        ['if', ['u>=', r, vn], [tailcall, "rt_prim_oob_val"]],
                                        [
                                            '$x9',
                                            [x, [sext, i64, [loadx, i32, vp, r, 4, 0]]],
                                            [storex, i32, sbuf, k, 4, 0, [trunc, i32, r]],
                                            ['$x23', k, [select, ['u<=', ['-', x, mn], span], 1, 0]],
                                            ['set!', j, ['+', j, 1]]
                                        ]
                                    ]
                                ],
                                [
                                    'let*',
                                    [
                                        [nb, i64, [shl, k, 2]],
                                        [totb, i64, ['and', ['+', ['+', 16, nb], 7], -8]],
                                        [p, i64, [call, "rt_alloc", totb]],
                                        [pp, ptr, ['i64->ptr', p]]
                                    ],
                                    [store, i64, pp, 0, ['or', [shl, totb, 8], 184]],
                                    [store, i64, pp, 8, k],
                                    [
                                        'if',
                                        ['>', nb, 0],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', ['+', p, ['-', totb, 8]]], 0, 0],
                                            [memcpy, ['i64->ptr', ['+', p, 16]], ['i64->ptr', sbuf_i], nb]
                                        ]
                                    ],
                                    [ret, ['i64->val', ['or', p, 5]]]
                                ]
                            ],
                            [
                                'let',
                                [
                                    [vp0, ptr, ['i64->ptr', ['+', ['val->i64', v], 11]]],
                                    [sp0, ptr, ['i64->ptr', ['+', ['val->i64', sel], 11]]],
                                    ['$x2', j, 0, k_tot, 0]
                                ],
                                [
                                    while,
                                    ['<', j, sn],
                                    [
                                        'let',
                                        [[r, i64, [sext, i64, [loadx, i32, sp0, j, 4, 0]]]],
                                        ['if', ['u>=', r, vn], [tailcall, "rt_prim_oob_val"]],
                                        ['$x23', k_tot, [select, ['u<=', ['-', [sext, i64, [loadx, i32, vp0, r, 4, 0]], mn], span], 1, 0]]
                                    ],
                                    ['set!', j, ['+', j, 1]]
                                ],
                                [
                                    'if',
                                    ['==', k_tot, 0],
                                    [
                                        'let*',
                                        [[p0, i64, [call, "rt_alloc", 16]], [pp0, ptr, ['i64->ptr', p0]]],
                                        [store, i64, pp0, 0, ['or', [shl, 16, 8], 184]],
                                        [store, i64, pp0, 8, 0],
                                        [ret, ['i64->val', ['or', p0, 5]]]
                                    ]
                                ],
                                [
                                    'let*',
                                    [
                                        ['$x2', totb, ['and', ['+', ['+', 16, [shl, k_tot, 2]], 7], -8], p, [call, "rt_alloc", totb]],
                                        [pp, ptr, ['i64->ptr', p]],
                                        [vp, ptr, ['i64->ptr', ['+', ['val->i64', v], 11]]],
                                        [sp, ptr, ['i64->ptr', ['+', ['val->i64', sel], 11]]],
                                        [dp, ptr, ['i64->ptr', ['+', p, 16]]],
                                        [k, i64, 0]
                                    ],
                                    ['$x3', pp, 0, ['or', [shl, totb, 8], 184], 8, k_tot],
                                    [store, i64, ['i64->ptr', ['+', p, ['-', totb, 8]]], 0, 0],
                                    ['set!', j, 0],
                                    [
                                        while,
                                        ['<', j, sn],
                                        [
                                            '$x8',
                                            [r, [sext, i64, [loadx, i32, sp, j, 4, 0]], x, [sext, i64, [loadx, i32, vp, r, 4, 0]]],
                                            [storex, i32, dp, k, 4, 0, [trunc, i32, r]],
                                            ['$x23', k, [select, ['u<=', ['-', x, mn], span], 1, 0]],
                                            ['if', ['==', k, k_tot], [break]]
                                        ],
                                        ['set!', j, ['+', j, 1]]
                                    ],
                                    [ret, ['i64->val', ['or', p, 5]]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_f64_vec_dot_sel",
            [[a, val], [b, val], [sel, val]],
            val,
            [
                '$x9',
                [wa, ['val->i64', a], wb, ['val->i64', b], ws, ['val->i64', sel]],
                [
                    '$x16',
                    ['or', ['!=', ['and', wa, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wa], -5], 248], 56]],
                    "rt_w1d_err_not_f64v_val",
                    wa
                ],
                [
                    '$x16',
                    ['or', ['!=', ['and', wb, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wb], -5], 248], 56]],
                    "rt_w1d_err_not_f64v_val",
                    wb
                ],
                [
                    'if',
                    ['or', ['!=', ['and', ws, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', ws], -5], 248], 184]],
                    [tailcall, "rt_w1d_err_not_i32v_val", ws]
                ],
                [
                    '$x9',
                    [
                        na,
                        [load, i64, ['i64->ptr', wa], 3],
                        nb,
                        [load, i64, ['i64->ptr', wb], 3],
                        sn,
                        [load, i64, ['i64->ptr', ws], 3]
                    ],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, sn, 5]]]],
                    [
                        'let',
                        [
                            [ap, ptr, ['i64->ptr', ['+', wa, 11]]],
                            [bp, ptr, ['i64->ptr', ['+', wb, 11]]],
                            [sp, ptr, ['i64->ptr', ['+', ws, 11]]],
                            ['$x2', lim, [select, ['<', na, nb], na, nb], j, 0],
                            [acc, f64, 0.0]
                        ],
                        [
                            while,
                            ['<', j, sn],
                            [
                                'let',
                                [[r, i64, [sext, i64, [loadx, i32, sp, j, 4, 0]]]],
                                ['if', ['u>=', r, lim], [tailcall, "rt_prim_oob_val"]],
                                ['set!', acc, [83, acc, r]],
                                ['set!', j, ['+', j, 1]]
                            ]
                        ],
                        [tailcall, "rt_f64_box", acc]
                    ]
                ]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 18).
% local
xa_air_rt_w1d_bgrp_18() ->
    [
        [
            routine,
            "rt_w1d_i32_mask_range_run",
            [[vp, ptr], [dp, ptr], ['$x7', lo, hi, mn, mx], [res, val]],
            val,
            [
                '$x8',
                [cnt, ['-', hi, lo], nb, [shr, ['+', cnt, 7], 3]],
                [
                    '$x11',
                    ['or', ['==', cnt, 0], ['>', mn, mx]],
                    ['if', ['>', nb, 0], [memset, dp, [trunc, i8, 0], nb]],
                    [ret, res]
                ],
                [
                    impl,
                    [
                        'x86-64',
                        [
                            '$x11',
                            ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0],
                            ['call-void', "rt_w1x_i32_mask_range_avx", vp, dp, lo, hi, mn, mx],
                            [ret, res]
                        ]
                    ],
                    [aarch64, ['call-void', "rt_w1x_i32_mask_range_avx", vp, dp, lo, hi, mn, mx], [ret, res]]
                ],
                [
                    '$x9',
                    [span, ['-', mx, mn], bi, 0, off, 0],
                    [
                        while,
                        ['<', off, cnt],
                        [
                            '$x9',
                            [b, 0, bit, 0, lim, [select, ['<', ['+', off, 8], cnt], ['+', off, 8], cnt]],
                            [
                                while,
                                ['<', ['+', off, bit], lim],
                                [
                                    'if',
                                    ['u<=', ['-', [sext, i64, [loadx, i32, vp, ['+', lo, ['+', off, bit]], 4, 0]], mn], span],
                                    ['set!', b, ['or', b, [shl, 1, bit]]]
                                ],
                                ['set!', bit, ['+', bit, 1]]
                            ],
                            [storex, i8, dp, bi, 1, 0, [trunc, i8, b]],
                            ['set!', bi, ['+', bi, 1]],
                            ['set!', off, ['+', off, 8]]
                        ]
                    ],
                    [ret, res]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_i32_mask_range_slow",
            [[v, val], [lo, i64], [hi, i64], [mn, i64], [mx, i64], [nb, i64]],
            '->',
            [val],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['-', hi, lo], 5]]]
            ],
            [
                'let*',
                [['$x2', totb, ['and', ['+', nb, 23], -8], p, [call, "rt_alloc", totb]], [pp, ptr, ['i64->ptr', p]]],
                ['$x3', pp, 0, ['or', [shl, totb, 8], 248], 8, nb],
                ['if', ['>', nb, 0], [store, i64, ['i64->ptr', ['+', p, ['-', totb, 8]]], 0, 0]],
                [
                    tailcall,
                    "rt_w1d_i32_mask_range_run",
                    ['i64->ptr', ['+', ['val->i64', v], 11]],
                    ['i64->ptr', ['+', p, 16]],
                    lo,
                    hi,
                    mn,
                    mx,
                    ['i64->val', ['or', p, 5]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_i32_vec_mask_range",
            [[v, val], [lo_v, val], [hi_v, val], [mn_v, val], [mx_v, val]],
            val,
            [
                '$x9',
                [
                    wv,
                    ['val->i64', v],
                    wlo,
                    ['val->i64', lo_v],
                    whi,
                    ['val->i64', hi_v],
                    wmn,
                    ['val->i64', mn_v],
                    wmx,
                    ['val->i64', mx_v]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wv, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wv], -5], 248], 184]],
                    [tailcall, "rt_w1d_err_not_i32v_val", wv]
                ],
                [
                    '$x12',
                    ['and', ['or', ['or', wlo, whi], ['or', wmn, wmx]], 7],
                    [tailcall, "rt_w1d_err_not_num_val"]
                ],
                [
                    '$x9',
                    [
                        n,
                        [load, i64, ['i64->ptr', wv], 3],
                        lo,
                        [sar, wlo, 3],
                        hi,
                        [sar, whi, 3],
                        mn,
                        [sar, wmn, 3],
                        mx,
                        [sar, wmx, 3]
                    ],
                    ['if', ['or', ['<', lo, 0], ['<', hi, lo], ['>', hi, n]], [tailcall, "rt_prim_oob_val"]],
                    [
                        'if',
                        ['or', ['<', mn, -2147483648], ['>', mn, 2147483647], ['<', mx, -2147483648], ['>', mx, 2147483647]],
                        [tailcall, "rt_w1d_err_i32_rng_val"]
                    ],
                    [
                        '$x8',
                        [
                            nb,
                            [shr, ['+', ['-', hi, lo], 7], 3],
                            totb,
                            ['and', ['+', nb, 23], -8],
                            cur,
                            ['hp-get'],
                            nxt,
                            ['+', cur, totb]
                        ],
                        [
                            'if',
                            [
                                'and',
                                ['!=', ['tc-load', sandbox], 2],
                                ['u<', totb, 262144],
                                ['u>=', nxt, cur],
                                ['u<=', nxt, ['hl-get']]
                            ],
                            [
                                'let',
                                [[pp, ptr, ['i64->ptr', cur]]],
                                ['hp-set', nxt],
                                ['$x3', pp, 0, ['or', [shl, totb, 8], 248], 8, nb],
                                ['if', ['>', nb, 0], [store, i64, ['i64->ptr', nxt], -8, 0]],
                                [
                                    tailcall,
                                    "rt_w1d_i32_mask_range_run",
                                    ['i64->ptr', ['+', wv, 11]],
                                    ['i64->ptr', ['+', cur, 16]],
                                    lo,
                                    hi,
                                    mn,
                                    mx,
                                    ['i64->val', ['or', cur, 5]]
                                ]
                            ]
                        ],
                        [tailcall, "rt_w1d_i32_mask_range_slow", v, lo, hi, mn, mx, nb]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_f64_mask_range",
            10,
            [[vp, ptr], [mp, ptr], [dp, ptr], [lo, i64], [vn, i64], [nb, i64], [mn, f64], [mx, f64]],
            [tailcall, "rt_w1x_f64_mask_range_avx", vp, mp, dp, lo, vn, nb, mn, mx],
            [
                'let*',
                [
                    [x, f64, [loadx, f64, vp, idx, 8, 0]],
                    [ok, i64, ['and', [select, ['f>=', x, mn], 1, 0], [select, ['f<=', x, mx], 1, 0]]]
                ],
                ['set!', ow, ['$x20', ow, ok, tz]]
            ],
            [
                'let',
                [[x, f64, [loadx, f64, vp, idx, 8, 0]]],
                [
                    'set!',
                    ob,
                    ['$x20', ob, ['and', [select, ['f>=', x, mn], 1, 0], [select, ['f<=', x, mx], 1, 0]], tz]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_f64_mask_lt",
            10,
            [[vp, ptr], [mp, ptr], [dp, ptr], [lo, i64], [vn, i64], [nb, i64], [mx, f64]],
            [tailcall, "rt_w1x_f64_mask_lt_avx", vp, mp, dp, lo, vn, nb, mx],
            [
                '$x9',
                [ok, [select, ['f<', [loadx, f64, vp, idx, 8, 0], mx], 1, 0]],
                ['set!', ow, ['$x20', ow, ok, tz]]
            ],
            ['set!', ob, ['$x20', ob, [select, ['f<', [loadx, f64, vp, idx, 8, 0], mx], 1, 0], tz]]
        ],
        [
            routine,
            "rt_w1d_f64_mask_gt",
            10,
            [[vp, ptr], [mp, ptr], [dp, ptr], [lo, i64], [vn, i64], [nb, i64], [mn, f64]],
            [tailcall, "rt_w1x_f64_mask_gt_avx", vp, mp, dp, lo, vn, nb, mn],
            [
                '$x9',
                [ok, [select, ['f>', [loadx, f64, vp, idx, 8, 0], mn], 1, 0]],
                ['set!', ow, ['$x20', ow, ok, tz]]
            ],
            ['set!', ob, ['$x20', ob, [select, ['f>', [loadx, f64, vp, idx, 8, 0], mn], 1, 0], tz]]
        ],
        [
            routine,
            "rt_w1d_f64_mask_filter_slow",
            [[v, val], [mask, val], [lo, i64], [vn, i64], [nb, i64], [op, i64], [mn, f64], [mx, f64]],
            '->',
            [val],
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, nb]]],
            [
                'let*',
                [
                    ['$x2', totb, ['and', ['+', nb, 23], -8], p, [call, "rt_alloc", totb]],
                    [pp, ptr, ['i64->ptr', p]],
                    [vp, ptr, ['i64->ptr', ['+', ['val->i64', v], 11]]],
                    [mp, ptr, ['i64->ptr', ['+', ['val->i64', mask], 11]]],
                    [dp, ptr, ['i64->ptr', ['+', p, 16]]]
                ],
                ['$x3', pp, 0, ['or', [shl, totb, 8], 248], 8, nb],
                ['if', ['>', nb, 0], [store, i64, ['i64->ptr', ['+', p, ['-', totb, 8]]], 0, 0]],
                [
                    'if',
                    ['==', op, 0],
                    ['call-void', "rt_w1d_f64_mask_range", vp, mp, dp, lo, vn, nb, mn, mx],
                    [
                        'if',
                        ['==', op, 1],
                        ['call-void', "rt_w1d_f64_mask_lt", vp, mp, dp, lo, vn, nb, mx],
                        ['call-void', "rt_w1d_f64_mask_gt", vp, mp, dp, lo, vn, nb, mn]
                    ]
                ],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 19).
% local
xa_air_rt_w1d_bgrp_19() ->
    [
        [
            routine,
            "rt_b_f64_vec_mask_filter",
            [[v, val], [mask, val], [lo_v, val], [op_v, val], [mn_v, val], [mx_v, val]],
            val,
            [
                '$x9',
                [wv, ['val->i64', v], wm, ['val->i64', mask], wlo, ['val->i64', lo_v], wop, ['val->i64', op_v]],
                [
                    'if',
                    ['or', ['!=', ['and', wv, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wv], -5], 248], 56]],
                    [tailcall, "rt_w1d_err_not_f64v_val", wv]
                ],
                [
                    '$x16',
                    ['or', ['!=', ['and', wm, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wm], -5], 248], 248]],
                    "rt_w1d_err_not_u8v_val",
                    wm
                ],
                ['$x12', ['and', ['or', wlo, wop], 7], [tailcall, "rt_w1d_err_not_num_val"]],
                [
                    'let*',
                    [
                        [mn, f64, [call, "rt_w1d_val_to_f64", mn_v]],
                        [mx, f64, [call, "rt_w1d_val_to_f64", mx_v]],
                        [
                            '$x2',
                            vn,
                            [load, i64, ['i64->ptr', wv], 3],
                            nb,
                            [load, i64, ['i64->ptr', wm], 3],
                            lo,
                            [sar, wlo, 3],
                            op,
                            [sar, wop, 3]
                        ]
                    ],
                    [
                        'if',
                        ['or', ['<', lo, 0], ['>', lo, vn], ['<', op, 0], ['>', op, 2]],
                        [tailcall, "rt_prim_oob_val"]
                    ],
                    [
                        '$x8',
                        [totb, ['and', ['+', nb, 23], -8], cur, ['hp-get'], nxt, ['+', cur, totb]],
                        [
                            'if',
                            [
                                'and',
                                ['!=', ['tc-load', sandbox], 2],
                                ['u<', totb, 262144],
                                ['u>=', nxt, cur],
                                ['u<=', nxt, ['hl-get']]
                            ],
                            [
                                'let',
                                [
                                    [pp, ptr, ['i64->ptr', cur]],
                                    [vp, ptr, ['i64->ptr', ['+', wv, 11]]],
                                    [mp, ptr, ['i64->ptr', ['+', wm, 11]]],
                                    [dp, ptr, ['i64->ptr', ['+', cur, 16]]]
                                ],
                                ['hp-set', nxt],
                                ['$x3', pp, 0, ['or', [shl, totb, 8], 248], 8, nb],
                                ['if', ['>', nb, 0], [store, i64, ['i64->ptr', nxt], -8, 0]],
                                [
                                    'if',
                                    ['==', op, 0],
                                    ['call-void', "rt_w1d_f64_mask_range", vp, mp, dp, lo, vn, nb, mn, mx],
                                    [
                                        'if',
                                        ['==', op, 1],
                                        ['call-void', "rt_w1d_f64_mask_lt", vp, mp, dp, lo, vn, nb, mx],
                                        ['call-void', "rt_w1d_f64_mask_gt", vp, mp, dp, lo, vn, nb, mn]
                                    ]
                                ],
                                [ret, ['i64->val', ['or', cur, 5]]]
                            ]
                        ],
                        [tailcall, "rt_w1d_f64_mask_filter_slow", v, mask, lo, vn, nb, op, mn, mx]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_f64_vec_mask_dot",
            [[a, val], [b, val], [mask, val], [lo_v, val]],
            val,
            [
                '$x9',
                [wa, ['val->i64', a], wb, ['val->i64', b], wm, ['val->i64', mask], wlo, ['val->i64', lo_v]],
                [
                    '$x16',
                    [
                        'or',
                        ['!=', ['and', wa, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', wa], -5], 248], 56],
                        ['!=', ['and', wb, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', wb], -5], 248], 56]
                    ],
                    "rt_w1d_err_not_f64v_val",
                    wa
                ],
                [
                    '$x16',
                    ['or', ['!=', ['and', wm, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wm], -5], 248], 248]],
                    "rt_w1d_err_not_u8v_val",
                    wm
                ],
                ['if', ['!=', ['and', wlo, 7], 0], [tailcall, "rt_w1d_err_not_num_val"]],
                [
                    '$x9',
                    [
                        na,
                        [load, i64, ['i64->ptr', wa], 3],
                        nb_v,
                        [load, i64, ['i64->ptr', wb], 3],
                        nb,
                        [load, i64, ['i64->ptr', wm], 3],
                        lo,
                        [sar, wlo, 3]
                    ],
                    ['if', ['<', lo, 0], [tailcall, "rt_prim_oob_val"]],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, nb]]],
                    [
                        'let',
                        [
                            [ap, ptr, ['i64->ptr', ['+', wa, 11]]],
                            [bp, ptr, ['i64->ptr', ['+', wb, 11]]],
                            [mp, ptr, ['i64->ptr', ['+', wm, 11]]],
                            ['$x2', lim, [select, ['<', na, nb_v], na, nb_v], nb8, ['and', nb, -8], bi, 0],
                            [acc, f64, 0.0]
                        ],
                        [
                            'if',
                            ['and', ['<=', lo, lim], ['<=', [shl, nb8, 3], ['-', lim, lo]]],
                            [
                                'let',
                                [[acc0, f64, 0.0], [acc1, f64, 0.0]],
                                [
                                    while,
                                    ['<', bi, nb8],
                                    [
                                        '$x9',
                                        [mw, ['$x6', ['+', ['ptr->i64', mp], bi], 0]],
                                        [
                                            '$x12',
                                            mw,
                                            [
                                                '$x9',
                                                [base, ['+', lo, [shl, bi, 3]]],
                                                [
                                                    while,
                                                    ['!=', mw, 0],
                                                    [
                                                        '$x8',
                                                        [tz0, [ctz, mw], m1, ['and', mw, ['-', mw, 1]], i0, ['+', base, tz0]],
                                                        ['set!', acc0, [83, acc0, i0]],
                                                        ['$x13', m1, [break]],
                                                        [
                                                            '$x8',
                                                            [tz1, [ctz, m1], i1, ['+', base, tz1]],
                                                            ['$x10', acc1, [83, acc1, i1], mw, ['and', m1, ['-', m1, 1]]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['$x23', bi, 8]
                                ],
                                ['set!', acc, [fadd, acc0, acc1]]
                            ],
                            [
                                while,
                                ['<', bi, nb8],
                                [
                                    '$x9',
                                    [mw, ['$x6', ['+', ['ptr->i64', mp], bi], 0]],
                                    [
                                        '$x12',
                                        mw,
                                        [
                                            '$x9',
                                            [base, ['+', lo, [shl, bi, 3]]],
                                            [
                                                while,
                                                ['!=', mw, 0],
                                                [
                                                    '$x8',
                                                    [tz, [ctz, mw], idx, ['+', base, tz]],
                                                    ['if', ['u>=', idx, lim], [tailcall, "rt_prim_oob_val"]],
                                                    ['$x10', acc, [83, acc, idx], mw, ['and', mw, ['-', mw, 1]]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                ['$x23', bi, 8]
                            ]
                        ],
                        [
                            while,
                            ['<', bi, nb],
                            [
                                'let',
                                [[mb, i64, [zext, i64, [loadx, i8, mp, bi, 1, 0]]]],
                                [
                                    '$x12',
                                    mb,
                                    [
                                        '$x9',
                                        [base, ['+', lo, [shl, bi, 3]]],
                                        [
                                            while,
                                            ['!=', mb, 0],
                                            [
                                                '$x8',
                                                [tz, [ctz, mb], idx, ['+', base, tz]],
                                                ['if', ['u>=', idx, lim], [tailcall, "rt_prim_oob_val"]],
                                                ['$x10', acc, [83, acc, idx], mb, ['and', mb, ['-', mb, 1]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', bi, ['+', bi, 1]]
                        ],
                        [tailcall, "rt_f64_box", acc]
                    ]
                ]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 20).
% local
xa_air_rt_w1d_bgrp_20() ->
    [
        [
            routine,
            "rt_w1d_f32_dot32_sc",
            [[qp, i64], [rp, i64], [dim, i64]],
            '->',
            [f64],
            [attrs, noguard],
            [
                'let',
                [
                    [acc, ptr, [alloca, 128]],
                    [pq, ptr, ['i64->ptr', qp]],
                    [pr, ptr, ['i64->ptr', rp]],
                    ['$x2', lim16, ['and', dim, -16], j, 0, k, 0],
                    [d, f64, [f, 0.0]]
                ],
                [while, ['<', j, 16], [storex, f64, acc, j, 8, 0, [f, 0.0]], ['set!', j, ['+', j, 1]]],
                [
                    while,
                    ['<', k, lim16],
                    ['set!', j, 0],
                    [
                        while,
                        ['<', j, 16],
                        [
                            storex,
                            f64,
                            acc,
                            j,
                            8,
                            0,
                            [
                                'f32->f64',
                                [
                                    'f64->f32',
                                    [
                                        fma,
                                        ['f32->f64', [loadx, f32, pq, j, 4, 0]],
                                        ['f32->f64', [loadx, f32, pr, j, 4, 0]],
                                        [loadx, f64, acc, j, 8, 0]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', j, ['+', j, 1]]
                    ],
                    ['$x10', pq, ['ptr+', pq, 64], pr, ['ptr+', pr, 64]],
                    ['set!', k, ['+', k, 16]]
                ],
                [
                    'if',
                    ['<=', ['+', k, 8], dim],
                    [
                        progn,
                        ['set!', j, 0],
                        [
                            while,
                            ['<', j, 8],
                            [
                                storex,
                                f64,
                                acc,
                                j,
                                8,
                                0,
                                [
                                    'f32->f64',
                                    [
                                        'f64->f32',
                                        [
                                            fma,
                                            ['f32->f64', [loadx, f32, pq, j, 4, 0]],
                                            ['f32->f64', [loadx, f32, pr, j, 4, 0]],
                                            [loadx, f64, acc, j, 8, 0]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', j, ['+', j, 1]]
                        ],
                        ['$x10', pq, ['ptr+', pq, 32], pr, ['ptr+', pr, 32]],
                        ['set!', k, ['+', k, 8]]
                    ]
                ],
                ['set!', j, 0],
                [
                    while,
                    ['<', j, 8],
                    [
                        storex,
                        f64,
                        acc,
                        j,
                        8,
                        0,
                        ['f32->f64', ['f64->f32', [fadd, [loadx, f64, acc, j, 8, 0], [loadx, f64, acc, j, 8, 64]]]]
                    ],
                    ['set!', j, ['+', j, 1]]
                ],
                [
                    'set!',
                    d,
                    [
                        fadd,
                        [
                            fadd,
                            [fadd, [load, f64, acc, 0], [load, f64, acc, 32]],
                            [fadd, [load, f64, acc, 16], [load, f64, acc, 48]]
                        ],
                        [
                            fadd,
                            [fadd, [load, f64, acc, 8], [load, f64, acc, 40]],
                            [fadd, [load, f64, acc, 24], [load, f64, acc, 56]]
                        ]
                    ]
                ],
                [
                    while,
                    ['<', k, dim],
                    ['set!', d, [fadd, d, [fmul, ['f32->f64', [load, f32, pq, 0]], ['f32->f64', [load, f32, pr, 0]]]]],
                    ['set!', pq, ['ptr+', pq, 4]],
                    ['set!', pr, ['ptr+', pr, 4]],
                    ['set!', k, ['+', k, 1]]
                ],
                [ret, d]
            ]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 21).
% local
xa_air_rt_w1d_bgrp_21() ->
    [[routine, "rt_w1d_f32_dots", [[qp, i64], [fp, i64], [dim, i64], [rs, i64], [idp, i64], [start, i64], [cnt, i64], [op, i64]], '->', nil, [attrs, noguard], [
        impl,
        [
            'x86-64',
            [
                '$x9',
                [
                    has,
                    [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0],
                    rb4,
                    [shl, rs, 2],
                    lim16,
                    ['and', dim, -16],
                    i,
                    0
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
                    '$x16',
                    ['==', idp, 0],
                    "rt_w1d_f32_dots_seq_x64",
                    qp,
                    ['+', fp, ['*', start, rb4]],
                    dim,
                    rb4,
                    cnt,
                    op
                ],
                [
                    while,
                    ['<', i, cnt],
                    [
                        'let*',
                        [
                            [
                                '$x2',
                                i1,
                                [select, ['<', ['+', i, 1], cnt], ['+', i, 1], i],
                                i2,
                                [select, ['<', ['+', i, 2], cnt], ['+', i, 2], i1],
                                i3,
                                [select, ['<', ['+', i, 3], cnt], ['+', i, 3], i2]
                            ],
                            [-72, r0, i, r1, i1, r2, i2, r3, i3],
                            [-73, pa, r0, pb, r1, pc, r2, pd, r3],
                            [pq, ptr, ['i64->ptr', qp]],
                            [a0, [vec, f32, 8], [vzero, [vec, f32, 8]]],
                            [a1, [vec, f32, 8], [vzero, [vec, f32, 8]]],
                            [b0, [vec, f32, 8], [vzero, [vec, f32, 8]]],
                            [b1, [vec, f32, 8], [vzero, [vec, f32, 8]]],
                            [c0, [vec, f32, 8], [vzero, [vec, f32, 8]]],
                            [c1, [vec, f32, 8], [vzero, [vec, f32, 8]]],
                            [d0, [vec, f32, 8], [vzero, [vec, f32, 8]]],
                            [d1, [vec, f32, 8], [vzero, [vec, f32, 8]]],
                            [k, i64, 0],
                            [da, f64, [f, 0.0]],
                            [db, f64, [f, 0.0]],
                            [dc, f64, [f, 0.0]],
                            [dd, f64, [f, 0.0]]
                        ],
                        [
                            while,
                            ['<', k, lim16],
                            [
                                'let',
                                [
                                    [q0, [vec, f32, 8], [vload, [vec, f32, 8], pq, 0]],
                                    [q1, [vec, f32, 8], [vload, [vec, f32, 8], pq, 32]]
                                ],
                                [-53, a0, a1, pa, b0, b1, pb, c0, c1, pc, d0, d1, pd]
                            ],
                            [
                                '$x10',
                                pq,
                                ['ptr+', pq, 64],
                                pa,
                                ['ptr+', pa, 64],
                                pb,
                                ['ptr+', pb, 64],
                                pc,
                                ['ptr+', pc, 64],
                                pd,
                                ['ptr+', pd, 64]
                            ],
                            ['set!', k, ['+', k, 16]]
                        ],
                        [
                            'if',
                            ['<=', ['+', k, 8], dim],
                            [
                                'let',
                                [[q0, [vec, f32, 8], [vload, [vec, f32, 8], pq, 0]]],
                                [-76, a0, pa, b0, pb, c0, pc, d0, pd],
                                [
                                    '$x10',
                                    pq,
                                    ['ptr+', pq, 32],
                                    pa,
                                    ['ptr+', pa, 32],
                                    pb,
                                    ['ptr+', pb, 32],
                                    pc,
                                    ['ptr+', pc, 32],
                                    pd,
                                    ['ptr+', pd, 32]
                                ],
                                ['set!', k, ['+', k, 8]]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [
                                    -52,
                                    sa,
                                    a0,
                                    a1,
                                    wa,
                                    la,
                                    ha,
                                    sb,
                                    b0,
                                    b1,
                                    wb,
                                    lb,
                                    hb,
                                    sc,
                                    c0,
                                    c1,
                                    wc,
                                    lc,
                                    hc,
                                    sd,
                                    d0,
                                    d1,
                                    wd,
                                    ld,
                                    hd
                                ]
                            ],
                            [vzeroupper],
                            [
                                'let',
                                [
                                    [hva, [vec, f64, 2], [vadd, la, ha]],
                                    [hvb, [vec, f64, 2], [vadd, lb, hb]],
                                    [hvc, [vec, f64, 2], [vadd, lc, hc]],
                                    [hvd, [vec, f64, 2], [vadd, ld, hd]]
                                ],
                                [-74, da, hva, db, hvb, dc, hvc, dd, hvd]
                            ]
                        ],
                        [
                            while,
                            ['<', k, dim],
                            ['let', [[qv, f64, ['f32->f64', [load, f32, pq, 0]]]], [-67, da, pa, db, pb, dc, pc, dd, pd]],
                            [
                                '$x10',
                                pq,
                                ['ptr+', pq, 4],
                                pa,
                                ['ptr+', pa, 4],
                                pb,
                                ['ptr+', pb, 4],
                                pc,
                                ['ptr+', pc, 4],
                                pd,
                                ['ptr+', pd, 4]
                            ],
                            ['set!', k, ['+', k, 1]]
                        ],
                        [storex, f64, ['i64->ptr', op], i3, 8, 0, dd],
                        [storex, f64, ['i64->ptr', op], i2, 8, 0, dc],
                        [storex, f64, ['i64->ptr', op], i1, 8, 0, db],
                        [storex, f64, ['i64->ptr', op], i, 8, 0, da],
                        ['set!', i, ['+', i, 4]]
                    ]
                ],
                [ret]
            ]
        ],
        [104],
        [
            aarch64,
            [
                '$x9',
                [rb4, [shl, rs, 2], lim16, ['and', dim, -16], i, 0],
                [
                    while,
                    ['<', i, cnt],
                    [
                        'let*',
                        [
                            [
                                r,
                                i64,
                                ['if', ['==', idp, 0], ['+', start, i], [sext, i64, [loadx, i32, ['i64->ptr', idp], i, 4, 0]]]
                            ],
                            [pa, ptr, ['i64->ptr', ['+', fp, ['*', r, rb4]]]],
                            [pq, ptr, ['i64->ptr', qp]],
                            [n0, [vec, f32, 4], [vzero, [vec, f32, 4]]],
                            [n1, [vec, f32, 4], [vzero, [vec, f32, 4]]],
                            [n2, [vec, f32, 4], [vzero, [vec, f32, 4]]],
                            [n3, [vec, f32, 4], [vzero, [vec, f32, 4]]],
                            [k, i64, 0],
                            [d, f64, [f, 0.0]]
                        ],
                        [
                            while,
                            ['<', k, lim16],
                            [-62, n0, 0, n1, 16, n2, 32, n3, 48],
                            ['$x10', pq, ['ptr+', pq, 64], pa, ['ptr+', pa, 64]],
                            ['set!', k, ['+', k, 16]]
                        ],
                        [
                            'if',
                            ['<=', ['+', k, 8], dim],
                            [
                                progn,
                                [-62, n0, 0, n1, 16],
                                ['$x10', pq, ['ptr+', pq, 32], pa, ['ptr+', pa, 32]],
                                ['set!', k, ['+', k, 8]]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [lo, [vec, f32, 4], [vadd, n0, n2]],
                                [hi, [vec, f32, 4], [vadd, n1, n3]],
                                [
                                    w01,
                                    [vec, f64, 2],
                                    [
                                        vadd,
                                        [vwiden, [vec, f64, 2], [vget, [vec, f32, 2], lo, 0]],
                                        [vwiden, [vec, f64, 2], [vget, [vec, f32, 2], hi, 0]]
                                    ]
                                ],
                                [
                                    w23,
                                    [vec, f64, 2],
                                    [
                                        vadd,
                                        [vwiden, [vec, f64, 2], [vget, [vec, f32, 2], lo, 1]],
                                        [vwiden, [vec, f64, 2], [vget, [vec, f32, 2], hi, 1]]
                                    ]
                                ],
                                [h, [vec, f64, 2], [vadd, w01, w23]]
                            ],
                            [-74, d, h]
                        ],
                        [
                            while,
                            ['<', k, dim],
                            [
                                '$x10',
                                d,
                                [fadd, d, [fmul, ['f32->f64', [load, f32, pq, 0]], ['f32->f64', [load, f32, pa, 0]]]],
                                pq,
                                ['ptr+', pq, 4],
                                pa,
                                ['ptr+', pa, 4]
                            ],
                            ['set!', k, ['+', k, 1]]
                        ],
                        [storex, f64, ['i64->ptr', op], i, 8, 0, d],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret]
            ]
        ],
        [
            portable,
            [
                '$x9',
                [rb4, [shl, rs, 2], i, 0],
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
        ]
    ]]].

%% Compact Group E bytes, vector, and SIMD routines (part 22).
% local
xa_air_rt_w1d_bgrp_22() ->
    [
        [
            routine,
            "rt_w1d_f32_dots_chk",
            [[q, val], [fl, val], [dim_v, val], [rs_v, val], [cnt_v, val], [out, val]],
            '->',
            [i64],
            [
                '$x9',
                [
                    wq,
                    ['val->i64', q],
                    wf,
                    ['val->i64', fl],
                    wd,
                    ['val->i64', dim_v],
                    wr,
                    ['val->i64', rs_v],
                    wc,
                    ['val->i64', cnt_v],
                    wo,
                    ['val->i64', out]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wq, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wq], -5], 248], 88]],
                    [progn, ['call-void', "rt_err_not_f32v", wq], [ret, 0]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wf, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wf], -5], 248], 88]],
                    [progn, ['call-void', "rt_err_not_f32v", wf], [ret, 0]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wo, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wo], -5], 248], 56]],
                    [progn, ['call-void', "rt_err_not_f64v", wo], [ret, 0]]
                ],
                ['$x12', ['and', ['or', wd, ['or', wr, wc]], 7], [progn, ['call-void', "rt_err_not_num"], [ret, 0]]],
                [
                    '$x9',
                    [dim, [sar, wd, 3], rs, [sar, wr, 3], cnt, [sar, wc, 3]],
                    [
                        'if',
                        [
                            'or',
                            ['<', dim, 0],
                            ['>', dim, [load, i64, ['i64->ptr', wq], 3]],
                            ['<', rs, 0],
                            ['>', rs, [load, i64, ['i64->ptr', wf], 3]],
                            ['<', cnt, 0],
                            ['>', cnt, [load, i64, ['i64->ptr', wo], 3]]
                        ],
                        [progn, ['call-void', "rt_prim_oob"], [ret, 0]]
                    ],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        ['call-void', "rt_w1d_sb_charge", ['+', 1, ['*', cnt, ['+', dim, 1]]]]
                    ],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_f32_dot_ids_chk",
            [[fl, val], [dim_v, val], [rs_v, val], [ids, val], [off_v, val], [cnt_v, val]],
            '->',
            [i64],
            [
                '$x9',
                [wi, ['val->i64', ids], wo, ['val->i64', off_v]],
                [
                    'if',
                    ['or', ['!=', ['and', wi, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wi], -5], 248], 184]],
                    [progn, ['call-void', "rt_err_not_i32v", wi], [ret, 0]]
                ],
                ['if', ['!=', ['and', wo, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, 0]]],
                [
                    'let*',
                    [
                        [
                            '$x2',
                            dim,
                            [sar, ['val->i64', dim_v], 3],
                            rs,
                            [sar, ['val->i64', rs_v], 3],
                            cnt,
                            [sar, ['val->i64', cnt_v], 3],
                            off,
                            [sar, wo, 3],
                            flen,
                            ['$x6', ['val->i64', fl], 3]
                        ],
                        [ip, ptr, ['i64->ptr', ['+', wi, 11]]],
                        [i, i64, 0]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['<', off, 0],
                            ['>', off, [load, i64, ['i64->ptr', wi], 3]],
                            ['>', ['+', off, cnt], [load, i64, ['i64->ptr', wi], 3]]
                        ],
                        [progn, ['call-void', "rt_prim_oob"], [ret, 0]]
                    ],
                    [
                        while,
                        ['<', i, cnt],
                        [
                            'let',
                            [[id, i64, [sext, i64, [loadx, i32, ip, ['+', off, i], 4, 0]]]],
                            [
                                '$x11',
                                ['or', ['<', id, 0], ['>', ['$x22', id, rs, dim], flen]],
                                ['call-void', "rt_prim_oob"],
                                [ret, 0]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_f32_dot_rows_chk",
            [[fl, val], [dim_v, val], [rs_v, val], [start_v, val], [cnt_v, val]],
            '->',
            [i64],
            [
                '$x9',
                [ws, ['val->i64', start_v]],
                ['if', ['!=', ['and', ws, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, 0]]],
                [
                    '$x9',
                    [
                        dim,
                        [sar, ['val->i64', dim_v], 3],
                        rs,
                        [sar, ['val->i64', rs_v], 3],
                        cnt,
                        [sar, ['val->i64', cnt_v], 3],
                        start,
                        [sar, ws, 3],
                        flen,
                        ['$x6', ['val->i64', fl], 3]
                    ],
                    [
                        '$x11',
                        [
                            'or',
                            ['<', start, 0],
                            ['>', start, flen],
                            ['and', ['>', cnt, 0], ['>', ['$x22', ['-', ['+', start, cnt], 1], rs, dim], flen]]
                        ],
                        ['call-void', "rt_prim_oob"],
                        [ret, 0]
                    ],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_b_f32_vec_dot_batch",
            12,
            [[q, val], [fl, val], [dim_v, val], [rs_v, val], [ids, val], [off_v, val], [cnt_v, val], [out, val]],
            [call, "rt_w1d_f32_dot_ids_chk", fl, dim_v, rs_v, ids, off_v, cnt_v],
            ['+', ['+', ['val->i64', ids], 11], [shl, [sar, ['val->i64', off_v], 3], 2]],
            0
        ],
        [
            routine,
            "rt_fbip_f32_vec_dot_batch",
            13,
            [[q, val], [fl, val], [dim_v, val], [rs_v, val], [ids, val], [off_v, val], [cnt_v, val], [out, val]],
            [call, "rt_w1d_f32_dot_ids_chk", fl, dim_v, rs_v, ids, off_v, cnt_v],
            ['+', ['+', ['val->i64', ids], 11], [shl, [sar, ['val->i64', off_v], 3], 2]],
            0,
            [tailcall, "rt_b_f32_vec_dot_batch", q, fl, dim_v, rs_v, ids, off_v, cnt_v, out]
        ],
        [
            routine,
            "rt_b_f32_vec_dot_rows",
            12,
            [[q, val], [fl, val], [dim_v, val], [rs_v, val], [start_v, val], [cnt_v, val], [out, val]],
            [call, "rt_w1d_f32_dot_rows_chk", fl, dim_v, rs_v, start_v, cnt_v],
            0,
            [sar, ['val->i64', start_v], 3]
        ],
        [
            routine,
            "rt_fbip_f32_vec_dot_rows",
            13,
            [[q, val], [fl, val], [dim_v, val], [rs_v, val], [start_v, val], [cnt_v, val], [out, val]],
            [call, "rt_w1d_f32_dot_rows_chk", fl, dim_v, rs_v, start_v, cnt_v],
            0,
            [sar, ['val->i64', start_v], 3],
            [tailcall, "rt_b_f32_vec_dot_rows", q, fl, dim_v, rs_v, start_v, cnt_v, out]
        ]
    ].

%% Compact Group E bytes, vector, and SIMD routines (part 23).
% local
xa_air_rt_w1d_bgrp_23() ->
    [
        [
            routine,
            "rt_b_f32_vec_dot_at",
            [[a, val], [ao_v, val], [b, val], [bo_v, val], [dim_v, val]],
            val,
            [
                '$x9',
                [
                    wa,
                    ['val->i64', a],
                    wb,
                    ['val->i64', b],
                    wao,
                    ['val->i64', ao_v],
                    wbo,
                    ['val->i64', bo_v],
                    wd,
                    ['val->i64', dim_v]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wa, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wa], -5], 248], 88]],
                    [tailcall, "rt_w1d_err_not_f32v_val", wa]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wb, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wb], -5], 248], 88]],
                    [tailcall, "rt_w1d_err_not_f32v_val", wb]
                ],
                ['$x12', ['and', ['or', wao, ['or', wbo, wd]], 7], [tailcall, "rt_w1d_err_not_num_val"]],
                [
                    '$x9',
                    [
                        ao,
                        [sar, wao, 3],
                        bo,
                        [sar, wbo, 3],
                        dim,
                        [sar, wd, 3],
                        na,
                        [load, i64, ['i64->ptr', wa], 3],
                        nb,
                        [load, i64, ['i64->ptr', wb], 3]
                    ],
                    [
                        'if',
                        ['or', ['u>', ao, na], ['u>', bo, nb], ['u>', dim, ['-', na, ao]], ['u>', dim, ['-', nb, bo]]],
                        [tailcall, "rt_prim_oob_val"]
                    ],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', dim, 1]]],
                    [
                        'let',
                        [[ys, ptr, [alloca, 8]]],
                        [
                            'call-void',
                            "rt_w1d_f32_dots",
                            ['+', ['+', wa, 11], [shl, ao, 2]],
                            ['+', ['+', wb, 11], [shl, bo, 2]],
                            dim,
                            dim,
                            0,
                            0,
                            1,
                            ['ptr->i64', ys]
                        ],
                        ['$x27', [load, f64, ys, 0]]
                    ]
                ]
            ]
        ]
    ].

%% Compact SIMD mask-f64 routines (part 1).
% local
xa_air_rt_w1d_mgrp_1() ->
    [
        [
            routine,
            "rt_w1x_f64_mask_range_avx",
            [[vp, ptr], [mp, ptr], [dp, ptr], [lo, i64], [vn, i64], [nb, i64], [mn, f64], [mx, f64]],
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [
                    'x86-64',
                    [
                        37,
                        [
                            [vmn, [vec, f64, 4], [vbcast, [vec, f64, 4], mn]],
                            [vmx, [vec, f64, 4], [vbcast, [vec, f64, 4], mx]]
                        ],
                        [[m0, i64, [39, x0]], [m1, i64, [39, x1]]],
                        [
                            'let',
                            [[x, f64, [loadx, f64, vp, idx, 8, 0]]],
                            [
                                'set!',
                                ob,
                                ['$x20', ob, ['and', [select, ['f>=', x, mn], 1, 0], [select, ['f<=', x, mx], 1, 0]], tz]
                            ]
                        ]
                    ]
                ],
                [
                    aarch64,
                    [
                        36,
                        [
                            [vmn, [vec, f64, 2], [vbcast, [vec, f64, 2], mn]],
                            [vmx, [vec, f64, 2], [vbcast, [vec, f64, 2], mx]]
                        ],
                        [[m0, i64, [39, x0]], [m1, i64, [39, x1]], [m2, i64, [39, x2]], [m3, i64, [39, x3]]],
                        [
                            'let',
                            [[x, f64, [loadx, f64, vp, idx, 8, 0]]],
                            [
                                'set!',
                                ob,
                                ['$x20', ob, ['and', [select, ['f>=', x, mn], 1, 0], [select, ['f<=', x, mx], 1, 0]], tz]
                            ]
                        ]
                    ]
                ],
                [
                    windows,
                    [
                        'let',
                        [[bi, i64, 0]],
                        [
                            38,
                            [
                                'let',
                                [[x, f64, [loadx, f64, vp, idx, 8, 0]]],
                                [
                                    'set!',
                                    ob,
                                    ['$x20', ob, ['and', [select, ['f>=', x, mn], 1, 0], [select, ['f<=', x, mx], 1, 0]], tz]
                                ]
                            ]
                        ]
                    ]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_w1x_f64_mask_lt_avx",
            11,
            [vgt, vth, x0],
            [vgt, vth, x1],
            [vgt, vth, x2],
            [vgt, vth, x3],
            'f<'
        ],
        [
            routine,
            "rt_w1x_f64_mask_gt_avx",
            11,
            [vgt, x0, vth],
            [vgt, x1, vth],
            [vgt, x2, vth],
            [vgt, x3, vth],
            'f>'
        ]
    ].

%% Combined numeric template table for w1_data_bytes routines (exported for lazy on-demand expansion).
xa_air_rt_w1d_bytes_ntbl() ->
    (xa_air_rt_w1d_bntmpl_1() ++ (xa_air_rt_w1d_bntmpl_2() ++ (xa_air_rt_w1d_bntmpl_3() ++ (xa_air_rt_w1d_bntmpl_4() ++ xa_air_rt_w1d_bntmpl_5())))).

%% Raw compact Group E bytes, typed-vector, and SIMD routine list.
% local
xa_air_rt_w1d_bgrp_all() ->
    (xa_air_rt_w1d_bgrp_1() ++ (xa_air_rt_w1d_bgrp_2() ++ (xa_air_rt_w1d_bgrp_3() ++ (xa_air_rt_w1d_bgrp_4() ++ (xa_air_rt_w1d_bgrp_5() ++ (xa_air_rt_w1d_bgrp_6() ++ (xa_air_rt_w1d_bgrp_7() ++ (xa_air_rt_w1d_bgrp_8() ++ (xa_air_rt_w1d_bgrp_9() ++ (xa_air_rt_w1d_bgrp_10() ++ (xa_air_rt_w1d_bgrp_11() ++ (xa_air_rt_w1d_bgrp_12() ++ (xa_air_rt_w1d_bgrp_13() ++ (xa_air_rt_w1d_bgrp_14() ++ (xa_air_rt_w1d_bgrp_15() ++ (xa_air_rt_w1d_bgrp_16() ++ (xa_air_rt_w1d_bgrp_17() ++ (xa_air_rt_w1d_bgrp_18() ++ (xa_air_rt_w1d_bgrp_19() ++ (xa_air_rt_w1d_bgrp_20() ++ (xa_air_rt_w1d_bgrp_21() ++ (xa_air_rt_w1d_bgrp_22() ++ xa_air_rt_w1d_bgrp_23())))))))))))))))))))))).

%% Raw compacted SIMD f64 mask routines exported to xa-air-rt-w1d-x64-simd-routines-lazy.
xa_air_rt_w1d_simd_mask_f64_raw() ->
    xa_air_rt_w1d_mgrp_1().

%% SIMD f64 mask routines exported to xa-air-rt-w1d-routines.
xa_air_rt_w1d_simd_mask_f64() ->
    xa_air_rt_w1n_expand_list(
        xa_air_rt_w1d_mgrp_1(),
        xa_air_rt_w1d_bytes_ntbl(),
        xa_air_rt_w1n_stmpl(),
        nil
    ).

%% Public export returning the Group E bytes, typed-vector, and SIMD routine bundle (eagerly expanded).
xa_air_rt_w1d_bytes_routines() ->
    xa_air_rt_w1n_expand_list(
        xa_air_rt_w1d_bgrp_all(),
        xa_air_rt_w1d_bytes_ntbl(),
        xa_air_rt_w1n_stmpl(),
        nil
    ).

%% Lazy Group E bytes, typed-vector, and SIMD routines expanded on demand only when reachable.
xa_air_rt_w1d_bytes_routines_lazy() ->
    xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_bgrp_all(), w1d, xa_air_rt_w1d_bytes_ntbl(), nil).


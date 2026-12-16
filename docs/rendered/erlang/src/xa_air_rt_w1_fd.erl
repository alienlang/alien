% [Alien pure view (erlang) | 38 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1f_data/0, xa_air_rt_w1f_crc_steps/2, xa_air_rt_w1f_crc_t0/2, xa_air_rt_w1f_crc_next/3, xa_air_rt_w1f_crc_le_bytes/2, xa_air_rt_w1f_crc_table_bytes/0, xa_air_rt_w1f_crc_ieee_steps/2, xa_air_rt_w1f_crc_ieee_t0/2, xa_air_rt_w1f_crc_ieee_t0_bytes/0, xa_air_rt_w1f_crc_ieee_s8_bytes/0, xa_air_rt_w1f_expand_one/2, xa_air_rt_w1f_tmpls/0, xa_air_rt_w1f_routines/0, xa_air_rt_w1f_routines_lazy/0]).

%% Returns static data forms: fd/adler error messages, 4 KiB CRC32C table, 1 KiB wasm32 IEEE CRC-32 table,
%% and 8 KiB native slicing-by-8 IEEE CRC-32 table.
xa_air_rt_w1f_data() ->
    [
        [data, "rt_d_w1f_bad_u8v", "string", "fd-*: expected u8-vec"],
        [
            data,
            "rt_d_w1f_bad_adler_state",
            "string",
            "adler32-*: non-canonical state (expected a, b in 0..65520)"
        ],
        [data, "rt_d_w1f_bad_adler_len", "string", "adler32-combine: len2 must be non-negative"],
        [data, "rt_d_w1f_no_hw_media", "string", "ALIEN_NO_HW_MEDIA"],
        [data, "rt_d_w1f_a64_crc32", "string", "ALIEN_A64_CRC32"],
        [data, "rt_d_w1f_crc32c_tab", "raw", xa_air_rt_w1f_crc_table_bytes()],
        [data, "rt_d_w1f_crc32_ieee_t0", "raw", xa_air_rt_w1f_crc_ieee_t0_bytes()],
        [data, "rt_d_w1f_crc32_ieee_s8", "raw", xa_air_rt_w1f_crc_ieee_s8_bytes()],
        [data, "rt_d_w1r5_qrecip", "raw", xa_air_rt_w1r5_qrecip_bytes()]
    ].

%% Fold 8 reflected CRC32C (polynomial 0x82F63B78) shift steps into c, for the build-time slicing table.
xa_air_rt_w1f_crc_steps(C, K) ->
    case (K >= 8) of
        true -> C;
        false ->
            xa_air_rt_w1f_crc_steps(
                case ((C band 1) =:= 1) of
                    true -> ((C bsr 1) bxor 2197175160);
                    false -> (C bsr 1)
                end,
                al_wrap((K + 1))
            )
    end.

%% Build the 256-entry base CRC32C table T0 (byte -> CRC) as a list, accumulating in reverse.
xa_air_rt_w1f_crc_t0(I, Acc) ->
    case (I >= 256) of
        true -> lists:reverse(Acc);
        false -> xa_air_rt_w1f_crc_t0(al_wrap((I + 1)), al_cons(xa_air_rt_w1f_crc_steps(I, 0), Acc))
    end.

%% Derive the next slicing table Tk[i] = (Tk-1[i] >> 8) ^ T0[Tk-1[i] & 255] from the previous table list.
xa_air_rt_w1f_crc_next(Prev, T0v, Acc) ->
    case (Prev =:= nil orelse Prev =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Prev),
            xa_air_rt_w1f_crc_next(al_cdr(Prev), T0v, al_cons(((X bsr 8) bxor al_at(T0v, (X band 255))), Acc))
    end.

%% Append the little-endian bytes of each u32 in ws onto acc (reversed), for the raw slicing-table data.
xa_air_rt_w1f_crc_le_bytes(Ws, Acc) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> Acc;
        false ->
            W = al_car(Ws),
            xa_air_rt_w1f_crc_le_bytes(
                al_cdr(Ws),
                [((W bsr 24) band 255) | [((W bsr 16) band 255) | [((W bsr 8) band 255) | al_cons((W band 255), Acc)]]]
            )
    end.

%% Return the 4 KiB slicing-by-4 CRC32C table (T0..T3, 256 LE u32 each) as a raw byte list for the portable loop.
xa_air_rt_w1f_crc_table_bytes() ->
    T0 = xa_air_rt_w1f_crc_t0(0, nil),
    T0v = al_apply(vec, T0),
    T1 = xa_air_rt_w1f_crc_next(T0, T0v, nil),
    T2 = xa_air_rt_w1f_crc_next(T1, T0v, nil),
    T3 = xa_air_rt_w1f_crc_next(T2, T0v, nil),
    lists:reverse(xa_air_rt_w1f_crc_le_bytes(
    T3,
    xa_air_rt_w1f_crc_le_bytes(T2, xa_air_rt_w1f_crc_le_bytes(T1, xa_air_rt_w1f_crc_le_bytes(T0, nil)))
)).

%% Fold 8 reflected IEEE 802.3 CRC-32 (polynomial 0xEDB88320) shift steps into c, for build-time tables.
xa_air_rt_w1f_crc_ieee_steps(C, K) ->
    case (K >= 8) of
        true -> C;
        false ->
            xa_air_rt_w1f_crc_ieee_steps(
                case ((C band 1) =:= 1) of
                    true -> ((C bsr 1) bxor 3988292384);
                    false -> (C bsr 1)
                end,
                al_wrap((K + 1))
            )
    end.

%% Build the 256-entry base IEEE CRC-32 table T0 (byte -> CRC) as a list, accumulating in reverse.
xa_air_rt_w1f_crc_ieee_t0(I, Acc) ->
    case (I >= 256) of
        true -> lists:reverse(Acc);
        false -> xa_air_rt_w1f_crc_ieee_t0(al_wrap((I + 1)), al_cons(xa_air_rt_w1f_crc_ieee_steps(I, 0), Acc))
    end.

%% Return the compact 1 KiB IEEE CRC-32 table T0 (256 LE u32s) for wasm32 so web/WASI bundles stay lean.
xa_air_rt_w1f_crc_ieee_t0_bytes() ->
    lists:reverse(xa_air_rt_w1f_crc_le_bytes(xa_air_rt_w1f_crc_ieee_t0(0, nil), nil)).

%% Return the 8 KiB slicing-by-8 IEEE CRC-32 table (T0..T7, 256 LE u32 each) for the native portable fallback.
xa_air_rt_w1f_crc_ieee_s8_bytes() ->
    T0 = xa_air_rt_w1f_crc_ieee_t0(0, nil),
    T0v = al_apply(vec, T0),
    T1 = xa_air_rt_w1f_crc_next(T0, T0v, nil),
    T2 = xa_air_rt_w1f_crc_next(T1, T0v, nil),
    T3 = xa_air_rt_w1f_crc_next(T2, T0v, nil),
    T4 = xa_air_rt_w1f_crc_next(T3, T0v, nil),
    T5 = xa_air_rt_w1f_crc_next(T4, T0v, nil),
    T6 = xa_air_rt_w1f_crc_next(T5, T0v, nil),
    T7 = xa_air_rt_w1f_crc_next(T6, T0v, nil),
    _Th1 = nil,
    _Th2 = xa_air_rt_w1f_crc_le_bytes(T0, _Th1),
    _Th3 = xa_air_rt_w1f_crc_le_bytes(T1, _Th2),
    _Th4 = xa_air_rt_w1f_crc_le_bytes(T2, _Th3),
    _Th5 = xa_air_rt_w1f_crc_le_bytes(T3, _Th4),
    _Th6 = xa_air_rt_w1f_crc_le_bytes(T4, _Th5),
    _Th7 = xa_air_rt_w1f_crc_le_bytes(T5, _Th6),
    _Th8 = xa_air_rt_w1f_crc_le_bytes(T6, _Th7),
    _Th9 = xa_air_rt_w1f_crc_le_bytes(T7, _Th8),
    lists:reverse(_Th9).

%% Static quoted AIR routine/sub-form template table part 1.
% local
xa_air_rt_w1f_tmpls_1() ->
    [
        [
            0,
            ['__name__', '__w__', '__body__'],
            [
                routine,
                '__name__',
                [[v, val], [off, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let',
                    [[w, i64, ['val->i64', v]]],
                    ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", w]],
                    [
                        'if',
                        ['!=', ['and', [load, i64, ['i64->ptr', w], -5], 248], 248],
                        [tailcall, "rt_w1d_err_not_u8v_val", w]
                    ],
                    [
                        'let',
                        [[wo, i64, ['val->i64', off]]],
                        ['if', ['!=', ['and', wo, 7], 0], [tailcall, "rt_prim_oob_val"]],
                        [
                            'let',
                            [[o, i64, [sar, wo, 3]], [n, i64, [load, i64, ['i64->ptr', w], 3]]],
                            ['if', ['or', ['u>', o, n], ['u>', '__w__', ['-', n, o]]], [tailcall, "rt_prim_oob_val"]],
                            '__body__'
                        ]
                    ]
                ]
            ]
        ],
        [
            1,
            ['__name__', '__w__', '__aff__'],
            [
                routine,
                '__name__',
                [[v, val], [off, val], [x, val]],
                '->',
                [val],
                [attrs, noguard],
                [tailcall, "rt_w1f_u8_set_word", v, off, x, '__w__', '__aff__']
            ]
        ],
        [
            2,
            [
                '__name__',
                '__params__',
                '__p1__',
                '__p2__',
                '__b1__',
                '__b2__',
                '__str__',
                '__pack_rem__',
                '__planar_rem__',
                '__dspan__',
                '__sspan__',
                '__hw__',
                '__sw__'
            ],
            [
                routine,
                '__name__',
                '__params__',
                '->',
                [val],
                [
                    'let',
                    [[dw, i64, ['val->i64', dst]], [sw, i64, ['val->i64', src]]],
                    ['$x1', 22, [[dw], [sw]]],
                    ['if', ['!=', ['and', ['val->i64', ch_v], 7], 0], [tailcall, "rt_w1d_err_not_num_val"]],
                    [
                        'if',
                        [
                            '!=',
                            [
                                'and',
                                [
                                    'or',
                                    ['val->i64', doff_v],
                                    ['or', ['val->i64', '__p1__'], ['or', ['val->i64', '__p2__'], ['val->i64', cnt_v]]]
                                ],
                                7
                            ],
                            0
                        ],
                        [tailcall, "rt_prim_oob_val"]
                    ],
                    [
                        'let*',
                        [
                            [doff, i64, [sar, ['val->i64', doff_v], 3]],
                            '__b1__',
                            '__b2__',
                            [ch, i64, [sar, ['val->i64', ch_v], 3]],
                            [cnt, i64, [sar, ['val->i64', cnt_v], 3]],
                            [dlen, i64, [load, i64, ['i64->ptr', dw], 3]],
                            [slen, i64, [load, i64, ['i64->ptr', sw], 3]],
                            [sb, i64, ['tc-load', sandbox]]
                        ],
                        [
                            'if',
                            [
                                'or',
                                ['<', ch, 2],
                                ['>', ch, 4],
                                ['<', cnt, 0],
                                ['<', '__str__', cnt],
                                ['u>', doff, dlen],
                                ['u>', soff, slen],
                                ['u>', cnt, [udiv, '__pack_rem__', ch]]
                            ],
                            [tailcall, "rt_prim_oob_val"]
                        ],
                        [
                            'if',
                            ['>', cnt, 0],
                            [
                                'if',
                                [
                                    'or',
                                    ['u>', cnt, '__planar_rem__'],
                                    ['u>', ['-', ch, 1], [udiv, ['-', '__planar_rem__', cnt], '__str__']]
                                ],
                                [tailcall, "rt_prim_oob_val"]
                            ]
                        ],
                        ['if', ['==', cnt, 0], [ret, dst]],
                        ['if', ['==', sb, 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['*', ch, cnt], 6]]]],
                        [
                            'let*',
                            [
                                [dspan, i64, '__dspan__'],
                                [sspan, i64, '__sspan__'],
                                [
                                    ov,
                                    i64,
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['==', dw, sw],
                                            ['if', ['u<', doff, soff], ['u<', ['-', soff, doff], dspan], ['u<', ['-', doff, soff], sspan]]
                                        ],
                                        1,
                                        0
                                    ]
                                ],
                                [
                                    in_p,
                                    i64,
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['!=', affine, 0],
                                            ['!=', sb, 2],
                                            ['==', ov, 0],
                                            ['==', [call, "rt_w1d_vec_writable", ['-', dw, 5]], 1]
                                        ],
                                        1,
                                        0
                                    ]
                                ],
                                [out, val, ['if', ['!=', in_p, 0], dst, [call, "rt_w1f_clone_u8v", dst, dlen, sb]]],
                                [dp, i64, ['+', ['+', ['val->i64', out], 11], doff]],
                                [sp, i64, ['+', ['+', ['val->i64', src], 11], soff]],
                                [done, i64, 0]
                            ],
                            [
                                impl,
                                [
                                    wasm32,
                                    [
                                        'if',
                                        ['and', ['>=', cnt, 16], ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 1], 0]],
                                        [progn, ['set!', done, ['and', cnt, -16]], '__hw__']
                                    ]
                                ],
                                [windows, [progn]],
                                [
                                    aarch64,
                                    [
                                        'if',
                                        ['and', ['>=', cnt, 16], ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 4], 0]],
                                        [progn, ['set!', done, ['and', cnt, -16]], '__hw__']
                                    ]
                                ],
                                [
                                    portable,
                                    [
                                        'if',
                                        ['and', ['>=', cnt, 16], ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 12], 0]],
                                        [progn, ['set!', done, ['and', cnt, -16]], '__hw__']
                                    ]
                                ]
                            ],
                            ['if', ['<', done, cnt], '__sw__'],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ],
        [
            3,
            ['__name__', '__params__', '__n__', '__v__', '__c0__', '__c1__', '__c2__', '__body__'],
            [
                routine,
                '__name__',
                '__params__',
                '->',
                [i64],
                ['if', ['==', sb, 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['+', '__n__', 1], 6]]]],
                [
                    'let',
                    [[prev, i64, [load, i64, ['i64->ptr', toff], '__c0__']], [tot, i64, 0], ['__v__', i64, 0]],
                    ['if', ['or', ['<', prev, 0], ['u>', prev, min_t]], [ret, -1]],
                    [
                        while,
                        ['<', '__v__', '__n__'],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', toff], '__c1__']]],
                            ['if', ['or', ['<', nxt, prev], ['u>', nxt, min_t], ['u>', ['-', nxt, prev], 65536]], [ret, -1]],
                            [
                                'let',
                                [[nt, i64, ['-', nxt, prev]]],
                                [
                                    'if',
                                    ['u>', ['-', 4611686018427387903, tot], nt],
                                    ['set!', tot, ['+', tot, nt]],
                                    ['set!', tot, 4611686018427387903]
                                ]
                            ],
                            ['set!', prev, nxt]
                        ],
                        ['set!', '__v__', ['+', '__v__', 1]]
                    ],
                    ['if', ['==', sb, 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, tot, 6]]]],
                    ['set!', '__v__', 0],
                    [
                        while,
                        ['<', '__v__', '__n__'],
                        [
                            'let',
                            [
                                [true, i64, [load, i64, ['i64->ptr', toff], '__c2__']],
                                [t1, i64, [load, i64, ['i64->ptr', toff], '__c1__']],
                                [saw, i64, 0]
                            ],
                            [while, ['<', true, t1], '__body__', ['set!', true, ['+', true, 1]]]
                        ],
                        ['set!', '__v__', ['+', '__v__', 1]]
                    ],
                    [ret, tot]
                ]
            ]
        ],
        [
            4,
            ['__name__', '__aff__'],
            [
                routine,
                '__name__',
                [[op, val], [dst, val], [doff, val], [a, val], [aoff, val], [b, val], [boff, val], [cnt, val]],
                '->',
                [val],
                [attrs, noguard],
                [tailcall, "rt_w1f_u8_byte_op", op, dst, doff, a, aoff, b, boff, cnt, '__aff__']
            ]
        ],
        [
            5,
            ['__name__', '__p1__', '__fn__', '__aff__'],
            [
                routine,
                '__name__',
                [[dst, val], [doff, val], [src, val], [soff, val], ['__p1__', val], [cnt, val]],
                '->',
                [val],
                [attrs, noguard],
                [tailcall, '__fn__', dst, doff, src, soff, '__p1__', cnt, '__aff__']
            ]
        ],
        [
            6,
            ['__name__', '__p1__', '__p2__', '__p3__', '__fn__', '__aff__'],
            [
                routine,
                '__name__',
                [[dst, val], [doff, val], ['__p1__', val], ['__p2__', val], ['__p3__', val], [ch, val], [cnt, val]],
                '->',
                [val],
                [attrs, noguard],
                [tailcall, '__fn__', dst, doff, '__p1__', '__p2__', '__p3__', ch, cnt, '__aff__']
            ]
        ],
        [
            7,
            ['__name__', '__aff__'],
            [
                routine,
                '__name__',
                [[dst, val], [doff, val], [s0, val], [s1, val], [s2, val], [s3, val], [offs, val], [spec, val]],
                '->',
                [val],
                [attrs, noguard],
                [tailcall, "rt_w1f_u8_macc", dst, doff, s0, s1, s2, s3, offs, spec, '__aff__']
            ]
        ],
        [
            8,
            ['__name__', '__p1__', '__p2__', '__p3__', '__fn__', '__aff__'],
            [
                routine,
                '__name__',
                [
                    ['__p1__', val],
                    [doff, val],
                    ['__p2__', val],
                    ['__p3__', val],
                    [tidx, val],
                    [tw, val],
                    [toff, val],
                    [params, val]
                ],
                '->',
                [val],
                [attrs, noguard],
                [tailcall, '__fn__', '__p1__', doff, '__p2__', '__p3__', tidx, tw, toff, params, '__aff__']
            ]
        ],
        [
            9,
            ['__name__', '__body__'],
            [
                routine,
                '__name__',
                [[dst, val], [doff_v, val], [src, val], [soff_v, val], [cnt_v, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let',
                    [[dw, i64, ['val->i64', dst]], [sw, i64, ['val->i64', src]]],
                    ['if', ['!=', ['and', dw, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", dw]],
                    [
                        'if',
                        ['!=', ['and', [load, i64, ['i64->ptr', dw], -5], 248], 248],
                        [tailcall, "rt_w1d_err_not_u8v_val", dw]
                    ],
                    ['if', ['!=', ['and', sw, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", sw]],
                    [
                        'if',
                        ['!=', ['and', [load, i64, ['i64->ptr', sw], -5], 248], 248],
                        [tailcall, "rt_w1d_err_not_u8v_val", sw]
                    ],
                    [
                        'if',
                        [
                            '!=',
                            ['and', ['or', ['val->i64', doff_v], ['or', ['val->i64', soff_v], ['val->i64', cnt_v]]], 7],
                            0
                        ],
                        [tailcall, "rt_prim_oob_val"]
                    ],
                    '__body__'
                ]
            ]
        ],
        [
            10,
            ['__name__', '__body__'],
            [
                routine,
                '__name__',
                [
                    [flt_v, val],
                    [bpp_v, val],
                    [dst, val],
                    [doff_v, val],
                    [raw, val],
                    [roff_v, val],
                    [prev, val],
                    [poff_v, val],
                    [rb_v, val]
                ],
                '->',
                [val],
                [attrs, noguard],
                [
                    'if',
                    ['!=', ['and', ['or', ['val->i64', flt_v], ['val->i64', bpp_v]], 7], 0],
                    [tailcall, "rt_w1d_err_not_num_val"]
                ],
                [
                    'if',
                    [
                        '!=',
                        [
                            'and',
                            [
                                'or',
                                ['val->i64', doff_v],
                                ['or', ['val->i64', roff_v], ['or', ['val->i64', poff_v], ['val->i64', rb_v]]]
                            ],
                            7
                        ],
                        0
                    ],
                    [tailcall, "rt_prim_oob_val"]
                ],
                [
                    'let-mv',
                    [[dbase, i64], [dlen, i64]],
                    [call, "rt_mut_bytes_resolve", dst],
                    [
                        'let-mv',
                        [[rbase, i64], [rlen, i64]],
                        [call, "rt_mut_bytes_src_resolve", raw],
                        ['let-mv', [[pbase, i64], [plen, i64]], [call, "rt_mut_bytes_src_resolve", prev], '__body__']
                    ]
                ]
            ]
        ],
        [
            11,
            ['__name__', '__mode__'],
            [
                routine,
                '__name__',
                [[fd_v, val], [off_v, val], [len_v, val]],
                '->',
                [val],
                [tailcall, "rt_w1f_fallocate", fd_v, off_v, len_v, '__mode__']
            ]
        ],
        [
            12,
            ['__name__', '__len__', '__tg__'],
            [
                routine,
                '__name__',
                [[dst, val], [dlen, i64], [sb, i64]],
                '->',
                [val],
                [
                    'let',
                    [[total, i64, ['and', ['+', '__len__', 23], -8]]],
                    ['if', ['==', sb, 2], ['call-void', "rt_w1d_sb_charge", [shr, total, 6]]],
                    [
                        'let*',
                        [[obj, i64, [call, "rt_alloc", total]], [dsrc, i64, ['-', ['val->i64', dst], 5]]],
                        [memcpy, ['i64->ptr', ['+', obj, 8]], ['i64->ptr', ['+', dsrc, 8]], ['-', total, 8]],
                        [store, i64, ['i64->ptr', obj], 0, ['or', [shl, total, 8], '__tg__']],
                        [ret, ['i64->val', ['or', obj, 5]]]
                    ]
                ]
            ]
        ],
        [
            20,
            ['__n__'],
            [['set!', a, ['+', a, [zext, i64, [load, i8, q, '__n__']]]], ['set!', b, ['+', b, a]]]
        ],
        [
            21,
            ['__n__'],
            [[store, i8, dptr, '__n__', [load, i8, lptr, [zext, i64, [load, i8, sptr, '__n__']]]]]
        ],
        [
            22,
            ['__v__'],
            [
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', '__v__', 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', '__v__'], -5], 248], 248]
                    ],
                    [tailcall, "rt_w1d_err_not_u8v_val", '__v__']
                ]
            ]
        ],
        [
            23,
            ['__v__', '__tg__'],
            [
                ['!=', ['and', '__v__', 7], 5],
                ['!=', ['and', [load, i64, ['i64->ptr', '__v__'], -5], 248], '__tg__']
            ]
        ],
        [
            24,
            ['__v__', '__sp__', '__n__'],
            [['__v__', [vec, i32, 4], [vload, [vec, i32, 4], '__sp__', '__n__']]]
        ],
        [25, ['__dp__', '__n__', '__v__'], [[vstore, [vec, i32, 4], '__dp__', '__n__', '__v__']]]
    ].

%% Static quoted AIR routine/sub-form template table part 2.
% local
xa_air_rt_w1f_tmpls_2() ->
    [
        [
            26,
            ['__v__', '__sp__', '__n__'],
            [['__v__', [vec, i32, 8], [vload, [vec, i32, 8], '__sp__', '__n__']]]
        ],
        [27, ['__dp__', '__n__', '__v__'], [[vstore, [vec, i32, 8], '__dp__', '__n__', '__v__']]],
        [28, ['__w__', '__n__'], [[vstore, [vec, i64, '__w__'], dp, '__n__', v]]],
        [
            29,
            ['__dp__', '__sp__', '__n__', '__dend__', '__send__'],
            [
                'let*',
                [
                    [adv, i64, ['-', 32, ['and', d, 31]]],
                    ['__dp__', ptr, ['i64->ptr', ['+', d, adv]]],
                    ['__sp__', ptr, ['i64->ptr', ['+', s, adv]]],
                    ['rem', i64, ['-', '__n__', adv]]
                ],
                [vstore, [vec, i32, 8], ['i64->ptr', d], 0, [vload, [vec, i32, 8], ['i64->ptr', s], 0]],
                [
                    while,
                    ['u>=', 'rem', 256],
                    [
                        'let',
                        [['$x1', 26, [[v0, '__sp__', 0], [v1, '__sp__', 32], [v2, '__sp__', 64], [v3, '__sp__', 96]]]],
                        ['$x1', 27, [['__dp__', 0, v0], ['__dp__', 32, v1], ['__dp__', 64, v2], ['__dp__', 96, v3]]]
                    ],
                    [
                        'let',
                        [['$x1', 26, [[v4, '__sp__', 128], [v5, '__sp__', 160], [v6, '__sp__', 192], [v7, '__sp__', 224]]]],
                        ['$x1', 27, [['__dp__', 128, v4], ['__dp__', 160, v5], ['__dp__', 192, v6], ['__dp__', 224, v7]]]
                    ],
                    ['set!', '__dp__', ['ptr+', '__dp__', 256]],
                    ['set!', '__sp__', ['ptr+', '__sp__', 256]],
                    ['set!', 'rem', ['-', 'rem', 256]]
                ],
                [
                    while,
                    ['u>=', 'rem', 32],
                    [vstore, [vec, i32, 8], '__dp__', 0, [vload, [vec, i32, 8], '__sp__', 0]],
                    ['set!', '__dp__', ['ptr+', '__dp__', 32]],
                    ['set!', '__sp__', ['ptr+', '__sp__', 32]],
                    ['set!', 'rem', ['-', 'rem', 32]]
                ],
                [vstore, [vec, i32, 8], '__dend__', 0, [vload, [vec, i32, 8], '__send__', 0]]
            ]
        ],
        [
            30,
            ['__dp__', '__sp__', '__n__', '__dend__', '__send__'],
            [
                'let',
                [['__dp__', ptr, ['i64->ptr', d]], ['__sp__', ptr, ['i64->ptr', s]], ['rem', i64, '__n__']],
                [
                    'if',
                    ['u>=', 'rem', 64],
                    [
                        'let',
                        [
                            [v0, [vec, i32, 8], [vload, [vec, i32, 8], '__sp__', 0]],
                            [v1, [vec, i32, 8], [vload, [vec, i32, 8], '__sp__', 32]]
                        ],
                        [vstore, [vec, i32, 8], '__dp__', 0, v0],
                        [vstore, [vec, i32, 8], '__dp__', 32, v1],
                        ['set!', '__dp__', ['ptr+', '__dp__', 64]],
                        ['set!', '__sp__', ['ptr+', '__sp__', 64]],
                        ['set!', 'rem', ['-', 'rem', 64]]
                    ]
                ],
                [
                    'if',
                    ['u>=', 'rem', 32],
                    [
                        progn,
                        [vstore, [vec, i32, 8], '__dp__', 0, [vload, [vec, i32, 8], '__sp__', 0]],
                        ['set!', 'rem', ['-', 'rem', 32]]
                    ]
                ],
                [
                    'if',
                    ['>', 'rem', 0],
                    [vstore, [vec, i32, 8], '__dend__', 0, [vload, [vec, i32, 8], '__send__', 0]]
                ]
            ]
        ],
        [
            31,
            ['__v__', '__a__', '__n__'],
            [
                [
                    '__v__',
                    i64,
                    [zext, i64, [load, i32, ['i64->ptr', ['+', tbase, [shl, ['and', '__a__', 255], 2]]], '__n__']]
                ]
            ]
        ],
        [
            32,
            ['__v__', '__a__', '__b__', '__c0__'],
            [['if', ['!=', ['and', '__v__', '__a__'], 0], ['set!', '__b__', ['or', '__b__', '__c0__']]]]
        ],
        [
            33,
            ['__v__'],
            [
                impl,
                [wasm32, [progn]],
                [windows, [progn]],
                [aarch64, ['if', ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 4], 0], ['set!', '__v__', 1]]],
                [portable, ['if', ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 4], 0], ['set!', '__v__', 1]]]
            ]
        ],
        [
            34,
            ['__c0__', '__a__', '__b__'],
            [
                impl,
                [wasm32, [progn]],
                [windows, [progn]],
                [
                    aarch64,
                    [
                        'let*',
                        [[fbm, i64, '__c0__'], [hd, i64, [call, "rt_r5_color_hw", fbm, dp_r, yp_r, '__a__', '__b__']]],
                        ['if', ['>', hd, 0], ['set!', done, hd]]
                    ]
                ],
                [
                    portable,
                    [
                        'let*',
                        [
                            [fbm, i64, '__c0__'],
                            [hd, i64, [call, "rt_r5_png_unfilter_hw", fbm, dp_r, yp_r, '__a__', '__b__']]
                        ],
                        ['if', ['>', hd, 0], ['set!', done, hd]]
                    ]
                ]
            ]
        ],
        [
            35,
            ['__a__', '__b__', '__c0__'],
            [
                while,
                ['<', done, '__a__'],
                [
                    'let',
                    [[rc, i64, '__b__']],
                    ['if', ['==', rc, -4], [continue]],
                    ['if', ['<', rc, 0], '__c0__'],
                    ['if', ['==', rc, 0], [break]],
                    ['set!', done, ['+', done, rc]]
                ]
            ]
        ],
        [36, ['__v__', '__p1__', '__n__'], [['__v__', i64, [load, i64, ['i64->ptr', '__p1__'], '__n__']]]],
        [37, ['__v__', '__a__'], [['__v__', i64, [sar, ['val->i64', '__a__'], 3]]]],
        [38, ['__p1__', '__n__', '__v__'], [[store, i64, ['i64->ptr', '__p1__'], '__n__', '__v__']]],
        [
            39,
            ['__n__', '__s__'],
            [
                [
                    store,
                    i64,
                    ['i64->ptr', ptrs],
                    '__n__',
                    ['+', ['+', ['val->i64', '__s__'], 11], [load, i64, ['i64->ptr', o2], '__n__']]
                ]
            ]
        ],
        [
            40,
            ['__v__', '__s__'],
            [
                [
                    '__v__',
                    i8,
                    [
                        'if',
                        ['<', '__s__', 4],
                        [load, i8, sptr, '__s__'],
                        [trunc, i8, ['if', ['==', '__s__', 4], 0, 255]]
                    ]
                ]
            ]
        ],
        [
            41,
            ['__n__', '__ty__'],
            [
                [
                    'if',
                    ['u>=', n, '__n__'],
                    [
                        'let',
                        [[w0, '__ty__', [load, '__ty__', sp, 0]], [w1, '__ty__', [load, '__ty__', sp, ['-', n, '__n__']]]],
                        [store, '__ty__', dp, 0, w0],
                        [store, '__ty__', dp, ['-', n, '__n__'], w1],
                        [ret, dst]
                    ]
                ]
            ]
        ],
        [
            42,
            ['__a__', '__n__'],
            [
                [
                    store,
                    i16,
                    ['i64->ptr', dp],
                    '__a__',
                    [trunc, i16, ['if', ['!=', ['and', bits, '__n__'], 0], v, 0]]
                ]
            ]
        ],
        [44, ['__v__', '__a__'], [['__v__', i64, ['val->i64', '__a__']]]],
        [46, ['__v__', '__a__'], [['__v__', i64, ['+', ['val->i64', '__a__'], 11]]]],
        [
            47,
            ['__body__'],
            [
                'let*',
                [[p, ptr, ['i64->ptr', ['sym-addr', "rt_media_hw_flags"]]], [f, i64, ['load-acq', i64, p, 0]]],
                ['if', ['!=', f, 0], [ret, f]],
                '__body__'
            ]
        ]
    ].

%% Look up a numeric template id in the static template table.
% local
xa_air_rt_w1f_find(K, Ts) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> error("xa-air-rt-w1f-find: unknown template");
        false -> case (al_car(al_car(Ts)) =:= K) of
            true -> al_car(Ts);
            false -> xa_air_rt_w1f_find(K, al_cdr(Ts))
        end
    end.

%% Prepend reversed lists of spliced forms onto `acc` (tail-recursive).
% local
xa_air_rt_w1f_flat(Xss, Acc) ->
    case (Xss =:= nil orelse Xss =:= []) of
        true -> Acc;
        false -> xa_air_rt_w1f_flat(al_cdr(Xss), xa_append_fast(al_car(Xss), Acc))
    end.

%% Expand `$x0` (single-form template) and `$x1` (spliced multi-row template) forms in one tail-recursive pass.
% local
xa_air_rt_w1f_walk(Pending, Done, Stk, Tmpls) ->
    case (Pending =:= nil orelse Pending =:= []) of
        true -> Built = lists:reverse(Done),
        case (Stk =:= nil orelse Stk =:= []) of
            true -> Built;
            false ->
                Up = al_car(Stk),
                xa_air_rt_w1f_walk(al_car(Up), al_cons(Built, al_cdr(Up)), al_cdr(Stk), Tmpls)
        end;
        false -> case al_pairp(al_car(Pending)) of
            true -> El = al_car(Pending),
            case (al_car(El) =:= '$x0') of
                true -> E = xa_air_rt_w1f_find(al_nth(1, El), Tmpls),
                Sub = al_car(xa_air_rt_sub_rows(al_nth(2, E), al_nth(1, E), [al_cdr(al_cdr(El))], nil)),
                xa_air_rt_w1f_walk(al_cons(Sub, al_cdr(Pending)), Done, Stk, Tmpls);
                false -> case (al_car(El) =:= '$x1') of
                    true -> E_1 = xa_air_rt_w1f_find(al_nth(1, El), Tmpls),
                    Subs = xa_air_rt_sub_rows(al_nth(2, E_1), al_nth(1, E_1), al_nth(2, El), nil),
                    xa_air_rt_w1f_walk(xa_air_rt_w1f_flat(lists:reverse(Subs), al_cdr(Pending)), Done, Stk, Tmpls);
                    false -> xa_air_rt_w1f_walk(El, nil, al_cons(al_cons(al_cdr(Pending), Done), Stk), Tmpls)
                end
            end;
            false -> xa_air_rt_w1f_walk(al_cdr(Pending), al_cons(al_car(Pending), Done), Stk, Tmpls)
        end
    end.

%% Expand a list of static quoted part lists into verbatim AIR routines in a single pass.
%% Items with `->` at index 3 are verbatim `(routine ...)` forms; others are `(routine name tid args...)`.
% local
xa_air_rt_w1f_expand(Parts, Items, Tmpls, Acc) ->
    case (not (Items =:= nil orelse Items =:= [])) of
        true -> It = al_car(Items),
        R = case (al_nth(3, It) =:= '->') of
            true -> It;
            false ->
                E = xa_air_rt_w1f_find(al_nth(2, It), Tmpls),
                al_car(xa_air_rt_sub_rows(
    al_nth(2, E),
    al_nth(1, E),
    [al_cons(al_nth(1, It), al_cdr(al_cdr(al_cdr(It))))],
    nil
))
        end,
        xa_air_rt_w1f_expand(
            Parts,
            al_cdr(Items),
            Tmpls,
            al_cons(xa_air_rt_w1f_walk(R, nil, nil, Tmpls), Acc)
        );
        false -> case (Parts =:= nil orelse Parts =:= []) of
            true -> lists:reverse(Acc);
            false -> xa_air_rt_w1f_expand(al_cdr(Parts), al_car(Parts), Tmpls, Acc)
        end
    end.

%% Wave 1 fd/media/u8-vec AIR routine bundle part 1.
% local
xa_air_rt_w1f_part_01() ->
    [
        [
            routine,
            "rt_w1f_flags",
            [[af, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[mode, i64, ['and', af, 3]], [kf, i64, mode]],
                [
                    '$x1',
                    32,
                    [
                        [af, 4, kf, 64],
                        [af, 8, kf, 128],
                        [af, 16, kf, 512],
                        [af, 32, kf, 1024],
                        [af, 64, kf, ['if', ['==', ['arch-id'], 0], 131072, 32768]],
                        [af, 128, kf, 2048],
                        [af, 384, kf, 256]
                    ]
                ],
                [ret, ['or', kf, ['if', ['==', ['arch-id'], 0], 524288, 524288]]]
            ]
        ],
        [
            routine,
            "rt_b_fd_open",
            [[path, val], [flags, val], [mode, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            [
                'if',
                ['!=', ['and', ['val->i64', path], 7], 2],
                [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
            ],
            [
                'if',
                ['or', ['!=', ['and', ['val->i64', flags], 7], 0], ['!=', ['and', ['val->i64', mode], 7], 0]],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [
                'let*',
                [
                    ['$x1', 37, [[af, flags], [am, mode]]],
                    [kf, i64, [call, "rt_w1f_flags", af]],
                    [cpath, i64, ['+', ['-', ['val->i64', path], 2], 16]],
                    [rc, i64, -4]
                ],
                [while, ['==', rc, -4], ['set!', rc, [sys, openat, -100, cpath, kf, am]]],
                [
                    'if',
                    ['and', ['>=', rc, 0], ['!=', ['and', af, 256], 0]],
                    [
                        'let*',
                        [
                            [st, ptr, [alloca, 48]],
                            [src, i64, [call, "rt_w1s_stat_fd", rc, st]],
                            [fmode, i64, ['if', ['<', src, 0], 0, [load, i64, st, 0]]]
                        ],
                        [
                            'if',
                            ['or', ['<', src, 0], ['!=', ['and', fmode, 61440], 32768]],
                            [progn, ['sys-void', close, rc], ['set!', rc, -22]]
                        ]
                    ]
                ],
                [ret, ['fix-word', [shl, rc, 3]]]
            ]
        ],
        [
            routine,
            "rt_b_fd_close",
            [[fd_v, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            [
                'if',
                ['!=', ['and', ['val->i64', fd_v], 7], 0],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [
                'let',
                [[fd, i64, [sar, ['val->i64', fd_v], 3]]],
                ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
                ['let', [[rc, i64, [sys, close, fd]]], [ret, ['fix-word', [shl, rc, 3]]]]
            ]
        ],
        [
            routine,
            "rt_b_fd_size",
            [[fd_v, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 2],
            [
                'if',
                ['!=', ['and', ['val->i64', fd_v], 7], 0],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [
                'let',
                [[fd, i64, [sar, ['val->i64', fd_v], 3]]],
                ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
                [
                    'let*',
                    [[st, ptr, [alloca, 48]], [rc, i64, [call, "rt_w1s_stat_fd", fd, st]]],
                    ['if', ['<', rc, 0], [ret, ['fix-word', [shl, rc, 3]]]],
                    [
                        'let',
                        [[fsize, i64, [load, i64, st, 8]]],
                        [
                            'if',
                            ['and', ['>=', fsize, -1152921504606846976], ['<=', fsize, 1152921504606846975]],
                            [ret, ['fix-word', [shl, fsize, 3]]],
                            [tailcall, "rt_i64_to_val", fsize]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_fd_pread",
            [[fd_v, val], [len_v, val], [off_v, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 2],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', ['val->i64', fd_v], 7], 0],
                    ['!=', ['and', ['val->i64', len_v], 7], 0],
                    ['!=', ['and', ['val->i64', off_v], 7], 0]
                ],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [
                'let*',
                [['$x1', 37, [[fd, fd_v], [rlen, len_v], [off, off_v]]]],
                [
                    'if',
                    ['or', ['<', off, 0], ['u>', fd, 2147483647]],
                    [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                ],
                ['if', ['<', rlen, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                ['if', ['==', rlen, 0], [ret, [data, "rt_d_empty"]]],
                ['if', ['u>', rlen, 67108864], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc", rlen]],
                        [buf, i64, ['+', ['-', ['val->i64', out], 2], 16]],
                        [done, i64, 0]
                    ],
                    [
                        '$x0',
                        35,
                        rlen,
                        [sys, pread64, fd, ['+', buf, done], ['-', rlen, done], ['+', off, done]],
                        [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                    ],
                    [
                        'if',
                        ['<', done, rlen],
                        [
                            'if',
                            ['==', done, 0],
                            [ret, [data, "rt_d_empty"]],
                            [
                                'let',
                                [[shrunk, val, [call, "rt_str_alloc", done]]],
                                [
                                    memcpy,
                                    ['i64->ptr', ['+', ['-', ['val->i64', shrunk], 2], 16]],
                                    ['i64->ptr', ['+', ['-', ['val->i64', out], 2], 16]],
                                    done
                                ],
                                [ret, shrunk]
                            ]
                        ]
                    ],
                    [ret, out]
                ]
            ]
        ],
        [
            routine,
            "rt_b_fd_pwrite",
            [[fd_v, val], [data_v, val], [off_v, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            [
                'if',
                ['!=', ['and', ['val->i64', data_v], 7], 2],
                [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
            ],
            [
                'if',
                ['or', ['!=', ['and', ['val->i64', fd_v], 7], 0], ['!=', ['and', ['val->i64', off_v], 7], 0]],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [
                'let*',
                [
                    ['$x1', 37, [[fd, fd_v], [off, off_v]]],
                    [co, i64, ['-', ['val->i64', data_v], 2]],
                    [slen, i64, [load, i64, ['i64->ptr', co], 8]],
                    [buf, i64, ['+', co, 16]],
                    [done, i64, 0]
                ],
                ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
                ['if', ['<', off, 0], [ret, ['fix-word', [shl, -22, 3]]]],
                [
                    '$x0',
                    35,
                    slen,
                    [sys, pwrite64, fd, ['+', buf, done], ['-', slen, done], ['+', off, done]],
                    [ret, ['fix-word', [shl, rc, 3]]]
                ],
                [ret, ['fix-word', [shl, done, 3]]]
            ]
        ],
        [
            routine,
            "rt_b_fd_write_append",
            [[fd_v, val], [data_v, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            [
                'if',
                ['!=', ['and', ['val->i64', data_v], 7], 2],
                [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
            ],
            [
                'if',
                ['!=', ['and', ['val->i64', fd_v], 7], 0],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [
                'let*',
                [
                    [fd, i64, [sar, ['val->i64', fd_v], 3]],
                    [co, i64, ['-', ['val->i64', data_v], 2]],
                    [slen, i64, [load, i64, ['i64->ptr', co], 8]],
                    [buf, i64, ['+', co, 16]],
                    [done, i64, 0]
                ],
                ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
                [
                    '$x0',
                    35,
                    slen,
                    [sys, write, fd, ['+', buf, done], ['-', slen, done]],
                    [ret, ['fix-word', [shl, rc, 3]]]
                ],
                [ret, ['fix-word', [shl, done, 3]]]
            ]
        ],
        [
            routine,
            "rt_b_fd_pread_u8",
            [[fd_v, val], [len_v, val], [off_v, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 2],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', ['val->i64', fd_v], 7], 0],
                    ['!=', ['and', ['val->i64', len_v], 7], 0],
                    ['!=', ['and', ['val->i64', off_v], 7], 0]
                ],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [
                'let*',
                [['$x1', 37, [[fd, fd_v], [rlen, len_v], [off, off_v]]]],
                [
                    'if',
                    ['or', ['<', off, 0], ['<', rlen, 0], ['u>', fd, 2147483647]],
                    [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                ],
                ['if', ['==', rlen, 0], [ret, [call, "rt_b_u8_vec_make", ['fix-word', 0], ['fix-word', 0]]]],
                ['if', ['u>', rlen, 67108864], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                [
                    'let*',
                    [
                        [u8v, val, [call, "rt_b_u8_vec_make", ['fix-word', [shl, rlen, 3]], ['fix-word', 0]]],
                        [base, i64, ['+', ['-', ['val->i64', u8v], 5], 16]],
                        [done, i64, 0]
                    ],
                    [
                        '$x0',
                        35,
                        rlen,
                        [sys, pread64, fd, ['+', base, done], ['-', rlen, done], ['+', off, done]],
                        [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                    ],
                    [
                        'let*',
                        [[obj0, i64, ['-', ['val->i64', u8v], 5]], [totb, i64, ['and', ['+', ['+', 16, done], 7], -8]]],
                        [
                            'if',
                            ['!=', totb, [shr, [load, i64, ['i64->ptr', obj0], 0], 8]],
                            [
                                'let*',
                                [[p, i64, [call, "rt_alloc", totb]], [pp, ptr, ['i64->ptr', p]]],
                                [store, i64, pp, 0, ['or', [shl, totb, 8], 248]],
                                [store, i64, pp, 8, done],
                                [
                                    'if',
                                    ['>', done, 0],
                                    [
                                        progn,
                                        [store, i64, pp, ['-', totb, 8], 0],
                                        [memcpy, ['i64->ptr', ['+', p, 16]], ['i64->ptr', ['+', ['-', ['val->i64', u8v], 5], 16]], done]
                                    ]
                                ],
                                [ret, ['i64->val', ['or', p, 5]]]
                            ]
                        ],
                        [store, i64, ['i64->ptr', obj0], 8, done],
                        [ret, u8v]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_fd_pwrite_u8",
            [[fd_v, val], [buf_v, val], [boff_v, val], [blen_v, val], [foff_v, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            [
                'let',
                [[bw, i64, ['val->i64', buf_v]]],
                [
                    'if',
                    ['!=', ['and', bw, 7], 5],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1f_bad_u8v"]], [ret, [nil]]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', ['val->i64', fd_v], 7], 0],
                        ['!=', ['and', ['val->i64', boff_v], 7], 0],
                        ['!=', ['and', ['val->i64', blen_v], 7], 0],
                        ['!=', ['and', ['val->i64', foff_v], 7], 0]
                    ],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'let',
                    [[vp, ptr, ['i64->ptr', ['-', bw, 5]]]],
                    [
                        'if',
                        ['!=', ['and', [load, i64, vp, 0], 248], 248],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1f_bad_u8v"]], [ret, [nil]]]
                    ],
                    [
                        'let*',
                        [
                            [vlen, i64, [load, i64, vp, 8]],
                            ['$x1', 37, [[fd, fd_v], [boff, boff_v], [blen, blen_v], [foff, foff_v]]]
                        ],
                        [
                            'if',
                            ['or', ['<', boff, 0], ['<', blen, 0], ['u>', ['+', boff, blen], vlen]],
                            [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                        ],
                        ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
                        ['if', ['<', foff, 0], [ret, ['fix-word', [shl, -22, 3]]]],
                        [
                            'let*',
                            [[base, i64, ['+', ['-', bw, 5], 16, boff]], [done, i64, 0]],
                            [
                                '$x0',
                                35,
                                blen,
                                [sys, pwrite64, fd, ['+', base, done], ['-', blen, done], ['+', foff, done]],
                                [ret, ['fix-word', [shl, rc, 3]]]
                            ],
                            [ret, ['fix-word', [shl, done, 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_fd_fdatasync",
            [[fd_v, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            [
                'if',
                ['!=', ['and', ['val->i64', fd_v], 7], 0],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [
                'let*',
                [[fd, i64, [sar, ['val->i64', fd_v], 3]], [rc, i64, -4]],
                ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
                [while, ['==', rc, -4], ['set!', rc, [sys, fdatasync, fd]]],
                [ret, ['fix-word', [shl, rc, 3]]]
            ]
        ],
        [
            routine,
            "rt_b_fd_ftruncate",
            [[fd_v, val], [sz_v, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            [
                'if',
                ['or', ['!=', ['and', ['val->i64', fd_v], 7], 0], ['!=', ['and', ['val->i64', sz_v], 7], 0]],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [
                'let*',
                [['$x1', 37, [[fd, fd_v], [sz, sz_v]]], [rc, i64, -4]],
                ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
                [while, ['==', rc, -4], ['set!', rc, [sys, ftruncate, fd, sz]]],
                [ret, ['fix-word', [shl, rc, 3]]]
            ]
        ]
    ].

%% Wave 1 fd/media/u8-vec AIR routine bundle part 2.
% local
xa_air_rt_w1f_part_02() ->
    [
        [
            routine,
            "rt_b_fd_fsync_dir",
            [[path, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            [
                'if',
                ['!=', ['and', ['val->i64', path], 7], 2],
                [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
            ],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [
                'let*',
                [
                    [cpath, i64, ['+', ['-', ['val->i64', path], 2], 16]],
                    [oflags, i64, ['if', ['==', ['arch-id'], 0], 589824, 540672]],
                    [fd, i64, -4]
                ],
                [while, ['==', fd, -4], ['set!', fd, [sys, openat, -100, cpath, oflags, 0]]],
                ['if', ['<', fd, 0], [ret, ['fix-word', [shl, fd, 3]]]],
                [
                    'let',
                    [[rc, i64, -4]],
                    [while, ['==', rc, -4], ['set!', rc, [sys, fsync, fd]]],
                    ['sys-void', close, fd],
                    [ret, ['fix-word', [shl, rc, 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_fd_flock",
            [[fd_v, val], [op_v, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            [
                'if',
                ['or', ['!=', ['and', ['val->i64', fd_v], 7], 0], ['!=', ['and', ['val->i64', op_v], 7], 0]],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [
                'let*',
                [['$x1', 37, [[fd, fd_v], [op, op_v]]]],
                ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
                ['if', ['or', ['==', op, 0], ['!=', ['and', op, -16], 0]], [ret, ['fix-word', [shl, -22, 3]]]],
                [
                    'let*',
                    [[kop, i64, 0]],
                    ['$x1', 32, [[op, 1, kop, 1], [op, 2, kop, 2], [op, 4, kop, 4], [op, 8, kop, 8]]],
                    [
                        'let',
                        [[rc, i64, -4]],
                        [while, ['==', rc, -4], ['set!', rc, [sys, flock, fd, kop]]],
                        [ret, ['fix-word', [shl, rc, 3]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1f_fallocate",
            [[fd_v, val], [off_v, val], [len_v, val], [mode, i64]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', ['val->i64', fd_v], 7], 0],
                    ['!=', ['and', ['val->i64', off_v], 7], 0],
                    ['!=', ['and', ['val->i64', len_v], 7], 0]
                ],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [
                'let*',
                [['$x1', 37, [[fd, fd_v], [off, off_v], [n, len_v]]], [rc, i64, -4]],
                ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
                ['if', ['or', ['<', off, 0], ['<=', n, 0]], [ret, ['fix-word', [shl, -22, 3]]]],
                [while, ['==', rc, -4], ['set!', rc, [sys, fallocate, fd, mode, off, n]]],
                [ret, ['fix-word', [shl, rc, 3]]]
            ]
        ],
        [routine, "rt_b_fd_fallocate", 11, 0],
        [routine, "rt_b_fd_fallocate_keep_size", 11, 1],
        [
            routine,
            "rt_crc32c_sw",
            [[seed, i64], [base, i64], [len, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let*',
                [
                    [crc, i64, ['xor', ['and', seed, 4294967295], 4294967295]],
                    [tab, i64, ['val->i64', [data, "rt_d_w1f_crc32c_tab"]]],
                    [pos, i64, 0]
                ],
                [
                    while,
                    ['<=', ['+', pos, 4], len],
                    [
                        'let',
                        [[x, i64, ['xor', crc, [zext, i64, [load, i32, ['i64->ptr', ['+', base, pos]], 0]]]]],
                        [
                            'set!',
                            crc,
                            [
                                'xor',
                                [
                                    'xor',
                                    [zext, i64, [load, i32, ['i64->ptr', ['+', tab, 3072]], [shl, ['and', x, 255], 2]]],
                                    [zext, i64, [load, i32, ['i64->ptr', ['+', tab, 2048]], [shl, ['and', [shr, x, 8], 255], 2]]]
                                ],
                                [
                                    'xor',
                                    [zext, i64, [load, i32, ['i64->ptr', ['+', tab, 1024]], [shl, ['and', [shr, x, 16], 255], 2]]],
                                    [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', [shr, x, 24], 255], 2]]]
                                ]
                            ]
                        ],
                        ['set!', pos, ['+', pos, 4]]
                    ]
                ],
                [
                    while,
                    ['<', pos, len],
                    [
                        'let',
                        [[b, i64, [zext, i64, [load, i8, ['i64->ptr', ['+', base, pos]], 0]]]],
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
        ],
        [
            routine,
            "rt_crc32c_raw",
            [[seed, i64], [base, i64], [len, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [
                    static,
                    [
                        'let',
                        [[f, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sse42"]], 0]]],
                        ['if', ['==', ['and', f, 3], 0], ['set!', f, [call, "rt_crc32c_hw", 0, 0, -1]]],
                        ['if', ['!=', ['and', f, 1], 0], [tailcall, "rt_crc32c_hw", ['and', seed, 4294967295], base, len]],
                        [tailcall, "rt_crc32c_sw", seed, base, len]
                    ]
                ],
                [
                    apple,
                    [
                        'let',
                        [[f, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sse42"]], 0]]],
                        ['if', ['==', ['and', f, 3], 0], ['set!', f, [call, "rt_crc32c_hw", 0, 0, -1]]],
                        ['if', ['!=', ['and', f, 1], 0], [tailcall, "rt_crc32c_hw", ['and', seed, 4294967295], base, len]],
                        [tailcall, "rt_crc32c_sw", seed, base, len]
                    ]
                ],
                [
                    aarch64,
                    [
                        'let*',
                        [[p, ptr, ['i64->ptr', ['sym-addr', "rt_has_sse42"]]], [f, i64, ['load-acq', i64, p, 0]]],
                        [
                            'if',
                            ['==', ['and', f, 3], 0],
                            [
                                'let*',
                                [
                                    [p_ov, i64, ['call-ext-raw', "getenv", 0, ['+', ['val->i64', [data, "rt_d_w1f_a64_crc32"]], 14]]],
                                    [
                                        dis,
                                        i64,
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['!=', p_ov, 0],
                                                ['==', [zext, i64, [load, i8, ['i64->ptr', p_ov], 0]], 48],
                                                ['==', [zext, i64, [load, i8, ['i64->ptr', p_ov], 1]], 0]
                                            ],
                                            1,
                                            0
                                        ]
                                    ],
                                    [hw, i64, ['if', ['==', dis, 0], ['call-ext-raw', "getauxval", 0, 16], 0]]
                                ],
                                ['set!', f, ['if', ['and', ['==', dis, 0], ['!=', ['and', hw, 128], 0]], 1, 2]],
                                ['store-rel', i64, p, 0, f]
                            ]
                        ],
                        ['if', ['!=', ['and', f, 1], 0], [tailcall, "rt_crc32c_hw", ['and', seed, 4294967295], base, len]],
                        [tailcall, "rt_crc32c_sw", seed, base, len]
                    ]
                ],
                [
                    portable,
                    [
                        'let',
                        [[f, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sse42"]], 0]]],
                        ['if', ['==', ['and', f, 3], 0], ['set!', f, [call, "rt_crc32c_hw", 0, 0, -1]]],
                        ['if', ['!=', ['and', f, 1], 0], [tailcall, "rt_crc32c_hw", ['and', seed, 4294967295], base, len]],
                        [tailcall, "rt_crc32c_sw", seed, base, len]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_crc32c_u8_vec",
            [[seed_v, val], [buf_v, val], [off_v, val], [len_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[bw, i64, ['val->i64', buf_v]]],
                [
                    'if',
                    ['!=', ['and', bw, 7], 5],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1f_bad_u8v"]], [ret, [nil]]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', ['val->i64', seed_v], 7], 0],
                        ['!=', ['and', ['val->i64', off_v], 7], 0],
                        ['!=', ['and', ['val->i64', len_v], 7], 0]
                    ],
                    [tailcall, "rt_err_not_num_val"]
                ],
                [
                    'let',
                    [[vp, ptr, ['i64->ptr', ['-', bw, 5]]]],
                    [
                        'if',
                        ['!=', ['and', [load, i64, vp, 0], 248], 248],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1f_bad_u8v"]], [ret, [nil]]]
                    ],
                    [
                        'let*',
                        [[vlen, i64, [load, i64, vp, 8]], ['$x1', 37, [[seed, seed_v], [off, off_v], [blen, len_v]]]],
                        [
                            'if',
                            ['or', ['<', off, 0], ['<', blen, 0], ['u>', ['+', off, blen], vlen]],
                            [tailcall, "rt_prim_oob_val"]
                        ],
                        [
                            'let',
                            [[base, i64, ['+', ['-', bw, 5], 16, off]]],
                            ['if', ['==', blen, 0], [ret, ['fix-word', [shl, ['and', seed, 4294967295], 3]]]],
                            ['let', [[crc, i64, [call, "rt_crc32c_raw", seed, base, blen]]], [ret, ['fix-word', [shl, crc, 3]]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_crc32c_str",
            [[seed_v, val], [s_v, val], [off_v, val], [len_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[sw, i64, ['val->i64', s_v]]],
                ['if', ['!=', ['and', sw, 7], 2], [tailcall, "rt_err_not_str_val"]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', ['val->i64', seed_v], 7], 0],
                        ['!=', ['and', ['val->i64', off_v], 7], 0],
                        ['!=', ['and', ['val->i64', len_v], 7], 0]
                    ],
                    [tailcall, "rt_err_not_num_val"]
                ],
                [
                    'let*',
                    [
                        [sp, ptr, ['i64->ptr', ['-', sw, 2]]],
                        [slen, i64, [load, i64, sp, 8]],
                        ['$x1', 37, [[seed, seed_v], [off, off_v], [blen, len_v]]]
                    ],
                    [
                        'if',
                        ['or', ['<', off, 0], ['<', blen, 0], ['u>', ['+', off, blen], slen]],
                        [tailcall, "rt_prim_oob_val"]
                    ],
                    [
                        'let',
                        [[base, i64, ['+', ['-', sw, 2], 16, off]]],
                        ['if', ['==', blen, 0], [ret, ['fix-word', [shl, ['and', seed, 4294967295], 3]]]],
                        ['let', [[crc, i64, [call, "rt_crc32c_raw", seed, base, blen]]], [ret, ['fix-word', [shl, crc, 3]]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_media_hw_probe",
            [[envp, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc', noinline, 'x64-hw-leaf', 'a64-media-hw'],
            [ret, 1]
        ],
        [
            routine,
            "rt_crc32_ieee_hw",
            [[seed, i64], [base, i64], [len, i64], [mode, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc', noinline, 'x64-hw-leaf', 'a64-media-hw'],
            [ret, 0]
        ],
        [
            routine,
            "rt_adler32_hw",
            [[state, i64], [base, i64], [len, i64], [mode, i64]],
            '->',
            [i64],
            [attrs, noguard, noinline, 'x64-hw-leaf', 'a64-media-hw'],
            [ret, 0]
        ]
    ].

%% Wave 1 fd/media/u8-vec AIR routine bundle part 3.
% local
xa_air_rt_w1f_part_03() ->
    [
        [
            routine,
            "rt_w1f_media_hw_flags",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [wasm32, [ret, [call, "rt_media_hw_probe", 0]]],
                [windows, [ret, 1]],
                [freestanding, [ret, 1]],
                [
                    apple,
                    [
                        '$x0',
                        47,
                        [
                            'let*',
                            [
                                [p_no, i64, ['call-ext-raw', "getenv", 0, ['+', ['val->i64', [data, "rt_d_w1f_no_hw_media"]], 14]]],
                                [
                                    dis,
                                    i64,
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['!=', p_no, 0],
                                            ['==', [zext, i64, [load, i8, ['i64->ptr', p_no], 0]], 49],
                                            ['==', [zext, i64, [load, i8, ['i64->ptr', p_no], 1]], 0]
                                        ],
                                        1,
                                        0
                                    ]
                                ],
                                [v, i64, ['if', ['==', dis, 1], 1, ['if', ['==', ['arch-id'], 1], 7, 1]]]
                            ],
                            ['store-rel', i64, p, 0, v],
                            [ret, v]
                        ]
                    ]
                ],
                [
                    static,
                    [
                        '$x0',
                        47,
                        [
                            'let',
                            [[v, i64, [call, "rt_media_hw_probe", [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0]]]],
                            ['store-rel', i64, p, 0, v],
                            [ret, v]
                        ]
                    ]
                ],
                [
                    aarch64,
                    [
                        '$x0',
                        47,
                        [
                            'let*',
                            [[envp, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0]], [v, i64, 1]],
                            [
                                'if',
                                ['!=', envp, 0],
                                ['set!', v, [call, "rt_media_hw_probe", envp]],
                                [
                                    'let*',
                                    [
                                        [p_no, i64, ['call-ext-raw', "getenv", 0, ['+', ['val->i64', [data, "rt_d_w1f_no_hw_media"]], 14]]],
                                        [
                                            dis,
                                            i64,
                                            [
                                                'if',
                                                [
                                                    'and',
                                                    ['!=', p_no, 0],
                                                    ['==', [zext, i64, [load, i8, ['i64->ptr', p_no], 0]], 49],
                                                    ['==', [zext, i64, [load, i8, ['i64->ptr', p_no], 1]], 0]
                                                ],
                                                1,
                                                0
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', dis, 0],
                                        [
                                            'let',
                                            [[hw, i64, ['call-ext-raw', "getauxval", 0, 16]]],
                                            [
                                                'if',
                                                ['or', ['==', hw, 0], ['!=', ['and', hw, 2], 0]],
                                                ['set!', v, ['if', ['!=', ['and', hw, 16], 0], 7, 5]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['store-rel', i64, p, 0, v],
                            [ret, v]
                        ]
                    ]
                ],
                [
                    portable,
                    [
                        '$x0',
                        47,
                        [
                            'let*',
                            [[envp, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0]], [v, i64, 1]],
                            [
                                'if',
                                ['!=', envp, 0],
                                ['set!', v, [call, "rt_media_hw_probe", envp]],
                                [
                                    'let*',
                                    [
                                        [p_no, i64, ['call-ext-raw', "getenv", 0, ['+', ['val->i64', [data, "rt_d_w1f_no_hw_media"]], 14]]],
                                        [c0, i64, ['if', ['!=', p_no, 0], [zext, i64, [load, i8, ['i64->ptr', p_no], 0]], 0]],
                                        [
                                            c1,
                                            i64,
                                            ['if', ['and', ['>=', c0, 49], ['<=', c0, 51]], [zext, i64, [load, i8, ['i64->ptr', p_no], 1]], 1]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['and', ['==', c0, 49], ['==', c1, 0]],
                                        ['set!', v, 1],
                                        [
                                            'let',
                                            [[hw, i64, [call, "rt_media_hw_probe", 0]]],
                                            [
                                                'if',
                                                ['and', ['==', c0, 50], ['==', c1, 0]],
                                                ['set!', v, ['and', hw, -117]],
                                                ['if', ['and', ['==', c0, 51], ['==', c1, 0]], ['set!', v, ['and', hw, -113]], ['set!', v, hw]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['store-rel', i64, p, 0, v],
                            [ret, v]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_crc32_ieee_sw",
            [[seed, i64], [base, i64], [len, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [
                    wasm32,
                    [
                        'let*',
                        [
                            [crc, i64, ['xor', ['and', seed, 4294967295], 4294967295]],
                            [tab, i64, ['val->i64', [data, "rt_d_w1f_crc32_ieee_t0"]]],
                            [p, i64, base],
                            ['end', i64, ['+', base, len]],
                            [lim4, i64, ['-', 'end', 3]]
                        ],
                        [
                            while,
                            ['<', p, lim4],
                            ['set!', crc, ['xor', crc, [zext, i64, [load, i32, ['i64->ptr', p], 0]]]],
                            [
                                'set!',
                                crc,
                                ['xor', [shr, crc, 8], [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', crc, 255], 2]]]]
                            ],
                            [
                                'set!',
                                crc,
                                ['xor', [shr, crc, 8], [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', crc, 255], 2]]]]
                            ],
                            [
                                'set!',
                                crc,
                                ['xor', [shr, crc, 8], [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', crc, 255], 2]]]]
                            ],
                            [
                                'set!',
                                crc,
                                ['xor', [shr, crc, 8], [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', crc, 255], 2]]]]
                            ],
                            ['set!', p, ['+', p, 4]]
                        ],
                        [
                            while,
                            ['<', p, 'end'],
                            [
                                'let',
                                [[b, i64, [zext, i64, [load, i8, ['i64->ptr', p], 0]]]],
                                [
                                    'set!',
                                    crc,
                                    [
                                        'xor',
                                        [shr, crc, 8],
                                        [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', ['xor', crc, b], 255], 2]]]
                                    ]
                                ],
                                ['set!', p, ['+', p, 1]]
                            ]
                        ],
                        [ret, ['xor', ['and', crc, 4294967295], 4294967295]]
                    ]
                ],
                [
                    portable,
                    [
                        'let*',
                        [
                            [crc, i64, ['xor', ['and', seed, 4294967295], 4294967295]],
                            [tbase, i64, ['val->i64', [data, "rt_d_w1f_crc32_ieee_s8"]]],
                            [p, i64, base],
                            ['end', i64, ['+', base, len]],
                            [lim8, i64, ['-', 'end', 7]]
                        ],
                        [
                            while,
                            ['<', p, lim8],
                            [
                                'let*',
                                [
                                    [w, i64, [load, i64, ['i64->ptr', p], 0]],
                                    [lo, i64, ['xor', crc, ['and', w, 4294967295]]],
                                    [hi, i64, [shr, w, 32]],
                                    [
                                        '$x1',
                                        31,
                                        [
                                            [c7, lo, 7168],
                                            [c6, [shr, lo, 8], 6144],
                                            [c5, [shr, lo, 16], 5120],
                                            [c4, [shr, lo, 24], 4096],
                                            [c3, hi, 3072],
                                            [c2, [shr, hi, 8], 2048],
                                            [c1, [shr, hi, 16], 1024],
                                            [c0, [shr, hi, 24], 0]
                                        ]
                                    ]
                                ],
                                [
                                    'set!',
                                    crc,
                                    ['xor', ['xor', ['xor', c7, c6], ['xor', c5, c4]], ['xor', ['xor', c3, c2], ['xor', c1, c0]]]
                                ],
                                ['set!', p, ['+', p, 8]]
                            ]
                        ],
                        [
                            while,
                            ['<', p, 'end'],
                            [
                                'let',
                                [[b, i64, [zext, i64, [load, i8, ['i64->ptr', p], 0]]]],
                                [
                                    'set!',
                                    crc,
                                    [
                                        'xor',
                                        [shr, crc, 8],
                                        [zext, i64, [load, i32, ['i64->ptr', ['+', tbase, [shl, ['and', ['xor', crc, b], 255], 2]]], 0]]
                                    ]
                                ],
                                ['set!', p, ['+', p, 1]]
                            ]
                        ],
                        [ret, ['xor', ['and', crc, 4294967295], 4294967295]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_crc32_ieee_raw_slow",
            [[seed, i64], [base, i64], [len, i64], [f, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc', noinline],
            ['if', ['==', f, 0], ['set!', f, [call, "rt_w1f_media_hw_flags"]]],
            [
                'if',
                ['==', ['and', f, 10], 10],
                [tailcall, "rt_crc32_ieee_hw", ['and', seed, 4294967295], base, len, f]
            ],
            [
                'if',
                ['!=', ['and', f, 2], 0],
                [
                    'let*',
                    [
                        [n16, i64, ['and', len, -16]],
                        [crc, i64, [call, "rt_crc32_ieee_hw", ['and', seed, 4294967295], base, n16, f]],
                        ['rem', i64, ['-', len, n16]]
                    ],
                    ['if', ['==', 'rem', 0], [ret, crc]],
                    [tailcall, "rt_crc32_ieee_sw", crc, ['+', base, n16], 'rem']
                ]
            ],
            [tailcall, "rt_crc32_ieee_sw", seed, base, len]
        ],
        [
            routine,
            "rt_crc32_ieee_raw",
            [[seed, i64], [base, i64], [len, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [wasm32, [tailcall, "rt_crc32_ieee_sw", seed, base, len]],
                [windows, [tailcall, "rt_crc32_ieee_sw", seed, base, len]],
                [
                    portable,
                    ['if', ['<', len, 16], [tailcall, "rt_crc32_ieee_sw", seed, base, len]],
                    [
                        'let',
                        [[f, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_media_hw_flags"]], 0]]],
                        [
                            'if',
                            ['==', ['and', f, 10], 10],
                            [tailcall, "rt_crc32_ieee_hw", ['and', seed, 4294967295], base, len, f]
                        ],
                        [tailcall, "rt_crc32_ieee_raw_slow", seed, base, len, f]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1f_crc32_ieee_sb",
            [[seed, i64], [base, i64], [blen, i64]],
            '->',
            [val],
            [attrs, noguard, noinline],
            ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, blen, 6]]],
            [ret, ['fix-word', [shl, [call, "rt_crc32_ieee_raw", seed, base, blen], 3]]]
        ],
        [
            routine,
            "rt_b_crc32_ieee_u8_vec",
            [[seed_v, val], [buf_v, val], [off_v, val], [len_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[bw, i64, ['val->i64', buf_v]]],
                [
                    'if',
                    ['!=', ['and', bw, 7], 5],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1f_bad_u8v"]], [ret, [nil]]]
                ],
                [
                    'let',
                    [[vp, ptr, ['i64->ptr', ['-', bw, 5]]]],
                    [
                        'if',
                        ['!=', ['and', [load, i64, vp, 0], 248], 248],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1f_bad_u8v"]], [ret, [nil]]]
                    ],
                    [
                        'if',
                        [
                            '!=',
                            ['and', ['or', ['or', ['val->i64', seed_v], ['val->i64', off_v]], ['val->i64', len_v]], 7],
                            0
                        ],
                        [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                    ],
                    [
                        'let*',
                        [[vlen, i64, [load, i64, vp, 8]], ['$x1', 37, [[seed, seed_v], [off, off_v], [blen, len_v]]]],
                        [
                            'if',
                            ['or', ['<', ['or', off, blen], 0], ['u>', ['+', off, blen], vlen]],
                            [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                        ],
                        ['if', ['==', blen, 0], [ret, ['fix-word', [shl, ['and', seed, 4294967295], 3]]]],
                        [
                            'let',
                            [[base, i64, ['+', ['-', bw, 5], 16, off]]],
                            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w1f_crc32_ieee_sb", seed, base, blen]],
                            [ret, ['fix-word', [shl, [call, "rt_crc32_ieee_raw", seed, base, blen], 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_crc32_ieee_str",
            [[seed_v, val], [s_v, val], [off_v, val], [len_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[sw, i64, ['val->i64', s_v]]],
                ['if', ['!=', ['and', sw, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'if',
                    [
                        '!=',
                        ['and', ['or', ['or', ['val->i64', seed_v], ['val->i64', off_v]], ['val->i64', len_v]], 7],
                        0
                    ],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [sp, ptr, ['i64->ptr', ['-', sw, 2]]],
                        [slen, i64, [load, i64, sp, 8]],
                        ['$x1', 37, [[seed, seed_v], [off, off_v], [blen, len_v]]]
                    ],
                    [
                        'if',
                        ['or', ['<', ['or', off, blen], 0], ['u>', ['+', off, blen], slen]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    ['if', ['==', blen, 0], [ret, ['fix-word', [shl, ['and', seed, 4294967295], 3]]]],
                    [
                        'let',
                        [[base, i64, ['+', ['-', sw, 2], 16, off]]],
                        ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w1f_crc32_ieee_sb", seed, base, blen]],
                        [ret, ['fix-word', [shl, [call, "rt_crc32_ieee_raw", seed, base, blen], 3]]]
                    ]
                ]
            ]
        ]
    ].

%% Wave 1 fd/media/u8-vec AIR routine bundle part 4.
% local
xa_air_rt_w1f_part_04() ->
    [
        [
            routine,
            "rt_adler32_sw",
            [[state, i64], [base, i64], [len, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[a, i64, ['and', state, 65535]], [b, i64, [shr, state, 16]], [p, i64, base], ['rem', i64, len]],
                [
                    while,
                    ['>', 'rem', 0],
                    [
                        'let',
                        [[k, i64, ['if', ['<', 'rem', 5552], 'rem', 5552]]],
                        ['set!', 'rem', ['-', 'rem', k]],
                        [
                            while,
                            ['>=', k, 16],
                            [
                                'let',
                                [[q, ptr, ['i64->ptr', p]]],
                                ['$x1', 20, [[0], [1], [2], [3], [4], [5], [6], [7], [8], [9], [10], [11], [12], [13], [14], [15]]]
                            ],
                            ['set!', p, ['+', p, 16]],
                            ['set!', k, ['-', k, 16]]
                        ],
                        [
                            while,
                            ['>', k, 0],
                            ['set!', a, ['+', a, [zext, i64, [load, i8, ['i64->ptr', p], 0]]]],
                            ['set!', b, ['+', b, a]],
                            ['set!', p, ['+', p, 1]],
                            ['set!', k, ['-', k, 1]]
                        ],
                        ['set!', a, [urem, a, 65521]],
                        ['set!', b, [urem, b, 65521]]
                    ]
                ],
                [ret, ['or', [shl, b, 16], a]]
            ]
        ],
        [
            routine,
            "rt_adler32_raw",
            [[state, i64], [base, i64], [len, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [wasm32, [tailcall, "rt_adler32_sw", state, base, len]],
                [windows, [tailcall, "rt_adler32_sw", state, base, len]],
                [
                    aarch64,
                    ['if', ['<', len, 16], [tailcall, "rt_adler32_sw", state, base, len]],
                    [
                        'let',
                        [[f, i64, [call, "rt_w1f_media_hw_flags"]]],
                        [
                            'if',
                            ['!=', ['and', f, 4], 0],
                            [
                                'let*',
                                [
                                    [n16, i64, ['and', len, -16]],
                                    [st, i64, [call, "rt_adler32_hw", state, base, n16, 1]],
                                    ['rem', i64, ['-', len, n16]]
                                ],
                                ['if', ['==', 'rem', 0], [ret, st]],
                                [tailcall, "rt_adler32_sw", st, ['+', base, n16], 'rem']
                            ]
                        ],
                        [tailcall, "rt_adler32_sw", state, base, len]
                    ]
                ],
                [
                    portable,
                    ['if', ['<', len, 16], [tailcall, "rt_adler32_sw", state, base, len]],
                    [
                        'let',
                        [[f, i64, [call, "rt_w1f_media_hw_flags"]]],
                        [
                            'if',
                            ['and', ['!=', ['and', f, 4], 0], ['>=', len, 32]],
                            [
                                'let*',
                                [
                                    [n32, i64, ['and', len, -32]],
                                    [st, i64, [call, "rt_adler32_hw", state, base, n32, 2]],
                                    ['rem', i64, ['-', len, n32]]
                                ],
                                ['if', ['==', 'rem', 0], [ret, st]],
                                [tailcall, "rt_adler32_sw", st, ['+', base, n32], 'rem']
                            ]
                        ],
                        [
                            'if',
                            ['!=', ['and', f, 8], 0],
                            [
                                'let*',
                                [
                                    [n16, i64, ['and', len, -16]],
                                    [st, i64, [call, "rt_adler32_hw", state, base, n16, 1]],
                                    ['rem', i64, ['-', len, n16]]
                                ],
                                ['if', ['==', 'rem', 0], [ret, st]],
                                [tailcall, "rt_adler32_sw", st, ['+', base, n16], 'rem']
                            ]
                        ],
                        [tailcall, "rt_adler32_sw", state, base, len]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_adler32_update",
            [[adler_v, val], [s_v, val], [off_v, val], [len_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[sw, i64, ['val->i64', s_v]], [tg, i64, ['and', sw, 7]], [slen, i64, 0], [poff, i64, 14]],
                [
                    'if',
                    ['==', tg, 2],
                    ['set!', slen, [load, i64, ['i64->ptr', ['-', sw, 2]], 8]],
                    [
                        'if',
                        ['and', ['==', tg, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', sw, 5]], 0], 248], 248]],
                        [progn, ['set!', slen, [load, i64, ['i64->ptr', ['-', sw, 5]], 8]], ['set!', poff, 11]],
                        [progn, ['call-void', "rt_err_type"], [ret, [nil]]]
                    ]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', ['val->i64', adler_v], 7], 0],
                        ['!=', ['and', ['val->i64', off_v], 7], 0],
                        ['!=', ['and', ['val->i64', len_v], 7], 0]
                    ],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'let*',
                    [['$x1', 37, [[state, adler_v], [off, off_v], [blen, len_v]]]],
                    [
                        'if',
                        [
                            'or',
                            ['u>', state, 4294967295],
                            ['>=', ['and', state, 65535], 65521],
                            ['>=', [shr, state, 16], 65521]
                        ],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1f_bad_adler_state"]], [ret, [nil]]]
                    ],
                    [
                        'if',
                        ['or', ['<', off, 0], ['<', blen, 0], ['u>', ['+', off, blen], slen]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    ['if', ['==', blen, 0], [ret, adler_v]],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, blen, 6]]]],
                    [
                        'let*',
                        [
                            [base, i64, ['+', ['+', ['val->i64', s_v], poff], off]],
                            [res, i64, [call, "rt_adler32_raw", state, base, blen]]
                        ],
                        [ret, ['fix-word', [shl, res, 3]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_adler32_combine",
            [[a1_v, val], [a2_v, val], [len2_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', ['val->i64', a1_v], 7], 0],
                    ['!=', ['and', ['val->i64', a2_v], 7], 0],
                    ['!=', ['and', ['val->i64', len2_v], 7], 0]
                ],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [
                'let*',
                [['$x1', 37, [[s1, a1_v], [s2, a2_v], [len2, len2_v]]]],
                [
                    'if',
                    [
                        'or',
                        ['u>', s1, 4294967295],
                        ['>=', ['and', s1, 65535], 65521],
                        ['>=', [shr, s1, 16], 65521],
                        ['u>', s2, 4294967295],
                        ['>=', ['and', s2, 65535], 65521],
                        ['>=', [shr, s2, 16], 65521]
                    ],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1f_bad_adler_state"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['<', len2, 0],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1f_bad_adler_len"]], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        ['rem', i64, [urem, len2, 65521]],
                        [a1, i64, ['and', s1, 65535]],
                        [sum2, i64, [urem, ['*', 'rem', a1], 65521]],
                        [sum1, i64, ['+', ['+', a1, ['and', s2, 65535]], 65520]]
                    ],
                    ['set!', sum2, ['-', ['+', ['+', ['+', sum2, [shr, s1, 16]], [shr, s2, 16]], 65521], 'rem']],
                    ['if', ['>=', sum1, 131042], ['set!', sum1, ['-', sum1, 131042]]],
                    ['if', ['>=', sum1, 65521], ['set!', sum1, ['-', sum1, 65521]]],
                    ['if', ['>=', sum2, 131042], ['set!', sum2, ['-', sum2, 131042]]],
                    ['if', ['>=', sum2, 65521], ['set!', sum2, ['-', sum2, 65521]]],
                    [ret, ['fix-word', [shl, ['or', [shl, sum2, 16], sum1], 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_u8_vec_u16_at",
            0,
            2,
            [ret, ['fix-word', [shl, [zext, i64, [load, i16, ['i64->ptr', ['+', w, o]], 11]], 3]]]
        ],
        [
            routine,
            "rt_b_u8_vec_u32_at",
            0,
            4,
            [ret, ['fix-word', [shl, [zext, i64, [load, i32, ['i64->ptr', ['+', w, o]], 11]], 3]]]
        ],
        [
            routine,
            "rt_b_u8_vec_u56_at",
            0,
            7,
            [
                'let*',
                [
                    [p, ptr, ['i64->ptr', ['+', w, o]]],
                    [lo, i64, [zext, i64, [load, i32, p, 11]]],
                    [mid, i64, [zext, i64, [load, i16, p, 15]]],
                    [hi, i64, [zext, i64, [load, i8, p, 17]]]
                ],
                [ret, ['fix-word', [shl, ['or', ['or', lo, [shl, mid, 32]], [shl, hi, 48]], 3]]]
            ]
        ],
        [
            routine,
            "rt_w1f_u8_set_word",
            [[v, val], [off, val], [val_v, val], [width, i64], [affine, i64]],
            '->',
            [val],
            [
                'let',
                [[w, i64, ['val->i64', v]]],
                ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", w]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', w], -5], 248], 248],
                    [tailcall, "rt_w1d_err_not_u8v_val", w]
                ],
                [
                    'let',
                    [[wo, i64, ['val->i64', off]]],
                    ['if', ['!=', ['and', wo, 7], 0], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let',
                        [[o, i64, [sar, wo, 3]], [n, i64, [load, i64, ['i64->ptr', w], 3]]],
                        ['if', ['or', ['u>', o, n], ['u>', width, ['-', n, o]]], [tailcall, "rt_prim_oob_val"]],
                        [
                            'let',
                            [[wv, i64, ['val->i64', val_v]]],
                            ['if', ['!=', ['and', wv, 7], 0], [tailcall, "rt_w1d_err_not_num_val"]],
                            [
                                'let',
                                [[raw, i64, [sar, wv, 3]], [sb, i64, ['tc-load', sandbox]], [obj, i64, 0]],
                                [
                                    'if',
                                    [
                                        'and',
                                        ['!=', affine, 0],
                                        ['!=', sb, 2],
                                        ['==', [call, "rt_w1d_vec_writable", ['-', ['val->i64', v], 5]], 1]
                                    ],
                                    ['set!', obj, ['-', ['val->i64', v], 5]],
                                    [
                                        'let',
                                        [[total, i64, ['and', ['+', n, 23], -8]]],
                                        ['if', ['==', sb, 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, total, 6]]]],
                                        ['set!', obj, [call, "rt_alloc", total]],
                                        [
                                            'let',
                                            [[src, i64, ['-', ['val->i64', v], 5]]],
                                            [memcpy, ['i64->ptr', ['+', obj, 8]], ['i64->ptr', ['+', src, 8]], ['-', total, 8]],
                                            [store, i64, ['i64->ptr', obj], 0, ['or', [shl, total, 8], 248]]
                                        ]
                                    ]
                                ],
                                [
                                    'let',
                                    [[dp, ptr, ['i64->ptr', ['+', ['+', obj, 16], o]]]],
                                    [
                                        'if',
                                        ['==', width, 2],
                                        [store, i16, dp, 0, [trunc, i16, raw]],
                                        [
                                            'if',
                                            ['==', width, 4],
                                            [store, i32, dp, 0, [trunc, i32, raw]],
                                            [
                                                progn,
                                                [store, i32, dp, 0, [trunc, i32, raw]],
                                                [store, i16, dp, 4, [trunc, i16, [shr, raw, 32]]],
                                                [store, i8, dp, 6, [trunc, i8, [shr, raw, 48]]]
                                            ]
                                        ]
                                    ]
                                ],
                                [ret, ['i64->val', ['or', obj, 5]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [routine, "rt_b_u8_vec_set_u16", 1, 2, 0],
        [routine, "rt_fbip_u8_vec_set_u16", 1, 2, 1],
        [routine, "rt_b_u8_vec_set_u32", 1, 4, 0],
        [routine, "rt_fbip_u8_vec_set_u32", 1, 4, 1],
        [routine, "rt_b_u8_vec_set_u56", 1, 7, 0],
        [routine, "rt_fbip_u8_vec_set_u56", 1, 7, 1]
    ].

%% Wave 1 fd/media/u8-vec AIR routine bundle part 5.
% local
xa_air_rt_w1f_part_05() ->
    [
        [
            routine,
            "rt_w1f_u8_copy_avx",
            [[d, i64], [s, i64], [n, i64]],
            '->',
            nil,
            [attrs, noguard, noinline],
            [
                impl,
                [
                    'x86-64',
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0],
                        [memcpy, ['i64->ptr', d], ['i64->ptr', s], n],
                        [
                            progn,
                            [
                                'let',
                                [
                                    [dp_end, ptr, ['i64->ptr', ['+', d, ['-', n, 32]]]],
                                    [sp_end, ptr, ['i64->ptr', ['+', s, ['-', n, 32]]]]
                                ],
                                [
                                    'if',
                                    ['u<', n, 128],
                                    ['$x0', 30, dp, sp, n, dp_end, sp_end],
                                    ['$x0', 29, dp, sp, n, dp_end, sp_end]
                                ],
                                [vzeroupper]
                            ]
                        ]
                    ]
                ],
                [
                    aarch64,
                    [
                        'let',
                        [
                            [dp, ptr, ['i64->ptr', d]],
                            [sp, ptr, ['i64->ptr', s]],
                            ['rem', i64, n],
                            [dp_end, ptr, ['i64->ptr', ['+', d, ['-', n, 16]]]],
                            [sp_end, ptr, ['i64->ptr', ['+', s, ['-', n, 16]]]]
                        ],
                        [
                            while,
                            ['u>=', 'rem', 64],
                            [
                                'let',
                                [['$x1', 24, [[v0, sp, 0], [v1, sp, 16], [v2, sp, 32], [v3, sp, 48]]]],
                                ['$x1', 25, [[dp, 0, v0], [dp, 16, v1], [dp, 32, v2], [dp, 48, v3]]]
                            ],
                            ['set!', dp, ['ptr+', dp, 64]],
                            ['set!', sp, ['ptr+', sp, 64]],
                            ['set!', 'rem', ['-', 'rem', 64]]
                        ],
                        [
                            while,
                            ['u>=', 'rem', 16],
                            [vstore, [vec, i32, 4], dp, 0, [vload, [vec, i32, 4], sp, 0]],
                            ['set!', dp, ['ptr+', dp, 16]],
                            ['set!', sp, ['ptr+', sp, 16]],
                            ['set!', 'rem', ['-', 'rem', 16]]
                        ],
                        ['if', ['>', 'rem', 0], [vstore, [vec, i32, 4], dp_end, 0, [vload, [vec, i32, 4], sp_end, 0]]]
                    ]
                ],
                [portable, [memcpy, ['i64->ptr', d], ['i64->ptr', s], n]]
            ]
        ],
        [
            routine,
            "rt_w1f_u8_copy_avx_ret",
            [[dst, val], [d, i64], [s, i64], [n, i64]],
            '->',
            [val],
            [attrs, noguard, noinline],
            ['call-void', "rt_w1f_u8_copy_avx", d, s, n],
            [ret, dst]
        ],
        [
            routine,
            "rt_w1f_u8_copy_short",
            [[dst, val], [d, i64], [s, i64], [n, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[dp, ptr, ['i64->ptr', d]], [sp, ptr, ['i64->ptr', s]]],
                [
                    'if',
                    ['u>=', n, 16],
                    [
                        'let',
                        [
                            [v0, [vec, i8, 16], [vload, [vec, i8, 16], sp, 0]],
                            [v1, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['-', n, 16]]]
                        ],
                        [
                            'if',
                            ['u>', n, 32],
                            [
                                'let',
                                [[v2, [vec, i8, 16], [vload, [vec, i8, 16], sp, 16]]],
                                [
                                    'if',
                                    ['u>', n, 48],
                                    [
                                        'let',
                                        [[v3, [vec, i8, 16], [vload, [vec, i8, 16], sp, 32]]],
                                        [vstore, [vec, i8, 16], dp, ['-', n, 16], v1],
                                        [vstore, [vec, i8, 16], dp, 32, v3],
                                        [vstore, [vec, i8, 16], dp, 16, v2],
                                        [vstore, [vec, i8, 16], dp, 0, v0],
                                        [ret, dst]
                                    ]
                                ],
                                [vstore, [vec, i8, 16], dp, ['-', n, 16], v1],
                                [vstore, [vec, i8, 16], dp, 16, v2],
                                [vstore, [vec, i8, 16], dp, 0, v0],
                                [ret, dst]
                            ]
                        ],
                        [vstore, [vec, i8, 16], dp, ['-', n, 16], v1],
                        [vstore, [vec, i8, 16], dp, 0, v0],
                        [ret, dst]
                    ]
                ],
                ['$x1', 41, [[8, i64], [4, i32], [2, i16]]],
                [store, i8, dp, 0, [load, i8, sp, 0]],
                [ret, dst]
            ]
        ],
        [
            routine,
            "rt_w1f_blit2d_rows_avx",
            [[dp, i64], [dst, i64], [sp, i64], [sst, i64], [w, i64], [rows, i64]],
            '->',
            nil,
            [attrs, noguard, noinline],
            [
                impl,
                [
                    'x86-64',
                    ['if', ['<=', rows, 0], [ret]],
                    [
                        'let*',
                        [
                            [k, i64, ['if', ['u<', dst, w], dst, w]],
                            [nmain, i64, ['if', ['==', k, w], rows, ['-', rows, 1]]],
                            [r, i64, nmain],
                            [d, i64, dp],
                            [s, i64, sp]
                        ],
                        [
                            'if',
                            ['u<', k, 128],
                            [
                                while,
                                ['>', r, 0],
                                ['$x0', 30, dp0, sp0, k, ['i64->ptr', ['+', d, ['-', k, 32]]], ['i64->ptr', ['+', s, ['-', k, 32]]]],
                                ['set!', d, ['+', d, dst]],
                                ['set!', s, ['+', s, sst]],
                                ['set!', r, ['-', r, 1]]
                            ],
                            [
                                while,
                                ['>', r, 0],
                                ['$x0', 29, dp0, sp0, k, ['i64->ptr', ['+', d, ['-', k, 32]]], ['i64->ptr', ['+', s, ['-', k, 32]]]],
                                ['set!', d, ['+', d, dst]],
                                ['set!', s, ['+', s, sst]],
                                ['set!', r, ['-', r, 1]]
                            ]
                        ],
                        [vzeroupper],
                        ['if', ['!=', k, w], [tailcall, "rt_w1f_u8_copy_avx", d, s, w]]
                    ]
                ],
                [
                    portable,
                    [
                        'let',
                        [[k, i64, ['if', ['u<', dst, w], dst, w]], [r, i64, rows], [d, i64, dp], [s, i64, sp]],
                        [
                            while,
                            ['>', r, 1],
                            [memcpy, ['i64->ptr', d], ['i64->ptr', s], k],
                            ['set!', d, ['+', d, dst]],
                            ['set!', s, ['+', s, sst]],
                            ['set!', r, ['-', r, 1]]
                        ],
                        [memcpy, ['i64->ptr', d], ['i64->ptr', s], w]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1f_u8_fill_avx",
            [[d, i64], [bv, i64], [n, i64]],
            '->',
            nil,
            [attrs, noguard, noinline],
            [
                impl,
                [
                    'x86-64',
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0],
                        [memset, ['i64->ptr', d], [trunc, i8, bv], n],
                        [
                            'let*',
                            [
                                [w64, i64, ['*', ['and', bv, 255], 72340172838076673]],
                                [v, [vec, i64, 4], [vbcast, [vec, i64, 4], w64]],
                                [dp_end, ptr, ['i64->ptr', ['+', d, ['-', n, 32]]]],
                                [adv, i64, ['-', 32, ['and', d, 31]]],
                                [dp, ptr, ['i64->ptr', ['+', d, adv]]],
                                ['rem', i64, ['-', n, adv]]
                            ],
                            [vstore, [vec, i64, 4], ['i64->ptr', d], 0, v],
                            [
                                while,
                                ['u>=', 'rem', 256],
                                ['$x1', 28, [[4, 0], [4, 32], [4, 64], [4, 96], [4, 128], [4, 160], [4, 192], [4, 224]]],
                                ['set!', dp, ['ptr+', dp, 256]],
                                ['set!', 'rem', ['-', 'rem', 256]]
                            ],
                            [
                                while,
                                ['u>=', 'rem', 32],
                                [vstore, [vec, i64, 4], dp, 0, v],
                                ['set!', dp, ['ptr+', dp, 32]],
                                ['set!', 'rem', ['-', 'rem', 32]]
                            ],
                            [vstore, [vec, i64, 4], dp_end, 0, v],
                            [vzeroupper]
                        ]
                    ]
                ],
                [
                    aarch64,
                    [
                        'let*',
                        [
                            [w64, i64, ['*', ['and', bv, 255], 72340172838076673]],
                            [v, [vec, i64, 2], [vbcast, [vec, i64, 2], w64]],
                            [dp, ptr, ['i64->ptr', d]],
                            ['rem', i64, n],
                            [dp_end, ptr, ['i64->ptr', ['+', d, ['-', n, 16]]]]
                        ],
                        [
                            while,
                            ['u>=', 'rem', 64],
                            ['$x1', 28, [[2, 0], [2, 16], [2, 32], [2, 48]]],
                            ['set!', dp, ['ptr+', dp, 64]],
                            ['set!', 'rem', ['-', 'rem', 64]]
                        ],
                        [
                            while,
                            ['u>=', 'rem', 16],
                            [vstore, [vec, i64, 2], dp, 0, v],
                            ['set!', dp, ['ptr+', dp, 16]],
                            ['set!', 'rem', ['-', 'rem', 16]]
                        ],
                        ['if', ['>', 'rem', 0], [vstore, [vec, i64, 2], dp_end, 0, v]]
                    ]
                ],
                [portable, [memset, ['i64->ptr', d], [trunc, i8, bv], n]]
            ]
        ],
        [
            routine,
            "rt_w1f_u8_fill_avx_ret",
            [[retv, val], [d, i64], [bv, i64], [n, i64]],
            '->',
            [val],
            [attrs, noguard, noinline],
            ['call-void', "rt_w1f_u8_fill_avx", d, bv, n],
            [ret, retv]
        ],
        [
            routine,
            "rt_w1f_u8_fill_short",
            [[retv, val], [d, i64], [bv, i64], [n, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[dp, ptr, ['i64->ptr', d]], [w64, i64, ['*', ['and', bv, 255], 72340172838076673]]],
                [
                    'if',
                    ['u>=', n, 16],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'let',
                                [[v, [vec, i64, 2], [vbcast, [vec, i64, 2], w64]]],
                                [vstore, [vec, i64, 2], dp, 0, v],
                                [vstore, [vec, i64, 2], dp, ['-', n, 16], v],
                                [
                                    'if',
                                    ['u>', n, 32],
                                    [
                                        progn,
                                        [vstore, [vec, i64, 2], dp, 16, v],
                                        [vstore, [vec, i64, 2], dp, ['-', n, 32], v],
                                        [
                                            'if',
                                            ['u>', n, 64],
                                            [progn, ['$x1', 28, [[2, 32], [2, 48], [2, ['-', n, 64]], [2, ['-', n, 48]]]]]
                                        ]
                                    ]
                                ],
                                [ret, retv]
                            ]
                        ],
                        [
                            aarch64,
                            [
                                'let',
                                [[v, [vec, i64, 2], [vbcast, [vec, i64, 2], w64]]],
                                [vstore, [vec, i64, 2], dp, 0, v],
                                [vstore, [vec, i64, 2], dp, ['-', n, 16], v],
                                [
                                    'if',
                                    ['u>', n, 32],
                                    [
                                        progn,
                                        [vstore, [vec, i64, 2], dp, 16, v],
                                        [vstore, [vec, i64, 2], dp, ['-', n, 32], v],
                                        [
                                            'if',
                                            ['u>', n, 64],
                                            [progn, ['$x1', 28, [[2, 32], [2, 48], [2, ['-', n, 64]], [2, ['-', n, 48]]]]]
                                        ]
                                    ]
                                ],
                                [ret, retv]
                            ]
                        ],
                        [portable, [progn, [memset, dp, [trunc, i8, bv], n], [ret, retv]]]
                    ]
                ],
                [
                    'if',
                    ['u>=', n, 8],
                    [progn, [store, i64, dp, 0, w64], [store, i64, dp, ['-', n, 8], w64], [ret, retv]]
                ],
                [
                    'if',
                    ['u>=', n, 4],
                    [
                        'let',
                        [[w32, i32, [trunc, i32, w64]]],
                        [store, i32, dp, 0, w32],
                        [store, i32, dp, ['-', n, 4], w32],
                        [ret, retv]
                    ]
                ],
                [
                    'if',
                    ['u>=', n, 2],
                    [
                        'let',
                        [[w16, i16, [trunc, i16, w64]]],
                        [store, i16, dp, 0, w16],
                        [store, i16, dp, ['-', n, 2], w16],
                        [ret, retv]
                    ]
                ],
                [store, i8, dp, 0, [trunc, i8, bv]],
                [ret, retv]
            ]
        ]
    ].

%% Wave 1 fd/media/u8-vec AIR routine bundle part 6.
% local
xa_air_rt_w1f_part_06() ->
    [[
        routine,
        "rt_w1f_u8_copy_overlap",
        [[dst, val], [dp, i64], [sp, i64], [cnt, i64]],
        '->',
        [val],
        [attrs, noguard, noinline],
        [
            impl,
            [
                'x86-64',
                [
                    'if',
                    [
                        'and',
                        ['u<', dp, sp],
                        ['u>=', ['-', sp, dp], 128],
                        ['u>=', cnt, 32],
                        ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]
                    ],
                    [tailcall, "rt_w1f_u8_copy_avx_ret", dst, dp, sp, cnt]
                ]
            ],
            [
                aarch64,
                [
                    'if',
                    ['and', ['u<', dp, sp], ['u>=', ['-', sp, dp], 128], ['u>=', cnt, 32]],
                    [tailcall, "rt_w1f_u8_copy_avx_ret", dst, dp, sp, cnt]
                ]
            ],
            [portable, [progn]]
        ],
        ['call-void', "rt_w1d_u8_move", dp, sp, cnt],
        [ret, dst]
    ], [
        routine,
        "rt_w1f_u8_copy",
        [[dst, val], [doff, i64], [src, val], [soff, i64], [cnt, i64], [affine, i64]],
        '->',
        [val],
        [attrs, noguard, noinline],
        [
            'let',
            [[sb, i64, ['tc-load', sandbox]]],
            [
                'if',
                [
                    'and',
                    ['!=', affine, 0],
                    ['!=', sb, 2],
                    ['==', [call, "rt_w1d_vec_writable", ['-', ['val->i64', dst], 5]], 1]
                ],
                [
                    'let',
                    [
                        [dp, i64, ['+', ['+', ['val->i64', dst], 11], doff]],
                        [sp, i64, ['+', ['+', ['val->i64', src], 11], soff]]
                    ],
                    [
                        'if',
                        [
                            'and',
                            ['==', ['val->i64', dst], ['val->i64', src]],
                            ['if', ['u<', doff, soff], ['u<', ['-', soff, doff], cnt], ['u<', ['-', doff, soff], cnt]]
                        ],
                        [tailcall, "rt_w1f_u8_copy_overlap", dst, dp, sp, cnt]
                    ],
                    ['if', ['u>=', cnt, 32], [tailcall, "rt_w1f_u8_copy_avx_ret", dst, dp, sp, cnt]],
                    [memcpy, ['i64->ptr', dp], ['i64->ptr', sp], cnt],
                    [ret, dst]
                ]
            ],
            [
                'let*',
                [
                    [dlen, i64, [load, i64, ['i64->ptr', ['val->i64', dst]], 3]],
                    [total, i64, ['and', ['+', dlen, 23], -8]]
                ],
                [
                    'if',
                    ['==', sb, 2],
                    ['call-void', "rt_w1d_sb_charge", ['+', 1, ['+', [shr, total, 6], [shr, cnt, 6]]]]
                ],
                [
                    'let*',
                    [[obj, i64, [call, "rt_alloc", total]], [dsrc, i64, ['-', ['val->i64', dst], 5]]],
                    [memcpy, ['i64->ptr', ['+', obj, 8]], ['i64->ptr', ['+', dsrc, 8]], ['-', total, 8]],
                    [store, i64, ['i64->ptr', obj], 0, ['or', [shl, total, 8], 248]],
                    [
                        memcpy,
                        ['i64->ptr', ['+', ['+', obj, 16], doff]],
                        ['i64->ptr', ['+', ['+', ['val->i64', src], 11], soff]],
                        cnt
                    ],
                    [ret, ['i64->val', ['or', obj, 5]]]
                ]
            ]
        ]
    ], [
        routine,
        "rt_b_u8_vec_copy",
        9,
        [
            'let',
            [['$x1', 37, [[doff, doff_v], [soff, soff_v], [cnt, cnt_v]]]],
            [
                'let',
                [[dlen, i64, [load, i64, ['i64->ptr', dw], 3]]],
                ['if', ['or', ['u>', doff, dlen], ['u>', cnt, ['-', dlen, doff]]], [tailcall, "rt_prim_oob_val"]]
            ],
            [
                'let',
                [[slen, i64, [load, i64, ['i64->ptr', sw], 3]]],
                ['if', ['or', ['u>', soff, slen], ['u>', cnt, ['-', slen, soff]]], [tailcall, "rt_prim_oob_val"]]
            ],
            ['if', ['==', cnt, 0], [ret, dst]],
            ['if', ['and', ['==', dw, sw], ['==', doff, soff]], [ret, dst]],
            [tailcall, "rt_w1f_u8_copy", dst, doff, src, soff, cnt, 0]
        ]
    ], [routine, "rt_fbip_u8_vec_copy", 9, ['let', [['$x1', 37, [[doff, doff_v], [soff, soff_v], [cnt, cnt_v]]]], [
        'let',
        [[dlen, i64, [load, i64, ['i64->ptr', dw], 3]]],
        ['if', ['or', ['u>', doff, dlen], ['u>', cnt, ['-', dlen, doff]]], [tailcall, "rt_prim_oob_val"]]
    ], [
        'let',
        [[slen, i64, [load, i64, ['i64->ptr', sw], 3]]],
        ['if', ['or', ['u>', soff, slen], ['u>', cnt, ['-', slen, soff]]], [tailcall, "rt_prim_oob_val"]]
    ], ['if', ['or', ['==', cnt, 0], ['and', ['==', dw, sw], ['==', doff, soff]]], [ret, ['i64->val', dw]]], [
        'let',
        [[obj0, i64, ['-', dw, 5]]],
        [
            'if',
            [
                'or',
                ['==', ['tc-load', sandbox], 2],
                ['u<', obj0, ['tc-load', 'nursery-start']],
                ['u<', obj0, ['tc-load', 'arena-base']],
                ['u>=', obj0, ['tc-load', 'nursery-end']]
            ],
            [tailcall, "rt_w1f_u8_copy", ['i64->val', dw], doff, ['i64->val', sw], soff, cnt, 1]
        ]
    ], ['let', [[dp, i64, ['+', ['+', dw, 11], doff]], [sp, i64, ['+', ['+', sw, 11], soff]]], [
        'if',
        ['==', dw, sw],
        [
            'if',
            ['if', ['u<', doff, soff], ['u<', ['-', soff, doff], cnt], ['u<', ['-', doff, soff], cnt]],
            [tailcall, "rt_w1f_u8_copy_overlap", ['i64->val', dw], dp, sp, cnt]
        ]
    ], ['if', ['u>', cnt, 192], [tailcall, "rt_w1f_u8_copy_avx_ret", ['i64->val', dw], dp, sp, cnt]], ['let', [[dptr, ptr, ['i64->ptr', dp]], [sptr, ptr, ['i64->ptr', sp]]], [
        'if',
        ['u>=', cnt, 16],
        [
            impl,
            [
                'x86-64',
                [
                    'if',
                    ['u>=', cnt, 128],
                    [
                        'let*',
                        [
                            [de, ptr, ['i64->ptr', ['+', dp, ['-', cnt, 64]]]],
                            [se, ptr, ['i64->ptr', ['+', sp, ['-', cnt, 64]]]],
                            [
                                '$x1',
                                24,
                                [
                                    [v0, sptr, 0],
                                    [v1, sptr, 16],
                                    [v2, sptr, 32],
                                    [v3, sptr, 48],
                                    [v4, sptr, 64],
                                    [v5, sptr, 80],
                                    [v6, sptr, 96],
                                    [v7, sptr, 112]
                                ]
                            ]
                        ],
                        [
                            '$x1',
                            25,
                            [
                                [dptr, 0, v0],
                                [dptr, 16, v1],
                                [dptr, 32, v2],
                                [dptr, 48, v3],
                                [dptr, 64, v4],
                                [dptr, 80, v5],
                                [dptr, 96, v6],
                                [dptr, 112, v7]
                            ]
                        ],
                        [
                            'let*',
                            [['$x1', 24, [[t0, se, 0], [t1, se, 16], [t2, se, 32], [t3, se, 48]]]],
                            ['$x1', 25, [[de, 0, t0], [de, 16, t1], [de, 32, t2], [de, 48, t3]]]
                        ]
                    ],
                    [
                        'if',
                        ['u>=', cnt, 64],
                        [
                            'let*',
                            [
                                [de, ptr, ['i64->ptr', ['+', dp, ['-', cnt, 64]]]],
                                [se, ptr, ['i64->ptr', ['+', sp, ['-', cnt, 64]]]],
                                [
                                    '$x1',
                                    24,
                                    [
                                        [v0, sptr, 0],
                                        [v1, sptr, 16],
                                        [v2, sptr, 32],
                                        [v3, sptr, 48],
                                        [v4, se, 0],
                                        [v5, se, 16],
                                        [v6, se, 32],
                                        [v7, se, 48]
                                    ]
                                ]
                            ],
                            [
                                '$x1',
                                25,
                                [
                                    [dptr, 0, v0],
                                    [dptr, 16, v1],
                                    [dptr, 32, v2],
                                    [dptr, 48, v3],
                                    [de, 0, v4],
                                    [de, 16, v5],
                                    [de, 32, v6],
                                    [de, 48, v7]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['u>=', cnt, 32],
                            [
                                'let*',
                                [
                                    [de, ptr, ['i64->ptr', ['+', dp, ['-', cnt, 32]]]],
                                    [se, ptr, ['i64->ptr', ['+', sp, ['-', cnt, 32]]]],
                                    ['$x1', 24, [[v0, sptr, 0], [v1, sptr, 16], [v2, se, 0], [v3, se, 16]]]
                                ],
                                ['$x1', 25, [[dptr, 0, v0], [dptr, 16, v1], [de, 0, v2], [de, 16, v3]]]
                            ],
                            [
                                'let*',
                                [
                                    [de, ptr, ['i64->ptr', ['+', dp, ['-', cnt, 16]]]],
                                    [se, ptr, ['i64->ptr', ['+', sp, ['-', cnt, 16]]]],
                                    ['$x1', 24, [[v0, sptr, 0], [v1, se, 0]]]
                                ],
                                ['$x1', 25, [[dptr, 0, v0], [de, 0, v1]]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                aarch64,
                [
                    'if',
                    ['u>=', cnt, 128],
                    [
                        'let*',
                        [
                            [de, ptr, ['i64->ptr', ['+', dp, ['-', cnt, 64]]]],
                            [se, ptr, ['i64->ptr', ['+', sp, ['-', cnt, 64]]]],
                            [
                                '$x1',
                                24,
                                [
                                    [v0, sptr, 0],
                                    [v1, sptr, 16],
                                    [v2, sptr, 32],
                                    [v3, sptr, 48],
                                    [v4, sptr, 64],
                                    [v5, sptr, 80],
                                    [v6, sptr, 96],
                                    [v7, sptr, 112]
                                ]
                            ]
                        ],
                        [
                            '$x1',
                            25,
                            [
                                [dptr, 0, v0],
                                [dptr, 16, v1],
                                [dptr, 32, v2],
                                [dptr, 48, v3],
                                [dptr, 64, v4],
                                [dptr, 80, v5],
                                [dptr, 96, v6],
                                [dptr, 112, v7]
                            ]
                        ],
                        [
                            'let*',
                            [['$x1', 24, [[t0, se, 0], [t1, se, 16], [t2, se, 32], [t3, se, 48]]]],
                            ['$x1', 25, [[de, 0, t0], [de, 16, t1], [de, 32, t2], [de, 48, t3]]]
                        ]
                    ],
                    [
                        'if',
                        ['u>=', cnt, 64],
                        [
                            'let*',
                            [
                                [de, ptr, ['i64->ptr', ['+', dp, ['-', cnt, 64]]]],
                                [se, ptr, ['i64->ptr', ['+', sp, ['-', cnt, 64]]]],
                                [
                                    '$x1',
                                    24,
                                    [
                                        [v0, sptr, 0],
                                        [v1, sptr, 16],
                                        [v2, sptr, 32],
                                        [v3, sptr, 48],
                                        [v4, se, 0],
                                        [v5, se, 16],
                                        [v6, se, 32],
                                        [v7, se, 48]
                                    ]
                                ]
                            ],
                            [
                                '$x1',
                                25,
                                [
                                    [dptr, 0, v0],
                                    [dptr, 16, v1],
                                    [dptr, 32, v2],
                                    [dptr, 48, v3],
                                    [de, 0, v4],
                                    [de, 16, v5],
                                    [de, 32, v6],
                                    [de, 48, v7]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['u>=', cnt, 32],
                            [
                                'let*',
                                [
                                    [de, ptr, ['i64->ptr', ['+', dp, ['-', cnt, 32]]]],
                                    [se, ptr, ['i64->ptr', ['+', sp, ['-', cnt, 32]]]],
                                    ['$x1', 24, [[v0, sptr, 0], [v1, sptr, 16], [v2, se, 0], [v3, se, 16]]]
                                ],
                                ['$x1', 25, [[dptr, 0, v0], [dptr, 16, v1], [de, 0, v2], [de, 16, v3]]]
                            ],
                            [
                                'let*',
                                [
                                    [de, ptr, ['i64->ptr', ['+', dp, ['-', cnt, 16]]]],
                                    [se, ptr, ['i64->ptr', ['+', sp, ['-', cnt, 16]]]],
                                    ['$x1', 24, [[v0, sptr, 0], [v1, se, 0]]]
                                ],
                                ['$x1', 25, [[dptr, 0, v0], [de, 0, v1]]]
                            ]
                        ]
                    ]
                ]
            ],
            [portable, [memcpy, dptr, sptr, cnt]]
        ],
        [
            'if',
            ['u>=', cnt, 8],
            [
                'let',
                [[t1, i64, ['-', cnt, 8]]],
                [store, i64, dptr, 0, [load, i64, sptr, 0]],
                [store, i64, dptr, t1, [load, i64, sptr, t1]]
            ],
            [
                'if',
                ['u>=', cnt, 4],
                [
                    'let',
                    [[t1, i64, ['-', cnt, 4]]],
                    [store, i32, dptr, 0, [load, i32, sptr, 0]],
                    [store, i32, dptr, t1, [load, i32, sptr, t1]]
                ],
                [
                    'if',
                    ['u>=', cnt, 2],
                    [
                        'let',
                        [[t1, i64, ['-', cnt, 2]]],
                        [store, i16, dptr, 0, [load, i16, sptr, 0]],
                        [store, i16, dptr, t1, [load, i16, sptr, t1]]
                    ],
                    [store, i8, dptr, 0, [load, i8, sptr, 0]]
                ]
            ]
        ]
    ]], [ret, ['i64->val', dw]]]]]].

%% Wave 1 fd/media/u8-vec AIR routine bundle part 7.
% local
xa_air_rt_w1f_part_07() ->
    [
        [
            routine,
            "rt_w1f_u8_fill",
            [[dst, val], [off_v, val], [cnt_v, val], [byte_v, val], [affine, i64]],
            '->',
            [val],
            [
                'let',
                [[dw, i64, ['val->i64', dst]]],
                ['if', ['!=', ['and', dw, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", dw]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', dw], -5], 248], 248],
                    [tailcall, "rt_w1d_err_not_u8v_val", dw]
                ],
                [
                    'if',
                    ['!=', ['and', ['or', ['val->i64', off_v], ['val->i64', cnt_v]], 7], 0],
                    [tailcall, "rt_prim_oob_val"]
                ],
                [
                    'let',
                    [['$x1', 37, [[off, off_v], [cnt, cnt_v]]], [dlen, i64, [load, i64, ['i64->ptr', dw], 3]]],
                    ['if', ['or', ['u>', off, dlen], ['u>', cnt, ['-', dlen, off]]], [tailcall, "rt_prim_oob_val"]],
                    ['if', ['!=', ['and', ['val->i64', byte_v], 7], 0], [tailcall, "rt_w1d_err_not_num_val"]],
                    ['if', ['==', cnt, 0], [ret, dst]],
                    [
                        'let',
                        [
                            [bv, i8, [trunc, i8, [sar, ['val->i64', byte_v], 3]]],
                            [sb, i64, ['tc-load', sandbox]],
                            [obj, i64, 0]
                        ],
                        [
                            'if',
                            [
                                'and',
                                ['!=', affine, 0],
                                ['!=', sb, 2],
                                ['==', [call, "rt_w1d_vec_writable", ['-', ['val->i64', dst], 5]], 1]
                            ],
                            ['set!', obj, ['-', ['val->i64', dst], 5]],
                            [
                                'let',
                                [[total, i64, ['and', ['+', dlen, 23], -8]]],
                                [
                                    'if',
                                    ['==', sb, 2],
                                    ['call-void', "rt_w1d_sb_charge", ['+', 1, ['+', [shr, total, 6], [shr, cnt, 6]]]]
                                ],
                                ['set!', obj, [call, "rt_alloc", total]],
                                [
                                    'let',
                                    [[dsrc, i64, ['-', ['val->i64', dst], 5]]],
                                    [memcpy, ['i64->ptr', ['+', obj, 8]], ['i64->ptr', ['+', dsrc, 8]], ['-', total, 8]],
                                    [store, i64, ['i64->ptr', obj], 0, ['or', [shl, total, 8], 248]]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[dp, i64, ['+', ['+', obj, 16], off]], [res, val, ['i64->val', ['or', obj, 5]]]],
                            [
                                'if',
                                ['u>', cnt, 128],
                                [tailcall, "rt_w1f_u8_fill_avx_ret", res, dp, [zext, i64, bv], cnt],
                                [tailcall, "rt_w1f_u8_fill_short", res, dp, [zext, i64, bv], cnt]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_u8_vec_fill",
            [[dst, val], [off, val], [cnt, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_w1f_u8_fill", dst, off, cnt, b, 0]
        ],
        [
            routine,
            "rt_fbip_u8_vec_fill",
            [[dst, val], [off_v, val], [cnt_v, val], [byte_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [['$x1', 44, [[dw, dst], [wo, off_v], [wc, cnt_v], [wb, byte_v]]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', dw, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', dw], -5], 248], 248],
                        ['!=', ['and', ['or', ['or', wo, wc], wb], 7], 0]
                    ],
                    [tailcall, "rt_w1f_u8_fill", dst, off_v, cnt_v, byte_v, 1]
                ],
                [
                    'let',
                    [[off, i64, [sar, wo, 3]], [cnt, i64, [sar, wc, 3]], [dlen, i64, [load, i64, ['i64->ptr', dw], 3]]],
                    [
                        'if',
                        ['or', ['u>', off, dlen], ['u>', cnt, ['-', dlen, off]]],
                        [tailcall, "rt_w1f_u8_fill", dst, off_v, cnt_v, byte_v, 1]
                    ],
                    ['if', ['==', cnt, 0], [ret, dst]],
                    [
                        'let',
                        [[obj0, i64, ['-', dw, 5]]],
                        [
                            'if',
                            [
                                'or',
                                ['==', ['tc-load', sandbox], 2],
                                ['u<', obj0, ['tc-load', 'nursery-start']],
                                ['u<', obj0, ['tc-load', 'arena-base']],
                                ['u>=', obj0, ['tc-load', 'nursery-end']]
                            ],
                            [tailcall, "rt_w1f_u8_fill", dst, off_v, cnt_v, byte_v, 1]
                        ]
                    ],
                    [
                        'let',
                        [[dp, i64, ['+', ['+', dw, 11], off]], [bv, i64, ['and', [sar, wb, 3], 255]]],
                        [
                            'if',
                            ['u>', cnt, 128],
                            [tailcall, "rt_w1f_u8_fill_avx_ret", dst, dp, bv, cnt],
                            [tailcall, "rt_w1f_u8_fill_short", dst, dp, bv, cnt]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1f_u8_eq_range_sb",
            [[a, val], [aoff, i64], [b, val], [boff, i64], [cnt, i64]],
            '->',
            [val],
            ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, cnt, 6]]],
            ['if', ['==', cnt, 0], [ret, ['$alien:sym:true']]],
            [
                'let',
                [[aw, i64, ['val->i64', a]], [bw, i64, ['val->i64', b]]],
                ['if', ['and', ['==', aw, bw], ['==', aoff, boff]], [ret, ['$alien:sym:true']]],
                [tailcall, "rt_w1d_eq_bytes_val", ['+', ['+', aw, 11], aoff], cnt, ['+', ['+', bw, 11], boff], cnt]
            ]
        ],
        [
            routine,
            "rt_b_u8_vec_eq_range",
            [[a, val], [aoff_v, val], [b, val], [boff_v, val], [cnt_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[aw, i64, ['val->i64', a]], [bw, i64, ['val->i64', b]]],
                [
                    'if',
                    ['!=', ['or', ['and', aw, 7], [shl, ['and', bw, 7], 3]], 45],
                    [
                        'if',
                        ['or', ['!=', ['and', aw, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', aw], -5], 248], 248]],
                        [tailcall, "rt_w1d_err_not_u8v_val", aw],
                        [tailcall, "rt_w1d_err_not_u8v_val", bw]
                    ]
                ],
                [
                    'if',
                    [
                        '!=',
                        [
                            'or',
                            ['and', [load, i64, ['i64->ptr', aw], -5], 248],
                            [shl, ['and', [load, i64, ['i64->ptr', bw], -5], 248], 8]
                        ],
                        63736
                    ],
                    [
                        tailcall,
                        "rt_w1d_err_not_u8v_val",
                        ['if', ['!=', ['and', [load, i64, ['i64->ptr', aw], -5], 248], 248], aw, bw]
                    ]
                ],
                [
                    'if',
                    [
                        '!=',
                        ['and', ['or', ['val->i64', aoff_v], ['or', ['val->i64', boff_v], ['val->i64', cnt_v]]], 7],
                        0
                    ],
                    [tailcall, "rt_prim_oob_val"]
                ],
                [
                    'let',
                    [
                        ['$x1', 37, [[aoff, aoff_v], [boff, boff_v], [cnt, cnt_v]]],
                        [alen, i64, [load, i64, ['i64->ptr', aw], 3]],
                        [blen, i64, [load, i64, ['i64->ptr', bw], 3]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['u>', aoff, alen],
                            ['u>', boff, blen],
                            ['u>', cnt, ['-', alen, aoff]],
                            ['u>', cnt, ['-', blen, boff]]
                        ],
                        [tailcall, "rt_prim_oob_val"]
                    ],
                    ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w1f_u8_eq_range_sb", a, aoff, b, boff, cnt]],
                    ['if', ['==', cnt, 0], [ret, ['$alien:sym:true']]],
                    ['if', ['and', ['==', aw, bw], ['==', aoff, boff]], [ret, ['$alien:sym:true']]],
                    [
                        'let',
                        [[pa, i64, ['+', ['+', aw, 11], aoff]], [pb, i64, ['+', ['+', bw, 11], boff]]],
                        [
                            impl,
                            [
                                'x86-64',
                                [
                                    'if',
                                    ['and', ['>=', cnt, 64], ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]],
                                    [tailcall, "rt_w1x_eq_bytes_avx_val", ['i64->ptr', pa], ['i64->ptr', pb], cnt]
                                ],
                                [tailcall, "rt_w1d_eq_bytes_val", pa, cnt, pb, cnt]
                            ],
                            [portable, [tailcall, "rt_w1d_eq_bytes_val", pa, cnt, pb, cnt]]
                        ]
                    ]
                ]
            ]
        ],
        [routine, "rt_w1f_clone_u8v", 12, dlen, 248],
        [routine, "rt_w1f_clone_i32v", 12, [shl, dlen, 2], 184],
        [
            routine,
            "rt_w1f_u8_byte_op_sw",
            [[op, i64], [dp, i64], [ap, i64], [bp, i64], [cnt, i64], [bwd, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [i, i64, ['if', ['!=', bwd, 0], ['-', cnt, 1], 0]],
                    [step, i64, ['if', ['!=', bwd, 0], -1, 1]],
                    ['rem', i64, cnt]
                ],
                [
                    while,
                    ['>', 'rem', 0],
                    [
                        'let*',
                        [
                            [x, i64, [zext, i64, [load, i8, ['i64->ptr', ap], i]]],
                            [y, i64, [zext, i64, [load, i8, ['i64->ptr', bp], i]]],
                            [
                                r,
                                i64,
                                [
                                    'if',
                                    ['==', op, 0],
                                    ['+', x, y],
                                    [
                                        'if',
                                        ['==', op, 1],
                                        ['-', x, y],
                                        [
                                            'if',
                                            ['==', op, 2],
                                            [shr, ['+', x, y], 1],
                                            [
                                                'if',
                                                ['==', op, 3],
                                                ['if', ['>=', x, y], ['-', x, y], ['-', y, x]],
                                                ['if', ['==', op, 4], ['if', ['<', x, y], x, y], ['if', ['>', x, y], x, y]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [store, i8, ['i64->ptr', dp], i, [trunc, i8, r]]
                    ],
                    ['set!', i, ['+', i, step]],
                    ['set!', 'rem', ['-', 'rem', 1]]
                ]
            ]
        ]
    ].

%% Wave 1 fd/media/u8-vec AIR routine bundle part 8.
% local
xa_air_rt_w1f_part_08() ->
    [[
        routine,
        "rt_w1f_u8_byte_op",
        [
            [op_v, val],
            [dst, val],
            [doff_v, val],
            [a, val],
            [aoff_v, val],
            [b, val],
            [boff_v, val],
            [cnt_v, val],
            [affine, i64]
        ],
        '->',
        [val],
        [
            'let',
            [['$x1', 44, [[dw, dst], [aw, a], [bw, b]]]],
            [
                'if',
                ['or', ['!=', ['and', dw, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', dw], -5], 248], 248]],
                [tailcall, "rt_w1d_err_not_u8v_val", dw]
            ],
            [
                'let',
                [[atg, i64, ['and', aw, 7]], [btg, i64, ['and', bw, 7]]],
                [
                    'if',
                    [
                        'and',
                        ['!=', atg, 2],
                        ['or', ['!=', atg, 5], ['!=', ['and', [load, i64, ['i64->ptr', aw], -5], 248], 248]]
                    ],
                    [tailcall, "rt_err_type_val"]
                ],
                [
                    'if',
                    [
                        'and',
                        ['!=', btg, 2],
                        ['or', ['!=', btg, 5], ['!=', ['and', [load, i64, ['i64->ptr', bw], -5], 248], 248]]
                    ],
                    [tailcall, "rt_err_type_val"]
                ],
                ['if', ['!=', ['and', ['val->i64', op_v], 7], 0], [tailcall, "rt_w1d_err_not_num_val"]],
                [
                    'if',
                    [
                        '!=',
                        [
                            'and',
                            [
                                'or',
                                ['val->i64', doff_v],
                                ['or', ['val->i64', aoff_v], ['or', ['val->i64', boff_v], ['val->i64', cnt_v]]]
                            ],
                            7
                        ],
                        0
                    ],
                    [tailcall, "rt_prim_oob_val"]
                ],
                [
                    'let*',
                    [
                        ['$x1', 37, [[op, op_v], [doff, doff_v], [aoff, aoff_v], [boff, boff_v], [cnt, cnt_v]]],
                        [dlen, i64, [load, i64, ['i64->ptr', dw], 3]],
                        [
                            alen,
                            i64,
                            ['if', ['==', atg, 2], [load, i64, ['i64->ptr', aw], 6], [load, i64, ['i64->ptr', aw], 3]]
                        ],
                        [
                            blen,
                            i64,
                            ['if', ['==', btg, 2], [load, i64, ['i64->ptr', bw], 6], [load, i64, ['i64->ptr', bw], 3]]
                        ],
                        [sb, i64, ['tc-load', sandbox]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['u>', op, 5],
                            ['u>', doff, dlen],
                            ['u>', aoff, alen],
                            ['u>', boff, blen],
                            ['u>', cnt, ['-', dlen, doff]],
                            ['u>', cnt, ['-', alen, aoff]],
                            ['u>', cnt, ['-', blen, boff]]
                        ],
                        [tailcall, "rt_prim_oob_val"]
                    ],
                    ['if', ['==', cnt, 0], [ret, dst]],
                    ['if', ['==', sb, 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, cnt, 6]]]],
                    [
                        'let*',
                        [
                            [
                                bwd_a,
                                i64,
                                ['if', ['and', ['==', dw, aw], ['u<', aoff, doff], ['u<', ['-', doff, aoff], cnt]], 1, 0]
                            ],
                            [
                                fwd_a,
                                i64,
                                ['if', ['and', ['==', dw, aw], ['u<', doff, aoff], ['u<', ['-', aoff, doff], cnt]], 1, 0]
                            ],
                            [
                                bwd_b,
                                i64,
                                ['if', ['and', ['==', dw, bw], ['u<', boff, doff], ['u<', ['-', doff, boff], cnt]], 1, 0]
                            ],
                            [
                                fwd_b,
                                i64,
                                ['if', ['and', ['==', dw, bw], ['u<', doff, boff], ['u<', ['-', boff, doff], cnt]], 1, 0]
                            ],
                            [any_bwd, i64, ['or', bwd_a, bwd_b]],
                            [any_fwd, i64, ['or', fwd_a, fwd_b]],
                            [conflict, i64, ['and', any_bwd, any_fwd]],
                            [
                                in_p,
                                i64,
                                [
                                    'if',
                                    [
                                        'and',
                                        ['!=', affine, 0],
                                        ['!=', sb, 2],
                                        ['==', conflict, 0],
                                        ['==', [call, "rt_w1d_vec_writable", ['-', dw, 5]], 1]
                                    ],
                                    1,
                                    0
                                ]
                            ],
                            [out, val, ['if', ['!=', in_p, 0], dst, [call, "rt_w1f_clone_u8v", dst, dlen, sb]]],
                            [dp, i64, ['+', ['+', ['val->i64', out], 11], doff]],
                            [ap, i64, ['+', ['+', ['val->i64', a], ['if', ['==', atg, 2], 14, 11]], aoff]],
                            [bp, i64, ['+', ['+', ['val->i64', b], ['if', ['==', btg, 2], 14, 11]], boff]]
                        ],
                        [
                            'if',
                            ['and', ['!=', in_p, 0], ['!=', any_bwd, 0]],
                            [progn, ['call-void', "rt_w1f_u8_byte_op_sw", op, dp, ap, bp, cnt, 1], [ret, out]]
                        ],
                        [
                            'let',
                            [[done, i64, 0]],
                            [
                                impl,
                                [
                                    wasm32,
                                    [
                                        'if',
                                        ['and', ['>=', cnt, 16], ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 1], 0]],
                                        [progn, ['set!', done, ['and', cnt, -16]], [call, "rt_r4_byte_op_hw", op, dp, ap, bp, done, 1]]
                                    ]
                                ],
                                [windows, [progn]],
                                [
                                    aarch64,
                                    [
                                        'if',
                                        ['and', ['>=', cnt, 16], ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 4], 0]],
                                        [progn, ['set!', done, ['and', cnt, -16]], [call, "rt_r4_byte_op_hw", op, dp, ap, bp, done, 1]]
                                    ]
                                ],
                                [
                                    portable,
                                    [
                                        'if',
                                        ['>=', cnt, 16],
                                        [
                                            'let',
                                            [[fl, i64, [call, "rt_w1f_media_hw_flags"]]],
                                            [
                                                'if',
                                                ['and', ['!=', ['and', fl, 4], 0], ['>=', cnt, 32]],
                                                [progn, ['set!', done, ['and', cnt, -32]], [call, "rt_r4_byte_op_hw", op, dp, ap, bp, done, 2]],
                                                [
                                                    'if',
                                                    ['!=', ['and', fl, 8], 0],
                                                    [progn, ['set!', done, ['and', cnt, -16]], [call, "rt_r4_byte_op_hw", op, dp, ap, bp, done, 1]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['<', done, cnt],
                                [
                                    'call-void',
                                    "rt_w1f_u8_byte_op_sw",
                                    op,
                                    ['+', dp, done],
                                    ['+', ap, done],
                                    ['+', bp, done],
                                    ['-', cnt, done],
                                    0
                                ]
                            ],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ]
    ], [
        routine,
        "rt_w1f_u8_lut256",
        [[dst, val], [doff_v, val], [src, val], [soff_v, val], [lut, val], [cnt_v, val], [affine, i64]],
        '->',
        [val],
        [
            'let',
            [['$x1', 44, [[dw, dst], [sw, src], [lw, lut]]]],
            ['$x1', 22, [[dw], [sw], [lw]]],
            [
                'if',
                [
                    '!=',
                    ['and', ['or', ['val->i64', doff_v], ['or', ['val->i64', soff_v], ['val->i64', cnt_v]]], 7],
                    0
                ],
                [tailcall, "rt_prim_oob_val"]
            ],
            [
                'let*',
                [
                    ['$x1', 37, [[doff, doff_v], [soff, soff_v], [cnt, cnt_v]]],
                    ['$x1', 36, [[dlen, dw, 3], [slen, sw, 3], [llen, lw, 3]]],
                    [sb, i64, ['tc-load', sandbox]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['u<', llen, 256],
                        ['u>', doff, dlen],
                        ['u>', soff, slen],
                        ['u>', cnt, ['-', dlen, doff]],
                        ['u>', cnt, ['-', slen, soff]]
                    ],
                    [tailcall, "rt_prim_oob_val"]
                ],
                ['if', ['==', cnt, 0], [ret, dst]],
                ['if', ['==', sb, 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, cnt, 6]]]],
                [
                    'let*',
                    [
                        [ov_lut, i64, ['if', ['and', ['==', dw, lw], ['u<', doff, 256]], 1, 0]],
                        [
                            ov_src,
                            i64,
                            ['if', ['and', ['==', dw, sw], ['u<', soff, doff], ['u<', ['-', doff, soff], cnt]], 1, 0]
                        ],
                        [
                            in_p,
                            i64,
                            [
                                'if',
                                [
                                    'and',
                                    ['!=', affine, 0],
                                    ['!=', sb, 2],
                                    ['==', ov_lut, 0],
                                    ['==', ov_src, 0],
                                    ['==', [call, "rt_w1d_vec_writable", ['-', dw, 5]], 1]
                                ],
                                1,
                                0
                            ]
                        ],
                        [out, val, ['if', ['!=', in_p, 0], dst, [call, "rt_w1f_clone_u8v", dst, dlen, sb]]],
                        [dp, i64, ['+', ['+', ['val->i64', out], 11], doff]],
                        [sp, i64, ['+', ['+', ['val->i64', src], 11], soff]],
                        [lp, i64, ['+', ['val->i64', lut], 11]],
                        [i, i64, 0],
                        [lim8, i64, ['and', cnt, -8]]
                    ],
                    [
                        while,
                        ['<', i, lim8],
                        [
                            'let',
                            [
                                [sptr, ptr, ['i64->ptr', ['+', sp, i]]],
                                [dptr, ptr, ['i64->ptr', ['+', dp, i]]],
                                [lptr, ptr, ['i64->ptr', lp]]
                            ],
                            ['$x1', 21, [[0], [1], [2], [3], [4], [5], [6], [7]]]
                        ],
                        ['set!', i, ['+', i, 8]]
                    ],
                    [
                        while,
                        ['<', i, cnt],
                        [
                            store,
                            i8,
                            ['i64->ptr', dp],
                            i,
                            [load, i8, ['i64->ptr', lp], [zext, i64, [load, i8, ['i64->ptr', sp], i]]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, out]
                ]
            ]
        ]
    ], [
        routine,
        "rt_w1f_u8_swizzle4_sw",
        [[dp, i64], [sp, i64], [perm, i64], [cnt, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [
                [s0, i64, ['and', perm, 7]],
                [s1, i64, ['and', [shr, perm, 3], 7]],
                [s2, i64, ['and', [shr, perm, 6], 7]],
                [s3, i64, ['and', [shr, perm, 9], 7]],
                [i, i64, 0]
            ],
            [
                while,
                ['<', i, cnt],
                [
                    'let*',
                    [
                        [off, i64, [shl, i, 2]],
                        [sptr, ptr, ['i64->ptr', ['+', sp, off]]],
                        [dptr, ptr, ['i64->ptr', ['+', dp, off]]],
                        ['$x1', 40, [[b0, s0], [b1, s1], [b2, s2], [b3, s3]]]
                    ],
                    [store, i8, dptr, 0, b0],
                    [store, i8, dptr, 1, b1],
                    [store, i8, dptr, 2, b2],
                    [store, i8, dptr, 3, b3]
                ],
                ['set!', i, ['+', i, 1]]
            ]
        ]
    ], [
        routine,
        "rt_w1f_u8_swizzle4",
        [[dst, val], [doff_v, val], [src, val], [soff_v, val], [perm_v, val], [cnt_v, val], [affine, i64]],
        '->',
        [val],
        [
            'let',
            [[dw, i64, ['val->i64', dst]], [sw, i64, ['val->i64', src]]],
            ['$x1', 22, [[dw], [sw]]],
            ['if', ['!=', ['and', ['val->i64', perm_v], 7], 0], [tailcall, "rt_w1d_err_not_num_val"]],
            [
                'if',
                [
                    '!=',
                    ['and', ['or', ['val->i64', doff_v], ['or', ['val->i64', soff_v], ['val->i64', cnt_v]]], 7],
                    0
                ],
                [tailcall, "rt_prim_oob_val"]
            ],
            [
                'let*',
                [
                    ['$x1', 37, [[doff, doff_v], [soff, soff_v], [perm, perm_v], [cnt, cnt_v]]],
                    [dlen, i64, [load, i64, ['i64->ptr', dw], 3]],
                    [slen, i64, [load, i64, ['i64->ptr', sw], 3]],
                    [sb, i64, ['tc-load', sandbox]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', [shr, perm, 12], 0],
                        ['u>', ['and', perm, 7], 5],
                        ['u>', ['and', [shr, perm, 3], 7], 5],
                        ['u>', ['and', [shr, perm, 6], 7], 5],
                        ['u>', ['and', [shr, perm, 9], 7], 5],
                        ['u>', doff, dlen],
                        ['u>', soff, slen],
                        ['u>', cnt, [shr, ['-', dlen, doff], 2]],
                        ['u>', cnt, [shr, ['-', slen, soff], 2]]
                    ],
                    [tailcall, "rt_prim_oob_val"]
                ],
                ['if', ['==', cnt, 0], [ret, dst]],
                ['if', ['==', sb, 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, [shl, cnt, 2], 6]]]],
                [
                    'let*',
                    [
                        [nb, i64, [shl, cnt, 2]],
                        [
                            ov,
                            i64,
                            [
                                'if',
                                [
                                    'and',
                                    ['==', dw, sw],
                                    ['!=', doff, soff],
                                    ['if', ['u<', doff, soff], ['u<', ['-', soff, doff], nb], ['u<', ['-', doff, soff], nb]]
                                ],
                                1,
                                0
                            ]
                        ],
                        [
                            in_p,
                            i64,
                            [
                                'if',
                                [
                                    'and',
                                    ['!=', affine, 0],
                                    ['!=', sb, 2],
                                    ['==', ov, 0],
                                    ['==', [call, "rt_w1d_vec_writable", ['-', dw, 5]], 1]
                                ],
                                1,
                                0
                            ]
                        ],
                        [out, val, ['if', ['!=', in_p, 0], dst, [call, "rt_w1f_clone_u8v", dst, dlen, sb]]],
                        [dp, i64, ['+', ['+', ['val->i64', out], 11], doff]],
                        [sp, i64, ['+', ['+', ['val->i64', src], 11], soff]],
                        [done, i64, 0]
                    ],
                    [
                        impl,
                        [
                            wasm32,
                            [
                                'if',
                                ['and', ['>=', cnt, 4], ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 1], 0]],
                                [progn, ['set!', done, ['and', cnt, -4]], [call, "rt_r4_swizzle4_hw", dp, sp, perm, done, 1]]
                            ]
                        ],
                        [windows, [progn]],
                        [
                            aarch64,
                            [
                                'if',
                                ['and', ['>=', cnt, 4], ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 4], 0]],
                                [progn, ['set!', done, ['and', cnt, -4]], [call, "rt_r4_swizzle4_hw", dp, sp, perm, done, 1]]
                            ]
                        ],
                        [
                            portable,
                            [
                                'if',
                                ['>=', cnt, 4],
                                [
                                    'let',
                                    [[fl, i64, [call, "rt_w1f_media_hw_flags"]]],
                                    [
                                        'if',
                                        ['and', ['!=', ['and', fl, 4], 0], ['>=', cnt, 8]],
                                        [progn, ['set!', done, ['and', cnt, -8]], [call, "rt_r4_swizzle4_hw", dp, sp, perm, done, 2]],
                                        [
                                            'if',
                                            ['!=', ['and', fl, 8], 0],
                                            [progn, ['set!', done, ['and', cnt, -4]], [call, "rt_r4_swizzle4_hw", dp, sp, perm, done, 1]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['<', done, cnt],
                        [
                            'call-void',
                            "rt_w1f_u8_swizzle4_sw",
                            ['+', dp, [shl, done, 2]],
                            ['+', sp, [shl, done, 2]],
                            perm,
                            ['-', cnt, done]
                        ]
                    ],
                    [ret, out]
                ]
            ]
        ]
    ]].

%% Wave 1 fd/media/u8-vec AIR routine bundle part 9.
% local
xa_air_rt_w1f_part_09() ->
    [
        [
            routine,
            "rt_mut_bytes_swizzle4",
            [[dst, val], [doff_v, val], [src, val], [soff_v, val], [perm_v, val], [cnt_v, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['!=', ['and', ['val->i64', perm_v], 7], 0], [tailcall, "rt_w1d_err_not_num_val"]],
            [
                'if',
                [
                    '!=',
                    ['and', ['or', ['val->i64', doff_v], ['or', ['val->i64', soff_v], ['val->i64', cnt_v]]], 7],
                    0
                ],
                [tailcall, "rt_prim_oob_val"]
            ],
            [
                'let-mv',
                [[dbase, i64], [dlen, i64]],
                [call, "rt_mut_bytes_resolve", dst],
                [
                    'let-mv',
                    [[sbase, i64], [slen, i64]],
                    [call, "rt_mut_bytes_src_resolve", src],
                    [
                        'let*',
                        [
                            ['$x1', 37, [[doff, doff_v], [soff, soff_v], [perm, perm_v], [cnt, cnt_v]]],
                            [nb, i64, [shl, cnt, 2]],
                            [dp, i64, ['+', dbase, doff]],
                            [sp, i64, ['+', sbase, soff]]
                        ],
                        [
                            'if',
                            [
                                'or',
                                ['!=', [shr, perm, 12], 0],
                                ['u>', ['and', perm, 7], 5],
                                ['u>', ['and', [shr, perm, 3], 7], 5],
                                ['u>', ['and', [shr, perm, 6], 7], 5],
                                ['u>', ['and', [shr, perm, 9], 7], 5],
                                ['u>', doff, dlen],
                                ['u>', soff, slen],
                                ['u>', cnt, [shr, ['-', dlen, doff], 2]],
                                ['u>', cnt, [shr, ['-', slen, soff], 2]],
                                [
                                    'and',
                                    ['!=', dp, sp],
                                    ['if', ['u<', dp, sp], ['u<', ['-', sp, dp], nb], ['u<', ['-', dp, sp], nb]]
                                ]
                            ],
                            [tailcall, "rt_prim_oob_val"]
                        ],
                        ['if', ['==', cnt, 0], [ret, dst]],
                        [
                            'let',
                            [[done, i64, 0]],
                            [
                                impl,
                                [
                                    wasm32,
                                    [
                                        'if',
                                        ['and', ['>=', cnt, 4], ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 1], 0]],
                                        [progn, ['set!', done, ['and', cnt, -4]], [call, "rt_r4_swizzle4_hw", dp, sp, perm, done, 1]]
                                    ]
                                ],
                                [windows, [progn]],
                                [
                                    aarch64,
                                    [
                                        'if',
                                        ['and', ['>=', cnt, 4], ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 4], 0]],
                                        [progn, ['set!', done, ['and', cnt, -4]], [call, "rt_r4_swizzle4_hw", dp, sp, perm, done, 1]]
                                    ]
                                ],
                                [
                                    portable,
                                    [
                                        'let',
                                        [[fl, i64, [call, "rt_w1f_media_hw_flags"]]],
                                        [
                                            'if',
                                            ['and', ['>=', cnt, 8], ['!=', ['and', fl, 4], 0]],
                                            [progn, ['set!', done, ['and', cnt, -8]], [call, "rt_r4_swizzle4_hw", dp, sp, perm, done, 2]],
                                            [
                                                'if',
                                                ['and', ['>=', cnt, 4], ['!=', ['and', fl, 8], 0]],
                                                [progn, ['set!', done, ['and', cnt, -4]], [call, "rt_r4_swizzle4_hw", dp, sp, perm, done, 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['<', done, cnt],
                                [
                                    'call-void',
                                    "rt_w1f_u8_swizzle4_sw",
                                    ['+', dp, [shl, done, 2]],
                                    ['+', sp, [shl, done, 2]],
                                    perm,
                                    ['-', cnt, done]
                                ]
                            ],
                            [ret, dst]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_mut_bytes_vp8_fancy_strip",
            [
                [dst, val],
                [dbase, i64],
                [dlen, i64],
                [doff, i64],
                [rbase, i64],
                [rlen, i64],
                [roff, i64],
                [pbase, i64],
                [plen, i64],
                [poff, i64],
                [rb, i64]
            ],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [slot, i64, ['and', roff, 255]],
                    [rend, i64, ['and', [shr, roff, 8], 255]],
                    [hnext, i64, ['and', [shr, roff, 16], 1]],
                    [htop, i64, ['and', [shr, roff, 17], 1]],
                    [nf, i64, ['and', [shr, roff, 18], 1]],
                    [yst, i64, [shr, roff, 24]],
                    [uvst, i64, poff]
                ],
                [
                    'if',
                    [
                        'or',
                        ['<', roff, 0],
                        ['<', rb, 1],
                        ['>', rb, 16384],
                        ['<', yst, rb],
                        ['>', yst, 32768],
                        ['<', uvst, [shr, ['+', rb, 1], 1]],
                        ['>', uvst, 16384],
                        ['<', slot, 0],
                        ['>', slot, 1],
                        ['<', rend, 1],
                        ['>', rend, 16],
                        ['u>', doff, dlen]
                    ],
                    [tailcall, "rt_prim_oob_val"]
                ],
                [
                    'let*',
                    [
                        [dreq, i64, ['*', rend, [shl, rb, 2]]],
                        [rreq, i64, ['*', ['+', [shl, slot, 4], rend], yst]],
                        [preq, i64, ['*', 20, uvst]],
                        [dp_b, i64, ['+', dbase, doff]],
                        [yp_b, i64, ['+', rbase, ['*', [shl, slot, 4], yst]]],
                        [uv_b, i64, pbase]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['u>', dreq, ['-', dlen, doff]],
                            ['u>', rreq, rlen],
                            ['u>', preq, plen],
                            ['if', ['u<', dp_b, rbase], ['u<', ['-', rbase, dp_b], dreq], ['u<', ['-', dp_b, rbase], rreq]],
                            ['if', ['u<', dp_b, uv_b], ['u<', ['-', uv_b, dp_b], dreq], ['u<', ['-', dp_b, uv_b], preq]]
                        ],
                        [tailcall, "rt_prim_oob_val"]
                    ],
                    [
                        'let',
                        [[v_off, i64, ['*', 10, uvst]], [use_avx, i64, 0], [r, i64, 0]],
                        ['$x0', 33, use_avx],
                        [
                            while,
                            ['<', r, rend],
                            [
                                'let*',
                                [
                                    [dp_r, i64, ['+', dp_b, ['*', r, [shl, rb, 2]]]],
                                    [yp_r, i64, ['+', yp_b, ['*', r, yst]]],
                                    [u0p, i64, ['+', uv_b, ['*', ['+', 1, [shr, r, 1]], uvst]]],
                                    [
                                        dmode,
                                        i64,
                                        [
                                            'if',
                                            ['!=', nf, 0],
                                            3,
                                            [
                                                'if',
                                                ['==', ['and', r, 1], 0],
                                                ['if', ['or', ['>', r, 0], ['!=', htop, 0]], 2, 0],
                                                ['if', ['or', ['<', ['+', r, 1], rend], ['!=', hnext, 0]], 1, 0]
                                            ]
                                        ]
                                    ],
                                    [
                                        u1p,
                                        i64,
                                        ['if', ['==', dmode, 1], ['+', u0p, uvst], ['if', ['==', dmode, 2], ['-', u0p, uvst], u0p]]
                                    ],
                                    [v0p, i64, ['+', u0p, v_off]],
                                    [v1p, i64, ['+', u1p, v_off]],
                                    [done, i64, 0]
                                ],
                                [
                                    'if',
                                    ['==', use_avx, 1],
                                    [
                                        '$x0',
                                        34,
                                        ['or', 10, ['or', [shl, 15, 4], ['or', 512, ['or', [shl, dmode, 12], [shl, uvst, 16]]]]],
                                        u0p,
                                        rb
                                    ]
                                ],
                                [
                                    'if',
                                    ['>', done, 0],
                                    [
                                        'let',
                                        [[d2, i64, ['if', ['>', ['+', done, 2], rb], ['-', rb, 2], done]]],
                                        ['call-void', "rt_w1r5_vp8_fancy_dir_sw", dp_r, yp_r, u0p, u1p, v0p, v1p, rb, 0, 2, nf],
                                        [
                                            'if',
                                            ['<', ['+', d2, 2], rb],
                                            ['call-void', "rt_w1r5_vp8_fancy_dir_sw", dp_r, yp_r, u0p, u1p, v0p, v1p, rb, ['+', d2, 2], rb, nf]
                                        ]
                                    ],
                                    ['call-void', "rt_w1r5_vp8_fancy_dir_sw", dp_r, yp_r, u0p, u1p, v0p, v1p, rb, 0, rb, nf]
                                ]
                            ],
                            ['set!', r, ['+', r, 1]]
                        ],
                        [ret, dst]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_mut_bytes_color_strip420",
            [
                [dst, val],
                [dbase, i64],
                [dlen, i64],
                [doff, i64],
                [rbase, i64],
                [rlen, i64],
                [roff, i64],
                [pbase, i64],
                [plen, i64],
                [poff, i64],
                [rb, i64]
            ],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [r0, i64, ['and', roff, 255]],
                    [r1, i64, ['and', [shr, roff, 8], 255]],
                    [hprev, i64, ['and', [shr, roff, 16], 1]],
                    [pw_s, i64, [shr, roff, 24]],
                    [cw_s, i64, poff],
                    [nr, i64, ['-', r1, r0]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['<', roff, 0],
                        ['<', rb, 1],
                        ['>', rb, 65536],
                        ['<', pw_s, rb],
                        ['>', pw_s, 65536],
                        ['<', cw_s, [shr, ['+', rb, 1], 1]],
                        ['>', cw_s, 32768],
                        ['<', r0, 0],
                        ['>', r1, 16],
                        ['<', nr, 0],
                        ['u>', doff, dlen]
                    ],
                    [tailcall, "rt_prim_oob_val"]
                ],
                [
                    'let*',
                    [
                        [dreq, i64, ['*', nr, ['*', rb, 3]]],
                        [rreq, i64, ['+', [shl, pw_s, 4], [shl, cw_s, 4]]],
                        [preq, i64, ['+', pw_s, [shl, cw_s, 1]]],
                        [dp_b, i64, ['+', dbase, doff]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['u>', dreq, ['-', dlen, doff]],
                            ['u>', rreq, rlen],
                            ['and', ['!=', hprev, 0], ['u>', preq, plen]],
                            [
                                'and',
                                ['>', nr, 0],
                                ['if', ['u<', dp_b, rbase], ['u<', ['-', rbase, dp_b], dreq], ['u<', ['-', dp_b, rbase], rreq]]
                            ],
                            [
                                'and',
                                ['>', nr, 0],
                                ['!=', hprev, 0],
                                ['if', ['u<', dp_b, pbase], ['u<', ['-', pbase, dp_b], dreq], ['u<', ['-', dp_b, pbase], preq]]
                            ]
                        ],
                        [tailcall, "rt_prim_oob_val"]
                    ],
                    ['if', ['==', nr, 0], [ret, dst]],
                    [
                        'let',
                        [
                            [cb_b, i64, ['+', rbase, [shl, pw_s, 4]]],
                            [cr_b, i64, ['+', ['+', rbase, [shl, pw_s, 4]], [shl, cw_s, 3]]],
                            [use_avx, i64, 0],
                            [r, i64, r0]
                        ],
                        ['$x0', 33, use_avx],
                        [
                            while,
                            ['<', r, r1],
                            [
                                'let*',
                                [
                                    [dp_r, i64, ['+', dp_b, ['*', ['-', r, r0], ['*', rb, 3]]]],
                                    [yp_r, i64, ['+', rbase, ['*', r, pw_s]]],
                                    [cb0p, i64, ['+', cb_b, ['*', [shr, r, 1], cw_s]]],
                                    [cr0p, i64, ['+', cr_b, ['*', [shr, r, 1], cw_s]]],
                                    [is_r0p, i64, ['if', ['and', ['==', r, 0], ['!=', hprev, 0]], 1, 0]],
                                    [
                                        dmode,
                                        i64,
                                        [
                                            'if',
                                            ['!=', is_r0p, 0],
                                            3,
                                            ['if', ['==', ['and', r, 1], 0], ['if', ['>', r, 0], 2, 0], ['if', ['<', ['+', r, 1], r1], 1, 0]]
                                        ]
                                    ],
                                    [
                                        cb1p,
                                        i64,
                                        [
                                            'if',
                                            ['==', is_r0p, 1],
                                            ['+', pbase, pw_s],
                                            ['if', ['==', dmode, 1], ['+', cb0p, cw_s], ['if', ['==', dmode, 2], ['-', cb0p, cw_s], cb0p]]
                                        ]
                                    ],
                                    [
                                        cr1p,
                                        i64,
                                        [
                                            'if',
                                            ['==', is_r0p, 1],
                                            ['+', ['+', pbase, pw_s], cw_s],
                                            ['if', ['==', dmode, 1], ['+', cr0p, cw_s], ['if', ['==', dmode, 2], ['-', cr0p, cw_s], cr0p]]
                                        ]
                                    ],
                                    [done, i64, 0]
                                ],
                                [
                                    'if',
                                    ['and', ['==', use_avx, 1], ['<', dmode, 3]],
                                    [
                                        '$x0',
                                        34,
                                        ['or', 10, ['or', [shl, 11, 4], ['or', 512, ['or', [shl, dmode, 12], [shl, cw_s, 16]]]]],
                                        cb0p,
                                        rb
                                    ]
                                ],
                                [
                                    'if',
                                    ['>', done, 0],
                                    [
                                        'let',
                                        [[d2, i64, ['if', ['>', ['+', done, 2], rb], ['-', rb, 2], done]]],
                                        ['call-void', "rt_w1r5_color420_dir_sw", dp_r, yp_r, cb0p, cb1p, cr0p, cr1p, rb, 0, 2],
                                        [
                                            'if',
                                            ['<', ['+', d2, 2], rb],
                                            ['call-void', "rt_w1r5_color420_dir_sw", dp_r, yp_r, cb0p, cb1p, cr0p, cr1p, rb, ['+', d2, 2], rb]
                                        ]
                                    ],
                                    ['call-void', "rt_w1r5_color420_dir_sw", dp_r, yp_r, cb0p, cb1p, cr0p, cr1p, rb, 0, rb]
                                ]
                            ],
                            ['set!', r, ['+', r, 1]]
                        ],
                        [ret, dst]
                    ]
                ]
            ]
        ]
    ].

%% Wave 1 fd/media/u8-vec AIR routine bundle part 10.
% local
xa_air_rt_w1f_part_10() ->
    [
        [
            routine,
            "rt_mut_bytes_color_conv",
            10,
            [
                'let*',
                [
                    [
                        '$x1',
                        37,
                        [[flt, flt_v], [bpp, bpp_v], [doff, doff_v], [roff, roff_v], [poff, poff_v], [rb, rb_v]]
                    ]
                ],
                [
                    'if',
                    ['and', ['==', flt, 10], ['==', bpp, 11]],
                    [
                        tailcall,
                        "rt_mut_bytes_color_strip420",
                        dst,
                        dbase,
                        dlen,
                        doff,
                        rbase,
                        rlen,
                        roff,
                        pbase,
                        plen,
                        poff,
                        rb
                    ]
                ],
                [
                    'if',
                    ['and', ['==', flt, 10], ['==', bpp, 15]],
                    [
                        tailcall,
                        "rt_mut_bytes_vp8_fancy_strip",
                        dst,
                        dbase,
                        dlen,
                        doff,
                        rbase,
                        rlen,
                        roff,
                        pbase,
                        plen,
                        poff,
                        rb
                    ]
                ],
                [
                    'if',
                    ['or', ['<', rb, 0], ['u>', doff, dlen], ['u>', roff, rlen], ['u>', poff, plen]],
                    [tailcall, "rt_prim_oob_val"]
                ],
                [
                    'let',
                    [[dreq, i64, 0], [rreq, i64, 0], [preq, i64, 0]],
                    [
                        'if',
                        ['==', flt, 9],
                        [
                            progn,
                            ['if', ['and', ['!=', bpp, 3], ['!=', bpp, 4], ['!=', bpp, 5]], [tailcall, "rt_prim_oob_val"]],
                            [
                                'let',
                                [[db, i64, ['if', ['==', bpp, 3], 3, 4]]],
                                [
                                    'if',
                                    [
                                        'or',
                                        ['u>', rb, [udiv, ['-', dlen, doff], db]],
                                        ['u>', rb, ['-', rlen, roff]],
                                        ['u>', rb, [shr, ['-', plen, poff], 1]]
                                    ],
                                    [tailcall, "rt_prim_oob_val"]
                                ],
                                ['set!', dreq, ['*', rb, db]],
                                ['set!', rreq, rb],
                                ['set!', preq, [shl, rb, 1]]
                            ]
                        ],
                        [
                            'if',
                            ['==', flt, 10],
                            [
                                progn,
                                ['if', ['and', ['!=', bpp, 3], ['!=', bpp, 4], ['!=', bpp, 5]], [tailcall, "rt_prim_oob_val"]],
                                [
                                    'let',
                                    [[cw, i64, [shr, ['+', rb, 1], 1]], [db, i64, ['if', ['==', bpp, 3], 3, 4]]],
                                    [
                                        'if',
                                        [
                                            'or',
                                            ['u>', rb, [udiv, ['-', dlen, doff], db]],
                                            ['u>', rb, ['-', rlen, roff]],
                                            ['u>', cw, [shr, ['-', plen, poff], 2]]
                                        ],
                                        [tailcall, "rt_prim_oob_val"]
                                    ],
                                    ['set!', dreq, ['*', rb, db]],
                                    ['set!', rreq, rb],
                                    ['set!', preq, [shl, cw, 2]]
                                ]
                            ],
                            [
                                'if',
                                ['==', flt, 11],
                                [
                                    progn,
                                    ['if', ['!=', bpp, 3], [tailcall, "rt_prim_oob_val"]],
                                    [
                                        'let',
                                        [[w2, i64, [shr, rb, 1]]],
                                        [
                                            'if',
                                            [
                                                'or',
                                                ['u>', rb, [udiv, ['-', rlen, roff], 3]],
                                                ['u>', rb, [udiv, ['-', plen, poff], 3]],
                                                ['u>', ['+', [shl, rb, 1], [shl, w2, 1]], ['-', dlen, doff]]
                                            ],
                                            [tailcall, "rt_prim_oob_val"]
                                        ],
                                        ['set!', dreq, ['+', [shl, rb, 1], [shl, w2, 1]]],
                                        ['set!', rreq, ['*', rb, 3]],
                                        ['set!', preq, ['*', rb, 3]]
                                    ]
                                ],
                                [tailcall, "rt_prim_oob_val"]
                            ]
                        ]
                    ],
                    ['if', ['==', rb, 0], [ret, dst]],
                    [
                        'let',
                        [
                            [dp, i64, ['+', dbase, doff]],
                            [rp, i64, ['+', rbase, roff]],
                            [pp, i64, ['+', pbase, poff]],
                            [done, i64, 0]
                        ],
                        [
                            'if',
                            [
                                'or',
                                ['if', ['u<', dp, rp], ['u<', ['-', rp, dp], dreq], ['u<', ['-', dp, rp], rreq]],
                                ['if', ['u<', dp, pp], ['u<', ['-', pp, dp], dreq], ['u<', ['-', dp, pp], preq]]
                            ],
                            [tailcall, "rt_prim_oob_val"]
                        ],
                        [
                            impl,
                            [wasm32, [progn]],
                            [windows, [progn]],
                            [aarch64, [progn]],
                            [
                                portable,
                                [
                                    'let',
                                    [[fl, i64, [call, "rt_w1f_media_hw_flags"]]],
                                    [
                                        'if',
                                        ['!=', ['and', fl, 4], 0],
                                        [
                                            'let*',
                                            [
                                                [fbm, i64, ['or', flt, ['or', [shl, bpp, 4], 512]]],
                                                [hd, i64, [call, "rt_r5_png_unfilter_hw", fbm, dp, rp, pp, rb]]
                                            ],
                                            ['if', ['>', hd, 0], ['set!', done, hd]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['and', ['==', flt, 10], ['>', done, 0]],
                            [
                                'let',
                                [[d2, i64, ['if', ['>', ['+', done, 2], rb], ['-', rb, 2], done]]],
                                ['call-void', "rt_w1r5_color_sw", flt, bpp, dp, rp, pp, rb, 0, 2],
                                [
                                    'if',
                                    ['<', ['+', d2, 2], rb],
                                    ['call-void', "rt_w1r5_color_sw", flt, bpp, dp, rp, pp, rb, ['+', d2, 2], rb]
                                ]
                            ],
                            ['if', ['<', done, rb], ['call-void', "rt_w1r5_color_sw", flt, bpp, dp, rp, pp, rb, done, rb]]
                        ],
                        [ret, dst]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_mut_bytes_png_unfilter",
            10,
            [
                'let*',
                [
                    [
                        '$x1',
                        37,
                        [[flt, flt_v], [bpp, bpp_v], [doff, doff_v], [roff, roff_v], [poff, poff_v], [rb, rb_v]]
                    ],
                    [
                        bpp_ok,
                        i64,
                        [
                            'if',
                            [
                                'or',
                                ['==', bpp, 1],
                                ['==', bpp, 2],
                                ['==', bpp, 3],
                                ['==', bpp, 4],
                                ['==', bpp, 6],
                                ['==', bpp, 8]
                            ],
                            1,
                            0
                        ]
                    ],
                    [uprev, i64, ['if', ['and', ['>=', flt, 2], ['<=', flt, 4]], 1, 0]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['u>', flt, 6],
                        ['==', bpp_ok, 0],
                        ['u>', doff, dlen],
                        ['u>', rb, ['-', dlen, doff]],
                        ['u>', roff, rlen],
                        ['u>', rb, ['-', rlen, roff]],
                        ['u>', poff, plen],
                        ['and', ['!=', uprev, 0], ['u>', rb, ['-', plen, poff]]]
                    ],
                    [tailcall, "rt_prim_oob_val"]
                ],
                ['if', ['==', rb, 0], [ret, dst]],
                [
                    'let',
                    [
                        [dp, i64, ['+', dbase, doff]],
                        [rp, i64, ['+', rbase, roff]],
                        [pp, i64, ['+', pbase, poff]],
                        [done, i64, 0]
                    ],
                    [
                        'if',
                        [
                            'or',
                            [
                                'and',
                                ['!=', uprev, 0],
                                ['if', ['u<', dp, pp], ['u<', ['-', pp, dp], rb], ['u<', ['-', dp, pp], rb]]
                            ],
                            [
                                'and',
                                ['!=', dp, rp],
                                ['if', ['u<', dp, rp], ['u<', ['-', rp, dp], rb], ['u<', ['-', dp, rp], rb]]
                            ]
                        ],
                        [tailcall, "rt_prim_oob_val"]
                    ],
                    [
                        'if',
                        ['==', flt, 0],
                        [
                            'if',
                            ['==', dp, rp],
                            ['set!', done, rb],
                            [
                                'if',
                                ['or', ['u<=', ['+', dp, rb], rp], ['u<=', ['+', rp, rb], dp]],
                                [progn, [memcpy, ['i64->ptr', dp], ['i64->ptr', rp], rb], ['set!', done, rb]]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [disj, i64, ['if', ['or', ['u<=', ['+', dp, rb], rp], ['u<=', ['+', rp, rb], dp]], 4096, 0]],
                                [fb, i64, ['or', flt, ['or', [shl, bpp, 4], disj]]]
                            ],
                            [
                                impl,
                                [
                                    wasm32,
                                    [
                                        'if',
                                        ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 1], 0],
                                        [
                                            'let',
                                            [[hd, i64, [call, "rt_r5_png_unfilter_hw", ['or', fb, 256], dp, rp, pp, rb]]],
                                            ['if', ['>', hd, 0], ['set!', done, hd]]
                                        ]
                                    ]
                                ],
                                [windows, [progn]],
                                [
                                    aarch64,
                                    [
                                        'if',
                                        ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 4], 0],
                                        [
                                            'let',
                                            [[hd, i64, [call, "rt_r5_png_unfilter_hw", ['or', fb, 256], dp, rp, pp, rb]]],
                                            ['if', ['>', hd, 0], ['set!', done, hd]]
                                        ]
                                    ]
                                ],
                                [
                                    portable,
                                    [
                                        'let',
                                        [[fl, i64, [call, "rt_w1f_media_hw_flags"]]],
                                        [
                                            'if',
                                            ['!=', ['and', fl, 12], 0],
                                            [
                                                'let*',
                                                [
                                                    [hm, i64, ['if', ['!=', ['and', fl, 4], 0], 2, 1]],
                                                    [hd, i64, [call, "rt_r5_png_unfilter_hw", ['or', fb, [shl, hm, 8]], dp, rp, pp, rb]]
                                                ],
                                                ['if', ['>', hd, 0], ['set!', done, hd]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['if', ['<', done, rb], ['call-void', "rt_w1r5_png_unfilter_sw", flt, bpp, dp, rp, pp, rb, done]],
                    [ret, dst]
                ]
            ]
        ],
        [
            routine,
            "rt_w1r5_nv12_sw",
            [[dp, i64], [yp, i64], [uvp, i64], [x0, i64], [x1, i64], [subm, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[swap, i64, ['and', [shr, subm, 1], 1]], [full, i64, ['and', subm, 1]], [x, i64, x0]],
                [
                    while,
                    ['<', x, x1],
                    [
                        'let*',
                        [
                            [y, i64, [zext, i64, [load, i8, ['i64->ptr', yp], x]]],
                            [co, i64, ['and', x, -2]],
                            [b0, i64, [zext, i64, [load, i8, ['i64->ptr', uvp], co]]],
                            [b1, i64, [zext, i64, [load, i8, ['i64->ptr', uvp], ['+', co, 1]]]],
                            [u, i64, ['if', ['==', swap, 0], b0, b1]],
                            [v, i64, ['if', ['==', swap, 0], b1, b0]],
                            [r, i64, 0],
                            [g, i64, 0],
                            [b, i64, 0]
                        ],
                        [
                            'if',
                            ['==', full, 0],
                            [
                                'let',
                                [[ym, i64, [shr, ['*', y, 19077], 8]]],
                                [
                                    'set!',
                                    r,
                                    [call, "rt_w1r5_clamp255", [sar, ['+', ['+', ym, [shr, ['*', v, 26149], 8]], -14234], 6]]
                                ],
                                [
                                    'set!',
                                    g,
                                    [
                                        call,
                                        "rt_w1r5_clamp255",
                                        [sar, ['+', ['-', ['-', ym, [shr, ['*', u, 6419], 8]], [shr, ['*', v, 13320], 8]], 8708], 6]
                                    ]
                                ],
                                [
                                    'set!',
                                    b,
                                    [call, "rt_w1r5_clamp255", [sar, ['+', ['+', ym, [shr, ['*', u, 33050], 8]], -17685], 6]]
                                ]
                            ],
                            [
                                'let',
                                [[cb, i64, ['-', u, 128]], [cr, i64, ['-', v, 128]]],
                                ['set!', r, [call, "rt_w1r5_clamp255", ['+', y, [sar, ['+', ['*', 91881, cr], 32768], 16]]]],
                                [
                                    'set!',
                                    g,
                                    [
                                        call,
                                        "rt_w1r5_clamp255",
                                        ['+', y, [sar, ['+', ['+', ['*', -22554, cb], ['*', -46802, cr]], 32768], 16]]
                                    ]
                                ],
                                ['set!', b, [call, "rt_w1r5_clamp255", ['+', y, [sar, ['+', ['*', 116130, cb], 32768], 16]]]]
                            ]
                        ],
                        [
                            store,
                            i32,
                            ['i64->ptr', dp],
                            [shl, x, 2],
                            [trunc, i32, ['or', r, ['or', [shl, g, 8], ['or', [shl, b, 16], -16777216]]]]
                        ],
                        ['set!', x, ['+', x, 1]]
                    ]
                ],
                [ret]
            ]
        ]
    ].

%% Wave 1 fd/media/u8-vec AIR routine bundle part 11.
% local
xa_air_rt_w1f_part_11() ->
    [[
        routine,
        "rt_w1r5_nv12_rows",
        [[dst, val], [dp, i64], [yp, i64], [up, i64], [dst_st, i64], [yst, i64], [uvst, i64], [whm, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [
                [w, i64, ['and', whm, 65535]],
                [h, i64, ['and', [shr, whm, 16], 65535]],
                [subm, i64, ['-', [shr, whm, 32], 3]],
                [fbm, i64, ['or', 10, ['or', [shl, 13, 4], ['or', 512, [shl, subm, 12]]]]],
                [use_hw, i64, 0],
                [r, i64, 0]
            ],
            ['$x0', 33, use_hw],
            [
                while,
                ['<', r, h],
                [
                    'let*',
                    [
                        [dp_r, i64, ['+', dp, ['*', r, dst_st]]],
                        [yp_r, i64, ['+', yp, ['*', r, yst]]],
                        [uvp, i64, ['+', up, ['*', [shr, r, 1], uvst]]],
                        [done, i64, 0]
                    ],
                    [
                        'if',
                        ['and', ['==', use_hw, 1], ['>=', w, 16]],
                        [
                            impl,
                            [wasm32, [progn]],
                            [windows, [progn]],
                            [
                                aarch64,
                                [
                                    'let',
                                    [[hd, i64, [call, "rt_r5_color_hw", fbm, dp_r, yp_r, uvp, w]]],
                                    ['if', ['and', ['>', hd, 0], ['<=', hd, w]], ['set!', done, hd]]
                                ]
                            ],
                            [
                                portable,
                                [
                                    'let',
                                    [[hd, i64, [call, "rt_r5_png_unfilter_hw", fbm, dp_r, yp_r, uvp, w]]],
                                    ['if', ['and', ['>', hd, 0], ['<=', hd, w]], ['set!', done, hd]]
                                ]
                            ]
                        ]
                    ],
                    ['if', ['<', done, w], ['call-void', "rt_w1r5_nv12_sw", dp_r, yp_r, uvp, done, w, subm]]
                ],
                ['set!', r, ['+', r, 1]]
            ],
            [ret, dst]
        ]
    ], [routine, "rt_mut_bytes_yuv420_to_rgba", [
        [dst, val],
        [doff_v, val],
        [y_v, val],
        [u_v, val],
        [v_v, val],
        [yost_v, val],
        [uost_v, val],
        [vods_v, val],
        [whm_v, val]
    ], '->', [val], [attrs, noguard], [
        'if',
        [
            '!=',
            [
                'and',
                [
                    'or',
                    ['val->i64', doff_v],
                    [
                        'or',
                        ['val->i64', yost_v],
                        ['or', ['val->i64', uost_v], ['or', ['val->i64', vods_v], ['val->i64', whm_v]]]
                    ]
                ],
                7
            ],
            0
        ],
        [tailcall, "rt_prim_oob_val"]
    ], ['let*', [
        ['$x1', 37, [[doff, doff_v], [yost, yost_v], [uost, uost_v], [vods, vods_v], [whm, whm_v]]],
        [w, i64, ['and', whm, 65535]],
        [h, i64, ['and', [shr, whm, 16], 65535]],
        [mode, i64, [shr, whm, 32]],
        [yoff, i64, ['and', yost, 1073741823]],
        [yst0, i64, [shr, yost, 30]],
        [uoff, i64, ['and', uost, 1073741823]],
        [uvst0, i64, [shr, uost, 30]],
        [voff, i64, ['and', vods, 1073741823]],
        [dst_st0, i64, [shr, vods, 30]]
    ], [
        'if',
        [
            'or',
            ['<', doff, 0],
            ['<', yost, 0],
            ['<', uost, 0],
            ['<', vods, 0],
            ['<', whm, 0],
            ['u>', mode, 6],
            ['<', w, 1],
            ['>', w, 16384],
            ['<', h, 1],
            ['>', h, 16384]
        ],
        [tailcall, "rt_prim_oob_val"]
    ], [
        'let*',
        [
            [semi, i64, ['if', ['>=', mode, 3], 1, 0]],
            [dbpp, i64, ['if', ['==', mode, 1], 3, 4]],
            [nf, i64, ['if', ['==', mode, 2], 1, 0]],
            [cw, i64, [shr, ['+', w, 1], 1]],
            [ch, i64, [shr, ['+', h, 1], 1]],
            [uvrow, i64, ['if', ['!=', semi, 0], [shl, cw, 1], cw]],
            [uvmax, i64, ['if', ['!=', semi, 0], 65536, 32768]],
            [yst, i64, ['if', ['==', yst0, 0], w, yst0]],
            [uvst, i64, ['if', ['==', uvst0, 0], uvrow, uvst0]],
            [dst_st, i64, ['if', ['==', dst_st0, 0], ['*', w, dbpp], dst_st0]]
        ],
        [
            'if',
            [
                'or',
                ['<', yst, w],
                ['>', yst, 65536],
                ['<', uvst, uvrow],
                ['>', uvst, uvmax],
                ['<', dst_st, ['*', w, dbpp]],
                ['>', dst_st, 262144]
            ],
            [tailcall, "rt_prim_oob_val"]
        ],
        [
            'let-mv',
            [[dbase, i64], [dlen, i64]],
            [call, "rt_mut_bytes_resolve", dst],
            [
                'let-mv',
                [[ybase, i64], [ylen, i64]],
                [call, "rt_mut_bytes_src_resolve", y_v],
                [
                    'let-mv',
                    [[ubase, i64], [ulen, i64]],
                    [call, "rt_mut_bytes_src_resolve", u_v],
                    [
                        'let*',
                        [
                            [dreq, i64, ['+', ['*', ['-', h, 1], dst_st], ['*', w, dbpp]]],
                            [yreq, i64, ['+', ['*', ['-', h, 1], yst], w]],
                            [uvreq, i64, ['+', ['*', ['-', ch, 1], uvst], uvrow]],
                            [dp, i64, ['+', dbase, doff]],
                            [yp, i64, ['+', ybase, yoff]],
                            [up, i64, ['+', ubase, uoff]]
                        ],
                        [
                            'if',
                            [
                                'or',
                                ['u>', doff, dlen],
                                ['u>', dreq, ['-', dlen, doff]],
                                ['u>', yoff, ylen],
                                ['u>', yreq, ['-', ylen, yoff]],
                                ['u>', uoff, ulen],
                                ['u>', uvreq, ['-', ulen, uoff]],
                                ['if', ['u<', dp, yp], ['u<', ['-', yp, dp], dreq], ['u<', ['-', dp, yp], yreq]],
                                ['if', ['u<', dp, up], ['u<', ['-', up, dp], dreq], ['u<', ['-', dp, up], uvreq]]
                            ],
                            [tailcall, "rt_prim_oob_val"]
                        ],
                        ['if', ['!=', semi, 0], [tailcall, "rt_w1r5_nv12_rows", dst, dp, yp, up, dst_st, yst, uvst, whm]],
                        [
                            'let-mv',
                            [[vbase, i64], [vlen, i64]],
                            [call, "rt_mut_bytes_src_resolve", v_v],
                            [
                                'let',
                                [[vp, i64, ['+', vbase, voff]]],
                                [
                                    'if',
                                    [
                                        'or',
                                        ['u>', voff, vlen],
                                        ['u>', uvreq, ['-', vlen, voff]],
                                        ['if', ['u<', dp, vp], ['u<', ['-', vp, dp], dreq], ['u<', ['-', dp, vp], uvreq]]
                                    ],
                                    [tailcall, "rt_prim_oob_val"]
                                ],
                                [
                                    'let',
                                    [
                                        [ptrs, ptr, [alloca, 32]],
                                        [use_hw, i64, 0],
                                        [
                                            fbm,
                                            i64,
                                            [
                                                'if',
                                                ['==', mode, 1],
                                                ['or', 10, ['or', [shl, 12, 4], 512]],
                                                [
                                                    'if',
                                                    ['==', mode, 2],
                                                    ['or', 10, ['or', [shl, 14, 4], ['or', 512, [shl, 3, 12]]]],
                                                    ['or', 10, ['or', [shl, 14, 4], 512]]
                                                ]
                                            ]
                                        ],
                                        [r, i64, 0]
                                    ],
                                    ['$x0', 33, use_hw],
                                    [
                                        while,
                                        ['<', r, h],
                                        [
                                            'let*',
                                            [
                                                [cy, i64, [shr, r, 1]],
                                                [
                                                    cy1,
                                                    i64,
                                                    [
                                                        'if',
                                                        ['==', ['and', r, 1], 0],
                                                        ['if', ['>', cy, 0], ['-', cy, 1], 0],
                                                        ['if', ['<', ['+', cy, 1], ch], ['+', cy, 1], cy]
                                                    ]
                                                ],
                                                [dp_r, i64, ['+', dp, ['*', r, dst_st]]],
                                                [yp_r, i64, ['+', yp, ['*', r, yst]]],
                                                [u0p, i64, ['+', up, ['*', cy, uvst]]],
                                                [u1p, i64, ['+', up, ['*', cy1, uvst]]],
                                                [v0p, i64, ['+', vp, ['*', cy, uvst]]],
                                                [v1p, i64, ['+', vp, ['*', cy1, uvst]]],
                                                [done, i64, 0]
                                            ],
                                            [
                                                'if',
                                                ['==', use_hw, 1],
                                                [
                                                    progn,
                                                    [store, i64, ptrs, 0, u0p],
                                                    [store, i64, ptrs, 8, u1p],
                                                    [store, i64, ptrs, 16, v0p],
                                                    [store, i64, ptrs, 24, v1p],
                                                    [
                                                        impl,
                                                        [wasm32, [progn]],
                                                        [windows, [progn]],
                                                        [aarch64, ['let', [[hd, i64, [call, "rt_r5_color_hw", fbm, dp_r, yp_r, ['ptr->i64', ptrs], w]]], ['if', ['>', hd, 0], ['set!', done, hd]]]],
                                                        [portable, ['let', [[hd, i64, [call, "rt_r5_png_unfilter_hw", fbm, dp_r, yp_r, ['ptr->i64', ptrs], w]]], ['if', ['>', hd, 0], ['set!', done, hd]]]]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['>', done, 0],
                                                [
                                                    'let',
                                                    [[d2, i64, ['if', ['>', ['+', done, 2], w], ['-', w, 2], done]]],
                                                    [
                                                        'if',
                                                        ['!=', mode, 1],
                                                        [progn, ['call-void', "rt_w1r5_vp8_fancy_dir_sw", dp_r, yp_r, u0p, u1p, v0p, v1p, w, 0, 2, nf], ['if', ['<', ['+', d2, 2], w], ['call-void', "rt_w1r5_vp8_fancy_dir_sw", dp_r, yp_r, u0p, u1p, v0p, v1p, w, ['+', d2, 2], w, nf]]],
                                                        [progn, ['call-void', "rt_w1r5_color420_dir_sw", dp_r, yp_r, u0p, u1p, v0p, v1p, w, 0, 2], ['if', ['<', ['+', d2, 2], w], ['call-void', "rt_w1r5_color420_dir_sw", dp_r, yp_r, u0p, u1p, v0p, v1p, w, ['+', d2, 2], w]]]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    ['!=', mode, 1],
                                                    ['call-void', "rt_w1r5_vp8_fancy_dir_sw", dp_r, yp_r, u0p, u1p, v0p, v1p, w, 0, w, nf],
                                                    ['call-void', "rt_w1r5_color420_dir_sw", dp_r, yp_r, u0p, u1p, v0p, v1p, w, 0, w]
                                                ]
                                            ]
                                        ],
                                        ['set!', r, ['+', r, 1]]
                                    ],
                                    [ret, dst]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]]], [
        routine,
        "rt_w1r5_jpeg_prog_safe_sw",
        [[dp, i64], [rp, i64], [pp, i64], [nblks, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [[bi, i64, 0], [ok, i64, 1]],
            [
                while,
                ['and', ['<', bi, nblks], ['==', ok, 1]],
                [
                    'let',
                    [
                        [bp, i64, ['+', rp, [shl, bi, 7]]],
                        [ac_or, i64, [shr, [load, i64, ['i64->ptr', ['+', rp, [shl, bi, 7]]], 0], 16]],
                        [wi, i64, 1]
                    ],
                    [
                        while,
                        ['<', wi, 16],
                        ['set!', ac_or, ['or', ac_or, [load, i64, ['i64->ptr', bp], [shl, wi, 3]]]],
                        ['set!', wi, ['+', wi, 1]]
                    ],
                    [
                        'if',
                        ['!=', ac_or, 0],
                        [
                            'let',
                            [[k, i64, 0]],
                            [
                                while,
                                ['and', ['<', k, 64], ['==', ok, 1]],
                                [
                                    'let',
                                    [[c, i64, [sext, i64, [load, i16, ['i64->ptr', bp], [shl, k, 1]]]]],
                                    [
                                        'if',
                                        ['!=', c, 0],
                                        [
                                            'let',
                                            [[p, i64, ['*', c, [sext, i64, [load, i16, ['i64->ptr', pp], [shl, k, 1]]]]]],
                                            ['if', ['or', ['<', p, -1024], ['>', p, 1023]], ['set!', ok, 0]]
                                        ]
                                    ]
                                ],
                                ['set!', k, ['+', k, 1]]
                            ]
                        ]
                    ]
                ],
                ['set!', bi, ['+', bi, 1]]
            ],
            [store, i8, ['i64->ptr', dp], 0, [trunc, i8, ['if', ['==', ok, 1], 1, 2]]],
            [ret]
        ]
    ]].

%% Wave 1 fd/media/u8-vec AIR routine bundle part 12.
% local
xa_air_rt_w1f_part_12() ->
    [[
        routine,
        "rt_w1r5_jprog_refill",
        [[st, ptr], [rp, i64], [send, i64], [minb, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [[pos, i64, [load, i64, st, 0]], [bb, i64, [load, i64, st, 8]], [bc, i64, [load, i64, st, 16]]],
            [
                'if',
                ['<', bc, minb],
                [
                    'let',
                    [[go, i64, 1]],
                    [
                        while,
                        ['and', ['==', go, 1], ['and', ['<=', bc, 56], ['<', pos, send]]],
                        [
                            'let',
                            [[b, i64, [zext, i64, [load, i8, ['i64->ptr', rp], pos]]]],
                            [
                                'if',
                                ['!=', b, 255],
                                [
                                    progn,
                                    ['set!', bb, ['or', [shl, bb, 8], b]],
                                    ['set!', bc, ['+', bc, 8]],
                                    ['set!', pos, ['+', pos, 1]]
                                ],
                                [
                                    'if',
                                    [
                                        'and',
                                        ['<', ['+', pos, 1], send],
                                        ['==', [zext, i64, [load, i8, ['i64->ptr', rp], ['+', pos, 1]]], 0]
                                    ],
                                    [
                                        progn,
                                        ['set!', bb, ['or', [shl, bb, 8], 255]],
                                        ['set!', bc, ['+', bc, 8]],
                                        ['set!', pos, ['+', pos, 2]]
                                    ],
                                    ['set!', go, 0]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [store, i64, st, 0, pos],
            [store, i64, st, 8, bb],
            [store, i64, st, 16, bc],
            [ret]
        ]
    ], [routine, "rt_w1r5_jpeg_prog_dc_sw", [[dp, i64], [rp, i64], [pp, i64], [st_off, i64]], '->', nil, [attrs, noguard], ['let*', [
        [sp, i64, ['+', dp, st_off]],
        ['$x1', 36, [[ah, sp, 8], [al, sp, 16], [gm, sp, 24]]],
        [mc, i64, ['and', gm, 65535]],
        [mr, i64, ['and', [shr, gm, 16], 65535]],
        [bw0, i64, ['and', [shr, gm, 32], 65535]],
        [bw1, i64, ['and', [shr, gm, 48], 65535]],
        ['$x1', 36, [[off1, sp, 32], [off2, sp, 40], [tds, sp, 48], [send, sp, 56]]],
        [br, ptr, [alloca, 24]],
        [pdc, ptr, [alloca, 24]],
        [ok, i64, 1],
        [my, i64, 0]
    ], [store, i64, br, 0, [load, i64, ['i64->ptr', sp], 0]], [store, i64, br, 8, 0], [store, i64, br, 16, 0], [store, i64, pdc, 0, 0], [store, i64, pdc, 8, 0], [store, i64, pdc, 16, 0], [while, ['and', ['<', my, mr], ['==', ok, 1]], ['let', [[mx, i64, 0]], [
        while,
        ['and', ['<', mx, mc], ['==', ok, 1]],
        [
            'if',
            ['!=', ah, 0],
            [
                progn,
                ['call-void', "rt_w1r5_jprog_refill", br, rp, send, 6],
                [
                    'let',
                    [[bc, i64, [load, i64, br, 16]]],
                    [
                        'if',
                        ['<', bc, 6],
                        ['set!', ok, 0],
                        [
                            'let*',
                            [
                                [bb, i64, [load, i64, br, 8]],
                                [bc1, i64, ['-', bc, 6]],
                                [bits, i64, [shr, bb, bc1]],
                                [v, i64, [shl, 1, al]],
                                [yb, i64, [shl, ['+', ['*', [shl, my, 1], bw0], [shl, mx, 1]], 1]],
                                [cb, i64, ['+', off1, [shl, ['+', ['*', my, bw1], mx], 1]]],
                                [cr, i64, ['+', off2, [shl, ['+', ['*', my, bw1], mx], 1]]]
                            ],
                            [store, i64, br, 16, bc1],
                            [
                                '$x1',
                                42,
                                [
                                    [yb, 32],
                                    [['+', yb, 2], 16],
                                    [['+', yb, [shl, bw0, 1]], 8],
                                    [['+', ['+', yb, [shl, bw0, 1]], 2], 4],
                                    [cb, 2],
                                    [cr, 1]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'let',
                [[b, i64, 0]],
                [
                    while,
                    ['and', ['<', b, 6], ['==', ok, 1]],
                    ['call-void', "rt_w1r5_jprog_refill", br, rp, send, 31],
                    [
                        'let*',
                        [
                            [c, i64, ['if', ['<', b, 4], 0, ['-', b, 3]]],
                            [td, i64, ['and', [shr, tds, [shl, c, 3]], 1]],
                            [ft, i64, ['+', pp, [shl, td, 12]]],
                            [st, i64, ['+', ['+', pp, 8192], [shl, td, 9]]],
                            [bb, i64, [load, i64, br, 8]],
                            [bc, i64, [load, i64, br, 16]],
                            [got, i64, 0],
                            [diff, i64, 0],
                            [sym, i64, -1]
                        ],
                        [
                            'if',
                            ['>=', bc, 10],
                            [
                                'let',
                                [
                                    [
                                        e,
                                        i64,
                                        [zext, i64, [load, i32, ['i64->ptr', ft], [shl, ['and', [shr, bb, ['-', bc, 10]], 1023], 2]]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['!=', e, 0],
                                    [
                                        'let',
                                        [[ln, i64, ['and', e, 31]]],
                                        [
                                            'if',
                                            ['>', ln, bc],
                                            ['set!', ok, 0],
                                            [
                                                progn,
                                                ['set!', bc, ['-', bc, ln]],
                                                ['if', ['!=', ['and', e, 32], 0], [progn, ['set!', diff, ['-', [shr, e, 10], 2048]], ['set!', got, 1]], ['set!', sym, [shr, e, 6]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['and', ['==', ok, 1], ['and', ['==', got, 0], ['<', sym, 0]]],
                            [
                                'let',
                                [[l, i64, 1]],
                                [
                                    while,
                                    ['and', ['<=', l, 16], ['<', sym, 0]],
                                    [
                                        'if',
                                        ['>', l, bc],
                                        ['set!', l, 17],
                                        [
                                            'let*',
                                            [
                                                [cd, i64, ['and', [shr, bb, ['-', bc, l]], ['-', [shl, 1, l], 1]]],
                                                [mc_l, i64, [sext, i64, [load, i32, ['i64->ptr', st], [shl, ['-', l, 1], 2]]]]
                                            ],
                                            [
                                                'if',
                                                ['<', cd, mc_l],
                                                ['let', [[idx, i64, ['+', cd, [sext, i64, [load, i32, ['i64->ptr', st], ['+', 64, [shl, ['-', l, 1], 2]]]]]]], ['if', ['or', ['<', idx, 0], ['>', idx, 255]], ['set!', l, 17], [progn, ['set!', bc, ['-', bc, l]], ['set!', sym, [zext, i64, [load, i8, ['i64->ptr', st], ['+', 128, idx]]]]]]],
                                                ['set!', l, ['+', l, 1]]
                                            ]
                                        ]
                                    ]
                                ],
                                ['if', ['<', sym, 0], ['set!', ok, 0]]
                            ]
                        ],
                        [store, i64, br, 16, bc],
                        [
                            'if',
                            ['and', ['==', ok, 1], ['==', got, 0]],
                            [
                                'if',
                                ['>', sym, 11],
                                ['set!', ok, 0],
                                [
                                    'if',
                                    ['>', sym, 0],
                                    [
                                        progn,
                                        ['call-void', "rt_w1r5_jprog_refill", br, rp, send, sym],
                                        [
                                            'let',
                                            [[bc2, i64, [load, i64, br, 16]]],
                                            [
                                                'if',
                                                ['<', bc2, sym],
                                                ['set!', ok, 0],
                                                ['let*', [[bc3, i64, ['-', bc2, sym]], [m, i64, ['-', [shl, 1, sym], 1]], [ex, i64, ['and', [shr, [load, i64, br, 8], bc3], m]]], [store, i64, br, 16, bc3], ['set!', diff, ['if', ['<', ex, [shl, 1, ['-', sym, 1]]], ['-', ex, m], ex]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['==', ok, 1],
                            [
                                'let*',
                                [[nv, i64, ['+', [load, i64, pdc, [shl, c, 3]], diff]], [sv, i64, [shl, nv, al]]],
                                [store, i64, pdc, [shl, c, 3], nv],
                                [
                                    'if',
                                    ['<', b, 4],
                                    [
                                        store,
                                        i16,
                                        ['i64->ptr', dp],
                                        [shl, ['+', ['*', ['+', [shl, my, 1], [shr, b, 1]], bw0], ['+', [shl, mx, 1], ['and', b, 1]]], 1],
                                        [trunc, i16, sv]
                                    ],
                                    [
                                        store,
                                        i16,
                                        ['i64->ptr', dp],
                                        ['+', ['if', ['==', b, 4], off1, off2], [shl, ['+', ['*', my, bw1], mx], 1]],
                                        [trunc, i16, sv]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['set!', b, ['+', b, 1]]
                ]
            ]
        ],
        ['set!', mx, ['+', mx, 1]]
    ]], ['set!', my, ['+', my, 1]]], [store, i64, ['i64->ptr', sp], 0, ['-', [load, i64, br, 0], [shr, [load, i64, br, 16], 3]]], [store, i64, ['i64->ptr', sp], 56, ['if', ['==', ok, 1], 1, 2]], [ret]]], [
        routine,
        "rt_w1r5_jprog_achuff",
        [[br, ptr], [rp, i64], [pp, i64], [send, i64]],
        '->',
        [i64],
        [attrs, noguard],
        ['call-void', "rt_w1r5_jprog_refill", br, rp, send, 31],
        [
            'let',
            [[bb, i64, [load, i64, br, 8]], [bc, i64, [load, i64, br, 16]], [sym, i64, -1], [bad, i64, 0]],
            [
                'if',
                ['>=', bc, 10],
                [
                    'let',
                    [
                        [
                            e,
                            i64,
                            [zext, i64, [load, i32, ['i64->ptr', pp], [shl, ['and', [shr, bb, ['-', bc, 10]], 1023], 2]]]
                        ]
                    ],
                    [
                        'if',
                        ['!=', e, 0],
                        [
                            'let',
                            [[ln, i64, ['and', e, 31]]],
                            [
                                'if',
                                ['<=', ln, bc],
                                [progn, [store, i64, br, 16, ['-', bc, ln]], ['set!', sym, [shr, e, 6]]],
                                ['set!', bad, 1]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'if',
                ['and', ['==', bad, 0], ['<', sym, 0]],
                [
                    'let',
                    [[l, i64, 1]],
                    [
                        while,
                        ['and', ['<=', l, 16], ['<', sym, 0]],
                        [
                            'if',
                            ['>', l, bc],
                            ['set!', l, 17],
                            [
                                'let*',
                                [
                                    [cd, i64, ['and', [shr, bb, ['-', bc, l]], ['-', [shl, 1, l], 1]]],
                                    [mc_l, i64, [sext, i64, [load, i32, ['i64->ptr', pp], ['+', 4096, [shl, ['-', l, 1], 2]]]]]
                                ],
                                [
                                    'if',
                                    ['<', cd, mc_l],
                                    [
                                        'let',
                                        [
                                            [
                                                idx,
                                                i64,
                                                ['+', cd, [sext, i64, [load, i32, ['i64->ptr', pp], ['+', 4160, [shl, ['-', l, 1], 2]]]]]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['or', ['<', idx, 0], ['>', idx, 255]],
                                            ['set!', l, 17],
                                            [
                                                progn,
                                                [store, i64, br, 16, ['-', bc, l]],
                                                ['set!', sym, [zext, i64, [load, i8, ['i64->ptr', pp], ['+', 4224, idx]]]]
                                            ]
                                        ]
                                    ],
                                    ['set!', l, ['+', l, 1]]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [ret, sym]
        ]
    ]].

%% Wave 1 fd/media/u8-vec AIR routine bundle part 13.
% local
xa_air_rt_w1f_part_13() ->
    [[routine, "rt_w1r5_jpeg_prog_ac_sw", [[mode, i64], [dp, i64], [rp, i64], [pp, i64], [st_off, i64], [send, i64]], '->', nil, [attrs, noguard], ['let*', [
        [sp, i64, ['+', dp, st_off]],
        ['$x1', 36, [[blk, sp, 24], [nblks, sp, 32], [eb, sp, 40], [prm, sp, 48]]],
        [ss, i64, ['and', prm, 63]],
        [se, i64, ['and', [shr, prm, 8], 63]],
        [al, i64, ['and', [shr, prm, 16], 15]],
        [p1v, i64, [shl, 1, al]],
        [m1v, i64, ['-', 0, p1v]],
        [bw, i64, ['and', [shr, prm, 24], 65535]],
        [cbw, i64, ['and', [shr, prm, 40], 65535]],
        [by, i64, [udiv, blk, cbw]],
        [bx, i64, ['-', blk, ['*', by, cbw]]],
        [br, ptr, [alloca, 24]],
        [snap, ptr, [alloca, 128]],
        [ok, i64, 1]
    ], [store, i64, br, 0, [load, i64, ['i64->ptr', sp], 0]], [store, i64, br, 8, [load, i64, ['i64->ptr', sp], 8]], [store, i64, br, 16, [load, i64, ['i64->ptr', sp], 16]], [while, ['and', ['<', blk, nblks], ['==', ok, 1]], ['let', [
        [s_pos, i64, [load, i64, br, 0]],
        [s_bb, i64, [load, i64, br, 8]],
        [s_bc, i64, [load, i64, br, 16]],
        [s_eb, i64, eb],
        [bp, i64, ['+', dp, [shl, ['+', ['*', by, bw], bx], 7]]],
        [snapped, i64, 0]
    ], [
        'if',
        ['==', mode, 0],
        [
            'if',
            ['>', eb, 0],
            ['set!', eb, ['-', eb, 1]],
            [
                'let',
                [[k, i64, ss]],
                [
                    while,
                    ['and', ['<=', k, se], ['==', ok, 1]],
                    [
                        'let',
                        [[sym, i64, [call, "rt_w1r5_jprog_achuff", br, rp, pp, send]]],
                        [
                            'if',
                            ['<', sym, 0],
                            ['set!', ok, 0],
                            [
                                'let',
                                [[r, i64, [shr, sym, 4]], [sz, i64, ['and', sym, 15]]],
                                [
                                    'if',
                                    ['==', sz, 0],
                                    [
                                        'if',
                                        ['==', r, 15],
                                        [progn, ['set!', k, ['+', k, 16]], ['if', ['>', k, ['+', se, 1]], ['set!', ok, 0]]],
                                        [
                                            'if',
                                            ['==', r, 0],
                                            ['set!', k, ['+', se, 1]],
                                            [
                                                'let',
                                                [[bc, i64, [load, i64, br, 16]]],
                                                ['if', ['<', bc, r], ['set!', ok, 0], ['let*', [[bc1, i64, ['-', bc, r]], [ex, i64, ['and', [shr, [load, i64, br, 8], bc1], ['-', [shl, 1, r], 1]]]], [store, i64, br, 16, bc1], ['set!', eb, ['-', ['+', [shl, 1, r], ex], 1]], ['set!', k, ['+', se, 1]]]]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['or', ['>', sz, 10], ['>', ['+', k, r], se]],
                                        ['set!', ok, 0],
                                        [
                                            'let',
                                            [[bc, i64, [load, i64, br, 16]]],
                                            [
                                                'if',
                                                ['<', bc, sz],
                                                ['set!', ok, 0],
                                                ['let*', [[bc1, i64, ['-', bc, sz]], [m, i64, ['-', [shl, 1, sz], 1]], [ex, i64, ['and', [shr, [load, i64, br, 8], bc1], m]], [v, i64, [shl, ['if', ['<', ex, [shl, 1, ['-', sz, 1]]], ['-', ex, m], ex], al]]], [store, i64, br, 16, bc1], ['set!', k, ['+', k, r]], [store, i16, ['i64->ptr', bp], [shl, k, 1], [trunc, i16, v]], ['set!', k, ['+', k, 1]]]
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
            'let',
            [[k, i64, ss], [ci, i64, 0]],
            [
                while,
                ['<', ci, 16],
                [store, i64, snap, [shl, ci, 3], [load, i64, ['i64->ptr', bp], [shl, ci, 3]]],
                ['set!', ci, ['+', ci, 1]]
            ],
            ['set!', snapped, 1],
            [
                'if',
                ['==', eb, 0],
                [
                    while,
                    ['and', ['<=', k, se], ['and', ['==', eb, 0], ['==', ok, 1]]],
                    [
                        'let',
                        [[sym, i64, [call, "rt_w1r5_jprog_achuff", br, rp, pp, send]]],
                        [
                            'if',
                            ['<', sym, 0],
                            ['set!', ok, 0],
                            [
                                'let',
                                [[r, i64, [shr, sym, 4]], [sz, i64, ['and', sym, 15]], [nv, i64, 0], [ins, i64, 0]],
                                [
                                    'if',
                                    ['>', sz, 1],
                                    ['set!', ok, 0],
                                    [
                                        'if',
                                        ['==', sz, 1],
                                        [
                                            'let',
                                            [[bc, i64, [load, i64, br, 16]]],
                                            [
                                                'if',
                                                ['<', bc, 1],
                                                ['set!', ok, 0],
                                                ['let', [[bc1, i64, ['-', bc, 1]]], [store, i64, br, 16, bc1], ['set!', nv, ['if', ['!=', ['and', [shr, [load, i64, br, 8], bc1], 1], 0], p1v, m1v]], ['set!', ins, 1]]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['!=', r, 15],
                                            [
                                                'if',
                                                ['==', r, 0],
                                                ['set!', eb, 1],
                                                ['let', [[bc, i64, [load, i64, br, 16]]], ['if', ['<', bc, r], ['set!', ok, 0], ['let*', [[bc1, i64, ['-', bc, r]], [ex, i64, ['and', [shr, [load, i64, br, 8], bc1], ['-', [shl, 1, r], 1]]]], [store, i64, br, 16, bc1], ['set!', eb, ['+', [shl, 1, r], ex]]]]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['and', ['==', ok, 1], ['==', eb, 0]],
                                    [
                                        'let',
                                        [['rem', i64, r], [done_sc, i64, 0]],
                                        [
                                            while,
                                            ['and', ['==', done_sc, 0], ['==', ok, 1]],
                                            [
                                                'if',
                                                ['>', k, se],
                                                ['set!', ok, 0],
                                                ['let', [[cv, i64, [sext, i64, [load, i16, ['i64->ptr', bp], [shl, k, 1]]]]], ['if', ['!=', cv, 0], [progn, ['call-void', "rt_w1r5_jprog_refill", br, rp, send, 1], ['let', [[bc, i64, [load, i64, br, 16]]], ['if', ['<', bc, 1], ['set!', ok, 0], ['let', [[bc1, i64, ['-', bc, 1]]], [store, i64, br, 16, bc1], ['if', ['!=', ['and', [shr, [load, i64, br, 8], bc1], 1], 0], [store, i16, ['i64->ptr', bp], [shl, k, 1], [trunc, i16, ['+', cv, ['if', ['<', cv, 0], m1v, p1v]]]]], ['set!', k, ['+', k, 1]]]]]], ['if', ['>', 'rem', 0], [progn, ['set!', 'rem', ['-', 'rem', 1]], ['set!', k, ['+', k, 1]]], [progn, ['if', ['!=', ins, 0], [store, i16, ['i64->ptr', bp], [shl, k, 1], [trunc, i16, nv]]], ['set!', k, ['+', k, 1]], ['set!', done_sc, 1]]]]]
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
                ['and', ['==', ok, 1], ['>', eb, 0]],
                [
                    progn,
                    [
                        while,
                        ['and', ['<=', k, se], ['==', ok, 1]],
                        [
                            'let',
                            [[cv, i64, [sext, i64, [load, i16, ['i64->ptr', bp], [shl, k, 1]]]]],
                            [
                                'if',
                                ['!=', cv, 0],
                                [
                                    progn,
                                    ['call-void', "rt_w1r5_jprog_refill", br, rp, send, 1],
                                    [
                                        'let',
                                        [[bc, i64, [load, i64, br, 16]]],
                                        [
                                            'if',
                                            ['<', bc, 1],
                                            ['set!', ok, 0],
                                            [
                                                'let',
                                                [[bc1, i64, ['-', bc, 1]]],
                                                [store, i64, br, 16, bc1],
                                                ['if', ['!=', ['and', [shr, [load, i64, br, 8], bc1], 1], 0], [store, i16, ['i64->ptr', bp], [shl, k, 1], [trunc, i16, ['+', cv, ['if', ['<', cv, 0], m1v, p1v]]]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', k, ['+', k, 1]]
                        ]
                    ],
                    ['if', ['==', ok, 1], ['set!', eb, ['-', eb, 1]]]
                ]
            ]
        ]
    ], [
        'if',
        ['==', ok, 0],
        [
            progn,
            [
                'if',
                ['!=', snapped, 0],
                [
                    'let',
                    [[ci, i64, 0]],
                    [
                        while,
                        ['<', ci, 16],
                        [store, i64, ['i64->ptr', bp], [shl, ci, 3], [load, i64, snap, [shl, ci, 3]]],
                        ['set!', ci, ['+', ci, 1]]
                    ]
                ]
            ],
            [store, i64, br, 0, s_pos],
            [store, i64, br, 8, s_bb],
            [store, i64, br, 16, s_bc],
            ['set!', eb, s_eb]
        ],
        [
            progn,
            ['set!', blk, ['+', blk, 1]],
            ['set!', bx, ['+', bx, 1]],
            ['if', ['>=', bx, cbw], [progn, ['set!', bx, 0], ['set!', by, ['+', by, 1]]]]
        ]
    ]]], [
        '$x1',
        38,
        [
            [sp, 0, [load, i64, br, 0]],
            [sp, 8, [load, i64, br, 8]],
            [sp, 16, [load, i64, br, 16]],
            [sp, 24, blk],
            [sp, 40, eb],
            [sp, 56, ['if', ['==', ok, 1], 1, 2]]
        ]
    ], [ret]]]].

%% Wave 1 fd/media/u8-vec AIR routine bundle part 14.
% local
xa_air_rt_w1f_part_14() ->
    [
        [
            routine,
            "rt_w1f_u8_deinterleave",
            2,
            [
                [dst, val],
                [doff_v, val],
                [dstr_v, val],
                [src, val],
                [soff_v, val],
                [ch_v, val],
                [cnt_v, val],
                [affine, i64]
            ],
            dstr_v,
            soff_v,
            [dstr, i64, [sar, ['val->i64', dstr_v], 3]],
            [soff, i64, [sar, ['val->i64', soff_v], 3]],
            dstr,
            ['-', slen, soff],
            ['-', dlen, doff],
            ['+', ['*', ['-', ch, 1], dstr], cnt],
            ['*', ch, cnt],
            [call, "rt_r4_deinterleave_hw", dp, dstr, sp, ch, done, 1],
            [
                'call-void',
                "rt_w1f_u8_deinterleave_sw",
                ['+', dp, done],
                dstr,
                ['+', sp, ['*', done, ch]],
                ch,
                ['-', cnt, done]
            ]
        ],
        [
            routine,
            "rt_w1f_u8_interleave",
            2,
            [
                [dst, val],
                [doff_v, val],
                [src, val],
                [soff_v, val],
                [sstr_v, val],
                [ch_v, val],
                [cnt_v, val],
                [affine, i64]
            ],
            soff_v,
            sstr_v,
            [soff, i64, [sar, ['val->i64', soff_v], 3]],
            [sstr, i64, [sar, ['val->i64', sstr_v], 3]],
            sstr,
            ['-', dlen, doff],
            ['-', slen, soff],
            ['*', ch, cnt],
            ['+', ['*', ['-', ch, 1], sstr], cnt],
            [call, "rt_r4_interleave_hw", dp, sp, sstr, ch, done, 1],
            [
                'call-void',
                "rt_w1f_u8_interleave_sw",
                ['+', dp, ['*', done, ch]],
                ['+', sp, done],
                sstr,
                ch,
                ['-', cnt, done]
            ]
        ],
        [
            routine,
            "rt_w1f_u8_macc_sw",
            [[dp, i64], [ptrs, i64], [spec, i64], [start, i64], [cnt, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    ['$x1', 36, [[nl, spec, 0], [bias, spec, 80], [sh, spec, 88]]],
                    [i, i64, start],
                    ['end', i64, ['+', start, cnt]]
                ],
                [
                    while,
                    ['<', i, 'end'],
                    [
                        'let',
                        [[acc, i64, bias], [k, i64, 0]],
                        [
                            while,
                            ['<', k, nl],
                            [
                                'let*',
                                [
                                    [
                                        '$x1',
                                        36,
                                        [[sp, ptrs, [shl, k, 3]], [ck, spec, [shl, ['+', 2, k], 3]], [stk, spec, [shl, ['+', 6, k], 3]]]
                                    ],
                                    [
                                        idx,
                                        i64,
                                        [
                                            'if',
                                            ['==', stk, 0],
                                            0,
                                            ['if', ['>', stk, 0], ['*', stk, i], ['if', ['==', stk, -2], [shr, i, 1], [shl, [shr, i, 1], 1]]]
                                        ]
                                    ],
                                    [bv, i64, [zext, i64, [load, i8, ['i64->ptr', sp], idx]]]
                                ],
                                ['set!', acc, ['+', acc, ['*', ck, bv]]]
                            ],
                            ['set!', k, ['+', k, 1]]
                        ],
                        [
                            'let*',
                            [[v, i64, [sar, acc, sh]], [cl, i64, ['if', ['<', v, 0], 0, ['if', ['>', v, 255], 255, v]]]],
                            [store, i8, ['i64->ptr', dp], i, [trunc, i8, cl]]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1f_u8_macc_lane_chk",
            [[ck, i64], [stk, i64], [ok, i64], [slen, i64], [cnt, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['<', ck, -65535], ['>', ck, 65535], ['u>', ok, slen]], [ret, -1]],
            [
                'if',
                [
                    'and',
                    ['!=', stk, 0],
                    ['!=', stk, 1],
                    ['!=', stk, 2],
                    ['!=', stk, 3],
                    ['!=', stk, 4],
                    ['!=', stk, -2],
                    ['!=', stk, -4]
                ],
                [ret, -1]
            ],
            ['if', ['==', cnt, 0], [ret, 0]],
            [
                'let',
                [['rem', i64, ['-', slen, ok]]],
                ['if', ['==', stk, 0], [ret, ['if', ['u>=', 'rem', 1], 1, -1]]],
                [
                    'if',
                    ['>', stk, 0],
                    [
                        'if',
                        ['or', ['==', 'rem', 0], ['u>', ['-', cnt, 1], [udiv, ['-', 'rem', 1], stk]]],
                        [ret, -1],
                        [ret, ['+', ['*', ['-', cnt, 1], stk], 1]]
                    ]
                ],
                [
                    'let',
                    [
                        [
                            req,
                            i64,
                            [
                                'if',
                                ['==', stk, -2],
                                ['+', [shr, ['-', cnt, 1], 1], 1],
                                ['+', [shl, [shr, ['-', cnt, 1], 1], 1], 1]
                            ]
                        ]
                    ],
                    [ret, ['if', ['u<=', req, 'rem'], req, -1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1f_u8_macc",
            [
                [dst, val],
                [doff_v, val],
                [s0, val],
                [s1, val],
                [s2, val],
                [s3, val],
                [offs, val],
                [spec, val],
                [affine, i64]
            ],
            '->',
            [val],
            [
                'let',
                [['$x1', 44, [[dw, dst], [w0, s0], [w1, s1], [w2, s2], [w3, s3], [ow, offs], [pw, spec]]]],
                ['$x1', 22, [[dw], [w0], [w1], [w2], [w3]]],
                [
                    'if',
                    ['or', ['!=', ['and', ow, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', ow], -5], 248], 136]],
                    [tailcall, "rt_err_type_val"]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', pw, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', pw], -5], 248], 136]],
                    [tailcall, "rt_err_type_val"]
                ],
                ['if', ['!=', ['and', ['val->i64', doff_v], 7], 0], [tailcall, "rt_prim_oob_val"]],
                [
                    'if',
                    ['or', ['!=', [load, i64, ['i64->ptr', ow], 3], 4], ['!=', [load, i64, ['i64->ptr', pw], 3], 12]],
                    [tailcall, "rt_prim_oob_val"]
                ],
                [
                    'let*',
                    [
                        [doff, i64, [sar, ['val->i64', doff_v], 3]],
                        [dlen, i64, [load, i64, ['i64->ptr', dw], 3]],
                        [sp_p, i64, ['+', pw, 11]],
                        [op_p, i64, ['+', ow, 11]],
                        ['$x1', 36, [[nl, sp_p, 0], [cnt, sp_p, 8], [bias, sp_p, 80], [sh, sp_p, 88]]],
                        [sb, i64, ['tc-load', sandbox]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['<', nl, 1],
                            ['>', nl, 4],
                            ['<', cnt, 0],
                            ['<', bias, -536870912],
                            ['>', bias, 536870912],
                            ['<', sh, 0],
                            ['>', sh, 31],
                            ['u>', doff, dlen],
                            ['u>', cnt, ['-', dlen, doff]]
                        ],
                        [tailcall, "rt_prim_oob_val"]
                    ],
                    [
                        'let',
                        [[ov, i64, 0], [wide, i64, 0], [hw_done, i64, ['and', cnt, -16]], [k, i64, 0]],
                        [
                            while,
                            ['<', k, nl],
                            [
                                'let*',
                                [
                                    [skw, i64, ['if', ['==', k, 0], w0, ['if', ['==', k, 1], w1, ['if', ['==', k, 2], w2, w3]]]],
                                    [
                                        '$x1',
                                        36,
                                        [
                                            [ck, sp_p, [shl, ['+', 2, k], 3]],
                                            [stk, sp_p, [shl, ['+', 6, k], 3]],
                                            [ok, op_p, [shl, k, 3]],
                                            [slen, skw, 3]
                                        ]
                                    ],
                                    [req, i64, [call, "rt_w1f_u8_macc_lane_chk", ck, stk, ok, slen, cnt]]
                                ],
                                ['if', ['<', req, 0], [tailcall, "rt_prim_oob_val"]],
                                ['if', ['or', ['<', ck, -32767], ['>', ck, 32767]], ['set!', wide, 1]],
                                [
                                    'if',
                                    ['and', ['>', hw_done, 0], ['or', ['==', stk, -4], ['>=', stk, 2]]],
                                    [
                                        'let',
                                        [[need, i64, ['if', ['==', stk, -4], hw_done, ['*', hw_done, stk]]]],
                                        ['if', ['u<', ['-', slen, ok], need], ['set!', hw_done, ['and', ['-', cnt, 1], -16]]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['and', ['==', dw, skw], ['>', cnt, 0], ['or', ['!=', stk, 1], ['!=', doff, ok]]],
                                    [
                                        'if',
                                        ['if', ['u<', doff, ok], ['u<', ['-', ok, doff], cnt], ['u<', ['-', doff, ok], req]],
                                        ['set!', ov, 1]
                                    ]
                                ]
                            ],
                            ['set!', k, ['+', k, 1]]
                        ],
                        ['if', ['==', cnt, 0], [ret, dst]],
                        ['if', ['==', sb, 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['*', nl, cnt], 6]]]],
                        [
                            'let*',
                            [
                                [
                                    in_p,
                                    i64,
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['!=', affine, 0],
                                            ['!=', sb, 2],
                                            ['==', ov, 0],
                                            ['==', [call, "rt_w1d_vec_writable", ['-', dw, 5]], 1]
                                        ],
                                        1,
                                        0
                                    ]
                                ],
                                [out, val, ['if', ['!=', in_p, 0], dst, [call, "rt_w1f_clone_u8v", dst, dlen, sb]]],
                                [dp, i64, ['+', ['+', ['val->i64', out], 11], doff]],
                                [o2, i64, ['+', ['val->i64', offs], 11]],
                                [p2, i64, ['+', ['val->i64', spec], 11]],
                                [ptrs, i64, ['ptr->i64', [alloca, 32]]],
                                [done, i64, 0]
                            ],
                            ['$x1', 39, [[0, s0], [8, s1], [16, s2], [24, s3]]],
                            [
                                impl,
                                [
                                    wasm32,
                                    [
                                        'if',
                                        ['and', ['>=', hw_done, 16], ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 1], 0]],
                                        [progn, ['set!', done, hw_done], [call, "rt_r4_macc_u8_hw", dp, ptrs, p2, done, 1]]
                                    ]
                                ],
                                [windows, [progn]],
                                [
                                    aarch64,
                                    [
                                        'if',
                                        ['and', ['>=', hw_done, 16], ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 4], 0]],
                                        [progn, ['set!', done, hw_done], [call, "rt_r4_macc_u8_hw", dp, ptrs, p2, done, 1]]
                                    ]
                                ],
                                [
                                    portable,
                                    [
                                        'if',
                                        ['>=', hw_done, 16],
                                        [
                                            'let',
                                            [[fl, i64, [call, "rt_w1f_media_hw_flags"]]],
                                            [
                                                'if',
                                                ['!=', ['and', fl, 4], 0],
                                                [progn, ['set!', done, hw_done], [call, "rt_r4_macc_u8_hw", dp, ptrs, p2, done, 2]],
                                                [
                                                    'if',
                                                    ['and', ['!=', ['and', fl, 8], 0], ['==', wide, 0]],
                                                    [progn, ['set!', done, hw_done], [call, "rt_r4_macc_u8_hw", dp, ptrs, p2, done, 1]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['if', ['<', done, cnt], ['call-void', "rt_w1f_u8_macc_sw", dp, ptrs, p2, done, ['-', cnt, done]]],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1f_resample_h_sw",
            [[dp, i64], [sp, i64], [tidx, i64], [tw, i64], [toff, i64], [pp, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    ['$x1', 36, [[ocnt, pp, 0], [ch, pp, 8], [mode, pp, 16], [rbias, pp, 24], [sdiv, pp, 32]]],
                    [d, i64, 0]
                ],
                [
                    while,
                    ['<', d, ocnt],
                    [
                        'let',
                        [
                            [t0, i64, [load, i64, ['i64->ptr', toff], [shl, d, 3]]],
                            [t1, i64, [load, i64, ['i64->ptr', toff], [shl, ['+', d, 1], 3]]],
                            [c, i64, 0]
                        ],
                        [
                            while,
                            ['<', c, ch],
                            [
                                'let',
                                [[sum, i64, 0], [true, i64, t0]],
                                [
                                    while,
                                    ['<', true, t1],
                                    [
                                        'let*',
                                        [
                                            [ti, i64, [load, i64, ['i64->ptr', tidx], [shl, true, 3]]],
                                            [w, i64, [load, i64, ['i64->ptr', tw], [shl, true, 3]]],
                                            [px, i64, [zext, i64, [load, i8, ['i64->ptr', sp], ['+', ['*', ti, ch], c]]]]
                                        ],
                                        ['set!', sum, ['+', sum, ['*', w, px]]]
                                    ],
                                    ['set!', true, ['+', true, 1]]
                                ],
                                [
                                    'let*',
                                    [
                                        [
                                            res,
                                            i64,
                                            ['if', ['==', mode, 0], [sar, ['+', sum, rbias], sdiv], [udiv, ['+', [shl, sum, 8], rbias], sdiv]]
                                        ],
                                        [
                                            cl,
                                            i64,
                                            ['if', ['<', res, -2147483648], -2147483648, ['if', ['>', res, 2147483647], 2147483647, res]]
                                        ]
                                    ],
                                    [store, i32, ['i64->ptr', dp], [shl, ['+', ['*', d, ch], c], 2], [trunc, i32, cl]]
                                ]
                            ],
                            ['set!', c, ['+', c, 1]]
                        ]
                    ],
                    ['set!', d, ['+', d, 1]]
                ]
            ]
        ]
    ].

%% Wave 1 fd/media/u8-vec AIR routine bundle part 15.
% local
xa_air_rt_w1f_part_15() ->
    [
        [
            routine,
            "rt_w1f_resample_h_chk",
            3,
            [
                [ocnt, i64],
                [mode, i64],
                [max_px, i64],
                [tidx, i64],
                [tw, i64],
                [toff, i64],
                [min_t, i64],
                [sb, i64]
            ],
            ocnt,
            d,
            0,
            [shl, ['+', d, 1], 3],
            [shl, d, 3],
            [
                'let*',
                [
                    [ti, i64, [load, i64, ['i64->ptr', tidx], [shl, true, 3]]],
                    [w, i64, [load, i64, ['i64->ptr', tw], [shl, true, 3]]],
                    [aw, i64, ['if', ['<', w, 0], ['-', 0, w], w]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['<', ti, 0],
                        ['u>=', ti, max_px],
                        ['u>', aw, 1048576],
                        ['and', ['==', mode, 1], ['<', w, 0]]
                    ],
                    [ret, -1]
                ],
                ['set!', saw, ['+', saw, aw]],
                ['if', ['u>', saw, 1073741824], [ret, -1]]
            ]
        ],
        [
            routine,
            "rt_w1f_resample_h",
            [
                [dst16, val],
                [doff_v, val],
                [src, val],
                [soff_v, val],
                [tidx, val],
                [tw, val],
                [toff, val],
                [params, val],
                [affine, i64]
            ],
            '->',
            [val],
            [
                'let',
                [['$x1', 44, [[dw, dst16], [sw, src], [iw, tidx], [ww, tw], [ow, toff], [pw, params]]]],
                [
                    'if',
                    ['or', ['!=', ['and', dw, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', dw], -5], 248], 184]],
                    [tailcall, "rt_err_type_val"]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', sw, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', sw], -5], 248], 248]],
                    [tailcall, "rt_w1d_err_not_u8v_val", sw]
                ],
                [
                    'if',
                    ['or', ['$x1', 23, [[iw, 136], [ww, 136], [ow, 136], [pw, 136]]]],
                    [tailcall, "rt_err_type_val"]
                ],
                [
                    'if',
                    ['!=', ['and', ['or', ['val->i64', doff_v], ['val->i64', soff_v]], 7], 0],
                    [tailcall, "rt_prim_oob_val"]
                ],
                ['if', ['!=', [load, i64, ['i64->ptr', pw], 3], 5], [tailcall, "rt_prim_oob_val"]],
                [
                    'let*',
                    [
                        ['$x1', 37, [[doff, doff_v], [soff, soff_v]]],
                        [dlen, i64, [load, i64, ['i64->ptr', dw], 3]],
                        [slen, i64, [load, i64, ['i64->ptr', sw], 3]],
                        [pp, i64, ['+', pw, 11]],
                        ['$x1', 36, [[ocnt, pp, 0], [ch, pp, 8], [mode, pp, 16], [rbias, pp, 24], [sdiv, pp, 32]]],
                        [sb, i64, ['tc-load', sandbox]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['<', ch, 1],
                            ['>', ch, 4],
                            ['<', ocnt, 0],
                            ['<', mode, 0],
                            ['>', mode, 1],
                            ['u>', soff, slen],
                            ['u>', doff, dlen],
                            ['u>', ocnt, [udiv, ['-', dlen, doff], ch]],
                            ['<', rbias, -536870912],
                            ['>', rbias, 536870912],
                            [
                                'if',
                                ['==', mode, 0],
                                ['or', ['<', sdiv, 0], ['>', sdiv, 30]],
                                ['or', ['<', sdiv, 1], ['<', rbias, 0]]
                            ],
                            ['u>=', ocnt, [load, i64, ['i64->ptr', ow], 3]]
                        ],
                        [tailcall, "rt_prim_oob_val"]
                    ],
                    [
                        'let*',
                        [
                            [il, i64, [load, i64, ['i64->ptr', iw], 3]],
                            [wl, i64, [load, i64, ['i64->ptr', ww], 3]],
                            [min_t, i64, ['if', ['<', il, wl], il, wl]],
                            [
                                tot,
                                i64,
                                [
                                    call,
                                    "rt_w1f_resample_h_chk",
                                    ocnt,
                                    mode,
                                    [udiv, ['-', slen, soff], ch],
                                    ['+', iw, 11],
                                    ['+', ww, 11],
                                    ['+', ow, 11],
                                    min_t,
                                    sb
                                ]
                            ]
                        ],
                        ['if', ['<', tot, 0], [tailcall, "rt_prim_oob_val"]],
                        ['if', ['==', ocnt, 0], [ret, dst16]],
                        [
                            'if',
                            ['==', sb, 2],
                            [
                                'let',
                                [[m, i64, ['if', ['u>', tot, ocnt], tot, ocnt]]],
                                [
                                    'if',
                                    ['u>', m, [udiv, 72057594037927935, ch]],
                                    ['call-void', "rt_w1d_sb_charge", 72057594037927935],
                                    ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['*', ch, m], 6]]]
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [
                                    in_p,
                                    i64,
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['!=', affine, 0],
                                            ['!=', sb, 2],
                                            ['==', [call, "rt_w1d_vec_writable", ['-', ['val->i64', dst16], 5]], 1]
                                        ],
                                        1,
                                        0
                                    ]
                                ],
                                [out, val, ['if', ['!=', in_p, 0], dst16, [call, "rt_w1f_clone_i32v", dst16, dlen, sb]]],
                                [dp, i64, ['+', ['+', ['val->i64', out], 11], [shl, doff, 2]]],
                                [sp, i64, ['+', ['+', ['val->i64', src], 11], soff]],
                                ['$x1', 46, [[ip2, tidx], [wp2, tw], [op2, toff], [pp2, params]]],
                                [ran_hw, i64, 0]
                            ],
                            [
                                impl,
                                [
                                    wasm32,
                                    [
                                        'if',
                                        ['and', ['==', ch, 4], ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 1], 0]],
                                        [progn, [call, "rt_r4_resample_h_hw", dp, sp, ip2, wp2, op2, pp2], ['set!', ran_hw, 1]]
                                    ]
                                ],
                                [windows, [progn]],
                                [
                                    portable,
                                    [
                                        'if',
                                        ['and', ['==', ch, 4], ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 4], 0]],
                                        [progn, [call, "rt_r4_resample_h_hw", dp, sp, ip2, wp2, op2, pp2], ['set!', ran_hw, 1]]
                                    ]
                                ]
                            ],
                            ['if', ['==', ran_hw, 0], ['call-void', "rt_w1f_resample_h_sw", dp, sp, ip2, wp2, op2, pp2]],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1f_resample_v16_sw",
            [[dp, i64], [hp, i64], [hstr, i64], [tidx, i64], [tw, i64], [desc, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [
                        '$x1',
                        36,
                        [
                            [k0, desc, 0],
                            [re, desc, 8],
                            [t0, desc, 16],
                            [t1, desc, 24],
                            [sy0, desc, 32],
                            [mode, desc, 40],
                            [rbias, desc, 48],
                            [sdiv, desc, 56]
                        ]
                    ],
                    [k, i64, k0]
                ],
                [
                    while,
                    ['<', k, re],
                    [
                        'let',
                        [[sum, i64, 0], [true, i64, t0]],
                        [
                            while,
                            ['<', true, t1],
                            [
                                'let*',
                                [
                                    [ty, i64, ['-', [load, i64, ['i64->ptr', tidx], [shl, true, 3]], sy0]],
                                    [w, i64, [load, i64, ['i64->ptr', tw], [shl, true, 3]]],
                                    [hv, i64, [sext, i64, [load, i32, ['i64->ptr', hp], [shl, ['+', ['*', ty, hstr], k], 2]]]]
                                ],
                                ['set!', sum, ['+', sum, ['*', w, hv]]]
                            ],
                            ['set!', true, ['+', true, 1]]
                        ],
                        [
                            'let*',
                            [
                                [num, i64, ['+', sum, rbias]],
                                [v, i64, ['if', ['==', mode, 0], [sar, num, sdiv], ['if', ['<=', num, 0], 0, [udiv, num, sdiv]]]],
                                [cl, i64, ['if', ['<', v, 0], 0, ['if', ['>', v, 255], 255, v]]]
                            ],
                            [store, i8, ['i64->ptr', dp], k, [trunc, i8, cl]]
                        ]
                    ],
                    ['set!', k, ['+', k, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1f_resample_v16_chk",
            3,
            [
                [dh, i64],
                [dw_pos, i64],
                [sy0, i64],
                [y0, i64],
                [h_rows, i64],
                [tidx, i64],
                [tw, i64],
                [toff, i64],
                [min_t, i64],
                [sb, i64]
            ],
            dh,
            r,
            [shl, y0, 3],
            [shl, ['+', ['+', y0, r], 1], 3],
            [shl, ['+', y0, r], 3],
            [
                'let*',
                [
                    [ti, i64, [load, i64, ['i64->ptr', tidx], [shl, true, 3]]],
                    [w, i64, [load, i64, ['i64->ptr', tw], [shl, true, 3]]],
                    [aw, i64, ['if', ['<', w, 0], ['-', 0, w], w]]
                ],
                [
                    'if',
                    ['and', ['!=', dw_pos, 0], ['or', ['<', ti, sy0], ['u>=', ['-', ti, sy0], h_rows]]],
                    [ret, -1]
                ],
                ['if', ['u>', aw, 1048576], [ret, -1]],
                ['set!', saw, ['+', saw, aw]],
                ['if', ['u>', saw, 1073741824], [ret, -1]]
            ]
        ]
    ].

%% Wave 1 fd/media/u8-vec AIR routine bundle part 16.
% local
xa_air_rt_w1f_part_16() ->
    [[routine, "rt_w1f_resample_v16", [
        [dst, val],
        [doff_v, val],
        [hbuf, val],
        [hstr_v, val],
        [tidx, val],
        [tw, val],
        [toff, val],
        [params, val],
        [affine, i64]
    ], '->', [val], [
        'let',
        [['$x1', 44, [[dw, dst], [hw, hbuf], [iw, tidx], [ww, tw], [ow, toff], [pw, params]]]],
        [
            'if',
            ['or', ['!=', ['and', dw, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', dw], -5], 248], 248]],
            [tailcall, "rt_w1d_err_not_u8v_val", dw]
        ],
        [
            'if',
            ['or', ['!=', ['and', hw, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', hw], -5], 248], 184]],
            [tailcall, "rt_err_type_val"]
        ],
        [
            'if',
            ['or', ['$x1', 23, [[iw, 136], [ww, 136], [ow, 136], [pw, 136]]]],
            [tailcall, "rt_err_type_val"]
        ],
        [
            'if',
            ['!=', ['and', ['or', ['val->i64', doff_v], ['val->i64', hstr_v]], 7], 0],
            [tailcall, "rt_prim_oob_val"]
        ],
        ['if', ['!=', [load, i64, ['i64->ptr', pw], 3], 9], [tailcall, "rt_prim_oob_val"]],
        [
            'let*',
            [
                ['$x1', 37, [[doff, doff_v], [hstr, hstr_v]]],
                ['$x1', 36, [[dlen, dw, 3], [hlen, hw, 3], [olen, ow, 3]]],
                [pp, i64, ['+', pw, 11]],
                [
                    '$x1',
                    36,
                    [
                        [dst_w, pp, 0],
                        [dst_h, pp, 8],
                        [ch, pp, 16],
                        [sy0, pp, 24],
                        [y0, pp, 32],
                        [dstr, pp, 40],
                        [mode, pp, 48],
                        [rbias, pp, 56],
                        [sdiv, pp, 64]
                    ]
                ],
                [sb, i64, ['tc-load', sandbox]]
            ],
            [
                'if',
                [
                    'or',
                    ['<', ch, 1],
                    ['>', ch, 4],
                    ['<', dst_w, 0],
                    ['<', dst_h, 0],
                    ['<', sy0, 0],
                    ['<', y0, 0],
                    ['<', mode, 0],
                    ['>', mode, 1],
                    ['u>', doff, dlen],
                    ['<', rbias, -536870912],
                    ['>', rbias, 536870912],
                    ['if', ['==', mode, 0], ['or', ['<', sdiv, 0], ['>', sdiv, 30]], ['<', sdiv, 1]],
                    ['and', ['>', dst_w, 0], ['u>', dst_w, [udiv, 268435456, ch]]],
                    ['u>=', y0, olen],
                    ['u>', dst_h, ['-', ['-', olen, 1], y0]]
                ],
                [tailcall, "rt_prim_oob_val"]
            ],
            [
                'let',
                [[re, i64, ['*', dst_w, ch]]],
                ['if', ['or', ['<', hstr, re], ['<', dstr, re]], [tailcall, "rt_prim_oob_val"]],
                [
                    'if',
                    ['and', ['>', dst_h, 0], ['>', dst_w, 0]],
                    [
                        'if',
                        [
                            'or',
                            ['u>', re, ['-', dlen, doff]],
                            ['u>', ['-', dst_h, 1], [udiv, ['-', ['-', dlen, doff], re], dstr]]
                        ],
                        [tailcall, "rt_prim_oob_val"]
                    ]
                ],
                [
                    'let*',
                    [
                        [
                            h_rows,
                            i64,
                            [
                                'if',
                                ['or', ['==', dst_w, 0], ['u<', hlen, re]],
                                0,
                                ['+', 1, ['if', ['==', hstr, 0], 0, [udiv, ['-', hlen, re], hstr]]]
                            ]
                        ],
                        [il, i64, [load, i64, ['i64->ptr', iw], 3]],
                        [wl, i64, [load, i64, ['i64->ptr', ww], 3]],
                        [min_t, i64, ['if', ['<', il, wl], il, wl]],
                        [
                            tot,
                            i64,
                            [
                                call,
                                "rt_w1f_resample_v16_chk",
                                dst_h,
                                ['if', ['>', dst_w, 0], 1, 0],
                                sy0,
                                y0,
                                h_rows,
                                ['+', iw, 11],
                                ['+', ww, 11],
                                ['+', ow, 11],
                                min_t,
                                sb
                            ]
                        ]
                    ],
                    ['if', ['<', tot, 0], [tailcall, "rt_prim_oob_val"]],
                    ['if', ['or', ['==', dst_h, 0], ['==', dst_w, 0]], [ret, dst]],
                    [
                        'if',
                        ['==', sb, 2],
                        [
                            'let',
                            [[m, i64, ['if', ['u>', tot, dst_h], tot, dst_h]]],
                            [
                                'if',
                                ['u>', m, [udiv, 72057594037927935, re]],
                                ['call-void', "rt_w1d_sb_charge", 72057594037927935],
                                ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['*', re, m], 6]]]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [
                                in_p,
                                i64,
                                [
                                    'if',
                                    [
                                        'and',
                                        ['!=', affine, 0],
                                        ['!=', sb, 2],
                                        ['==', [call, "rt_w1d_vec_writable", ['-', ['val->i64', dst], 5]], 1]
                                    ],
                                    1,
                                    0
                                ]
                            ],
                            [out, val, ['if', ['!=', in_p, 0], dst, [call, "rt_w1f_clone_u8v", dst, dlen, sb]]],
                            [dp, i64, ['+', ['+', ['val->i64', out], 11], doff]],
                            ['$x1', 46, [[hp, hbuf], [ip2, tidx], [wp2, tw], [op2, toff]]],
                            [desc, i64, ['ptr->i64', [alloca, 64]]],
                            [use_hw, i64, 0],
                            [r, i64, 0]
                        ],
                        [
                            impl,
                            [
                                wasm32,
                                [
                                    'if',
                                    ['and', ['>=', re, 4], ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 1], 0]],
                                    ['set!', use_hw, 1]
                                ]
                            ],
                            [windows, [progn]],
                            [
                                portable,
                                [
                                    'if',
                                    ['and', ['>=', re, 4], ['!=', ['and', [call, "rt_w1f_media_hw_flags"], 4], 0]],
                                    ['set!', use_hw, 1]
                                ]
                            ]
                        ],
                        ['$x1', 38, [[desc, 32, sy0], [desc, 40, mode], [desc, 48, rbias], [desc, 56, sdiv]]],
                        [
                            while,
                            ['<', r, dst_h],
                            [
                                'let',
                                [
                                    [t0, i64, [load, i64, ['i64->ptr', op2], [shl, ['+', y0, r], 3]]],
                                    [t1, i64, [load, i64, ['i64->ptr', op2], [shl, ['+', ['+', y0, r], 1], 3]]],
                                    [rdp, i64, ['+', dp, ['*', r, dstr]]],
                                    [done, i64, 0]
                                ],
                                [store, i64, ['i64->ptr', desc], 16, t0],
                                [store, i64, ['i64->ptr', desc], 24, t1],
                                [
                                    'if',
                                    ['!=', use_hw, 0],
                                    [
                                        progn,
                                        ['set!', done, ['and', re, -4]],
                                        [store, i64, ['i64->ptr', desc], 0, 0],
                                        [store, i64, ['i64->ptr', desc], 8, done],
                                        [call, "rt_r4_resample_v16_hw", rdp, hp, hstr, ip2, wp2, desc]
                                    ]
                                ],
                                [
                                    'if',
                                    ['<', done, re],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', desc], 0, done],
                                        [store, i64, ['i64->ptr', desc], 8, re],
                                        ['call-void', "rt_w1f_resample_v16_sw", rdp, hp, hstr, ip2, wp2, desc]
                                    ]
                                ]
                            ],
                            ['set!', r, ['+', r, 1]]
                        ],
                        [ret, out]
                    ]
                ]
            ]
        ]
    ]], [
        routine,
        "rt_r4_byte_op_hw",
        [[op, i64], [dst, i64], [a, i64], [b, i64], [cnt, i64], [mode, i64]],
        '->',
        [i64],
        [attrs, noguard, noinline, 'x64-hw-leaf', 'a64-media-hw'],
        [ret, 0]
    ], [
        routine,
        "rt_r4_swizzle4_hw",
        [[dst, i64], [src, i64], [perm, i64], [cnt, i64], [mode, i64]],
        '->',
        [i64],
        [attrs, noguard, noinline, 'x64-hw-leaf', 'a64-media-hw'],
        [ret, 0]
    ], [
        routine,
        "rt_r4_deinterleave_hw",
        [[dst, i64], [dstr, i64], [src, i64], [ch, i64], [cnt, i64], [mode, i64]],
        '->',
        [i64],
        [attrs, noguard, noinline, 'x64-hw-leaf', 'a64-media-hw'],
        [ret, 0]
    ], [
        routine,
        "rt_r4_interleave_hw",
        [[dst, i64], [src, i64], [sstr, i64], [ch, i64], [cnt, i64], [mode, i64]],
        '->',
        [i64],
        [attrs, noguard, noinline, 'x64-hw-leaf', 'a64-media-hw'],
        [ret, 0]
    ], [
        routine,
        "rt_r4_macc_u8_hw",
        [[dst, i64], [ptrs, i64], [spec, i64], [cnt, i64], [mode, i64]],
        '->',
        [i64],
        [attrs, noguard, noinline, 'x64-hw-leaf', 'a64-media-hw'],
        [ret, 0]
    ], [
        routine,
        "rt_r4_resample_h_hw",
        [[dst16, i64], [src, i64], [tidx, i64], [tw, i64], [toff, i64], [params, i64]],
        '->',
        [i64],
        [attrs, noguard, noinline, 'x64-hw-leaf', 'a64-media-hw'],
        [ret, 0]
    ], [
        routine,
        "rt_r4_resample_v16_hw",
        [[dst, i64], [hbuf, i64], [hstr, i64], [tidx, i64], [tw, i64], [desc, i64]],
        '->',
        [i64],
        [attrs, noguard, noinline, 'x64-hw-leaf', 'a64-media-hw'],
        [ret, 0]
    ], [
        routine,
        "rt_w1f_u8_deinterleave_sw",
        [[dp, i64], [dstr, i64], [sp, i64], [ch, i64], [cnt, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [[i, i64, 0]],
            [
                while,
                ['<', i, cnt],
                [
                    'let',
                    [[c, i64, 0], [sb, i64, ['+', sp, ['*', i, ch]]]],
                    [
                        while,
                        ['<', c, ch],
                        [store, i8, ['i64->ptr', ['+', dp, ['*', c, dstr]]], i, [load, i8, ['i64->ptr', sb], c]],
                        ['set!', c, ['+', c, 1]]
                    ]
                ],
                ['set!', i, ['+', i, 1]]
            ]
        ]
    ], [
        routine,
        "rt_w1f_u8_interleave_sw",
        [[dp, i64], [sp, i64], [sstr, i64], [ch, i64], [cnt, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [[i, i64, 0]],
            [
                while,
                ['<', i, cnt],
                [
                    'let',
                    [[c, i64, 0], [db, i64, ['+', dp, ['*', i, ch]]]],
                    [
                        while,
                        ['<', c, ch],
                        [store, i8, ['i64->ptr', db], c, [load, i8, ['i64->ptr', ['+', sp, ['*', c, sstr]]], i]],
                        ['set!', c, ['+', c, 1]]
                    ]
                ],
                ['set!', i, ['+', i, 1]]
            ]
        ]
    ], [routine, "rt_b_u8_vec_byte_op", 4, 0], [routine, "rt_fbip_u8_vec_byte_op", 4, 1], [routine, "rt_b_u8_vec_lut256", 5, lut, "rt_w1f_u8_lut256", 0], [routine, "rt_fbip_u8_vec_lut256", 5, lut, "rt_w1f_u8_lut256", 1], [routine, "rt_b_u8_vec_swizzle4", 5, perm, "rt_w1f_u8_swizzle4", 0], [routine, "rt_fbip_u8_vec_swizzle4", 5, perm, "rt_w1f_u8_swizzle4", 1], [routine, "rt_b_u8_vec_deinterleave", 6, dstr, src, soff, "rt_w1f_u8_deinterleave", 0], [routine, "rt_fbip_u8_vec_deinterleave", 6, dstr, src, soff, "rt_w1f_u8_deinterleave", 1], [routine, "rt_b_u8_vec_interleave", 6, src, soff, sstr, "rt_w1f_u8_interleave", 0], [routine, "rt_fbip_u8_vec_interleave", 6, src, soff, sstr, "rt_w1f_u8_interleave", 1], [routine, "rt_b_u8_vec_macc_u8", 7, 0], [routine, "rt_fbip_u8_vec_macc_u8", 7, 1], [routine, "rt_b_u8_vec_resample_h", 8, dst16, src, soff, "rt_w1f_resample_h", 0], [routine, "rt_fbip_u8_vec_resample_h", 8, dst16, src, soff, "rt_w1f_resample_h", 1], [routine, "rt_b_u8_vec_resample_v16", 8, dst, hbuf, hstr, "rt_w1f_resample_v16", 0], [routine, "rt_fbip_u8_vec_resample_v16", 8, dst, hbuf, hstr, "rt_w1f_resample_v16", 1]].

%% Expand a single `w1_fd` routine item `it` on demand using `tmpls` (called by `'w1f` lazy tag expansion).
xa_air_rt_w1f_expand_one(It, Tmpls) ->
    R = case (al_nth(3, It) =:= '->') of
        true -> It;
        false ->
            E = xa_air_rt_w1f_find(al_nth(2, It), Tmpls),
            al_car(xa_air_rt_sub_rows(
    al_nth(2, E),
    al_nth(1, E),
    [al_cons(al_nth(1, It), al_cdr(al_cdr(al_cdr(It))))],
    nil
))
    end,
    xa_air_rt_w1f_walk(R, nil, nil, Tmpls).

%% Public accessor returning the combined `w1_fd` template table for on-demand `'w1f` lazy expansion.
xa_air_rt_w1f_tmpls() ->
    xa_append_fast(xa_air_rt_w1f_tmpls_1(), xa_air_rt_w1f_tmpls_2()).

%% Zero-body-walk lazy wrapper for `w1_fd` part lists: verbatim `(routine ... -> ...)` headers are wrapped with
%% `(xa-lazy-rt w1f it)` without walking bodies; template-headed items expand only their 1-line routine header.
% local
xa_air_rt_w1f_lazy_expand(Parts, Items, Tmpls, Acc) ->
    case (not (Items =:= nil orelse Items =:= [])) of
        true -> It = al_car(Items),
        R = case (al_nth(3, It) =:= '->') of
            true ->
                R5 = al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(It))))),
                At = case ((is_list(R5) andalso R5 =/= []) andalso
                    al_pairp(al_car(R5)) andalso
                    (al_car(al_car(R5)) =:= attrs)) of
                    true -> al_car(R5);
                    false -> nil
                end,
                Ltag = ['xa-lazy-rt', w1f, It],
                case (At =:= nil orelse At =:= []) of
                    true -> [routine, al_nth(1, It), al_nth(2, It), '->', al_nth(4, It), Ltag];
                    false -> [routine, al_nth(1, It), al_nth(2, It), '->', al_nth(4, It), At, Ltag]
                end;
            false -> xa_air_rt_w1f_expand_one(It, Tmpls)
        end,
        xa_air_rt_w1f_lazy_expand(Parts, al_cdr(Items), Tmpls, al_cons(R, Acc));
        false -> case (Parts =:= nil orelse Parts =:= []) of
            true -> lists:reverse(Acc);
            false -> xa_air_rt_w1f_lazy_expand(al_cdr(Parts), al_car(Parts), Tmpls, Acc)
        end
    end.

%% Returns the 16 `w1_fd` part lists in canonical order.
% local
xa_air_rt_w1f_parts() ->
    [
        xa_air_rt_w1f_part_01(),
        xa_air_rt_w1f_part_02(),
        xa_air_rt_w1f_part_03(),
        xa_air_rt_w1f_part_04(),
        xa_air_rt_w1f_part_05(),
        xa_air_rt_w1f_part_06(),
        xa_air_rt_w1f_part_07(),
        xa_air_rt_w1f_part_08(),
        xa_air_rt_w1f_part_09(),
        xa_air_rt_w1f_part_10(),
        xa_air_rt_w1f_part_11(),
        xa_air_rt_w1f_part_12(),
        xa_air_rt_w1f_part_13(),
        xa_air_rt_w1f_part_14(),
        xa_air_rt_w1f_part_15(),
        xa_air_rt_w1f_part_16()
    ].

%% Assembles all fd I/O, CRC32C, IEEE CRC-32, Adler-32, u8-vec word/copy/fill, and R4 byte-lane routines into one flat list.
xa_air_rt_w1f_routines() ->
    Tmpls = xa_air_rt_w1f_tmpls(),
    xa_append_fast(
        xa_air_rt_w1f_expand(xa_air_rt_w1f_parts(), nil, Tmpls, nil),
        xa_air_rt_w1r5_routines()
    ).

%% Lazy variant keeping verbatim `w1_fd` routine bodies unwalked until actually reachable.
xa_air_rt_w1f_routines_lazy() ->
    Tmpls = xa_air_rt_w1f_tmpls(),
    xa_append_fast(
        xa_air_rt_w1f_lazy_expand(xa_air_rt_w1f_parts(), nil, Tmpls, nil),
        xa_air_rt_w1r5_routines()
    ).

%% Alien semantics helpers

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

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

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.


% [Alien pure view (erlang) | 10 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1d_blake2b_data/0, xa_air_rt_w1d_blake2b_routines/0]).

%% RFC 7693 Section 2.6 BLAKE2b IV[0..7] as (low32 high32) halves (Stage-0 stays in 61-bit fixnums).
% local
xa_air_rt_w1d_b2b_iv_halves() ->
    [
        [4089235720, 1779033703],
        [2227873595, 3144134277],
        [4271175723, 1013904242],
        [1595750129, 2773480762],
        [2917565137, 1359893119],
        [725511199, 2600822924],
        [4215389547, 528734635],
        [327033209, 1541459225]
    ].

%% Serialize a list of (low32 high32) 64-bit word pairs into little-endian bytes for static .rodata.
% local
xa_air_rt_w1d_b2b_u64_bytes(Hs, Acc) ->
    case (Hs =:= nil orelse Hs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Hs),
            Lo = al_car(P),
            Hi = al_car(al_cdr(P)),
            xa_air_rt_w1d_b2b_u64_bytes(
                al_cdr(Hs),
                [((Hi bsr 24) band 255) | [((Hi bsr 16) band 255) | [((Hi bsr 8) band 255) | [(Hi band 255) | [((Lo bsr 24) band 255) | [((Lo bsr 16) band 255) | [((Lo bsr 8) band 255) | al_cons((Lo band 255), Acc)]]]]]]]
            )
    end.

%% Static BLAKE2b data: 64-byte little-endian IV table and parameter validation error message.
xa_air_rt_w1d_blake2b_data() ->
    [
        [data, "rt_d_blake2b_iv", "raw", xa_air_rt_w1d_b2b_u64_bytes(xa_air_rt_w1d_b2b_iv_halves(), nil)],
        [
            data,
            "rt_d_blake2b_bad",
            "string",
            "bytes-blake2b: invalid out-len (1..64), key (0..64), salt (0..16), or personal (0..16)\n"
        ]
    ].

%% RFC 7693 Section 2.7 message-word permutation rows for rounds 0..11 (rows 10 and 11 repeat 0 and 1).
% local
xa_air_rt_w1d_b2b_sigma() ->
    [
        [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
        [14, 10, 4, 8, 9, 15, 13, 6, 1, 12, 0, 2, 11, 7, 5, 3],
        [11, 8, 12, 0, 5, 2, 15, 13, 10, 14, 3, 6, 7, 1, 9, 4],
        [7, 9, 3, 1, 13, 12, 11, 14, 2, 6, 5, 10, 4, 0, 15, 8],
        [9, 0, 5, 7, 2, 4, 10, 15, 14, 1, 11, 12, 6, 8, 3, 13],
        [2, 12, 6, 10, 0, 11, 8, 3, 4, 13, 7, 5, 15, 14, 1, 9],
        [12, 5, 1, 15, 14, 13, 4, 10, 0, 7, 6, 3, 9, 2, 8, 11],
        [13, 11, 7, 14, 12, 1, 3, 9, 5, 0, 15, 4, 8, 6, 2, 10],
        [6, 15, 14, 9, 11, 3, 0, 8, 12, 2, 13, 7, 1, 4, 10, 5],
        [10, 2, 8, 4, 7, 6, 1, 5, 15, 11, 9, 14, 3, 12, 13, 0],
        [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
        [14, 10, 4, 8, 9, 15, 13, 6, 1, 12, 0, 2, 11, 7, 5, 3]
    ].

%% Emit one RFC 7693 G(v, a, b, c, d, m[mx], m[my]) quarter-round; two-step rotates match xa-air-rotl-match.
% local
xa_air_rt_w1d_b2b_g(Va, Vb, Vc, Vd, Mx, My) ->
    [
        ['set!', Va, ['+', ['+', Va, Vb], [load, i64, bp, (Mx * 8)]]],
        ['set!', Vd, ['xor', Vd, Va]],
        ['set!', Vd, ['or', [shr, Vd, 32], [shl, Vd, 32]]],
        ['set!', Vc, ['+', Vc, Vd]],
        ['set!', Vb, ['xor', Vb, Vc]],
        ['set!', Vb, ['or', [shr, Vb, 24], [shl, Vb, 40]]],
        ['set!', Va, ['+', ['+', Va, Vb], [load, i64, bp, (My * 8)]]],
        ['set!', Vd, ['xor', Vd, Va]],
        ['set!', Vd, ['or', [shr, Vd, 16], [shl, Vd, 48]]],
        ['set!', Vc, ['+', Vc, Vd]],
        ['set!', Vb, ['xor', Vb, Vc]],
        ['set!', Vb, ['or', [shr, Vb, 63], [shl, Vb, 1]]]
    ].

%% Emit all eight G quarter-rounds (four column, four diagonal) for one SIGMA row.
% local
xa_air_rt_w1d_b2b_round(Row) ->
    _Th1 = xa_air_rt_w1d_b2b_g(v3, v4, v9, v14, al_nth(14, Row), al_nth(15, Row)),
    _Th2 = xa_append_fast(xa_air_rt_w1d_b2b_g(v2, v7, v8, v13, al_nth(12, Row), al_nth(13, Row)), _Th1),
    _Th3 = xa_append_fast(xa_air_rt_w1d_b2b_g(v1, v6, v11, v12, al_nth(10, Row), al_nth(11, Row)), _Th2),
    _Th4 = xa_append_fast(xa_air_rt_w1d_b2b_g(v0, v5, v10, v15, al_nth(8, Row), al_nth(9, Row)), _Th3),
    _Th5 = xa_append_fast(xa_air_rt_w1d_b2b_g(v3, v7, v11, v15, al_nth(6, Row), al_nth(7, Row)), _Th4),
    _Th6 = xa_append_fast(xa_air_rt_w1d_b2b_g(v2, v6, v10, v14, al_nth(4, Row), al_nth(5, Row)), _Th5),
    _Th7 = xa_append_fast(xa_air_rt_w1d_b2b_g(v1, v5, v9, v13, al_nth(2, Row), al_nth(3, Row)), _Th6),
    xa_append_fast(xa_air_rt_w1d_b2b_g(v0, v4, v8, v12, al_nth(0, Row), al_nth(1, Row)), _Th7).

%% Flatten all twelve unrolled BLAKE2b rounds in order with compile-time constant message offsets.
% local
xa_air_rt_w1d_b2b_rounds(Rows, Acc) ->
    case (Rows =:= nil orelse Rows =:= []) of
        true -> Acc;
        false -> xa_air_rt_w1d_b2b_rounds(al_cdr(Rows), xa_append_fast(Acc, xa_air_rt_w1d_b2b_round(al_car(Rows))))
    end.

%% Fully unrolled constant-time 12-round RFC 7693 compression function `rt_w1d_blake2b_compress`.
% local
xa_air_rt_w1d_blake2b_compress_routine() ->
    Rounds = xa_air_rt_w1d_b2b_rounds(xa_air_rt_w1d_b2b_sigma(), nil),
    [
        routine,
        "rt_w1d_blake2b_compress",
        [[st, ptr], [blk, i64], [t0, i64], [t1, i64], [f0, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let*',
            [
                [bp, ptr, ['i64->ptr', blk]],
                [iv, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_blake2b_iv"]]]],
                [v0, i64, [load, i64, st, 0]],
                [v1, i64, [load, i64, st, 8]],
                [v2, i64, [load, i64, st, 16]],
                [v3, i64, [load, i64, st, 24]],
                [v4, i64, [load, i64, st, 32]],
                [v5, i64, [load, i64, st, 40]],
                [v6, i64, [load, i64, st, 48]],
                [v7, i64, [load, i64, st, 56]],
                [v8, i64, [load, i64, iv, 0]],
                [v9, i64, [load, i64, iv, 8]],
                [v10, i64, [load, i64, iv, 16]],
                [v11, i64, [load, i64, iv, 24]],
                [v12, i64, ['xor', [load, i64, iv, 32], t0]],
                [v13, i64, ['xor', [load, i64, iv, 40], t1]],
                [v14, i64, ['xor', [load, i64, iv, 48], f0]],
                [v15, i64, [load, i64, iv, 56]]
            ],
            al_cons(progn, Rounds),
            [store, i64, st, 0, ['xor', [load, i64, st, 0], ['xor', v0, v8]]],
            [store, i64, st, 8, ['xor', [load, i64, st, 8], ['xor', v1, v9]]],
            [store, i64, st, 16, ['xor', [load, i64, st, 16], ['xor', v2, v10]]],
            [store, i64, st, 24, ['xor', [load, i64, st, 24], ['xor', v3, v11]]],
            [store, i64, st, 32, ['xor', [load, i64, st, 32], ['xor', v4, v12]]],
            [store, i64, st, 40, ['xor', [load, i64, st, 40], ['xor', v5, v13]]],
            [store, i64, st, 48, ['xor', [load, i64, st, 48], ['xor', v6, v14]]],
            [store, i64, st, 56, ['xor', [load, i64, st, 56], ['xor', v7, v15]]]
        ]
    ].

%% BLAKE2b multi-block driver and builtin entrypoints (`bytes-blake2b` and `bytes-blake2b-param`).
% local
xa_air_rt_w1d_blake2b_drivers() ->
    [
        [
            routine,
            "rt_w1d_blake2b_zero128",
            [[p, ptr]],
            '->',
            nil,
            [attrs, noguard],
            [store, i64, p, 0, 0],
            [store, i64, p, 8, 0],
            [store, i64, p, 16, 0],
            [store, i64, p, 24, 0],
            [store, i64, p, 32, 0],
            [store, i64, p, 40, 0],
            [store, i64, p, 48, 0],
            [store, i64, p, 56, 0],
            [store, i64, p, 64, 0],
            [store, i64, p, 72, 0],
            [store, i64, p, 80, 0],
            [store, i64, p, 88, 0],
            [store, i64, p, 96, 0],
            [store, i64, p, 104, 0],
            [store, i64, p, 112, 0],
            [store, i64, p, 120, 0]
        ],
        [
            routine,
            "rt_w1d_blake2b_raw",
            [[od, i64], [ok, i64], [os, i64], [op, i64], [oo, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [dlen, i64, [load, i64, ['i64->ptr', od], 8]],
                    [klen, i64, [load, i64, ['i64->ptr', ok], 8]],
                    [slen, i64, [load, i64, ['i64->ptr', os], 8]],
                    [plen, i64, [load, i64, ['i64->ptr', op], 8]],
                    [olen, i64, [load, i64, ['i64->ptr', oo], 8]],
                    [iv, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_blake2b_iv"]]]],
                    [scr, ptr, [alloca, 192]],
                    [st, ptr, scr],
                    [blk, ptr, ['ptr+', scr, 64]],
                    [t0, i64, 0],
                    [t1, i64, 0]
                ],
                [store, i64, st, 0, ['xor', [load, i64, iv, 0], ['or', ['or', olen, [shl, klen, 8]], 16842752]]],
                [store, i64, st, 8, [load, i64, iv, 8]],
                [store, i64, st, 16, [load, i64, iv, 16]],
                [store, i64, st, 24, [load, i64, iv, 24]],
                [store, i64, st, 32, [load, i64, iv, 32]],
                [store, i64, st, 40, [load, i64, iv, 40]],
                [store, i64, st, 48, [load, i64, iv, 48]],
                [store, i64, st, 56, [load, i64, iv, 56]],
                [
                    'if',
                    ['>', slen, 0],
                    [
                        progn,
                        [store, i64, blk, 0, 0],
                        [store, i64, blk, 8, 0],
                        [memcpy, blk, ['i64->ptr', ['+', os, 16]], slen],
                        [store, i64, st, 32, ['xor', [load, i64, st, 32], [load, i64, blk, 0]]],
                        [store, i64, st, 40, ['xor', [load, i64, st, 40], [load, i64, blk, 8]]]
                    ]
                ],
                [
                    'if',
                    ['>', plen, 0],
                    [
                        progn,
                        [store, i64, blk, 0, 0],
                        [store, i64, blk, 8, 0],
                        [memcpy, blk, ['i64->ptr', ['+', op, 16]], plen],
                        [store, i64, st, 48, ['xor', [load, i64, st, 48], [load, i64, blk, 0]]],
                        [store, i64, st, 56, ['xor', [load, i64, st, 56], [load, i64, blk, 8]]]
                    ]
                ],
                [
                    'if',
                    ['>', klen, 0],
                    [
                        progn,
                        ['call-void', "rt_w1d_blake2b_zero128", blk],
                        [memcpy, blk, ['i64->ptr', ['+', ok, 16]], klen],
                        ['set!', t0, 128],
                        [
                            'if',
                            ['==', dlen, 0],
                            ['call-void', "rt_w1d_blake2b_compress", st, ['ptr->i64', blk], 128, 0, -1],
                            ['call-void', "rt_w1d_blake2b_compress", st, ['ptr->i64', blk], 128, 0, 0]
                        ]
                    ]
                ],
                [
                    'if',
                    ['or', ['>', dlen, 0], ['==', klen, 0]],
                    [
                        'let',
                        [[pos, i64, 0], [dp, i64, ['+', od, 16]]],
                        [
                            while,
                            ['>', ['-', dlen, pos], 128],
                            [
                                'let',
                                [[nt0, i64, ['+', t0, 128]]],
                                ['set!', t1, ['+', t1, [select, ['u<', nt0, t0], 1, 0]]],
                                ['set!', t0, nt0]
                            ],
                            ['call-void', "rt_w1d_blake2b_compress", st, ['+', dp, pos], t0, t1, 0],
                            ['set!', pos, ['+', pos, 128]]
                        ],
                        [
                            'let*',
                            [['rem', i64, ['-', dlen, pos]], [nt0, i64, ['+', t0, 'rem']]],
                            ['set!', t1, ['+', t1, [select, ['u<', nt0, t0], 1, 0]]],
                            ['set!', t0, nt0],
                            [
                                'if',
                                ['==', 'rem', 128],
                                ['call-void', "rt_w1d_blake2b_compress", st, ['+', dp, pos], t0, t1, -1],
                                [
                                    progn,
                                    ['call-void', "rt_w1d_blake2b_zero128", blk],
                                    ['if', ['>', 'rem', 0], [memcpy, blk, ['i64->ptr', ['+', dp, pos]], 'rem']],
                                    ['call-void', "rt_w1d_blake2b_compress", st, ['ptr->i64', blk], t0, t1, -1]
                                ]
                            ]
                        ]
                    ]
                ],
                [memcpy, ['i64->ptr', ['+', oo, 16]], st, olen],
                ['call-void', "rt_w1d_aead_zero_buf", scr, 192],
                ['call-void', "rt_w1d_blake2b_compress", st, ['ptr->i64', blk], 0, 0, 0],
                ['call-void', "rt_w1d_aead_zero_buf", st, 64]
            ]
        ],
        [
            routine,
            "rt_b_bytes_blake2b_param",
            [[data, val], [olen_v, val], [key, val], [salt, val], [pers, val]],
            '->',
            [val],
            [
                'let',
                [
                    [wd, i64, ['val->i64', data]],
                    [wo, i64, ['val->i64', olen_v]],
                    [wk, i64, ['val->i64', key]],
                    [ws, i64, ['val->i64', salt]],
                    [wp, i64, ['val->i64', pers]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wd, 7], 2],
                        ['!=', ['and', wk, 7], 2],
                        ['!=', ['and', ws, 7], 2],
                        ['!=', ['and', wp, 7], 2]
                    ],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                ['if', ['!=', ['and', wo, 7], 0], [tailcall, "rt_w1d_err_not_num_val"]],
                [
                    'let',
                    [
                        [olen, i64, [sar, wo, 3]],
                        [dlen, i64, [load, i64, ['i64->ptr', ['-', wd, 2]], 8]],
                        [klen, i64, [load, i64, ['i64->ptr', ['-', wk, 2]], 8]],
                        [slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        [plen, i64, [load, i64, ['i64->ptr', ['-', wp, 2]], 8]]
                    ],
                    [
                        'if',
                        ['or', ['u>', ['-', olen, 1], 63], ['u>', klen, 64], ['u>', slen, 16], ['u>', plen, 16]],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_blake2b_bad"]], [ret, [nil]]]
                    ],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        ['call-void', "rt_w1d_sb_charge", ['+', ['+', 1, [select, ['>', klen, 0], 1, 0]], [shr, dlen, 7]]]
                    ],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc", olen]],
                            [od, i64, ['-', ['val->i64', data], 2]],
                            [ok, i64, ['-', ['val->i64', key], 2]],
                            [os, i64, ['-', ['val->i64', salt], 2]],
                            [op, i64, ['-', ['val->i64', pers], 2]],
                            [oo, i64, ['-', ['val->i64', out], 2]]
                        ],
                        ['call-void', "rt_w1d_blake2b_raw", od, ok, os, op, oo],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_blake2b",
            [[data, val], [olen_v, val], [key, val]],
            '->',
            [val],
            [
                tailcall,
                "rt_b_bytes_blake2b_param",
                data,
                olen_v,
                key,
                [data, "rt_d_empty"],
                [data, "rt_d_empty"]
            ]
        ]
    ].

%% Complete BLAKE2b routine list merged into `xa-air-rt-w1d-routines`.
xa_air_rt_w1d_blake2b_routines() ->
    al_cons(xa_air_rt_w1d_blake2b_compress_routine(), xa_air_rt_w1d_blake2b_drivers()).

%% Alien semantics helpers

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


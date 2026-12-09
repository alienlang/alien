% [Alien pure view (erlang) | 9 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1d_sha1_data/0, xa_air_rt_w1d_sha1_routines/0]).

%% Serialize a list of unsigned 32-bit integers into little-endian bytes for static .rodata.
% local
xa_air_rt_w1d_sha1_u32_bytes(Ws, Acc) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> lists:reverse(Acc);
        false ->
            W = al_car(Ws),
            xa_air_rt_w1d_sha1_u32_bytes(
                al_cdr(Ws),
                [((W bsr 24) band 255) | [((W bsr 16) band 255) | [((W bsr 8) band 255) | al_cons((W band 255), Acc)]]]
            )
    end.

%% Static FIPS 180-4 Section 5.3.1 SHA-1 initial hash values H0..H4 in native little-endian u32 order.
xa_air_rt_w1d_sha1_data() ->
    [
        [
            data,
            "rt_d_sha1_iv",
            "raw",
            xa_air_rt_w1d_sha1_u32_bytes([1732584193, 4023233417, 2562383102, 271733878, 3285377520], nil)
        ]
    ].

%% Emit the core state-update pair for one SHA-1 round `rnd` using current schedule word `w`.
% local
xa_air_rt_w1d_sha1_step(Rnd, Va, Vb, Vc, Vd, Ve) ->
    Fexpr = case (Rnd < 20) of
        true -> ['xor', Vd, ['and', Vb, ['xor', Vc, Vd]]];
        false -> case (Rnd < 40) of
            true -> ['xor', Vb, ['xor', Vc, Vd]];
            false -> case (Rnd < 60) of
                true -> ['or', ['and', Vb, Vc], ['and', Vd, ['or', Vb, Vc]]];
                false -> ['xor', Vb, ['xor', Vc, Vd]]
            end
        end
    end,
    Kconst = case (Rnd < 20) of
        true -> 1518500249;
        false -> case (Rnd < 40) of
            true -> 1859775393;
            false -> case (Rnd < 60) of
                true -> -1894007588;
                false -> -899497514
            end
        end
    end,
    [
        ['set!', Ve, ['+', ['+', ['+', Ve, [rotr32, Va, 27]], ['+', Fexpr, Kconst]], w]],
        ['set!', Vb, [rotr32, Vb, 2]]
    ].

%% Emit cyclic 16-word message-schedule expansion and state update for SHA-1 round `rnd` in 16..79.
% local
xa_air_rt_w1d_sha1_sched_step(Rnd, Va, Vb, Vc, Vd, Ve) ->
    S = (Rnd band 15),
    I2 = ((S + 2) band 15),
    I8 = ((S + 8) band 15),
    I13 = ((S + 13) band 15),
    Wload = [
        'set!',
        w,
        [
            rotr32,
            [
                'xor',
                ['xor', [zext, i64, [load, i32, wp, (I13 * 4)]], [zext, i64, [load, i32, wp, (I8 * 4)]]],
                ['xor', [zext, i64, [load, i32, wp, (I2 * 4)]], [zext, i64, [load, i32, wp, (S * 4)]]]
            ],
            31
        ]
    ],
    Step = xa_air_rt_w1d_sha1_step(Rnd, Va, Vb, Vc, Vd, Ve),
    case (Rnd < 77) of
        true -> [Wload | al_cons([store, i32, wp, (S * 4), [trunc, i32, w]], Step)];
        false -> al_cons(Wload, Step)
    end.

%% Flatten all 80 unrolled SHA-1 rounds while rotating the five working variable names each step.
% local
xa_air_rt_w1d_sha1_rounds(Rnd, Stvars, Acc) ->
    case (Rnd >= 80) of
        true -> Acc;
        false ->
            Va = al_nth(0, Stvars),
            Vb = al_nth(1, Stvars),
            Vc = al_nth(2, Stvars),
            Vd = al_nth(3, Stvars),
            Ve = al_nth(4, Stvars),
            Nst = [Ve, Va, Vb, Vc, Vd],
            Stmts = case (Rnd < 16) of
                true -> Step = xa_air_rt_w1d_sha1_step(Rnd, Va, Vb, Vc, Vd, Ve),
                case ((Rnd band 1) =:= 0) of
                    true -> [['set!', qw, [bswap64, [load, i64, bp, (Rnd * 4)]]] | [['set!', w, [shr, qw, 32]] | al_cons([store, i32, wp, (Rnd * 4), [trunc, i32, w]], Step)]];
                    false -> [['set!', w, qw] | al_cons([store, i32, wp, (Rnd * 4), [trunc, i32, w]], Step)]
                end;
                false -> xa_air_rt_w1d_sha1_sched_step(Rnd, Va, Vb, Vc, Vd, Ve)
            end,
            xa_air_rt_w1d_sha1_rounds((Rnd + 1), Nst, xa_append_fast(Acc, Stmts))
    end.

%% Fully unrolled constant-time 80-round FIPS 180-4 SHA-1 multi-block compressor `rt_w1d_sha1_compress`.
% local
xa_air_rt_w1d_sha1_compress_routine() ->
    Rounds = xa_air_rt_w1d_sha1_rounds(0, [a, b, c, d, e], nil),
    [
        routine,
        "rt_w1d_sha1_compress",
        [[st, ptr], [blk, i64], [nblks, i64], [wp, ptr]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [[bp, ptr, ['i64->ptr', blk]], ['rem', i64, nblks], [qw, i64, 0], [w, i64, 0]],
            [
                while,
                ['>', 'rem', 0],
                [
                    'let',
                    [
                        [a, i64, [zext, i64, [load, i32, st, 0]]],
                        [b, i64, [zext, i64, [load, i32, st, 4]]],
                        [c, i64, [zext, i64, [load, i32, st, 8]]],
                        [d, i64, [zext, i64, [load, i32, st, 12]]],
                        [e, i64, [zext, i64, [load, i32, st, 16]]]
                    ],
                    al_cons(progn, Rounds),
                    [store, i32, st, 0, [trunc, i32, ['+', [zext, i64, [load, i32, st, 0]], a]]],
                    [store, i32, st, 4, [trunc, i32, ['+', [zext, i64, [load, i32, st, 4]], b]]],
                    [store, i32, st, 8, [trunc, i32, ['+', [zext, i64, [load, i32, st, 8]], c]]],
                    [store, i32, st, 12, [trunc, i32, ['+', [zext, i64, [load, i32, st, 12]], d]]],
                    [store, i32, st, 16, [trunc, i32, ['+', [zext, i64, [load, i32, st, 16]], e]]],
                    ['set!', bp, ['ptr+', bp, 64]],
                    ['set!', 'rem', ['-', 'rem', 1]]
                ]
            ]
        ]
    ].

%% SHA-1 block-zero helper, HW leaf stub, raw driver and `bytes-sha1` builtin entrypoint.
% local
xa_air_rt_w1d_sha1_hash_routines() ->
    [
        [
            routine,
            "rt_sha1_blocks_shani",
            [[st, ptr], [blk, i64], [nblks, i64]],
            '->',
            nil,
            [attrs, noguard, noinline, 'hw-sha1'],
            [ret]
        ],
        [
            routine,
            "rt_w1d_sha1_zero64",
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
            [store, i64, p, 56, 0]
        ],
        [
            routine,
            "rt_w1d_sha1_raw",
            [[mp, i64], [mlen, i64], [op, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [iv, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha1_iv"]]]],
                    [shani, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]], 0]],
                    [scr, ptr, [alloca, 224]],
                    [st, ptr, scr],
                    [wp, ptr, ['ptr+', scr, 24]],
                    [blk, ptr, ['ptr+', scr, 88]],
                    [nfull, i64, [shr, mlen, 6]],
                    ['rem', i64, ['and', mlen, 63]]
                ],
                [store, i64, st, 0, [load, i64, iv, 0]],
                [store, i64, st, 8, [load, i64, iv, 8]],
                [store, i32, st, 16, [load, i32, iv, 16]],
                [
                    'if',
                    ['>', nfull, 0],
                    [
                        'if',
                        ['==', shani, 1],
                        ['call-void', "rt_sha1_blocks_shani", st, mp, nfull],
                        ['call-void', "rt_w1d_sha1_compress", st, mp, nfull, wp]
                    ]
                ],
                ['call-void', "rt_w1d_sha1_zero64", blk],
                ['if', ['>=', 'rem', 56], ['call-void', "rt_w1d_sha1_zero64", ['ptr+', blk, 64]]],
                ['if', ['>', 'rem', 0], [memcpy, blk, ['i64->ptr', ['+', mp, [shl, nfull, 6]]], 'rem']],
                [store, i8, blk, 'rem', [trunc, i8, 128]],
                [
                    'let',
                    [[nb, i64, ['if', ['>=', 'rem', 56], 2, 1]]],
                    [store, i64, blk, ['-', [shl, nb, 6], 8], [bswap64, [shl, mlen, 3]]],
                    [
                        'if',
                        ['==', shani, 1],
                        ['call-void', "rt_sha1_blocks_shani", st, ['ptr->i64', blk], nb],
                        ['call-void', "rt_w1d_sha1_compress", st, ['ptr->i64', blk], nb, wp]
                    ]
                ],
                [
                    'let',
                    [[o, ptr, ['i64->ptr', op]]],
                    [store, i32, o, 0, [bswap32, [load, i32, st, 0]]],
                    [store, i32, o, 4, [bswap32, [load, i32, st, 4]]],
                    [store, i32, o, 8, [bswap32, [load, i32, st, 8]]],
                    [store, i32, o, 12, [bswap32, [load, i32, st, 12]]],
                    [store, i32, o, 16, [bswap32, [load, i32, st, 16]]]
                ],
                [
                    'if',
                    ['==', shani, 1],
                    [
                        progn,
                        [store, i64, st, 0, 0],
                        [store, i64, st, 8, 0],
                        [store, i64, st, 16, 0],
                        ['call-void', "rt_w1d_sha1_zero64", blk],
                        ['if', ['>=', 'rem', 56], ['call-void', "rt_w1d_sha1_zero64", ['ptr+', blk, 64]]]
                    ],
                    ['call-void', "rt_w1d_aead_zero_buf", scr, 224]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_sha1",
            [[data, val]],
            '->',
            [val],
            [
                'let',
                [[wd, i64, ['val->i64', data]]],
                ['if', ['!=', ['and', wd, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, [load, i64, ['i64->ptr', ['-', wd, 2]], 8], 6]]]
                ],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc", 20]],
                        [od, i64, ['-', ['val->i64', data], 2]],
                        [oo, i64, ['-', ['val->i64', out], 2]]
                    ],
                    ['call-void', "rt_w1d_sha1_raw", ['+', od, 16], [load, i64, ['i64->ptr', od], 8], ['+', oo, 16]],
                    [ret, out]
                ]
            ]
        ]
    ].

%% RFC 2104 HMAC-SHA1 raw driver and `bytes-hmac-sha1` builtin entrypoint.
% local
xa_air_rt_w1d_hmac_sha1_routines() ->
    [
        [
            routine,
            "rt_w1d_hmac_sha1_raw",
            [[kp, i64], [klen, i64], [mp, i64], [mlen, i64], [op, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [iv, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha1_iv"]]]],
                    [hcp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_hmac_consts"]]]],
                    [shani, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]], 0]],
                    [ip_c, i64, [load, i64, hcp, 0]],
                    [op_c, i64, [load, i64, hcp, 16]],
                    [scr, ptr, [alloca, 408]],
                    [st, ptr, scr],
                    [wp, ptr, ['ptr+', scr, 24]],
                    [ipad, ptr, ['ptr+', scr, 88]],
                    [blk, ptr, ['ptr+', scr, 152]],
                    [opad, ptr, ['ptr+', scr, 280]],
                    [oblk, ptr, ['ptr+', scr, 344]],
                    [nfull, i64, [shr, mlen, 6]],
                    ['rem', i64, ['and', mlen, 63]],
                    [j, i64, 0]
                ],
                ['call-void', "rt_w1d_sha1_zero64", ipad],
                [
                    'if',
                    ['>', klen, 64],
                    ['call-void', "rt_w1d_sha1_raw", kp, klen, ['ptr->i64', ipad]],
                    ['if', ['>', klen, 0], [memcpy, ipad, ['i64->ptr', kp], klen]]
                ],
                [
                    while,
                    ['<', j, 64],
                    [
                        'let',
                        [[kw, i64, [load, i64, ipad, j]]],
                        [store, i64, opad, j, ['xor', kw, op_c]],
                        [store, i64, ipad, j, ['xor', kw, ip_c]]
                    ],
                    ['set!', j, ['+', j, 8]]
                ],
                [store, i64, st, 0, [load, i64, iv, 0]],
                [store, i64, st, 8, [load, i64, iv, 8]],
                [store, i32, st, 16, [load, i32, iv, 16]],
                ['call-void', "rt_w1d_sha1_zero64", blk],
                ['if', ['>=', 'rem', 56], ['call-void', "rt_w1d_sha1_zero64", ['ptr+', blk, 64]]],
                ['if', ['>', 'rem', 0], [memcpy, blk, ['i64->ptr', ['+', mp, [shl, nfull, 6]]], 'rem']],
                [store, i8, blk, 'rem', [trunc, i8, 128]],
                [
                    'let',
                    [[nb, i64, ['if', ['>=', 'rem', 56], 2, 1]]],
                    [store, i64, blk, ['-', [shl, nb, 6], 8], [bswap64, [shl, ['+', mlen, 64], 3]]],
                    [
                        'if',
                        ['==', shani, 1],
                        [
                            'if',
                            ['==', nfull, 0],
                            ['call-void', "rt_sha1_blocks_shani", st, ['ptr->i64', ipad], ['+', nb, 1]],
                            [
                                progn,
                                ['call-void', "rt_sha1_blocks_shani", st, ['ptr->i64', ipad], 1],
                                ['call-void', "rt_sha1_blocks_shani", st, mp, nfull],
                                ['call-void', "rt_sha1_blocks_shani", st, ['ptr->i64', blk], nb]
                            ]
                        ],
                        [
                            progn,
                            ['call-void', "rt_w1d_sha1_compress", st, ['ptr->i64', ipad], 1, wp],
                            ['if', ['>', nfull, 0], ['call-void', "rt_w1d_sha1_compress", st, mp, nfull, wp]],
                            ['call-void', "rt_w1d_sha1_compress", st, ['ptr->i64', blk], nb, wp]
                        ]
                    ]
                ],
                ['call-void', "rt_w1d_sha1_zero64", oblk],
                [store, i32, oblk, 0, [bswap32, [load, i32, st, 0]]],
                [store, i32, oblk, 4, [bswap32, [load, i32, st, 4]]],
                [store, i32, oblk, 8, [bswap32, [load, i32, st, 8]]],
                [store, i32, oblk, 12, [bswap32, [load, i32, st, 12]]],
                [store, i32, oblk, 16, [bswap32, [load, i32, st, 16]]],
                [store, i8, oblk, 20, [trunc, i8, 128]],
                [store, i64, oblk, 56, [bswap64, 672]],
                [store, i64, st, 0, [load, i64, iv, 0]],
                [store, i64, st, 8, [load, i64, iv, 8]],
                [store, i32, st, 16, [load, i32, iv, 16]],
                [
                    'if',
                    ['==', shani, 1],
                    ['call-void', "rt_sha1_blocks_shani", st, ['ptr->i64', opad], 2],
                    ['call-void', "rt_w1d_sha1_compress", st, ['ptr->i64', opad], 2, wp]
                ],
                [
                    'let',
                    [[o, ptr, ['i64->ptr', op]]],
                    [store, i32, o, 0, [bswap32, [load, i32, st, 0]]],
                    [store, i32, o, 4, [bswap32, [load, i32, st, 4]]],
                    [store, i32, o, 8, [bswap32, [load, i32, st, 8]]],
                    [store, i32, o, 12, [bswap32, [load, i32, st, 12]]],
                    [store, i32, o, 16, [bswap32, [load, i32, st, 16]]]
                ],
                [
                    'if',
                    ['==', shani, 1],
                    [
                        progn,
                        [store, i64, st, 0, 0],
                        [store, i64, st, 8, 0],
                        [store, i64, st, 16, 0],
                        ['call-void', "rt_w1d_sha1_zero64", ipad],
                        ['call-void', "rt_w1d_sha1_zero64", blk],
                        ['if', ['>=', 'rem', 56], ['call-void', "rt_w1d_sha1_zero64", ['ptr+', blk, 64]]],
                        ['call-void', "rt_w1d_sha1_zero64", opad],
                        ['call-void', "rt_w1d_sha1_zero64", oblk]
                    ],
                    ['call-void', "rt_w1d_aead_zero_buf", scr, 408]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_hmac_sha1",
            [[key, val], [msg, val]],
            '->',
            [val],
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
                            [kcost, i64, [select, ['>', klen0, 64], klen0, 0]]
                        ],
                        ['call-void', "rt_w1d_sb_charge", ['+', 2, [shr, ['+', kcost, mlen0], 6]]]
                    ]
                ],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc", 20]],
                        [ok, i64, ['-', ['val->i64', key], 2]],
                        [om, i64, ['-', ['val->i64', msg], 2]],
                        [oo, i64, ['-', ['val->i64', out], 2]]
                    ],
                    [
                        'call-void',
                        "rt_w1d_hmac_sha1_raw",
                        ['+', ok, 16],
                        [load, i64, ['i64->ptr', ok], 8],
                        ['+', om, 16],
                        [load, i64, ['i64->ptr', om], 8],
                        ['+', oo, 16]
                    ],
                    [ret, out]
                ]
            ]
        ]
    ].

%% Complete SHA-1 and HMAC-SHA1 routine list merged into `xa-air-rt-w1d-routines`.
xa_air_rt_w1d_sha1_routines() ->
    al_cons(xa_air_rt_w1d_sha1_compress_routine(), xa_append_fast(xa_air_rt_w1d_sha1_hash_routines(), xa_air_rt_w1d_hmac_sha1_routines())).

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


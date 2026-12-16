% [Alien pure view (erlang) | 17 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1d_sha1_data/0, xa_air_rt_w1d_aes_blk_stubs/1, xa_air_rt_w1d_sha1_routines/0, xa_air_rt_w1d_sha1_routines_lazy/0]).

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

%% Compact constant-time 80-round FIPS 180-4 SHA-1 multi-block SW fallback compressor `rt_w1d_sha1_compress`.
% local
xa_air_rt_w1d_sha1_compress_routine() ->
    [
        routine,
        "rt_w1d_sha1_compress",
        [[st, ptr], ['$x7', blk, nblks], [wp, ptr]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [[bp, ptr, ['i64->ptr', blk]], ['rem', i64, nblks]],
            [
                while,
                ['>', 'rem', 0],
                [
                    '$x9',
                    [
                        a,
                        [zext, i64, [load, i32, st, 0]],
                        b,
                        [zext, i64, [load, i32, st, 4]],
                        c,
                        [zext, i64, [load, i32, st, 8]],
                        d,
                        [zext, i64, [load, i32, st, 12]],
                        e,
                        [zext, i64, [load, i32, st, 16]],
                        rnd,
                        0
                    ],
                    [
                        while,
                        ['<', rnd, 80],
                        [
                            '$x8',
                            [
                                s,
                                ['and', rnd, 15],
                                s4,
                                [shl, s, 2],
                                w,
                                [
                                    'if',
                                    ['<', rnd, 16],
                                    [zext, i64, [bswap32, [load, i32, bp, s4]]],
                                    [
                                        rotr32,
                                        [
                                            'xor',
                                            [
                                                'xor',
                                                [zext, i64, [load, i32, wp, [shl, ['and', ['+', s, 13], 15], 2]]],
                                                [zext, i64, [load, i32, wp, [shl, ['and', ['+', s, 8], 15], 2]]]
                                            ],
                                            [
                                                'xor',
                                                [zext, i64, [load, i32, wp, [shl, ['and', ['+', s, 2], 15], 2]]],
                                                [zext, i64, [load, i32, wp, s4]]
                                            ]
                                        ],
                                        31
                                    ]
                                ],
                                f,
                                [
                                    'if',
                                    ['<', rnd, 20],
                                    ['xor', d, ['and', b, ['xor', c, d]]],
                                    [
                                        'if',
                                        ['<', rnd, 40],
                                        ['xor', b, ['xor', c, d]],
                                        ['if', ['<', rnd, 60], ['or', ['and', b, c], ['and', d, ['or', b, c]]], ['xor', b, ['xor', c, d]]]
                                    ]
                                ],
                                k,
                                [
                                    'if',
                                    ['<', rnd, 20],
                                    1518500249,
                                    ['if', ['<', rnd, 40], 1859775393, ['if', ['<', rnd, 60], -1894007588, -899497514]]
                                ],
                                t0,
                                ['+', ['+', ['+', e, [rotr32, a, 27]], ['+', f, k]], w]
                            ],
                            [store, i32, wp, s4, [trunc, i32, w]],
                            ['$x10', e, d, d, c, c, [rotr32, b, 2], b, a, a, t0],
                            ['$x23', rnd, 1]
                        ]
                    ],
                    [store, i32, st, 0, [trunc, i32, ['+', [zext, i64, [load, i32, st, 0]], a]]],
                    [store, i32, st, 4, [trunc, i32, ['+', [zext, i64, [load, i32, st, 4]], b]]],
                    [store, i32, st, 8, [trunc, i32, ['+', [zext, i64, [load, i32, st, 8]], c]]],
                    [store, i32, st, 12, [trunc, i32, ['+', [zext, i64, [load, i32, st, 12]], d]]],
                    [store, i32, st, 16, [trunc, i32, ['+', [zext, i64, [load, i32, st, 16]], e]]],
                    ['set!', bp, ['ptr+', bp, 64]],
                    ['$x24', 'rem', 1]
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
            [[st, ptr], ['$x7', blk, nblks]],
            '->',
            nil,
            [attrs, noguard, 'no-tc', noinline, 'hw-sha1'],
            [ret]
        ],
        [
            routine,
            "rt_w1d_sha1_zero64",
            [[p, ptr]],
            '->',
            nil,
            [attrs, noguard],
            ['$x3', p, 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0, 56, 0]
        ],
        [
            routine,
            "rt_w1d_sha1_raw",
            [['$x7', mp, mlen, op]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [iv, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha1_iv"]]]],
                    [shani, i64, [call, "rt_w1d_sha256_hw_flag"]],
                    [scr, ptr, [alloca, 224]],
                    [st, ptr, scr],
                    [wp, ptr, ['ptr+', scr, 24]],
                    [blk, ptr, ['ptr+', scr, 88]],
                    ['$x2', nfull, [shr, mlen, 6], 'rem', ['and', mlen, 63]]
                ],
                ['$x3', st, 0, [load, i64, iv, 0], 8, [load, i64, iv, 8]],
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
                ['$x4', blk, 'rem', 128],
                [
                    '$x9',
                    [nb, ['if', ['>=', 'rem', 56], 2, 1]],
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
                        ['$x3', st, 0, 0, 8, 0, 16, 0],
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
                '$x9',
                [wd, ['val->i64', data]],
                ['$x11', ['!=', ['and', wd, 7], 2], ['call-void', "rt_err_not_str"], [ret, [nil]]],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['$x6', ['-', wd, 2], 8], 6]]]
                ],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc", 20]],
                        ['$x2', od, ['-', ['val->i64', data], 2], oo, ['-', ['val->i64', out], 2]]
                    ],
                    ['call-void', "rt_w1d_sha1_raw", ['+', od, 16], ['$x6', od, 8], ['+', oo, 16]],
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
            [['$x7', kp, klen, mp, mlen, op]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [iv, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha1_iv"]]]],
                    [hcp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_hmac_consts"]]]],
                    [
                        '$x2',
                        shani,
                        [call, "rt_w1d_sha256_hw_flag"],
                        ip_c,
                        [load, i64, hcp, 0],
                        op_c,
                        [load, i64, hcp, 16]
                    ],
                    [scr, ptr, [alloca, 408]],
                    [st, ptr, scr],
                    [wp, ptr, ['ptr+', scr, 24]],
                    [ipad, ptr, ['ptr+', scr, 88]],
                    [blk, ptr, ['ptr+', scr, 152]],
                    [opad, ptr, ['ptr+', scr, 280]],
                    [oblk, ptr, ['ptr+', scr, 344]],
                    ['$x2', nfull, [shr, mlen, 6], 'rem', ['and', mlen, 63], j, 0]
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
                        '$x9',
                        [kw, [load, i64, ipad, j]],
                        [store, i64, opad, j, ['xor', kw, op_c]],
                        [store, i64, ipad, j, ['xor', kw, ip_c]]
                    ],
                    ['$x23', j, 8]
                ],
                ['$x3', st, 0, [load, i64, iv, 0], 8, [load, i64, iv, 8]],
                [store, i32, st, 16, [load, i32, iv, 16]],
                ['call-void', "rt_w1d_sha1_zero64", blk],
                ['if', ['>=', 'rem', 56], ['call-void', "rt_w1d_sha1_zero64", ['ptr+', blk, 64]]],
                ['if', ['>', 'rem', 0], [memcpy, blk, ['i64->ptr', ['+', mp, [shl, nfull, 6]]], 'rem']],
                ['$x4', blk, 'rem', 128],
                [
                    '$x9',
                    [nb, ['if', ['>=', 'rem', 56], 2, 1]],
                    [store, i64, blk, ['-', [shl, nb, 6], 8], [bswap64, [shl, ['+', mlen, 64], 3]]],
                    [
                        'if',
                        ['==', shani, 1],
                        [
                            '$x13',
                            nfull,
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
                ['$x4', oblk, 20, 128],
                [store, i64, oblk, 56, [bswap64, 672]],
                ['$x3', st, 0, [load, i64, iv, 0], 8, [load, i64, iv, 8]],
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
                        ['$x3', st, 0, 0, 8, 0, 16, 0],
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
                '$x9',
                [wk, ['val->i64', key], wm, ['val->i64', msg]],
                [
                    '$x11',
                    ['or', ['!=', ['and', wk, 7], 2], ['!=', ['and', wm, 7], 2]],
                    ['call-void', "rt_err_not_str"],
                    [ret, [nil]]
                ],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    [
                        '$x8',
                        [
                            klen0,
                            ['$x6', ['-', wk, 2], 8],
                            mlen0,
                            ['$x6', ['-', wm, 2], 8],
                            kcost,
                            [select, ['>', klen0, 64], klen0, 0]
                        ],
                        ['call-void', "rt_w1d_sb_charge", ['+', 2, [shr, ['+', kcost, mlen0], 6]]]
                    ]
                ],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc", 20]],
                        [
                            '$x2',
                            ok,
                            ['-', ['val->i64', key], 2],
                            om,
                            ['-', ['val->i64', msg], 2],
                            oo,
                            ['-', ['val->i64', out], 2]
                        ]
                    ],
                    [
                        'call-void',
                        "rt_w1d_hmac_sha1_raw",
                        ['+', ok, 16],
                        ['$x6', ok, 8],
                        ['+', om, 16],
                        ['$x6', om, 8],
                        ['+', oo, 16]
                    ],
                    [ret, out]
                ]
            ]
        ]
    ].

%% Generated routine `rt_w1d_aes_dec_planes(rkp, nr, pl)`: constant-time 4-block bitsliced AES decryption in place.
% local
xa_air_rt_w1d_aes_dec_planes_routine() ->
    [
        routine,
        "rt_w1d_aes_dec_planes",
        [[rkp, ptr], [nr, i64], [pl, ptr]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let*',
            [[top, i64, [shl, nr, 6]], [r, i64, ['-', nr, 1]]],
            [store, i64, pl, 0, ['xor', [load, i64, pl, 0], [load, i64, rkp, top]]],
            [store, i64, pl, 8, ['xor', [load, i64, pl, 8], [load, i64, rkp, ['+', top, 8]]]],
            [store, i64, pl, 16, ['xor', [load, i64, pl, 16], [load, i64, rkp, ['+', top, 16]]]],
            [store, i64, pl, 24, ['xor', [load, i64, pl, 24], [load, i64, rkp, ['+', top, 24]]]],
            [store, i64, pl, 32, ['xor', [load, i64, pl, 32], [load, i64, rkp, ['+', top, 32]]]],
            [store, i64, pl, 40, ['xor', [load, i64, pl, 40], [load, i64, rkp, ['+', top, 40]]]],
            [store, i64, pl, 48, ['xor', [load, i64, pl, 48], [load, i64, rkp, ['+', top, 48]]]],
            [store, i64, pl, 56, ['xor', [load, i64, pl, 56], [load, i64, rkp, ['+', top, 56]]]],
            [
                while,
                ['>=', r, 0],
                [
                    'let*',
                    al_cons([ro, i64, [shl, r, 6]], xa_air_rt_w1d_aes_plane_binds("q", 1, 0, nil)),
                    [store, i64, pl, 0, ['xor', ['xor', q7, q5], ['xor', q2, -1]]],
                    [store, i64, pl, 8, ['xor', ['xor', q0, q6], q3]],
                    [store, i64, pl, 16, ['xor', ['xor', q1, q7], ['xor', q4, -1]]],
                    [store, i64, pl, 24, ['xor', ['xor', q2, q0], q5]],
                    [store, i64, pl, 32, ['xor', ['xor', q3, q1], q6]],
                    [store, i64, pl, 40, ['xor', ['xor', q4, q2], q7]],
                    [store, i64, pl, 48, ['xor', ['xor', q5, q3], q0]],
                    [store, i64, pl, 56, ['xor', ['xor', q6, q4], q1]],
                    ['call-void', "rt_w1d_aes_bp_sbox_planes", pl, -1],
                    [
                        'let*',
                        [
                            [s0, i64, [load, i64, pl, 0]],
                            [s1, i64, [load, i64, pl, 8]],
                            [s2, i64, [load, i64, pl, 16]],
                            [s3, i64, [load, i64, pl, 24]],
                            [s4, i64, [load, i64, pl, 32]],
                            [s5, i64, [load, i64, pl, 40]],
                            [s6, i64, [load, i64, pl, 48]],
                            [s7, i64, [load, i64, pl, 56]],
                            [c0, i64, ['xor', ['xor', ['xor', s7, s5], ['xor', s2, -1]], [load, i64, rkp, ro]]],
                            [c1, i64, ['xor', ['xor', ['xor', s0, s6], s3], [load, i64, rkp, ['+', ro, 8]]]],
                            [c2, i64, ['xor', ['xor', ['xor', s1, s7], ['xor', s4, -1]], [load, i64, rkp, ['+', ro, 16]]]],
                            [c3, i64, ['xor', ['xor', ['xor', s2, s0], s5], [load, i64, rkp, ['+', ro, 24]]]],
                            [c4, i64, ['xor', ['xor', ['xor', s3, s1], s6], [load, i64, rkp, ['+', ro, 32]]]],
                            [c5, i64, ['xor', ['xor', ['xor', s4, s2], s7], [load, i64, rkp, ['+', ro, 40]]]],
                            [c6, i64, ['xor', ['xor', ['xor', s5, s3], s0], [load, i64, rkp, ['+', ro, 48]]]],
                            [c7, i64, ['xor', ['xor', ['xor', s6, s4], s1], [load, i64, rkp, ['+', ro, 56]]]]
                        ],
                        [
                            'if',
                            ['>', r, 0],
                            ['let*' | al_cons(xa_append_fast(
                                xa_air_rt_w1d_aes_plane_binds("d", 4, 0, nil),
                                xa_append_fast(
                                    [
                                        [b0, i64, ['xor', c0, d6]],
                                        [b1, i64, ['xor', c1, ['xor', d7, d6]]],
                                        [b2, i64, ['xor', c2, ['xor', d0, d7]]],
                                        [b3, i64, ['xor', c3, ['xor', d1, d6]]],
                                        [b4, i64, ['xor', c4, ['xor', ['xor', d2, d7], d6]]],
                                        [b5, i64, ['xor', c5, ['xor', d3, d7]]],
                                        [b6, i64, ['xor', c6, d4]],
                                        [b7, i64, ['xor', c7, d5]]
                                    ],
                                    xa_append_fast(
                                        xa_air_rt_w1d_aes_plane_binds("v", 3, 0, nil),
                                        [
                                            [t0, i64, ['xor', b0, v0]],
                                            [t1, i64, ['xor', b1, v1]],
                                            [t2, i64, ['xor', b2, v2]],
                                            [t3, i64, ['xor', b3, v3]],
                                            [t4, i64, ['xor', b4, v4]],
                                            [t5, i64, ['xor', b5, v5]],
                                            [t6, i64, ['xor', b6, v6]],
                                            [t7, i64, ['xor', b7, v7]]
                                        ]
                                    )
                                )
                            ), xa_air_rt_w1d_aes_mc_stores(nil, 0, nil))],
                            [
                                progn,
                                [store, i64, pl, 0, c0],
                                [store, i64, pl, 8, c1],
                                [store, i64, pl, 16, c2],
                                [store, i64, pl, 24, c3],
                                [store, i64, pl, 32, c4],
                                [store, i64, pl, 40, c5],
                                [store, i64, pl, 48, c6],
                                [store, i64, pl, 56, c7]
                            ]
                        ]
                    ]
                ],
                ['set!', r, ['-', r, 1]]
            ]
        ]
    ].

%% Portable constant-time bitsliced AES-128/256 inverse block cipher and ECB builtins.
% local
xa_air_rt_w1d_aes_blk_sw() ->
    al_cons(xa_air_rt_w1d_aes_dec_planes_routine(), [
    [
        routine,
        "rt_w1d_aes_dec_sw",
        [[rk, ptr], ['$x7', nr, inp, outp]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [[rkp, ptr, [alloca, 960]], [pl, ptr, [alloca, 64]]],
            ['call-void', "rt_w1d_aes_pack_rk", rk, nr, rkp],
            ['call-void', "rt_w1d_aes_pack1", inp, pl, 0],
            ['call-void', "rt_w1d_aes_dec_planes", rkp, nr, pl],
            ['call-void', "rt_w1d_aes_unpack1", pl, 0, outp],
            ['call-void', "rt_w1d_aead_zero_buf", pl, 64],
            ['call-void', "rt_w1d_aead_zero_buf", rkp, 960]
        ]
    ],
    [
        routine,
        "rt_w1d_aes_ecb_dec_sw_run",
        [['$x7', kp, nr, bp, op]],
        '->',
        nil,
        [attrs, noguard, noinline],
        [
            'let',
            [[rk, ptr, [alloca, 240]]],
            [
                'if',
                ['==', nr, 14],
                ['call-void', "rt_w1d_aes256_expand_sw", kp, rk],
                ['call-void', "rt_w1d_aes128_expand_sw", kp, rk]
            ],
            ['call-void', "rt_w1d_aes_dec_sw", rk, nr, bp, op],
            ['call-void', "rt_w1d_aead_zero_buf", rk, 240]
        ]
    ],
    [
        routine,
        "rt_w1d_aes_ecb_op",
        [[key, val], [blk, val], ['$x7', klen, isdec]],
        '->',
        [val],
        [
            '$x9',
            [wk, ['val->i64', key], wb, ['val->i64', blk]],
            [
                '$x11',
                ['or', ['!=', ['and', wk, 7], 2], ['!=', ['and', wb, 7], 2]],
                ['call-void', "rt_err_not_str"],
                [ret, [nil]]
            ],
            [
                '$x11',
                ['!=', ['$x6', ['-', wk, 2], 8], klen],
                [
                    '$x13',
                    isdec,
                    [
                        'if',
                        ['==', klen, 32],
                        ['call-void', "rt_fatal_str", [data, "rt_d_aes256_ecb_bad_key"]],
                        ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_key"]]
                    ],
                    [
                        'if',
                        ['==', klen, 32],
                        ['call-void', "rt_fatal_str", [data, "rt_d_aes256_dec_bad_key"]],
                        ['call-void', "rt_fatal_str", [data, "rt_d_aes128_dec_bad_key"]]
                    ]
                ],
                [ret, [nil]]
            ],
            [
                '$x11',
                ['!=', ['$x6', ['-', wb, 2], 8], 16],
                [
                    '$x13',
                    isdec,
                    [
                        'if',
                        ['==', klen, 32],
                        ['call-void', "rt_fatal_str", [data, "rt_d_aes256_ecb_bad_blk"]],
                        ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_blk"]]
                    ],
                    [
                        'if',
                        ['==', klen, 32],
                        ['call-void', "rt_fatal_str", [data, "rt_d_aes256_dec_bad_blk"]],
                        ['call-void', "rt_fatal_str", [data, "rt_d_aes128_dec_bad_blk"]]
                    ]
                ],
                [ret, [nil]]
            ],
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 1]],
            [
                'let*',
                [
                    [out, val, [call, "rt_str_alloc", 16]],
                    [
                        '$x2',
                        kp,
                        ['+', ['-', ['val->i64', key], 2], 16],
                        bp,
                        ['+', ['-', ['val->i64', blk], 2], 16],
                        op,
                        ['+', ['-', ['val->i64', out], 2], 16],
                        nr,
                        ['if', ['==', klen, 32], 14, 10],
                        fl,
                        [call, "rt_w1d_aead_hw_flags"]
                    ]
                ],
                [
                    '$x12',
                    ['and', fl, 2],
                    [
                        'let',
                        [[ctx, ptr, [alloca, 40]]],
                        ['$x3', ctx, 0, kp, 8, bp, 16, op, 24, nr, 32, isdec],
                        [call, "rt_aead_aes_ecb_hw", ['ptr->i64', ctx]]
                    ],
                    [
                        progn,
                        [
                            '$x12',
                            isdec,
                            ['call-void', "rt_w1d_aes_ecb_dec_sw_run", kp, nr, bp, op],
                            ['call-void', "rt_w1d_aes_ecb_enc_sw_run", kp, nr, bp, op]
                        ],
                        ['call-void', "rt_w1d_aes_scrub_stack"]
                    ]
                ],
                [ret, out]
            ]
        ]
    ],
    [
        routine,
        "rt_b_bytes_aes256_ecb_block",
        [[key, val], [blk, val]],
        '->',
        [val],
        [tailcall, "rt_w1d_aes_ecb_op", key, blk, 32, 0]
    ],
    [
        routine,
        "rt_b_bytes_aes128_ecb_decrypt_block",
        [[key, val], [blk, val]],
        '->',
        [val],
        [tailcall, "rt_w1d_aes_ecb_op", key, blk, 16, 1]
    ],
    [
        routine,
        "rt_b_bytes_aes256_ecb_decrypt_block",
        [[key, val], [blk, val]],
        '->',
        [val],
        [tailcall, "rt_w1d_aes_ecb_op", key, blk, 32, 1]
    ]
]).

%% AES-128 CBC-MAC and AES-128 CTR32BE runtime builtins (`bytes-aes128-cbc-mac`, `bytes-aes128-ctr32be`).
% local
xa_air_rt_w1d_aes_mode_builtins() ->
    [
        [
            routine,
            "rt_w1d_aes_cbcmac_sw_run",
            [['$x7', kp, bp, blen, op]],
            '->',
            nil,
            [attrs, noguard, noinline],
            [
                'let',
                [
                    [optr, ptr, ['i64->ptr', op]],
                    [rk, ptr, [alloca, 176]],
                    [rkp, ptr, [alloca, 704]],
                    [pl, ptr, [alloca, 64]],
                    [tmp, ptr, [alloca, 16]],
                    [pos, i64, 0]
                ],
                ['call-void', "rt_w1d_aes128_expand_sw", kp, rk],
                ['call-void', "rt_w1d_aes_pack_rk", rk, 10, rkp],
                [
                    while,
                    ['<', pos, blen],
                    [
                        'let',
                        [[cur, ptr, ['i64->ptr', ['+', bp, pos]]]],
                        [
                            '$x3',
                            tmp,
                            0,
                            ['xor', [load, i64, optr, 0], [load, i64, cur, 0]],
                            8,
                            ['xor', [load, i64, optr, 8], [load, i64, cur, 8]]
                        ],
                        ['call-void', "rt_w1d_aes_pack1", ['ptr->i64', tmp], pl, 0],
                        ['call-void', "rt_w1d_aes_enc_planes", rkp, 10, pl],
                        ['call-void', "rt_w1d_aes_unpack1", pl, 0, op]
                    ],
                    ['$x23', pos, 16]
                ],
                ['call-void', "rt_w1d_aead_zero_buf", tmp, 16],
                ['call-void', "rt_w1d_aead_zero_buf", pl, 64],
                ['call-void', "rt_w1d_aead_zero_buf", rkp, 704],
                ['call-void', "rt_w1d_aead_zero_buf", rk, 176]
            ]
        ],
        [
            routine,
            "rt_w1d_aes_ctr_sw_run",
            [['$x7', kp, ivp, dp, dlen, op]],
            '->',
            nil,
            [attrs, noguard, noinline],
            [
                'let',
                [
                    [rk, ptr, [alloca, 176]],
                    [rkp, ptr, [alloca, 704]],
                    [pl, ptr, [alloca, 64]],
                    [ctr, ptr, [alloca, 16]],
                    [ks, ptr, [alloca, 64]],
                    [pos, i64, 0]
                ],
                ['call-void', "rt_w1d_aes128_expand_sw", kp, rk],
                ['call-void', "rt_w1d_aes_pack_rk", rk, 10, rkp],
                [memcpy, ctr, ['i64->ptr', ivp], 16],
                [
                    while,
                    ['<', pos, dlen],
                    [
                        '$x8',
                        ['rem', ['-', dlen, pos], nb0, [shr, ['+', 'rem', 15], 4], nb, ['if', ['>', nb0, 4], 4, nb0], l, 0],
                        [
                            while,
                            ['<', l, nb],
                            ['call-void', "rt_w1d_aes_pack1", ['ptr->i64', ctr], pl, [shl, l, 4]],
                            [
                                store,
                                i32,
                                ctr,
                                12,
                                [bswap32, [trunc, i32, ['+', [zext, i64, [bswap32, [load, i32, ctr, 12]]], 1]]]
                            ],
                            ['$x23', l, 1]
                        ],
                        ['call-void', "rt_w1d_aes_enc_planes", rkp, 10, pl],
                        ['set!', l, 0],
                        [
                            while,
                            ['<', l, nb],
                            ['call-void', "rt_w1d_aes_unpack1", pl, [shl, l, 4], ['+', ['ptr->i64', ks], [shl, l, 4]]],
                            ['$x23', l, 1]
                        ],
                        [
                            '$x9',
                            [chunk, ['if', ['>=', 'rem', 64], 64, 'rem'], j, 0],
                            [
                                while,
                                ['<=', ['+', j, 8], chunk],
                                [
                                    store,
                                    i64,
                                    ['i64->ptr', ['+', op, ['+', pos, j]]],
                                    0,
                                    ['xor', ['$x6', ['+', dp, ['+', pos, j]], 0], [load, i64, ks, j]]
                                ],
                                ['$x23', j, 8]
                            ],
                            [
                                while,
                                ['<', j, chunk],
                                [
                                    '$x4',
                                    ['i64->ptr', ['+', op, ['+', pos, j]]],
                                    0,
                                    ['xor', ['$x5', ['i64->ptr', ['+', dp, ['+', pos, j]]], 0], ['$x5', ks, j]]
                                ],
                                ['$x23', j, 1]
                            ],
                            ['$x23', pos, chunk]
                        ]
                    ]
                ],
                ['call-void', "rt_w1d_aead_zero_buf", ctr, 16],
                ['call-void', "rt_w1d_aead_zero_buf", ks, 64],
                ['call-void', "rt_w1d_aead_zero_buf", pl, 64],
                ['call-void', "rt_w1d_aead_zero_buf", rkp, 704],
                ['call-void', "rt_w1d_aead_zero_buf", rk, 176]
            ]
        ],
        [
            routine,
            "rt_b_bytes_aes128_cbc_mac",
            [[key, val], [iv, val], [blks, val]],
            '->',
            [val],
            [
                '$x9',
                [wk, ['val->i64', key], wi, ['val->i64', iv], wb, ['val->i64', blks]],
                [
                    '$x11',
                    ['or', ['!=', ['and', wk, 7], 2], ['or', ['!=', ['and', wi, 7], 2], ['!=', ['and', wb, 7], 2]]],
                    ['call-void', "rt_err_not_str"],
                    [ret, [nil]]
                ],
                [
                    '$x11',
                    ['!=', ['$x6', ['-', wk, 2], 8], 16],
                    ['call-void', "rt_fatal_str", [data, "rt_d_aes128_cbc_bad_key"]],
                    [ret, [nil]]
                ],
                [
                    '$x9',
                    [ilen, ['$x6', ['-', wi, 2], 8], blen, ['$x6', ['-', wb, 2], 8]],
                    [
                        '$x11',
                        ['!=', ilen, 16],
                        ['call-void', "rt_fatal_str", [data, "rt_d_aes128_cbc_bad_iv"]],
                        [ret, [nil]]
                    ],
                    [
                        '$x11',
                        ['!=', ['and', blen, 15], 0],
                        ['call-void', "rt_fatal_str", [data, "rt_d_aes128_cbc_bad_blks"]],
                        [ret, [nil]]
                    ],
                    [
                        '$x9',
                        [nblks, [shr, blen, 4]],
                        ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, nblks]]],
                        [
                            'let*',
                            [
                                [out, val, [call, "rt_str_alloc", 16]],
                                [
                                    '$x2',
                                    kp,
                                    ['+', ['-', ['val->i64', key], 2], 16],
                                    ivp,
                                    ['+', ['-', ['val->i64', iv], 2], 16],
                                    bp,
                                    ['+', ['-', ['val->i64', blks], 2], 16],
                                    op,
                                    ['+', ['-', ['val->i64', out], 2], 16],
                                    fl,
                                    [call, "rt_w1d_aead_hw_flags"]
                                ]
                            ],
                            [
                                '$x12',
                                ['and', fl, 2],
                                [
                                    'let',
                                    [[ctx, ptr, [alloca, 40]]],
                                    ['$x3', ctx, 0, kp, 8, ivp, 16, bp, 24, nblks, 32, op],
                                    [call, "rt_aead_aes128_cbcmac_hw", ['ptr->i64', ctx]]
                                ],
                                [
                                    progn,
                                    [memcpy, ['i64->ptr', op], ['i64->ptr', ivp], 16],
                                    [
                                        '$x11',
                                        ['>', nblks, 0],
                                        ['call-void', "rt_w1d_aes_cbcmac_sw_run", kp, bp, blen, op],
                                        ['call-void', "rt_w1d_aes_scrub_stack"]
                                    ]
                                ]
                            ],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_aes128_ctr32be",
            [[key, val], [iv, val], [data, val]],
            '->',
            [val],
            [
                '$x9',
                [wk, ['val->i64', key], wi, ['val->i64', iv], wd, ['val->i64', data]],
                [
                    '$x11',
                    ['or', ['!=', ['and', wk, 7], 2], ['or', ['!=', ['and', wi, 7], 2], ['!=', ['and', wd, 7], 2]]],
                    ['call-void', "rt_err_not_str"],
                    [ret, [nil]]
                ],
                [
                    '$x11',
                    ['!=', ['$x6', ['-', wk, 2], 8], 16],
                    ['call-void', "rt_fatal_str", [data, "rt_d_aes128_ctr_bad_key"]],
                    [ret, [nil]]
                ],
                [
                    '$x11',
                    ['!=', ['$x6', ['-', wi, 2], 8], 16],
                    ['call-void', "rt_fatal_str", [data, "rt_d_aes128_ctr_bad_iv"]],
                    [ret, [nil]]
                ],
                [
                    '$x9',
                    [dlen, ['$x6', ['-', wd, 2], 8]],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, dlen, 4]]]],
                    ['$x14', ['==', dlen, 0], [call, "rt_str_alloc", 0]],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc_any", dlen]],
                            [
                                '$x2',
                                kp,
                                ['+', ['-', ['val->i64', key], 2], 16],
                                ivp,
                                ['+', ['-', ['val->i64', iv], 2], 16],
                                dp,
                                ['+', ['-', ['val->i64', data], 2], 16],
                                op,
                                ['+', ['-', ['val->i64', out], 2], 16],
                                fl,
                                [call, "rt_w1d_aead_hw_flags"]
                            ]
                        ],
                        [
                            '$x12',
                            ['and', fl, 2],
                            [
                                'let',
                                [[ctx, ptr, [alloca, 40]]],
                                ['$x3', ctx, 0, kp, 8, ivp, 16, dp, 24, dlen, 32, op],
                                [call, "rt_aead_aes128_ctr_hw", ['ptr->i64', ctx]]
                            ],
                            [
                                progn,
                                ['call-void', "rt_w1d_aes_ctr_sw_run", kp, ivp, dp, dlen, op],
                                ['call-void', "rt_w1d_aes_scrub_stack"]
                            ]
                        ],
                        [ret, out]
                    ]
                ]
            ]
        ]
    ].

%% Readable lazy Alien-S v2 specs (part 1: error trap, AES block helper, feed, and CBC-MAC core) for AES-128-CCM*.
% local
xa_air_rt_w1d_aes_ccm_core_specs() ->
    [
        [
            "rt_w1d_ccm_bad",
            nil,
            [val],
            [attrs, noguard, noreturn],
            "(routine \"rt_w1d_ccm_bad\" () -> (val) (attrs noguard noreturn)\n        (call-void \"rt_fatal_str\" (data \"rt_d_aes128_ccm_bad\")) (ret (nil)))"
        ],
        [
            "rt_w1d_ccm_aes",
            [[kp, i64], [ivp, i64], [dp, i64], [n, i64], [op, i64], [fl, i64]],
            nil,
            [attrs, noguard],
            "(routine \"rt_w1d_ccm_aes\" ((kp i64) (ivp i64) (dp i64) (n i64) (op i64) (fl i64)) -> () (attrs noguard)\n        (if (<= n 0) (ret))\n        (if (!= (and fl 256) 0)\n          (if (!= (and fl 2) 0)\n            (let ((ctx ptr (alloca 40)))\n              (store i64 ctx 0 kp) (store i64 ctx 8 ivp) (store i64 ctx 16 dp) (store i64 ctx 24 n) (store i64 ctx 32 ivp)\n              (call \"rt_aead_aes128_cbcmac_hw\" (ptr->i64 ctx)))\n            (call-void \"rt_w1d_aes_cbcmac_sw_run\" kp dp (shl n 4) ivp))\n          (if (!= (and fl 2) 0)\n            (let ((ctx ptr (alloca 40)))\n              (store i64 ctx 0 kp) (store i64 ctx 8 ivp) (store i64 ctx 16 dp) (store i64 ctx 24 n) (store i64 ctx 32 op)\n              (call \"rt_aead_aes128_ctr_hw\" (ptr->i64 ctx)))\n            (call-void \"rt_w1d_aes_ctr_sw_run\" kp ivp dp n op))))"
        ],
        [
            "rt_w1d_ccm_feed",
            [[kp, i64], [out16, i64], [bp, i64], [len, i64], [fl, i64]],
            nil,
            [attrs, noguard],
            "(routine \"rt_w1d_ccm_feed\" ((kp i64) (out16 i64) (bp i64) (len i64) (fl i64)) -> () (attrs noguard)\n        (let* ((nf i64 (shr len 4)) (tl i64 (and len 15)) (mfl i64 (or fl 256)))\n          (if (> nf 0) (call-void \"rt_w1d_ccm_aes\" kp out16 bp nf 0 mfl))\n          (if (> tl 0)\n            (let ((buf ptr (alloca 16)))\n              (store i64 buf 0 0) (store i64 buf 8 0)\n              (memcpy buf (i64->ptr (+ bp (shl nf 4))) tl)\n              (call-void \"rt_w1d_ccm_aes\" kp out16 (ptr->i64 buf) 1 0 mfl)\n              (call-void \"rt_w1d_aead_zero_buf\" buf 16)))))"
        ],
        [
            "rt_w1d_ccm_mac",
            [[args, ptr], [out16, i64], [fl, i64]],
            nil,
            [attrs, noguard],
            "(routine \"rt_w1d_ccm_mac\" ((args ptr) (out16 i64) (fl i64)) -> () (attrs noguard)\n        (let* ((kp i64 (load i64 args 0)) (np i64 (load i64 args 8)) (nlen i64 (load i64 args 16))\n               (ap i64 (load i64 args 24)) (alen i64 (load i64 args 32))\n               (pp i64 (load i64 args 40)) (plen i64 (load i64 args 48)) (tlen i64 (load i64 args 56))\n               (lval i64 (- 15 nlen)) (k i64 0) (mfl i64 (or fl 256))\n               (buf ptr (alloca 16)) (bi i64 (ptr->i64 buf)))\n          (store i64 (i64->ptr out16) 0 0) (store i64 (i64->ptr out16) 8 0)\n          (store i64 buf 0 0) (store i64 buf 8 0)\n          (store i8 buf 0 (trunc i8 (or (if (> alen 0) 64 0) (or (shl (shr (- tlen 2) 1) 3) (- lval 1)))))\n          (memcpy (ptr+ buf 1) (i64->ptr np) nlen)\n          (while (< k lval)\n            (store i8 buf (- 15 k) (trunc i8 (and (shr plen (shl k 3)) 255)))\n            (set! k (+ k 1)))\n          (call-void \"rt_w1d_ccm_aes\" kp out16 bi 1 0 mfl)\n          (if (> alen 0)\n            (let* ((hlen i64 (if (< alen 65280) 2 (if (< alen 4294967296) 6 10)))\n                   (take i64 (if (< (- 16 hlen) alen) (- 16 hlen) alen)))\n              (store i64 buf 0 0) (store i64 buf 8 0)\n              (if (== hlen 2)\n                (progn\n                  (store i8 buf 0 (trunc i8 (and (shr alen 8) 255)))\n                  (store i8 buf 1 (trunc i8 (and alen 255))))\n                (if (== hlen 6)\n                  (progn\n                    (store i8 buf 0 (trunc i8 255)) (store i8 buf 1 (trunc i8 254))\n                    (store i32 buf 2 (bswap32 (trunc i32 alen))))\n                  (progn\n                    (store i8 buf 0 (trunc i8 255)) (store i8 buf 1 (trunc i8 255))\n                    (store i64 buf 2 (bswap64 alen)))))\n              (memcpy (ptr+ buf hlen) (i64->ptr ap) take)\n              (call-void \"rt_w1d_ccm_aes\" kp out16 bi 1 0 mfl)\n              (if (> alen take) (call-void \"rt_w1d_ccm_feed\" kp out16 (+ ap take) (- alen take) fl))))\n          (call-void \"rt_w1d_ccm_feed\" kp out16 pp plen fl)\n          (call-void \"rt_w1d_aead_zero_buf\" buf 16)))"
        ]
    ].

%% Readable lazy Alien-S v2 specs (part 2: fused x86-64 / portable driver and builtin entry) for AES-128-CCM*.
% local
xa_air_rt_w1d_aes_ccm_run_specs() ->
    [
        [
            "rt_w1d_ccm_mask_out",
            [[op, i64], [plen, i64], [ok, i64]],
            nil,
            [attrs, noguard],
            "(routine \"rt_w1d_ccm_mask_out\" ((op i64) (plen i64) (ok i64)) -> () (attrs noguard)\n        (let* ((mask i64 (- 0 ok)) (n8 i64 (and plen -8)) (i i64 0))\n          (while (< i n8)\n            (let ((p ptr (i64->ptr (+ op i))))\n              (store i64 p 0 (and (load i64 p 0) mask)))\n            (set! i (+ i 8)))\n          (while (< i plen)\n            (let ((p ptr (i64->ptr (+ op i))))\n              (store i8 p 0 (trunc i8 (and (zext i64 (load i8 p 0)) mask))))\n            (set! i (+ i 1)))))"
        ],
        [
            "rt_w1d_ccm_run",
            [[args, ptr], [op, i64], [is_open, i64]],
            [i64],
            [attrs, noguard],
            "(routine \"rt_w1d_ccm_run\" ((args ptr) (op i64) (is_open i64)) -> (i64) (attrs noguard)\n        (let* ((f0 i64 (load-acq i64 (i64->ptr (val->i64 (data \"rt_d_aead_hw_flags\"))) 0))\n               (fl i64 (and (if (!= f0 0) f0 (call \"rt_w1d_aead_hw_flags\")) 2))\n               (kp i64 (load i64 args 0)) (np i64 (load i64 args 8)) (nlen i64 (load i64 args 16))\n               (ap i64 (load i64 args 24)) (alen i64 (load i64 args 32))\n               (pp i64 (load i64 args 40)) (plen i64 (load i64 args 48)) (tlen i64 (load i64 args 56))\n               (lval i64 (- 15 nlen)) (ok i64 1)\n               (st ptr (alloca 48)) (a0 ptr st) (tm ptr (ptr+ st 16)) (s0 ptr (ptr+ st 32)))\n          (store i64 a0 0 0) (store i64 a0 8 0)\n          (store i8 a0 0 (trunc i8 (- lval 1)))\n          (memcpy (ptr+ a0 1) (i64->ptr np) nlen)\n          (impl\n            (x86-64\n              (if (and (!= (and fl 2) 0) (> tlen 0) (<= alen 240))\n                (let* ((hdr ptr (alloca 272)) (ctx ptr (alloca 72))\n                       (bpos i64 (if (> alen 0) (and (+ (+ 18 alen) 15) -16) 16)))\n                  (store i8 hdr 0 (trunc i8 (or (if (> alen 0) 64 0) (or (shl (shr (- tlen 2) 1) 3) (- lval 1)))))\n                  (memcpy (ptr+ hdr 1) (i64->ptr np) nlen)\n                  (let ((k i64 0))\n                    (while (< k lval)\n                      (store i8 hdr (- 15 k) (trunc i8 (and (shr plen (shl k 3)) 255)))\n                      (set! k (+ k 1))))\n                  (if (> alen 0)\n                    (progn\n                      (store i8 hdr 16 (trunc i8 (and (shr alen 8) 255)))\n                      (store i8 hdr 17 (trunc i8 (and alen 255)))\n                      (memcpy (ptr+ hdr 18) (i64->ptr ap) alen)\n                      (let ((pa i64 (- bpos (+ 18 alen))))\n                        (if (> pa 0) (memset (ptr+ hdr (+ 18 alen)) (trunc i8 0) pa)))))\n                  (store i64 ctx 0 kp) (store i64 ctx 8 (ptr->i64 a0)) (store i64 ctx 16 (ptr->i64 hdr))\n                  (store i64 ctx 24 (if (== is_open 0) -1 -2)) (store i64 ctx 32 (shr bpos 4))\n                  (store i64 ctx 40 pp) (store i64 ctx 48 plen) (store i64 ctx 56 op) (store i64 ctx 64 (ptr->i64 tm))\n                  (call \"rt_aead_aes128_cbcmac_hw\" (ptr->i64 ctx))\n                  (if (== is_open 0)\n                    (memcpy (i64->ptr (+ op plen)) tm tlen)\n                    (let ((diff i64 0) (i i64 0))\n                      (if (== tlen 8)\n                        (set! diff (xor (load i64 tm 0) (load i64 (i64->ptr (+ pp plen)) 0)))\n                        (while (< i tlen)\n                          (set! diff (or diff (xor (zext i64 (load i8 tm i))\n                                                   (zext i64 (load i8 (i64->ptr (+ pp (+ plen i))) 0)))))\n                          (set! i (+ i 1))))\n                      (set! ok (select (== diff 0) 1 0))\n                      (call-void \"rt_w1d_ccm_mask_out\" op plen ok)))\n                  (call-void \"rt_w1d_aead_zero_buf\" hdr bpos)\n                  (call-void \"rt_w1d_aead_zero_buf\" st 32)\n                  (ret ok))))\n            (portable (progn)))\n          (if (== tlen 0)\n            (progn\n              (store i8 a0 15 (trunc i8 1))\n              (call-void \"rt_w1d_ccm_aes\" kp (ptr->i64 a0) pp plen op fl))\n            (progn\n              (store i64 s0 0 0) (store i64 s0 8 0)\n              (call-void \"rt_w1d_ccm_aes\" kp (ptr->i64 a0) (ptr->i64 s0) 16 (ptr->i64 s0) fl)\n              (store i8 a0 15 (trunc i8 1))\n              (if (== is_open 0)\n                (progn\n                  (call-void \"rt_w1d_ccm_mac\" args (ptr->i64 tm) fl)\n                  (call-void \"rt_w1d_ccm_aes\" kp (ptr->i64 a0) pp plen op fl)\n                  (let ((i i64 0))\n                    (while (< i tlen)\n                      (store i8 (i64->ptr (+ op (+ plen i))) 0\n                        (trunc i8 (xor (zext i64 (load i8 tm i)) (zext i64 (load i8 s0 i)))))\n                      (set! i (+ i 1)))))\n                (progn\n                  (call-void \"rt_w1d_ccm_aes\" kp (ptr->i64 a0) pp plen op fl)\n                  (store i64 args 40 op)\n                  (call-void \"rt_w1d_ccm_mac\" args (ptr->i64 tm) fl)\n                  (let ((diff i64 0) (i i64 0))\n                    (while (< i tlen)\n                      (set! diff (or diff (xor (xor (zext i64 (load i8 tm i)) (zext i64 (load i8 s0 i)))\n                                               (zext i64 (load i8 (i64->ptr (+ pp (+ plen i))) 0)))))\n                      (set! i (+ i 1)))\n                    (set! ok (select (== diff 0) 1 0))\n                    (call-void \"rt_w1d_ccm_mask_out\" op plen ok))))))\n          (call-void \"rt_w1d_aead_zero_buf\" st 48)\n          (if (== (and fl 2) 0) (call-void \"rt_w1d_aes_scrub_stack\"))\n          (ret ok)))"
        ],
        [
            "rt_w1d_ccm_entry",
            [[is_open, i64], [key, val], [nonce, val], [aad, val], [data, val], [tlenv, val]],
            [val],
            nil,
            "(routine \"rt_w1d_ccm_entry\" ((is_open i64) (key val) (nonce val) (aad val) (data val) (tlenv val)) -> (val)\n        (let ((wk i64 (val->i64 key)) (wn i64 (val->i64 nonce)) (wa i64 (val->i64 aad))\n              (wd i64 (val->i64 data)) (wt i64 (val->i64 tlenv)))\n          (if (or (!= (and wk 7) 2) (or (!= (and wn 7) 2) (or (!= (and wa 7) 2) (!= (and wd 7) 2))))\n            (tailcall \"rt_w1d_err_not_str_val\"))\n          (if (!= (and wt 7) 0) (tailcall \"rt_w1d_err_not_num_val\"))\n          (let* ((ok i64 (- wk 2)) (on i64 (- wn 2)) (oa i64 (- wa 2)) (od i64 (- wd 2))\n                 (klen i64 (load i64 (i64->ptr ok) 8)) (nlen i64 (load i64 (i64->ptr on) 8))\n                 (alen i64 (load i64 (i64->ptr oa) 8)) (dlen i64 (load i64 (i64->ptr od) 8)) (tlen i64 (sar wt 3)))\n            (if (or (!= klen 16) (< nlen 7) (> nlen 13)\n                    (and (!= tlen 0) (or (< tlen 4) (> tlen 16) (!= (and tlen 1) 0))))\n              (tailcall \"rt_w1d_ccm_bad\"))\n            (if (and (!= is_open 0) (< dlen tlen)) (ret (nil)))\n            (let* ((plen i64 (if (== is_open 0) dlen (- dlen tlen)))\n                   (lval i64 (- 15 nlen))\n                   (out_len i64 (if (== is_open 0) (+ plen tlen) plen)))\n              (if (or (< plen 0) (> plen (- 268435456 tlen))\n                      (and (== lval 2) (>= plen 65536))\n                      (and (== lval 3) (>= plen 16777216)))\n                (tailcall \"rt_w1d_ccm_bad\"))\n              (let* ((totb i64 (and (+ out_len 24) -8)) (hp0 i64 (hp-get)) (lim i64 (hl-get)) (nxt i64 (+ hp0 totb))\n                     (fast i64 (select (or (> out_len 256) (== (tc-load sandbox) 2) (!= (tc-load arena-depth) 0)\n                                           (u< nxt hp0) (u> nxt lim)) 0 1)))\n                (let ((out val (nil)))\n                  (if (!= fast 0)\n                    (progn\n                      (hp-set nxt)\n                      (store i64 (i64->ptr hp0) 0 (or (shl totb 8) 16))\n                      (store i64 (i64->ptr hp0) 8 out_len)\n                      (store i64 (i64->ptr hp0) (- totb 8) 0)\n                      (set! out (i64->val (or hp0 2))))\n                    (progn\n                      (if (== (tc-load sandbox) 2)\n                        (call-void \"rt_w1d_sb_charge\" (+ 3 (shr (+ alen (shl plen 1)) 4))))\n                      (set! out (call \"rt_str_alloc_any\" out_len))))\n                  (let* ((args ptr (alloca 64))\n                         (ok2 i64 (- (val->i64 key) 2)) (on2 i64 (- (val->i64 nonce) 2))\n                         (oa2 i64 (- (val->i64 aad) 2)) (od2 i64 (- (val->i64 data) 2)) (oo i64 (- (val->i64 out) 2)))\n                    (store i64 args 0 (+ ok2 16)) (store i64 args 8 (+ on2 16)) (store i64 args 16 nlen)\n                    (store i64 args 24 (+ oa2 16)) (store i64 args 32 alen)\n                    (store i64 args 40 (+ od2 16)) (store i64 args 48 plen) (store i64 args 56 tlen)\n                    (let ((rc i64 (call \"rt_w1d_ccm_run\" args (+ oo 16) is_open)))\n                      (ret (i64->val (select (== rc 1) (val->i64 out) 7)))))))))))"
        ]
    ].

%% Thin builtin entry wrappers for `bytes-aes128-ccm-star-{seal,open}` forwarding to `rt_w1d_ccm_entry`.
% local
xa_air_rt_w1d_aes_ccm_entries() ->
    [
        [
            routine,
            "rt_b_bytes_aes128_ccm_star_seal",
            [[key, val], [nonce, val], [aad, val], [pt, val], [tlen, val]],
            '->',
            [val],
            [tailcall, "rt_w1d_ccm_entry", 0, key, nonce, aad, pt, tlen]
        ],
        [
            routine,
            "rt_b_bytes_aes128_ccm_star_open",
            [[key, val], [nonce, val], [aad, val], [ct, val], [tlen, val]],
            '->',
            [val],
            [tailcall, "rt_w1d_ccm_entry", 1, key, nonce, aad, ct, tlen]
        ]
    ].

%% Readable lazy Alien-S v2 specs (part 1): original 4-bit op 16 `rt_w1d_ecc_p256_vmul`, field dispatch `rt_w1d_p256_op`,
%% and dedicated op 27 `rt_w1d_p256_inv` (x86-64 half-delta safegcd or portable 12-mul addition chain).
% local
xa_air_rt_w1d_ecc_vmul4_inv_specs() ->
    [
        [
            "rt_w1d_ecc_p256_vmul",
            [[sb, i64], [kp, i64], [hw, i64]],
            nil,
            [attrs, noguard],
            "(routine \"rt_w1d_ecc_p256_vmul\" ((sb i64) (kp i64) (hw i64)) -> () (attrs noguard)\n        (let* ((k ptr (i64->ptr kp))\n               (k0 i64 (load i64 k 0)) (k1 i64 (load i64 k 8)) (k2 i64 (load i64 k 16))\n               (k3 i64 (load i64 k 24)) (k4 i64 (load i64 k 32))\n               (w0 i64 (or k0 (shl k1 52))) (w1 i64 (or (shr k1 12) (shl k2 40)))\n               (w2 i64 (or (shr k2 24) (shl k3 28))) (w3 i64 (or (shr k3 36) (shl k4 16)))\n               (qt ptr (alloca 512)) (qti i64 (ptr->i64 qt)) (u ptr (alloca 32))\n               (z0 ptr (alloca 32)) (ny ptr (alloca 32))\n               (z0i i64 (ptr->i64 z0)) (nyi i64 (ptr->i64 ny)) (m i64 0))\n          (while (< m 8)\n            (memcpy (ptr+ qt (shl m 6)) (i64->ptr (+ (+ sb 800) (* m 96))) 64)\n            (set! m (+ m 1)))\n          (store i64 u 0 (or (shr w0 1) (shl w1 63)))\n          (store i64 u 8 (or (shr w1 1) (shl w2 63)))\n          (store i64 u 16 (or (shr w2 1) (shl w3 63)))\n          (store i64 u 24 (shr w3 1))\n          (memset z0 (trunc i8 0) 32)\n          (let ((idx63 i64 (and (shr (load i64 u 24) 60) 7)))\n            (if (!= hw 0)\n              (call-void \"rt_ecc_lookup_hw\" sb qti 2 8 idx63)\n              (call-void \"rt_w1d_ecc_lookup\" sb qti 8 8 idx63))\n            (memcpy (i64->ptr (+ sb 64)) (i64->ptr (+ sb 672)) 32))\n          (let ((j i64 62))\n            (while (>= j 1)\n              (let* ((wj i64 (load i64 u (shl (shr j 4) 3)))\n                     (vj i64 (and (shr wj (shl (and j 15) 2)) 15))\n                     (neg i64 (xor (shr vj 3) 1))\n                     (idx i64 (and (xor vj (- 0 neg)) 7)))\n                (if (!= hw 0)\n                  (progn\n                    (call-void \"rt_p256_dbl_hw\" sb 4)\n                    (call-void \"rt_ecc_lookup_hw\" (+ sb 96) qti 2 8 idx)\n                    (call-void \"rt_p256_madd_hw\" sb (+ sb 96) neg (+ sb 320)))\n                  (progn\n                    (call-void \"rt_w1d_ecc_p256_dbl_sw\" sb 4)\n                    (call-void \"rt_w1d_ecc_lookup\" (+ sb 96) qti 8 8 idx)\n                    (call-void \"rt_w1d_ecc_p256_madd_sw\" sb (+ sb 96) neg (+ sb 320)))))\n              (set! j (- j 1))))\n          (let* ((v0 i64 (and (load i64 u 0) 15)) (neg0 i64 (xor (shr v0 3) 1))\n                 (idx0 i64 (and (xor v0 (- 0 neg0)) 7)))\n            (if (!= hw 0)\n              (progn\n                (call-void \"rt_p256_dbl_hw\" sb 4)\n                (call-void \"rt_ecc_lookup_hw\" (+ sb 192) qti 2 8 idx0)\n                (call-void \"rt_p256_sub_hw\" nyi z0i (+ sb 224)))\n              (progn\n                (call-void \"rt_w1d_ecc_p256_dbl_sw\" sb 4)\n                (call-void \"rt_w1d_ecc_lookup\" (+ sb 192) qti 8 8 idx0)\n                (call-void \"rt_w1d_ecc_sub\" nyi z0i (+ sb 224) 1)))\n            (call-void \"rt_w1d_ecc_cmov\" (+ sb 224) nyi 4 (- 0 neg0))\n            (memcpy (i64->ptr (+ sb 256)) (i64->ptr (+ sb 672)) 32))\n          (call-void \"rt_w1d_aead_zero_buf\" qt 512)\n          (call-void \"rt_w1d_aead_zero_buf\" u 32)\n          (call-void \"rt_w1d_aead_zero_buf\" ny 32)))"
        ],
        [
            "rt_w1d_p256_op",
            [[k, i64], [d, i64], [a, i64], [b, i64], [hw, i64], [tp, i64]],
            nil,
            [attrs, noguard],
            "(routine \"rt_w1d_p256_op\" ((k i64) (d i64) (a i64) (b i64) (hw i64) (tp i64)) -> () (attrs noguard)\n        (if (== k 0)\n          (if (!= hw 0) (call-void \"rt_p256_mont_mul_hw\" d a b) (call-void \"rt_w1d_ecc_mul\" d a b 1 tp))\n          (if (== k 1)\n            (if (!= hw 0) (call-void \"rt_p256_mont_sq_hw\" d a b) (call-void \"rt_w1d_ecc_sqr\" d a b 1 tp))\n            (if (== k 2)\n              (if (!= hw 0) (call-void \"rt_p256_add_hw\" d a b) (call-void \"rt_w1d_ecc_add\" d a b 1))\n              (if (!= hw 0) (call-void \"rt_p256_sub_hw\" d a b) (call-void \"rt_w1d_ecc_sub\" d a b 1))))))"
        ],
        [
            "rt_w1d_p256_inv",
            [[dp, i64], [ap, i64], [hw, i64], [tp, i64]],
            nil,
            [attrs, noguard],
            "(routine \"rt_w1d_p256_inv\" ((dp i64) (ap i64) (hw i64) (tp i64)) -> () (attrs noguard)\n        (if (!= hw 0) (progn (call-void \"rt_p256_mont_sq_hw\" dp ap 0) (ret)))\n        (let* ((t ptr (alloca 192))\n               (i0 i64 (ptr->i64 t)) (i1 i64 (+ i0 32)) (i2 i64 (+ i0 64))\n               (i3 i64 (+ i0 96)) (i4 i64 (+ i0 128)) (ai i64 (+ i0 160)))\n          (memcpy (i64->ptr ai) (i64->ptr ap) 32)\n          (call-void \"rt_w1d_ecc_sqr\" i0 ai 1 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 ai 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i1 i0 1 1 tp) (call-void \"rt_w1d_ecc_mul\" i1 i1 ai 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i2 i1 3 1 tp) (call-void \"rt_w1d_ecc_mul\" i2 i2 i1 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i3 i2 6 1 tp) (call-void \"rt_w1d_ecc_mul\" i3 i3 i2 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i2 i3 3 1 tp) (call-void \"rt_w1d_ecc_mul\" i2 i2 i1 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i3 i2 15 1 tp) (call-void \"rt_w1d_ecc_mul\" i3 i3 i2 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i4 i3 2 1 tp) (call-void \"rt_w1d_ecc_mul\" i4 i4 i0 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i4 32 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 ai 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i0 128 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 i4 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i0 32 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 i4 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i0 30 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 i3 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i0 2 1 tp) (call-void \"rt_w1d_ecc_mul\" i1 i0 ai 1 tp)\n          (memcpy (i64->ptr dp) (i64->ptr i1) 32)\n          (call-void \"rt_w1d_aead_zero_buf\" t 192)))"
        ],
        [
            "rt_w1d_ecc_x25519_ladder",
            [[sb, i64], [kp, i64], [hw, i64], [tp, i64]],
            nil,
            [attrs, noguard],
            "(routine \"rt_w1d_ecc_x25519_ladder\" ((sb i64) (kp i64) (hw i64) (tp i64)) -> () (attrs noguard)\n        (let* ((k ptr (alloca 32)) (ki i64 (ptr->i64 k)) (kp0 ptr (i64->ptr kp)) (swap i64 0) (i i64 254))\n          (store i64 k 0  (or (and (load i64 kp0 0) 4294967295) (shl (load i64 kp0 8) 32)))\n          (store i64 k 8  (or (and (load i64 kp0 16) 4294967295) (shl (load i64 kp0 24) 32)))\n          (store i64 k 16 (or (and (load i64 kp0 32) 4294967295) (shl (load i64 kp0 40) 32)))\n          (store i64 k 24 (or (and (load i64 kp0 48) 4294967295) (shl (load i64 kp0 56) 32)))\n          (while (>= i 0)\n            (let* ((w i64 (load i64 (i64->ptr ki) (shl (shr i 6) 3)))\n                   (bit i64 (and (shr w (and i 63)) 1))\n                   (sw i64 (xor swap bit)))\n              (set! swap bit)\n              (call-void \"rt_w1d_ecc_cswap\" (+ sb 32) (+ sb 96) 8 (- 0 sw))\n              (if (!= hw 0)\n                (progn\n                  (call-void \"rt_fe25519_add_hw\" (+ sb 160) (+ sb 32) (+ sb 64))\n                  (call-void \"rt_fe25519_sub_hw\" (+ sb 224) (+ sb 32) (+ sb 64))\n                  (call-void \"rt_fe25519_add_hw\" (+ sb 320) (+ sb 96) (+ sb 128))\n                  (call-void \"rt_fe25519_sub_hw\" (+ sb 352) (+ sb 96) (+ sb 128))\n                  (call-void \"rt_fe25519_sq_hw\" (+ sb 192) (+ sb 160) 1)\n                  (call-void \"rt_fe25519_sq_hw\" (+ sb 256) (+ sb 224) 1)\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 384) (+ sb 352) (+ sb 160))\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 416) (+ sb 320) (+ sb 224))\n                  (call-void \"rt_fe25519_add_hw\" (+ sb 96) (+ sb 384) (+ sb 416))\n                  (call-void \"rt_fe25519_sub_hw\" (+ sb 128) (+ sb 384) (+ sb 416))\n                  (call-void \"rt_fe25519_sq_hw\" (+ sb 96) (+ sb 96) 1)\n                  (call-void \"rt_fe25519_sq_hw\" (+ sb 128) (+ sb 128) 1)\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 128) (+ sb 128) sb)\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 32) (+ sb 192) (+ sb 256))\n                  (call-void \"rt_fe25519_sub_hw\" (+ sb 288) (+ sb 192) (+ sb 256))\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 160) (+ sb 288) (+ sb 448))\n                  (call-void \"rt_fe25519_add_hw\" (+ sb 160) (+ sb 160) (+ sb 192))\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 64) (+ sb 288) (+ sb 160)))\n                (progn\n                  (call-void \"rt_w1d_ecc_add\" (+ sb 160) (+ sb 32) (+ sb 64) 0)\n                  (call-void \"rt_w1d_ecc_sub\" (+ sb 224) (+ sb 32) (+ sb 64) 0)\n                  (call-void \"rt_w1d_ecc_add\" (+ sb 320) (+ sb 96) (+ sb 128) 0)\n                  (call-void \"rt_w1d_ecc_sub\" (+ sb 352) (+ sb 96) (+ sb 128) 0)\n                  (call-void \"rt_w1d_ecc_sqr\" (+ sb 192) (+ sb 160) 1 0 tp)\n                  (call-void \"rt_w1d_ecc_sqr\" (+ sb 256) (+ sb 224) 1 0 tp)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 384) (+ sb 352) (+ sb 160) 0 tp)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 416) (+ sb 320) (+ sb 224) 0 tp)\n                  (call-void \"rt_w1d_ecc_add\" (+ sb 96) (+ sb 384) (+ sb 416) 0)\n                  (call-void \"rt_w1d_ecc_sub\" (+ sb 128) (+ sb 384) (+ sb 416) 0)\n                  (call-void \"rt_w1d_ecc_sqr\" (+ sb 96) (+ sb 96) 1 0 tp)\n                  (call-void \"rt_w1d_ecc_sqr\" (+ sb 128) (+ sb 128) 1 0 tp)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 128) (+ sb 128) sb 0 tp)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 32) (+ sb 192) (+ sb 256) 0 tp)\n                  (call-void \"rt_w1d_ecc_sub\" (+ sb 288) (+ sb 192) (+ sb 256) 0)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 160) (+ sb 288) (+ sb 448) 0 tp)\n                  (call-void \"rt_w1d_ecc_add\" (+ sb 160) (+ sb 160) (+ sb 192) 0)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 64) (+ sb 288) (+ sb 160) 0 tp))))\n            (set! i (- i 1)))\n          (call-void \"rt_w1d_ecc_cswap\" (+ sb 32) (+ sb 96) 8 (- 0 swap))\n          (call-void \"rt_w1d_aead_zero_buf\" (i64->ptr ki) 32)))"
        ]
    ].

%% Readable lazy Alien-S v2 specs (part 2): dedicated op 26 `rt_w1d_ecc_p256_vmul5` (5-bit 16-entry affine multiply).
% local
xa_air_rt_w1d_ecc_vmul5_specs() ->
    [
        [
            "rt_w1d_ecc_p256_vmul5",
            [[sb, i64], [kp, i64], [hw, i64]],
            nil,
            [attrs, noguard],
            "(routine \"rt_w1d_ecc_p256_vmul5\" ((sb i64) (kp i64) (hw i64)) -> () (attrs noguard)\n        (let* ((buf ptr (alloca 2144))\n               (qti i64 (ptr->i64 buf)) (hsi i64 (+ qti 1024)) (sci i64 (+ qti 1504))\n               (p0x i64 sci) (p0y i64 (+ sci 32)) (p2x i64 (+ sci 64)) (p2y i64 (+ sci 96))\n               (zacc i64 (+ sci 128)) (zinv i64 (+ sci 160))\n               (t0 i64 (+ sci 192)) (t1 i64 (+ sci 224)) (t2 i64 (+ sci 256))\n               (t3 i64 (+ sci 288)) (t4 i64 (+ sci 320)) (t5 i64 (+ sci 352))\n               (tp i64 (+ sci 384)) (ui i64 (+ sci 448)) (z0i i64 (+ sci 480))\n               (nyi i64 (+ sci 512)) (qpi i64 (+ sci 544)) (stp i64 (+ sci 608))\n               (c1 i64 (+ sb 672)) (qx0 i64 (+ sb 800)) (qy0 i64 (+ sb 832)) (i i64 1))\n          (memcpy buf (i64->ptr qx0) 64)\n          (call-void \"rt_w1d_p256_op\" 2 zacc qy0 qy0 hw tp)\n          (call-void \"rt_w1d_p256_op\" 1 t0 qy0 1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 0 t1 qx0 t0 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t1 t1 t1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 p0x t1 t1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 3 t2 qx0 c1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t3 qx0 c1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 0 t2 t2 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t3 t2 t2 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t2 t3 t2 hw tp)\n          (call-void \"rt_w1d_p256_op\" 1 t3 t2 1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t4 p0x p0x hw tp)\n          (call-void \"rt_w1d_p256_op\" 3 p2x t3 t4 hw tp)\n          (call-void \"rt_w1d_p256_op\" 1 t3 t0 1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t3 t3 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t3 t3 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 p0y t3 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 3 t3 p0x p2x hw tp)\n          (call-void \"rt_w1d_p256_op\" 0 t3 t2 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 3 p2y t3 p0y hw tp)\n          (while (< i 16)\n            (let* ((px i64 (if (== i 1) p0x (+ qti (shl (- i 1) 6)))) (py i64 (+ px 32))\n                   (qi i64 (+ qti (shl i 6))) (qyi i64 (+ qi 32)) (hi i64 (+ hsi (shl (- i 1) 5))))\n              (call-void \"rt_w1d_p256_op\" 3 hi p2x px hw tp)\n              (call-void \"rt_w1d_p256_op\" 1 t0 hi 1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 t1 px t0 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 p2x p2x t0 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 t2 p2x t1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 t4 p2y py hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 t3 py t2 hw tp)\n              (if (< i 15) (call-void \"rt_w1d_p256_op\" 0 p2y p2y t2 hw tp))\n              (call-void \"rt_w1d_p256_op\" 1 t5 t4 1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 t5 t5 t1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 qi t5 p2x hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 t5 t1 qi hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 t5 t4 t5 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 qyi t5 t3 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 zacc zacc hi hw tp))\n            (set! i (+ i 1)))\n          (call-void \"rt_w1d_p256_inv\" zinv zacc hw tp)\n          (set! i 15)\n          (while (>= i 1)\n            (let* ((qi i64 (+ qti (shl i 6))) (qyi i64 (+ qi 32)))\n              (call-void \"rt_w1d_p256_op\" 1 t0 zinv 1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 t1 t0 zinv hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 qi qi t0 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 qyi qyi t1 hw tp)\n              (if (> i 1) (call-void \"rt_w1d_p256_op\" 0 zinv zinv (+ hsi (shl (- i 1) 5)) hw tp)))\n            (set! i (- i 1)))\n          (let* ((k ptr (i64->ptr kp)) (u ptr (i64->ptr ui))\n                 (k0 i64 (load i64 k 0)) (k1 i64 (load i64 k 8)) (k2 i64 (load i64 k 16))\n                 (k3 i64 (load i64 k 24)) (k4 i64 (load i64 k 32))\n                 (w0 i64 (or k0 (shl k1 52))) (w1 i64 (or (shr k1 12) (shl k2 40)))\n                 (w2 i64 (or (shr k2 24) (shl k3 28))) (w3 i64 (or (shr k3 36) (shl k4 16))))\n            (store i64 u 0 (or (shr w0 1) (shl w1 63)))\n            (store i64 u 8 (or (shr w1 1) (shl w2 63)))\n            (store i64 u 16 (or (shr w2 1) (shl w3 63)))\n            (store i64 u 24 (shr w3 1))\n            (memset (i64->ptr z0i) (trunc i8 0) 32)\n            (memcpy (i64->ptr sb) buf 64)\n            (memcpy (i64->ptr (+ sb 64)) (i64->ptr c1) 32)\n            (let ((j i64 50))\n              (while (>= j 1)\n                (let* ((bit i64 (* j 5)) (wi i64 (shr bit 6)) (bo i64 (and bit 63))\n                       (lo i64 (load i64 u (shl wi 3)))\n                       (vj i64 (and (if (<= bo 59)\n                                      (shr lo bo)\n                                      (or (shr lo bo) (shl (load i64 u (shl (+ wi 1) 3)) (- 64 bo))))\n                                    31))\n                       (neg i64 (xor (shr vj 4) 1))\n                       (idx i64 (and (xor vj (- 0 neg)) 15)))\n                  (if (!= hw 0)\n                    (progn\n                      (call-void \"rt_p256_dbl_hw\" sb 5)\n                      (call-void \"rt_ecc_lookup_hw\" qpi qti 2 16 idx)\n                      (call-void \"rt_p256_madd_hw\" sb qpi neg stp))\n                    (progn\n                      (call-void \"rt_w1d_ecc_p256_dbl_sw\" sb 5)\n                      (call-void \"rt_w1d_ecc_lookup\" qpi qti 8 16 idx)\n                      (call-void \"rt_w1d_ecc_p256_madd_sw\" sb qpi neg stp))))\n                (set! j (- j 1))))\n            (let* ((v0 i64 (and (load i64 u 0) 31)) (neg0 i64 (xor (shr v0 4) 1))\n                   (idx0 i64 (and (xor v0 (- 0 neg0)) 15)))\n              (if (!= hw 0)\n                (progn\n                  (call-void \"rt_p256_dbl_hw\" sb 5)\n                  (call-void \"rt_ecc_lookup_hw\" (+ sb 192) qti 2 16 idx0)\n                  (call-void \"rt_p256_sub_hw\" nyi z0i (+ sb 224)))\n                (progn\n                  (call-void \"rt_w1d_ecc_p256_dbl_sw\" sb 5)\n                  (call-void \"rt_w1d_ecc_lookup\" (+ sb 192) qti 8 16 idx0)\n                  (call-void \"rt_w1d_ecc_sub\" nyi z0i (+ sb 224) 1)))\n              (call-void \"rt_w1d_ecc_cmov\" (+ sb 224) nyi 4 (- 0 neg0))\n              (memcpy (i64->ptr (+ sb 256)) (i64->ptr c1) 32)))\n          (call-void \"rt_w1d_aead_zero_buf\" buf 2144)))"
        ]
    ].

%% Target stubs for the AES ECB/CBC-MAC/CTR, fast cache-HIT GCM, and SIMD ChaCha20 leaves (`a64-p` selects `a64-aead-hw`).
xa_air_rt_w1d_aes_blk_stubs(A64P) ->
    case al_truthy(A64P) of
        true ->
            [
                [
                    routine,
                    "rt_aead_aes_ecb_hw",
                    [[ctx, i64]],
                    '->',
                    [i64],
                    [attrs, noguard, 'no-tc', noinline, 'a64-aead-hw'],
                    [ret, 0]
                ],
                [
                    routine,
                    "rt_aead_aes256_ecb_hw",
                    [[ctx, i64]],
                    '->',
                    [i64],
                    [attrs, noguard, 'no-tc', noinline, 'a64-aead-hw'],
                    [ret, 0]
                ],
                [
                    routine,
                    "rt_aead_aes128_gcm_fast_hw",
                    [[ctx, i64]],
                    '->',
                    [i64],
                    [attrs, noguard, 'no-tc'],
                    [ret, 0]
                ],
                [
                    routine,
                    "rt_aead_aes256_gcm_fast_hw",
                    [[ctx, i64]],
                    '->',
                    [i64],
                    [attrs, noguard, 'no-tc'],
                    [ret, 0]
                ],
                [
                    routine,
                    "rt_aead_aes128_cbcmac_hw",
                    [[ctx, i64]],
                    '->',
                    [i64],
                    [attrs, noguard, 'no-tc', noinline, 'a64-aead-hw'],
                    [ret, 0]
                ],
                [
                    routine,
                    "rt_aead_aes128_ctr_hw",
                    [[ctx, i64]],
                    '->',
                    [i64],
                    [attrs, noguard, 'no-tc', noinline, 'a64-aead-hw'],
                    [ret, 0]
                ],
                [
                    routine,
                    "rt_aead_chacha20_block_hw",
                    [[ctx, i64]],
                    '->',
                    [i64],
                    [attrs, noguard, 'no-tc', noinline, 'a64-aead-hw'],
                    [ret, 0]
                ],
                [
                    routine,
                    "rt_aead_chacha20_xor_hw",
                    [[ctx, i64]],
                    '->',
                    [i64],
                    [attrs, noguard, 'no-tc', noinline, 'a64-aead-hw'],
                    [ret, 0]
                ]
            ];
        false ->
            [
                [routine, "rt_aead_aes_ecb_hw", [[ctx, i64]], '->', [i64], [attrs, noguard, 'no-tc'], [ret, 0]],
                [routine, "rt_aead_aes256_ecb_hw", [[ctx, i64]], '->', [i64], [attrs, noguard, 'no-tc'], [ret, 0]],
                [
                    routine,
                    "rt_aead_aes128_gcm_fast_hw",
                    [[ctx, i64]],
                    '->',
                    [i64],
                    [attrs, noguard, 'no-tc'],
                    [ret, 0]
                ],
                [
                    routine,
                    "rt_aead_aes256_gcm_fast_hw",
                    [[ctx, i64]],
                    '->',
                    [i64],
                    [attrs, noguard, 'no-tc'],
                    [ret, 0]
                ],
                [
                    routine,
                    "rt_aead_aes128_cbcmac_hw",
                    [[ctx, i64]],
                    '->',
                    [i64],
                    [attrs, noguard, 'no-tc'],
                    [ret, 0]
                ],
                [routine, "rt_aead_aes128_ctr_hw", [[ctx, i64]], '->', [i64], [attrs, noguard, 'no-tc'], [ret, 0]],
                [
                    routine,
                    "rt_aead_chacha20_block_hw",
                    [[ctx, i64]],
                    '->',
                    [i64],
                    [attrs, noguard, 'no-tc'],
                    [ret, 0]
                ],
                [routine, "rt_aead_chacha20_xor_hw", [[ctx, i64]], '->', [i64], [attrs, noguard, 'no-tc'], [ret, 0]]
            ]
    end.

%% Unexpanded compact SHA-1, HMAC-SHA1, and AES block-mode routine list.
% local
xa_air_rt_w1d_sha1_raw() ->
    al_cons(xa_air_rt_w1d_sha1_compress_routine(), xa_append_fast(
    xa_air_rt_w1d_sha1_hash_routines(),
    xa_append_fast(
        xa_air_rt_w1d_hmac_sha1_routines(),
        xa_append_fast(
            xa_air_rt_w1d_aes_blk_sw(),
            xa_append_fast(xa_air_rt_w1d_aes_mode_builtins(), xa_air_rt_w1d_aes_ccm_entries())
        )
    )
)).

%% Complete SHA-1, HMAC-SHA1, AES block-mode/CCM*, and P-256 ECC routine list merged into `xa-air-rt-w1d-routines` (eagerly expanded).
xa_air_rt_w1d_sha1_routines() ->
    xa_append_fast(
        xa_air_rt_w1n_expand_list(xa_air_rt_w1d_sha1_raw(), nil, xa_air_rt_w1n_stmpl(), nil),
        xa_append_fast(
            xa_air_rt_w1d_parse_one_loop(xa_air_rt_w1d_aes_ccm_core_specs(), nil),
            xa_append_fast(
                xa_air_rt_w1d_parse_one_loop(xa_air_rt_w1d_aes_ccm_run_specs(), nil),
                xa_append_fast(
                    xa_air_rt_w1d_parse_one_loop(xa_air_rt_w1d_ecc_vmul4_inv_specs(), nil),
                    xa_air_rt_w1d_parse_one_loop(xa_air_rt_w1d_ecc_vmul5_specs(), nil)
                )
            )
        )
    ).

%% Lazy SHA-1, HMAC-SHA1, AES block-mode/CCM*, and P-256 ECC routine list merged into `xa-air-rt-w1d-routines-lazy` (expanded on demand).
xa_air_rt_w1d_sha1_routines_lazy() ->
    xa_append_fast(
        xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_sha1_raw(), w2p, nil, nil),
        xa_append_fast(
            xa_air_rt_w1d_parse_one_lazy_loop(xa_air_rt_w1d_aes_ccm_core_specs(), nil),
            xa_append_fast(
                xa_air_rt_w1d_parse_one_lazy_loop(xa_air_rt_w1d_aes_ccm_run_specs(), nil),
                xa_append_fast(
                    xa_air_rt_w1d_parse_one_lazy_loop(xa_air_rt_w1d_ecc_vmul4_inv_specs(), nil),
                    xa_air_rt_w1d_parse_one_lazy_loop(xa_air_rt_w1d_ecc_vmul5_specs(), nil)
                )
            )
        )
    ).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.


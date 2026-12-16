% [Alien pure view (erlang) | 13 fns, 0 structs | 0 effectful]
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
                    [
                        [ro, i64, [shl, r, 6]],
                        [q0, i64, xa_air_rt_w1d_aes_isr([load, i64, pl, 0])],
                        [q1, i64, xa_air_rt_w1d_aes_isr([load, i64, pl, 8])],
                        [q2, i64, xa_air_rt_w1d_aes_isr([load, i64, pl, 16])],
                        [q3, i64, xa_air_rt_w1d_aes_isr([load, i64, pl, 24])],
                        [q4, i64, xa_air_rt_w1d_aes_isr([load, i64, pl, 32])],
                        [q5, i64, xa_air_rt_w1d_aes_isr([load, i64, pl, 40])],
                        [q6, i64, xa_air_rt_w1d_aes_isr([load, i64, pl, 48])],
                        [q7, i64, xa_air_rt_w1d_aes_isr([load, i64, pl, 56])]
                    ],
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
                            [
                                'let*',
                                [
                                    [d0, i64, ['xor', c0, xa_air_rt_w1d_aes_rr2(c0)]],
                                    [d1, i64, ['xor', c1, xa_air_rt_w1d_aes_rr2(c1)]],
                                    [d2, i64, ['xor', c2, xa_air_rt_w1d_aes_rr2(c2)]],
                                    [d3, i64, ['xor', c3, xa_air_rt_w1d_aes_rr2(c3)]],
                                    [d4, i64, ['xor', c4, xa_air_rt_w1d_aes_rr2(c4)]],
                                    [d5, i64, ['xor', c5, xa_air_rt_w1d_aes_rr2(c5)]],
                                    [d6, i64, ['xor', c6, xa_air_rt_w1d_aes_rr2(c6)]],
                                    [d7, i64, ['xor', c7, xa_air_rt_w1d_aes_rr2(c7)]],
                                    [b0, i64, ['xor', c0, d6]],
                                    [b1, i64, ['xor', c1, ['xor', d7, d6]]],
                                    [b2, i64, ['xor', c2, ['xor', d0, d7]]],
                                    [b3, i64, ['xor', c3, ['xor', d1, d6]]],
                                    [b4, i64, ['xor', c4, ['xor', ['xor', d2, d7], d6]]],
                                    [b5, i64, ['xor', c5, ['xor', d3, d7]]],
                                    [b6, i64, ['xor', c6, d4]],
                                    [b7, i64, ['xor', c7, d5]],
                                    [v0, i64, xa_air_rt_w1d_aes_rr1(b0)],
                                    [v1, i64, xa_air_rt_w1d_aes_rr1(b1)],
                                    [v2, i64, xa_air_rt_w1d_aes_rr1(b2)],
                                    [v3, i64, xa_air_rt_w1d_aes_rr1(b3)],
                                    [v4, i64, xa_air_rt_w1d_aes_rr1(b4)],
                                    [v5, i64, xa_air_rt_w1d_aes_rr1(b5)],
                                    [v6, i64, xa_air_rt_w1d_aes_rr1(b6)],
                                    [v7, i64, xa_air_rt_w1d_aes_rr1(b7)],
                                    [t0, i64, ['xor', b0, v0]],
                                    [t1, i64, ['xor', b1, v1]],
                                    [t2, i64, ['xor', b2, v2]],
                                    [t3, i64, ['xor', b3, v3]],
                                    [t4, i64, ['xor', b4, v4]],
                                    [t5, i64, ['xor', b5, v5]],
                                    [t6, i64, ['xor', b6, v6]],
                                    [t7, i64, ['xor', b7, v7]]
                                ],
                                [store, i64, pl, 0, ['xor', ['xor', t7, v0], xa_air_rt_w1d_aes_rr2(t0)]],
                                [store, i64, pl, 8, ['xor', ['xor', ['xor', t0, t7], v1], xa_air_rt_w1d_aes_rr2(t1)]],
                                [store, i64, pl, 16, ['xor', ['xor', t1, v2], xa_air_rt_w1d_aes_rr2(t2)]],
                                [store, i64, pl, 24, ['xor', ['xor', ['xor', t2, t7], v3], xa_air_rt_w1d_aes_rr2(t3)]],
                                [store, i64, pl, 32, ['xor', ['xor', ['xor', t3, t7], v4], xa_air_rt_w1d_aes_rr2(t4)]],
                                [store, i64, pl, 40, ['xor', ['xor', t4, v5], xa_air_rt_w1d_aes_rr2(t5)]],
                                [store, i64, pl, 48, ['xor', ['xor', t5, v6], xa_air_rt_w1d_aes_rr2(t6)]],
                                [store, i64, pl, 56, ['xor', ['xor', t6, v7], xa_air_rt_w1d_aes_rr2(t7)]]
                            ],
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

%% Variable-base 4-bit odd-signed-window P-256 scalar multiplication helper for `i64-vec-ecc` op 16 (e=1).
% local
xa_air_rt_w1d_ecc_vmul_routine() ->
    [
        [
            routine,
            "rt_w1d_ecc_p256_vmul",
            [['$x7', sb, kp, hw]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [k, ptr, ['i64->ptr', kp]],
                    [
                        '$x2',
                        k0,
                        [load, i64, k, 0],
                        k1,
                        [load, i64, k, 8],
                        k2,
                        [load, i64, k, 16],
                        k3,
                        [load, i64, k, 24],
                        k4,
                        [load, i64, k, 32],
                        w0,
                        ['or', k0, [shl, k1, 52]],
                        w1,
                        ['or', [shr, k1, 12], [shl, k2, 40]],
                        w2,
                        ['or', [shr, k2, 24], [shl, k3, 28]],
                        w3,
                        ['or', [shr, k3, 36], [shl, k4, 16]]
                    ],
                    [qt, ptr, [alloca, 512]],
                    [qti, i64, ['ptr->i64', qt]],
                    [u, ptr, [alloca, 32]],
                    [z0, ptr, [alloca, 32]],
                    [ny, ptr, [alloca, 32]],
                    ['$x2', z0i, ['ptr->i64', z0], nyi, ['ptr->i64', ny], m, 0]
                ],
                [
                    while,
                    ['<', m, 8],
                    [memcpy, ['ptr+', qt, [shl, m, 6]], ['i64->ptr', ['+', ['+', sb, 800], ['*', m, 96]]], 64],
                    ['$x23', m, 1]
                ],
                [
                    '$x3',
                    u,
                    0,
                    ['or', [shr, w0, 1], [shl, w1, 63]],
                    8,
                    ['or', [shr, w1, 1], [shl, w2, 63]],
                    16,
                    ['or', [shr, w2, 1], [shl, w3, 63]],
                    24,
                    [shr, w3, 1]
                ],
                [memset, z0, 0, 32],
                [
                    '$x9',
                    [idx63, ['and', [shr, [load, i64, u, 24], 60], 7]],
                    [
                        '$x12',
                        hw,
                        ['call-void', "rt_ecc_lookup_hw", sb, qti, 2, 8, idx63],
                        ['call-void', "rt_w1d_ecc_lookup", sb, qti, 8, 8, idx63]
                    ],
                    [memcpy, ['i64->ptr', ['+', sb, 64]], ['i64->ptr', ['+', sb, 672]], 32]
                ],
                [
                    '$x9',
                    [j, 62],
                    [
                        while,
                        ['>=', j, 1],
                        [
                            '$x8',
                            [
                                wj,
                                [load, i64, u, [shl, [shr, j, 4], 3]],
                                vj,
                                ['and', [shr, wj, [shl, ['and', j, 15], 2]], 15],
                                neg,
                                ['xor', [shr, vj, 3], 1],
                                idx,
                                ['and', ['xor', vj, ['-', 0, neg]], 7]
                            ],
                            [
                                '$x12',
                                hw,
                                [
                                    progn,
                                    ['call-void', "rt_p256_dbl_hw", sb, 4],
                                    ['call-void', "rt_ecc_lookup_hw", ['+', sb, 96], qti, 2, 8, idx],
                                    ['call-void', "rt_p256_madd_hw", sb, ['+', sb, 96], neg, ['+', sb, 320]]
                                ],
                                [
                                    progn,
                                    ['call-void', "rt_w1d_ecc_p256_dbl_sw", sb, 4],
                                    ['call-void', "rt_w1d_ecc_lookup", ['+', sb, 96], qti, 8, 8, idx],
                                    ['call-void', "rt_w1d_ecc_p256_madd_sw", sb, ['+', sb, 96], neg, ['+', sb, 320]]
                                ]
                            ]
                        ],
                        ['$x24', j, 1]
                    ]
                ],
                [
                    '$x8',
                    [
                        v0,
                        ['and', [load, i64, u, 0], 15],
                        neg0,
                        ['xor', [shr, v0, 3], 1],
                        idx0,
                        ['and', ['xor', v0, ['-', 0, neg0]], 7]
                    ],
                    [
                        '$x12',
                        hw,
                        [
                            progn,
                            ['call-void', "rt_p256_dbl_hw", sb, 4],
                            ['call-void', "rt_ecc_lookup_hw", ['+', sb, 192], qti, 2, 8, idx0],
                            ['call-void', "rt_p256_sub_hw", nyi, z0i, ['+', sb, 224]]
                        ],
                        [
                            progn,
                            ['call-void', "rt_w1d_ecc_p256_dbl_sw", sb, 4],
                            ['call-void', "rt_w1d_ecc_lookup", ['+', sb, 192], qti, 8, 8, idx0],
                            ['call-void', "rt_w1d_ecc_sub", nyi, z0i, ['+', sb, 224], 1]
                        ]
                    ],
                    ['call-void', "rt_w1d_ecc_cmov", ['+', sb, 224], nyi, 4, ['-', 0, neg0]],
                    [memcpy, ['i64->ptr', ['+', sb, 256]], ['i64->ptr', ['+', sb, 672]], 32]
                ],
                ['call-void', "rt_w1d_aead_zero_buf", qt, 512],
                ['call-void', "rt_w1d_aead_zero_buf", u, 32],
                ['call-void', "rt_w1d_aead_zero_buf", ny, 32]
            ]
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
            xa_append_fast(xa_air_rt_w1d_aes_mode_builtins(), xa_air_rt_w1d_ecc_vmul_routine())
        )
    )
)).

%% Complete SHA-1, HMAC-SHA1, and AES block-mode routine list merged into `xa-air-rt-w1d-routines` (eagerly expanded).
xa_air_rt_w1d_sha1_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_w1d_sha1_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Lazy SHA-1, HMAC-SHA1, and AES block-mode routine list merged into `xa-air-rt-w1d-routines-lazy` (expanded on demand).
xa_air_rt_w1d_sha1_routines_lazy() ->
    xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_sha1_raw(), w2p, nil, nil).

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


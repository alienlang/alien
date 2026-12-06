% [Alien pure view (erlang) | 10 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1d_aead_data/0, xa_air_rt_w1d_aead_nonx64_stubs/0, xa_air_rt_w1d_aead_a64_stubs/0, xa_air_rt_w1d_aead_routines/0]).

%% Data definitions for AEAD: lazy CPUID flag word, public AES Rcon, and error strings.
xa_air_rt_w1d_aead_data() ->
    [
        [data, "rt_d_aead_hw_flags", "raw", [0, 0, 0, 0, 0, 0, 0, 0]],
        [data, "rt_d_aead_bad_key", "string", "AEAD: invalid key length\n"],
        [data, "rt_d_aead_bad_nonce", "string", "AEAD: invalid nonce length\n"],
        [data, "rt_d_aead_bad_blk", "string", "AES-128-ECB: block must be 16 bytes\n"],
        [data, "rt_d_aead_too_long", "string", "AEAD: plaintext exceeds the per-nonce length limit\n"],
        [data, "rt_d_aes_rcon", "raw", [1, 2, 4, 8, 16, 32, 64, 128, 27, 54, 0, 0, 0, 0, 0, 0]]
    ].

%% Portable AES-128/256 key expansion (16 B -> 176 B, 32 B -> 240 B) and single-block encryption with `nr` rounds.
% local
xa_air_rt_w1d_aead_aes_sw() ->
    [
        [
            routine,
            "rt_w1d_aes_gf8_mul",
            [[x, i64], [y, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[a, i64, x], [b, i64, y], [p, i64, 0], [i, i64, 0]],
                [
                    while,
                    ['<', i, 8],
                    [
                        'let',
                        [[lo, i64, ['and', b, 72340172838076673]], [hi, i64, ['and', [shr, a, 7], 72340172838076673]]],
                        ['set!', p, ['xor', p, ['and', a, ['*', lo, 255]]]],
                        ['set!', a, ['xor', ['and', [shl, a, 1], -72340172838076674], ['*', hi, 27]]],
                        ['set!', b, [shr, b, 1]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, p]
            ]
        ],
        [
            routine,
            "rt_w1d_aes_byte_rot",
            [[x, i64], [n, i64], [mask, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, ['or', ['and', [shl, x, n], mask], ['and', [shr, x, ['-', 8, n]], ['xor', mask, -1]]]]
        ],
        [
            routine,
            "rt_w1d_aes_sub_bytes",
            [[x, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [a2, i64, [call, "rt_w1d_aes_gf8_mul", x, x]],
                    [a3, i64, [call, "rt_w1d_aes_gf8_mul", a2, x]],
                    [a6, i64, [call, "rt_w1d_aes_gf8_mul", a3, a3]],
                    [a12, i64, [call, "rt_w1d_aes_gf8_mul", a6, a6]],
                    [a15, i64, [call, "rt_w1d_aes_gf8_mul", a12, a3]],
                    [a30, i64, [call, "rt_w1d_aes_gf8_mul", a15, a15]],
                    [a60, i64, [call, "rt_w1d_aes_gf8_mul", a30, a30]],
                    [a120, i64, [call, "rt_w1d_aes_gf8_mul", a60, a60]],
                    [a240, i64, [call, "rt_w1d_aes_gf8_mul", a120, a120]],
                    [a252, i64, [call, "rt_w1d_aes_gf8_mul", a240, a12]],
                    [a, i64, [call, "rt_w1d_aes_gf8_mul", a252, a2]],
                    [r1, i64, [call, "rt_w1d_aes_byte_rot", a, 1, -72340172838076674]],
                    [r2, i64, [call, "rt_w1d_aes_byte_rot", a, 2, -217020518514230020]],
                    [r3, i64, [call, "rt_w1d_aes_byte_rot", a, 3, -506381209866536712]],
                    [r4, i64, [call, "rt_w1d_aes_byte_rot", a, 4, -1085102592571150096]]
                ],
                [ret, ['xor', ['xor', ['xor', a, r1], ['xor', r2, r3]], ['xor', r4, 7161677110969590627]]]
            ]
        ],
        [
            routine,
            "rt_w1d_aes128_expand_sw",
            [[kp, i64], [rk, ptr]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[rc, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_aes_rcon"]]]]],
                [memcpy, rk, ['i64->ptr', kp], 16],
                [
                    'let',
                    [[r, i64, 0]],
                    [
                        while,
                        ['<', r, 10],
                        [
                            'let*',
                            [
                                [po, i64, ['*', r, 16]],
                                [no, i64, ['+', po, 16]],
                                [word, i64, [zext, i64, [load, i32, rk, ['+', po, 12]]]],
                                [rot, i64, ['or', [shr, word, 8], [shl, word, 24]]],
                                [sb, i64, [call, "rt_w1d_aes_sub_bytes", rot]],
                                [first, i32, [trunc, i32, ['xor', sb, [zext, i64, [load, i8, rc, r]]]]]
                            ],
                            [store, i32, rk, no, [trunc, i32, ['xor', [zext, i64, [load, i32, rk, po]], [zext, i64, first]]]],
                            [
                                'let',
                                [[j, i64, 4]],
                                [
                                    while,
                                    ['<', j, 16],
                                    [
                                        store,
                                        i8,
                                        rk,
                                        ['+', no, j],
                                        [
                                            trunc,
                                            i8,
                                            [
                                                'xor',
                                                [zext, i64, [load, i8, rk, ['+', po, j]]],
                                                [zext, i64, [load, i8, rk, ['+', no, ['-', j, 4]]]]
                                            ]
                                        ]
                                    ],
                                    ['set!', j, ['+', j, 1]]
                                ]
                            ]
                        ],
                        ['set!', r, ['+', r, 1]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_aes256_expand_sw",
            [[kp, i64], [rk, ptr]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[rc, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_aes_rcon"]]]]],
                [memcpy, rk, ['i64->ptr', kp], 32],
                [
                    'let',
                    [[i, i64, 8]],
                    [
                        while,
                        ['<', i, 60],
                        [
                            'let*',
                            [
                                [prev, i64, [zext, i64, [load, i32, rk, ['*', ['-', i, 1], 4]]]],
                                [m, i64, ['and', i, 7]],
                                [rot, i64, ['or', [shr, prev, 8], [shl, prev, 24]]],
                                [
                                    tw,
                                    i64,
                                    [
                                        'if',
                                        ['==', m, 0],
                                        ['xor', [call, "rt_w1d_aes_sub_bytes", rot], [zext, i64, [load, i8, rc, ['-', [shr, i, 3], 1]]]],
                                        ['if', ['==', m, 4], [call, "rt_w1d_aes_sub_bytes", prev], prev]
                                    ]
                                ]
                            ],
                            [
                                store,
                                i32,
                                rk,
                                ['*', i, 4],
                                [trunc, i32, ['xor', [zext, i64, [load, i32, rk, ['*', ['-', i, 8], 4]]], tw]]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_aes_xtime",
            [[x, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[hi, i64, ['and', [shr, x, 7], 1]], [m, i64, ['-', 0, hi]]],
                [ret, ['and', ['xor', [shl, x, 1], ['and', m, 27]], 255]]
            ]
        ],
        [
            routine,
            "rt_w1d_aes_enc_sw",
            [[rk, ptr], [nr, i64], [inp, i64], [outp, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[st, ptr, [alloca, 32]], [ip, ptr, ['i64->ptr', inp]], [op, ptr, ['i64->ptr', outp]], [i, i64, 0]],
                [
                    while,
                    ['<', i, 16],
                    [
                        store,
                        i8,
                        st,
                        i,
                        [trunc, i8, ['xor', [zext, i64, [load, i8, ip, i]], [zext, i64, [load, i8, rk, i]]]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [
                    'let',
                    [[r, i64, 1]],
                    [
                        while,
                        ['<=', r, nr],
                        [
                            'let',
                            [[ro, i64, ['*', r, 16]]],
                            [store, i64, st, 0, [call, "rt_w1d_aes_sub_bytes", [load, i64, st, 0]]],
                            [store, i64, st, 8, [call, "rt_w1d_aes_sub_bytes", [load, i64, st, 8]]],
                            [store, i8, st, 16, [load, i8, st, 0]],
                            [store, i8, st, 17, [load, i8, st, 5]],
                            [store, i8, st, 18, [load, i8, st, 10]],
                            [store, i8, st, 19, [load, i8, st, 15]],
                            [store, i8, st, 20, [load, i8, st, 4]],
                            [store, i8, st, 21, [load, i8, st, 9]],
                            [store, i8, st, 22, [load, i8, st, 14]],
                            [store, i8, st, 23, [load, i8, st, 3]],
                            [store, i8, st, 24, [load, i8, st, 8]],
                            [store, i8, st, 25, [load, i8, st, 13]],
                            [store, i8, st, 26, [load, i8, st, 2]],
                            [store, i8, st, 27, [load, i8, st, 7]],
                            [store, i8, st, 28, [load, i8, st, 12]],
                            [store, i8, st, 29, [load, i8, st, 1]],
                            [store, i8, st, 30, [load, i8, st, 6]],
                            [store, i8, st, 31, [load, i8, st, 11]],
                            [
                                'if',
                                ['<', r, nr],
                                [
                                    'let',
                                    [[c, i64, 0]],
                                    [
                                        while,
                                        ['<', c, 16],
                                        [
                                            'let*',
                                            [
                                                [a0, i64, [zext, i64, [load, i8, st, ['+', 16, c]]]],
                                                [a1, i64, [zext, i64, [load, i8, st, ['+', 17, c]]]],
                                                [a2, i64, [zext, i64, [load, i8, st, ['+', 18, c]]]],
                                                [a3, i64, [zext, i64, [load, i8, st, ['+', 19, c]]]],
                                                [t0, i64, ['xor', ['xor', a0, a1], ['xor', a2, a3]]],
                                                [x0, i64, [call, "rt_w1d_aes_xtime", ['xor', a0, a1]]],
                                                [x1, i64, [call, "rt_w1d_aes_xtime", ['xor', a1, a2]]],
                                                [x2, i64, [call, "rt_w1d_aes_xtime", ['xor', a2, a3]]],
                                                [x3, i64, [call, "rt_w1d_aes_xtime", ['xor', a3, a0]]]
                                            ],
                                            [
                                                store,
                                                i8,
                                                st,
                                                c,
                                                [trunc, i8, ['xor', ['xor', a0, ['xor', t0, x0]], [zext, i64, [load, i8, rk, ['+', ro, c]]]]]
                                            ],
                                            [
                                                store,
                                                i8,
                                                st,
                                                ['+', c, 1],
                                                [
                                                    trunc,
                                                    i8,
                                                    ['xor', ['xor', a1, ['xor', t0, x1]], [zext, i64, [load, i8, rk, ['+', ro, ['+', c, 1]]]]]
                                                ]
                                            ],
                                            [
                                                store,
                                                i8,
                                                st,
                                                ['+', c, 2],
                                                [
                                                    trunc,
                                                    i8,
                                                    ['xor', ['xor', a2, ['xor', t0, x2]], [zext, i64, [load, i8, rk, ['+', ro, ['+', c, 2]]]]]
                                                ]
                                            ],
                                            [
                                                store,
                                                i8,
                                                st,
                                                ['+', c, 3],
                                                [
                                                    trunc,
                                                    i8,
                                                    ['xor', ['xor', a3, ['xor', t0, x3]], [zext, i64, [load, i8, rk, ['+', ro, ['+', c, 3]]]]]
                                                ]
                                            ]
                                        ],
                                        ['set!', c, ['+', c, 4]]
                                    ]
                                ],
                                [
                                    'let',
                                    [[k, i64, 0]],
                                    [
                                        while,
                                        ['<', k, 16],
                                        [
                                            store,
                                            i8,
                                            op,
                                            k,
                                            [
                                                trunc,
                                                i8,
                                                ['xor', [zext, i64, [load, i8, st, ['+', 16, k]]], [zext, i64, [load, i8, rk, ['+', ro, k]]]]
                                            ]
                                        ],
                                        ['set!', k, ['+', k, 1]]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', r, ['+', r, 1]]
                    ]
                ]
            ]
        ]
    ].

%% Portable GHASH + AES-128/256-GCM fallback (`rt_w1d_ghash_mul_sw`, `rt_w1d_ghash_update_sw`, `rt_w1d_aes_gcm_sw`).
% local
xa_air_rt_w1d_aead_gcm_sw() ->
    [
        [
            routine,
            "rt_w1d_ghash_mul_sw",
            [[x, ptr], [h, ptr]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [xh, i64, [load, i64, x, 0]],
                    [xl, i64, [load, i64, x, 8]],
                    [vh, i64, [load, i64, h, 0]],
                    [vl, i64, [load, i64, h, 8]],
                    [zh, i64, 0],
                    [zl, i64, 0],
                    [i, i64, 0]
                ],
                [
                    while,
                    ['<', i, 128],
                    [
                        'let*',
                        [
                            [
                                bit,
                                i64,
                                ['if', ['<', i, 64], ['and', [shr, xh, ['-', 63, i]], 1], ['and', [shr, xl, ['-', 127, i]], 1]]
                            ],
                            [mask, i64, ['-', 0, bit]]
                        ],
                        ['set!', zh, ['xor', zh, ['and', vh, mask]]],
                        ['set!', zl, ['xor', zl, ['and', vl, mask]]],
                        [
                            'let*',
                            [[lsb, i64, ['and', vl, 1]], [rm, i64, ['-', 0, lsb]]],
                            ['set!', vl, ['or', [shr, vl, 1], [shl, vh, 63]]],
                            ['set!', vh, ['xor', [shr, vh, 1], ['and', rm, -2233785415175766016]]]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [store, i64, x, 0, zh],
                [store, i64, x, 8, zl]
            ]
        ],
        [
            routine,
            "rt_w1d_ghash_update_sw",
            [[x, ptr], [h, ptr], [bp, i64], [blen, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[pos, i64, 0], [tmp, ptr, [alloca, 16]]],
                [
                    while,
                    ['<=', ['+', pos, 16], blen],
                    [
                        'let*',
                        [
                            [p, ptr, ['i64->ptr', ['+', bp, pos]]],
                            [bh, i64, [bswap64, [load, i64, p, 0]]],
                            [bl, i64, [bswap64, [load, i64, p, 8]]]
                        ],
                        [store, i64, x, 0, ['xor', [load, i64, x, 0], bh]],
                        [store, i64, x, 8, ['xor', [load, i64, x, 8], bl]],
                        ['call-void', "rt_w1d_ghash_mul_sw", x, h]
                    ],
                    ['set!', pos, ['+', pos, 16]]
                ],
                [
                    'if',
                    ['<', pos, blen],
                    [
                        'let',
                        [['rem', i64, ['-', blen, pos]]],
                        [store, i64, tmp, 0, 0],
                        [store, i64, tmp, 8, 0],
                        [memcpy, tmp, ['i64->ptr', ['+', bp, pos]], 'rem'],
                        [store, i64, x, 0, ['xor', [load, i64, x, 0], [bswap64, [load, i64, tmp, 0]]]],
                        [store, i64, x, 8, ['xor', [load, i64, x, 8], [bswap64, [load, i64, tmp, 8]]]],
                        ['call-void', "rt_w1d_ghash_mul_sw", x, h]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_gcm_tag_sw",
            [[x, ptr], [h, ptr], [ej0, ptr], [alen, i64], [ilen, i64], [tp, ptr]],
            '->',
            nil,
            [attrs, noguard],
            [store, i64, x, 0, ['xor', [load, i64, x, 0], [shl, alen, 3]]],
            [store, i64, x, 8, ['xor', [load, i64, x, 8], [shl, ilen, 3]]],
            ['call-void', "rt_w1d_ghash_mul_sw", x, h],
            [store, i64, tp, 0, ['xor', [bswap64, [load, i64, x, 0]], [load, i64, ej0, 0]]],
            [store, i64, tp, 8, ['xor', [bswap64, [load, i64, x, 8]], [load, i64, ej0, 8]]]
        ],
        [
            routine,
            "rt_w1d_aes_gcm_sw",
            [[ctx, ptr], [nr, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [kp, i64, [load, i64, ctx, 0]],
                    [np, i64, [load, i64, ctx, 8]],
                    [ap, i64, [load, i64, ctx, 16]],
                    [alen, i64, [load, i64, ctx, 24]],
                    [inp, i64, [load, i64, ctx, 32]],
                    [ilen, i64, [load, i64, ctx, 40]],
                    [outp, i64, [load, i64, ctx, 48]],
                    [tagp, i64, [load, i64, ctx, 56]],
                    [isdec, i64, [load, i64, ctx, 64]],
                    [rk, ptr, [alloca, 240]],
                    [hraw, ptr, [alloca, 16]],
                    [h, ptr, [alloca, 16]],
                    [x, ptr, [alloca, 16]],
                    [j0, ptr, [alloca, 16]],
                    [ej0, ptr, [alloca, 16]],
                    [ks, ptr, [alloca, 16]]
                ],
                [
                    'if',
                    ['==', nr, 14],
                    ['call-void', "rt_w1d_aes256_expand_sw", kp, rk],
                    ['call-void', "rt_w1d_aes128_expand_sw", kp, rk]
                ],
                [store, i64, hraw, 0, 0],
                [store, i64, hraw, 8, 0],
                ['call-void', "rt_w1d_aes_enc_sw", rk, nr, ['ptr->i64', hraw], ['ptr->i64', hraw]],
                [store, i64, h, 0, [bswap64, [load, i64, hraw, 0]]],
                [store, i64, h, 8, [bswap64, [load, i64, hraw, 8]]],
                [memcpy, j0, ['i64->ptr', np], 12],
                [store, i32, j0, 12, [bswap32, [trunc, i32, 1]]],
                ['call-void', "rt_w1d_aes_enc_sw", rk, nr, ['ptr->i64', j0], ['ptr->i64', ej0]],
                [store, i64, x, 0, 0],
                [store, i64, x, 8, 0],
                ['call-void', "rt_w1d_ghash_update_sw", x, h, ap, alen],
                [
                    'if',
                    ['!=', isdec, 0],
                    [
                        'let',
                        [[tag, ptr, [alloca, 16]]],
                        ['call-void', "rt_w1d_ghash_update_sw", x, h, inp, ilen],
                        ['call-void', "rt_w1d_gcm_tag_sw", x, h, ej0, alen, ilen, tag],
                        ['if', ['!=', [call, "rt_w1d_aead_tag_eq", ['ptr->i64', tag], tagp], 1], [ret, 0]]
                    ]
                ],
                [
                    'let',
                    [[ctr, i64, 2], [pos, i64, 0]],
                    [
                        while,
                        ['<', pos, ilen],
                        [store, i32, j0, 12, [bswap32, [trunc, i32, ctr]]],
                        ['set!', ctr, ['and', ['+', ctr, 1], 4294967295]],
                        ['call-void', "rt_w1d_aes_enc_sw", rk, nr, ['ptr->i64', j0], ['ptr->i64', ks]],
                        [
                            'let',
                            [['rem', i64, ['-', ilen, pos]]],
                            [
                                'if',
                                ['>=', 'rem', 16],
                                [
                                    'let',
                                    [[ip, ptr, ['i64->ptr', ['+', inp, pos]]], [op, ptr, ['i64->ptr', ['+', outp, pos]]]],
                                    [store, i64, op, 0, ['xor', [load, i64, ip, 0], [load, i64, ks, 0]]],
                                    [store, i64, op, 8, ['xor', [load, i64, ip, 8], [load, i64, ks, 8]]],
                                    ['set!', pos, ['+', pos, 16]]
                                ],
                                [
                                    'let',
                                    [[k, i64, 0]],
                                    [
                                        while,
                                        ['<', k, 'rem'],
                                        [
                                            store,
                                            i8,
                                            ['i64->ptr', ['+', outp, ['+', pos, k]]],
                                            0,
                                            [
                                                trunc,
                                                i8,
                                                [
                                                    'xor',
                                                    [zext, i64, [load, i8, ['i64->ptr', ['+', inp, ['+', pos, k]]], 0]],
                                                    [zext, i64, [load, i8, ks, k]]
                                                ]
                                            ]
                                        ],
                                        ['set!', k, ['+', k, 1]]
                                    ],
                                    ['set!', pos, ilen]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', isdec, 0],
                    [
                        progn,
                        ['call-void', "rt_w1d_ghash_update_sw", x, h, outp, ilen],
                        ['call-void', "rt_w1d_gcm_tag_sw", x, h, ej0, alen, ilen, ['i64->ptr', tagp]]
                    ]
                ],
                [ret, 1]
            ]
        ]
    ].

%% Portable RFC 8439 ChaCha20 1-block and XOR stream routines (`rt_w1d_chacha20_block_sw`, `rt_w1d_chacha20_xor_sw`).
% local
xa_air_rt_w1d_aead_chacha_sw() ->
    [
        [
            routine,
            "rt_w1d_chacha20_block_sw",
            [[kp, i64], [np, i64], [ctr, i64], [out64, ptr]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [k, ptr, ['i64->ptr', kp]],
                    [n, ptr, ['i64->ptr', np]],
                    [s0, i64, 1634760805],
                    [s1, i64, 857760878],
                    [s2, i64, 2036477234],
                    [s3, i64, 1797285236],
                    [s4, i64, [zext, i64, [load, i32, k, 0]]],
                    [s5, i64, [zext, i64, [load, i32, k, 4]]],
                    [s6, i64, [zext, i64, [load, i32, k, 8]]],
                    [s7, i64, [zext, i64, [load, i32, k, 12]]],
                    [s8, i64, [zext, i64, [load, i32, k, 16]]],
                    [s9, i64, [zext, i64, [load, i32, k, 20]]],
                    [s10, i64, [zext, i64, [load, i32, k, 24]]],
                    [s11, i64, [zext, i64, [load, i32, k, 28]]],
                    [s12, i64, ctr],
                    [s13, i64, [zext, i64, [load, i32, n, 0]]],
                    [s14, i64, [zext, i64, [load, i32, n, 4]]],
                    [s15, i64, [zext, i64, [load, i32, n, 8]]],
                    [x0, i64, s0],
                    [x1, i64, s1],
                    [x2, i64, s2],
                    [x3, i64, s3],
                    [x4, i64, s4],
                    [x5, i64, s5],
                    [x6, i64, s6],
                    [x7, i64, s7],
                    [x8, i64, s8],
                    [x9, i64, s9],
                    [x10, i64, s10],
                    [x11, i64, s11],
                    [x12, i64, s12],
                    [x13, i64, s13],
                    [x14, i64, s14],
                    [x15, i64, s15],
                    [r, i64, 0]
                ],
                [
                    while,
                    ['<', r, 10],
                    ['set!', x0, ['+', x0, x4]],
                    ['set!', x12, [rotr32, ['xor', x12, x0], 16]],
                    ['set!', x8, ['+', x8, x12]],
                    ['set!', x4, [rotr32, ['xor', x4, x8], 20]],
                    ['set!', x0, ['+', x0, x4]],
                    ['set!', x12, [rotr32, ['xor', x12, x0], 24]],
                    ['set!', x8, ['+', x8, x12]],
                    ['set!', x4, [rotr32, ['xor', x4, x8], 25]],
                    ['set!', x1, ['+', x1, x5]],
                    ['set!', x13, [rotr32, ['xor', x13, x1], 16]],
                    ['set!', x9, ['+', x9, x13]],
                    ['set!', x5, [rotr32, ['xor', x5, x9], 20]],
                    ['set!', x1, ['+', x1, x5]],
                    ['set!', x13, [rotr32, ['xor', x13, x1], 24]],
                    ['set!', x9, ['+', x9, x13]],
                    ['set!', x5, [rotr32, ['xor', x5, x9], 25]],
                    ['set!', x2, ['+', x2, x6]],
                    ['set!', x14, [rotr32, ['xor', x14, x2], 16]],
                    ['set!', x10, ['+', x10, x14]],
                    ['set!', x6, [rotr32, ['xor', x6, x10], 20]],
                    ['set!', x2, ['+', x2, x6]],
                    ['set!', x14, [rotr32, ['xor', x14, x2], 24]],
                    ['set!', x10, ['+', x10, x14]],
                    ['set!', x6, [rotr32, ['xor', x6, x10], 25]],
                    ['set!', x3, ['+', x3, x7]],
                    ['set!', x15, [rotr32, ['xor', x15, x3], 16]],
                    ['set!', x11, ['+', x11, x15]],
                    ['set!', x7, [rotr32, ['xor', x7, x11], 20]],
                    ['set!', x3, ['+', x3, x7]],
                    ['set!', x15, [rotr32, ['xor', x15, x3], 24]],
                    ['set!', x11, ['+', x11, x15]],
                    ['set!', x7, [rotr32, ['xor', x7, x11], 25]],
                    ['set!', x0, ['+', x0, x5]],
                    ['set!', x15, [rotr32, ['xor', x15, x0], 16]],
                    ['set!', x10, ['+', x10, x15]],
                    ['set!', x5, [rotr32, ['xor', x5, x10], 20]],
                    ['set!', x0, ['+', x0, x5]],
                    ['set!', x15, [rotr32, ['xor', x15, x0], 24]],
                    ['set!', x10, ['+', x10, x15]],
                    ['set!', x5, [rotr32, ['xor', x5, x10], 25]],
                    ['set!', x1, ['+', x1, x6]],
                    ['set!', x12, [rotr32, ['xor', x12, x1], 16]],
                    ['set!', x11, ['+', x11, x12]],
                    ['set!', x6, [rotr32, ['xor', x6, x11], 20]],
                    ['set!', x1, ['+', x1, x6]],
                    ['set!', x12, [rotr32, ['xor', x12, x1], 24]],
                    ['set!', x11, ['+', x11, x12]],
                    ['set!', x6, [rotr32, ['xor', x6, x11], 25]],
                    ['set!', x2, ['+', x2, x7]],
                    ['set!', x13, [rotr32, ['xor', x13, x2], 16]],
                    ['set!', x8, ['+', x8, x13]],
                    ['set!', x7, [rotr32, ['xor', x7, x8], 20]],
                    ['set!', x2, ['+', x2, x7]],
                    ['set!', x13, [rotr32, ['xor', x13, x2], 24]],
                    ['set!', x8, ['+', x8, x13]],
                    ['set!', x7, [rotr32, ['xor', x7, x8], 25]],
                    ['set!', x3, ['+', x3, x4]],
                    ['set!', x14, [rotr32, ['xor', x14, x3], 16]],
                    ['set!', x9, ['+', x9, x14]],
                    ['set!', x4, [rotr32, ['xor', x4, x9], 20]],
                    ['set!', x3, ['+', x3, x4]],
                    ['set!', x14, [rotr32, ['xor', x14, x3], 24]],
                    ['set!', x9, ['+', x9, x14]],
                    ['set!', x4, [rotr32, ['xor', x4, x9], 25]],
                    ['set!', r, ['+', r, 1]]
                ],
                [store, i32, out64, 0, [trunc, i32, ['+', x0, s0]]],
                [store, i32, out64, 4, [trunc, i32, ['+', x1, s1]]],
                [store, i32, out64, 8, [trunc, i32, ['+', x2, s2]]],
                [store, i32, out64, 12, [trunc, i32, ['+', x3, s3]]],
                [store, i32, out64, 16, [trunc, i32, ['+', x4, s4]]],
                [store, i32, out64, 20, [trunc, i32, ['+', x5, s5]]],
                [store, i32, out64, 24, [trunc, i32, ['+', x6, s6]]],
                [store, i32, out64, 28, [trunc, i32, ['+', x7, s7]]],
                [store, i32, out64, 32, [trunc, i32, ['+', x8, s8]]],
                [store, i32, out64, 36, [trunc, i32, ['+', x9, s9]]],
                [store, i32, out64, 40, [trunc, i32, ['+', x10, s10]]],
                [store, i32, out64, 44, [trunc, i32, ['+', x11, s11]]],
                [store, i32, out64, 48, [trunc, i32, ['+', x12, s12]]],
                [store, i32, out64, 52, [trunc, i32, ['+', x13, s13]]],
                [store, i32, out64, 56, [trunc, i32, ['+', x14, s14]]],
                [store, i32, out64, 60, [trunc, i32, ['+', x15, s15]]]
            ]
        ],
        [
            routine,
            "rt_w1d_chacha20_xor_sw",
            [[kp, i64], [np, i64], [ctr, i64], [inp, i64], [ilen, i64], [outp, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[ks, ptr, [alloca, 64]], [pos, i64, 0]],
                [
                    while,
                    ['<', pos, ilen],
                    ['call-void', "rt_w1d_chacha20_block_sw", kp, np, ctr, ks],
                    ['set!', ctr, ['and', ['+', ctr, 1], 4294967295]],
                    [
                        'let',
                        [['rem', i64, ['-', ilen, pos]]],
                        [
                            'if',
                            ['>=', 'rem', 64],
                            [
                                'let',
                                [[j, i64, 0]],
                                [
                                    while,
                                    ['<', j, 64],
                                    [
                                        store,
                                        i64,
                                        ['i64->ptr', ['+', outp, ['+', pos, j]]],
                                        0,
                                        ['xor', [load, i64, ['i64->ptr', ['+', inp, ['+', pos, j]]], 0], [load, i64, ks, j]]
                                    ],
                                    ['set!', j, ['+', j, 8]]
                                ],
                                ['set!', pos, ['+', pos, 64]]
                            ],
                            [
                                'let',
                                [[k, i64, 0]],
                                [
                                    while,
                                    ['<', k, 'rem'],
                                    [
                                        store,
                                        i8,
                                        ['i64->ptr', ['+', outp, ['+', pos, k]]],
                                        0,
                                        [
                                            trunc,
                                            i8,
                                            [
                                                'xor',
                                                [zext, i64, [load, i8, ['i64->ptr', ['+', inp, ['+', pos, k]]], 0]],
                                                [zext, i64, [load, i8, ks, k]]
                                            ]
                                        ]
                                    ],
                                    ['set!', k, ['+', k, 1]]
                                ],
                                ['set!', pos, ilen]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Fast constant-time 5x26-bit Poly1305 (Donna layout) for RFC 8439 AEAD MAC.
% local
xa_air_rt_w1d_aead_poly1305() ->
    [
        [
            routine,
            "rt_w1d_poly1305_blk",
            [[st, ptr], [bp, i64], [hibit, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [p, ptr, ['i64->ptr', bp]],
                    [t0, i64, [zext, i64, [load, i32, p, 0]]],
                    [t1, i64, [zext, i64, [load, i32, p, 4]]],
                    [t2, i64, [zext, i64, [load, i32, p, 8]]],
                    [t3, i64, [zext, i64, [load, i32, p, 12]]],
                    [h0, i64, ['+', [load, i64, st, 0], ['and', t0, 67108863]]],
                    [h1, i64, ['+', [load, i64, st, 8], ['and', ['or', [shr, t0, 26], [shl, t1, 6]], 67108863]]],
                    [h2, i64, ['+', [load, i64, st, 16], ['and', ['or', [shr, t1, 20], [shl, t2, 12]], 67108863]]],
                    [h3, i64, ['+', [load, i64, st, 24], ['and', ['or', [shr, t2, 14], [shl, t3, 18]], 67108863]]],
                    [h4, i64, ['+', [load, i64, st, 32], ['or', [shr, t3, 8], hibit]]],
                    [r0, i64, [load, i64, st, 40]],
                    [r1, i64, [load, i64, st, 48]],
                    [r2, i64, [load, i64, st, 56]],
                    [r3, i64, [load, i64, st, 64]],
                    [r4, i64, [load, i64, st, 72]],
                    [s1, i64, [load, i64, st, 80]],
                    [s2, i64, [load, i64, st, 88]],
                    [s3, i64, [load, i64, st, 96]],
                    [s4, i64, [load, i64, st, 104]],
                    [
                        d0,
                        i64,
                        [
                            '+',
                            ['+', ['*', h0, r0], ['*', h1, s4]],
                            ['+', ['+', ['*', h2, s3], ['*', h3, s2]], ['*', h4, s1]]
                        ]
                    ],
                    [
                        d1,
                        i64,
                        [
                            '+',
                            ['+', ['*', h0, r1], ['*', h1, r0]],
                            ['+', ['+', ['*', h2, s4], ['*', h3, s3]], ['*', h4, s2]]
                        ]
                    ],
                    [
                        d2,
                        i64,
                        [
                            '+',
                            ['+', ['*', h0, r2], ['*', h1, r1]],
                            ['+', ['+', ['*', h2, r0], ['*', h3, s4]], ['*', h4, s3]]
                        ]
                    ],
                    [
                        d3,
                        i64,
                        [
                            '+',
                            ['+', ['*', h0, r3], ['*', h1, r2]],
                            ['+', ['+', ['*', h2, r1], ['*', h3, r0]], ['*', h4, s4]]
                        ]
                    ],
                    [
                        d4,
                        i64,
                        [
                            '+',
                            ['+', ['*', h0, r4], ['*', h1, r3]],
                            ['+', ['+', ['*', h2, r2], ['*', h3, r1]], ['*', h4, r0]]
                        ]
                    ],
                    [c, i64, [shr, d0, 26]]
                ],
                ['set!', h0, ['and', d0, 67108863]],
                ['set!', d1, ['+', d1, c]],
                ['set!', c, [shr, d1, 26]],
                ['set!', h1, ['and', d1, 67108863]],
                ['set!', d2, ['+', d2, c]],
                ['set!', c, [shr, d2, 26]],
                ['set!', h2, ['and', d2, 67108863]],
                ['set!', d3, ['+', d3, c]],
                ['set!', c, [shr, d3, 26]],
                ['set!', h3, ['and', d3, 67108863]],
                ['set!', d4, ['+', d4, c]],
                ['set!', c, [shr, d4, 26]],
                ['set!', h4, ['and', d4, 67108863]],
                ['set!', h0, ['+', h0, ['*', c, 5]]],
                ['set!', c, [shr, h0, 26]],
                ['set!', h0, ['and', h0, 67108863]],
                ['set!', h1, ['+', h1, c]],
                [store, i64, st, 0, h0],
                [store, i64, st, 8, h1],
                [store, i64, st, 16, h2],
                [store, i64, st, 24, h3],
                [store, i64, st, 32, h4]
            ]
        ],
        [
            routine,
            "rt_w1d_poly1305_padded",
            [[st, ptr], [bp, i64], [blen, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[pos, i64, 0], [tmp, ptr, [alloca, 16]]],
                [
                    while,
                    ['<=', ['+', pos, 16], blen],
                    ['call-void', "rt_w1d_poly1305_blk", st, ['+', bp, pos], 16777216],
                    ['set!', pos, ['+', pos, 16]]
                ],
                [
                    'if',
                    ['<', pos, blen],
                    [
                        'let',
                        [['rem', i64, ['-', blen, pos]]],
                        [store, i64, tmp, 0, 0],
                        [store, i64, tmp, 8, 0],
                        [memcpy, tmp, ['i64->ptr', ['+', bp, pos]], 'rem'],
                        ['call-void', "rt_w1d_poly1305_blk", st, ['ptr->i64', tmp], 16777216]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_poly1305_aead",
            [[otk, ptr], [ap, i64], [alen, i64], [cp, i64], [clen, i64], [tagp, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [st, ptr, [alloca, 128]],
                    [lb, ptr, [alloca, 16]],
                    [t0, i64, ['and', [zext, i64, [load, i32, otk, 0]], 268435455]],
                    [t1, i64, ['and', [zext, i64, [load, i32, otk, 4]], 268435452]],
                    [t2, i64, ['and', [zext, i64, [load, i32, otk, 8]], 268435452]],
                    [t3, i64, ['and', [zext, i64, [load, i32, otk, 12]], 268435452]],
                    [r0, i64, ['and', t0, 67108863]],
                    [r1, i64, ['and', ['or', [shr, t0, 26], [shl, t1, 6]], 67108863]],
                    [r2, i64, ['and', ['or', [shr, t1, 20], [shl, t2, 12]], 67108863]],
                    [r3, i64, ['and', ['or', [shr, t2, 14], [shl, t3, 18]], 67108863]],
                    [r4, i64, [shr, t3, 8]]
                ],
                [store, i64, st, 0, 0],
                [store, i64, st, 8, 0],
                [store, i64, st, 16, 0],
                [store, i64, st, 24, 0],
                [store, i64, st, 32, 0],
                [store, i64, st, 40, r0],
                [store, i64, st, 48, r1],
                [store, i64, st, 56, r2],
                [store, i64, st, 64, r3],
                [store, i64, st, 72, r4],
                [store, i64, st, 80, ['*', r1, 5]],
                [store, i64, st, 88, ['*', r2, 5]],
                [store, i64, st, 96, ['*', r3, 5]],
                [store, i64, st, 104, ['*', r4, 5]],
                ['call-void', "rt_w1d_poly1305_padded", st, ap, alen],
                ['call-void', "rt_w1d_poly1305_padded", st, cp, clen],
                [store, i64, lb, 0, alen],
                [store, i64, lb, 8, clen],
                ['call-void', "rt_w1d_poly1305_blk", st, ['ptr->i64', lb], 16777216],
                [
                    'let*',
                    [
                        [h0, i64, [load, i64, st, 0]],
                        [h1, i64, [load, i64, st, 8]],
                        [h2, i64, [load, i64, st, 16]],
                        [h3, i64, [load, i64, st, 24]],
                        [h4, i64, [load, i64, st, 32]],
                        [c, i64, [shr, h1, 26]]
                    ],
                    ['set!', h1, ['and', h1, 67108863]],
                    ['set!', h2, ['+', h2, c]],
                    ['set!', c, [shr, h2, 26]],
                    ['set!', h2, ['and', h2, 67108863]],
                    ['set!', h3, ['+', h3, c]],
                    ['set!', c, [shr, h3, 26]],
                    ['set!', h3, ['and', h3, 67108863]],
                    ['set!', h4, ['+', h4, c]],
                    ['set!', c, [shr, h4, 26]],
                    ['set!', h4, ['and', h4, 67108863]],
                    ['set!', h0, ['+', h0, ['*', c, 5]]],
                    ['set!', c, [shr, h0, 26]],
                    ['set!', h0, ['and', h0, 67108863]],
                    ['set!', h1, ['+', h1, c]],
                    [
                        'let*',
                        [
                            [g0, i64, ['+', h0, 5]],
                            [gc, i64, [shr, g0, 26]],
                            [g1, i64, ['+', h1, gc]],
                            [gc1, i64, [shr, g1, 26]],
                            [g2, i64, ['+', h2, gc1]],
                            [gc2, i64, [shr, g2, 26]],
                            [g3, i64, ['+', h3, gc2]],
                            [gc3, i64, [shr, g3, 26]],
                            [g4, i64, ['-', ['+', h4, gc3], 67108864]],
                            [mask, i64, ['-', [shr, g4, 63], 1]],
                            [nmask, i64, ['xor', mask, -1]]
                        ],
                        ['set!', h0, ['or', ['and', h0, nmask], ['and', g0, ['and', mask, 67108863]]]],
                        ['set!', h1, ['or', ['and', h1, nmask], ['and', g1, ['and', mask, 67108863]]]],
                        ['set!', h2, ['or', ['and', h2, nmask], ['and', g2, ['and', mask, 67108863]]]],
                        ['set!', h3, ['or', ['and', h3, nmask], ['and', g3, ['and', mask, 67108863]]]],
                        ['set!', h4, ['or', ['and', h4, nmask], ['and', g4, mask]]],
                        [
                            'let*',
                            [
                                [f0, i64, ['+', ['and', ['or', h0, [shl, h1, 26]], 4294967295], [zext, i64, [load, i32, otk, 16]]]],
                                [
                                    f1,
                                    i64,
                                    [
                                        '+',
                                        ['+', ['and', ['or', [shr, h1, 6], [shl, h2, 20]], 4294967295], [zext, i64, [load, i32, otk, 20]]],
                                        [shr, f0, 32]
                                    ]
                                ],
                                [
                                    f2,
                                    i64,
                                    [
                                        '+',
                                        ['+', ['and', ['or', [shr, h2, 12], [shl, h3, 14]], 4294967295], [zext, i64, [load, i32, otk, 24]]],
                                        [shr, f1, 32]
                                    ]
                                ],
                                [
                                    f3,
                                    i64,
                                    [
                                        '+',
                                        ['+', ['and', ['or', [shr, h3, 18], [shl, h4, 8]], 4294967295], [zext, i64, [load, i32, otk, 28]]],
                                        [shr, f2, 32]
                                    ]
                                ],
                                [tp, ptr, ['i64->ptr', tagp]]
                            ],
                            [store, i32, tp, 0, [trunc, i32, f0]],
                            [store, i32, tp, 4, [trunc, i32, f1]],
                            [store, i32, tp, 8, [trunc, i32, f2]],
                            [store, i32, tp, 12, [trunc, i32, f3]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Lazy HW capability fetch, CT tag compare, and AES-128 ECB plus AES-128/256 GCM builtin entrypoints.
% local
xa_air_rt_w1d_aead_aes_builtins() ->
    [
        [
            routine,
            "rt_w1d_aead_hw_flags",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_aead_hw_flags"]]]], [f, i64, [load, i64, p, 0]]],
                ['if', ['!=', f, 0], [ret, f]],
                ['let', [[v, i64, [call, "rt_aead_hw_probe", 0]]], [store, i64, p, 0, v], [ret, v]]
            ]
        ],
        [
            routine,
            "rt_w1d_aead_tag_eq",
            [[a, i64], [b, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [pa, ptr, ['i64->ptr', a]],
                    [pb, ptr, ['i64->ptr', b]],
                    [
                        d,
                        i64,
                        [
                            'or',
                            ['xor', [load, i64, pa, 0], [load, i64, pb, 0]],
                            ['xor', [load, i64, pa, 8], [load, i64, pb, 8]]
                        ]
                    ]
                ],
                [ret, ['if', ['==', d, 0], 1, 0]]
            ]
        ],
        [
            routine,
            "rt_w1d_aes_gcm_dispatch",
            [[ctx, ptr], [nr, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                ['!=', ['and', [call, "rt_w1d_aead_hw_flags"], 2], 0],
                [
                    'if',
                    ['==', nr, 14],
                    [ret, [call, "rt_aead_aes256_gcm_hw", ['ptr->i64', ctx]]],
                    [ret, [call, "rt_aead_aes128_gcm_hw", ['ptr->i64', ctx]]]
                ]
            ],
            [ret, [call, "rt_w1d_aes_gcm_sw", ctx, nr]]
        ],
        [
            routine,
            "rt_b_bytes_aes128_ecb_block",
            [[key, val], [blk, val]],
            '->',
            [val],
            [
                'let',
                [[wk, i64, ['val->i64', key]], [wb, i64, ['val->i64', blk]]],
                [
                    'if',
                    ['or', ['!=', ['and', wk, 7], 2], ['!=', ['and', wb, 7], 2]],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['-', wk, 2]], 8], 16],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_key"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['-', wb, 2]], 8], 16],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_blk"]], [ret, [nil]]]
                ],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 1]],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc", 16]],
                        [kp, i64, ['+', ['-', ['val->i64', key], 2], 16]],
                        [bp, i64, ['+', ['-', ['val->i64', blk], 2], 16]],
                        [op, i64, ['+', ['-', ['val->i64', out], 2], 16]],
                        [fl, i64, [call, "rt_w1d_aead_hw_flags"]]
                    ],
                    [
                        'if',
                        ['!=', ['and', fl, 2], 0],
                        [
                            'let',
                            [[ctx, ptr, [alloca, 24]]],
                            [store, i64, ctx, 0, kp],
                            [store, i64, ctx, 8, bp],
                            [store, i64, ctx, 16, op],
                            ['let', [[rc, i64, [call, "rt_aead_aes128_ecb_hw", ['ptr->i64', ctx]]]], ['set!', rc, rc]]
                        ],
                        [
                            'let',
                            [[rk, ptr, [alloca, 176]]],
                            ['call-void', "rt_w1d_aes128_expand_sw", kp, rk],
                            ['call-void', "rt_w1d_aes_enc_sw", rk, 10, bp, op]
                        ]
                    ],
                    [ret, out]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_aes_gcm_seal_k",
            [[key, val], [nonce, val], [aad, val], [pt, val], [klen, i64]],
            '->',
            [val],
            [
                'let',
                [
                    [wk, i64, ['val->i64', key]],
                    [wn, i64, ['val->i64', nonce]],
                    [wa, i64, ['val->i64', aad]],
                    [wp, i64, ['val->i64', pt]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wk, 7], 2],
                        ['or', ['!=', ['and', wn, 7], 2], ['or', ['!=', ['and', wa, 7], 2], ['!=', ['and', wp, 7], 2]]]
                    ],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['-', wk, 2]], 8], klen],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_key"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['-', wn, 2]], 8], 12],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_nonce"]], [ret, [nil]]]
                ],
                [
                    'let',
                    [
                        [alen, i64, [load, i64, ['i64->ptr', ['-', wa, 2]], 8]],
                        [plen, i64, [load, i64, ['i64->ptr', ['-', wp, 2]], 8]]
                    ],
                    [
                        'if',
                        ['>', plen, 68719476704],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_too_long"]], [ret, [nil]]]
                    ],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['+', alen, plen], 4]]]
                    ],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc", ['+', plen, 16]]],
                            [op, i64, ['+', ['-', ['val->i64', out], 2], 16]],
                            [ctx, ptr, [alloca, 72]]
                        ],
                        [store, i64, ctx, 0, ['+', ['-', ['val->i64', key], 2], 16]],
                        [store, i64, ctx, 8, ['+', ['-', ['val->i64', nonce], 2], 16]],
                        [store, i64, ctx, 16, ['+', ['-', ['val->i64', aad], 2], 16]],
                        [store, i64, ctx, 24, alen],
                        [store, i64, ctx, 32, ['+', ['-', ['val->i64', pt], 2], 16]],
                        [store, i64, ctx, 40, plen],
                        [store, i64, ctx, 48, op],
                        [store, i64, ctx, 56, ['+', op, plen]],
                        [store, i64, ctx, 64, 0],
                        [
                            'if',
                            ['==', [call, "rt_w1d_aes_gcm_dispatch", ctx, ['if', ['==', klen, 32], 14, 10]], 1],
                            [ret, out],
                            [ret, [nil]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_aes_gcm_open_k",
            [[key, val], [nonce, val], [aad, val], [ct, val], [klen, i64]],
            '->',
            [val],
            [
                'let',
                [
                    [wk, i64, ['val->i64', key]],
                    [wn, i64, ['val->i64', nonce]],
                    [wa, i64, ['val->i64', aad]],
                    [wc, i64, ['val->i64', ct]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wk, 7], 2],
                        ['or', ['!=', ['and', wn, 7], 2], ['or', ['!=', ['and', wa, 7], 2], ['!=', ['and', wc, 7], 2]]]
                    ],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['-', wk, 2]], 8], klen],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_key"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['-', wn, 2]], 8], 12],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_nonce"]], [ret, [nil]]]
                ],
                [
                    'let',
                    [
                        [alen, i64, [load, i64, ['i64->ptr', ['-', wa, 2]], 8]],
                        [clen0, i64, [load, i64, ['i64->ptr', ['-', wc, 2]], 8]]
                    ],
                    ['if', ['<', clen0, 16], [ret, [nil]]],
                    ['if', ['>', clen0, 68719476720], [ret, [nil]]],
                    [
                        'let',
                        [[clen, i64, ['-', clen0, 16]]],
                        [
                            'if',
                            ['==', ['tc-load', sandbox], 2],
                            ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['+', alen, clen], 4]]]
                        ],
                        [
                            'let*',
                            [
                                [out, val, [call, "rt_str_alloc", clen]],
                                [cp, i64, ['+', ['-', ['val->i64', ct], 2], 16]],
                                [ctx, ptr, [alloca, 72]]
                            ],
                            [store, i64, ctx, 0, ['+', ['-', ['val->i64', key], 2], 16]],
                            [store, i64, ctx, 8, ['+', ['-', ['val->i64', nonce], 2], 16]],
                            [store, i64, ctx, 16, ['+', ['-', ['val->i64', aad], 2], 16]],
                            [store, i64, ctx, 24, alen],
                            [store, i64, ctx, 32, cp],
                            [store, i64, ctx, 40, clen],
                            [store, i64, ctx, 48, ['+', ['-', ['val->i64', out], 2], 16]],
                            [store, i64, ctx, 56, ['+', cp, clen]],
                            [store, i64, ctx, 64, 1],
                            [
                                'if',
                                ['==', [call, "rt_w1d_aes_gcm_dispatch", ctx, ['if', ['==', klen, 32], 14, 10]], 1],
                                [ret, out],
                                [ret, [nil]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_aes128_gcm_seal",
            [[key, val], [nonce, val], [aad, val], [pt, val]],
            '->',
            [val],
            [tailcall, "rt_w1d_aes_gcm_seal_k", key, nonce, aad, pt, 16]
        ],
        [
            routine,
            "rt_b_bytes_aes128_gcm_open",
            [[key, val], [nonce, val], [aad, val], [ct, val]],
            '->',
            [val],
            [tailcall, "rt_w1d_aes_gcm_open_k", key, nonce, aad, ct, 16]
        ],
        [
            routine,
            "rt_b_bytes_aes256_gcm_seal",
            [[key, val], [nonce, val], [aad, val], [pt, val]],
            '->',
            [val],
            [tailcall, "rt_w1d_aes_gcm_seal_k", key, nonce, aad, pt, 32]
        ],
        [
            routine,
            "rt_b_bytes_aes256_gcm_open",
            [[key, val], [nonce, val], [aad, val], [ct, val]],
            '->',
            [val],
            [tailcall, "rt_w1d_aes_gcm_open_k", key, nonce, aad, ct, 32]
        ]
    ].

%% ChaCha20-Poly1305 XOR dispatcher and seal/open builtin entrypoints.
% local
xa_air_rt_w1d_aead_cc_builtins() ->
    [
        [
            routine,
            "rt_w1d_chacha20_xor_dispatch",
            [[kp, i64], [np, i64], [inp, i64], [ilen, i64], [outp, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[done, i64, 0], [ctr, i64, 1]],
                [
                    'if',
                    ['and', ['>=', ilen, 256], ['!=', ['and', [call, "rt_w1d_aead_hw_flags"], 4], 0]],
                    [
                        'let',
                        [[ctx, ptr, [alloca, 48]]],
                        [store, i64, ctx, 0, kp],
                        [store, i64, ctx, 8, np],
                        [store, i64, ctx, 16, 1],
                        [store, i64, ctx, 24, inp],
                        [store, i64, ctx, 32, ilen],
                        [store, i64, ctx, 40, outp],
                        ['set!', done, [call, "rt_aead_chacha20_avx2", ['ptr->i64', ctx]]],
                        ['set!', ctr, ['+', 1, [shr, done, 6]]]
                    ]
                ],
                [
                    'if',
                    ['<', done, ilen],
                    [
                        'call-void',
                        "rt_w1d_chacha20_xor_sw",
                        kp,
                        np,
                        ctr,
                        ['+', inp, done],
                        ['-', ilen, done],
                        ['+', outp, done]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_chacha20_poly1305_seal",
            [[key, val], [nonce, val], [aad, val], [pt, val]],
            '->',
            [val],
            [
                'let',
                [
                    [wk, i64, ['val->i64', key]],
                    [wn, i64, ['val->i64', nonce]],
                    [wa, i64, ['val->i64', aad]],
                    [wp, i64, ['val->i64', pt]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wk, 7], 2],
                        ['or', ['!=', ['and', wn, 7], 2], ['or', ['!=', ['and', wa, 7], 2], ['!=', ['and', wp, 7], 2]]]
                    ],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['-', wk, 2]], 8], 32],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_key"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['-', wn, 2]], 8], 12],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_nonce"]], [ret, [nil]]]
                ],
                [
                    'let',
                    [
                        [alen, i64, [load, i64, ['i64->ptr', ['-', wa, 2]], 8]],
                        [plen, i64, [load, i64, ['i64->ptr', ['-', wp, 2]], 8]]
                    ],
                    [
                        'if',
                        ['>', plen, 274877906880],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_too_long"]], [ret, [nil]]]
                    ],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['+', alen, plen], 5]]]
                    ],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc", ['+', plen, 16]]],
                            [kp, i64, ['+', ['-', ['val->i64', key], 2], 16]],
                            [np, i64, ['+', ['-', ['val->i64', nonce], 2], 16]],
                            [ap, i64, ['+', ['-', ['val->i64', aad], 2], 16]],
                            [pp, i64, ['+', ['-', ['val->i64', pt], 2], 16]],
                            [op, i64, ['+', ['-', ['val->i64', out], 2], 16]],
                            [otk, ptr, [alloca, 64]]
                        ],
                        ['call-void', "rt_w1d_chacha20_block_sw", kp, np, 0, otk],
                        ['if', ['>', plen, 0], ['call-void', "rt_w1d_chacha20_xor_dispatch", kp, np, pp, plen, op]],
                        ['call-void', "rt_w1d_poly1305_aead", otk, ap, alen, op, plen, ['+', op, plen]],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_chacha20_poly1305_open",
            [[key, val], [nonce, val], [aad, val], [ct, val]],
            '->',
            [val],
            [
                'let',
                [
                    [wk, i64, ['val->i64', key]],
                    [wn, i64, ['val->i64', nonce]],
                    [wa, i64, ['val->i64', aad]],
                    [wc, i64, ['val->i64', ct]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wk, 7], 2],
                        ['or', ['!=', ['and', wn, 7], 2], ['or', ['!=', ['and', wa, 7], 2], ['!=', ['and', wc, 7], 2]]]
                    ],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['-', wk, 2]], 8], 32],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_key"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['-', wn, 2]], 8], 12],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_nonce"]], [ret, [nil]]]
                ],
                [
                    'let',
                    [
                        [alen, i64, [load, i64, ['i64->ptr', ['-', wa, 2]], 8]],
                        [clen0, i64, [load, i64, ['i64->ptr', ['-', wc, 2]], 8]]
                    ],
                    ['if', ['<', clen0, 16], [ret, [nil]]],
                    ['if', ['>', clen0, 274877906896], [ret, [nil]]],
                    [
                        'let',
                        [[clen, i64, ['-', clen0, 16]]],
                        [
                            'if',
                            ['==', ['tc-load', sandbox], 2],
                            ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['+', alen, clen], 5]]]
                        ],
                        [
                            'let*',
                            [
                                [out, val, [call, "rt_str_alloc", clen]],
                                [kp, i64, ['+', ['-', ['val->i64', key], 2], 16]],
                                [np, i64, ['+', ['-', ['val->i64', nonce], 2], 16]],
                                [ap, i64, ['+', ['-', ['val->i64', aad], 2], 16]],
                                [cp, i64, ['+', ['-', ['val->i64', ct], 2], 16]],
                                [op, i64, ['+', ['-', ['val->i64', out], 2], 16]],
                                [otk, ptr, [alloca, 64]],
                                [tag, ptr, [alloca, 16]]
                            ],
                            ['call-void', "rt_w1d_chacha20_block_sw", kp, np, 0, otk],
                            ['call-void', "rt_w1d_poly1305_aead", otk, ap, alen, cp, clen, ['ptr->i64', tag]],
                            ['if', ['!=', [call, "rt_w1d_aead_tag_eq", ['ptr->i64', tag], ['+', cp, clen]], 1], [ret, [nil]]],
                            ['if', ['>', clen, 0], ['call-void', "rt_w1d_chacha20_xor_dispatch", kp, np, cp, clen, op]],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Portable stubs for the 5 x86-64 HW leaf labels on targets without hand-written leaves (Apple, WASM, Windows).
xa_air_rt_w1d_aead_nonx64_stubs() ->
    [
        [routine, "rt_aead_hw_probe", [[dummy, i64]], '->', [i64], [attrs, noguard], [ret, 1]],
        [routine, "rt_aead_aes128_ecb_hw", [[ctx, i64]], '->', [i64], [attrs, noguard], [ret, 0]],
        [routine, "rt_aead_aes128_gcm_hw", [[ctx, i64]], '->', [i64], [attrs, noguard], [ret, 0]],
        [routine, "rt_aead_aes256_gcm_hw", [[ctx, i64]], '->', [i64], [attrs, noguard], [ret, 0]],
        [routine, "rt_aead_chacha20_avx2", [[ctx, i64]], '->', [i64], [attrs, noguard], [ret, 0]]
    ].

%% Linux AArch64 HW leaf stubs: the `a64-aead-hw` attribute makes the AArch64 backend replace each body with the
%% hand-written AESE/AESMC + PMULL/PMULL2 leaf from `xa_comp_aead_a64.aln` (tree-shaken with the AEAD builtins).
xa_air_rt_w1d_aead_a64_stubs() ->
    [
        [
            routine,
            "rt_aead_hw_probe",
            [[dummy, i64]],
            '->',
            [i64],
            [attrs, noguard, noinline, 'a64-aead-hw'],
            [ret, 1]
        ],
        [
            routine,
            "rt_aead_aes128_ecb_hw",
            [[ctx, i64]],
            '->',
            [i64],
            [attrs, noguard, noinline, 'a64-aead-hw'],
            [ret, 0]
        ],
        [
            routine,
            "rt_aead_aes128_gcm_hw",
            [[ctx, i64]],
            '->',
            [i64],
            [attrs, noguard, noinline, 'a64-aead-hw'],
            [ret, 0]
        ],
        [
            routine,
            "rt_aead_aes256_gcm_hw",
            [[ctx, i64]],
            '->',
            [i64],
            [attrs, noguard, noinline, 'a64-aead-hw'],
            [ret, 0]
        ],
        [routine, "rt_aead_chacha20_avx2", [[ctx, i64]], '->', [i64], [attrs, noguard], [ret, 0]]
    ].

%% Complete AEAD routine list merged into `xa-air-rt-w1d-routines`.
xa_air_rt_w1d_aead_routines() ->
    xa_append_fast(
        xa_air_rt_w1d_aead_aes_sw(),
        xa_append_fast(
            xa_air_rt_w1d_aead_gcm_sw(),
            xa_append_fast(
                xa_air_rt_w1d_aead_chacha_sw(),
                xa_append_fast(
                    xa_air_rt_w1d_aead_poly1305(),
                    xa_append_fast(xa_air_rt_w1d_aead_aes_builtins(), xa_air_rt_w1d_aead_cc_builtins())
                )
            )
        )
    ).


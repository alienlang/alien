% [Alien pure view (erlang) | 12 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1d_siv_data/0, xa_air_rt_w1d_simd_x64_stubs/0, xa_air_rt_w1d_siv_routines/0]).

%% Static data for AES-256-GCM-SIV and the lazily mapped non-moving SecretSlot table.
xa_air_rt_w1d_siv_data() ->
    [
        [
            data,
            "rt_d_sslot_hdr",
            "raw",
            [
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0
            ]
        ],
        [
            data,
            "rt_d_sslot_bad",
            "string",
            "secret-slot: invalid handle, length, algorithm, or table full\n"
        ]
    ].

% local
xa_air_rt_w1d_siv_core() ->
    [
        [
            routine,
            "rt_w1d_siv_rev16",
            [[src, i64], [dst, ptr]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[sp, ptr, ['i64->ptr', src]], [i, i64, 0]],
                [while, ['<', i, 16], [store, i8, dst, i, [load, i8, sp, ['-', 15, i]]], ['set!', i, ['+', i, 1]]]
            ]
        ],
        [
            routine,
            "rt_w1d_siv_mulx_ghash",
            [[h, ptr]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[lsb, i64, ['and', [zext, i64, [load, i8, h, 15]], 1]], [mask, i64, ['-', 0, lsb]], [i, i64, 15]],
                [
                    while,
                    ['>', i, 0],
                    [
                        'let',
                        [[cur, i64, [zext, i64, [load, i8, h, i]]], [prev, i64, [zext, i64, [load, i8, h, ['-', i, 1]]]]],
                        [store, i8, h, i, [trunc, i8, ['or', [shr, cur, 1], [shl, ['and', prev, 1], 7]]]]
                    ],
                    ['set!', i, ['-', i, 1]]
                ],
                [
                    'let',
                    [[b0, i64, [shr, [zext, i64, [load, i8, h, 0]], 1]]],
                    [store, i8, h, 0, [trunc, i8, ['xor', b0, ['and', 225, mask]]]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_siv_pv_buf",
            [[acc, ptr], [h, ptr], [p, i64], [n, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[blk, ptr, [alloca, 16]], [rev, ptr, [alloca, 16]], [off, i64, 0]],
                [
                    while,
                    ['<=', ['+', off, 16], n],
                    ['call-void', "rt_w1d_siv_rev16", ['+', p, off], rev],
                    [store, i64, acc, 0, ['xor', [load, i64, acc, 0], [bswap64, [load, i64, rev, 0]]]],
                    [store, i64, acc, 8, ['xor', [load, i64, acc, 8], [bswap64, [load, i64, rev, 8]]]],
                    ['call-void', "rt_w1d_ghash_mul_sw", acc, h],
                    ['set!', off, ['+', off, 16]]
                ],
                [
                    'if',
                    ['<', off, n],
                    [
                        'let',
                        [['rem', i64, ['-', n, off]]],
                        [store, i64, blk, 0, 0],
                        [store, i64, blk, 8, 0],
                        [memcpy, blk, ['i64->ptr', ['+', p, off]], 'rem'],
                        ['call-void', "rt_w1d_siv_rev16", ['ptr->i64', blk], rev],
                        [store, i64, acc, 0, ['xor', [load, i64, acc, 0], [bswap64, [load, i64, rev, 0]]]],
                        [store, i64, acc, 8, ['xor', [load, i64, acc, 8], [bswap64, [load, i64, rev, 8]]]],
                        ['call-void', "rt_w1d_ghash_mul_sw", acc, h]
                    ]
                ],
                ['call-void', "rt_w1d_aead_zero_buf", blk, 16],
                ['call-void', "rt_w1d_aead_zero_buf", rev, 16]
            ]
        ],
        [
            routine,
            "rt_w1d_siv_ctr_sw",
            [[rk, ptr], [ctr, ptr], [ip, i64], [ilen, i64], [op, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[ks, ptr, [alloca, 16]], [off, i64, 0]],
                [
                    while,
                    ['<', off, ilen],
                    ['call-void', "rt_w1d_aes_enc_sw", rk, 14, ['ptr->i64', ctr], ['ptr->i64', ks]],
                    [
                        'let',
                        [[c32, i64, ['+', [zext, i64, [load, i32, ctr, 0]], 1]]],
                        [store, i32, ctr, 0, [trunc, i32, c32]]
                    ],
                    [
                        'let',
                        [['rem', i64, ['-', ilen, off]], [k, i64, 0]],
                        ['if', ['>', 'rem', 16], ['set!', 'rem', 16]],
                        [
                            while,
                            ['<', k, 'rem'],
                            [
                                'let',
                                [
                                    [
                                        b,
                                        i64,
                                        [
                                            'xor',
                                            [zext, i64, [load, i8, ['i64->ptr', ['+', ip, ['+', off, k]]], 0]],
                                            [zext, i64, [load, i8, ks, k]]
                                        ]
                                    ]
                                ],
                                [store, i8, ['i64->ptr', ['+', op, ['+', off, k]]], 0, [trunc, i8, b]]
                            ],
                            ['set!', k, ['+', k, 1]]
                        ]
                    ],
                    ['set!', off, ['+', off, 16]]
                ],
                ['call-void', "rt_w1d_aead_zero_buf", ks, 16]
            ]
        ],
        [
            routine,
            "rt_w1d_siv_tag_sw",
            [[h, ptr], [rk, ptr], [np, i64], [ap, i64], [alen, i64], [pp, i64], [plen, i64], [out_tag, ptr]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [acc, ptr, [alloca, 16]],
                    [accb, ptr, [alloca, 16]],
                    [lblk, ptr, [alloca, 16]],
                    [s, ptr, [alloca, 16]]
                ],
                [store, i64, acc, 0, 0],
                [store, i64, acc, 8, 0],
                ['call-void', "rt_w1d_siv_pv_buf", acc, h, ap, alen],
                ['call-void', "rt_w1d_siv_pv_buf", acc, h, pp, plen],
                [store, i64, lblk, 0, [shl, alen, 3]],
                [store, i64, lblk, 8, [shl, plen, 3]],
                ['call-void', "rt_w1d_siv_pv_buf", acc, h, ['ptr->i64', lblk], 16],
                [store, i64, accb, 0, [bswap64, [load, i64, acc, 0]]],
                [store, i64, accb, 8, [bswap64, [load, i64, acc, 8]]],
                ['call-void', "rt_w1d_siv_rev16", ['ptr->i64', accb], s],
                [store, i64, s, 0, ['xor', [load, i64, s, 0], [load, i64, ['i64->ptr', np], 0]]],
                [
                    store,
                    i32,
                    s,
                    8,
                    [trunc, i32, ['xor', [zext, i64, [load, i32, s, 8]], [zext, i64, [load, i32, ['i64->ptr', np], 8]]]]
                ],
                [store, i8, s, 15, [trunc, i8, ['and', [zext, i64, [load, i8, s, 15]], 127]]],
                ['call-void', "rt_w1d_aes_enc_sw", rk, 14, ['ptr->i64', s], ['ptr->i64', out_tag]],
                ['call-void', "rt_w1d_aead_zero_buf", acc, 16],
                ['call-void', "rt_w1d_aead_zero_buf", accb, 16],
                ['call-void', "rt_w1d_aead_zero_buf", lblk, 16],
                ['call-void', "rt_w1d_aead_zero_buf", s, 16]
            ]
        ]
    ].

% local
xa_air_rt_w1d_siv_drivers() ->
    [
        [
            routine,
            "rt_w1d_aes256_gcm_siv_sw",
            [[ctx, ptr]],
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
                    [ip, i64, [load, i64, ctx, 32]],
                    [ilen, i64, [load, i64, ctx, 40]],
                    [op, i64, [load, i64, ctx, 48]],
                    [tagp, i64, [load, i64, ctx, 56]],
                    [isdec, i64, [load, i64, ctx, 64]],
                    [rk, ptr, [alloca, 240]],
                    [blk, ptr, [alloca, 16]],
                    [tmp, ptr, [alloca, 16]],
                    [akey, ptr, [alloca, 16]],
                    [ekey, ptr, [alloca, 32]],
                    [h, ptr, [alloca, 16]],
                    [ctr, ptr, [alloca, 16]],
                    [etag, ptr, [alloca, 16]],
                    [bi, i64, 0],
                    [ok, i64, 1]
                ],
                ['call-void', "rt_w1d_aes256_expand_sw", kp, rk],
                [memcpy, ['ptr+', blk, 4], ['i64->ptr', np], 12],
                [
                    while,
                    ['<', bi, 6],
                    [store, i32, blk, 0, [trunc, i32, bi]],
                    ['call-void', "rt_w1d_aes_enc_sw", rk, 14, ['ptr->i64', blk], ['ptr->i64', tmp]],
                    [
                        'if',
                        ['<', bi, 2],
                        [store, i64, akey, [shl, bi, 3], [load, i64, tmp, 0]],
                        [store, i64, ekey, [shl, ['-', bi, 2], 3], [load, i64, tmp, 0]]
                    ],
                    ['set!', bi, ['+', bi, 1]]
                ],
                ['call-void', "rt_w1d_aes256_expand_sw", ['ptr->i64', ekey], rk],
                ['call-void', "rt_w1d_siv_rev16", ['ptr->i64', akey], h],
                ['call-void', "rt_w1d_siv_mulx_ghash", h],
                [store, i64, h, 0, [bswap64, [load, i64, h, 0]]],
                [store, i64, h, 8, [bswap64, [load, i64, h, 8]]],
                [
                    'if',
                    ['==', isdec, 0],
                    [
                        progn,
                        ['call-void', "rt_w1d_siv_tag_sw", h, rk, np, ap, alen, ip, ilen, etag],
                        [memcpy, ['i64->ptr', tagp], etag, 16],
                        [memcpy, ctr, etag, 16],
                        [store, i8, ctr, 15, [trunc, i8, ['or', [zext, i64, [load, i8, ctr, 15]], 128]]],
                        ['call-void', "rt_w1d_siv_ctr_sw", rk, ctr, ip, ilen, op]
                    ],
                    [
                        progn,
                        [memcpy, ctr, ['i64->ptr', tagp], 16],
                        [store, i8, ctr, 15, [trunc, i8, ['or', [zext, i64, [load, i8, ctr, 15]], 128]]],
                        ['call-void', "rt_w1d_siv_ctr_sw", rk, ctr, ip, ilen, op],
                        ['call-void', "rt_w1d_siv_tag_sw", h, rk, np, ap, alen, op, ilen, etag],
                        [
                            'if',
                            ['!=', [call, "rt_w1d_aead_tag_eq", ['ptr->i64', etag], tagp], 1],
                            [progn, ['if', ['>', ilen, 0], [memset, ['i64->ptr', op], [trunc, i8, 0], ilen]], ['set!', ok, 0]]
                        ]
                    ]
                ],
                ['call-void', "rt_w1d_aead_zero_buf", rk, 240],
                ['call-void', "rt_w1d_aead_zero_buf", blk, 16],
                ['call-void', "rt_w1d_aead_zero_buf", tmp, 16],
                ['call-void', "rt_w1d_aead_zero_buf", akey, 16],
                ['call-void', "rt_w1d_aead_zero_buf", ekey, 32],
                ['call-void', "rt_w1d_aead_zero_buf", h, 16],
                ['call-void', "rt_w1d_aead_zero_buf", ctr, 16],
                ['call-void', "rt_w1d_aead_zero_buf", etag, 16],
                [ret, ok]
            ]
        ],
        [
            routine,
            "rt_w1d_aes256_gcm_siv_run",
            [
                [kp, i64],
                [np, i64],
                [ap, i64],
                [alen, i64],
                [ip, i64],
                [ilen, i64],
                [op, i64],
                [tagp, i64],
                [isdec, i64]
            ],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[flags, i64, [call, "rt_w1d_aead_hw_flags"]], [ctx, ptr, [alloca, 80]]],
                [store, i64, ctx, 0, kp],
                [store, i64, ctx, 8, np],
                [store, i64, ctx, 16, ap],
                [store, i64, ctx, 24, alen],
                [store, i64, ctx, 32, ip],
                [store, i64, ctx, 40, ilen],
                [store, i64, ctx, 48, op],
                [store, i64, ctx, 56, tagp],
                [store, i64, ctx, 64, isdec],
                [store, i64, ctx, 72, flags],
                [
                    'if',
                    ['!=', ['and', flags, 2], 0],
                    [
                        'let',
                        [[r, i64, [call, "rt_aead_aes256_gcm_siv_hw", ['ptr->i64', ctx]]]],
                        ['if', ['>=', r, 0], [ret, r]]
                    ]
                ],
                [ret, [call, "rt_w1d_aes256_gcm_siv_sw", ctx]]
            ]
        ],
        [
            routine,
            "rt_b_bytes_aes256_gcm_siv_seal",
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
                        ['or', ['>', plen, 68719476736], ['>', alen, 68719476736]],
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
                            [op, i64, ['+', ['-', ['val->i64', out], 2], 16]]
                        ],
                        [
                            call,
                            "rt_w1d_aes256_gcm_siv_run",
                            ['+', ['-', ['val->i64', key], 2], 16],
                            ['+', ['-', ['val->i64', nonce], 2], 16],
                            ['+', ['-', ['val->i64', aad], 2], 16],
                            alen,
                            ['+', ['-', ['val->i64', pt], 2], 16],
                            plen,
                            op,
                            ['+', op, plen],
                            0
                        ],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_aes256_gcm_siv_open",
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
                    [
                        'let',
                        [[clen, i64, ['-', clen0, 16]]],
                        ['if', ['or', ['>', clen, 68719476736], ['>', alen, 68719476736]], [ret, [nil]]],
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
                                [op, i64, ['+', ['-', ['val->i64', out], 2], 16]],
                                [
                                    ok,
                                    i64,
                                    [
                                        call,
                                        "rt_w1d_aes256_gcm_siv_run",
                                        ['+', ['-', ['val->i64', key], 2], 16],
                                        ['+', ['-', ['val->i64', nonce], 2], 16],
                                        ['+', ['-', ['val->i64', aad], 2], 16],
                                        alen,
                                        cp,
                                        clen,
                                        op,
                                        ['+', cp, clen],
                                        1
                                    ]
                                ]
                            ],
                            ['if', ['==', ok, 1], [ret, out], [ret, [nil]]]
                        ]
                    ]
                ]
            ]
        ]
    ].

% local
xa_air_rt_w1d_sslot_core() ->
    [
        [
            routine,
            "rt_w1d_sslot_hdr",
            nil,
            '->',
            [i64],
            [attrs, noguard, noinline],
            [ret, ['val->i64', [data, "rt_d_sslot_hdr"]]]
        ],
        [
            routine,
            "rt_w1d_sslot_lock",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [wasm32, [ret]],
                [
                    portable,
                    [
                        'let',
                        [[lp, ptr, ['i64->ptr', [call, "rt_w1d_sslot_hdr"]]]],
                        [
                            while,
                            ['==', 1, 1],
                            ['let-mv', [[old, i64], [ok, b1]], [cas, i64, lp, 0, 0, 1], ['if', ok, [break]]],
                            ['spin-hint']
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_sslot_unlock",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [wasm32, [ret]],
                [portable, ['store-rel', i64, ['i64->ptr', [call, "rt_w1d_sslot_hdr"]], 0, 0]]
            ]
        ],
        [
            routine,
            "rt_w1d_sslot_table",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[hdr, ptr, ['i64->ptr', [call, "rt_w1d_sslot_hdr"]]], [tbl, i64, [load, i64, hdr, 8]]],
                ['if', ['!=', tbl, 0], [ret, tbl]],
                [
                    'let',
                    [[m, i64, [call, "rt_pal_mmap_anon", 524288]]],
                    ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0]],
                    [call, "rt_pal_madvise", m, 524288, 16],
                    [call, "rt_pal_madvise", m, 524288, 18],
                    [store, i64, hdr, 8, m],
                    [store, i64, hdr, 16, 1],
                    [store, i64, hdr, 24, 0],
                    [ret, m]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_sslot_alloc_copy",
            [[src, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['call-void', "rt_w1d_sslot_lock"],
            [
                'let*',
                [
                    [hdr, ptr, ['i64->ptr', [call, "rt_w1d_sslot_hdr"]]],
                    [tbl, i64, [call, "rt_w1d_sslot_table"]],
                    [cur, i64, [load, i64, hdr, 24]],
                    [k, i64, 0],
                    [h, i64, 0]
                ],
                [
                    'if',
                    ['!=', tbl, 0],
                    [
                        while,
                        ['<', k, 4096],
                        [
                            'let*',
                            [[idx, i64, ['and', ['+', cur, k], 4095]], [sp, ptr, ['i64->ptr', ['+', tbl, [shl, idx, 7]]]]],
                            [
                                'if',
                                ['==', [load, i64, sp, 0], 0],
                                [
                                    'let',
                                    [[g, i64, [load, i64, hdr, 16]]],
                                    [store, i64, hdr, 16, ['+', g, 1]],
                                    [store, i64, hdr, 24, ['and', ['+', idx, 1], 4095]],
                                    [store, i64, sp, 0, g],
                                    [store, i64, sp, 8, n],
                                    [memcpy, ['ptr+', sp, 16], ['i64->ptr', src], n],
                                    ['set!', h, ['or', [shl, g, 12], idx]],
                                    ['set!', k, 4096]
                                ],
                                ['set!', k, ['+', k, 1]]
                            ]
                        ]
                    ]
                ],
                ['call-void', "rt_w1d_sslot_unlock"],
                [ret, h]
            ]
        ],
        [
            routine,
            "rt_w1d_sslot_read",
            [[h, i64], [dst, ptr]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<=', h, 0], [ret, -1]],
            [
                'let',
                [[idx, i64, ['and', h, 4095]], [gen, i64, [shr, h, 12]], [n, i64, -1]],
                ['if', ['or', ['>=', idx, 4096], ['<=', gen, 0]], [ret, -1]],
                ['call-void', "rt_w1d_sslot_lock"],
                [
                    'let',
                    [[tbl, i64, [load, i64, ['i64->ptr', [call, "rt_w1d_sslot_hdr"]], 8]]],
                    [
                        'if',
                        ['!=', tbl, 0],
                        [
                            'let',
                            [[sp, ptr, ['i64->ptr', ['+', tbl, [shl, idx, 7]]]]],
                            [
                                'if',
                                ['==', [load, i64, sp, 0], gen],
                                [
                                    progn,
                                    ['set!', n, [load, i64, sp, 8]],
                                    ['if', ['and', ['>=', n, 1], ['<=', n, 96]], [memcpy, dst, ['ptr+', sp, 16], n], ['set!', n, -1]]
                                ]
                            ]
                        ]
                    ]
                ],
                ['call-void', "rt_w1d_sslot_unlock"],
                [ret, n]
            ]
        ],
        [
            routine,
            "rt_w1d_sslot_hmac_raw",
            [[alg, i64], [kp, i64], [klen, i64], [mp, i64], [mlen, i64], [op, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                ['==', alg, 1],
                [progn, ['call-void', "rt_hmac_sha256_raw", kp, klen, mp, mlen, op], [ret, 32]]
            ],
            [
                'let',
                [
                    [olen, i64, ['if', ['==', alg, 2], 48, 64]],
                    [kblk, ptr, [alloca, 128]],
                    [ipad, ptr, [alloca, 128]],
                    [opad, ptr, [alloca, 128]],
                    [inner, ptr, [alloca, 64]],
                    [obuf, ptr, [alloca, 192]],
                    [i, i64, 0]
                ],
                [memset, kblk, [trunc, i8, 0], 128],
                [
                    'if',
                    ['>', klen, 128],
                    ['call-void', "rt_w1d_sha512_raw", kp, klen, ['ptr->i64', kblk], olen],
                    [memcpy, kblk, ['i64->ptr', kp], klen]
                ],
                [
                    while,
                    ['<', i, 128],
                    [
                        'let',
                        [[b, i64, [zext, i64, [load, i8, kblk, i]]]],
                        [store, i8, ipad, i, [trunc, i8, ['xor', b, 54]]],
                        [store, i8, opad, i, [trunc, i8, ['xor', b, 92]]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [
                    'let*',
                    [
                        [ilen, i64, ['+', 128, mlen]],
                        [
                            ibuf,
                            i64,
                            [
                                'if',
                                ['<=', ilen, 512],
                                ['ptr->i64', [alloca, 512]],
                                [call, "rt_pal_mmap_anon", ['and', ['+', ilen, 4095], -4096]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['or', ['<=', ibuf, 0], ['u>', ibuf, -4096]],
                        [
                            progn,
                            ['call-void', "rt_w1d_aead_zero_buf", kblk, 128],
                            ['call-void', "rt_w1d_aead_zero_buf", ipad, 128],
                            ['call-void', "rt_w1d_aead_zero_buf", opad, 128],
                            [ret, 0]
                        ]
                    ],
                    [memcpy, ['i64->ptr', ibuf], ipad, 128],
                    ['if', ['>', mlen, 0], [memcpy, ['i64->ptr', ['+', ibuf, 128]], ['i64->ptr', mp], mlen]],
                    ['call-void', "rt_w1d_sha512_raw", ibuf, ilen, ['ptr->i64', inner], olen],
                    ['call-void', "rt_w1d_aead_zero_buf", ['i64->ptr', ibuf], ['and', ['+', ilen, 7], -8]],
                    ['if', ['>', ilen, 512], [call, "rt_pal_munmap", ibuf, ['and', ['+', ilen, 4095], -4096]]]
                ],
                [memcpy, obuf, opad, 128],
                [memcpy, ['ptr+', obuf, 128], inner, olen],
                ['call-void', "rt_w1d_sha512_raw", ['ptr->i64', obuf], ['+', 128, olen], op, olen],
                ['call-void', "rt_w1d_aead_zero_buf", kblk, 128],
                ['call-void', "rt_w1d_aead_zero_buf", ipad, 128],
                ['call-void', "rt_w1d_aead_zero_buf", opad, 128],
                ['call-void', "rt_w1d_aead_zero_buf", inner, 64],
                ['call-void', "rt_w1d_aead_zero_buf", obuf, 192],
                [ret, olen]
            ]
        ]
    ].

% local
xa_air_rt_w1d_sslot_builtins() ->
    [
        [
            routine,
            "rt_b_secret_slot_from_bytes",
            [[s, val]],
            '->',
            [val],
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let',
                    [[n, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                    [
                        'if',
                        ['or', ['<', n, 1], ['>', n, 96]],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [[h, i64, [call, "rt_w1d_sslot_alloc_copy", ['+', ['-', ws, 2], 16], n]]],
                        ['if', ['==', h, 0], [progn, ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]], [ret, [nil]]]],
                        [ret, ['fix-word', [shl, h, 3]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_secret_slot_random",
            [[nv, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 2],
            [
                'let',
                [[wn, i64, ['val->i64', nv]]],
                ['if', ['!=', ['and', wn, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let',
                    [[n, i64, [sar, wn, 3]]],
                    [
                        'if',
                        ['or', ['<', n, 1], ['>', n, 96]],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [[buf, ptr, [alloca, 96]], [off, i64, 0]],
                        [
                            while,
                            ['<', off, n],
                            [
                                'let',
                                [[got, i64, [sys, getrandom, ['+', ['ptr->i64', buf], off], ['-', n, off], 0]]],
                                ['if', ['==', got, -4], [continue]],
                                [
                                    'if',
                                    ['<=', got, 0],
                                    [
                                        progn,
                                        ['call-void', "rt_w1d_aead_zero_buf", buf, 96],
                                        ['call-void', "rt_w1s_io_err"],
                                        [ret, [nil]]
                                    ]
                                ],
                                ['set!', off, ['+', off, got]]
                            ]
                        ],
                        [
                            'let',
                            [[h, i64, [call, "rt_w1d_sslot_alloc_copy", ['ptr->i64', buf], n]]],
                            ['call-void', "rt_w1d_aead_zero_buf", buf, 96],
                            ['if', ['==', h, 0], [progn, ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]], [ret, [nil]]]],
                            [ret, ['fix-word', [shl, h, 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_secret_slot_len",
            [[hv, val]],
            '->',
            [val],
            [
                'let',
                [[wh, i64, ['val->i64', hv]]],
                ['if', ['!=', ['and', wh, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let*',
                    [[tmp, ptr, [alloca, 96]], [n, i64, [call, "rt_w1d_sslot_read", [sar, wh, 3], tmp]]],
                    ['call-void', "rt_w1d_aead_zero_buf", tmp, 96],
                    ['if', ['<', n, 0], [progn, ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]], [ret, [nil]]]],
                    [ret, ['fix-word', [shl, n, 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_secret_slot_wipe",
            [[hv, val]],
            '->',
            [val],
            [
                'let',
                [[wh, i64, ['val->i64', hv]]],
                ['if', ['!=', ['and', wh, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let*',
                    [[h, i64, [sar, wh, 3]], [idx, i64, ['and', h, 4095]], [gen, i64, [shr, h, 12]], [wiped, i64, 0]],
                    [
                        'if',
                        ['and', ['>', h, 0], ['<', idx, 4096], ['>', gen, 0]],
                        [
                            progn,
                            ['call-void', "rt_w1d_sslot_lock"],
                            [
                                'let*',
                                [[hdr, ptr, ['i64->ptr', [call, "rt_w1d_sslot_hdr"]]], [tbl, i64, [load, i64, hdr, 8]]],
                                [
                                    'if',
                                    ['!=', tbl, 0],
                                    [
                                        'let',
                                        [[sp, ptr, ['i64->ptr', ['+', tbl, [shl, idx, 7]]]]],
                                        [
                                            'if',
                                            ['==', [load, i64, sp, 0], gen],
                                            [
                                                progn,
                                                ['call-void', "rt_w1d_aead_zero_buf", ['ptr+', sp, 16], 96],
                                                ['store-rel', i64, sp, 8, 0],
                                                ['store-rel', i64, sp, 0, 0],
                                                [fence],
                                                ['set!', wiped, 1]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'let',
                                    [[ctbl, i64, [load, i64, hdr, 32]]],
                                    [
                                        'if',
                                        ['!=', ctbl, 0],
                                        [
                                            'let',
                                            [[k, i64, 0]],
                                            [
                                                while,
                                                ['<', k, 4],
                                                [
                                                    'let',
                                                    [[ep, ptr, ['i64->ptr', ['+', ctbl, [shl, ['and', ['+', h, k], 31], 11]]]]],
                                                    [
                                                        'if',
                                                        ['==', [load, i64, ep, 0], h],
                                                        [
                                                            progn,
                                                            ['store-rel', i64, ep, 0, 0],
                                                            ['store-rel', i64, ep, 16, 0],
                                                            [
                                                                'if',
                                                                ['==', [load, i64, ep, 32], 0],
                                                                [progn, ['call-void', "rt_w1d_aead_zero_buf", ep, 2048], [fence]]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                ['set!', k, ['+', k, 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['call-void', "rt_w1d_sslot_unlock"]
                        ]
                    ],
                    ['if', ['==', wiped, 1], [ret, ['$alien:sym:true']], [ret, [nil]]]
                ]
            ]
        ]
    ].

%% Pre-expanded MADV_DONTDUMP | MADV_WIPEONFORK AES-GCM cache (32 x 2048 B = 64 KiB) + exact byte-length DSE-immune wipe.
% local
xa_air_rt_w1d_sslot_gcm_cache() ->
    [
        [
            routine,
            "rt_w1d_sslot_gcm_has_cache",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [impl, ['x86-64-linux', [ret, 1]], [portable, [ret, 0]]]
        ],
        [
            routine,
            "rt_w1d_sslot_zero_bytes",
            [[p, ptr], [n, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[n8, i64, ['and', n, -8]], [base, i64, ['ptr->i64', p]]],
                ['if', ['>', n8, 0], ['call-void', "rt_w1d_aead_zero_buf", p, n8]],
                [
                    'let',
                    [[i, i64, n8]],
                    [
                        while,
                        ['<', i, n],
                        ['store-rel', i8, ['i64->ptr', ['+', base, i]], 0, [trunc, i8, 0]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [fence]
            ]
        ],
        [
            routine,
            "rt_w1d_sslot_gcm_table",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[hdr, ptr, ['i64->ptr', [call, "rt_w1d_sslot_hdr"]]], [ctbl, i64, [load, i64, hdr, 32]]],
                ['if', ['!=', ctbl, 0], [ret, ctbl]],
                [
                    'let',
                    [[m, i64, [call, "rt_pal_mmap_anon", 65536]]],
                    ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0]],
                    [call, "rt_pal_madvise", m, 65536, 16],
                    [call, "rt_pal_madvise", m, 65536, 18],
                    [store, i64, hdr, 32, m],
                    [ret, m]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_sslot_gcm_acquire",
            [[h, i64], [alg, i64], [fl, i64], [kbuf, ptr], [info, ptr]],
            '->',
            [i64],
            [attrs, noguard],
            [store, i64, info, 0, 0],
            [store, i64, info, 8, 0],
            ['if', ['<=', h, 0], [ret, -1]],
            [
                'let',
                [
                    [idx, i64, ['and', h, 4095]],
                    [gen, i64, [shr, h, 12]],
                    [wantk, i64, ['if', ['==', alg, 1], 16, 32]],
                    [ok, i64, -1]
                ],
                ['if', ['or', ['>=', idx, 4096], ['<=', gen, 0]], [ret, -1]],
                ['call-void', "rt_w1d_sslot_lock"],
                [
                    'let*',
                    [[hdr, ptr, ['i64->ptr', [call, "rt_w1d_sslot_hdr"]]], [tbl, i64, [load, i64, hdr, 8]]],
                    [
                        'if',
                        ['!=', tbl, 0],
                        [
                            'let',
                            [[sp, ptr, ['i64->ptr', ['+', tbl, [shl, idx, 7]]]]],
                            [
                                'if',
                                ['and', ['==', [load, i64, sp, 0], gen], ['==', [load, i64, sp, 8], wantk]],
                                [
                                    progn,
                                    ['set!', ok, wantk],
                                    [
                                        'let',
                                        [[handled, i64, 0]],
                                        [
                                            'if',
                                            ['and', ['!=', [call, "rt_w1d_sslot_gcm_has_cache"], 0], ['!=', ['and', fl, 2], 0]],
                                            [
                                                'let',
                                                [[ctbl, i64, [call, "rt_w1d_sslot_gcm_table"]]],
                                                [
                                                    'if',
                                                    ['!=', ctbl, 0],
                                                    [
                                                        'let',
                                                        [[k, i64, 0], [free_ep, i64, 0], [evict_ep, i64, 0]],
                                                        [
                                                            while,
                                                            ['<', k, 4],
                                                            [
                                                                'let*',
                                                                [
                                                                    [ep, i64, ['+', ctbl, [shl, ['and', ['+', h, k], 31], 11]]],
                                                                    [e, ptr, ['i64->ptr', ep]],
                                                                    [eh, i64, [load, i64, e, 0]]
                                                                ],
                                                                [
                                                                    'if',
                                                                    ['and', ['==', eh, h], ['==', [load, i64, e, 8], alg], ['==', [load, i64, e, 24], fl]],
                                                                    [
                                                                        'let',
                                                                        [[st, i64, [load, i64, e, 16]]],
                                                                        [
                                                                            'if',
                                                                            ['==', st, 2],
                                                                            [
                                                                                progn,
                                                                                [store, i64, e, 32, ['+', [load, i64, e, 32], 1]],
                                                                                [store, i64, info, 0, ep],
                                                                                [store, i64, info, 8, 2],
                                                                                ['set!', handled, 1],
                                                                                ['set!', k, 4]
                                                                            ],
                                                                            ['if', ['==', st, 1], [progn, ['set!', handled, 2], ['set!', k, 4]]]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        'if',
                                                                        ['==', [load, i64, e, 32], 0],
                                                                        [
                                                                            'if',
                                                                            ['and', ['==', eh, 0], ['==', free_ep, 0]],
                                                                            ['set!', free_ep, ep],
                                                                            ['if', ['==', evict_ep, 0], ['set!', evict_ep, ep]]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            ['set!', k, ['+', k, 1]]
                                                        ],
                                                        [
                                                            'if',
                                                            ['==', handled, 0],
                                                            [
                                                                'let',
                                                                [[tgt, i64, ['if', ['!=', free_ep, 0], free_ep, evict_ep]]],
                                                                [
                                                                    'if',
                                                                    ['!=', tgt, 0],
                                                                    [
                                                                        'let',
                                                                        [[te, ptr, ['i64->ptr', tgt]]],
                                                                        [
                                                                            'if',
                                                                            ['!=', [load, i64, te, 16], 0],
                                                                            ['call-void', "rt_w1d_aead_zero_buf", ['ptr+', te, 64], 1984]
                                                                        ],
                                                                        [store, i64, te, 0, h],
                                                                        [store, i64, te, 8, alg],
                                                                        [store, i64, te, 16, 1],
                                                                        [store, i64, te, 24, fl],
                                                                        [store, i64, te, 32, 1],
                                                                        [memcpy, kbuf, ['ptr+', sp, 16], wantk],
                                                                        [store, i64, info, 0, tgt],
                                                                        [store, i64, info, 8, 1],
                                                                        ['set!', handled, 1]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        ['if', ['!=', handled, 1], [memcpy, kbuf, ['ptr+', sp, 16], wantk]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                ['call-void', "rt_w1d_sslot_unlock"],
                [ret, ok]
            ]
        ],
        [
            routine,
            "rt_w1d_sslot_gcm_release",
            [[ep, i64], [mode, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', ep, 0], [ret]],
            ['call-void', "rt_w1d_sslot_lock"],
            [
                'let*',
                [[e, ptr, ['i64->ptr', ep]], [u, i64, ['-', [load, i64, e, 32], 1]]],
                [store, i64, e, 32, u],
                [
                    'if',
                    ['==', [load, i64, e, 0], 0],
                    ['if', ['==', u, 0], [progn, ['call-void', "rt_w1d_aead_zero_buf", e, 2048], [fence]]],
                    ['if', ['==', mode, 1], ['store-rel', i64, e, 16, 2]]
                ]
            ],
            ['call-void', "rt_w1d_sslot_unlock"]
        ]
    ].

%% Shared zero-GC AEAD executor for SecretSlot (algs 1..4) and both str-returning and FBIP u8-vec-into entrypoints.
% local
xa_air_rt_w1d_sslot_aead() ->
    [
        [
            routine,
            "rt_w1d_sslot_aead_exec",
            [
                [alg, i64],
                [h, i64],
                [np, i64],
                [ap, i64],
                [alen, i64],
                [ip, i64],
                [plen, i64],
                [op, i64],
                [tagp, i64],
                [isdec, i64]
            ],
            '->',
            [i64],
            [attrs, noguard, noinline],
            [
                'let',
                [[kbuf, ptr, [alloca, 96]]],
                [
                    'if',
                    ['or', ['==', alg, 1], ['==', alg, 2]],
                    [
                        'let*',
                        [
                            [fl, i64, [call, "rt_w1d_aead_hw_flags"]],
                            [info, ptr, [alloca, 16]],
                            [klen, i64, [call, "rt_w1d_sslot_gcm_acquire", h, alg, fl, kbuf, info]]
                        ],
                        ['if', ['<', klen, 0], [ret, -1]],
                        [
                            'let*',
                            [[cep, i64, [load, i64, info, 0]], [cmode, i64, [load, i64, info, 8]], [ctx, ptr, [alloca, 104]]],
                            [store, i64, ctx, 0, ['ptr->i64', kbuf]],
                            [store, i64, ctx, 8, np],
                            [store, i64, ctx, 16, ap],
                            [store, i64, ctx, 24, alen],
                            [store, i64, ctx, 32, ip],
                            [store, i64, ctx, 40, plen],
                            [store, i64, ctx, 48, op],
                            [store, i64, ctx, 56, tagp],
                            [store, i64, ctx, 64, isdec],
                            [store, i64, ctx, 72, fl],
                            [store, i64, ctx, 80, 12],
                            [store, i64, ctx, 88, cep],
                            [store, i64, ctx, 96, cmode],
                            [
                                'let',
                                [[ok, i64, [call, "rt_w1d_aes_gcm_dispatch", ctx, ['if', ['==', alg, 1], 10, 14]]]],
                                ['if', ['!=', cep, 0], ['call-void', "rt_w1d_sslot_gcm_release", cep, cmode]],
                                ['if', ['!=', cmode, 2], ['call-void', "rt_w1d_aead_zero_buf", kbuf, 32]],
                                [ret, ok]
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [[klen, i64, [call, "rt_w1d_sslot_read", h, kbuf]], [kp, i64, ['ptr->i64', kbuf]], [ok, i64, 0]],
                    ['if', ['!=', klen, 32], [progn, ['call-void', "rt_w1d_aead_zero_buf", kbuf, 96], [ret, -1]]],
                    [
                        'if',
                        ['==', alg, 3],
                        [
                            'let',
                            [[otk, ptr, [alloca, 64]], [tried, i64, 0]],
                            ['call-void', "rt_w1d_chacha20_block_sw", kp, np, 0, otk],
                            [
                                'if',
                                ['!=', ['and', [call, "rt_w1d_aead_hw_flags"], 68], 0],
                                [
                                    'let',
                                    [[ctx, ptr, [alloca, 88]]],
                                    ['call-void', "rt_w1d_cc_ctx_init", ctx, kp, np, ap, alen],
                                    ['set!', ok, [call, "rt_w1d_cc_aead_hw", ctx, ip, plen, op, isdec, otk]],
                                    ['set!', tried, 1]
                                ]
                            ],
                            [
                                'if',
                                ['==', tried, 0],
                                [
                                    'if',
                                    ['==', isdec, 0],
                                    [
                                        progn,
                                        ['if', ['>', plen, 0], ['call-void', "rt_w1d_chacha20_xor_sw", kp, np, 1, ip, plen, op]],
                                        ['call-void', "rt_w1d_poly1305_aead", otk, ap, alen, op, plen, tagp],
                                        ['call-void', "rt_w1d_aead_zero_buf", otk, 64],
                                        ['set!', ok, 1]
                                    ],
                                    [
                                        'let',
                                        [[tag, ptr, [alloca, 16]]],
                                        ['call-void', "rt_w1d_poly1305_aead", otk, ap, alen, ip, plen, ['ptr->i64', tag]],
                                        ['call-void', "rt_w1d_aead_zero_buf", otk, 64],
                                        [
                                            'if',
                                            ['==', [call, "rt_w1d_aead_tag_eq", ['ptr->i64', tag], tagp], 1],
                                            [
                                                progn,
                                                ['if', ['>', plen, 0], ['call-void', "rt_w1d_chacha20_xor_sw", kp, np, 1, ip, plen, op]],
                                                ['set!', ok, 1]
                                            ]
                                        ],
                                        ['call-void', "rt_w1d_aead_zero_buf", tag, 16]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', ok, [call, "rt_w1d_aes256_gcm_siv_run", kp, np, ap, alen, ip, plen, op, tagp, isdec]]
                    ],
                    ['call-void', "rt_w1d_aead_zero_buf", kbuf, 32],
                    [ret, ok]
                ]
            ]
        ],
        [
            routine,
            "rt_b_secret_slot_aead_seal",
            [[algv, val], [hv, val], [nonce, val], [aad, val], [pt, val]],
            '->',
            [val],
            [
                'let',
                [
                    [wa0, i64, ['val->i64', algv]],
                    [wh, i64, ['val->i64', hv]],
                    [wn, i64, ['val->i64', nonce]],
                    [wa, i64, ['val->i64', aad]],
                    [wp, i64, ['val->i64', pt]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wa0, 7], 0], ['!=', ['and', wh, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wn, 7], 2], ['or', ['!=', ['and', wa, 7], 2], ['!=', ['and', wp, 7], 2]]],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    'let',
                    [[alg, i64, [sar, wa0, 3]], [h, i64, [sar, wh, 3]]],
                    [
                        'if',
                        ['or', ['<', alg, 1], ['>', alg, 4]],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]], [ret, [nil]]]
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
                            ['or', ['>', plen, 68719476704], ['>', alen, 68719476736]],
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
                                [
                                    rc,
                                    i64,
                                    [
                                        call,
                                        "rt_w1d_sslot_aead_exec",
                                        alg,
                                        h,
                                        ['+', ['-', ['val->i64', nonce], 2], 16],
                                        ['+', ['-', ['val->i64', aad], 2], 16],
                                        alen,
                                        ['+', ['-', ['val->i64', pt], 2], 16],
                                        plen,
                                        op,
                                        ['+', op, plen],
                                        0
                                    ]
                                ]
                            ],
                            ['if', ['<', rc, 0], [progn, ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]], [ret, [nil]]]],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_secret_slot_aead_open",
            [[algv, val], [hv, val], [nonce, val], [aad, val], [ct, val]],
            '->',
            [val],
            [
                'let',
                [
                    [wa0, i64, ['val->i64', algv]],
                    [wh, i64, ['val->i64', hv]],
                    [wn, i64, ['val->i64', nonce]],
                    [wa, i64, ['val->i64', aad]],
                    [wc, i64, ['val->i64', ct]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wa0, 7], 0], ['!=', ['and', wh, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wn, 7], 2], ['or', ['!=', ['and', wa, 7], 2], ['!=', ['and', wc, 7], 2]]],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    'let',
                    [[alg, i64, [sar, wa0, 3]], [h, i64, [sar, wh, 3]]],
                    [
                        'if',
                        ['or', ['<', alg, 1], ['>', alg, 4]],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]], [ret, [nil]]]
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
                        [
                            'if',
                            ['or', ['<', clen0, 16], ['>', alen, 68719476736], ['>', ['-', clen0, 16], 68719476704]],
                            [ret, [nil]]
                        ],
                        [
                            'if',
                            ['==', ['tc-load', sandbox], 2],
                            ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['+', alen, ['-', clen0, 16]], 4]]]
                        ],
                        [
                            'let*',
                            [
                                [clen, i64, ['-', clen0, 16]],
                                [out, val, [call, "rt_str_alloc", clen]],
                                [cp, i64, ['+', ['-', ['val->i64', ct], 2], 16]],
                                [op, i64, ['+', ['-', ['val->i64', out], 2], 16]],
                                [
                                    rc,
                                    i64,
                                    [
                                        call,
                                        "rt_w1d_sslot_aead_exec",
                                        alg,
                                        h,
                                        ['+', ['-', ['val->i64', nonce], 2], 16],
                                        ['+', ['-', ['val->i64', aad], 2], 16],
                                        alen,
                                        cp,
                                        clen,
                                        op,
                                        ['+', cp, clen],
                                        1
                                    ]
                                ]
                            ],
                            ['if', ['<', rc, 0], [progn, ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]], [ret, [nil]]]],
                            ['if', ['==', rc, 1], [ret, out], [ret, [nil]]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Pure FBIP `!u8-vec` in-place AEAD builtins (`secret-slot-aead-seal-into` and `secret-slot-aead-open-into`).
% local
xa_air_rt_w1d_sslot_aead_into() ->
    [
        [
            routine,
            "rt_w1d_sslot_aead_into",
            [
                [affine, i64],
                [isdec, i64],
                [dst, val],
                [algv, val],
                [hv, val],
                [nonce, val],
                [aad, val],
                [src, val],
                [slenv, val]
            ],
            '->',
            [val],
            [
                'let',
                [
                    [dw, i64, ['val->i64', dst]],
                    [sw, i64, ['val->i64', src]],
                    [wa0, i64, ['val->i64', algv]],
                    [wh, i64, ['val->i64', hv]],
                    [wsl, i64, ['val->i64', slenv]],
                    [wn, i64, ['val->i64', nonce]],
                    [wa, i64, ['val->i64', aad]]
                ],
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
                    ['!=', ['and', ['or', ['or', wa0, wh], wsl], 7], 0],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wn, 7], 2], ['!=', ['and', wa, 7], 2]],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    'let',
                    [
                        [alg, i64, [sar, wa0, 3]],
                        [h, i64, [sar, wh, 3]],
                        [slen, i64, [sar, wsl, 3]],
                        [dlen, i64, [load, i64, ['i64->ptr', dw], 3]],
                        [srclen, i64, [load, i64, ['i64->ptr', sw], 3]],
                        [alen, i64, [load, i64, ['i64->ptr', ['-', wa, 2]], 8]]
                    ],
                    [
                        'if',
                        ['or', ['<', alg, 1], ['>', alg, 4]],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]], [ret, [nil]]]
                    ],
                    [
                        'if',
                        ['!=', [load, i64, ['i64->ptr', ['-', wn, 2]], 8], 12],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_nonce"]], [ret, [nil]]]
                    ],
                    ['if', ['or', ['<', slen, 0], ['>', slen, srclen]], [tailcall, "rt_prim_oob_val"]],
                    ['if', ['and', ['==', isdec, 1], ['<', slen, 16]], [ret, [nil]]],
                    [
                        'let',
                        [[plen, i64, ['if', ['==', isdec, 0], slen, ['-', slen, 16]]]],
                        [
                            'if',
                            ['or', ['>', plen, 68719476704], ['>', alen, 68719476736]],
                            [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_too_long"]], [ret, [nil]]]
                        ],
                        [
                            'if',
                            ['==', isdec, 0],
                            ['if', ['>', ['+', plen, 16], dlen], [tailcall, "rt_prim_oob_val"]],
                            ['if', ['>', plen, dlen], [tailcall, "rt_prim_oob_val"]]
                        ],
                        [
                            'let',
                            [[sb, i64, ['tc-load', sandbox]], [reuse, i64, 0], [obj, i64, 0]],
                            [
                                'if',
                                [
                                    'and',
                                    ['!=', affine, 0],
                                    ['!=', sb, 2],
                                    ['==', [call, "rt_w1d_vec_writable", ['-', ['val->i64', dst], 5]], 1]
                                ],
                                [
                                    'if',
                                    ['not', ['and', ['==', alg, 3], ['==', isdec, 1], ['==', ['val->i64', src], ['val->i64', dst]]]],
                                    ['set!', reuse, 1]
                                ]
                            ],
                            [
                                'if',
                                ['==', sb, 2],
                                [
                                    'call-void',
                                    "rt_w1d_sb_charge",
                                    [
                                        '+',
                                        ['+', 1, [shr, ['+', alen, plen], 4]],
                                        ['if', ['==', reuse, 0], [shr, ['and', ['+', dlen, 23], -8], 6], 0]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['==', reuse, 1],
                                ['set!', obj, ['-', ['val->i64', dst], 5]],
                                [
                                    'let',
                                    [[total, i64, ['and', ['+', dlen, 23], -8]]],
                                    ['set!', obj, [call, "rt_alloc", total]],
                                    [
                                        'let',
                                        [[dsrc, i64, ['-', ['val->i64', dst], 5]]],
                                        [memcpy, ['i64->ptr', ['+', obj, 8]], ['i64->ptr', ['+', dsrc, 8]], ['-', total, 8]],
                                        [store, i64, ['i64->ptr', obj], 0, ['and', [load, i64, ['i64->ptr', dsrc], 0], -5]]
                                    ]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [res, val, ['i64->val', ['or', obj, 5]]],
                                    [ip, i64, ['+', ['val->i64', src], 11]],
                                    [op, i64, ['+', ['val->i64', res], 11]],
                                    [tagp, i64, ['if', ['==', isdec, 0], ['+', op, plen], ['+', ip, plen]]],
                                    [
                                        rc,
                                        i64,
                                        [
                                            call,
                                            "rt_w1d_sslot_aead_exec",
                                            alg,
                                            h,
                                            ['+', ['-', ['val->i64', nonce], 2], 16],
                                            ['+', ['-', ['val->i64', aad], 2], 16],
                                            alen,
                                            ip,
                                            plen,
                                            op,
                                            tagp,
                                            isdec
                                        ]
                                    ]
                                ],
                                ['if', ['<', rc, 0], [progn, ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]], [ret, [nil]]]],
                                ['if', ['==', isdec, 0], [ret, res]],
                                ['if', ['==', rc, 1], [ret, res]],
                                ['if', ['>', plen, 0], ['call-void', "rt_w1d_sslot_zero_bytes", ['i64->ptr', op], plen]],
                                [ret, [nil]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_secret_slot_aead_seal_into",
            [[dst, val], [alg, val], [h, val], [nonce, val], [aad, val], [src, val], [slen, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_w1d_sslot_aead_into", 0, 0, dst, alg, h, nonce, aad, src, slen]
        ],
        [
            routine,
            "rt_fbip_secret_slot_aead_seal_into",
            [[dst, val], [alg, val], [h, val], [nonce, val], [aad, val], [src, val], [slen, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_w1d_sslot_aead_into", 1, 0, dst, alg, h, nonce, aad, src, slen]
        ],
        [
            routine,
            "rt_b_secret_slot_aead_open_into",
            [[dst, val], [alg, val], [h, val], [nonce, val], [aad, val], [src, val], [slen, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_w1d_sslot_aead_into", 0, 1, dst, alg, h, nonce, aad, src, slen]
        ],
        [
            routine,
            "rt_fbip_secret_slot_aead_open_into",
            [[dst, val], [alg, val], [h, val], [nonce, val], [aad, val], [src, val], [slen, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_w1d_sslot_aead_into", 1, 1, dst, alg, h, nonce, aad, src, slen]
        ]
    ].

% local
xa_air_rt_w1d_sslot_kdf() ->
    [
        [
            routine,
            "rt_b_secret_slot_hmac_into",
            [[algv, val], [hv, val], [msg, val]],
            '->',
            [val],
            [
                'let',
                [[wa0, i64, ['val->i64', algv]], [wh, i64, ['val->i64', hv]], [wm, i64, ['val->i64', msg]]],
                [
                    'if',
                    ['or', ['!=', ['and', wa0, 7], 0], ['!=', ['and', wh, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                ['if', ['!=', ['and', wm, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let',
                    [[alg, i64, [sar, wa0, 3]], [mlen, i64, [load, i64, ['i64->ptr', ['-', wm, 2]], 8]]],
                    [
                        'if',
                        ['or', ['<', alg, 1], ['>', alg, 3]],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]], [ret, [nil]]]
                    ],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, mlen, 6]]]],
                    [
                        'let*',
                        [
                            [kbuf, ptr, [alloca, 96]],
                            [obuf, ptr, [alloca, 64]],
                            [klen, i64, [call, "rt_w1d_sslot_read", [sar, wh, 3], kbuf]]
                        ],
                        [
                            'if',
                            ['<', klen, 1],
                            [
                                progn,
                                ['call-void', "rt_w1d_aead_zero_buf", kbuf, 96],
                                ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]],
                                [ret, [nil]]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [
                                    olen,
                                    i64,
                                    [
                                        call,
                                        "rt_w1d_sslot_hmac_raw",
                                        alg,
                                        ['ptr->i64', kbuf],
                                        klen,
                                        ['+', ['-', ['val->i64', msg], 2], 16],
                                        mlen,
                                        ['ptr->i64', obuf]
                                    ]
                                ],
                                [nh, i64, ['if', ['>', olen, 0], [call, "rt_w1d_sslot_alloc_copy", ['ptr->i64', obuf], olen], 0]]
                            ],
                            ['call-void', "rt_w1d_aead_zero_buf", kbuf, 96],
                            ['call-void', "rt_w1d_aead_zero_buf", obuf, 64],
                            [
                                'if',
                                ['==', nh, 0],
                                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]], [ret, [nil]]]
                            ],
                            [ret, ['fix-word', [shl, nh, 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_secret_slot_hkdf_expand",
            [[algv, val], [hv, val], [info, val], [olenv, val]],
            '->',
            [val],
            [
                'let',
                [
                    [wa0, i64, ['val->i64', algv]],
                    [wh, i64, ['val->i64', hv]],
                    [wi, i64, ['val->i64', info]],
                    [wo, i64, ['val->i64', olenv]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wa0, 7], 0], ['or', ['!=', ['and', wh, 7], 0], ['!=', ['and', wo, 7], 0]]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                ['if', ['!=', ['and', wi, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let',
                    [
                        [alg, i64, [sar, wa0, 3]],
                        [olen, i64, [sar, wo, 3]],
                        [ilen, i64, [load, i64, ['i64->ptr', ['-', wi, 2]], 8]]
                    ],
                    [
                        'if',
                        ['or', ['<', alg, 1], ['>', alg, 3], ['<', olen, 1], ['>', olen, 96], ['>', ilen, 400]],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]], [ret, [nil]]]
                    ],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 16]],
                    [
                        'let*',
                        [[kbuf, ptr, [alloca, 96]], [klen, i64, [call, "rt_w1d_sslot_read", [sar, wh, 3], kbuf]]],
                        [
                            'if',
                            ['<', klen, 1],
                            [
                                progn,
                                ['call-void', "rt_w1d_aead_zero_buf", kbuf, 96],
                                ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]],
                                [ret, [nil]]
                            ]
                        ],
                        [
                            'let',
                            [
                                [hlen, i64, ['if', ['==', alg, 1], 32, ['if', ['==', alg, 2], 48, 64]]],
                                [tprev, ptr, [alloca, 64]],
                                [mbuf, ptr, [alloca, 512]],
                                [okm, ptr, [alloca, 128]],
                                [pos, i64, 0],
                                [ctr, i64, 1]
                            ],
                            [
                                while,
                                ['<', pos, olen],
                                [
                                    'let',
                                    [[ml, i64, 0]],
                                    ['if', ['>', ctr, 1], [progn, [memcpy, mbuf, tprev, hlen], ['set!', ml, hlen]]],
                                    [
                                        'if',
                                        ['>', ilen, 0],
                                        [
                                            progn,
                                            [memcpy, ['ptr+', mbuf, ml], ['i64->ptr', ['+', ['-', ['val->i64', info], 2], 16]], ilen],
                                            ['set!', ml, ['+', ml, ilen]]
                                        ]
                                    ],
                                    [store, i8, mbuf, ml, [trunc, i8, ctr]],
                                    ['set!', ml, ['+', ml, 1]],
                                    [
                                        call,
                                        "rt_w1d_sslot_hmac_raw",
                                        alg,
                                        ['ptr->i64', kbuf],
                                        klen,
                                        ['ptr->i64', mbuf],
                                        ml,
                                        ['ptr->i64', tprev]
                                    ],
                                    [
                                        'let',
                                        [[take, i64, ['-', olen, pos]]],
                                        ['if', ['>', take, hlen], ['set!', take, hlen]],
                                        [memcpy, ['ptr+', okm, pos], tprev, take],
                                        ['set!', pos, ['+', pos, take]]
                                    ],
                                    ['set!', ctr, ['+', ctr, 1]]
                                ]
                            ],
                            [
                                'let',
                                [[nh, i64, [call, "rt_w1d_sslot_alloc_copy", ['ptr->i64', okm], olen]]],
                                ['call-void', "rt_w1d_aead_zero_buf", kbuf, 96],
                                ['call-void', "rt_w1d_aead_zero_buf", tprev, 64],
                                ['call-void', "rt_w1d_aead_zero_buf", mbuf, 512],
                                ['call-void', "rt_w1d_aead_zero_buf", okm, 128],
                                [
                                    'if',
                                    ['==', nh, 0],
                                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]], [ret, [nil]]]
                                ],
                                [ret, ['fix-word', [shl, nh, 3]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_secret_slot_hkdf_iv12",
            [[algv, val], [hv, val], [info, val]],
            '->',
            [val],
            [
                'let',
                [[wa0, i64, ['val->i64', algv]], [wh, i64, ['val->i64', hv]], [wi, i64, ['val->i64', info]]],
                [
                    'if',
                    ['or', ['!=', ['and', wa0, 7], 0], ['!=', ['and', wh, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                ['if', ['!=', ['and', wi, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let',
                    [
                        [alg, i64, [sar, wa0, 3]],
                        [h, i64, [sar, wh, 3]],
                        [ilen, i64, [load, i64, ['i64->ptr', ['-', wi, 2]], 8]]
                    ],
                    [
                        'if',
                        ['or', ['<', alg, 1], ['>', alg, 3], ['>', ilen, 400]],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]], [ret, [nil]]]
                    ],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 8]],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc", 12]],
                            [kbuf, ptr, [alloca, 96]],
                            [mbuf, ptr, [alloca, 448]],
                            [obuf, ptr, [alloca, 64]],
                            [klen, i64, [call, "rt_w1d_sslot_read", h, kbuf]]
                        ],
                        [
                            'if',
                            ['<', klen, 1],
                            [
                                progn,
                                ['call-void', "rt_w1d_aead_zero_buf", kbuf, 96],
                                ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]],
                                [ret, [nil]]
                            ]
                        ],
                        ['if', ['>', ilen, 0], [memcpy, mbuf, ['i64->ptr', ['+', ['-', ['val->i64', info], 2], 16]], ilen]],
                        [store, i8, mbuf, ilen, [trunc, i8, 1]],
                        [
                            call,
                            "rt_w1d_sslot_hmac_raw",
                            alg,
                            ['ptr->i64', kbuf],
                            klen,
                            ['ptr->i64', mbuf],
                            ['+', ilen, 1],
                            ['ptr->i64', obuf]
                        ],
                        [memcpy, ['i64->ptr', ['+', ['-', ['val->i64', out], 2], 16]], obuf, 12],
                        ['call-void', "rt_w1d_aead_zero_buf", kbuf, 96],
                        ['call-void', "rt_w1d_aead_zero_buf", mbuf, 448],
                        ['call-void', "rt_w1d_aead_zero_buf", obuf, 64],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_secret_slot_aes128_ecb",
            [[hv, val], [blk, val]],
            '->',
            [val],
            [
                'let',
                [[wh, i64, ['val->i64', hv]], [wb, i64, ['val->i64', blk]]],
                ['if', ['!=', ['and', wh, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                ['if', ['!=', ['and', wb, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['-', wb, 2]], 8], 16],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]], [ret, [nil]]]
                ],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 4]],
                [
                    'let*',
                    [
                        [h, i64, [sar, wh, 3]],
                        [out, val, [call, "rt_str_alloc", 16]],
                        [kbuf, ptr, [alloca, 96]],
                        [klen, i64, [call, "rt_w1d_sslot_read", h, kbuf]],
                        [op, i64, ['+', ['-', ['val->i64', out], 2], 16]],
                        [bp, i64, ['+', ['-', ['val->i64', blk], 2], 16]],
                        [done, i64, 0]
                    ],
                    [
                        'if',
                        ['!=', klen, 16],
                        [
                            progn,
                            ['call-void', "rt_w1d_aead_zero_buf", kbuf, 96],
                            ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]],
                            [ret, [nil]]
                        ]
                    ],
                    [
                        'if',
                        ['!=', ['and', [call, "rt_w1d_aead_hw_flags"], 2], 0],
                        [
                            'let',
                            [[ctx, ptr, [alloca, 24]]],
                            [store, i64, ctx, 0, ['ptr->i64', kbuf]],
                            [store, i64, ctx, 8, bp],
                            [store, i64, ctx, 16, op],
                            ['if', ['==', [call, "rt_aead_aes128_ecb_hw", ['ptr->i64', ctx]], 1], ['set!', done, 1]]
                        ]
                    ],
                    [
                        'if',
                        ['==', done, 0],
                        [
                            'let',
                            [[rk, ptr, [alloca, 176]]],
                            ['call-void', "rt_w1d_aes128_expand_sw", ['ptr->i64', kbuf], rk],
                            ['call-void', "rt_w1d_aes_enc_sw", rk, 10, bp, op],
                            ['call-void', "rt_w1d_aead_zero_buf", rk, 176]
                        ]
                    ],
                    ['call-void', "rt_w1d_aead_zero_buf", kbuf, 96],
                    [ret, out]
                ]
            ]
        ],
        [
            routine,
            "rt_b_secret_slot_ct_eq",
            [[h1v, val], [h2v, val]],
            '->',
            [val],
            [
                'let',
                [[w1, i64, ['val->i64', h1v]], [w2, i64, ['val->i64', h2v]]],
                [
                    'if',
                    ['or', ['!=', ['and', w1, 7], 0], ['!=', ['and', w2, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [b1, ptr, [alloca, 96]],
                        [b2, ptr, [alloca, 96]],
                        [n1, i64, [call, "rt_w1d_sslot_read", [sar, w1, 3], b1]],
                        [n2, i64, [call, "rt_w1d_sslot_read", [sar, w2, 3], b2]]
                    ],
                    [
                        'if',
                        ['or', ['<', n1, 0], ['<', n2, 0]],
                        [
                            progn,
                            ['call-void', "rt_w1d_aead_zero_buf", b1, 96],
                            ['call-void', "rt_w1d_aead_zero_buf", b2, 96],
                            ['call-void', "rt_fatal_str", [data, "rt_d_sslot_bad"]],
                            [ret, [nil]]
                        ]
                    ],
                    [
                        'let',
                        [[diff, i64, ['xor', n1, n2]], [i, i64, 0]],
                        [
                            'if',
                            ['==', n1, n2],
                            [
                                while,
                                ['<', i, n1],
                                [
                                    'set!',
                                    diff,
                                    ['or', diff, ['xor', [zext, i64, [load, i8, b1, i]], [zext, i64, [load, i8, b2, i]]]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ],
                        ['call-void', "rt_w1d_aead_zero_buf", b1, 96],
                        ['call-void', "rt_w1d_aead_zero_buf", b2, 96],
                        ['if', ['==', diff, 0], [ret, ['$alien:sym:true']], [ret, [nil]]]
                    ]
                ]
            ]
        ]
    ].

%% AVX-512VL Keccak-f[1600] dispatch helpers (kept here to preserve the file-size cap on `xa_air_rt_w1_data_aead.aln`).
% local
xa_air_rt_w1d_keccak_avx512() ->
    [
        [
            routine,
            "rt_w1d_keccak_p_hw",
            [[stp, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[fl, i64, [call, "rt_w1d_pqc_hw_flags"]], [rcp, i64, ['val->i64', [data, "rt_d_keccak_rc"]]]],
                [
                    'if',
                    ['!=', ['and', fl, 8], 0],
                    ['if', ['==', [call, "rt_keccak1x_avx512", stp, rcp], 1], [ret, 1]]
                ],
                ['if', ['!=', ['and', fl, 4], 0], [ret, [call, "rt_keccak1x_hw", stp, rcp]]],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w1d_keccak_absorb_hw",
            [[stp, i64], [mp, i64], [n, i64], [rate, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['<', n, rate], ['==', ['and', [call, "rt_w1d_pqc_hw_flags"], 8], 0]], [ret, 0]],
            [
                'let',
                [[nblk, i64, [udiv, n, rate]]],
                [
                    'if',
                    [
                        '==',
                        [call, "rt_keccak1x_absorb_avx512", stp, mp, nblk, rate, ['val->i64', [data, "rt_d_keccak_rc"]]],
                        1
                    ],
                    [ret, ['*', nblk, rate]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_p256_comb",
            [[sb, i64], [tp, i64], [kp, i64], [hw, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [k, ptr, ['i64->ptr', kp]],
                    [k0, i64, [load, i64, k, 0]],
                    [k1, i64, [load, i64, k, 8]],
                    [k2, i64, [load, i64, k, 16]],
                    [k3, i64, [load, i64, k, 24]],
                    [k4, i64, [load, i64, k, 32]],
                    [w0, i64, ['or', k0, [shl, k1, 52]]],
                    [w1, i64, ['or', [shr, k1, 12], [shl, k2, 40]]],
                    [w2, i64, ['or', [shr, k2, 24], [shl, k3, 28]]],
                    [w3, i64, ['or', [shr, k3, 36], [shl, k4, 16]]],
                    [u, ptr, [alloca, 32]],
                    [z0, ptr, [alloca, 32]],
                    [ny, ptr, [alloca, 32]],
                    [z0i, i64, ['ptr->i64', z0]],
                    [nyi, i64, ['ptr->i64', ny]]
                ],
                [store, i64, u, 0, ['or', [shr, w0, 1], [shl, w1, 63]]],
                [store, i64, u, 8, ['or', [shr, w1, 1], [shl, w2, 63]]],
                [store, i64, u, 16, ['or', [shr, w2, 1], [shl, w3, 63]]],
                [store, i64, u, 24, [shr, w3, 1]],
                [memset, z0, 0, 32],
                [
                    'let*',
                    [
                        [v0, i64, ['and', [load, i64, u, 0], 15]],
                        [neg0, i64, ['xor', [shr, v0, 3], 1]],
                        [idx0, i64, ['and', ['xor', v0, ['-', 0, neg0]], 7]]
                    ],
                    [
                        'if',
                        ['!=', hw, 0],
                        ['call-void', "rt_ecc_lookup_hw", sb, tp, 2, 8, idx0],
                        ['call-void', "rt_w1d_ecc_lookup", sb, tp, 8, 8, idx0]
                    ],
                    [
                        'if',
                        ['!=', hw, 0],
                        ['call-void', "rt_p256_sub_hw", nyi, z0i, ['+', sb, 32]],
                        ['call-void', "rt_w1d_ecc_sub", nyi, z0i, ['+', sb, 32], 1]
                    ],
                    ['call-void', "rt_w1d_ecc_cmov", ['+', sb, 32], nyi, 4, ['-', 0, neg0]],
                    [memcpy, ['i64->ptr', ['+', sb, 64]], ['i64->ptr', ['+', sb, 672]], 32]
                ],
                [
                    'let',
                    [[j, i64, 1]],
                    [
                        while,
                        ['<', j, 63],
                        [
                            'let*',
                            [
                                [wj, i64, [load, i64, u, [shl, [shr, j, 4], 3]]],
                                [vj, i64, ['and', [shr, wj, [shl, ['and', j, 15], 2]], 15]],
                                [neg, i64, ['xor', [shr, vj, 3], 1]],
                                [idx, i64, ['and', ['xor', vj, ['-', 0, neg]], 7]],
                                [tj, i64, ['+', tp, [shl, j, 9]]]
                            ],
                            [
                                'if',
                                ['!=', hw, 0],
                                [
                                    progn,
                                    ['call-void', "rt_ecc_lookup_hw", ['+', sb, 96], tj, 2, 8, idx],
                                    ['call-void', "rt_p256_madd_hw", sb, ['+', sb, 96], neg, ['+', sb, 320]]
                                ],
                                [
                                    progn,
                                    ['call-void', "rt_w1d_ecc_lookup", ['+', sb, 96], tj, 8, 8, idx],
                                    ['call-void', "rt_w1d_ecc_p256_madd_sw", sb, ['+', sb, 96], neg, ['+', sb, 320]]
                                ]
                            ]
                        ],
                        ['set!', j, ['+', j, 1]]
                    ]
                ],
                [
                    'let',
                    [[idx63, i64, ['and', [shr, [load, i64, u, 24], 60], 7]]],
                    [
                        'if',
                        ['!=', hw, 0],
                        ['call-void', "rt_ecc_lookup_hw", ['+', sb, 192], ['+', tp, 32256], 2, 8, idx63],
                        ['call-void', "rt_w1d_ecc_lookup", ['+', sb, 192], ['+', tp, 32256], 8, 8, idx63]
                    ],
                    [memcpy, ['i64->ptr', ['+', sb, 256]], ['i64->ptr', ['+', sb, 672]], 32]
                ],
                ['call-void', "rt_w1d_aead_zero_buf", u, 32],
                ['call-void', "rt_w1d_aead_zero_buf", ny, 32]
            ]
        ]
    ].

%% Portable fallback stubs for the five x86-64 SIMD leaves (return -1 / 0 -> callers take AVX2/A64/SW paths).
xa_air_rt_w1d_simd_x64_stubs() ->
    [
        [routine, "rt_aead_chacha20_avx512", [[ctx, i64]], '->', [i64], [attrs, noguard], [ret, -1]],
        [
            routine,
            "rt_sha512_blocks_avx512",
            [[st, i64], [blk, i64], [n, i64], [kp, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, 0]
        ],
        [routine, "rt_aead_aes256_gcm_siv_hw", [[ctx, i64]], '->', [i64], [attrs, noguard], [ret, -1]],
        [routine, "rt_keccak1x_avx512", [[stp, i64], [rcp, i64]], '->', [i64], [attrs, noguard], [ret, 0]],
        [
            routine,
            "rt_keccak1x_absorb_avx512",
            [[stp, i64], [mp, i64], [nblk, i64], [rate, i64], [rcp, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, 0]
        ]
    ].

%% Complete routine list merged into `xa-air-rt-w1d-routines`.
xa_air_rt_w1d_siv_routines() ->
    xa_append_fast(
        xa_air_rt_w1d_siv_core(),
        xa_append_fast(
            xa_air_rt_w1d_siv_drivers(),
            xa_append_fast(
                xa_air_rt_w1d_sslot_core(),
                xa_append_fast(
                    xa_air_rt_w1d_sslot_builtins(),
                    xa_append_fast(
                        xa_air_rt_w1d_sslot_gcm_cache(),
                        xa_append_fast(
                            xa_air_rt_w1d_sslot_aead(),
                            xa_append_fast(
                                xa_air_rt_w1d_sslot_aead_into(),
                                xa_append_fast(xa_air_rt_w1d_sslot_kdf(), xa_air_rt_w1d_keccak_avx512())
                            )
                        )
                    )
                )
            )
        )
    ).


% [Alien pure view (erlang) | 8 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1d_modexp_data/0, xa_air_rt_w1d_modexp_nonx64_stubs/0, xa_air_rt_w1d_modexp_routines/0]).

%% Static modexp data: lazy CPUID flag word (8 B) and parameter validation error message.
xa_air_rt_w1d_modexp_data() ->
    [
        [data, "rt_d_modexp_hw_flags", "raw", [0, 0, 0, 0, 0, 0, 0, 0]],
        [
            data,
            "rt_d_modexp_bad",
            "string",
            "bytes-modexp-ct: invalid modulus (odd >= 3, 1..512 bytes) or input length (> 512 bytes)\n"
        ]
    ].

%% Portable fallback stubs for targets without the x86-64 BMI2+ADX+AVX2 Montgomery leaves.
xa_air_rt_w1d_modexp_nonx64_stubs() ->
    [
        [routine, "rt_modexp_hw_probe", [[dummy, i64]], '->', [i64], [attrs, noguard], [ret, 1]],
        [
            routine,
            "rt_mont_mul_hw",
            [[dp, i64], [ap, i64], [bp, i64], [mp, i64], [tp, i64], [nl, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, 0]
        ],
        [
            routine,
            "rt_mont_sqr_hw",
            [[dp, i64], [ap, i64], [mp, i64], [tp, i64], [nl, i64], [cnt, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, 0]
        ],
        [
            routine,
            "rt_mont_gather_hw",
            [[dp, i64], [tblp, i64], [idx, i64], [nl, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, 0]
        ],
        [
            routine,
            "rt_mont_rmodn_hw",
            [[dp, i64], [mp, i64], [tp, i64], [nl, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, 0]
        ]
    ].

%% Lazy HW dispatch probe, portable 64-bit CIOS Montgomery multiply, and mul/sqr dispatch wrappers.
% local
xa_air_rt_w1d_modexp_mul_routines() ->
    [
        [
            routine,
            "rt_w1d_modexp_hw_flags",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [fp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_modexp_hw_flags"]]]],
                    [f, i64, [load, i64, fp, 0]]
                ],
                ['if', ['!=', f, 0], [ret, f]],
                ['let', [[v, i64, [call, "rt_modexp_hw_probe", 0]]], [store, i64, fp, 0, v], [ret, v]]
            ]
        ],
        [
            routine,
            "rt_w1d_modexp_mont_mul_sw",
            [[dp, i64], [ap, i64], [bp, i64], [mp, i64], [tp, i64], [nl, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [d, ptr, ['i64->ptr', dp]],
                    [a, ptr, ['i64->ptr', ap]],
                    [b, ptr, ['i64->ptr', bp]],
                    [n, ptr, ['i64->ptr', mp]],
                    [true, ptr, ['i64->ptr', tp]],
                    [n0, i64, [load, i64, ['i64->ptr', tp], 1040]],
                    [nb, i64, [shl, nl, 3]],
                    [z, i64, 0],
                    [i, i64, 0]
                ],
                [while, ['<=', z, nb], [store, i64, true, z, 0], ['set!', z, ['+', z, 8]]],
                [
                    while,
                    ['<', i, nb],
                    [
                        'let',
                        [[bi, i64, [load, i64, b, i]], [c, i64, 0], [j, i64, 0]],
                        [
                            while,
                            ['<', j, nb],
                            [
                                'let*',
                                [
                                    [aj, i64, [load, i64, a, j]],
                                    [lo, i64, ['*', aj, bi]],
                                    [hi, i64, [umulh, aj, bi]],
                                    [tj, i64, [load, i64, true, j]],
                                    [s1, i64, ['+', tj, lo]],
                                    [c1, i64, [select, ['u<', s1, tj], 1, 0]],
                                    [s2, i64, ['+', s1, c]],
                                    [c2, i64, [select, ['u<', s2, s1], 1, 0]]
                                ],
                                [store, i64, true, j, s2],
                                ['set!', c, ['+', hi, ['+', c1, c2]]]
                            ],
                            ['set!', j, ['+', j, 8]]
                        ],
                        [
                            'let*',
                            [[tn, i64, [load, i64, true, nb]], [s3, i64, ['+', tn, c]]],
                            [store, i64, true, nb, s3],
                            [store, i64, true, ['+', nb, 8], [select, ['u<', s3, tn], 1, 0]]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [m, i64, ['*', [load, i64, true, 0], n0]],
                            [n0w, i64, [load, i64, n, 0]],
                            [lo0, i64, ['*', m, n0w]],
                            [hi0, i64, [umulh, m, n0w]],
                            [s0, i64, ['+', [load, i64, true, 0], lo0]],
                            [c, i64, ['+', hi0, [select, ['u<', s0, lo0], 1, 0]]],
                            [j, i64, 8]
                        ],
                        [
                            while,
                            ['<', j, nb],
                            [
                                'let*',
                                [
                                    [nj, i64, [load, i64, n, j]],
                                    [lo, i64, ['*', m, nj]],
                                    [hi, i64, [umulh, m, nj]],
                                    [tj, i64, [load, i64, true, j]],
                                    [s1, i64, ['+', tj, lo]],
                                    [c1, i64, [select, ['u<', s1, tj], 1, 0]],
                                    [s2, i64, ['+', s1, c]],
                                    [c2, i64, [select, ['u<', s2, s1], 1, 0]]
                                ],
                                [store, i64, true, ['-', j, 8], s2],
                                ['set!', c, ['+', hi, ['+', c1, c2]]]
                            ],
                            ['set!', j, ['+', j, 8]]
                        ],
                        [
                            'let*',
                            [
                                [tn, i64, [load, i64, true, nb]],
                                [s3, i64, ['+', tn, c]],
                                [c3, i64, [select, ['u<', s3, tn], 1, 0]]
                            ],
                            [store, i64, true, ['-', nb, 8], s3],
                            [store, i64, true, nb, ['+', [load, i64, true, ['+', nb, 8]], c3]]
                        ]
                    ],
                    ['set!', i, ['+', i, 8]]
                ],
                [
                    'let',
                    [['bor', i64, 0], [j, i64, 0]],
                    [
                        while,
                        ['<', j, nb],
                        [
                            'let*',
                            [
                                [tj, i64, [load, i64, true, j]],
                                [nj, i64, [load, i64, n, j]],
                                [d1, i64, ['-', tj, nj]],
                                [b1, i64, [select, ['u<', tj, nj], 1, 0]],
                                [d2, i64, ['-', d1, 'bor']],
                                [b2, i64, [select, ['u<', d1, 'bor'], 1, 0]]
                            ],
                            [store, i64, d, j, d2],
                            ['set!', 'bor', ['or', b1, b2]]
                        ],
                        ['set!', j, ['+', j, 8]]
                    ],
                    [
                        'let',
                        [[keep, i64, ['-', 0, [select, ['u<', [load, i64, true, nb], 'bor'], 1, 0]]], [k, i64, 0]],
                        [
                            while,
                            ['<', k, nb],
                            [
                                'let',
                                [[tv, i64, [load, i64, true, k]], [dv, i64, [load, i64, d, k]]],
                                [store, i64, d, k, ['xor', dv, ['and', keep, ['xor', tv, dv]]]]
                            ],
                            ['set!', k, ['+', k, 8]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_modexp_mont_mul",
            [[dp, i64], [ap, i64], [bp, i64], [sb, i64], [nl, i64], [hw, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['!=', ['and', hw, 2], 0],
                ['call-void', "rt_mont_mul_hw", dp, ap, bp, sb, ['+', sb, 3072], nl],
                ['call-void', "rt_w1d_modexp_mont_mul_sw", dp, ap, bp, sb, ['+', sb, 3072], nl]
            ]
        ],
        [
            routine,
            "rt_w1d_modexp_mont_sqr_n",
            [[dp, i64], [sb, i64], [nl, i64], [cnt, i64], [hw, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['!=', ['and', hw, 2], 0],
                ['call-void', "rt_mont_sqr_hw", dp, dp, sb, ['+', sb, 3072], nl, cnt],
                [
                    'let',
                    [[i, i64, 0]],
                    [
                        while,
                        ['<', i, cnt],
                        ['call-void', "rt_w1d_modexp_mont_mul_sw", dp, dp, dp, sb, ['+', sb, 3072], nl],
                        ['set!', i, ['+', i, 1]]
                    ]
                ]
            ]
        ]
    ].

%% Constant-time limb arithmetic helpers: fused 2-pass modular doubling and modular addition.
% local
xa_air_rt_w1d_modexp_arith_routines() ->
    [
        [
            routine,
            "rt_w1d_modexp_dbl_mod",
            [[dp, i64], [mp, i64], [tmp_p, i64], [nl, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [d, ptr, ['i64->ptr', dp]],
                    [n, ptr, ['i64->ptr', mp]],
                    [u, ptr, ['i64->ptr', tmp_p]],
                    [nb, i64, [shl, nl, 3]],
                    [carry, i64, 0],
                    ['bor', i64, 0],
                    [j, i64, 0]
                ],
                [
                    while,
                    ['<', j, nb],
                    [
                        'let*',
                        [
                            [x, i64, [load, i64, d, j]],
                            [y, i64, ['or', [shl, x, 1], carry]],
                            [nj, i64, [load, i64, n, j]],
                            [d1, i64, ['-', y, nj]],
                            [b1, i64, [select, ['u<', y, nj], 1, 0]],
                            [d2, i64, ['-', d1, 'bor']],
                            [b2, i64, [select, ['u<', d1, 'bor'], 1, 0]]
                        ],
                        ['set!', carry, [shr, x, 63]],
                        [store, i64, d, j, y],
                        [store, i64, u, j, d2],
                        ['set!', 'bor', ['or', b1, b2]]
                    ],
                    ['set!', j, ['+', j, 8]]
                ],
                [
                    'let',
                    [[keep, i64, ['-', 0, [select, ['u<', carry, 'bor'], 1, 0]]], [k, i64, 0]],
                    [
                        while,
                        ['<', k, nb],
                        [
                            'let',
                            [[xv, i64, [load, i64, d, k]], [uv, i64, [load, i64, u, k]]],
                            [store, i64, d, k, ['xor', uv, ['and', keep, ['xor', xv, uv]]]]
                        ],
                        ['set!', k, ['+', k, 8]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_modexp_add_mod",
            [[dp, i64], [ap, i64], [bp, i64], [mp, i64], [tmp_p, i64], [nl, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [d, ptr, ['i64->ptr', dp]],
                    [a, ptr, ['i64->ptr', ap]],
                    [b, ptr, ['i64->ptr', bp]],
                    [n, ptr, ['i64->ptr', mp]],
                    [u, ptr, ['i64->ptr', tmp_p]],
                    [nb, i64, [shl, nl, 3]],
                    [carry, i64, 0],
                    ['bor', i64, 0],
                    [j, i64, 0]
                ],
                [
                    while,
                    ['<', j, nb],
                    [
                        'let*',
                        [
                            [aj, i64, [load, i64, a, j]],
                            [bj, i64, [load, i64, b, j]],
                            [s1, i64, ['+', aj, bj]],
                            [c1, i64, [select, ['u<', s1, aj], 1, 0]],
                            [s2, i64, ['+', s1, carry]],
                            [c2, i64, [select, ['u<', s2, s1], 1, 0]],
                            [nj, i64, [load, i64, n, j]],
                            [d1, i64, ['-', s2, nj]],
                            [b1, i64, [select, ['u<', s2, nj], 1, 0]],
                            [d2, i64, ['-', d1, 'bor']],
                            [b2, i64, [select, ['u<', d1, 'bor'], 1, 0]]
                        ],
                        [store, i64, d, j, s2],
                        [store, i64, u, j, d2],
                        ['set!', carry, ['or', c1, c2]],
                        ['set!', 'bor', ['or', b1, b2]]
                    ],
                    ['set!', j, ['+', j, 8]]
                ],
                [
                    'let',
                    [[keep, i64, ['-', 0, [select, ['u<', carry, 'bor'], 1, 0]]], [k, i64, 0]],
                    [
                        while,
                        ['<', k, nb],
                        [
                            'let',
                            [[sv, i64, [load, i64, d, k]], [uv, i64, [load, i64, u, k]]],
                            [store, i64, d, k, ['xor', uv, ['and', keep, ['xor', sv, uv]]]]
                        ],
                        ['set!', k, ['+', k, 8]]
                    ]
                ]
            ]
        ]
    ].

%% Big-endian byte pack/unpack and constant-time masked 16-entry table gather (AVX2 + portable).
% local
xa_air_rt_w1d_modexp_io_routines() ->
    [
        [
            routine,
            "rt_w1d_modexp_unpack_be",
            [[dp, i64], [sp, i64], [blen, i64], [nl, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [d, ptr, ['i64->ptr', dp]],
                    [s, ptr, ['i64->ptr', sp]],
                    [nb, i64, [shl, nl, 3]],
                    [j, i64, 0],
                    [k, i64, 0]
                ],
                [while, ['<', j, nb], [store, i64, d, j, 0], ['set!', j, ['+', j, 8]]],
                [
                    while,
                    ['<', k, blen],
                    [
                        'let*',
                        [
                            [bv, i64, [zext, i64, [load, i8, s, ['-', ['-', blen, 1], k]]]],
                            [off, i64, [shl, [shr, k, 3], 3]],
                            [sh, i64, [shl, ['and', k, 7], 3]]
                        ],
                        [store, i64, d, off, ['or', [load, i64, d, off], [shl, bv, sh]]]
                    ],
                    ['set!', k, ['+', k, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_modexp_pack_be",
            [[op, i64], [sp, i64], [mlen, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[o, ptr, ['i64->ptr', op]], [s, ptr, ['i64->ptr', sp]], [k, i64, 0]],
                [
                    while,
                    ['<', k, mlen],
                    [
                        'let*',
                        [
                            [w, i64, [load, i64, s, [shl, [shr, k, 3], 3]]],
                            [bv, i64, ['and', [shr, w, [shl, ['and', k, 7], 3]], 255]]
                        ],
                        [store, i8, o, ['-', ['-', mlen, 1], k], [trunc, i8, bv]]
                    ],
                    ['set!', k, ['+', k, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_modexp_ct_gather",
            [[dp, i64], [tblp, i64], [idx, i64], [nl, i64], [hw, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['!=', ['and', hw, 2], 0],
                ['call-void', "rt_mont_gather_hw", dp, tblp, idx, nl],
                [
                    'let',
                    [[d, ptr, ['i64->ptr', dp]], [nb, i64, [shl, nl, 3]], [j, i64, 0], [k, i64, 0]],
                    [while, ['<', j, nb], [store, i64, d, j, 0], ['set!', j, ['+', j, 8]]],
                    [
                        while,
                        ['<', k, 16],
                        [
                            'let*',
                            [
                                [diff, i64, ['xor', k, idx]],
                                [nz, i64, [shr, ['or', diff, ['-', 0, diff]], 63]],
                                [mask, i64, ['-', nz, 1]],
                                [ep, ptr, ['i64->ptr', ['+', tblp, ['*', k, nb]]]],
                                [o, i64, 0]
                            ],
                            [
                                while,
                                ['<', o, nb],
                                [store, i64, d, o, ['or', [load, i64, d, o], ['and', [load, i64, ep, o], mask]]],
                                ['set!', o, ['+', o, 8]]
                            ]
                        ],
                        ['set!', k, ['+', k, 1]]
                    ]
                ]
            ]
        ]
    ].

%% Montgomery setup (`R mod N`, `R^2 mod N`), Horner base reduction, and 4-bit window step.
% local
xa_air_rt_w1d_modexp_prep_routines() ->
    [
        [
            routine,
            "rt_w1d_modexp_setup_r2",
            [[sb, i64], [nl, i64], [hw, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [omp, i64, ['+', sb, 1024]],
                    [r2p, i64, ['+', sb, 512]],
                    [winp, i64, ['+', sb, 2560]],
                    [tmpp, i64, ['+', sb, 2048]],
                    [om, ptr, ['i64->ptr', ['+', sb, 1024]]],
                    [nb, i64, [shl, nl, 3]]
                ],
                [
                    'if',
                    ['!=', ['and', hw, 2], 0],
                    ['call-void', "rt_mont_rmodn_hw", omp, sb, tmpp, nl],
                    [
                        'let',
                        [[j, i64, 0], [bits, i64, [shl, nl, 6]], [b, i64, 0]],
                        [while, ['<', j, nb], [store, i64, om, j, 0], ['set!', j, ['+', j, 8]]],
                        [store, i64, om, 0, 1],
                        [
                            while,
                            ['<', b, bits],
                            ['call-void', "rt_w1d_modexp_dbl_mod", omp, sb, tmpp, nl],
                            ['set!', b, ['+', b, 1]]
                        ]
                    ]
                ],
                [memcpy, ['i64->ptr', winp], om, nb],
                ['call-void', "rt_w1d_modexp_dbl_mod", winp, sb, tmpp, nl],
                ['call-void', "rt_w1d_modexp_mont_sqr_n", winp, sb, nl, 6, hw],
                [memcpy, ['i64->ptr', r2p], om, nb],
                [
                    'let',
                    [[e, i64, nl]],
                    [
                        while,
                        ['>', e, 0],
                        [
                            'if',
                            ['!=', ['and', e, 1], 0],
                            ['call-void', "rt_w1d_modexp_mont_mul", r2p, r2p, winp, sb, nl, hw]
                        ],
                        ['set!', e, [shr, e, 1]],
                        ['if', ['>', e, 0], ['call-void', "rt_w1d_modexp_mont_sqr_n", winp, sb, nl, 1, hw]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_modexp_reduce_base",
            [[sb, i64], [bp, i64], [blen, i64], [nl, i64], [hw, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [accp, i64, ['+', sb, 1536]],
                    [r2p, i64, ['+', sb, 512]],
                    [tmpp, i64, ['+', sb, 2048]],
                    [winp, i64, ['+', sb, 2560]],
                    [ap, ptr, ['i64->ptr', ['+', sb, 1536]]],
                    [cbytes, i64, [shl, nl, 3]],
                    [j, i64, 0]
                ],
                [while, ['<', j, cbytes], [store, i64, ap, j, 0], ['set!', j, ['+', j, 8]]],
                [
                    'if',
                    ['>', blen, 0],
                    [
                        'let',
                        [[first, i64, blen]],
                        [while, ['>', first, cbytes], ['set!', first, ['-', first, cbytes]]],
                        ['call-void', "rt_w1d_modexp_unpack_be", winp, bp, first, nl],
                        ['call-void', "rt_w1d_modexp_mont_mul", accp, winp, r2p, sb, nl, hw],
                        [
                            'let',
                            [[pos, i64, first]],
                            [
                                while,
                                ['<', pos, blen],
                                ['call-void', "rt_w1d_modexp_mont_mul", tmpp, accp, r2p, sb, nl, hw],
                                ['call-void', "rt_w1d_modexp_unpack_be", winp, ['+', bp, pos], cbytes, nl],
                                ['call-void', "rt_w1d_modexp_mont_mul", accp, winp, r2p, sb, nl, hw],
                                ['call-void', "rt_w1d_modexp_add_mod", accp, tmpp, accp, sb, winp, nl],
                                ['set!', pos, ['+', pos, cbytes]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_modexp_step4",
            [[sb, i64], [nib, i64], [nl, i64], [hw, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[accp, i64, ['+', sb, 1536]], [winp, i64, ['+', sb, 2560]], [tblp, i64, ['+', sb, 4128]]],
                ['call-void', "rt_w1d_modexp_mont_sqr_n", accp, sb, nl, 4, hw],
                ['call-void', "rt_w1d_modexp_ct_gather", winp, tblp, nib, nl, hw],
                ['call-void', "rt_w1d_modexp_mont_mul", accp, accp, winp, sb, nl, hw]
            ]
        ]
    ].

%% Exponentiation driver and `bytes-modexp-ct` builtin entrypoint.
% local
xa_air_rt_w1d_modexp_entry_routines() ->
    [
        [
            routine,
            "rt_w1d_modexp_raw",
            [[ob, i64], [oe, i64], [om, i64], [oo, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [blen, i64, [load, i64, ['i64->ptr', ob], 8]],
                    [elen, i64, [load, i64, ['i64->ptr', oe], 8]],
                    [mlen, i64, [load, i64, ['i64->ptr', om], 8]],
                    [nl, i64, [shr, ['+', mlen, 7], 3]],
                    [stride, i64, [shl, nl, 3]],
                    [hw, i64, [call, "rt_w1d_modexp_hw_flags"]],
                    [scr, ptr, [alloca, 12800]],
                    [sb, i64, ['ptr->i64', scr]],
                    [omp, i64, ['+', sb, 1024]],
                    [accp, i64, ['+', sb, 1536]],
                    [tmpp, i64, ['+', sb, 2048]],
                    [winp, i64, ['+', sb, 2560]],
                    [tblp, i64, ['+', sb, 4128]]
                ],
                ['call-void', "rt_w1d_modexp_unpack_be", sb, ['+', om, 16], mlen, nl],
                [
                    'let*',
                    [[w0, i64, [load, i64, ['i64->ptr', sb], 0]], [inv, i64, 1]],
                    ['set!', inv, ['*', inv, ['-', 2, ['*', w0, inv]]]],
                    ['set!', inv, ['*', inv, ['-', 2, ['*', w0, inv]]]],
                    ['set!', inv, ['*', inv, ['-', 2, ['*', w0, inv]]]],
                    ['set!', inv, ['*', inv, ['-', 2, ['*', w0, inv]]]],
                    ['set!', inv, ['*', inv, ['-', 2, ['*', w0, inv]]]],
                    ['set!', inv, ['*', inv, ['-', 2, ['*', w0, inv]]]],
                    [store, i64, ['i64->ptr', ['+', sb, 3072]], 1040, ['-', 0, inv]]
                ],
                ['call-void', "rt_w1d_modexp_setup_r2", sb, nl, hw],
                ['call-void', "rt_w1d_modexp_reduce_base", sb, ['+', ob, 16], blen, nl, hw],
                [memcpy, ['i64->ptr', tblp], ['i64->ptr', omp], stride],
                [memcpy, ['i64->ptr', ['+', tblp, stride]], ['i64->ptr', accp], stride],
                [
                    'let',
                    [[k, i64, 2]],
                    [
                        while,
                        ['<', k, 16],
                        [
                            'call-void',
                            "rt_w1d_modexp_mont_mul",
                            ['+', tblp, ['*', k, stride]],
                            ['+', tblp, ['*', ['-', k, 1], stride]],
                            ['+', tblp, stride],
                            sb,
                            nl,
                            hw
                        ],
                        ['set!', k, ['+', k, 1]]
                    ]
                ],
                [
                    'if',
                    ['==', elen, 0],
                    [memcpy, ['i64->ptr', accp], ['i64->ptr', omp], stride],
                    [
                        'let*',
                        [[es, ptr, ['i64->ptr', ['+', oe, 16]]], [b0, i64, [zext, i64, [load, i8, es, 0]]], [i, i64, 1]],
                        ['call-void', "rt_w1d_modexp_ct_gather", accp, tblp, [shr, b0, 4], nl, hw],
                        ['call-void', "rt_w1d_modexp_step4", sb, ['and', b0, 15], nl, hw],
                        [
                            while,
                            ['<', i, elen],
                            [
                                'let',
                                [[eb, i64, [zext, i64, [load, i8, es, i]]]],
                                ['call-void', "rt_w1d_modexp_step4", sb, [shr, eb, 4], nl, hw],
                                ['call-void', "rt_w1d_modexp_step4", sb, ['and', eb, 15], nl, hw]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ]
                ],
                [
                    'let',
                    [[j, i64, 0]],
                    [while, ['<', j, stride], [store, i64, ['i64->ptr', winp], j, 0], ['set!', j, ['+', j, 8]]]
                ],
                [store, i64, ['i64->ptr', winp], 0, 1],
                ['call-void', "rt_w1d_modexp_mont_mul", tmpp, accp, winp, sb, nl, hw],
                ['call-void', "rt_w1d_modexp_pack_be", ['+', oo, 16], tmpp, mlen],
                ['call-void', "rt_w1d_aead_zero_buf", scr, ['+', 4128, [shl, stride, 4]]]
            ]
        ],
        [
            routine,
            "rt_w1d_modexp_scrub_stack",
            nil,
            '->',
            nil,
            [attrs, noguard, noinline],
            ['let', [[buf, ptr, [alloca, 14336]]], ['call-void', "rt_w1d_aead_zero_buf", buf, 14336]]
        ],
        [
            routine,
            "rt_b_bytes_modexp_ct",
            [[base, val], [exp, val], [mod, val]],
            '->',
            [val],
            [
                'let',
                [[wb, i64, ['val->i64', base]], [we, i64, ['val->i64', exp]], [wm, i64, ['val->i64', mod]]],
                [
                    'if',
                    ['or', ['!=', ['and', wb, 7], 2], ['!=', ['and', we, 7], 2], ['!=', ['and', wm, 7], 2]],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    'let',
                    [
                        [blen, i64, [load, i64, ['i64->ptr', ['-', wb, 2]], 8]],
                        [elen, i64, [load, i64, ['i64->ptr', ['-', we, 2]], 8]],
                        [mlen, i64, [load, i64, ['i64->ptr', ['-', wm, 2]], 8]]
                    ],
                    [
                        'if',
                        ['or', ['u>', ['-', mlen, 1], 511], ['u>', blen, 512], ['u>', elen, 512]],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_modexp_bad"]], [ret, [nil]]]
                    ],
                    [
                        'let*',
                        [
                            [mp0, ptr, ['i64->ptr', ['+', ['-', wm, 2], 16]]],
                            [last, i64, [zext, i64, [load, i8, mp0, ['-', mlen, 1]]]],
                            [hi_or, i64, 0],
                            [i, i64, 0]
                        ],
                        [
                            while,
                            ['<', i, ['-', mlen, 1]],
                            ['set!', hi_or, ['or', hi_or, [zext, i64, [load, i8, mp0, i]]]],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [
                            'let',
                            [
                                [
                                    bad,
                                    i64,
                                    [
                                        'or',
                                        ['xor', ['and', last, 1], 1],
                                        ['and', [select, ['==', hi_or, 0], 1, 0], [select, ['<', last, 3], 1, 0]]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['!=', bad, 0],
                                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_modexp_bad"]], [ret, [nil]]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        [
                            'let*',
                            [[nl, i64, [shr, ['+', mlen, 7], 3]], [nl2, i64, ['*', nl, nl]]],
                            [
                                'call-void',
                                "rt_w1d_sb_charge",
                                ['+', ['+', 1, [shl, nl2, 2]], [shr, ['*', nl2, ['+', [shl, elen, 3], 48]], 2]]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc", mlen]],
                            [ob, i64, ['-', ['val->i64', base], 2]],
                            [oe, i64, ['-', ['val->i64', exp], 2]],
                            [om, i64, ['-', ['val->i64', mod], 2]],
                            [oo, i64, ['-', ['val->i64', out], 2]]
                        ],
                        ['call-void', "rt_w1d_modexp_raw", ob, oe, om, oo],
                        ['call-void', "rt_w1d_modexp_scrub_stack"],
                        [ret, out]
                    ]
                ]
            ]
        ]
    ].

%% Complete modexp routine list merged into `xa-air-rt-w1d-routines`.
xa_air_rt_w1d_modexp_routines() ->
    xa_append_fast(
        xa_air_rt_w1d_modexp_mul_routines(),
        xa_append_fast(
            xa_air_rt_w1d_modexp_arith_routines(),
            xa_append_fast(
                xa_air_rt_w1d_modexp_io_routines(),
                xa_append_fast(xa_air_rt_w1d_modexp_prep_routines(), xa_air_rt_w1d_modexp_entry_routines())
            )
        )
    ).


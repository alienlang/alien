% [Alien pure view (erlang) | 18 fns, 0 structs | 3 effectful]
-module(alien_mod).
-export([xa_air_rt_w1d_aead_apple_stubs/0, xa_air_rt_w1d_zc_crypto_routines/0, xa_air_rt_w1d_zc_emit_test_obj_cli/0, xa_air_rt_w1d_zc_dump_mir_cli/0]).

%% Build an Alien-S condition expression testing whether C env var `dlbl` equals single ASCII char `ch`.
% local
xa_air_rt_w1d_zc_env_ch(Pv, Ch) ->
    [
        'and',
        ['!=', Pv, 0],
        ['==', [zext, i64, [load, i8, ['i64->ptr', Pv], 0]], Ch],
        ['==', [zext, i64, [load, i8, ['i64->ptr', Pv], 1]], 0]
    ].

%% Build an Alien-S `getenv` pointer expression for data label `dlbl` (string payload at +14).
% local
xa_air_rt_w1d_zc_getenv(Dlbl) ->
    ['call-ext-raw', "getenv", 0, ['+', ['val->i64', [data, Dlbl]], 14]].

%% Lazy thread-safe no-TC hardware capability probes for AEAD (`rt_w1d_aead_hw_flags`) and SHA (`rt_w1d_sha256_hw_flag`).
% local
xa_air_rt_w1d_zc_hw_probes() ->
    EnvNoAead = xa_air_rt_w1d_zc_getenv("rt_d_aead_no_hw"),
    EnvNoSha = xa_air_rt_w1d_zc_getenv("rt_d_pal_no_sha_ni"),
    EnvA64S2 = xa_air_rt_w1d_zc_getenv("rt_d_a64_sha2"),
    ShaOffBinds = [
        [p_ns, i64, EnvNoSha],
        [p_s2, i64, EnvA64S2],
        [off1, i64, ['if', xa_air_rt_w1d_zc_env_ch(p_ns, 49), 1, 0]],
        [off2, i64, ['if', xa_air_rt_w1d_zc_env_ch(p_s2, 48), 1, 0]]
    ],
    [
        [
            routine,
            "rt_w1d_aead_hw_flags",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let*',
                [
                    [p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_aead_hw_flags"]]]],
                    [f, i64, ['load-acq', i64, p, 0]]
                ],
                ['if', ['!=', f, 0], [ret, f]],
                [
                    'let',
                    [[v, i64, 1]],
                    [
                        impl,
                        [wasm32, ['set!', v, 1]],
                        [windows, ['set!', v, 1]],
                        ['x86-64-none', ['set!', v, [call, "rt_aead_hw_probe", 0]]],
                        [freestanding, ['set!', v, 1]],
                        [static, ['set!', v, [call, "rt_aead_hw_probe", 0]]],
                        [
                            apple,
                            [
                                'let',
                                [[p_no, i64, EnvNoAead]],
                                [
                                    'if',
                                    xa_air_rt_w1d_zc_env_ch(p_no, 49),
                                    ['set!', v, 1],
                                    ['set!', v, ['if', ['==', ['arch-id'], 1], 67, 1]]
                                ]
                            ]
                        ],
                        [
                            aarch64,
                            [
                                'let',
                                [[envp, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0]]],
                                [
                                    'if',
                                    ['!=', envp, 0],
                                    ['set!', v, [call, "rt_aead_hw_probe", 0]],
                                    [
                                        'let',
                                        [[p_no, i64, EnvNoAead]],
                                        [
                                            'if',
                                            xa_air_rt_w1d_zc_env_ch(p_no, 49),
                                            ['set!', v, 1],
                                            [
                                                'let',
                                                [[hw, i64, ['call-ext-raw', "getauxval", 0, 16]]],
                                                ['set!', v, [call, "rt_aead_hw_probe", ['or', [shl, hw, 1], 1]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'x86-64',
                            [
                                'let',
                                [[envp, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0]]],
                                [
                                    'if',
                                    ['!=', envp, 0],
                                    ['set!', v, [call, "rt_aead_hw_probe", 0]],
                                    [
                                        'let*',
                                        [
                                            [p_no, i64, EnvNoAead],
                                            [c0, i64, ['if', ['!=', p_no, 0], [zext, i64, [load, i8, ['i64->ptr', p_no], 0]], 0]],
                                            [
                                                c1,
                                                i64,
                                                ['if', ['and', ['>=', c0, 49], ['<=', c0, 52]], [zext, i64, [load, i8, ['i64->ptr', p_no], 1]], 1]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['and', ['==', c0, 49], ['==', c1, 0]],
                                            ['set!', v, 1],
                                            [
                                                'let',
                                                [[hw, i64, [call, "rt_aead_hw_probe", 0]]],
                                                [
                                                    'if',
                                                    ['and', ['==', c0, 50], ['==', c1, 0]],
                                                    ['set!', v, ['and', hw, -217]],
                                                    [
                                                        'if',
                                                        ['and', ['==', c0, 51], ['==', c1, 0]],
                                                        ['set!', v, ['and', hw, -193]],
                                                        ['if', ['and', ['==', c0, 52], ['==', c1, 0]], ['set!', v, ['and', hw, -129]], ['set!', v, hw]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [portable, ['set!', v, [call, "rt_aead_hw_probe", 0]]]
                    ],
                    ['store-rel', i64, p, 0, v],
                    [ret, v]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_sha256_hw_flag",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]], 0]]],
                [wasm32, [ret, 0]],
                [windows, [ret, 0]],
                [freestanding, [ret, 0]],
                [
                    apple,
                    [
                        'let',
                        [
                            [pp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha_hw_probed"]]]],
                            [sp, ptr, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]]]
                        ],
                        ['if', ['!=', ['load-acq', i64, pp, 0], 0], [ret, ['load-acq', i64, sp, 0]]],
                        [
                            'let*',
                            xa_append_fast(ShaOffBinds, [[v, i64, ['if', ['or', ['!=', off1, 0], ['!=', off2, 0]], 0, 1]]]),
                            ['store-rel', i64, sp, 0, v],
                            ['store-rel', i64, pp, 0, 1],
                            [ret, v]
                        ]
                    ]
                ],
                [
                    aarch64,
                    [
                        'let',
                        [
                            [pp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha_hw_probed"]]]],
                            [sp, ptr, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]]]
                        ],
                        ['if', ['!=', ['load-acq', i64, pp, 0], 0], [ret, ['load-acq', i64, sp, 0]]],
                        [
                            'let',
                            [[envp, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0]]],
                            [
                                'if',
                                ['!=', envp, 0],
                                ['let', [[cur, i64, ['load-acq', i64, sp, 0]]], ['store-rel', i64, pp, 0, 1], [ret, cur]]
                            ],
                            [
                                'let*',
                                xa_append_fast(ShaOffBinds, [[v, i64, 0]]),
                                [
                                    'if',
                                    ['and', ['==', off1, 0], ['==', off2, 0]],
                                    [
                                        'let',
                                        [[hw, i64, ['call-ext-raw', "getauxval", 0, 16]]],
                                        ['if', ['!=', ['and', hw, 64], 0], ['set!', v, ['if', ['!=', ['and', hw, 32], 0], 1, 2]]]
                                    ]
                                ],
                                ['store-rel', i64, sp, 0, v],
                                ['store-rel', i64, pp, 0, 1],
                                [ret, v]
                            ]
                        ]
                    ]
                ],
                [portable, [ret, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]], 0]]]
            ]
        ]
    ].

%% Apple arm64 AEAD HW leaf stubs: mandatory ARMv8.0-Crypto AES/PMULL/NEON leaves use `a64-aead-hw` replacement.
xa_air_rt_w1d_aead_apple_stubs() ->
    xa_air_rt_w1d_aead_stubs_for(apple).

%% Build `rt_zc_aead_check_seal` (`open-p = nil`) or `rt_zc_aead_check_open` (`open-p = t`), reading `args[0..95]` once.
% local
xa_air_rt_w1d_zc_aead_check_one(OpenP) ->
    Binds = xa_append_fast(
        [
            [kp, i64, [load, i64, args, 0]],
            [klen, i64, [load, i64, args, 8]],
            [np, i64, [load, i64, args, 16]],
            [nlen, i64, [load, i64, args, 24]],
            [ap, i64, [load, i64, args, 32]],
            [alen, i64, [load, i64, args, 40]],
            [sp, i64, [load, i64, args, 48]],
            [slen, i64, [load, i64, args, 56]]
        ],
        case al_truthy(OpenP) of
            true ->
                [
                    [tp, i64, [load, i64, args, 64]],
                    [tlen, i64, [load, i64, args, 72]],
                    [dp, i64, [load, i64, args, 80]],
                    [dcap, i64, [load, i64, args, 88]]
                ];
            false ->
                [
                    [dp, i64, [load, i64, args, 64]],
                    [dcap, i64, [load, i64, args, 72]],
                    [tp, i64, [load, i64, args, 80]],
                    [tlen, i64, [load, i64, args, 88]]
                ]
        end
    ),
    Ovls = xa_append_fast(
        [
            ['!=', [call, "rt_zc_overlaps", dp, slen, kp, klen], 0],
            ['!=', [call, "rt_zc_overlaps", dp, slen, np, 12], 0],
            ['!=', [call, "rt_zc_overlaps", dp, slen, ap, alen], 0],
            ['!=', [call, "rt_zc_overlaps", dp, slen, tp, 16], 0]
        ],
        case al_truthy(OpenP) of
            true -> nil;
            false ->
                [
                    ['!=', [call, "rt_zc_overlaps", tp, 16, sp, slen], 0],
                    ['!=', [call, "rt_zc_overlaps", tp, 16, kp, klen], 0],
                    ['!=', [call, "rt_zc_overlaps", tp, 16, np, 12], 0],
                    ['!=', [call, "rt_zc_overlaps", tp, 16, ap, alen], 0]
                ]
        end
    ),
    [
        routine,
        case al_truthy(OpenP) of
            true -> "rt_zc_aead_check_open";
            false -> "rt_zc_aead_check_seal"
        end,
        [[args, ptr], [req_klen, i64], [ctx, ptr]],
        '->',
        [i64],
        [attrs, noguard, 'no-tc'],
        ['if', ['==', ['ptr->i64', args], 0], [ret, -1]],
        [
            'let*',
            Binds,
            ['if', ['or', ['!=', klen, req_klen], ['!=', nlen, 12], ['!=', tlen, 16]], [ret, -1]],
            [
                'if',
                [
                    'or',
                    ['!=', [call, "rt_zc_span_bad", kp, klen, 32, 1], 0],
                    ['!=', [call, "rt_zc_span_bad", np, nlen, 12, 1], 0],
                    ['!=', [call, "rt_zc_span_bad", ap, alen, 1073741824, 0], 0],
                    ['!=', [call, "rt_zc_span_bad", sp, slen, 1073741824, 0], 0],
                    ['!=', [call, "rt_zc_span_bad", dp, dcap, 1073741824, 0], 0],
                    ['<', dcap, slen],
                    ['!=', [call, "rt_zc_span_bad", tp, tlen, 16, 1], 0]
                ],
                [ret, -1]
            ],
            ['if', ['!=', [call, "rt_zc_partial_overlaps", dp, slen, sp, slen], 0], [ret, -1]],
            ['if', al_cons('or', Ovls), [ret, -1]],
            [store, i64, ctx, 0, kp],
            [store, i64, ctx, 8, np],
            [store, i64, ctx, 16, ap],
            [store, i64, ctx, 24, alen],
            [store, i64, ctx, 32, sp],
            [store, i64, ctx, 40, slen],
            [store, i64, ctx, 48, dp],
            [store, i64, ctx, 56, tp],
            [ret, 0]
        ]
    ].

%% Validation, TBI-normalized overlap, and DSE-immune zeroing helpers for borrowed-buffer zero-copy crypto kernels.
% local
xa_air_rt_w1d_zc_helpers() ->
    xa_append_fast(
        [
            [
                routine,
                "rt_zc_span_bad",
                [[p, i64], [n, i64], [max_n, i64], [req_nonnull, i64]],
                '->',
                [i64],
                [attrs, noguard, 'no-tc'],
                ['if', ['or', ['<', n, 0], ['>', n, max_n]], [ret, 1]],
                [
                    impl,
                    [
                        aarch64,
                        [
                            'let',
                            [[pn, i64, ['and', p, 72057594037927935]]],
                            ['if', ['and', ['==', pn, 0], ['or', ['!=', req_nonnull, 0], ['>', n, 0]]], [ret, 1]],
                            [
                                'if',
                                ['and', ['>', n, 0], ['or', ['u<', ['+', pn, n], pn], ['u>', ['+', pn, n], 72057594037927935]]],
                                [ret, 1]
                            ]
                        ]
                    ],
                    [
                        portable,
                        ['if', ['and', ['==', p, 0], ['or', ['!=', req_nonnull, 0], ['>', n, 0]]], [ret, 1]],
                        ['if', ['and', ['>', n, 0], ['u<', ['+', p, n], p]], [ret, 1]]
                    ]
                ],
                [ret, 0]
            ],
            [
                routine,
                "rt_zc_overlaps",
                [[a, i64], [alen, i64], [b, i64], [blen, i64]],
                '->',
                [i64],
                [attrs, noguard, 'no-tc'],
                [
                    impl,
                    [
                        aarch64,
                        [
                            'let',
                            [[an, i64, ['and', a, 72057594037927935]], [bn, i64, ['and', b, 72057594037927935]]],
                            [
                                'if',
                                ['and', ['>', alen, 0], ['>', blen, 0], ['u<', an, ['+', bn, blen]], ['u<', bn, ['+', an, alen]]],
                                [ret, 1]
                            ]
                        ]
                    ],
                    [
                        portable,
                        [
                            'if',
                            ['and', ['>', alen, 0], ['>', blen, 0], ['u<', a, ['+', b, blen]], ['u<', b, ['+', a, alen]]],
                            [ret, 1]
                        ]
                    ]
                ],
                [ret, 0]
            ],
            [
                routine,
                "rt_zc_partial_overlaps",
                [[a, i64], [alen, i64], [b, i64], [blen, i64]],
                '->',
                [i64],
                [attrs, noguard, 'no-tc'],
                [
                    impl,
                    [
                        aarch64,
                        [
                            'let',
                            [[an, i64, ['and', a, 72057594037927935]], [bn, i64, ['and', b, 72057594037927935]]],
                            [
                                'if',
                                [
                                    'and',
                                    ['!=', an, bn],
                                    ['>', alen, 0],
                                    ['>', blen, 0],
                                    ['u<', an, ['+', bn, blen]],
                                    ['u<', bn, ['+', an, alen]]
                                ],
                                [ret, 1]
                            ]
                        ]
                    ],
                    [
                        portable,
                        [
                            'if',
                            [
                                'and',
                                ['!=', a, b],
                                ['>', alen, 0],
                                ['>', blen, 0],
                                ['u<', a, ['+', b, blen]],
                                ['u<', b, ['+', a, alen]]
                            ],
                            [ret, 1]
                        ]
                    ]
                ],
                [ret, 0]
            ],
            [
                routine,
                "rt_zc_zero_bytes",
                [[p, i64], [n, i64]],
                '->',
                nil,
                [attrs, noguard, 'no-tc', noinline],
                ['if', ['<=', n, 0], [ret]],
                [
                    impl,
                    [aarch64, ['if', ['==', ['and', p, 72057594037927935], 0], [ret]]],
                    [portable, ['if', ['==', p, 0], [ret]]]
                ],
                [
                    'let',
                    [[i, i64, 0]],
                    [
                        while,
                        ['and', ['<', i, n], ['!=', ['and', ['+', p, i], 7], 0]],
                        ['store-rel', i8, ['i64->ptr', ['+', p, i]], 0, [trunc, i8, 0]],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [
                        while,
                        ['<=', ['+', i, 8], n],
                        ['store-rel', i64, ['i64->ptr', ['+', p, i]], 0, 0],
                        ['set!', i, ['+', i, 8]]
                    ],
                    [
                        while,
                        ['<', i, n],
                        ['store-rel', i8, ['i64->ptr', ['+', p, i]], 0, [trunc, i8, 0]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [fence]
            ]
        ],
        [xa_air_rt_w1d_zc_aead_check_one(nil), xa_air_rt_w1d_zc_aead_check_one(true)]
    ).

%% Borrowed-buffer zero-copy AES-128/256-GCM, ChaCha20-Poly1305, SHA-256, and HMAC-SHA256 kernels (zero GC/TC/alloc).
% local
xa_air_rt_w1d_zc_kernels() ->
    [
        [
            routine,
            "rt_zc_aes_gcm_seal_k",
            [[args, ptr], [klen, i64], [nr, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[ctx, ptr, [alloca, 112]]],
                ['if', ['!=', [call, "rt_zc_aead_check_seal", args, klen, ctx], 0], [ret, -1]],
                [
                    'let',
                    [[slen, i64, [load, i64, ctx, 40]]],
                    [store, i64, ctx, 64, 0],
                    [store, i64, ctx, 80, 12],
                    [store, i64, ctx, 88, 0],
                    [store, i64, ctx, 96, 0],
                    [store, i64, ctx, 104, 0],
                    [ret, [select, ['==', [call, "rt_w1d_aes_gcm_dispatch", ctx, nr], 1], slen, -1]]
                ]
            ]
        ],
        [
            routine,
            "rt_zc_aes_gcm_open_k",
            [[args, ptr], [klen, i64], [nr, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[ctx, ptr, [alloca, 112]]],
                ['if', ['!=', [call, "rt_zc_aead_check_open", args, klen, ctx], 0], [ret, -1]],
                [
                    'let',
                    [
                        [slen, i64, [load, i64, ctx, 40]],
                        [dp, i64, [load, i64, ctx, 48]],
                        [fl, i64, [call, "rt_w1d_aead_hw_flags"]]
                    ],
                    [store, i64, ctx, 64, 1],
                    [store, i64, ctx, 72, fl],
                    [store, i64, ctx, 80, 12],
                    [store, i64, ctx, 88, 0],
                    [store, i64, ctx, 96, 0],
                    [store, i64, ctx, 104, 0],
                    [
                        'if',
                        ['!=', ['and', fl, 2], 0],
                        [
                            'let',
                            [
                                [
                                    ok,
                                    i64,
                                    [
                                        'if',
                                        ['==', nr, 14],
                                        [call, "rt_aead_aes256_gcm_hw", ['ptr->i64', ctx]],
                                        [call, "rt_aead_aes128_gcm_hw", ['ptr->i64', ctx]]
                                    ]
                                ]
                            ],
                            ['if', ['==', ok, 1], [ret, slen]],
                            ['if', ['>', slen, 0], ['call-void', "rt_zc_zero_bytes", dp, slen]],
                            [ret, -2]
                        ],
                        [ret, [select, ['==', [call, "rt_w1d_aes_gcm_sw", ctx, nr], 1], slen, -2]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_zc_aes128_gcm_seal_ctx",
            [[args, ptr]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [tailcall, "rt_zc_aes_gcm_seal_k", args, 16, 10]
        ],
        [
            routine,
            "rt_zc_aes128_gcm_open_ctx",
            [[args, ptr]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [tailcall, "rt_zc_aes_gcm_open_k", args, 16, 10]
        ],
        [
            routine,
            "rt_zc_aes256_gcm_seal_ctx",
            [[args, ptr]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [tailcall, "rt_zc_aes_gcm_seal_k", args, 32, 14]
        ],
        [
            routine,
            "rt_zc_aes256_gcm_open_ctx",
            [[args, ptr]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [tailcall, "rt_zc_aes_gcm_open_k", args, 32, 14]
        ],
        [
            routine,
            "rt_zc_cc_aead_hw",
            [[ctx, ptr], [isdec, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [store, i64, ctx, 64, isdec],
            [store, i64, ctx, 72, 0],
            [
                'let',
                [[fl, i64, [load, i64, ctx, 80]], [ilen, i64, [load, i64, ctx, 40]], [rc, i64, -1]],
                [
                    'if',
                    ['and', ['!=', ['and', fl, 16], 0], ['>', ilen, 512]],
                    ['set!', rc, [call, "rt_aead_chacha20_avx512", ['ptr->i64', ctx]]]
                ],
                ['if', ['<', rc, 0], ['set!', rc, [call, "rt_aead_chacha20_avx2", ['ptr->i64', ctx]]]],
                [ret, rc]
            ]
        ],
        [
            routine,
            "rt_zc_cc_seal_sw_inner",
            [[ctx, ptr], [slen, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc', noinline],
            [
                'let',
                [
                    [otk, ptr, [alloca, 64]],
                    [kp, i64, [load, i64, ctx, 0]],
                    [np, i64, [load, i64, ctx, 8]],
                    [dp, i64, [load, i64, ctx, 48]]
                ],
                ['call-void', "rt_w1d_chacha20_block_sw", kp, np, 0, otk],
                [
                    'if',
                    ['>', slen, 0],
                    ['call-void', "rt_w1d_chacha20_xor_sw", kp, np, 1, [load, i64, ctx, 32], slen, dp]
                ],
                [
                    'call-void',
                    "rt_w1d_poly1305_aead",
                    otk,
                    [load, i64, ctx, 16],
                    [load, i64, ctx, 24],
                    dp,
                    slen,
                    [load, i64, ctx, 56]
                ],
                ['call-void', "rt_w1d_aead_zero_buf", otk, 64],
                [ret, slen]
            ]
        ],
        [
            routine,
            "rt_zc_cc_open_sw_inner",
            [[ctx, ptr], [slen, i64], [dp, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc', noinline],
            [
                'let',
                [
                    [otk, ptr, [alloca, 64]],
                    [ctag, ptr, [alloca, 16]],
                    [kp, i64, [load, i64, ctx, 0]],
                    [np, i64, [load, i64, ctx, 8]],
                    [sp, i64, [load, i64, ctx, 32]]
                ],
                ['call-void', "rt_w1d_chacha20_block_sw", kp, np, 0, otk],
                [
                    'call-void',
                    "rt_w1d_poly1305_aead",
                    otk,
                    [load, i64, ctx, 16],
                    [load, i64, ctx, 24],
                    sp,
                    slen,
                    ['ptr->i64', ctag]
                ],
                ['call-void', "rt_w1d_aead_zero_buf", otk, 64],
                [
                    'let*',
                    [
                        [ok, i64, [call, "rt_w1d_aead_tag_eq", ['ptr->i64', ctag], [load, i64, ctx, 56]]],
                        [mask, i64, ['-', 0, ok]]
                    ],
                    ['call-void', "rt_w1d_aead_zero_buf", ctag, 16],
                    ['if', ['>', slen, 0], ['call-void', "rt_w1d_chacha20_xor_open_sw", kp, np, sp, slen, dp, mask]],
                    [ret, [select, ['==', ok, 1], slen, -2]]
                ]
            ]
        ],
        [
            routine,
            "rt_zc_chacha20_poly1305_seal_ctx",
            [[args, ptr]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[ctx, ptr, [alloca, 88]]],
                ['if', ['!=', [call, "rt_zc_aead_check_seal", args, 32, ctx], 0], [ret, -1]],
                [
                    'let',
                    [[slen, i64, [load, i64, ctx, 40]], [fl, i64, [call, "rt_w1d_aead_hw_flags"]]],
                    [
                        'if',
                        ['!=', ['and', fl, 68], 0],
                        [
                            progn,
                            [store, i64, ctx, 80, fl],
                            [ret, [select, ['==', [call, "rt_zc_cc_aead_hw", ctx, 0], 1], slen, -1]]
                        ]
                    ],
                    [
                        'let',
                        [[rc, i64, [call, "rt_zc_cc_seal_sw_inner", ctx, slen]]],
                        ['call-void', "rt_w1d_aes_scrub_stack"],
                        [ret, rc]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_zc_chacha20_poly1305_open_ctx",
            [[args, ptr]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[ctx, ptr, [alloca, 88]]],
                ['if', ['!=', [call, "rt_zc_aead_check_open", args, 32, ctx], 0], [ret, -1]],
                [
                    'let',
                    [
                        [slen, i64, [load, i64, ctx, 40]],
                        [dp, i64, [load, i64, ctx, 48]],
                        [fl, i64, [call, "rt_w1d_aead_hw_flags"]]
                    ],
                    [
                        'if',
                        ['!=', ['and', fl, 68], 0],
                        [
                            progn,
                            [store, i64, ctx, 80, fl],
                            ['if', ['==', [call, "rt_zc_cc_aead_hw", ctx, 1], 1], [ret, slen]],
                            ['if', ['>', slen, 0], ['call-void', "rt_zc_zero_bytes", dp, slen]],
                            [ret, -2]
                        ]
                    ],
                    [
                        'let',
                        [[rc, i64, [call, "rt_zc_cc_open_sw_inner", ctx, slen, dp]]],
                        ['call-void', "rt_w1d_aes_scrub_stack"],
                        [ret, rc]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_zc_sha256_raw",
            [[mp, i64], [mlen, i64], [op, i64], [ocap, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'if',
                [
                    'or',
                    ['!=', [call, "rt_zc_span_bad", mp, mlen, 1073741824, 0], 0],
                    ['!=', [call, "rt_zc_span_bad", op, ocap, 1073741824, 1], 0],
                    ['<', ocap, 32],
                    ['!=', [call, "rt_zc_partial_overlaps", op, 32, mp, mlen], 0]
                ],
                [ret, -1]
            ],
            ['call-void', "rt_sha256_raw", mp, mlen, op],
            [ret, 32]
        ],
        [
            routine,
            "rt_zc_hmac_sha256_raw",
            [[kp, i64], [klen, i64], [mp, i64], [mlen, i64], [op, i64], [ocap, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'if',
                [
                    'or',
                    ['!=', [call, "rt_zc_span_bad", kp, klen, 1073741824, 0], 0],
                    ['!=', [call, "rt_zc_span_bad", mp, mlen, 1073741824, 0], 0],
                    ['!=', [call, "rt_zc_span_bad", op, ocap, 1073741824, 1], 0],
                    ['<', ocap, 32],
                    ['!=', [call, "rt_zc_partial_overlaps", op, 32, mp, mlen], 0],
                    ['!=', [call, "rt_zc_overlaps", op, 32, kp, klen], 0]
                ],
                [ret, -1]
            ],
            ['call-void', "rt_hmac_sha256_raw", kp, klen, mp, mlen, op],
            [ret, 32]
        ]
    ].

%% Build `rt_b_bytes_chacha20_block` (`xor-p = nil`) or `rt_b_bytes_chacha20_xor` (`xor-p = t`) onto header `hdr`.
% local
xa_air_rt_w1d_zc_cc_b_one(Hdr, XorP) ->
    Body = case al_truthy(XorP) of
        true ->
            [
                'let',
                [[ctr, i64, [sar, wc, 3]], [dlen, i64, [load, i64, ['i64->ptr', ['-', wd, 2]], 8]]],
                [
                    'if',
                    ['or', ['<', ctr, 0], ['>', ctr, 4294967295]],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_cc_bad_ctr"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['and', ['>', dlen, 0], ['>', ['+', ctr, ['+', [shr, ['-', dlen, 1], 6], 1]], 4294967296]],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_cc_ctr_ovf"]], [ret, [nil]]]
                ],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, dlen, 4]]]],
                ['if', ['==', dlen, 0], [ret, [call, "rt_str_alloc", 0]]],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc_any", dlen]],
                        [kp, i64, ['+', ['-', ['val->i64', key], 2], 16]],
                        [np, i64, ['+', ['-', ['val->i64', nonce], 2], 16]],
                        [dp, i64, ['+', ['-', ['val->i64', data], 2], 16]],
                        [op, i64, ['+', ['-', ['val->i64', out], 2], 16]],
                        [fl, i64, [call, "rt_w1d_aead_hw_flags"]]
                    ],
                    [
                        'if',
                        ['!=', ['and', fl, 102], 0],
                        [
                            'let',
                            [[ctx, ptr, [alloca, 56]]],
                            [store, i64, ctx, 0, kp],
                            [store, i64, ctx, 8, np],
                            [store, i64, ctx, 16, ctr],
                            [store, i64, ctx, 24, dp],
                            [store, i64, ctx, 32, dlen],
                            [store, i64, ctx, 40, op],
                            [store, i64, ctx, 48, fl],
                            [call, "rt_aead_chacha20_xor_hw", ['ptr->i64', ctx]]
                        ],
                        [
                            progn,
                            ['call-void', "rt_w1d_chacha20_xor_sw", kp, np, ctr, dp, dlen, op],
                            ['call-void', "rt_w1d_aes_scrub_stack"]
                        ]
                    ],
                    [ret, out]
                ]
            ];
        false ->
            [
                'let',
                [[ctr, i64, [sar, wc, 3]]],
                [
                    'if',
                    ['or', ['<', ctr, 0], ['>', ctr, 4294967295]],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_cc_bad_ctr"]], [ret, [nil]]]
                ],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 4]],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc", 64]],
                        [kp, i64, ['+', ['-', ['val->i64', key], 2], 16]],
                        [np, i64, ['+', ['-', ['val->i64', nonce], 2], 16]],
                        [op, i64, ['+', ['-', ['val->i64', out], 2], 16]],
                        [fl, i64, [call, "rt_w1d_aead_hw_flags"]]
                    ],
                    ['call-void', "rt_w1d_chacha20_block_hw", kp, np, ctr, op, fl],
                    [ret, out]
                ]
            ]
    end,
    xa_append_fast(
        Hdr,
        [
            case al_truthy(XorP) of
                true -> [[key, val], [ctrv, val], [nonce, val], [data, val]];
                false -> [[key, val], [ctrv, val], [nonce, val]]
            end,
            '->',
            [val],
            [
                'let',
                case al_truthy(XorP) of
                    true ->
                        [
                            [wk, i64, ['val->i64', key]],
                            [wc, i64, ['val->i64', ctrv]],
                            [wn, i64, ['val->i64', nonce]],
                            [wd, i64, ['val->i64', data]]
                        ];
                    false -> [[wk, i64, ['val->i64', key]], [wc, i64, ['val->i64', ctrv]], [wn, i64, ['val->i64', nonce]]]
                end,
                case al_truthy(XorP) of
                    true ->
                        [
                            'if',
                            ['or', ['!=', ['and', wk, 7], 2], ['or', ['!=', ['and', wn, 7], 2], ['!=', ['and', wd, 7], 2]]],
                            [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                        ];
                    false ->
                        [
                            'if',
                            ['or', ['!=', ['and', wk, 7], 2], ['!=', ['and', wn, 7], 2]],
                            [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                        ]
                end,
                [
                    'if',
                    ['==', ['and', wc, 7], 6],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_cc_bad_ctr"]], [ret, [nil]]]
                ],
                ['if', ['!=', ['and', wc, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['-', wk, 2]], 8], 32],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_cc_bad_key"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['-', wn, 2]], 8], 12],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_cc_bad_nonce"]], [ret, [nil]]]
                ],
                Body
            ]
        ]
    ).

%% Standalone SIMD ChaCha20 1-block dispatcher and pure `bytes-chacha20-{block,xor}` builtins.
% local
xa_air_rt_w1d_zc_cc_builtins() ->
    [
        [
            routine,
            "rt_w1d_chacha20_block_hw",
            [[kp, i64], [np, i64], [ctr, i64], [outp, i64], [fl, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'if',
                ['!=', ['and', fl, 102], 0],
                [
                    'let',
                    [[ctx, ptr, [alloca, 40]]],
                    [store, i64, ctx, 0, kp],
                    [store, i64, ctx, 8, np],
                    [store, i64, ctx, 16, ctr],
                    [store, i64, ctx, 24, outp],
                    [store, i64, ctx, 32, fl],
                    [call, "rt_aead_chacha20_block_hw", ['ptr->i64', ctx]],
                    [ret]
                ]
            ],
            ['call-void', "rt_w1d_chacha20_block_sw", kp, np, ctr, ['i64->ptr', outp]],
            ['call-void', "rt_w1d_aes_scrub_stack"]
        ],
        xa_air_rt_w1d_zc_cc_b_one([routine, "rt_b_bytes_chacha20_block"], nil),
        xa_air_rt_w1d_zc_cc_b_one([routine, "rt_b_bytes_chacha20_xor"], true)
    ].

%% Zero-copy TC-free ChaCha20 block, QUIC HP mask, and multi-block XOR kernels (TBI/56-bit wrap & overlap safe).
% local
xa_air_rt_w1d_zc_cc_stream_kernels() ->
    [
        [
            routine,
            "rt_zc_chacha20_block_raw",
            [[args, ptr]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['if', ['==', ['ptr->i64', args], 0], [ret, -1]],
            [
                'let*',
                [
                    [kp, i64, [load, i64, args, 0]],
                    [klen, i64, [load, i64, args, 8]],
                    [ctr, i64, [load, i64, args, 16]],
                    [np, i64, [load, i64, args, 24]],
                    [nlen, i64, [load, i64, args, 32]],
                    [op, i64, [load, i64, args, 40]],
                    [ocap, i64, [load, i64, args, 48]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', klen, 32],
                        ['!=', nlen, 12],
                        ['<', ctr, 0],
                        ['>', ctr, 4294967295],
                        ['<', ocap, 64],
                        ['!=', [call, "rt_zc_span_bad", kp, 32, 32, 1], 0],
                        ['!=', [call, "rt_zc_span_bad", np, 12, 12, 1], 0],
                        ['!=', [call, "rt_zc_span_bad", op, ocap, 1073741824, 1], 0],
                        ['!=', [call, "rt_zc_overlaps", op, 64, kp, 32], 0],
                        ['!=', [call, "rt_zc_overlaps", op, 64, np, 12], 0]
                    ],
                    [ret, -1]
                ],
                [
                    'let',
                    [[fl, i64, [call, "rt_w1d_aead_hw_flags"]]],
                    [
                        'if',
                        ['!=', ['and', fl, 102], 0],
                        [
                            'let',
                            [[ctx, ptr, [alloca, 40]]],
                            [store, i64, ctx, 0, kp],
                            [store, i64, ctx, 8, np],
                            [store, i64, ctx, 16, ctr],
                            [store, i64, ctx, 24, op],
                            [store, i64, ctx, 32, fl],
                            [call, "rt_aead_chacha20_block_hw", ['ptr->i64', ctx]]
                        ],
                        [
                            progn,
                            ['call-void', "rt_w1d_chacha20_block_sw", kp, np, ctr, ['i64->ptr', op]],
                            ['call-void', "rt_w1d_aes_scrub_stack"]
                        ]
                    ],
                    [ret, 64]
                ]
            ]
        ],
        [
            routine,
            "rt_zc_chacha20_hp_mask_raw",
            [[kp, i64], [klen, i64], [sp, i64], [slen, i64], [mp, i64], [mcap, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'if',
                [
                    'or',
                    ['!=', klen, 32],
                    ['!=', slen, 16],
                    ['<', mcap, 5],
                    ['!=', [call, "rt_zc_span_bad", kp, 32, 32, 1], 0],
                    ['!=', [call, "rt_zc_span_bad", sp, 16, 16, 1], 0],
                    ['!=', [call, "rt_zc_span_bad", mp, mcap, 1073741824, 1], 0],
                    ['!=', [call, "rt_zc_overlaps", mp, 5, kp, 32], 0],
                    ['!=', [call, "rt_zc_overlaps", mp, 5, sp, 16], 0]
                ],
                [ret, -1]
            ],
            [
                'let*',
                [
                    [ctr, i64, [zext, i64, [load, i32, ['i64->ptr', sp], 0]]],
                    [blk, ptr, [alloca, 64]],
                    [fl, i64, [call, "rt_w1d_aead_hw_flags"]]
                ],
                [
                    'if',
                    ['!=', ['and', fl, 102], 0],
                    [
                        'let',
                        [[ctx, ptr, [alloca, 40]]],
                        [store, i64, ctx, 0, kp],
                        [store, i64, ctx, 8, ['+', sp, 4]],
                        [store, i64, ctx, 16, ctr],
                        [store, i64, ctx, 24, ['ptr->i64', blk]],
                        [store, i64, ctx, 32, fl],
                        [call, "rt_aead_chacha20_block_hw", ['ptr->i64', ctx]]
                    ],
                    [
                        progn,
                        ['call-void', "rt_w1d_chacha20_block_sw", kp, ['+', sp, 4], ctr, blk],
                        ['call-void', "rt_w1d_aes_scrub_stack"]
                    ]
                ],
                [store, i32, ['i64->ptr', mp], 0, [load, i32, blk, 0]],
                [store, i8, ['i64->ptr', mp], 4, [load, i8, blk, 4]],
                ['store-rel', i64, blk, 0, 0],
                ['store-rel', i64, blk, 8, 0],
                ['store-rel', i64, blk, 16, 0],
                ['store-rel', i64, blk, 24, 0],
                ['store-rel', i64, blk, 32, 0],
                ['store-rel', i64, blk, 40, 0],
                ['store-rel', i64, blk, 48, 0],
                ['store-rel', i64, blk, 56, 0],
                [fence],
                [ret, 5]
            ]
        ],
        [
            routine,
            "rt_zc_chacha20_xor_raw",
            [[args, ptr]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['if', ['==', ['ptr->i64', args], 0], [ret, -1]],
            [
                'let*',
                [
                    [kp, i64, [load, i64, args, 0]],
                    [klen, i64, [load, i64, args, 8]],
                    [ctr, i64, [load, i64, args, 16]],
                    [np, i64, [load, i64, args, 24]],
                    [nlen, i64, [load, i64, args, 32]],
                    [sp, i64, [load, i64, args, 40]],
                    [slen, i64, [load, i64, args, 48]],
                    [dp, i64, [load, i64, args, 56]],
                    [dcap, i64, [load, i64, args, 64]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', klen, 32],
                        ['!=', nlen, 12],
                        ['<', ctr, 0],
                        ['>', ctr, 4294967295],
                        ['<', dcap, slen],
                        ['!=', [call, "rt_zc_span_bad", kp, 32, 32, 1], 0],
                        ['!=', [call, "rt_zc_span_bad", np, 12, 12, 1], 0],
                        ['!=', [call, "rt_zc_span_bad", sp, slen, 1073741824, 0], 0],
                        ['!=', [call, "rt_zc_span_bad", dp, dcap, 1073741824, 0], 0]
                    ],
                    [ret, -1]
                ],
                ['if', ['==', slen, 0], [ret, 0]],
                ['if', ['>', ['+', ctr, ['+', [shr, ['-', slen, 1], 6], 1]], 4294967296], [ret, -1]],
                [
                    'if',
                    [
                        'or',
                        ['!=', [call, "rt_zc_partial_overlaps", dp, slen, sp, slen], 0],
                        ['!=', [call, "rt_zc_overlaps", dp, slen, kp, 32], 0],
                        ['!=', [call, "rt_zc_overlaps", dp, slen, np, 12], 0]
                    ],
                    [ret, -1]
                ],
                [
                    'let',
                    [[fl, i64, [call, "rt_w1d_aead_hw_flags"]]],
                    [
                        'if',
                        ['!=', ['and', fl, 102], 0],
                        [
                            'let',
                            [[ctx, ptr, [alloca, 56]]],
                            [store, i64, ctx, 0, kp],
                            [store, i64, ctx, 8, np],
                            [store, i64, ctx, 16, ctr],
                            [store, i64, ctx, 24, sp],
                            [store, i64, ctx, 32, slen],
                            [store, i64, ctx, 40, dp],
                            [store, i64, ctx, 48, fl],
                            [call, "rt_aead_chacha20_xor_hw", ['ptr->i64', ctx]]
                        ],
                        [
                            progn,
                            ['call-void', "rt_w1d_chacha20_xor_sw", kp, np, ctr, sp, slen, dp],
                            ['call-void', "rt_w1d_aes_scrub_stack"]
                        ]
                    ],
                    [ret, slen]
                ]
            ]
        ]
    ].

%% Build one boxed `!ffi` 12-arg AEAD fallback wrapper by attaching body for `(ctx-nm, open-p)` onto header `hdr`.
% local
xa_air_rt_w1d_zc_ffi_aead_one(Hdr, CtxNm, OpenP) ->
    Ps = case al_truthy(OpenP) of
        true ->
            [
                [kp, val],
                [kl, val],
                [np, val],
                [nl, val],
                [ap, val],
                [al, val],
                [sp, val],
                [sl, val],
                [tp, val],
                [tl, val],
                [dp, val],
                [dc, val]
            ];
        false ->
            [
                [kp, val],
                [kl, val],
                [np, val],
                [nl, val],
                [ap, val],
                [al, val],
                [sp, val],
                [sl, val],
                [dp, val],
                [dc, val],
                [tp, val],
                [tl, val]
            ]
    end,
    P64 = case al_truthy(OpenP) of
        true -> ['==', [call, "rt_ffi_zc_pack2", args, 64, tp, tl], 0];
        false -> ['==', [call, "rt_ffi_zc_pack2", args, 64, dp, dc], 0]
    end,
    P80 = case al_truthy(OpenP) of
        true -> ['==', [call, "rt_ffi_zc_pack2", args, 80, dp, dc], 0];
        false -> ['==', [call, "rt_ffi_zc_pack2", args, 80, tp, tl], 0]
    end,
    xa_append_fast(
        Hdr,
        [
            Ps,
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[args, i64, ['ptr->i64', [alloca, 96]]]],
                [
                    'if',
                    [
                        'or',
                        ['==', [call, "rt_ffi_zc_pack2", args, 0, kp, kl], 0],
                        ['==', [call, "rt_ffi_zc_pack2", args, 16, np, nl], 0],
                        ['==', [call, "rt_ffi_zc_pack2", args, 32, ap, al], 0],
                        ['==', [call, "rt_ffi_zc_pack2", args, 48, sp, sl], 0],
                        P64,
                        P80
                    ],
                    [ret, ['fix-word', [shl, -1, 3]]]
                ],
                ['let', [[rc, i64, [call, CtxNm, ['i64->ptr', args]]]], [ret, ['fix-word', [shl, rc, 3]]]]
            ]
        ]
    ).

%% Boxed `!ffi` fallback helpers and all 11 zero-copy wrappers (Tier-1 sandbox enforcement + Wasm32 [4096, top] bounds).
% local
xa_air_rt_w1d_zc_ffi_wrappers() ->
    xa_append_fast(
        [
            [
                routine,
                "rt_ffi_zc_wasm_span_ok",
                [[p, i64], [n, i64]],
                '->',
                [i64],
                [attrs, noguard],
                [
                    impl,
                    [
                        wasm32,
                        ['if', ['or', ['<', n, 0], ['>', n, 1073741824]], [ret, 0]],
                        [
                            'let',
                            [[top, i64, [shl, [call, "rt_wasm_memory_size"], 16]]],
                            [
                                'if',
                                ['==', n, 0],
                                [ret, ['if', ['or', ['==', p, 0], ['and', ['u>=', p, 4096], ['u<=', p, top]]], 1, 0]]
                            ],
                            ['if', ['or', ['u<', p, 4096], ['u>', p, top], ['u>', n, ['-', top, p]]], [ret, 0]],
                            [ret, 1]
                        ]
                    ],
                    [portable, [ret, 1]]
                ]
            ],
            [
                routine,
                "rt_ffi_zc_pack2",
                [[args, i64], [off, i64], [pv, val], [nv, val]],
                '->',
                [i64],
                [attrs, noguard],
                [
                    'let*',
                    [[p, i64, [call, "rt_ffi_val_to_u64", pv]], [n, i64, [call, "rt_ffi_val_to_i64", nv]]],
                    [store, i64, ['i64->ptr', args], off, p],
                    [store, i64, ['i64->ptr', args], ['+', off, 8], n],
                    [tailcall, "rt_ffi_zc_wasm_span_ok", p, n]
                ]
            ],
            [
                routine,
                "rt_ffi_zc_sha256",
                [[mp, val], [ml, val], [op, val], [oc, val]],
                '->',
                [val],
                [attrs, noguard],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
                [
                    'let*',
                    [
                        [m, i64, [call, "rt_ffi_val_to_u64", mp]],
                        [mn, i64, [call, "rt_ffi_val_to_i64", ml]],
                        [o, i64, [call, "rt_ffi_val_to_u64", op]],
                        [on, i64, [call, "rt_ffi_val_to_i64", oc]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['==', [call, "rt_ffi_zc_wasm_span_ok", m, mn], 0],
                            ['==', [call, "rt_ffi_zc_wasm_span_ok", o, on], 0]
                        ],
                        [ret, ['fix-word', [shl, -1, 3]]]
                    ],
                    [ret, ['fix-word', [shl, [call, "rt_zc_sha256_raw", m, mn, o, on], 3]]]
                ]
            ],
            [
                routine,
                "rt_ffi_zc_hmac_sha256",
                [[kp, val], [kl, val], [mp, val], [ml, val], [op, val], [oc, val]],
                '->',
                [val],
                [attrs, noguard],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
                [
                    'let*',
                    [
                        [k, i64, [call, "rt_ffi_val_to_u64", kp]],
                        [kn, i64, [call, "rt_ffi_val_to_i64", kl]],
                        [m, i64, [call, "rt_ffi_val_to_u64", mp]],
                        [mn, i64, [call, "rt_ffi_val_to_i64", ml]],
                        [o, i64, [call, "rt_ffi_val_to_u64", op]],
                        [on, i64, [call, "rt_ffi_val_to_i64", oc]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['==', [call, "rt_ffi_zc_wasm_span_ok", k, kn], 0],
                            ['==', [call, "rt_ffi_zc_wasm_span_ok", m, mn], 0],
                            ['==', [call, "rt_ffi_zc_wasm_span_ok", o, on], 0]
                        ],
                        [ret, ['fix-word', [shl, -1, 3]]]
                    ],
                    [ret, ['fix-word', [shl, [call, "rt_zc_hmac_sha256_raw", k, kn, m, mn, o, on], 3]]]
                ]
            ],
            [
                routine,
                "rt_ffi_zc_chacha20_hp_mask",
                [[kp, val], [kl, val], [sp, val], [sl, val], [mp, val], [mc, val]],
                '->',
                [val],
                [attrs, noguard],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
                [
                    'let*',
                    [
                        [k, i64, [call, "rt_ffi_val_to_u64", kp]],
                        [kn, i64, [call, "rt_ffi_val_to_i64", kl]],
                        [s, i64, [call, "rt_ffi_val_to_u64", sp]],
                        [sn, i64, [call, "rt_ffi_val_to_i64", sl]],
                        [m, i64, [call, "rt_ffi_val_to_u64", mp]],
                        [mn, i64, [call, "rt_ffi_val_to_i64", mc]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['==', [call, "rt_ffi_zc_wasm_span_ok", k, kn], 0],
                            ['==', [call, "rt_ffi_zc_wasm_span_ok", s, sn], 0],
                            ['==', [call, "rt_ffi_zc_wasm_span_ok", m, mn], 0]
                        ],
                        [ret, ['fix-word', [shl, -1, 3]]]
                    ],
                    [ret, ['fix-word', [shl, [call, "rt_zc_chacha20_hp_mask_raw", k, kn, s, sn, m, mn], 3]]]
                ]
            ]
        ],
        [
            [
                routine,
                "rt_ffi_zc_chacha20_block",
                [[kp, val], [kl, val], [ctrv, val], [np, val], [nl, val], [op, val], [oc, val]],
                '->',
                [val],
                [attrs, noguard],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
                [
                    'let*',
                    [[args, i64, ['ptr->i64', [alloca, 56]]], [ctr, i64, [call, "rt_ffi_val_to_i64", ctrv]]],
                    [store, i64, ['i64->ptr', args], 16, ctr],
                    [
                        'if',
                        [
                            'or',
                            ['==', [call, "rt_ffi_zc_pack2", args, 0, kp, kl], 0],
                            ['==', [call, "rt_ffi_zc_pack2", args, 24, np, nl], 0],
                            ['==', [call, "rt_ffi_zc_pack2", args, 40, op, oc], 0]
                        ],
                        [ret, ['fix-word', [shl, -1, 3]]]
                    ],
                    [ret, ['fix-word', [shl, [call, "rt_zc_chacha20_block_raw", ['i64->ptr', args]], 3]]]
                ]
            ],
            [
                routine,
                "rt_ffi_zc_chacha20_xor",
                [
                    [kp, val],
                    [kl, val],
                    [ctrv, val],
                    [np, val],
                    [nl, val],
                    [sp, val],
                    [sl, val],
                    [dp, val],
                    [dc, val]
                ],
                '->',
                [val],
                [attrs, noguard],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
                [
                    'let*',
                    [[args, i64, ['ptr->i64', [alloca, 72]]], [ctr, i64, [call, "rt_ffi_val_to_i64", ctrv]]],
                    [store, i64, ['i64->ptr', args], 16, ctr],
                    [
                        'if',
                        [
                            'or',
                            ['==', [call, "rt_ffi_zc_pack2", args, 0, kp, kl], 0],
                            ['==', [call, "rt_ffi_zc_pack2", args, 24, np, nl], 0],
                            ['==', [call, "rt_ffi_zc_pack2", args, 40, sp, sl], 0],
                            ['==', [call, "rt_ffi_zc_pack2", args, 56, dp, dc], 0]
                        ],
                        [ret, ['fix-word', [shl, -1, 3]]]
                    ],
                    [ret, ['fix-word', [shl, [call, "rt_zc_chacha20_xor_raw", ['i64->ptr', args]], 3]]]
                ]
            ],
            xa_air_rt_w1d_zc_ffi_aead_one(
                [routine, "rt_ffi_zc_aes128_gcm_seal"],
                "rt_zc_aes128_gcm_seal_ctx",
                nil
            ),
            xa_air_rt_w1d_zc_ffi_aead_one(
                [routine, "rt_ffi_zc_aes128_gcm_open"],
                "rt_zc_aes128_gcm_open_ctx",
                true
            ),
            xa_air_rt_w1d_zc_ffi_aead_one(
                [routine, "rt_ffi_zc_aes256_gcm_seal"],
                "rt_zc_aes256_gcm_seal_ctx",
                nil
            ),
            xa_air_rt_w1d_zc_ffi_aead_one(
                [routine, "rt_ffi_zc_aes256_gcm_open"],
                "rt_zc_aes256_gcm_open_ctx",
                true
            ),
            xa_air_rt_w1d_zc_ffi_aead_one(
                [routine, "rt_ffi_zc_chacha20_poly1305_seal"],
                "rt_zc_chacha20_poly1305_seal_ctx",
                nil
            ),
            xa_air_rt_w1d_zc_ffi_aead_one(
                [routine, "rt_ffi_zc_chacha20_poly1305_open"],
                "rt_zc_chacha20_poly1305_open_ctx",
                true
            )
        ]
    ).

%% Exported Wave 1 Data zero-copy borrowed-buffer crypto and lazy HW probe routines.
xa_air_rt_w1d_zc_crypto_routines() ->
    xa_air_rt_w1d_concat(
        [
            xa_air_rt_w1d_zc_hw_probes(),
            xa_air_rt_w1d_zc_helpers(),
            xa_air_rt_w1d_zc_kernels(),
            xa_air_rt_w1d_zc_cc_builtins(),
            xa_air_rt_w1d_zc_cc_stream_kernels(),
            xa_air_rt_w1d_zc_ffi_wrappers()
        ]
    ).

%% Runtime symbols rooted and exported by the zero-copy crypto verification `.o` / MIR dump CLIs.
% local
xa_air_rt_w1d_zc_test_roots() ->
    [
        "rt_zc_aes128_gcm_seal_ctx",
        "rt_zc_aes128_gcm_open_ctx",
        "rt_zc_aes256_gcm_seal_ctx",
        "rt_zc_aes256_gcm_open_ctx",
        "rt_zc_chacha20_poly1305_seal_ctx",
        "rt_zc_chacha20_poly1305_open_ctx",
        "rt_zc_sha256_raw",
        "rt_zc_hmac_sha256_raw",
        "rt_zc_chacha20_block_raw",
        "rt_zc_chacha20_hp_mask_raw",
        "rt_zc_chacha20_xor_raw",
        "rt_zc_zero_bytes",
        "rt_w1d_aead_hw_flags",
        "rt_w1d_sha256_hw_flag",
        "rt_w1d_aead_tag_eq"
    ].

%% Filter out HW leaf stub functions from `fns` so CT dumps keep HW leaves external for audited leaf summaries.
% local
xa_air_rt_w1d_zc_filter_stubs(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Afn = al_car(Fns),
            Nm = al_str(xa_air_fn_name(Afn)),
            Stub = case xa_air_v_has_attr_p(xa_air_fn_attrs(Afn), "a64-aead-hw") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (not al_null(member(
    Nm,
    [
        "rt_aead_hw_probe",
        "rt_aead_aes128_gcm_hw",
        "rt_aead_aes256_gcm_hw",
        "rt_aead_chacha20_avx2",
        "rt_aead_chacha20_avx512",
        "rt_aead_chacha20_block_hw",
        "rt_aead_chacha20_xor_hw",
        "rt_sha256_blocks_shani"
    ]
)))
            end,
            xa_air_rt_w1d_zc_filter_stubs(
                al_cdr(Fns),
                case al_truthy(Stub) of
                    true -> Acc;
                    false -> al_cons(Afn, Acc)
                end
            )
    end.

%% Parse CLI args, shake `rt_zc_*` call tree (optionally filtering HW stubs), optimize, and preintern data.
% local
% !caps: (!io !fs-rw)
xa_air_rt_w1d_zc_prep(DropStubsP) ->
    Args = xa_obj_cli_after_dd(sys_argv()),
    Tname = al_car(Args),
    O2P = (al_car(al_cdr(Args)) =:= "-O2"),
    OutPath = al_nth(2, Args),
    Td = xa_tgt_lookup(Tname),
    _Tchk = case (Td =:= nil orelse Td =:= []) of
        true -> error(("zc-cli: unknown target " ++ Tname));
        false -> true
    end,
    Forms = xa_air_rt_full_merged_forms_for(Td),
    Maps = xa_air_rt_raw_build_maps_and_lbls(Forms, #{}, #{}, xa_air_rt_default_sigs(), nil, #{}),
    Lmap = xa_air_rt_add_tramp_lbls(al_nth(4, Maps)),
    Vis = xa_air_rt_raw_worklist_indexed(
        xa_air_rt_w1d_zc_test_roots(),
        #{},
        al_nth(1, Maps),
        al_nth(0, Maps),
        Td,
        xa_air_rt_bclo_table(),
        nil
    ),
    Dr = xa_air_rt_split_mod_items(xa_air_rt_raw_filter_forms(Forms, Vis, nil), nil, nil),
    Fns0 = xa_air_l_fix_effects_opts(xa_air_rt_lower_routines(al_cdr(Dr), Td, al_nth(2, Maps)), true),
    Fns1 = case al_truthy(DropStubsP) of
        true -> xa_air_rt_w1d_zc_filter_stubs(Fns0, nil);
        false -> Fns0
    end,
    Lmod0 = xa_air_mk_mod("xa_rt_zc_test", xa_air_rt_raw_live_data(al_car(Dr), Vis, nil), Fns1, ["privileged"]),
    Lmodr = case al_truthy(O2P) of
        true -> xa_air_opt_l_mod(Lmod0);
        false -> xa_air_ok(Lmod0)
    end,
    Lmod = case al_truthy(xa_air_err_p(Lmodr)) of
        true -> error(("zc-cli opt: " ++ al_str(al_cdr(Lmodr))));
        false -> al_cdr(Lmodr)
    end,
    Cmod0 = case al_truthy(O2P) of
        true -> xa_cmod_set_o2(xa_cmod_new(), [true, nil, nil, nil]);
        false -> xa_cmod_new()
    end,
    [Td, O2P, OutPath, Lmod, Lmap, xa_air_preintern_data_loop(xa_air_mod_data(Lmod), Cmod0)].

%% Compiler CLI entry (`--call xa-air-rt-w1d-zc-emit-test-obj-cli -- <target> <-O1|-O2> <out.o>`) for runtime tests.
% !caps: (!io !fs-rw)
xa_air_rt_w1d_zc_emit_test_obj_cli() ->
    Pr = xa_air_rt_w1d_zc_prep(nil),
    Td = al_nth(0, Pr),
    O2P = al_nth(1, Pr),
    OutPath = al_nth(2, Pr),
    Lmod = al_nth(3, Pr),
    Lmap = al_nth(4, Pr),
    Cmod1 = al_nth(5, Pr),
    case al_truthy(xa_tgt_x64_p(Td)) of
        true ->
            Cr = xa_be_x64_compile_mod_full_opts(Lmod, Lmap, Cmod1, (not al_truthy(O2P)), true, true, true),
            _Chk = case al_truthy(xa_air_err_p(Cr)) of
                true -> error(("zc-emit-x64: " ++ al_str(al_cdr(Cr))));
                false -> true
            end,
            Hw = xa_append_fast(
                xa_rt_aead_x64_ir(),
                xa_append_fast(
                    lists:reverse(xa_air_m4b_tramp_shani_only_ir(nil)),
                    lists:reverse(xa_rt_x64_detect_sse41_onto(nil))
                )
            ),
            Code = xa_norm_insts(xa_append_fast(Hw, xa_obj_flatten_irs_rev(al_car(al_cdr(Cr)), nil))),
            Rtd = lists:reverse(xa_asm(
    xa_rt_data_q(
        "rt_has_sse41",
        0,
        xa_rt_data_q("rt_has_sha_ni", 0, xa_rt_data_q("rt_cli_envp", 0, nil))
    ),
    align16(),
    label("m4b_shani_shuf"),
    xa_rt_act_emit_u32s_onto([66051, 67438087, 134810123, 202182159]),
    align16(),
    label("m4b_shani_k32"),
    xa_rt_act_emit_u32s_onto(xa_rt_act_sha_k_list()),
    align8()
)),
            Dat = xa_norm_insts(xa_append_fast(Rtd, xa_build_user_data(al_car(al_cdr(al_cdr(Cr)))))),
            Gdefs = ["rt_x64_detect_sha_ni" | al_cons("rt_has_sha_ni", xa_air_rt_w1d_zc_test_roots())],
            Defs = xa_obj_x64_collect_defs(Dat, xa_obj_x64_collect_defs(Code, #{})),
            xa_obj_write_file(
                OutPath,
                xa_obj_elf_emit(
                    xa_emit_x64_obj_bundle(
                        Code,
                        Dat,
                        0,
                        Gdefs,
                        xa_obj_x64_collect_exts(Code, Defs, #{}, nil),
                        [al_cons(target, Td)]
                    )
                )
            );
        false ->
            Cr_1 = xa_be_a64_compile_mod_full_opts(Lmod, Lmap, Cmod1, (not al_truthy(O2P)), true, true, true),
            _Chk_1 = case al_truthy(xa_air_err_p(Cr_1)) of
                true -> error(("zc-emit-a64: " ++ al_str(al_cdr(Cr_1))));
                false -> true
            end,
            Code_1 = xa_append_fast(
                xa_be_a64_tramp_sb_raw_ir(nil, true, nil, nil),
                xa_obj_flatten_irs_rev(al_car(al_cdr(Cr_1)), nil)
            ),
            Udata = xa_be_a64_x86data_to_a64_loop(xa_build_user_data(al_car(al_cdr(al_cdr(Cr_1)))), nil),
            Refs = xa_obj_a64_collect_ref_lbls(Udata, xa_obj_a64_collect_ref_lbls(Code_1, #{})),
            Dat_1 = xa_append_fast(
                xa_obj_a64_shake_rt_data_loop(xa_be_a64_rt_data_globals_base_tgt(Td, nil), Refs, nil, nil, nil, nil),
                Udata
            ),
            Bundle = xa_be_a64_emit_obj_bundle(
                Code_1,
                Dat_1,
                0,
                al_cons("rt_has_sha_ni", xa_air_rt_w1d_zc_test_roots()),
                nil,
                Td,
                [al_cons('lib-p', true)]
            ),
            xa_obj_write_file(
                OutPath,
                case al_truthy(xa_tgt_apple_p(Td)) of
                    true -> xa_obj_macho_emit(Bundle);
                    false -> xa_obj_elf_emit(Bundle)
                end
            )
    end,
    0.

%% Compiler CLI entry (`--call xa-air-rt-w1d-zc-dump-mir-cli -- <target> <-O1|-O2> <out.airdump>`) for `--ct-rt`.
% !caps: (!io !fs-rw !try)
xa_air_rt_w1d_zc_dump_mir_cli() ->
    Pr = xa_air_rt_w1d_zc_prep(true),
    Td = al_nth(0, Pr),
    O2P = al_nth(1, Pr),
    OutPath = al_nth(2, Pr),
    Lmod = al_nth(3, Pr),
    Lmap = al_nth(4, Pr),
    Cmod1 = al_nth(5, Pr),
    Vres = xa_air_verify_mod_opts(Lmod, true),
    _Vchk = case al_null(al_nth(0, Vres)) of
        true -> error(("zc-dump verify: " ++ al_str(al_nth(1, Vres))));
        false -> true
    end,
    Dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(Lmod), #{}),
    Lfuncs = xa_air_mod_funcs(Lmod),
    X64P = xa_tgt_x64_p(Td),
    Root = case al_truthy(X64P) of
        true -> xa_be_x64_mir_dump_root();
        false -> xa_be_a64_mir_dump_root()
    end,
    Mstr = case al_truthy(X64P) of
        true -> case al_truthy(O2P) of
            true -> "\"rt-zc-o2\"";
            false -> "\"rt-zc-o1\""
        end;
        false -> case al_truthy(O2P) of
            true -> "\"rt-zc-a64-o2\"";
            false -> "\"rt-zc-a64-o1\""
        end
    end,
    Smir = case al_truthy(X64P) of
        true -> xa_dump_air_mir_fns_loop(Lfuncs, Lmap, Dm, Cmod1, nil, nil, ["(\n"]);
        false -> xa_dump_air_a64_fns_loop(Lfuncs, Lmap, Dm, Cmod1, xa_air_ra_target_a64(), #{}, nil, ["(\n"])
    end,
    xa_dump_air_a64_write(
        OutPath,
        [xa_cat5("(", Root, " ", Mstr, "\nnil\n"), xa_air_print_mod(Lmod), "\n", Smir, ")\n"]
    ),
    0.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.


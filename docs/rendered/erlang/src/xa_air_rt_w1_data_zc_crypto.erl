% [Alien pure view (erlang) | 39 fns, 0 structs | 3 effectful]
-module(alien_mod).
-export([xa_air_rt_w1d_aead_apple_stubs/0, xa_air_rt_w1d_zc_crypto_routines/0, xa_air_rt_w1d_zc_crypto_routines_lazy/0, xa_air_rt_w1d_zc_emit_test_obj_cli/0, xa_air_rt_w1d_zc_dump_mir_cli/0]).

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
                [['$x7', p, n, max_n, req_nonnull]],
                '->',
                [i64],
                [attrs, noguard, 'no-tc'],
                ['$x14', ['or', ['<', n, 0], ['>', n, max_n]], 1],
                [
                    impl,
                    [
                        aarch64,
                        [
                            '$x9',
                            [pn, ['and', p, 72057594037927935]],
                            ['$x14', ['and', ['==', pn, 0], ['or', ['!=', req_nonnull, 0], ['>', n, 0]]], 1],
                            [
                                '$x14',
                                ['and', ['>', n, 0], ['or', ['u<', ['+', pn, n], pn], ['u>', ['+', pn, n], 72057594037927935]]],
                                1
                            ]
                        ]
                    ],
                    [
                        portable,
                        ['$x14', ['and', ['==', p, 0], ['or', ['!=', req_nonnull, 0], ['>', n, 0]]], 1],
                        ['$x14', ['and', ['>', n, 0], ['u<', ['+', p, n], p]], 1]
                    ]
                ],
                [ret, 0]
            ],
            [
                routine,
                "rt_zc_overlaps",
                [['$x7', a, alen, b, blen]],
                '->',
                [i64],
                [attrs, noguard, 'no-tc'],
                [
                    impl,
                    [
                        aarch64,
                        [
                            '$x9',
                            [an, ['and', a, 72057594037927935], bn, ['and', b, 72057594037927935]],
                            [
                                '$x14',
                                ['and', ['>', alen, 0], ['>', blen, 0], ['u<', an, ['+', bn, blen]], ['u<', bn, ['+', an, alen]]],
                                1
                            ]
                        ]
                    ],
                    [
                        portable,
                        [
                            '$x14',
                            ['and', ['>', alen, 0], ['>', blen, 0], ['u<', a, ['+', b, blen]], ['u<', b, ['+', a, alen]]],
                            1
                        ]
                    ]
                ],
                [ret, 0]
            ],
            [
                routine,
                "rt_zc_partial_overlaps",
                [['$x7', a, alen, b, blen]],
                '->',
                [i64],
                [attrs, noguard, 'no-tc'],
                [
                    impl,
                    [
                        aarch64,
                        [
                            '$x9',
                            [an, ['and', a, 72057594037927935], bn, ['and', b, 72057594037927935]],
                            [
                                '$x14',
                                [
                                    'and',
                                    ['!=', an, bn],
                                    ['>', alen, 0],
                                    ['>', blen, 0],
                                    ['u<', an, ['+', bn, blen]],
                                    ['u<', bn, ['+', an, alen]]
                                ],
                                1
                            ]
                        ]
                    ],
                    [
                        portable,
                        [
                            '$x14',
                            [
                                'and',
                                ['!=', a, b],
                                ['>', alen, 0],
                                ['>', blen, 0],
                                ['u<', a, ['+', b, blen]],
                                ['u<', b, ['+', a, alen]]
                            ],
                            1
                        ]
                    ]
                ],
                [ret, 0]
            ],
            [
                routine,
                "rt_zc_zero_bytes",
                [['$x7', p, n]],
                '->',
                nil,
                [attrs, noguard, 'no-tc', noinline],
                ['if', ['<=', n, 0], [ret]],
                [impl, [aarch64, ['$x13', ['and', p, 72057594037927935], [ret]]], [portable, ['$x13', p, [ret]]]],
                [
                    '$x9',
                    [i, 0],
                    [
                        while,
                        ['and', ['<', i, n], ['!=', ['and', ['+', p, i], 7], 0]],
                        ['store-rel', i8, ['i64->ptr', ['+', p, i]], 0, [trunc, i8, 0]],
                        ['$x23', i, 1]
                    ],
                    [while, ['<=', ['+', i, 8], n], ['store-rel', i64, ['i64->ptr', ['+', p, i]], 0, 0], ['$x23', i, 8]],
                    [
                        while,
                        ['<', i, n],
                        ['store-rel', i8, ['i64->ptr', ['+', p, i]], 0, [trunc, i8, 0]],
                        ['$x23', i, 1]
                    ]
                ],
                [fence]
            ]
        ],
        [xa_air_rt_w1d_zc_aead_check_one(nil), xa_air_rt_w1d_zc_aead_check_one(true)]
    ).

%% Build `rt_zc_aes_gcm_open_k` (`nc = nil`) or `rt_zc_aes_gcm_open_noclobb_k` (`nc = t`) from one AST template.
% local
xa_air_rt_w1d_zc_gcm_open_k_one(Nm, Nc) ->
    [
        routine,
        Nm,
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
                [
                    store,
                    i64,
                    ctx,
                    64,
                    case al_truthy(Nc) of
                        true -> 2;
                        false -> 1
                    end
                ],
                [store, i64, ctx, 72, fl],
                [store, i64, ctx, 80, 12],
                [store, i64, ctx, 88, 0],
                [store, i64, ctx, 96, 0],
                [store, i64, ctx, 104, 0],
                [
                    'if',
                    ['!=', ['and', fl, 2], 0],
                    case al_truthy(Nc) of
                        true ->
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
                                [ret, [select, ['==', ok, 1], slen, -2]]
                            ];
                        false ->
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
                            ]
                    end,
                    [ret, [select, ['==', [call, "rt_w1d_aes_gcm_sw", ctx, nr], 1], slen, -2]]
                ]
            ]
        ]
    ].

%% Build `rt_zc_chacha20_poly1305_open_ctx` (`nc = nil`) or `rt_zc_chacha20_poly1305_open_noclobb_ctx` (`nc = t`).
% local
xa_air_rt_w1d_zc_cc_open_one(Nm, Nc) ->
    [
        routine,
        Nm,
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
                    case al_truthy(Nc) of
                        true ->
                            [
                                progn,
                                [store, i64, ctx, 80, fl],
                                [ret, [select, ['==', [call, "rt_zc_cc_aead_hw", ctx, 1], 1], slen, -2]]
                            ];
                        false ->
                            [
                                progn,
                                [store, i64, ctx, 80, fl],
                                ['if', ['==', [call, "rt_zc_cc_aead_hw", ctx, 1], 1], [ret, slen]],
                                ['if', ['>', slen, 0], ['call-void', "rt_zc_zero_bytes", dp, slen]],
                                [ret, -2]
                            ]
                    end
                ],
                [
                    'let',
                    [
                        [
                            rc,
                            i64,
                            [
                                call,
                                "rt_zc_cc_open_sw_inner",
                                ctx,
                                slen,
                                dp,
                                case al_truthy(Nc) of
                                    true -> 1;
                                    false -> 0
                                end
                            ]
                        ]
                    ],
                    ['call-void', "rt_w1d_aes_scrub_stack"],
                    [ret, rc]
                ]
            ]
        ]
    ].

%% Build a 1-arg `((args ptr)) -> (i64)` tailcall wrapper `(tailcall tgt args a b)`.
% local
xa_air_rt_w1d_zc_tc_args(Nm, Tgt, A, B) ->
    [routine, Nm, [[args, ptr]], '->', [i64], [attrs, noguard, 'no-tc'], [tailcall, Tgt, args, A, B]].

%% Build a 1-arg `((ctxp i64)) -> (i64)` wipe wrapper `(tailcall "rt_zc_ctx_wipe_k" ctxp csz)`.
% local
xa_air_rt_w1d_zc_tc_wipe(Nm, Csz) ->
    [
        routine,
        Nm,
        [[ctxp, i64]],
        '->',
        [i64],
        [attrs, noguard, 'no-tc'],
        [tailcall, "rt_zc_ctx_wipe_k", ctxp, Csz]
    ].

%% Build a 6-arg one-shot AES-128/256-ECB block wrapper enforcing `klen == want_klen` with zero TC arg spills.
% local
xa_air_rt_w1d_zc_ecb_blk_one(Nm, WantKlen) ->
    [
        routine,
        Nm,
        [[kp, i64], [klen, i64], [ip, i64], [ilen, i64], [op, i64], [ocap, i64]],
        '->',
        [i64],
        [attrs, noguard, 'no-tc'],
        ['if', ['!=', klen, WantKlen], [ret, -1]],
        [tailcall, "rt_zc_aes_ecb_block_k", kp, WantKlen, ip, ilen, op, ocap]
    ].

%% Borrowed-buffer zero-copy AES-128/256-GCM, ChaCha20-Poly1305, SHA-256, HMAC-SHA256, and one-shot AES-ECB kernels.
% local
xa_air_rt_w1d_zc_kernels() ->
    xa_append_fast([
        [
            routine,
            "rt_zc_aes_gcm_seal_k",
            [[args, ptr], ['$x7', klen, nr]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[ctx, ptr, [alloca, 112]]],
                ['$x14', ['!=', [call, "rt_zc_aead_check_seal", args, klen, ctx], 0], -1],
                [
                    '$x9',
                    [slen, [load, i64, ctx, 40]],
                    ['$x3', ctx, 64, 0, 80, 12, 88, 0, 96, 0, 104, 0],
                    [ret, [select, ['==', [call, "rt_w1d_aes_gcm_dispatch", ctx, nr], 1], slen, -1]]
                ]
            ]
        ],
        xa_air_rt_w1d_zc_gcm_open_k_one("rt_zc_aes_gcm_open_k", nil),
        xa_air_rt_w1d_zc_gcm_open_k_one("rt_zc_aes_gcm_open_noclobb_k", true),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes128_gcm_seal_ctx", "rt_zc_aes_gcm_seal_k", 16, 10),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes128_gcm_open_ctx", "rt_zc_aes_gcm_open_k", 16, 10),
        xa_air_rt_w1d_zc_tc_args(
            "rt_zc_aes128_gcm_open_noclobb_ctx",
            "rt_zc_aes_gcm_open_noclobb_k",
            16,
            10
        ),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes256_gcm_seal_ctx", "rt_zc_aes_gcm_seal_k", 32, 14),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes256_gcm_open_ctx", "rt_zc_aes_gcm_open_k", 32, 14),
        xa_air_rt_w1d_zc_tc_args(
            "rt_zc_aes256_gcm_open_noclobb_ctx",
            "rt_zc_aes_gcm_open_noclobb_k",
            32,
            14
        ),
        [
            routine,
            "rt_zc_cc_aead_hw",
            [[ctx, ptr], [isdec, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['$x3', ctx, 64, isdec, 72, 0],
            [
                '$x9',
                [fl, [load, i64, ctx, 80], ilen, [load, i64, ctx, 40], rc, -1],
                [
                    '$x15',
                    ['and', ['!=', ['and', fl, 16], 0], ['>', ilen, 512]],
                    rc,
                    [call, "rt_aead_chacha20_avx512", ['ptr->i64', ctx]]
                ],
                ['$x15', ['<', rc, 0], rc, [call, "rt_aead_chacha20_avx2", ['ptr->i64', ctx]]],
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
                    ['$x2', kp, [load, i64, ctx, 0], np, [load, i64, ctx, 8], dp, [load, i64, ctx, 48]]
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
            [[ctx, ptr], ['$x7', slen, dp, nc]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc', noinline],
            [
                'let',
                [
                    [otk, ptr, [alloca, 64]],
                    [ctag, ptr, [alloca, 16]],
                    ['$x2', kp, [load, i64, ctx, 0], np, [load, i64, ctx, 8], sp, [load, i64, ctx, 32]]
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
                    '$x8',
                    [
                        ok,
                        [call, "rt_w1d_aead_tag_eq", ['ptr->i64', ctag], [load, i64, ctx, 56]],
                        mode,
                        ['$x12', nc, ['-', 1, [shl, ok, 1]], ['-', 0, ok]]
                    ],
                    ['call-void', "rt_w1d_aead_zero_buf", ctag, 16],
                    ['if', ['>', slen, 0], ['call-void', "rt_w1d_chacha20_xor_open_sw", kp, np, sp, slen, dp, mode]],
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
                ['$x14', ['!=', [call, "rt_zc_aead_check_seal", args, 32, ctx], 0], -1],
                [
                    '$x9',
                    [slen, [load, i64, ctx, 40], fl, [call, "rt_w1d_aead_hw_flags"]],
                    [
                        '$x11',
                        ['!=', ['and', fl, 68], 0],
                        [store, i64, ctx, 80, fl],
                        [ret, [select, ['==', [call, "rt_zc_cc_aead_hw", ctx, 0], 1], slen, -1]]
                    ],
                    [
                        '$x9',
                        [rc, [call, "rt_zc_cc_seal_sw_inner", ctx, slen]],
                        ['call-void', "rt_w1d_aes_scrub_stack"],
                        [ret, rc]
                    ]
                ]
            ]
        ],
        xa_air_rt_w1d_zc_cc_open_one("rt_zc_chacha20_poly1305_open_ctx", nil),
        xa_air_rt_w1d_zc_cc_open_one("rt_zc_chacha20_poly1305_open_noclobb_ctx", true),
        [
            routine,
            "rt_zc_sha256_raw",
            [['$x7', mp, mlen, op, ocap]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x14',
                [
                    'or',
                    ['!=', [call, "rt_zc_span_bad", mp, mlen, 1073741824, 0], 0],
                    ['!=', [call, "rt_zc_span_bad", op, ocap, 1073741824, 1], 0],
                    ['<', ocap, 32],
                    ['!=', [call, "rt_zc_partial_overlaps", op, 32, mp, mlen], 0]
                ],
                -1
            ],
            ['call-void', "rt_sha256_raw", mp, mlen, op],
            [ret, 32]
        ],
        [
            routine,
            "rt_zc_hmac_sha256_raw",
            [['$x7', kp, klen, mp, mlen, op, ocap]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x14',
                [
                    'or',
                    ['!=', [call, "rt_zc_span_bad", kp, klen, 1073741824, 0], 0],
                    ['!=', [call, "rt_zc_span_bad", mp, mlen, 1073741824, 0], 0],
                    ['!=', [call, "rt_zc_span_bad", op, ocap, 1073741824, 1], 0],
                    ['<', ocap, 32],
                    ['!=', [call, "rt_zc_partial_overlaps", op, 32, mp, mlen], 0],
                    ['!=', [call, "rt_zc_overlaps", op, 32, kp, klen], 0]
                ],
                -1
            ],
            ['call-void', "rt_hmac_sha256_raw", kp, klen, mp, mlen, op],
            [ret, 32]
        ],
        [
            routine,
            "rt_zc_hmac_sha256_trunc_raw",
            [['$x7', kp, klen, mp, mlen, op, olen]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x14',
                [
                    'or',
                    ['!=', [call, "rt_zc_span_bad", kp, klen, 1073741824, 0], 0],
                    ['!=', [call, "rt_zc_span_bad", mp, mlen, 1073741824, 0], 0],
                    ['<', olen, 1],
                    ['>', olen, 32],
                    ['!=', [call, "rt_zc_span_bad", op, olen, 32, 1], 0],
                    ['!=', [call, "rt_zc_partial_overlaps", op, olen, mp, mlen], 0],
                    ['!=', [call, "rt_zc_overlaps", op, olen, kp, klen], 0]
                ],
                -1
            ],
            [
                'if',
                ['==', olen, 32],
                ['call-void', "rt_hmac_sha256_raw", kp, klen, mp, mlen, op],
                [
                    'let',
                    [[tmp, ptr, [alloca, 32]], [i, i64, 0]],
                    ['call-void', "rt_hmac_sha256_raw", kp, klen, mp, mlen, ['ptr->i64', tmp]],
                    [
                        while,
                        ['<', i, olen],
                        [store, i8, ['i64->ptr', ['+', op, i]], 0, [load, i8, tmp, ['and', i, 31]]],
                        ['$x23', i, 1]
                    ],
                    ['store-rel', i64, tmp, 0, 0],
                    ['store-rel', i64, tmp, 8, 0],
                    ['store-rel', i64, tmp, 16, 0],
                    ['store-rel', i64, tmp, 24, 0],
                    [fence]
                ]
            ],
            ['if', ['==', [call, "rt_w1d_sha256_hw_flag"], 0], ['call-void', "rt_w1d_aes_scrub_stack"]],
            [ret, olen]
        ],
        [
            routine,
            "rt_zc_aes_ecb_block_k",
            [['$x7', kp, klen, ip, ilen, op, ocap]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x14',
                [
                    'or',
                    ['!=', ilen, 16],
                    ['<', ocap, 16],
                    ['>', ocap, 1073741824],
                    ['!=', [call, "rt_zc_span_bad", kp, klen, 32, 1], 0],
                    ['!=', [call, "rt_zc_span_bad", ip, 16, 16, 1], 0],
                    ['!=', [call, "rt_zc_span_bad", op, ocap, 1073741824, 1], 0],
                    ['!=', [call, "rt_zc_partial_overlaps", op, 16, ip, 16], 0],
                    ['!=', [call, "rt_zc_overlaps", op, 16, kp, klen], 0]
                ],
                -1
            ],
            [
                '$x9',
                [fl, [call, "rt_w1d_aead_hw_flags"]],
                [
                    '$x12',
                    ['and', fl, 2],
                    [
                        'let',
                        [[ectx, ptr, [alloca, 40]]],
                        ['$x3', ectx, 0, kp, 8, ip, 16, op, 24, 0, 32, 0],
                        [
                            'if',
                            ['==', klen, 16],
                            [call, "rt_aead_aes128_ecb_hw", ['ptr->i64', ectx]],
                            [call, "rt_aead_aes256_ecb_hw", ['ptr->i64', ectx]]
                        ],
                        [ret, 16]
                    ]
                ],
                [
                    'let',
                    [[rk, ptr, [alloca, 240]]],
                    [
                        'if',
                        ['==', klen, 16],
                        ['call-void', "rt_w1d_aes128_expand_sw", kp, rk],
                        ['call-void', "rt_w1d_aes256_expand_sw", kp, rk]
                    ],
                    ['call-void', "rt_w1d_aes_enc_sw", rk, ['if', ['==', klen, 16], 10, 14], ip, op],
                    ['call-void', "rt_w1d_aead_zero_buf", rk, 240],
                    ['call-void', "rt_w1d_aes_scrub_stack"],
                    [ret, 16]
                ]
            ]
        ]
    ], [
        xa_air_rt_w1d_zc_ecb_blk_one("rt_zc_aes128_ecb_block_raw", 16),
        xa_air_rt_w1d_zc_ecb_blk_one("rt_zc_aes256_ecb_block_raw", 32)
    ]).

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
            [['$x7', kp, np, ctr, outp, fl]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                '$x12',
                ['and', fl, 102],
                [
                    'let',
                    [[ctx, ptr, [alloca, 40]]],
                    ['$x3', ctx, 0, kp, 8, np, 16, ctr, 24, outp, 32, fl],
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
            ['$x14', ['==', ['ptr->i64', args], 0], -1],
            [
                '$x8',
                [
                    kp,
                    [load, i64, args, 0],
                    klen,
                    [load, i64, args, 8],
                    ctr,
                    [load, i64, args, 16],
                    np,
                    [load, i64, args, 24],
                    nlen,
                    [load, i64, args, 32],
                    op,
                    [load, i64, args, 40],
                    ocap,
                    [load, i64, args, 48]
                ],
                [
                    '$x14',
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
                    -1
                ],
                [
                    '$x9',
                    [fl, [call, "rt_w1d_aead_hw_flags"]],
                    [
                        '$x12',
                        ['and', fl, 102],
                        [
                            'let',
                            [[ctx, ptr, [alloca, 40]]],
                            ['$x3', ctx, 0, kp, 8, np, 16, ctr, 24, op, 32, fl],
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
            [['$x7', kp, klen, sp, slen, mp, mcap]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x14',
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
                -1
            ],
            [
                'let*',
                [
                    [ctr, i64, [zext, i64, [load, i32, ['i64->ptr', sp], 0]]],
                    [blk, ptr, [alloca, 64]],
                    [fl, i64, [call, "rt_w1d_aead_hw_flags"]]
                ],
                [
                    '$x12',
                    ['and', fl, 102],
                    [
                        'let',
                        [[ctx, ptr, [alloca, 40]]],
                        ['$x3', ctx, 0, kp, 8, ['+', sp, 4], 16, ctr, 24, ['ptr->i64', blk], 32, fl],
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
            ['$x14', ['==', ['ptr->i64', args], 0], -1],
            [
                '$x8',
                [
                    kp,
                    [load, i64, args, 0],
                    klen,
                    [load, i64, args, 8],
                    ctr,
                    [load, i64, args, 16],
                    np,
                    [load, i64, args, 24],
                    nlen,
                    [load, i64, args, 32],
                    sp,
                    [load, i64, args, 40],
                    slen,
                    [load, i64, args, 48],
                    dp,
                    [load, i64, args, 56],
                    dcap,
                    [load, i64, args, 64]
                ],
                [
                    '$x14',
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
                    -1
                ],
                ['$x14', ['==', slen, 0], 0],
                ['$x14', ['>', ['+', ctr, ['+', [shr, ['-', slen, 1], 6], 1]], 4294967296], -1],
                [
                    '$x14',
                    [
                        'or',
                        ['!=', [call, "rt_zc_partial_overlaps", dp, slen, sp, slen], 0],
                        ['!=', [call, "rt_zc_overlaps", dp, slen, kp, 32], 0],
                        ['!=', [call, "rt_zc_overlaps", dp, slen, np, 12], 0]
                    ],
                    -1
                ],
                [
                    '$x9',
                    [fl, [call, "rt_w1d_aead_hw_flags"]],
                    [
                        '$x12',
                        ['and', fl, 102],
                        [
                            'let',
                            [[ctx, ptr, [alloca, 56]]],
                            ['$x3', ctx, 0, kp, 8, np, 16, ctr, 24, sp, 32, slen, 40, dp, 48, fl],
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

%% Boxed `!ffi` fallback helpers and all 11 one-shot zero-copy wrappers (Tier-1 sandbox enforcement + Wasm32 [4096, top] bounds).
% local
xa_air_rt_w1d_zc_ffi_wrappers() ->
    xa_append_fast(
        [
            [
                routine,
                "rt_ffi_zc_wasm_span_ok",
                [['$x7', p, n]],
                i64,
                [
                    impl,
                    [
                        wasm32,
                        ['$x14', ['or', ['<', n, 0], ['>', n, 1073741824]], 0],
                        [
                            '$x9',
                            [top, [shl, [call, "rt_wasm_memory_size"], 16]],
                            [
                                '$x14',
                                ['==', n, 0],
                                ['if', ['or', ['==', p, 0], ['and', ['u>=', p, 4096], ['u<=', p, top]]], 1, 0]
                            ],
                            ['$x14', ['or', ['u<', p, 4096], ['u>', p, top], ['u>', n, ['-', top, p]]], 0],
                            [ret, 1]
                        ]
                    ],
                    [portable, [ret, 1]]
                ]
            ],
            [
                routine,
                "rt_ffi_zc_pack2",
                [['$x7', args, off], [pv, val], [nv, val]],
                i64,
                [
                    'let*',
                    [
                        ['$x2', p, [call, "rt_ffi_val_to_u64", pv], n, [call, "rt_ffi_val_to_i64", nv]],
                        [ap, ptr, ['i64->ptr', args]]
                    ],
                    ['$x3', ap, off, p, ['+', off, 8], n],
                    [tailcall, "rt_ffi_zc_wasm_span_ok", p, n]
                ]
            ],
            [
                routine,
                "rt_ffi_zc_sha256",
                [[mp, val], [ml, val], [op, val], [oc, val]],
                val,
                ['$x16', ['==', ['tc-load', sandbox], 2], "rt_ffi_sb_cap_val"],
                [
                    '$x8',
                    [
                        m,
                        [call, "rt_ffi_val_to_u64", mp],
                        mn,
                        [call, "rt_ffi_val_to_i64", ml],
                        o,
                        [call, "rt_ffi_val_to_u64", op],
                        on,
                        [call, "rt_ffi_val_to_i64", oc]
                    ],
                    [
                        impl,
                        [
                            wasm32,
                            [
                                '$x14',
                                [
                                    'or',
                                    ['==', [call, "rt_ffi_zc_wasm_span_ok", m, mn], 0],
                                    ['==', [call, "rt_ffi_zc_wasm_span_ok", o, on], 0]
                                ],
                                ['fix-word', [shl, -1, 3]]
                            ]
                        ],
                        [portable, [progn]]
                    ],
                    [ret, ['fix-word', [shl, [call, "rt_zc_sha256_raw", m, mn, o, on], 3]]]
                ]
            ]
        ],
        [
            xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_hmac_sha256", "rt_zc_hmac_sha256_raw"),
            xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_chacha20_hp_mask", "rt_zc_chacha20_hp_mask_raw"),
            [
                routine,
                "rt_ffi_zc_chacha20_block",
                [[kp, val], [kl, val], [ctrv, val], [np, val], [nl, val], [op, val], [oc, val]],
                val,
                ['$x16', ['==', ['tc-load', sandbox], 2], "rt_ffi_sb_cap_val"],
                [
                    '$x8',
                    [args, ['ptr->i64', [alloca, 56]], ctr, [call, "rt_ffi_val_to_i64", ctrv]],
                    [store, i64, ['i64->ptr', args], 16, ctr],
                    [
                        '$x14',
                        [
                            'or',
                            ['==', [call, "rt_ffi_zc_pack2", args, 0, kp, kl], 0],
                            ['==', [call, "rt_ffi_zc_pack2", args, 24, np, nl], 0],
                            ['==', [call, "rt_ffi_zc_pack2", args, 40, op, oc], 0]
                        ],
                        ['fix-word', [shl, -1, 3]]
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
                val,
                ['$x16', ['==', ['tc-load', sandbox], 2], "rt_ffi_sb_cap_val"],
                [
                    '$x8',
                    [args, ['ptr->i64', [alloca, 72]], ctr, [call, "rt_ffi_val_to_i64", ctrv]],
                    [store, i64, ['i64->ptr', args], 16, ctr],
                    [
                        '$x14',
                        [
                            'or',
                            ['==', [call, "rt_ffi_zc_pack2", args, 0, kp, kl], 0],
                            ['==', [call, "rt_ffi_zc_pack2", args, 24, np, nl], 0],
                            ['==', [call, "rt_ffi_zc_pack2", args, 40, sp, sl], 0],
                            ['==', [call, "rt_ffi_zc_pack2", args, 56, dp, dc], 0]
                        ],
                        ['fix-word', [shl, -1, 3]]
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
                [routine, "rt_ffi_zc_aes128_gcm_open_noclobb"],
                "rt_zc_aes128_gcm_open_noclobb_ctx",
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
                [routine, "rt_ffi_zc_aes256_gcm_open_noclobb"],
                "rt_zc_aes256_gcm_open_noclobb_ctx",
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
            ),
            xa_air_rt_w1d_zc_ffi_aead_one(
                [routine, "rt_ffi_zc_chacha20_poly1305_open_noclobb"],
                "rt_zc_chacha20_poly1305_open_noclobb_ctx",
                true
            )
        ]
    ).

%% Pre-expanded caller-owned AES-128 & AES-256 ECB context kernels (zero heap alloc, zero locks, zero TC).
%% Header layout [0..63]: magic=0x414C4E4354583130 (+0), alg_id (+8: 1=ECB128,2=ECB256,3=GCM128,4=GCM256),
%% hw_flags (+16), mode_tag (+24: 1=HW, 2=SW), reserved (+32..63); expanded schedule starts at +64.
% local
xa_air_rt_w1d_zc_ecb_ctx_kernels() ->
    xa_std_parse_lisp("(routine \"rt_zc_aes_ecb_ctx_init_k\" (($x7 ctxp kp klen want_klen alg ctx_sz)) -> (i64) (attrs noguard no-tc) ($x14 (or (!= klen want_klen) (!= (and ctxp 7) 0) (!= (call \"rt_zc_span_bad\" ctxp ctx_sz ctx_sz 1) 0) (!= (call \"rt_zc_span_bad\" kp klen 32 1) 0) (!= (call \"rt_zc_overlaps\" ctxp ctx_sz kp klen) 0)) -1) (call-void \"rt_zc_zero_bytes\" ctxp ctx_sz) (let ((fl i64 (call \"rt_w1d_aead_hw_flags\")) (cp ptr (i64->ptr ctxp)) (mode_tag i64 2)) ($x12 (and fl 2) (let ((ectx ptr (alloca 40))) ($x3 ectx 0 kp 8 0 16 0 24 ctxp 32 3) (if (== alg 1) (call \"rt_aead_aes128_ecb_hw\" (ptr->i64 ectx)) (call \"rt_aead_aes256_ecb_hw\" (ptr->i64 ectx))) (set! mode_tag 1)) (progn (if (== alg 1) (call-void \"rt_w1d_aes128_expand_sw\" kp (ptr+ cp 64)) (call-void \"rt_w1d_aes256_expand_sw\" kp (ptr+ cp 64))) (call-void \"rt_w1d_aes_scrub_stack\"))) ($x3 cp 8 alg 16 fl 24 mode_tag) (store-rel i64 cp 0 4705288259029381424) (fence) (ret 0))) (routine \"rt_zc_aes_ecb_ctx_enc_k\" (($x7 ctxp ip ilen op ocap mode)) -> (i64) (attrs noguard no-tc) ($x8 (alg (shr mode 8) want_out (and mode 255) ctx_sz (if (== alg 1) 256 320) tbi -1) (impl (aarch64 (set! tbi 72057594037927935)) (portable (progn))) ($x9 (cn (and ctxp tbi) in (and ip tbi) on (and op tbi)) ($x14 (or (!= ilen 16) (< ocap want_out) (> ocap 1073741824) (== cn 0) (!= (and cn 7) 0) (== in 0) (== on 0) (u< (+ in 16) in) (u> (+ in 16) tbi) (u< (+ on ocap) on) (u> (+ on ocap) tbi) (u< (+ cn ctx_sz) cn) (u> (+ cn ctx_sz) tbi) (and (!= on in) (u< on (+ in 16)) (u< in (+ on want_out))) (and (u< on (+ cn ctx_sz)) (u< cn (+ on want_out)))) -1)) (let* (($x2 f0 (load-acq i64 (i64->ptr (val->i64 (data \"rt_d_aead_hw_flags\"))) 0) fl ($x12 f0 f0 (call \"rt_w1d_aead_hw_flags\"))) (cp ptr (i64->ptr ctxp)) (want_mode i64 ($x12 (and fl 2) 1 2))) ($x14 (or (!= (load i64 cp 0) 4705288259029381424) (!= (load i64 cp 8) alg) (!= (load i64 cp 16) fl) (!= (load i64 cp 24) want_mode)) -1) ($x12 (and fl 2) (let ((ectx ptr (alloca 40))) ($x3 ectx 0 0 8 ip 16 op 24 ctxp 32 (if (== want_out 5) 6 2)) (if (== alg 1) (call \"rt_aead_aes128_ecb_hw\" (ptr->i64 ectx)) (call \"rt_aead_aes256_ecb_hw\" (ptr->i64 ectx))) (ret want_out))) (if (== want_out 16) (progn (call-void \"rt_w1d_aes_enc_sw\" (ptr+ cp 64) (if (== alg 1) 10 14) ip op) (call-void \"rt_w1d_aes_scrub_stack\") (ret 16)) (let ((tmp ptr (alloca 16))) (call-void \"rt_w1d_aes_enc_sw\" (ptr+ cp 64) (if (== alg 1) 10 14) ip (ptr->i64 tmp)) (call-void \"rt_w1d_aes_scrub_stack\") (store i32 (i64->ptr op) 0 (load i32 tmp 0)) (store i8 (i64->ptr op) 4 (load i8 tmp 4)) (call-void \"rt_w1d_aead_zero_buf\" tmp 16) (ret 5)))))) (routine \"rt_zc_ctx_wipe_k\" (($x7 ctxp ctx_sz)) -> (i64) (attrs noguard no-tc) ($x14 (or (!= (and ctxp 7) 0) (!= (call \"rt_zc_span_bad\" ctxp ctx_sz ctx_sz 1) 0)) -1) (call-void \"rt_zc_zero_bytes\" ctxp ctx_sz) (ret 0)) (routine \"rt_zc_aes128_ecb_ctx_init\" (($x7 ctxp kp klen)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_init_k\" ctxp kp klen 16 1 256)) (routine \"rt_zc_aes128_ecb_ctx_encrypt_block\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 272)) (routine \"rt_zc_aes128_ecb_ctx_hp_mask\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 261)) (routine \"rt_zc_aes128_ecb_ctx_wipe\" ((ctxp i64)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_ctx_wipe_k\" ctxp 256)) (routine \"rt_zc_aes256_ecb_ctx_init\" (($x7 ctxp kp klen)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_init_k\" ctxp kp klen 32 2 320)) (routine \"rt_zc_aes256_ecb_ctx_encrypt_block\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 528)) (routine \"rt_zc_aes256_ecb_ctx_hp_mask\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 517)) (routine \"rt_zc_aes256_ecb_ctx_wipe\" ((ctxp i64)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_ctx_wipe_k\" ctxp 320))").

%% Pre-expanded caller-owned AES-128 & AES-256 GCM context SW executor and unified argument validator (zero TC).
% local
xa_air_rt_w1d_zc_gcm_ctx_helpers() ->
    xa_std_parse_lisp("(routine \"rt_zc_aes_gcm_sw_pre\" ((ctxp i64) (gctx ptr) (nr i64)) -> (i64) (attrs noguard no-tc) (let* ((cp ptr (i64->ptr ctxp)) (ok i64 (call \"rt_w1d_aes_gcm_sw_core\" (ptr+ cp 384) (ptr+ cp 320) gctx nr))) (call-void \"rt_w1d_aes_scrub_stack\") (ret ok))) (routine \"rt_zc_gcm_ctx_check\" ((args ptr) ($x7 alg fl) (gctx ptr) (is_open i64)) -> (i64) (attrs noguard no-tc) ($x14 (== (ptr->i64 args) 0) -1) ($x8 (ctxp (load i64 args 0) np (load i64 args 8) nlen (load i64 args 16) ap (load i64 args 24) alen (load i64 args 32) sp (load i64 args 40) slen (load i64 args 48) w7 (load i64 args 56) w8 (load i64 args 64) w9 (load i64 args 72) w10 (load i64 args 80) dp ($x12 is_open w9 w7) dcap ($x12 is_open w10 w8) tp ($x12 is_open w7 w9) tcap ($x12 is_open w8 w10) tbi -1) ($x12 is_open ($x14 (!= tcap 16) -1) ($x14 (or (< tcap 16) (> tcap 1073741824)) -1)) (impl (aarch64 (set! tbi 72057594037927935)) (portable (progn))) ($x9 (cn (and ctxp tbi) nn (and np tbi) an (and ap tbi) sn (and sp tbi) dn (and dp tbi) tn (and tp tbi)) ($x14 (or (== cn 0) (!= (and cn 7) 0) (u< (+ cn 2048) cn) (u> (+ cn 2048) tbi) (!= nlen 12) (< alen 0) (> alen 1073741824) (< slen 0) (> slen 1073741824) (< dcap slen) (> dcap 1073741824) (== nn 0) (== tn 0) (and (== an 0) (> alen 0)) (and (== sn 0) (> slen 0)) (and (== dn 0) (> dcap 0)) (u< (+ nn 12) nn) (u> (+ nn 12) tbi) (u< (+ tn tcap) tn) (u> (+ tn tcap) tbi) (and (> alen 0) (or (u< (+ an alen) an) (u> (+ an alen) tbi))) (and (> slen 0) (or (u< (+ sn slen) sn) (u> (+ sn slen) tbi))) (and (> dcap 0) (or (u< (+ dn dcap) dn) (u> (+ dn dcap) tbi)))) -1) (let ((cp ptr (i64->ptr ctxp)) (want_mode i64 ($x12 (and fl 2) 1 2))) ($x14 (or (!= (load i64 cp 0) 4705288259029381424) (!= (load i64 cp 8) alg) (!= (load i64 cp 16) fl) (!= (load i64 cp 24) want_mode)) -1)) ($x14 (and (> slen 0) (or (and (!= dn sn) (u< dn (+ sn slen)) (u< sn (+ dn slen))) (and (u< dn (+ cn 2048)) (u< cn (+ dn slen))) (and (u< dn (+ nn 12)) (u< nn (+ dn slen))) (and (> alen 0) (u< dn (+ an alen)) (u< an (+ dn slen))) (and (u< dn (+ tn 16)) (u< tn (+ dn slen))))) -1) ($x14 (and (== is_open 0) (or (and (u< tn (+ cn 2048)) (u< cn (+ tn 16))) (and (> slen 0) (u< tn (+ sn slen)) (u< sn (+ tn 16))) (and (u< tn (+ nn 12)) (u< nn (+ tn 16))) (and (> alen 0) (u< tn (+ an alen)) (u< an (+ tn 16))))) -1)) ($x3 gctx 0 0 8 np 16 ap 24 alen 32 sp 40 slen 48 dp 56 tp 64 is_open 72 fl 80 12 88 ctxp 96 2 104 0) (ret 0)))").

%% Build `rt_zc_aes_gcm_ctx_open_k` (`nc = nil`) or `rt_zc_aes_gcm_ctx_open_noclobb_k` (`nc = t`) from one AST template.
% local
xa_air_rt_w1d_zc_gcm_ctx_open_k_one(Nm, Nc) ->
    [
        routine,
        Nm,
        [[args, ptr], [alg, i64], [nr, i64]],
        '->',
        [i64],
        [attrs, noguard, 'no-tc'],
        [
            'let*',
            [
                [f0, i64, ['load-acq', i64, ['i64->ptr', ['val->i64', [data, "rt_d_aead_hw_flags"]]], 0]],
                [fl, i64, ['if', ['!=', f0, 0], f0, [call, "rt_w1d_aead_hw_flags"]]],
                [gctx, ptr, [alloca, 112]]
            ],
            [
                'if',
                [
                    '!=',
                    [
                        call,
                        "rt_zc_gcm_ctx_check",
                        args,
                        alg,
                        fl,
                        gctx,
                        case al_truthy(Nc) of
                            true -> 2;
                            false -> 1
                        end
                    ],
                    0
                ],
                [ret, -1]
            ],
            [
                'let',
                [[slen, i64, [load, i64, gctx, 40]], [dp, i64, [load, i64, gctx, 48]], [ok, i64, 0]],
                [
                    'if',
                    ['!=', ['and', fl, 2], 0],
                    [
                        progn,
                        [
                            impl,
                            [
                                'x86-64',
                                [
                                    'if',
                                    ['<', slen, 256],
                                    [
                                        'set!',
                                        ok,
                                        [
                                            'if',
                                            ['==', nr, 10],
                                            [call, "rt_aead_aes128_gcm_fast_hw", ['ptr->i64', gctx]],
                                            [call, "rt_aead_aes256_gcm_fast_hw", ['ptr->i64', gctx]]
                                        ]
                                    ],
                                    [
                                        'set!',
                                        ok,
                                        [
                                            'if',
                                            ['==', nr, 10],
                                            [call, "rt_aead_aes128_gcm_hw", ['ptr->i64', gctx]],
                                            [call, "rt_aead_aes256_gcm_hw", ['ptr->i64', gctx]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                portable,
                                [
                                    'set!',
                                    ok,
                                    [
                                        'if',
                                        ['==', nr, 10],
                                        [call, "rt_aead_aes128_gcm_hw", ['ptr->i64', gctx]],
                                        [call, "rt_aead_aes256_gcm_hw", ['ptr->i64', gctx]]
                                    ]
                                ]
                            ]
                        ],
                        case al_truthy(Nc) of
                            true -> [ret, [select, ['==', ok, 1], slen, -2]];
                            false ->
                                [
                                    progn,
                                    ['if', ['==', ok, 1], [ret, slen]],
                                    ['if', ['>', slen, 0], ['call-void', "rt_zc_zero_bytes", dp, slen]],
                                    [ret, -2]
                                ]
                        end
                    ],
                    [
                        progn,
                        ['set!', ok, [call, "rt_zc_aes_gcm_sw_pre", [load, i64, gctx, 88], gctx, nr]],
                        [ret, [select, ['==', ok, 1], slen, -2]]
                    ]
                ]
            ]
        ]
    ].

%% Pre-expanded caller-owned AES-128 & AES-256 GCM context init/seal/open/wipe entry kernels.
% local
xa_air_rt_w1d_zc_gcm_ctx_kernels() ->
    [
        [
            routine,
            "rt_zc_aes_gcm_ctx_init_k",
            [['$x7', ctxp, kp, klen, want_klen, alg, nr]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x14',
                [
                    'or',
                    ['!=', klen, want_klen],
                    ['!=', ['and', ctxp, 7], 0],
                    ['!=', [call, "rt_zc_span_bad", ctxp, 2048, 2048, 1], 0],
                    ['!=', [call, "rt_zc_span_bad", kp, klen, 32, 1], 0],
                    ['!=', [call, "rt_zc_overlaps", ctxp, 2048, kp, klen], 0]
                ],
                -1
            ],
            ['call-void', "rt_zc_zero_bytes", ctxp, 2048],
            [
                'let',
                [[fl, i64, [call, "rt_w1d_aead_hw_flags"]], [cp, ptr, ['i64->ptr', ctxp]], [mode_tag, i64, 2]],
                [
                    '$x12',
                    ['and', fl, 2],
                    [
                        'let',
                        [[gctx, ptr, [alloca, 112]]],
                        [
                            '$x3',
                            gctx,
                            0,
                            kp,
                            8,
                            0,
                            16,
                            0,
                            24,
                            0,
                            32,
                            0,
                            40,
                            0,
                            48,
                            0,
                            56,
                            0,
                            64,
                            0,
                            72,
                            fl,
                            80,
                            12,
                            88,
                            ctxp,
                            96,
                            3,
                            104,
                            0
                        ],
                        [
                            'if',
                            ['==', nr, 14],
                            [call, "rt_aead_aes256_gcm_hw", ['ptr->i64', gctx]],
                            [call, "rt_aead_aes128_gcm_hw", ['ptr->i64', gctx]]
                        ],
                        ['set!', mode_tag, 1]
                    ],
                    [
                        'let',
                        [[pl, ptr, [alloca, 64]], [hraw, ptr, [alloca, 16]]],
                        [
                            'if',
                            ['==', nr, 14],
                            ['call-void', "rt_w1d_aes256_expand_sw", kp, ['ptr+', cp, 64]],
                            ['call-void', "rt_w1d_aes128_expand_sw", kp, ['ptr+', cp, 64]]
                        ],
                        ['call-void', "rt_w1d_aes_pack_rk", ['ptr+', cp, 64], nr, ['ptr+', cp, 384]],
                        ['$x3', hraw, 0, 0, 8, 0],
                        ['call-void', "rt_w1d_aes_pack1", ['ptr->i64', hraw], pl, 0],
                        ['call-void', "rt_w1d_aes_enc_planes", ['ptr+', cp, 384], nr, pl],
                        ['call-void', "rt_w1d_aes_unpack1", pl, 0, ['ptr->i64', hraw]],
                        ['$x3', cp, 320, [bswap64, [load, i64, hraw, 0]], 328, [bswap64, [load, i64, hraw, 8]]],
                        ['call-void', "rt_w1d_aead_zero_buf", pl, 64],
                        ['call-void', "rt_w1d_aead_zero_buf", hraw, 16],
                        ['call-void', "rt_w1d_aes_scrub_stack"]
                    ]
                ],
                ['$x3', cp, 8, alg, 16, fl, 24, mode_tag],
                ['store-rel', i64, cp, 0, 4705288259029381424],
                [fence],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_zc_aes_gcm_ctx_seal_k",
            [[args, ptr], ['$x7', alg, nr]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let*',
                [
                    [
                        '$x2',
                        f0,
                        ['load-acq', i64, ['i64->ptr', ['val->i64', [data, "rt_d_aead_hw_flags"]]], 0],
                        fl,
                        ['$x12', f0, f0, [call, "rt_w1d_aead_hw_flags"]]
                    ],
                    [gctx, ptr, [alloca, 112]]
                ],
                ['$x14', ['!=', [call, "rt_zc_gcm_ctx_check", args, alg, fl, gctx, 0], 0], -1],
                [
                    '$x9',
                    [slen, [load, i64, gctx, 40], ok, 0],
                    [
                        '$x12',
                        ['and', fl, 2],
                        [
                            impl,
                            [
                                'x86-64',
                                [
                                    'if',
                                    ['<', slen, 256],
                                    [
                                        'set!',
                                        ok,
                                        [
                                            'if',
                                            ['==', nr, 10],
                                            [call, "rt_aead_aes128_gcm_fast_hw", ['ptr->i64', gctx]],
                                            [call, "rt_aead_aes256_gcm_fast_hw", ['ptr->i64', gctx]]
                                        ]
                                    ],
                                    [
                                        'set!',
                                        ok,
                                        [
                                            'if',
                                            ['==', nr, 10],
                                            [call, "rt_aead_aes128_gcm_hw", ['ptr->i64', gctx]],
                                            [call, "rt_aead_aes256_gcm_hw", ['ptr->i64', gctx]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                portable,
                                [
                                    'set!',
                                    ok,
                                    [
                                        'if',
                                        ['==', nr, 10],
                                        [call, "rt_aead_aes128_gcm_hw", ['ptr->i64', gctx]],
                                        [call, "rt_aead_aes256_gcm_hw", ['ptr->i64', gctx]]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', ok, [call, "rt_zc_aes_gcm_sw_pre", [load, i64, gctx, 88], gctx, nr]]
                    ],
                    [ret, [select, ['==', ok, 1], slen, -1]]
                ]
            ]
        ],
        xa_air_rt_w1d_zc_gcm_ctx_open_k_one("rt_zc_aes_gcm_ctx_open_k", nil),
        xa_air_rt_w1d_zc_gcm_ctx_open_k_one("rt_zc_aes_gcm_ctx_open_noclobb_k", true),
        [
            routine,
            "rt_zc_aes128_gcm_ctx_init",
            [['$x7', ctxp, kp, klen]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [tailcall, "rt_zc_aes_gcm_ctx_init_k", ctxp, kp, klen, 16, 3, 10]
        ],
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes128_gcm_ctx_seal_ctx", "rt_zc_aes_gcm_ctx_seal_k", 3, 10),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes128_gcm_ctx_open_ctx", "rt_zc_aes_gcm_ctx_open_k", 3, 10),
        xa_air_rt_w1d_zc_tc_args(
            "rt_zc_aes128_gcm_ctx_open_noclobb_ctx",
            "rt_zc_aes_gcm_ctx_open_noclobb_k",
            3,
            10
        ),
        xa_air_rt_w1d_zc_tc_wipe("rt_zc_aes128_gcm_ctx_wipe", 2048),
        [
            routine,
            "rt_zc_aes256_gcm_ctx_init",
            [['$x7', ctxp, kp, klen]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [tailcall, "rt_zc_aes_gcm_ctx_init_k", ctxp, kp, klen, 32, 4, 14]
        ],
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes256_gcm_ctx_seal_ctx", "rt_zc_aes_gcm_ctx_seal_k", 4, 14),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes256_gcm_ctx_open_ctx", "rt_zc_aes_gcm_ctx_open_k", 4, 14),
        xa_air_rt_w1d_zc_tc_args(
            "rt_zc_aes256_gcm_ctx_open_noclobb_ctx",
            "rt_zc_aes_gcm_ctx_open_noclobb_k",
            4,
            14
        ),
        xa_air_rt_w1d_zc_tc_wipe("rt_zc_aes256_gcm_ctx_wipe", 2048)
    ].

%% Build `rt_zc_hmac_sha256_hkdf_step` (`buf-p = nil`, raw `infop i64`) or `rt_zc_hmac_sha256_hkdf_step_buf` (`buf-p = t`, stack `hbuf ptr`).
% local
xa_air_rt_w1d_zc_hkdf_step_one(Nm, BufP) ->
    [
        routine,
        Nm,
        case al_truthy(BufP) of
            true -> [[mid64, ptr], [prevp, i64], [hbuf, ptr], [ilen, i64], [ctr, i64], [out32, ptr]];
            false -> [[mid64, ptr], [prevp, i64], [infop, i64], [ilen, i64], [ctr, i64], [out32, ptr]]
        end,
        '->',
        nil,
        [attrs, noguard, 'no-tc'],
        [
            'let*',
            [
                [st, ptr, [alloca, 32]],
                [blk, ptr, [alloca, 64]],
                [shani, i64, [call, "rt_w1d_sha256_hw_flag"]],
                [tot, i64, ['+', ['+', ['if', ['>', ctr, 1], 32, 0], ilen], 1]],
                [bfill, i64, 0],
                [pos, i64, 0]
            ],
            [vstore, [vec, i8, 16], st, 0, [vload, [vec, i8, 16], mid64, 0]],
            [vstore, [vec, i8, 16], st, 16, [vload, [vec, i8, 16], mid64, 16]],
            [
                'if',
                ['>', ctr, 1],
                [
                    'let',
                    [[pp, ptr, ['i64->ptr', prevp]]],
                    [vstore, [vec, i8, 16], blk, 0, [vload, [vec, i8, 16], pp, 0]],
                    [vstore, [vec, i8, 16], blk, 16, [vload, [vec, i8, 16], pp, 16]],
                    ['set!', bfill, 32]
                ]
            ],
            case al_truthy(BufP) of
                true ->
                    [
                        while,
                        ['<', pos, ilen],
                        [store, i8, blk, ['and', bfill, 63], [load, i8, hbuf, ['and', pos, 1023]]],
                        ['set!', bfill, ['+', bfill, 1]],
                        ['set!', pos, ['+', pos, 1]],
                        [
                            'if',
                            ['==', bfill, 64],
                            [
                                progn,
                                [
                                    'if',
                                    ['!=', shani, 0],
                                    ['call-void', "rt_sha256_blocks_shani", st, ['ptr->i64', blk], 1],
                                    ['call-void', "rt_w1d_sha256_blocks_scalar", st, ['ptr->i64', blk], 1]
                                ],
                                ['set!', bfill, 0]
                            ]
                        ]
                    ];
                false ->
                    [
                        progn,
                        [
                            'if',
                            ['and', ['>', bfill, 0], ['>=', ilen, 32]],
                            [
                                'let',
                                [[ip, ptr, ['i64->ptr', infop]], [i, i64, 0]],
                                [
                                    while,
                                    ['<', i, 32],
                                    [store, i8, blk, ['and', ['+', 32, i], 63], [load, i8, ip, i]],
                                    ['set!', i, ['+', i, 1]]
                                ],
                                [
                                    'if',
                                    ['!=', shani, 0],
                                    ['call-void', "rt_sha256_blocks_shani", st, ['ptr->i64', blk], 1],
                                    ['call-void', "rt_w1d_sha256_blocks_scalar", st, ['ptr->i64', blk], 1]
                                ],
                                ['set!', pos, 32],
                                ['set!', bfill, 0]
                            ]
                        ],
                        [
                            'let',
                            [[rem0, i64, ['-', ilen, pos]]],
                            [
                                'if',
                                ['and', ['==', bfill, 0], ['>=', rem0, 64], ['u<=', rem0, 1073741824]],
                                [
                                    'let',
                                    [[nblks, i64, [shr, rem0, 6]]],
                                    [
                                        'if',
                                        ['!=', shani, 0],
                                        ['call-void', "rt_sha256_blocks_shani", st, ['+', infop, pos], nblks],
                                        ['call-void', "rt_w1d_sha256_blocks_scalar", st, ['+', infop, pos], nblks]
                                    ],
                                    ['set!', pos, ['+', pos, [shl, nblks, 6]]]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [['rem', i64, ['-', ilen, pos]], [ip, ptr, ['i64->ptr', ['+', infop, pos]]], [i, i64, 0]],
                            [
                                while,
                                ['<', i, 'rem'],
                                [store, i8, blk, ['and', ['+', bfill, i], 63], [load, i8, ip, i]],
                                ['set!', i, ['+', i, 1]]
                            ],
                            ['set!', bfill, ['+', bfill, 'rem']]
                        ]
                    ]
            end,
            [store, i8, blk, ['and', bfill, 63], [trunc, i8, ctr]],
            ['set!', bfill, ['+', bfill, 1]],
            ['call-void', "rt_zc_hmac_hkdf_fin", st, blk, mid64, bfill, tot, out32],
            ['call-void', "rt_w1d_aead_zero_buf", st, 32],
            ['call-void', "rt_w1d_aead_zero_buf", blk, 64]
        ]
    ].

%% Shared HMAC-SHA256 ipad/opad, HKDF step finalizer, midstate, and step helpers.
% local
xa_air_rt_w1d_zc_hkdf_midstate() ->
    [
        [
            routine,
            "rt_zc_hmac_hkdf_fin",
            [[st, ptr], [blk, ptr], [mid64, ptr], ['$x7', bfill, tot], [out32, ptr]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [shani, [call, "rt_w1d_sha256_hw_flag"]],
                [
                    '$x11',
                    ['==', bfill, 64],
                    [
                        '$x12',
                        shani,
                        ['call-void', "rt_sha256_blocks_shani", st, ['ptr->i64', blk], 1],
                        ['call-void', "rt_w1d_sha256_blocks_scalar", st, ['ptr->i64', blk], 1]
                    ],
                    ['set!', bfill, 0]
                ],
                ['$x4', blk, ['and', bfill, 63], 128],
                [
                    '$x9',
                    [z, ['+', bfill, 1]],
                    [while, ['<', z, 64], ['$x4', blk, ['and', z, 63], 0], ['$x23', z, 1]]
                ],
                [
                    '$x11',
                    ['>=', bfill, 56],
                    [
                        '$x12',
                        shani,
                        ['call-void', "rt_sha256_blocks_shani", st, ['ptr->i64', blk], 1],
                        ['call-void', "rt_w1d_sha256_blocks_scalar", st, ['ptr->i64', blk], 1]
                    ],
                    ['$x3', blk, 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0]
                ],
                [store, i64, blk, 56, [bswap64, [shl, ['+', 64, tot], 3]]],
                [
                    '$x12',
                    shani,
                    ['call-void', "rt_sha256_blocks_shani", st, ['ptr->i64', blk], 1],
                    ['call-void', "rt_w1d_sha256_blocks_scalar", st, ['ptr->i64', blk], 1]
                ],
                [
                    '$x9',
                    [i, 0],
                    [
                        while,
                        ['<', i, 32],
                        [store, i32, blk, ['and', i, 28], [bswap32, [load, i32, st, ['and', i, 28]]]],
                        ['$x23', i, 4]
                    ]
                ],
                [
                    'let',
                    [[hcp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_hmac_consts"]]]]],
                    [vstore, [vec, i8, 16], blk, 32, [vload, [vec, i8, 16], hcp, 32]],
                    [vstore, [vec, i8, 16], blk, 48, [vload, [vec, i8, 16], hcp, 48]]
                ],
                [vstore, [vec, i8, 16], st, 0, [vload, [vec, i8, 16], mid64, 32]],
                [vstore, [vec, i8, 16], st, 16, [vload, [vec, i8, 16], mid64, 48]],
                [
                    '$x12',
                    shani,
                    ['call-void', "rt_sha256_blocks_shani", st, ['ptr->i64', blk], 1],
                    ['call-void', "rt_w1d_sha256_blocks_scalar", st, ['ptr->i64', blk], 1]
                ],
                [
                    '$x9',
                    [i, 0],
                    [
                        while,
                        ['<', i, 32],
                        [store, i32, out32, ['and', i, 28], [bswap32, [load, i32, st, ['and', i, 28]]]],
                        ['$x23', i, 4]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_hmac_init_pads",
            [['$x7', kp, klen], [ipad, ptr], [opad, ptr]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'if',
                ['or', ['==', klen, 32], ['>', klen, 64]],
                [
                    'let',
                    [[src, ptr, ['if', ['==', klen, 32], ['i64->ptr', kp], ipad]]],
                    ['if', ['>', klen, 64], ['call-void', "rt_sha256_raw", kp, klen, ['ptr->i64', ipad]]],
                    [
                        'let*',
                        [
                            [
                                '$x2',
                                k0,
                                [load, i64, src, 0],
                                k1,
                                [load, i64, src, 8],
                                k2,
                                [load, i64, src, 16],
                                k3,
                                [load, i64, src, 24]
                            ],
                            [hcp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_hmac_consts"]]]],
                            [ip16, [vec, i8, 16], [vload, [vec, i8, 16], hcp, 0]],
                            [op16, [vec, i8, 16], [vload, [vec, i8, 16], hcp, 16]]
                        ],
                        [
                            '$x3',
                            ipad,
                            0,
                            ['xor', k0, 3906369333256140342],
                            8,
                            ['xor', k1, 3906369333256140342],
                            16,
                            ['xor', k2, 3906369333256140342],
                            24,
                            ['xor', k3, 3906369333256140342]
                        ],
                        [vstore, [vec, i8, 16], ipad, 32, ip16],
                        [vstore, [vec, i8, 16], ipad, 48, ip16],
                        [
                            '$x3',
                            opad,
                            0,
                            ['xor', k0, 6655295901103053916],
                            8,
                            ['xor', k1, 6655295901103053916],
                            16,
                            ['xor', k2, 6655295901103053916],
                            24,
                            ['xor', k3, 6655295901103053916]
                        ],
                        [vstore, [vec, i8, 16], opad, 32, op16],
                        [vstore, [vec, i8, 16], opad, 48, op16]
                    ]
                ],
                [
                    'let',
                    [[kptr, ptr, ['i64->ptr', kp]], ['$x2', k8, ['and', klen, -8], i, 0, j, 0]],
                    ['$x3', ipad, 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0, 56, 0],
                    [while, ['<', i, k8], [store, i64, ipad, ['and', i, 56], [load, i64, kptr, i]], ['$x23', i, 8]],
                    [while, ['<', i, klen], [store, i8, ipad, ['and', i, 63], [load, i8, kptr, i]], ['$x23', i, 1]],
                    [
                        while,
                        ['<', j, 8],
                        [
                            '$x9',
                            [kw, [loadx, i64, ipad, j, 8, 0]],
                            [storex, i64, ipad, j, 8, 0, ['xor', kw, 3906369333256140342]],
                            [storex, i64, opad, j, 8, 0, ['xor', kw, 6655295901103053916]]
                        ],
                        ['$x23', j, 1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_hmac_sha256_midstate_raw",
            [['$x7', kp, klen], [mid64, ptr]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'let*',
                [
                    [scratch, ptr, [alloca, 128]],
                    [opad, ptr, ['ptr+', scratch, 64]],
                    [shani, i64, [call, "rt_w1d_sha256_hw_flag"]]
                ],
                ['call-void', "rt_w1d_hmac_init_pads", kp, klen, scratch, opad],
                [
                    'let*',
                    [
                        [h0p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha_h0"]]]],
                        [h0a, [vec, i8, 16], [vload, [vec, i8, 16], h0p, 0]],
                        [h0b, [vec, i8, 16], [vload, [vec, i8, 16], h0p, 16]],
                        [ost, ptr, [alloca, 32]]
                    ],
                    [vstore, [vec, i8, 16], mid64, 0, h0a],
                    [vstore, [vec, i8, 16], mid64, 16, h0b],
                    [vstore, [vec, i8, 16], ost, 0, h0a],
                    [vstore, [vec, i8, 16], ost, 16, h0b],
                    [
                        '$x12',
                        shani,
                        [
                            progn,
                            ['call-void', "rt_sha256_blocks_shani", mid64, ['ptr->i64', scratch], 1],
                            ['call-void', "rt_sha256_blocks_shani", ost, ['+', ['ptr->i64', scratch], 64], 1]
                        ],
                        [
                            progn,
                            ['call-void', "rt_w1d_sha256_blocks_scalar", mid64, ['ptr->i64', scratch], 1],
                            ['call-void', "rt_w1d_sha256_blocks_scalar", ost, ['+', ['ptr->i64', scratch], 64], 1]
                        ]
                    ],
                    [vstore, [vec, i8, 16], mid64, 32, [vload, [vec, i8, 16], ost, 0]],
                    [vstore, [vec, i8, 16], mid64, 48, [vload, [vec, i8, 16], ost, 16]],
                    ['call-void', "rt_w1d_aead_zero_buf", ost, 32]
                ],
                ['call-void', "rt_w1d_aead_zero_buf", scratch, 128]
            ]
        ],
        xa_air_rt_w1d_zc_hkdf_step_one("rt_zc_hmac_sha256_hkdf_step", nil),
        xa_air_rt_w1d_zc_hkdf_step_one("rt_zc_hmac_sha256_hkdf_step_buf", true)
    ].

%% Fused short-message 1-block HMAC helper for zero-copy HKDF-SHA256 (`ilen <= 54`).
% local
xa_air_rt_w1d_zc_hkdf_1blk() ->
    [
        [
            routine,
            "rt_zc_hmac_sha256_1blk_raw",
            [['$x7', kp, klen, infop, ilen, out32]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'let*',
                [
                    [scratch, ptr, [alloca, 288]],
                    [ipad, ptr, ['ptr+', scratch, 32]],
                    [mblk, ptr, ['ptr+', scratch, 96]],
                    [opad, ptr, ['ptr+', scratch, 160]],
                    [shani, i64, [call, "rt_w1d_sha256_hw_flag"]]
                ],
                ['call-void', "rt_w1d_hmac_init_pads", kp, klen, ipad, opad],
                ['$x3', mblk, 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0],
                [
                    'let',
                    [[ip, ptr, ['i64->ptr', infop]], [i, i64, 0]],
                    [
                        while,
                        ['<', i, ilen],
                        [store, i8, mblk, ['and', i, 63], [load, i8, ip, ['and', i, 63]]],
                        ['$x23', i, 1]
                    ]
                ],
                ['$x4', mblk, ['and', ilen, 63], 1],
                ['$x4', mblk, ['and', ['+', ilen, 1], 63], 128],
                [store, i64, mblk, 56, [bswap64, [shl, ['+', 65, ilen], 3]]],
                [
                    'let*',
                    [
                        [h0p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha_h0"]]]],
                        [h0a, [vec, i8, 16], [vload, [vec, i8, 16], h0p, 0]],
                        [h0b, [vec, i8, 16], [vload, [vec, i8, 16], h0p, 16]],
                        [hcp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_hmac_consts"]]]]
                    ],
                    [vstore, [vec, i8, 16], scratch, 0, h0a],
                    [vstore, [vec, i8, 16], scratch, 16, h0b],
                    [
                        '$x12',
                        shani,
                        ['call-void', "rt_sha256_blocks_shani", scratch, ['ptr->i64', ipad], 2],
                        ['call-void', "rt_w1d_sha256_blocks_scalar", scratch, ['ptr->i64', ipad], 2]
                    ],
                    [
                        '$x9',
                        [i, 0],
                        [
                            while,
                            ['<', i, 32],
                            [store, i32, scratch, ['+', 224, ['and', i, 28]], [bswap32, [load, i32, scratch, ['and', i, 28]]]],
                            ['$x23', i, 4]
                        ]
                    ],
                    [vstore, [vec, i8, 16], scratch, 256, [vload, [vec, i8, 16], hcp, 32]],
                    [vstore, [vec, i8, 16], scratch, 272, [vload, [vec, i8, 16], hcp, 48]],
                    [vstore, [vec, i8, 16], scratch, 0, h0a],
                    [vstore, [vec, i8, 16], scratch, 16, h0b],
                    [
                        '$x12',
                        shani,
                        ['call-void', "rt_sha256_blocks_shani", scratch, ['ptr->i64', opad], 2],
                        ['call-void', "rt_w1d_sha256_blocks_scalar", scratch, ['ptr->i64', opad], 2]
                    ]
                ],
                [
                    'let',
                    [[dp, ptr, ['i64->ptr', out32]], [i, i64, 0]],
                    [
                        while,
                        ['<', i, 32],
                        [store, i32, dp, ['and', i, 28], [bswap32, [load, i32, scratch, ['and', i, 28]]]],
                        ['$x23', i, 4]
                    ]
                ],
                ['call-void', "rt_w1d_aead_zero_buf", scratch, 288]
            ]
        ]
    ].

%% Public no-TC HKDF-SHA256 Extract, Expand, and RFC 8446 §7.1 TLS 1.3 HKDF-Expand-Label kernels.
% local
xa_air_rt_w1d_zc_hkdf_kernels() ->
    xa_std_parse_lisp("(routine \"rt_zc_hkdf_copy_blk\" ((tprev ptr) ($x7 op pos olen)) -> (i64) (attrs noguard no-tc) ($x9 (rem (- olen pos)) (if (>= rem 32) (let ((dp ptr (i64->ptr (+ op pos)))) ($x3 dp 0 (load i64 tprev 0) 8 (load i64 tprev 8) 16 (load i64 tprev 16) 24 (load i64 tprev 24)) (ret (+ pos 32))) ($x9 (k 0) (while (< k rem) (store i8 (i64->ptr (+ op (+ pos k))) 0 (load i8 tprev (and k 31))) ($x23 k 1)) (ret olen))))) (routine \"rt_zc_hkdf_sha256_extract_raw\" (($x7 sp slen ip ilen op ocap)) -> (i64) (attrs noguard no-tc) ($x14 (or (!= (call \"rt_zc_span_bad\" sp slen 1073741824 0) 0) (!= (call \"rt_zc_span_bad\" ip ilen 1073741824 0) 0) (!= (call \"rt_zc_span_bad\" op ocap 1073741824 1) 0) (< ocap 32) (!= (call \"rt_zc_overlaps\" op 32 sp slen) 0) (!= (call \"rt_zc_overlaps\" op 32 ip ilen) 0)) -1) (if (== slen 0) (let ((z32 ptr (alloca 32))) ($x3 z32 0 0 8 0 16 0 24 0) (call-void \"rt_hmac_sha256_raw\" (ptr->i64 z32) 32 ip ilen op)) (call-void \"rt_hmac_sha256_raw\" sp slen ip ilen op)) (if (== (call \"rt_w1d_sha256_hw_flag\") 0) (call-void \"rt_w1d_aes_scrub_stack\")) (ret 32)) (routine \"rt_zc_hkdf_sha256_expand_raw\" (($x7 prkp plen infop ilen op olen)) -> (i64) (attrs noguard no-tc) ($x14 (or (< plen 32) (!= (call \"rt_zc_span_bad\" prkp plen 1073741824 1) 0) (!= (call \"rt_zc_span_bad\" infop ilen 1073741824 0) 0) (!= (call \"rt_zc_span_bad\" op olen 8160 0) 0) (!= (call \"rt_zc_overlaps\" op olen prkp plen) 0) (!= (call \"rt_zc_overlaps\" op olen infop ilen) 0)) -1) ($x14 (== olen 0) 0) (if (and (<= olen 32) (<= ilen 54)) (if (== olen 32) (call-void \"rt_zc_hmac_sha256_1blk_raw\" prkp plen infop ilen op) (let ((t1 ptr (alloca 32))) (call-void \"rt_zc_hmac_sha256_1blk_raw\" prkp plen infop ilen (ptr->i64 t1)) (call \"rt_zc_hkdf_copy_blk\" t1 op 0 olen) (call-void \"rt_w1d_aead_zero_buf\" t1 32))) (let ((mid64 ptr (alloca 64)) (tprev ptr (alloca 32)) ($x2 pos 0 ctr 1)) (call-void \"rt_w1d_hmac_sha256_midstate_raw\" prkp plen mid64) (while (< pos olen) (call-void \"rt_zc_hmac_sha256_hkdf_step\" mid64 (ptr->i64 tprev) infop ilen ctr tprev) (set! pos (call \"rt_zc_hkdf_copy_blk\" tprev op pos olen)) ($x23 ctr 1)) (call-void \"rt_w1d_aead_zero_buf\" tprev 32) (call-void \"rt_w1d_aead_zero_buf\" mid64 64))) (if (== (call \"rt_w1d_sha256_hw_flag\") 0) (call-void \"rt_w1d_aes_scrub_stack\")) (ret olen)) (routine \"rt_zc_hkdf_sha256_expand_label_raw\" ((args ptr)) -> (i64) (attrs noguard no-tc) ($x14 (== (ptr->i64 args) 0) -1) ($x8 (sp (load i64 args 0) slen (load i64 args 8) lp (load i64 args 16) llen (load i64 args 24) cp (load i64 args 32) clen (load i64 args 40) op (load i64 args 48) olen (load i64 args 56)) ($x14 (or (< slen 32) (< llen 1) (!= (call \"rt_zc_span_bad\" sp slen 1073741824 1) 0) (!= (call \"rt_zc_span_bad\" lp llen 249 1) 0) (!= (call \"rt_zc_span_bad\" cp clen 255 0) 0) (!= (call \"rt_zc_span_bad\" op olen 8160 0) 0) (!= (call \"rt_zc_overlaps\" op olen sp slen) 0) (!= (call \"rt_zc_overlaps\" op olen lp llen) 0) (!= (call \"rt_zc_overlaps\" op olen cp clen) 0)) -1) ($x14 (== olen 0) 0) (let ((info_len i64 (+ (+ 10 llen) clen)) (hbuf ptr (alloca 1024)) ($x2 i 0 j 0)) ($x4 hbuf 0 (and (shr olen 8) 255)) ($x4 hbuf 1 (and olen 255)) ($x4 hbuf 2 (+ 6 llen)) ($x4 hbuf 3 116) ($x4 hbuf 4 108) ($x4 hbuf 5 115) ($x4 hbuf 6 49) ($x4 hbuf 7 51) ($x4 hbuf 8 32) (while (< i llen) (store i8 hbuf (and (+ 9 i) 1023) (load i8 (i64->ptr lp) i)) ($x23 i 1)) ($x4 hbuf (and (+ 9 llen) 1023) clen) (while (< j clen) (store i8 hbuf (and (+ (+ 10 llen) j) 1023) (load i8 (i64->ptr cp) j)) ($x23 j 1)) (if (and (<= olen 32) (<= info_len 54)) (progn (if (== olen 32) (call-void \"rt_zc_hmac_sha256_1blk_raw\" sp slen (ptr->i64 hbuf) info_len op) (let ((t1 ptr (alloca 32))) (call-void \"rt_zc_hmac_sha256_1blk_raw\" sp slen (ptr->i64 hbuf) info_len (ptr->i64 t1)) (call \"rt_zc_hkdf_copy_blk\" t1 op 0 olen) (call-void \"rt_w1d_aead_zero_buf\" t1 32))) (call-void \"rt_w1d_aead_zero_buf\" hbuf 64)) (let ((mid64 ptr (alloca 64)) (tprev ptr (alloca 32)) ($x2 pos 0 ctr 1)) (call-void \"rt_w1d_hmac_sha256_midstate_raw\" sp slen mid64) (while (< pos olen) (call-void \"rt_zc_hmac_sha256_hkdf_step_buf\" mid64 (ptr->i64 tprev) hbuf info_len ctr tprev) (set! pos (call \"rt_zc_hkdf_copy_blk\" tprev op pos olen)) ($x23 ctr 1)) (call-void \"rt_w1d_aead_zero_buf\" tprev 32) (call-void \"rt_w1d_aead_zero_buf\" mid64 64) (call-void \"rt_w1d_aead_zero_buf\" hbuf (if (<= info_len 64) 64 528)))) (if (== (call \"rt_w1d_sha256_hw_flag\") 0) (call-void \"rt_w1d_aes_scrub_stack\")) (ret olen))))").

%% Compact AST builders for boxed `!ffi` zero-copy context and 6-arg wrappers (Wasm32-only span check saves x64 tmpl).
% local
xa_air_rt_w1d_zc_ffi_ctx_init_one(Nm, Rnm, Csz) ->
    [
        routine,
        Nm,
        [[cv, val], [kv, val], [kl, val]],
        '->',
        [val],
        [attrs, noguard],
        ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
        [
            'let*',
            [
                [c, i64, [call, "rt_ffi_val_to_u64", cv]],
                [k, i64, [call, "rt_ffi_val_to_u64", kv]],
                [kn, i64, [call, "rt_ffi_val_to_i64", kl]]
            ],
            [
                impl,
                [
                    wasm32,
                    [
                        'if',
                        [
                            'or',
                            ['==', [call, "rt_ffi_zc_wasm_span_ok", c, Csz], 0],
                            ['==', [call, "rt_ffi_zc_wasm_span_ok", k, kn], 0]
                        ],
                        [ret, ['fix-word', [shl, -1, 3]]]
                    ]
                ],
                [portable, [progn]]
            ],
            [ret, ['fix-word', [shl, [call, Rnm, c, k, kn], 3]]]
        ]
    ].

%% Build a 1-arg boxed `!ffi` context wipe wrapper (`csz` = 256/320/2048).
% local
xa_air_rt_w1d_zc_ffi_ctx_wipe_one(Nm, Rnm, Csz) ->
    [
        routine,
        Nm,
        [[cv, val]],
        '->',
        [val],
        [attrs, noguard],
        ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
        [
            'let',
            [[c, i64, [call, "rt_ffi_val_to_u64", cv]]],
            [
                impl,
                [
                    wasm32,
                    ['if', ['==', [call, "rt_ffi_zc_wasm_span_ok", c, Csz], 0], [ret, ['fix-word', [shl, -1, 3]]]]
                ],
                [portable, [progn]]
            ],
            [ret, ['fix-word', [shl, [call, Rnm, c], 3]]]
        ]
    ].

%% Build a 5-arg boxed `!ffi` ECB context encrypt/hp-mask wrapper (`csz` = 256/320).
% local
xa_air_rt_w1d_zc_ffi_ctx_ecb_one(Nm, Rnm, Csz) ->
    [
        routine,
        Nm,
        [[cv, val], [iv, val], [il, val], [ov, val], [oc, val]],
        '->',
        [val],
        [attrs, noguard],
        ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
        [
            'let*',
            [
                [c, i64, [call, "rt_ffi_val_to_u64", cv]],
                [ip, i64, [call, "rt_ffi_val_to_u64", iv]],
                [in, i64, [call, "rt_ffi_val_to_i64", il]],
                [op, i64, [call, "rt_ffi_val_to_u64", ov]],
                [on, i64, [call, "rt_ffi_val_to_i64", oc]]
            ],
            [
                impl,
                [
                    wasm32,
                    [
                        'if',
                        [
                            'or',
                            ['==', [call, "rt_ffi_zc_wasm_span_ok", c, Csz], 0],
                            ['==', [call, "rt_ffi_zc_wasm_span_ok", ip, in], 0],
                            ['==', [call, "rt_ffi_zc_wasm_span_ok", op, on], 0]
                        ],
                        [ret, ['fix-word', [shl, -1, 3]]]
                    ]
                ],
                [portable, [progn]]
            ],
            [ret, ['fix-word', [shl, [call, Rnm, c, ip, in, op, on], 3]]]
        ]
    ].

%% Build an 11-arg boxed `!ffi` GCM context seal/open/open-noclobb wrapper.
% local
xa_air_rt_w1d_zc_ffi_ctx_gcm_one(Nm, Rnm, OpenP) ->
    Ps = case al_truthy(OpenP) of
        true ->
            [
                [cv, val],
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
                [cv, val],
                [np, val],
                [nl, val],
                [ap, val],
                [al, val],
                [sp, val],
                [sl, val],
                [dp, val],
                [dc, val],
                [tp, val],
                [tc, val]
            ]
    end,
    P56 = case al_truthy(OpenP) of
        true -> ['==', [call, "rt_ffi_zc_pack2", args, 56, tp, tl], 0];
        false -> ['==', [call, "rt_ffi_zc_pack2", args, 56, dp, dc], 0]
    end,
    P72 = case al_truthy(OpenP) of
        true -> ['==', [call, "rt_ffi_zc_pack2", args, 72, dp, dc], 0];
        false -> ['==', [call, "rt_ffi_zc_pack2", args, 72, tp, tc], 0]
    end,
    [
        routine,
        Nm,
        Ps,
        '->',
        [val],
        [attrs, noguard],
        ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
        [
            'let*',
            [
                [args, i64, ['ptr->i64', [alloca, 96]]],
                [c, i64, [call, "rt_ffi_val_to_u64", cv]],
                [p0, ptr, ['i64->ptr', args]]
            ],
            [store, i64, p0, 0, c],
            [store, i64, p0, 88, 0],
            [
                impl,
                [
                    wasm32,
                    ['if', ['==', [call, "rt_ffi_zc_wasm_span_ok", c, 2048], 0], [ret, ['fix-word', [shl, -1, 3]]]]
                ],
                [portable, [progn]]
            ],
            [
                'if',
                [
                    'or',
                    ['==', [call, "rt_ffi_zc_pack2", args, 8, np, nl], 0],
                    ['==', [call, "rt_ffi_zc_pack2", args, 24, ap, al], 0],
                    ['==', [call, "rt_ffi_zc_pack2", args, 40, sp, sl], 0],
                    P56,
                    P72
                ],
                [ret, ['fix-word', [shl, -1, 3]]]
            ],
            [ret, ['fix-word', [shl, [call, Rnm, ['i64->ptr', args]], 3]]]
        ]
    ].

%% Build a 6-arg `(ptr, len) x 3` boxed `!ffi` wrapper (HMAC, HMAC-trunc, ChaCha HP, AES-ECB block, HKDF extract/expand).
% local
xa_air_rt_w1d_zc_ffi_6arg_one(Nm, Rnm) ->
    [
        routine,
        Nm,
        [[a0, val], [l0, val], [a1, val], [l1, val], [a2, val], [l2, val]],
        '->',
        [val],
        [attrs, noguard],
        ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
        [
            'let*',
            [
                [p0, i64, [call, "rt_ffi_val_to_u64", a0]],
                [n0, i64, [call, "rt_ffi_val_to_i64", l0]],
                [p1, i64, [call, "rt_ffi_val_to_u64", a1]],
                [n1, i64, [call, "rt_ffi_val_to_i64", l1]],
                [p2, i64, [call, "rt_ffi_val_to_u64", a2]],
                [n2, i64, [call, "rt_ffi_val_to_i64", l2]]
            ],
            [
                impl,
                [
                    wasm32,
                    [
                        'if',
                        [
                            'or',
                            ['==', [call, "rt_ffi_zc_wasm_span_ok", p0, n0], 0],
                            ['==', [call, "rt_ffi_zc_wasm_span_ok", p1, n1], 0],
                            ['==', [call, "rt_ffi_zc_wasm_span_ok", p2, n2], 0]
                        ],
                        [ret, ['fix-word', [shl, -1, 3]]]
                    ]
                ],
                [portable, [progn]]
            ],
            [ret, ['fix-word', [shl, [call, Rnm, p0, n0, p1, n1, p2, n2], 3]]]
        ]
    ].

%% Boxed !ffi fallback wrappers for pre-expanded AES-128/256 ECB & GCM ctx, HKDF-SHA256, HMAC-trunc, and one-shot ECB.
% local
xa_air_rt_w1d_zc_ffi_ctx_hkdf_wrappers() ->
    [
        xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_hmac_sha256_trunc", "rt_zc_hmac_sha256_trunc_raw"),
        xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_aes128_ecb_block", "rt_zc_aes128_ecb_block_raw"),
        xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_aes256_ecb_block", "rt_zc_aes256_ecb_block_raw"),
        xa_air_rt_w1d_zc_ffi_ctx_init_one("rt_ffi_zc_aes128_ecb_ctx_init", "rt_zc_aes128_ecb_ctx_init", 256),
        xa_air_rt_w1d_zc_ffi_ctx_ecb_one(
            "rt_ffi_zc_aes128_ecb_ctx_encrypt_block",
            "rt_zc_aes128_ecb_ctx_encrypt_block",
            256
        ),
        xa_air_rt_w1d_zc_ffi_ctx_ecb_one(
            "rt_ffi_zc_aes128_ecb_ctx_hp_mask",
            "rt_zc_aes128_ecb_ctx_hp_mask",
            256
        ),
        xa_air_rt_w1d_zc_ffi_ctx_wipe_one("rt_ffi_zc_aes128_ecb_ctx_wipe", "rt_zc_aes128_ecb_ctx_wipe", 256),
        xa_air_rt_w1d_zc_ffi_ctx_init_one("rt_ffi_zc_aes256_ecb_ctx_init", "rt_zc_aes256_ecb_ctx_init", 320),
        xa_air_rt_w1d_zc_ffi_ctx_ecb_one(
            "rt_ffi_zc_aes256_ecb_ctx_encrypt_block",
            "rt_zc_aes256_ecb_ctx_encrypt_block",
            320
        ),
        xa_air_rt_w1d_zc_ffi_ctx_ecb_one(
            "rt_ffi_zc_aes256_ecb_ctx_hp_mask",
            "rt_zc_aes256_ecb_ctx_hp_mask",
            320
        ),
        xa_air_rt_w1d_zc_ffi_ctx_wipe_one("rt_ffi_zc_aes256_ecb_ctx_wipe", "rt_zc_aes256_ecb_ctx_wipe", 320),
        xa_air_rt_w1d_zc_ffi_ctx_init_one(
            "rt_ffi_zc_aes128_gcm_ctx_init",
            "rt_zc_aes128_gcm_ctx_init",
            2048
        ),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one(
            "rt_ffi_zc_aes128_gcm_ctx_seal",
            "rt_zc_aes128_gcm_ctx_seal_ctx",
            nil
        ),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one(
            "rt_ffi_zc_aes128_gcm_ctx_open",
            "rt_zc_aes128_gcm_ctx_open_ctx",
            true
        ),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one(
            "rt_ffi_zc_aes128_gcm_ctx_open_noclobb",
            "rt_zc_aes128_gcm_ctx_open_noclobb_ctx",
            true
        ),
        xa_air_rt_w1d_zc_ffi_ctx_wipe_one(
            "rt_ffi_zc_aes128_gcm_ctx_wipe",
            "rt_zc_aes128_gcm_ctx_wipe",
            2048
        ),
        xa_air_rt_w1d_zc_ffi_ctx_init_one(
            "rt_ffi_zc_aes256_gcm_ctx_init",
            "rt_zc_aes256_gcm_ctx_init",
            2048
        ),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one(
            "rt_ffi_zc_aes256_gcm_ctx_seal",
            "rt_zc_aes256_gcm_ctx_seal_ctx",
            nil
        ),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one(
            "rt_ffi_zc_aes256_gcm_ctx_open",
            "rt_zc_aes256_gcm_ctx_open_ctx",
            true
        ),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one(
            "rt_ffi_zc_aes256_gcm_ctx_open_noclobb",
            "rt_zc_aes256_gcm_ctx_open_noclobb_ctx",
            true
        ),
        xa_air_rt_w1d_zc_ffi_ctx_wipe_one(
            "rt_ffi_zc_aes256_gcm_ctx_wipe",
            "rt_zc_aes256_gcm_ctx_wipe",
            2048
        ),
        xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_hkdf_sha256_extract", "rt_zc_hkdf_sha256_extract_raw"),
        xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_hkdf_sha256_expand", "rt_zc_hkdf_sha256_expand_raw"),
        [
            routine,
            "rt_ffi_zc_hkdf_sha256_expand_label",
            [[sp, val], [sl, val], [lp, val], [ll, val], [cp, val], [cl, val], [op, val], [ol, val]],
            val,
            ['$x16', ['==', ['tc-load', sandbox], 2], "rt_ffi_sb_cap_val"],
            [
                '$x9',
                [args, ['ptr->i64', [alloca, 64]]],
                [
                    '$x14',
                    [
                        'or',
                        ['==', [call, "rt_ffi_zc_pack2", args, 0, sp, sl], 0],
                        ['==', [call, "rt_ffi_zc_pack2", args, 16, lp, ll], 0],
                        ['==', [call, "rt_ffi_zc_pack2", args, 32, cp, cl], 0],
                        ['==', [call, "rt_ffi_zc_pack2", args, 48, op, ol], 0]
                    ],
                    ['fix-word', [shl, -1, 3]]
                ],
                [ret, ['fix-word', [shl, [call, "rt_zc_hkdf_sha256_expand_label_raw", ['i64->ptr', args]], 3]]]
            ]
        ]
    ].

%% Unexpanded compact Wave 1 Data zero-copy borrowed-buffer crypto and lazy HW probe routines.
% local
xa_air_rt_w1d_zc_crypto_raw() ->
    xa_air_rt_w1d_concat(
        [
            xa_air_rt_w1d_zc_hw_probes(),
            xa_air_rt_w1d_zc_helpers(),
            xa_air_rt_w1d_zc_kernels(),
            xa_air_rt_w1d_zc_cc_builtins(),
            xa_air_rt_w1d_zc_cc_stream_kernels(),
            xa_air_rt_w1d_zc_ecb_ctx_kernels(),
            xa_air_rt_w1d_zc_gcm_ctx_helpers(),
            xa_air_rt_w1d_zc_gcm_ctx_kernels(),
            xa_air_rt_w1d_zc_hkdf_midstate(),
            xa_air_rt_w1d_zc_hkdf_1blk(),
            xa_air_rt_w1d_zc_hkdf_kernels(),
            xa_air_rt_w1d_zc_ffi_wrappers(),
            xa_air_rt_w1d_zc_ffi_ctx_hkdf_wrappers()
        ]
    ).

%% Exported Wave 1 Data zero-copy borrowed-buffer crypto and lazy HW probe routines (eagerly expanded).
xa_air_rt_w1d_zc_crypto_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_w1d_zc_crypto_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Lazy Wave 1 Data zero-copy borrowed-buffer crypto routines (expanded on demand when reachable).
xa_air_rt_w1d_zc_crypto_routines_lazy() ->
    xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_zc_crypto_raw(), w2p, nil, nil).

%% Runtime symbols rooted and exported by the zero-copy crypto verification `.o` / MIR dump CLIs.
% local
xa_air_rt_w1d_zc_test_roots() ->
    [
        "rt_zc_aes128_gcm_seal_ctx",
        "rt_zc_aes128_gcm_open_ctx",
        "rt_zc_aes128_gcm_open_noclobb_ctx",
        "rt_zc_aes256_gcm_seal_ctx",
        "rt_zc_aes256_gcm_open_ctx",
        "rt_zc_aes256_gcm_open_noclobb_ctx",
        "rt_zc_chacha20_poly1305_seal_ctx",
        "rt_zc_chacha20_poly1305_open_ctx",
        "rt_zc_chacha20_poly1305_open_noclobb_ctx",
        "rt_zc_sha256_raw",
        "rt_zc_hmac_sha256_raw",
        "rt_zc_hmac_sha256_trunc_raw",
        "rt_zc_aes128_ecb_block_raw",
        "rt_zc_aes256_ecb_block_raw",
        "rt_zc_chacha20_block_raw",
        "rt_zc_chacha20_hp_mask_raw",
        "rt_zc_chacha20_xor_raw",
        "rt_zc_aes128_ecb_ctx_init",
        "rt_zc_aes128_ecb_ctx_encrypt_block",
        "rt_zc_aes128_ecb_ctx_hp_mask",
        "rt_zc_aes128_ecb_ctx_wipe",
        "rt_zc_aes256_ecb_ctx_init",
        "rt_zc_aes256_ecb_ctx_encrypt_block",
        "rt_zc_aes256_ecb_ctx_hp_mask",
        "rt_zc_aes256_ecb_ctx_wipe",
        "rt_zc_aes128_gcm_ctx_init",
        "rt_zc_aes128_gcm_ctx_seal_ctx",
        "rt_zc_aes128_gcm_ctx_open_ctx",
        "rt_zc_aes128_gcm_ctx_open_noclobb_ctx",
        "rt_zc_aes128_gcm_ctx_wipe",
        "rt_zc_aes256_gcm_ctx_init",
        "rt_zc_aes256_gcm_ctx_seal_ctx",
        "rt_zc_aes256_gcm_ctx_open_ctx",
        "rt_zc_aes256_gcm_ctx_open_noclobb_ctx",
        "rt_zc_aes256_gcm_ctx_wipe",
        "rt_zc_hkdf_sha256_extract_raw",
        "rt_zc_hkdf_sha256_expand_raw",
        "rt_zc_hkdf_sha256_expand_label_raw",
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
        "rt_aead_aes128_ecb_hw",
        "rt_aead_aes256_ecb_hw",
        "rt_aead_aes128_gcm_hw",
        "rt_aead_aes256_gcm_hw",
        "rt_aead_aes128_gcm_fast_hw",
        "rt_aead_aes256_gcm_fast_hw",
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


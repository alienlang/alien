% [Alien pure view (erlang) | 16 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1n_u64_bytes/3, xa_air_rt_w1n_u64s_bytes/2, xa_air_rt_w1n_ryu_bsp_list/0, xa_air_rt_w1n_ryu_binv_list/0, xa_air_rt_w1n_ryu_csp_list/0, xa_air_rt_w1n_ryu_cinv_list/0, xa_air_rt_w1n_p5_list_loop/3, xa_air_rt_w1n_ryu_hot/5, xa_air_rt_w1n_f64_pow10_list/0, xa_air_rt_w1n_pow10_u64_list/0, xa_air_rt_w1n_data/0, xa_air_rt_w1n_parse_fixnum_fast_routine/0, xa_air_rt_w1n_scan_dec_exp_routine/0, xa_air_rt_w1n_f64_binop/4, xa_air_rt_w1n_f64_binops/0, xa_air_rt_w1n_routines/0]).

%% Stage-0 tail-recursive helper extracting fixed-width little-endian bytes from an integer.
xa_air_rt_w1n_u64_bytes(V, K, Acc) ->
    case (K =< 0) of
        true -> lists:reverse(Acc);
        false ->
            Q = al_div(V, 256),
            xa_air_rt_w1n_u64_bytes(Q, (K - 1), al_cons((V - (Q * 256)), Acc))
    end.

%% Flattens a list of 64-bit unsigned table entries into contiguous little-endian raw bytes.
xa_air_rt_w1n_u64s_bytes(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Bs = xa_air_rt_w1n_u64_bytes(al_car(Xs), 8, nil),
            xa_air_rt_w1n_u64s_bytes(al_cdr(Xs), xa_rev_prepend(Bs, Acc))
    end.

%% Returns the Ryu compressed 128-bit positive power-of-5 base table (26 u64 words) for f64 formatting.
xa_air_rt_w1n_ryu_bsp_list() ->
    [
        0,
        1152921504606846976,
        0,
        1490116119384765625,
        1032610780636961552,
        1925929944387235853,
        7910200175544436838,
        1244603055572228341,
        16941905809032713930,
        1608611746708759036,
        13024893955298202172,
        2079081953128979843,
        6607496772837067824,
        1343575221513417750,
        17332926989895652603,
        1736530273035216783,
        13037379183483547984,
        2244412773384604712,
        1605989338741628675,
        1450417759929778918,
        9630225068416591280,
        1874621017369538693,
        665883850346957067,
        1211445438634777304,
        14931890668723713708,
        1565756531257009982
    ].

%% Returns the Ryu compressed 128-bit inverse power-of-5 base table (30 u64 words) for f64 formatting.
xa_air_rt_w1n_ryu_binv_list() ->
    [
        1,
        2305843009213693952,
        5955668970331000884,
        1784059615882449851,
        8982663654677661702,
        1380349269358112757,
        7286864317269821294,
        2135987035920910082,
        7005857020398200553,
        1652639921975621497,
        17965325103354776697,
        1278668206209430417,
        8928596168509315048,
        1978643211784836272,
        10075671573058298858,
        1530901034580419511,
        597001226353042382,
        1184477304306571148,
        1527430471115325346,
        1832889850782397517,
        12533209867169019542,
        1418129833677084982,
        5577825024675947042,
        2194449627517475473,
        11006974540203867551,
        1697873161311732311,
        10313493231639821582,
        1313665730009899186,
        12701016819766672773,
        2032799256770390445
    ].

%% Returns the Ryu carry/correction words used to reconstruct full-precision positive power-of-5 factors.
xa_air_rt_w1n_ryu_csp_list() ->
    [
        0,
        0,
        6442779239488946176,
        6220972010396472661,
        4635703820235900164,
        4922510535042617669,
        4611756388334785872,
        6149196236022088768,
        4617668810500292677,
        5854773340573897045,
        261
    ].

%% Returns the Ryu carry/correction words used to reconstruct full-precision inverse power-of-5 factors.
xa_air_rt_w1n_ryu_cinv_list() ->
    [
        289731507291178324,
        18018882724040704,
        4689748411610628096,
        281767034487892,
        4899916674825715712,
        6148821228368249936,
        4611756388537161044,
        286972551626753,
        384307163839943697,
        4612811919680673024,
        84148496
    ].

%% Generates exact 64-bit powers of 5 (5^0..5^(n-1)) for Ryu scaling and Eisel-Lemire decimal parsing.
xa_air_rt_w1n_p5_list_loop(N, Cur, Acc) ->
    case (N =< 0) of
        true -> lists:reverse(Acc);
        false -> xa_air_rt_w1n_p5_list_loop((N - 1), (Cur * 5), al_cons(Cur, Acc))
    end.

%% Cache the first 64 exact Ryu factors per direction. e is the leading power of two in 5^q.
%% Larger exponents still use the compact tables; both paths return the same 125-bit factor.
xa_air_rt_w1n_ryu_hot(Q, P, E, Inv, Acc) ->
    case (Q >= 64) of
        true -> lists:reverse(Acc);
        false ->
            V = case al_truthy(Inv) of
                true -> (al_div((E * 42535295865117307932921825928971026432), P) + 1);
                false -> al_div((P * 21267647932558653966460912964485513216), E)
            end,
            U = 18446744073709551616,
            Next = (P * 5),
            E4 = (E * 4),
            xa_air_rt_w1n_ryu_hot(
                (Q + 1),
                Next,
                case (Next >= (E4 * 2)) of
                    true -> (E4 * 2);
                    false -> E4
                end,
                Inv,
                [al_div(V, U) | al_cons(al_mod(V, U), Acc)]
            )
    end.

%% Returns IEEE-754 bit patterns for exact f64 powers of 10 (10^0..10^22) for fast float conversion.
xa_air_rt_w1n_f64_pow10_list() ->
    [
        4607182418800017408,
        4621819117588971520,
        4636737291354636288,
        4652007308841189376,
        4666723172467343360,
        4681608360884174848,
        4696837146684686336,
        4711630319722168320,
        4726483295884279808,
        4741671816366391296,
        4756540486875873280,
        4771362005757984768,
        4786511204640096256,
        4801453603149578240,
        4816244402031689728,
        4831355200913801216,
        4846369599423283200,
        4861130398305394688,
        4876203697187506176,
        4891288408196988160,
        4906019910204099648,
        4921056587992461136,
        4936209963552724370
    ].

%% Returns the 19 unsigned 64-bit powers of ten (10^0..10^18) emitted into `rt_d_ryu_pow10_u64` for Ryu float formatting.
xa_air_rt_w1n_pow10_u64_list() ->
    [
        1,
        10,
        100,
        1000,
        10000,
        100000,
        1000000,
        10000000,
        100000000,
        1000000000,
        10000000000,
        100000000000,
        1000000000000,
        10000000000000,
        100000000000000,
        1000000000000000,
        10000000000000000,
        100000000000000000,
        1000000000000000000
    ].

%% Public export returning Wave 1 Numerics static (data ...) forms: special-float/error strings,
%% 2-digit decimal pair table, exact f64 powers of 10, and compressed Ryu tables.
xa_air_rt_w1n_data() ->
    [
        [
            data,
            "rt_d_msg_f64_int",
            "string",
            "f64->int: value is NaN, infinite, or outside the 64-bit integer range\n"
        ],
        [data, "rt_d_nan", "string", "nan"],
        [data, "rt_d_inf", "string", "inf"],
        [data, "rt_d_neg_inf", "string", "-inf"],
        [data, "rt_d_pos_zero", "string", "0.0"],
        [data, "rt_d_neg_zero", "string", "-0.0"],
        [data, "rt_d_zero_str", "string", "0"],
        [data, "rt_d_w1n_sb_mem", "string", "Sandbox memory limit exceeded"],
        [
            data,
            "rt_d_digits100",
            "string",
            "00010203040506070809101112131415161718192021222324252627282930313233343536373839404142434445464748495051525354555657585960616263646566676869707172737475767778798081828384858687888990919293949596979899"
        ],
        [data, "rt_d_f64_pow10", "raw", xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_f64_pow10_list(), nil)],
        [
            data,
            "rt_d_w1n_ryu_hot_pos",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_hot(0, 1, 1, nil, nil), nil)
        ],
        [
            data,
            "rt_d_w1n_ryu_hot_inv",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_hot(0, 1, 1, true, nil), nil)
        ],
        [data, "rt_d_ryu_pow10_u64", "raw", xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_pow10_u64_list(), nil)],
        [data, "rt_d_ryu_p5", "raw", xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_p5_list_loop(26, 1, nil), nil)],
        [data, "rt_d_ryu_bsp", "raw", xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_bsp_list(), nil)],
        [data, "rt_d_ryu_binv", "raw", xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_binv_list(), nil)],
        [data, "rt_d_ryu_csp", "raw", xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_csp_list(), nil)],
        [data, "rt_d_ryu_cinv", "raw", xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_ryu_cinv_list(), nil)]
    ].

%% Scan a bounded byte span once. A non-fixnum result encodes the first digit's offset and the minus flag.
xa_air_rt_w1n_parse_fixnum_fast_routine() ->
    [
        routine,
        "rt_w1n_parse_fixnum_fast",
        [[buf, i64], [n, i64]],
        '->',
        [i64],
        [attrs, noguard],
        ['if', ['<=', n, 0], [ret, 0]],
        [
            'let*',
            [['end', i64, ['+', buf, n]], [p, i64, buf], [c, i64, 0], [mask, i64, 0]],
            [
                while,
                ['u<', p, 'end'],
                ['set!', c, [zext, i64, [load, i8, ['i64->ptr', p], 0]]],
                ['if', ['and', ['!=', c, 32], ['!=', c, 10], ['!=', c, 9], ['!=', c, 13]], [break]],
                ['set!', p, ['+', p, 1]]
            ],
            ['if', ['u>=', p, 'end'], [ret, 0]],
            [
                'if',
                ['==', c, 45],
                [progn, ['set!', mask, -1], ['set!', p, ['+', p, 1]]],
                ['if', ['==', c, 43], ['set!', p, ['+', p, 1]]]
            ],
            [
                'if',
                ['u>', ['-', 'end', p], 18],
                [ret, ['or', [shl, ['-', p, buf], 2], [select, ['==', mask, 0], 1, 3]]]
            ],
            [
                'let',
                [[acc, i64, 0]],
                [
                    while,
                    ['u<', p, 'end'],
                    [
                        'let',
                        [[d, i64, ['-', [zext, i64, [load, i8, ['i64->ptr', p], 0]], 48]]],
                        ['if', ['u>', d, 9], [break]],
                        ['set!', acc, ['+', ['*', acc, 10], d]],
                        ['set!', p, ['+', p, 1]]
                    ]
                ],
                [ret, [shl, ['-', ['xor', acc, mask], mask], 3]]
            ]
        ]
    ].

%% Typed Alien-S decimal exponent scanner leaf (`(slice u8) pos -> i64`, `noguard`, checked `at` proven in bounds).
%% Shared by `rt_el_scan` and `rt_f64_parse_exact`; parses `e`/`E`, optional sign, and digits clamped once `e_val > 10^14`.
xa_air_rt_w1n_scan_dec_exp_routine() ->
    xa_air_rt_s_expand(
        [
            def,
            rt_w1n_scan_dec_exp,
            [[s, [slice, u8]], [pos, i64]],
            '->',
            i64,
            [
                'let*',
                [[n, i64, [len, s]], [i, i64, pos], [e_val, i64, 0], [e_neg, i64, 0]],
                ['if', ['or', ['<', i, 0], ['>=', i, n]], [return, 0]],
                [
                    'let*',
                    [[ce, i64, [at, s, i]]],
                    ['if', ['and', ['!=', ce, 101], ['!=', ce, 69]], [return, 0]],
                    ['set!', i, ['+', i, 1]],
                    [
                        'if',
                        ['<', i, n],
                        [
                            'let*',
                            [[ce1, i64, [at, s, i]]],
                            [
                                'if',
                                ['=', ce1, 45],
                                [progn, ['set!', e_neg, 1], ['set!', i, ['+', i, 1]]],
                                ['if', ['=', ce1, 43], ['set!', i, ['+', i, 1]]]
                            ]
                        ]
                    ],
                    [
                        while,
                        ['<', i, n],
                        [
                            'let*',
                            [[d, i64, ['-', [at, s, i], 48]]],
                            ['if', ['u>', d, 9], [return, ['if', ['!=', e_neg, 0], ['-', 0, e_val], e_val]]],
                            ['if', ['<=', e_val, 100000000000000], ['set!', e_val, ['+', ['*', e_val, 10], d]]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [return, ['if', ['!=', e_neg, 0], ['-', 0, e_val], e_val]]
                ]
            ]
        ]
    ).

%% Emit one binary f64 operation. The common fixnum/boxed-f64 pair needs no calls
%% to the coercer; cold cases still perform the original left-to-right coercions.
xa_air_rt_w1n_f64_binop(Name, SlowName, Op, Pred) ->
    ApplyOp = case al_truthy(Pred) of
        true -> [ret, ['if', [Op, fa, fb], [true], [nil]]];
        false -> [tailcall, "rt_f64_box", [Op, fa, fb]]
    end,
    [
        [
            routine,
            Name,
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                [
                    'let',
                    [[fa, f64, [f, 0.0]], [fb, f64, [f, 0.0]]],
                    [
                        'if',
                        ['==', ['and', wa, 7], 0],
                        ['set!', fa, ['i64->f64', [sar, wa, 3]]],
                        [
                            'if',
                            [
                                'and',
                                ['==', ['and', wa, 7], 5],
                                ['==', ['and', [load, i64, ['i64->ptr', ['-', wa, 5]], 0], 248], 216]
                            ],
                            ['set!', fa, [load, f64, ['i64->ptr', ['-', wa, 5]], 8]],
                            [tailcall, SlowName, a, b]
                        ]
                    ],
                    [
                        'if',
                        ['==', ['and', wb, 7], 0],
                        ['set!', fb, ['i64->f64', [sar, wb, 3]]],
                        [
                            'if',
                            [
                                'and',
                                ['==', ['and', wb, 7], 5],
                                ['==', ['and', [load, i64, ['i64->ptr', ['-', wb, 5]], 0], 248], 216]
                            ],
                            ['set!', fb, [load, f64, ['i64->ptr', ['-', wb, 5]], 8]],
                            [tailcall, SlowName, a, b]
                        ]
                    ],
                    ApplyOp
                ]
            ]
        ],
        [
            routine,
            SlowName,
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            ['let', [[fa, f64, [call, "rt_f64_unbox", a]], [fb, f64, [call, "rt_f64_unbox", b]]], ApplyOp]
        ]
    ].

%% Keep the arithmetic and ordered predicates on the same dispatch path.
xa_air_rt_w1n_f64_binops() ->
    (xa_air_rt_w1n_f64_binop("rt_b_f64_add", "rt_w1n_f64_add_slow", fadd, nil) ++ (xa_air_rt_w1n_f64_binop("rt_b_f64_sub", "rt_w1n_f64_sub_slow", fsub, nil) ++ (xa_air_rt_w1n_f64_binop("rt_b_f64_mul", "rt_w1n_f64_mul_slow", fmul, nil) ++ (xa_air_rt_w1n_f64_binop("rt_b_f64_div", "rt_w1n_f64_div_slow", fdiv, nil) ++ (xa_air_rt_w1n_f64_binop("rt_b_f64_lt", "rt_w1n_f64_lt_slow", 'f<', true) ++ (xa_air_rt_w1n_f64_binop("rt_b_f64_gt", "rt_w1n_f64_gt_slow", 'f>', true) ++ xa_air_rt_w1n_f64_binop("rt_b_f64_eq", "rt_w1n_f64_eq_slow", 'f==', true))))))).

%% Public export returning Wave 1 Numerics Alien-S v2 routines: arbitrary-precision BigInt ops,
%% fixnum/f64 arithmetic, Ryu shortest-decimal f64->str, and Eisel-Lemire/exact str->f64 parsing.
xa_air_rt_w1n_routines() ->
    (xa_air_rt_w1n_f64_binops() ++ [xa_air_rt_w1n_parse_fixnum_fast_routine() | al_cons(xa_air_rt_w1n_scan_dec_exp_routine(), [
    [
        routine,
        "rt_err_f64_int",
        nil,
        '->',
        nil,
        [attrs, noguard, noreturn],
        [tailcall, "rt_fatal_str", [data, "rt_d_msg_f64_int"]]
    ],
    [
        routine,
        "rt_w1n_fatal_sb_mem",
        nil,
        '->',
        nil,
        [attrs, noguard, noreturn],
        [store, i64, ['i64->ptr', ['+', ['tc-load', base], 424]], 0, 1],
        [tailcall, "rt_fatal_str", [data, "rt_d_w1n_sb_mem"]]
    ],
    [
        routine,
        "rt_w1n_ws_prefix",
        [[buf, i64], [n, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let',
            [[i, i64, 0]],
            [
                while,
                ['<', i, n],
                [
                    'let',
                    [[c, i64, [zext, i64, [load, i8, ['i64->ptr', buf], i]]]],
                    ['if', ['and', ['!=', c, 32], ['!=', c, 10], ['!=', c, 9], ['!=', c, 13]], [break]],
                    ['set!', i, ['+', i, 1]]
                ]
            ],
            [ret, i]
        ]
    ],
    [
        routine,
        "rt_w1n_s2n_ws_fuel",
        [[buf, i64], [n, i64]],
        '->',
        nil,
        [attrs, noguard],
        ['call-void', "rt_w1n_sb_charge", ['+', [call, "rt_w1n_ws_prefix", buf, n], 1]]
    ],
    [
        routine,
        "rt_w1n_sb_charge",
        [[cost, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [[tc, i64, ['tc-load', base]]],
            [
                'if',
                ['==', [load, i64, ['i64->ptr', ['+', tc, 320]], 0], 2],
                [
                    'let',
                    [[cur, i64, [load, i64, ['i64->ptr', ['+', tc, 328]], 0]]],
                    [
                        'if',
                        ['<', cur, cost],
                        [
                            progn,
                            [store, i64, ['i64->ptr', ['+', tc, 328]], 0, -1],
                            ['call-void', "rt_sandbox_fuel_err"],
                            [ret]
                        ]
                    ],
                    [store, i64, ['i64->ptr', ['+', tc, 328]], 0, ['-', cur, cost]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_alloc_big",
        [[nlimbs, i64], [sign, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'if',
            ['and', ['u<=', nlimbs, 4], ['u>=', nlimbs, 1], ['!=', ['tc-load', sandbox], 2]],
            [
                'let*',
                [
                    [totb, i64, ['and', ['+', [shl, nlimbs, 2], 31], -8]],
                    [p, i64, ['hp-get']],
                    ['end', i64, ['+', p, totb]]
                ],
                [
                    'if',
                    ['and', ['u>=', 'end', p], ['u<=', 'end', ['hl-get']]],
                    [
                        'let',
                        [[pp, ptr, ['i64->ptr', p]]],
                        ['hp-set', 'end'],
                        [store, i64, pp, 0, ['or', [shl, totb, 8], 48]],
                        [store, i64, pp, 8, sign],
                        [store, i64, pp, 16, nlimbs],
                        [store, i64, pp, 24, 0],
                        ['if', ['u>', nlimbs, 2], [store, i64, pp, 32, 0]],
                        [ret, ['i64->val', ['or', p, 6]]]
                    ]
                ]
            ]
        ],
        [tailcall, "rt_w1n_alloc_big_slow", nlimbs, sign]
    ],
    [
        routine,
        "rt_w1n_alloc_big_slow",
        [[nlimbs, i64], [sign, i64]],
        '->',
        [val],
        [
            'if',
            ['or', ['<', nlimbs, 0], ['>', nlimbs, 134217720]],
            [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
        ],
        [
            'if',
            ['and', ['==', ['tc-load', sandbox], 2], ['>', nlimbs, 4096]],
            [progn, ['call-void', "rt_w1n_fatal_sb_mem"], [ret, [nil]]]
        ],
        [
            'let*',
            [
                [totb, i64, ['and', ['+', [shl, nlimbs, 2], 31], -8]],
                [p, i64, [call, "rt_alloc", totb]],
                [pp, ptr, ['i64->ptr', p]]
            ],
            [store, i64, pp, 0, ['or', [shl, totb, 8], 48]],
            [store, i64, pp, 8, sign],
            [store, i64, pp, 16, nlimbs],
            [
                'let',
                [[off, i64, 24]],
                [
                    while,
                    ['u<', off, totb],
                    [store, i64, ['i64->ptr', ['+', p, off]], 0, 0],
                    ['set!', off, ['+', off, 8]]
                ]
            ],
            [ret, ['i64->val', ['or', p, 6]]]
        ]
    ],
    [
        routine,
        "rt_big_norm",
        [[x, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', x]]],
            ['if', ['==', ['and', w, 7], 0], [ret, x]],
            [
                'let*',
                [
                    [obj, i64, ['-', w, 6]],
                    [n, i64, [load, i64, ['i64->ptr', obj], 16]],
                    [limbs_p, ptr, ['i64->ptr', ['+', obj, 24]]]
                ],
                [
                    while,
                    ['>', n, 0],
                    [
                        'let',
                        [[top, i64, [zext, i64, [load, i32, limbs_p, ['*', ['-', n, 1], 4]]]]],
                        ['if', ['!=', top, 0], [break], ['set!', n, ['-', n, 1]]]
                    ]
                ],
                ['if', ['<=', n, 0], [ret, ['i64->val', 0]]],
                [store, i64, ['i64->ptr', obj], 16, n],
                ['if', ['>', n, 2], [ret, x]],
                [
                    'let',
                    [[u, i64, [zext, i64, [load, i32, limbs_p, 0]]]],
                    ['if', ['==', n, 2], ['set!', u, ['or', u, [shl, [zext, i64, [load, i32, limbs_p, 4]], 32]]]],
                    [
                        'let',
                        [[sign, i64, [load, i64, ['i64->ptr', obj], 8]]],
                        [
                            'if',
                            ['>=', sign, 0],
                            ['if', ['u<=', u, 1152921504606846975], [ret, ['i64->val', [shl, u, 3]]], [ret, x]],
                            ['if', ['u<=', u, 1152921504606846976], [ret, ['i64->val', [shl, ['-', 0, u], 3]]], [ret, x]]
                        ]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_to_big",
        [[x, val]],
        '->',
        [val],
        [
            'let*',
            [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
            ['if', ['==', tg, 6], [ret, x]],
            ['if', ['!=', tg, 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
            [
                'let*',
                [
                    [v, i64, [sar, w, 3]],
                    [sign, i64, ['if', ['<', v, 0], -1, 1]],
                    [u, i64, ['if', ['<', v, 0], ['-', 0, v], v]],
                    [hi, i64, [shr, u, 32]],
                    [nl, i64, ['if', ['==', hi, 0], 1, 2]],
                    [b, val, [call, "rt_alloc_big", nl, sign]],
                    [bo, i64, ['-', ['val->i64', b], 6]],
                    [lp, ptr, ['i64->ptr', ['+', bo, 24]]]
                ],
                [store, i32, lp, 0, [trunc, i32, u]],
                ['if', ['==', nl, 2], [store, i32, lp, 4, [trunc, i32, hi]]],
                [ret, b]
            ]
        ]
    ],
    [
        routine,
        "rt_u64_to_val",
        [[x, i64]],
        '->',
        [val],
        [attrs, noguard],
        ['if', ['u<=', x, 1152921504606846975], [ret, ['i64->val', [shl, x, 3]]]],
        [
            'let*',
            [
                [b, val, [call, "rt_alloc_big", 2, 1]],
                [bo, i64, ['-', ['val->i64', b], 6]],
                [lp, ptr, ['i64->ptr', ['+', bo, 24]]]
            ],
            [store, i32, lp, 0, [trunc, i32, x]],
            [store, i32, lp, 4, [trunc, i32, [shr, x, 32]]],
            [ret, b]
        ]
    ],
    [
        routine,
        "rt_i64_to_val",
        [[x, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'if',
            ['and', ['>=', x, -1152921504606846976], ['<=', x, 1152921504606846975]],
            [ret, ['i64->val', [shl, x, 3]]]
        ],
        ['if', ['>', x, 1152921504606846975], [tailcall, "rt_u64_to_val", x]],
        [
            'let*',
            [
                [u, i64, ['-', 0, x]],
                [b, val, [call, "rt_alloc_big", 2, -1]],
                [bo, i64, ['-', ['val->i64', b], 6]],
                [lp, ptr, ['i64->ptr', ['+', bo, 24]]]
            ],
            [store, i32, lp, 0, [trunc, i32, u]],
            [store, i32, lp, 4, [trunc, i32, [shr, u, 32]]],
            [ret, b]
        ]
    ],
    [
        routine,
        "rt_val_to_i64",
        [[x, val]],
        '->',
        [i64],
        [attrs, noguard],
        [tailcall, "rt_val_to_i64_checked", x, 0]
    ],
    [
        routine,
        "rt_val_to_raw_i64",
        [[x, val]],
        '->',
        [i64],
        [attrs, noguard],
        [tailcall, "rt_val_to_i64_checked", x, 1]
    ],
    [
        routine,
        "rt_val_to_i64_overflow",
        [[raw, i64]],
        '->',
        nil,
        [attrs, noguard],
        ['if', ['==', raw, 0], [tailcall, "rt_prim_oob"]],
        [tailcall, "rt_err_i64raw_ovf"]
    ],
    [
        routine,
        "rt_val_to_i64_checked",
        [[x, val], [raw, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let*',
            [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
            ['if', ['==', tg, 0], [ret, [sar, w, 3]]],
            ['if', ['!=', tg, 6], [progn, ['call-void', "rt_err_not_num"], [ret, 0]]],
            [
                'let*',
                [[obj, i64, ['-', w, 6]], [nl, i64, [load, i64, ['i64->ptr', obj], 16]]],
                ['if', ['u>', nl, 2], [progn, ['call-void', "rt_val_to_i64_overflow", raw], [ret, 0]]],
                [
                    'let',
                    [[u, i64, 0]],
                    [
                        'if',
                        ['>', nl, 0],
                        [
                            'let',
                            [[lp, ptr, ['i64->ptr', ['+', obj, 24]]]],
                            ['set!', u, [zext, i64, [load, i32, lp, 0]]],
                            ['if', ['==', nl, 2], ['set!', u, ['or', u, [shl, [zext, i64, [load, i32, lp, 4]], 32]]]]
                        ]
                    ],
                    [
                        'let',
                        [[sign, i64, [load, i64, ['i64->ptr', obj], 8]]],
                        [
                            'if',
                            ['>=', sign, 0],
                            [
                                progn,
                                [
                                    'if',
                                    ['u>=', u, -9223372036854775808],
                                    [progn, ['call-void', "rt_val_to_i64_overflow", raw], [ret, 0]]
                                ],
                                [ret, u]
                            ],
                            [
                                progn,
                                [
                                    'if',
                                    ['u>', u, -9223372036854775808],
                                    [progn, ['call-void', "rt_val_to_i64_overflow", raw], [ret, 0]]
                                ],
                                [ret, ['-', 0, u]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_big_cmp_abs",
        [[a, val], [b, val]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let*',
            [
                [pa, ptr, ['i64->ptr', ['-', ['val->i64', a], 6]]],
                [pb, ptr, ['i64->ptr', ['-', ['val->i64', b], 6]]],
                [na, i64, [load, i64, pa, 16]],
                [nb, i64, [load, i64, pb, 16]]
            ],
            ['if', ['u<', na, nb], [ret, -1]],
            ['if', ['u>', na, nb], [ret, 1]],
            [
                'let',
                [[i, i64, na]],
                [
                    while,
                    ['>=', i, 2],
                    ['set!', i, ['-', i, 2]],
                    [
                        'let',
                        [[va, i64, [loadx, i64, pa, i, 4, 24]], [vb, i64, [loadx, i64, pb, i, 4, 24]]],
                        ['if', ['!=', va, vb], [ret, [select, ['u<', va, vb], -1, 1]]]
                    ]
                ],
                [
                    'if',
                    ['==', i, 1],
                    [
                        'let',
                        [[va, i32, [load, i32, pa, 24]], [vb, i32, [load, i32, pb, 24]]],
                        ['if', ['!=', va, vb], [ret, [select, ['u<', va, vb], -1, 1]]]
                    ]
                ],
                [ret, 0]
            ]
        ]
    ],
    [
        routine,
        "rt_big_add_abs",
        [[a, val], [b, val], [sign, i64]],
        '->',
        [val],
        [
            'let*',
            [
                [na, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', a], 6]], 16]],
                [nb, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', b], 6]], 16]],
                [a_long, b1, ['u>=', na, nb]],
                [n, i64, [select, a_long, na, nb]],
                [k, i64, [select, a_long, nb, na]]
            ],
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1n_sb_charge", ['+', n, 2]]],
            [
                'let*',
                [
                    [out, val, [call, "rt_alloc_big", ['+', n, 1], sign]],
                    [la, ptr, ['i64->ptr', ['+', ['val->i64', a], 18]]],
                    [lb, ptr, ['i64->ptr', ['+', ['val->i64', b], 18]]],
                    [lo, ptr, ['i64->ptr', ['+', ['val->i64', out], 18]]],
                    [i, i64, 0],
                    [carry, i64, 0]
                ],
                [
                    while,
                    ['u<', i, k],
                    [
                        'let',
                        [
                            [
                                s,
                                i64,
                                ['+', ['+', [zext, i64, [loadx, i32, la, i, 4, 0]], [zext, i64, [loadx, i32, lb, i, 4, 0]]], carry]
                            ]
                        ],
                        [storex, i32, lo, i, 4, 0, [trunc, i32, s]],
                        ['set!', carry, [shr, s, 32]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [
                    'let',
                    [[rest, ptr, ['if', a_long, la, lb]]],
                    [
                        while,
                        ['u<', i, n],
                        [
                            'let',
                            [[s, i64, ['+', [zext, i64, [loadx, i32, rest, i, 4, 0]], carry]]],
                            [storex, i32, lo, i, 4, 0, [trunc, i32, s]],
                            ['set!', carry, [shr, s, 32]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ]
                ],
                [storex, i32, lo, n, 4, 0, [trunc, i32, carry]],
                [tailcall, "rt_big_norm", out]
            ]
        ]
    ],
    [
        routine,
        "rt_big_sub_abs",
        [[a, val], [b, val], [sign, i64]],
        '->',
        [val],
        [
            'let*',
            [[na, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', a], 6]], 16]]],
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1n_sb_charge", ['+', na, 1]]],
            [
                'let*',
                [
                    [out, val, [call, "rt_alloc_big", na, sign]],
                    [nb, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', b], 6]], 16]],
                    [la, ptr, ['i64->ptr', ['+', ['val->i64', a], 18]]],
                    [lb, ptr, ['i64->ptr', ['+', ['val->i64', b], 18]]],
                    [lo, ptr, ['i64->ptr', ['+', ['val->i64', out], 18]]],
                    [i, i64, 0],
                    [borrow, i64, 0]
                ],
                [
                    while,
                    ['u<', i, nb],
                    [
                        'let',
                        [
                            [
                                d,
                                i64,
                                ['-', ['-', [zext, i64, [loadx, i32, la, i, 4, 0]], [zext, i64, [loadx, i32, lb, i, 4, 0]]], borrow]
                            ]
                        ],
                        [storex, i32, lo, i, 4, 0, [trunc, i32, d]],
                        ['set!', borrow, [shr, d, 63]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [
                    while,
                    ['u<', i, na],
                    [
                        'let',
                        [[d, i64, ['-', [zext, i64, [loadx, i32, la, i, 4, 0]], borrow]]],
                        [storex, i32, lo, i, 4, 0, [trunc, i32, d]],
                        ['set!', borrow, [shr, d, 63]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [tailcall, "rt_big_norm", out]
            ]
        ]
    ],
    [
        routine,
        "rt_neg",
        [[x, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', x]]],
            [
                'if',
                ['==', ['and', w, 7], 0],
                ['let-mv', [[d, i64], [ov, b1]], ['sub-ovf', 0, w], ['if', ['not', ov], [ret, ['i64->val', d]]]]
            ],
            [
                'let*',
                [
                    [bx, val, [call, "rt_to_big", x]],
                    [ob0, i64, ['-', ['val->i64', bx], 6]],
                    [nl, i64, [load, i64, ['i64->ptr', ob0], 16]],
                    [sg, i64, ['-', 0, [load, i64, ['i64->ptr', ob0], 8]]],
                    [out, val, [call, "rt_alloc_big", nl, sg]],
                    [lb, ptr, ['i64->ptr', ['+', ['-', ['val->i64', bx], 6], 24]]],
                    [lo, ptr, ['i64->ptr', ['+', ['-', ['val->i64', out], 6], 24]]],
                    [i, i64, 0]
                ],
                [
                    while,
                    ['u<', i, nl],
                    [store, i32, lo, ['*', i, 4], [load, i32, lb, ['*', i, 4]]],
                    ['set!', i, ['+', i, 1]]
                ],
                [tailcall, "rt_big_norm", out]
            ]
        ]
    ],
    [
        routine,
        "rt_f64_both",
        [[a, val], [b, val]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            ['if', ['!=', ['and', wa, 7], 5], [ret, 0]],
            ['if', ['!=', ['and', [load, i64, ['i64->ptr', ['-', wa, 5]], 0], 248], 216], [ret, 0]],
            ['if', ['!=', ['and', wb, 7], 5], [ret, 0]],
            ['if', ['!=', ['and', [load, i64, ['i64->ptr', ['-', wb, 5]], 0], 248], 216], [ret, 0]],
            [ret, 1]
        ]
    ],
    [
        routine,
        "rt_add2",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                ['==', ['and', ['or', wa, wb], 7], 0],
                ['let-mv', [[s, i64], [ov, b1]], ['add-ovf', wa, wb], ['if', ['not', ov], [ret, ['i64->val', s]]]]
            ],
            [tailcall, "rt_w1n_add_slow", a, b]
        ]
    ],
    [
        routine,
        "rt_w1n_add_slow",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        ['if', ['==', [call, "rt_f64_both", a, b], 1], [tailcall, "rt_b_f64_add", a, b]],
        [
            'let*',
            [
                [ba, val, [call, "rt_to_big", a]],
                [bb, val, [call, "rt_to_big", b]],
                [sa, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', ba], 6]], 8]],
                [sb, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', bb], 6]], 8]]
            ],
            ['if', ['==', sa, sb], [tailcall, "rt_big_add_abs", ba, bb, sa]],
            [
                'if',
                ['<', [call, "rt_big_cmp_abs", ba, bb], 0],
                [tailcall, "rt_big_sub_abs", bb, ba, sb],
                [tailcall, "rt_big_sub_abs", ba, bb, sa]
            ]
        ]
    ],
    [
        routine,
        "rt_sub2",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                ['==', ['and', ['or', wa, wb], 7], 0],
                ['let-mv', [[d, i64], [ov, b1]], ['sub-ovf', wa, wb], ['if', ['not', ov], [ret, ['i64->val', d]]]]
            ],
            [tailcall, "rt_w1n_sub_slow", a, b]
        ]
    ],
    [
        routine,
        "rt_w1n_sub_slow",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        ['if', ['==', [call, "rt_f64_both", a, b], 1], [tailcall, "rt_b_f64_sub", a, b]],
        [
            'if',
            ['==', ['tc-load', sandbox], 2],
            [
                'let*',
                [
                    [rhs, val, [call, "rt_neg", b]],
                    [ba, val, [call, "rt_to_big", a]],
                    [bb, val, [call, "rt_to_big", rhs]],
                    [sb, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', bb], 6]], 8]]
                ],
                [tailcall, "rt_w1n_add_big_signed", ba, bb, sb]
            ]
        ],
        [
            'let*',
            [
                [bb, val, [call, "rt_to_big", b]],
                [ba, val, [call, "rt_to_big", a]],
                [bsign, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', bb], 6]], 8]]
            ],
            [
                tailcall,
                "rt_w1n_add_big_signed",
                ba,
                bb,
                [select, ['==', ['val->i64', b], 0], bsign, ['-', 0, bsign]]
            ]
        ]
    ],
    [
        routine,
        "rt_w1n_add_big_signed",
        [[ba, val], [bb, val], [sb, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[sa, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', ba], 6]], 8]]],
            ['if', ['==', sa, sb], [tailcall, "rt_big_add_abs", ba, bb, sa]],
            ['if', ['<', [call, "rt_big_cmp_abs", ba, bb], 0], [tailcall, "rt_big_sub_abs", bb, ba, sb]],
            [tailcall, "rt_big_sub_abs", ba, bb, sa]
        ]
    ],
    [
        routine,
        "rt_mul2",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                ['==', ['and', ['or', wa, wb], 7], 0],
                [
                    'let-mv',
                    [[p, i64], [ov, b1]],
                    ['mul-ovf', [sar, wa, 3], wb],
                    ['if', ['not', ov], [ret, ['i64->val', p]]]
                ]
            ],
            [tailcall, "rt_w1n_mul_slow", a, b]
        ]
    ],
    [
        routine,
        "rt_w1n_mul_slow",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        ['if', ['==', [call, "rt_f64_both", a, b], 1], [tailcall, "rt_b_f64_mul", a, b]],
        [
            'let*',
            [
                [ba, val, [call, "rt_to_big", a]],
                [bb, val, [call, "rt_to_big", b]],
                [oa0, i64, ['-', ['val->i64', ba], 6]],
                [ob0, i64, ['-', ['val->i64', bb], 6]],
                [na, i64, [load, i64, ['i64->ptr', oa0], 16]],
                [nb, i64, [load, i64, ['i64->ptr', ob0], 16]],
                [sa, i64, [load, i64, ['i64->ptr', oa0], 8]],
                [sb, i64, [load, i64, ['i64->ptr', ob0], 8]]
            ],
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1n_sb_charge", ['+', ['*', na, nb], 1]]],
            [
                'let*',
                [
                    [out, val, [call, "rt_alloc_big", ['+', na, nb], ['*', sa, sb]]],
                    [pa, ptr, ['i64->ptr', ['-', ['val->i64', ba], 6]]],
                    [pb, ptr, ['i64->ptr', ['-', ['val->i64', bb], 6]]],
                    [po, ptr, ['i64->ptr', ['-', ['val->i64', out], 6]]]
                ],
                [
                    'if',
                    ['and', ['<=', na, 2], ['<=', nb, 2], ['>=', ['+', na, nb], 2]],
                    [
                        'let*',
                        [
                            [x, i64, [call, "rt_w1n_big_u64", pa, na]],
                            [y, i64, [call, "rt_w1n_big_u64", pb, nb]],
                            [lo, i64, ['*', x, y]]
                        ],
                        [store, i64, po, 24, lo],
                        [
                            'if',
                            ['==', ['+', na, nb], 4],
                            [store, i64, po, 32, [umulh, x, y]],
                            ['if', ['==', ['+', na, nb], 3], [store, i32, po, 32, [trunc, i32, [umulh, x, y]]]]
                        ],
                        [tailcall, "rt_big_norm", out]
                    ]
                ],
                [
                    'let',
                    [[i, i64, 0]],
                    [
                        while,
                        ['u<', i, na],
                        [
                            'let',
                            [
                                [ai, i64, [zext, i64, [loadx, i32, pa, i, 4, 24]]],
                                [loi, ptr, ['ptr+', po, ['+', [shl, i, 2], 24]]],
                                [j, i64, 0],
                                [carry, i64, 0]
                            ],
                            [
                                while,
                                ['u<', j, nb],
                                [
                                    'let*',
                                    [
                                        [bj, i64, [zext, i64, [loadx, i32, pb, j, 4, 24]]],
                                        [cur, i64, [zext, i64, [loadx, i32, loi, j, 4, 0]]],
                                        [prod, i64, ['+', ['+', ['*', ai, bj], cur], carry]]
                                    ],
                                    [storex, i32, loi, j, 4, 0, [trunc, i32, prod]],
                                    ['set!', carry, [shr, prod, 32]],
                                    ['set!', j, ['+', j, 1]]
                                ]
                            ],
                            [storex, i32, loi, j, 4, 0, [trunc, i32, carry]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [tailcall, "rt_big_norm", out]
            ]
        ]
    ],
    [
        routine,
        "rt_w1n_big_u64",
        [[p, ptr], [n, i64]],
        '->',
        [i64],
        [attrs, noguard],
        ['if', ['==', n, 2], [ret, [load, i64, p, 24]]],
        ['if', ['==', n, 1], [ret, [zext, i64, [load, i32, p, 24]]]],
        [ret, 0]
    ],
    [
        routine,
        "rt_w1n_signed_u64",
        [[u, i64], [sign, i64]],
        '->',
        [val],
        [attrs, noguard],
        ['if', ['>=', sign, 0], [tailcall, "rt_u64_to_val", u]],
        ['if', ['u<=', u, 1152921504606846976], [ret, ['i64->val', [shl, ['-', 0, u], 3]]]],
        [
            'let',
            [[out, val, [call, "rt_alloc_big", 2, -1]]],
            [store, i64, ['i64->ptr', ['-', ['val->i64', out], 6]], 24, u],
            [ret, out]
        ]
    ],
    [
        routine,
        "rt_divmod_big",
        [[a, val], [b, val], [is_mod, i64]],
        '->',
        [val],
        [
            'if',
            ['and', ['==', is_mod, 0], ['==', [call, "rt_f64_both", a, b], 1]],
            [tailcall, "rt_b_f64_div", a, b]
        ],
        ['if', ['==', ['val->i64', b], 0], [progn, ['call-void', "rt_div_zero"], [ret, [nil]]]],
        [
            'let*',
            [
                [ba, val, [call, "rt_to_big", a]],
                [bb, val, [call, "rt_to_big", b]],
                [oa0, i64, ['-', ['val->i64', ba], 6]],
                [ob0, i64, ['-', ['val->i64', bb], 6]],
                [sa, i64, [load, i64, ['i64->ptr', oa0], 8]],
                [sb, i64, [load, i64, ['i64->ptr', ob0], 8]],
                [na, i64, [load, i64, ['i64->ptr', oa0], 16]],
                [nb, i64, [load, i64, ['i64->ptr', ob0], 16]]
            ],
            [
                while,
                [
                    'and',
                    ['>', na, 1],
                    ['==', [zext, i64, [load, i32, ['i64->ptr', ['+', oa0, 24]], ['*', ['-', na, 1], 4]]], 0]
                ],
                ['set!', na, ['-', na, 1]]
            ],
            [
                while,
                [
                    'and',
                    ['>', nb, 1],
                    ['==', [zext, i64, [load, i32, ['i64->ptr', ['+', ob0, 24]], ['*', ['-', nb, 1], 4]]], 0]
                ],
                ['set!', nb, ['-', nb, 1]]
            ],
            [
                'if',
                [
                    'or',
                    ['<=', nb, 0],
                    ['and', ['==', nb, 1], ['==', [zext, i64, [load, i32, ['i64->ptr', ['+', ob0, 24]], 0]], 0]]
                ],
                [progn, ['call-void', "rt_div_zero"], [ret, [nil]]]
            ],
            [
                'if',
                ['and', ['<=', na, 2], ['<=', nb, 2], ['!=', ['tc-load', sandbox], 2]],
                [
                    'let*',
                    [
                        [ua, i64, [call, "rt_w1n_big_u64", ['i64->ptr', oa0], na]],
                        [ub, i64, [call, "rt_w1n_big_u64", ['i64->ptr', ob0], nb]],
                        [q, i64, [udiv, ua, ub]],
                        [r, i64, ['-', ua, ['*', q, ub]]]
                    ],
                    [
                        'if',
                        ['==', is_mod, 0],
                        [
                            'if',
                            ['==', sa, sb],
                            [tailcall, "rt_u64_to_val", q],
                            [tailcall, "rt_w1n_signed_u64", ['+', q, [select, ['!=', r, 0], 1, 0]], -1]
                        ]
                    ],
                    ['if', ['and', ['!=', r, 0], ['!=', sa, sb]], ['set!', r, ['-', ub, r]]],
                    [tailcall, "rt_w1n_signed_u64", r, sb]
                ]
            ],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [
                    'call-void',
                    "rt_w1n_sb_charge",
                    [
                        'if',
                        ['or', ['==', nb, 1], ['u<', na, nb]],
                        ['+', na, 1],
                        ['+', ['*', ['-', ['+', na, 1], nb], nb], ['+', na, 1]]
                    ]
                ]
            ],
            [
                'let',
                [
                    [q_big, val, ['if', ['==', is_mod, 0], [call, "rt_alloc_big", na, 1], ['i64->val', 0]]],
                    [r_big, val, ['if', ['!=', is_mod, 0], [call, "rt_alloc_big", ['+', nb, 1], 1], ['i64->val', 0]]],
                    [rem_nz, i64, 0]
                ],
                [
                    'let*',
                    [
                        [la, ptr, ['i64->ptr', ['+', ['-', ['val->i64', ba], 6], 24]]],
                        [lb, ptr, ['i64->ptr', ['+', ['-', ['val->i64', bb], 6], 24]]],
                        [lq, ptr, ['i64->ptr', ['+', ['-', ['val->i64', q_big], 6], 24]]],
                        [lr, ptr, ['i64->ptr', ['+', ['-', ['val->i64', r_big], 6], 24]]]
                    ],
                    [
                        'if',
                        ['==', nb, 1],
                        [
                            'let',
                            [[d0, i64, [zext, i64, [load, i32, lb, 0]]], ['rem', i64, 0], [k, i64, na]],
                            [
                                while,
                                ['>', k, 0],
                                ['set!', k, ['-', k, 1]],
                                [
                                    'let*',
                                    [
                                        [cur, i64, ['or', [shl, 'rem', 32], [zext, i64, [load, i32, la, ['*', k, 4]]]]],
                                        [qdigit, i64, [udiv, cur, d0]]
                                    ],
                                    ['set!', 'rem', ['-', cur, ['*', qdigit, d0]]],
                                    ['if', ['==', is_mod, 0], [store, i32, lq, ['*', k, 4], [trunc, i32, qdigit]]]
                                ]
                            ],
                            ['if', ['!=', 'rem', 0], ['set!', rem_nz, 1]],
                            ['if', ['!=', is_mod, 0], [store, i32, lr, 0, [trunc, i32, 'rem']]]
                        ],
                        [
                            'if',
                            ['u<', na, nb],
                            [
                                'let',
                                [[ci, i64, 0]],
                                [
                                    while,
                                    ['u<', ci, na],
                                    [
                                        'let',
                                        [[w, i32, [load, i32, la, ['*', ci, 4]]]],
                                        ['if', ['!=', [zext, i64, w], 0], ['set!', rem_nz, 1]],
                                        ['if', ['!=', is_mod, 0], [store, i32, lr, ['*', ci, 4], w]]
                                    ],
                                    ['set!', ci, ['+', ci, 1]]
                                ]
                            ],
                            [
                                'let',
                                [[u_buf, val, [nil]], [v_buf, val, [nil]], [lu_i, i64, 0], [lv_i, i64, 0]],
                                [
                                    'if',
                                    ['<=', na, 31],
                                    [progn, ['set!', lu_i, ['ptr->i64', [alloca, 128]]], ['set!', lv_i, ['ptr->i64', [alloca, 128]]]],
                                    [
                                        progn,
                                        ['set!', u_buf, [call, "rt_str_alloc", [shl, ['+', na, 1], 2]]],
                                        ['set!', v_buf, [call, "rt_str_alloc", [shl, nb, 2]]],
                                        ['set!', lu_i, ['+', ['-', ['val->i64', u_buf], 2], 16]],
                                        ['set!', lv_i, ['+', ['-', ['val->i64', v_buf], 2], 16]]
                                    ]
                                ],
                                [
                                    'let*',
                                    [
                                        [la2, ptr, ['i64->ptr', ['+', ['-', ['val->i64', ba], 6], 24]]],
                                        [lb2, ptr, ['i64->ptr', ['+', ['-', ['val->i64', bb], 6], 24]]],
                                        [lq2, ptr, ['i64->ptr', ['+', ['-', ['val->i64', q_big], 6], 24]]],
                                        [lr2, ptr, ['i64->ptr', ['+', ['-', ['val->i64', r_big], 6], 24]]],
                                        [lu, ptr, ['i64->ptr', lu_i]],
                                        [lv, ptr, ['i64->ptr', lv_i]],
                                        [top_b, i64, [zext, i64, [load, i32, lb2, ['*', ['-', nb, 1], 4]]]],
                                        [s, i64, ['-', [clz, top_b], 32]]
                                    ],
                                    [
                                        'if',
                                        ['==', s, 0],
                                        [
                                            'let',
                                            [[ki, i64, 0]],
                                            [
                                                while,
                                                ['u<', ki, nb],
                                                [store, i32, lv, ['*', ki, 4], [load, i32, lb2, ['*', ki, 4]]],
                                                ['set!', ki, ['+', ki, 1]]
                                            ],
                                            ['set!', ki, 0],
                                            [
                                                while,
                                                ['u<', ki, na],
                                                [store, i32, lu, ['*', ki, 4], [load, i32, la2, ['*', ki, 4]]],
                                                ['set!', ki, ['+', ki, 1]]
                                            ],
                                            [store, i32, lu, ['*', na, 4], [trunc, i32, 0]]
                                        ],
                                        [
                                            'let',
                                            [[rs, i64, ['-', 32, s]], [carry, i64, 0], [ki, i64, 0]],
                                            [
                                                while,
                                                ['u<', ki, nb],
                                                [
                                                    'let',
                                                    [[w, i64, [zext, i64, [load, i32, lb2, ['*', ki, 4]]]]],
                                                    [store, i32, lv, ['*', ki, 4], [trunc, i32, ['or', [shl, w, s], carry]]],
                                                    ['set!', carry, [shr, w, rs]],
                                                    ['set!', ki, ['+', ki, 1]]
                                                ]
                                            ],
                                            ['set!', carry, 0],
                                            ['set!', ki, 0],
                                            [
                                                while,
                                                ['u<', ki, na],
                                                [
                                                    'let',
                                                    [[w, i64, [zext, i64, [load, i32, la2, ['*', ki, 4]]]]],
                                                    [store, i32, lu, ['*', ki, 4], [trunc, i32, ['or', [shl, w, s], carry]]],
                                                    ['set!', carry, [shr, w, rs]],
                                                    ['set!', ki, ['+', ki, 1]]
                                                ]
                                            ],
                                            [store, i32, lu, ['*', na, 4], [trunc, i32, carry]]
                                        ]
                                    ],
                                    [
                                        'let',
                                        [
                                            [vn1, i64, [zext, i64, [load, i32, lv, ['*', ['-', nb, 1], 4]]]],
                                            [vn2, i64, [zext, i64, [load, i32, lv, ['*', ['-', nb, 2], 4]]]],
                                            [j, i64, ['-', na, nb]]
                                        ],
                                        [
                                            while,
                                            ['>=', j, 0],
                                            [
                                                'let*',
                                                [
                                                    [luj, ptr, ['i64->ptr', ['+', lu_i, [shl, j, 2]]]],
                                                    [u2, i64, [zext, i64, [load, i32, luj, ['*', nb, 4]]]],
                                                    [u1, i64, [zext, i64, [load, i32, luj, ['*', ['-', nb, 1], 4]]]],
                                                    [u0, i64, [zext, i64, [load, i32, luj, ['*', ['-', nb, 2], 4]]]],
                                                    [num, i64, ['or', [shl, u2, 32], u1]],
                                                    [qhat, i64, [udiv, num, vn1]],
                                                    [rhat, i64, ['-', num, ['*', qhat, vn1]]]
                                                ],
                                                [
                                                    'if',
                                                    ['u>=', qhat, 4294967296],
                                                    [progn, ['set!', qhat, 4294967295], ['set!', rhat, ['-', num, ['*', qhat, vn1]]]]
                                                ],
                                                [
                                                    while,
                                                    ['and', ['u<', rhat, 4294967296], ['u>', ['*', qhat, vn2], ['or', [shl, rhat, 32], u0]]],
                                                    ['set!', qhat, ['-', qhat, 1]],
                                                    ['set!', rhat, ['+', rhat, vn1]]
                                                ],
                                                [
                                                    'let',
                                                    [[mcarry, i64, 0], [sborrow, i64, 0], [mi, i64, 0]],
                                                    [
                                                        while,
                                                        ['u<', mi, nb],
                                                        [
                                                            'let*',
                                                            [
                                                                [vi, i64, [zext, i64, [load, i32, lv, ['*', mi, 4]]]],
                                                                [p, i64, ['+', ['*', qhat, vi], mcarry]],
                                                                [plo, i64, ['and', p, 4294967295]],
                                                                [uji, i64, [zext, i64, [load, i32, luj, ['*', mi, 4]]]],
                                                                [sub, i64, ['-', ['-', uji, plo], sborrow]]
                                                            ],
                                                            ['set!', mcarry, [shr, p, 32]],
                                                            ['set!', sborrow, [select, ['<', sub, 0], 1, 0]],
                                                            [store, i32, luj, ['*', mi, 4], [trunc, i32, sub]],
                                                            ['set!', mi, ['+', mi, 1]]
                                                        ]
                                                    ],
                                                    [
                                                        'let',
                                                        [[tsub, i64, ['-', ['-', [zext, i64, [load, i32, luj, ['*', nb, 4]]], mcarry], sborrow]]],
                                                        [store, i32, luj, ['*', nb, 4], [trunc, i32, tsub]],
                                                        [
                                                            'if',
                                                            ['<', tsub, 0],
                                                            [
                                                                'let',
                                                                [[ac, i64, 0], [ai, i64, 0]],
                                                                ['set!', qhat, ['-', qhat, 1]],
                                                                [
                                                                    while,
                                                                    ['u<', ai, nb],
                                                                    [
                                                                        'let',
                                                                        [
                                                                            [
                                                                                sm,
                                                                                i64,
                                                                                [
                                                                                    '+',
                                                                                    ['+', [zext, i64, [load, i32, luj, ['*', ai, 4]]], [zext, i64, [load, i32, lv, ['*', ai, 4]]]],
                                                                                    ac
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [store, i32, luj, ['*', ai, 4], [trunc, i32, sm]],
                                                                        ['set!', ac, [shr, sm, 32]],
                                                                        ['set!', ai, ['+', ai, 1]]
                                                                    ]
                                                                ],
                                                                [
                                                                    store,
                                                                    i32,
                                                                    luj,
                                                                    ['*', nb, 4],
                                                                    [trunc, i32, ['+', [zext, i64, [load, i32, luj, ['*', nb, 4]]], ac]]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                ['if', ['==', is_mod, 0], [store, i32, lq2, ['*', j, 4], [trunc, i32, qhat]]]
                                            ],
                                            ['set!', j, ['-', j, 1]]
                                        ],
                                        [
                                            'if',
                                            ['!=', is_mod, 0],
                                            [
                                                'if',
                                                ['==', s, 0],
                                                [
                                                    'let',
                                                    [[ri, i64, 0]],
                                                    [
                                                        while,
                                                        ['u<', ri, nb],
                                                        [store, i32, lr2, ['*', ri, 4], [load, i32, lu, ['*', ri, 4]]],
                                                        ['set!', ri, ['+', ri, 1]]
                                                    ]
                                                ],
                                                [
                                                    'let',
                                                    [[ls, i64, ['-', 32, s]], [ri, i64, 0], [nbm1, i64, ['-', nb, 1]]],
                                                    [
                                                        while,
                                                        ['u<', ri, nbm1],
                                                        [
                                                            'let',
                                                            [
                                                                [w0, i64, [zext, i64, [load, i32, lu, ['*', ri, 4]]]],
                                                                [w1, i64, [zext, i64, [load, i32, lu, ['*', ['+', ri, 1], 4]]]]
                                                            ],
                                                            [store, i32, lr2, ['*', ri, 4], [trunc, i32, ['or', [shr, w0, s], [shl, w1, ls]]]],
                                                            ['set!', ri, ['+', ri, 1]]
                                                        ]
                                                    ],
                                                    [
                                                        'let',
                                                        [[wlast, i64, [zext, i64, [load, i32, lu, ['*', nbm1, 4]]]]],
                                                        [store, i32, lr2, ['*', nbm1, 4], [trunc, i32, [shr, wlast, s]]]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['!=', sa, sb],
                                                [
                                                    'let',
                                                    [[ri, i64, 0]],
                                                    [
                                                        while,
                                                        ['u<', ri, nb],
                                                        ['if', ['!=', [zext, i64, [load, i32, lu, ['*', ri, 4]]], 0], [progn, ['set!', rem_nz, 1], [break]]],
                                                        ['set!', ri, ['+', ri, 1]]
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
                        ['==', is_mod, 0],
                        [
                            'let',
                            [[qv, val, [call, "rt_big_norm", q_big]]],
                            ['if', ['==', sa, sb], [ret, qv]],
                            ['if', ['!=', rem_nz, 0], ['set!', qv, [call, "rt_add2", qv, ['i64->val', 8]]]],
                            [tailcall, "rt_neg", qv]
                        ],
                        [
                            'let',
                            [[rv, val, [call, "rt_big_norm", r_big]]],
                            ['if', ['==', ['val->i64', rv], 0], [ret, ['i64->val', 0]]],
                            [
                                'if',
                                ['==', sa, sb],
                                ['if', ['>=', sb, 0], [ret, rv], [tailcall, "rt_neg", rv]],
                                ['let', [[br, val, [call, "rt_to_big", rv]]], [tailcall, "rt_big_sub_abs", bb, br, sb]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_div2",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                ['and', ['==', ['and', ['or', wa, wb], 7], 0], ['!=', wb, 0]],
                [
                    'if',
                    ['not', ['and', ['==', wa, -9223372036854775808], ['==', wb, -8]]],
                    [
                        'let',
                        [[q, i64, [sdiv, wa, wb]]],
                        ['if', ['and', ['<', ['xor', wa, wb], 0], ['!=', wa, ['*', q, wb]]], ['set!', q, ['-', q, 1]]],
                        [ret, ['i64->val', [shl, q, 3]]]
                    ]
                ]
            ],
            [tailcall, "rt_divmod_big", a, b, 0]
        ]
    ],
    [
        routine,
        "rt_mod2",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                ['and', ['==', ['and', ['or', wa, wb], 7], 0], ['!=', wb, 0]],
                [
                    'if',
                    ['not', ['and', ['==', wa, -9223372036854775808], ['==', wb, -8]]],
                    [
                        'let',
                        [[r, i64, [srem, wa, wb]]],
                        ['if', ['and', ['!=', r, 0], ['<', ['xor', r, wb], 0]], ['set!', r, ['+', r, wb]]],
                        [ret, ['i64->val', r]]
                    ]
                ]
            ],
            [
                'if',
                [
                    'and',
                    ['==', ['and', wa, 7], 6],
                    ['==', ['and', wb, 7], 0],
                    ['!=', wb, 0],
                    ['!=', ['tc-load', sandbox], 2]
                ],
                [tailcall, "rt_w1n_mod_big_fixnum", a, b]
            ]
        ],
        [tailcall, "rt_divmod_big", a, b, 1]
    ],
    [
        routine,
        "rt_w1n_mod_big_fixnum",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [
                [p, ptr, ['i64->ptr', ['-', ['val->i64', a], 6]]],
                [n, i64, [load, i64, p, 16]],
                [divisor, i64, [sar, ['val->i64', b], 3]],
                [d, i64, [select, ['<', divisor, 0], ['-', 0, divisor], divisor]],
                [r, i64, 0]
            ],
            [
                'if',
                ['u<=', d, 4294967295],
                [
                    'let',
                    [[k, i64, n]],
                    [
                        while,
                        ['>', k, 0],
                        ['set!', k, ['-', k, 1]],
                        ['set!', r, [urem, ['or', [shl, r, 32], [zext, i64, [loadx, i32, p, k, 4, 24]]], d]]
                    ]
                ],
                [
                    'if',
                    ['==', n, 2],
                    ['set!', r, [urem, [load, i64, p, 24], d]],
                    [tailcall, "rt_divmod_big", a, b, 1]
                ]
            ],
            [
                'if',
                ['!=', r, 0],
                [
                    'let',
                    [[sa, i64, [load, i64, p, 8]]],
                    ['if', ['<', ['xor', sa, divisor], 0], ['set!', r, ['-', d, r]]],
                    ['if', ['<', divisor, 0], ['set!', r, ['-', 0, r]]]
                ]
            ],
            [ret, ['i64->val', [shl, r, 3]]]
        ]
    ],
    [
        routine,
        "rt_cmp",
        [[a, val], [b, val]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                ['==', ['and', ['or', wa, wb], 7], 0],
                [progn, ['if', ['<', wa, wb], [ret, -1]], ['if', ['>', wa, wb], [ret, 1]], [ret, 0]]
            ],
            [tailcall, "rt_w1n_cmp_slow", a, b]
        ]
    ],
    [
        routine,
        "rt_w1n_cmp_slow",
        [[a, val], [b, val]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let*',
            [
                [wa, i64, ['val->i64', a]],
                [wb, i64, ['val->i64', b]],
                [ta, i64, ['and', wa, 7]],
                [tb, i64, ['and', wb, 7]]
            ],
            [
                'if',
                [
                    'and',
                    ['==', ta, 5],
                    ['==', tb, 5],
                    ['==', ['and', [load, i64, ['i64->ptr', ['-', wa, 5]], 0], 248], 216],
                    ['==', ['and', [load, i64, ['i64->ptr', ['-', wb, 5]], 0], 248], 216]
                ],
                [
                    'let',
                    [
                        [fa, f64, [load, f64, ['i64->ptr', ['-', wa, 5]], 8]],
                        [fb, f64, [load, f64, ['i64->ptr', ['-', wb, 5]], 8]]
                    ],
                    ['if', ['not', ['f-ord', fa, fb]], [ret, 2]],
                    ['if', ['f<', fa, fb], [ret, -1]],
                    ['if', ['f>', fa, fb], [ret, 1]],
                    [ret, 0]
                ]
            ],
            [
                'if',
                ['and', ['==', ta, 6], ['==', tb, 6]],
                [
                    'let',
                    [
                        [sa, i64, [load, i64, ['i64->ptr', ['-', wa, 6]], 8]],
                        [sb, i64, [load, i64, ['i64->ptr', ['-', wb, 6]], 8]]
                    ],
                    ['if', ['!=', sa, sb], [ret, sa]],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        ['call-void', "rt_w1n_sb_charge", ['+', [shr, [load, i64, ['i64->ptr', ['-', wa, 6]], 16], 6], 1]]
                    ],
                    ['if', ['>=', sa, 0], [tailcall, "rt_big_cmp_abs", a, b]],
                    [ret, ['-', 0, [call, "rt_big_cmp_abs", a, b]]]
                ]
            ],
            [
                'if',
                ['and', ['==', ta, 0], ['==', tb, 6]],
                [ret, ['-', 0, [load, i64, ['i64->ptr', ['-', wb, 6]], 8]]]
            ],
            ['if', ['and', ['==', ta, 6], ['==', tb, 0]], [ret, [load, i64, ['i64->ptr', ['-', wa, 6]], 8]]],
            ['call-void', "rt_err_not_num"],
            [ret, 0]
        ]
    ],
    [
        routine,
        "rt_cmp_i",
        [[a, val], [b, val]],
        '->',
        [i64],
        [attrs, noguard],
        ['if', ['==', [call, "rt_f64_both", a, b], 1], [progn, ['call-void', "rt_err_not_num"], [ret, 0]]],
        [tailcall, "rt_cmp", a, b]
    ],
    [
        routine,
        "rt_b_lt",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        ['let', [[c, i64, [call, "rt_cmp", a, b]]], [ret, ['if', ['==', c, -1], [true], [nil]]]]
    ],
    [
        routine,
        "rt_b_gt",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        ['let', [[c, i64, [call, "rt_cmp", a, b]]], [ret, ['if', ['==', c, 1], [true], [nil]]]]
    ],
    [
        routine,
        "rt_b_le",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[c, i64, [call, "rt_cmp_i", a, b]]],
            [ret, ['if', ['or', ['==', c, -1], ['==', c, 0]], [true], [nil]]]
        ]
    ],
    [
        routine,
        "rt_b_ge",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[c, i64, [call, "rt_cmp_i", a, b]]],
            [ret, ['if', ['or', ['==', c, 1], ['==', c, 0]], [true], [nil]]]
        ]
    ],
    [
        routine,
        "rt_b_num_eq",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        ['let', [[c, i64, [call, "rt_cmp", a, b]]], [ret, ['if', ['==', c, 0], [true], [nil]]]]
    ],
    [
        routine,
        "rt_b_fx_add",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                ['!=', ['and', ['or', wa, wb], 7], 0],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [ret, ['i64->val', ['+', wa, wb]]]
        ]
    ],
    [
        routine,
        "rt_b_fx_sub",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                ['!=', ['and', ['or', wa, wb], 7], 0],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [ret, ['i64->val', ['-', wa, wb]]]
        ]
    ],
    [
        routine,
        "rt_b_fx_mul",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                ['!=', ['and', ['or', wa, wb], 7], 0],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [ret, ['i64->val', ['*', [sar, wa, 3], wb]]]
        ]
    ],
    [
        routine,
        "rt_b_fx_div",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                ['!=', ['and', ['or', wa, wb], 7], 0],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            ['if', ['==', wb, 0], [progn, ['call-void', "rt_div_zero"], [ret, [nil]]]],
            [
                'let*',
                [
                    [ax, i64, [sar, wa, 3]],
                    [bx, i64, [sar, wb, 3]],
                    [q, i64, [sdiv, ax, bx]],
                    [r, i64, [srem, ax, bx]]
                ],
                ['if', ['and', ['!=', r, 0], ['<', ['xor', r, bx], 0]], ['set!', q, ['-', q, 1]]],
                [ret, ['i64->val', [shl, q, 3]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_fx_mod",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                ['!=', ['and', ['or', wa, wb], 7], 0],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            ['if', ['==', wb, 0], [progn, ['call-void', "rt_div_zero"], [ret, [nil]]]],
            [
                'let*',
                [[ax, i64, [sar, wa, 3]], [bx, i64, [sar, wb, 3]], [r, i64, [srem, ax, bx]]],
                ['if', ['and', ['!=', r, 0], ['<', ['xor', r, bx], 0]], ['set!', r, ['+', r, bx]]],
                [ret, ['i64->val', [shl, r, 3]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_fx_lt",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                ['!=', ['and', ['or', wa, wb], 7], 0],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [ret, ['if', ['<', wa, wb], [true], [nil]]]
        ]
    ],
    [
        routine,
        "rt_b_fx_gt",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                ['!=', ['and', ['or', wa, wb], 7], 0],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [ret, ['if', ['>', wa, wb], [true], [nil]]]
        ]
    ],
    [
        routine,
        "rt_b_fx_le",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                ['!=', ['and', ['or', wa, wb], 7], 0],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [ret, ['if', ['<=', wa, wb], [true], [nil]]]
        ]
    ],
    [
        routine,
        "rt_b_fx_ge",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                ['!=', ['and', ['or', wa, wb], 7], 0],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [ret, ['if', ['>=', wa, wb], [true], [nil]]]
        ]
    ],
    [
        routine,
        "rt_b_fx_eq",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                ['!=', ['and', ['or', wa, wb], 7], 0],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [ret, ['if', ['==', wa, wb], [true], [nil]]]
        ]
    ],
    [
        routine,
        "rt_b_fx_sub_v",
        [[argc, i64], [argv, ptr]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[av, i64, ['ptr->i64', argv]]],
            [
                'if',
                ['==', argc, 1],
                [
                    'let',
                    [[w0, i64, ['val->i64', [loadx, val, ['i64->ptr', av], 0, 8, 0]]]],
                    ['if', ['!=', ['and', w0, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                    [ret, ['i64->val', ['-', 0, w0]]]
                ]
            ],
            [
                'if',
                ['==', argc, 2],
                [
                    'let',
                    [
                        [w0, i64, ['val->i64', [loadx, val, ['i64->ptr', av], 0, 8, 0]]],
                        [w1, i64, ['val->i64', [loadx, val, ['i64->ptr', av], 1, 8, 0]]]
                    ],
                    [
                        'if',
                        ['!=', ['and', ['or', w0, w1], 7], 0],
                        [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                    ],
                    [ret, ['i64->val', ['-', w0, w1]]]
                ]
            ],
            ['call-void', "rt_err_arity"],
            [ret, [nil]]
        ]
    ],
    [
        routine,
        "rt_b_number_to_string",
        [[n, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', n]]],
            [
                'if',
                ['==', ['and', w, 7], 0],
                [
                    progn,
                    [
                        'if',
                        ['u<=', w, 72],
                        [
                            'let',
                            [[tbl, i64, ['val->i64', [data, "rt_d_byte_strs"]]]],
                            [ret, ['i64->val', ['or', ['+', tbl, ['+', ['*', w, 3], 1152]], 2]]]
                        ]
                    ],
                    [
                        'let',
                        [[mask, i64, [sar, w, 63]], [x, i64, [sar, w, 3]]],
                        [tailcall, "rt_w1n_fmt_u64", ['-', ['xor', x, mask], mask], ['and', mask, 1]]
                    ]
                ]
            ],
            ['if', ['==', ['and', w, 7], 6], [tailcall, "rt_w1n_fmt_big", n]],
            [tailcall, "rt_w1n_fmt_bad"]
        ]
    ],
    [
        routine,
        "rt_w1n_fmt_bad",
        nil,
        '->',
        [val],
        [attrs, noguard, noreturn],
        ['call-void', "rt_err_not_num"],
        [ret, [nil]]
    ],
    [
        routine,
        "rt_w1n_fmt_u64_d8",
        [[u, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [
                [tbl, ptr, ['i64->ptr', ['+', ['val->i64', [data, "rt_d_digits100"]], 14]]],
                [q, i64, [shr, [umulh, u, 3777893186295716171], 11]],
                [r, i64, ['-', u, ['*', q, 10000]]],
                [rhi, i64, [shr, ['*', r, 5243], 19]],
                [rlo, i64, ['-', r, ['*', rhi, 100]]],
                [
                    lo4,
                    i64,
                    [
                        'or',
                        [zext, i64, [loadx, i16, tbl, rhi, 2, 0]],
                        [shl, [zext, i64, [loadx, i16, tbl, rlo, 2, 0]], 16]
                    ]
                ],
                [digits, i64, 0],
                [slen, i64, 0]
            ],
            [
                'if',
                ['u<', q, 10],
                [progn, ['set!', digits, ['or', ['+', q, 48], [shl, lo4, 8]]], ['set!', slen, 5]],
                [
                    'let*',
                    [
                        [qhi, i64, [shr, ['*', q, 5243], 19]],
                        [qlo, i64, ['-', q, ['*', qhi, 100]]],
                        [ql2, i64, [zext, i64, [loadx, i16, tbl, qlo, 2, 0]]]
                    ],
                    [
                        'if',
                        ['==', qhi, 0],
                        [progn, ['set!', digits, ['or', ql2, [shl, lo4, 16]]], ['set!', slen, 6]],
                        [
                            'if',
                            ['u<', qhi, 10],
                            [
                                progn,
                                ['set!', digits, ['or', ['or', ['+', qhi, 48], [shl, ql2, 8]], [shl, lo4, 24]]],
                                ['set!', slen, 7]
                            ],
                            [
                                progn,
                                [
                                    'set!',
                                    digits,
                                    ['or', ['or', [zext, i64, [loadx, i16, tbl, qhi, 2, 0]], [shl, ql2, 16]], [shl, lo4, 32]]
                                ],
                                ['set!', slen, 8]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'let',
                [[hp, i64, ['hp-get']]],
                [
                    'if',
                    ['==', slen, 8],
                    [
                        'let',
                        [['end', i64, ['+', hp, 32]]],
                        [
                            'if',
                            ['or', ['u<', 'end', hp], ['u>', 'end', ['hl-get']]],
                            [tailcall, "rt_w1n_fmt_u64_long", u, 0]
                        ],
                        ['hp-set', 'end'],
                        [
                            'let',
                            [[p, ptr, ['i64->ptr', hp]]],
                            [store, i64, p, 0, 8208],
                            [store, i64, p, 8, 8],
                            [store, i64, p, 16, digits],
                            [store, i64, p, 24, 0],
                            [ret, ['i64->val', ['or', hp, 2]]]
                        ]
                    ],
                    [
                        'let',
                        [['end', i64, ['+', hp, 24]]],
                        [
                            'if',
                            ['or', ['u<', 'end', hp], ['u>', 'end', ['hl-get']]],
                            [tailcall, "rt_w1n_fmt_u64_long", u, 0]
                        ],
                        ['hp-set', 'end'],
                        [
                            'let',
                            [[p, ptr, ['i64->ptr', hp]]],
                            [store, i64, p, 0, 6160],
                            [store, i64, p, 8, slen],
                            [store, i64, p, 16, digits],
                            [ret, ['i64->val', ['or', hp, 2]]]
                        ]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1n_fmt_u64",
        [[u, i64], [neg, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'if',
            ['u>=', u, 10000],
            [
                'if',
                ['and', ['==', neg, 0], ['u<', u, 100000000]],
                [tailcall, "rt_w1n_fmt_u64_d8", u],
                [tailcall, "rt_w1n_fmt_u64_long", u, neg]
            ]
        ],
        [
            'let*',
            [
                [tbl, ptr, ['i64->ptr', ['+', ['val->i64', [data, "rt_d_digits100"]], 14]]],
                [digits, i64, 0],
                [len, i64, 0]
            ],
            [
                'if',
                ['u<', u, 10],
                [progn, ['set!', digits, ['+', u, 48]], ['set!', len, 1]],
                [
                    'let*',
                    [
                        [q, i64, [shr, ['*', u, 5243], 19]],
                        [r, i64, ['-', u, ['*', q, 100]]],
                        [lo, i64, [zext, i64, [loadx, i16, tbl, r, 2, 0]]]
                    ],
                    [
                        'if',
                        ['==', q, 0],
                        [progn, ['set!', digits, lo], ['set!', len, 2]],
                        [
                            'if',
                            ['u<', q, 10],
                            [progn, ['set!', digits, ['or', ['+', q, 48], [shl, lo, 8]]], ['set!', len, 3]],
                            [
                                progn,
                                ['set!', digits, ['or', [zext, i64, [loadx, i16, tbl, q, 2, 0]], [shl, lo, 16]]],
                                ['set!', len, 4]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'if',
                ['!=', neg, 0],
                [progn, ['set!', digits, ['or', [shl, digits, 8], 45]], ['set!', len, ['+', len, 1]]]
            ],
            [
                'let*',
                [[hp, i64, ['hp-get']], ['end', i64, ['+', hp, 24]]],
                [
                    'if',
                    ['or', ['u<', 'end', hp], ['u>', 'end', ['hl-get']]],
                    [tailcall, "rt_w1n_fmt_short_slow", digits, len]
                ],
                ['hp-set', 'end'],
                [
                    'let',
                    [[p, ptr, ['i64->ptr', hp]]],
                    [store, i64, p, 0, 6160],
                    [store, i64, p, 8, len],
                    [store, i64, p, 16, digits],
                    [ret, ['i64->val', ['or', hp, 2]]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1n_fmt_short_slow",
        [[digits, i64], [len, i64]],
        '->',
        [val],
        [
            'let',
            [[s, val, [call, "rt_str_alloc", len]]],
            [store, i64, ['i64->ptr', ['-', ['val->i64', s], 2]], 16, digits],
            [ret, s]
        ]
    ],
    [
        routine,
        "rt_w1n_fmt_u64_long",
        [[u, i64], [neg, i64]],
        '->',
        [val],
        [
            'let*',
            [
                [buf, ptr, [alloca, 32]],
                [tbl_i, i64, ['+', ['val->i64', [data, "rt_d_digits100"]], 14]],
                [m10k, i64, 3777893186295716171],
                [wp, ptr, ['ptr+', buf, 24]]
            ],
            [
                while,
                ['u>=', u, 10000],
                [
                    'let*',
                    [
                        [q, i64, [shr, [umulh, u, m10k], 11]],
                        [r, i64, ['-', u, ['*', q, 10000]]],
                        [rhi, i64, [shr, ['*', r, 5243], 19]],
                        [rlo, i64, ['-', r, ['*', rhi, 100]]]
                    ],
                    ['set!', u, q],
                    ['set!', wp, ['ptr+', wp, -4]],
                    [store, i16, wp, 0, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, rhi, 1]]], 0]],
                    [store, i16, wp, 2, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, rlo, 1]]], 0]]
                ]
            ],
            [
                'if',
                ['u>=', u, 100],
                [
                    'let*',
                    [[q, i64, [shr, ['*', u, 5243], 19]], [r, i64, ['-', u, ['*', q, 100]]]],
                    ['set!', u, q],
                    ['set!', wp, ['ptr+', wp, -2]],
                    [store, i16, wp, 0, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, r, 1]]], 0]]
                ]
            ],
            [
                'if',
                ['u>=', u, 10],
                [
                    progn,
                    ['set!', wp, ['ptr+', wp, -2]],
                    [store, i16, wp, 0, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, u, 1]]], 0]]
                ],
                [progn, ['set!', wp, ['ptr+', wp, -1]], [store, i8, wp, 0, [trunc, i8, ['+', u, 48]]]]
            ],
            ['if', ['!=', neg, 0], [progn, ['set!', wp, ['ptr+', wp, -1]], [store, i8, wp, 0, [trunc, i8, 45]]]],
            [
                'let*',
                [
                    [src_i, i64, ['ptr->i64', wp]],
                    [len, i64, ['-', ['+', ['ptr->i64', buf], 24], src_i]],
                    [totb, i64, ['and', ['+', len, 24], -8]],
                    [hp0, i64, ['hp-get']],
                    [hlim, i64, ['hl-get']],
                    [hnxt, i64, ['+', hp0, totb]]
                ],
                [
                    'if',
                    ['and', ['u>=', hnxt, hp0], ['u<=', hnxt, hlim]],
                    [
                        'let',
                        [[pp, ptr, ['i64->ptr', hp0]]],
                        ['hp-set', hnxt],
                        [store, i64, pp, 0, ['or', [shl, totb, 8], 16]],
                        [store, i64, pp, 8, len],
                        [store, i64, pp, 16, [load, i64, ['i64->ptr', src_i], 0]],
                        ['if', ['>', len, 8], [store, i64, pp, 24, [load, i64, ['i64->ptr', src_i], 8]]],
                        ['if', ['>', len, 16], [store, i64, pp, 32, [load, i64, ['i64->ptr', src_i], 16]]],
                        [store, i8, pp, ['+', 16, len], [trunc, i8, 0]],
                        [ret, ['i64->val', ['or', hp0, 2]]]
                    ]
                ],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc", len]],
                        [dst, ptr, ['i64->ptr', ['+', ['-', ['val->i64', out], 2], 16]]]
                    ],
                    [memcpy, dst, ['i64->ptr', src_i], len],
                    [ret, out]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1n_fmt_big",
        [[n, val]],
        '->',
        [val],
        [
            'let*',
            [
                [obj, ptr, ['i64->ptr', ['-', ['val->i64', n], 6]]],
                [sign, i64, [load, i64, obj, 8]],
                [nl, i64, [load, i64, obj, 16]]
            ],
            ['if', ['<=', nl, 0], [ret, [data, "rt_d_zero_str"]]],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                ['call-void', "rt_w1n_sb_charge", ['+', ['*', nl, nl], ['+', nl, 1]]]
            ],
            [
                'if',
                ['<=', nl, 2],
                [
                    'let*',
                    [
                        [p, ptr, ['i64->ptr', ['-', ['val->i64', n], 6]]],
                        [lo, i64, [zext, i64, [load, i32, p, 24]]],
                        [hi, i64, ['if', ['==', nl, 2], [zext, i64, [load, i32, p, 28]], 0]],
                        [u, i64, ['or', lo, [shl, hi, 32]]]
                    ],
                    ['if', ['==', u, 0], [ret, [data, "rt_d_zero_str"]]],
                    [tailcall, "rt_w1n_fmt_u64", u, [select, ['<', sign, 0], 1, 0]]
                ]
            ],
            [
                'if',
                ['and', ['>', nl, 32], ['<=', nl, 256], ['!=', ['tc-load', sandbox], 2]],
                [
                    'let',
                    [[floor, i64, ['tc-load', 'stack-limit']], [fp, i64, ['fp-get']]],
                    [
                        'if',
                        ['and', ['!=', floor, 0], ['u>', fp, floor], ['u>', ['-', fp, floor], 8192]],
                        [tailcall, "rt_w1n_fmt_big_stack", n, nl, sign]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [maxd, i64, ['+', ['*', nl, 10], 16]],
                    [digits, val, [nil]],
                    [use_stk, i64, [select, ['<=', nl, 32], 1, 0]],
                    [work, i64, ['ptr->i64', [alloca, 128]]],
                    [buf, i64, ['ptr->i64', [alloca, 352]]]
                ],
                [
                    'if',
                    ['==', use_stk, 0],
                    [
                        'let',
                        [[limbs, val, [call, "rt_alloc_big", nl, 1]]],
                        ['set!', digits, [call, "rt_str_alloc", maxd]],
                        ['set!', work, ['+', ['val->i64', limbs], 18]],
                        ['set!', buf, ['+', ['val->i64', digits], 14]]
                    ]
                ],
                [
                    'let',
                    [[wp, i64, [call, "rt_w1n_fmt_big_digits", n, nl, sign, ['i64->ptr', work], ['i64->ptr', buf], maxd]]],
                    ['if', ['<', wp, 0], [ret, [data, "rt_d_zero_str"]]],
                    [
                        'let*',
                        [
                            [out_len, i64, ['-', maxd, wp]],
                            [out, val, [call, "rt_str_alloc", out_len]],
                            [src, i64, ['if', ['!=', use_stk, 0], buf, ['+', ['val->i64', digits], 14]]],
                            [dst, ptr, ['i64->ptr', ['+', ['val->i64', out], 14]]]
                        ],
                        [memcpy, dst, ['i64->ptr', ['+', src, wp]], out_len],
                        [ret, out]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1n_fmt_big_stack",
        [[n, val], [nl, i64], [sign, i64]],
        '->',
        [val],
        [
            'let*',
            [
                [work, ptr, [alloca, 1024]],
                [buf, i64, ['ptr->i64', [alloca, 2576]]],
                [cap, i64, ['+', ['*', nl, 10], 16]],
                [wp, i64, [call, "rt_w1n_fmt_big_digits", n, nl, sign, work, ['i64->ptr', buf], cap]]
            ],
            ['if', ['<', wp, 0], [ret, [data, "rt_d_zero_str"]]],
            [
                'let*',
                [[len, i64, ['-', cap, wp]], [out, val, [call, "rt_str_alloc", len]]],
                [memcpy, ['i64->ptr', ['+', ['val->i64', out], 14]], ['i64->ptr', ['+', buf, wp]], len],
                [ret, out]
            ]
        ]
    ],
    [
        routine,
        "rt_w1n_fmt_big_digits",
        [[n, val], [nl, i64], [sign, i64], [work, ptr], [digits, ptr], [maxd, i64]],
        '->',
        [i64],
        [memcpy, work, ['i64->ptr', ['+', ['val->i64', n], 18]], [shl, nl, 2]],
        [
            'let',
            [
                [cur_n, i64, nl],
                [wp, i64, maxd],
                [tbl, ptr, ['i64->ptr', ['+', ['val->i64', [data, "rt_d_digits100"]], 14]]],
                [m1e9, i64, 4835703278458517],
                [m25, i64, 2951479051793528259]
            ],
            [
                while,
                ['>', cur_n, 0],
                [
                    'if',
                    ['!=', [loadx, i32, work, ['-', cur_n, 1], 4, 0], 0],
                    [break],
                    ['set!', cur_n, ['-', cur_n, 1]]
                ]
            ],
            ['if', ['<=', cur_n, 0], [ret, -1]],
            [
                while,
                ['>', cur_n, 0],
                [
                    'let',
                    [['rem', i64, 0], [di, i64, cur_n]],
                    [
                        while,
                        ['>', di, 0],
                        ['set!', di, ['-', di, 1]],
                        [
                            'let*',
                            [
                                [cur, i64, ['or', [shl, 'rem', 32], [zext, i64, [loadx, i32, work, di, 4, 0]]]],
                                [q, i64, [shr, [umulh, [shr, cur, 9], m1e9], 9]]
                            ],
                            ['set!', 'rem', ['-', cur, ['*', q, 1000000000]]],
                            [storex, i32, work, di, 4, 0, [trunc, i32, q]]
                        ]
                    ],
                    [
                        while,
                        ['>', cur_n, 0],
                        [
                            'if',
                            ['!=', [loadx, i32, work, ['-', cur_n, 1], 4, 0], 0],
                            [break],
                            ['set!', cur_n, ['-', cur_n, 1]]
                        ]
                    ],
                    [
                        'if',
                        ['>', cur_n, 0],
                        [
                            'let',
                            [[k, i64, 0]],
                            ['if', ['<', wp, 9], [progn, ['call-void', "rt_prim_oob"], [ret, -1]]],
                            [
                                while,
                                ['<', k, 4],
                                [
                                    'let*',
                                    [[q, i64, [shr, [umulh, [shr, 'rem', 2], m25], 2]], [r, i64, ['-', 'rem', ['*', q, 100]]]],
                                    ['set!', 'rem', q],
                                    ['set!', wp, ['-', wp, 2]],
                                    [store, i16, digits, wp, [loadx, i16, tbl, r, 2, 0]],
                                    ['set!', k, ['+', k, 1]]
                                ]
                            ],
                            ['set!', wp, ['-', wp, 1]],
                            [store, i8, digits, wp, [trunc, i8, ['+', 'rem', 48]]]
                        ],
                        [
                            progn,
                            [
                                while,
                                ['u>=', 'rem', 100],
                                ['if', ['<', wp, 2], [progn, ['call-void', "rt_prim_oob"], [ret, -1]]],
                                [
                                    'let*',
                                    [[q, i64, [shr, [umulh, [shr, 'rem', 2], m25], 2]], [r, i64, ['-', 'rem', ['*', q, 100]]]],
                                    ['set!', 'rem', q],
                                    ['set!', wp, ['-', wp, 2]],
                                    [store, i16, digits, wp, [loadx, i16, tbl, r, 2, 0]]
                                ]
                            ],
                            [
                                'if',
                                ['u>=', 'rem', 10],
                                [
                                    progn,
                                    ['if', ['<', wp, 2], [progn, ['call-void', "rt_prim_oob"], [ret, -1]]],
                                    ['set!', wp, ['-', wp, 2]],
                                    [store, i16, digits, wp, [loadx, i16, tbl, 'rem', 2, 0]]
                                ],
                                [
                                    'if',
                                    ['>', 'rem', 0],
                                    [
                                        progn,
                                        ['if', ['<=', wp, 0], [progn, ['call-void', "rt_prim_oob"], [ret, -1]]],
                                        ['set!', wp, ['-', wp, 1]],
                                        [store, i8, digits, wp, [trunc, i8, ['+', 'rem', 48]]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'if',
                ['<', sign, 0],
                [
                    progn,
                    ['if', ['<=', wp, 0], [progn, ['call-void', "rt_prim_oob"], [ret, -1]]],
                    ['set!', wp, ['-', wp, 1]],
                    [store, i8, digits, wp, [trunc, i8, 45]]
                ]
            ],
            [ret, wp]
        ]
    ],
    [
        routine,
        "rt_cstr_to_num",
        [[buf, i64], [n, i64]],
        '->',
        [val],
        ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1n_s2n_ws_fuel", buf, n]],
        [
            'let',
            [[fast, i64, [call, "rt_w1n_parse_fixnum_fast", buf, n]]],
            ['if', ['==', ['and', fast, 7], 0], [ret, ['i64->val', fast]]],
            ['if', ['>', n, 67108864], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
            [
                'let*',
                [
                    [i, i64, [shr, fast, 2]],
                    [neg, i64, ['and', [shr, fast, 1], 1]],
                    [
                        saw_sign,
                        i64,
                        [
                            'if',
                            ['!=', neg, 0],
                            1,
                            [
                                'if',
                                ['and', ['>', i, 0], ['==', [zext, i64, [load, i8, ['i64->ptr', buf], ['-', i, 1]]], 43]],
                                1,
                                0
                            ]
                        ]
                    ],
                    [start, i64, ['-', i, saw_sign]],
                    [sublen, i64, ['-', n, start]],
                    [tmp, val, [call, "rt_str_alloc", sublen]]
                ],
                [
                    memcpy,
                    ['i64->ptr', ['+', ['-', ['val->i64', tmp], 2], 16]],
                    ['i64->ptr', ['+', buf, start]],
                    sublen
                ],
                [tailcall, "rt_b_string_to_number", tmp]
            ]
        ]
    ],
    [
        routine,
        "rt_b_string_to_number",
        [[s, val]],
        '->',
        [val],
        [
            'let',
            [[ws, i64, ['val->i64', s]]],
            ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [
                    'call-void',
                    "rt_w1n_s2n_ws_fuel",
                    ['+', ['-', ws, 2], 16],
                    [load, i64, ['i64->ptr', ['-', ws, 2]], 8]
                ]
            ],
            [
                'let*',
                [
                    [os0, i64, ['-', ws, 2]],
                    [slen, i64, [load, i64, ['i64->ptr', os0], 8]],
                    [fast, i64, [call, "rt_w1n_parse_fixnum_fast", ['+', os0, 16], slen]]
                ],
                ['if', ['==', ['and', fast, 7], 0], [ret, ['i64->val', fast]]],
                [
                    'let*',
                    [[i, i64, [shr, fast, 2]], [neg, i64, ['and', [shr, fast, 1], 1]], ['rem', i64, ['-', slen, i]]],
                    ['if', ['>', 'rem', 67108864], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                    [
                        'let',
                        [[acc, val, ['i64->val', 0]]],
                        [
                            while,
                            ['<', i, slen],
                            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1n_sb_charge", 2]],
                            [
                                'let*',
                                [
                                    [sp, ptr, ['i64->ptr', ['+', ['-', ['val->i64', s], 2], 16]]],
                                    [start, i64, i],
                                    ['end', i64, [select, ['<', ['-', slen, i], 18], slen, ['+', i, 18]]],
                                    [chunk, i64, 0]
                                ],
                                [
                                    while,
                                    ['<=', ['+', i, 8], 'end'],
                                    [
                                        'let',
                                        [[v0, i64, ['xor', [load, i64, sp, i], 3472328296227680304]]],
                                        ['if', ['!=', ['and', ['or', v0, ['+', v0, 434041037028460038]], -1085102592571150096], 0], [break]],
                                        [
                                            'let*',
                                            [
                                                [v1, i64, ['and', [shr, ['*', v0, 2561], 8], 71777214294589695]],
                                                [v2, i64, ['and', [shr, ['*', v1, 6553601], 16], 281470681808895]],
                                                [d8, i64, [shr, ['*', v2, 42949672960001], 32]]
                                            ],
                                            ['set!', chunk, ['+', ['*', chunk, 100000000], d8]],
                                            ['set!', i, ['+', i, 8]]
                                        ]
                                    ]
                                ],
                                [
                                    while,
                                    ['<', i, 'end'],
                                    [
                                        'let',
                                        [[d, i64, ['-', [zext, i64, [load, i8, sp, i]], 48]]],
                                        ['if', ['u>', d, 9], [break]],
                                        ['set!', chunk, ['+', ['*', chunk, 10], d]],
                                        ['set!', i, ['+', i, 1]]
                                    ]
                                ],
                                ['if', ['==', i, start], [break]],
                                [
                                    'if',
                                    ['==', ['val->i64', acc], 0],
                                    ['set!', acc, ['i64->val', [shl, chunk, 3]]],
                                    [
                                        'let*',
                                        [
                                            [k, i64, ['-', i, start]],
                                            [pow10, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_ryu_pow10_u64"]]]],
                                            [power, i64, [loadx, i64, pow10, k, 8, 0]],
                                            [scaled, val, [call, "rt_mul2", acc, ['i64->val', [shl, power, 3]]]]
                                        ],
                                        [
                                            'if',
                                            ['!=', chunk, 0],
                                            ['set!', acc, [call, "rt_add2", scaled, ['i64->val', [shl, chunk, 3]]]],
                                            ['set!', acc, scaled]
                                        ]
                                    ]
                                ],
                                ['if', ['<', i, 'end'], [break]]
                            ]
                        ],
                        ['if', ['and', ['!=', neg, 0], ['!=', ['val->i64', acc], 0]], [tailcall, "rt_neg", acc], [ret, acc]]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_int",
        [[x, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
            ['if', ['or', ['==', tg, 0], ['==', tg, 6]], [ret, x]],
            ['if', ['==', tg, 2], [tailcall, "rt_b_string_to_number", x]],
            [
                'if',
                ['==', tg, 5],
                [
                    'let',
                    [[hdr, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 0]]],
                    ['if', ['==', ['and', hdr, 248], 216], [tailcall, "rt_b_f64_to_int", x]]
                ]
            ],
            ['call-void', "rt_err_expects", [data, "rt_d_ef_int"], w],
            [ret, [nil]]
        ]
    ],
    [
        routine,
        "rt_f64_unbox",
        [[x, val]],
        '->',
        [f64],
        [attrs, noguard],
        [
            'let*',
            [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
            ['if', ['==', tg, 0], [ret, ['i64->f64', [sar, w, 3]]]],
            [
                'if',
                ['==', tg, 5],
                [
                    'if',
                    ['==', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 216],
                    [ret, [load, f64, ['i64->ptr', ['-', w, 5]], 8]]
                ]
            ],
            [tailcall, "rt_w1n_f64_unbox_slow", x]
        ]
    ],
    [
        routine,
        "rt_w1n_f64_unbox_slow",
        [[x, val]],
        '->',
        [f64],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', x]]],
            ['if', ['!=', ['and', w, 7], 6], [progn, ['call-void', "rt_err_not_num"], [ret, [f, 0.0]]]],
            [
                'let*',
                [
                    [obj, i64, ['-', w, 6]],
                    [sign, i64, [load, i64, ['i64->ptr', obj], 8]],
                    [nl, i64, [load, i64, ['i64->ptr', obj], 16]],
                    [lp, ptr, ['i64->ptr', ['+', obj, 24]]]
                ],
                [
                    while,
                    ['>', nl, 0],
                    [
                        'if',
                        ['!=', [zext, i64, [load, i32, lp, ['*', ['-', nl, 1], 4]]], 0],
                        [break],
                        ['set!', nl, ['-', nl, 1]]
                    ]
                ],
                [
                    'if',
                    ['<=', nl, 0],
                    [
                        'let',
                        [[zbits, i64, ['if', ['<', sign, 0], -9223372036854775808, 0]]],
                        [ret, ['bits->f64', zbits]]
                    ]
                ],
                [
                    'let*',
                    [
                        [top_idx, i64, ['-', nl, 1]],
                        [l0, i64, [zext, i64, [load, i32, lp, ['*', top_idx, 4]]]],
                        [hi64, i64, [shl, l0, 32]],
                        [lo32, i64, 0],
                        [sticky, i64, 0]
                    ],
                    [
                        'if',
                        ['>=', top_idx, 1],
                        ['set!', hi64, ['or', hi64, [zext, i64, [load, i32, lp, ['*', ['-', top_idx, 1], 4]]]]]
                    ],
                    [
                        'if',
                        ['>=', top_idx, 2],
                        ['set!', lo32, [zext, i64, [load, i32, lp, ['*', ['-', top_idx, 2], 4]]]]
                    ],
                    [
                        'let',
                        [[si, i64, ['-', top_idx, 2]]],
                        [
                            while,
                            ['>', si, 0],
                            ['set!', si, ['-', si, 1]],
                            ['set!', sticky, ['or', sticky, [zext, i64, [load, i32, lp, ['*', si, 4]]]]]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [lz, i64, [clz, hi64]],
                            [norm64, i64, ['if', ['>', lz, 0], ['or', [shl, hi64, lz], [shr, lo32, ['-', 32, lz]]], hi64]],
                            [rem_lo32, i64, ['if', ['>', lz, 0], ['and', [shl, lo32, lz], 4294967295], lo32]],
                            [exp, i64, ['-', ['+', [shl, top_idx, 5], 31], lz]],
                            [mant, i64, [shr, norm64, 11]],
                            [rem11, i64, ['and', norm64, 2047]],
                            [rnd, i64, [shr, rem11, 10]],
                            [stk, i64, ['or', ['and', rem11, 1023], ['or', rem_lo32, sticky]]]
                        ],
                        [
                            'if',
                            ['!=', rnd, 0],
                            [
                                'if',
                                ['or', ['!=', stk, 0], ['!=', ['and', mant, 1], 0]],
                                [
                                    progn,
                                    ['set!', mant, ['+', mant, 1]],
                                    [
                                        'if',
                                        ['!=', [shr, mant, 53], 0],
                                        [progn, ['set!', mant, [shr, mant, 1]], ['set!', exp, ['+', exp, 1]]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [bexp, i64, ['+', exp, 1023]],
                                [
                                    fbits,
                                    i64,
                                    [
                                        'if',
                                        ['>=', bexp, 2047],
                                        9218868437227405312,
                                        ['or', [shl, bexp, 52], ['and', mant, 4503599627370495]]
                                    ]
                                ]
                            ],
                            ['if', ['<', sign, 0], ['set!', fbits, ['xor', fbits, -9223372036854775808]]],
                            [ret, ['bits->f64', fbits]]
                        ]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f64p",
        [[x, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', x]]],
            ['if', ['!=', ['and', w, 7], 5], [ret, [nil]]],
            [
                'if',
                ['==', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 216],
                [ret, [true]],
                [ret, [nil]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f64_sqrt",
        [[a, val]],
        '->',
        [val],
        [attrs, noguard],
        ['let', [[fa, f64, [call, "rt_f64_unbox", a]]], [tailcall, "rt_f64_box", [fsqrt, fa]]]
    ],
    [
        routine,
        "rt_b_f64_to_int",
        [[x, val]],
        '->',
        [val],
        [
            'let*',
            [
                [f, f64, [call, "rt_f64_unbox", x]],
                [bits, i64, ['f64->bits', f]],
                [abs_bits, i64, ['and', bits, 9223372036854775807]]
            ],
            [
                'if',
                ['u>=', abs_bits, 4890909195324358656],
                [
                    progn,
                    ['if', ['==', bits, -4332462841530417152], [tailcall, "rt_i64_to_val", -9223372036854775808]],
                    ['call-void', "rt_err_f64_int"],
                    [ret, [nil]]
                ]
            ],
            [tailcall, "rt_i64_to_val", ['f64->i64', f]]
        ]
    ],
    [
        routine,
        "rt_f64_pow10",
        [[e, i64]],
        '->',
        [f64],
        [attrs, noguard],
        [
            'if',
            ['u<=', e, 22],
            [ret, [loadx, f64, ['i64->ptr', ['val->i64', [data, "rt_d_f64_pow10"]]], e, 8, 0]]
        ],
        [
            'let',
            [
                [res, f64, ['bits->f64', 4607182418800017408]],
                [cur, f64, ['bits->f64', 4621819117588971520]],
                [n, i64, e]
            ],
            [
                while,
                ['>', n, 0],
                ['if', ['!=', ['and', n, 1], 0], ['set!', res, [fmul, res, cur]]],
                ['set!', n, [shr, n, 1]],
                ['if', ['>', n, 0], ['set!', cur, [fmul, cur, cur]]]
            ],
            [ret, res]
        ]
    ],
    [
        routine,
        "rt_b_f64",
        [[x, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
            ['if', ['==', tg, 0], [tailcall, "rt_f64_box", ['i64->f64', [sar, w, 3]]]],
            [
                'if',
                ['==', tg, 5],
                [
                    progn,
                    [
                        'if',
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 216],
                        [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                    ],
                    [ret, x]
                ]
            ],
            ['if', ['==', tg, 6], ['let', [[f, f64, [call, "rt_f64_unbox", x]]], [tailcall, "rt_f64_box", f]]],
            ['if', ['==', tg, 2], [tailcall, "rt_f64_parse_str", x]],
            ['call-void', "rt_err_not_num"],
            [ret, [nil]]
        ]
    ],
    [
        routine,
        "rt_ryu_ent_mv",
        [[q, i64], [is_inv, i64]],
        '->',
        [i64, i64],
        [attrs, noguard],
        [
            'if',
            ['u<', q, 64],
            [
                'let*',
                [
                    [
                        base,
                        i64,
                        [
                            'if',
                            ['==', is_inv, 0],
                            ['val->i64', [data, "rt_d_w1n_ryu_hot_pos"]],
                            ['val->i64', [data, "rt_d_w1n_ryu_hot_inv"]]
                        ]
                    ],
                    [p, ptr, ['i64->ptr', ['+', base, [shl, q, 4]]]]
                ],
                [ret, [load, i64, p, 0], [load, i64, p, 8]]
            ]
        ],
        [tailcall, "rt_w1n_ryu_ent_cold", q, is_inv]
    ],
    [
        routine,
        "rt_w1n_ryu_ent_cold",
        [[q, i64], [is_inv, i64]],
        '->',
        [i64, i64],
        [attrs, noguard],
        [
            'let',
            [['rem', i64, 0], [blo, i64, 0], [bhi, i64, 0], [delta, i64, 0], [corr, i64, 0]],
            [
                'if',
                ['==', is_inv, 0],
                [
                    'let*',
                    [
                        [bsp_a, i64, ['val->i64', [data, "rt_d_ryu_bsp"]]],
                        [bsp_p, ptr, ['i64->ptr', bsp_a]],
                        [bi, i64, [shr, ['*', q, 2521], 16]],
                        [bq, i64, ['*', bi, 26]]
                    ],
                    ['set!', 'rem', ['-', q, bq]],
                    ['set!', blo, [load, i64, bsp_p, ['*', bi, 16]]],
                    ['set!', bhi, [load, i64, bsp_p, ['+', ['*', bi, 16], 8]]],
                    ['if', ['==', 'rem', 0], [ret, blo, bhi]],
                    ['set!', delta, ['-', [shr, ['*', q, 1217359], 19], [shr, ['*', bq, 1217359], 19]]],
                    [
                        'let*',
                        [
                            [csp_a, i64, ['val->i64', [data, "rt_d_ryu_csp"]]],
                            [cw, i64, [load, i64, ['i64->ptr', csp_a], ['*', [shr, q, 5], 8]]],
                            [sh, i64, [shl, ['and', q, 31], 1]]
                        ],
                        ['set!', corr, ['and', [shr, cw, sh], 3]]
                    ]
                ],
                [
                    'let*',
                    [
                        [binv_a, i64, ['val->i64', [data, "rt_d_ryu_binv"]]],
                        [binv_p, ptr, ['i64->ptr', binv_a]],
                        [bi, i64, [shr, ['*', ['+', q, 25], 2521], 16]],
                        [bq, i64, ['*', bi, 26]]
                    ],
                    ['set!', 'rem', ['-', bq, q]],
                    ['set!', blo, [load, i64, binv_p, ['*', bi, 16]]],
                    ['set!', bhi, [load, i64, binv_p, ['+', ['*', bi, 16], 8]]],
                    ['if', ['==', 'rem', 0], [ret, blo, bhi]],
                    ['set!', delta, ['-', [shr, ['*', bq, 1217359], 19], [shr, ['*', q, 1217359], 19]]],
                    ['if', ['==', blo, 0], ['set!', bhi, ['-', bhi, 1]]],
                    ['set!', blo, ['-', blo, 1]],
                    [
                        'let*',
                        [
                            [cinv_a, i64, ['val->i64', [data, "rt_d_ryu_cinv"]]],
                            [cw, i64, [load, i64, ['i64->ptr', cinv_a], ['*', [shr, q, 5], 8]]],
                            [sh, i64, [shl, ['and', q, 31], 1]]
                        ],
                        ['set!', corr, ['+', ['and', [shr, cw, sh], 3], 1]]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [p5_p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_ryu_p5"]]]],
                    [p5, i64, [loadx, i64, p5_p, 'rem', 8, 0]],
                    [p0_lo, i64, ['*', blo, p5]],
                    [p0_hi, i64, [umulh, blo, p5]],
                    [p1_lo, i64, ['*', bhi, p5]],
                    [p1_hi, i64, [umulh, bhi, p5]],
                    [mid, i64, ['+', p0_hi, p1_lo]],
                    [carry, i64, ['if', ['u<', mid, p0_hi], 1, 0]],
                    [top, i64, ['+', p1_hi, carry]],
                    [sh_inv, i64, ['-', 64, delta]],
                    [r_lo, i64, ['or', [shr, p0_lo, delta], [shl, mid, sh_inv]]],
                    [r_hi, i64, ['or', [shr, mid, delta], [shl, top, sh_inv]]],
                    [f_lo, i64, ['+', r_lo, corr]],
                    [f_hi, i64, ['+', r_hi, ['if', ['u<', f_lo, r_lo], 1, 0]]]
                ],
                [ret, f_lo, f_hi]
            ]
        ]
    ],
    [
        routine,
        "rt_ryu_ent",
        [[q, i64], [is_inv, i64], [out_p, ptr]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let-mv',
            [[elo, i64], [ehi, i64]],
            [call, "rt_ryu_ent_mv", q, is_inv],
            [store, i64, out_p, 0, elo],
            [store, i64, out_p, 8, ehi]
        ]
    ],
    [
        routine,
        "rt_ryu_ms",
        [[m, i64], [hi, i64], [lo, i64], [j, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let*',
            [
                [p0_hi, i64, [umulh, m, lo]],
                [p1_lo, i64, ['*', m, hi]],
                [p1_hi, i64, [umulh, m, hi]],
                [sum, i64, ['+', p0_hi, p1_lo]],
                [carry, i64, ['if', ['u<', sum, p0_hi], 1, 0]],
                [top, i64, ['+', p1_hi, carry]]
            ],
            ['if', ['==', j, 0], [ret, sum], [ret, ['or', [shr, sum, j], [shl, top, ['-', 64, j]]]]]
        ]
    ],
    [
        routine,
        "rt_ryu_mp5",
        [[v, i64], [p, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let',
            [[cur, i64, v], [k, i64, p], [m5, i64, -3689348814741910323]],
            [
                while,
                ['>', k, 0],
                [
                    'let',
                    [[q, i64, [shr, [umulh, cur, m5], 2]]],
                    ['if', ['!=', ['*', q, 5], cur], [ret, 0]],
                    ['set!', cur, q],
                    ['set!', k, ['-', k, 1]]
                ]
            ],
            [ret, 1]
        ]
    ],
    [
        routine,
        "rt_ryu_utoa",
        [[v, i64], [tmp_p, ptr]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let',
            [[x, i64, v]],
            ['if', ['u<', x, 10], [progn, [store, i8, tmp_p, 0, [trunc, i8, ['+', x, 48]]], [ret, 1]]],
            [
                'let',
                [[tbl, ptr, ['i64->ptr', ['+', ['val->i64', [data, "rt_d_digits100"]], 14]]]],
                ['if', ['u<', x, 100], [progn, [store, i16, tmp_p, 0, [load, i16, tbl, [shl, x, 1]]], [ret, 2]]],
                [
                    'let',
                    [[rev, ptr, [alloca, 32]], [pos, i64, 32], [m25, i64, 2951479051793528259]],
                    [
                        while,
                        ['u>=', x, 100],
                        [
                            'let*',
                            [[q, i64, [shr, [umulh, [shr, x, 2], m25], 2]], [r, i64, ['-', x, ['*', q, 100]]]],
                            ['set!', x, q],
                            ['set!', pos, ['-', pos, 2]],
                            [store, i16, rev, pos, [load, i16, tbl, [shl, r, 1]]]
                        ]
                    ],
                    [
                        'if',
                        ['u>=', x, 10],
                        [progn, ['set!', pos, ['-', pos, 2]], [store, i16, rev, pos, [load, i16, tbl, [shl, x, 1]]]],
                        [progn, ['set!', pos, ['-', pos, 1]], [store, i8, rev, pos, [trunc, i8, ['+', x, 48]]]]
                    ],
                    ['let', [[n, i64, ['-', 32, pos]]], [memcpy, tmp_p, ['ptr+', rev, pos], n], [ret, n]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_ryu",
        [[abs_bits, i64], [out_buf, i64], [out_pos, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let*',
            [
                [ieee_exp, i64, [shr, abs_bits, 52]],
                [ieee_mant, i64, ['and', abs_bits, 4503599627370495]],
                [m2, i64, ['if', ['==', ieee_exp, 0], ieee_mant, ['or', ieee_mant, 4503599627370496]]],
                [e2, i64, ['if', ['==', ieee_exp, 0], -1076, ['-', ieee_exp, 1077]]],
                [even, i64, ['if', ['==', ['and', ieee_mant, 1], 0], 1, 0]],
                [mm_shift, i64, ['if', ['and', ['==', ieee_mant, 0], ['>', ieee_exp, 1]], 0, 1]],
                [mv, i64, [shl, m2, 2]],
                [mp, i64, ['+', mv, 2]],
                [mm, i64, ['-', mv, ['+', 1, mm_shift]]],
                [vr, i64, 0],
                [vp, i64, 0],
                [vm, i64, 0],
                [e10, i64, 0],
                [vr_tz, i64, 0],
                [vm_tz, i64, 0],
                [last_rem, i64, 0]
            ],
            [
                'if',
                ['>=', e2, 0],
                [
                    'let*',
                    [
                        [q0, i64, [shr, ['*', e2, 78913], 18]],
                        [q, i64, ['if', ['>', e2, 3], ['-', q0, 1], q0]],
                        [pb_m1, i64, [shr, ['*', q, 1217359], 19]],
                        [j, i64, ['-', ['+', ['+', pb_m1, 125], q], ['+', e2, 64]]]
                    ],
                    ['set!', e10, q],
                    [
                        'let-mv',
                        [[elo, i64], [ehi, i64]],
                        [call, "rt_ryu_ent_mv", q, 1],
                        ['set!', vr, [call, "rt_ryu_ms", mv, ehi, elo, j]],
                        ['set!', vp, [call, "rt_ryu_ms", mp, ehi, elo, j]],
                        ['set!', vm, [call, "rt_ryu_ms", mm, ehi, elo, j]]
                    ],
                    [
                        'if',
                        ['<=', q, 21],
                        [
                            'let',
                            [[qmv, i64, [shr, [umulh, mv, -3689348814741910323], 2]]],
                            [
                                'if',
                                ['==', ['*', qmv, 5], mv],
                                ['set!', vr_tz, [call, "rt_ryu_mp5", mv, q]],
                                [
                                    'if',
                                    ['!=', even, 0],
                                    ['set!', vm_tz, [call, "rt_ryu_mp5", mm, q]],
                                    ['set!', vp, ['-', vp, [call, "rt_ryu_mp5", mp, q]]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [ae2, i64, ['-', 0, e2]],
                        [q0, i64, [shr, ['*', ae2, 732923], 20]],
                        [q, i64, ['if', ['>', ae2, 1], ['-', q0, 1], q0]],
                        [ii, i64, ['-', ae2, q]],
                        [pb_m1, i64, [shr, ['*', ii, 1217359], 19]],
                        [j, i64, ['+', ['-', q, pb_m1], 60]]
                    ],
                    ['set!', e10, ['+', q, e2]],
                    [
                        'let-mv',
                        [[elo, i64], [ehi, i64]],
                        [call, "rt_ryu_ent_mv", ii, 0],
                        ['set!', vr, [call, "rt_ryu_ms", mv, ehi, elo, j]],
                        ['set!', vp, [call, "rt_ryu_ms", mp, ehi, elo, j]],
                        ['set!', vm, [call, "rt_ryu_ms", mm, ehi, elo, j]]
                    ],
                    [
                        'if',
                        ['<=', q, 1],
                        [progn, ['set!', vr_tz, 1], ['if', ['!=', even, 0], ['set!', vm_tz, 1], ['set!', vp, ['-', vp, 1]]]],
                        ['if', ['<', q, 63], ['if', ['==', ['and', mv, ['-', [shl, 1, q], 1]], 0], ['set!', vr_tz, 1]]]
                    ]
                ]
            ],
            [
                'let',
                [
                    [removed, i64, 0],
                    [round_up, i64, 0],
                    [m25, i64, 2951479051793528259],
                    [m10, i64, -3689348814741910323]
                ],
                [
                    'if',
                    ['and', ['==', vr_tz, 0], ['==', vm_tz, 0]],
                    [
                        progn,
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let',
                                [[qvp, i64, [shr, [umulh, [shr, vp, 2], m25], 2]], [qvm, i64, [shr, [umulh, [shr, vm, 2], m25], 2]]],
                                ['if', ['u<=', qvp, qvm], [break]],
                                [
                                    'let*',
                                    [[qvr, i64, [shr, [umulh, [shr, vr, 2], m25], 2]], [vr_rem, i64, ['-', vr, ['*', qvr, 100]]]],
                                    ['set!', vp, qvp],
                                    ['set!', vm, qvm],
                                    ['set!', vr, qvr],
                                    ['set!', round_up, ['if', ['u>=', vr_rem, 50], 1, 0]],
                                    ['set!', removed, ['+', removed, 2]]
                                ]
                            ]
                        ],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let',
                                [[qvp, i64, [shr, [umulh, vp, m10], 3]], [qvm, i64, [shr, [umulh, vm, m10], 3]]],
                                ['if', ['u<=', qvp, qvm], [break]],
                                [
                                    'let*',
                                    [[qvr, i64, [shr, [umulh, vr, m10], 3]], [vr_rem, i64, ['-', vr, ['*', qvr, 10]]]],
                                    ['set!', vp, qvp],
                                    ['set!', vm, qvm],
                                    ['set!', vr, qvr],
                                    ['set!', round_up, ['if', ['u>=', vr_rem, 5], 1, 0]],
                                    ['set!', removed, ['+', removed, 1]]
                                ]
                            ]
                        ],
                        ['if', ['or', ['==', vr, vm], ['!=', round_up, 0]], ['set!', vr, ['+', vr, 1]]]
                    ],
                    [
                        progn,
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let',
                                [[qvp, i64, [shr, [umulh, vp, m10], 3]], [qvm, i64, [shr, [umulh, vm, m10], 3]]],
                                ['if', ['u<=', qvp, qvm], [break]],
                                [
                                    'let*',
                                    [
                                        [vm_rem, i64, ['-', vm, ['*', qvm, 10]]],
                                        [qvr, i64, [shr, [umulh, vr, m10], 3]],
                                        [vr_rem, i64, ['-', vr, ['*', qvr, 10]]]
                                    ],
                                    ['if', ['!=', vm_rem, 0], ['set!', vm_tz, 0]],
                                    ['if', ['!=', last_rem, 0], ['set!', vr_tz, 0]],
                                    ['set!', last_rem, vr_rem],
                                    ['set!', vr, qvr],
                                    ['set!', vp, qvp],
                                    ['set!', vm, qvm],
                                    ['set!', removed, ['+', removed, 1]]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['!=', vm_tz, 0],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    'let*',
                                    [[qvm, i64, [shr, [umulh, vm, m10], 3]], [vm_rem, i64, ['-', vm, ['*', qvm, 10]]]],
                                    ['if', ['!=', vm_rem, 0], [break]],
                                    ['if', ['!=', last_rem, 0], ['set!', vr_tz, 0]],
                                    [
                                        'let*',
                                        [
                                            [qvr, i64, [shr, [umulh, vr, m10], 3]],
                                            [vr_rem, i64, ['-', vr, ['*', qvr, 10]]],
                                            [qvp, i64, [shr, [umulh, vp, m10], 3]]
                                        ],
                                        ['set!', last_rem, vr_rem],
                                        ['set!', vr, qvr],
                                        ['set!', vp, qvp],
                                        ['set!', vm, qvm],
                                        ['set!', removed, ['+', removed, 1]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['and', ['!=', vr_tz, 0], ['==', last_rem, 5], ['==', ['and', vr, 1], 0]],
                            ['set!', last_rem, 4]
                        ],
                        [
                            'if',
                            ['or', ['and', ['==', vr, vm], ['or', ['==', even, 0], ['==', vm_tz, 0]]], ['u>=', last_rem, 5]],
                            ['set!', vr, ['+', vr, 1]]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [dbuf, ptr, [alloca, 32]],
                        [olen, i64, [call, "rt_ryu_utoa", vr, dbuf]],
                        [exp, i64, ['-', ['+', ['+', e10, removed], olen], 1]],
                        [ob, ptr, ['i64->ptr', out_buf]],
                        [wp, i64, out_pos]
                    ],
                    [
                        'if',
                        ['or', ['<', exp, -4], ['>=', exp, 15]],
                        [
                            progn,
                            [store, i8, ob, wp, [load, i8, dbuf, 0]],
                            [store, i8, ob, ['+', wp, 1], [trunc, i8, 46]],
                            ['set!', wp, ['+', wp, 2]],
                            [
                                'if',
                                ['>', olen, 1],
                                [
                                    'let',
                                    [[k, i64, 1]],
                                    [
                                        while,
                                        ['<', k, olen],
                                        [store, i8, ob, wp, [load, i8, dbuf, k]],
                                        ['set!', wp, ['+', wp, 1]],
                                        ['set!', k, ['+', k, 1]]
                                    ]
                                ],
                                [progn, [store, i8, ob, wp, [trunc, i8, 48]], ['set!', wp, ['+', wp, 1]]]
                            ],
                            [store, i8, ob, wp, [trunc, i8, 101]],
                            [store, i8, ob, ['+', wp, 1], [trunc, i8, ['if', ['>=', exp, 0], 43, 45]]],
                            ['set!', wp, ['+', wp, 2]],
                            [
                                'let*',
                                [
                                    [aexp, i64, ['if', ['>=', exp, 0], exp, ['-', 0, exp]]],
                                    [ebuf, ptr, [alloca, 16]],
                                    [elen, i64, [call, "rt_ryu_utoa", aexp, ebuf]],
                                    [ek, i64, 0]
                                ],
                                [
                                    while,
                                    ['<', ek, elen],
                                    [store, i8, ob, wp, [load, i8, ebuf, ek]],
                                    ['set!', wp, ['+', wp, 1]],
                                    ['set!', ek, ['+', ek, 1]]
                                ]
                            ],
                            [ret, wp]
                        ],
                        [
                            'if',
                            ['<', exp, 0],
                            [
                                'let',
                                [[nz, i64, ['-', ['-', 0, exp], 1]], [zi, i64, 0], [dk, i64, 0]],
                                [store, i8, ob, wp, [trunc, i8, 48]],
                                [store, i8, ob, ['+', wp, 1], [trunc, i8, 46]],
                                ['set!', wp, ['+', wp, 2]],
                                [
                                    while,
                                    ['<', zi, nz],
                                    [store, i8, ob, wp, [trunc, i8, 48]],
                                    ['set!', wp, ['+', wp, 1]],
                                    ['set!', zi, ['+', zi, 1]]
                                ],
                                [
                                    while,
                                    ['<', dk, olen],
                                    [store, i8, ob, wp, [load, i8, dbuf, dk]],
                                    ['set!', wp, ['+', wp, 1]],
                                    ['set!', dk, ['+', dk, 1]]
                                ],
                                [ret, wp]
                            ],
                            [
                                'let',
                                [[int_d, i64, ['+', exp, 1]]],
                                [
                                    'if',
                                    ['<=', olen, int_d],
                                    [
                                        'let',
                                        [[dk, i64, 0], [zi, i64, 0], [nz, i64, ['-', int_d, olen]]],
                                        [
                                            while,
                                            ['<', dk, olen],
                                            [store, i8, ob, wp, [load, i8, dbuf, dk]],
                                            ['set!', wp, ['+', wp, 1]],
                                            ['set!', dk, ['+', dk, 1]]
                                        ],
                                        [
                                            while,
                                            ['<', zi, nz],
                                            [store, i8, ob, wp, [trunc, i8, 48]],
                                            ['set!', wp, ['+', wp, 1]],
                                            ['set!', zi, ['+', zi, 1]]
                                        ],
                                        [store, i8, ob, wp, [trunc, i8, 46]],
                                        [store, i8, ob, ['+', wp, 1], [trunc, i8, 48]],
                                        [ret, ['+', wp, 2]]
                                    ],
                                    [
                                        'let',
                                        [[dk, i64, 0]],
                                        [
                                            while,
                                            ['<', dk, int_d],
                                            [store, i8, ob, wp, [load, i8, dbuf, dk]],
                                            ['set!', wp, ['+', wp, 1]],
                                            ['set!', dk, ['+', dk, 1]]
                                        ],
                                        [store, i8, ob, wp, [trunc, i8, 46]],
                                        ['set!', wp, ['+', wp, 1]],
                                        [
                                            while,
                                            ['<', dk, olen],
                                            [store, i8, ob, wp, [load, i8, dbuf, dk]],
                                            ['set!', wp, ['+', wp, 1]],
                                            ['set!', dk, ['+', dk, 1]]
                                        ],
                                        [ret, wp]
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
        routine,
        "rt_ryu_emit_digits",
        [[vr, i64], [e10_tot, i64], [sign, i64], [buf, ptr]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let*',
            [
                [bits, i64, ['-', 64, [clz, vr]]],
                [t0, i64, [shr, ['*', bits, 1233], 12]],
                [p10_p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_ryu_pow10_u64"]]]],
                [olen, i64, ['+', t0, [select, ['u>=', vr, [loadx, i64, p10_p, t0, 8, 0]], 1, 0]]],
                [exp, i64, ['-', ['+', e10_tot, olen], 1]],
                [tbl_i, i64, ['+', ['val->i64', [data, "rt_d_digits100"]], 14]],
                [sci, b1, ['u>=', ['+', exp, 4], 19]],
                [int_d, i64, ['+', exp, 1]],
                [pos, i64, sign],
                [m1e8, i64, -6067343680855748867]
            ],
            [store, i8, buf, 0, [trunc, i8, 45]],
            [
                'let*',
                [
                    [
                        extra,
                        i64,
                        [
                            'if',
                            sci,
                            [select, ['!=', olen, 1], 1, 0],
                            ['if', ['<', exp, 0], ['-', 1, exp], [select, ['>', olen, int_d], 1, 0]]
                        ]
                    ],
                    [dig_end, i64, ['+', ['+', sign, olen], extra]],
                    [wp, ptr, ['ptr+', buf, dig_end]],
                    [u, i64, vr]
                ],
                [
                    while,
                    ['u>=', u, 100000000],
                    [
                        'let*',
                        [
                            [q, i64, [shr, [umulh, u, m1e8], 26]],
                            [r, i64, ['-', u, ['*', q, 100000000]]],
                            [hi4, i64, [shr, ['*', r, 109951163], 40]],
                            [lo4, i64, ['-', r, ['*', hi4, 10000]]],
                            [h1, i64, [shr, ['*', hi4, 5243], 19]],
                            [h0, i64, ['-', hi4, ['*', h1, 100]]],
                            [l1, i64, [shr, ['*', lo4, 5243], 19]],
                            [l0, i64, ['-', lo4, ['*', l1, 100]]]
                        ],
                        ['set!', u, q],
                        ['set!', wp, ['ptr+', wp, -8]],
                        [store, i16, wp, 0, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, h1, 1]]], 0]],
                        [store, i16, wp, 2, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, h0, 1]]], 0]],
                        [store, i16, wp, 4, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, l1, 1]]], 0]],
                        [store, i16, wp, 6, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, l0, 1]]], 0]]
                    ]
                ],
                [
                    'if',
                    ['u>=', u, 10000],
                    [
                        'let*',
                        [
                            [q, i64, [shr, ['*', u, 109951163], 40]],
                            [r, i64, ['-', u, ['*', q, 10000]]],
                            [rhi, i64, [shr, ['*', r, 5243], 19]],
                            [rlo, i64, ['-', r, ['*', rhi, 100]]]
                        ],
                        ['set!', u, q],
                        ['set!', wp, ['ptr+', wp, -4]],
                        [store, i16, wp, 0, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, rhi, 1]]], 0]],
                        [store, i16, wp, 2, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, rlo, 1]]], 0]]
                    ]
                ],
                [
                    'if',
                    ['u>=', u, 100],
                    [
                        'let*',
                        [[q, i64, [shr, ['*', u, 5243], 19]], [r, i64, ['-', u, ['*', q, 100]]]],
                        ['set!', u, q],
                        ['set!', wp, ['ptr+', wp, -2]],
                        [store, i16, wp, 0, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, r, 1]]], 0]]
                    ]
                ],
                [
                    'if',
                    ['u>=', u, 10],
                    [store, i16, wp, -2, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, u, 1]]], 0]],
                    [store, i8, wp, -1, [trunc, i8, ['+', u, 48]]]
                ],
                [
                    'if',
                    sci,
                    [
                        'let',
                        [[ep, i64, 0]],
                        [
                            'if',
                            ['==', olen, 1],
                            [
                                progn,
                                [store, i8, buf, ['+', pos, 1], [trunc, i8, 46]],
                                [store, i8, buf, ['+', pos, 2], [trunc, i8, 48]],
                                ['set!', ep, ['+', pos, 3]]
                            ],
                            [
                                progn,
                                [store, i8, buf, pos, [load, i8, buf, ['+', pos, 1]]],
                                [store, i8, buf, ['+', pos, 1], [trunc, i8, 46]],
                                ['set!', ep, dig_end]
                            ]
                        ],
                        [store, i8, buf, ep, [trunc, i8, 101]],
                        [store, i8, buf, ['+', ep, 1], [trunc, i8, [select, ['>=', exp, 0], 43, 45]]],
                        ['set!', ep, ['+', ep, 2]],
                        [
                            'let',
                            [[aexp, i64, [select, ['>=', exp, 0], exp, ['-', 0, exp]]]],
                            [
                                'if',
                                ['u<', aexp, 10],
                                [progn, [store, i8, buf, ep, [trunc, i8, ['+', aexp, 48]]], [ret, ['+', ep, 1]]]
                            ],
                            [
                                'if',
                                ['u<', aexp, 100],
                                [
                                    progn,
                                    [store, i16, ['ptr+', buf, ep], 0, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, aexp, 1]]], 0]],
                                    [ret, ['+', ep, 2]]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [q, i64, [shr, ['*', aexp, 5243], 19]],
                                    [r, i64, ['-', aexp, ['*', q, 100]]],
                                    [epp, ptr, ['ptr+', buf, ep]]
                                ],
                                [store, i8, epp, 0, [trunc, i8, ['+', q, 48]]],
                                [store, i16, epp, 1, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, r, 1]]], 0]],
                                [ret, ['+', ep, 3]]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['<', exp, 0],
                    [
                        'let',
                        [[nz, i64, ['-', ['-', 0, exp], 1]], [zp, i64, ['+', pos, 2]], [zi, i64, 0]],
                        [store, i8, buf, pos, [trunc, i8, 48]],
                        [store, i8, buf, ['+', pos, 1], [trunc, i8, 46]],
                        [
                            while,
                            ['<', zi, nz],
                            [store, i8, buf, zp, [trunc, i8, 48]],
                            ['set!', zp, ['+', zp, 1]],
                            ['set!', zi, ['+', zi, 1]]
                        ],
                        [ret, dig_end]
                    ]
                ],
                [
                    'if',
                    ['<=', olen, int_d],
                    [
                        'let',
                        [[zp, i64, dig_end], [nz, i64, ['-', int_d, olen]], [zi, i64, 0]],
                        [
                            while,
                            ['<', zi, nz],
                            [store, i8, buf, zp, [trunc, i8, 48]],
                            ['set!', zp, ['+', zp, 1]],
                            ['set!', zi, ['+', zi, 1]]
                        ],
                        [store, i8, buf, zp, [trunc, i8, 46]],
                        [store, i8, buf, ['+', zp, 1], [trunc, i8, 48]],
                        [ret, ['+', zp, 2]]
                    ]
                ],
                [
                    'let',
                    [[p, ptr, ['ptr+', buf, pos]], [n, i64, int_d]],
                    [
                        'if',
                        ['>=', n, 8],
                        [
                            progn,
                            [store, i64, p, 0, [load, i64, p, 1]],
                            ['set!', p, ['ptr+', p, 8]],
                            ['set!', n, ['-', n, 8]]
                        ]
                    ],
                    [
                        'if',
                        ['>=', n, 4],
                        [
                            progn,
                            [store, i32, p, 0, [load, i32, p, 1]],
                            ['set!', p, ['ptr+', p, 4]],
                            ['set!', n, ['-', n, 4]]
                        ]
                    ],
                    [
                        'if',
                        ['>=', n, 2],
                        [
                            progn,
                            [store, i16, p, 0, [load, i16, p, 1]],
                            ['set!', p, ['ptr+', p, 2]],
                            ['set!', n, ['-', n, 2]]
                        ]
                    ],
                    ['if', ['==', n, 1], [progn, [store, i8, p, 0, [load, i8, p, 1]], ['set!', p, ['ptr+', p, 1]]]],
                    [store, i8, p, 0, [trunc, i8, 46]],
                    [ret, dig_end]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_ryu_shorten_slow",
        [[vr_in, i64], [vp_in, i64], [vm_in, i64], [e10, i64], [flags, i64], [buf, ptr]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let',
            [
                [vr, i64, vr_in],
                [vp, i64, vp_in],
                [vm, i64, vm_in],
                [sign, i64, ['and', flags, 1]],
                [even, i64, ['and', [shr, flags, 1], 1]],
                [vr_tz, i64, ['and', [shr, flags, 2], 1]],
                [vm_tz, i64, ['and', [shr, flags, 3], 1]],
                [removed, i64, 0],
                [last_rem, i64, 0],
                [m10, i64, -3689348814741910323]
            ],
            [
                while,
                ['==', 1, 1],
                [
                    'let',
                    [[qvp, i64, [shr, [umulh, vp, m10], 3]], [qvm, i64, [shr, [umulh, vm, m10], 3]]],
                    ['if', ['u<=', qvp, qvm], [break]],
                    [
                        'let*',
                        [
                            [vm_rem, i64, ['-', vm, ['*', qvm, 10]]],
                            [qvr, i64, [shr, [umulh, vr, m10], 3]],
                            [vr_rem, i64, ['-', vr, ['*', qvr, 10]]]
                        ],
                        ['set!', vm_tz, [select, ['==', vm_rem, 0], vm_tz, 0]],
                        ['set!', vr_tz, [select, ['==', last_rem, 0], vr_tz, 0]],
                        ['set!', last_rem, vr_rem],
                        ['set!', vr, qvr],
                        ['set!', vp, qvp],
                        ['set!', vm, qvm],
                        ['set!', removed, ['+', removed, 1]]
                    ]
                ]
            ],
            [
                'if',
                ['!=', vm_tz, 0],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let*',
                        [[qvm, i64, [shr, [umulh, vm, m10], 3]], [vm_rem, i64, ['-', vm, ['*', qvm, 10]]]],
                        ['if', ['!=', vm_rem, 0], [break]],
                        ['set!', vr_tz, [select, ['==', last_rem, 0], vr_tz, 0]],
                        [
                            'let*',
                            [
                                [qvr, i64, [shr, [umulh, vr, m10], 3]],
                                [vr_rem, i64, ['-', vr, ['*', qvr, 10]]],
                                [qvp, i64, [shr, [umulh, vp, m10], 3]]
                            ],
                            ['set!', last_rem, vr_rem],
                            ['set!', vr, qvr],
                            ['set!', vp, qvp],
                            ['set!', vm, qvm],
                            ['set!', removed, ['+', removed, 1]]
                        ]
                    ]
                ]
            ],
            [
                'if',
                ['and', ['!=', vr_tz, 0], ['==', last_rem, 5], ['==', ['and', vr, 1], 0]],
                ['set!', last_rem, 4]
            ],
            [
                'if',
                ['or', ['and', ['==', vr, vm], ['or', ['==', even, 0], ['==', vm_tz, 0]]], ['u>=', last_rem, 5]],
                ['set!', vr, ['+', vr, 1]]
            ],
            [tailcall, "rt_ryu_emit_digits", vr, ['+', e10, removed], sign, buf]
        ]
    ],
    [
        routine,
        "rt_ryu_format",
        [[abs_bits, i64], [sign, i64], [buf, ptr]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let*',
            [
                [ieee_exp, i64, [shr, abs_bits, 52]],
                [ieee_mant, i64, ['and', abs_bits, 4503599627370495]],
                [m2, i64, [select, ['==', ieee_exp, 0], ieee_mant, ['or', ieee_mant, 4503599627370496]]],
                [e2, i64, [select, ['==', ieee_exp, 0], -1076, ['-', ieee_exp, 1077]]],
                [even, i64, [select, ['==', ['and', ieee_mant, 1], 0], 1, 0]],
                [mm_shift, i64, [select, ['==', ieee_mant, 0], [select, ['>', ieee_exp, 1], 0, 1], 1]],
                [mv, i64, [shl, m2, 2]],
                [elo, i64, 0],
                [ehi, i64, 0],
                [jj, i64, 0],
                [e10, i64, 0],
                [vr_tz, i64, 0],
                [vm_tz, i64, 0],
                [vp_adj, i64, 0]
            ],
            [
                'if',
                ['>=', e2, 0],
                [
                    'let*',
                    [
                        [q0, i64, [shr, ['*', e2, 78913], 18]],
                        [q, i64, [select, ['>', e2, 3], ['-', q0, 1], q0]],
                        [pb_m1, i64, [shr, ['*', q, 1217359], 19]]
                    ],
                    ['set!', jj, ['-', ['+', ['+', pb_m1, 125], q], ['+', e2, 64]]],
                    ['set!', e10, q],
                    [
                        'if',
                        ['u<', q, 64],
                        [
                            'let',
                            [[ep, ptr, ['i64->ptr', ['+', ['val->i64', [data, "rt_d_w1n_ryu_hot_inv"]], [shl, q, 4]]]]],
                            ['set!', elo, [load, i64, ep, 0]],
                            ['set!', ehi, [load, i64, ep, 8]]
                        ],
                        [
                            'let-mv',
                            [[rlo, i64], [rhi, i64]],
                            [call, "rt_w1n_ryu_ent_cold", q, 1],
                            ['set!', elo, rlo],
                            ['set!', ehi, rhi]
                        ]
                    ],
                    [
                        'if',
                        ['<=', q, 21],
                        [
                            'let*',
                            [[m5, i64, -3689348814741910323], [qmv, i64, [shr, [umulh, mv, m5], 2]]],
                            [
                                'if',
                                ['==', ['*', qmv, 5], mv],
                                ['set!', vr_tz, [call, "rt_ryu_mp5", qmv, ['-', q, 1]]],
                                [
                                    'if',
                                    ['!=', even, 0],
                                    ['set!', vm_tz, [call, "rt_ryu_mp5", ['-', mv, ['+', 1, mm_shift]], q]],
                                    ['set!', vp_adj, [call, "rt_ryu_mp5", ['+', mv, 2], q]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [ae2, i64, ['-', 0, e2]],
                        [q0, i64, [shr, ['*', ae2, 732923], 20]],
                        [q, i64, [select, ['>', ae2, 1], ['-', q0, 1], q0]],
                        [ii, i64, ['-', ae2, q]],
                        [pb_m1, i64, [shr, ['*', ii, 1217359], 19]]
                    ],
                    ['set!', jj, ['+', ['-', q, pb_m1], 60]],
                    ['set!', e10, ['+', q, e2]],
                    [
                        'if',
                        ['u<', ii, 64],
                        [
                            'let',
                            [[ep, ptr, ['i64->ptr', ['+', ['val->i64', [data, "rt_d_w1n_ryu_hot_pos"]], [shl, ii, 4]]]]],
                            ['set!', elo, [load, i64, ep, 0]],
                            ['set!', ehi, [load, i64, ep, 8]]
                        ],
                        [
                            'let-mv',
                            [[rlo, i64], [rhi, i64]],
                            [call, "rt_w1n_ryu_ent_cold", ii, 0],
                            ['set!', elo, rlo],
                            ['set!', ehi, rhi]
                        ]
                    ],
                    [
                        'if',
                        ['<=', q, 1],
                        [progn, ['set!', vr_tz, 1], ['if', ['!=', even, 0], ['set!', vm_tz, 1], ['set!', vp_adj, 1]]],
                        ['if', ['<', q, 63], ['if', ['==', ['and', mv, ['-', [shl, 1, q], 1]], 0], ['set!', vr_tz, 1]]]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [lo_v, i64, ['*', mv, elo]],
                    [p0_hi, i64, [umulh, mv, elo]],
                    [p1_lo, i64, ['*', mv, ehi]],
                    [p1_hi, i64, [umulh, mv, ehi]],
                    [mid_v, i64, ['+', p0_hi, p1_lo]],
                    [top_v, i64, ['+', p1_hi, [select, ['u<', mid_v, p0_hi], 1, 0]]],
                    [e2_lo, i64, [shl, elo, 1]],
                    [e2_hi, i64, ['or', [shl, ehi, 1], [shr, elo, 63]]],
                    [lo_p, i64, ['+', lo_v, e2_lo]],
                    [mid_add, i64, ['+', e2_hi, [select, ['u<', lo_p, lo_v], 1, 0]]],
                    [mid_p, i64, ['+', mid_v, mid_add]],
                    [top_p, i64, ['+', top_v, [select, ['u<', mid_p, mid_v], 1, 0]]],
                    [sm_lo, i64, [select, ['!=', mm_shift, 0], e2_lo, elo]],
                    [sm_hi, i64, [select, ['!=', mm_shift, 0], e2_hi, ehi]],
                    [sub_mid, i64, ['+', sm_hi, [select, ['u<', lo_v, sm_lo], 1, 0]]],
                    [mid_m, i64, ['-', mid_v, sub_mid]],
                    [top_m, i64, ['-', top_v, [select, ['u<', mid_v, sub_mid], 1, 0]]],
                    [vr, i64, 0],
                    [vp, i64, 0],
                    [vm, i64, 0]
                ],
                [
                    'if',
                    ['==', jj, 0],
                    [progn, ['set!', vr, mid_v], ['set!', vp, ['-', mid_p, vp_adj]], ['set!', vm, mid_m]],
                    [
                        'let',
                        [[sh, i64, ['-', 64, jj]]],
                        ['set!', vr, ['or', [shr, mid_v, jj], [shl, top_v, sh]]],
                        ['set!', vp, ['-', ['or', [shr, mid_p, jj], [shl, top_p, sh]], vp_adj]],
                        ['set!', vm, ['or', [shr, mid_m, jj], [shl, top_m, sh]]]
                    ]
                ],
                [
                    'if',
                    ['or', ['!=', vr_tz, 0], ['!=', vm_tz, 0]],
                    [
                        'let',
                        [[flags, i64, ['or', sign, ['or', [shl, even, 1], ['or', [shl, vr_tz, 2], [shl, vm_tz, 3]]]]]],
                        [tailcall, "rt_ryu_shorten_slow", vr, vp, vm, e10, flags, buf]
                    ]
                ],
                [
                    'let',
                    [
                        [removed, i64, 0],
                        [round_up, i64, 0],
                        [m25, i64, 2951479051793528259],
                        [m10, i64, -3689348814741910323]
                    ],
                    [
                        'if',
                        ['u>=', ['-', vp, vm], 100],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let',
                                [[qvp, i64, [shr, [umulh, [shr, vp, 2], m25], 2]], [qvm, i64, [shr, [umulh, [shr, vm, 2], m25], 2]]],
                                ['if', ['u<=', qvp, qvm], [break]],
                                [
                                    'let*',
                                    [[qvr, i64, [shr, [umulh, [shr, vr, 2], m25], 2]], [vr_rem, i64, ['-', vr, ['*', qvr, 100]]]],
                                    ['set!', vp, qvp],
                                    ['set!', vm, qvm],
                                    ['set!', vr, qvr],
                                    ['set!', round_up, [select, ['u>=', vr_rem, 50], 1, 0]],
                                    ['set!', removed, ['+', removed, 2]]
                                ]
                            ]
                        ]
                    ],
                    [
                        while,
                        ['==', 1, 1],
                        [
                            'let',
                            [[qvp, i64, [shr, [umulh, vp, m10], 3]], [qvm, i64, [shr, [umulh, vm, m10], 3]]],
                            ['if', ['u<=', qvp, qvm], [break]],
                            [
                                'let*',
                                [[qvr, i64, [shr, [umulh, vr, m10], 3]], [vr_rem, i64, ['-', vr, ['*', qvr, 10]]]],
                                ['set!', vp, qvp],
                                ['set!', vm, qvm],
                                ['set!', vr, qvr],
                                ['set!', round_up, [select, ['u>=', vr_rem, 5], 1, 0]],
                                ['set!', removed, ['+', removed, 1]]
                            ]
                        ]
                    ],
                    ['set!', vr, ['+', vr, [select, ['==', vr, vm], 1, round_up]]],
                    [tailcall, "rt_ryu_emit_digits", vr, ['+', e10, removed], sign, buf]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_f64_to_str_raw",
        [[f, f64]],
        '->',
        [val],
        [
            'let*',
            [
                [bits, i64, ['f64->bits', f]],
                [sign, i64, [shr, bits, 63]],
                [abs_bits, i64, ['and', bits, 9223372036854775807]]
            ],
            ['if', ['u>', abs_bits, 9218868437227405312], [ret, [data, "rt_d_nan"]]],
            [
                'if',
                ['==', abs_bits, 9218868437227405312],
                [ret, ['if', ['!=', sign, 0], [data, "rt_d_neg_inf"], [data, "rt_d_inf"]]]
            ],
            [
                'if',
                ['==', abs_bits, 0],
                [ret, ['if', ['!=', sign, 0], [data, "rt_d_neg_zero"], [data, "rt_d_pos_zero"]]]
            ],
            [
                'let*',
                [[cur, i64, ['hp-get']], [lim, i64, ['hl-get']], [chk, i64, ['+', cur, 48]]],
                [
                    'if',
                    ['and', ['u>=', chk, cur], ['u<=', chk, lim]],
                    [
                        'let*',
                        [
                            [len, i64, [call, "rt_ryu_format", abs_bits, sign, ['i64->ptr', ['+', cur, 16]]]],
                            [totb, i64, ['and', ['+', len, 24], -8]],
                            [pp, ptr, ['i64->ptr', cur]]
                        ],
                        ['hp-set', ['+', cur, totb]],
                        [store, i64, pp, 0, ['or', [shl, totb, 8], 16]],
                        [store, i64, pp, 8, len],
                        [store, i8, pp, ['+', 16, len], [trunc, i8, 0]],
                        [ret, ['i64->val', ['or', cur, 2]]]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [buf, ptr, [alloca, 32]],
                    [buf_i, i64, ['ptr->i64', buf]],
                    [len, i64, [call, "rt_ryu_format", abs_bits, sign, buf]],
                    [out, val, [call, "rt_str_alloc", len]],
                    [dst, ptr, ['i64->ptr', ['+', ['-', ['val->i64', out], 2], 16]]],
                    [src, ptr, ['i64->ptr', buf_i]],
                    [i, i64, 0]
                ],
                [
                    while,
                    ['<=', ['+', i, 8], len],
                    [store, i64, dst, i, [load, i64, src, i]],
                    ['set!', i, ['+', i, 8]]
                ],
                [
                    'if',
                    ['<=', ['+', i, 4], len],
                    [progn, [store, i32, dst, i, [load, i32, src, i]], ['set!', i, ['+', i, 4]]]
                ],
                [
                    'if',
                    ['<=', ['+', i, 2], len],
                    [progn, [store, i16, dst, i, [load, i16, src, i]], ['set!', i, ['+', i, 2]]]
                ],
                ['if', ['<', i, len], [store, i8, dst, i, [load, i8, src, i]]],
                [ret, out]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f64_to_str",
        [[x, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
            [
                'if',
                ['==', tg, 5],
                [
                    'let',
                    [[p, ptr, ['i64->ptr', ['-', w, 5]]]],
                    [
                        'if',
                        ['==', ['and', [load, i64, p, 0], 248], 216],
                        [tailcall, "rt_f64_to_str_raw", [load, f64, p, 8]]
                    ],
                    ['call-void', "rt_err_not_num"],
                    [ret, [nil]]
                ]
            ],
            ['if', ['==', tg, 0], [tailcall, "rt_f64_to_str_raw", ['i64->f64', [sar, w, 3]]]],
            ['if', ['==', tg, 6], [tailcall, "rt_f64_to_str_raw", [call, "rt_f64_unbox", x]]],
            ['call-void', "rt_err_not_num"],
            [ret, [nil]]
        ]
    ],
    [
        routine,
        "rt_el_core",
        [[w0, i64], [q, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let*',
            [[lz, i64, [clz, w0]], [w, i64, [shl, w0, lz]], [exp2_base, i64, 0], [elo, i64, 0], [ehi, i64, 0]],
            [
                'if',
                ['>=', q, 0],
                [
                    'let',
                    [[k, i64, ['+', [shr, ['*', q, 1217359], 19], 1]]],
                    ['set!', exp2_base, ['+', ['-', ['+', k, q], lz], 10]],
                    [
                        'if',
                        ['u<', q, 64],
                        [
                            'let',
                            [[ep, ptr, ['i64->ptr', ['+', ['val->i64', [data, "rt_d_w1n_ryu_hot_pos"]], [shl, q, 4]]]]],
                            ['set!', elo, [load, i64, ep, 0]],
                            ['set!', ehi, [load, i64, ep, 8]]
                        ],
                        [
                            'let-mv',
                            [[rlo, i64], [rhi, i64]],
                            [call, "rt_w1n_ryu_ent_cold", q, 0],
                            ['set!', elo, rlo],
                            ['set!', ehi, rhi]
                        ]
                    ]
                ],
                [
                    'let*',
                    [[ae, i64, ['-', 0, q]], [k, i64, ['+', [shr, ['*', ae, 1217359], 19], 1]]],
                    ['set!', exp2_base, ['-', ['-', ['-', 11, lz], ae], k]],
                    [
                        'if',
                        ['u<', ae, 64],
                        [
                            'let',
                            [[ep, ptr, ['i64->ptr', ['+', ['val->i64', [data, "rt_d_w1n_ryu_hot_inv"]], [shl, ae, 4]]]]],
                            ['set!', elo, [load, i64, ep, 0]],
                            ['set!', ehi, [load, i64, ep, 8]]
                        ],
                        [
                            'let-mv',
                            [[rlo, i64], [rhi, i64]],
                            [call, "rt_w1n_ryu_ent_cold", ae, 1],
                            ['set!', elo, rlo],
                            ['set!', ehi, rhi]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [hi_w, i64, ['or', [shl, ehi, 3], [shr, elo, 61]]],
                    [lo_w, i64, [shl, elo, 3]],
                    [p0_hi, i64, [umulh, w, lo_w]],
                    [p1_lo, i64, ['*', w, hi_w]],
                    [p1_hi, i64, [umulh, w, hi_w]],
                    [mid_sum, i64, ['+', p1_lo, p0_hi]],
                    [carry, i64, [select, ['u<', mid_sum, p1_lo], 1, 0]],
                    [upper, i64, ['+', p1_hi, carry]],
                    [u_low9, i64, ['and', upper, 511]]
                ],
                ['if', ['and', ['==', u_low9, 511], ['u>=', mid_sum, -16]], [ret, -1]],
                ['if', ['and', ['==', u_low9, 0], ['u<', mid_sum, 16]], [ret, -1]],
                [
                    'let*',
                    [[msb, i64, [shr, upper, 63]], [bexp, i64, ['+', ['+', exp2_base, msb], 1075]]],
                    ['if', ['<=', bexp, 0], [ret, -1]],
                    [
                        'let*',
                        [[mant, i64, [shr, upper, ['+', 9, msb]]], [half_bit, i64, ['and', mant, 1]]],
                        ['set!', mant, [shr, ['+', mant, half_bit], 1]],
                        [
                            'if',
                            ['!=', [shr, mant, 53], 0],
                            [progn, ['set!', mant, [shr, mant, 1]], ['set!', bexp, ['+', bexp, 1]]]
                        ],
                        ['if', ['>=', bexp, 2047], [ret, 9218868437227405312]],
                        [ret, ['or', [shl, bexp, 52], ['and', mant, 4503599627370495]]]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_el_scan",
        [[s, val]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let*',
            [
                [os, i64, ['-', ['val->i64', s], 2]],
                [slen, i64, [load, i64, ['i64->ptr', os], 8]],
                [sp, ptr, ['i64->ptr', ['+', os, 16]]],
                [i, i64, 0],
                [neg, i64, 0]
            ],
            [
                while,
                ['<', i, slen],
                [
                    'let',
                    [[c, i64, [zext, i64, [load, i8, sp, i]]]],
                    [
                        'if',
                        ['or', ['==', c, 32], ['==', c, 10], ['==', c, 9], ['==', c, 13]],
                        ['set!', i, ['+', i, 1]],
                        [break]
                    ]
                ]
            ],
            ['if', ['>=', i, slen], [ret, -1]],
            [
                'let',
                [[c0, i64, [zext, i64, [load, i8, sp, i]]]],
                [
                    'if',
                    ['==', c0, 45],
                    [progn, ['set!', neg, 1], ['set!', i, ['+', i, 1]]],
                    ['if', ['==', c0, 43], ['set!', i, ['+', i, 1]]]
                ]
            ],
            [
                'let',
                [[w, i64, 0], [nd, i64, 0], [exp_adj, i64, 0], [trunc_f, i64, 0]],
                [
                    while,
                    ['<', i, slen],
                    [
                        'let',
                        [[d, i64, ['-', [zext, i64, [load, i8, sp, i]], 48]]],
                        ['if', ['or', ['<', d, 0], ['>', d, 9]], [break]],
                        [
                            'if',
                            ['or', ['!=', nd, 0], ['!=', d, 0]],
                            [
                                'if',
                                ['<', nd, 19],
                                [progn, ['set!', w, ['+', ['*', w, 10], d]], ['set!', nd, ['+', nd, 1]]],
                                [progn, ['set!', exp_adj, ['+', exp_adj, 1]], ['if', ['!=', d, 0], ['set!', trunc_f, 1]]]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [
                    'if',
                    ['and', ['<', i, slen], ['==', [zext, i64, [load, i8, sp, i]], 46]],
                    [
                        progn,
                        ['set!', i, ['+', i, 1]],
                        [
                            while,
                            ['<', i, slen],
                            [
                                'let',
                                [[d, i64, ['-', [zext, i64, [load, i8, sp, i]], 48]]],
                                ['if', ['or', ['<', d, 0], ['>', d, 9]], [break]],
                                [
                                    'if',
                                    ['or', ['!=', nd, 0], ['!=', d, 0]],
                                    [
                                        'if',
                                        ['<', nd, 19],
                                        [
                                            progn,
                                            ['set!', w, ['+', ['*', w, 10], d]],
                                            ['set!', nd, ['+', nd, 1]],
                                            ['set!', exp_adj, ['-', exp_adj, 1]]
                                        ],
                                        ['if', ['!=', d, 0], ['set!', trunc_f, 1]]
                                    ],
                                    ['set!', exp_adj, ['-', exp_adj, 1]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [[e_val, i64, [call, "rt_w1n_scan_dec_exp", ['+', os, 16], slen, i]]],
                    [
                        'let',
                        [[q, i64, ['+', exp_adj, e_val]]],
                        ['if', ['==', w, 0], [ret, -1]],
                        [
                            'if',
                            ['>', q, 308],
                            [
                                ret,
                                ['if', ['!=', neg, 0], ['xor', 9218868437227405312, -9223372036854775808], 9218868437227405312]
                            ]
                        ],
                        ['if', ['<', q, -342], [ret, ['if', ['!=', neg, 0], -9223372036854775808, 0]]],
                        [
                            'let',
                            [[res, i64, [call, "rt_el_core", w, q]]],
                            ['if', ['==', res, -1], [ret, -1]],
                            [
                                'if',
                                ['!=', trunc_f, 0],
                                ['let', [[res2, i64, [call, "rt_el_core", ['+', w, 1], q]]], ['if', ['!=', res, res2], [ret, -1]]]
                            ],
                            ['if', ['!=', neg, 0], ['set!', res, ['xor', res, -9223372036854775808]]],
                            [ret, res]
                        ]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_big_bitlen",
        [[x, val]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let*',
            [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
            [
                'if',
                ['==', tg, 0],
                ['let', [[v, i64, [sar, w, 3]]], ['if', ['<=', v, 0], [ret, 0]], [ret, ['-', 64, [clz, v]]]]
            ],
            [
                'let*',
                [
                    [obj, i64, ['-', w, 6]],
                    [nl, i64, [load, i64, ['i64->ptr', obj], 16]],
                    [lp, ptr, ['i64->ptr', ['+', obj, 24]]]
                ],
                [
                    while,
                    ['>', nl, 0],
                    [
                        'let',
                        [[top, i64, [zext, i64, [load, i32, lp, ['*', ['-', nl, 1], 4]]]]],
                        [
                            'if',
                            ['!=', top, 0],
                            [ret, ['+', [shl, ['-', nl, 1], 5], ['-', 64, [clz, top]]]],
                            ['set!', nl, ['-', nl, 1]]
                        ]
                    ]
                ],
                [ret, 0]
            ]
        ]
    ],
    [
        routine,
        "rt_big_shl",
        [[x, val], [shift, i64]],
        '->',
        [val],
        ['if', ['or', ['<=', shift, 0], ['==', ['val->i64', x], 0]], [ret, x]],
        [
            'let*',
            [
                [bx, val, [call, "rt_to_big", x]],
                [ob0, i64, ['-', ['val->i64', bx], 6]],
                [nx, i64, [load, i64, ['i64->ptr', ob0], 16]],
                [sx, i64, [load, i64, ['i64->ptr', ob0], 8]],
                [ws, i64, [shr, shift, 5]],
                [bs, i64, ['and', shift, 31]],
                [out_n, i64, ['+', nx, ['+', ws, 1]]],
                [out, val, [call, "rt_alloc_big", out_n, sx]],
                [lx, ptr, ['i64->ptr', ['+', ['-', ['val->i64', bx], 6], 24]]],
                [lo, ptr, ['i64->ptr', ['+', ['-', ['val->i64', out], 6], 24]]],
                [i, i64, 0],
                [carry, i64, 0]
            ],
            [
                'if',
                ['==', bs, 0],
                [
                    while,
                    ['u<', i, nx],
                    [store, i32, lo, ['*', ['+', i, ws], 4], [load, i32, lx, ['*', i, 4]]],
                    ['set!', i, ['+', i, 1]]
                ],
                [
                    progn,
                    [
                        while,
                        ['u<', i, nx],
                        [
                            'let*',
                            [[v, i64, [zext, i64, [load, i32, lx, ['*', i, 4]]]], [nv, i64, ['or', [shl, v, bs], carry]]],
                            [store, i32, lo, ['*', ['+', i, ws], 4], [trunc, i32, nv]],
                            ['set!', carry, [shr, v, ['-', 32, bs]]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [store, i32, lo, ['*', ['+', nx, ws], 4], [trunc, i32, carry]]
                ]
            ],
            [tailcall, "rt_big_norm", out]
        ]
    ],
    [
        routine,
        "rt_big_pow",
        [[base, i64], [exp, i64]],
        '->',
        [val],
        [
            'let',
            [[acc, val, ['i64->val', 8]], [b, val, ['i64->val', [shl, base, 3]]], [n, i64, exp]],
            [
                while,
                ['>', n, 0],
                ['call-void', "rt_w1n_sb_charge", 1],
                ['if', ['!=', ['and', n, 1], 0], ['set!', acc, [call, "rt_mul2", acc, b]]],
                ['set!', n, [shr, n, 1]],
                ['if', ['>', n, 0], ['set!', b, [call, "rt_mul2", b, b]]]
            ],
            [ret, acc]
        ]
    ],
    [
        routine,
        "rt_f64_ldexp",
        [[x_in, f64], [k_in, i64]],
        '->',
        [f64],
        [attrs, noguard],
        [
            'let',
            [
                [x, f64, x_in],
                [k, i64, k_in],
                [two64, f64, ['bits->f64', 4895412794951729152]],
                [two, f64, [f, 2.0]]
            ],
            [while, ['>=', k, 64], ['set!', x, [fdiv, x, two64]], ['set!', k, ['-', k, 64]]],
            [while, ['>=', k, 1], ['set!', x, [fdiv, x, two]], ['set!', k, ['-', k, 1]]],
            [while, ['<=', k, -64], ['set!', x, [fmul, x, two64]], ['set!', k, ['+', k, 64]]],
            [while, ['<=', k, -1], ['set!', x, [fmul, x, two]], ['set!', k, ['+', k, 1]]],
            [ret, x]
        ]
    ],
    [
        routine,
        "rt_f64_parse_exact",
        [[s, val]],
        '->',
        [val],
        [
            'let*',
            [
                [os0, i64, ['-', ['val->i64', s], 2]],
                [slen, i64, [load, i64, ['i64->ptr', os0], 8]],
                [sp0, ptr, ['i64->ptr', ['+', os0, 16]]],
                [i, i64, 0],
                [neg, i64, 0]
            ],
            [
                while,
                ['<', i, slen],
                [
                    'let',
                    [[c, i64, [zext, i64, [load, i8, sp0, i]]]],
                    [
                        'if',
                        ['or', ['==', c, 32], ['==', c, 10], ['==', c, 9], ['==', c, 13]],
                        ['set!', i, ['+', i, 1]],
                        [break]
                    ]
                ]
            ],
            [
                'if',
                ['<', i, slen],
                [
                    'let',
                    [[c0, i64, [zext, i64, [load, i8, sp0, i]]]],
                    [
                        'if',
                        ['==', c0, 45],
                        [progn, ['set!', neg, 1], ['set!', i, ['+', i, 1]]],
                        ['if', ['==', c0, 43], ['set!', i, ['+', i, 1]]]
                    ]
                ]
            ],
            [
                'let',
                [
                    [sig, i64, 0],
                    [frac_len, i64, 0],
                    [saw_nz, i64, 0],
                    [saw_digit, i64, 0],
                    [sticky_800, i64, 0],
                    [j, i64, i]
                ],
                [
                    while,
                    ['<', j, slen],
                    [
                        'let',
                        [[d, i64, ['-', [zext, i64, [load, i8, sp0, j]], 48]]],
                        ['if', ['or', ['<', d, 0], ['>', d, 9]], [break]],
                        ['set!', saw_digit, 1],
                        [
                            'if',
                            ['or', ['!=', saw_nz, 0], ['!=', d, 0]],
                            [
                                progn,
                                ['set!', saw_nz, 1],
                                ['if', ['>=', sig, 800], ['if', ['!=', d, 0], ['set!', sticky_800, 1]]],
                                ['set!', sig, ['+', sig, 1]]
                            ]
                        ],
                        ['set!', j, ['+', j, 1]]
                    ]
                ],
                [
                    'if',
                    ['and', ['<', j, slen], ['==', [zext, i64, [load, i8, sp0, j]], 46]],
                    [
                        progn,
                        ['set!', j, ['+', j, 1]],
                        [
                            while,
                            ['<', j, slen],
                            [
                                'let',
                                [[d, i64, ['-', [zext, i64, [load, i8, sp0, j]], 48]]],
                                ['if', ['or', ['<', d, 0], ['>', d, 9]], [break]],
                                ['set!', saw_digit, 1],
                                ['set!', frac_len, ['+', frac_len, 1]],
                                [
                                    'if',
                                    ['or', ['!=', saw_nz, 0], ['!=', d, 0]],
                                    [
                                        progn,
                                        ['set!', saw_nz, 1],
                                        ['if', ['>=', sig, 800], ['if', ['!=', d, 0], ['set!', sticky_800, 1]]],
                                        ['set!', sig, ['+', sig, 1]]
                                    ]
                                ],
                                ['set!', j, ['+', j, 1]]
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [[e_val, i64, [call, "rt_w1n_scan_dec_exp", ['+', os0, 16], slen, j]]],
                    [
                        'if',
                        ['==', saw_nz, 0],
                        [
                            'let',
                            [[z_neg, i64, ['if', ['and', ['!=', neg, 0], ['!=', saw_digit, 0]], 1, 0]]],
                            [tailcall, "rt_f64_box", ['bits->f64', ['if', ['!=', z_neg, 0], -9223372036854775808, 0]]]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [keep_sig, i64, ['if', ['>', sig, 800], 801, sig]],
                            [e, i64, ['-', e_val, frac_len]],
                            [e_adj, i64, ['if', ['>', sig, 800], ['+', e, ['-', sig, 801]], e]]
                        ],
                        [
                            'if',
                            ['>=', ['+', ['-', keep_sig, 1], e_adj], 309],
                            [
                                tailcall,
                                "rt_f64_box",
                                [
                                    'bits->f64',
                                    ['if', ['!=', neg, 0], ['xor', 9218868437227405312, -9223372036854775808], 9218868437227405312]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['<=', ['+', keep_sig, e_adj], -326],
                            [tailcall, "rt_f64_box", ['bits->f64', ['if', ['!=', neg, 0], -9223372036854775808, 0]]]
                        ],
                        [
                            'let*',
                            [
                                [digbuf, val, [call, "rt_str_alloc", keep_sig]],
                                [sp, ptr, ['i64->ptr', ['+', ['-', ['val->i64', s], 2], 16]]],
                                [dp, ptr, ['i64->ptr', ['+', ['-', ['val->i64', digbuf], 2], 16]]],
                                [k, i64, i],
                                [wp, i64, 0],
                                [nz2, i64, 0],
                                [max_fill, i64, ['if', ['>', sig, 800], 800, sig]]
                            ],
                            [
                                while,
                                ['and', ['<', k, slen], ['<', wp, max_fill]],
                                [
                                    'let',
                                    [[d, i64, ['-', [zext, i64, [load, i8, sp, k]], 48]]],
                                    ['if', ['or', ['<', d, 0], ['>', d, 9]], [break]],
                                    [
                                        'if',
                                        ['or', ['!=', nz2, 0], ['!=', d, 0]],
                                        [
                                            progn,
                                            ['set!', nz2, 1],
                                            [store, i8, dp, wp, [trunc, i8, ['+', d, 48]]],
                                            ['set!', wp, ['+', wp, 1]]
                                        ]
                                    ],
                                    ['set!', k, ['+', k, 1]]
                                ]
                            ],
                            [
                                'if',
                                ['and', ['<', k, slen], ['==', [zext, i64, [load, i8, sp, k]], 46], ['<', wp, max_fill]],
                                [
                                    progn,
                                    ['set!', k, ['+', k, 1]],
                                    [
                                        while,
                                        ['and', ['<', k, slen], ['<', wp, max_fill]],
                                        [
                                            'let',
                                            [[d, i64, ['-', [zext, i64, [load, i8, sp, k]], 48]]],
                                            ['if', ['or', ['<', d, 0], ['>', d, 9]], [break]],
                                            [
                                                'if',
                                                ['or', ['!=', nz2, 0], ['!=', d, 0]],
                                                [
                                                    progn,
                                                    ['set!', nz2, 1],
                                                    [store, i8, dp, wp, [trunc, i8, ['+', d, 48]]],
                                                    ['set!', wp, ['+', wp, 1]]
                                                ]
                                            ],
                                            ['set!', k, ['+', k, 1]]
                                        ]
                                    ]
                                ]
                            ],
                            ['if', ['>', sig, 800], [store, i8, dp, 800, [trunc, i8, ['if', ['!=', sticky_800, 0], 49, 48]]]],
                            [
                                'let*',
                                [
                                    [dval, val, [call, "rt_b_string_to_number", digbuf]],
                                    [num, val, dval],
                                    [den, val, ['i64->val', 8]]
                                ],
                                [
                                    'if',
                                    ['>=', e_adj, 0],
                                    ['let', [[p10, val, [call, "rt_big_pow", 10, e_adj]]], ['set!', num, [call, "rt_mul2", dval, p10]]],
                                    ['set!', den, [call, "rt_big_pow", 10, ['-', 0, e_adj]]]
                                ],
                                [
                                    'let*',
                                    [
                                        [bl_n, i64, [call, "rt_big_bitlen", num]],
                                        [bl_d, i64, [call, "rt_big_bitlen", den]],
                                        [k0, i64, ['-', 52, ['-', bl_n, bl_d]]],
                                        [nn, val, num],
                                        [dd, val, den]
                                    ],
                                    [
                                        'if',
                                        ['>=', k0, 0],
                                        ['set!', nn, [call, "rt_big_shl", num, k0]],
                                        ['set!', dd, [call, "rt_big_shl", den, ['-', 0, k0]]]
                                    ],
                                    [
                                        'let*',
                                        [
                                            [q0, val, [call, "rt_div2", nn, dd]],
                                            [
                                                k1,
                                                i64,
                                                ['if', ['<', [call, "rt_cmp", q0, ['i64->val', [shl, 4503599627370496, 3]]], 0], ['+', k0, 1], k0]
                                            ],
                                            [kf, i64, ['if', ['>', k1, 1074], 1074, k1]],
                                            [nn2, val, num],
                                            [dd2, val, den]
                                        ],
                                        [
                                            'if',
                                            ['>=', kf, 0],
                                            ['set!', nn2, [call, "rt_big_shl", num, kf]],
                                            ['set!', dd2, [call, "rt_big_shl", den, ['-', 0, kf]]]
                                        ],
                                        [
                                            'let*',
                                            [
                                                [q, val, [call, "rt_div2", nn2, dd2]],
                                                ['rem', val, [call, "rt_mod2", nn2, dd2]],
                                                [r2, val, [call, "rt_mul2", 'rem', ['i64->val', 16]]],
                                                [c, i64, [call, "rt_cmp", r2, dd2]]
                                            ],
                                            [
                                                'if',
                                                ['or', ['>', c, 0], ['and', ['==', c, 0], ['!=', ['and', [call, "rt_val_to_i64", q], 1], 0]]],
                                                ['set!', q, [call, "rt_add2", q, ['i64->val', 8]]]
                                            ],
                                            [
                                                'let*',
                                                [
                                                    [qi, i64, [call, "rt_val_to_i64", q]],
                                                    [bl_q, i64, ['-', 64, [clz, qi]]],
                                                    [
                                                        res,
                                                        f64,
                                                        [
                                                            'if',
                                                            ['>', ['-', bl_q, kf], 1024],
                                                            ['bits->f64', 9218868437227405312],
                                                            [call, "rt_f64_ldexp", ['i64->f64', qi], kf]
                                                        ]
                                                    ],
                                                    [rbits, i64, ['f64->bits', res]]
                                                ],
                                                ['if', ['!=', neg, 0], ['set!', rbits, ['xor', rbits, -9223372036854775808]]],
                                                [tailcall, "rt_f64_box", ['bits->f64', rbits]]
                                            ]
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
        routine,
        "rt_f64_parse_fast_raw",
        [[buf, i64], [slen, i64]],
        '->',
        [i64, i64],
        [attrs, noguard],
        [
            'if',
            ['and', ['>', slen, 0], ['<=', slen, 32]],
            [
                'let*',
                [
                    [p, ptr, ['i64->ptr', buf]],
                    [first, i64, [zext, i64, [load, i8, p, 0]]],
                    [neg, i64, [select, ['==', first, 45], -9223372036854775808, 0]],
                    [is_d0, i64, [select, ['u<', ['-', first, 48], 10], 1, 0]]
                ],
                [
                    'if',
                    ['or', ['!=', is_d0, 0], ['==', first, 45], ['==', first, 43]],
                    [
                        'let',
                        [
                            [i, i64, [select, ['!=', is_d0, 0], 0, 1]],
                            [w, i64, 0],
                            [sig, i64, 0],
                            [saw_digit, i64, 0],
                            [exp, i64, 0],
                            [in_frac, i64, 0],
                            [bad, i64, 0]
                        ],
                        [
                            'if',
                            ['<', i, slen],
                            [
                                progn,
                                [
                                    'let',
                                    [[d0, i64, ['-', [zext, i64, [load, i8, p, i]], 48]]],
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['u<', d0, 10],
                                            ['<', ['+', i, 1], slen],
                                            ['==', [zext, i64, [load, i8, p, ['+', i, 1]]], 46]
                                        ],
                                        [
                                            progn,
                                            ['set!', saw_digit, 1],
                                            ['set!', w, d0],
                                            ['set!', sig, [select, ['!=', d0, 0], 1, 0]],
                                            ['set!', i, ['+', i, 2]],
                                            ['set!', in_frac, 1]
                                        ],
                                        [
                                            progn,
                                            [
                                                while,
                                                ['and', ['<', i, slen], ['==', [zext, i64, [load, i8, p, i]], 48]],
                                                ['set!', saw_digit, 1],
                                                ['set!', i, ['+', i, 1]]
                                            ],
                                            [
                                                while,
                                                ['and', ['<=', ['+', i, 8], slen], ['<=', sig, 11]],
                                                [
                                                    'let',
                                                    [[v0, i64, ['xor', [load, i64, p, i], 3472328296227680304]]],
                                                    ['if', ['!=', ['and', ['or', v0, ['+', v0, 434041037028460038]], -1085102592571150096], 0], [break]],
                                                    [
                                                        'let*',
                                                        [
                                                            [v1, i64, ['and', [shr, ['*', v0, 2561], 8], 71777214294589695]],
                                                            [v2, i64, ['and', [shr, ['*', v1, 6553601], 16], 281470681808895]],
                                                            [d8, i64, [shr, ['*', v2, 42949672960001], 32]]
                                                        ],
                                                        ['set!', saw_digit, 1],
                                                        ['set!', w, ['+', ['*', w, 100000000], d8]],
                                                        ['set!', sig, ['+', sig, 8]],
                                                        ['set!', i, ['+', i, 8]]
                                                    ]
                                                ]
                                            ],
                                            [
                                                while,
                                                ['<', i, slen],
                                                [
                                                    'let',
                                                    [[d, i64, ['-', [zext, i64, [load, i8, p, i]], 48]]],
                                                    ['if', ['u>=', d, 10], [break]],
                                                    ['set!', saw_digit, 1],
                                                    ['if', ['>=', sig, 19], [progn, ['set!', bad, 1], [break]]],
                                                    ['set!', w, ['+', ['*', w, 10], d]],
                                                    ['set!', sig, ['+', sig, 1]],
                                                    ['set!', i, ['+', i, 1]]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['and', ['==', bad, 0], ['<', i, slen], ['==', [zext, i64, [load, i8, p, i]], 46]],
                                                [progn, ['set!', i, ['+', i, 1]], ['set!', in_frac, 1]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['!=', in_frac, 0],
                                    [
                                        'let',
                                        [[frac_start, i64, i]],
                                        [
                                            'if',
                                            ['==', sig, 0],
                                            [
                                                while,
                                                ['and', ['<', i, slen], ['==', [zext, i64, [load, i8, p, i]], 48]],
                                                ['set!', saw_digit, 1],
                                                ['set!', i, ['+', i, 1]]
                                            ]
                                        ],
                                        [
                                            'let',
                                            [[sig_rem, i64, ['-', 19, sig]]],
                                            [
                                                while,
                                                ['and', ['<=', ['+', i, 8], slen], ['>=', sig_rem, 8]],
                                                [
                                                    'let',
                                                    [[v0, i64, ['xor', [load, i64, p, i], 3472328296227680304]]],
                                                    ['if', ['!=', ['and', ['or', v0, ['+', v0, 434041037028460038]], -1085102592571150096], 0], [break]],
                                                    [
                                                        'let*',
                                                        [
                                                            [v1, i64, ['and', [shr, ['*', v0, 2561], 8], 71777214294589695]],
                                                            [v2, i64, ['and', [shr, ['*', v1, 6553601], 16], 281470681808895]],
                                                            [d8, i64, [shr, ['*', v2, 42949672960001], 32]]
                                                        ],
                                                        ['set!', saw_digit, 1],
                                                        ['set!', w, ['+', ['*', w, 100000000], d8]],
                                                        ['set!', i, ['+', i, 8]],
                                                        ['set!', sig_rem, ['-', sig_rem, 8]]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['and', ['<=', ['+', i, 4], slen], ['>=', sig_rem, 4]],
                                                [
                                                    'let*',
                                                    [[ch4, i64, [zext, i64, [load, i32, p, i]]], [mask4, i64, 4042322160], [ascii4, i64, 808464432]],
                                                    [
                                                        'if',
                                                        [
                                                            '==',
                                                            ['or', ['xor', ['and', ch4, mask4], ascii4], ['xor', ['and', ['+', ch4, 101058054], mask4], ascii4]],
                                                            0
                                                        ],
                                                        [
                                                            'let*',
                                                            [
                                                                [v0, i64, ['and', ch4, 252645135]],
                                                                [v1, i64, ['+', ['*', ['and', v0, 16711935], 10], ['and', [shr, v0, 8], 16711935]]],
                                                                [d4, i64, ['+', ['*', ['and', v1, 65535], 100], [shr, v1, 16]]]
                                                            ],
                                                            ['set!', saw_digit, 1],
                                                            ['set!', w, ['+', ['*', w, 10000], d4]],
                                                            ['set!', i, ['+', i, 4]],
                                                            ['set!', sig_rem, ['-', sig_rem, 4]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                while,
                                                ['<', i, slen],
                                                [
                                                    'let',
                                                    [[d, i64, ['-', [zext, i64, [load, i8, p, i]], 48]]],
                                                    ['if', ['u>=', d, 10], [break]],
                                                    ['set!', saw_digit, 1],
                                                    ['if', ['<=', sig_rem, 0], [progn, ['set!', bad, 1], [break]]],
                                                    ['set!', w, ['+', ['*', w, 10], d]],
                                                    ['set!', i, ['+', i, 1]],
                                                    ['set!', sig_rem, ['-', sig_rem, 1]]
                                                ]
                                            ],
                                            ['set!', exp, ['-', frac_start, i]]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['and', ['==', bad, 0], ['<', i, slen]],
                                    [
                                        'if',
                                        ['==', ['or', [zext, i64, [load, i8, p, i]], 32], 101],
                                        [
                                            'let',
                                            [[e_neg, i64, 0], [e_val, i64, 0], [e_dig, i64, 0]],
                                            ['set!', i, ['+', i, 1]],
                                            [
                                                'if',
                                                ['<', i, slen],
                                                [
                                                    'let',
                                                    [[ce1, i64, [zext, i64, [load, i8, p, i]]]],
                                                    [
                                                        'if',
                                                        ['==', ce1, 45],
                                                        [progn, ['set!', e_neg, 1], ['set!', i, ['+', i, 1]]],
                                                        ['if', ['==', ce1, 43], ['set!', i, ['+', i, 1]]]
                                                    ]
                                                ]
                                            ],
                                            [
                                                while,
                                                ['<', i, slen],
                                                [
                                                    'let',
                                                    [[d, i64, ['-', [zext, i64, [load, i8, p, i]], 48]]],
                                                    ['if', ['u>=', d, 10], [break]],
                                                    ['if', ['>=', e_dig, 4], [progn, ['set!', bad, 1], [break]]],
                                                    ['set!', e_val, ['+', ['*', e_val, 10], d]],
                                                    ['set!', e_dig, ['+', e_dig, 1]],
                                                    ['set!', i, ['+', i, 1]]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['==', e_dig, 0],
                                                ['set!', bad, 1],
                                                ['set!', exp, ['+', exp, [select, ['!=', e_neg, 0], ['-', 0, e_val], e_val]]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['and', ['==', bad, 0], ['==', i, slen], ['!=', saw_digit, 0]],
                                    [
                                        progn,
                                        ['if', ['==', w, 0], [ret, neg, 1]],
                                        [
                                            'if',
                                            ['and', ['u<=', w, 9007199254740992], ['u<=', ['+', exp, 22], 44]],
                                            [
                                                'let',
                                                [[f, f64, ['i64->f64', w]]],
                                                [
                                                    'if',
                                                    ['>', exp, 0],
                                                    [
                                                        'set!',
                                                        f,
                                                        [fmul, f, [loadx, f64, ['i64->ptr', ['val->i64', [data, "rt_d_f64_pow10"]]], exp, 8, 0]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['<', exp, 0],
                                                        [
                                                            'set!',
                                                            f,
                                                            [fdiv, f, [loadx, f64, ['i64->ptr', ['val->i64', [data, "rt_d_f64_pow10"]]], ['-', 0, exp], 8, 0]]
                                                        ]
                                                    ]
                                                ],
                                                [ret, ['or', ['f64->bits', f], neg], 1]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['and', ['>=', exp, -342], ['<=', exp, 308]],
                                            [
                                                'let',
                                                [[res, i64, [call, "rt_el_core", w, exp]]],
                                                ['if', ['==', res, -1], [ret, 0, 0]],
                                                [ret, ['or', res, neg], 1]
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
        [tailcall, "rt_w1n_f64_parse_general", buf, slen]
    ],
    [
        routine,
        "rt_w1n_f64_parse_general",
        [[buf, i64], [slen, i64]],
        '->',
        [i64, i64],
        [attrs, noguard],
        [
            'let',
            [[sp, ptr, ['i64->ptr', buf]], [i, i64, 0], [neg, i64, 0], [saw_digit, i64, 0]],
            [
                while,
                ['<', i, slen],
                [
                    'let',
                    [[c, i64, [zext, i64, [load, i8, sp, i]]]],
                    ['if', ['>', c, 32], [break]],
                    [
                        'if',
                        ['or', ['==', c, 32], ['==', c, 10], ['==', c, 9], ['==', c, 13]],
                        ['set!', i, ['+', i, 1]],
                        [break]
                    ]
                ]
            ],
            ['if', ['>=', i, slen], [ret, 0, 1]],
            [
                'let',
                [[c0, i64, [zext, i64, [load, i8, sp, i]]]],
                [
                    'if',
                    ['==', c0, 45],
                    [progn, ['set!', neg, 1], ['set!', i, ['+', i, 1]]],
                    ['if', ['==', c0, 43], ['set!', i, ['+', i, 1]]]
                ]
            ],
            [
                'if',
                ['>=', ['-', slen, i], 3],
                [
                    'let',
                    [[c0n, i64, [zext, i64, [load, i8, sp, i]]]],
                    [
                        'if',
                        ['and', ['u>=', ['-', c0n, 48], 10], ['!=', c0n, 46]],
                        [
                            'let',
                            [
                                [c1, i64, ['or', c0n, 32]],
                                [c2, i64, ['or', [zext, i64, [load, i8, sp, ['+', i, 1]]], 32]],
                                [c3, i64, ['or', [zext, i64, [load, i8, sp, ['+', i, 2]]], 32]]
                            ],
                            ['if', ['and', ['==', c1, 110], ['==', c2, 97], ['==', c3, 110]], [ret, 9221120237041090560, 1]],
                            [
                                'if',
                                ['and', ['==', c1, 105], ['==', c2, 110], ['==', c3, 102]],
                                [
                                    ret,
                                    ['if', ['!=', neg, 0], ['xor', 9218868437227405312, -9223372036854775808], 9218868437227405312],
                                    1
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'let',
                [[mant, i64, 0], [sig_cnt, i64, 0], [dec_exp, i64, 0], [trunc_f, i64, 0]],
                [
                    while,
                    ['<', i, slen],
                    [
                        'if',
                        ['and', ['>', sig_cnt, 0], ['<=', sig_cnt, 11], ['<=', ['+', i, 8], slen]],
                        [
                            'let',
                            [[v0, i64, ['xor', [load, i64, sp, i], 3472328296227680304]]],
                            [
                                'if',
                                ['==', ['and', ['or', v0, ['+', v0, 434041037028460038]], -1085102592571150096], 0],
                                [
                                    'let*',
                                    [
                                        [v1, i64, ['and', [shr, ['*', v0, 2561], 8], 71777214294589695]],
                                        [v2, i64, ['and', [shr, ['*', v1, 6553601], 16], 281470681808895]],
                                        [d8, i64, [shr, ['*', v2, 42949672960001], 32]]
                                    ],
                                    ['set!', mant, ['+', ['*', mant, 100000000], d8]],
                                    ['set!', sig_cnt, ['+', sig_cnt, 8]],
                                    ['set!', i, ['+', i, 8]],
                                    [continue]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[d, i64, ['-', [zext, i64, [load, i8, sp, i]], 48]]],
                        ['if', ['u>=', d, 10], [break]],
                        ['set!', saw_digit, 1],
                        [
                            'if',
                            ['or', ['!=', sig_cnt, 0], ['!=', d, 0]],
                            [
                                'if',
                                ['<', sig_cnt, 19],
                                [progn, ['set!', mant, ['+', ['*', mant, 10], d]], ['set!', sig_cnt, ['+', sig_cnt, 1]]],
                                [progn, ['set!', dec_exp, ['+', dec_exp, 1]], ['if', ['!=', d, 0], ['set!', trunc_f, 1]]]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [
                    'if',
                    ['and', ['<', i, slen], ['==', [zext, i64, [load, i8, sp, i]], 46]],
                    [
                        progn,
                        ['set!', i, ['+', i, 1]],
                        [
                            while,
                            ['<', i, slen],
                            [
                                'if',
                                ['and', ['>', sig_cnt, 0], ['<=', sig_cnt, 11], ['<=', ['+', i, 8], slen]],
                                [
                                    'let',
                                    [[v0, i64, ['xor', [load, i64, sp, i], 3472328296227680304]]],
                                    [
                                        'if',
                                        ['==', ['and', ['or', v0, ['+', v0, 434041037028460038]], -1085102592571150096], 0],
                                        [
                                            'let*',
                                            [
                                                [v1, i64, ['and', [shr, ['*', v0, 2561], 8], 71777214294589695]],
                                                [v2, i64, ['and', [shr, ['*', v1, 6553601], 16], 281470681808895]],
                                                [d8, i64, [shr, ['*', v2, 42949672960001], 32]]
                                            ],
                                            ['set!', saw_digit, 1],
                                            ['set!', mant, ['+', ['*', mant, 100000000], d8]],
                                            ['set!', sig_cnt, ['+', sig_cnt, 8]],
                                            ['set!', dec_exp, ['-', dec_exp, 8]],
                                            ['set!', i, ['+', i, 8]],
                                            [continue]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[d, i64, ['-', [zext, i64, [load, i8, sp, i]], 48]]],
                                ['if', ['u>=', d, 10], [break]],
                                ['set!', saw_digit, 1],
                                [
                                    'if',
                                    ['or', ['!=', sig_cnt, 0], ['!=', d, 0]],
                                    [
                                        'if',
                                        ['<', sig_cnt, 19],
                                        [
                                            progn,
                                            ['set!', mant, ['+', ['*', mant, 10], d]],
                                            ['set!', sig_cnt, ['+', sig_cnt, 1]],
                                            ['set!', dec_exp, ['-', dec_exp, 1]]
                                        ],
                                        ['if', ['!=', d, 0], ['set!', trunc_f, 1]]
                                    ],
                                    ['set!', dec_exp, ['-', dec_exp, 1]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['<', i, slen],
                    [
                        'let',
                        [[ce, i64, [zext, i64, [load, i8, sp, i]]]],
                        [
                            'if',
                            ['or', ['==', ce, 101], ['==', ce, 69]],
                            [
                                'let',
                                [[e_neg, i64, 0], [e_val, i64, 0]],
                                ['set!', i, ['+', i, 1]],
                                [
                                    'if',
                                    ['<', i, slen],
                                    [
                                        'let',
                                        [[ce1, i64, [zext, i64, [load, i8, sp, i]]]],
                                        [
                                            'if',
                                            ['==', ce1, 45],
                                            [progn, ['set!', e_neg, 1], ['set!', i, ['+', i, 1]]],
                                            ['if', ['==', ce1, 43], ['set!', i, ['+', i, 1]]]
                                        ]
                                    ]
                                ],
                                [
                                    while,
                                    ['<', i, slen],
                                    [
                                        'let',
                                        [[d, i64, ['-', [zext, i64, [load, i8, sp, i]], 48]]],
                                        ['if', ['u>=', d, 10], [break]],
                                        ['if', ['<=', e_val, 100000000000000], ['set!', e_val, ['+', ['*', e_val, 10], d]]],
                                        ['set!', i, ['+', i, 1]]
                                    ]
                                ],
                                ['if', ['!=', e_neg, 0], ['set!', e_val, ['-', 0, e_val]]],
                                ['set!', dec_exp, ['+', dec_exp, e_val]]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', mant, 0],
                    [
                        'let',
                        [[z_neg, i64, ['if', ['and', ['!=', neg, 0], ['!=', saw_digit, 0]], 1, 0]]],
                        [ret, ['if', ['!=', z_neg, 0], -9223372036854775808, 0], 1]
                    ]
                ],
                [
                    'if',
                    ['and', ['<=', sig_cnt, 15], ['<=', dec_exp, 22], ['>=', dec_exp, -22]],
                    [
                        'let',
                        [[f, f64, ['i64->f64', mant]]],
                        [
                            'if',
                            ['>', dec_exp, 0],
                            [
                                'let',
                                [[p, f64, [loadx, f64, ['i64->ptr', ['val->i64', [data, "rt_d_f64_pow10"]]], dec_exp, 8, 0]]],
                                ['set!', f, [fmul, f, p]]
                            ],
                            [
                                'if',
                                ['<', dec_exp, 0],
                                [
                                    'let',
                                    [
                                        [
                                            p,
                                            f64,
                                            [loadx, f64, ['i64->ptr', ['val->i64', [data, "rt_d_f64_pow10"]]], ['-', 0, dec_exp], 8, 0]
                                        ]
                                    ],
                                    ['set!', f, [fdiv, f, p]]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[fb, i64, ['f64->bits', f]]],
                            ['if', ['!=', neg, 0], ['set!', fb, ['xor', fb, -9223372036854775808]]],
                            [ret, fb, 1]
                        ]
                    ]
                ],
                [
                    'if',
                    ['>', dec_exp, 308],
                    [
                        ret,
                        ['if', ['!=', neg, 0], ['xor', 9218868437227405312, -9223372036854775808], 9218868437227405312],
                        1
                    ]
                ],
                ['if', ['<', dec_exp, -342], [ret, ['if', ['!=', neg, 0], -9223372036854775808, 0], 1]],
                [
                    'let',
                    [[res, i64, [call, "rt_el_core", mant, dec_exp]]],
                    ['if', ['==', res, -1], [ret, 0, 0]],
                    [
                        'if',
                        ['!=', trunc_f, 0],
                        [
                            'let',
                            [[res2, i64, [call, "rt_el_core", ['+', mant, 1], dec_exp]]],
                            ['if', ['!=', res, res2], [ret, 0, 0]]
                        ]
                    ],
                    ['if', ['!=', neg, 0], ['set!', res, ['xor', res, -9223372036854775808]]],
                    [ret, res, 1]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_f64_parse_str",
        [[s, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [[os, i64, ['-', ['val->i64', s], 2]], [slen, i64, [load, i64, ['i64->ptr', os], 8]]],
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1n_sb_charge", ['+', [shr, slen, 4], 1]]],
            [
                'let-mv',
                [[bits, i64], [ok, i64]],
                [call, "rt_f64_parse_fast_raw", ['+', os, 16], slen],
                ['if', ['!=', ok, 0], [tailcall, "rt_f64_box", ['bits->f64', bits]]],
                [tailcall, "rt_f64_parse_exact", s]
            ]
        ]
    ],
    [
        routine,
        "rt_vref_f64s",
        [[s, val], [idx, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[ws, i64, ['val->i64', s]], [wi, i64, ['val->i64', idx]]],
            ['if', ['!=', ['and', wi, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
            ['if', ['!=', ['and', ws, 7], 5], [progn, ['call-void', "rt_err_type"], [ret, [nil]]]],
            [
                'let',
                [[hdr, i64, [load, i64, ['i64->ptr', ['-', ws, 5]], 0]]],
                ['if', ['!=', ['and', hdr, 248], 120], [progn, ['call-void', "rt_err_type"], [ret, [nil]]]],
                [
                    'let*',
                    [[i, i64, [sar, wi, 3]], [n, i64, [shr, ['-', [shr, hdr, 8], 8], 3]]],
                    ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                    ['if', ['or', ['<', i, 0], ['>=', i, n]], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    ['if', ['==', i, 0], [ret, [load, val, ['i64->ptr', ['-', ws, 5]], 8]]],
                    [
                        'let',
                        [[f, f64, [load, f64, ['i64->ptr', ['-', ws, 5]], ['+', 8, ['*', i, 8]]]]],
                        [tailcall, "rt_f64_box", f]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_vref_i64s",
        [[s, val], [idx, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[ws, i64, ['val->i64', s]], [wi, i64, ['val->i64', idx]]],
            ['if', ['!=', ['and', wi, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
            ['if', ['!=', ['and', ws, 7], 5], [progn, ['call-void', "rt_err_type"], [ret, [nil]]]],
            [
                'let',
                [[hdr, i64, [load, i64, ['i64->ptr', ['-', ws, 5]], 0]]],
                ['if', ['!=', ['and', hdr, 248], 152], [progn, ['call-void', "rt_err_type"], [ret, [nil]]]],
                [
                    'let*',
                    [[i, i64, [sar, wi, 3]], [n, i64, [shr, ['-', [shr, hdr, 8], 8], 3]]],
                    ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                    ['if', ['or', ['<', i, 0], ['>=', i, n]], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    ['if', ['==', i, 0], [ret, [load, val, ['i64->ptr', ['-', ws, 5]], 8]]],
                    [
                        'let',
                        [[v, i64, [load, i64, ['i64->ptr', ['-', ws, 5]], ['+', 8, ['*', i, 8]]]]],
                        [tailcall, "rt_i64_to_val", v]
                    ]
                ]
            ]
        ]
    ]
])]).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.


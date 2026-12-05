% [Alien pure view (erlang) | 31 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1n_u64_bytes/3, xa_air_rt_w1n_u64s_bytes/2, xa_air_rt_w1n_ryu_bsp_list/0, xa_air_rt_w1n_ryu_binv_list/0, xa_air_rt_w1n_ryu_csp_list/0, xa_air_rt_w1n_ryu_cinv_list/0, xa_air_rt_w1n_p5_list_loop/3, xa_air_rt_w1n_ryu_hot/5, xa_air_rt_w1n_p5div_list/4, xa_air_rt_w1n_f64_pow10_list/0, xa_air_rt_w1n_pow10_u64_list/0, xa_air_rt_w1n_i100_strs_rev/2, xa_air_rt_w1n_data/0, xa_air_rt_w1n_parse_fixnum_fast_routine/0, xa_air_rt_w1n_scan_dec_exp_routine/0, xa_air_rt_w1n_swar8_binds/2, xa_air_rt_w1n_run_stmt/3, xa_air_rt_w1n_ryu_format_routine/2, xa_air_rt_w1n_ryu_mul_let/0, xa_air_rt_w1n_ryu_emit_routine/1, xa_air_rt_w1n_f64_binop/4, xa_air_rt_w1n_f64_binops/0, xa_air_rt_w1n_store_d8_stmt/4, xa_air_rt_w1n_store_d4_stmt/3, xa_air_rt_w1n_fmt_u64_d8_routine/0, xa_air_rt_w1n_fmt_u64_long_routine/0, xa_air_rt_w1n_fmt_u64_d16_routine/0, xa_air_rt_w1n_fmt_u64_d20_routine/0, xa_air_rt_w1n_fmt_d16_slow_routine/0, xa_air_rt_w1n_fmt_d20_slow_routine/0, xa_air_rt_w1n_routines/0]).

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

%% Multiplicative-inverse divisibility pairs for 5^p, p = 0..23: (inv(5)^p mod 2^64, floor((2^64 - 1) / 5^p)). A u64 v is
%% a multiple of 5^p exactly when (v * inv) mod 2^64 <= the bound, the O(1) form of Ryu's 5^q trailing-zero loops.
xa_air_rt_w1n_p5div_list(P, Inv, P5, Acc) ->
    case (P > 23) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_rt_w1n_p5div_list(
                (P + 1),
                al_mod((Inv * 14757395258967641293), 18446744073709551616),
                (P5 * 5),
                [al_div(18446744073709551615, P5) | al_cons(Inv, Acc)]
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

%% Returns the 20 unsigned 64-bit powers of ten (10^0..10^19) emitted into `rt_d_ryu_pow10_u64`: Ryu digit counts,
%% fraction splits and the floor(log10) of any u64 interval width index it directly.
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
        1000000000000000000,
        10000000000000000000
    ].

%% Builds the raw byte table of 100 pre-allocated 24-byte Alien string heap objects ("0".."99")
%% so rt_b_number_to_string returns static immutable strings with zero nursery allocation for 0..99.
xa_air_rt_w1n_i100_strs_rev(N, Acc) ->
    case (N < 0) of
        true -> Acc;
        false ->
            Two = (N >= 10),
            Q = case al_truthy(Two) of
                true -> al_div(N, 10);
                false -> 0
            end,
            B0 = (case al_truthy(Two) of
    true -> Q;
    false -> N
end + 48),
            B1 = case al_truthy(Two) of
                true -> ((N - (Q * 10)) + 48);
                false -> 0
            end,
            Slen = case al_truthy(Two) of
                true -> 2;
                false -> 1
            end,
            _Th1 = Acc,
            _Th2 = al_cons(0, _Th1),
            _Th3 = al_cons(0, _Th2),
            _Th4 = al_cons(0, _Th3),
            _Th5 = al_cons(0, _Th4),
            _Th6 = al_cons(0, _Th5),
            _Th7 = al_cons(0, _Th6),
            _Th8 = al_cons(B1, _Th7),
            _Th9 = al_cons(B0, _Th8),
            _Th10 = al_cons(0, _Th9),
            _Th11 = al_cons(0, _Th10),
            _Th12 = al_cons(0, _Th11),
            _Th13 = al_cons(0, _Th12),
            _Th14 = al_cons(0, _Th13),
            _Th15 = al_cons(0, _Th14),
            _Th16 = al_cons(0, _Th15),
            _Th17 = al_cons(Slen, _Th16),
            _Th18 = al_cons(0, _Th17),
            _Th19 = al_cons(0, _Th18),
            _Th20 = al_cons(0, _Th19),
            _Th21 = al_cons(0, _Th20),
            _Th22 = al_cons(0, _Th21),
            _Th23 = al_cons(0, _Th22),
            _Th24 = al_cons(24, _Th23),
            _Th25 = al_cons(16, _Th24),
            xa_air_rt_w1n_i100_strs_rev((N - 1), _Th25)
    end.

%% Public export returning Wave 1 Numerics static (data ...) forms: special-float/error strings,
%% cached 0..99 string table, 2-digit decimal pair table, exact f64 powers of 10, and compressed Ryu tables.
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
        [data, "rt_d_w1n_i100_strs", "raw", xa_air_rt_w1n_i100_strs_rev(99, nil)],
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
        [
            data,
            "rt_d_w1n_p5div",
            "raw",
            xa_air_rt_w1n_u64s_bytes(xa_air_rt_w1n_p5div_list(0, 1, 1, nil), nil)
        ],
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
                ['if', ['u>', c, 32], [break]],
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

%% Alien-S let* bindings converting r (< 10^8) into its eight ASCII digits as the i64 `out`, first digit in the low byte,
%% with no table loads: 4+4 digits into 32-bit lanes, 2+2 into 16-bit lanes, then tens/ones bytes plus '0'. Lane
%% products stay below their lane width, so no carry crosses lanes.
xa_air_rt_w1n_swar8_binds(R, Out) ->
    [
        [sw_h, i64, [shr, ['*', R, 109951163], 40]],
        [sw_v, i64, ['or', sw_h, [shl, ['-', R, ['*', sw_h, 10000]], 32]]],
        [sw_t, i64, ['and', [shr, ['*', sw_v, 10486], 20], 545460846719]],
        [sw_w, i64, ['+', [shl, sw_v, 16], ['*', sw_t, -6553599]]],
        [sw_d, i64, ['and', [shr, ['*', sw_w, 103], 10], 4222189076152335]],
        [Out, i64, ['+', ['+', [shl, sw_w, 8], ['*', sw_d, -2559]], 3472328296227680304]]
    ].

%% Alien-S statement writing the k (>= 1) decimal digits of x (x < 10^k, leading zeros kept) so they end just before
%% `end`, right to left, eight SWAR digits per 8-byte store; the leftmost store may put up to seven '0' bytes before
%% the run, so callers write runs right to left and their fixed characters last.
xa_air_rt_w1n_run_stmt(X, K, End) ->
    [
        'let',
        [[rx, i64, X], [rk, i64, K], [re, ptr, End]],
        [
            'if',
            ['==', rk, 1],
            [store, i8, re, -1, [trunc, i8, ['+', rx, 48]]],
            [
                while,
                ['>', rk, 0],
                ['let*' | al_cons([[q, i64, [shr, [umulh, rx, -6067343680855748867], 26]] | al_cons([rr, i64, ['-', rx, ['*', q, 100000000]]], xa_air_rt_w1n_swar8_binds(rr, dw))], [
                    [store, i64, re, -8, dw],
                    ['set!', rx, q],
                    ['set!', re, ['ptr+', re, -8]],
                    ['set!', rk, ['-', rk, 8]]
                ])]
            ]
        ]
    ].

%% Ryu core routine `hdr` for positive finite non-zero f64 bits: picks the 125-bit factor and the trailing-zero facts,
%% forms the three bounds and tail calls rt_w1n_ryu_shorten. hot = t builds rt_ryu_format, a call-free leaf for exponents >= 2 whose factor is
%% in the 64-entry hot tables (anything else tail calls rt_ryu); hot = nil builds the general rt_ryu (subnormals,
%% cold exponents via rt_ryu_ent_mv). O(1) inverse-multiply tests (rt_d_w1n_p5div) replace the 5^q loops.
xa_air_rt_w1n_ryu_format_routine(Hdr, Hot) ->
    (Hdr ++ [
    ['let*' | al_cons((case al_truthy(Hot) of
        true ->
            [
                [ieee_exp, i64, [shr, abs_bits, 52]],
                [ieee_mant, i64, ['and', abs_bits, 4503599627370495]],
                [m2, i64, ['or', ieee_mant, 4503599627370496]],
                [e2, i64, ['-', ieee_exp, 1077]],
                [mm_shift, i64, [select, ['!=', ieee_mant, 0], 1, 0]]
            ];
        false ->
            [
                [ieee_exp, i64, [shr, abs_bits, 52]],
                [ieee_mant, i64, ['and', abs_bits, 4503599627370495]],
                [m2, i64, [select, ['==', ieee_exp, 0], ieee_mant, ['or', ieee_mant, 4503599627370496]]],
                [e2, i64, ['-', [select, ['==', ieee_exp, 0], 1, ieee_exp], 1077]],
                [mm_shift, i64, [select, ['or', ['!=', ieee_mant, 0], ['u<=', ieee_exp, 1]], 1, 0]]
            ]
    end ++ [
        [even, i64, ['xor', ['and', ieee_mant, 1], 1]],
        [mv, i64, [shl, m2, 2]],
        [ix, i64, 0],
        [tbl, i64, 0],
        [jf, i64, ['or', [shl, sign, 8], ['or', [shl, even, 9], [shl, mm_shift, 13]]]]
    ]), (case al_truthy(Hot) of
        true -> [['if', ['u<=', ieee_exp, 1], [tailcall, "rt_ryu", abs_bits, sign, buf]]];
        false -> nil
    end ++ al_cons([
        'if',
        ['>=', e2, 0],
        [
            'let',
            [[q, i64, ['-', [shr, ['*', e2, 78913], 18], [select, ['>', e2, 3], 1, 0]]]],
            ['set!', ix, q],
            ['set!', tbl, ['val->i64', [data, "rt_d_w1n_ryu_hot_inv"]]],
            [
                'set!',
                jf,
                ['or', jf, ['or', ['+', ['-', ['+', [shr, ['*', q, 1217359], 19], q], e2], 61], [shl, q, 16]]]
            ],
            [
                'if',
                ['<=', q, 21],
                [
                    'let*',
                    [
                        [dp, ptr, ['ptr+', ['i64->ptr', ['val->i64', [data, "rt_d_w1n_p5div"]]], [shl, q, 4]]],
                        [inv, i64, [load, i64, dp, 0]],
                        [lim, i64, [load, i64, dp, 8]]
                    ],
                    [
                        'if',
                        ['u<=', ['*', mv, -3689348814741910323], 3689348814741910323],
                        ['if', ['u<=', ['*', mv, inv], lim], ['set!', jf, ['or', jf, 1024]]],
                        [
                            'if',
                            ['!=', even, 0],
                            ['if', ['u<=', ['*', ['-', mv, ['+', 1, mm_shift]], inv], lim], ['set!', jf, ['or', jf, 2048]]],
                            ['if', ['u<=', ['*', ['+', mv, 2], inv], lim], ['set!', jf, ['or', jf, 4096]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            'let*',
            [
                [ae2, i64, ['-', 0, e2]],
                [q, i64, ['-', [shr, ['*', ae2, 732923], 20], [select, ['>', ae2, 1], 1, 0]]],
                [ii, i64, ['-', ae2, q]]
            ],
            ['set!', ix, ii],
            ['set!', tbl, ['val->i64', [data, "rt_d_w1n_ryu_hot_pos"]]],
            [
                'set!',
                jf,
                ['or', jf, ['or', ['+', ['-', q, [shr, ['*', ii, 1217359], 19]], 60], [shl, ['+', q, e2], 16]]]
            ],
            [
                'if',
                ['<=', q, 1],
                ['set!', jf, ['or', jf, [select, ['!=', even, 0], 3072, 5120]]],
                [
                    'if',
                    ['<', q, 63],
                    ['if', ['==', ['and', mv, ['-', [shl, 1, q], 1]], 0], ['set!', jf, ['or', jf, 1024]]]
                ]
            ]
        ]
    ], case al_truthy(Hot) of
        true ->
            [
                ['if', ['u>=', ix, 64], [tailcall, "rt_ryu", abs_bits, sign, buf]],
                [
                    'let*',
                    [
                        [ep, ptr, ['ptr+', ['i64->ptr', tbl], [shl, ix, 4]]],
                        [elo, i64, [load, i64, ep, 0]],
                        [ehi, i64, [load, i64, ep, 8]]
                    ],
                    xa_air_rt_w1n_ryu_mul_let()
                ]
            ];
        false ->
            [
                [
                    'let-mv',
                    [[elo, i64], [ehi, i64]],
                    [call, "rt_ryu_ent_mv", ix, [select, ['>=', e2, 0], 1, 0]],
                    xa_air_rt_w1n_ryu_mul_let()
                ]
            ]
    end)))]
]).

%% Ryu bounds once the 125-bit factor E = (elo, ehi) is known: one 64x128-bit multiply each gives vr = floor(mv*E /
%% 2^(64+jj)), vp (from mv + 2, minus vp_adj) and vm (from mv - 1 - mm_shift). jf packs jj (bits 0..5), sign (8),
%% even (9), vr_tz (10), vm_tz (11), vp_adj (12), mm_shift (13) and the decimal exponent (bits 16.., signed).
xa_air_rt_w1n_ryu_mul_let() ->
    [
        'let*',
        [
            [jj, i64, ['and', jf, 63]],
            [sh, i64, ['-', 64, jj]],
            [rl, i64, ['*', mv, ehi]],
            [rh, i64, [umulh, mv, ehi]],
            [rm, i64, ['+', rl, [umulh, mv, elo]]],
            [vr, i64, ['or', [shr, rm, jj], [shl, ['+', rh, [select, ['u<', rm, rl], 1, 0]], sh]]],
            [mp, i64, ['+', mv, 2]],
            [pl, i64, ['*', mp, ehi]],
            [ph, i64, [umulh, mp, ehi]],
            [pm, i64, ['+', pl, [umulh, mp, elo]]],
            [
                vp,
                i64,
                [
                    '-',
                    ['or', [shr, pm, jj], [shl, ['+', ph, [select, ['u<', pm, pl], 1, 0]], sh]],
                    ['and', [shr, jf, 12], 1]
                ]
            ],
            [mn, i64, ['-', mv, ['+', 1, ['and', [shr, jf, 13], 1]]]],
            [nl, i64, ['*', mn, ehi]],
            [nh, i64, [umulh, mn, ehi]],
            [nm, i64, ['+', nl, [umulh, mn, elo]]]
        ],
        [
            tailcall,
            "rt_w1n_ryu_shorten",
            vr,
            vp,
            ['or', [shr, nm, jj], [shl, ['+', nh, [select, ['u<', nm, nl], 1, 0]], sh]],
            jf,
            buf
        ]
    ].

%% rt_ryu_emit_digits (`hdr`): lay out Ryu digits vr (< 10^17) with decimal exponent e10_tot as positional text for
%% exponents -4..14 and d.ddde+-X otherwise (a leading '-' when sign = 1), returning the length. Each layout writes
%% its digit runs right to left (one division splits off a fraction) and its fixed characters last; it needs 32
%% bytes at buf and 7 scratch bytes before it.
xa_air_rt_w1n_ryu_emit_routine(Hdr) ->
    (Hdr ++ [
    [
        'let*',
        [
            [p10, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_ryu_pow10_u64"]]]],
            [t0, i64, [shr, ['*', ['-', 64, [clz, vr]], 1233], 12]],
            [olen, i64, ['+', t0, [select, ['u>=', vr, [loadx, i64, p10, t0, 8, 0]], 1, 0]]],
            [exp, i64, ['-', ['+', e10_tot, olen], 1]],
            [p, ptr, ['ptr+', buf, sign]]
        ],
        [
            'if',
            ['u<', exp, 15],
            [
                'let',
                [[int_d, i64, ['+', exp, 1]]],
                [
                    'if',
                    ['u<=', olen, int_d],
                    [
                        progn,
                        [store, i64, p, olen, 3472328296227680304],
                        [store, i64, p, ['+', olen, 8], 3472328296227680304],
                        [store, i16, p, int_d, [trunc, i16, 12334]],
                        xa_air_rt_w1n_run_stmt(vr, olen, ['ptr+', p, olen]),
                        ['if', ['!=', sign, 0], [store, i8, buf, 0, [trunc, i8, 45]]],
                        [ret, ['+', ['+', sign, int_d], 2]]
                    ]
                ],
                [
                    'let*',
                    [[pf, i64, [loadx, i64, p10, ['-', olen, int_d], 8, 0]], [ip, i64, [udiv, vr, pf]]],
                    xa_air_rt_w1n_run_stmt(['-', vr, ['*', ip, pf]], ['-', olen, int_d], ['ptr+', p, ['+', olen, 1]]),
                    xa_air_rt_w1n_run_stmt(ip, int_d, ['ptr+', p, int_d]),
                    [store, i8, p, int_d, [trunc, i8, 46]],
                    ['if', ['!=', sign, 0], [store, i8, buf, 0, [trunc, i8, 45]]],
                    [ret, ['+', ['+', sign, olen], 1]]
                ]
            ]
        ],
        [
            'if',
            ['u<', ['+', exp, 4], 4],
            [
                progn,
                [store, i64, p, 0, 3472328296227680304],
                xa_air_rt_w1n_run_stmt(vr, olen, ['ptr+', p, ['-', ['+', olen, 1], exp]]),
                [store, i16, p, 0, [trunc, i16, 11824]],
                ['if', ['!=', sign, 0], [store, i8, buf, 0, [trunc, i8, 45]]],
                [ret, ['-', ['+', ['+', sign, olen], 1], exp]]
            ]
        ],
        [
            'let*',
            [
                [kk, i64, [select, ['==', olen, 1], 2, olen]],
                [xx, i64, [select, ['==', olen, 1], ['*', vr, 10], vr]],
                [pf, i64, [loadx, i64, p10, ['-', kk, 1], 8, 0]],
                [ip, i64, [udiv, xx, pf]],
                [aexp, i64, [select, ['<', exp, 0], ['-', 0, exp], exp]],
                [ew, i64, ['or', 101, [shl, [select, ['<', exp, 0], 45, 43], 8]]],
                [el, i64, 3]
            ],
            [
                'if',
                ['u<', aexp, 10],
                ['set!', ew, ['or', ew, [shl, ['+', aexp, 48], 16]]],
                [
                    'if',
                    ['u<', aexp, 100],
                    [
                        'let',
                        [[true, i64, [shr, ['*', aexp, 103], 10]]],
                        [
                            'set!',
                            ew,
                            ['or', ew, ['or', [shl, ['+', true, 48], 16], [shl, ['+', ['-', aexp, ['*', true, 10]], 48], 24]]]
                        ],
                        ['set!', el, 4]
                    ],
                    [
                        'let*',
                        [
                            [h, i64, [shr, ['*', aexp, 5243], 19]],
                            [r, i64, ['-', aexp, ['*', h, 100]]],
                            [true, i64, [shr, ['*', r, 103], 10]]
                        ],
                        [
                            'set!',
                            ew,
                            [
                                'or',
                                ew,
                                [
                                    'or',
                                    [shl, ['+', h, 48], 16],
                                    ['or', [shl, ['+', true, 48], 24], [shl, ['+', ['-', r, ['*', true, 10]], 48], 32]]
                                ]
                            ]
                        ],
                        ['set!', el, 5]
                    ]
                ]
            ],
            [store, i64, p, ['+', kk, 1], ew],
            xa_air_rt_w1n_run_stmt(['-', xx, ['*', ip, pf]], ['-', kk, 1], ['ptr+', p, ['+', kk, 1]]),
            [store, i16, p, 0, [trunc, i16, ['or', ['+', ip, 48], 11776]]],
            ['if', ['!=', sign, 0], [store, i8, buf, 0, [trunc, i8, 45]]],
            [ret, ['+', ['+', ['+', sign, kk], 1], el]]
        ]
    ]
]).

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

%% Alien-S statement writing the 8 decimal digits of r (< 10^8) directly to `dst` via four 2-byte table copies
%% (using 32-bit imul 109951163 >> 40 and 5243 >> 19; zero zext/and/shift packing, zero umulh, zero spills).
xa_air_rt_w1n_store_d8_stmt(R, TblI, Dst, Off) ->
    [
        'let*',
        [
            [d8_a, i64, [shr, ['*', R, 109951163], 40]],
            [d8_b, i64, ['-', R, ['*', d8_a, 10000]]],
            [d8_ah, i64, [shr, ['*', d8_a, 5243], 19]],
            [d8_al, i64, ['-', d8_a, ['*', d8_ah, 100]]]
        ],
        [store, i16, Dst, Off, [load, i16, ['i64->ptr', ['+', TblI, [shl, d8_ah, 1]]], 0]],
        [store, i16, Dst, (Off + 2), [load, i16, ['i64->ptr', ['+', TblI, [shl, d8_al, 1]]], 0]],
        [
            'let*',
            [[d8_bh, i64, [shr, ['*', d8_b, 5243], 19]], [d8_bl, i64, ['-', d8_b, ['*', d8_bh, 100]]]],
            [store, i16, Dst, (Off + 4), [load, i16, ['i64->ptr', ['+', TblI, [shl, d8_bh, 1]]], 0]],
            [store, i16, Dst, (Off + 6), [load, i16, ['i64->ptr', ['+', TblI, [shl, d8_bl, 1]]], 0]]
        ]
    ].

%% Alien-S statement writing the 1..4 decimal digits of x (1 <= x < 10000) directly to `dst` via i8/i16 table stores.
xa_air_rt_w1n_store_d4_stmt(X, TblI, Dst) ->
    [
        'if',
        ['u<', X, 100],
        [
            'if',
            ['u<', X, 10],
            [store, i8, Dst, 0, [trunc, i8, ['+', X, 48]]],
            [store, i16, Dst, 0, [load, i16, ['i64->ptr', ['+', TblI, [shl, X, 1]]], 0]]
        ],
        [
            'let*',
            [[d4_h, i64, [shr, ['*', X, 5243], 19]], [d4_l, i64, ['-', X, ['*', d4_h, 100]]]],
            [
                'if',
                ['u<', d4_h, 10],
                [
                    progn,
                    [store, i8, Dst, 0, [trunc, i8, ['+', d4_h, 48]]],
                    [store, i16, Dst, 1, [load, i16, ['i64->ptr', ['+', TblI, [shl, d4_l, 1]]], 0]]
                ],
                [
                    progn,
                    [store, i16, Dst, 0, [load, i16, ['i64->ptr', ['+', TblI, [shl, d4_h, 1]]], 0]],
                    [store, i16, Dst, 2, [load, i16, ['i64->ptr', ['+', TblI, [shl, d4_l, 1]]], 0]]
                ]
            ]
        ]
    ].

%% Frameless 5..8 digit integer formatter (positive and negative) using 32-bit imul (109951163 >> 40) + direct
%% rt_d_digits100 loads straight into the nursery with zero stack scratch, zero umulh, and zero spills.
xa_air_rt_w1n_fmt_u64_d8_routine() ->
    [
        routine,
        "rt_w1n_fmt_u64_d8",
        [[u, i64], [neg, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [
                [tbl_i, i64, ['+', ['val->i64', [data, "rt_d_digits100"]], 14]],
                [q, i64, [shr, ['*', u, 109951163], 40]],
                [r, i64, ['-', u, ['*', q, 10000]]],
                [rhi, i64, [shr, ['*', r, 5243], 19]],
                [rlo, i64, ['-', r, ['*', rhi, 100]]],
                [
                    lo4,
                    i64,
                    [
                        'or',
                        [zext, i64, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, rhi, 1]]], 0]],
                        [shl, [zext, i64, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, rlo, 1]]], 0]], 16]
                    ]
                ],
                [digits, i64, 0],
                [dlen, i64, 0]
            ],
            [
                'if',
                ['u<', q, 100],
                [
                    'if',
                    ['u<', q, 10],
                    [progn, ['set!', digits, ['or', ['+', q, 48], [shl, lo4, 8]]], ['set!', dlen, 5]],
                    [
                        progn,
                        [
                            'set!',
                            digits,
                            ['or', [zext, i64, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, q, 1]]], 0]], [shl, lo4, 16]]
                        ],
                        ['set!', dlen, 6]
                    ]
                ],
                [
                    'let*',
                    [
                        [qhi, i64, [shr, ['*', q, 5243], 19]],
                        [qlo, i64, ['-', q, ['*', qhi, 100]]],
                        [ql2, i64, [zext, i64, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, qlo, 1]]], 0]]]
                    ],
                    [
                        'if',
                        ['u<', qhi, 10],
                        [
                            progn,
                            ['set!', digits, ['or', ['or', ['+', qhi, 48], [shl, ql2, 8]], [shl, lo4, 24]]],
                            ['set!', dlen, 7]
                        ],
                        [
                            progn,
                            [
                                'set!',
                                digits,
                                [
                                    'or',
                                    ['or', [zext, i64, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, qhi, 1]]], 0]], [shl, ql2, 16]],
                                    [shl, lo4, 32]
                                ]
                            ],
                            ['set!', dlen, 8]
                        ]
                    ]
                ]
            ],
            [
                'if',
                ['and', ['==', dlen, 8], ['!=', neg, 0]],
                [
                    'let*',
                    [[hp, i64, ['hp-get']], ['end', i64, ['+', hp, 32]]],
                    [
                        'if',
                        ['or', ['u<', 'end', hp], ['u>', 'end', ['hl-get']]],
                        [tailcall, "rt_w1n_fmt_neg8_slow", digits]
                    ],
                    ['hp-set', 'end'],
                    [
                        'let',
                        [[p, ptr, ['i64->ptr', hp]]],
                        [store, i64, p, 0, 8208],
                        [store, i64, p, 8, 9],
                        [store, i64, p, 24, 0],
                        [store, i8, p, 16, [trunc, i8, 45]],
                        [store, i64, p, 17, digits],
                        [ret, ['i64->val', ['or', hp, 2]]]
                    ]
                ]
            ],
            [
                'let',
                [[out_d, i64, digits], [slen, i64, dlen]],
                [
                    'if',
                    ['!=', neg, 0],
                    [progn, ['set!', out_d, ['or', [shl, out_d, 8], 45]], ['set!', slen, ['+', slen, 1]]]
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
                                [tailcall, "rt_w1n_fmt_short_slow", out_d, 8]
                            ],
                            ['hp-set', 'end'],
                            [
                                'let',
                                [[p, ptr, ['i64->ptr', hp]]],
                                [store, i64, p, 0, 8208],
                                [store, i64, p, 8, 8],
                                [store, i64, p, 16, out_d],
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
                                [tailcall, "rt_w1n_fmt_short_slow", out_d, slen]
                            ],
                            ['hp-set', 'end'],
                            [
                                'let',
                                [[p, ptr, ['i64->ptr', hp]]],
                                [store, i64, p, 0, 6160],
                                [store, i64, p, 8, slen],
                                [store, i64, p, 16, out_d],
                                [ret, ['i64->val', ['or', hp, 2]]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Frameless 9..12 digit integer formatter (u in 10^8..10^12-1): tot_len is always 9..13 so totb is always 32 B
%% (header 8208). Writes q1 (1..4 digits) and r0 (8 digits) directly into the nursery with zero frame and zero spills;
%% values >= 10^12 tail-call rt_w1n_fmt_u64_d16 (13..16 digits) or rt_w1n_fmt_u64_d20 (17..20 digits).
xa_air_rt_w1n_fmt_u64_long_routine() ->
    [
        routine,
        "rt_w1n_fmt_u64_long",
        [[u, i64], [neg, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [[q1, i64, [shr, [umulh, u, -6067343680855748867], 26]], [r0, i64, ['-', u, ['*', q1, 100000000]]]],
            [
                'if',
                ['u>=', q1, 10000],
                [
                    'if',
                    ['u<', q1, 100000000],
                    [tailcall, "rt_w1n_fmt_u64_d16", q1, r0, neg],
                    [tailcall, "rt_w1n_fmt_u64_d20", q1, r0, neg]
                ]
            ],
            [
                'let*',
                [
                    [
                        hi_len,
                        i64,
                        ['if', ['u<', q1, 100], [select, ['u<', q1, 10], 1, 2], [select, ['u<', q1, 1000], 3, 4]]
                    ],
                    [tot_len, i64, ['+', ['+', hi_len, 8], neg]],
                    [hp, i64, ['hp-get']],
                    ['end', i64, ['+', hp, 32]]
                ],
                [
                    'if',
                    ['or', ['u<', 'end', hp], ['u>', 'end', ['hl-get']]],
                    [tailcall, "rt_w1n_fmt_d16_slow", q1, r0, hi_len, neg]
                ],
                ['hp-set', 'end'],
                [
                    'let*',
                    [
                        [p, ptr, ['i64->ptr', hp]],
                        [p0, ptr, ['ptr+', p, ['+', 16, neg]]],
                        [dst, ptr, ['ptr+', p0, hi_len]],
                        [tbl_i, i64, ['+', ['val->i64', [data, "rt_d_digits100"]], 14]]
                    ],
                    [store, i64, p, 0, 8208],
                    [store, i64, p, 8, tot_len],
                    [store, i64, p, 24, 0],
                    ['if', ['!=', neg, 0], [store, i8, p, 16, [trunc, i8, 45]]],
                    xa_air_rt_w1n_store_d4_stmt(q1, tbl_i, p0),
                    xa_air_rt_w1n_store_d8_stmt(r0, tbl_i, dst, 0),
                    [ret, ['i64->val', ['or', hp, 2]]]
                ]
            ]
        ]
    ].

%% Frameless 13..16 digit integer formatter (q1 in 10^4..10^8-1, r0 = u mod 10^8): splits q1 via 32-bit imul
%% (109951163 >> 40) and writes qa (1..4 digits), qb (4 digits), and r0 (8 digits) straight into the nursery (0 spills).
xa_air_rt_w1n_fmt_u64_d16_routine() ->
    [
        routine,
        "rt_w1n_fmt_u64_d16",
        [[q1, i64], [r0, i64], [neg, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [
                [qa, i64, [shr, ['*', q1, 109951163], 40]],
                [qb, i64, ['-', q1, ['*', qa, 10000]]],
                [
                    qal,
                    i64,
                    ['if', ['u<', qa, 100], [select, ['u<', qa, 10], 1, 2], [select, ['u<', qa, 1000], 3, 4]]
                ],
                [tot_len, i64, ['+', ['+', qal, 12], neg]],
                [totb, i64, [select, ['u<=', tot_len, 15], 32, 40]],
                [hp, i64, ['hp-get']],
                ['end', i64, ['+', hp, totb]]
            ],
            [
                'if',
                ['or', ['u<', 'end', hp], ['u>', 'end', ['hl-get']]],
                [tailcall, "rt_w1n_fmt_d16_slow", q1, r0, ['+', qal, 4], neg]
            ],
            ['hp-set', 'end'],
            [
                'let*',
                [
                    [p, ptr, ['i64->ptr', hp]],
                    [p0, ptr, ['ptr+', p, ['+', 16, neg]]],
                    [pb, ptr, ['ptr+', p0, qal]],
                    [tbl_i, i64, ['+', ['val->i64', [data, "rt_d_digits100"]], 14]]
                ],
                [store, i64, p, 0, ['or', [shl, totb, 8], 16]],
                [store, i64, p, 8, tot_len],
                [store, i64, p, ['-', totb, 8], 0],
                ['if', ['!=', neg, 0], [store, i8, p, 16, [trunc, i8, 45]]],
                xa_air_rt_w1n_store_d4_stmt(qa, tbl_i, p0),
                [
                    'let*',
                    [[qbh, i64, [shr, ['*', qb, 5243], 19]], [qbl, i64, ['-', qb, ['*', qbh, 100]]]],
                    [store, i16, pb, 0, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, qbh, 1]]], 0]],
                    [store, i16, pb, 2, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, qbl, 1]]], 0]]
                ],
                xa_air_rt_w1n_store_d8_stmt(r0, tbl_i, pb, 4),
                [ret, ['i64->val', ['or', hp, 2]]]
            ]
        ]
    ].

%% Frameless 17..20 digit integer formatter (q1 = u / 10^8 >= 10^8, r0 = u mod 10^8): computes tlen from q2 early,
%% bumps 40-byte nursery string (header 10256), and writes top, r1, r0 directly via i8/i16 table copies (0 spills).
xa_air_rt_w1n_fmt_u64_d20_routine() ->
    [
        routine,
        "rt_w1n_fmt_u64_d20",
        [[q1, i64], [r0, i64], [neg, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [
                [q2, i64, [shr, [umulh, q1, -6067343680855748867], 26]],
                [r1, i64, ['-', q1, ['*', q2, 100000000]]],
                [
                    tlen,
                    i64,
                    ['if', ['u<', q2, 100], [select, ['u<', q2, 10], 1, 2], [select, ['u<', q2, 1000], 3, 4]]
                ],
                [tot_len, i64, ['+', ['+', tlen, 16], neg]],
                [hp, i64, ['hp-get']],
                ['end', i64, ['+', hp, 40]]
            ],
            [
                'if',
                ['or', ['u<', 'end', hp], ['u>', 'end', ['hl-get']]],
                [tailcall, "rt_w1n_fmt_d20_slow", q2, r1, r0, tlen, neg]
            ],
            ['hp-set', 'end'],
            [
                'let*',
                [[p, ptr, ['i64->ptr', hp]], [p0, ptr, ['ptr+', p, ['+', 16, neg]]], [dst, ptr, ['ptr+', p0, tlen]]],
                [store, i64, p, 0, 10256],
                [store, i64, p, 8, tot_len],
                [store, i64, p, 32, 0],
                ['if', ['!=', neg, 0], [store, i8, p, 16, [trunc, i8, 45]]],
                [
                    'let',
                    [[tbl_i, i64, ['+', ['val->i64', [data, "rt_d_digits100"]], 14]]],
                    xa_air_rt_w1n_store_d4_stmt(q2, tbl_i, p0),
                    xa_air_rt_w1n_store_d8_stmt(r1, tbl_i, dst, 0),
                    xa_air_rt_w1n_store_d8_stmt(r0, tbl_i, dst, 8)
                ],
                [ret, ['i64->val', ['or', hp, 2]]]
            ]
        ]
    ].

%% Nursery-full fallback for 9..16 digit integers: allocates via rt_str_alloc then writes q1 and r0 via table copies.
xa_air_rt_w1n_fmt_d16_slow_routine() ->
    [
        routine,
        "rt_w1n_fmt_d16_slow",
        [[q1, i64], [r0, i64], [hi_len, i64], [neg, i64]],
        '->',
        [val],
        [
            'let*',
            [
                [tot_len, i64, ['+', ['+', hi_len, 8], neg]],
                [s, val, [call, "rt_str_alloc", tot_len]],
                [p, ptr, ['i64->ptr', ['-', ['val->i64', s], 2]]],
                [p0, ptr, ['ptr+', p, ['+', 16, neg]]],
                [tbl_i, i64, ['+', ['val->i64', [data, "rt_d_digits100"]], 14]]
            ],
            ['if', ['!=', neg, 0], [store, i8, p, 16, [trunc, i8, 45]]],
            [
                'if',
                ['u<', q1, 10000],
                xa_air_rt_w1n_store_d4_stmt(q1, tbl_i, p0),
                [
                    'let*',
                    [
                        [qa, i64, [shr, ['*', q1, 109951163], 40]],
                        [qb, i64, ['-', q1, ['*', qa, 10000]]],
                        [qbh, i64, [shr, ['*', qb, 5243], 19]],
                        [qbl, i64, ['-', qb, ['*', qbh, 100]]],
                        [pb, ptr, ['ptr+', p0, ['-', hi_len, 4]]]
                    ],
                    xa_air_rt_w1n_store_d4_stmt(qa, tbl_i, p0),
                    [store, i16, pb, 0, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, qbh, 1]]], 0]],
                    [store, i16, pb, 2, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, qbl, 1]]], 0]]
                ]
            ],
            xa_air_rt_w1n_store_d8_stmt(r0, tbl_i, ['ptr+', p0, hi_len], 0),
            [ret, s]
        ]
    ].

%% Nursery-full fallback for 17..20 digit integers: allocates via rt_str_alloc then writes q2, r1, r0 via table copies.
xa_air_rt_w1n_fmt_d20_slow_routine() ->
    [
        routine,
        "rt_w1n_fmt_d20_slow",
        [[q2, i64], [r1, i64], [r0, i64], [tlen, i64], [neg, i64]],
        '->',
        [val],
        [
            'let*',
            [
                [tot_len, i64, ['+', ['+', tlen, 16], neg]],
                [s, val, [call, "rt_str_alloc", tot_len]],
                [p, ptr, ['i64->ptr', ['-', ['val->i64', s], 2]]],
                [p0, ptr, ['ptr+', p, ['+', 16, neg]]],
                [dst, ptr, ['ptr+', p0, tlen]],
                [tbl_i, i64, ['+', ['val->i64', [data, "rt_d_digits100"]], 14]]
            ],
            ['if', ['!=', neg, 0], [store, i8, p, 16, [trunc, i8, 45]]],
            xa_air_rt_w1n_store_d4_stmt(q2, tbl_i, p0),
            xa_air_rt_w1n_store_d8_stmt(r1, tbl_i, dst, 0),
            xa_air_rt_w1n_store_d8_stmt(r0, tbl_i, dst, 8),
            [ret, s]
        ]
    ].

%% Public export returning Wave 1 Numerics Alien-S v2 routines: arbitrary-precision BigInt ops,
%% fixnum/f64 arithmetic, Ryu shortest-decimal f64->str, and Eisel-Lemire/exact str->f64 parsing.
xa_air_rt_w1n_routines() ->
    (xa_air_rt_w1n_f64_binops() ++ [xa_air_rt_w1n_fmt_u64_d8_routine() | [xa_air_rt_w1n_fmt_u64_long_routine() | [xa_air_rt_w1n_fmt_u64_d16_routine() | [xa_air_rt_w1n_fmt_u64_d20_routine() | [xa_air_rt_w1n_fmt_d16_slow_routine() | [xa_air_rt_w1n_fmt_d20_slow_routine() | [xa_air_rt_w1n_parse_fixnum_fast_routine() | [xa_air_rt_w1n_scan_dec_exp_routine() | [xa_air_rt_w1n_ryu_format_routine(
    [
        routine,
        "rt_ryu_format",
        [[abs_bits, i64], [sign, i64], [buf, ptr]],
        '->',
        [i64],
        [attrs, noguard]
    ],
    true
) | [xa_air_rt_w1n_ryu_format_routine(
    [routine, "rt_ryu", [[abs_bits, i64], [sign, i64], [buf, ptr]], '->', [i64], [attrs, noguard]],
    nil
) | al_cons(xa_air_rt_w1n_ryu_emit_routine(
    [
        routine,
        "rt_ryu_emit_digits",
        [[vr, i64], [e10_tot, i64], [sign, i64], [buf, ptr]],
        '->',
        [i64],
        [attrs, noguard]
    ]
), [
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
        "rt_w1n_alloc_big_raw",
        [[nlimbs, i64], [sign, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'if',
            ['or', ['u<=', nlimbs, 4], ['u>', nlimbs, 134217720], ['==', ['tc-load', sandbox], 2]],
            [tailcall, "rt_alloc_big", nlimbs, sign]
        ],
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
                    [store, i64, pp, ['-', totb, 8], 0],
                    [ret, ['i64->val', ['or', p, 6]]]
                ]
            ],
            [tailcall, "rt_w1n_alloc_big_raw_slow", totb, nlimbs, sign]
        ]
    ],
    [
        routine,
        "rt_w1n_alloc_big_raw_slow",
        [[totb, i64], [nlimbs, i64], [sign, i64]],
        '->',
        [val],
        [
            'let*',
            [[p, i64, [call, "rt_alloc", totb]], [pp, ptr, ['i64->ptr', p]]],
            [store, i64, pp, 0, ['or', [shl, totb, 8], 48]],
            [store, i64, pp, 8, sign],
            [store, i64, pp, 16, nlimbs],
            [store, i64, pp, ['-', totb, 8], 0],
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
                    [out, val, [call, "rt_w1n_alloc_big_raw", ['+', n, 1], sign]],
                    [la, ptr, ['i64->ptr', ['+', ['val->i64', a], 18]]],
                    [lb, ptr, ['i64->ptr', ['+', ['val->i64', b], 18]]],
                    [lo, ptr, ['i64->ptr', ['+', ['val->i64', out], 18]]],
                    [i, i64, 0],
                    [carry, i64, 0]
                ],
                [
                    'let',
                    [[kp, i64, [shr, k, 1]], [j, i64, 0]],
                    [
                        while,
                        ['u<', j, kp],
                        [
                            'let*',
                            [
                                [x, i64, [loadx, i64, la, j, 8, 0]],
                                [y, i64, [loadx, i64, lb, j, 8, 0]],
                                [true, i64, ['+', ['+', x, y], carry]]
                            ],
                            [storex, i64, lo, j, 8, 0, true],
                            ['set!', carry, [shr, ['or', ['and', x, y], ['and', ['or', x, y], ['xor', true, -1]]], 63]],
                            ['set!', j, ['+', j, 1]]
                        ]
                    ],
                    ['set!', i, [shl, kp, 1]]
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
                        'let',
                        [
                            [rp, ptr, ['ptr+', rest, [shl, i, 2]]],
                            [op, ptr, ['ptr+', lo, [shl, i, 2]]],
                            [rn, i64, [shr, ['-', n, i], 1]],
                            [j, i64, 0]
                        ],
                        [
                            while,
                            ['u<', j, rn],
                            [
                                'let*',
                                [[x, i64, [loadx, i64, rp, j, 8, 0]], [true, i64, ['+', x, carry]]],
                                [storex, i64, op, j, 8, 0, true],
                                ['set!', carry, [shr, ['and', x, ['xor', true, -1]], 63]],
                                ['set!', j, ['+', j, 1]]
                            ]
                        ],
                        ['set!', i, ['+', i, [shl, rn, 1]]]
                    ],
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
                    [out, val, [call, "rt_w1n_alloc_big_raw", na, sign]],
                    [nb, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', b], 6]], 16]],
                    [la, ptr, ['i64->ptr', ['+', ['val->i64', a], 18]]],
                    [lb, ptr, ['i64->ptr', ['+', ['val->i64', b], 18]]],
                    [lo, ptr, ['i64->ptr', ['+', ['val->i64', out], 18]]],
                    [i, i64, 0],
                    [borrow, i64, 0]
                ],
                [
                    'let',
                    [[kp, i64, [shr, nb, 1]], [j, i64, 0]],
                    [
                        while,
                        ['u<', j, kp],
                        [
                            'let*',
                            [
                                [x, i64, [loadx, i64, la, j, 8, 0]],
                                [y, i64, [loadx, i64, lb, j, 8, 0]],
                                [true, i64, ['-', ['-', x, y], borrow]]
                            ],
                            [storex, i64, lo, j, 8, 0, true],
                            [
                                'set!',
                                borrow,
                                [shr, ['or', ['and', ['xor', x, -1], y], ['and', ['xor', ['xor', x, y], -1], true]], 63]
                            ],
                            ['set!', j, ['+', j, 1]]
                        ]
                    ],
                    ['set!', i, [shl, kp, 1]]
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
                    'let',
                    [
                        [rp, ptr, ['ptr+', la, [shl, i, 2]]],
                        [op, ptr, ['ptr+', lo, [shl, i, 2]]],
                        [rn, i64, [shr, ['-', na, i], 1]],
                        [j, i64, 0]
                    ],
                    [
                        while,
                        ['u<', j, rn],
                        [
                            'let*',
                            [[x, i64, [loadx, i64, rp, j, 8, 0]], [true, i64, ['-', x, borrow]]],
                            [storex, i64, op, j, 8, 0, true],
                            ['set!', borrow, [shr, ['and', ['xor', x, -1], true], 63]],
                            ['set!', j, ['+', j, 1]]
                        ]
                    ],
                    ['set!', i, ['+', i, [shl, rn, 1]]]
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
        [
            'if',
            [
                'and',
                ['==', ['and', ['or', ['val->i64', a], ['val->i64', b]], 7], 0],
                ['!=', ['tc-load', sandbox], 2]
            ],
            [tailcall, "rt_i64_to_val", ['+', [sar, ['val->i64', a], 3], [sar, ['val->i64', b], 3]]]
        ],
        [tailcall, "rt_w1n_add_gen", a, b]
    ],
    [
        routine,
        "rt_w1n_add_gen",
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
        [
            'if',
            [
                'and',
                ['==', ['and', ['or', ['val->i64', a], ['val->i64', b]], 7], 0],
                ['!=', ['tc-load', sandbox], 2]
            ],
            [tailcall, "rt_i64_to_val", ['-', [sar, ['val->i64', a], 3], [sar, ['val->i64', b], 3]]]
        ],
        [tailcall, "rt_w1n_sub_gen", a, b]
    ],
    [
        routine,
        "rt_w1n_sub_gen",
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
        [
            'if',
            ['!=', ['tc-load', sandbox], 2],
            [
                'let*',
                [
                    [wa, i64, ['val->i64', a]],
                    [wb, i64, ['val->i64', b]],
                    [ta, i64, ['and', wa, 7]],
                    [tb, i64, ['and', wb, 7]]
                ],
                ['if', ['==', ['or', ta, tb], 0], [tailcall, "rt_w1n_mul_fix", [sar, wa, 3], [sar, wb, 3]]],
                ['if', ['and', ['==', ta, 6], ['==', tb, 0]], [tailcall, "rt_w1n_mul_big_fix", a, [sar, wb, 3]]],
                ['if', ['and', ['==', ta, 0], ['==', tb, 6]], [tailcall, "rt_w1n_mul_big_fix", b, [sar, wa, 3]]],
                [
                    'if',
                    ['and', ['==', ta, 6], ['==', tb, 6]],
                    [
                        'let',
                        [
                            [na, i64, [load, i64, ['i64->ptr', ['-', wa, 6]], 16]],
                            [nb, i64, [load, i64, ['i64->ptr', ['-', wb, 6]], 16]]
                        ],
                        [
                            'if',
                            ['and', ['u<=', na, 4], ['u<=', nb, 4], ['or', ['u>', na, 2], ['u>', nb, 2]]],
                            [tailcall, "rt_w1n_mul_big_small", a, b, na, nb]
                        ],
                        [
                            'if',
                            ['and', ['or', ['u>', na, 2], ['u>', nb, 2]], ['u<=', ['+', na, nb], 134217700]],
                            [tailcall, "rt_w1n_mul_big64", a, b]
                        ]
                    ]
                ]
            ]
        ],
        [tailcall, "rt_w1n_mul_gen", a, b]
    ],
    [
        routine,
        "rt_w1n_mul_gen",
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
        "rt_w1n_mul_fix",
        [[x, i64], [y, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [
                [sign, i64, [select, ['<', ['xor', x, y], 0], -1, 1]],
                [ux, i64, [select, ['<', x, 0], ['-', 0, x], x]],
                [uy, i64, [select, ['<', y, 0], ['-', 0, y], y]],
                [lo, i64, ['*', ux, uy]],
                [hi, i64, [umulh, ux, uy]]
            ],
            ['if', ['==', hi, 0], [tailcall, "rt_w1n_signed_u64", lo, sign]],
            [
                'let*',
                [
                    [nl, i64, [select, ['u<', hi, 4294967296], 3, 4]],
                    [out, val, [call, "rt_alloc_big", nl, sign]],
                    [po, ptr, ['i64->ptr', ['-', ['val->i64', out], 6]]]
                ],
                [store, i64, po, 24, lo],
                ['if', ['==', nl, 3], [store, i32, po, 32, [trunc, i32, hi]], [store, i64, po, 32, hi]],
                [ret, out]
            ]
        ]
    ],
    [
        routine,
        "rt_w1n_mul_big_fix",
        [[a, val], [y, i64]],
        '->',
        [val],
        ['if', ['==', y, 0], [ret, ['i64->val', 0]]],
        [
            'let*',
            [
                [oa, ptr, ['i64->ptr', ['-', ['val->i64', a], 6]]],
                [na, i64, [load, i64, oa, 16]],
                [sa, i64, [load, i64, oa, 8]],
                [u, i64, [select, ['<', y, 0], ['-', 0, y], y]],
                [np, i64, [shr, na, 1]],
                [out, val, [call, "rt_w1n_alloc_big_raw", ['+', na, 3], [select, ['<', y, 0], ['-', 0, sa], sa]]],
                [la, ptr, ['i64->ptr', ['+', ['val->i64', a], 18]]],
                [lo, ptr, ['i64->ptr', ['+', ['val->i64', out], 18]]],
                [j, i64, 0],
                [carry, i64, 0]
            ],
            [
                while,
                ['u<', j, np],
                [
                    'let*',
                    [
                        [x, i64, [loadx, i64, la, j, 8, 0]],
                        [pl, i64, ['*', x, u]],
                        [ph, i64, [umulh, x, u]],
                        [true, i64, ['+', pl, carry]]
                    ],
                    [storex, i64, lo, j, 8, 0, true],
                    ['set!', carry, ['+', ph, [select, ['u<', true, pl], 1, 0]]],
                    ['set!', j, ['+', j, 1]]
                ]
            ],
            [
                'if',
                ['==', ['and', na, 1], 0],
                [progn, [storex, i64, lo, np, 8, 0, carry], [storex, i32, lo, ['+', na, 2], 4, 0, [trunc, i32, 0]]],
                [
                    'let*',
                    [
                        [x, i64, [zext, i64, [loadx, i32, la, ['-', na, 1], 4, 0]]],
                        [pl, i64, ['*', x, u]],
                        [ph, i64, [umulh, x, u]],
                        [true, i64, ['+', pl, carry]]
                    ],
                    [storex, i64, lo, np, 8, 0, true],
                    [storex, i64, lo, ['+', na, 1], 4, 0, ['+', ph, [select, ['u<', true, pl], 1, 0]]]
                ]
            ],
            [tailcall, "rt_big_norm", out]
        ]
    ],
    [
        routine,
        "rt_w1n_mul_big_small",
        [[a, val], [b, val], [na, i64], [nb, i64]],
        '->',
        [val],
        [
            'let*',
            [
                [nw, i64, [shr, ['+', ['+', na, nb], 1], 1]],
                [
                    out,
                    val,
                    [
                        call,
                        "rt_w1n_alloc_big_raw",
                        [shl, nw, 1],
                        [
                            '*',
                            [load, i64, ['i64->ptr', ['-', ['val->i64', a], 6]], 8],
                            [load, i64, ['i64->ptr', ['-', ['val->i64', b], 6]], 8]
                        ]
                    ]
                ],
                [la, ptr, ['i64->ptr', ['+', ['val->i64', a], 18]]],
                [lb, ptr, ['i64->ptr', ['+', ['val->i64', b], 18]]],
                [lo, ptr, ['i64->ptr', ['+', ['val->i64', out], 18]]],
                [x0, i64, 0],
                [x1, i64, 0],
                [y0, i64, 0],
                [y1, i64, 0]
            ],
            [
                'if',
                ['==', na, 1],
                ['set!', x0, [zext, i64, [load, i32, la, 0]]],
                ['set!', x0, [load, i64, la, 0]]
            ],
            ['if', ['==', na, 3], ['set!', x1, [zext, i64, [load, i32, la, 8]]]],
            ['if', ['==', na, 4], ['set!', x1, [load, i64, la, 8]]],
            [
                'if',
                ['==', nb, 1],
                ['set!', y0, [zext, i64, [load, i32, lb, 0]]],
                ['set!', y0, [load, i64, lb, 0]]
            ],
            ['if', ['==', nb, 3], ['set!', y1, [zext, i64, [load, i32, lb, 8]]]],
            ['if', ['==', nb, 4], ['set!', y1, [load, i64, lb, 8]]],
            [
                'let*',
                [
                    [p00l, i64, ['*', x0, y0]],
                    [p00h, i64, [umulh, x0, y0]],
                    [p01l, i64, ['*', x0, y1]],
                    [p01h, i64, [umulh, x0, y1]],
                    [p10l, i64, ['*', x1, y0]],
                    [p10h, i64, [umulh, x1, y0]],
                    [p11l, i64, ['*', x1, y1]],
                    [p11h, i64, [umulh, x1, y1]],
                    [t1, i64, ['+', p00h, p01l]],
                    [r1, i64, ['+', t1, p10l]],
                    [c1, i64, ['+', [select, ['u<', t1, p00h], 1, 0], [select, ['u<', r1, t1], 1, 0]]],
                    [t2, i64, ['+', p01h, p10h]],
                    [t3, i64, ['+', t2, c1]],
                    [r2, i64, ['+', t3, p11l]],
                    [
                        r3,
                        i64,
                        [
                            '+',
                            p11h,
                            [
                                '+',
                                [select, ['u<', t2, p01h], 1, 0],
                                ['+', [select, ['u<', t3, t2], 1, 0], [select, ['u<', r2, t3], 1, 0]]
                            ]
                        ]
                    ]
                ],
                [store, i64, lo, 0, p00l],
                [store, i64, lo, 8, r1],
                ['if', ['u>', nw, 2], [store, i64, lo, 16, r2]],
                ['if', ['u>', nw, 3], [store, i64, lo, 24, r3]],
                [tailcall, "rt_big_norm", out]
            ]
        ]
    ],
    [
        routine,
        "rt_w1n_mul_big64",
        [[a, val], [b, val]],
        '->',
        [val],
        [
            'let*',
            [
                [oa, ptr, ['i64->ptr', ['-', ['val->i64', a], 6]]],
                [ob, ptr, ['i64->ptr', ['-', ['val->i64', b], 6]]],
                [na, i64, [load, i64, oa, 16]],
                [nb, i64, [load, i64, ob, 16]],
                [pa_n, i64, [shr, ['+', na, 1], 1]],
                [pb_n, i64, [shr, ['+', nb, 1], 1]],
                [bf, i64, [shr, nb, 1]],
                [
                    out,
                    val,
                    [call, "rt_alloc_big", [shl, ['+', pa_n, pb_n], 1], ['*', [load, i64, oa, 8], [load, i64, ob, 8]]]
                ],
                [la, ptr, ['i64->ptr', ['+', ['val->i64', a], 18]]],
                [lb, ptr, ['i64->ptr', ['+', ['val->i64', b], 18]]],
                [lo, ptr, ['i64->ptr', ['+', ['val->i64', out], 18]]],
                [i, i64, 0]
            ],
            [
                while,
                ['u<', i, pa_n],
                [
                    'let*',
                    [
                        [
                            x,
                            i64,
                            [
                                select,
                                ['and', ['==', ['+', i, 1], pa_n], ['!=', ['and', na, 1], 0]],
                                [zext, i64, [loadx, i32, la, ['-', na, 1], 4, 0]],
                                [loadx, i64, la, i, 8, 0]
                            ]
                        ],
                        [row, ptr, ['ptr+', lo, [shl, i, 3]]],
                        [j, i64, 0],
                        [carry, i64, 0]
                    ],
                    [
                        while,
                        ['u<', j, bf],
                        [
                            'let*',
                            [
                                [y, i64, [loadx, i64, lb, j, 8, 0]],
                                [pl, i64, ['*', x, y]],
                                [ph, i64, [umulh, x, y]],
                                [s1, i64, ['+', pl, [loadx, i64, row, j, 8, 0]]],
                                [s2, i64, ['+', s1, carry]]
                            ],
                            [storex, i64, row, j, 8, 0, s2],
                            ['set!', carry, ['+', ph, ['+', [select, ['u<', s1, pl], 1, 0], [select, ['u<', s2, s1], 1, 0]]]],
                            ['set!', j, ['+', j, 1]]
                        ]
                    ],
                    [
                        'if',
                        ['!=', ['and', nb, 1], 0],
                        [
                            'let*',
                            [
                                [y, i64, [zext, i64, [loadx, i32, lb, ['-', nb, 1], 4, 0]]],
                                [pl, i64, ['*', x, y]],
                                [ph, i64, [umulh, x, y]],
                                [s1, i64, ['+', pl, [loadx, i64, row, j, 8, 0]]],
                                [s2, i64, ['+', s1, carry]]
                            ],
                            [storex, i64, row, j, 8, 0, s2],
                            ['set!', carry, ['+', ph, ['+', [select, ['u<', s1, pl], 1, 0], [select, ['u<', s2, s1], 1, 0]]]],
                            ['set!', j, ['+', j, 1]]
                        ]
                    ],
                    [storex, i64, row, j, 8, 0, carry],
                    ['set!', i, ['+', i, 1]]
                ]
            ],
            [tailcall, "rt_big_norm", out]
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
        [
            'if',
            ['==', ['val->i64', b], 0],
            [
                'let',
                [[ta, i64, ['and', ['val->i64', a], 7]]],
                [
                    'if',
                    ['and', ['!=', ta, 0], ['!=', ta, 6]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                ['call-void', "rt_div_zero"],
                [ret, [nil]]
            ]
        ],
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
                                                        'let',
                                                        [[pn, i64, [shr, nb, 1]], [pj, i64, 0]],
                                                        [
                                                            while,
                                                            ['u<', pj, pn],
                                                            [
                                                                'let*',
                                                                [
                                                                    [vw, i64, [loadx, i64, lv, pj, 8, 0]],
                                                                    [pl, i64, ['*', qhat, vw]],
                                                                    [ph, i64, [umulh, qhat, vw]],
                                                                    [plo, i64, ['+', pl, mcarry]],
                                                                    [uw, i64, [loadx, i64, luj, pj, 8, 0]],
                                                                    [dw, i64, ['-', ['-', uw, plo], sborrow]]
                                                                ],
                                                                ['set!', mcarry, ['+', ph, [select, ['u<', plo, pl], 1, 0]]],
                                                                [
                                                                    'set!',
                                                                    sborrow,
                                                                    [shr, ['or', ['and', ['xor', uw, -1], plo], ['and', ['xor', ['xor', uw, plo], -1], dw]], 63]
                                                                ],
                                                                [storex, i64, luj, pj, 8, 0, dw],
                                                                ['set!', pj, ['+', pj, 1]]
                                                            ]
                                                        ],
                                                        ['set!', mi, [shl, pn, 1]]
                                                    ],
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
            [
                'if',
                [
                    'and',
                    ['==', ['and', wa, 7], 6],
                    ['==', ['and', wb, 7], 0],
                    ['!=', wb, 0],
                    ['!=', ['tc-load', sandbox], 2]
                ],
                [tailcall, "rt_w1n_div_big_fixnum", a, b]
            ]
        ],
        [tailcall, "rt_divmod_big", a, b, 0]
    ],
    [
        routine,
        "rt_w1n_div_big_fixnum",
        [[a, val], [b, val]],
        '->',
        [val],
        [
            'let*',
            [
                [divisor, i64, [sar, ['val->i64', b], 3]],
                [d, i64, [select, ['<', divisor, 0], ['-', 0, divisor], divisor]]
            ],
            ['if', ['u>', d, 4294967295], [tailcall, "rt_divmod_big", a, b, 0]],
            [
                'let*',
                [
                    [na, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', a], 6]], 16]],
                    [
                        neg,
                        i64,
                        [select, ['<', ['xor', [load, i64, ['i64->ptr', ['-', ['val->i64', a], 6]], 8], divisor], 0], 1, 0]
                    ],
                    [out, val, [call, "rt_w1n_alloc_big_raw", na, [select, ['!=', neg, 0], -1, 1]]],
                    [la, ptr, ['i64->ptr', ['+', ['val->i64', a], 18]]],
                    [lq, ptr, ['i64->ptr', ['+', ['val->i64', out], 18]]],
                    ['rem', i64, 0],
                    [k, i64, na]
                ],
                [
                    while,
                    ['>', k, 0],
                    ['set!', k, ['-', k, 1]],
                    [
                        'let*',
                        [
                            [cur, i64, ['or', [shl, 'rem', 32], [zext, i64, [loadx, i32, la, k, 4, 0]]]],
                            [q, i64, [udiv, cur, d]]
                        ],
                        ['set!', 'rem', ['-', cur, ['*', q, d]]],
                        [storex, i32, lq, k, 4, 0, [trunc, i32, q]]
                    ]
                ],
                [
                    'if',
                    ['and', ['!=', neg, 0], ['!=', 'rem', 0]],
                    [
                        'let',
                        [[i, i64, 0]],
                        [
                            while,
                            ['u<', i, na],
                            [
                                'let',
                                [[v, i64, ['+', [zext, i64, [loadx, i32, lq, i, 4, 0]], 1]]],
                                [storex, i32, lq, i, 4, 0, [trunc, i32, v]],
                                ['if', ['u<', v, 4294967296], [break]],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ]
                    ]
                ],
                [tailcall, "rt_big_norm", out]
            ]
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
        "rt_w1n_lt_slow",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        ['let', [[c, i64, [call, "rt_cmp", a, b]]], [ret, ['if', ['==', c, -1], [true], [nil]]]]
    ],
    [
        routine,
        "rt_b_lt",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            ['if', ['==', ['and', ['or', wa, wb], 7], 0], [ret, ['if', ['<', wa, wb], [true], [nil]]]],
            [tailcall, "rt_w1n_lt_slow", a, b]
        ]
    ],
    [
        routine,
        "rt_w1n_gt_slow",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        ['let', [[c, i64, [call, "rt_cmp", a, b]]], [ret, ['if', ['==', c, 1], [true], [nil]]]]
    ],
    [
        routine,
        "rt_b_gt",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            ['if', ['==', ['and', ['or', wa, wb], 7], 0], [ret, ['if', ['>', wa, wb], [true], [nil]]]],
            [tailcall, "rt_w1n_gt_slow", a, b]
        ]
    ],
    [
        routine,
        "rt_w1n_le_slow",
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
        "rt_b_le",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            ['if', ['==', ['and', ['or', wa, wb], 7], 0], [ret, ['if', ['<=', wa, wb], [true], [nil]]]],
            [tailcall, "rt_w1n_le_slow", a, b]
        ]
    ],
    [
        routine,
        "rt_w1n_ge_slow",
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
        "rt_b_ge",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            ['if', ['==', ['and', ['or', wa, wb], 7], 0], [ret, ['if', ['>=', wa, wb], [true], [nil]]]],
            [tailcall, "rt_w1n_ge_slow", a, b]
        ]
    ],
    [
        routine,
        "rt_w1n_num_eq_slow",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        ['let', [[c, i64, [call, "rt_cmp", a, b]]], [ret, ['if', ['==', c, 0], [true], [nil]]]]
    ],
    [
        routine,
        "rt_b_num_eq",
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            ['if', ['==', ['and', ['or', wa, wb], 7], 0], [ret, ['if', ['==', wa, wb], [true], [nil]]]],
            [tailcall, "rt_w1n_num_eq_slow", a, b]
        ]
    ],
    [
        routine,
        "rt_w1n_div_zero_val",
        nil,
        '->',
        [val],
        [attrs, noguard, noreturn],
        ['call-void', "rt_div_zero"],
        [ret, [nil]]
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
            ['if', ['!=', ['and', ['or', wa, wb], 7], 0], [tailcall, "rt_w1n_fmt_bad"]],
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
            ['if', ['!=', ['and', ['or', wa, wb], 7], 0], [tailcall, "rt_w1n_fmt_bad"]],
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
            ['if', ['!=', ['and', ['or', wa, wb], 7], 0], [tailcall, "rt_w1n_fmt_bad"]],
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
            ['if', ['!=', ['and', ['or', wa, wb], 7], 0], [tailcall, "rt_w1n_fmt_bad"]],
            ['if', ['==', wb, 0], [tailcall, "rt_w1n_div_zero_val"]],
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
            ['if', ['!=', ['and', ['or', wa, wb], 7], 0], [tailcall, "rt_w1n_fmt_bad"]],
            ['if', ['==', wb, 0], [tailcall, "rt_w1n_div_zero_val"]],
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
            ['if', ['!=', ['and', ['or', wa, wb], 7], 0], [tailcall, "rt_w1n_fmt_bad"]],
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
            ['if', ['!=', ['and', ['or', wa, wb], 7], 0], [tailcall, "rt_w1n_fmt_bad"]],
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
            ['if', ['!=', ['and', ['or', wa, wb], 7], 0], [tailcall, "rt_w1n_fmt_bad"]],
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
            ['if', ['!=', ['and', ['or', wa, wb], 7], 0], [tailcall, "rt_w1n_fmt_bad"]],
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
            ['if', ['!=', ['and', ['or', wa, wb], 7], 0], [tailcall, "rt_w1n_fmt_bad"]],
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
                        ['u<=', w, 792],
                        [
                            'let',
                            [[tbl, i64, ['val->i64', [data, "rt_d_w1n_i100_strs"]]]],
                            [ret, ['i64->val', ['or', ['+', tbl, ['*', w, 3]], 2]]]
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
                ['u<', u, 100000000],
                [tailcall, "rt_w1n_fmt_u64_d8", u, neg],
                [tailcall, "rt_w1n_fmt_u64_long", u, neg]
            ]
        ],
        [
            'if',
            ['u<', u, 10],
            [
                'let*',
                [
                    [d1, i64, ['+', u, 48]],
                    [d_out, i64, [select, ['!=', neg, 0], ['or', [shl, d1, 8], 45], d1]],
                    [l_out, i64, ['+', 1, neg]],
                    [hp, i64, ['hp-get']],
                    ['end', i64, ['+', hp, 24]]
                ],
                [
                    'if',
                    ['or', ['u<', 'end', hp], ['u>', 'end', ['hl-get']]],
                    [tailcall, "rt_w1n_fmt_short_slow", d_out, l_out]
                ],
                ['hp-set', 'end'],
                [
                    'let',
                    [[p, ptr, ['i64->ptr', hp]]],
                    [store, i64, p, 0, 6160],
                    [store, i64, p, 8, l_out],
                    [store, i64, p, 16, d_out],
                    [ret, ['i64->val', ['or', hp, 2]]]
                ]
            ]
        ],
        [
            'let',
            [[tbl_i, i64, ['+', ['val->i64', [data, "rt_d_digits100"]], 14]], [digits, i64, 0], [len, i64, 0]],
            [
                'if',
                ['u<', u, 100],
                [
                    progn,
                    ['set!', digits, [zext, i64, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, u, 1]]], 0]]],
                    ['set!', len, 2]
                ],
                [
                    'let*',
                    [
                        [q, i64, [shr, ['*', u, 5243], 19]],
                        [r, i64, ['-', u, ['*', q, 100]]],
                        [lo, i64, [zext, i64, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, r, 1]]], 0]]]
                    ],
                    [
                        'if',
                        ['u<', q, 10],
                        [progn, ['set!', digits, ['or', ['+', q, 48], [shl, lo, 8]]], ['set!', len, 3]],
                        [
                            progn,
                            [
                                'set!',
                                digits,
                                ['or', [zext, i64, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, q, 1]]], 0]], [shl, lo, 16]]
                            ],
                            ['set!', len, 4]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [d_out, i64, [select, ['!=', neg, 0], ['or', [shl, digits, 8], 45], digits]],
                    [l_out, i64, ['+', len, neg]],
                    [hp, i64, ['hp-get']],
                    ['end', i64, ['+', hp, 24]]
                ],
                [
                    'if',
                    ['or', ['u<', 'end', hp], ['u>', 'end', ['hl-get']]],
                    [tailcall, "rt_w1n_fmt_short_slow", d_out, l_out]
                ],
                ['hp-set', 'end'],
                [
                    'let',
                    [[p, ptr, ['i64->ptr', hp]]],
                    [store, i64, p, 0, 6160],
                    [store, i64, p, 8, l_out],
                    [store, i64, p, 16, d_out],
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
        "rt_w1n_fmt_neg8_slow",
        [[digits, i64]],
        '->',
        [val],
        [
            'let*',
            [[s, val, [call, "rt_str_alloc", 9]], [p, ptr, ['i64->ptr', ['-', ['val->i64', s], 2]]]],
            [store, i8, p, 16, [trunc, i8, 45]],
            [store, i64, p, 17, digits],
            [ret, s]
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
        [attrs, noguard],
        [
            'let',
            [[ws, i64, ['val->i64', s]]],
            ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
            [
                'let*',
                [[os0, i64, ['-', ws, 2]], [slen, i64, [load, i64, ['i64->ptr', os0], 8]]],
                [
                    'if',
                    ['!=', ['tc-load', sandbox], 2],
                    [
                        progn,
                        ['if', ['<=', slen, 0], [ret, ['i64->val', 0]]],
                        [
                            'let*',
                            [
                                [sp0, ptr, ['i64->ptr', ['+', os0, 16]]],
                                [c0, i64, [zext, i64, [load, i8, sp0, 0]]],
                                [neg, i64, 0],
                                [i0, i64, 0]
                            ],
                            [
                                'if',
                                ['==', c0, 45],
                                [progn, ['if', ['==', slen, 1], [ret, ['i64->val', 0]]], ['set!', neg, 1], ['set!', i0, 1]]
                            ],
                            [
                                'if',
                                ['or', ['!=', neg, 0], ['u<=', ['-', c0, 48], 9]],
                                [
                                    'let',
                                    [[rem0, i64, ['-', slen, i0]]],
                                    ['if', ['>', rem0, 67108864], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                                    [
                                        'let*',
                                        [
                                            [n18, i64, [select, ['u<', rem0, 18], rem0, 18]],
                                            [lim, i64, ['+', i0, n18]],
                                            [p, i64, i0],
                                            [acc, i64, 0]
                                        ],
                                        [
                                            while,
                                            ['u<=', ['+', p, 8], lim],
                                            [
                                                'let',
                                                [[v0, i64, ['xor', [load, i64, sp0, p], 3472328296227680304]]],
                                                ['if', ['!=', ['and', ['or', v0, ['+', v0, 434041037028460038]], -1085102592571150096], 0], [break]],
                                                ['set!', v0, ['and', [shr, ['*', v0, 2561], 8], 71777214294589695]],
                                                ['set!', v0, ['and', [shr, ['*', v0, 6553601], 16], 281470681808895]],
                                                ['set!', acc, ['+', ['*', acc, 100000000], [shr, ['*', v0, 42949672960001], 32]]],
                                                ['set!', p, ['+', p, 8]]
                                            ]
                                        ],
                                        [
                                            while,
                                            ['u<', p, lim],
                                            [
                                                'let',
                                                [[d, i64, ['-', [zext, i64, [load, i8, sp0, p]], 48]]],
                                                ['if', ['u>', d, 9], [break]],
                                                ['set!', acc, ['+', ['*', acc, 10], d]],
                                                ['set!', p, ['+', p, 1]]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['or', ['u<=', rem0, 18], ['u<', p, lim], ['u>', ['-', [zext, i64, [load, i8, sp0, p]], 48], 9]],
                                            [ret, ['i64->val', [shl, [select, ['!=', neg, 0], ['-', 0, acc], acc], 3]]]
                                        ],
                                        [
                                            'let',
                                            [[e, i64, p]],
                                            [
                                                while,
                                                ['<=', ['+', e, 8], slen],
                                                [
                                                    'let',
                                                    [[v0, i64, ['xor', [load, i64, sp0, e], 3472328296227680304]]],
                                                    ['if', ['!=', ['and', ['or', v0, ['+', v0, 434041037028460038]], -1085102592571150096], 0], [break]],
                                                    ['set!', e, ['+', e, 8]]
                                                ]
                                            ],
                                            [
                                                while,
                                                ['and', ['<', e, slen], ['u<=', ['-', [zext, i64, [load, i8, sp0, e]], 48], 9]],
                                                ['set!', e, ['+', e, 1]]
                                            ],
                                            [tailcall, "rt_w1n_s2n_big", s, i0, e, neg]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['call-void', "rt_w1n_s2n_ws_fuel", ['+', os0, 16], slen]
                ],
                [
                    'let',
                    [[fast, i64, [call, "rt_w1n_parse_fixnum_fast", ['+', os0, 16], slen]]],
                    ['if', ['==', ['and', fast, 7], 0], [ret, ['i64->val', fast]]],
                    [
                        'let*',
                        [[i, i64, [shr, fast, 2]], [neg, i64, ['and', [shr, fast, 1], 1]], ['rem', i64, ['-', slen, i]]],
                        ['if', ['>', 'rem', 67108864], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                        [
                            'if',
                            ['and', ['>', 'rem', 18], ['!=', ['tc-load', sandbox], 2]],
                            [
                                'let',
                                [[sp, ptr, ['i64->ptr', ['+', os0, 16]]], [e, i64, i]],
                                [
                                    while,
                                    ['<=', ['+', e, 8], slen],
                                    [
                                        'let',
                                        [[v0, i64, ['xor', [load, i64, sp, e], 3472328296227680304]]],
                                        ['if', ['!=', ['and', ['or', v0, ['+', v0, 434041037028460038]], -1085102592571150096], 0], [break]],
                                        ['set!', e, ['+', e, 8]]
                                    ]
                                ],
                                [
                                    while,
                                    ['and', ['<', e, slen], ['u<=', ['-', [zext, i64, [load, i8, sp, e]], 48], 9]],
                                    ['set!', e, ['+', e, 1]]
                                ],
                                ['if', ['>', ['-', e, i], 18], [tailcall, "rt_w1n_s2n_big", s, i, e, neg]]
                            ]
                        ],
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
        ]
    ],
    [
        routine,
        "rt_w1n_s2n_big",
        [[s, val], [i0_in, i64], [e, i64], [neg, i64]],
        '->',
        [val],
        [
            'let',
            [[sp0, ptr, ['i64->ptr', ['+', ['-', ['val->i64', s], 2], 16]]], [i0, i64, i0_in]],
            [
                while,
                ['and', ['<', i0, e], ['==', [zext, i64, [load, i8, sp0, i0]], 48]],
                ['set!', i0, ['+', i0, 1]]
            ],
            ['if', ['>=', i0, e], [ret, ['i64->val', 0]]],
            [
                'let',
                [[d, i64, ['-', e, i0]]],
                [
                    'if',
                    ['u<=', d, 20],
                    [
                        'let*',
                        [[n18, i64, [select, ['u<', d, 18], d, 18]], [lim, i64, ['+', i0, n18]], [p, i64, i0], [u, i64, 0]],
                        [
                            while,
                            ['<=', ['+', p, 8], lim],
                            [
                                'let*',
                                [
                                    [v0, i64, ['xor', [load, i64, sp0, p], 3472328296227680304]],
                                    [v1, i64, ['and', [shr, ['*', v0, 2561], 8], 71777214294589695]],
                                    [v2, i64, ['and', [shr, ['*', v1, 6553601], 16], 281470681808895]]
                                ],
                                ['set!', u, ['+', ['*', u, 100000000], [shr, ['*', v2, 42949672960001], 32]]],
                                ['set!', p, ['+', p, 8]]
                            ]
                        ],
                        [
                            while,
                            ['<', p, lim],
                            ['set!', u, ['+', ['*', u, 10], ['-', [zext, i64, [load, i8, sp0, p]], 48]]],
                            ['set!', p, ['+', p, 1]]
                        ],
                        ['if', ['u<=', d, 18], [ret, ['i64->val', [shl, [select, ['!=', neg, 0], ['-', 0, u], u], 3]]]],
                        ['set!', u, ['+', ['*', u, 10], ['-', [zext, i64, [load, i8, sp0, p]], 48]]],
                        [
                            'let',
                            [[sign, i64, [select, ['!=', neg, 0], -1, 1]]],
                            ['if', ['==', d, 19], [tailcall, "rt_w1n_signed_u64", u, sign]],
                            [
                                'let',
                                [[d19, i64, ['-', [zext, i64, [load, i8, sp0, ['+', p, 1]]], 48]]],
                                [
                                    'if',
                                    ['or', ['u<', u, 1844674407370955161], ['and', ['==', u, 1844674407370955161], ['u<=', d19, 5]]],
                                    [tailcall, "rt_w1n_signed_u64", ['+', ['*', u, 10], d19], sign]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [np, i64, ['+', [shr, ['*', d, 1701], 15], 3]],
                        [out, val, [call, "rt_alloc_big", [shl, np, 1], [select, ['!=', neg, 0], -1, 1]]],
                        [pow10, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_ryu_pow10_u64"]]]],
                        [cur_p, i64, 0],
                        [i, i64, i0],
                        [k, i64, ['-', d, ['*', 18, [udiv, ['-', d, 1], 18]]]]
                    ],
                    [
                        while,
                        ['<', i, e],
                        [
                            'let*',
                            [
                                [sp, ptr, ['i64->ptr', ['+', ['-', ['val->i64', s], 2], 16]]],
                                [lp, ptr, ['i64->ptr', ['+', ['val->i64', out], 18]]],
                                [cend, i64, ['+', i, k]],
                                [chunk, i64, 0]
                            ],
                            [
                                while,
                                ['<=', ['+', i, 8], cend],
                                [
                                    'let*',
                                    [
                                        [v0, i64, ['xor', [load, i64, sp, i], 3472328296227680304]],
                                        [v1, i64, ['and', [shr, ['*', v0, 2561], 8], 71777214294589695]],
                                        [v2, i64, ['and', [shr, ['*', v1, 6553601], 16], 281470681808895]]
                                    ],
                                    ['set!', chunk, ['+', ['*', chunk, 100000000], [shr, ['*', v2, 42949672960001], 32]]],
                                    ['set!', i, ['+', i, 8]]
                                ]
                            ],
                            [
                                while,
                                ['<', i, cend],
                                ['set!', chunk, ['+', ['*', chunk, 10], ['-', [zext, i64, [load, i8, sp, i]], 48]]],
                                ['set!', i, ['+', i, 1]]
                            ],
                            [
                                'let',
                                [[m, i64, [loadx, i64, pow10, k, 8, 0]], [j, i64, 0], [carry, i64, chunk]],
                                [
                                    while,
                                    ['u<', j, cur_p],
                                    [
                                        'let*',
                                        [
                                            [x, i64, [loadx, i64, lp, j, 8, 0]],
                                            [pl, i64, ['*', x, m]],
                                            [ph, i64, [umulh, x, m]],
                                            [true, i64, ['+', pl, carry]]
                                        ],
                                        [storex, i64, lp, j, 8, 0, true],
                                        ['set!', carry, ['+', ph, [select, ['u<', true, pl], 1, 0]]],
                                        ['set!', j, ['+', j, 1]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['!=', carry, 0],
                                    [progn, [storex, i64, lp, cur_p, 8, 0, carry], ['set!', cur_p, ['+', cur_p, 1]]]
                                ]
                            ],
                            ['set!', k, 18]
                        ]
                    ],
                    [tailcall, "rt_big_norm", out]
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
            ['if', ['!=', ['and', w, 7], 6], [progn, ['call-void', "rt_err_not_num"], [ret, ['bits->f64', 0]]]],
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
        "rt_w1n_ryu_shorten",
        [[vr, i64], [vp, i64], [vm, i64], [jf, i64], [buf, ptr]],
        '->',
        [i64],
        [attrs, noguard],
        ['if', ['!=', ['and', jf, 3072], 0], [tailcall, "rt_ryu_shorten_slow", vr, vp, vm, jf, buf]],
        [
            'let',
            [
                [qvp0, i64, [shr, [umulh, vp, -3689348814741910323], 3]],
                [qvm0, i64, [shr, [umulh, vm, -3689348814741910323], 3]]
            ],
            [
                'if',
                ['u<=', qvp0, qvm0],
                [
                    tailcall,
                    "rt_ryu_emit_digits",
                    ['+', vr, [select, ['==', vr, vm], 1, 0]],
                    [sar, jf, 16],
                    ['and', [shr, jf, 8], 1],
                    buf
                ]
            ],
            [
                'let',
                [
                    [qvp1, i64, [shr, [umulh, qvp0, -3689348814741910323], 3]],
                    [qvm1, i64, [shr, [umulh, qvm0, -3689348814741910323], 3]]
                ],
                [
                    'if',
                    ['u<=', qvp1, qvm1],
                    [
                        'let*',
                        [
                            [qvr0, i64, [shr, [umulh, vr, -3689348814741910323], 3]],
                            [ru0, i64, [select, ['u>=', ['-', vr, ['*', qvr0, 10]], 5], 1, 0]]
                        ],
                        [
                            tailcall,
                            "rt_ryu_emit_digits",
                            ['+', qvr0, [select, ['==', qvr0, qvm0], 1, ru0]],
                            ['+', [sar, jf, 16], 1],
                            ['and', [shr, jf, 8], 1],
                            buf
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [qvr0, i64, [shr, [umulh, vr, -3689348814741910323], 3]],
                        [qvp2, i64, [shr, [umulh, qvp1, -3689348814741910323], 3]],
                        [qvm2, i64, [shr, [umulh, qvm1, -3689348814741910323], 3]]
                    ],
                    [
                        'if',
                        ['u<=', qvp2, qvm2],
                        [
                            'let*',
                            [
                                [qvr1, i64, [shr, [umulh, qvr0, -3689348814741910323], 3]],
                                [ru1, i64, [select, ['u>=', ['-', qvr0, ['*', qvr1, 10]], 5], 1, 0]]
                            ],
                            [
                                tailcall,
                                "rt_ryu_emit_digits",
                                ['+', qvr1, [select, ['==', qvr1, qvm1], 1, ru1]],
                                ['+', [sar, jf, 16], 2],
                                ['and', [shr, jf, 8], 1],
                                buf
                            ]
                        ]
                    ],
                    [
                        tailcall,
                        "rt_w1n_ryu_shorten_long",
                        [shr, [umulh, qvr0, -3689348814741910323], 3],
                        qvp1,
                        qvm1,
                        ['+', jf, 131072],
                        buf
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1n_ryu_shorten_long",
        [[vr_in, i64], [vp_in, i64], [vm_in, i64], [jf_in, i64], [buf, ptr]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let',
            [[vr, i64, vr_in], [vp, i64, vp_in], [vm, i64, vm_in], [jf, i64, jf_in], [round_up, i64, 0]],
            [
                while,
                ['==', 1, 1],
                [
                    'let',
                    [
                        [qvp, i64, [shr, [umulh, vp, -6067343680855748867], 26]],
                        [qvm, i64, [shr, [umulh, vm, -6067343680855748867], 26]]
                    ],
                    ['if', ['u<=', qvp, qvm], [break]],
                    [
                        'let',
                        [[qvr, i64, [shr, [umulh, vr, -6067343680855748867], 26]]],
                        ['set!', round_up, [select, ['u>=', ['-', vr, ['*', qvr, 100000000]], 50000000], 1, 0]],
                        ['set!', vr, qvr],
                        ['set!', vp, qvp],
                        ['set!', vm, qvm],
                        ['set!', jf, ['+', jf, 524288]]
                    ]
                ]
            ],
            [
                'let',
                [
                    [qvp, i64, [shr, [umulh, vp, 3777893186295716171], 11]],
                    [qvm, i64, [shr, [umulh, vm, 3777893186295716171], 11]]
                ],
                [
                    'if',
                    ['u>', qvp, qvm],
                    [
                        'let',
                        [[qvr, i64, [shr, [umulh, vr, 3777893186295716171], 11]]],
                        ['set!', round_up, [select, ['u>=', ['-', vr, ['*', qvr, 10000]], 5000], 1, 0]],
                        ['set!', vr, qvr],
                        ['set!', vp, qvp],
                        ['set!', vm, qvm],
                        ['set!', jf, ['+', jf, 262144]]
                    ]
                ]
            ],
            [
                'let',
                [
                    [qvp, i64, [shr, [umulh, [shr, vp, 2], 2951479051793528259], 2]],
                    [qvm, i64, [shr, [umulh, [shr, vm, 2], 2951479051793528259], 2]]
                ],
                [
                    'if',
                    ['u>', qvp, qvm],
                    [
                        'let',
                        [[qvr, i64, [shr, [umulh, [shr, vr, 2], 2951479051793528259], 2]]],
                        ['set!', round_up, [select, ['u>=', ['-', vr, ['*', qvr, 100]], 50], 1, 0]],
                        ['set!', vr, qvr],
                        ['set!', vp, qvp],
                        ['set!', vm, qvm],
                        ['set!', jf, ['+', jf, 131072]]
                    ]
                ]
            ],
            [
                'let',
                [
                    [qvp, i64, [shr, [umulh, vp, -3689348814741910323], 3]],
                    [qvm, i64, [shr, [umulh, vm, -3689348814741910323], 3]]
                ],
                [
                    'if',
                    ['u>', qvp, qvm],
                    [
                        'let',
                        [[qvr, i64, [shr, [umulh, vr, -3689348814741910323], 3]]],
                        ['set!', round_up, [select, ['u>=', ['-', vr, ['*', qvr, 10]], 5], 1, 0]],
                        ['set!', vr, qvr],
                        ['set!', vp, qvp],
                        ['set!', vm, qvm],
                        ['set!', jf, ['+', jf, 65536]]
                    ]
                ]
            ],
            [
                tailcall,
                "rt_ryu_emit_digits",
                ['+', vr, [select, ['==', vr, vm], 1, round_up]],
                [sar, jf, 16],
                ['and', [shr, jf, 8], 1],
                buf
            ]
        ]
    ],
    [
        routine,
        "rt_ryu_shorten_slow",
        [[vr_in, i64], [vp_in, i64], [vm_in, i64], [jf, i64], [buf, ptr]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let',
            [
                [vr, i64, vr_in],
                [vp, i64, vp_in],
                [vm, i64, vm_in],
                [even, i64, ['and', [shr, jf, 9], 1]],
                [vr_tz, i64, ['and', [shr, jf, 10], 1]],
                [vm_tz, i64, ['and', [shr, jf, 11], 1]],
                [removed, i64, 0],
                [last_rem, i64, 0],
                [m10, i64, -3689348814741910323]
            ],
            [
                while,
                ['==', 1, 1],
                [
                    'let',
                    [
                        [qvp, i64, [shr, [umulh, vp, -6067343680855748867], 26]],
                        [qvm, i64, [shr, [umulh, vm, -6067343680855748867], 26]]
                    ],
                    ['if', ['u<=', qvp, qvm], [break]],
                    [
                        'let*',
                        [
                            [qvr, i64, [shr, [umulh, vr, -6067343680855748867], 26]],
                            [rvr, i64, ['-', vr, ['*', qvr, 100000000]]],
                            [top, i64, [udiv, rvr, 10000000]]
                        ],
                        ['set!', vm_tz, [select, ['==', vm, ['*', qvm, 100000000]], vm_tz, 0]],
                        ['set!', vr_tz, [select, ['and', ['==', last_rem, 0], ['==', rvr, ['*', top, 10000000]]], vr_tz, 0]],
                        ['set!', last_rem, top],
                        ['set!', vr, qvr],
                        ['set!', vp, qvp],
                        ['set!', vm, qvm],
                        ['set!', removed, ['+', removed, 8]]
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
            [tailcall, "rt_ryu_emit_digits", vr, ['+', [sar, jf, 16], removed], ['and', [shr, jf, 8], 1], buf]
        ]
    ],
    [
        routine,
        "rt_f64_to_str_raw",
        [[f, f64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [
                [bits, i64, ['f64->bits', f]],
                [sign, i64, [shr, bits, 63]],
                [abs_bits, i64, ['and', bits, 9223372036854775807]]
            ],
            [
                'if',
                ['u>=', ['-', abs_bits, 1], 9218868437227405311],
                [tailcall, "rt_w1n_f64_str_special", abs_bits, sign]
            ],
            [
                'let*',
                [[cur, i64, ['hp-get']], [chk, i64, ['+', cur, 48]]],
                [
                    'if',
                    ['and', ['u>=', chk, cur], ['u<=', chk, ['hl-get']]],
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
                        [store, i64, pp, ['+', 16, len], 0],
                        [ret, ['i64->val', ['or', cur, 2]]]
                    ]
                ]
            ],
            [tailcall, "rt_w1n_f64_str_slow", abs_bits, sign]
        ]
    ],
    [
        routine,
        "rt_w1n_f64_str_special",
        [[abs_bits, i64], [sign, i64]],
        '->',
        [val],
        [attrs, noguard],
        ['if', ['u>', abs_bits, 9218868437227405312], [ret, [data, "rt_d_nan"]]],
        [
            'if',
            ['==', abs_bits, 9218868437227405312],
            [ret, ['if', ['!=', sign, 0], [data, "rt_d_neg_inf"], [data, "rt_d_inf"]]]
        ],
        [ret, ['if', ['!=', sign, 0], [data, "rt_d_neg_zero"], [data, "rt_d_pos_zero"]]]
    ],
    [
        routine,
        "rt_w1n_f64_str_slow",
        [[abs_bits, i64], [sign, i64]],
        '->',
        [val],
        [
            'let*',
            [
                [buf, ptr, ['ptr+', [alloca, 48], 8]],
                [buf_i, i64, ['ptr->i64', buf]],
                [len, i64, [call, "rt_ryu_format", abs_bits, sign, buf]],
                [out, val, [call, "rt_str_alloc", len]],
                [src, ptr, ['i64->ptr', buf_i]]
            ],
            [memcpy, ['i64->ptr', ['+', ['val->i64', out], 14]], src, len],
            [ret, out]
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
                    [tailcall, "rt_w1n_fmt_bad"]
                ]
            ],
            ['if', ['==', tg, 0], [tailcall, "rt_f64_to_str_raw", ['i64->f64', [sar, w, 3]]]],
            ['if', ['==', tg, 6], [tailcall, "rt_w1n_f64_str_big", x]],
            [tailcall, "rt_w1n_fmt_bad"]
        ]
    ],
    [
        routine,
        "rt_w1n_f64_str_big",
        [[x, val]],
        '->',
        [val],
        [tailcall, "rt_f64_to_str_raw", [call, "rt_f64_unbox", x]]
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
                [two, f64, ['bits->f64', 4611686018427387904]]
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
        [[s, val], [slen, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'if',
            ['and', ['>', slen, 0], ['<=', slen, 32]],
            [
                'let*',
                [
                    [p, ptr, ['i64->ptr', ['+', ['val->i64', s], 14]]],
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
                                        ['if', ['==', w, 0], [tailcall, "rt_f64_box", ['bits->f64', neg]]],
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
                                                [tailcall, "rt_f64_box", ['bits->f64', ['or', ['f64->bits', f], neg]]]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['and', ['>=', exp, -342], ['<=', exp, 308]],
                                            [
                                                'let',
                                                [[res, i64, [call, "rt_el_core", w, exp]]],
                                                ['if', ['==', res, -1], [tailcall, "rt_f64_parse_exact", s]],
                                                [tailcall, "rt_f64_box", ['bits->f64', ['or', res, neg]]]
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
        [tailcall, "rt_w1n_f64_parse_general", s, slen]
    ],
    [
        routine,
        "rt_w1n_f64_parse_general",
        [[s, val], [slen, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [
                [sp, ptr, ['i64->ptr', ['+', ['val->i64', s], 14]]],
                [i, i64, 0],
                [neg, i64, 0],
                [saw_digit, i64, 0]
            ],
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
            ['if', ['>=', i, slen], [tailcall, "rt_f64_box", ['bits->f64', 0]]],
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
                            [
                                'if',
                                ['and', ['==', c1, 110], ['==', c2, 97], ['==', c3, 110]],
                                [tailcall, "rt_f64_box", ['bits->f64', 9221120237041090560]]
                            ],
                            [
                                'if',
                                ['and', ['==', c1, 105], ['==', c2, 110], ['==', c3, 102]],
                                [
                                    tailcall,
                                    "rt_f64_box",
                                    [
                                        'bits->f64',
                                        ['if', ['!=', neg, 0], ['xor', 9218868437227405312, -9223372036854775808], 9218868437227405312]
                                    ]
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
                        [tailcall, "rt_f64_box", ['bits->f64', ['if', ['!=', z_neg, 0], -9223372036854775808, 0]]]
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
                            [tailcall, "rt_f64_box", ['bits->f64', fb]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['>', dec_exp, 308],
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
                    ['<', dec_exp, -342],
                    [tailcall, "rt_f64_box", ['bits->f64', ['if', ['!=', neg, 0], -9223372036854775808, 0]]]
                ],
                [
                    'let',
                    [[res, i64, [call, "rt_el_core", mant, dec_exp]]],
                    ['if', ['==', res, -1], [tailcall, "rt_f64_parse_exact", s]],
                    [
                        'if',
                        ['!=', trunc_f, 0],
                        [
                            'let',
                            [[res2, i64, [call, "rt_el_core", ['+', mant, 1], dec_exp]]],
                            ['if', ['!=', res, res2], [tailcall, "rt_f64_parse_exact", s]]
                        ]
                    ],
                    ['if', ['!=', neg, 0], ['set!', res, ['xor', res, -9223372036854775808]]],
                    [tailcall, "rt_f64_box", ['bits->f64', res]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1n_f64_parse_sb",
        [[s, val], [slen, i64]],
        '->',
        [val],
        [attrs, noguard],
        ['call-void', "rt_w1n_sb_charge", ['+', [shr, slen, 4], 1]],
        [tailcall, "rt_f64_parse_fast_raw", s, slen]
    ],
    [
        routine,
        "rt_f64_parse_str",
        [[s, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[slen, i64, [load, i64, ['i64->ptr', ['val->i64', s]], 6]]],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w1n_f64_parse_sb", s, slen]],
            [tailcall, "rt_f64_parse_fast_raw", s, slen]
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
])]]]]]]]]]]).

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


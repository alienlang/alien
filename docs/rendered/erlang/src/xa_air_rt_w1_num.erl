% [Alien pure view (erlang) | 83 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1n_ryu_bsp_list/0, xa_air_rt_w1n_ryu_binv_list/0, xa_air_rt_w1n_ryu_csp_list/0, xa_air_rt_w1n_ryu_cinv_list/0, xa_air_rt_w1n_p5_list_loop/3, xa_air_rt_w1n_ryu_hot/5, xa_air_rt_w1n_p5div_list/4, xa_air_rt_w1n_f64_pow10_list/0, xa_air_rt_w1n_pow10_u64_list/0, xa_air_rt_w1n_i100_strs_rev/2, xa_air_rt_w1n_data/0, xa_air_rt_w1n_parse_fixnum_fast_routine/0, xa_air_rt_w1n_scan_dec_exp_routine/0, xa_air_rt_w1n_swar8_binds/2, xa_air_rt_w1n_dlen8/1, xa_air_rt_w1n_put_d8/3, xa_air_rt_w1n_expand_list/4, xa_air_rt_w1n_lazy_list/4, xa_air_rt_w1n_index_tmpls/2, xa_air_rt_w1n_lazy_tmpl_parts/5, xa_air_rt_w1n_expand_lazy_tag_cached/2, xa_air_rt_w1n_expand_lazy_tag/1, xa_air_rt_w1n_form_lazy_tag/1, xa_air_rt_w1n_expand_if_lazy_cached/2, xa_air_rt_w1n_expand_if_lazy/1, xa_air_rt_w1n_expand_lazy_body_cached/2, xa_air_rt_w1n_expand_lazy_body/1, xa_air_rt_w1n_expand_lazy_forms/2, xa_air_rt_w1n_ntbl/0, xa_air_rt_w1n_stmpl/0, xa_air_rt_w1n_routines/0, xa_air_rt_w1n_routines_lazy/0]).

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
        [
            data,
            "rt_d_msg_bits_f64",
            "string",
            "bits->f64 expects an integer from 0 to 18446744073709551615\n"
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
        [data, "rt_d_f64_pow10", "raw", xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_f64_pow10_list(), nil)],
        [
            data,
            "rt_d_w1n_ryu_hot_pos",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_hot(0, 1, 1, nil, nil), nil)
        ],
        [
            data,
            "rt_d_w1n_ryu_hot_inv",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_hot(0, 1, 1, true, nil), nil)
        ],
        [data, "rt_d_ryu_pow10_u64", "raw", xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_pow10_u64_list(), nil)],
        [
            data,
            "rt_d_w1n_p5div",
            "raw",
            xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_p5div_list(0, 1, 1, nil), nil)
        ],
        [data, "rt_d_ryu_p5", "raw", xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_p5_list_loop(26, 1, nil), nil)],
        [data, "rt_d_ryu_bsp", "raw", xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_bsp_list(), nil)],
        [data, "rt_d_ryu_binv", "raw", xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_binv_list(), nil)],
        [data, "rt_d_ryu_csp", "raw", xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_csp_list(), nil)],
        [data, "rt_d_ryu_cinv", "raw", xa_air_rt_pal_u64s_bytes(xa_air_rt_w1n_ryu_cinv_list(), nil)]
    ].

%% Scan a bounded byte span once (with 8-byte SWAR chunks for long fixnums). A non-fixnum result encodes the first digit's offset and the minus flag.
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
            [
                ['end', i64, ['+', buf, n]],
                [p, i64, buf],
                [c, i64, [zext, i64, [load, i8, ['i64->ptr', p], 0]]],
                [mask, i64, 0]
            ],
            [
                'if',
                ['u<=', c, 32],
                [
                    while,
                    ['u<', p, 'end'],
                    ['set!', c, [zext, i64, [load, i8, ['i64->ptr', p], 0]]],
                    ['if', ['u>', c, 32], [break]],
                    ['if', ['and', ['!=', c, 32], ['!=', c, 10], ['!=', c, 9], ['!=', c, 13]], [break]],
                    ['set!', p, ['+', p, 1]]
                ]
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
                    ['u<=', ['+', p, 8], 'end'],
                    [
                        'let',
                        [[v0, i64, ['xor', [load, i64, ['i64->ptr', p], 0], 3472328296227680304]]],
                        ['if', ['!=', ['and', ['or', v0, ['+', v0, 434041037028460038]], -1085102592571150096], 0], [break]],
                        [
                            'let*',
                            [
                                [v1, i64, ['and', [shr, ['*', v0, 2561], 8], 71777214294589695]],
                                [v2, i64, ['and', [shr, ['*', v1, 6553601], 16], 281470681808895]],
                                [d8, i64, [shr, ['*', v2, 42949672960001], 32]]
                            ],
                            ['set!', acc, ['+', ['*', acc, 100000000], d8]],
                            ['set!', p, ['+', p, 8]]
                        ]
                    ]
                ],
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

%% Alien-S expression for exact decimal digit count (`1..8`) of `x` (`0 <= x < 10^8`) in 3 comparisons.
xa_air_rt_w1n_dlen8(X) ->
    [
        'if',
        ['u<', X, 10000],
        ['if', ['u<', X, 100], ['if', ['u<', X, 10], 1, 2], ['if', ['u<', X, 1000], 3, 4]],
        ['if', ['u<', X, 1000000], ['if', ['u<', X, 100000], 5, 6], ['if', ['u<', X, 10000000], 7, 8]]
    ].

%% Alien-S statement storing exact `d` (`1..8`) decimal digits of `x` (`0 <= x < 10^8`) at `dst[0..d)` via SWAR8.
xa_air_rt_w1n_put_d8(Dst, X, D) ->
    [
        'if',
        ['==', D, 1],
        [store, i8, Dst, 0, [trunc, i8, ['+', X, 48]]],
        [
            'let*',
            (xa_air_rt_w1n_swar8_binds(X, sw_o) ++ [[sw_r, i64, [shr, sw_o, [shl, ['-', 8, D], 3]]]]),
            [
                'if',
                ['==', D, 8],
                [store, i64, Dst, 0, sw_r],
                [
                    'if',
                    ['u>=', D, 4],
                    [
                        'let',
                        [[sh4, i64, [shl, ['-', D, 4], 3]]],
                        [store, i32, Dst, 0, [trunc, i32, sw_r]],
                        [store, i32, Dst, ['-', D, 4], [trunc, i32, [shr, sw_r, sh4]]]
                    ],
                    [
                        'let',
                        [[sh2, i64, [shl, ['-', D, 2], 3]]],
                        [store, i16, Dst, 0, [trunc, i16, sw_r]],
                        [store, i16, Dst, ['-', D, 2], [trunc, i16, [shr, sw_r, sh2]]]
                    ]
                ]
            ]
        ]
    ].

%% Zip template keys and values into a (key . val) alist for xa-air-rt-pal-ffi-sub (fail-closed on arity mismatch).
% local
xa_air_rt_w1n_zip(Keys, Vals, Acc) ->
    case ((Keys =:= nil orelse Keys =:= []) andalso (Vals =:= nil orelse Vals =:= [])) of
        true -> lists:reverse(Acc);
        false -> case ((Keys =:= nil orelse Keys =:= []) orelse (Vals =:= nil orelse Vals =:= [])) of
            true -> error("xa-air-rt-w1n-zip: arity mismatch");
            false -> xa_air_rt_w1n_zip(al_cdr(Keys), al_cdr(Vals), al_cons(al_cons(al_car(Keys), al_car(Vals)), Acc))
        end
    end.

%% Populate an O(1) hash map from a numeric template alist.
% local
xa_air_rt_w1n_fill_nmap(Tbl, M) ->
    case (Tbl =:= nil orelse Tbl =:= []) of
        true -> M;
        false ->
            E = al_car(Tbl),
            xa_air_rt_w1n_fill_nmap(al_cdr(Tbl), al_put(M, al_car(E), al_cdr(E)))
    end.

%% Look up an integer template id in the O(1) numeric template map (fail-closed on unknown id).
% local
xa_air_rt_w1n_num_lookup(Tid, Nmap) ->
    E = maps:get(Tid, Nmap, nil),
    case (E =:= nil orelse E =:= []) of
        true -> error("xa-air-rt-w1n: unknown numeric template");
        false -> E
    end.

%% Populate a hash map from the symbol shorthand table plus built-in $x0..$x16 tags (O(1) lookup).
% local
xa_air_rt_w1n_fill_smap(Tbl, M) ->
    case (Tbl =:= nil orelse Tbl =:= []) of
        true -> M;
        false ->
            E = al_car(Tbl),
            xa_air_rt_w1n_fill_smap(al_cdr(Tbl), al_put(M, al_car(E), al_cdr(E)))
    end.

%% Build the combined O(1) symbol dispatch map (built-in $x* -> fixnum tag, stbl -> (keys body)).
% local
xa_air_rt_w1n_make_smap(Stbl) ->
    xa_air_rt_w1n_fill_smap(
        Stbl,
        al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(#{}, '$x0', 0), '$x1', 1), '$x2', 2), '$x3', 3), '$x7', 7), '$x8', 8), '$x9', 9), '$x10', 10), '$x11', 11), '$x12', 12), '$x13', 13), '$x16', 16)
    ).

%% Prepend reversed acc onto tail in tail position.
% local
xa_air_rt_w1n_rev_prepend(Acc, Tail) ->
    case (Acc =:= nil orelse Acc =:= []) of
        true -> Tail;
        false -> xa_air_rt_w1n_rev_prepend(al_cdr(Acc), al_cons(al_car(Acc), Tail))
    end.

%% Expand ($x2 k1 v1 ...) -> ((k1 i64 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args).
% local
xa_air_rt_w1n_exp_i64_binds(Xs, Acc, Rest) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_rt_w1n_rev_prepend(Acc, Rest);
        false -> case al_null(al_cdr(Xs)) of
            true -> error("xa-air-rt-w1n-exp-i64-binds: odd arg count");
            false -> xa_air_rt_w1n_exp_i64_binds(
                al_cdr(al_cdr(Xs)),
                al_cons([al_car(Xs), i64, al_car(al_cdr(Xs))], Acc),
                Rest
            )
        end
    end.

%% Expand ($x3 pa o1 v1 ...) -> ((store i64 pa o1 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args).
% local
xa_air_rt_w1n_exp_stores(Pa, Xs, Acc, Rest) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_rt_w1n_rev_prepend(Acc, Rest);
        false -> case al_null(al_cdr(Xs)) of
            true -> error("xa-air-rt-w1n-exp-stores: odd arg count");
            false -> xa_air_rt_w1n_exp_stores(
                Pa,
                al_cdr(al_cdr(Xs)),
                al_cons([store, i64, Pa, al_car(Xs), al_car(al_cdr(Xs))], Acc),
                Rest
            )
        end
    end.

%% Expand ($x7 x1 x2 ...) -> ((x1 i64) (x2 i64) ...) prepended onto rest (tail-recursive).
% local
xa_air_rt_w1n_exp_params(Xs, Acc, Rest) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_rt_w1n_rev_prepend(Acc, Rest);
        false -> xa_air_rt_w1n_exp_params(al_cdr(Xs), al_cons([al_car(Xs), i64], Acc), Rest)
    end.

%% Expand ($x10 k1 v1 ...) -> ((set! k1 v1) ...) prepended onto rest (tail-recursive, fail-closed on odd args).
% local
xa_air_rt_w1n_exp_sets(Xs, Acc, Rest) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_rt_w1n_rev_prepend(Acc, Rest);
        false -> case al_null(al_cdr(Xs)) of
            true -> error("xa-air-rt-w1n-exp-sets: odd arg count");
            false -> xa_air_rt_w1n_exp_sets(
                al_cdr(al_cdr(Xs)),
                al_cons(['set!', al_car(Xs), al_car(al_cdr(Xs))], Acc),
                Rest
            )
        end
    end.

%% Splice rows through numeric template (keys body) onto rest (tail-recursive).
% local
xa_air_rt_w1n_exp_rows(Keys, Body, Rows, Acc, Rest) ->
    case (Rows =:= nil orelse Rows =:= []) of
        true -> xa_air_rt_w1n_rev_prepend(Acc, Rest);
        false ->
            Sub = xa_air_rt_pal_ffi_sub(Body, xa_air_rt_w1n_zip(Keys, al_car(Rows), nil)),
            xa_air_rt_w1n_exp_rows(Keys, Body, al_cdr(Rows), xa_air_rt_w1n_rev_prepend(Sub, Acc), Rest)
    end.

%% Zip keys with the first (len keys) elements of args, returning (alist . remaining-args); fail-closed on short chunk.
% local
xa_air_rt_w1n_take_zip(Keys, Args, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> al_cons(lists:reverse(Acc), Args);
        false -> case (Args =:= nil orelse Args =:= []) of
            true -> error("xa-air-rt-w1n-take-zip: short chunk");
            false -> xa_air_rt_w1n_take_zip(
                al_cdr(Keys),
                al_cdr(Args),
                al_cons(al_cons(al_car(Keys), al_car(Args)), Acc)
            )
        end
    end.

%% Splice flat chunked args (arity = len keys) through numeric template (keys body) onto rest (tail-recursive).
%% Rejects non-empty args against a 0-key template to prevent non-termination.
% local
xa_air_rt_w1n_exp_chunks(Keys, Body, Args, Acc, Rest) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> xa_air_rt_w1n_rev_prepend(Acc, Rest);
        false -> case (Keys =:= nil orelse Keys =:= []) of
            true -> error("xa-air-rt-w1n-exp-chunks: zero-arity splice with args");
            false -> P = xa_air_rt_w1n_take_zip(Keys, Args, nil),
            Sub = xa_air_rt_pal_ffi_sub(Body, al_car(P)),
            xa_air_rt_w1n_exp_chunks(Keys, Body, al_cdr(P), xa_air_rt_w1n_rev_prepend(Sub, Acc), Rest)
        end
    end.

%% Built-in compact AIR shorthands (reusing already-interned $x* symbols):
%%   ($x0 tid a...) -> numeric template tid | ($x1 tid rows) -> splice rows through tid
%%   ($x2 k v...) -> ((k i64 v)...) | ($x3 pa o v...) -> ((store i64 pa o v)...) | ($x7 x...) -> ((x i64)...)
%%   ($x8 (k v...) body...) -> (let* (($x2 k v...)) body...) | ($x9 (k v...) body...) -> (let (($x2 k v...)) body...)
%%   ($x10 k v...) -> ((set! k v)...) | ($x11 c b...) -> (if c (progn b...))
%%   ($x12 x b...) -> (if (!= x 0) b...) | ($x13 x b...) -> (if (== x 0) b...) | ($x16 c a...) -> (if c (tailcall a...))
%%   (tid a...) [tid > 0] -> numeric template tid | (-tid a...) [tid > 0] -> chunk-splice tid
%%   (-101 x) -> w1n-dlen8 | (-102 dst x d) -> w1n-put-d8 | (-103 r out) -> w1n-swar8-binds
%% Expand one numeric-headed form (hd . args) onto pend.
% local
xa_air_rt_w1n_expand_num(Hd, Args, Pend, Nvec) ->
    case (Hd =:= -101) of
        true -> al_cons(xa_air_rt_w1n_dlen8(al_car(Args)), Pend);
        false -> case (Hd =:= -102) of
            true -> al_cons(xa_air_rt_w1n_put_d8(al_car(Args), al_car(al_cdr(Args)), al_car(al_cdr(al_cdr(Args)))), Pend);
            false -> case (Hd =:= -103) of
                true -> al_cons(xa_air_rt_w1n_swar8_binds(al_car(Args), al_car(al_cdr(Args))), Pend);
                false -> case (Hd > 0) of
                    true -> E = xa_air_rt_w1n_num_lookup(Hd, Nvec),
                    al_cons(xa_air_rt_pal_ffi_sub(al_car(al_cdr(E)), xa_air_rt_w1n_zip(al_car(E), Args, nil)), Pend);
                    false -> case (Hd < 0) of
                        true -> E_1 = xa_air_rt_w1n_num_lookup(al_wrap((0 - Hd)), Nvec),
                        xa_air_rt_w1n_exp_chunks(al_car(E_1), al_car(al_cdr(E_1)), Args, nil, Pend);
                        false -> error("xa-air-rt-w1n-expand-hd: template id 0 not allowed in body")
                    end
                end
            end
        end
    end.

%% Expand one symbol-shorthand hit (fixnum tag for built-in $x* or (keys body) pair from stbl) onto pend.
% local
xa_air_rt_w1n_expand_sym(Hit, Args, Pend, Nvec) ->
    case (is_list(Hit) andalso Hit =/= []) of
        true -> al_cons(xa_air_rt_pal_ffi_sub(al_car(al_cdr(Hit)), xa_air_rt_w1n_zip(al_car(Hit), Args, nil)), Pend);
        false ->
            case (Hit =:= 0) of
                true -> E = xa_air_rt_w1n_num_lookup(al_car(Args), Nvec),
                al_cons(xa_air_rt_pal_ffi_sub(al_car(al_cdr(E)), xa_air_rt_w1n_zip(al_car(E), al_cdr(Args), nil)), Pend);
                false -> case (Hit =:= 1) of
                    true -> E_1 = xa_air_rt_w1n_num_lookup(al_car(Args), Nvec),
                    xa_air_rt_w1n_exp_rows(al_car(E_1), al_car(al_cdr(E_1)), al_car(al_cdr(Args)), nil, Pend);
                    false -> case (Hit =:= 2) of
                        true -> xa_air_rt_w1n_exp_i64_binds(Args, nil, Pend);
                        false -> case (Hit =:= 3) of
                            true -> xa_air_rt_w1n_exp_stores(al_car(Args), al_cdr(Args), nil, Pend);
                            false -> case (Hit =:= 7) of
                                true -> xa_air_rt_w1n_exp_params(Args, nil, Pend);
                                false -> case (Hit =:= 8) of
                                    true -> al_cons(['let*' | al_cons([al_cons('$x2', al_car(Args))], al_cdr(Args))], Pend);
                                    false -> case (Hit =:= 9) of
                                        true -> al_cons(['let' | al_cons([al_cons('$x2', al_car(Args))], al_cdr(Args))], Pend);
                                        false -> case (Hit =:= 10) of
                                            true -> xa_air_rt_w1n_exp_sets(Args, nil, Pend);
                                            false -> case (Hit =:= 11) of
                                                true -> al_cons(['if', al_car(Args), al_cons(progn, al_cdr(Args))], Pend);
                                                false -> case (Hit =:= 12) of
                                                    true -> al_cons(['if' | al_cons(['!=', al_car(Args), 0], al_cdr(Args))], Pend);
                                                    false -> case (Hit =:= 13) of
                                                        true -> al_cons(['if' | al_cons(['==', al_car(Args), 0], al_cdr(Args))], Pend);
                                                        false -> al_cons(['if', al_car(Args), al_cons(tailcall, al_cdr(Args))], Pend)
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Iterative tail-recursive S-expression walker expanding w1n template shorthands (O(1) dispatch).
% local
xa_air_rt_w1n_walk(Pend, Done, Stk, Nvec, Smap) ->
    case (Pend =:= nil orelse Pend =:= []) of
        true ->
            Res = lists:reverse(Done),
            case (Stk =:= nil orelse Stk =:= []) of
                true -> Res;
                false ->
                    Fr = al_car(Stk),
                    xa_air_rt_w1n_walk(al_car(Fr), al_cons(Res, al_cdr(Fr)), al_cdr(Stk), Nvec, Smap)
            end;
        false ->
            El = al_car(Pend),
            Rest = al_cdr(Pend),
            case (is_list(El) andalso El =/= []) of
                true ->
                    Hd = al_car(El),
                    case is_number(Hd) of
                        true -> xa_air_rt_w1n_walk(xa_air_rt_w1n_expand_num(Hd, al_cdr(El), Rest, Nvec), Done, Stk, Nvec, Smap);
                        false -> case is_atom(Hd) of
                            true -> Hit = maps:get(Hd, Smap, nil),
                            case (Hit =:= nil orelse Hit =:= []) of
                                true -> xa_air_rt_w1n_walk(El, nil, al_cons(al_cons(Rest, Done), Stk), Nvec, Smap);
                                false -> xa_air_rt_w1n_walk(xa_air_rt_w1n_expand_sym(Hit, al_cdr(El), Rest, Nvec), Done, Stk, Nvec, Smap)
                            end;
                            false -> xa_air_rt_w1n_walk(El, nil, al_cons(al_cons(Rest, Done), Stk), Nvec, Smap)
                        end
                    end;
                false -> xa_air_rt_w1n_walk(Rest, al_cons(El, Done), Stk, Nvec, Smap)
            end
    end.

%% Normalize a compact noguard routine header (routine name params ret body...) -> full AIR header.
% local
xa_air_rt_w1n_norm_hdr(R) ->
    R3 = al_cdr(al_cdr(al_cdr(R))),
    case ((is_list(R3) andalso R3 =/= []) andalso (al_car(R3) =:= '->')) of
        true -> R;
        false -> [routine | [al_car(al_cdr(R)) | [al_car(al_cdr(al_cdr(R))) | ['->' | [[al_car(R3)] | al_cons([attrs, noguard], al_cdr(R3))]]]]]
    end.

%% Expand one compact routine entry (full, numeric-template, or compact noguard) into full AIR.
% local
xa_air_rt_w1n_expand_one(It, Nvec, Smap) ->
    A2 = al_car(al_cdr(al_cdr(It))),
    A3 = al_cdr(al_cdr(al_cdr(It))),
    R = case ((is_list(A3) andalso A3 =/= []) andalso (al_car(A3) =:= '->')) of
        true -> It;
        false -> case is_number(A2) of
            true -> E = xa_air_rt_w1n_num_lookup(A2, Nvec),
            xa_air_rt_w1n_norm_hdr(
                xa_air_rt_pal_ffi_sub(
                    al_car(al_cdr(E)),
                    xa_air_rt_w1n_zip(al_car(E), al_cons(al_car(al_cdr(It)), A3), nil)
                )
            );
            false -> xa_air_rt_w1n_norm_hdr(It)
        end
    end,
    xa_air_rt_w1n_walk(R, nil, nil, Nvec, Smap).

%% Tail-recursive inner loop over compact routine entries using prebuilt O(1) nvec and smap.
% local
xa_air_rt_w1n_expand_loop(Rs, Nvec, Smap, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_rt_w1n_expand_loop(
                al_cdr(Rs),
                Nvec,
                Smap,
                al_cons(xa_air_rt_w1n_expand_one(al_car(Rs), Nvec, Smap), Acc)
            )
    end.

%% Public helper expanding a list of compact routine entries onto acc (reversed) in tail position.
xa_air_rt_w1n_expand_list(Rs, Ntbl, Stbl, Acc) ->
    Nvec = xa_air_rt_w1n_fill_nmap(Ntbl, #{}),
    Smap = xa_air_rt_w1n_make_smap(Stbl),
    xa_air_rt_w1n_expand_loop(Rs, Nvec, Smap, Acc).

%% Return t if any element of parameter list `ps` is a `($x7 ...)` shorthand (zero allocation).
% local
xa_air_rt_w1n_params_has_x7_p(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> nil;
        false ->
            P = al_car(Ps),
            case ((is_list(P) andalso P =/= []) andalso (al_car(P) =:= '$x7')) of
                true -> true;
                false -> xa_air_rt_w1n_params_has_x7_p(al_cdr(Ps))
            end
    end.

%% Expand any ($x7 x...) shorthand inside a routine parameter list without walking the body.
% local
xa_air_rt_w1n_exp_param_list(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            case ((is_list(P) andalso P =/= []) andalso (al_car(P) =:= '$x7')) of
                true ->
                    xa_air_rt_w1n_exp_param_list(
                        al_cdr(Ps),
                        xa_air_rt_w1n_rev_prepend(xa_air_rt_w1n_exp_params(al_cdr(P), nil, nil), Acc)
                    );
                false -> xa_air_rt_w1n_exp_param_list(al_cdr(Ps), al_cons(P, Acc))
            end
    end.

%% Build a valid lazy AIR routine header form (routine name params -> rets [attrs] (xa-lazy-rt kind it)) with zero body walk.
% local
xa_air_rt_w1n_lazy_one(It, Kind, Nvec) ->
    Nm = al_car(al_cdr(It)),
    A2 = al_car(al_cdr(al_cdr(It))),
    A3 = al_cdr(al_cdr(al_cdr(It))),
    case ((is_list(A3) andalso A3 =/= []) andalso (al_car(A3) =:= '->')) of
        true ->
            Rets = al_car(al_cdr(A3)),
            R5 = al_cdr(al_cdr(A3)),
            At = case ((is_list(R5) andalso R5 =/= []) andalso
                al_pairp(al_car(R5)) andalso
                (al_car(al_car(R5)) =:= attrs)) of
                true -> al_car(R5);
                false -> nil
            end,
            Ps = case al_truthy(xa_air_rt_w1n_params_has_x7_p(A2)) of
                true -> xa_air_rt_w1n_exp_param_list(A2, nil);
                false -> A2
            end,
            Ltag = ['xa-lazy-rt', Kind, It],
            case (At =:= nil orelse At =:= []) of
                true -> [routine, Nm, Ps, '->', Rets, Ltag];
                false -> [routine, Nm, Ps, '->', Rets, At, Ltag]
            end;
        false ->
            Hdr3 = case is_number(A2) of
                true ->
                    E = xa_air_rt_w1n_num_lookup(
                        A2,
                        case (Nvec =:= nil orelse Nvec =:= []) of
                            true -> #{};
                            false -> Nvec
                        end
                    ),
                    B = al_car(al_cdr(E)),
                    B2 = al_car(al_cdr(al_cdr(B))),
                    B3 = al_cdr(al_cdr(al_cdr(B))),
                    Raw3 = case ((is_list(B3) andalso B3 =/= []) andalso (al_car(B3) =:= '->')) of
                        true ->
                            R5_1 = al_cdr(al_cdr(B3)),
                            At_1 = case ((is_list(R5_1) andalso R5_1 =/= []) andalso
                                al_pairp(al_car(R5_1)) andalso
                                (al_car(al_car(R5_1)) =:= attrs)) of
                                true -> al_car(R5_1);
                                false -> nil
                            end,
                            [B2, al_car(al_cdr(B3)), At_1];
                        false -> [B2, [al_car(B3)], [attrs, noguard]]
                    end,
                    xa_air_rt_pal_ffi_sub(Raw3, xa_air_rt_w1n_zip(al_car(E), al_cons(Nm, A3), nil));
                false -> [A2, [al_car(A3)], [attrs, noguard]]
            end,
            P0 = al_car(Hdr3),
            Ps_1 = case al_truthy(xa_air_rt_w1n_params_has_x7_p(P0)) of
                true -> xa_air_rt_w1n_exp_param_list(P0, nil);
                false -> P0
            end,
            Rets_1 = al_car(al_cdr(Hdr3)),
            At_2 = al_car(al_cdr(al_cdr(Hdr3))),
            Ltag_1 = ['xa-lazy-rt', Kind, It],
            case (At_2 =:= nil orelse At_2 =:= []) of
                true -> [routine, Nm, Ps_1, '->', Rets_1, Ltag_1];
                false -> [routine, Nm, Ps_1, '->', Rets_1, At_2, Ltag_1]
            end
    end.

%% Wrap a list of compact routine entries as zero-body-walk lazy AIR routine forms (tail-recursive).
% local
xa_air_rt_w1n_lazy_loop(Rs, Kind, Nvec, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_rt_w1n_lazy_loop(
                al_cdr(Rs),
                Kind,
                Nvec,
                al_cons(xa_air_rt_w1n_lazy_one(al_car(Rs), Kind, Nvec), Acc)
            )
    end.

%% Public helper wrapping compact routine entries as lazy AIR forms using O(1) nmap header lookup.
xa_air_rt_w1n_lazy_list(Rs, Kind, Ntbl, Acc) ->
    Nvec = case (Ntbl =:= nil orelse Ntbl =:= []) of
        true -> nil;
        false -> xa_air_rt_w1n_fill_nmap(Ntbl, #{})
    end,
    xa_air_rt_w1n_lazy_loop(Rs, Kind, Nvec, Acc).

%% Index an alist of `(key ...)` template entries into an expected O(1) symbol-keyed map.
xa_air_rt_w1n_index_tmpls(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false -> xa_air_rt_w1n_index_tmpls(al_cdr(Xs), al_put(M, al_car(al_car(Xs)), al_car(Xs)))
    end.

%% Build a lazy routine shell preserving exact `params`, `rets`, and optional `(attrs ...)`.
% local
xa_air_rt_w1n_make_shell(Nm, Params, Rets, Attrs, Kind, It) ->
    Tag = ['xa-lazy-rt', Kind, It],
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> [routine, Nm, Params, '->', Rets, Tag];
        false -> [routine, Nm, Params, '->', Rets, Attrs, Tag]
    end.

%% Public helper wrapping template-based routine parts (hamt-a, hamt-b, pvec) as lazy AIR shells
%% with exact `(params -> rets)` and `(attrs ...)` preserved from `hdr-m` (or from `it` when `hdr-m` is nil).
xa_air_rt_w1n_lazy_tmpl_parts(Parts, Items, Kind, HdrM, Acc) ->
    case (not (Items =:= nil orelse Items =:= [])) of
        true -> It = al_car(Items),
        R = case (al_nth(3, It) =:= '->') of
            true ->
                case (HdrM =:= nil orelse HdrM =:= []) of
                    true ->
                        R5 = al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(It))))),
                        At = case ((is_list(R5) andalso R5 =/= []) andalso
                            al_pairp(al_car(R5)) andalso
                            (al_car(al_car(R5)) =:= attrs)) of
                            true -> al_car(R5);
                            false -> nil
                        end,
                        xa_air_rt_w1n_make_shell(al_nth(1, It), al_nth(2, It), al_nth(4, It), At, Kind, It);
                    false -> It
                end;
            false ->
                H = maps:get(al_nth(2, It), HdrM, nil),
                _ = case (H =:= nil orelse H =:= []) of
                    true -> error("xa-air-rt-w1n-lazy-tmpl-parts: unknown template");
                    false -> nil
                end,
                P0 = al_nth(1, H),
                Ps = case (P0 =:= arg0) of
                    true -> al_nth(3, It);
                    false -> case ((is_list(P0) andalso P0 =/= []) andalso (al_car(P0) =:= 'app-p3')) of
                        true -> (al_cdr(P0) ++ [al_nth(3, It)]);
                        false -> case ((is_list(P0) andalso P0 =/= []) andalso (al_car(P0) =:= 'app-ev')) of
                            true -> (al_cdr(P0) ++ [[al_nth(3, It), val]]);
                            false -> P0
                        end
                    end
                end,
                xa_air_rt_w1n_make_shell(al_nth(1, It), Ps, al_nth(2, H), al_nth(3, H), Kind, It)
        end,
        xa_air_rt_w1n_lazy_tmpl_parts(Parts, al_cdr(Items), Kind, HdrM, al_cons(R, Acc));
        false -> case (Parts =:= nil orelse Parts =:= []) of
            true -> lists:reverse(Acc);
            false -> xa_air_rt_w1n_lazy_tmpl_parts(al_cdr(Parts), al_car(Parts), Kind, HdrM, Acc)
        end
    end.

%% Expand a single `(xa-lazy-rt kind it)` for `$x*` / `ffi` kinds with expected O(1) map cache (zero hit pair allocs).
% local
xa_air_rt_w1n_expand_x_cached(Kind, It, Cm) ->
    S0 = maps:get("smap", Cm, nil),
    Smap1 = case (S0 =:= nil orelse S0 =:= []) of
        true -> xa_air_rt_w1n_make_smap(xa_air_rt_w1n_stmpl());
        false -> S0
    end,
    Cm1 = case (S0 =:= nil orelse S0 =:= []) of
        true -> al_put(Cm, "smap", Smap1);
        false -> Cm
    end,
    Src = case (Kind =:= ffi) of
        true -> xa_air_rt_pal_ffi_expand(It);
        false -> It
    end,
    case (Kind =:= w1n) of
        true -> V0 = maps:get("w1n", Cm1, nil),
        case (V0 =:= nil orelse V0 =:= []) of
            true ->
                V1 = xa_air_rt_w1n_fill_nmap(xa_air_rt_w1n_ntbl(), #{}),
                al_cons(xa_air_rt_w1n_expand_one(Src, V1, Smap1), al_put(Cm1, "w1n", V1));
            false -> al_cons(xa_air_rt_w1n_expand_one(Src, V0, Smap1), Cm1)
        end;
        false -> case (Kind =:= w1d) of
            true -> V0_1 = maps:get("w1d", Cm1, nil),
            case (V0_1 =:= nil orelse V0_1 =:= []) of
                true ->
                    V1_1 = xa_air_rt_w1n_fill_nmap(xa_air_rt_w1d_bytes_ntbl(), #{}),
                    al_cons(xa_air_rt_w1n_expand_one(Src, V1_1, Smap1), al_put(Cm1, "w1d", V1_1));
                false -> al_cons(xa_air_rt_w1n_expand_one(Src, V0_1, Smap1), Cm1)
            end;
            false -> case ((Kind =:= w2p) orelse (Kind =:= ffi)) of
                true -> V0_2 = maps:get("emp", Cm1, nil),
                case (V0_2 =:= nil orelse V0_2 =:= []) of
                    true ->
                        V1_2 = #{},
                        al_cons(xa_air_rt_w1n_expand_one(Src, V1_2, Smap1), al_put(Cm1, "emp", V1_2));
                    false -> al_cons(xa_air_rt_w1n_expand_one(Src, V0_2, Smap1), Cm1)
                end;
                false -> error("xa-air-rt-w1n: unknown lazy routine kind")
            end
        end
    end.

%% Expand a single (xa-lazy-rt kind it) marker with an immutable map cache.
%% Returns `(expanded-form . updated-cache)`, indexing each lookup table at most once (zero throwaway pairs on hits).
xa_air_rt_w1n_expand_lazy_tag_cached(Ltag, Cache) ->
    Kind = al_car(al_cdr(Ltag)),
    It = al_car(al_cdr(al_cdr(Ltag))),
    Cm = case (Cache =:= nil orelse Cache =:= []) of
        true -> #{};
        false -> Cache
    end,
    case (Kind =:= w1f) of
        true -> V0 = maps:get("w1f", Cm, nil),
        case (V0 =:= nil orelse V0 =:= []) of
            true ->
                V1 = xa_air_rt_w1f_tmpls(),
                al_cons(xa_air_rt_w1f_expand_one(It, V1), al_put(Cm, "w1f", V1));
            false -> al_cons(xa_air_rt_w1f_expand_one(It, V0), Cm)
        end;
        false -> case ((Kind =:= 'hamt-a') orelse (Kind =:= 'hamt-a3')) of
            true -> V0_1 = maps:get("hamt-a", Cm, nil),
            P3 = (Kind =:= 'hamt-a3'),
            case (V0_1 =:= nil orelse V0_1 =:= []) of
                true ->
                    V1_1 = xa_air_rt_w1d_hamt_a_tmpls_ctx(),
                    al_cons(xa_air_rt_w1d_hamt_a_expand_one(It, V1_1, P3), al_put(Cm, "hamt-a", V1_1));
                false -> al_cons(xa_air_rt_w1d_hamt_a_expand_one(It, V0_1, P3), Cm)
            end;
            false -> case (Kind =:= 'hamt-b') of
                true -> V0_2 = maps:get("hamt-b", Cm, nil),
                case (V0_2 =:= nil orelse V0_2 =:= []) of
                    true ->
                        V1_2 = xa_air_rt_w1d_hamt_b_tmpls(),
                        al_cons(xa_air_rt_w1d_hamt_b_expand_one(It, V1_2), al_put(Cm, "hamt-b", V1_2));
                    false -> al_cons(xa_air_rt_w1d_hamt_b_expand_one(It, V0_2), Cm)
                end;
                false -> case (Kind =:= pvec) of
                    true -> V0_3 = maps:get("pvec", Cm, nil),
                    case (V0_3 =:= nil orelse V0_3 =:= []) of
                        true ->
                            V1_3 = xa_air_rt_w1d_pvec_tmpls(),
                            al_cons(xa_air_rt_w1d_pvec_expand_one(It, V1_3), al_put(Cm, "pvec", V1_3));
                        false -> al_cons(xa_air_rt_w1d_pvec_expand_one(It, V0_3), Cm)
                    end;
                    false -> case (Kind =:= 'parse-one') of
                        true -> al_cons(al_car(xa_std_parse_lisp(It)), Cm);
                        false -> case (Kind =:= 'x64-ew') of
                            true -> al_cons(xa_air_rt_w1d_x64_ew_expand_one(It), Cm);
                            false -> xa_air_rt_w1n_expand_x_cached(Kind, It, Cm)
                        end
                    end
                end
            end
        end
    end.

%% Expand a single (xa-lazy-rt kind it) marker into its full AIR routine form.
xa_air_rt_w1n_expand_lazy_tag(Ltag) ->
    al_car(xa_air_rt_w1n_expand_lazy_tag_cached(Ltag, nil)).

%% Public helper extracting the lazy tag (xa-lazy-rt kind it) from a routine form, or nil if already expanded.
xa_air_rt_w1n_form_lazy_tag(F) ->
    case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= routine)) of
        true ->
            R5 = al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F))))),
            case (R5 =:= nil orelse R5 =:= []) of
                true -> nil;
                false ->
                    B0 = case (al_pairp(al_car(R5)) andalso (al_car(al_car(R5)) =:= attrs)) of
                        true ->
                            case al_pairp(al_cdr(R5)) of
                                true -> al_car(al_cdr(R5));
                                false -> nil
                            end;
                        false -> al_car(R5)
                    end,
                    case ((is_list(B0) andalso B0 =/= []) andalso (al_car(B0) =:= 'xa-lazy-rt')) of
                        true -> B0;
                        false -> nil
                    end
            end;
        false -> nil
    end.

%% Cached variant of `xa-air-rt-w1n-expand-if-lazy`: returns `(expanded-form . updated-cache)`.
xa_air_rt_w1n_expand_if_lazy_cached(F, Cache) ->
    Lt = xa_air_rt_w1n_form_lazy_tag(F),
    case (Lt =:= nil orelse Lt =:= []) of
        true -> al_cons(F, Cache);
        false -> xa_air_rt_w1n_expand_lazy_tag_cached(Lt, Cache)
    end.

%% If `f` is a lazy compact routine form, expand it into full AIR; otherwise return `f` unchanged.
xa_air_rt_w1n_expand_if_lazy(F) ->
    al_car(xa_air_rt_w1n_expand_if_lazy_cached(F, nil)).

%% Cached variant of `xa-air-rt-w1n-expand-lazy-body`: returns `(expanded-body . updated-cache)`.
xa_air_rt_w1n_expand_lazy_body_cached(B, Cache) ->
    case ((is_list(B) andalso B =/= []) andalso
        al_pairp(al_car(B)) andalso
        (al_car(al_car(B)) =:= 'xa-lazy-rt')) of
        true ->
            Res = xa_air_rt_w1n_expand_lazy_tag_cached(al_car(B), Cache),
            Full = al_car(Res),
            R5 = al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(Full))))),
            al_cons(case ((is_list(R5) andalso R5 =/= []) andalso
    al_pairp(al_car(R5)) andalso
    (al_car(al_car(R5)) =:= attrs)) of
    true -> al_cdr(R5);
    false -> R5
end, al_cdr(Res));
        false -> al_cons(B, Cache)
    end.

%% If raw routine body `b` is a lazy marker `((xa-lazy-rt kind it))`, expand and return its full AIR body list.
xa_air_rt_w1n_expand_lazy_body(B) ->
    al_car(xa_air_rt_w1n_expand_lazy_body_cached(B, nil)).

%% Tail loop expanding lazy routine forms in `fs` while building smap and nvecs at most once on demand.
% local
xa_air_rt_w1n_expand_lazy_forms_loop(Fs, Acc, Cache) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Fs),
            Lt = xa_air_rt_w1n_form_lazy_tag(F),
            case (Lt =:= nil orelse Lt =:= []) of
                true -> xa_air_rt_w1n_expand_lazy_forms_loop(al_cdr(Fs), al_cons(F, Acc), Cache);
                false ->
                    Res = xa_air_rt_w1n_expand_lazy_tag_cached(Lt, Cache),
                    xa_air_rt_w1n_expand_lazy_forms_loop(al_cdr(Fs), al_cons(al_car(Res), Acc), al_cdr(Res))
            end
    end.

%% Expand any lazy routine forms in `fs` onto `acc` (reversed) in tail position.
xa_air_rt_w1n_expand_lazy_forms(Fs, Acc) ->
    xa_air_rt_w1n_expand_lazy_forms_loop(Fs, Acc, nil).

%% Numeric AIR routine/sub-form templates (part 1).
% local
xa_air_rt_w1n_ntmpl_1() ->
    [
        [
            0,
            ['__name__', '__slow__', '__body__'],
            [
                routine,
                '__name__',
                [[a, val], [b, val]],
                val,
                [
                    '$x9',
                    [wa, ['val->i64', a], wb, ['val->i64', b]],
                    [
                        'let',
                        [[fa, f64, [f, 0.0]], [fb, f64, [f, 0.0]]],
                        ['$x1', 20, [[wa, fa, '__slow__'], [wb, fb, '__slow__']]],
                        '__body__'
                    ]
                ]
            ]
        ],
        [
            1,
            ['__name__', '__body__'],
            [
                routine,
                '__name__',
                [[a, val], [b, val]],
                val,
                ['let', [[fa, f64, [call, "rt_f64_unbox", a]], [fb, f64, [call, "rt_f64_unbox", b]]], '__body__']
            ]
        ],
        [
            2,
            ['__name__', '__op__'],
            [
                routine,
                '__name__',
                [[a, val]],
                val,
                ['let', [[fa, f64, [call, "rt_f64_unbox", a]]], ['$x27', ['__op__', fa]]]
            ]
        ],
        [
            3,
            ['__name__', '__mode__'],
            [routine, '__name__', [[x, f64]], f64, [tailcall, "rt_soft_f64_round", x, '__mode__']]
        ],
        [
            4,
            ['__name__', '__ty__', '__n__', '__c0__'],
            [
                routine,
                '__name__',
                [[a, '__ty__'], [b, '__ty__'], [c, '__ty__']],
                '__ty__',
                [impl, ['$x1', '__c0__', [['x86-64', '__n__', 0], [wasm32, '__n__', 2], [portable, '__n__', 1]]]]
            ]
        ],
        [
            5,
            ['__name__', '__fn__', '__ty__', '__n__', '__w__'],
            [
                routine,
                '__name__',
                [['$x7', buf]],
                i64,
                [
                    '$x9',
                    [i, 0],
                    [
                        while,
                        ['<', i, '__n__'],
                        [
                            '$x9',
                            [off, ['*', i, '__w__']],
                            [
                                store,
                                '__ty__',
                                ['i64->ptr', buf],
                                off,
                                [
                                    call,
                                    '__fn__',
                                    [load, '__ty__', ['i64->ptr', buf], off],
                                    [load, '__ty__', ['i64->ptr', buf], ['+', off, 16]],
                                    [load, '__ty__', ['i64->ptr', buf], ['+', off, 32]]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ]
                ],
                [ret, buf]
            ]
        ],
        [
            6,
            ['__name__', '__tg__', '__v__', '__ty__', '__fn__'],
            [
                routine,
                '__name__',
                [[s, val], [idx, val]],
                val,
                [
                    '$x9',
                    [ws, ['val->i64', s], wi, ['val->i64', idx]],
                    ['$x11', ['!=', ['and', wi, 7], 0], ['call-void', "rt_err_not_num"], [ret, [nil]]],
                    ['$x11', ['!=', ['and', ws, 7], 5], ['call-void', "rt_err_type"], [ret, [nil]]],
                    [
                        '$x9',
                        [hdr, ['$x6', ['-', ws, 5], 0]],
                        ['$x11', ['!=', ['and', hdr, 248], '__tg__'], ['call-void', "rt_err_type"], [ret, [nil]]],
                        [
                            '$x8',
                            [i, [sar, wi, 3], n, [shr, ['-', [shr, hdr, 8], 8], 3]],
                            ['$x15', ['<', i, 0], i, ['+', i, n]],
                            ['$x11', ['or', ['<', i, 0], ['>=', i, n]], ['call-void', "rt_prim_oob"], [ret, [nil]]],
                            ['$x13', i, [ret, [load, val, ['i64->ptr', ['-', ws, 5]], 8]]],
                            [
                                'let',
                                [['__v__', '__ty__', [load, '__ty__', ['i64->ptr', ['-', ws, 5]], ['+', 8, ['*', i, 8]]]]],
                                [tailcall, '__fn__', '__v__']
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            7,
            ['__name__', '__params__', '__n__', '__fn__', '__a__'],
            [
                routine,
                '__name__',
                '__params__',
                '->',
                [f64],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', '__n__', 1]]],
                [
                    '$x9',
                    [has_avx, ['$x6', ['sym-addr', "rt_has_avx2_fma"], 0]],
                    ['$x16', ['<', '__n__', 16384], '__fn__', ['$x1', 25, '__a__'], 0, '__n__', has_avx],
                    [
                        'let*',
                        [
                            [ch, i64, ['and', [shr, '__n__', 2], -8]],
                            [c0, f64, [call, '__fn__', ['$x1', 25, '__a__'], 0, ch, has_avx]],
                            [c1, f64, [call, '__fn__', ['$x1', 25, '__a__'], ch, ch, has_avx]],
                            [c2, f64, [call, '__fn__', ['$x1', 25, '__a__'], ['*', ch, 2], ch, has_avx]],
                            [s3, i64, ['*', ch, 3]],
                            [c3, f64, [call, '__fn__', ['$x1', 25, '__a__'], s3, ['-', '__n__', s3], has_avx]]
                        ],
                        [ret, [fadd, [fadd, c0, c1], [fadd, c2, c3]]]
                    ]
                ]
            ]
        ],
        [
            8,
            ['__name__', '__a__', '__b__', '__c0__'],
            [
                routine,
                '__name__',
                [['$x7', w0, q]],
                i64,
                ['$x1', 25, '__a__'],
                [
                    '$x8',
                    [lz, [clz, w0], w, [shl, w0, lz], exp2_base, 0, elo, 0, ehi, 0],
                    ['if', ['>=', q, 0], '__b__', '__c0__'],
                    [
                        '$x8',
                        [
                            hi_w,
                            ['$x28', ehi, 3, [shr, elo, 61]],
                            lo_w,
                            [shl, elo, 3],
                            p0_hi,
                            [umulh, w, lo_w],
                            p1_lo,
                            ['*', w, hi_w],
                            p1_hi,
                            [umulh, w, hi_w],
                            mid_sum,
                            ['+', p1_lo, p0_hi],
                            carry,
                            ['$x25', ['u<', mid_sum, p1_lo]],
                            upper,
                            ['+', p1_hi, carry],
                            u_low9,
                            ['and', upper, 511]
                        ],
                        ['$x14', ['and', ['==', u_low9, 511], ['u>=', mid_sum, -16]], -1],
                        ['$x14', ['and', ['==', u_low9, 0], ['u<', mid_sum, 16]], -1],
                        [
                            '$x8',
                            [msb, [shr, upper, 63], bexp, ['$x40', exp2_base, msb, 1075]],
                            ['$x14', ['<=', bexp, 0], -1],
                            [
                                '$x8',
                                [mant, [shr, upper, ['+', 9, msb]], half_bit, ['and', mant, 1]],
                                ['set!', mant, [shr, ['+', mant, half_bit], 1]],
                                ['$x11', ['!=', [shr, mant, 53], 0], ['set!', mant, [shr, mant, 1]], ['$x23', bexp, 1]],
                                ['$x14', ['>=', bexp, 2047], 9218868437227405312],
                                [ret, ['$x28', bexp, 52, ['and', mant, 4503599627370495]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            9,
            ['__name__', '__params__', '__ty__', '__a__', '__ret__'],
            [
                routine,
                '__name__',
                '__params__',
                '->',
                ['__ty__'],
                [attrs, noguard, noreturn],
                '__a__',
                [ret, '__ret__']
            ]
        ],
        [
            10,
            ['__name__', '__params__', '__n__', '__a__', '__body__'],
            [
                routine,
                '__name__',
                '__params__',
                '->',
                [val],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', '__n__', 1]]],
                [
                    'let*',
                    [
                        ['$x2', totb, ['+', 16, ['*', '__n__', 8]], p, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', p]],
                        ['$x1', 25, '__a__']
                    ],
                    ['$x3', pp, 0, ['$x28', totb, 8, 56], 8, '__n__'],
                    ['$x1', 25, '__body__']
                ]
            ]
        ]
    ].

%% Numeric AIR routine/sub-form templates (part 2).
% local
xa_air_rt_w1n_ntmpl_2() ->
    [
        [
            20,
            ['__w__', '__f__', '__slow__'],
            [
                [
                    '$x13',
                    ['and', '__w__', 7],
                    ['set!', '__f__', ['i64->f64', [sar, '__w__', 3]]],
                    [
                        'if',
                        ['and', ['==', ['and', '__w__', 7], 5], ['==', ['$x42', '__w__'], 216]],
                        ['set!', '__f__', [load, f64, ['i64->ptr', ['-', '__w__', 5]], 8]],
                        [tailcall, '__slow__', a, b]
                    ]
                ]
            ]
        ],
        [21, ['__op__'], ['$x27', ['__op__', fa, fb]]],
        [22, ['__op__'], [ret, ['if', ['__op__', fa, fb], ['$alien:sym:true'], [nil]]]],
        [
            23,
            ['__a__', '__n__', '__mode__'],
            [
                [
                    '__a__',
                    [
                        ret,
                        [
                            'bits->f64',
                            [
                                call,
                                "rt_fmx_soft_core",
                                ['f64->bits', a],
                                ['f64->bits', b],
                                ['f64->bits', c],
                                52,
                                '__n__',
                                '__mode__'
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            24,
            ['__a__', '__n__', '__mode__'],
            [
                [
                    '__a__',
                    [
                        ret,
                        [
                            'bits->f32',
                            [
                                trunc,
                                i32,
                                [
                                    call,
                                    "rt_fmx_soft_core",
                                    [zext, i64, ['f32->bits', a]],
                                    [zext, i64, ['f32->bits', b]],
                                    [zext, i64, ['f32->bits', c]],
                                    23,
                                    '__n__',
                                    '__mode__'
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [25, ['__v__'], ['__v__']],
        [
            26,
            ['__a__', '__r1__', '__r2__', '__r3__', '__p1__', '__p2__', '__v__'],
            [
                [
                    '$x2',
                    '__r1__',
                    ['$x19', '__a__', 109951163, 40],
                    '__r2__',
                    ['$x20', '__r1__', ['$x18', '__a__', '__r1__', 10000], 32],
                    '__r3__',
                    ['and', ['$x19', '__r2__', 10486, 20], 545460846719],
                    '__p1__',
                    ['+', [shl, '__r2__', 16], ['*', '__r3__', -6553599]],
                    '__p2__',
                    ['and', ['$x19', '__p1__', 103, 10], 4222189076152335],
                    '__v__',
                    ['$x40', [shl, '__p1__', 8], ['*', '__p2__', -2559], 3472328296227680304]
                ]
            ]
        ],
        [27, ['__a__', '__v__'], [['$x1', 26, [['__a__', sw_h, sw_v, sw_t, sw_w, sw_d, '__v__']]]]],
        [
            33,
            ['__w__', '__fn__'],
            [['$x16', ['or', ['!=', ['and', '__w__', 7], 5], ['!=', ['$x42', '__w__'], 56]], '__fn__', '__w__']]
        ],
        [
            36,
            ['__a__', '__r2__', '__r1__', '__r__'],
            [
                [
                    '$x2',
                    '__r2__',
                    ['*', '__a__', ehi],
                    '__r1__',
                    [umulh, '__a__', ehi],
                    '__r__',
                    ['+', '__r2__', [umulh, '__a__', elo]]
                ]
            ]
        ],
        [
            52,
            ['__a__', '__b__', '__n__'],
            [
                [
                    '$x9',
                    [qvp, '__a__', qvm, '__b__'],
                    ['$x11', ['u>', qvp, qvm], ['$x10', vp, qvp, vm, qvm], ['$x23', jf, '__n__']]
                ]
            ]
        ],
        [
            55,
            ['__fn__', '__tg__', '__len__', '__body__'],
            [
                ['if', ['or', ['u<', 'end', hp], ['u>', 'end', ['hl-get']]], '__fn__'],
                ['hp-set', 'end'],
                [
                    'let',
                    [[p, ptr, ['i64->ptr', hp]]],
                    ['$x3', p, 0, '__tg__', 8, '__len__'],
                    ['$x1', 25, '__body__'],
                    [ret, ['i64->val', ['or', hp, 2]]]
                ]
            ]
        ],
        [63, ['__a__'], [[store, i8, buf, out, '__a__'], ['$x23', out, 1]]],
        [65, ['__a__', '__b__'], [['$x14', ['u>', '__a__', inf], ['or', '__b__', quiet]]]],
        [
            66,
            ['__a__', '__b__'],
            [['$x14', ['and', ['u>', '__a__', inf], ['==', ['and', '__b__', quiet], 0]], ['or', '__b__', quiet]]]
        ],
        [67, ['__a__', '__b__'], [['$x14', ['u>', '__a__', inf], '__b__']]],
        [
            80,
            ['__a__', '__b__', '__c0__', '__c1__', '__op__'],
            [
                [
                    while,
                    ['__a__', k, '__b__'],
                    ['set!', x, ['__c0__', x, '__c1__']],
                    ['set!', k, ['__op__', k, '__b__']]
                ]
            ]
        ]
    ].

%% Symbol shorthand AIR templates (part 1).
% local
xa_air_rt_w1n_stmpl_1() ->
    [
        ['$x4', ['__dp__', '__n__', '__v__'], [store, i8, '__dp__', '__n__', [trunc, i8, '__v__']]],
        ['$x5', ['__p__', '__a__'], [zext, i64, [load, i8, '__p__', '__a__']]],
        ['$x6', ['__p__', '__a__'], [load, i64, ['i64->ptr', '__p__'], '__a__']],
        ['$x14', ['__a__', '__b__'], ['if', '__a__', [ret, '__b__']]],
        ['$x15', ['__a__', '__b__', '__c0__'], ['if', '__a__', ['set!', '__b__', '__c0__']]],
        ['$x17', ['__a__', '__b__', '__c0__'], [shr, [umulh, '__a__', '__b__'], '__c0__']],
        ['$x18', ['__a__', '__b__', '__c0__'], ['-', '__a__', ['*', '__b__', '__c0__']]],
        ['$x19', ['__a__', '__b__', '__c0__'], [shr, ['*', '__a__', '__b__'], '__c0__']],
        ['$x20', ['__a__', '__b__', '__c0__'], ['or', '__a__', [shl, '__b__', '__c0__']]],
        ['$x21', ['__a__', '__b__', '__c0__'], ['and', [shr, '__a__', '__b__'], '__c0__']],
        ['$x22', ['__a__', '__b__', '__c0__'], ['+', ['*', '__a__', '__b__'], '__c0__']],
        ['$x23', ['__v__', '__a__'], ['set!', '__v__', ['+', '__v__', '__a__']]],
        ['$x24', ['__v__', '__a__'], ['set!', '__v__', ['-', '__v__', '__a__']]],
        ['$x25', ['__a__'], [select, '__a__', 1, 0]],
        ['$x27', ['__a__'], [tailcall, "rt_f64_box", '__a__']],
        ['$x28', ['__a__', '__b__', '__c0__'], ['or', [shl, '__a__', '__b__'], '__c0__']],
        ['$x29', ['__p__', '__a__'], [zext, i64, [load, i32, '__p__', '__a__']]],
        ['$x30', ['__a__'], [load, i16, ['i64->ptr', ['+', tbl_i, [shl, '__a__', 1]]], 0]],
        [
            '$x31',
            ['__a__', '__dp__', '__n__'],
            ['let*', [['$x1', 27, [['__a__', d8_w]]]], [store, i64, '__dp__', '__n__', d8_w]]
        ],
        [
            '$x32',
            ['__a__', '__dp__'],
            [
                'if',
                ['u<', '__a__', 100],
                [
                    'if',
                    ['u<', '__a__', 10],
                    ['$x4', '__dp__', 0, ['+', '__a__', 48]],
                    [store, i16, '__dp__', 0, ['$x30', '__a__']]
                ],
                [
                    '$x8',
                    [d4_h, ['$x19', '__a__', 5243, 19], d4_l, ['$x18', '__a__', d4_h, 100]],
                    [
                        'if',
                        ['u<', d4_h, 10],
                        [progn, ['$x4', '__dp__', 0, ['+', d4_h, 48]], [store, i16, '__dp__', 1, ['$x30', d4_l]]],
                        [progn, [store, i16, '__dp__', 0, ['$x30', d4_h]], [store, i16, '__dp__', 2, ['$x30', d4_l]]]
                    ]
                ]
            ]
        ],
        [
            '$x33',
            ['__a__', '__op__'],
            [
                'if',
                ['u<', '__a__', 10000],
                [
                    'if',
                    ['u<', '__a__', 100],
                    ['__op__', ['u<', '__a__', 10], 1, 2],
                    ['__op__', ['u<', '__a__', 1000], 3, 4]
                ],
                [
                    'if',
                    ['u<', '__a__', 1000000],
                    ['__op__', ['u<', '__a__', 100000], 5, 6],
                    ['__op__', ['u<', '__a__', 10000000], 7, 8]
                ]
            ]
        ],
        [
            '$x34',
            ['__a__'],
            [
                'if',
                ['u<', '__a__', 100],
                [select, ['u<', '__a__', 10], 1, 2],
                [select, ['u<', '__a__', 1000], 3, 4]
            ]
        ],
        [
            '$x35',
            ['__r__', '__r1__', '__r2__'],
            ['or', [shr, '__r__', jj], [shl, ['+', '__r1__', ['$x25', ['u<', '__r__', '__r2__']]], sh]]
        ],
        [
            '$x37',
            ['__v__', '__w__'],
            [
                while,
                ['or', ['>', '__v__', 0], ['==', '__w__', 24]],
                [
                    '$x9',
                    [q, ['$x17', '__v__', m10, 3]],
                    ['$x24', '__w__', 1],
                    ['$x4', digs, '__w__', ['+', ['$x18', '__v__', q, 10], 48]],
                    ['set!', '__v__', q]
                ]
            ]
        ],
        [
            '$x39',
            ['__fn__', '__n__', '__body__'],
            [
                '$x8',
                [cur, ['hp-get'], nxt, ['+', cur, totb]],
                ['if', ['or', ['u<', nxt, cur], ['u>', nxt, ['hl-get']]], '__fn__'],
                ['hp-set', nxt],
                ['$x3', ['i64->ptr', cur], 0, ['$x28', totb, 8, 56], 8, '__n__'],
                ['$x1', 25, '__body__']
            ]
        ],
        ['$x40', ['__a__', '__b__', '__c0__'], ['+', ['+', '__a__', '__b__'], '__c0__']],
        ['$x42', ['__w__'], ['and', ['$x6', ['-', '__w__', 5], 0], 248]],
        ['$x45', ['__p__', '__a__', '__v__'], [store, i64, ['i64->ptr', '__p__'], '__a__', '__v__']],
        ['$x48', ['__p__', '__a__', '__v__'], ['store-rel', i64, ['i64->ptr', '__p__'], '__a__', '__v__']],
        ['$x50', ['__p__', '__a__', '__v__'], [store, val, ['i64->ptr', '__p__'], '__a__', '__v__']],
        ['$x51', ['__p__', '__a__', '__v__'], [store, i32, ['i64->ptr', '__p__'], '__a__', '__v__']]
    ].

%% Compact f64 ops and u64 format routines (part 1).
% local
xa_air_rt_w1n_grpa_1() ->
    [
        [routine, "rt_b_f64_add", 0, "rt_w1n_f64_add_slow", ['$x0', 21, fadd]],
        [routine, "rt_w1n_f64_add_slow", 1, ['$x0', 21, fadd]],
        [routine, "rt_b_f64_sub", 0, "rt_w1n_f64_sub_slow", ['$x0', 21, fsub]],
        [routine, "rt_w1n_f64_sub_slow", 1, ['$x0', 21, fsub]],
        [routine, "rt_b_f64_mul", 0, "rt_w1n_f64_mul_slow", ['$x0', 21, fmul]],
        [routine, "rt_w1n_f64_mul_slow", 1, ['$x0', 21, fmul]],
        [routine, "rt_b_f64_div", 0, "rt_w1n_f64_div_slow", ['$x0', 21, fdiv]],
        [routine, "rt_w1n_f64_div_slow", 1, ['$x0', 21, fdiv]],
        [routine, "rt_b_f64_lt", 0, "rt_w1n_f64_lt_slow", ['$x0', 22, 'f<']],
        [routine, "rt_w1n_f64_lt_slow", 1, ['$x0', 22, 'f<']],
        [routine, "rt_b_f64_gt", 0, "rt_w1n_f64_gt_slow", ['$x0', 22, 'f>']],
        [routine, "rt_w1n_f64_gt_slow", 1, ['$x0', 22, 'f>']],
        [routine, "rt_b_f64_eq", 0, "rt_w1n_f64_eq_slow", ['$x0', 22, 'f==']],
        [routine, "rt_w1n_f64_eq_slow", 1, ['$x0', 22, 'f==']],
        [
            routine,
            "rt_b_f64_vec_sum_u",
            [[v, val]],
            f64,
            [
                'let',
                [[w, i64, ['val->i64', v]]],
                ['$x1', 33, [[w, "rt_w1n_err_not_f64v_f64"]]],
                [
                    'let',
                    [[n, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 8]]],
                    ['$x16', ['or', ['>=', n, 16384], ['==', ['tc-load', sandbox], 2]], "rt_w1n_f64_sum_u_big", v, n],
                    [
                        tailcall,
                        "rt_w1d_f64_sum_chunk",
                        v,
                        0,
                        n,
                        [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0]
                    ]
                ]
            ]
        ],
        [routine, "rt_w1n_f64_sum_u_big", 7, [[v, val], [n, i64]], n, "rt_w1d_f64_sum_chunk", [[v]]],
        [
            routine,
            "rt_b_f64_vec_dot_u",
            [[a, val], [b, val]],
            f64,
            [
                '$x9',
                [wa, ['val->i64', a], wb, ['val->i64', b]],
                ['$x1', 33, [[wa, "rt_w1n_err_not_f64v_f64"], [wb, "rt_w1n_err_not_f64v_f64"]]],
                [
                    'let',
                    [[na, i64, [load, i64, ['i64->ptr', ['-', wa, 5]], 8]]],
                    ['$x16', ['!=', na, [load, i64, ['i64->ptr', ['-', wb, 5]], 8]], "rt_w1n_prim_oob_f64"],
                    [
                        '$x16',
                        ['or', ['>=', na, 16384], ['==', ['tc-load', sandbox], 2]],
                        "rt_w1n_f64_dot_u_big",
                        a,
                        b,
                        na
                    ],
                    [
                        tailcall,
                        "rt_w1d_f64_dot_chunk",
                        a,
                        b,
                        0,
                        na,
                        [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1n_f64_dot_u_big",
            7,
            [[a, val], [b, val], [na, i64]],
            na,
            "rt_w1d_f64_dot_chunk",
            [[a], [b]]
        ],
        [
            routine,
            "rt_w1n_err_not_f64v_f64",
            9,
            [[w, i64]],
            f64,
            ['call-void', "rt_err_not_f64v", w],
            [f, 0.0]
        ],
        [routine, "rt_w1n_prim_oob_f64", 9, nil, f64, ['call-void', "rt_prim_oob"], [f, 0.0]],
        [routine, "rt_w1n_err_not_f64_val", 9, [[w, i64]], val, ['call-void', "rt_err_not_f64", w], [nil]],
        [
            routine,
            "rt_b_f64_vec_axpy_u",
            [[sc, f64], [x, val], [y, val]],
            val,
            [
                '$x9',
                [wx, ['val->i64', x], wy, ['val->i64', y]],
                ['$x1', 33, [[wx, "rt_w1d_err_not_f64v_val"], [wy, "rt_w1d_err_not_f64v_val"]]],
                [
                    '$x9',
                    [nx, [load, i64, ['i64->ptr', ['-', wx, 5]], 8]],
                    ['$x16', ['!=', nx, ['$x6', ['-', wy, 5], 8]], "rt_prim_oob_val"],
                    ['$x16', ['==', ['tc-load', sandbox], 2], "rt_w1n_f64_vec_axpy_u_slow", sc, x, y, nx],
                    [
                        '$x8',
                        [totb, ['+', 16, [shl, nx, 3]], cur, ['hp-get'], nxt, ['+', cur, totb]],
                        [
                            '$x16',
                            ['or', ['u<', nxt, cur], ['u>', nxt, ['hl-get']]],
                            "rt_w1n_f64_vec_axpy_u_slow",
                            sc,
                            x,
                            y,
                            nx
                        ],
                        ['hp-set', nxt],
                        ['$x3', ['i64->ptr', cur], 0, ['or', [shl, totb, 8], 56], 8, nx],
                        [
                            'let',
                            [[has_avx, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0]]],
                            [
                                tailcall,
                                "rt_w1d_f64_axpy_lanes",
                                ['+', cur, 16],
                                ['+', wx, 11],
                                ['+', wy, 11],
                                ['if', ['!=', has_avx, 0], [shr, nx, 2], 0],
                                ['if', ['!=', has_avx, 0], ['and', nx, 3], nx],
                                sc,
                                ['i64->val', ['or', cur, 5]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1n_f64_vec_axpy_u_slow",
            10,
            [[sc, f64], [x, val], [y, val], [nx, i64]],
            nx,
            [[[has_avx, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0]]]],
            [
                [
                    [
                        tailcall,
                        "rt_w1d_f64_axpy_lanes",
                        ['+', p, 16],
                        ['+', ['val->i64', x], 11],
                        ['+', ['val->i64', y], 11],
                        ['if', ['!=', has_avx, 0], [shr, nx, 2], 0],
                        ['if', ['!=', has_avx, 0], ['and', nx, 3], nx],
                        sc,
                        ['i64->val', ['or', p, 5]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_fbip_f64_vec_axpy_u",
            [[sc, f64], [x, val], [y, val]],
            val,
            ['$x16', ['==', ['tc-load', sandbox], 2], "rt_b_f64_vec_axpy_u", sc, x, y],
            [
                '$x9',
                [wx, ['val->i64', x], wy, ['val->i64', y]],
                ['$x1', 33, [[wx, "rt_w1d_err_not_f64v_val"], [wy, "rt_w1d_err_not_f64v_val"]]],
                [
                    '$x8',
                    [
                        oy,
                        ['-', wy, 5],
                        ns,
                        ['tc-load', 'nursery-start'],
                        ab,
                        ['tc-load', 'arena-base'],
                        ne,
                        ['tc-load', 'nursery-end'],
                        lo,
                        [select, ['u<', ns, ab], ab, ns]
                    ],
                    [
                        '$x16',
                        [
                            'and',
                            ['or', ['u<', oy, lo], ['u>=', oy, ne]],
                            [
                                'or',
                                ['!=', ab, 0],
                                ['!=', ['tc-load', 'arena-depth'], 0],
                                ['and', ['!=', ['tc-load', sandbox], 0], ['!=', ['tc-load', sandbox], 3]],
                                ['u<', oy, ['tc-load', 'old-start']],
                                ['u>=', oy, ['tc-load', 'old-bump']]
                            ]
                        ],
                        "rt_b_f64_vec_axpy_u",
                        sc,
                        x,
                        y
                    ],
                    [
                        '$x9',
                        [
                            nx,
                            [load, i64, ['i64->ptr', ['-', wx, 5]], 8],
                            has_avx,
                            [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0]
                        ],
                        ['$x16', ['!=', nx, ['$x6', oy, 8]], "rt_prim_oob_val"],
                        [
                            tailcall,
                            "rt_w1d_f64_axpy_lanes",
                            ['+', wy, 11],
                            ['+', wx, 11],
                            ['+', wy, 11],
                            ['if', ['!=', has_avx, 0], [shr, nx, 2], 0],
                            ['if', ['!=', has_avx, 0], ['and', nx, 3], nx],
                            sc,
                            y
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_f64_vec_scale_u",
            [[v, val], [sc, f64]],
            '->',
            [val],
            [
                'let',
                [[wv, i64, ['val->i64', v]]],
                ['$x1', 33, [[wv, "rt_w1d_err_not_f64v_val"]]],
                [
                    '$x8',
                    [n, [load, i64, ['i64->ptr', ['-', wv, 5]], 8], totb, ['+', 16, [shl, n, 3]]],
                    ['$x16', ['==', ['tc-load', sandbox], 2], "rt_w1n_f64_vec_scale_u_slow", v, sc, n],
                    [
                        '$x39',
                        [tailcall, "rt_w1n_f64_vec_scale_u_slow", v, sc, n],
                        n,
                        [
                            [['call-void', "rt_w1d_f64_scale_lanes", ['+', cur, 16], ['+', wv, 11], n, sc]],
                            [[ret, ['i64->val', ['or', cur, 5]]]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Compact f64 ops and u64 format routines (part 2).
% local
xa_air_rt_w1n_grpa_2() ->
    [
        [
            routine,
            "rt_w1n_f64_vec_scale_u_slow",
            10,
            [[v, val], [sc, f64], [n, i64]],
            n,
            nil,
            [
                [['call-void', "rt_w1d_f64_scale_lanes", ['+', p, 16], ['+', ['val->i64', v], 11], n, sc]],
                [[ret, ['i64->val', ['or', p, 5]]]]
            ]
        ],
        [
            routine,
            "rt_w1n_fmt_u64_d8",
            [['$x7', u, neg]],
            val,
            [
                'if',
                ['u<', u, 1000000],
                [
                    '$x8',
                    [
                        tbl_i,
                        ['+', ['val->i64', [data, "rt_d_digits100"]], 14],
                        q,
                        ['$x19', u, 109951163, 40],
                        r,
                        ['$x18', u, q, 10000],
                        rhi,
                        ['$x19', r, 5243, 19],
                        rlo,
                        ['$x18', r, rhi, 100],
                        lo4,
                        ['$x20', [zext, i64, ['$x30', rhi]], [zext, i64, ['$x30', rlo]], 16],
                        out_d,
                        0,
                        slen,
                        0
                    ],
                    [
                        'if',
                        ['u<', q, 10],
                        [progn, ['$x10', out_d, ['$x20', ['+', q, 48], lo4, 8], slen, 5]],
                        [
                            progn,
                            [
                                '$x10',
                                out_d,
                                ['$x20', [zext, i64, [load, i16, ['i64->ptr', ['+', tbl_i, [shl, q, 1]]], 0]], lo4, 16],
                                slen,
                                6
                            ]
                        ]
                    ],
                    ['$x12', neg, [progn, ['set!', out_d, ['$x28', out_d, 8, 45]], ['$x23', slen, 1]]],
                    [
                        '$x8',
                        [hp, ['hp-get'], 'end', ['+', hp, 24]],
                        [
                            '$x1',
                            55,
                            [[[tailcall, "rt_w1n_fmt_short_slow", out_d, slen], 6160, slen, [[[store, i64, p, 16, out_d]]]]]
                        ]
                    ]
                ],
                [
                    'let*',
                    [['$x1', 27, [[u, sw_o]]]],
                    [
                        'if',
                        ['u<', u, 10000000],
                        [
                            '$x9',
                            [digits, [shr, sw_o, 8], hp, ['hp-get']],
                            [
                                '$x13',
                                neg,
                                [
                                    'let',
                                    [['end', i64, ['+', hp, 24]]],
                                    [
                                        '$x1',
                                        55,
                                        [[[tailcall, "rt_w1n_fmt_short_slow", digits, 7], 6160, 7, [[[store, i64, p, 16, digits]]]]]
                                    ]
                                ],
                                [
                                    '$x9',
                                    [out_d, ['or', [shl, digits, 8], 45], 'end', ['+', hp, 32]],
                                    [
                                        '$x1',
                                        55,
                                        [
                                            [
                                                [tailcall, "rt_w1n_fmt_short_slow", out_d, 8],
                                                8208,
                                                8,
                                                [[[store, i64, p, 16, out_d]], [[store, i64, p, 24, 0]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            '$x8',
                            [hp, ['hp-get'], 'end', ['+', hp, 32]],
                            [
                                '$x13',
                                neg,
                                [
                                    progn,
                                    [
                                        '$x1',
                                        55,
                                        [
                                            [
                                                [tailcall, "rt_w1n_fmt_short_slow", sw_o, 8],
                                                8208,
                                                8,
                                                [[[store, i64, p, 16, sw_o]], [[store, i64, p, 24, 0]]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    progn,
                                    [
                                        '$x1',
                                        55,
                                        [
                                            [
                                                [tailcall, "rt_w1n_fmt_neg8_slow", sw_o],
                                                8208,
                                                9,
                                                [[[store, i64, p, 24, 0]], [[store, i8, p, 16, [trunc, i8, 45]]], [[store, i64, p, 17, sw_o]]]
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
            "rt_w1n_fmt_u64_long",
            [['$x7', u, neg]],
            val,
            [
                '$x8',
                [q1, ['$x17', u, -6067343680855748867, 26], r0, ['-', u, ['*', q1, 100000000]]],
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
                    '$x8',
                    [hi_len, ['$x34', q1], tot_len, ['$x40', hi_len, 8, neg], hp, ['hp-get'], 'end', ['+', hp, 32]],
                    [
                        '$x16',
                        ['or', ['u<', 'end', hp], ['u>', 'end', ['hl-get']]],
                        "rt_w1n_fmt_d16_slow",
                        q1,
                        r0,
                        hi_len,
                        neg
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
                        ['$x3', p, 0, 8208, 8, tot_len, 24, 0],
                        ['if', ['!=', neg, 0], [store, i8, p, 16, [trunc, i8, 45]]],
                        ['$x32', q1, p0],
                        ['$x31', r0, dst, 0],
                        [ret, ['i64->val', ['or', hp, 2]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1n_fmt_u64_d16",
            [['$x7', q1, r0, neg]],
            val,
            [
                '$x8',
                [
                    qa,
                    ['$x19', q1, 109951163, 40],
                    qb,
                    ['$x18', q1, qa, 10000],
                    qal,
                    ['$x34', qa],
                    tot_len,
                    ['$x40', qal, 12, neg],
                    totb,
                    [select, ['u<=', tot_len, 15], 32, 40],
                    hp,
                    ['hp-get'],
                    'end',
                    ['+', hp, totb]
                ],
                [
                    '$x16',
                    ['or', ['u<', 'end', hp], ['u>', 'end', ['hl-get']]],
                    "rt_w1n_fmt_d16_slow",
                    q1,
                    r0,
                    ['+', qal, 4],
                    neg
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
                    ['$x3', p, 0, ['or', [shl, totb, 8], 16], 8, tot_len, ['-', totb, 8], 0],
                    ['if', ['!=', neg, 0], [store, i8, p, 16, [trunc, i8, 45]]],
                    ['$x32', qa, p0],
                    [
                        '$x8',
                        [qbh, ['$x19', qb, 5243, 19], qbl, ['$x18', qb, qbh, 100]],
                        [store, i16, pb, 0, ['$x30', qbh]],
                        [store, i16, pb, 2, ['$x30', qbl]]
                    ],
                    ['$x31', r0, pb, 4],
                    [ret, ['i64->val', ['or', hp, 2]]]
                ]
            ]
        ]
    ].

%% Compact f64 ops and u64 format routines (part 3).
% local
xa_air_rt_w1n_grpa_3() ->
    [
        [
            routine,
            "rt_w1n_fmt_u64_d20",
            [['$x7', q1, r0, neg]],
            val,
            [
                '$x8',
                [
                    q2,
                    [shr, [umulh, q1, -6067343680855748867], 26],
                    r1,
                    ['$x18', q1, q2, 100000000],
                    tlen,
                    ['$x34', q2],
                    tot_len,
                    ['$x40', tlen, 16, neg],
                    hp,
                    ['hp-get'],
                    'end',
                    ['+', hp, 40]
                ],
                [
                    '$x16',
                    ['or', ['u<', 'end', hp], ['u>', 'end', ['hl-get']]],
                    "rt_w1n_fmt_d20_slow",
                    q2,
                    r1,
                    r0,
                    tlen,
                    neg
                ],
                ['hp-set', 'end'],
                [
                    'let*',
                    [[p, ptr, ['i64->ptr', hp]], [p0, ptr, ['ptr+', p, ['+', 16, neg]]], [dst, ptr, ['ptr+', p0, tlen]]],
                    ['$x3', p, 0, 10256, 8, tot_len, 32, 0],
                    ['if', ['!=', neg, 0], [store, i8, p, 16, [trunc, i8, 45]]],
                    [
                        'let',
                        [[tbl_i, i64, ['+', ['val->i64', [data, "rt_d_digits100"]], 14]]],
                        ['$x32', q2, p0],
                        ['$x31', r1, dst, 0],
                        ['$x31', r0, dst, 8]
                    ],
                    [ret, ['i64->val', ['or', hp, 2]]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1n_fmt_d16_slow",
            [['$x7', q1, r0, hi_len, neg]],
            '->',
            [val],
            [
                'let*',
                [
                    [tot_len, i64, ['$x40', hi_len, 8, neg]],
                    [s, val, [call, "rt_str_alloc", tot_len]],
                    [p, ptr, ['i64->ptr', ['-', ['val->i64', s], 2]]],
                    [p0, ptr, ['ptr+', p, ['+', 16, neg]]],
                    [tbl_i, i64, ['+', ['val->i64', [data, "rt_d_digits100"]], 14]]
                ],
                ['if', ['!=', neg, 0], [store, i8, p, 16, [trunc, i8, 45]]],
                [
                    'if',
                    ['u<', q1, 10000],
                    ['$x32', q1, p0],
                    [
                        'let*',
                        [
                            [
                                '$x2',
                                qa,
                                ['$x19', q1, 109951163, 40],
                                qb,
                                ['$x18', q1, qa, 10000],
                                qbh,
                                ['$x19', qb, 5243, 19],
                                qbl,
                                ['$x18', qb, qbh, 100]
                            ],
                            [pb, ptr, ['ptr+', p0, ['-', hi_len, 4]]]
                        ],
                        ['$x32', qa, p0],
                        [store, i16, pb, 0, ['$x30', qbh]],
                        [store, i16, pb, 2, ['$x30', qbl]]
                    ]
                ],
                ['$x31', r0, ['ptr+', p0, hi_len], 0],
                [ret, s]
            ]
        ],
        [
            routine,
            "rt_w1n_fmt_d20_slow",
            [['$x7', q2, r1, r0, tlen, neg]],
            '->',
            [val],
            [
                'let*',
                [
                    [tot_len, i64, ['$x40', tlen, 16, neg]],
                    [s, val, [call, "rt_str_alloc", tot_len]],
                    [p, ptr, ['i64->ptr', ['-', ['val->i64', s], 2]]],
                    [p0, ptr, ['ptr+', p, ['+', 16, neg]]],
                    [dst, ptr, ['ptr+', p0, tlen]],
                    [tbl_i, i64, ['+', ['val->i64', [data, "rt_d_digits100"]], 14]]
                ],
                ['if', ['!=', neg, 0], [store, i8, p, 16, [trunc, i8, 45]]],
                ['$x32', q2, p0],
                ['$x31', r1, dst, 0],
                ['$x31', r0, dst, 8],
                [ret, s]
            ]
        ]
    ].

%% Compact Ryu formatting routines (part 1).
% local
xa_air_rt_w1n_grpb_1() ->
    [
        [
            routine,
            "rt_ryu_format",
            [['$x7', abs_bits, sign], [buf, ptr]],
            i64,
            [
                '$x9',
                [ieee_exp, [shr, abs_bits, 52]],
                ['$x16', ['u>=', ['-', ieee_exp, 872], 421], "rt_ryu", abs_bits, sign, buf],
                [
                    '$x8',
                    [
                        ieee_mant,
                        ['and', abs_bits, 4503599627370495],
                        m2,
                        ['or', ieee_mant, 4503599627370496],
                        e2,
                        ['-', ieee_exp, 1077],
                        mm_shift,
                        [select, ['!=', ieee_mant, 0], 1, 0],
                        even,
                        ['xor', ['and', ieee_mant, 1], 1],
                        mv,
                        [shl, m2, 2],
                        ix,
                        0,
                        tbl,
                        0,
                        jf,
                        ['$x28', sign, 8, ['$x20', [shl, even, 9], mm_shift, 13]]
                    ],
                    [
                        'if',
                        ['>=', e2, 0],
                        [
                            '$x9',
                            [q, ['-', ['$x19', e2, 78913, 18], [select, ['>', e2, 3], 1, 0]]],
                            [
                                '$x10',
                                ix,
                                q,
                                tbl,
                                ['val->i64', [data, "rt_d_w1n_ryu_hot_inv"]],
                                jf,
                                ['or', jf, ['$x20', ['+', ['-', ['+', ['$x19', q, 1217359, 19], q], e2], 61], q, 16]]
                            ],
                            [
                                'if',
                                ['<=', q, 21],
                                [
                                    'let*',
                                    [
                                        [dp, ptr, ['ptr+', ['i64->ptr', ['val->i64', [data, "rt_d_w1n_p5div"]]], [shl, q, 4]]],
                                        ['$x2', inv, [load, i64, dp, 0], lim, [load, i64, dp, 8]]
                                    ],
                                    [
                                        'if',
                                        ['u<=', ['*', mv, -3689348814741910323], 3689348814741910323],
                                        ['$x15', ['u<=', ['*', mv, inv], lim], jf, ['or', jf, 1024]],
                                        [
                                            '$x12',
                                            even,
                                            ['$x15', ['u<=', ['*', ['-', mv, ['+', 1, mm_shift]], inv], lim], jf, ['or', jf, 2048]],
                                            ['$x15', ['u<=', ['*', ['+', mv, 2], inv], lim], jf, ['or', jf, 4096]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            '$x8',
                            [
                                ae2,
                                ['-', 0, e2],
                                q,
                                ['-', ['$x19', ae2, 732923, 20], [select, ['>', ae2, 1], 1, 0]],
                                ii,
                                ['-', ae2, q]
                            ],
                            [
                                '$x10',
                                ix,
                                ii,
                                tbl,
                                ['val->i64', [data, "rt_d_w1n_ryu_hot_pos"]],
                                jf,
                                ['or', jf, ['$x20', ['+', ['-', q, ['$x19', ii, 1217359, 19]], 60], ['+', q, e2], 16]]
                            ],
                            [
                                'if',
                                ['<=', q, 1],
                                ['set!', jf, ['or', jf, [select, ['!=', even, 0], 3072, 5120]]],
                                ['if', ['<', q, 63], ['$x13', ['and', mv, ['-', [shl, 1, q], 1]], ['set!', jf, ['or', jf, 1024]]]]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [ep, ptr, ['ptr+', ['i64->ptr', tbl], [shl, ix, 4]]],
                            ['$x2', elo, [load, i64, ep, 0], ehi, [load, i64, ep, 8], jj, ['and', jf, 63], sh, ['-', 64, jj]],
                            ['$x1', 36, [[mv, rl, rh, rm]]],
                            ['$x2', vr, ['$x35', rm, rh, rl], mp, ['+', mv, 2]],
                            ['$x1', 36, [[mp, pl, ph, pm]]],
                            [
                                '$x2',
                                vp,
                                ['-', ['$x35', pm, ph, pl], ['$x21', jf, 12, 1]],
                                mn,
                                ['-', mv, ['+', 1, ['$x21', jf, 13, 1]]]
                            ],
                            ['$x1', 36, [[mn, nl, nh, nm]]]
                        ],
                        [tailcall, "rt_w1n_ryu_shorten", vr, vp, ['$x35', nm, nh, nl], jf, buf]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ryu",
            [['$x7', abs_bits, sign], [buf, ptr]],
            i64,
            [
                '$x8',
                [
                    ieee_exp,
                    [shr, abs_bits, 52],
                    ieee_mant,
                    ['and', abs_bits, 4503599627370495],
                    m2,
                    [select, ['==', ieee_exp, 0], ieee_mant, ['or', ieee_mant, 4503599627370496]],
                    e2,
                    ['-', [select, ['==', ieee_exp, 0], 1, ieee_exp], 1077],
                    mm_shift,
                    [select, ['or', ['!=', ieee_mant, 0], ['u<=', ieee_exp, 1]], 1, 0],
                    even,
                    ['xor', ['and', ieee_mant, 1], 1],
                    mv,
                    [shl, m2, 2],
                    ix,
                    0,
                    jf,
                    ['$x28', sign, 8, ['$x20', [shl, even, 9], mm_shift, 13]]
                ],
                [
                    'if',
                    ['>=', e2, 0],
                    [
                        '$x9',
                        [q, ['-', ['$x19', e2, 78913, 18], [select, ['>', e2, 3], 1, 0]]],
                        [
                            '$x10',
                            ix,
                            q,
                            jf,
                            ['or', jf, ['$x20', ['+', ['-', ['+', ['$x19', q, 1217359, 19], q], e2], 61], q, 16]]
                        ],
                        [
                            'if',
                            ['<=', q, 21],
                            [
                                'let*',
                                [
                                    [dp, ptr, ['ptr+', ['i64->ptr', ['val->i64', [data, "rt_d_w1n_p5div"]]], [shl, q, 4]]],
                                    ['$x2', inv, [load, i64, dp, 0], lim, [load, i64, dp, 8]]
                                ],
                                [
                                    'if',
                                    ['u<=', ['*', mv, -3689348814741910323], 3689348814741910323],
                                    ['$x15', ['u<=', ['*', mv, inv], lim], jf, ['or', jf, 1024]],
                                    [
                                        '$x12',
                                        even,
                                        ['$x15', ['u<=', ['*', ['-', mv, ['+', 1, mm_shift]], inv], lim], jf, ['or', jf, 2048]],
                                        ['$x15', ['u<=', ['*', ['+', mv, 2], inv], lim], jf, ['or', jf, 4096]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        '$x8',
                        [
                            ae2,
                            ['-', 0, e2],
                            q,
                            ['-', ['$x19', ae2, 732923, 20], [select, ['>', ae2, 1], 1, 0]],
                            ii,
                            ['-', ae2, q]
                        ],
                        [
                            '$x10',
                            ix,
                            ii,
                            jf,
                            ['or', jf, ['$x20', ['+', ['-', q, ['$x19', ii, 1217359, 19]], 60], ['+', q, e2], 16]]
                        ],
                        [
                            'if',
                            ['<=', q, 1],
                            ['set!', jf, ['or', jf, [select, ['!=', even, 0], 3072, 5120]]],
                            ['if', ['<', q, 63], ['$x13', ['and', mv, ['-', [shl, 1, q], 1]], ['set!', jf, ['or', jf, 1024]]]]
                        ]
                    ]
                ],
                [
                    'let-mv',
                    [[elo, i64], [ehi, i64]],
                    [call, "rt_ryu_ent_mv", ix, [select, ['>=', e2, 0], 1, 0]],
                    [
                        'let*',
                        [
                            ['$x2', jj, ['and', jf, 63], sh, ['-', 64, jj]],
                            ['$x1', 36, [[mv, rl, rh, rm]]],
                            ['$x2', vr, ['$x35', rm, rh, rl], mp, ['+', mv, 2]],
                            ['$x1', 36, [[mp, pl, ph, pm]]],
                            [
                                '$x2',
                                vp,
                                ['-', ['$x35', pm, ph, pl], ['$x21', jf, 12, 1]],
                                mn,
                                ['-', mv, ['+', 1, ['$x21', jf, 13, 1]]]
                            ],
                            ['$x1', 36, [[mn, nl, nh, nm]]]
                        ],
                        [tailcall, "rt_w1n_ryu_shorten", vr, vp, ['$x35', nm, nh, nl], jf, buf]
                    ]
                ]
            ]
        ]
    ].

%% Compact Ryu formatting routines (part 2).
% local
xa_air_rt_w1n_grpb_2() ->
    [
        [
            routine,
            "rt_ryu_emit_digits",
            [['$x7', vr, e10_tot, sign], [buf, ptr]],
            i64,
            ['$x16', ['u>=', vr, 100000000], "rt_w1n_ryu_emit_long", vr, e10_tot, sign, buf],
            [
                '$x8',
                [olen, ['$x33', vr, select], exp, ['-', ['+', e10_tot, olen], 1]],
                ['$x16', ['u>=', ['+', exp, 4], 19], "rt_w1n_ryu_emit_sci", vr, olen, exp, sign, buf],
                [
                    'let*',
                    [[p, ptr, ['ptr+', buf, sign]], ['$x1', 27, [[vr, sw_o]]]],
                    [
                        'if',
                        ['u<', exp, 15],
                        [
                            '$x9',
                            [int_d, ['+', exp, 1]],
                            [
                                'if',
                                ['u<=', olen, int_d],
                                [
                                    progn,
                                    ['$x3', p, ['-', olen, 8], sw_o, olen, 3472328296227680304, ['+', olen, 8], 3472328296227680304],
                                    [store, i16, p, int_d, [trunc, i16, 12334]],
                                    ['$x12', sign, [store, i8, buf, 0, [trunc, i8, 45]]],
                                    [ret, ['$x40', sign, int_d, 2]]
                                ],
                                [
                                    '$x9',
                                    [d0, [shr, sw_o, [shl, ['-', 8, olen], 3]]],
                                    ['$x3', p, 0, d0, ['+', int_d, 1], [shr, d0, [shl, int_d, 3]]],
                                    ['$x4', p, int_d, 46],
                                    ['$x12', sign, [store, i8, buf, 0, [trunc, i8, 45]]],
                                    [ret, ['$x40', sign, olen, 1]]
                                ]
                            ]
                        ],
                        [
                            progn,
                            ['$x3', p, 0, 3472328296227680304, ['-', ['-', ['+', olen, 1], exp], 8], sw_o],
                            [store, i16, p, 0, [trunc, i16, 11824]],
                            ['$x12', sign, [store, i8, buf, 0, [trunc, i8, 45]]],
                            [ret, ['-', ['$x40', sign, olen, 1], exp]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1n_ryu_emit_sci",
            [['$x7', vr, olen, exp, sign], [buf, ptr]],
            i64,
            [
                'let*',
                [
                    [p, ptr, ['ptr+', buf, sign]],
                    [
                        '$x2',
                        kk,
                        [select, ['==', olen, 1], 2, olen],
                        xx,
                        [select, ['==', olen, 1], ['*', vr, 10], vr],
                        aexp,
                        [select, ['<', exp, 0], ['-', 0, exp], exp],
                        ew,
                        ['$x20', 101, [select, ['<', exp, 0], 45, 43], 8],
                        el,
                        3
                    ]
                ],
                [
                    'if',
                    ['u<', aexp, 10],
                    ['set!', ew, ['$x20', ew, ['+', aexp, 48], 16]],
                    [
                        'if',
                        ['u<', aexp, 100],
                        [
                            '$x9',
                            [true, ['$x19', aexp, 103, 10]],
                            [
                                '$x10',
                                ew,
                                ['or', ew, ['$x20', [shl, ['+', true, 48], 16], ['+', ['$x18', aexp, true, 10], 48], 24]],
                                el,
                                4
                            ]
                        ],
                        [
                            '$x8',
                            [h, ['$x19', aexp, 5243, 19], r, ['$x18', aexp, h, 100], true, ['$x19', r, 103, 10]],
                            [
                                '$x10',
                                ew,
                                [
                                    'or',
                                    ew,
                                    [
                                        '$x28',
                                        ['+', h, 48],
                                        16,
                                        ['$x20', [shl, ['+', true, 48], 24], ['+', ['$x18', r, true, 10], 48], 32]
                                    ]
                                ],
                                el,
                                5
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [['$x2', rx, xx, rk, kk], [re, ptr, ['ptr+', p, ['+', kk, 1]]]],
                    [
                        while,
                        ['>', rk, 0],
                        [
                            'let*',
                            [
                                ['$x2', q, ['$x17', rx, -6067343680855748867, 26], rr, ['$x18', rx, q, 100000000]],
                                ['$x1', 27, [[rr, dw]]]
                            ],
                            [store, i64, re, -8, dw],
                            ['$x10', rx, q, re, ['ptr+', re, -8]],
                            ['$x24', rk, 8]
                        ]
                    ]
                ],
                [store, i16, p, 0, [trunc, i16, ['or', [zext, i64, [load, i8, p, 1]], 11776]]],
                [store, i64, p, ['+', kk, 1], ew],
                ['$x12', sign, [store, i8, buf, 0, [trunc, i8, 45]]],
                [ret, ['$x40', ['+', sign, kk], 1, el]]
            ]
        ],
        [
            routine,
            "rt_w1n_ryu_emit_long",
            [['$x7', vr, e10_tot, sign], [buf, ptr]],
            i64,
            [
                '$x8',
                [hi, ['$x17', vr, -6067343680855748867, 26], lo, ['-', vr, ['*', hi, 100000000]]],
                ['$x16', ['u>=', hi, 100000000], "rt_w1n_ryu_emit_d17", vr, hi, lo, e10_tot, sign, buf],
                [
                    '$x8',
                    [hi_len, ['$x33', hi, select], olen, ['+', hi_len, 8], exp, ['-', ['+', e10_tot, olen], 1]],
                    ['$x16', ['u>=', ['+', exp, 4], 19], "rt_w1n_ryu_emit_sci", vr, olen, exp, sign, buf],
                    [
                        'let*',
                        [
                            [p, ptr, ['ptr+', buf, sign]],
                            ['$x1', 26, [[hi, h1, hv, ht, hw, hd, sw_hi]]],
                            [d_hi, i64, [shr, sw_hi, [shl, ['-', 8, hi_len], 3]]],
                            ['$x1', 26, [[lo, l1, lv, lt, lw, ld, sw_lo]]]
                        ],
                        [
                            'if',
                            ['u<', exp, 15],
                            [
                                '$x9',
                                [int_d, ['+', exp, 1]],
                                [
                                    'if',
                                    ['u<=', olen, int_d],
                                    [
                                        progn,
                                        ['$x3', p, 0, d_hi, hi_len, sw_lo, olen, 3472328296227680304],
                                        [store, i16, p, int_d, [trunc, i16, 12334]],
                                        ['$x12', sign, [store, i8, buf, 0, [trunc, i8, 45]]],
                                        [ret, ['$x40', sign, int_d, 2]]
                                    ],
                                    [
                                        progn,
                                        [store, i64, p, 0, d_hi],
                                        [
                                            'if',
                                            ['u<=', int_d, hi_len],
                                            [
                                                progn,
                                                ['if', ['u<', int_d, hi_len], [store, i64, p, ['+', int_d, 1], [shr, d_hi, [shl, int_d, 3]]]],
                                                [store, i64, p, ['+', hi_len, 1], sw_lo]
                                            ],
                                            [progn, ['$x3', p, hi_len, sw_lo, ['+', int_d, 1], [shr, sw_lo, [shl, ['-', int_d, hi_len], 3]]]]
                                        ],
                                        ['$x4', p, int_d, 46],
                                        ['$x12', sign, [store, i8, buf, 0, [trunc, i8, 45]]],
                                        [ret, ['$x40', sign, olen, 1]]
                                    ]
                                ]
                            ],
                            [
                                progn,
                                ['$x3', p, 0, 3472328296227680304, ['-', 1, exp], d_hi, ['+', ['-', 1, exp], hi_len], sw_lo],
                                [store, i16, p, 0, [trunc, i16, 11824]],
                                ['$x12', sign, [store, i8, buf, 0, [trunc, i8, 45]]],
                                [ret, ['-', ['$x40', sign, olen, 1], exp]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Compact Ryu formatting routines (part 3).
% local
xa_air_rt_w1n_grpb_3() ->
    [
        [
            routine,
            "rt_w1n_ryu_emit_d17",
            [['$x7', vr, q1, r0, e10_tot, sign], [buf, ptr]],
            i64,
            [
                '$x9',
                [exp, ['+', e10_tot, 16]],
                ['$x16', ['u>=', ['+', exp, 4], 19], "rt_w1n_ryu_emit_sci", vr, 17, exp, sign, buf],
                [
                    'let*',
                    [
                        [p, ptr, ['ptr+', buf, sign]],
                        ['$x2', d0, [shr, [umulh, q1, -6067343680855748867], 26], r1, ['$x18', q1, d0, 100000000]],
                        ['$x1', 26, [[r1, m1, mv, mt, mw, md, sw_mid]]],
                        ['$x1', 26, [[r0, l1, lv, lt, lw, ld, sw_lo]]]
                    ],
                    [
                        'if',
                        ['u<', exp, 15],
                        [
                            '$x9',
                            [int_d, ['+', exp, 1]],
                            ['$x4', p, 0, ['+', d0, 48]],
                            [store, i64, p, 1, sw_mid],
                            [
                                'if',
                                ['u<=', int_d, 9],
                                [
                                    '$x9',
                                    [mid_k, ['-', int_d, 1]],
                                    ['if', ['u<', mid_k, 8], [store, i64, p, ['+', int_d, 1], [shr, sw_mid, [shl, mid_k, 3]]]],
                                    [store, i64, p, 10, sw_lo]
                                ],
                                [progn, ['$x3', p, 9, sw_lo, ['+', int_d, 1], [shr, sw_lo, [shl, ['-', int_d, 9], 3]]]]
                            ],
                            ['$x4', p, int_d, 46],
                            ['$x12', sign, [store, i8, buf, 0, [trunc, i8, 45]]],
                            [ret, ['+', sign, 18]]
                        ],
                        [
                            progn,
                            [store, i64, p, 0, 3472328296227680304],
                            ['$x4', p, ['-', 1, exp], ['+', d0, 48]],
                            ['$x3', p, ['-', 2, exp], sw_mid, ['-', 10, exp], sw_lo],
                            [store, i16, p, 0, [trunc, i16, 11824]],
                            ['$x12', sign, [store, i8, buf, 0, [trunc, i8, 45]]],
                            [ret, ['-', ['+', sign, 18], exp]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Compact float, vector reduction, BLAS, and diet routines (part 1).
% local
xa_air_rt_w1n_grpc_1() ->
    [
        [
            routine,
            "rt_f64_unbox",
            [[x, val]],
            f64,
            [
                '$x8',
                [w, ['val->i64', x], tg, ['and', w, 7]],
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
            f64,
            [
                'let',
                [[w, i64, ['val->i64', x]]],
                ['$x11', ['!=', ['and', w, 7], 6], ['call-void', "rt_err_not_num"], [ret, ['bits->f64', 0]]],
                [
                    'let*',
                    [
                        [
                            '$x2',
                            obj,
                            ['-', w, 6],
                            sign,
                            [load, i64, ['i64->ptr', obj], 8],
                            nl,
                            [load, i64, ['i64->ptr', obj], 16]
                        ],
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
                        '$x8',
                        [
                            top_idx,
                            ['-', nl, 1],
                            l0,
                            ['$x29', lp, ['*', top_idx, 4]],
                            hi64,
                            [shl, l0, 32],
                            lo32,
                            0,
                            sticky,
                            0
                        ],
                        ['$x15', ['>=', top_idx, 1], hi64, ['or', hi64, ['$x29', lp, ['*', ['-', top_idx, 1], 4]]]],
                        ['$x15', ['>=', top_idx, 2], lo32, ['$x29', lp, ['*', ['-', top_idx, 2], 4]]],
                        [
                            'let',
                            [[si, i64, ['-', top_idx, 2]]],
                            [
                                while,
                                ['>', si, 0],
                                ['set!', si, ['-', si, 1]],
                                ['set!', sticky, ['or', sticky, ['$x29', lp, ['*', si, 4]]]]
                            ]
                        ],
                        [
                            '$x8',
                            [
                                lz,
                                [clz, hi64],
                                norm64,
                                ['if', ['>', lz, 0], ['or', [shl, hi64, lz], [shr, lo32, ['-', 32, lz]]], hi64],
                                rem_lo32,
                                ['if', ['>', lz, 0], ['and', [shl, lo32, lz], 4294967295], lo32],
                                exp,
                                ['-', ['+', [shl, top_idx, 5], 31], lz],
                                mant,
                                [shr, norm64, 11],
                                rem11,
                                ['and', norm64, 2047],
                                rnd,
                                [shr, rem11, 10],
                                stk,
                                ['or', ['and', rem11, 1023], ['or', rem_lo32, sticky]]
                            ],
                            [
                                '$x12',
                                rnd,
                                [
                                    '$x11',
                                    ['or', ['!=', stk, 0], ['!=', ['and', mant, 1], 0]],
                                    ['set!', mant, ['+', mant, 1]],
                                    [
                                        'if',
                                        ['!=', [shr, mant, 53], 0],
                                        [progn, ['set!', mant, [shr, mant, 1]], ['set!', exp, ['+', exp, 1]]]
                                    ]
                                ]
                            ],
                            [
                                '$x8',
                                [
                                    bexp,
                                    ['+', exp, 1023],
                                    fbits,
                                    ['if', ['>=', bexp, 2047], 9218868437227405312, ['$x28', bexp, 52, ['and', mant, 4503599627370495]]]
                                ],
                                ['$x15', ['<', sign, 0], fbits, ['xor', fbits, -9223372036854775808]],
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
            val,
            [
                'let',
                [[w, i64, ['val->i64', x]]],
                ['if', ['!=', ['and', w, 7], 5], [ret, [nil]]],
                [
                    'if',
                    ['==', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 216],
                    [ret, ['$alien:sym:true']],
                    [ret, [nil]]
                ]
            ]
        ],
        [routine, "rt_b_f64_sqrt", 2, fsqrt],
        [routine, "rt_b_f64_floor", 2, ffloor],
        [routine, "rt_b_f64_ceil", 2, fceil],
        [routine, "rt_b_f64_trunc", 2, ftrunc],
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
                    ['$x2', bits, ['f64->bits', f], abs_bits, ['and', bits, 9223372036854775807]]
                ],
                [
                    '$x11',
                    ['u>=', abs_bits, 4890909195324358656],
                    ['$x16', ['==', bits, -4332462841530417152], "rt_i64_to_val", -9223372036854775808],
                    ['call-void', "rt_err_f64_int"],
                    [ret, [nil]]
                ],
                [tailcall, "rt_i64_to_val", ['f64->i64', f]]
            ]
        ],
        [
            routine,
            "rt_f64_pow10",
            [[e, i64]],
            f64,
            [
                '$x14',
                ['u<=', e, 22],
                [loadx, f64, ['i64->ptr', ['val->i64', [data, "rt_d_f64_pow10"]]], e, 8, 0]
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
                    ['$x15', ['!=', ['and', n, 1], 0], res, [fmul, res, cur]],
                    ['set!', n, [shr, n, 1]],
                    ['$x15', ['>', n, 0], cur, [fmul, cur, cur]]
                ],
                [ret, res]
            ]
        ],
        [
            routine,
            "rt_b_f64",
            [[x, val]],
            val,
            [
                '$x8',
                [w, ['val->i64', x], tg, ['and', w, 7]],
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
                [
                    'if',
                    ['==', tg, 6],
                    ['let', [[f, f64, [call, "rt_w1d_big_to_f64", x]]], [tailcall, "rt_f64_box", f]]
                ],
                ['$x16', ['==', tg, 2], "rt_f64_parse_str", x],
                ['call-void', "rt_err_not_num"],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_f64_from_i64_u",
            [[x, val]],
            f64,
            [
                '$x8',
                [w, ['val->i64', x], tg, ['and', w, 7]],
                ['if', ['==', tg, 0], [ret, ['i64->f64', [sar, w, 3]]]],
                ['if', ['==', tg, 6], [tailcall, "rt_w1d_big_to_f64", x]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'if',
                        ['==', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 216],
                        [ret, [load, f64, ['i64->ptr', ['-', w, 5]], 8]]
                    ]
                ],
                ['call-void', "rt_err_not_num"],
                [ret, ['bits->f64', 0]]
            ]
        ],
        [
            routine,
            "rt_b_f64_i64",
            [[x, val]],
            val,
            [
                '$x8',
                [w, ['val->i64', x], tg, ['and', w, 7]],
                ['if', ['==', tg, 0], [tailcall, "rt_f64_box", ['i64->f64', [sar, w, 3]]]],
                [
                    'if',
                    ['==', tg, 6],
                    ['let', [[f, f64, [call, "rt_w1d_big_to_f64", x]]], [tailcall, "rt_f64_box", f]]
                ],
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
                ['call-void', "rt_err_not_num"],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_ryu_ent_mv",
            [['$x7', q, is_inv]],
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
                                '$x13',
                                is_inv,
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
        ]
    ].

%% Compact float, vector reduction, BLAS, and diet routines (part 2).
% local
xa_air_rt_w1n_grpc_2() ->
    [
        [
            routine,
            "rt_w1n_ryu_ent_cold",
            [['$x7', q, is_inv]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                '$x9',
                ['rem', 0, blo, 0, bhi, 0, delta, 0, corr, 0],
                [
                    '$x13',
                    is_inv,
                    [
                        'let*',
                        [
                            [bsp_a, i64, ['val->i64', [data, "rt_d_ryu_bsp"]]],
                            [bsp_p, ptr, ['i64->ptr', bsp_a]],
                            ['$x2', bi, ['$x19', q, 2521, 16], bq, ['*', bi, 26]]
                        ],
                        [
                            '$x10',
                            'rem',
                            ['-', q, bq],
                            blo,
                            [load, i64, bsp_p, ['*', bi, 16]],
                            bhi,
                            [load, i64, bsp_p, ['$x22', bi, 16, 8]]
                        ],
                        ['if', ['==', 'rem', 0], [ret, blo, bhi]],
                        ['set!', delta, ['-', ['$x19', q, 1217359, 19], ['$x19', bq, 1217359, 19]]],
                        [
                            '$x8',
                            [
                                csp_a,
                                ['val->i64', [data, "rt_d_ryu_csp"]],
                                cw,
                                ['$x6', csp_a, ['*', [shr, q, 5], 8]],
                                sh,
                                [shl, ['and', q, 31], 1]
                            ],
                            ['set!', corr, ['$x21', cw, sh, 3]]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [binv_a, i64, ['val->i64', [data, "rt_d_ryu_binv"]]],
                            [binv_p, ptr, ['i64->ptr', binv_a]],
                            ['$x2', bi, ['$x19', ['+', q, 25], 2521, 16], bq, ['*', bi, 26]]
                        ],
                        [
                            '$x10',
                            'rem',
                            ['-', bq, q],
                            blo,
                            [load, i64, binv_p, ['*', bi, 16]],
                            bhi,
                            [load, i64, binv_p, ['$x22', bi, 16, 8]]
                        ],
                        ['if', ['==', 'rem', 0], [ret, blo, bhi]],
                        ['set!', delta, ['-', ['$x19', bq, 1217359, 19], ['$x19', q, 1217359, 19]]],
                        ['$x13', blo, ['$x24', bhi, 1]],
                        ['$x24', blo, 1],
                        [
                            '$x8',
                            [
                                cinv_a,
                                ['val->i64', [data, "rt_d_ryu_cinv"]],
                                cw,
                                ['$x6', cinv_a, ['*', [shr, q, 5], 8]],
                                sh,
                                [shl, ['and', q, 31], 1]
                            ],
                            ['set!', corr, ['+', ['$x21', cw, sh, 3], 1]]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [p5_p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_ryu_p5"]]]],
                        [
                            '$x2',
                            p5,
                            [loadx, i64, p5_p, 'rem', 8, 0],
                            p0_lo,
                            ['*', blo, p5],
                            p0_hi,
                            [umulh, blo, p5],
                            p1_lo,
                            ['*', bhi, p5],
                            p1_hi,
                            [umulh, bhi, p5],
                            mid,
                            ['+', p0_hi, p1_lo],
                            carry,
                            ['if', ['u<', mid, p0_hi], 1, 0],
                            top,
                            ['+', p1_hi, carry],
                            sh_inv,
                            ['-', 64, delta],
                            r_lo,
                            ['$x20', [shr, p0_lo, delta], mid, sh_inv],
                            r_hi,
                            ['$x20', [shr, mid, delta], top, sh_inv],
                            f_lo,
                            ['+', r_lo, corr],
                            f_hi,
                            ['+', r_hi, ['if', ['u<', f_lo, r_lo], 1, 0]]
                        ]
                    ],
                    [ret, f_lo, f_hi]
                ]
            ]
        ],
        [
            routine,
            "rt_w1n_ryu_shorten",
            [['$x7', vr, vp, vm, jf], [buf, ptr]],
            i64,
            ['$x12', ['and', jf, 3072], [tailcall, "rt_ryu_shorten_slow", vr, vp, vm, jf, buf]],
            [
                '$x9',
                [qvp0, ['$x17', vp, -3689348814741910323, 3], qvm0, ['$x17', vm, -3689348814741910323, 3]],
                [
                    '$x16',
                    ['u<=', qvp0, qvm0],
                    "rt_ryu_emit_digits",
                    ['+', vr, [select, ['==', vr, vm], 1, 0]],
                    [sar, jf, 16],
                    ['$x21', jf, 8, 1],
                    buf
                ],
                [
                    '$x9',
                    [qvp1, ['$x17', qvp0, -3689348814741910323, 3], qvm1, ['$x17', qvm0, -3689348814741910323, 3]],
                    [
                        'if',
                        ['u<=', qvp1, qvm1],
                        [
                            '$x8',
                            [qvr0, ['$x17', vr, -3689348814741910323, 3], ru0, ['$x25', ['u>=', ['$x18', vr, qvr0, 10], 5]]],
                            [
                                tailcall,
                                "rt_ryu_emit_digits",
                                ['+', qvr0, [select, ['==', qvr0, qvm0], 1, ru0]],
                                ['+', [sar, jf, 16], 1],
                                ['$x21', jf, 8, 1],
                                buf
                            ]
                        ]
                    ],
                    [
                        '$x9',
                        [qvp2, ['$x17', qvp1, -3689348814741910323, 3], qvm2, ['$x17', qvm1, -3689348814741910323, 3]],
                        [
                            'if',
                            ['u<=', qvp2, qvm2],
                            [
                                '$x8',
                                [
                                    qvr1,
                                    ['$x17', [shr, vr, 2], 2951479051793528259, 2],
                                    ru1,
                                    ['$x25', ['u>=', ['$x18', vr, qvr1, 100], 50]]
                                ],
                                [
                                    tailcall,
                                    "rt_ryu_emit_digits",
                                    ['+', qvr1, [select, ['==', qvr1, qvm1], 1, ru1]],
                                    ['+', [sar, jf, 16], 2],
                                    ['$x21', jf, 8, 1],
                                    buf
                                ]
                            ]
                        ],
                        [tailcall, "rt_w1n_ryu_shorten_long", vr, qvp2, qvm2, ['+', ['and', jf, -16], 196608], buf]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1n_ryu_shorten_long",
            [['$x7', vr_in, vp_in, vm_in, jf_in], [buf, ptr]],
            i64,
            [
                '$x9',
                [vp, vp_in, vm, vm_in, jf, jf_in],
                [
                    '$x1',
                    52,
                    [
                        [['$x17', vp, -6067343680855748867, 26], ['$x17', vm, -6067343680855748867, 26], 524296],
                        [['$x17', vp, 3777893186295716171, 11], ['$x17', vm, 3777893186295716171, 11], 262148],
                        [
                            ['$x17', [shr, vp, 2], 2951479051793528259, 2],
                            ['$x17', [shr, vm, 2], 2951479051793528259, 2],
                            131074
                        ],
                        [['$x17', vp, -3689348814741910323, 3], ['$x17', vm, -3689348814741910323, 3], 65537]
                    ]
                ],
                [
                    '$x9',
                    [vr, ['$x17', [shr, vr_in, 3], 2361183241434822607, 4], 'rem', ['and', jf, 15]],
                    ['$x12', ['and', 'rem', 8], ['set!', vr, ['$x17', vr, -6067343680855748867, 26]]],
                    ['$x12', ['and', 'rem', 4], ['set!', vr, ['$x17', vr, 3777893186295716171, 11]]],
                    ['$x12', ['and', 'rem', 2], ['set!', vr, ['$x17', [shr, vr, 2], 2951479051793528259, 2]]],
                    ['$x12', ['and', 'rem', 1], ['set!', vr, ['$x17', vr, -3689348814741910323, 3]]],
                    [
                        '$x8',
                        [
                            p10,
                            [loadx, i64, ['i64->ptr', ['val->i64', [data, "rt_d_ryu_pow10_u64"]]], ['+', 'rem', 3], 8, 0],
                            ru,
                            ['$x25', ['u>=', ['$x18', vr_in, vr, p10], [shr, p10, 1]]]
                        ],
                        [
                            tailcall,
                            "rt_ryu_emit_digits",
                            ['+', vr, [select, ['==', vr, vm], 1, ru]],
                            [sar, jf, 16],
                            ['$x21', jf, 8, 1],
                            buf
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Compact float, vector reduction, BLAS, and diet routines (part 3).
% local
xa_air_rt_w1n_grpc_3() ->
    [
        [
            routine,
            "rt_ryu_shorten_slow",
            [['$x7', vr_in, vp_in, vm_in, jf], [buf, ptr]],
            i64,
            [
                '$x9',
                [
                    vr,
                    vr_in,
                    vp,
                    vp_in,
                    vm,
                    vm_in,
                    even,
                    ['$x21', jf, 9, 1],
                    vr_tz,
                    ['$x21', jf, 10, 1],
                    vm_tz,
                    ['$x21', jf, 11, 1],
                    removed,
                    0,
                    last_rem,
                    0,
                    m10,
                    -3689348814741910323
                ],
                [
                    while,
                    ['==', 1, 1],
                    [
                        '$x9',
                        [qvp, ['$x17', vp, -6067343680855748867, 26], qvm, ['$x17', vm, -6067343680855748867, 26]],
                        ['if', ['u<=', qvp, qvm], [break]],
                        [
                            '$x8',
                            [
                                qvr,
                                ['$x17', vr, -6067343680855748867, 26],
                                rvr,
                                ['$x18', vr, qvr, 100000000],
                                top,
                                ['$x19', rvr, 112589991, 50]
                            ],
                            [
                                '$x10',
                                vm_tz,
                                [select, ['==', vm, ['*', qvm, 100000000]], vm_tz, 0],
                                vr_tz,
                                [select, ['and', ['==', last_rem, 0], ['==', rvr, ['*', top, 10000000]]], vr_tz, 0],
                                last_rem,
                                top,
                                vr,
                                qvr,
                                vp,
                                qvp,
                                vm,
                                qvm
                            ],
                            ['$x23', removed, 8]
                        ]
                    ]
                ],
                [
                    '$x9',
                    [qvp4, ['$x17', vp, 3777893186295716171, 11], qvm4, ['$x17', vm, 3777893186295716171, 11]],
                    [
                        'if',
                        ['u>', qvp4, qvm4],
                        [
                            '$x8',
                            [
                                qvr4,
                                ['$x17', vr, 3777893186295716171, 11],
                                rvr4,
                                ['$x18', vr, qvr4, 10000],
                                top4,
                                ['$x19', rvr4, 67109, 26]
                            ],
                            [
                                '$x10',
                                vm_tz,
                                [select, ['==', vm, ['*', qvm4, 10000]], vm_tz, 0],
                                vr_tz,
                                [select, ['and', ['==', last_rem, 0], ['==', rvr4, ['*', top4, 1000]]], vr_tz, 0],
                                last_rem,
                                top4,
                                vr,
                                qvr4,
                                vp,
                                qvp4,
                                vm,
                                qvm4
                            ],
                            ['$x23', removed, 4]
                        ]
                    ]
                ],
                [
                    while,
                    ['==', 1, 1],
                    [
                        '$x9',
                        [qvp, ['$x17', vp, m10, 3], qvm, ['$x17', vm, m10, 3]],
                        ['if', ['u<=', qvp, qvm], [break]],
                        [
                            '$x8',
                            [vm_rem, ['$x18', vm, qvm, 10], qvr, ['$x17', vr, m10, 3], vr_rem, ['$x18', vr, qvr, 10]],
                            [
                                '$x10',
                                vm_tz,
                                [select, ['==', vm_rem, 0], vm_tz, 0],
                                vr_tz,
                                [select, ['==', last_rem, 0], vr_tz, 0],
                                last_rem,
                                vr_rem,
                                vr,
                                qvr,
                                vp,
                                qvp,
                                vm,
                                qvm
                            ],
                            ['set!', removed, ['+', removed, 1]]
                        ]
                    ]
                ],
                [
                    '$x12',
                    vm_tz,
                    [
                        while,
                        ['==', 1, 1],
                        [
                            '$x8',
                            [qvm, ['$x17', vm, m10, 3], vm_rem, ['$x18', vm, qvm, 10]],
                            ['$x12', vm_rem, [break]],
                            ['set!', vr_tz, [select, ['==', last_rem, 0], vr_tz, 0]],
                            [
                                '$x8',
                                [qvr, ['$x17', vr, m10, 3], vr_rem, ['$x18', vr, qvr, 10], qvp, ['$x17', vp, m10, 3]],
                                ['$x10', last_rem, vr_rem, vr, qvr, vp, qvp, vm, qvm],
                                ['set!', removed, ['+', removed, 1]]
                            ]
                        ]
                    ]
                ],
                ['$x15', ['and', ['!=', vr_tz, 0], ['==', last_rem, 5], ['==', ['and', vr, 1], 0]], last_rem, 4],
                [
                    '$x15',
                    ['or', ['and', ['==', vr, vm], ['or', ['==', even, 0], ['==', vm_tz, 0]]], ['u>=', last_rem, 5]],
                    vr,
                    ['+', vr, 1]
                ],
                [tailcall, "rt_ryu_emit_digits", vr, ['+', [sar, jf, 16], removed], ['$x21', jf, 8, 1], buf]
            ]
        ],
        [
            routine,
            "rt_f64_to_str_raw",
            [[f, f64]],
            val,
            [
                '$x8',
                [bits, ['f64->bits', f], sign, [shr, bits, 63], abs_bits, ['and', bits, 9223372036854775807]],
                ['$x16', ['u>=', ['-', abs_bits, 1], 9218868437227405311], "rt_w1n_f64_str_special", abs_bits, sign],
                [
                    '$x8',
                    [cur, ['hp-get'], chk, ['+', cur, 48]],
                    [
                        'if',
                        ['and', ['u>=', chk, cur], ['u<=', chk, ['hl-get']]],
                        [
                            'let*',
                            [
                                [
                                    '$x2',
                                    len,
                                    [call, "rt_ryu_format", abs_bits, sign, ['i64->ptr', ['+', cur, 16]]],
                                    totb,
                                    ['and', ['+', len, 24], -8]
                                ],
                                [pp, ptr, ['i64->ptr', cur]]
                            ],
                            ['hp-set', ['+', cur, totb]],
                            ['$x3', pp, 0, ['or', [shl, totb, 8], 16], 8, len, ['+', 16, len], 0],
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
            [['$x7', abs_bits, sign]],
            val,
            ['$x14', ['u>', abs_bits, 9218868437227405312], [data, "rt_d_nan"]],
            [
                '$x14',
                ['==', abs_bits, 9218868437227405312],
                ['$x12', sign, [data, "rt_d_neg_inf"], [data, "rt_d_inf"]]
            ],
            [ret, ['$x12', sign, [data, "rt_d_neg_zero"], [data, "rt_d_pos_zero"]]]
        ],
        [
            routine,
            "rt_w1n_f64_str_slow",
            [['$x7', abs_bits, sign]],
            '->',
            [val],
            [
                'let*',
                [
                    [buf, ptr, ['ptr+', [alloca, 48], 8]],
                    ['$x2', buf_i, ['ptr->i64', buf], len, [call, "rt_ryu_format", abs_bits, sign, buf]],
                    [out, val, [call, "rt_str_alloc", len]],
                    [src, ptr, ['i64->ptr', buf_i]]
                ],
                [memcpy, ['i64->ptr', ['+', ['val->i64', out], 14]], src, len],
                [ret, out]
            ]
        ]
    ].

%% Compact float, vector reduction, BLAS, and diet routines (part 4).
% local
xa_air_rt_w1n_grpc_4() ->
    [
        [
            routine,
            "rt_b_f64_to_str",
            [[x, val]],
            val,
            [
                '$x8',
                [w, ['val->i64', x], tg, ['and', w, 7]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let',
                        [[p, ptr, ['i64->ptr', ['-', w, 5]]]],
                        ['$x16', ['==', ['and', [load, i64, p, 0], 248], 216], "rt_f64_to_str_raw", [load, f64, p, 8]],
                        [tailcall, "rt_w1n_fmt_bad"]
                    ]
                ],
                ['$x16', ['==', tg, 0], "rt_f64_to_str_raw", ['i64->f64', [sar, w, 3]]],
                ['$x16', ['==', tg, 6], "rt_w1n_f64_str_big", x],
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
            8,
            [[['$x16', ['u>=', ['+', q, 63], 127], "rt_w1n_el_core_cold", w0, q]]],
            [
                'let',
                [
                    [k, i64, ['+', ['$x19', q, 1217359, 19], 1]],
                    [ep, ptr, ['i64->ptr', ['+', ['val->i64', [data, "rt_d_w1n_ryu_hot_pos"]], [shl, q, 4]]]]
                ],
                [
                    '$x10',
                    exp2_base,
                    ['+', ['-', ['+', k, q], lz], 10],
                    elo,
                    [load, i64, ep, 0],
                    ehi,
                    [load, i64, ep, 8]
                ]
            ],
            [
                'let*',
                [
                    ['$x2', ae, ['-', 0, q], k, ['+', ['$x19', ae, 1217359, 19], 1]],
                    [ep, ptr, ['i64->ptr', ['+', ['val->i64', [data, "rt_d_w1n_ryu_hot_inv"]], [shl, ae, 4]]]]
                ],
                [
                    '$x10',
                    exp2_base,
                    ['-', ['-', ['-', 11, lz], ae], k],
                    elo,
                    [load, i64, ep, 0],
                    ehi,
                    [load, i64, ep, 8]
                ]
            ]
        ],
        [
            routine,
            "rt_el_scan",
            [[s, val]],
            i64,
            [
                'let*',
                [
                    ['$x2', os, ['-', ['val->i64', s], 2], slen, [load, i64, ['i64->ptr', os], 8]],
                    [sp, ptr, ['i64->ptr', ['+', os, 16]]],
                    ['$x2', i, 0, neg, 0]
                ],
                [
                    while,
                    ['<', i, slen],
                    [
                        '$x9',
                        [c, [zext, i64, [load, i8, sp, i]]],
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
                    '$x9',
                    [c0, [zext, i64, [load, i8, sp, i]]],
                    [
                        'if',
                        ['==', c0, 45],
                        [progn, ['set!', neg, 1], ['set!', i, ['+', i, 1]]],
                        ['if', ['==', c0, 43], ['set!', i, ['+', i, 1]]]
                    ]
                ],
                [
                    '$x9',
                    [w, 0, nd, 0, exp_adj, 0, trunc_f, 0],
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
                                    [progn, ['set!', w, ['$x22', w, 10, d]], ['set!', nd, ['+', nd, 1]]],
                                    [progn, ['$x23', exp_adj, 1], ['$x15', ['!=', d, 0], trunc_f, 1]]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [
                        '$x11',
                        ['and', ['<', i, slen], ['==', [zext, i64, [load, i8, sp, i]], 46]],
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
                                        [progn, ['set!', w, ['$x22', w, 10, d]], ['set!', nd, ['+', nd, 1]], ['$x24', exp_adj, 1]],
                                        ['$x15', ['!=', d, 0], trunc_f, 1]
                                    ],
                                    ['$x24', exp_adj, 1]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ]
                    ],
                    [
                        '$x9',
                        [e_val, [call, "rt_w1n_scan_dec_exp", ['+', os, 16], slen, i]],
                        [
                            '$x9',
                            [q, ['+', exp_adj, e_val]],
                            ['if', ['==', w, 0], [ret, -1]],
                            [
                                '$x14',
                                ['>', q, 308],
                                ['if', ['!=', neg, 0], ['xor', 9218868437227405312, -9223372036854775808], 9218868437227405312]
                            ],
                            ['$x14', ['<', q, -342], ['if', ['!=', neg, 0], -9223372036854775808, 0]],
                            [
                                '$x9',
                                [res, [call, "rt_el_core", w, q]],
                                ['if', ['==', res, -1], [ret, -1]],
                                [
                                    '$x12',
                                    trunc_f,
                                    ['$x9', [res2, [call, "rt_el_core", ['+', w, 1], q]], ['if', ['!=', res, res2], [ret, -1]]]
                                ],
                                ['$x15', ['!=', neg, 0], res, ['xor', res, -9223372036854775808]],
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
            i64,
            [
                '$x8',
                [w, ['val->i64', x], tg, ['and', w, 7]],
                [
                    'if',
                    ['==', tg, 0],
                    ['let', [[v, i64, [sar, w, 3]]], ['if', ['<=', v, 0], [ret, 0]], [ret, ['-', 64, [clz, v]]]]
                ],
                [
                    'let*',
                    [
                        ['$x2', obj, ['-', w, 6], nl, [load, i64, ['i64->ptr', obj], 16]],
                        [lp, ptr, ['i64->ptr', ['+', obj, 24]]]
                    ],
                    [
                        while,
                        ['>', nl, 0],
                        [
                            '$x9',
                            [top, [zext, i64, [load, i32, lp, ['*', ['-', nl, 1], 4]]]],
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
                    [
                        '$x2',
                        ob0,
                        ['-', ['val->i64', bx], 6],
                        nx,
                        [load, i64, ['i64->ptr', ob0], 16],
                        sx,
                        [load, i64, ['i64->ptr', ob0], 8],
                        ws,
                        [shr, shift, 5],
                        bs,
                        ['and', shift, 31],
                        out_n,
                        ['+', nx, ['+', ws, 1]]
                    ],
                    [out, val, [call, "rt_alloc_big", out_n, sx]],
                    [lx, ptr, ['i64->ptr', ['+', ['-', ['val->i64', bx], 6], 24]]],
                    [lo, ptr, ['i64->ptr', ['+', ['-', ['val->i64', out], 6], 24]]],
                    ['$x2', i, 0, carry, 0]
                ],
                [
                    '$x13',
                    bs,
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
                                '$x8',
                                [v, ['$x29', lx, ['*', i, 4]], nv, ['$x28', v, bs, carry]],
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
        ]
    ].

%% Compact float, vector reduction, BLAS, and diet routines (part 5).
% local
xa_air_rt_w1n_grpc_5() ->
    [
        [
            routine,
            "rt_big_pow",
            [['$x7', base, exp]],
            '->',
            [val],
            [
                'let',
                [[acc, val, ['i64->val', 8]], [b, val, ['i64->val', [shl, base, 3]]], [n, i64, exp]],
                [
                    while,
                    ['>', n, 0],
                    ['call-void', "rt_w1n_sb_charge", 1],
                    ['$x15', ['!=', ['and', n, 1], 0], acc, [call, "rt_mul2", acc, b]],
                    ['set!', n, [shr, n, 1]],
                    ['$x15', ['>', n, 0], b, [call, "rt_mul2", b, b]]
                ],
                [ret, acc]
            ]
        ],
        [
            routine,
            "rt_w1n_el_core_cold",
            8,
            nil,
            [
                'let',
                [[k, i64, ['+', ['$x19', q, 1217359, 19], 1]]],
                ['set!', exp2_base, ['+', ['-', ['+', k, q], lz], 10]],
                [
                    'let-mv',
                    [[rlo, i64], [rhi, i64]],
                    [call, "rt_w1n_ryu_ent_cold", q, 0],
                    ['$x10', elo, rlo, ehi, rhi]
                ]
            ],
            [
                '$x8',
                [ae, ['-', 0, q], k, ['+', ['$x19', ae, 1217359, 19], 1]],
                ['set!', exp2_base, ['-', ['-', ['-', 11, lz], ae], k]],
                [
                    'let-mv',
                    [[rlo, i64], [rhi, i64]],
                    [call, "rt_w1n_ryu_ent_cold", ae, 1],
                    ['$x10', elo, rlo, ehi, rhi]
                ]
            ]
        ],
        [
            routine,
            "rt_f64_ldexp",
            [[x_in, f64], [k_in, i64]],
            f64,
            [
                'let',
                [
                    [x, f64, x_in],
                    [k, i64, k_in],
                    [two64, f64, ['bits->f64', 4895412794951729152]],
                    [two, f64, ['bits->f64', 4611686018427387904]]
                ],
                ['$x1', 80, [['>=', 64, fdiv, two64, '-'], ['>=', 1, fdiv, two, '-']]],
                [while, ['<=', k, -64], ['set!', x, [fmul, x, two64]], ['set!', k, ['+', k, 64]]],
                [while, ['<=', k, -1], ['set!', x, [fmul, x, two]], ['set!', k, ['+', k, 1]]],
                [ret, x]
            ]
        ]
    ].

%% Compact float, vector reduction, BLAS, and diet routines (part 6).
% local
xa_air_rt_w1n_grpc_6() ->
    [[routine, "rt_f64_parse_exact", [[s, val]], '->', [val], ['let*', [
        ['$x2', os0, ['-', ['val->i64', s], 2], slen, [load, i64, ['i64->ptr', os0], 8]],
        [sp0, ptr, ['i64->ptr', ['+', os0, 16]]],
        ['$x2', i, 0, neg, 0]
    ], [
        while,
        ['<', i, slen],
        [
            '$x9',
            [c, ['$x5', sp0, i]],
            [
                'if',
                ['or', ['==', c, 32], ['==', c, 10], ['==', c, 9], ['==', c, 13]],
                ['set!', i, ['+', i, 1]],
                [break]
            ]
        ]
    ], [
        'if',
        ['<', i, slen],
        [
            '$x9',
            [c0, ['$x5', sp0, i]],
            [
                'if',
                ['==', c0, 45],
                [progn, ['set!', neg, 1], ['set!', i, ['+', i, 1]]],
                ['if', ['==', c0, 43], ['set!', i, ['+', i, 1]]]
            ]
        ]
    ], [
        '$x9',
        [sig, 0, frac_len, 0, saw_nz, 0, saw_digit, 0, sticky_800, 0, j, i],
        [
            while,
            ['<', j, slen],
            [
                '$x9',
                [d, ['-', ['$x5', sp0, j], 48]],
                ['if', ['or', ['<', d, 0], ['>', d, 9]], [break]],
                ['set!', saw_digit, 1],
                [
                    '$x11',
                    ['or', ['!=', saw_nz, 0], ['!=', d, 0]],
                    ['set!', saw_nz, 1],
                    ['if', ['>=', sig, 800], ['$x15', ['!=', d, 0], sticky_800, 1]],
                    ['set!', sig, ['+', sig, 1]]
                ],
                ['set!', j, ['+', j, 1]]
            ]
        ],
        [
            '$x11',
            ['and', ['<', j, slen], ['==', ['$x5', sp0, j], 46]],
            ['set!', j, ['+', j, 1]],
            [
                while,
                ['<', j, slen],
                [
                    '$x9',
                    [d, ['-', ['$x5', sp0, j], 48]],
                    ['if', ['or', ['<', d, 0], ['>', d, 9]], [break]],
                    ['set!', saw_digit, 1],
                    ['$x23', frac_len, 1],
                    [
                        '$x11',
                        ['or', ['!=', saw_nz, 0], ['!=', d, 0]],
                        ['set!', saw_nz, 1],
                        ['if', ['>=', sig, 800], ['$x15', ['!=', d, 0], sticky_800, 1]],
                        ['set!', sig, ['+', sig, 1]]
                    ],
                    ['set!', j, ['+', j, 1]]
                ]
            ]
        ],
        [
            '$x9',
            [e_val, [call, "rt_w1n_scan_dec_exp", ['+', os0, 16], slen, j]],
            [
                '$x13',
                saw_nz,
                [
                    '$x9',
                    [z_neg, ['if', ['and', ['!=', neg, 0], ['!=', saw_digit, 0]], 1, 0]],
                    ['$x27', ['bits->f64', ['$x12', z_neg, -9223372036854775808, 0]]]
                ]
            ],
            [
                '$x8',
                [
                    keep_sig,
                    ['if', ['>', sig, 800], 801, sig],
                    e,
                    ['-', e_val, frac_len],
                    e_adj,
                    ['if', ['>', sig, 800], ['+', e, ['-', sig, 801]], e]
                ],
                [
                    '$x16',
                    ['>=', ['+', ['-', keep_sig, 1], e_adj], 309],
                    "rt_f64_box",
                    [
                        'bits->f64',
                        ['if', ['!=', neg, 0], ['xor', 9218868437227405312, -9223372036854775808], 9218868437227405312]
                    ]
                ],
                [
                    '$x16',
                    ['<=', ['+', keep_sig, e_adj], -326],
                    "rt_f64_box",
                    ['bits->f64', ['if', ['!=', neg, 0], -9223372036854775808, 0]]
                ],
                [
                    'let*',
                    [
                        [digbuf, val, [call, "rt_str_alloc", keep_sig]],
                        [sp, ptr, ['i64->ptr', ['+', ['-', ['val->i64', s], 2], 16]]],
                        [dp, ptr, ['i64->ptr', ['+', ['-', ['val->i64', digbuf], 2], 16]]],
                        ['$x2', k, i, wp, 0, nz2, 0, max_fill, ['if', ['>', sig, 800], 800, sig]]
                    ],
                    [
                        while,
                        ['and', ['<', k, slen], ['<', wp, max_fill]],
                        [
                            '$x9',
                            [d, ['-', ['$x5', sp, k], 48]],
                            ['if', ['or', ['<', d, 0], ['>', d, 9]], [break]],
                            [
                                '$x11',
                                ['or', ['!=', nz2, 0], ['!=', d, 0]],
                                ['set!', nz2, 1],
                                ['$x4', dp, wp, ['+', d, 48]],
                                ['set!', wp, ['+', wp, 1]]
                            ],
                            ['set!', k, ['+', k, 1]]
                        ]
                    ],
                    [
                        '$x11',
                        ['and', ['<', k, slen], ['==', ['$x5', sp, k], 46], ['<', wp, max_fill]],
                        ['set!', k, ['+', k, 1]],
                        [
                            while,
                            ['and', ['<', k, slen], ['<', wp, max_fill]],
                            [
                                '$x9',
                                [d, ['-', ['$x5', sp, k], 48]],
                                ['if', ['or', ['<', d, 0], ['>', d, 9]], [break]],
                                [
                                    '$x11',
                                    ['or', ['!=', nz2, 0], ['!=', d, 0]],
                                    ['set!', nz2, 1],
                                    ['$x4', dp, wp, ['+', d, 48]],
                                    ['set!', wp, ['+', wp, 1]]
                                ],
                                ['set!', k, ['+', k, 1]]
                            ]
                        ]
                    ],
                    ['if', ['>', sig, 800], ['$x4', dp, 800, ['$x12', sticky_800, 49, 48]]],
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
                                [
                                    '$x2',
                                    bl_n,
                                    [call, "rt_big_bitlen", num],
                                    bl_d,
                                    [call, "rt_big_bitlen", den],
                                    k0,
                                    ['-', 52, ['-', bl_n, bl_d]]
                                ],
                                [nn, val, num],
                                [dd, val, den]
                            ],
                            [
                                'if',
                                ['>=', k0, 0],
                                ['$x10', nn, [call, "rt_big_shl", num, k0], dd, [call, "rt_big_shl", den, ['-', 0, k0]]]
                            ],
                            [
                                'let*',
                                [
                                    [
                                        '$x2',
                                        k1,
                                        ['if', ['<', [call, "rt_cmp", nn, [call, "rt_big_shl", dd, 52]], 0], ['+', k0, 1], k0],
                                        kf,
                                        ['if', ['>', k1, 1074], 1074, k1]
                                    ],
                                    [nn2, val, num],
                                    [dd2, val, den]
                                ],
                                [
                                    'if',
                                    ['>=', kf, 0],
                                    ['$x10', nn2, [call, "rt_big_shl", num, kf], dd2, [call, "rt_big_shl", den, ['-', 0, kf]]]
                                ],
                                [
                                    'let*',
                                    [
                                        [
                                            '$x2',
                                            bl2_n,
                                            [call, "rt_big_bitlen", nn2],
                                            bl2_d,
                                            [call, "rt_big_bitlen", dd2],
                                            nb,
                                            ['if', ['>', bl2_n, bl2_d], ['-', bl2_n, bl2_d], 0]
                                        ],
                                        [d_sh, val, [call, "rt_big_shl", dd2, nb]],
                                        [r, val, nn2],
                                        ['$x2', qi, 0, bi, nb]
                                    ],
                                    [
                                        while,
                                        ['>=', bi, 0],
                                        ['set!', qi, [shl, qi, 1]],
                                        [
                                            '$x11',
                                            ['>=', [call, "rt_cmp", r, d_sh], 0],
                                            ['$x10', r, [call, "rt_sub2", r, d_sh], qi, ['or', qi, 1]]
                                        ],
                                        ['$x15', ['>', bi, 0], r, [call, "rt_add2", r, r]],
                                        ['$x24', bi, 1]
                                    ],
                                    [
                                        '$x9',
                                        [c, [call, "rt_cmp", [call, "rt_add2", r, r], d_sh]],
                                        ['$x15', ['or', ['>', c, 0], ['and', ['==', c, 0], ['!=', ['and', qi, 1], 0]]], qi, ['+', qi, 1]]
                                    ],
                                    [
                                        'let*',
                                        [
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
                                        ['$x15', ['!=', neg, 0], rbits, ['xor', rbits, -9223372036854775808]],
                                        ['$x27', ['bits->f64', rbits]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]]]].

%% Compact float, vector reduction, BLAS, and diet routines (part 7).
% local
xa_air_rt_w1n_grpc_7() ->
    [[routine, "rt_f64_parse_fast_raw", [[s, val], [slen, i64]], val, ['if', ['or', ['<=', slen, 0], ['>', slen, 32]], [tailcall, "rt_w1n_f64_parse_general", s, slen]], ['let*', [
        [p, ptr, ['i64->ptr', ['+', ['val->i64', s], 14]]],
        ['$x2', first, [zext, i64, [load, i8, p, 0]], is_d0, [select, ['u<', ['-', first, 48], 10], 1, 0]]
    ], ['if', ['or', ['!=', is_d0, 0], ['==', first, 45], ['==', first, 43]], ['$x9', [i, [select, ['!=', is_d0, 0], 0, 1], w, 0, sig, 0, saw_digit, 0, exp, 0, in_frac, 0], [
        '$x11',
        ['<', i, slen],
        [
            '$x9',
            [d0, ['-', [zext, i64, [load, i8, p, i]], 48]],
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
                    ['$x10', saw_digit, 1, w, d0, sig, [select, ['!=', d0, 0], 1, 0]],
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
                            '$x9',
                            [v0, ['xor', [load, i64, p, i], 3472328296227680304]],
                            ['if', ['!=', ['and', ['or', v0, ['+', v0, 434041037028460038]], -1085102592571150096], 0], [break]],
                            [
                                '$x8',
                                [
                                    v1,
                                    ['and', [shr, ['*', v0, 2561], 8], 71777214294589695],
                                    v2,
                                    ['and', [shr, ['*', v1, 6553601], 16], 281470681808895],
                                    d8,
                                    [shr, ['*', v2, 42949672960001], 32]
                                ],
                                ['$x10', saw_digit, 1, w, ['$x22', w, 100000000, d8]],
                                ['$x23', sig, 8],
                                ['set!', i, ['+', i, 8]]
                            ]
                        ]
                    ],
                    [
                        while,
                        ['<', i, slen],
                        [
                            '$x9',
                            [d, ['-', [zext, i64, [load, i8, p, i]], 48]],
                            ['if', ['u>=', d, 10], [break]],
                            ['set!', saw_digit, 1],
                            ['if', ['>=', sig, 19], [tailcall, "rt_w1n_f64_parse_general", s, slen]],
                            ['set!', w, ['$x22', w, 10, d]],
                            ['set!', sig, ['+', sig, 1]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [
                        '$x11',
                        ['and', ['<', i, slen], ['==', [zext, i64, [load, i8, p, i]], 46]],
                        ['set!', i, ['+', i, 1]],
                        ['set!', in_frac, 1]
                    ]
                ]
            ]
        ],
        [
            '$x12',
            in_frac,
            [
                '$x9',
                [frac_start, i],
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
                    '$x9',
                    [sig_rem, ['-', 19, sig]],
                    [
                        while,
                        ['and', ['<=', ['+', i, 8], slen], ['>=', sig_rem, 8]],
                        [
                            '$x9',
                            [v0, ['xor', [load, i64, p, i], 3472328296227680304]],
                            ['if', ['!=', ['and', ['or', v0, ['+', v0, 434041037028460038]], -1085102592571150096], 0], [break]],
                            [
                                '$x8',
                                [
                                    v1,
                                    ['and', [shr, ['*', v0, 2561], 8], 71777214294589695],
                                    v2,
                                    ['and', [shr, ['*', v1, 6553601], 16], 281470681808895],
                                    d8,
                                    [shr, ['*', v2, 42949672960001], 32]
                                ],
                                ['$x10', saw_digit, 1, w, ['$x22', w, 100000000, d8]],
                                ['set!', i, ['+', i, 8]],
                                ['$x24', sig_rem, 8]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['and', ['<=', ['+', i, 4], slen], ['>=', sig_rem, 4]],
                        [
                            '$x8',
                            [ch4, ['$x29', p, i], mask4, 4042322160, ascii4, 808464432],
                            [
                                '$x13',
                                ['or', ['xor', ['and', ch4, mask4], ascii4], ['xor', ['and', ['+', ch4, 101058054], mask4], ascii4]],
                                [
                                    '$x8',
                                    [
                                        v0,
                                        ['and', ch4, 252645135],
                                        v1,
                                        ['$x22', ['and', v0, 16711935], 10, ['$x21', v0, 8, 16711935]],
                                        d4,
                                        ['$x22', ['and', v1, 65535], 100, [shr, v1, 16]]
                                    ],
                                    ['$x10', saw_digit, 1, w, ['$x22', w, 10000, d4]],
                                    ['set!', i, ['+', i, 4]],
                                    ['$x24', sig_rem, 4]
                                ]
                            ]
                        ]
                    ],
                    [
                        while,
                        ['<', i, slen],
                        [
                            '$x9',
                            [d, ['-', [zext, i64, [load, i8, p, i]], 48]],
                            ['if', ['u>=', d, 10], [break]],
                            ['set!', saw_digit, 1],
                            ['if', ['<=', sig_rem, 0], [tailcall, "rt_w1n_f64_parse_general", s, slen]],
                            ['set!', w, ['$x22', w, 10, d]],
                            ['set!', i, ['+', i, 1]],
                            ['$x24', sig_rem, 1]
                        ]
                    ],
                    ['set!', exp, ['-', frac_start, i]]
                ]
            ]
        ],
        [
            'if',
            ['<', i, slen],
            [
                'if',
                ['==', ['or', [zext, i64, [load, i8, p, i]], 32], 101],
                [
                    '$x9',
                    [e_neg, 0, e_val, 0, e_dig, 0],
                    ['set!', i, ['+', i, 1]],
                    [
                        'if',
                        ['<', i, slen],
                        [
                            '$x9',
                            [ce1, [zext, i64, [load, i8, p, i]]],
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
                            '$x9',
                            [d, ['-', [zext, i64, [load, i8, p, i]], 48]],
                            ['if', ['u>=', d, 10], [break]],
                            ['if', ['>=', e_dig, 4], [tailcall, "rt_w1n_f64_parse_general", s, slen]],
                            ['set!', e_val, ['+', ['*', e_val, 10], d]],
                            ['$x23', e_dig, 1],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [
                        '$x13',
                        e_dig,
                        [tailcall, "rt_w1n_f64_parse_general", s, slen],
                        ['$x23', exp, [select, ['!=', e_neg, 0], ['-', 0, e_val], e_val]]
                    ]
                ]
            ]
        ],
        [
            'if',
            ['and', ['==', i, slen], ['!=', saw_digit, 0]],
            [
                '$x9',
                [neg, [select, ['==', [zext, i64, [load, i8, p, 0]], 45], -9223372036854775808, 0]],
                ['$x13', w, ['$x27', ['bits->f64', neg]]],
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
                                '$x15',
                                ['<', exp, 0],
                                f,
                                [fdiv, f, [loadx, f64, ['i64->ptr', ['val->i64', [data, "rt_d_f64_pow10"]]], ['-', 0, exp], 8, 0]]
                            ]
                        ],
                        ['$x27', ['bits->f64', ['or', ['f64->bits', f], neg]]]
                    ]
                ],
                ['$x16', ['and', ['>=', exp, -342], ['<=', exp, 308]], "rt_w1n_f64_parse_el", s, w, exp, neg]
            ]
        ]
    ]]]], [tailcall, "rt_w1n_f64_parse_general", s, slen]]].

%% Compact float, vector reduction, BLAS, and diet routines (part 8).
% local
xa_air_rt_w1n_grpc_8() ->
    [[routine, "rt_w1n_f64_parse_general", [[s, val], [slen, i64]], val, [
        'let',
        [[sp, ptr, ['i64->ptr', ['+', ['val->i64', s], 14]]], ['$x2', i, 0, neg, 0, saw_digit, 0]],
        [
            while,
            ['<', i, slen],
            [
                '$x9',
                [c, [zext, i64, [load, i8, sp, i]]],
                ['if', ['>', c, 32], [break]],
                [
                    'if',
                    ['or', ['==', c, 32], ['==', c, 10], ['==', c, 9], ['==', c, 13]],
                    ['set!', i, ['+', i, 1]],
                    [break]
                ]
            ]
        ],
        ['$x16', ['>=', i, slen], "rt_f64_box", ['bits->f64', 0]],
        [
            '$x9',
            [c0, [zext, i64, [load, i8, sp, i]]],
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
                '$x9',
                [c0n, [zext, i64, [load, i8, sp, i]]],
                [
                    'if',
                    ['and', ['u>=', ['-', c0n, 48], 10], ['!=', c0n, 46]],
                    [
                        '$x9',
                        [
                            c1,
                            ['or', c0n, 32],
                            c2,
                            ['or', ['$x5', sp, ['+', i, 1]], 32],
                            c3,
                            ['or', ['$x5', sp, ['+', i, 2]], 32]
                        ],
                        [
                            '$x16',
                            ['and', ['==', c1, 110], ['==', c2, 97], ['==', c3, 110]],
                            "rt_f64_box",
                            ['bits->f64', 9221120237041090560]
                        ],
                        [
                            '$x16',
                            ['and', ['==', c1, 105], ['==', c2, 110], ['==', c3, 102]],
                            "rt_f64_box",
                            [
                                'bits->f64',
                                ['if', ['!=', neg, 0], ['xor', 9218868437227405312, -9223372036854775808], 9218868437227405312]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            '$x9',
            [mant, 0, sig_cnt, 0, dec_exp, 0, trunc_f, 0],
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
                            '$x13',
                            ['and', ['or', v0, ['+', v0, 434041037028460038]], -1085102592571150096],
                            [
                                '$x8',
                                [
                                    v1,
                                    ['and', [shr, ['*', v0, 2561], 8], 71777214294589695],
                                    v2,
                                    ['and', [shr, ['*', v1, 6553601], 16], 281470681808895],
                                    d8,
                                    [shr, ['*', v2, 42949672960001], 32]
                                ],
                                ['set!', mant, ['$x22', mant, 100000000, d8]],
                                ['$x23', sig_cnt, 8],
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
                            [progn, ['set!', mant, ['$x22', mant, 10, d]], ['$x23', sig_cnt, 1]],
                            [progn, ['$x23', dec_exp, 1], ['$x15', ['!=', d, 0], trunc_f, 1]]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ]
            ],
            [
                '$x11',
                ['and', ['<', i, slen], ['==', [zext, i64, [load, i8, sp, i]], 46]],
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
                                '$x13',
                                ['and', ['or', v0, ['+', v0, 434041037028460038]], -1085102592571150096],
                                [
                                    '$x8',
                                    [
                                        v1,
                                        ['and', [shr, ['*', v0, 2561], 8], 71777214294589695],
                                        v2,
                                        ['and', [shr, ['*', v1, 6553601], 16], 281470681808895],
                                        d8,
                                        [shr, ['*', v2, 42949672960001], 32]
                                    ],
                                    ['$x10', saw_digit, 1, mant, ['$x22', mant, 100000000, d8]],
                                    ['$x23', sig_cnt, 8],
                                    ['$x24', dec_exp, 8],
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
                                [progn, ['set!', mant, ['$x22', mant, 10, d]], ['$x23', sig_cnt, 1], ['$x24', dec_exp, 1]],
                                ['$x15', ['!=', d, 0], trunc_f, 1]
                            ],
                            ['$x24', dec_exp, 1]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ]
            ],
            [
                'if',
                ['<', i, slen],
                [
                    '$x9',
                    [ce, [zext, i64, [load, i8, sp, i]]],
                    [
                        'if',
                        ['or', ['==', ce, 101], ['==', ce, 69]],
                        [
                            '$x9',
                            [e_neg, 0, e_val, 0],
                            ['set!', i, ['+', i, 1]],
                            [
                                'if',
                                ['<', i, slen],
                                [
                                    '$x9',
                                    [ce1, [zext, i64, [load, i8, sp, i]]],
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
                            ['$x15', ['!=', e_neg, 0], e_val, ['-', 0, e_val]],
                            ['$x23', dec_exp, e_val]
                        ]
                    ]
                ]
            ],
            [
                '$x13',
                mant,
                [
                    '$x9',
                    [z_neg, ['if', ['and', ['!=', neg, 0], ['!=', saw_digit, 0]], 1, 0]],
                    ['$x27', ['bits->f64', ['$x12', z_neg, -9223372036854775808, 0]]]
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
                        '$x9',
                        [fb, ['f64->bits', f]],
                        ['$x15', ['!=', neg, 0], fb, ['xor', fb, -9223372036854775808]],
                        ['$x27', ['bits->f64', fb]]
                    ]
                ]
            ],
            [
                '$x16',
                ['>', dec_exp, 308],
                "rt_f64_box",
                [
                    'bits->f64',
                    ['if', ['!=', neg, 0], ['xor', 9218868437227405312, -9223372036854775808], 9218868437227405312]
                ]
            ],
            [
                '$x16',
                ['<', dec_exp, -342],
                "rt_f64_box",
                ['bits->f64', ['if', ['!=', neg, 0], -9223372036854775808, 0]]
            ],
            [
                '$x9',
                [res, [call, "rt_el_core", mant, dec_exp]],
                ['$x16', ['==', res, -1], "rt_f64_parse_exact", s],
                [
                    '$x12',
                    trunc_f,
                    [
                        '$x9',
                        [res2, [call, "rt_el_core", ['+', mant, 1], dec_exp]],
                        ['$x16', ['!=', res, res2], "rt_f64_parse_exact", s]
                    ]
                ],
                ['$x15', ['!=', neg, 0], res, ['xor', res, -9223372036854775808]],
                ['$x27', ['bits->f64', res]]
            ]
        ]
    ]]].

%% Compact float, vector reduction, BLAS, and diet routines (part 9).
% local
xa_air_rt_w1n_grpc_9() ->
    [
        [
            routine,
            "rt_w1n_f64_parse_el",
            [[s, val], ['$x7', w, exp, neg]],
            val,
            [
                '$x9',
                [res, [call, "rt_el_core", w, exp]],
                ['$x16', ['==', res, -1], "rt_f64_parse_exact", s],
                ['$x27', ['bits->f64', ['or', res, neg]]]
            ]
        ],
        [
            routine,
            "rt_w1n_f64_parse_sb",
            [[s, val], [slen, i64]],
            val,
            ['call-void', "rt_w1n_sb_charge", ['+', [shr, slen, 4], 1]],
            [tailcall, "rt_f64_parse_fast_raw", s, slen]
        ],
        [
            routine,
            "rt_f64_parse_str",
            [[s, val]],
            val,
            [
                'let',
                [[slen, i64, [load, i64, ['i64->ptr', ['val->i64', s]], 6]]],
                ['$x16', ['==', ['tc-load', sandbox], 2], "rt_w1n_f64_parse_sb", s, slen],
                [tailcall, "rt_f64_parse_fast_raw", s, slen]
            ]
        ],
        [routine, "rt_vref_f64s", 6, 120, f, f64, "rt_f64_box"],
        [routine, "rt_vref_i64s", 6, 152, v, i64, "rt_i64_to_val"],
        [
            routine,
            "rt_b_f64_to_bits",
            [[x, val]],
            val,
            [
                'let',
                [[w, i64, ['val->i64', x]]],
                ['$x11', ['!=', ['and', w, 7], 5], ['call-void', "rt_err_not_f64", w], [ret, [nil]]],
                [
                    '$x11',
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 216],
                    ['call-void', "rt_err_not_f64", w],
                    [ret, [nil]]
                ],
                [
                    '$x9',
                    [u, [load, i64, ['i64->ptr', ['-', w, 5]], 8]],
                    ['if', ['==', [shr, u, 60], 0], [ret, ['fix-word', [shl, u, 3]]]],
                    [tailcall, "rt_w1d_alloc_big2", 1, u]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bits_to_f64",
            [[x, val]],
            val,
            [
                '$x8',
                [w, ['val->i64', x], tg, ['and', w, 7]],
                [
                    '$x13',
                    tg,
                    [progn, ['$x16', ['<', w, 0], "rt_w1n_err_bits_f64"], ['$x27', ['bits->f64', [sar, w, 3]]]]
                ],
                ['$x16', ['==', tg, 6], "rt_w1n_bits_f64_big", x],
                ['call-void', "rt_err_not_num"],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_w1n_bits_f64_big",
            [[x, val]],
            val,
            [
                'let*',
                [
                    [
                        '$x2',
                        obj,
                        ['-', ['val->i64', x], 6],
                        sign,
                        [load, i64, ['i64->ptr', obj], 8],
                        nl,
                        [load, i64, ['i64->ptr', obj], 16]
                    ],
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
                ['$x16', ['>', nl, 2], "rt_w1n_err_bits_f64"],
                ['if', ['<', sign, 0], ['$x16', ['>', nl, 0], "rt_w1n_err_bits_f64"]],
                [
                    '$x8',
                    [
                        lo,
                        ['if', ['>=', nl, 1], [zext, i64, [load, i32, lp, 0]], 0],
                        hi,
                        ['if', ['>=', nl, 2], [zext, i64, [load, i32, lp, 4]], 0]
                    ],
                    ['$x27', ['bits->f64', ['or', lo, [shl, hi, 32]]]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1n_err_bits_f64",
            9,
            nil,
            val,
            ['call-void', "rt_fatal_str", [data, "rt_d_msg_bits_f64"]],
            [nil]
        ],
        [
            routine,
            "rt_f16_widen_bits",
            [[bits, i64]],
            i64,
            [
                '$x8',
                [sign, [shl, ['and', bits, 32768], 16], exp, ['$x21', bits, 10, 31], frac, ['and', bits, 1023]],
                [
                    '$x13',
                    exp,
                    [
                        progn,
                        ['$x13', frac, [ret, sign]],
                        [
                            '$x9',
                            [shift, ['-', [clz, frac], 53]],
                            [ret, ['or', sign, ['$x20', [shl, ['-', 113, shift], 23], ['and', [shl, frac, shift], 1023], 13]]]
                        ]
                    ]
                ],
                [
                    '$x14',
                    ['==', exp, 31],
                    ['or', sign, ['or', 2139095040, ['$x13', frac, 0, ['$x28', frac, 13, 4194304]]]]
                ],
                [ret, ['or', sign, ['$x20', [shl, ['+', exp, 112], 23], frac, 13]]]
            ]
        ],
        [
            routine,
            "rt_f16_narrow_bits",
            [[bits, i64]],
            i64,
            [
                '$x8',
                [sign, ['and', [shr, bits, 16], 32768], exp, ['$x21', bits, 23, 255], frac, ['and', bits, 8388607]],
                ['$x14', ['and', ['==', exp, 255], ['!=', frac, 0]], 32256],
                ['$x14', ['>=', exp, 143], ['or', sign, 31744]],
                ['if', ['<', exp, 102], [ret, sign]],
                [
                    '$x8',
                    [
                        he,
                        ['-', exp, 112],
                        shift,
                        ['if', ['>', he, 0], 13, ['-', 14, he]],
                        sig,
                        ['or', frac, 8388608],
                        q,
                        [shr, sig, shift],
                        half,
                        [shl, 1, ['-', shift, 1]],
                        'rem',
                        ['and', sig, ['-', [shl, half, 1], 1]],
                        inc,
                        [select, ['or', ['>', 'rem', half], ['and', ['==', 'rem', half], ['!=', ['and', q, 1], 0]]], 1, 0],
                        base,
                        ['if', ['>', he, 0], [shl, ['-', he, 1], 10], 0]
                    ],
                    [ret, ['or', sign, ['+', base, ['+', q, inc]]]]
                ]
            ]
        ],
        [
            routine,
            "rt_f16_to_f32",
            [[bits, i64]],
            f32,
            [ret, ['bits->f32', [trunc, i32, [call, "rt_f16_widen_bits", bits]]]]
        ],
        [
            routine,
            "rt_f32_to_f16",
            [[x, f32]],
            i64,
            [tailcall, "rt_f16_narrow_bits", [zext, i64, ['f32->bits', x]]]
        ],
        [
            routine,
            "rt_f16_widen_v",
            [['$x7', buf, half]],
            i64,
            [
                'let',
                [[n, i64, 0]],
                [
                    while,
                    ['<', n, 4],
                    [
                        '$x8',
                        [
                            i,
                            ['$x13', half, ['-', 3, n], n],
                            src,
                            ['+', [shl, half, 3], [shl, i, 1]],
                            h,
                            [zext, i64, [load, i16, ['i64->ptr', buf], src]],
                            f,
                            [call, "rt_f16_widen_bits", h]
                        ],
                        [store, i32, ['i64->ptr', buf], [shl, i, 2], [trunc, i32, f]],
                        ['set!', n, ['+', n, 1]]
                    ]
                ]
            ],
            [ret, buf]
        ],
        [
            routine,
            "rt_f16_narrow_v",
            [[buf, i64]],
            i64,
            [
                'let',
                [[i, i64, 0]],
                [
                    while,
                    ['<', i, 8],
                    [
                        '$x8',
                        [f, ['$x29', ['i64->ptr', buf], [shl, i, 2]], h, [call, "rt_f16_narrow_bits", f]],
                        [store, i16, ['i64->ptr', buf], [shl, i, 1], [trunc, i16, h]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ]
            ],
            [ret, buf]
        ],
        [
            routine,
            "rt_fmx_src_word",
            [['$x7', lo, hi, i]],
            i64,
            [ret, ['if', ['==', i, 0], lo, ['if', ['==', i, 1], hi, 0]]]
        ]
    ].

%% Compact float, vector reduction, BLAS, and diet routines (part 10).
% local
xa_air_rt_w1n_grpc_10() ->
    [
        [
            routine,
            "rt_fmx_align",
            [[dst, ptr], ['$x7', lo, hi, shift]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x8',
                [words, [sar, shift, 6], bits, ['and', shift, 63], i, 0],
                [
                    while,
                    ['<', i, 3],
                    [
                        '$x8',
                        [
                            k,
                            ['-', i, words],
                            here,
                            [shl, [call, "rt_fmx_src_word", lo, hi, k], bits],
                            prev,
                            ['if', ['==', bits, 0], 0, [shr, [call, "rt_fmx_src_word", lo, hi, ['-', k, 1]], ['-', 64, bits]]]
                        ],
                        [store, i64, dst, [shl, i, 3], ['or', here, prev]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ]
            ],
            [
                'if',
                ['<', shift, 0],
                [
                    '$x8',
                    [
                        d,
                        ['-', 0, shift],
                        lost,
                        [
                            'if',
                            ['>=', d, 128],
                            ['or', lo, hi],
                            [
                                'if',
                                ['>', d, 64],
                                ['$x20', lo, hi, ['-', 128, d]],
                                ['if', ['==', d, 64], lo, [shl, lo, ['-', 64, d]]]
                            ]
                        ]
                    ],
                    ['$x12', lost, [store, i64, dst, 0, ['or', [load, i64, dst, 0], 1]]]
                ]
            ],
            [ret]
        ],
        [
            routine,
            "rt_fmx_combine",
            [[x, ptr], [y, ptr], [sub, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [['$x2', i, 0, carry, 0]],
                [
                    while,
                    ['<', i, 24],
                    [
                        '$x8',
                        [
                            a,
                            [load, i64, x, i],
                            b,
                            [load, i64, y, i],
                            mid,
                            ['$x13', sub, ['+', a, b], ['-', a, b]],
                            out,
                            ['$x13', sub, ['+', mid, carry], ['-', mid, carry]],
                            wrap,
                            [
                                '$x13',
                                sub,
                                [select, ['or', ['u<', mid, a], ['u<', out, mid]], 1, 0],
                                [select, ['or', ['u<', a, b], ['u<', mid, carry]], 1, 0]
                            ]
                        ],
                        [store, i64, x, i, out],
                        ['set!', carry, wrap],
                        ['set!', i, ['+', i, 8]]
                    ]
                ]
            ],
            [ret]
        ],
        [
            routine,
            "rt_fmx_round",
            [[x, ptr], ['$x7', top_exp, frac, bias, sign]],
            i64,
            [
                '$x8',
                [
                    lo,
                    [load, i64, x, 0],
                    mid,
                    [load, i64, x, 8],
                    hi,
                    [load, i64, x, 16],
                    lead,
                    [
                        '$x12',
                        hi,
                        ['-', 191, [clz, hi]],
                        ['if', ['!=', mid, 0], ['-', 127, [clz, mid]], ['-', 63, [clz, lo]]]
                    ],
                    exp,
                    ['+', top_exp, ['-', lead, 190]],
                    emin,
                    ['-', 1, bias],
                    e,
                    ['if', ['<', exp, emin], emin, exp],
                    shift,
                    ['-', ['+', 190, ['-', e, top_exp]], frac],
                    hidden,
                    [shl, 1, frac]
                ],
                ['$x14', ['>', exp, bias], ['$x20', sign, ['$x22', bias, 2, 1], frac]],
                ['if', ['>', shift, 192], [ret, sign]],
                [
                    '$x8',
                    [
                        gidx,
                        ['-', shift, 1],
                        word,
                        [sar, gidx, 6],
                        k,
                        ['and', gidx, 63],
                        cur,
                        [load, i64, x, [shl, word, 3]],
                        above,
                        ['if', ['<', word, 2], [load, i64, x, [shl, ['+', word, 1], 3]], 0],
                        q,
                        ['if', ['==', k, 63], above, ['$x20', [shr, cur, ['+', k, 1]], above, ['-', 63, k]]],
                        guard,
                        ['$x21', cur, k, 1],
                        sticky,
                        [
                            'or',
                            ['and', cur, ['-', [shl, 1, k], 1]],
                            ['if', ['==', word, 2], ['or', lo, mid], ['if', ['==', word, 1], lo, 0]]
                        ],
                        r,
                        ['+', q, ['and', guard, [select, ['or', ['!=', sticky, 0], ['!=', ['and', q, 1], 0]], 1, 0]]]
                    ],
                    ['$x11', ['u>=', r, [shl, hidden, 1]], ['set!', r, [shr, r, 1]], ['set!', e, ['+', e, 1]]],
                    ['$x14', ['>', e, bias], ['$x20', sign, ['$x22', bias, 2, 1], frac]],
                    [
                        ret,
                        [
                            'or',
                            sign,
                            ['if', ['u<', r, hidden], r, ['$x28', ['+', e, bias], frac, ['and', r, ['-', hidden, 1]]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_fmx_nan",
            [['$x7', a, b, c, inf, quiet, mode]],
            i64,
            ['$x14', ['==', mode, 2], ['or', inf, quiet]],
            [
                '$x8',
                [
                    sign,
                    ['+', inf, [shl, quiet, 1]],
                    abs,
                    ['-', sign, 1],
                    aa,
                    ['and', a, abs],
                    bb,
                    ['and', b, abs],
                    cc,
                    ['and', c, abs]
                ],
                [
                    '$x13',
                    mode,
                    [progn, ['$x1', 65, [[aa, a], [bb, b], [cc, c]]], [ret, ['or', sign, ['or', inf, quiet]]]]
                ],
                ['$x1', 66, [[cc, c], [aa, a], [bb, b]]],
                [
                    '$x14',
                    ['or', ['and', ['==', aa, inf], ['==', bb, 0]], ['and', ['==', aa, 0], ['==', bb, inf]]],
                    ['or', inf, quiet]
                ],
                ['$x1', 67, [[cc, c], [aa, a], [bb, b]]],
                [ret, ['or', inf, quiet]]
            ]
        ]
    ].

%% Compact float, vector reduction, BLAS, and diet routines (part 11).
% local
xa_air_rt_w1n_grpc_11() ->
    [
        [
            routine,
            "rt_fmx_soft_core",
            [['$x7', a, b, c, frac, neg, mode]],
            i64,
            [
                '$x8',
                [
                    bias,
                    ['if', ['==', frac, 52], 1023, 127],
                    expmask,
                    ['$x22', bias, 2, 1],
                    one,
                    [shl, 1, frac],
                    fm,
                    ['-', one, 1],
                    inf,
                    [shl, expmask, frac],
                    signbit,
                    ['+', inf, one],
                    aa,
                    ['and', a, ['-', signbit, 1]],
                    bb,
                    ['and', b, ['-', signbit, 1]],
                    cc,
                    ['and', c, ['-', signbit, 1]],
                    ps,
                    ['xor', ['and', ['xor', a, b], signbit], ['$x13', neg, 0, signbit]],
                    cs,
                    ['and', c, signbit]
                ],
                [
                    '$x16',
                    ['or', ['u>', aa, inf], ['u>', bb, inf], ['u>', cc, inf]],
                    "rt_fmx_nan",
                    ['if', ['and', ['==', mode, 1], ['!=', neg, 0]], ['xor', a, signbit], a],
                    b,
                    c,
                    inf,
                    [shr, one, 1],
                    mode
                ],
                [
                    '$x11',
                    ['or', ['==', aa, inf], ['==', bb, inf]],
                    [
                        '$x16',
                        ['or', ['==', aa, 0], ['==', bb, 0], ['and', ['==', cc, inf], ['!=', ps, cs]]],
                        "rt_fmx_nan",
                        a,
                        b,
                        c,
                        inf,
                        [shr, one, 1],
                        mode
                    ],
                    [ret, ['or', ps, inf]]
                ],
                ['if', ['==', cc, inf], [ret, c]],
                ['$x14', ['or', ['==', aa, 0], ['==', bb, 0]], ['$x13', cc, ['and', ps, cs], c]],
                [
                    'let*',
                    [
                        [
                            '$x2',
                            ae,
                            [shr, aa, frac],
                            be,
                            [shr, bb, frac],
                            ce,
                            [shr, cc, frac],
                            as,
                            ['$x13', ae, aa, ['or', one, ['and', aa, fm]]],
                            bs,
                            ['$x13', be, bb, ['or', one, ['and', bb, fm]]],
                            cm,
                            ['if', ['==', ce, 0], cc, ['or', one, ['and', cc, fm]]],
                            plo,
                            ['*', as, bs],
                            phi,
                            ['if', ['==', frac, 52], [umulh, as, bs], 0],
                            pbit,
                            ['$x13', phi, ['-', 63, [clz, plo]], ['-', 127, [clz, phi]]],
                            cbit,
                            ['$x13', cm, 0, ['-', 63, [clz, cm]]],
                            pe,
                            ['$x18', ['+', ['$x13', ae, 1, ae], ['$x13', be, 1, be]], 2, ['+', bias, frac]],
                            qe,
                            ['-', ['if', ['==', ce, 0], 1, ce], ['+', bias, frac]],
                            pt,
                            ['+', pe, pbit],
                            ct,
                            ['+', qe, cbit],
                            top_exp,
                            ['if', ['or', ['==', cm, 0], ['>=', pt, ct]], pt, ct]
                        ],
                        [x, ptr, [alloca, 24]],
                        [y, ptr, [alloca, 24]]
                    ],
                    ['call-void', "rt_fmx_align", x, plo, phi, ['+', 190, ['-', pe, top_exp]]],
                    ['call-void', "rt_fmx_align", y, cm, 0, ['+', 190, ['-', qe, top_exp]]],
                    [
                        '$x8',
                        [
                            xh,
                            [load, i64, x, 16],
                            yh,
                            [load, i64, y, 16],
                            xm,
                            [load, i64, x, 8],
                            ym,
                            [load, i64, y, 8],
                            xl,
                            [load, i64, x, 0],
                            yl,
                            [load, i64, y, 0],
                            other,
                            [select, ['!=', ps, cs], 1, 0]
                        ],
                        ['if', ['and', ['!=', other, 0], ['==', xh, yh], ['==', xm, ym], ['==', xl, yl]], [ret, 0]],
                        [
                            '$x11',
                            [
                                'and',
                                ['!=', other, 0],
                                [
                                    'or',
                                    ['u<', xh, yh],
                                    ['and', ['==', xh, yh], ['or', ['u<', xm, ym], ['and', ['==', xm, ym], ['u<', xl, yl]]]]
                                ]
                            ],
                            ['call-void', "rt_fmx_combine", y, x, 1],
                            [ret, [call, "rt_fmx_round", y, top_exp, frac, bias, cs]]
                        ],
                        ['call-void', "rt_fmx_combine", x, y, other],
                        [ret, [call, "rt_fmx_round", x, top_exp, frac, bias, ps]]
                    ]
                ]
            ]
        ],
        [routine, "rt_fma_soft_f64", 4, f64, 0, 23],
        [routine, "rt_fma_soft_f32", 4, f32, 0, 24],
        [routine, "rt_fmsub_soft_f64", 4, f64, 1, 23],
        [routine, "rt_fmsub_soft_f32", 4, f32, 1, 24],
        [routine, "rt_fma_soft_v2f64", 5, "rt_fma_soft_f64", f64, 2, 8],
        [routine, "rt_fma_soft_v4f32", 5, "rt_fma_soft_f32", f32, 4, 4],
        [
            routine,
            "rt_b_f64_fma",
            [[a, val], [b, val], [c, val]],
            val,
            [
                'let*',
                [
                    [x, f64, [call, "rt_f64_unbox", a]],
                    [y, f64, [call, "rt_f64_unbox", b]],
                    [z, f64, [call, "rt_f64_unbox", c]]
                ],
                ['$x27', [fma, x, y, z]]
            ]
        ],
        [
            routine,
            "rt_b_f32_fma",
            [[a, val], [b, val], [c, val]],
            val,
            [
                'let*',
                [
                    [x, f32, ['f64->f32', [call, "rt_f64_unbox", a]]],
                    [y, f32, ['f64->f32', [call, "rt_f64_unbox", b]]],
                    [z, f32, ['f64->f32', [call, "rt_f64_unbox", c]]]
                ],
                ['$x27', ['f32->f64', ['f32-fma', x, y, z]]]
            ]
        ],
        [
            routine,
            "rt_b_f16_bits_to_f32",
            [[h, val]],
            val,
            ['$x9', [bits, [call, "rt_val_to_i64", h]], ['$x27', ['f32->f64', [call, "rt_f16_to_f32", bits]]]]
        ],
        [
            routine,
            "rt_soft_f64_round",
            [[x, f64], [mode, i64]],
            f64,
            [
                '$x8',
                [bx, ['f64->bits', x], exp, ['$x21', bx, 52, 2047], frac, ['and', bx, 4503599627370495]],
                ['$x14', ['==', exp, 2047], ['if', ['!=', frac, 0], ['bits->f64', ['or', bx, 2251799813685248]], x]],
                ['if', ['or', ['>=', exp, 1075], ['and', ['==', exp, 0], ['==', frac, 0]]], [ret, x]],
                [
                    'let*',
                    [
                        [sgn, i64, ['and', bx, [shl, 1, 63]]],
                        [m, f64, ['bits->f64', ['$x20', sgn, 1075, 52]]],
                        [r, f64, [fsub, [fadd, x, m], m]],
                        [down, b1, ['or', ['==', mode, 0], ['and', ['==', mode, 2], ['==', sgn, 0]]]],
                        [
                            res,
                            f64,
                            [
                                'if',
                                down,
                                ['if', ['f>', r, x], [fsub, r, [f, 1.0]], r],
                                ['if', ['f<', r, x], [fadd, r, [f, 1.0]], r]
                            ]
                        ]
                    ],
                    [ret, ['bits->f64', ['or', ['f64->bits', res], sgn]]]
                ]
            ]
        ],
        [routine, "rt_soft_f64_floor", 3, 0],
        [routine, "rt_soft_f64_ceil", 3, 1],
        [routine, "rt_soft_f64_trunc", 3, 2],
        [
            routine,
            "rt_b_f32_to_f16_bits",
            [[x, val]],
            val,
            [
                'let*',
                [[f, f32, ['f64->f32', [call, "rt_f64_unbox", x]]], [h, i64, [call, "rt_f32_to_f16", f]]],
                [ret, ['fix-word', [shl, h, 3]]]
            ]
        ]
    ].

%% Compact float, vector reduction, BLAS, and diet routines (part 12).
% local
xa_air_rt_w1n_grpc_12() ->
    [
        [
            routine,
            "rt_w1n_fmt_u64_long_diet",
            [['$x7', u, neg]],
            val,
            [
                'let',
                [
                    [tmp, ptr, [alloca, 24]],
                    ['$x2', wp, 24, v, u],
                    [tbl, ptr, ['i64->ptr', ['+', ['val->i64', [data, "rt_d_digits100"]], 14]]],
                    [m25, i64, 2951479051793528259]
                ],
                [
                    while,
                    ['u>=', v, 100],
                    [
                        '$x8',
                        [q, ['$x17', [shr, v, 2], m25, 2], r, ['-', v, ['*', q, 100]]],
                        ['set!', wp, ['-', wp, 2]],
                        [store, i16, tmp, wp, [loadx, i16, tbl, r, 2, 0]],
                        ['set!', v, q]
                    ]
                ],
                [
                    'if',
                    ['u>=', v, 10],
                    [progn, ['set!', wp, ['-', wp, 2]], [store, i16, tmp, wp, [loadx, i16, tbl, v, 2, 0]]],
                    [progn, ['set!', wp, ['-', wp, 1]], ['$x4', tmp, wp, ['+', v, 48]]]
                ],
                ['$x11', ['!=', neg, 0], ['set!', wp, ['-', wp, 1]], [store, i8, tmp, wp, [trunc, i8, 45]]],
                [
                    '$x8',
                    [len, ['-', 24, wp], totb, ['and', ['+', len, 24], -8], hp, ['hp-get'], 'end', ['+', hp, totb]],
                    [
                        'if',
                        ['and', ['u>=', 'end', hp], ['u<=', 'end', ['hl-get']]],
                        [
                            'let',
                            [[p, ptr, ['i64->ptr', hp]]],
                            ['hp-set', 'end'],
                            ['$x3', p, 0, ['or', [shl, totb, 8], 16], 8, len, ['-', totb, 8], 0],
                            [memcpy, ['ptr+', p, 16], ['ptr+', tmp, wp], len],
                            [ret, ['i64->val', ['or', hp, 2]]]
                        ]
                    ],
                    [
                        'let*',
                        [[tmp_i, i64, ['ptr->i64', tmp]], [s, val, [call, "rt_str_alloc", len]]],
                        [memcpy, ['i64->ptr', ['+', ['val->i64', s], 14]], ['i64->ptr', ['+', tmp_i, wp]], len],
                        [ret, s]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_f64_parse_str_diet",
            [[s, val]],
            val,
            [
                'let*',
                [
                    ['$x2', os, ['-', ['val->i64', s], 2], slen, [load, i64, ['i64->ptr', os], 8]],
                    [sp, ptr, ['i64->ptr', ['+', os, 16]]],
                    ['$x2', i, 0, neg, 0]
                ],
                [
                    while,
                    ['<', i, slen],
                    [
                        '$x9',
                        [c, [zext, i64, [load, i8, sp, i]]],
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
                        '$x9',
                        [c0, [zext, i64, [load, i8, sp, i]]],
                        [
                            'if',
                            ['==', c0, 45],
                            [progn, ['set!', neg, 1], ['set!', i, ['+', i, 1]]],
                            ['if', ['==', c0, 43], ['set!', i, ['+', i, 1]]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['>=', ['-', slen, i], 3],
                    [
                        '$x9',
                        [
                            c1,
                            ['or', [zext, i64, [load, i8, sp, i]], 32],
                            c2,
                            ['or', ['$x5', sp, ['+', i, 1]], 32],
                            c3,
                            ['or', ['$x5', sp, ['+', i, 2]], 32]
                        ],
                        [
                            '$x16',
                            ['and', ['==', c1, 110], ['==', c2, 97], ['==', c3, 110]],
                            "rt_f64_box",
                            ['bits->f64', 9221120237041090560]
                        ],
                        [
                            '$x16',
                            ['and', ['==', c1, 105], ['==', c2, 110], ['==', c3, 102]],
                            "rt_f64_box",
                            [
                                'bits->f64',
                                ['if', ['!=', neg, 0], ['xor', 9218868437227405312, -9223372036854775808], 9218868437227405312]
                            ]
                        ]
                    ]
                ],
                [tailcall, "rt_f64_parse_exact", s]
            ]
        ],
        [
            routine,
            "rt_w1n_div5_pow_p",
            [['$x7', x, q]],
            i64,
            [
                '$x9',
                [true, x, k, 0, m5, -3689348814741910323],
                [
                    while,
                    ['<', k, q],
                    [
                        '$x9',
                        [qt, ['$x17', true, m5, 2]],
                        ['if', ['!=', true, ['*', qt, 5]], [ret, 0]],
                        ['set!', true, qt],
                        ['set!', k, ['+', k, 1]]
                    ]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_w1n_ryu_diet_emit",
            [['$x7', vr, e10_tot, sign], [buf, ptr]],
            i64,
            [
                'let',
                [[digs, ptr, [alloca, 24]], ['$x2', wp, 24, v, vr, m10, -3689348814741910323, out, 0]],
                ['$x37', v, wp],
                [
                    '$x8',
                    [olen, ['-', 24, wp], exp, ['-', ['+', e10_tot, olen], 1], di, 0],
                    ['$x12', sign, [progn, [store, i8, buf, 0, [trunc, i8, 45]], ['set!', out, 1]]],
                    [
                        '$x11',
                        ['u>=', ['+', exp, 4], 19],
                        [store, i8, buf, out, [load, i8, digs, wp]],
                        ['$x4', buf, ['+', out, 1], 46],
                        ['$x23', out, 2],
                        [
                            'if',
                            ['==', olen, 1],
                            [progn, ['$x1', 63, [[[trunc, i8, 48]]]]],
                            [
                                'let',
                                [[k, i64, 1]],
                                [while, ['<', k, olen], ['$x1', 63, [[[load, i8, digs, ['+', wp, k]]]]], ['set!', k, ['+', k, 1]]]
                            ]
                        ],
                        ['$x4', buf, out, 101],
                        ['$x4', buf, ['+', out, 1], ['if', ['<', exp, 0], 45, 43]],
                        ['$x23', out, 2],
                        [
                            '$x9',
                            [ae, ['if', ['<', exp, 0], ['-', 0, exp], exp], ew, 24],
                            ['$x37', ae, ew],
                            [while, ['<', ew, 24], ['$x1', 63, [[[load, i8, digs, ew]]]], ['$x23', ew, 1]],
                            [ret, out]
                        ]
                    ],
                    [
                        '$x11',
                        ['<', exp, 0],
                        ['$x4', buf, out, 48],
                        ['$x4', buf, ['+', out, 1], 46],
                        ['$x23', out, 2],
                        ['$x9', [z, ['-', -1, exp]], [while, ['>', z, 0], ['$x1', 63, [[[trunc, i8, 48]]]], ['$x24', z, 1]]]
                    ],
                    [
                        '$x9',
                        [int_d, ['+', exp, 1]],
                        [
                            while,
                            ['<', di, olen],
                            ['$x11', ['and', ['>=', exp, 0], ['==', di, int_d]], ['$x1', 63, [[[trunc, i8, 46]]]]],
                            ['$x1', 63, [[[load, i8, digs, ['+', wp, di]]]]],
                            ['set!', di, ['+', di, 1]]
                        ],
                        [
                            '$x11',
                            ['and', ['>=', exp, 0], ['<=', olen, int_d]],
                            [while, ['<', di, int_d], ['$x1', 63, [[[trunc, i8, 48]]]], ['set!', di, ['+', di, 1]]],
                            ['$x4', buf, out, 46],
                            ['$x4', buf, ['+', out, 1], 48],
                            ['$x23', out, 2]
                        ]
                    ],
                    [ret, out]
                ]
            ]
        ]
    ].

%% Compact float, vector reduction, BLAS, and diet routines (part 13).
% local
xa_air_rt_w1n_grpc_13() ->
    [
        [
            routine,
            "rt_w1n_ryu_diet",
            [['$x7', abs_bits, sign], [buf, ptr]],
            i64,
            [
                '$x8',
                [
                    ieee_exp,
                    [shr, abs_bits, 52],
                    ieee_mant,
                    ['and', abs_bits, 4503599627370495],
                    m2,
                    [select, ['==', ieee_exp, 0], ieee_mant, ['or', ieee_mant, 4503599627370496]],
                    e2,
                    ['-', [select, ['==', ieee_exp, 0], 1, ieee_exp], 1077],
                    mm_shift,
                    [select, ['or', ['!=', ieee_mant, 0], ['u<=', ieee_exp, 1]], 1, 0],
                    even,
                    ['xor', ['and', ieee_mant, 1], 1],
                    mv,
                    [shl, m2, 2],
                    ix,
                    0,
                    jj,
                    0,
                    e10,
                    0,
                    vr_tz,
                    0,
                    vm_tz,
                    0,
                    vp_adj,
                    0
                ],
                [
                    'if',
                    ['>=', e2, 0],
                    [
                        '$x9',
                        [q, ['-', ['$x19', e2, 78913, 18], [select, ['>', e2, 3], 1, 0]]],
                        ['$x10', ix, q, jj, ['+', ['-', ['+', ['$x19', q, 1217359, 19], q], e2], 61], e10, q],
                        [
                            'if',
                            ['<=', q, 21],
                            [
                                '$x12',
                                [call, "rt_w1n_div5_pow_p", mv, 1],
                                ['set!', vr_tz, [call, "rt_w1n_div5_pow_p", mv, q]],
                                [
                                    'if',
                                    ['!=', even, 0],
                                    [
                                        '$x10',
                                        vm_tz,
                                        [call, "rt_w1n_div5_pow_p", ['-', mv, ['+', 1, mm_shift]], q],
                                        vp_adj,
                                        [call, "rt_w1n_div5_pow_p", ['+', mv, 2], q]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        '$x8',
                        [
                            ae2,
                            ['-', 0, e2],
                            q,
                            ['-', ['$x19', ae2, 732923, 20], [select, ['>', ae2, 1], 1, 0]],
                            ii,
                            ['-', ae2, q]
                        ],
                        ['$x10', ix, ii, jj, ['+', ['-', q, ['$x19', ii, 1217359, 19]], 60], e10, ['+', q, e2]],
                        [
                            'if',
                            ['<=', q, 1],
                            [progn, ['set!', vr_tz, 1], ['if', ['!=', even, 0], ['$x10', vm_tz, 1, vp_adj, 1]]],
                            ['if', ['<', q, 63], ['$x13', ['and', mv, ['-', [shl, 1, q], 1]], ['set!', vr_tz, 1]]]
                        ]
                    ]
                ],
                [
                    'let-mv',
                    [[elo, i64], [ehi, i64]],
                    [call, "rt_w1n_ryu_ent_cold", ix, [select, ['>=', e2, 0], 1, 0]],
                    [
                        'let*',
                        [
                            [sh, i64, ['-', 64, jj]],
                            ['$x1', 36, [[mv, rl, rh, rm]]],
                            ['$x2', vr, ['$x35', rm, rh, rl], mp, ['+', mv, 2]],
                            ['$x1', 36, [[mp, pl, ph, pm]]],
                            ['$x2', vp, ['-', ['$x35', pm, ph, pl], vp_adj], mn, ['-', mv, ['+', 1, mm_shift]]],
                            ['$x1', 36, [[mn, nl, nh, nm]]],
                            ['$x2', vm, ['$x35', nm, nh, nl], removed, 0, last_rem, 0, m10, -3689348814741910323]
                        ],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                '$x9',
                                [qvp, ['$x17', vp, m10, 3], qvm, ['$x17', vm, m10, 3]],
                                ['if', ['u<=', qvp, qvm], [break]],
                                [
                                    '$x8',
                                    [vm_rem, ['$x18', vm, qvm, 10], qvr, ['$x17', vr, m10, 3], vr_rem, ['$x18', vr, qvr, 10]],
                                    [
                                        '$x10',
                                        vm_tz,
                                        [select, ['==', vm_rem, 0], vm_tz, 0],
                                        vr_tz,
                                        [select, ['==', last_rem, 0], vr_tz, 0],
                                        last_rem,
                                        vr_rem,
                                        vr,
                                        qvr,
                                        vp,
                                        qvp,
                                        vm,
                                        qvm
                                    ],
                                    ['set!', removed, ['+', removed, 1]]
                                ]
                            ]
                        ],
                        [
                            '$x12',
                            vm_tz,
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    '$x8',
                                    [qvm, ['$x17', vm, m10, 3], vm_rem, ['$x18', vm, qvm, 10]],
                                    ['$x12', vm_rem, [break]],
                                    ['set!', vr_tz, [select, ['==', last_rem, 0], vr_tz, 0]],
                                    [
                                        '$x8',
                                        [qvr, ['$x17', vr, m10, 3], vr_rem, ['$x18', vr, qvr, 10], qvp, ['$x17', vp, m10, 3]],
                                        ['$x10', last_rem, vr_rem, vr, qvr, vp, qvp, vm, qvm],
                                        ['set!', removed, ['+', removed, 1]]
                                    ]
                                ]
                            ]
                        ],
                        ['$x15', ['and', ['!=', vr_tz, 0], ['==', last_rem, 5], ['==', ['and', vr, 1], 0]], last_rem, 4],
                        [
                            '$x15',
                            ['or', ['and', ['==', vr, vm], ['or', ['==', even, 0], ['==', vm_tz, 0]]], ['u>=', last_rem, 5]],
                            vr,
                            ['+', vr, 1]
                        ],
                        [tailcall, "rt_w1n_ryu_diet_emit", vr, ['+', e10, removed], sign, buf]
                    ]
                ]
            ]
        ]
    ].

%% Combined numeric template table for w1_num routines (shared with lazy on-demand expansion).
xa_air_rt_w1n_ntbl() ->
    (xa_air_rt_w1n_ntmpl_1() ++ xa_air_rt_w1n_ntmpl_2()).

%% Public shared symbol shorthand AIR template table reused across w1_num and w1_data_bytes.
xa_air_rt_w1n_stmpl() ->
    xa_air_rt_w1n_stmpl_1().

%% Raw compact f64 ops and u64 format routine group for w1_num.
% local
xa_air_rt_w1n_grpa_all() ->
    (xa_air_rt_w1n_grpa_1() ++ (xa_air_rt_w1n_grpa_2() ++ xa_air_rt_w1n_grpa_3())).

%% Raw compact Ryu formatting routine group for w1_num.
% local
xa_air_rt_w1n_grpb_all() ->
    (xa_air_rt_w1n_grpb_1() ++ (xa_air_rt_w1n_grpb_2() ++ xa_air_rt_w1n_grpb_3())).

%% Raw compact float, vector reduction, BLAS, and diet routine group for w1_num.
% local
xa_air_rt_w1n_grpc_all() ->
    (xa_air_rt_w1n_grpc_1() ++ (xa_air_rt_w1n_grpc_2() ++ (xa_air_rt_w1n_grpc_3() ++ (xa_air_rt_w1n_grpc_4() ++ (xa_air_rt_w1n_grpc_5() ++ (xa_air_rt_w1n_grpc_6() ++ (xa_air_rt_w1n_grpc_7() ++ (xa_air_rt_w1n_grpc_8() ++ (xa_air_rt_w1n_grpc_9() ++ (xa_air_rt_w1n_grpc_10() ++ (xa_air_rt_w1n_grpc_11() ++ (xa_air_rt_w1n_grpc_12() ++ xa_air_rt_w1n_grpc_13())))))))))))).

%% Public export returning Wave 1 Numerics Alien-S v2 routines (eagerly expanded).
xa_air_rt_w1n_routines() ->
    Nvec = xa_air_rt_w1n_fill_nmap(xa_air_rt_w1n_ntbl(), #{}),
    Smap = xa_air_rt_w1n_make_smap(xa_air_rt_w1n_stmpl()),
    (xa_air_rt_w1n_expand_loop(xa_air_rt_w1n_grpa_all(), Nvec, Smap, nil) ++ [xa_air_rt_w1n_parse_fixnum_fast_routine() | al_cons(xa_air_rt_w1n_scan_dec_exp_routine(), (xa_air_rt_w1n_expand_loop(xa_air_rt_w1n_grpb_all(), Nvec, Smap, nil) ++ (xa_air_rt_w1n_big_routines() ++ xa_air_rt_w1n_expand_loop(xa_air_rt_w1n_grpc_all(), Nvec, Smap, nil))))]).

%% Lazy Wave 1 Numerics routines: valid AIR headers with (xa-lazy-rt w1n it) bodies expanded only when reachable.
xa_air_rt_w1n_routines_lazy() ->
    Nvec = xa_air_rt_w1n_fill_nmap(xa_air_rt_w1n_ntbl(), #{}),
    (xa_air_rt_w1n_lazy_loop(xa_air_rt_w1n_grpa_all(), w1n, Nvec, nil) ++ [xa_air_rt_w1n_parse_fixnum_fast_routine() | al_cons(xa_air_rt_w1n_scan_dec_exp_routine(), (xa_air_rt_w1n_lazy_loop(xa_air_rt_w1n_grpb_all(), w1n, Nvec, nil) ++ (xa_air_rt_w1n_big_routines() ++ xa_air_rt_w1n_lazy_loop(xa_air_rt_w1n_grpc_all(), w1n, Nvec, nil))))]).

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

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.


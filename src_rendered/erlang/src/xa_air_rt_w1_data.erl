% [Alien pure view (erlang) | 40 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1d_byte_strs_rev/2, xa_air_rt_w1d_u32s_to_le_rev/2, xa_air_rt_w1d_u32s_to_le/1, xa_air_rt_w1d_u32s_to_u64_le_rev/2, xa_air_rt_w1d_u32s_to_u64_le/1, xa_air_rt_w1d_sha_round_form/3, xa_air_rt_w1d_sha_rounds_loop/5, xa_air_rt_w1d_sha256_block_routine/0, xa_air_rt_w1d_in_list_p/2, xa_air_rt_w1d_lut256_rev/3, xa_air_rt_w1d_splats32_rev/2, xa_air_rt_w1d_hmask_rev/2, xa_air_rt_w1d_rep_rev/3, xa_air_rt_w1d_data/0, xa_air_rt_w1d_helper_routines/0, xa_air_rt_w1d_cmp_bytes_routine/0, xa_air_rt_w1d_eq_bytes_raw_routine/0, xa_air_rt_w1d_with_x64_arm/2, xa_air_rt_w1d_eq_bytes_raw_portable/0, xa_air_rt_w1d_map_routines/0, xa_air_rt_w1d_slice_routines/0, xa_air_rt_w1d_find_byte_raw_routine/0, xa_air_rt_w1d_pvec_routines/0, xa_air_rt_w1d_bytes_routines/0, xa_air_rt_w1d_crypto_routines/0, xa_air_rt_w1d_poly_routines/0, xa_air_rt_w1d_x64_ew_routine/10, xa_air_rt_w1d_x64_subst_off/2, xa_air_rt_w1d_x64_subst_sym/3, xa_air_rt_w1d_x64_subst_sym_list/3, xa_air_rt_w1d_x64_subst_walk/3, xa_air_rt_w1d_x64_ew_routines/0, xa_air_rt_w1d_a64_shared/0, xa_air_rt_w1d_share_x64_arms/3, xa_air_rt_w1d_name_count/3, xa_air_rt_w1d_all_once_p/2, xa_air_rt_w1d_has_arm_p/2, xa_air_rt_w1d_add_a64_arm/1, xa_air_rt_w1d_x64_simd_routines/0, xa_air_rt_w1d_routines/0]).

%% Builds the raw byte table of 256 pre-allocated 1-byte Alien string heap objects (255..0)
%% so rt_d_byte_strs serves zero-allocation single-byte strings for byte and slice indexing.
xa_air_rt_w1d_byte_strs_rev(B, Acc) ->
    case (B < 0) of
        true -> Acc;
        false ->
            _Th1 = Acc,
            _Th2 = [0 | _Th1],
            _Th3 = [0 | _Th2],
            _Th4 = [0 | _Th3],
            _Th5 = [0 | _Th4],
            _Th6 = [0 | _Th5],
            _Th7 = [0 | _Th6],
            _Th8 = [0 | _Th7],
            _Th9 = [B | _Th8],
            _Th10 = [0 | _Th9],
            _Th11 = [0 | _Th10],
            _Th12 = [0 | _Th11],
            _Th13 = [0 | _Th12],
            _Th14 = [0 | _Th13],
            _Th15 = [0 | _Th14],
            _Th16 = [0 | _Th15],
            _Th17 = [1 | _Th16],
            _Th18 = [0 | _Th17],
            _Th19 = [0 | _Th18],
            _Th20 = [0 | _Th19],
            _Th21 = [0 | _Th20],
            _Th22 = [0 | _Th21],
            _Th23 = [0 | _Th22],
            _Th24 = [24 | _Th23],
            _Th25 = [16 | _Th24],
            xa_air_rt_w1d_byte_strs_rev((B - 1), _Th25)
    end.

%% Tail-recursively encodes 32-bit unsigned integers into reversed little-endian bytes for static tables.
xa_air_rt_w1d_u32s_to_le_rev(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            W = al_car(Xs),
            B0 = (W band 255),
            B1 = ((W bsr 8) band 255),
            B2 = ((W bsr 16) band 255),
            B3 = ((W bsr 24) band 255),
            xa_air_rt_w1d_u32s_to_le_rev(al_cdr(Xs), [B3 | [B2 | [B1 | [B0 | Acc]]]])
    end.

%% Serializes a list of 32-bit unsigned constants (SHA-256 H0 and K) to little-endian raw data bytes.
xa_air_rt_w1d_u32s_to_le(Xs) ->
    lists:reverse(xa_air_rt_w1d_u32s_to_le_rev(Xs, nil)).

%% Tail-recursively zero-extends 32-bit constants to 64-bit little-endian bytes in reverse order.
xa_air_rt_w1d_u32s_to_u64_le_rev(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            W = al_car(Xs),
            B0 = (W band 255),
            B1 = ((W bsr 8) band 255),
            B2 = ((W bsr 16) band 255),
            B3 = ((W bsr 24) band 255),
            xa_air_rt_w1d_u32s_to_u64_le_rev(
                al_cdr(Xs),
                [0 | [0 | [0 | [0 | [B3 | [B2 | [B1 | [B0 | Acc]]]]]]]]
            )
    end.

%% Zero-extends SHA-256 round constants to 64-bit little-endian slots for unextended i64 loads.
xa_air_rt_w1d_u32s_to_u64_le(Xs) ->
    lists:reverse(xa_air_rt_w1d_u32s_to_u64_le_rev(Xs, nil)).

%% Generates one unrolled Alien-S v2 SHA-256 compression round, reading bswapped input pairs
%% for rounds 0..15 or expanding the message schedule W[t] on the fly for rounds 16..63.
xa_air_rt_w1d_sha_round_form(Idx, IsSched, Stvars) ->
    Va = al_nth(0, Stvars),
    Vb = al_nth(1, Stvars),
    Vc = al_nth(2, Stvars),
    Vd = al_nth(3, Stvars),
    Ve = al_nth(4, Stvars),
    Vf = al_nth(5, Stvars),
    Vg = al_nth(6, Stvars),
    Vh = al_nth(7, Stvars),
    Koff = (Idx * 8),
    Wbind = case al_truthy(IsSched) of
        true ->
            M15 = (-60 + (Idx * 4)),
            M2 = (-8 + (Idx * 4)),
            M16 = (-64 + (Idx * 4)),
            M7 = (-28 + (Idx * 4)),
            [
                [x15, i64, [zext, i64, [load, i32, wp, M15]]],
                [x2, i64, [zext, i64, [load, i32, wp, M2]]],
                [
                    w0,
                    i64,
                    [
                        '+',
                        [zext, i64, [load, i32, wp, M16]],
                        ['xor', [rotr32, x15, 7], [rotr32, x15, 18], [shr, x15, 3]],
                        [zext, i64, [load, i32, wp, M7]],
                        ['xor', [rotr32, x2, 17], [rotr32, x2, 19], [shr, x2, 10]]
                    ]
                ],
                [t1, i64, ['+', Vh, ['xor', [rotr32, Ve, 6], [rotr32, Ve, 11], [rotr32, Ve, 25]]]]
            ];
        false ->
            Wexpr = case (Idx =:= 0) of
                true -> [shr, q01, 32];
                false -> case (Idx =:= 1) of
                    true -> q01;
                    false -> case (Idx =:= 2) of
                        true -> [shr, q23, 32];
                        false -> q23
                    end
                end
            end,
            [
                [w0, i64, Wexpr],
                [t1, i64, ['+', Vh, ['xor', [rotr32, Ve, 6], [rotr32, Ve, 11], [rotr32, Ve, 25]]]]
            ]
    end,
    [
        'let*',
        Wbind,
        [store, i32, wp, (Idx * 4), [trunc, i32, w0]],
        ['set!', t1, ['+', t1, ['xor', Vg, ['and', Ve, ['xor', Vf, Vg]]]]],
        ['set!', t1, ['+', t1, [load, i64, kptr, Koff], w0]],
        ['set!', Vd, ['+', Vd, t1]],
        ['set!', t1, ['+', t1, ['xor', [rotr32, Va, 2], [rotr32, Va, 13], [rotr32, Va, 22]]]],
        ['set!', Vh, ['+', t1, ['or', ['and', Va, Vb], ['and', Vc, ['or', Va, Vb]]]]]
    ].

%% Emits consecutive unrolled SHA-256 round forms while rotating the 8 state variable names each step.
xa_air_rt_w1d_sha_rounds_loop(Idx, N, IsSched, Stvars, Acc) ->
    case (Idx >= N) of
        true -> lists:reverse(Acc);
        false ->
            Frm = xa_air_rt_w1d_sha_round_form(Idx, IsSched, Stvars),
            Nst = [
                al_nth(7, Stvars),
                al_nth(0, Stvars),
                al_nth(1, Stvars),
                al_nth(2, Stvars),
                al_nth(3, Stvars),
                al_nth(4, Stvars),
                al_nth(5, Stvars),
                al_nth(6, Stvars)
            ],
            xa_air_rt_w1d_sha_rounds_loop((Idx + 1), N, IsSched, Nst, [Frm | Acc])
    end.

%% Constructs the noguard rt_w1d_sha256_block_scalar routine with 8x-unrolled 64-round compression
%% (eliminating state-rotation swaps) over a stack-allocated 264-byte message schedule scratch buffer.
xa_air_rt_w1d_sha256_block_routine() ->
    Stvars = [a, b, c, d, e, f, g, h],
    Stvars4 = [e, f, g, h, a, b, c, d],
    R03 = xa_air_rt_w1d_sha_rounds_loop(0, 4, nil, Stvars, nil),
    R47 = xa_air_rt_w1d_sha_rounds_loop(0, 4, nil, Stvars4, nil),
    RSched8 = xa_air_rt_w1d_sha_rounds_loop(0, 8, true, Stvars, nil),
    [
        routine,
        "rt_w1d_sha256_block_scalar",
        [[st, ptr], [blk, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [[wbuf, ptr, [alloca, 264]]],
            [store, i64, wbuf, 256, ['ptr->i64', st]],
            [
                'let',
                [
                    [kptr, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha_k64"]]]],
                    [wp, ptr, wbuf],
                    [bp, ptr, ['i64->ptr', blk]],
                    [a, i64, [zext, i64, [load, i32, st, 0]]],
                    [b, i64, [zext, i64, [load, i32, st, 4]]],
                    [c, i64, [zext, i64, [load, i32, st, 8]]],
                    [d, i64, [zext, i64, [load, i32, st, 12]]],
                    [e, i64, [zext, i64, [load, i32, st, 16]]],
                    [f, i64, [zext, i64, [load, i32, st, 20]]],
                    [g, i64, [zext, i64, [load, i32, st, 24]]],
                    [h, i64, [zext, i64, [load, i32, st, 28]]],
                    ['rem', i64, 2]
                ],
                [
                    progn,
                    [
                        while,
                        ['>', 'rem', 0],
                        [
                            progn,
                            ['let' | [[[q01, i64, [bswap64, [load, i64, bp, 0]]], [q23, i64, [bswap64, [load, i64, bp, 8]]]] | R03]],
                            ['set!', wp, ['ptr+', wp, 16]],
                            ['set!', kptr, ['ptr+', kptr, 32]],
                            ['let' | [[[q01, i64, [bswap64, [load, i64, bp, 16]]], [q23, i64, [bswap64, [load, i64, bp, 24]]]] | R47]],
                            ['set!', bp, ['ptr+', bp, 32]],
                            ['set!', wp, ['ptr+', wp, 16]],
                            ['set!', kptr, ['ptr+', kptr, 32]],
                            ['set!', 'rem', ['-', 'rem', 1]]
                        ]
                    ],
                    ['set!', 'rem', 6],
                    [
                        while,
                        ['>', 'rem', 0],
                        [progn | (RSched8 ++ [
                            ['set!', wp, ['ptr+', wp, 32]],
                            ['set!', kptr, ['ptr+', kptr, 64]],
                            ['set!', 'rem', ['-', 'rem', 1]]
                        ])]
                    ],
                    [
                        'let',
                        [[stp, ptr, ['i64->ptr', [load, i64, wbuf, 256]]]],
                        [store, i32, stp, 0, [trunc, i32, ['+', [zext, i64, [load, i32, stp, 0]], a]]],
                        [store, i32, stp, 4, [trunc, i32, ['+', [zext, i64, [load, i32, stp, 4]], b]]],
                        [store, i32, stp, 8, [trunc, i32, ['+', [zext, i64, [load, i32, stp, 8]], c]]],
                        [store, i32, stp, 12, [trunc, i32, ['+', [zext, i64, [load, i32, stp, 12]], d]]],
                        [store, i32, stp, 16, [trunc, i32, ['+', [zext, i64, [load, i32, stp, 16]], e]]],
                        [store, i32, stp, 20, [trunc, i32, ['+', [zext, i64, [load, i32, stp, 20]], f]]],
                        [store, i32, stp, 24, [trunc, i32, ['+', [zext, i64, [load, i32, stp, 24]], g]]],
                        [store, i32, stp, 28, [trunc, i32, ['+', [zext, i64, [load, i32, stp, 28]], h]]]
                    ]
                ]
            ]
        ]
    ].

%% Stage-0 tail-recursive membership test used when constructing static 256-byte lookup tables.
xa_air_rt_w1d_in_list_p(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (X =:= al_car(Xs)) of
            true -> true;
            false -> xa_air_rt_w1d_in_list_p(X, al_cdr(Xs))
        end
    end.

%% Builds a 256-byte 0/1 classification LUT (whitespace or S-exp delimiters) in reverse countdown order.
xa_air_rt_w1d_lut256_rev(I, Vals, Acc) ->
    case (I < 0) of
        true -> Acc;
        false ->
            V = case al_truthy(xa_air_rt_w1d_in_list_p(I, Vals)) of
                true -> 1;
                false -> 0
            end,
            xa_air_rt_w1d_lut256_rev((I - 1), Vals, [V | Acc])
    end.

%% Builds 32-byte splat rows (one per byte value, in the order of the reversed list `rvals`) for the AVX2 byte
%% classifiers (rt_w1x_skip_ws_avx / rt_w1x_scan_atom_avx).
xa_air_rt_w1d_splats32_rev(Rvals, Acc) ->
    case (Rvals =:= nil orelse Rvals =:= []) of
        true -> Acc;
        false -> xa_air_rt_w1d_splats32_rev(al_cdr(Rvals), xa_air_rt_w1d_rep_rev(al_car(Rvals), 32, Acc))
    end.

%% Builds the little-endian u64 table hmask[k] = 2^32 - 2^k (bits k..31), k = 0..32: ANDing a byte-match bitmask of
%% an overlapping final block with hmask[k] drops its first k (already scanned) bytes with no variable shift.
xa_air_rt_w1d_hmask_rev(K, Acc) ->
    case (K < 0) of
        true -> Acc;
        false ->
            W = (4294967296 - al_wrap((1 bsl K))),
            B0 = (W band 255),
            B1 = ((W bsr 8) band 255),
            B2 = ((W bsr 16) band 255),
            B3 = ((W bsr 24) band 255),
            xa_air_rt_w1d_hmask_rev((K - 1), [B0 | [B1 | [B2 | [B3 | [0 | [0 | [0 | [0 | Acc]]]]]]]])
    end.

%% Prepends n copies of byte b onto acc.
xa_air_rt_w1d_rep_rev(B, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_air_rt_w1d_rep_rev(B, (N - 1), [B | Acc])
    end.

%% Exports Wave 1 Data static (data ...) forms: canonical empty HAMT map, 256 single-byte strings,
%% SHA-256 H0/K tables, scanner LUTs, and data-structure error/formatting strings.
xa_air_rt_w1d_data() ->
    EmptyMapRaw = [
        data,
        "rt_d_empty_map_raw",
        "raw",
        [168, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0]
    ],
    ByteStrs = [data, "rt_d_byte_strs", "raw", xa_air_rt_w1d_byte_strs_rev(255, nil)],
    ShaH0 = [
        data,
        "rt_d_sha_h0",
        "raw",
        xa_air_rt_w1d_u32s_to_le([1779033703, 3144134277, 1013904242, 2773480762, 1359893119, 2600822924, 528734635, 1541459225])
    ],
    ShaK = [
        data,
        "rt_d_sha_k",
        "raw",
        xa_air_rt_w1d_u32s_to_le(
            [
                1116352408,
                1899447441,
                3049323471,
                3921009573,
                961987163,
                1508970993,
                2453635748,
                2870763221,
                3624381080,
                310598401,
                607225278,
                1426881987,
                1925078388,
                2162078206,
                2614888103,
                3248222580,
                3835390401,
                4022224774,
                264347078,
                604807628,
                770255983,
                1249150122,
                1555081692,
                1996064986,
                2554220882,
                2821834349,
                2952996808,
                3210313671,
                3336571891,
                3584528711,
                113926993,
                338241895,
                666307205,
                773529912,
                1294757372,
                1396182291,
                1695183700,
                1986661051,
                2177026350,
                2456956037,
                2730485921,
                2820302411,
                3259730800,
                3345764771,
                3516065817,
                3600352804,
                4094571909,
                275423344,
                430227734,
                506948616,
                659060556,
                883997877,
                958139571,
                1322822218,
                1537002063,
                1747873779,
                1955562222,
                2024104815,
                2227730452,
                2361852424,
                2428436474,
                2756734187,
                3204031479,
                3329325298
            ]
        )
    ],
    ShaK64 = [
        data,
        "rt_d_sha_k64",
        "raw",
        xa_air_rt_w1d_u32s_to_u64_le(
            [
                1116352408,
                1899447441,
                3049323471,
                3921009573,
                961987163,
                1508970993,
                2453635748,
                2870763221,
                3624381080,
                310598401,
                607225278,
                1426881987,
                1925078388,
                2162078206,
                2614888103,
                3248222580,
                3835390401,
                4022224774,
                264347078,
                604807628,
                770255983,
                1249150122,
                1555081692,
                1996064986,
                2554220882,
                2821834349,
                2952996808,
                3210313671,
                3336571891,
                3584528711,
                113926993,
                338241895,
                666307205,
                773529912,
                1294757372,
                1396182291,
                1695183700,
                1986661051,
                2177026350,
                2456956037,
                2730485921,
                2820302411,
                3259730800,
                3345764771,
                3516065817,
                3600352804,
                4094571909,
                275423344,
                430227734,
                506948616,
                659060556,
                883997877,
                958139571,
                1322822218,
                1537002063,
                1747873779,
                1955562222,
                2024104815,
                2227730452,
                2361852424,
                2428436474,
                2756734187,
                3204031479,
                3329325298
            ]
        )
    ],
    LutWs = [data, "rt_d_lut_ws", "raw", xa_air_rt_w1d_lut256_rev(255, [9, 10, 13, 32], nil)],
    LutDelim = [
        data,
        "rt_d_lut_delim",
        "raw",
        xa_air_rt_w1d_lut256_rev(255, [9, 10, 13, 32, 34, 39, 40, 41, 44, 59, 96], nil)
    ],
    SimdWs = [data, "rt_d_simd_ws", "raw", xa_air_rt_w1d_splats32_rev(lists:reverse([9, 10, 13, 32]), nil)],
    SimdHmask = [data, "rt_d_simd_hmask", "raw", xa_air_rt_w1d_hmask_rev(32, nil)],
    SimdDelim = [
        data,
        "rt_d_simd_delim",
        "raw",
        xa_air_rt_w1d_splats32_rev(lists:reverse([9, 10, 13, 32, 34, 39, 40, 41, 44, 59, 96]), nil)
    ],
    Bit32 = [
        data,
        "rt_d_bit32",
        "raw",
        xa_air_rt_w1d_u32s_to_le(
            [
                1,
                2,
                4,
                8,
                16,
                32,
                64,
                128,
                256,
                512,
                1024,
                2048,
                4096,
                8192,
                16384,
                32768,
                65536,
                131072,
                262144,
                524288,
                1048576,
                2097152,
                4194304,
                8388608,
                16777216,
                33554432,
                67108864,
                134217728,
                268435456,
                536870912,
                1073741824,
                2147483648
            ]
        )
    ],
    Strs = [
        [data, "rt_d_msg_not_map", "string", "Expected map\n"],
        [data, "rt_d_msg_not_slice", "string", "Expected slice\n"],
        [data, "rt_d_msg_depth", "string", "Maximum recursion depth exceeded\n"],
        [
            data,
            "rt_d_msg_i32_rng",
            "string",
            "i32 element out of range (expected -2147483648..2147483647)\n"
        ],
        [data, "rt_d_msg_u8_rng", "string", "u8 element out of range (expected 0..255)\n"],
        [data, "rt_d_msg_f32add_len", "string", "f32-vec-add length mismatch\n"],
        [data, "rt_d_msg_i32add_len", "string", "i32-vec-add length mismatch\n"],
        [data, "rt_d_msg_nul", "string", "Path contains interior NUL byte\n"],
        [data, "rt_d_fmt_map_pfx", "string", "#<map:"],
        [data, "rt_d_fmt_pid_pfx", "string", "#<pid:"],
        [data, "rt_d_fmt_fut", "string", "#<future>"],
        [data, "rt_d_fmt_f64v_pfx", "string", "#<f64-vec:"],
        [data, "rt_d_fmt_i64v_pfx", "string", "#<i64-vec:"],
        [data, "rt_d_fmt_f32v_pfx", "string", "#<f32-vec:"],
        [data, "rt_d_fmt_i32v_pfx", "string", "#<i32-vec:"],
        [data, "rt_d_fmt_u8v_pfx", "string", "#<u8-vec:"],
        [data, "rt_d_fmt_gt", "string", ">"],
        [data, "rt_d_fmt_squote", "string", "'"],
        [data, "rt_d_fmt_dotch", "string", "."],
        [data, "rt_d_fmt_bar", "string", "|"],
        [data, "rt_d_fmt_esc_nl", "string", "\\n"],
        [data, "rt_d_fmt_esc_tab", "string", "\\t"],
        [data, "rt_d_fmt_esc_cr", "string", "\\r"],
        [data, "rt_d_w1d_io", "string", "File I/O error\n"]
    ],
    [EmptyMapRaw | [ByteStrs | [ShaH0 | [ShaK | [ShaK64 | [LutWs | [LutDelim | [SimdWs | [SimdHmask | [SimdDelim | [Bit32 | Strs]]]]]]]]]]].

%% Returns Wave 1 Data error traps, sandbox-tick/nursery checks, bounds validation,
%% and numeric/BigInt/f64/f32 value conversion helper routines.
xa_air_rt_w1d_helper_routines() ->
    [
        [
            routine,
            "rt_err_not_map",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_not_map"]]
        ],
        [
            routine,
            "rt_err_not_slice",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_not_slice"]]
        ],
        [
            routine,
            "rt_err_depth",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_depth"]]
        ],
        [
            routine,
            "rt_err_i32_rng",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_i32_rng"]]
        ],
        [
            routine,
            "rt_err_u8_rng",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_u8_rng"]]
        ],
        [
            routine,
            "rt_err_vsz",
            [[mx, i64]],
            '->',
            nil,
            [attrs, noreturn],
            [
                'let*',
                [
                    [
                        m1,
                        val,
                        [
                            call,
                            "rt_str_append2",
                            [data, "rt_d_ef_vsz1"],
                            [call, "rt_b_number_to_string", ['fix-word', [shl, mx, 3]]]
                        ]
                    ],
                    [m2, val, [call, "rt_str_append2", m1, [data, "rt_d_ef_vsz2"]]]
                ],
                [tailcall, "rt_fatal_str", m2]
            ]
        ],
        [
            routine,
            "rt_err_not_f64",
            [[w, i64]],
            '->',
            nil,
            [attrs, noreturn],
            [tailcall, "rt_err_expects", [data, "rt_d_ef_f64"], w]
        ],
        [
            routine,
            "rt_err_not_i64v",
            [[w, i64]],
            '->',
            nil,
            [attrs, noreturn],
            [tailcall, "rt_err_expects", [data, "rt_d_ef_i64v"], w]
        ],
        [
            routine,
            "rt_err_not_f64v",
            [[w, i64]],
            '->',
            nil,
            [attrs, noreturn],
            [tailcall, "rt_err_expects", [data, "rt_d_ef_f64v"], w]
        ],
        [
            routine,
            "rt_err_not_f32v",
            [[w, i64]],
            '->',
            nil,
            [attrs, noreturn],
            [tailcall, "rt_err_expects", [data, "rt_d_ef_f32v"], w]
        ],
        [
            routine,
            "rt_err_not_i32v",
            [[w, i64]],
            '->',
            nil,
            [attrs, noreturn],
            [tailcall, "rt_err_expects", [data, "rt_d_ef_i32v"], w]
        ],
        [
            routine,
            "rt_err_not_u8v",
            [[w, i64]],
            '->',
            nil,
            [attrs, noreturn],
            [tailcall, "rt_err_expects", [data, "rt_d_ef_u8v"], w]
        ],
        [
            routine,
            "rt_err_f32add_len",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_f32add_len"]]
        ],
        [
            routine,
            "rt_err_i32add_len",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_i32add_len"]]
        ],
        [
            routine,
            "rt_err_nul",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_nul"]]
        ],
        [
            routine,
            "rt_err_io",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_w1d_io"]]
        ],
        [
            routine,
            "rt_w1d_err_not_map_val",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_not_map"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w1d_err_not_slice_val",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_not_slice"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w1d_err_not_str_val",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_not_str"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w1d_err_not_num_val",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_not_num"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w1d_err_not_i64v_val",
            [[w, i64]],
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_not_i64v", w],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w1d_err_not_f64v_val",
            [[w, i64]],
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_not_f64v", w],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w1d_err_not_f32v_val",
            [[w, i64]],
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_not_f32v", w],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w1d_err_not_i32v_val",
            [[w, i64]],
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_not_i32v", w],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w1d_err_not_u8v_val",
            [[w, i64]],
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_not_u8v", w],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w1d_err_i32_rng_val",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_i32_rng"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w1d_err_u8_rng_val",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_u8_rng"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w1d_err_len_type_val",
            [[v, val]],
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_len_type", v],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w1d_err_expects_val",
            [[pfx, val], [w, i64]],
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_expects", pfx, w],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w1d_sb_charge",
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
            "rt_w1d_in_nursery",
            [[obj, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [ns, i64, ['tc-load', 'nursery-start']],
                    [ab, i64, ['tc-load', 'arena-base']],
                    [lo, i64, ['if', ['u<', ns, ab], ab, ns]],
                    [ne, i64, ['tc-load', 'nursery-end']]
                ],
                [ret, ['if', ['and', ['u>=', obj, lo], ['u<', obj, ne]], 1, 0]]
            ]
        ],
        [
            routine,
            "rt_w1d_alloc_big2",
            [[sign, i64], [lo, i64]],
            '->',
            [val],
            [
                'let*',
                [[p, i64, [call, "rt_alloc", 32]], [pp, ptr, ['i64->ptr', p]]],
                [store, i64, pp, 0, 8240],
                [store, i64, pp, 8, sign],
                [store, i64, pp, 16, 2],
                [store, i32, pp, 24, [trunc, i32, lo]],
                [store, i32, pp, 28, [trunc, i32, [shr, lo, 32]]],
                [ret, ['i64->val', ['or', p, 6]]]
            ]
        ],
        [
            routine,
            "rt_w1d_u64_to_val",
            [[u, i64]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['u<=', u, 1152921504606846975], [ret, ['fix-word', [shl, u, 3]]]],
            [tailcall, "rt_w1d_alloc_big2", 1, u]
        ],
        [
            routine,
            "rt_w1d_i64_to_val",
            [[x, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['and', ['>=', x, -1152921504606846976], ['<=', x, 1152921504606846975]],
                [ret, ['fix-word', [shl, x, 3]]]
            ],
            [
                'if',
                ['>', x, 0],
                [tailcall, "rt_w1d_alloc_big2", 1, x],
                [tailcall, "rt_w1d_alloc_big2", -1, ['-', 0, x]]
            ]
        ],
        [
            routine,
            "rt_w1d_i128_to_val",
            [[lo, i64], [hi, i64]],
            '->',
            [val],
            ['if', ['==', hi, [sar, lo, 63]], [tailcall, "rt_w1d_i64_to_val", lo]],
            [
                'let',
                [[sign, i64, 1], [mlo, i64, lo], [mhi, i64, hi]],
                [
                    'if',
                    ['<', hi, 0],
                    [
                        progn,
                        ['set!', sign, -1],
                        [
                            'let',
                            [[nlo, i64, ['xor', lo, -1]], [nhi, i64, ['xor', hi, -1]]],
                            ['set!', mlo, ['+', nlo, 1]],
                            ['set!', mhi, ['+', nhi, ['if', ['u<', mlo, nlo], 1, 0]]]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [nl, i64, ['if', ['==', mhi, 0], 2, ['if', ['==', [shr, mhi, 32], 0], 3, 4]]],
                        [totb, i64, ['and', ['+', 24, ['*', nl, 4], 7], -8]],
                        [p, i64, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', p]]
                    ],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 48]],
                    [store, i64, pp, 8, sign],
                    [store, i64, pp, 16, nl],
                    [store, i32, pp, 24, [trunc, i32, mlo]],
                    [store, i32, pp, 28, [trunc, i32, [shr, mlo, 32]]],
                    ['if', ['>', nl, 2], [store, i32, pp, 32, [trunc, i32, mhi]]],
                    ['if', ['>', nl, 3], [store, i32, pp, 36, [trunc, i32, [shr, mhi, 32]]]],
                    [ret, ['i64->val', ['or', p, 6]]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_val_to_low_u64",
            [[x, val]],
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
                    [
                        [op, ptr, ['i64->ptr', ['-', w, 6]]],
                        [sign, i64, [load, i64, op, 8]],
                        [nl, i64, [load, i64, op, 16]]
                    ],
                    ['if', ['<=', nl, 0], [ret, 0]],
                    [
                        'let',
                        [[mag, i64, [zext, i64, [load, i32, op, 24]]]],
                        ['if', ['>', nl, 1], ['set!', mag, ['or', mag, [shl, [zext, i64, [load, i32, op, 28]], 32]]]],
                        [ret, ['if', ['<', sign, 0], ['-', 0, mag], mag]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_val_to_i64",
            [[x, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let-mv',
                [[lane, i64], [ok, i64]],
                [call, "rt_try_unbox_i64", x],
                ['if', ['==', ok, 0], [progn, ['call-void', "rt_err_not_num"], [ret, 0]]],
                [ret, lane]
            ]
        ],
        [
            routine,
            "rt_w1d_val_to_i32",
            [[x, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', x]]],
                [
                    'if',
                    ['!=', ['and', w, 7], 0],
                    [
                        progn,
                        ['if', ['==', ['and', w, 7], 6], ['call-void', "rt_err_i32_rng"], ['call-void', "rt_err_not_num"]],
                        [ret, 0]
                    ]
                ],
                [
                    'let',
                    [[v, i64, [sar, w, 3]]],
                    [
                        'if',
                        ['or', ['<', v, -2147483648], ['>', v, 2147483647]],
                        [progn, ['call-void', "rt_err_i32_rng"], [ret, 0]]
                    ],
                    [ret, v]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_val_to_u8",
            [[x, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', x]]],
                [
                    'if',
                    ['!=', ['and', w, 7], 0],
                    [
                        progn,
                        ['if', ['==', ['and', w, 7], 6], ['call-void', "rt_err_u8_rng"], ['call-void', "rt_err_not_num"]],
                        [ret, 0]
                    ]
                ],
                [
                    'let',
                    [[v, i64, [sar, w, 3]]],
                    ['if', ['or', ['<', v, 0], ['>', v, 255]], [progn, ['call-void', "rt_err_u8_rng"], [ret, 0]]],
                    [ret, v]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_big_to_f64",
            [[x, val]],
            '->',
            [f64],
            [attrs, noguard],
            [
                'let*',
                [
                    [obj, i64, ['-', ['val->i64', x], 6]],
                    [sign, i64, [load, i64, ['i64->ptr', obj], 8]],
                    [nl, i64, [load, i64, ['i64->ptr', obj], 16]],
                    [lbase, i64, ['+', obj, 24]]
                ],
                [
                    while,
                    ['>', nl, 0],
                    [
                        'if',
                        ['!=', [zext, i64, [load, i32, ['i64->ptr', lbase], ['*', ['-', nl, 1], 4]]], 0],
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
                        [l0, i64, [zext, i64, [load, i32, ['i64->ptr', lbase], ['*', top_idx, 4]]]],
                        [hi64, i64, [shl, l0, 32]],
                        [lo32, i64, 0],
                        [sticky, i64, 0]
                    ],
                    [
                        'if',
                        ['>=', top_idx, 1],
                        [
                            'set!',
                            hi64,
                            ['or', hi64, [zext, i64, [load, i32, ['i64->ptr', lbase], ['*', ['-', top_idx, 1], 4]]]]
                        ]
                    ],
                    [
                        'if',
                        ['>=', top_idx, 2],
                        ['set!', lo32, [zext, i64, [load, i32, ['i64->ptr', lbase], ['*', ['-', top_idx, 2], 4]]]]
                    ],
                    [
                        'let',
                        [[si, i64, ['-', top_idx, 2]]],
                        [
                            while,
                            ['>', si, 0],
                            ['set!', si, ['-', si, 1]],
                            ['set!', sticky, ['or', sticky, [zext, i64, [load, i32, ['i64->ptr', lbase], ['*', si, 4]]]]]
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
        ],
        [
            routine,
            "rt_w1d_val_to_f64",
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
                        'let',
                        [[hdr, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 0]]],
                        ['if', ['==', ['and', hdr, 248], 216], [ret, [load, f64, ['i64->ptr', ['-', w, 5]], 8]]]
                    ]
                ],
                ['if', ['==', tg, 6], [tailcall, "rt_w1d_big_to_f64", x]],
                ['call-void', "rt_err_not_f64", w],
                [ret, [f, 0.0]]
            ]
        ],
        [
            routine,
            "rt_w1d_scalar_f64",
            [[x, val]],
            '->',
            [f64],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', x]]],
                [
                    'if',
                    ['==', ['and', w, 7], 5],
                    [
                        'if',
                        ['==', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 216],
                        [ret, [load, f64, ['i64->ptr', ['-', w, 5]], 8]]
                    ]
                ],
                ['call-void', "rt_err_not_f64", w],
                [ret, [f, 0.0]]
            ]
        ],
        [routine, "rt_w1d_f64_box", [[x, f64]], '->', [val], [attrs, noguard], [tailcall, "rt_f64_box", x]],
        [
            routine,
            "rt_w1d_val_to_f32_bits",
            [[x, val]],
            '->',
            [i32],
            [attrs, noguard],
            [
                'let*',
                [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
                [
                    'if',
                    ['==', tg, 0],
                    [
                        'let',
                        [[v, i64, [sar, w, 3]]],
                        ['if', ['==', v, 0], [ret, [trunc, i32, 0]]],
                        [
                            'let*',
                            [
                                [neg, i64, ['if', ['<', v, 0], 1, 0]],
                                [mag, i64, ['if', ['!=', neg, 0], ['-', 0, v], v]],
                                [lz, i64, [clz, mag]],
                                [norm64, i64, [shl, mag, lz]],
                                [exp, i64, ['-', 63, lz]],
                                [mant, i64, [shr, norm64, 40]],
                                [rem40, i64, ['and', norm64, 1099511627775]],
                                [rnd, i64, [shr, rem40, 39]],
                                [stk, i64, ['and', rem40, 549755813887]]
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
                                            ['!=', [shr, mant, 24], 0],
                                            [progn, ['set!', mant, [shr, mant, 1]], ['set!', exp, ['+', exp, 1]]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[fbits, i64, ['or', [shl, ['+', exp, 127], 23], ['and', mant, 8388607]]]],
                                ['if', ['!=', neg, 0], ['set!', fbits, ['or', fbits, 2147483648]]],
                                [ret, [trunc, i32, fbits]]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let',
                        [[hdr, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 0]]],
                        [
                            'if',
                            ['==', ['and', hdr, 248], 216],
                            [ret, ['f32->bits', ['f64->f32', [load, f64, ['i64->ptr', ['-', w, 5]], 8]]]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', tg, 6],
                    [
                        'let*',
                        [
                            [obj, i64, ['-', w, 6]],
                            [sign, i64, [load, i64, ['i64->ptr', obj], 8]],
                            [nl, i64, [load, i64, ['i64->ptr', obj], 16]],
                            [lbase, i64, ['+', obj, 24]]
                        ],
                        [
                            while,
                            ['>', nl, 0],
                            [
                                'if',
                                ['!=', [zext, i64, [load, i32, ['i64->ptr', lbase], ['*', ['-', nl, 1], 4]]], 0],
                                [break],
                                ['set!', nl, ['-', nl, 1]]
                            ]
                        ],
                        ['if', ['<=', nl, 0], [ret, [trunc, i32, ['if', ['<', sign, 0], -2147483648, 0]]]],
                        [
                            'let*',
                            [
                                [top_idx, i64, ['-', nl, 1]],
                                [l0, i64, [zext, i64, [load, i32, ['i64->ptr', lbase], ['*', top_idx, 4]]]],
                                [hi64, i64, [shl, l0, 32]],
                                [lo32, i64, 0],
                                [sticky, i64, 0]
                            ],
                            [
                                'if',
                                ['>=', top_idx, 1],
                                [
                                    'set!',
                                    hi64,
                                    ['or', hi64, [zext, i64, [load, i32, ['i64->ptr', lbase], ['*', ['-', top_idx, 1], 4]]]]
                                ]
                            ],
                            [
                                'if',
                                ['>=', top_idx, 2],
                                ['set!', lo32, [zext, i64, [load, i32, ['i64->ptr', lbase], ['*', ['-', top_idx, 2], 4]]]]
                            ],
                            [
                                'let',
                                [[si, i64, ['-', top_idx, 2]]],
                                [
                                    while,
                                    ['>', si, 0],
                                    ['set!', si, ['-', si, 1]],
                                    ['set!', sticky, ['or', sticky, [zext, i64, [load, i32, ['i64->ptr', lbase], ['*', si, 4]]]]]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [lz, i64, [clz, hi64]],
                                    [norm64, i64, ['if', ['>', lz, 0], ['or', [shl, hi64, lz], [shr, lo32, ['-', 32, lz]]], hi64]],
                                    [rem_lo32, i64, ['if', ['>', lz, 0], ['and', [shl, lo32, lz], 4294967295], lo32]],
                                    [exp, i64, ['-', ['+', [shl, top_idx, 5], 31], lz]],
                                    [mant, i64, [shr, norm64, 40]],
                                    [rem40, i64, ['and', norm64, 1099511627775]],
                                    [rnd, i64, [shr, rem40, 39]],
                                    [stk, i64, ['or', ['and', rem40, 549755813887], ['or', rem_lo32, sticky]]]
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
                                                ['!=', [shr, mant, 24], 0],
                                                [progn, ['set!', mant, [shr, mant, 1]], ['set!', exp, ['+', exp, 1]]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'let*',
                                    [
                                        [bexp, i64, ['+', exp, 127]],
                                        [fbits, i64, ['if', ['>=', bexp, 255], 2139095040, ['or', [shl, bexp, 23], ['and', mant, 8388607]]]]
                                    ],
                                    ['if', ['<', sign, 0], ['set!', fbits, ['or', fbits, 2147483648]]],
                                    [ret, [trunc, i32, fbits]]
                                ]
                            ]
                        ]
                    ]
                ],
                ['call-void', "rt_err_not_num"],
                [ret, [trunc, i32, 0]]
            ]
        ],
        [
            routine,
            "rt_w1d_idx_bounds",
            [[idx, val], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[wi, i64, ['val->i64', idx]]],
                ['if', ['!=', ['and', wi, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, 0]]],
                [
                    'let',
                    [[i, i64, [sar, wi, 3]]],
                    ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                    ['if', ['or', ['<', i, 0], ['>=', i, n]], [progn, ['call-void', "rt_prim_oob"], [ret, 0]]],
                    [ret, i]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_u64_to_str",
            [[u, i64]],
            '->',
            [val],
            [
                'let',
                [[tmp, i64, u], [nd, i64, 1]],
                [while, ['u>=', tmp, 10], ['set!', nd, ['+', nd, 1]], ['set!', tmp, [udiv, tmp, 10]]],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc", nd]],
                        [oo, i64, ['-', ['val->i64', out], 2]],
                        ['rem', i64, u],
                        [idx, i64, ['-', nd, 1]]
                    ],
                    [
                        while,
                        ['u>=', 'rem', 10],
                        [store, i8, ['i64->ptr', ['+', oo, 16]], idx, [trunc, i8, ['+', [urem, 'rem', 10], 48]]],
                        ['set!', 'rem', [udiv, 'rem', 10]],
                        ['set!', idx, ['-', idx, 1]]
                    ],
                    [store, i8, ['i64->ptr', ['+', oo, 16]], idx, [trunc, i8, ['+', 'rem', 48]]],
                    [ret, out]
                ]
            ]
        ]
    ].

%% Typed Alien-S unsigned lexicographic byte comparator (`rt_w1d_cmp_bytes`, 4-i64 flattened slice ABI, noguard).
%% Compares 8 bytes per step (little-endian words: the lowest differing byte is the first difference), then
%% one overlapping word ending at `lim` (ranked by its first differing byte); shorter slices use the byte loop; `tie`
%% (the length order) is computed first so the lengths are dead in the loops. Every `at`/`load-u64`
%% is checked, and the bounds facts (`lim <= len`, loop conditions, `i >= 0`) let the expander drop all checks.
xa_air_rt_w1d_cmp_bytes_routine() ->
    xa_air_rt_s_expand(
        [
            def,
            rt_w1d_cmp_bytes,
            [[a, [slice, u8]], [b, [slice, u8]]],
            '->',
            i64,
            [
                'let*',
                [
                    [la, i64, [len, a]],
                    [lb, i64, [len, b]],
                    [lim, i64, ['if', ['<', la, lb], la, lb]],
                    [tie, i64, ['if', ['<', la, lb], -1, ['if', ['>', la, lb], 1, 0]]],
                    [i, i64, 0]
                ],
                [
                    'if',
                    ['>=', lim, 8],
                    [
                        'let*',
                        [[last, i64, ['-', lim, 8]]],
                        [
                            while,
                            ['<', i, last],
                            ['if', ['!=', ['load-u64', a, i], ['load-u64', b, i]], [break]],
                            ['set!', i, ['+', i, 8]]
                        ],
                        ['if', ['>', i, last], ['set!', i, last]],
                        [
                            'let*',
                            [[wa, i64, ['load-u64', a, i]], [wb, i64, ['load-u64', b, i]], [x, i64, ['bit-xor', wa, wb]]],
                            [
                                'if',
                                ['!=', x, 0],
                                [
                                    'let*',
                                    [
                                        [low7, i64, 9187201950435737471],
                                        [y, i64, ['bit-and', ['bit-or', ['+', ['bit-and', x, low7], low7], x], ['bit-xor', low7, -1]]],
                                        [f, i64, ['bit-and', y, ['-', 0, y]]],
                                        [m, i64, ['-', [shl, f, 1], 1]]
                                    ],
                                    [return, ['if', ['u<', ['bit-and', wa, m], ['bit-and', wb, m]], -1, 1]]
                                ]
                            ]
                        ],
                        [return, tie]
                    ]
                ],
                [
                    while,
                    ['<', i, lim],
                    [
                        'let*',
                        [[ca, i64, [at, a, i]], [cb, i64, [at, b, i]]],
                        ['if', ['!=', ca, cb], [return, ['if', ['<', ca, cb], -1, 1]]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [return, tie]
            ]
        ]
    ).

%% Typed Alien-S raw byte-slice equality leaf (`rt_w1d_eq_bytes_raw`, 4-i64 flattened slice ABI, noguard).
%% Equal lengths of 8+ bytes compare 8-byte words, finishing with one overlapping word ending at `n`;
%% shorter slices use the checked byte loop. `n = (len a) = (len b)` and the loop conditions prove every access.
%% On x86-64 it tail-calls the 16-byte SSE2 compare rt_w1x_eq_bytes (same result, same read range).
xa_air_rt_w1d_eq_bytes_raw_routine() ->
    xa_air_rt_w1d_with_x64_arm(
        xa_air_rt_w1d_eq_bytes_raw_portable(),
        [[tailcall, "rt_w1x_eq_bytes", 'xa-s-base-a', 'xa-s-len-a', 'xa-s-base-b', 'xa-s-len-b']]
    ).

%% Wraps a `(routine name params -> rets (attrs ...) stmts...)` form's statements as the portable arm of an
%% `(impl ...)` whose x86-64 arm is `x86-stmts`.
xa_air_rt_w1d_with_x64_arm(Rform, X86Stmts) ->
    ([
    al_nth(0, Rform),
    al_nth(1, Rform),
    al_nth(2, Rform),
    al_nth(3, Rform),
    al_nth(4, Rform),
    al_nth(5, Rform)
] ++ [[impl, ['x86-64' | X86Stmts], [portable | al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(Rform))))))]]]).

%% The typed Alien-S portable body of `rt_w1d_eq_bytes_raw` (see xa-air-rt-w1d-eq-bytes-raw-routine).
xa_air_rt_w1d_eq_bytes_raw_portable() ->
    xa_air_rt_s_expand(
        [
            def,
            rt_w1d_eq_bytes_raw,
            [[a, [slice, u8]], [b, [slice, u8]]],
            '->',
            i64,
            [
                'let*',
                [[n, i64, [len, a]], [i, i64, 0]],
                ['if', ['!=', n, [len, b]], [return, 0]],
                [
                    'if',
                    ['>=', n, 8],
                    [
                        'let*',
                        [[last, i64, ['-', n, 8]]],
                        [
                            while,
                            ['<', i, last],
                            ['if', ['!=', ['load-u64', a, i], ['load-u64', b, i]], [return, 0]],
                            ['set!', i, ['+', i, 8]]
                        ],
                        [return, ['if', ['=', ['load-u64', a, last], ['load-u64', b, last]], 1, 0]]
                    ]
                ],
                [while, ['<', i, n], ['if', ['!=', [at, a, i], [at, b, i]], [return, 0]], ['set!', i, ['+', i, 1]]],
                [return, 1]
            ]
        ]
    ).

%% Returns Wave 1 Data persistent 32-way HAMT map routines, structural hashing,
%% FBIP in-place map updates, and total-order key sorting/range-lookup primitives.
xa_air_rt_w1d_map_routines() ->
    xa_append_fast(
        [
            [
                routine,
                "rt_w1d_hash_hnode",
                [[hn, val], [d, i64]],
                '->',
                [i64],
                [attrs, noguard],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    [
                        'if',
                        [
                            '==',
                            [
                                call,
                                "rt_w1d_sb_try_charge",
                                ['tc-load', base],
                                ['+', [shr, ['-', [shr, [load, i64, ['i64->ptr', ['-', ['val->i64', hn], 5]], 0], 8], 16], 3], 1]
                            ],
                            0
                        ],
                        [ret, 0]
                    ]
                ],
                [
                    'let*',
                    [
                        [op, ptr, ['i64->ptr', ['-', ['val->i64', hn], 5]]],
                        [hdr, i64, [load, i64, op, 0]],
                        [nslots, i64, [shr, ['-', [shr, hdr, 8], 16], 3]],
                        [acc, i64, 0],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<', i, nslots],
                        [
                            'let*',
                            [[el, val, [loadx, val, op, i, 8, 16]], [ew, i64, ['val->i64', el]]],
                            [
                                'if',
                                ['==', ['and', ew, 7], 1],
                                [
                                    'let*',
                                    [
                                        [ep, ptr, ['i64->ptr', ['-', ew, 1]]],
                                        [hk, i64, [call, "rt_w1d_hash_d", [load, val, ep, 8], d]],
                                        [hv, i64, [call, "rt_w1d_hash_d", [load, val, ep, 16], d]],
                                        [p, i64, ['*', ['xor', ['*', hk, 1099511628211], hv], 1099511628211]]
                                    ],
                                    ['set!', acc, ['+', acc, p]]
                                ],
                                ['set!', acc, ['+', acc, [call, "rt_w1d_hash_hnode", el, d]]]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, acc]
                ]
            ],
            [
                routine,
                "rt_w1d_hash_bytes",
                [[base, i64], [slen, i64]],
                '->',
                [i64],
                [attrs, noguard],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    [
                        'if',
                        ['==', [call, "rt_w1d_sb_try_charge", ['tc-load', base], ['+', [shr, slen, 6], 1]], 0],
                        [ret, 0]
                    ]
                ],
                [
                    'let*',
                    [
                        [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
                        [k1, i64, -1800455987208640293],
                        [a0, i64, ['xor', ['xor', -3750763034362895579, seed], slen]],
                        [h, i64, ['xor', ['*', a0, k1], [umulh, a0, k1]]],
                        [bp, ptr, ['i64->ptr', base]],
                        ['rem', i64, slen]
                    ],
                    [
                        while,
                        ['>=', 'rem', 8],
                        [
                            'let*',
                            [[w, i64, ['xor', [load, i64, bp, 0], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, w], [umulh, x, w]]],
                            ['set!', bp, ['ptr+', bp, 8]],
                            ['set!', 'rem', ['-', 'rem', 8]]
                        ]
                    ],
                    [
                        'if',
                        ['>=', 'rem', 4],
                        [
                            'let*',
                            [[w, i64, ['xor', [zext, i64, [load, i32, bp, 0]], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, w], [umulh, x, w]]],
                            ['set!', bp, ['ptr+', bp, 4]],
                            ['set!', 'rem', ['-', 'rem', 4]]
                        ]
                    ],
                    [
                        while,
                        ['>', 'rem', 0],
                        [
                            'let*',
                            [[b, i64, ['xor', [zext, i64, [load, i8, bp, 0]], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, b], [umulh, x, b]]],
                            ['set!', bp, ['ptr+', bp, 1]],
                            ['set!', 'rem', ['-', 'rem', 1]]
                        ]
                    ],
                    ['let', [[xf, i64, ['xor', h, seed]]], [ret, ['xor', ['*', xf, k1], [umulh, xf, k1]]]]
                ]
            ],
            [
                routine,
                "rt_w1d_mix_i64",
                [[v, i64]],
                '->',
                [i64],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
                        [h0, i64, ['xor', ['xor', v, seed], 5871781006564002453]],
                        [h1, i64, ['*', ['xor', h0, [shr, h0, 3]], 1099511628211]],
                        [h2, i64, ['*', ['xor', h1, [shr, h1, 33]], 1099511628211]],
                        [h3, i64, ['xor', h2, [shr, h2, 29]]]
                    ],
                    [ret, h3]
                ]
            ],
            [
                routine,
                "rt_w1d_hash_cost",
                [[w, i64], [d, i64]],
                '->',
                [i64],
                [attrs, noguard],
                [
                    'let',
                    [[tg, i64, ['and', w, 7]]],
                    ['if', ['==', tg, 1], [ret, ['if', ['<=', d, 0], 0, 1]]],
                    ['if', ['==', tg, 6], [ret, ['+', [shr, [load, i64, ['i64->ptr', ['-', w, 6]], 16], 6], 1]]],
                    [
                        'if',
                        ['and', ['==', tg, 5], ['>', d, 0]],
                        [
                            'let*',
                            [[hdr, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 0]], [sub, i64, ['and', hdr, 248]]],
                            [
                                'if',
                                ['==', sub, 104],
                                [
                                    'let',
                                    [[n, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 8]]],
                                    [ret, ['+', ['if', ['<', n, 32], n, 32], 1]]
                                ]
                            ],
                            [
                                'if',
                                ['or', ['==', sub, 120], ['==', sub, 152]],
                                ['let', [[n, i64, [shr, ['-', [shr, hdr, 8], 8], 3]]], [ret, ['+', ['if', ['<', n, 32], n, 32], 1]]]
                            ]
                        ]
                    ],
                    [ret, 0]
                ]
            ],
            [
                routine,
                "rt_w1d_hash_d",
                [[x, val], [d, i64]],
                '->',
                [i64],
                [attrs, noguard],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    [
                        'let',
                        [[cost, i64, [call, "rt_w1d_hash_cost", ['val->i64', x], d]]],
                        [
                            'if',
                            ['>', cost, 0],
                            ['if', ['==', [call, "rt_w1d_sb_try_charge", ['tc-load', base], cost], 0], [ret, 0]]
                        ]
                    ]
                ],
                [
                    'let*',
                    [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
                    ['if', ['==', tg, 3], [ret, [load, i64, ['i64->ptr', ['-', w, 3]], 16]]],
                    [
                        'if',
                        ['==', tg, 2],
                        [
                            'let*',
                            [[os, i64, ['-', w, 2]], [slen, i64, [load, i64, ['i64->ptr', os], 8]]],
                            [tailcall, "rt_w1d_hash_bytes", ['+', os, 16], slen]
                        ]
                    ],
                    ['if', ['==', tg, 4], [tailcall, "rt_w1d_mix_i64", [load, i64, ['i64->ptr', ['-', w, 4]], 8]]],
                    ['if', ['or', ['==', tg, 0], ['==', tg, 7]], [tailcall, "rt_w1d_mix_i64", w]],
                    [
                        'if',
                        ['==', tg, 6],
                        [
                            'let*',
                            [
                                [bp, ptr, ['i64->ptr', ['-', w, 6]]],
                                [sign, i64, [load, i64, bp, 8]],
                                [nl, i64, [load, i64, bp, 16]],
                                [h, i64, ['*', ['xor', -3750763034362895579, sign], 1099511628211]],
                                [i, i64, 0]
                            ],
                            ['set!', h, ['*', ['xor', h, nl], 1099511628211]],
                            [
                                while,
                                ['<', i, nl],
                                [
                                    'let',
                                    [[limb, i64, [zext, i64, [loadx, i32, bp, i, 4, 24]]]],
                                    ['set!', h, ['*', ['xor', h, limb], 1099511628211]],
                                    ['set!', i, ['+', i, 1]]
                                ]
                            ],
                            [ret, h]
                        ]
                    ],
                    [
                        'if',
                        ['==', tg, 1],
                        [
                            progn,
                            ['if', ['<=', d, 0], [ret, -3750763034362895579]],
                            [
                                'let*',
                                [
                                    [pp, ptr, ['i64->ptr', ['-', w, 1]]],
                                    [h1, i64, [call, "rt_w1d_hash_d", [load, val, pp, 8], ['-', d, 1]]],
                                    [h2, i64, [call, "rt_w1d_hash_d", [load, val, pp, 16], ['-', d, 1]]],
                                    [m, i64, ['*', ['xor', h1, -7046029254386353131], 1099511628211]]
                                ],
                                [ret, ['*', ['xor', h2, m], 1099511628211]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', tg, 5],
                        [
                            'let*',
                            [
                                [op, ptr, ['i64->ptr', ['-', w, 5]]],
                                [hdr, i64, [load, i64, op, 0]],
                                [sub, i64, ['and', hdr, 248]]
                            ],
                            [
                                'if',
                                ['==', sub, 216],
                                [
                                    'let',
                                    [[bits, i64, [load, i64, op, 8]]],
                                    ['if', ['==', [shl, bits, 1], 0], ['set!', bits, 0]],
                                    [tailcall, "rt_w1d_mix_i64", bits]
                                ]
                            ],
                            ['if', ['==', sub, 72], [tailcall, "rt_w1d_mix_i64", [load, i64, op, 8]]],
                            ['if', ['==', sub, 176], [tailcall, "rt_w1d_mix_i64", 45061]],
                            [
                                'if',
                                ['==', sub, 200],
                                [
                                    'let*',
                                    [
                                        [bstr, val, [load, val, op, 8]],
                                        [off, i64, [load, i64, op, 16]],
                                        [slen, i64, [load, i64, op, 24]],
                                        [bos, i64, ['-', ['val->i64', bstr], 2]]
                                    ],
                                    [tailcall, "rt_w1d_hash_bytes", ['+', ['+', bos, 16], off], slen]
                                ]
                            ],
                            [
                                'if',
                                ['==', sub, 168],
                                [
                                    progn,
                                    ['if', ['<=', d, 0], [ret, -3750763034362895579]],
                                    [
                                        'let*',
                                        [
                                            [cnt, i64, [load, i64, op, 8]],
                                            [root, val, [load, val, op, 16]],
                                            [base_h, i64, ['xor', ['*', cnt, 1099511628211], -7046029254386353131]]
                                        ],
                                        [
                                            'if',
                                            ['==', ['val->i64', root], 7],
                                            [ret, base_h],
                                            [ret, ['+', base_h, [call, "rt_w1d_hash_hnode", root, ['-', d, 1]]]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['==', sub, 104],
                                [
                                    progn,
                                    ['if', ['<=', d, 0], [ret, -3750763034362895579]],
                                    [
                                        'let*',
                                        [
                                            [n, i64, [load, i64, op, 8]],
                                            [lim, i64, ['if', ['<', n, 32], n, 32]],
                                            [h, i64, ['*', ['xor', -3750763034362895579, n], 1099511628211]],
                                            [i, i64, 0]
                                        ],
                                        [
                                            while,
                                            ['<', i, lim],
                                            [
                                                'let',
                                                [[eh, i64, [call, "rt_w1d_hash_d", [loadx, val, op, i, 8, 16], ['-', d, 1]]]],
                                                ['set!', h, ['*', ['xor', h, eh], 1099511628211]],
                                                ['set!', i, ['+', i, 1]]
                                            ]
                                        ],
                                        [ret, h]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['or', ['==', sub, 136], ['==', sub, 56]],
                                [
                                    'let*',
                                    [
                                        [n, i64, [load, i64, op, 8]],
                                        [lim, i64, ['if', ['<', n, 32], n, 32]],
                                        [h, i64, ['*', ['xor', -3750763034362895579, sub], 1099511628211]],
                                        [i, i64, 0]
                                    ],
                                    ['set!', h, ['*', ['xor', h, n], 1099511628211]],
                                    [
                                        while,
                                        ['<', i, lim],
                                        [
                                            'let',
                                            [[v, i64, [loadx, i64, op, i, 8, 16]]],
                                            ['if', ['and', ['==', sub, 56], ['==', [shl, v, 1], 0]], ['set!', v, 0]],
                                            ['set!', h, ['*', ['xor', h, v], 1099511628211]],
                                            ['set!', i, ['+', i, 1]]
                                        ]
                                    ],
                                    [ret, h]
                                ]
                            ],
                            [
                                'if',
                                ['or', ['==', sub, 88], ['==', sub, 184], ['==', sub, 248]],
                                [
                                    'let*',
                                    [
                                        [n, i64, [load, i64, op, 8]],
                                        [lim, i64, ['if', ['<', n, 32], n, 32]],
                                        [h, i64, ['*', ['xor', -3750763034362895579, sub], 1099511628211]],
                                        [i, i64, 0]
                                    ],
                                    ['set!', h, ['*', ['xor', h, n], 1099511628211]],
                                    [
                                        while,
                                        ['<', i, lim],
                                        [
                                            'let',
                                            [[ev, i64, 0]],
                                            [
                                                'if',
                                                ['==', sub, 248],
                                                ['set!', ev, [zext, i64, [loadx, i8, op, i, 1, 16]]],
                                                [
                                                    'if',
                                                    ['==', sub, 184],
                                                    ['set!', ev, [sext, i64, [loadx, i32, op, i, 4, 16]]],
                                                    [
                                                        progn,
                                                        ['set!', ev, [zext, i64, [loadx, i32, op, i, 4, 16]]],
                                                        ['if', ['==', [shl, ev, 33], 0], ['set!', ev, 0]]
                                                    ]
                                                ]
                                            ],
                                            ['set!', h, ['*', ['xor', h, ev], 1099511628211]],
                                            ['set!', i, ['+', i, 1]]
                                        ]
                                    ],
                                    [ret, h]
                                ]
                            ],
                            [
                                'if',
                                ['or', ['==', sub, 120], ['==', sub, 152]],
                                [
                                    progn,
                                    ['if', ['<=', d, 0], [ret, -3750763034362895579]],
                                    [
                                        'let*',
                                        [
                                            [op_i, i64, ['-', w, 5]],
                                            [n, i64, [shr, ['-', [shr, hdr, 8], 8], 3]],
                                            [lim, i64, ['if', ['<', n, 32], n, 32]],
                                            [h, i64, ['*', ['xor', -3750763034362895579, n], 1099511628211]],
                                            [i, i64, 1]
                                        ],
                                        [
                                            'if',
                                            ['>', lim, 0],
                                            [
                                                'let',
                                                [[s0h, i64, [call, "rt_w1d_hash_d", [load, val, ['i64->ptr', op_i], 8], ['-', d, 1]]]],
                                                ['set!', h, ['*', ['xor', h, s0h], 1099511628211]]
                                            ]
                                        ],
                                        [
                                            while,
                                            ['<', i, lim],
                                            [
                                                'let',
                                                [[rv, i64, [loadx, i64, ['i64->ptr', op_i], i, 8, 8]], [eh, i64, 0]],
                                                [
                                                    'if',
                                                    ['==', sub, 120],
                                                    [
                                                        'let',
                                                        [[bits, i64, rv]],
                                                        ['if', ['==', [shl, bits, 1], 0], ['set!', bits, 0]],
                                                        ['set!', eh, [call, "rt_w1d_mix_i64", bits]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['==', [sar, [shl, rv, 3], 3], rv],
                                                        ['set!', eh, [call, "rt_w1d_mix_i64", [shl, rv, 3]]],
                                                        [
                                                            'let*',
                                                            [
                                                                [sign, i64, ['if', ['>', rv, 0], 1, -1]],
                                                                [mag, i64, ['if', ['>', rv, 0], rv, ['-', 0, rv]]],
                                                                [l0, i64, ['and', mag, 4294967295]],
                                                                [l1, i64, [shr, mag, 32]],
                                                                [bh0, i64, ['*', ['xor', -3750763034362895579, sign], 1099511628211]],
                                                                [bh1, i64, ['*', ['xor', bh0, 2], 1099511628211]],
                                                                [bh2, i64, ['*', ['xor', bh1, l0], 1099511628211]]
                                                            ],
                                                            ['set!', eh, ['*', ['xor', bh2, l1], 1099511628211]]
                                                        ]
                                                    ]
                                                ],
                                                ['set!', h, ['*', ['xor', h, eh], 1099511628211]],
                                                ['set!', i, ['+', i, 1]]
                                            ]
                                        ],
                                        [ret, h]
                                    ]
                                ]
                            ],
                            [tailcall, "rt_w1d_mix_i64", sub]
                        ]
                    ],
                    [tailcall, "rt_w1d_mix_i64", w]
                ]
            ],
            [
                routine,
                "rt_w1d_sb_fuel_chk",
                nil,
                '->',
                nil,
                [attrs, noguard],
                [
                    'let',
                    [[tc, i64, ['tc-load', base]]],
                    [
                        'if',
                        [
                            'and',
                            ['==', [load, i64, ['i64->ptr', ['+', tc, 320]], 0], 2],
                            ['<', [load, i64, ['i64->ptr', ['+', tc, 328]], 0], 0]
                        ],
                        ['call-void', "rt_sandbox_fuel_err"]
                    ]
                ]
            ],
            [
                routine,
                "rt_val_hash",
                [[x, val]],
                '->',
                [i64],
                [attrs, noguard],
                [
                    'let*',
                    [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
                    ['if', ['==', tg, 3], [ret, [load, i64, ['i64->ptr', ['-', w, 3]], 16]]],
                    [
                        'if',
                        ['or', ['==', tg, 0], ['==', tg, 7]],
                        [
                            'let*',
                            [
                                [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
                                [h0, i64, ['xor', ['xor', w, seed], 5871781006564002453]],
                                [h1, i64, ['*', ['xor', h0, [shr, h0, 3]], 1099511628211]],
                                [h2, i64, ['*', ['xor', h1, [shr, h1, 33]], 1099511628211]]
                            ],
                            [ret, ['xor', h2, [shr, h2, 29]]]
                        ]
                    ],
                    [
                        'if',
                        ['==', tg, 2],
                        [
                            'let',
                            [[os, i64, ['-', w, 2]]],
                            [
                                'if',
                                ['==', ['tc-load', sandbox], 2],
                                [
                                    'let',
                                    [[h, i64, [call, "rt_w1d_hash_bytes", ['+', os, 16], [load, i64, ['i64->ptr', os], 8]]]],
                                    ['call-void', "rt_w1d_sb_fuel_chk"],
                                    [ret, h]
                                ]
                            ],
                            [tailcall, "rt_w1d_hash_bytes", ['+', os, 16], [load, i64, ['i64->ptr', os], 8]]
                        ]
                    ],
                    ['if', ['==', tg, 4], [tailcall, "rt_w1d_mix_i64", [load, i64, ['i64->ptr', ['-', w, 4]], 8]]],
                    ['let', [[h, i64, [call, "rt_w1d_hash_d", x, 16]]], ['call-void', "rt_w1d_sb_fuel_chk"], [ret, h]]
                ]
            ],
            [
                routine,
                "rt_w1d_map_alloc_slow",
                [[cnt, i64], [root, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [[p, i64, [call, "rt_alloc", 24]], [pp, ptr, ['i64->ptr', p]]],
                    [store, i64, pp, 0, 6312],
                    [store, i64, pp, 8, cnt],
                    [store, val, pp, 16, root],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ],
            [
                routine,
                "rt_w1d_map_alloc",
                [[cnt, i64], [root, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [[cur, i64, ['hp-get']], [lim, i64, ['hl-get']], [nxt, i64, ['+', cur, 24]]],
                    [
                        'if',
                        ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                        [
                            progn,
                            ['hp-set', nxt],
                            [
                                'let',
                                [[pp, ptr, ['i64->ptr', cur]]],
                                [store, i64, pp, 0, 6312],
                                [store, i64, pp, 8, cnt],
                                [store, val, pp, 16, root],
                                [ret, ['i64->val', ['or', cur, 5]]]
                            ]
                        ]
                    ],
                    [tailcall, "rt_w1d_map_alloc_slow", cnt, root]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_mk1_slow",
                [[bmap, i64], [s0, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [[p, i64, [call, "rt_alloc", 24]], [pp, ptr, ['i64->ptr', p]]],
                    [store, i64, pp, 0, 6376],
                    [store, i64, pp, 8, bmap],
                    [store, val, pp, 16, s0],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_mk1",
                [[bmap, i64], [s0, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [[cur, i64, ['hp-get']], [lim, i64, ['hl-get']], [nxt, i64, ['+', cur, 24]]],
                    [
                        'if',
                        ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                        [
                            progn,
                            ['hp-set', nxt],
                            [
                                'let',
                                [[pp, ptr, ['i64->ptr', cur]]],
                                [store, i64, pp, 0, 6376],
                                [store, i64, pp, 8, bmap],
                                [store, val, pp, 16, s0],
                                [ret, ['i64->val', ['or', cur, 5]]]
                            ]
                        ]
                    ],
                    [tailcall, "rt_w1d_hnode_mk1_slow", bmap, s0]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_mk2_slow",
                [[bmap, i64], [s0, val], [s1, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [[p, i64, [call, "rt_alloc", 32]], [pp, ptr, ['i64->ptr', p]]],
                    [store, i64, pp, 0, 8424],
                    [store, i64, pp, 8, bmap],
                    [store, val, pp, 16, s0],
                    [store, val, pp, 24, s1],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_mk2",
                [[bmap, i64], [s0, val], [s1, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [[cur, i64, ['hp-get']], [lim, i64, ['hl-get']], [nxt, i64, ['+', cur, 32]]],
                    [
                        'if',
                        ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                        [
                            progn,
                            ['hp-set', nxt],
                            [
                                'let',
                                [[pp, ptr, ['i64->ptr', cur]]],
                                [store, i64, pp, 0, 8424],
                                [store, i64, pp, 8, bmap],
                                [store, val, pp, 16, s0],
                                [store, val, pp, 24, s1],
                                [ret, ['i64->val', ['or', cur, 5]]]
                            ]
                        ]
                    ],
                    [tailcall, "rt_w1d_hnode_mk2_slow", bmap, s0, s1]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_replace_slow",
                [[hn, val], [idx, i64], [newel, val]],
                '->',
                [val],
                [
                    'let*',
                    [
                        [totb, i64, [shr, [load, i64, ['i64->ptr', ['-', ['val->i64', hn], 5]], 0], 8]],
                        [p, i64, [call, "rt_alloc", totb]],
                        [src, i64, ['-', ['val->i64', hn], 5]]
                    ],
                    [memcpy, ['i64->ptr', p], ['i64->ptr', src], totb],
                    [storex, val, ['i64->ptr', p], idx, 8, 16, newel],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_replace",
                [[hn, val], [idx, i64], [newel, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [src, i64, ['-', ['val->i64', hn], 5]],
                        [totb, i64, [shr, [load, i64, ['i64->ptr', src], 0], 8]],
                        [cur, i64, ['hp-get']],
                        [lim, i64, ['hl-get']],
                        [nxt, i64, ['+', cur, totb]]
                    ],
                    [
                        'if',
                        ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                        [
                            progn,
                            ['hp-set', nxt],
                            [memcpy, ['i64->ptr', cur], ['i64->ptr', src], totb],
                            [storex, val, ['i64->ptr', cur], idx, 8, 16, newel],
                            [ret, ['i64->val', ['or', cur, 5]]]
                        ]
                    ],
                    [tailcall, "rt_w1d_hnode_replace_slow", hn, idx, newel]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_replace_kv_slow",
                [[hn, val], [idx, i64], [k, val], [v, val]],
                '->',
                [val],
                ['let', [[npr, val, [call, "rt_b_cons", k, v]]], [tailcall, "rt_w1d_hnode_replace", hn, idx, npr]]
            ],
            [
                routine,
                "rt_w1d_hnode_replace_kv",
                [[hn, val], [idx, i64], [k, val], [v, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [src, i64, ['-', ['val->i64', hn], 5]],
                        [totb, i64, [shr, [load, i64, ['i64->ptr', src], 0], 8]],
                        [cur, i64, ['hp-get']],
                        [lim, i64, ['hl-get']],
                        [nxt, i64, ['+', cur, ['+', totb, 24]]]
                    ],
                    [
                        'if',
                        ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                        [
                            progn,
                            ['hp-set', nxt],
                            [
                                'let',
                                [[pp, ptr, ['i64->ptr', cur]]],
                                [store, i64, pp, 0, 6152],
                                [store, val, pp, 8, k],
                                [store, val, pp, 16, v]
                            ],
                            [memcpy, ['i64->ptr', ['+', cur, 24]], ['i64->ptr', src], totb],
                            [storex, val, ['i64->ptr', ['+', cur, 24]], idx, 8, 16, ['i64->val', ['or', cur, 1]]],
                            [ret, ['i64->val', ['or', ['+', cur, 24], 5]]]
                        ]
                    ],
                    [tailcall, "rt_w1d_hnode_replace_kv_slow", hn, idx, k, v]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_insert_slow",
                [[hn, val], [idx, i64], [newel, val], [nbmap, i64]],
                '->',
                [val],
                [
                    'let*',
                    [
                        [old_totb, i64, [shr, [load, i64, ['i64->ptr', ['-', ['val->i64', hn], 5]], 0], 8]],
                        [nslots, i64, [shr, ['-', old_totb, 16], 3]],
                        [new_totb, i64, ['+', old_totb, 8]],
                        [p, i64, [call, "rt_alloc", new_totb]],
                        [pp, ptr, ['i64->ptr', p]],
                        [src, i64, ['-', ['val->i64', hn], 5]]
                    ],
                    [store, i64, pp, 0, ['or', [shl, new_totb, 8], 232]],
                    [store, i64, pp, 8, nbmap],
                    [
                        'if',
                        ['>', idx, 0],
                        [memcpy, ['i64->ptr', ['+', p, 16]], ['i64->ptr', ['+', src, 16]], [shl, idx, 3]]
                    ],
                    [storex, val, pp, idx, 8, 16, newel],
                    [
                        'let',
                        [[tail, i64, ['-', nslots, idx]]],
                        [
                            'if',
                            ['>', tail, 0],
                            [
                                memcpy,
                                ['i64->ptr', ['+', p, ['+', 24, [shl, idx, 3]]]],
                                ['i64->ptr', ['+', src, ['+', 16, [shl, idx, 3]]]],
                                [shl, tail, 3]
                            ]
                        ]
                    ],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_insert",
                [[hn, val], [idx, i64], [newel, val], [nbmap, i64]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [src, i64, ['-', ['val->i64', hn], 5]],
                        [old_totb, i64, [shr, [load, i64, ['i64->ptr', src], 0], 8]],
                        [new_totb, i64, ['+', old_totb, 8]],
                        [cur, i64, ['hp-get']],
                        [lim, i64, ['hl-get']],
                        [nxt, i64, ['+', cur, new_totb]]
                    ],
                    [
                        'if',
                        ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                        [
                            progn,
                            ['hp-set', nxt],
                            [
                                'let',
                                [[dp, ptr, ['i64->ptr', cur]], [pre_b, i64, [shl, idx, 3]]],
                                [store, i64, dp, 0, ['or', [shl, new_totb, 8], 232]],
                                [store, i64, dp, 8, nbmap],
                                [store, val, dp, ['+', 16, pre_b], newel],
                                ['if', ['>', pre_b, 0], [memcpy, ['i64->ptr', ['+', cur, 16]], ['i64->ptr', ['+', src, 16]], pre_b]],
                                [
                                    'let',
                                    [[tail_b, i64, ['-', ['-', old_totb, 16], pre_b]]],
                                    [
                                        'if',
                                        ['>', tail_b, 0],
                                        [
                                            memcpy,
                                            ['i64->ptr', ['+', cur, ['+', 24, pre_b]]],
                                            ['i64->ptr', ['+', src, ['+', 16, pre_b]]],
                                            tail_b
                                        ]
                                    ]
                                ],
                                [ret, ['i64->val', ['or', cur, 5]]]
                            ]
                        ]
                    ],
                    [tailcall, "rt_w1d_hnode_insert_slow", hn, idx, newel, nbmap]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_insert_kv_slow",
                [[hn, val], [idx, i64], [nbmap, i64], [k, val], [v, val]],
                '->',
                [val],
                [
                    'let',
                    [[npr, val, [call, "rt_b_cons", k, v]]],
                    [tailcall, "rt_w1d_hnode_insert", hn, idx, npr, nbmap]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_insert_kv",
                [[hn, val], [idx, i64], [nbmap, i64], [k, val], [v, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [src, i64, ['-', ['val->i64', hn], 5]],
                        [old_totb, i64, [shr, [load, i64, ['i64->ptr', src], 0], 8]],
                        [new_totb, i64, ['+', old_totb, 8]],
                        [cur, i64, ['hp-get']],
                        [lim, i64, ['hl-get']],
                        [nxt, i64, ['+', cur, ['+', new_totb, 24]]]
                    ],
                    [
                        'if',
                        ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                        [
                            progn,
                            ['hp-set', nxt],
                            [
                                'let',
                                [[pp, ptr, ['i64->ptr', cur]]],
                                [store, i64, pp, 0, 6152],
                                [store, val, pp, 8, k],
                                [store, val, pp, 16, v]
                            ],
                            [
                                'let*',
                                [[hn_p, i64, ['+', cur, 24]], [dp, ptr, ['i64->ptr', hn_p]], [pre_b, i64, [shl, idx, 3]]],
                                [store, i64, dp, 0, ['or', [shl, new_totb, 8], 232]],
                                [store, i64, dp, 8, nbmap],
                                [store, val, dp, ['+', 16, pre_b], ['i64->val', ['or', cur, 1]]],
                                [
                                    'if',
                                    ['>', pre_b, 0],
                                    [memcpy, ['i64->ptr', ['+', hn_p, 16]], ['i64->ptr', ['+', src, 16]], pre_b]
                                ],
                                [
                                    'let',
                                    [[tail_b, i64, ['-', ['-', old_totb, 16], pre_b]]],
                                    [
                                        'if',
                                        ['>', tail_b, 0],
                                        [
                                            memcpy,
                                            ['i64->ptr', ['+', hn_p, ['+', 24, pre_b]]],
                                            ['i64->ptr', ['+', src, ['+', 16, pre_b]]],
                                            tail_b
                                        ]
                                    ]
                                ],
                                [ret, ['i64->val', ['or', hn_p, 5]]]
                            ]
                        ]
                    ],
                    [tailcall, "rt_w1d_hnode_insert_kv_slow", hn, idx, nbmap, k, v]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_remove_slow",
                [[hn, val], [idx, i64], [nbmap, i64]],
                '->',
                [val],
                [
                    'let*',
                    [
                        [old_totb, i64, [shr, [load, i64, ['i64->ptr', ['-', ['val->i64', hn], 5]], 0], 8]],
                        [nslots, i64, [shr, ['-', old_totb, 16], 3]],
                        [new_totb, i64, ['-', old_totb, 8]],
                        [p, i64, [call, "rt_alloc", new_totb]],
                        [pp, ptr, ['i64->ptr', p]],
                        [src, i64, ['-', ['val->i64', hn], 5]]
                    ],
                    [store, i64, pp, 0, ['or', [shl, new_totb, 8], 232]],
                    [store, i64, pp, 8, nbmap],
                    [
                        'if',
                        ['>', idx, 0],
                        [memcpy, ['i64->ptr', ['+', p, 16]], ['i64->ptr', ['+', src, 16]], [shl, idx, 3]]
                    ],
                    [
                        'let',
                        [[tail, i64, ['-', ['-', nslots, idx], 1]]],
                        [
                            'if',
                            ['>', tail, 0],
                            [
                                memcpy,
                                ['i64->ptr', ['+', p, ['+', 16, [shl, idx, 3]]]],
                                ['i64->ptr', ['+', src, ['+', 24, [shl, idx, 3]]]],
                                [shl, tail, 3]
                            ]
                        ]
                    ],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_remove",
                [[hn, val], [idx, i64], [nbmap, i64]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [src, i64, ['-', ['val->i64', hn], 5]],
                        [old_totb, i64, [shr, [load, i64, ['i64->ptr', src], 0], 8]],
                        [new_totb, i64, ['-', old_totb, 8]],
                        [cur, i64, ['hp-get']],
                        [lim, i64, ['hl-get']],
                        [nxt, i64, ['+', cur, new_totb]]
                    ],
                    [
                        'if',
                        ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                        [
                            progn,
                            ['hp-set', nxt],
                            [
                                'let',
                                [[dp, ptr, ['i64->ptr', cur]], [pre_b, i64, [shl, idx, 3]]],
                                [store, i64, dp, 0, ['or', [shl, new_totb, 8], 232]],
                                [store, i64, dp, 8, nbmap],
                                ['if', ['>', pre_b, 0], [memcpy, ['i64->ptr', ['+', cur, 16]], ['i64->ptr', ['+', src, 16]], pre_b]],
                                [
                                    'let',
                                    [[tail_b, i64, ['-', ['-', new_totb, 16], pre_b]]],
                                    [
                                        'if',
                                        ['>', tail_b, 0],
                                        [
                                            memcpy,
                                            ['i64->ptr', ['+', cur, ['+', 16, pre_b]]],
                                            ['i64->ptr', ['+', src, ['+', 24, pre_b]]],
                                            tail_b
                                        ]
                                    ]
                                ],
                                [ret, ['i64->val', ['or', cur, 5]]]
                            ]
                        ]
                    ],
                    [tailcall, "rt_w1d_hnode_remove_slow", hn, idx, nbmap]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_merge2",
                [[p0, val], [p1, val], [h0_rem, i64], [h1_rem, i64], [depth, i64]],
                '->',
                [val],
                ['if', ['>=', depth, 65], [tailcall, "rt_w1d_hnode_mk2", 4294967296, p0, p1]],
                [
                    'let*',
                    [
                        [i0, i64, ['and', h0_rem, 31]],
                        [i1, i64, ['and', h1_rem, 31]],
                        [b0, i64, [zext, i64, [loadx, i32, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]], i0, 4, 0]]]
                    ],
                    [
                        'if',
                        ['==', i0, i1],
                        [
                            'let',
                            [
                                [
                                    sub,
                                    val,
                                    [call, "rt_w1d_hnode_merge2", p0, p1, [shr, h0_rem, 5], [shr, h1_rem, 5], ['+', depth, 5]]
                                ]
                            ],
                            [tailcall, "rt_w1d_hnode_mk1", b0, sub]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [b1, i64, [zext, i64, [loadx, i32, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]], i1, 4, 0]]],
                            [bm, i64, ['or', b0, b1]]
                        ],
                        [
                            'if',
                            ['<', i0, i1],
                            [tailcall, "rt_w1d_hnode_mk2", bm, p0, p1],
                            [tailcall, "rt_w1d_hnode_mk2", bm, p1, p0]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_map_id_coll",
                [[hn, val], [kw, i64], [mode, i64]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [ns, i64, [shr, ['-', [shr, [load, i64, ['i64->ptr', ['-', ['val->i64', hn], 5]], 0], 8], 16], 3]],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<', i, ns],
                        [
                            'if',
                            ['and', ['==', ['and', i, 63], 63], ['==', ['tc-load', sandbox], 2]],
                            ['call-void', "rt_w1d_sb_charge", 1]
                        ],
                        [
                            'let*',
                            [
                                [pr, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', hn], 5]], i, 8, 16]],
                                [pp, ptr, ['i64->ptr', ['-', ['val->i64', pr], 1]]]
                            ],
                            [
                                'if',
                                ['==', ['val->i64', [load, val, pp, 8]], kw],
                                [
                                    'if',
                                    ['==', mode, 1],
                                    [ret, [load, val, pp, 16]],
                                    ['if', ['==', mode, 2], [ret, [true]], [ret, pr]]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, ['if', ['==', mode, 0], ['i64->val', 0], [nil]]]
                ]
            ],
            [
                routine,
                "rt_w1d_map_str_leaf_slow",
                [[el, val], [k, val], [mode, i64]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [pk, val, [load, val, ['i64->ptr', ['-', ['val->i64', el], 1]], 8]],
                        [po, i64, ['-', ['val->i64', pk], 2]],
                        [ko, i64, ['-', ['val->i64', k], 2]],
                        [slen, i64, [load, i64, ['i64->ptr', ko], 8]]
                    ],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        [
                            'if',
                            ['!=', [call, "rt_w1d_eq_bytes", ['+', po, 16], ['+', ko, 16], slen], 0],
                            [
                                'if',
                                ['==', mode, 1],
                                [ret, [load, val, ['i64->ptr', ['-', ['val->i64', el], 1]], 16]],
                                ['if', ['==', mode, 2], [ret, [true]], [ret, el]]
                            ],
                            [ret, ['if', ['==', mode, 0], ['i64->val', 0], [nil]]]
                        ]
                    ],
                    [
                        'if',
                        ['!=', [call, "rt_w1d_eq_bytes_raw", ['+', po, 16], slen, ['+', ko, 16], slen], 0],
                        [
                            'if',
                            ['==', mode, 1],
                            [ret, [load, val, ['i64->ptr', ['-', ['val->i64', el], 1]], 16]],
                            ['if', ['==', mode, 2], [ret, [true]], [ret, el]]
                        ]
                    ],
                    [ret, ['if', ['==', mode, 0], ['i64->val', 0], [nil]]]
                ]
            ],
            [
                routine,
                "rt_w1d_map_str_coll",
                [[hn, val], [k, val], [mode, i64]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [ns, i64, [shr, ['-', [shr, [load, i64, ['i64->ptr', ['-', ['val->i64', hn], 5]], 0], 8], 16], 3]],
                        [slen, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', k], 2]], 8]],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<', i, ns],
                        [
                            'if',
                            ['and', ['==', ['and', i, 63], 63], ['==', ['tc-load', sandbox], 2]],
                            ['call-void', "rt_w1d_sb_charge", 1]
                        ],
                        [
                            'let*',
                            [
                                [pr, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', hn], 5]], i, 8, 16]],
                                [pkw, i64, ['val->i64', [load, val, ['i64->ptr', ['-', ['val->i64', pr], 1]], 8]]],
                                [kw, i64, ['val->i64', k]]
                            ],
                            [
                                'if',
                                ['==', pkw, kw],
                                [
                                    'if',
                                    ['==', mode, 1],
                                    [ret, [load, val, ['i64->ptr', ['-', ['val->i64', pr], 1]], 16]],
                                    ['if', ['==', mode, 2], [ret, [true]], [ret, pr]]
                                ]
                            ],
                            [
                                'if',
                                ['and', ['==', ['and', pkw, 7], 2], ['==', [load, i64, ['i64->ptr', ['-', pkw, 2]], 8], slen]],
                                [
                                    'let*',
                                    [
                                        [ko, i64, ['-', kw, 2]],
                                        [
                                            eq,
                                            i64,
                                            [
                                                'if',
                                                ['==', ['tc-load', sandbox], 2],
                                                [call, "rt_w1d_eq_bytes", ['+', ['-', pkw, 2], 16], ['+', ko, 16], slen],
                                                [call, "rt_w1d_eq_bytes_raw", ['+', ['-', pkw, 2], 16], slen, ['+', ko, 16], slen]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['!=', eq, 0],
                                        [
                                            'if',
                                            ['==', mode, 1],
                                            [ret, [load, val, ['i64->ptr', ['-', ['val->i64', pr], 1]], 16]],
                                            ['if', ['==', mode, 2], [ret, [true]], [ret, pr]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, ['if', ['==', mode, 0], ['i64->val', 0], [nil]]]
                ]
            ],
            [
                routine,
                "rt_w1d_map_find_slow",
                [[root, val], [k, val], [mode, i64]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let',
                    [[cur, val, root], [h, i64, [call, "rt_val_hash", k]]],
                    [
                        while,
                        ['==', 1, 1],
                        [
                            'let*',
                            [
                                [cp_i, i64, ['-', ['val->i64', cur], 5]],
                                [cp, ptr, ['i64->ptr', cp_i]],
                                [bm, i64, [load, i64, cp, 8]]
                            ],
                            [
                                'if',
                                ['!=', [shr, bm, 32], 0],
                                [
                                    'let*',
                                    [[ns, i64, [shr, ['-', [shr, [load, i64, cp, 0], 8], 16], 3]], [i, i64, 0]],
                                    [
                                        while,
                                        ['<', i, ns],
                                        [
                                            'if',
                                            ['and', ['==', ['and', i, 63], 63], ['==', ['tc-load', sandbox], 2]],
                                            ['call-void', "rt_w1d_sb_charge", 1]
                                        ],
                                        [
                                            'let*',
                                            [
                                                [pr, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', cur], 5]], i, 8, 16]],
                                                [pk, val, [load, val, ['i64->ptr', ['-', ['val->i64', pr], 1]], 8]]
                                            ],
                                            [
                                                'if',
                                                ['!=', [call, "rt_w1d_key_eq", pk, k], 0],
                                                [
                                                    'if',
                                                    ['==', mode, 1],
                                                    [ret, [load, val, ['i64->ptr', ['-', ['val->i64', pr], 1]], 16]],
                                                    ['if', ['==', mode, 2], [ret, [true]], [ret, pr]]
                                                ]
                                            ]
                                        ],
                                        ['set!', i, ['+', i, 1]]
                                    ],
                                    [ret, ['if', ['==', mode, 0], ['i64->val', 0], [nil]]]
                                ]
                            ],
                            [
                                'let',
                                [
                                    [
                                        bit,
                                        i64,
                                        [zext, i64, [loadx, i32, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]], ['and', h, 31], 4, 0]]
                                    ]
                                ],
                                ['if', ['==', ['and', bm, bit], 0], [ret, ['if', ['==', mode, 0], ['i64->val', 0], [nil]]]],
                                [
                                    'let*',
                                    [
                                        [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]],
                                        [el, val, [loadx, val, cp, slot_idx, 8, 16]],
                                        [ew, i64, ['val->i64', el]]
                                    ],
                                    [
                                        'if',
                                        ['==', ['and', ew, 7], 1],
                                        [
                                            'let',
                                            [[pk, val, [load, val, ['i64->ptr', ['-', ew, 1]], 8]]],
                                            [
                                                'if',
                                                ['!=', [call, "rt_w1d_key_eq", pk, k], 0],
                                                [
                                                    'if',
                                                    ['==', mode, 1],
                                                    [ret, [load, val, ['i64->ptr', ['-', ['val->i64', el], 1]], 16]],
                                                    ['if', ['==', mode, 2], [ret, [true]], [ret, el]]
                                                ],
                                                [ret, ['if', ['==', mode, 0], ['i64->val', 0], [nil]]]
                                            ]
                                        ]
                                    ],
                                    ['set!', cur, el],
                                    ['set!', h, [shr, h, 5]]
                                ]
                            ]
                        ]
                    ],
                    [ret, ['if', ['==', mode, 0], ['i64->val', 0], [nil]]]
                ]
            ],
            [
                routine,
                "rt_w1d_map_str_leaf_cmp",
                [[el, val], [k, val], [mode, i64]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [ep, ptr, ['i64->ptr', ['-', ['val->i64', el], 1]]],
                        [pkw, i64, ['val->i64', [load, val, ep, 8]]],
                        [kw, i64, ['val->i64', k]]
                    ],
                    ['if', ['!=', ['and', pkw, 7], 2], [ret, ['if', ['==', mode, 0], ['i64->val', 0], [nil]]]],
                    [
                        'let*',
                        [[slen, i64, [load, i64, ['i64->ptr', ['-', kw, 2]], 8]], [po, i64, ['-', pkw, 2]]],
                        [
                            'if',
                            ['!=', [load, i64, ['i64->ptr', po], 8], slen],
                            [ret, ['if', ['==', mode, 0], ['i64->val', 0], [nil]]]
                        ],
                        [
                            'if',
                            ['or', ['>', slen, 64], ['==', ['tc-load', sandbox], 2]],
                            [tailcall, "rt_w1d_map_str_leaf_slow", el, k, mode]
                        ],
                        [
                            'let',
                            [[p1, ptr, ['i64->ptr', ['+', po, 16]]], [p2, ptr, ['i64->ptr', ['+', kw, 14]]]],
                            [
                                'if',
                                ['>=', slen, 8],
                                [
                                    'let',
                                    [[lim8, i64, ['-', slen, 8]]],
                                    [
                                        'if',
                                        ['!=', [load, i64, p1, lim8], [load, i64, p2, lim8]],
                                        [ret, ['if', ['==', mode, 0], ['i64->val', 0], [nil]]]
                                    ],
                                    [
                                        while,
                                        ['>', lim8, 0],
                                        [
                                            'if',
                                            ['!=', [load, i64, p1, 0], [load, i64, p2, 0]],
                                            [ret, ['if', ['==', mode, 0], ['i64->val', 0], [nil]]]
                                        ],
                                        ['set!', p1, ['ptr+', p1, 8]],
                                        ['set!', p2, ['ptr+', p2, 8]],
                                        ['set!', lim8, ['-', lim8, 8]]
                                    ],
                                    ['if', ['==', mode, 1], [ret, [load, val, ep, 16]], [ret, ['if', ['==', mode, 2], [true], el]]]
                                ]
                            ],
                            [
                                'let',
                                [['rem', i64, slen]],
                                [
                                    'if',
                                    ['>=', 'rem', 4],
                                    [
                                        progn,
                                        [
                                            'if',
                                            ['!=', [zext, i64, [load, i32, p1, 0]], [zext, i64, [load, i32, p2, 0]]],
                                            [ret, ['if', ['==', mode, 0], ['i64->val', 0], [nil]]]
                                        ],
                                        ['set!', p1, ['ptr+', p1, 4]],
                                        ['set!', p2, ['ptr+', p2, 4]],
                                        ['set!', 'rem', ['-', 'rem', 4]]
                                    ]
                                ],
                                [
                                    while,
                                    ['>', 'rem', 0],
                                    [
                                        'if',
                                        ['!=', [zext, i64, [load, i8, p1, 0]], [zext, i64, [load, i8, p2, 0]]],
                                        [ret, ['if', ['==', mode, 0], ['i64->val', 0], [nil]]]
                                    ],
                                    ['set!', p1, ['ptr+', p1, 1]],
                                    ['set!', p2, ['ptr+', p2, 1]],
                                    ['set!', 'rem', ['-', 'rem', 1]]
                                ],
                                ['if', ['==', mode, 1], [ret, [load, val, ep, 16]], [ret, ['if', ['==', mode, 2], [true], el]]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_map_get_str",
                [[root, val], [k, val]],
                '->',
                [val],
                [attrs, noguard],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w1d_map_find_slow", root, k, 1]],
                [
                    'let*',
                    [
                        [kw, i64, ['val->i64', k]],
                        ['rem', i64, [load, i64, ['i64->ptr', ['-', kw, 2]], 8]],
                        [bp, ptr, ['i64->ptr', ['+', kw, 14]]],
                        [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
                        [k1, i64, -1800455987208640293],
                        [a0, i64, ['xor', ['xor', -3750763034362895579, seed], 'rem']],
                        [h, i64, ['xor', ['*', a0, k1], [umulh, a0, k1]]]
                    ],
                    [
                        while,
                        ['>=', 'rem', 8],
                        [
                            'let*',
                            [[w, i64, ['xor', [load, i64, bp, 0], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, w], [umulh, x, w]]],
                            ['set!', bp, ['ptr+', bp, 8]],
                            ['set!', 'rem', ['-', 'rem', 8]]
                        ]
                    ],
                    [
                        'if',
                        ['>=', 'rem', 4],
                        [
                            'let*',
                            [[w, i64, ['xor', [zext, i64, [load, i32, bp, 0]], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, w], [umulh, x, w]]],
                            ['set!', bp, ['ptr+', bp, 4]],
                            ['set!', 'rem', ['-', 'rem', 4]]
                        ]
                    ],
                    [
                        while,
                        ['>', 'rem', 0],
                        [
                            'let*',
                            [[b, i64, ['xor', [zext, i64, [load, i8, bp, 0]], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, b], [umulh, x, b]]],
                            ['set!', bp, ['ptr+', bp, 1]],
                            ['set!', 'rem', ['-', 'rem', 1]]
                        ]
                    ],
                    ['let', [[xf, i64, ['xor', h, seed]]], ['set!', h, ['xor', ['*', xf, k1], [umulh, xf, k1]]]],
                    [
                        'let',
                        [[cur, val, root], [bt, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]]]],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let*',
                                [[cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 5]]], [bm, i64, [load, i64, cp, 8]]],
                                ['if', ['!=', [shr, bm, 32], 0], [tailcall, "rt_w1d_map_str_coll", cur, k, 1]],
                                [
                                    'let',
                                    [[bit, i64, [zext, i64, [loadx, i32, bt, ['and', h, 31], 4, 0]]]],
                                    ['if', ['==', ['and', bm, bit], 0], [ret, [nil]]],
                                    [
                                        'let*',
                                        [
                                            [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]],
                                            [el, val, [loadx, val, cp, slot_idx, 8, 16]],
                                            [ew, i64, ['val->i64', el]]
                                        ],
                                        [
                                            'if',
                                            ['==', ['and', ew, 7], 1],
                                            [
                                                'let',
                                                [[ep, ptr, ['i64->ptr', ['-', ew, 1]]]],
                                                [
                                                    'if',
                                                    ['==', ['val->i64', [load, val, ep, 8]], kw],
                                                    [ret, [load, val, ep, 16]],
                                                    [tailcall, "rt_w1d_map_str_leaf_cmp", el, k, 1]
                                                ]
                                            ]
                                        ],
                                        ['set!', cur, el],
                                        ['set!', h, [shr, h, 5]]
                                    ]
                                ]
                            ]
                        ],
                        [ret, [nil]]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_map_has_str",
                [[root, val], [k, val]],
                '->',
                [val],
                [attrs, noguard],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w1d_map_find_slow", root, k, 2]],
                [
                    'let*',
                    [
                        [kw, i64, ['val->i64', k]],
                        ['rem', i64, [load, i64, ['i64->ptr', ['-', kw, 2]], 8]],
                        [bp, ptr, ['i64->ptr', ['+', kw, 14]]],
                        [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
                        [k1, i64, -1800455987208640293],
                        [a0, i64, ['xor', ['xor', -3750763034362895579, seed], 'rem']],
                        [h, i64, ['xor', ['*', a0, k1], [umulh, a0, k1]]]
                    ],
                    [
                        while,
                        ['>=', 'rem', 8],
                        [
                            'let*',
                            [[w, i64, ['xor', [load, i64, bp, 0], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, w], [umulh, x, w]]],
                            ['set!', bp, ['ptr+', bp, 8]],
                            ['set!', 'rem', ['-', 'rem', 8]]
                        ]
                    ],
                    [
                        'if',
                        ['>=', 'rem', 4],
                        [
                            'let*',
                            [[w, i64, ['xor', [zext, i64, [load, i32, bp, 0]], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, w], [umulh, x, w]]],
                            ['set!', bp, ['ptr+', bp, 4]],
                            ['set!', 'rem', ['-', 'rem', 4]]
                        ]
                    ],
                    [
                        while,
                        ['>', 'rem', 0],
                        [
                            'let*',
                            [[b, i64, ['xor', [zext, i64, [load, i8, bp, 0]], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, b], [umulh, x, b]]],
                            ['set!', bp, ['ptr+', bp, 1]],
                            ['set!', 'rem', ['-', 'rem', 1]]
                        ]
                    ],
                    ['let', [[xf, i64, ['xor', h, seed]]], ['set!', h, ['xor', ['*', xf, k1], [umulh, xf, k1]]]],
                    [
                        'let',
                        [[cur, val, root], [bt, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]]]],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let*',
                                [[cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 5]]], [bm, i64, [load, i64, cp, 8]]],
                                ['if', ['!=', [shr, bm, 32], 0], [tailcall, "rt_w1d_map_str_coll", cur, k, 2]],
                                [
                                    'let',
                                    [[bit, i64, [zext, i64, [loadx, i32, bt, ['and', h, 31], 4, 0]]]],
                                    ['if', ['==', ['and', bm, bit], 0], [ret, [nil]]],
                                    [
                                        'let*',
                                        [
                                            [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]],
                                            [el, val, [loadx, val, cp, slot_idx, 8, 16]],
                                            [ew, i64, ['val->i64', el]]
                                        ],
                                        [
                                            'if',
                                            ['==', ['and', ew, 7], 1],
                                            [
                                                'if',
                                                ['==', ['val->i64', [load, val, ['i64->ptr', ['-', ew, 1]], 8]], kw],
                                                [ret, [true]],
                                                [tailcall, "rt_w1d_map_str_leaf_cmp", el, k, 2]
                                            ]
                                        ],
                                        ['set!', cur, el],
                                        ['set!', h, [shr, h, 5]]
                                    ]
                                ]
                            ]
                        ],
                        [ret, [nil]]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_map_find_str",
                [[root, val], [k, val]],
                '->',
                [val],
                [attrs, noguard],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w1d_map_find_slow", root, k, 0]],
                [
                    'let*',
                    [
                        [kw, i64, ['val->i64', k]],
                        ['rem', i64, [load, i64, ['i64->ptr', ['-', kw, 2]], 8]],
                        [bp, ptr, ['i64->ptr', ['+', kw, 14]]],
                        [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
                        [k1, i64, -1800455987208640293],
                        [a0, i64, ['xor', ['xor', -3750763034362895579, seed], 'rem']],
                        [h, i64, ['xor', ['*', a0, k1], [umulh, a0, k1]]]
                    ],
                    [
                        while,
                        ['>=', 'rem', 8],
                        [
                            'let*',
                            [[w, i64, ['xor', [load, i64, bp, 0], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, w], [umulh, x, w]]],
                            ['set!', bp, ['ptr+', bp, 8]],
                            ['set!', 'rem', ['-', 'rem', 8]]
                        ]
                    ],
                    [
                        'if',
                        ['>=', 'rem', 4],
                        [
                            'let*',
                            [[w, i64, ['xor', [zext, i64, [load, i32, bp, 0]], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, w], [umulh, x, w]]],
                            ['set!', bp, ['ptr+', bp, 4]],
                            ['set!', 'rem', ['-', 'rem', 4]]
                        ]
                    ],
                    [
                        while,
                        ['>', 'rem', 0],
                        [
                            'let*',
                            [[b, i64, ['xor', [zext, i64, [load, i8, bp, 0]], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, b], [umulh, x, b]]],
                            ['set!', bp, ['ptr+', bp, 1]],
                            ['set!', 'rem', ['-', 'rem', 1]]
                        ]
                    ],
                    ['let', [[xf, i64, ['xor', h, seed]]], ['set!', h, ['xor', ['*', xf, k1], [umulh, xf, k1]]]],
                    [
                        'let',
                        [[cur, val, root], [bt, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]]]],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let*',
                                [[cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 5]]], [bm, i64, [load, i64, cp, 8]]],
                                ['if', ['!=', [shr, bm, 32], 0], [tailcall, "rt_w1d_map_str_coll", cur, k, 0]],
                                [
                                    'let',
                                    [[bit, i64, [zext, i64, [loadx, i32, bt, ['and', h, 31], 4, 0]]]],
                                    ['if', ['==', ['and', bm, bit], 0], [ret, ['i64->val', 0]]],
                                    [
                                        'let*',
                                        [
                                            [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]],
                                            [el, val, [loadx, val, cp, slot_idx, 8, 16]],
                                            [ew, i64, ['val->i64', el]]
                                        ],
                                        [
                                            'if',
                                            ['==', ['and', ew, 7], 1],
                                            [
                                                'if',
                                                ['==', ['val->i64', [load, val, ['i64->ptr', ['-', ew, 1]], 8]], kw],
                                                [ret, el],
                                                [tailcall, "rt_w1d_map_str_leaf_cmp", el, k, 0]
                                            ]
                                        ],
                                        ['set!', cur, el],
                                        ['set!', h, [shr, h, 5]]
                                    ]
                                ]
                            ]
                        ],
                        [ret, ['i64->val', 0]]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_map_find_pair",
                [[m, val], [k, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let',
                    [[cur, val, [load, val, ['i64->ptr', ['-', ['val->i64', m], 5]], 16]]],
                    ['if', ['==', ['val->i64', cur], 7], [ret, ['i64->val', 0]]],
                    [
                        'let*',
                        [[kw, i64, ['val->i64', k]], [tg, i64, ['and', kw, 7]], [h, i64, 0]],
                        [
                            'if',
                            ['==', tg, 3],
                            ['set!', h, [load, i64, ['i64->ptr', ['-', kw, 3]], 16]],
                            [
                                'if',
                                ['or', ['==', tg, 0], ['==', tg, 7]],
                                [
                                    'let*',
                                    [
                                        [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
                                        [h0, i64, ['xor', ['xor', kw, seed], 5871781006564002453]],
                                        [h1, i64, ['*', ['xor', h0, [shr, h0, 3]], 1099511628211]],
                                        [h2, i64, ['*', ['xor', h1, [shr, h1, 33]], 1099511628211]]
                                    ],
                                    ['set!', h, ['xor', h2, [shr, h2, 29]]]
                                ],
                                [
                                    'if',
                                    ['==', tg, 2],
                                    [tailcall, "rt_w1d_map_find_str", cur, k],
                                    [tailcall, "rt_w1d_map_find_slow", cur, k, 0]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[bt, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]]]],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    'let*',
                                    [[cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 5]]], [bm, i64, [load, i64, cp, 8]]],
                                    ['if', ['!=', [shr, bm, 32], 0], [tailcall, "rt_w1d_map_id_coll", cur, kw, 0]],
                                    [
                                        'let',
                                        [[bit, i64, [zext, i64, [loadx, i32, bt, ['and', h, 31], 4, 0]]]],
                                        ['if', ['==', ['and', bm, bit], 0], [ret, ['i64->val', 0]]],
                                        [
                                            'let*',
                                            [
                                                [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]],
                                                [el, val, [loadx, val, cp, slot_idx, 8, 16]],
                                                [ew, i64, ['val->i64', el]]
                                            ],
                                            [
                                                'if',
                                                ['==', ['and', ew, 7], 1],
                                                [
                                                    'if',
                                                    ['==', ['val->i64', [load, val, ['i64->ptr', ['-', ew, 1]], 8]], kw],
                                                    [ret, el],
                                                    [ret, ['i64->val', 0]]
                                                ]
                                            ],
                                            ['set!', cur, el],
                                            ['set!', h, [shr, h, 5]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [ret, ['i64->val', 0]]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_subset",
                [[hn, val], [m2, val]],
                '->',
                [i64],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [hdr, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', hn], 5]], 0]],
                        [ns, i64, [shr, ['-', [shr, hdr, 8], 16], 3]],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<', i, ns],
                        [
                            'let*',
                            [
                                [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', hn], 5]], i, 8, 16]],
                                [ew, i64, ['val->i64', el]]
                            ],
                            [
                                'if',
                                ['==', ['and', ew, 7], 1],
                                [
                                    'let*',
                                    [
                                        [pr_i, i64, ['-', ew, 1]],
                                        [k, val, [load, val, ['i64->ptr', pr_i], 8]],
                                        [v1, val, [load, val, ['i64->ptr', pr_i], 16]],
                                        [f, val, [call, "rt_w1d_map_find_pair", m2, k]]
                                    ],
                                    ['if', ['==', ['val->i64', f], 0], [ret, 0]],
                                    [
                                        'let',
                                        [[v2, val, [load, val, ['i64->ptr', ['-', ['val->i64', f], 1]], 16]]],
                                        ['if', ['==', [call, "rt_equal_bool", v1, v2], 0], [ret, 0]]
                                    ]
                                ],
                                ['if', ['==', [call, "rt_w1d_hnode_subset", el, m2], 0], [ret, 0]]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, 1]
                ]
            ],
            [
                routine,
                "rt_b_make_map",
                nil,
                '->',
                [val],
                [attrs, noguard],
                [ret, ['i64->val', ['or', ['val->i64', [data, "rt_d_empty_map_raw"]], 5]]]
            ],
            [
                routine,
                "rt_b_mapp",
                [[x, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let',
                    [[w, i64, ['val->i64', x]]],
                    ['if', ['!=', ['and', w, 7], 5], [ret, [nil]]],
                    [
                        'let',
                        [[hdr, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 0]]],
                        [ret, ['if', ['==', ['and', hdr, 248], 168], [true], [nil]]]
                    ]
                ]
            ],
            [
                routine,
                "rt_b_map_len",
                [[m, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let',
                    [[w, i64, ['val->i64', m]]],
                    ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_map_val"]],
                    [
                        'let',
                        [[op, ptr, ['i64->ptr', ['-', w, 5]]]],
                        ['if', ['!=', ['and', [load, i64, op, 0], 248], 168], [tailcall, "rt_w1d_err_not_map_val"]],
                        [ret, ['fix-word', [shl, [load, i64, op, 8], 3]]]
                    ]
                ]
            ],
            [
                routine,
                "rt_b_map_get_raw",
                [[m, val], [k, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let',
                    [[cur, val, [load, val, ['i64->ptr', ['-', ['val->i64', m], 5]], 16]]],
                    ['if', ['==', ['val->i64', cur], 7], [ret, [nil]]],
                    [
                        'let*',
                        [[kw, i64, ['val->i64', k]], [tg, i64, ['and', kw, 7]], [h, i64, 0]],
                        [
                            'if',
                            ['==', tg, 3],
                            ['set!', h, [load, i64, ['i64->ptr', ['-', kw, 3]], 16]],
                            [
                                'if',
                                ['or', ['==', tg, 0], ['==', tg, 7]],
                                [
                                    'let*',
                                    [
                                        [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
                                        [h0, i64, ['xor', ['xor', kw, seed], 5871781006564002453]],
                                        [h1, i64, ['*', ['xor', h0, [shr, h0, 3]], 1099511628211]],
                                        [h2, i64, ['*', ['xor', h1, [shr, h1, 33]], 1099511628211]]
                                    ],
                                    ['set!', h, ['xor', h2, [shr, h2, 29]]]
                                ],
                                [
                                    'if',
                                    ['==', tg, 2],
                                    [tailcall, "rt_w1d_map_get_str", cur, k],
                                    [tailcall, "rt_w1d_map_find_slow", cur, k, 1]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[bt, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]]]],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    'let*',
                                    [[cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 5]]], [bm, i64, [load, i64, cp, 8]]],
                                    ['if', ['!=', [shr, bm, 32], 0], [tailcall, "rt_w1d_map_id_coll", cur, kw, 1]],
                                    [
                                        'let',
                                        [[bit, i64, [zext, i64, [loadx, i32, bt, ['and', h, 31], 4, 0]]]],
                                        ['if', ['==', ['and', bm, bit], 0], [ret, [nil]]],
                                        [
                                            'let*',
                                            [
                                                [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]],
                                                [el, val, [loadx, val, cp, slot_idx, 8, 16]],
                                                [ew, i64, ['val->i64', el]]
                                            ],
                                            [
                                                'if',
                                                ['==', ['and', ew, 7], 1],
                                                [
                                                    'let',
                                                    [[pp, ptr, ['i64->ptr', ['-', ew, 1]]]],
                                                    ['if', ['==', ['val->i64', [load, val, pp, 8]], kw], [ret, [load, val, pp, 16]], [ret, [nil]]]
                                                ]
                                            ],
                                            ['set!', cur, el],
                                            ['set!', h, [shr, h, 5]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [ret, [nil]]
                    ]
                ]
            ],
            [
                routine,
                "rt_b_map_has_raw",
                [[m, val], [k, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let',
                    [[cur, val, [load, val, ['i64->ptr', ['-', ['val->i64', m], 5]], 16]]],
                    ['if', ['==', ['val->i64', cur], 7], [ret, [nil]]],
                    [
                        'let*',
                        [[kw, i64, ['val->i64', k]], [tg, i64, ['and', kw, 7]], [h, i64, 0]],
                        [
                            'if',
                            ['==', tg, 3],
                            ['set!', h, [load, i64, ['i64->ptr', ['-', kw, 3]], 16]],
                            [
                                'if',
                                ['or', ['==', tg, 0], ['==', tg, 7]],
                                [
                                    'let*',
                                    [
                                        [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
                                        [h0, i64, ['xor', ['xor', kw, seed], 5871781006564002453]],
                                        [h1, i64, ['*', ['xor', h0, [shr, h0, 3]], 1099511628211]],
                                        [h2, i64, ['*', ['xor', h1, [shr, h1, 33]], 1099511628211]]
                                    ],
                                    ['set!', h, ['xor', h2, [shr, h2, 29]]]
                                ],
                                [
                                    'if',
                                    ['==', tg, 2],
                                    [tailcall, "rt_w1d_map_has_str", cur, k],
                                    [tailcall, "rt_w1d_map_find_slow", cur, k, 2]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[bt, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]]]],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    'let*',
                                    [[cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 5]]], [bm, i64, [load, i64, cp, 8]]],
                                    ['if', ['!=', [shr, bm, 32], 0], [tailcall, "rt_w1d_map_id_coll", cur, kw, 2]],
                                    [
                                        'let',
                                        [[bit, i64, [zext, i64, [loadx, i32, bt, ['and', h, 31], 4, 0]]]],
                                        ['if', ['==', ['and', bm, bit], 0], [ret, [nil]]],
                                        [
                                            'let*',
                                            [
                                                [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]],
                                                [el, val, [loadx, val, cp, slot_idx, 8, 16]],
                                                [ew, i64, ['val->i64', el]]
                                            ],
                                            [
                                                'if',
                                                ['==', ['and', ew, 7], 1],
                                                [
                                                    'if',
                                                    ['==', ['val->i64', [load, val, ['i64->ptr', ['-', ew, 1]], 8]], kw],
                                                    [ret, [true]],
                                                    [ret, [nil]]
                                                ]
                                            ],
                                            ['set!', cur, el],
                                            ['set!', h, [shr, h, 5]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [ret, [nil]]
                    ]
                ]
            ],
            [
                routine,
                "rt_b_map_get",
                [[m, val], [k, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let',
                    [[w, i64, ['val->i64', m]]],
                    ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_map_val"]],
                    [
                        'if',
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 168],
                        [tailcall, "rt_w1d_err_not_map_val"]
                    ],
                    [tailcall, "rt_b_map_get_raw", m, k]
                ]
            ],
            [
                routine,
                "rt_b_map_has",
                [[m, val], [k, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let',
                    [[w, i64, ['val->i64', m]]],
                    ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_map_val"]],
                    [
                        'if',
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 168],
                        [tailcall, "rt_w1d_err_not_map_val"]
                    ],
                    [tailcall, "rt_b_map_has_raw", m, k]
                ]
            ],
            [
                routine,
                "rt_w1d_map_sym_find",
                [[m, val], [symk, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [cur, val, [load, val, ['i64->ptr', ['-', ['val->i64', m], 5]], 16]],
                        [kw, i64, ['val->i64', symk]]
                    ],
                    ['if', ['==', ['val->i64', cur], 7], [ret, ['i64->val', 0]]],
                    ['if', ['!=', ['and', kw, 7], 3], [tailcall, "rt_w1d_map_find_pair", m, symk]],
                    [
                        'let',
                        [
                            [h, i64, [load, i64, ['i64->ptr', ['-', kw, 3]], 16]],
                            [bt, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]]]
                        ],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let*',
                                [[cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 5]]], [bm, i64, [load, i64, cp, 8]]],
                                ['if', ['!=', [shr, bm, 32], 0], [tailcall, "rt_w1d_map_id_coll", cur, kw, 0]],
                                [
                                    'let',
                                    [[bit, i64, [zext, i64, [loadx, i32, bt, ['and', h, 31], 4, 0]]]],
                                    ['if', ['==', ['and', bm, bit], 0], [ret, ['i64->val', 0]]],
                                    [
                                        'let*',
                                        [
                                            [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]],
                                            [el, val, [loadx, val, cp, slot_idx, 8, 16]],
                                            [ew, i64, ['val->i64', el]]
                                        ],
                                        [
                                            'if',
                                            ['==', ['and', ew, 7], 1],
                                            [
                                                'if',
                                                ['==', ['val->i64', [load, val, ['i64->ptr', ['-', ew, 1]], 8]], kw],
                                                [ret, el],
                                                [ret, ['i64->val', 0]]
                                            ]
                                        ],
                                        ['set!', cur, el],
                                        ['set!', h, [shr, h, 5]]
                                    ]
                                ]
                            ]
                        ],
                        [ret, ['i64->val', 0]]
                    ]
                ]
            ],
            [
                routine,
                "rt_b_map_get_sym_raw",
                [[m, val], [k, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [[cur, val, [load, val, ['i64->ptr', ['-', ['val->i64', m], 5]], 16]], [kw, i64, ['val->i64', k]]],
                    ['if', ['==', ['val->i64', cur], 7], [ret, [nil]]],
                    ['if', ['!=', ['and', kw, 7], 3], [tailcall, "rt_b_map_get_raw", m, k]],
                    [
                        'let',
                        [
                            [h, i64, [load, i64, ['i64->ptr', ['-', kw, 3]], 16]],
                            [bt, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]]]
                        ],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let*',
                                [[cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 5]]], [bm, i64, [load, i64, cp, 8]]],
                                ['if', ['!=', [shr, bm, 32], 0], [tailcall, "rt_w1d_map_id_coll", cur, kw, 1]],
                                [
                                    'let',
                                    [[bit, i64, [zext, i64, [loadx, i32, bt, ['and', h, 31], 4, 0]]]],
                                    ['if', ['==', ['and', bm, bit], 0], [ret, [nil]]],
                                    [
                                        'let*',
                                        [
                                            [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]],
                                            [el, val, [loadx, val, cp, slot_idx, 8, 16]],
                                            [ew, i64, ['val->i64', el]]
                                        ],
                                        [
                                            'if',
                                            ['==', ['and', ew, 7], 1],
                                            [
                                                'let',
                                                [[pp, ptr, ['i64->ptr', ['-', ew, 1]]]],
                                                ['if', ['==', ['val->i64', [load, val, pp, 8]], kw], [ret, [load, val, pp, 16]], [ret, [nil]]]
                                            ]
                                        ],
                                        ['set!', cur, el],
                                        ['set!', h, [shr, h, 5]]
                                    ]
                                ]
                            ]
                        ],
                        [ret, [nil]]
                    ]
                ]
            ],
            [
                routine,
                "rt_b_map_has_sym_raw",
                [[m, val], [k, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [[cur, val, [load, val, ['i64->ptr', ['-', ['val->i64', m], 5]], 16]], [kw, i64, ['val->i64', k]]],
                    ['if', ['==', ['val->i64', cur], 7], [ret, [nil]]],
                    ['if', ['!=', ['and', kw, 7], 3], [tailcall, "rt_b_map_has_raw", m, k]],
                    [
                        'let',
                        [
                            [h, i64, [load, i64, ['i64->ptr', ['-', kw, 3]], 16]],
                            [bt, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]]]
                        ],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let*',
                                [[cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 5]]], [bm, i64, [load, i64, cp, 8]]],
                                ['if', ['!=', [shr, bm, 32], 0], [tailcall, "rt_w1d_map_id_coll", cur, kw, 2]],
                                [
                                    'let',
                                    [[bit, i64, [zext, i64, [loadx, i32, bt, ['and', h, 31], 4, 0]]]],
                                    ['if', ['==', ['and', bm, bit], 0], [ret, [nil]]],
                                    [
                                        'let*',
                                        [
                                            [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]],
                                            [el, val, [loadx, val, cp, slot_idx, 8, 16]],
                                            [ew, i64, ['val->i64', el]]
                                        ],
                                        [
                                            'if',
                                            ['==', ['and', ew, 7], 1],
                                            [
                                                'if',
                                                ['==', ['val->i64', [load, val, ['i64->ptr', ['-', ew, 1]], 8]], kw],
                                                [ret, [true]],
                                                [ret, [nil]]
                                            ]
                                        ],
                                        ['set!', cur, el],
                                        ['set!', h, [shr, h, 5]]
                                    ]
                                ]
                            ]
                        ],
                        [ret, [nil]]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_put",
                [[hn, val], [h_rem, i64], [depth, i64], [k, val], [v, val]],
                '->',
                [val, i64],
                [
                    'let',
                    [[bm, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', hn], 5]], 8]]],
                    [
                        'if',
                        ['!=', [shr, bm, 32], 0],
                        [
                            'let*',
                            [
                                [hdr, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', hn], 5]], 0]],
                                [ns, i64, [shr, ['-', [shr, hdr, 8], 16], 3]],
                                [i, i64, 0]
                            ],
                            [
                                while,
                                ['<', i, ns],
                                [
                                    'let*',
                                    [
                                        [pr, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', hn], 5]], i, 8, 16]],
                                        [pk, val, [load, val, ['i64->ptr', ['-', ['val->i64', pr], 1]], 8]]
                                    ],
                                    [
                                        'if',
                                        ['!=', [call, "rt_w1d_key_eq", pk, k], 0],
                                        [
                                            'let',
                                            [[pv, val, [load, val, ['i64->ptr', ['-', ['val->i64', pr], 1]], 16]]],
                                            ['if', ['==', ['val->i64', pv], ['val->i64', v]], [ret, hn, 0]],
                                            ['let', [[nhn, val, [call, "rt_w1d_hnode_replace_kv", hn, i, k, v]]], [ret, nhn, 0]]
                                        ]
                                    ]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            ['let', [[nhn, val, [call, "rt_w1d_hnode_insert_kv", hn, ns, 4294967296, k, v]]], [ret, nhn, 1]]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [
                                bit,
                                i64,
                                [
                                    zext,
                                    i64,
                                    [loadx, i32, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]], ['and', h_rem, 31], 4, 0]
                                ]
                            ],
                            [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]]
                        ],
                        [
                            'if',
                            ['==', ['and', bm, bit], 0],
                            [
                                'let',
                                [[nhn, val, [call, "rt_w1d_hnode_insert_kv", hn, slot_idx, ['or', bm, bit], k, v]]],
                                [ret, nhn, 1]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', hn], 5]], slot_idx, 8, 16]],
                                [ew, i64, ['val->i64', el]]
                            ],
                            [
                                'if',
                                ['!=', ['and', ew, 7], 1],
                                [
                                    'let-mv',
                                    [[nc, val], [added, i64]],
                                    [call, "rt_w1d_hnode_put", el, [shr, h_rem, 5], ['+', depth, 5], k, v],
                                    ['if', ['==', ['val->i64', nc], ['val->i64', el]], [ret, hn, 0]],
                                    ['let', [[nhn, val, [call, "rt_w1d_hnode_replace", hn, slot_idx, nc]]], [ret, nhn, added]]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [pk, val, [load, val, ['i64->ptr', ['-', ew, 1]], 8]],
                                    [kw, i64, ['val->i64', k]],
                                    [ktg, i64, ['and', kw, 7]],
                                    [
                                        matched,
                                        i64,
                                        [
                                            'if',
                                            ['or', ['==', ktg, 3], ['==', ktg, 0], ['==', ktg, 7]],
                                            ['if', ['==', ['val->i64', pk], kw], 1, 0],
                                            [call, "rt_w1d_key_eq", pk, k]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['!=', matched, 0],
                                    [
                                        'let',
                                        [[pv, val, [load, val, ['i64->ptr', ['-', ['val->i64', el], 1]], 16]]],
                                        ['if', ['==', ['val->i64', pv], ['val->i64', v]], [ret, hn, 0]],
                                        ['let', [[nhn, val, [call, "rt_w1d_hnode_replace_kv", hn, slot_idx, k, v]]], [ret, nhn, 0]]
                                    ]
                                ],
                                [
                                    'let*',
                                    [
                                        [npr, val, [call, "rt_b_cons", k, v]],
                                        [h_old, i64, [call, "rt_val_hash", [load, val, ['i64->ptr', ['-', ['val->i64', el], 1]], 8]]],
                                        [ndepth, i64, ['+', depth, 5]],
                                        [h0_next, i64, ['if', ['<', ndepth, 64], [shr, h_old, ndepth], 0]],
                                        [sub, val, [call, "rt_w1d_hnode_merge2", el, npr, h0_next, [shr, h_rem, 5], ndepth]],
                                        [nhn, val, [call, "rt_w1d_hnode_replace", hn, slot_idx, sub]]
                                    ],
                                    [ret, nhn, 1]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_map_put_root_ins",
                [[m, val], [h, i64], [slot_idx, i64], [nbmap, i64], [k, val], [v, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [mp_old, i64, ['-', ['val->i64', m], 5]],
                        [rp, i64, ['-', ['val->i64', [load, val, ['i64->ptr', mp_old], 16]], 5]],
                        [old_totb, i64, [shr, [load, i64, ['i64->ptr', rp], 0], 8]],
                        [new_totb, i64, ['+', old_totb, 8]],
                        [cur, i64, ['hp-get']],
                        [lim, i64, ['hl-get']],
                        [nxt, i64, ['+', cur, ['+', new_totb, 48]]]
                    ],
                    [
                        'if',
                        ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                        [
                            progn,
                            ['hp-set', nxt],
                            [
                                'let',
                                [[pp, ptr, ['i64->ptr', cur]]],
                                [store, i64, pp, 0, 6152],
                                [store, val, pp, 8, k],
                                [store, val, pp, 16, v]
                            ],
                            [
                                'let*',
                                [
                                    [hn_p, i64, ['+', cur, 24]],
                                    [dp, ptr, ['i64->ptr', hn_p]],
                                    [pre_b, i64, [shl, slot_idx, 3]],
                                    [mp_new, i64, ['+', hn_p, new_totb]],
                                    [np, ptr, ['i64->ptr', mp_new]]
                                ],
                                [store, i64, dp, 0, ['or', [shl, new_totb, 8], 232]],
                                [store, i64, dp, 8, nbmap],
                                [store, val, dp, ['+', 16, pre_b], ['i64->val', ['or', cur, 1]]],
                                [store, i64, np, 0, 6312],
                                [store, i64, np, 8, ['+', [load, i64, ['i64->ptr', mp_old], 8], 1]],
                                [store, val, np, 16, ['i64->val', ['or', hn_p, 5]]],
                                ['if', ['>', pre_b, 0], [memcpy, ['i64->ptr', ['+', hn_p, 16]], ['i64->ptr', ['+', rp, 16]], pre_b]],
                                [
                                    'let',
                                    [[tail_b, i64, ['-', ['-', old_totb, 16], pre_b]]],
                                    [
                                        'if',
                                        ['>', tail_b, 0],
                                        [
                                            memcpy,
                                            ['i64->ptr', ['+', hn_p, ['+', 24, pre_b]]],
                                            ['i64->ptr', ['+', rp, ['+', 16, pre_b]]],
                                            tail_b
                                        ]
                                    ]
                                ],
                                [ret, ['i64->val', ['or', mp_new, 5]]]
                            ]
                        ]
                    ],
                    [tailcall, "rt_w1d_map_put_h", m, h, k, v]
                ]
            ],
            [
                routine,
                "rt_w1d_map_put_root_upd",
                [[m, val], [h, i64], [slot_idx, i64], [k, val], [v, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [mp_old, i64, ['-', ['val->i64', m], 5]],
                        [rp, i64, ['-', ['val->i64', [load, val, ['i64->ptr', mp_old], 16]], 5]],
                        [totb, i64, [shr, [load, i64, ['i64->ptr', rp], 0], 8]],
                        [cur, i64, ['hp-get']],
                        [lim, i64, ['hl-get']],
                        [nxt, i64, ['+', cur, ['+', totb, 48]]]
                    ],
                    [
                        'if',
                        ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                        [
                            progn,
                            ['hp-set', nxt],
                            [
                                'let',
                                [[pp, ptr, ['i64->ptr', cur]]],
                                [store, i64, pp, 0, 6152],
                                [store, val, pp, 8, k],
                                [store, val, pp, 16, v]
                            ],
                            [
                                'let*',
                                [[hn_p, i64, ['+', cur, 24]], [mp_new, i64, ['+', hn_p, totb]], [np, ptr, ['i64->ptr', mp_new]]],
                                [store, i64, np, 0, 6312],
                                [store, i64, np, 8, [load, i64, ['i64->ptr', mp_old], 8]],
                                [store, val, np, 16, ['i64->val', ['or', hn_p, 5]]],
                                [memcpy, ['i64->ptr', hn_p], ['i64->ptr', rp], totb],
                                [storex, val, ['i64->ptr', hn_p], slot_idx, 8, 16, ['i64->val', ['or', cur, 1]]],
                                [ret, ['i64->val', ['or', mp_new, 5]]]
                            ]
                        ]
                    ],
                    [tailcall, "rt_w1d_map_put_h", m, h, k, v]
                ]
            ],
            [
                routine,
                "rt_w1d_map_put_child_slow",
                [[m, val], [h, i64], [r_slot, i64], [k, val], [v, val]],
                '->',
                [val],
                [
                    'let*',
                    [
                        [root, val, [load, val, ['i64->ptr', ['-', ['val->i64', m], 5]], 16]],
                        [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', root], 5]], r_slot, 8, 16]]
                    ],
                    [
                        'let-mv',
                        [[nc, val], [added, i64]],
                        [call, "rt_w1d_hnode_put", el, [shr, h, 5], 5, k, v],
                        ['if', ['==', ['val->i64', nc], ['val->i64', el]], [ret, m]],
                        [
                            'let*',
                            [
                                [root2, val, [load, val, ['i64->ptr', ['-', ['val->i64', m], 5]], 16]],
                                [nroot, val, [call, "rt_w1d_hnode_replace", root2, r_slot, nc]],
                                [cnt, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', m], 5]], 8]]
                            ],
                            [tailcall, "rt_w1d_map_alloc", ['+', cnt, added], nroot]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_map_put_lvl2_upd",
                [[m, val], [h, i64], [slots, i64], [k, val], [v, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [mp_old, i64, ['-', ['val->i64', m], 5]],
                        [r_slot, i64, ['and', slots, 255]],
                        [r_src, i64, ['-', ['val->i64', [load, val, ['i64->ptr', mp_old], 16]], 5]],
                        [r_totb, i64, [shr, [load, i64, ['i64->ptr', r_src], 0], 8]],
                        [c_src, i64, ['-', ['val->i64', [loadx, val, ['i64->ptr', r_src], r_slot, 8, 16]], 5]],
                        [c_totb, i64, [shr, [load, i64, ['i64->ptr', c_src], 0], 8]],
                        [cur, i64, ['hp-get']],
                        [lim, i64, ['hl-get']],
                        [nxt, i64, ['+', cur, ['+', ['+', c_totb, r_totb], 48]]]
                    ],
                    [
                        'if',
                        ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                        [
                            progn,
                            ['hp-set', nxt],
                            [
                                'let',
                                [[pp, ptr, ['i64->ptr', cur]]],
                                [store, i64, pp, 0, 6152],
                                [store, val, pp, 8, k],
                                [store, val, pp, 16, v]
                            ],
                            [memcpy, ['i64->ptr', ['+', cur, 24]], ['i64->ptr', c_src], c_totb],
                            [
                                'let*',
                                [
                                    [ch_p, i64, ['+', cur, 24]],
                                    [c_slot, i64, [shr, slots, 8]],
                                    [rt_p, i64, ['+', ch_p, c_totb]],
                                    [mp2, i64, ['-', ['val->i64', m], 5]],
                                    [r_src2, i64, ['-', ['val->i64', [load, val, ['i64->ptr', mp2], 16]], 5]],
                                    [r_totb2, i64, [shr, [load, i64, ['i64->ptr', r_src2], 0], 8]],
                                    [mp_new, i64, ['+', rt_p, r_totb2]],
                                    [np, ptr, ['i64->ptr', mp_new]]
                                ],
                                [storex, val, ['i64->ptr', ch_p], c_slot, 8, 16, ['i64->val', ['or', cur, 1]]],
                                [store, i64, np, 0, 6312],
                                [store, i64, np, 8, [load, i64, ['i64->ptr', mp2], 8]],
                                [store, val, np, 16, ['i64->val', ['or', rt_p, 5]]],
                                [memcpy, ['i64->ptr', rt_p], ['i64->ptr', r_src2], r_totb2],
                                [storex, val, ['i64->ptr', rt_p], ['and', slots, 255], 8, 16, ['i64->val', ['or', ch_p, 5]]],
                                [ret, ['i64->val', ['or', mp_new, 5]]]
                            ]
                        ]
                    ],
                    [tailcall, "rt_w1d_map_put_child_slow", m, h, ['and', slots, 255], k, v]
                ]
            ],
            [
                routine,
                "rt_w1d_map_put_lvl2_ins",
                [[m, val], [h, i64], [slots, i64], [nbmap, i64], [k, val], [v, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [mp_old, i64, ['-', ['val->i64', m], 5]],
                        [r_slot, i64, ['and', slots, 255]],
                        [r_src, i64, ['-', ['val->i64', [load, val, ['i64->ptr', mp_old], 16]], 5]],
                        [r_totb, i64, [shr, [load, i64, ['i64->ptr', r_src], 0], 8]],
                        [c_src, i64, ['-', ['val->i64', [loadx, val, ['i64->ptr', r_src], r_slot, 8, 16]], 5]],
                        [c_old, i64, [shr, [load, i64, ['i64->ptr', c_src], 0], 8]],
                        [c_new, i64, ['+', c_old, 8]],
                        [cur, i64, ['hp-get']],
                        [lim, i64, ['hl-get']],
                        [nxt, i64, ['+', cur, ['+', ['+', c_new, r_totb], 48]]]
                    ],
                    [
                        'if',
                        ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                        [
                            progn,
                            ['hp-set', nxt],
                            [
                                'let',
                                [[pp, ptr, ['i64->ptr', cur]]],
                                [store, i64, pp, 0, 6152],
                                [store, val, pp, 8, k],
                                [store, val, pp, 16, v]
                            ],
                            [
                                'let*',
                                [
                                    [ch_p, i64, ['+', cur, 24]],
                                    [dp, ptr, ['i64->ptr', ch_p]],
                                    [pre_b, i64, [shl, [shr, slots, 8], 3]]
                                ],
                                [store, i64, dp, 0, ['or', [shl, c_new, 8], 232]],
                                [store, i64, dp, 8, nbmap],
                                [store, val, dp, ['+', 16, pre_b], ['i64->val', ['or', cur, 1]]],
                                [
                                    'if',
                                    ['>', pre_b, 0],
                                    [memcpy, ['i64->ptr', ['+', ch_p, 16]], ['i64->ptr', ['+', c_src, 16]], pre_b]
                                ],
                                [
                                    'let',
                                    [[tail_b, i64, ['-', ['-', c_old, 16], pre_b]]],
                                    [
                                        'if',
                                        ['>', tail_b, 0],
                                        [
                                            memcpy,
                                            ['i64->ptr', ['+', ch_p, ['+', 24, pre_b]]],
                                            ['i64->ptr', ['+', c_src, ['+', 16, pre_b]]],
                                            tail_b
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [ch_p, i64, ['+', cur, 24]],
                                    [rt_p, i64, ['+', ch_p, c_new]],
                                    [mp2, i64, ['-', ['val->i64', m], 5]],
                                    [r_src2, i64, ['-', ['val->i64', [load, val, ['i64->ptr', mp2], 16]], 5]],
                                    [r_totb2, i64, [shr, [load, i64, ['i64->ptr', r_src2], 0], 8]],
                                    [mp_new, i64, ['+', rt_p, r_totb2]],
                                    [np, ptr, ['i64->ptr', mp_new]]
                                ],
                                [store, i64, np, 0, 6312],
                                [store, i64, np, 8, ['+', [load, i64, ['i64->ptr', mp2], 8], 1]],
                                [store, val, np, 16, ['i64->val', ['or', rt_p, 5]]],
                                [memcpy, ['i64->ptr', rt_p], ['i64->ptr', r_src2], r_totb2],
                                [storex, val, ['i64->ptr', rt_p], ['and', slots, 255], 8, 16, ['i64->val', ['or', ch_p, 5]]],
                                [ret, ['i64->val', ['or', mp_new, 5]]]
                            ]
                        ]
                    ],
                    [tailcall, "rt_w1d_map_put_child_slow", m, h, ['and', slots, 255], k, v]
                ]
            ],
            [
                routine,
                "rt_w1d_map_put_lvl2",
                [[m, val], [h, i64], [r_slot, i64], [k, val], [v, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [root, val, [load, val, ['i64->ptr', ['-', ['val->i64', m], 5]], 16]],
                        [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', root], 5]], r_slot, 8, 16]],
                        [cp, ptr, ['i64->ptr', ['-', ['val->i64', el], 5]]],
                        [bm, i64, [load, i64, cp, 8]]
                    ],
                    [
                        'if',
                        ['==', [shr, bm, 32], 0],
                        [
                            'let*',
                            [
                                [
                                    bit,
                                    i64,
                                    [
                                        zext,
                                        i64,
                                        [loadx, i32, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]], ['and', [shr, h, 5], 31], 4, 0]
                                    ]
                                ],
                                [c_slot, i64, [popcnt, ['and', bm, ['-', bit, 1]]]]
                            ],
                            [
                                'if',
                                ['==', ['and', bm, bit], 0],
                                [tailcall, "rt_w1d_map_put_lvl2_ins", m, h, ['or', r_slot, [shl, c_slot, 8]], ['or', bm, bit], k, v]
                            ],
                            [
                                'let*',
                                [[cel, val, [loadx, val, cp, c_slot, 8, 16]], [cew, i64, ['val->i64', cel]]],
                                [
                                    'if',
                                    ['==', ['and', cew, 7], 1],
                                    [
                                        'let',
                                        [[ep, ptr, ['i64->ptr', ['-', cew, 1]]]],
                                        [
                                            'if',
                                            ['==', ['val->i64', [load, val, ep, 8]], ['val->i64', k]],
                                            [
                                                'if',
                                                ['==', ['val->i64', [load, val, ep, 16]], ['val->i64', v]],
                                                [ret, m],
                                                [tailcall, "rt_w1d_map_put_lvl2_upd", m, h, ['or', r_slot, [shl, c_slot, 8]], k, v]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [tailcall, "rt_w1d_map_put_child_slow", m, h, r_slot, k, v]
                ]
            ],
            [
                routine,
                "rt_w1d_map_put_empty_slow",
                [[h, i64], [k, val], [v, val]],
                '->',
                [val],
                [
                    'let*',
                    [
                        [pr, val, [call, "rt_b_cons", k, v]],
                        [
                            hn,
                            val,
                            [
                                call,
                                "rt_w1d_hnode_mk1",
                                [zext, i64, [loadx, i32, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]], ['and', h, 31], 4, 0]],
                                pr
                            ]
                        ]
                    ],
                    [tailcall, "rt_w1d_map_alloc", 1, hn]
                ]
            ],
            [
                routine,
                "rt_w1d_map_put_h",
                [[m, val], [h, i64], [k, val], [v, val]],
                '->',
                [val],
                [
                    'let',
                    [[root, val, [load, val, ['i64->ptr', ['-', ['val->i64', m], 5]], 16]]],
                    ['if', ['==', ['val->i64', root], 7], [tailcall, "rt_w1d_map_put_empty_slow", h, k, v]],
                    [
                        'let-mv',
                        [[nroot, val], [added, i64]],
                        [call, "rt_w1d_hnode_put", root, h, 0, k, v],
                        ['if', ['==', ['val->i64', nroot], ['val->i64', root]], [ret, m]],
                        [
                            'let',
                            [[cnt, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', m], 5]], 8]]],
                            [tailcall, "rt_w1d_map_alloc", ['+', cnt, added], nroot]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_map_put_slow",
                [[m, val], [k, val], [v, val]],
                '->',
                [val],
                ['let', [[h, i64, [call, "rt_val_hash", k]]], [tailcall, "rt_w1d_map_put_h", m, h, k, v]]
            ],
            [
                routine,
                "rt_w1d_map_put_str_lvl2",
                [[m, val], [h, i64], [r_slot, i64], [k, val], [v, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [root, val, [load, val, ['i64->ptr', ['-', ['val->i64', m], 5]], 16]],
                        [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', root], 5]], r_slot, 8, 16]],
                        [cp, ptr, ['i64->ptr', ['-', ['val->i64', el], 5]]],
                        [bm, i64, [load, i64, cp, 8]]
                    ],
                    [
                        'if',
                        ['==', [shr, bm, 32], 0],
                        [
                            'let*',
                            [
                                [
                                    bit,
                                    i64,
                                    [
                                        zext,
                                        i64,
                                        [loadx, i32, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]], ['and', [shr, h, 5], 31], 4, 0]
                                    ]
                                ],
                                [c_slot, i64, [popcnt, ['and', bm, ['-', bit, 1]]]]
                            ],
                            [
                                'if',
                                ['==', ['and', bm, bit], 0],
                                [tailcall, "rt_w1d_map_put_lvl2_ins", m, h, ['or', r_slot, [shl, c_slot, 8]], ['or', bm, bit], k, v]
                            ],
                            [
                                'let*',
                                [[cel, val, [loadx, val, cp, c_slot, 8, 16]], [cew, i64, ['val->i64', cel]]],
                                [
                                    'if',
                                    ['==', ['and', cew, 7], 1],
                                    [
                                        'let*',
                                        [
                                            [ep, ptr, ['i64->ptr', ['-', cew, 1]]],
                                            [pkw, i64, ['val->i64', [load, val, ep, 8]]],
                                            [kw, i64, ['val->i64', k]]
                                        ],
                                        [
                                            'if',
                                            ['==', pkw, kw],
                                            [
                                                'if',
                                                ['==', ['val->i64', [load, val, ep, 16]], ['val->i64', v]],
                                                [ret, m],
                                                [tailcall, "rt_w1d_map_put_lvl2_upd", m, h, ['or', r_slot, [shl, c_slot, 8]], k, v]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['and', ['==', ['and', pkw, 7], 2], ['!=', ['tc-load', sandbox], 2]],
                                            [
                                                'let*',
                                                [[slen, i64, [load, i64, ['i64->ptr', ['-', kw, 2]], 8]], [po, i64, ['-', pkw, 2]]],
                                                [
                                                    'if',
                                                    ['and', ['<=', slen, 64], ['==', [load, i64, ['i64->ptr', po], 8], slen]],
                                                    [
                                                        'let',
                                                        [[p1, ptr, ['i64->ptr', ['+', po, 16]]], [p2, ptr, ['i64->ptr', ['+', kw, 14]]], [eq, i64, 1]],
                                                        [
                                                            'if',
                                                            ['>=', slen, 8],
                                                            [
                                                                'let',
                                                                [[lim8, i64, ['-', slen, 8]]],
                                                                [
                                                                    'if',
                                                                    ['!=', [load, i64, p1, lim8], [load, i64, p2, lim8]],
                                                                    ['set!', eq, 0],
                                                                    [
                                                                        while,
                                                                        ['>', lim8, 0],
                                                                        ['if', ['!=', [load, i64, p1, 0], [load, i64, p2, 0]], [progn, ['set!', eq, 0], [break]]],
                                                                        ['set!', p1, ['ptr+', p1, 8]],
                                                                        ['set!', p2, ['ptr+', p2, 8]],
                                                                        ['set!', lim8, ['-', lim8, 8]]
                                                                    ]
                                                                ]
                                                            ],
                                                            [
                                                                'let',
                                                                [['rem', i64, slen]],
                                                                [
                                                                    'if',
                                                                    ['>=', 'rem', 4],
                                                                    [
                                                                        'if',
                                                                        ['!=', [zext, i64, [load, i32, p1, 0]], [zext, i64, [load, i32, p2, 0]]],
                                                                        ['set!', eq, 0],
                                                                        [
                                                                            progn,
                                                                            ['set!', p1, ['ptr+', p1, 4]],
                                                                            ['set!', p2, ['ptr+', p2, 4]],
                                                                            ['set!', 'rem', ['-', 'rem', 4]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    'if',
                                                                    ['!=', eq, 0],
                                                                    [
                                                                        while,
                                                                        ['>', 'rem', 0],
                                                                        [
                                                                            'if',
                                                                            ['!=', [zext, i64, [load, i8, p1, 0]], [zext, i64, [load, i8, p2, 0]]],
                                                                            [progn, ['set!', eq, 0], [break]]
                                                                        ],
                                                                        ['set!', p1, ['ptr+', p1, 1]],
                                                                        ['set!', p2, ['ptr+', p2, 1]],
                                                                        ['set!', 'rem', ['-', 'rem', 1]]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            'if',
                                                            ['!=', eq, 0],
                                                            [
                                                                'if',
                                                                ['==', ['val->i64', [load, val, ep, 16]], ['val->i64', v]],
                                                                [ret, m],
                                                                [tailcall, "rt_w1d_map_put_lvl2_upd", m, h, ['or', r_slot, [shl, c_slot, 8]], k, v]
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
                    [tailcall, "rt_w1d_map_put_child_slow", m, h, r_slot, k, v]
                ]
            ],
            [
                routine,
                "rt_w1d_map_put_str_h",
                [[m, val], [h, i64], [k, val], [v, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let',
                    [
                        [root, val, [load, val, ['i64->ptr', ['-', ['val->i64', m], 5]], 16]],
                        [bt, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]]]
                    ],
                    [
                        'if',
                        ['==', ['val->i64', root], 7],
                        [
                            'let*',
                            [[cur, i64, ['hp-get']], [lim, i64, ['hl-get']], [nxt, i64, ['+', cur, 72]]],
                            [
                                'if',
                                ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                                [
                                    progn,
                                    ['hp-set', nxt],
                                    [
                                        'let',
                                        [[p0, ptr, ['i64->ptr', cur]]],
                                        [store, i64, p0, 0, 6152],
                                        [store, val, p0, 8, k],
                                        [store, val, p0, 16, v],
                                        [store, i64, p0, 24, 6376],
                                        [store, i64, p0, 32, [zext, i64, [loadx, i32, bt, ['and', h, 31], 4, 0]]],
                                        [store, val, p0, 40, ['i64->val', ['or', cur, 1]]],
                                        [store, i64, p0, 48, 6312],
                                        [store, i64, p0, 56, 1],
                                        [store, val, p0, 64, ['i64->val', ['or', ['+', cur, 24], 5]]],
                                        [ret, ['i64->val', ['or', ['+', cur, 48], 5]]]
                                    ]
                                ]
                            ],
                            [tailcall, "rt_w1d_map_put_empty_slow", h, k, v]
                        ]
                    ],
                    [
                        'let*',
                        [[cp, ptr, ['i64->ptr', ['-', ['val->i64', root], 5]]], [bm, i64, [load, i64, cp, 8]]],
                        [
                            'if',
                            ['==', [shr, bm, 32], 0],
                            [
                                'let*',
                                [
                                    [bit, i64, [zext, i64, [loadx, i32, bt, ['and', h, 31], 4, 0]]],
                                    [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]]
                                ],
                                [
                                    'if',
                                    ['==', ['and', bm, bit], 0],
                                    [tailcall, "rt_w1d_map_put_root_ins", m, h, slot_idx, ['or', bm, bit], k, v]
                                ],
                                [
                                    'let*',
                                    [[el, val, [loadx, val, cp, slot_idx, 8, 16]], [ew, i64, ['val->i64', el]]],
                                    ['if', ['!=', ['and', ew, 7], 1], [tailcall, "rt_w1d_map_put_str_lvl2", m, h, slot_idx, k, v]],
                                    [
                                        'let*',
                                        [[ep, ptr, ['i64->ptr', ['-', ew, 1]]], [pkw, i64, ['val->i64', [load, val, ep, 8]]]],
                                        [
                                            'if',
                                            ['==', pkw, ['val->i64', k]],
                                            [
                                                'if',
                                                ['==', ['val->i64', [load, val, ep, 16]], ['val->i64', v]],
                                                [ret, m],
                                                [tailcall, "rt_w1d_map_put_root_upd", m, h, slot_idx, k, v]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [tailcall, "rt_w1d_map_put_h", m, h, k, v]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_map_put_str",
                [[m, val], [k, val], [v, val]],
                '->',
                [val],
                [attrs, noguard],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w1d_map_put_slow", m, k, v]],
                [
                    'let*',
                    [
                        [kw, i64, ['val->i64', k]],
                        ['rem', i64, [load, i64, ['i64->ptr', ['-', kw, 2]], 8]],
                        [bp, ptr, ['i64->ptr', ['+', kw, 14]]],
                        [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
                        [k1, i64, -1800455987208640293],
                        [a0, i64, ['xor', ['xor', -3750763034362895579, seed], 'rem']],
                        [h, i64, ['xor', ['*', a0, k1], [umulh, a0, k1]]]
                    ],
                    [
                        while,
                        ['>=', 'rem', 8],
                        [
                            'let*',
                            [[w, i64, ['xor', [load, i64, bp, 0], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, w], [umulh, x, w]]],
                            ['set!', bp, ['ptr+', bp, 8]],
                            ['set!', 'rem', ['-', 'rem', 8]]
                        ]
                    ],
                    [
                        'if',
                        ['>=', 'rem', 4],
                        [
                            'let*',
                            [[w, i64, ['xor', [zext, i64, [load, i32, bp, 0]], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, w], [umulh, x, w]]],
                            ['set!', bp, ['ptr+', bp, 4]],
                            ['set!', 'rem', ['-', 'rem', 4]]
                        ]
                    ],
                    [
                        while,
                        ['>', 'rem', 0],
                        [
                            'let*',
                            [[b, i64, ['xor', [zext, i64, [load, i8, bp, 0]], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, b], [umulh, x, b]]],
                            ['set!', bp, ['ptr+', bp, 1]],
                            ['set!', 'rem', ['-', 'rem', 1]]
                        ]
                    ],
                    [
                        'let',
                        [[xf, i64, ['xor', h, seed]]],
                        [tailcall, "rt_w1d_map_put_str_h", m, ['xor', ['*', xf, k1], [umulh, xf, k1]], k, v]
                    ]
                ]
            ],
            [
                routine,
                "rt_b_map_put",
                [[m, val], [k, val], [v, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let',
                    [[w, i64, ['val->i64', m]]],
                    ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_map_val"]],
                    [
                        'let',
                        [[mp, ptr, ['i64->ptr', ['-', w, 5]]]],
                        ['if', ['!=', ['and', [load, i64, mp, 0], 248], 168], [tailcall, "rt_w1d_err_not_map_val"]],
                        [
                            'let*',
                            [[kw, i64, ['val->i64', k]], [tg, i64, ['and', kw, 7]], [h, i64, 0]],
                            [
                                'if',
                                ['==', tg, 3],
                                ['set!', h, [load, i64, ['i64->ptr', ['-', kw, 3]], 16]],
                                [
                                    'if',
                                    ['or', ['==', tg, 0], ['==', tg, 7]],
                                    [
                                        'let*',
                                        [
                                            [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
                                            [h0, i64, ['xor', ['xor', kw, seed], 5871781006564002453]],
                                            [h1, i64, ['*', ['xor', h0, [shr, h0, 3]], 1099511628211]],
                                            [h2, i64, ['*', ['xor', h1, [shr, h1, 33]], 1099511628211]]
                                        ],
                                        ['set!', h, ['xor', h2, [shr, h2, 29]]]
                                    ],
                                    [
                                        'if',
                                        ['==', tg, 2],
                                        [tailcall, "rt_w1d_map_put_str", m, k, v],
                                        [tailcall, "rt_w1d_map_put_slow", m, k, v]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[root, val, [load, val, mp, 16]], [bt, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]]]],
                                [
                                    'if',
                                    ['==', ['val->i64', root], 7],
                                    [
                                        'let*',
                                        [[cur, i64, ['hp-get']], [lim, i64, ['hl-get']], [nxt, i64, ['+', cur, 72]]],
                                        [
                                            'if',
                                            ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                                            [
                                                progn,
                                                ['hp-set', nxt],
                                                [
                                                    'let',
                                                    [[p0, ptr, ['i64->ptr', cur]]],
                                                    [store, i64, p0, 0, 6152],
                                                    [store, val, p0, 8, k],
                                                    [store, val, p0, 16, v],
                                                    [store, i64, p0, 24, 6376],
                                                    [store, i64, p0, 32, [zext, i64, [loadx, i32, bt, ['and', h, 31], 4, 0]]],
                                                    [store, val, p0, 40, ['i64->val', ['or', cur, 1]]],
                                                    [store, i64, p0, 48, 6312],
                                                    [store, i64, p0, 56, 1],
                                                    [store, val, p0, 64, ['i64->val', ['or', ['+', cur, 24], 5]]],
                                                    [ret, ['i64->val', ['or', ['+', cur, 48], 5]]]
                                                ]
                                            ]
                                        ],
                                        [tailcall, "rt_w1d_map_put_empty_slow", h, k, v]
                                    ]
                                ],
                                [
                                    'let*',
                                    [[cp, ptr, ['i64->ptr', ['-', ['val->i64', root], 5]]], [bm, i64, [load, i64, cp, 8]]],
                                    [
                                        'if',
                                        ['==', [shr, bm, 32], 0],
                                        [
                                            'let*',
                                            [
                                                [bit, i64, [zext, i64, [loadx, i32, bt, ['and', h, 31], 4, 0]]],
                                                [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]]
                                            ],
                                            [
                                                'if',
                                                ['==', ['and', bm, bit], 0],
                                                [tailcall, "rt_w1d_map_put_root_ins", m, h, slot_idx, ['or', bm, bit], k, v]
                                            ],
                                            [
                                                'let*',
                                                [[el, val, [loadx, val, cp, slot_idx, 8, 16]], [ew, i64, ['val->i64', el]]],
                                                ['if', ['!=', ['and', ew, 7], 1], [tailcall, "rt_w1d_map_put_lvl2", m, h, slot_idx, k, v]],
                                                [
                                                    'let',
                                                    [[ep, ptr, ['i64->ptr', ['-', ew, 1]]]],
                                                    [
                                                        'if',
                                                        ['==', ['val->i64', [load, val, ep, 8]], kw],
                                                        [
                                                            'if',
                                                            ['==', ['val->i64', [load, val, ep, 16]], ['val->i64', v]],
                                                            [ret, m],
                                                            [tailcall, "rt_w1d_map_put_root_upd", m, h, slot_idx, k, v]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [tailcall, "rt_w1d_map_put_h", m, h, k, v]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_fbip_hnode_put",
                [[hn, val], [h_rem, i64], [depth, i64], [k, val], [v, val], [own_lo, i64]],
                '->',
                [val, i64],
                [
                    'let',
                    [[bm, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', hn], 5]], 8]]],
                    [
                        'if',
                        ['!=', [shr, bm, 32], 0],
                        [
                            'let*',
                            [
                                [hdr, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', hn], 5]], 0]],
                                [ns, i64, [shr, ['-', [shr, hdr, 8], 16], 3]],
                                [i, i64, 0]
                            ],
                            [
                                while,
                                ['<', i, ns],
                                [
                                    'let*',
                                    [
                                        [pr, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', hn], 5]], i, 8, 16]],
                                        [pk, val, [load, val, ['i64->ptr', ['-', ['val->i64', pr], 1]], 8]]
                                    ],
                                    [
                                        'if',
                                        ['!=', [call, "rt_w1d_key_eq", pk, k], 0],
                                        [
                                            'let',
                                            [[pv, val, [load, val, ['i64->ptr', ['-', ['val->i64', pr], 1]], 16]]],
                                            ['if', ['==', ['val->i64', pv], ['val->i64', v]], [ret, hn, 0]],
                                            [
                                                'let*',
                                                [
                                                    [ns0, i64, ['tc-load', 'nursery-start']],
                                                    [ab0, i64, ['tc-load', 'arena-base']],
                                                    [ne0, i64, ['tc-load', 'nursery-end']],
                                                    [lo0a, i64, [select, ['u<', ns0, ab0], ab0, ns0]],
                                                    [lo0, i64, [select, ['u<', lo0a, own_lo], own_lo, lo0a]],
                                                    [pr_i, i64, ['-', ['val->i64', pr], 1]]
                                                ],
                                                [
                                                    'if',
                                                    ['and', ['u>=', pr_i, lo0], ['u<', pr_i, ne0]],
                                                    [
                                                        progn,
                                                        ['if', ['!=', ['val->i64', pk], ['val->i64', k]], [store, val, ['i64->ptr', pr_i], 8, k]],
                                                        [store, val, ['i64->ptr', pr_i], 16, v],
                                                        [ret, hn, 0]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'let*',
                                                [
                                                    [npr, val, [call, "rt_b_cons", k, v]],
                                                    [ns1, i64, ['tc-load', 'nursery-start']],
                                                    [ab1, i64, ['tc-load', 'arena-base']],
                                                    [ne1, i64, ['tc-load', 'nursery-end']],
                                                    [lo1a, i64, [select, ['u<', ns1, ab1], ab1, ns1]],
                                                    [lo1, i64, [select, ['u<', lo1a, own_lo], own_lo, lo1a]],
                                                    [hn_i, i64, ['-', ['val->i64', hn], 5]]
                                                ],
                                                [
                                                    'if',
                                                    ['and', ['u>=', hn_i, lo1], ['u<', hn_i, ne1]],
                                                    [progn, [storex, val, ['i64->ptr', hn_i], i, 8, 16, npr], [ret, hn, 0]]
                                                ],
                                                ['let', [[nhn, val, [call, "rt_w1d_hnode_replace", hn, i, npr]]], [ret, nhn, 0]]
                                            ]
                                        ]
                                    ]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            ['let', [[nhn, val, [call, "rt_w1d_hnode_insert_kv", hn, ns, 4294967296, k, v]]], [ret, nhn, 1]]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [
                                bit,
                                i64,
                                [
                                    zext,
                                    i64,
                                    [loadx, i32, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]], ['and', h_rem, 31], 4, 0]
                                ]
                            ],
                            [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]]
                        ],
                        [
                            'if',
                            ['==', ['and', bm, bit], 0],
                            [
                                'let',
                                [[nhn, val, [call, "rt_w1d_hnode_insert_kv", hn, slot_idx, ['or', bm, bit], k, v]]],
                                [ret, nhn, 1]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', hn], 5]], slot_idx, 8, 16]],
                                [ew, i64, ['val->i64', el]]
                            ],
                            [
                                'if',
                                ['!=', ['and', ew, 7], 1],
                                [
                                    'let-mv',
                                    [[nc, val], [added, i64]],
                                    [call, "rt_w1d_fbip_hnode_put", el, [shr, h_rem, 5], ['+', depth, 5], k, v, own_lo],
                                    ['if', ['==', ['val->i64', nc], ['val->i64', el]], [ret, hn, added]],
                                    [
                                        'let*',
                                        [
                                            [ns1, i64, ['tc-load', 'nursery-start']],
                                            [ab1, i64, ['tc-load', 'arena-base']],
                                            [ne1, i64, ['tc-load', 'nursery-end']],
                                            [lo1a, i64, [select, ['u<', ns1, ab1], ab1, ns1]],
                                            [lo1, i64, [select, ['u<', lo1a, own_lo], own_lo, lo1a]],
                                            [hn_i, i64, ['-', ['val->i64', hn], 5]]
                                        ],
                                        [
                                            'if',
                                            ['and', ['u>=', hn_i, lo1], ['u<', hn_i, ne1]],
                                            [progn, [storex, val, ['i64->ptr', hn_i], slot_idx, 8, 16, nc], [ret, hn, added]]
                                        ]
                                    ],
                                    ['let', [[nhn, val, [call, "rt_w1d_hnode_replace", hn, slot_idx, nc]]], [ret, nhn, added]]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [pk, val, [load, val, ['i64->ptr', ['-', ew, 1]], 8]],
                                    [kw, i64, ['val->i64', k]],
                                    [ktg, i64, ['and', kw, 7]],
                                    [
                                        matched,
                                        i64,
                                        [
                                            'if',
                                            ['or', ['==', ktg, 3], ['==', ktg, 0], ['==', ktg, 7]],
                                            ['if', ['==', ['val->i64', pk], kw], 1, 0],
                                            [call, "rt_w1d_key_eq", pk, k]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['!=', matched, 0],
                                    [
                                        'let',
                                        [[pv, val, [load, val, ['i64->ptr', ['-', ['val->i64', el], 1]], 16]]],
                                        ['if', ['==', ['val->i64', pv], ['val->i64', v]], [ret, hn, 0]],
                                        [
                                            'let*',
                                            [
                                                [ns0, i64, ['tc-load', 'nursery-start']],
                                                [ab0, i64, ['tc-load', 'arena-base']],
                                                [ne0, i64, ['tc-load', 'nursery-end']],
                                                [lo0a, i64, [select, ['u<', ns0, ab0], ab0, ns0]],
                                                [lo0, i64, [select, ['u<', lo0a, own_lo], own_lo, lo0a]],
                                                [el_i, i64, ['-', ['val->i64', el], 1]]
                                            ],
                                            [
                                                'if',
                                                ['and', ['u>=', el_i, lo0], ['u<', el_i, ne0]],
                                                [
                                                    progn,
                                                    ['if', ['!=', ['val->i64', pk], ['val->i64', k]], [store, val, ['i64->ptr', el_i], 8, k]],
                                                    [store, val, ['i64->ptr', el_i], 16, v],
                                                    [ret, hn, 0]
                                                ]
                                            ]
                                        ],
                                        [
                                            'let*',
                                            [
                                                [npr, val, [call, "rt_b_cons", k, v]],
                                                [ns1, i64, ['tc-load', 'nursery-start']],
                                                [ab1, i64, ['tc-load', 'arena-base']],
                                                [ne1, i64, ['tc-load', 'nursery-end']],
                                                [lo1a, i64, [select, ['u<', ns1, ab1], ab1, ns1]],
                                                [lo1, i64, [select, ['u<', lo1a, own_lo], own_lo, lo1a]],
                                                [hn_i, i64, ['-', ['val->i64', hn], 5]]
                                            ],
                                            [
                                                'if',
                                                ['and', ['u>=', hn_i, lo1], ['u<', hn_i, ne1]],
                                                [progn, [storex, val, ['i64->ptr', hn_i], slot_idx, 8, 16, npr], [ret, hn, 0]]
                                            ],
                                            ['let', [[nhn, val, [call, "rt_w1d_hnode_replace", hn, slot_idx, npr]]], [ret, nhn, 0]]
                                        ]
                                    ]
                                ],
                                [
                                    'let*',
                                    [
                                        [npr, val, [call, "rt_b_cons", k, v]],
                                        [h_old, i64, [call, "rt_val_hash", [load, val, ['i64->ptr', ['-', ['val->i64', el], 1]], 8]]],
                                        [ndepth, i64, ['+', depth, 5]],
                                        [h0_next, i64, ['if', ['<', ndepth, 64], [shr, h_old, ndepth], 0]],
                                        [sub, val, [call, "rt_w1d_hnode_merge2", el, npr, h0_next, [shr, h_rem, 5], ndepth]],
                                        [ns1, i64, ['tc-load', 'nursery-start']],
                                        [ab1, i64, ['tc-load', 'arena-base']],
                                        [ne1, i64, ['tc-load', 'nursery-end']],
                                        [lo1a, i64, [select, ['u<', ns1, ab1], ab1, ns1]],
                                        [lo1, i64, [select, ['u<', lo1a, own_lo], own_lo, lo1a]],
                                        [hn_i, i64, ['-', ['val->i64', hn], 5]]
                                    ],
                                    [
                                        'if',
                                        ['and', ['u>=', hn_i, lo1], ['u<', hn_i, ne1]],
                                        [progn, [storex, val, ['i64->ptr', hn_i], slot_idx, 8, 16, sub], [ret, hn, 1]]
                                    ],
                                    ['let', [[nhn, val, [call, "rt_w1d_hnode_replace", hn, slot_idx, sub]]], [ret, nhn, 1]]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_fbip_map_put_h",
                [[m, val], [h, i64], [k, val], [v, val]],
                '->',
                [val],
                [
                    'let',
                    [[root, val, [load, val, ['i64->ptr', ['-', ['val->i64', m], 5]], 16]]],
                    [
                        'if',
                        ['==', ['val->i64', root], 7],
                        [
                            'let*',
                            [
                                [pr, val, [call, "rt_b_cons", k, v]],
                                [
                                    hn,
                                    val,
                                    [
                                        call,
                                        "rt_w1d_hnode_mk1",
                                        [zext, i64, [loadx, i32, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]], ['and', h, 31], 4, 0]],
                                        pr
                                    ]
                                ],
                                [ns1, i64, ['tc-load', 'nursery-start']],
                                [ab1, i64, ['tc-load', 'arena-base']],
                                [ne1, i64, ['tc-load', 'nursery-end']],
                                [lo1, i64, [select, ['u<', ns1, ab1], ab1, ns1]],
                                [m_i, i64, ['-', ['val->i64', m], 5]]
                            ],
                            [
                                'if',
                                ['and', ['u>=', m_i, lo1], ['u<', m_i, ne1]],
                                [progn, [store, i64, ['i64->ptr', m_i], 8, 1], [store, val, ['i64->ptr', m_i], 16, hn], [ret, m]]
                            ],
                            [tailcall, "rt_w1d_map_alloc", 1, hn]
                        ]
                    ],
                    [
                        'let',
                        [[own_lo, i64, ['+', ['-', ['val->i64', m], 5], 1]]],
                        [
                            'let-mv',
                            [[nroot, val], [added, i64]],
                            [call, "rt_w1d_fbip_hnode_put", root, h, 0, k, v, own_lo],
                            ['if', ['and', ['==', ['val->i64', nroot], ['val->i64', root]], ['==', added, 0]], [ret, m]],
                            [
                                'let*',
                                [
                                    [m_i, i64, ['-', ['val->i64', m], 5]],
                                    [cnt, i64, [load, i64, ['i64->ptr', m_i], 8]],
                                    [ns1, i64, ['tc-load', 'nursery-start']],
                                    [ab1, i64, ['tc-load', 'arena-base']],
                                    [ne1, i64, ['tc-load', 'nursery-end']],
                                    [lo1, i64, [select, ['u<', ns1, ab1], ab1, ns1]]
                                ],
                                [
                                    'if',
                                    ['and', ['u>=', m_i, lo1], ['u<', m_i, ne1]],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', m_i], 8, ['+', cnt, added]],
                                        [store, val, ['i64->ptr', m_i], 16, nroot],
                                        [ret, m]
                                    ]
                                ],
                                [tailcall, "rt_w1d_map_alloc", ['+', cnt, added], nroot]
                            ]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_fbip_map_put_slow",
                [[m, val], [k, val], [v, val]],
                '->',
                [val],
                ['let', [[h, i64, [call, "rt_val_hash", k]]], [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]]
            ],
            [
                routine,
                "rt_w1d_fbip_map_put_str_h",
                [[m, val], [h, i64], [k, val], [v, val], [ne, i64]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [[m_i, i64, ['-', ['val->i64', m], 5]], [cur, val, [load, val, ['i64->ptr', m_i], 16]]],
                    ['if', ['==', ['val->i64', cur], 7], [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]],
                    [
                        'let',
                        [
                            [own_lo, i64, ['+', m_i, 1]],
                            [hc, i64, h],
                            [bt, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]]]
                        ],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let*',
                                [[cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 5]]], [bm, i64, [load, i64, cp, 8]]],
                                ['if', ['!=', [shr, bm, 32], 0], [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]],
                                [
                                    'let',
                                    [[bit, i64, [zext, i64, [loadx, i32, bt, ['and', hc, 31], 4, 0]]]],
                                    ['if', ['==', ['and', bm, bit], 0], [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]],
                                    [
                                        'let*',
                                        [
                                            [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]],
                                            [el, val, [loadx, val, cp, slot_idx, 8, 16]],
                                            [ew, i64, ['val->i64', el]]
                                        ],
                                        [
                                            'if',
                                            ['==', ['and', ew, 7], 1],
                                            [
                                                'let*',
                                                [
                                                    [el_i, i64, ['-', ew, 1]],
                                                    [ep, ptr, ['i64->ptr', el_i]],
                                                    [pkw, i64, ['val->i64', [load, val, ep, 8]]],
                                                    [kw, i64, ['val->i64', k]]
                                                ],
                                                [
                                                    'if',
                                                    ['==', pkw, kw],
                                                    [
                                                        progn,
                                                        ['if', ['==', ['val->i64', [load, val, ep, 16]], ['val->i64', v]], [ret, m]],
                                                        ['if', ['and', ['u>=', el_i, own_lo], ['u<', el_i, ne]], [progn, [store, val, ep, 16, v], [ret, m]]],
                                                        [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]
                                                    ]
                                                ],
                                                [
                                                    'let',
                                                    [[slen, i64, [load, i64, ['i64->ptr', ['-', kw, 2]], 8]]],
                                                    [
                                                        'if',
                                                        ['or', ['!=', ['and', pkw, 7], 2], ['>', slen, 64]],
                                                        [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]
                                                    ],
                                                    [
                                                        'let',
                                                        [[po, i64, ['-', pkw, 2]]],
                                                        [
                                                            'if',
                                                            ['!=', [load, i64, ['i64->ptr', po], 8], slen],
                                                            [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]
                                                        ],
                                                        [
                                                            'let',
                                                            [[p1, ptr, ['i64->ptr', ['+', po, 16]]], [p2, ptr, ['i64->ptr', ['+', kw, 14]]]],
                                                            [
                                                                'if',
                                                                ['>=', slen, 8],
                                                                [
                                                                    'let',
                                                                    [[lim8, i64, ['-', slen, 8]]],
                                                                    [
                                                                        'if',
                                                                        ['!=', [load, i64, p1, lim8], [load, i64, p2, lim8]],
                                                                        [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]
                                                                    ],
                                                                    [
                                                                        while,
                                                                        ['>', lim8, 0],
                                                                        [
                                                                            'if',
                                                                            ['!=', [load, i64, p1, 0], [load, i64, p2, 0]],
                                                                            [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]
                                                                        ],
                                                                        ['set!', p1, ['ptr+', p1, 8]],
                                                                        ['set!', p2, ['ptr+', p2, 8]],
                                                                        ['set!', lim8, ['-', lim8, 8]]
                                                                    ]
                                                                ],
                                                                [
                                                                    'let',
                                                                    [['rem', i64, slen]],
                                                                    [
                                                                        'if',
                                                                        ['>=', 'rem', 4],
                                                                        [
                                                                            progn,
                                                                            [
                                                                                'if',
                                                                                ['!=', [zext, i64, [load, i32, p1, 0]], [zext, i64, [load, i32, p2, 0]]],
                                                                                [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]
                                                                            ],
                                                                            ['set!', p1, ['ptr+', p1, 4]],
                                                                            ['set!', p2, ['ptr+', p2, 4]],
                                                                            ['set!', 'rem', ['-', 'rem', 4]]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        while,
                                                                        ['>', 'rem', 0],
                                                                        [
                                                                            'if',
                                                                            ['!=', [zext, i64, [load, i8, p1, 0]], [zext, i64, [load, i8, p2, 0]]],
                                                                            [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]
                                                                        ],
                                                                        ['set!', p1, ['ptr+', p1, 1]],
                                                                        ['set!', p2, ['ptr+', p2, 1]],
                                                                        ['set!', 'rem', ['-', 'rem', 1]]
                                                                    ]
                                                                ]
                                                            ],
                                                            ['if', ['==', ['val->i64', [load, val, ep, 16]], ['val->i64', v]], [ret, m]],
                                                            [
                                                                'if',
                                                                ['and', ['u>=', el_i, own_lo], ['u<', el_i, ne]],
                                                                [progn, [store, val, ep, 8, k], [store, val, ep, 16, v], [ret, m]]
                                                            ],
                                                            [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        ['set!', cur, el],
                                        ['set!', hc, [shr, hc, 5]]
                                    ]
                                ]
                            ]
                        ],
                        [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_fbip_map_put_str",
                [[m, val], [k, val], [v, val], [ne, i64]],
                '->',
                [val],
                [attrs, noguard],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w1d_fbip_map_put_slow", m, k, v]],
                [
                    'let*',
                    [
                        [kw, i64, ['val->i64', k]],
                        ['rem', i64, [load, i64, ['i64->ptr', ['-', kw, 2]], 8]],
                        [bp, ptr, ['i64->ptr', ['+', kw, 14]]],
                        [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
                        [k1, i64, -1800455987208640293],
                        [a0, i64, ['xor', ['xor', -3750763034362895579, seed], 'rem']],
                        [h, i64, ['xor', ['*', a0, k1], [umulh, a0, k1]]]
                    ],
                    [
                        while,
                        ['>=', 'rem', 8],
                        [
                            'let*',
                            [[w, i64, ['xor', [load, i64, bp, 0], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, w], [umulh, x, w]]],
                            ['set!', bp, ['ptr+', bp, 8]],
                            ['set!', 'rem', ['-', 'rem', 8]]
                        ]
                    ],
                    [
                        'if',
                        ['>=', 'rem', 4],
                        [
                            'let*',
                            [[w, i64, ['xor', [zext, i64, [load, i32, bp, 0]], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, w], [umulh, x, w]]],
                            ['set!', bp, ['ptr+', bp, 4]],
                            ['set!', 'rem', ['-', 'rem', 4]]
                        ]
                    ],
                    [
                        while,
                        ['>', 'rem', 0],
                        [
                            'let*',
                            [[b, i64, ['xor', [zext, i64, [load, i8, bp, 0]], seed]], [x, i64, ['xor', h, k1]]],
                            ['set!', h, ['xor', ['*', x, b], [umulh, x, b]]],
                            ['set!', bp, ['ptr+', bp, 1]],
                            ['set!', 'rem', ['-', 'rem', 1]]
                        ]
                    ],
                    [
                        'let',
                        [[xf, i64, ['xor', h, seed]]],
                        [tailcall, "rt_w1d_fbip_map_put_str_h", m, ['xor', ['*', xf, k1], [umulh, xf, k1]], k, v, ne]
                    ]
                ]
            ],
            [
                routine,
                "rt_fbip_map_put",
                [[m, val], [k, val], [v, val]],
                '->',
                [val],
                [attrs, noguard],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_b_map_put", m, k, v]],
                [
                    'let',
                    [[w, i64, ['val->i64', m]]],
                    ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_map_val"]],
                    [
                        'let',
                        [[m_i, i64, ['-', w, 5]]],
                        [
                            'if',
                            ['!=', ['and', [load, i64, ['i64->ptr', m_i], 0], 248], 168],
                            [tailcall, "rt_w1d_err_not_map_val"]
                        ],
                        [
                            'let*',
                            [
                                [ns, i64, ['tc-load', 'nursery-start']],
                                [ab, i64, ['tc-load', 'arena-base']],
                                [ne, i64, ['tc-load', 'nursery-end']],
                                [lo, i64, [select, ['u<', ns, ab], ab, ns]]
                            ],
                            ['if', ['or', ['u<', m_i, lo], ['u>=', m_i, ne]], [tailcall, "rt_b_map_put", m, k, v]],
                            [
                                'let*',
                                [[kw, i64, ['val->i64', k]], [tg, i64, ['and', kw, 7]], [h, i64, 0]],
                                [
                                    'if',
                                    ['==', tg, 3],
                                    ['set!', h, [load, i64, ['i64->ptr', ['-', kw, 3]], 16]],
                                    [
                                        'if',
                                        ['or', ['==', tg, 0], ['==', tg, 7]],
                                        [
                                            'let*',
                                            [
                                                [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
                                                [h0, i64, ['xor', ['xor', kw, seed], 5871781006564002453]],
                                                [h1, i64, ['*', ['xor', h0, [shr, h0, 3]], 1099511628211]],
                                                [h2, i64, ['*', ['xor', h1, [shr, h1, 33]], 1099511628211]]
                                            ],
                                            ['set!', h, ['xor', h2, [shr, h2, 29]]]
                                        ],
                                        [
                                            'if',
                                            ['==', tg, 2],
                                            [tailcall, "rt_w1d_fbip_map_put_str", m, k, v, ne],
                                            [tailcall, "rt_w1d_fbip_map_put_slow", m, k, v]
                                        ]
                                    ]
                                ],
                                [
                                    'let',
                                    [[cur, val, [load, val, ['i64->ptr', m_i], 16]]],
                                    ['if', ['==', ['val->i64', cur], 7], [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]],
                                    [
                                        'let',
                                        [
                                            [own_lo, i64, ['+', m_i, 1]],
                                            [hc, i64, h],
                                            [bt, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]]]
                                        ],
                                        [
                                            while,
                                            ['==', 1, 1],
                                            [
                                                'let*',
                                                [[cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 5]]], [bm, i64, [load, i64, cp, 8]]],
                                                ['if', ['!=', [shr, bm, 32], 0], [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]],
                                                [
                                                    'let',
                                                    [[bit, i64, [zext, i64, [loadx, i32, bt, ['and', hc, 31], 4, 0]]]],
                                                    ['if', ['==', ['and', bm, bit], 0], [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]],
                                                    [
                                                        'let*',
                                                        [
                                                            [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]],
                                                            [el, val, [loadx, val, cp, slot_idx, 8, 16]],
                                                            [ew, i64, ['val->i64', el]]
                                                        ],
                                                        [
                                                            'if',
                                                            ['==', ['and', ew, 7], 1],
                                                            [
                                                                'let*',
                                                                [[el_i, i64, ['-', ew, 1]], [ep, ptr, ['i64->ptr', el_i]]],
                                                                [
                                                                    'if',
                                                                    ['==', ['val->i64', [load, val, ep, 8]], kw],
                                                                    [
                                                                        progn,
                                                                        ['if', ['==', ['val->i64', [load, val, ep, 16]], ['val->i64', v]], [ret, m]],
                                                                        ['if', ['and', ['u>=', el_i, own_lo], ['u<', el_i, ne]], [progn, [store, val, ep, 16, v], [ret, m]]]
                                                                    ]
                                                                ],
                                                                [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]
                                                            ]
                                                        ],
                                                        ['set!', cur, el],
                                                        ['set!', hc, [shr, hc, 5]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [tailcall, "rt_w1d_fbip_map_put_h", m, h, k, v]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_del",
                [[hn, val], [h_rem, i64], [k, val]],
                '->',
                [val, i64],
                [
                    'let',
                    [[bm, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', hn], 5]], 8]]],
                    [
                        'if',
                        ['!=', [shr, bm, 32], 0],
                        [
                            'let*',
                            [
                                [hdr, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', hn], 5]], 0]],
                                [ns, i64, [shr, ['-', [shr, hdr, 8], 16], 3]],
                                [i, i64, 0]
                            ],
                            [
                                while,
                                ['<', i, ns],
                                [
                                    'let*',
                                    [
                                        [pr, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', hn], 5]], i, 8, 16]],
                                        [pk, val, [load, val, ['i64->ptr', ['-', ['val->i64', pr], 1]], 8]]
                                    ],
                                    [
                                        'if',
                                        ['!=', [call, "rt_w1d_key_eq", pk, k], 0],
                                        [
                                            progn,
                                            ['if', ['<=', ns, 1], [ret, [nil], 1]],
                                            [
                                                'if',
                                                ['==', ns, 2],
                                                [
                                                    'let',
                                                    [[other_idx, i64, ['if', ['==', i, 0], 1, 0]]],
                                                    [ret, [loadx, val, ['i64->ptr', ['-', ['val->i64', hn], 5]], other_idx, 8, 16], 1]
                                                ]
                                            ],
                                            ['let', [[nhn, val, [call, "rt_w1d_hnode_remove", hn, i, 4294967296]]], [ret, nhn, 1]]
                                        ]
                                    ]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            [ret, hn, 0]
                        ]
                    ],
                    [
                        'let',
                        [
                            [
                                bit,
                                i64,
                                [
                                    zext,
                                    i64,
                                    [loadx, i32, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]], ['and', h_rem, 31], 4, 0]
                                ]
                            ]
                        ],
                        ['if', ['==', ['and', bm, bit], 0], [ret, hn, 0]],
                        [
                            'let*',
                            [
                                [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]],
                                [hdr, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', hn], 5]], 0]],
                                [ns, i64, [shr, ['-', [shr, hdr, 8], 16], 3]],
                                [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', hn], 5]], slot_idx, 8, 16]],
                                [ew, i64, ['val->i64', el]]
                            ],
                            [
                                'if',
                                ['==', ['and', ew, 7], 1],
                                [
                                    'let*',
                                    [
                                        [pk, val, [load, val, ['i64->ptr', ['-', ew, 1]], 8]],
                                        [kw, i64, ['val->i64', k]],
                                        [ktg, i64, ['and', kw, 7]],
                                        [
                                            matched,
                                            i64,
                                            [
                                                'if',
                                                ['or', ['==', ktg, 3], ['==', ktg, 0], ['==', ktg, 7]],
                                                ['if', ['==', ['val->i64', pk], kw], 1, 0],
                                                [call, "rt_w1d_key_eq", pk, k]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['!=', matched, 0],
                                        [
                                            progn,
                                            ['if', ['<=', ns, 1], [ret, [nil], 1]],
                                            [
                                                'if',
                                                ['==', ns, 2],
                                                [
                                                    'let*',
                                                    [
                                                        [other_idx, i64, ['if', ['==', slot_idx, 0], 1, 0]],
                                                        ['rem', val, [loadx, val, ['i64->ptr', ['-', ['val->i64', hn], 5]], other_idx, 8, 16]]
                                                    ],
                                                    ['if', ['==', ['and', ['val->i64', 'rem'], 7], 1], [ret, 'rem', 1]]
                                                ]
                                            ],
                                            ['let', [[nhn, val, [call, "rt_w1d_hnode_remove", hn, slot_idx, ['xor', bm, bit]]]], [ret, nhn, 1]]
                                        ],
                                        [ret, hn, 0]
                                    ]
                                ]
                            ],
                            [
                                'let-mv',
                                [[nc, val], [deld, i64]],
                                [call, "rt_w1d_hnode_del", el, [shr, h_rem, 5], k],
                                ['if', ['==', deld, 0], [ret, hn, 0]],
                                [
                                    'if',
                                    ['==', ['val->i64', nc], 7],
                                    [
                                        progn,
                                        ['if', ['<=', ns, 1], [ret, [nil], 1]],
                                        [
                                            'if',
                                            ['==', ns, 2],
                                            [
                                                'let*',
                                                [
                                                    [other_idx, i64, ['if', ['==', slot_idx, 0], 1, 0]],
                                                    ['rem', val, [loadx, val, ['i64->ptr', ['-', ['val->i64', hn], 5]], other_idx, 8, 16]]
                                                ],
                                                ['if', ['==', ['and', ['val->i64', 'rem'], 7], 1], [ret, 'rem', 1]]
                                            ]
                                        ],
                                        ['let', [[nhn, val, [call, "rt_w1d_hnode_remove", hn, slot_idx, ['xor', bm, bit]]]], [ret, nhn, 1]]
                                    ]
                                ],
                                ['if', ['and', ['==', ns, 1], ['==', ['and', ['val->i64', nc], 7], 1]], [ret, nc, 1]],
                                ['let', [[nhn, val, [call, "rt_w1d_hnode_replace", hn, slot_idx, nc]]], [ret, nhn, 1]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_map_del_h",
                [[m, val], [h, i64], [k, val]],
                '->',
                [val],
                [
                    'let',
                    [[root, val, [load, val, ['i64->ptr', ['-', ['val->i64', m], 5]], 16]]],
                    [
                        'let-mv',
                        [[nroot, val], [deld, i64]],
                        [call, "rt_w1d_hnode_del", root, h, k],
                        ['if', ['==', deld, 0], [ret, m]],
                        ['if', ['==', ['val->i64', nroot], 7], [tailcall, "rt_b_make_map"]],
                        [
                            'if',
                            ['==', ['and', ['val->i64', nroot], 7], 1],
                            [
                                'let*',
                                [
                                    [hk, i64, [call, "rt_val_hash", [load, val, ['i64->ptr', ['-', ['val->i64', nroot], 1]], 8]]],
                                    [wrapped, val, [call, "rt_w1d_hnode_mk1", [shl, 1, ['and', hk, 31]], nroot]],
                                    [cnt, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', m], 5]], 8]]
                                ],
                                [tailcall, "rt_w1d_map_alloc", ['-', cnt, 1], wrapped]
                            ]
                        ],
                        [
                            'let',
                            [[cnt, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', m], 5]], 8]]],
                            [tailcall, "rt_w1d_map_alloc", ['-', cnt, 1], nroot]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_map_del_slow",
                [[m, val], [k, val]],
                '->',
                [val],
                ['let', [[h, i64, [call, "rt_val_hash", k]]], [tailcall, "rt_w1d_map_del_h", m, h, k]]
            ],
            [
                routine,
                "rt_b_map_del",
                [[m, val], [k, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let',
                    [[w, i64, ['val->i64', m]]],
                    ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_map_val"]],
                    [
                        'let',
                        [[mp, ptr, ['i64->ptr', ['-', w, 5]]]],
                        ['if', ['!=', ['and', [load, i64, mp, 0], 248], 168], [tailcall, "rt_w1d_err_not_map_val"]],
                        [
                            'let',
                            [[root, val, [load, val, mp, 16]]],
                            ['if', ['==', ['val->i64', root], 7], [ret, m]],
                            [
                                'let*',
                                [[kw, i64, ['val->i64', k]], [tg, i64, ['and', kw, 7]], [h, i64, 0]],
                                [
                                    'if',
                                    ['==', tg, 3],
                                    ['set!', h, [load, i64, ['i64->ptr', ['-', kw, 3]], 16]],
                                    [
                                        'if',
                                        ['or', ['==', tg, 0], ['==', tg, 7]],
                                        [
                                            'let*',
                                            [
                                                [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
                                                [h0, i64, ['xor', ['xor', kw, seed], 5871781006564002453]],
                                                [h1, i64, ['*', ['xor', h0, [shr, h0, 3]], 1099511628211]],
                                                [h2, i64, ['*', ['xor', h1, [shr, h1, 33]], 1099511628211]]
                                            ],
                                            ['set!', h, ['xor', h2, [shr, h2, 29]]]
                                        ],
                                        [tailcall, "rt_w1d_map_del_slow", m, k]
                                    ]
                                ],
                                [
                                    'let*',
                                    [
                                        [cp, ptr, ['i64->ptr', ['-', ['val->i64', root], 5]]],
                                        [bm, i64, [load, i64, cp, 8]],
                                        [
                                            bit,
                                            i64,
                                            [zext, i64, [loadx, i32, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]], ['and', h, 31], 4, 0]]
                                        ]
                                    ],
                                    ['if', ['and', ['==', [shr, bm, 32], 0], ['==', ['and', bm, bit], 0]], [ret, m]],
                                    [tailcall, "rt_w1d_map_del_h", m, h, k]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_key_rank",
                [[v, val]],
                '->',
                [i64],
                [attrs, noguard],
                [
                    'let*',
                    [[w, i64, ['val->i64', v]], [tg, i64, ['and', w, 7]]],
                    ['if', ['or', ['==', tg, 0], ['==', tg, 6]], [ret, 0]],
                    ['if', ['==', tg, 2], [ret, 2]],
                    ['if', ['==', tg, 3], [ret, 3]],
                    ['if', ['==', w, 7], [ret, 4]],
                    ['if', ['==', tg, 1], [ret, 5]],
                    [
                        'if',
                        ['==', tg, 5],
                        [
                            'let',
                            [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]],
                            ['if', ['==', sub, 216], [ret, 1]],
                            ['if', ['or', ['==', sub, 104], ['==', sub, 120], ['==', sub, 152]], [ret, 6]],
                            ['if', ['==', sub, 168], [ret, 7]],
                            ['if', ['==', sub, 200], [ret, 8]],
                            ['if', ['==', sub, 136], [ret, 9]],
                            ['if', ['==', sub, 56], [ret, 11]],
                            ['if', ['==', sub, 88], [ret, 12]],
                            ['if', ['==', sub, 184], [ret, 13]],
                            ['if', ['==', sub, 248], [ret, 14]]
                        ]
                    ],
                    [ret, 10]
                ]
            ],
            [
                routine,
                "rt_w1d_cmp_i64",
                [[a, i64], [b, i64]],
                '->',
                [i64],
                [attrs, noguard],
                [ret, ['if', ['<', a, b], -1, ['if', ['>', a, b], 1, 0]]]
            ],
            [
                routine,
                "rt_w1d_cmp_num",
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
                        ['and', ['==', ta, 0], ['==', tb, 0]],
                        [tailcall, "rt_w1d_cmp_i64", [sar, wa, 3], [sar, wb, 3]]
                    ],
                    [
                        'let*',
                        [
                            [
                                sa,
                                i64,
                                ['if', ['==', ta, 0], ['if', ['<', wa, 0], -1, 1], [load, i64, ['i64->ptr', ['-', wa, 6]], 8]]
                            ],
                            [
                                sb,
                                i64,
                                ['if', ['==', tb, 0], ['if', ['<', wb, 0], -1, 1], [load, i64, ['i64->ptr', ['-', wb, 6]], 8]]
                            ]
                        ],
                        ['if', ['<', sa, sb], [ret, -1]],
                        ['if', ['>', sa, sb], [ret, 1]],
                        ['if', ['==', ta, 0], [ret, ['if', ['>', sa, 0], -1, 1]]],
                        ['if', ['==', tb, 0], [ret, ['if', ['>', sa, 0], 1, -1]]],
                        [
                            'let*',
                            [
                                [pa, ptr, ['i64->ptr', ['-', wa, 6]]],
                                [pb, ptr, ['i64->ptr', ['-', wb, 6]]],
                                [la, i64, [load, i64, pa, 16]],
                                [lb, i64, [load, i64, pb, 16]],
                                [mag_cmp, i64, 0]
                            ],
                            [
                                'if',
                                ['<', la, lb],
                                ['set!', mag_cmp, -1],
                                [
                                    'if',
                                    ['>', la, lb],
                                    ['set!', mag_cmp, 1],
                                    [
                                        'let',
                                        [[i, i64, ['-', la, 1]]],
                                        [
                                            while,
                                            ['>=', i, 0],
                                            [
                                                'let',
                                                [
                                                    [da, i64, [zext, i64, [loadx, i32, pa, i, 4, 24]]],
                                                    [db, i64, [zext, i64, [loadx, i32, pb, i, 4, 24]]]
                                                ],
                                                ['if', ['u<', da, db], [progn, ['set!', mag_cmp, -1], [break]]],
                                                ['if', ['u>', da, db], [progn, ['set!', mag_cmp, 1], [break]]]
                                            ],
                                            ['set!', i, ['-', i, 1]]
                                        ]
                                    ]
                                ]
                            ],
                            [ret, ['if', ['<', sa, 0], ['-', 0, mag_cmp], mag_cmp]]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_cmp_f64",
                [[a, f64], [b, f64]],
                '->',
                [i64],
                [attrs, noguard],
                ['if', ['f<', a, b], [ret, -1]],
                ['if', ['f>', a, b], [ret, 1]],
                [
                    'if',
                    ['f==', a, b],
                    [
                        'let',
                        [[ba, i64, ['f64->bits', a]], [bb, i64, ['f64->bits', b]]],
                        ['if', ['<', ba, bb], [ret, -1]],
                        ['if', ['>', ba, bb], [ret, 1]],
                        [ret, 0]
                    ]
                ],
                ['if', ['f-ord', a, a], [ret, -1]],
                ['if', ['f-ord', b, b], [ret, 1]],
                [ret, 0]
            ]
        ],
        [xa_air_rt_w1d_cmp_bytes_routine() | [xa_air_rt_w1d_eq_bytes_raw_routine() | [
            [
                routine,
                "rt_w1d_cmp_str",
                [[a, val], [b, val]],
                '->',
                [i64],
                [attrs, noguard],
                [
                    'let',
                    [[oa, i64, ['-', ['val->i64', a], 2]], [ob, i64, ['-', ['val->i64', b], 2]]],
                    [
                        tailcall,
                        "rt_w1d_cmp_bytes",
                        ['+', oa, 16],
                        [load, i64, ['i64->ptr', oa], 8],
                        ['+', ob, 16],
                        [load, i64, ['i64->ptr', ob], 8]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_key_cmp_push",
                [[a, val], [b, val], [index, i64], [pending, val]],
                '->',
                [val],
                ['if', ['==', ['val->i64', a], ['val->i64', b]], [ret, pending]],
                [
                    'let*',
                    [
                        [pair, val, [call, "rt_b_cons", a, b]],
                        [entry, val, [call, "rt_b_cons", pair, ['fix-word', [shl, index, 3]]]]
                    ],
                    [tailcall, "rt_b_cons", entry, pending]
                ]
            ],
            [
                routine,
                "rt_w1d_key_cmp_map_push",
                [[maps, val], [ka, val], [kb, val], [pending, val]],
                '->',
                [val],
                ['if', ['==', ['val->i64', ka], 7], [ret, pending]],
                [
                    'let*',
                    [
                        [keys, val, [call, "rt_b_cons", ka, kb]],
                        [payload, val, [call, "rt_b_cons", maps, keys]],
                        [entry, val, [call, "rt_b_cons", payload, ['fix-word', -8]]]
                    ],
                    [tailcall, "rt_b_cons", entry, pending]
                ]
            ],
            [
                routine,
                "rt_w1d_key_cache_new",
                nil,
                '->',
                [val],
                [
                    'let*',
                    [
                        [cache, val, [call, "rt_w1d_alloc_nil_vec", 4]],
                        [table, val, [call, "rt_w1d_alloc_nil_vec", 8]],
                        [meta, i64, ['-', ['val->i64', cache], 5]]
                    ],
                    [store, i64, ['i64->ptr', meta], 24, 0],
                    [store, i64, ['i64->ptr', meta], 40, 0],
                    ['call-void', "rt_w1d_key_store", ['+', meta, 16], table],
                    ['call-void', "rt_w1d_key_cache_reindex", cache, table],
                    [ret, cache]
                ]
            ],
            [
                routine,
                "rt_w1d_key_store",
                [[addr, i64], [v, val]],
                '->',
                nil,
                [attrs, noguard],
                [store, val, ['i64->ptr', addr], 0, v],
                ['call-void', "rt_rem_slot", addr, ['val->i64', v]]
            ],
            [
                routine,
                "rt_w1d_key_bucket",
                [[table, val], [v, val]],
                '->',
                [i64],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [word, i64, [shr, ['val->i64', v], 3]],
                        [p, i64, ['-', ['val->i64', table], 5]],
                        [mask, i64, ['-', [load, i64, ['i64->ptr', p], 8], 1]],
                        [slot, i64, ['and', ['*', ['xor', word, [shr, word, 17]], -7046029254386353131], mask]]
                    ],
                    [ret, ['+', p, ['+', 16, [shl, slot, 3]]]]
                ]
            ],
            [
                routine,
                "rt_w1d_key_bucket_insert",
                [[table, val], [record, val]],
                '->',
                nil,
                [attrs, noguard],
                [
                    'let*',
                    [
                        [p, i64, ['-', ['val->i64', record], 5]],
                        [v, val, [load, val, ['i64->ptr', p], 16]],
                        [bucket, i64, [call, "rt_w1d_key_bucket", table, v]],
                        [next, val, [load, val, ['i64->ptr', bucket], 0]]
                    ],
                    ['call-void', "rt_w1d_key_store", ['+', p, 32], next],
                    ['call-void', "rt_w1d_key_store", bucket, record]
                ]
            ],
            [
                routine,
                "rt_w1d_key_cache_reindex",
                [[cache, val], [table, val]],
                '->',
                nil,
                [attrs, noguard],
                [
                    'let*',
                    [
                        [cap, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', table], 5]], 8]],
                        [p, i64, ['-', ['val->i64', cache], 5]],
                        [count, i64, [shr, [load, i64, ['i64->ptr', p], 24], 3]],
                        [cur, val, [load, val, ['i64->ptr', p], 40]]
                    ],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['+', cap, count], 6]]]
                    ],
                    [memset, ['i64->ptr', ['+', ['-', ['val->i64', table], 5], 16]], [trunc, i8, 0], [shl, cap, 3]],
                    [
                        store,
                        i64,
                        ['i64->ptr', p],
                        32,
                        [shl, ['+', ['tc-load', 'gc-major-cnt'], ['tc-load', 'gc-minor-cnt']], 3]
                    ],
                    [
                        while,
                        ['!=', ['val->i64', cur], 0],
                        ['call-void', "rt_w1d_key_bucket_insert", table, cur],
                        ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 5]], 40]]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_key_cache_sync",
                [[cache, val], [table, val]],
                '->',
                nil,
                [attrs, noguard],
                [
                    'if',
                    [
                        '!=',
                        [load, i64, ['i64->ptr', ['-', ['val->i64', cache], 5]], 32],
                        [shl, ['+', ['tc-load', 'gc-major-cnt'], ['tc-load', 'gc-minor-cnt']], 3]
                    ],
                    ['call-void', "rt_w1d_key_cache_reindex", cache, table]
                ]
            ],
            [
                routine,
                "rt_w1d_key_cache_visit",
                [[cache, val], [v, val]],
                '->',
                [val, i64],
                [
                    'let*',
                    [[table, val, [load, val, ['i64->ptr', ['-', ['val->i64', cache], 5]], 16]]],
                    ['call-void', "rt_w1d_key_cache_sync", cache, table],
                    [
                        'let*',
                        [
                            [bucket, i64, [call, "rt_w1d_key_bucket", table, v]],
                            [cur, val, [load, val, ['i64->ptr', bucket], 0]],
                            [steps, i64, 0]
                        ],
                        [
                            while,
                            ['!=', ['val->i64', cur], 0],
                            [
                                'let',
                                [[p, ptr, ['i64->ptr', ['-', ['val->i64', cur], 5]]]],
                                ['if', ['==', [load, i64, p, 16], ['val->i64', v]], [ret, cur, 0]],
                                ['set!', cur, [load, val, p, 32]]
                            ],
                            ['set!', steps, ['+', steps, 1]],
                            [
                                'if',
                                ['==', steps, 64],
                                [
                                    progn,
                                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 1]],
                                    ['set!', steps, 0]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [record, val, [call, "rt_w1d_alloc_nil_vec", 4]],
                            [count, i64, [shr, [load, i64, ['i64->ptr', ['-', ['val->i64', cache], 5]], 24], 3]],
                            [cap, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', table], 5]], 8]]
                        ],
                        [
                            'if',
                            ['and', ['==', count, cap], ['<', cap, 16777216]],
                            [
                                progn,
                                [
                                    'if',
                                    ['==', ['tc-load', sandbox], 2],
                                    ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, [shl, cap, 1], 6]]]
                                ],
                                ['set!', table, [call, "rt_w1d_alloc_nil_vec", [shl, cap, 1]]],
                                ['call-void', "rt_w1d_key_store", ['+', ['-', ['val->i64', cache], 5], 16], table],
                                ['call-void', "rt_w1d_key_cache_reindex", cache, table]
                            ],
                            ['call-void', "rt_w1d_key_cache_sync", cache, table]
                        ],
                        [
                            'let*',
                            [
                                [mp, i64, ['-', ['val->i64', cache], 5]],
                                [p, i64, ['-', ['val->i64', record], 5]],
                                [head, val, [load, val, ['i64->ptr', mp], 40]]
                            ],
                            [store, i64, ['i64->ptr', mp], 24, [shl, ['+', count, 1], 3]],
                            ['call-void', "rt_w1d_key_store", ['+', p, 16], v],
                            ['call-void', "rt_w1d_key_store", ['+', p, 40], head],
                            ['call-void', "rt_w1d_key_store", ['+', mp, 40], record],
                            ['call-void', "rt_w1d_key_bucket_insert", table, record]
                        ],
                        [ret, record, 1]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_key_prepare_push",
                [[v, val], [pending, val]],
                '->',
                [val],
                [
                    'let',
                    [[rank, i64, [call, "rt_w1d_key_rank", v]]],
                    ['if', ['or', ['<', rank, 5], ['>', rank, 7]], [ret, pending]],
                    [
                        'let',
                        [[entry, val, [call, "rt_b_cons", ['fix-word', 0], v]]],
                        [tailcall, "rt_b_cons", entry, pending]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_key_prepare",
                [[m, val], [cache, val]],
                '->',
                [val],
                [
                    'let-mv',
                    [[root, val], [fresh, i64]],
                    [call, "rt_w1d_key_cache_visit", cache, m],
                    ['if', ['==', fresh, 0], [ret, root]],
                    [
                        'let*',
                        [
                            [first, val, [call, "rt_b_cons", ['fix-word', -8], m]],
                            [pending, val, [call, "rt_b_cons", first, [nil]]]
                        ],
                        [
                            while,
                            ['!=', ['val->i64', pending], 7],
                            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 1]],
                            [
                                'let*',
                                [
                                    [entry, val, [load, val, ['i64->ptr', ['-', ['val->i64', pending], 1]], 8]],
                                    [mode, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', entry], 1]], 8]],
                                    [v, val, [load, val, ['i64->ptr', ['-', ['val->i64', entry], 1]], 16]]
                                ],
                                ['set!', pending, [load, val, ['i64->ptr', ['-', ['val->i64', pending], 1]], 16]],
                                [
                                    'if',
                                    ['<=', mode, 0],
                                    [
                                        'let',
                                        [[memo, val, root]],
                                        [
                                            'if',
                                            ['==', mode, 0],
                                            [
                                                'let-mv',
                                                [[record, val], [added, i64]],
                                                [call, "rt_w1d_key_cache_visit", cache, v],
                                                ['if', ['==', added, 0], [continue]],
                                                ['set!', memo, record]
                                            ]
                                        ],
                                        [
                                            'let',
                                            [[rank, i64, [call, "rt_w1d_key_rank", v]]],
                                            [
                                                'if',
                                                ['==', rank, 5],
                                                [
                                                    'let',
                                                    [
                                                        [a, val, [load, val, ['i64->ptr', ['-', ['val->i64', v], 1]], 8]],
                                                        [b, val, [load, val, ['i64->ptr', ['-', ['val->i64', v], 1]], 16]]
                                                    ],
                                                    ['set!', pending, [call, "rt_w1d_key_prepare_push", b, pending]],
                                                    ['set!', pending, [call, "rt_w1d_key_prepare_push", a, pending]]
                                                ],
                                                [
                                                    'if',
                                                    ['==', rank, 6],
                                                    [
                                                        'if',
                                                        ['==', ['and', [load, i64, ['i64->ptr', ['-', ['val->i64', v], 5]], 0], 248], 104],
                                                        [
                                                            'let',
                                                            [[i, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', v], 5]], 8]]],
                                                            [
                                                                while,
                                                                ['>', i, 0],
                                                                ['set!', i, ['-', i, 1]],
                                                                [
                                                                    'let',
                                                                    [[item, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', v], 5]], i, 8, 16]]],
                                                                    ['set!', pending, [call, "rt_w1d_key_prepare_push", item, pending]]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        'let*',
                                                        [
                                                            [raw, val, [call, "rt_w1d_map_keys_raw", v]],
                                                            [record, val, [call, "rt_b_cons", memo, raw]],
                                                            ['after', val, [call, "rt_b_cons", ['fix-word', 8], record]],
                                                            [cur, val, raw]
                                                        ],
                                                        ['set!', pending, [call, "rt_b_cons", 'after', pending]],
                                                        [
                                                            while,
                                                            ['!=', ['val->i64', cur], 7],
                                                            [
                                                                'let*',
                                                                [
                                                                    [k, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]],
                                                                    [value, val, [call, "rt_b_map_get_raw", v, k]]
                                                                ],
                                                                ['set!', pending, [call, "rt_w1d_key_prepare_push", value, pending]],
                                                                ['set!', pending, [call, "rt_w1d_key_prepare_push", k, pending]],
                                                                ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        'let*',
                                        [
                                            [record, val, [load, val, ['i64->ptr', ['-', ['val->i64', v], 1]], 8]],
                                            [map_val, val, [load, val, ['i64->ptr', ['-', ['val->i64', record], 5]], 16]],
                                            [raw, val, [load, val, ['i64->ptr', ['-', ['val->i64', v], 1]], 16]],
                                            [n, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', map_val], 5]], 8]],
                                            [sorted, val, [call, "rt_w1d_sort_keys", raw, n, cache]]
                                        ],
                                        ['call-void', "rt_w1d_key_store", ['+', ['-', ['val->i64', record], 5], 24], sorted]
                                    ]
                                ]
                            ]
                        ],
                        [ret, root]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_key_cmp",
                [[a, val], [b, val], [initial, val]],
                '->',
                [i64],
                [
                    'let',
                    [[left, val, a], [right, val, b], [pending, val, [nil]], [cache, val, initial]],
                    [
                        while,
                        ['==', 1, 1],
                        ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 1]],
                        [
                            'if',
                            ['!=', ['val->i64', left], ['val->i64', right]],
                            [
                                'let',
                                [[ra, i64, [call, "rt_w1d_key_rank", left]], [rb, i64, [call, "rt_w1d_key_rank", right]]],
                                ['if', ['<', ra, rb], [ret, -1]],
                                ['if', ['>', ra, rb], [ret, 1]],
                                [
                                    'if',
                                    ['==', ra, 5],
                                    [
                                        'let',
                                        [
                                            [lt, val, [load, val, ['i64->ptr', ['-', ['val->i64', left], 1]], 16]],
                                            [rt, val, [load, val, ['i64->ptr', ['-', ['val->i64', right], 1]], 16]],
                                            [lh, val, [load, val, ['i64->ptr', ['-', ['val->i64', left], 1]], 8]],
                                            [rh, val, [load, val, ['i64->ptr', ['-', ['val->i64', right], 1]], 8]]
                                        ],
                                        [
                                            'if',
                                            ['==', ['val->i64', lh], ['val->i64', rh]],
                                            [progn, ['set!', left, lt], ['set!', right, rt]],
                                            [
                                                progn,
                                                ['set!', pending, [call, "rt_w1d_key_cmp_push", lt, rt, 0, pending]],
                                                ['set!', left, lh],
                                                ['set!', right, rh]
                                            ]
                                        ],
                                        [continue]
                                    ]
                                ],
                                [
                                    'if',
                                    ['or', ['==', ra, 6], ['==', ra, 7]],
                                    [
                                        'let',
                                        [
                                            [
                                                la,
                                                i64,
                                                [
                                                    'if',
                                                    ['==', ra, 6],
                                                    [sar, ['val->i64', [call, "rt_b_vec_len", left]], 3],
                                                    [load, i64, ['i64->ptr', ['-', ['val->i64', left], 5]], 8]
                                                ]
                                            ],
                                            [
                                                lb,
                                                i64,
                                                [
                                                    'if',
                                                    ['==', ra, 6],
                                                    [sar, ['val->i64', [call, "rt_b_vec_len", right]], 3],
                                                    [load, i64, ['i64->ptr', ['-', ['val->i64', right], 5]], 8]
                                                ]
                                            ]
                                        ],
                                        ['if', ['<', la, lb], [ret, -1]],
                                        ['if', ['>', la, lb], [ret, 1]],
                                        [
                                            'if',
                                            ['>', la, 0],
                                            [
                                                'if',
                                                ['==', ra, 6],
                                                [
                                                    progn,
                                                    ['if', ['>', la, 1], ['set!', pending, [call, "rt_w1d_key_cmp_push", left, right, 1, pending]]],
                                                    ['set!', left, [call, "rt_b_vec_ref", left, ['fix-word', 0]]],
                                                    ['set!', right, [call, "rt_b_vec_ref", right, ['fix-word', 0]]],
                                                    [continue]
                                                ],
                                                [
                                                    'let',
                                                    [[ka, val, [nil]], [kb, val, [nil]]],
                                                    [
                                                        'if',
                                                        ['==', la, 1],
                                                        [
                                                            progn,
                                                            ['set!', ka, [call, "rt_w1d_map_keys_raw", left]],
                                                            ['set!', kb, [call, "rt_w1d_map_keys_raw", right]]
                                                        ],
                                                        [
                                                            progn,
                                                            ['if', ['==', ['val->i64', cache], 7], ['set!', cache, [call, "rt_w1d_key_cache_new"]]],
                                                            [
                                                                'let',
                                                                [
                                                                    [a_record, val, [call, "rt_w1d_key_prepare", left, cache]],
                                                                    [b_record, val, [call, "rt_w1d_key_prepare", right, cache]]
                                                                ],
                                                                ['set!', ka, [load, val, ['i64->ptr', ['-', ['val->i64', a_record], 5]], 24]],
                                                                ['set!', kb, [load, val, ['i64->ptr', ['-', ['val->i64', b_record], 5]], 24]]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        'let',
                                                        [[maps, val, [call, "rt_b_cons", left, right]]],
                                                        ['set!', pending, [call, "rt_w1d_key_cmp_map_push", maps, ka, kb, pending]]
                                                    ],
                                                    ['set!', left, ka],
                                                    ['set!', right, kb],
                                                    [continue]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['let', [[c, i64, [call, "rt_w1d_key_cmp_atom", left, right, ra]]], ['if', ['!=', c, 0], [ret, c]]]
                                ]
                            ]
                        ],
                        ['if', ['==', ['val->i64', pending], 7], [ret, 0]],
                        [
                            'let*',
                            [
                                [p, ptr, ['i64->ptr', ['-', ['val->i64', pending], 1]]],
                                [item, val, [load, val, p, 8]],
                                [ip, ptr, ['i64->ptr', ['-', ['val->i64', item], 1]]],
                                [pair, val, [load, val, ip, 8]],
                                [index, i64, [sar, [load, i64, ip, 16], 3]],
                                [values_ptr, ptr, ['i64->ptr', ['-', ['val->i64', pair], 1]]]
                            ],
                            ['set!', pending, [load, val, p, 16]],
                            [
                                'if',
                                ['<', index, 0],
                                [
                                    'let*',
                                    [
                                        [maps, val, [load, val, values_ptr, 8]],
                                        [keys, val, [load, val, values_ptr, 16]],
                                        [kp, ptr, ['i64->ptr', ['-', ['val->i64', keys], 1]]],
                                        [ka, val, [load, val, kp, 8]],
                                        [kb, val, [load, val, kp, 16]],
                                        [ap, ptr, ['i64->ptr', ['-', ['val->i64', ka], 1]]],
                                        [bp, ptr, ['i64->ptr', ['-', ['val->i64', kb], 1]]],
                                        [k_a, val, [load, val, ap, 8]],
                                        [k_b, val, [load, val, bp, 8]],
                                        [next_a, val, [load, val, ap, 16]],
                                        [next_b, val, [load, val, bp, 16]]
                                    ],
                                    [
                                        'set!',
                                        left,
                                        [call, "rt_b_map_get_raw", [load, val, ['i64->ptr', ['-', ['val->i64', maps], 1]], 8], k_a]
                                    ],
                                    [
                                        'set!',
                                        right,
                                        [call, "rt_b_map_get_raw", [load, val, ['i64->ptr', ['-', ['val->i64', maps], 1]], 16], k_b]
                                    ],
                                    ['set!', pending, [call, "rt_w1d_key_cmp_map_push", maps, next_a, next_b, pending]]
                                ],
                                [
                                    progn,
                                    ['set!', left, [load, val, values_ptr, 8]],
                                    ['set!', right, [load, val, values_ptr, 16]],
                                    [
                                        'if',
                                        ['>', index, 0],
                                        [
                                            'let',
                                            [
                                                [n, i64, [sar, ['val->i64', [call, "rt_b_vec_len", left]], 3]],
                                                [idx, val, ['fix-word', [shl, index, 3]]]
                                            ],
                                            [
                                                'if',
                                                ['<', ['+', index, 1], n],
                                                ['set!', pending, [call, "rt_w1d_key_cmp_push", left, right, ['+', index, 1], pending]]
                                            ],
                                            ['set!', left, [call, "rt_b_vec_ref", left, idx]],
                                            ['set!', right, [call, "rt_b_vec_ref", right, idx]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [ret, 0]
                ]
            ],
            [
                routine,
                "rt_w1d_key_cmp_atom",
                [[a, val], [b, val], [ra, i64]],
                '->',
                [i64],
                ['if', ['==', ra, 0], [tailcall, "rt_w1d_cmp_num", a, b]],
                [
                    'if',
                    ['==', ra, 1],
                    [
                        'let',
                        [
                            [fa, f64, [load, f64, ['i64->ptr', ['-', ['val->i64', a], 5]], 8]],
                            [fb, f64, [load, f64, ['i64->ptr', ['-', ['val->i64', b], 5]], 8]]
                        ],
                        [tailcall, "rt_w1d_cmp_f64", fa, fb]
                    ]
                ],
                ['if', ['==', ra, 2], [tailcall, "rt_w1d_cmp_str", a, b]],
                [
                    'if',
                    ['==', ra, 3],
                    [
                        'let',
                        [[sa, val, [call, "rt_b_symbol_to_string", a]], [sb, val, [call, "rt_b_symbol_to_string", b]]],
                        [tailcall, "rt_w1d_cmp_str", sa, sb]
                    ]
                ],
                ['if', ['==', ra, 4], [ret, 0]],
                [
                    'if',
                    ['==', ra, 8],
                    [
                        'let*',
                        [
                            [oa, ptr, ['i64->ptr', ['-', ['val->i64', a], 5]]],
                            [ob, ptr, ['i64->ptr', ['-', ['val->i64', b], 5]]],
                            [sa, val, [load, val, oa, 8]],
                            [sb, val, [load, val, ob, 8]]
                        ],
                        [
                            tailcall,
                            "rt_w1d_cmp_bytes",
                            ['+', ['-', ['val->i64', sa], 2], ['+', 16, [load, i64, oa, 16]]],
                            [load, i64, oa, 24],
                            ['+', ['-', ['val->i64', sb], 2], ['+', 16, [load, i64, ob, 16]]],
                            [load, i64, ob, 24]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', ra, 9],
                    [
                        'let*',
                        [
                            [oa, ptr, ['i64->ptr', ['-', ['val->i64', a], 5]]],
                            [ob, ptr, ['i64->ptr', ['-', ['val->i64', b], 5]]],
                            [la, i64, [load, i64, oa, 8]],
                            [lb, i64, [load, i64, ob, 8]]
                        ],
                        ['if', ['<', la, lb], [ret, -1]],
                        ['if', ['>', la, lb], [ret, 1]],
                        [
                            'let',
                            [[i, i64, 0]],
                            [
                                while,
                                ['<', i, la],
                                [
                                    'let',
                                    [[va, i64, [loadx, i64, oa, i, 8, 16]], [vb, i64, [loadx, i64, ob, i, 8, 16]]],
                                    ['if', ['<', va, vb], [ret, -1]],
                                    ['if', ['>', va, vb], [ret, 1]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ],
                        [ret, 0]
                    ]
                ],
                [
                    'if',
                    ['==', ra, 11],
                    [
                        'let*',
                        [
                            [oa, ptr, ['i64->ptr', ['-', ['val->i64', a], 5]]],
                            [ob, ptr, ['i64->ptr', ['-', ['val->i64', b], 5]]],
                            [la, i64, [load, i64, oa, 8]],
                            [lb, i64, [load, i64, ob, 8]]
                        ],
                        ['if', ['<', la, lb], [ret, -1]],
                        ['if', ['>', la, lb], [ret, 1]],
                        [
                            'let',
                            [[i, i64, 0]],
                            [
                                while,
                                ['<', i, la],
                                [
                                    'let*',
                                    [
                                        [fa, f64, [loadx, f64, oa, i, 8, 16]],
                                        [fb, f64, [loadx, f64, ob, i, 8, 16]],
                                        [cf, i64, [call, "rt_w1d_cmp_f64", fa, fb]]
                                    ],
                                    ['if', ['!=', cf, 0], [ret, cf]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ],
                        [ret, 0]
                    ]
                ],
                [
                    'if',
                    ['==', ra, 12],
                    [
                        'let*',
                        [
                            [oa, ptr, ['i64->ptr', ['-', ['val->i64', a], 5]]],
                            [ob, ptr, ['i64->ptr', ['-', ['val->i64', b], 5]]],
                            [la, i64, [load, i64, oa, 8]],
                            [lb, i64, [load, i64, ob, 8]]
                        ],
                        ['if', ['<', la, lb], [ret, -1]],
                        ['if', ['>', la, lb], [ret, 1]],
                        [
                            'let',
                            [[i, i64, 0]],
                            [
                                while,
                                ['<', i, la],
                                [
                                    'let*',
                                    [
                                        [fa, f64, ['f32->f64', [loadx, f32, oa, i, 4, 16]]],
                                        [fb, f64, ['f32->f64', [loadx, f32, ob, i, 4, 16]]],
                                        [cf, i64, [call, "rt_w1d_cmp_f64", fa, fb]]
                                    ],
                                    ['if', ['!=', cf, 0], [ret, cf]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ],
                        [ret, 0]
                    ]
                ],
                [
                    'if',
                    ['==', ra, 13],
                    [
                        'let*',
                        [
                            [oa, ptr, ['i64->ptr', ['-', ['val->i64', a], 5]]],
                            [ob, ptr, ['i64->ptr', ['-', ['val->i64', b], 5]]],
                            [la, i64, [load, i64, oa, 8]],
                            [lb, i64, [load, i64, ob, 8]]
                        ],
                        ['if', ['<', la, lb], [ret, -1]],
                        ['if', ['>', la, lb], [ret, 1]],
                        [
                            'let',
                            [[i, i64, 0]],
                            [
                                while,
                                ['<', i, la],
                                [
                                    'let',
                                    [
                                        [va, i64, [sext, i64, [loadx, i32, oa, i, 4, 16]]],
                                        [vb, i64, [sext, i64, [loadx, i32, ob, i, 4, 16]]]
                                    ],
                                    ['if', ['<', va, vb], [ret, -1]],
                                    ['if', ['>', va, vb], [ret, 1]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ],
                        [ret, 0]
                    ]
                ],
                [
                    'if',
                    ['==', ra, 14],
                    [
                        'let*',
                        [
                            [oa, ptr, ['i64->ptr', ['-', ['val->i64', a], 5]]],
                            [ob, ptr, ['i64->ptr', ['-', ['val->i64', b], 5]]],
                            [la, i64, [load, i64, oa, 8]],
                            [lb, i64, [load, i64, ob, 8]]
                        ],
                        ['if', ['<', la, lb], [ret, -1]],
                        ['if', ['>', la, lb], [ret, 1]],
                        [
                            'let',
                            [[i, i64, 0]],
                            [
                                while,
                                ['<', i, la],
                                [
                                    'let',
                                    [
                                        [va, i64, [zext, i64, [loadx, i8, oa, i, 1, 16]]],
                                        [vb, i64, [zext, i64, [loadx, i8, ob, i, 1, 16]]]
                                    ],
                                    ['if', ['<', va, vb], [ret, -1]],
                                    ['if', ['>', va, vb], [ret, 1]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ],
                        [ret, 0]
                    ]
                ],
                [
                    'let*',
                    [[sa, val, [call, "rt_b_str", a]], [sb, val, [call, "rt_b_str", b]]],
                    [tailcall, "rt_w1d_cmp_str", sa, sb]
                ]
            ],
            [
                routine,
                "rt_w1d_alloc_nil_vec",
                [[n, i64]],
                '->',
                [val],
                [
                    'let*',
                    [
                        [totb, i64, ['+', 16, ['*', n, 8]]],
                        [p, i64, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', p]],
                        [i, i64, 0]
                    ],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 104]],
                    [store, i64, pp, 8, n],
                    [while, ['<', i, n], [storex, val, pp, i, 8, 16, [nil]], ['set!', i, ['+', i, 1]]],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ],
            [
                routine,
                "rt_w1d_sort_keys",
                [[ks, val], [n, i64], [cache, val]],
                '->',
                [val],
                ['if', ['<=', n, 1], [ret, ks]],
                [
                    'let*',
                    [
                        [v0, val, [call, "rt_w1d_alloc_nil_vec", n]],
                        [v1, val, [call, "rt_w1d_alloc_nil_vec", n]],
                        [cur, val, ks],
                        [idx, i64, 0]
                    ],
                    [
                        while,
                        ['<', idx, n],
                        [
                            'let',
                            [[k, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]]],
                            [storex, val, ['i64->ptr', ['-', ['val->i64', v0], 5]], idx, 8, 16, k],
                            ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]],
                            ['set!', idx, ['+', idx, 1]]
                        ]
                    ],
                    [
                        'let',
                        [[src, val, v0], [dst, val, v1], [width, i64, 1]],
                        [
                            while,
                            ['<', width, n],
                            [
                                'let',
                                [[lo, i64, 0]],
                                [
                                    while,
                                    ['<', lo, n],
                                    [
                                        'let*',
                                        [[mid, i64, ['+', lo, width]], [hi, i64, ['+', mid, width]]],
                                        ['if', ['>', mid, n], ['set!', mid, n]],
                                        ['if', ['>', hi, n], ['set!', hi, n]],
                                        [
                                            'let',
                                            [[il, i64, lo], [ir, i64, mid], [ok, i64, lo]],
                                            [
                                                while,
                                                ['<', ok, hi],
                                                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 1]],
                                                [
                                                    'let',
                                                    [[take_left, b1, ['==', 0, 1]]],
                                                    [
                                                        'if',
                                                        ['>=', ir, hi],
                                                        ['set!', take_left, ['==', 0, 0]],
                                                        [
                                                            'if',
                                                            ['<', il, mid],
                                                            [
                                                                'let*',
                                                                [
                                                                    [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', src], 5]], il, 8, 16]],
                                                                    [er, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', src], 5]], ir, 8, 16]],
                                                                    [c, i64, [call, "rt_w1d_key_cmp", el, er, cache]]
                                                                ],
                                                                ['if', ['<=', c, 0], ['set!', take_left, ['==', 0, 0]]]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        take_left,
                                                        [
                                                            'let',
                                                            [[el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', src], 5]], il, 8, 16]]],
                                                            [storex, val, ['i64->ptr', ['-', ['val->i64', dst], 5]], ok, 8, 16, el],
                                                            ['set!', il, ['+', il, 1]]
                                                        ],
                                                        [
                                                            'let',
                                                            [[er, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', src], 5]], ir, 8, 16]]],
                                                            [storex, val, ['i64->ptr', ['-', ['val->i64', dst], 5]], ok, 8, 16, er],
                                                            ['set!', ir, ['+', ir, 1]]
                                                        ]
                                                    ],
                                                    ['set!', ok, ['+', ok, 1]]
                                                ]
                                            ]
                                        ],
                                        ['set!', lo, ['+', lo, ['*', width, 2]]]
                                    ]
                                ]
                            ],
                            ['let', [[tmp, val, src]], ['set!', src, dst], ['set!', dst, tmp]],
                            ['set!', width, ['*', width, 2]]
                        ],
                        [
                            'let',
                            [[out, val, [nil]], [j, i64, ['-', n, 1]]],
                            [
                                while,
                                ['>=', j, 0],
                                [
                                    'let',
                                    [[ek, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', src], 5]], j, 8, 16]]],
                                    ['set!', out, [call, "rt_b_cons", ek, out]],
                                    ['set!', j, ['-', j, 1]]
                                ]
                            ],
                            [ret, out]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_keys",
                [[hn, val], [acc, val]],
                '->',
                [val],
                [
                    'let*',
                    [
                        [ns, i64, [shr, ['-', [shr, [load, i64, ['i64->ptr', ['-', ['val->i64', hn], 5]], 0], 8], 16], 3]],
                        [cur, val, acc],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<', i, ns],
                        [
                            'let*',
                            [
                                [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', hn], 5]], i, 8, 16]],
                                [ew, i64, ['val->i64', el]]
                            ],
                            [
                                'if',
                                ['==', ['and', ew, 7], 1],
                                [
                                    'let',
                                    [[k, val, [load, val, ['i64->ptr', ['-', ew, 1]], 8]]],
                                    ['set!', cur, [call, "rt_b_cons", k, cur]]
                                ],
                                ['set!', cur, [call, "rt_w1d_hnode_keys", el, cur]]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, cur]
                ]
            ],
            [
                routine,
                "rt_w1d_map_keys_raw",
                [[m, val]],
                '->',
                [val],
                [
                    'let',
                    [[root, val, [load, val, ['i64->ptr', ['-', ['val->i64', m], 5]], 16]]],
                    ['if', ['==', ['val->i64', root], 7], [ret, [nil]]],
                    [tailcall, "rt_w1d_hnode_keys", root, [nil]]
                ]
            ],
            [
                routine,
                "rt_b_map_keys",
                [[m, val]],
                '->',
                [val],
                [
                    'let',
                    [[w, i64, ['val->i64', m]]],
                    ['if', ['!=', ['and', w, 7], 5], [progn, ['call-void', "rt_err_not_map"], [ret, [nil]]]],
                    [
                        'if',
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 168],
                        [progn, ['call-void', "rt_err_not_map"], [ret, [nil]]]
                    ],
                    [
                        'let*',
                        [
                            [cnt, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 8]],
                            [raw_keys, val, [call, "rt_w1d_map_keys_raw", m]]
                        ],
                        [tailcall, "rt_w1d_sort_keys", raw_keys, cnt, [nil]]
                    ]
                ]
            ],
            [
                routine,
                "rt_b_map_from_pairs",
                [[pairs, val]],
                '->',
                [val],
                [
                    'let',
                    [[cur, val, pairs], [acc, val, [call, "rt_b_make_map"]]],
                    [
                        while,
                        ['==', ['and', ['val->i64', cur], 7], 1],
                        [
                            'let*',
                            [
                                [cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 1]]],
                                [pr, val, [load, val, cp, 8]],
                                [tl, val, [load, val, cp, 16]],
                                [pw, i64, ['val->i64', pr]]
                            ],
                            ['if', ['!=', ['and', pw, 7], 1], [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]],
                            [
                                'let',
                                [
                                    [pk, val, [load, val, ['i64->ptr', ['-', pw, 1]], 8]],
                                    [pv, val, [load, val, ['i64->ptr', ['-', pw, 1]], 16]]
                                ],
                                ['set!', acc, [call, "rt_fbip_map_put", acc, pk, pv]],
                                ['set!', cur, tl]
                            ]
                        ]
                    ],
                    [ret, acc]
                ]
            ],
            [
                routine,
                "rt_w1d_hnode_merge_into",
                [[hn, val], [m, val]],
                '->',
                [val],
                [
                    'let*',
                    [
                        [ns, i64, [shr, ['-', [shr, [load, i64, ['i64->ptr', ['-', ['val->i64', hn], 5]], 0], 8], 16], 3]],
                        [acc, val, m],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<', i, ns],
                        [
                            'let*',
                            [
                                [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', hn], 5]], i, 8, 16]],
                                [ew, i64, ['val->i64', el]]
                            ],
                            [
                                'if',
                                ['==', ['and', ew, 7], 1],
                                [
                                    'let',
                                    [
                                        [pk, val, [load, val, ['i64->ptr', ['-', ew, 1]], 8]],
                                        [pv, val, [load, val, ['i64->ptr', ['-', ew, 1]], 16]]
                                    ],
                                    ['set!', acc, [call, "rt_b_map_put", acc, pk, pv]]
                                ],
                                ['set!', acc, [call, "rt_w1d_hnode_merge_into", el, acc]]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, acc]
                ]
            ],
            [
                routine,
                "rt_b_map_merge",
                [[m1, val], [m2, val]],
                '->',
                [val],
                [
                    'let',
                    [[w1, i64, ['val->i64', m1]], [w2, i64, ['val->i64', m2]]],
                    ['if', ['!=', ['and', w1, 7], 5], [progn, ['call-void', "rt_err_not_map"], [ret, [nil]]]],
                    [
                        'if',
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', w1, 5]], 0], 248], 168],
                        [progn, ['call-void', "rt_err_not_map"], [ret, [nil]]]
                    ],
                    ['if', ['!=', ['and', w2, 7], 5], [progn, ['call-void', "rt_err_not_map"], [ret, [nil]]]],
                    [
                        'if',
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', w2, 5]], 0], 248], 168],
                        [progn, ['call-void', "rt_err_not_map"], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [[r1, val, [load, val, ['i64->ptr', ['-', w1, 5]], 16]]],
                        ['if', ['==', ['val->i64', r1], 7], [ret, m2]],
                        [
                            'let',
                            [[r2, val, [load, val, ['i64->ptr', ['-', ['val->i64', m2], 5]], 16]]],
                            ['if', ['==', ['val->i64', r2], 7], [ret, m1]],
                            [tailcall, "rt_w1d_hnode_merge_into", r2, m1]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_w1d_slice_eq_range",
                [[sl, val], [b2, i64], [len2, i64]],
                '->',
                [i64],
                [attrs, noguard],
                [
                    'let',
                    [[sw, i64, ['val->i64', sl]]],
                    ['if', ['!=', ['and', sw, 7], 5], [ret, 0]],
                    [
                        'let',
                        [[sp, ptr, ['i64->ptr', ['-', sw, 5]]]],
                        ['if', ['!=', ['and', [load, i64, sp, 0], 248], 200], [ret, 0]],
                        ['if', ['!=', [load, i64, sp, 24], len2], [ret, 0]],
                        [
                            'let*',
                            [
                                [bstr, val, [load, val, sp, 8]],
                                [off, i64, [load, i64, sp, 16]],
                                [b1, i64, ['+', ['+', ['-', ['val->i64', bstr], 2], 16], off]]
                            ],
                            ['if', ['==', b1, b2], [ret, 1]],
                            [tailcall, "rt_w1d_eq_bytes_raw", b1, len2, b2, len2]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_map_get_str_range",
                [[m, val], [s, val], [i, val], [j, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let',
                    [[wi, i64, ['val->i64', i]], [wj, i64, ['val->i64', j]]],
                    ['if', ['or', ['!=', ['and', wi, 7], 0], ['!=', ['and', wj, 7], 0]], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let*',
                        [
                            [si, i64, [sar, wi, 3]],
                            [sj, i64, [sar, wj, 3]],
                            [ws, i64, ['val->i64', s]],
                            [ts, i64, ['and', ws, 7]],
                            [base, i64, 0],
                            [slen, i64, 0]
                        ],
                        [
                            'if',
                            ['==', ts, 2],
                            [
                                'let',
                                [[os, i64, ['-', ws, 2]]],
                                ['set!', slen, [load, i64, ['i64->ptr', os], 8]],
                                ['set!', base, ['+', os, 16]]
                            ],
                            [
                                'if',
                                ['and', ['==', ts, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', ws, 5]], 0], 248], 200]],
                                [
                                    'let*',
                                    [
                                        [sp, ptr, ['i64->ptr', ['-', ws, 5]]],
                                        [bstr, val, [load, val, sp, 8]],
                                        [off, i64, [load, i64, sp, 16]]
                                    ],
                                    ['set!', slen, [load, i64, sp, 24]],
                                    ['set!', base, ['+', ['+', ['-', ['val->i64', bstr], 2], 16], off]]
                                ],
                                [tailcall, "rt_w1d_err_not_str_val"]
                            ]
                        ],
                        ['if', ['or', ['<', si, 0], ['>', si, sj], ['>', sj, slen]], [tailcall, "rt_prim_oob_val"]],
                        [
                            'let',
                            [[wm, i64, ['val->i64', m]]],
                            ['if', ['!=', ['and', wm, 7], 5], [tailcall, "rt_w1d_err_not_map_val"]],
                            [
                                'if',
                                ['!=', ['and', [load, i64, ['i64->ptr', ['-', wm, 5]], 0], 248], 168],
                                [tailcall, "rt_w1d_err_not_map_val"]
                            ],
                            [
                                'let',
                                [[cur, val, [load, val, ['i64->ptr', ['-', wm, 5]], 16]]],
                                ['if', ['==', ['val->i64', cur], 7], [ret, [nil]]],
                                [
                                    'let*',
                                    [
                                        [rptr, i64, ['+', base, si]],
                                        [rlen, i64, ['-', sj, si]],
                                        [h, i64, [call, "rt_w1d_hash_bytes", rptr, rlen]]
                                    ],
                                    ['call-void', "rt_w1d_sb_fuel_chk"],
                                    [
                                        while,
                                        ['==', 1, 1],
                                        [
                                            'let*',
                                            [[cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 5]]], [bm, i64, [load, i64, cp, 8]]],
                                            [
                                                'if',
                                                ['!=', [shr, bm, 32], 0],
                                                [
                                                    'let*',
                                                    [[hdr, i64, [load, i64, cp, 0]], [ns, i64, [shr, ['-', [shr, hdr, 8], 16], 3]], [idx, i64, 0]],
                                                    [
                                                        while,
                                                        ['<', idx, ns],
                                                        [
                                                            'let*',
                                                            [
                                                                [pr, val, [loadx, val, cp, idx, 8, 16]],
                                                                [pk, val, [load, val, ['i64->ptr', ['-', ['val->i64', pr], 1]], 8]]
                                                            ],
                                                            [
                                                                'if',
                                                                ['!=', [call, "rt_w1d_slice_eq_range", pk, rptr, rlen], 0],
                                                                [ret, [load, val, ['i64->ptr', ['-', ['val->i64', pr], 1]], 16]]
                                                            ]
                                                        ],
                                                        ['set!', idx, ['+', idx, 1]]
                                                    ],
                                                    [ret, [nil]]
                                                ]
                                            ],
                                            [
                                                'let',
                                                [
                                                    [
                                                        bit,
                                                        i64,
                                                        [zext, i64, [loadx, i32, ['i64->ptr', ['val->i64', [data, "rt_d_bit32"]]], ['and', h, 31], 4, 0]]
                                                    ]
                                                ],
                                                ['if', ['==', ['and', bm, bit], 0], [ret, [nil]]],
                                                [
                                                    'let*',
                                                    [
                                                        [slot_idx, i64, [popcnt, ['and', bm, ['-', bit, 1]]]],
                                                        [el, val, [loadx, val, cp, slot_idx, 8, 16]],
                                                        [ew, i64, ['val->i64', el]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['==', ['and', ew, 7], 1],
                                                        [
                                                            'let',
                                                            [[pk, val, [load, val, ['i64->ptr', ['-', ew, 1]], 8]]],
                                                            [
                                                                'if',
                                                                ['!=', [call, "rt_w1d_slice_eq_range", pk, rptr, rlen], 0],
                                                                [ret, [load, val, ['i64->ptr', ['-', ew, 1]], 16]],
                                                                [ret, [nil]]
                                                            ]
                                                        ]
                                                    ],
                                                    ['set!', cur, el],
                                                    ['set!', h, [shr, h, 5]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [ret, [nil]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]]]
    ).

%% Returns Wave 1 Data zero-copy string slice routines (slice, ref, eq, conversions)
%% along with range-based string equality, search, and join utilities.
xa_air_rt_w1d_slice_routines() ->
    [
        [
            routine,
            "rt_slice_chk",
            [[s, val], [i, val], [j, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wi, i64, ['val->i64', i]], [wj, i64, ['val->i64', j]]],
                ['if', ['or', ['!=', ['and', wi, 7], 0], ['!=', ['and', wj, 7], 0]], [tailcall, "rt_prim_oob_val"]],
                [
                    'let*',
                    [
                        [si, i64, [sar, wi, 3]],
                        [sj, i64, [sar, wj, 3]],
                        [ws, i64, ['val->i64', s]],
                        [ts, i64, ['and', ws, 7]],
                        [slen, i64, 0]
                    ],
                    [
                        'if',
                        ['==', ts, 2],
                        ['set!', slen, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        [
                            'if',
                            ['and', ['==', ts, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', ws, 5]], 0], 248], 200]],
                            ['set!', slen, [load, i64, ['i64->ptr', ['-', ws, 5]], 24]],
                            [tailcall, "rt_w1d_err_not_str_val"]
                        ]
                    ],
                    ['if', ['or', ['<', si, 0], ['>', si, sj], ['>', sj, slen]], [tailcall, "rt_prim_oob_val"]],
                    [ret, [nil]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_slice_alloc_slow",
            [[bstr, val], [off, i64], [slen, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[p, i64, [call, "rt_alloc", 32]], [pp, ptr, ['i64->ptr', p]]],
                [store, i64, pp, 0, 8392],
                [store, val, pp, 8, bstr],
                [store, i64, pp, 16, off],
                [store, i64, pp, 24, slen],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ],
        [
            routine,
            "rt_b_slice",
            [[s, val], [start, val], ['end', val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w1, i64, ['val->i64', start]], [w2, i64, ['val->i64', 'end']]],
                ['if', ['or', ['!=', ['and', w1, 7], 0], ['!=', ['and', w2, 7], 0]], [tailcall, "rt_prim_oob_val"]],
                [
                    'let*',
                    [
                        [ws, i64, ['val->i64', s]],
                        [ts, i64, ['and', ws, 7]],
                        [bstr, val, s],
                        [off0, i64, 0],
                        [len0, i64, 0]
                    ],
                    [
                        'if',
                        ['==', ts, 2],
                        ['set!', len0, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        [
                            'if',
                            ['and', ['==', ts, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', ws, 5]], 0], 248], 200]],
                            [
                                'let',
                                [[sp, ptr, ['i64->ptr', ['-', ws, 5]]]],
                                ['set!', bstr, [load, val, sp, 8]],
                                ['set!', off0, [load, i64, sp, 16]],
                                ['set!', len0, [load, i64, sp, 24]]
                            ],
                            [tailcall, "rt_w1d_err_not_str_val"]
                        ]
                    ],
                    [
                        'let',
                        [[si, i64, [sar, w1, 3]], [ei, i64, [sar, w2, 3]]],
                        ['if', ['or', ['<', si, 0], ['>', si, ei], ['>', ei, len0]], [tailcall, "rt_prim_oob_val"]],
                        [
                            'let*',
                            [[cur, i64, ['hp-get']], [lim, i64, ['hl-get']], [nxt, i64, ['+', cur, 32]]],
                            [
                                'if',
                                ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                                [
                                    progn,
                                    ['hp-set', nxt],
                                    [
                                        'let',
                                        [[pp, ptr, ['i64->ptr', cur]]],
                                        [store, i64, pp, 0, 8392],
                                        [store, val, pp, 8, bstr],
                                        [store, i64, pp, 16, ['+', off0, si]],
                                        [store, i64, pp, 24, ['-', ei, si]],
                                        [ret, ['i64->val', ['or', cur, 5]]]
                                    ]
                                ]
                            ],
                            [tailcall, "rt_w1d_slice_alloc_slow", bstr, ['+', off0, si], ['-', ei, si]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_slicep",
            [[x, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', x]]],
                ['if', ['!=', ['and', w, 7], 5], [ret, [nil]]],
                [
                    'let',
                    [[hdr, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 0]]],
                    [ret, ['if', ['==', ['and', hdr, 248], 200], [true], [nil]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_slice_len",
            [[sl, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', sl]]],
                ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_slice_val"]],
                [
                    'let',
                    [[sp, ptr, ['i64->ptr', ['-', w, 5]]]],
                    ['if', ['!=', ['and', [load, i64, sp, 0], 248], 200], [tailcall, "rt_w1d_err_not_slice_val"]],
                    [ret, ['fix-word', [shl, [load, i64, sp, 24], 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_slice_ref",
            [[sl, val], [idx, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', sl]], [wi, i64, ['val->i64', idx]]],
                ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_slice_val"]],
                [
                    'let',
                    [[sp, ptr, ['i64->ptr', ['-', w, 5]]]],
                    ['if', ['!=', ['and', [load, i64, sp, 0], 248], 200], [tailcall, "rt_w1d_err_not_slice_val"]],
                    ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let*',
                        [[slen, i64, [load, i64, sp, 24]], [i, i64, [sar, wi, 3]]],
                        ['if', ['<', i, 0], ['set!', i, ['+', i, slen]]],
                        ['if', ['u>=', i, slen], [tailcall, "rt_prim_oob_val"]],
                        [
                            'let*',
                            [
                                [bstr, val, [load, val, sp, 8]],
                                [off, i64, [load, i64, sp, 16]],
                                [bp, ptr, ['i64->ptr', ['+', ['-', ['val->i64', bstr], 2], 16]]],
                                [b, i8, [load, i8, bp, ['+', off, i]]]
                            ],
                            [ret, ['fix-word', [shl, [zext, i64, b], 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_slice_eq",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w1d_slice_eq_full", a, b]],
                [
                    'if',
                    ['==', ['and', wa, 7], 2],
                    [
                        progn,
                        [
                            'if',
                            ['==', ['and', wb, 7], 2],
                            [
                                tailcall,
                                "rt_w1d_eq_bytes_val",
                                ['+', wa, 14],
                                [load, i64, ['i64->ptr', ['-', wa, 2]], 8],
                                ['+', wb, 14],
                                [load, i64, ['i64->ptr', ['-', wb, 2]], 8]
                            ]
                        ],
                        [
                            'if',
                            [
                                'or',
                                ['!=', ['and', wb, 7], 5],
                                ['!=', ['and', [load, i64, ['i64->ptr', ['-', wb, 5]], 0], 248], 200]
                            ],
                            [tailcall, "rt_w1d_slice_eq_full", a, b]
                        ],
                        [
                            'let',
                            [[spb, ptr, ['i64->ptr', ['-', wb, 5]]]],
                            [
                                tailcall,
                                "rt_w1d_eq_bytes_val",
                                ['+', wa, 14],
                                [load, i64, ['i64->ptr', ['-', wa, 2]], 8],
                                ['+', ['+', ['val->i64', [load, val, spb, 8]], 14], [load, i64, spb, 16]],
                                [load, i64, spb, 24]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wa, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', wa, 5]], 0], 248], 200]
                    ],
                    [tailcall, "rt_w1d_slice_eq_full", a, b]
                ],
                [
                    'let*',
                    [
                        [spa, ptr, ['i64->ptr', ['-', wa, 5]]],
                        [pa, i64, ['+', ['+', ['val->i64', [load, val, spa, 8]], 14], [load, i64, spa, 16]]],
                        [la, i64, [load, i64, spa, 24]]
                    ],
                    [
                        'if',
                        ['==', ['and', wb, 7], 2],
                        [tailcall, "rt_w1d_eq_bytes_val", pa, la, ['+', wb, 14], [load, i64, ['i64->ptr', ['-', wb, 2]], 8]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['!=', ['and', wb, 7], 5],
                            ['!=', ['and', [load, i64, ['i64->ptr', ['-', wb, 5]], 0], 248], 200]
                        ],
                        [tailcall, "rt_w1d_slice_eq_full", a, b]
                    ],
                    [
                        'let',
                        [[spb, ptr, ['i64->ptr', ['-', wb, 5]]]],
                        [
                            tailcall,
                            "rt_w1d_eq_bytes_val",
                            pa,
                            la,
                            ['+', ['+', ['val->i64', [load, val, spb, 8]], 14], [load, i64, spb, 16]],
                            [load, i64, spb, 24]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_slice_eq_full",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [wa, i64, ['val->i64', a]],
                    [wb, i64, ['val->i64', b]],
                    [ta, i64, ['and', wa, 7]],
                    [tb, i64, ['and', wb, 7]],
                    [ba, i64, 0],
                    [la, i64, 0],
                    [bb, i64, 0],
                    [lb, i64, 0]
                ],
                [
                    'if',
                    ['==', ta, 2],
                    [
                        progn,
                        ['set!', la, [load, i64, ['i64->ptr', ['-', wa, 2]], 8]],
                        ['set!', ba, ['+', ['-', wa, 2], 16]]
                    ],
                    [
                        'if',
                        ['and', ['==', ta, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', wa, 5]], 0], 248], 200]],
                        [
                            'let*',
                            [[sp, ptr, ['i64->ptr', ['-', wa, 5]]], [bs, val, [load, val, sp, 8]]],
                            ['set!', la, [load, i64, sp, 24]],
                            ['set!', ba, ['+', ['+', ['-', ['val->i64', bs], 2], 16], [load, i64, sp, 16]]]
                        ],
                        [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                    ]
                ],
                [
                    'if',
                    ['==', tb, 2],
                    [
                        progn,
                        ['set!', lb, [load, i64, ['i64->ptr', ['-', wb, 2]], 8]],
                        ['set!', bb, ['+', ['-', wb, 2], 16]]
                    ],
                    [
                        'if',
                        ['and', ['==', tb, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', wb, 5]], 0], 248], 200]],
                        [
                            'let*',
                            [[sp, ptr, ['i64->ptr', ['-', wb, 5]]], [bs, val, [load, val, sp, 8]]],
                            ['set!', lb, [load, i64, sp, 24]],
                            ['set!', bb, ['+', ['+', ['-', ['val->i64', bs], 2], 16], [load, i64, sp, 16]]]
                        ],
                        [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                    ]
                ],
                ['if', ['!=', la, lb], [ret, [nil]]],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, la, 6]]]],
                ['if', ['==', ba, bb], [ret, [true]]],
                [ret, ['if', ['!=', [call, "rt_w1d_eq_bytes_raw", ba, la, bb, lb], 0], [true], [nil]]]
            ]
        ],
        [
            routine,
            "rt_b_slice_to_string",
            [[sl, val]],
            '->',
            [val],
            [
                'let',
                [[w, i64, ['val->i64', sl]]],
                ['if', ['!=', ['and', w, 7], 5], [progn, ['call-void', "rt_err_not_slice"], [ret, [nil]]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 200],
                    [progn, ['call-void', "rt_err_not_slice"], [ret, [nil]]]
                ],
                [
                    'let',
                    [[slen, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 24]]],
                    ['if', ['<=', slen, 0], [ret, [data, "rt_d_empty"]]],
                    [
                        'if',
                        ['==', slen, 1],
                        [
                            'let*',
                            [
                                [sp, ptr, ['i64->ptr', ['-', w, 5]]],
                                [bstr, val, [load, val, sp, 8]],
                                [off, i64, [load, i64, sp, 16]],
                                [b, i64, [zext, i64, [load, i8, ['i64->ptr', ['+', ['-', ['val->i64', bstr], 2], 16]], off]]],
                                [tbl, i64, ['val->i64', [data, "rt_d_byte_strs"]]]
                            ],
                            [ret, ['i64->val', ['or', ['+', tbl, ['*', b, 24]], 2]]]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc", slen]],
                            [oo, i64, ['-', ['val->i64', out], 2]],
                            [sp, ptr, ['i64->ptr', ['-', ['val->i64', sl], 5]]],
                            [bstr, val, [load, val, sp, 8]],
                            [off, i64, [load, i64, sp, 16]],
                            [src, i64, ['+', ['+', ['-', ['val->i64', bstr], 2], 16], off]]
                        ],
                        [memcpy, ['i64->ptr', ['+', oo, 16]], ['i64->ptr', src], slen],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_slice_to_symbol_long",
            [[sl, val]],
            '->',
            [val],
            ['let', [[s, val, [call, "rt_b_slice_to_string", sl]]], [tailcall, "rt_b_string_to_symbol", s]]
        ],
        [
            routine,
            "rt_b_slice_to_symbol",
            [[sl, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', sl]]],
                ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_slice_val"]],
                [
                    'let',
                    [[sp, ptr, ['i64->ptr', ['-', w, 5]]]],
                    ['if', ['!=', ['and', [load, i64, sp, 0], 248], 200], [tailcall, "rt_w1d_err_not_slice_val"]],
                    [
                        'let',
                        [[slen, i64, [load, i64, sp, 24]]],
                        [
                            'if',
                            ['<=', slen, 512],
                            [
                                'let*',
                                [
                                    [bstr, val, [load, val, sp, 8]],
                                    [off, i64, [load, i64, sp, 16]],
                                    [src, i64, ['+', ['+', ['-', ['val->i64', bstr], 2], 16], off]]
                                ],
                                [tailcall, "rt_intern_buf_ptr", src, slen]
                            ],
                            [tailcall, "rt_w1d_slice_to_symbol_long", sl]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_str_range_eq",
            [[s, val], [i, val], [j, val], [other, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wi, i64, ['val->i64', i]], [wj, i64, ['val->i64', j]]],
                ['if', ['or', ['!=', ['and', wi, 7], 0], ['!=', ['and', wj, 7], 0]], [tailcall, "rt_prim_oob_val"]],
                [
                    'let*',
                    [
                        [si, i64, [sar, wi, 3]],
                        [sj, i64, [sar, wj, 3]],
                        [ws, i64, ['val->i64', s]],
                        [ts, i64, ['and', ws, 7]],
                        [ba, i64, 0],
                        [slen, i64, 0]
                    ],
                    [
                        'if',
                        ['==', ts, 2],
                        [
                            progn,
                            ['set!', slen, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                            ['set!', ba, ['+', ['-', ws, 2], 16]]
                        ],
                        [
                            'if',
                            ['and', ['==', ts, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', ws, 5]], 0], 248], 200]],
                            [
                                'let*',
                                [[sp, ptr, ['i64->ptr', ['-', ws, 5]]], [bstr, val, [load, val, sp, 8]]],
                                ['set!', slen, [load, i64, sp, 24]],
                                ['set!', ba, ['+', ['+', ['-', ['val->i64', bstr], 2], 16], [load, i64, sp, 16]]]
                            ],
                            [tailcall, "rt_w1d_err_not_str_val"]
                        ]
                    ],
                    ['if', ['or', ['<', si, 0], ['>', si, sj], ['>', sj, slen]], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let*',
                        [[wo, i64, ['val->i64', other]], [to, i64, ['and', wo, 7]], [bb, i64, 0], [lb, i64, 0]],
                        [
                            'if',
                            ['==', to, 2],
                            [
                                progn,
                                ['set!', lb, [load, i64, ['i64->ptr', ['-', wo, 2]], 8]],
                                ['set!', bb, ['+', ['-', wo, 2], 16]]
                            ],
                            [
                                'if',
                                ['and', ['==', to, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', wo, 5]], 0], 248], 200]],
                                [
                                    'let*',
                                    [[sp2, ptr, ['i64->ptr', ['-', wo, 5]]], [bstr2, val, [load, val, sp2, 8]]],
                                    ['set!', lb, [load, i64, sp2, 24]],
                                    ['set!', bb, ['+', ['+', ['-', ['val->i64', bstr2], 2], 16], [load, i64, sp2, 16]]]
                                ],
                                [tailcall, "rt_w1d_err_not_str_val"]
                            ]
                        ],
                        [
                            'let',
                            [[rlen, i64, ['-', sj, si]]],
                            ['if', ['!=', rlen, lb], [ret, [nil]]],
                            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, rlen, 6]]]],
                            ['if', ['==', ['+', ba, si], bb], [ret, [true]]],
                            [ret, ['if', ['!=', [call, "rt_w1d_eq_bytes_raw", ['+', ba, si], rlen, bb, lb], 0], [true], [nil]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_str_range_to_str",
            [[s, val], [i, val], [j, val]],
            '->',
            [val],
            [
                'let',
                [[wi, i64, ['val->i64', i]], [wj, i64, ['val->i64', j]]],
                [
                    'if',
                    ['or', ['!=', ['and', wi, 7], 0], ['!=', ['and', wj, 7], 0]],
                    [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [si, i64, [sar, wi, 3]],
                        [sj, i64, [sar, wj, 3]],
                        [ws, i64, ['val->i64', s]],
                        [ts, i64, ['and', ws, 7]],
                        [slen, i64, 0],
                        [is_slice, i64, 0]
                    ],
                    [
                        'if',
                        ['==', ts, 2],
                        ['set!', slen, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        [
                            'if',
                            ['and', ['==', ts, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', ws, 5]], 0], 248], 200]],
                            [progn, ['set!', slen, [load, i64, ['i64->ptr', ['-', ws, 5]], 24]], ['set!', is_slice, 1]],
                            [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                        ]
                    ],
                    [
                        'if',
                        ['or', ['<', si, 0], ['>', si, sj], ['>', sj, slen]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [[rlen, i64, ['-', sj, si]]],
                        ['if', ['==', rlen, 0], [ret, [data, "rt_d_empty"]]],
                        [
                            'let*',
                            [[out, val, [call, "rt_str_alloc", rlen]], [oo, i64, ['-', ['val->i64', out], 2]], [src, i64, 0]],
                            [
                                'if',
                                ['==', is_slice, 0],
                                ['set!', src, ['+', ['-', ['val->i64', s], 2], ['+', 16, si]]],
                                [
                                    'let*',
                                    [
                                        [sp, ptr, ['i64->ptr', ['-', ['val->i64', s], 5]]],
                                        [bstr, val, [load, val, sp, 8]],
                                        [off, i64, [load, i64, sp, 16]]
                                    ],
                                    ['set!', src, ['+', ['+', ['-', ['val->i64', bstr], 2], ['+', 16, off]], si]]
                                ]
                            ],
                            [memcpy, ['i64->ptr', ['+', oo, 16]], ['i64->ptr', src], rlen],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_str_range_to_sym_long",
            [[s, val], [i, val], [j, val]],
            '->',
            [val],
            [
                'let',
                [[tmp, val, [call, "rt_str_range_to_str", s, i, j]]],
                [tailcall, "rt_b_string_to_symbol", tmp]
            ]
        ],
        [
            routine,
            "rt_str_range_to_sym",
            [[s, val], [i, val], [j, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wi, i64, ['val->i64', i]], [wj, i64, ['val->i64', j]]],
                ['if', ['or', ['!=', ['and', wi, 7], 0], ['!=', ['and', wj, 7], 0]], [tailcall, "rt_prim_oob_val"]],
                [
                    'let*',
                    [
                        [si, i64, [sar, wi, 3]],
                        [sj, i64, [sar, wj, 3]],
                        [ws, i64, ['val->i64', s]],
                        [ts, i64, ['and', ws, 7]]
                    ],
                    [
                        'if',
                        ['==', ts, 2],
                        [
                            'let',
                            [[slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                            ['if', ['or', ['<', si, 0], ['>', si, sj], ['>', sj, slen]], [tailcall, "rt_prim_oob_val"]],
                            [
                                'let',
                                [[rlen, i64, ['-', sj, si]]],
                                [
                                    'if',
                                    ['<=', rlen, 512],
                                    [tailcall, "rt_intern_buf_ptr", ['+', ['+', ws, 14], si], rlen],
                                    [tailcall, "rt_w1d_str_range_to_sym_long", s, i, j]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['and', ['==', ts, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', ws, 5]], 0], 248], 200]],
                        [
                            'let*',
                            [[sp, ptr, ['i64->ptr', ['-', ws, 5]]], [slen, i64, [load, i64, sp, 24]]],
                            ['if', ['or', ['<', si, 0], ['>', si, sj], ['>', sj, slen]], [tailcall, "rt_prim_oob_val"]],
                            [
                                'let',
                                [[rlen, i64, ['-', sj, si]]],
                                [
                                    'if',
                                    ['<=', rlen, 512],
                                    [
                                        'let*',
                                        [[bstr, val, [load, val, sp, 8]], [off, i64, [load, i64, sp, 16]]],
                                        [
                                            tailcall,
                                            "rt_intern_buf_ptr",
                                            ['+', ['+', ['-', ['val->i64', bstr], 2], ['+', 16, off]], si],
                                            rlen
                                        ]
                                    ],
                                    [tailcall, "rt_w1d_str_range_to_sym_long", s, i, j]
                                ]
                            ]
                        ]
                    ],
                    [tailcall, "rt_w1d_err_not_str_val"]
                ]
            ]
        ],
        [
            routine,
            "rt_b_string_eq_at",
            [[s, val], [idx, val], [sub, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [wsub, i64, ['val->i64', sub]], [wi, i64, ['val->i64', idx]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', ws, 7], 2],
                        ['!=', ['and', wsub, 7], 2],
                        ['!=', ['and', wi, 7], 0],
                        ['==', ['tc-load', sandbox], 2]
                    ],
                    [tailcall, "rt_w1d_string_eq_at_full", s, idx, sub]
                ],
                [
                    'let*',
                    [
                        [i, i64, [sar, wi, 3]],
                        [slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        [n, i64, [load, i64, ['i64->ptr', ['-', wsub, 2]], 8]]
                    ],
                    ['if', ['or', ['<', i, 0], ['>', i, ['-', slen, n]]], [ret, [nil]]],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'let',
                                [[a, ptr, ['i64->ptr', ['+', ws, ['+', i, 14]]]], [b, ptr, ['i64->ptr', ['+', wsub, 14]]]],
                                [
                                    'if',
                                    ['<', n, 16],
                                    [
                                        progn,
                                        [
                                            'if',
                                            ['>=', n, 8],
                                            [
                                                progn,
                                                [
                                                    'if',
                                                    [
                                                        'and',
                                                        ['==', [load, i64, a, 0], [load, i64, b, 0]],
                                                        ['==', [load, i64, a, ['-', n, 8]], [load, i64, b, ['-', n, 8]]]
                                                    ],
                                                    [ret, [true]]
                                                ],
                                                [ret, [nil]]
                                            ]
                                        ],
                                        [
                                            'let',
                                            [[j, i64, 0]],
                                            [
                                                while,
                                                ['<', j, n],
                                                ['if', ['!=', [zext, i64, [load, i8, a, j]], [zext, i64, [load, i8, b, j]]], [ret, [nil]]],
                                                ['set!', j, ['+', j, 1]]
                                            ],
                                            [ret, [true]]
                                        ]
                                    ]
                                ],
                                [
                                    'let',
                                    [[k, i64, [shr, ['-', n, 1], 4]]],
                                    [
                                        'if',
                                        [
                                            '!=',
                                            [vmask, [veq, [vload, [vec, i8, 16], a, ['-', n, 16]], [vload, [vec, i8, 16], b, ['-', n, 16]]]],
                                            65535
                                        ],
                                        [ret, [nil]]
                                    ],
                                    [
                                        while,
                                        ['>', k, 0],
                                        [
                                            'if',
                                            ['!=', [vmask, [veq, [vload, [vec, i8, 16], a, 0], [vload, [vec, i8, 16], b, 0]]], 65535],
                                            [ret, [nil]]
                                        ],
                                        ['set!', a, ['ptr+', a, 16]],
                                        ['set!', b, ['ptr+', b, 16]],
                                        ['set!', k, ['-', k, 1]]
                                    ],
                                    [ret, [true]]
                                ]
                            ]
                        ],
                        [
                            aarch64,
                            [
                                'let',
                                [[a, ptr, ['i64->ptr', ['+', ws, ['+', i, 14]]]], [b, ptr, ['i64->ptr', ['+', wsub, 14]]]],
                                [
                                    'if',
                                    ['<', n, 16],
                                    [
                                        progn,
                                        [
                                            'if',
                                            ['>=', n, 8],
                                            [
                                                progn,
                                                [
                                                    'if',
                                                    [
                                                        'and',
                                                        ['==', [load, i64, a, 0], [load, i64, b, 0]],
                                                        ['==', [load, i64, a, ['-', n, 8]], [load, i64, b, ['-', n, 8]]]
                                                    ],
                                                    [ret, [true]]
                                                ],
                                                [ret, [nil]]
                                            ]
                                        ],
                                        [
                                            'let',
                                            [[j, i64, 0]],
                                            [
                                                while,
                                                ['<', j, n],
                                                ['if', ['!=', [zext, i64, [load, i8, a, j]], [zext, i64, [load, i8, b, j]]], [ret, [nil]]],
                                                ['set!', j, ['+', j, 1]]
                                            ],
                                            [ret, [true]]
                                        ]
                                    ]
                                ],
                                [
                                    'let',
                                    [[k, i64, [shr, ['-', n, 1], 4]]],
                                    [
                                        'if',
                                        [
                                            '==',
                                            [vred, max, [veq, [vload, [vec, i8, 16], a, ['-', n, 16]], [vload, [vec, i8, 16], b, ['-', n, 16]]]],
                                            0
                                        ],
                                        [ret, [nil]]
                                    ],
                                    [
                                        while,
                                        ['>', k, 0],
                                        [
                                            'if',
                                            ['==', [vred, max, [veq, [vload, [vec, i8, 16], a, 0], [vload, [vec, i8, 16], b, 0]]], 0],
                                            [ret, [nil]]
                                        ],
                                        ['set!', a, ['ptr+', a, 16]],
                                        ['set!', b, ['ptr+', b, 16]],
                                        ['set!', k, ['-', k, 1]]
                                    ],
                                    [ret, [true]]
                                ]
                            ]
                        ]
                    ],
                    [
                        tailcall,
                        "rt_w1d_eq_bytes_val",
                        ['+', ['+', ['-', ws, 2], 16], i],
                        n,
                        ['+', ['-', wsub, 2], 16],
                        n
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_eq_bytes_val",
            [[pa, i64], [n, i64], [pb, i64], [lb, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                impl,
                [
                    'x86-64',
                    ['if', ['!=', n, lb], [ret, [nil]]],
                    ['if', ['==', pa, pb], [ret, [true]]],
                    [
                        'if',
                        ['>=', n, 16],
                        [
                            'let',
                            [[a, ptr, ['i64->ptr', pa]], [b, ptr, ['i64->ptr', pb]], [k, i64, [shr, ['-', n, 1], 4]]],
                            [
                                'if',
                                [
                                    '!=',
                                    [vmask, [veq, [vload, [vec, i8, 16], a, ['-', n, 16]], [vload, [vec, i8, 16], b, ['-', n, 16]]]],
                                    65535
                                ],
                                [ret, [nil]]
                            ],
                            [
                                while,
                                ['>', k, 0],
                                [
                                    'if',
                                    ['!=', [vmask, [veq, [vload, [vec, i8, 16], a, 0], [vload, [vec, i8, 16], b, 0]]], 65535],
                                    [ret, [nil]]
                                ],
                                ['set!', a, ['ptr+', a, 16]],
                                ['set!', b, ['ptr+', b, 16]],
                                ['set!', k, ['-', k, 1]]
                            ],
                            [ret, [true]]
                        ]
                    ],
                    [
                        'if',
                        ['>=', n, 8],
                        [
                            progn,
                            [
                                'if',
                                [
                                    'and',
                                    ['==', [load, i64, ['i64->ptr', pa], 0], [load, i64, ['i64->ptr', pb], 0]],
                                    ['==', [load, i64, ['i64->ptr', pa], ['-', n, 8]], [load, i64, ['i64->ptr', pb], ['-', n, 8]]]
                                ],
                                [ret, [true]]
                            ],
                            [ret, [nil]]
                        ]
                    ],
                    [
                        'let',
                        [[i, i64, 0]],
                        [
                            while,
                            ['<', i, n],
                            [
                                'if',
                                ['!=', [zext, i64, [load, i8, ['i64->ptr', pa], i]], [zext, i64, [load, i8, ['i64->ptr', pb], i]]],
                                [ret, [nil]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [ret, [true]]
                    ]
                ],
                [
                    aarch64,
                    ['if', ['!=', n, lb], [ret, [nil]]],
                    ['if', ['==', pa, pb], [ret, [true]]],
                    [
                        'if',
                        ['>=', n, 16],
                        [
                            'let',
                            [[a, ptr, ['i64->ptr', pa]], [b, ptr, ['i64->ptr', pb]], [k, i64, [shr, ['-', n, 1], 4]]],
                            [
                                'if',
                                [
                                    '==',
                                    [vred, max, [veq, [vload, [vec, i8, 16], a, ['-', n, 16]], [vload, [vec, i8, 16], b, ['-', n, 16]]]],
                                    0
                                ],
                                [ret, [nil]]
                            ],
                            [
                                while,
                                ['>', k, 0],
                                [
                                    'if',
                                    ['==', [vred, max, [veq, [vload, [vec, i8, 16], a, 0], [vload, [vec, i8, 16], b, 0]]], 0],
                                    [ret, [nil]]
                                ],
                                ['set!', a, ['ptr+', a, 16]],
                                ['set!', b, ['ptr+', b, 16]],
                                ['set!', k, ['-', k, 1]]
                            ],
                            [ret, [true]]
                        ]
                    ],
                    [
                        'if',
                        ['>=', n, 8],
                        [
                            progn,
                            [
                                'if',
                                [
                                    'and',
                                    ['==', [load, i64, ['i64->ptr', pa], 0], [load, i64, ['i64->ptr', pb], 0]],
                                    ['==', [load, i64, ['i64->ptr', pa], ['-', n, 8]], [load, i64, ['i64->ptr', pb], ['-', n, 8]]]
                                ],
                                [ret, [true]]
                            ],
                            [ret, [nil]]
                        ]
                    ],
                    [
                        'let',
                        [[i, i64, 0]],
                        [
                            while,
                            ['<', i, n],
                            [
                                'if',
                                ['!=', [zext, i64, [load, i8, ['i64->ptr', pa], i]], [zext, i64, [load, i8, ['i64->ptr', pb], i]]],
                                [ret, [nil]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [ret, [true]]
                    ]
                ],
                [portable, [ret, ['if', ['!=', [call, "rt_w1d_eq_bytes_raw", pa, n, pb, lb], 0], [true], [nil]]]]
            ]
        ],
        [
            routine,
            "rt_w1d_string_eq_at_full",
            [[s, val], [idx, val], [sub, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [wsub, i64, ['val->i64', sub]], [wi, i64, ['val->i64', idx]]],
                [
                    'if',
                    ['or', ['!=', ['and', ws, 7], 2], ['!=', ['and', wsub, 7], 2]],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    'let',
                    [[ti, i64, ['and', wi, 7]]],
                    ['if', ['==', ti, 6], [ret, [nil]]],
                    ['if', ['!=', ti, 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]]
                ],
                [
                    'let*',
                    [
                        [i, i64, [sar, wi, 3]],
                        [slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        [sublen, i64, [load, i64, ['i64->ptr', ['-', wsub, 2]], 8]]
                    ],
                    ['if', ['or', ['<', i, 0], ['>', ['+', i, sublen], slen]], [ret, [nil]]],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, sublen, 6]]]
                    ],
                    [
                        ret,
                        [
                            'if',
                            [
                                '!=',
                                [
                                    call,
                                    "rt_w1d_eq_bytes_raw",
                                    ['+', ['+', ['-', ws, 2], 16], i],
                                    sublen,
                                    ['+', ['-', wsub, 2], 16],
                                    sublen
                                ],
                                0
                            ],
                            [true],
                            [nil]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_string_find",
            [[hay, val], [needle, val], [start, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wh, i64, ['val->i64', hay]], [wn, i64, ['val->i64', needle]], [ws, i64, ['val->i64', start]]],
                [
                    'if',
                    ['or', ['!=', ['and', wh, 7], 2], ['!=', ['and', wn, 7], 2]],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                ['if', ['!=', ['and', ws, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let*',
                    [
                        [hlen, i64, [load, i64, ['i64->ptr', ['-', wh, 2]], 8]],
                        [nlen, i64, [load, i64, ['i64->ptr', ['-', wn, 2]], 8]],
                        [si, i64, [sar, ws, 3]]
                    ],
                    ['if', ['<', si, 0], ['set!', si, 0]],
                    [
                        'if',
                        ['==', nlen, 0],
                        [
                            progn,
                            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 1]],
                            [ret, ['if', ['>', si, hlen], ['i64->val', -8], ['fix-word', [shl, si, 3]]]]
                        ]
                    ],
                    [
                        'let',
                        [[lim, i64, ['-', hlen, nlen]]],
                        [
                            'if',
                            ['>', si, lim],
                            [
                                progn,
                                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 1]],
                                [ret, ['i64->val', -8]]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [c0, i64, [zext, i64, [load, i8, ['i64->ptr', ['+', ['-', wn, 2], 16]], 0]]],
                                [last_idx, i64, ['-', nlen, 1]],
                                [clast, i64, [zext, i64, [load, i8, ['i64->ptr', ['+', ['-', wn, 2], 16]], last_idx]]],
                                [ones, i64, 72340172838076673],
                                [highs, i64, -9187201950435737472],
                                [pat, i64, ['*', c0, ones]],
                                [swar_lim, i64, ['-', lim, 7]],
                                [sb, i64, ['tc-load', sandbox]],
                                [pos, i64, si]
                            ],
                            [
                                'if',
                                ['==', sb, 2],
                                [
                                    progn,
                                    ['call-void', "rt_w1d_sb_charge", 1],
                                    [
                                        while,
                                        ['<=', pos, lim],
                                        [
                                            'let',
                                            [[hp1, ptr, ['i64->ptr', ['+', ['-', ['val->i64', hay], 2], 16]]]],
                                            [
                                                'if',
                                                ['!=', [zext, i64, [load, i8, hp1, pos]], c0],
                                                [
                                                    progn,
                                                    ['set!', pos, ['+', pos, 1]],
                                                    ['if', ['==', ['and', pos, 63], 0], ['call-void', "rt_w1d_sb_charge", 1]]
                                                ],
                                                [
                                                    'let',
                                                    [[k, i64, 1], [ok, i64, 1]],
                                                    [
                                                        while,
                                                        ['<', k, nlen],
                                                        ['if', ['==', ['and', k, 63], 0], ['call-void', "rt_w1d_sb_charge", 1]],
                                                        [
                                                            'let',
                                                            [
                                                                [hp2, ptr, ['i64->ptr', ['+', ['-', ['val->i64', hay], 2], 16]]],
                                                                [np2, ptr, ['i64->ptr', ['+', ['-', ['val->i64', needle], 2], 16]]]
                                                            ],
                                                            [
                                                                'if',
                                                                ['!=', [zext, i64, [load, i8, hp2, ['+', pos, k]]], [zext, i64, [load, i8, np2, k]]],
                                                                [progn, ['set!', ok, 0], [break]]
                                                            ]
                                                        ],
                                                        ['set!', k, ['+', k, 1]]
                                                    ],
                                                    ['if', ['!=', ok, 0], [ret, ['fix-word', [shl, pos, 3]]]],
                                                    ['call-void', "rt_w1d_sb_charge", 1],
                                                    ['set!', pos, ['+', pos, 1]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'let',
                                    [[hp, ptr, ['i64->ptr', ['+', ['-', wh, 2], 16]]], [np, ptr, ['i64->ptr', ['+', ['-', wn, 2], 16]]]],
                                    [
                                        while,
                                        ['<=', pos, lim],
                                        [
                                            while,
                                            ['<=', pos, swar_lim],
                                            [
                                                'let*',
                                                [
                                                    [w, i64, [load, i64, hp, pos]],
                                                    [x, i64, ['xor', w, pat]],
                                                    [hz, i64, ['and', ['and', ['-', x, ones], ['xor', x, -1]], highs]]
                                                ],
                                                [
                                                    'if',
                                                    ['==', hz, 0],
                                                    ['set!', pos, ['+', pos, 8]],
                                                    [progn, ['set!', pos, ['+', pos, [shr, [ctz, hz], 3]]], [break]]
                                                ]
                                            ]
                                        ],
                                        ['if', ['>', pos, lim], [break]],
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['==', [zext, i64, [load, i8, hp, pos]], c0],
                                                ['==', [zext, i64, [load, i8, hp, ['+', pos, last_idx]]], clast]
                                            ],
                                            [
                                                'let',
                                                [[k, i64, 1], [ok, i64, 1]],
                                                [
                                                    while,
                                                    ['<=', ['+', k, 8], last_idx],
                                                    [
                                                        'if',
                                                        ['!=', [load, i64, hp, ['+', pos, k]], [load, i64, np, k]],
                                                        [progn, ['set!', ok, 0], [break]]
                                                    ],
                                                    ['set!', k, ['+', k, 8]]
                                                ],
                                                [
                                                    'if',
                                                    ['!=', ok, 0],
                                                    [
                                                        while,
                                                        ['<', k, last_idx],
                                                        [
                                                            'if',
                                                            ['!=', [zext, i64, [load, i8, hp, ['+', pos, k]]], [zext, i64, [load, i8, np, k]]],
                                                            [progn, ['set!', ok, 0], [break]]
                                                        ],
                                                        ['set!', k, ['+', k, 1]]
                                                    ]
                                                ],
                                                ['if', ['!=', ok, 0], [ret, ['fix-word', [shl, pos, 3]]]]
                                            ]
                                        ],
                                        ['set!', pos, ['+', pos, 1]]
                                    ]
                                ]
                            ],
                            [ret, ['i64->val', -8]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Typed Alien-S raw byte-scan leaf (`rt_w1d_find_byte_raw`, flattened slice + start + target -> i64, noguard).
%% Scans from `max(0, start)` 8 bytes at a time (SWAR zero-byte test of `word xor target*0x01..01`: borrows
%% only mark lanes above a match, so the lowest marked lane is the first match), then byte by byte; a target
%% outside 0..255 can never match a byte, so it returns -1 at once. All reads are checked and proven in bounds.
xa_air_rt_w1d_find_byte_raw_routine() ->
    xa_air_rt_s_expand(
        [
            def,
            rt_w1d_find_byte_raw,
            [[bytes, [slice, u8]], [start, i64], [target, i64]],
            '->',
            i64,
            [
                'let*',
                [[n, i64, [len, bytes]], [i, i64, ['if', ['<', start, 0], 0, start]]],
                ['if', ['u>', target, 255], [return, -1]],
                [
                    'if',
                    ['>=', n, 8],
                    [
                        'let*',
                        [
                            [last, i64, ['-', n, 8]],
                            [ones, i64, 72340172838076673],
                            [highs, i64, -9187201950435737472],
                            [pat, i64, ['*', target, ones]]
                        ],
                        [
                            while,
                            ['<=', i, last],
                            [
                                'let*',
                                [
                                    [x, i64, ['bit-xor', ['load-u64', bytes, i], pat]],
                                    [hit, i64, ['bit-and', ['bit-and', ['-', x, ones], ['bit-xor', x, -1]], highs]]
                                ],
                                ['if', ['!=', hit, 0], [return, ['+', i, [shr, [ctz, hit], 3]]]]
                            ],
                            ['set!', i, ['+', i, 8]]
                        ]
                    ]
                ],
                [while, ['<', i, n], ['if', ['=', [at, bytes, i], target], [return, i]], ['set!', i, ['+', i, 1]]],
                [return, -1]
            ]
        ]
    ).

%% Returns Wave 1 Data packed typed vector routines (i64, f64, f32, i32, u8),
%% FBIP in-place mutators, and chunked arithmetic/reduction/dot/axpy kernels.
xa_air_rt_w1d_pvec_routines() ->
    [xa_air_rt_w1d_find_byte_raw_routine() | [
    [
        routine,
        "rt_b_i64_vecp",
        [[x, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', x]]],
            ['if', ['!=', ['and', w, 7], 5], [ret, [nil]]],
            [ret, ['if', ['==', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 136], [true], [nil]]]
        ]
    ],
    [
        routine,
        "rt_b_i64_vec_len",
        [[v, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_i64v_val", w]],
            [
                'let',
                [[vp, ptr, ['i64->ptr', ['-', w, 5]]]],
                ['if', ['!=', ['and', [load, i64, vp, 0], 248], 136], [tailcall, "rt_w1d_err_not_i64v_val", w]],
                [ret, ['fix-word', [shl, [load, i64, vp, 8], 3]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_i64_vec_make",
        [[n_v, val], [init, val]],
        '->',
        [val],
        [
            'let',
            [[wn, i64, ['val->i64', n_v]]],
            ['if', ['!=', ['and', wn, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
            [
                'let',
                [[n, i64, [sar, wn, 3]]],
                [
                    'if',
                    ['or', ['<', n, 0], ['>', n, 33554432]],
                    [progn, ['call-void', "rt_err_vsz", 33554432], [ret, [nil]]]
                ],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', [shr, n, 6], 1]]],
                [
                    'let*',
                    [
                        [iv, i64, [call, "rt_w1d_val_to_i64", init]],
                        [totb, i64, ['+', 16, ['*', n, 8]]],
                        [p, i64, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', p]],
                        [i, i64, 0]
                    ],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 136]],
                    [store, i64, pp, 8, n],
                    [while, ['<', i, n], [storex, i64, pp, i, 8, 16, iv], ['set!', i, ['+', i, 1]]],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_i64_vec_from_list",
        [[lst, val]],
        '->',
        [val],
        [
            'let',
            [[cur, val, lst], [n, i64, 0]],
            [
                while,
                ['==', ['and', ['val->i64', cur], 7], 1],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 1]],
                ['set!', n, ['+', n, 1]],
                ['if', ['>', n, 33554432], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
            ],
            ['if', ['!=', ['val->i64', cur], 7], [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]],
            [
                'let*',
                [
                    [totb, i64, ['+', 16, ['*', n, 8]]],
                    [p, i64, [call, "rt_alloc", totb]],
                    [pp, ptr, ['i64->ptr', p]],
                    [c2, val, lst],
                    [i, i64, 0]
                ],
                [store, i64, pp, 0, ['or', [shl, totb, 8], 136]],
                [store, i64, pp, 8, n],
                [
                    while,
                    ['<', i, n],
                    [
                        'let*',
                        [
                            [cp, ptr, ['i64->ptr', ['-', ['val->i64', c2], 1]]],
                            [el, val, [load, val, cp, 8]],
                            [tl, val, [load, val, cp, 16]],
                            [ev, i64, [call, "rt_w1d_val_to_i64", el]]
                        ],
                        [storex, i64, ['i64->ptr', p], i, 8, 16, ev],
                        ['set!', c2, tl],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_i64_vec_ref",
        [[v, val], [idx, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_i64v_val", w]],
            [
                'let',
                [[ov, ptr, ['i64->ptr', ['-', w, 5]]]],
                ['if', ['!=', ['and', [load, i64, ov, 0], 248], 136], [tailcall, "rt_w1d_err_not_i64v_val", w]],
                [
                    'let',
                    [[wi, i64, ['val->i64', idx]]],
                    ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let',
                        [[n, i64, [load, i64, ov, 8]], [i, i64, [sar, wi, 3]]],
                        ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                        ['if', ['u>=', i, n], [tailcall, "rt_prim_oob_val"]],
                        [tailcall, "rt_w1d_i64_to_val", [loadx, i64, ov, i, 8, 16]]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_i64_vec_set_slow",
        [[v, val], [i, i64], [val_v, val]],
        '->',
        [val],
        [
            'let*',
            [
                [n, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', v], 5]], 8]],
                [nv, i64, [call, "rt_w1d_val_to_i64", val_v]]
            ],
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', [shr, n, 6], 1]]],
            [
                'let*',
                [
                    [totb, i64, ['+', 16, [shl, n, 3]]],
                    [p, i64, [call, "rt_alloc", totb]],
                    [ov, i64, ['-', ['val->i64', v], 5]]
                ],
                [memcpy, ['i64->ptr', p], ['i64->ptr', ov], totb],
                [storex, i64, ['i64->ptr', p], i, 8, 16, nv],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_i64_vec_set",
        [[v, val], [idx, val], [val_v, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_i64v_val", w]],
            [
                'let',
                [[ov, i64, ['-', w, 5]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ov], 0], 248], 136],
                    [tailcall, "rt_w1d_err_not_i64v_val", w]
                ],
                [
                    'let',
                    [[wi, i64, ['val->i64', idx]]],
                    ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let',
                        [[n, i64, [load, i64, ['i64->ptr', ov], 8]], [i, i64, [sar, wi, 3]]],
                        ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                        ['if', ['u>=', i, n], [tailcall, "rt_prim_oob_val"]],
                        [
                            'let',
                            [[wv, i64, ['val->i64', val_v]]],
                            [
                                'if',
                                ['and', ['==', ['and', wv, 7], 0], ['!=', ['tc-load', sandbox], 2]],
                                [
                                    'let*',
                                    [
                                        [totb, i64, ['+', 16, [shl, n, 3]]],
                                        [cur, i64, ['hp-get']],
                                        [lim, i64, ['hl-get']],
                                        [nxt, i64, ['+', cur, totb]]
                                    ],
                                    [
                                        'if',
                                        ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                                        [
                                            progn,
                                            ['hp-set', nxt],
                                            [memcpy, ['i64->ptr', cur], ['i64->ptr', ov], totb],
                                            [storex, i64, ['i64->ptr', cur], i, 8, 16, [sar, wv, 3]],
                                            [ret, ['i64->val', ['or', cur, 5]]]
                                        ]
                                    ]
                                ]
                            ],
                            [tailcall, "rt_w1d_i64_vec_set_slow", v, i, val_v]
                        ]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_fbip_i64_vec_set_slow",
        [[v, val], [i, i64], [val_v, val]],
        '->',
        [val],
        [
            'let',
            [[nv, i64, [call, "rt_w1d_val_to_i64", val_v]]],
            [storex, i64, ['i64->ptr', ['-', ['val->i64', v], 5]], i, 8, 16, nv],
            [ret, v]
        ]
    ],
    [
        routine,
        "rt_fbip_i64_vec_set",
        [[v, val], [idx, val], [val_v, val]],
        '->',
        [val],
        [attrs, noguard],
        ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_b_i64_vec_set", v, idx, val_v]],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_i64v_val", w]],
            [
                'let',
                [[ov, i64, ['-', w, 5]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ov], 0], 248], 136],
                    [tailcall, "rt_w1d_err_not_i64v_val", w]
                ],
                [
                    'let*',
                    [
                        [ns, i64, ['tc-load', 'nursery-start']],
                        [ab, i64, ['tc-load', 'arena-base']],
                        [ne, i64, ['tc-load', 'nursery-end']],
                        [lo, i64, [select, ['u<', ns, ab], ab, ns]]
                    ],
                    ['if', ['or', ['u<', ov, lo], ['u>=', ov, ne]], [tailcall, "rt_b_i64_vec_set", v, idx, val_v]],
                    [
                        'let',
                        [[wi, i64, ['val->i64', idx]]],
                        ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                        [
                            'let',
                            [[n, i64, [load, i64, ['i64->ptr', ov], 8]], [i, i64, [sar, wi, 3]]],
                            ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                            ['if', ['u>=', i, n], [tailcall, "rt_prim_oob_val"]],
                            [
                                'let',
                                [[wv, i64, ['val->i64', val_v]]],
                                [
                                    'if',
                                    ['==', ['and', wv, 7], 0],
                                    [progn, [storex, i64, ['i64->ptr', ov], i, 8, 16, [sar, wv, 3]], [ret, v]]
                                ],
                                [tailcall, "rt_w1d_fbip_i64_vec_set_slow", v, i, val_v]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_i64_sum_lanes",
        [[p, i64], [n, i64], [out, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [[c, ptr, ['i64->ptr', p]], [k, i64, [shr, n, 2]], [sh, i64, 0], [sl, i64, 0]],
            [
                while,
                ['>', k, 0],
                [
                    'let',
                    [
                        [x0, i64, [load, i64, c, 0]],
                        [x1, i64, [load, i64, c, 8]],
                        [x2, i64, [load, i64, c, 16]],
                        [x3, i64, [load, i64, c, 24]]
                    ],
                    [
                        'set!',
                        sh,
                        ['+', sh, ['+', ['+', [sar, x0, 32], [sar, x1, 32]], ['+', [sar, x2, 32], [sar, x3, 32]]]]
                    ],
                    [
                        'set!',
                        sl,
                        [
                            '+',
                            sl,
                            [
                                '+',
                                ['+', ['and', x0, 4294967295], ['and', x1, 4294967295]],
                                ['+', ['and', x2, 4294967295], ['and', x3, 4294967295]]
                            ]
                        ]
                    ]
                ],
                ['set!', c, ['ptr+', c, 32]],
                ['set!', k, ['-', k, 1]]
            ],
            ['set!', k, ['and', n, 3]],
            [
                while,
                ['>', k, 0],
                [
                    'let',
                    [[x, i64, [load, i64, c, 0]]],
                    ['set!', sh, ['+', sh, [sar, x, 32]]],
                    ['set!', sl, ['+', sl, ['and', x, 4294967295]]]
                ],
                ['set!', c, ['ptr+', c, 8]],
                ['set!', k, ['-', k, 1]]
            ],
            [store, i64, ['i64->ptr', out], 0, sh],
            [store, i64, ['i64->ptr', out], 8, sl],
            [ret]
        ]
    ],
    [
        routine,
        "rt_b_i64_vec_sum",
        [[v, val]],
        '->',
        [val],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [progn, ['call-void', "rt_err_not_i64v", w], [ret, [nil]]]],
            [
                'let',
                [[ov, i64, ['-', w, 5]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ov], 0], 248], 136],
                    [progn, ['call-void', "rt_err_not_i64v", w], [ret, [nil]]]
                ],
                [
                    'let',
                    [[n, i64, [load, i64, ['i64->ptr', ov], 8]]],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', n, 1]]],
                    [
                        'let',
                        [[hs, ptr, [alloca, 16]]],
                        ['call-void', "rt_w1d_i64_sum_lanes", ['+', ['val->i64', v], 11], n, ['ptr->i64', hs]],
                        [
                            'let*',
                            [
                                [sh, i64, [load, i64, hs, 0]],
                                [sl, i64, [load, i64, hs, 8]],
                                [lo, i64, ['+', [shl, sh, 32], sl]],
                                [hi, i64, ['+', [sar, sh, 32], ['if', ['u<', lo, sl], 1, 0]]]
                            ],
                            [tailcall, "rt_w1d_i128_to_val", lo, hi]
                        ]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f64_vecp",
        [[x, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', x]]],
            ['if', ['!=', ['and', w, 7], 5], [ret, [nil]]],
            [ret, ['if', ['==', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 56], [true], [nil]]]
        ]
    ],
    [
        routine,
        "rt_b_f64_vec_len",
        [[v, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_f64v_val", w]],
            [
                'let',
                [[vp, ptr, ['i64->ptr', ['-', w, 5]]]],
                ['if', ['!=', ['and', [load, i64, vp, 0], 248], 56], [tailcall, "rt_w1d_err_not_f64v_val", w]],
                [ret, ['fix-word', [shl, [load, i64, vp, 8], 3]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f64_vec_from_list",
        [[lst, val]],
        '->',
        [val],
        [
            'let',
            [[cur, val, lst], [n, i64, 0]],
            [
                while,
                ['==', ['and', ['val->i64', cur], 7], 1],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 1]],
                ['set!', n, ['+', n, 1]],
                ['if', ['>', n, 33554432], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
            ],
            ['if', ['!=', ['val->i64', cur], 7], [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]],
            [
                'let*',
                [
                    [totb, i64, ['+', 16, ['*', n, 8]]],
                    [p, i64, [call, "rt_alloc", totb]],
                    [pp, ptr, ['i64->ptr', p]],
                    [c2, val, lst],
                    [i, i64, 0]
                ],
                [store, i64, pp, 0, ['or', [shl, totb, 8], 56]],
                [store, i64, pp, 8, n],
                [
                    while,
                    ['<', i, n],
                    [
                        'let*',
                        [
                            [cp, ptr, ['i64->ptr', ['-', ['val->i64', c2], 1]]],
                            [el, val, [load, val, cp, 8]],
                            [tl, val, [load, val, cp, 16]],
                            [fv, f64, [call, "rt_w1d_val_to_f64", el]]
                        ],
                        [storex, f64, ['i64->ptr', p], i, 8, 16, fv],
                        ['set!', c2, tl],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f64_vec_ref",
        [[v, val], [idx, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_f64v_val", w]],
            [
                'let',
                [[ov, ptr, ['i64->ptr', ['-', w, 5]]]],
                ['if', ['!=', ['and', [load, i64, ov, 0], 248], 56], [tailcall, "rt_w1d_err_not_f64v_val", w]],
                [
                    'let',
                    [[wi, i64, ['val->i64', idx]]],
                    ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let',
                        [[n, i64, [load, i64, ov, 8]], [i, i64, [sar, wi, 3]]],
                        ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                        ['if', ['u>=', i, n], [tailcall, "rt_prim_oob_val"]],
                        [tailcall, "rt_f64_box", [loadx, f64, ov, i, 8, 16]]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_f64_vec_set_slow",
        [[v, val], [i, i64], [val_v, val]],
        '->',
        [val],
        [
            'let*',
            [
                [n, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', v], 5]], 8]],
                [fv, f64, [call, "rt_w1d_val_to_f64", val_v]]
            ],
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', [shr, n, 6], 1]]],
            [
                'let*',
                [
                    [totb, i64, ['+', 16, [shl, n, 3]]],
                    [p, i64, [call, "rt_alloc", totb]],
                    [ov, i64, ['-', ['val->i64', v], 5]]
                ],
                [memcpy, ['i64->ptr', p], ['i64->ptr', ov], totb],
                [storex, f64, ['i64->ptr', p], i, 8, 16, fv],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f64_vec_set",
        [[v, val], [idx, val], [val_v, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_f64v_val", w]],
            [
                'let',
                [[ov, i64, ['-', w, 5]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ov], 0], 248], 56],
                    [tailcall, "rt_w1d_err_not_f64v_val", w]
                ],
                [
                    'let',
                    [[wi, i64, ['val->i64', idx]]],
                    ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let',
                        [[n, i64, [load, i64, ['i64->ptr', ov], 8]], [i, i64, [sar, wi, 3]]],
                        ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                        ['if', ['u>=', i, n], [tailcall, "rt_prim_oob_val"]],
                        [
                            'if',
                            ['!=', ['tc-load', sandbox], 2],
                            [
                                'let*',
                                [[wv, i64, ['val->i64', val_v]], [tg, i64, ['and', wv, 7]]],
                                [
                                    'if',
                                    [
                                        'or',
                                        ['==', tg, 0],
                                        ['and', ['==', tg, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', wv, 5]], 0], 248], 216]]
                                    ],
                                    [
                                        'let*',
                                        [
                                            [
                                                fv,
                                                f64,
                                                ['if', ['==', tg, 0], ['i64->f64', [sar, wv, 3]], [load, f64, ['i64->ptr', ['-', wv, 5]], 8]]
                                            ],
                                            [totb, i64, ['+', 16, [shl, n, 3]]],
                                            [cur, i64, ['hp-get']],
                                            [lim, i64, ['hl-get']],
                                            [nxt, i64, ['+', cur, totb]]
                                        ],
                                        [
                                            'if',
                                            ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                                            [
                                                progn,
                                                ['hp-set', nxt],
                                                [memcpy, ['i64->ptr', cur], ['i64->ptr', ov], totb],
                                                [storex, f64, ['i64->ptr', cur], i, 8, 16, fv],
                                                [ret, ['i64->val', ['or', cur, 5]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [tailcall, "rt_w1d_f64_vec_set_slow", v, i, val_v]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_fbip_f64_vec_set_slow",
        [[v, val], [i, i64], [val_v, val]],
        '->',
        [val],
        [
            'let',
            [[fv, f64, [call, "rt_w1d_val_to_f64", val_v]]],
            [storex, f64, ['i64->ptr', ['-', ['val->i64', v], 5]], i, 8, 16, fv],
            [ret, v]
        ]
    ],
    [
        routine,
        "rt_fbip_f64_vec_set",
        [[v, val], [idx, val], [val_v, val]],
        '->',
        [val],
        [attrs, noguard],
        ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_b_f64_vec_set", v, idx, val_v]],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_f64v_val", w]],
            [
                'let',
                [[ov, i64, ['-', w, 5]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ov], 0], 248], 56],
                    [tailcall, "rt_w1d_err_not_f64v_val", w]
                ],
                [
                    'let*',
                    [
                        [ns, i64, ['tc-load', 'nursery-start']],
                        [ab, i64, ['tc-load', 'arena-base']],
                        [ne, i64, ['tc-load', 'nursery-end']],
                        [lo, i64, [select, ['u<', ns, ab], ab, ns]]
                    ],
                    ['if', ['or', ['u<', ov, lo], ['u>=', ov, ne]], [tailcall, "rt_b_f64_vec_set", v, idx, val_v]],
                    [
                        'let',
                        [[wi, i64, ['val->i64', idx]]],
                        ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                        [
                            'let',
                            [[n, i64, [load, i64, ['i64->ptr', ov], 8]], [i, i64, [sar, wi, 3]]],
                            ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                            ['if', ['u>=', i, n], [tailcall, "rt_prim_oob_val"]],
                            [
                                'let*',
                                [[wv, i64, ['val->i64', val_v]], [tg, i64, ['and', wv, 7]]],
                                [
                                    'if',
                                    ['and', ['==', tg, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', wv, 5]], 0], 248], 216]],
                                    [
                                        progn,
                                        [storex, f64, ['i64->ptr', ov], i, 8, 16, [load, f64, ['i64->ptr', ['-', wv, 5]], 8]],
                                        [ret, v]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', tg, 0],
                                    [progn, [storex, f64, ['i64->ptr', ov], i, 8, 16, ['i64->f64', [sar, wv, 3]]], [ret, v]]
                                ],
                                [tailcall, "rt_w1d_fbip_f64_vec_set_slow", v, i, val_v]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_f64_sum_chunk",
        [[v, val], [start, i64], [m, i64], [has_avx, i64]],
        '->',
        [f64],
        [attrs, noguard],
        [
            impl,
            [
                'x86-64',
                [
                    'let',
                    [[cur, ptr, ['i64->ptr', ['+', ['+', ['-', ['val->i64', v], 5], 16], [shl, start, 3]]]]],
                    ['if', ['or', ['==', has_avx, 0], ['<', m, 4]], [tailcall, "rt_w1x_f64_sum_sse", cur, m]],
                    [tailcall, "rt_w1x_f64_sum_avx", cur, m]
                ]
            ],
            [
                aarch64,
                [
                    'let',
                    [[cur, ptr, ['i64->ptr', ['+', ['+', ['-', ['val->i64', v], 5], 16], [shl, start, 3]]]]],
                    ['if', ['or', ['==', has_avx, 0], ['<', m, 4]], [tailcall, "rt_w1x_f64_sum_sse", cur, m]],
                    [tailcall, "rt_w1x_f64_sum_avx", cur, m]
                ]
            ],
            [
                portable,
                [
                    'let',
                    [
                        [cur, ptr, ['i64->ptr', ['+', ['+', ['-', ['val->i64', v], 5], 16], [shl, start, 3]]]],
                        [k, i64, 0],
                        [res, f64, [f, 0.0]]
                    ],
                    [
                        'if',
                        ['and', ['!=', has_avx, 0], ['>=', m, 4]],
                        [
                            'let',
                            [
                                [y00, f64, [f, 0.0]],
                                [y01, f64, [f, 0.0]],
                                [y02, f64, [f, 0.0]],
                                [y03, f64, [f, 0.0]],
                                [y10, f64, [f, 0.0]],
                                [y11, f64, [f, 0.0]],
                                [y12, f64, [f, 0.0]],
                                [y13, f64, [f, 0.0]],
                                [y20, f64, [f, 0.0]],
                                [y21, f64, [f, 0.0]],
                                [y22, f64, [f, 0.0]],
                                [y23, f64, [f, 0.0]],
                                [y30, f64, [f, 0.0]],
                                [y31, f64, [f, 0.0]],
                                [y32, f64, [f, 0.0]],
                                [y33, f64, [f, 0.0]],
                                [lim16, i64, ['and', m, -16]]
                            ],
                            [
                                while,
                                ['<', k, lim16],
                                ['set!', y00, [fadd, y00, [load, f64, cur, 0]]],
                                ['set!', y01, [fadd, y01, [load, f64, cur, 8]]],
                                ['set!', y02, [fadd, y02, [load, f64, cur, 16]]],
                                ['set!', y03, [fadd, y03, [load, f64, cur, 24]]],
                                ['set!', y10, [fadd, y10, [load, f64, cur, 32]]],
                                ['set!', y11, [fadd, y11, [load, f64, cur, 40]]],
                                ['set!', y12, [fadd, y12, [load, f64, cur, 48]]],
                                ['set!', y13, [fadd, y13, [load, f64, cur, 56]]],
                                ['set!', y20, [fadd, y20, [load, f64, cur, 64]]],
                                ['set!', y21, [fadd, y21, [load, f64, cur, 72]]],
                                ['set!', y22, [fadd, y22, [load, f64, cur, 80]]],
                                ['set!', y23, [fadd, y23, [load, f64, cur, 88]]],
                                ['set!', y30, [fadd, y30, [load, f64, cur, 96]]],
                                ['set!', y31, [fadd, y31, [load, f64, cur, 104]]],
                                ['set!', y32, [fadd, y32, [load, f64, cur, 112]]],
                                ['set!', y33, [fadd, y33, [load, f64, cur, 120]]],
                                ['set!', cur, ['ptr+', cur, 128]],
                                ['set!', k, ['+', k, 16]]
                            ],
                            ['set!', y00, [fadd, y00, y10]],
                            ['set!', y01, [fadd, y01, y11]],
                            ['set!', y02, [fadd, y02, y12]],
                            ['set!', y03, [fadd, y03, y13]],
                            ['set!', y20, [fadd, y20, y30]],
                            ['set!', y21, [fadd, y21, y31]],
                            ['set!', y22, [fadd, y22, y32]],
                            ['set!', y23, [fadd, y23, y33]],
                            ['set!', y00, [fadd, y00, y20]],
                            ['set!', y01, [fadd, y01, y21]],
                            ['set!', y02, [fadd, y02, y22]],
                            ['set!', y03, [fadd, y03, y23]],
                            [
                                while,
                                ['<=', ['+', k, 4], m],
                                ['set!', y00, [fadd, y00, [load, f64, cur, 0]]],
                                ['set!', y01, [fadd, y01, [load, f64, cur, 8]]],
                                ['set!', y02, [fadd, y02, [load, f64, cur, 16]]],
                                ['set!', y03, [fadd, y03, [load, f64, cur, 24]]],
                                ['set!', cur, ['ptr+', cur, 32]],
                                ['set!', k, ['+', k, 4]]
                            ],
                            [
                                'let',
                                [[x0, f64, [fadd, y00, y02]], [x1, f64, [fadd, y01, y03]]],
                                [
                                    while,
                                    ['<=', ['+', k, 2], m],
                                    ['set!', x0, [fadd, x0, [load, f64, cur, 0]]],
                                    ['set!', x1, [fadd, x1, [load, f64, cur, 8]]],
                                    ['set!', cur, ['ptr+', cur, 16]],
                                    ['set!', k, ['+', k, 2]]
                                ],
                                ['set!', res, [fadd, x0, x1]],
                                ['if', ['<', k, m], ['set!', res, [fadd, res, [load, f64, cur, 0]]]]
                            ]
                        ],
                        [
                            'let',
                            [
                                [x00, f64, [f, 0.0]],
                                [x01, f64, [f, 0.0]],
                                [x10, f64, [f, 0.0]],
                                [x11, f64, [f, 0.0]],
                                [x20, f64, [f, 0.0]],
                                [x21, f64, [f, 0.0]],
                                [x30, f64, [f, 0.0]],
                                [x31, f64, [f, 0.0]],
                                [lim8, i64, ['and', m, -8]]
                            ],
                            [
                                while,
                                ['<', k, lim8],
                                ['set!', x00, [fadd, x00, [load, f64, cur, 0]]],
                                ['set!', x01, [fadd, x01, [load, f64, cur, 8]]],
                                ['set!', x10, [fadd, x10, [load, f64, cur, 16]]],
                                ['set!', x11, [fadd, x11, [load, f64, cur, 24]]],
                                ['set!', x20, [fadd, x20, [load, f64, cur, 32]]],
                                ['set!', x21, [fadd, x21, [load, f64, cur, 40]]],
                                ['set!', x30, [fadd, x30, [load, f64, cur, 48]]],
                                ['set!', x31, [fadd, x31, [load, f64, cur, 56]]],
                                ['set!', cur, ['ptr+', cur, 64]],
                                ['set!', k, ['+', k, 8]]
                            ],
                            ['set!', x00, [fadd, x00, x10]],
                            ['set!', x01, [fadd, x01, x11]],
                            ['set!', x20, [fadd, x20, x30]],
                            ['set!', x21, [fadd, x21, x31]],
                            ['set!', x00, [fadd, x00, x20]],
                            ['set!', x01, [fadd, x01, x21]],
                            [
                                while,
                                ['<=', ['+', k, 2], m],
                                ['set!', x00, [fadd, x00, [load, f64, cur, 0]]],
                                ['set!', x01, [fadd, x01, [load, f64, cur, 8]]],
                                ['set!', cur, ['ptr+', cur, 16]],
                                ['set!', k, ['+', k, 2]]
                            ],
                            ['set!', res, [fadd, x00, x01]],
                            ['if', ['<', k, m], ['set!', res, [fadd, res, [load, f64, cur, 0]]]]
                        ]
                    ],
                    [ret, res]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_f64_dot_chunk",
        [[a, val], [b, val], [start, i64], [m, i64], [has_avx, i64]],
        '->',
        [f64],
        [attrs, noguard],
        [
            impl,
            [
                'x86-64',
                [
                    'let',
                    [
                        [ca, ptr, ['i64->ptr', ['+', ['+', ['-', ['val->i64', a], 5], 16], [shl, start, 3]]]],
                        [cb, ptr, ['i64->ptr', ['+', ['+', ['-', ['val->i64', b], 5], 16], [shl, start, 3]]]]
                    ],
                    ['if', ['or', ['==', has_avx, 0], ['<', m, 4]], [tailcall, "rt_w1x_f64_dot_sse", ca, cb, m]],
                    [tailcall, "rt_w1x_f64_dot_avx", ca, cb, m]
                ]
            ],
            [
                aarch64,
                [
                    'let',
                    [
                        [ca, ptr, ['i64->ptr', ['+', ['+', ['-', ['val->i64', a], 5], 16], [shl, start, 3]]]],
                        [cb, ptr, ['i64->ptr', ['+', ['+', ['-', ['val->i64', b], 5], 16], [shl, start, 3]]]]
                    ],
                    ['if', ['or', ['==', has_avx, 0], ['<', m, 4]], [tailcall, "rt_w1x_f64_dot_sse", ca, cb, m]],
                    [tailcall, "rt_w1x_f64_dot_avx", ca, cb, m]
                ]
            ],
            [
                portable,
                [
                    'let',
                    [
                        [ca, ptr, ['i64->ptr', ['+', ['+', ['-', ['val->i64', a], 5], 16], [shl, start, 3]]]],
                        [cb, ptr, ['i64->ptr', ['+', ['+', ['-', ['val->i64', b], 5], 16], [shl, start, 3]]]],
                        [k, i64, 0],
                        [res, f64, [f, 0.0]]
                    ],
                    [
                        'if',
                        ['and', ['!=', has_avx, 0], ['>=', m, 4]],
                        [
                            'let',
                            [
                                [y00, f64, [f, 0.0]],
                                [y01, f64, [f, 0.0]],
                                [y02, f64, [f, 0.0]],
                                [y03, f64, [f, 0.0]],
                                [y10, f64, [f, 0.0]],
                                [y11, f64, [f, 0.0]],
                                [y12, f64, [f, 0.0]],
                                [y13, f64, [f, 0.0]],
                                [y20, f64, [f, 0.0]],
                                [y21, f64, [f, 0.0]],
                                [y22, f64, [f, 0.0]],
                                [y23, f64, [f, 0.0]],
                                [y30, f64, [f, 0.0]],
                                [y31, f64, [f, 0.0]],
                                [y32, f64, [f, 0.0]],
                                [y33, f64, [f, 0.0]],
                                [lim16, i64, ['and', m, -16]]
                            ],
                            [
                                while,
                                ['<', k, lim16],
                                ['set!', y00, [fma, [load, f64, ca, 0], [load, f64, cb, 0], y00]],
                                ['set!', y01, [fma, [load, f64, ca, 8], [load, f64, cb, 8], y01]],
                                ['set!', y02, [fma, [load, f64, ca, 16], [load, f64, cb, 16], y02]],
                                ['set!', y03, [fma, [load, f64, ca, 24], [load, f64, cb, 24], y03]],
                                ['set!', y10, [fma, [load, f64, ca, 32], [load, f64, cb, 32], y10]],
                                ['set!', y11, [fma, [load, f64, ca, 40], [load, f64, cb, 40], y11]],
                                ['set!', y12, [fma, [load, f64, ca, 48], [load, f64, cb, 48], y12]],
                                ['set!', y13, [fma, [load, f64, ca, 56], [load, f64, cb, 56], y13]],
                                ['set!', y20, [fma, [load, f64, ca, 64], [load, f64, cb, 64], y20]],
                                ['set!', y21, [fma, [load, f64, ca, 72], [load, f64, cb, 72], y21]],
                                ['set!', y22, [fma, [load, f64, ca, 80], [load, f64, cb, 80], y22]],
                                ['set!', y23, [fma, [load, f64, ca, 88], [load, f64, cb, 88], y23]],
                                ['set!', y30, [fma, [load, f64, ca, 96], [load, f64, cb, 96], y30]],
                                ['set!', y31, [fma, [load, f64, ca, 104], [load, f64, cb, 104], y31]],
                                ['set!', y32, [fma, [load, f64, ca, 112], [load, f64, cb, 112], y32]],
                                ['set!', y33, [fma, [load, f64, ca, 120], [load, f64, cb, 120], y33]],
                                ['set!', ca, ['ptr+', ca, 128]],
                                ['set!', cb, ['ptr+', cb, 128]],
                                ['set!', k, ['+', k, 16]]
                            ],
                            ['set!', y00, [fadd, y00, y10]],
                            ['set!', y01, [fadd, y01, y11]],
                            ['set!', y02, [fadd, y02, y12]],
                            ['set!', y03, [fadd, y03, y13]],
                            ['set!', y20, [fadd, y20, y30]],
                            ['set!', y21, [fadd, y21, y31]],
                            ['set!', y22, [fadd, y22, y32]],
                            ['set!', y23, [fadd, y23, y33]],
                            ['set!', y00, [fadd, y00, y20]],
                            ['set!', y01, [fadd, y01, y21]],
                            ['set!', y02, [fadd, y02, y22]],
                            ['set!', y03, [fadd, y03, y23]],
                            [
                                while,
                                ['<=', ['+', k, 4], m],
                                ['set!', y00, [fma, [load, f64, ca, 0], [load, f64, cb, 0], y00]],
                                ['set!', y01, [fma, [load, f64, ca, 8], [load, f64, cb, 8], y01]],
                                ['set!', y02, [fma, [load, f64, ca, 16], [load, f64, cb, 16], y02]],
                                ['set!', y03, [fma, [load, f64, ca, 24], [load, f64, cb, 24], y03]],
                                ['set!', ca, ['ptr+', ca, 32]],
                                ['set!', cb, ['ptr+', cb, 32]],
                                ['set!', k, ['+', k, 4]]
                            ],
                            [
                                'let',
                                [[x0, f64, [fadd, y00, y02]], [x1, f64, [fadd, y01, y03]]],
                                [
                                    while,
                                    ['<=', ['+', k, 2], m],
                                    ['set!', x0, [fadd, x0, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]],
                                    ['set!', x1, [fadd, x1, [fmul, [load, f64, ca, 8], [load, f64, cb, 8]]]],
                                    ['set!', ca, ['ptr+', ca, 16]],
                                    ['set!', cb, ['ptr+', cb, 16]],
                                    ['set!', k, ['+', k, 2]]
                                ],
                                ['set!', res, [fadd, x0, x1]],
                                ['if', ['<', k, m], ['set!', res, [fadd, res, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]]]
                            ]
                        ],
                        [
                            'let',
                            [
                                [x00, f64, [f, 0.0]],
                                [x01, f64, [f, 0.0]],
                                [x10, f64, [f, 0.0]],
                                [x11, f64, [f, 0.0]],
                                [x20, f64, [f, 0.0]],
                                [x21, f64, [f, 0.0]],
                                [x30, f64, [f, 0.0]],
                                [x31, f64, [f, 0.0]],
                                [lim8, i64, ['and', m, -8]]
                            ],
                            [
                                while,
                                ['<', k, lim8],
                                ['set!', x00, [fadd, x00, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]],
                                ['set!', x01, [fadd, x01, [fmul, [load, f64, ca, 8], [load, f64, cb, 8]]]],
                                ['set!', x10, [fadd, x10, [fmul, [load, f64, ca, 16], [load, f64, cb, 16]]]],
                                ['set!', x11, [fadd, x11, [fmul, [load, f64, ca, 24], [load, f64, cb, 24]]]],
                                ['set!', x20, [fadd, x20, [fmul, [load, f64, ca, 32], [load, f64, cb, 32]]]],
                                ['set!', x21, [fadd, x21, [fmul, [load, f64, ca, 40], [load, f64, cb, 40]]]],
                                ['set!', x30, [fadd, x30, [fmul, [load, f64, ca, 48], [load, f64, cb, 48]]]],
                                ['set!', x31, [fadd, x31, [fmul, [load, f64, ca, 56], [load, f64, cb, 56]]]],
                                ['set!', ca, ['ptr+', ca, 64]],
                                ['set!', cb, ['ptr+', cb, 64]],
                                ['set!', k, ['+', k, 8]]
                            ],
                            ['set!', x00, [fadd, x00, x10]],
                            ['set!', x01, [fadd, x01, x11]],
                            ['set!', x20, [fadd, x20, x30]],
                            ['set!', x21, [fadd, x21, x31]],
                            ['set!', x00, [fadd, x00, x20]],
                            ['set!', x01, [fadd, x01, x21]],
                            [
                                while,
                                ['<=', ['+', k, 2], m],
                                ['set!', x00, [fadd, x00, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]],
                                ['set!', x01, [fadd, x01, [fmul, [load, f64, ca, 8], [load, f64, cb, 8]]]],
                                ['set!', ca, ['ptr+', ca, 16]],
                                ['set!', cb, ['ptr+', cb, 16]],
                                ['set!', k, ['+', k, 2]]
                            ],
                            ['set!', res, [fadd, x00, x01]],
                            ['if', ['<', k, m], ['set!', res, [fadd, res, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]]]
                        ]
                    ],
                    [ret, res]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f64_vec_sum",
        [[v, val]],
        '->',
        [val],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [progn, ['call-void', "rt_err_not_f64v", w], [ret, [nil]]]],
            [
                'let',
                [[ov, i64, ['-', w, 5]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ov], 0], 248], 56],
                    [progn, ['call-void', "rt_err_not_f64v", w], [ret, [nil]]]
                ],
                [
                    'let',
                    [[n, i64, [load, i64, ['i64->ptr', ov], 8]], [acc, f64, [f, 0.0]]],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', n, 1]]],
                    [
                        'let',
                        [[has_avx, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0]]],
                        [
                            'if',
                            ['>=', n, 16384],
                            [
                                'let*',
                                [
                                    [ch, i64, ['and', [shr, n, 2], -8]],
                                    [c0, f64, [call, "rt_w1d_f64_sum_chunk", v, 0, ch, has_avx]],
                                    [c1, f64, [call, "rt_w1d_f64_sum_chunk", v, ch, ch, has_avx]],
                                    [c2, f64, [call, "rt_w1d_f64_sum_chunk", v, ['*', ch, 2], ch, has_avx]],
                                    [s3, i64, ['*', ch, 3]],
                                    [c3, f64, [call, "rt_w1d_f64_sum_chunk", v, s3, ['-', n, s3], has_avx]]
                                ],
                                ['set!', acc, [fadd, [fadd, c0, c1], [fadd, c2, c3]]]
                            ],
                            ['set!', acc, [call, "rt_w1d_f64_sum_chunk", v, 0, n, has_avx]]
                        ]
                    ],
                    [tailcall, "rt_f64_box", acc]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_f64_add_lanes",
        [[dp, i64], [pa, i64], [pb, i64], [n, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            impl,
            [
                'x86-64',
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0],
                    [tailcall, "rt_w1x_f64_add_sse", dp, pa, pb, n]
                ],
                [tailcall, "rt_w1x_f64_add_avx", dp, pa, pb, n]
            ],
            [aarch64, [tailcall, "rt_w1x_f64_add_sse", dp, pa, pb, n]],
            [
                portable,
                [
                    'let',
                    [
                        [d, ptr, ['i64->ptr', dp]],
                        [x, ptr, ['i64->ptr', pa]],
                        [y, ptr, ['i64->ptr', pb]],
                        [k, i64, [shr, n, 2]]
                    ],
                    [
                        while,
                        ['>', k, 0],
                        [store, f64, d, 0, [fadd, [load, f64, x, 0], [load, f64, y, 0]]],
                        [store, f64, d, 8, [fadd, [load, f64, x, 8], [load, f64, y, 8]]],
                        [store, f64, d, 16, [fadd, [load, f64, x, 16], [load, f64, y, 16]]],
                        [store, f64, d, 24, [fadd, [load, f64, x, 24], [load, f64, y, 24]]],
                        ['set!', d, ['ptr+', d, 32]],
                        ['set!', x, ['ptr+', x, 32]],
                        ['set!', y, ['ptr+', y, 32]],
                        ['set!', k, ['-', k, 1]]
                    ],
                    ['set!', k, ['and', n, 3]],
                    [
                        while,
                        ['>', k, 0],
                        [store, f64, d, 0, [fadd, [load, f64, x, 0], [load, f64, y, 0]]],
                        ['set!', d, ['ptr+', d, 8]],
                        ['set!', x, ['ptr+', x, 8]],
                        ['set!', y, ['ptr+', y, 8]],
                        ['set!', k, ['-', k, 1]]
                    ],
                    [ret]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f64_vec_add",
        [[a, val], [b, val]],
        '->',
        [val],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wa, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wa, 5]], 0], 248], 56]
                ],
                [progn, ['call-void', "rt_err_not_f64v", wa], [ret, [nil]]]
            ],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wb, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wb, 5]], 0], 248], 56]
                ],
                [progn, ['call-void', "rt_err_not_f64v", wb], [ret, [nil]]]
            ],
            [
                'let',
                [
                    [na, i64, [load, i64, ['i64->ptr', ['-', wa, 5]], 8]],
                    [nb, i64, [load, i64, ['i64->ptr', ['-', wb, 5]], 8]]
                ],
                ['if', ['!=', na, nb], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', na, 1]]],
                [
                    'let*',
                    [
                        [totb, i64, ['+', 16, ['*', na, 8]]],
                        [p, i64, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', p]]
                    ],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 56]],
                    [store, i64, pp, 8, na],
                    [
                        'call-void',
                        "rt_w1d_f64_add_lanes",
                        ['+', p, 16],
                        ['+', ['val->i64', a], 11],
                        ['+', ['val->i64', b], 11],
                        na
                    ],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_f64_mul_lanes",
        [[dp, i64], [pa, i64], [pb, i64], [n, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            impl,
            [
                'x86-64',
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0],
                    [tailcall, "rt_w1x_f64_mul_sse", dp, pa, pb, n]
                ],
                [tailcall, "rt_w1x_f64_mul_avx", dp, pa, pb, n]
            ],
            [aarch64, [tailcall, "rt_w1x_f64_mul_sse", dp, pa, pb, n]],
            [
                portable,
                [
                    'let',
                    [
                        [d, ptr, ['i64->ptr', dp]],
                        [x, ptr, ['i64->ptr', pa]],
                        [y, ptr, ['i64->ptr', pb]],
                        [k, i64, [shr, n, 2]]
                    ],
                    [
                        while,
                        ['>', k, 0],
                        [store, f64, d, 0, [fmul, [load, f64, x, 0], [load, f64, y, 0]]],
                        [store, f64, d, 8, [fmul, [load, f64, x, 8], [load, f64, y, 8]]],
                        [store, f64, d, 16, [fmul, [load, f64, x, 16], [load, f64, y, 16]]],
                        [store, f64, d, 24, [fmul, [load, f64, x, 24], [load, f64, y, 24]]],
                        ['set!', d, ['ptr+', d, 32]],
                        ['set!', x, ['ptr+', x, 32]],
                        ['set!', y, ['ptr+', y, 32]],
                        ['set!', k, ['-', k, 1]]
                    ],
                    ['set!', k, ['and', n, 3]],
                    [
                        while,
                        ['>', k, 0],
                        [store, f64, d, 0, [fmul, [load, f64, x, 0], [load, f64, y, 0]]],
                        ['set!', d, ['ptr+', d, 8]],
                        ['set!', x, ['ptr+', x, 8]],
                        ['set!', y, ['ptr+', y, 8]],
                        ['set!', k, ['-', k, 1]]
                    ],
                    [ret]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f64_vec_mul",
        [[a, val], [b, val]],
        '->',
        [val],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wa, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wa, 5]], 0], 248], 56]
                ],
                [progn, ['call-void', "rt_err_not_f64v", wa], [ret, [nil]]]
            ],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wb, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wb, 5]], 0], 248], 56]
                ],
                [progn, ['call-void', "rt_err_not_f64v", wb], [ret, [nil]]]
            ],
            [
                'let',
                [
                    [na, i64, [load, i64, ['i64->ptr', ['-', wa, 5]], 8]],
                    [nb, i64, [load, i64, ['i64->ptr', ['-', wb, 5]], 8]]
                ],
                ['if', ['!=', na, nb], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', na, 1]]],
                [
                    'let*',
                    [
                        [totb, i64, ['+', 16, ['*', na, 8]]],
                        [p, i64, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', p]]
                    ],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 56]],
                    [store, i64, pp, 8, na],
                    [
                        'call-void',
                        "rt_w1d_f64_mul_lanes",
                        ['+', p, 16],
                        ['+', ['val->i64', a], 11],
                        ['+', ['val->i64', b], 11],
                        na
                    ],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_f64_scale_lanes",
        [[dp, i64], [pv, i64], [n, i64], [sc, f64]],
        '->',
        nil,
        [attrs, noguard],
        [
            impl,
            [
                'x86-64',
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0],
                    [tailcall, "rt_w1x_f64_scale_sse", dp, pv, n, sc]
                ],
                [tailcall, "rt_w1x_f64_scale_avx", dp, pv, n, sc]
            ],
            [aarch64, [tailcall, "rt_w1x_f64_scale_sse", dp, pv, n, sc]],
            [
                portable,
                [
                    'let',
                    [[d, ptr, ['i64->ptr', dp]], [x, ptr, ['i64->ptr', pv]], [k, i64, [shr, n, 2]]],
                    [
                        while,
                        ['>', k, 0],
                        [store, f64, d, 0, [fmul, [load, f64, x, 0], sc]],
                        [store, f64, d, 8, [fmul, [load, f64, x, 8], sc]],
                        [store, f64, d, 16, [fmul, [load, f64, x, 16], sc]],
                        [store, f64, d, 24, [fmul, [load, f64, x, 24], sc]],
                        ['set!', d, ['ptr+', d, 32]],
                        ['set!', x, ['ptr+', x, 32]],
                        ['set!', k, ['-', k, 1]]
                    ],
                    ['set!', k, ['and', n, 3]],
                    [
                        while,
                        ['>', k, 0],
                        [store, f64, d, 0, [fmul, [load, f64, x, 0], sc]],
                        ['set!', d, ['ptr+', d, 8]],
                        ['set!', x, ['ptr+', x, 8]],
                        ['set!', k, ['-', k, 1]]
                    ],
                    [ret]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f64_vec_scale",
        [[v, val], [s, val]],
        '->',
        [val],
        [
            'let',
            [[wv, i64, ['val->i64', v]]],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wv, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wv, 5]], 0], 248], 56]
                ],
                [progn, ['call-void', "rt_err_not_f64v", wv], [ret, [nil]]]
            ],
            [
                'let*',
                [
                    [sc, f64, [call, "rt_w1d_scalar_f64", s]],
                    [n, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', v], 5]], 8]],
                    [totb, i64, ['+', 16, ['*', n, 8]]]
                ],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', n, 1]]],
                [
                    'let*',
                    [[p, i64, [call, "rt_alloc", totb]], [pp, ptr, ['i64->ptr', p]]],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 56]],
                    [store, i64, pp, 8, n],
                    ['call-void', "rt_w1d_f64_scale_lanes", ['+', p, 16], ['+', ['val->i64', v], 11], n, sc],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f64_vec_dot",
        [[a, val], [b, val]],
        '->',
        [val],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wa, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wa, 5]], 0], 248], 56]
                ],
                [progn, ['call-void', "rt_err_not_f64v", wa], [ret, [nil]]]
            ],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wb, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wb, 5]], 0], 248], 56]
                ],
                [progn, ['call-void', "rt_err_not_f64v", wb], [ret, [nil]]]
            ],
            [
                'let*',
                [
                    [na, i64, [load, i64, ['i64->ptr', ['-', wa, 5]], 8]],
                    [nb, i64, [load, i64, ['i64->ptr', ['-', wb, 5]], 8]]
                ],
                ['if', ['!=', na, nb], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', na, 1]]],
                [
                    'let',
                    [
                        [has_avx, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0]],
                        [acc, f64, [f, 0.0]]
                    ],
                    [
                        'if',
                        ['>=', na, 16384],
                        [
                            'let*',
                            [
                                [ch, i64, ['and', [shr, na, 2], -8]],
                                [c0, f64, [call, "rt_w1d_f64_dot_chunk", a, b, 0, ch, has_avx]],
                                [c1, f64, [call, "rt_w1d_f64_dot_chunk", a, b, ch, ch, has_avx]],
                                [c2, f64, [call, "rt_w1d_f64_dot_chunk", a, b, ['*', ch, 2], ch, has_avx]],
                                [s3, i64, ['*', ch, 3]],
                                [c3, f64, [call, "rt_w1d_f64_dot_chunk", a, b, s3, ['-', na, s3], has_avx]]
                            ],
                            ['set!', acc, [fadd, [fadd, c0, c1], [fadd, c2, c3]]]
                        ],
                        ['set!', acc, [call, "rt_w1d_f64_dot_chunk", a, b, 0, na, has_avx]]
                    ],
                    [tailcall, "rt_f64_box", acc]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_f64_axpy_lanes",
        [[dp, i64], [px, i64], [py, i64], [nf, i64], [nu, i64], [sc, f64]],
        '->',
        nil,
        [attrs, noguard],
        [
            impl,
            [
                'x86-64',
                ['if', ['>', nf, 0], [tailcall, "rt_w1x_f64_axpy_avx", dp, px, py, nf, nu, sc]],
                [tailcall, "rt_w1x_f64_axpy_sse", dp, px, py, nu, sc]
            ],
            [
                aarch64,
                ['if', ['>', nf, 0], [tailcall, "rt_w1x_f64_axpy_avx", dp, px, py, nf, nu, sc]],
                [tailcall, "rt_w1x_f64_axpy_sse", dp, px, py, nu, sc]
            ],
            [
                portable,
                [
                    'let',
                    [[d, ptr, ['i64->ptr', dp]], [x, ptr, ['i64->ptr', px]], [y, ptr, ['i64->ptr', py]], [k, i64, nf]],
                    [
                        while,
                        ['>', k, 0],
                        [store, f64, d, 0, [fma, sc, [load, f64, x, 0], [load, f64, y, 0]]],
                        [store, f64, d, 8, [fma, sc, [load, f64, x, 8], [load, f64, y, 8]]],
                        [store, f64, d, 16, [fma, sc, [load, f64, x, 16], [load, f64, y, 16]]],
                        [store, f64, d, 24, [fma, sc, [load, f64, x, 24], [load, f64, y, 24]]],
                        ['set!', d, ['ptr+', d, 32]],
                        ['set!', x, ['ptr+', x, 32]],
                        ['set!', y, ['ptr+', y, 32]],
                        ['set!', k, ['-', k, 1]]
                    ],
                    ['set!', k, nu],
                    [
                        while,
                        ['>', k, 0],
                        [store, f64, d, 0, [fadd, [fmul, [load, f64, x, 0], sc], [load, f64, y, 0]]],
                        ['set!', d, ['ptr+', d, 8]],
                        ['set!', x, ['ptr+', x, 8]],
                        ['set!', y, ['ptr+', y, 8]],
                        ['set!', k, ['-', k, 1]]
                    ],
                    [ret]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f64_vec_axpy",
        [[a, val], [x, val], [y, val]],
        '->',
        [val],
        [
            'let*',
            [[sc, f64, [call, "rt_w1d_scalar_f64", a]], [wx, i64, ['val->i64', x]], [wy, i64, ['val->i64', y]]],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wx, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wx, 5]], 0], 248], 56]
                ],
                [progn, ['call-void', "rt_err_not_f64v", wx], [ret, [nil]]]
            ],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wy, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wy, 5]], 0], 248], 56]
                ],
                [progn, ['call-void', "rt_err_not_f64v", wy], [ret, [nil]]]
            ],
            [
                'let*',
                [
                    [nx, i64, [load, i64, ['i64->ptr', ['-', wx, 5]], 8]],
                    [ny, i64, [load, i64, ['i64->ptr', ['-', wy, 5]], 8]]
                ],
                ['if', ['!=', nx, ny], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', nx, 1]]],
                [
                    'let*',
                    [
                        [totb, i64, ['+', 16, ['*', nx, 8]]],
                        [p, i64, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', p]],
                        [has_avx, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0]]
                    ],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 56]],
                    [store, i64, pp, 8, nx],
                    [
                        'call-void',
                        "rt_w1d_f64_axpy_lanes",
                        ['+', p, 16],
                        ['+', ['val->i64', x], 11],
                        ['+', ['val->i64', y], 11],
                        ['if', ['!=', has_avx, 0], [shr, nx, 2], 0],
                        ['if', ['!=', has_avx, 0], ['and', nx, 3], nx],
                        sc
                    ],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_fbip_f64_vec_axpy",
        [[a, val], [x, val], [y, val]],
        '->',
        [val],
        ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_b_f64_vec_axpy", a, x, y]],
        [
            'let*',
            [[sc, f64, [call, "rt_w1d_scalar_f64", a]], [wx, i64, ['val->i64', x]], [wy, i64, ['val->i64', y]]],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wx, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wx, 5]], 0], 248], 56]
                ],
                [progn, ['call-void', "rt_err_not_f64v", wx], [ret, [nil]]]
            ],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wy, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wy, 5]], 0], 248], 56]
                ],
                [progn, ['call-void', "rt_err_not_f64v", wy], [ret, [nil]]]
            ],
            [
                'if',
                ['==', [call, "rt_w1d_in_nursery", ['-', wy, 5]], 0],
                [tailcall, "rt_b_f64_vec_axpy", a, x, y]
            ],
            [
                'let*',
                [
                    [nx, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', x], 5]], 8]],
                    [ny, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', y], 5]], 8]]
                ],
                ['if', ['!=', nx, ny], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', nx, 1]]],
                [
                    'let',
                    [[has_avx, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0]]],
                    [
                        'call-void',
                        "rt_w1d_f64_axpy_lanes",
                        ['+', ['val->i64', y], 11],
                        ['+', ['val->i64', x], 11],
                        ['+', ['val->i64', y], 11],
                        ['if', ['!=', has_avx, 0], [shr, nx, 2], 0],
                        ['if', ['!=', has_avx, 0], ['and', nx, 3], nx],
                        sc
                    ],
                    [ret, y]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f32_vecp",
        [[x, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', x]]],
            ['if', ['!=', ['and', w, 7], 5], [ret, [nil]]],
            [ret, ['if', ['==', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 88], [true], [nil]]]
        ]
    ],
    [
        routine,
        "rt_b_f32_vec_len",
        [[v, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_f32v_val", w]],
            [
                'let',
                [[vp, ptr, ['i64->ptr', ['-', w, 5]]]],
                ['if', ['!=', ['and', [load, i64, vp, 0], 248], 88], [tailcall, "rt_w1d_err_not_f32v_val", w]],
                [ret, ['fix-word', [shl, [load, i64, vp, 8], 3]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f32_vec_make",
        [[n_v, val], [init, val]],
        '->',
        [val],
        [
            'let',
            [[wn, i64, ['val->i64', n_v]]],
            ['if', ['!=', ['and', wn, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
            [
                'let',
                [[n, i64, [sar, wn, 3]]],
                [
                    'if',
                    ['or', ['<', n, 0], ['>', n, 134217724]],
                    [progn, ['call-void', "rt_err_vsz", 134217724], [ret, [nil]]]
                ],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', n, 1]]],
                [
                    'let*',
                    [
                        [fb, i32, [call, "rt_w1d_val_to_f32_bits", init]],
                        [totb, i64, ['and', ['+', ['+', 16, ['*', n, 4]], 7], -8]],
                        [p, i64, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', p]],
                        [i, i64, 0]
                    ],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 88]],
                    [store, i64, pp, 8, n],
                    ['if', ['>', n, 0], [store, i64, pp, ['-', totb, 8], 0]],
                    [while, ['<', i, n], [storex, i32, pp, i, 4, 16, fb], ['set!', i, ['+', i, 1]]],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f32_vec_from_list",
        [[lst, val]],
        '->',
        [val],
        [
            'let',
            [[cur, val, lst], [n, i64, 0]],
            [
                while,
                ['==', ['and', ['val->i64', cur], 7], 1],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 1]],
                ['set!', n, ['+', n, 1]],
                ['if', ['>', n, 134217724], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
            ],
            ['if', ['!=', ['val->i64', cur], 7], [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]],
            [
                'let*',
                [
                    [totb, i64, ['and', ['+', ['+', 16, ['*', n, 4]], 7], -8]],
                    [p, i64, [call, "rt_alloc", totb]],
                    [pp, ptr, ['i64->ptr', p]],
                    [c2, val, lst],
                    [i, i64, 0]
                ],
                [store, i64, pp, 0, ['or', [shl, totb, 8], 88]],
                [store, i64, pp, 8, n],
                ['if', ['>', n, 0], [store, i64, pp, ['-', totb, 8], 0]],
                [
                    while,
                    ['<', i, n],
                    [
                        'let*',
                        [
                            [cp, ptr, ['i64->ptr', ['-', ['val->i64', c2], 1]]],
                            [el, val, [load, val, cp, 8]],
                            [tl, val, [load, val, cp, 16]],
                            [fb, i32, [call, "rt_w1d_val_to_f32_bits", el]]
                        ],
                        [storex, i32, ['i64->ptr', p], i, 4, 16, fb],
                        ['set!', c2, tl],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f32_vec_ref",
        [[v, val], [idx, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_f32v_val", w]],
            [
                'let',
                [[ov, ptr, ['i64->ptr', ['-', w, 5]]]],
                ['if', ['!=', ['and', [load, i64, ov, 0], 248], 88], [tailcall, "rt_w1d_err_not_f32v_val", w]],
                [
                    'let',
                    [[wi, i64, ['val->i64', idx]]],
                    ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let',
                        [[n, i64, [load, i64, ov, 8]], [i, i64, [sar, wi, 3]]],
                        ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                        ['if', ['u>=', i, n], [tailcall, "rt_prim_oob_val"]],
                        [tailcall, "rt_f64_box", ['f32->f64', [loadx, f32, ov, i, 4, 16]]]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_f32_vec_set_slow",
        [[v, val], [i, i64], [val_v, val]],
        '->',
        [val],
        [
            'let*',
            [
                [n, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', v], 5]], 8]],
                [fb, i32, [call, "rt_w1d_val_to_f32_bits", val_v]]
            ],
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', [shr, n, 6], 1]]],
            [
                'let*',
                [
                    [totb, i64, ['and', ['+', ['+', 16, [shl, n, 2]], 7], -8]],
                    [p, i64, [call, "rt_alloc", totb]],
                    [ov, i64, ['-', ['val->i64', v], 5]]
                ],
                [memcpy, ['i64->ptr', p], ['i64->ptr', ov], totb],
                [storex, i32, ['i64->ptr', p], i, 4, 16, fb],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f32_vec_set",
        [[v, val], [idx, val], [val_v, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_f32v_val", w]],
            [
                'let',
                [[ov, i64, ['-', w, 5]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ov], 0], 248], 88],
                    [tailcall, "rt_w1d_err_not_f32v_val", w]
                ],
                [
                    'let',
                    [[wi, i64, ['val->i64', idx]]],
                    ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let',
                        [[n, i64, [load, i64, ['i64->ptr', ov], 8]], [i, i64, [sar, wi, 3]]],
                        ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                        ['if', ['u>=', i, n], [tailcall, "rt_prim_oob_val"]],
                        [
                            'let',
                            [[wv, i64, ['val->i64', val_v]]],
                            [
                                'if',
                                [
                                    'and',
                                    ['!=', ['tc-load', sandbox], 2],
                                    ['==', ['and', wv, 7], 5],
                                    ['==', ['and', [load, i64, ['i64->ptr', ['-', wv, 5]], 0], 248], 216]
                                ],
                                [
                                    'let*',
                                    [
                                        [fb, i32, ['f32->bits', ['f64->f32', [load, f64, ['i64->ptr', ['-', wv, 5]], 8]]]],
                                        [totb, i64, ['and', ['+', ['+', 16, [shl, n, 2]], 7], -8]],
                                        [cur, i64, ['hp-get']],
                                        [lim, i64, ['hl-get']],
                                        [nxt, i64, ['+', cur, totb]]
                                    ],
                                    [
                                        'if',
                                        ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                                        [
                                            progn,
                                            ['hp-set', nxt],
                                            [memcpy, ['i64->ptr', cur], ['i64->ptr', ov], totb],
                                            [storex, i32, ['i64->ptr', cur], i, 4, 16, fb],
                                            [ret, ['i64->val', ['or', cur, 5]]]
                                        ]
                                    ]
                                ]
                            ],
                            [tailcall, "rt_w1d_f32_vec_set_slow", v, i, val_v]
                        ]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_fbip_f32_vec_set_slow",
        [[v, val], [i, i64], [val_v, val]],
        '->',
        [val],
        [
            'let',
            [[fb, i32, [call, "rt_w1d_val_to_f32_bits", val_v]]],
            [storex, i32, ['i64->ptr', ['-', ['val->i64', v], 5]], i, 4, 16, fb],
            [ret, v]
        ]
    ],
    [
        routine,
        "rt_fbip_f32_vec_set",
        [[v, val], [idx, val], [val_v, val]],
        '->',
        [val],
        [attrs, noguard],
        ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_b_f32_vec_set", v, idx, val_v]],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_f32v_val", w]],
            [
                'let',
                [[ov, i64, ['-', w, 5]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ov], 0], 248], 88],
                    [tailcall, "rt_w1d_err_not_f32v_val", w]
                ],
                [
                    'let*',
                    [
                        [ns, i64, ['tc-load', 'nursery-start']],
                        [ab, i64, ['tc-load', 'arena-base']],
                        [ne, i64, ['tc-load', 'nursery-end']],
                        [lo, i64, [select, ['u<', ns, ab], ab, ns]]
                    ],
                    ['if', ['or', ['u<', ov, lo], ['u>=', ov, ne]], [tailcall, "rt_b_f32_vec_set", v, idx, val_v]],
                    [
                        'let',
                        [[wi, i64, ['val->i64', idx]]],
                        ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                        [
                            'let',
                            [[n, i64, [load, i64, ['i64->ptr', ov], 8]], [i, i64, [sar, wi, 3]]],
                            ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                            ['if', ['u>=', i, n], [tailcall, "rt_prim_oob_val"]],
                            [
                                'let',
                                [[wv, i64, ['val->i64', val_v]]],
                                [
                                    'if',
                                    [
                                        'and',
                                        ['==', ['and', wv, 7], 5],
                                        ['==', ['and', [load, i64, ['i64->ptr', ['-', wv, 5]], 0], 248], 216]
                                    ],
                                    [
                                        progn,
                                        [
                                            storex,
                                            i32,
                                            ['i64->ptr', ov],
                                            i,
                                            4,
                                            16,
                                            ['f32->bits', ['f64->f32', [load, f64, ['i64->ptr', ['-', wv, 5]], 8]]]
                                        ],
                                        [ret, v]
                                    ]
                                ],
                                [tailcall, "rt_w1d_fbip_f32_vec_set_slow", v, i, val_v]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_f32_sum4_lanes",
        [[p, i64], [nb, i64], [out, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [
                [c, ptr, ['i64->ptr', p]],
                [k, i64, nb],
                [s0, f64, [load, f64, ['i64->ptr', out], 0]],
                [s1, f64, [load, f64, ['i64->ptr', out], 8]],
                [s2, f64, [load, f64, ['i64->ptr', out], 16]],
                [s3, f64, [load, f64, ['i64->ptr', out], 24]]
            ],
            [
                while,
                ['>', k, 0],
                ['set!', s0, [fadd, s0, ['f32->f64', [load, f32, c, 0]]]],
                ['set!', s1, [fadd, s1, ['f32->f64', [load, f32, c, 4]]]],
                ['set!', s2, [fadd, s2, ['f32->f64', [load, f32, c, 8]]]],
                ['set!', s3, [fadd, s3, ['f32->f64', [load, f32, c, 12]]]],
                ['set!', c, ['ptr+', c, 64]],
                ['set!', k, ['-', k, 1]]
            ],
            [
                'let',
                [[o, ptr, ['i64->ptr', out]]],
                [store, f64, o, 0, s0],
                [store, f64, o, 8, s1],
                [store, f64, o, 16, s2],
                [store, f64, o, 24, s3]
            ],
            [ret]
        ]
    ],
    [
        routine,
        "rt_w1d_f32_dot4_lanes",
        [[pa, i64], [pb, i64], [nb, i64], [out, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [
                [ca, ptr, ['i64->ptr', pa]],
                [cb, ptr, ['i64->ptr', pb]],
                [k, i64, nb],
                [s0, f64, [load, f64, ['i64->ptr', out], 0]],
                [s1, f64, [load, f64, ['i64->ptr', out], 8]],
                [s2, f64, [load, f64, ['i64->ptr', out], 16]],
                [s3, f64, [load, f64, ['i64->ptr', out], 24]]
            ],
            [
                while,
                ['>', k, 0],
                ['set!', s0, [fma, ['f32->f64', [load, f32, ca, 0]], ['f32->f64', [load, f32, cb, 0]], s0]],
                ['set!', s1, [fma, ['f32->f64', [load, f32, ca, 4]], ['f32->f64', [load, f32, cb, 4]], s1]],
                ['set!', s2, [fma, ['f32->f64', [load, f32, ca, 8]], ['f32->f64', [load, f32, cb, 8]], s2]],
                ['set!', s3, [fma, ['f32->f64', [load, f32, ca, 12]], ['f32->f64', [load, f32, cb, 12]], s3]],
                ['set!', ca, ['ptr+', ca, 64]],
                ['set!', cb, ['ptr+', cb, 64]],
                ['set!', k, ['-', k, 1]]
            ],
            [
                'let',
                [[o, ptr, ['i64->ptr', out]]],
                [store, f64, o, 0, s0],
                [store, f64, o, 8, s1],
                [store, f64, o, 16, s2],
                [store, f64, o, 24, s3]
            ],
            [ret]
        ]
    ],
    [
        routine,
        "rt_w1d_f32_red_tiled",
        [[ca, i64], [cb, i64], [nb, i64], [dot, i64], [yi, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [[y, ptr, ['i64->ptr', yi]], [j, i64, 0], [true, i64, 0]],
            [while, ['<', j, 16], [storex, i64, y, j, 8, 0, 0], ['set!', j, ['+', j, 1]]],
            [
                while,
                ['<', true, nb],
                [
                    'let*',
                    [[tb, i64, ['if', ['<', ['-', nb, true], 128], ['-', nb, true], 128]], [off, i64, [shl, true, 6]]],
                    [
                        'if',
                        ['!=', dot, 0],
                        [
                            progn,
                            ['call-void', "rt_w1d_f32_dot4_lanes", ['+', ca, off], ['+', cb, off], tb, yi],
                            [
                                'call-void',
                                "rt_w1d_f32_dot4_lanes",
                                ['+', ca, ['+', off, 16]],
                                ['+', cb, ['+', off, 16]],
                                tb,
                                ['+', yi, 32]
                            ],
                            [
                                'call-void',
                                "rt_w1d_f32_dot4_lanes",
                                ['+', ca, ['+', off, 32]],
                                ['+', cb, ['+', off, 32]],
                                tb,
                                ['+', yi, 64]
                            ],
                            [
                                'call-void',
                                "rt_w1d_f32_dot4_lanes",
                                ['+', ca, ['+', off, 48]],
                                ['+', cb, ['+', off, 48]],
                                tb,
                                ['+', yi, 96]
                            ]
                        ],
                        [
                            progn,
                            ['call-void', "rt_w1d_f32_sum4_lanes", ['+', ca, off], tb, yi],
                            ['call-void', "rt_w1d_f32_sum4_lanes", ['+', ca, ['+', off, 16]], tb, ['+', yi, 32]],
                            ['call-void', "rt_w1d_f32_sum4_lanes", ['+', ca, ['+', off, 32]], tb, ['+', yi, 64]],
                            ['call-void', "rt_w1d_f32_sum4_lanes", ['+', ca, ['+', off, 48]], tb, ['+', yi, 96]]
                        ]
                    ],
                    ['set!', true, ['+', true, tb]]
                ]
            ],
            [ret]
        ]
    ],
    [
        routine,
        "rt_w1d_f32_red_chunk",
        [[a, val], [b, val], [start, i64], [m, i64], [has_avx, i64], [dot, i64]],
        '->',
        [f64],
        [attrs, noguard],
        [
            impl,
            [
                'x86-64',
                [
                    'let',
                    [
                        [ca, i64, ['+', ['+', ['-', ['val->i64', a], 5], 16], [shl, start, 2]]],
                        [cb, i64, ['+', ['+', ['-', ['val->i64', b], 5], 16], [shl, start, 2]]]
                    ],
                    [
                        'if',
                        ['and', ['!=', has_avx, 0], ['>=', m, 8]],
                        [
                            progn,
                            ['if', ['!=', dot, 0], [tailcall, "rt_w1x_f32_dot_avx", ca, cb, m]],
                            [tailcall, "rt_w1x_f32_sum_avx", ca, m]
                        ]
                    ],
                    [
                        'let',
                        [[pa, ptr, ['i64->ptr', ca]], [pb, ptr, ['i64->ptr', cb]], [k, i64, 0], [acc, f64, [f, 0.0]]],
                        [
                            'if',
                            ['!=', dot, 0],
                            [
                                while,
                                ['<', k, m],
                                [
                                    'set!',
                                    acc,
                                    [fadd, acc, [fmul, ['f32->f64', [load, f32, pa, 0]], ['f32->f64', [load, f32, pb, 0]]]]
                                ],
                                ['set!', pa, ['ptr+', pa, 4]],
                                ['set!', pb, ['ptr+', pb, 4]],
                                ['set!', k, ['+', k, 1]]
                            ],
                            [
                                while,
                                ['<', k, m],
                                ['set!', acc, [fadd, acc, ['f32->f64', [load, f32, pa, 0]]]],
                                ['set!', pa, ['ptr+', pa, 4]],
                                ['set!', k, ['+', k, 1]]
                            ]
                        ],
                        [ret, acc]
                    ]
                ]
            ],
            [
                aarch64,
                [
                    'let',
                    [
                        [ca, i64, ['+', ['+', ['-', ['val->i64', a], 5], 16], [shl, start, 2]]],
                        [cb, i64, ['+', ['+', ['-', ['val->i64', b], 5], 16], [shl, start, 2]]]
                    ],
                    [
                        'if',
                        ['and', ['!=', has_avx, 0], ['>=', m, 8]],
                        [
                            progn,
                            ['if', ['!=', dot, 0], [tailcall, "rt_w1x_f32_dot_avx", ca, cb, m]],
                            [tailcall, "rt_w1x_f32_sum_avx", ca, m]
                        ]
                    ],
                    [
                        'let',
                        [[pa, ptr, ['i64->ptr', ca]], [pb, ptr, ['i64->ptr', cb]], [k, i64, 0], [acc, f64, [f, 0.0]]],
                        [
                            'if',
                            ['!=', dot, 0],
                            [
                                while,
                                ['<', k, m],
                                [
                                    'set!',
                                    acc,
                                    [fadd, acc, [fmul, ['f32->f64', [load, f32, pa, 0]], ['f32->f64', [load, f32, pb, 0]]]]
                                ],
                                ['set!', pa, ['ptr+', pa, 4]],
                                ['set!', pb, ['ptr+', pb, 4]],
                                ['set!', k, ['+', k, 1]]
                            ],
                            [
                                while,
                                ['<', k, m],
                                ['set!', acc, [fadd, acc, ['f32->f64', [load, f32, pa, 0]]]],
                                ['set!', pa, ['ptr+', pa, 4]],
                                ['set!', k, ['+', k, 1]]
                            ]
                        ],
                        [ret, acc]
                    ]
                ]
            ],
            [
                portable,
                [
                    'let',
                    [
                        [ca, i64, ['+', ['+', ['-', ['val->i64', a], 5], 16], [shl, start, 2]]],
                        [cb, i64, ['+', ['+', ['-', ['val->i64', b], 5], 16], [shl, start, 2]]],
                        [k, i64, 0],
                        [acc, f64, [f, 0.0]]
                    ],
                    [
                        'if',
                        ['and', ['!=', has_avx, 0], ['>=', m, 8]],
                        [
                            'let',
                            [[ys, ptr, [alloca, 128]], [nb, i64, [shr, m, 4]]],
                            ['call-void', "rt_w1d_f32_red_tiled", ca, cb, nb, dot, ['ptr->i64', ys]],
                            ['set!', k, ['and', m, -16]],
                            [
                                'let',
                                [
                                    [pa, ptr, ['i64->ptr', ['+', ca, [shl, k, 2]]]],
                                    [pb, ptr, ['i64->ptr', ['+', cb, [shl, k, 2]]]],
                                    [y0, f64, [fadd, [load, f64, ys, 0], [load, f64, ys, 32]]],
                                    [y1, f64, [fadd, [load, f64, ys, 8], [load, f64, ys, 40]]],
                                    [y2, f64, [fadd, [load, f64, ys, 16], [load, f64, ys, 48]]],
                                    [y3, f64, [fadd, [load, f64, ys, 24], [load, f64, ys, 56]]],
                                    [z0, f64, [fadd, [load, f64, ys, 64], [load, f64, ys, 96]]],
                                    [z1, f64, [fadd, [load, f64, ys, 72], [load, f64, ys, 104]]],
                                    [z2, f64, [fadd, [load, f64, ys, 80], [load, f64, ys, 112]]],
                                    [z3, f64, [fadd, [load, f64, ys, 88], [load, f64, ys, 120]]]
                                ],
                                ['set!', y0, [fadd, y0, z0]],
                                ['set!', y1, [fadd, y1, z1]],
                                ['set!', y2, [fadd, y2, z2]],
                                ['set!', y3, [fadd, y3, z3]],
                                [
                                    'if',
                                    ['!=', dot, 0],
                                    [
                                        while,
                                        ['<=', ['+', k, 4], m],
                                        ['set!', y0, [fma, ['f32->f64', [load, f32, pa, 0]], ['f32->f64', [load, f32, pb, 0]], y0]],
                                        ['set!', y1, [fma, ['f32->f64', [load, f32, pa, 4]], ['f32->f64', [load, f32, pb, 4]], y1]],
                                        ['set!', y2, [fma, ['f32->f64', [load, f32, pa, 8]], ['f32->f64', [load, f32, pb, 8]], y2]],
                                        ['set!', y3, [fma, ['f32->f64', [load, f32, pa, 12]], ['f32->f64', [load, f32, pb, 12]], y3]],
                                        ['set!', pa, ['ptr+', pa, 16]],
                                        ['set!', pb, ['ptr+', pb, 16]],
                                        ['set!', k, ['+', k, 4]]
                                    ],
                                    [
                                        while,
                                        ['<=', ['+', k, 4], m],
                                        ['set!', y0, [fadd, y0, ['f32->f64', [load, f32, pa, 0]]]],
                                        ['set!', y1, [fadd, y1, ['f32->f64', [load, f32, pa, 4]]]],
                                        ['set!', y2, [fadd, y2, ['f32->f64', [load, f32, pa, 8]]]],
                                        ['set!', y3, [fadd, y3, ['f32->f64', [load, f32, pa, 12]]]],
                                        ['set!', pa, ['ptr+', pa, 16]],
                                        ['set!', k, ['+', k, 4]]
                                    ]
                                ],
                                ['set!', acc, [fadd, [fadd, [fadd, [fadd, acc, y0], y1], y2], y3]],
                                ['set!', ca, ['ptr->i64', pa]],
                                ['set!', cb, ['ptr->i64', pb]]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[pa, ptr, ['i64->ptr', ca]], [pb, ptr, ['i64->ptr', cb]]],
                        [
                            'if',
                            ['!=', dot, 0],
                            [
                                while,
                                ['<', k, m],
                                [
                                    'set!',
                                    acc,
                                    [fadd, acc, [fmul, ['f32->f64', [load, f32, pa, 0]], ['f32->f64', [load, f32, pb, 0]]]]
                                ],
                                ['set!', pa, ['ptr+', pa, 4]],
                                ['set!', pb, ['ptr+', pb, 4]],
                                ['set!', k, ['+', k, 1]]
                            ],
                            [
                                while,
                                ['<', k, m],
                                ['set!', acc, [fadd, acc, ['f32->f64', [load, f32, pa, 0]]]],
                                ['set!', pa, ['ptr+', pa, 4]],
                                ['set!', k, ['+', k, 1]]
                            ]
                        ]
                    ],
                    [ret, acc]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f32_vec_sum",
        [[v, val]],
        '->',
        [val],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [progn, ['call-void', "rt_err_not_f32v", w], [ret, [nil]]]],
            [
                'let',
                [[ov, i64, ['-', w, 5]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ov], 0], 248], 88],
                    [progn, ['call-void', "rt_err_not_f32v", w], [ret, [nil]]]
                ],
                [
                    'let',
                    [[n, i64, [load, i64, ['i64->ptr', ov], 8]], [acc, f64, [f, 0.0]]],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', n, 1]]],
                    [
                        'let',
                        [[has_avx, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0]]],
                        [
                            'if',
                            ['>=', n, 32768],
                            [
                                'let*',
                                [
                                    [ch, i64, ['and', [shr, n, 2], -16]],
                                    [c0, f64, [call, "rt_w1d_f32_red_chunk", v, v, 0, ch, has_avx, 0]],
                                    [c1, f64, [call, "rt_w1d_f32_red_chunk", v, v, ch, ch, has_avx, 0]],
                                    [c2, f64, [call, "rt_w1d_f32_red_chunk", v, v, ['*', ch, 2], ch, has_avx, 0]],
                                    [s3, i64, ['*', ch, 3]],
                                    [c3, f64, [call, "rt_w1d_f32_red_chunk", v, v, s3, ['-', n, s3], has_avx, 0]]
                                ],
                                ['set!', acc, [fadd, [fadd, c0, c1], [fadd, c2, c3]]]
                            ],
                            ['set!', acc, [call, "rt_w1d_f32_red_chunk", v, v, 0, n, has_avx, 0]]
                        ]
                    ],
                    [tailcall, "rt_f64_box", acc]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_f32_add_lanes",
        [[dp, i64], [pa, i64], [pb, i64], [n, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            impl,
            [
                'x86-64',
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0],
                    [tailcall, "rt_w1x_f32_add_sse", dp, pa, pb, n]
                ],
                [tailcall, "rt_w1x_f32_add_avx", dp, pa, pb, n]
            ],
            [aarch64, [tailcall, "rt_w1x_f32_add_sse", dp, pa, pb, n]],
            [
                portable,
                [
                    'let',
                    [
                        [d, ptr, ['i64->ptr', dp]],
                        [x, ptr, ['i64->ptr', pa]],
                        [y, ptr, ['i64->ptr', pb]],
                        [k, i64, [shr, n, 2]]
                    ],
                    [
                        while,
                        ['>', k, 0],
                        [store, f32, d, 0, ['f32-add', [load, f32, x, 0], [load, f32, y, 0]]],
                        [store, f32, d, 4, ['f32-add', [load, f32, x, 4], [load, f32, y, 4]]],
                        [store, f32, d, 8, ['f32-add', [load, f32, x, 8], [load, f32, y, 8]]],
                        [store, f32, d, 12, ['f32-add', [load, f32, x, 12], [load, f32, y, 12]]],
                        ['set!', d, ['ptr+', d, 16]],
                        ['set!', x, ['ptr+', x, 16]],
                        ['set!', y, ['ptr+', y, 16]],
                        ['set!', k, ['-', k, 1]]
                    ],
                    ['set!', k, ['and', n, 3]],
                    [
                        while,
                        ['>', k, 0],
                        [store, f32, d, 0, ['f32-add', [load, f32, x, 0], [load, f32, y, 0]]],
                        ['set!', d, ['ptr+', d, 4]],
                        ['set!', x, ['ptr+', x, 4]],
                        ['set!', y, ['ptr+', y, 4]],
                        ['set!', k, ['-', k, 1]]
                    ],
                    [ret]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f32_vec_add",
        [[a, val], [b, val]],
        '->',
        [val],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wa, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wa, 5]], 0], 248], 88]
                ],
                [progn, ['call-void', "rt_err_not_f32v", wa], [ret, [nil]]]
            ],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wb, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wb, 5]], 0], 248], 88]
                ],
                [progn, ['call-void', "rt_err_not_f32v", wb], [ret, [nil]]]
            ],
            [
                'let',
                [
                    [na, i64, [load, i64, ['i64->ptr', ['-', wa, 5]], 8]],
                    [nb, i64, [load, i64, ['i64->ptr', ['-', wb, 5]], 8]]
                ],
                ['if', ['!=', na, nb], [progn, ['call-void', "rt_err_f32add_len"], [ret, [nil]]]],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', na, 1]]],
                [
                    'let*',
                    [
                        [totb, i64, ['and', ['+', ['+', 16, ['*', na, 4]], 7], -8]],
                        [p, i64, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', p]]
                    ],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 88]],
                    [store, i64, pp, 8, na],
                    ['if', ['>', na, 0], [store, i64, pp, ['-', totb, 8], 0]],
                    [
                        'call-void',
                        "rt_w1d_f32_add_lanes",
                        ['+', p, 16],
                        ['+', ['val->i64', a], 11],
                        ['+', ['val->i64', b], 11],
                        na
                    ],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_f32_scale_lanes",
        [[dp, i64], [pv, i64], [n, i64], [sc64, f64]],
        '->',
        nil,
        [attrs, noguard],
        [
            impl,
            [
                'x86-64',
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0],
                    [tailcall, "rt_w1x_f32_scale_sse", dp, pv, n, sc64]
                ],
                [tailcall, "rt_w1x_f32_scale_avx", dp, pv, n, sc64]
            ],
            [aarch64, [tailcall, "rt_w1x_f32_scale_sse", dp, pv, n, sc64]],
            [
                portable,
                [
                    'let',
                    [
                        [d, ptr, ['i64->ptr', dp]],
                        [x, ptr, ['i64->ptr', pv]],
                        [sc, f32, ['f64->f32', sc64]],
                        [k, i64, [shr, n, 2]]
                    ],
                    [
                        while,
                        ['>', k, 0],
                        [store, f32, d, 0, ['f32-mul', [load, f32, x, 0], sc]],
                        [store, f32, d, 4, ['f32-mul', [load, f32, x, 4], sc]],
                        [store, f32, d, 8, ['f32-mul', [load, f32, x, 8], sc]],
                        [store, f32, d, 12, ['f32-mul', [load, f32, x, 12], sc]],
                        ['set!', d, ['ptr+', d, 16]],
                        ['set!', x, ['ptr+', x, 16]],
                        ['set!', k, ['-', k, 1]]
                    ],
                    ['set!', k, ['and', n, 3]],
                    [
                        while,
                        ['>', k, 0],
                        [store, f32, d, 0, ['f32-mul', [load, f32, x, 0], sc]],
                        ['set!', d, ['ptr+', d, 4]],
                        ['set!', x, ['ptr+', x, 4]],
                        ['set!', k, ['-', k, 1]]
                    ],
                    [ret]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f32_vec_scale",
        [[v, val], [s, val]],
        '->',
        [val],
        [
            'let',
            [[wv, i64, ['val->i64', v]]],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wv, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wv, 5]], 0], 248], 88]
                ],
                [progn, ['call-void', "rt_err_not_f32v", wv], [ret, [nil]]]
            ],
            [
                'let*',
                [
                    [sc, f32, ['bits->f32', [call, "rt_w1d_val_to_f32_bits", s]]],
                    [n, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', v], 5]], 8]],
                    [totb, i64, ['and', ['+', ['+', 16, ['*', n, 4]], 7], -8]]
                ],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', n, 1]]],
                [
                    'let*',
                    [[p, i64, [call, "rt_alloc", totb]], [pp, ptr, ['i64->ptr', p]]],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 88]],
                    [store, i64, pp, 8, n],
                    ['if', ['>', n, 0], [store, i64, pp, ['-', totb, 8], 0]],
                    [
                        'call-void',
                        "rt_w1d_f32_scale_lanes",
                        ['+', p, 16],
                        ['+', ['val->i64', v], 11],
                        n,
                        ['f32->f64', sc]
                    ],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_f32_vec_dot",
        [[a, val], [b, val]],
        '->',
        [val],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wa, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wa, 5]], 0], 248], 88]
                ],
                [progn, ['call-void', "rt_err_not_f32v", wa], [ret, [nil]]]
            ],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wb, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wb, 5]], 0], 248], 88]
                ],
                [progn, ['call-void', "rt_err_not_f32v", wb], [ret, [nil]]]
            ],
            [
                'let*',
                [
                    [na, i64, [load, i64, ['i64->ptr', ['-', wa, 5]], 8]],
                    [nb, i64, [load, i64, ['i64->ptr', ['-', wb, 5]], 8]]
                ],
                ['if', ['!=', na, nb], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', na, 1]]],
                [
                    'let',
                    [
                        [has_avx, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0]],
                        [acc, f64, [f, 0.0]]
                    ],
                    [
                        'if',
                        ['>=', na, 32768],
                        [
                            'let*',
                            [
                                [ch, i64, ['and', [shr, na, 2], -16]],
                                [c0, f64, [call, "rt_w1d_f32_red_chunk", a, b, 0, ch, has_avx, 1]],
                                [c1, f64, [call, "rt_w1d_f32_red_chunk", a, b, ch, ch, has_avx, 1]],
                                [c2, f64, [call, "rt_w1d_f32_red_chunk", a, b, ['*', ch, 2], ch, has_avx, 1]],
                                [s3, i64, ['*', ch, 3]],
                                [c3, f64, [call, "rt_w1d_f32_red_chunk", a, b, s3, ['-', na, s3], has_avx, 1]]
                            ],
                            ['set!', acc, [fadd, [fadd, c0, c1], [fadd, c2, c3]]]
                        ],
                        ['set!', acc, [call, "rt_w1d_f32_red_chunk", a, b, 0, na, has_avx, 1]]
                    ],
                    [tailcall, "rt_f64_box", acc]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_i32_vecp",
        [[x, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', x]]],
            ['if', ['!=', ['and', w, 7], 5], [ret, [nil]]],
            [ret, ['if', ['==', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 184], [true], [nil]]]
        ]
    ],
    [
        routine,
        "rt_b_i32_vec_len",
        [[v, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_i32v_val", w]],
            [
                'let',
                [[vp, ptr, ['i64->ptr', ['-', w, 5]]]],
                ['if', ['!=', ['and', [load, i64, vp, 0], 248], 184], [tailcall, "rt_w1d_err_not_i32v_val", w]],
                [ret, ['fix-word', [shl, [load, i64, vp, 8], 3]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_i32_vec_make",
        [[n_v, val], [init, val]],
        '->',
        [val],
        [
            'let',
            [[wn, i64, ['val->i64', n_v]]],
            ['if', ['!=', ['and', wn, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
            [
                'let',
                [[n, i64, [sar, wn, 3]]],
                [
                    'if',
                    ['or', ['<', n, 0], ['>', n, 134217724]],
                    [progn, ['call-void', "rt_err_vsz", 134217724], [ret, [nil]]]
                ],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', n, 1]]],
                [
                    'let*',
                    [
                        [iv, i32, [trunc, i32, [call, "rt_w1d_val_to_i32", init]]],
                        [totb, i64, ['and', ['+', ['+', 16, ['*', n, 4]], 7], -8]],
                        [p, i64, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', p]],
                        [i, i64, 0]
                    ],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 184]],
                    [store, i64, pp, 8, n],
                    ['if', ['>', n, 0], [store, i64, pp, ['-', totb, 8], 0]],
                    [while, ['<', i, n], [storex, i32, pp, i, 4, 16, iv], ['set!', i, ['+', i, 1]]],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_i32_vec_from_list",
        [[lst, val]],
        '->',
        [val],
        [
            'let',
            [[cur, val, lst], [n, i64, 0]],
            [
                while,
                ['==', ['and', ['val->i64', cur], 7], 1],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 1]],
                ['set!', n, ['+', n, 1]],
                ['if', ['>', n, 134217724], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
            ],
            ['if', ['!=', ['val->i64', cur], 7], [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]],
            [
                'let*',
                [
                    [totb, i64, ['and', ['+', ['+', 16, ['*', n, 4]], 7], -8]],
                    [p, i64, [call, "rt_alloc", totb]],
                    [pp, ptr, ['i64->ptr', p]],
                    [c2, val, lst],
                    [i, i64, 0]
                ],
                [store, i64, pp, 0, ['or', [shl, totb, 8], 184]],
                [store, i64, pp, 8, n],
                ['if', ['>', n, 0], [store, i64, pp, ['-', totb, 8], 0]],
                [
                    while,
                    ['<', i, n],
                    [
                        'let*',
                        [
                            [cp, ptr, ['i64->ptr', ['-', ['val->i64', c2], 1]]],
                            [el, val, [load, val, cp, 8]],
                            [tl, val, [load, val, cp, 16]],
                            [iv, i32, [trunc, i32, [call, "rt_w1d_val_to_i32", el]]]
                        ],
                        [storex, i32, ['i64->ptr', p], i, 4, 16, iv],
                        ['set!', c2, tl],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_i32_vec_ref",
        [[v, val], [idx, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_i32v_val", w]],
            [
                'let',
                [[ov, ptr, ['i64->ptr', ['-', w, 5]]]],
                ['if', ['!=', ['and', [load, i64, ov, 0], 248], 184], [tailcall, "rt_w1d_err_not_i32v_val", w]],
                [
                    'let',
                    [[wi, i64, ['val->i64', idx]]],
                    ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let',
                        [[n, i64, [load, i64, ov, 8]], [i, i64, [sar, wi, 3]]],
                        ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                        ['if', ['u>=', i, n], [tailcall, "rt_prim_oob_val"]],
                        [ret, ['fix-word', [shl, [sext, i64, [loadx, i32, ov, i, 4, 16]], 3]]]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_i32_vec_set_slow",
        [[v, val], [i, i64], [iv, i32]],
        '->',
        [val],
        [
            'let',
            [[n, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', v], 5]], 8]]],
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', [shr, n, 6], 1]]],
            [
                'let*',
                [
                    [totb, i64, ['and', ['+', ['+', 16, [shl, n, 2]], 7], -8]],
                    [p, i64, [call, "rt_alloc", totb]],
                    [ov, i64, ['-', ['val->i64', v], 5]]
                ],
                [memcpy, ['i64->ptr', p], ['i64->ptr', ov], totb],
                [storex, i32, ['i64->ptr', p], i, 4, 16, iv],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_i32_vec_set",
        [[v, val], [idx, val], [val_v, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_i32v_val", w]],
            [
                'let',
                [[ov, i64, ['-', w, 5]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ov], 0], 248], 184],
                    [tailcall, "rt_w1d_err_not_i32v_val", w]
                ],
                [
                    'let',
                    [[wi, i64, ['val->i64', idx]]],
                    ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let',
                        [[n, i64, [load, i64, ['i64->ptr', ov], 8]], [i, i64, [sar, wi, 3]]],
                        ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                        ['if', ['u>=', i, n], [tailcall, "rt_prim_oob_val"]],
                        [
                            'let',
                            [[wv, i64, ['val->i64', val_v]]],
                            [
                                'if',
                                ['!=', ['and', wv, 7], 0],
                                [
                                    'if',
                                    ['==', ['and', wv, 7], 6],
                                    [tailcall, "rt_w1d_err_i32_rng_val"],
                                    [tailcall, "rt_w1d_err_not_num_val"]
                                ]
                            ],
                            [
                                'let',
                                [[iv, i64, [sar, wv, 3]]],
                                ['if', ['or', ['<', iv, -2147483648], ['>', iv, 2147483647]], [tailcall, "rt_w1d_err_i32_rng_val"]],
                                [
                                    'if',
                                    ['!=', ['tc-load', sandbox], 2],
                                    [
                                        'let*',
                                        [
                                            [totb, i64, ['and', ['+', ['+', 16, [shl, n, 2]], 7], -8]],
                                            [cur, i64, ['hp-get']],
                                            [lim, i64, ['hl-get']],
                                            [nxt, i64, ['+', cur, totb]]
                                        ],
                                        [
                                            'if',
                                            ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                                            [
                                                progn,
                                                ['hp-set', nxt],
                                                [memcpy, ['i64->ptr', cur], ['i64->ptr', ov], totb],
                                                [storex, i32, ['i64->ptr', cur], i, 4, 16, [trunc, i32, iv]],
                                                [ret, ['i64->val', ['or', cur, 5]]]
                                            ]
                                        ]
                                    ]
                                ],
                                [tailcall, "rt_w1d_i32_vec_set_slow", v, i, [trunc, i32, iv]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_fbip_i32_vec_set",
        [[v, val], [idx, val], [val_v, val]],
        '->',
        [val],
        [attrs, noguard],
        ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_b_i32_vec_set", v, idx, val_v]],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_i32v_val", w]],
            [
                'let',
                [[ov, i64, ['-', w, 5]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ov], 0], 248], 184],
                    [tailcall, "rt_w1d_err_not_i32v_val", w]
                ],
                [
                    'let*',
                    [
                        [ns, i64, ['tc-load', 'nursery-start']],
                        [ab, i64, ['tc-load', 'arena-base']],
                        [ne, i64, ['tc-load', 'nursery-end']],
                        [lo, i64, [select, ['u<', ns, ab], ab, ns]]
                    ],
                    ['if', ['or', ['u<', ov, lo], ['u>=', ov, ne]], [tailcall, "rt_b_i32_vec_set", v, idx, val_v]],
                    [
                        'let',
                        [[wi, i64, ['val->i64', idx]]],
                        ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                        [
                            'let',
                            [[n, i64, [load, i64, ['i64->ptr', ov], 8]], [i, i64, [sar, wi, 3]]],
                            ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                            ['if', ['u>=', i, n], [tailcall, "rt_prim_oob_val"]],
                            [
                                'let',
                                [[wv, i64, ['val->i64', val_v]]],
                                ['if', ['!=', ['and', wv, 7], 0], [tailcall, "rt_w1d_err_i32_rng_val"]],
                                [
                                    'let',
                                    [[iv, i64, [sar, wv, 3]]],
                                    ['if', ['or', ['<', iv, -2147483648], ['>', iv, 2147483647]], [tailcall, "rt_w1d_err_i32_rng_val"]],
                                    [storex, i32, ['i64->ptr', ov], i, 4, 16, [trunc, i32, iv]],
                                    [ret, v]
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
        "rt_w1d_i32_sum_lanes",
        [[p, i64], [n, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [
            impl,
            [
                'x86-64',
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0],
                    [tailcall, "rt_w1x_i32_sum_avx", p, n]
                ],
                [
                    'let',
                    [[c, ptr, ['i64->ptr', p]], [i, i64, 0], [n4, i64, ['and', n, -4]], [s, i64, 0]],
                    [
                        while,
                        ['<', i, n4],
                        [
                            'set!',
                            s,
                            [
                                '+',
                                s,
                                [
                                    '+',
                                    ['+', [sext, i64, [loadx, i32, c, i, 4, 0]], [sext, i64, [loadx, i32, c, i, 4, 4]]],
                                    ['+', [sext, i64, [loadx, i32, c, i, 4, 8]], [sext, i64, [loadx, i32, c, i, 4, 12]]]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 4]]
                    ],
                    [
                        while,
                        ['<', i, n],
                        ['set!', s, ['+', s, [sext, i64, [loadx, i32, c, i, 4, 0]]]],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, s]
                ]
            ],
            [aarch64, [tailcall, "rt_w1x_i32_sum_avx", p, n]],
            [
                portable,
                [
                    'let',
                    [[c, ptr, ['i64->ptr', p]], [i, i64, 0], [n4, i64, ['and', n, -4]], [s, i64, 0]],
                    [
                        while,
                        ['<', i, n4],
                        [
                            'set!',
                            s,
                            [
                                '+',
                                s,
                                [
                                    '+',
                                    ['+', [sext, i64, [loadx, i32, c, i, 4, 0]], [sext, i64, [loadx, i32, c, i, 4, 4]]],
                                    ['+', [sext, i64, [loadx, i32, c, i, 4, 8]], [sext, i64, [loadx, i32, c, i, 4, 12]]]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 4]]
                    ],
                    [
                        while,
                        ['<', i, n],
                        ['set!', s, ['+', s, [sext, i64, [loadx, i32, c, i, 4, 0]]]],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, s]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_i32_vec_sum",
        [[v, val]],
        '->',
        [val],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [progn, ['call-void', "rt_err_not_i32v", w], [ret, [nil]]]],
            [
                'let',
                [[ov, i64, ['-', w, 5]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ov], 0], 248], 184],
                    [progn, ['call-void', "rt_err_not_i32v", w], [ret, [nil]]]
                ],
                [
                    'let',
                    [[n, i64, [load, i64, ['i64->ptr', ov], 8]]],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', n, 1]]],
                    [tailcall, "rt_w1d_i64_to_val", [call, "rt_w1d_i32_sum_lanes", ['+', ['val->i64', v], 11], n]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_i32_add_lanes",
        [[dp, i64], [pa, i64], [pb, i64], [n, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            impl,
            [
                'x86-64',
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0],
                    [tailcall, "rt_w1x_i32_add_sse", dp, pa, pb, n]
                ],
                [tailcall, "rt_w1x_i32_add_avx", dp, pa, pb, n]
            ],
            [aarch64, [tailcall, "rt_w1x_i32_add_sse", dp, pa, pb, n]],
            [
                portable,
                [
                    'let',
                    [
                        [d, ptr, ['i64->ptr', dp]],
                        [x, ptr, ['i64->ptr', pa]],
                        [y, ptr, ['i64->ptr', pb]],
                        [i, i64, 0],
                        [n2, i64, ['and', n, -2]]
                    ],
                    [
                        while,
                        ['<', i, n2],
                        [
                            storex,
                            i32,
                            d,
                            i,
                            4,
                            0,
                            [trunc, i32, ['+', [sext, i64, [loadx, i32, x, i, 4, 0]], [sext, i64, [loadx, i32, y, i, 4, 0]]]]
                        ],
                        [
                            storex,
                            i32,
                            d,
                            i,
                            4,
                            4,
                            [trunc, i32, ['+', [sext, i64, [loadx, i32, x, i, 4, 4]], [sext, i64, [loadx, i32, y, i, 4, 4]]]]
                        ],
                        ['set!', i, ['+', i, 2]]
                    ],
                    [
                        'if',
                        ['<', i, n],
                        [
                            storex,
                            i32,
                            d,
                            i,
                            4,
                            0,
                            [trunc, i32, ['+', [sext, i64, [loadx, i32, x, i, 4, 0]], [sext, i64, [loadx, i32, y, i, 4, 0]]]]
                        ]
                    ],
                    [ret]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_i32_vec_add",
        [[a, val], [b, val]],
        '->',
        [val],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wa, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wa, 5]], 0], 248], 184]
                ],
                [progn, ['call-void', "rt_err_not_i32v", wa], [ret, [nil]]]
            ],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wb, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wb, 5]], 0], 248], 184]
                ],
                [progn, ['call-void', "rt_err_not_i32v", wb], [ret, [nil]]]
            ],
            [
                'let',
                [
                    [na, i64, [load, i64, ['i64->ptr', ['-', wa, 5]], 8]],
                    [nb, i64, [load, i64, ['i64->ptr', ['-', wb, 5]], 8]]
                ],
                ['if', ['!=', na, nb], [progn, ['call-void', "rt_err_i32add_len"], [ret, [nil]]]],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', na, 1]]],
                [
                    'let*',
                    [
                        [totb, i64, ['and', ['+', ['+', 16, ['*', na, 4]], 7], -8]],
                        [p, i64, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', p]]
                    ],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 184]],
                    [store, i64, pp, 8, na],
                    ['if', ['>', na, 0], [store, i64, pp, ['-', totb, 8], 0]],
                    [
                        'call-void',
                        "rt_w1d_i32_add_lanes",
                        ['+', p, 16],
                        ['+', ['val->i64', a], 11],
                        ['+', ['val->i64', b], 11],
                        na
                    ],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_i32_dot_lanes",
        [[pa, i64], [pb, i64], [n, i64], [out, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [[x, ptr, ['i64->ptr', pa]], [y, ptr, ['i64->ptr', pb]], [i, i64, 0], [sh, i64, 0], [sl, i64, 0]],
            [
                while,
                ['<', i, n],
                [
                    'let',
                    [[pr, i64, ['*', [sext, i64, [loadx, i32, x, i, 4, 0]], [sext, i64, [loadx, i32, y, i, 4, 0]]]]],
                    ['set!', sh, ['+', sh, [sar, pr, 32]]],
                    ['set!', sl, ['+', sl, ['and', pr, 4294967295]]]
                ],
                ['set!', i, ['+', i, 1]]
            ],
            [store, i64, ['i64->ptr', out], 0, sh],
            [store, i64, ['i64->ptr', out], 8, sl],
            [ret]
        ]
    ],
    [
        routine,
        "rt_b_i32_vec_dot",
        [[a, val], [b, val]],
        '->',
        [val],
        [
            'let',
            [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wa, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wa, 5]], 0], 248], 184]
                ],
                [progn, ['call-void', "rt_err_not_i32v", wa], [ret, [nil]]]
            ],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wb, 7], 5],
                    ['!=', ['and', [load, i64, ['i64->ptr', ['-', wb, 5]], 0], 248], 184]
                ],
                [progn, ['call-void', "rt_err_not_i32v", wb], [ret, [nil]]]
            ],
            [
                'let*',
                [
                    [na, i64, [load, i64, ['i64->ptr', ['-', wa, 5]], 8]],
                    [nb, i64, [load, i64, ['i64->ptr', ['-', wb, 5]], 8]]
                ],
                ['if', ['!=', na, nb], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', na, 1]]],
                [
                    'let',
                    [[hs, ptr, [alloca, 16]]],
                    [
                        'call-void',
                        "rt_w1d_i32_dot_lanes",
                        ['+', ['val->i64', a], 11],
                        ['+', ['val->i64', b], 11],
                        na,
                        ['ptr->i64', hs]
                    ],
                    [
                        'let*',
                        [
                            [sh, i64, [load, i64, hs, 0]],
                            [sl, i64, [load, i64, hs, 8]],
                            [lo, i64, ['+', [shl, sh, 32], sl]],
                            [hi, i64, ['+', [sar, sh, 32], ['if', ['u<', lo, sl], 1, 0]]]
                        ],
                        [tailcall, "rt_w1d_i128_to_val", lo, hi]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_u8_vecp",
        [[x, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', x]]],
            ['if', ['!=', ['and', w, 7], 5], [ret, [nil]]],
            [ret, ['if', ['==', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 248], [true], [nil]]]
        ]
    ],
    [
        routine,
        "rt_b_u8_vec_len",
        [[v, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", w]],
            [
                'let',
                [[vp, ptr, ['i64->ptr', ['-', w, 5]]]],
                ['if', ['!=', ['and', [load, i64, vp, 0], 248], 248], [tailcall, "rt_w1d_err_not_u8v_val", w]],
                [ret, ['fix-word', [shl, [load, i64, vp, 8], 3]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_u8_vec_make",
        [[n_v, val], [init, val]],
        '->',
        [val],
        [
            'let',
            [[wn, i64, ['val->i64', n_v]]],
            ['if', ['!=', ['and', wn, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
            [
                'let',
                [[n, i64, [sar, wn, 3]]],
                [
                    'if',
                    ['or', ['<', n, 0], ['>', n, 268435456]],
                    [progn, ['call-void', "rt_err_vsz", 268435456], [ret, [nil]]]
                ],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', [shr, n, 3], 1]]],
                [
                    'let*',
                    [
                        [bv, i8, [trunc, i8, [call, "rt_w1d_val_to_u8", init]]],
                        [totb, i64, ['and', ['+', ['+', 16, n], 7], -8]],
                        [p, i64, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', p]]
                    ],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 248]],
                    [store, i64, pp, 8, n],
                    [
                        'if',
                        ['>', n, 0],
                        [progn, [store, i64, pp, ['-', totb, 8], 0], [memset, ['i64->ptr', ['+', p, 16]], bv, n]]
                    ],
                    [ret, ['i64->val', ['or', p, 5]]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_u8_vec_from_list",
        [[lst, val]],
        '->',
        [val],
        [
            'let',
            [[cur, val, lst], [n, i64, 0]],
            [
                while,
                ['==', ['and', ['val->i64', cur], 7], 1],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 1]],
                ['set!', n, ['+', n, 1]],
                ['if', ['>', n, 268435456], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
            ],
            ['if', ['!=', ['val->i64', cur], 7], [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]],
            [
                'let*',
                [
                    [totb, i64, ['and', ['+', ['+', 16, n], 7], -8]],
                    [p, i64, [call, "rt_alloc", totb]],
                    [pp, ptr, ['i64->ptr', p]],
                    [c2, val, lst],
                    [i, i64, 0]
                ],
                [store, i64, pp, 0, ['or', [shl, totb, 8], 248]],
                [store, i64, pp, 8, n],
                ['if', ['>', n, 0], [store, i64, pp, ['-', totb, 8], 0]],
                [
                    while,
                    ['<', i, n],
                    [
                        'let*',
                        [
                            [cp, ptr, ['i64->ptr', ['-', ['val->i64', c2], 1]]],
                            [el, val, [load, val, cp, 8]],
                            [tl, val, [load, val, cp, 16]],
                            [bv, i8, [trunc, i8, [call, "rt_w1d_val_to_u8", el]]]
                        ],
                        [storex, i8, ['i64->ptr', p], i, 1, 16, bv],
                        ['set!', c2, tl],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_u8_vec_ref",
        [[v, val], [idx, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", w]],
            [
                'let',
                [[ov, ptr, ['i64->ptr', ['-', w, 5]]]],
                ['if', ['!=', ['and', [load, i64, ov, 0], 248], 248], [tailcall, "rt_w1d_err_not_u8v_val", w]],
                [
                    'let',
                    [[wi, i64, ['val->i64', idx]]],
                    ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let',
                        [[n, i64, [load, i64, ov, 8]], [i, i64, [sar, wi, 3]]],
                        ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                        ['if', ['u>=', i, n], [tailcall, "rt_prim_oob_val"]],
                        [ret, ['fix-word', [shl, [zext, i64, [loadx, i8, ov, i, 1, 16]], 3]]]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_u8_vec_set_slow",
        [[v, val], [i, i64], [bv, i8]],
        '->',
        [val],
        [
            'let',
            [[n, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', v], 5]], 8]]],
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', [shr, n, 6], 1]]],
            [
                'let*',
                [
                    [totb, i64, ['and', ['+', ['+', 16, n], 7], -8]],
                    [p, i64, [call, "rt_alloc", totb]],
                    [ov, i64, ['-', ['val->i64', v], 5]]
                ],
                [memcpy, ['i64->ptr', p], ['i64->ptr', ov], totb],
                [storex, i8, ['i64->ptr', p], i, 1, 16, bv],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_u8_vec_set",
        [[v, val], [idx, val], [val_v, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", w]],
            [
                'let',
                [[ov, i64, ['-', w, 5]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ov], 0], 248], 248],
                    [tailcall, "rt_w1d_err_not_u8v_val", w]
                ],
                [
                    'let',
                    [[wi, i64, ['val->i64', idx]]],
                    ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let',
                        [[n, i64, [load, i64, ['i64->ptr', ov], 8]], [i, i64, [sar, wi, 3]]],
                        ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                        ['if', ['u>=', i, n], [tailcall, "rt_prim_oob_val"]],
                        [
                            'let',
                            [[wv, i64, ['val->i64', val_v]]],
                            [
                                'if',
                                ['!=', ['and', wv, 7], 0],
                                [
                                    'if',
                                    ['==', ['and', wv, 7], 6],
                                    [tailcall, "rt_w1d_err_u8_rng_val"],
                                    [tailcall, "rt_w1d_err_not_num_val"]
                                ]
                            ],
                            [
                                'let',
                                [[bv, i64, [sar, wv, 3]]],
                                ['if', ['u>', bv, 255], [tailcall, "rt_w1d_err_u8_rng_val"]],
                                [
                                    'if',
                                    ['!=', ['tc-load', sandbox], 2],
                                    [
                                        'let*',
                                        [
                                            [totb, i64, ['and', ['+', ['+', 16, n], 7], -8]],
                                            [cur, i64, ['hp-get']],
                                            [lim, i64, ['hl-get']],
                                            [nxt, i64, ['+', cur, totb]]
                                        ],
                                        [
                                            'if',
                                            ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                                            [
                                                progn,
                                                ['hp-set', nxt],
                                                [memcpy, ['i64->ptr', cur], ['i64->ptr', ov], totb],
                                                [storex, i8, ['i64->ptr', cur], i, 1, 16, [trunc, i8, bv]],
                                                [ret, ['i64->val', ['or', cur, 5]]]
                                            ]
                                        ]
                                    ]
                                ],
                                [tailcall, "rt_w1d_u8_vec_set_slow", v, i, [trunc, i8, bv]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_fbip_u8_vec_set",
        [[v, val], [idx, val], [val_v, val]],
        '->',
        [val],
        [attrs, noguard],
        ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_b_u8_vec_set", v, idx, val_v]],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", w]],
            [
                'let',
                [[ov, i64, ['-', w, 5]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ov], 0], 248], 248],
                    [tailcall, "rt_w1d_err_not_u8v_val", w]
                ],
                [
                    'let*',
                    [
                        [ns, i64, ['tc-load', 'nursery-start']],
                        [ab, i64, ['tc-load', 'arena-base']],
                        [ne, i64, ['tc-load', 'nursery-end']],
                        [lo, i64, [select, ['u<', ns, ab], ab, ns]]
                    ],
                    ['if', ['or', ['u<', ov, lo], ['u>=', ov, ne]], [tailcall, "rt_b_u8_vec_set", v, idx, val_v]],
                    [
                        'let',
                        [[wi, i64, ['val->i64', idx]]],
                        ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                        [
                            'let',
                            [[n, i64, [load, i64, ['i64->ptr', ov], 8]], [i, i64, [sar, wi, 3]]],
                            ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                            ['if', ['u>=', i, n], [tailcall, "rt_prim_oob_val"]],
                            [
                                'let',
                                [[wv, i64, ['val->i64', val_v]]],
                                ['if', ['!=', ['and', wv, 7], 0], [tailcall, "rt_w1d_err_u8_rng_val"]],
                                [
                                    'let',
                                    [[bv, i64, [sar, wv, 3]]],
                                    ['if', ['u>', bv, 255], [tailcall, "rt_w1d_err_u8_rng_val"]],
                                    [storex, i8, ['i64->ptr', ov], i, 1, 16, [trunc, i8, bv]],
                                    [ret, v]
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
        "rt_w1d_u8_sum_lanes",
        [[p, i64], [n, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let',
            [[c, ptr, ['i64->ptr', p]], [nw, i64, [shr, n, 3]], [tot, i64, 0]],
            [
                while,
                ['>', nw, 0],
                [
                    'let',
                    [[blk, i64, ['if', ['u<', nw, 128], nw, 128]], [ln, i64, 0]],
                    ['set!', nw, ['-', nw, blk]],
                    [
                        while,
                        ['>', blk, 0],
                        [
                            'let',
                            [[w, i64, [load, i64, c, 0]]],
                            [
                                'set!',
                                ln,
                                ['+', ln, ['+', ['and', w, 71777214294589695], ['and', [shr, w, 8], 71777214294589695]]]
                            ]
                        ],
                        ['set!', c, ['ptr+', c, 8]],
                        ['set!', blk, ['-', blk, 1]]
                    ],
                    [
                        'let',
                        [[l2, i64, ['+', ['and', ln, 281470681808895], ['and', [shr, ln, 16], 281470681808895]]]],
                        ['set!', tot, ['+', tot, ['+', ['and', l2, 4294967295], [shr, l2, 32]]]]
                    ]
                ]
            ],
            [
                'let',
                [[r, i64, ['and', n, 7]]],
                [
                    while,
                    ['>', r, 0],
                    ['set!', tot, ['+', tot, [zext, i64, [load, i8, c, 0]]]],
                    ['set!', c, ['ptr+', c, 1]],
                    ['set!', r, ['-', r, 1]]
                ]
            ],
            [ret, tot]
        ]
    ],
    [
        routine,
        "rt_b_u8_vec_sum",
        [[v, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [progn, ['call-void', "rt_err_not_u8v", w], [ret, [nil]]]],
            [
                'let',
                [[ov, i64, ['-', w, 5]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ov], 0], 248], 248],
                    [progn, ['call-void', "rt_err_not_u8v", w], [ret, [nil]]]
                ],
                [
                    'let',
                    [[n, i64, [load, i64, ['i64->ptr', ov], 8]]],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', [shr, n, 3], 1]]],
                    [ret, ['fix-word', [shl, [call, "rt_w1d_u8_sum_lanes", ['+', ['val->i64', v], 11], n], 3]]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_b_u8_vec_find",
        [[v, val], [bv, val], [start, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]], [wb, i64, ['val->i64', bv]], [ws, i64, ['val->i64', start]]],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', w, 7], 5],
                    ['!=', ['and', wb, 7], 0],
                    ['!=', ['and', ws, 7], 0],
                    ['==', ['tc-load', sandbox], 2]
                ],
                [tailcall, "rt_w1d_u8_vec_find_full", v, bv, start]
            ],
            [
                'let',
                [[ov, i64, ['-', w, 5]], [target, i64, [sar, wb, 3]], [si, i64, [sar, ws, 3]]],
                [
                    'if',
                    ['or', ['!=', ['and', [load, i64, ['i64->ptr', ov], 0], 248], 248], ['u>', target, 255]],
                    [tailcall, "rt_w1d_u8_vec_find_full", v, bv, start]
                ],
                [
                    'let',
                    [[n, i64, [load, i64, ['i64->ptr', ov], 8]]],
                    ['if', ['or', ['<', si, 0], ['>', si, n]], [tailcall, "rt_w1d_u8_vec_find_full", v, bv, start]],
                    [tailcall, "rt_w1d_find_byte_words", ['i64->ptr', ['+', ov, 16]], si, n, target]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_u8_vec_find_full",
        [[v, val], [bv, val], [start, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [progn, ['call-void', "rt_err_not_u8v", w], [ret, [nil]]]],
            [
                'let',
                [[ov, i64, ['-', w, 5]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ov], 0], 248], 248],
                    [progn, ['call-void', "rt_err_not_u8v", w], [ret, [nil]]]
                ],
                [
                    'let*',
                    [[target, i64, [call, "rt_w1d_val_to_u8", bv]], [ws, i64, ['val->i64', start]]],
                    ['if', ['!=', ['and', ws, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    [
                        'let',
                        [[n, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', v], 5]], 8]], [si, i64, [sar, ws, 3]]],
                        ['if', ['or', ['<', si, 0], ['>', si, n]], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                        [
                            'if',
                            ['==', ['tc-load', sandbox], 2],
                            ['call-void', "rt_w1d_sb_charge", ['+', [shr, ['-', n, si], 3], 1]]
                        ],
                        [
                            'let',
                            [[idx, i64, [call, "rt_w1d_find_byte_raw", ['+', ['-', ['val->i64', v], 5], 16], n, si, target]]],
                            [ret, ['fix-word', [shl, idx, 3]]]
                        ]
                    ]
                ]
            ]
        ]
    ]
]].

%% Returns Wave 1 Data raw byte-buffer routines for little-endian integer packing/patching,
%% word-at-a-time byte scanning, whitespace/atom skipping, and binary file output.
xa_air_rt_w1d_bytes_routines() ->
    [
        [
            routine,
            "rt_b_bytes_byte",
            [[x, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [w, i64, ['val->i64', x]],
                    [n, i64, ['if', ['==', ['and', w, 7], 0], [sar, w, 3], [call, "rt_w1d_val_to_low_u64", x]]],
                    [b, i64, ['and', n, 255]],
                    [tbl, i64, ['val->i64', [data, "rt_d_byte_strs"]]]
                ],
                [ret, ['i64->val', ['or', ['+', tbl, ['*', b, 24]], 2]]]
            ]
        ],
        [
            routine,
            "rt_b_bytes_u32",
            [[x, val]],
            '->',
            [val],
            [
                'let*',
                [
                    [w, i64, ['val->i64', x]],
                    [v, i64, ['if', ['==', ['and', w, 7], 0], [sar, w, 3], [call, "rt_w1d_val_to_low_u64", x]]],
                    [p, i64, [call, "rt_alloc", 24]],
                    [pp, ptr, ['i64->ptr', p]]
                ],
                [store, i64, pp, 0, 6160],
                [store, i64, pp, 8, 4],
                [store, i64, pp, 16, ['and', v, 4294967295]],
                [ret, ['i64->val', ['or', p, 2]]]
            ]
        ],
        [
            routine,
            "rt_b_bytes_u64",
            [[x, val]],
            '->',
            [val],
            [
                'let*',
                [
                    [w, i64, ['val->i64', x]],
                    [v, i64, ['if', ['==', ['and', w, 7], 0], [sar, w, 3], [call, "rt_w1d_val_to_low_u64", x]]],
                    [p, i64, [call, "rt_alloc", 32]],
                    [pp, ptr, ['i64->ptr', p]]
                ],
                [store, i64, pp, 0, 8208],
                [store, i64, pp, 8, 8],
                [store, i64, pp, 16, v],
                [store, i64, pp, 24, 0],
                [ret, ['i64->val', ['or', p, 2]]]
            ]
        ],
        [
            routine,
            "rt_b_bytes_concat",
            [[lst, val]],
            '->',
            [val],
            [tailcall, "rt_b_string_join", lst, [data, "rt_d_empty"]]
        ],
        [
            routine,
            "rt_b_bytes_u32_at",
            [[s, val], [off, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [wo, i64, ['val->i64', off]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                ['if', ['!=', ['and', wo, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                [
                    'let',
                    [[o, i64, [sar, wo, 3]], [slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                    [
                        'if',
                        ['or', ['<', o, 0], ['>=', o, slen], ['<', ['-', slen, o], 4]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [[u, i64, [zext, i64, [load, i32, ['i64->ptr', ['+', ['-', ws, 2], ['+', 16, o]]], 0]]]],
                        [ret, ['fix-word', [shl, u, 3]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_u64_at",
            [[s, val], [off, val]],
            '->',
            [val],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [wo, i64, ['val->i64', off]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                ['if', ['!=', ['and', wo, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                [
                    'let',
                    [[o, i64, [sar, wo, 3]], [slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                    [
                        'if',
                        ['or', ['<', o, 0], ['>=', o, slen], ['<', ['-', slen, o], 8]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [[u, i64, [load, i64, ['i64->ptr', ['+', ['-', ws, 2], ['+', 16, o]]], 0]]],
                        [tailcall, "rt_w1d_u64_to_val", u]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_i64_at",
            [[s, val], [off, val]],
            '->',
            [val],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [wo, i64, ['val->i64', off]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                ['if', ['!=', ['and', wo, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                [
                    'let',
                    [[o, i64, [sar, wo, 3]], [slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                    [
                        'if',
                        ['or', ['<', o, 0], ['>=', o, slen], ['<', ['-', slen, o], 8]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [[v, i64, [load, i64, ['i64->ptr', ['+', ['-', ws, 2], ['+', 16, o]]], 0]]],
                        [tailcall, "rt_w1d_i64_to_val", v]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_patch_u32",
            [[s, val], [off, val], [val_v, val]],
            '->',
            [val],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [wo, i64, ['val->i64', off]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                ['if', ['!=', ['and', wo, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                [
                    'let',
                    [[o, i64, [sar, wo, 3]], [slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                    [
                        'if',
                        ['or', ['<', o, 0], ['>=', o, slen], ['>', ['+', o, 4], slen]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, slen, 6]]],
                    [
                        'let*',
                        [
                            [wv, i64, ['val->i64', val_v]],
                            [uv, i64, ['if', ['==', ['and', wv, 7], 0], [sar, wv, 3], [call, "rt_w1d_val_to_low_u64", val_v]]],
                            [out, val, [call, "rt_str_alloc", slen]],
                            [oo, i64, ['-', ['val->i64', out], 2]],
                            [os, i64, ['-', ['val->i64', s], 2]]
                        ],
                        [memcpy, ['i64->ptr', ['+', oo, 16]], ['i64->ptr', ['+', os, 16]], slen],
                        [store, i32, ['i64->ptr', ['+', ['+', oo, 16], o]], 0, [trunc, i32, uv]],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_find_byte_words",
            [[sp, ptr], [start, i64], [slen, i64], [target, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                impl,
                [
                    'x86-64',
                    [
                        'if',
                        [
                            'and',
                            ['>=', ['-', slen, start], 64],
                            ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]
                        ],
                        [tailcall, "rt_w1x_find_byte_avx", sp, start, slen, target]
                    ],
                    [tailcall, "rt_w1x_find_byte_sse", sp, start, slen, target]
                ],
                [
                    aarch64,
                    ['if', ['>=', ['-', slen, start], 16], [tailcall, "rt_w1x_find_byte_sse", sp, start, slen, target]],
                    [
                        'let*',
                        [
                            [pos, i64, start],
                            [lim, i64, ['-', slen, 8]],
                            [ones, i64, 72340172838076673],
                            [highs, i64, -9187201950435737472],
                            [pat, i64, ['*', target, ones]]
                        ],
                        [
                            while,
                            ['<=', pos, lim],
                            [
                                'let*',
                                [
                                    [x, i64, ['xor', [load, i64, sp, pos], pat]],
                                    [hz, i64, ['and', ['and', ['-', x, ones], ['xor', x, -1]], highs]]
                                ],
                                ['if', ['!=', hz, 0], [ret, ['fix-word', [shl, ['+', pos, [shr, [ctz, hz], 3]], 3]]]],
                                ['set!', pos, ['+', pos, 8]]
                            ]
                        ],
                        [
                            while,
                            ['<', pos, slen],
                            ['if', ['==', [zext, i64, [load, i8, sp, pos]], target], [ret, ['fix-word', [shl, pos, 3]]]],
                            ['set!', pos, ['+', pos, 1]]
                        ],
                        [ret, ['i64->val', -8]]
                    ]
                ],
                [
                    portable,
                    [
                        'let*',
                        [
                            [pos, i64, start],
                            [lim, i64, ['-', slen, 8]],
                            [ones, i64, 72340172838076673],
                            [highs, i64, -9187201950435737472],
                            [pat, i64, ['*', target, ones]]
                        ],
                        [
                            while,
                            ['<=', pos, lim],
                            [
                                'let*',
                                [
                                    [x, i64, ['xor', [load, i64, sp, pos], pat]],
                                    [hz, i64, ['and', ['and', ['-', x, ones], ['xor', x, -1]], highs]]
                                ],
                                ['if', ['!=', hz, 0], [ret, ['fix-word', [shl, ['+', pos, [shr, [ctz, hz], 3]], 3]]]],
                                ['set!', pos, ['+', pos, 8]]
                            ]
                        ],
                        [
                            while,
                            ['<', pos, slen],
                            ['if', ['==', [zext, i64, [load, i8, sp, pos]], target], [ret, ['fix-word', [shl, pos, 3]]]],
                            ['set!', pos, ['+', pos, 1]]
                        ],
                        [ret, ['i64->val', -8]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_find_byte",
            [[s, val], [start, val], [byte_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [wstart, i64, ['val->i64', start]], [wb, i64, ['val->i64', byte_v]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', ws, 7], 2],
                        ['!=', ['and', wstart, 7], 0],
                        ['<', wstart, 0],
                        ['!=', ['and', wb, 7], 0],
                        ['==', ['tc-load', sandbox], 2]
                    ],
                    [tailcall, "rt_w1d_bytes_find_byte_full", s, start, byte_v]
                ],
                [
                    'let',
                    [
                        [pos, i64, [sar, wstart, 3]],
                        [slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        [target, i64, ['and', [sar, wb, 3], 255]]
                    ],
                    ['if', ['>=', pos, slen], [ret, ['i64->val', -8]]],
                    ['if', ['==', [zext, i64, [load, i8, ['i64->ptr', ws], ['+', pos, 14]]], target], [ret, start]],
                    [tailcall, "rt_w1d_find_byte_words", ['i64->ptr', ['+', ws, 14]], ['+', pos, 1], slen, target]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_skip_ws",
            [[s, val], [start, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [wstart, i64, ['val->i64', start]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', ws, 7], 2],
                        ['!=', ['and', wstart, 7], 0],
                        ['<', wstart, 0],
                        ['==', ['tc-load', sandbox], 2]
                    ],
                    [tailcall, "rt_w1d_bytes_skip_ws_full", s, start]
                ],
                [
                    'let',
                    [[pos, i64, [sar, wstart, 3]], [slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                    ['if', ['>=', pos, slen], [ret, ['fix-word', [shl, slen, 3]]]],
                    [
                        'if',
                        [
                            '==',
                            [
                                zext,
                                i64,
                                [
                                    load,
                                    i8,
                                    ['i64->ptr', ['val->i64', [data, "rt_d_lut_ws"]]],
                                    [zext, i64, [load, i8, ['i64->ptr', ws], ['+', pos, 14]]]
                                ]
                            ],
                            0
                        ],
                        [ret, start]
                    ],
                    [tailcall, "rt_w1d_skip_ws_rest", ['i64->ptr', ['+', ws, 14]], ['+', pos, 1], slen]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_skip_ws_rest",
            [[sp, ptr], [pos, i64], [slen, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                impl,
                [
                    'x86-64',
                    [
                        'if',
                        [
                            'and',
                            ['>=', ['-', slen, pos], 32],
                            ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]
                        ],
                        [tailcall, "rt_w1x_skip_ws_avx", sp, pos, slen]
                    ]
                ],
                [aarch64, ['if', ['>=', ['-', slen, pos], 16], [tailcall, "rt_w1x_skip_ws_avx", sp, pos, slen]]]
            ],
            [
                'let',
                [
                    [lut, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_lut_ws"]]]],
                    [lim8, i64, ['-', slen, 7]],
                    [lim4, i64, ['-', slen, 3]]
                ],
                [
                    while,
                    ['and', ['<', pos, lim8], ['==', [load, i64, sp, pos], 2314885530818453536]],
                    ['set!', pos, ['+', pos, 8]]
                ],
                [
                    while,
                    ['<', pos, lim4],
                    [
                        'let',
                        [[c0, i64, [zext, i64, [load, i8, sp, pos]]]],
                        ['if', ['==', [zext, i64, [load, i8, lut, c0]], 0], [ret, ['fix-word', [shl, pos, 3]]]]
                    ],
                    [
                        'let',
                        [[c1, i64, [zext, i64, [load, i8, sp, ['+', pos, 1]]]]],
                        ['if', ['==', [zext, i64, [load, i8, lut, c1]], 0], [ret, ['fix-word', [shl, ['+', pos, 1], 3]]]]
                    ],
                    [
                        'let',
                        [[c2, i64, [zext, i64, [load, i8, sp, ['+', pos, 2]]]]],
                        ['if', ['==', [zext, i64, [load, i8, lut, c2]], 0], [ret, ['fix-word', [shl, ['+', pos, 2], 3]]]]
                    ],
                    [
                        'let',
                        [[c3, i64, [zext, i64, [load, i8, sp, ['+', pos, 3]]]]],
                        ['if', ['==', [zext, i64, [load, i8, lut, c3]], 0], [ret, ['fix-word', [shl, ['+', pos, 3], 3]]]]
                    ],
                    ['set!', pos, ['+', pos, 4]]
                ],
                [
                    while,
                    ['<', pos, slen],
                    [
                        'let',
                        [[c, i64, [zext, i64, [load, i8, sp, pos]]]],
                        ['if', ['==', [zext, i64, [load, i8, lut, c]], 0], [ret, ['fix-word', [shl, pos, 3]]]]
                    ],
                    ['set!', pos, ['+', pos, 1]]
                ],
                [ret, ['fix-word', [shl, slen, 3]]]
            ]
        ],
        [
            routine,
            "rt_b_bytes_scan_atom",
            [[s, val], [start, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [wstart, i64, ['val->i64', start]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', ws, 7], 2],
                        ['!=', ['and', wstart, 7], 0],
                        ['<', wstart, 0],
                        ['==', ['tc-load', sandbox], 2]
                    ],
                    [tailcall, "rt_w1d_bytes_scan_atom_full", s, start]
                ],
                [
                    'let',
                    [[pos, i64, [sar, wstart, 3]], [slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                    ['if', ['>=', pos, slen], [ret, ['fix-word', [shl, slen, 3]]]],
                    [tailcall, "rt_w1d_scan_atom_rest", ['i64->ptr', ['+', ws, 14]], pos, slen]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_scan_atom_rest",
            [[sp, ptr], [pos, i64], [slen, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                impl,
                [
                    'x86-64',
                    [
                        'if',
                        [
                            'and',
                            ['>=', ['-', slen, pos], 32],
                            ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]
                        ],
                        [tailcall, "rt_w1x_scan_atom_avx", sp, pos, slen]
                    ]
                ],
                [aarch64, ['if', ['>=', ['-', slen, pos], 16], [tailcall, "rt_w1x_scan_atom_avx", sp, pos, slen]]]
            ],
            [
                'let',
                [[lut, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_lut_delim"]]]], [lim4, i64, ['-', slen, 3]]],
                [
                    while,
                    ['<', pos, lim4],
                    [
                        'let',
                        [[c0, i64, [zext, i64, [load, i8, sp, pos]]]],
                        ['if', ['!=', [zext, i64, [load, i8, lut, c0]], 0], [ret, ['fix-word', [shl, pos, 3]]]]
                    ],
                    [
                        'let',
                        [[c1, i64, [zext, i64, [load, i8, sp, ['+', pos, 1]]]]],
                        ['if', ['!=', [zext, i64, [load, i8, lut, c1]], 0], [ret, ['fix-word', [shl, ['+', pos, 1], 3]]]]
                    ],
                    [
                        'let',
                        [[c2, i64, [zext, i64, [load, i8, sp, ['+', pos, 2]]]]],
                        ['if', ['!=', [zext, i64, [load, i8, lut, c2]], 0], [ret, ['fix-word', [shl, ['+', pos, 2], 3]]]]
                    ],
                    [
                        'let',
                        [[c3, i64, [zext, i64, [load, i8, sp, ['+', pos, 3]]]]],
                        ['if', ['!=', [zext, i64, [load, i8, lut, c3]], 0], [ret, ['fix-word', [shl, ['+', pos, 3], 3]]]]
                    ],
                    ['set!', pos, ['+', pos, 4]]
                ],
                [
                    while,
                    ['<', pos, slen],
                    [
                        'let',
                        [[c, i64, [zext, i64, [load, i8, sp, pos]]]],
                        ['if', ['!=', [zext, i64, [load, i8, lut, c]], 0], [ret, ['fix-word', [shl, pos, 3]]]]
                    ],
                    ['set!', pos, ['+', pos, 1]]
                ],
                [ret, ['fix-word', [shl, slen, 3]]]
            ]
        ],
        [
            routine,
            "rt_w1d_bytes_find_byte_full",
            [[s, val], [start, val], [byte_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [wstart, i64, ['val->i64', start]], [wb, i64, ['val->i64', byte_v]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'if',
                    ['or', ['!=', ['and', wstart, 7], 0], ['!=', ['and', wb, 7], 0]],
                    [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                ],
                [
                    'let',
                    [
                        [pos, i64, [sar, wstart, 3]],
                        [slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        [target, i64, ['and', [sar, wb, 3], 255]]
                    ],
                    ['if', ['<', pos, 0], ['set!', pos, 0]],
                    ['if', ['>=', pos, slen], [progn, ['call-void', "rt_w1d_sb_charge", 1], [ret, ['i64->val', -8]]]],
                    [
                        'let',
                        [[sp, ptr, ['i64->ptr', ['+', ['-', ws, 2], 16]]]],
                        [
                            'if',
                            ['==', ['tc-load', sandbox], 2],
                            [
                                'let*',
                                [
                                    [tc, i64, ['tc-load', base]],
                                    [f, i64, [load, i64, ['i64->ptr', ['+', tc, 328]], 0]],
                                    [start_pos, i64, pos],
                                    [lim, i64, slen]
                                ],
                                ['if', ['<=', f, 0], [progn, ['call-void', "rt_w1d_sb_charge", 1], [ret, ['i64->val', -8]]]],
                                [
                                    'if',
                                    ['and', ['<=', f, 1048576], ['<', ['+', start_pos, [shl, f, 6]], slen]],
                                    ['set!', lim, ['+', start_pos, [shl, f, 6]]]
                                ],
                                [
                                    while,
                                    ['<', pos, lim],
                                    [
                                        'if',
                                        ['==', [zext, i64, [load, i8, sp, pos]], target],
                                        [
                                            progn,
                                            ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['-', pos, start_pos], 6]]],
                                            [ret, ['fix-word', [shl, pos, 3]]]
                                        ]
                                    ],
                                    ['set!', pos, ['+', pos, 1]]
                                ],
                                [
                                    'if',
                                    ['<', lim, slen],
                                    ['call-void', "rt_w1d_sb_charge", ['+', f, 1]],
                                    ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['-', slen, start_pos], 6]]]
                                ],
                                [ret, ['i64->val', -8]]
                            ]
                        ],
                        ['if', ['==', [zext, i64, [load, i8, sp, pos]], target], [ret, ['fix-word', [shl, pos, 3]]]],
                        ['set!', pos, ['+', pos, 1]],
                        ['if', ['==', pos, slen], [ret, ['i64->val', -8]]],
                        ['if', ['==', [zext, i64, [load, i8, sp, pos]], target], [ret, ['fix-word', [shl, pos, 3]]]],
                        ['set!', pos, ['+', pos, 1]],
                        ['if', ['<=', pos, ['-', slen, 16]], [tailcall, "rt_w1d_find_byte_words", sp, pos, slen, target]],
                        [
                            while,
                            ['<', pos, slen],
                            ['if', ['==', [zext, i64, [load, i8, sp, pos]], target], [ret, ['fix-word', [shl, pos, 3]]]],
                            ['set!', pos, ['+', pos, 1]]
                        ],
                        [ret, ['i64->val', -8]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_bytes_skip_ws_full",
            [[s, val], [start, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [wstart, i64, ['val->i64', start]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                ['if', ['!=', ['and', wstart, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                [
                    'let',
                    [[pos, i64, [sar, wstart, 3]], [slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                    ['if', ['<', pos, 0], ['set!', pos, 0]],
                    [
                        'if',
                        ['>=', pos, slen],
                        [
                            progn,
                            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 1]],
                            [ret, ['fix-word', [shl, slen, 3]]]
                        ]
                    ],
                    [
                        'let',
                        [
                            [sp, ptr, ['i64->ptr', ['+', ['-', ws, 2], 16]]],
                            [lut, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_lut_ws"]]]],
                            [lim8, i64, ['-', slen, 7]],
                            [lim4, i64, ['-', slen, 3]]
                        ],
                        [
                            'if',
                            ['==', ['tc-load', sandbox], 2],
                            [
                                'let*',
                                [
                                    [tc, i64, ['tc-load', base]],
                                    [f, i64, [load, i64, ['i64->ptr', ['+', tc, 328]], 0]],
                                    [start_pos, i64, pos],
                                    [lim, i64, slen]
                                ],
                                [
                                    'if',
                                    ['<=', f, 0],
                                    [progn, ['call-void', "rt_w1d_sb_charge", 1], [ret, ['fix-word', [shl, slen, 3]]]]
                                ],
                                [
                                    'if',
                                    ['and', ['<=', f, 1048576], ['<', ['+', start_pos, [shl, f, 6]], slen]],
                                    ['set!', lim, ['+', start_pos, [shl, f, 6]]]
                                ],
                                [
                                    while,
                                    ['<', pos, lim],
                                    [
                                        'let',
                                        [[c, i64, [zext, i64, [load, i8, sp, pos]]]],
                                        [
                                            'if',
                                            ['==', [zext, i64, [load, i8, lut, c]], 0],
                                            [
                                                progn,
                                                ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['-', pos, start_pos], 6]]],
                                                [ret, ['fix-word', [shl, pos, 3]]]
                                            ]
                                        ]
                                    ],
                                    ['set!', pos, ['+', pos, 1]]
                                ],
                                [
                                    'if',
                                    ['<', lim, slen],
                                    ['call-void', "rt_w1d_sb_charge", ['+', f, 1]],
                                    ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['-', slen, start_pos], 6]]]
                                ],
                                [ret, ['fix-word', [shl, slen, 3]]]
                            ]
                        ],
                        [
                            'if',
                            ['==', [zext, i64, [load, i8, lut, [zext, i64, [load, i8, sp, pos]]]], 0],
                            [ret, ['fix-word', [shl, pos, 3]]]
                        ],
                        ['set!', pos, ['+', pos, 1]],
                        [
                            while,
                            [
                                'and',
                                ['<', pos, lim8],
                                ['==', [load, i64, ['i64->ptr', ['+', ['-', ws, 2], ['+', 16, pos]]], 0], 2314885530818453536]
                            ],
                            ['set!', pos, ['+', pos, 8]]
                        ],
                        [
                            while,
                            ['<', pos, lim4],
                            [
                                'let',
                                [[c0, i64, [zext, i64, [load, i8, sp, pos]]]],
                                ['if', ['==', [zext, i64, [load, i8, lut, c0]], 0], [ret, ['fix-word', [shl, pos, 3]]]]
                            ],
                            [
                                'let',
                                [[c1, i64, [zext, i64, [load, i8, sp, ['+', pos, 1]]]]],
                                ['if', ['==', [zext, i64, [load, i8, lut, c1]], 0], [ret, ['fix-word', [shl, ['+', pos, 1], 3]]]]
                            ],
                            [
                                'let',
                                [[c2, i64, [zext, i64, [load, i8, sp, ['+', pos, 2]]]]],
                                ['if', ['==', [zext, i64, [load, i8, lut, c2]], 0], [ret, ['fix-word', [shl, ['+', pos, 2], 3]]]]
                            ],
                            [
                                'let',
                                [[c3, i64, [zext, i64, [load, i8, sp, ['+', pos, 3]]]]],
                                ['if', ['==', [zext, i64, [load, i8, lut, c3]], 0], [ret, ['fix-word', [shl, ['+', pos, 3], 3]]]]
                            ],
                            ['set!', pos, ['+', pos, 4]]
                        ],
                        [
                            while,
                            ['<', pos, slen],
                            [
                                'let',
                                [[c, i64, [zext, i64, [load, i8, sp, pos]]]],
                                ['if', ['==', [zext, i64, [load, i8, lut, c]], 0], [ret, ['fix-word', [shl, pos, 3]]]]
                            ],
                            ['set!', pos, ['+', pos, 1]]
                        ],
                        [ret, ['fix-word', [shl, slen, 3]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_bytes_scan_atom_full",
            [[s, val], [start, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [wstart, i64, ['val->i64', start]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                ['if', ['!=', ['and', wstart, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                [
                    'let',
                    [[pos, i64, [sar, wstart, 3]], [slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                    ['if', ['<', pos, 0], ['set!', pos, 0]],
                    [
                        'if',
                        ['>=', pos, slen],
                        [progn, ['call-void', "rt_w1d_sb_charge", 1], [ret, ['fix-word', [shl, slen, 3]]]]
                    ],
                    [
                        'let',
                        [
                            [sp, ptr, ['i64->ptr', ['+', ['-', ws, 2], 16]]],
                            [lut, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_lut_delim"]]]]
                        ],
                        [
                            'if',
                            ['==', ['tc-load', sandbox], 2],
                            [
                                'let*',
                                [
                                    [tc, i64, ['tc-load', base]],
                                    [f, i64, [load, i64, ['i64->ptr', ['+', tc, 328]], 0]],
                                    [start_pos, i64, pos],
                                    [lim, i64, slen]
                                ],
                                [
                                    'if',
                                    ['<=', f, 0],
                                    [progn, ['call-void', "rt_w1d_sb_charge", 1], [ret, ['fix-word', [shl, slen, 3]]]]
                                ],
                                [
                                    'if',
                                    ['and', ['<=', f, 1048576], ['<', ['+', start_pos, [shl, f, 6]], slen]],
                                    ['set!', lim, ['+', start_pos, [shl, f, 6]]]
                                ],
                                [
                                    while,
                                    ['<', pos, lim],
                                    [
                                        'let',
                                        [[c, i64, [zext, i64, [load, i8, sp, pos]]]],
                                        [
                                            'if',
                                            ['!=', [zext, i64, [load, i8, lut, c]], 0],
                                            [
                                                progn,
                                                ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['-', pos, start_pos], 6]]],
                                                [ret, ['fix-word', [shl, pos, 3]]]
                                            ]
                                        ]
                                    ],
                                    ['set!', pos, ['+', pos, 1]]
                                ],
                                [
                                    'if',
                                    ['<', lim, slen],
                                    ['call-void', "rt_w1d_sb_charge", ['+', f, 1]],
                                    ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['-', slen, start_pos], 6]]]
                                ],
                                [ret, ['fix-word', [shl, slen, 3]]]
                            ]
                        ],
                        [
                            'let',
                            [[lim4, i64, ['-', slen, 3]]],
                            [
                                while,
                                ['<', pos, lim4],
                                [
                                    'let',
                                    [[c0, i64, [zext, i64, [load, i8, sp, pos]]]],
                                    ['if', ['!=', [zext, i64, [load, i8, lut, c0]], 0], [ret, ['fix-word', [shl, pos, 3]]]]
                                ],
                                [
                                    'let',
                                    [[c1, i64, [zext, i64, [load, i8, sp, ['+', pos, 1]]]]],
                                    ['if', ['!=', [zext, i64, [load, i8, lut, c1]], 0], [ret, ['fix-word', [shl, ['+', pos, 1], 3]]]]
                                ],
                                [
                                    'let',
                                    [[c2, i64, [zext, i64, [load, i8, sp, ['+', pos, 2]]]]],
                                    ['if', ['!=', [zext, i64, [load, i8, lut, c2]], 0], [ret, ['fix-word', [shl, ['+', pos, 2], 3]]]]
                                ],
                                [
                                    'let',
                                    [[c3, i64, [zext, i64, [load, i8, sp, ['+', pos, 3]]]]],
                                    ['if', ['!=', [zext, i64, [load, i8, lut, c3]], 0], [ret, ['fix-word', [shl, ['+', pos, 3], 3]]]]
                                ],
                                ['set!', pos, ['+', pos, 4]]
                            ],
                            [
                                while,
                                ['<', pos, slen],
                                [
                                    'let',
                                    [[c, i64, [zext, i64, [load, i8, sp, pos]]]],
                                    ['if', ['!=', [zext, i64, [load, i8, lut, c]], 0], [ret, ['fix-word', [shl, pos, 3]]]]
                                ],
                                ['set!', pos, ['+', pos, 1]]
                            ],
                            [ret, ['fix-word', [shl, slen, 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_write_file",
            [[data_v, val], [path, val], [mode, val]],
            '->',
            [val],
            ['call-void', "rt_sb_chk_cap", 4],
            [
                'let',
                [[sb, i64, ['tc-load', sandbox]]],
                [
                    'let',
                    [[wp, i64, ['val->i64', path]], [wd, i64, ['val->i64', data_v]], [wm, i64, ['val->i64', mode]]],
                    [
                        'if',
                        ['or', ['!=', ['and', wp, 7], 2], ['!=', ['and', wd, 7], 2]],
                        [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                    ],
                    ['if', ['!=', ['and', wm, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    [
                        'let*',
                        [
                            [plen, i64, [load, i64, ['i64->ptr', ['-', wp, 2]], 8]],
                            [pbuf, i64, ['+', ['-', wp, 2], 16]],
                            [i, i64, 0]
                        ],
                        [
                            while,
                            ['<', i, plen],
                            [
                                'if',
                                ['==', [zext, i64, [load, i8, ['i64->ptr', pbuf], i]], 0],
                                [progn, ['call-void', "rt_err_nul"], [ret, [nil]]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [
                            'let*',
                            [
                                [m, i64, ['and', [sar, wm, 3], 4095]],
                                [oflags, i64, ['if', ['==', sb, 2], 526913, 524865]],
                                [fd, i64, [sys, openat, -100, pbuf, oflags, m]]
                            ],
                            ['if', ['<', fd, 0], [progn, ['call-void', "rt_err_io"], [ret, [nil]]]],
                            [
                                'let',
                                [[tc, i64, ['tc-load', base]]],
                                [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, ['+', fd, 1]],
                                [
                                    'if',
                                    ['==', sb, 2],
                                    [
                                        'let*',
                                        [
                                            [st, ptr, [alloca, 48]],
                                            [src, i64, [call, "rt_w1s_stat_fd", fd, st]],
                                            [st_mode, i64, ['if', ['<', src, 0], 0, [load, i64, st, 0]]]
                                        ],
                                        [
                                            'if',
                                            ['or', ['<', src, 0], ['!=', ['and', st_mode, 61440], 32768]],
                                            [
                                                progn,
                                                [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                                                ['sys-void', close, fd],
                                                ['call-void', "rt_err_io"],
                                                [ret, [nil]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'let*',
                                    [
                                        [dlen, i64, [load, i64, ['i64->ptr', ['-', wd, 2]], 8]],
                                        [dbuf, i64, ['+', ['-', wd, 2], 16]],
                                        [off, i64, 0]
                                    ],
                                    [
                                        while,
                                        ['<', off, dlen],
                                        [
                                            'let',
                                            [[rc, i64, [sys, write, fd, ['+', dbuf, off], ['-', dlen, off]]]],
                                            ['if', ['==', rc, -4], [continue]],
                                            [
                                                'if',
                                                ['<=', rc, 0],
                                                [
                                                    progn,
                                                    [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                                                    ['sys-void', close, fd],
                                                    ['call-void', "rt_err_io"],
                                                    [ret, [nil]]
                                                ]
                                            ],
                                            ['set!', off, ['+', off, rc]]
                                        ]
                                    ],
                                    ['sys-void', fchmod, fd, m],
                                    [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                                    ['sys-void', close, fd],
                                    [ret, [true]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Returns Wave 1 Data streaming SHA-256 (init, block compression, update, final) and HMAC-SHA256 routines.
xa_air_rt_w1d_crypto_routines() ->
    [xa_air_rt_w1d_sha256_block_routine() | [
    [
        routine,
        "rt_w1d_sha256_block",
        [[st, ptr], [blk, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'if',
            ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]], 0], 0],
            [tailcall, "rt_sha256_blocks_shani", st, blk, 1],
            [tailcall, "rt_w1d_sha256_block_scalar", st, blk]
        ]
    ],
    [
        routine,
        "rt_w1d_sha_init",
        [[st, ptr]],
        '->',
        nil,
        [attrs, noguard],
        [memcpy, st, ['i64->ptr', ['val->i64', [data, "rt_d_sha_h0"]]], 32],
        [store, i64, st, 32, 0]
    ],
    [
        routine,
        "rt_w1d_sha_update",
        [[st, ptr], [buf, i64], [n, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let*',
            [
                [tot0, i64, [load, i64, st, 32]],
                [fill, i64, ['and', tot0, 63]],
                [pos, i64, 0],
                [sbuf, i64, ['+', ['ptr->i64', st], 40]]
            ],
            [store, i64, st, 32, ['+', tot0, n]],
            [
                'if',
                ['and', ['>', fill, 0], ['>=', ['+', fill, n], 64]],
                [
                    'let',
                    [[need, i64, ['-', 64, fill]]],
                    [memcpy, ['i64->ptr', ['+', sbuf, fill]], ['i64->ptr', buf], need],
                    ['call-void', "rt_w1d_sha256_block", st, sbuf],
                    ['set!', pos, need],
                    ['set!', fill, 0]
                ]
            ],
            [
                'if',
                ['>', n, pos],
                [
                    'let',
                    [[rem_b, i64, [shr, ['-', n, pos], 6]]],
                    [
                        'if',
                        ['>', rem_b, 0],
                        [
                            'let',
                            [[end_p, i64, ['+', pos, [shl, rem_b, 6]]]],
                            [
                                'if',
                                ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]], 0], 0],
                                [progn, ['call-void', "rt_sha256_blocks_shani", st, ['+', buf, pos], rem_b], ['set!', pos, end_p]],
                                [
                                    while,
                                    ['<', pos, end_p],
                                    ['call-void', "rt_w1d_sha256_block_scalar", st, ['+', buf, pos]],
                                    ['set!', pos, ['+', pos, 64]]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'let',
                [['rem', i64, ['-', n, pos]]],
                [
                    'if',
                    ['>', 'rem', 0],
                    [memcpy, ['i64->ptr', ['+', sbuf, fill]], ['i64->ptr', ['+', buf, pos]], 'rem']
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_sha_final",
        [[st, ptr], [out32, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let*',
            [
                [tot, i64, [load, i64, st, 32]],
                [fill, i64, ['and', tot, 63]],
                [sbuf, i64, ['+', ['ptr->i64', st], 40]],
                [sptr, ptr, ['i64->ptr', sbuf]]
            ],
            [store, i8, sptr, fill, [trunc, i8, 128]],
            ['set!', fill, ['+', fill, 1]],
            [
                'if',
                ['>', fill, 56],
                [
                    progn,
                    ['if', ['<', fill, 64], [memset, ['i64->ptr', ['+', sbuf, fill]], [trunc, i8, 0], ['-', 64, fill]]],
                    ['call-void', "rt_w1d_sha256_block", st, sbuf],
                    ['set!', fill, 0]
                ]
            ],
            ['if', ['<', fill, 56], [memset, ['i64->ptr', ['+', sbuf, fill]], [trunc, i8, 0], ['-', 56, fill]]],
            [store, i64, sptr, 56, [bswap64, [shl, tot, 3]]],
            ['call-void', "rt_w1d_sha256_block", st, sbuf],
            [
                'let',
                [[op, ptr, ['i64->ptr', out32]]],
                [store, i32, op, 0, [bswap32, [load, i32, st, 0]]],
                [store, i32, op, 4, [bswap32, [load, i32, st, 4]]],
                [store, i32, op, 8, [bswap32, [load, i32, st, 8]]],
                [store, i32, op, 12, [bswap32, [load, i32, st, 12]]],
                [store, i32, op, 16, [bswap32, [load, i32, st, 16]]],
                [store, i32, op, 20, [bswap32, [load, i32, st, 20]]],
                [store, i32, op, 24, [bswap32, [load, i32, st, 24]]],
                [store, i32, op, 28, [bswap32, [load, i32, st, 28]]]
            ]
        ]
    ],
    [
        routine,
        "rt_sha256_raw",
        [[msg_ptr, i64], [mlen, i64], [out32_ptr, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let*',
            [
                [scratch, ptr, [alloca, 96]],
                [st, ptr, scratch],
                [blk, ptr, ['ptr+', scratch, 32]],
                [h0p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha_h0"]]]],
                [shani, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]], 0]],
                [pos, i64, 0]
            ],
            [store, i64, st, 0, [load, i64, h0p, 0]],
            [store, i64, st, 8, [load, i64, h0p, 8]],
            [store, i64, st, 16, [load, i64, h0p, 16]],
            [store, i64, st, 24, [load, i64, h0p, 24]],
            [
                'if',
                ['>=', mlen, 64],
                [
                    'let',
                    [[nblks, i64, [shr, mlen, 6]]],
                    [
                        'if',
                        ['!=', shani, 0],
                        [progn, ['call-void', "rt_sha256_blocks_shani", st, msg_ptr, nblks], ['set!', pos, [shl, nblks, 6]]],
                        [
                            'let',
                            [[end_p, i64, [shl, nblks, 6]]],
                            [
                                while,
                                ['<', pos, end_p],
                                ['call-void', "rt_w1d_sha256_block_scalar", st, ['+', msg_ptr, pos]],
                                ['set!', pos, ['+', pos, 64]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'let',
                [['rem', i64, ['-', mlen, pos]], [mptr, ptr, ['i64->ptr', ['+', msg_ptr, pos]]], [i, i64, 0]],
                [
                    while,
                    ['<=', ['+', i, 8], 'rem'],
                    [store, i64, blk, i, [load, i64, mptr, i]],
                    ['set!', i, ['+', i, 8]]
                ],
                [
                    'if',
                    ['>=', 'rem', 56],
                    [
                        progn,
                        [store, i64, blk, 56, 0],
                        [while, ['<', i, 'rem'], [store, i8, blk, i, [load, i8, mptr, i]], ['set!', i, ['+', i, 1]]],
                        [store, i8, blk, 'rem', [trunc, i8, 128]],
                        [
                            'if',
                            ['!=', shani, 0],
                            ['call-void', "rt_sha256_blocks_shani", st, ['ptr->i64', blk], 1],
                            ['call-void', "rt_w1d_sha256_block_scalar", st, ['ptr->i64', blk]]
                        ],
                        [store, i64, blk, 0, 0],
                        [store, i64, blk, 8, 0],
                        [store, i64, blk, 16, 0],
                        [store, i64, blk, 24, 0],
                        [store, i64, blk, 32, 0],
                        [store, i64, blk, 40, 0],
                        [store, i64, blk, 48, 0]
                    ],
                    [
                        progn,
                        ['let', [[z, i64, i]], [while, ['<', z, 56], [store, i64, blk, z, 0], ['set!', z, ['+', z, 8]]]],
                        [while, ['<', i, 'rem'], [store, i8, blk, i, [load, i8, mptr, i]], ['set!', i, ['+', i, 1]]],
                        [store, i8, blk, 'rem', [trunc, i8, 128]]
                    ]
                ],
                [store, i64, blk, 56, [bswap64, [shl, mlen, 3]]],
                [
                    'if',
                    ['!=', shani, 0],
                    ['call-void', "rt_sha256_blocks_shani", st, ['ptr->i64', blk], 1],
                    ['call-void', "rt_w1d_sha256_block_scalar", st, ['ptr->i64', blk]]
                ]
            ],
            [
                'let',
                [[op, ptr, ['i64->ptr', out32_ptr]]],
                [store, i32, op, 0, [bswap32, [load, i32, st, 0]]],
                [store, i32, op, 4, [bswap32, [load, i32, st, 4]]],
                [store, i32, op, 8, [bswap32, [load, i32, st, 8]]],
                [store, i32, op, 12, [bswap32, [load, i32, st, 12]]],
                [store, i32, op, 16, [bswap32, [load, i32, st, 16]]],
                [store, i32, op, 20, [bswap32, [load, i32, st, 20]]],
                [store, i32, op, 24, [bswap32, [load, i32, st, 24]]],
                [store, i32, op, 28, [bswap32, [load, i32, st, 28]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_sha256",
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
                    'let',
                    [[slen0, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                    ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, slen0, 6]]]
                ]
            ],
            [
                'let*',
                [
                    [out, val, [call, "rt_str_alloc", 32]],
                    [os, i64, ['-', ['val->i64', s], 2]],
                    [slen, i64, [load, i64, ['i64->ptr', os], 8]],
                    [oo, i64, ['-', ['val->i64', out], 2]]
                ],
                ['call-void', "rt_sha256_raw", ['+', os, 16], slen, ['+', oo, 16]],
                [ret, out]
            ]
        ]
    ],
    [
        routine,
        "rt_hmac_sha256_raw",
        [[kp, i64], [klen, i64], [mp, i64], [mlen, i64], [outp, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let*',
            [
                [scratch, ptr, [alloca, 288]],
                [st, ptr, scratch],
                [ipad, ptr, ['ptr+', scratch, 32]],
                [mblk, ptr, ['ptr+', scratch, 96]],
                [opad, ptr, ['ptr+', scratch, 160]],
                [ob, ptr, ['ptr+', scratch, 224]],
                [h0p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha_h0"]]]],
                [shani, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]], 0]]
            ],
            [
                'if',
                ['==', klen, 32],
                [
                    'let*',
                    [
                        [kptr, ptr, ['i64->ptr', kp]],
                        [k0, i64, [load, i64, kptr, 0]],
                        [k1, i64, [load, i64, kptr, 8]],
                        [k2, i64, [load, i64, kptr, 16]],
                        [k3, i64, [load, i64, kptr, 24]]
                    ],
                    [store, i64, ipad, 0, ['xor', k0, 3906369333256140342]],
                    [store, i64, ipad, 8, ['xor', k1, 3906369333256140342]],
                    [store, i64, ipad, 16, ['xor', k2, 3906369333256140342]],
                    [store, i64, ipad, 24, ['xor', k3, 3906369333256140342]],
                    [store, i64, ipad, 32, 3906369333256140342],
                    [store, i64, ipad, 40, 3906369333256140342],
                    [store, i64, ipad, 48, 3906369333256140342],
                    [store, i64, ipad, 56, 3906369333256140342],
                    [store, i64, opad, 0, ['xor', k0, 6655295901103053916]],
                    [store, i64, opad, 8, ['xor', k1, 6655295901103053916]],
                    [store, i64, opad, 16, ['xor', k2, 6655295901103053916]],
                    [store, i64, opad, 24, ['xor', k3, 6655295901103053916]],
                    [store, i64, opad, 32, 6655295901103053916],
                    [store, i64, opad, 40, 6655295901103053916],
                    [store, i64, opad, 48, 6655295901103053916],
                    [store, i64, opad, 56, 6655295901103053916]
                ],
                [
                    'if',
                    ['>', klen, 64],
                    [
                        progn,
                        ['call-void', "rt_sha256_raw", kp, klen, ['ptr->i64', ipad]],
                        [
                            'let',
                            [
                                [k0, i64, [load, i64, ipad, 0]],
                                [k1, i64, [load, i64, ipad, 8]],
                                [k2, i64, [load, i64, ipad, 16]],
                                [k3, i64, [load, i64, ipad, 24]]
                            ],
                            [store, i64, ipad, 0, ['xor', k0, 3906369333256140342]],
                            [store, i64, ipad, 8, ['xor', k1, 3906369333256140342]],
                            [store, i64, ipad, 16, ['xor', k2, 3906369333256140342]],
                            [store, i64, ipad, 24, ['xor', k3, 3906369333256140342]],
                            [store, i64, ipad, 32, 3906369333256140342],
                            [store, i64, ipad, 40, 3906369333256140342],
                            [store, i64, ipad, 48, 3906369333256140342],
                            [store, i64, ipad, 56, 3906369333256140342],
                            [store, i64, opad, 0, ['xor', k0, 6655295901103053916]],
                            [store, i64, opad, 8, ['xor', k1, 6655295901103053916]],
                            [store, i64, opad, 16, ['xor', k2, 6655295901103053916]],
                            [store, i64, opad, 24, ['xor', k3, 6655295901103053916]],
                            [store, i64, opad, 32, 6655295901103053916],
                            [store, i64, opad, 40, 6655295901103053916],
                            [store, i64, opad, 48, 6655295901103053916],
                            [store, i64, opad, 56, 6655295901103053916]
                        ]
                    ],
                    [
                        'let',
                        [[kptr, ptr, ['i64->ptr', kp]], [i, i64, 0]],
                        [
                            while,
                            ['<=', ['+', i, 8], klen],
                            [store, i64, ipad, i, [load, i64, kptr, i]],
                            ['set!', i, ['+', i, 8]]
                        ],
                        ['let', [[z, i64, i]], [while, ['<', z, 64], [store, i64, ipad, z, 0], ['set!', z, ['+', z, 8]]]],
                        [while, ['<', i, klen], [store, i8, ipad, i, [load, i8, kptr, i]], ['set!', i, ['+', i, 1]]],
                        [
                            'let',
                            [[j, i64, 0]],
                            [
                                while,
                                ['<', j, 8],
                                [
                                    'let',
                                    [[kw, i64, [loadx, i64, ipad, j, 8, 0]]],
                                    [storex, i64, ipad, j, 8, 0, ['xor', kw, 3906369333256140342]],
                                    [storex, i64, opad, j, 8, 0, ['xor', kw, 6655295901103053916]]
                                ],
                                ['set!', j, ['+', j, 1]]
                            ]
                        ]
                    ]
                ]
            ],
            [store, i64, st, 0, [load, i64, h0p, 0]],
            [store, i64, st, 8, [load, i64, h0p, 8]],
            [store, i64, st, 16, [load, i64, h0p, 16]],
            [store, i64, st, 24, [load, i64, h0p, 24]],
            [
                'if',
                ['<', mlen, 56],
                [
                    'let',
                    [[mptr, ptr, ['i64->ptr', mp]], [i, i64, 0]],
                    [
                        while,
                        ['<=', ['+', i, 8], mlen],
                        [store, i64, mblk, i, [load, i64, mptr, i]],
                        ['set!', i, ['+', i, 8]]
                    ],
                    ['let', [[z, i64, i]], [while, ['<', z, 56], [store, i64, mblk, z, 0], ['set!', z, ['+', z, 8]]]],
                    [while, ['<', i, mlen], [store, i8, mblk, i, [load, i8, mptr, i]], ['set!', i, ['+', i, 1]]],
                    [store, i8, mblk, mlen, [trunc, i8, 128]],
                    [store, i64, mblk, 56, [bswap64, [shl, ['+', 64, mlen], 3]]],
                    [
                        'if',
                        ['!=', shani, 0],
                        ['call-void', "rt_sha256_blocks_shani", st, ['ptr->i64', ipad], 2],
                        [
                            progn,
                            ['call-void', "rt_w1d_sha256_block_scalar", st, ['ptr->i64', ipad]],
                            ['call-void', "rt_w1d_sha256_block_scalar", st, ['ptr->i64', mblk]]
                        ]
                    ]
                ],
                [
                    progn,
                    [
                        'if',
                        ['!=', shani, 0],
                        ['call-void', "rt_sha256_blocks_shani", st, ['ptr->i64', ipad], 1],
                        ['call-void', "rt_w1d_sha256_block_scalar", st, ['ptr->i64', ipad]]
                    ],
                    [
                        'let',
                        [[pos, i64, 0]],
                        [
                            'if',
                            ['>=', mlen, 64],
                            [
                                'let',
                                [[nblks, i64, [shr, mlen, 6]]],
                                [
                                    'if',
                                    ['!=', shani, 0],
                                    [progn, ['call-void', "rt_sha256_blocks_shani", st, mp, nblks], ['set!', pos, [shl, nblks, 6]]],
                                    [
                                        'let',
                                        [[end_p, i64, [shl, nblks, 6]]],
                                        [
                                            while,
                                            ['<', pos, end_p],
                                            ['call-void', "rt_w1d_sha256_block_scalar", st, ['+', mp, pos]],
                                            ['set!', pos, ['+', pos, 64]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [['rem', i64, ['-', mlen, pos]], [mptr, ptr, ['i64->ptr', ['+', mp, pos]]], [i, i64, 0]],
                            [
                                while,
                                ['<=', ['+', i, 8], 'rem'],
                                [store, i64, mblk, i, [load, i64, mptr, i]],
                                ['set!', i, ['+', i, 8]]
                            ],
                            [
                                'if',
                                ['>=', 'rem', 56],
                                [
                                    progn,
                                    [store, i64, mblk, 56, 0],
                                    [while, ['<', i, 'rem'], [store, i8, mblk, i, [load, i8, mptr, i]], ['set!', i, ['+', i, 1]]],
                                    [store, i8, mblk, 'rem', [trunc, i8, 128]],
                                    [
                                        'if',
                                        ['!=', shani, 0],
                                        ['call-void', "rt_sha256_blocks_shani", st, ['ptr->i64', mblk], 1],
                                        ['call-void', "rt_w1d_sha256_block_scalar", st, ['ptr->i64', mblk]]
                                    ],
                                    [store, i64, mblk, 0, 0],
                                    [store, i64, mblk, 8, 0],
                                    [store, i64, mblk, 16, 0],
                                    [store, i64, mblk, 24, 0],
                                    [store, i64, mblk, 32, 0],
                                    [store, i64, mblk, 40, 0],
                                    [store, i64, mblk, 48, 0]
                                ],
                                [
                                    progn,
                                    ['let', [[z, i64, i]], [while, ['<', z, 56], [store, i64, mblk, z, 0], ['set!', z, ['+', z, 8]]]],
                                    [while, ['<', i, 'rem'], [store, i8, mblk, i, [load, i8, mptr, i]], ['set!', i, ['+', i, 1]]],
                                    [store, i8, mblk, 'rem', [trunc, i8, 128]]
                                ]
                            ],
                            [store, i64, mblk, 56, [bswap64, [shl, ['+', 64, mlen], 3]]],
                            [
                                'if',
                                ['!=', shani, 0],
                                ['call-void', "rt_sha256_blocks_shani", st, ['ptr->i64', mblk], 1],
                                ['call-void', "rt_w1d_sha256_block_scalar", st, ['ptr->i64', mblk]]
                            ]
                        ]
                    ]
                ]
            ],
            [store, i32, ob, 0, [bswap32, [load, i32, st, 0]]],
            [store, i32, ob, 4, [bswap32, [load, i32, st, 4]]],
            [store, i32, ob, 8, [bswap32, [load, i32, st, 8]]],
            [store, i32, ob, 12, [bswap32, [load, i32, st, 12]]],
            [store, i32, ob, 16, [bswap32, [load, i32, st, 16]]],
            [store, i32, ob, 20, [bswap32, [load, i32, st, 20]]],
            [store, i32, ob, 24, [bswap32, [load, i32, st, 24]]],
            [store, i32, ob, 28, [bswap32, [load, i32, st, 28]]],
            [store, i64, ob, 32, 128],
            [store, i64, ob, 40, 0],
            [store, i64, ob, 48, 0],
            [store, i64, ob, 56, 844424930131968],
            [store, i64, st, 0, [load, i64, h0p, 0]],
            [store, i64, st, 8, [load, i64, h0p, 8]],
            [store, i64, st, 16, [load, i64, h0p, 16]],
            [store, i64, st, 24, [load, i64, h0p, 24]],
            [
                'if',
                ['!=', shani, 0],
                ['call-void', "rt_sha256_blocks_shani", st, ['ptr->i64', opad], 2],
                [
                    progn,
                    ['call-void', "rt_w1d_sha256_block_scalar", st, ['ptr->i64', opad]],
                    ['call-void', "rt_w1d_sha256_block_scalar", st, ['ptr->i64', ob]]
                ]
            ],
            [
                'let',
                [[op, ptr, ['i64->ptr', outp]]],
                [store, i32, op, 0, [bswap32, [load, i32, st, 0]]],
                [store, i32, op, 4, [bswap32, [load, i32, st, 4]]],
                [store, i32, op, 8, [bswap32, [load, i32, st, 8]]],
                [store, i32, op, 12, [bswap32, [load, i32, st, 12]]],
                [store, i32, op, 16, [bswap32, [load, i32, st, 16]]],
                [store, i32, op, 20, [bswap32, [load, i32, st, 20]]],
                [store, i32, op, 24, [bswap32, [load, i32, st, 24]]],
                [store, i32, op, 28, [bswap32, [load, i32, st, 28]]]
            ]
        ]
    ],
    [
        routine,
        "rt_b_hmac_sha256",
        [[key, val], [msg, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[wk, i64, ['val->i64', key]], [wm, i64, ['val->i64', msg]]],
            [
                'if',
                ['or', ['!=', ['and', wk, 7], 2], ['!=', ['and', wm, 7], 2]],
                [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
            ],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [
                    'let*',
                    [
                        [klen0, i64, [load, i64, ['i64->ptr', ['-', wk, 2]], 8]],
                        [mlen0, i64, [load, i64, ['i64->ptr', ['-', wm, 2]], 8]],
                        [kcost, i64, ['if', ['>', klen0, 64], klen0, 0]]
                    ],
                    ['call-void', "rt_w1d_sb_charge", ['+', 2, [shr, ['+', kcost, mlen0], 6]]]
                ]
            ],
            [
                'let*',
                [
                    [out, val, [call, "rt_str_alloc", 32]],
                    [ok, i64, ['-', ['val->i64', key], 2]],
                    [klen, i64, [load, i64, ['i64->ptr', ok], 8]],
                    [om, i64, ['-', ['val->i64', msg], 2]],
                    [mlen, i64, [load, i64, ['i64->ptr', om], 8]],
                    [oo, i64, ['-', ['val->i64', out], 2]]
                ],
                ['call-void', "rt_hmac_sha256_raw", ['+', ok, 16], klen, ['+', om, 16], mlen, ['+', oo, 16]],
                [ret, out]
            ]
        ]
    ]
]].

%% Returns Wave 1 Data upgraded polymorphic routines (equal, len, at, put, format-sexp, str, sym)
%% that override M4a core stubs to handle maps, slices, packed vectors, and BigInts.
xa_air_rt_w1d_poly_routines() ->
    [
        [
            routine,
            "rt_w1d_eq_bytes",
            [[b1, i64], [b2, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', b1, b2], [ret, 1]],
            [
                'if',
                ['>', n, 64],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", [shr, n, 6]]]
            ],
            [
                'let',
                [[p1, ptr, ['i64->ptr', b1]], [p2, ptr, ['i64->ptr', b2]], [i, i64, 0]],
                [
                    while,
                    ['<=', ['+', i, 8], n],
                    ['if', ['!=', [load, i64, p1, i], [load, i64, p2, i]], [ret, 0]],
                    ['set!', i, ['+', i, 8]]
                ],
                [
                    while,
                    ['<', i, n],
                    ['if', ['!=', [zext, i64, [load, i8, p1, i]], [zext, i64, [load, i8, p2, i]]], [ret, 0]],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_w1d_eq_cross_struct",
            [[rs, val], [bv, val], [is_i64, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [rp_i, i64, ['-', ['val->i64', rs], 5]],
                    [bp_i, i64, ['-', ['val->i64', bv], 5]],
                    [hdr, i64, [load, i64, ['i64->ptr', rp_i], 0]],
                    [n, i64, [shr, ['-', [shr, hdr, 8], 8], 3]],
                    [bn, i64, [load, i64, ['i64->ptr', bp_i], 8]]
                ],
                ['if', ['!=', n, bn], [ret, 0]],
                ['if', ['<=', n, 0], [ret, 1]],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', n, 1]]],
                [
                    'let',
                    [
                        [s0, val, [load, val, ['i64->ptr', rp_i], 8]],
                        [v0, val, [loadx, val, ['i64->ptr', bp_i], 0, 8, 16]]
                    ],
                    ['if', ['==', [call, "rt_equal_bool", s0, v0], 0], [ret, 0]]
                ],
                [
                    'let',
                    [[i, i64, 1]],
                    [
                        while,
                        ['<', i, n],
                        [
                            'let*',
                            [
                                [rp_c, i64, ['-', ['val->i64', rs], 5]],
                                [bp_c, i64, ['-', ['val->i64', bv], 5]],
                                [vel, val, [loadx, val, ['i64->ptr', bp_c], i, 8, 16]]
                            ],
                            [
                                'if',
                                ['!=', is_i64, 0],
                                [
                                    'let',
                                    [[rw, i64, [loadx, i64, ['i64->ptr', rp_c], i, 8, 8]], [vw, i64, ['val->i64', vel]]],
                                    [
                                        'if',
                                        ['==', ['and', vw, 7], 0],
                                        ['if', ['!=', rw, [sar, vw, 3]], [ret, 0]],
                                        [
                                            'if',
                                            ['==', ['and', vw, 7], 6],
                                            [
                                                'let*',
                                                [
                                                    [qp, ptr, ['i64->ptr', ['-', vw, 6]]],
                                                    [sn, i64, [load, i64, qp, 8]],
                                                    [nl, i64, [load, i64, qp, 16]]
                                                ],
                                                ['if', ['u>', nl, 2], [ret, 0]],
                                                [
                                                    'let',
                                                    [[mg, i64, ['if', ['>', nl, 0], [zext, i64, [load, i32, qp, 24]], 0]]],
                                                    ['if', ['>', nl, 1], ['set!', mg, ['or', mg, [shl, [zext, i64, [load, i32, qp, 28]], 32]]]],
                                                    [
                                                        'if',
                                                        ['>=', sn, 0],
                                                        ['if', ['or', ['<', mg, 0], ['!=', rw, mg]], [ret, 0]],
                                                        ['if', ['or', ['u>', mg, -9223372036854775808], ['!=', rw, ['-', 0, mg]]], [ret, 0]]
                                                    ]
                                                ]
                                            ],
                                            [ret, 0]
                                        ]
                                    ]
                                ],
                                [
                                    'let',
                                    [[rf, f64, [loadx, f64, ['i64->ptr', rp_c], i, 8, 8]], [vw, i64, ['val->i64', vel]]],
                                    ['if', ['!=', ['and', vw, 7], 5], [ret, 0]],
                                    [
                                        'let',
                                        [[vp, ptr, ['i64->ptr', ['-', vw, 5]]]],
                                        ['if', ['!=', ['and', [load, i64, vp, 0], 248], 216], [ret, 0]],
                                        ['if', ['not', ['f==', rf, [load, f64, vp, 8]]], [ret, 0]]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_eq_ieee_obj",
            [[w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]],
                [ret, ['if', ['or', ['==', sub, 216], ['==', sub, 56], ['==', sub, 88], ['==', sub, 120]], 1, 0]]
            ]
        ],
        [
            routine,
            "rt_w1d_eq_self_kind",
            [[w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tg, i64, ['and', w, 7]]],
                ['if', ['==', tg, 1], [ret, 2]],
                ['if', ['!=', tg, 5], [ret, 0]],
                [
                    'let',
                    [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]],
                    ['if', ['or', ['==', sub, 104], ['==', sub, 168]], [ret, 2]],
                    [tailcall, "rt_w1d_eq_ieee_obj", w]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_key_eq",
            [[a, val], [b, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]], [ta, i64, ['and', wa, 7]]],
                [
                    'if',
                    ['==', wa, wb],
                    [
                        progn,
                        ['if', ['and', ['!=', ta, 1], ['!=', ta, 5]], [ret, 1]],
                        [
                            'if',
                            ['==', ta, 5],
                            [
                                'let',
                                [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', wa, 5]], 0], 248]]],
                                [
                                    'if',
                                    [
                                        'and',
                                        ['!=', sub, 216],
                                        ['!=', sub, 104],
                                        ['!=', sub, 168],
                                        ['!=', sub, 56],
                                        ['!=', sub, 88],
                                        ['!=', sub, 120]
                                    ],
                                    [ret, 1]
                                ]
                            ]
                        ],
                        [tailcall, "rt_equal_bool", a, b]
                    ]
                ],
                [
                    'if',
                    ['or', ['!=', ta, ['and', wb, 7]], ['==', ta, 0], ['==', ta, 3], ['==', ta, 4], ['==', ta, 7]],
                    [ret, 0]
                ],
                [
                    'if',
                    ['and', ['==', ta, 2], ['!=', ['tc-load', sandbox], 2]],
                    [
                        'let*',
                        [
                            [oa, i64, ['-', wa, 2]],
                            [ob, i64, ['-', wb, 2]],
                            [la, i64, [load, i64, ['i64->ptr', oa], 8]],
                            [lb, i64, [load, i64, ['i64->ptr', ob], 8]]
                        ],
                        ['if', ['!=', la, lb], [ret, 0]],
                        [tailcall, "rt_w1d_eq_bytes_raw", ['+', oa, 16], la, ['+', ob, 16], lb]
                    ]
                ],
                [tailcall, "rt_equal_bool", a, b]
            ]
        ],
        [
            routine,
            "rt_w1d_nan_cand",
            [[w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tg, i64, ['and', w, 7]]],
                ['if', ['==', tg, 1], [ret, 1]],
                ['if', ['!=', tg, 5], [ret, 0]],
                [
                    'let*',
                    [[op, ptr, ['i64->ptr', ['-', w, 5]]], [sub, i64, ['and', [load, i64, op, 0], 248]]],
                    [
                        'if',
                        ['==', sub, 216],
                        ['let', [[fv, f64, [load, f64, op, 8]]], [ret, ['if', ['f-ord', fv, fv], 0, 2]]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['==', sub, 56],
                            ['==', sub, 88],
                            ['==', sub, 104],
                            ['==', sub, 120],
                            ['==', sub, 168],
                            ['==', sub, 232]
                        ],
                        [ret, 1]
                    ],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_sb_try_charge",
            [[tc, i64], [cost, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                ['==', [load, i64, ['i64->ptr', ['+', tc, 320]], 0], 2],
                [
                    'let',
                    [[cur, i64, [load, i64, ['i64->ptr', ['+', tc, 328]], 0]]],
                    ['if', ['<', cur, cost], [progn, [store, i64, ['i64->ptr', ['+', tc, 328]], 0, -1], [ret, 0]]],
                    [store, i64, ['i64->ptr', ['+', tc, 328]], 0, ['-', cur, cost]]
                ]
            ],
            [ret, 1]
        ],
        [
            routine,
            "rt_w1d_has_nan_mmap",
            [[tc, i64], [nbytes, i64], [other_bytes, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let',
                [[sb, i64, [load, i64, ['i64->ptr', ['+', tc, 320]], 0]]],
                [
                    'if',
                    ['==', sb, 2],
                    [
                        'let*',
                        [
                            [total, i64, ['+', nbytes, other_bytes]],
                            [cur_hp, i64, ['hp-get']],
                            [sbhp, i64, [load, i64, ['i64->ptr', ['+', tc, 408]], 0]],
                            [used, i64, ['if', ['u>', cur_hp, sbhp], ['-', cur_hp, sbhp], 0]],
                            [mlft, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]]
                        ],
                        [
                            'if',
                            ['or', ['u>', total, 67108864], ['u>', used, mlft], ['u>', total, ['-', mlft, used]]],
                            [ret, 0, 3]
                        ]
                    ]
                ],
                [
                    'let',
                    [[m, i64, [sys, mmap, 0, nbytes, 3, 34, -1, 0]]],
                    ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0, ['if', ['==', sb, 2], 3, 4]]],
                    [ret, m, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_has_nan_v_grow",
            [[tc, i64], [v_ptr, i64], [v_cap, i64], [other_bytes, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'if',
                ['u>=', v_cap, 67108864],
                [ret, 0, ['if', ['==', [load, i64, ['i64->ptr', ['+', tc, 320]], 0], 2], 3, 4]]
            ],
            [
                'let*',
                [
                    [ncap, i64, ['if', ['==', v_cap, 64], 512, [shl, v_cap, 1]]],
                    [nbytes, i64, [shl, ncap, 3]],
                    [old_b, i64, ['if', ['==', v_cap, 64], 0, [shl, v_cap, 3]]]
                ],
                [
                    'let-mv',
                    [[nv, i64], [err, i64]],
                    [call, "rt_w1d_has_nan_mmap", tc, nbytes, ['+', other_bytes, old_b]],
                    ['if', ['!=', err, 0], [ret, 0, err]],
                    [
                        'let',
                        [[nmask, i64, ['-', ncap, 1]], [ri, i64, 0]],
                        [
                            while,
                            ['<', ri, v_cap],
                            [
                                'let',
                                [[ek, i64, [loadx, i64, ['i64->ptr', v_ptr], ri, 8, 0]]],
                                [
                                    'if',
                                    ['!=', ek, 0],
                                    [
                                        'let*',
                                        [
                                            [rk, i64, [shr, ek, 3]],
                                            [rj, i64, ['and', ['*', ['xor', rk, [shr, rk, 30]], -7046029254386353131], nmask]]
                                        ],
                                        [
                                            while,
                                            ['!=', [loadx, i64, ['i64->ptr', nv], rj, 8, 0], 0],
                                            ['set!', rj, ['and', ['+', rj, 1], nmask]]
                                        ],
                                        [storex, i64, ['i64->ptr', nv], rj, 8, 0, ek]
                                    ]
                                ]
                            ],
                            ['set!', ri, ['+', ri, 1]]
                        ]
                    ],
                    ['if', ['!=', v_cap, 64], ['sys-void', munmap, v_ptr, [shl, v_cap, 3]]],
                    [ret, nv, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_has_nan_s_grow",
            [[tc, i64], [s_ptr, i64], [s_cap, i64], [s_len, i64], [other_bytes, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'if',
                ['u>=', s_cap, 67108864],
                [ret, 0, ['if', ['==', [load, i64, ['i64->ptr', ['+', tc, 320]], 0], 2], 3, 4]]
            ],
            [
                'let*',
                [
                    [ncap, i64, ['if', ['==', s_cap, 64], 512, [shl, s_cap, 1]]],
                    [nbytes, i64, [shl, ncap, 3]],
                    [old_b, i64, ['if', ['==', s_cap, 64], 0, [shl, s_cap, 3]]]
                ],
                [
                    'let-mv',
                    [[ns, i64], [err, i64]],
                    [call, "rt_w1d_has_nan_mmap", tc, nbytes, ['+', other_bytes, old_b]],
                    ['if', ['!=', err, 0], [ret, 0, err]],
                    [memcpy, ['i64->ptr', ns], ['i64->ptr', s_ptr], [shl, s_len, 3]],
                    ['if', ['!=', s_cap, 64], ['sys-void', munmap, s_ptr, [shl, s_cap, 3]]],
                    [ret, ns, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_has_nan",
            [[root_w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [slim, i64, [load, i64, ['i64->ptr', ['+', tc, 504]], 0]]],
                [
                    'if',
                    ['and', ['!=', slim, 0], ['u<=', ['fp-get'], slim]],
                    [progn, ['call-void', "rt_sb_stack_err"], [ret, 0]]
                ],
                [
                    'let*',
                    [
                        [v_ptr, i64, ['ptr->i64', [alloca, 512]]],
                        [s_ptr, i64, ['ptr->i64', [alloca, 512]]],
                        [v_cap, i64, 64],
                        [v_len, i64, 0],
                        [s_cap, i64, 64],
                        [s_len, i64, 0],
                        [cur, i64, root_w],
                        [res, i64, 0],
                        [zi, i64, 0]
                    ],
                    [while, ['<', zi, 64], [storex, i64, ['i64->ptr', v_ptr], zi, 8, 0, 0], ['set!', zi, ['+', zi, 1]]],
                    [
                        while,
                        ['==', 1, 1],
                        [
                            'if',
                            ['==', cur, 0],
                            [
                                progn,
                                ['if', ['==', s_len, 0], [break]],
                                ['set!', s_len, ['-', s_len, 1]],
                                ['set!', cur, [loadx, i64, ['i64->ptr', s_ptr], s_len, 8, 0]]
                            ]
                        ],
                        ['if', ['==', [call, "rt_w1d_sb_try_charge", tc, 1], 0], [progn, ['set!', res, 2], [break]]],
                        [
                            'let*',
                            [
                                [mask, i64, ['-', v_cap, 1]],
                                [hk, i64, [shr, cur, 3]],
                                [idx, i64, ['and', ['*', ['xor', hk, [shr, hk, 30]], -7046029254386353131], mask]],
                                [seen, i64, 0]
                            ],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    'let',
                                    [[ek, i64, [loadx, i64, ['i64->ptr', v_ptr], idx, 8, 0]]],
                                    ['if', ['==', ek, cur], [progn, ['set!', seen, 1], [break]]],
                                    ['if', ['==', ek, 0], [break]],
                                    ['set!', idx, ['and', ['+', idx, 1], mask]]
                                ]
                            ],
                            ['if', ['!=', seen, 0], [progn, ['set!', cur, 0], [continue]]],
                            [
                                'if',
                                ['>=', [shl, v_len, 1], v_cap],
                                [
                                    'let',
                                    [[other_b, i64, ['if', ['==', s_cap, 64], 0, [shl, s_cap, 3]]]],
                                    [
                                        'let-mv',
                                        [[nv, i64], [err, i64]],
                                        [call, "rt_w1d_has_nan_v_grow", tc, v_ptr, v_cap, other_b],
                                        ['if', ['!=', err, 0], [progn, ['set!', res, err], [break]]],
                                        ['set!', v_ptr, nv],
                                        ['set!', v_cap, ['if', ['==', v_cap, 64], 512, [shl, v_cap, 1]]],
                                        [
                                            'let',
                                            [[nmask, i64, ['-', v_cap, 1]]],
                                            ['set!', idx, ['and', ['*', ['xor', hk, [shr, hk, 30]], -7046029254386353131], nmask]],
                                            [
                                                while,
                                                ['!=', [loadx, i64, ['i64->ptr', v_ptr], idx, 8, 0], 0],
                                                ['set!', idx, ['and', ['+', idx, 1], nmask]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [storex, i64, ['i64->ptr', v_ptr], idx, 8, 0, cur],
                            ['set!', v_len, ['+', v_len, 1]]
                        ],
                        [
                            'let',
                            [[tg, i64, ['and', cur, 7]]],
                            [
                                'if',
                                ['==', tg, 1],
                                [
                                    'let*',
                                    [
                                        [op, ptr, ['i64->ptr', ['-', cur, 1]]],
                                        [hd, i64, [load, i64, op, 8]],
                                        [tl, i64, [load, i64, op, 16]],
                                        [hc, i64, [call, "rt_w1d_nan_cand", hd]]
                                    ],
                                    ['if', ['==', hc, 2], [progn, ['set!', res, 1], [break]]],
                                    [
                                        'if',
                                        ['==', hc, 1],
                                        [
                                            progn,
                                            [
                                                'if',
                                                ['>=', s_len, s_cap],
                                                [
                                                    'let',
                                                    [[other_b, i64, ['if', ['==', v_cap, 64], 0, [shl, v_cap, 3]]]],
                                                    [
                                                        'let-mv',
                                                        [[ns, i64], [err, i64]],
                                                        [call, "rt_w1d_has_nan_s_grow", tc, s_ptr, s_cap, s_len, other_b],
                                                        ['if', ['!=', err, 0], [progn, ['set!', res, err], [break]]],
                                                        ['set!', s_ptr, ns],
                                                        ['set!', s_cap, ['if', ['==', s_cap, 64], 512, [shl, s_cap, 1]]]
                                                    ]
                                                ]
                                            ],
                                            [storex, i64, ['i64->ptr', s_ptr], s_len, 8, 0, hd],
                                            ['set!', s_len, ['+', s_len, 1]]
                                        ]
                                    ],
                                    [
                                        'let',
                                        [[tc_c, i64, [call, "rt_w1d_nan_cand", tl]]],
                                        ['if', ['==', tc_c, 2], [progn, ['set!', res, 1], [break]]],
                                        ['if', ['==', tc_c, 1], [progn, ['set!', cur, tl], [continue]]]
                                    ],
                                    ['set!', cur, 0],
                                    [continue]
                                ]
                            ],
                            [
                                'if',
                                ['==', tg, 5],
                                [
                                    'let*',
                                    [
                                        [op, ptr, ['i64->ptr', ['-', cur, 5]]],
                                        [hdr, i64, [load, i64, op, 0]],
                                        [sub, i64, ['and', hdr, 248]]
                                    ],
                                    [
                                        'if',
                                        ['==', sub, 216],
                                        [
                                            'let',
                                            [[fv, f64, [load, f64, op, 8]]],
                                            ['if', ['not', ['f-ord', fv, fv]], [progn, ['set!', res, 1], [break]]],
                                            ['set!', cur, 0],
                                            [continue]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', sub, 56],
                                        [
                                            'let',
                                            [[n, i64, [load, i64, op, 8]]],
                                            [
                                                'if',
                                                ['==', [call, "rt_w1d_sb_try_charge", tc, ['+', [shr, n, 3], 1]], 0],
                                                [progn, ['set!', res, 2], [break]]
                                            ],
                                            [
                                                'let',
                                                [[k, i64, 0]],
                                                [
                                                    while,
                                                    ['<', k, n],
                                                    [
                                                        'let',
                                                        [[fv, f64, [loadx, f64, op, k, 8, 16]]],
                                                        ['if', ['not', ['f-ord', fv, fv]], [progn, ['set!', res, 1], [break]]]
                                                    ],
                                                    ['set!', k, ['+', k, 1]]
                                                ]
                                            ],
                                            ['if', ['!=', res, 0], [break]],
                                            ['set!', cur, 0],
                                            [continue]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', sub, 88],
                                        [
                                            'let',
                                            [[n, i64, [load, i64, op, 8]]],
                                            [
                                                'if',
                                                ['==', [call, "rt_w1d_sb_try_charge", tc, ['+', [shr, n, 3], 1]], 0],
                                                [progn, ['set!', res, 2], [break]]
                                            ],
                                            [
                                                'let',
                                                [[k, i64, 0]],
                                                [
                                                    while,
                                                    ['<', k, n],
                                                    [
                                                        'let',
                                                        [[fv, f64, ['f32->f64', [loadx, f32, op, k, 4, 16]]]],
                                                        ['if', ['not', ['f-ord', fv, fv]], [progn, ['set!', res, 1], [break]]]
                                                    ],
                                                    ['set!', k, ['+', k, 1]]
                                                ]
                                            ],
                                            ['if', ['!=', res, 0], [break]],
                                            ['set!', cur, 0],
                                            [continue]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', sub, 120],
                                        [
                                            'let',
                                            [[n, i64, [shr, ['-', [shr, hdr, 8], 16], 3]]],
                                            [
                                                'if',
                                                ['==', [call, "rt_w1d_sb_try_charge", tc, ['+', [shr, n, 3], 1]], 0],
                                                [progn, ['set!', res, 2], [break]]
                                            ],
                                            [
                                                'let*',
                                                [[s0, i64, [load, i64, op, 8]], [sc, i64, [call, "rt_w1d_nan_cand", s0]]],
                                                ['if', ['==', sc, 2], [progn, ['set!', res, 1], [break]]],
                                                [
                                                    'if',
                                                    ['==', sc, 1],
                                                    [
                                                        progn,
                                                        [
                                                            'if',
                                                            ['>=', s_len, s_cap],
                                                            [
                                                                'let',
                                                                [[other_b, i64, ['if', ['==', v_cap, 64], 0, [shl, v_cap, 3]]]],
                                                                [
                                                                    'let-mv',
                                                                    [[ns, i64], [err, i64]],
                                                                    [call, "rt_w1d_has_nan_s_grow", tc, s_ptr, s_cap, s_len, other_b],
                                                                    ['if', ['!=', err, 0], [progn, ['set!', res, err], [break]]],
                                                                    ['set!', s_ptr, ns],
                                                                    ['set!', s_cap, ['if', ['==', s_cap, 64], 512, [shl, s_cap, 1]]]
                                                                ]
                                                            ]
                                                        ],
                                                        [storex, i64, ['i64->ptr', s_ptr], s_len, 8, 0, s0],
                                                        ['set!', s_len, ['+', s_len, 1]]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'let',
                                                [[k, i64, 0]],
                                                [
                                                    while,
                                                    ['<', k, n],
                                                    [
                                                        'let',
                                                        [[fv, f64, [loadx, f64, op, k, 8, 16]]],
                                                        ['if', ['not', ['f-ord', fv, fv]], [progn, ['set!', res, 1], [break]]]
                                                    ],
                                                    ['set!', k, ['+', k, 1]]
                                                ]
                                            ],
                                            ['if', ['!=', res, 0], [break]],
                                            ['set!', cur, 0],
                                            [continue]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', sub, 168],
                                        [
                                            'let',
                                            [[cnt, i64, [load, i64, op, 8]]],
                                            ['if', ['<=', cnt, 0], [progn, ['set!', cur, 0], [continue]]],
                                            [
                                                'let',
                                                [[rh, i64, [load, i64, op, 16]]],
                                                ['if', ['==', rh, 7], [progn, ['set!', cur, 0], [continue]]],
                                                ['set!', cur, rh],
                                                [continue]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['or', ['==', sub, 104], ['==', sub, 232]],
                                        [
                                            'let',
                                            [[n, i64, ['if', ['==', sub, 104], [load, i64, op, 8], [shr, ['-', [shr, hdr, 8], 16], 3]]]],
                                            [
                                                'if',
                                                ['==', [call, "rt_w1d_sb_try_charge", tc, ['+', n, 1]], 0],
                                                [progn, ['set!', res, 2], [break]]
                                            ],
                                            [
                                                'let',
                                                [[k, i64, 0]],
                                                [
                                                    while,
                                                    ['<', k, n],
                                                    [
                                                        'let*',
                                                        [[el, i64, [loadx, i64, op, k, 8, 16]], [ec, i64, [call, "rt_w1d_nan_cand", el]]],
                                                        ['if', ['==', ec, 2], [progn, ['set!', res, 1], [break]]],
                                                        [
                                                            'if',
                                                            ['==', ec, 1],
                                                            [
                                                                progn,
                                                                [
                                                                    'if',
                                                                    ['>=', s_len, s_cap],
                                                                    [
                                                                        'let',
                                                                        [[other_b, i64, ['if', ['==', v_cap, 64], 0, [shl, v_cap, 3]]]],
                                                                        [
                                                                            'let-mv',
                                                                            [[ns, i64], [err, i64]],
                                                                            [call, "rt_w1d_has_nan_s_grow", tc, s_ptr, s_cap, s_len, other_b],
                                                                            ['if', ['!=', err, 0], [progn, ['set!', res, err], [break]]],
                                                                            ['set!', s_ptr, ns],
                                                                            ['set!', s_cap, ['if', ['==', s_cap, 64], 512, [shl, s_cap, 1]]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [storex, i64, ['i64->ptr', s_ptr], s_len, 8, 0, el],
                                                                ['set!', s_len, ['+', s_len, 1]]
                                                            ]
                                                        ]
                                                    ],
                                                    ['set!', k, ['+', k, 1]]
                                                ]
                                            ],
                                            ['if', ['!=', res, 0], [break]],
                                            ['set!', cur, 0],
                                            [continue]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', cur, 0]
                        ]
                    ],
                    ['if', ['!=', v_cap, 64], ['sys-void', munmap, v_ptr, [shl, v_cap, 3]]],
                    ['if', ['!=', s_cap, 64], ['sys-void', munmap, s_ptr, [shl, s_cap, 3]]],
                    ['if', ['==', res, 2], [progn, ['call-void', "rt_sandbox_fuel_err"], [ret, 0]]],
                    ['if', ['==', res, 3], [progn, ['call-void', "rt_sandbox_mem_err"], [ret, 0]]],
                    ['if', ['==', res, 4], [progn, ['call-void', "rt_gc_oom"], [ret, 0]]],
                    [ret, res]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_eq_inner",
            [[a, val], [b, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[ca, val, a], [cb, val, b]],
                [
                    while,
                    ['==', 1, 1],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 1]],
                    [
                        'let',
                        [[wa, i64, ['val->i64', ca]], [wb, i64, ['val->i64', cb]]],
                        [
                            'if',
                            ['==', wa, wb],
                            [
                                'let',
                                [[sk, i64, [call, "rt_w1d_eq_self_kind", wa]]],
                                ['if', ['==', sk, 0], [ret, 1]],
                                ['if', ['==', sk, 2], [ret, ['if', ['==', [call, "rt_w1d_has_nan", wa], 0], 1, 0]]]
                            ]
                        ],
                        [
                            'let',
                            [[ta, i64, ['and', wa, 7]], [tb, i64, ['and', wb, 7]]],
                            ['if', ['!=', ta, tb], [ret, 0]],
                            [
                                'if',
                                ['==', ta, 2],
                                [
                                    'let*',
                                    [
                                        [oa, i64, ['-', wa, 2]],
                                        [ob, i64, ['-', wb, 2]],
                                        [la, i64, [load, i64, ['i64->ptr', oa], 8]],
                                        [lb, i64, [load, i64, ['i64->ptr', ob], 8]]
                                    ],
                                    ['if', ['!=', la, lb], [ret, 0]],
                                    [
                                        'if',
                                        ['==', ['tc-load', sandbox], 2],
                                        [tailcall, "rt_w1d_eq_bytes", ['+', oa, 16], ['+', ob, 16], la],
                                        [tailcall, "rt_w1d_eq_bytes_raw", ['+', oa, 16], la, ['+', ob, 16], lb]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['==', ta, 6],
                                [
                                    'let*',
                                    [
                                        [pa_i, i64, ['-', wa, 6]],
                                        [pb_i, i64, ['-', wb, 6]],
                                        [sa, i64, [load, i64, ['i64->ptr', pa_i], 8]],
                                        [sb, i64, [load, i64, ['i64->ptr', pb_i], 8]],
                                        [na, i64, [load, i64, ['i64->ptr', pa_i], 16]],
                                        [nb, i64, [load, i64, ['i64->ptr', pb_i], 16]]
                                    ],
                                    ['if', ['or', ['!=', sa, sb], ['!=', na, nb]], [ret, 0]],
                                    [
                                        'if',
                                        ['>', na, 8],
                                        ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", [shr, na, 3]]]
                                    ],
                                    [
                                        'let',
                                        [[k, i64, 0]],
                                        [
                                            while,
                                            ['<', k, na],
                                            [
                                                'if',
                                                [
                                                    '!=',
                                                    [zext, i64, [loadx, i32, ['i64->ptr', pa_i], k, 4, 24]],
                                                    [zext, i64, [loadx, i32, ['i64->ptr', pb_i], k, 4, 24]]
                                                ],
                                                [ret, 0]
                                            ],
                                            ['set!', k, ['+', k, 1]]
                                        ],
                                        [ret, 1]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['==', ta, 1],
                                [
                                    'let*',
                                    [
                                        [pa_i, i64, ['-', wa, 1]],
                                        [pb_i, i64, ['-', wb, 1]],
                                        [ha, val, [load, val, ['i64->ptr', pa_i], 8]],
                                        [hb, val, [load, val, ['i64->ptr', pb_i], 8]]
                                    ],
                                    ['if', ['==', [call, "rt_equal_bool", ha, hb], 0], [ret, 0]],
                                    ['set!', ca, [load, val, ['i64->ptr', ['-', ['val->i64', ca], 1]], 16]],
                                    ['set!', cb, [load, val, ['i64->ptr', ['-', ['val->i64', cb], 1]], 16]],
                                    [continue]
                                ]
                            ],
                            [
                                'if',
                                ['==', ta, 5],
                                [
                                    'let*',
                                    [
                                        [pa_i, i64, ['-', wa, 5]],
                                        [pb_i, i64, ['-', wb, 5]],
                                        [hdra, i64, [load, i64, ['i64->ptr', pa_i], 0]],
                                        [hdrb, i64, [load, i64, ['i64->ptr', pb_i], 0]],
                                        [suba, i64, ['and', hdra, 248]],
                                        [subb, i64, ['and', hdrb, 248]]
                                    ],
                                    [
                                        'if',
                                        ['!=', suba, subb],
                                        [
                                            progn,
                                            [
                                                'if',
                                                ['and', ['==', suba, 152], ['==', subb, 104]],
                                                [tailcall, "rt_w1d_eq_cross_struct", ca, cb, 1]
                                            ],
                                            [
                                                'if',
                                                ['and', ['==', suba, 104], ['==', subb, 152]],
                                                [tailcall, "rt_w1d_eq_cross_struct", cb, ca, 1]
                                            ],
                                            [
                                                'if',
                                                ['and', ['==', suba, 120], ['==', subb, 104]],
                                                [tailcall, "rt_w1d_eq_cross_struct", ca, cb, 0]
                                            ],
                                            [
                                                'if',
                                                ['and', ['==', suba, 104], ['==', subb, 120]],
                                                [tailcall, "rt_w1d_eq_cross_struct", cb, ca, 0]
                                            ],
                                            [ret, 0]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', suba, 72],
                                        [ret, ['if', ['==', [load, i64, ['i64->ptr', pa_i], 8], [load, i64, ['i64->ptr', pb_i], 8]], 1, 0]]
                                    ],
                                    [
                                        'if',
                                        ['==', suba, 216],
                                        [ret, ['if', ['f==', [load, f64, ['i64->ptr', pa_i], 8], [load, f64, ['i64->ptr', pb_i], 8]], 1, 0]]
                                    ],
                                    [
                                        'if',
                                        ['==', suba, 200],
                                        [
                                            'let',
                                            [[la, i64, [load, i64, ['i64->ptr', pa_i], 24]], [lb, i64, [load, i64, ['i64->ptr', pb_i], 24]]],
                                            ['if', ['!=', la, lb], [ret, 0]],
                                            [
                                                'let*',
                                                [
                                                    [bsa, val, [load, val, ['i64->ptr', pa_i], 8]],
                                                    [bsb, val, [load, val, ['i64->ptr', pb_i], 8]],
                                                    [oa, i64, ['+', ['+', ['-', ['val->i64', bsa], 2], 16], [load, i64, ['i64->ptr', pa_i], 16]]],
                                                    [ob, i64, ['+', ['+', ['-', ['val->i64', bsb], 2], 16], [load, i64, ['i64->ptr', pb_i], 16]]]
                                                ],
                                                [tailcall, "rt_w1d_eq_bytes", oa, ob, la]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', suba, 168],
                                        [
                                            'let',
                                            [
                                                [ca_cnt, i64, [load, i64, ['i64->ptr', pa_i], 8]],
                                                [cb_cnt, i64, [load, i64, ['i64->ptr', pb_i], 8]]
                                            ],
                                            ['if', ['!=', ca_cnt, cb_cnt], [ret, 0]],
                                            ['if', ['==', ca_cnt, 0], [ret, 1]],
                                            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', ca_cnt, 1]]],
                                            [tailcall, "rt_w1d_hnode_subset", [load, val, ['i64->ptr', pa_i], 16], cb]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', suba, 104],
                                        [
                                            'let',
                                            [[la, i64, [load, i64, ['i64->ptr', pa_i], 8]], [lb, i64, [load, i64, ['i64->ptr', pb_i], 8]]],
                                            ['if', ['!=', la, lb], [ret, 0]],
                                            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', la, 1]]],
                                            [
                                                'let',
                                                [[k, i64, 0]],
                                                [
                                                    while,
                                                    ['<', k, la],
                                                    [
                                                        'let',
                                                        [
                                                            [ea, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', ca], 5]], k, 8, 16]],
                                                            [eb, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', cb], 5]], k, 8, 16]]
                                                        ],
                                                        ['if', ['==', [call, "rt_equal_bool", ea, eb], 0], [ret, 0]]
                                                    ],
                                                    ['set!', k, ['+', k, 1]]
                                                ],
                                                [ret, 1]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', suba, 136],
                                        [
                                            'let',
                                            [[la, i64, [load, i64, ['i64->ptr', pa_i], 8]], [lb, i64, [load, i64, ['i64->ptr', pb_i], 8]]],
                                            ['if', ['!=', la, lb], [ret, 0]],
                                            [tailcall, "rt_w1d_eq_bytes", ['+', pa_i, 16], ['+', pb_i, 16], [shl, la, 3]]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', suba, 56],
                                        [
                                            'let',
                                            [[la, i64, [load, i64, ['i64->ptr', pa_i], 8]], [lb, i64, [load, i64, ['i64->ptr', pb_i], 8]]],
                                            ['if', ['!=', la, lb], [ret, 0]],
                                            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', la, 1]]],
                                            [
                                                'let',
                                                [[k, i64, 0]],
                                                [
                                                    while,
                                                    ['<', k, la],
                                                    [
                                                        'if',
                                                        [
                                                            'not',
                                                            ['f==', [loadx, f64, ['i64->ptr', pa_i], k, 8, 16], [loadx, f64, ['i64->ptr', pb_i], k, 8, 16]]
                                                        ],
                                                        [ret, 0]
                                                    ],
                                                    ['set!', k, ['+', k, 1]]
                                                ],
                                                [ret, 1]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', suba, 88],
                                        [
                                            'let',
                                            [[la, i64, [load, i64, ['i64->ptr', pa_i], 8]], [lb, i64, [load, i64, ['i64->ptr', pb_i], 8]]],
                                            ['if', ['!=', la, lb], [ret, 0]],
                                            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', la, 1]]],
                                            [
                                                'let',
                                                [[k, i64, 0]],
                                                [
                                                    while,
                                                    ['<', k, la],
                                                    [
                                                        'if',
                                                        [
                                                            'not',
                                                            [
                                                                'f==',
                                                                ['f32->f64', [loadx, f32, ['i64->ptr', pa_i], k, 4, 16]],
                                                                ['f32->f64', [loadx, f32, ['i64->ptr', pb_i], k, 4, 16]]
                                                            ]
                                                        ],
                                                        [ret, 0]
                                                    ],
                                                    ['set!', k, ['+', k, 1]]
                                                ],
                                                [ret, 1]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', suba, 184],
                                        [
                                            'let',
                                            [[la, i64, [load, i64, ['i64->ptr', pa_i], 8]], [lb, i64, [load, i64, ['i64->ptr', pb_i], 8]]],
                                            ['if', ['!=', la, lb], [ret, 0]],
                                            [tailcall, "rt_w1d_eq_bytes", ['+', ['-', wa, 5], 16], ['+', ['-', wb, 5], 16], ['*', la, 4]]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', suba, 248],
                                        [
                                            'let',
                                            [[la, i64, [load, i64, ['i64->ptr', pa_i], 8]], [lb, i64, [load, i64, ['i64->ptr', pb_i], 8]]],
                                            ['if', ['!=', la, lb], [ret, 0]],
                                            [tailcall, "rt_w1d_eq_bytes", ['+', ['-', wa, 5], 16], ['+', ['-', wb, 5], 16], la]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['or', ['==', suba, 120], ['==', suba, 152]],
                                        [
                                            progn,
                                            ['if', ['!=', hdra, hdrb], [ret, 0]],
                                            [
                                                'let',
                                                [[n, i64, [shr, ['-', [shr, hdra, 8], 16], 3]]],
                                                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', n, 1]]],
                                                [
                                                    'let',
                                                    [
                                                        [s0a, val, [load, val, ['i64->ptr', ['-', ['val->i64', ca], 5]], 8]],
                                                        [s0b, val, [load, val, ['i64->ptr', ['-', ['val->i64', cb], 5]], 8]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['!=', ['val->i64', s0a], ['val->i64', s0b]],
                                                        ['if', ['==', [call, "rt_equal_bool", s0a, s0b], 0], [ret, 0]]
                                                    ]
                                                ],
                                                [
                                                    'let',
                                                    [[k, i64, 0]],
                                                    [
                                                        while,
                                                        ['<', k, n],
                                                        [
                                                            'let',
                                                            [[pa_c, i64, ['-', ['val->i64', ca], 5]], [pb_c, i64, ['-', ['val->i64', cb], 5]]],
                                                            [
                                                                'if',
                                                                ['==', suba, 120],
                                                                [
                                                                    'if',
                                                                    [
                                                                        'not',
                                                                        ['f==', [loadx, f64, ['i64->ptr', pa_c], k, 8, 16], [loadx, f64, ['i64->ptr', pb_c], k, 8, 16]]
                                                                    ],
                                                                    [ret, 0]
                                                                ],
                                                                [
                                                                    'if',
                                                                    ['!=', [loadx, i64, ['i64->ptr', pa_c], k, 8, 16], [loadx, i64, ['i64->ptr', pb_c], k, 8, 16]],
                                                                    [ret, 0]
                                                                ]
                                                            ]
                                                        ],
                                                        ['set!', k, ['+', k, 1]]
                                                    ],
                                                    [ret, 1]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [ret, 0]
                        ]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w1d_equal_slow",
            [[a, val], [b, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                [
                    'if',
                    ['==', wa, wb],
                    [
                        'let',
                        [[sk, i64, [call, "rt_w1d_eq_self_kind", wa]]],
                        ['if', ['==', sk, 0], [ret, 1]],
                        ['if', ['==', sk, 2], [ret, ['if', ['==', [call, "rt_w1d_has_nan", wa], 0], 1, 0]]]
                    ]
                ]
            ],
            [
                'let',
                [[d, i64, ['+', ['tc-load', 'equal-depth'], 1]]],
                [
                    'if',
                    ['>', d, 512],
                    [progn, ['tc-store', 'equal-depth', 0], ['call-void', "rt_err_depth"], [ret, 0]]
                ],
                ['tc-store', 'equal-depth', d],
                [
                    'let',
                    [[res, i64, [call, "rt_w1d_eq_inner", a, b]]],
                    ['tc-store', 'equal-depth', ['-', d, 1]],
                    [ret, res]
                ]
            ]
        ],
        [
            routine,
            "rt_equal_bool",
            [[a, val], [b, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]], [ta, i64, ['and', wa, 7]]],
                [
                    'if',
                    ['==', wa, wb],
                    [
                        progn,
                        ['if', ['and', ['!=', ta, 1], ['!=', ta, 5]], [ret, 1]],
                        [
                            'if',
                            ['==', ta, 5],
                            [
                                'let',
                                [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', wa, 5]], 0], 248]]],
                                [
                                    'if',
                                    [
                                        'and',
                                        ['!=', sub, 216],
                                        ['!=', sub, 104],
                                        ['!=', sub, 168],
                                        ['!=', sub, 56],
                                        ['!=', sub, 88],
                                        ['!=', sub, 120]
                                    ],
                                    [ret, 1]
                                ]
                            ]
                        ],
                        [tailcall, "rt_w1d_equal_slow", a, b]
                    ]
                ],
                ['if', ['or', ['!=', ta, ['and', wb, 7]], ['==', ta, 0]], [ret, 0]],
                [
                    'if',
                    ['==', ['tc-load', 'equal-depth'], 0],
                    [
                        progn,
                        ['if', ['or', ['==', ta, 3], ['==', ta, 4], ['==', ta, 7]], [ret, 0]],
                        [
                            'if',
                            ['and', ['==', ta, 2], ['!=', ['tc-load', sandbox], 2]],
                            [
                                'let*',
                                [
                                    [oa, i64, ['-', wa, 2]],
                                    [ob, i64, ['-', wb, 2]],
                                    [la, i64, [load, i64, ['i64->ptr', oa], 8]],
                                    [lb, i64, [load, i64, ['i64->ptr', ob], 8]]
                                ],
                                ['if', ['!=', la, lb], [ret, 0]],
                                [tailcall, "rt_w1d_eq_bytes_raw", ['+', oa, 16], la, ['+', ob, 16], lb]
                            ]
                        ]
                    ]
                ],
                [tailcall, "rt_w1d_equal_slow", a, b]
            ]
        ],
        [
            routine,
            "rt_b_len",
            [[v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[w, i64, ['val->i64', v]], [tg, i64, ['and', w, 7]]],
                ['if', ['==', w, 7], [ret, ['i64->val', 0]]],
                ['if', ['==', tg, 2], [tailcall, "rt_b_string_length", v]],
                ['if', ['==', tg, 1], [tailcall, "rt_b_length", v]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let*',
                        [
                            [vp, ptr, ['i64->ptr', ['-', w, 5]]],
                            [hdr, i64, [load, i64, vp, 0]],
                            [sub, i64, ['and', hdr, 248]]
                        ],
                        [
                            'if',
                            [
                                'or',
                                ['==', sub, 104],
                                ['==', sub, 168],
                                ['==', sub, 136],
                                ['==', sub, 56],
                                ['==', sub, 88],
                                ['==', sub, 184],
                                ['==', sub, 248]
                            ],
                            [ret, ['fix-word', [shl, [load, i64, vp, 8], 3]]]
                        ],
                        ['if', ['==', sub, 200], [ret, ['fix-word', [shl, [load, i64, vp, 24], 3]]]],
                        ['if', ['or', ['==', sub, 120], ['==', sub, 152]], [ret, ['fix-word', ['-', [shr, hdr, 8], 8]]]]
                    ]
                ],
                [tailcall, "rt_w1d_err_len_type_val", v]
            ]
        ],
        [
            routine,
            "rt_w1d_raws_at",
            [[col, val], [idx, val], [is_i64, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [hdr, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', col], 5]], 0]],
                    [n, i64, [shr, ['-', [shr, hdr, 8], 8], 3]],
                    [i, i64, [call, "rt_w1d_idx_bounds", idx, n]],
                    [oc, i64, ['-', ['val->i64', col], 5]]
                ],
                ['if', ['==', i, 0], [ret, [load, val, ['i64->ptr', oc], 8]]],
                [
                    'if',
                    ['!=', is_i64, 0],
                    [tailcall, "rt_w1d_i64_to_val", [loadx, i64, ['i64->ptr', oc], i, 8, 8]],
                    [tailcall, "rt_f64_box", [loadx, f64, ['i64->ptr', oc], i, 8, 8]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_at",
            [[col, val], [idx, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[w, i64, ['val->i64', col]], [tg, i64, ['and', w, 7]]],
                ['if', ['==', tg, 2], [tailcall, "rt_b_char_code_at", col, idx]],
                ['if', ['or', ['==', tg, 1], ['==', w, 7]], [tailcall, "rt_b_nth", idx, col]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let',
                        [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]],
                        ['if', ['==', sub, 104], [tailcall, "rt_b_vec_ref", col, idx]],
                        ['if', ['==', sub, 120], [tailcall, "rt_w1d_raws_at", col, idx, 0]],
                        ['if', ['==', sub, 152], [tailcall, "rt_w1d_raws_at", col, idx, 1]],
                        ['if', ['==', sub, 200], [tailcall, "rt_b_slice_ref", col, idx]],
                        ['if', ['==', sub, 136], [tailcall, "rt_b_i64_vec_ref", col, idx]],
                        ['if', ['==', sub, 56], [tailcall, "rt_b_f64_vec_ref", col, idx]],
                        ['if', ['==', sub, 88], [tailcall, "rt_b_f32_vec_ref", col, idx]],
                        ['if', ['==', sub, 184], [tailcall, "rt_b_i32_vec_ref", col, idx]],
                        ['if', ['==', sub, 248], [tailcall, "rt_b_u8_vec_ref", col, idx]]
                    ]
                ],
                [tailcall, "rt_w1d_err_expects_val", [data, "rt_d_ef_at"], w]
            ]
        ],
        [
            routine,
            "rt_b_put",
            [[col, val], [k, val], [v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[w, i64, ['val->i64', col]], [tg, i64, ['and', w, 7]]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let',
                        [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]],
                        ['if', ['==', sub, 168], [tailcall, "rt_b_map_put", col, k, v]],
                        [
                            'if',
                            ['or', ['==', sub, 104], ['==', sub, 120], ['==', sub, 152]],
                            [tailcall, "rt_b_vec_set", col, k, v]
                        ],
                        ['if', ['==', sub, 136], [tailcall, "rt_b_i64_vec_set", col, k, v]],
                        ['if', ['==', sub, 56], [tailcall, "rt_b_f64_vec_set", col, k, v]],
                        ['if', ['==', sub, 88], [tailcall, "rt_b_f32_vec_set", col, k, v]],
                        ['if', ['==', sub, 184], [tailcall, "rt_b_i32_vec_set", col, k, v]],
                        ['if', ['==', sub, 248], [tailcall, "rt_b_u8_vec_set", col, k, v]]
                    ]
                ],
                [tailcall, "rt_w1d_err_expects_val", [data, "rt_d_ef_put"], w]
            ]
        ],
        [
            routine,
            "rt_w1d_vec_set_slow",
            [[v, val], [i, i64], [val_v, val]],
            '->',
            [val],
            [
                'let*',
                [
                    [n, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', v], 5]], 8]],
                    [totb, i64, ['+', 16, [shl, n, 3]]],
                    [p, i64, [call, "rt_alloc", totb]],
                    [ov, i64, ['-', ['val->i64', v], 5]]
                ],
                [memcpy, ['i64->ptr', p], ['i64->ptr', ov], totb],
                [storex, val, ['i64->ptr', p], i, 8, 16, val_v],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ],
        [
            routine,
            "rt_b_vec_set",
            [[v, val], [idx, val], [val_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wv, i64, ['val->i64', v]], [wi, i64, ['val->i64', idx]]],
                ['if', ['!=', ['and', wv, 7], 5], [tailcall, "rt_w1d_err_expects_val", [data, "rt_d_ef_vset"], wv]],
                [
                    'let*',
                    [[ov, i64, ['-', wv, 5]], [sub, i64, ['and', [load, i64, ['i64->ptr', ov], 0], 248]]],
                    ['if', ['or', ['==', sub, 120], ['==', sub, 152]], [tailcall, "rt_vec_set_raw", v, idx, val_v, sub]],
                    ['if', ['!=', sub, 104], [tailcall, "rt_w1d_err_expects_val", [data, "rt_d_ef_vset"], wv]],
                    ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let*',
                        [[n, i64, [load, i64, ['i64->ptr', ov], 8]], [i, i64, [sar, wi, 3]]],
                        ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                        ['if', ['u>=', i, n], [tailcall, "rt_prim_oob_val"]],
                        [
                            'let*',
                            [
                                [totb, i64, ['+', 16, [shl, n, 3]]],
                                [cur, i64, ['hp-get']],
                                [lim, i64, ['hl-get']],
                                [nxt, i64, ['+', cur, totb]]
                            ],
                            [
                                'if',
                                ['and', ['u>=', nxt, cur], ['u<=', nxt, lim]],
                                [
                                    progn,
                                    ['hp-set', nxt],
                                    [memcpy, ['i64->ptr', cur], ['i64->ptr', ov], totb],
                                    [storex, val, ['i64->ptr', cur], i, 8, 16, val_v],
                                    [ret, ['i64->val', ['or', cur, 5]]]
                                ]
                            ],
                            [tailcall, "rt_w1d_vec_set_slow", v, i, val_v]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_append",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['<=', argc, 0], [ret, [nil]]],
            ['if', ['==', argc, 1], [ret, [load, val, argv, 0]]],
            [
                'if',
                ['and', ['==', argc, 2], ['!=', ['tc-load', sandbox], 2]],
                [
                    'let*',
                    [[a, val, [load, val, argv, 0]], [b, val, [load, val, argv, 8]], [c0, i64, ['val->i64', a]]],
                    ['if', ['!=', ['and', c0, 7], 1], [ret, b]],
                    [
                        'let',
                        [[n, i64, 0]],
                        [
                            while,
                            ['and', ['==', ['and', c0, 7], 1], ['<=', n, 33554432]],
                            ['set!', n, ['+', n, 1]],
                            ['set!', c0, ['val->i64', [load, val, ['i64->ptr', ['-', c0, 1]], 16]]]
                        ],
                        [
                            'if',
                            ['<=', n, 33554432],
                            [
                                'let*',
                                [
                                    [totb, i64, ['*', n, 24]],
                                    [hp0, i64, ['hp-get']],
                                    [hlim, i64, ['hl-get']],
                                    [nxt, i64, ['+', hp0, totb]]
                                ],
                                [
                                    'if',
                                    ['and', ['u>=', nxt, hp0], ['u<=', nxt, hlim]],
                                    [
                                        progn,
                                        ['hp-set', nxt],
                                        [
                                            'let',
                                            [[wp, i64, hp0], [c1, i64, ['val->i64', a]]],
                                            [
                                                while,
                                                ['u<', wp, nxt],
                                                [
                                                    'let*',
                                                    [
                                                        [cp, ptr, ['i64->ptr', ['-', c1, 1]]],
                                                        [hd, val, [load, val, cp, 8]],
                                                        [tl, i64, ['val->i64', [load, val, cp, 16]]],
                                                        [wpp, ptr, ['i64->ptr', wp]],
                                                        [nwp, i64, ['+', wp, 24]]
                                                    ],
                                                    [store, i64, wpp, 0, 6152],
                                                    [store, val, wpp, 8, hd],
                                                    [store, val, wpp, 16, ['i64->val', ['or', nwp, 1]]],
                                                    ['set!', wp, nwp],
                                                    ['set!', c1, tl]
                                                ]
                                            ],
                                            [store, val, ['i64->ptr', ['-', wp, 24]], 16, b],
                                            [ret, ['i64->val', ['or', hp0, 1]]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [tailcall, "rt_variadic_append", [nil], argc, ['ptr->i64', argv]]
        ],
        [
            routine,
            "rt_w1d_nth_sb",
            [[i, i64], [lst, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[cur, i64, ['val->i64', lst]], ['rem', i64, i]],
                [
                    while,
                    ['and', ['>', 'rem', 0], ['==', ['and', cur, 7], 1]],
                    ['if', ['==', ['and', 'rem', 63], 0], ['call-void', "rt_sb_charge", 1]],
                    ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]],
                    ['set!', 'rem', ['-', 'rem', 1]]
                ],
                ['if', ['==', ['and', cur, 7], 1], [ret, [load, val, ['i64->ptr', ['-', cur, 1]], 8]], [ret, [nil]]]
            ]
        ],
        [
            routine,
            "rt_b_nth",
            [[idx, val], [lst, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wi, i64, ['val->i64', idx]]],
                ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_w1d_err_not_num_val"]],
                [
                    'let',
                    [[i, i64, [sar, wi, 3]]],
                    ['if', ['<', i, 0], [ret, [nil]]],
                    ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w1d_nth_sb", i, lst]],
                    [
                        'let',
                        [[cur, i64, ['val->i64', lst]]],
                        [
                            'if',
                            ['==', i, 0],
                            ['if', ['==', ['and', cur, 7], 1], [ret, [load, val, ['i64->ptr', ['-', cur, 1]], 8]], [ret, [nil]]]
                        ],
                        [
                            while,
                            ['and', ['>=', i, 4], ['==', ['and', cur, 7], 1]],
                            ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]],
                            ['if', ['!=', ['and', cur, 7], 1], [ret, [nil]]],
                            ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]],
                            ['if', ['!=', ['and', cur, 7], 1], [ret, [nil]]],
                            ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]],
                            ['if', ['!=', ['and', cur, 7], 1], [ret, [nil]]],
                            ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]],
                            ['set!', i, ['-', i, 4]]
                        ],
                        [
                            while,
                            ['and', ['>', i, 0], ['==', ['and', cur, 7], 1]],
                            ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]],
                            ['set!', i, ['-', i, 1]]
                        ],
                        ['if', ['==', ['and', cur, 7], 1], [ret, [load, val, ['i64->ptr', ['-', cur, 1]], 8]], [ret, [nil]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_length_sb",
            [[v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[cur, i64, ['val->i64', v]], [cnt, i64, 0]],
                [
                    while,
                    ['==', ['and', cur, 7], 1],
                    ['set!', cnt, ['+', cnt, 1]],
                    ['if', ['==', ['and', cnt, 63], 0], ['call-void', "rt_sb_charge", 1]],
                    ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]]
                ],
                [ret, ['fix-word', [shl, cnt, 3]]]
            ]
        ],
        [
            routine,
            "rt_b_length",
            [[v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[w, i64, ['val->i64', v]], [tg, i64, ['and', w, 7]]],
                ['if', ['==', tg, 2], [ret, ['fix-word', [shl, [load, i64, ['i64->ptr', ['-', w, 2]], 8], 3]]]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let*',
                        [[hdr, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 0]], [sub, i64, ['and', hdr, 248]]],
                        ['if', ['==', sub, 104], [ret, ['fix-word', [shl, [load, i64, ['i64->ptr', ['-', w, 5]], 8], 3]]]],
                        ['if', ['or', ['==', sub, 120], ['==', sub, 152]], [ret, ['fix-word', ['-', [shr, hdr, 8], 8]]]]
                    ]
                ],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w1d_length_sb", v]],
                [
                    'let',
                    [[cur, i64, w], [cnt, i64, 0]],
                    [
                        while,
                        ['==', ['and', cur, 7], 1],
                        ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]],
                        ['set!', cnt, ['+', cnt, 1]],
                        ['if', ['!=', ['and', cur, 7], 1], [break]],
                        ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]],
                        ['set!', cnt, ['+', cnt, 1]],
                        ['if', ['!=', ['and', cur, 7], 1], [break]],
                        ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]],
                        ['set!', cnt, ['+', cnt, 1]],
                        ['if', ['!=', ['and', cur, 7], 1], [break]],
                        ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]],
                        ['set!', cnt, ['+', cnt, 1]]
                    ],
                    [ret, ['fix-word', [shl, cnt, 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_reverse",
            [[lst, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_reverse_slow", lst]],
            [
                'let',
                [[c1, i64, ['val->i64', lst]]],
                ['if', ['!=', ['and', c1, 7], 1], [ret, [nil]]],
                [
                    'let',
                    [[t1, i64, ['val->i64', [load, val, ['i64->ptr', ['-', c1, 1]], 16]]]],
                    [
                        'if',
                        ['!=', ['and', t1, 7], 1],
                        [
                            'let*',
                            [[hp0, i64, ['hp-get']], [lim, i64, ['hl-get']], [nxt, i64, ['+', hp0, 24]]],
                            [
                                'if',
                                ['and', ['u>=', nxt, hp0], ['u<=', nxt, lim]],
                                [
                                    progn,
                                    ['hp-set', nxt],
                                    [
                                        'let',
                                        [[wpp, ptr, ['i64->ptr', hp0]]],
                                        [store, i64, wpp, 0, 6152],
                                        [store, val, wpp, 8, [load, val, ['i64->ptr', ['-', c1, 1]], 8]],
                                        [store, val, wpp, 16, [nil]],
                                        [ret, ['i64->val', ['or', hp0, 1]]]
                                    ]
                                ]
                            ],
                            [tailcall, "rt_reverse_slow", lst]
                        ]
                    ],
                    [
                        'let',
                        [[t2, i64, ['val->i64', [load, val, ['i64->ptr', ['-', t1, 1]], 16]]]],
                        [
                            'if',
                            ['!=', ['and', t2, 7], 1],
                            [
                                'let*',
                                [[hp0, i64, ['hp-get']], [lim, i64, ['hl-get']], [nxt, i64, ['+', hp0, 48]]],
                                [
                                    'if',
                                    ['and', ['u>=', nxt, hp0], ['u<=', nxt, lim]],
                                    [
                                        progn,
                                        ['hp-set', nxt],
                                        [
                                            'let',
                                            [[wpp, ptr, ['i64->ptr', hp0]]],
                                            [store, i64, wpp, 0, 6152],
                                            [store, val, wpp, 8, [load, val, ['i64->ptr', ['-', c1, 1]], 8]],
                                            [store, val, wpp, 16, [nil]],
                                            [store, i64, wpp, 24, 6152],
                                            [store, val, wpp, 32, [load, val, ['i64->ptr', ['-', t1, 1]], 8]],
                                            [store, val, wpp, 40, ['i64->val', ['or', hp0, 1]]],
                                            [ret, ['i64->val', ['or', ['+', hp0, 24], 1]]]
                                        ]
                                    ]
                                ],
                                [tailcall, "rt_reverse_slow", lst]
                            ]
                        ],
                        [
                            'let',
                            [[n, i64, 2], [cur, i64, t2]],
                            [
                                while,
                                ['and', ['==', ['and', cur, 7], 1], ['<=', n, 33554432]],
                                ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]],
                                ['set!', n, ['+', n, 1]],
                                ['if', ['!=', ['and', cur, 7], 1], [break]],
                                ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]],
                                ['set!', n, ['+', n, 1]],
                                ['if', ['!=', ['and', cur, 7], 1], [break]],
                                ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]],
                                ['set!', n, ['+', n, 1]],
                                ['if', ['!=', ['and', cur, 7], 1], [break]],
                                ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]],
                                ['set!', n, ['+', n, 1]]
                            ],
                            [
                                'if',
                                ['<=', n, 33554432],
                                [
                                    'let*',
                                    [
                                        [totb, i64, ['*', n, 24]],
                                        [hp0, i64, ['hp-get']],
                                        [lim, i64, ['hl-get']],
                                        [nxt, i64, ['+', hp0, totb]]
                                    ],
                                    [
                                        'if',
                                        ['and', ['u>=', nxt, hp0], ['u<=', nxt, lim]],
                                        [
                                            progn,
                                            ['hp-set', nxt],
                                            [
                                                'let',
                                                [[c2, i64, c1], [acc, val, [nil]], [wp, i64, hp0]],
                                                [
                                                    while,
                                                    ['u<', wp, nxt],
                                                    [
                                                        'let*',
                                                        [
                                                            [cp, ptr, ['i64->ptr', ['-', c2, 1]]],
                                                            [hd, val, [load, val, cp, 8]],
                                                            [tl, i64, ['val->i64', [load, val, cp, 16]]],
                                                            [wpp, ptr, ['i64->ptr', wp]]
                                                        ],
                                                        [store, i64, wpp, 0, 6152],
                                                        [store, val, wpp, 8, hd],
                                                        [store, val, wpp, 16, acc],
                                                        ['set!', acc, ['i64->val', ['or', wp, 1]]],
                                                        ['set!', wp, ['+', wp, 24]],
                                                        ['set!', c2, tl]
                                                    ]
                                                ],
                                                [ret, acc]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [tailcall, "rt_reverse_slow", lst]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_big_to_str",
            [[x, val]],
            '->',
            [val],
            [
                'let',
                [[nl, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', x], 6]], 16]]],
                ['if', ['<=', nl, 0], [ret, [data, "rt_d_empty"]]],
                [
                    'let*',
                    [
                        [max_dig, i64, ['+', ['*', nl, 10], 2]],
                        [wstr, val, ['if', ['>', nl, 256], [call, "rt_str_alloc", [shl, nl, 2]], [nil]]],
                        [out, val, [call, "rt_str_alloc", max_dig]],
                        [sbuf, i64, ['if', ['<=', nl, 256], ['ptr->i64', [alloca, 1024]], 0]],
                        [wbuf_i, i64, ['if', ['<=', nl, 256], sbuf, ['+', ['-', ['val->i64', wstr], 2], 16]]],
                        [src_i, i64, ['-', ['val->i64', x], 6]],
                        [sign2, i64, [load, i64, ['i64->ptr', src_i], 8]],
                        [wp, i64, max_dig],
                        [rem_nl, i64, nl],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<', i, rem_nl],
                        [storex, i32, ['i64->ptr', wbuf_i], i, 4, 0, [loadx, i32, ['i64->ptr', src_i], i, 4, 24]],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [
                        while,
                        ['>', rem_nl, 0],
                        [
                            'if',
                            ['>', rem_nl, 64],
                            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", [shr, rem_nl, 5]]]
                        ],
                        [
                            'let',
                            [['rem', i64, 0], [k, i64, ['-', rem_nl, 1]]],
                            [
                                while,
                                ['>=', k, 0],
                                [
                                    'let*',
                                    [
                                        [cur, i64, ['or', [shl, 'rem', 32], [zext, i64, [loadx, i32, ['i64->ptr', wbuf_i], k, 4, 0]]]],
                                        [q, i64, [udiv, cur, 10]]
                                    ],
                                    ['set!', 'rem', [urem, cur, 10]],
                                    [storex, i32, ['i64->ptr', wbuf_i], k, 4, 0, [trunc, i32, q]]
                                ],
                                ['set!', k, ['-', k, 1]]
                            ],
                            [
                                while,
                                ['and', ['>', rem_nl, 0], ['==', [loadx, i32, ['i64->ptr', wbuf_i], ['-', rem_nl, 1], 4, 0], 0]],
                                ['set!', rem_nl, ['-', rem_nl, 1]]
                            ],
                            ['set!', wp, ['-', wp, 1]],
                            [store, i8, ['i64->ptr', ['+', ['-', ['val->i64', out], 2], 16]], wp, [trunc, i8, ['+', 'rem', 48]]]
                        ]
                    ],
                    [
                        'if',
                        ['<', sign2, 0],
                        [
                            progn,
                            ['set!', wp, ['-', wp, 1]],
                            [store, i8, ['i64->ptr', ['+', ['-', ['val->i64', out], 2], 16]], wp, [trunc, i8, 45]]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [dlen, i64, ['-', max_dig, wp]],
                            [res, val, [call, "rt_str_alloc", dlen]],
                            [ro, i64, ['-', ['val->i64', res], 2]],
                            [oo, i64, ['-', ['val->i64', out], 2]]
                        ],
                        [memcpy, ['i64->ptr', ['+', ro, 16]], ['i64->ptr', ['+', ['+', oo, 16], wp]], dlen],
                        [ret, res]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_quote_bytes",
            [[s_or_sl, val], [is_slice, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [
                        slen,
                        i64,
                        [
                            'if',
                            ['==', is_slice, 0],
                            [load, i64, ['i64->ptr', ['-', ['val->i64', s_or_sl], 2]], 8],
                            [load, i64, ['i64->ptr', ['-', ['val->i64', s_or_sl], 5]], 24]
                        ]
                    ],
                    [extra, i64, 2],
                    [src0, i64, 0]
                ],
                [
                    'if',
                    ['==', is_slice, 0],
                    ['set!', src0, ['+', ['-', ['val->i64', s_or_sl], 2], 16]],
                    [
                        'let*',
                        [[sp, ptr, ['i64->ptr', ['-', ['val->i64', s_or_sl], 5]]], [bs, val, [load, val, sp, 8]]],
                        ['set!', src0, ['+', ['-', ['val->i64', bs], 2], ['+', 16, [load, i64, sp, 16]]]]
                    ]
                ],
                [
                    'let',
                    [[p0, ptr, ['i64->ptr', src0]], [i, i64, 0]],
                    [
                        while,
                        ['<', i, slen],
                        [
                            'let',
                            [[c, i64, [zext, i64, [load, i8, p0, i]]]],
                            [
                                'if',
                                ['or', ['==', c, 34], ['==', c, 92], ['==', c, 10], ['==', c, 9], ['==', c, 13]],
                                ['set!', extra, ['+', extra, 1]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc", ['+', slen, extra]]],
                        [oo, i64, ['-', ['val->i64', out], 2]],
                        [src1, i64, 0]
                    ],
                    [
                        'if',
                        ['==', is_slice, 0],
                        ['set!', src1, ['+', ['-', ['val->i64', s_or_sl], 2], 16]],
                        [
                            'let*',
                            [[sp, ptr, ['i64->ptr', ['-', ['val->i64', s_or_sl], 5]]], [bs, val, [load, val, sp, 8]]],
                            ['set!', src1, ['+', ['-', ['val->i64', bs], 2], ['+', 16, [load, i64, sp, 16]]]]
                        ]
                    ],
                    [
                        'let',
                        [[p1, ptr, ['i64->ptr', src1]], [op, ptr, ['i64->ptr', ['+', oo, 16]]], [wp, i64, 1], [j, i64, 0]],
                        [store, i8, op, 0, [trunc, i8, 34]],
                        [
                            while,
                            ['<', j, slen],
                            [
                                'let',
                                [[c, i64, [zext, i64, [load, i8, p1, j]]]],
                                [
                                    'if',
                                    ['or', ['==', c, 34], ['==', c, 92]],
                                    [
                                        progn,
                                        [store, i8, op, wp, [trunc, i8, 92]],
                                        [store, i8, op, ['+', wp, 1], [trunc, i8, c]],
                                        ['set!', wp, ['+', wp, 2]]
                                    ],
                                    [
                                        'if',
                                        ['==', c, 10],
                                        [
                                            progn,
                                            [store, i8, op, wp, [trunc, i8, 92]],
                                            [store, i8, op, ['+', wp, 1], [trunc, i8, 110]],
                                            ['set!', wp, ['+', wp, 2]]
                                        ],
                                        [
                                            'if',
                                            ['==', c, 9],
                                            [
                                                progn,
                                                [store, i8, op, wp, [trunc, i8, 92]],
                                                [store, i8, op, ['+', wp, 1], [trunc, i8, 116]],
                                                ['set!', wp, ['+', wp, 2]]
                                            ],
                                            [
                                                'if',
                                                ['==', c, 13],
                                                [
                                                    progn,
                                                    [store, i8, op, wp, [trunc, i8, 92]],
                                                    [store, i8, op, ['+', wp, 1], [trunc, i8, 114]],
                                                    ['set!', wp, ['+', wp, 2]]
                                                ],
                                                [progn, [store, i8, op, wp, [trunc, i8, c]], ['set!', wp, ['+', wp, 1]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', j, ['+', j, 1]]
                        ],
                        [store, i8, op, wp, [trunc, i8, 34]],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_fmt_sym",
            [[sym, val]],
            '->',
            [val],
            [
                'let*',
                [
                    [sn, val, [call, "rt_b_symbol_to_string", sym]],
                    [os, i64, ['-', ['val->i64', sn], 2]],
                    [slen, i64, [load, i64, ['i64->ptr', os], 8]]
                ],
                [
                    'if',
                    ['==', slen, 0],
                    [ret, [call, "rt_str_append2", [data, "rt_d_fmt_bar"], [data, "rt_d_fmt_bar"]]]
                ],
                [
                    'let*',
                    [
                        [sp_i, i64, ['+', os, 16]],
                        [lut_i, i64, ['val->i64', [data, "rt_d_lut_delim"]]],
                        [needs_bar, i64, 0],
                        [esc_extra, i64, 0],
                        [c0, i64, [zext, i64, [load, i8, ['i64->ptr', sp_i], 0]]],
                        [i, i64, 0]
                    ],
                    ['if', ['==', c0, 35], ['set!', needs_bar, 1]],
                    ['if', ['and', ['==', slen, 1], ['==', c0, 46]], ['set!', needs_bar, 1]],
                    [
                        'if',
                        [
                            'and',
                            ['==', slen, 3],
                            ['==', c0, 110],
                            ['==', [zext, i64, [load, i8, ['i64->ptr', sp_i], 1]], 105],
                            ['==', [zext, i64, [load, i8, ['i64->ptr', sp_i], 2]], 108]
                        ],
                        ['set!', needs_bar, 1]
                    ],
                    [
                        while,
                        ['<', i, slen],
                        [
                            'let',
                            [[c, i64, [zext, i64, [load, i8, ['i64->ptr', sp_i], i]]]],
                            [
                                'if',
                                ['or', ['==', c, 124], ['==', c, 92]],
                                [progn, ['set!', needs_bar, 1], ['set!', esc_extra, ['+', esc_extra, 1]]],
                                [
                                    'if',
                                    [
                                        'or',
                                        ['!=', [zext, i64, [load, i8, ['i64->ptr', lut_i], c]], 0],
                                        ['and', ['>=', c, 65], ['<=', c, 90]]
                                    ],
                                    ['set!', needs_bar, 1]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [
                        'if',
                        ['==', needs_bar, 0],
                        [
                            'let',
                            [[k0, i64, ['if', ['and', ['==', c0, 45], ['>', slen, 1]], 1, 0]]],
                            [
                                while,
                                ['<', k0, slen],
                                [
                                    'let',
                                    [[dk, i64, [zext, i64, [load, i8, ['i64->ptr', sp_i], k0]]]],
                                    ['if', ['or', ['<', dk, 48], ['>', dk, 57]], [break]]
                                ],
                                ['set!', k0, ['+', k0, 1]]
                            ],
                            [
                                'if',
                                ['==', k0, slen],
                                ['set!', needs_bar, 1],
                                [
                                    'let',
                                    [[p1, i64, ['if', ['or', ['==', c0, 45], ['==', c0, 43]], 1, 0]], [e1, i64, 0]],
                                    ['set!', e1, p1],
                                    [
                                        while,
                                        ['<', e1, slen],
                                        [
                                            'let',
                                            [[d1, i64, [zext, i64, [load, i8, ['i64->ptr', sp_i], e1]]]],
                                            ['if', ['or', ['<', d1, 48], ['>', d1, 57]], [break]]
                                        ],
                                        ['set!', e1, ['+', e1, 1]]
                                    ],
                                    [
                                        'if',
                                        ['>', e1, p1],
                                        [
                                            'let',
                                            [[e2, i64, e1], [has_dot, i64, 0], [bad_dot, i64, 0]],
                                            [
                                                'if',
                                                ['and', ['<', e1, slen], ['==', [zext, i64, [load, i8, ['i64->ptr', sp_i], e1]], 46]],
                                                [
                                                    progn,
                                                    ['set!', e2, ['+', e1, 1]],
                                                    [
                                                        while,
                                                        ['<', e2, slen],
                                                        [
                                                            'let',
                                                            [[d2, i64, [zext, i64, [load, i8, ['i64->ptr', sp_i], e2]]]],
                                                            ['if', ['or', ['<', d2, 48], ['>', d2, 57]], [break]]
                                                        ],
                                                        ['set!', e2, ['+', e2, 1]]
                                                    ],
                                                    ['if', ['==', e2, ['+', e1, 1]], ['set!', bad_dot, 1], ['set!', has_dot, 1]]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['==', bad_dot, 0],
                                                [
                                                    'let',
                                                    [[e3, i64, e2], [has_exp, i64, 0]],
                                                    [
                                                        'if',
                                                        ['<', e2, slen],
                                                        [
                                                            'let',
                                                            [[ce, i64, [zext, i64, [load, i8, ['i64->ptr', sp_i], e2]]]],
                                                            [
                                                                'if',
                                                                ['or', ['==', ce, 101], ['==', ce, 69]],
                                                                [
                                                                    'let',
                                                                    [[j, i64, ['+', e2, 1]]],
                                                                    [
                                                                        'if',
                                                                        ['<', j, slen],
                                                                        [
                                                                            'let',
                                                                            [[cs, i64, [zext, i64, [load, i8, ['i64->ptr', sp_i], j]]]],
                                                                            ['if', ['or', ['==', cs, 45], ['==', cs, 43]], ['set!', j, ['+', j, 1]]]
                                                                        ]
                                                                    ],
                                                                    ['set!', e3, j],
                                                                    [
                                                                        while,
                                                                        ['<', e3, slen],
                                                                        [
                                                                            'let',
                                                                            [[d3, i64, [zext, i64, [load, i8, ['i64->ptr', sp_i], e3]]]],
                                                                            ['if', ['or', ['<', d3, 48], ['>', d3, 57]], [break]]
                                                                        ],
                                                                        ['set!', e3, ['+', e3, 1]]
                                                                    ],
                                                                    ['if', ['>', e3, j], ['set!', has_exp, 1], ['set!', e3, -1]]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        ['and', ['==', e3, slen], ['or', ['!=', has_dot, 0], ['!=', has_exp, 0]]],
                                                        ['set!', needs_bar, 1]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['if', ['==', needs_bar, 0], [ret, sn]],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc", ['+', ['+', slen, esc_extra], 2]]],
                            [sp2, i64, ['+', ['-', ['val->i64', sn], 2], 16]],
                            [op2, i64, ['+', ['-', ['val->i64', out], 2], 16]],
                            [wp, i64, 1],
                            [j, i64, 0]
                        ],
                        [store, i8, ['i64->ptr', op2], 0, [trunc, i8, 124]],
                        [
                            while,
                            ['<', j, slen],
                            [
                                'let',
                                [[c, i64, [zext, i64, [load, i8, ['i64->ptr', sp2], j]]]],
                                [
                                    'if',
                                    ['or', ['==', c, 124], ['==', c, 92]],
                                    [
                                        progn,
                                        [store, i8, ['i64->ptr', op2], wp, [trunc, i8, 92]],
                                        [store, i8, ['i64->ptr', op2], ['+', wp, 1], [trunc, i8, c]],
                                        ['set!', wp, ['+', wp, 2]]
                                    ],
                                    [progn, [store, i8, ['i64->ptr', op2], wp, [trunc, i8, c]], ['set!', wp, ['+', wp, 1]]]
                                ]
                            ],
                            ['set!', j, ['+', j, 1]]
                        ],
                        [store, i8, ['i64->ptr', op2], wp, [trunc, i8, 124]],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_fmt_tag_len",
            [[pfx, val], [n, i64]],
            '->',
            [val],
            [
                'let*',
                [[ns, val, [call, "rt_w1d_u64_to_str", n]], [s1, val, [call, "rt_str_append2", pfx, ns]]],
                [tailcall, "rt_str_append2", s1, [data, "rt_d_fmt_gt"]]
            ]
        ],
        [
            routine,
            "rt_w1d_join_rev_chunks",
            [[rchunks, val], [tot_len, i64]],
            '->',
            [val],
            ['if', ['<=', tot_len, 0], [ret, [data, "rt_d_empty"]]],
            [
                'let*',
                [
                    [out, val, [call, "rt_str_alloc", tot_len]],
                    [oo, i64, ['-', ['val->i64', out], 2]],
                    [pos, i64, tot_len],
                    [cur, val, rchunks]
                ],
                [
                    while,
                    ['==', ['and', ['val->i64', cur], 7], 1],
                    [
                        'let*',
                        [
                            [cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 1]]],
                            [s, val, [load, val, cp, 8]],
                            [tl, val, [load, val, cp, 16]],
                            [os, i64, ['-', ['val->i64', s], 2]],
                            [slen, i64, [load, i64, ['i64->ptr', os], 8]]
                        ],
                        [
                            'if',
                            ['>', slen, 0],
                            [
                                progn,
                                ['set!', pos, ['-', pos, slen]],
                                [memcpy, ['i64->ptr', ['+', ['+', oo, 16], pos]], ['i64->ptr', ['+', os, 16]], slen]
                            ]
                        ],
                        ['set!', cur, tl]
                    ]
                ],
                [ret, out]
            ]
        ],
        [
            routine,
            "rt_w1d_fmt_list",
            [[x, val]],
            '->',
            [val],
            [
                'let*',
                [
                    [stk, val, [call, "rt_b_cons", [call, "rt_b_cons", ['fix-word', 8], x], [nil]]],
                    [out, val, [nil]],
                    [tot, i64, 0]
                ],
                [
                    while,
                    ['==', ['and', ['val->i64', stk], 7], 1],
                    [
                        'let*',
                        [
                            [ent, val, [load, val, ['i64->ptr', ['-', ['val->i64', stk], 1]], 8]],
                            [rest, val, [load, val, ['i64->ptr', ['-', ['val->i64', stk], 1]], 16]],
                            [tag, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', ent], 1]], 8]],
                            [item, val, [load, val, ['i64->ptr', ['-', ['val->i64', ent], 1]], 16]]
                        ],
                        ['set!', stk, rest],
                        [
                            'if',
                            ['==', tag, 0],
                            [
                                progn,
                                ['set!', out, [call, "rt_b_cons", item, out]],
                                ['set!', tot, ['+', tot, [load, i64, ['i64->ptr', ['-', ['val->i64', item], 2]], 8]]]
                            ],
                            [
                                'if',
                                ['!=', ['and', ['val->i64', item], 7], 1],
                                [
                                    'let',
                                    [[s, val, [call, "rt_w1d_fmt_inner", item]]],
                                    ['set!', out, [call, "rt_b_cons", s, out]],
                                    ['set!', tot, ['+', tot, [load, i64, ['i64->ptr', ['-', ['val->i64', s], 2]], 8]]]
                                ],
                                [
                                    'let*',
                                    [
                                        [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', item], 1]], 8]],
                                        [tl, val, [load, val, ['i64->ptr', ['-', ['val->i64', item], 1]], 16]],
                                        [isq, i64, 0]
                                    ],
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['==', ['and', ['val->i64', hd], 7], 3],
                                            ['==', ['and', ['val->i64', tl], 7], 1],
                                            ['==', ['val->i64', [load, val, ['i64->ptr', ['-', ['val->i64', tl], 1]], 16]], 7]
                                        ],
                                        [
                                            'let*',
                                            [
                                                [sn, val, [load, val, ['i64->ptr', ['-', ['val->i64', hd], 3]], 8]],
                                                [sn_i, i64, ['-', ['val->i64', sn], 2]]
                                            ],
                                            [
                                                'if',
                                                [
                                                    'and',
                                                    ['==', [load, i64, ['i64->ptr', sn_i], 8], 5],
                                                    ['==', [zext, i64, [load, i8, ['i64->ptr', ['+', sn_i, 16]], 0]], 113],
                                                    ['==', [zext, i64, [load, i8, ['i64->ptr', ['+', sn_i, 16]], 1]], 117],
                                                    ['==', [zext, i64, [load, i8, ['i64->ptr', ['+', sn_i, 16]], 2]], 111],
                                                    ['==', [zext, i64, [load, i8, ['i64->ptr', ['+', sn_i, 16]], 3]], 116],
                                                    ['==', [zext, i64, [load, i8, ['i64->ptr', ['+', sn_i, 16]], 4]], 101]
                                                ],
                                                ['set!', isq, 1]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', isq, 1],
                                        [
                                            progn,
                                            ['set!', out, [call, "rt_b_cons", [data, "rt_d_fmt_squote"], out]],
                                            ['set!', tot, ['+', tot, 1]],
                                            [
                                                'set!',
                                                stk,
                                                [
                                                    call,
                                                    "rt_b_cons",
                                                    [call, "rt_b_cons", ['fix-word', 8], [load, val, ['i64->ptr', ['-', ['val->i64', tl], 1]], 8]],
                                                    stk
                                                ]
                                            ]
                                        ],
                                        [
                                            'let',
                                            [[rl, val, [nil]], [cur, val, item], [fst, i64, 1]],
                                            ['set!', out, [call, "rt_b_cons", [data, "rt_d_lparen"], out]],
                                            ['set!', tot, ['+', tot, 1]],
                                            [
                                                while,
                                                ['==', ['and', ['val->i64', cur], 7], 1],
                                                [
                                                    'let',
                                                    [[el, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]]],
                                                    ['set!', rl, [call, "rt_b_cons", el, rl]],
                                                    ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                                                ]
                                            ],
                                            ['set!', stk, [call, "rt_b_cons", [call, "rt_b_cons", ['fix-word', 0], [data, "rt_d_rparen"]], stk]],
                                            [
                                                'if',
                                                ['!=', ['val->i64', cur], 7],
                                                [
                                                    progn,
                                                    ['set!', stk, [call, "rt_b_cons", [call, "rt_b_cons", ['fix-word', 8], cur], stk]],
                                                    ['set!', stk, [call, "rt_b_cons", [call, "rt_b_cons", ['fix-word', 0], [data, "rt_d_dot"]], stk]]
                                                ]
                                            ],
                                            [
                                                while,
                                                ['==', ['and', ['val->i64', rl], 7], 1],
                                                [
                                                    'if',
                                                    ['==', fst, 0],
                                                    ['set!', stk, [call, "rt_b_cons", [call, "rt_b_cons", ['fix-word', 0], [data, "rt_d_sp"]], stk]]
                                                ],
                                                [
                                                    'set!',
                                                    stk,
                                                    [
                                                        call,
                                                        "rt_b_cons",
                                                        [call, "rt_b_cons", ['fix-word', 8], [load, val, ['i64->ptr', ['-', ['val->i64', rl], 1]], 8]],
                                                        stk
                                                    ]
                                                ],
                                                ['set!', fst, 0],
                                                ['set!', rl, [load, val, ['i64->ptr', ['-', ['val->i64', rl], 1]], 16]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [tailcall, "rt_w1d_join_rev_chunks", out, tot]
            ]
        ],
        [
            routine,
            "rt_w1d_fmt_inner",
            [[x, val]],
            '->',
            [val],
            [
                'let*',
                [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
                ['if', ['==', w, 7], [ret, [data, "rt_d_nil"]]],
                ['if', ['==', w, ['val->i64', [true]]], [ret, [data, "rt_d_t"]]],
                ['if', ['==', tg, 0], [tailcall, "rt_b_number_to_string", x]],
                ['if', ['==', tg, 6], [tailcall, "rt_b_number_to_string", x]],
                ['if', ['==', tg, 2], [tailcall, "rt_w1d_quote_bytes", x, 0]],
                ['if', ['==', tg, 3], [tailcall, "rt_w1d_fmt_sym", x]],
                ['if', ['==', tg, 4], [ret, [data, "rt_d_clo_str"]]],
                ['if', ['==', tg, 1], [tailcall, "rt_w1d_fmt_list", x]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let*',
                        [
                            [op_i, i64, ['-', w, 5]],
                            [hdr, i64, [load, i64, ['i64->ptr', op_i], 0]],
                            [sub, i64, ['and', hdr, 248]]
                        ],
                        ['if', ['==', sub, 216], [ret, ['call-rt', "rt_b_f64_to_str", x]]],
                        ['if', ['==', sub, 200], [tailcall, "rt_w1d_quote_bytes", x, 1]],
                        [
                            'if',
                            ['==', sub, 168],
                            [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_map_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
                        ],
                        [
                            'if',
                            ['==', sub, 136],
                            [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_i64v_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
                        ],
                        [
                            'if',
                            ['==', sub, 56],
                            [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_f64v_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
                        ],
                        [
                            'if',
                            ['==', sub, 88],
                            [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_f32v_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
                        ],
                        [
                            'if',
                            ['==', sub, 184],
                            [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_i32v_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
                        ],
                        [
                            'if',
                            ['==', sub, 248],
                            [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_u8v_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
                        ],
                        ['if', ['==', sub, 176], [ret, [data, "rt_d_fmt_fut"]]],
                        [
                            'if',
                            ['==', sub, 72],
                            [
                                'let*',
                                [
                                    [pv, i64, [load, i64, ['i64->ptr', op_i], 8]],
                                    [ns, val, [call, "rt_w1d_u64_to_str", [shr, pv, 32]]],
                                    [ls, val, [call, "rt_w1d_u64_to_str", ['and', pv, 4294967295]]],
                                    [s1, val, [call, "rt_str_append2", [data, "rt_d_fmt_pid_pfx"], ns]],
                                    [s2, val, [call, "rt_str_append2", s1, [data, "rt_d_fmt_dotch"]]],
                                    [s3, val, [call, "rt_str_append2", s2, ls]]
                                ],
                                [tailcall, "rt_str_append2", s3, [data, "rt_d_fmt_gt"]]
                            ]
                        ],
                        [
                            'if',
                            ['==', sub, 104],
                            [
                                'let',
                                [
                                    [n, i64, [load, i64, ['i64->ptr', op_i], 8]],
                                    [rchunks, val, [call, "rt_b_cons", [data, "rt_d_vec_open"], [nil]]],
                                    [tot, i64, 2],
                                    [i, i64, 0]
                                ],
                                [
                                    while,
                                    ['<', i, n],
                                    [
                                        'if',
                                        ['>', i, 0],
                                        [
                                            progn,
                                            ['set!', rchunks, [call, "rt_b_cons", [data, "rt_d_sp"], rchunks]],
                                            ['set!', tot, ['+', tot, 1]]
                                        ]
                                    ],
                                    [
                                        'let*',
                                        [
                                            [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', x], 5]], i, 8, 16]],
                                            [es, val, [call, "rt_b_format_sexp", el]]
                                        ],
                                        ['set!', rchunks, [call, "rt_b_cons", es, rchunks]],
                                        ['set!', tot, ['+', tot, [load, i64, ['i64->ptr', ['-', ['val->i64', es], 2]], 8]]],
                                        ['set!', i, ['+', i, 1]]
                                    ]
                                ],
                                ['set!', rchunks, [call, "rt_b_cons", [data, "rt_d_rparen"], rchunks]],
                                [tailcall, "rt_w1d_join_rev_chunks", rchunks, ['+', tot, 1]]
                            ]
                        ],
                        [
                            'if',
                            ['or', ['==', sub, 120], ['==', sub, 152]],
                            [
                                'let',
                                [
                                    [n, i64, [shr, ['-', [shr, hdr, 8], 8], 3]],
                                    [rchunks, val, [call, "rt_b_cons", [data, "rt_d_vec_open"], [nil]]],
                                    [tot, i64, 2],
                                    [i, i64, 0]
                                ],
                                [
                                    while,
                                    ['<', i, n],
                                    [
                                        'if',
                                        ['>', i, 0],
                                        [
                                            progn,
                                            ['set!', rchunks, [call, "rt_b_cons", [data, "rt_d_sp"], rchunks]],
                                            ['set!', tot, ['+', tot, 1]]
                                        ]
                                    ],
                                    [
                                        'let*',
                                        [
                                            [oc, i64, ['-', ['val->i64', x], 5]],
                                            [
                                                el,
                                                val,
                                                [
                                                    'if',
                                                    ['==', i, 0],
                                                    [load, val, ['i64->ptr', oc], 8],
                                                    [
                                                        'if',
                                                        ['==', sub, 120],
                                                        [call, "rt_f64_box", [loadx, f64, ['i64->ptr', oc], i, 8, 8]],
                                                        [call, "rt_w1d_i64_to_val", [loadx, i64, ['i64->ptr', oc], i, 8, 8]]
                                                    ]
                                                ]
                                            ],
                                            [es, val, [call, "rt_b_format_sexp", el]]
                                        ],
                                        ['set!', rchunks, [call, "rt_b_cons", es, rchunks]],
                                        ['set!', tot, ['+', tot, [load, i64, ['i64->ptr', ['-', ['val->i64', es], 2]], 8]]],
                                        ['set!', i, ['+', i, 1]]
                                    ]
                                ],
                                ['set!', rchunks, [call, "rt_b_cons", [data, "rt_d_rparen"], rchunks]],
                                [tailcall, "rt_w1d_join_rev_chunks", rchunks, ['+', tot, 1]]
                            ]
                        ]
                    ]
                ],
                [ret, [data, "rt_d_obj_str"]]
            ]
        ],
        [
            routine,
            "rt_b_format_sexp",
            [[x, val]],
            '->',
            [val],
            ['if', ['==', ['and', ['val->i64', x], 7], 1], [tailcall, "rt_w1d_fmt_list", x]],
            [tailcall, "rt_w1d_fmt_inner", x]
        ],
        [
            routine,
            "rt_b_str",
            [[x, val]],
            '->',
            [val],
            [
                'let*',
                [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
                ['if', ['==', tg, 2], [ret, x]],
                ['if', ['==', tg, 0], [tailcall, "rt_b_number_to_string", x]],
                ['if', ['==', tg, 6], [tailcall, "rt_b_number_to_string", x]],
                ['if', ['or', ['==', tg, 3], ['==', w, 7]], [tailcall, "rt_b_symbol_to_string", x]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let',
                        [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]],
                        ['if', ['==', sub, 200], [tailcall, "rt_b_slice_to_string", x]],
                        ['if', ['==', sub, 216], [ret, ['call-rt', "rt_b_f64_to_str", x]]]
                    ]
                ],
                [tailcall, "rt_b_format_sexp", x]
            ]
        ],
        [
            routine,
            "rt_b_sym",
            [[x, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[tg, i64, ['and', ['val->i64', x], 7]]],
                ['if', ['==', tg, 3], [ret, x]],
                ['if', ['==', tg, 2], [tailcall, "rt_b_string_to_symbol", x]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let',
                        [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', ['val->i64', x], 5]], 0], 248]]],
                        ['if', ['==', sub, 200], [tailcall, "rt_b_slice_to_symbol", x]]
                    ]
                ],
                [tailcall, "rt_w1d_err_expects_val", [data, "rt_d_ef_sym"], ['val->i64', x]]
            ]
        ]
    ].

%% Builds an x86-64 elementwise kernel d[i] = x[i] OP y[i] (or x[i] OP s, s broadcast from the expression `bcast` over
%% the f64 param sc) over n lanes: four W-byte vector steps per iteration, single vector steps, then scalar lanes via
%% `tail`. W = 32 (AVX/AVX2, ending in vzeroupper) or 16 (SSE2); per-lane ops make every width match the portable code.
%% The 16-byte body is also the AArch64 arm (NEON).
xa_air_rt_w1d_x64_ew_routine(Rname, Vop, Vt, W, ShGrp, ShVec, Msk, Esz, Bcast, Tail) ->
    Step = case al_truthy(Bcast) of
        true -> [vstore, Vt, d, off, [Vop, [vload, Vt, x, off], vs]];
        false -> [vstore, Vt, d, off, [Vop, [vload, Vt, x, off], [vload, Vt, y, off]]]
    end,
    S0 = xa_air_rt_w1d_x64_subst_off(Step, 0),
    S1 = xa_air_rt_w1d_x64_subst_off(Step, W),
    S2 = xa_air_rt_w1d_x64_subst_off(Step, (2 * W)),
    S3 = xa_air_rt_w1d_x64_subst_off(Step, (3 * W)),
    Adv4 = case al_truthy(Bcast) of
        true -> [['set!', d, ['ptr+', d, grp]], ['set!', x, ['ptr+', x, grp]]];
        false -> [['set!', d, ['ptr+', d, grp]], ['set!', x, ['ptr+', x, grp]], ['set!', y, ['ptr+', y, grp]]]
    end,
    Adv1 = case al_truthy(Bcast) of
        true -> [['set!', d, ['ptr+', d, vw]], ['set!', x, ['ptr+', x, vw]]];
        false -> [['set!', d, ['ptr+', d, vw]], ['set!', x, ['ptr+', x, vw]], ['set!', y, ['ptr+', y, vw]]]
    end,
    Adve = case al_truthy(Bcast) of
        true -> [['set!', d, ['ptr+', d, Esz]], ['set!', x, ['ptr+', x, Esz]]];
        false -> [['set!', d, ['ptr+', d, Esz]], ['set!', x, ['ptr+', x, Esz]], ['set!', y, ['ptr+', y, Esz]]]
    end,
    GrpLoop = ([while, ['>', k, 0], S0, S1, S2, S3] ++ (xa_air_rt_w1d_x64_subst_sym_list(Adv4, grp, (4 * W)) ++ [['set!', k, ['-', k, 1]]])),
    VecLoop = ([while, ['>', k, 0], S0] ++ (xa_air_rt_w1d_x64_subst_sym_list(Adv1, vw, W) ++ [['set!', k, ['-', k, 1]]])),
    TailLoop = ([while, ['>', k, 0], Tail] ++ (Adve ++ [['set!', k, ['-', k, 1]]])),
    VsBind = case al_truthy(Bcast) of
        true -> [[vs, Vt, [vbcast, Vt, Bcast]]];
        false -> nil
    end,
    Body = ([['set!', k, [shr, n, ShGrp]], GrpLoop, ['set!', k, ['and', [shr, n, ShVec], 3]], VecLoop] ++ (case (W == 32) of
    true -> [[vzeroupper]];
    false -> nil
end ++ [['set!', k, ['and', n, Msk]], TailLoop, [ret]])),
    Params = case al_truthy(Bcast) of
        true -> [[dp, i64], [xp, i64], [n, i64], [sc, f64]];
        false -> [[dp, i64], [xp, i64], [yp, i64], [n, i64]]
    end,
    Binds = ([[d, ptr, ['i64->ptr', dp]], [x, ptr, ['i64->ptr', xp]]] ++ (case al_truthy(Bcast) of
    true -> nil;
    false -> [[y, ptr, ['i64->ptr', yp]]]
end ++ ([[k, i64, 0]] ++ VsBind))),
    [
        routine,
        Rname,
        Params,
        '->',
        nil,
        [attrs, noguard],
        [impl | [['x86-64', ['let' | [Binds | Body]]] | case (W == 16) of
            true -> [[aarch64, ['let' | [Binds | Body]]], [portable, [ret]]];
            false -> [[portable, [ret]]]
        end]]
    ].

%% Replaces the OFF placeholder of a vector step template with a byte offset.
xa_air_rt_w1d_x64_subst_off(Step, Off) ->
    xa_air_rt_w1d_x64_subst_sym(Step, off, Off).

%% Replaces symbol `from` with `to` throughout a nested statement template (explicit-stack tree walk).
xa_air_rt_w1d_x64_subst_sym(Form, From, To) ->
    al_car(xa_air_rt_w1d_x64_subst_sym_list([Form], From, To)).

%% Replaces symbol `from` with `to` in every form of a list of templates, rebuilding nested lists iteratively.
xa_air_rt_w1d_x64_subst_sym_list(Forms, From, To) ->
    xa_air_rt_w1d_x64_subst_walk([[Forms]], From, To).

%% Explicit-stack tree rebuild for `xa-air-rt-w1d-x64-subst-sym-list`: each frame is (pending . done-reversed).
xa_air_rt_w1d_x64_subst_walk(Stk, From, To) ->
    Fr = al_car(Stk),
    Pending = al_car(Fr),
    Done = al_cdr(Fr),
    case (Pending =:= nil orelse Pending =:= []) of
        true -> Built = lists:reverse(Done),
        case al_null(al_cdr(Stk)) of
            true -> Built;
            false ->
                Up = al_car(al_cdr(Stk)),
                xa_air_rt_w1d_x64_subst_walk([[al_car(Up) | [Built | al_cdr(Up)]] | al_cdr(al_cdr(Stk))], From, To)
        end;
        false -> case al_pairp(al_car(Pending)) of
            true -> xa_air_rt_w1d_x64_subst_walk(
                [[al_car(Pending)] | [[al_cdr(Pending) | Done] | al_cdr(Stk)]],
                From,
                To
            );
            false -> X = al_car(Pending),
            xa_air_rt_w1d_x64_subst_walk(
                [[al_cdr(Pending) | [case (X =:= From) of
                    true -> To;
                    false -> X
                end | Done]] | al_cdr(Stk)],
                From,
                To
            )
        end
    end.

%% Returns the generated x86-64 elementwise kernels (AVX2 and SSE2 variants) behind the f64/f32/i32 vector add/mul/
%% scale lane routines.
xa_air_rt_w1d_x64_ew_routines() ->
    [
        xa_air_rt_w1d_x64_ew_routine(
            "rt_w1x_f64_add_avx",
            vadd,
            [vec, f64, 4],
            32,
            4,
            2,
            3,
            8,
            nil,
            [store, f64, d, 0, [fadd, [load, f64, x, 0], [load, f64, y, 0]]]
        ),
        xa_air_rt_w1d_x64_ew_routine(
            "rt_w1x_f64_add_sse",
            vadd,
            [vec, f64, 2],
            16,
            3,
            1,
            1,
            8,
            nil,
            [store, f64, d, 0, [fadd, [load, f64, x, 0], [load, f64, y, 0]]]
        ),
        xa_air_rt_w1d_x64_ew_routine(
            "rt_w1x_f64_mul_avx",
            vmul,
            [vec, f64, 4],
            32,
            4,
            2,
            3,
            8,
            nil,
            [store, f64, d, 0, [fmul, [load, f64, x, 0], [load, f64, y, 0]]]
        ),
        xa_air_rt_w1d_x64_ew_routine(
            "rt_w1x_f64_mul_sse",
            vmul,
            [vec, f64, 2],
            16,
            3,
            1,
            1,
            8,
            nil,
            [store, f64, d, 0, [fmul, [load, f64, x, 0], [load, f64, y, 0]]]
        ),
        xa_air_rt_w1d_x64_ew_routine(
            "rt_w1x_f64_scale_avx",
            vmul,
            [vec, f64, 4],
            32,
            4,
            2,
            3,
            8,
            sc,
            [store, f64, d, 0, [fmul, [load, f64, x, 0], sc]]
        ),
        xa_air_rt_w1d_x64_ew_routine(
            "rt_w1x_f64_scale_sse",
            vmul,
            [vec, f64, 2],
            16,
            3,
            1,
            1,
            8,
            sc,
            [store, f64, d, 0, [fmul, [load, f64, x, 0], sc]]
        ),
        xa_air_rt_w1d_x64_ew_routine(
            "rt_w1x_f32_add_avx",
            vadd,
            [vec, f32, 8],
            32,
            5,
            3,
            7,
            4,
            nil,
            [store, f32, d, 0, ['f32-add', [load, f32, x, 0], [load, f32, y, 0]]]
        ),
        xa_air_rt_w1d_x64_ew_routine(
            "rt_w1x_f32_add_sse",
            vadd,
            [vec, f32, 4],
            16,
            4,
            2,
            3,
            4,
            nil,
            [store, f32, d, 0, ['f32-add', [load, f32, x, 0], [load, f32, y, 0]]]
        ),
        xa_air_rt_w1d_x64_ew_routine(
            "rt_w1x_f32_scale_avx",
            vmul,
            [vec, f32, 8],
            32,
            5,
            3,
            7,
            4,
            ['f64->f32', sc],
            [store, f32, d, 0, ['f32-mul', [load, f32, x, 0], ['f64->f32', sc]]]
        ),
        xa_air_rt_w1d_x64_ew_routine(
            "rt_w1x_f32_scale_sse",
            vmul,
            [vec, f32, 4],
            16,
            4,
            2,
            3,
            4,
            ['f64->f32', sc],
            [store, f32, d, 0, ['f32-mul', [load, f32, x, 0], ['f64->f32', sc]]]
        ),
        xa_air_rt_w1d_x64_ew_routine(
            "rt_w1x_i32_add_avx",
            vadd,
            [vec, i32, 8],
            32,
            5,
            3,
            7,
            4,
            nil,
            [
                store,
                i32,
                d,
                0,
                [trunc, i32, ['+', [sext, i64, [load, i32, x, 0]], [sext, i64, [load, i32, y, 0]]]]
            ]
        ),
        xa_air_rt_w1d_x64_ew_routine(
            "rt_w1x_i32_add_sse",
            vadd,
            [vec, i32, 4],
            16,
            4,
            2,
            3,
            4,
            nil,
            [
                store,
                i32,
                d,
                0,
                [trunc, i32, ['+', [sext, i64, [load, i32, x, 0]], [sext, i64, [load, i32, y, 0]]]]
            ]
        )
    ].

%% Names of the 16-byte SSE2 kernels whose x86-64 body is also their AArch64 (NEON) arm, unchanged.
xa_air_rt_w1d_a64_shared() ->
    ["rt_w1x_f64_sum_sse", "rt_w1x_f64_dot_sse", "rt_w1x_f64_axpy_sse"].

%% Gives each routine form named in `names` an aarch64 `impl` arm equal to its x86-64 arm; others pass through. Raises
%% unless every name matched exactly one routine, so a rename cannot leave a kernel on its portable stub.
xa_air_rt_w1d_share_x64_arms(Names, Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true ->
            case al_truthy(xa_air_rt_w1d_all_once_p(Names, Acc)) of
                true -> lists:reverse(Acc);
                false -> error("xa-air-rt-w1d: a shared x86-64 kernel name matches no routine or several")
            end;
        false ->
            F = al_car(Forms),
            xa_air_rt_w1d_share_x64_arms(
                Names,
                al_cdr(Forms),
                [case al_truthy(xa_air_rt_w1d_in_list_p(al_nth(1, F), Names)) of
                    true -> xa_air_rt_w1d_add_a64_arm(F);
                    false -> F
                end | Acc]
            )
    end.

%% Number of routine forms in `forms` named `name`.
xa_air_rt_w1d_name_count(Forms, Name, N) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> N;
        false ->
            xa_air_rt_w1d_name_count(
                al_cdr(Forms),
                Name,
                case (al_nth(1, al_car(Forms)) =:= Name) of
                    true -> al_wrap((N + 1));
                    false -> N
                end
            )
    end.

%% Whether every name in `names` names exactly one routine form in `forms`.
xa_air_rt_w1d_all_once_p(Names, Forms) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> true;
        false -> case (not (xa_air_rt_w1d_name_count(Forms, al_car(Names), 0) == 1)) of
            true -> nil;
            false -> xa_air_rt_w1d_all_once_p(al_cdr(Names), Forms)
        end
    end.

%% Whether an `impl` arm list already has an arm for target symbol `tgt`.
xa_air_rt_w1d_has_arm_p(Arms, Tgt) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Arms)) andalso (al_car(al_car(Arms)) =:= Tgt)) of
            true -> true;
            false -> xa_air_rt_w1d_has_arm_p(al_cdr(Arms), Tgt)
        end
    end.

%% Inserts `(aarch64 . S)` right after the `(x86-64 . S)` arm of a `(routine name params -> rets (attrs ...) (impl ...))`
%% form, raising if the form does not have that shape or already has an aarch64 arm.
xa_air_rt_w1d_add_a64_arm(F) ->
    Impl = al_nth(6, F),
    X86 = case ((is_list(Impl) andalso Impl =/= []) andalso (al_car(Impl) =:= impl)) of
        true -> al_nth(1, Impl);
        false -> nil
    end,
    case (not ((is_list(X86) andalso X86 =/= []) andalso
        (al_car(X86) =:= 'x86-64') andalso
        (xa_list_len(F) == 7) andalso
        (not al_truthy(xa_air_rt_w1d_has_arm_p(al_cdr(Impl), aarch64))))) of
        true -> error(("xa-air-rt-w1d: cannot share the x86-64 arm of " ++ al_str(al_nth(1, F))));
        false ->
            [
                al_nth(0, F),
                al_nth(1, F),
                al_nth(2, F),
                al_nth(3, F),
                al_nth(4, F),
                al_nth(5, F),
                [impl | [X86 | [[aarch64 | al_cdr(X86)] | al_cdr(al_cdr(Impl))]]]
            ]
    end.

%% Returns the register-resident SIMD kernels behind the f64/f32/i32/u8 vector primitives and byte scans. Each keeps the
%% exact lane grouping and reduction order of its portable caller (and of the legacy x86-64 runtime), so results are
%% bit-identical; 256-bit (AVX2) regions end in a single vzeroupper. AArch64 mirrors the AVX2+FMA order
%% (rt_has_avx2_fma = 1): the `_avx` routines carry 128-bit NEON arms of the same order and the 16-byte SSE2 bodies
%% double as NEON arms (xa-air-rt-w1d-a64-shared). Only the x86-64 and aarch64 arms of the callers' `impl` forms reach
%% them, so their portable arms are unreachable stubs.
xa_air_rt_w1d_x64_simd_routines() ->
    xa_append_fast(
        xa_air_rt_w1d_x64_ew_routines(),
        xa_air_rt_w1d_share_x64_arms(
            xa_air_rt_w1d_a64_shared(),
            [
                [
                    routine,
                    "rt_w1x_f64_sum_avx",
                    [[p, ptr], [m, i64]],
                    '->',
                    [f64],
                    [attrs, noguard],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'let',
                                [
                                    [y0, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                    [y1, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                    [y2, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                    [y3, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                    [cur, ptr, p],
                                    [k, i64, 0],
                                    [lim16, i64, ['and', m, -16]],
                                    [lim32, i64, ['and', m, -32]],
                                    [res, f64, [f, 0.0]]
                                ],
                                [
                                    while,
                                    ['<', k, lim32],
                                    ['set!', y0, [vadd, y0, [vload, [vec, f64, 4], cur, 0]]],
                                    ['set!', y1, [vadd, y1, [vload, [vec, f64, 4], cur, 32]]],
                                    ['set!', y2, [vadd, y2, [vload, [vec, f64, 4], cur, 64]]],
                                    ['set!', y3, [vadd, y3, [vload, [vec, f64, 4], cur, 96]]],
                                    ['set!', y0, [vadd, y0, [vload, [vec, f64, 4], cur, 128]]],
                                    ['set!', y1, [vadd, y1, [vload, [vec, f64, 4], cur, 160]]],
                                    ['set!', y2, [vadd, y2, [vload, [vec, f64, 4], cur, 192]]],
                                    ['set!', y3, [vadd, y3, [vload, [vec, f64, 4], cur, 224]]],
                                    ['set!', cur, ['ptr+', cur, 256]],
                                    ['set!', k, ['+', k, 32]]
                                ],
                                [
                                    'if',
                                    ['<', k, lim16],
                                    [
                                        progn,
                                        ['set!', y0, [vadd, y0, [vload, [vec, f64, 4], cur, 0]]],
                                        ['set!', y1, [vadd, y1, [vload, [vec, f64, 4], cur, 32]]],
                                        ['set!', y2, [vadd, y2, [vload, [vec, f64, 4], cur, 64]]],
                                        ['set!', y3, [vadd, y3, [vload, [vec, f64, 4], cur, 96]]],
                                        ['set!', cur, ['ptr+', cur, 128]],
                                        ['set!', k, ['+', k, 16]]
                                    ]
                                ],
                                ['set!', y0, [vadd, y0, y1]],
                                ['set!', y2, [vadd, y2, y3]],
                                ['set!', y0, [vadd, y0, y2]],
                                [
                                    while,
                                    ['<=', ['+', k, 4], m],
                                    ['set!', y0, [vadd, y0, [vload, [vec, f64, 4], cur, 0]]],
                                    ['set!', cur, ['ptr+', cur, 32]],
                                    ['set!', k, ['+', k, 4]]
                                ],
                                [
                                    'let*',
                                    [
                                        [hi, [vec, f64, 2], [vget, [vec, f64, 2], y0, 1]],
                                        [lo, [vec, f64, 2], [vget, [vec, f64, 2], y0, 0]]
                                    ],
                                    [vzeroupper],
                                    [
                                        'let',
                                        [[x, [vec, f64, 2], [vadd, lo, hi]]],
                                        [
                                            'if',
                                            ['<=', ['+', k, 2], m],
                                            [
                                                progn,
                                                ['set!', x, [vadd, x, [vload, [vec, f64, 2], cur, 0]]],
                                                ['set!', cur, ['ptr+', cur, 16]],
                                                ['set!', k, ['+', k, 2]]
                                            ]
                                        ],
                                        ['set!', res, [fadd, [vget, f64, x, 0], [vget, f64, x, 1]]],
                                        ['if', ['<', k, m], ['set!', res, [fadd, res, [load, f64, cur, 0]]]]
                                    ]
                                ],
                                [ret, res]
                            ]
                        ],
                        [
                            aarch64,
                            [
                                'let',
                                [
                                    [a0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [b0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [a1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [b1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [a2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [b2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [a3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [b3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [cur, ptr, p],
                                    [k, i64, 0],
                                    [lim16, i64, ['and', m, -16]],
                                    [res, f64, [f, 0.0]]
                                ],
                                [
                                    while,
                                    ['<', k, lim16],
                                    ['set!', a0, [vadd, a0, [vload, [vec, f64, 2], cur, 0]]],
                                    ['set!', b0, [vadd, b0, [vload, [vec, f64, 2], cur, 16]]],
                                    ['set!', a1, [vadd, a1, [vload, [vec, f64, 2], cur, 32]]],
                                    ['set!', b1, [vadd, b1, [vload, [vec, f64, 2], cur, 48]]],
                                    ['set!', a2, [vadd, a2, [vload, [vec, f64, 2], cur, 64]]],
                                    ['set!', b2, [vadd, b2, [vload, [vec, f64, 2], cur, 80]]],
                                    ['set!', a3, [vadd, a3, [vload, [vec, f64, 2], cur, 96]]],
                                    ['set!', b3, [vadd, b3, [vload, [vec, f64, 2], cur, 112]]],
                                    ['set!', cur, ['ptr+', cur, 128]],
                                    ['set!', k, ['+', k, 16]]
                                ],
                                ['set!', a0, [vadd, a0, a1]],
                                ['set!', b0, [vadd, b0, b1]],
                                ['set!', a2, [vadd, a2, a3]],
                                ['set!', b2, [vadd, b2, b3]],
                                ['set!', a0, [vadd, a0, a2]],
                                ['set!', b0, [vadd, b0, b2]],
                                [
                                    while,
                                    ['<=', ['+', k, 4], m],
                                    ['set!', a0, [vadd, a0, [vload, [vec, f64, 2], cur, 0]]],
                                    ['set!', b0, [vadd, b0, [vload, [vec, f64, 2], cur, 16]]],
                                    ['set!', cur, ['ptr+', cur, 32]],
                                    ['set!', k, ['+', k, 4]]
                                ],
                                [
                                    'let',
                                    [[x, [vec, f64, 2], [vadd, a0, b0]]],
                                    [
                                        'if',
                                        ['<=', ['+', k, 2], m],
                                        [
                                            progn,
                                            ['set!', x, [vadd, x, [vload, [vec, f64, 2], cur, 0]]],
                                            ['set!', cur, ['ptr+', cur, 16]],
                                            ['set!', k, ['+', k, 2]]
                                        ]
                                    ],
                                    ['set!', res, [fadd, [vget, f64, x, 0], [vget, f64, x, 1]]],
                                    ['if', ['<', k, m], ['set!', res, [fadd, res, [load, f64, cur, 0]]]]
                                ],
                                [ret, res]
                            ]
                        ],
                        [portable, [ret, [f, 0.0]]]
                    ]
                ],
                [
                    routine,
                    "rt_w1x_f64_sum_sse",
                    [[p, ptr], [m, i64]],
                    '->',
                    [f64],
                    [attrs, noguard],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'let',
                                [
                                    [x0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [x1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [x2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [x3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [cur, ptr, p],
                                    [k, i64, 0],
                                    [lim8, i64, ['and', m, -8]],
                                    [res, f64, [f, 0.0]]
                                ],
                                [
                                    while,
                                    ['<', k, lim8],
                                    ['set!', x0, [vadd, x0, [vload, [vec, f64, 2], cur, 0]]],
                                    ['set!', x1, [vadd, x1, [vload, [vec, f64, 2], cur, 16]]],
                                    ['set!', x2, [vadd, x2, [vload, [vec, f64, 2], cur, 32]]],
                                    ['set!', x3, [vadd, x3, [vload, [vec, f64, 2], cur, 48]]],
                                    ['set!', cur, ['ptr+', cur, 64]],
                                    ['set!', k, ['+', k, 8]]
                                ],
                                ['set!', x0, [vadd, x0, x1]],
                                ['set!', x2, [vadd, x2, x3]],
                                ['set!', x0, [vadd, x0, x2]],
                                [
                                    while,
                                    ['<=', ['+', k, 2], m],
                                    ['set!', x0, [vadd, x0, [vload, [vec, f64, 2], cur, 0]]],
                                    ['set!', cur, ['ptr+', cur, 16]],
                                    ['set!', k, ['+', k, 2]]
                                ],
                                ['set!', res, [fadd, [vget, f64, x0, 0], [vget, f64, x0, 1]]],
                                ['if', ['<', k, m], ['set!', res, [fadd, res, [load, f64, cur, 0]]]],
                                [ret, res]
                            ]
                        ],
                        [portable, [ret, [f, 0.0]]]
                    ]
                ],
                [
                    routine,
                    "rt_w1x_f64_dot_avx",
                    [[pa, ptr], [pb, ptr], [m, i64]],
                    '->',
                    [f64],
                    [attrs, noguard],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'let',
                                [
                                    [y0, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                    [y1, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                    [y2, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                    [y3, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                    [ca, ptr, pa],
                                    [cb, ptr, pb],
                                    [k, i64, 0],
                                    [lim16, i64, ['and', m, -16]],
                                    [lim32, i64, ['and', m, -32]],
                                    [res, f64, [f, 0.0]]
                                ],
                                [
                                    while,
                                    ['<', k, lim32],
                                    ['set!', y0, [vfma, [vload, [vec, f64, 4], ca, 0], [vload, [vec, f64, 4], cb, 0], y0]],
                                    ['set!', y1, [vfma, [vload, [vec, f64, 4], ca, 32], [vload, [vec, f64, 4], cb, 32], y1]],
                                    ['set!', y2, [vfma, [vload, [vec, f64, 4], ca, 64], [vload, [vec, f64, 4], cb, 64], y2]],
                                    ['set!', y3, [vfma, [vload, [vec, f64, 4], ca, 96], [vload, [vec, f64, 4], cb, 96], y3]],
                                    ['set!', y0, [vfma, [vload, [vec, f64, 4], ca, 128], [vload, [vec, f64, 4], cb, 128], y0]],
                                    ['set!', y1, [vfma, [vload, [vec, f64, 4], ca, 160], [vload, [vec, f64, 4], cb, 160], y1]],
                                    ['set!', y2, [vfma, [vload, [vec, f64, 4], ca, 192], [vload, [vec, f64, 4], cb, 192], y2]],
                                    ['set!', y3, [vfma, [vload, [vec, f64, 4], ca, 224], [vload, [vec, f64, 4], cb, 224], y3]],
                                    ['set!', ca, ['ptr+', ca, 256]],
                                    ['set!', cb, ['ptr+', cb, 256]],
                                    ['set!', k, ['+', k, 32]]
                                ],
                                [
                                    'if',
                                    ['<', k, lim16],
                                    [
                                        progn,
                                        ['set!', y0, [vfma, [vload, [vec, f64, 4], ca, 0], [vload, [vec, f64, 4], cb, 0], y0]],
                                        ['set!', y1, [vfma, [vload, [vec, f64, 4], ca, 32], [vload, [vec, f64, 4], cb, 32], y1]],
                                        ['set!', y2, [vfma, [vload, [vec, f64, 4], ca, 64], [vload, [vec, f64, 4], cb, 64], y2]],
                                        ['set!', y3, [vfma, [vload, [vec, f64, 4], ca, 96], [vload, [vec, f64, 4], cb, 96], y3]],
                                        ['set!', ca, ['ptr+', ca, 128]],
                                        ['set!', cb, ['ptr+', cb, 128]],
                                        ['set!', k, ['+', k, 16]]
                                    ]
                                ],
                                ['set!', y0, [vadd, y0, y1]],
                                ['set!', y2, [vadd, y2, y3]],
                                ['set!', y0, [vadd, y0, y2]],
                                [
                                    while,
                                    ['<=', ['+', k, 4], m],
                                    ['set!', y0, [vfma, [vload, [vec, f64, 4], ca, 0], [vload, [vec, f64, 4], cb, 0], y0]],
                                    ['set!', ca, ['ptr+', ca, 32]],
                                    ['set!', cb, ['ptr+', cb, 32]],
                                    ['set!', k, ['+', k, 4]]
                                ],
                                [
                                    'let*',
                                    [
                                        [hi, [vec, f64, 2], [vget, [vec, f64, 2], y0, 1]],
                                        [lo, [vec, f64, 2], [vget, [vec, f64, 2], y0, 0]]
                                    ],
                                    [vzeroupper],
                                    [
                                        'let',
                                        [[x, [vec, f64, 2], [vadd, lo, hi]]],
                                        [
                                            'if',
                                            ['<=', ['+', k, 2], m],
                                            [
                                                progn,
                                                ['set!', x, [vadd, x, [vmul, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0]]]],
                                                ['set!', ca, ['ptr+', ca, 16]],
                                                ['set!', cb, ['ptr+', cb, 16]],
                                                ['set!', k, ['+', k, 2]]
                                            ]
                                        ],
                                        ['set!', res, [fadd, [vget, f64, x, 0], [vget, f64, x, 1]]],
                                        ['if', ['<', k, m], ['set!', res, [fadd, res, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]]]
                                    ]
                                ],
                                [ret, res]
                            ]
                        ],
                        [
                            aarch64,
                            [
                                'let',
                                [
                                    [a0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [b0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [a1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [b1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [a2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [b2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [a3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [b3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [ca, ptr, pa],
                                    [cb, ptr, pb],
                                    [k, i64, 0],
                                    [lim16, i64, ['and', m, -16]],
                                    [res, f64, [f, 0.0]]
                                ],
                                [
                                    while,
                                    ['<', k, lim16],
                                    ['set!', a0, [vfma, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0], a0]],
                                    ['set!', b0, [vfma, [vload, [vec, f64, 2], ca, 16], [vload, [vec, f64, 2], cb, 16], b0]],
                                    ['set!', a1, [vfma, [vload, [vec, f64, 2], ca, 32], [vload, [vec, f64, 2], cb, 32], a1]],
                                    ['set!', b1, [vfma, [vload, [vec, f64, 2], ca, 48], [vload, [vec, f64, 2], cb, 48], b1]],
                                    ['set!', a2, [vfma, [vload, [vec, f64, 2], ca, 64], [vload, [vec, f64, 2], cb, 64], a2]],
                                    ['set!', b2, [vfma, [vload, [vec, f64, 2], ca, 80], [vload, [vec, f64, 2], cb, 80], b2]],
                                    ['set!', a3, [vfma, [vload, [vec, f64, 2], ca, 96], [vload, [vec, f64, 2], cb, 96], a3]],
                                    ['set!', b3, [vfma, [vload, [vec, f64, 2], ca, 112], [vload, [vec, f64, 2], cb, 112], b3]],
                                    ['set!', ca, ['ptr+', ca, 128]],
                                    ['set!', cb, ['ptr+', cb, 128]],
                                    ['set!', k, ['+', k, 16]]
                                ],
                                ['set!', a0, [vadd, a0, a1]],
                                ['set!', b0, [vadd, b0, b1]],
                                ['set!', a2, [vadd, a2, a3]],
                                ['set!', b2, [vadd, b2, b3]],
                                ['set!', a0, [vadd, a0, a2]],
                                ['set!', b0, [vadd, b0, b2]],
                                [
                                    while,
                                    ['<=', ['+', k, 4], m],
                                    ['set!', a0, [vfma, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0], a0]],
                                    ['set!', b0, [vfma, [vload, [vec, f64, 2], ca, 16], [vload, [vec, f64, 2], cb, 16], b0]],
                                    ['set!', ca, ['ptr+', ca, 32]],
                                    ['set!', cb, ['ptr+', cb, 32]],
                                    ['set!', k, ['+', k, 4]]
                                ],
                                [
                                    'let',
                                    [[x, [vec, f64, 2], [vadd, a0, b0]]],
                                    [
                                        'if',
                                        ['<=', ['+', k, 2], m],
                                        [
                                            progn,
                                            ['set!', x, [vadd, x, [vmul, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0]]]],
                                            ['set!', ca, ['ptr+', ca, 16]],
                                            ['set!', cb, ['ptr+', cb, 16]],
                                            ['set!', k, ['+', k, 2]]
                                        ]
                                    ],
                                    ['set!', res, [fadd, [vget, f64, x, 0], [vget, f64, x, 1]]],
                                    ['if', ['<', k, m], ['set!', res, [fadd, res, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]]]
                                ],
                                [ret, res]
                            ]
                        ],
                        [portable, [ret, [f, 0.0]]]
                    ]
                ],
                [
                    routine,
                    "rt_w1x_f64_dot_sse",
                    [[pa, ptr], [pb, ptr], [m, i64]],
                    '->',
                    [f64],
                    [attrs, noguard],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'let',
                                [
                                    [x0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [x1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [x2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [x3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [ca, ptr, pa],
                                    [cb, ptr, pb],
                                    [k, i64, 0],
                                    [lim8, i64, ['and', m, -8]],
                                    [res, f64, [f, 0.0]]
                                ],
                                [
                                    while,
                                    ['<', k, lim8],
                                    ['set!', x0, [vadd, x0, [vmul, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0]]]],
                                    ['set!', x1, [vadd, x1, [vmul, [vload, [vec, f64, 2], ca, 16], [vload, [vec, f64, 2], cb, 16]]]],
                                    ['set!', x2, [vadd, x2, [vmul, [vload, [vec, f64, 2], ca, 32], [vload, [vec, f64, 2], cb, 32]]]],
                                    ['set!', x3, [vadd, x3, [vmul, [vload, [vec, f64, 2], ca, 48], [vload, [vec, f64, 2], cb, 48]]]],
                                    ['set!', ca, ['ptr+', ca, 64]],
                                    ['set!', cb, ['ptr+', cb, 64]],
                                    ['set!', k, ['+', k, 8]]
                                ],
                                ['set!', x0, [vadd, x0, x1]],
                                ['set!', x2, [vadd, x2, x3]],
                                ['set!', x0, [vadd, x0, x2]],
                                [
                                    while,
                                    ['<=', ['+', k, 2], m],
                                    ['set!', x0, [vadd, x0, [vmul, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0]]]],
                                    ['set!', ca, ['ptr+', ca, 16]],
                                    ['set!', cb, ['ptr+', cb, 16]],
                                    ['set!', k, ['+', k, 2]]
                                ],
                                ['set!', res, [fadd, [vget, f64, x0, 0], [vget, f64, x0, 1]]],
                                ['if', ['<', k, m], ['set!', res, [fadd, res, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]]],
                                [ret, res]
                            ]
                        ],
                        [portable, [ret, [f, 0.0]]]
                    ]
                ],
                [
                    routine,
                    "rt_w1x_f64_axpy_avx",
                    [[dp, i64], [px, i64], [py, i64], [nf, i64], [nu, i64], [sc, f64]],
                    '->',
                    nil,
                    [attrs, noguard],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'let',
                                [
                                    [d, ptr, ['i64->ptr', dp]],
                                    [x, ptr, ['i64->ptr', px]],
                                    [y, ptr, ['i64->ptr', py]],
                                    [vs, [vec, f64, 4], [vbcast, [vec, f64, 4], sc]],
                                    [k, i64, [shr, nf, 2]]
                                ],
                                [
                                    while,
                                    ['>', k, 0],
                                    [
                                        vstore,
                                        [vec, f64, 4],
                                        d,
                                        0,
                                        [vfma, vs, [vload, [vec, f64, 4], x, 0], [vload, [vec, f64, 4], y, 0]]
                                    ],
                                    [
                                        vstore,
                                        [vec, f64, 4],
                                        d,
                                        32,
                                        [vfma, vs, [vload, [vec, f64, 4], x, 32], [vload, [vec, f64, 4], y, 32]]
                                    ],
                                    [
                                        vstore,
                                        [vec, f64, 4],
                                        d,
                                        64,
                                        [vfma, vs, [vload, [vec, f64, 4], x, 64], [vload, [vec, f64, 4], y, 64]]
                                    ],
                                    [
                                        vstore,
                                        [vec, f64, 4],
                                        d,
                                        96,
                                        [vfma, vs, [vload, [vec, f64, 4], x, 96], [vload, [vec, f64, 4], y, 96]]
                                    ],
                                    ['set!', d, ['ptr+', d, 128]],
                                    ['set!', x, ['ptr+', x, 128]],
                                    ['set!', y, ['ptr+', y, 128]],
                                    ['set!', k, ['-', k, 1]]
                                ],
                                ['set!', k, ['and', nf, 3]],
                                [
                                    while,
                                    ['>', k, 0],
                                    [
                                        vstore,
                                        [vec, f64, 4],
                                        d,
                                        0,
                                        [vfma, vs, [vload, [vec, f64, 4], x, 0], [vload, [vec, f64, 4], y, 0]]
                                    ],
                                    ['set!', d, ['ptr+', d, 32]],
                                    ['set!', x, ['ptr+', x, 32]],
                                    ['set!', y, ['ptr+', y, 32]],
                                    ['set!', k, ['-', k, 1]]
                                ],
                                [vzeroupper],
                                ['set!', k, nu],
                                [
                                    while,
                                    ['>', k, 0],
                                    [store, f64, d, 0, [fadd, [fmul, [load, f64, x, 0], sc], [load, f64, y, 0]]],
                                    ['set!', d, ['ptr+', d, 8]],
                                    ['set!', x, ['ptr+', x, 8]],
                                    ['set!', y, ['ptr+', y, 8]],
                                    ['set!', k, ['-', k, 1]]
                                ],
                                [ret]
                            ]
                        ],
                        [
                            aarch64,
                            [
                                'let',
                                [
                                    [d, ptr, ['i64->ptr', dp]],
                                    [x, ptr, ['i64->ptr', px]],
                                    [y, ptr, ['i64->ptr', py]],
                                    [vs, [vec, f64, 2], [vbcast, [vec, f64, 2], sc]],
                                    [k, i64, nf]
                                ],
                                [
                                    while,
                                    ['>', k, 0],
                                    [
                                        'let*',
                                        [
                                            [y0, [vec, f64, 2], [vload, [vec, f64, 2], y, 0]],
                                            [y1, [vec, f64, 2], [vload, [vec, f64, 2], y, 16]],
                                            [x0, [vec, f64, 2], [vload, [vec, f64, 2], x, 0]],
                                            [x1, [vec, f64, 2], [vload, [vec, f64, 2], x, 16]],
                                            [r0, [vec, f64, 2], [vfma, vs, x0, y0]],
                                            [r1, [vec, f64, 2], [vfma, vs, x1, y1]]
                                        ],
                                        [vstore, [vec, f64, 2], d, 0, r0],
                                        [vstore, [vec, f64, 2], d, 16, r1]
                                    ],
                                    ['set!', d, ['ptr+', d, 32]],
                                    ['set!', x, ['ptr+', x, 32]],
                                    ['set!', y, ['ptr+', y, 32]],
                                    ['set!', k, ['-', k, 1]]
                                ],
                                ['set!', k, nu],
                                [
                                    while,
                                    ['>', k, 0],
                                    [store, f64, d, 0, [fadd, [fmul, [load, f64, x, 0], sc], [load, f64, y, 0]]],
                                    ['set!', d, ['ptr+', d, 8]],
                                    ['set!', x, ['ptr+', x, 8]],
                                    ['set!', y, ['ptr+', y, 8]],
                                    ['set!', k, ['-', k, 1]]
                                ],
                                [ret]
                            ]
                        ],
                        [portable, [ret]]
                    ]
                ],
                [
                    routine,
                    "rt_w1x_f64_axpy_sse",
                    [[dp, i64], [px, i64], [py, i64], [nu, i64], [sc, f64]],
                    '->',
                    nil,
                    [attrs, noguard],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'let',
                                [
                                    [d, ptr, ['i64->ptr', dp]],
                                    [x, ptr, ['i64->ptr', px]],
                                    [y, ptr, ['i64->ptr', py]],
                                    [vs, [vec, f64, 2], [vbcast, [vec, f64, 2], sc]],
                                    [k, i64, [shr, nu, 1]]
                                ],
                                [
                                    while,
                                    ['>', k, 0],
                                    [
                                        vstore,
                                        [vec, f64, 2],
                                        d,
                                        0,
                                        [vadd, [vmul, [vload, [vec, f64, 2], x, 0], vs], [vload, [vec, f64, 2], y, 0]]
                                    ],
                                    ['set!', d, ['ptr+', d, 16]],
                                    ['set!', x, ['ptr+', x, 16]],
                                    ['set!', y, ['ptr+', y, 16]],
                                    ['set!', k, ['-', k, 1]]
                                ],
                                [
                                    'if',
                                    ['!=', ['and', nu, 1], 0],
                                    [store, f64, d, 0, [fadd, [fmul, [load, f64, x, 0], sc], [load, f64, y, 0]]]
                                ],
                                [ret]
                            ]
                        ],
                        [portable, [ret]]
                    ]
                ],
                [
                    routine,
                    "rt_w1x_f32_sum_avx",
                    [[p, i64], [m, i64]],
                    '->',
                    [f64],
                    [attrs, noguard],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'let',
                                [
                                    [y0, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                    [y1, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                    [y2, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                    [y3, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                    [cur, ptr, ['i64->ptr', p]],
                                    [k, i64, 0],
                                    [lim16, i64, ['and', m, -16]],
                                    [lim32, i64, ['and', m, -32]],
                                    [acc, f64, [f, 0.0]]
                                ],
                                [
                                    while,
                                    ['<', k, lim32],
                                    ['set!', y0, [vadd, y0, [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cur, 0]]]],
                                    ['set!', y1, [vadd, y1, [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cur, 16]]]],
                                    ['set!', y2, [vadd, y2, [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cur, 32]]]],
                                    ['set!', y3, [vadd, y3, [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cur, 48]]]],
                                    ['set!', y0, [vadd, y0, [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cur, 64]]]],
                                    ['set!', y1, [vadd, y1, [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cur, 80]]]],
                                    ['set!', y2, [vadd, y2, [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cur, 96]]]],
                                    ['set!', y3, [vadd, y3, [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cur, 112]]]],
                                    ['set!', cur, ['ptr+', cur, 128]],
                                    ['set!', k, ['+', k, 32]]
                                ],
                                [
                                    'if',
                                    ['<', k, lim16],
                                    [
                                        progn,
                                        ['set!', y0, [vadd, y0, [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cur, 0]]]],
                                        ['set!', y1, [vadd, y1, [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cur, 16]]]],
                                        ['set!', y2, [vadd, y2, [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cur, 32]]]],
                                        ['set!', y3, [vadd, y3, [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cur, 48]]]],
                                        ['set!', cur, ['ptr+', cur, 64]],
                                        ['set!', k, ['+', k, 16]]
                                    ]
                                ],
                                ['set!', y0, [vadd, y0, y1]],
                                ['set!', y2, [vadd, y2, y3]],
                                ['set!', y0, [vadd, y0, y2]],
                                [
                                    while,
                                    ['<=', ['+', k, 4], m],
                                    ['set!', y0, [vadd, y0, [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cur, 0]]]],
                                    ['set!', cur, ['ptr+', cur, 16]],
                                    ['set!', k, ['+', k, 4]]
                                ],
                                [
                                    'let*',
                                    [
                                        [hi, [vec, f64, 2], [vget, [vec, f64, 2], y0, 1]],
                                        [lo, [vec, f64, 2], [vget, [vec, f64, 2], y0, 0]]
                                    ],
                                    [vzeroupper],
                                    [
                                        'set!',
                                        acc,
                                        [
                                            fadd,
                                            [fadd, [fadd, [fadd, acc, [vget, f64, lo, 0]], [vget, f64, lo, 1]], [vget, f64, hi, 0]],
                                            [vget, f64, hi, 1]
                                        ]
                                    ]
                                ],
                                [
                                    while,
                                    ['<', k, m],
                                    ['set!', acc, [fadd, acc, ['f32->f64', [load, f32, cur, 0]]]],
                                    ['set!', cur, ['ptr+', cur, 4]],
                                    ['set!', k, ['+', k, 1]]
                                ],
                                [ret, acc]
                            ]
                        ],
                        [
                            aarch64,
                            [
                                'let',
                                [
                                    [a0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [b0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [a1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [b1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [a2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [b2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [a3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [b3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [cur, ptr, ['i64->ptr', p]],
                                    [k, i64, 0],
                                    [lim16, i64, ['and', m, -16]],
                                    [acc, f64, [f, 0.0]]
                                ],
                                [
                                    while,
                                    ['<', k, lim16],
                                    ['set!', a0, [vadd, a0, [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cur, 0]]]],
                                    ['set!', b0, [vadd, b0, [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cur, 8]]]],
                                    ['set!', a1, [vadd, a1, [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cur, 16]]]],
                                    ['set!', b1, [vadd, b1, [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cur, 24]]]],
                                    ['set!', a2, [vadd, a2, [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cur, 32]]]],
                                    ['set!', b2, [vadd, b2, [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cur, 40]]]],
                                    ['set!', a3, [vadd, a3, [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cur, 48]]]],
                                    ['set!', b3, [vadd, b3, [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cur, 56]]]],
                                    ['set!', cur, ['ptr+', cur, 64]],
                                    ['set!', k, ['+', k, 16]]
                                ],
                                ['set!', a0, [vadd, a0, a1]],
                                ['set!', b0, [vadd, b0, b1]],
                                ['set!', a2, [vadd, a2, a3]],
                                ['set!', b2, [vadd, b2, b3]],
                                ['set!', a0, [vadd, a0, a2]],
                                ['set!', b0, [vadd, b0, b2]],
                                [
                                    while,
                                    ['<=', ['+', k, 4], m],
                                    ['set!', a0, [vadd, a0, [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cur, 0]]]],
                                    ['set!', b0, [vadd, b0, [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cur, 8]]]],
                                    ['set!', cur, ['ptr+', cur, 16]],
                                    ['set!', k, ['+', k, 4]]
                                ],
                                [
                                    'set!',
                                    acc,
                                    [
                                        fadd,
                                        [fadd, [fadd, [fadd, acc, [vget, f64, a0, 0]], [vget, f64, a0, 1]], [vget, f64, b0, 0]],
                                        [vget, f64, b0, 1]
                                    ]
                                ],
                                [
                                    while,
                                    ['<', k, m],
                                    ['set!', acc, [fadd, acc, ['f32->f64', [load, f32, cur, 0]]]],
                                    ['set!', cur, ['ptr+', cur, 4]],
                                    ['set!', k, ['+', k, 1]]
                                ],
                                [ret, acc]
                            ]
                        ],
                        [portable, [ret, [f, 0.0]]]
                    ]
                ],
                [
                    routine,
                    "rt_w1x_f32_dot_avx",
                    [[pa, i64], [pb, i64], [m, i64]],
                    '->',
                    [f64],
                    [attrs, noguard],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'let',
                                [
                                    [y0, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                    [y1, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                    [y2, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                    [y3, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                                    [ca, ptr, ['i64->ptr', pa]],
                                    [cb, ptr, ['i64->ptr', pb]],
                                    [k, i64, 0],
                                    [lim16, i64, ['and', m, -16]],
                                    [lim32, i64, ['and', m, -32]],
                                    [acc, f64, [f, 0.0]]
                                ],
                                [
                                    while,
                                    ['<', k, lim32],
                                    [
                                        'set!',
                                        y0,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], ca, 0]],
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cb, 0]],
                                            y0
                                        ]
                                    ],
                                    [
                                        'set!',
                                        y1,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], ca, 16]],
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cb, 16]],
                                            y1
                                        ]
                                    ],
                                    [
                                        'set!',
                                        y2,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], ca, 32]],
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cb, 32]],
                                            y2
                                        ]
                                    ],
                                    [
                                        'set!',
                                        y3,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], ca, 48]],
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cb, 48]],
                                            y3
                                        ]
                                    ],
                                    [
                                        'set!',
                                        y0,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], ca, 64]],
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cb, 64]],
                                            y0
                                        ]
                                    ],
                                    [
                                        'set!',
                                        y1,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], ca, 80]],
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cb, 80]],
                                            y1
                                        ]
                                    ],
                                    [
                                        'set!',
                                        y2,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], ca, 96]],
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cb, 96]],
                                            y2
                                        ]
                                    ],
                                    [
                                        'set!',
                                        y3,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], ca, 112]],
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cb, 112]],
                                            y3
                                        ]
                                    ],
                                    ['set!', ca, ['ptr+', ca, 128]],
                                    ['set!', cb, ['ptr+', cb, 128]],
                                    ['set!', k, ['+', k, 32]]
                                ],
                                [
                                    'if',
                                    ['<', k, lim16],
                                    [
                                        progn,
                                        [
                                            'set!',
                                            y0,
                                            [
                                                vfma,
                                                [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], ca, 0]],
                                                [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cb, 0]],
                                                y0
                                            ]
                                        ],
                                        [
                                            'set!',
                                            y1,
                                            [
                                                vfma,
                                                [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], ca, 16]],
                                                [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cb, 16]],
                                                y1
                                            ]
                                        ],
                                        [
                                            'set!',
                                            y2,
                                            [
                                                vfma,
                                                [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], ca, 32]],
                                                [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cb, 32]],
                                                y2
                                            ]
                                        ],
                                        [
                                            'set!',
                                            y3,
                                            [
                                                vfma,
                                                [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], ca, 48]],
                                                [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cb, 48]],
                                                y3
                                            ]
                                        ],
                                        ['set!', ca, ['ptr+', ca, 64]],
                                        ['set!', cb, ['ptr+', cb, 64]],
                                        ['set!', k, ['+', k, 16]]
                                    ]
                                ],
                                ['set!', y0, [vadd, y0, y1]],
                                ['set!', y2, [vadd, y2, y3]],
                                ['set!', y0, [vadd, y0, y2]],
                                [
                                    while,
                                    ['<=', ['+', k, 4], m],
                                    [
                                        'set!',
                                        y0,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], ca, 0]],
                                            [vwiden, [vec, f64, 4], [vload, [vec, f32, 4], cb, 0]],
                                            y0
                                        ]
                                    ],
                                    ['set!', ca, ['ptr+', ca, 16]],
                                    ['set!', cb, ['ptr+', cb, 16]],
                                    ['set!', k, ['+', k, 4]]
                                ],
                                [
                                    'let*',
                                    [
                                        [hi, [vec, f64, 2], [vget, [vec, f64, 2], y0, 1]],
                                        [lo, [vec, f64, 2], [vget, [vec, f64, 2], y0, 0]]
                                    ],
                                    [vzeroupper],
                                    [
                                        'set!',
                                        acc,
                                        [
                                            fadd,
                                            [fadd, [fadd, [fadd, acc, [vget, f64, lo, 0]], [vget, f64, lo, 1]], [vget, f64, hi, 0]],
                                            [vget, f64, hi, 1]
                                        ]
                                    ]
                                ],
                                [
                                    while,
                                    ['<', k, m],
                                    [
                                        'set!',
                                        acc,
                                        [fadd, acc, [fmul, ['f32->f64', [load, f32, ca, 0]], ['f32->f64', [load, f32, cb, 0]]]]
                                    ],
                                    ['set!', ca, ['ptr+', ca, 4]],
                                    ['set!', cb, ['ptr+', cb, 4]],
                                    ['set!', k, ['+', k, 1]]
                                ],
                                [ret, acc]
                            ]
                        ],
                        [
                            aarch64,
                            [
                                'let',
                                [
                                    [a0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [b0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [a1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [b1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [a2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [b2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [a3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [b3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                                    [ca, ptr, ['i64->ptr', pa]],
                                    [cb, ptr, ['i64->ptr', pb]],
                                    [k, i64, 0],
                                    [lim16, i64, ['and', m, -16]],
                                    [acc, f64, [f, 0.0]]
                                ],
                                [
                                    while,
                                    ['<', k, lim16],
                                    [
                                        'set!',
                                        a0,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], ca, 0]],
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cb, 0]],
                                            a0
                                        ]
                                    ],
                                    [
                                        'set!',
                                        b0,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], ca, 8]],
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cb, 8]],
                                            b0
                                        ]
                                    ],
                                    [
                                        'set!',
                                        a1,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], ca, 16]],
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cb, 16]],
                                            a1
                                        ]
                                    ],
                                    [
                                        'set!',
                                        b1,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], ca, 24]],
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cb, 24]],
                                            b1
                                        ]
                                    ],
                                    [
                                        'set!',
                                        a2,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], ca, 32]],
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cb, 32]],
                                            a2
                                        ]
                                    ],
                                    [
                                        'set!',
                                        b2,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], ca, 40]],
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cb, 40]],
                                            b2
                                        ]
                                    ],
                                    [
                                        'set!',
                                        a3,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], ca, 48]],
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cb, 48]],
                                            a3
                                        ]
                                    ],
                                    [
                                        'set!',
                                        b3,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], ca, 56]],
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cb, 56]],
                                            b3
                                        ]
                                    ],
                                    ['set!', ca, ['ptr+', ca, 64]],
                                    ['set!', cb, ['ptr+', cb, 64]],
                                    ['set!', k, ['+', k, 16]]
                                ],
                                ['set!', a0, [vadd, a0, a1]],
                                ['set!', b0, [vadd, b0, b1]],
                                ['set!', a2, [vadd, a2, a3]],
                                ['set!', b2, [vadd, b2, b3]],
                                ['set!', a0, [vadd, a0, a2]],
                                ['set!', b0, [vadd, b0, b2]],
                                [
                                    while,
                                    ['<=', ['+', k, 4], m],
                                    [
                                        'set!',
                                        a0,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], ca, 0]],
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cb, 0]],
                                            a0
                                        ]
                                    ],
                                    [
                                        'set!',
                                        b0,
                                        [
                                            vfma,
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], ca, 8]],
                                            [vwiden, [vec, f64, 2], [vload, [vec, f32, 2], cb, 8]],
                                            b0
                                        ]
                                    ],
                                    ['set!', ca, ['ptr+', ca, 16]],
                                    ['set!', cb, ['ptr+', cb, 16]],
                                    ['set!', k, ['+', k, 4]]
                                ],
                                [
                                    'set!',
                                    acc,
                                    [
                                        fadd,
                                        [fadd, [fadd, [fadd, acc, [vget, f64, a0, 0]], [vget, f64, a0, 1]], [vget, f64, b0, 0]],
                                        [vget, f64, b0, 1]
                                    ]
                                ],
                                [
                                    while,
                                    ['<', k, m],
                                    [
                                        'set!',
                                        acc,
                                        [fadd, acc, [fmul, ['f32->f64', [load, f32, ca, 0]], ['f32->f64', [load, f32, cb, 0]]]]
                                    ],
                                    ['set!', ca, ['ptr+', ca, 4]],
                                    ['set!', cb, ['ptr+', cb, 4]],
                                    ['set!', k, ['+', k, 1]]
                                ],
                                [ret, acc]
                            ]
                        ],
                        [portable, [ret, [f, 0.0]]]
                    ]
                ],
                [
                    routine,
                    "rt_w1x_i32_sum_avx",
                    [[p, i64], [n, i64]],
                    '->',
                    [i64],
                    [attrs, noguard],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'let',
                                [
                                    [s0, [vec, i64, 4], [vzero, [vec, i64, 4]]],
                                    [s1, [vec, i64, 4], [vzero, [vec, i64, 4]]],
                                    [s2, [vec, i64, 4], [vzero, [vec, i64, 4]]],
                                    [s3, [vec, i64, 4], [vzero, [vec, i64, 4]]],
                                    [c, ptr, ['i64->ptr', p]],
                                    [k, i64, [shr, n, 4]],
                                    [buf, ptr, [alloca, 32]],
                                    [s, i64, 0]
                                ],
                                [
                                    while,
                                    ['>', k, 0],
                                    ['set!', s0, [vadd, s0, [vwiden, [vec, i64, 4], [vload, [vec, i32, 4], c, 0]]]],
                                    ['set!', s1, [vadd, s1, [vwiden, [vec, i64, 4], [vload, [vec, i32, 4], c, 16]]]],
                                    ['set!', s2, [vadd, s2, [vwiden, [vec, i64, 4], [vload, [vec, i32, 4], c, 32]]]],
                                    ['set!', s3, [vadd, s3, [vwiden, [vec, i64, 4], [vload, [vec, i32, 4], c, 48]]]],
                                    ['set!', c, ['ptr+', c, 64]],
                                    ['set!', k, ['-', k, 1]]
                                ],
                                ['set!', k, ['and', [shr, n, 2], 3]],
                                [
                                    while,
                                    ['>', k, 0],
                                    ['set!', s0, [vadd, s0, [vwiden, [vec, i64, 4], [vload, [vec, i32, 4], c, 0]]]],
                                    ['set!', c, ['ptr+', c, 16]],
                                    ['set!', k, ['-', k, 1]]
                                ],
                                [vstore, [vec, i64, 4], buf, 0, [vadd, [vadd, s0, s1], [vadd, s2, s3]]],
                                [vzeroupper],
                                [
                                    'set!',
                                    s,
                                    [
                                        '+',
                                        ['+', [load, i64, buf, 0], [load, i64, buf, 8]],
                                        ['+', [load, i64, buf, 16], [load, i64, buf, 24]]
                                    ]
                                ],
                                ['set!', k, ['and', n, 3]],
                                [
                                    while,
                                    ['>', k, 0],
                                    ['set!', s, ['+', s, [sext, i64, [load, i32, c, 0]]]],
                                    ['set!', c, ['ptr+', c, 4]],
                                    ['set!', k, ['-', k, 1]]
                                ],
                                [ret, s]
                            ]
                        ],
                        [
                            aarch64,
                            [
                                'let',
                                [
                                    [s0, [vec, i64, 2], [vzero, [vec, i64, 2]]],
                                    [s1, [vec, i64, 2], [vzero, [vec, i64, 2]]],
                                    [s2, [vec, i64, 2], [vzero, [vec, i64, 2]]],
                                    [s3, [vec, i64, 2], [vzero, [vec, i64, 2]]],
                                    [c, ptr, ['i64->ptr', p]],
                                    [k, i64, [shr, n, 3]],
                                    [s, i64, 0]
                                ],
                                [
                                    while,
                                    ['>', k, 0],
                                    ['set!', s0, [vadd, s0, [vwiden, [vec, i64, 2], [vload, [vec, i32, 2], c, 0]]]],
                                    ['set!', s1, [vadd, s1, [vwiden, [vec, i64, 2], [vload, [vec, i32, 2], c, 8]]]],
                                    ['set!', s2, [vadd, s2, [vwiden, [vec, i64, 2], [vload, [vec, i32, 2], c, 16]]]],
                                    ['set!', s3, [vadd, s3, [vwiden, [vec, i64, 2], [vload, [vec, i32, 2], c, 24]]]],
                                    ['set!', c, ['ptr+', c, 32]],
                                    ['set!', k, ['-', k, 1]]
                                ],
                                ['set!', s, [vred, add, [vadd, [vadd, s0, s1], [vadd, s2, s3]]]],
                                ['set!', k, ['and', n, 7]],
                                [
                                    while,
                                    ['>', k, 0],
                                    ['set!', s, ['+', s, [sext, i64, [load, i32, c, 0]]]],
                                    ['set!', c, ['ptr+', c, 4]],
                                    ['set!', k, ['-', k, 1]]
                                ],
                                [ret, s]
                            ]
                        ],
                        [portable, [ret, 0]]
                    ]
                ],
                [
                    routine,
                    "rt_w1x_eq_bytes",
                    [[pa, i64], [n, i64], [pb, i64], [lb, i64]],
                    '->',
                    [i64],
                    [attrs, noguard],
                    [
                        impl,
                        [
                            'x86-64',
                            ['if', ['!=', n, lb], [ret, 0]],
                            [
                                'if',
                                ['>=', n, 16],
                                [
                                    'let',
                                    [[a, ptr, ['i64->ptr', pa]], [b, ptr, ['i64->ptr', pb]], [k, i64, [shr, ['-', n, 1], 4]]],
                                    [
                                        'if',
                                        [
                                            '!=',
                                            [vmask, [veq, [vload, [vec, i8, 16], a, ['-', n, 16]], [vload, [vec, i8, 16], b, ['-', n, 16]]]],
                                            65535
                                        ],
                                        [ret, 0]
                                    ],
                                    [
                                        while,
                                        ['>', k, 0],
                                        [
                                            'if',
                                            ['!=', [vmask, [veq, [vload, [vec, i8, 16], a, 0], [vload, [vec, i8, 16], b, 0]]], 65535],
                                            [ret, 0]
                                        ],
                                        ['set!', a, ['ptr+', a, 16]],
                                        ['set!', b, ['ptr+', b, 16]],
                                        ['set!', k, ['-', k, 1]]
                                    ],
                                    [ret, 1]
                                ]
                            ],
                            [
                                'if',
                                ['>=', n, 8],
                                [
                                    ret,
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['==', [load, i64, ['i64->ptr', pa], 0], [load, i64, ['i64->ptr', pb], 0]],
                                            ['==', [load, i64, ['i64->ptr', pa], ['-', n, 8]], [load, i64, ['i64->ptr', pb], ['-', n, 8]]]
                                        ],
                                        1,
                                        0
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[i, i64, 0]],
                                [
                                    while,
                                    ['<', i, n],
                                    [
                                        'if',
                                        ['!=', [zext, i64, [load, i8, ['i64->ptr', pa], i]], [zext, i64, [load, i8, ['i64->ptr', pb], i]]],
                                        [ret, 0]
                                    ],
                                    ['set!', i, ['+', i, 1]]
                                ],
                                [ret, 1]
                            ]
                        ],
                        [portable, [ret, 0]]
                    ]
                ],
                [
                    routine,
                    "rt_w1x_find_byte_avx",
                    [[sp, ptr], [start, i64], [slen, i64], [target, i64]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'let*',
                                [
                                    [tv, [vec, i8, 32], [vbcast, [vec, i8, 32], target]],
                                    [cur, ptr, ['ptr+', sp, start]],
                                    [k, i64, [shr, ['-', slen, start], 6]]
                                ],
                                [
                                    while,
                                    ['>', k, 0],
                                    [
                                        'if',
                                        [
                                            '!=',
                                            [
                                                vmask,
                                                [vor, [veq, [vload, [vec, i8, 32], cur, 0], tv], [veq, [vload, [vec, i8, 32], cur, 32], tv]]
                                            ],
                                            0
                                        ],
                                        [break]
                                    ],
                                    ['set!', cur, ['ptr+', cur, 64]],
                                    ['set!', k, ['-', k, 1]]
                                ],
                                [
                                    'let',
                                    [[pos, i64, ['-', ['ptr->i64', cur], ['ptr->i64', sp]]]],
                                    [
                                        while,
                                        ['<=', ['+', pos, 32], slen],
                                        [
                                            'let',
                                            [[m, i64, [vmask, [veq, [vload, [vec, i8, 32], sp, pos], tv]]]],
                                            ['if', ['!=', m, 0], [progn, [vzeroupper], [ret, ['fix-word', [shl, ['+', pos, [ctz, m]], 3]]]]]
                                        ],
                                        ['set!', pos, ['+', pos, 32]]
                                    ],
                                    [
                                        'if',
                                        ['<', pos, slen],
                                        [
                                            'let*',
                                            [
                                                [last, i64, ['-', slen, 32]],
                                                [hm, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_simd_hmask"]]]],
                                                [
                                                    m,
                                                    i64,
                                                    [
                                                        'and',
                                                        [vmask, [veq, [vload, [vec, i8, 32], sp, last], tv]],
                                                        [load, i64, hm, [shl, ['-', pos, last], 3]]
                                                    ]
                                                ]
                                            ],
                                            ['if', ['!=', m, 0], [progn, [vzeroupper], [ret, ['fix-word', [shl, ['+', last, [ctz, m]], 3]]]]]
                                        ]
                                    ],
                                    [vzeroupper],
                                    [ret, ['i64->val', -8]]
                                ]
                            ]
                        ],
                        [portable, [ret, ['i64->val', -8]]]
                    ]
                ],
                [
                    routine,
                    "rt_w1x_find_byte_sse",
                    [[sp, ptr], [start, i64], [slen, i64], [target, i64]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'if',
                                ['>', ['+', start, 16], slen],
                                [
                                    'let',
                                    [[pos, i64, start]],
                                    [
                                        while,
                                        ['<', pos, slen],
                                        ['if', ['==', [zext, i64, [load, i8, sp, pos]], target], [ret, ['fix-word', [shl, pos, 3]]]],
                                        ['set!', pos, ['+', pos, 1]]
                                    ],
                                    [ret, ['i64->val', -8]]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [tv, [vec, i8, 16], [vbcast, [vec, i8, 16], target]],
                                    [cur, ptr, ['ptr+', sp, start]],
                                    [k, i64, [shr, ['-', slen, start], 5]]
                                ],
                                [
                                    'if',
                                    ['>', k, 0],
                                    [
                                        while,
                                        ['==', 0, 0],
                                        [
                                            'let',
                                            [
                                                [
                                                    m,
                                                    i64,
                                                    [
                                                        'or',
                                                        [vmask, [veq, [vload, [vec, i8, 16], cur, 0], tv]],
                                                        [shl, [vmask, [veq, [vload, [vec, i8, 16], cur, 16], tv]], 16]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['!=', m, 0],
                                                [ret, ['fix-word', [shl, ['+', ['-', ['ptr->i64', cur], ['ptr->i64', sp]], [ctz, m]], 3]]]
                                            ]
                                        ],
                                        ['set!', cur, ['ptr+', cur, 32]],
                                        ['set!', k, ['-', k, 1]],
                                        ['if', ['==', k, 0], [break]]
                                    ]
                                ],
                                [
                                    'let',
                                    [[pos, i64, ['-', ['ptr->i64', cur], ['ptr->i64', sp]]]],
                                    [
                                        'if',
                                        ['<=', ['+', pos, 16], slen],
                                        [
                                            'let',
                                            [[m, i64, [vmask, [veq, [vload, [vec, i8, 16], cur, 0], tv]]]],
                                            ['if', ['!=', m, 0], [ret, ['fix-word', [shl, ['+', pos, [ctz, m]], 3]]]],
                                            ['set!', pos, ['+', pos, 16]]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['<', pos, slen],
                                        [
                                            'let*',
                                            [
                                                [last, i64, ['-', slen, 16]],
                                                [hm, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_simd_hmask"]]]],
                                                [
                                                    m,
                                                    i64,
                                                    [
                                                        'and',
                                                        [vmask, [veq, [vload, [vec, i8, 16], sp, last], tv]],
                                                        [load, i64, hm, [shl, ['-', pos, last], 3]]
                                                    ]
                                                ]
                                            ],
                                            ['if', ['!=', m, 0], [ret, ['fix-word', [shl, ['+', last, [ctz, m]], 3]]]]
                                        ]
                                    ],
                                    [ret, ['i64->val', -8]]
                                ]
                            ]
                        ],
                        [
                            aarch64,
                            [
                                'if',
                                ['>', ['+', start, 16], slen],
                                [
                                    'let',
                                    [[pos, i64, start]],
                                    [
                                        while,
                                        ['<', pos, slen],
                                        ['if', ['==', [zext, i64, [load, i8, sp, pos]], target], [ret, ['fix-word', [shl, pos, 3]]]],
                                        ['set!', pos, ['+', pos, 1]]
                                    ],
                                    [ret, ['i64->val', -8]]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [tv, [vec, i8, 16], [vbcast, [vec, i8, 16], target]],
                                    [cur, ptr, ['ptr+', sp, start]],
                                    [k, i64, [shr, ['-', slen, start], 5]]
                                ],
                                [
                                    while,
                                    ['>', k, 0],
                                    [
                                        'let',
                                        [
                                            [e0, [vec, i8, 16], [veq, [vload, [vec, i8, 16], cur, 0], tv]],
                                            [e1, [vec, i8, 16], [veq, [vload, [vec, i8, 16], cur, 16], tv]]
                                        ],
                                        [
                                            'if',
                                            ['!=', [vred, min, [vor, e0, e1]], 0],
                                            [
                                                'let',
                                                [[at, i64, ['-', ['ptr->i64', cur], ['ptr->i64', sp]]], [m0, i64, [vmask, e0]]],
                                                ['if', ['!=', m0, 0], [ret, ['fix-word', [shl, ['+', at, [ctz, m0]], 3]]]],
                                                [ret, ['fix-word', [shl, ['+', ['+', at, 16], [ctz, [vmask, e1]]], 3]]]
                                            ]
                                        ]
                                    ],
                                    ['set!', cur, ['ptr+', cur, 32]],
                                    ['set!', k, ['-', k, 1]]
                                ],
                                [
                                    'let',
                                    [[pos, i64, ['-', ['ptr->i64', cur], ['ptr->i64', sp]]]],
                                    [
                                        'if',
                                        ['<=', ['+', pos, 16], slen],
                                        [
                                            'let',
                                            [[e, [vec, i8, 16], [veq, [vload, [vec, i8, 16], cur, 0], tv]]],
                                            ['if', ['!=', [vred, min, e], 0], [ret, ['fix-word', [shl, ['+', pos, [ctz, [vmask, e]]], 3]]]],
                                            ['set!', pos, ['+', pos, 16]]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['<', pos, slen],
                                        [
                                            'let*',
                                            [
                                                [last, i64, ['-', slen, 16]],
                                                [hm, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_simd_hmask"]]]],
                                                [
                                                    m,
                                                    i64,
                                                    [
                                                        'and',
                                                        [vmask, [veq, [vload, [vec, i8, 16], sp, last], tv]],
                                                        [load, i64, hm, [shl, ['-', pos, last], 3]]
                                                    ]
                                                ]
                                            ],
                                            ['if', ['!=', m, 0], [ret, ['fix-word', [shl, ['+', last, [ctz, m]], 3]]]]
                                        ]
                                    ],
                                    [ret, ['i64->val', -8]]
                                ]
                            ]
                        ],
                        [portable, [ret, ['i64->val', -8]]]
                    ]
                ],
                [
                    routine,
                    "rt_w1x_skip_ws_avx",
                    [[sp, ptr], [pos, i64], [slen, i64]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'let*',
                                [
                                    [tb, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_simd_ws"]]]],
                                    [k0, [vec, i8, 32], [vload, [vec, i8, 32], tb, 0]],
                                    [k1, [vec, i8, 32], [vload, [vec, i8, 32], tb, 32]],
                                    [k2, [vec, i8, 32], [vload, [vec, i8, 32], tb, 64]],
                                    [k3, [vec, i8, 32], [vload, [vec, i8, 32], tb, 96]],
                                    [all, i64, 4294967295],
                                    [cur, ptr, ['ptr+', sp, pos]]
                                ],
                                [
                                    while,
                                    ['<=', ['+', pos, 32], slen],
                                    [
                                        'let*',
                                        [
                                            [v, [vec, i8, 32], [vload, [vec, i8, 32], cur, 0]],
                                            [m, i64, [vmask, [vor, [vor, [veq, v, k0], [veq, v, k1]], [vor, [veq, v, k2], [veq, v, k3]]]]]
                                        ],
                                        [
                                            'if',
                                            ['!=', m, all],
                                            [progn, [vzeroupper], [ret, ['fix-word', [shl, ['+', pos, [ctz, ['xor', m, all]]], 3]]]]
                                        ]
                                    ],
                                    ['set!', cur, ['ptr+', cur, 32]],
                                    ['set!', pos, ['+', pos, 32]]
                                ],
                                [
                                    'if',
                                    ['<', pos, slen],
                                    [
                                        'let*',
                                        [
                                            [last, i64, ['-', slen, 32]],
                                            [hm, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_simd_hmask"]]]],
                                            [v, [vec, i8, 32], [vload, [vec, i8, 32], sp, last]],
                                            [
                                                m,
                                                i64,
                                                [
                                                    'and',
                                                    ['xor', [vmask, [vor, [vor, [veq, v, k0], [veq, v, k1]], [vor, [veq, v, k2], [veq, v, k3]]]], all],
                                                    [load, i64, hm, [shl, ['-', pos, last], 3]]
                                                ]
                                            ]
                                        ],
                                        ['if', ['!=', m, 0], [progn, [vzeroupper], [ret, ['fix-word', [shl, ['+', last, [ctz, m]], 3]]]]]
                                    ]
                                ],
                                [vzeroupper],
                                [ret, ['fix-word', [shl, slen, 3]]]
                            ]
                        ],
                        [
                            aarch64,
                            [
                                'let*',
                                [
                                    [tb, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_simd_ws"]]]],
                                    [k0, [vec, i8, 16], [vload, [vec, i8, 16], tb, 0]],
                                    [k1, [vec, i8, 16], [vload, [vec, i8, 16], tb, 32]],
                                    [k2, [vec, i8, 16], [vload, [vec, i8, 16], tb, 64]],
                                    [k3, [vec, i8, 16], [vload, [vec, i8, 16], tb, 96]],
                                    [cur, ptr, ['ptr+', sp, pos]]
                                ],
                                [
                                    while,
                                    ['<=', ['+', pos, 16], slen],
                                    [
                                        'let*',
                                        [
                                            [v, [vec, i8, 16], [vload, [vec, i8, 16], cur, 0]],
                                            [w, [vec, i8, 16], [vor, [vor, [veq, v, k0], [veq, v, k1]], [vor, [veq, v, k2], [veq, v, k3]]]]
                                        ],
                                        [
                                            'if',
                                            ['==', [vred, max, w], 0],
                                            [ret, ['fix-word', [shl, ['+', pos, [ctz, ['xor', [vmask, w], 65535]]], 3]]]
                                        ]
                                    ],
                                    ['set!', cur, ['ptr+', cur, 16]],
                                    ['set!', pos, ['+', pos, 16]]
                                ],
                                [
                                    'if',
                                    ['<', pos, slen],
                                    [
                                        'let*',
                                        [
                                            [last, i64, ['-', slen, 16]],
                                            [hm, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_simd_hmask"]]]],
                                            [v, [vec, i8, 16], [vload, [vec, i8, 16], sp, last]],
                                            [
                                                m,
                                                i64,
                                                [
                                                    'and',
                                                    ['xor', [vmask, [vor, [vor, [veq, v, k0], [veq, v, k1]], [vor, [veq, v, k2], [veq, v, k3]]]], 65535],
                                                    [load, i64, hm, [shl, ['-', pos, last], 3]]
                                                ]
                                            ]
                                        ],
                                        ['if', ['!=', m, 0], [ret, ['fix-word', [shl, ['+', last, [ctz, m]], 3]]]]
                                    ]
                                ],
                                [ret, ['fix-word', [shl, slen, 3]]]
                            ]
                        ],
                        [portable, [ret, [nil]]]
                    ]
                ],
                [
                    routine,
                    "rt_w1x_scan_atom_avx",
                    [[sp, ptr], [pos, i64], [slen, i64]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'let*',
                                [
                                    [tb, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_simd_delim"]]]],
                                    [k0, [vec, i8, 32], [vload, [vec, i8, 32], tb, 0]],
                                    [k1, [vec, i8, 32], [vload, [vec, i8, 32], tb, 32]],
                                    [k2, [vec, i8, 32], [vload, [vec, i8, 32], tb, 64]],
                                    [k3, [vec, i8, 32], [vload, [vec, i8, 32], tb, 96]],
                                    [k4, [vec, i8, 32], [vload, [vec, i8, 32], tb, 128]],
                                    [k5, [vec, i8, 32], [vload, [vec, i8, 32], tb, 160]],
                                    [k6, [vec, i8, 32], [vload, [vec, i8, 32], tb, 192]],
                                    [k7, [vec, i8, 32], [vload, [vec, i8, 32], tb, 224]],
                                    [k8, [vec, i8, 32], [vload, [vec, i8, 32], tb, 256]],
                                    [k9, [vec, i8, 32], [vload, [vec, i8, 32], tb, 288]],
                                    [k10, [vec, i8, 32], [vload, [vec, i8, 32], tb, 320]],
                                    [cur, ptr, ['ptr+', sp, pos]]
                                ],
                                [
                                    while,
                                    ['<=', ['+', pos, 32], slen],
                                    [
                                        'let*',
                                        [[v, [vec, i8, 32], [vload, [vec, i8, 32], cur, 0]], [acc, [vec, i8, 32], [veq, v, k0]]],
                                        ['set!', acc, [vor, acc, [veq, v, k1]]],
                                        ['set!', acc, [vor, acc, [veq, v, k2]]],
                                        ['set!', acc, [vor, acc, [veq, v, k3]]],
                                        ['set!', acc, [vor, acc, [veq, v, k4]]],
                                        ['set!', acc, [vor, acc, [veq, v, k5]]],
                                        ['set!', acc, [vor, acc, [veq, v, k6]]],
                                        ['set!', acc, [vor, acc, [veq, v, k7]]],
                                        ['set!', acc, [vor, acc, [veq, v, k8]]],
                                        ['set!', acc, [vor, acc, [veq, v, k9]]],
                                        ['set!', acc, [vor, acc, [veq, v, k10]]],
                                        [
                                            'let',
                                            [[m, i64, [vmask, acc]]],
                                            ['if', ['!=', m, 0], [progn, [vzeroupper], [ret, ['fix-word', [shl, ['+', pos, [ctz, m]], 3]]]]]
                                        ]
                                    ],
                                    ['set!', cur, ['ptr+', cur, 32]],
                                    ['set!', pos, ['+', pos, 32]]
                                ],
                                [
                                    'if',
                                    ['<', pos, slen],
                                    [
                                        'let*',
                                        [
                                            [last, i64, ['-', slen, 32]],
                                            [v, [vec, i8, 32], [vload, [vec, i8, 32], sp, last]],
                                            [acc, [vec, i8, 32], [veq, v, k0]]
                                        ],
                                        ['set!', acc, [vor, acc, [veq, v, k1]]],
                                        ['set!', acc, [vor, acc, [veq, v, k2]]],
                                        ['set!', acc, [vor, acc, [veq, v, k3]]],
                                        ['set!', acc, [vor, acc, [veq, v, k4]]],
                                        ['set!', acc, [vor, acc, [veq, v, k5]]],
                                        ['set!', acc, [vor, acc, [veq, v, k6]]],
                                        ['set!', acc, [vor, acc, [veq, v, k7]]],
                                        ['set!', acc, [vor, acc, [veq, v, k8]]],
                                        ['set!', acc, [vor, acc, [veq, v, k9]]],
                                        ['set!', acc, [vor, acc, [veq, v, k10]]],
                                        [
                                            'let*',
                                            [
                                                [hm, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_simd_hmask"]]]],
                                                [m, i64, ['and', [vmask, acc], [load, i64, hm, [shl, ['-', pos, last], 3]]]]
                                            ],
                                            ['if', ['!=', m, 0], [progn, [vzeroupper], [ret, ['fix-word', [shl, ['+', last, [ctz, m]], 3]]]]]
                                        ]
                                    ]
                                ],
                                [vzeroupper],
                                [ret, ['fix-word', [shl, slen, 3]]]
                            ]
                        ],
                        [
                            aarch64,
                            [
                                'let*',
                                [
                                    [tb, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_simd_delim"]]]],
                                    [k0, [vec, i8, 16], [vload, [vec, i8, 16], tb, 0]],
                                    [k1, [vec, i8, 16], [vload, [vec, i8, 16], tb, 32]],
                                    [k2, [vec, i8, 16], [vload, [vec, i8, 16], tb, 64]],
                                    [k3, [vec, i8, 16], [vload, [vec, i8, 16], tb, 96]],
                                    [k4, [vec, i8, 16], [vload, [vec, i8, 16], tb, 128]],
                                    [k5, [vec, i8, 16], [vload, [vec, i8, 16], tb, 160]],
                                    [k6, [vec, i8, 16], [vload, [vec, i8, 16], tb, 192]],
                                    [k7, [vec, i8, 16], [vload, [vec, i8, 16], tb, 224]],
                                    [k8, [vec, i8, 16], [vload, [vec, i8, 16], tb, 256]],
                                    [k9, [vec, i8, 16], [vload, [vec, i8, 16], tb, 288]],
                                    [k10, [vec, i8, 16], [vload, [vec, i8, 16], tb, 320]],
                                    [cur, ptr, ['ptr+', sp, pos]]
                                ],
                                [
                                    while,
                                    ['<=', ['+', pos, 16], slen],
                                    [
                                        'let*',
                                        [[v, [vec, i8, 16], [vload, [vec, i8, 16], cur, 0]], [acc, [vec, i8, 16], [veq, v, k0]]],
                                        ['set!', acc, [vor, acc, [veq, v, k1]]],
                                        ['set!', acc, [vor, acc, [veq, v, k2]]],
                                        ['set!', acc, [vor, acc, [veq, v, k3]]],
                                        ['set!', acc, [vor, acc, [veq, v, k4]]],
                                        ['set!', acc, [vor, acc, [veq, v, k5]]],
                                        ['set!', acc, [vor, acc, [veq, v, k6]]],
                                        ['set!', acc, [vor, acc, [veq, v, k7]]],
                                        ['set!', acc, [vor, acc, [veq, v, k8]]],
                                        ['set!', acc, [vor, acc, [veq, v, k9]]],
                                        ['set!', acc, [vor, acc, [veq, v, k10]]],
                                        ['if', ['!=', [vred, min, acc], 0], [ret, ['fix-word', [shl, ['+', pos, [ctz, [vmask, acc]]], 3]]]]
                                    ],
                                    ['set!', cur, ['ptr+', cur, 16]],
                                    ['set!', pos, ['+', pos, 16]]
                                ],
                                [
                                    'if',
                                    ['<', pos, slen],
                                    [
                                        'let*',
                                        [
                                            [last, i64, ['-', slen, 16]],
                                            [v, [vec, i8, 16], [vload, [vec, i8, 16], sp, last]],
                                            [acc, [vec, i8, 16], [veq, v, k0]]
                                        ],
                                        ['set!', acc, [vor, acc, [veq, v, k1]]],
                                        ['set!', acc, [vor, acc, [veq, v, k2]]],
                                        ['set!', acc, [vor, acc, [veq, v, k3]]],
                                        ['set!', acc, [vor, acc, [veq, v, k4]]],
                                        ['set!', acc, [vor, acc, [veq, v, k5]]],
                                        ['set!', acc, [vor, acc, [veq, v, k6]]],
                                        ['set!', acc, [vor, acc, [veq, v, k7]]],
                                        ['set!', acc, [vor, acc, [veq, v, k8]]],
                                        ['set!', acc, [vor, acc, [veq, v, k9]]],
                                        ['set!', acc, [vor, acc, [veq, v, k10]]],
                                        [
                                            'let*',
                                            [
                                                [hm, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_simd_hmask"]]]],
                                                [m, i64, ['and', [vmask, acc], [load, i64, hm, [shl, ['-', pos, last], 3]]]]
                                            ],
                                            ['if', ['!=', m, 0], [ret, ['fix-word', [shl, ['+', last, [ctz, m]], 3]]]]
                                        ]
                                    ]
                                ],
                                [ret, ['fix-word', [shl, slen, 3]]]
                            ]
                        ],
                        [portable, [ret, [nil]]]
                    ]
                ]
            ],
            nil
        )
    ).

%% Public export assembling all Wave 1 Data Alien-S v2 routine groups for AIR runtime lowering.
xa_air_rt_w1d_routines() ->
    _Th1 = xa_air_rt_w1d_helper_routines(),
    _Th2 = xa_append_fast(xa_air_rt_w1d_map_routines(), _Th1),
    _Th3 = xa_append_fast(xa_air_rt_w1d_slice_routines(), _Th2),
    _Th4 = xa_append_fast(xa_air_rt_w1d_pvec_routines(), _Th3),
    _Th5 = xa_append_fast(xa_air_rt_w1d_x64_simd_routines(), _Th4),
    _Th6 = xa_append_fast(xa_air_rt_w1d_bytes_routines(), _Th5),
    _Th7 = xa_append_fast(xa_air_rt_w1d_crypto_routines(), _Th6),
    xa_append_fast(xa_air_rt_w1d_poly_routines(), _Th7).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

